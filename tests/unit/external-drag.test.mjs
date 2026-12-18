import { test } from "node:test"
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"

// A drag from outside (a file, a link, a browser tab) sets externalDragOver
// when it enters a drop area, which keeps the dock in view, and only that
// area's exited or dropped clears it. Qt never sends exited to a DropArea that
// refused the drag on enter (containsDrag stays false), so a drag that entered
// over the apps, where the folder drop refuses, left the flag set for good and
// the dock stopped autohiding. A drop area that raises the flag on enter must
// therefore leave that enter accepted; refusing on moves is fine.
const base = new URL("../../", import.meta.url)
const files = ["Dock.qml", "components/DockRevealStrip.qml", "components/DockCard.qml"]

// The body of every `onEntered:` handler, braces matched.
function enteredHandlers(source) {
  const out = []
  for (const m of source.matchAll(/onEntered:\s*(?:function\s*\(\w*\)\s*)?/g)) {
    let i = m.index + m[0].length
    if (source[i] !== "{") {
      out.push(source.slice(i, source.indexOf("\n", i)))
      continue
    }
    let depth = 0
    const start = i
    for (; i < source.length; i++) {
      if (source[i] === "{") depth++
      else if (source[i] === "}" && --depth === 0) break
    }
    out.push(source.slice(start + 1, i))
  }
  return out
}

test("a drop area that raises externalDragOver keeps its enter accepted", () => {
  const refusing = []
  let raising = 0
  for (const file of files) {
    const source = readFileSync(new URL(file, base), "utf8")
    for (const body of enteredHandlers(source)) {
      if (!/externalDragOver\s*=\s*true/.test(body)) continue
      raising++
      // Where the handler may refuse: directly, or through track().
      const risk = Math.max(body.lastIndexOf("accepted = false"), body.lastIndexOf(".track("))
      const accept = body.lastIndexOf("accepted = true")
      if (risk >= 0 && accept < risk) refusing.push(`${file}: ${body.trim().split("\n")[0]}`)
    }
  }
  assert.ok(raising >= 2, "expected the reveal strip and the folder drop to raise externalDragOver")
  assert.deepEqual(refusing, [])
})
