import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Tarjeta de estadística pequeña (valor grande + etiqueta).
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.value,
    required this.label,
    this.bg = AppColors.surface,
    this.valueColor = AppColors.navy,
    this.labelColor = AppColors.textMuted,
  });

  final String value;
  final String label;
  final Color bg;
  final Color valueColor;
  final Color labelColor;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: TextStyle(
                color: valueColor,
                fontSize: 26,
                fontWeight: FontWeight.w800,
                height: 1,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                color: labelColor,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                height: 1.25,
              ),
            ),
          ],
        ),
      );
}

/// KPI grande del panel de administración (valor 32 px).
class KpiTile extends StatelessWidget {
  const KpiTile({
    super.key,
    required this.value,
    required this.label,
    this.bg = AppColors.surface,
    this.fg = AppColors.navy,
    this.subColor = AppColors.textMuted,
  });

  final String value;
  final String label;
  final Color bg;
  final Color fg;
  final Color subColor;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: TextStyle(
                color: fg,
                fontSize: 32,
                fontWeight: FontWeight.w800,
                height: 1,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                color: subColor,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
}

class BarDatum {
  const BarDatum(this.label, this.percent, {this.highlight = false});
  final String label;
  final int percent;
  final bool highlight;
}

/// Barras de participación mensual (altura = percent × 0.5, mínimo 8).
class BarChartMini extends StatelessWidget {
  const BarChartMini({super.key, required this.data, this.height = 96});

  final List<BarDatum> data;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < data.length; i++) ...[
              if (i > 0) const SizedBox(width: 12),
              Expanded(child: _Bar(data[i])),
            ],
          ],
        ),
      );
}

class _Bar extends StatelessWidget {
  const _Bar(this.d);

  final BarDatum d;

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(
      color: AppColors.textMuted,
      fontSize: 11,
      fontWeight: FontWeight.w700,
    );
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text('${d.percent}%', style: style),
        const SizedBox(height: 6),
        Container(
          height: math.max(8, d.percent * 0.5),
          decoration: BoxDecoration(
            color: d.highlight ? AppColors.gold : const Color(0xFFD5DBEE),
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        const SizedBox(height: 6),
        Text(d.label, style: style),
      ],
    );
  }
}

/// Anillo de asistencia (equivale al conic-gradient del prototipo).
class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.percent,
    this.size = 104,
    this.thickness = 12,
    this.center = AppColors.navy,
  });

  final int percent;
  final double size;
  final double thickness;
  final Color center;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _RingPainter(percent / 100, thickness),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$percent%',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    height: 1,
                  ),
                ),
                const SizedBox(height: 3),
                const Text(
                  'ASISTENCIA',
                  style: TextStyle(
                    color: AppColors.onNavy,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.fraction, this.thickness);

  final double fraction;
  final double thickness;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final arcRect = rect.deflate(thickness / 2);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = thickness
      ..color = const Color(0x2EFFFFFF);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = thickness
      ..strokeCap = StrokeCap.butt
      ..color = AppColors.gold;
    canvas.drawArc(arcRect, 0, math.pi * 2, false, track);
    canvas.drawArc(
      arcRect,
      -math.pi / 2,
      math.pi * 2 * fraction.clamp(0, 1),
      false,
      arc,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.fraction != fraction || old.thickness != thickness;
}
