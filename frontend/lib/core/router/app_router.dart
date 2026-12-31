import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../features/availability/domain/availability_block.dart';
import '../../features/availability/presentation/blocks_page.dart';
import '../../features/audit/presentation/audit_page.dart';
import '../../features/auth/domain/auth_state.dart';
import '../../features/auth/presentation/login_page.dart';
import '../../features/competitions/presentation/pages/competitions_page.dart';
import '../../features/dashboard/presentation/dashboard_page.dart';
import '../../features/data_import/domain/import_kind.dart';
import '../../features/data_import/presentation/import_page.dart';
import '../../features/field_weekly_availability/presentation/pages/field_weekly_availability_page.dart';
import '../../features/schedule_readiness/presentation/pages/round_readiness_page.dart';
import '../../features/schedules/presentation/schedules_page.dart';
import '../../features/season_rules/presentation/season_rules_page.dart';
import '../../features/seasons/presentation/season_detail_page.dart';
import '../../features/standings/presentation/standings_page.dart';
import '../../features/seasons/presentation/seasons_page.dart';
import '../../features/teams/presentation/teams_page.dart';
import '../../features/teams/presentation/team_preferences_page.dart';
import '../../features/venues/presentation/venues_page.dart';
import '../../features/schedule_round/presentation/pages/schedule_round_page.dart';
import '../layout/app_shell.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(authProvider);

  final router = GoRouter(
    initialLocation: '/',
    redirect: (context, state) {
      final isLogin = state.matchedLocation == '/login';

      if (auth.status == AuthStatus.unknown) {
        return null;
      }

      if (auth.status == AuthStatus.unauthenticated) {
        return isLogin ? null : '/login';
      }

      if (isLogin) {
        return '/';
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        name: 'login',
        builder: (context, state) => const LoginPage(),
      ),

      ShellRoute(
        builder: (context, state, child) {
          return AppShell(
            currentPath: state.matchedLocation,
            child: child,
          );
        },
        routes: [
          GoRoute(
            path: '/',
        name: 'dashboard',
            builder: (context, state) => const DashboardPage(),
          ),

          GoRoute(
            path: '/competitions',
        name: 'competitions',
            builder: (context, state) => const CompetitionsPage(),
          ),

          GoRoute(
            path: '/teams',
        name: 'teams',
            builder: (context, state) => const TeamsPage(),
          ),

          GoRoute(
            path: '/teams/:teamId/preferences',
            name: 'team-preferences',
            builder: (context, state) => TeamPreferencesPage(
              teamId: state.pathParameters['teamId']!,
              teamName: state.uri.queryParameters['name'],
            ),
          ),

          GoRoute(
            path: '/venues',
        name: 'venues',
            builder: (context, state) => const VenuesPage(),
          ),

          GoRoute(
            path: '/seasons',
        name: 'seasons',
            builder: (context, state) => SeasonsPage(
              competitionId: state.uri.queryParameters['competitionId'],
              competitionName: state.uri.queryParameters['competitionName'],
              openCreate: state.uri.queryParameters['create'] == '1',
            ),
          ),

          GoRoute(
            path: '/seasons/:seasonId',
            name: 'season-detail',
            builder: (context, state) => SeasonDetailPage(seasonId: state.pathParameters['seasonId']!),
          ),

          GoRoute(
            path: '/seasons/:seasonId/schedule',
            name: 'season-schedule',
            builder: (context, state) => ScheduleRoundPage(seasonId: state.pathParameters['seasonId']!),
          ),

          GoRoute(
            path: '/seasons/:seasonId/availability',
            name: 'season-availability',
            builder: (context, state) => FieldWeeklyAvailabilityPage(seasonId: state.pathParameters['seasonId']!),
          ),

          GoRoute(
            path: '/seasons/:seasonId/readiness',
            name: 'season-readiness',
            builder: (context, state) => RoundReadinessPage(seasonId: state.pathParameters['seasonId']!),
          ),

          GoRoute(
            path: '/seasons/:seasonId/rules',
            name: 'season-rules',
            builder: (context, state) => SeasonRulesPage(seasonId: state.pathParameters['seasonId']!),
          ),

          GoRoute(
            path: '/seasons/:seasonId/standings',
            name: 'season-standings',
            builder: (context, state) => StandingsPage(
              seasonId: state.pathParameters['seasonId']!,
            ),
          ),
          GoRoute(
            path: '/blocks',
            name: 'blocks',
            builder: (context, state) => BlocksPage(
              scope: BlockScope.parse(state.uri.queryParameters['scope']),
              referenceId: state.uri.queryParameters['ref'],
              referenceName: state.uri.queryParameters['name'],
            ),
          ),

          GoRoute(
            path: '/schedules',
        name: 'schedules',
            builder: (context, state) => const SchedulesPage(),
          ),

          GoRoute(
            path: '/audit',
        name: 'audit',
            builder: (context, state) => const AuditPage(),
          ),

          GoRoute(
            path: '/import',
            name: 'data-import',
            builder: (context, state) => ImportPage(
              initialKind: ImportKind.fromSlug(state.uri.queryParameters['kind']),
            ),
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
