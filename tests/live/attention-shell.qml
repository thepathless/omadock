// Body for the attention live suites (attention.sh, attention-peek.sh, launch-bounce.sh; probe.sh's PROBE_BODY hook): the real dock,
// plus a recorder that watches one tile's bounce as it plays.
//
// The node tests prove DockAttention.js's decisions; this proves the running
// tile carries them out: that a hop lands and ends a "once" request, that a
// hidden dock holds the request until it is shown, that "focus" keeps going and
// that the high hop rises higher. Those are animation outcomes, so they are
// read off the tile over time (`watch` / `report`), never off the source.
//
// Attention is raised and cleared through the dock's own paths: the suite's
// window rings its bell (Hyprland's urgent event, DockEventLogic), `notify`
// hands a notification row to handleNotificationReceived (DockNotifLogic), a
// task fails through the reportTask IPC, and `clear` runs clearUrgentApp, what
// focusing the app does.

  Od.DockHost { id: host }

  function dock() {
    var list = host.orderedDocks ? host.orderedDocks() : []
    return list.length > 0 ? list[0] : null
  }

  function eachItem(o, depth, fn) {
    if (!o || depth > 20) return
    fn(o)
    var ch = o.children || []
    for (var i = 0; i < ch.length; i++) eachItem(ch[i], depth + 1, fn)
  }

  function itemFor(appId) {
    var found = null
    eachItem(dock() ? dock().contentItemRef : null, 0, function(o) {
      if (!found && o.appId !== undefined && o.windowList !== undefined && o.magnifyScale !== undefined
          && String(o.appId) === appId) found = o
    })
    return found
  }

  // The tile's icon art (DockIconArt; only it declares these two).
  function artOf(tile) {
    var found = null
    eachItem(tile, 0, function(o) {
      if (!found && o.fallbackSource !== undefined && o.settledSource !== undefined) found = o
    })
    return found
  }

  // How far the icon is drawn above its resting place, as on screen: its
  // mapped position against where its box puts it, so the hop is read off
  // what is drawn, not off the property that should move it.
  function lift(tile) {
    var art = artOf(tile)
    if (!art || !art.parent) return 0
    return art.mapToItem(tile, 0, 0).y - (art.parent.y + art.y)
  }

  // What the recorder saw since `watch`: hops that landed, when each took off
  // (Date.now()), the highest point (most negative), whether the tile was
  // ever missing, when an urgency event reached the dock, and when the dock
  // was shown or hidden ([time, shown]).
  property string watched: ""
  property int hops: 0
  property real peak: 0
  property bool airborne: false
  property var takeoffs: []
  property bool lost: false
  property var events: []
  // An app (arg of "notifywhenhigh") the recorder sends a notification for
  // once the watched tile is high in its hop, and whether it did.
  property string notifyWhenHigh: ""
  property bool notifiedHigh: false
  property var shows: []
  property int eventsSeen: 0
  property bool shownSeen: false
  // The peek over a hidden dock's edge (DockAttentionPeek, which declares
  // `rise` and `centerX`) drawing the watched tile's icon: how far it rose
  // above the bottom edge, and where its centre was.
  property real peekShown: 0
  property real peekNow: 0
  property real peekCenter: -1
  // A peek that vanished from high over the edge (more than 30 px) rather
  // than landing; and an app whose urgency the recorder ends once its peek
  // is that high, as focusing the app would mid-hop.
  property real peekLast: 0
  property int peekCuts: 0
  property string clearWhenHigh: ""
  property bool clearedHigh: false

  function peekItem(tile) {
    var art = artOf(tile)
    var found = null
    eachItem(dock() ? dock().contentItemRef : null, 0, function(o) {
      if (!found && art && o.rise !== undefined && o.centerX !== undefined && String(o.source) === String(art.source))
        found = o
    })
    return found
  }
  Timer {
    id: recorder
    interval: 8
    repeat: true
    onTriggered: {
      var d = dock()
      if (d && d.urgentEvents !== eventsSeen) { eventsSeen = d.urgentEvents; events = events.concat([Date.now()]) }
      if (d && !!d.dockVisible !== shownSeen) { shownSeen = !!d.dockVisible; shows = shows.concat([[Date.now(), shownSeen]]) }
      var it = itemFor(watched)
      if (!it) { lost = true; return }
      var y = lift(it)
      if (y < peak) peak = y
      if (notifyWhenHigh && y < -6 && d) {
        d.handleNotificationReceived({ app: notifyWhenHigh, appIcon: "", summary: "probe", body: "", timestamp: Date.now() })
        notifyWhenHigh = ""
        notifiedHigh = true
      }
      if (y < -0.5) {
        if (!airborne) takeoffs = takeoffs.concat([Date.now()])
        airborne = true
      } else if (airborne && y >= -0.01) { airborne = false; hops++ }
      // Measured in the layer: how far the peek's top is above its bottom edge.
      var p = peekItem(it)
      var layer = dock() ? dock().contentItemRef : null
      var cur = 0
      if (p && p.visible && layer) {
        var at = p.mapToItem(layer, 0, 0)
        cur = layer.height - at.y
        if (cur > peekShown) { peekShown = cur; peekCenter = at.x + p.width / 2 }
      }
      if (peekLast > 30 && cur <= 0) peekCuts++
      peekNow = cur
      peekLast = cur
      if (clearWhenHigh && cur > 30) {
        d.clearUrgentApp(clearWhenHigh, "")
        clearWhenHigh = ""
        clearedHigh = true
      }
    }
  }

  IpcHandler {
    target: "omadock-test"

    function read(step: string, arg: string): string {
      var d = dock()
      if (!d) return JSON.stringify({ ok: false, why: "no dock" })

      if (step === "screen")
        return JSON.stringify({ ok: true, screen: d.dockScreen ? String(d.dockScreen.name) : "",
          visible: d.dockVisible === true })

      // The tile of the suite's own disposable window (arg: its app id),
      // once the dock shows it.
      if (step === "target") {
        var it = itemFor(arg)
        return JSON.stringify({ ok: !!it, appId: it ? String(it.appId) : "",
          front: !!(it && (it.active || it.isFocused)) })
      }

      // A setting, as its Settings row would set it (without saving).
      if (step === "set") {
        var kv = arg.split("=")
        d[kv[0]] = kv[1] === "true" ? true : (kv[1] === "false" ? false : kv[1])
        return JSON.stringify({ ok: true, value: String(d[kv[0]]) })
      }

      if (step === "shown") {
        d.dockVisible = arg === "true"
        return JSON.stringify({ ok: true, shown: d.dockVisible === true })
      }

      // A notification from the app (arg) once the watched tile is high in
      // its hop.
      if (step === "notifywhenhigh") {
        notifyWhenHigh = arg
        return JSON.stringify({ ok: true })
      }

      // A notification from the app (arg: its app id), as the popup watcher
      // delivers one.
      if (step === "notify") {
        d.handleNotificationReceived({ app: arg, appIcon: "", summary: "probe", body: "", timestamp: Date.now() })
        return JSON.stringify({ ok: true, urgent: Object.keys(d.urgentMap || {}).length > 0 })
      }

      // The fixture's clock, to place stimuli against the takeoffs it records.
      if (step === "now")
        return JSON.stringify({ ok: true, now: Date.now() })

      // Whether the dock still counts a launch of the app (arg) as pending.
      if (step === "pending")
        return JSON.stringify({ ok: true, pending: !!(d.launchPending || {})[arg] })

      // Pin a desktop entry, as its menu's Pin would.
      if (step === "pin") {
        var known = !!d.resolveDesktopEntry(arg)
        if (known && (d.pinnedIds || []).indexOf(arg) < 0) d.togglePin(arg)
        return JSON.stringify({ ok: known && !!itemFor(arg) })
      }

      // Launch a tile's app, as clicking it would.
      if (step === "launch") {
        d.launchApp(arg, d.entryForId(arg))
        return JSON.stringify({ ok: true })
      }

      // End the app's urgency (arg) once its peek is high over the edge.
      if (step === "clearwhenhigh") {
        clearWhenHigh = arg
        return JSON.stringify({ ok: true })
      }

      if (step === "clear") {
        d.clearUrgentApp(arg, "")
        return JSON.stringify({ ok: true })
      }

      if (step === "watch") {
        watched = arg
        hops = 0
        peak = 0
        airborne = false
        takeoffs = []
        lost = false
        events = []
        notifyWhenHigh = ""
        notifiedHigh = false
        shows = []
        eventsSeen = d.urgentEvents
        shownSeen = !!d.dockVisible
        peekShown = 0
        peekNow = 0
        peekCenter = -1
        peekLast = 0
        peekCuts = 0
        clearWhenHigh = ""
        clearedHigh = false
        recorder.restart()
        // Not ok when no tile has that app: hops would read as zero.
        return JSON.stringify({ ok: !!itemFor(arg) })
      }

      if (step === "report") {
        var it = itemFor(watched)
        var c = it ? it.mapToItem(d.contentItemRef, it.iconCenterX, 0).x : -1
        return JSON.stringify({ ok: true, found: !!it && !lost, hops: hops, peak: peak,
          urgent: !!(it && it.urgent), takeoffs: takeoffs, events: events, shows: shows,
          notifiedHigh: notifiedHigh, peekShown: peekShown, peekNow: peekNow,
          peekOffset: peekCenter < 0 ? -1 : Math.abs(peekCenter - c), icon: d.baseIconArt,
          peekCuts: peekCuts, clearedHigh: clearedHigh })
      }

      return JSON.stringify({ ok: false, why: "unknown step " + step })
    }
  }
