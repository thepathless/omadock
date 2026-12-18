// Tests for DockLaunch.js: which tile a launch from outside the dock bounces.
import { test } from "node:test"
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import vm from "node:vm"

const file = process.env.DOCKLAUNCH || new URL("../../DockLaunch.js", import.meta.url)
const M = vm.createContext({})
vm.runInContext(readFileSync(file, "utf8"), M)

const pin = (id) => ({ id, appId: id, pinned: true, windows: 0 })
const running = (id) => ({ id, appId: id, pinned: false, windows: 1 })

test("only \"anywhere\" widens launch bouncing; everything else is the dock's own", () => {
  assert.equal(M.normalizeFrom("Anywhere"), "anywhere")
  for (const v of [undefined, null, "", "dock", "everywhere", true]) assert.equal(M.normalizeFrom(v), "dock")
})

test("a launch lands on the tile named by its desktop id, case and .desktop aside", () => {
  const entries = [pin("foot"), pin("google-chrome")]
  assert.equal(M.launchTarget(entries, "google-chrome").id, "google-chrome")
  assert.equal(M.launchTarget(entries, "Foot.desktop").id, "foot")
})

test("an app already running does not bounce when opened again", () => {
  // An Open With that reuses its window: marked as starting, its windows'
  // alerts would be held back until the launch timed out.
  assert.equal(M.launchTarget([running("foot")], "foot"), null)
  assert.equal(M.launchTarget([{ ...pin("foot"), windows: 2 }], "foot.desktop"), null)
})

test("a launch never lands on a merely similar app", () => {
  // LibreOffice's apps share words; Calc starting must not mark Writer, or
  // a bare "libreoffice" tile, as starting.
  assert.equal(M.launchTarget([pin("libreoffice"), pin("libreoffice-writer")], "libreoffice-calc"), null)
  assert.equal(M.launchTarget([pin("org.gnome.Calculator")], "gnome-calculator"), null)
})

test("a launch of an app the dock does not show bounces nothing", () => {
  assert.equal(M.launchTarget([pin("foot")], "org.gnome.Calculator"), null)
  assert.equal(M.launchTarget([pin("foot")], ""), null)
  assert.equal(M.launchTarget(null, "foot"), null)
})

test("only well-formed watcher lines are launches", () => {
  assert.deepEqual(JSON.parse(JSON.stringify(M.parseLaunch('{"id":"foot"}'))), { id: "foot" })
  for (const l of ["", "nope", '{"id":3}', '{"id":""}', `{"id":"${"x".repeat(300)}"}`]) assert.equal(M.parseLaunch(l), null)
})

// A dock as DockLaunchWatch sees one.
const dock = (over) => ({ launchBounce: true, launchBounceFrom: "anywhere", pinnedSection: [pin("foot")],
  runningSection: [], launchPending: {}, ...over })

test("the watcher is wanted while any dock bounces launches from anywhere", () => {
  assert.equal(M.wanted([dock({ launchBounceFrom: "dock" }), dock()]), true)
  assert.equal(M.wanted([dock({ launchBounceFrom: "dock" }), dock({ launchBounce: false })]), false)
  assert.equal(M.wanted(null), false)
})

test("a launch from outside marks each listening dock's tile, unless it is already starting", () => {
  const ids = (marks) => Array.from(marks, (e) => (e ? e.id : null))
  assert.deepEqual(ids(M.marks([dock(), dock()], "foot.desktop", "")), ["foot", "foot"])
  // The dock's own launch: GIO reports it too, and it is marked already.
  assert.deepEqual(ids(M.marks([dock({ launchPending: { foot: { deadline: 1 } } })], "foot", "")), [null])
  assert.deepEqual(ids(M.marks([dock({ launchBounceFrom: "dock" }), dock({ launchBounce: false })], "foot", "")), [null, null])
})

test("with per-monitor apps, an app running on one monitor is running on all", () => {
  // Monitor A's dock has its window; B's sees none, yet it must not bounce.
  const a = dock({ filterByMonitor: true, forcedScreenName: "A", pinnedSection: [running("foot")] })
  const b = dock({ filterByMonitor: true, forcedScreenName: "B" })
  assert.deepEqual(Array.from(M.marks([a, b], "foot", "B")), [null, null])
  // Not running anywhere: only the focused monitor's dock, where it opens.
  const a2 = dock({ filterByMonitor: true, forcedScreenName: "A" })
  assert.deepEqual(Array.from(M.marks([a2, b], "foot", "B"), (e) => (e ? e.id : null)), [null, "foot"])
  // Docks that show every monitor's apps all mark.
  assert.deepEqual(Array.from(M.marks([dock(), dock()], "foot", "B"), (e) => (e ? e.id : null)), ["foot", "foot"])
})

test("the watcher process: stops when unwanted, retries only an exit it did not ask for", () => {
  const run = (events, from = "off") => events.reduce((s, e) => M.watchStep(s, e), from)
  assert.equal(run(["want"]), "running")
  // An exit while wanted (a bus restart) backs off, then runs again.
  assert.equal(run(["want", "exited"]), "backoff")
  assert.equal(run(["want", "exited", "retry"]), "running")
  // Stopped on purpose: the exit that follows is no reason to retry.
  assert.equal(run(["want", "unwant", "exited"]), "off")
  // Unwanted during the backoff: the retry is dropped.
  assert.equal(run(["want", "exited", "unwant"]), "off")
  assert.equal(run(["want", "exited", "unwant", "retry"]), "off")
  // Off and on again before the old process has exited: the new one starts
  // once it has, and the old exit is not taken for a crash.
  assert.equal(run(["want", "unwant", "want"]), "restart")
  assert.equal(run(["want", "unwant", "want", "exited"]), "running")
  assert.equal(run(["want", "unwant", "want", "unwant", "exited"]), "off")
  assert.equal(M.watchStep("nonsense", "exited"), "off")
})

test("the launch watcher backs off after quick exits instead of waking every 5 s", () => {
  const qml = readFileSync(new URL("../../components/DockLaunchWatch.qml", import.meta.url), "utf8")
  assert.match(qml, /watch\.retries = Math\.min\(6, watch\.retries \+ 1\)/)
  assert.match(qml, /Math\.min\(60000, 5000 \* Math\.pow\(2, Math\.max\(0, watch\.retries - 1\)\)\)/)
})
