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

test('搜索后的方向键只遍历可见选项，隐藏选中项仍随 GET 表单提交', async () => {
  const page = await browser.newPage({ viewport: { width: 375, height: 700 } })
  try {
    await page.goto(`${origin}/assets/test/fixtures/browser/course-catalog-multi-select.html?side=down`)
    await page.getByRole('button', { name: '全部院系' }).click()
    await page.getByLabel('计算机科学与技术', { exact: true }).check()
    const search = page.getByRole('textbox', { name: '搜索选项' })
    await search.fill('数学')
    await search.press('ArrowDown')
    assert.equal(await page.getByLabel('数学科学学院', { exact: true }).evaluate((el) => el === document.activeElement), true)
    await page.getByLabel('数学科学学院', { exact: true }).press('ArrowUp')
    assert.equal(await page.getByLabel('数学科学学院', { exact: true }).evaluate((el) => el === document.activeElement), true)
    assert.deepEqual(await page.locator('#course-more-filters').evaluate((form) => [...new FormData(form).getAll('department')]), ['CS'])
    await page.getByLabel('数学科学学院', { exact: true }).press('Escape')
    assert.equal(await page.getByRole('group').isVisible(), false)
    assert.equal(await page.getByRole('button', { name: '全部院系' }).evaluate((el) => el === document.activeElement), true)
  } finally { await page.close() }
})

test('触发按钮滚出视口时收起外置面板，保留已经选择的筛选值', async () => {
  const page = await browser.newPage({ viewport: { width: 375, height: 700 } })
  try {
    await page.goto(`${origin}/assets/test/fixtures/browser/course-catalog-multi-select.html?side=down`)
    await page.getByRole('button', { name: '全部院系' }).click()
    await page.getByLabel('计算机科学与技术', { exact: true }).check()
    await page.evaluate(() => window.scrollTo(0, 600))
    await page.waitForFunction(() => document.querySelector('button').getBoundingClientRect().bottom < 0)
    await page.getByRole('group').waitFor({ state: 'hidden', timeout: 1000 })
    assert.deepEqual(await page.locator('#course-more-filters').evaluate((form) => [...new FormData(form).getAll('department')]), ['CS'])
  } finally { await page.close() }
})

for (const viewport of [{ width: 1280, height: 800 }, { width: 375, height: 700 }, { width: 320, height: 700 }]) for (const side of ['up', 'down']) {
  test(`课程更多筛选下拉越过卡片边缘仍完整可见且可选 (${viewport.width}px, ${side})`, async () => {
    const page = await browser.newPage({ viewport })
    try {
      await page.goto(`${origin}/assets/test/fixtures/browser/course-catalog-multi-select.html?side=${side}`)
      await page.waitForFunction(() => document.documentElement.dataset.ready === 'true')
      const card = page.locator('.gf-card')
      const radius = await card.evaluate((el) => getComputedStyle(el).borderRadius)
      assert.notEqual(radius, '0px', '卡片继续保留圆角')
      assert.equal(await card.evaluate((el) => getComputedStyle(el).overflow), 'hidden')

      const trigger = page.getByRole('button', { name: '全部院系' })
      await trigger.click()
      const panel = page.getByRole('group')
      await panel.waitFor({ state: 'visible' })
      const geometry = await page.evaluate(() => {
        const card = document.querySelector('.gf-card').getBoundingClientRect()
        const panel = document.querySelector('[role="group"]').getBoundingClientRect()
        const trigger = document.querySelector('button').getBoundingClientRect()
        const hit = document.elementFromPoint(panel.left + 24, panel.bottom - 16)
        return {
          cardTop: card.top,
          cardBottom: card.bottom,
          panel: panel.toJSON(),
          trigger: trigger.toJSON(),
          portaled: document.querySelector('[role="group"]').parentElement === document.body,
          hitOption: Boolean(hit?.closest('label')),
          viewportWidth: innerWidth,
          viewportHeight: innerHeight,
        }
      })
      assert.ok(side === 'up' ? geometry.panel.top < geometry.cardTop : geometry.panel.bottom > geometry.cardBottom, '下拉应跨出卡片边缘以验证裁切场景')
      assert.ok(geometry.portaled, '下拉脱离裁切卡片')
      assert.ok(geometry.panel.left >= 0 && geometry.panel.right <= geometry.viewportWidth, '下拉完整位于视口宽度内')
      assert.ok(geometry.panel.top >= 0 && geometry.panel.bottom <= geometry.viewportHeight, '下拉完整位于视口高度内')
      assert.ok(geometry.hitOption, '卡片边缘之外的选项仍可命中')

      const option = page.getByLabel('计算机科学与技术')
      await option.click()
      assert.equal(await option.isChecked(), true)
      assert.deepEqual(await page.locator('#course-more-filters').evaluate((form) => [...new FormData(form).getAll('department')]), ['CS'])

      const beforeScroll = await page.evaluate(() => ({ panel: document.querySelector('[role="group"]').getBoundingClientRect().top, trigger: document.querySelector('button').getBoundingClientRect().top }))
      await page.evaluate(() => window.scrollBy(0, 24))
      await page.waitForFunction((before) => {
        const panel = document.querySelector('[role="group"]').getBoundingClientRect().top
        const trigger = document.querySelector('button').getBoundingClientRect().top
        return Math.abs((panel - trigger) - (before.panel - before.trigger)) < 1
      }, beforeScroll)
      assert.ok(await panel.evaluate((el) => {
        const rect = el.getBoundingClientRect()
        return rect.top >= 0 && rect.bottom <= innerHeight
      }), '页面滚动后下拉仍完整位于视口内')
    } finally {
      await page.close()
    }
  })
}

test('课程目录翻页断网后提示重试，并以同一筛选继续第二页', async () => {
  const page = await browser.newPage({ locale: 'zh-CN', viewport: { width: 390, height: 844 } })
  try {
    const course = id => ({ id, primaryCode: 'TEST-' + id, name: '合成课程 ' + id, creditX10: 20, department: '甲院', ratingAvg: 4, reviewCount: 1, recentTerms: [] })
    const payload = {
      component: 'course.index', version: '1', url: '/courses?keyword=合成&lang=zh', meta: { locale: 'zh' },
      layout: {
        site: { name: '测试', brandType: 'text', brandText: '测试' }, viewer: { id: 0, isAuthenticated: false, adminPermissions: [] },
        sidebar: { main: [], resources: [], groups: [], categories: [] }, footer: { links: [], primary: [] },
        unread: {}, posting: {}, theme: { current: 'gf-light' },
      },
      props: { query: { keyword: '合成', page: 1, size: 1 }, courses: [course(1)],
        pagination: { page: 1, hasNext: true }, departments: [], terms: [], campuses: [], bookmarkedCourseIDs: [] },
    }
    await page.addInitScript(() => { delete window.IntersectionObserver })
    const requests = []
    await page.route('**/*', route => {
      const url = new URL(route.request().url())
      if (url.origin !== origin) return route.abort()
      if (url.pathname === '/courses') return route.fulfill({ contentType: 'text/html', body:
        `<!doctype html><html lang="zh"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><body><script type="application/json" id="goose-payload">${JSON.stringify(payload)}</script><div id="goose-app"></div><script type="module" src="/assets/src/site/main.ts"></script></body></html>` })
      if (url.pathname === '/api/forum/academy/courses') {
        return route.fulfill({ json: { code: 0, result: { version: 1, total: 0, items: [], calendarId: 12 } } })
      }
      if (url.pathname === '/api/forum/courses') {
        requests.push(url.search)
        if (requests.length === 1) return route.abort('connectionreset')
        return route.fulfill({ json: { code: 0, result: { list: [course(2)], page: 2, hasNext: false } } })
      }
      if (url.pathname.startsWith('/api/')) return route.fulfill({ json: { code: 0, result: {} } })
      return route.continue()
    })
    await page.goto(origin + payload.url)
    await page.getByRole('button', { name: '按课号浏览与筛选', exact: true }).click()
    await page.getByRole('button', { name: '加载更多', exact: true }).click()
    const retry = page.getByRole('button', { name: '重试', exact: true })
    await retry.waitFor()
    assert.equal(await page.locator('footer .text-error').innerText(), '暂时无法加载更多课程，请稍后重试。')
    await page.getByText('合成课程 1', { exact: true }).filter({ visible: true }).waitFor()
    await retry.click()
    await page.getByText('合成课程 2', { exact: true }).filter({ visible: true }).waitFor()
    assert.equal(requests.length, 2)
    assert.equal(requests[0], requests[1])
    assert.equal(new URLSearchParams(requests[1]).get('page'), '2')
    assert.equal(new URLSearchParams(requests[1]).get('keyword'), '合成')
  } finally { await page.close() }
})
