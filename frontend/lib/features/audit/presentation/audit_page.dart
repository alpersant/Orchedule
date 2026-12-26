import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/layout/selected_season.dart';
import 'audit_view.dart';

final RegExp _uuidPattern = RegExp(r'^[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$');

String _auditLocation(String seasonId) =>
    Uri(path: '/audit', queryParameters: {'seasonId': seasonId}).toString();

/// Ruta `/audit`. La temporada viaja en la URL (`/audit?seasonId=…`): el enlace se puede compartir y el
/// botón Atrás del navegador funciona. Sin parámetro (o con uno inválido) se usa la temporada elegida en el
/// menú lateral, y si el usuario la cambia ahí, la auditoría la sigue.
class AuditPage extends ConsumerWidget {
  const AuditPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(currentSeasonProvider, (previous, next) {
      if (next != null && next.id != previous?.id) {
        context.go(_auditLocation(next.id));
      }
    });

    final raw = GoRouterState.of(context).uri.queryParameters['seasonId'];
    final fromUrl = raw != null && _uuidPattern.hasMatch(raw) ? raw.toLowerCase() : null;
    final seasonId = fromUrl ?? ref.watch(currentSeasonProvider)?.id;

    return AuditView(
      seasonId: seasonId,
      onSeasonSelected: (id) => context.go(_auditLocation(id)),
    );
  }
}
