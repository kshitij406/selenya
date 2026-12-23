import { it } from 'vitest'
import * as c from '../../src/engine/cycle'
import { ALL_SCENARIOS, rng } from './scenarios'
import { writeFixture } from './write'

const OPTION_SETS: (c.EngineOptions & { label: string })[] = [
  { label: 'default' },
  { label: 'luteal', useLutealCalculation: true },
  { label: 'basic', useLutealCalculation: false },
  { label: 'history3', periodHistory: 3, ovulationHistory: 3 },
  { label: 'luteal12', useLutealCalculation: true, defaultLutealDays: 12 },
]

it('exports cycle.ts fixtures', () => {
  const cases = ALL_SCENARIOS.map((s) => {
    const input: c.EngineInput = { periodStarts: s.periodStarts, ovulations: s.ovulations, today: s.today }
    const withBaseline = (o: c.EngineOptions) => ({ ...o, baselineCycleLength: s.baselineCycleLength })
    const probeDates = [-120, -91, -30, -1, 0, 1, 15].map((d) => c.addDays(s.today, d))
    const readings = s.logs.filter((l) => typeof l.bbt === 'number').map((l) => ({ date: l.date, bbt: l.bbt as number }))
    const lengths = s.periodStarts.slice(1).map((d, i) => c.daysBetween(s.periodStarts[i], d))
    return {
      name: s.name,
      seed: s.seed,
      input: { ...input, baselineCycleLength: s.baselineCycleLength ?? null, readings },
      predict: OPTION_SETS.map(({ label, ...o }) => ({ label, opts: withBaseline(o), out: c.predict(input, withBaseline(o)) })),
      predictNextPeriod: OPTION_SETS.map(({ label, ...o }) => ({ label, out: c.predictNextPeriod(input, withBaseline(o)) })),
      predictOvulation: OPTION_SETS.map(({ label, ...o }) => ({ label, out: c.predictOvulation(input, withBaseline(o)) })),
      averageCycleLength: [3, 5, 12].map((h) => ({ h, out: c.averageCycleLength(s.periodStarts, h) })),
      averageFollicularGrowthInDays: [3, 5].map((h) => ({ h, out: c.averageFollicularGrowthInDays(s.periodStarts, s.ovulations, h) })),
      uncertaintyDays: [3, 5].map((h) => ({ h, out: c.uncertaintyDays(s.periodStarts, h) })),
      cycleDay: probeDates.map((date) => ({ date, out: c.getCycleDay(s.periodStarts, date, s.today) })),
      daysSinceLastPeriodStart: c.daysSinceLastPeriodStart(s.periodStarts, s.today),
      hasStaleHistory: c.hasStaleHistory(s.periodStarts, s.today),
      bbtShifts: c.detectBbtShiftEstimates(readings),
      recalibrate: [21, 28, 35].map((b) => ({ baseline: b, lengths, out: c.recalibrateBaseline(b, lengths) })),
    }
  })

  // Pure date arithmetic across leap years and DST-affected months.
  const random = rng(20261222)
  const dateMath = Array.from({ length: 400 }, () => {
    const base = c.fromEpochDay(c.toEpochDay('1999-01-01') + Math.floor(random() * 365 * 40))
    const n = Math.floor(random() * 800) - 400
    return { base, n, addDays: c.addDays(base, n), epoch: c.toEpochDay(base) }
  })
  const anchors = Array.from({ length: 100 }, () => {
    const anchor = c.fromEpochDay(c.toEpochDay('2026-01-01') + Math.floor(random() * 200))
    const today = c.addDays(anchor, Math.floor(random() * 60) - 10)
    const band = Math.floor(random() * 12) - 1
    return { anchor, today, band, out: c.isForecastAnchorLive(anchor, today, band) }
  })
  writeFixture('cycle', [{ scenarios: cases, dateMath, anchors }])
})
