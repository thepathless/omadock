// Body for tests/live/wave-frame.sh (probe.sh's PROBE_BODY hook): the real
// dock, plus a per-frame sampler for the wave's arrival ease.
//
// The arrival ease (DockWaveFollower.presence, 170 ms / 90 ms reduced) is the
// one part of the wave that is a shape in time rather than a value: "it grows
// over about a sixth of a second, once per arrival, never per pointer event".
// A unit test can only read the source; this fixture measures the real row.
//
// A FrameAnimation ticks once per rendered frame and records the dock's own
// `wavePresence` and the app tile's `magnifyScale` with the frame interval, so
// the suite can compute the ease's length, its shape (monotonic, so a
// retargeted restart shows as a dip) and the frame pacing it ran at (a 299
// jiffy / 3 s stall like the one a removed Behavior once caused shows as one
// huge frame gap).
//
// `begin` starts recording, `report` returns the buffer with the dock's look
// and the tile's geometry. Nothing is written; the probe is on a headless
// output and the owner's config is only read.

  Od.DockHost { id: host }

  function dock() {
    var list = host.orderedDocks ? host.orderedDocks() : []
    return list.length > 0 ? list[0] : null
  }

  // Visual children, QObject data (a LazyLoader is not an Item) and a Loader's
  // loaded item: RowSlot builds each tile through a Loader.
  function kidsOf(o) {
    var out = []
    var ch = o.children || []
    for (var i = 0; i < ch.length; i++) out.push(ch[i])
    var data = o.data || []
    for (var j = 0; j < data.length; j++) if (out.indexOf(data[j]) < 0) out.push(data[j])
    try { if (o.item && out.indexOf(o.item) < 0) out.push(o.item) } catch (e) {}
    return out
  }

  function findAll(o, depth, pred, out) {
    if (!o || depth > 30) return out
    if (pred(o)) out.push(o)
    var kids = kidsOf(o)
    for (var i = 0; i < kids.length; i++) findAll(kids[i], depth + 1, pred, out)
    return out
  }

  function isTile(o) {
    return o.appId !== undefined && o.windowList !== undefined && o.magnifyScale !== undefined
  }

  function isLabel(o) {
    return o.fullText !== undefined && o.style !== undefined && o.chipBox !== undefined
  }

  function rect(o, root) {
    var p = o.mapToItem(root.contentItemRef, 0, 0)
    return { x: Number(p.x), y: Number(p.y), w: Number(o.width), h: Number(o.height) }
  }

  function appTile(d) {
    var tiles = findAll(d.contentItemRef, 0, isTile, [])
    var first = null
    for (var i = 0; i < tiles.length; i++) {
      if (!tiles[i].visible || !tiles[i].appId || tiles[i].magnifyScale <= 0) continue
      if (ipc.probeAppId !== "" && String(tiles[i].appId) === ipc.probeAppId) return tiles[i]
      if (!first) first = tiles[i]
    }
    return first
  }

  function firstApp(d) {
    var rows = d.appRows || []
    for (var i = 0; i < rows.length; i++) {
      var e = (rows[i] && rows[i].entry) ? rows[i].entry : rows[i]
      var id = String((e && e.id) || "")
      if (id !== "" && d.resolveDesktopEntry(id)) return id
    }
    return ""
  }

  // The drawn art's box, from the same two values DockLabel and the dock's own
  // artBox use: the artwork is baseIconArt * scale square, lifted off the
  // icon box's bottom by iconArtBottom.
  function artOf(d, tile) {
    var label = findAll(tile, 0, isLabel, [])[0] || null
    if (!label || !label.iconBox) return null
    var box = rect(label.iconBox, d)
    var art = Number(d.baseIconArt) * Number(label.iconScale)
    return { box: box, art: { x: box.x + (box.w - art) / 2, y: box.y + box.h - Number(d.iconArtBottom) - art,
                              w: art, h: art } }
  }

  // One sample per rendered frame: the time since recording started, the
  // dock's presence, the tile's scale and whether the card is hovered.
  FrameAnimation {
    running: wave.recording
    onTriggered: wave.tick(frameTime)
  }

  QtObject {
    id: wave
    property bool recording: false
    property real at: 0
    property var buffer: []

    function begin() {
      buffer = []
      at = 0
      recording = true
    }
    function tick(dt) {
      if (!recording) return
      at += dt * 1000
      var d = dock()
      if (!d) return
      var tile = appTile(d)
      buffer.push({
        t: Math.round(at * 10) / 10,
        p: Math.round(Number(d.wavePresence) * 1e4) / 1e4,
        s: tile ? Math.round(Number(tile.magnifyScale) * 1e4) / 1e4 : -1,
        hover: !!(d.cardHover && d.cardHover.hovered)
      })
    }
    function finish() {
      recording = false
      var out = buffer
      buffer = []
      return out
    }
  }

  IpcHandler {
    id: ipc
    target: "omadock-test"

    // Chosen once: togglePin flips, so a second call would unpin it.
    property string probeAppId: ""

    function begin(): string {
      wave.begin()
      return JSON.stringify({ ok: true })
    }

    function report(): string {
      var d = dock()
      var samples = wave.finish()
      var tile = d ? appTile(d) : null
      var art = (d && tile) ? artOf(d, tile) : null
      return JSON.stringify({
        ok: true,
        samples: samples,
        preset: d ? String(d.activePresetId || "") : "",
        hoverEffect: d ? String(d.hoverEffect || "") : "",
        peak: d ? Number(d.magnifyPeak) : 0,
        presence: d ? Number(d.wavePresence) : -1,
        dockVisible: d ? d.dockVisible === true : false,
        tile: (tile && art) ? {
          id: String(tile.appId), rect: rect(tile, d), scale: Number(tile.magnifyScale),
          box: art.box, icon: art.art
        } : null
      })
    }

    function prepare(): string {
      var d = dock()
      if (!d) return JSON.stringify({ ok: false, why: "no dock" })
      if (ipc.probeAppId === "") ipc.probeAppId = firstApp(d)
      var pinned = d.pinnedIds || []
      var fresh = ipc.probeAppId !== "" && pinned.indexOf(ipc.probeAppId) < 0
      if (fresh) d.togglePin(ipc.probeAppId)
      return JSON.stringify({ ok: true, app: ipc.probeAppId, pinned: fresh,
        had: appTile(d) !== null })
    }

    function read(): string {
      var d = dock()
      if (!d) return JSON.stringify({ ok: false, why: "no dock" })
      var tile = appTile(d)
      var art = tile ? artOf(d, tile) : null
      return JSON.stringify({
        ok: true,
        preset: String(d.activePresetId || ""),
        hoverEffect: String(d.hoverEffect || ""),
        peak: Number(d.magnifyPeak),
        presence: Number(d.wavePresence),
        dockVisible: d.dockVisible === true,
        hover: { card: !!(d.cardHover && d.cardHover.hovered) },
        tile: (tile && art) ? {
          id: String(tile.appId), rect: rect(tile, d), scale: Number(tile.magnifyScale),
          box: art.box, icon: art.art
        } : null
      })
    }
  }
