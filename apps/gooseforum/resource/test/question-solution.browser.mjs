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
  test(`question ownership, status and category filters at ${width}px`, async () => {
    const page = await browser.newPage({ viewport: { width, height: 900 } })
    const errors = []
    page.on('pageerror', error => errors.push(error.message))
    let fail = false
    const requests = []
    await page.route('**/api/forum/topics/solution', route => {
      requests.push(route.request().postDataJSON())
      return route.fulfill({ json: fail ? { code: 1, message: '保存失败', result: null } : { code: 0, result: true } })
    })
    try {
      const url = `${origin}/assets/test/fixtures/browser/question-solution.html`
      await page.goto(url)
      const solve = page.getByRole('button', { name: '标为已解决' })
      const reopen = page.getByRole('button', { name: '标为未解决' })
      const listBadge = page.locator('[data-feed-view] [data-test="question-badge"]').first()
      const preview = page.locator('#author [data-test="question-badge"]')
      await solve.waitFor()
      assert.equal(await page.locator('#reader button').count(), 0)
      assert.equal(await listBadge.innerText(), '提问')
      assert.equal(await page.getByRole('link', { name: '已解决', exact: true }).getAttribute('href'), '/c/life/7/l/solved')
      assert.ok(await page.locator('.gf-home-topic-tabs').evaluate(el => el.scrollWidth <= el.clientWidth))
      await solve.click()
      await reopen.waitFor()
      assert.deepEqual(requests[0], { topicId: 42, solved: true })
      assert.equal(await listBadge.innerText(), '已解决')
      assert.equal(await preview.innerText(), '已解决')
      assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth))
      await page.waitForFunction(() => document.images.length > 0 && [...document.images].every(img => img.complete))
      await page.evaluate(() => Promise.all(document.getAnimations().filter(a => a.playState === 'running' && a.effect?.getTiming().iterations === 1).map(a => a.finished.catch(() => {}))))
      if (process.env.YOURTJ_SCREENSHOT_DIR) {
        await page.screenshot({ path: join(process.env.YOURTJ_SCREENSHOT_DIR, `1707-solved-${width}.png`) })
      }
      fail = true
      await reopen.click()
      await page.getByRole('alert').waitFor()
      assert.equal(await listBadge.innerText(), '已解决')
      assert.equal(await preview.innerText(), '已解决')
      fail = false
      await reopen.click()
      await solve.waitFor()
      assert.deepEqual(requests.at(-1), { topicId: 42, solved: false })
      assert.equal(await listBadge.innerText(), '提问')
      assert.equal(await preview.innerText(), '提问')
      await page.goto(url + '?sort=unsolved')
      assert.equal(await page.getByRole('link', { name: '未解决', exact: true }).getAttribute('aria-current'), 'page')
      await listBadge.waitFor()
      await solve.click()
      await reopen.waitFor()
      await listBadge.waitFor({ state: 'detached' })
      assert.deepEqual(errors, [])
    } finally { await page.close() }
  })
}
