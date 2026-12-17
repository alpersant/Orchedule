import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Meaning of a status chip. The colour reinforces the meaning; the icon and the label carry it.
enum AppTone { success, warning, info, neutral }

/// Small read-only badge for statuses such as "Activo", "Borrador", or "Cerrada".
class AppStatusChip extends StatelessWidget {
  const AppStatusChip({
    required this.label,
    required this.icon,
    this.tone = AppTone.neutral,
    super.key,
  });

  final String label;
  final IconData icon;
  final AppTone tone;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = AppColors.of(context);

    final (background, foreground) = switch (tone) {
      AppTone.success => (colors.success.container, colors.success.onContainer),
      AppTone.warning => (colors.warning.container, colors.warning.onContainer),
      AppTone.info => (colors.info.container, colors.info.onContainer),
      AppTone.neutral => (scheme.surfaceContainerHighest, scheme.onSurfaceVariant),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: foreground),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
