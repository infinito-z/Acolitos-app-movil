import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Carga Archivo y Lucide en todos los tests para que las métricas de texto
/// y los iconos sean los reales (la fuente por defecto de test es mucho más ancha).
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();

  final archivo = await File('assets/fonts/Archivo.ttf').readAsBytes();
  await (FontLoader('Archivo')..addFont(Future.value(ByteData.sublistView(archivo))))
      .load();

  await (FontLoader('packages/lucide_icons_flutter/Lucide')
        ..addFont(rootBundle.load('packages/lucide_icons_flutter/assets/lucide.ttf')))
      .load();

  await testMain();
}
