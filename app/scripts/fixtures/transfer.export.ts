/*
 * Exports written by the unmodified app code against a real (fake) IndexedDB,
 * for mobile/test/data. Randomness and the clock are pinned so reruns do not
 * change the files.
 */
import 'fake-indexeddb/auto'
import { afterAll, beforeAll, expect, it, vi } from 'vitest'
import { blobIdFromCode, encryptJSON, hashPin, normalizeRecoveryCode, partnerBlobIdFromCode } from '../../src/crypto/vault'
import { db, putHealthProfile, setSetting } from '../../src/db/schema'
import { collectExport, encryptedExport } from '../../src/db/transfer'
import { pushBackup, restoreBackup } from '../../src/lib/backup'
import type { HealthSample } from '../../src/native/health'
import { applyHealthSamples, clearHealthImports } from '../../src/native/healthImport'
import { LEAKED_SETTINGS, LOCAL_SECRETS, LOGS, PASSPHRASE, PLAIN_SETTINGS, PROFILE, REGIMEN } from './transferData'
import { rng } from './scenarios'
import { writeFixture } from './write'

beforeAll(() => {
  const random = rng(7)
  vi.spyOn(crypto, 'getRandomValues').mockImplementation(((array: Uint8Array) => {
    for (let i = 0; i < array.length; i++) array[i] = Math.floor(random() * 256)
    return array
  }) as typeof crypto.getRandomValues)
  vi.useFakeTimers({ toFake: ['Date'], now: new Date('2026-07-26T12:00:00.000Z') })
})
afterAll(() => {
  vi.useRealTimers()
  vi.restoreAllMocks()
  vi.unstubAllGlobals()
})

it('exports files the Flutter app must open', async () => {
  await db.dailyLogs.bulkPut(LOGS)
  for (const [key, value] of Object.entries({ ...PLAIN_SETTINGS, ...LEAKED_SETTINGS, ...LOCAL_SECRETS })) await setSetting(key, value)
  await db.contentBookmarks.put({ slug: 'cycle-basics', savedAt: '2026-07-01T00:00:00.000Z' })
  await db.contraceptionRegimens.put(REGIMEN)
  await putHealthProfile(PROFILE)

  const plain = await collectExport()
  expect(plain.settings.map((s) => s.key)).toContain('recoveryCode') // the known leak

  // Cloud backup exactly as Settings does it: the generated code has dashes.
  const relay = new Map<string, string>()
  vi.stubGlobal('fetch', async (url: string, init?: RequestInit) => {
    if (init?.method === 'PUT') relay.set(url, init.body as string)
    const body = relay.get(url)
    return body ? new Response(body) : new Response('', { status: 404 })
  })
  const code = 'ABCD-EFGH-JKMN-PQRS-TVWX-YZ23'
  await pushBackup('https://relay.example/', code)
  // Settings passes the normalized code to restore, which cannot decrypt it.
  const oldRestoreError = await restoreBackup('https://relay.example/', normalizeRecoveryCode(code)).then(
    () => null,
    (e: Error) => e.message,
  )
  const [[blobUrl, blob]] = [...relay]

  writeFixture('transfer', [{
    passphrase: PASSPHRASE, plain, encrypted: await encryptedExport(PASSPHRASE),
    backup: { code, url: blobUrl, envelope: JSON.parse(blob), oldRestoreError },
    normalizedBackup: await encryptJSON(plain, normalizeRecoveryCode(code)),
    blobIds: await Promise.all(['ABCD-EFGH', 'abcd efgh', 'é-1 z', ''].map(async (c) => ({ code: c, normalized: normalizeRecoveryCode(c), backup: await blobIdFromCode(c), partner: await partnerBlobIdFromCode(c) }))),
    pins: await Promise.all(['0000', '4821'].map(async (pin) => ({ pin, salt: 'AAECAwQFBgcICQoLDA0ODw==', hash: await hashPin(pin, 'AAECAwQFBgcICQoLDA0ODw==') }))),
  }])
})

it('exports health import results', async () => {
  const s = (id: string, type: HealthSample['type'], day: string, value: string | number, extra: Partial<HealthSample> = {}): HealthSample => ({
    id, type, startDate: `${day}T08:00:00Z`, endDate: `${day}T09:00:00Z`, value, unit: '', ...extra,
  })
  const D = '2026-05-0'
  const first = [
    s('f1', 'menstrualFlow', `${D}1`, 'light', { source: ' Watch ', metadata: { menstrualCycleStart: true } }),
    s('f2', 'menstrualFlow', `${D}1`, 'heavy', { source: 'App' }), s('f2', 'menstrualFlow', `${D}1`, 'medium'),
    s('f3', 'menstrualFlow', `${D}2`, 'unspecified'), s('f4', 'menstrualFlow', `${D}2`, 'medium'),
    s('b1', 'basalBodyTemperature', `${D}1`, 36.555), s('b2', 'basalBodyTemperature', `${D}2`, 'x'),
    s('o1', 'ovulationTest', `${D}3`, 'positive'), s('o2', 'ovulationTest', `${D}3`, 'negative'), s('o3', 'ovulationTest', `${D}4`, 'maybe'),
    s('w1', 'weight', `${D}3`, 61.25), s('w2', 'weight', `${D}5`, 60.04), s('s1', 'sleep', `${D}3`, 200.5), s('s2', 'sleep', `${D}3`, 199.4),
    s('p1', 'steps', `${D}4`, 1000), s('p2', 'steps', `${D}4`, 2500.5), s('', 'steps', `${D}4`, 5), s('', 'steps', `${D}4`, 5),
    s('l1', 'steps', `${D}6`, 12, { localDate: `${D}7` }), s('l2', 'steps', `${D}6`, 12, { localDate: 'bad' }),
  ]
  const second = [...first, s('p9', 'steps', `${D}4`, 7), s('f9', 'menstrualFlow', `${D}5`, 'light')]
  const stored = [
    { date: `${D}1`, bbt: 3640, notes: 'mine' }, { date: `${D}4`, opk: 'negative' as const }, { date: `${D}5`, flow: 'medium' as const },
  ]
  await db.dailyLogs.clear()
  await db.dailyLogs.bulkPut(stored)
  const at = '2026-05-10T00:00:00.000Z'
  // Chromium keeps the transaction open while a record is encrypted;
  // fake-indexeddb does not. Bypass only the wrapper, as healthImport.test.ts does.
  vi.spyOn(db, 'transaction').mockImplementation(
    (async (...args: unknown[]) => (args[2] as () => Promise<unknown>)()) as unknown as typeof db.transaction,
  )
  const steps = []
  for (const samples of [first, first, second]) {
    steps.push({ samples, result: await applyHealthSamples(samples, 'apple-health', at), logs: await db.dailyLogs.toArray() })
  }
  const other = await clearHealthImports('health-connect')
  const cleared = await clearHealthImports()
  writeFixture('healthImport', [{ stored, at, steps, other, cleared, clearedLogs: await db.dailyLogs.toArray() }])
})
