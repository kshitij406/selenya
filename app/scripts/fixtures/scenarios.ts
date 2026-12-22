/*
 * Seeded scenario generator for the Flutter port's fixture export.
 * Copied from src/engine/estimateAudit.test.ts (rng + makeScenario) so the
 * Dart port is checked against the same realistic histories, plus hand-made
 * edge cases (leap days, DST boundaries, extreme cycle lengths, gaps).
 */
import type { DailyLog } from '../../src/db/schema'
import { addDays, type ISODate } from '../../src/engine/cycle'

/** Deterministic 32-bit PRNG (mulberry32) so any failure reproduces exactly. */
export function rng(seed: number): () => number {
  let state = seed >>> 0
  return () => {
    state = (state + 0x6d2b79f5) >>> 0
    let t = Math.imul(state ^ (state >>> 15), 1 | state)
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296
  }
}

const EPOCH_TODAY = '2026-07-26'

export interface Scenario {
  name: string
  seed: number
  today: ISODate
  periodStarts: ISODate[]
  ovulations: ISODate[]
  logs: DailyLog[]
  baselineCycleLength?: number
}

type CycleShape =
  | 'regular'
  | 'irregular'
  | 'short'
  | 'long'
  | 'pcos-very-long'
  | 'single-start'
  | 'no-starts'
  | 'stale-abandoned'
  | 'dense-noise'

export const SHAPES: CycleShape[] = [
  'regular',
  'irregular',
  'short',
  'long',
  'pcos-very-long',
  'single-start',
  'no-starts',
  'stale-abandoned',
  'dense-noise',
]

export function makeScenario(shape: CycleShape, seed: number): Scenario {
  const random = rng(seed)
  const pick = (lo: number, hi: number) => lo + Math.floor(random() * (hi - lo + 1))
  const today = EPOCH_TODAY

  let gaps: number[] = []
  // How long ago tracking *stopped*. This is the dimension that produced the
  // real-world bug: a person logs once, then opens the app ten months later.
  let daysSinceLastStart = pick(0, 34)

  switch (shape) {
    case 'regular':
      gaps = Array.from({ length: pick(3, 8) }, () => pick(27, 29))
      break
    case 'irregular':
      gaps = Array.from({ length: pick(3, 8) }, () => pick(21, 45))
      break
    case 'short':
      gaps = Array.from({ length: pick(3, 8) }, () => pick(19, 23))
      break
    case 'long':
      gaps = Array.from({ length: pick(3, 8) }, () => pick(38, 60))
      daysSinceLastStart = pick(0, 60)
      break
    case 'pcos-very-long':
      gaps = Array.from({ length: pick(2, 5) }, () => pick(60, 160))
      daysSinceLastStart = pick(0, 150)
      break
    case 'single-start':
      gaps = []
      daysSinceLastStart = pick(0, 400)
      break
    case 'no-starts':
      gaps = []
      break
    case 'stale-abandoned':
      gaps = Array.from({ length: pick(2, 5) }, () => pick(26, 31))
      daysSinceLastStart = pick(95, 800)
      break
    case 'dense-noise':
      gaps = Array.from({ length: pick(6, 14) }, () => pick(15, 90))
      break
  }

  const periodStarts: ISODate[] = []
  if (shape !== 'no-starts') {
    let cursor = addDays(today, -daysSinceLastStart)
    periodStarts.unshift(cursor)
    for (let index = gaps.length - 1; index >= 0; index--) {
      cursor = addDays(cursor, -gaps[index])
      periodStarts.unshift(cursor)
    }
  }

  // Flow / symptom / BBT / OPK logs across the covered span.
  const logs: DailyLog[] = []
  const ovulations: ISODate[] = []
  for (const start of periodStarts) {
    const bleedDays = pick(3, 6)
    for (let day = 0; day < bleedDays; day++) {
      logs.push({
        date: addDays(start, day),
        flow: (['light', 'medium', 'heavy', 'clots'] as const)[pick(0, 3)],
        periodStart: day === 0,
        symptoms: random() < 0.5 ? ['Cramps'] : [],
        checkInComplete: random() < 0.6,
      } as DailyLog)
    }
    // A biphasic BBT run mid-cycle, sometimes.
    if (random() < 0.5) {
      const ovDay = pick(11, 18)
      const ovDate = addDays(start, ovDay)
      if (ovDate <= today) {
        for (let offset = -6; offset <= 3; offset++) {
          const date = addDays(ovDate, offset)
          if (date > today) continue
          logs.push({
            date,
            bbt: offset >= 1 ? 3665 + pick(0, 8) : 3630 + pick(0, 6),
            opk: offset === 0 ? 'positive' : offset < 0 ? 'negative' : undefined,
            checkInComplete: true,
            symptoms: random() < 0.3 ? ['Bloating'] : [],
          } as DailyLog)
          ovulations.push(ovDate)
        }
      }
    }
  }

  const uniqueOvulations = [...new Set(ovulations)].sort()
  return {
    name: shape,
    seed,
    today,
    periodStarts,
    ovulations: uniqueOvulations,
    logs: logs.sort((a, b) => a.date.localeCompare(b.date)),
    baselineCycleLength: random() < 0.7 ? pick(21, 35) : undefined,
  }
}

export const SCENARIOS: Scenario[] = []
for (const shape of SHAPES) {
  for (let seed = 1; seed <= 40; seed++) SCENARIOS.push(makeScenario(shape, seed * 7919 + shape.length))
}


const edge = (
  name: string,
  today: ISODate,
  periodStarts: ISODate[],
  ovulations: ISODate[] = [],
  baselineCycleLength?: number,
): Scenario => ({ name, seed: 0, today, periodStarts, ovulations, logs: [], baselineCycleLength })

/** Hand-made boundaries the random generator rarely hits. */
export const EDGE_SCENARIOS: Scenario[] = [
  edge('leap-day-start', '2024-03-20', ['2024-01-03', '2024-01-31', '2024-02-29']),
  edge('leap-day-span', '2028-04-01', ['2027-12-30', '2028-01-28', '2028-02-27', '2028-03-26']),
  edge('non-leap-feb', '2025-03-15', ['2025-01-01', '2025-01-30', '2025-02-28']),
  edge('dst-spring-us', '2026-03-20', ['2026-01-14', '2026-02-11', '2026-03-08']),
  edge('dst-fall-eu', '2026-11-05', ['2026-08-31', '2026-09-28', '2026-10-25']),
  edge('year-boundary', '2027-01-10', ['2026-11-05', '2026-12-03', '2026-12-31']),
  edge('very-short', '2026-07-26', ['2026-05-01', '2026-05-16', '2026-05-31', '2026-06-15', '2026-06-30', '2026-07-15']),
  edge('very-long', '2026-07-26', ['2025-09-01', '2025-12-20', '2026-04-10', '2026-07-01']),
  edge('missing-logs-gap', '2026-07-26', ['2025-10-01', '2025-10-29', '2026-06-20', '2026-07-18']),
  edge('stale-exactly-90', '2026-07-26', ['2026-03-01', '2026-03-29', '2026-04-27']),
  edge('stale-91', '2026-07-27', ['2026-03-01', '2026-03-29', '2026-04-27']),
  edge('single-with-baseline', '2026-07-26', ['2026-07-10'], [], 31),
  edge('single-baseline-clamp-low', '2026-07-26', ['2026-07-10'], [], 9.7),
  edge('single-baseline-clamp-high', '2026-07-26', ['2026-07-10'], [], 75),
  edge('empty', '2026-07-26', []),
  edge('luteal-two-ovulations', '2026-07-26', ['2026-04-01', '2026-04-29', '2026-05-27', '2026-06-24', '2026-07-22'], ['2026-04-15', '2026-05-13', '2026-06-10']),
  edge('luteal-ovulation-after-last', '2026-07-26', ['2026-05-01', '2026-05-29', '2026-06-26'], ['2026-05-15', '2026-06-12', '2026-07-10']),
  edge('future-start', '2026-07-26', ['2026-06-01', '2026-06-29', '2026-07-30']),
]

export const ALL_SCENARIOS: Scenario[] = [...SCENARIOS, ...EDGE_SCENARIOS]
