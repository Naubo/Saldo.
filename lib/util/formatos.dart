import 'dart:math';

import 'package:intl/intl.dart';

final NumberFormat _moeda = NumberFormat.currency(locale: 'pt_BR', symbol: r'R$');
final NumberFormat _numero = NumberFormat('#,##0.00', 'pt_BR');
final Random _rnd = Random();

String fmtMoeda(double v) => _moeda.format(v);
String fmtNumero(double v) => _numero.format(v);
String fmtData(DateTime d) => DateFormat('dd/MM/yyyy', 'pt_BR').format(d);

String _maiuscula(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

String fmtDiaLongo(DateTime d) =>
    _maiuscula(DateFormat("EEEE, d 'de' MMMM", 'pt_BR').format(d));

String fmtMesAno(DateTime d) => _maiuscula(DateFormat('MMMM yyyy', 'pt_BR').format(d));

String fmtMesCurto(DateTime d) =>
    _maiuscula(DateFormat('MMM', 'pt_BR').format(d).replaceAll('.', ''));

String _dois(int n) => n.toString().padLeft(2, '0');

/// "2026-12"
String chaveMes(DateTime d) => '${d.year}-${_dois(d.month)}';

/// "2026-12-09"
String dataIso(DateTime d) => '${d.year}-${_dois(d.month)}-${_dois(d.day)}';

DateTime? parseDataIso(String s) {
  final m = RegExp(r'(\d{4})-(\d{2})-(\d{2})').firstMatch(s.trim());
  if (m == null) return null;
  return DateTime(int.parse(m.group(1)!), int.parse(m.group(2)!), int.parse(m.group(3)!));
}

/// Aceita datas em vários formatos: 2026-12-09, 09/12/2026, 09/12/26, 20261209...
DateTime? parseDataTexto(String s) {
  final t = s.trim();
  final iso = parseDataIso(t);
  if (iso != null) return iso;
  final br = RegExp(r'(\d{1,2})/(\d{1,2})/(\d{2,4})').firstMatch(t);
  if (br != null) {
    var ano = int.parse(br.group(3)!);
    if (ano < 100) ano += 2000;
    return DateTime(ano, int.parse(br.group(2)!), int.parse(br.group(1)!));
  }
  final dig = t.replaceAll(RegExp(r'[^0-9]'), '');
  if (dig.length >= 8) {
    final ano = int.parse(dig.substring(0, 4));
    final mes = int.parse(dig.substring(4, 6));
    final dia = int.parse(dig.substring(6, 8));
    if (ano > 1990 && mes >= 1 && mes <= 12 && dia >= 1 && dia <= 31) {
      return DateTime(ano, mes, dia);
    }
  }
  return null;
}

/// Converte textos de valor para double: "1.234,56", "-1234.56", "R$ 12,30", "45,00-".
double? parseValor(String entrada) {
  var s = entrada.trim().replaceAll(RegExp(r'[R$\s ]'), '');
  if (s.isEmpty) return null;
  var negativo = false;
  if (s.startsWith('-')) {
    negativo = true;
    s = s.substring(1);
  } else if (s.endsWith('-')) {
    negativo = true;
    s = s.substring(0, s.length - 1);
  } else if (s.startsWith('+')) {
    s = s.substring(1);
  }
  final iVirgula = s.lastIndexOf(',');
  final iPonto = s.lastIndexOf('.');
  if (iVirgula > iPonto) {
    // vírgula é o separador decimal (padrão brasileiro)
    s = s.replaceAll('.', '').replaceAll(',', '.');
  } else if (iPonto > iVirgula && iVirgula >= 0) {
    // ponto é decimal e vírgula é milhar (padrão americano)
    s = s.replaceAll(',', '');
  } else if (iPonto >= 0 && '.'.allMatches(s).length > 1) {
    // vários pontos: são separadores de milhar
    s = s.replaceAll('.', '');
  }
  final v = double.tryParse(s);
  if (v == null) return null;
  return negativo ? -v : v;
}

const _comAcento = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
const _semAcento = 'aaaaaeeeeiiiiooooouuuucn';

/// Minúsculas e sem acentos, para comparar textos.
String normalizar(String s) {
  final b = StringBuffer();
  for (final ch in s.toLowerCase().split('')) {
    final i = _comAcento.indexOf(ch);
    b.write(i >= 0 ? _semAcento[i] : ch);
  }
  return b.toString();
}

String novoId() =>
    '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${_rnd.nextInt(1 << 20).toRadixString(36)}';
