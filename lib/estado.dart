import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'modelos.dart';
import 'servicos/bancos.dart';
import 'servicos/categorizador.dart';
import 'servicos/classificador.dart';
import 'servicos/planilha_sync.dart';
import 'util/formatos.dart';

typedef ResumoPrevisto = ({
  double entradas,
  double saidas,
  double aReceber,
  double aPagar,
});

typedef AlertaOrcamento = ({String categoria, double gasto, double limite});

class AppEstado extends ChangeNotifier {
  List<Transacao> transacoes = [];
  List<Previsto> previstos = [];
  Map<String, double> orcamentos = {};
  /// Limite do cartão de crédito por banco ("Itaú" → 5000).
  Map<String, double> limitesCartao = {};
  List<Meta> metas = [];
  List<Categoria> categorias = Categoria.padrao();
  List<Regra> regras = Regra.padrao();

  String planilhaUrl = '';
  String planilhaToken = '';
  bool syncAutomatica = true;
  DateTime? ultimaSync;
  String? erroSync;
  bool sincronizando = false;

  DateTime mes = DateTime(DateTime.now().year, DateTime.now().month);
  Timer? _timerSync;

  /// Categorias que não entram nos totais (evita contar a fatura do cartão
  /// duas vezes: uma nas compras e outra no pagamento).
  static const categoriasForaDoResumo = {'Pagamento de fatura'};

  String get chave => chaveMes(mes);

  void mudarMes(int delta) {
    mes = DateTime(mes.year, mes.month + delta);
    notifyListeners();
  }

  // ------------------------------------------------------------ persistência

  Future<File> _arquivo() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/financas_dados.json');
  }

  Future<void> carregar() async {
    try {
      final f = await _arquivo();
      if (await f.exists()) {
        final j = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
        _deJson(j);
      }
    } catch (e) {
      debugPrint('Erro ao carregar dados: $e');
    }
  }

  Future<void> _salvar() async {
    try {
      final f = await _arquivo();
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(jsonEncode(_paraJson()));
      await tmp.rename(f.path);
    } catch (e) {
      debugPrint('Erro ao salvar dados: $e');
    }
  }

  Map<String, dynamic> _paraJson() => {
        'versao': 1,
        'transacoes': transacoes.map((t) => t.toJson()).toList(),
        'previstos': previstos.map((p) => p.toJson()).toList(),
        'orcamentos': orcamentos,
        'limitesCartao': limitesCartao,
        'metas': metas.map((m) => m.toJson()).toList(),
        'categorias': categorias.map((c) => c.toJson()).toList(),
        'regras': regras.map((r) => r.toJson()).toList(),
        'planilhaUrl': planilhaUrl,
        'planilhaToken': planilhaToken,
        'syncAutomatica': syncAutomatica,
        'ultimaSync': ultimaSync?.toIso8601String(),
      };

  void _deJson(Map<String, dynamic> j) {
    List<Map<String, dynamic>> lista(String k) =>
        ((j[k] as List?) ?? const []).whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
    transacoes = lista('transacoes').map(Transacao.fromJson).toList();
    previstos = lista('previstos').map(Previsto.fromJson).toList();
    metas = lista('metas').map(Meta.fromJson).toList();
    final cats = lista('categorias').map(Categoria.fromJson).toList();
    if (cats.isNotEmpty) {
      // Mantém as categorias padrão com a paleta atual da identidade Saldo.
      final padrao = {for (final c in Categoria.padrao()) c.nome: c.cor};
      for (final c in cats) {
        c.cor = padrao[c.nome] ?? c.cor;
      }
      categorias = cats;
    }
    if (j['regras'] is List) regras = lista('regras').map(Regra.fromJson).toList();
    orcamentos = {
      for (final e in ((j['orcamentos'] as Map?) ?? const {}).entries)
        e.key.toString(): (e.value as num).toDouble(),
    };
    limitesCartao = {
      for (final e in ((j['limitesCartao'] as Map?) ?? const {}).entries)
        if (e.value is num) e.key.toString(): (e.value as num).toDouble(),
    };
    planilhaUrl = (j['planilhaUrl'] ?? '').toString();
    planilhaToken = (j['planilhaToken'] ?? '').toString();
    syncAutomatica = j['syncAutomatica'] != false;
    ultimaSync = DateTime.tryParse((j['ultimaSync'] ?? '').toString());
  }

  /// Chame depois de qualquer alteração: salva, avisa a tela e agenda a sync.
  void alterou({bool sync = true}) {
    notifyListeners();
    _salvar();
    if (sync && syncAutomatica && planilhaUrl.isNotEmpty) {
      _timerSync?.cancel();
      _timerSync = Timer(const Duration(seconds: 4), () {
        sincronizar().catchError((Object _) => '');
      });
    }
  }

  // ------------------------------------------------------------ cálculos

  bool contaNoResumo(Transacao t) => !categoriasForaDoResumo.contains(t.categoria);

  List<Transacao> doMes([DateTime? m]) {
    final k = chaveMes(m ?? mes);
    return transacoes.where((t) => chaveMes(t.data) == k).toList()
      ..sort((a, b) => b.data.compareTo(a.data));
  }

  double entradas([DateTime? m]) =>
      doMes(m).where((t) => t.entrada && contaNoResumo(t)).fold(0.0, (s, t) => s + t.valor);

  /// Total de saídas (número positivo).
  double saidas([DateTime? m]) =>
      doMes(m).where((t) => !t.entrada && contaNoResumo(t)).fold(0.0, (s, t) => s - t.valor);

  /// Gastos por categoria no mês (valores positivos), do maior para o menor.
  Map<String, double> gastosPorCategoria([DateTime? m]) {
    final r = <String, double>{};
    for (final t in doMes(m)) {
      if (t.entrada || !contaNoResumo(t)) continue;
      r[t.categoria] = (r[t.categoria] ?? 0) - t.valor;
    }
    final ordenado = r.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return {for (final e in ordenado) e.key: e.value};
  }

  List<Previsto> previstosDoMes() =>
      previstos.where((p) => p.ativoEm(chave)).toList()..sort((a, b) => a.dia.compareTo(b.dia));

  ResumoPrevisto resumoPrevisto() {
    var ent = 0.0, sai = 0.0, aReceber = 0.0, aPagar = 0.0;
    for (final p in previstosDoMes()) {
      if (p.entrada) {
        ent += p.valor;
        if (!p.pagoEm(chave)) aReceber += p.valor;
      } else {
        sai += -p.valor;
        if (!p.pagoEm(chave)) aPagar += -p.valor;
      }
    }
    return (entradas: ent, saidas: sai, aReceber: aReceber, aPagar: aPagar);
  }

  List<AlertaOrcamento> alertasOrcamento() {
    final gastos = gastosPorCategoria();
    final r = <AlertaOrcamento>[];
    orcamentos.forEach((cat, limite) {
      final g = gastos[cat] ?? 0;
      if (limite > 0 && g >= limite * 0.8) r.add((categoria: cat, gasto: g, limite: limite));
    });
    r.sort((a, b) => (b.gasto / b.limite).compareTo(a.gasto / a.limite));
    return r;
  }

  Color corCategoria(String nome) {
    for (final c in categorias) {
      if (c.nome == nome) return Color(c.cor);
    }
    return const Color(0xFF9E9E9E);
  }

  List<String> categoriasPara(bool entrada, {String? incluir}) {
    final l = categorias.where((c) => c.serve(entrada)).map((c) => c.nome).toList();
    if (incluir != null && incluir.isNotEmpty && !l.contains(incluir)) l.add(incluir);
    return l;
  }

  // ------------------------------------------------------------ transações

  void salvarTransacao(Transacao t, {bool projetar = true}) {
    final i = transacoes.indexWhere((x) => x.id == t.id);
    if (i >= 0) {
      transacoes[i] = t;
    } else {
      transacoes.add(t);
    }
    _conciliarParcelas(t, projetar);
    alterou();
  }

  void removerTransacao(String id) {
    transacoes.removeWhere((t) => t.id == id);
    alterou();
  }

  String _assinatura(Transacao t) =>
      '${dataIso(t.data)}|${t.valor.toStringAsFixed(2)}|${normalizar(t.descricao)}';

  /// Marca quais lançamentos do arquivo já existem no app.
  List<bool> marcarDuplicados(List<Transacao> novos) {
    final ids = transacoes.map((t) => t.id).toSet();
    final contagem = <String, int>{};
    for (final t in transacoes) {
      final a = _assinatura(t);
      contagem[a] = (contagem[a] ?? 0) + 1;
    }
    return novos.map((t) {
      if (ids.contains(t.id)) return true;
      final a = _assinatura(t);
      final n = contagem[a] ?? 0;
      if (n > 0) {
        contagem[a] = n - 1;
        return true;
      }
      return false;
    }).toList();
  }

  int adicionarImportados(List<Transacao> lista, {bool projetar = true}) {
    final ids = transacoes.map((t) => t.id).toSet();
    var n = 0;
    for (final t in lista) {
      if (ids.add(t.id)) {
        transacoes.add(t);
        _conciliarParcelas(t, projetar);
        n++;
      }
    }
    _garantirCategorias(lista.map((t) => t.categoria));
    alterou();
    return n;
  }

  /// Quantas parcelas futuras seriam criadas para essas compras (para a prévia).
  int contarParcelasFuturas(Iterable<Transacao> lista) {
    var n = 0;
    final vistos = <String>{};
    for (final t in lista) {
      if (!t.parcelada || t.valor >= 0) continue;
      for (var i = t.parcelaNum + 1; i <= t.parcelaTotal; i++) {
        if (vistos.add('${t.grupo}#$i') && !_jaExisteParcela(t.grupo, i)) n++;
      }
    }
    return n;
  }

  bool _jaExisteParcela(String grupo, int num) =>
      transacoes.any((x) => x.grupo == grupo && x.parcelaNum == num) ||
      previstos.any((x) => x.grupo == grupo && x.parcelaNum == num);

  /// Compra parcelada: apaga previstos das parcelas já lançadas e cria as
  /// parcelas que faltam nos meses seguintes.
  void _conciliarParcelas(Transacao t, bool projetar) {
    if (!t.parcelada || t.grupo.isEmpty) return;
    previstos.removeWhere((p) => p.grupo == t.grupo && p.parcelaNum <= t.parcelaNum);
    if (!projetar || t.valor >= 0) return;
    final base = descricaoBase(t);
    for (var i = t.parcelaNum + 1; i <= t.parcelaTotal; i++) {
      if (_jaExisteParcela(t.grupo, i)) continue;
      final alvo = DateTime(t.data.year, t.data.month + (i - t.parcelaNum));
      previstos.add(Previsto(
        id: 'parc-${t.grupo}-$i',
        descricao: base,
        valor: t.valor,
        categoria: t.categoria,
        dia: t.data.day > 28 ? 28 : t.data.day,
        recorrente: false,
        mes: chaveMes(alvo),
        banco: t.banco,
        meio: t.meio,
        parcelaNum: i,
        parcelaTotal: t.parcelaTotal,
        grupo: t.grupo,
      ));
    }
  }

  /// Cria uma regra e aplica aos lançamentos parecidos.
  int aprenderRegra(String palavra, String categoria) {
    final p = palavra.trim();
    if (p.isEmpty) return 0;
    regras.removeWhere((r) => normalizar(r.palavra) == normalizar(p));
    regras.insert(0, Regra(p, categoria));
    var n = 0;
    final pn = normalizar(p);
    for (final t in transacoes) {
      if (t.categoria != categoria && Categorizador.casa(normalizar(t.descricao), pn)) {
        t.categoria = categoria;
        n++;
      }
    }
    alterou();
    return n;
  }

  /// Reaplica as regras só nos lançamentos que ficaram em "Outros".
  int reaplicarRegras() {
    var n = 0;
    for (final t in transacoes) {
      if (t.categoria == 'Outros' || t.categoria == 'Outras receitas') {
        final nova = Categorizador.categorizar(t.descricao, t.valor, regras);
        if (nova != t.categoria) {
          t.categoria = nova;
          n++;
        }
      }
    }
    if (n > 0) alterou();
    return n;
  }

  // ------------------------------------------------------------ previstos

  void salvarPrevisto(Previsto p) {
    final i = previstos.indexWhere((x) => x.id == p.id);
    if (i >= 0) {
      previstos[i] = p;
    } else {
      previstos.add(p);
    }
    alterou();
  }

  /// Remove esta parcela e (opcionalmente) as seguintes da mesma compra.
  void removerParcelas(Previsto p, {required bool aPartirDesta}) {
    if (p.grupo.isEmpty) {
      removerPrevisto(p.id);
      return;
    }
    previstos.removeWhere((x) =>
        x.id == p.id || (aPartirDesta && x.grupo == p.grupo && x.parcelaNum >= p.parcelaNum));
    alterou();
  }

  void removerPrevisto(String id) {
    previstos.removeWhere((p) => p.id == id);
    alterou();
  }

  /// Para recorrentes: deixa de valer a partir do mês selecionado.
  void encerrarPrevisto(Previsto p) {
    if (chave.compareTo(p.mes) <= 0) {
      removerPrevisto(p.id);
      return;
    }
    p.mesFim = chave;
    alterou();
  }

  void alternarPago(Previsto p) {
    if (!p.mesesPagos.remove(chave)) p.mesesPagos.add(chave);
    alterou();
  }

  // ------------------------------------------------------------ cartões de crédito

  /// Bancos que têm cartão de crédito identificado (ou limite cadastrado).
  List<String> cartoes() {
    final r = <String>{
      for (final t in transacoes)
        if (t.credito && t.banco.isNotEmpty) t.banco,
      for (final p in previstos)
        if (p.credito && p.banco.isNotEmpty) p.banco,
      ...limitesCartao.keys,
    };
    return r.toList()..sort();
  }

  /// Compras no crédito do mês selecionado (positivo = gasto).
  double compraCreditoMes(String banco) => doMes()
      .where((t) => t.credito && t.banco == banco && contaNoResumo(t))
      .fold(0.0, (s, t) => s - t.valor);

  /// Parcelas já previstas para este mês em diante (ainda vão ser cobradas).
  double parcelasFuturas(String banco) => previstos
      .where((p) => p.credito && p.banco == banco && p.parcelada && p.valor < 0 && p.mes.compareTo(chave) >= 0)
      .fold(0.0, (s, p) => s - p.valor);

  double usadoCartao(String banco) => compraCreditoMes(banco) + parcelasFuturas(banco);

  void definirLimite(String banco, double? limite) {
    if (limite == null || limite <= 0) {
      limitesCartao.remove(banco);
    } else {
      limitesCartao[banco] = limite;
    }
    alterou();
  }

  List<String> bancosUsados() {
    final r = <String>{
      ...bancosComuns,
      for (final t in transacoes)
        if (t.banco.isNotEmpty) t.banco,
      ...limitesCartao.keys,
    };
    return r.toList();
  }

  // ------------------------------------------------------------ orçamento e metas

  void definirOrcamento(String categoria, double? limite) {
    if (limite == null || limite <= 0) {
      orcamentos.remove(categoria);
    } else {
      orcamentos[categoria] = limite;
    }
    alterou();
  }

  void salvarMeta(Meta m) {
    final i = metas.indexWhere((x) => x.id == m.id);
    if (i >= 0) {
      metas[i] = m;
    } else {
      metas.add(m);
    }
    alterou();
  }

  void removerMeta(String id) {
    metas.removeWhere((m) => m.id == id);
    alterou();
  }

  // ------------------------------------------------------------ categorias e regras

  void _garantirCategorias(Iterable<String> nomes) {
    final existentes = categorias.map((c) => c.nome).toSet();
    for (final n in nomes) {
      if (n.isNotEmpty && existentes.add(n)) {
        categorias.add(Categoria(
          nome: n,
          cor: Categoria.coresExtras[categorias.length % Categoria.coresExtras.length],
          tipo: TipoCategoria.ambos,
        ));
      }
    }
  }

  void adicionarCategoria(String nome, TipoCategoria tipo) {
    if (nome.trim().isEmpty || categorias.any((c) => c.nome == nome.trim())) return;
    categorias.add(Categoria(
      nome: nome.trim(),
      cor: Categoria.coresExtras[categorias.length % Categoria.coresExtras.length],
      tipo: tipo,
    ));
    alterou(sync: false);
  }

  void adicionarRegra(String palavra, String categoria) {
    if (palavra.trim().isEmpty) return;
    regras.insert(0, Regra(palavra.trim(), categoria));
    alterou(sync: false);
  }

  void removerRegra(Regra r) {
    regras.remove(r);
    alterou(sync: false);
  }

  void restaurarRegrasPadrao() {
    regras = Regra.padrao();
    alterou(sync: false);
  }

  // ------------------------------------------------------------ planilha

  void configurarPlanilha({required String url, required String token, required bool automatica}) {
    planilhaUrl = url.trim();
    planilhaToken = token.trim();
    syncAutomatica = automatica;
    alterou(sync: false);
  }

  Map<String, dynamic> _dadosPlanilha() => {
        'transacoes': transacoes.map((t) => t.paraPlanilha()).toList(),
        'previstos': previstos.map((p) => p.paraPlanilha()).toList(),
        'orcamentos': [
          for (final e in orcamentos.entries) {'categoria': e.key, 'limite': e.value},
        ],
        'metas': metas.map((m) => m.paraPlanilha()).toList(),
        'cartoes': [
          for (final e in limitesCartao.entries) {'banco': e.key, 'limite': e.value},
        ],
      };

  Future<String> sincronizar() async {
    if (planilhaUrl.isEmpty) throw Exception('Configure a URL da planilha primeiro.');
    if (sincronizando) return 'Já está sincronizando';
    sincronizando = true;
    notifyListeners();
    try {
      await PlanilhaSync.enviar(planilhaUrl, planilhaToken, _dadosPlanilha());
      ultimaSync = DateTime.now();
      erroSync = null;
      await _salvar();
      return 'Planilha atualizada (${transacoes.length} lançamentos)';
    } catch (e) {
      erroSync = e.toString().replaceFirst('Exception: ', '');
      rethrow;
    } finally {
      sincronizando = false;
      notifyListeners();
    }
  }

  Future<String> baixarDaPlanilha() async {
    if (planilhaUrl.isEmpty) throw Exception('Configure a URL da planilha primeiro.');
    sincronizando = true;
    notifyListeners();
    try {
      final j = await PlanilhaSync.baixar(planilhaUrl, planilhaToken);
      List<Map<String, dynamic>> lista(String k) =>
          ((j[k] as List?) ?? const []).whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
      transacoes = lista('transacoes').map(Transacao.fromJson).toList();
      previstos = lista('previstos').map(Previsto.fromJson).toList();
      metas = lista('metas').map(Meta.fromJson).toList();
      orcamentos = {
        for (final o in lista('orcamentos'))
          if ((o['categoria'] ?? '').toString().isNotEmpty)
            o['categoria'].toString(): (o['limite'] is num)
                ? (o['limite'] as num).toDouble()
                : (parseValor(o['limite'].toString()) ?? 0),
      };
      limitesCartao = {
        for (final o in lista('cartoes'))
          if ((o['banco'] ?? '').toString().isNotEmpty)
            o['banco'].toString(): (o['limite'] is num)
                ? (o['limite'] as num).toDouble()
                : (parseValor(o['limite'].toString()) ?? 0),
      }..removeWhere((_, v) => v <= 0);
      _garantirCategorias([
        ...transacoes.map((t) => t.categoria),
        ...previstos.map((p) => p.categoria),
        ...orcamentos.keys,
      ]);
      ultimaSync = DateTime.now();
      erroSync = null;
      alterou(sync: false);
      return 'Dados baixados: ${transacoes.length} lançamentos';
    } finally {
      sincronizando = false;
      notifyListeners();
    }
  }

  void apagarTudo() {
    transacoes = [];
    previstos = [];
    orcamentos = {};
    limitesCartao = {};
    metas = [];
    alterou(sync: false);
  }
}
