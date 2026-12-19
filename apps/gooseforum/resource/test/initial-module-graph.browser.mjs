import assert from 'node:assert/strict'
import { test } from 'node:test'
import { fileURLToPath } from 'node:url'
import { gzipSync } from 'node:zlib'
import { build } from 'vite'

const root = fileURLToPath(new URL('../', import.meta.url))
const entryPoints = {
  site: ['/src/site/main.ts'],
  home: ['/src/site/main.ts', '/src/site/pages/HomePage.vue'],
  admin: ['/src/admin/main.ts'],
}

// Build the same sources with and without the shell groups. Keep both builds in
// memory so the other browser tests keep using the original production assets.
async function initialGraphs(grouped) {
  const result = await build({
    root,
    logLevel: 'error',
    build: { write: false, reportCompressedSize: false },
    plugins: grouped ? [] : [{
      name: 'ungrouped-entry-baseline',
      enforce: 'post',
      config(config) {
        delete config.build.rolldownOptions.output.codeSplitting
      },
    }],
  })
  const chunks = result.output.filter(item => item.type === 'chunk')
  const byName = new Map(chunks.map(chunk => [chunk.fileName, chunk]))
  const graphs = {}
  for (const [name, roots] of Object.entries(entryPoints)) {
    const reachable = new Set()
    function visit(chunk) {
      if (reachable.has(chunk)) return
      reachable.add(chunk)
      // Stop at dynamic imports. The homepage explicitly loads HomePage.
      for (const file of chunk.imports) if (byName.has(file)) visit(byName.get(file))
    }
    for (const path of roots) {
      const entry = chunks.find(c => c.facadeModuleId?.replaceAll('\\', '/').endsWith(path))
      assert.ok(entry, 'missing entry ' + path)
      visit(entry)
    }
    const modules = [...reachable].flatMap(chunk => chunk.moduleIds)
      .map(id => id.replaceAll('\\', '/'))
      .filter(id => id.includes('/@lucide/vue/') || id.includes('/reka-ui/'))
      .sort()
    assert.ok(modules.some(id => id.includes('/@lucide/vue/')), name)
    assert.ok(modules.some(id => id.includes('/reka-ui/')), name)
    graphs[name] = {
      modules,
      files: reachable.size,
      gzip: [...reachable].reduce((size, chunk) => size + gzipSync(chunk.code).length, 0),
    }
  }
  return graphs
}

test('shell groups reduce home requests without importing icons or UI from another entry', async () => {
  const baseline = await initialGraphs(false)
  const grouped = await initialGraphs(true)
  for (const name of Object.keys(entryPoints)) {
    assert.deepEqual(grouped[name].modules, baseline[name].modules, name)
  }
  assert.ok(grouped.home.files < baseline.home.files, 'home should request fewer scripts')
  assert.ok(grouped.home.gzip <= baseline.home.gzip, 'home should not download more JavaScript')
})
