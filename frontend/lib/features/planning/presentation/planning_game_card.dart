import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_status_chip.dart';

/// Card of one match inside a round.
///
/// The widget receives plain values, so it does not depend on the planning model. An action is shown
/// only when its callback is not null; [busy] disables every action while another operation runs.
class PlanningGameCard extends StatelessWidget {
  const PlanningGameCard({
    required this.home,
    required this.away,
    required this.confirmed,
    required this.deferred,
    required this.hasStart,
    required this.hasField,
    required this.busy,
    this.outsidePreferences = false,
    this.when,
    this.where,
    this.notes = const <String>[],
    this.editLabel = 'Editar fecha / elegir campo',
    this.pendingLabel = 'Dejar pendiente y continuar',
    this.onEdit,
    this.onConfirm,
    this.onUnconfirm,
    this.onClear,
    this.onPending,
    super.key,
  });

  final String home;
  final String away;
  final bool confirmed;
  final bool deferred;
  final bool hasStart;
  final bool hasField;
  final bool busy;

  /// The slot is outside the days or hours chosen by at least one team. Shown as data, never as an error.
  final bool outsidePreferences;

  /// Day, date, and hour already formatted for the user, for example "Sábado 12/09 · 18:00".
  final String? when;

  /// Field and venue already formatted for the user.
  final String? where;
  final List<String> notes;
  final String editLabel;
  final String pendingLabel;
  final VoidCallback? onEdit;
  final VoidCallback? onConfirm;
  final VoidCallback? onUnconfirm;
  final VoidCallback? onClear;
  final VoidCallback? onPending;

  ({String label, IconData icon, AppTone tone}) get _status {
    if (confirmed) {
      return (label: 'Confirmado', icon: Icons.check_circle, tone: AppTone.success);
    }
    if (deferred) {
      return (
        label: 'Pendiente por decisión del organizador',
        icon: Icons.pause_circle_outline,
        tone: AppTone.info,
      );
    }
    if (!hasStart) {
      return (label: 'Sin horario', icon: Icons.schedule, tone: AppTone.warning);
    }
    if (!hasField) {
      return (
        label: 'Provisional · campo pendiente',
        icon: Icons.sports_soccer,
        tone: AppTone.warning,
      );
    }
    return (
      label: 'Asignado · pendiente de confirmar',
      icon: Icons.hourglass_top,
      tone: AppTone.info,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final status = _status;
    final pair = AppColors.of(context).accent(AppAccent.blue);
    final hasActions = onEdit != null ||
        onConfirm != null ||
        onUnconfirm != null ||
        onClear != null ||
        onPending != null;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              label: '$home contra $away',
              excludeSemantics: true,
              child: Row(
                children: [
                  ExcludeSemantics(
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: pair.container,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(Icons.sports_soccer, color: pair.onContainer),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '$home — $away',
                      style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                AppStatusChip(label: status.label, icon: status.icon, tone: status.tone),
                if (outsidePreferences)
                  const AppStatusChip(
                    label: 'Fuera de preferencias',
                    icon: Icons.tune,
                    tone: AppTone.warning,
                  ),
              ],
            ),
            if (when != null || where != null) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 16,
                runSpacing: 6,
                children: [
                  if (when != null) _Detail(icon: Icons.event, text: when!),
                  if (where != null) _Detail(icon: Icons.location_on_outlined, text: where!),
                ],
              ),
            ],
            for (final note in notes)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline, size: 18, color: scheme.onSurfaceVariant),
                    const SizedBox(width: 8),
                    Expanded(child: Text(note)),
                  ],
                ),
              ),
            if (hasActions) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (onEdit != null)
                    OutlinedButton.icon(
                      onPressed: busy ? null : onEdit,
                      icon: const Icon(Icons.edit_calendar),
                      label: Text(editLabel),
                    ),
                  if (onConfirm != null)
                    FilledButton.icon(
                      onPressed: busy ? null : onConfirm,
                      icon: const Icon(Icons.check),
                      label: const Text('Confirmar este partido'),
                    ),
                  if (onUnconfirm != null)
                    OutlinedButton(
                      onPressed: busy ? null : onUnconfirm,
                      child: const Text('Retirar confirmación'),
                    ),
                  if (onClear != null)
                    TextButton(
                      onPressed: busy ? null : onClear,
                      child: const Text('Liberar asignación'),
                    ),
                  if (onPending != null)
                    TextButton(
                      onPressed: busy ? null : onPending,
                      child: Text(pendingLabel),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: Theme.of(context).colorScheme.onSurfaceVariant),
        const SizedBox(width: 6),
        Flexible(child: Text(text)),
      ],
    );
  }
}
