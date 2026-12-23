import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/domain/assistant_context.dart';
import 'package:selenya/domain/assistant_safety.dart';
import 'package:selenya/domain/content/articles.dart';
import 'package:selenya/domain/content/perimenopause_relief.dart';
import 'package:selenya/domain/content/pregnancy_guide.dart';
import 'package:selenya/domain/content/tracker_catalog.dart';
import 'package:selenya/domain/content/ttc_guide.dart';
import 'package:selenya/domain/contraception.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/date_range.dart';
import 'package:selenya/domain/engine/cycle.dart';
import 'package:selenya/domain/engine/prediction_context.dart';
import 'package:selenya/domain/engine/pregnancy.dart';
import 'package:selenya/domain/engine/reminder_preferences.dart';
import 'package:selenya/domain/engine/reminders.dart';
import 'package:selenya/domain/engine/safety.dart';
import 'package:selenya/domain/health_profile.dart';
import 'package:selenya/domain/taxonomy.dart';

import 'fixture_support.dart';

typedef Json = Map<String, dynamic>;

List<Object?> jsonList(Iterable<dynamic> items) => [
  for (final item in items) item.toJson(),
];

/// Replays the fixtures that do not depend on logged histories.
void main() {
  test('health profile', () {
    final data = loadFixtureCases('healthProfile').single;
    final now = data['now'] as String;
    expectJsonMatches(createDefaultHealthProfile(now).json, data['defaults']);
    for (final item in data['normalize'] as List) {
      expectJsonMatches(
        normalizeHealthProfile((item['patch'] as Map).cast(), now).json,
        item['out'],
        path: '${item['patch']}',
      );
    }
    for (final item in data['fromLegacy'] as List) {
      expectJsonMatches(
        healthProfileFromLegacySettings(
          (item['settings'] as Map).cast(),
          now,
        ).json,
        item['out'],
        path: '${item['settings']}',
      );
    }
  });

  test('schema helpers', () {
    final data = loadFixtureCases('schema').single;
    final imported = DailyLog((data['imported'] as Map).cast());
    for (final item in data['cleared'] as List) {
      final fields = item['fields'];
      expectJsonMatches(
        clearHealthImportProvenance(imported, [
          if (fields is List) ...fields.cast() else fields as String,
        ]).json,
        item['out'],
      );
    }
    final regimens = [
      for (final item in data['regimens'] as List)
        ContraceptionRegimen((item as Map).cast()),
    ];
    final sorted = sortRegimens(regimens);
    expect(sorted.map((item) => item.id), data['sortedIds']);
    for (final item in data['active'] as List) {
      expect(
        activeContraceptionRegimen(regimens, item['date'] as String)?.id,
        item['id'],
      );
    }
  });

  test('hormonal methods', () {
    final data = loadFixtureCases('predictionContext').single;
    for (final item in data['hormonal'] as List) {
      expect(isHormonalContraception(item['m'] as String), item['out']);
    }
  });

  test('pregnancy dating', () {
    final data = loadFixtureCases('pregnancy').single;
    PregnancyDatingInput input(Map json) => PregnancyDatingInput(
      method: json['method'] as String,
      date: json['date'] as String,
      clinicianConfirmed: json['clinicianConfirmed'] == true,
    );
    for (final item in data['cases'] as List) {
      final dating = resolvePregnancyDating(input(item['input'] as Map));
      expectJsonMatches(dating.toJson(), item['dating']);
      expectJsonMatches(
        pregnancyTimeline(dating, item['today'] as String)?.toJson(),
        item['timeline'],
      );
    }
    for (final item in data['selections'] as List) {
      expectJsonMatches(
        selectPregnancyDating([
          for (final entry in item['inputs'] as List) input(entry as Map),
        ])?.toJson(),
        item['out'],
      );
    }
    for (final item in data['gestations'] as List) {
      expectJsonMatches(
        gestation(item['lmp'] as String, item['today'] as String)?.toJson(),
        item['out'],
      );
    }
  });

  test('safety triage', () {
    SafetyTriageInput fromJson(Map json) {
      final bleeding = json['bleeding'] as Map? ?? const {};
      final pregnancy = json['pregnancy'] as Map? ?? const {};
      final pelvic = json['pelvicPain'] as Map? ?? const {};
      return SafetyTriageInput(
        thoughtsOfSelfHarm:
            (json['mentalHealth'] as Map?)?['thoughtsOfSelfHarm'] as bool?,
        soakedProductsPerHour: bleeding['soakedProductsPerHour'] as num?,
        consecutiveHours: bleeding['consecutiveHours'] as num?,
        dizziness: bleeding['dizziness'] as bool?,
        lightheadedness: bleeding['lightheadedness'] as bool?,
        chestPain: bleeding['chestPain'] as bool?,
        shortnessOfBreath: bleeding['shortnessOfBreath'] as bool?,
        betweenPeriods: bleeding['betweenPeriods'] as bool?,
        afterMenopause: bleeding['afterMenopause'] as bool?,
        durationDays: bleeding['durationDays'] as num?,
        pregnancyStatus: pregnancy['status'] as String?,
        pregnancyVaginalBleeding: pregnancy['vaginalBleeding'] as bool?,
        pregnancyPelvicPain: pregnancy['pelvicPain'] as bool?,
        pregnancyFainting: pregnancy['fainting'] as bool?,
        pregnancyShoulderPain: pregnancy['shoulderPain'] as bool?,
        pregnancySuddenSeverePelvicPain:
            pregnancy['suddenSeverePelvicPain'] as bool?,
        suddenSeverePelvicPain: pelvic['suddenSevere'] as bool?,
        persistentPelvicPain: pelvic['persistentOrRecurring'] as bool?,
      );
    }

    // The original says nothing about these signs when they are ticked alone.
    // That was a fault, so the expected answer is its own plus these.
    List<(String, String)> added(Map input) {
      final bleeding = input['bleeding'] as Map? ?? const {};
      final pregnancy = input['pregnancy'] as Map? ?? const {};
      final possible = const {
        'possible',
        'confirmed',
      }.contains(pregnancy['status']);
      final alone =
          pregnancy['vaginalBleeding'] != true &&
          pregnancy['pelvicPain'] != true &&
          pregnancy['suddenSeverePelvicPain'] != true;
      return [
        if (bleeding['chestPain'] == true) ('emergency', 'chest-pain'),
        if (bleeding['shortnessOfBreath'] == true)
          ('emergency', 'trouble-breathing'),
        if (pregnancy['fainting'] == true && !possible)
          ('same-day', 'fainting'),
        if (pregnancy['fainting'] == true && possible && alone)
          ('emergency', 'fainting-in-pregnancy'),
        if (pregnancy['shoulderPain'] == true && possible && alone)
          ('same-day', 'shoulder-pain-in-pregnancy'),
      ];
    }

    const levels = ['none', 'routine', 'same-day', 'emergency'];
    for (final item in loadFixtureCases('safety')) {
      final direct = evaluateSafetyTriage(fromJson(item['input'] as Map));
      final extra = added(item['input'] as Map);
      if (item['full'] == true && extra.isEmpty) {
        expectJsonMatches(direct.toJson(), item['out']);
        continue;
      }
      final original = item['full'] == true ? item['out'] as Map : item;
      final urgency = [
        original['urgency'] as String,
        for (final (level, _) in extra) level,
      ].reduce((a, b) => levels.indexOf(a) >= levels.indexOf(b) ? a : b);
      final reasonIds = [
        if (original['urgency'] == urgency)
          ...item['full'] == true
              ? [for (final reason in original['reasons'] as List) reason['id']]
              : item['reasonIds'] as List,
        for (final (level, id) in extra)
          if (level == urgency) id,
      ];
      if (item['full'] == true) {
        expect(direct.urgency.id, urgency, reason: '$item');
        expect(direct.reasons.map((r) => r.id), reasonIds);
        continue;
      }
      final checkIn = item['checkIn'] as Map?;
      final context = item['context'] as Map;
      final built = evaluateSafetyTriage(
        buildSafetyTriageInput(
          checkIn == null ? null : SafetyCheckIn(checkIn.cast()),
          pregnancyStatus: context['pregnancyStatus'] as String?,
          bleedingDurationDays: context['bleedingDurationDays'] as num?,
        ),
      );
      for (final result in [direct, built]) {
        expect(result.urgency.id, urgency, reason: '$item');
        expect(result.reasons.map((r) => r.id), reasonIds, reason: '$item');
      }
    }
  });

  test('reminder instants', () {
    final data = loadFixtureCases('reminders').single;
    for (final item in data['instants'] as List) {
      expect(
        localDateTimeToInstant(
          item['date'] as String,
          item['time'] as String,
          item['zone'] as String,
        ).toIso8601String(),
        item['out'],
        reason: '$item',
      );
    }
  });

  test('reminder requests', () {
    final data = loadFixtureCases('reminders').single;
    for (final item in data['materialized'] as List) {
      final options = item['options'] as Map;
      expectJsonMatches(
        jsonList(
          materializeReminderRequests(
            [
              for (final plan in item['plans'] as List)
                ReminderPlan.fromJson((plan as Map).cast()),
            ],
            now: DateTime.parse(options['now'] as String),
            horizonDays: options['horizonDays'] as num?,
            limit: options['limit'] as num?,
          ),
        ),
        item['out'],
      );
    }
    for (final item in data['invalid'] as List) {
      final plan = ReminderPlan.fromJson((item['plan'] as Map).cast());
      final error = (item['out'] as Map)['error'];
      String? got;
      try {
        validateReminderPlan(plan);
      } on ReminderPlanError catch (failure) {
        got = failure.message;
      }
      expect(got, error, reason: '${item['plan']}');
    }
  });

  test('reminder preferences', () {
    final data = loadFixtureCases('reminderPreferences').single;
    // Approved difference: the original has no period reminder.
    final original = reminderDefinitions.where((item) => item.id != 'period');
    expect(reminderDefinitions, hasLength(original.length + 1));
    expectJsonMatches(jsonList(original), data['definitions']);
    Map withoutPeriod(ReminderPreferences preferences) {
      final json = preferences.toJson();
      final plans = json['plans']! as List;
      expect(
        plans.where((plan) => plan['id'] == 'settings-period'),
        hasLength(1),
      );
      return {
        ...json,
        'plans': [
          for (final plan in plans)
            if (plan['id'] != 'settings-period') plan,
        ],
      };
    }

    for (final item in data['defaults'] as List) {
      final o = item['options'] as Map;
      expectJsonMatches(
        withoutPeriod(
          defaultReminderPreferences(
            timeZone: o['timeZone'] as String,
            startDate: o['startDate'] as String,
            permission: o['permission'] as String? ?? 'not-requested',
            legacyTime: o['legacyTime'] as String?,
          ),
        ),
        item['out'],
      );
    }
    for (final item in data['parsed'] as List) {
      final o = item['options'] as Map;
      expectJsonMatches(
        withoutPeriod(
          parseReminderPreferences(
            item['raw'] as String?,
            timeZone: o['timeZone'] as String,
            startDate: o['startDate'] as String,
            permission: o['permission'] as String? ?? 'not-requested',
            legacyTime: o['legacyTime'] as String?,
          ),
        ),
        (item['out'] as Map)['ok'],
        path: '${item['raw']}',
      );
    }
  });

  test('date ranges', () {
    final data = loadFixtureCases('dateRange').single;
    final today = data['today'] as String;
    final dates = (data['dates'] as List).cast<String>();
    expectJsonMatches(jsonList(rangePresets), data['presets']);
    for (final item in data['resolved'] as List) {
      final args = item['args'] as Map;
      final custom = args['custom'] as Map?;
      expect(
        resolveRange(
          preset: args['preset'] as String,
          today: today,
          customStart: custom?['start'] as String?,
          customEnd: custom?['end'] as String?,
          earliestEntry: args['earliestEntry'] as String?,
        ).toJson(),
        item['out'],
      );
    }
    for (final item in data['ranges'] as List) {
      final range = DateWindow(
        start: item['range']['start'] as String,
        end: item['range']['end'] as String,
      );
      expect(rangeLengthDays(range), item['length']);
      expect(describeRange(range), item['text']);
      expect(filterDatesByRange(dates, range), item['dates']);
    }
    for (final item in data['iso'] as List) {
      expect(isISODate(item['v']), item['out'], reason: '${item['v']}');
    }
  });

  test('assistant consent and urgency screen', () {
    final data = loadFixtureCases('assistantContext').single;
    for (final item in data['parsed'] as List) {
      expect(
        parseAssistantConsent(item['raw'] as String?).toJson(),
        item['out'],
        reason: '${item['raw']}',
      );
    }
    // The check is wider than the original's on purpose. The messages that now
    // get another answer are listed, and none of them may be let through.
    final corrected = {
      for (final item in loadFixtureCases('assistantSafetyDifferences'))
        item['message']: item['corrected'],
    };
    expect(corrected.values, everyElement(isNotNull));
    for (final item in loadFixtureCases('assistantSafety')) {
      final message = item['message'] as String;
      final result = screenAssistantUrgency(message);
      final original = item['out'] as Map?;
      if (corrected.containsKey(message)) {
        expect(result?.category, corrected[message], reason: message);
        continue;
      }
      expect(result?.category, original?['category'], reason: message);
      if (original == null) continue;
      // Crisis lines were added at the end of the self-harm answer.
      result!.category == 'immediate-danger'
          ? expect(result.response, startsWith(original['response'] as String))
          : expect(result.response, original['response'], reason: message);
    }
  });

  test('taxonomy and content match word for word', () {
    final data = loadFixtureCases('content').single;
    expectJsonMatches({
      'contraceptionMethodLabels': contraceptionMethodLabels,
      'contraceptionRenewalDays': contraceptionRenewalDays,
      'flows': jsonList(flows),
      'symptoms': symptoms,
      'moods': moods,
      'symptomIcons': symptomIcons,
      'moodIcons': moodIcons,
      'discharges': jsonList(discharges),
      'sexOptions': jsonList(sexOptions),
      'symptomSeverities': jsonList(symptomSeverities),
      'symptomImpairments': jsonList(symptomImpairments),
      'pregnancyTestResults': jsonList(pregnancyTestResults),
      'digestionEvents': jsonList(digestionEvents),
      'activityEvents': jsonList(activityEvents),
      'lifestyleEvents': jsonList(lifestyleEvents),
      'trackerGroups': jsonList(trackerGroups),
      'periSymptoms': periSymptoms,
    }, data['taxonomy']);
    expectJsonMatches({
      'articles': jsonList(articles),
      'perimenopauseRelief': jsonList(perimenopauseRelief),
      'perimenopauseSources': jsonList(perimenopauseSources),
      'ttcGuide': jsonList(ttcGuide),
      'ttcSources': jsonList(ttcSources),
      'pregnancyWeeks': pregnancyWeeks,
      'pregnancyChecklists': jsonList(pregnancyChecklists),
      'pregnancyFaqs': jsonList(pregnancyFaqs),
      'pregnancySources': jsonList(pregnancySources),
      'trackerCatalog': jsonList(trackerCatalog),
      'pregnancyWeekDetails': [
        for (var week = -5; week < 55; week++)
          {'week': week, 'out': pregnancyWeekDetail(week).toJson()},
      ],
      'customizations': [
        for (final item in data['customizations'] as List)
          {
            'value': item['value'],
            'out': normalizeTrackerCustomization(item['value']).toJson(),
          },
      ],
    }, {...data}..remove('taxonomy'));
  });
}
