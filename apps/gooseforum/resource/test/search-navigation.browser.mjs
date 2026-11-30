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
const author = { id: 7, username: 'fixture', avatarUrl: '' }

function searchPage(url) {
  const query = url.searchParams.get('q')
  const scope = url.searchParams.get('scope')
  const page = Number(url.searchParams.get('page') || 1)
  const title = `${query} result on page ${page}`
  const next = new URL(url)
  next.searchParams.set('page', '2')
  return {
    component: 'search.index', version: '1', layout, url: url.pathname + url.search, meta: { title },
    props: {
      query, scope, total: 11, totalPages: 2, usersTotal: 0, categoriesTotal: 0, coursesTotal: 0,
      topics: [{ id: 42, title, description: 'Synthetic topic', author, participants: [], categories: [],
        url: '/p/post/42', replyCount: 0, viewCount: 1, processStatus: 0, contentType: 0 }],
      pagination: { page, hasNext: page === 1, nextUrl: next.pathname + next.search },
    },
  }
}

test('going back to a paginated search restores its submitted query in the form', async t => {
  const server = await createServer({ root: fileURLToPath(new URL('../', import.meta.url)), server: { host: '127.0.0.1', port: 0, open: false, hmr: false } })
  await server.listen()
  t.after(() => server.close())
  const origin = `http://127.0.0.1:${server.httpServer.address().port}`
  const browser = await chromium.launch()
  t.after(() => browser.close())
  const page = await browser.newPage({ serviceWorkers: 'block' })

  await page.route('**/*', route => {
    const url = new URL(route.request().url())
    if (url.origin !== origin) return route.abort()
    if (url.pathname.startsWith('/assets/')) return route.continue()
    if (url.pathname !== '/search') return route.fulfill({ status: 404 })
    const payload = searchPage(url)
    if (!route.request().isNavigationRequest()) return route.fulfill({ json: payload })
    return route.fulfill({ contentType: 'text/html', body: `<!doctype html><html lang="en"><body>
      <script id="goose-payload" type="application/json">${JSON.stringify(payload)}</script>
      <div id="goose-app"></div><script type="module" src="/assets/src/site/main.ts"></script></body></html>` })
  })

  await page.goto(origin + '/search?q=library&scope=topics')
  const input = page.locator('.gf-page-header input[name="q"]')
  await page.locator('a[rel="next"]').click()
  const library = page.getByRole('link', { name: 'library result on page 2', exact: true })
  await library.waitFor()
  const secondPage = page.url()
  await input.fill('garden')
  await input.press('Enter')
  await page.getByRole('link', { name: 'garden result on page 1', exact: true }).waitFor()

  await page.goBack()
  await library.waitFor()
  assert.equal(page.url(), secondPage)
  assert.equal(await input.inputValue(), 'library')

  await page.goForward()
  await page.getByRole('link', { name: 'garden result on page 1', exact: true }).waitFor()
  assert.equal(await input.inputValue(), 'garden')
})
