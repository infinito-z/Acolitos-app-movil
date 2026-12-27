import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../../attendance/domain/attendance_history.dart';
import '../../auth/domain/profile.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/supabase_admin_repository.dart';
import '../domain/admin_models.dart';

final adminRepositoryProvider = Provider<AdminRepository>(
  (ref) => SupabaseAdminRepository(ref.watch(supabaseClientProvider)),
);

bool _isAdmin(Ref ref) =>
    ref.watch(authControllerProvider) == AuthStatus.signedIn &&
    ref.watch(currentRoleProvider) == AppRole.admin;

final adminKpisProvider = FutureProvider<AdminKpis>((ref) async {
  if (!_isAdmin(ref)) return AdminKpis.empty;
  return ref.watch(adminRepositoryProvider).kpis();
});

final groupMonthlyProvider = FutureProvider<List<MonthlyPoint>>((ref) async {
  if (!_isAdmin(ref)) return const [];
  return ref.watch(adminRepositoryProvider).groupMonthly();
});

final adminAcolytesProvider = FutureProvider<List<AcolyteRecord>>((ref) async {
  if (!_isAdmin(ref)) return const [];
  return ref.watch(adminRepositoryProvider).acolytes();
});
