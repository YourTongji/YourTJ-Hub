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
// A doubled root text size stresses 200% text magnification at the narrowest
// supported CSS viewport, alongside reduced-height soft-keyboard layouts.
for (const [width, height, fontSize, continued] of [
  [320, 640, 16], [320, 640, 32], [320, 560, 32], [375, 667, 16], [390, 560, 16], [640, 720, 16],
  [640, 720, 16, true],
]) {
  test(`quick publisher mention candidates remain tappable at ${width}x${height}, ${fontSize}px text${continued ? ' after continued typing' : ''}`, async () => {
    const page = await browser.newPage({ viewport: { width, height } })
    try {
      // A late identity-state error must not move an already open candidate
      // panel. Control its timing rather than relying on a live backend error.
      let releaseState
      const stateReady = new Promise(resolve => { releaseState = resolve })
      await page.route('**/api/forum/anonymous/state', async route => {
        await stateReady
        await route.fulfill({ status: 503, json: { code: 1, messageCode: 'anonymous.unavailable' } })
      })
      await page.route('**/api/forum/mention-targets?*', route => route.fulfill({ json: { code: 0, result: Array.from({ length: 8 }, (_, i) => ({ userId: i + 2, username: `tester${i}`, nickname: `测试用户${i}`, avatarUrl: '', actorType: 'human' })) } }))
      await page.goto(`${origin}/assets/test/fixtures/browser/quick-publish.html`)
      await page.evaluate(size => { document.documentElement.style.fontSize = `${size}px` }, fontSize)
      const replySetting = page.getByRole('button', { name: '允许机器人回复', exact: true })
      await replySetting.click()
      await page.getByRole('switch').click()
      await page.keyboard.press('Escape')
      const editor = page.locator('.vditor [contenteditable="true"]:visible').first()
      await editor.waitFor()
      await editor.click()
      const last = page.locator('.gf-mention-option').last()
      if (continued) {
        await page.keyboard.type('@te')
        await last.waitFor()
        await page.keyboard.type('st')
      } else {
        await page.keyboard.type('@test')
      }
      await last.waitFor()
      releaseState()
      await page.locator('[role="status"]').filter({ hasText: '匿名身份暂时不可用' }).waitFor()
      const panelBox = await page.locator('.gf-mention-panel').boundingBox()
      assert.ok(panelBox && panelBox.y >= 0 && panelBox.y + panelBox.height <= height, `panel must fit before any scrolling: ${JSON.stringify(panelBox)}`)
      assert.ok(panelBox.x >= 0 && panelBox.x + panelBox.width <= width, 'candidate panel must fit horizontally')
      assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth), 'page must not overflow horizontally')
      await last.scrollIntoViewIfNeeded()
      const box = await last.boundingBox()
      assert.ok(box && box.y >= 0 && box.y + box.height <= height, 'last candidate must be in viewport')
      const visibility = await last.evaluate(el => {
        const r = el.getBoundingClientRect()
        const hit = document.elementFromPoint(r.x + r.width / 2, r.y + r.height / 2)
        return { visible: el.contains(hit), hit: hit?.outerHTML.slice(0, 160), option: r.toJSON(), panel: el.parentElement.getBoundingClientRect().toJSON(), editor: document.querySelector('.gf-modal-editor').getBoundingClientRect().toJSON() }
      })
      assert.ok(visibility.visible, `last candidate must not be clipped or covered: ${JSON.stringify(visibility)}`)
      await last.click({ timeout: 3000 })
      await page.waitForFunction(() => document.querySelector('.vditor [contenteditable="true"]')?.textContent.includes('@tester7'))
      await page.locator('.gf-mention-panel').waitFor({ state: 'detached' })
      await replySetting.click()
      assert.equal(await page.getByRole('switch').getAttribute('aria-checked'), 'false', 'reply choice must survive editing and reopening settings')
    } finally { await page.close() }
  })
}
