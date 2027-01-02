import 'package:flutter_test/flutter_test.dart';
import 'package:tripshare/validation.dart';

// The same cases as server/tests/test_validation.py: app and server agree.
void main() {
  group('username', () {
    for (final ok in ['bar', 'bar_fish.99', 'A' * 30]) {
      test('accepts "$ok"', () => expect(validateUsername(ok), isNull));
    }
    for (final bad in ['ab', 'A' * 31, 'bar fish', 'bar\n', 'בר', 'bar!', '']) {
      test(
        'refuses ${bad.length > 10 ? '${bad.length} chars' : '"$bad"'}',
        () => expect(validateUsername(bad), isNotNull),
      );
    }
  });

  group('email', () {
    for (final ok in ['dana@example.com', 'a.b+c@mail.co.il']) {
      test('accepts "$ok"', () => expect(validateEmail(ok), isNull));
    }
    for (final bad in [
      'dana',
      '@example.com',
      'dana@@example.com',
      'da@na@example.com',
      'dana@example',
      'dana@.com.',
      'da na@example.com',
      '${'a' * 250}@b.com', // 256 characters
      '',
    ]) {
      test(
        'refuses "${bad.length > 30 ? '${bad.length} chars' : bad}"',
        () => expect(validateEmail(bad), isNotNull),
      );
    }
  });

  group('display name', () {
    test('1-50 characters after trimming', () {
      expect(validateDisplayName('D'), isNull);
      expect(validateDisplayName('  Dana Levi  '), isNull);
      expect(validateDisplayName('a' * 50), isNull);
      expect(validateDisplayName('a' * 51), displayNameRule);
      expect(validateDisplayName(''), displayNameRule);
      expect(validateDisplayName('   '), displayNameRule); // only spaces
    });

    test('no control characters (tab, line break)', () {
      expect(validateDisplayName('Dana\tLevi'), displayNameRule);
      expect(validateDisplayName('Dana\nLevi'), displayNameRule);
      expect(validateDisplayName('Dana\u0000'), displayNameRule);
      expect(validateDisplayName('Élise 🌍'), isNull); // letters, emoji fine
    });

    test('counts code points, as the server does', () {
      // 👍 is one code point (U+1F44D) but two UTF-16 units in Dart.
      expect(validateDisplayName('👍' * 50), isNull);
      expect(validateDisplayName('👍' * 51), displayNameRule);
    });
  });

  group('bio', () {
    test('empty is fine (it clears the bio)', () {
      expect(validateBio(''), isNull);
      expect(validateBio('   '), isNull);
      expect(validateBio(null), isNull);
    });

    test('up to 300 characters after trimming, line breaks allowed', () {
      expect(validateBio('Line one\nLine two'), isNull);
      expect(validateBio('a' * 300), isNull);
      expect(validateBio('  ${'a' * 300}  '), isNull);
      expect(validateBio('a' * 301), bioRule);
    });
  });

  group('password', () {
    for (final ok in ['secret12', 'סיסמה123', 'a1${'x' * 126}']) {
      test(
        'accepts ${ok.runes.length} chars',
        () => expect(validatePassword(ok), isNull),
      );
    }
    for (final bad in [
      'secret1',
      'a1${'x' * 127}',
      'onlyletters',
      '12345678',
    ]) {
      test(
        'refuses "${bad.length > 20 ? '${bad.length} chars' : bad}"',
        () => expect(validatePassword(bad), isNotNull),
      );
    }
  });

  test('notEmpty', () {
    final check = notEmpty('Enter your email');
    expect(check(''), 'Enter your email');
    expect(check('x'), isNull);
  });
}
