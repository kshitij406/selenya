/* Shared data for the export compatibility checks in both directions. */
import type { ContraceptionRegimenEntry, DailyLog } from '../../src/db/schema'
import { RICH_SCENARIOS } from './richLogs'

export const PASSPHRASE = 'correct horse — пароль 🔑'

const everyField: DailyLog = {
  date: '2020-02-29', flow: 'clots', periodStart: true, symptoms: ['Cramps', 'Back pain'],
  symptomRatings: { Cramps: { severity: 'severe', impairment: 'noticeable' } }, moods: ['Calm'], events: ['Prenatal vitamin'],
  discharge: 'gray', sex: 'high-drive', intimacyEvents: ['high-drive', 'protected'], pregnancyTest: 'faint',
  digestion: ['bloating'], activities: ['walking'], lifestyle: ['travel'], bbt: 3667, opk: 'positive', weightKg: 61.4, waterMl: 0,
  sleepMinutes: 431, steps: 10234, notes: 'Line one\nLine "two" \\ 🌙 — été \u2028 end', checkInComplete: true,
  safetyCheckIn: { dizziness: true, heavySoakingTwoHoursPlus: false },
  healthImports: { flow: { provider: 'apple-health', sampleIds: ['a', 'b'], sourceNames: ['Watch'], menstrualCycleStart: true, importedAt: '2020-03-01T00:00:00.000Z' } },
} as DailyLog

export const LOGS: DailyLog[] = [
  everyField,
  { date: '2020-03-01', futureField: { nested: [1, 2.5, null] } } as unknown as DailyLog,
  ...RICH_SCENARIOS[0].logs.filter((log) => log.date > '2020-03-01'),
]

export const PLAIN_SETTINGS: Record<string, string> = {
  onboarded: '1', goal: 'ttc', cycleLength: '29', birthYear: '1994', trackerCustomization: '{"order":["notes"],"hidden":["mood"]}',
}

/** Values the old app leaks into its exports. The Flutter app must not. */
export const LEAKED_SETTINGS: Record<string, string> = {
  recoveryCode: 'OLDX-CODE-ABCD-EFGH-JKMN-PQRS', partnerShareCode: 'OLDX-SHAR-ABCD-EFGH-JKMN-PQRS',
  partnerViewCode: 'OLDXVIEWABCDEFGHJKMNPQRS', partnerViewerMode: 'true', partnerViewerLabel: 'Old label',
  partnerLastSyncedAt: '2026-01-01T00:00:00.000Z', backupEndpoint: 'https://old.example',
}
export const LOCAL_SECRETS: Record<string, string> = { pinSalt: 'c2FsdA==', pinHash: 'aGFzaA==', aiKey: 'sk-old' }

export const PROFILE = {
  displayName: 'Žofie', primaryGoal: 'ttc' as const, goals: ['ttc' as const], birthYear: 1994,
  cycle: { regularity: 'irregular' as const, typicalCycleLength: 29 }, conditions: ['pcos'],
  reproductive: { contraception: 'none' as const, tryingSince: '2026-01-01' },
}
export const REGIMEN: ContraceptionRegimenEntry = {
  id: 'r1', method: 'copper-iud', startDate: '2024-01-01', createdAt: '2024-01-01T00:00:00.000Z', updatedAt: '2024-01-01T00:00:00.000Z',
}
