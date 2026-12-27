import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../domain/app_update.dart';

/// Consulta `version.json`. Cualquier fallo (sin red, JSON roto) devuelve null:
/// buscar actualizaciones nunca debe molestar al usuario.
Future<AppUpdate?> fetchLatestUpdate(String manifestUrl) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
  try {
    final request = await client
        .getUrl(Uri.parse(manifestUrl))
        .timeout(const Duration(seconds: 6));
    final response = await request.close().timeout(const Duration(seconds: 6));
    if (response.statusCode != 200) return null;
    final body = await response
        .transform(utf8.decoder)
        .join()
        .timeout(const Duration(seconds: 6));
    return AppUpdate.tryParse(jsonDecode(body));
  } on Object {
    return null;
  } finally {
    client.close(force: true);
  }
}
