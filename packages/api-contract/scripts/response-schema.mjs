import Ajv2020 from "@redocly/ajv/dist/2020.js";

// Keep the bundle's pointer namespace available at the schema root. Ajv
// follows a recursive $ref only where an actual fixture has another child.
// Expanding every all/any branch in advance would allocate a binary tree
// before reading even the first leaf, and a depth cap would skip validation.
export function responseCompiler(components) {
  const ajv = new Ajv2020({ strict: false, allErrors: true, logger: false, inlineRefs: false });
  const validators = new Map();
  return (schema) => {
    const key = JSON.stringify(schema);
    if (!validators.has(key)) {
      validators.set(key, ajv.compile(typeof schema === "boolean" ? schema : { components, ...schema }));
    }
    return validators.get(key);
  };
}
