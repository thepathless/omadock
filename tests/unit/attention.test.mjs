// Tests for DockAttention.js: when a dock icon bounces, how high, and when it
// stops (the tile's attention state machine and its settings).
import { test } from "node:test"
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import vm from "node:vm"

const file = process.env.DOCKATTENTION || new URL("../../DockAttention.js", import.meta.url)
const M = vm.createContext({})
vm.runInContext(readFileSync(file, "utf8"), M)
const plain = (v) => JSON.parse(JSON.stringify(v))

// A shown dock with full motion and the default settings; override per case.
const ctx = (over) => Object.assign({ launching: false, urgent: true, launchBounce: true, oneShots: true, shown: true, attentionHop: "same" }, over)

// Defaults and the save/load round trip are owned by preset-transitions.test.mjs,
// through the real DockConfigLogic.
test("settings ignore case and reject unknown values", () => {
  assert.deepEqual(plain(M.readConfig({ urgentBounce: "Focus", notificationBounce: "once", attentionHop: "HIGH", attentionSeconds: 5, hiddenBounce: "Peek" })),
    { urgentBounce: "focus", notificationBounce: "once", attentionHop: "high", attentionSeconds: 5, hiddenBounce: "peek" })
  assert.deepEqual(plain(M.readConfig({ urgentBounce: "forever", notificationBounce: 3, attentionHop: true, attentionSeconds: "5", hiddenBounce: "reveal" })),
    { urgentBounce: "brief", notificationBounce: "brief", attentionHop: "same", attentionSeconds: 10, hiddenBounce: "wait" })
})

test("a brief bounce lasts whole seconds from 2 to 30", () => {
  const secs = (v) => M.readConfig({ attentionSeconds: v }).attentionSeconds
  assert.deepEqual([4.6, 1, 0, -3, 99, Infinity, NaN].map(secs), [5, 2, 2, 2, 30, 10, 10])
})

test("a window's urgency is not weakened by a later notification", () => {
  const byWindow = M.markUrgent({}, ["0xa", "app"], "window")
  const after = M.markUrgent(byWindow, ["0xa", "app", "0xb"], "notification")
  assert.deepEqual(plain(after), { "0xa": "window", app: "window", "0xb": "notification" })
  assert.deepEqual(plain(M.markUrgent(after, ["0xb"], "window")), { "0xa": "window", app: "window", "0xb": "window" })
})

test("marking urgency leaves the old map alone and skips empty keys", () => {
  const old = { app: "notification" }
  const next = M.markUrgent(old, ["", null, "0xc"], "window")
  assert.deepEqual(plain(old), { app: "notification" })
  assert.deepEqual(plain(next), { app: "notification", "0xc": "window" })
})

test("a tile's source is the strongest of its keys; a failed task counts as a window", () => {
  const map = { app: "notification", "0xa": "window", other: "window" }
  assert.equal(M.kindFor(map, ["app"], false), "notification")
  assert.equal(M.kindFor(map, ["app", "0xa"], false), "window")
  assert.equal(M.kindFor(map, ["mine"], false), "")
  assert.equal(M.kindFor(map, ["mine"], true), "window")
  // Entries written as plain true (before sources were recorded) are windows.
  assert.equal(M.kindFor({ app: true }, ["app"], false), "window")
})

test("an urgency event concerns a tile that has one of the keys it names", () => {
  assert.equal(M.concerns(["foot", "0x1"], ["0x1"]), true)
  assert.equal(M.concerns(["foot", "0x1"], ["0x2", "kitty"]), false)
  assert.equal(M.concerns(["", "foot"], [""]), false)
})

test("each source follows its own setting", () => {
  const s = { urgentBounce: "focus", notificationBounce: "once" }
  assert.equal(M.policyFor("window", s), "focus")
  assert.equal(M.policyFor("notification", s), "once")
  assert.equal(M.policyFor("", s), "off")
})

test("an event follows its own source's setting, not the tile's strongest mark", () => {
  const s = { urgentBounce: "once", notificationBounce: "off" }
  const map = { foot: "notification", "0x1": "window" }
  const keys = ["foot", "0x1"]
  const ask = (state, kinds, settings = s) => plain(M.requests(state, kinds, map, keys, false, settings))
  // A notification for an app whose window is still marked urgent: "off".
  assert.deepEqual(ask("rest", ["notification"]), { state: "rest", restartCalm: false, counts: false })
  // Nor, arriving while the window's "once" hop is in the air, is it a new
  // request: that hop lands and ends it.
  const mid = ask("once", ["notification"])
  assert.equal(mid.counts, false)
  assert.equal(M.landed(mid.state, "once", !mid.counts), "rest")
  // Nor does one restart a window's brief countdown.
  assert.equal(ask("brief", ["notification"], { urgentBounce: "brief", notificationBounce: "off" }).restartCalm, false)
})

test("requests arriving together all count, in order", () => {
  const map = { foot: "notification", "0x1": "window" }
  const keys = ["foot", "0x1"]
  const s = { urgentBounce: "focus", notificationBounce: "off" }
  assert.equal(M.requests("rest", ["window", "notification"], map, keys, false, s).state, "focus")
  assert.equal(M.requests("rest", ["notification", "window"], map, keys, false, s).state, "focus")
  // With no event named, the strongest mark; with one named, only events count.
  assert.equal(M.requests("rest", [""], map, keys, false, s).state, "focus")
  assert.equal(M.requests("rest", ["", "notification"], map, keys, false, s).state, "rest")
  assert.equal(M.requests("rest", [], { foot: "notification" }, ["foot"], false, { notificationBounce: "once" }).state, "once")
})

test("once: a single hop, then rest", () => {
  const r = M.request("rest", "once")
  assert.deepEqual(plain(r), { state: "once", restartCalm: false })
  assert.equal(M.view(r.state, ctx()).bounce, true)
  assert.equal(M.landed(r.state, "once"), "rest")
})

test("once arriving while a hop is in the air still gets its own hop", () => {
  // A launch hop was in the air (took off at rest) when the request came.
  assert.equal(M.landed("once", "rest"), "once")
  // The last "once" hop was in the air when a new request came.
  assert.equal(M.landed("once", "once", false), "once")
})

test("brief spends only shown time: hiding keeps what is left of it", () => {
  assert.equal(M.countdownMs({ attentionSeconds: 5 }), 5000)
  assert.equal(M.spend(5000, 1000, 4000), 2000)
  assert.equal(M.spend(2000, 0, 9000), 0)
})

test("brief: bounces until the countdown ends; a new request starts it over", () => {
  const r = M.request("rest", "brief")
  assert.deepEqual(plain(r), { state: "brief", restartCalm: true })
  assert.equal(M.view("brief", ctx()).countdown, true)
  assert.deepEqual(plain(M.request("brief", "brief")), { state: "brief", restartCalm: true })
  assert.equal(M.landed("brief", "brief"), "brief")
  assert.equal(M.calmed("brief"), "rest")
})

test("focus: keeps bouncing through landings and countdowns", () => {
  assert.equal(M.request("rest", "focus").state, "focus")
  assert.equal(M.landed("focus", "focus"), "focus")
  assert.equal(M.calmed("focus"), "focus")
  assert.equal(M.view("focus", ctx()).countdown, false)
  assert.equal(M.view("focus", ctx()).bounce, true)
})

test("a request never shortens one in progress, but can lengthen it", () => {
  assert.deepEqual(plain(M.request("focus", "once")), { state: "focus", restartCalm: false })
  assert.deepEqual(plain(M.request("focus", "brief")), { state: "focus", restartCalm: false })
  assert.deepEqual(plain(M.request("brief", "once")), { state: "brief", restartCalm: false })
  assert.deepEqual(plain(M.request("once", "brief")), { state: "brief", restartCalm: true })
  assert.deepEqual(plain(M.request("brief", "focus")), { state: "focus", restartCalm: false })
})

test("off: the icon stays marked but does not bounce", () => {
  assert.deepEqual(plain(M.request("rest", "off")), { state: "rest", restartCalm: false })
  assert.deepEqual(plain(M.view("rest", ctx())), { bounce: false, peek: false, peekable: false, alerting: false, hop: 1, pulse: false, countdown: false })
})

test("an autohidden dock holds the request until it is shown", () => {
  const hidden = M.view("once", ctx({ shown: false }))
  assert.equal(hidden.bounce, false)
  assert.equal(M.view("brief", ctx({ shown: false })).countdown, false)
})

test("a dock whose window a scratchpad hides counts as hidden", () => {
  assert.deepEqual(plain(M.view("brief", ctx({ surface: false }))),
    { bounce: false, peek: false, peekable: false, alerting: true, hop: 1, pulse: false, countdown: false })
  // Nor does it peek: the scratchpad covers the edge too.
  assert.equal(M.view("brief", ctx({ surface: false, shown: false, autohidden: true, hiddenBounce: "peek" })).peek, false)
})

test("without one-shot motion (Reduced, Off) nothing bounces, and a hop owed is dropped", () => {
  assert.equal(M.view("focus", ctx({ oneShots: false })).bounce, false)
  assert.equal(M.view("focus", ctx({ oneShots: false })).pulse, false)
  assert.equal(M.view("rest", ctx({ urgent: false, launching: true, oneShots: false })).bounce, false)
  // "once" cannot play, so it ends instead of replaying when motion returns.
  assert.equal(M.settle("once", false), "rest")
  assert.equal(M.settle("once", true), "once")
  assert.equal(M.settle("brief", false), "brief")
  assert.equal(M.settle("focus", false), "focus")
})

test("a launch bounces while the app starts; with launch bounce off it only pulses", () => {
  const on = M.view("rest", ctx({ urgent: false, launching: true }))
  assert.deepEqual(plain(on), { bounce: true, peek: false, peekable: false, alerting: false, hop: 1, pulse: true, countdown: false })
  const off = M.view("rest", ctx({ urgent: false, launching: true, launchBounce: false }))
  assert.deepEqual(plain(off), { bounce: false, peek: false, peekable: false, alerting: false, hop: 1, pulse: true, countdown: false })
})

test("a request whose urgency ended does not bounce", () => {
  assert.equal(M.view("focus", ctx({ urgent: false })).bounce, false)
})

test("the high hop is for attention only", () => {
  assert.equal(M.view("focus", ctx({ attentionHop: "high" })).hop, 1.75)
  assert.equal(M.view("rest", ctx({ urgent: false, launching: true, attentionHop: "high" })).hop, 1)
  // Attention during a launch takes the attention hop.
  assert.equal(M.view("focus", ctx({ launching: true, attentionHop: "high" })).hop, 1.75)
})

test("peek: attention shows over the edge of an autohidden dock, and its countdown runs", () => {
  const v = M.view("brief", ctx({ shown: false, autohidden: true, hiddenBounce: "peek" }))
  assert.deepEqual(plain(v), { bounce: true, peek: true, peekable: true, alerting: true, hop: 1, pulse: false, countdown: true })
  // Shown again, the tile bounces in the dock instead.
  assert.equal(M.view("brief", ctx({ shown: true, autohidden: false, hiddenBounce: "peek" })).peek, false)
})

test("peek: a hidden tile slot never peeks", () => {
  const hiddenSlot = { urgent: true, shown: false, autohidden: true, hiddenBounce: "peek", tileShown: false }
  assert.equal(M.view("brief", ctx(hiddenSlot)).peek, false)
  assert.equal(M.view("brief", ctx(hiddenSlot)).peekable, false)
  assert.equal(M.view("brief", ctx(hiddenSlot)).bounce, false)
  assert.equal(M.view("brief", ctx(hiddenSlot)).countdown, false)
  assert.equal(M.view("brief", ctx({ ...hiddenSlot, tileShown: true })).peek, true)
})

test("peek: a launch peeks too; with wait, a launch on a hidden dock does not bounce", () => {
  const launch = { urgent: false, launching: true, shown: false, autohidden: true }
  assert.deepEqual(plain(M.view("rest", ctx({ ...launch, hiddenBounce: "peek" }))),
    { bounce: true, peek: true, peekable: true, alerting: false, hop: 1, pulse: false, countdown: false })
  assert.equal(M.view("rest", ctx({ ...launch, hiddenBounce: "wait" })).bounce, false)
  assert.equal(M.view("rest", ctx({ ...launch, launchBounce: false, hiddenBounce: "peek" })).bounce, false)
})

test("a hop that took off as a peek can land as one while the edge still shows it", () => {
  // The app gained its window (no launch now), or the countdown ended: no
  // new peek, but the edge is still where the one in the air lands.
  const hidden = { urgent: false, launching: false, shown: false, autohidden: true, hiddenBounce: "peek" }
  const v = M.view("rest", ctx(hidden))
  assert.equal(v.peek, false)
  assert.equal(v.peekable, true)
  // Shown, or covered by a scratchpad: the edge no longer shows a peek.
  assert.equal(M.view("rest", ctx({ ...hidden, shown: true, autohidden: false })).peekable, false)
  assert.equal(M.view("rest", ctx({ ...hidden, surface: false })).peekable, false)
})

test("peek: never for a dock hidden for another reason, or without one-shot motion", () => {
  assert.equal(M.view("focus", ctx({ shown: false, autohidden: false, hiddenBounce: "peek" })).bounce, false)
  assert.equal(M.view("focus", ctx({ shown: false, autohidden: true, hiddenBounce: "peek", oneShots: false })).bounce, false)
  assert.equal(M.view("focus", ctx({ shown: false, autohidden: true, hiddenBounce: "wait" })).bounce, false)
})
