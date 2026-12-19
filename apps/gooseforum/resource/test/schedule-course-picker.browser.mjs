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

for (const reset of [false, true]) {
  test(`a late course search cannot replace ${reset ? 'a reset' : 'a newer submitted query'}`, async () => {
    const page = await browser.newPage({ reducedMotion: 'reduce' })
    const older = Promise.withResolvers()
    try {
      await page.route('**/api/pk/**', async route => {
        if (!route.request().url().endsWith('/course-search')) {
          return route.fulfill({ json: { code: 0, data: [] } })
        }
        const { courseName } = route.request().postDataJSON()
        if (courseName === 'Algebra') await older.promise
        const course = {
          courseName, courseCode: courseName === 'Algebra' ? '101001' : '202002',
          faculty: 'Synthetic', courseNature: [], campus: [], credit: 2,
        }
        await route.fulfill({ json: { code: 0, data: { courses: [course], sizeLimit: 20 } } })
      })
      await page.goto(`${origin}/assets/test/fixtures/browser/schedule-course-picker.html`)
      const dialog = page.getByRole('dialog')
      await dialog.getByRole('tab').nth(2).click()
      const name = dialog.locator('form').getByRole('textbox').first()
      await name.fill('Algebra')
      await Promise.all([
        page.waitForRequest(req => req.url().endsWith('/course-search') && req.postDataJSON().courseName === 'Algebra'),
        name.press('Enter'),
      ])
      const latest = dialog.getByRole('checkbox', { name: 'Optics', exact: true })
      if (!reset) {
        await name.fill('Optics')
        await name.press('Enter')
        await latest.waitFor()
      } else {
        await dialog.getByRole('button', { name: '重置条件', exact: true }).click()
      }

      const finished = page.waitForEvent('requestfinished', req =>
        req.url().endsWith('/course-search') && req.postDataJSON().courseName === 'Algebra')
      older.resolve()
      await finished
      // Let the completed fetch update Vue and paint before inspecting the course rows.
      await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))))
      const visibleCourses = await dialog.getByRole('checkbox').evaluateAll(rows =>
        rows.map(row => row.getAttribute('aria-label')))
      assert.deepEqual(visibleCourses, reset ? [] : ['Optics'])
      if (!reset) {
        await latest.check()
        assert.equal(await latest.isChecked(), true)
      } else {
        assert.equal(await name.inputValue(), '')
        assert.equal(await name.isVisible(), true)
      }
    } finally {
      older.resolve()
      await page.close()
    }
  })
}

for (const width of [375, 1280]) {
  test(`选课弹窗保留四角圆角且学院/校区浮层可点选 (${width}px)`, async () => {
    const page = await browser.newPage({ viewport: { width, height: 800 }, reducedMotion: 'reduce' })
    try {
      await page.route('**/api/pk/**', (route) => {
        const pathname = new URL(route.request().url()).pathname
        const data = pathname.endsWith('/campuses')
          ? [{ campusId: 'siping', campusName: '四平路校区' }]
          : pathname.endsWith('/faculties') ? [{ facultyId: 'math', facultyName: '数学科学学院' }] : []
        return route.fulfill({ json: { code: 0, data } })
      })
      await page.goto(`${origin}/assets/test/fixtures/browser/schedule-course-picker.html`)
      const dialog = page.getByRole('dialog')
      await dialog.waitFor({ state: 'visible' })
      const corners = await dialog.evaluate((element) => {
        const header = element.firstElementChild
        const footer = element.lastElementChild
        const headerRect = header.getBoundingClientRect()
        const footerRect = footer.getBoundingClientRect()
        return [
          [header, headerRect.left + 1, headerRect.top + 1],
          [header, headerRect.right - 1, headerRect.top + 1],
          [footer, footerRect.left + 1, footerRect.bottom - 1],
          [footer, footerRect.right - 1, footerRect.bottom - 1],
        ].map(([surface, horizontal, vertical]) => surface.contains(document.elementFromPoint(horizontal, vertical)))
      })
      assert.deepEqual(corners, [false, false, false, false], '顶栏和底栏背景不应覆盖弹窗圆角外区域')
      assert.equal(await dialog.locator('.overflow-y-auto').count(), 1)
      await dialog.getByRole('tab').nth(2).click()
      for (const [index, label] of [[0, '四平路校区'], [1, '数学科学学院']]) {
        const trigger = dialog.getByRole('combobox').nth(index)
        await trigger.click()
        const listbox = page.getByRole('listbox')
        await listbox.waitFor({ state: 'visible' })
        assert.ok(await listbox.evaluate((element) => {
          const rect = element.getBoundingClientRect()
          return rect.left >= 0 && rect.top >= 0 && rect.right <= innerWidth && rect.bottom <= innerHeight
        }), '学院/校区浮层完整位于视口内')
        await page.getByRole('option', { name: label }).click()
        await listbox.waitFor({ state: 'hidden' })
        assert.equal(await dialog.count(), 1, '选择选项后选课弹窗保持打开')
        assert.ok((await trigger.innerText()).includes(label))
      }
    } finally {
      await page.close()
    }
  })
}

test('学期、年级和专业只有点击清除按钮才会清空', async () => {
  const page = await browser.newPage({ reducedMotion: 'reduce' })
  try {
    const responses = {
      calendars: [{ calendarId: 122, calendarName: '测试学期' }],
      grades: { gradeList: [2025] },
      majors: [{ code: '03014', name: '土木工程' }],
    }
    await page.route('**/api/**', route => {
      const key = new URL(route.request().url()).pathname.split('/').at(-1)
      return route.fulfill({ json: { code: 0, data: responses[key] ?? [] } })
    })
    await page.goto(`${origin}/assets/test/fixtures/browser/schedule.html`)
    await page.getByRole('combobox', { name: '年级' }).click()
    await page.getByRole('option', { name: '2025' }).click()
    await page.getByTestId('schedule-major-combobox-input').click()
    await page.getByRole('option', { name: '土木工程' }).click()
    const ready = page.getByTestId('schedule-config-ready-card')
    await ready.waitFor()
    const config = page.getByTestId('schedule-config-expanded-wrap')
    const clear = name => config.getByRole('button', { name: `清除${name}选择` })
    for (const name of ['学期', '年级', '专业']) {
      const title = config.getByText(name, { exact: true })
      await title.click()
      assert.ok(await ready.isVisible(), `点击${name}标题不能清空配置`)
      const box = await clear(name).boundingBox()
      await page.mouse.click(box.x - 12, box.y + box.height / 2)
      assert.ok(await ready.isVisible(), `点击${name}标题行空白处不能清空配置`)
    }
    for (const name of ['专业', '年级', '学期']) {
      await clear(name).click()
      assert.ok(await clear(name).isHidden())
    }
  } finally {
    await page.close()
  }
})

test('切换年级时焦点环从选项确认到菜单关闭保持连续', async () => {
  const page = await browser.newPage({ reducedMotion: 'no-preference' })
  try {
    const responses = {
      calendars: [{ calendarId: 122, calendarName: '2026-2027学年第2学期' }],
      grades: { gradeList: [2025, 2024] },
    }
    await page.route('**/api/**', route => {
      const key = new URL(route.request().url()).pathname.split('/').at(-1)
      return route.fulfill({ json: { code: 0, data: responses[key] ?? [] } })
    })
    await page.goto(`${origin}/assets/test/fixtures/browser/schedule.html`)
    const grade = page.getByRole('combobox', { name: '年级' })
    const list = page.getByRole('listbox')
    await grade.click()
    await page.getByRole('option', { name: '2025' }).click()
    await list.waitFor({ state: 'detached' })

    for (const [year, keyboard] of [['2024', false], ['2025', true]]) {
      const trigger = await grade.elementHandle()
      await grade.click()
      const option = page.getByRole('option', { name: year })
      await option.hover()
      const frames = await trigger.evaluateHandle(el => {
        const menu = document.querySelector('[role="listbox"]')
        const samples = []
        const read = () => {
          samples.push(getComputedStyle(el).boxShadow)
          if (menu.isConnected) requestAnimationFrame(read)
        }
        read()
        return samples
      })
      if (keyboard) await page.keyboard.press('Enter')
      else await option.click()
      await list.waitFor({ state: 'detached' })
      assert.equal((await grade.innerText()).trim(), year)
      const samples = await frames.jsonValue()
      assert.notEqual(samples[0], 'none')
      assert.equal(new Set(samples).size, 1, '菜单退场期间焦点环不能中断')
      assert.ok(await grade.evaluate(el => el === document.activeElement))
    }
  } finally {
    await page.close()
  }
})

test('方案下拉框点外关闭不抢焦点，Escape 关闭仍返回触发按钮', async () => {
  const page = await browser.newPage({ reducedMotion: 'no-preference' })
  try {
    await page.route('**/api/**', route => route.fulfill({ json: { code: 0, data: [] } }))
    await page.goto(`${origin}/assets/test/fixtures/browser/schedule.html`)
    const plan = page.getByRole('combobox', { name: '我的方案' })
    const list = page.getByRole('listbox')
    await plan.click()
    await list.waitFor()
    await page.getByText('方案和专业选择', { exact: true }).click()
    await list.waitFor({ state: 'detached' })
    assert.equal(await plan.evaluate(el => el === document.activeElement), false)

    await plan.click()
    const option = list.getByRole('option').first()
    await option.hover()
    assert.equal(await option.evaluate(el => el === document.activeElement), true)
    await page.keyboard.press('Escape')
    assert.equal(await plan.evaluate(el => el === document.activeElement), true, '不等待退场动画结束才回焦')
    await list.waitFor({ state: 'detached' })
    assert.equal(await plan.evaluate(el => el === document.activeElement), true)
  } finally {
    await page.close()
  }
})

for (const width of [1440, 390]) {
  test(`其它工具只显示在排课器标题旁，点击可打开推荐列表 (${width}px)`, async () => {
    const page = await browser.newPage({ viewport: { width, height: 900 } })
    try {
      await page.route('**/api/**', route => route.fulfill({ json: { code: 0, data: [] } }))
      await page.goto(`${origin}/assets/test/fixtures/browser/schedule.html`)
      const trigger = page.getByTestId('schedule-external-tools-trigger')
      await trigger.waitFor()
      assert.equal(await trigger.count(), 1)
      const title = page.getByRole('heading', { name: '排课器', exact: true })
      const heading = await title.boundingBox()
      const button = await trigger.boundingBox()
      assert.equal(button.x - heading.x - heading.width, 8)
      assert.ok(Math.abs(button.y + button.height / 2 - heading.y - heading.height / 2) < 1)
      await trigger.click()
      const popover = page.getByTestId('schedule-external-tools-popover')
      await popover.waitFor()
      assert.equal(await popover.locator('a').count(), 3)
      assert.equal(await popover.getByTestId('schedule-historical-wiki-link').getAttribute('href'), '/wiki/%E8%80%81%E4%B9%8C%E9%BE%99%E8%8C%B6/index')
    } finally {
      await page.close()
    }
  })

  test(`加入备选后可直接选教学班并加入课表 (${width}px)`, async () => {
    const page = await browser.newPage({ viewport: { width, height: 900 }, reducedMotion: 'reduce' })
    try {
      // 长课名占两行，且教室、教师、周次都需要展示。
      const courseName = '结构力学Ⅱ与土木工程设计基础'
      const responses = {
        calendars: [{
          calendarId: 122, calendarName: '2026-2027学年第2学期', startDate: '2027-03-01', endDate: '2027-07-04',
        }],
        grades: { gradeList: [2025] },
        'course-review-brief': { reviewCount: 0, classes: [], reviews: [] },
        majors: [{ code: '03014', name: '土木工程' }],
        'courses-by-major': [{
          courseName, courseCode: '030001', credit: 3, grade: 2025, faculty: '示例学院', courseNature: [],
          courses: [{
            code: '03000101', teachers: [{ teacherCode: 'T1', teacherName: '示例教师' }], campus: '四平路校区', teachingLanguage: '中文',
            arrangementInfo: [
              { occupyDay: 1, occupyTime: [1, 2], occupyWeek: [1, 2], occupyRoom: '四平路校区 示例教室', teacherAndCode: '示例教师(T1)', arrangementText: '周一 1-2 节' },
              { occupyDay: 5, occupyTime: [11], occupyWeek: [1, 2], occupyRoom: '实验教学楼 A103', teacherAndCode: '示例教师(T1)', arrangementText: '周五 11 节' },
            ],
          }],
        }],
      }
      await page.route('**/api/**', route => {
        const key = new URL(route.request().url()).pathname.split('/').at(-1)
        return route.fulfill({ json: { code: 0, data: responses[key] ?? [] } })
      })
      await page.goto(`${origin}/assets/test/fixtures/browser/schedule.html`)
      await page.getByRole('combobox', { name: '年级' }).click()
      await page.getByRole('option', { name: '2025' }).click()
      await page.getByRole('listbox').waitFor({ state: 'hidden' })
      await page.getByTestId('schedule-major-combobox-input').click()
      await page.getByRole('option', { name: '土木工程' }).waitFor()
      await page.keyboard.press('Enter')
      await page.getByTestId('schedule-config-ready-card').waitFor()
      const config = page.getByTestId('schedule-config-expanded-wrap')
      const header = page.locator('header').filter({ has: page.getByTestId('schedule-config-ready-card') })
      for (const expanded of [true, false]) {
        const toggle = header.getByRole('button')
        assert.equal(await toggle.getAttribute('aria-expanded'), String(expanded))
        const ready = await header.getByRole('status').filter({ hasText: '专业配置就绪' }).boundingBox()
        const button = await toggle.boundingBox()
        assert.ok(ready.width > 0 && ready.x + ready.width <= button.x && ready.y >= button.y &&
          ready.y + ready.height <= button.y + button.height, '就绪提示始终位于展开或收起按钮左侧')
        await toggle.click()
        if (expanded) {
          const bar = page.getByTestId('schedule-config-collapsed-bar')
          assert.ok((await bar.textContent()).replaceAll(' ', '').includes('2026-2027学年第2学期·土木工程'))
        }
      }
      const fields = await config.getByRole('combobox').evaluateAll(nodes =>
        nodes.map(node => node.getBoundingClientRect().toJSON()),
      )
      assert.equal(fields.length, 4)
      const [plan, term, grade, major] = fields
      if (width === 390) {
        assert.ok(plan.bottom < term.top && grade.bottom < major.top, '我的方案和专业各占一行')
        assert.equal(term.top, grade.top, '学期与年级同行')
        for (const field of [plan, major]) {
          assert.equal(field.left, term.left)
          assert.equal(field.right, grade.right)
        }
      } else {
        assert.ok(fields.every(field => Math.abs(field.top - plan.top) < 2), '宽屏四项同行')
      }
      assert.ok(await config.evaluate(el => el.scrollWidth <= el.clientWidth), '配置栏不能横向溢出')
      const week = page.getByRole('combobox', { name: '周次', exact: true })
      const weekLabel = page.getByText('周次', { exact: true })
      assert.ok(await week.isHidden() && await weekLabel.isHidden(), '空课表隐藏周次控件')
      const timetable = page.getByRole('heading', { name: '课表预览', exact: true }).locator('xpath=ancestor::header/..')
      async function checkHint(hintText) {
        const hint = timetable.getByText(hintText, { exact: true })
        assert.ok(await hint.isVisible())
        assert.equal(await hint.innerText(), hintText)
        assert.equal(await hint.evaluate(el => getComputedStyle(el).textAlign), 'center')
        if (width >= 1024) {
          const lines = await hint.evaluate(el => el.offsetHeight / parseFloat(getComputedStyle(el).lineHeight))
          assert.equal(Math.round(lines), 2)
        }
        assert.ok(await hint.evaluate(el => el.scrollWidth <= el.clientWidth && el.scrollHeight <= el.clientHeight))
      }
      await checkHint('在「选课列表」中添加备选课程、选择教学班加入课表。\n也可以使用「自定义占位」向课表中加入占位块。')
      if (width === 390) await page.locator('#schedule-tab-list').click()
      await page.getByRole('button', { name: '选择课程', exact: true }).click()
      const dialog = page.getByRole('dialog')
      await dialog.getByRole('checkbox', { name: courseName }).check()
      await dialog.getByRole('button', { name: /加入备选课程/ }).click()
      await dialog.waitFor({ state: 'hidden' })
      await page.getByTestId('schedule-config-ready-card').waitFor()
      const row = page.getByRole('listitem').filter({ hasText: courseName })
      const beforeSelection = await row.innerText()
      assert.doesNotMatch(beforeSelection, /示例教师/)
      if (width >= 1024) {
        const [rowHeight, listHeight] = await row.evaluate(el => [el.offsetHeight, el.parentElement.clientHeight])
        assert.ok(listHeight >= rowHeight, `备选列表仅高 ${listHeight}px，首行需 ${rowHeight}px`)
      }
      if (width === 390) await page.locator('#schedule-tab-timetable').click()
      await checkHint('在「选课列表」中点击一门待选教学班的课程，选择合适的教学班加入课表。\n也可以使用「自定义占位」向课表中加入占位块。')
      assert.equal(await timetable.getByText('选择教学班', { exact: true }).count(), 0)
      assert.equal(await timetable.getByText(courseName, { exact: true }).count(), 0)
      assert.ok(await week.isHidden() && await weekLabel.isHidden(), '待选教学班时隐藏周次控件')
      if (width === 390) await page.locator('#schedule-tab-list').click()
      await row.getByRole('button', { name: /结构力学Ⅱ/ }).click()
      await dialog.getByRole('heading', { name: courseName, exact: true }).waitFor()
      assert.equal(await dialog.getByText(courseName, { exact: true }).count(), 1)
      assert.ok(await dialog.getByText('030001', { exact: true }).isVisible())
      assert.ok(await dialog.getByText('3 学分 · 必修 · 1 个教学班', { exact: true }).isVisible())
      assert.equal((await dialog.innerText()).match(/四平路校区/g)?.length, 2, '两条上课安排各展示一次校区')
      const reviewToggle = dialog.getByRole('button', { name: '查看课评', exact: true })
      assert.equal(await reviewToggle.count(), 1)
      await reviewToggle.click()
      await dialog.getByRole('complementary').waitFor()
      await dialog.locator('header').getByRole('button', { name: '收起课评' }).click()
      await dialog.getByRole('complementary').waitFor({ state: 'hidden' })
      await dialog.getByRole('button', { name: '加入课表' }).click()
      await page.keyboard.press('Escape')
      await dialog.waitFor({ state: 'hidden' })
      if (width === 390) await page.locator('#schedule-tab-timetable').click()
      const scheduled = page.getByRole('button', { name: /结构力学Ⅱ.*03000101.*示例教室/ })
      await scheduled.waitFor()
      assert.ok(await week.isVisible() && await weekLabel.isVisible())
      assert.equal(await page.getByRole('checkbox', { name: '当前周次' }).count(), 0)
      const summary = page.getByText('1 门课程 · 3 学分', { exact: true })
      const semesterDates = page.getByText('2027-03-01 ~ 2027-07-04', { exact: true })
      const previewHeight = (await timetable.boundingBox()).height
      const measureRows = () => timetable.locator('tbody tr').evaluateAll(rows => rows.map(row => row.getBoundingClientRect().height))
      const rowHeights = await measureRows()
      assert.ok(Math.max(...rowHeights) - Math.min(...rowHeights) < 0.25, `普通节次应等高，实测 ${rowHeights.join(', ')}`)
      const cards = timetable.locator('.schedule-course-card')
      assert.equal(await cards.count(), 2)
      assert.ok(await cards.evaluateAll(nodes => nodes.every(card => card.scrollHeight <= card.clientHeight)), '单节和双节课程信息均应放入卡片')
      if (width >= 1024) {
        const rows = timetable.locator('tbody tr')
        // 周一第 1–2 节有课，右侧第一个空格为周二。
        const first = rows.nth(0).locator('td[role="button"]').first()
        const second = rows.nth(1).locator('td[role="button"]').first()
        const background = cell => cell.evaluate(el => getComputedStyle(el).backgroundColor)
        const idle = await background(first)
        await first.hover()
        assert.equal(await first.evaluate(el => getComputedStyle(el).cursor), 'pointer')
        const lit = await background(first)
        assert.notEqual(lit, idle)
        assert.equal(await background(second), lit)
        assert.equal(await first.locator('svg').count(), 0)
        for (const row of [3, 4, 5, 6, 7, 8, 9, 10, 11]) {
          // 从第 3 节起周一也为空，取第二个空格（周二）。
          await rows.nth(row - 1).locator('td[role="button"]').nth(1).hover()
          const highlighted = await rows.evaluateAll((trs, color) => trs.flatMap((tr, i) =>
            Array.from(tr.cells).filter(td => getComputedStyle(td).backgroundColor === color)
              .map(td => [i + 1, td.cellIndex]),
          ), lit)
          const start = row % 2 ? row : row - 1
          assert.deepEqual(highlighted, row === 11 ? [[11, 2]] : [[start, 2], [start + 1, 2]])
        }
        await scheduled.hover()
        assert.equal(await background(rows.nth(10).locator('td[role="button"]').nth(1)), idle)
        await second.hover()
        assert.equal(await background(first), lit)
        assert.equal(await background(second), lit)
        assert.equal((await timetable.boundingBox()).height, previewHeight)
        await second.click()
        await dialog.getByText('周二 第2节（1-2）', { exact: true }).waitFor()
        await page.keyboard.press('Escape')
        await dialog.waitFor({ state: 'hidden' })
      }
      const datesBox = await semesterDates.boundingBox()
      const weekBox = await week.boundingBox()
      assert.ok(datesBox.y >= weekBox.y + weekBox.height)
      assert.ok(Math.abs(datesBox.x + datesBox.width - weekBox.x - weekBox.width) < 1)
      const title = summary.locator('xpath=preceding-sibling::h3')
      assert.equal((await title.textContent()).replaceAll(' ', ''), '2026-2027学年第2学期·土木工程')
      for (const control of [weekLabel, week]) {
        assert.ok(await control.evaluate(el => !el.closest('[title*="2027-03-01"]')), '周次控件不应显示学期日期提示')
      }
      await weekLabel.click()
      assert.equal(await week.evaluate(el => el === document.activeElement), false, '点击周次文字不应聚焦下拉框')
      assert.equal(await week.getAttribute('aria-expanded'), 'false')
      await week.click()
      await page.getByRole('option', { name: '第 3 周', exact: true }).click()
      await week.waitFor()
      assert.ok(await scheduled.isHidden(), '第 3 周无课时仍可切回全部周次')
      assert.ok(await page.getByText('2027-03-15 ~ 2027-03-21', { exact: true }).isVisible())
      assert.ok(await semesterDates.isHidden())
      assert.deepEqual(await measureRows(), rowHeights, '切换到无课周时，节次高度保持不变')
      if (width >= 1024) assert.equal((await timetable.boundingBox()).height, previewHeight)
      await week.click()
      await page.getByRole('option', { name: '全部周次', exact: true }).click()
      await scheduled.waitFor()
      assert.deepEqual(await measureRows(), rowHeights, '重新显示课程时，节次高度保持不变')
      assert.ok(await semesterDates.isVisible())
      assert.equal((await timetable.boundingBox()).height, previewHeight)

      await header.getByRole('button').click()
      await page.reload()
      const collapsedBar = page.getByTestId('schedule-config-collapsed-bar')
      await collapsedBar.waitFor()
      await scheduled.waitFor()
      await semesterDates.waitFor({ timeout: 3000 })
      assert.ok((await collapsedBar.innerText()).includes(responses.calendars[0].calendarName))
      assert.ok((await timetable.innerText()).includes(responses.calendars[0].calendarName))
      assert.ok(await config.isHidden())
      await header.getByRole('button').click()
      await config.getByRole('button', { name: '清空已选配置' }).waitFor()

      if (width === 390) await page.locator('#schedule-tab-list').click()
      assert.match(await row.innerText(), /示例教师/)
      await row.getByRole('button', { name: '清除', exact: true }).click()
      assert.equal(await row.innerText(), beforeSelection, '清除教学班后恢复选班前的课程信息')

      const height = (await config.boundingBox()).height
      const reset = config.getByRole('button', { name: '清空已选配置' })
      await reset.click()
      await reset.waitFor({ state: 'hidden' })
      assert.equal((await config.boundingBox()).height, height, '清空后配置卡片高度不变')
    } finally { await page.close() }
  })
}

test('自定义占位可多选星期、取消选择并单独移除', async () => {
  const page = await browser.newPage({ reducedMotion: 'reduce' })
  page.setDefaultTimeout(10000)
  try {
    await page.route('**/api/**', route => route.fulfill({ json: { code: 0, data: [] } }))
    await page.goto(`${origin}/assets/test/fixtures/browser/schedule.html`)
    const open = page.getByRole('button', { name: '自定义占位', exact: true })
    await open.click()
    const dialog = page.getByRole('dialog', { name: '自定义占位' })
    const button = name => dialog.getByRole('button', { name, exact: true })
    const add = button('添加')
    await button('1').first().click()
    await button('1').last().click()
    assert.ok(await add.isDisabled())
    await button('周五').click()
    await button('周一').click()
    await button('周三').click()
    await button('周三').click()
    assert.equal(await button('周五').getAttribute('aria-pressed'), 'true')
    assert.equal(await button('周一').getAttribute('aria-pressed'), 'true')
    assert.equal(await button('周三').getAttribute('aria-pressed'), 'false')
    await add.click()
    assert.ok(await add.isDisabled())
    assert.equal(await dialog.locator('[aria-pressed="true"]').count(), 0)
    const items = dialog.getByRole('listitem')
    assert.equal(await items.count(), 2)
    assert.match(await items.first().innerText(), /周一/)
    assert.match(await items.last().innerText(), /周五/)
    await page.keyboard.press('Escape')
    await dialog.waitFor({ state: 'hidden' })
    const blocks = page.locator('.schedule-course-card')
    assert.equal(await blocks.count(), 2)
    await page.reload()
    await open.click()
    await items.first().getByRole('button', { name: '移除该占位' }).click()
    assert.equal(await items.count(), 1)
    assert.match(await items.first().innerText(), /周五/)
    await page.keyboard.press('Escape')
    await dialog.waitFor({ state: 'hidden' })
    assert.equal(await blocks.count(), 1)
  } finally { await page.close() }
})
