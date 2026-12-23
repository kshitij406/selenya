// Makes a cloud backup with the running original app, through its own Settings
// button, and saves what it held. See run.sh.
// Usage: node old_app.mjs <app url> <relay url> <chrome> <profile folder> <output.json>
import { spawn } from 'node:child_process'
import { writeFileSync } from 'node:fs'

const [app, relay, chrome, profile, output] = process.argv.slice(2)
const port = 9334
const browser = spawn(chrome, [
  '--headless=new', `--remote-debugging-port=${port}`, `--user-data-dir=${profile}`,
  '--no-first-run', '--window-size=412,915', app,
], { stdio: 'ignore' })
process.on('exit', () => browser.kill())

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms))
async function until(what, check) {
  for (let i = 0; i < 100; i++) {
    const value = await check().catch(() => undefined)
    if (value) return value
    await sleep(200)
  }
  throw new Error(`Timed out: ${what}`)
}

const page = await until('Chrome', async () =>
  (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find((item) => item.url.startsWith(app)))
const socket = new WebSocket(page.webSocketDebuggerUrl)
await new Promise((resolve) => { socket.onopen = resolve })
const waiting = new Map()
let shown = ''
let nextId = 0
const send = (method, params = {}) => new Promise((resolve) => {
  waiting.set(++nextId, resolve)
  socket.send(JSON.stringify({ id: nextId, method, params }))
})
socket.onmessage = ({ data }) => {
  const message = JSON.parse(data)
  if (message.method === 'Page.javascriptDialogOpening') {
    if (message.params.type === 'alert') shown = message.params.message
    void send('Page.handleJavaScriptDialog', { accept: true, promptText: relay })
  }
  waiting.get(message.id)?.(message.result)
}
async function run(expression) {
  const { result, exceptionDetails } = await send('Runtime.evaluate', {
    expression, awaitPromise: true, returnByValue: true,
  })
  if (exceptionDetails) throw new Error(exceptionDetails.exception?.description ?? exceptionDetails.text)
  return result.value
}
const click = (text) => until(`button "${text}"`, () => run(`(() => {
  const button = [...document.querySelectorAll('button')].find((b) =>
    (b.ariaLabel ?? '').includes(${JSON.stringify(text)}) || b.textContent.includes(${JSON.stringify(text)}))
  button?.click()
  return !!button
})()`))

await send('Page.enable')
await until('the original app', () => run(`!!document.querySelector('#root > *')`))
await run(`(async () => {
  const { db, putHealthProfile, setSetting } = await import('/src/db/schema.ts')
  const data = await import('/scripts/fixtures/transferData.ts')
  await db.dailyLogs.bulkPut(data.LOGS)
  for (const [key, value] of Object.entries(data.PLAIN_SETTINGS)) await setSetting(key, value)
  await db.contentBookmarks.put({ slug: 'cycle-basics', savedAt: '2026-07-01T00:00:00.000Z' })
  await db.contraceptionRegimens.put(data.REGIMEN)
  await putHealthProfile(data.PROFILE)
})()`)
await send('Page.reload')
await sleep(1000)
await click('Settings')
await click('Encrypted cloud backup')
await until('the backup', () => run(`document.body.textContent.includes('Backed up (zero-knowledge')`))
const plain = await run(`(async () => (await import('/src/db/transfer.ts')).collectExport())()`)
const code = shown.match(/[A-Z0-9]{4}(-[A-Z0-9]{4}){5}/)[0]
writeFileSync(output, JSON.stringify({ relay, code, plain }))
console.log(`The original app backed up ${plain.dailyLogs.length} days.`)
process.exit(0)
