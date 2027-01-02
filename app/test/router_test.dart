import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tripshare/models/user.dart';
import 'package:tripshare/router.dart';

const user = User(
  userId: 'id',
  username: 'dana',
  displayName: 'dana',
  accountType: 'public',
);

void main() {
  const loading = AsyncLoading<User?>();
  final offline = AsyncError<User?>(Exception('offline'), StackTrace.empty);
  const loggedOut = AsyncData<User?>(null);
  const loggedIn = AsyncData<User?>(user);

  test('loginStatus: a new name is not a new login status', () {
    const renamed = AsyncData<User?>(
      User(
        userId: 'id',
        username: 'dana',
        displayName: 'Maya',
        accountType: 'private',
      ),
    );
    expect(loginStatus(renamed), loginStatus(loggedIn));
    expect(loginStatus(loggedIn), (waiting: false, loggedIn: true));
    expect(loginStatus(loggedOut), (waiting: false, loggedIn: false));
    expect(loginStatus(loading).waiting, isTrue);
    expect(loginStatus(offline).waiting, isTrue);
  });

  test('loading or offline: always the splash', () {
    for (final state in [loading, offline]) {
      expect(redirectFor(state, '/splash'), isNull);
      expect(redirectFor(state, '/welcome'), '/splash');
      expect(redirectFor(state, '/home'), '/splash');
    }
  });

  test('logged out: only Welcome, Login and Register', () {
    expect(redirectFor(loggedOut, '/welcome'), isNull);
    expect(redirectFor(loggedOut, '/welcome/login'), isNull);
    expect(redirectFor(loggedOut, '/welcome/register'), isNull);
    expect(redirectFor(loggedOut, '/splash'), '/welcome');
    // The old addresses are gone.
    expect(redirectFor(loggedOut, '/login'), '/welcome');
    // No tabs, and no page opened from a tab, without login.
    for (final tab in ['/home', '/chat', '/create', '/search', '/profile']) {
      expect(redirectFor(loggedOut, tab), '/welcome');
    }
    expect(redirectFor(loggedOut, '/profile/settings'), '/welcome');
    expect(redirectFor(loggedOut, '/profile/map'), '/welcome');
    expect(redirectFor(loggedOut, '/profile/edit'), '/welcome');
    expect(redirectFor(loggedOut, '/profile/settings/password'), '/welcome');
  });

  test('logged in: the tabs, never back to the logged-out pages', () {
    for (final tab in ['/home', '/chat', '/create', '/search', '/profile']) {
      expect(redirectFor(loggedIn, tab), isNull);
    }
    expect(redirectFor(loggedIn, '/profile/settings'), isNull);
    expect(redirectFor(loggedIn, '/profile/map'), isNull);
    expect(redirectFor(loggedIn, '/profile/edit'), isNull);
    expect(redirectFor(loggedIn, '/profile/settings/password'), isNull);
    for (final page in [
      '/splash',
      '/welcome',
      '/welcome/login',
      '/welcome/register',
    ]) {
      expect(redirectFor(loggedIn, page), '/home');
    }
  });
}
