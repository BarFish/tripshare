import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'controllers/auth_controller.dart';
import 'models/user.dart';
import 'screens/change_password_screen.dart';
import 'screens/edit_profile_screen.dart';
import 'screens/home_shell.dart';
import 'screens/in_development_page.dart';
import 'screens/login_screen.dart';
import 'screens/map_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/register_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/welcome_screen.dart';

/// All the redirect needs from the login state: still waiting (checking
/// the token, or offline at start), and logged in or not.
/// A new name or account type (AuthController.userChanged) changes
/// neither, so it doesn't run the redirect again.
({bool waiting, bool loggedIn}) loginStatus(AsyncValue<User?> auth) => (
  waiting: auth.isLoading || auth.hasError,
  loggedIn: auth.valueOrNull != null,
);

/// Which page the app may show, decided only by the login state.
/// Returns where to go instead, or null to stay on [location].
String? redirectFor(AsyncValue<User?> auth, String location) {
  // Welcome and the two pages opened from it (Login and Register are
  // under /welcome, so the back button of each returns to Welcome).
  const loggedOutPages = {'/welcome', '/welcome/login', '/welcome/register'};

  final status = loginStatus(auth);
  // Checking the saved token, or no connection at start: the splash.
  if (status.waiting) {
    return location == '/splash' ? null : '/splash';
  }

  if (!status.loggedIn) {
    // Logged out: only Welcome, Login and Register are allowed (no tabs).
    return loggedOutPages.contains(location) ? null : '/welcome';
  }
  // Logged in: never back to splash, Welcome, Login or Register.
  if (location == '/splash' || loggedOutPages.contains(location)) {
    return '/home';
  }
  return null;
}

/// One tab: a branch with its own page stack. [routes] are the pages
/// opened from this tab (e.g. /profile/settings).
StatefulShellBranch _tab(
  String path,
  Widget page, {
  List<RouteBase> routes = const [],
}) => StatefulShellBranch(
  routes: [GoRoute(path: path, builder: (_, _) => page, routes: routes)],
);

final routerProvider = Provider<GoRouter>((ref) {
  // The app's top navigator, above the tabs. A page put on it covers the
  // whole screen, nav bar included. One key per router: a GlobalKey may be
  // used only once at a time.
  final rootNavigator = GlobalKey<NavigatorState>();

  // go_router runs redirect again whenever this notifier changes. It
  // changes only when the login status does: running the redirect also
  // rebuilds the page stack, which would undo a pop made at that moment
  // (Save on Edit Profile renames the user, then closes the page).
  final refresh = ValueNotifier<int>(0);
  ref.listen(
    authControllerProvider.select(loginStatus),
    (_, _) => refresh.value++,
  );

  final router = GoRouter(
    navigatorKey: rootNavigator,
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) =>
        redirectFor(ref.read(authControllerProvider), state.matchedLocation),
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(
        path: '/welcome',
        builder: (_, _) => const WelcomeScreen(),
        // Sub-routes: opening /welcome/login puts Login on top of Welcome,
        // so Android's back gesture also returns to Welcome.
        routes: [
          GoRoute(path: 'login', builder: (_, _) => const LoginScreen()),
          GoRoute(path: 'register', builder: (_, _) => const RegisterScreen()),
        ],
      ),
      // The 5 tabs. indexedStack keeps every opened tab alive, so switching
      // tabs doesn't lose what was on the screen.
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => HomeShell(shell: shell),
        branches: [
          _tab('/home', const InDevelopmentPage(title: 'Home')),
          _tab('/chat', const InDevelopmentPage(title: 'Chat')),
          _tab('/create', const InDevelopmentPage(title: 'Create')),
          _tab('/search', const InDevelopmentPage(title: 'Search')),
          _tab(
            '/profile',
            const ProfileScreen(),
            routes: [
              // On the root navigator: over the whole screen, no nav bar.
              // Back returns to the profile.
              GoRoute(
                path: 'settings',
                parentNavigatorKey: rootNavigator,
                builder: (_, _) => const SettingsScreen(),
                // Opened from Settings, on the same root navigator.
                routes: [
                  GoRoute(
                    path: 'saved',
                    parentNavigatorKey: rootNavigator,
                    // The saved-trips feed comes with Trips.
                    builder: (_, _) => const InDevelopmentPage(title: 'Saved'),
                  ),
                  GoRoute(
                    path: 'password',
                    parentNavigatorKey: rootNavigator,
                    builder: (_, _) => const ChangePasswordScreen(),
                  ),
                ],
              ),
              GoRoute(
                path: 'map',
                parentNavigatorKey: rootNavigator,
                builder: (_, _) => const MapScreen(),
              ),
              GoRoute(
                path: 'edit',
                parentNavigatorKey: rootNavigator,
                builder: (_, _) => const EditProfileScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );

  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});
