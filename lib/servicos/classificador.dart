import '../modelos.dart';
import '../util/formatos.dart';

/// Resultado da detecção de parcela em uma descrição.
class ParcelaDetectada {
  final int numero;
  final int total;
  final String base; // descrição sem o trecho "3/10"
  const ParcelaDetectada(this.numero, this.total, this.base);
}

final _parcelaComPalavra = RegExp(
  r'parc(?:ela(?:mento)?|\.)?\s*[:=#\-]?\s*(\d{1,2})\s*(?:/|de|\-)\s*(\d{1,2})',
  caseSensitive: false,
);
final _parcelaFinal = RegExp(r'(?:^|[\s\-(])(\d{1,2})\s*/\s*(\d{1,2})\)?\s*$');

/// Descobre o tipo da transação (Crédito, Débito, Pix...) pela descrição.
/// [cartao] = o arquivo é fatura de cartão. [tipoOfx] = TRNTYPE do OFX.
String detectarMeio(String descricao, {bool cartao = false, String? tipoOfx}) {
  if (cartao) return 'Crédito';
  final t = normalizar(descricao);
  if (RegExp(r'compra.{0,20}credito|cartao de credito|cartao credito|\bcred\b.{0,5}parc').hasMatch(t)) {
    return 'Crédito';
  }
  if (RegExp(r'compra.{0,20}debito|cartao de debito|debito automatico|compra cartao deb|\bdebito\b')
      .hasMatch(t)) {
    return 'Débito';
  }
  if (RegExp(r'\bpix\b').hasMatch(t)) return 'Pix';
  if (RegExp(r'boleto|sispag|convenio|pagto cobranca|pagamento de titulo').hasMatch(t)) return 'Boleto';
  if (RegExp(r'\bted\b|\bdoc\b|transferencia|\btransf\b').hasMatch(t)) return 'TED/DOC';
  if (RegExp(r'saque|\batm\b').hasMatch(t)) return 'Dinheiro';
  final tipo = (tipoOfx ?? '').toUpperCase();
  if (tipo == 'POS') return 'Débito';
  if (tipo == 'ATM' || tipo == 'CASH') return 'Dinheiro';
  return 'Outro';
}

/// Procura "Parcela 3/10", "3 de 10", "(2/12)" etc. [creditoSemPalavra]: aceita
/// também "LOJA 03/10" no fim da descrição (comum em fatura de cartão).
ParcelaDetectada? detectarParcela(String descricao, {bool creditoSemPalavra = false}) {
  bool valida(int n, int t) => t >= 2 && t <= 60 && n >= 1 && n <= t;

  final m = _parcelaComPalavra.firstMatch(descricao);
  if (m != null) {
    final n = int.parse(m.group(1)!), t = int.parse(m.group(2)!);
    if (valida(n, t)) {
      return ParcelaDetectada(n, t, _limpar(descricao.replaceRange(m.start, m.end, ' ')));
    }
  }
  if (creditoSemPalavra) {
    final b = _parcelaFinal.firstMatch(descricao);
    if (b != null) {
      final n = int.parse(b.group(1)!), t = int.parse(b.group(2)!);
      if (valida(n, t)) {
        return ParcelaDetectada(n, t, _limpar(descricao.substring(0, b.start)));
      }
    }
  }
  return null;
}

String _limpar(String s) {
  var r = s.replaceAll(RegExp(r'\(\s*\)'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  r = r.replaceAll(RegExp(r'^[\s\-–:/]+|[\s\-–:/(]+$'), '').trim();
  return r.isEmpty ? s.trim() : r;
}

/// Identificador comum a todas as parcelas da mesma compra.
String montarGrupo(String base, int total, String banco, double valor) =>
    '${normalizar(base).replaceAll(RegExp('[^a-z0-9]'), '')}-$total-'
    '${normalizar(banco).replaceAll(RegExp('[^a-z0-9]'), '')}-${valor.abs().toStringAsFixed(2)}';

/// Preenche banco, meio e parcela de um lançamento.
/// [meio] força o tipo; se null, detecta pela descrição.
/// [detectarParcelas] liga/desliga o reconhecimento de parcelas.
void classificar(
  Transacao t, {
  String? banco,
  String? meio,
  bool cartao = false,
  String? tipoOfx,
  bool detectarParcelas = true,
}) {
  if (banco != null) t.banco = banco;
  t.meio = meio ?? detectarMeio(t.descricao, cartao: cartao, tipoOfx: tipoOfx);
  t.parcelaNum = 0;
  t.parcelaTotal = 0;
  t.grupo = '';
  if (!detectarParcelas || t.valor >= 0) return;
  final p = detectarParcela(t.descricao, creditoSemPalavra: t.meio == 'Crédito');
  if (p == null) return;
  t.parcelaNum = p.numero;
  t.parcelaTotal = p.total;
  t.grupo = montarGrupo(p.base, p.total, t.banco, t.valor);
}

/// Descrição sem o trecho de parcela (para exibir nas parcelas futuras).
String descricaoBase(Transacao t) {
  if (!t.parcelada) return t.descricao;
  return detectarParcela(t.descricao, creditoSemPalavra: true)?.base ?? t.descricao;
}
