import 'package:flutter/material.dart';

/// The three answers a team can give for a time slot.
enum Choice { first, second, blocked }

extension ChoiceInfo on Choice {
  String get label => switch (this) {
        Choice.first => 'Primera',
        Choice.second => 'Segunda',
        Choice.blocked => 'Bloqueada',
      };

  IconData get icon => switch (this) {
        Choice.first => Icons.star_outline,
        Choice.second => Icons.schedule,
        Choice.blocked => Icons.block,
      };
}

/// Pill that shows a [Choice]. The colour reinforces the meaning; the icon and the label carry it.
class ChoiceBadge extends StatelessWidget {
  const ChoiceBadge({
    required this.choice,
    this.compact = false,
    this.selected = true,
    super.key,
  });

  final Choice choice;

  /// Smaller pill for dense tables and heatmaps.
  final bool compact;

  /// Unselected badges are drawn as an outline only, used by the First / Second / Blocked selector.
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final (background, foreground) = switch (choice) {
      Choice.first => (scheme.primaryContainer, scheme.onPrimaryContainer),
      Choice.second => (scheme.tertiaryContainer, scheme.onTertiaryContainer),
      Choice.blocked => (scheme.errorContainer, scheme.onErrorContainer),
    };

    final style = compact
        ? Theme.of(context).textTheme.labelSmall
        : Theme.of(context).textTheme.labelMedium;

    return Semantics(
      label: 'Opción ${choice.label}',
      excludeSemantics: true,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 12, vertical: compact ? 2 : 6),
        decoration: BoxDecoration(
          color: selected ? background : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? foreground.withValues(alpha: 0.45) : scheme.outlineVariant,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              choice.icon,
              size: compact ? 12 : 16,
              color: selected ? foreground : scheme.onSurfaceVariant,
            ),
            SizedBox(width: compact ? 4 : 6),
            Text(
              choice.label,
              style: style?.copyWith(
                color: selected ? foreground : scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
