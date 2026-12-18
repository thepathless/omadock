// When a dock icon bounces, how high, and when it stops: the tile's attention
// state machine. Plain JS with no Qt globals, so the node tests run it in a vm
// context like DockMotion.js; components/DockAttention.qml runs the timer and
// the hop and feeds this module what happened.
//
// The model is the macOS Dock's. A launch bounces until the app has a window.
// An app that asks for attention is ignored while it is in front; otherwise
// a light request bounces once and a critical one until you switch to it.
// Each source of attention picks one of those, as a setting:
//
//   brief  bounce for a while (attentionSeconds of the dock being shown or peeking), then only
//          the indicator stays urgent-coloured (the default: an unattended
//          window must not keep the dock and the compositor redrawing)
//   once   one hop
//   focus  until the app is focused or the urgency ends
//   off    no bounce; the icon is still marked urgent
//
// While autohide keeps the dock hidden, attention waits for the dock to be
// shown ("wait", the default) or, as on macOS, the icon peeks over the screen
// edge as it bounces ("peek"). A launch peeks the same way.
//
// Sources: "window" (Hyprland's urgent event, a task that failed) and
// "notification" (an app's notification). urgentMap values carry the source,
// so a tile created later, or one urgent from both, still knows which policy
// applies; a window's request outranks a notification's.
//
// States, per tile (launching is not one: it is read from launchPending):
//
//   rest ──request(once)──▶ once ──landed──▶ rest    (or settled: no motion)
//   rest ──request(brief)─▶ brief ─calmed──▶ rest   (calm counts while shown)
//   rest ──request(focus)─▶ focus                   (until cleared)
//   any ───cleared─────────▶ rest                    (focused, closed, unmarked)
//
// A request never lowers the state (focus > brief > once); a new brief
// request restarts the brief countdown, the way a new urgent event always has.

var POLICIES = ["brief", "once", "focus", "off"]
var RANK = { rest: 0, off: 0, once: 1, brief: 2, focus: 3 }
var HOPS = ["same", "high"]
// How long "brief" bounces, in seconds of the dock being shown.
var SECONDS = { min: 2, max: 30, fallback: 10 }
var HIDDEN = ["wait", "peek"]
// How much higher an attention hop rises than a launch hop ("high").
var HIGH_HOP = 1.75

function normalizePolicy(v) {
  var s = String(v === undefined || v === null ? "" : v).toLowerCase()
  return POLICIES.indexOf(s) >= 0 ? s : "brief"
}

function normalizeSeconds(v) {
  var n = typeof v === "number" ? v : NaN
  return isFinite(n) ? Math.max(SECONDS.min, Math.min(SECONDS.max, Math.round(n))) : SECONDS.fallback
}

function normalizeHop(v) {
  var s = String(v === undefined || v === null ? "" : v).toLowerCase()
  return HOPS.indexOf(s) >= 0 ? s : "same"
}

function normalizeHidden(v) {
  var s = String(v === undefined || v === null ? "" : v).toLowerCase()
  return HIDDEN.indexOf(s) >= 0 ? s : "wait"
}

// The settings this module owns, read and written like DockLabels' label
// config: absent or unknown values fall back to the defaults.
function readConfig(parsed) {
  var p = parsed || {}
  return {
    urgentBounce: normalizePolicy(p.urgentBounce),
    notificationBounce: normalizePolicy(p.notificationBounce),
    attentionHop: normalizeHop(p.attentionHop),
    attentionSeconds: normalizeSeconds(p.attentionSeconds),
    hiddenBounce: normalizeHidden(p.hiddenBounce)
  }
}

function writeConfig(conf, src) {
  conf.urgentBounce = normalizePolicy(src.urgentBounce)
  conf.notificationBounce = normalizePolicy(src.notificationBounce)
  conf.attentionHop = normalizeHop(src.attentionHop)
  conf.attentionSeconds = normalizeSeconds(src.attentionSeconds)
  conf.hiddenBounce = normalizeHidden(src.hiddenBounce)
  return conf
}

// ------------------------------------------------------------ urgentMap
// Values are "window", "notification", or true (a writer that predates the
// source, counted as a window).

function kindRank(v) {
  if (v === "notification") return 1
  return v ? 2 : 0
}

// A copy of map with each key marked urgent from `kind`, keeping a stronger
// mark a key already has.
function markUrgent(map, keys, kind) {
  var next = {}
  var src = map || {}
  for (var k in src) next[k] = src[k]
  var list = keys || []
  for (var i = 0; i < list.length; i++) {
    var key = list[i]
    if (!key) continue
    if (kindRank(kind) > kindRank(next[key])) next[key] = kind
  }
  return next
}

// The strongest source among a tile's keys (its app id, its windows'
// addresses); a failed task counts as a window. "" when nothing is marked.
function kindFor(map, keys, taskFailed) {
  var best = taskFailed ? 2 : 0
  var src = map || {}
  var list = keys || []
  for (var i = 0; i < list.length; i++) {
    var key = list[i]
    if (key && kindRank(src[key]) > best) best = kindRank(src[key])
  }
  return best === 2 ? "window" : (best === 1 ? "notification" : "")
}

// The source a request follows: the event's own ("window" | "notification"),
// or, for a tile that turned urgent or was created without one, the
// strongest it is marked for. An event never borrows another source's
// policy: a notification set to "off" must not restart a window's bounce.
function sourceOf(eventKind, map, keys, taskFailed) {
  if (eventKind === "window" || eventKind === "notification") return eventKind
  return kindFor(map, keys, taskFailed)
}

function policyFor(kind, settings) {
  var s = settings || {}
  if (kind === "window") return normalizePolicy(s.urgentBounce)
  if (kind === "notification") return normalizePolicy(s.notificationBounce)
  return "off"
}

// ------------------------------------------------------------ transitions

// The requests that arrived together, one per event, folded in order: each
// names its source ("window" | "notification"), or "" for none (a tile that
// turned urgent or was created), which counts only when no event names one.
// counts: one of them asks for a hop (one set to "off" does not), so a hop
// in the air does not take it for a new request when it lands.
function requests(state, kinds, map, keys, taskFailed, settings) {
  var named = []
  var list = kinds || []
  for (var i = 0; i < list.length; i++) if (list[i]) named.push(list[i])
  if (!named.length) named = [""]
  var cur = state || "rest"
  var restartCalm = false
  var counts = false
  for (var j = 0; j < named.length; j++) {
    var policy = policyFor(sourceOf(named[j], map, keys, taskFailed), settings)
    var next = request(cur, policy)
    cur = next.state
    if (next.restartCalm) restartCalm = true
    if (normalizePolicy(policy) !== "off") counts = true
  }
  return { state: cur, restartCalm: restartCalm, counts: counts }
}

// A new request with `policy`. restartCalm: the brief countdown starts over.
function request(state, policy) {
  var p = normalizePolicy(policy)
  var cur = state || "rest"
  if (p === "off") return { state: cur, restartCalm: false }
  if (RANK[p] > RANK[cur]) return { state: p, restartCalm: p === "brief" }
  return { state: cur, restartCalm: cur === "brief" && p === "brief" }
}

// A hop came back down. It ends a "once" request only if it left the ground
// for that request: `tookOffIn` is the state at take-off and `sameRequest`
// says no request arrived since, so a "once" arriving mid-hop (during a launch
// bounce, or a new event while the last hop is in the air) gets a hop of its
// own. A hop that lands after the dock hid was still played, so an autohiding
// dock does not replay it on the next reveal.
function landed(state, tookOffIn, sameRequest) {
  var cur = state || "rest"
  return cur === "once" && tookOffIn === "once" && sameRequest !== false ? "rest" : cur
}

// The brief countdown, in ms: it spends only time the dock is shown (or
// peeking over the edge of a hidden dock), so hiding and revealing the dock
// does not start it over.
function countdownMs(settings) {
  return normalizeSeconds((settings || {}).attentionSeconds) * 1000
}

// What is left of a countdown of `leftMs` that ran from `startedAt` to `now`.
function spend(leftMs, startedAt, now) {
  return Math.max(0, leftMs - Math.max(0, now - startedAt))
}

// Whether an urgency event naming `eventKeys` concerns a tile with `keys`.
function concerns(keys, eventKeys) {
  var names = eventKeys || []
  var list = keys || []
  for (var i = 0; i < list.length; i++)
    if (list[i] && names.indexOf(list[i]) >= 0) return true
  return false
}

// The brief countdown ran out.
function calmed(state) {
  return state === "brief" ? "rest" : (state || "rest")
}

// A "once" request that can never hop (Reduced or Off motion) is over: it
// must not stay pending, pulsing, and play later when motion comes back. A
// request held only because the dock is hidden stays (it hops when shown).
function settle(state, oneShots) {
  var cur = state || "rest"
  return cur === "once" && !oneShots ? "rest" : cur
}

// ------------------------------------------------------------ what shows
// ctx: launching, urgent (the tile is marked urgent and not in front),
// launchBounce (setting), oneShots (motion plan), shown (the dock is showing),
// surface (its window is on screen: false while a scratchpad hides it),
// autohidden (hidden by autohide, not yielded or turned off),
// tileShown (its slot is not hidden by fit overflow/leaving; default true),
// attentionHop and hiddenBounce (settings).
//
//   bounce     the tile hops now
//   peek       ... and its icon shows over the edge of the hidden dock
//   peekable   a peek can show here (a hop that took off as one lands there)
//   alerting   the hop is for attention (it pauses longer between hops)
//   hop        height of the hop, as a multiple of the launch hop
//   pulse      the indicator breathes (a launch or attention, on screen)
//   countdown  the brief countdown is running
function view(state, ctx) {
  var c = ctx || {}
  var alerting = !!c.urgent && (state === "once" || state === "brief" || state === "focus")
  var launch = !!c.launching && !!c.launchBounce
  var surface = c.surface !== false
  var shown = !!c.shown && surface
  // Where a peek can show: the edge of a dock autohide keeps hidden.
  var peekable = c.tileShown !== false && !c.shown && surface && !!c.autohidden && normalizeHidden(c.hiddenBounce) === "peek"
  // A launch peeks too, as an opening app rises from a hidden macOS Dock.
  var peek = !!c.oneShots && (alerting || launch) && peekable
  return {
    bounce: (!!c.oneShots && shown && (alerting || launch)) || peek,
    peek: peek,
    peekable: peekable,
    alerting: alerting,
    hop: alerting && normalizeHop(c.attentionHop) === "high" ? HIGH_HOP : 1,
    pulse: !!c.oneShots && shown && (!!c.launching || alerting),
    countdown: state === "brief" && alerting && (shown || peek)
  }
}
