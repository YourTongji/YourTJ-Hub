import assert from 'node:assert/strict'
import { after, before, test } from 'node:test'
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
const topics = ['Library map', 'Library hours', 'Library events'].map((title, i) => ({
  id: 41 + i, url: '/p/post/' + (41 + i), title, author, contentType: 0,
  description: '', participants: [], categories: [], replyCount: 0, viewCount: 1, maxPostNo: 1,
  createdAt: '2026-01-01T00:00:00Z', updatedAt: '2026-01-01T00:00:00Z',
}))
const selected = topics[1]
const search = '/search?q=library'
let server, browser, origin
before(async () => {
  server = await createServer({ root: fileURLToPath(new URL('../', import.meta.url)), server: { host: '127.0.0.1', port: 0, open: false, hmr: false } })
  await server.listen()
  origin = 'http://127.0.0.1:' + server.httpServer.address().port
  browser = await chromium.launch()
})
after(async () => { await browser?.close(); await server?.close() })

async function openSearch(t) {
  const page = await browser.newPage({ viewport: { width: 1280, height: 800 }, serviceWorkers: 'block' })
  t.after(() => page.close())
  let results = topics
  await page.route('**/*', route => {
    const url = new URL(route.request().url())
    if (url.origin !== origin) return route.abort()
    if (url.pathname.startsWith('/assets/')) return route.continue()
    const base = { version: '1', layout, url: url.pathname + url.search, meta: { title: 'Fixture' } }
    let payload
    if (url.pathname === '/search') {
      payload = { ...base, component: 'search.index', props: { query: 'library', scope: 'topics', topics: results,
        total: results.length, totalPages: 1, usersTotal: 0, categoriesTotal: 0, coursesTotal: 0, pagination: { page: 1, hasNext: false } } }
    } else if (url.pathname === selected.url) {
      payload = { ...base, component: 'topic.detail', props: { topic: selected, permissions: { canPost: false }, hotTopics: [],
        postStream: { posts: [{ id: 101, postNo: 1, topicId: selected.id, author, createdAt: selected.createdAt,
          content: 'Open until six', renderedContent: '<p>Open until six</p>', processStatus: 0 }], hasBefore: false, hasAfter: false } } }
    } else return route.fulfill({ status: 404 })
    if (!route.request().isNavigationRequest()) return route.fulfill({ json: payload })
    return route.fulfill({ contentType: 'text/html', body: `<!doctype html><html lang="en"><body>
      <script id="goose-payload" type="application/json">${JSON.stringify(payload)}</script>
      <div id="goose-app"></div><script type="module" src="/assets/src/site/main.ts"></script></body></html>` })
  })
  await page.goto(origin + search)
  const link = page.getByRole('link', { name: selected.title, exact: true })
  await link.waitFor()
  return { page, link, removeResult: () => { results = topics.filter(topic => topic.id !== selected.id) } }
}

async function openTopic(page, link, keyboard = true) {
  if (keyboard) {
    for (let i = 0; i < 60 && !await link.evaluate(el => el === document.activeElement); i++) {
      await page.keyboard.press('Tab')
    }
    assert.ok(await link.evaluate(el => el === document.activeElement))
    await page.keyboard.press('Enter')
  } else await link.click()
  await page.getByRole('heading', { name: selected.title, exact: true }).waitFor()
}

const focus = page => page.evaluate(() => document.activeElement.getAttribute('href') || document.activeElement.tagName)

test('Back restores the keyboard-opened result and Tab continues from it', async t => {
  const { page, link } = await openSearch(t)
  assert.equal(await focus(page), 'BODY')
  await openTopic(page, link)
  await page.goBack()
  await link.waitFor()
  const restored = await focus(page)
  await page.keyboard.press('Tab')
  const next = await focus(page)
  assert.deepEqual({ restored, next }, { restored: selected.url, next: topics[2].url })
})

test('mouse navigation leaves focus alone on Back', async t => {
  const { page, link } = await openSearch(t)
  await openTopic(page, link, false)
  await page.goBack()
  await link.waitFor()
  assert.equal(await focus(page), 'BODY')
})

test('a removed result leaves focus alone on Back', async t => {
  const { page, link, removeResult } = await openSearch(t)
  await openTopic(page, link)
  removeResult()
  await page.goBack()
  await page.getByRole('link', { name: topics[2].title, exact: true }).waitFor()
  assert.equal(await link.count(), 0)
  assert.equal(await focus(page), 'BODY')
})

test('Back leaves a newer choice of focus in the header alone', async t => {
  const { page, link } = await openSearch(t)
  await openTopic(page, link)
  const requested = Promise.withResolvers()
  const release = Promise.withResolvers()
  await page.route('**/search?q=library', async route => {
    requested.resolve()
    await release.promise
    await route.fallback()
  })
  const back = page.goBack()
  await requested.promise
  const headerSearch = page.getByRole('searchbox')
  try { await headerSearch.click() } finally { release.resolve() }
  await back
  await link.waitFor()
  assert.ok(await headerSearch.evaluate(el => el === document.activeElement))
})
