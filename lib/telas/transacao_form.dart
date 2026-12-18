import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../estado.dart';
import '../modelos.dart';
import '../servicos/categorizador.dart';
import '../servicos/classificador.dart';
import '../util/formatos.dart';
import '../tema/icones.dart';
import '../tema/saldo_tema.dart';
import 'comum.dart';

class TransacaoForm extends StatefulWidget {
  final Transacao? original;
  const TransacaoForm({super.key, this.original});

  @override
  State<TransacaoForm> createState() => _TransacaoFormState();
}

class _TransacaoFormState extends State<TransacaoForm> {
  final _form = GlobalKey<FormState>();
  final _valor = TextEditingController();
  final _desc = TextEditingController();
  final _parcAtual = TextEditingController(text: '1');
  final _parcTotal = TextEditingController(text: '2');
  final _obs = TextEditingController();
  final _palavra = TextEditingController();
  late bool _entrada;
  late DateTime _data;
  late String _categoria;
  bool _categoriaEscolhida = false;
  bool _lembrar = false;
  String _banco = '';
  String _meio = 'Outro';
  bool _parcelada = false;

  @override
  void initState() {
    super.initState();
    final t = widget.original;
    if (t != null) {
      _entrada = t.entrada;
      _data = t.data;
      _categoria = t.categoria;
      _categoriaEscolhida = true;
      _valor.text = fmtNumero(t.valor.abs());
      _desc.text = t.descricao;
      _banco = t.banco;
      _meio = t.meio.isEmpty ? 'Outro' : t.meio;
      if (t.parcelada) {
        _parcelada = true;
        _parcAtual.text = '${t.parcelaNum}';
        _parcTotal.text = '${t.parcelaTotal}';
      }
      _obs.text = t.obs;
    } else {
      final e = context.read<AppEstado>();
      _entrada = false;
      final hoje = DateTime.now();
      // Se o usuário está olhando outro mês, sugere uma data desse mês.
      _data = chaveMes(hoje) == e.chave ? DateTime(hoje.year, hoje.month, hoje.day) : e.mes;
      _categoria = 'Outros';
    }
  }

  @override
  void dispose() {
    for (final c in [_valor, _desc, _parcAtual, _parcTotal, _obs, _palavra]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _mudouCategoria => widget.original != null && widget.original!.categoria != _categoria;

  void _salvar() {
    if (!_form.currentState!.validate()) return;
    final e = context.read<AppEstado>();
    final v = parseValor(_valor.text)!.abs();
    final o = widget.original;
    final t = Transacao(
      id: o?.id ?? novoId(),
      data: _data,
      descricao: _desc.text.trim(),
      valor: _entrada ? v : -v,
      categoria: _categoria,
      banco: _banco,
      meio: (_banco.isEmpty && _meio == 'Outro') ? '' : _meio,
      origem: o?.origem ?? 'manual',
      obs: _obs.text.trim(),
    );
    final temParcela = _parcelada && !_entrada;
    if (temParcela) {
      t.parcelaNum = int.parse(_parcAtual.text.trim());
      t.parcelaTotal = int.parse(_parcTotal.text.trim());
      final base = detectarParcela(t.descricao)?.base ?? t.descricao;
      t.grupo = montarGrupo(base, t.parcelaTotal, t.banco, t.valor);
    }
    e.salvarTransacao(t, projetar: temParcela);
    if (_mudouCategoria && _lembrar && _palavra.text.trim().isNotEmpty) {
      final n = e.aprenderRegra(_palavra.text, _categoria);
      if (n > 0) avisar(context, 'Regra criada e aplicada a mais $n lançamento(s).');
    }
    Navigator.pop(context);
  }

  String? _validaParcela(String? v) {
    final a = int.tryParse(_parcAtual.text.trim());
    final t = int.tryParse(_parcTotal.text.trim());
    if (a == null || t == null) return 'Número inválido';
    if (t < 2 || t > 60) return 'Entre 2 e 60';
    if (a < 1 || a > t) return 'Parcela inválida';
    return null;
  }

  Future<void> _excluir() async {
    final ok = await confirmar(context, 'Excluir lançamento?', 'Essa ação não pode ser desfeita.', ok: 'Excluir');
    if (!ok || !mounted) return;
    context.read<AppEstado>().removerTransacao(widget.original!.id);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final e = context.watch<AppEstado>();
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.original == null ? 'Novo lançamento' : 'Editar lançamento'),
        actions: [
          if (widget.original != null)
            IconButton(tooltip: 'Excluir', icon: const Icon(Lucide.trash2), onPressed: _excluir),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Saída'), icon: Icon(Lucide.arrowUpRight)),
                ButtonSegment(value: true, label: Text('Entrada'), icon: Icon(Lucide.arrowDownLeft)),
              ],
              selected: {_entrada},
              onSelectionChanged: (s) => setState(() {
                _entrada = s.first;
                if (!e.categoriasPara(_entrada).contains(_categoria)) {
                  _categoria = _entrada ? 'Outras receitas' : 'Outros';
                  _categoriaEscolhida = false;
                }
              }),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _valor,
              autofocus: widget.original == null,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600, letterSpacing: -0.4),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Valor', prefixText: r'R$ '),
              validator: (v) => (parseValor(v ?? '') ?? 0) == 0 ? 'Informe um valor' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _desc,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Descrição'),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Informe uma descrição' : null,
              onChanged: (v) {
                if (_categoriaEscolhida) return;
                setState(() {
                  _categoria = Categorizador.categorizar(v, _entrada ? 1 : -1, e.regras);
                  if (!e.categoriasPara(_entrada).contains(_categoria)) {
                    _categoria = _entrada ? 'Outras receitas' : 'Outros';
                  }
                });
              },
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const IconeMenu(Lucide.calendar),
              title: const Text('Data'),
              subtitle: Text(fmtData(_data)),
              onTap: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: _data,
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2100),
                );
                if (d != null) setState(() => _data = d);
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: IconeCategoria(_categoria),
              title: const Text('Categoria'),
              subtitle: Text(_categoria),
              trailing: const Icon(Lucide.chevronRight),
              onTap: () async {
                final c = await escolherCategoria(context, entrada: _entrada, atual: _categoria);
                if (c != null) {
                  setState(() {
                    _categoria = c;
                    _categoriaEscolhida = true;
                    if (_mudouCategoria && _palavra.text.isEmpty) {
                      _palavra.text = Categorizador.sugerirPalavra(_desc.text);
                    }
                  });
                }
              },
            ),
            if (_mudouCategoria) ...[
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _lembrar,
                onChanged: (v) => setState(() => _lembrar = v ?? false),
                title: const Text('Lembrar para lançamentos parecidos'),
                subtitle: const Text('Cria uma regra e aplica aos outros lançamentos com essa palavra'),
              ),
              if (_lembrar)
                TextField(
                  controller: _palavra,
                  decoration: const InputDecoration(
                    labelText: 'Palavra-chave',
                    helperText: 'Ex.: "posto shell", "netflix", "fulano de tal"',
                  ),
                ),
            ],
            const SizedBox(height: 12),
            const SizedBox(height: 8),
            SeletorConta(
              banco: _banco,
              meio: _meio,
              aoMudarBanco: (b) => setState(() => _banco = b),
              aoMudarMeio: (m) => setState(() => _meio = m),
            ),
            if (!_entrada) ...[
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Compra parcelada'),
                subtitle: const Text('As parcelas restantes vão para os meses seguintes em "Previsto".'),
                value: _parcelada,
                onChanged: (v) => setState(() => _parcelada = v),
              ),
              if (_parcelada)
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _parcAtual,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Parcela atual'),
                        validator: _validaParcela,
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12),
                      child: Text('de'),
                    ),
                    Expanded(
                      child: TextFormField(
                        controller: _parcTotal,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Total de parcelas'),
                        validator: _validaParcela,
                      ),
                    ),
                  ],
                ),
            ],
            const SizedBox(height: 12),
            TextFormField(
              controller: _obs,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Observação (opcional)'),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _salvar,
              icon: const Icon(Lucide.check),
              label: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
  }
}
