// Launches the dock did not start itself (launchBounceFrom: "anywhere"): an
// app opened from Omarchy's launcher, an Open With, anything that launches a
// desktop entry through GIO. scripts/launch-watch.py reports each one's
// desktop id; this finds the tile it belongs to, so the dock can bounce it as
// it does for its own launches. Plain JS with no Qt globals, so the node
// tests run it in a vm context. Launches that bypass GIO (uwsm-app given a
// command, as Omarchy's launch keybindings do) are not seen.
//
// GIO sends the signal as it spawns the app, before the app's window; one
// that comes late, once the window is open, marks nothing.

function normalizeFrom(v) {
  return String(v === undefined || v === null ? "" : v).toLowerCase() === "anywhere" ? "anywhere" : "dock"
}

function plainId(id) {
  return String(id === undefined || id === null ? "" : id).replace(/\.desktop$/i, "").toLowerCase()
}

// The entry a launched desktop id belongs to, or null: the tile named by the
// desktop id, and only while its app has no window. As on macOS, an app
// already running does not bounce when it is opened again (an Open With
// that reuses its window, a second window): marking it as starting would
// also hold back its windows' own alerts until the launch timed out.
// Nothing looser than the exact id: a near match would do the same to
// another app.
function launchTarget(entries, desktopId) {
  var want = plainId(desktopId)
  var list = entries || []
  if (!want) return null
  for (var i = 0; i < list.length; i++)
    if (list[i] && plainId(list[i].id) === want) return list[i].windows > 0 ? null : list[i]
  return null
}

// Whether a dock bounces launches from outside it.
function listens(dock) {
  return !!dock && !!dock.launchBounce && normalizeFrom(dock.launchBounceFrom) === "anywhere"
}

// Whether any dock wants the watcher running.
function wanted(docks) {
  var list = docks || []
  for (var i = 0; i < list.length; i++) if (listens(list[i])) return true
  return false
}

// What each dock marks as starting for a launch from outside: an array with
// one entry or null per dock. Nothing when the app has a window on any dock:
// with per-monitor apps a dock sees only its monitor's windows, and an app
// running on another one is still running. A dock that shows only its
// monitor's apps marks only on the focused monitor (`focused`, its name),
// where the new window opens. A dock that does not listen marks nothing, nor
// one whose tile is already starting (the dock's own launches are marked
// already; GIO reports them too). Each dock holds launchBounce,
// launchBounceFrom, pinnedSection, runningSection, launchPending,
// filterByMonitor and forcedScreenName (its monitor when it filters).
function marks(docks, desktopId, focused) {
  var list = docks || []
  var want = plainId(desktopId)
  var out = []
  for (var i = 0; i < list.length; i++) {
    var d = list[i] || {}
    var entries = (d.pinnedSection || []).concat(d.runningSection || [])
    for (var j = 0; j < entries.length; j++)
      if (entries[j] && plainId(entries[j].id) === want && entries[j].windows > 0) return list.map(function() { return null })
  }
  for (var k = 0; k < list.length; k++) {
    var dock = list[k]
    var entry = null
    if (listens(dock) && (!dock.filterByMonitor || String(dock.forcedScreenName || "") === String(focused || "")))
      entry = launchTarget((dock.pinnedSection || []).concat(dock.runningSection || []), desktopId)
    out.push(entry && !(dock.launchPending && dock.launchPending[entry.appId]) ? entry : null)
  }
  return out
}

// The watcher process, as a state machine (one per dock host):
//   off       not wanted, nothing running
//   running   wanted, the process runs
//   stopping  no longer wanted, the process has not exited yet
//   restart   stopping, but wanted again: start once the old one has exited
//   backoff   the process ended on its own while wanted; retry shortly
// Events: "want", "unwant", "exited" (the process ended), "retry" (the
// backoff timer fired). Anything else leaves the state as it is; an unknown
// state counts as off.
var WATCH_STEPS = {
  off:      { want: "running" },
  running:  { unwant: "stopping", exited: "backoff" },
  stopping: { want: "restart", exited: "off" },
  restart:  { unwant: "stopping", exited: "running" },
  backoff:  { unwant: "off", retry: "running" }
}

function watchStep(state, event) {
  var from = WATCH_STEPS[state] ? state : "off"
  return WATCH_STEPS[from][event] || from
}

// One line from launch-watch.py: {"id": "<desktop id>"}; null when it is not one.
function parseLaunch(line) {
  try {
    var o = JSON.parse(String(line))
    var id = o && typeof o.id === "string" ? o.id : ""
    return id && id.length <= 255 ? { id: id } : null
  } catch (e) {
    return null
  }
}
