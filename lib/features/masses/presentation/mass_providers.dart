import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../../../core/utils/lima_time.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/supabase_mass_repository.dart';
import '../domain/mass.dart';

final massRepositoryProvider = Provider<MassRepository>(
  (ref) => SupabaseMassRepository(ref.watch(supabaseClientProvider)),
);

bool _signedIn(Ref ref) =>
    ref.watch(authControllerProvider) == AuthStatus.signedIn;

/// Misas en tiempo real. Se reinicia al cambiar la sesión.
final massesStreamProvider = StreamProvider<List<Mass>>((ref) {
  if (!_signedIn(ref)) return const Stream.empty();
  return ref.watch(massRepositoryProvider).watchMasses();
});

/// Mis asignaciones y asistencia. Se recarga cuando cambian las misas.
final myAssignmentsProvider =
    FutureProvider<Map<String, AttendanceStatus?>>((ref) async {
  if (!_signedIn(ref)) return const {};
  ref.watch(massesStreamProvider); // las ediciones del admin refrescan esto
  return ref.watch(massRepositoryProvider).myAssignments();
});

/// Todas las misas (recientes y futuras) vistas por el usuario actual.
final massEntriesProvider = Provider<AsyncValue<List<MassEntry>>>((ref) {
  final masses = ref.watch(massesStreamProvider);
  final mine = ref.watch(myAssignmentsProvider).value ?? const {};
  return masses.whenData(
    (list) => [
      for (final m in list)
        MassEntry(
          mass: m,
          assigned: mine.containsKey(m.id),
          status: mine[m.id],
        ),
    ],
  );
});

/// Misas publicadas desde el inicio de hoy (Lima).
final upcomingMassesProvider = Provider<AsyncValue<List<MassEntry>>>((ref) {
  final from = startOfTodayLimaUtc();
  return ref.watch(massEntriesProvider).whenData(
        // Los borradores (solo los ve el admin) no son "próximas misas" todavía.
        (all) => all.where((e) => !e.mass.isDraft && !e.mass.startsAt.isBefore(from)).toList(),
      );
});

/// Acólitos activos (selector de asignados).
final activeAcolytesProvider = FutureProvider<List<AcolyteSummary>>((ref) async {
  if (!_signedIn(ref)) return const [];
  return ref.watch(massRepositoryProvider).activeAcolytes();
});

/// Detalle de una misa: la entrada + los acólitos asignados.
class MassDetail {
  const MassDetail({required this.entry, required this.crew});

  final MassEntry entry;
  final List<AcolyteSummary> crew;
}

/// `null` si la misa ya no existe (p. ej. la eliminó el admin).
final massDetailProvider =
    FutureProvider.family<MassDetail?, String>((ref, id) async {
  // Se espera a ambas fuentes; cada cambio en vivo vuelve a evaluar el detalle.
  await ref.watch(massesStreamProvider.future);
  await ref.watch(myAssignmentsProvider.future);
  final entries = ref.watch(massEntriesProvider).requireValue;
  final entry = entries.where((e) => e.mass.id == id).firstOrNull;
  if (entry == null) return null;
  final crew = await ref.watch(massRepositoryProvider).crew(id);
  return MassDetail(entry: entry, crew: crew);
});
