import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:social_hub/utils/firestore_helpers.dart';

void main() {
  group('asDouble', () {
    test('returns double for int inputs', () {
      expect(asDouble(42), 42.0);
      expect(asDouble(0), 0.0);
      expect(asDouble(-7), -7.0);
    });

    test('returns double for finite double inputs', () {
      expect(asDouble(3.14), 3.14);
      expect(asDouble(-0.5), -0.5);
    });

    test('returns fallback for non-finite doubles', () {
      expect(asDouble(double.nan), 0.0);
      expect(asDouble(double.infinity), 0.0);
      expect(asDouble(double.negativeInfinity), 0.0);
      expect(asDouble(double.nan, 9.5), 9.5);
      expect(asDouble(double.infinity, -1.0), -1.0);
    });

    test('parses valid numeric strings with optional whitespace', () {
      expect(asDouble('12.5'), 12.5);
      expect(asDouble(' 42 '), 42.0);
      expect(asDouble('-3.25'), -3.25);
      expect(asDouble('0'), 0.0);
    });

    test('returns fallback for invalid or non-finite strings', () {
      expect(asDouble('abc'), 0.0);
      expect(asDouble(''), 0.0);
      expect(asDouble('   '), 0.0);
      expect(asDouble('NaN'), 0.0);
      expect(asDouble('Infinity'), 0.0);
      expect(asDouble('-Infinity'), 0.0);
      expect(asDouble('invalid', 7.25), 7.25);
    });

    test('returns fallback for null and unsupported types', () {
      expect(asDouble(null), 0.0);
      expect(asDouble(null, 5.5), 5.5);
      expect(asDouble(true, 2.0), 2.0);
      expect(asDouble(<int>[], 3.0), 3.0);
    });
  });

  group('asInt', () {
    test('returns int for int inputs', () {
      expect(asInt(10), 10);
      expect(asInt(0), 0);
      expect(asInt(-4), -4);
    });

    test('truncates finite double inputs', () {
      expect(asInt(3.9), 3);
      expect(asInt(-2.7), -2);
      expect(asInt(5.0), 5);
    });

    test('returns fallback for non-finite doubles', () {
      expect(asInt(double.nan), 0);
      expect(asInt(double.infinity), 0);
      expect(asInt(double.negativeInfinity), 0);
      expect(asInt(double.nan, 99), 99);
    });

    test('parses integer and decimal strings with optional whitespace', () {
      expect(asInt('42'), 42);
      expect(asInt('  15  '), 15);
      expect(asInt('-8'), -8);
      expect(asInt('3.9'), 3);
      expect(asInt('-5.8'), -5);
    });

    test('returns fallback for invalid or non-finite strings', () {
      expect(asInt('abc'), 0);
      expect(asInt(''), 0);
      expect(asInt('   '), 0);
      expect(asInt('NaN'), 0);
      expect(asInt('Infinity'), 0);
      expect(asInt('-Infinity'), 0);
      expect(asInt('nope', 12), 12);
    });

    test('returns fallback for null and unsupported types', () {
      expect(asInt(null), 0);
      expect(asInt(null, -1), -1);
      expect(asInt(false, 6), 6);
      expect(asInt(<String, dynamic>{}, 8), 8);
    });
  });

  group('asDateTime', () {
    test('converts Firestore Timestamp to DateTime', () {
      final expected = DateTime.utc(2026, 5, 1, 12, 30, 45);
      final timestamp = Timestamp.fromDate(expected);

      expect(asDateTime(timestamp)?.toUtc(), expected);
    });

    test('returns DateTime unchanged', () {
      final expected = DateTime(2026, 12, 18, 9, 15);

      expect(asDateTime(expected), expected);
    });

    test('parses valid ISO 8601 strings with optional whitespace', () {
      expect(
        asDateTime('2026-05-01T12:30:00Z'),
        DateTime.utc(2026, 5, 1, 12, 30),
      );
      expect(asDateTime('  2026-05-01  '), DateTime(2026, 5, 1));
    });

    test('returns null for invalid, empty, or whitespace strings', () {
      expect(asDateTime('not-a-date'), isNull);
      expect(asDateTime(''), isNull);
      expect(asDateTime('   '), isNull);
    });

    test('returns null for null and unsupported types', () {
      expect(asDateTime(null), isNull);
      expect(asDateTime(1700000000), isNull);
    });
  });

  group('safeProgress', () {
    test('computes normal progress ratio', () {
      expect(safeProgress(25, 100), 0.25);
      expect(safeProgress(0, 100), 0.0);
      expect(safeProgress(100, 100), 1.0);
    });

    test('returns 0.0 when target is zero or negative', () {
      expect(safeProgress(50, 0), 0.0);
      expect(safeProgress(0, 0), 0.0);
      expect(safeProgress(50, -10), 0.0);
    });

    test('clamps raised greater than target to 1.0', () {
      expect(safeProgress(150, 100), 1.0);
      expect(safeProgress(100.5, 100), 1.0);
    });

    test('clamps negative raised to 0.0', () {
      expect(safeProgress(-20, 100), 0.0);
    });

    test('returns 0.0 for non-finite inputs', () {
      expect(safeProgress(double.nan, 100), 0.0);
      expect(safeProgress(double.infinity, 100), 0.0);
      expect(safeProgress(50, double.nan), 0.0);
      expect(safeProgress(50, double.infinity), 0.0);
    });
  });

  group('eventImageUrl', () {
    test('prefers eventImageURL over profileURL and trims whitespace', () {
      expect(
        eventImageUrl({
          'eventImageURL': '  https://example.com/event.png  ',
          'profileURL': 'https://example.com/profile.png',
        }),
        'https://example.com/event.png',
      );
    });

    test('falls back to trimmed profileURL when eventImageURL is missing or blank', () {
      expect(
        eventImageUrl({'profileURL': '  https://example.com/profile.png  '}),
        'https://example.com/profile.png',
      );
      expect(
        eventImageUrl({
          'eventImageURL': '   ',
          'profileURL': 'https://example.com/profile.png',
        }),
        'https://example.com/profile.png',
      );
      expect(
        eventImageUrl({
          'eventImageURL': null,
          'profileURL': 'https://example.com/profile.png',
        }),
        'https://example.com/profile.png',
      );
    });

    test('returns empty string for null, empty, or non-string values', () {
      expect(eventImageUrl(null), '');
      expect(eventImageUrl({}), '');
      expect(eventImageUrl({'eventImageURL': '', 'profileURL': '   '}), '');
      expect(eventImageUrl({'eventImageURL': 123, 'profileURL': true}), '');
    });
  });

  group('ngoDisplayName', () {
    test('prefers ngoName over organizationName and trims whitespace', () {
      expect(
        ngoDisplayName({
          'ngoName': '  Helping Hands  ',
          'organizationName': 'Fallback Org',
        }),
        'Helping Hands',
      );
    });

    test('falls back to trimmed organizationName when ngoName is missing or blank', () {
      expect(
        ngoDisplayName({'organizationName': '  Green Earth  '}),
        'Green Earth',
      );
      expect(
        ngoDisplayName({
          'ngoName': '   ',
          'organizationName': 'Green Earth',
        }),
        'Green Earth',
      );
    });

    test('returns default or custom fallback for null, empty, or invalid data', () {
      expect(ngoDisplayName(null), 'NGO');
      expect(ngoDisplayName({}), 'NGO');
      expect(ngoDisplayName({'ngoName': 42, 'organizationName': ''}), 'NGO');
      expect(ngoDisplayName(null, 'Unknown NGO'), 'Unknown NGO');
      expect(ngoDisplayName({}, 'Unnamed Org'), 'Unnamed Org');
    });
  });

  group('ngoDisplayEmail', () {
    test('prefers ngoEmail over email and trims whitespace', () {
      expect(
        ngoDisplayEmail({
          'ngoEmail': '  contact@ngo.org  ',
          'email': 'alt@ngo.org',
        }),
        'contact@ngo.org',
      );
    });

    test('falls back to trimmed email when ngoEmail is missing or blank', () {
      expect(
        ngoDisplayEmail({'email': '  info@ngo.org  '}),
        'info@ngo.org',
      );
      expect(
        ngoDisplayEmail({
          'ngoEmail': '',
          'email': 'info@ngo.org',
        }),
        'info@ngo.org',
      );
    });

    test('returns default or custom fallback for null, empty, or invalid data', () {
      expect(ngoDisplayEmail(null), 'No email available');
      expect(ngoDisplayEmail({}), 'No email available');
      expect(
        ngoDisplayEmail({'ngoEmail': null, 'email': '   '}),
        'No email available',
      );
      expect(ngoDisplayEmail(null, 'N/A'), 'N/A');
      expect(ngoDisplayEmail({}, 'Missing email'), 'Missing email');
    });
  });

  group('initialsFromName', () {
    test('extracts uppercase initials from two or more words', () {
      expect(initialsFromName('Jane Doe'), 'JD');
      expect(initialsFromName('jane doe'), 'JD');
      expect(initialsFromName('Alice Bob Carol'), 'AB');
    });

    test('extracts single uppercase initial for single word', () {
      expect(initialsFromName('Alice'), 'A');
      expect(initialsFromName('z'), 'Z');
    });

    test('handles extra leading, trailing, and internal whitespace', () {
      expect(initialsFromName('   Jane    Doe   '), 'JD');
      expect(initialsFromName('\tAlice\n  Bob\t'), 'AB');
    });

    test('returns question mark for empty or whitespace-only string', () {
      expect(initialsFromName(''), '?');
      expect(initialsFromName('   \t  '), '?');
    });
  });

  group('isValidHttpUrl', () {
    test('accepts valid https and http URLs', () {
      expect(isValidHttpUrl('https://example.com/image.png'), isTrue);
      expect(isValidHttpUrl('http://example.com'), isTrue);
      expect(isValidHttpUrl('  https://example.com/path?a=1  '), isTrue);
      expect(isValidHttpUrl('HTTPS://EXAMPLE.COM/asset'), isTrue);
    });

    test('rejects null, empty, and whitespace-only strings', () {
      expect(isValidHttpUrl(null), isFalse);
      expect(isValidHttpUrl(''), isFalse);
      expect(isValidHttpUrl('   '), isFalse);
    });

    test('rejects non-http schemes', () {
      expect(isValidHttpUrl('ftp://example.com/file.png'), isFalse);
      expect(isValidHttpUrl('javascript:alert(1)'), isFalse);
      expect(isValidHttpUrl('data:image/png;base64,abc123'), isFalse);
    });

    test('rejects malformed URLs and URLs without host', () {
      expect(isValidHttpUrl('not a url'), isFalse);
      expect(isValidHttpUrl('http://[::1'), isFalse);
      expect(isValidHttpUrl('https://'), isFalse);
      expect(isValidHttpUrl('http:///path/only'), isFalse);
      expect(isValidHttpUrl('/relative/path.png'), isFalse);
    });
  });
}
