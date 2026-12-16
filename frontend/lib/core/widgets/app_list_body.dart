import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'app_empty_state.dart';

/// Body of a list screen with consistent loading, error, empty, and "no results" states.
class AppListBody<T> extends StatelessWidget {
  const AppListBody({
    required this.items,
    required this.loading,
    required this.error,
    required this.search,
    required this.onRetry,
    required this.onClearSearch,
    required this.itemBuilder,
    required this.emptyIcon,
    required this.emptyTitle,
    required this.emptyMessage,
    this.emptyActionLabel,
    this.onEmptyAction,
    this.emptySecondaryLabel,
    this.onEmptySecondary,
    this.accent = AppAccent.violet,
    this.bottomPadding = 96,
    this.onRefresh,
    super.key,
  });

  final List<T> items;
  final bool loading;
  final String? error;

  /// Search currently applied; decides between "nothing created yet" and "no results".
  final String search;
  final VoidCallback onRetry;
  final VoidCallback onClearSearch;
  final Widget Function(BuildContext context, T item) itemBuilder;

  final IconData emptyIcon;
  final String emptyTitle;
  final String emptyMessage;
  final String? emptyActionLabel;
  final VoidCallback? onEmptyAction;
  final String? emptySecondaryLabel;
  final VoidCallback? onEmptySecondary;
  final AppAccent accent;
  final double bottomPadding;

  /// Pull-to-refresh handler for touch devices; the list is not refreshable when null.
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    if (loading && items.isEmpty) {
      return const _SkeletonList();
    }

    if (error != null && items.isEmpty) {
      return AppEmptyState(
        icon: Icons.cloud_off_outlined,
        title: 'No se han podido cargar los datos',
        message: error!,
        actionLabel: 'Reintentar',
        onAction: onRetry,
        accent: AppAccent.orange,
      );
    }

    if (items.isEmpty) {
      if (search.isNotEmpty) {
        return AppEmptyState(
          icon: Icons.search_off,
          title: 'Sin resultados',
          message: 'No hay coincidencias para "$search".',
          actionLabel: 'Quitar búsqueda',
          onAction: onClearSearch,
          accent: AppAccent.blue,
        );
      }

      return AppEmptyState(
        icon: emptyIcon,
        title: emptyTitle,
        message: emptyMessage,
        actionLabel: emptyActionLabel,
        onAction: onEmptyAction,
        secondaryLabel: emptySecondaryLabel,
        onSecondary: onEmptySecondary,
        accent: accent,
      );
    }

    return Column(
      children: [
        if (loading) const LinearProgressIndicator(minHeight: 3),
        Expanded(child: _withRefresh(
          Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(16, 8, 16, bottomPadding),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) => itemBuilder(context, items[index]),
              ),
            ),
          ),
        )),
      ],
    );
  }

  Widget _withRefresh(Widget child) {
    final refresh = onRefresh;

    return refresh == null ? child : RefreshIndicator(onRefresh: refresh, child: child);
  }
}

/// Static placeholders shown while the first page loads (no animation, so reduced motion is respected).
class _SkeletonList extends StatelessWidget {
  const _SkeletonList();

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainerHigh;

    return Semantics(
      liveRegion: true,
      label: 'Cargando',
      child: ExcludeSemantics(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: ListView.separated(
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: 5,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (_, __) => Container(
                height: 84,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
