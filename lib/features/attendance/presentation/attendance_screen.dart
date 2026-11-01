import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/domain/profile.dart';
import '../../auth/presentation/auth_providers.dart';
import 'admin_roster_screen.dart';
import 'my_attendance_screen.dart';

/// Pestaña "Asistencias": el acólito ve las suyas; el administrador, el roster.
class AttendanceScreen extends ConsumerWidget {
  const AttendanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(currentRoleProvider) == AppRole.admin
          ? const AdminRosterScreen()
          : const MyAttendanceScreen();
}
