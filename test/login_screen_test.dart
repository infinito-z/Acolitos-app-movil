import 'package:acolitos_app/app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'support/fake_auth_repository.dart';
import 'support/fakes.dart';

Future<FakeAuthRepository> pumpLogin(
  WidgetTester tester, {
  FakeAuthRepository? repo,
}) async {
  final r = repo ?? FakeAuthRepository(profile: testProfile());
  await tester.pumpWidget(
    ProviderScope(
      overrides: appOverrides(auth: r),
      child: const AcolitosApp(),
    ),
  );
  await tester.pumpAndSettle();
  return r;
}

void main() {
  setUpAll(() => initializeDateFormatting('es_PE'));

  testWidgets('campos vacíos muestran validaciones y no llaman al servidor',
      (tester) async {
    final repo = await pumpLogin(tester);
    await tester.tap(find.text('Ingresar'));
    await tester.pumpAndSettle();
    expect(find.text('Escribe tu correo.'), findsOneWidget);
    expect(find.text('Escribe tu contraseña.'), findsOneWidget);
    expect(repo.calls, isEmpty);
  });

  testWidgets('correo inválido', (tester) async {
    await pumpLogin(tester);
    await tester.enterText(find.byType(TextField).at(0), 'no-es-correo');
    await tester.enterText(find.byType(TextField).at(1), 'abc');
    await tester.tap(find.text('Ingresar'));
    await tester.pumpAndSettle();
    expect(find.text('El correo no es válido.'), findsOneWidget);
  });

  testWidgets('credenciales incorrectas muestran el error', (tester) async {
    final repo = FakeAuthRepository(profile: testProfile())
      ..signInError = 'Correo o contraseña incorrectos.';
    await pumpLogin(tester, repo: repo);
    await tester.enterText(find.byType(TextField).at(0), 'a@b.pe');
    await tester.enterText(find.byType(TextField).at(1), 'mala');
    await tester.tap(find.text('Ingresar'));
    await tester.pumpAndSettle();
    expect(find.text('Correo o contraseña incorrectos.'), findsOneWidget);
    expect(find.text('Bienvenido'), findsOneWidget);
  });

  testWidgets('login correcto entra a la app', (tester) async {
    final repo = await pumpLogin(tester);
    await tester.enterText(find.byType(TextField).at(0), ' mateo@correo.pe ');
    await tester.enterText(find.byType(TextField).at(1), 'clave-segura');
    await tester.tap(find.text('Ingresar'));
    await tester.pumpAndSettle();
    expect(repo.calls, contains('signIn: mateo@correo.pe '));
    expect(find.text('Bienvenido'), findsNothing);
    expect(find.text('Perfil'), findsOneWidget);
  });

  testWidgets('recuperar contraseña envía el código y pasa a pedirlo', (tester) async {
    final repo = await pumpLogin(tester);
    await tester.tap(find.text('¿Olvidaste tu contraseña?'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'mateo@correo.pe');
    await tester.tap(find.text('Enviar código'));
    await tester.pumpAndSettle();
    expect(repo.calls, contains('reset:mateo@correo.pe'));
    expect(find.text('Ingresa tu código'), findsOneWidget);
    // El correo llega ya escrito.
    expect(find.text('mateo@correo.pe'), findsOneWidget);
  });

  testWidgets('código correcto lleva a definir la contraseña', (tester) async {
    final repo = await pumpLogin(tester);
    await tester.tap(find.text('¿Olvidaste tu contraseña?'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'mateo@correo.pe');
    await tester.tap(find.text('Enviar código'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(1), FakeAuthRepository.validCode);
    await tester.tap(find.text('Verificar código'));
    await tester.pumpAndSettle();

    expect(repo.calls, contains('verify:recovery:mateo@correo.pe:123456'));
    expect(find.text('Crea tu contraseña'), findsOneWidget);
    expect(find.text('Perfil'), findsNothing); // no pasó por Inicio
  });

  testWidgets('código incorrecto muestra el error y se queda', (tester) async {
    final repo = await pumpLogin(tester);
    await tester.tap(find.text('¿Olvidaste tu contraseña?'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'mateo@correo.pe');
    await tester.tap(find.text('Enviar código'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(1), '999999');
    await tester.tap(find.text('Verificar código'));
    await tester.pumpAndSettle();

    expect(find.textContaining('incorrecto o ya venció'), findsOneWidget);
    expect(find.text('Crea tu contraseña'), findsNothing);
    expect(repo.session, isFalse);
  });

  testWidgets('el código solo acepta de 6 a 10 dígitos', (tester) async {
    final repo = await pumpLogin(tester);
    await tester.tap(find.text('Tengo un código de invitación'));
    await tester.pumpAndSettle();
    expect(find.text('Activa tu cuenta'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(0), 'ana@correo.pe');
    await tester.enterText(find.byType(TextField).at(1), '123');
    await tester.tap(find.text('Verificar código'));
    await tester.pumpAndSettle();
    expect(find.text('El código son entre 6 y 10 dígitos.'), findsOneWidget);
    expect(repo.calls.where((c) => c.startsWith('verify')), isEmpty);
  });

  testWidgets('invitación: canjea el código y define la contraseña', (tester) async {
    final repo = await pumpLogin(tester);
    await tester.tap(find.text('Tengo un código de invitación'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'ana@correo.pe');
    await tester.enterText(find.byType(TextField).at(1), '123456');
    await tester.tap(find.text('Verificar código'));
    await tester.pumpAndSettle();

    expect(repo.calls, contains('verify:invite:ana@correo.pe:123456'));
    expect(find.text('Crea tu contraseña'), findsOneWidget);
  });

  testWidgets('reenviar código vuelve a pedirlo al servidor', (tester) async {
    final repo = await pumpLogin(tester);
    await tester.tap(find.text('¿Olvidaste tu contraseña?'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'mateo@correo.pe');
    await tester.tap(find.text('Enviar código'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Reenviar código'));
    await tester.pumpAndSettle();
    expect(repo.calls.where((c) => c == 'reset:mateo@correo.pe').length, 2);
    expect(find.text('Te enviamos un código nuevo.'), findsOneWidget);
  });

  testWidgets('definir contraseña valida longitud y coincidencia', (tester) async {
    final repo = FakeAuthRepository(
      session: true,
      mustSet: true,
      profile: testProfile(),
    );
    await pumpLogin(tester, repo: repo);
    await tester.enterText(find.byType(TextField).at(0), 'corta');
    await tester.tap(find.text('Guardar y entrar'));
    await tester.pumpAndSettle();
    expect(find.text('Usa al menos 8 caracteres.'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(0), 'clave-larga-1');
    await tester.enterText(find.byType(TextField).at(1), 'otra-distinta');
    await tester.tap(find.text('Guardar y entrar'));
    await tester.pumpAndSettle();
    expect(find.text('Las contraseñas no coinciden.'), findsOneWidget);
    expect(repo.calls, isNot(contains('setPassword')));

    await tester.enterText(find.byType(TextField).at(1), 'clave-larga-1');
    await tester.tap(find.text('Guardar y entrar'));
    await tester.pumpAndSettle();
    expect(repo.calls, contains('setPassword'));
    expect(find.text('Crea tu contraseña'), findsNothing);
  });
}
