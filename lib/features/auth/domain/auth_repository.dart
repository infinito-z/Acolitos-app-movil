import 'profile.dart';

/// Para qué se usa el código de un solo uso enviado por correo.
enum CodeKind { recovery, invite }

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
  /// Envía por correo un código de recuperación (no un enlace: los escáneres de
  /// correo consumen los enlaces de un solo uso antes de que el usuario los abra).
  Future<void> sendPasswordReset(String email);

  /// Canjea el código recibido por correo y abre sesión. Después hay que definir
  /// la contraseña con [setPassword].
  Future<void> verifyCode({
    required String email,
    required String code,
    required CodeKind kind,
  });

  /// Define la contraseña y marca la invitación como completada.
  Future<void> setPassword(String password);

  Future<Profile?> fetchMyProfile();
}
