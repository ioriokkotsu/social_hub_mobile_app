import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:social_hub/pages/edit_profile_page.dart';

void main() {
  late MalaysiaPhoneNumberFormatter formatter;

  TextEditingValue format(String newText, {String oldText = ''}) {
    return formatter.formatEditUpdate(
      TextEditingValue(text: oldText),
      TextEditingValue(text: newText),
    );
  }

  setUp(() {
    formatter = MalaysiaPhoneNumberFormatter();
  });

  group('MalaysiaPhoneNumberFormatter', () {
    test('returns +60 prefix for empty input', () {
      final result = format('');

      expect(result.text, '+60');
      expect(result.selection, const TextSelection.collapsed(offset: 3));
    });

    test('formats raw digits across all length groups', () {
      expect(format('1').text, '+601');
      expect(format('12').text, '+6012');
      expect(format('123').text, '+6012-3');
      expect(format('12345').text, '+6012-345');
      expect(format('123456').text, '+6012-345 6');
      expect(format('123456789').text, '+6012-345 6789');
      expect(format('1234567890').text, '+6012-345 67890');
    });

    test('strips a single leading 60 country code', () {
      expect(format('60').text, '+60');
      expect(format('60123456789').text, '+6012-345 6789');
      expect(format('+6012-345 6789').text, '+6012-345 6789');
      expect(format('60601234567').text, '+6060-123 4567');
    });

    test('truncates input longer than 10 local digits', () {
      final rawLong = format('123456789012345');
      expect(rawLong.text, '+6012-345 67890');
      expect(
        rawLong.selection,
        TextSelection.collapsed(offset: rawLong.text.length),
      );

      final withPrefixLong = format('601234567890123');
      expect(withPrefixLong.text, '+6012-345 67890');
    });

    test('strips non-digit characters before formatting', () {
      expect(format('abc-!@#').text, '+60');
      expect(format('+60 (12) 345-6789').text, '+6012-345 6789');
      expect(format('1a2b3c4d5e6f7g').text, '+6012-345 67');
    });

    test('collapses selection cursor to the end of formatted text', () {
      final result = formatter.formatEditUpdate(
        const TextEditingValue(text: '+6012'),
        const TextEditingValue(
          text: '123456789',
          selection: TextSelection.collapsed(offset: 2),
        ),
      );

      expect(result.text, '+6012-345 6789');
      expect(
        result.selection,
        TextSelection.collapsed(offset: '+6012-345 6789'.length),
      );
    });
  });
}
