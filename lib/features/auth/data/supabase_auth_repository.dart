import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/failure.dart';
import '../domain/auth_repository.dart';
import '../domain/profile.dart';

/// Clave en `user_metadata` que la Edge Function `admin-users` marca al invitar.
/// Solo afecta la UX (forzar pantalla "definir contraseña"); no es una barrera de seguridad.
const mustSetPasswordKey = 'must_set_password';

class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(this._client);

  final SupabaseClient _client;

  GoTrueClient get _auth => _client.auth;

  @override
  bool get hasSession => _auth.currentSession != null;

  @override
  bool get mustSetPassword =>
      _auth.currentUser?.userMetadata?[mustSetPasswordKey] == true;

  @override
  Stream<AuthEventType> get events => _auth.onAuthStateChange.map(
        (s) => switch (s.event) {
          AuthChangeEvent.signedIn => AuthEventType.signedIn,
          AuthChangeEvent.signedOut => AuthEventType.signedOut,
          AuthChangeEvent.passwordRecovery => AuthEventType.passwordRecovery,
          AuthChangeEvent.userUpdated => AuthEventType.userUpdated,
          _ => AuthEventType.other,
        },
      );

  @override
  Future<void> signIn({required String email, required String password}) async {
    try {
      await _auth.signInWithPassword(email: email.trim(), password: password);
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _auth.signOut();
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.resetPasswordForEmail(
        email.trim(),
        redirectTo: 'pe.sanjuanmacias.acolitos://auth-callback',
      );
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<void> verifyCode({
    required String email,
    required String code,
    required CodeKind kind,
  }) async {
    try {
      await _auth.verifyOTP(
        email: email.trim(),
        token: code.trim(),
        type: kind == CodeKind.recovery ? OtpType.recovery : OtpType.invite,
      );
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<void> setPassword(String password) async {
    try {
      await _auth.updateUser(
        UserAttributes(password: password, data: {mustSetPasswordKey: false}),
      );
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<Profile?> fetchMyProfile() async {
    final user = _auth.currentUser;
    if (user == null) return null;
    try {
      final row = await _client
          .from('profiles')
          .select()
          .eq('id', user.id)
          .maybeSingle();
      if (row == null) return null;
      return profileFromJson(row, email: user.email);
    } catch (e) {
      throw mapError(e);
    }
  }
}

/// Mapea una fila de `profiles` a la entidad de dominio.
Profile profileFromJson(Map<String, dynamic> json, {String? email}) {
  return Profile(
    id: json['id'] as String,
    firstNames: json['first_names'] as String,
    lastNames: json['last_names'] as String,
    category: AcolyteCategory.values.byName(json['category'] as String),
    role: AppRole.values.byName(json['role'] as String),
    joinedOn: DateTime.parse(json['joined_on'] as String),
    isActive: json['is_active'] as bool,
    avatarPath: json['avatar_path'] as String?,
    email: email,
  );
}
