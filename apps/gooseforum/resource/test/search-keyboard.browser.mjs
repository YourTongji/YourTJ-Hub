import assert from 'node:assert/strict'
import { before, after, test } from 'node:test'
import { fileURLToPath } from 'node:url'
import { chromium } from 'playwright'
import { createServer } from 'vite'

const layout = {
  site: { name: 'yourtj', brandType: 'text', brandText: 'yourtj' },
  viewer: { id: 0, isAuthenticated: false, adminPermissions: [] },
  sidebar: { main: [], resources: [], groups: [], categories: [] },
  footer: { links: [], primary: [] }, unread: {}, posting: {}, theme: { current: 'gf-light' },
}
const author = { id: 7, username: 'fixture', avatarUrl: '' }
const title = 'Library opening hours'
function payloadFor(url) {
  const base = { layout, url: url.pathname + url.search, version: '1', meta: { title: 'Fixture' } }
  if (url.pathname === '/terms') return { ...base, component: 'terms.index', props: { enabled: false } }
  if (url.pathname === '/p/post/42') {
    const topic = { id: 42, title, author, contentType: 0, description: '', categories: [], participants: [],
      createdAt: '2026-01-01T00:00:00Z', updatedAt: '2026-01-01T00:00:00Z', replyCount: 0, viewCount: 1, maxPostNo: 1 }
    return { ...base, component: 'topic.detail', props: { topic, permissions: { canPost: false }, hotTopics: [],
      postStream: { posts: [{ id: 101, postNo: 1, topicId: 42, createdAt: topic.createdAt, processStatus: 0, author, content: 'Open until six', renderedContent: '<p>Open until six</p>' }], hasBefore: false, hasAfter: false } } }
  }
  if (url.pathname !== '/search') return null
  const query = url.searchParams.get('q') || ''
  return { ...base, component: 'search.index', props: { query, scope: url.searchParams.get('scope') || 'all',
    topics: query ? [{ id: 42, title, url: '/p/post/42', author, participants: [], categories: [], replyCount: 0, viewCount: 1 }] : [],
    total: query ? 1 : 0, totalPages: 1, usersTotal: 0, categoriesTotal: 0, coursesTotal: 0, pagination: { page: 1, hasNext: false } } }
}

let server, origin, browser
before(async () => {
  server = await createServer({ root: fileURLToPath(new URL('../', import.meta.url)), server: { host: '127.0.0.1', port: 0, open: false, hmr: false } })
  await server.listen()
  origin = 'http://127.0.0.1:' + server.httpServer.address().port
  browser = await chromium.launch()
})
after(async () => { await browser?.close(); await server?.close() })

async function openPage(t, width) {
  const page = await browser.newPage({ viewport: { width, height: 844 }, locale: 'en-US', serviceWorkers: 'block' })
  t.after(() => page.close())
  await page.route('**/*', route => {
    const url = new URL(route.request().url())
    if (url.origin !== origin) return route.abort()
    if (url.pathname.startsWith('/assets/')) return route.continue()
    const payload = payloadFor(url)
    if (!payload) return route.fulfill({ status: 404 })
    if (!route.request().isNavigationRequest()) return route.fulfill({ json: payload })
    return route.fulfill({ contentType: 'text/html', body: `<!doctype html><html lang="en"><head><meta name="viewport" content="width=device-width,initial-scale=1"></head><body>
      <script id="goose-payload" type="application/json">${JSON.stringify(payload)}</script>
      <div id="goose-app"></div><script type="module" src="/assets/src/site/main.ts"></script></body></html>` })
  })
  await page.goto(origin + '/terms')
  await page.locator('.gf-page-header').waitFor()
  return page
}

async function tabTo(page, target) {
  for (let i = 0; i < 45; i++) {
    if (await target.evaluate(el => el === document.activeElement)) return
    await page.keyboard.press('Tab')
  }
  assert.fail('Tab did not reach the requested control')
}

test('Tab after a navbar search reaches the first result and Enter opens it', async t => {
  const page = await openPage(t, 1280)
  const input = page.getByRole('searchbox')
  await tabTo(page, input)
  await page.keyboard.type('discard')
  await page.keyboard.press('Escape')
  assert.equal(await input.inputValue(), '')
  await page.keyboard.type('library')
  await page.keyboard.press('Enter')
  const result = page.getByRole('link', { name: title, exact: true })
  await result.waitFor()
  const region = page.getByRole('region', { name: /library/i })
  assert.equal(await region.evaluate(el => el === document.activeElement && el.matches(':focus-visible')), true)
  await page.keyboard.press('Tab')
  assert.equal(await result.evaluate(el => el === document.activeElement && el.matches(':focus-visible')), true)
  await page.keyboard.press('Enter')
  await page.waitForURL('**/p/post/42')
  await page.getByRole('heading', { name: title, exact: true }).waitFor()
})

test('a pending navbar search leaves a newer focus choice alone', async t => {
  const page = await openPage(t, 1280)
  const { promise: requested, resolve: markRequested } = Promise.withResolvers()
  const { promise: release, resolve: respond } = Promise.withResolvers()
  await page.route('**/search?q=library', async route => {
    markRequested()
    await release
    await route.fallback()
  })
  await tabTo(page, page.getByRole('searchbox'))
  await page.keyboard.type('library')
  await page.keyboard.press('Enter')
  await requested
  await page.keyboard.press('Tab')
  const next = await page.locator(':focus').elementHandle()
  respond()
  await page.getByRole('link', { name: title, exact: true }).waitFor()
  assert.equal(await next.evaluate(el => el !== document.body && el.tagName !== 'INPUT' && el === document.activeElement), true)
})

test('the narrow search link and results still work with a mouse', async t => {
  const page = await openPage(t, 390)
  await page.locator('header').getByRole('link', { name: 'Search', exact: true }).click()
  const form = page.locator('form[action="/search"]')
  await form.locator('input[name="q"]').fill('library')
  await form.getByRole('button', { name: 'Search', exact: true }).click()
  await page.getByRole('link', { name: title, exact: true }).click()
  await page.waitForURL('**/p/post/42')
  await page.getByRole('heading', { name: title, exact: true }).waitFor()
})
