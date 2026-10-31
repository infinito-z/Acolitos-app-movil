import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_radii.dart';

/// Cabecera navy con borde inferior redondeado, común a todas las pantallas.
class NavyHeader extends StatelessWidget {
  const NavyHeader({
    super.key,
    required this.child,
    this.bottomPadding = 24,
  });

  final Widget child;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(22, top + 16, 22, bottomPadding),
      decoration: const BoxDecoration(
        color: AppColors.navy,
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(AppRadii.header),
        ),
      ),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Colors.white),
        child: child,
      ),
    );
  }
}
