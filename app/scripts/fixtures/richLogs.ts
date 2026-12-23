/*
 * Dense, multi-field histories for the modules that read more than flow and
 * temperature (patterns, perimenopause, ttc, reports, assistant context).
 * Deterministic: seeded with the same mulberry32 generator as scenarios.ts.
 */
import type { DailyLog } from '../../src/db/schema'
import { MOODS, SYMPTOMS, TRACKER_GROUPS } from '../../src/db/taxonomy'
import { addDays, daysBetween } from '../../src/engine/cycle'
import { ALL_SCENARIOS, EDGE_SCENARIOS, SCENARIOS, rng, type Scenario } from './scenarios'

const EVENTS = TRACKER_GROUPS.flatMap((group) => group.items)
// Names that stress collation, ids and lower-casing. Real logs can hold them
// because older or imported files are not limited to today's taxonomy.
const ODD_SIGNALS = ['cramps', 'PMS (bad)', 'Été', 'back-pain', '2nd wave', 'Zzz']

function enrich(base: Scenario, seed: number, maxDays: number): Scenario {
  const random = rng(seed)
  const pick = (lo: number, hi: number) => lo + Math.floor(random() * (hi - lo + 1))
  const from = <T>(items: readonly T[]): T => items[Math.floor(random() * items.length)]
  const some = <T>(items: readonly T[], max: number): T[] => {
    const out: T[] = []
    for (let i = pick(0, max); i > 0; i--) out.push(from(items))
    return out
  }
  const byDate = new Map<string, DailyLog>()
  for (const log of base.logs) byDate.set(log.date, { ...byDate.get(log.date), ...log })

  // A few favourite signals per person so real patterns emerge.
  const favourites = [from(SYMPTOMS), from(SYMPTOMS), from(MOODS), from(EVENTS)]
  const first = base.periodStarts[0] ?? addDays(base.today, -120)
  const span = Math.min(maxDays, Math.max(0, daysBetween(first, base.today)))
  const density = 0.3 + random() * 0.6
  const completeRate = 0.3 + random() * 0.7
  const oddRate = random() < 0.3 ? 0.2 : 0
  for (let back = span; back >= 0; back--) {
    if (random() > density) continue
    const date = addDays(base.today, -back)
    const log: DailyLog = { ...(byDate.get(date) ?? { date }) }
    const start = [...base.periodStarts].reverse().find((s) => s <= date)
    const day = start ? daysBetween(start, date) + 1 : 99
    if (random() < completeRate) log.checkInComplete = true
    const symptoms = some(SYMPTOMS, 2)
    if (day > 20 && day < 30 && random() < 0.6) symptoms.push(favourites[0] as never, favourites[1] as never)
    if (random() < oddRate) symptoms.push(from(ODD_SIGNALS) as never)
    if (symptoms.length || random() < 0.2) log.symptoms = [...(log.symptoms ?? []), ...symptoms]
    if (random() < 0.5) log.moods = some(MOODS, 2)
    if (day <= 5 && random() < 0.5) log.moods = [...(log.moods ?? []), favourites[2]]
    if (random() < 0.4) log.events = some(EVENTS, 3)
    if (random() < 0.15) log.events = [...(log.events ?? []), 'Prenatal vitamin']
    if (random() < 0.2) log.discharge = from(['none', 'sticky', 'creamy', 'egg-white', 'watery'] as const)
    if (random() < 0.2) log.sex = from(['protected', 'unprotected', 'high-drive', 'low-drive'] as const)
    if (random() < 0.1) log.intimacyEvents = some(['protected', 'oral', 'orgasm', 'no-sex'] as const, 3)
    if (random() < 0.25 && log.bbt === undefined) log.bbt = pick(3610, 3690)
    if (random() < 0.1 && log.opk === undefined) log.opk = random() < 0.4 ? 'positive' : 'negative'
    if (random() < 0.1) log.weightKg = pick(4500, 9000) / 100
    if (random() < 0.15) log.waterMl = pick(0, 12) * 250
    if (random() < 0.15) log.sleepMinutes = pick(200, 600)
    if (random() < 0.1) log.steps = pick(0, 15000)
    if (random() < 0.1) log.notes = from(['  spaced out  ', '', '   ', 'plain note', 'x'.repeat(450), 'emoji 😵‍💫 note'])
    if (random() < 0.05) log.pregnancyTest = from(['not-taken', 'negative', 'positive', 'faint'] as const)
    if (random() < 0.05) log.digestion = ['bloating']
    if (random() < 0.05) log.activities = ['walking']
    if (random() < 0.05) log.lifestyle = ['travel']
    if (random() < 0.05) log.symptomRatings = { Cramps: { severity: 'mild' } }
    if (random() < 0.05) log.safetyCheckIn = { dizziness: random() < 0.5 }
    byDate.set(date, log)
  }
  return {
    ...base,
    name: `rich-${base.name}`,
    seed,
    logs: [...byDate.values()].sort((a, b) => a.date.localeCompare(b.date)),
  }
}

/** Every 5th random history (72) plus every hand-made edge case (18). */
export const RICH_SCENARIOS: Scenario[] = [
  ...SCENARIOS.filter((_, index) => index % 5 === 0),
  ...EDGE_SCENARIOS,
].map((base, index) => enrich(base, 90_001 + index * 104_729, 240))

/** What `logs.json` holds; other fixtures refer to entries by index. */
export const LOG_SCENARIOS: Scenario[] = [...ALL_SCENARIOS, ...RICH_SCENARIOS]
