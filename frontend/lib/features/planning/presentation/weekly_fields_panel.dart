import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/field_week_cells_api.dart';
import '../data/planning_api.dart';
import '../domain/field_week_cells.dart';
import 'opening_grid.dart';
import 'week_cells_grid.dart';

/// Fields of one week: which fields can be used, and the days and hours each one offers that week.
///
/// The week selection (a field is enabled or not) is saved per week. The hours a field offers can differ
/// from week to week: they are shown read-only and changed only after pressing "Editar horas de esta semana".
/// The general opening applies to every week where the field is used, and is changed from its own dialog.
class WeeklyFieldsPanel extends ConsumerStatefulWidget {
  final String seasonId, range;
  final int week;

  /// Number of weeks of the season. The copy to other weeks is offered only when there is more than one.
  final int weekCount;
  final bool canManage, locked;
  final ValueChanged<bool> onDirty, onBusy;
  final VoidCallback onSaved, onBackToCalendar;

  const WeeklyFieldsPanel({
    super.key,
    required this.seasonId,
    required this.week,
    this.weekCount = 0,
    required this.range,
    required this.canManage,
    required this.locked,
    required this.onDirty,
    required this.onBusy,
    required this.onSaved,
    required this.onBackToCalendar,
  });

  @override
  ConsumerState<WeeklyFieldsPanel> createState() => _WeeklyFieldsPanelState();
}

class _WeeklyFieldsPanelState extends ConsumerState<WeeklyFieldsPanel> {
  bool loading = true, saving = false, loaded = false, cellsUnavailable = false;
  String? error, notice, focusId;
  List<Map<String, dynamic>> fields = [];
  Set<String> selected = {}, original = {};
  Map<String, FieldWeekCells> weekCells = {};
  WeekCellsDraft? draft;

  bool get dirty => selected.length != original.length || !selected.containsAll(original);

  bool get editingCells => draft != null;

  bool get anyDirty => dirty || (draft?.dirty ?? false);

  void notifyDirty() => widget.onDirty(anyDirty);

  @override
  void initState() {
    super.initState();
    Future.microtask(load);
  }

  Future<void> load() async {
    if (!mounted) {
      return;
    }
    setState(() {
      loading = true;
      loaded = false;
      error = null;
      draft = null;
    });
    try {
      final api = ref.read(planningApiProvider);
      final result = await Future.wait([api.fields(), api.availability(widget.seasonId, widget.week)]);
      if (!mounted) {
        return;
      }
      final ids = result[0].map((f) => f['id'] as String).toSet();
      final enabled = result[1]
          .where((a) => a['enabled'] == true)
          .map((a) => a['fieldId'] as String)
          .where(ids.contains)
          .toSet();
      setState(() {
        fields = result[0];
        selected = enabled;
        original = {...enabled};
        focusId = ids.contains(focusId) ? focusId : (fields.isEmpty ? null : fields.first['id'] as String);
        loaded = true;
        loading = false;
      });
      widget.onDirty(false);
      await loadCells();
    } catch (e) {
      if (mounted) {
        setState(() {
          loading = false;
          error = PlanningApi.message(e);
        });
      }
    }
  }

  Future<void> loadCells() async {
    try {
      final rows = await ref.read(fieldWeekCellsApiProvider).week(widget.seasonId, widget.week);
      if (mounted) {
        setState(() {
          weekCells = {for (final row in rows) row.fieldId: row};
          cellsUnavailable = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          weekCells = {};
          cellsUnavailable = true;
        });
      }
    }
  }

  Future<bool> ask(String title, String content) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: Text(content),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Volver')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Continuar')),
          ],
        ),
      ) ==
      true;

  Future<void> reload() async {
    if (anyDirty &&
        !await ask('¿Descartar cambios sin guardar?', 'Se recuperarán los datos guardados en el servidor.')) {
      return;
    }
    if (mounted) {
      await load();
    }
  }

  Future<void> save() async {
    if (saving || loading || !dirty) {
      return;
    }
    if (selected.isEmpty &&
        !await ask('¿Guardar esta semana sin campos?',
            'No se podrán asignar horarios hasta habilitar al menos un campo.')) {
      return;
    }
    if (!mounted) {
      return;
    }
    setState(() {
      saving = true;
      error = null;
      notice = null;
    });
    widget.onBusy(true);
    try {
      await ref.read(planningApiProvider).saveAvailability(widget.seasonId, widget.week, selected);
      if (mounted) {
        setState(() {
          original = {...selected};
          notice = 'Campos de esta semana guardados.';
        });
        notifyDirty();
        widget.onSaved();
        await loadCells();
      }
    } catch (e) {
      if (mounted) {
        setState(() => error = PlanningApi.message(e));
      }
    } finally {
      if (mounted) {
        setState(() => saving = false);
        widget.onBusy(false);
      }
    }
  }

  /// Runs one write while the panel is busy and reports any failure in the panel.
  Future<void> runBusy(Future<void> Function() action) async {
    if (saving || loading) {
      return;
    }
    setState(() {
      saving = true;
      error = null;
      notice = null;
    });
    widget.onBusy(true);
    try {
      await action();
    } catch (e) {
      if (mounted) {
        setState(() => error = PlanningApi.message(e));
      }
    } finally {
      if (mounted) {
        setState(() => saving = false);
        widget.onBusy(false);
      }
    }
  }

  String day(String value) =>
      const {
        'MONDAY': 'Lun',
        'TUESDAY': 'Mar',
        'WEDNESDAY': 'Mié',
        'THURSDAY': 'Jue',
        'FRIDAY': 'Vie',
        'SATURDAY': 'Sáb',
        'SUNDAY': 'Dom',
      }[value] ??
      value;

  String weeksText(int count) => count == 1 ? '1 semana' : '$count semanas';

  Set<String> daysOf(Map<String, dynamic> field) =>
      (field['days'] as List).map((e) => e as String).toSet();

  Set<String> hoursOf(Map<String, dynamic> field) =>
      (field['hours'] as List).map((e) => (e as String).substring(0, 5)).toSet();

  Future<void> edit(Map<String, dynamic> field) async {
    final days = daysOf(field);
    final hours = hoursOf(field);
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, change) => AlertDialog(
          title: Text('Apertura de ${field['name']}'),
          scrollable: true,
          content: SizedBox(
            width: 560,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Esta apertura es general para todas las semanas donde se utilice este campo, no solo la semana seleccionada.',
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final d in kWeekDays)
                      FilterChip(
                        label: Text(day(d)),
                        selected: days.contains(d),
                        onSelected: (v) => change(() {
                          if (v) {
                            days.add(d);
                          } else {
                            days.remove(d);
                          }
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text('Horas de inicio disponibles'),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final h in ({
                      ...List.generate(14, (i) => '${(i + 9).toString().padLeft(2, '0')}:00'),
                      ...hours,
                    }.toList()
                      ..sort()))
                      FilterChip(
                        label: Text(h),
                        selected: hours.contains(h),
                        onSelected: (v) => change(() {
                          if (v) {
                            hours.add(h);
                          } else {
                            hours.remove(h);
                          }
                        }),
                      ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(
              onPressed: days.isEmpty || hours.isEmpty ? null : () => Navigator.pop(ctx, true),
              child: const Text('Guardar apertura general'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) {
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    widget.onBusy(true);
    try {
      await ref.read(planningApiProvider).saveOpening(field['id'] as String, days, hours);
      final updated = await ref.read(planningApiProvider).fields();
      if (mounted) {
        setState(() => fields = updated);
        await loadCells();
      }
    } catch (e) {
      if (mounted) {
        setState(() => error = PlanningApi.message(e));
      }
    } finally {
      if (mounted) {
        setState(() => saving = false);
        widget.onBusy(false);
      }
    }
  }

  void startEditing(FieldWeekCells cells) {
    setState(() {
      draft = WeekCellsDraft(cells);
      error = null;
      notice = null;
    });
  }

  Future<void> cancelEditing() async {
    final current = draft;
    if (current == null) {
      return;
    }
    if (current.dirty &&
        !await ask('¿Descartar los cambios de horas?', 'Se mantendrán las horas guardadas de esta semana.')) {
      return;
    }
    if (!mounted) {
      return;
    }
    setState(() => draft = null);
    notifyDirty();
  }

  Future<void> saveCells() async {
    final current = draft;
    if (current == null || saving || !current.dirty) {
      return;
    }
    if (current.open.isEmpty &&
        !await ask('¿Cerrar este campo toda la semana?',
            'No se podrán asignar partidos en este campo durante esta semana.')) {
      return;
    }
    if (!mounted) {
      return;
    }
    await runBusy(() async {
      final saved = await ref
          .read(fieldWeekCellsApiProvider)
          .save(widget.seasonId, widget.week, current.cells.fieldId, current.open);
      if (mounted) {
        setState(() {
          weekCells = {...weekCells, saved.fieldId: saved};
          draft = null;
          notice = 'Horas de ${saved.fieldName} guardadas para esta semana.';
        });
        notifyDirty();
        widget.onSaved();
      }
    });
  }

  Future<void> applyToOthers(FieldWeekCells from) async {
    final targets = [
      for (final f in fields)
        if (f['id'] != from.fieldId && weekCells.containsKey(f['id'])) f['id'] as String,
    ];
    if (targets.isEmpty) {
      setState(() => notice = 'No hay otros campos habilitados y guardados esta semana.');
      return;
    }
    final count = targets.length == 1 ? '1 campo' : '${targets.length} campos';
    if (!await ask('Aplicar a $count',
        'Los demás campos de esta semana tendrán las mismas horas que ${from.fieldName}.')) {
      return;
    }
    if (!mounted) {
      return;
    }
    await runBusy(() async {
      await ref.read(fieldWeekCellsApiProvider).applyField(widget.seasonId, widget.week, from.fieldId, targets);
      await loadCells();
      if (mounted) {
        setState(() => notice = 'Horas aplicadas a $count.');
        widget.onSaved();
      }
    });
  }

  Future<void> resetWeek() async {
    if (!await ask('Restablecer la semana',
        'Todos los campos de esta semana volverán a su apertura general.')) {
      return;
    }
    if (!mounted) {
      return;
    }
    await runBusy(() async {
      await ref.read(fieldWeekCellsApiProvider).reset(widget.seasonId, widget.week);
      await loadCells();
      if (mounted) {
        setState(() => notice = 'La semana vuelve a la apertura general.');
        widget.onSaved();
      }
    });
  }

  Future<void> copyToWeeks() async {
    final others = [
      for (var week = 1; week <= widget.weekCount; week++)
        if (week != widget.week) week,
    ];
    final chosen = <int>{};
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, change) => AlertDialog(
          title: Text('Copiar las horas de la semana ${widget.week}'),
          scrollable: true,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Las semanas elegidas tendrán las mismas horas que esta, campo por campo, y se sustituirán las que tuvieran. '
                'Si alguna ya tiene jornada generada, no se cambia ninguna.',
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final week in others)
                    FilterChip(
                      label: Text('Semana $week'),
                      selected: chosen.contains(week),
                      onSelected: (v) => change(() {
                        if (v) {
                          chosen.add(week);
                        } else {
                          chosen.remove(week);
                        }
                      }),
                    ),
                ],
              ),
              TextButton(
                onPressed: () => change(() {
                  chosen
                    ..clear()
                    ..addAll(others);
                }),
                child: const Text('Todas las semanas'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(
              onPressed: chosen.isEmpty ? null : () => Navigator.pop(ctx, true),
              child: Text('Copiar a ${weeksText(chosen.length)}'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) {
      return;
    }
    final targets = chosen.toList()..sort();
    await runBusy(() async {
      await ref.read(fieldWeekCellsApiProvider).copyWeek(widget.seasonId, widget.week, targets);
      if (mounted) {
        setState(() => notice = 'Horas copiadas a ${weeksText(targets.length)}.');
      }
    });
  }

  void toggle(String id, bool value) {
    setState(() {
      if (value) {
        selected.add(id);
      } else {
        selected.remove(id);
      }
    });
    notifyDirty();
  }

  int get openSlots {
    var total = 0;
    for (final field in fields) {
      if (selected.contains(field['id'])) {
        total += weekCells[field['id']]?.openCells.length ?? daysOf(field).length * hoursOf(field).length;
      }
    }
    return total;
  }

  List<Widget> cellsSection(
    Map<String, dynamic> field,
    ColorScheme scheme,
    TextTheme textTheme,
    bool disabled,
  ) {
    final id = field['id'] as String;
    final cells = weekCells[id];
    final isEnabled = selected.contains(id);
    final current = draft;
    final editingDraft = current != null && current.cells.fieldId == id ? current : null;

    if (cells == null) {
      return [
        OpeningGrid(days: daysOf(field), hours: hoursOf(field), enabled: isEnabled),
        const SizedBox(height: 12),
        Text(
          cellsUnavailable
              ? 'No se han podido cargar las horas de esta semana. Se muestra la apertura general.'
              : isEnabled
                  ? 'Guarda los campos de esta semana para poder cambiar sus horas.'
                  : 'Habilita este campo para ver y cambiar sus horas esta semana.',
          style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
      ];
    }

    return [
      WeekCellsGrid(
        cells: cells,
        open: editingDraft?.open ?? cells.openCells,
        fieldEnabled: isEnabled,
        editing: editingDraft != null,
        onToggleCell: editingDraft == null
            ? null
            : (key) {
                setState(() => editingDraft.toggle(key));
                notifyDirty();
              },
        onToggleDay: editingDraft == null
            ? null
            : (dayName, hours) {
                setState(() => editingDraft.toggleDay(dayName, hours));
                notifyDirty();
              },
        onToggleHour: editingDraft == null
            ? null
            : (hour, days) {
                setState(() => editingDraft.toggleHour(hour, days));
                notifyDirty();
              },
      ),
      const SizedBox(height: 12),
      const WeekCellsLegend(),
      const SizedBox(height: 8),
      Text(
        editingDraft != null
            ? 'Toca una celda para abrirla o cerrarla. También puedes tocar un día o una hora para cambiarlos enteros. '
                'Nada se guarda hasta que pulses "Guardar horas de esta semana".'
            : cells.hasChanges
                ? 'Esta semana difiere de la apertura general del campo.'
                : 'Esta semana sigue la apertura general del campo.',
        style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: editingDraft != null
            ? [
                FilledButton.icon(
                  onPressed: saving || !editingDraft.dirty ? null : saveCells,
                  icon: const Icon(Icons.save_outlined),
                  label: const Text('Guardar horas de esta semana'),
                ),
                OutlinedButton(
                  onPressed: saving ? null : cancelEditing,
                  child: const Text('Cancelar edición'),
                ),
                TextButton(
                  onPressed: saving
                      ? null
                      : () {
                          setState(() => editingDraft.useGeneralOpening());
                          notifyDirty();
                        },
                  child: const Text('Volver a la apertura general'),
                ),
              ]
            : [
                OutlinedButton.icon(
                  onPressed: disabled || editingCells || dirty ? null : () => startEditing(cells),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Editar horas de esta semana'),
                ),
                PopupMenuButton<String>(
                  enabled: !disabled && !editingCells && !dirty,
                  tooltip: 'Más acciones de la semana',
                  onSelected: (value) {
                    switch (value) {
                      case 'apply':
                        applyToOthers(cells);
                      case 'copy':
                        copyToWeeks();
                      case 'reset':
                        resetWeek();
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: 'apply', child: Text('Aplicar a todos los campos')),
                    if (widget.weekCount > 1)
                      const PopupMenuItem(value: 'copy', child: Text('Copiar a otras semanas')),
                    const PopupMenuItem(value: 'reset', child: Text('Restablecer la semana')),
                  ],
                ),
              ],
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final disabled = loading || saving || !loaded || !widget.canManage || widget.locked;
    final focused = fields.where((f) => f['id'] == focusId).toList();
    final field = focused.isEmpty ? null : focused.first;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Campos de la semana ${widget.week}', style: textTheme.headlineSmall),
        Text(widget.range, style: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
        const SizedBox(height: 12),
        const Text(
          'Marca los campos disponibles para esta semana. Elige un campo para ver los días y las horas en que abre.',
        ),
        if (widget.locked) const Text('Jornada confirmada: cancélala antes de cambiar sus campos.'),
        if (loading || saving) const Padding(padding: EdgeInsets.all(12), child: LinearProgressIndicator()),
        if (error != null)
          Card(
            color: scheme.errorContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(error!, style: TextStyle(color: scheme.onErrorContainer)),
                  TextButton(onPressed: saving ? null : reload, child: const Text('Volver a cargar')),
                ],
              ),
            ),
          ),
        if (notice != null) Padding(padding: const EdgeInsets.all(12), child: Text(notice!)),
        if (!loading && fields.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text('No hay campos activos. Crea o activa uno desde Instalaciones y campos.'),
          ),
        if (fields.isNotEmpty) ...[
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _Stat(
                icon: Icons.stadium_outlined,
                value: '${selected.length} de ${fields.length}',
                label: 'campos habilitados esta semana',
              ),
              _Stat(
                icon: Icons.schedule,
                value: '$openSlots',
                label: 'horas de inicio abiertas en esos campos',
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final f in fields)
                ChoiceChip(
                  avatar: Icon(
                    selected.contains(f['id']) ? Icons.check_circle : Icons.block,
                    size: 18,
                  ),
                  label: Text('${f['name']}'),
                  selected: f['id'] == focusId,
                  onSelected: editingCells ? null : (_) => setState(() => focusId = f['id'] as String),
                ),
            ],
          ),
          if (editingCells)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Guarda o cancela la edición de horas antes de cambiar de campo.',
                style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ),
        ],
        if (field != null) ...[
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${field['name']} · ${field['venueName']}'),
                    subtitle: Text(
                      selected.contains(field['id'])
                          ? 'Disponible esta semana'
                          : 'No disponible esta semana',
                    ),
                    value: selected.contains(field['id']),
                    onChanged: disabled || editingCells ? null : (v) => toggle(field['id'] as String, v),
                  ),
                  const Divider(),
                  const SizedBox(height: 8),
                  ...cellsSection(field, scheme, textTheme, disabled),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: disabled || editingCells ? null : () => edit(field),
                      child: const Text('Ver o cambiar apertura general'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: disabled || !dirty || editingCells ? null : save,
              icon: const Icon(Icons.save_outlined),
              label: const Text('Guardar campos de esta semana'),
            ),
            OutlinedButton(
              onPressed: saving ? null : widget.onBackToCalendar,
              child: const Text('Volver a la jornada'),
            ),
          ],
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.value, required this.label});

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 220, maxWidth: 320),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              ExcludeSemantics(
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: scheme.onPrimaryContainer),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(value, style: textTheme.titleLarge),
                    Text(
                      label,
                      style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
