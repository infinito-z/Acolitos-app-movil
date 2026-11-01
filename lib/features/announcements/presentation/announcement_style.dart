import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/pills.dart';
import '../domain/announcement.dart';

extension AnnouncementCategoryStyle on AnnouncementCategory {
  Color get bg => switch (this) {
        AnnouncementCategory.urgente => AppColors.navy,
        AnnouncementCategory.aviso => AppColors.cream,
        AnnouncementCategory.noticia => AppColors.okBg,
      };

  Color get fg => switch (this) {
        AnnouncementCategory.urgente => AppColors.goldLight,
        AnnouncementCategory.aviso => const Color(0xFF5A4812),
        AnnouncementCategory.noticia => AppColors.okFg,
      };
}

class AnnouncementPill extends StatelessWidget {
  const AnnouncementPill(this.category, {super.key});

  final AnnouncementCategory category;

  @override
  Widget build(BuildContext context) =>
      CategoryPill(category.label, bg: category.bg, fg: category.fg);
}
