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

for (const isEditing of [false, true]) {
  for (const mode of isEditing ? ['edit', 'unchanged'] : ['edit', 'unchanged', 'withdraw-direct', 'withdraw-leave']) {
    const editWhileWaiting = mode !== 'unchanged'
    test(`topic ${isEditing ? 'update' : 'publish'} ${mode}`, { timeout: 20000 }, async () => {
      const page = await browser.newPage(mode.startsWith('withdraw-') ? {viewport: {width: 390, height: 844}} : {})
      let releaseWrite
      const writeGate = new Promise(resolve => { releaseWrite = resolve })
      let recordWrite
      const writeStarted = new Promise(resolve => { recordWrite = resolve })
      let hitPost = false
      const writes = []
      await page.route('**/*', async route => {
        const url = new URL(route.request().url())
        if (url.origin !== origin) return route.abort()
        if (url.pathname === '/api/forum/topics/write' && route.request().method() === 'POST') {
          const payload = route.request().postDataJSON()
          writes.push(payload)
          if (writes.length === 1) {
            recordWrite(payload)
            await writeGate
          }
          return route.fulfill({json: {code: 0, result: 17}})
        }
        if (url.pathname === '/p/post/17') {
          hitPost = true
          return route.fulfill({contentType: 'text/html', body: '<h1>Topic page</h1>'})
        }
        if (url.pathname === '/drafts') return route.fulfill({contentType: 'text/html', body: '<h1>Draft list</h1>'})
        if (url.pathname.startsWith('/api/')) return route.fulfill({status: 503, json: {}})
        return route.continue()
      })
      try {
        await page.goto(`${origin}/assets/test/fixtures/browser/publish-inflight.html?lang=zh&editing=${isEditing ? 1 : 0}`)
        const body = page.locator('.vditor-wysiwyg [contenteditable="true"]')
        await body.fill('第一版正文')
        await page.getByRole('button', {name: isEditing ? '更新内容' : '发布内容', exact: true}).click({timeout: 8000})
        const posted = await writeStarted
        assert.equal(posted.content, '第一版正文')
        assert.equal(posted.topicStatus, 1)
        assert.equal(posted.topicId, isEditing ? 17 : undefined)
        if (editWhileWaiting) {
          await body.focus()
          await page.keyboard.press('End')
          await page.keyboard.insertText('｜回包前新增')
          assert.match(await body.innerText(), /回包前新增/)

        }
        releaseWrite()
        if (!editWhileWaiting) {
          await page.getByRole('heading', {name: 'Topic page'}).waitFor()
          assert.equal(hitPost, true)
        } else {
          await page.waitForFunction(() => location.pathname === '/p/post/17' || Array.from(document.querySelectorAll('button')).some(b => !b.disabled && /^(更新内容|发布内容)$/.test(b.textContent.trim())))
          assert.equal(hitPost, false, 'successful write must not silently navigate away from new edits')
          assert.match(await body.innerText(), /回包前新增/)
          await page.getByText('之后输入的内容还未提交，已保留在编辑器中。', {exact: false}).waitFor()
          if (process.env.YOURTJ_REVIEW_SCREENSHOTS) {
            await mkdir(process.env.YOURTJ_REVIEW_SCREENSHOTS, { recursive: true })
            await page.screenshot({ path: `${process.env.YOURTJ_REVIEW_SCREENSHOTS}/publish-inflight-${isEditing ? 'update' : 'create'}.png` })
          }
          assert.equal(writes.length, 1)
          if (mode.startsWith('withdraw-')) {
            if (mode === 'withdraw-leave') {
              await page.evaluate(() => { window.departed = window.leavePublishFixture() })
            }
            const container = mode === 'withdraw-leave' ? page.getByRole('dialog') : page
            const draftButton = container.getByRole('button', { name: /^(保存草稿|撤回提交并保存为草稿)$/ })
            const visibleLabel = (await draftButton.innerText()).trim()
            assert.equal(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth), true)
            if (process.env.YOURTJ_REVIEW_SCREENSHOTS) {
              await mkdir(process.env.YOURTJ_REVIEW_SCREENSHOTS, { recursive: true })
              await draftButton.scrollIntoViewIfNeeded()
              await page.screenshot({ path: `${process.env.YOURTJ_REVIEW_SCREENSHOTS}/publish-inflight-${mode}-390.png` })
            }
            await draftButton.click()
            if (mode === 'withdraw-leave') await page.evaluate(() => window.departed)
            else await page.getByRole('heading', {name: 'Draft list'}).waitFor()
            assert.equal(writes[1]?.topicStatus, 0, 'withdrawal moves the existing submission to draft')
            assert.equal(visibleLabel, '撤回提交并保存为草稿', 'draft action must disclose withdrawal')
          } else {
            await page.getByRole('button', {name: '更新内容', exact: true}).click()
            await page.getByRole('heading', {name: 'Topic page'}).waitFor()
            assert.equal(writes[1]?.topicStatus, 1)
          }
          assert.equal(writes.length, 2)
          assert.equal(writes[1].topicId, 17)
          assert.equal(writes[1].identity, undefined)
          assert.equal(writes[1].content, '第一版正文｜回包前新增')
        }
      } finally { releaseWrite(); await page.close() }
    })
  }
}
