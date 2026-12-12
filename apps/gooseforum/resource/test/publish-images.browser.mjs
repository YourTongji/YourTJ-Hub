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
    await body.press('Shift+Enter')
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

for (const selectedWord of [true, false]) {
  test(`returning from article preview restores the ${selectedWord ? 'backward selection' : 'caret'}`, async () => {
    const page = await browser.newPage({ viewport: { width: 1280, height: 900 } })
    try {
      await page.route('**/*', route => {
        const url = new URL(route.request().url())
        if (url.origin !== origin) return route.abort()
        if (url.pathname.startsWith('/api/')) {
          return route.fulfill({ status: 503, json: {} })
        }
        return route.continue()
      })
      await page.goto(`${origin}/assets/test/fixtures/browser/publish-images.html?type=3&lang=en`)
      const body = page.locator('.vditor-wysiwyg [contenteditable="true"]')
      await body.fill('before TARGET after')
      await body.press('Home')
      const offset = selectedWord ? 13 : 7
      for (let n = 0; n < offset; n++) await body.press('ArrowRight')
      if (selectedWord) {
        for (let n = 0; n < 6; n++) await body.press('Shift+ArrowLeft')
      }
      const editingSelection = () => body.evaluate(el => {
        const { anchorNode, anchorOffset, focusNode, focusOffset } = window.getSelection()
        const offsetInBody = (node, offset) => {
          if (!el.contains(node)) return null
          const prefix = document.createRange()
          prefix.selectNodeContents(el)
          prefix.setEnd(node, offset)
          return prefix.toString().length
        }
        return [offsetInBody(anchorNode, anchorOffset), offsetInBody(focusNode, focusOffset)]
      })
      assert.deepEqual(await editingSelection(), [offset, 7])

      const preview = page.locator('.vditor-toolbar [data-type="preview"]')
      async function togglePreview() {
        if (!(await preview.isVisible())) await page.locator('.vditor-toolbar [data-type="more"]').click()
        await preview.click()
      }
      await togglePreview()
      const paragraph = page.locator('.vditor-preview:visible').getByText('before TARGET after', { exact: true })
      await paragraph.dblclick({ position: { x: 8, y: 8 } })
      assert.equal(await page.evaluate(() => window.getSelection().toString().trim()), 'before')
      await togglePreview()
      await body.waitFor({ state: 'visible' })
      assert.deepEqual(await editingSelection(), [offset, 7])
      await page.keyboard.insertText('REPLACED')
      assert.equal((await body.innerText()).trim(), selectedWord ? 'before REPLACED after' : 'before REPLACEDTARGET after')
    } finally { await page.close() }
  })
}

for (const theme of ['gf-light', 'gf-dark']) {
  test(`managed moment opens and submits as a moment (${theme})`, async () => {
    const page = await browser.newPage({ viewport: { width: 390, height: 844 } })
    try {
      let submitted
      await page.route('**/api/forum/topics/write', async route => {
        submitted = route.request().postDataJSON()
        await route.fulfill({ json: { code: 1, messageCode: 'common.operation.failed' } })
      })
      await page.goto(`${origin}/assets/test/fixtures/browser/publish-images.html?type=2&theme=${theme}`)
      await page.getByText('编辑瞬间', { exact: true }).waitFor()
      await page.locator('.vditor [contenteditable="true"]:visible').first().waitFor()
      await page.getByRole('button', { name: '更新内容', exact: true }).click()
      await page.getByText('操作失败', { exact: true }).waitFor()
      assert.equal(submitted.topicId, 17)
      assert.equal(submitted.contentType, 2)
      assert.equal(submitted.topicStatus, 1)
    } finally { await page.close() }
  })
  test(`rejected topic gallery can be removed before saving a draft (${theme})`, async () => {
    const page = await browser.newPage({ viewport: { width: 390, height: 844 } })
    try {
      let submitted
      await page.route('**/api/forum/topics/write', async route => {
        submitted = route.request().postDataJSON()
        await route.fulfill({ json: { code: 1, messageCode: 'common.operation.failed' } })
      })
      await page.goto(`${origin}/assets/test/fixtures/browser/publish-images.html?theme=${theme}`)
      const gallery = page.locator('[data-test="editable-gallery"]')
      await gallery.waitFor()
      await gallery.scrollIntoViewIfNeeded()
      await page.locator('.vditor [contenteditable="true"]:visible').first().waitFor()
      assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth))
      if (process.env.YOURTJ_REVIEW_SCREENSHOTS) {
        await mkdir(process.env.YOURTJ_REVIEW_SCREENSHOTS, { recursive: true })
        await page.screenshot({ path: `${process.env.YOURTJ_REVIEW_SCREENSHOTS}/publish-images-${theme}.png` })
      }
      await page.getByRole('button', { name: '删除图片', exact: true }).click()
      await gallery.waitFor({ state: 'detached' })
      await page.getByRole('button', { name: '保存草稿', exact: true }).click()
      await page.getByText('操作失败', { exact: true }).waitFor()
      assert.equal(submitted.topicStatus, 0)
      assert.deepEqual(submitted.images, [])
      assert.match(submitted.content, /重新提交审核/)
    } finally { await page.close() }
  })
}

for (const lang of ['zh', 'en', 'ja', 'de']) for (const theme of ['gf-light', 'gf-dark']) {
  test(`article toolbar and counter remain reachable at 320px (${lang}/${theme})`, async () => {
    const page = await browser.newPage({ viewport: { width: 320, height: 900 } })
    try {
      await page.goto(`${origin}/assets/test/fixtures/browser/publish-images.html?type=3&lang=${lang}&theme=${theme}`)
      const body = page.locator('.vditor [contenteditable="true"]:visible').first()
      await body.waitFor()
      const more = page.locator('.vditor-toolbar > .vditor-toolbar__item > [data-type="more"]')
      await more.waitFor()
      const within = async () => {
        await page.waitForTimeout(250)
        const bounds = await page.evaluate(() => {
          const root = document.querySelector('.vditor-toolbar').getBoundingClientRect()
          const items = [...document.querySelectorAll('.vditor-toolbar > .vditor-toolbar__item, .vditor-toolbar > .vditor-counter')]
          return { width: innerWidth, scroll: document.documentElement.scrollWidth,
            clipped: items.filter(e => e.getBoundingClientRect().right > root.right + 1).length }
        })
        assert.ok(bounds.scroll <= bounds.width, `document must fit: ${JSON.stringify(bounds)}`)
        assert.equal(bounds.clipped, 0, 'every main-row action and counter fits the toolbar')
      }
      await within()
      await body.click()
      await page.keyboard.press('ControlOrMeta+A')
      await page.keyboard.insertText('A'.repeat(1000))
      await page.keyboard.press('Space')
      await page.locator('.vditor-counter').filter({ hasText: '1001' }).waitFor()
      await within()
      await more.click()
      const foldedLink = page.locator('.hub-fold-region [data-type="link"]')
      await foldedLink.waitFor({ state: 'visible' })
      assert.equal(await foldedLink.locator('.vditor-toolbar-label').count(), 1,
        'folded icons gain visible translated menu labels')
      if (process.env.YOURTJ_REVIEW_SCREENSHOTS) {
        await mkdir(process.env.YOURTJ_REVIEW_SCREENSHOTS, { recursive: true })
        await page.screenshot({ path: `${process.env.YOURTJ_REVIEW_SCREENSHOTS}/article-more-${lang}-${theme}.png` })
      }
      await foldedLink.click()
      await page.locator('.vditor .vditor-input:visible').first().waitFor()
      await page.waitForTimeout(300) // Capture the finished popover fade, not its first frame.
      assert.equal(await page.locator('.vditor .vditor-input:visible').first().evaluate(input =>
        getComputedStyle(input.closest('.vditor-panel')).opacity), '1', 'inline forms must not show body text through their fields')
      const fields = await page.locator('.vditor .vditor-input:visible').evaluateAll(inputs => inputs.map(input => {
        const box = input.getBoundingClientRect()
        return { left: box.left, right: box.right, width: innerWidth }
      }))
      assert.ok(fields.every(box => box.left >= 0 && box.right <= box.width),
        `link fields remain fully visible: ${JSON.stringify(fields)}`)
      if (process.env.YOURTJ_REVIEW_SCREENSHOTS) {
        await mkdir(process.env.YOURTJ_REVIEW_SCREENSHOTS, { recursive: true })
        await page.screenshot({ path: `${process.env.YOURTJ_REVIEW_SCREENSHOTS}/article-toolbar-${lang}-${theme}.png` })
      }
    } finally { await page.close() }
  })
}

for (const theme of ['gf-light', 'gf-dark']) {
  test(`all folded mobile labels refresh after switching language (${theme})`, async () => {
    const page = await browser.newPage({viewport:{width:320,height:900}})
    try {
      await page.goto(`${origin}/assets/test/fixtures/browser/publish-images.html?type=3&lang=zh&theme=${theme}`)
      const body=page.locator('.vditor [contenteditable="true"]:visible').first();await body.waitFor()
      await page.locator('.vditor-official').evaluate(e=>{e.style.width='220px'})
      await page.waitForFunction(()=>document.querySelectorAll('.hub-fold-region [data-type]').length>=2)
      const more=page.locator('.vditor-toolbar > .vditor-toolbar__item > [data-type="more"]');await more.click()
      const oldLabels=await page.locator('.hub-fold-region [data-type]').evaluateAll(nodes=>nodes.map(n=>({type:n.dataset.type,label:n.querySelector('.vditor-toolbar-label')?.textContent})))
      assert.ok(oldLabels.length>=2)
      for(const language of ['en','de','ja','zh']) {
        await page.evaluate(language=>window.testSetLocale(language),language)
        await page.waitForFunction(()=>document.querySelector('.vditor [data-type="bold"]').getAttribute('aria-label').includes(window.VditorI18n.bold))
        await page.waitForTimeout(200)
        const labels=await page.locator('.hub-fold-region [data-type]').evaluateAll(nodes=>nodes.map(n=>({type:n.dataset.type,label:n.querySelector('.vditor-toolbar-label')?.textContent,expected:window.testToolbarLabels()[n.dataset.type]})))
        assert.ok(labels.length>=2)
        for(const item of labels) if(item.expected)assert.equal(item.label,item.expected,`${language}: ${item.type}`)
      }
      if(process.env.YOURTJ_REVIEW_SCREENSHOTS){await mkdir(process.env.YOURTJ_REVIEW_SCREENSHOTS,{recursive:true});await page.screenshot({path:`${process.env.YOURTJ_REVIEW_SCREENSHOTS}/locale-folded-${theme}.png`})}
      const link=page.locator('.hub-fold-region [data-type="link"]');await link.click();await page.locator('.vditor .vditor-input:visible').first().waitFor()
    }finally{await page.close()}
  })
}

test('full-page editor protects a final keystroke before the deferred input callback', async () => {
  const page = await browser.newPage({ viewport: { width: 1280, height: 900 } })
  try {
    await page.route('**/*', route => {
      const url = new URL(route.request().url())
      if (url.origin !== origin) return route.abort()
      if (url.pathname.startsWith('/api/')) return route.fulfill({ status: 503, json: {} })
      return route.continue()
    })
    await page.goto(`${origin}/assets/test/fixtures/browser/publish-images.html?lang=zh`)
    const body = page.locator('.vditor-wysiwyg [contenteditable="true"]')
    await body.getByText('修改正文和图片后，可以重新提交审核。', { exact: true }).waitFor()
    const result = await body.evaluate(element => {
      function isUnloadProtected() {
        const event = new Event('beforeunload', { cancelable: true })
        window.dispatchEvent(event)
        return event.defaultPrevented
      }
      const pristine = isUnloadProtected()
      element.focus()
      const selection = window.getSelection()
      const range = document.createRange()
      range.selectNodeContents(element)
      range.collapse(false)
      selection.removeAllRanges()
      selection.addRange(range)
      document.execCommand('insertText', false, '保留这几个字')
      // In the same browser task, Vditor has edited the DOM but its deferred callback has not run.
      return { pristine, inserted: element.textContent.includes('保留这几个字'), protected: isUnloadProtected() }
    })
    assert.deepEqual(result, { pristine: false, inserted: true, protected: true })
  } finally {
    await page.close()
  }
})

test('full-page editor can cancel navigation immediately after editing', async () => {
  const page = await browser.newPage({ viewport: { width: 390, height: 844 } })
  try {
    let destinationRequests = 0
    await page.route('**/*', route => {
      const url = new URL(route.request().url())
      if (url.origin !== origin) return route.abort()
      if (url.pathname.startsWith('/api/')) return route.fulfill({ status: 503, json: {} })
      if (url.pathname === '/leave') destinationRequests++
      return route.continue()
    })
    await page.goto(`${origin}/assets/test/fixtures/browser/publish-images.html?lang=zh`)
    const body = page.locator('.vditor-wysiwyg [contenteditable="true"]')
    await body.getByText('修改正文和图片后，可以重新提交审核。', { exact: true }).waitFor()
    const outcome = await body.evaluate(element => {
      element.focus()
      const selection = window.getSelection()
      const range = document.createRange()
      range.selectNodeContents(element)
      range.collapse(false)
      selection.removeAllRanges()
      selection.addRange(range)
      document.execCommand('insertText', false, '保留这几个字')
      // A router guard runs in microtasks, before the editor's next timer.
      window.testPublishDestination = window.testLeavePublish()
      return element.textContent.includes('保留这几个字')
    })
    assert.equal(outcome, true)
    const dialog = page.getByRole('dialog')
    const continueEditing = dialog.getByRole('button', { name: '继续编辑', exact: true })
    await continueEditing.waitFor({ timeout: 4000 })
    if (process.env.YOURTJ_REVIEW_SCREENSHOTS) {
      await mkdir(process.env.YOURTJ_REVIEW_SCREENSHOTS, { recursive: true })
      await page.screenshot({ path: `${process.env.YOURTJ_REVIEW_SCREENSHOTS}/publish-immediate-leave-390.png` })
    }
    await continueEditing.click()
    assert.equal(await page.evaluate(() => window.testPublishDestination), '/assets/test/fixtures/browser/publish-images.html')
    assert.equal(destinationRequests, 0)
    assert.ok((await body.innerText()).includes('保留这几个字'))
  } finally {
    await page.close()
  }
})

test('discard approval does not disable draft protection after an aborted navigation', { timeout: 15000 }, async () => {
  const page = await browser.newPage({ viewport: { width: 390, height: 844 } })
  try {
    let destinationRequests = 0
    await page.route('**/*', async route => {
      const url = new URL(route.request().url())
      if (url.origin !== origin) return route.abort()
      if (url.pathname === '/leave') {
        destinationRequests++
        // Invalidate the pending page response without touching auth or writing a draft.
        await page.evaluate(() => window.testStalePublishDestination())
        return route.fulfill({ json: { component: 'drafts.index', version: '1.0', url: '/leave' } })
      }
      if (url.pathname.startsWith('/api/')) return route.fulfill({ status: 503, json: {} })
      return route.continue()
    })
    await page.goto(`${origin}/assets/test/fixtures/browser/publish-images.html?lang=zh`)
    const body = page.locator('.vditor-wysiwyg [contenteditable="true"]')
    await body.getByText('修改正文和图片后，可以重新提交审核。', { exact: true }).waitFor()
    const edited = await body.evaluate(element => {
      element.focus()
      const selection = window.getSelection()
      const range = document.createRange()
      range.selectNodeContents(element)
      range.collapse(false)
      selection.removeAllRanges()
      selection.addRange(range)
      document.execCommand('insertText', false, '保留未保存的文字')
      window.testPublishDestination = window.testLeavePublish()
      return element.textContent.includes('保留未保存的文字')
    })
    assert.equal(edited, true)
    const dialog = page.getByRole('dialog')
    await dialog.getByRole('button', { name: '不保存离开', exact: true }).click()
    assert.equal(await page.evaluate(() => window.testPublishDestination), '/assets/test/fixtures/browser/publish-images.html')
    assert.ok((await body.innerText()).includes('保留未保存的文字'))

    assert.equal(await page.evaluate(() => {
      const event = new Event('beforeunload', { cancelable: true })
      window.dispatchEvent(event)
      return event.defaultPrevented
    }), true)
    await page.evaluate(() => { window.testPublishDestination = window.testLeavePublish() })
    await dialog.getByRole('button', { name: '继续编辑', exact: true }).click()
    assert.equal(await page.evaluate(() => window.testPublishDestination), '/assets/test/fixtures/browser/publish-images.html')
    assert.equal(destinationRequests, 1)
  } finally {
    await page.close()
  }
})
