import assert from 'node:assert/strict'
import { after, before, test } from 'node:test'
import { readFile } from 'node:fs/promises'
import { fileURLToPath } from 'node:url'
import { chromium } from 'playwright'
import { preview } from 'vite'

let server, browser, origin, siteEntry
before(async () => {
  const manifest = JSON.parse(await readFile(new URL('../static/dist/.vite/manifest.json', import.meta.url), 'utf8'))
  siteEntry = '/assets/' + manifest['src/site/main.ts'].file
  server = await preview({ root: fileURLToPath(new URL('../', import.meta.url)), preview: { host: '127.0.0.1', port: 0, open: false } })
  origin = 'http://127.0.0.1:' + server.httpServer.address().port
  browser = await chromium.launch()
})
after(async () => { await browser?.close(); await server?.close() })

function searchPayload(url, unavailable = false) {
  const query = url.searchParams.get('q')
  const page = Number(url.searchParams.get('page') || 1)
  const title = `${query} result ${page}`
  const topics = unavailable ? [] : [{
    id: 42, title, url: '/p/post/42', description: 'Synthetic topic',
    author: { id: 7, username: 'fixture', avatarUrl: '' },
    participants: [], categories: [], replyCount: 0, viewCount: 1, processStatus: 0, contentType: 0,
  }]
  return {
    component: 'search.index', version: '1', url: url.pathname + url.search, meta: { title },
    layout: { site: { name: 'yourtj', brandType: 'text', brandText: 'yourtj' }, viewer: { id: 0, isAuthenticated: false, adminPermissions: [] },
      sidebar: { main: [], resources: [], groups: [], categories: [] }, footer: { links: [], primary: [] }, unread: {}, posting: {}, theme: { current: 'gf-light' } },
    props: { query, scope: 'all', topics, users: [], courses: [],
      categories: [], categoriesTotal: 0,
      usersTotal: 0, coursesTotal: 0, total: unavailable ? 0 : 11, totalPages: unavailable ? 0 : 2,
      searchUnavailable: unavailable, pagination: { page, hasNext: page === 1, nextUrl: '/search?q=' + query + '&page=2' } },
  }
}

async function beginSlowSearch(t, { oldFails, newUnavailable = false }) {
  const tab = await browser.newPage({ locale: 'en-US', serviceWorkers: 'block' })
  t.after(() => tab.close())
  const requests = []
  const documents = []
  const started = Promise.withResolvers()
  const release = Promise.withResolvers()
  const delivered = Promise.withResolvers()
  await tab.route('**/*', async route => {
    const request = route.request()
    const url = new URL(request.url())
    if (url.origin !== origin) return route.abort()
    if (url.pathname.startsWith('/assets/')) return route.continue()
    if (url.pathname !== '/search') return route.fulfill({ status: 404 })
    const query = url.searchParams.get('q')
    if (request.isNavigationRequest()) {
      documents.push(query)
      const payload = searchPayload(url, query === 'old' && oldFails)
      return route.fulfill({ contentType: 'text/html', body: `<!doctype html><html lang="en"><body>
        <script id="goose-payload" type="application/json">${JSON.stringify(payload)}</script>
        <div id="goose-app"></div><script type="module" src="${siteEntry}"></script></body></html>` })
    }
    requests.push([query, Number(url.searchParams.get('page') || 1)])
    if (query === 'old') {
      started.resolve()
      await release.promise
      if (oldFails) await route.fulfill({ status: 503 })
      else await route.fulfill({ json: searchPayload(url) })
      delivered.resolve()
      return
    }
    await route.fulfill({ json: searchPayload(url, query === 'new' && newUnavailable) })
  })

  await tab.goto(origin + '/search?q=start')
  const field = tab.locator('.gf-page-header input[name="q"]')
  await field.fill('old')
  await field.press('Enter')
  await started.promise
  return { tab, field, requests, documents, release: release.resolve, delivered: delivered.promise }
}

for (const oldFails of [false, true]) {
  for (const newUnavailable of [false, true]) {
    test(`late ${oldFails ? 'failure' : 'success'} preserves the newer ${newUnavailable ? 'search error' : 'results and pagination'}`, { timeout: 90000 }, async t => {
      const { tab, field, requests, documents, release, delivered } = await beginSlowSearch(t, { oldFails, newUnavailable })
      await field.fill('new')
      await field.press('Enter')
      const result = tab.getByText('new result 1', { exact: true })
      const error = tab.getByText('Search unavailable', { exact: true })
      await (newUnavailable ? error : result).waitFor()

      release()
      await delivered
      await tab.waitForLoadState('networkidle')
      assert.deepEqual(documents, ['start'], 'a superseded request must not replace the document')
      assert.equal(new URL(tab.url()).searchParams.get('q'), 'new')
      assert.equal(await field.inputValue(), 'new')
      assert.equal(await result.isVisible(), !newUnavailable)
      assert.equal(await error.isVisible(), newUnavailable)

      const next = tab.locator('footer a[rel=next]')
      if (newUnavailable) {
        assert.equal(await next.count(), 0)
        return
      }
      assert.equal(await next.getAttribute('href'), '/search?q=new&page=2')
      await next.click()
      await tab.getByText('new result 2', { exact: true }).waitFor()
      assert.deepEqual(requests, [['old', 1], ['new', 1], ['new', 2]])
    })
  }
}

test('the current search still falls back to a document when its page fetch fails', { timeout: 90000 }, async t => {
  const { tab, documents, release } = await beginSlowSearch(t, { oldFails: true })
  release()
  await tab.waitForURL('**/search?q=old')
  await tab.getByText('Search unavailable', { exact: true }).waitFor()
  assert.deepEqual(documents, ['start', 'old'])
})

for (const [kind, path] of [
  ['unavailable', '/search?q=start'],
  ['unavailable', '/search?scope=topics&page=1&q=start'],
  ['partial', '/search?q=start'],
  ['healthy', '/search?q=start'],
]) {
  test(`re-submitting the same query after ${kind} search: ${path}`, { timeout: 15000 }, async t => {
    const tab = await browser.newPage({ locale: 'en-US', serviceWorkers: 'block' })
    t.after(() => tab.close())
    let fetches = 0
    let documents = 0
    const release = Promise.withResolvers()
    t.after(() => release.resolve())
    await tab.route('**/*', async route => {
      const request = route.request()
      const url = new URL(request.url())
      if (url.origin !== origin) return route.abort()
      if (url.pathname.startsWith('/assets/')) return route.continue()
      if (url.pathname !== '/search') return route.fulfill({ status: 404 })
      const payload = searchPayload(url, request.isNavigationRequest() && kind === 'unavailable')
      payload.props.scope = url.searchParams.get('scope') || 'all'
      if (!request.isNavigationRequest()) {
        fetches++
        await release.promise
        payload.props.topics[0].title = 'Recovered topic'
        return route.fulfill({ json: payload })
      }
      documents++
      if (kind === 'partial') payload.props.failedScopes = ['courses']
      return route.fulfill({ contentType: 'text/html', body: `<!doctype html><html lang="en"><body>
        <script id="goose-payload" type="application/json">${JSON.stringify(payload)}</script>
        <div id="goose-app"></div><script type="module" src="${siteEntry}"></script></body></html>` })
    })

    // Query parameter order and an explicit first page must not create a second history entry.
    await tab.goto(origin + path)
    const field = tab.locator('.gf-page-header input[name="q"]')
    await field.waitFor()
    const historyLength = await tab.evaluate(() => history.length)
    if (kind === 'healthy') {
      await field.press('Enter')
      await tab.waitForLoadState('networkidle')
      assert.equal(fetches, 0)
      assert.equal(await tab.getByText('start result 1', { exact: true }).isVisible(), true)
      return
    }
    const retryRequest = tab.waitForRequest(req => req.headers()['x-goose-page'] !== undefined, { timeout: 3000 })
    await field.press('Enter')
    assert.equal((await retryRequest).url(), origin + path)
    await field.press('Enter')
    release.resolve()
    await tab.getByText('Recovered topic', { exact: true }).waitFor()
    assert.equal(fetches, 1, 'a second click must not duplicate an in-flight retry')
    assert.equal(documents, 1, 'retry must not reload the document')
    assert.equal(tab.url(), origin + path)
    assert.equal(await tab.evaluate(() => history.length), historyLength)
    assert.equal(await field.inputValue(), 'start')
  })
}
