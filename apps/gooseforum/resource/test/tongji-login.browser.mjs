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
for (const lang of ['zh', 'en', 'ja', 'de']) for (const width of [320, 1280]) {
  test(`Tongji login and registration are reachable in ${lang} at ${width}px`, async () => {
    const page = await browser.newPage({ viewport: { width, height: 950 } })
    const errors = []
    page.on('pageerror', error => errors.push(error.message))
    try {
      await page.route('**/api/get-captcha*', route => route.fulfill({ json: { code: 0, result: { captchaId: '', captchaImg: '' } } }))
      for (const mode of ['login', 'register']) {
        await page.goto(`${origin}/assets/test/fixtures/browser/tongji-login.html?lang=${lang}&mode=${mode}`)
        const button = page.locator('[data-tongji-login]:visible')
        await button.waitFor()
        await button.scrollIntoViewIfNeeded()
        assert.equal(await button.count(), 1)
        const box = await button.boundingBox()
        assert.ok(box && box.x >= 0 && box.x + box.width <= width + 1 && box.height >= 40)
        assert.equal(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth), true)
        assert.equal(await button.getAttribute('href'), `/api/auth/tongji?redirect=%2Fcampus&locale=${lang}`)
        assert.ok(await page.locator('a[href="/privacy"]:visible').count())
      }
      assert.deepEqual(errors, [])
    } finally { await page.close() }
  })
}

for (const captcha of ['off', 'on']) {
  test(`keyboard submission focuses each missing registration field (captcha ${captcha})`, async () => {
    const page = await browser.newPage({ viewport: { width: 320, height: 480 }, locale: 'zh-CN' })
    const unexpectedRequests = []
    try {
      await page.route('**/*', route => new URL(route.request().url()).origin === origin ? route.continue() : route.abort())
      await page.route('**/api/**', route => {
        const path = new URL(route.request().url()).pathname
        if (captcha === 'on' && path === '/api/get-captcha' && route.request().method() === 'GET') {
          return route.fulfill({ json: { code: 0, result: { captchaId: 'fixture', captchaImg: 'data:image/gif;base64,R0lGODlhAQABAIAAAAAAAP///ywAAAAAAQABAAACAUwAOw==' } } })
        }
        if (path === '/api/auth/passkey/status' && route.request().method() === 'GET') {
          return route.fulfill({ json: { code: 0, result: { enabled: false } } })
        }
        unexpectedRequests.push(route.request().url())
        return route.abort()
      })
      await page.goto(`${origin}/assets/test/fixtures/browser/tongji-login.html?mode=register&captcha=${captcha}&lang=zh`)
      const form = page.locator('form')
      const submit = form.locator('button[type="submit"]')
      await form.locator('button[type="submit"]:enabled').waitFor()
      for (let i = 0; i < 40 && !await submit.evaluate(el => el === document.activeElement); i++) {
        await page.keyboard.press('Tab')
      }
      assert.ok(await submit.evaluate(el => el === document.activeElement), 'submit is keyboard reachable')
      const fields = [
        [form.locator('input[autocomplete="username"]'), 'sample_reader'],
        [form.locator('#register-email'), 'sample_reader'],
        [form.locator('input[autocomplete="new-password"]').first(), captcha === 'on' ? 'Fixture-Pass1' : ''],
      ]
      if (captcha === 'on') fields.push([form.locator('input[aria-label]:not([type])'), ''])
      for (const [field, value] of fields) {
        await page.keyboard.press('Enter')
        const state = await field.evaluate(el => {
          const rect = el.getBoundingClientRect()
          return { focused: document.activeElement === el, missing: el.validity.valueMissing,
            message: el.validationMessage, visible: rect.top >= -1 && rect.bottom <= innerHeight + 1,
            hit: document.elementFromPoint(rect.x + rect.width / 2, rect.y + rect.height / 2) === el,
            active: document.activeElement?.tagName, top: rect.top, bottom: rect.bottom }
        })
        assert.ok(state.focused && state.visible && state.hit && state.missing && state.message, JSON.stringify(state))
        if (value) await page.keyboard.type(value)
      }
      assert.equal(await fields[0][0].inputValue(), 'sample_reader')
      assert.equal(await fields[1][0].inputValue(), 'sample_reader')
      assert.deepEqual(unexpectedRequests, [])
    } finally {
      await page.close()
    }
  })
}
