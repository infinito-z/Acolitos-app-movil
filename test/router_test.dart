import 'package:acolitos_app/app.dart';
import 'package:acolitos_app/core/router/app_router.dart';
import 'package:acolitos_app/features/auth/domain/profile.dart';
import 'package:acolitos_app/features/auth/presentation/auth_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'support/fake_auth_repository.dart';
import 'support/fakes.dart';

Future<ProviderContainer> pumpApp(
  WidgetTester tester,
  FakeAuthRepository repo,
) async {
  final container = ProviderContainer(
    overrides: appOverrides(auth: repo),
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const AcolitosApp()),
  );
  await tester.pumpAndSettle();
  return container;
}

void main() {
  setUpAll(() => initializeDateFormatting('es_PE'));

  group('redirectFor', () {
    const loading = AsyncLoading<Profile?>();

    test('sin sesión va a /login salvo rutas públicas', () {
      String? r(String loc) => redirectFor(
            status: AuthStatus.signedOut, location: loc, profile: loading);
      expect(r('/inicio'), '/login');
      expect(r('/admin'), '/login');
      expect(r('/login'), isNull);
      expect(r('/forgot-password'), isNull);
      expect(r('/verify-code'), isNull);
    });

    test('needsPassword fuerza /set-password', () {
      String? r(String loc) => redirectFor(
            status: AuthStatus.needsPassword, location: loc, profile: loading);
      expect(r('/inicio'), '/set-password');
      expect(r('/login'), '/set-password');
      expect(r('/set-password'), isNull);
    });

    test('con sesión no vuelve a pantallas de auth', () {
      String? r(String loc) => redirectFor(
            status: AuthStatus.signedIn, location: loc, profile: loading);
      expect(r('/login'), '/inicio');
      expect(r('/set-password'), '/inicio');
      expect(r('/inicio'), isNull);
    });

    test('/admin: acólito rechazado, admin permitido, cargando permitido', () {
      String? r(AsyncValue<Profile?> p) => redirectFor(
          status: AuthStatus.signedIn, location: '/admin', profile: p);
      expect(r(AsyncData(testProfile())), '/inicio');
      expect(r(AsyncData(testProfile(role: AppRole.admin))), isNull);
      expect(r(loading), isNull);
    });
  });

  group('app', () {
    testWidgets('sin sesión muestra el login', (tester) async {
      await pumpApp(tester, FakeAuthRepository());
      expect(find.text('Bienvenido'), findsOneWidget);
      expect(find.text('Ingresar'), findsOneWidget);
    });

    testWidgets('acólito con sesión ve 4 pestañas sin Admin', (tester) async {
      await pumpApp(
        tester,
        FakeAuthRepository(session: true, profile: testProfile()),
      );
      expect(find.text('Perfil'), findsOneWidget);
      expect(find.text('Admin'), findsNothing);
    });

    testWidgets('admin ve la pestaña Admin', (tester) async {
      await pumpApp(
        tester,
        FakeAuthRepository(
            session: true, profile: testProfile(role: AppRole.admin)),
      );
      expect(find.text('Admin'), findsOneWidget);
    });

    testWidgets('invitado sin contraseña ve "Crea tu contraseña"', (tester) async {
      await pumpApp(
        tester,
        FakeAuthRepository(session: true, mustSet: true, profile: testProfile()),
      );
      expect(find.text('Crea tu contraseña'), findsOneWidget);
    });

    testWidgets('cerrar sesión desde Perfil vuelve al login', (tester) async {
      final repo = FakeAuthRepository(session: true, profile: testProfile());
      await pumpApp(tester, repo);
      await tester.tap(find.text('Perfil'));
      await tester.pumpAndSettle();
      expect(find.text('Mateo Alonso Quispe Vargas'), findsOneWidget);
      await tester.ensureVisible(find.text('Cerrar sesión'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cerrar sesión'));
      await tester.pumpAndSettle();
      expect(repo.calls, contains('signOut'));
      expect(find.text('Bienvenido'), findsOneWidget);
    });

    testWidgets('cuenta desactivada cierra la sesión', (tester) async {
      final repo = FakeAuthRepository(
        session: true,
        profile: testProfile(isActive: false),
      );
      await pumpApp(tester, repo);
      expect(repo.calls, contains('signOut'));
      expect(find.text('Bienvenido'), findsOneWidget);
    });
  });
}
