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
after(async () => {
  await Promise.all(Object.values(browsers).map(browser => browser.close()))
  await server?.close()
})

for (const engine of ['chromium', 'webkit']) {
  for (const [where, source, expected] of [
    ['keyboard', '甲', '甲  \n乙'],
    ['fast', '甲', '甲  \n乙'],
    ['undo', '甲', '甲  \n乙'],
    ['fast-double', '甲', '甲\n\n乙'],
    ['paragraph', '甲', '甲  \n乙'],
    ['twice', '甲', '甲\n\n乙'],
    ['enter', '甲', '甲\n\n乙'],
    ['middle', '甲丙', '甲  \n乙丙'],
    ['reopened', '甲  \n中', '甲  \n中  \n乙'],
    ['soft', '甲\n中', '甲\n中  \n乙'],
  ]) test(`${engine}: article hard break at ${where} survives save and reopen`, async () => {
    const page = await browsers[engine].newPage({ viewport: { width: 1440, height: 900 } })
    try {
      let saved
      await page.route('**/*', route => {
        const url = new URL(route.request().url())
        if (url.origin !== origin) return route.abort()
        if (url.pathname === '/api/forum/topics/write') {
          saved = route.request().postDataJSON().content
          return route.fulfill({ json: { code: 0, result: { id: 17 } } })
        }
        if (url.pathname === '/drafts') return route.fulfill({ body: 'Draft saved' })
        if (url.pathname.startsWith('/api/')) return route.fulfill({ json: { code: 0, result: {} } })
        return route.continue()
      })
      const fixture = `${origin}/assets/test/fixtures/browser/publish-images.html?type=3&body=`
      const body = page.locator('.vditor-wysiwyg [contenteditable=true]')
      await page.goto(fixture + encodeURIComponent(source))
      await body.locator('p').first().waitFor()
      await body.focus()
      const mac = await page.evaluate(() => /Mac/i.test(navigator.platform))
      if (where === 'keyboard') {
        await body.press(mac ? 'Meta+ArrowRight' : 'Control+End')
      } else {
        // Browsers can place a caret at either (text, length) or (p, children.length).
        await body.evaluate((el, middle) => {
          const p = el.querySelector('p')
          if (middle) window.getSelection().collapse(p.firstChild, 1)
          else window.getSelection().collapse(p, p.childNodes.length)
        }, where === 'middle')
      }
      await page.clock.install()
      await page.keyboard.press(where === 'enter' ? 'Enter' : 'Shift+Enter')
      if (where === 'twice' || where === 'fast-double') {
        if (where === 'twice') await page.clock.runFor(850)
        await page.keyboard.press('Shift+Enter')
      }
      if (!where.startsWith('fast')) await page.clock.runFor(850) // Let Vditor normalize the line before typing.
      assert.ok(await body.evaluate(el => document.activeElement === el && getSelection()?.isCollapsed))
      await page.keyboard.insertText('乙')
      await page.clock.runFor(850)
      if (where === 'undo') {
        const modifier = mac ? 'Meta' : 'Control'
        await page.keyboard.press(modifier + '+z')
        await page.clock.runFor(850)
        assert.doesNotMatch(await body.innerText(), /乙/)
        await page.keyboard.press(modifier + '+y') // Vditor binds redo to ⌘Y / Ctrl+Y.
        await page.clock.runFor(850)
      }
      const editingText = await body.innerText()
      await page.getByRole('button', { name: '保存草稿', exact: true }).click()
      await page.waitForURL('**/drafts')
      assert.equal(saved, expected)
      const lines = expected.replaceAll('  \n', '\n')
      assert.equal(editingText, lines)

      await page.goto(fixture + encodeURIComponent(saved))
      const paragraphs = where === 'enter' || where === 'twice' || where === 'fast-double'
      await body.locator(paragraphs ? 'p + p' : 'p > br').first().waitFor({ state: 'attached' })
      assert.equal(await body.innerText(), lines)
      if (paragraphs) {
        assert.equal(await body.locator('p').count(), 2)
        return
      }
      if (where !== 'soft') {
        const preview = page.locator('.vditor-toolbar [data-type=preview]')
        if (!await preview.isVisible()) await page.locator('.vditor-toolbar [data-type=more]').click()
        await preview.click()
        const paragraph = page.locator('.vditor-preview:visible p')
        assert.equal(await paragraph.innerText(), lines)
        if (where === 'keyboard' && process.env.YOURTJ_REVIEW_SCREENSHOTS) {
          await page.screenshot({ path: `${process.env.YOURTJ_REVIEW_SCREENSHOTS}/article-break-${engine}.png` })
        }
      }
    } finally { await page.close() }
  })
}
