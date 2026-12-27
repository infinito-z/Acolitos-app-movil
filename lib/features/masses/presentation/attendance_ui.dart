import '../../../core/widgets/status_pill.dart';
import '../domain/mass.dart';

/// Estado visual de asistencia (null = Pendiente).
AttendanceState stateOf(AttendanceStatus? s) => switch (s) {
      AttendanceStatus.asistio => AttendanceState.asistio,
      AttendanceStatus.noAsistio => AttendanceState.noAsistio,
      null => AttendanceState.pendiente,
    };
