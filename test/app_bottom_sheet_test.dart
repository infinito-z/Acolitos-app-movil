import 'package:acolitos_app/core/widgets/app_bottom_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Simula el shell: un Navigator anidado en el body y una barra inferior.
Widget _shell(void Function(BuildContext) onOpen) => MaterialApp(
      home: Scaffold(
        bottomNavigationBar: const SizedBox(
          key: Key('nav'),
          height: 70,
          child: Text('Inicio'),
        ),
        body: Navigator(
          onGenerateRoute: (_) => MaterialPageRoute(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () => onOpen(context),
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      ),
    );

void main() {
  setUp(() {
    final view = TestWidgetsFlutterBinding.instance.platformDispatcher.views.first;
    view.physicalSize = const Size(412, 892);
    view.devicePixelRatio = 1;
  });
  tearDown(() {
    final view = TestWidgetsFlutterBinding.instance.platformDispatcher.views.first;
    view.resetPhysicalSize();
    view.resetDevicePixelRatio();
  });

  testWidgets('el botón Cancelar cabe en una línea en un teléfono de 412 px', (t) async {
    await t.pumpWidget(_shell((c) => showAppSheet(
          context: c,
          saveLabel: 'Publicar misa',
          child: const Text('contenido'),
        )));
    await t.tap(find.text('abrir'));
    await t.pumpAndSettle();

    final cancel = t.getSize(find.text('Cancelar'));
    final save = t.getSize(find.text('Publicar misa'));
    // Una sola línea: misma altura que el texto del botón principal.
    expect(cancel.height, save.height);
    expect(cancel.width, greaterThan(50));
  });

  testWidgets('la hoja se abre sobre la barra de pestañas (navigator raíz)', (t) async {
    await t.pumpWidget(_shell((c) => showAppSheet(context: c, child: const Text('contenido'))));
    await t.tap(find.text('abrir'));
    await t.pumpAndSettle();

    // La ruta de la hoja vive en el Navigator raíz (el de MaterialApp), no en el
    // anidado del body: así su barrera también cubre la barra de pestañas.
    final sheetRoute = ModalRoute.of(t.element(find.text('contenido')))!;
    expect(sheetRoute.navigator, t.state<NavigatorState>(find.byType(Navigator).first));
  });
}
