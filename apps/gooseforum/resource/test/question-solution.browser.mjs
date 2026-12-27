import assert from 'node:assert/strict'
import { after, before, test } from 'node:test'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { chromium } from 'playwright'
import { createServer } from 'vite'
let server, browser, origin
before(async () => {
  server = await createServer({ root: fileURLToPath(new URL('../', import.meta.url)), server: { host: '127.0.0.1', port: 0, open: false }, logLevel: 'error' })
  await server.listen()
  origin = `http://127.0.0.1:${server.httpServer.address().port}`
  browser = await chromium.launch()
})
after(async () => { await browser?.close(); await server?.close() })

for (const width of [320, 390, 1280]) {
  test(`question solution floors and category filters at ${width}px`, async () => {
    const page = await browser.newPage({ viewport: { width, height: 900 } })
    const errors = []
    page.on('pageerror', error => errors.push(error.message))
    let fail = false
    const requests = []
    await page.route('**/api/forum/posts/solution', route => {
      const body = route.request().postDataJSON()
      requests.push(body)
      return route.fulfill({ json: fail ? { code: 1, message: '保存失败', result: null } : { code: 0, result: { topicId: 42, solved: body.solved } } })
    })
    try {
      const url = `${origin}/assets/test/fixtures/browser/question-solution.html`
      await page.goto(url)
      const check = page.locator('#author [data-test="post-solution-check"]')
      const stamp = page.locator('#author [data-test="solution-stamp"]')
      const listBadge = page.locator('[data-feed-view] [data-test="question-badge"]').first()
      const preview = page.locator('#author [data-test="question-badge"]')
      await check.waitFor()
      assert.equal(await stamp.count(), 0)
      assert.equal(await listBadge.innerText(), '提问')
      assert.equal(await page.getByRole('link', { name: '已解决', exact: true }).getAttribute('href'), '/c/life/7/l/solved')
      assert.ok(await page.locator('.gf-home-topic-tabs').evaluate(el => el.scrollWidth <= el.clientWidth))
      await check.check()
      await stamp.waitFor()
      assert.deepEqual(requests[0], { postId: 43, solved: true })
      assert.equal(await listBadge.innerText(), '已解决')
      assert.equal(await preview.innerText(), '已解决')
      assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth))
      await page.waitForFunction(() => document.images.length > 0 && [...document.images].every(img => img.complete))
      await page.evaluate(() => Promise.all(document.getAnimations().filter(a => a.playState === 'running' && a.effect?.getTiming().iterations === 1).map(a => a.finished.catch(() => {}))))
      if (process.env.YOURTJ_SCREENSHOT_DIR) {
        await page.screenshot({ path: join(process.env.YOURTJ_SCREENSHOT_DIR, `1707-solved-${width}.png`) })
      }
      fail = true
      // The mock can reject before Playwright's uncheck() postcondition.
      // Click once and assert the intentional rollback after its error receipt.
      await check.click()
      await page.getByRole('alert').waitFor()
      assert.deepEqual(requests.slice(1), [{ postId: 43, solved: false }])
      assert.equal(await check.isChecked(), true)
      assert.equal(await stamp.count(), 1)
      assert.equal(await listBadge.innerText(), '已解决')
      assert.equal(await preview.innerText(), '已解决')
      fail = false
      await check.click()
      await stamp.waitFor({ state: 'detached' })
      assert.deepEqual(requests.slice(1), [
        { postId: 43, solved: false },
        { postId: 43, solved: false },
      ])
      assert.equal(await check.isChecked(), false)
      assert.equal(await page.getByRole('alert').count(), 0)
      assert.equal(await listBadge.innerText(), '提问')
      assert.equal(await preview.innerText(), '提问')
      await page.route('**/c/life/7/l/unsolved', route => route.fulfill({ json: {
        component: 'category.index', url: '/c/life/7/l/unsolved', version: '1.0',
        layout: { viewer: { id: 8, isAuthenticated: true } },
        props: { sort: 'unsolved', topics: [], pagination: { page: 1, nextPage: 0, hasNext: false, nextUrl: '' } },
      } }))
      await page.goto(url + '?sort=unsolved')
      assert.equal(await page.getByRole('link', { name: '未解决', exact: true }).getAttribute('aria-current'), 'page')
      await listBadge.waitFor()
      await page.locator('#author [data-test="post-solution-check"]').check()
      await page.locator('#author [data-test="solution-stamp"]').waitFor()
      await listBadge.waitFor({ state: 'detached' })
      assert.deepEqual(errors, [])
    } finally { await page.close() }
  })
}

test('post stream gates the solution checkbox and renders the stamp in flat and nested rows', async () => {
  const page = await browser.newPage({ viewport: { width: 390, height: 900 } })
  const errors = []
  page.on('pageerror', error => errors.push(error.message))
  const requests = []
  await page.route('**/api/forum/posts/solution', route => {
    const body = route.request().postDataJSON()
    requests.push(body)
    return route.fulfill({ json: { code: 0, result: { topicId: 42, solved: body.solved } } })
  })
  try {
    await page.goto(`${origin}/assets/test/fixtures/browser/post-solution-stream.html`)
    const stream = page.locator('#stream')
    await stream.locator('[data-test="post-solution-check"]').first().waitFor()
    assert.equal(await stream.locator('[data-test="post-solution-check"]').count(), 1)
    assert.equal(await stream.locator('[data-test="solution-stamp"]:visible').count(), 1)
    await stream.locator('[data-test="post-solution-check"]').check()
    await stream.locator('[data-test="solution-stamp"]:visible').nth(1).waitFor()
    assert.equal(await stream.locator('[data-test="solution-stamp"]:visible').count(), 2)
    assert.deepEqual(requests[0], { postId: 101, solved: true })
    assert.equal(await page.locator('#readonly [data-test="post-solution-check"]').count(), 0)
    assert.equal(await page.locator('#readonly [data-test="solution-stamp"]').count(), 1)
    const nested = page.locator('#nested')
    await nested.locator('[data-test="post-solution-check"]').waitFor()
    assert.equal(await nested.locator('[data-test="solution-stamp"]').count(), 1)
    await nested.locator('[data-test="post-solution-check"]').uncheck()
    await nested.locator('[data-test="solution-stamp"]').waitFor({ state: 'detached' })
    assert.deepEqual(requests.at(-1), { postId: 201, solved: false })
    assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth))
    assert.deepEqual(errors, [])
  } finally { await page.close() }
})

test('solution stamps keep narrow layouts stable at 320px', async () => {
  const page = await browser.newPage({ viewport: { width: 320, height: 900 } })
  const errors = []
  page.on('pageerror', error => errors.push(error.message))
  await page.route('**/api/forum/posts/solution', route => {
    const body = route.request().postDataJSON()
    return route.fulfill({ json: { code: 0, result: { topicId: 42, solved: body.solved } } })
  })
  try {
    await page.goto(`${origin}/assets/test/fixtures/browser/post-solution-stream.html`)
    const stream = page.locator('#stream')
    await stream.locator('[data-test="post-solution-check"]').waitFor()
    const overlap = await page.evaluate(() => {
      const stamp = [...document.querySelectorAll('#stream [data-test="solution-stamp"]')].find(el => el.offsetParent !== null)
      if (!stamp) return null
      const card = stamp.closest('article')
      const strip = card?.querySelector('[data-test="post-action-strip"]')
      if (!card || !strip) return null
      const s = stamp.getBoundingClientRect(), a = strip.getBoundingClientRect()
      return { stampRight: s.right, stripLeft: a.left }
    })
    assert.ok(overlap, 'expected a visible solution stamp inside a post card')
    assert.ok(overlap.stampRight <= overlap.stripLeft + 0.5, `stamp overlaps action strip: ${JSON.stringify(overlap)}`)
    const nested = page.locator('#nested')
    await nested.locator('[data-test="post-solution-check"]').waitFor()
    const header = nested.locator('.mb-2').first()
    const before = await header.boundingBox()
    await nested.locator('[data-test="post-solution-check"]').uncheck()
    await nested.locator('[data-test="solution-stamp"]').waitFor({ state: 'detached' })
    const after = await header.boundingBox()
    assert.equal(Math.round(after.height), Math.round(before.height))
    assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth))
    assert.deepEqual(errors, [])
  } finally { await page.close() }
})

for (const list of ['home', 'category']) {
  for (const sort of ['unsolved', 'solved']) {
    test(`reload ${list} offsets after leaving ${sort}`, async () => {
      const page = await browser.newPage()
      page.setDefaultTimeout(10000)
      page.setDefaultNavigationTimeout(90000)
      const pages = []
      const errors = []
      page.on('pageerror', error => errors.push(error.message))
      // Control "load more" explicitly, including the retry after a failed refresh.
      await page.addInitScript(() => {
        window.IntersectionObserver = class { observe() {} unobserve() {} disconnect() {} }
      })
      await page.route('**/*', async route => {
        const request = route.request()
        if (request.url().endsWith('/api/forum/posts/solution')) {
          const body = request.postDataJSON()
          assert.deepEqual(body, { postId: 43, solved: sort !== 'solved' })
          return route.fulfill({ json: { code: 0, result: { topicId: 42, solved: body.solved } } })
        }
        if (!request.headers()['x-goose-page']) return route.continue()
        const url = new URL(request.url())
        const first = list === 'home' ? '/?sort=' + sort : '/c/life/7/l/' + sort
        const n = Number(url.searchParams.get('page') || 1)
        url.searchParams.delete('page')
        assert.equal(url.pathname + url.search, first)
        pages.push(n)
        if (pages.length === 1 && n === 1) return route.fulfill({ status: 503, json: {} })
        const topics = (n === 1 ? Array.from({ length: 20 }, (_, i) => 43 + i) : [63]).map(id => ({
          id, contentType: 1, solved: sort === 'solved', title: '提问 ' + id, url: '/p/post/' + id,
          description: '', author: { id: 8, username: '梧桐树', avatarUrl: '/assets/test/fixtures/browser/topic-feed-art.svg' },
          participants: [], categories: [], replyCount: 2, viewCount: 1,
          processStatus: 0, activityText: '', lastUpdateTime: '2026-10-07T00:00:00Z', pinWeight: 0,
        }))
        return route.fulfill({ json: {
          component: list + '.index', url: first, version: '1.0',
          layout: { viewer: { id: 8, isAuthenticated: true, requiresEmailVerification: false } },
          props: {
            sort, actualSort: sort, topics, announcement: { enabled: false, html: '', items: [] },
            pagination: { page: n, nextPage: n + 1, hasNext: n === 1, nextUrl: n === 1 ? first + (list === 'home' ? '&' : '?') + 'page=2' : '' },
          },
        } })
      })
      try {
        await page.goto(`${origin}/assets/test/fixtures/browser/question-solution.html?sort=${sort}&list=${list}`)
        await page.locator('[data-feed-id="61"]').waitFor()
        const check = page.locator('#author [data-test="post-solution-check"]')
        if (sort === 'solved') await check.uncheck()
        else await check.check()
        await page.locator('[data-feed-id="42"]').waitFor({ state: 'detached' })
        await page.getByText('自动加载失败，可以稍后重试。').waitFor()
        const more = page.getByRole('button', { name: '加载更多', exact: true })
        await more.click()
        await page.locator('[data-feed-id="62"]').waitFor()
        await more.click()
        await page.locator('[data-feed-id="63"]').waitFor()
        assert.deepEqual(pages, [1, 1, 2])
        assert.deepEqual(await page.locator('[data-feed-id]').evaluateAll(rows => rows.map(row => Number(row.dataset.feedId))), Array.from({ length: 21 }, (_, i) => 43 + i))
        assert.deepEqual(errors, [])
      } finally { await page.close() }
    })
  }
}
