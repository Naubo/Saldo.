import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../estado.dart';
import '../modelos.dart';
import '../servicos/bancos.dart';
import '../servicos/categorizador.dart';
import '../servicos/classificador.dart';
import '../servicos/importador.dart';
import '../util/formatos.dart';
import '../tema/icones.dart';
import '../tema/saldo_tema.dart';
import 'comum.dart';

Future<void> importarArquivo(BuildContext context) async {
  final e = context.read<AppEstado>();
  final f = await FilePicker.pickFile(type: FileType.any);
  if (f == null) return;
  Uint8List? bytes;
  try {
    bytes = await f.readAsBytes();
  } catch (_) {
    bytes = null;
  }
  if (!context.mounted) return;
  if (bytes == null) {
    avisar(context, 'Não consegui abrir o arquivo.');
    return;
  }
  try {
    final r = Importador.ler(f.name, bytes, e.regras);
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => PreviaImportacaoTela(resultado: r)));
  } catch (err) {
    if (context.mounted) {
      avisar(context, 'Não consegui ler "${f.name}": ${err.toString().replaceFirst('FormatException: ', '')}');
    }
  }
}

class PreviaImportacaoTela extends StatefulWidget {
  final ResultadoImportacao resultado;
  const PreviaImportacaoTela({super.key, required this.resultado});

  @override
  State<PreviaImportacaoTela> createState() => _PreviaImportacaoTelaState();
}

class _PreviaImportacaoTelaState extends State<PreviaImportacaoTela> {
  late List<bool> _duplicado;
  late List<bool> _marcado;
  late String _banco;
  late bool _cartao;
  bool _projetar = true;
  final Map<String, String> _meioFixo = {}; // tipo escolhido à mão por lançamento
  final Set<String> _semParcela = {}; // lançamentos em que a parcela foi desligada

  @override
  void initState() {
    super.initState();
    final r = widget.resultado;
    _banco = r.banco;
    _cartao = r.cartao;
    final lista = r.transacoes..sort((a, b) => b.data.compareTo(a.data));
    _duplicado = context.read<AppEstado>().marcarDuplicados(lista);
    _marcado = _duplicado.map((d) => !d).toList();
  }

  void _reclassificar(Transacao t) {
    classificar(
      t,
      banco: _banco,
      meio: _meioFixo[t.id],
      cartao: _cartao,
      tipoOfx: widget.resultado.tipos[t.id],
      detectarParcelas: !_semParcela.contains(t.id),
    );
  }

  void _reclassificarTodas({bool limparManuais = false}) {
    if (limparManuais) _meioFixo.clear();
    for (final t in widget.resultado.transacoes) {
      _reclassificar(t);
    }
  }

  void _inverterSinais() {
    final regras = context.read<AppEstado>().regras;
    for (final t in widget.resultado.transacoes) {
      t.valor = -t.valor;
      t.categoria = Categorizador.categorizar(t.descricao, t.valor, regras);
    }
    _reclassificarTodas();
    setState(() {});
  }

  Future<void> _escolherMeio(Transacao t) async {
    final m = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final m in meios)
              ListTile(
                title: Text(m),
                trailing: m == t.meio ? const Icon(Lucide.check, size: 18, color: SaldoCores.primaria) : null,
                onTap: () => Navigator.pop(c, m),
              ),
          ],
        ),
      ),
    );
    if (m == null) return;
    setState(() {
      _meioFixo[t.id] = m;
      _reclassificar(t);
    });
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.resultado;
    final e = context.read<AppEstado>();
    final lista = r.transacoes;
    final qtd = _marcado.where((m) => m).length;
    final dups = _duplicado.where((d) => d).length;
    final escolhidas = [for (var i = 0; i < lista.length; i++) if (_marcado[i]) lista[i]];
    final parcelados = escolhidas.where((t) => t.parcelada).length;
    final futuras = e.contarParcelasFuturas(escolhidas);
    var ent = 0.0, sai = 0.0;
    for (final t in escolhidas) {
      if (t.entrada) {
        ent += t.valor;
      } else {
        sai -= t.valor;
      }
    }
    final tema = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Revisar importação')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton.icon(
            onPressed: qtd == 0
                ? null
                : () {
                    final n = e.adicionarImportados(escolhidas, projetar: _projetar);
                    Navigator.pop(context);
                    avisar(context, '$n lançamento(s) importado(s).');
                  },
            icon: const Icon(Lucide.circleCheck),
            label: Text('Importar $qtd lançamento(s)'),
          ),
        ),
      ),
      body: ListView.builder(
        itemCount: lista.length + 1,
        itemBuilder: (c, i) {
          if (i == 0) {
            return SaldoCard(
              margin: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      SeloBanco(_banco),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_cartao ? '$_banco Crédito' : _banco, style: tema.titleLarge),
                            Text(
                              'Arquivo ${r.formato}'
                              '${r.inicio != null ? ' · ${fmtData(r.inicio!)} a ${fmtData(r.fim!)}' : ''}',
                              style: tema.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SeletorConta(
                    banco: _banco,
                    meio: '',
                    aoMudarBanco: (b) => setState(() {
                      _banco = b;
                      _reclassificarTodas();
                    }),
                  ),
                  const SizedBox(height: 4),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Este arquivo é fatura de cartão de crédito'),
                    subtitle: const Text('Marca tudo como Crédito. Desligado, o tipo é lido de cada linha (Pix, Débito...).'),
                    value: _cartao,
                    onChanged: (v) => setState(() {
                      _cartao = v;
                      _reclassificarTodas(limparManuais: true);
                    }),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Lançar parcelas nos meses seguintes'),
                    subtitle: Text(parcelados == 0
                        ? 'Nenhuma compra parcelada encontrada.'
                        : '$parcelados compra(s) parcelada(s) · $futuras parcela(s) futura(s) serão criadas em "Previsto".'),
                    value: _projetar,
                    onChanged: (v) => setState(() => _projetar = v),
                  ),
                  const Divider(height: 24),
                  Text('${lista.length} movimentações encontradas', style: tema.bodyMedium),
                  if (dups > 0) Text('$dups já estavam no app (desmarcadas)', style: tema.bodySmall),
                  if (r.ignoradas > 0) Text('${r.ignoradas} linha(s) sem data/valor ignoradas', style: tema.bodySmall),
                  const SizedBox(height: 6),
                  LinhaValor('Entradas selecionadas', ent, cor: corEntrada),
                  LinhaValor('Saídas selecionadas', sai),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Toque na categoria, no tipo ou na parcela para corrigir antes de importar.',
                          style: tema.bodySmall,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _inverterSinais,
                        icon: const Icon(Lucide.arrowLeftRight, size: 16),
                        label: const Text('Inverter sinais'),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }
          final k = i - 1;
          final t = lista[k];
          return CheckboxListTile(
            value: _marcado[k],
            onChanged: (v) => setState(() => _marcado[k] = v ?? false),
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(t.descricao, maxLines: 2, overflow: TextOverflow.ellipsis),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Wrap(
                spacing: 6,
                runSpacing: 0,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(fmtData(t.data)),
                  ActionChip(
                    visualDensity: VisualDensity.compact,
                    label: Text(t.categoria, overflow: TextOverflow.ellipsis),
                    onPressed: () async {
                      final cat = await escolherCategoria(context, entrada: t.entrada, atual: t.categoria);
                      if (cat != null) setState(() => t.categoria = cat);
                    },
                  ),
                  ActionChip(
                    visualDensity: VisualDensity.compact,
                    avatar: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(color: corBanco(_banco), shape: BoxShape.circle),
                    ),
                    label: Text(t.meio.isEmpty ? 'Tipo' : t.meio),
                    onPressed: () => _escolherMeio(t),
                  ),
                  if (t.parcelada)
                    ActionChip(
                      visualDensity: VisualDensity.compact,
                      label: Text('Parcela ${t.parcelaTexto}'),
                      onPressed: () => setState(() {
                        _semParcela.add(t.id);
                        _reclassificar(t);
                      }),
                    )
                  else if (_semParcela.contains(t.id))
                    ActionChip(
                      visualDensity: VisualDensity.compact,
                      label: const Text('Ler parcela'),
                      onPressed: () => setState(() {
                        _semParcela.remove(t.id);
                        _reclassificar(t);
                      }),
                    ),
                  if (_duplicado[k]) const Icon(Lucide.copy, size: 16, color: SaldoCores.textoTerciario),
                ],
              ),
            ),
            secondary: Text(
              fmtMoeda(t.valor),
              style: TextStyle(fontWeight: FontWeight.w600, color: t.entrada ? corEntrada : SaldoCores.texto),
            ),
          );
        },
      ),
    );
  }
}
