import 'package:acolitos_app/features/auth/domain/auth_repository.dart';
import 'package:acolitos_app/features/auth/presentation/auth_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_auth_repository.dart';

ProviderContainer containerFor(FakeAuthRepository repo) {
  final c = ProviderContainer(
    overrides: [authRepositoryProvider.overrideWithValue(repo)],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('estado inicial según la sesión restaurada', () {
    expect(
      containerFor(FakeAuthRepository()).read(authControllerProvider),
      AuthStatus.signedOut,
    );
    expect(
      containerFor(FakeAuthRepository(session: true))
          .read(authControllerProvider),
      AuthStatus.signedIn,
    );
    expect(
      containerFor(FakeAuthRepository(session: true, mustSet: true))
          .read(authControllerProvider),
      AuthStatus.needsPassword,
    );
  });

  test('signIn lleva a signedIn y signOut a signedOut', () async {
    final repo = FakeAuthRepository();
    final c = containerFor(repo);
    c.listen(authControllerProvider, (_, _) {});

    await c.read(authControllerProvider.notifier).signIn('a@b.pe', 'x');
    await Future<void>.delayed(Duration.zero);
    expect(c.read(authControllerProvider), AuthStatus.signedIn);

    await c.read(authControllerProvider.notifier).signOut();
    await Future<void>.delayed(Duration.zero);
    expect(c.read(authControllerProvider), AuthStatus.signedOut);
  });

  test('invitación: signedIn con must_set_password pasa a needsPassword', () async {
    final repo = FakeAuthRepository();
    final c = containerFor(repo);
    c.listen(authControllerProvider, (_, _) {});

    repo
      ..session = true
      ..mustSet = true
      ..emit(AuthEventType.signedIn);
    await Future<void>.delayed(Duration.zero);
    expect(c.read(authControllerProvider), AuthStatus.needsPassword);
  });

  test('recuperación: eventos intermedios no la degradan a signedIn', () async {
    final repo = FakeAuthRepository(session: true);
    final c = containerFor(repo);
    c.listen(authControllerProvider, (_, _) {});

    repo.emit(AuthEventType.passwordRecovery);
    await Future<void>.delayed(Duration.zero);
    expect(c.read(authControllerProvider), AuthStatus.needsPassword);

    repo.emit(AuthEventType.signedIn);
    repo.emit(AuthEventType.userUpdated);
    await Future<void>.delayed(Duration.zero);
    expect(c.read(authControllerProvider), AuthStatus.needsPassword);

    await c.read(authControllerProvider.notifier).setPassword('nueva-clave-1');
    expect(c.read(authControllerProvider), AuthStatus.signedIn);
  });

  test('signIn propaga el mensaje de error del repositorio', () async {
    final repo = FakeAuthRepository()..signInError = 'Correo o contraseña incorrectos.';
    final c = containerFor(repo);
    expect(
      () => c.read(authControllerProvider.notifier).signIn('a@b.pe', 'mala'),
      throwsA(predicate((e) => e.toString().contains('incorrectos'))),
    );
  });
}
