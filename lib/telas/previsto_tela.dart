import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../estado.dart';
import '../modelos.dart';
import '../util/formatos.dart';
import '../tema/icones.dart';
import '../tema/saldo_tema.dart';
import 'comum.dart';

class PrevistoTela extends StatelessWidget {
  const PrevistoTela({super.key});

  @override
  Widget build(BuildContext context) {
    final e = context.watch<AppEstado>();
    final itens = e.previstosDoMes();
    final entradas = itens.where((p) => p.entrada).toList();
    final saidas = itens.where((p) => !p.entrada).toList();
    final r = e.resumoPrevisto();

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => abrirPrevisto(context, null),
        icon: const Icon(Lucide.plus),
        label: const Text('Adicionar'),
      ),
      body: SafeArea(
        bottom: false,
        child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 104),
        children: [
          const CabecalhoTela('Previsto', subtitulo: 'Entradas e contas esperadas no mês'),
          const MesSeletor(centralizado: false),
          SaldoCard(padding: const EdgeInsets.all(4), 
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  LinhaValor('Entradas previstas', r.entradas, cor: corEntrada),
                  LinhaValor('Saídas previstas', r.saidas),
                  const Divider(),
                  LinhaValor('Saldo previsto', r.entradas - r.saidas, destaque: true),
                  LinhaValor('Ainda a receber', r.aReceber),
                  LinhaValor('Ainda a pagar', r.aPagar),
                ],
              ),
            ),
          ),
          if (itens.isEmpty)
            const Vazio(
              Lucide.calendarClock,
              'Cadastre aqui tudo o que você espera receber e pagar no mês: salário, aluguel, contas, faculdade, assinaturas...\n\nMarque "Repetir todo mês" para itens fixos.',
            ),
          if (entradas.isNotEmpty) ...[
            const TituloSecao('Entradas previstas'),
            SaldoCard(padding: const EdgeInsets.all(4), child: Column(children: [for (var i = 0; i < entradas.length; i++) ...[if (i > 0) const Divider(indent: 64), _ItemPrevisto(entradas[i])]])),
          ],
          if (saidas.isNotEmpty) ...[
            const TituloSecao('Saídas previstas'),
            SaldoCard(padding: const EdgeInsets.all(4), child: Column(children: [for (var i = 0; i < saidas.length; i++) ...[if (i > 0) const Divider(indent: 64), _ItemPrevisto(saidas[i])]])),
          ],
        ],
      )),
    );
  }
}

class _ItemPrevisto extends StatelessWidget {
  final Previsto p;
  const _ItemPrevisto(this.p);

  @override
  Widget build(BuildContext context) {
    final e = context.read<AppEstado>();
    final pago = p.pagoEm(e.chave);
    return ListTile(
      contentPadding: const EdgeInsets.fromLTRB(8, 4, 16, 4),
      leading: Checkbox(
        value: pago,
        onChanged: (_) => e.alternarPago(p),
      ),
      title: AnimatedDefaultTextStyle(
        duration: const Duration(milliseconds: 200),
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: 14.5,
          fontWeight: FontWeight.w500,
          color: pago ? SaldoCores.textoTerciario : SaldoCores.texto,
          decoration: pago ? TextDecoration.lineThrough : TextDecoration.none,
        ),
        child: Text(p.descricao),
      ),
      subtitle: Text([
        'Dia ${p.dia}',
        p.categoria,
        if (p.parcelada) 'parcela ${p.parcelaTexto}',
        if (p.conta.isNotEmpty) p.conta,
        if (p.recorrente) 'todo mês',
        if (pago) (p.entrada ? 'recebido' : 'pago'),
      ].join(' · ')),
      trailing: Valor(
        p.valor.abs(),
        tamanho: 14.5,
        cor: pago ? SaldoCores.textoTerciario : (p.entrada ? corEntrada : SaldoCores.texto),
      ),
      onTap: () => abrirPrevisto(context, p),
    );
  }
}

void abrirPrevisto(BuildContext context, Previsto? p) {
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => PrevistoForm(original: p)));
}

class PrevistoForm extends StatefulWidget {
  final Previsto? original;
  const PrevistoForm({super.key, this.original});

  @override
  State<PrevistoForm> createState() => _PrevistoFormState();
}

class _PrevistoFormState extends State<PrevistoForm> {
  final _form = GlobalKey<FormState>();
  final _valor = TextEditingController();
  final _desc = TextEditingController();
  final _dia = TextEditingController();
  bool _entrada = false;
  bool _recorrente = true;
  String _categoria = 'Outros';
  String _banco = '';
  String _meio = '';

  @override
  void initState() {
    super.initState();
    final p = widget.original;
    if (p != null) {
      _entrada = p.entrada;
      _recorrente = p.recorrente;
      _categoria = p.categoria;
      _valor.text = fmtNumero(p.valor.abs());
      _desc.text = p.descricao;
      _dia.text = p.dia.toString();
      _banco = p.banco;
      _meio = p.meio;
    } else {
      _dia.text = '10';
    }
  }

  @override
  void dispose() {
    _valor.dispose();
    _desc.dispose();
    _dia.dispose();
    super.dispose();
  }

  void _salvar() {
    if (!_form.currentState!.validate()) return;
    final e = context.read<AppEstado>();
    final v = parseValor(_valor.text)!.abs();
    final o = widget.original;
    e.salvarPrevisto(Previsto(
      id: o?.id ?? novoId(),
      descricao: _desc.text.trim(),
      valor: _entrada ? v : -v,
      categoria: _categoria,
      dia: int.parse(_dia.text),
      recorrente: _recorrente,
      mes: o?.mes ?? e.chave,
      mesFim: o?.mesFim ?? '',
      mesesPagos: o?.mesesPagos,
      banco: _banco,
      meio: _meio,
      parcelaNum: o?.parcelaNum ?? 0,
      parcelaTotal: o?.parcelaTotal ?? 0,
      grupo: o?.grupo ?? '',
    ));
    Navigator.pop(context);
  }

  Future<void> _excluir() async {
    final e = context.read<AppEstado>();
    final p = widget.original!;
    if (p.parcelada) {
      final escolha = await showDialog<int>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Excluir parcela'),
          content: Text('"${p.descricao}" · parcela ${p.parcelaTexto}'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancelar')),
            TextButton(onPressed: () => Navigator.pop(c, 1), child: const Text('Só esta')),
            FilledButton(onPressed: () => Navigator.pop(c, 2), child: const Text('Esta e as próximas')),
          ],
        ),
      );
      if (escolha == null) return;
      e.removerParcelas(p, aPartirDesta: escolha == 2);
    } else if (!p.recorrente) {
      final ok = await confirmar(context, 'Excluir previsto?', p.descricao, ok: 'Excluir');
      if (!ok) return;
      e.removerPrevisto(p.id);
    } else {
      final escolha = await showDialog<int>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Excluir item recorrente'),
          content: Text('"${p.descricao}" se repete todo mês.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancelar')),
            TextButton(onPressed: () => Navigator.pop(c, 2), child: const Text('Apagar de todos os meses')),
            FilledButton(onPressed: () => Navigator.pop(c, 1), child: Text('Encerrar a partir de ${fmtMesAno(e.mes)}')),
          ],
        ),
      );
      if (escolha == 1) e.encerrarPrevisto(p);
      if (escolha == 2) e.removerPrevisto(p.id);
      if (escolha == null) return;
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final e = context.watch<AppEstado>();
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.original == null ? 'Novo previsto' : 'Editar previsto'),
        actions: [
          if (widget.original != null)
            IconButton(icon: const Icon(Lucide.trash2), tooltip: 'Excluir', onPressed: _excluir),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Saída / conta'), icon: Icon(Lucide.arrowUpRight)),
                ButtonSegment(value: true, label: Text('Entrada'), icon: Icon(Lucide.arrowDownLeft)),
              ],
              selected: {_entrada},
              onSelectionChanged: (s) => setState(() {
                _entrada = s.first;
                if (!e.categoriasPara(_entrada).contains(_categoria)) {
                  _categoria = _entrada ? 'Salário' : 'Outros';
                }
              }),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _desc,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Descrição',
                hintText: 'Ex.: Salário, Aluguel, Faculdade',
              ),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Informe uma descrição' : null,
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 2,
                  child: TextFormField(
                    controller: _valor,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Valor', prefixText: r'R$ '),
                    validator: (v) => (parseValor(v ?? '') ?? 0) == 0 ? 'Informe um valor' : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _dia,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Dia'),
                    validator: (v) {
                      final d = int.tryParse(v ?? '');
                      return (d == null || d < 1 || d > 31) ? '1 a 31' : null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: IconeCategoria(_categoria),
              title: const Text('Categoria'),
              subtitle: Text(_categoria),
              trailing: const Icon(Lucide.chevronRight),
              onTap: () async {
                final c = await escolherCategoria(context, entrada: _entrada, atual: _categoria);
                if (c != null) setState(() => _categoria = c);
              },
            ),
            SeletorConta(
              banco: _banco,
              meio: _meio,
              aoMudarBanco: (b) => setState(() => _banco = b),
              aoMudarMeio: (m) => setState(() => _meio = m),
            ),
            if (widget.original?.parcelada ?? false)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  'Parcela ${widget.original!.parcelaTexto} de uma compra parcelada.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              )
            else
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _recorrente,
              onChanged: (v) => setState(() => _recorrente = v),
              title: const Text('Repetir todo mês'),
              subtitle: Text(_recorrente
                  ? 'Aparece a partir de ${fmtMesAno(widget.original == null ? e.mes : DateTime.parse('${widget.original!.mes}-01'))}'
                  : 'Só em ${fmtMesAno(widget.original == null ? e.mes : DateTime.parse('${widget.original!.mes}-01'))}'),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(onPressed: _salvar, icon: const Icon(Lucide.check), label: const Text('Salvar')),
          ],
        ),
      ),
    );
  }
}
