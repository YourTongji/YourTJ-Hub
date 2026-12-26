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

const fenced = (source) => `\`\`\`mermaid\n${source}\n\`\`\``
const source = ['flowchart LR\n  A[Start] --> B[Finish]', 'sequenceDiagram\n  Alice->>Bob: Hello', 'stateDiagram-v2\n  [*] --> Idle\n  Idle --> Running', 'This is not a Mermaid diagram'].map(fenced).join('\n\n')
const updated = source.replace('Finish', 'Updated')

test('Vditor preview renders diagrams locally, preserves invalid source and refreshes without changing Markdown', async () => {
  const page = await browser.newPage({ viewport: { width: 1280, height: 900 } })
  const legacyPreviewRequests = []
  let inPreview = false
  page.on('request', request => {
    if (inPreview && new URL(request.url()).pathname.endsWith('/mermaid.min.js')) legacyPreviewRequests.push(request.url())
  })
  try {
    await page.route('**/*', route => new URL(route.request().url()).origin === origin ? route.continue() : route.abort())
    await page.goto(`${origin}/assets/test/fixtures/browser/editor-floating.html?value=${encodeURIComponent(source)}`)
    const editor = page.locator('.vditor-wysiwyg .vditor-reset')
    await editor.waitFor({ state: 'visible' })
    await page.waitForFunction(() => document.querySelector('.vditor-wysiwyg .vditor-reset')?.textContent.includes('Finish'))
    const toggle = page.locator('.vditor-toolbar [data-type="preview"]')
    const preview = page.locator('.vditor-preview:visible')
    const stopLegacy = () => assert.deepEqual(legacyPreviewRequests, [])
    async function togglePreview() {
      if (!await toggle.isVisible()) await page.locator('.vditor-toolbar [data-type="more"]').click()
      await toggle.click()
    }
    let previousFirstId = null
    async function verify(expected) {
      // The toolbar shows the old preview immediately; Vditor replaces its
      // HTML only after preview.delay. Wait for a genuinely new render, not
      // for stale SVGs that are still visible during that debounce window.
      await page.waitForFunction(previous => {
        const svgs = document.querySelectorAll('.vditor-preview [data-gf-vditor-mermaid="rendered"] > svg')
        return svgs.length === 3 && svgs[0].id !== previous
      }, previousFirstId)

      const svgs = preview.locator('[data-gf-vditor-mermaid="rendered"] > svg')
      const diagrams = await svgs.evaluateAll(nodes => nodes.map(svg => {
        const rect = svg.getBoundingClientRect()
        return { id: svg.id, width: rect.width, height: rect.height, text: svg.textContent }
      }))
      assert.equal(diagrams.length, 3)
      previousFirstId = diagrams[0].id
      assert.equal(new Set(diagrams.map(d => d.id)).size, 3)
      for (const d of diagrams) assert.ok(d.width > 0 && d.height > 0)
      assert.ok(diagrams[0].text.includes(expected))
      assert.ok(diagrams[1].text.includes('Alice'))
      assert.ok(diagrams[2].text.includes('Idle'))
      const invalid = preview.locator('[data-gf-vditor-mermaid="error"] pre')
      await invalid.waitFor()
      assert.match(await invalid.textContent(), /This is not a Mermaid diagram/)
      const style = await invalid.evaluate(pre => {
        const fallback = getComputedStyle(pre)
        const holder = getComputedStyle(pre.parentElement)
        return { margin: parseFloat(holder.marginBlockStart), border: parseFloat(fallback.borderTopWidth), padding: parseFloat(fallback.paddingTop) }
      })
      assert.ok(style.margin > 0, 'Mermaid preview retains block spacing')
      assert.ok(style.border > 0 && style.padding > 0, 'invalid source retains code block styling')
      assert.equal(await preview.locator('.language-mermaid').count(), 0)
      stopLegacy()
    }
    const before = await page.evaluate(() => window.testValue())
    inPreview = true
    await togglePreview()
    await verify('Finish')
    assert.equal(await page.evaluate(() => window.testValue()), before)
    await togglePreview()
    inPreview = false
    await editor.waitFor({ state: 'visible' })
    // The fixture changes the bound author Markdown, following the same
    // public modelValue path used by a host updating its draft.
    await page.evaluate(next => window.testSetValue(next), updated)
    await page.waitForFunction(() => document.querySelector('.vditor-wysiwyg .vditor-reset')?.textContent.includes('Updated'))
    inPreview = true
    await togglePreview()
    await verify('Updated')
    assert.equal(await page.evaluate(() => window.testValue()), updated)
    await togglePreview()
    await editor.waitFor({ state: 'visible' })
    await togglePreview()
    await verify('Updated')
    assert.equal(await page.evaluate(() => window.testValue()), updated)
  } finally { await page.close() }
})
