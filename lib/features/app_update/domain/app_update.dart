/// Datos de `version.json`, publicado junto a la página de descarga.
class AppUpdate {
  const AppUpdate({
    required this.version,
    required this.build,
    required this.apkUrl,
    this.notes = '',
  });

  /// Texto visible, p. ej. "1.0.1".
  final String version;

  /// Número de compilación (lo que va tras el `+` en `pubspec.yaml`).
  final int build;
  final String apkUrl;
  final String notes;

  /// Devuelve null si el JSON no tiene el formato esperado.
  static AppUpdate? tryParse(Object? json) {
    if (json is! Map) return null;
    final version = json['version'];
    final build = json['build'];
    final apkUrl = json['apkUrl'];
    if (version is! String || build is! int || apkUrl is! String) return null;
    final uri = Uri.tryParse(apkUrl);
    // Solo se abren enlaces https: el manifiesto viene de internet.
    if (uri == null || uri.scheme != 'https') return null;
    final notes = json['notes'];
    return AppUpdate(
      version: version,
      build: build,
      apkUrl: apkUrl,
      notes: notes is String ? notes : '',
    );
  }

  bool isNewerThan(int installedBuild) => build > installedBuild;
}
