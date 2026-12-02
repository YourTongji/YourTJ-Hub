import assert from 'node:assert/strict'
import { readFile } from 'node:fs/promises'
import { after, before, test } from 'node:test'
import { fileURLToPath } from 'node:url'
import { chromium } from 'playwright'
import { preview } from 'vite'

const deepLink = '/p/post/42/41'
const author = { id: 7, username: 'reader', avatarUrl: '' }
const createdAt = '2026-01-01T00:00:00Z'
const floorNumbers = (first, last) => Array.from({ length: last - first + 1 }, (_, i) => first + i)

function postWindow(first, last) {
  const posts = floorNumbers(first, last).map(postNo => ({
    id: 1000 + postNo, topicId: 42, postNo, author, createdAt, processStatus: 0,
    content: `Floor ${postNo}`, renderedContent: `<p>Floor ${postNo}</p>`,
    // Each leading floor moves under its newly loaded parent in tree view.
    replyToPostId: postNo === 41 || postNo === 21 ? 1000 + postNo - 2 : undefined,
  }))
  return { posts, beforePostNo: first, afterPostNo: last, hasBefore: first > 1, hasAfter: last < 60, total: 60, maxPostNo: 60 }
}

let server, browser, origin, documentHtml
before(async () => {
  const root = new URL('../', import.meta.url)
  const manifest = JSON.parse(await readFile(new URL('static/dist/.vite/manifest.json', root), 'utf8'))
  const entry = manifest['src/site/main.ts']
  const payload = {
    component: 'topic.detail', url: deepLink, version: '1', meta: { title: 'Earlier floors' },
    layout: {
      site: { name: 'yourtj', brandType: 'text', brandText: 'yourtj' },
      viewer: { id: 0, isAuthenticated: false, adminPermissions: [] },
      sidebar: { main: [], resources: [], groups: [], categories: [] },
      footer: { links: [], primary: [] }, unread: {}, posting: {}, theme: { current: 'gf-light' },
    },
    props: {
      topic: { id: 42, contentType: 3, title: 'Earlier floors', description: '', author, createdAt,
        updatedAt: createdAt, categories: [], participants: [], replyCount: 59, maxPostNo: 60, viewCount: 1 },
      permissions: { canPost: false }, hotTopics: [], postStream: postWindow(41, 60),
    },
  }
  documentHtml = `<!doctype html><html lang="en" data-theme="gf-light"><head>
    ${entry.css.map(file => `<link rel="stylesheet" href="/assets/${file}">`).join('')}
    </head><body><script type="application/json" id="goose-payload">${JSON.stringify(payload)}</script>
    <div id="goose-app"></div><script type="module" src="/assets/${entry.file}"></script></body></html>`
  server = await preview({ root: fileURLToPath(root), preview: { host: '127.0.0.1', port: 0, open: false } })
  origin = `http://127.0.0.1:${server.httpServer.address().port}`
  browser = await chromium.launch()
})
after(async () => { await browser?.close(); await server?.close() })

function viewportFloors() {
  return [...document.querySelectorAll('[data-post-no]')].flatMap(element => {
    const { top, bottom } = element.getBoundingClientRect()
    return top < innerHeight && bottom > 0 ? [{ floor: Number(element.dataset.postNo), top }] : []
  })
}

for (const { mode, settled } of [
  { mode: 'flat', settled: true }, { mode: 'tree', settled: true },
  { mode: 'flat', settled: false }, { mode: 'tree', settled: false },
]) {
  test(`deep link retains the reading floor in ${mode} view (${settled ? 'settled' : 'immediate'} click)`, async t => {
    const page = await browser.newPage({ viewport: { width: 1280, height: 900 }, locale: 'en-US' })
    try {
      const cursors = []
      await page.addInitScript(mode => localStorage.setItem('goose:post-view-mode', mode), mode)
      await page.route('**/*', route => {
        const url = new URL(route.request().url())
        if (url.origin !== origin) return route.abort()
        if (url.pathname === deepLink) return route.fulfill({ contentType: 'text/html', body: documentHtml })
        if (url.pathname === '/api/forum/posts/window') {
          const cursor = Number(url.searchParams.get('beforePostNo'))
          cursors.push(cursor)
          if (cursor === 41 || cursor === 21) {
            return route.fulfill({ json: { code: 0, result: postWindow(cursor - 20, cursor - 1) } })
          }
        }
        if (url.pathname.startsWith('/assets/')) return route.continue()
        return route.fulfill({ status: 404 })
      })
      await page.goto(origin + deepLink)
      await page.locator('[data-post-no="41"]').waitFor()
      await page.evaluate(() => document.fonts.ready)
      await page.waitForFunction(() => {
        const target = document.querySelector('[data-post-no="41"]')
        return target && Math.abs(target.getBoundingClientRect().top - 160) < 2
      })
      if (settled) {
        // Allow the deep-link rail's eight stable frames to elapse before clicking.
        await page.evaluate(async () => {
          for (let frame = 0; frame < 12; frame++) {
            await new Promise(resolve => requestAnimationFrame(resolve))
          }
        })
      }
      const selected = page.getByRole('button', { name: mode === 'tree' ? 'Tree' : 'Flat', exact: true, pressed: true })
      assert.equal(await selected.count(), 1)
      const earlier = page.getByRole('button', { name: 'Load earlier replies', exact: true })
      for (const first of [41, 21]) {
        await earlier.scrollIntoViewIfNeeded()
        const before = await page.evaluate(viewportFloors)
        const anchor = before.find(row => row.floor === first)
        assert.ok(anchor, `#${first} must be visible alongside the earlier replies control`)
        await earlier.click()
        await page.locator(`[data-post-no="${first - 20}"]`).waitFor()
        await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))))
        const rows = page.locator('[data-post-no]')
        const floors = await rows.evaluateAll(elements => elements.map(el => Number(el.dataset.postNo)))
        const after = await page.evaluate(viewportFloors)
        const top = await page.locator(`[data-post-no="${first}"]`).evaluate(el => el.getBoundingClientRect().top)
        t.diagnostic(JSON.stringify({ mode, first, before, after, anchorTop: [anchor.top, top] }))
        assert.deepEqual([...floors].sort((a, b) => a - b), floorNumbers(first - 20, 60))
        const parent = page.locator(`[data-post-no="${first - 2}"] [data-post-no="${first}"]`)
        assert.equal(await parent.count(), mode === 'tree' ? 1 : 0)
        assert.ok(Math.abs(top - anchor.top) <= 2, `#${first} moved from ${anchor.top} to ${top}px`)
      }
      assert.equal(await selected.count(), 1)
      assert.deepEqual(cursors, [41, 21])
      assert.equal(await earlier.count(), 0)
    } finally { await page.close() }
  })
}
