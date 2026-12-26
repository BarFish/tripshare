import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tripshare/models/user.dart';
import 'package:tripshare/router.dart';

const user = User(
  userId: 'id',
  username: 'dana',
  displayName: 'dana',
  accountType: 'PUBLIC',
);

void main() {
  const loading = AsyncLoading<User?>();
  final offline = AsyncError<User?>(Exception('offline'), StackTrace.empty);
  const loggedOut = AsyncData<User?>(null);
  const loggedIn = AsyncData<User?>(user);

  test('loading or offline: always the splash', () {
    for (final state in [loading, offline]) {
      expect(redirectFor(state, '/splash'), isNull);
      expect(redirectFor(state, '/login'), '/splash');
      expect(redirectFor(state, '/home'), '/splash');
    }
  });

  test('logged out: only Login and Register', () {
    expect(redirectFor(loggedOut, '/login'), isNull);
    expect(redirectFor(loggedOut, '/register'), isNull);
    expect(redirectFor(loggedOut, '/splash'), '/login');
    // No tabs without login.
    for (final tab in ['/home', '/chat', '/create', '/search', '/profile']) {
      expect(redirectFor(loggedOut, tab), '/login');
    }
  });

  test('logged in: the tabs, never back to Login', () {
    for (final tab in ['/home', '/chat', '/create', '/search', '/profile']) {
      expect(redirectFor(loggedIn, tab), isNull);
    }
    expect(redirectFor(loggedIn, '/splash'), '/home');
    expect(redirectFor(loggedIn, '/login'), '/home');
    expect(redirectFor(loggedIn, '/register'), '/home');
  });
}
