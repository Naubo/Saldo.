import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../estado.dart';
import '../modelos.dart';
import '../util/formatos.dart';
import '../tema/icones.dart';
import '../tema/saldo_tema.dart';
import 'comum.dart';

class MetasTela extends StatelessWidget {
  const MetasTela({super.key});

  Future<void> _novoLimite(BuildContext context) async {
    final e = context.read<AppEstado>();
    final cat = await escolherCategoria(context, entrada: false);
    if (cat == null || !context.mounted) return;
    final v = await pedirValor(context, 'Limite mensal para $cat', inicial: e.orcamentos[cat]);
    if (v != null) e.definirOrcamento(cat, v);
  }

  @override
  Widget build(BuildContext context) {
    final e = context.watch<AppEstado>();
    final gastos = e.gastosPorCategoria();
    final limites = e.orcamentos.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
    final totalLimite = limites.fold(0.0, (s, x) => s + x.value);
    final totalGasto = limites.fold(0.0, (s, x) => s + (gastos[x.key] ?? 0));

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 104),
        children: [
          const CabecalhoTela('Metas', subtitulo: 'Orçamento por categoria e objetivos'),
          const MesSeletor(centralizado: false),
          TituloSecao(
            'Orçamento mensal por categoria',
            acao: TextButton.icon(
              onPressed: () => _novoLimite(context),
              icon: const Icon(Lucide.plus, size: 18),
              label: const Text('Limite'),
            ),
          ),
          if (limites.isEmpty)
            const SaldoCard(
              child: Vazio(Lucide.wallet,
                  'Defina quanto quer gastar por mês em cada categoria. O app avisa quando chegar a 80%.'),
            )
          else
            SaldoCard(padding: const EdgeInsets.all(4), 
              child: Column(
                children: [
                  for (final l in limites)
                    _BarraOrcamento(
                      key: ValueKey(l.key),
                      categoria: l.key,
                      gasto: gastos[l.key] ?? 0,
                      limite: l.value,
                      onTap: () async {
                        final v = await pedirValor(context, 'Limite para ${l.key}',
                            inicial: l.value, ajuda: 'Deixe 0 para remover o limite');
                        if (v != null) e.definirOrcamento(l.key, v);
                      },
                    ),
                  const Divider(height: 1),
                  _BarraOrcamento(categoria: 'Total', gasto: totalGasto, limite: totalLimite),
                ],
              ),
            ),
          TituloSecao(
            'Metas de economia',
            acao: TextButton.icon(
              onPressed: () => abrirMeta(context, null),
              icon: const Icon(Lucide.plus, size: 18),
              label: const Text('Meta'),
            ),
          ),
          if (e.metas.isEmpty)
            const SaldoCard(
              child: Vazio(Lucide.piggyBank,
                  'Crie metas como "Reserva de emergência" ou "Viagem" e acompanhe quanto já guardou.'),
            )
          else
            for (final m in e.metas) _CartaoMeta(m),
        ],
      )),
    );
  }
}

class _BarraOrcamento extends StatelessWidget {
  final String categoria;
  final double gasto;
  final double limite;
  final VoidCallback? onTap;
  const _BarraOrcamento({super.key, required this.categoria, required this.gasto, required this.limite, this.onTap});

  @override
  Widget build(BuildContext context) {
    final pct = limite <= 0 ? 0.0 : gasto / limite;
    final cor = pct > 1 ? corSaida : (pct >= 0.8 ? SaldoCores.atencao : corEntrada);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(categoria,
                      style: TextStyle(fontWeight: categoria == 'Total' ? FontWeight.w700 : FontWeight.w500)),
                ),
                Valor(gasto, tamanho: 13.5),
                Text(' / ${fmtMoeda(limite)}', style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
            const SizedBox(height: 6),
            BarraProgresso(pct, cor: cor),
            const SizedBox(height: 4),
            Text(
              pct > 1
                  ? 'Passou ${fmtMoeda(gasto - limite)}'
                  : 'Restam ${fmtMoeda(limite - gasto)} (${(pct * 100).round()}% usado)',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: pct > 1 ? corSaida : null),
            ),
          ],
        ),
      ),
    );
  }
}

class _CartaoMeta extends StatelessWidget {
  final Meta m;
  const _CartaoMeta(this.m);

  @override
  Widget build(BuildContext context) {
    final e = context.read<AppEstado>();
    final pct = m.alvo <= 0 ? 0.0 : (m.atual / m.alvo).clamp(0.0, 1.0).toDouble();
    final falta = (m.alvo - m.atual).clamp(0.0, double.infinity).toDouble();
    String? porMes;
    if (m.prazo != null && falta > 0) {
      final hoje = DateTime.now();
      final meses = (m.prazo!.year - hoje.year) * 12 + (m.prazo!.month - hoje.month);
      porMes = meses <= 0
          ? 'Prazo chegou — faltam ${fmtMoeda(falta)}'
          : 'Guarde ${fmtMoeda(falta / meses)} por mês para chegar até ${fmtData(m.prazo!)}';
    }
    return SaldoCard(padding: const EdgeInsets.all(4), 
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => abrirMeta(context, m),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(m.nome, style: Theme.of(context).textTheme.titleMedium)),
                  Text('${(pct * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.w700)),
                ],
              ),
              const SizedBox(height: 8),
              BarraProgresso(pct, altura: 8),
              const SizedBox(height: 8),
              Text('${fmtMoeda(m.atual)} de ${fmtMoeda(m.alvo)}'),
              if (porMes != null) Text(porMes, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 8),
              Row(
                children: [
                  OutlinedButton.icon(
                    icon: const Icon(Lucide.minus, size: 18),
                    label: const Text('Retirar'),
                    onPressed: () async {
                      final v = await pedirValor(context, 'Retirar de "${m.nome}"');
                      if (v != null) {
                        m.atual = (m.atual - v).clamp(0.0, double.infinity).toDouble();
                        e.salvarMeta(m);
                      }
                    },
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonalIcon(
                    icon: const Icon(Lucide.plus, size: 18),
                    label: const Text('Guardar'),
                    onPressed: () async {
                      final v = await pedirValor(context, 'Guardar em "${m.nome}"');
                      if (v != null) {
                        m.atual += v;
                        e.salvarMeta(m);
                      }
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> abrirMeta(BuildContext context, Meta? m) async {
  final e = context.read<AppEstado>();
  final nome = TextEditingController(text: m?.nome ?? '');
  final alvo = TextEditingController(text: m == null ? '' : fmtNumero(m.alvo));
  final atual = TextEditingController(text: m == null ? '' : fmtNumero(m.atual));
  DateTime? prazo = m?.prazo;

  final salvar = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setD) => AlertDialog(
        title: Text(m == null ? 'Nova meta' : 'Editar meta'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nome,
                autofocus: m == null,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Nome', hintText: 'Reserva de emergência'),
              ),
              TextField(
                controller: alvo,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Valor da meta', prefixText: r'R$ '),
              ),
              TextField(
                controller: atual,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Já guardado', prefixText: r'R$ '),
              ),
              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Lucide.calendar),
                title: Text(prazo == null ? 'Sem prazo' : 'Prazo: ${fmtData(prazo!)}'),
                trailing: prazo == null
                    ? null
                    : IconButton(icon: const Icon(Lucide.x), onPressed: () => setD(() => prazo = null)),
                onTap: () async {
                  final d = await showDatePicker(
                    context: c,
                    initialDate: prazo ?? DateTime.now().add(const Duration(days: 180)),
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                  );
                  if (d != null) setD(() => prazo = d);
                },
              ),
            ],
          ),
        ),
        actions: [
          if (m != null)
            TextButton(
              onPressed: () {
                e.removerMeta(m.id);
                Navigator.pop(c, false);
              },
              child: const Text('Excluir'),
            ),
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Salvar')),
        ],
      ),
    ),
  );

  if (salvar == true && nome.text.trim().isNotEmpty) {
    e.salvarMeta(Meta(
      id: m?.id ?? novoId(),
      nome: nome.text.trim(),
      alvo: parseValor(alvo.text)?.abs() ?? 0,
      atual: parseValor(atual.text)?.abs() ?? 0,
      prazo: prazo,
    ));
  }
}
