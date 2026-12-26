import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/calendar_generation_api.dart';

/// Tells the user when a background calendar generation ends, wherever they are in the app.
///
/// It reads the user's finished generations every few seconds, shows each one once, and marks it as seen.
/// A failed read is ignored: the next tick tries again.
class GenerationNotifier extends ConsumerStatefulWidget {
  const GenerationNotifier({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<GenerationNotifier> createState() => _GenerationNotifierState();
}

class _GenerationNotifierState extends ConsumerState<GenerationNotifier> {
  static const Duration _interval = Duration(seconds: 10);

  Timer? _timer;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(_interval, (_) => _check());
    Future<void>.microtask(_check);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _check() async {
    if (_checking || !mounted) {
      return;
    }
    _checking = true;
    try {
      final api = ref.read(calendarGenerationApiProvider);
      final jobs = await api.unseen();
      for (final job in jobs) {
        if (!mounted) {
          break;
        }
        _announce(job);
        await api.markSeen(job.id);
      }
    } catch (_) {
      // Silent: the next tick retries.
    } finally {
      _checking = false;
    }
  }

  void _announce(CalendarGenerationJob job) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) {
      return;
    }
    final text = job.succeeded
        ? 'Calendario generado. ${job.message ?? ''}'.trim()
        : 'No se pudo generar el calendario. ${job.message ?? ''}'.trim();
    messenger.showSnackBar(
      SnackBar(
        content: Text(text),
        duration: const Duration(seconds: 12),
        action: job.succeeded
            ? SnackBarAction(
                label: 'Ver calendario',
                onPressed: () => GoRouter.of(context).go('/seasons/${job.seasonId}/schedule'),
              )
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
