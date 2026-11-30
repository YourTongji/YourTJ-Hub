// Run after pnpm build. Optionally pass an older dist directory to measure a version switch.
import assert from 'node:assert/strict'
import { createHash } from 'node:crypto'
import { readFile, readdir } from 'node:fs/promises'
import { createServer } from 'node:http'
import { join, resolve } from 'node:path'
import { gzipSync } from 'node:zlib'
import { chromium } from 'playwright'

const fixture = {
  component: 'home.index', url: '/', version: '1', meta: { title: 'Forum' },
  layout: {
    site: { name: 'yourtj', brandType: 'text', brandText: 'yourtj' },
    viewer: { id: 0, isAuthenticated: false, adminPermissions: [] }, sidebar: { main: [], resources: [], groups: [], categories: [] },
    footer: { links: [], primary: [] }, unread: {}, posting: {}, theme: { current: 'gf-light' },
  },
  props: {
    sort: 'latest', actualSort: 'latest', tabs: [{ key: 'latest', active: true, url: '/?sort=latest' }],
    topics: [{ id: 1, title: 'Campus library hours', description: 'Reading room schedule', url: '/p/post/1',
      author: { id: 1, username: 'fixture', avatarUrl: '' }, participants: [], categories: [],
      replyCount: 0, viewCount: 1, processStatus: 0, contentType: 0 }],
    pagination: { page: 1, hasNext: false }, announcement: { enabled: false, items: [] },
  },
}

async function build(dir) {
  const manifest = JSON.parse(await readFile(join(dir, '.vite/manifest.json'), 'utf8'))
  const entry = manifest['src/site/main.ts']
  const assets = new Set((await readdir(join(dir, 'assets')))
    .filter(name => /-[\w-]{8}\.(js|css)$/.test(name)).map(name => '/assets/assets/' + name))
  return { dir, entry, assets }
}

const current = await build(resolve('static/dist'))
const previous = process.argv[2] && await build(resolve(process.argv[2]))
let active = previous || current
let transfers = []
const server = createServer(async (req, res) => {
  const path = new URL(req.url, 'http://localhost').pathname
  if (path === '/') {
    res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8', 'Cache-Control': 'no-store',
      'Content-Security-Policy': "default-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data:; connect-src 'none'" })
    res.end(`<!doctype html><html lang="zh"><head>${active.entry.css.map(css => `<link rel="stylesheet" href="/assets/${css}">`).join('')}
      </head><body><script type="application/json" id="goose-payload">${JSON.stringify(fixture)}</script>
      <div id="goose-app"></div><script type="module" src="/assets/${active.entry.file}"></script></body></html>`)
  } else if (active.assets.has(path)) {
    // Match the production AssetsCache policy only for the fingerprinted JS/CSS under test.
    const body = gzipSync(await readFile(join(active.dir, path.slice('/assets/'.length))))
    transfers.push({ path, bytes: body.length })
    res.writeHead(200, { 'Content-Type': path.endsWith('.js') ? 'text/javascript' : 'text/css',
      'Cache-Control': 'public, max-age=31536000, immutable', 'Content-Encoding': 'gzip', 'Content-Length': body.length })
    res.end(body)
  } else {
    res.writeHead(404)
    res.end()
  }
})

await new Promise(resolve => server.listen(0, '127.0.0.1', resolve))
let browser
try {
  browser = await chromium.launch({ args: ['--host-resolver-rules=MAP * ~NOTFOUND, EXCLUDE 127.0.0.1'] })
  const context = await browser.newContext({ locale: 'zh-CN', serviceWorkers: 'block' })
  async function visit(label) {
    transfers = []
    const page = await context.newPage()
    const errors = []
    page.on('pageerror', error => errors.push(error.message))
    const entryPath = '/assets/' + active.entry.file
    const entry = page.waitForResponse(res => new URL(res.url()).pathname === entryPath)
    await page.goto(`http://127.0.0.1:${server.address().port}/`, { waitUntil: 'networkidle' })
    await page.locator('.gf-topic-row').getByText('Campus library hours', { exact: true }).waitFor()
    assert.deepEqual(errors, [])
    const bytes = await (await entry).body()
    assert.deepEqual(bytes, await readFile(join(active.dir, active.entry.file)))
    const markdown = transfers.filter(item => /\/markdown-it-[\w-]+\.js$/.test(item.path))
    if (active === current) assert.deepEqual(markdown, [], 'the read-only feed should not download the editor parser')
    console.log(JSON.stringify({ label, requests: transfers.length, gzipBytes: transfers.reduce((sum, x) => sum + x.bytes, 0),
      markdown, entry: active.entry.file, sha256: createHash('sha256').update(bytes).digest('hex') }))
    await page.close()
    return transfers
  }
  await visit('cold')
  assert.equal((await visit('repeat')).length, 0)
  if (previous) {
    assert.notEqual(current.entry.file, previous.entry.file)
    active = current
    const changed = await visit('updated')
    assert.ok(changed.some(x => x.path === '/assets/' + current.entry.file))
    assert.ok(!changed.some(x => x.path === '/assets/' + previous.entry.file))
    assert.equal((await visit('updated-repeat')).length, 0)
  }
} finally {
  await browser?.close()
  await new Promise(resolve => server.close(resolve))
}
