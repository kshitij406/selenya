/*
 * Opens files exported by the Flutter app with the unmodified app code.
 * mobile/tool/check_exports.sh writes fresh files first, then runs this.
 */
import 'fake-indexeddb/auto'
import { readFileSync } from 'node:fs'
import { resolve } from 'node:path'
import { beforeEach, describe, expect, it, vi } from 'vitest'
import type { Envelope } from '../../src/crypto/vault'
import { db, getHealthProfile } from '../../src/db/schema'
import { applyImport, decryptImport } from '../../src/db/transfer'
import { LEAKED_SETTINGS, LOCAL_SECRETS, LOGS, PASSPHRASE, PLAIN_SETTINGS, PROFILE } from './transferData'

const read = (name: string) =>
  JSON.parse(readFileSync(resolve(__dirname, '../../../mobile/test/fixtures/dart_exports', name), 'utf8'))

// applyImport encrypts inside db.transaction. Chromium keeps that transaction
// open, but fake-indexeddb sometimes closes it first, so only the wrapper is
// bypassed here (transfer.test.ts does the same). The tables stay real.
vi.spyOn(db, 'transaction').mockImplementation(((...args: unknown[]) =>
  (args[args.length - 1] as () => Promise<unknown>)()) as unknown as typeof db.transaction)

beforeEach(async () => {
  for (const table of [db.dailyLogs, db.settings, db.contentBookmarks, db.healthProfiles]) await table.clear()
})

describe('files exported by the Flutter app open in the original app', () => {
  const open = {
    'plain.json': () => applyImport(read('plain.json')),
    'encrypted.json': () => decryptImport(read('encrypted.json') as Envelope, PASSPHRASE),
  }
  for (const [name, load] of Object.entries(open)) {
    it(name, async () => {
      expect(await load()).toBe(LOGS.length)
      expect(await db.dailyLogs.toArray()).toEqual(LOGS)
      expect(Object.fromEntries((await db.settings.toArray()).map((s) => [s.key, s.value]))).toEqual(PLAIN_SETTINGS)
      expect(await db.contentBookmarks.toArray()).toEqual([{ slug: 'cycle-basics', savedAt: '2026-07-01T00:00:00.000Z' }])
      expect(await getHealthProfile()).toMatchObject(PROFILE)
    })
  }

  it('the wrong passphrase is refused', async () => {
    await expect(decryptImport(read('encrypted.json') as Envelope, 'wrong')).rejects.toThrow()
    expect(await db.dailyLogs.toArray()).toEqual([])
  })

  it('no device-only setting is in the plain file', () => {
    const text = JSON.stringify(read('plain.json'))
    for (const key of Object.keys({ ...LEAKED_SETTINGS, ...LOCAL_SECRETS })) expect(text).not.toContain(`"${key}"`)
  })
})
