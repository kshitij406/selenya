// The one age rule: only the year of birth is known.
import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/domain/age.dart';
import 'package:selenya/domain/assistant_age.dart';
import 'package:selenya/domain/setting_keys.dart';

import '../fixes/support.dart';

void main() {
  const year = 2026;
  bool assistant(num? born, {String band = 'unknown', bool partner = false}) =>
      assistantAllowed(
        year: year,
        profile: profileWith({
          'birthYear': born,
          'privacy': {'ageBand': band, 'minimumAgeConfirmed': true},
        }),
        settings: {if (partner) SK.partnerViewerMode: 'true'},
      );

  for (final (age, band, adult) in const [
    (17, '16-17', false),
    // The birthday may still have to come.
    (18, '16-17', false),
    (19, 'adult', true),
  ]) {
    test('this year minus the birth year is $age: $band', () {
      expect(certainlyAdult(year - age, year), adult);
      expect(agePrivacy(year - age, year)['ageBand'], band);
      expect(assistant(year - age), adult);
    });
  }

  test('the lowest and the highest age', () {
    expect(validBirthYear(year - 12, year), isFalse);
    expect(validBirthYear(year - 13, year), isFalse);
    expect(validBirthYear(year - 14, year), isTrue);
    expect(validBirthYear(year - 120, year), isTrue);
    expect(validBirthYear(year - 121, year), isFalse);
    expect(certainlyAdult(year - 121, year), isFalse);
  });

  test('without a year of birth nobody is an adult', () {
    expect(certainlyAdult(null, year), isFalse);
    expect(agePrivacy(null, year), {
      'ageBand': 'unknown',
      'minimumAgeConfirmed': false,
    });
    expect(assistant(null), isFalse);
  });

  test('a phone with a partner’s data keeps the assistant off', () {
    expect(assistant(1994), isTrue);
    expect(assistant(1994, partner: true), isFalse);
  });

  test('"adult" saved by an earlier version opens nothing', () {
    expect(assistant(null, band: 'adult'), isFalse);
    expect(assistant(year - 18, band: 'adult'), isFalse);
    expect(assistant(year - 121, band: 'adult'), isFalse);
  });
}
