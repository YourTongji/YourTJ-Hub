import assert from 'node:assert/strict'
import { after, before, test } from 'node:test'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { chromium } from 'playwright'
import { createServer } from 'vite'

let server, browser, origin
before(async () => {
  server = await createServer({
    root: fileURLToPath(new URL('../', import.meta.url)), logLevel: 'error',
    server: { host: '127.0.0.1', port: 0, open: false },
  })
  await server.listen()
  origin = `http://127.0.0.1:${server.httpServer.address().port}/assets/test/fixtures/browser`
  browser = await chromium.launch({ executablePath: process.env.YOURTJ_BROWSER_PATH || undefined })
})
after(async () => { await browser?.close(); await server?.close() })

for (const [lang, width] of [['zh', 390], ['de', 320], ['en', 1280], ['ja', 360]]) {
  test(`plan credits and their popover stay within the viewport at ${width}px in ${lang}`, async () => {
    const page = await browser.newPage({ viewport: { width, height: 900 } })
    try {
      await page.route('**/api/**', route => route.fulfill({ json: { code: 0, data: [] } }))
      await page.goto(`${origin}/schedule.html?lang=${lang}`)
      await page.waitForSelector('html[data-ready="true"]')
      await page.evaluate(async dark => {
        document.documentElement.dataset.theme = dark ? 'gf-dark' : 'gf-light'
        const { useScheduleStore } = await import('/assets/src/site/composables/useScheduleStore.ts')
        const store = useScheduleStore()
        const labels = ['专业必修', '专业选修', '通识必修', '通识选修课', '未识别']
        for (const [i, label] of labels.entries()) {
          const code = 'PL' + i
          store.pushStagedCourse({
            courseCode: code, courseName: code, courseNameReserved: code,
            courseNature: [label, '专业选修'], credit: i + 0.25, courseType: '', teacher: [], status: 1,
            courseDetail: [{
              code: code + '.01', status: 1, teachers: [], campus: '', teachingLanguage: '', arrangementInfo: [],
            }],
          })
        }
      }, width < 400)
      const card = page.locator('.gf-panel').filter({ has: page.getByText('11.25', { exact: true }) })
      const trigger = card.getByRole('button')
      await trigger.focus()
      await page.keyboard.press('Enter')
      const details = page.getByRole('dialog').filter({ has: page.locator('dl') })
      await details.locator('dd').first().waitFor()
      assert.deepEqual(await details.locator('dd').allTextContents(), ['0.25', '1.25', '2.25', '3.25', '4.25'])
      for (const region of [card, details]) {
        assert.ok(await region.evaluate(el => {
          const rect = el.getBoundingClientRect()
          return el.scrollWidth <= el.clientWidth && rect.left >= 0 && rect.right <= innerWidth
        }))
      }
      if (process.env.YOURTJ_SCREENSHOT_DIR) {
        await card.screenshot({ path: join(process.env.YOURTJ_SCREENSHOT_DIR, `plan-${lang}.png`) })
      }
      await trigger.click()
      await details.waitFor({ state: 'hidden' })
      assert.equal(await trigger.getAttribute('aria-expanded'), 'false')
    } finally { await page.close() }
  })
}

test('academic records show only the official ratio, separate from a plan', async () => {
  const page = await browser.newPage({ viewport: { width: 390, height: 844 } })
  try {
    await page.route('**/api/**', route => {
      const key = new URL(route.request().url()).pathname.split('/').at(-1)
      if (key === 'status') return route.fulfill({ json: { code: 0, result: {
        enabled: true, binding: { maskedId: 'DE••MO', revision: 'demo', needsAuthorization: false }, candidate: null,
      } } })
      return route.fulfill({ json: { code: 0, data: { sectionTimes: [] }, result: {
        key, status: 'ready', updatedAt: '', columns: [], rows: [], series: [], events: [],
        metrics: key === 'summary' ? [
          { label: '已修学分', value: '40.5', unit: '学分' }, { label: '要求学分', value: '160', unit: '学分' },
        ] : [],
      } } })
    })
    await page.goto(`${origin}/campus.html?lang=zh`)
    await page.getByRole('button', { name: '学业记录', exact: true }).click()
    const bar = page.getByRole('progressbar', { name: '学分进度' })
    await bar.waitFor()
    assert.equal(await bar.getAttribute('aria-valuenow'), '25.3125')
    const card = bar.locator('../..')
    assert.match(await card.innerText(), /40.5 \/ 160 学分\s+25.3%/)
    assert.ok(await card.evaluate(el => el.scrollWidth <= el.clientWidth))
    if (process.env.YOURTJ_SCREENSHOT_DIR) {
      await card.screenshot({ path: join(process.env.YOURTJ_SCREENSHOT_DIR, 'academic-zh.png') })
    }
  } finally { await page.close() }
})
