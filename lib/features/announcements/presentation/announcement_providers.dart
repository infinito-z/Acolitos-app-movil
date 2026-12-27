import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/supabase_announcement_repository.dart';
import '../domain/announcement.dart';

final announcementRepositoryProvider = Provider<AnnouncementRepository>(
  (ref) => SupabaseAnnouncementRepository(ref.watch(supabaseClientProvider)),
);

/// Avisos en tiempo real. Se reinicia al cambiar la sesión.
final announcementsProvider = StreamProvider<List<Announcement>>((ref) {
  if (ref.watch(authControllerProvider) != AuthStatus.signedIn) {
    return const Stream.empty();
  }
  return ref.watch(announcementRepositoryProvider).watchAll();
});
