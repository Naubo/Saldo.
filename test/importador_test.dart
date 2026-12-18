import 'dart:io';

import 'package:financas_app/modelos.dart';
import 'package:financas_app/servicos/importador.dart';
import 'package:financas_app/util/formatos.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final regras = Regra.padrao();

  ResultadoImportacao abrir(String nome) =>
      Importador.ler(nome, File('exemplos/$nome').readAsBytesSync(), regras);

  test('parseValor entende formatos brasileiros e americanos', () {
    expect(parseValor('1.234,56'), 1234.56);
    expect(parseValor('-1234.56'), -1234.56);
    expect(parseValor(r'R$ 12,30'), 12.30);
    expect(parseValor('45,00-'), -45.0);
    expect(parseValor('1,234.56'), 1234.56);
  });

  test('OFX SGML do Itaú', () {
    final r = abrir('itau_exemplo.ofx');
    expect(r.banco, 'Itaú');
    expect(r.transacoes.length, 4);
    final porDesc = {for (final t in r.transacoes) t.descricao: t};
    expect(porDesc['SALARIO ADIUM']!.categoria, 'Salário');
    expect(porDesc['POSTO SHELL SAO ROQUE']!.categoria, 'Transporte');
    expect(porDesc['IFOOD *RESTAURANTE']!.valor, -32.5);
    expect(porDesc['IMPOSTO IOF']!.categoria, 'Impostos e taxas'); // "imposto" não casa com "posto"
  });

  test('OFX XML do cartão Nubank', () {
    final r = abrir('nubank_cartao_exemplo.ofx');
    expect(r.banco, 'Nubank');
    expect(r.cartao, isTrue);
    expect(r.transacoes.every((t) => t.meio == 'Crédito'), isTrue);
    expect(r.transacoes.first.conta, 'Nubank Crédito');
    expect(r.transacoes.length, 3);
    expect(r.transacoes.firstWhere((t) => t.valor == 800).categoria, 'Pagamento de fatura');
    expect(r.transacoes.firstWhere((t) => t.valor == -210.35).categoria, 'Mercado');
  });

  test('CSV da conta Nubank', () {
    final r = abrir('nubank_conta_exemplo.csv');
    expect(r.banco, 'Nubank');
    expect(r.transacoes.length, 3);
    expect(r.transacoes.firstWhere((t) => t.valor == -64.9).categoria, 'Saúde');
  });

  test('CSV do Inter com linhas antes do cabeçalho', () {
    final r = abrir('inter_exemplo.csv');
    expect(r.banco, 'Inter');
    expect(r.transacoes.length, 3);
    expect(r.transacoes.firstWhere((t) => t.valor == 1234.56).descricao, 'Pix recebido - Cliente');
    expect(r.transacoes.firstWhere((t) => t.valor == -23.45).categoria, 'Transporte');
  });

  test('Fatura do Itaú em CSV: banco, crédito, sinais e parcelas', () {
    final r = abrir('itau_fatura_exemplo.csv');
    expect(r.banco, 'Itaú');
    expect(r.cartao, isTrue);
    expect(r.transacoes.every((t) => t.valor < 0 && t.conta == 'Itaú Crédito'), isTrue);
    final ml = r.transacoes.firstWhere((t) => t.descricao.contains('MERCADO LIVRE'));
    expect((ml.parcelaNum, ml.parcelaTotal), (3, 10));
    final loja = r.transacoes.firstWhere((t) => t.descricao.contains('XPTO'));
    expect((loja.parcelaNum, loja.parcelaTotal), (3, 10));
    expect(r.transacoes.firstWhere((t) => t.descricao.contains('IFOOD')).parcelada, isFalse);
  });
}
