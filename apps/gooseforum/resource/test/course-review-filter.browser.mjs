import assert from 'node:assert/strict'
import { after, before, test } from 'node:test'
import { fileURLToPath } from 'node:url'
import { chromium } from 'playwright'
import { createServer } from 'vite'

let server, browser, origin
before(async () => {
  server = await createServer({ root: fileURLToPath(new URL('../', import.meta.url)), server: { host: '127.0.0.1', port: 0 } })
  await server.listen()
  origin = `http://127.0.0.1:${server.httpServer.address().port}`
  browser = await chromium.launch()
})
after(async () => { await browser?.close(); await server?.close() })

function review(id, content) {
  return {
    id, offeringId: 902, contentHtml: `<p>${content}</p>`, rating: 4,
    author: { kind: 'member', label: '评测用户' },
    viewer: {}, helpfulCount: 0, dislikeCount: 0, createdAt: '2026-10-01T00:00:00Z',
  }
}

async function openPage(page, getReviews) {
  // Operate the real footer button without non-deterministic auto prefetch.
  await page.addInitScript(() => { delete window.IntersectionObserver })
  await page.route('**/api/forum/courses/42/**', async (route) => {
    const url = new URL(route.request().url())
    if (url.pathname.endsWith('/reviews')) return getReviews(route, url.searchParams)
    return route.fulfill({ json: { code: 0, result: { teacherOtherCourses: [], sameCourseOtherTeachers: [] } } })
  })
  await page.goto(`${origin}/assets/test/fixtures/browser/course-review-filter.html?offeringId=902`)
  await page.getByText('原班的评价', { exact: true }).waitFor({ timeout: 12000 })
}

const results = (route, id, content, nextCursor) => route.fulfill({
  json: { code: 0, result: { list: [review(id, content)], total: 3, nextCursor } },
})

test('退出教学班筛选失败时，不在全部评价下显示旧班评价或分页', { timeout: 20000 }, async () => {
  const page = await browser.newPage({ viewport: { width: 390, height: 844 } })
  try {
    let allAttempts = 0
    await openPage(page, (route, params) => {
      if (params.get('offeringId') === '902') return results(route, 1, '原班的评价', 'old-cursor')
      if (++allAttempts === 1) return route.fulfill({ status: 500, json: { message: '暂时加载失败' } })
      assert.equal(params.has('cursor'), false, '重试应从新筛选的第一页开始')
      return results(route, 3, '全部评价第一页')
    })
    await page.getByRole('button', { name: '查看全部评价' }).click()
    await page.locator('#course-reviews .border-error\\/25').waitFor({ timeout: 5000 })
    assert.equal(await page.getByText('原班的评价', { exact: true }).count(), 0, '旧班评价不能冒充全部评价')
    assert.equal(await page.getByRole('button', { name: '加载更多评价' }).count(), 0, '旧班游标不能继续分页')
    if (process.env.COURSE_REVIEW_SCREENSHOT) {
      await page.locator('#course-reviews').screenshot({ path: process.env.COURSE_REVIEW_SCREENSHOT })
    }
    await page.getByRole('button', { name: '重试' }).click()
    await page.getByText('全部评价第一页', { exact: true }).waitFor({ timeout: 5000 })
  } finally { await page.close() }
})

test('旧班下一页未返回时，全部评价可以独立继续翻页', { timeout: 20000 }, async () => {
  const page = await browser.newPage()
  let sawOld, releaseOld, sawNew, releaseNew
  const oldStarted = new Promise(resolve => { sawOld = resolve })
  const holdOld = new Promise(resolve => { releaseOld = resolve })
  const newStarted = new Promise(resolve => { sawNew = resolve })
  const holdNew = new Promise(resolve => { releaseNew = resolve })
  try {
    await openPage(page, async (route, params) => {
      if (params.get('offeringId') === '902') {
        if (!params.has('cursor')) return results(route, 1, '原班的评价', 'old-cursor')
        sawOld()
        await holdOld
        return results(route, 2, '迟到的原班评价')
      }
      if (!params.has('cursor')) return results(route, 3, '全部评价第一页', 'new-cursor')
      assert.equal(params.get('cursor'), 'new-cursor')
      sawNew()
      await holdNew
      return results(route, 4, '全部评价第二页')
    })
    const more = page.getByRole('button', { name: '加载更多评价' })
    await more.click()
    await oldStarted
    await page.getByRole('button', { name: '查看全部评价' }).click()
    await page.getByText('全部评价第一页', { exact: true }).waitFor()
    assert.equal(await more.count(), 1, '旧请求不能占用新列表的分页按钮')
    await more.click()
    await newStarted
    const lateResponse = page.waitForResponse(response => new URL(response.url()).searchParams.get('cursor') === 'old-cursor')
    releaseOld()
    await (await lateResponse).finished()
    await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))))
    assert.equal(await more.count(), 0, '旧请求结束也不能解除新一页的加载状态')
    releaseNew()
    await page.getByText('全部评价第二页', { exact: true }).waitFor({ timeout: 5000 })
    assert.equal(await page.getByText('迟到的原班评价', { exact: true }).count(), 0)
  } finally {
    releaseNew()
    releaseOld()
    await page.close()
  }
})
