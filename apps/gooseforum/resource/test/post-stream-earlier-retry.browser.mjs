import assert from 'node:assert/strict'
import { readFile } from 'node:fs/promises'
import { after, before, test } from 'node:test'
import { fileURLToPath } from 'node:url'
import { chromium } from 'playwright'
import { preview } from 'vite'

const deepLink = '/p/post/42/21'
const author = { id: 7, username: 'fixture', avatarUrl: '' }
const createdAt = '2026-01-01T00:00:00Z'
const range = (first, last) => Array.from({ length: last - first + 1 }, (_, i) => first + i)

function postWindow(first, last, total) {
  return {
    posts: range(first, last).map(postNo => ({
      id: 1000 + postNo, postNo, topicId: 42, author, createdAt, processStatus: 0,
      content: `Floor ${postNo}`, renderedContent: `<p>Floor ${postNo}</p>`,
    })),
    beforePostNo: first, afterPostNo: last, hasBefore: first > 1, hasAfter: last < total, total, maxPostNo: total,
  }
}

let server, browser, origin, entry
before(async () => {
  const root = new URL('../', import.meta.url)
  const manifest = JSON.parse(await readFile(new URL('static/dist/.vite/manifest.json', root), 'utf8'))
  entry = manifest['src/site/main.ts']
  server = await preview({ root: fileURLToPath(root), preview: { host: '127.0.0.1', port: 0, open: false } })
  origin = `http://127.0.0.1:${server.httpServer.address().port}`
  browser = await chromium.launch()
})
after(async () => { await browser?.close(); await server?.close() })

function topicDocument(total) {
  const payload = {
    component: 'topic.detail', url: deepLink, version: '1', meta: { title: 'Earlier replies' },
    layout: {
      site: { name: 'yourtj', brandType: 'text', brandText: 'yourtj' },
      viewer: { id: 0, isAuthenticated: false, adminPermissions: [] },
      sidebar: { main: [], resources: [], groups: [], categories: [] },
      footer: { links: [], primary: [] }, unread: {}, posting: {}, theme: { current: 'gf-light' },
    },
    props: {
      topic: { id: 42, contentType: 3, title: 'Earlier replies', description: '', author, createdAt,
        updatedAt: createdAt, categories: [], participants: [], replyCount: total - 1, maxPostNo: total, viewCount: 1 },
      permissions: { canPost: false }, hotTopics: [], postStream: postWindow(21, 40, total),
    },
  }
  return `<!doctype html><html lang="en" data-theme="gf-light"><head>
    ${entry.css.map(file => `<link rel="stylesheet" href="/assets/${file}">`).join('')}
    </head><body><script type="application/json" id="goose-payload">${JSON.stringify(payload)}</script>
    <div id="goose-app"></div><script type="module" src="/assets/${entry.file}"></script></body></html>`
}

async function deepLinkedFloorIsStable() {
  const target = document.querySelector('[data-post-no="21"]')
  if (!target || !window.scrollY) return false
  const top = target.getBoundingClientRect().top
  if (top < 0 || top >= innerHeight) return false
  for (let i = 0; i < 12; i++) {
    if (Math.abs(target.getBoundingClientRect().top - top) > 1) return false
    await new Promise(resolve => requestAnimationFrame(resolve))
  }
  return true
}

for (const mode of ['flat', 'tree']) {
  for (const total of [60, 40]) {
    test(`retry loads earlier replies from a floor link in ${mode} view (${total} floors)`, async t => {
      const page = await browser.newPage({ viewport: { width: 1280, height: 900 }, locale: 'en-US', serviceWorkers: 'block' })
      try {
        const requests = []
        await page.addInitScript(mode => localStorage.setItem('goose:post-view-mode', mode), mode)
        await page.route('**/*', route => {
          const url = new URL(route.request().url())
          if (url.origin !== origin) return route.abort()
          if (url.pathname === deepLink) return route.fulfill({ contentType: 'text/html', body: topicDocument(total) })
          if (url.pathname.startsWith('/assets/')) return route.continue()
          if (url.pathname !== '/api/forum/posts/window') return route.fulfill({ status: 404 })
          requests.push([url.searchParams.get('beforePostNo'), url.searchParams.get('afterPostNo')])
          if (requests.length === 1) return route.abort('connectionreset')
          const first = url.searchParams.has('afterPostNo') ? 41 : 1
          return route.fulfill({ json: { code: 0, result: postWindow(first, first + 19, total) } })
        })
        await page.goto(origin + deepLink)
        const floors = () => page.locator('[data-post-no]').evaluateAll(rows => rows.map(row => Number(row.dataset.postNo)))
        // Let deep-link scrolling settle before Playwright brings the earlier button into view.
        const earlier = page.getByRole('button', { name: 'Load earlier replies', exact: true })
        await earlier.waitFor()
        await t.waitFor(async () => {
          assert.ok(await page.evaluate(deepLinkedFloorIsStable), 'floor 21 must be visible and stable')
        }, { timeout: 30_000 })
        const selected = page.getByRole('button', { name: mode === 'tree' ? 'Tree' : 'Flat', exact: true, pressed: true })
        assert.equal(await selected.count(), 1)
        const retry = page.getByRole('button', { name: 'Retry loading replies', exact: true })
        const failed = page.waitForEvent('requestfailed', r => new URL(r.url()).pathname === '/api/forum/posts/window')
        await earlier.click()
        await failed
        assert.deepEqual(await floors(), range(21, 40))
        assert.deepEqual(requests, [['21', null]])
        await retry.waitFor({ timeout: 3000 })
        const failure = retry.locator('..').getByRole('status')
        assert.ok((await failure.innerText()).trim(), 'show the load error alongside its retry action')
        assert.equal(await page.getByText('Floor 31', { exact: true }).isVisible(), true)
        assert.ok(await retry.evaluate(button => {
          const box = button.getBoundingClientRect()
          return box.top >= 0 && box.bottom <= innerHeight
        }), 'the earlier-load retry must be visible where the reader requested the page')
        const retried = page.waitForResponse(r => new URL(r.url()).pathname === '/api/forum/posts/window')
        await retry.click()
        await retried
        assert.deepEqual(requests, [['21', null], ['21', null]])
        await page.locator('[data-post-no="1"]').waitFor()
        assert.deepEqual(await floors(), range(1, 40))
        assert.equal(await selected.count(), 1)
        assert.equal(await earlier.count(), 0)
        assert.equal(await retry.count(), 0)
      } finally { await page.close() }
    })
  }
}
