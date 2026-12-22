import assert from 'node:assert/strict'
import { after, before, test } from 'node:test'
import { fileURLToPath } from 'node:url'
import { mkdir } from 'node:fs/promises'
import { resolve } from 'node:path'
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
for (const theme of ['gf-light', 'gf-dark']) for (const width of [320, 1280]) {
  test(`notification preview keeps its server ellipsis and row layout ${theme} ${width}`, async () => {
    const page = await browser.newPage({ viewport: { width, height: 844 } })
    const evidence = process.env.YOURTJ_BOOKMARK_EXCERPT_EVIDENCE_DIR
    try {
      await page.goto(`${origin}/assets/test/fixtures/browser/review-notifications.html?preview=1&theme=${theme}`)
      const preview = page.locator('p.line-clamp-1').first()
      await preview.waitFor()
      const text = await preview.textContent()
      const details = await preview.evaluate(element => {
        const style = getComputedStyle(element)
        const bounds = element.closest('article').getBoundingClientRect()
        const canvas = document.createElement('canvas')
        const context = canvas.getContext('2d')
        context.font = style.font
        return { lineHeight: Number.parseFloat(style.lineHeight), height: element.getBoundingClientRect().height,
          clientWidth: element.clientWidth, naturalTextWidth: context.measureText(element.textContent).width,
          clamp: style.webkitLineClamp, rowLeft: bounds.left, rowRight: bounds.right }
      })
      assert.equal(Array.from(text).length, 64, 'notification preview matches the server max-64 result')
      assert.match(text, /[^…]…$/, 'notification preview ends with one ellipsis')
      assert.equal(details.clamp, '1')
      assert.ok(details.height <= details.lineHeight + 1, 'notification content stays on one clamped line')
      if (width === 1280) assert.ok(details.naturalTextWidth <= details.clientWidth, `wide notification preview displays the complete server ellipsis: ${JSON.stringify(details)}`)
      else assert.ok(details.naturalTextWidth > details.clientWidth, `narrow notification preview continues to use CSS line clamping: ${JSON.stringify(details)}`)
      assert.ok(details.rowLeft >= 0 && details.rowRight <= width + 1, 'notification row stays inside the viewport')
      assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth), 'notification list must not overflow horizontally')
      if (evidence) {
        await mkdir(evidence, { recursive: true })
        await page.screenshot({ path: resolve(evidence, `notification-${theme}-${width}.png`), fullPage: true })
      }
    } finally { await page.close() }
  })
}
for (const theme of ['gf-light', 'gf-dark']) for (const width of [390, 1280]) {
  test(`review notifications remain readable and link to recovery ${theme} ${width}`, async () => {
    const page = await browser.newPage({ viewport: { width, height: 844 } })
    try {
      await page.goto(`${origin}/assets/test/fixtures/browser/review-notifications.html?theme=${theme}`)
      await page.getByText('你的内容正在等待人工审核', { exact: true }).waitFor()
      await page.getByText('你的内容已通过审核', { exact: true }).waitFor()
      await page.getByText('你的内容未通过审核', { exact: true }).waitFor()
      const rejected = page.getByRole('link', { name: '校******论', exact: true })
      assert.equal(await rejected.getAttribute('href'), '/settings?tab=content')
      assert.equal(await page.getByRole('link', { name: '校园生活中的一次讨论', exact: true }).first().getAttribute('href'), '/p/post/42/1')
      const detail = page.getByText('它不会公开显示。你可以在内容管理修改后重新提交。如果认为判断有误，可申诉的条目会显示「申诉」按钮；Wiki 首楼和冻结账号不支持申诉。', { exact: true })
      assert.ok(await detail.evaluate(el => el.scrollHeight <= el.clientHeight))
      assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth))
      if (process.env.YOURTJ_REVIEW_SCREENSHOTS) {
        await mkdir(process.env.YOURTJ_REVIEW_SCREENSHOTS, { recursive: true })
        await page.screenshot({ path: `${process.env.YOURTJ_REVIEW_SCREENSHOTS}/review-notifications-${theme}-${width}.png`, fullPage: true })
      }
    } finally { await page.close() }
  })
}

for (const locale of ['zh', 'de']) for (const width of [375, 1280]) {
  test(`category and unread controls combine without overflow ${locale} ${width}`, async () => {
    const page = await browser.newPage({ viewport: { width, height: 844 } })
    const requests = []
    try {
      await page.route('**/api/forum/notifications?**', route => {
        requests.push(new URL(route.request().url()).searchParams)
        return route.fulfill({status:200,contentType:'application/json',body:JSON.stringify({code:0,result:{items:[],nextCursor:0,hasNext:false,unreadCount:4}})})
      })
      await page.route('**/api/forum/unread-status', route => route.fulfill({status:200,contentType:'application/json',body:JSON.stringify({code:0,result:{notifications:true,messages:false}})}))
      await page.goto(`${origin}/assets/test/fixtures/browser/review-notifications.html?taxonomy=1&locale=${locale}&theme=${width===375?'gf-dark':'gf-light'}`)
      const mention = page.getByRole('button', {name:locale==='zh'?'@我':'Erwähnungen', exact:true})
      await mention.waitFor()
      // 通知行由 #1157 的 actor 装饰昵称与内容链接分列渲染（不再是单个整句链接），
      // 断言含 Alice 与 Campus 的通知行整体可见。
      const mentionRow = page.locator('article').filter({ hasText: 'Alice' }).filter({ hasText: 'Campus' }).first()
      assert.ok(await mentionRow.isVisible())
      assert.equal(await page.getByRole('button', {pressed:true}).count(), 1)
      if (process.env.YOURTJ_REVIEW_SCREENSHOTS) {
        await mkdir(process.env.YOURTJ_REVIEW_SCREENSHOTS, {recursive:true})
        await page.screenshot({path:`${process.env.YOURTJ_REVIEW_SCREENSHOTS}/taxonomy-${locale}-${width}.png`,fullPage:true})
      }
      await mention.click()
      await page.waitForFunction(() => !document.querySelector('article'))
      assert.equal(requests.at(-1).get('category'), 'mentions')
      assert.equal(requests.at(-1).get('filter'), 'all')
      await Promise.all([page.waitForResponse(response => response.url().includes('filter=unread')), page.getByRole('checkbox').check()])
      assert.equal(requests.at(-1).get('category'), 'mentions')
      assert.equal(requests.at(-1).get('filter'), 'unread')
      assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth))
    } finally { await page.close() }
  })
}

for (const width of [320, 375, 1280]) {
  test('notification targets stay clickable next to mark-read at ' + width, async () => {
    const page = await browser.newPage({ viewport: { width, height: 850 } })
    try {
      await page.goto(origin + '/assets/test/fixtures/browser/review-notifications.html?narrow=1')
      const rows = page.locator('article').filter({ hasText: '楼层正文' })
      await rows.first().waitFor()
      assert.equal(await rows.count(), 3)
      for (const row of await rows.all()) {
        const link = row.locator('a[href="/p/post/42/2"]')
        const target = await link.boundingBox()
        const button = await row.getByRole('button', { name: '标为已读' }).boundingBox()
        assert.ok(target.width >= 40, 'long nickname and verb must leave a readable link')
        assert.ok(target.x + target.width <= button.x, 'mark-read must not cover the link')
        await link.click({ trial: true, position: { x: target.width - 5, y: target.height / 2 } })
      }
    } finally { await page.close() }
  })
}

for (const cursor of [0, 42]) test('failed mentions page waits for manual retry at cursor ' + cursor, async () => {
  const page = await browser.newPage({ locale: 'zh-CN' })
  const requests = []
  const secondRequest = Promise.withResolvers()
  const allowSecondResponse = Promise.withResolvers()
  try {
    await page.route('**/*', route => {
      const url = new URL(route.request().url())
      if (url.origin === origin && url.pathname.startsWith('/assets/')) return route.continue()
      return route.abort()
    })
    await page.route('**/api/forum/notifications?**', async route => {
      const params = new URL(route.request().url()).searchParams
      requests.push([params.get('category'), params.get('filter'), params.get('cursor')])
      if (requests.length === 1) return route.abort('internetdisconnected')
      if (requests.length === 2) {
        secondRequest.resolve()
        await allowSecondResponse.promise
      }
      const items = params.get('filter') === 'unread' ? [] : [{
        id: 21, eventType: 'post_reply', isRead: true, createdAt: '2026-11-01T09:00:00Z',
        actor: { id: 2, username: 'Alice' }, topic: { id: 42, title: 'Recovered mention', url: '/p/post/42/2' },
        payload: { hasDirectMention: true }, content: '', title: '',
      }]
      return route.fulfill({ json: { code: 0, result: { items, nextCursor: 0, hasNext: false, unreadCount: 0 } } })
    })
    await page.route('**/api/forum/unread-status', route => route.fulfill({
      json: { code: 0, result: { notifications: false, messages: false } },
    }))
    const payload = {
      component: 'notifications.index', url: '/notifications', version: '1', meta: { title: '通知' },
      layout: {
        site: { name: 'yourtj', brandType: 'text' },
        viewer: { id: 7, username: 'fixture', isAuthenticated: true, adminPermissions: [] },
        sidebar: { main: [], resources: [], groups: [], categories: [] }, footer: { links: [], primary: [] },
        unread: { notifications: false, messages: false }, posting: {}, theme: { current: 'gf-light' },
      },
      props: { notifications: [], total: 0, unreadCount: 0, pagination: { page: 1, hasNext: false } },
    }
    if (cursor) {
      payload.props = {
        category: 'mentions', total: 1, unreadCount: 0,
        notifications: [{
          id: cursor, eventType: 'mention', isRead: true, createdAt: '2026-11-01T09:00:00Z',
          actor: { id: 2, username: 'Alice' }, topic: { id: 42, title: 'First page', url: '/p/post/42/1' },
          payload: { actorId: 2, templateKey: 'notifications.templates.mention' }, content: '', title: '',
        }],
        pagination: { page: 1, hasNext: true, nextUrl: '/api/forum/notifications?cursor=' + cursor },
      }
    }
    await page.route(origin + '/notifications', route => route.fulfill({
      contentType: 'text/html; charset=utf-8',
      body: `<!doctype html><html lang="zh"><body>
        <script id="goose-payload" type="application/json">${JSON.stringify(payload)}</script>
        <div id="goose-app"></div><script type="module" src="/assets/src/site/main.ts"></script></body></html>`,
    }))
    await page.goto(origin + '/notifications')
    if (!cursor) {
      await page.getByRole('heading', { name: '暂无通知' }).waitFor()
      await page.getByRole('button', { name: '@我', exact: true }).click()
    }

    const retry = page.getByRole('button', { name: '重试', exact: true })
    assert.equal(await Promise.race([
      retry.waitFor().then(() => 'manual'),
      secondRequest.promise.then(() => 'automatic'),
    ]), 'manual', 'an exposed footer must not replay a failed first page')
    await page.getByRole('heading', { name: '通知加载失败', exact: true }).waitFor()
    assert.equal(await page.getByText('暂无通知', { exact: true }).count(), 0)
    await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))))
    assert.deepEqual(requests, [['mentions', 'all', String(cursor)]])
    if (cursor) assert.ok(await page.getByRole('link', { name: 'First page' }).isVisible())

    await retry.click()
    await secondRequest.promise
    allowSecondResponse.resolve()
    await page.getByRole('link', { name: 'Recovered mention' }).waitFor()
    assert.equal(await page.locator('article').count(), cursor ? 2 : 1)
    assert.deepEqual(requests, [['mentions', 'all', String(cursor)], ['mentions', 'all', String(cursor)]])
    await page.getByRole('checkbox').check()
    await page.getByRole('heading', { name: '暂无未读通知' }).waitFor()
    assert.equal(await retry.count(), 0)
  } finally {
    allowSecondResponse.resolve()
    await page.close()
  }
})
