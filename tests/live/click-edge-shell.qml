// Body for tests/live/click-edge.sh (probe.sh's PROBE_BODY hook): the real
// dock, plus a reader for one pinned app tile.
//
// The suite clicks the *visible top* of a magnified icon - the strip the wave
// paints above the tile's slot - with a real uinput button
// (tests/live/uinput-pointer.sh; Wayland has no synthetic click). A click there
// used to be swallowed by the card's padding. The app it clicks is a synthetic
// desktop entry the suite writes into its own XDG_DATA_HOME, whose Exec writes
// a marker file: the marker is the end-to-end proof that the click reached the
// tile's activation, not just its MouseArea.
//
// `prepare` pins that entry through the dock's own togglePin, `read` reports
// the tile the delegate built - its box, the drawn (possibly magnified) art and
// the card's hover state. Everything is in dock-window coordinates, so the
// suite turns it into screen coordinates with the probe's own layer rect.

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

  function tileFor(d, appId) {
    var tiles = findAll(d.contentItemRef, 0, isTile, [])
    for (var i = 0; i < tiles.length; i++) {
      if (String(tiles[i].appId) === appId && tiles[i].magnifyScale > 0) return tiles[i]
    }
    return null
  }

  function labelOf(tile) {
    return findAll(tile, 0, isLabel, [])[0] || null
  }

  // Where the drawn art is, from the same two values the dock's artBox uses:
  // baseIconArt * scale square, lifted off the icon box's bottom.
  function artOf(d, tile) {
    var label = labelOf(tile)
    if (!label || !label.iconBox) return null
    var box = rect(label.iconBox, d)
    var art = Number(d.baseIconArt) * Number(label.iconScale)
    return { box: box, art: { x: box.x + (box.w - art) / 2, y: box.y + box.h - Number(d.iconArtBottom) - art,
                              w: art, h: art } }
  }

  IpcHandler {
    target: "omadock-test"

    // Pin the suite's synthetic app once (togglePin flips), and report whether
    // the dock now has a tile for it.
    function prepare(appId: string): string {
      var d = dock()
      if (!d) return JSON.stringify({ ok: false, why: "no dock" })
      var known = !!d.resolveDesktopEntry(appId)
      var pinned = (d.pinnedIds || []).indexOf(appId) >= 0
      if (!pinned && known) d.togglePin(appId)
      return JSON.stringify({ ok: true, known: known, pinned: pinned || (known && !pinned),
        tile: tileFor(d, appId) !== null })
    }

    function read(appId: string): string {
      var d = dock()
      if (!d) return JSON.stringify({ ok: false, why: "no dock" })
      var tile = tileFor(d, appId)
      var art = tile ? artOf(d, tile) : null
      return JSON.stringify({
        ok: true,
        visible: d.dockVisible === true,
        hoverEffect: String(d.hoverEffect || ""),
        peak: Number(d.magnifyPeak),
        hover: { card: !!(d.cardHover && d.cardHover.hovered) },
        // The hover callout itself: the macOS look's name chip is a separate
        // popup surface over this strip, so the suite waits for it and clicks
        // while it is up.
        name: (function() {
          var l = tile ? labelOf(tile) : null
          return l ? { progress: Number(l.progress), overlay: !!l.overlay, gap: Number(l.macGap) } : null
        })(),
        tile: (tile && art) ? {
          id: String(tile.appId),
          rect: rect(tile, d),
          scale: Number(tile.magnifyScale),
          box: art.box,
          icon: art.art,
          // Where the tile's own click area reaches: the card's mask height
          // (DockCard.hitboxTop) and the art's rise above the slot.
          rise: Math.max(0, art.box.y - art.art.y),
          windows: Number(tile.windowList ? tile.windowList.length : 0)
        } : null
      })
    }
  }
