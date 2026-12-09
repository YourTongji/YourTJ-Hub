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
  for (const mode of isEditing ? ['edit', 'unchanged'] : ['edit', 'unchanged', 'withdraw-direct', 'withdraw-leave', 'withdraw-edit']) {
    const editWhileWaiting = mode !== 'unchanged'
    test(`topic ${isEditing ? 'update' : 'publish'} ${mode}`, { timeout: 20000 }, async () => {
      const page = await browser.newPage(mode.startsWith('withdraw-') ? {viewport: {width: 390, height: 844}} : {})
      let releaseWrite
      const writeGate = new Promise(resolve => { releaseWrite = resolve })
      let recordWrite
      const writeStarted = new Promise(resolve => { recordWrite = resolve })
      let releaseDraft
      const draftGate = new Promise(resolve => { releaseDraft = resolve })
      let recordDraft
      const draftStarted = new Promise(resolve => { recordDraft = resolve })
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
          } else if (writes.length === 2 && mode === 'withdraw-edit') {
            recordDraft()
            await draftGate
          }
          return route.fulfill({json: {code: 0, result: 17}})
        }
        if (url.pathname === '/p/post/17') {
          hitPost = true
          return route.fulfill({contentType: 'text/html', body: '<h1>Topic page</h1>'})
        }
        if (url.pathname === '/drafts') return route.fulfill({contentType: 'text/html', body: '<h1>Draft list</h1>'})
        if (url.pathname === '/leave') {
          if (route.request().isNavigationRequest())
            return route.fulfill({contentType: 'text/html', body: '<h1>Left editor</h1>'})
          return route.fulfill({status: 503, json: {}})
        }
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
              await page.evaluate(() => { void window.leavePublishFixture() })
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
            if (mode === 'withdraw-edit') {
              await draftStarted
              await body.focus()
              await page.keyboard.press('End')
              await page.keyboard.insertText('｜撤回回包前新增')
              releaseDraft()
              await page.waitForFunction(() => location.pathname === '/drafts' || Array.from(document.querySelectorAll('button')).some(b => !b.disabled && b.textContent.trim() === '保存草稿'))
              assert.notEqual(new URL(page.url()).pathname, '/drafts', 'the withdrawal must not navigate away from edits made during its write')
              await page.getByRole('button', {name: '保存草稿', exact: true}).waitFor()
              assert.match(await body.innerText(), /撤回回包前新增/)
              assert.equal(await page.evaluate(() => !dispatchEvent(new Event('beforeunload', {cancelable: true}))), true, 'the later edit must still be protected on unload')
            } else if (mode === 'withdraw-leave') {
              await page.getByRole('heading', {name: 'Left editor'}).waitFor()
            } else {
              await page.getByRole('heading', {name: 'Draft list'}).waitFor()
            }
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
      } finally { releaseWrite(); releaseDraft(); await page.close() }
    })
  }
}

for (const action of ['publish', 'draft']) {
  test(`topic ${action}: an aborted destination must not disable later edit protection`, { timeout: 20000 }, async () => {
    const page = await browser.newPage()
    const destination = action === 'publish' ? '/p/post/17' : '/drafts'
    try {
      await page.route('**/*', route => {
        const url = new URL(route.request().url())
        if (url.origin !== origin) return route.abort()
        if (url.pathname === '/api/forum/topics/write')
          return route.fulfill({ json: { code: 0, result: 17 } })
        // Chromium keeps the editor document if the destination has no content.
        if (url.pathname === destination) return route.fulfill({ status: 204 })
        if (url.pathname.startsWith('/api/')) return route.fulfill({ status: 503, json: {} })
        return route.continue()
      })
      await page.goto(`${origin}/assets/test/fixtures/browser/publish-inflight.html?lang=zh&editing=0`)
      const body = page.locator('.vditor-wysiwyg [contenteditable="true"]')
      const unloadIsProtected = () => page.evaluate(() => !dispatchEvent(new Event('beforeunload', { cancelable: true })))
      await body.fill('第一版正文')
      assert.equal(await unloadIsProtected(), true, 'ordinary edits are protected before saving')
      const response = page.waitForResponse(r => new URL(r.url()).pathname === destination && r.status() === 204)
      await page.getByRole('button', { name: action === 'publish' ? '发布内容' : '保存草稿', exact: true }).click()
      await response
      await page.getByRole('button', { name: /^(更新内容|发布内容)$/ }).waitFor()
      assert.match(page.url(), /publish-inflight\.html/)
      assert.equal(await unloadIsProtected(), false, 'saved contents do not need an unload warning')
      await body.focus()
      await page.keyboard.press('End')
      await page.keyboard.insertText('｜跳转取消后新增')
      assert.match(await body.innerText(), /跳转取消后新增/)
      assert.equal(await unloadIsProtected(), true, 'later edits must still protect reload and close')
    } finally { await page.close() }
  })
}

for (const status of [0, 1]) {
  test(`existing topic status ${status}: draft action discloses withdrawal only for a submitted topic`, { timeout: 20000 }, async () => {
    const page = await browser.newPage({ viewport: { width: 390, height: 844 } })
    const writes = []
    try {
      await page.route('**/*', route => {
        const url = new URL(route.request().url())
        if (url.origin !== origin) return route.abort()
        if (url.pathname === '/api/forum/topics/write' && route.request().method() === 'POST') {
          writes.push(route.request().postDataJSON())
          return route.fulfill({ json: { code: 0, result: 17 } })
        }
        if (url.pathname === '/drafts') return route.fulfill({ status: 204 })
        if (url.pathname.startsWith('/api/')) return route.fulfill({ status: 503, json: {} })
        return route.continue()
      })
      await page.goto(`${origin}/assets/test/fixtures/browser/publish-inflight.html?lang=zh&editing=1&status=${status}`)
      const draft = page.getByRole('button', { name: /^(保存草稿|撤回提交并保存为草稿)$/ })
      assert.equal((await draft.innerText()).trim(), status === 1 ? '撤回提交并保存为草稿' : '保存草稿')
      assert.equal(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth), true)
      if (process.env.YOURTJ_REVIEW_SCREENSHOTS) {
        await mkdir(process.env.YOURTJ_REVIEW_SCREENSHOTS, { recursive: true })
        await draft.scrollIntoViewIfNeeded()
        await page.screenshot({ path: `${process.env.YOURTJ_REVIEW_SCREENSHOTS}/existing-topic-${status}-390.png` })
      }
      const navigation = page.waitForResponse(response => new URL(response.url()).pathname === '/drafts')
      await draft.click()
      await navigation
      assert.equal(writes.length, 1)
      assert.equal(writes[0].topicId, 17)
      assert.equal(writes[0].topicStatus, 0)
      await page.getByRole('button', { name: '保存草稿', exact: true }).waitFor()
    } finally { await page.close() }
  })
}
