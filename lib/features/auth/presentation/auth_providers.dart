import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../data/supabase_auth_repository.dart';
import '../domain/auth_repository.dart';
import '../domain/profile.dart';

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => SupabaseAuthRepository(ref.watch(supabaseClientProvider)),
);

enum AuthStatus {
  signedOut,

  /// Sesión válida pero debe definir contraseña (invitación o recuperación).
  needsPassword,
  signedIn,
}

class AuthController extends Notifier<AuthStatus> {
  StreamSubscription<AuthEventType>? _sub;

  /// Mientras se canjea un código, los eventos de sesión no deben llevar a Inicio
  /// (primero hay que definir la contraseña).
  bool _verifying = false;

  AuthRepository get _repo => ref.read(authRepositoryProvider);

  @override
  AuthStatus build() {
    final repo = ref.watch(authRepositoryProvider);
    _sub = repo.events.listen(_onEvent);
    ref.onDispose(() => _sub?.cancel());
    return _fromSession(repo);
  }

  AuthStatus _fromSession(AuthRepository repo) {
    if (!repo.hasSession) return AuthStatus.signedOut;
    return repo.mustSetPassword ? AuthStatus.needsPassword : AuthStatus.signedIn;
  }

  void _onEvent(AuthEventType event) {
    if (_verifying &&
        (event == AuthEventType.signedIn ||
            event == AuthEventType.userUpdated ||
            event == AuthEventType.passwordRecovery)) {
      return;
    }
    switch (event) {
      case AuthEventType.signedOut:
        state = AuthStatus.signedOut;
      case AuthEventType.passwordRecovery:
        state = AuthStatus.needsPassword;
      case AuthEventType.signedIn:
      case AuthEventType.userUpdated:
        // Mientras define su contraseña no se degrada a signedIn por eventos
        // intermedios; solo [setPassword] lo libera.
        if (state != AuthStatus.needsPassword) state = _fromSession(_repo);
      case AuthEventType.other:
        break;
    }
  }

  Future<void> signIn(String email, String password) =>
      _repo.signIn(email: email, password: password);

  Future<void> sendPasswordReset(String email) => _repo.sendPasswordReset(email);

  /// Canjea el código del correo; si es válido pasa a definir la contraseña.
  Future<void> verifyCode(String email, String code, CodeKind kind) async {
    _verifying = true;
    try {
      await _repo.verifyCode(email: email, code: code, kind: kind);
      state = AuthStatus.needsPassword;
    } finally {
      _verifying = false;
    }
  }

  Future<void> setPassword(String password) async {
    await _repo.setPassword(password);
    state = AuthStatus.signedIn;
  }

  Future<void> signOut() => _repo.signOut();
}

final authControllerProvider =
    NotifierProvider<AuthController, AuthStatus>(AuthController.new);

/// Perfil del usuario actual. Si la cuenta fue desactivada se cierra la sesión.
final currentProfileProvider = FutureProvider<Profile?>((ref) async {
  final status = ref.watch(authControllerProvider);
  if (status == AuthStatus.signedOut) return null;
  final repo = ref.read(authRepositoryProvider);
  final profile = await repo.fetchMyProfile();
  if (profile != null && !profile.isActive) {
    await repo.signOut();
    return null;
  }
  return profile;
});

/// Rol efectivo. Solo para UX: la autorización real vive en RLS.
final currentRoleProvider = Provider<AppRole>(
  (ref) => ref.watch(currentProfileProvider).value?.role ?? AppRole.acolito,
);
