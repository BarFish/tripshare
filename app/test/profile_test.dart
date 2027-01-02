import 'package:flutter_test/flutter_test.dart';
import 'package:tripshare/models/profile.dart';

import 'fakes.dart';

/// GET_MY_PROFILE data, with the parts a test changes.
Json profileData({
  Object? bio,
  String accountType = 'public',
  Object? counts = const {'trips': 3, 'followers': 10, 'following': 7},
  Object? visited = const ['FR', 'IT'],
}) => {
  'profile': {
    ...userJson,
    'account_type': accountType,
    'bio': bio,
    'profile_photo_id': null,
  },
  'counts': counts,
  'visited_countries': visited,
};

void main() {
  group('Profile.fromJson', () {
    test('reads every part', () {
      final profile = Profile.fromJson(profileData(bio: 'Hi'));

      expect(profile.user.username, 'dana');
      expect(profile.user.displayName, 'dana');
      expect(profile.bio, 'Hi');
      expect(profile.profilePhotoId, isNull);
      expect(profile.counts.trips, 3);
      expect(profile.counts.followers, 10);
      expect(profile.counts.following, 7);
      expect(profile.visitedCountries, {'FR', 'IT'});
      expect(profile.isPrivate, isFalse);
    });

    test('a null bio is allowed', () {
      expect(Profile.fromJson(profileData()).bio, isNull);
    });

    test('a private account', () {
      final profile = Profile.fromJson(profileData(accountType: 'private'));
      expect(profile.isPrivate, isTrue);
    });

    test('a country sent twice counts once', () {
      final profile = Profile.fromJson(profileData(visited: ['FR', 'FR']));
      expect(profile.countryCount, 1);
    });

    test('the countries can not be changed from outside', () {
      final profile = Profile.fromJson(profileData());
      expect(() => profile.visitedCountries.add('ES'), throwsUnsupportedError);
    });

    final bad = <String, Json>{
      'not an object': {'x': 1},
      'no counts': {...profileData()}..remove('counts'),
      'a count as text': profileData(
        counts: {'trips': '3', 'followers': 0, 'following': 0},
      ),
      'a negative count': profileData(
        counts: {'trips': -1, 'followers': 0, 'following': 0},
      ),
      'a missing count': profileData(counts: {'trips': 0, 'followers': 0}),
      'countries not a list': profileData(visited: 'FR'),
      'a country as a number': profileData(visited: ['FR', 250]),
      'a bio as a number': profileData(bio: 5),
      'no bio field': {
        ...profileData(),
        'profile': {...userJson, 'profile_photo_id': null},
      },
      'no username': {
        ...profileData(),
        'profile': {'bio': null, 'profile_photo_id': null},
      },
    };
    bad.forEach((name, json) {
      test('$name: FormatException', () {
        expect(() => Profile.fromJson(json), throwsFormatException);
      });
    });

    test('not a map at all: FormatException', () {
      expect(() => Profile.fromJson(null), throwsFormatException);
      expect(() => Profile.fromJson([1]), throwsFormatException);
    });
  });

  group('world percent = round(N / 195 × 100), at most 100', () {
    Profile withCountries(int n) => Profile.fromJson(
      profileData(visited: [for (var i = 0; i < n; i++) 'C$i']),
    );

    for (final (n, percent) in [
      (0, 0),
      (1, 1), // 0.51 → 1
      (2, 1), // 1.03 → 1
      (3, 2), // 1.54 → 2
      (97, 50), // 49.7 → 50
      (195, 100),
      (240, 100), // more codes than countries (territories): capped
    ]) {
      test('$n countries → $percent%', () {
        expect(withCountries(n).worldPercent, percent);
      });
    }
  });

  test('withProfileJson: new name and bio, same counts and countries', () {
    final before = Profile.fromJson(profileData(bio: 'Old'));
    final after = before.withProfileJson({
      ...userJson,
      'display_name': 'Dana Levi',
      'bio': 'New',
      'profile_photo_id': null,
    });

    expect(after.user.displayName, 'Dana Levi');
    expect(after.bio, 'New');
    expect(after.counts.trips, 3);
    expect(after.visitedCountries, {'FR', 'IT'});
  });
}
