import 'package:acolitos_app/app.dart';
import 'package:acolitos_app/features/auth/domain/profile.dart';
import 'package:acolitos_app/core/widgets/app_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'support/fake_auth_repository.dart';
import 'support/fakes.dart';

Future<FakeAnnouncementRepository> pumpManage(
  WidgetTester tester, {
  List<dynamic> initial = const [],
  AppRole role = AppRole.admin,
}) async {
  tester.view.physicalSize = const Size(410 * 2, 900 * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  final repo = FakeAnnouncementRepository([
    testAnnouncement('a1', title: 'Retiro de acólitos', pinned: true),
    testAnnouncement('a2', title: 'Turnos de noviembre'),
  ]);
  await tester.pumpWidget(
    ProviderScope(
      overrides: appOverrides(
        auth: FakeAuthRepository(session: true, profile: testProfile(role: role)),
        announcements: repo,
      ),
      child: const AcolitosApp(),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Admin'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Noticias y avisos'));
  await tester.pumpAndSettle();
  return repo;
}

void main() {
  setUpAll(() => initializeDateFormatting('es_PE'));

  testWidgets('lista avisos con etiqueta Fijado', (tester) async {
    await pumpManage(tester);
    expect(find.text('Retiro de acólitos'), findsOneWidget);
    expect(find.text('Turnos de noviembre'), findsOneWidget);
    expect(find.text('Fijado'), findsOneWidget);
    AppToast.dismiss();
  });

  testWidgets('publicar sin título ni mensaje muestra el error y no guarda',
      (tester) async {
    final repo = await pumpManage(tester);
    await tester.tap(find.text('Publicar aviso'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publicar'));
    await tester.pumpAndSettle();
    expect(find.text('Escribe un título y un mensaje.'), findsOneWidget);
    expect(repo.calls, isEmpty);
    AppToast.dismiss();
  });

  testWidgets('publicar un aviso nuevo lo agrega a la lista', (tester) async {
    final repo = await pumpManage(tester);
    await tester.tap(find.text('Publicar aviso'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Misa de acción de gracias');
    await tester.enterText(find.byType(TextField).at(1), 'Domingo 9:00.');
    await tester.tap(find.text('Noticia'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publicar'));
    await tester.pumpAndSettle();

    expect(repo.calls, ['create:Misa de acción de gracias']);
    expect(find.text('Misa de acción de gracias'), findsOneWidget);
    expect(find.text('Aviso publicado para todos los acólitos.'), findsOneWidget);
    AppToast.dismiss();
  });

  testWidgets('fijar uno nuevo desfija el anterior', (tester) async {
    final repo = await pumpManage(tester);
    await tester.tap(find.text('Publicar aviso'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Nuevo fijado');
    await tester.enterText(find.byType(TextField).at(1), 'Texto');
    await tester.tap(find.text('Fijar en Inicio'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publicar'));
    await tester.pumpAndSettle();

    expect(repo.items.where((a) => a.isPinned).map((a) => a.title), ['Nuevo fijado']);
    expect(find.text('Fijado'), findsOneWidget);
    AppToast.dismiss();
  });

  testWidgets('editar conserva los datos y guarda cambios', (tester) async {
    final repo = await pumpManage(tester);
    await tester.tap(find.text('Editar').last);
    await tester.pumpAndSettle();
    expect(find.text('Editar aviso'), findsOneWidget);
    expect(find.text('Turnos de noviembre'), findsWidgets);

    await tester.enterText(find.byType(TextField).at(0), 'Turnos de diciembre');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(repo.calls, ['update:a2']);
    expect(find.text('Turnos de diciembre'), findsOneWidget);
    AppToast.dismiss();
  });

  testWidgets('eliminar pide confirmación y borra', (tester) async {
    final repo = await pumpManage(tester);
    await tester.tap(find.text('Eliminar').last);
    await tester.pumpAndSettle();
    expect(find.text('¿Eliminar este aviso?'), findsOneWidget);

    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(repo.calls, isEmpty);

    await tester.tap(find.text('Eliminar').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Eliminar').last);
    await tester.pumpAndSettle();
    expect(repo.calls, ['delete:a2']);
    expect(find.text('Turnos de noviembre'), findsNothing);
    expect(find.text('Aviso eliminado.'), findsOneWidget);
    AppToast.dismiss();
  });

  testWidgets('error del servidor se muestra dentro de la hoja', (tester) async {
    final repo = await pumpManage(tester);
    repo.failWith = 'No tienes permiso para realizar esta acción.';
    await tester.tap(find.text('Publicar aviso'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'X');
    await tester.enterText(find.byType(TextField).at(1), 'Y');
    await tester.tap(find.text('Publicar'));
    await tester.pumpAndSettle();
    expect(find.text('No tienes permiso para realizar esta acción.'), findsOneWidget);
    expect(find.text('Nuevo aviso'), findsOneWidget); // la hoja sigue abierta
    AppToast.dismiss();
  });
}
