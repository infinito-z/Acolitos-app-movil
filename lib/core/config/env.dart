/// Configuración inyectada con `--dart-define-from-file=env/dev.json`.
/// Nunca incluir la service_role key aquí.
abstract final class Env {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  /// Dónde se publica `version.json` (página de descarga). Vacío = sin avisos.
  static const updateManifestUrl = String.fromEnvironment(
    'UPDATE_MANIFEST_URL',
    defaultValue: 'https://infinito-z.github.io/Acolitos-app-movil/version.json',
  );

  static bool get hasSupabase =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
}
