import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../../auth/domain/profile.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../masses/domain/mass.dart';
import '../../masses/presentation/mass_providers.dart';
import '../data/supabase_schedule_repository.dart';
import '../domain/schedule.dart';

final scheduleRepositoryProvider = Provider<ScheduleRepository>(
  (ref) => SupabaseScheduleRepository(ref.watch(supabaseClientProvider)),
);

bool _signedIn(Ref ref) => ref.watch(authControllerProvider) == AuthStatus.signedIn;

/// Horario base (lunes a domingo).
final massSlotsProvider = FutureProvider<List<MassSlot>>((ref) async {
  if (!_signedIn(ref)) return const [];
  return ref.watch(scheduleRepositoryProvider).slots();
});

/// Horarios marcados por un acólito.
final availabilityProvider =
    FutureProvider.family<Set<String>, String>((ref, acolyteId) async {
  if (!_signedIn(ref)) return const {};
  return ref.watch(scheduleRepositoryProvider).availabilityOf(acolyteId);
});

/// Semana elegida en el planificador (lunes, fecha de Lima).
class PlannerWeek extends Notifier<DateTime> {
  @override
  DateTime build() => planningMonday();

  void shift(int weeks) =>
      state = DateTime.utc(state.year, state.month, state.day + 7 * weeks);
}

final plannerWeekProvider = NotifierProvider<PlannerWeek, DateTime>(PlannerWeek.new);

/// Misas (borradores y publicadas) de la semana elegida, con sus acólitos.
class WeekMasses {
  const WeekMasses({required this.masses, required this.crews});

  final List<Mass> masses;
  final Map<String, List<AcolyteSummary>> crews;

  List<Mass> get drafts => [for (final m in masses) if (m.isDraft) m];
  List<Mass> get empty => [for (final m in masses) if ((crews[m.id] ?? const []).isEmpty) m];
}

final weekMassesProvider = FutureProvider<WeekMasses>((ref) async {
  final monday = ref.watch(plannerWeekProvider);
  final range = weekRange(monday);
  final all = await ref.watch(massesStreamProvider.future);
  final masses = [
    for (final m in all)
      if (!m.startsAt.isBefore(range.from) && m.startsAt.isBefore(range.to)) m,
  ];
  final isAdmin = ref.watch(currentRoleProvider) == AppRole.admin;
  if (!isAdmin) return WeekMasses(masses: masses, crews: const {});
  final crews =
      await ref.watch(scheduleRepositoryProvider).crews([for (final m in masses) m.id]);
  return WeekMasses(masses: masses, crews: crews);
});
