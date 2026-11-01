import 'profile.dart';

enum AuthEventType { signedIn, signedOut, passwordRecovery, userUpdated, other }

/// Contrato de autenticación. La implementación real usa Supabase Auth.
abstract interface class AuthRepository {
  /// Hay una sesión restaurada/activa.
  bool get hasSession;

  /// El usuario fue invitado y aún no definió su contraseña.
  bool get mustSetPassword;

  Stream<AuthEventType> get events;

  Future<void> signIn({required String email, required String password});
  Future<void> signOut();
  Future<void> sendPasswordReset(String email);

  /// Define la contraseña y marca la invitación como completada.
  Future<void> setPassword(String password);

  Future<Profile?> fetchMyProfile();
}
