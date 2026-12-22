import { it } from 'vitest'
import { detectBbtShiftEstimates } from '../../src/engine/cycle'
import { buildCycleForecast, type CycleForecastOptions } from '../../src/engine/cycleForecast'
import { ALL_SCENARIOS } from './scenarios'
import { writeFixture } from './write'

it('exports cycleForecast.ts fixtures', () => {
  const cases = ALL_SCENARIOS.map((s) => {
    const input = { periodStarts: s.periodStarts, ovulations: s.ovulations, today: s.today }
    const opk = s.logs.filter((l) => l.opk === 'positive').map((l) => l.date)
    const bbt = detectBbtShiftEstimates(
      s.logs.filter((l) => typeof l.bbt === 'number').map((l) => ({ date: l.date, bbt: l.bbt as number })),
    )
    const variants: (CycleForecastOptions & { label: string })[] = [
      { label: 'none' },
      { label: 'baseline', baselineCycleLength: s.baselineCycleLength },
      { label: 'signals', baselineCycleLength: s.baselineCycleLength, positiveOpkDates: opk, bbtShiftDates: bbt },
      { label: 'history3', historyLimit: 3, baselineCycleLength: 29.5 },
      { label: 'emptyBbt', bbtShiftDates: [] },
    ]
    return {
      name: s.name,
      seed: s.seed,
      input,
      variants: variants.map(({ label, ...opts }) => ({ label, opts, out: buildCycleForecast(input, opts) })),
    }
  })
  writeFixture('cycleForecast', cases)
})
