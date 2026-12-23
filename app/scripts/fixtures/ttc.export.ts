import { it } from 'vitest'
import { addDays, predict } from '../../src/engine/cycle'
import { buildCycleForecast } from '../../src/engine/cycleForecast'
import * as t from '../../src/engine/ttc'
import { LOG_SCENARIOS } from './richLogs'
import { writeFixture } from './write'

it('exports ttc.ts fixtures', () => {
  writeFixture(
    'ttc',
    LOG_SCENARIOS.map(({ logs, periodStarts, ovulations, today, baselineCycleLength }) => {
      const input = { periodStarts, ovulations, today }
      const prediction = buildCycleForecast(input, { baselineCycleLength }).prediction
      const raw = predict(input, { baselineCycleLength })
      return {
        prediction,
        raw,
        guide: [-12, -6, -5, -4, -3, -1, 0, 1, 2, 8].map((n) => {
          const date = addDays(prediction.ovulationDate ?? today, n)
          return { date, out: t.fertilityDayGuide(date, prediction) }
        }),
        testPlans: [
          [prediction.ovulationDate, prediction.nextPeriodStart],
          [prediction.ovulationDate, null],
          [addDays(today, -14), null],
          [addDays(today, -36), null],
          [null, addDays(today, -21)],
          [null, addDays(today, -22)],
          [null, addDays(today, 1)],
          [null, null],
        ].map(([ov, next]) => ({ ov, next, out: t.pregnancyTestPlan(today, ov, next) })),
        bbt: t.summarizeBbt(logs, today),
        bbtEarlier: t.summarizeBbt(logs, addDays(today, -40)),
        opk: t.summarizeOpk(logs, periodStarts.at(-1) ?? null),
        opkAll: t.summarizeOpk(logs, null),
        overview: t.buildTtcOverview(today, prediction, logs),
        overviewRaw: t.buildTtcOverview(today, raw, logs),
      }
    }),
  )
})
