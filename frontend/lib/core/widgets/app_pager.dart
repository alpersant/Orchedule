import 'package:flutter/material.dart';

/// Previous / next controls with a live "page x of y" label.
class AppPager extends StatelessWidget {
  const AppPager({
    required this.page,
    required this.totalPages,
    required this.loading,
    required this.onPage,
    this.totalElements,
    super.key,
  });

  /// Zero-based current page.
  final int page;
  final int totalPages;
  final bool loading;
  final ValueChanged<int> onPage;
  final int? totalElements;

  @override
  Widget build(BuildContext context) {
    if (totalPages <= 1 && (totalElements ?? 0) == 0) {
      return const SizedBox.shrink();
    }

    final count = totalElements == null ? '' : ' · $totalElements resultados';
    final label = totalPages <= 1
        ? '${totalElements ?? 0} resultados'
        : 'Página ${page + 1} de $totalPages$count';

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton.filledTonal(
              tooltip: 'Página anterior',
              onPressed: loading || page == 0 ? null : () => onPage(page - 1),
              icon: const Icon(Icons.chevron_left),
            ),
            Flexible(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Semantics(
                  liveRegion: true,
                  child: Text(label, textAlign: TextAlign.center),
                ),
              ),
            ),
            IconButton.filledTonal(
              tooltip: 'Página siguiente',
              onPressed:
                  loading || page + 1 >= totalPages ? null : () => onPage(page + 1),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
      ),
    );
  }
}
