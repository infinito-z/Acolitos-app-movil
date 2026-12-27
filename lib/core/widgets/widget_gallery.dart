import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/app_colors.dart';
import 'app_card.dart';
import 'app_bottom_sheet.dart';
import 'app_toast.dart';
import 'badges.dart';
import 'buttons.dart';
import 'form_widgets.dart';
import 'info_widgets.dart';
import 'navy_header.dart';
import 'pills.dart';
import 'segmented_pill.dart';
import 'stats.dart';
import 'status_pill.dart';

/// Galería de componentes para revisión visual. Solo se enruta en debug
/// (`/_dev/widgets`) y se usa como base de los golden tests.
class WidgetGallery extends StatefulWidget {
  const WidgetGallery({super.key});

  @override
  State<WidgetGallery> createState() => _WidgetGalleryState();
}

class _WidgetGalleryState extends State<WidgetGallery> {
  int _segment = 0;
  bool _pin = true;
  String? _option = 'Aviso';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          NavyHeader(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Calendario',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 16),
                SegmentedPill(
                  labels: const ['Misas oficiales', 'Mi calendario'],
                  selected: _segment,
                  onChanged: (i) => setState(() => _segment = i),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _section('Estados y categorías'),
                const Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    StatusPill(AttendanceState.asistio),
                    StatusPill(AttendanceState.noAsistio),
                    StatusPill(AttendanceState.pendiente),
                    CategoryPill('Urgente',
                        bg: AppColors.navy, fg: AppColors.goldLight),
                    CategoryPill('Aviso',
                        bg: AppColors.cream, fg: Color(0xFF262626)),
                    CategoryPill('Noticia',
                        bg: AppColors.okBg, fg: AppColors.okFg),
                    TagPill('Personal',
                        bg: AppColors.personalBg, fg: AppColors.personalFg),
                  ],
                ),
                _section('Botones'),
                PrimaryButton('Registrar asistencia',
                    trailing: LucideIcons.chevronRight, onPressed: () {}),
                const SizedBox(height: 8),
                GoldButton('Nueva misa', icon: LucideIcons.plus, onPressed: () {}),
                const SizedBox(height: 8),
                OutlineButton('Editar misa',
                    icon: LucideIcons.pencil, onPressed: () {}),
                const SizedBox(height: 8),
                DashedAddButton('Programar nueva misa', onPressed: () {}),
                _section('Insignias'),
                const Row(
                  children: [
                    DateBadge(day: 31, month: 'oct'),
                    SizedBox(width: 10),
                    TimeBadge('19:00'),
                    SizedBox(width: 10),
                    TimeBadge('16:00',
                        bg: AppColors.personal, fg: Colors.white),
                    SizedBox(width: 10),
                    InitialsAvatar('MQ'),
                  ],
                ),
                const SizedBox(height: 10),
                const Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    CrewChip(name: 'Mateo Quispe', initials: 'MQ'),
                    CrewChip(name: 'Valeria Huamán', initials: 'VH'),
                  ],
                ),
                _section('Estadísticas'),
                const Row(
                  children: [
                    Expanded(child: StatTile(value: '5', label: 'Misas servidas')),
                    SizedBox(width: 10),
                    Expanded(child: StatTile(value: '8', label: 'Misas por venir')),
                    SizedBox(width: 10),
                    Expanded(
                      child: StatTile(
                        value: '83%',
                        label: 'Tu asistencia',
                        bg: AppColors.cream,
                        labelColor: Color(0xFF262626),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Row(
                  children: [
                    Expanded(
                      child: KpiTile(
                        value: '24',
                        label: 'Acólitos activos',
                        bg: AppColors.navy,
                        fg: Colors.white,
                        subColor: AppColors.onNavy,
                      ),
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: KpiTile(
                        value: '87%',
                        label: 'Asistencia promedio',
                        bg: AppColors.gold,
                        subColor: Color(0xFF1A1A1A),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.navy,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Center(child: ProgressRing(percent: 83)),
                ),
                const SizedBox(height: 10),
                const AppCard(
                  child: BarChartMini(
                    data: [
                      BarDatum('Jun', 75),
                      BarDatum('Jul', 100),
                      BarDatum('Ago', 75),
                      BarDatum('Sep', 100),
                      BarDatum('Oct', 83, highlight: true),
                    ],
                  ),
                ),
                _section('Listas e info'),
                const AppCard(
                  padding: EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                  child: Column(
                    children: [
                      InfoRow(
                        icon: LucideIcons.clock,
                        label: 'Hora',
                        value: '19:00 h',
                      ),
                      InfoRow(
                        icon: LucideIcons.mapPin,
                        label: 'Lugar',
                        value: 'Templo parroquial',
                        showDivider: false,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                const ActivityTile(
                  leading: DateBadge(day: 1, month: 'nov'),
                  title: 'Solemnidad',
                  subtitle: 'Domingo 1 nov · 09:00 h',
                  trailing: TagPill('Misa',
                      bg: AppColors.navy, fg: AppColors.goldLight),
                ),
                const SizedBox(height: 10),
                const EmptyState(
                  icon: LucideIcons.calendar,
                  title: 'Sin misas este día',
                  message: 'El administrador no ha programado misas en esta fecha.',
                ),
                _section('Formularios'),
                const AppTextField(label: 'Título', hint: 'Ej. Retiro de acólitos'),
                const SizedBox(height: 12),
                OptionChips(
                  options: const ['Urgente', 'Aviso', 'Noticia'],
                  selected: _option,
                  onChanged: (v) => setState(() => _option = v),
                ),
                const SizedBox(height: 12),
                PinSwitch(
                  label: 'Fijar en Inicio',
                  value: _pin,
                  onChanged: (v) => setState(() => _pin = v),
                ),
                _section('Superposiciones'),
                Builder(
                  builder: (ctx) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      OutlineButton(
                        'Abrir hoja',
                        onPressed: () => showAppSheet(
                          context: ctx,
                          saveLabel: 'Publicar',
                          child: const Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'Nuevo aviso',
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              SizedBox(height: 14),
                              AppTextField(label: 'Título'),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      OutlineButton(
                        'Mostrar toast',
                        onPressed: () => AppToast.show(ctx, 'Datos actualizados.'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 10),
        child: Text(
          title,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
      );
}
