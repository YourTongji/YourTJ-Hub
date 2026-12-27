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
  browser = await chromium.launch(process.env.PLAYWRIGHT_CHROMIUM_EXECUTABLE_PATH ? { executablePath: process.env.PLAYWRIGHT_CHROMIUM_EXECUTABLE_PATH } : {})
})
after(async () => { await browser?.close(); await server?.close() })

const sticker = { name: 'huaji', displayName: '滑稽', url: '/sticker/huaji.png', pack: 'official' }
const surfaces = [
  { name: 'quick moment', path: 'quick-publish.html', outsideText: '快速发布' },
  { name: 'quick question', path: 'quick-publish.html?type=1', outsideText: '快速发布' },
  { name: 'publish page', path: 'publish-images.html', outsideSelector: 'input[placeholder="输入内容标题"]' },
  { name: 'reply composer', path: 'reply-draft.html', outsideSelector: '#post-composer-title' },
]

async function isMoreRow(button) {
  return button.evaluate(el => el.closest('.vditor-hint') !== null)
}

async function clickToolbar(page, type) {
  const button = page.locator(`.vditor-toolbar button[data-type="${type}"]`).first()
  const more = page.locator('.vditor-toolbar button[data-type="more"]')
  const emoji = page.locator('.vditor-panel:has(.vditor-emojis)').first()
  const sticker = page.locator('.gf-sticker-picker')
  // More rows can be CSS-visible but covered by the open picker. The actual
  // toolbar's More trigger remains the user's way out of that overlay.
  // Exercise that pointer action, require both pickers to close, and reopen
  // More if its native toggle closed the menu. Never force-click a covered row.
  if (await isMoreRow(button) && (await emoji.isVisible() || await sticker.isVisible())) {
    await more.click()
    await emoji.waitFor({ state: 'hidden' })
    await sticker.waitFor({ state: 'hidden' })
  }
  if (!(await button.isVisible())) await more.click()
  await button.click()
  return button
}

// Click real unobscured editor text or blank space rather than dispatching a
// synthetic click through the overlay. First scroll the editable into view.
async function clickBody(page, editor, onText, type) {
  await editor.scrollIntoViewIfNeeded()
  const point = await editor.evaluate((el, onText) => {
    const visible = (x, y) => {
      const hit = document.elementFromPoint(x, y)
      return hit && el.contains(hit)
    }
    const rect = el.getBoundingClientRect()
    if (onText) {
      const walker = document.createTreeWalker(el, NodeFilter.SHOW_TEXT)
      let node
      while ((node = walker.nextNode())) {
        if (!node.textContent.trim()) continue
        const range = document.createRange()
        // A line may start underneath the picker while its trailing glyphs
        // remain visible. Inspect individual glyph bounds, not just its start.
        for (let i = 0; i < node.length; i++) {
          if (!node.data[i].trim()) continue
          range.setStart(node, i)
          range.setEnd(node, i + 1)
          for (const glyph of range.getClientRects()) {
            if (!glyph.width || !glyph.height) continue
            const x = glyph.left + glyph.width / 2
            const y = glyph.top + glyph.height / 2
            if (visible(x, y)) return { x, y }
          }
        }
      }
    } else {
      // A point to the right of the short test sentence is editable blank space.
      for (let y = rect.top + 8; y < rect.bottom - 8; y += 8) {
        for (let x = rect.right - 12; x > rect.left + rect.width * 0.6; x -= 12) {
          if (visible(x, y)) return { x, y }
        }
      }
    }
    return null
  }, onText)
  assert.ok(point, `an actual outside-${type} editor ${onText ? 'text' : 'blank'} click target is visible`)
  await page.mouse.click(point.x, point.y)
  assert.ok(await editor.evaluate(el => el.contains(document.activeElement) || document.activeElement === el))
}

for (const width of [1280, 390]) for (const surface of surfaces) {
  test(`editor emoji/sticker outside dismissal in ${surface.name} at ${width}px`, async () => {
    const page = await browser.newPage({ viewport: { width, height: 950 } })
    try {
      await page.route('**/api/forum/anonymous/state', route => route.fulfill({ status: 503, json: { code: 1, messageCode: 'anonymous.unavailable' } }))
      await page.route('**/api/forum/stickers', route => route.fulfill({ json: { code: 0, result: [sticker] } }))
      await page.route('**/api/forum/sticker-packs', route => route.fulfill({ json: { code: 0, result: [] } }))
      await page.route('**/api/forum/my-sticker-packs', route => route.fulfill({ json: { code: 0, result: [] } }))
      await page.route('**/api/forum/my-stickers', route => route.fulfill({ json: { code: 0, result: [] } }))
      await page.route('**/api/forum/stickers/resolve', route => route.fulfill({ json: { code: 0, result: [sticker] } }))
      await page.route('**/sticker/huaji.png', route => route.fulfill({ contentType: 'image/svg+xml', body: '<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64"><circle cx="32" cy="32" r="30" fill="orange"/></svg>' }))
      await page.goto(`${origin}/assets/test/fixtures/browser/${surface.path}`)
      const editor = page.locator('.vditor [contenteditable="true"]:visible').first()
      await editor.waitFor()
      const emojiPanel = page.locator('.vditor-panel:has(.vditor-emojis)').first()
      const stickerPanel = page.locator('.gf-sticker-picker')
      const outside = surface.outsideText
        ? page.getByText(surface.outsideText, { exact: true }).first()
        : page.locator(surface.outsideSelector).first()
      const panels = { emoji: emojiPanel, sticker: stickerPanel }
      for (const type of ['emoji', 'sticker']) {
        for (const where of ['text', 'blank', 'header']) {
          // Wrap real text onto multiple lines so a panel covering the
          // first characters does not make the text-target scenario impossible.
          await editor.fill(where === 'text' ? '正文内容编辑'.repeat(48) : '正文')
          await clickToolbar(page, type)
          await panels[type].waitFor({ state: 'visible' })
          if (where === 'header') await outside.click()
          else {
            await clickBody(page, editor, where === 'text', type)
            await page.keyboard.insertText('续')
            assert.match(await editor.innerText(), /续/)
          }
          await panels[type].waitFor({ state: 'hidden' })
        }
      }
      // Existing trigger is never prematurely handled by the document listener.
      // The narrow toolbar can hide the sticker row inside More after selection.
      // In that case More is itself an outside action; reopening the row works.
      const stickerButton = await clickToolbar(page, 'sticker')
      await stickerPanel.waitFor({ state: 'visible' })
      if (!(await isMoreRow(stickerButton))) await stickerButton.click()
      else await page.locator('.vditor-toolbar button[data-type="more"]').click()
      await stickerPanel.waitFor({ state: 'hidden' })
      await clickToolbar(page, 'sticker')
      await stickerPanel.waitFor({ state: 'visible' })
      await stickerPanel.locator('.gf-sticker-tab-text').first().click()
      await stickerPanel.waitFor({ state: 'visible' })
      await clickToolbar(page, 'emoji')
      await emojiPanel.waitFor({ state: 'visible' })
      await stickerPanel.waitFor({ state: 'hidden' })
      const emojiButton = page.locator('.vditor-toolbar button[data-type="emoji"]').first()
      if (!(await isMoreRow(emojiButton))) {
        await emojiButton.click()
        await emojiPanel.waitFor({ state: 'hidden' })
        await clickToolbar(page, 'emoji')
        await emojiPanel.waitFor({ state: 'visible' })
      } else {
        await page.locator('.vditor-toolbar button[data-type="more"]').click()
        await emojiPanel.waitFor({ state: 'hidden' })
        await clickToolbar(page, 'emoji')
        await emojiPanel.waitFor({ state: 'visible' })
      }
      const beforeEmoji = await editor.innerHTML()
      await emojiPanel.locator('button[data-value]').first().click()
      await emojiPanel.waitFor({ state: 'hidden' })
      await page.waitForFunction(before => {
        const el = [...document.querySelectorAll('.vditor [contenteditable="true"]')].find(node => node.getClientRects().length)
        return el && el.innerHTML !== before
      }, beforeEmoji)
      await clickToolbar(page, 'emoji')
      await emojiPanel.waitFor({ state: 'visible' })
      await clickToolbar(page, 'sticker')
      await stickerPanel.waitFor({ state: 'visible' })
      await emojiPanel.waitFor({ state: 'hidden' })
      // Internal sticker choice must still insert rather than being dismissed
      // on pointerdown before its click handler.
      await stickerPanel.locator('.gf-sticker-cell').first().click()
      await stickerPanel.waitFor({ state: 'hidden' })
      await page.waitForFunction(() => document.querySelector('.vditor [contenteditable="true"] .gf-sticker-inline') !== null)
    } finally { await page.close() }
  })
}
