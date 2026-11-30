/// GoRouter setup: auth/onboarding gates, tabs shell, exercise and match flows.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../models/user_role.dart';
import '../providers/auth_provider.dart';
import '../providers/role_provider.dart';
import '../screens/auth_screen.dart';
import '../screens/community_group_screen.dart';
import '../screens/doctor_home_screen.dart';
import '../screens/exercise_detail_screen.dart';
import '../screens/exercise_screen.dart';
import '../screens/exercise_summary_screen.dart';
import '../screens/friends_screen.dart';
import '../screens/history_screen.dart';
import '../screens/home_screen.dart';
import '../screens/leaderboard_screen.dart';
import '../screens/match_lobby_screen.dart';
import '../screens/match_results_screen.dart';
import '../screens/multiplayer_exercise_screen.dart';
import '../screens/onboarding_screen.dart';
import '../screens/profile_screen.dart';
import '../screens/public_profile_screen.dart';
import '../widgets/app_scaffold_shell.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _RouterRefresh(ref);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/onboarding',
    refreshListenable: refresh,
    // Onboarding → auth → patient home or doctor console by role.
    redirect: (context, state) {
      final user = ref.read(authProvider);
      final onboardingComplete = ref.read(onboardingCompleteProvider);
      final role = ref.read(effectiveRoleProvider);
      final loc = state.matchedLocation;

      final onOnboarding = loc == '/onboarding';
      final onAuth = loc == '/auth';
      final loggedIn = user != null;
      final isDoctor = role == UserRole.doctor;

      const patientShell = {
        '/home',
        '/history',
        '/friends',
        '/leaderboard',
        '/profile',
      };

      // Doctors never use the patient tab shell or athlete screens as home.
      if (loggedIn && (onOnboarding || onAuth)) {
        return isDoctor ? '/doctor' : '/home';
      }
      if (!loggedIn && !onboardingComplete && !onOnboarding) {
        return '/onboarding';
      }
      if (!loggedIn && onboardingComplete && !onAuth) {
        return '/auth';
      }
      if (loggedIn && isDoctor && patientShell.contains(loc)) {
        return '/doctor';
      }
      if (loggedIn && !isDoctor && (loc == '/doctor' || loc == '/therapist')) {
        return '/home';
      }
      if (loggedIn && loc == '/therapist') {
        return '/doctor';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/auth',
        builder: (context, state) => const AuthScreen(),
      ),
      GoRoute(
        path: '/exercise/:id/detail',
        builder: (context, state) => ExerciseDetailScreen(
          exerciseId: state.pathParameters['id'] ?? 'pushups',
        ),
      ),
      GoRoute(
        path: '/exercise/:id',
        builder: (context, state) => ExerciseScreen(
          exerciseId: state.pathParameters['id'] ?? 'pushups',
        ),
      ),
      GoRoute(
        path: '/summary',
        builder: (context, state) => const ExerciseSummaryScreen(),
      ),
      GoRoute(
        path: '/doctor',
        builder: (context, state) => const DoctorHomeScreen(),
      ),
      GoRoute(
        path: '/therapist',
        redirect: (context, state) => '/doctor',
      ),
      GoRoute(
        path: '/community/:tag',
        builder: (context, state) => CommunityGroupScreen(
          tag: Uri.decodeComponent(state.pathParameters['tag'] ?? ''),
        ),
      ),
      GoRoute(
        path: '/user/:uid',
        builder: (context, state) => PublicProfileScreen(
          uid: state.pathParameters['uid'] ?? '',
        ),
      ),
      GoRoute(
        path: '/match/:id',
        builder: (context, state) => MatchLobbyScreen(
          matchId: state.pathParameters['id'] ?? '',
        ),
      ),
      GoRoute(
        path: '/match/:id/play',
        builder: (context, state) => MultiplayerExerciseScreen(
          matchId: state.pathParameters['id'] ?? '',
        ),
      ),
      GoRoute(
        path: '/match/:id/results',
        builder: (context, state) => MatchResultsScreen(
          matchId: state.pathParameters['id'] ?? '',
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppScaffoldShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                pageBuilder: (context, state) => const NoTransitionPage(
                  child: HomeScreen(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/history',
                pageBuilder: (context, state) => const NoTransitionPage(
                  child: HistoryScreen(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/friends',
                pageBuilder: (context, state) => const NoTransitionPage(
                  child: FriendsScreen(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/leaderboard',
                pageBuilder: (context, state) => const NoTransitionPage(
                  child: LeaderboardScreen(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                pageBuilder: (context, state) => const NoTransitionPage(
                  child: ProfileScreen(),
                ),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});

/// Re-runs redirect when auth, onboarding, or effective role changes.
class _RouterRefresh extends ChangeNotifier {
  _RouterRefresh(Ref ref) {
    ref.listen(authProvider, (previous, next) => notifyListeners());
    ref.listen(onboardingCompleteProvider, (previous, next) => notifyListeners());
    ref.listen(sessionRoleProvider, (previous, next) => notifyListeners());
    ref.listen(effectiveRoleProvider, (previous, next) => notifyListeners());
  }
}
