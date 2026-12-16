import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Card used by every list of the app: coloured icon, title, details, status chips, and actions.
///
/// The card body is one tappable, merged semantics node; the optional checkbox and the trailing
/// actions stay separate controls so keyboard and screen reader users can reach each one.
class AppListCard extends StatelessWidget {
  const AppListCard({
    required this.accent,
    required this.icon,
    required this.title,
    this.subtitle,
    this.chips = const <Widget>[],
    this.onTap,
    this.trailing,
    this.selected = false,
    this.onSelectionChanged,
    super.key,
  });

  final AppAccent accent;
  final IconData icon;
  final String title;
  final String? subtitle;
  final List<Widget> chips;
  final VoidCallback? onTap;
  final Widget? trailing;

  /// Current selection state; only meaningful when [onSelectionChanged] is set.
  final bool selected;

  /// When set, the card shows a checkbox so several items can be selected.
  final ValueChanged<bool>? onSelectionChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pair = AppColors.of(context).accent(accent);
    final titleColor = selected ? scheme.onSecondaryContainer : scheme.onSurface;
    final detailColor =
        selected ? scheme.onSecondaryContainer : scheme.onSurfaceVariant;

    return Card(
      clipBehavior: Clip.antiAlias,
      color: selected ? scheme.secondaryContainer : null,
      child: Row(
        children: [
          if (onSelectionChanged != null)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Checkbox(
                value: selected,
                semanticLabel: 'Seleccionar $title',
                onChanged: (value) => onSelectionChanged!(value ?? false),
              ),
            ),
          Expanded(
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  onSelectionChanged != null ? 4 : 14,
                  12,
                  8,
                  12,
                ),
                child: MergeSemantics(
                  child: Semantics(
                    selected: selected,
                    child: Row(
                      children: [
                        ExcludeSemantics(
                          child: Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: pair.container,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Icon(icon, color: pair.onContainer),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(
                                      color: titleColor,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                              if (subtitle != null && subtitle!.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    subtitle!,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(color: detailColor),
                                  ),
                                ),
                              if (chips.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    children: chips,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (trailing != null)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: trailing,
            ),
        ],
      ),
    );
  }
}
