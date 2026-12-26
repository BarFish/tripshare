import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'controllers/auth_controller.dart';
import 'models/user.dart';
import 'screens/login_screen.dart';
import 'screens/register_screen.dart';
import 'screens/splash_screen.dart';

/// Which page the app may show, decided only by the login state.
/// Returns where to go instead, or null to stay on [location].
String? redirectFor(AsyncValue<User?> auth, String location) {
  const authPages = {'/login', '/register'};

  // Checking the saved token, or no connection at start: the splash.
  if (auth.isLoading || auth.hasError) {
    return location == '/splash' ? null : '/splash';
  }

  final loggedIn = auth.value != null;
  if (!loggedIn) {
    // Logged out: only Login and Register are allowed.
    return authPages.contains(location) ? null : '/login';
  }
  // Logged in: never back to splash, Login or Register.
  if (location == '/splash' || authPages.contains(location)) return '/home';
  return null;
}

final routerProvider = Provider<GoRouter>((ref) {
  // go_router runs redirect again whenever this notifier changes;
  // it changes on every new login state.
  final refresh = ValueNotifier<int>(0);
  ref.listen(authControllerProvider, (_, _) => refresh.value++);

  final router = GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) =>
        redirectFor(ref.read(authControllerProvider), state.matchedLocation),
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/register', builder: (_, _) => const RegisterScreen()),
      GoRoute(path: '/home', builder: (_, _) => const _TemporaryHomePage()),
    ],
  );

  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});

/// TEMPORARY (step 13 only): replaced by the tab bar in step 14.
class _TemporaryHomePage extends ConsumerWidget {
  const _TemporaryHomePage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).value;
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Logged in as ${user?.displayName ?? ''}'),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () =>
                    ref.read(authControllerProvider.notifier).logout(),
                child: const Text('Log out'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
