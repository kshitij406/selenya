import { it } from 'vitest'
import * as p from '../../src/engine/perimenopause'
import { LOG_SCENARIOS } from './richLogs'
import { writeFixture } from './write'

it('exports perimenopause.ts fixtures', () => {
  writeFixture(
    'perimenopause',
    LOG_SCENARIOS.map(({ logs, periodStarts, today }) => ({
      window90: p.periWindowSummary(logs, today, 90),
      summary: p.buildPerimenopauseSummary(logs, periodStarts, today),
      timeline: p.periMonthlyTimeline(logs, today, 4),
    })),
  )
})
