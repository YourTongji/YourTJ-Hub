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



for (const kind of ['response failure', 'analytics boundary', 'analytics boundary browser cancels', 'campus boundary', 'map boundary', 'response failure with newer input']) {
test(`approved document leave: ${kind}`, { timeout: 25000 }, async () => {
  const page = await browser.newPage({ viewport: {width:1280,height:900} })
  const dialogs = []
  let layout
  let targetDoc = 0, targetFetch = 0
  const cancels = kind.includes('cancels')
  const map = kind.startsWith('map')
  const camp = kind.startsWith('campus')
  const newer = kind.endsWith('newer input')
  const target = map ? '/map' : camp ? '/campus' : '/drafts?test=held'
  let releaseFetch
  const held = new Promise(resolve => { releaseFetch = resolve })
  let fetched
  const started = new Promise(resolve => { fetched = resolve })
  page.on('dialog', async d => { dialogs.push(d.type()); await d.dismiss() })
  try {
    await page.route('**/*', async r => {
      const url = new URL(r.request().url())
      if (url.origin !== origin) return r.abort()
      if (url.pathname === target.split('?')[0]) {
        if (r.request().isNavigationRequest()) {
          targetDoc++
          return r.fulfill({contentType:'text/html',body:'<!doctype html><title>destination</title>ready'})
        }
        targetFetch++
        fetched()
        if (newer) await held
        if (kind.startsWith('response failure')) return r.fulfill({status:503, json:{}})
        return r.fulfill({json:{component:camp ? 'campus.home' : 'drafts.index',version:'1.0',url:target,layout:{...layout,umamiEnabled:!camp},props:{drafts:[],total:0,pagination:{page:1,hasNext:false}}}})
      }
      if (url.pathname.startsWith('/api/')) return r.fulfill({status:503,json:{}})
      return r.continue()
    })
    const init = `${origin}/assets/test/fixtures/browser/publish-delayed.html?lang=zh`
    await page.goto(init)
    layout = await page.evaluate(() => window.fixtureLayout)
    const body = page.locator('.vditor-wysiwyg [contenteditable="true"]')
    await body.click()
    await body.fill('编辑后选择放弃')
    if (cancels) await page.evaluate(() => {
      // Independent listeners can still prompt. Our allowance must not leak to
      // the next attempt after the browser cancels.
      window.addEventListener('beforeunload', event => event.preventDefault(), { once:true })
    })
    await page.evaluate(path => { window.leaveOutcome = window.testLeavePublish(path) }, target)
    await page.getByRole('dialog').getByRole('button', { name:'不保存离开', exact:true }).click({timeout:6000})
    if (newer) {
      await started
      await body.focus()
      await page.keyboard.press('End')
      await page.keyboard.insertText('后来补写')
      releaseFetch()
      assert.ok((await page.evaluate(() => window.leaveOutcome)).includes('publish-delayed'))
      assert.equal(targetDoc,0)
      assert.equal(targetFetch,1)
      assert.deepEqual(dialogs,[])
      assert.match(await body.innerText(),/后来补写/)
      return
    }
    const deadline = Date.now() + 4000
    while (!dialogs.length && !targetDoc && Date.now() < deadline) await new Promise(r=>setTimeout(r,25))
    assert.equal(targetFetch,map ? 0 : 1)
    if (cancels) {
      assert.deepEqual(dialogs,['beforeunload'])
      assert.equal(targetDoc,0)
      await page.waitForURL(init)
      assert.match(await body.innerText(),/编辑后选择放弃/)
      assert.equal(await page.evaluate(() => !window.dispatchEvent(new Event('beforeunload',{cancelable:true}))),true)
    } else {
      assert.deepEqual(dialogs,[])
      assert.equal(targetDoc,1)
      await page.waitForURL(origin+target)
      await page.waitForFunction(() => document.title === 'destination')
    }
  } finally { releaseFetch(); await page.close() }
})
}
