import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

enum AttendanceState { asistio, noAsistio, pendiente }

class StatusPill extends StatelessWidget {
  const StatusPill(this.state, {super.key});

  final AttendanceState state;

  @override
  Widget build(BuildContext context) {
    final (label, bg, fg) = switch (state) {
      AttendanceState.asistio => ('Asistió', AppColors.okBg, AppColors.okFg),
      AttendanceState.noAsistio => ('No asistió', AppColors.noBg, AppColors.noFg),
      AttendanceState.pendiente => (
          'Pendiente',
          AppColors.pendingBg,
          AppColors.pendingFg,
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w700),
      ),
    );
  }
}
