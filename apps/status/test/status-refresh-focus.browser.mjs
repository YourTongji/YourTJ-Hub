import assert from 'node:assert/strict'
import { after, before, test } from 'node:test'
import { readFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
import { chromium } from 'playwright'
import { createServer } from 'vite'

const fixture = JSON.parse(readFileSync(new URL('./fixtures/status-connected.json', import.meta.url), 'utf8'))
let server, browser, origin
before(async () => {
  server = await createServer({ root: fileURLToPath(new URL('../', import.meta.url)), server: { host: '127.0.0.1', port: 0, open: false } })
  await server.listen()
  origin = `http://127.0.0.1:${server.httpServer.address().port}`
  browser = await chromium.launch()
})
after(async () => { await browser?.close(); await server?.close() })

for (const [source, theme] of [['manual', 'gf-light'], ['manual', 'gf-dark'], ['poll', 'gf-light'], ['poll', 'gf-dark']]) {
  test(`status refresh keeps keyboard focus during a ${source} request in ${theme} and ignores repeated activation`, async () => {
    const page = await browser.newPage({ viewport: { width: source === 'manual' ? 1280 : 320, height: 844 }, reducedMotion: 'reduce' })
    const pending = Promise.withResolvers()
    let requests = 0
    try {
      await page.clock.install()
      await page.route('**/api/status?*', async route => {
        if (++requests === 2) await pending.promise
        const response = structuredClone(fixture)
        response.result.traffic.fetchedAt = new Date().toISOString()
        await route.fulfill({ json: response })
      })
      await page.goto(`${origin}/?lang=en&theme=${theme}`)
      const button = page.locator('.status-refresh')
      const busy = () => button.evaluate(el => el.disabled || el.getAttribute('aria-disabled') === 'true')
      await page.locator('.chart-bucket').first().waitFor()
      assert.equal(await busy(), false)
      for (let i = 0; i < 20 && !await button.evaluate(el => el === document.activeElement); i++) {
        await page.keyboard.press('Tab')
      }
      assert.equal(await button.evaluate(el => el.matches(':focus-visible')), true)
      const request = page.waitForRequest('**/api/status?*')
      if (source === 'manual') await page.keyboard.press('Enter')
      else await page.clock.fastForward(60_000)
      await request
      assert.equal(await busy(), true)
      await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))))
      assert.equal(await button.evaluate(el => el === document.activeElement), true, 'loading must not blur the focused refresh button')
      assert.equal(await button.evaluate(el => getComputedStyle(el).opacity), '1', 'loading must not dim the focus ring')

      await page.keyboard.press('Enter')
      await page.keyboard.press('Space')
      await button.evaluate(el => el.click())
      pending.resolve()
      await page.waitForFunction(() => {
        const el = document.querySelector('.status-refresh')
        return !el.disabled && el.getAttribute('aria-disabled') !== 'true'
      })
      assert.equal(requests, 2, 'activating while a refresh is pending must not start another request')
      assert.equal(await button.evaluate(el => el === document.activeElement), true)

      const next = page.waitForResponse('**/api/status?*')
      await page.keyboard.press('Enter')
      await next
      assert.equal(requests, 3, 'another refresh is possible once the prior one finishes')
    } finally {
      pending.resolve()
      await page.close()
    }
  })
}
