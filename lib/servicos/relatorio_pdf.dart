import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../estado.dart';
import '../modelos.dart';
import '../util/formatos.dart';
import 'bancos.dart';

/// Gera o relatório financeiro em PDF para um ou mais meses.
class RelatorioPdf {
  static const _verde = PdfColor(23 / 255, 107 / 255, 80 / 255);
  static const _verdeClaro = PdfColor(221 / 255, 242 / 255, 230 / 255);
  static const _texto = PdfColor(24 / 255, 35 / 255, 30 / 255);
  static const _sec = PdfColor(91 / 255, 104 / 255, 98 / 255);
  static const _borda = PdfColor(229 / 255, 235 / 255, 231 / 255);
  static const _trilho = PdfColor(238 / 255, 243 / 255, 239 / 255);
  static const _alerta = PdfColor(180 / 255, 83 / 255, 63 / 255);
  static const _grafite = PdfColor(140 / 255, 151 / 255, 145 / 255);

  // ------------------------------------------------------------ nome do arquivo

  static String _semAcento(String s) {
    const de = 'áàâãäéèêëíìîïóòôõöúùûüçÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇ';
    const para = 'aaaaaeeeeiiiiooooouuuucAAAAAEEEEIIIIOOOOOUUUUC';
    final b = StringBuffer();
    for (final c in s.split('')) {
      final i = de.indexOf(c);
      b.write(i >= 0 ? para[i] : c);
    }
    return b.toString();
  }

  static String _nomeMes(DateTime m) => _semAcento(fmtMesAno(m).split(' ').first);

  /// "Relatorio_Dezembro_2026" (um mês) ou "Relatorio_Outubro_a_Dezembro_2026".
  static String nomeArquivo(List<DateTime> meses) {
    final l = [...meses]..sort();
    final a = l.first, b = l.last;
    if (l.length == 1) return 'Relatorio_${_nomeMes(a)}_${a.year}';
    if (a.year == b.year) return 'Relatorio_${_nomeMes(a)}_a_${_nomeMes(b)}_${a.year}';
    return 'Relatorio_${_nomeMes(a)}_${a.year}_a_${_nomeMes(b)}_${b.year}';
  }

  // ------------------------------------------------------------ formatação

  static String _m(double v) => fmtMoeda(v).replaceAll('\u00a0', ' ');
  static String _titMes(DateTime m) => fmtMesAno(m);
  static PdfColor _cor(int argb) => PdfColor.fromInt(argb);

  static String _variacao(double atual, double anterior) {
    if (anterior <= 0) return '';
    final p = (atual - anterior) / anterior * 100;
    return '${p >= 0 ? '+' : ''}${p.toStringAsFixed(0)}% vs. mês anterior';
  }

  // ------------------------------------------------------------ geração

  static Future<Uint8List> gerar(AppEstado e, List<DateTime> selecionados) async {
    final meses = [...selecionados]..sort();
    final regular = pw.Font.ttf(await rootBundle.load('assets/fonts/Inter-Regular.ttf'));
    final negrito = pw.Font.ttf(await rootBundle.load('assets/fonts/Inter-Bold.ttf'));
    final doc = pw.Document(
      title: nomeArquivo(meses),
      author: 'Saldo',
      theme: pw.ThemeData.withFont(base: regular, bold: negrito),
    );

    final corpo = <pw.Widget>[];
    if (meses.length > 1) {
      corpo.addAll(_resumoPeriodo(e, meses));
    }
    for (var i = 0; i < meses.length; i++) {
      if (i > 0 || meses.length > 1) corpo.add(pw.NewPage());
      corpo.addAll(_secaoMes(e, meses[i]));
    }
    if (e.metas.isNotEmpty) corpo.addAll(_metas(e));

    final geradoEm = fmtData(DateTime.now());
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(34, 34, 34, 40),
      footer: (ctx) => pw.Container(
        padding: const pw.EdgeInsets.only(top: 8),
        decoration: const pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: _borda, width: 0.6))),
        child: pw.Row(
          children: [
            pw.Text('Saldo · Relatório gerado em $geradoEm', style: const pw.TextStyle(fontSize: 8, color: _grafite)),
            pw.Spacer(),
            pw.Text('Página ${ctx.pageNumber} de ${ctx.pagesCount}',
                style: const pw.TextStyle(fontSize: 8, color: _grafite)),
          ],
        ),
      ),
      build: (ctx) => corpo,
    ));
    return doc.save();
  }

  // ------------------------------------------------------------ blocos básicos

  static pw.Widget _cabecalho(String titulo, String sub) => pw.Container(
        margin: const pw.EdgeInsets.only(bottom: 14),
        padding: const pw.EdgeInsets.all(16),
        decoration: pw.BoxDecoration(color: _verde, borderRadius: pw.BorderRadius.circular(12)),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('Saldo', style: pw.TextStyle(fontSize: 11, color: _verdeClaro, fontWeight: pw.FontWeight.bold)),
                  pw.SizedBox(height: 4),
                  pw.Text(titulo,
                      style: pw.TextStyle(fontSize: 22, color: PdfColors.white, fontWeight: pw.FontWeight.bold)),
                ],
              ),
            ),
            pw.Text(sub, style: const pw.TextStyle(fontSize: 10, color: _verdeClaro)),
          ],
        ),
      );

  static pw.Widget _secao(String t) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 18, bottom: 8),
        child: pw.Text(t, style: pw.TextStyle(fontSize: 12.5, fontWeight: pw.FontWeight.bold, color: _texto)),
      );

  static pw.Widget _kpi(String rotulo, String valor, {PdfColor cor = _texto, String? nota}) => pw.Expanded(
        child: pw.Container(
          margin: const pw.EdgeInsets.only(right: 8),
          padding: const pw.EdgeInsets.all(11),
          decoration: pw.BoxDecoration(
            borderRadius: pw.BorderRadius.circular(10),
            border: pw.Border.all(color: _borda, width: 0.8),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(rotulo, style: const pw.TextStyle(fontSize: 8.5, color: _sec)),
              pw.SizedBox(height: 4),
              pw.Text(valor, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: cor)),
              if (nota != null && nota.isNotEmpty) ...[
                pw.SizedBox(height: 3),
                pw.Text(nota, style: const pw.TextStyle(fontSize: 7.5, color: _sec)),
              ],
            ],
          ),
        ),
      );

  static pw.Widget _barraH(double pct, PdfColor cor, {double largura = 200, double altura = 6}) {
    final p = pct.clamp(0.0, 1.0).toDouble();
    return pw.Container(
      width: largura,
      height: altura,
      alignment: pw.Alignment.centerLeft,
      decoration: pw.BoxDecoration(color: _trilho, borderRadius: pw.BorderRadius.circular(altura)),
      child: pw.Container(
        width: largura * p,
        height: altura,
        decoration: pw.BoxDecoration(color: cor, borderRadius: pw.BorderRadius.circular(altura)),
      ),
    );
  }

  static pw.Widget _tabela(
    List<String> cab,
    List<List<String>> linhas, {
    Map<int, pw.TableColumnWidth>? larguras,
    Set<int> direita = const {},
    bool ultimaEmNegrito = false,
  }) {
    pw.Widget celula(String t, int c, {bool negrito = false, bool cabecalho = false}) => pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 4.5, horizontal: 5),
          child: pw.Text(
            t,
            maxLines: 2,
            textAlign: direita.contains(c) ? pw.TextAlign.right : pw.TextAlign.left,
            style: pw.TextStyle(
              fontSize: cabecalho ? 8 : 8.5,
              fontWeight: (negrito || cabecalho) ? pw.FontWeight.bold : pw.FontWeight.normal,
              color: cabecalho ? _verde : _texto,
            ),
          ),
        );

    return pw.Table(
      columnWidths: larguras,
      border: const pw.TableBorder(horizontalInside: pw.BorderSide(color: _borda, width: 0.5)),
      children: [
        pw.TableRow(
          repeat: true,
          decoration: const pw.BoxDecoration(color: _verdeClaro),
          children: [for (var c = 0; c < cab.length; c++) celula(cab[c], c, cabecalho: true)],
        ),
        for (var r = 0; r < linhas.length; r++)
          pw.TableRow(
            children: [
              for (var c = 0; c < cab.length; c++)
                celula(linhas[r][c], c, negrito: ultimaEmNegrito && r == linhas.length - 1),
            ],
          ),
      ],
    );
  }

  /// Barras verticais agrupadas (receitas x despesas).
  static pw.Widget _barrasVerticais(List<({String rotulo, double a, double b})> dados) {
    const altura = 90.0;
    var maximo = 0.0;
    for (final d in dados) {
      if (d.a > maximo) maximo = d.a;
      if (d.b > maximo) maximo = d.b;
    }
    if (maximo <= 0) maximo = 1;
    final largura = dados.length > 8 ? 7.0 : 12.0;
    pw.Widget barra(double v, PdfColor cor) => pw.Container(
          width: largura,
          height: v <= 0 ? 0.5 : (v / maximo * altura).clamp(1.0, altura).toDouble(),
          decoration: pw.BoxDecoration(
            color: cor,
            borderRadius: pw.BorderRadius.circular(2),
          ),
        );

    return pw.Column(
      children: [
        pw.SizedBox(
          height: altura + 4,
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              for (final d in dados)
                pw.Expanded(
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.center,
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [barra(d.a, _verde), pw.SizedBox(width: 2), barra(d.b, _grafite)],
                  ),
                ),
            ],
          ),
        ),
        pw.Container(height: 0.6, color: _borda),
        pw.SizedBox(height: 4),
        pw.Row(
          children: [
            for (final d in dados)
              pw.Expanded(
                child: pw.Text(d.rotulo,
                    textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 7.5, color: _sec)),
              ),
          ],
        ),
        pw.SizedBox(height: 8),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.center,
          children: [
            pw.Container(width: 8, height: 8, color: _verde),
            pw.SizedBox(width: 4),
            pw.Text('Receitas', style: const pw.TextStyle(fontSize: 8, color: _sec)),
            pw.SizedBox(width: 14),
            pw.Container(width: 8, height: 8, color: _grafite),
            pw.SizedBox(width: 4),
            pw.Text('Despesas', style: const pw.TextStyle(fontSize: 8, color: _sec)),
          ],
        ),
      ],
    );
  }

  static List<({String rotulo, double a, double b})> _serie(AppEstado e, List<DateTime> meses) => [
        for (final m in meses) (rotulo: fmtMesCurto(m), a: e.entradas(m), b: e.saidas(m)),
      ];

  /// Gastos por categoria como barras horizontais coloridas.
  static pw.Widget _categorias(AppEstado e, Map<String, double> gastos) {
    final total = gastos.values.fold(0.0, (s, v) => s + v);
    final itens = gastos.entries.toList();
    final visiveis = itens.take(9).toList();
    final resto = itens.skip(9).fold(0.0, (s, x) => s + x.value);
    return pw.Column(
      children: [
        for (final x in visiveis) _linhaCategoria(x.key, x.value, total, _cor(e.corCategoria(x.key).toARGB32())),
        if (resto > 0) _linhaCategoria('Outras categorias', resto, total, _grafite),
      ],
    );
  }

  static pw.Widget _linhaCategoria(String nome, double valor, double total, PdfColor cor) {
    final pct = total <= 0 ? 0.0 : valor / total;
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 3.5),
      child: pw.Row(
        children: [
          pw.Container(width: 8, height: 8, decoration: pw.BoxDecoration(color: cor, shape: pw.BoxShape.circle)),
          pw.SizedBox(width: 6),
          pw.SizedBox(width: 120, child: pw.Text(nome, maxLines: 1, style: const pw.TextStyle(fontSize: 9))),
          _barraH(pct, cor, largura: 210),
          pw.Spacer(),
          pw.Text('${(pct * 100).toStringAsFixed(0)}%', style: const pw.TextStyle(fontSize: 8.5, color: _sec)),
          pw.SizedBox(width: 10),
          pw.SizedBox(
            width: 70,
            child: pw.Text(_m(valor),
                textAlign: pw.TextAlign.right,
                style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------ resumo de vários meses

  static List<pw.Widget> _resumoPeriodo(AppEstado e, List<DateTime> meses) {
    final ini = meses.first, fim = meses.last;
    var ent = 0.0, sai = 0.0;
    final porCategoria = <String, double>{};
    for (final m in meses) {
      ent += e.entradas(m);
      sai += e.saidas(m);
      e.gastosPorCategoria(m).forEach((k, v) => porCategoria[k] = (porCategoria[k] ?? 0) + v);
    }
    final ordenado = porCategoria.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final saldo = ent - sai;

    return [
      _cabecalho('Resumo do período', '${_titMes(ini)} a ${_titMes(fim)}'),
      pw.Row(children: [
        _kpi('Receitas no período', _m(ent), cor: _verde),
        _kpi('Despesas no período', _m(sai)),
        _kpi('Saldo do período', _m(saldo), cor: saldo < 0 ? _alerta : _verde),
        _kpi('Média de despesas/mês', _m(sai / meses.length)),
      ]),
      _secao('Receitas e despesas por mês'),
      _barrasVerticais(_serie(e, meses)),
      _secao('Mês a mês'),
      _tabela(
        ['Mês', 'Receitas', 'Despesas', 'Saldo'],
        [
          for (final m in meses)
            [_titMes(m), _m(e.entradas(m)), _m(e.saidas(m)), _m(e.entradas(m) - e.saidas(m))],
          ['Total', _m(ent), _m(sai), _m(saldo)],
        ],
        direita: {1, 2, 3},
        ultimaEmNegrito: true,
      ),
      _secao('Onde mais gastou no período'),
      _categorias(e, {for (final x in ordenado) x.key: x.value}),
    ];
  }

  // ------------------------------------------------------------ um mês

  static List<pw.Widget> _secaoMes(AppEstado e, DateTime m) {
    final chave = chaveMes(m);
    final ent = e.entradas(m);
    final sai = e.saidas(m);
    final saldo = ent - sai;
    final anterior = DateTime(m.year, m.month - 1);
    final entAnt = e.entradas(anterior);
    final saiAnt = e.saidas(anterior);
    final lancamentos = e.doMes(m);
    final poupanca = ent > 0 ? '${(saldo / ent * 100).toStringAsFixed(0)}% da receita' : '';
    final gastos = e.gastosPorCategoria(m);

    final w = <pw.Widget>[
      _cabecalho(_titMes(m), '${lancamentos.length} lançamentos'),
      pw.Row(children: [
        _kpi('Receitas', _m(ent), cor: _verde, nota: _variacao(ent, entAnt)),
        _kpi('Despesas', _m(sai), nota: _variacao(sai, saiAnt)),
        _kpi('Saldo do mês', _m(saldo), cor: saldo < 0 ? _alerta : _verde, nota: saldo > 0 ? 'Poupou $poupanca' : ''),
      ]),
    ];

    if (lancamentos.isEmpty) {
      w.add(pw.Padding(
        padding: const pw.EdgeInsets.only(top: 24),
        child: pw.Text('Nenhum lançamento neste mês.', style: const pw.TextStyle(fontSize: 10, color: _sec)),
      ));
    }

    // Evolução dos últimos 6 meses até este.
    final ultimos = [for (var i = 5; i >= 0; i--) DateTime(m.year, m.month - i)];
    w
      ..add(_secao('Evolução nos últimos 6 meses'))
      ..add(_barrasVerticais(_serie(e, ultimos)));

    // Categorias.
    if (gastos.isNotEmpty) {
      w
        ..add(_secao('Para onde foi o dinheiro'))
        ..add(_categorias(e, gastos));
    }

    // Gastos por dia.
    final dias = DateTime(m.year, m.month + 1, 0).day;
    final porDia = List<double>.filled(dias, 0);
    for (final t in lancamentos) {
      if (!t.entrada && e.contaNoResumo(t)) porDia[t.data.day - 1] += -t.valor;
    }
    if (porDia.any((v) => v > 0)) {
      final maxDia = porDia.reduce((a, b) => a > b ? a : b);
      w
        ..add(_secao('Gastos por dia'))
        ..add(pw.SizedBox(
          height: 70,
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              for (final v in porDia)
                pw.Expanded(
                  child: pw.Align(
                    alignment: pw.Alignment.bottomCenter,
                    child: pw.Container(
                      width: 6,
                      height: v <= 0 ? 0.5 : (v / maxDia * 66).clamp(1.0, 66.0).toDouble(),
                      color: _verde,
                    ),
                  ),
                ),
            ],
          ),
        ))
        ..add(pw.Container(height: 0.6, color: _borda))
        ..add(pw.SizedBox(height: 3))
        ..add(pw.Row(children: [
          for (var d = 1; d <= dias; d++)
            pw.Expanded(
              child: pw.Text(
                (d == 1 || d % 5 == 0) ? '$d' : '',
                textAlign: pw.TextAlign.center,
                style: const pw.TextStyle(fontSize: 6.5, color: _sec),
              ),
            ),
        ]))
        ..add(pw.SizedBox(height: 4))
        ..add(pw.Text(
          'Maior gasto em um dia: ${_m(maxDia)} (dia ${porDia.indexOf(maxDia) + 1}) · média diária: ${_m(sai / dias)}',
          style: const pw.TextStyle(fontSize: 8, color: _sec),
        ));
    }

    // Orçamento.
    final comOrcamento = e.orcamentos.entries.where((x) => x.value > 0).toList();
    if (comOrcamento.isNotEmpty) {
      w.add(_secao('Orçamento por categoria'));
      for (final o in comOrcamento) {
        final g = gastos[o.key] ?? 0;
        final pct = g / o.value;
        final estourou = pct > 1;
        w.add(pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 3.5),
          child: pw.Row(
            children: [
              pw.SizedBox(width: 120, child: pw.Text(o.key, maxLines: 1, style: const pw.TextStyle(fontSize: 9))),
              _barraH(pct, estourou ? _alerta : _verde, largura: 210),
              pw.Spacer(),
              pw.Text(
                '${_m(g)} de ${_m(o.value)}',
                style: pw.TextStyle(fontSize: 8.5, color: estourou ? _alerta : _texto),
              ),
            ],
          ),
        ));
      }
    }

    // Previsto x realizado.
    final previstos = e.previstos.where((p) => p.ativoEm(chave)).toList();
    if (previstos.isNotEmpty) {
      double soma(bool entrada, {bool? pagos}) => previstos
          .where((p) => p.entrada == entrada && (pagos == null || p.pagoEm(chave) == pagos))
          .fold(0.0, (s, p) => s + p.valor.abs());
      w
        ..add(_secao('Previsto do mês'))
        ..add(_tabela(
          ['', 'Previsto', 'Já realizado', 'Pendente'],
          [
            ['Entradas', _m(soma(true)), _m(soma(true, pagos: true)), _m(soma(true, pagos: false))],
            ['Saídas', _m(soma(false)), _m(soma(false, pagos: true)), _m(soma(false, pagos: false))],
          ],
          direita: {1, 2, 3},
        ));
    }

    // Contas (banco + tipo).
    final porConta = <String, ({double ent, double sai, int n})>{};
    for (final t in lancamentos) {
      if (!e.contaNoResumo(t)) continue;
      final k = t.conta.isEmpty ? 'Sem conta' : t.conta;
      final a = porConta[k] ?? (ent: 0.0, sai: 0.0, n: 0);
      porConta[k] = (
        ent: a.ent + (t.entrada ? t.valor : 0),
        sai: a.sai + (t.entrada ? 0 : -t.valor),
        n: a.n + 1,
      );
    }
    if (porConta.isNotEmpty) {
      final ordem = porConta.entries.toList()..sort((a, b) => b.value.sai.compareTo(a.value.sai));
      w
        ..add(_secao('Por banco e tipo de transação'))
        ..add(_tabela(
          ['Conta', 'Entradas', 'Saídas', 'Lançamentos'],
          [for (final x in ordem) [x.key, _m(x.value.ent), _m(x.value.sai), '${x.value.n}']],
          direita: {1, 2, 3},
        ));
    }

    // Cartões de crédito.
    final cartoes = e.cartoes();
    if (cartoes.isNotEmpty) {
      w.add(_secao('Cartões de crédito'));
      for (final b in cartoes) {
        final compras = lancamentos
            .where((t) => t.credito && t.banco == b && e.contaNoResumo(t))
            .fold(0.0, (s, t) => s - t.valor);
        final futuras = e.previstos
            .where((p) => p.credito && p.banco == b && p.parcelada && p.valor < 0 && p.mes.compareTo(chave) >= 0)
            .fold(0.0, (s, p) => s - p.valor);
        final limite = e.limitesCartao[b] ?? 0;
        final usado = compras + futuras;
        final cor = _cor(corBanco(b).toARGB32());
        w.add(pw.Container(
          margin: const pw.EdgeInsets.only(bottom: 8),
          padding: const pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(
            borderRadius: pw.BorderRadius.circular(10),
            border: pw.Border.all(color: _borda, width: 0.8),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(children: [
                pw.Container(width: 9, height: 9, decoration: pw.BoxDecoration(color: cor, shape: pw.BoxShape.circle)),
                pw.SizedBox(width: 6),
                pw.Text('$b Crédito', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                pw.Spacer(),
                pw.Text(limite > 0 ? 'Limite ${_m(limite)}' : 'Limite não definido',
                    style: const pw.TextStyle(fontSize: 8.5, color: _sec)),
              ]),
              pw.SizedBox(height: 7),
              if (limite > 0) ...[
                _barraH(usado / limite, usado > limite ? _alerta : cor, largura: 480),
                pw.SizedBox(height: 6),
              ],
              pw.Row(children: [
                pw.Text('Compras no mês: ${_m(compras)}', style: const pw.TextStyle(fontSize: 8.5)),
                pw.SizedBox(width: 14),
                pw.Text('Parcelas futuras: ${_m(futuras)}', style: const pw.TextStyle(fontSize: 8.5)),
                pw.Spacer(),
                if (limite > 0)
                  pw.Text(
                    usado > limite
                        ? 'Acima do limite em ${_m(usado - limite)}'
                        : 'Disponível ${_m(limite - usado)}',
                    style: pw.TextStyle(
                      fontSize: 8.5,
                      fontWeight: pw.FontWeight.bold,
                      color: usado > limite ? _alerta : _verde,
                    ),
                  ),
              ]),
            ],
          ),
        ));
      }
    }

    // Próximas parcelas.
    final proximas = <List<String>>[];
    for (var i = 1; i <= 6; i++) {
      final alvo = DateTime(m.year, m.month + i);
      final k = chaveMes(alvo);
      final v = e.previstos
          .where((p) => p.parcelada && p.valor < 0 && p.mes == k)
          .fold(0.0, (s, p) => s - p.valor);
      if (v > 0) proximas.add([_titMes(alvo), _m(v)]);
    }
    if (proximas.isNotEmpty) {
      w
        ..add(_secao('Parcelas já comprometidas nos próximos meses'))
        ..add(_tabela(['Mês', 'Parcelas a pagar'], proximas, direita: {1}));
    }

    // Maiores despesas.
    final maiores = lancamentos.where((t) => !t.entrada && e.contaNoResumo(t)).toList()
      ..sort((a, b) => a.valor.compareTo(b.valor));
    if (maiores.isNotEmpty) {
      w
        ..add(_secao('Maiores despesas'))
        ..add(_linhasTransacoes(maiores.take(8).toList()));
    }

    // Todos os lançamentos.
    if (lancamentos.isNotEmpty) {
      w
        ..add(_secao('Todos os lançamentos'))
        ..add(_linhasTransacoes(lancamentos));
    }
    return w;
  }

  static pw.Widget _linhasTransacoes(List<Transacao> lista) => _tabela(
        ['Data', 'Descrição', 'Categoria', 'Conta', 'Valor'],
        [
          for (final t in lista)
            [
              fmtData(t.data),
              t.parcelada ? '${t.descricao} (${t.parcelaTexto})' : t.descricao,
              t.categoria,
              t.conta,
              _m(t.valor),
            ],
        ],
        larguras: {
          0: const pw.FixedColumnWidth(54),
          1: const pw.FlexColumnWidth(3.2),
          2: const pw.FlexColumnWidth(1.6),
          3: const pw.FlexColumnWidth(1.6),
          4: const pw.FixedColumnWidth(66),
        },
        direita: {4},
      );

  // ------------------------------------------------------------ metas

  static List<pw.Widget> _metas(AppEstado e) => [
        _secao('Metas de economia'),
        for (final x in e.metas)
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 3.5),
            child: pw.Row(
              children: [
                pw.SizedBox(width: 150, child: pw.Text(x.nome, maxLines: 1, style: const pw.TextStyle(fontSize: 9))),
                _barraH(x.alvo <= 0 ? 0 : x.atual / x.alvo, _verde, largura: 200),
                pw.Spacer(),
                pw.Text('${_m(x.atual)} de ${_m(x.alvo)}', style: const pw.TextStyle(fontSize: 8.5)),
              ],
            ),
          ),
      ];
}
