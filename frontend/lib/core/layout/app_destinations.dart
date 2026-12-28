import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Groups of the side navigation, ordered as the typical workflow.
enum AppSection {
  start(''),
  configure('Configurar'),
  plan('Planificar'),
  data('Datos');

  const AppSection(this.title);

  final String title;
}

/// A top-level destination of the app.
class AppDestination {
  const AppDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.path,
    required this.section,
    required this.accent,
    this.onCompactBar = false,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final String path;
  final AppSection section;
  final AppAccent accent;

  /// Whether the destination is shown in the bottom bar on phones. Material recommends 3 to 5 items,
  /// so the rest live under "Más".
  final bool onCompactBar;

  static const List<AppDestination> all = [
    AppDestination(
      label: 'Inicio',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home,
      path: '/',
      section: AppSection.start,
      accent: AppAccent.violet,
      onCompactBar: true,
    ),
    AppDestination(
      label: 'Competiciones',
      icon: Icons.emoji_events_outlined,
      selectedIcon: Icons.emoji_events,
      path: '/competitions',
      section: AppSection.configure,
      accent: AppAccent.violet,
    ),
    AppDestination(
      label: 'Temporadas',
      icon: Icons.calendar_month_outlined,
      selectedIcon: Icons.calendar_month,
      path: '/seasons',
      section: AppSection.configure,
      accent: AppAccent.pink,
      onCompactBar: true,
    ),
    AppDestination(
      label: 'Equipos',
      icon: Icons.groups_outlined,
      selectedIcon: Icons.groups,
      path: '/teams',
      section: AppSection.configure,
      accent: AppAccent.teal,
      onCompactBar: true,
    ),
    AppDestination(
      label: 'Instalaciones',
      icon: Icons.stadium_outlined,
      selectedIcon: Icons.stadium,
      path: '/venues',
      section: AppSection.configure,
      accent: AppAccent.orange,
    ),
    AppDestination(
      label: 'Bloqueos',
      icon: Icons.event_busy_outlined,
      selectedIcon: Icons.event_busy,
      path: '/blocks',
      section: AppSection.configure,
      accent: AppAccent.pink,
    ),
    AppDestination(
      label: 'Calendarios',
      icon: Icons.event_note_outlined,
      selectedIcon: Icons.event_note,
      path: '/schedules',
      section: AppSection.plan,
      accent: AppAccent.blue,
      onCompactBar: true,
    ),
    AppDestination(
      label: 'Auditoría',
      icon: Icons.fact_check_outlined,
      selectedIcon: Icons.fact_check,
      path: '/audit',
      section: AppSection.plan,
      accent: AppAccent.green,
    ),
    AppDestination(
      label: 'Importar datos',
      icon: Icons.upload_file_outlined,
      selectedIcon: Icons.upload_file,
      path: '/import',
      section: AppSection.data,
      accent: AppAccent.orange,
    ),
  ];

  static List<AppDestination> get compactBar =>
      all.where((d) => d.onCompactBar).toList(growable: false);

  static List<AppDestination> get overflow =>
      all.where((d) => !d.onCompactBar).toList(growable: false);

  /// Finds the destination that owns a location; nested paths keep their parent selected.
  static AppDestination? match(String location) {
    final path = Uri.parse(location).path;

    if (path == '/') {
      return all.first;
    }

    for (final destination in all.skip(1)) {
      if (path == destination.path || path.startsWith('${destination.path}/')) {
        return destination;
      }
    }

    return null;
  }
}
