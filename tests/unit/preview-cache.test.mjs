import { test } from "node:test"
import assert from "node:assert/strict"
import { readFileSync, readdirSync } from "node:fs"

const read = (path) => readFileSync(new URL(`../../${path}`, import.meta.url), "utf8")

test("tooltip handoff uses the shared claim epoch, not just the alive count", () => {
  const life = read("components/TooltipLife.qml")
  const dock = read("Dock.qml")
  assert.match(life, /onTooltipClaimsChanged/)
  assert.match(life, /tooltipClaims\+\+/)
  assert.match(life, /readonly property bool otherAlive/)
  assert.doesNotMatch(life, /_seenAlive/)
  assert.match(dock, /property int tooltipClaims: 0/)
})

test("preview stills are bounded, revision-bound and cancelled when hover ends", () => {
  const thumbs = read("components/thumbs/Thumbs.qml")
  const stack = read("components/WindowCardStack.qml")
  const warm = read("components/ThumbWarm.qml")
  const max = Number(thumbs.match(/readonly property int max: (\d+)/)?.[1])
  assert.ok(max > 0 && max <= 16, `Thumbs.max should stay bounded, got ${max}`)
  assert.match(thumbs, /thumbs\.revision\+\+/)
  assert.match(stack, /if \(Thumbs\.revision < 0\) return null/)
  assert.match(warm, /onActiveChanged: if \(warm\.active\) warm\.fill\(\); else warm\.cancel\(\)/)
  assert.match(warm, /Thumbs\.fresh\(candidate, warm\.freshMs\)/)
  assert.match(warm, /model\.grouped \|\| \[\]\)/)
  assert.match(warm, /guard\.stop\(\); keep\.restart\(\)/)
  assert.match(warm, /finishGuard\.restart\(\)/)
})

// Qt 6.12 parents a pending grab to the grabbed item, so grabbing an item that
// a preview owns crashes the shell when the preview closes mid-grab.
test("stills are grabbed only from stages the Thumbs singleton owns", () => {
  const dirs = ["", "components/", "components/logic/", "components/settings/", "components/strings/", "components/thumbs/"]
  const callers = dirs.flatMap((dir) => readdirSync(new URL(`../../${dir}`, import.meta.url))
    .filter((name) => name.endsWith(".qml"))
    .map((name) => dir + name)
    .filter((path) => /\.grabToImage\(function/.test(read(path))))
  assert.deepEqual(callers, ["components/thumbs/Thumbs.qml"])

  const thumbs = read("components/thumbs/Thumbs.qml")
  assert.match(thumbs, /_stage\.createObject\(thumbs\._attic\)/)
  assert.match(thumbs, /stage\.grabToImage\(/)
  for (const path of ["components/WindowCardStack.qml", "components/ThumbWarm.qml"]) {
    const src = read(path)
    assert.match(src, /sourceComponent: StillFrame \{/)
    assert.match(src, /parent: shot\.stage/)
  }
})
