import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../estado.dart';
import '../servicos/bancos.dart';
import '../tema/icones.dart';
import '../tema/saldo_tema.dart';
import '../util/formatos.dart';
import 'comum.dart';
import 'exportar.dart';

class ResumoTela extends StatelessWidget {
  const ResumoTela({super.key});

  Future<void> _sync(BuildContext context) async {
    try {
      final msg = await context.read<AppEstado>().sincronizar();
      if (context.mounted) avisar(context, msg);
    } catch (err) {
      if (context.mounted) avisar(context, 'Falha ao sincronizar: ${err.toString().replaceFirst('Exception: ', '')}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = context.watch<AppEstado>();
    final ent = e.entradas();
    final sai = e.saidas();
    final saldo = ent - sai;
    final prev = e.resumoPrevisto();
    final gastos = e.gastosPorCategoria();
    final alertas = e.alertasOrcamento();
    final temPrevisto = prev.entradas > 0 || prev.saidas > 0;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            Row(
              children: [
                const SaldoLogo(),
                const Spacer(),
                BotaoIcone(
                  icone: Lucide.fileText,
                  dica: 'Exportar relatório em PDF',
                  onTap: () => abrirExportacao(context),
                ),
                const SizedBox(width: 8),
                if (e.planilhaUrl.isNotEmpty)
                  BotaoIcone(
                    icone: e.erroSync == null ? Lucide.cloud : Lucide.cloudOff,
                    dica: e.erroSync == null ? 'Enviar para a planilha' : 'Falha na última sincronização',
                    onTap: e.sincronizando ? null : () => _sync(context),
                    filho: e.sincronizando
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : null,
                  ),
              ],
            ),
            const SizedBox(height: 16),
            const MesSeletor(centralizado: false),
            const SizedBox(height: 8),
            _CartaoSaldo(
              saldo: saldo,
              entradas: ent,
              saidas: sai,
              projecao: temPrevisto ? saldo + prev.aReceber - prev.aPagar : null,
            ),
            if (temPrevisto) _CartaoPrevisto(prev),
            const _SecaoCartoes(),
            if (alertas.isNotEmpty) ...[
              const TituloSecao('Atenção ao orçamento'),
              for (final a in alertas) _CartaoAlerta(a),
            ],
            const TituloSecao('Para onde foi seu dinheiro'),
            if (gastos.isEmpty)
              const SaldoCard(
                child: Vazio(Lucide.chartPie, 'Nenhuma despesa neste mês.\nImporte um extrato ou adicione um lançamento.'),
              )
            else
              _GraficoCategorias(gastos),
            const TituloSecao('Evolução'),
            const _GraficoMeses(),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ saldo

class _CartaoSaldo extends StatelessWidget {
  final double saldo;
  final double entradas;
  final double saidas;
  final double? projecao;
  const _CartaoSaldo({required this.saldo, required this.entradas, required this.saidas, this.projecao});

  @override
  Widget build(BuildContext context) {
    const branco70 = Color(0xB3FFFFFF);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
      decoration: BoxDecoration(
        color: SaldoCores.primaria,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(color: Color(0x26176B50), blurRadius: 28, offset: Offset(0, 12)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Saldo do mês', style: TextStyle(color: branco70, fontSize: 14, fontWeight: FontWeight.w500)),
          const SizedBox(height: 8),
          ValorAnimado(saldo, tamanho: 38, cor: Colors.white),
          if (projecao != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Lucide.calendarClock, size: 14, color: branco70),
                const SizedBox(width: 6),
                const Text('Projeção para o fim do mês  ', style: TextStyle(color: branco70, fontSize: 13)),
                Valor(projecao!, tamanho: 13, cor: Colors.white),
              ],
            ),
          ],
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(child: _Indicador(icone: Lucide.arrowDownLeft, rotulo: 'Receitas', valor: entradas)),
              const SizedBox(width: 10),
              Expanded(child: _Indicador(icone: Lucide.arrowUpRight, rotulo: 'Despesas', valor: saidas)),
            ],
          ),
        ],
      ),
    );
  }
}

class _Indicador extends StatelessWidget {
  final IconData icone;
  final String rotulo;
  final double valor;
  const _Indicador({required this.icone, required this.rotulo, required this.valor});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0x1AFFFFFF),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(color: SaldoCores.primariaClara, borderRadius: BorderRadius.circular(10)),
            child: Icon(icone, size: 16, color: SaldoCores.primaria),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(rotulo, style: const TextStyle(color: Color(0xB3FFFFFF), fontSize: 12)),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Valor(valor, tamanho: 14.5, cor: Colors.white),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ cartões

Future<void> _editarLimite(BuildContext context, String banco) async {
  final e = context.read<AppEstado>();
  final v = await pedirValor(
    context,
    'Limite do $banco Crédito',
    inicial: e.limitesCartao[banco],
    ajuda: 'Digite 0 para remover o limite',
  );
  if (v != null) e.definirLimite(banco, v);
}

Future<void> _adicionarCartao(BuildContext context) async {
  var banco = '';
  final escolhido = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => StatefulBuilder(
      builder: (c, setSt) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Novo cartão de crédito', style: Theme.of(c).textTheme.titleMedium),
              const SizedBox(height: 14),
              SeletorConta(banco: banco, meio: '', aoMudarBanco: (b) => setSt(() => banco = b)),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: banco.isEmpty ? null : () => Navigator.pop(c, banco),
                  child: const Text('Definir limite'),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  if (escolhido != null && context.mounted) await _editarLimite(context, escolhido);
}

class _SecaoCartoes extends StatelessWidget {
  const _SecaoCartoes();

  @override
  Widget build(BuildContext context) {
    final e = context.watch<AppEstado>();
    final cartoes = e.cartoes();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TituloSecao(
          'Cartões de crédito',
          acao: TextButton.icon(
            onPressed: () => _adicionarCartao(context),
            icon: const Icon(Lucide.plus, size: 16),
            label: const Text('Cartão'),
          ),
        ),
        if (cartoes.isEmpty)
          const SaldoCard(
            child: Vazio(
              Lucide.creditCard,
              'Importe uma fatura ou extrato com compras no crédito, ou toque em "+ Cartão" para cadastrar o limite.',
            ),
          )
        else ...[
          for (final b in cartoes) _CartaoCredito(banco: b),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
            child: Text(
              'Usado = compras no crédito do mês + parcelas futuras já identificadas. Toque no cartão para ajustar o limite.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ],
    );
  }
}

class _CartaoCredito extends StatelessWidget {
  final String banco;
  const _CartaoCredito({required this.banco});

  @override
  Widget build(BuildContext context) {
    final e = context.watch<AppEstado>();
    final t = Theme.of(context).textTheme;
    final cor = corBanco(banco);
    final limite = e.limitesCartao[banco] ?? 0;
    final compras = e.compraCreditoMes(banco);
    final futuras = e.parcelasFuturas(banco);
    final usado = compras + futuras;
    final disponivel = limite - usado;
    final estourou = limite > 0 && usado > limite;
    final corBarra = estourou ? SaldoCores.alerta : cor;

    return SaldoCard(
      onTap: () => _editarLimite(context, banco),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SeloBanco(banco),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$banco Crédito', style: t.titleSmall),
                    Text(
                      estourou ? 'Acima do limite' : (limite > 0 ? 'Limite ${fmtMoeda(limite)}' : 'Limite não definido'),
                      style: t.bodySmall?.copyWith(color: estourou ? SaldoCores.alerta : null),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Valor(usado, tamanho: 16, peso: FontWeight.w700),
                  Text('usado', style: t.bodySmall),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (limite > 0) ...[
            BarraProgresso(usado / limite, cor: corBarra),
            const SizedBox(height: 10),
            Row(
              children: [
                Text('Disponível', style: t.bodySmall),
                const Spacer(),
                Valor(disponivel, tamanho: 14, peso: FontWeight.w600, cor: estourou ? SaldoCores.alerta : cor),
              ],
            ),
          ] else
            Row(
              children: [
                Icon(Lucide.pencil, size: 14, color: cor),
                const SizedBox(width: 6),
                Text('Definir limite', style: t.labelLarge?.copyWith(color: cor)),
              ],
            ),
          if (futuras > 0) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Text('Parcelas futuras', style: t.bodySmall),
                const Spacer(),
                Valor(futuras, tamanho: 13, cor: SaldoCores.textoSecundario),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ previsto

class _CartaoPrevisto extends StatelessWidget {
  final ResumoPrevisto prev;
  const _CartaoPrevisto(this.prev);

  @override
  Widget build(BuildContext context) {
    final pagas = prev.saidas - prev.aPagar;
    final pct = prev.saidas <= 0 ? 1.0 : pagas / prev.saidas;
    return SaldoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Contas do mês', style: Theme.of(context).textTheme.titleSmall),
              const Spacer(),
              Text(
                prev.saidas <= 0 ? 'Sem contas previstas' : '${(pct * 100).round()}% pago',
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ],
          ),
          const SizedBox(height: 12),
          BarraProgresso(pct),
          const SizedBox(height: 14),
          LinhaValor('Ainda a receber', prev.aReceber, cor: prev.aReceber > 0 ? corEntrada : null),
          LinhaValor('Ainda a pagar', prev.aPagar),
          const Padding(padding: EdgeInsets.symmetric(vertical: 6), child: Divider()),
          LinhaValor('Saldo previsto', prev.entradas - prev.saidas, destaque: true),
        ],
      ),
    );
  }
}

class _CartaoAlerta extends StatelessWidget {
  final AlertaOrcamento a;
  const _CartaoAlerta(this.a);

  @override
  Widget build(BuildContext context) {
    final estourou = a.gasto > a.limite;
    final cor = estourou ? SaldoCores.alerta : SaldoCores.atencao;
    return SaldoCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          IconeCategoria(a.categoria),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(a.categoria, style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 6),
                BarraProgresso(a.gasto / a.limite, cor: cor, altura: 5),
                const SizedBox(height: 6),
                Text(
                  estourou
                      ? 'Passou ${fmtMoeda(a.gasto - a.limite)} do limite'
                      : '${(a.gasto / a.limite * 100).round()}% do limite de ${fmtMoeda(a.limite)}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: estourou ? cor : null),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ categorias

class _GraficoCategorias extends StatefulWidget {
  final Map<String, double> dados;
  const _GraficoCategorias(this.dados);

  @override
  State<_GraficoCategorias> createState() => _GraficoCategoriasState();
}

class _GraficoCategoriasState extends State<_GraficoCategorias> {
  int _tocado = -1;

  @override
  Widget build(BuildContext context) {
    final e = context.read<AppEstado>();
    final total = widget.dados.values.fold(0.0, (s, v) => s + v);
    final lista = widget.dados.entries.toList();
    final itens = lista.take(5).toList();
    final resto = lista.skip(5).fold(0.0, (s, x) => s + x.value);
    if (resto > 0) itens.add(MapEntry('Demais', resto));

    Color cor(String c) => c == 'Demais' ? SaldoCores.bordaForte : e.corCategoria(c);
    final destaque = (_tocado >= 0 && _tocado < itens.length) ? itens[_tocado] : null;

    return SaldoCard(
      child: Column(
        children: [
          SizedBox(
            height: 196,
            child: Stack(
              alignment: Alignment.center,
              children: [
                PieChart(
                  PieChartData(
                    sectionsSpace: 3,
                    centerSpaceRadius: 70,
                    startDegreeOffset: -90,
                    pieTouchData: PieTouchData(
                      touchCallback: (evento, resp) {
                        if (!evento.isInterestedForInteractions || resp?.touchedSection == null) {
                          if (_tocado != -1) setState(() => _tocado = -1);
                          return;
                        }
                        setState(() => _tocado = resp!.touchedSection!.touchedSectionIndex);
                      },
                    ),
                    sections: [
                      for (var i = 0; i < itens.length; i++)
                        PieChartSectionData(
                          value: itens[i].value,
                          color: cor(itens[i].key),
                          radius: i == _tocado ? 22 : 18,
                          showTitle: false,
                        ),
                    ],
                  ),
                ),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: Column(
                    key: ValueKey(destaque?.key ?? 'total'),
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(destaque?.key ?? 'Total gasto', style: Theme.of(context).textTheme.bodySmall),
                      const SizedBox(height: 4),
                      Valor(destaque?.value ?? total, tamanho: 18, peso: FontWeight.w700),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          for (var i = 0; i < itens.length; i++) ...[
            if (i > 0) const SizedBox(height: 14),
            Row(
              children: [
                itens[i].key == 'Demais'
                    ? Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(color: SaldoCores.trilho, borderRadius: BorderRadius.circular(12)),
                        child: const Icon(Lucide.ellipsis, size: 18, color: SaldoCores.textoSecundario),
                      )
                    : IconeCategoria(itens[i].key, tamanho: 36),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(itens[i].key,
                                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                          ),
                          Valor(itens[i].value, tamanho: 14),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(child: BarraProgresso(itens[i].value / total, cor: cor(itens[i].key), altura: 4)),
                          SizedBox(
                            width: 40,
                            child: Text(
                              '${(itens[i].value / total * 100).round()}%',
                              textAlign: TextAlign.right,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ evolução

class _GraficoMeses extends StatelessWidget {
  const _GraficoMeses();

  String _compacto(double v) {
    if (v >= 1000) return '${(v / 1000).toStringAsFixed(v >= 10000 ? 0 : 1).replaceAll('.', ',')} mil';
    return v.toStringAsFixed(0);
  }

  @override
  Widget build(BuildContext context) {
    final e = context.watch<AppEstado>();
    final meses = [for (var i = 5; i >= 0; i--) DateTime(e.mes.year, e.mes.month - i)];
    final ent = meses.map((m) => e.entradas(m)).toList();
    final sai = meses.map((m) => e.saidas(m)).toList();
    final maior = [...ent, ...sai].fold(0.0, max);
    if (maior == 0) {
      return const SaldoCard(child: Vazio(Lucide.chartColumn, 'Seu histórico aparece aqui conforme você registra os meses.'));
    }
    final passo = _passo(maior);

    return SaldoCard(
      padding: const EdgeInsets.fromLTRB(16, 20, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(left: 4, bottom: 16),
            child: Row(
              children: [
                _Legenda(corEntrada, 'Receitas'),
                SizedBox(width: 16),
                _Legenda(SaldoCores.graficoDespesa, 'Despesas'),
              ],
            ),
          ),
          SizedBox(
            height: 190,
            child: BarChart(
              BarChartData(
                maxY: passo * ((maior / passo).ceil()),
                alignment: BarChartAlignment.spaceAround,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: passo,
                  getDrawingHorizontalLine: (_) =>
                      const FlLine(color: SaldoCores.borda, strokeWidth: 1, dashArray: [4, 4]),
                ),
                borderData: FlBorderData(show: false),
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => SaldoCores.texto,
                    tooltipRoundedRadius: 10,
                    getTooltipItem: (grupo, gi, haste, hi) => BarTooltipItem(
                      '${hi == 0 ? 'Receitas' : 'Despesas'}\n${fmtMoeda(haste.toY)}',
                      const TextStyle(fontFamily: 'Inter', color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12),
                    ),
                  ),
                ),
                titlesData: FlTitlesData(
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 44,
                      interval: passo,
                      getTitlesWidget: (v, meta) => Text(
                        _compacto(v),
                        style: const TextStyle(fontSize: 10.5, color: SaldoCores.textoTerciario),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 26,
                      getTitlesWidget: (valor, meta) {
                        final i = valor.toInt();
                        if (i < 0 || i >= meses.length) return const SizedBox.shrink();
                        final atual = i == meses.length - 1;
                        return Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            fmtMesCurto(meses[i]),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: atual ? FontWeight.w700 : FontWeight.w500,
                              color: atual ? SaldoCores.texto : SaldoCores.textoTerciario,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: [
                  for (var i = 0; i < meses.length; i++)
                    BarChartGroupData(
                      x: i,
                      barsSpace: 4,
                      barRods: [
                        BarChartRodData(
                          toY: ent[i],
                          color: corEntrada,
                          width: 10,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                        ),
                        BarChartRodData(
                          toY: sai[i],
                          color: SaldoCores.graficoDespesa,
                          width: 10,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Intervalo "redondo" para as linhas de grade (ex.: 500, 1000, 2500).
  static double _passo(double maior) {
    final bruto = maior / 4;
    final mag = pow(10, (log(bruto) / ln10).floor()).toDouble();
    for (final m in const [1.0, 2.0, 2.5, 5.0, 10.0]) {
      if (bruto <= m * mag) return m * mag;
    }
    return 10 * mag;
  }
}

class _Legenda extends StatelessWidget {
  final Color cor;
  final String texto;
  const _Legenda(this.cor, this.texto);

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: cor, borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 6),
        Text(texto, style: const TextStyle(fontSize: 12.5, color: SaldoCores.textoSecundario)),
      ],
    );
  }
}
