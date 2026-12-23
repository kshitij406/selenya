// Usage: node compare.mjs <truth.json> <inspection.json>
import { readFileSync } from 'node:fs'
import { isDeepStrictEqual } from 'node:util'

const [truth, found] = process.argv.slice(2).map((file) => JSON.parse(readFileSync(file, 'utf8')))
const keys = { dailyLogs: 'date', settings: 'key', contentBookmarks: 'slug', healthProfiles: 'id', contraceptionRegimens: 'id', cycles: 'startDate' }
const problems = []
if (found.outcome !== 'moved') problems.push(`outcome is ${found.outcome}`)
for (const [table, key] of Object.entries(keys)) {
  const before = truth.records[table] ?? []
  const after = new Map(found.records[table].map((row) => [row[key], row]))
  for (const row of before) {
    if (!isDeepStrictEqual(row, after.get(row[key]))) problems.push(`${table} ${row[key]} differs`)
    after.delete(row[key])
  }
  // The app saves a first profile when there was none, and notes that it has shown the support prompt.
  for (const extra of after.keys()) {
    if (!(table === 'healthProfiles' && !before.length) && extra !== 'supportPromptShown') problems.push(`${table} ${extra} is new`)
  }
}
for (const [name, value] of Object.entries(truth.secrets)) {
  if (found.secrets[name] !== value) problems.push(`secret ${name} differs`)
}
if (problems.length) {
  console.log(`FAIL: ${problems.length} problems\n${problems.slice(0, 20).join('\n')}`)
  process.exit(1)
}
console.log(`PASS: ${Object.keys(keys).map((t) => `${t} ${(truth.records[t] ?? []).length}`).join(', ')}, ${Object.keys(truth.secrets).length} secrets`)
