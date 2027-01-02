import assert from 'node:assert/strict'
import { mkdir, readFile } from 'node:fs/promises'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { after, before, test } from 'node:test'
import { chromium } from 'playwright'
import { createServer } from 'vite'

let server, browser, origin
const fixture = JSON.parse(await readFile(new URL('../../../../packages/api-contract/fixtures/academy-courses.json', import.meta.url)))
const section = fixture.result.items[0].options[0].classes[0]
Object.assign(section, { term: '示例学期', campus: '示例校区', classCode: '001-A', schedule: '星期二 3–4 节' })
before(async () => {
  server = await createServer({ root: fileURLToPath(new URL('../', import.meta.url)), server: { host: '127.0.0.1', port: 0, open: false } })
  await server.listen()
  origin = 'http://127.0.0.1:' + server.httpServer.address().port
  browser = await chromium.launch()
})
after(async () => { await browser?.close(); await server?.close() })

for (const width of [375, 1280]) {
  test('Academy teacher and section filters at ' + width, { timeout: 40000 }, async () => {
    const page = await browser.newPage({ viewport: { width, height: 920 } })
    page.setDefaultTimeout(10000)
    const payload = {
      component: 'course.index', version: '1', url: '/courses?keyword=编程&lang=zh', meta: { locale: 'zh' },
      layout: {
        site: { name: 'yourtj', brandType: 'text', brandText: 'yourtj' }, viewer: { id: 0, isAuthenticated: false, adminPermissions: [] },
        sidebar: { main: [], resources: [], groups: [], categories: [] }, footer: { links: [], primary: [] },
        unread: {}, posting: {}, theme: { current: 'gf-light' },
      },
      props: { query: { keyword: '编程', page: 1, size: 15 }, courses: [],
        pagination: { page: 1, hasNext: false }, departments: [], terms: [], campuses: [], bookmarkedCourseIDs: [] },
    }
    const requests = []
    try {
      await page.route('**/*', route => {
        const url = new URL(route.request().url())
        if (url.origin !== origin) return route.abort()
        if (url.pathname === '/courses') return route.fulfill({ contentType: 'text/html', body:
          `<!doctype html><html lang="zh"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><body><script type="application/json" id="goose-payload">${JSON.stringify(payload)}</script><div id="goose-app"></div><script type="module" src="/assets/src/site/main.ts"></script></body></html>` })
        if (url.pathname === '/api/forum/academy/courses') return route.fulfill({ json: fixture })
        if (url.pathname === '/api/forum/academy/reviews') {
          requests.push(Object.fromEntries(url.searchParams))
          const text = url.searchParams.get('scope') === 'section' ? '本班示例评价' : '教师历年示例评价'
          return route.fulfill({ json: { code: 0, result: { total: 1, list: [
            { id: 1, author: { label: '匿名' }, rating: 4, content: text, createdAt: '2026-12-20T00:00:00Z' },
          ] } } })
        }
        if (url.pathname.startsWith('/api/')) return route.fulfill({ json: { code: 0, result: {} } })
        return route.continue()
      })
      await page.goto(origin + payload.url)
      const panel = page.locator('section[aria-label="按老师比较"]')
      await panel.getByRole('button', { name: /编程/ }).click()
      await panel.getByRole('button', { name: '李明', exact: true }).click()
      await panel.getByText('教师历年示例评价').waitFor()
      assert.equal(requests[0].teacherId, '1')
      await panel.locator('summary').click()
      await panel.getByRole('button', { name: '本班评价', exact: true }).click()
      await panel.getByText('本班示例评价').waitFor()
      assert.equal(requests[1].sectionId, '1')
      assert.equal(requests[1].teacherId, undefined)
      assert.equal(await panel.getByText('教师历年示例评价').count(), 0)
      assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth + 1))
      const dir = process.env.YOURTJ_ACADEMY_EVIDENCE_DIR
      if (dir) {
        await mkdir(dir, { recursive: true })
        await page.evaluate(() => window.scrollTo({ top: 0, behavior: 'instant' }))
        await page.screenshot({ path: join(dir, 'academy-' + width + '.png'), fullPage: true, animations: 'disabled' })
      }
    } finally { await page.close() }
  })
}

test('multi-class review keeps the draft and requires a fresh target after a roster conflict', { timeout: 40000 }, async () => {
    const page = await browser.newPage()
    page.setDefaultTimeout(8000)
    const { result: course } = JSON.parse(await readFile(new URL('../../../../packages/api-contract/fixtures/course-detail-success.json', import.meta.url)))
    course.id = 1
    course.offerings = [1, 2].map(id => ({ ...course.offerings[0], id }))
    const payload = {
      component: 'course.detail', version: '1', url: '/courses/1?writeReview=1&lang=zh', meta: { locale: 'zh' },
      layout: {
        site: { name: 'yourtj', brandType: 'text', brandText: 'yourtj' }, viewer: { id: 7, isAuthenticated: true, adminPermissions: [] },
        sidebar: { main: [], resources: [], groups: [], categories: [] }, footer: { links: [], primary: [] },
        unread: {}, posting: {}, theme: { current: 'gf-light' },
      },
      props: { course, related: [], reviews: [], templates: [] },
    }
    let reads = 0
    const targets = []
    try {
      await page.route('**/*', route => {
        const url = new URL(route.request().url())
        if (url.origin !== origin) return route.abort()
        if (url.pathname === '/courses/1') return route.fulfill({ contentType: 'text/html', body:
          `<!doctype html><html lang="zh"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><body><script type="application/json" id="goose-payload">${JSON.stringify(payload)}</script><div id="goose-app"></div><script type="module" src="/assets/src/site/main.ts"></script></body></html>` })
        if (url.pathname === '/api/forum/academy/courses') {
          if (++reads === 1) return route.fulfill({ status: 503, json: { code: 1 } })
          const roster = structuredClone(fixture)
          roster.result.items[0].options[0].classes[0].batchId = reads
          return route.fulfill({ json: roster })
        }
        if (url.pathname === '/api/forum/course-reviews' && route.request().method() === 'POST') {
          targets.push(route.request().postDataJSON().target)
          return route.fulfill({ status: 409, json: { code: 1, messageCode: targets.length === 1 ? 'review.rosterChanged' : 'review.duplicate' } })
        }
        if (url.pathname.startsWith('/api/')) return route.fulfill({ json: { code: 0, result: { list: [], total: 0 } } })
        return route.continue()
      })
      await page.goto(origin + payload.url)
      const offerings = page.locator('input[name="review-offering"]')
      await offerings.first().waitFor()
      assert.equal(await offerings.count(), 2)
      assert.equal(await page.locator('input[name="review-offering"]:checked').count(), 0)
      await offerings.first().check()
      const retry = page.getByRole('button', { name: '重新加载', exact: true }).last()
      await retry.waitFor()
      const submit = page.getByRole('button', { name: '提交评价', exact: true })
      assert.equal(await submit.isDisabled(), true)
      await retry.click()
      const target = page.locator('select').filter({ hasText: '李明' })
      await target.waitFor()
      await page.getByRole('radiogroup').getByRole('radio').last().click()
      const editor = page.locator('.vditor [contenteditable=true]:visible').first()
      await editor.fill('课堂练习很实用')
      await submit.click()
      await page.getByText(/草稿已保留/).waitFor()
      await target.waitFor()
      assert.equal(await target.evaluate(el => el.selectedIndex), 0)
      assert.match(await editor.innerText(), /课堂练习很实用/)
      await target.selectOption({ label: '李明' })
      await submit.click()
      await page.getByText(/你已评价过该开课实例/).waitFor()
      assert.deepEqual(targets.map(t => t.batchId), [2, 3])
      assert.equal(reads, 3)
    } finally { await page.close() }
})
