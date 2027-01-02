import 'user.dart';

/// The 3 numbers on the profile.
class ProfileCounts {
  final int trips;
  final int followers;
  final int following;

  const ProfileCounts({
    required this.trips,
    required this.followers,
    required this.following,
  });
}

/// My Profile, as GET_MY_PROFILE sends it:
/// `{profile: {...}, counts: {...}, visited_countries: [...]}`.
class Profile {
  /// How many countries the world has, for "N% of the world":
  /// the 193 UN members + Vatican + Palestine (docs/decisions.md).
  static const int worldCountries = 195;

  /// user_id, username, display_name, account_type.
  final User user;
  final String? bio;
  final String? profilePhotoId;
  final ProfileCounts counts;

  /// ISO codes (e.g. "FR") of the countries of published trips.
  /// A Set, so a country is counted once.
  final Set<String> visitedCountries;

  const Profile({
    required this.user,
    required this.bio,
    required this.profilePhotoId,
    required this.counts,
    required this.visitedCountries,
  });

  /// Parses the whole GET_MY_PROFILE data. Throws [FormatException] if
  /// anything is missing or of the wrong type.
  factory Profile.fromJson(Object? json) {
    final data = _object(json, 'data');
    final counts = _object(data['counts'], 'counts');
    final visited = data['visited_countries'];
    if (visited is! List || visited.any((code) => code is! String)) {
      throw const FormatException('Profile: bad visited_countries');
    }

    return _withProfileObject(
      data['profile'],
      ProfileCounts(
        trips: _count(counts, 'trips'),
        followers: _count(counts, 'followers'),
        following: _count(counts, 'following'),
      ),
      Set.unmodifiable(visited.cast<String>()),
    );
  }

  /// After UPDATE_PROFILE, which sends only `profile`: the new user, bio
  /// and photo, with the same counts and countries as before.
  Profile withProfileJson(Object? profileJson) =>
      _withProfileObject(profileJson, counts, visitedCountries);

  bool get isPrivate => user.accountType == User.private;

  int get countryCount => visitedCountries.length;

  /// round(N / 195 × 100), at most 100.
  int get worldPercent {
    final percent = (countryCount / worldCountries * 100).round();
    return percent > 100 ? 100 : percent;
  }

  static Profile _withProfileObject(
    Object? profileJson,
    ProfileCounts counts,
    Set<String> visitedCountries,
  ) {
    final profile = _object(profileJson, 'profile');
    return Profile(
      user: User.fromJson(profile), // reads only the user fields
      bio: _optionalText(profile, 'bio'),
      profilePhotoId: _optionalText(profile, 'profile_photo_id'),
      counts: counts,
      visitedCountries: visitedCountries,
    );
  }

  static Map<String, dynamic> _object(Object? json, String name) {
    if (json is! Map<String, dynamic>) {
      throw FormatException('Profile: $name is not an object');
    }
    return json;
  }

  /// A text field that may be null (but not missing or a number).
  static String? _optionalText(Map<String, dynamic> json, String field) {
    if (!json.containsKey(field)) {
      throw FormatException('Profile: no $field');
    }
    final value = json[field];
    if (value != null && value is! String) {
      throw FormatException('Profile: bad $field');
    }
    return value as String?;
  }

  static int _count(Map<String, dynamic> json, String field) {
    final value = json[field];
    if (value is! int || value < 0) {
      throw FormatException('Profile: bad counts.$field');
    }
    return value;
  }
}
