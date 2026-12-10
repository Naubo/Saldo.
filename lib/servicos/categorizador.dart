import '../modelos.dart';
import '../util/formatos.dart';

class Categorizador {
  /// Escolhe a categoria pela primeira regra cuja palavra aparece no início
  /// de alguma palavra da descrição ("posto" casa com "POSTO SHELL",
  /// mas não com "IMPOSTO").
  static String categorizar(String descricao, double valor, List<Regra> regras) {
    final texto = normalizar(descricao);
    for (final r in regras) {
      if (casa(texto, normalizar(r.palavra))) return r.categoria;
    }
    return valor > 0 ? 'Outras receitas' : 'Outros';
  }

  static bool casa(String textoNormalizado, String palavraNormalizada) {
    final p = palavraNormalizada.trim();
    if (p.isEmpty) return false;
    return RegExp('(^|[^a-z0-9])${RegExp.escape(p)}').hasMatch(textoNormalizado);
  }

  /// Sugere uma palavra-chave a partir de uma descrição, para criar regra.
  static String sugerirPalavra(String descricao) {
    // Em descrições do tipo "Transferência enviada pelo Pix - FULANO - ...",
    // o trecho mais útil costuma ser o nome depois do primeiro " - ".
    final partes = descricao.split(' - ').map((p) => p.trim()).toList();
    var base = descricao;
    if (partes.length > 1 && RegExp('[A-Za-zÀ-ú]{3,}').hasMatch(partes[1])) {
      base = partes[1];
    }
    final limpo = normalizar(base)
        .replaceAll(RegExp(r'[0-9*#/\\\-.:•]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return limpo.split(' ').where((p) => p.length > 1).take(3).join(' ');
  }
}
