import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'audit_view.dart';

final RegExp _uuidPattern = RegExp(r'^[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$');

/// Ruta `/audit`. La temporada elegida viaja en la URL (`/audit?seasonId=…`): el enlace se puede
/// compartir y el botón Atrás del navegador funciona. Un identificador con formato inválido se ignora.
class AuditPage extends StatelessWidget {
  const AuditPage({super.key});

  @override
  Widget build(BuildContext context) {
    final raw = GoRouterState.of(context).uri.queryParameters['seasonId'];
    final seasonId = raw != null && _uuidPattern.hasMatch(raw) ? raw.toLowerCase() : null;

    return AuditView(
      seasonId: seasonId,
      onSeasonSelected: (id) => context.go(Uri(path: '/audit', queryParameters: {'seasonId': id}).toString()),
    );
  }
}
