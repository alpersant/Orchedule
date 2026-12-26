import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/seasons/domain/season.dart';
import 'selected_season.dart';

enum SeasonSelectorStyle { card, icon }

/// Lets the user pick the season the rest of the app works on.
class SeasonSelector extends ConsumerWidget {
  const SeasonSelector({this.style = SeasonSelectorStyle.card, super.key});

  final SeasonSelectorStyle style;

  static String period(Season season) {
    final days = season.endDate.difference(season.startDate).inDays;
    final weeks = days <= 0 ? 1 : (days / 7).ceil();
    return '${dateOnly(season.startDate)} — ${dateOnly(season.endDate)} · '
        '$weeks ${weeks == 1 ? 'semana' : 'semanas'}';
  }

  static String statusLabel(SeasonStatus status) => switch (status) {
        SeasonStatus.draft => 'Borrador',
        SeasonStatus.active => 'Activa',
        SeasonStatus.closed => 'Cerrada',
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final choices = ref.watch(seasonChoicesProvider);
    final seasons = choices.valueOrNull ?? const <Season>[];
    final current = ref.watch(currentSeasonProvider);

    if (seasons.isEmpty) {
      if (choices.isLoading) {
        return Container(
          height: 64,
          decoration: BoxDecoration(
            color: scheme.surfaceContainer,
            borderRadius: BorderRadius.circular(12),
          ),
        );
      }

      final failed = choices.hasError;
      return style == SeasonSelectorStyle.icon
          ? IconButton(
              tooltip: failed ? 'No se pudo cargar. Reintentar' : 'Crear tu primera temporada',
              onPressed: () => failed
                  ? ref.invalidate(seasonChoicesProvider)
                  : context.go('/seasons?create=1'),
              icon: Icon(failed ? Icons.refresh : Icons.add_circle_outline),
            )
          : OutlinedButton.icon(
              onPressed: () => failed
                  ? ref.invalidate(seasonChoicesProvider)
                  : context.go('/seasons?create=1'),
              icon: Icon(failed ? Icons.refresh : Icons.add_circle_outline),
              label: Text(failed ? 'No se pudo cargar. Reintentar' : 'Crear tu primera temporada'),
            );
    }

    final items = <PopupMenuEntry<String>>[
      for (final season in seasons)
        PopupMenuItem<String>(
          value: season.id,
          child: Row(
            children: [
              SizedBox(
                width: 24,
                child: season.id == current?.id
                    ? Icon(Icons.check, size: 18, color: scheme.primary)
                    : null,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(season.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(
                      '${statusLabel(season.status)} · ${period(season)}',
                      style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
    ];

    void choose(String id) => ref.read(selectedSeasonIdProvider.notifier).state = id;

    if (style == SeasonSelectorStyle.icon) {
      return PopupMenuButton<String>(
        tooltip: current == null ? 'Elegir temporada' : 'Temporada: ${current.name}',
        onSelected: choose,
        itemBuilder: (_) => items,
        icon: const Icon(Icons.calendar_month_outlined),
      );
    }

    return PopupMenuButton<String>(
      tooltip: 'Cambiar de temporada',
      position: PopupMenuPosition.under,
      onSelected: choose,
      itemBuilder: (_) => items,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Row(
          children: [
            ExcludeSemantics(
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.calendar_month, size: 20, color: scheme.onPrimaryContainer),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'TEMPORADA',
                    style: textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      letterSpacing: 0.8,
                    ),
                  ),
                  Text(
                    current?.name ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  if (current != null)
                    Text(
                      period(current),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                ],
              ),
            ),
            Icon(Icons.unfold_more, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}
