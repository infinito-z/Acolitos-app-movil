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

  testWidgets('recuperar contraseña envía el correo y confirma', (tester) async {
    final repo = await pumpLogin(tester);
    await tester.tap(find.text('¿Olvidaste tu contraseña?'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'mateo@correo.pe');
    await tester.tap(find.text('Enviar enlace'));
    await tester.pumpAndSettle();
    expect(repo.calls, contains('reset:mateo@correo.pe'));
    expect(find.textContaining('recibirás un enlace'), findsOneWidget);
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
