import { it } from 'vitest'
import type { SafetyCheckIn } from '../../src/db/schema'
import { addDays } from '../../src/engine/cycle'
import * as rp from '../../src/engine/reminderPreferences'
import * as r from '../../src/engine/reminders'
import * as s from '../../src/engine/safety'
import * as ac from '../../src/lib/assistantContext'
import { screenAssistantUrgency } from '../../src/lib/assistantSafety'
import * as dr from '../../src/lib/dateRange'
import { LOG_SCENARIOS } from './richLogs'
import { rng } from './scenarios'
import { writeFixture } from './write'

const random = rng(77_777)
const pick = (lo: number, hi: number) => lo + Math.floor(random() * (hi - lo + 1))
const from = <T>(items: readonly T[]): T => items[Math.floor(random() * items.length)]
const attempt = (run: () => unknown) => {
  try {
    return { ok: run() ?? null }
  } catch (error) {
    return { error: (error as Error).message }
  }
}

const SAFETY_KEYS: (keyof SafetyCheckIn)[] = [
  'heavySoakingTwoHoursPlus', 'dizziness', 'lightheadedness', 'chestPain', 'shortnessOfBreath',
  'bleedingBetweenPeriods', 'bleedingAfterMenopause', 'suddenSeverePelvicPain', 'persistentOrRecurringPelvicPain',
  'pregnancyVaginalBleeding', 'pregnancyPelvicPain', 'pregnancyFainting', 'pregnancyShoulderPain', 'thoughtsOfSelfHarm',
]

it('exports safety.ts fixtures', () => {
  const contexts = [
    {}, { pregnancyStatus: 'none' as const }, { pregnancyStatus: 'possible' as const },
    { pregnancyStatus: 'confirmed' as const, bleedingDurationDays: 8 }, { bleedingDurationDays: 7 },
  ]
  const checkIns: (SafetyCheckIn | undefined)[] = [undefined, {}]
  for (const key of SAFETY_KEYS) checkIns.push({ [key]: true }, { [key]: false })
  // Every pair, then random combinations.
  for (const a of SAFETY_KEYS) for (const b of SAFETY_KEYS) if (a < b) checkIns.push({ [a]: true, [b]: true })
  for (let i = 0; i < 300; i++) {
    checkIns.push(Object.fromEntries(SAFETY_KEYS.filter(() => random() < 0.35).map((key) => [key, random() < 0.8])))
  }
  writeFixture('safety', checkIns.flatMap((checkIn) =>
    contexts.map((context) => {
      const input = s.buildSafetyTriageInput(checkIn, context)
      const { urgency, reasons } = s.evaluateSafetyTriage(input)
      return { checkIn: checkIn ?? null, context, input, urgency, reasonIds: reasons.map((x) => x.id) }
    }),
  ).concat(
    // Full text once per rule combination class.
    [
      {}, { mentalHealth: { thoughtsOfSelfHarm: true } },
      { bleeding: { soakedProductsPerHour: 1, consecutiveHours: 2, dizziness: true } },
      { bleeding: { soakedProductsPerHour: 0.99, consecutiveHours: 2, dizziness: true } },
      { bleeding: { soakedProductsPerHour: 3, consecutiveHours: 1.99, dizziness: true } },
      { bleeding: { soakedProductsPerHour: 1, consecutiveHours: 2 } },
      { pregnancy: { status: 'possible' as const, vaginalBleeding: true, fainting: true } },
      { pregnancy: { status: 'possible' as const, vaginalBleeding: true } },
      { pelvicPain: { suddenSevere: true } }, { bleeding: { afterMenopause: true } },
      { bleeding: { betweenPeriods: true, durationDays: 9 } }, { pelvicPain: { persistentOrRecurring: true } },
      { bleeding: { durationDays: 7 } }, { bleeding: { durationDays: 7.5 } },
    ].map((input) => ({ full: true, input, out: s.evaluateSafetyTriage(input) })) as never,
  ))
})

// Africa/Casablanca is left out: Node here bundles tzdata 2026a and the Dart
// package 2026e, which disagree about it. A Dart unit test covers that zone.
const ZONES = [
  'UTC', 'America/New_York', 'America/Chicago', 'Europe/London', 'Europe/Berlin', 'Australia/Lord_Howe',
  'Australia/Sydney', 'Asia/Kolkata', 'Asia/Kathmandu', 'Africa/Nairobi', 'America/Sao_Paulo', 'Pacific/Apia',
  'Asia/Tehran', 'America/St_Johns', 'Pacific/Chatham', 'Africa/Cairo',
]
const KINDS: r.ReminderKind[] = [
  'cycle-estimate', 'period-log', 'pregnancy-week', 'bbt', 'opk', 'pregnancy-test', 'medication', 'contraception-pill',
  'contraception-ring', 'contraception-patch', 'contraception-injection', 'contraception-iud', 'contraception-implant',
  'prenatal-vitamin', 'water', 'sleep', 'weight', 'movement', 'journaling',
]
const hhmm = () => `${String(pick(0, 23)).padStart(2, '0')}:${String(pick(0, 59)).padStart(2, '0')}`

it('exports reminders.ts fixtures', () => {
  const instants = ZONES.flatMap((zone) =>
    [
      // Transition days for the zones above plus ordinary dates.
      '2026-03-08', '2026-11-01', '2026-03-29', '2026-10-25', '2026-04-05', '2026-10-04', '2026-02-15', '2026-03-22',
      '2026-04-24', '2026-10-29', '2026-07-01', '2028-02-29',
    ].flatMap((date) =>
      ['00:00', '00:30', '01:00', '01:30', '02:00', '02:15', '02:30', '02:59', '03:00', '09:00', '23:59'].map((time) => ({
        date, time, zone, out: r.localDateTimeToInstant(date, time, zone).toISOString(),
      })),
    ),
  )
  const recurrence = (day: string): r.ReminderRecurrence => {
    switch (pick(0, 5)) {
      case 0: return { type: 'once', date: addDays(day, pick(-1, 20)) }
      case 1: return { type: 'dates', dates: Array.from({ length: pick(0, 4) }, () => addDays(day, pick(-2, 25))) }
      case 2: return { type: 'daily', startDate: addDays(day, pick(-9, 5)), ...(random() < 0.4 ? { every: pick(1, 4) } : {}), ...(random() < 0.3 ? { endDate: addDays(day, pick(0, 20)) } : {}) }
      case 3: return { type: 'weekdays', weekdays: [pick(1, 7), pick(1, 7)] as r.IsoWeekday[], ...(random() < 0.4 ? { startDate: addDays(day, pick(-3, 5)) } : {}) }
      case 4: return { type: 'interval-days', startDate: addDays(day, pick(-60, 5)), every: pick(1, 12) }
      default: return { type: 'monthly', day: pick(1, 31) }
    }
  }
  const materialized = Array.from({ length: 250 }, () => {
    const day = addDays('2026-01-01', pick(0, 800))
    const now = new Date(`${day}T${hhmm()}:${String(pick(0, 59)).padStart(2, '0')}.${String(pick(0, 999)).padStart(3, '0')}Z`)
    const plans = Array.from({ length: pick(1, 4) }, (_, i): r.ReminderPlan => {
      let plan: r.ReminderPlan = {
        id: from([`settings-${i}`, `B-plan ${i}`, `a_plan${i}`, `Zeta${i}`]),
        kind: from(KINDS), enabled: random() < 0.9, permission: random() < 0.9 ? 'granted' : 'denied',
        localTime: hhmm(), timeZone: from(ZONES), recurrence: recurrence(day),
        ...(random() < 0.6 ? { quietHours: { enabled: random() < 0.8, start: hhmm(), end: hhmm() } } : {}),
        ...(random() < 0.6 ? { preview: { mode: from(['private', 'category'] as const) } } : {}),
        ...(random() < 0.4 ? { route: 'pregnancy' } : {}),
      }
      for (let n = 0; n < 4; n++) {
        const key = `${plan.id}:${addDays(day, pick(-1, 4))}:${plan.localTime}`
        plan = r.updateReminderOccurrence(plan, key, from(['complete', 'miss', 'snooze', 'reset'] as const), now, from([1, 15, 90.5, 5000]))
      }
      return plan
    })
    const options = { now, horizonDays: from([undefined, 0, 7, 14.5, 30]), limit: from([undefined, 0, 5, 500]) }
    return { plans, options: { ...options, now: now.toISOString() }, out: r.materializeReminderRequests(plans, options) }
  })
  const base: r.ReminderPlan = {
    id: 'x', kind: 'water', enabled: true, permission: 'granted', localTime: '09:00', timeZone: 'UTC',
    recurrence: { type: 'daily', startDate: '2026-07-01' },
  }
  const invalid = [
    { localTime: '25:00' }, { localTime: '9:00' }, { timeZone: 'Moon/Sea' }, { id: '  ' },
    { recurrence: { type: 'once', date: '2026-02-30' } }, { recurrence: { type: 'once', date: '2026-2-3' } },
    { recurrence: { type: 'dates', dates: ['2026-01-01', 'x'] } }, { recurrence: { type: 'daily', every: 2 } },
    { recurrence: { type: 'daily', every: 0 } }, { recurrence: { type: 'daily', every: 1.5, startDate: '2026-01-01' } },
    { recurrence: { type: 'weekdays', weekdays: [] } }, { recurrence: { type: 'weekdays', weekdays: [8] } },
    { recurrence: { type: 'interval-days', startDate: '2026-01-01', every: 0 } },
    { recurrence: { type: 'monthly', day: 32 } }, { quietHours: { enabled: true, start: 'noon', end: '07:00' } },
    { quietHours: { enabled: true, start: '22:00', end: '7' } }, { quietHours: { enabled: false, start: 'noon', end: '' } }, {},
  ].map((patch) => {
    const plan = { ...base, ...patch } as r.ReminderPlan
    return { plan, out: attempt(() => r.validateReminderPlan(plan)) }
  })
  writeFixture('reminders', [{ instants, materialized, invalid }])
})

it('exports reminderPreferences.ts fixtures', () => {
  const options = { timeZone: 'America/Chicago', startDate: '2026-07-26' }
  const optionSets = [options, { ...options, legacyTime: '08:45' }, { ...options, legacyTime: '8:45' }, { ...options, permission: 'granted' as const }]
  const edited = rp.withReminderPermission(
    rp.withReminderGlobals(rp.updateReminderPlan(rp.defaultReminderPreferences(options), 'bbt', { enabled: true, localTime: '06:35' }), {
      privatePreviews: false, quietHours: { start: '21:30' },
    }),
    'granted',
  )
  const raws = [
    undefined, '', '{bad json', '[]', '"text"', '5', '{}', '{"plans":{}}', '{"plans":[null,{"id":"settings-opk","enabled":"yes"}]}',
    '{"privatePreviews":false,"quietHours":{"enabled":false,"start":"noon","end":"06:15"},"plans":[{"id":"settings-cycle","enabled":true,"localTime":"29:99","permission":"mystery"},{"id":"other","enabled":true}]}',
    '{"plans":[{"id":"settings-bbt","enabled":true,"localTime":"05:55","permission":"denied","timeZone":"Asia/Tokyo","occurrenceRecords":{"k":{"state":"completed","changedAt":"2026-07-01T00:00:00.000Z"}}}]}',
    rp.serializeReminderPreferences(edited),
  ]
  writeFixture('reminderPreferences', [
    {
      definitions: rp.REMINDER_DEFINITIONS,
      defaults: optionSets.map((o) => ({ options: o, out: rp.defaultReminderPreferences(o) })),
      parsed: raws.flatMap((raw) => optionSets.map((o) => ({ raw: raw ?? null, options: o, out: attempt(() => rp.parseReminderPreferences(raw, o)) }))),
      edited, editedJson: rp.serializeReminderPreferences(edited),
    },
  ])
})

it('exports dateRange.ts fixtures', () => {
  const today = '2028-03-01'
  const dates = Array.from({ length: 60 }, () => addDays(today, pick(-900, 60)))
  const resolved = dr.RANGE_PRESETS.flatMap(({ id: preset }) =>
    [{}, { earliestEntry: '2026-01-09' }, { earliestEntry: '2029-01-01' }, { earliestEntry: null }, { earliestEntry: 'junk' },
      { custom: { start: 'nope' } }, { custom: { start: '2027-05-01', end: '2027-03-01' } }, { custom: { end: '2030-01-01' } }]
      .map((extra) => ({ args: { preset, today, ...extra }, out: dr.resolveRange({ preset, today, ...extra }) })),
  )
  const ranges = Array.from({ length: 120 }, () => {
    const range = dr.normalizeRange(from(dates), from(dates), today)
    return { range, length: dr.rangeLengthDays(range), text: dr.describeRange(range), dates: dr.filterDatesByRange(dates, range) }
  })
  writeFixture('dateRange', [{ today, dates, presets: dr.RANGE_PRESETS, resolved, ranges,
    iso: ['2026-01-01', '2026-13-45', '2026-1-1', '', 'x'].map((v) => ({ v, out: dr.isISODate(v) })) }])
})

it('exports assistantContext.ts fixtures', () => {
  const consents = Array.from({ length: 16 }, (_, bits) => ({
    cycle: !!(bits & 1), symptoms: !!(bits & 2), fertility: !!(bits & 4), notes: !!(bits & 8),
  }))
  writeFixture('assistantContext', [
    {
      cases: LOG_SCENARIOS.map((sc, index) => {
        const goal = from(['cycle', 'ttc', 'pregnancy', 'peri'] as const)
        const consent = consents[index % 16]
        const { logs, periodStarts, ovulations, today, baselineCycleLength } = sc
        return { goal, consent, out: ac.buildApprovedAssistantContext({ logs, periodStarts, ovulations, today, baselineCycleLength, goal, pregnancyLMP: '2026-06-10' }, consent) }
      }),
      parsed: [undefined, '', '{broken', '[]', '5', '{"cycle":true,"notes":"yes"}', '{"fertility":true,"symptoms":1}'].map((raw) => ({
        raw: raw ?? null, out: ac.parseAssistantConsent(raw),
      })),
      nullParse: attempt(() => ac.parseAssistantConsent('null')),
    },
  ])
})

it('exports assistantSafety.ts fixtures', () => {
  const messages = [
    'I want to kill myself', 'I am pregnant and bleeding', 'positive pregnancy test and severe one-sided pain', 'I have chest pain',
    'I am soaking a pad every hour', 'Why can cramps happen?', 'What does spotting sometimes mean?', 'suicidal', 'SUICIDAL thoughts',
    'I can’t breathe', "I can't breathe", 'cant breathe', 'cannot breathe', 'soaked through a tampon in 60 minutes', 'soaked pads every hour',
    'missed period and sharp cramps', 'missed periods with sharp pain', 'pregnancy pain is unbearable', 'pregnant with one sided pain',
    'unpregnant bleeding', 'my pregnancy\nbleeding', 'severe headache then a lot of words that go on and on and on pain while pregnant',
    'end my lifestyle', 'fainted', 'I passed out', 'worst\ncramp pregnant', 'spotting while pregnant', 'bleeds pregnant', '', 'İ want to die',
    'pregnant, pain is one-sided', 'pain one-sidedness pregnant', 'soak the pad for an hour', 'soaks a pad an hour',
  ]
  const words = ['pregnant', 'missed period', 'bleeding', 'spotting', 'severe', 'sharp', 'one-sided', 'pain', 'cramp', 'cramps', 'soaking', 'pad', 'tampon', 'hour', 'and', 'very', 'chest pain', 'fainted', 'die', 'want to', 'the', '\n']
  for (let i = 0; i < 400; i++) messages.push(Array.from({ length: pick(2, 9) }, () => from(words)).join(' '))
  writeFixture('assistantSafety', messages.map((message) => ({ message, out: screenAssistantUrgency(message) })))
})
