import assert from 'node:assert/strict'
import { after, before, test } from 'node:test'
import { fileURLToPath } from 'node:url'
import { chromium } from 'playwright'
import { createServer } from 'vite'

let server, browser, origin
before(async () => {
  server = await createServer({
    root: fileURLToPath(new URL('../', import.meta.url)),
    server: { host: '127.0.0.1', port: 0, open: false },
    logLevel: 'error',
  })
  await server.listen()
  origin = `http://127.0.0.1:${server.httpServer.address().port}`
  browser = await chromium.launch()
})
after(async () => { await browser?.close(); await server?.close() })

for (const width of [1280, 390]) {
  test(`preview bookmark receipt stays with the original course at ${width}px`, async () => {
    const page = await browser.newPage({ viewport: { width, height: 900 } })
    const requests = []
    const errors = []
    page.on('pageerror', error => errors.push(error.message))
    let release
    const delayed = new Promise(resolve => { release = resolve })
    await page.route('**/api/**', async route => {
      const url = new URL(route.request().url())
      if (url.pathname === '/api/forum/courses/bookmark') {
        const body = route.request().postDataJSON()
        requests.push(body)
        if (requests.length === 1) await delayed
        return route.fulfill({ json: { code: 0, result: true } })
      }
      const result = url.pathname.endsWith('/related')
        ? { teacherOtherCourses: [], sameCourseOtherTeachers: [] }
        : url.pathname.endsWith('/reviews') ? { list: [], total: 0 } : { status: 'disabled' }
      return route.fulfill({ json: { code: 0, result } })
    })
    try {
      await page.goto(`${origin}/assets/test/fixtures/browser/course-catalog-bookmark.html`)
      const desktop = width >= 1024
      const row = label => desktop
        ? page.locator('tbody tr').filter({ has: page.getByText(label, { exact: true }) })
        : page.locator(`div[role="button"][aria-label="${label}"]`)
      const a = row('合成课程 A')
      const b = row('合成课程 B')
      const open = async (target, code) => {
        if (desktop) await target.getByText(code, { exact: true }).click()
        else await target.click({ position: { x: 5, y: 5 } })
      }
      const panel = page.locator('aside')
      const bookmark = target => target.locator('button[data-test="course-bookmark"]')
      await open(a, 'CS101')
      await panel.waitFor()
      assert.equal(await bookmark(panel).count(), 1)
      await Promise.all([
        page.waitForRequest(request => request.method() === 'POST' && request.url().endsWith('/api/forum/courses/bookmark')),
        bookmark(panel).click(),
      ])
      await panel.locator('button[data-test="course-bookmark"][aria-pressed="true"][disabled]').waitFor()
      assert.equal(await bookmark(a).isDisabled(), true)
      if (!desktop) {
        await panel.getByRole('button', { name: '退出预览', exact: true }).click()
        await panel.waitFor({ state: 'hidden' })
      }
      await open(b, 'CS102')
      await page.locator('aside[aria-label="合成课程 B"]').waitFor()
      assert.equal(await bookmark(panel).getAttribute('aria-pressed'), 'false')
      assert.equal(await bookmark(panel).isDisabled(), false)
      release()
      await a.locator('button[data-test="course-bookmark"][aria-pressed="true"]:not([disabled])').waitFor({ state: 'attached' })
      assert.equal(await bookmark(b).getAttribute('aria-pressed'), 'false')
      assert.equal(await bookmark(panel).getAttribute('aria-pressed'), 'false')
      await panel.getByRole('button', { name: '退出预览', exact: true }).click()
      await panel.waitFor({ state: 'hidden' })
      await bookmark(a).click()
      await a.locator('button[data-test="course-bookmark"][aria-pressed="false"]:not([disabled])').waitFor()
      assert.deepEqual(requests, [{ courseId: 101, action: 1 }, { courseId: 101, action: 2 }])
      assert.equal(await bookmark(b).getAttribute('aria-pressed'), 'false')
      assert.deepEqual(errors, [])
    } finally { release(); await page.close() }
  })
}
