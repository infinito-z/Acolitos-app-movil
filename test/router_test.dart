import 'package:acolitos_app/app.dart';
import 'package:acolitos_app/core/router/app_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

class _AdminRole extends CurrentRole {
  @override
  AppRole build() => AppRole.admin;
}

void main() {
  setUpAll(() => initializeDateFormatting('es_PE'));

  testWidgets('acólito ve 4 pestañas sin Admin', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: AcolitosApp()));
    await tester.pumpAndSettle();
    expect(find.text('Perfil'), findsOneWidget);
    expect(find.text('Admin'), findsNothing);
  });

  testWidgets('admin ve pestaña Admin', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [currentRoleProvider.overrideWith(_AdminRole.new)],
      child: const AcolitosApp(),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Admin'), findsOneWidget);
  });

  testWidgets('navega a Calendario y muestra su cabecera', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: AcolitosApp()));
    await tester.pumpAndSettle();
    expect(find.text('Calendario'), findsOneWidget); // solo en la nav
    await tester.tap(find.text('Calendario'));
    await tester.pumpAndSettle();
    expect(find.text('Calendario'), findsNWidgets(2)); // nav + cabecera
  });
}
