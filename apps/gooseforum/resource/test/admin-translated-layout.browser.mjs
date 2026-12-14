import assert from 'node:assert/strict'
import { after, before, test } from 'node:test'
import { fileURLToPath } from 'node:url'
import { chromium, webkit } from 'playwright'
import { createServer } from 'vite'

let server, origin
const browsers = {}
before(async () => {
  server = await createServer({ root: fileURLToPath(new URL('../', import.meta.url)), server: { host: '127.0.0.1', port: 0, open: false }, logLevel: 'error' })
  await server.listen()
  origin = `http://127.0.0.1:${server.httpServer.address().port}`
  browsers.chromium = await chromium.launch()
  browsers.webkit = await webkit.launch()
})
after(async () => { await Promise.all(Object.values(browsers).map(browser => browser.close())); await server?.close() })

function fixture(path) {
  if (/namespaces$|\/tree$|\/runs$|migrate-tasks$|sync-status$/.test(path)) return []
  if (path.endsWith('/sponsors')) return { sponsors: [] }
  if (path.includes('feed')) return { enabled: true, rankingReady: true, paramsHash: 'fixture', rows: [], periods: [], health: {} }
  return {}
}

for (const engine of ['chromium', 'webkit']) for (const kind of ['feed', 'wiki', 'sponsors', 'security', 'onesystem', 'storage']) for (const lang of ['zh', 'en', 'ja', 'de']) for (const theme of ['gf-light', 'gf-dark']) {
  test(`${engine}: ${kind} translated controls fit 320px ${lang}/${theme}`, async () => {
    const page = await browsers[engine].newPage({ viewport: { width: 320, height: 900 } })
    const errors = []
    page.on('pageerror', error => errors.push(error.message))
    try {
      await page.route('**/api/**', route => route.fulfill({ json: { code: 0, result: fixture(new URL(route.request().url()).pathname) } }))
      await page.goto(`${origin}/assets/test/fixtures/browser/admin-translated-layout.html?kind=${kind}&lang=${lang}&theme=${theme}`)
      await page.locator('#app[data-ready="true"] h1').waitFor()
      await page.waitForFunction(() => !document.querySelector('svg.animate-spin'))
      await page.evaluate(() => document.fonts.ready)
      assert.deepEqual(errors, [])
      const size = await page.evaluate(() => ({ width: innerWidth, scroll: document.documentElement.scrollWidth }))
      assert.ok(size.scroll <= size.width + 1, JSON.stringify(size))
      if (kind === 'wiki') {
        const tabs = page.getByRole('tab')
        for (let index = 0; index < await tabs.count(); index++) {
          assert.ok(await tabs.nth(index).isVisible())
          const box = await tabs.nth(index).boundingBox()
          assert.ok(box.x >= 0 && box.x + box.width <= 321)
        }
        await tabs.first().focus(); await page.keyboard.press('ArrowRight')
        assert.equal(await tabs.nth(1).getAttribute('data-state'), 'active')
      }
    } finally { await page.close() }
  })
}

for (const engine of ['chromium', 'webkit']) {
  test(`${engine}: layout editor fits the embedded console and preserves its controls`, async () => {
    const page = await browsers[engine].newPage({ viewport: { width: 382, height: 590 }, hasTouch: true })
    try {
      await page.route('**/api/admin/site-chrome', route => route.fulfill({ json: { code: 0, result: {} } }))
      await page.goto(`${origin}/assets/test/fixtures/browser/admin-translated-layout.html?kind=chrome&lang=en`)
      const preview = page.locator('section:has(> header nav[aria-label="Header navigation preview"])')
      await preview.locator('main button').first().waitFor()
      for (const width of [382, 402, 320, 590, 669, 750, 867, 1280]) {
        await page.setViewportSize({ width, height: 590 })
        const clipped = await preview.evaluate(section => {
          const box = section.getBoundingClientRect()
          return [...section.querySelectorAll('header > div > div, header .chrome-drag-item, button')].filter(element => {
            const rect = element.getBoundingClientRect()
            return rect.width && (rect.left < box.left - 1 || rect.right > box.right + 1)
          }).map(element => element.textContent.trim())
        })
        assert.deepEqual(clipped, [], `controls clipped at ${width}px: ${clipped.join(', ')}`)
      }
      await preview.locator('header button').first().tap()
      const dialog = page.getByRole('dialog')
      await dialog.waitFor()
      assert.doesNotMatch(await dialog.innerText(), /footer/i)
      await page.keyboard.press('Escape')
      await dialog.waitFor({ state: 'hidden' })
      const links = preview.locator('header nav .chrome-drag-item')
      const firstToggle = links.first().getByRole('button')
      assert.equal(await firstToggle.getAttribute('aria-pressed'), 'true')
      await firstToggle.tap()
      assert.equal(await firstToggle.getAttribute('aria-pressed'), 'false')
      // Cross the reorder threshold inside the second item. A single drop on
      // the leading edge can finish before WebKit delivers a dragover there.
      const handle = links.first().locator('.chrome-drag-label')
      await handle.hover()
      const target = await links.nth(1).boundingBox()
      assert.ok(target)
      await page.mouse.down()
      try {
        await page.mouse.move(target.x + target.width * 0.75, target.y + target.height / 2, { steps: 12 })
      } finally {
        await page.mouse.up()
      }
      await links.first().getByRole('button', { pressed: true }).waitFor()
      await page.route('**/api/admin/save-site-chrome', route => route.fulfill({ json: { code: 0, result: true } }))
      const posted = page.waitForRequest('**/api/admin/save-site-chrome')
      await page.getByRole('button', { name: 'Save', exact: true }).tap()
      const { settings } = (await posted).postDataJSON()
      assert.deepEqual(settings.header.map(item => [item.id, item.enabled]), [['links', true], ['sponsors', false]])
    } finally { await page.close() }
  })

  test(`${engine}: layout editor keeps touch dialogs on the lower panel and follows the keyboard`, async () => {
    const page = await browsers[engine].newPage({ viewport: { width: 669, height: 735 }, hasTouch: true })
    try {
      await page.route('**/api/admin/site-chrome', route => route.fulfill({ json: { code: 0, result: {} } }))
      await page.goto(`${origin}/assets/test/fixtures/browser/admin-translated-layout.html?kind=chrome&lang=en`)
      const preview = page.locator('section:has(> header nav[aria-label="Header navigation preview"])')
      const dialog = page.getByRole('dialog').last()
      const checkPanel = async () => {
        await dialog.waitFor()
        await dialog.evaluate(el => Promise.all(el.getAnimations().map(animation => animation.finished)))
        const box = await dialog.boundingBox()
        // The lower panel extends 421.5 pt from the fold to the safe bottom.
        const height = page.viewportSize().height
        assert.ok(box.y >= height - 421.5 && box.y + box.height <= height, JSON.stringify({ height, box }))
        assert.ok(await dialog.evaluate(el => el.scrollWidth <= el.clientWidth + 1))
      }
      await preview.locator('header button').first().tap()
      await checkPanel()
      await page.keyboard.press('Escape')
      await dialog.waitFor({ state: 'hidden' })
      await page.setViewportSize({ width: 669, height: 779 })
      await preview.locator('header nav button').last().tap()
      await checkPanel()
      const title = dialog.locator('input').first()
      await title.fill('Campus')
      await page.setViewportSize({ width: 669, height: 205 })
      await page.waitForFunction(() => {
        const field = document.activeElement?.getBoundingClientRect()
        return document.activeElement?.tagName === 'INPUT' && field.top >= 0 && field.bottom <= innerHeight
      }, null, { timeout: 4000 })
      assert.equal(await title.inputValue(), 'Campus')
      await page.setViewportSize({ width: 669, height: 735 })
      await checkPanel()
      assert.equal(await title.inputValue(), 'Campus')
    } finally { await page.close() }
  })

  test(`${engine}: layout editor keeps long entries and their actions usable by touch`, async () => {
    const page = await browsers[engine].newPage({ viewport: { width: 320, height: 630 }, hasTouch: true })
    const item = { id: 'custom', type: 'link', label: 'Studierendenverwaltung'.repeat(5), url: '/test', enabled: true }
    const config = {
      brandType: 'text', brandText: 'YourTJHub'.repeat(8),
      header: [item], mainMenu: [item], resources: [item], sidebarGroups: [{ id: 'group', title: 'Links', items: [item] }],
      footerInfo: { list: [{ name: item.label, url: item.url }], primary: [{ content: item.label }] },
    }
    try {
      await page.route('**/api/admin/site-chrome', route => route.fulfill({ json: { code: 0, result: config } }))
      await page.goto(`${origin}/assets/test/fixtures/browser/admin-translated-layout.html?kind=chrome&lang=de&theme=gf-dark`)
      const links = page.locator('header nav .chrome-drag-item')
      await links.nth(2).waitFor()
      const actions = page.locator('.chrome-drag-item button')
      assert.equal(await actions.count(), 10)
      const inaccessible = await actions.evaluateAll(buttons => buttons.filter(button => {
        const box = button.getBoundingClientRect()
        return !button.getAttribute('aria-label') || box.left < 0 || box.right > innerWidth ||
          box.width < 44 || box.height < 44 || getComputedStyle(button.parentElement).opacity === '0'
      }).map(button => button.outerHTML.slice(0, 70)))
      assert.deepEqual(inaccessible, [])
      await links.nth(2).locator('button').first().tap()
      const dialog = page.getByRole('dialog').last()
      await dialog.waitFor()
      const label = dialog.locator('input').first()
      assert.equal(await label.inputValue(), item.label)
      await label.fill('Campus')
      await page.setViewportSize({ width: 590, height: 190 })
      const submit = dialog.locator('button[type=submit]')
      await submit.scrollIntoViewIfNeeded()
      const box = await dialog.boundingBox()
      assert.ok(box.y >= -1 && box.y + box.height <= 191, JSON.stringify(box))
      await submit.tap()
      await dialog.waitFor({ state: 'hidden' })
      assert.equal(await links.nth(2).textContent(), 'Campus')
      await page.setViewportSize({ width: 320, height: 630 })
      await page.locator('aside footer button').tap()
      await dialog.waitFor()
      assert.ok(await dialog.evaluate(el => el.scrollWidth <= el.clientWidth + 1))
      await dialog.locator('footer button[data-slot=button]').first().tap()
      const field = dialog.locator('input').first()
      await field.focus()
      // The iOS keyboard, accessory bar and native workspace header can leave only 58 CSS pixels.
      await page.setViewportSize({ width: 750, height: 58 })
      await dialog.evaluate(async el => {
        await Promise.all(el.getAnimations().map(animation => animation.finished))
        await new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve)))
      })
      const fullyVisible = target => target.evaluate(el => {
        const frame = el.closest('[role=dialog]').getBoundingClientRect()
        const rect = el.getBoundingClientRect()
        return rect.width > 0 && rect.height >= 35 &&
          rect.top >= Math.max(0, frame.top) - 1 && rect.bottom <= Math.min(innerHeight, frame.bottom) + 1
      })
      assert.equal(await field.evaluate(el => el === document.activeElement), true)
      assert.ok(await fullyVisible(field), 'the focused input stays inside the resized dialog')
      await dialog.evaluate(el => { el.scrollTop = el.scrollHeight })
      assert.ok(await fullyVisible(submit), 'the full save action is reachable at the end of the dialog')
    } finally { await page.close() }
  })
}
