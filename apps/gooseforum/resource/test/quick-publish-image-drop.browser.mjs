import assert from 'node:assert/strict'
import { mkdir } from 'node:fs/promises'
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

const gif = 'R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7'

async function drag(target, type, names) {
  return target.evaluate((el, { type, names, gif }) => {
    const dataTransfer = new DataTransfer()
    const bytes = Uint8Array.from(atob(gif), c => c.charCodeAt(0))
    for (const name of names) dataTransfer.items.add(new File([bytes], name, { type: 'image/gif' }))
    const event = new DragEvent(type, { bubbles: true, cancelable: true, dataTransfer })
    el.dispatchEvent(event)
    return event.defaultPrevented
  }, { type, names, gif })
}

async function waitImages(page, names) {
  await page.waitForFunction(expected => {
    const images = Array.from(document.querySelectorAll('.gf-image-scroll-track img'))
    return JSON.stringify(images.map(img => img.alt)) === JSON.stringify(expected)
      && images.every(img => img.getAttribute('src')?.includes('topic-feed-art.svg'))
  }, names)
}

for (const width of [1280, 390]) {
  test(`quick publisher image drop targets preserve shared upload and order at ${width}px`, async () => {
    const page = await browser.newPage({ viewport: { width, height: 844 } })
    const initNames = []
    let uploads = 0
    try {
      await page.route('**/api/forum/anonymous/state', route => route.fulfill({ status: 503, json: { code: 1, messageCode: 'anonymous.unavailable' } }))
      await page.route('**/file/img-upload/init', route => {
        initNames.push(route.request().postDataJSON().filename)
        return route.fulfill({ json: { code: 0, result: { mode: 'proxy' } } })
      })
      await page.route('**/file/img-upload', route => route.fulfill({ json: { code: 0, result: { url: `/assets/test/fixtures/browser/topic-feed-art.svg?drop=${++uploads}` } } }))
      await page.goto(`${origin}/assets/test/fixtures/browser/quick-publish.html`)
      const button = page.getByRole('button', { name: '快捷传图', exact: true })
      const tip = page.getByText('点击或拖拽添加图片', { exact: true })
      await button.waitFor()
      await tip.waitFor()
      const area = button.locator('..')
      const normalBorder = await button.evaluate(el => getComputedStyle(el).borderTopColor)
      assert.equal(await drag(button, 'dragenter', ['hover.gif']), true)
      assert.equal(await drag(button, 'dragover', ['hover.gif']), true)
      await page.waitForFunction(normal => {
        const el = document.querySelector('[data-drag-active="true"] button')
        return el && getComputedStyle(el).borderTopColor !== normal
      }, normalBorder)
      if (process.env.YOURTJ_REVIEW_SCREENSHOTS) {
        await mkdir(process.env.YOURTJ_REVIEW_SCREENSHOTS, { recursive: true })
        await page.screenshot({ path: `${process.env.YOURTJ_REVIEW_SCREENSHOTS}/quick-publish-drop-active-${width}.png` })
      }
      assert.equal(await drag(button, 'dragleave', ['hover.gif']), false)
      assert.equal(await area.getAttribute('data-drag-active'), 'false')
      await page.waitForFunction(normal => getComputedStyle(document.querySelector('[data-drag-active] button')).borderTopColor === normal, normalBorder)
      // Cover browser-delivered cancellation/focus events without assuming an
      // OS file manager dispatches dragend to the target page on Escape.
      for (const finish of ['dragend', 'blur', 'drop']) {
        assert.equal(await drag(button, 'dragenter', ['hover.gif']), true)
        assert.equal(await area.getAttribute('data-drag-active'), 'true')
        assert.equal(await page.evaluate(type => {
          const target = type === 'blur' ? window : document.body
          return target.dispatchEvent(new Event(type, { bubbles: type !== 'blur', cancelable: true }))
        }, finish), true)
        assert.equal(await area.getAttribute('data-drag-active'), 'false')
      }
      assert.equal(uploads, 0)
      // Prompt text and icon are both actual drop targets, with no duplicate transfer.
      assert.equal(await drag(tip, 'dragenter', ['first.gif', 'second.gif']), true)
      assert.equal(await drag(tip, 'drop', ['first.gif', 'second.gif']), true)
      await waitImages(page, ['first', 'second'])
      assert.equal(await area.getAttribute('data-drag-active'), 'false')
      assert.equal(await drag(button.locator('svg'), 'drop', ['third.gif']), true)
      await waitImages(page, ['first', 'second', 'third'])
      assert.equal(await area.getAttribute('data-drag-active'), 'false')
      // Existing chooser path remains active alongside external drops.
      await page.locator('.gf-image-scroll-track input[type="file"]').setInputFiles({
        name: 'picked.gif', mimeType: 'image/gif', buffer: Buffer.from(gif, 'base64'),
      })
      await waitImages(page, ['first', 'second', 'third', 'picked'])
      // Internal sorting still updates order, not upload count. An internal text
      // drag over the new add target is not treated as an external file drag.
      assert.equal(await button.evaluate(el => {
        const dataTransfer = new DataTransfer()
        dataTransfer.setData('text/plain', 'internal-thumbnail')
        const event = new DragEvent('dragover', { bubbles: true, cancelable: true, dataTransfer })
        el.dispatchEvent(event)
        return event.defaultPrevented
      }), false)
      await page.getByRole('button', { name: '向右移动', exact: true }).first().click()
      await waitImages(page, ['second', 'first', 'third', 'picked'])
      const editor = page.locator('.vditor [contenteditable="true"]:visible').first()
      await editor.waitFor()
      await editor.focus()
      assert.equal(await drag(editor, 'drop', ['body.gif']), true)
      await waitImages(page, ['second', 'first', 'third', 'picked', 'body'])
      await editor.evaluate((el, gif) => {
        const transfer = new DataTransfer()
        transfer.items.add(new File([Uint8Array.from(atob(gif), c => c.charCodeAt(0))], 'paste.gif', { type: 'image/gif' }))
        el.dispatchEvent(new ClipboardEvent('paste', { bubbles: true, cancelable: true, clipboardData: transfer }))
      }, gif)
      await waitImages(page, ['second', 'first', 'third', 'picked', 'body', 'paste'])
      assert.equal(uploads, 6)
      assert.deepEqual(initNames.slice().sort(), ['first.gif', 'second.gif', 'third.gif', 'picked.gif', 'body.gif', 'paste.gif'].sort())
      assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth))
      if (process.env.YOURTJ_REVIEW_SCREENSHOTS) {
        await page.screenshot({ path: `${process.env.YOURTJ_REVIEW_SCREENSHOTS}/quick-publish-drop-complete-${width}.png` })
      }
    } finally { await page.close() }
  })
}
