import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/seasons/domain/season.dart';
import '../../features/seasons/presentation/seasons_controller.dart';

/// Season the user chose in the side panel; null means "use the default".
final selectedSeasonIdProvider = StateProvider<String?>((ref) => null);

/// First page of seasons, offered by the season selector.
final seasonChoicesProvider = FutureProvider.autoDispose<List<Season>>((ref) async {
  final repository = ref.watch(seasonsRepositoryProvider);
  final result = await repository.search(
    page: 0,
    search: '',
    competitionId: null,
    status: null,
  );
  return result.items;
});

/// The chosen season, or the active one, or the first one. Null while there are none.
final currentSeasonProvider = Provider.autoDispose<Season?>((ref) {
  final seasons = ref.watch(seasonChoicesProvider).valueOrNull ?? const <Season>[];
  if (seasons.isEmpty) {
    return null;
  }

  final chosen = ref.watch(selectedSeasonIdProvider);
  for (final season in seasons) {
    if (season.id == chosen) {
      return season;
    }
  }
  for (final season in seasons) {
    if (season.status == SeasonStatus.active) {
      return season;
    }
  }
  return seasons.first;
});
