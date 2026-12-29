import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/auth_controller.dart';
import '../../features/auth/screens/forgot_password_screen.dart';
import '../../features/auth/screens/login_screen.dart';
import '../../features/auth/screens/reset_password_screen.dart';
import '../../features/auth/screens/signup_screen.dart';
import '../../features/assessments/screens/interests_screen.dart';
import '../../features/assessments/screens/personality_screen.dart';
import '../../features/assessments/screens/skills_screen.dart';
import '../../features/common/coming_soon_screen.dart';
import '../../features/achievements/screens/achievements_screen.dart';
import '../../features/achievements/screens/verify_certificate_screen.dart';
import '../../features/analytics/screens/analytics_screen.dart';
import '../../features/certifications/screens/certifications_screen.dart';
import '../../features/coach/screens/coach_screen.dart';
import '../../features/compare/screens/compare_screen.dart';
import '../../features/dashboard/dashboard_screen.dart';
import '../../features/digest/screens/digest_screen.dart';
import '../../features/events/screens/events_screen.dart';
import '../../features/insights/screens/market_insights_screen.dart';
import '../../features/internships/screens/internships_screen.dart';
import '../../features/landing/landing_screen.dart';
import '../../features/mentors/screens/mentors_screen.dart';
import '../../features/resume/screens/resume_builder_screen.dart';
import '../../features/scholarships/screens/scholarships_screen.dart';
import '../../features/study/screens/study_screen.dart';
import '../../features/universities/screens/universities_screen.dart';
import '../../features/profile/screens/profile_screen.dart';
import '../../features/profile/screens/settings_screen.dart';
import '../../features/recommendations/screens/career_detail_screen.dart';
import '../../features/recommendations/screens/recommendations_screen.dart';
import '../../features/admin/screens/admin_career_form_screen.dart';
import '../../features/admin/screens/admin_careers_screen.dart';
import '../../features/admin/screens/admin_dashboard_screen.dart';
import '../../features/admin/screens/admin_user_detail_screen.dart';
import '../../features/admin/screens/admin_users_screen.dart';
import '../../features/numerology/screens/career_insights_screen.dart';
import '../../features/numerology/screens/name_details_screen.dart';
import '../../features/numerology/screens/number_detail_screen.dart';
import '../../features/numerology/screens/numerology_home_screen.dart';
import '../../features/interviews/screens/interview_intro_screen.dart';
import '../../features/interviews/screens/interview_session_screen.dart';
import '../../features/reports/screens/reports_screen.dart';
import '../../features/roadmaps/screens/gap_detail_screen.dart';
import '../../features/roadmaps/screens/gaps_screen.dart';
import '../../features/roadmaps/screens/roadmap_detail_screen.dart';
import '../../features/roadmaps/screens/roadmaps_list_screen.dart';
import '../layout/app_shell.dart';
import '../layout/nav_items.dart';

/// Public (unauthenticated) paths. Anything else requires a signed-in user.
const _publicPaths = <String>{
  '/landing',
  '/login',
  '/signup',
  '/forgot-password',
  '/reset-password',
};

final routerProvider = Provider<GoRouter>((ref) {
  // The router rebuilds whenever auth state flips signed-in/out.
  final authNotifier = ValueNotifier<bool>(false);
  ref.listen<bool>(
    authControllerProvider.select((s) => s.isAuthenticated),
    (prev, next) => authNotifier.value = next,
    fireImmediately: true,
  );

  return GoRouter(
    initialLocation: '/',
    refreshListenable: authNotifier,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      // While bootstrapping (reading stored tokens) show nothing, not login.
      if (auth.loading) return null;

      final path = state.uri.path;
      // Checking a certificate works for everybody, signed in or not.
      if (path == '/verify' || path.startsWith('/verify/')) return null;
      final isPublic = _publicPaths.contains(path);

      // Visitors (no account) landing on "/" see the marketing landing page.
      if (!auth.isAuthenticated && path == '/') {
        return '/landing';
      }
      if (!auth.isAuthenticated && !isPublic) {
        return '/landing';
      }
      // Signed-in users never see landing — bounce to dashboard.
      if (auth.isAuthenticated && isPublic) {
        return '/';
      }
      return null;
    },
    routes: [
      // Public (no shell) screens.
      GoRoute(path: '/landing', builder: (c, s) => const LandingScreen()),
      GoRoute(path: '/login', builder: (c, s) => const LoginScreen()),
      GoRoute(path: '/signup', builder: (c, s) => const SignupScreen()),
      GoRoute(path: '/forgot-password', builder: (c, s) => const ForgotPasswordScreen()),
      GoRoute(
        path: '/reset-password',
        builder: (c, s) =>
            ResetPasswordScreen(initialToken: s.uri.queryParameters['token']),
      ),

      GoRoute(path: '/verify', builder: (c, s) => const VerifyCertificateScreen()),
      GoRoute(
        path: '/verify/:id',
        builder: (c, s) => VerifyCertificateScreen(credentialId: s.pathParameters['id'] ?? ''),
      ),

      // Authenticated area — all inside the app shell.
      ShellRoute(
        builder: (context, state, child) => AppShell(location: state.uri.path, child: child),
        routes: [
          GoRoute(path: '/', builder: (context, state) => const DashboardScreen()),
          GoRoute(path: '/careers', builder: (context, state) => const RecommendationsScreen()),
          GoRoute(
            path: '/careers/:slug',
            builder: (context, state) =>
                CareerDetailScreen(slug: state.pathParameters['slug'] ?? ''),
          ),
          GoRoute(path: '/profile', builder: (context, state) => const ProfileScreen()),
          GoRoute(path: '/settings', builder: (context, state) => const SettingsScreen()),
          GoRoute(path: '/personality', builder: (context, state) => const PersonalityScreen()),
          GoRoute(path: '/skills', builder: (context, state) => const SkillsScreen()),
          GoRoute(path: '/interests', builder: (context, state) => const InterestsScreen()),
          GoRoute(path: '/gaps', builder: (context, state) => const GapsPickerScreen()),
          GoRoute(
            path: '/gaps/:slug',
            builder: (context, state) =>
                GapDetailScreen(slug: state.pathParameters['slug'] ?? ''),
          ),
          GoRoute(path: '/roadmap', builder: (context, state) => const RoadmapsListScreen()),
          GoRoute(
            path: '/roadmap/:slug',
            builder: (context, state) =>
                RoadmapDetailScreen(slug: state.pathParameters['slug'] ?? ''),
          ),
          GoRoute(path: '/interview', builder: (context, state) => const InterviewIntroScreen()),
          GoRoute(
            path: '/interview/:id',
            builder: (context, state) =>
                InterviewSessionScreen(id: state.pathParameters['id'] ?? ''),
          ),
          GoRoute(path: '/reports', builder: (context, state) => const ReportsScreen()),
          GoRoute(path: '/numerology', builder: (context, state) => const NumerologyHomeScreen()),
          GoRoute(path: '/numerology/edit', builder: (context, state) => const NameDetailsScreen()),
          GoRoute(path: '/numerology/career-insights', builder: (context, state) => const CareerInsightsScreen()),
          GoRoute(
            path: '/numerology/number/:n',
            builder: (context, state) => NumberDetailScreen(
              n: int.tryParse(state.pathParameters['n'] ?? '') ?? 1,
            ),
          ),
          GoRoute(path: '/admin', builder: (context, state) => const AdminDashboardScreen()),
          GoRoute(path: '/admin/users', builder: (context, state) => const AdminUsersScreen()),
          GoRoute(
            path: '/admin/users/:id',
            builder: (context, state) =>
                AdminUserDetailScreen(userId: state.pathParameters['id'] ?? ''),
          ),
          GoRoute(path: '/admin/careers', builder: (context, state) => const AdminCareersScreen()),
          GoRoute(path: '/admin/careers/new', builder: (context, state) => const AdminCareerFormScreen()),
          GoRoute(
            path: '/admin/careers/edit/:slug',
            builder: (context, state) => AdminCareerFormScreen(slug: state.pathParameters['slug']),
          ),
          // Phase 11-13: Explorer modules
          GoRoute(path: '/scholarships', builder: (context, state) => const ScholarshipsScreen()),
          GoRoute(path: '/universities', builder: (context, state) => const UniversitiesScreen()),
          GoRoute(path: '/insights', builder: (context, state) => const MarketInsightsScreen()),
          // Phase 14-17: Advanced modules
          GoRoute(path: '/coach', builder: (context, state) => const CoachScreen()),
          GoRoute(path: '/resume', builder: (context, state) => const ResumeBuilderScreen()),
          GoRoute(path: '/achievements', builder: (context, state) => const AchievementsScreen()),
          GoRoute(path: '/internships', builder: (context, state) => const InternshipsScreen()),
          // Phase 18-21: Analytics + Discovery
          GoRoute(path: '/analytics', builder: (context, state) => const AnalyticsScreen()),
          GoRoute(path: '/compare', builder: (context, state) => const CompareScreen()),
          GoRoute(path: '/events', builder: (context, state) => const EventsScreen()),
          // Phase 22-25: Productivity + Content
          GoRoute(path: '/study', builder: (context, state) => const StudyScreen()),
          GoRoute(path: '/mentors', builder: (context, state) => const MentorsScreen()),
          GoRoute(path: '/certifications', builder: (context, state) => const CertificationsScreen()),
          GoRoute(path: '/digest', builder: (context, state) => const DigestScreen()),
          // Modules built in later phases. They say so honestly instead of faking data.
          for (final item in allNavItems.where((i) => i.phase != null))
            GoRoute(
              path: item.path,
              builder: (context, state) => ComingSoonScreen(item: item),
            ),
        ],
      ),
    ],
  );
});
