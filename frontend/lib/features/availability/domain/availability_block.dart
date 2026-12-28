/// What a block applies to: one team or one venue (all of its fields).
enum BlockScope {
  team('TEAM', 'Equipo'),
  venue('VENUE', 'Instalación');

  const BlockScope(this.wire, this.label);

  /// Value used by the API.
  final String wire;

  /// Name shown to the user.
  final String label;

  static BlockScope? parse(Object? value) {
    for (final scope in values) {
      if (scope.wire == value) {
        return scope;
      }
    }
    return null;
  }
}

/// One availability rule of the API. The planner only reads the rules whose status is BLOCKED and active.
class AvailabilityBlock {
  const AvailabilityBlock({
    required this.id,
    required this.scope,
    required this.referenceId,
    required this.startAt,
    required this.endAt,
    required this.status,
    required this.active,
    this.reason,
  });

  static const String blockedStatus = 'BLOCKED';

  final String id;
  final BlockScope scope;
  final String referenceId;

  /// Instants in UTC; they are shown in the time zone chosen by the screen.
  final DateTime startAt;
  final DateTime endAt;
  final String status;
  final bool active;
  final String? reason;

  /// Only blocked rules change the calendar; the others are kept for compatibility with the API.
  bool get isBlock => status == blockedStatus;

  factory AvailabilityBlock.fromJson(Map<String, dynamic> json) {
    final scope = BlockScope.parse(json['scope']);
    if (scope == null) {
      throw FormatException('Tipo de bloqueo desconocido: ${json['scope']}');
    }

    return AvailabilityBlock(
      id: json['id'].toString(),
      scope: scope,
      referenceId: json['referenceId'].toString(),
      startAt: DateTime.parse(json['startAt'].toString()).toUtc(),
      endAt: DateTime.parse(json['endAt'].toString()).toUtc(),
      status: json['status']?.toString() ?? blockedStatus,
      active: json['active'] as bool? ?? true,
      reason: (json['reason'] as String?)?.trim().isEmpty == true ? null : json['reason'] as String?,
    );
  }

  /// Body of a create or update request: always a block, never an "available" rule.
  static Map<String, dynamic> body({
    required BlockScope scope,
    required String referenceId,
    required DateTime startAt,
    required DateTime endAt,
    String? reason,
    bool? active,
  }) {
    final cleanReason = reason?.trim();

    return {
      'scope': scope.wire,
      'referenceId': referenceId,
      'startAt': startAt.toUtc().toIso8601String(),
      'endAt': endAt.toUtc().toIso8601String(),
      'status': blockedStatus,
      'reason': cleanReason == null || cleanReason.isEmpty ? null : cleanReason,
      if (active != null) 'active': active,
    };
  }
}
