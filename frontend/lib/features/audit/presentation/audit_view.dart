import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'audit_controller.dart';
import 'audit_heat_section.dart';
import 'audit_rules_section.dart';
import 'audit_summary_cards.dart';
import 'audit_teams_section.dart';

/// Pantalla de auditoría y equidad. No conoce el router: recibe la temporada elegida y avisa
/// cuando el usuario cambia de temporada, lo que la hace sencilla de probar.
class AuditView extends ConsumerStatefulWidget {
  const AuditView({required this.seasonId, required this.onSeasonSelected, super.key});

  final String? seasonId;
  final ValueChanged<String> onSeasonSelected;

  @override
  ConsumerState<AuditView> createState() => _AuditViewState();
}

class _AuditViewState extends ConsumerState<AuditView> {
  bool _includeDraft = false;

  AuditQuery? get _query {
    final seasonId = widget.seasonId;
    return seasonId == null ? null : (seasonId: seasonId, includeDraft: _includeDraft);
  }

  void _reload() {
    final query = _query;
    if (query != null) {
      ref.read(auditControllerProvider(query).notifier).load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final query = _query;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Auditoría y equidad', style: textTheme.headlineMedium),
              const SizedBox(height: 8),
              Text(
                'Comprueba que el calendario cumple las reglas de la competición y que el reparto '
                'de días y horas es justo para todos los equipos.',
                style: textTheme.bodyMedium,
              ),
              const SizedBox(height: 24),
              Wrap(
                spacing: 16,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _SeasonSelector(
                    seasonId: widget.seasonId,
                    onSelected: widget.onSeasonSelected,
                  ),
                  FilterChip(
                    label: const Text('Incluir borradores'),
                    selected: _includeDraft,
                    onSelected: (value) => setState(() => _includeDraft = value),
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh),
                    tooltip: 'Actualizar',
                    onPressed: query == null ? null : _reload,
                  ),
                ],
              ),
              const SizedBox(height: 24),
              if (query == null)
                const _EmptyState(
                  icon: Icons.fact_check_outlined,
                  message: 'Elige una temporada para ver su auditoría.',
                )
              else
                _AuditBody(query: query),
            ],
          ),
        ),
      ),
    );
  }
}

class _SeasonSelector extends ConsumerWidget {
  const _SeasonSelector({required this.seasonId, required this.onSelected});

  final String? seasonId;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final options = ref.watch(auditSeasonOptionsProvider);

    return options.when(
      loading: () => const SizedBox(
        width: 360,
        child: LinearProgressIndicator(semanticsLabel: 'Cargando temporadas'),
      ),
      error: (error, stack) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('No se pudieron cargar las temporadas.'),
          TextButton(
            onPressed: () => ref.invalidate(auditSeasonOptionsProvider),
            child: const Text('Reintentar'),
          ),
        ],
      ),
      data: (items) {
        final selected = items.any((option) => option.id == seasonId) ? seasonId : null;
        return DropdownMenu<String>(
          key: ValueKey<String?>(selected),
          width: 360,
          label: const Text('Temporada'),
          initialSelection: selected,
          dropdownMenuEntries: [
            for (final option in items) DropdownMenuEntry<String>(value: option.id, label: option.label),
          ],
          onSelected: (value) {
            if (value != null) onSelected(value);
          },
        );
      },
    );
  }
}

class _AuditBody extends ConsumerWidget {
  const _AuditBody({required this.query});

  final AuditQuery query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(auditControllerProvider(query));
    final report = state.report;

    void retry() => ref.read(auditControllerProvider(query).notifier).load();

    if (report == null) {
      if (state.error != null) {
        return _ErrorCard(message: state.error!, onRetry: retry);
      }
      return const Padding(
        padding: EdgeInsets.all(48),
        child: Center(child: CircularProgressIndicator(semanticsLabel: 'Cargando la auditoría')),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (state.loading) const LinearProgressIndicator(semanticsLabel: 'Actualizando la auditoría'),
        if (state.error != null) ...[
          _ErrorCard(message: state.error!, onRetry: retry),
          const SizedBox(height: 16),
        ],
        AuditSummaryCards(report: report),
        const SizedBox(height: 24),
        AuditRulesSection(rules: report.rules),
        const SizedBox(height: 24),
        AuditHeatSection(report: report),
        const SizedBox(height: 24),
        AuditTeamsSection(report: report),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Card(
      color: scheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(Icons.error_outline, color: scheme.onErrorContainer),
            const SizedBox(width: 12),
            Expanded(
              child: Text(message, style: TextStyle(color: scheme.onErrorContainer)),
            ),
            TextButton(onPressed: onRetry, child: const Text('Reintentar')),
          ],
        ),
      ),
    );
  }
}
