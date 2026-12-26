import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/calendar_generation_api.dart';
import '../data/planning_api.dart';

/// Starts the generation of the whole calendar and shows its progress. The work runs on the server, so the
/// user can leave the screen; [onFinished] is called when a generation started here ends successfully.
class GenerateCalendarCard extends ConsumerStatefulWidget {
  const GenerateCalendarCard({
    required this.seasonId,
    required this.canManage,
    required this.onFinished,
    super.key,
  });

  final String seasonId;
  final bool canManage;
  final VoidCallback onFinished;

  @override
  ConsumerState<GenerateCalendarCard> createState() => _GenerateCalendarCardState();
}

class _GenerateCalendarCardState extends ConsumerState<GenerateCalendarCard> {
  CalendarGenerationJob? job;
  bool starting = false;
  String? error;
  Timer? timer;

  @override
  void initState() {
    super.initState();
    _refresh();
    timer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (job?.active == true) {
        _refresh();
      }
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final latest = await ref.read(calendarGenerationApiProvider).latest(widget.seasonId);
      if (!mounted) {
        return;
      }
      final wasActive = job?.active == true;
      setState(() => job = latest);
      if (wasActive && latest != null && latest.succeeded) {
        widget.onFinished();
      }
    } catch (_) {
      // The next tick tries again; a failed read must not break the screen.
    }
  }

  Future<void> _start() async {
    var replaceDrafts = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('Generar el calendario completo'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Se calcularán en segundo plano todas las jornadas que aún no tienen horarios. '
                'Las jornadas ya generadas no se tocan. Puedes seguir usando la aplicación y te avisaremos al terminar.',
              ),
              const SizedBox(height: 12),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: replaceDrafts,
                onChanged: (value) => setLocal(() => replaceDrafts = value ?? false),
                title: const Text('Rehacer también los borradores'),
                subtitle: const Text(
                  'Las jornadas confirmadas y los partidos confirmados o asignados a mano nunca se modifican.',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Generar'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    setState(() {
      starting = true;
      error = null;
    });
    try {
      final started = await ref
          .read(calendarGenerationApiProvider)
          .start(widget.seasonId, replaceDrafts: replaceDrafts);
      if (mounted) {
        setState(() => job = started);
      }
    } on DioException catch (e) {
      if (mounted) {
        setState(() => error = PlanningApi.message(e));
      }
    } catch (_) {
      if (mounted) {
        setState(() => error = 'No se pudo iniciar la generación. Inténtalo de nuevo.');
      }
    } finally {
      if (mounted) {
        setState(() => starting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final current = job;
    final active = current?.active == true;
    final finished = current != null && !current.active && !current.seen;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Generar el calendario completo', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            const Text(
              'Calcula en segundo plano todas las jornadas sin horarios, buscando el reparto más justo '
              'para todos los equipos. Puedes seguir usando la aplicación y te avisaremos al terminar.',
            ),
            if (active) ...[
              const SizedBox(height: 16),
              const LinearProgressIndicator(),
              const SizedBox(height: 8),
              Semantics(
                liveRegion: true,
                child: Text(
                  current?.status == 'QUEUED'
                      ? 'En cola…'
                      : 'Generando el calendario… puede tardar hasta un par de minutos.',
                ),
              ),
            ],
            if (finished) ...[
              const SizedBox(height: 16),
              Semantics(
                liveRegion: true,
                child: Text(
                  current.message ??
                      (current.succeeded ? 'Calendario generado.' : 'No se pudo generar el calendario.'),
                  style: current.failed ? TextStyle(color: scheme.error) : null,
                ),
              ),
              if (current.succeeded)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Chip(label: Text('${current.pending ?? 0} pendientes')),
                      Chip(label: Text('${current.outsidePreferences ?? 0} fuera de preferencias')),
                    ],
                  ),
                ),
            ],
            if (error != null) ...[
              const SizedBox(height: 12),
              Text(error!, style: TextStyle(color: scheme.error)),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: widget.canManage && !active && !starting ? _start : null,
              icon: const Icon(Icons.auto_awesome),
              label: Text(active ? 'Generando…' : 'Generar calendario completo'),
            ),
          ],
        ),
      ),
    );
  }
}
