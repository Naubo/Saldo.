import 'dart:convert';

import 'package:http/http.dart' as http;

/// Conversa com o Apps Script publicado como "App da Web" na sua planilha.
class PlanilhaSync {
  static const _tempo = Duration(seconds: 60);

  /// Envia tudo para a planilha (o app é a fonte da verdade).
  static Future<Map<String, dynamic>> enviar(
      String url, String token, Map<String, dynamic> dados) async {
    final corpo = jsonEncode({...dados, 'token': token});
    final resp = await http
        .post(
          Uri.parse(url.trim()),
          headers: {'Content-Type': 'text/plain;charset=utf-8'},
          body: corpo,
        )
        .timeout(_tempo);

    // O Apps Script executa o doPost e responde com um redirecionamento (302)
    // para o resultado. Seguimos o redirecionamento com GET para ler a resposta.
    if (resp.statusCode == 302 || resp.statusCode == 303 || resp.statusCode == 301) {
      final destino = resp.headers['location'];
      if (destino == null) return {'ok': true};
      final r2 = await http.get(Uri.parse(destino)).timeout(_tempo);
      return _ler(r2);
    }
    return _ler(resp);
  }

  /// Baixa os dados da planilha (para restaurar em outro celular, por exemplo).
  static Future<Map<String, dynamic>> baixar(String url, String token) async {
    final uri = Uri.parse(url.trim()).replace(queryParameters: {
      'acao': 'pull',
      'token': token,
    });
    final resp = await http.get(uri).timeout(_tempo);
    return _ler(resp);
  }

  static Future<Map<String, dynamic>> testar(String url, String token) async {
    final uri = Uri.parse(url.trim()).replace(queryParameters: {'token': token});
    final resp = await http.get(uri).timeout(_tempo);
    return _ler(resp);
  }

  static Map<String, dynamic> _ler(http.Response r) {
    if (r.statusCode != 200) {
      throw Exception('A planilha respondeu com erro HTTP ${r.statusCode}.');
    }
    final corpo = utf8.decode(r.bodyBytes);
    if (corpo.trimLeft().startsWith('<')) {
      throw Exception(
          'Resposta inesperada. Confira se o App da Web foi implantado com acesso "Qualquer pessoa" e se a URL termina em /exec.');
    }
    final j = jsonDecode(corpo);
    if (j is! Map<String, dynamic>) throw Exception('Resposta inválida da planilha.');
    if (j['ok'] != true) throw Exception(j['erro']?.toString() ?? 'Erro desconhecido na planilha.');
    return j;
  }
}
