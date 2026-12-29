import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/availability_api.dart';
import '../domain/availability_block.dart';
import '../domain/affected_game.dart';
import 'affected_games_dialog.dart';
import 'block_draft.dart';
import 'block_format.dart';
import 'blocks_controller.dart';

/// Creates a block or edits an existing one. Nothing is saved until the user presses the save button.
class BlockFormPage extends ConsumerStatefulWidget {
  const BlockFormPage({this.block, this.scope, this.referenceId, super.key});

  final AvailabilityBlock? block;

  /// Team or venue already chosen when the form is opened from its own list.
  final BlockScope? scope;
  final String? referenceId;

  @override
  ConsumerState<BlockFormPage> createState() => _BlockFormPageState();
}

class _BlockFormPageState extends ConsumerState<BlockFormPage> {
  late final BlockDraft _draft;
  final TextEditingController _reason = TextEditingController();
  String? _error;
  bool _saving = false;

  bool get _editing => widget.block != null;

  bool get _locked => _editing || (widget.scope != null && widget.referenceId != null);

  @override
  void initState() {
    super.initState();
    final block = widget.block;

    _draft = block != null
        ? BlockDraft.fromBlock(block)
        : BlockDraft(scope: widget.scope ?? BlockScope.team, referenceId: widget.referenceId);
    _reason.text = _draft.reason;
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool first}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: first ? _draft.startDate : _draft.endDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: first ? 'Primer día del bloqueo' : 'Último día del bloqueo',
    );

    if (picked == null || !mounted) {
      return;
    }

    setState(() {
      if (first) {
        _draft.startDate = DateTime(picked.year, picked.month, picked.day);
        if (_draft.endDate.isBefore(_draft.startDate)) {
          _draft.endDate = _draft.startDate;
        }
      } else {
        _draft.endDate = DateTime(picked.year, picked.month, picked.day);
      }
      _error = null;
    });
  }

  Future<void> _pickTime({required bool first}) async {
    final minutes = first ? _draft.startMinutes : _draft.endMinutes;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
      helpText: first ? 'Hora de inicio' : 'Hora de fin',
    );

    if (picked == null || !mounted) {
      return;
    }

    setState(() {
      if (first) {
        _draft.startMinutes = picked.hour * 60 + picked.minute;
      } else {
        _draft.endMinutes = picked.hour * 60 + picked.minute;
      }
      _error = null;
    });
  }

  /// Asks the server which games already placed fall inside the block. Returns true to go on saving.
  Future<bool> _confirmImpact() async {
    final List<AffectedGame> games;

    try {
      games = await ref.read(availabilityApiProvider).impact(
            scope: _draft.scope,
            referenceId: _draft.referenceId!,
            startAt: _draft.start,
            endAt: _draft.end,
          );
    } catch (_) {
      return mounted ? confirmImpactCheckFailed(context) : false;
    }

    if (!mounted) {
      return false;
    }

    return games.isEmpty || await confirmAffectedGames(context, games);
  }

  Future<void> _save() async {
    _draft.reason = _reason.text;
    final problem = _draft.validate();

    if (problem != null) {
      setState(() => _error = problem);
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    final active = widget.block?.active ?? true;

    if (active && !await _confirmImpact()) {
      if (mounted) {
        setState(() => _saving = false);
      }
      return;
    }

    if (!mounted) {
      return;
    }

    final error = await ref.read(blocksProvider.notifier).save(
          id: widget.block?.id,
          draft: _draft,
          active: active,
        );

    if (!mounted) {
      return;
    }

    setState(() => _saving = false);

    if (error == null) {
      Navigator.of(context).pop(true);
    } else {
      setState(() => _error = error);
    }
  }

  String _clock(int minutes) =>
      '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(blocksProvider);
    final scheme = Theme.of(context).colorScheme;
    final options = state.optionsFor(_draft.scope);
    final selectedId = options.any((option) => option.id == _draft.referenceId) ? _draft.referenceId : null;
    final team = _draft.scope == BlockScope.team;

    return Scaffold(
      appBar: AppBar(title: Text(_editing ? 'Editar bloqueo' : 'Nuevo bloqueo')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              SegmentedButton<BlockScope>(
                segments: const [
                  ButtonSegment(value: BlockScope.team, label: Text('Equipo'), icon: Icon(Icons.groups_outlined)),
                  ButtonSegment(
                    value: BlockScope.venue,
                    label: Text('Instalación'),
                    icon: Icon(Icons.stadium_outlined),
                  ),
                ],
                selected: {_draft.scope},
                onSelectionChanged: _locked
                    ? null
                    : (selection) => setState(() {
                          _draft.scope = selection.first;
                          _draft.referenceId = null;
                          _error = null;
                        }),
              ),
              const SizedBox(height: 16),
              if (state.loading && options.isEmpty) const LinearProgressIndicator(),
              DropdownButtonFormField<String>(
                key: ValueKey('${_draft.scope.wire}-${selectedId ?? 'none'}'),
                initialValue: selectedId,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: team ? 'Equipo' : 'Instalación',
                  border: const OutlineInputBorder(),
                ),
                items: [
                  for (final option in options)
                    DropdownMenuItem<String>(
                      value: option.id,
                      child: Text(option.name, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: _locked
                    ? null
                    : (value) => setState(() {
                          _draft.referenceId = value;
                          _error = null;
                        }),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  OutlinedButton.icon(
                    onPressed: _saving ? null : () => _pickDate(first: true),
                    icon: const Icon(Icons.calendar_today_outlined),
                    label: Text('Desde: ${blockDate(_draft.startDate)}'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _saving ? null : () => _pickDate(first: false),
                    icon: const Icon(Icons.event_outlined),
                    label: Text('Hasta: ${blockDate(_draft.endDate)}'),
                  ),
                ],
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Todo el día'),
                subtitle: Text(
                  _draft.allDay
                      ? 'Cubre desde el primer día hasta el último, ambos incluidos.'
                      : 'Desde la hora de inicio del primer día hasta la hora de fin del último.',
                ),
                value: _draft.allDay,
                onChanged: _saving
                    ? null
                    : (value) => setState(() {
                          _draft.allDay = value;
                          _error = null;
                        }),
              ),
              if (!_draft.allDay)
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _saving ? null : () => _pickTime(first: true),
                      icon: const Icon(Icons.schedule),
                      label: Text('Inicio: ${_clock(_draft.startMinutes)}'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _saving ? null : () => _pickTime(first: false),
                      icon: const Icon(Icons.schedule),
                      label: Text('Fin: ${_clock(_draft.endMinutes)}'),
                    ),
                  ],
                ),
              const SizedBox(height: 8),
              Text(
                'Las fechas y horas se interpretan en la zona horaria de este dispositivo '
                '(${utcOffsetText(DateTime.now().timeZoneOffset)}).',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _reason,
                maxLength: 255,
                enabled: !_saving,
                decoration: const InputDecoration(
                  labelText: 'Motivo (opcional)',
                  hintText: 'Obras, torneo, vacaciones...',
                  border: OutlineInputBorder(),
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_error!, style: TextStyle(color: scheme.error)),
                ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.save_outlined),
                label: Text(_saving ? 'Guardando...' : 'Guardar bloqueo'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
