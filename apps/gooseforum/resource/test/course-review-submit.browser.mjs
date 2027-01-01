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
  })
  await server.listen()
  origin = `http://127.0.0.1:${server.httpServer.address().port}`
  browser = await chromium.launch()
})
after(async () => { await browser?.close(); await server?.close() })

for (const [mode, width] of [['create', 390], ['edit', 1280], ['rating-only', 1280]]) {
  test(`课评 ${mode} 提交时保留正文 (${width}px)`, { timeout: 30000 }, async () => {
    const page = await browser.newPage({ viewport: { width, height: 900 } })
    page.setDefaultTimeout(7500)
    const saved = mode === 'rating-only' ? '原有课评  \n\n\n**不改正文**' : '原有课评'
    const existing = {
      id: 8, offeringId: 902, content: saved, contentHtml: '<p>原有课评</p>', rating: 4,
      author: { kind: 'member', label: '测试用户' }, viewer: { canEdit: true },
      helpfulCount: 0, dislikeCount: 0, createdAt: '2026-10-01T00:00:00Z',
    }
    const method = mode === 'create' ? 'POST' : 'PATCH'
    const path = mode === 'create' ? '/api/forum/course-reviews' : '/api/forum/course-reviews/8'
    try {
      await page.route('**/*', route => {
        const url = new URL(route.request().url())
        if (url.origin !== origin) return route.abort()
        if (url.pathname === '/api/forum/academy/courses') {
          const section = { offeringId: 902, batchId: 2, sectionId: 3, teachers: [{ id: 4, name: '教师' }] }
          return route.fulfill({ json: { code: 0, result: { items: [{ options: [{ classes: [section] }] }] } } })
        }
        if (url.pathname === '/api/forum/courses/42/reviews') {
          const list = mode === 'create' ? [] : [existing]
          return route.fulfill({ json: { code: 0, result: { list, total: list.length } } })
        }
        if (url.pathname === path && route.request().method() === method) {
          return route.fulfill({ json: { code: 0, result: { ...existing, ...route.request().postDataJSON() } } })
        }
        if (url.pathname.startsWith('/api/')) {
          return route.fulfill({ json: { code: 0, result: { teacherOtherCourses: [], sameCourseOtherTeachers: [] } } })
        }
        return route.continue()
      })
      await page.goto(`${origin}/assets/test/fixtures/browser/course-review-submit.html${mode === 'create' ? '?writeReview=1' : ''}`)
      if (mode !== 'create') {
        await page.locator('#course-review-8').getByRole('button', { name: '编辑', exact: true }).click()
      }
      await page.getByRole('radio', { name: '5 星', exact: true }).click()
      const editor = page.locator('form .vditor-reset[contenteditable="true"]:visible')
      await editor.focus()
      const mac = await page.evaluate(() => /Mac/i.test(navigator.platform))
      await page.keyboard.press(mac ? 'Meta+ArrowRight' : 'Control+End')
      if (mode !== 'rating-only') {
        await page.keyboard.insertText(mode === 'create' ? '全新课评，最后几个字' : '，最后几个字')
      }
      // Use the actual form button without Playwright's actionability wait; waiting
      // for stable layout here could accidentally let the delayed editor callback run.
      const result = Promise.race([
        page.waitForRequest(r => r.method() === method && new URL(r.url()).pathname === path)
          .then(r => r.postDataJSON()),
        page.getByText('评价内容不能为空。', { exact: true }).waitFor()
          .then(() => ({ error: '评价内容不能为空。' })),
      ])
      const visible = await editor.evaluate(el => {
        const value = el.innerText.trim()
        el.closest('form').querySelector('button[type="submit"]').click()
        return value
      })
      const outgoing = await result
      assert.equal(outgoing.error, undefined, '已经看到正文时不应被空内容校验拒绝')
      assert.equal(outgoing.rating, 5)
      if (mode === 'create') {
        assert.deepEqual(outgoing.target, { scope: 'teacher', teacherId: 4, sectionId: 3, batchId: 2 })
      }
      if (mode === 'rating-only') {
        assert.equal(outgoing.content, saved)
      } else {
        assert.equal(visible, mode === 'create' ? '全新课评，最后几个字' : '原有课评，最后几个字')
        assert.equal(outgoing.content.trim(), visible)
      }
    } finally {
      await page.close()
    }
  })
}
