import '../../../core/utils/lima_time.dart';
import 'mass.dart';

/// Misas que le corresponden al usuario: el acólito ve las suyas; el
/// administrador ve todas las de la parroquia.
List<MassEntry> visibleMasses(List<MassEntry> all, {required bool isAdmin}) =>
    isAdmin ? all : all.where((e) => e.assigned).toList();

/// Próxima misa: la primera que no sea de hoy con asistencia ya registrada
/// (igual que el prototipo: tras registrar, pasa a la siguiente).
MassEntry? nextMass(List<MassEntry> masses, {DateTime? now}) {
  final n = now ?? DateTime.now();
  for (final e in masses) {
    final isToday = limaDaysBetween(n, e.mass.startsAt) == 0;
    if (isToday && e.status != null) continue;
    return e;
  }
  return null;
}
