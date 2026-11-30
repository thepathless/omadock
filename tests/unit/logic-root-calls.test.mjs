import { test } from "node:test"
import assert from "node:assert/strict"
import { readFileSync, readdirSync } from "node:fs"

// The logic modules receive the dock as `root` and call its functions by
// name. Unit tests hand them a mock root, so a call to a function the real
// Dock.qml never defines passes every test and throws only in the shell
// ("Property 'raiseFocused' of object Dock_QMLTYPE is not a function", the
// focused single-window click in minimize off, v4.15.2). Every `root.name(`
// a logic module makes must therefore name a function, property or id of
// Dock.qml.
const base = new URL("../../", import.meta.url)
const dock = readFileSync(new URL("Dock.qml", base), "utf8")
const defined = new Set([
  ...dock.matchAll(/\bfunction\s+(\w+)\s*\(/g),
  ...dock.matchAll(/\bproperty\s+[\w<>]+\s+(\w+)/g),
  ...dock.matchAll(/\bid:\s*(\w+)/g),
].map((m) => m[1]))

test("every root call in the logic modules resolves on Dock.qml", () => {
  const dir = new URL("components/logic/", base)
  const missing = []
  for (const file of readdirSync(dir).filter((f) => f.endsWith(".qml"))) {
    const source = readFileSync(new URL(file, dir), "utf8")
    for (const [, name] of source.matchAll(/\broot\.(\w+)\s*\(/g))
      if (!defined.has(name)) missing.push(`${file}: root.${name}()`)
  }
  assert.deepEqual([...new Set(missing)], [])
})
