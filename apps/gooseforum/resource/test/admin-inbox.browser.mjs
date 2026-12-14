import assert from 'node:assert/strict'
import { after, before, test } from 'node:test'
import { readFileSync } from 'node:fs'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { chromium } from 'playwright'
import { createServer } from 'vite'

const read = name => JSON.parse(readFileSync(new URL(`../../../../packages/api-contract/fixtures/inbox-${name}.json`, import.meta.url), 'utf8')).result
let server, browser, origin
before(async () => {
  server = await createServer({
    root: fileURLToPath(new URL('../', import.meta.url)), logLevel: 'error',
    server: { host: '127.0.0.1', port: 0, open: false },
  })
  await server.listen()
  origin = `http://127.0.0.1:${server.httpServer.address().port}`
  browser = await chromium.launch({ executablePath: process.env.YOURTJ_BROWSER_PATH || undefined })
})
after(async () => { await browser?.close(); await server?.close() })

for (const width of [390, 1280]) {
  test(`inbox campaign save, restore, dry run and publish at ${width}px`, async () => {
    const page = await browser.newPage({ viewport: { width, height: 900 } })
    page.setDefaultTimeout(20000)
    const errors = []
    page.on('pageerror', error => errors.push(error.message))
    const requests = []
    const record = read('campaign-record')
    const index = read('campaign-page')
    index.items = []
    await page.route('**/api/admin/inbox-mail/**', async route => {
      const req = route.request()
      const action = req.url().split('/').at(-1)
      const body = req.postDataJSON()
      requests.push({ action, body })
      function success(result) { return route.fulfill({ json: { code: 0, result } }) }
      if (action === 'list') return success(index)
      if (action === 'options') return success(read('editor-options'))
      if (action === 'detail') return success(record)
      if (action === 'report') {
        const report = read('campaign-report')
        report.receipt = record.receipt
        delete report.metrics.cta
        report.metrics.fullClaim = report.metrics.claim
        if (requests.filter(r => r.action === 'report').length > 1) {
          report.runs[0].scanned = 35
          report.runs[0].deduped = 7
        }
        return success(report)
      }
      if (action === 'recipient') {
        const result = read('recipient-report')
        result.deliveries[0].source = 'trigger'
        return success(result)
      }
      if (action === 'test-send') return success(read('test-receipt'))
      if (action === 'message-preview') return success({ ...body, renderedHTML: '<h2>Campus</h2><p>Message body</p><ul><li>First</li></ul><ol><li>Second</li></ol><table><tbody><tr><td>Place</td></tr></tbody></table><p><a href="/courses">Details</a></p>' })
      if (action === 'audience-preview') return success({ evaluationAt: '2026-01-02T03:04:05Z', count: 34, excluded: { bots: 2, deleted: 1 }, sample: [7, 42] })
      if (action === 'create' || action === 'update') {
        record.spec = body.spec
        if (action === 'update') record.receipt.revision++
        index.items = [{ ...read('campaign-page').items[0], name: body.spec.name, revision: record.receipt.revision }]
        return success(record.receipt)
      }
      if (action === 'prepare') return success(read('campaign-confirmation'))
      if (['pause', 'resume', 'cancel', 'retract'].includes(action)) {
        if (body.revision !== record.receipt.revision || body.token !== 'b'.repeat(64)) return route.abort()
        if (action === 'retract') record.receipt.retracted = true
        record.receipt.status = action === 'pause' ? 'paused' : action === 'resume' ? 'running' : 'cancelled'
        record.receipt.revision++
        return success(record.receipt)
      }
      if (action === 'publish') {
        record.receipt.status = index.items[0].status = 'running'
        record.receipt.revision++
        return success(record.receipt)
      }
      return route.abort()
    })
    const button = name => page.getByRole('button', { name, exact: true })
    const label = name => page.getByLabel(name, { exact: true })
    const select = name => page.getByRole('combobox', { name, exact: true })
    const next = () => button('Next').click()
    async function capture(stage) {
      assert.equal(await page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth), true, stage)
      if (process.env.YOURTJ_SCREENSHOT_DIR) await page.screenshot({
        fullPage: stage !== 'confirm', animations: 'disabled', path: join(process.env.YOURTJ_SCREENSHOT_DIR, `inbox-${stage}-${width}.png`),
      })
    }
    try {
      await page.goto(`${origin}/assets/test/fixtures/browser/inbox-admin.html?theme=${width < 600 ? 'gf-dark' : 'gf-light'}`, { waitUntil: 'domcontentloaded', timeout: 45000 })
      await button('New campaign').click({ timeout: 60000 })
      await label('Campaign name').fill('Welcome')
      await label('Subject').fill('Campus guide')
      await page.locator('.vditor [contenteditable="true"]').first().waitFor()
      await capture('content')
      await button('Edit Markdown').click()
      await label('Message body').fill('Hello **campus**')
      await next()
      await select('Recipients').selectOption('all')
      await page.locator('input[type="number"]').fill('40')
      await button('Estimate audience').click()
      await page.getByText('34 matching accounts').waitFor()
      await capture('audience')
      await next()
      await select('Delivery mode').selectOption('event')
      await next()
      await select('Placement').selectOption('popup')
      await select('Limit per letter').selectOption('2')
      await next()
      await page.locator('select').first().selectOption('contributor')
      await button('Attach badge').click()
      await button('Reward list').click()
      await page.getByText('40', { exact: true }).waitFor()
      await button('Save draft').click()
      await page.getByText('Draft saved.').waitFor()
      await button('Back to list').click()
      await page.getByText('Welcome', { exact: true }).click()
      await page.getByRole('heading', { name: 'Rewards' }).waitFor()
      await next()
      for (const surface of ['Mobile', 'Popup', 'Inbox list', 'Desktop']) await button(surface).click()
      await button('Send to myself').click()
      await page.getByText('Test delivered as letter 7201.').waitFor()
      await capture('preview')
      const prose = await page.locator('article .gf-prose-post').evaluate(node => {
        const style = selector => getComputedStyle(node.querySelector(selector))
        return {
          hierarchy: parseFloat(style('h2').fontSize) > parseFloat(style('p').fontSize),
          bullet: style('ul').listStyleType,
          number: style('ol').listStyleType,
          cells: parseFloat(style('td').paddingInlineStart) > 0,
          link: style('a').color !== style('p').color || style('a').textDecorationLine.includes('underline'),
        }
      })
      assert.deepEqual(prose, { hierarchy: true, bullet: 'disc', number: 'decimal', cells: true, link: true })
      await next()
      await page.getByText('34 matching accounts').waitFor()
      await capture('review')
      await button('Publish campaign').click()
      await page.getByRole('dialog').getByText(/34 badges/).waitFor()
      await capture('confirm')
      assert.equal(requests.some(r => r.action === 'publish'), false)
      await page.getByTestId('admin-confirm').click()
      await page.getByText('Running', { exact: true }).waitFor()
      await page.getByText('Welcome', { exact: true }).click()
      await page.getByText('Configuration locked.', { exact: false }).waitFor()
      assert.equal(await button('Save draft').count(), 0)
      await page.getByText('32', { exact: true }).waitFor()
      await page.getByText('4 / 16', { exact: true }).waitFor()
      await capture('metrics')
      await button('Runs').click()
      await page.getByText('The last batch failed.').waitFor()
      await button('Refresh progress').click()
      await page.getByText('35', { exact: true }).waitFor()
      await capture('runs')
      await button('Find a recipient').click()
      await select('Search by').selectOption('username')
      await label('Enter an exact ID or username').fill('demo')
      await button('Search').click()
      await page.getByText('inbox:7201:attachment:74').waitFor()
      await page.getByText('Grant failed. A new claim can retry it.').waitFor()
      assert.deepEqual(requests.find(r => r.action === 'recipient').body, { id: 1, username: 'demo', cursor: 0 })
      await capture('recipient')
      const saved = requests.find(r => r.action === 'create').body
      assert.equal(saved.spec.message.bodyMarkdown, 'Hello **campus**')
      assert.equal(saved.spec.message.blocks[0].type, 'reward_bundle')
      assert.equal(saved.spec.presentation.maxImpressions, 2)
      assert.equal(saved.spec.trigger.event, 'user.signup')
      assert.equal(saved.spec.maxRecipients, 40)
      assert.deepEqual(requests.find(r => r.action === 'test-send').body, { id: 1, revision: 1, confirmHash: 'a'.repeat(64) })
      assert.equal(requests.filter(r => r.action === 'publish').length, 1)
      assert.equal(requests.find(r => r.action === 'prepare').body.action, 'publish')
      assert.equal(requests.find(r => r.action === 'publish').body.token, 'b'.repeat(64))
      for (const name of ['Pause deliveries', 'Resume deliveries', 'Stop deliveries', 'Retract mail']) {
        await button(name).click()
        if (name === 'Retract mail') await page.getByRole('dialog').getByText(/keep rewards/).waitFor()
        await page.getByTestId('admin-confirm').click()
      }
      await page.getByText('Retracted', { exact: true }).waitFor()
      assert.equal(await button('Retract mail').count(), 0)
      assert.deepEqual(requests.filter(r => r.action === 'prepare').map(r => r.body.action),
        ['publish', 'pause', 'resume', 'cancel', 'retract'])
      assert.deepEqual(errors, [])
    } catch (error) {
      console.error(error.message, errors, requests.map(item => item.action), (await page.locator('body').innerText()).slice(0, 450))
      throw error
    } finally { await page.close() }
  })
}

for (const status of ['running', 'failed']) test('SiteManager sees only delivery progress: ' + status, async () => {
  const page = await browser.newPage({ viewport: { width: 390, height: 900 } })
  page.setDefaultTimeout(15000)
  const errors = []
  page.on('pageerror', e => errors.push(e.message))
  const record = read('campaign-record')
  const list = read('campaign-page')
  const report = read('publisher-progress')
  record.receipt = report.receipt
  list.items[0].status = record.receipt.status = report.runs[0].status = status
  const decisions = []
  await page.route('**/api/admin/inbox-mail/**', async route => {
    const action = route.request().url().split('/').at(-1)
    if (action === 'prepare' || action === 'resume') {
      decisions.push([action, route.request().postDataJSON()])
      const result = action === 'prepare' ? read('campaign-confirmation') :
        { ...record.receipt, status: 'running', revision: record.receipt.revision + 1 }
      if (action === 'resume') {
        report.receipt = result
        report.runs[0].status = 'running'
      }
      return route.fulfill({ json: { code: 0, result } })
    }
    const result = {
      list, detail: record, report, options: read('editor-options'),
      'message-preview': { ...record.spec.message, renderedHTML: '<p><strong>欢迎</strong></p>' },
      'audience-preview': { ...read('audience-preview'), sample: [] },
    }[action]
    if (!result) {
      errors.push('Unexpected request for ' + action)
      return route.abort()
    }
    return route.fulfill({ json: { code: 0, result } })
  })
  try {
    await page.goto(`${origin}/assets/test/fixtures/browser/inbox-admin.html?role=publisher`)
    await page.getByText(list.items[0].name, { exact: true }).click()
    await page.getByText(String(report.runs[0].scanned), { exact: true }).waitFor()
    const button = name => page.getByRole('button', { name, exact: true })
    assert.equal(await button(status === 'failed' ? 'Resume deliveries' : 'Pause deliveries').count(), 1)
    for (const name of ['Find a recipient', 'Metrics', 'Retract mail']) {
      assert.equal(await page.getByRole('button', { name, exact: true }).count(), 0)
    }
    await page.getByText('Configuration locked.', { exact: false }).waitFor()
    assert.equal(await page.getByRole('alert').count(), 0)
    assert.equal(await page.locator('article dt').count(), 4)
    assert.equal(await page.locator('table').count(), 0)
    assert.deepEqual(errors, [])
    if (process.env.YOURTJ_SCREENSHOT_DIR) await page.screenshot({
      fullPage: true, animations: 'disabled', path: join(process.env.YOURTJ_SCREENSHOT_DIR, status === 'failed' ? 'inbox-recovery-390.png' : 'inbox-publisher-390.png'),
    })
    if (status === 'failed') {
      await button('Resume deliveries').click()
      await page.getByRole('dialog').waitFor()
      assert.equal(decisions.length, 1)
      assert.equal(decisions[0][1].action, 'resume')
      await page.getByTestId('admin-confirm').click()
      await button('Pause deliveries').waitFor()
      assert.equal(decisions[1][0], 'resume')
      assert.equal(decisions[1][1].id, record.receipt.id)
      assert.equal(decisions[1][1].token, 'b'.repeat(64))
      assert.deepEqual(errors, [])
    }
  } catch (error) {
    console.error(errors, (await page.locator('body').innerText()).slice(0, 540))
    throw error
  } finally { await page.close() }
})
