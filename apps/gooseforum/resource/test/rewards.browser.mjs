import assert from 'node:assert/strict'
import { after, before, test } from 'node:test'
import { readFile } from 'node:fs/promises'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { chromium } from 'playwright'
import { createServer } from 'vite'

const fixture = JSON.parse(await readFile(new URL('../../../../packages/api-contract/fixtures/rewards-wallet.json', import.meta.url)))
const catalog = [
  ['frame_basic', '清溪', ['#157F72', '#60C5AB']],
  ['frame_advanced', '星河', ['#553CC9', '#3C8ADF']],
  ['frame_sponsor', '社区支持纪念', ['#BD721E', '#DB4978']],
].map(([code, name, lightColors]) => ({ code, name, lightColors, darkColors: lightColors, kind: 'avatarFrame', isEnabled: true, sortOrder: 1 }))
let server, browser, origin
before(async () => {
  server = await createServer({ root: fileURLToPath(new URL('../', import.meta.url)), server: { host: '127.0.0.1', port: 0, open: false }, logLevel: 'error' })
  await server.listen()
  origin = `http://127.0.0.1:${server.httpServer.address().port}`
  browser = await chromium.launch()
})
after(async () => { await browser?.close(); await server?.close() })

for (const [width, lang, theme] of [[320, 'de', 'gf-dark'], [390, 'zh', 'gf-light'], [1280, 'zh', 'gf-dark']]) {
  test(`rewards: purchase, equip and retry a promotion at ${width}px`, async () => {
    const page = await browser.newPage({ viewport: { width, height: 960 } })
    page.setDefaultTimeout(12000)
    const errors = [], boosts = [], orders = []
    const outfit = { catalog, ownedCodes: [], equipped: { avatarFrame: '', nicknameStyle: '' } }
    const wallet = { ...fixture.result, balance: 360, level: 2, levelFloor: 250, experience: 845, nextLevel: 1750, todayXp: 15, planLimit: 11, stickerLimit: 1100, movements: [
      { day: '2026-10-14', kind: 'topic', delta: 10 }, { day: '2026-10-13', kind: 'opening', delta: 350 },
    ], products: structuredClone(fixture.result.products) }
    page.on('pageerror', e => errors.push(e.message))
    await page.route('**/*', r => new URL(r.request().url()).origin === origin ? r.continue() : r.abort())
    await page.route('**/api/**', async route => {
      const req = route.request(), path = new URL(req.url()).pathname
      const reply = result => route.fulfill({ json: { code: 0, result } })
      if (path === '/api/user/decorations') return reply(outfit)
      if (path === '/api/user/rewards') return reply(wallet)
      if (path === '/api/user/rewards/order') {
        orders.push(req.postDataJSON())
        outfit.ownedCodes.push('frame_basic')
        wallet.products[0].owned = true
        wallet.balance -= 100
        return reply({ status: 'delivered' })
      }
      if (path === '/api/user/decorations/equip') {
        outfit.equipped = req.postDataJSON()
        return reply(outfit)
      }
      if (path === '/api/forum/topics/heat') {
        boosts.push(req.postDataJSON())
        if (boosts.length === 1) return route.abort()
        return reply({ status: 'booked' })
      }
      return route.abort()
    })
    const fits = async () => assert.equal(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth), true)
    try {
      await page.goto(`${origin}/assets/test/fixtures/browser/rewards.html?lang=${lang}&theme=${theme}`)
      const basic = page.locator('[data-buy="frame_basic"]')
      await basic.waitFor()
      const label = page.locator('label').filter({ has: page.locator('input[value="frame_basic"]') })
      assert.match(await label.innerText(), lang === 'de' ? /Einlösen/ : /兑换/)
      assert.ok(await page.locator('[data-buy="frame_advanced"]').isDisabled())
      assert.equal(await page.locator('[data-buy="frame_sponsor"]').count(), 0)
      await page.locator('[data-rewards] summary').click()
      await basic.click()
      await fits()
      assert.equal(orders.length, 0)
      await page.evaluate(() => document.fonts.ready)
      if (process.env.YOURTJ_SCREENSHOT_DIR) await page.screenshot({ fullPage: true, path: join(process.env.YOURTJ_SCREENSHOT_DIR, `1149-rewards-${width}.png`) })
      await page.locator('[data-rewards] [data-confirm]').click()
      await page.locator('input[value="frame_basic"]').check()
      await page.locator('section:not([data-rewards]) button.gf-button-primary').click()
      await page.waitForFunction(() => document.querySelector('section:not([data-rewards]) [role="status"].text-success'))
      assert.equal(outfit.equipped.avatarFrame, 'frame_basic')
      assert.equal(orders.length, 1)
      assert.deepEqual(Object.keys(orders[0]).sort(), ['requestId', 'sku'])
      await page.locator('[data-heat]').click()
      await page.locator('[data-cost="50"]').click()
      await fits()
      assert.equal(boosts.length, 0)
      await page.locator('[data-confirm]').click()
      await page.getByRole('alert').waitFor()
      await page.reload()
      await page.locator('[data-heat]').click()
      await page.locator('[data-confirm]').click()
      await page.locator('[data-confirm]').waitFor({ state: 'hidden' })
      assert.equal(boosts.length, 2)
      assert.deepEqual(boosts[0], boosts[1])
      assert.equal(boosts[1].amount, 50)
      assert.equal(boosts[1].topicId, 17)
      assert.deepEqual(errors, [])
    } finally { await page.close() }
  })
}
