// Utilidades del test E2E: esperas con red real, capturas y un registro de pasos.
//
// Con Supabase de verdad no se puede usar pumpAndSettle (Realtime e
// indicadores de progreso nunca "se asientan"), así que se espera por
// condiciones con un tiempo límite.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:acolitos_app/features/personal_events/domain/personal_event.dart';
import 'package:acolitos_app/features/personal_events/domain/reminder_scheduler.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Carpeta para capturas (solo escritorio; en Android se omiten).
final String? shotsDir = Platform.environment['E2E_SHOTS_DIR'];

/// Resultado de cada paso: el test falla al final si alguno falló, pero sigue
/// ejecutando los demás para dar un informe completo.
final stepLog = <String>[];
final failures = <String>[];
int _shot = 0;

void note(String s) {
  stepLog.add(s);
  // ignore: avoid_print
  print('E2E: $s');
}

Future<void> step(WidgetTester t, String name, Future<void> Function() body) async {
  try {
    await body();
    note('OK   $name');
  } catch (e) {
    final msg = '$name -> ${e.toString().split('\n').first}';
    failures.add(msg);
    note('FAIL $msg');
    await shot(t, 'FALLO');
  }
}

void check(bool ok, String what) {
  if (!ok) throw TestFailure(what);
}

Future<void> settle(WidgetTester t, [int ms = 1500]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<bool> waitFor(WidgetTester t, Finder f, {int secs = 15}) async {
  final end = DateTime.now().add(Duration(seconds: secs));
  while (DateTime.now().isBefore(end)) {
    await t.pump(const Duration(milliseconds: 250));
    if (f.evaluate().isNotEmpty) return true;
  }
  return false;
}

Future<void> expectSoon(WidgetTester t, Finder f, String what, {int secs = 15}) async {
  check(await waitFor(t, f, secs: secs), what);
}

Future<void> tap(WidgetTester t, Finder f, {String? why}) async {
  check(await waitFor(t, f), 'No encontrado: ${why ?? f}');
  await t.ensureVisible(f.first);
  await t.pump();
  await t.tap(f.first, warnIfMissed: false);
  await settle(t, 600);
}

/// TextField de un [AppTextField] identificado por su etiqueta.
Finder fieldByLabel(String label) => find.descendant(
      of: find.ancestor(of: find.text(label), matching: find.byType(Column)).first,
      matching: find.byType(TextField),
    );

Future<void> type(WidgetTester t, String label, String text) async {
  await expectSoon(t, find.text(label), 'campo "$label"');
  final f = fieldByLabel(label);
  await t.ensureVisible(f.first);
  await t.enterText(f.first, text);
  await t.pump();
}

/// Botón "atrás" del sistema (Android) / pop de la ruta actual.
Future<void> systemBack(WidgetTester t) async {
  await t.binding.handlePopRoute();
  await settle(t, 800);
}

/// Va a una pestaña de la barra inferior desde donde sea (cierra hojas y
/// pantallas apiladas) y vuelve a su pantalla raíz. Así un paso fallido no
/// arrastra a los siguientes.
Finder navTab(String label) =>
    find.descendant(of: byType('AppBottomNav'), matching: find.text(label));

Future<void> goTab(WidgetTester t, String label) async {
  for (var i = 0;
      i < 4 &&
          (find.byType(BottomSheet).evaluate().isNotEmpty ||
              navTab(label).evaluate().isEmpty);
      i++) {
    await systemBack(t);
  }
  await tap(t, navTab(label), why: 'pestaña $label');
  // Tocar la pestaña activa vuelve a su ruta inicial.
  await tap(t, navTab(label), why: 'pestaña $label');
  await settle(t, 800);
}

Finder byType(String runtimeType) =>
    find.byWidgetPredicate((w) => w.runtimeType.toString() == runtimeType);

Future<void> shot(WidgetTester t, String name) async {
  final dir = shotsDir;
  if (dir == null) return;
  await t.pump(const Duration(milliseconds: 300));
  final view = t.binding.renderViews.first;
  final layer = view.debugLayer! as OffsetLayer;
  await t.runAsync(() async {
    final img = await layer.toImage(Offset.zero & view.size);
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    _shot++;
    Directory(dir).createSync(recursive: true);
    File('$dir/${_shot.toString().padLeft(2, '0')}_$name.png')
        .writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

Future<void> login(WidgetTester t, String email, String password) async {
  await expectSoon(t, find.text('Ingresar'), 'pantalla de login');
  await type(t, 'Correo', email);
  await type(t, 'Contraseña', password);
  await tap(t, find.text('Ingresar'));
  await settle(t, 2500);
}

Future<void> logout(WidgetTester t) async {
  await goTab(t, 'Perfil');
  await tap(t, find.text('Cerrar sesión'));
  await expectSoon(t, find.text('Ingresar'), 'volver al login tras cerrar sesión');
  await settle(t, 800);
}

/// Registra lo que se programaría (en escritorio no hay notificaciones
/// programadas; en Android se prueba la lógica, no el sistema).
class RecordingScheduler implements ReminderScheduler {
  final calls = <String>[];

  @override
  Future<bool> requestPermission() async {
    calls.add('permiso');
    return true;
  }

  @override
  Future<void> schedule(PersonalEvent e) async => calls.add('schedule:${e.title}');

  @override
  Future<void> cancel(String eventId) async => calls.add('cancel');

  @override
  Future<void> replaceAll(List<PersonalEvent> events) async =>
      calls.add('replaceAll:${events.length}');

  @override
  Future<void> cancelAll() async => calls.add('cancelAll');
}
