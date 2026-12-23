// Fills the running original app with test data and saves what it holds.
// Usage: node old_app.mjs <device> <empty|varied|large|unanswered|version-1|version-2|damage> <truth.json>
import { execFileSync } from 'node:child_process'
import { writeFileSync } from 'node:fs'
import { createRequire } from 'node:module'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'

const [device, scenario, output] = process.argv.slice(2)
const here = dirname(fileURLToPath(import.meta.url))
const adb = (...args) =>
  execFileSync(process.env.ADB ?? 'adb', ['-s', device, ...args], { encoding: 'utf8' }).trim()
const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms))
async function until(what, check) {
  for (let i = 0; i < 50; i++) {
    const value = await check().catch(() => undefined)
    if (value) return value
    await sleep(200)
  }
  throw new Error(`Timed out: ${what}`)
}

const require = createRequire(join(here, '../../../app/package.json'))
const esbuild = createRequire(require.resolve('vite'))('esbuild')
const bundle = esbuild.buildSync({
  entryPoints: [join(here, 'old_app_page.ts')],
  bundle: true, write: false, format: 'iife', target: 'es2020',
  nodePaths: [join(here, '../../../app/node_modules')],
}).outputFiles[0].text

const page = await until('WebView', async () => {
  const pid = adb('shell', 'pidof', 'app.lunara.mobile')
  adb('forward', 'tcp:9333', `localabstract:webview_devtools_remote_${pid}`)
  const pages = await (await fetch('http://127.0.0.1:9333/json')).json()
  return pages.find((item) => item.url.startsWith('https://localhost'))
})
const socket = new WebSocket(page.webSocketDebuggerUrl)
await new Promise((resolve) => { socket.onopen = resolve })
const waiting = new Map()
const promptAnswers = []
let nextId = 0
const send = (method, params = {}) =>
  new Promise((resolve, reject) => {
    waiting.set(++nextId, { resolve, reject })
    socket.send(JSON.stringify({ id: nextId, method, params }))
  })
socket.onmessage = ({ data }) => {
  const message = JSON.parse(data)
  if (message.method === 'Page.javascriptDialogOpening') {
    void send('Page.handleJavaScriptDialog', { accept: true, promptText: promptAnswers.shift() })
  }
  const pending = waiting.get(message.id)
  if (!pending) return
  waiting.delete(message.id)
  if (message.error) pending.reject(new Error(message.error.message))
  else pending.resolve(message.result)
}
async function run(expression) {
  const { result, exceptionDetails } = await send('Runtime.evaluate', {
    expression, awaitPromise: true, returnByValue: true,
  })
  if (exceptionDetails) throw new Error(exceptionDetails.exception?.description ?? exceptionDetails.text)
  return result.value
}
const click = (text) =>
  until(`button "${text}"`, () => run(`(() => {
    const button = [...document.querySelectorAll('button')].find((b) =>
      (b.ariaLabel ?? '').includes(${JSON.stringify(text)}) || b.textContent.includes(${JSON.stringify(text)}))
    button?.click()
    return !!button
  })()`))
const fill = (selector, value) => run(`(() => {
  const field = document.querySelector(${JSON.stringify(selector)})
  const type = field.tagName === 'SELECT' ? HTMLSelectElement : HTMLInputElement
  Object.getOwnPropertyDescriptor(type.prototype, 'value').set.call(field, ${JSON.stringify(value)})
  field.dispatchEvent(new Event(field.tagName === 'SELECT' ? 'change' : 'input', { bubbles: true }))
})()`)

await send('Page.enable')
await until('the original app', () => run(`!!document.querySelector('#root > *') && !document.querySelector('.page-loading')`))
await run(bundle)

if (scenario === 'damage') {
  // Changes what an earlier run saved, so the truth file stays as it is.
  console.log(`damaged: ${await run('oldApp.damage()')}`)
  await sleep(1000)
  process.exit(0)
}
if (scenario === 'varied' || scenario === 'large') {
  await run(`oldApp.seed(${scenario === 'large' ? 5000 : 0})`)
  await run('location.reload()')
  await sleep(1500)
  await until('the original app', () => run(`!!document.querySelector('main')`))
  await run(bundle)
  await click('Settings')
  // Through the original's own screens: PIN, contraception, checklist ticks.
  promptAnswers.push('4821')
  await click('PIN lock')
  await click('Contraception & medication history')
  await until('the form', () => run(`!!document.querySelector('#regimen-start')`))
  await fill('#regimen-method', 'implant')
  await fill('#regimen-product', 'Test product')
  await fill('#regimen-start', '2025-03-04')
  await fill('#regimen-renewal', '90')
  await fill('#regimen-notes', 'left arm')
  await run(`document.querySelector('.health-action').click()`)
  await sleep(400)
  await fill('#regimen-start', '2023-01-01')
  await run(`document.querySelector('.health-action').click()`)
  await sleep(400)
  await click('Close')
  await click('Pregnancy week')
  await click('Checklist')
  await sleep(300)
  for (const index of [0, 3]) {
    await run(`document.querySelectorAll('.health-check-row')[${index}].click()`)
    await sleep(300)
  }
  // NO_LEAKS=1 skips these, so the PIN set above opens the updated app.
  if (!process.env.NO_LEAKS) await run('oldApp.finish()')
} else if (scenario === 'unanswered') {
  await run('oldApp.seedUnanswered()')
} else if (scenario.startsWith('version-')) {
  // Data as the first releases saved it: an older layout, not encrypted.
  const version = Number(scenario.at(-1))
  const truth = await run(`(async () => {
    const wait = (r) => new Promise((ok, no) => { r.onsuccess = () => ok(r.result); r.onerror = () => no(r.error); r.onblocked = () => no(new Error('blocked')) })
    // The original closes its connection when it hears about this.
    await wait(indexedDB.deleteDatabase('lunara'))
    const tables = {
      dailyLogs: [{ date: '2026-07-01', flow: 'heavy', notes: 'plain 🌙' }, { date: '2026-07-02', sex: 'protected', bbt: 3650 }],
      cycles: [{ startDate: '2026-07-01' }],
      settings: [{ key: 'onboarded', value: '1' }, { key: 'goal', value: 'ttc' }, { key: 'cycleLength', value: '31' }],
      contentBookmarks: [{ slug: 'cycle-basics', savedAt: '2026-07-01T00:00:00.000Z' }],
    }
    if (${version} === 2) tables.healthProfiles = [{ id: 'primary', schemaVersion: 1, goals: ['ttc'], primaryGoal: 'ttc', displayName: 'Older' }]
    const keys = { dailyLogs: 'date', cycles: 'startDate', settings: 'key', contentBookmarks: 'slug', healthProfiles: 'id' }
    const open = indexedDB.open('lunara', ${version * 10})
    open.onupgradeneeded = () => { for (const t in tables) open.result.createObjectStore(t, { keyPath: keys[t] }) }
    const db = await wait(open)
    const tx = db.transaction(Object.keys(tables), 'readwrite')
    for (const t in tables) for (const row of tables[t]) tx.objectStore(t).put(row)
    await new Promise((ok) => { tx.oncomplete = ok })
    db.close()
    const check = await wait(indexedDB.open('lunara'))
    if (check.version !== ${version * 10}) throw new Error('The original upgraded the database')
    check.close()
    return JSON.stringify({ secrets: {}, records: tables, raw: { version: ${version * 10}, tables } })
  })()`)
  writeFileSync(output, truth)
}
if (!scenario.startsWith('version-')) {
  // The original saves its first profile shortly after it opens.
  await until('the first profile', async () => JSON.parse(await run('oldApp.dump()')).records.healthProfiles.length)
  writeFileSync(output, await run('oldApp.dump()'))
}
await sleep(1000)
socket.close()
const { records, raw } = JSON.parse((await import('node:fs')).readFileSync(output, 'utf8'))
console.log(`${scenario}: version ${raw.version}, ${Object.entries(records).map(([t, r]) => `${t} ${r.length}`).join(', ')}`)
process.exit(0)
