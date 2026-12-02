import assert from 'node:assert/strict'
import { readFile } from 'node:fs/promises'
import { after, before, test } from 'node:test'
import { fileURLToPath } from 'node:url'
import { chromium } from 'playwright'
import { preview } from 'vite'

const topic = '/p/post/42'
const legacy = topic + '#post-7042'
const modern = topic + '/42'
const author = { id: 7, username: 'fixture', avatarUrl: '' }
const createdAt = '2026-01-01T00:00:00Z'
let entry, browser, server, origin

function postWindow(first) {
  const posts = Array.from({ length: 20 }, (_, i) => {
    const postNo = first + i
    const content = 'Synthetic floor ' + postNo
    const link = postNo === 2 ? `<a href="${legacy}">See earlier discussion</a> <a href="${topic}#post-7009">See floor nine</a>`
      : postNo === 42 ? `<a href="${modern}#post-7009">See floor nine</a>` : ''
    return { id: 7000 + postNo, topicId: 42, postNo, author, createdAt, processStatus: 0,
      content, renderedContent: `<p>${content}</p>${link}` }
  })
  return { posts, beforePostNo: first, afterPostNo: first + 19, hasBefore: first > 1,
    hasAfter: first + 19 < 61, total: 61, maxPostNo: 61 }
}

function pagePayload(path) {
  return {
    component: 'topic.detail', url: path, version: '1', meta: { title: 'Floor links' },
    layout: {
      site: { name: 'yourtj', brandType: 'text', brandText: 'yourtj' },
      viewer: { id: 0, isAuthenticated: false, adminPermissions: [] },
      sidebar: { main: [], resources: [], groups: [], categories: [] },
      footer: { links: [], primary: [] }, unread: {}, posting: {}, theme: { current: 'gf-light' },
    },
    props: {
      topic: { id: 42, contentType: 3, title: 'Floor links', description: '', author, createdAt,
        updatedAt: createdAt, categories: [], participants: [], replyCount: 60, maxPostNo: 61, viewCount: 1 },
      permissions: { canPost: false }, hotTopics: [], postStream: postWindow(path === modern ? 42 : 1),
    },
  }
}

before(async () => {
  const root = new URL('../', import.meta.url)
  const manifest = JSON.parse(await readFile(new URL('static/dist/.vite/manifest.json', root), 'utf8'))
  entry = manifest['src/site/main.ts']
  server = await preview({ root: fileURLToPath(root), preview: { host: '127.0.0.1', port: 0, open: false } })
  origin = `http://127.0.0.1:${server.httpServer.address().port}`
  browser = await chromium.launch()
})
after(async () => { await browser?.close(); await server?.close() })

async function openTopic(t, url, holdLookup, holdEarlier) {
  const page = await browser.newPage({ viewport: { width: 1280, height: 900 }, serviceWorkers: 'block' })
  t.after(() => page.close())
  const lookups = []
  await page.route('**/*', async route => {
    const url = new URL(route.request().url())
    if (url.origin !== origin) return route.abort()
    if (url.pathname === topic || url.pathname === modern) {
      const payload = pagePayload(url.pathname)
      if (!route.request().isNavigationRequest()) return route.fulfill({ json: payload })
      return route.fulfill({ contentType: 'text/html', body: `<!doctype html><html><head>
        ${entry.css.map(css => `<link rel="stylesheet" href="/assets/${css}">`).join('')}</head><body>
        <script id="goose-payload" type="application/json">${JSON.stringify(payload)}</script>
        <div id="goose-app"></div><script type="module" src="/assets/${entry.file}"></script></body></html>` })
    }
    if (url.pathname === '/api/forum/posts/window') {
      const query = url.searchParams
      lookups.push(query.get('anchorPostId'))
      if (query.get('anchorPostId') === '7042' && query.get('topicId') === '42') {
        await holdLookup
        return route.fulfill({ json: { code: 0, result: postWindow(42) } })
      }
      if (query.get('anchorPostId') === '7009') {
        return route.fulfill({ json: { code: 0, result: postWindow(1) } })
      }
      if (holdEarlier && query.get('beforePostNo') === '42') {
        await holdEarlier
        return route.fulfill({ json: { code: 0, result: postWindow(22) } })
      }
    }
    if (url.pathname.startsWith('/assets/')) return route.continue()
    return route.fulfill({ status: 404 })
  })
  await page.goto(origin + url)
  return { page, lookups }
}

async function expectReadingFloor(t, page, floor) {
  const id = 'post-' + (7000 + floor)
  const target = page.locator(`#${id}[data-post-no="${floor}"]`)
  await target.waitFor({ timeout: 4000 })
  const top = await target.evaluate(async element => {
    const deadline = performance.now() + 4000
    let stableFrames = 0
    while (performance.now() < deadline) {
      await new Promise(resolve => requestAnimationFrame(resolve))
      const top = element.getBoundingClientRect().top
      stableFrames = element.isConnected && Math.abs(top - 160) <= 2 ? stableFrames + 1 : 0
      if (stableFrames === 12) return top
    }
    throw new Error('Floor did not settle at the reading position')
  })
  assert.ok((await target.innerText()).includes('Synthetic floor ' + floor))
  t.diagnostic(JSON.stringify({ id, floor, top }))
}

for (const url of [legacy, modern, modern + '#post-7042']) {
  test(`open ${url} directly`, async t => {
    const { page, lookups } = await openTopic(t, url)
    await expectReadingFloor(t, page, 42)
    assert.deepEqual(lookups, url === legacy ? ['7042'] : [])
  })
}

test('follow an old link to an unloaded floor within the current topic', async t => {
  const { page, lookups } = await openTopic(t, topic)
  await page.getByRole('link', { name: 'See earlier discussion' }).click()
  await expectReadingFloor(t, page, 42)
  assert.deepEqual(lookups, ['7042'])
})

test('a late ID lookup keeps the more recently selected floor', async t => {
  const held = Promise.withResolvers()
  const { page, lookups } = await openTopic(t, topic, held.promise)
  const isLookup = request => new URL(request.url()).searchParams.get('anchorPostId') === '7042'
  const started = page.waitForRequest(isLookup)
  try {
    await page.getByRole('link', { name: 'See earlier discussion' }).click()
    await started
    await page.getByRole('link', { name: 'See floor nine' }).click()
    await expectReadingFloor(t, page, 9)
    const finished = page.waitForEvent('requestfinished', isLookup)
    held.resolve()
    await finished
    await expectReadingFloor(t, page, 9)
    assert.deepEqual(lookups, ['7042'])
  } finally { held.resolve() }
})

test('a late earlier page cannot mutate the newly anchored window', async t => {
  const held = Promise.withResolvers()
  const { page } = await openTopic(t, modern, undefined, held.promise)
  const isEarlier = request => new URL(request.url()).searchParams.get('beforePostNo') === '42'
  try {
    await expectReadingFloor(t, page, 42)
    const started = page.waitForRequest(isEarlier)
    await page.getByRole('button', { name: /加载更早|load earlier/i }).click()
    await started
    await page.getByRole('link', { name: 'See floor nine' }).click()
    await expectReadingFloor(t, page, 9)
    const finished = page.waitForEvent('requestfinished', isEarlier)
    held.resolve()
    await finished
    await expectReadingFloor(t, page, 9)
    assert.equal(await page.locator('#post-7031').count(), 0)
  } finally { held.resolve() }
})
