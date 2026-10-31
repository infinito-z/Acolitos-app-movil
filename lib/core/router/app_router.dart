import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../widgets/app_bottom_nav.dart';
import '../widgets/navy_header.dart';

/// Rol del usuario actual. Placeholder hasta la Fase 3 (auth + profiles.role).
enum AppRole { acolito, admin }

class CurrentRole extends Notifier<AppRole> {
  @override
  AppRole build() => AppRole.acolito;

  void set(AppRole role) => state = role;
}

final currentRoleProvider =
    NotifierProvider<CurrentRole, AppRole>(CurrentRole.new);

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/inicio',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => _Shell(shell: shell),
        branches: [
          _branch('/inicio', 'Inicio'),
          _branch('/calendario', 'Calendario'),
          _branch('/asistencias', 'Asistencias'),
          _branch('/admin', 'Admin'),
          _branch('/perfil', 'Perfil'),
        ],
      ),
    ],
  );
});

StatefulShellBranch _branch(String path, String title) => StatefulShellBranch(
      routes: [
        GoRoute(
          path: path,
          builder: (context, state) => _Placeholder(title),
        ),
      ],
    );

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
    final current = branchIdx.indexOf(shell.currentIndex).clamp(0, items.length - 1);

    return Scaffold(
      body: shell,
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

class _Placeholder extends StatelessWidget {
  const _Placeholder(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        NavyHeader(
          child: Text(
            title,
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }
}
