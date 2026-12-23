// The one age rule. Setup, Your details and the assistant all use it.
import 'daily_log.dart';

const minimumAge = 13;
const adultAge = 18;
const oldestAge = 120;

/// The age somebody born in [born] reaches in [year]. Selenya does not know the
/// day, so until their birthday they are a year younger.
num _reaches(num born, int year) => year - born;

/// Whether somebody can start with this year of birth. Who turns 13 in [year]
/// may still be 12 and has to wait for the next year. People who have finished
/// setup are never asked again, see [keepsBirthYear].
bool validBirthYear(num? born, int year) =>
    born != null &&
    _reaches(born, year) > minimumAge &&
    _reaches(born, year) <= oldestAge;

/// Whether a saved year of birth stays as it is. Earlier versions let people
/// start in the year they turn 13.
bool keepsBirthYear(num? saved, int year) =>
    validBirthYear(saved, year) ||
    saved != null && _reaches(saved, year) == minimumAge;

/// Why a year of birth cannot be used, or null when it can.
String? birthYearProblem(num born, int year) => validBirthYear(born, year)
    ? null
    : _reaches(born, year) <= minimumAge
    ? 'Selenya is for people aged $minimumAge or older. It goes by your birth '
          'year, so you can start in the year after you turn $minimumAge.'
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
