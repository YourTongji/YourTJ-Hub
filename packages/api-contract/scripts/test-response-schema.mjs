import assert from "node:assert/strict";
import { test } from "node:test";
import { responseCompiler } from "./response-schema.mjs";

test("branching references validate the actual finite value including deep invalid leaves", () => {
  const node = { $ref: "#/components/schemas/Node" };
  const group = (key) => ({
    type: "object", required: [key], additionalProperties: false,
    properties: { [key]: { type: "array", items: node } },
  });
  const compile = responseCompiler({
    schemas: { Node: { oneOf: [{ type: "integer" }, group("all"), group("any")] } },
  });
  const validate = compile(node);
  const nested = (leaf) => Array.from({ length: 60 }).reduce(
    (value, _, i) => ({ [i % 2 ? "all" : "any"]: [value] }), leaf,
  );
  assert.equal(validate(nested(1)), true);
  assert.equal(validate(nested("invalid")), false);
  assert.equal(validate({ any: [1, { all: [2, false] }] }), false);
  assert.equal(compile({ ...node }), validate);
  assert.throws(() => compile({ $ref: "#/components/schemas/Missing" }));
});
