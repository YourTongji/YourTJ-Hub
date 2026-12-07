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

for (const [width, lang, theme] of [[320, 'zh', 'gf-light'], [390, 'de', 'gf-dark'], [1280, 'en', 'gf-dark'], [390, 'ja', 'gf-light']]) {
  test(`status stays usable at ${width}px in ${lang} / ${theme}`, async () => {
    const page = await browser.newPage({ viewport: { width, height: 844 } })
    const errors = []
    page.on('pageerror', error => errors.push(error.message))
    try {
      await page.route('**/api/status?*', async route => {
        const response = structuredClone(fixture)
        response.result.range = new URL(route.request().url()).searchParams.get('range')
        response.result.serverRange = new URL(route.request().url()).searchParams.get('serverRange')
        response.result.deviceRange = new URL(route.request().url()).searchParams.get('deviceRange')
        response.result.devices.fetchedAt = new Date().toISOString()
        response.result.devices.data.rows[0].visitors -= 1
        response.result.devices.data.rows.push({ device: 'mobile', os: 'harmonyos', browser: 'yourtj-app', visitors: 1 })
        response.result.server.data.historyFetchedAt = new Date().toISOString()
        response.result.server.fetchedAt = response.result.traffic.fetchedAt = response.result.server.data.current.observedAt = new Date().toISOString()
        response.result.uptime.fetchedAt = response.result.uptime.data.monitors[0].current.time = new Date().toISOString()
        response.result.uptime.data.monitors[0].history = Array.from({ length: 100 }, (_, index) => ({ time: new Date(Date.now() - (99 - index) * 60_000).toISOString(), status: index % 20 === 0 ? 'down' : 'up', ping: 628 }))
        await route.fulfill({ json: response })
      })
      await page.goto(`${origin}/?lang=${lang}&theme=${theme}`)
      await page.locator('.chart-bucket').first().waitFor()
      const favicon = await page.locator('link[rel="icon"]').getAttribute('href')
      assert.equal(favicon, '/app_logo-favicon.png', 'status tab should use the rounded app logo')
      assert.equal((await page.request.get(`${origin}${favicon}`)).status(), 200, 'rounded favicon should be served')
      assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth), 'page must not overflow')
      assert.ok(await page.locator('.status-page button').evaluateAll(buttons => buttons.every(button => { const r = button.getBoundingClientRect(); return r.left >= 0 && r.right <= innerWidth })), 'all buttons remain in the viewport')
      const brandMarkStyle = await page.locator('.brand-mark').evaluate(el => {
        const style = getComputedStyle(el)
        return { background: style.backgroundColor, radius: style.borderRadius }
      })
      assert.match(brandMarkStyle.background, /oklch\(1 0 0\)/, 'navbar logo should have a white backing')
      assert.equal(brandMarkStyle.radius, '50%', 'navbar logo backing should stay circular')
      if (width <= 640) {
        const headerLayout = await page.locator('.gf-page-header').evaluate(header => {
          const title = header.querySelector('h1').getBoundingClientRect()
          const description = header.querySelector('p').getBoundingClientRect()
          const refresh = header.querySelector('.status-refresh').getBoundingClientRect()
          return { titleY: title.y, titleBottom: title.bottom, descriptionY: description.y, refreshY: refresh.y, refreshBottom: refresh.bottom }
        })
        assert.ok(Math.abs(headerLayout.refreshY - headerLayout.titleY) < 6, 'refresh should stay beside the mobile title')
        assert.ok(headerLayout.descriptionY >= Math.max(headerLayout.titleBottom, headerLayout.refreshBottom) - 1, 'description should remain below the title row')
      }
      const uptimeHeight = await page.locator('.uptime-section').evaluate(el => el.getBoundingClientRect().height)
      const checks = page.locator('.heartbeat-strip button')
      // Keep pointer movement inside the same strip; locator.hover() can auto-scroll
      // between subpixel bars and test a leave/re-enter transition instead.
      await page.locator('.heartbeat-history').evaluate(el => el.scrollIntoView({ block: 'center', behavior: 'instant' }))
      await checks.first().hover()
      await page.waitForFunction(() => getComputedStyle(document.querySelector('.heartbeat-detail')).opacity === '1')
      for (const index of [1, 20, 45, 99]) {
        const point = await checks.nth(index).boundingBox()
        await page.mouse.move(point.x + point.width / 2, point.y + point.height / 2)
        assert.equal(await page.locator('.heartbeat-detail').getAttribute('aria-hidden'), 'false')
        assert.equal(await page.locator('.heartbeat-detail').textContent(), await checks.nth(index).getAttribute('aria-label'))
        assert.equal(await page.locator('.heartbeat-detail').evaluate(el => getComputedStyle(el).opacity), '1', 'moving between checks must not restart the fade')
        assert.equal(await page.locator('.uptime-section').evaluate(el => el.getBoundingClientRect().height), uptimeHeight, 'details must not resize the panel')
      }
      const firstCheck = await checks.first().boundingBox()
      await page.mouse.move(firstCheck.x + firstCheck.width + 0.5, firstCheck.y + firstCheck.height / 2)
      assert.equal(await page.locator('.heartbeat-detail').getAttribute('aria-hidden'), 'false', 'the gap between checks must retain details')
      await page.locator('#uptime-title').hover()
      await page.waitForFunction(() => getComputedStyle(document.querySelector('.heartbeat-detail')).opacity === '0')
      assert.equal(await page.locator('.uptime-section').evaluate(el => el.getBoundingClientRect().height), uptimeHeight, 'dismissal must not resize the panel')
      await page.locator('.heartbeat-strip button').first().focus()
      await page.locator('.heartbeat-detail').waitFor()
      await page.locator('.chart-bucket').last().focus()
      await page.locator('.chart-tooltip').waitFor()
      await page.locator('.status-range button').nth(1).click()
      await page.waitForFunction(() => document.querySelectorAll('.status-range button')[1].getAttribute('aria-pressed') === 'true' && document.querySelector('.status-refresh').getAttribute('aria-disabled') === 'false')
      assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth), 'period change must not overflow')
      for (const index of [2, 3, 0]) {
        await page.locator('.status-resource-range button').nth(index).click()
        await page.waitForFunction(index => document.querySelectorAll('.status-resource-range button')[index].getAttribute('aria-pressed') === 'true' && document.querySelector('.status-refresh').getAttribute('aria-disabled') === 'false', index)
        await page.locator('.resource-history svg').waitFor()
        await page.locator('.resource-point-hit').last().hover()
        await page.locator('.resource-tooltip').waitFor()
        assert.match(await page.locator('.resource-tooltip').textContent(), /CPU/)
        assert.notEqual(await page.locator('.resource-axis-cpu').textContent(), '0%50%100%', 'CPU axis should adapt to the visible data')
        assert.deepEqual(await page.locator('.resource-selection-cpu').evaluate(el => {
          const style = getComputedStyle(el)
          return { width: style.width, height: style.height, radius: style.borderRadius }
        }), { width: '8px', height: '8px', radius: '50%' }, 'selected anchor should stay circular')
        await page.locator('.resource-ticks').hover()
        await page.waitForFunction(() => !document.querySelector('.resource-tooltip'))
        assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth), 'resource range and date labels must not overflow')
      }
      await page.locator('.device-sankey').waitFor()
      const deviceHeight = await page.locator('.status-devices').evaluate(el => el.getBoundingClientRect().height)
      await page.locator('.device-node').first().focus()
      await page.locator('.device-detail.active').waitFor()
      await page.locator('.device-node').last().focus()
      assert.equal(await page.locator('.status-devices').evaluate(el => el.getBoundingClientRect().height), deviceHeight)
      await page.locator('.device-node').last().press('Escape')
      assert.equal(await page.locator('.device-detail.active').count(), 0)
      if (width <= 640) {
        await page.locator('.device-stages button').nth(1).click()
        assert.equal(await page.locator('.device-stages button').nth(1).getAttribute('aria-pressed'), 'true')
        const labelSizes = await page.locator('.device-node text').evaluateAll(nodes => nodes.map(n => n.getBoundingClientRect().height))
        assert.ok(labelSizes.every(h => h >= 20), 'mobile labels remain readable')
      }
      assert.ok(await page.locator('.device-node text').filter({ hasText: 'HarmonyOS' }).isVisible(), 'small HarmonyOS app traffic remains visible in the existing chart')
      await page.locator('.status-devices .status-range button').nth(2).click()
      await page.waitForFunction(() => document.querySelector('.status-devices .status-range button:nth-child(3)').getAttribute('aria-pressed') === 'true' && document.querySelector('.status-refresh').getAttribute('aria-disabled') === 'false')
      assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth), 'device chart must not overflow')
      assert.deepEqual(errors, [])
    } finally { await page.close() }
  })
}

test('keeps the independent page readable during an API failure and reports unknown health', async () => {
  const page = await browser.newPage({ viewport: { width: 390, height: 844 } })
  let fail = false
  const requests = []
  page.on('request', request => requests.push(request.url()))
  try {
    await page.route('**/api/status?*', async route => {
      const response = structuredClone(fixture)
      response.result.uptime.fetchedAt = response.result.uptime.data.monitors[0].current.time = new Date().toISOString()
      await route.fulfill(fail ? { status: 503, json: { error: 'Snapshot unavailable' } } : { json: response })
    })
    await page.goto(`${origin}/?lang=zh`)
    await page.locator('#status-signal').filter({ hasText: '所有公开服务正常' }).waitFor()
    fail = true
    await page.locator('.status-refresh').click()
    await page.locator('#status-signal').filter({ hasText: '暂无法确认状态' }).waitFor()
    assert.ok(await page.locator('.status-traffic').isVisible())
    assert.ok(requests.every(url => url.startsWith(origin)), 'page must not require the forum or external runtime assets')
  } finally { await page.close() }
})

for (const [width, action] of [[1280, 'Escape'], [320, 'activate']]) {
  test(`language menu preserves keyboard focus after ${action} at ${width}px`, async () => {
    const page = await browser.newPage({ viewport: { width, height: 844 } })
    try {
      await page.route('**/api/status?*', route => route.fulfill({ json: fixture }))
      await page.goto(`${origin}/?lang=en`)
      const toggle = page.locator('.language-toggle')
      const menu = page.getByRole('menu')
      const selected = menu.getByRole('menuitemradio', { name: 'EN', exact: true })
      const theme = page.locator('.theme-toggle')
      const active = () => page.evaluate(() => document.activeElement?.className)

      await toggle.focus()
      await page.keyboard.press('Enter')
      await selected.waitFor()
      assert.equal(await selected.evaluate(el => el === document.activeElement), true)
      await page.keyboard.press('ArrowDown')
      const japanese = menu.getByRole('menuitemradio', { name: '日本語' })
      assert.equal(await japanese.evaluate(el => el === document.activeElement), true)
      await page.keyboard.press(action === 'Escape' ? 'Escape' : 'Enter')
      await menu.waitFor({ state: 'hidden' })
      assert.equal(await toggle.getAttribute('aria-expanded'), 'false')
      assert.equal(await page.locator('html').getAttribute('lang'), action === 'Escape' ? 'en' : 'ja')
      assert.equal(await active(), 'language-toggle', 'closing from a menu item must return focus to the language trigger')
      await page.keyboard.press('Tab')
      assert.equal(await theme.evaluate(el => el === document.activeElement), true)

      await toggle.click()
      await menu.waitFor()
      assert.equal(await menu.getByRole('menuitemradio', { checked: true }).evaluate(el => el === document.activeElement), true)
      await theme.click()
      await menu.waitFor({ state: 'hidden' })
      assert.equal(await theme.evaluate(el => el === document.activeElement), true, 'outside clicks must keep focus on their target')
    } finally { await page.close() }
  })
}

for (const [key, destination] of [['Tab', '.theme-toggle'], ['Shift+Tab', '.brand']]) {
  test(`status language menu closes and exits the tab order on ${key}`, async () => {
    const page = await browser.newPage()
    try {
      await page.route('**/api/status?*', route => route.fulfill({ json: fixture }))
      await page.goto(`${origin}/?lang=en`)
      await page.locator('.language-toggle').focus()
      await page.keyboard.press('Enter')
      const menu = page.getByRole('menu')
      const english = menu.getByRole('menuitemradio', { name: 'EN', exact: true })
      await english.waitFor()
      assert.equal(await english.evaluate(el => el === document.activeElement), true)
      if (key === 'Tab') {
        await page.keyboard.press('ArrowUp')
        assert.equal(await menu.getByRole('menuitemradio', { name: '中文' }).evaluate(el => el === document.activeElement), true)
      }
      await page.keyboard.press(key)
      const result = await page.evaluate(selector => ({
        focused: document.activeElement?.matches(selector),
        active: document.activeElement?.className || document.activeElement?.textContent?.trim(),
        open: !!document.querySelector('.language-menu'),
      }), destination)
      assert.equal(result.focused, true, `${key} must focus ${destination}; got ${result.active}`)
      assert.equal(result.open, false, `${key} must dismiss the menu`)
    } finally { await page.close() }
  })
}
