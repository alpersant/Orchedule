import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orchedule_app/core/theme/app_theme.dart';
import 'package:orchedule_app/features/planning/domain/planning_view.dart';
import 'package:orchedule_app/features/planning/presentation/planning_game_card.dart';

PlanningGame game(Map<String, dynamic> extra) => PlanningGame.fromJson({
      'id': 'g1',
      'home_team_id': 't1',
      'away_team_id': 't2',
      'home_name': 'Norte',
      'away_name': 'Sur',
      'round_number': 1,
      ...extra,
    });

void main() {
  group('preference fit of a game', () {
    test('names the teams placed outside their preferences', () {
      final both = game({'home_fit': 'OUTSIDE', 'away_fit': 'OUTSIDE', 'outside_preferences': true});
      final one = game({'home_fit': 'FIRST', 'away_fit': 'OUTSIDE', 'outside_preferences': true});

      expect(both.preferenceNote, contains('Norte y Sur'));
      expect(one.preferenceNote, contains('Sur'));
      expect(one.preferenceNote, isNot(contains('Norte')));
    });

    test('has no note when the slot is inside the preferences or the game is not scheduled', () {
      expect(game({'home_fit': 'FIRST', 'away_fit': 'SECOND', 'outside_preferences': false}).preferenceNote, isNull);
      expect(game({}).preferenceNote, isNull);
      expect(game({}).outsidePreferences, isFalse);
    });
  });

  testWidgets('the card flags a game outside the preferences without calling it an error', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(
          body: PlanningGameCard(
            home: 'Norte',
            away: 'Sur',
            confirmed: false,
            deferred: false,
            hasStart: true,
            hasField: true,
            busy: false,
            outsidePreferences: true,
            notes: ['Fuera de las preferencias de Sur. Se ha elegido la franja más justa disponible.'],
          ),
        ),
      ),
    );

    expect(find.text('Fuera de preferencias'), findsOneWidget);
    expect(find.textContaining('franja más justa'), findsOneWidget);
  });
}
