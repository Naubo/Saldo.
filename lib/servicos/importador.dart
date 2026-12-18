import 'dart:convert';
import 'dart:typed_data';

import 'package:xml/xml.dart';

import '../modelos.dart';
import '../util/formatos.dart';
import 'bancos.dart';
import 'categorizador.dart';
import 'classificador.dart';

class ResultadoImportacao {
  final List<Transacao> transacoes;
  final String banco;
  final bool cartao; // arquivo é fatura de cartão de crédito
  final String formato;
  final int ignoradas;

  /// TRNTYPE do OFX por id de lançamento.
  final Map<String, String?> tipos;

  ResultadoImportacao({
    required this.transacoes,
    required this.banco,
    required this.formato,
    this.cartao = false,
    this.ignoradas = 0,
    Map<String, String?>? tipos,
  }) : tipos = tipos ?? const {};

  DateTime? get inicio => transacoes.isEmpty
      ? null
      : transacoes.map((t) => t.data).reduce((a, b) => a.isBefore(b) ? a : b);

  DateTime? get fim => transacoes.isEmpty
      ? null
      : transacoes.map((t) => t.data).reduce((a, b) => a.isAfter(b) ? a : b);
}

/// Lê extratos OFX (1.x SGML e 2.x XML), XML genérico e CSV
/// (formatos do Nubank, Inter, Itaú, Santander e outros).
class Importador {
  static ResultadoImportacao ler(String nomeArquivo, Uint8List bytes, List<Regra> regras) {
    final texto = decodificar(bytes);
    final ext = nomeArquivo.toLowerCase().split('.').last;
    final ResultadoImportacao r;
    if (texto.toUpperCase().contains('<STMTTRN>')) {
      r = lerOfx(texto, regras);
    } else if (ext == 'csv' || ext == 'txt') {
      r = lerCsv(texto, nomeArquivo, regras);
    } else if (texto.trimLeft().startsWith('<')) {
      r = lerXmlGenerico(texto, regras);
    } else {
      r = lerCsv(texto, nomeArquivo, regras);
    }
    if (r.transacoes.isEmpty) {
      throw const FormatException('Nenhuma movimentação encontrada no arquivo.');
    }
    return r;
  }

  /// Bancos brasileiros costumam mandar OFX em ISO-8859-1/Windows-1252.
  static String decodificar(Uint8List bytes) {
    var b = bytes;
    if (b.length >= 3 && b[0] == 0xEF && b[1] == 0xBB && b[2] == 0xBF) {
      b = Uint8List.sublistView(b, 3);
    }
    try {
      return utf8.decode(b);
    } on FormatException {
      return latin1.decode(b);
    }
  }

  // ---------------------------------------------------------------- OFX

  static String? _tag(String bloco, String nome) {
    final m = RegExp('<$nome>([^<\\r\\n]*)', caseSensitive: false).firstMatch(bloco);
    final v = m?.group(1)?.trim();
    if (v == null || v.isEmpty) return null;
    return _desescapar(v);
  }

  static String _desescapar(String s) => s
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&apos;', "'")
      .replaceAll('&amp;', '&');

  static const _codigosBancos = {
    260: 'Nubank',
    33: 'Santander',
    341: 'Itaú',
    77: 'Inter',
    1: 'Banco do Brasil',
    104: 'Caixa',
    237: 'Bradesco',
    336: 'C6 Bank',
    290: 'PagBank',
    380: 'PicPay',
    323: 'Mercado Pago',
  };

  static String nomeBanco(String? bankId, String? org, String textoCompleto) {
    final cod = int.tryParse((bankId ?? '').replaceAll(RegExp(r'[^0-9]'), ''));
    if (cod != null && _codigosBancos.containsKey(cod)) return _codigosBancos[cod]!;
    final cab = textoCompleto.length > 600 ? textoCompleto.substring(0, 600) : textoCompleto;
    final achado = detectarBanco('${org ?? ''} $cab');
    if (achado != null) return achado;
    return (org != null && org.isNotEmpty) ? org : 'Outro';
  }

  static ResultadoImportacao lerOfx(String t, List<Regra> regras) {
    final bankId = _tag(t, 'BANKID');
    final org = _tag(t, 'ORG');
    final acct = _tag(t, 'ACCTID') ?? '';
    final cartao = RegExp('<CCSTMTRS>', caseSensitive: false).hasMatch(t);
    final banco = nomeBanco(bankId, org, t);
    final conta = cartao ? '$banco Cartão' : banco;
    final slug = '${normalizar(conta).replaceAll(RegExp('[^a-z0-9]'), '')}-${acct.replaceAll(RegExp('[^A-Za-z0-9]'), '')}';

    // Funciona com e sem a tag de fechamento </STMTTRN> (OFX SGML mal formado).
    final partes = t.split(RegExp('<STMTTRN>', caseSensitive: false)).skip(1);
    final lista = <Transacao>[];
    final tipos = <String, String?>{};
    var ignoradas = 0;
    for (var bloco in partes) {
      final fim = RegExp('</STMTTRN>|</BANKTRANLIST>|<STMTTRN>', caseSensitive: false).firstMatch(bloco);
      if (fim != null) bloco = bloco.substring(0, fim.start);

      final data = parseDataTexto(_tag(bloco, 'DTPOSTED') ?? _tag(bloco, 'DTUSER') ?? '');
      final valor = parseValor(_tag(bloco, 'TRNAMT') ?? '');
      if (data == null || valor == null || valor == 0) {
        ignoradas++;
        continue;
      }
      final memo = _tag(bloco, 'MEMO') ?? '';
      final nome = _tag(bloco, 'NAME') ?? '';
      var desc = memo.isNotEmpty ? memo : (nome.isNotEmpty ? nome : 'Sem descrição');
      if (memo.isNotEmpty && memo.length <= 12 && nome.isNotEmpty &&
          !normalizar(memo).contains(normalizar(nome))) {
        desc = '$memo - $nome';
      }
      desc = desc.replaceAll(RegExp(r'\s+'), ' ').trim();
      final fitid = _tag(bloco, 'FITID');
      final id = fitid != null
          ? 'ofx-$slug-$fitid'
          : 'ofx-$slug-${dataIso(data)}-${valor.toStringAsFixed(2)}-${desc.hashCode}';
      final tipoOfx = _tag(bloco, 'TRNTYPE');
      final tr = Transacao(
        id: id,
        data: data,
        descricao: desc,
        valor: valor,
        categoria: Categorizador.categorizar(desc, valor, regras),
        origem: 'ofx',
      );
      classificar(tr, banco: banco, cartao: cartao, tipoOfx: tipoOfx);
      lista.add(tr);
      tipos[id] = tipoOfx;
    }
    return ResultadoImportacao(
        transacoes: lista,
        banco: banco,
        cartao: cartao,
        formato: 'OFX',
        ignoradas: ignoradas,
        tipos: tipos);
  }

  // ---------------------------------------------------------------- CSV

  static List<String> _dividir(String linha, String sep) {
    final r = <String>[];
    final b = StringBuffer();
    var aspas = false;
    for (var i = 0; i < linha.length; i++) {
      final c = linha[i];
      if (c == '"') {
        if (aspas && i + 1 < linha.length && linha[i + 1] == '"') {
          b.write('"');
          i++;
        } else {
          aspas = !aspas;
        }
      } else if (c == sep && !aspas) {
        r.add(b.toString().trim());
        b.clear();
      } else {
        b.write(c);
      }
    }
    r.add(b.toString().trim());
    return r;
  }

  static ResultadoImportacao lerCsv(String t, String nomeArquivo, List<Regra> regras) {
    final linhas = t.split(RegExp(r'\r?\n')).where((l) => l.trim().isNotEmpty).toList();
    var iCab = -1;
    var sep = ',';
    for (var i = 0; i < linhas.length && i < 40; i++) {
      final n = normalizar(linhas[i]);
      if ((n.contains('data') || n.contains('date')) && (n.contains('valor') || n.contains('amount'))) {
        iCab = i;
        sep = ';'.allMatches(linhas[i]).length > ','.allMatches(linhas[i]).length ? ';' : ',';
        break;
      }
    }
    if (iCab < 0) {
      throw const FormatException('Não encontrei o cabeçalho com colunas de Data e Valor.');
    }
    final cab = _dividir(linhas[iCab], sep).map(normalizar).toList();
    int col(bool Function(String c) f) => cab.indexWhere(f);
    final iData = col((c) => c.startsWith('data') || c == 'date');
    final iValor = col((c) => c.startsWith('valor') || c == 'amount');
    final iDescr = col((c) =>
        c.contains('descri') || c == 'title' || c == 'titulo' || c == 'lancamento' || c == 'estabelecimento');
    final iHist = col((c) => c.contains('histor'));
    final iTipo = col((c) => c == 'tipo' || c == 'parcela' || c == 'parcelas');
    final iId = col((c) => c.startsWith('identificador') || c == 'id');
    if (iData < 0 || iValor < 0) {
      throw const FormatException('CSV sem colunas de Data e Valor reconhecíveis.');
    }
    // Fatura do cartão Nubank em CSV (date,title,amount): compra vem positiva.
    final nubankCartao = cab.contains('title') && cab.contains('amount');

    final nomeNorm = normalizar(nomeArquivo);
    final prefacio = linhas.take(iCab).join(' ');
    final cartao = nubankCartao ||
        RegExp(r'fatura|cartao|credito').hasMatch(nomeNorm) ||
        RegExp(r'fatura|cartao|limite').hasMatch(normalizar(prefacio));
    var banco = nubankCartao || cab.contains('identificador')
        ? 'Nubank'
        : (detectarBanco(nomeArquivo) ?? detectarBanco(prefacio));
    if (banco == null && cab.any((c) => c.contains('data lancamento'))) banco = 'Inter';
    banco ??= detectarBanco(t.length > 1500 ? t.substring(0, 1500) : t) ?? 'Outro';
    final slug = normalizar(cartao ? '$banco cartao' : banco).replaceAll(RegExp('[^a-z0-9]'), '');

    final lista = <Transacao>[];
    var ignoradas = 0;
    for (final linha in linhas.skip(iCab + 1)) {
      final c = _dividir(linha, sep);
      String campo(int i) => (i >= 0 && i < c.length) ? c[i] : '';
      final data = parseDataTexto(campo(iData));
      var valor = parseValor(campo(iValor));
      if (data == null || valor == null || valor == 0) {
        ignoradas++;
        continue;
      }
      if (nubankCartao) valor = -valor;
      final tipoCol = campo(iTipo);
      final partesDesc = [
        campo(iHist),
        campo(iDescr),
        if (RegExp(r'parcel', caseSensitive: false).hasMatch(tipoCol)) tipoCol,
      ].where((s) => s.isNotEmpty).toList();
      final desc = partesDesc.isEmpty ? 'Sem descrição' : partesDesc.join(' - ');
      final ident = campo(iId);
      final id = ident.isNotEmpty
          ? 'csv-$slug-$ident'
          : 'csv-$slug-${dataIso(data)}-${valor.toStringAsFixed(2)}-${desc.hashCode}';
      final tr = Transacao(
        id: id,
        data: data,
        descricao: desc,
        valor: valor,
        categoria: Categorizador.categorizar(desc, valor, regras),
        origem: 'csv',
      );
      lista.add(tr);
    }
    // Fatura de cartão: compras são a maioria. Se vierem positivas, inverte tudo.
    if (cartao && !nubankCartao) {
      final pos = lista.where((x) => x.valor > 0).length;
      if (pos > lista.length - pos) {
        for (final x in lista) {
          x.valor = -x.valor;
          x.categoria = Categorizador.categorizar(x.descricao, x.valor, regras);
        }
      }
    }
    for (final x in lista) {
      classificar(x, banco: banco, cartao: cartao);
    }
    return ResultadoImportacao(
        transacoes: lista,
        banco: banco,
        cartao: cartao,
        formato: 'CSV',
        ignoradas: ignoradas);
  }

  // ---------------------------------------------------------------- XML genérico

  /// Procura elementos que tenham filhos de data e valor
  /// (ex.: <lancamento><data>..</data><valor>..</valor><descricao>..</descricao></lancamento>).
  static ResultadoImportacao lerXmlGenerico(String t, List<Regra> regras) {
    final doc = XmlDocument.parse(t);
    final lista = <Transacao>[];
    var ignoradas = 0;
    for (final el in doc.descendantElements) {
      final filhos = el.childElements.toList();
      if (filhos.length < 2) continue;
      String? achar(bool Function(String n) f) {
        for (final f2 in filhos) {
          final n = normalizar(f2.name.local);
          if (f(n)) return f2.innerText.trim();
        }
        return null;
      }

      final ds = achar((n) => n.contains('data') || n.contains('date') || n.startsWith('dt'));
      final vs = achar((n) =>
          n.contains('valor') || n.contains('amount') || n.contains('value') || n.startsWith('vlr') || n == 'trnamt');
      if (ds == null || vs == null) continue;
      final data = parseDataTexto(ds);
      var valor = parseValor(vs);
      if (data == null || valor == null || valor == 0) {
        ignoradas++;
        continue;
      }
      final tipo = normalizar(achar((n) => n == 'tipo' || n == 'type' || n.contains('natureza')) ?? '');
      if (valor > 0 && (tipo.startsWith('d') || tipo.contains('saida') || tipo.contains('debit'))) {
        valor = -valor;
      }
      final desc = achar((n) =>
              n.contains('descri') || n.contains('histor') || n.contains('memo') || n == 'name' || n == 'nome') ??
          'Sem descrição';
      final tr = Transacao(
        id: 'xml-${dataIso(data)}-${valor.toStringAsFixed(2)}-${desc.hashCode}-${lista.length}',
        data: data,
        descricao: desc,
        valor: valor,
        categoria: Categorizador.categorizar(desc, valor, regras),
        origem: 'xml',
      );
      classificar(tr, banco: 'Outro');
      lista.add(tr);
    }
    return ResultadoImportacao(
        transacoes: lista, banco: 'Outro', formato: 'XML', ignoradas: ignoradas);
  }
}
