// Run from TestInboxBrowserAndDart. Tokens are ephemeral and stdin-only.
import assert from 'node:assert/strict'
import { spawn } from 'node:child_process'
import { once } from 'node:events'
import { join } from 'node:path'
import { createInterface } from 'node:readline'
import { fileURLToPath } from 'node:url'
import { chromium } from 'playwright'
import { createServer } from 'vite'

let input = ''
for await (const chunk of process.stdin) input += chunk
const { url, pairs } = JSON.parse(input)
assert.match(url, /^http:\/\/127\.0\.0\.1:\d+$/)
const server = await createServer({
  root: fileURLToPath(new URL('../', import.meta.url)), logLevel: 'error',
  server: { host: '127.0.0.1', port: 0, open: false, proxy: { '/api': { target: url, changeOrigin: true } } },
})
let browser, dart
try {
  await server.listen()
  browser = await chromium.launch({ executablePath: process.env.YOURTJ_BROWSER_PATH || undefined })
  const page = await browser.newPage({ viewport: { width: 390, height: 844 }, colorScheme: 'dark' })
  const errors = []
  page.on('pageerror', error => errors.push(error.message))
  await page.goto(`http://127.0.0.1:${server.httpServer.address().port}/assets/test/fixtures/browser/inbox-cross.html`)
  await page.waitForFunction(() => typeof window.inboxCall === 'function')
  const script = fileURLToPath(new URL('../../../mobile/packages/core/test/inbox_clients.dart', import.meta.url))
  dart = spawn(process.platform === 'win32' ? 'dart.exe' : 'dart', [script], { stdio: ['pipe', 'pipe', 'inherit'] })
  const exit = once(dart, 'close')
  const lines = createInterface({ input: dart.stdout })[Symbol.asyncIterator]()
  function connect({ web, app }) {
    return {
      web: (op, body) => page.evaluate(args => window.inboxCall(args), { token: web, op, body }),
      app: async (op, body) => {
        dart.stdin.write(JSON.stringify({ url, token: app, op, body }) + '\n')
        const line = await lines.next()
        assert.ok(!line.done, 'Dart client exited before completing request')
        return JSON.parse(line.value)
      },
    }
  }
  for (const pair of pairs) {
    const { id, direction, action } = pair
    const clients = connect(pair)
    const first = clients[direction]
    const other = direction === 'web' ? clients.app : clients.web
    const delivery = { deliveryId: id }
    const session = 'first_session_1234'
    for (const call of [first, other]) {
      const candidate = await call('popup-candidate', { session: call === first ? session : 'second_session_5678' })
      assert.deepEqual(candidate, { available: true, deliveryId: id })
    }
    const shown = await first('popup-action', { ...delivery, session, action: 'impression' })
    assert.equal(shown.open, true)
    assert.deepEqual(await first('popup-action', { ...delivery, session, action }), {
      open: false, changed: true, state: action === 'snooze_1d' ? 'snoozed' : 'muted',
    })
    assert.equal((await other('popup-candidate', { session: 'second_session_5678' })).available, false)
    assert.deepEqual(await other('list', {}), { id, read: false })
    assert.equal((await first('read', delivery)).changed, 1)
    assert.deepEqual(await other('list', {}), { id, read: true })
    const detail = await other('detail', delivery)
    assert.equal(detail.id, id)
    assert.equal(detail.read, true)
    assert.equal(detail.claimable, true)
    assert.deepEqual(detail.statuses, ['unclaimed', 'expired'])
  }
  assert.equal(await page.locator('strong').innerText(), 'Welcome')
  assert.ok(await page.getByText('此版本暂不支持显示这部分内容。').isVisible())
  assert.ok(await page.getByText('expired').isVisible())
  assert.equal(await page.locator('iframe, main a, main script').count(), 0)
  assert.equal(await page.evaluate(() => getComputedStyle(document.documentElement).colorScheme), 'dark')
  assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth))
  if (process.env.YOURTJ_SCREENSHOT_DIR) {
    await page.screenshot({ path: join(process.env.YOURTJ_SCREENSHOT_DIR, 'inbox-cross-390.png') })
  }
  const { id } = pairs[0]
  const clients = connect(pairs[0])
  for (const op of ['claim-all', 'detail']) {
    const [a, b] = await Promise.all([clients.web(op, { deliveryId: id }), clients.app(op, { deliveryId: id })])
    const want = { id, state: 'partial', claimable: false, statuses: ['granted', 'expired'] }
    if (op === 'detail') want.read = true
    assert.deepEqual(a, want)
    assert.deepEqual(b, want)
  }
  assert.deepEqual(errors, [])
  dart.stdin.end()
  assert.equal((await exit)[0], 0)
  console.log('Browser + Dart: bidirectional popup, read, concurrent claim, unknown block and expiry passed')
} finally {
  if (dart?.exitCode === null) dart.kill()
  await browser?.close()
  await server.close()
}
