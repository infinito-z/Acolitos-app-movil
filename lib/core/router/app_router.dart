import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../features/admin/presentation/admin_panel_screen.dart';
import '../../features/admin/presentation/manage_acolytes_screen.dart';
import '../../features/announcements/presentation/manage_announcements_screen.dart';
import '../../features/attendance/presentation/attendance_screen.dart';
import '../../features/auth/domain/profile.dart';
import '../../features/auth/presentation/auth_providers.dart';
import '../../features/auth/presentation/forgot_password_screen.dart';
import '../../features/auth/domain/auth_repository.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/set_password_screen.dart';
import '../../features/auth/presentation/verify_code_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/masses/presentation/calendar_screen.dart';
import '../../features/masses/presentation/manage_masses_screen.dart';
import '../../features/masses/presentation/mass_detail_screen.dart';
import '../../features/notifications/presentation/notification_bell.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/schedule/presentation/availability_screen.dart';
import '../../features/schedule/presentation/week_planner_screen.dart';
import '../widgets/app_bottom_nav.dart';
import '../widgets/widget_gallery.dart';

const _publicPaths = {'/login', '/forgot-password', '/verify-code'};

/// Reglas de redirección. Es UX: la protección real de los datos está en RLS.
String? redirectFor({
  required AuthStatus status,
  required String location,
  required AsyncValue<Profile?> profile,
}) {
  switch (status) {
    case AuthStatus.signedOut:
      if (_publicPaths.contains(location)) return null;
      if (kDebugMode && location == '/_dev/widgets') return null;
      return '/login';
    case AuthStatus.needsPassword:
      return location == '/set-password' ? null : '/set-password';
    case AuthStatus.signedIn:
      if (_publicPaths.contains(location) || location == '/set-password') {
        return '/inicio';
      }
      if (location.startsWith('/admin')) {
        // Mientras el perfil carga se permite; al resolverse se reevalúa.
        if (profile.hasValue && profile.value?.role != AppRole.admin) {
          return '/inicio';
        }
      }
      return null;
  }
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen(authControllerProvider, (_, _) => refresh.value++);
  ref.listen(currentProfileProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/inicio',
    refreshListenable: refresh,
    redirect: (context, state) => redirectFor(
      status: ref.read(authControllerProvider),
      location: state.matchedLocation,
      profile: ref.read(currentProfileProvider),
    ),
    routes: [
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(
        path: '/forgot-password',
        builder: (_, _) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/verify-code',
        builder: (_, state) => VerifyCodeScreen(
          kind: state.uri.queryParameters['kind'] == 'invite'
              ? CodeKind.invite
              : CodeKind.recovery,
          email: state.uri.queryParameters['email'] ?? '',
        ),
      ),
      GoRoute(path: '/set-password', builder: (_, _) => const SetPasswordScreen()),
      GoRoute(
        path: '/misa/:id',
        builder: (_, state) => MassDetailScreen(massId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/disponibilidad',
        builder: (_, _) => const AvailabilityScreen(),
      ),
      GoRoute(
        path: '/notificaciones',
        builder: (_, _) => const NotificationsScreen(),
      ),
      if (kDebugMode)
        GoRoute(
          path: '/_dev/widgets',
          builder: (_, _) => const WidgetGallery(),
        ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => _Shell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: '/inicio', builder: (_, _) => const HomeScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/calendario', builder: (_, _) => const CalendarScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/asistencias',
              builder: (_, _) => const AttendanceScreen(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/admin',
              builder: (_, _) => const AdminPanelScreen(),
              routes: [
                GoRoute(
                  path: 'misas',
                  builder: (_, _) => const ManageMassesScreen(),
                ),
                GoRoute(
                  path: 'acolitos',
                  builder: (_, _) => const ManageAcolytesScreen(),
                  routes: [
                    GoRoute(
                      path: ':id/disponibilidad',
                      builder: (_, state) => AvailabilityScreen(
                        acolyteId: state.pathParameters['id'],
                        acolyteName: state.extra as String?,
                      ),
                    ),
                  ],
                ),
                GoRoute(
                  path: 'semana',
                  builder: (_, _) => const WeekPlannerScreen(),
                ),
                GoRoute(
                  path: 'avisos',
                  builder: (_, _) => const ManageAnnouncementsScreen(),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/perfil',
                builder: (_, _) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});

class _Shell extends ConsumerWidget {
  const _Shell({required this.shell});

  final StatefulNavigationShell shell;

  // Índices de branch: 0 inicio, 1 calendario, 2 asistencias, 3 admin, 4 perfil.
  static const _all = [
    NavItem('Inicio', LucideIcons.house),
    NavItem('Calendario', LucideIcons.calendar),
    NavItem('Asistencias', LucideIcons.squareCheck),
    NavItem('Admin', LucideIcons.shieldCheck),
    NavItem('Perfil', LucideIcons.user),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.watch(currentRoleProvider) == AppRole.admin;
    // El acólito no ve la pestaña Admin (índice 3).
    final branchIdx = isAdmin ? [0, 1, 2, 3, 4] : [0, 1, 2, 4];
    final items = [for (final i in branchIdx) _all[i]];
    final current =
        branchIdx.indexOf(shell.currentIndex).clamp(0, items.length - 1);

    return Scaffold(
      body: NotificationToastListener(child: shell),
      bottomNavigationBar: AppBottomNav(
        items: items,
        currentIndex: current,
        onTap: (i) => shell.goBranch(
          branchIdx[i],
          initialLocation: branchIdx[i] == shell.currentIndex,
        ),
      ),
    );
  }
}
