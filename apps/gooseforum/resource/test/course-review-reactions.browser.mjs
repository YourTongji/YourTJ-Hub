import assert from 'node:assert/strict'
import { after, before, test } from 'node:test'
import { fileURLToPath } from 'node:url'
import { chromium } from 'playwright'
import { createServer } from 'vite'

let server, browser, origin
before(async () => {
  server = await createServer({ root: fileURLToPath(new URL('../', import.meta.url)), server: { host: '127.0.0.1', port: 0 } })
  await server.listen()
  origin = `http://127.0.0.1:${server.httpServer.address().port}`
  browser = await chromium.launch()
})
after(async () => { await browser?.close(); await server?.close() })

function review(id) {
  return {
    id, offeringId: 902, contentHtml: '<p>合成评价</p>', rating: 4,
    author: { kind: 'member', label: '测试用户' },
    viewer: { isHelpful: false, isDisliked: false }, helpfulCount: 3, dislikeCount: 2,
    createdAt: '2026-10-01T00:00:00Z',
  }
}

for (const width of [1280, 390]) {
  test(`course review reaction buttons share one in-flight guard at ${width}px`, { timeout: 25000 }, async () => {
    const page = await browser.newPage({ viewport: { width, height: 844 } })
    let releaseFirst
    const hold = new Promise(resolve => { releaseFirst = resolve })
    const observed = []
    try {
      await page.route('**/api/forum/courses/42/**', async route => {
        const path = new URL(route.request().url()).pathname
        const result = path.endsWith('/reviews')
          ? { list: [review(1), review(2)], total: 2 }
          : { teacherOtherCourses: [], sameCourseOtherTeachers: [], status: 'none' }
        return route.fulfill({ json: { code: 0, result } })
      })
      await page.route('**/api/forum/course-reviews/**', async route => {
        const path = new URL(route.request().url()).pathname
        observed.push([path, route.request().method()])
        if (path.endsWith('/1/helpful')) await hold
        await route.fulfill({ json: { code: 0, result: true } })
      })
      await page.goto(`${origin}/assets/test/fixtures/browser/course-review-filter.html?reactionTest=1`)
      const buttons = id => page.locator(`#course-review-${id} button[aria-pressed]`)
      const [helpful, dislike] = [buttons(1).nth(0), buttons(1).nth(1)]
      await helpful.waitFor()
      assert.equal(await buttons(1).count(), 2)
      await Promise.all([
        page.waitForRequest(req => new URL(req.url()).pathname.endsWith('/1/helpful')),
        helpful.click(),
      ])
      assert.equal(await helpful.isDisabled(), true)
      assert.equal(await dislike.isDisabled(), true)
      // Native disabled must also prevent a programmatic click on the opposite control.
      await dislike.evaluate(el => el.click())
      assert.equal(await buttons(2).nth(1).isEnabled(), true)
      await Promise.all([
        page.waitForResponse(res => new URL(res.url()).pathname.endsWith('/2/dislike')),
        buttons(2).nth(1).click(),
      ])
      await page.waitForFunction(() => document.querySelector('#course-review-2 button[aria-pressed="true"]') !== null)
      assert.deepEqual(observed, [['/api/forum/course-reviews/1/helpful', 'PUT'], ['/api/forum/course-reviews/2/dislike', 'PUT']])
      releaseFirst()
      await page.waitForFunction(() => {
        const el = document.querySelector('#course-review-1 button[aria-pressed="true"]')
        return el && !el.disabled
      })
      assert.equal(await helpful.getAttribute('aria-pressed'), 'true')
      assert.equal(await dislike.getAttribute('aria-pressed'), 'false')
      await Promise.all([
        page.waitForResponse(res => new URL(res.url()).pathname.endsWith('/1/dislike')),
        dislike.click(),
      ])
      await page.waitForFunction(() => {
        const btn = document.querySelectorAll('#course-review-1 button[aria-pressed]')
        return btn.length === 2 && btn[1].getAttribute('aria-pressed') === 'true' && !btn[1].disabled
      })
      assert.equal(await helpful.getAttribute('aria-pressed'), 'false')
      assert.equal(await helpful.locator('.tabular-nums').innerText(), '3')
      assert.equal(await dislike.locator('.tabular-nums').innerText(), '3')
      assert.deepEqual(observed.map(([p,m]) => [p.split('/').slice(-2).join('/'),m]), [['1/helpful','PUT'],['2/dislike','PUT'],['1/dislike','PUT']])
    } finally {
      releaseFirst()
      await page.close()
    }
  })
}
