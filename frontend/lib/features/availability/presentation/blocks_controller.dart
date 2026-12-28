import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../teams/data/teams_api.dart';
import '../../venues/data/venues_api.dart';
import '../data/availability_api.dart';
import '../domain/availability_block.dart';
import 'block_draft.dart';

/// A block with the name of the team or venue it applies to.
class BlockRow {
  const BlockRow(this.block, this.name);

  final AvailabilityBlock block;
  final String name;
}

/// A team or venue that can be chosen in the form.
class BlockOption {
  const BlockOption(this.id, this.name);

  final String id;
  final String name;
}

String blockNameKey(BlockScope scope, String id) => '${scope.wire}:${id.toLowerCase()}';

class BlocksState {
  const BlocksState({
    this.rows = const [],
    this.names = const {},
    this.loading = false,
    this.error,
    this.scope,
    this.showRemoved = false,
  });

  /// Every rule that blocks, active or removed, in the order shown.
  final List<BlockRow> rows;

  /// Names by [blockNameKey].
  final Map<String, String> names;
  final bool loading;
  final String? error;

  /// Filter chosen by the user; null shows teams and venues.
  final BlockScope? scope;
  final bool showRemoved;

  BlocksState copyWith({
    List<BlockRow>? rows,
    Map<String, String>? names,
    bool? loading,
    String? error,
    bool clearError = false,
    BlockScope? scope,
    bool clearScope = false,
    bool? showRemoved,
  }) {
    return BlocksState(
      rows: rows ?? this.rows,
      names: names ?? this.names,
      loading: loading ?? this.loading,
      error: clearError ? null : (error ?? this.error),
      scope: clearScope ? null : (scope ?? this.scope),
      showRemoved: showRemoved ?? this.showRemoved,
    );
  }

  /// The rows to show for the chosen filters. A [focusScope] and [focusReference] show a single team or venue.
  List<BlockRow> visible({BlockScope? focusScope, String? focusReference}) {
    return rows.where((row) {
      final block = row.block;
      if (!showRemoved && !block.active) {
        return false;
      }
      if (focusScope != null && focusReference != null) {
        return block.scope == focusScope && block.referenceId.toLowerCase() == focusReference.toLowerCase();
      }
      return scope == null || block.scope == scope;
    }).toList();
  }

  List<BlockOption> optionsFor(BlockScope scope) {
    final prefix = '${scope.wire}:';
    final options = [
      for (final entry in names.entries)
        if (entry.key.startsWith(prefix)) BlockOption(entry.key.substring(prefix.length), entry.value),
    ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    return options;
  }
}

final blocksProvider = StateNotifierProvider.autoDispose<BlocksController, BlocksState>((ref) {
  final dio = ref.watch(dioProvider);
  final teams = TeamsApi(dio);
  final venues = VenuesApi(dio);

  return BlocksController(
    api: ref.watch(availabilityApiProvider),
    teamNames: () => allNames((page) => teams.search(page: page)),
    venueNames: () => allNames((page) => venues.search(page: page, search: '')),
  )..load();
});

/// Reads every page of a paged list of `{id, name}` and returns the names by id.
Future<Map<String, String>> allNames(Future<dynamic> Function(int page) fetch) async {
  final names = <String, String>{};

  for (var page = 0; page < 50; page++) {
    final json = Map<String, dynamic>.from(await fetch(page) as Map);

    for (final item in json['content'] as List) {
      final row = Map<String, dynamic>.from(item as Map);
      names[row['id'].toString()] = row['name'] as String? ?? '';
    }

    if (page + 1 >= (json['totalPages'] as int)) {
      break;
    }
  }

  return names;
}

class BlocksController extends StateNotifier<BlocksState> {
  BlocksController({
    required AvailabilityApi api,
    required Future<Map<String, String>> Function() teamNames,
    required Future<Map<String, String>> Function() venueNames,
  })  : _api = api,
        _teamNames = teamNames,
        _venueNames = venueNames,
        super(const BlocksState());

  final AvailabilityApi _api;
  final Future<Map<String, String>> Function() _teamNames;
  final Future<Map<String, String>> Function() _venueNames;
  bool _alive = true;

  Future<void> load() async {
    if (!_alive || state.loading) {
      return;
    }
    state = state.copyWith(loading: true, clearError: true);

    try {
      final results = await Future.wait<Object>([_api.list(), _teamNames(), _venueNames()]);
      if (!_alive) {
        return;
      }

      final blocks = (results[0] as List<AvailabilityBlock>).where((block) => block.isBlock).toList();
      final names = <String, String>{
        for (final entry in (results[1] as Map<String, String>).entries)
          blockNameKey(BlockScope.team, entry.key): entry.value,
        for (final entry in (results[2] as Map<String, String>).entries)
          blockNameKey(BlockScope.venue, entry.key): entry.value,
      };

      blocks.sort((a, b) {
        if (a.active != b.active) {
          return a.active ? -1 : 1;
        }
        return a.startAt.compareTo(b.startAt);
      });

      state = state.copyWith(
        loading: false,
        names: names,
        rows: [
          for (final block in blocks)
            BlockRow(block, names[blockNameKey(block.scope, block.referenceId)] ?? '${block.scope.label} no disponible'),
        ],
      );
    } catch (error) {
      if (_alive) {
        state = state.copyWith(loading: false, error: AvailabilityApi.message(error));
      }
    }
  }

  void setScope(BlockScope? scope) {
    state = scope == null ? state.copyWith(clearScope: true) : state.copyWith(scope: scope);
  }

  void setShowRemoved(bool value) {
    state = state.copyWith(showRemoved: value);
  }

  /// Creates a block, or changes the one with [id]. Returns the message of the problem, or null when it was saved.
  Future<String?> save({String? id, required BlockDraft draft, bool active = true}) {
    final problem = draft.validate();
    if (problem != null) {
      return Future.value(problem);
    }

    final reference = draft.referenceId!;

    return _write(() => id == null
        ? _api.create(
            scope: draft.scope,
            referenceId: reference,
            startAt: draft.start,
            endAt: draft.end,
            reason: draft.reason,
          )
        : _api.update(
            id: id,
            scope: draft.scope,
            referenceId: reference,
            startAt: draft.start,
            endAt: draft.end,
            active: active,
            reason: draft.reason,
          ));
  }

  /// Removes a block (it stays in the history) or puts it back.
  Future<String?> setActive(AvailabilityBlock block, bool active) =>
      _write(() => active ? _api.activate(block.id) : _api.deactivate(block.id));

  Future<String?> _write(Future<Object?> Function() action) async {
    try {
      await action();
    } catch (error) {
      return AvailabilityApi.message(error);
    }

    await load();

    return null;
  }

  @override
  void dispose() {
    _alive = false;
    super.dispose();
  }
}
