import assert from 'node:assert/strict'
import { after, before, test } from 'node:test'
import { fileURLToPath } from 'node:url'
import { chromium } from 'playwright'
import { createServer } from 'vite'

let server, browser, origin
before(async () => {
  server = await createServer({ root: fileURLToPath(new URL('../', import.meta.url)), server: { host: '127.0.0.1', port: 0, open: false, hmr: false } })
  await server.listen()
  origin = 'http://127.0.0.1:' + server.httpServer.address().port
  browser = await chromium.launch(process.env.PLAYWRIGHT_CHROMIUM_EXECUTABLE_PATH ? { executablePath: process.env.PLAYWRIGHT_CHROMIUM_EXECUTABLE_PATH } : {})
})
after(async () => { await browser?.close(); await server?.close() })

function post(no, content) {
  return { id: 200 + no, postNo: no, topicId: 42, author: { id: 2, username: 'alice', avatarUrl: '' }, content,
    renderedContent: '<p>' + content + '</p>', processStatus: 0, createdAt: '2026-01-01T00:00:00Z' }
}
function postWindow(posts) {
  return { posts, beforePostNo: 1, afterPostNo: posts.length, hasBefore: false, hasAfter: false, total: posts.length, maxPostNo: posts.length }
}

for (const [width, failure, moveFocus] of [[1280, 'disconnect', false], [375, '503', false], [1280, '503', true]]) {
  test(`quoted reply survives ${failure} at ${width}px with ${moveFocus ? 'user-selected' : 'editor'} focus`, async () => {
    const page = await browser.newPage({ locale: 'en-US', viewport: { width, height: 900 } })
    const posts = [post(1, 'Opening post'), post(2, 'Quoted floor')]
    const payload = {
      component: 'topic.detail', version: '1', url: '/p/post/42', meta: { title: 'Test thread' },
      layout: { site: { name: 'yourtj', brandType: 'text' }, viewer: { id: 7, username: 'writer', isAuthenticated: true, adminPermissions: [] },
        sidebar: { main: [], groups: [], categories: [], resources: [] }, footer: { links: [], primary: [] }, unread: {}, posting: {}, theme: { current: 'gf-light' } },
      props: { topic: { id: 42, title: 'Test thread', description: 'Fixture', createdAt: posts[0].createdAt, updatedAt: posts[0].createdAt, viewCount: 1, contentType: 0, author: posts[0].author, participants: [], categories: [], replyCount: 1, maxPostNo: 2 },
        postStream: postWindow(posts), permissions: { canPost: true }, hotTopics: [] },
    }
    const attempts = []
    const pending = Promise.withResolvers()
    try {
      await page.route('**/*', async route => {
        const request = route.request()
        const url = new URL(request.url())
        if (url.origin !== origin) return route.abort()
        if (url.pathname === '/p/post/42') return route.fulfill({ contentType: 'text/html', body:
          `<!doctype html><html lang="en"><meta name="viewport" content="width=device-width,initial-scale=1"><body><script id="goose-payload" type="application/json">${JSON.stringify(payload)}</script><div id="goose-app"></div><script type="module" src="/assets/src/site/main.ts"></script></body></html>` })
        if (url.pathname === '/api/forum/posts/create') {
          attempts.push(request.postDataJSON())
          if (attempts.length === 1) {
            await pending.promise
            return failure === 'disconnect' ? route.abort('internetdisconnected') : route.fulfill({ status: 503, json: { code: 1 } })
          }
          return route.fulfill({ json: { code: 0, result: 203 } })
        }
        if (url.pathname === '/api/forum/posts/window') return route.fulfill({ json: { code: 0, result: postWindow([...posts, post(3, attempts.at(-1).content.trim())]) } })
        if (url.pathname.startsWith('/assets/') || url.pathname.startsWith('/@')) return route.continue()
        return route.fulfill({ json: { code: 0, result: {} } })
      })
      await page.goto(origin + '/p/post/42')
      await page.locator('[data-post-no="2"] button[title="Reply"]').click()
      const dialog = page.getByRole('dialog').filter({ has: page.locator('.vditor') })
      const editor = dialog.locator('[contenteditable="true"]:visible').first()
      const submit = dialog.getByRole('button', { name: 'Post reply', exact: true })
      await editor.fill('Reply text')
      await editor.press('Home')
      await editor.press('ArrowRight')
      const sent = page.waitForRequest(request => new URL(request.url()).pathname === '/api/forum/posts/create')
      await submit.click()
      await sent
      const sending = dialog.locator('button.gf-button-primary')
      assert.ok(await sending.isDisabled())
      const bounds = await sending.boundingBox()
      await page.mouse.click(bounds.x + bounds.width / 2, bounds.y + bounds.height / 2)
      await page.keyboard.press('Enter')
      const cancelTarget = dialog.locator('button[aria-label="Cancel"]')
      if (moveFocus) await cancelTarget.focus()
      pending.resolve()
      await dialog.locator('p.text-error').waitFor()
      assert.equal(attempts.length, 1)
      assert.equal((await editor.innerText()).trim(), 'Reply text')
      assert.match(await dialog.innerText(), /alice/)
      assert.equal(await page.getByText('Reply posted.', { exact: true }).count(), 0)
      if (moveFocus) {
        assert.ok(await cancelTarget.evaluate(el => el === document.activeElement))
      } else {
        assert.ok(await editor.evaluate(el => el.contains(document.activeElement)), 'typing should continue at the saved caret after a failed reply')
        await page.keyboard.press('x')
        assert.equal((await editor.innerText()).trim(), 'Rxeply text')
      }
      await submit.click()
      await dialog.waitFor({ state: 'hidden' })
      const created = page.locator('[data-post-no="3"]')
      await created.waitFor()
      assert.equal(await created.count(), 1)
      assert.equal((await created.locator('.gf-prose-post').first().innerText()).trim(), attempts[1].content.trim())
      assert.deepEqual(attempts.map(({ topicId, replyToPostId, content }) => [topicId, replyToPostId, content.trim()]), [
        [42, 202, 'Reply text'], [42, 202, moveFocus ? 'Reply text' : 'Rxeply text'],
      ])
    } finally {
      pending.resolve()
      await page.close()
    }
  })
}
