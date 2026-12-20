import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../estado.dart';
import '../servicos/relatorio_pdf.dart';
import '../tema/icones.dart';
import '../tema/saldo_tema.dart';
import '../util/formatos.dart';
import 'comum.dart';

/// Abre a seleção de meses para exportar o relatório em PDF.
void abrirExportacao(BuildContext context) {
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ExportarTela()));
}

class ExportarTela extends StatefulWidget {
  const ExportarTela({super.key});

  @override
  State<ExportarTela> createState() => _ExportarTelaState();
}

class _ExportarTelaState extends State<ExportarTela> {
  late final List<DateTime> _meses;
  final Set<String> _sel = {};
  bool _gerando = false;

  @override
  void initState() {
    super.initState();
    final e = context.read<AppEstado>();
    final hoje = DateTime.now();
    var ini = DateTime(hoje.year, hoje.month);
    var fim = ini;
    void considera(DateTime d) {
      final m = DateTime(d.year, d.month);
      if (m.isBefore(ini)) ini = m;
      if (m.isAfter(fim)) fim = m;
    }

    for (final t in e.transacoes) {
      considera(t.data);
    }
    for (final p in e.previstos) {
      final d = parseDataIso('${p.mes}-01');
      if (d != null) considera(d);
    }
    // Do mais recente para o mais antigo (no máximo 36 meses).
    final lista = <DateTime>[];
    for (var m = fim; !m.isBefore(ini) && lista.length < 36; m = DateTime(m.year, m.month - 1)) {
      lista.add(m);
    }
    _meses = lista;
    _sel.add(e.chave);
  }

  List<DateTime> get _escolhidos => _meses.where((m) => _sel.contains(chaveMes(m))).toList();

  Future<void> _gerar({required bool compartilhar}) async {
    final e = context.read<AppEstado>();
    final escolhidos = _escolhidos;
    if (escolhidos.isEmpty) return;
    setState(() => _gerando = true);
    try {
      final bytes = await RelatorioPdf.gerar(e, escolhidos);
      final nome = RelatorioPdf.nomeArquivo(escolhidos);
      if (compartilhar) {
        await Printing.sharePdf(bytes: bytes, filename: '$nome.pdf');
      } else {
        await Printing.layoutPdf(onLayout: (_) async => bytes, name: nome);
      }
    } catch (err) {
      if (mounted) avisar(context, 'Não consegui gerar o PDF: $err');
    } finally {
      if (mounted) setState(() => _gerando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = context.watch<AppEstado>();
    final escolhidos = _escolhidos;
    final tema = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Exportar relatório')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (escolhidos.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    'Arquivo: ${RelatorioPdf.nomeArquivo(escolhidos)}.pdf',
                    textAlign: TextAlign.center,
                    style: tema.bodySmall,
                  ),
                ),
              FilledButton.icon(
                onPressed: escolhidos.isEmpty || _gerando ? null : () => _gerar(compartilhar: true),
                icon: _gerando
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Lucide.fileText),
                label: Text(_gerando ? 'Gerando...' : 'Compartilhar PDF'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: escolhidos.isEmpty || _gerando ? null : () => _gerar(compartilhar: false),
                icon: const Icon(Lucide.upload),
                label: const Text('Visualizar / salvar no celular'),
              ),
            ],
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          Text(
            'Escolha os meses. O relatório traz resumo, gráficos, categorias, orçamento, cartões, parcelas e todos os lançamentos.',
            style: tema.bodySmall,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              ActionChip(
                label: const Text('Mês atual'),
                onPressed: () => setState(() {
                  _sel
                    ..clear()
                    ..add(chaveMes(DateTime.now()));
                }),
              ),
              ActionChip(
                label: const Text('Últimos 3 meses'),
                onPressed: () => setState(() {
                  _sel
                    ..clear()
                    ..addAll(_meses.take(3).map(chaveMes));
                }),
              ),
              ActionChip(
                label: Text(_sel.length == _meses.length ? 'Limpar' : 'Todos'),
                onPressed: () => setState(() {
                  if (_sel.length == _meses.length) {
                    _sel.clear();
                  } else {
                    _sel.addAll(_meses.map(chaveMes));
                  }
                }),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SaldoCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (var i = 0; i < _meses.length; i++) ...[
                  if (i > 0) const Divider(indent: 16),
                  _linhaMes(e, _meses[i]),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _linhaMes(AppEstado e, DateTime m) {
    final k = chaveMes(m);
    final n = e.doMes(m).length;
    return CheckboxListTile(
      value: _sel.contains(k),
      onChanged: (v) => setState(() => v == true ? _sel.add(k) : _sel.remove(k)),
      title: Text(fmtMesAno(m)),
      subtitle: Text(n == 0 ? 'Sem lançamentos' : '$n lançamentos'),
      activeColor: SaldoCores.primaria,
    );
  }
}
