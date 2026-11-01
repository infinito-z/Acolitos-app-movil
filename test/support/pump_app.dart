import 'package:acolitos_app/app.dart';
import 'package:acolitos_app/core/router/app_router.dart';
import 'package:acolitos_app/core/widgets/app_toast.dart';
import 'package:acolitos_app/features/auth/domain/profile.dart';
import 'package:acolitos_app/features/profile/presentation/profile_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_auth_repository.dart';
import 'fakes.dart';

class TestApp {
  TestApp(this.container, this.tester);

  final ProviderContainer container;
  final WidgetTester tester;

  /// Navega con el router real y espera a que termine.
  Future<void> go(String location) async {
    container.read(appRouterProvider).go(location);
    await tester.pumpAndSettle();
  }
}

/// Monta la app completa con repositorios falsos, sesión iniciada y pantalla alta.
Future<TestApp> pumpApp(
  WidgetTester tester, {
  AppRole role = AppRole.acolito,
  FakeMassRepository? masses,
  FakeAttendanceRepository? attendance,
  FakeAnnouncementRepository? announcements,
  FakePersonalEventRepository? events,
  FakeReminderScheduler? reminders,
  FakeProfileRepository? profileRepo,
  FakeAdminRepository? admin,
  FakeNotificationRepository? notifications,
  Future<PickedImage?> Function()? picker,
  Profile? profile,
}) async {
  tester.view.physicalSize = const Size(410 * 2, 1000 * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  final container = ProviderContainer(
    overrides: appOverrides(
      auth: FakeAuthRepository(
        session: true,
        profile: profile ?? testProfile(role: role),
      ),
      masses: masses,
      attendance: attendance,
      announcements: announcements,
      events: events,
      reminders: reminders,
      profileRepo: profileRepo,
      admin: admin,
      notifications: notifications,
      picker: picker,
    ),
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const AcolitosApp()),
  );
  await tester.pumpAndSettle();
  return TestApp(container, tester);
}

/// Los toasts programan un temporizador; hay que cerrarlos antes de terminar el test.
void endTest() => AppToast.dismiss();
