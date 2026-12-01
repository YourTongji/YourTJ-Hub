import assert from 'node:assert/strict'
import { test } from 'node:test'
import { fileURLToPath } from 'node:url'
import { chromium } from 'playwright'
import { createServer } from 'vite'

const layout = {
  site: { name: 'yourtj', brandType: 'text', brandText: 'yourtj' },
  viewer: { id: 0, isAuthenticated: false, adminPermissions: [] },
  sidebar: { main: [], resources: [], groups: [], categories: [] },
  footer: { links: [], primary: [] }, unread: {}, posting: {}, theme: { current: 'gf-light' },
}
const category = { id: 7, name: 'Library', description: 'Synthetic category', url: '/c/7' }
const ids = length => Array.from({ length }, (_, i) => i + 1)

function payload(page) {
  const topics = ids(20).map(n => {
    const id = (page - 1) * 20 + n
    return { id, title: 'Library topic ' + id, url: '/p/post/' + id, description: 'Synthetic post',
      author: { id: 1, username: 'fixture', avatarUrl: '' }, participants: [], categories: [],
      replyCount: 0, viewCount: 1, pinWeight: 0, contentType: 0, processStatus: 0 }
  })
  return { component: 'category.index', url: category.url, version: '1', layout, meta: { title: category.name },
    props: { category, sort: 'latest', tabs: [], topics, pagination: { page, nextPage: page + 1,
      hasNext: page < 4, nextUrl: page < 4 ? '/c/7?cursor=next-' + page * 20 : '' } } }
}

// Wait for a real intersection delivery after scrolling, including the frame in which the
// app can react. A negative request assertion before delivery would pass on either revision.
async function reachFooter(page, inside) {
  await page.locator('footer:has(a[rel=next])').evaluate((footer, inside) => new Promise(resolve => {
    const observer = new IntersectionObserver(entries => {
      if (!entries.some(entry => entry.isIntersecting === inside)) return
      observer.disconnect()
      requestAnimationFrame(() => requestAnimationFrame(resolve))
    }, { rootMargin: '480px 0px' })
    observer.observe(footer.parentElement)
    if (inside) footer.scrollIntoView({ block: 'center', behavior: 'instant' })
    else window.scrollTo({ top: 0, behavior: 'instant' })
  }), inside)
}

test('category pagination keeps the failed cursor until the reader retries', { timeout: 60000 }, async t => {
  const server = await createServer({ root: fileURLToPath(new URL('../', import.meta.url)), server: { host: '127.0.0.1', port: 0, open: false, hmr: false } })
  await server.listen()
  t.after(() => server.close())
  const origin = 'http://127.0.0.1:' + server.httpServer.address().port
  const browser = await chromium.launch()
  t.after(() => browser.close())
  const page = await browser.newPage({ viewport: { width: 1280, height: 730 }, locale: 'en-US', reducedMotion: 'reduce', serviceWorkers: 'block' })
  const cursors = []
  const failRetry = Promise.withResolvers()
  t.after(() => failRetry.resolve())
  await page.route('**/*', async route => {
    const url = new URL(route.request().url())
    if (url.origin !== origin) return route.abort()
    if (url.pathname.startsWith('/assets/')) return route.continue()
    if (url.pathname !== category.url) return route.fulfill({ status: 404 })
    if (route.request().isNavigationRequest()) {
      return route.fulfill({ contentType: 'text/html', body: `<!doctype html><html lang="en"><body>
        <script id="goose-payload" type="application/json">${JSON.stringify(payload(1))}</script>
        <div id="goose-app"></div><script type="module" src="/assets/src/site/main.ts"></script></body></html>` })
    }
    const cursor = url.searchParams.get('cursor')
    cursors.push(cursor)
    if (cursor === 'next-20') return route.fulfill({ json: payload(2) })
    if (cursor === 'next-60') return route.fulfill({ json: payload(4) })
    assert.equal(cursor, 'next-40')
    if (cursors.length === 2) return route.abort('internetdisconnected')
    if (cursors.length === 3) {
      await failRetry.promise
      return route.abort('internetdisconnected')
    }
    return route.fulfill({ json: payload(3) })
  })
  const rows = page.locator('[data-feed-id]')
  const loaded = () => rows.evaluateAll(list => list.map(el => Number(el.dataset.feedId)))
  const footer = page.locator('footer:has(a[rel=next])')
  const button = footer.getByRole('button')
  const notice = footer.locator('p.text-error')
  const frames = () => page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))))

  await page.goto(origin + category.url)
  await rows.last().waitFor()
  assert.deepEqual(await loaded(), ids(20))
  await reachFooter(page, true)
  await page.locator('[data-feed-id="40"]').waitFor()
  assert.deepEqual(await loaded(), ids(40))
  await reachFooter(page, false)
  await reachFooter(page, true)
  await notice.waitFor()
  await Promise.all([
    page.waitForRequest(req => new URL(req.url()).searchParams.get('cursor') === 'next-40'),
    button.click(),
  ])
  const anchor = page.getByRole('link', { name: 'Library topic 40', exact: true })
  const reading = () => anchor.evaluate(el => ({ top: el.getBoundingClientRect().top, scroll: window.scrollY, focused: document.activeElement === el }))
  await anchor.focus()
  const before = await reading()
  failRetry.resolve()
  await notice.waitFor()
  await frames()
  const after = await reading()
  assert.deepEqual(after, before)
  assert.ok(after.focused)
  assert.deepEqual(await loaded(), ids(40))
  assert.equal(await footer.locator('a[rel=next]').getAttribute('href'), '/c/7?cursor=next-40')
  assert.ok(await button.isEnabled())
  t.diagnostic(JSON.stringify({ before, after, notice: await notice.innerText(), button: await button.innerText(), cursors: [...cursors] }))

  await reachFooter(page, false)
  await reachFooter(page, true)
  assert.deepEqual(cursors, ['next-20', 'next-40', 'next-40'], 'scrolling back to the failed page must not silently send it again')
  await button.click()
  await page.locator('[data-feed-id="60"]').waitFor()
  assert.deepEqual(await loaded(), ids(60))
  assert.deepEqual(cursors, ['next-20', 'next-40', 'next-40', 'next-40'])
  assert.equal(await notice.count(), 0)
  await reachFooter(page, true)
  await page.locator('[data-feed-id="80"]').waitFor()
  assert.deepEqual(await loaded(), ids(80))
  assert.deepEqual(cursors, ['next-20', 'next-40', 'next-40', 'next-40', 'next-60'])
  assert.equal(await page.locator('a[rel=next]').count(), 0)
})
