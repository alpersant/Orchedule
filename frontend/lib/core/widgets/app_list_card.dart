import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Card used by every list of the app: coloured icon, title, details, status chips, and actions.
///
/// The card body is one tappable, merged semantics node; the optional checkbox and the trailing
/// actions stay separate controls so keyboard and screen reader users can reach each one.
/// The hover shade covers the whole card, not only the tappable part.
class AppListCard extends StatefulWidget {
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
  State<AppListCard> createState() => _AppListCardState();
}

class _AppListCardState extends State<AppListCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pair = AppColors.of(context).accent(widget.accent);
    final selected = widget.selected;
    final titleColor = selected ? scheme.onSecondaryContainer : scheme.onSurface;
    final detailColor = selected ? scheme.onSecondaryContainer : scheme.onSurfaceVariant;
    final cardColor = selected
        ? scheme.secondaryContainer
        : (_hovered && widget.onTap != null ? scheme.surfaceContainer : null);

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Card(
        clipBehavior: Clip.antiAlias,
        color: cardColor,
        child: Row(
          children: [
            if (widget.onSelectionChanged != null)
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Checkbox(
                  value: selected,
                  semanticLabel: 'Seleccionar ${widget.title}',
                  onChanged: (value) => widget.onSelectionChanged!(value ?? false),
                ),
              ),
            Expanded(
              child: InkWell(
                onTap: widget.onTap,
                hoverColor: Colors.transparent,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    widget.onSelectionChanged != null ? 4 : 14,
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
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Icon(widget.icon, color: pair.onContainer),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.title,
                                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                        color: titleColor,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                                if (widget.subtitle != null && widget.subtitle!.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Text(
                                      widget.subtitle!,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(color: detailColor),
                                    ),
                                  ),
                                if (widget.chips.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: Wrap(
                                      spacing: 8,
                                      runSpacing: 6,
                                      children: widget.chips,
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
            if (widget.trailing != null)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: widget.trailing,
              ),
          ],
        ),
      ),
    );
  }
}
