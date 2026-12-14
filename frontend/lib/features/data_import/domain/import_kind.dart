/// Kinds of CSV imports supported by the backend.
enum ImportKind {
  teams(
    slug: 'teams',
    title: 'Equipos',
    description: 'Crea equipos nuevos a partir de una lista de nombres.',
    formatHint: 'Una columna "name" con un equipo por fila. '
        'Máximo 500 equipos y 120 caracteres por nombre. No se modifican equipos existentes.',
    templateCsv: 'name\nEquipo Norte\nEquipo Sur\n',
  ),
  fields(
    slug: 'fields',
    title: 'Campos',
    description: 'Crea campos nuevos dentro de una instalación.',
    formatHint: 'Una columna "name" con un campo por fila. '
        'Máximo 200 campos y 100 caracteres por nombre. Los días y horas de apertura se configuran después.',
    templateCsv: 'name\nCampo 1\nCampo 2\n',
    targetLabel: 'Instalación',
    targetEmpty: 'No hay instalaciones activas. Crea o activa una antes de importar campos.',
  ),
  preferences(
    slug: 'preferences',
    title: 'Preferencias',
    description: 'Carga las preferencias de día y hora de los equipos en una competición.',
    formatHint: 'Una fila por equipo (debe existir y estar activo). Días en inglés (MONDAY...SUNDAY) y horas '
        'como 18:00; las listas se separan con ";". Se exigen al menos 3 días en days_first y, si se excluye '
        'un día, al menos 4 horas en hours_first.',
    templateCsv: 'team,restriction_type,excluded_day,excluded_hour,days_first,days_second,hours_first,hours_second\n'
        'Equipo Norte,EXCLUDED_HOUR,,22:00,MONDAY;TUESDAY;WEDNESDAY,THURSDAY,18:00;19:00,20:00;21:00\n'
        'Equipo Sur,EXCLUDED_DAY,FRIDAY,,MONDAY;TUESDAY;WEDNESDAY,THURSDAY,18:00;19:00;20:00;21:00,22:00\n',
    targetLabel: 'Competición',
    targetEmpty: 'No hay competiciones abiertas (borrador o activas) para importar preferencias.',
    supportsReplace: true,
  );

  const ImportKind({
    required this.slug,
    required this.title,
    required this.description,
    required this.formatHint,
    required this.templateCsv,
    this.targetLabel,
    this.targetEmpty = '',
    this.supportsReplace = false,
  });

  final String slug;
  final String title;
  final String description;
  final String formatHint;
  final String templateCsv;

  /// Label of the selector for the parent resource, or null when the import has no parent.
  final String? targetLabel;
  final String targetEmpty;

  /// True when existing records can be replaced after an explicit confirmation.
  final bool supportsReplace;

  bool get needsTarget => targetLabel != null;

  /// Maximum accepted file size; mirrors the backend limit (128 KiB).
  static const int maxFileBytes = 131072;

  static ImportKind fromSlug(String? slug) {
    for (final kind in ImportKind.values) {
      if (kind.slug == slug) {
        return kind;
      }
    }
    return ImportKind.teams;
  }
}
