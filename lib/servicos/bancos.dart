import 'package:flutter/material.dart';

import '../util/formatos.dart';

/// Bancos mais comuns (aparecem como atalhos nos seletores).
const bancosComuns = ['Itaú', 'Nubank', 'Santander', 'Inter', 'Bradesco', 'Banco do Brasil', 'Caixa', 'C6 Bank'];

/// Tipos de transação (o "meio" usado): Itaú Crédito, Itaú Pix, Itaú Débito...
const meios = ['Crédito', 'Débito', 'Pix', 'Boleto', 'TED/DOC', 'Dinheiro', 'Outro'];

const _cores = <String, int>{
  'nubank': 0xFF8A05BE,
  'itau': 0xFFEC7000,
  'santander': 0xFFEC0000,
  'inter': 0xFFFF7A00,
  'bradesco': 0xFFCC092F,
  'banco do brasil': 0xFFE8B400,
  'caixa': 0xFF005CA9,
  'c6': 0xFF242424,
  'picpay': 0xFF21C25E,
  'mercado pago': 0xFF009EE3,
  'pagbank': 0xFF2BB673,
};

/// Cor da marca do banco (usada nos cartões e no limite do crédito).
Color corBanco(String nome) {
  final n = normalizar(nome);
  for (final e in _cores.entries) {
    if (n.contains(e.key)) return Color(e.value);
  }
  return const Color(0xFF176B50);
}

/// Iniciais para o selo do banco ("Itaú" → "IT", "Banco do Brasil" → "BB").
String iniciaisBanco(String nome) {
  final partes = nome
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty && !const {'do', 'da', 'de'}.contains(p.toLowerCase()))
      .toList();
  if (partes.isEmpty) return '?';
  if (partes.length == 1) {
    final p = partes.first;
    return p.substring(0, p.length >= 2 ? 2 : 1).toUpperCase();
  }
  return (partes[0][0] + partes[1][0]).toUpperCase();
}

/// Detecta o banco a partir de um texto (nome do arquivo, cabeçalho, ORG...).
/// Retorna null se não reconhecer.
String? detectarBanco(String texto) {
  // Underscores, pontos e hífens (nomes de arquivo) viram espaços para o \b funcionar.
  final t = normalizar(texto).replaceAll(RegExp(r'[^a-z0-9]+'), ' ');
  bool tem(String p) => RegExp('\\b$p\\b').hasMatch(t);
  if (tem('nubank') || t.contains('nu pagamentos')) return 'Nubank';
  if (tem('santander')) return 'Santander';
  if (tem('itau') || t.contains('itau unibanco')) return 'Itaú';
  if (tem('banco inter') || tem('inter')) return 'Inter';
  if (tem('bradesco')) return 'Bradesco';
  if (t.contains('banco do brasil')) return 'Banco do Brasil';
  if (tem('caixa')) return 'Caixa';
  if (tem('c6')) return 'C6 Bank';
  if (tem('picpay')) return 'PicPay';
  if (t.contains('mercado pago')) return 'Mercado Pago';
  if (tem('pagbank') || tem('pagseguro')) return 'PagBank';
  return null;
}
