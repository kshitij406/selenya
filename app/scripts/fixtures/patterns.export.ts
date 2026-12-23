import { it } from 'vitest'
import { addDays } from '../../src/engine/cycle'
import * as p from '../../src/engine/patterns'
import { LOG_SCENARIOS } from './richLogs'
import { writeFixture } from './write'

it('exports patterns.ts fixtures', () => {
  writeFixture(
    'patterns',
    LOG_SCENARIOS.map(({ logs, periodStarts, today }) => ({
      cycleContext: [-200, -61, -40, -25, -14, -7, -1, 0].map((n) => {
        const date = addDays(today, n)
        return { date, out: p.cycleContext(periodStarts, date) }
      }),
      patterns: p.analyzePatterns(logs, periodStarts),
      loosePatterns: p.analyzePatterns(logs, periodStarts, { minOccurrences: 2, minCycles: 1, maxInsights: 40 }),
      phaseSummaries: p.symptomPhaseSummaries(logs, periodStarts, 40),
      // The long lists repeat what `patterns` above and stats.json already hold.
      report: { ...p.buildCycleReport(logs, periodStarts, today), patterns: undefined, fertilitySignals: undefined },
    })),
  )
})
