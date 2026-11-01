import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/app_colors.dart';

class _BaseButton extends StatelessWidget {
  const _BaseButton({
    required this.label,
    required this.onPressed,
    required this.bg,
    required this.fg,
    this.icon,
    this.border,
    this.trailing,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color bg;
  final Color fg;
  final IconData? icon;
  final BorderSide? border;
  final IconData? trailing;

  @override
  Widget build(BuildContext context) {
    const radius = 14.0;
    return Opacity(
      opacity: onPressed == null ? 0.5 : 1,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: border ?? BorderSide.none,
        ),
        child: InkWell(
          onTap: onPressed,
          customBorder: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radius),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              mainAxisAlignment: trailing != null
                  ? MainAxisAlignment.spaceBetween
                  : MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (icon != null) ...[
                        Icon(icon, size: 18, color: fg),
                        const SizedBox(width: 8),
                      ],
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: fg,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (trailing != null)
                  Icon(trailing, size: 18, color: AppColors.goldLight),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton(
    this.label, {
    super.key,
    this.onPressed,
    this.icon,
    this.trailing,
    this.danger = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final IconData? trailing;
  final bool danger;

  @override
  Widget build(BuildContext context) => _BaseButton(
        label: label,
        onPressed: onPressed,
        bg: danger ? AppColors.danger : AppColors.navy,
        fg: Colors.white,
        icon: icon,
        trailing: trailing,
      );
}

class GoldButton extends StatelessWidget {
  const GoldButton(this.label, {super.key, this.onPressed, this.icon});

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => _BaseButton(
        label: label,
        onPressed: onPressed,
        bg: AppColors.gold,
        fg: AppColors.navy,
        icon: icon,
      );
}

class OutlineButton extends StatelessWidget {
  const OutlineButton(
    this.label, {
    super.key,
    this.onPressed,
    this.icon,
    this.color = AppColors.navy,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color color;

  @override
  Widget build(BuildContext context) => _BaseButton(
        label: label,
        onPressed: onPressed,
        bg: Colors.transparent,
        fg: color,
        icon: icon,
        border: BorderSide(color: color, width: 2),
      );
}

/// Botón "Programar nueva misa": borde punteado dorado sobre crema.
class DashedAddButton extends StatelessWidget {
  const DashedAddButton(this.label, {super.key, this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => CustomPaint(
        foregroundPainter: const _DashedBorder(AppColors.gold, 18),
        child: Material(
          color: AppColors.cream3,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onPressed,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(LucideIcons.plus, size: 18, color: Color(0xFF5A4812)),
                  const SizedBox(width: 8),
                  Text(
                    label,
                    style: const TextStyle(
                      color: Color(0xFF5A4812),
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

class _DashedBorder extends CustomPainter {
  const _DashedBorder(this.color, this.radius);

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
      );
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + 6), paint);
        d += 10;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) => old.color != color;
}
