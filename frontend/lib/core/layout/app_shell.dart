import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../features/planning/presentation/generation_notifier.dart';
import '../theme/app_colors.dart';
import 'app_destinations.dart';

/// Window width below which the phone layout (bottom bar) is used.
const double kCompactBreakpoint = 600;

/// Window width from which the side panel shows labels beside the icons.
const double kExpandedBreakpoint = 1000;

/// Adaptive navigation shell.
///
/// - Compact (phones): bottom bar with the main destinations plus a "Más" sheet.
/// - Medium (tablets, small windows): side panel with icons and labels underneath.
/// - Expanded (desktop, large web windows): side panel grouped by workflow stage.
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
          const VerticalDivider(width: 1),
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
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text(
                section.title,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: scheme.onSurfaceVariant,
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
      child: SizedBox(
        width: extended ? 272 : 96,
        child: Material(
          color: scheme.surfaceContainerLow,
          child: SafeArea(
            right: false,
            child: FocusTraversalGroup(
              child: Column(
                children: [
                  _Brand(extended: extended),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      children: children,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
                    child: _LogoutTile(extended: extended, onTap: onLogout),
                  ),
                ],
              ),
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
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
      child: Row(
        mainAxisAlignment:
            extended ? MainAxisAlignment.start : MainAxisAlignment.center,
        children: [
          ExcludeSemantics(
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                gradient: LinearGradient(
                  colors: [scheme.primary, scheme.tertiary],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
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
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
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
    final accent = AppColors.of(context).accent(destination.accent);
    final foreground = selected ? scheme.onSecondaryContainer : scheme.onSurface;
    final icon = Icon(
      selected ? destination.selectedIcon : destination.icon,
      color: foreground,
    );

    final content = extended
        ? Row(
            children: [
              ExcludeSemantics(
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: accent.container,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    selected ? destination.selectedIcon : destination.icon,
                    color: accent.onContainer,
                    size: 20,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  destination.label,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: foreground,
                        fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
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
                      color: foreground,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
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
          color: selected ? scheme.secondaryContainer : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: extended ? 12 : 4,
                  vertical: extended ? 8 : 10,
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
