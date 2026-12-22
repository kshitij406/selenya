import { it } from 'vitest'
import * as s from '../../src/engine/stats'
import { PERI_SYMPTOMS } from '../../src/db/taxonomy'
import { LOG_SCENARIOS } from './richLogs'
import { writeFixture } from './write'

it('exports the shared log histories', () => {
  writeFixture('logs', LOG_SCENARIOS)
})

it('exports stats.ts fixtures', () => {
  writeFixture(
    'stats',
    LOG_SCENARIOS.map(({ logs, periodStarts, today }) => ({
      completedCycles: s.completedCycles(periodStarts),
      periodEpisodes: s.periodEpisodes(logs.filter((l) => l.flow).map((l) => l.date)),
      window6: s.cycleWindowStatistics(periodStarts, 6),
      window12: s.cycleWindowStatistics(periodStarts, 12),
      periodEpisodeDetails: s.periodEpisodeDetails(logs),
      bleedingTrend: s.bleedingTrend(logs),
      bleedingTrend12: s.bleedingTrend(logs, 12),
      completeness: s.trackingCompleteness(logs, today),
      completeness30: s.trackingCompleteness(logs, today, 30),
      fertilitySignals: s.fertilitySignalSeries(logs, periodStarts),
      symptomFrequency: s.symptomFrequency(logs),
      irregularity: s.irregularity(periodStarts),
      irregularity3: s.irregularity(periodStarts, 3),
      periSeverity: s.periSeverityScore(logs, PERI_SYMPTOMS),
    })),
  )
})
