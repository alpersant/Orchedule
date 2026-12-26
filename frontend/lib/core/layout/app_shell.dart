import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../features/planning/presentation/generation_notifier.dart';
import 'app_destinations.dart';
import 'season_selector.dart';

/// Window width below which the phone layout (bottom bar) is used.
const double kCompactBreakpoint = 600;

/// Window width from which the side panel shows labels beside the icons.
const double kExpandedBreakpoint = 1000;

/// Adaptive navigation shell.
///
/// - Compact (phones): bottom bar with the main destinations plus a "Más" sheet.
/// - Medium (tablets, small windows): side panel with icons and labels underneath.
/// - Expanded (desktop, large web windows): side panel with the season selector, grouped by workflow stage.
class AppShell extends ConsumerWidget {
  const AppShell({
    required this.child,
    required this.currentPath,
    super.key,
  });

  final Widget child;
  final String currentPath;

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cerrar sesión'),
        content: const Text('¿Quieres salir de Orchedule en este dispositivo?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(authProvider.notifier).logout();
    }
  }

  Future<void> _openMore(BuildContext context, WidgetRef ref, AppDestination? selected) {
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) {
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(4, 0, 4, 12),
                child: SeasonSelector(),
              ),
              for (final destination in AppDestination.overflow)
                ListTile(
                  leading: Icon(destination.icon),
                  title: Text(destination.label),
                  selected: destination == selected,
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    context.go(destination.path);
                  },
                ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.logout),
                title: const Text('Cerrar sesión'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _logout(context, ref);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return GenerationNotifier(child: _shell(context, ref));
  }

  Widget _shell(BuildContext context, WidgetRef ref) {
    final width = MediaQuery.sizeOf(context).width;
    final selected = AppDestination.match(currentPath);

    if (width < kCompactBreakpoint) {
      final bar = AppDestination.compactBar;
      final selectedIndex = selected == null
          ? 0
          : bar.contains(selected)
              ? bar.indexOf(selected)
              : bar.length;

      return Scaffold(
        body: child,
        bottomNavigationBar: NavigationBar(
          selectedIndex: selectedIndex,
          onDestinationSelected: (index) {
            if (index == bar.length) {
              _openMore(context, ref, selected);
            } else {
              context.go(bar[index].path);
            }
          },
          destinations: [
            for (final destination in bar)
              NavigationDestination(
                icon: Icon(destination.icon),
                selectedIcon: Icon(destination.selectedIcon),
                label: destination.label,
              ),
            const NavigationDestination(
              icon: Icon(Icons.more_horiz),
              selectedIcon: Icon(Icons.more_horiz),
              label: 'Más',
              tooltip: 'Más opciones',
            ),
          ],
        ),
      );
    }

    return Scaffold(
      body: Row(
        children: [
          _SideNav(
            extended: width >= kExpandedBreakpoint,
            selected: selected,
            onSelect: (destination) => context.go(destination.path),
            onLogout: () => _logout(context, ref),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _SideNav extends StatelessWidget {
  const _SideNav({
    required this.extended,
    required this.selected,
    required this.onSelect,
    required this.onLogout,
  });

  final bool extended;
  final AppDestination? selected;
  final ValueChanged<AppDestination> onSelect;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final children = <Widget>[];

    for (final section in AppSection.values) {
      final items = AppDestination.all.where((d) => d.section == section);

      if (extended && section.title.isNotEmpty) {
        children.add(
          Semantics(
            header: true,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 20, 12, 6),
              child: Text(
                section.title.toUpperCase(),
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      letterSpacing: 0.8,
                    ),
              ),
            ),
          ),
        );
      }

      for (final destination in items) {
        children.add(
          _NavTile(
            destination: destination,
            selected: destination == selected,
            extended: extended,
            onTap: () => onSelect(destination),
          ),
        );
      }
    }

    return Semantics(
      container: true,
      label: 'Navegación principal',
      child: Container(
        width: extended ? 264 : 96,
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          border: Border(right: BorderSide(color: scheme.outlineVariant)),
        ),
        child: SafeArea(
          right: false,
          child: FocusTraversalGroup(
            child: Column(
              children: [
                _Brand(extended: extended),
                Padding(
                  padding: EdgeInsets.fromLTRB(extended ? 12 : 0, 0, extended ? 12 : 0, 8),
                  child: SeasonSelector(
                    style: extended ? SeasonSelectorStyle.card : SeasonSelectorStyle.icon,
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    children: children,
                  ),
                ),
                const Divider(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
                  child: _LogoutTile(extended: extended, onTap: onLogout),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand({required this.extended});

  final bool extended;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
      child: Row(
        mainAxisAlignment:
            extended ? MainAxisAlignment.start : MainAxisAlignment.center,
        children: [
          ExcludeSemantics(
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: scheme.primary,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.event_available, color: scheme.onPrimary),
            ),
          ),
          if (extended) ...[
            const SizedBox(width: 12),
            Flexible(
              child: Semantics(
                header: true,
                child: Text(
                  'Orchedule',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.destination,
    required this.selected,
    required this.extended,
    required this.onTap,
  });

  final AppDestination destination;
  final bool selected;
  final bool extended;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final iconColor = selected ? scheme.onPrimaryContainer : scheme.onSurfaceVariant;
    final textColor = selected ? scheme.onPrimaryContainer : scheme.onSurface;
    final weight = selected ? FontWeight.w600 : FontWeight.w500;
    final icon = Icon(
      selected ? destination.selectedIcon : destination.icon,
      color: iconColor,
      size: 22,
    );

    final content = extended
        ? Row(
            children: [
              icon,
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  destination.label,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: textColor,
                        fontWeight: weight,
                      ),
                ),
              ),
            ],
          )
        : Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              icon,
              const SizedBox(height: 4),
              Text(
                destination.label,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: textColor,
                      fontWeight: weight,
                    ),
              ),
            ],
          );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Semantics(
        button: true,
        selected: selected,
        label: destination.label,
        excludeSemantics: true,
        onTap: onTap,
        child: Material(
          color: selected ? scheme.primaryContainer : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: extended ? 12 : 4,
                  vertical: extended ? 10 : 8,
                ),
                child: content,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LogoutTile extends StatelessWidget {
  const _LogoutTile({required this.extended, required this.onTap});

  final bool extended;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (!extended) {
      return IconButton(
        tooltip: 'Cerrar sesión',
        onPressed: onTap,
        icon: const Icon(Icons.logout),
      );
    }

    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: onTap,
        icon: const Icon(Icons.logout),
        label: const Text('Cerrar sesión'),
      ),
    );
  }
}
