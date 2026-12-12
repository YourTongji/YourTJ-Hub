#!/usr/bin/env node
// Validate every external example fixture referenced from paths/ against the
// bundled OpenAPI response schema (issue #291: wiki-home-success.json carried
// editorId: 0 / editorName: "" which violated the WikiRecentPage editorId
// minimum:1 — the contract CI previously never validated fixtures against
// response schemas, so the drift went unnoticed).
//
// Runs after `pnpm run bundle`; consumes .tmp/openapi.bundle.yaml (gitignored),
// which inlines externalValue examples into `examples.<name>.value`.
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { dirname, join } from "node:path";
import yaml from "js-yaml";
import { responseCompiler } from "./response-schema.mjs";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const bundlePath = join(root, ".tmp", "openapi.bundle.yaml");

const doc = yaml.load(readFileSync(bundlePath, "utf8"), { schema: yaml.CORE_SCHEMA });

const compile = responseCompiler(doc.components);
let checked = 0;
let failed = 0;
const failures = [];

for (const [pathKey, pathItem] of Object.entries(doc.paths ?? {})) {
  for (const method of ["get", "post", "put", "patch", "delete"]) {
    const operation = pathItem?.[method];
    if (!operation) continue;
    for (const [status, response] of Object.entries(operation.responses ?? {})) {
      const content = response?.content?.["application/json"];
      const schema = content?.schema;
      if (!schema || !content?.examples) continue;
      for (const [exampleName, example] of Object.entries(content.examples)) {
        if (example.value === undefined) continue;
        checked++;
        let validate;
        try {
          validate = compile(schema);
        } catch (err) {
          failed++;
          failures.push(`${operation.operationId ?? `${method.toUpperCase()} ${pathKey}`} ${status} example "${exampleName}": schema compile failed: ${err.message}`);
          continue;
        }
        if (!validate(example.value)) {
          failed++;
          const detail = validate.errors
            .slice(0, 5)
            .map((e) => `${e.instancePath || "/"} ${e.message}`)
            .join("; ");
          failures.push(`${operation.operationId ?? `${method.toUpperCase()} ${pathKey}`} ${status} example "${exampleName}": ${detail}`);
        }
      }
    }
  }
}

if (failed > 0) {
  console.error(`[check-fixtures] ${failed} of ${checked} external fixtures violate their response schema:`);
  for (const f of failures) console.error(`  - ${f}`);
  console.error(`Run \`pnpm run bundle\` after editing fixtures or schemas, then re-run this check.`);
  process.exit(1);
}
console.log(`[check-fixtures] OK: ${checked} external fixtures validated against bundled response schemas.`);
