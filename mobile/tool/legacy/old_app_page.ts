// Runs inside the original app's WebView, built from the original's own source,
// so test data is written and read back by the code that real users have.
import { db, putHealthProfile, setSetting, type DailyLog } from '../../../app/src/db/schema'
import { MOODS, SYMPTOMS } from '../../../app/src/db/taxonomy'
import { getSecureSecret, SECURE_SECRET_KEYS, setSecureSecret } from '../../../app/src/native/secureVault'
import { LEAKED_SETTINGS, LOGS, PLAIN_SETTINGS, PROFILE } from '../../../app/scripts/fixtures/transferData'

/** Twenty weeks ago, so the pregnancy screens have something to show. */
const LMP = new Date(Date.now() - 140 * 86_400_000).toISOString().slice(0, 10)

const dayAt = (index: number) => new Date(Date.UTC(2012, 0, 1 + index)).toISOString().slice(0, 10)

function manyLogs(count: number): DailyLog[] {
  return Array.from({ length: count }, (_, i) => ({
    date: dayAt(i),
    ...(i % 28 < 5 ? { flow: 'medium' as const } : {}),
    symptoms: [SYMPTOMS[i % SYMPTOMS.length], SYMPTOMS[(i * 7) % SYMPTOMS.length]],
    moods: [MOODS[i % MOODS.length]],
    bbt: 3600 + (i % 100),
    weightKg: 60 + (i % 50) / 10,
    notes: `Day ${i} 🌙 `.repeat(i % 97),
    checkInComplete: i % 2 === 0,
  })) as DailyLog[]
}

async function rawRows() {
  const open = indexedDB.open('lunara')
  const raw = await new Promise<IDBDatabase>((resolve, reject) => {
    open.onsuccess = () => resolve(open.result)
    open.onerror = () => reject(open.error)
  })
  const tables: Record<string, unknown[]> = {}
  for (const name of raw.objectStoreNames) {
    const request = raw.transaction(name).objectStore(name).getAll()
    tables[name] = await new Promise((resolve) => { request.onsuccess = () => resolve(request.result) })
  }
  const version = raw.version
  raw.close()
  return { version, tables }
}

Object.assign(window, {
  oldApp: {
    async seed(days: number) {
      await db.dailyLogs.bulkPut(days ? manyLogs(days) : LOGS)
      // Pregnancy mode, because only that shows the checklist.
      await putHealthProfile({ ...PROFILE, goals: ['pregnancy'], primaryGoal: 'pregnancy', reproductive: { contraception: 'none', pregnancyLmp: LMP } })
      for (const [key, value] of Object.entries(PLAIN_SETTINGS)) await setSetting(key, value)
      await setSetting('goal', 'pregnancy')
      await setSetting('pregnancyLMP', LMP)
      await setSetting('reminderSettings', '{"version":1,"timezone":"Europe/Prague","plans":[]}')
      await db.contentBookmarks.put({ slug: 'cycle-basics', savedAt: '2026-07-01T00:00:00.000Z' })
      await db.table('cycles').put({ startDate: '2026-07-01', source: 'never encrypted' })
    },
    /** Someone with regular periods who never answered about contraception. */
    async seedUnanswered() {
      const day = (ago: number) => new Date(Date.now() - ago * 86_400_000).toISOString().slice(0, 10)
      await db.dailyLogs.bulkPut([97, 69, 41, 12].flatMap((start) =>
        [0, 1, 2, 3, 4].map((i) => ({ date: day(start - i), flow: 'medium' }))) as DailyLog[])
      await putHealthProfile({ ...PROFILE, goals: ['cycle'], primaryGoal: 'cycle', conditions: [], reproductive: { contraception: 'unknown' } })
      await setSetting('onboarded', '1')
      await setSetting('goal', 'cycle')
    },
    /** Settings that would change how the app behaves, so they come last. */
    async finish() {
      for (const [key, value] of Object.entries(LEAKED_SETTINGS)) await setSetting(key, value)
      await setSetting('pinFailCount', '2')
      await setSetting('biometricLock', '1')
      await setSetting('aiKey', 'sk-legacy-plain')
      await setSetting('noValue', undefined as unknown as string)
      await setSecureSecret(SECURE_SECRET_KEYS.anthropicApiKey, 'sk-ant-test')
      await setSecureSecret(SECURE_SECRET_KEYS.openRouterApiKey, 'sk-or-test-é')
    },
    /** Two days and the PIN can no longer be decrypted. Nothing else changes. */
    async damage() {
      const request = indexedDB.open('lunara')
      const raw = await new Promise<IDBDatabase>((resolve, reject) => {
        request.onsuccess = () => resolve(request.result)
        request.onerror = () => reject(request.error)
      })
      const change = raw.transaction(['dailyLogs', 'settings'], 'readwrite')
      const spoil = (table: string, key: string) => {
        const store = change.objectStore(table)
        const row = store.get(key)
        row.onsuccess = () => store.put({ ...row.result, data: 'AAAA' + row.result.data.slice(4) })
      }
      const days = LOGS.slice(0, 2).map((log) => log.date)
      for (const day of days) spoil('dailyLogs', day)
      spoil('settings', 'pinHash')
      await new Promise((resolve, reject) => { change.oncomplete = resolve; change.onabort = () => reject(change.error) })
      raw.close()
      return days.join(' ')
    },
    async dump() {
      const secrets: Record<string, string | null> = {}
      for (const key of Object.values(SECURE_SECRET_KEYS)) secrets[key] = await getSecureSecret(key)
      const records = {
        dailyLogs: await db.dailyLogs.toArray(),
        settings: await db.settings.toArray(),
        contentBookmarks: await db.contentBookmarks.toArray(),
        healthProfiles: await db.healthProfiles.toArray(),
        contraceptionRegimens: await db.contraceptionRegimens.toArray(),
        cycles: await db.table('cycles').toArray(),
      }
      return JSON.stringify({ secrets, records, raw: await rawRows() })
    },
  },
})
