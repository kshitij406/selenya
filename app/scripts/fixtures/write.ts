import { mkdirSync, writeFileSync } from 'node:fs'
import { dirname, resolve } from 'node:path'

const OUT = resolve(__dirname, '../../../mobile/test/fixtures')

/** Writes mobile/test/fixtures/<name>.json with stable formatting. */
export function writeFixture(name: string, cases: unknown[]): void {
  const file = resolve(OUT, `${name}.json`)
  mkdirSync(dirname(file), { recursive: true })
  writeFileSync(file, JSON.stringify({ source: "app/scripts/fixtures", cases }) + '\n')
}
