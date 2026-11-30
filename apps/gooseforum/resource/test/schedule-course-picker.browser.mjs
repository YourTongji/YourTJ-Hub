import assert from 'node:assert/strict'
import { after, before, test } from 'node:test'
import { fileURLToPath } from 'node:url'
import { chromium } from 'playwright'
import { createServer } from 'vite'

let server, browser, origin
before(async () => {
  server = await createServer({ root: fileURLToPath(new URL('../', import.meta.url)), server: { host: '127.0.0.1', port: 0, open: false } })
  await server.listen()
  origin = `http://127.0.0.1:${server.httpServer.address().port}`
  browser = await chromium.launch()
})
after(async () => { await browser?.close(); await server?.close() })

for (const reset of [false, true]) {
  test(`a late course search cannot replace ${reset ? 'a reset' : 'a newer submitted query'}`, async () => {
    const page = await browser.newPage({ reducedMotion: 'reduce' })
    const older = Promise.withResolvers()
    try {
      await page.route('**/api/pk/**', async route => {
        if (!route.request().url().endsWith('/course-search')) {
          return route.fulfill({ json: { code: 0, data: [] } })
        }
        const { courseName } = route.request().postDataJSON()
        if (courseName === 'Algebra') await older.promise
        const course = {
          courseName, courseCode: courseName === 'Algebra' ? '101001' : '202002',
          faculty: 'Synthetic', courseNature: [], campus: [], credit: 2,
        }
        await route.fulfill({ json: { code: 0, data: { courses: [course], sizeLimit: 20 } } })
      })
      await page.goto(`${origin}/assets/test/fixtures/browser/schedule-course-picker.html`)
      const dialog = page.getByRole('dialog')
      await dialog.getByRole('tab').nth(2).click()
      const name = dialog.locator('form').getByRole('textbox').first()
      await name.fill('Algebra')
      await Promise.all([
        page.waitForRequest(req => req.url().endsWith('/course-search') && req.postDataJSON().courseName === 'Algebra'),
        name.press('Enter'),
      ])
      const latest = dialog.getByRole('checkbox', { name: 'Optics', exact: true })
      if (!reset) {
        await name.fill('Optics')
        await name.press('Enter')
        await latest.waitFor()
      } else {
        await dialog.getByRole('button', { name: '重置条件', exact: true }).click()
      }

      const finished = page.waitForEvent('requestfinished', req =>
        req.url().endsWith('/course-search') && req.postDataJSON().courseName === 'Algebra')
      older.resolve()
      await finished
      // Let the completed fetch update Vue and paint before inspecting the course rows.
      await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))))
      const visibleCourses = await dialog.getByRole('checkbox').evaluateAll(rows =>
        rows.map(row => row.getAttribute('aria-label')))
      assert.deepEqual(visibleCourses, reset ? [] : ['Optics'])
      if (!reset) {
        await latest.check()
        assert.equal(await latest.isChecked(), true)
      } else {
        assert.equal(await name.inputValue(), '')
        assert.equal(await name.isVisible(), true)
      }
    } finally {
      older.resolve()
      await page.close()
    }
  })
}

for (const width of [375, 1280]) {
  test(`选课弹窗保留四角圆角且学院/校区浮层可点选 (${width}px)`, async () => {
    const page = await browser.newPage({ viewport: { width, height: 800 }, reducedMotion: 'reduce' })
    try {
      await page.route('**/api/pk/**', (route) => {
        const pathname = new URL(route.request().url()).pathname
        const data = pathname.endsWith('/campuses')
          ? [{ campusId: 'siping', campusName: '四平路校区' }]
          : pathname.endsWith('/faculties') ? [{ facultyId: 'math', facultyName: '数学科学学院' }] : []
        return route.fulfill({ json: { code: 0, data } })
      })
      await page.goto(`${origin}/assets/test/fixtures/browser/schedule-course-picker.html`)
      const dialog = page.getByRole('dialog')
      await dialog.waitFor({ state: 'visible' })
      const corners = await dialog.evaluate((element) => {
        const header = element.firstElementChild
        const footer = element.lastElementChild
        const headerRect = header.getBoundingClientRect()
        const footerRect = footer.getBoundingClientRect()
        return [
          [header, headerRect.left + 1, headerRect.top + 1],
          [header, headerRect.right - 1, headerRect.top + 1],
          [footer, footerRect.left + 1, footerRect.bottom - 1],
          [footer, footerRect.right - 1, footerRect.bottom - 1],
        ].map(([surface, horizontal, vertical]) => surface.contains(document.elementFromPoint(horizontal, vertical)))
      })
      assert.deepEqual(corners, [false, false, false, false], '顶栏和底栏背景不应覆盖弹窗圆角外区域')
      assert.equal(await dialog.locator('.overflow-y-auto').count(), 1)
      await dialog.getByRole('tab').nth(2).click()
      for (const [index, label] of [[0, '四平路校区'], [1, '数学科学学院']]) {
        const trigger = dialog.getByRole('combobox').nth(index)
        await trigger.click()
        const listbox = page.getByRole('listbox')
        await listbox.waitFor({ state: 'visible' })
        assert.ok(await listbox.evaluate((element) => {
          const rect = element.getBoundingClientRect()
          return rect.left >= 0 && rect.top >= 0 && rect.right <= innerWidth && rect.bottom <= innerHeight
        }), '学院/校区浮层完整位于视口内')
        await page.getByRole('option', { name: label }).click()
        await listbox.waitFor({ state: 'hidden' })
        assert.equal(await dialog.count(), 1, '选择选项后选课弹窗保持打开')
        assert.ok((await trigger.innerText()).includes(label))
      }
    } finally {
      await page.close()
    }
  })
}
