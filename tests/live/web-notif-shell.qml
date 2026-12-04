// Body for tests/live/web-notif.sh (probe.sh's PROBE_BODY hook): the real dock,
// plus a reader for the notification paths it takes from its own snapshot.
//
// The two paths under test live in components/logic/DockNotifLogic.qml: the
// badge count (processNotifRowSticky -> DockModel.notificationCounts) and the
// urgency bounce (handleNotificationReceived -> DockModel.findNotificationTargets).
// Both route through findNotificationTargets, whose WebApp-priority branch
// returns the web app and nothing else, so a site popup must land on the PWA
// tile and never on the browser that hosts it.
//
// Nothing here decides that: the suite writes a `live.json` popup file into the
// probe's own HOME and the dock's real watcher (scripts/notification-popups.py,
// run through a Process in Dock.qml) delivers the rows; `pin` uses the dock's
// own togglePin, exactly as a right-click on the tile does; `route` calls the
// dock's own two entry points on the rows the dock is holding and reports the
// badge map and urgency keys they produced.
//
// `route` reads its answer in the same turn it asks, on purpose: pruneWindowState
// drops a badge for an app with no window, and these synthetic entries never
// have one, so a count read a moment later would be gone for a reason that is
// not the routing decision under test. It also clears the seen-key store first,
// which is what keeps a re-emitted snapshot from counting twice — without that,
// the second phase could only ever add the row it had not seen yet.

  Od.DockHost { id: host }

  function dock() {
    var list = host.orderedDocks ? host.orderedDocks() : []
    return list.length > 0 ? list[0] : null
  }

  // What the dock's app list knows about one id (the desktop entry it resolved,
  // if any). Proves the suite's synthetic entries really are the ones it reads.
  function entryReport(d, id) {
    var rows = d.appRows || []
    for (var i = 0; i < rows.length; i++) {
      var e = (rows[i] && rows[i].entry) ? rows[i].entry : rows[i]
      if (!e) continue
      if (String(e.id) === id)
        return { id: String(e.id), name: String(e.name || ""),
                 startup: String(e.startupClass || ""), known: true }
    }
    return { id: id, known: false }
  }

  // Every row the dock would file a notification under, with the id it files
  // against: the suite picks its own two by the names it gave them.
  function notifRows(d) {
    var out = []
    var list = d.notifEntries || []
    for (var i = 0; i < list.length; i++) {
      var e = list[i] || {}
      out.push({ id: String(e.id || ""), appId: String(e.appId || ""),
                 name: String(e.name || ""), running: e.running === true })
    }
    return out
  }

  // The snapshot rows exactly as the watcher's stdout handler stored them.
  function rowsReport(d) {
    var out = []
    var list = d.notificationPopupRows || []
    for (var i = 0; i < list.length; i++) {
      var r = list[i] || {}
      out.push({ app: String(r.app || ""), source: String(r.source || ""),
                 groupKey: String(r.groupKey || ""), summary: String(r.summary || ""),
                 id: String(r.id || ""), timestamp: Number(r.timestamp || 0) })
    }
    return out
  }

  IpcHandler {
    target: "omadock-test"

    // Pin the suite's synthetic app once, as a right-click on its tile would,
    // and report the entry the dock resolved for it.
    function pin(appId: string): string {
      var d = dock()
      if (!d) return JSON.stringify({ ok: false, why: "no dock" })
      var known = !!d.resolveDesktopEntry(appId)
      if (known && (d.pinnedIds || []).indexOf(appId) < 0) d.togglePin(appId)
      return JSON.stringify({ ok: true, known: known,
        pinned: (d.pinnedIds || []).indexOf(appId) >= 0,
        pinnedIds: d.pinnedIds || [], entry: entryReport(d, appId) })
    }

    function read(): string {
      var d = dock()
      if (!d) return JSON.stringify({ ok: false, why: "no dock" })
      return JSON.stringify({
        ok: true,
        showBadges: d.showNotificationBadges === true,
        rows: rowsReport(d),
        model: notifRows(d)
      })
    }

    // The dock's own two consumers of its snapshot, run on the rows the watcher
    // is holding, with the answer read before anything can prune it.
    function route(): string {
      var d = dock()
      if (!d) return JSON.stringify({ ok: false, why: "no dock" })
      var rows = d.notificationPopupRows || []
      d._notifSeenKeys = {}
      d._notifSeenOrder = []
      d._lastProcessedNotifTimestamp = 0
      d.notificationBadges = {}
      d.urgentMap = {}
      var seen = []
      for (var i = 0; i < rows.length; i++) {
        seen.push({ id: String(rows[i].id || ""), source: String(rows[i].source || "") })
        d.processNotifRowSticky(rows[i])
      }
      for (var j = 0; j < rows.length; j++) d.handleNotificationReceived(rows[j])
      return JSON.stringify({ ok: true, rows: seen,
        badges: d.notificationBadges || {}, urgent: Object.keys(d.urgentMap || {}) })
    }
  }
