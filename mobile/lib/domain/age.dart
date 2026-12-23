// The one age rule. Setup, Your details and the assistant all use it.
import 'daily_log.dart';

const minimumAge = 13;
const adultAge = 18;
const oldestAge = 120;

/// The age somebody born in [born] reaches in [year]. Selenya does not know the
/// day, so until their birthday they are a year younger.
num _reaches(num born, int year) => year - born;

/// Whether Selenya can be used with this year of birth.
bool validBirthYear(num? born, int year) =>
    born != null &&
    _reaches(born, year) >= minimumAge &&
    _reaches(born, year) <= oldestAge;

/// Why a year of birth cannot be used, or null when it can.
String? birthYearProblem(num born, int year) => validBirthYear(born, year)
    ? null
    : _reaches(born, year) < minimumAge
    ? 'Selenya is for people aged $minimumAge or older.'
    : 'Check the year. Selenya takes ages up to $oldestAge.';

/// Only somebody who is certainly an adult. Who turns 18 in [year] may still be
/// 17 and has to wait for the next year.
bool certainlyAdult(num? born, int year) =>
    validBirthYear(born, year) && _reaches(born!, year) > adultAge;

/// What the profile says about an age.
JsonMap agePrivacy(num? born, int year) => {
  'ageBand': switch (born) {
    null => 'unknown',
    _ when certainlyAdult(born, year) => 'adult',
    _ when _reaches(born, year) >= 16 => '16-17',
    _ => '13-15',
  },
  'minimumAgeConfirmed': validBirthYear(born, year),
};
