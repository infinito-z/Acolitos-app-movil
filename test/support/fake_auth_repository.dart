import 'dart:async';

import 'package:acolitos_app/core/errors/failure.dart';
import 'package:acolitos_app/features/auth/domain/auth_repository.dart';
import 'package:acolitos_app/features/auth/domain/profile.dart';

Profile testProfile({AppRole role = AppRole.acolito, bool isActive = true}) =>
    Profile(
      id: 'user-1',
      firstNames: 'Mateo Alonso',
      lastNames: 'Quispe Vargas',
      category: AcolyteCategory.mayores,
      role: role,
      joinedOn: DateTime(2021, 2, 20),
      isActive: isActive,
      email: 'mateo@correo.pe',
    );

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({
    this.session = false,
    this.mustSet = false,
    this.profile,
  });

  bool session;
  bool mustSet;
  Profile? profile;

  /// Si no es nulo, `signIn` falla con este mensaje.
  String? signInError;
  final calls = <String>[];
  final _events = StreamController<AuthEventType>.broadcast();

  void emit(AuthEventType e) => _events.add(e);

  @override
  bool get hasSession => session;

  @override
  bool get mustSetPassword => mustSet;

  @override
  Stream<AuthEventType> get events => _events.stream;

  @override
  Future<void> signIn({required String email, required String password}) async {
    calls.add('signIn:$email');
    if (signInError != null) throw AppFailure(signInError!);
    session = true;
    emit(AuthEventType.signedIn);
  }

  @override
  Future<void> signOut() async {
    calls.add('signOut');
    session = false;
    emit(AuthEventType.signedOut);
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    calls.add('reset:$email');
  }

  /// Código válido en los tests.
  static const validCode = '123456';

  @override
  Future<void> verifyCode({
    required String email,
    required String code,
    required CodeKind kind,
  }) async {
    calls.add('verify:${kind.name}:$email:$code');
    if (code != validCode) {
      throw const AppFailure('El código es incorrecto o ya venció. Pide uno nuevo.');
    }
    session = true;
    mustSet = true;
    emit(AuthEventType.signedIn);
  }

  @override
  Future<void> setPassword(String password) async {
    calls.add('setPassword');
    mustSet = false;
    emit(AuthEventType.userUpdated);
  }

  @override
  Future<Profile?> fetchMyProfile() async => session ? profile : null;
}
