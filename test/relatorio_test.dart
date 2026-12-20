import 'package:financas_app/servicos/relatorio_pdf.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  test('nome do arquivo: Relatorio_Mes_Ano', () {
    expect(RelatorioPdf.nomeArquivo([DateTime(2026, 12)]), 'Relatorio_Dezembro_2026');
    expect(RelatorioPdf.nomeArquivo([DateTime(2026, 3)]), 'Relatorio_Marco_2026');
    expect(RelatorioPdf.nomeArquivo([DateTime(2026, 12), DateTime(2026, 10)]), 'Relatorio_Outubro_a_Dezembro_2026');
    expect(RelatorioPdf.nomeArquivo([DateTime(2025, 12), DateTime(2026, 2)]), 'Relatorio_Dezembro_2025_a_Fevereiro_2026');
  });
}
