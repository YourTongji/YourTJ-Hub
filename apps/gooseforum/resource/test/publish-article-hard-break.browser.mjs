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

test('an article paragraph keeps a hard break through draft save, reopen and preview', async () => {
  const page = await browser.newPage({ viewport: { width: 1440, height: 900 } })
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
    await page.goto(fixture + encodeURIComponent('甲'))
    await body.press('Control+End')
    await page.clock.install()
    await body.press('Shift+Enter')
    await page.clock.runFor(850) // Cross Vditor's input debounce before typing on the new line.
    assert.ok(await body.evaluate(el => {
      const selection = window.getSelection()
      if (!selection?.isCollapsed || document.activeElement !== el) return false
      const paragraph = el.querySelector('p')
      const firstLine = document.createRange()
      firstLine.selectNodeContents(paragraph.firstChild)
      const lineAtCaret = selection.getRangeAt(0).cloneRange()
      lineAtCaret.setEnd(paragraph, paragraph.childNodes.length)
      return [...lineAtCaret.getClientRects()].some(rect => rect.top >= firstLine.getBoundingClientRect().bottom)
    }), 'the focused caret stays after the hard break')
    await page.keyboard.insertText('乙')
    const editingText = await body.innerText()
    await page.getByRole('button', { name: '保存草稿', exact: true }).click()
    await page.waitForURL('**/drafts')
    assert.equal(saved, '甲  \n乙')
    assert.equal(editingText, '甲\n乙')

    await page.goto(fixture + encodeURIComponent(saved))
    await body.locator('p > br').waitFor({ state: 'attached' })
    assert.equal(await body.innerText(), '甲\n乙')
    const preview = page.locator('.vditor-toolbar [data-type=preview]')
    if (!await preview.isVisible()) await page.locator('.vditor-toolbar [data-type=more]').click()
    await preview.click()
    const paragraph = page.locator('.vditor-preview:visible p')
    assert.equal(await paragraph.innerText(), '甲\n乙')
  } finally { await page.close() }
})
