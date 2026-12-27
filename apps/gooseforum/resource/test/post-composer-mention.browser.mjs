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
  const executablePath = process.env.PLAYWRIGHT_CHROMIUM_EXECUTABLE_PATH
  browser = await chromium.launch({ executablePath })
})
after(async () => { await browser?.close(); await server?.close() })

for (const query of ['wa', 'zz']) {
  test(`Enter immediately after pasting @${query} uses the live Vditor text`, async () => {
    const page = await browser.newPage()
    try {
      await page.context().grantPermissions(['clipboard-write'], { origin })
      await page.route('**/api/forum/mention-targets?*', route => route.fulfill({
        json: { code: 0, result: [{ userId: 22, username: query + 'remote', avatarUrl: '', actorType: 'human' }] },
      }))
      await page.goto(`${origin}/assets/test/fixtures/browser/post-composer-mention.html`)
      const editor = page.locator('.vditor [contenteditable="true"]:visible').first()
      await editor.click()
      await page.evaluate(text => navigator.clipboard.writeText(text), query)
      await page.keyboard.type('@' + query)
      const options = page.locator('.gf-mention-option')
      await options.filter({ hasText: '@' + query + 'remote' }).waitFor()
      await page.keyboard.press('Backspace')
      await page.keyboard.press('Backspace')
      await options.filter({ hasText: '@target' }).waitFor()
      assert.equal((await editor.innerText()).trim(), '@')

      // Vditor can update the DOM before notifying the composer about the paste.
      await page.keyboard.press('ControlOrMeta+v')
      assert.equal((await editor.innerText()).trim(), '@' + query)
      // Check the next paint, without waiting for Vditor's delayed input callback.
      await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))))
      assert.equal(await options.filter({ hasText: '@target' }).count(), 0)
      await page.keyboard.press('Enter')
      if (query === 'wa') {
        assert.equal((await editor.innerText()).trim(), '@wavery')
      } else {
        await page.keyboard.type('next')
        assert.match((await editor.innerText()).trim(), /^@zz\n+next$/)
      }
    } finally { await page.close() }
  })
}
