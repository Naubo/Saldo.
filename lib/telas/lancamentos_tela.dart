import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../estado.dart';
import '../modelos.dart';
import '../tema/icones.dart';
import '../tema/saldo_tema.dart';
import '../util/formatos.dart';
import 'comum.dart';
import 'importar.dart';
import 'transacao_form.dart';

class LancamentosTela extends StatefulWidget {
  const LancamentosTela({super.key});

  @override
  State<LancamentosTela> createState() => _LancamentosTelaState();
}

class _LancamentosTelaState extends State<LancamentosTela> {
  String _busca = '';
  int _filtro = 0; // 0 todos, 1 entradas, 2 saídas
  String? _categoria;
  String? _conta; // ex.: "Itaú Crédito"

  Future<void> _escolherCategoria(List<String> cats) async {
    if (_categoria != null) {
      setState(() => _categoria = null);
      return;
    }
    final c = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
          children: [
            for (final cat in cats)
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                leading: IconeCategoria(cat, tamanho: 36),
                title: Text(cat),
                onTap: () => Navigator.pop(c, cat),
              ),
          ],
        ),
      ),
    );
    if (c != null) setState(() => _categoria = c);
  }

  Future<void> _escolherConta(List<String> contas) async {
    if (_conta != null) {
      setState(() => _conta = null);
      return;
    }
    final c = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
          children: [
            for (final conta in contas)
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                leading: SeloBanco(conta.split(' ').first, tamanho: 32),
                title: Text(conta),
                onTap: () => Navigator.pop(c, conta),
              ),
          ],
        ),
      ),
    );
    if (c != null) setState(() => _conta = c);
  }

  @override
  Widget build(BuildContext context) {
    final e = context.watch<AppEstado>();
    final buscaNorm = normalizar(_busca);
    final doMes = e.doMes();
    final lista = doMes.where((t) {
      if (_filtro == 1 && !t.entrada) return false;
      if (_filtro == 2 && t.entrada) return false;
      if (_categoria != null && t.categoria != _categoria) return false;
      if (_conta != null && t.conta != _conta) return false;
      if (buscaNorm.isNotEmpty &&
          !normalizar('${t.descricao} ${t.categoria} ${t.conta}').contains(buscaNorm)) {
        return false;
      }
      return true;
    }).toList();
    final totEnt = lista.where((t) => t.entrada).fold(0.0, (s, t) => s + t.valor);
    final totSai = lista.where((t) => !t.entrada).fold(0.0, (s, t) => s - t.valor);
    final catsDoMes = doMes.map((t) => t.categoria).toSet().toList()..sort();
    final contasDoMes = doMes.map((t) => t.conta).where((c) => c.isNotEmpty).toSet().toList()..sort();

    // Agrupa por dia (a lista já vem do mais recente para o mais antigo).
    final dias = <String, List<Transacao>>{};
    for (final t in lista) {
      dias.putIfAbsent(dataIso(t.data), () => []).add(t);
    }

    return Scaffold(
      floatingActionButton: FloatingActionButton(
        tooltip: 'Novo lançamento',
        onPressed: () => abrirTransacao(context, null),
        child: const Icon(Lucide.plus),
      ),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 104),
          children: [
            CabecalhoTela(
              'Extrato',
              subtitulo: doMes.isEmpty ? null : '${doMes.length} lançamentos no mês',
              acoes: [
                BotaoIcone(
                  icone: Lucide.upload,
                  dica: 'Importar extrato',
                  onTap: () => importarArquivo(context),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const MesSeletor(centralizado: false),
            const SizedBox(height: 8),
            TextField(
              decoration: const InputDecoration(
                hintText: 'Buscar por descrição, categoria ou conta',
                prefixIcon: Icon(Lucide.search, size: 18),
              ),
              onChanged: (v) => setState(() => _busca = v),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final (i, rotulo) in [(0, 'Todos'), (1, 'Receitas'), (2, 'Despesas')])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(rotulo),
                        selected: _filtro == i,
                        onSelected: (_) => setState(() => _filtro = i),
                      ),
                    ),
                  if (catsDoMes.isNotEmpty)
                    FilterChip(
                      avatar: Icon(_categoria == null ? Lucide.listFilter : Lucide.x, size: 15),
                      label: Text(_categoria ?? 'Categoria'),
                      selected: _categoria != null,
                      onSelected: (_) => _escolherCategoria(catsDoMes),
                    ),
                  if (contasDoMes.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: FilterChip(
                        avatar: Icon(_conta == null ? Lucide.creditCard : Lucide.x, size: 15),
                        label: Text(_conta ?? 'Conta'),
                        selected: _conta != null,
                        onSelected: (_) => _escolherConta(contasDoMes),
                      ),
                    ),
                ],
              ),
            ),
            if (lista.isNotEmpty) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: _Total(rotulo: 'Receitas', valor: totEnt, cor: corEntrada)),
                  const SizedBox(width: 10),
                  Expanded(child: _Total(rotulo: 'Despesas', valor: -totSai)),
                ],
              ),
            ],
            if (lista.isEmpty)
              SaldoCard(
                margin: const EdgeInsets.only(top: 16),
                child: Vazio(
                  Lucide.receiptText,
                  doMes.isEmpty
                      ? 'Nenhum lançamento neste mês.\nImporte um extrato OFX, XML ou CSV, ou toque em + para adicionar.'
                      : 'Nada encontrado com esses filtros.',
                ),
              )
            else
              for (final dia in dias.entries) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 22, 4, 8),
                  child: Text(
                    fmtDiaLongo(dia.value.first.data),
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ),
                SaldoCard(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  margin: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (var i = 0; i < dia.value.length; i++) ...[
                        if (i > 0) const Divider(indent: 68),
                        _ItemTransacao(dia.value[i]),
                      ],
                    ],
                  ),
                ),
              ],
          ],
        ),
      ),
    );
  }
}

class _Total extends StatelessWidget {
  final String rotulo;
  final double valor;
  final Color? cor;
  const _Total({required this.rotulo, required this.valor, this.cor});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: SaldoCores.superficie,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: SaldoCores.borda),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(rotulo, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Valor(valor, tamanho: 15, cor: cor, sinal: true),
          ),
        ],
      ),
    );
  }
}

class _ItemTransacao extends StatelessWidget {
  final Transacao t;
  const _ItemTransacao(this.t);

  @override
  Widget build(BuildContext context) {
    final fora = AppEstado.categoriasForaDoResumo.contains(t.categoria);
    return InkWell(
      onTap: () => abrirTransacao(context, t),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            IconeCategoria(t.categoria),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t.descricao,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [t.categoria, if (t.conta.isNotEmpty) t.conta, if (t.parcelada) 'parcela ${t.parcelaTexto}'].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Valor(
              t.valor,
              tamanho: 14.5,
              sinal: true,
              cor: fora ? SaldoCores.textoTerciario : (t.entrada ? corEntrada : SaldoCores.texto),
            ),
          ],
        ),
      ),
    );
  }
}

void abrirTransacao(BuildContext context, Transacao? t) {
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => TransacaoForm(original: t)));
}
