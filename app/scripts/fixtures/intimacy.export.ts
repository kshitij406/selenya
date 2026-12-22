/*
 * Expected differences for the approved sex-day fix (see mobile/PROGRESS.md).
 * ttc.json and perimenopause.json keep the original behaviour. This file lists
 * only the cases where the Flutter app must differ, computed by running the
 * unchanged TypeScript on logs whose legacy `sex` field has been corrected.
 */
import { it } from 'vitest'
import type { DailyLog } from '../../src/db/schema'
import { predict } from '../../src/engine/cycle'
import { buildCycleForecast } from '../../src/engine/cycleForecast'
import * as p from '../../src/engine/perimenopause'
import { buildTtcOverview } from '../../src/engine/ttc'
import { LOG_SCENARIOS } from './richLogs'
import { writeFixture } from './write'

const eventsOf = (log: DailyLog): string[] => log.intimacyEvents ?? (log.sex ? [log.sex] : [])
const withSex = (log: DailyLog, sex: DailyLog['sex']): DailyLog => ({ ...log, sex })
const forTtc = (log: DailyLog) =>
  withSex(log, eventsOf(log).some((e) => e === 'protected' || e === 'unprotected') ? 'protected' : undefined)
const forPeri = (log: DailyLog) => withSex(log, eventsOf(log).length ? 'protected' : undefined)

it('exports the expected differences for the sex-day fix', () => {
  const differences: unknown[] = []
  LOG_SCENARIOS.forEach(({ logs, periodStarts, ovulations, today, baselineCycleLength }, index) => {
    const compare = (field: string, original: unknown, corrected: unknown) => {
      if (JSON.stringify(original) !== JSON.stringify(corrected)) differences.push({ index, field, original, corrected })
    }
    const input = { periodStarts, ovulations, today }
    const forecast = buildCycleForecast(input, { baselineCycleLength }).prediction
    const raw = predict(input, { baselineCycleLength })
    const ttcLogs = logs.map(forTtc)
    const periLogs = logs.map(forPeri)
    compare('ttc.overview', buildTtcOverview(today, forecast, logs), buildTtcOverview(today, forecast, ttcLogs))
    compare('ttc.overviewRaw', buildTtcOverview(today, raw, logs), buildTtcOverview(today, raw, ttcLogs))
    compare('peri.window90', p.periWindowSummary(logs, today, 90), p.periWindowSummary(periLogs, today, 90))
    compare('peri.summary', p.buildPerimenopauseSummary(logs, periodStarts, today), p.buildPerimenopauseSummary(periLogs, periodStarts, today))
    compare('peri.timeline', p.periMonthlyTimeline(logs, today, 4), p.periMonthlyTimeline(periLogs, today, 4))
  })
  writeFixture('intimacyDifferences', differences)
})
