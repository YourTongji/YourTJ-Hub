import assert from 'node:assert/strict'
import { after, before, test } from 'node:test'
import { mkdir } from 'node:fs/promises'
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

for (const scenario of ['save then edit', 'discard then edit', 'save without further edits', 'edit during save']) {
test(`delayed draft navigation: ${scenario}`, { timeout: 25000 }, async () => {
  const page = await browser.newPage({ viewport: { width: 1280, height: 900 } })
  page.on('pageerror', e => console.log('pageerror', e.message))
  let sawRequest
  const held = new Promise(resolve => { sawRequest = resolve })
  let sendDestination
  const response = new Promise(resolve => { sendDestination = resolve })
  let sentBody
  let sawSave
  const saveHeld = new Promise(resolve => { sawSave = resolve })
  let completeSave
  const saveResponse = new Promise(resolve => { completeSave = resolve })
  try {
    await page.route('**/*', async route => {
      const url = new URL(route.request().url())
      if (url.origin !== origin) return route.abort()
      if (url.pathname === '/api/forum/topics/write') {
        sentBody = route.request().postDataJSON().content
        sawSave()
        if (scenario === 'edit during save') await saveResponse
        return route.fulfill({json: {code: 0, result: 17}})
      }
      if (url.pathname === '/drafts') {
        sawRequest()
        return route.fulfill({ json: await response })
      }
      if (url.pathname.startsWith('/api/')) return route.fulfill({ status: 503, json: {} })
      return route.continue()
    })
    await page.goto(`${origin}/assets/test/fixtures/browser/publish-delayed.html?lang=zh`)
    const body = page.locator('.vditor-wysiwyg [contenteditable="true"]')
    await body.fill('保存前内容')
    await page.evaluate(() => { window.leaveOutcome = window.testLeavePublish() })
    const dialog = page.getByRole('dialog')
    await dialog.getByRole('button', { name: scenario === 'discard then edit' ? '不保存离开' : '保存草稿', exact: true }).click({timeout: 6000})
    if (scenario === 'edit during save') {
      await saveHeld
      // The dialog keeps real keyboard focus; emulate an editor callback that
      // was already queued while the request was in flight.
      await body.evaluate(element => {
        element.textContent = '保存期间更新'
        element.dispatchEvent(new InputEvent('input', {bubbles:true, inputType:'insertText', data:'保存期间更新'}))
      })
      completeSave()
      await dialog.getByRole('button', { name: '保存草稿', exact: true }).waitFor()
      await dialog.getByRole('button', { name: '继续编辑', exact: true }).click()
      assert.equal(sentBody, '保存前内容')
      assert.ok(!(await page.evaluate(() => window.leaveOutcome)).startsWith('/drafts'))
      assert.match(await body.innerText(), /保存期间更新/)
      return
    }
    await held
    assert.equal(sentBody, scenario.startsWith('save') ? '保存前内容' : undefined)
    if (!scenario.endsWith('without further edits')) {
      await body.focus()
      await page.keyboard.press('End')
      await page.keyboard.insertText('离页后新输入')
      assert.match(await body.innerText(), /离页后新输入/)
    }
    const layout = await page.evaluate(() => window.fixtureLayout)
    sendDestination({ component: 'drafts.index', version: '1.0', url: '/drafts?test=held', layout, props: { drafts: [], total: 0, pagination: { page: 1, hasNext: false } } })
    const committed = await page.evaluate(() => window.leaveOutcome)
    if (committed.startsWith('/drafts')) await body.waitFor({state:'detached'})
    if (scenario.endsWith('without further edits')) {
      assert.equal(committed, '/drafts?test=held')
    } else {
      assert.ok(!committed.startsWith('/drafts'), 'navigation must not silently drop newer edits: '+committed)
      assert.match(await body.innerText(), /离页后新输入/)
    }
  } finally { completeSave(); sendDestination({}); await page.close() }
})
}
