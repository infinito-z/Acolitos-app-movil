@Tags(['golden'])
library;

import 'dart:io';

import 'package:acolitos_app/core/theme/app_theme.dart';
import 'package:acolitos_app/core/widgets/app_bottom_nav.dart';
import 'package:acolitos_app/core/widgets/widget_gallery.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

Future<void> _loadArchivo() async {
  final bytes = await File('assets/fonts/Archivo.ttf').readAsBytes();
  final loader = FontLoader('Archivo')
    ..addFont(Future.value(ByteData.sublistView(bytes)));
  await loader.load();

  final lucide = FontLoader('packages/lucide_icons_flutter/Lucide')
    ..addFont(rootBundle.load('packages/lucide_icons_flutter/assets/lucide.ttf'));
  await lucide.load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_loadArchivo);

  testWidgets('galería de componentes', (tester) async {
    tester.view.physicalSize = const Size(410 * 2, 2600 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light(), home: const WidgetGallery()),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(WidgetGallery),
      matchesGoldenFile('goldens/widget_gallery.png'),
    );
  });

  testWidgets('barra de navegación', (tester) async {
    tester.view.physicalSize = const Size(410 * 2, 120 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: const SizedBox.shrink(),
          bottomNavigationBar: AppBottomNav(
            currentIndex: 1,
            onTap: (_) {},
            items: const [
              NavItem('Inicio', LucideIcons.house),
              NavItem('Calendario', LucideIcons.calendar),
              NavItem('Asistencias', LucideIcons.squareCheck),
              NavItem('Perfil', LucideIcons.user),
            ],
          ),
        ),
      ),
    );
    await expectLater(
      find.byType(AppBottomNav),
      matchesGoldenFile('goldens/bottom_nav.png'),
    );
  });
}
