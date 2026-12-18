import 'servicos/classificador.dart';
import 'util/formatos.dart';

double _num(dynamic v) {
  if (v is num) return v.toDouble();
  return parseValor(v?.toString() ?? '') ?? 0;
}

bool _bool(dynamic v) {
  if (v is bool) return v;
  final s = normalizar(v?.toString() ?? '');
  return s == 'true' || s == 'sim' || s == '1' || s == 'verdadeiro';
}

String _txt(dynamic v, [String padrao = '']) {
  final s = v?.toString() ?? '';
  return s.isEmpty ? padrao : s;
}

/// Um lançamento realizado (vindo do extrato ou digitado).
/// [valor] positivo = entrada, negativo = saída.
class Transacao {
  String id;
  DateTime data;
  String descricao;
  double valor;
  String categoria;
  String banco; // Itaú, Nubank...
  String meio; // Crédito, Débito, Pix...
  String origem; // manual | ofx | csv | xml | planilha
  String obs;
  int parcelaNum; // 0 = não parcelado
  int parcelaTotal;
  String grupo; // liga todas as parcelas da mesma compra

  Transacao({
    required this.id,
    required this.data,
    required this.descricao,
    required this.valor,
    required this.categoria,
    this.banco = '',
    this.meio = '',
    this.origem = 'manual',
    this.obs = '',
    this.parcelaNum = 0,
    this.parcelaTotal = 0,
    this.grupo = '',
  });

  bool get entrada => valor > 0;
  bool get parcelada => parcelaTotal > 1 && parcelaNum >= 1;
  bool get credito => meio == 'Crédito';

  /// "Itaú Crédito", "Nubank Pix"...
  String get conta => [banco, meio].where((e) => e.isNotEmpty).join(' ');

  /// "3/10" (vazio se não for parcelada).
  String get parcelaTexto => parcelada ? '$parcelaNum/$parcelaTotal' : '';

  Map<String, dynamic> toJson() => {
        'id': id,
        'data': dataIso(data),
        'descricao': descricao,
        'valor': valor,
        'categoria': categoria,
        'conta': conta,
        'banco': banco,
        'meio': meio,
        'origem': origem,
        'obs': obs,
        'parcelaNum': parcelaNum,
        'parcelaTotal': parcelaTotal,
        'grupo': grupo,
      };

  Map<String, dynamic> paraPlanilha() => {
        ...toJson(),
        'tipo': entrada ? 'entrada' : 'saida',
        'mes': chaveMes(data),
        'parcela': parcelaTexto,
      };

  factory Transacao.fromJson(Map<String, dynamic> j) {
    final valor = _num(j['valor']);
    final descricao = _txt(j['descricao'], 'Sem descrição');
    var banco = _txt(j['banco']);
    var meio = _txt(j['meio']);
    if (banco.isEmpty && meio.isEmpty) {
      // Dados antigos: só existia "conta" ("Nubank", "Nubank Cartão"...).
      final antiga = _txt(j['conta']);
      final cartao = normalizar(antiga).contains('cartao');
      banco = antiga.replaceAll(RegExp(r'\s*Cart[ãa]o\s*', caseSensitive: false), '').trim();
      meio = detectarMeio(descricao, cartao: cartao);
    }
    return Transacao(
      id: _txt(j['id'], novoId()),
      data: parseDataTexto(_txt(j['data'])) ?? DateTime.now(),
      descricao: descricao,
      valor: valor,
      categoria: _txt(j['categoria'], valor > 0 ? 'Outras receitas' : 'Outros'),
      banco: banco,
      meio: meio,
      origem: _txt(j['origem'], 'manual'),
      obs: _txt(j['obs']),
      parcelaNum: _num(j['parcelaNum']).round(),
      parcelaTotal: _num(j['parcelaTotal']).round(),
      grupo: _txt(j['grupo']),
    );
  }
}

/// Entrada ou saída prevista para o mês (salário, aluguel, contas fixas...).
class Previsto {
  String id;
  String descricao;
  double valor; // positivo = entrada prevista, negativo = saída prevista
  String categoria;
  int dia;
  bool recorrente;
  String mes; // mês do lançamento (ou mês de início, se recorrente) — "2026-12"
  String mesFim; // se recorrente: primeiro mês em que NÃO vale mais ('' = sem fim)
  Set<String> mesesPagos;
  String banco;
  String meio;
  int parcelaNum; // parcela deste mês (0 = não é parcela)
  int parcelaTotal;
  String grupo;

  Previsto({
    required this.id,
    required this.descricao,
    required this.valor,
    required this.categoria,
    required this.dia,
    required this.recorrente,
    required this.mes,
    this.mesFim = '',
    Set<String>? mesesPagos,
    this.banco = '',
    this.meio = '',
    this.parcelaNum = 0,
    this.parcelaTotal = 0,
    this.grupo = '',
  }) : mesesPagos = mesesPagos ?? <String>{};

  bool get entrada => valor > 0;
  bool get parcelada => parcelaTotal > 1 && parcelaNum >= 1;
  bool get credito => meio == 'Crédito';
  String get conta => [banco, meio].where((e) => e.isNotEmpty).join(' ');
  String get parcelaTexto => parcelada ? '$parcelaNum/$parcelaTotal' : '';

  bool ativoEm(String chave) {
    if (!recorrente) return chave == mes;
    if (chave.compareTo(mes) < 0) return false;
    return mesFim.isEmpty || chave.compareTo(mesFim) < 0;
  }

  bool pagoEm(String chave) => mesesPagos.contains(chave);

  Map<String, dynamic> toJson() => {
        'id': id,
        'descricao': descricao,
        'valor': valor,
        'categoria': categoria,
        'dia': dia,
        'recorrente': recorrente,
        'mes': mes,
        'mesFim': mesFim,
        'mesesPagos': mesesPagos.toList()..sort(),
        'banco': banco,
        'meio': meio,
        'parcelaNum': parcelaNum,
        'parcelaTotal': parcelaTotal,
        'grupo': grupo,
      };

  Map<String, dynamic> paraPlanilha() => {
        ...toJson(),
        'tipo': entrada ? 'entrada' : 'saida',
        'mesesPagos': (mesesPagos.toList()..sort()).join(','),
        'parcela': parcelaTexto,
      };

  factory Previsto.fromJson(Map<String, dynamic> j) {
    final pagos = j['mesesPagos'];
    final conjunto = <String>{};
    if (pagos is List) {
      conjunto.addAll(pagos.map((e) => e.toString()));
    } else if (pagos != null) {
      conjunto.addAll(pagos.toString().split(',').map((e) => e.trim()).where((e) => e.isNotEmpty));
    }
    String sete(String s) => s.length >= 7 ? s.substring(0, 7) : s;
    final valor = _num(j['valor']);
    return Previsto(
      id: _txt(j['id'], novoId()),
      descricao: _txt(j['descricao'], 'Sem descrição'),
      valor: valor,
      categoria: _txt(j['categoria'], valor > 0 ? 'Outras receitas' : 'Outros'),
      dia: _num(j['dia']).round().clamp(1, 31).toInt(),
      recorrente: _bool(j['recorrente']),
      mes: sete(_txt(j['mes'], chaveMes(DateTime.now()))),
      mesFim: sete(_txt(j['mesFim'])),
      mesesPagos: conjunto,
      banco: _txt(j['banco']),
      meio: _txt(j['meio']),
      parcelaNum: _num(j['parcelaNum']).round(),
      parcelaTotal: _num(j['parcelaTotal']).round(),
      grupo: _txt(j['grupo']),
    );
  }
}

/// Meta de economia (ex.: reserva de emergência, viagem).
class Meta {
  String id;
  String nome;
  double alvo;
  double atual;
  DateTime? prazo;

  Meta({required this.id, required this.nome, required this.alvo, this.atual = 0, this.prazo});

  Map<String, dynamic> toJson() => {
        'id': id,
        'nome': nome,
        'alvo': alvo,
        'atual': atual,
        'prazo': prazo == null ? '' : dataIso(prazo!),
      };

  Map<String, dynamic> paraPlanilha() => toJson();

  factory Meta.fromJson(Map<String, dynamic> j) => Meta(
        id: _txt(j['id'], novoId()),
        nome: _txt(j['nome'], 'Meta'),
        alvo: _num(j['alvo']),
        atual: _num(j['atual']),
        prazo: parseDataTexto(_txt(j['prazo'])),
      );
}

enum TipoCategoria { saida, entrada, ambos }

class Categoria {
  String nome;
  int cor;
  TipoCategoria tipo;

  Categoria({required this.nome, required this.cor, this.tipo = TipoCategoria.saida});

  bool serve(bool entrada) =>
      tipo == TipoCategoria.ambos ||
      (entrada ? tipo == TipoCategoria.entrada : tipo == TipoCategoria.saida);

  Map<String, dynamic> toJson() => {'nome': nome, 'cor': cor, 'tipo': tipo.name};

  factory Categoria.fromJson(Map<String, dynamic> j) => Categoria(
        nome: _txt(j['nome'], 'Outros'),
        cor: _num(j['cor']).toInt(),
        tipo: TipoCategoria.values.firstWhere(
          (t) => t.name == j['tipo'],
          orElse: () => TipoCategoria.saida,
        ),
      );

  static const coresExtras = [
    0xFF5E8C6A, 0xFF4F7FA0, 0xFFB5795B, 0xFF8C6FA8, 0xFF6B8E8E,
    0xFFA88A4E, 0xFF9C6B7E, 0xFF5D7487, 0xFF7E9A62, 0xFFB06F5A,
  ];

  static List<Categoria> padrao() => [
        Categoria(nome: 'Alimentação', cor: 0xFFD0805A),
        Categoria(nome: 'Mercado', cor: 0xFFB8913A),
        Categoria(nome: 'Transporte', cor: 0xFF3D7C8C),
        Categoria(nome: 'Moradia', cor: 0xFF4E6A60),
        Categoria(nome: 'Contas e serviços', cor: 0xFF6F8C78),
        Categoria(nome: 'Saúde', cor: 0xFFC2625A),
        Categoria(nome: 'Educação', cor: 0xFF5179A8),
        Categoria(nome: 'Lazer', cor: 0xFFAD7A9C),
        Categoria(nome: 'Compras', cor: 0xFF967558),
        Categoria(nome: 'Assinaturas', cor: 0xFF7F6DB0),
        Categoria(nome: 'Impostos e taxas', cor: 0xFF8A7B6C),
        Categoria(nome: 'Outros', cor: 0xFF9AA5A0),
        Categoria(nome: 'Salário', cor: 0xFF176B50, tipo: TipoCategoria.entrada),
        Categoria(nome: 'Outras receitas', cor: 0xFF4FA37E, tipo: TipoCategoria.entrada),
        Categoria(nome: 'Transferências', cor: 0xFF76857E, tipo: TipoCategoria.ambos),
        Categoria(nome: 'Investimentos', cor: 0xFF2C5F7C, tipo: TipoCategoria.ambos),
        Categoria(nome: 'Pagamento de fatura', cor: 0xFFB3BCB7, tipo: TipoCategoria.ambos),
      ];
}

/// Regra de categorização: se a descrição tiver [palavra], vai para [categoria].
class Regra {
  String palavra;
  String categoria;

  Regra(this.palavra, this.categoria);

  Map<String, dynamic> toJson() => {'palavra': palavra, 'categoria': categoria};

  factory Regra.fromJson(Map<String, dynamic> j) =>
      Regra(_txt(j['palavra']), _txt(j['categoria'], 'Outros'));

  // A ordem importa: a primeira regra que casar vence.
  static const List<List<String>> _padrao = [
    ['pagamento de fatura', 'Pagamento de fatura'],
    ['pagamento recebido', 'Pagamento de fatura'],
    ['pgto fatura', 'Pagamento de fatura'],
    ['pag fatura', 'Pagamento de fatura'],
    ['fatura cartao', 'Pagamento de fatura'],
    ['salario', 'Salário'],
    ['folha de pagamento', 'Salário'],
    ['proventos', 'Salário'],
    ['rendimento', 'Investimentos'],
    ['aplicacao', 'Investimentos'],
    ['resgate', 'Investimentos'],
    ['cdb', 'Investimentos'],
    ['tesouro', 'Investimentos'],
    ['poupanca', 'Investimentos'],
    ['mercado livre', 'Compras'],
    ['mercadolivre', 'Compras'],
    ['mercado pago', 'Compras'],
    ['mercadopago', 'Compras'],
    ['amazon prime', 'Assinaturas'],
    ['prime video', 'Assinaturas'],
    ['ifood', 'Alimentação'],
    ['rappi', 'Alimentação'],
    ['restaurante', 'Alimentação'],
    ['lanchonete', 'Alimentação'],
    ['padaria', 'Alimentação'],
    ['pizzaria', 'Alimentação'],
    ['burger', 'Alimentação'],
    ['mcdonald', 'Alimentação'],
    ['cafeteria', 'Alimentação'],
    ['supermercado', 'Mercado'],
    ['mercado', 'Mercado'],
    ['atacadao', 'Mercado'],
    ['assai', 'Mercado'],
    ['carrefour', 'Mercado'],
    ['pao de acucar', 'Mercado'],
    ['hortifruti', 'Mercado'],
    ['sacolao', 'Mercado'],
    ['acougue', 'Mercado'],
    ['uber', 'Transporte'],
    ['99app', 'Transporte'],
    ['99 tecnologia', 'Transporte'],
    ['99pop', 'Transporte'],
    ['posto', 'Transporte'],
    ['combustivel', 'Transporte'],
    ['ipiranga', 'Transporte'],
    ['shell', 'Transporte'],
    ['estacionamento', 'Transporte'],
    ['sem parar', 'Transporte'],
    ['conectcar', 'Transporte'],
    ['veloe', 'Transporte'],
    ['pedagio', 'Transporte'],
    ['metro', 'Transporte'],
    ['cptm', 'Transporte'],
    ['onibus', 'Transporte'],
    ['aluguel', 'Moradia'],
    ['condominio', 'Moradia'],
    ['enel', 'Moradia'],
    ['cpfl', 'Moradia'],
    ['sabesp', 'Moradia'],
    ['energia', 'Moradia'],
    ['comgas', 'Moradia'],
    ['vivo', 'Contas e serviços'],
    ['claro', 'Contas e serviços'],
    ['internet', 'Contas e serviços'],
    ['farmacia', 'Saúde'],
    ['drogaria', 'Saúde'],
    ['drogasil', 'Saúde'],
    ['droga raia', 'Saúde'],
    ['pague menos', 'Saúde'],
    ['hospital', 'Saúde'],
    ['clinica', 'Saúde'],
    ['laboratorio', 'Saúde'],
    ['unimed', 'Saúde'],
    ['odonto', 'Saúde'],
    ['faculdade', 'Educação'],
    ['cruzeiro do sul', 'Educação'],
    ['udemy', 'Educação'],
    ['alura', 'Educação'],
    ['curso', 'Educação'],
    ['livraria', 'Educação'],
    ['netflix', 'Assinaturas'],
    ['spotify', 'Assinaturas'],
    ['disney', 'Assinaturas'],
    ['hbo', 'Assinaturas'],
    ['youtube', 'Assinaturas'],
    ['deezer', 'Assinaturas'],
    ['globoplay', 'Assinaturas'],
    ['apple.com', 'Assinaturas'],
    ['google one', 'Assinaturas'],
    ['icloud', 'Assinaturas'],
    ['academia', 'Lazer'],
    ['smart fit', 'Lazer'],
    ['smartfit', 'Lazer'],
    ['cinema', 'Lazer'],
    ['cinemark', 'Lazer'],
    ['ingresso', 'Lazer'],
    ['steam', 'Lazer'],
    ['playstation', 'Lazer'],
    ['shopee', 'Compras'],
    ['amazon', 'Compras'],
    ['magalu', 'Compras'],
    ['magazine luiza', 'Compras'],
    ['americanas', 'Compras'],
    ['shein', 'Compras'],
    ['aliexpress', 'Compras'],
    ['casas bahia', 'Compras'],
    ['renner', 'Compras'],
    ['riachuelo', 'Compras'],
    ['iof', 'Impostos e taxas'],
    ['tarifa', 'Impostos e taxas'],
    ['anuidade', 'Impostos e taxas'],
    ['juros', 'Impostos e taxas'],
    ['multa', 'Impostos e taxas'],
    ['ipva', 'Impostos e taxas'],
    ['iptu', 'Impostos e taxas'],
    ['pix', 'Transferências'],
    ['ted', 'Transferências'],
    ['transferencia', 'Transferências'],
  ];

  static List<Regra> padrao() => [for (final p in _padrao) Regra(p[0], p[1])];
}
