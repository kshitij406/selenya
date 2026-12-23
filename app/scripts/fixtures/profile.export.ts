import { it, vi } from 'vitest'
import {
  activeContraceptionRegimen,
  clearHealthImportProvenance,
  createDefaultHealthProfile,
  dailyLogHasEntry,
  db,
  getContraceptionRegimens,
  getHealthProfile,
  getOvulations,
  getPeriodStarts,
  normalizeDailyLog,
  normalizeHealthProfile,
  type ContraceptionMethod,
  type ContraceptionRegimenEntry,
  type HealthProfile,
} from '../../src/db/schema'
import { addDays, predict } from '../../src/engine/cycle'
import * as pc from '../../src/engine/predictionContext'
import { gestation } from '../../src/engine/pregnancy'
import * as pd from '../../src/engine/pregnancyDating'
import { LOG_SCENARIOS } from './richLogs'
import { rng } from './scenarios'
import { writeFixture } from './write'

const NOW = '2026-07-26T12:00:00.000Z'
const random = rng(424_242)
const from = <T>(items: readonly T[]): T => items[Math.floor(random() * items.length)]
const maybe = <T>(p: number, value: () => T): T | undefined => (random() < p ? value() : undefined)

const METHODS: ContraceptionMethod[] = [
  'none', 'combined-pill-patch-ring', 'progestin-only-pill', 'injection', 'implant', 'hormonal-iud',
  'copper-iud', 'barrier', 'sterilization', 'other', 'unknown', 'prefer-not-to-say',
]

function randomPatch() {
  return JSON.parse(
    JSON.stringify({
      displayName: maybe(0.3, () => 'Sam'),
      birthYear: maybe(0.3, () => 1990),
      goals: maybe(0.8, () => from([['cycle'], ['ttc', 'ttc', 'cycle'], ['pregnancy'], ['peri', 'cycle'], []])),
      primaryGoal: maybe(0.7, () => from(['cycle', 'ttc', 'pregnancy', 'peri'])),
      conditions: maybe(0.6, () => from([['pcos'], ['perimenopause'], ['pcos', 'perimenopause'], ['custom-thing'], []])),
      createdAt: maybe(0.5, () => '2025-01-01T00:00:00.000Z'),
      updatedAt: maybe(0.5, () => '2025-02-01T00:00:00.000Z'),
      futureField: maybe(0.2, () => ({ keep: true })),
      cycle: maybe(0.8, () => ({
        regularity: maybe(0.7, () => from(['regular', 'irregular', 'unsure'])),
        typicalCycleLength: maybe(0.5, () => from([21, 28, 34.5])),
        abnormalities: maybe(0.5, () => from([['Unpredictable-Cycles'], ['missed-periods'], ['heavy'], []])),
        baselineSymptoms: maybe(0.3, () => ['Cramps']),
        extra: maybe(0.2, () => 'keep'),
      })),
      reproductive: maybe(0.8, () => ({ contraception: maybe(0.9, () => from(METHODS)), pregnancyLmp: maybe(0.2, () => '2026-05-01') })),
      wellbeing: maybe(0.3, () => ({ sleepGoals: maybe(0.5, () => ['x']), activityLevel: 'very-active' })),
      biometrics: maybe(0.3, () => ({ heightCm: 170 })),
      permissions: maybe(0.3, () => ({ notifications: 'granted' })),
      privacy: maybe(0.3, () => ({ ageBand: 'adult', minimumAgeConfirmed: true })),
    }),
  )
}

it('exports health-profile fixtures', async () => {
  const patches = [{}, ...Array.from({ length: 300 }, randomPatch)]
  const legacy: Record<string, string>[] = [
    {},
    { goal: 'ttc', cycleLength: '31', birthYear: '1991' },
    { goal: 'pregnancy', pregnancyLMP: '2026-05-01' },
    { goal: 'nonsense', cycleLength: 'abc', birthYear: '' },
    { goal: 'peri', cycleLength: ' 29.5 ' },
  ]
  const fromLegacy = []
  vi.useFakeTimers({ now: new Date(NOW), toFake: ['Date'] })
  for (const settings of legacy) {
    vi.spyOn(db.healthProfiles, 'get').mockResolvedValue(undefined)
    vi.spyOn(db.settings, 'toArray').mockResolvedValue(Object.entries(settings).map(([key, value]) => ({ key, value })))
    fromLegacy.push({ settings, out: await getHealthProfile() })
  }
  vi.useRealTimers()
  writeFixture('healthProfile', [
    {
      now: NOW,
      defaults: createDefaultHealthProfile(NOW),
      normalize: patches.map((patch) => ({ patch, out: normalizeHealthProfile(patch, NOW) })),
      fromLegacy,
    },
  ])
})

it('exports predictionContext.ts fixtures', () => {
  const cases = LOG_SCENARIOS.map(({ periodStarts, ovulations, today, baselineCycleLength }) => {
    const raw = predict({ periodStarts, ovulations, today }, { baselineCycleLength })
    const profile: HealthProfile = normalizeHealthProfile(randomPatch(), NOW)
    const evidence = JSON.parse(
      JSON.stringify({
        completedCycles: maybe(0.7, () => Math.max(0, periodStarts.length - 1)),
        bbtShiftEstimateCount: maybe(0.6, () => ovulations.length),
        positiveOpkThisCycle: maybe(0.6, () => random() < 0.5),
      }),
    )
    const timings = [-20, -3, -2, 0, 2, 3, 9].map((n) => {
      const anchor = random() < 0.1 ? null : addDays(today, -n)
      const band = from([0, 2, 2.9, -1])
      return { today, anchor, band, out: pc.periodTimingStatus(today, anchor, band) }
    })
    return { raw, profile, evidence, out: pc.applyPredictionContext(raw, profile, evidence), timings }
  })
  writeFixture('predictionContext', [
    { cases, hormonal: METHODS.map((m) => ({ m, out: pc.isHormonalContraception(m) })) },
  ])
})

it('exports pregnancy fixtures', () => {
  const methods = ['clinician-edd', 'lmp', 'conception', 'ivf-day-3', 'ivf-day-5'] as const
  const today = '2028-03-01'
  const cases = Array.from({ length: 300 }, () => {
    const input = {
      method: from(methods),
      date: addDays(today, Math.floor(random() * 700) - 350),
      ...(random() < 0.4 ? { clinicianConfirmed: random() < 0.7 } : {}),
    }
    return { input, today, dating: pd.resolvePregnancyDating(input), timeline: pd.pregnancyTimeline(input, today) }
  })
  const selections = Array.from({ length: 200 }, () => {
    const inputs = Array.from({ length: Math.floor(random() * 5) }, () => ({
      method: from(methods),
      date: addDays(today, -Math.floor(random() * 200)),
      ...(random() < 0.4 ? { clinicianConfirmed: true } : {}),
    }))
    return { inputs, out: pd.selectPregnancyDating(inputs) }
  })
  const gestations = Array.from({ length: 330 }, (_, i) => {
    const lmp = addDays(today, -(i - 10))
    return { lmp, today, out: gestation(lmp, today) }
  })
  writeFixture('pregnancy', [{ cases, selections, gestations }])
})

it('exports schema.ts log helpers', async () => {
  const perScenario = []
  for (const { logs } of LOG_SCENARIOS) {
    vi.spyOn(db.dailyLogs, 'toArray').mockResolvedValue(logs)
    perScenario.push({
      periodStarts: await getPeriodStarts(),
      ovulations: await getOvulations(),
      hasEntry: logs.map((log) => dailyLogHasEntry(log)),
      normalized: logs.map((log) => normalizeDailyLog(log).intimacyEvents ?? null),
    })
  }
  const provenance = (id: string) => ({ provider: 'apple-health' as const, sampleIds: [id], importedAt: NOW })
  const imported = {
    date: '2026-07-01', flow: 'medium' as const, periodStart: true, bbt: 3650, steps: 10,
    healthImports: { flow: provenance('a'), bbt: provenance('b') },
  }
  const cleared = (['flow', 'bbt', 'steps', ['flow', 'bbt']] as const).map((fields) => ({
    fields, out: clearHealthImportProvenance(imported, fields as never),
  }))
  const regimens: ContraceptionRegimenEntry[] = [
    { id: 'a', method: 'copper-iud', startDate: '2024-01-01', endDate: '2025-06-01', createdAt: '', updatedAt: '' },
    { id: 'b', method: 'implant', startDate: '2025-06-02', createdAt: '', updatedAt: '' },
    { id: 'c', method: 'injection', startDate: '2025-06-02', endDate: '2025-08-01', createdAt: '', updatedAt: '' },
    { id: 'd', method: 'none', startDate: '2023-06-02', endDate: '2023-08-01', createdAt: '', updatedAt: '' },
  ]
  vi.spyOn(db.contraceptionRegimens, 'toArray').mockResolvedValue([...regimens])
  writeFixture('schema', [
    {
      perScenario, imported, cleared, regimens,
      sortedIds: (await getContraceptionRegimens()).map((r) => r.id),
      active: ['2020-01-01', '2023-07-01', '2024-01-01', '2025-06-01', '2025-06-02', '2026-01-01'].map((date) => ({
        date, id: activeContraceptionRegimen(regimens, date)?.id ?? null,
      })),
    },
  ])
})
