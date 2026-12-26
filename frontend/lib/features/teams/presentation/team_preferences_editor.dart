import 'package:flutter/material.dart';

import '../../planning/presentation/spanish_weekdays.dart';
import '../data/team_preferences_api.dart';
import '../domain/preference_draft.dart';

/// Editor of the day and hour preferences of one team.
///
/// For every day and hour the team says whether it is a first choice, a second choice or the one option it
/// excludes. The checks panel shows the rules the server applies, so saving is only offered when it will work.
class TeamPreferencesEditor extends StatefulWidget {
  const TeamPreferencesEditor({
    required this.teamName,
    required this.competitionName,
    required this.initial,
    required this.onSave,
    super.key,
  });

  final String teamName;
  final String competitionName;
  final PreferenceDraft initial;

  /// Saves the draft. Throw a [PreferenceSaveException] to show a message to the user.
  final Future<void> Function(PreferenceDraft draft) onSave;

  @override
  State<TeamPreferencesEditor> createState() => _TeamPreferencesEditorState();
}

class _TeamPreferencesEditorState extends State<TeamPreferencesEditor> {
  late PreferenceDraft draft = widget.initial;
  late PreferenceDraft saved = widget.initial;
  bool saving = false;
  String? error;
  String? notice;

  bool get dirty => !draft.sameAs(saved);

  void _change(PreferenceDraft next) => setState(() {
        draft = next;
        notice = null;
        error = null;
      });

  Future<void> _save() async {
    if (saving || !draft.valid) {
      return;
    }
    setState(() {
      saving = true;
      error = null;
      notice = null;
    });
    try {
      await widget.onSave(draft);
      if (mounted) {
        setState(() {
          saved = draft;
          notice = 'Preferencias guardadas.';
        });
      }
    } on PreferenceSaveException catch (e) {
      if (mounted) {
        setState(() => error = e.message);
      }
    } catch (_) {
      if (mounted) {
        setState(() => error = 'No se pudo guardar. Inténtalo de nuevo.');
      }
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final options = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Section(
          title: 'Días',
          rows: [
            for (final entry in draft.days.entries)
              _OptionRow(
                label: weekdayEs(entry.key),
                pref: entry.value,
                enabled: !saving,
                onChanged: (pref) => _change(draft.withDay(entry.key, pref)),
              ),
          ],
        ),
        const SizedBox(height: 16),
        _Section(
          title: 'Horas de inicio',
          rows: [
            for (final entry in draft.hours.entries)
              _OptionRow(
                label: matchHourLabel(entry.key),
                pref: entry.value,
                enabled: !saving,
                onChanged: (pref) => _change(draft.withHour(entry.key, pref)),
              ),
          ],
        ),
      ],
    );

    final failing = draft.checks.where((check) => !check.ok).length;

    final panel = Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text('Comprobaciones antes de guardar', style: textTheme.titleLarge),
            ),
            const SizedBox(height: 8),
            for (final check in draft.checks)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: Icon(
                  check.ok ? Icons.check_circle : Icons.error_outline,
                  color: check.ok ? scheme.primary : scheme.error,
                ),
                title: Text(check.title),
                trailing: Text(
                  check.detail,
                  style: textTheme.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: Text(
                draft.valid
                    ? 'Todo en orden. Puedes guardar.'
                    : 'Corrige $failing ${failing == 1 ? 'comprobación' : 'comprobaciones'} para poder guardar.',
                style: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ),
            if (error != null) ...[
              const SizedBox(height: 8),
              Text(error!, style: TextStyle(color: scheme.error)),
            ],
            if (notice != null) ...[
              const SizedBox(height: 8),
              Text(notice!),
            ],
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: saving || !draft.valid || !dirty ? null : _save,
                  icon: saving
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.save_outlined),
                  label: Text(saving ? 'Guardando…' : 'Guardar preferencias'),
                ),
                OutlinedButton(
                  onPressed: saving || !dirty ? null : () => _change(saved),
                  child: const Text('Descartar cambios'),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text(widget.teamName, style: textTheme.headlineSmall),
                  ),
                  if (widget.competitionName.isNotEmpty)
                    Text(
                      widget.competitionName,
                      style: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  const SizedBox(height: 8),
                  const Text(
                    'Marca para cada día y cada hora si es tu primera opción, tu segunda opción o la '
                    'única que excluyes. El calendario intentará respetar las primeras y usará las '
                    'segundas cuando haga falta.',
                  ),
                  const SizedBox(height: 16),
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 3, child: options),
                        const SizedBox(width: 16),
                        Expanded(flex: 2, child: panel),
                      ],
                    )
                  else ...[
                    options,
                    const SizedBox(height: 16),
                    panel,
                  ],
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.rows});

  final String title;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(title, style: Theme.of(context).textTheme.titleLarge),
            ),
            const SizedBox(height: 8),
            if (rows.isEmpty)
              const Text('La competición no ofrece opciones para elegir.')
            else
              ...rows,
          ],
        ),
      ),
    );
  }
}

class _OptionRow extends StatelessWidget {
  const _OptionRow({
    required this.label,
    required this.pref,
    required this.enabled,
    required this.onChanged,
  });

  final String label;
  final Pref pref;
  final bool enabled;
  final ValueChanged<Pref> onChanged;

  @override
  Widget build(BuildContext context) {
    final control = SegmentedButton<Pref>(
      showSelectedIcon: false,
      segments: const [
        ButtonSegment(value: Pref.first, icon: Icon(Icons.star_outline), label: Text('Primera')),
        ButtonSegment(value: Pref.second, icon: Icon(Icons.schedule), label: Text('Segunda')),
        ButtonSegment(value: Pref.excluded, icon: Icon(Icons.block), label: Text('Excluir')),
      ],
      selected: {pref},
      onSelectionChanged: enabled ? (selection) => onChanged(selection.first) : null,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 520) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(label, style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 6),
                control,
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: Text(label, style: Theme.of(context).textTheme.titleSmall)),
              control,
            ],
          );
        },
      ),
    );
  }
}
