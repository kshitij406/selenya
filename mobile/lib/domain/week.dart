// The day a week starts on, by region (CLDR 48, week data).

const _saturday = 'AF BH DJ DZ EG IQ IR JO KW LY OM QA SD SY ';
const _sunday =
    'AG AS BD BR BS BT BW BZ CA CO DM DO ET GT GU HK HN ID IL IN IS JM JP KE '
    'KH KR LA MH MM MO MT MX MZ NI NP PA PE PH PK PR PT PY SA SG SV TH TT TW '
    'UM US VE VI WS YE ZA ZW ';

/// As in [DateTime.weekday]: Monday is 1. [region] is a country code such as
/// `GB`. Monday where it is unknown.
int firstWeekday(String? region) => switch (region?.toUpperCase()) {
  null || '' => DateTime.monday,
  'MV' => DateTime.friday,
  final code when _saturday.contains('$code ') => DateTime.saturday,
  final code when _sunday.contains('$code ') => DateTime.sunday,
  _ => DateTime.monday,
};

/// How many days [weekday] is after the start of its week.
int daysIntoWeek(int weekday, int first) => (weekday - first) % 7;
