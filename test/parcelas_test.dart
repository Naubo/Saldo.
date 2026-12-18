import 'package:financas_app/estado.dart';
import 'package:financas_app/modelos.dart';
import 'package:financas_app/servicos/classificador.dart';
import 'package:flutter_test/flutter_test.dart';

Transacao compra(String desc, double valor, DateTime data, {String banco = 'Itaú', String meio = 'Crédito'}) {
  final t = Transacao(id: 't-$desc-${data.month}', data: data, descricao: desc, valor: valor, categoria: 'Outros');
  classificar(t, banco: banco, meio: meio);
  return t;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('detectarMeio', () {
    test('Pix, débito, crédito, boleto e TED', () {
      expect(detectarMeio('PIX ENVIADO FULANO'), 'Pix');
      expect(detectarMeio('COMPRA NO DEBITO MERCADO'), 'Débito');
      expect(detectarMeio('COMPRA CARTAO CREDITO LOJA'), 'Crédito');
      expect(detectarMeio('PAGAMENTO BOLETO LUZ'), 'Boleto');
      expect(detectarMeio('TED RECEBIDA'), 'TED/DOC');
      expect(detectarMeio('SAQUE ATM'), 'Dinheiro');
      expect(detectarMeio('MERCADO XYZ', cartao: true), 'Crédito');
      expect(detectarMeio('CREDITO EM CONTA'), 'Outro');
    });
  });

  group('detectarParcela', () {
    test('reconhece parcelas', () {
      expect(detectarParcela('Mercado Livre - Parcela 3/10')?.numero, 3);
      expect(detectarParcela('Mercado Livre - Parcela 3/10')?.base, 'Mercado Livre');
      expect(detectarParcela('Parcela 1 de 3')?.total, 3);
      expect(detectarParcela('Amazon (2/12)', creditoSemPalavra: true)?.total, 12);
      expect(detectarParcela('LOJA XPTO 03/10', creditoSemPalavra: true)?.base, 'LOJA XPTO');
    });
    test('não confunde datas com parcelas', () {
      expect(detectarParcela('COMPRA 15/12', creditoSemPalavra: true), isNull);
      expect(detectarParcela('LOJA 03/10/2026', creditoSemPalavra: true), isNull);
      expect(detectarParcela('LOJA 03/10'), isNull); // sem crédito, não assume
      expect(detectarParcela('Netflix', creditoSemPalavra: true), isNull);
    });
  });

  group('projeção de parcelas', () {
    test('cria as parcelas restantes nos meses seguintes', () {
      final e = AppEstado();
      final t = compra('TV LOJA - Parcela 3/6', -100, DateTime(2026, 11, 28));
      e.salvarTransacao(t);
      final ps = e.previstos..sort((a, b) => a.mes.compareTo(b.mes));
      expect(ps.length, 3);
      expect(ps.map((p) => p.mes).toList(), ['2026-12', '2027-01', '2027-02']);
      expect(ps.map((p) => p.parcelaNum).toList(), [4, 5, 6]);
      expect(ps.first.descricao, 'TV LOJA');
      expect(ps.first.valor, -100);
      expect(ps.first.conta, 'Itaú Crédito');
    });

    test('importar a parcela seguinte substitui a prevista', () {
      final e = AppEstado();
      e.salvarTransacao(compra('TV LOJA - Parcela 3/6', -100, DateTime(2026, 11, 28)));
      e.adicionarImportados([compra('TV LOJA - Parcela 4/6', -100, DateTime(2026, 12, 28))]);
      expect(e.previstos.map((p) => p.parcelaNum).toList()..sort(), [5, 6]);
    });

    test('limite do cartão considera compras do mês e parcelas futuras', () {
      final e = AppEstado();
      e.mes = DateTime(2026, 11);
      e.salvarTransacao(compra('TV LOJA - Parcela 3/6', -100, DateTime(2026, 11, 28)));
      e.salvarTransacao(compra('MERCADO', -50, DateTime(2026, 11, 10)));
      e.definirLimite('Itaú', 1000);
      expect(e.cartoes(), ['Itaú']);
      expect(e.compraCreditoMes('Itaú'), 150);
      expect(e.parcelasFuturas('Itaú'), 300);
      expect(e.usadoCartao('Itaú'), 450);
    });
  });

  test('dados antigos (campo conta) são migrados', () {
    final t = Transacao.fromJson({
      'id': 'x', 'data': '2026-12-01', 'descricao': 'LOJA', 'valor': -10, 'conta': 'Nubank Cartão',
    });
    expect(t.banco, 'Nubank');
    expect(t.meio, 'Crédito');
    expect(t.conta, 'Nubank Crédito');
  });
}
