import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/domain/assistant_context.dart';
import 'package:selenya/domain/assistant_safety.dart';
import 'package:selenya/domain/content/perimenopause_relief.dart';
import 'package:selenya/domain/content/pregnancy_guide.dart';
import 'package:selenya/domain/content/tracker_catalog.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/date_range.dart';
import 'package:selenya/domain/dates.dart';
import 'package:selenya/domain/engine/cycle.dart';
import 'package:selenya/domain/engine/prediction_context.dart';
import 'package:selenya/domain/engine/reminder_preferences.dart';
import 'package:selenya/domain/engine/reminders.dart';
import 'package:selenya/domain/engine/safety.dart';
import 'package:selenya/domain/health_profile.dart';
import 'package:selenya/domain/js_text.dart';
import 'package:selenya/domain/taxonomy.dart';

/// Ports of predictionContext, safety, reminders, reminderPreferences,
/// dateRange, assistantContext, assistantSafety, taxonomy, schema (pure part)
/// and healthContent tests.
void main() {
  group('prediction context', () {
    const raw = Prediction(
      nextPeriodStart: '2026-08-20',
      ovulationDate: '2026-08-06',
      fertileWindow: DateWindow(start: '2026-08-01', end: '2026-08-06'),
      uncertaintyDays: 2,
      cycleDay: 12,
      averageCycleLength: 28,
      source: PredictionSource.basic,
    );
    PersonalizedPrediction apply(JsonMap patch) => applyPredictionContext(
      raw,
      normalizeHealthProfile(patch, '2026-07-26T12:00:00.000Z'),
    );
    Iterable<String> codes(PersonalizedPrediction p) =>
        p.reasons.map((reason) => reason.code);

    test('pregnancy suppresses every forecast', () {
      final result = apply({
        'primaryGoal': 'pregnancy',
        'goals': ['pregnancy'],
      });
      expect((result.periodForecast, result.ovulationForecast), (false, false));
      expect(result.prediction.nextPeriodStart, isNull);
      expect(result.prediction.ovulationDate, isNull);
      expect(result.prediction.fertileWindow, isNull);
      expect(result.prediction.cycleDay, isNull);
      expect(result.evidenceMode, PredictionEvidenceMode.suppressed);
      expect(codes(result), contains('pregnancy'));
    });
    test('hormonal contraception hides ovulation, keeps periods', () {
      final result = apply({
        'reproductive': {'contraception': 'combined-pill-patch-ring'},
      });
      expect((result.periodForecast, result.ovulationForecast), (true, false));
      expect(result.prediction.nextPeriodStart, raw.nextPeriodStart);
      expect(result.prediction.fertileWindow, isNull);
      expect(codes(result), contains('hormonal-contraception'));
    });
    test('kept pregnancy dating history is not the active mode', () {
      final result = apply({
        'primaryGoal': 'cycle',
        'goals': ['cycle', 'pregnancy'],
        'reproductive': {
          'contraception': 'none',
          'pregnancyDating': {'method': 'clinician-edd'},
        },
      });
      expect(result.periodForecast, isTrue);
      expect(codes(result), isNot(contains('pregnancy')));
    });
    test('nonhormonal methods do not suppress', () {
      final result = apply({
        'reproductive': {'contraception': 'copper-iud'},
      });
      expect(result.prediction.ovulationDate, raw.ovulationDate);
      expect(isHormonalContraception('copper-iud'), isFalse);
      expect(isHormonalContraception('hormonal-iud'), isTrue);
    });
    test('uncertainty widens for irregular, PCOS and perimenopause', () {
      final bands = [
        apply({
          'cycle': {'regularity': 'irregular'},
        }),
        apply({
          'conditions': ['pcos'],
        }),
        apply({
          'primaryGoal': 'peri',
          'goals': ['peri'],
        }),
      ].map((result) => result.prediction.uncertaintyDays).toList();
      expect(bands, [6, 7, 8]);
    });
    test('signals support but never confirm', () {
      final result = applyPredictionContext(
        raw,
        createDefaultHealthProfile('2026-07-26T12:00:00.000Z'),
        completedCycles: 5,
        bbtShiftEstimateCount: 1,
        positiveOpkThisCycle: true,
      );
      expect(
        result.evidenceMode,
        PredictionEvidenceMode.cycleHistoryPlusSignals,
      );
      expect(
        result.reasons.firstWhere((r) => r.code == 'bbt-retrospective').message,
        contains('does not confirm'),
      );
    });
    test('timing waits until the upper bound is passed', () {
      PeriodTimingStatus at(String today) =>
          periodTimingStatus(today, '2026-08-20', 3);
      expect(at('2026-08-21').state, PeriodTimingState.withinWindow);
      expect(at('2026-08-23').state, PeriodTimingState.withinWindow);
      final beyond = at('2026-08-24');
      expect(beyond.state, PeriodTimingState.beyondWindow);
      expect((beyond.upperBound, beyond.daysBeyondWindow), ('2026-08-23', 1));
    });
  });

  group('safety', () {
    test('no match is not reassuring', () {
      final result = evaluateSafetyTriage(const SafetyTriageInput());
      expect(result.urgency, SafetyUrgency.none);
      expect(result.reasons, isEmpty);
      expect(result.sourceIds, isEmpty);
      expect(result.caveat, contains('no match does not mean'));
    });
    test('keeps only the highest matched urgency', () {
      final result = evaluateSafetyTriage(
        const SafetyTriageInput(
          thoughtsOfSelfHarm: true,
          soakedProductsPerHour: 2,
          consecutiveHours: 3,
          dizziness: true,
          betweenPeriods: true,
          persistentPelvicPain: true,
        ),
      );
      expect(result.urgency, SafetyUrgency.emergency);
      expect(result.reasons.map((reason) => reason.id), [
        'self-harm-thoughts',
        'very-heavy-bleeding-with-systemic-symptoms',
      ]);
    });
    test('deduplicates sources and applies thresholds exactly', () {
      final result = evaluateSafetyTriage(
        const SafetyTriageInput(betweenPeriods: true, durationDays: 9),
      );
      expect(result.reasons, hasLength(2));
      expect(result.sourceIds, ['ACOG_ABNORMAL_UTERINE_BLEEDING']);
      expect(
        evaluateSafetyTriage(const SafetyTriageInput(durationDays: 7)).urgency,
        SafetyUrgency.none,
      );
    });
    test('never emits diagnostic wording', () {
      for (final input in const [
        SafetyTriageInput(),
        SafetyTriageInput(thoughtsOfSelfHarm: true),
        SafetyTriageInput(
          pregnancyStatus: 'possible',
          pregnancyVaginalBleeding: true,
          pregnancyShoulderPain: true,
        ),
        SafetyTriageInput(
          soakedProductsPerHour: 1,
          consecutiveHours: 2,
          chestPain: true,
        ),
      ]) {
        final text = '${evaluateSafetyTriage(input).toJson()}'.toLowerCase();
        expect(text, isNot(contains('you have')));
        expect(text, isNot(contains('diagnosis:')));
        expect(text, isNot(contains('ectopic pregnancy')));
      }
    });
    test('check-in adapter maps soaking to both thresholds', () {
      final soaking = buildSafetyTriageInput(
        const SafetyCheckIn({'heavySoakingTwoHoursPlus': true}),
      );
      expect((soaking.soakedProductsPerHour, soaking.consecutiveHours), (1, 2));
      expect(evaluateSafetyTriage(soaking).urgency, SafetyUrgency.sameDay);
      final dizzy = buildSafetyTriageInput(
        const SafetyCheckIn({'dizziness': true}),
      );
      expect(dizzy.soakedProductsPerHour, isNull);
      expect(evaluateSafetyTriage(dizzy).urgency, SafetyUrgency.none);
      final empty = buildSafetyTriageInput(null, pregnancyStatus: 'confirmed');
      expect(empty.pregnancyStatus, 'confirmed');
      expect(evaluateSafetyTriage(empty).urgency, SafetyUrgency.none);
    });
  });

  group('reminders', () {
    ReminderPlan plan({
      String id = 'daily-check-in',
      String kind = 'journaling',
      String permission = 'granted',
      bool enabled = true,
      String localTime = '09:00',
      String? previewMode,
      ReminderRecurrence recurrence = const ReminderRecurrence(
        type: 'daily',
        startDate: '2026-07-01',
      ),
    }) => ReminderPlan(
      id: id,
      kind: kind,
      enabled: enabled,
      permission: permission,
      localTime: localTime,
      timeZone: 'UTC',
      recurrence: recurrence,
      previewMode: previewMode,
    );
    DateTime at(String iso) => DateTime.parse(iso);
    const once = ReminderRecurrence(type: 'once', date: '2026-07-27');

    test('materializes only enabled, permitted plans in order', () {
      final requests = materializeReminderRequests(
        [
          plan(),
          plan(id: 'denied', permission: 'denied', localTime: '08:00'),
          plan(id: 'disabled', enabled: false, localTime: '07:00'),
          plan(
            id: 'one-time',
            kind: 'weight',
            localTime: '08:30',
            recurrence: once,
          ),
        ],
        now: at('2026-07-26T12:00:00.000Z'),
        horizonDays: 2,
      );
      expect(requests.map((r) => (r.reminderId, r.fireAt)), [
        ('one-time', '2026-07-27T08:30:00.000Z'),
        ('daily-check-in', '2026-07-27T09:00:00.000Z'),
        ('daily-check-in', '2026-07-28T09:00:00.000Z'),
      ]);
    });
    test('handles DST and a skipped wall time', () {
      String instant(String date, String time) =>
          jsIsoString(localDateTimeToInstant(date, time, 'America/New_York'));
      expect(instant('2026-03-07', '09:00'), '2026-03-07T14:00:00.000Z');
      expect(instant('2026-03-09', '09:00'), '2026-03-09T13:00:00.000Z');
      expect(instant('2026-03-08', '02:30'), '2026-03-08T07:00:00.000Z');
    });
    test('knows Morocco moved to UTC+0 on 2026-09-20', () {
      // tzdata 2026c and later; left out of the TypeScript fixtures because
      // the Node version that made them still had the old rule.
      String instant(String date) => jsIsoString(
        localDateTimeToInstant(date, '09:00', 'Africa/Casablanca'),
      );
      expect(instant('2026-07-01'), '2026-07-01T08:00:00.000Z');
      expect(instant('2026-11-05'), '2026-11-05T09:00:00.000Z');
    });
    test('tracks complete, snooze, reset and missed without mutation', () {
      final original = plan(recurrence: once);
      const key = 'daily-check-in:2026-07-27:09:00';
      final completed = updateReminderOccurrence(
        original,
        key,
        ReminderAction.complete,
        at('2026-07-27T09:05:00.000Z'),
      );
      expect(original.occurrenceRecords, isNull);
      expect(
        materializeReminderRequests(
          [completed],
          now: at('2026-07-26T00:00:00.000Z'),
          horizonDays: 2,
        ),
        isEmpty,
      );
      final snoozed = updateReminderOccurrence(
        original,
        key,
        ReminderAction.snooze,
        at('2026-07-27T08:55:00.000Z'),
        30,
      );
      final request = materializeReminderRequests(
        [snoozed],
        now: at('2026-07-27T09:00:00.000Z'),
        horizonDays: 1,
      ).single;
      expect(
        (request.state, request.fireAt),
        ('snoozed', '2026-07-27T09:25:00.000Z'),
      );
      expect(
        updateReminderOccurrence(
          snoozed,
          key,
          ReminderAction.reset,
          DateTime.now(),
        ).occurrenceRecords,
        isEmpty,
      );
      expect(
        reminderOccurrenceStatus(
          original,
          key,
          at('2026-07-27T09:00:00.000Z'),
          at('2026-07-27T11:01:00.000Z'),
        ).state,
        'missed',
      );
    });
    test('category text never reveals health details', () {
      const kinds = [
        'cycle-estimate', 'period-log', 'pregnancy-week', 'bbt', 'opk', //
        'pregnancy-test', 'medication', 'contraception-pill', 'water',
        'contraception-ring', 'contraception-patch', 'contraception-injection',
        'contraception-iud', 'contraception-implant', 'prenatal-vitamin',
        'sleep', 'weight', 'movement', 'journaling',
      ];
      final requests = materializeReminderRequests(
        [
          for (final kind in kinds)
            plan(
              id: kind,
              kind: kind,
              previewMode: 'category',
              recurrence: once,
            ),
        ],
        now: at('2026-07-26T00:00:00.000Z'),
        horizonDays: 2,
        limit: 128,
      );
      expect(requests, hasLength(kinds.length));
      final revealing = RegExp(
        'fertile|safe sex|contraception|pregnan(t|cy)|period|ovulat|positive|negative|late',
      );
      for (final request in requests) {
        expect(request.body.toLowerCase(), isNot(matches(revealing)));
        expect(request.body, isNot(contains(request.kind)));
      }
    });
    test('ids are unique, stable and capped', () {
      List<MaterializedReminderRequest> run() => materializeReminderRequests(
        [
          plan(
            id: 'estimated-days',
            kind: 'cycle-estimate',
            recurrence: const ReminderRecurrence(
              type: 'dates',
              dates: ['2026-07-27', '2026-07-30'],
            ),
          ),
          plan(
            id: 'monthly',
            recurrence: const ReminderRecurrence(type: 'monthly', day: 1),
          ),
        ],
        now: at('2026-07-26T00:00:00.000Z'),
        horizonDays: 40,
        limit: 2,
      );
      final ids = run().map((request) => request.id).toList();
      expect(ids.toSet(), hasLength(2));
      expect(run().map((request) => request.id), ids);
    });
  });

  group('reminder preferences', () {
    ReminderPreferences parse(String? raw) => parseReminderPreferences(
      raw,
      timeZone: 'America/Chicago',
      startDate: '2026-07-26',
    );
    test('edits survive a round trip', () {
      var preferences = parse(null);
      // The seven of the original and the period reminder.
      expect(preferences.plans, hasLength(8));
      preferences = updateReminderPlan(
        preferences,
        'bbt',
        enabled: true,
        localTime: '06:35',
      );
      preferences = withReminderGlobals(
        preferences,
        privatePreviews: false,
        quietHours: preferences.quietHours.copyWith(
          start: '21:30',
          end: '08:00',
        ),
      );
      preferences = withReminderPermission(preferences, 'granted');
      final restored = parse(serializeReminderPreferences(preferences));
      final bbt = restored.plan('bbt');
      expect(
        (bbt.enabled, bbt.localTime, bbt.permission),
        (true, '06:35', 'granted'),
      );
      expect(restored.plans.map((p) => p.previewMode).toSet(), {'category'});
      expect(restored.plans.map((p) => p.quietHours?.start).toSet(), {'21:30'});
    });

    // The old app never listens for these taps, so they did nothing.
    group('notification actions', () {
      final granted = withReminderPermission(
        updateReminderPlan(parse(null), 'cycle', enabled: true),
        'granted',
      );
      final now = DateTime.parse('2026-07-27T01:31:00.000Z');
      final due = materializeReminderRequests(
        granted.plans,
        now: DateTime.parse('2026-07-27T01:00:00.000Z'),
        horizonDays: 1,
      ).first;
      List<MaterializedReminderRequest> after(ReminderAction action) {
        final stored = serializeReminderPreferences(
          applyReminderAction(
            granted,
            reminderId: due.reminderId,
            occurrenceKey: due.occurrenceKey,
            action: action,
            now: now,
          ),
        );
        return materializeReminderRequests(
          parse(stored).plans,
          now: now,
          horizonDays: 1,
        ).where((r) => r.occurrenceKey == due.occurrenceKey).toList();
      }

      test('complete is stored and stops that occurrence', () {
        expect(due.fireAt, '2026-07-27T01:30:00.000Z');
        expect(after(ReminderAction.complete), isEmpty);
      });
      test('snooze is stored and fires again 15 minutes later', () {
        final again = after(ReminderAction.snooze).single;
        expect(
          (again.state, again.fireAt),
          ('snoozed', '2026-07-27T01:46:00.000Z'),
        );
      });
      test('an unknown reminder leaves settings unchanged', () {
        expect(
          applyReminderAction(
            granted,
            reminderId: 'gone',
            occurrenceKey: 'gone:x',
            action: ReminderAction.complete,
            now: now,
          ).toJson(),
          granted.toJson(),
        );
      });
    });
  });

  test('date ranges state their own window', () {
    const today = '2026-07-26';
    expect(
      rangeLengthDays(resolveRange(preset: 'last-30-days', today: today)),
      30,
    );
    expect(normalizeRange('2027-01-01', '2027-02-01', today).toJson(), {
      'start': today,
      'end': today,
    });
    expect(
      describeRange(const DateWindow(start: '2026-01-03', end: today)),
      'Jan 3 – Jul 26, 2026 (205 days)',
    );
    expect(
      describeRange(const DateWindow(start: today, end: today)),
      contains('1 day'),
    );
  });

  test('display dates', () {
    expect(isoDateOf(DateTime(2026, 3, 8, 23, 59)), '2026-03-08');
    expect(formatShort('2026-07-26', 'en_US'), 'Jul 26');
    expect(formatLong('2026-07-26', 'en_US'), 'Sunday, July 26');
    expect(monthLabel(2026, 7, 'en_US'), 'July 2026');
  });

  group('assistant consent', () {
    final source = AssistantContextSource(
      today: '2026-07-26',
      goal: 'ttc',
      pregnancyLMP: '2026-06-10',
      periodStarts: const ['2026-05-01', '2026-05-29', '2026-06-27'],
      prediction: predict(
        const EngineInput(
          periodStarts: ['2026-05-01', '2026-05-29', '2026-06-27'],
          ovulations: ['2026-06-13'],
          today: '2026-07-26',
        ),
      ),
      logs: [
        DailyLog({
          'date': '2026-07-20',
          'symptoms': ['cramps'],
          'moods': ['calm'],
          'notes': 'private free text',
          'bbt': 3670,
          'opk': 'positive',
          'sex': 'unprotected',
        }),
      ],
    );
    test('nothing is shared when every category is off', () {
      expect(
        buildApprovedAssistantContext(source, AssistantConsent.none),
        isEmpty,
      );
    });
    test('only the selected category is shared', () {
      final context = buildApprovedAssistantContext(
        source,
        const AssistantConsent(symptoms: true),
      );
      expect(context.keys, ['asOf', 'sharedCategories', 'symptoms']);
      expect(context['symptoms'], [
        {
          'date': '2026-07-20',
          'symptoms': ['cramps'],
          'moods': ['calm'],
        },
      ]);
    });
    test('pregnancy timing stays out unless in pregnancy mode', () {
      final context = buildApprovedAssistantContext(
        source,
        const AssistantConsent(fertility: true),
      );
      expect(
        context['fertilityAndPregnancy'] as Map,
        isNot(contains('pregnancyLMP')),
      );
    });
    test('malformed consent is no consent', () {
      for (final raw in ['{broken', 'null', '[]']) {
        expect(parseAssistantConsent(raw).any, isFalse);
      }
      expect(parseAssistantConsent('{"cycle":true,"notes":"yes"}').toJson(), {
        'cycle': true,
        'symptoms': false,
        'fertility': false,
        'notes': false,
      });
    });
  });

  test('urgency screen intercepts before a provider call', () {
    const cases = {
      'I want to kill myself': 'immediate-danger',
      'I am pregnant and bleeding': 'urgent-pregnancy',
      'positive pregnancy test and severe one-sided pain': 'urgent-pregnancy',
      'I have chest pain': 'urgent-physical',
      'I am soaking a pad every hour': 'urgent-physical',
      'Why can cramps happen?': null,
      'What does spotting sometimes mean?': null,
      'How do I explain cycle variation to my clinician?': null,
    };
    for (final MapEntry(key: message, value: category) in cases.entries) {
      expect(screenAssistantUrgency(message)?.category, category);
    }
  });

  group('profile and log records', () {
    const now = '2026-07-26T12:00:00.000Z';
    test('old partial records merge with defaults', () {
      final profile = normalizeHealthProfile({
        'primaryGoal': 'ttc',
        'goals': ['cycle'],
        'displayName': 'Sam',
        'cycle': {'regularity': 'irregular', 'typicalCycleLength': 34},
      }, now);
      expect(profile.goals, ['ttc', 'cycle']);
      expect(profile.cycle.regularity, 'irregular');
      expect(profile.cycle.dateConfidence, 'unknown');
      expect(profile.cycle.baselineSymptoms, isEmpty);
      expect(profile.wellbeing.activityLevel, 'unknown');
      expect(profile.privacy.ageBand, 'unknown');
    });
    test('an edit keeps untouched sections and creation time', () {
      final first = normalizeHealthProfile({
        'conditions': ['pcos'],
        'cycle': {'typicalCycleLength': 34},
      }, now);
      final merged = mergeHealthProfile(first, {
        'cycle': {'regularity': 'regular'},
      }, '2026-08-01T00:00:00.000Z');
      expect(merged.conditions, ['pcos']);
      expect(merged.cycle.typicalCycleLength, 34);
      expect(merged.cycle.regularity, 'regular');
      expect(merged.createdAt, now);
      expect(merged.updatedAt, '2026-08-01T00:00:00.000Z');
    });
    test('intimacy compatibility and coverage', () {
      expect(
        normalizeDailyLog(DailyLog({'date': '2026-07-26', 'sex': 'protected'}))
            .intimacyEvents,
        ['protected'],
      );
      expect(dailyLogHasEntry(DailyLog.empty('2026-07-26')), isFalse);
      for (final fields in <JsonMap>[
        {'checkInComplete': true},
        {
          'symptomRatings': {
            'Cramps': {'severity': 'moderate'},
          },
        },
        {'pregnancyTest': 'negative'},
        {
          'digestion': ['bloating'],
        },
        {
          'activities': ['walking'],
        },
        {
          'lifestyle': ['travel'],
        },
      ]) {
        expect(
          dailyLogHasEntry(DailyLog({'date': '2026-07-26', ...fields})),
          isTrue,
        );
      }
    });
  });

  group('content', () {
    test('taxonomy covers the extended observations', () {
      expect(
        discharges.map((item) => item.id),
        containsAll(['none', 'unusual', 'clumpy-white', 'gray']),
      );
      expect(sexOptions, hasLength(12));
      expect(symptomSeverities, hasLength(3));
      expect(pregnancyTestResults.map((item) => item.id), [
        'not-taken',
        'positive',
        'negative',
        'faint',
      ]);
      expect(symptomIcons.keys, symptoms);
      expect(moodIcons.keys, moods);
    });
    test('pregnancy weeks are bounded and checklist ids unique', () {
      expect(pregnancyWeekDetail(-4).week, 0);
      expect(pregnancyWeekDetail(14).trimester, 2);
      expect(pregnancyWeekDetail(28).trimester, 3);
      expect(pregnancyWeekDetail(50).week, 42);
      final ids = [
        for (final group in pregnancyChecklists)
          for (final item in group.items) item.id,
      ];
      expect(ids.toSet(), hasLength(ids.length));
    });
    test('tracker order keeps known ids and appends new sections', () {
      final custom = normalizeTrackerCustomization({
        'order': ['notes', 'flow', 'unknown'],
        'hidden': ['mood', 'unknown'],
      });
      expect(custom.order.take(2), ['notes', 'flow']);
      expect(custom.order, hasLength(trackerCatalog.length));
      expect(custom.hidden, ['mood']);
      expect(normalizeTrackerCustomization('bad').order, defaultTrackerOrder);
    });
    test('relief covers every domain once', () {
      expect(perimenopauseRelief.map((item) => item.domain).toSet(), {
        'temperature',
        'sleep',
        'thinking',
        'mood',
        'body',
        'cycle',
      });
    });
  });
}
