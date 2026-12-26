import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { test } from 'node:test'
import yaml from 'js-yaml'

const load = path => yaml.load(readFileSync(new URL(path, import.meta.url), 'utf8'))

test('email change response schemas are exported by the controlled OpenAPI entry', () => {
  const root = load('../openapi.yaml')
  const schemas = load('../components/schemas.yaml')
  for (const name of ['SetUserEmailSuccess', 'SetUserEmailResponse']) {
    assert.ok(schemas[name], name)
    assert.deepEqual(root.components.schemas[name], {
      $ref: './components/schemas.yaml#/' + name,
    })
  }
})
