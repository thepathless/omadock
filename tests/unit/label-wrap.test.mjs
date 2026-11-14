// A tooltip's name (and the status / media line under it) must wrap inside the
// plate, not stretch it: the plate keeps the window preview's width and grows
// in height only. DockLabels.wrapText owns the break rule; the tooltip texts
// draw exactly those lines (explicit newlines, no elide).
//
// The defect this pins, from a screenshot of the live dock: a 116-character
// media title drew as one line, so the plate took its single-line width, ran
// past the popup surface and was cut, with the text outside the rounded body.
// The assertions below fail against that tree (there is no TooltipText and no
// wrapText) and pass once the rule and its two callers exist.
import { test } from "node:test"
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import vm from "node:vm"

const file = process.env.DOCKLABELS || new URL("../../DockLabels.js", import.meta.url)
const L = vm.createContext({})
vm.runInContext(readFileSync(file, "utf8"), L)

const read = (rel) => readFileSync(new URL("../../" + rel, import.meta.url), "utf8")
// 7 px per character, like a monospace caption.
const chars = (s) => Array.from(s).length
const measure = (s) => chars(s) * 7

const MEDIA = "All Trending Songs Vol. 3 | Alfaaz, Arz Kithi Hai, Mann Mera, Jo Tum Mere Ho | Viral Hindi Songs — The Prince"

test("wrapText keeps a short name on one line, unchanged", () => {
  const r = L.wrapText("Helium Browser", 140, measure)
  assert.deepEqual(Array.from(r.lines), ["Helium Browser"])
  assert.equal(r.text, "Helium Browser")
  assert.equal(r.width, chars("Helium Browser") * 7)
})

test("wrapText breaks a long name into as many lines as it needs", () => {
  // 140 px at 7 px/char holds 20 characters a line; this title packs into 6.
  const r = L.wrapText(MEDIA, 140, measure)
  assert.equal(r.lines.length, 6)
  assert.equal(r.lines[0], "All Trending Songs")
  assert.equal(r.lines[5], "— The Prince")
  for (const line of r.lines) assert.ok(measure(line) <= 140, `line wider than the plate: ${line}`)
  assert.equal(r.text, r.lines.join("\n"))
  // Nothing is dropped and no ellipsis is invented to hide the name.
  assert.equal(r.text.replace(/\n/g, " "), MEDIA)
  assert.ok(!r.text.includes("…"))
  assert.equal(r.width, Math.max(...r.lines.map(measure)))
})

test("wrapText breaks a single word wider than the line inside itself", () => {
  const word = "Supercalifragilisticexpialidocious".repeat(3)
  const r = L.wrapText(word, 140, measure)
  assert.ok(r.lines.length > 1, "one overlong word still wraps")
  for (const line of r.lines) assert.ok(measure(line) <= 140)
  assert.equal(r.lines.join(""), word, "no character is lost")
  assert.ok(!r.text.includes("…"))
})

test("wrapText leaves nothing behind for empty text", () => {
  for (const v of ["", "   ", null, undefined]) {
    const r = L.wrapText(v, 140, measure)
    assert.deepEqual(Array.from(r.lines), [])
    assert.equal(r.text, "")
    assert.equal(r.width, 0)
  }
})

test("wrapText packs greedily: a two-line name is not spread over three", () => {
  // "abcdefghij klmnopqrst" is 21 > 20; each half fits.
  const r = L.wrapText("abcdefghij klmnopqrst", 140, measure)
  assert.deepEqual(Array.from(r.lines), ["abcdefghij", "klmnopqrst"])
})

test("the caption width and the preview width are one number", () => {
  assert.equal(L.tooltipCaptionWidth((n) => n), 240)
  assert.equal(L.tooltipCaptionWidth((n) => Math.round(n * 1.33)), 319)
})

test("TooltipText draws the rule's lines, not a second wrap", () => {
  const t = read("components/TooltipText.qml")
  assert.match(t, /DockLabels\.wrapText\(/, "the renderer reads the rule")
  assert.match(t, /wrapMode: Text\.NoWrap/, "explicit newlines are drawn as they are")
  assert.match(t, /width: Math\.max\(1, Math\.ceil\(caption\.block\.width\) \+ 1\)/,
    "the block's width is the widest line the rule measured")
  assert.match(t, /text: caption\.block\.text/)
})

test("both tooltips' captions are bounded by the rule", () => {
  const item = read("components/DockItem.qml")
  assert.match(item, /TooltipText \{\s*\n\s*fullText: item\.tooltipText/,
    "the app name in the tooltip is a wrapping caption")
  assert.match(item, /TooltipText \{\s*\n\s*fullText: DockTasks\.chipLabel/,
    "the status / media line is a wrapping caption")
  assert.match(item, /maxWidth: DockLabels\.tooltipCaptionWidth\(Style\.space\) - /,
    "the media line keeps room for its status dot inside the same width")
  assert.doesNotMatch(item, /DockTasks\.chipLabel[\s\S]{0,240}elide: Text\.ElideRight/,
    "the media line no longer hides its tail behind an ellipsis")

  assert.match(item, /TooltipText \{\s*\n\s*visible: cardStack\.wanted\s*\n\s*fullText: \(cardStack\.wanted && root\) \? root\.windowRowLabel/,
    "the window title under the preview is a wrapping caption too")
  assert.doesNotMatch(item, /windowRowLabel[\s\S]{0,260}elide: Text\.ElideRight/,
    "the window title is no longer cut with an ellipsis")

  const hover = read("components/HoverTooltip.qml")
  assert.match(hover, /TooltipText \{\s*\n\s*id: bubbleLabel\s*\n\s*fullText: bubble\.text/,
    "the folder / group bubble wraps its name too")
  assert.match(hover, /maxWidth: DockLabels\.tooltipCaptionWidth\(Style\.space\)/)
  assert.match(hover, /TooltipText \{\s*\n\s*visible: cardStack\.wanted\s*\n\s*fullText: \(cardStack\.wanted && bubble\.dockRoot\) \? bubble\.dockRoot\.windowRowLabel/,
    "the bubble's window title wraps too")
  assert.doesNotMatch(hover, /windowRowLabel[\s\S]{0,260}elide: Text\.ElideRight/,
    "the bubble's window title is no longer cut with an ellipsis")
})

test("the preview the captions sit above takes the same width", () => {
  assert.match(read("components/WindowCardStack.qml"),
    /frameWidth: DockLabels\.tooltipCaptionWidth\(Style\.space\)/,
    "the caption block and the preview it sits above cannot disagree")
})
