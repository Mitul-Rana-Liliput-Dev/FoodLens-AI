import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'screens/auth_screens.dart';
import 'screens/feedback.dart';
import 'screens/main_shell.dart';
import 'screens/onboarding.dart';
import 'state/auth_providers.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final configured = ref.watch(supabaseConfiguredProvider);

  return GoRouter(
    initialLocation: '/welcome',
    redirect: (context, state) {
      if (!configured) return null;
      final session = Supabase.instance.client.auth.currentSession;
      final location = state.matchedLocation;
      const publicRoutes = {'/welcome', '/register', '/login', '/forgot-password', '/verify-email'};
      if (session == null && !publicRoutes.contains(location)) {
        return '/welcome';
      }
      if (session != null && (location == '/welcome' || location == '/login' || location == '/register')) {
        return '/home';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/welcome', builder: (_, __) => const WelcomeScreen()),
      GoRoute(path: '/register', builder: (_, __) => const RegisterScreen()),
      GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
      GoRoute(path: '/forgot-password', builder: (_, __) => const ForgotPasswordScreen()),
      GoRoute(path: '/verify-email', builder: (_, __) => const EmailVerificationScreen()),
      GoRoute(path: '/onboarding', builder: (_, __) => const ProfileOnboardingScreen()),
      GoRoute(path: '/home', builder: (_, __) => const MainShellScreen(initialIndex: 0)),
      GoRoute(path: '/scan', builder: (_, __) => const MainShellScreen(initialIndex: 1)),
      GoRoute(path: '/foods', builder: (_, __) => const MainShellScreen(initialIndex: 2)),
      GoRoute(path: '/profile', builder: (_, __) => const MainShellScreen(initialIndex: 3)),
      GoRoute(path: '/feedback', builder: (_, __) => const FeedbackScreen()),
      GoRoute(path: '/feedback/history', builder: (_, __) => const FeedbackHistoryScreen()),
    ],
  );
});
