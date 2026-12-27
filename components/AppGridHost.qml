import QtQuick
import Quickshell
import Quickshell.Io
import "../DockModel.js" as DockModel
import "../DockPins.js" as DockPins
import "../DockGridDrop.js" as DockGridDrop

// The apps button's launcher: the Omarchy menu, on Omarchy 4.5+ the app grid
// of Omarchy's own dock ("appsButtonAction": "grid"), or the dock's own
// anchored Start panel over the button ("start", the Windows taskbar's). The grid and its
// app library are Omarchy's files, loaded on the first open rather than
// copied, so they keep Omarchy's look, search and menus. They ask the dock
// for six functions (gridDock below); an app dragged out of the grid lands
// in the pinned run of the dock under the pointer. One host for all docks,
// as the grid opens on the focused monitor.
Item {
  id: gridHost

  property string omarchyPath: ""
  // Returns the docks, the focused monitor's first (DockHost.orderedDocks).
  property var docks: null
  // Set from omadock.json (or a shipped preset's setup) by DockConfigLogic:
  // "menu" | "grid" | "start".
  property string mode: "menu"
  // The command the menu fallback runs: omadock.json "appsMenuCommand"
  // replaces Omarchy's menu with any launcher (an argv array).
  property var menuCommand: ["omarchy-menu", "toggle", "root"]

  property bool available: false
  // A load that failed (Omarchy changed the files) falls back to the menu.
  property bool failed: false
  property bool wanted: false
  property bool pendingOpen: false
  // The monitor an app from the grid is dragged over a dock on, "" for none.
  property string dragScreen: ""

  readonly property string gridPath: gridHost.omarchyPath + "/shell/plugins/dock/AppGrid.qml"
  readonly property string libraryPath: gridHost.omarchyPath + "/shell/services/AppLibrary.qml"

  function runMenu() {
    Quickshell.execDetached(gridHost.menuCommand)
  }

  function openLauncher() {
    // The anchored Start panel is the dock's own window, so it needs no
    // Omarchy files; the button's second press closes it again.
    if (gridHost.mode === "start") {
      var d = gridHost.dockList()[0]
      if (d && d.appsMenuHost) { d.appsMenuHost.toggle(); return }
    }
    if (gridHost.mode !== "grid") {
      gridHost.runMenu()
    } else {
      gridHost.openGrid()
    }
  }

  // The native Apps shortcut opens the grid independently of the dock
  // button's menu/start preference. Older Omarchy keeps the menu fallback.
  function openGrid() {
    if (!gridHost.available || gridHost.failed) {
      gridHost.runMenu()
    } else if (gridLoader.item) {
      gridHost.syncIconIndex()
      gridHost.syncGridGlass()
      gridLoader.item.toggle()
    } else {
      gridHost.pendingOpen = true
      gridHost.wanted = true
    }
  }

  function loadFailed(what) {
    console.warn("[omadock] Omarchy's app grid did not load (" + what + "); the apps button opens the menu")
    gridHost.failed = true
    if (gridHost.pendingOpen) gridHost.runMenu()
    gridHost.pendingOpen = false
  }

  // Omarchy's AppLibrary keeps the first file each icon name turns up, in
  // directory order, so an app that ships several PNG sizes can draw from its
  // 16px one stretched to grid size, and the active icon theme is not
  // preferred. The dock's own index (icon-index.sh) ranks theme first, then
  // size, so the grid takes that one: it then shows the same artwork as the
  // dock. Re-applied whenever Omarchy's library rescans (the grid asks it to
  // on every open), and whenever the dock's own index changes (it finishes
  // indexing, or the icon theme changes) while the grid is loaded.
  property var indexSource: null
  function syncIconIndex() {
    var lib = libraryLoader.item
    var d = gridHost.dockList()[0]
    gridHost.indexSource = d && d.iconThemeRef ? d.iconThemeRef : null
    var idx = gridHost.indexSource ? gridHost.indexSource.iconIndex : null
    if (!lib || !idx || lib.iconIndex === idx) return
    // An index the dock has not filled yet would blank every grid icon.
    for (var name in idx) { lib.iconIndex = idx; return }
  }

  function dockList() {
    return gridHost.docks ? gridHost.docks() : []
  }

  function dockOn(screen) {
    var name = screen ? String(screen.name || "") : ""
    var list = gridHost.dockList()
    for (var i = 0; i < list.length; i++)
      if (list[i].dockScreen && String(list[i].dockScreen.name || "") === name) return list[i]
    return null
  }

  // The pinned-run insert index for a grid point (screen-local, logical)
  // over dock d: -1 for an empty run, null when the point is above the
  // dock's layer.
  function rowIndexAt(d, x, y) {
    var win = d.dockWindowRef
    var card = d.dockCardComp
    if (!win || !card || !d.dockScreen) return null
    var wy = y - (d.dockScreen.height - win.height)
    if (wy < 0) return null
    return card.rowInsertIndex(card.row.mapFromItem(d.contentItemRef, x, wy).x)
  }

  function isOver(d) {
    return gridHost.dragScreen !== "" && !!d.dockScreen && String(d.dockScreen.name || "") === gridHost.dragScreen
  }

  function moveDrag(screen, x, y) {
    var target = gridHost.dockOn(screen)
    var idx = target ? gridHost.rowIndexAt(target, x, y) : null
    gridHost.dragScreen = idx !== null ? String(screen.name || "") : ""
    var list = gridHost.dockList()
    for (var i = 0; i < list.length; i++) {
      list[i].dropRowIndex = (list[i] === target && idx !== null) ? idx : -1
      list[i].syncVisibility()
    }
  }

  function endDrag() {
    gridHost.dragScreen = ""
    var list = gridHost.dockList()
    for (var i = 0; i < list.length; i++) {
      list[i].dropRowIndex = -1
      list[i].syncVisibility()
    }
  }

  // Pins the app where its gap stood, or moves it there when it is pinned
  // already (DockGridDrop.js).
  function dropDrag(screen, x, y, key) {
    var d = gridHost.dockOn(screen)
    var idx = d ? gridHost.rowIndexAt(d, x, y) : null
    gridHost.endDrag()
    var id = DockModel.stripDesktop(key)
    if (!d || idx === null || !id) return
    var pinned = DockPins.isPinned(d.pinnedIds, id)
    // togglePin refuses an app that is not installed, and says so.
    if (!pinned && !d.resolveDesktopEntry(id)) { d.togglePin(id); return }
    var landing = DockGridDrop.gridDrop(d.pinnedRow, id, pinned, idx, DockModel.stripDesktop)
    if (landing.pin) d.togglePin(id)
    else if (landing.row) d.applyPinnedRow(landing.row)
  }

  // What Omarchy's AppGrid calls on its dock.
  QtObject {
    id: gridDock

    function launchEntry(entry) {
      var d = gridHost.dockList()[0]
      if (d && entry) d.launchApp(DockModel.stripDesktop(entry.id), null)
    }
    function isPinned(key) {
      var d = gridHost.dockList()[0]
      return !!d && DockPins.isPinned(d.pinnedIds, key)
    }
    function setPinned(key, pinned) {
      var d = gridHost.dockList()[0]
      if (d && DockPins.isPinned(d.pinnedIds, key) !== pinned) d.togglePin(key)
    }
    function moveExternalDrag(screen, x, y) { gridHost.moveDrag(screen, x, y) }
    function dropExternalDrag(screen, x, y, key) { gridHost.dropDrag(screen, x, y, key) }
    function endExternalDrag() { gridHost.endDrag() }
  }

  // Both files ship with Omarchy 4.5; before it the choice is not offered.
  // Started a turn later: the command binds to omarchyPath and may not have
  // caught up with it yet.
  function checkFiles() {
    if (gridHost.omarchyPath !== "") Qt.callLater(function() { checkProc.running = true })
  }
  onOmarchyPathChanged: gridHost.checkFiles()
  Component.onCompleted: gridHost.checkFiles()
  Process {
    id: checkProc
    command: ["sh", "-c", '[ -f "$1" ] && [ -f "$2" ]', "omadock-grid-check", gridHost.gridPath, gridHost.libraryPath]
    onExited: (exitCode) => { gridHost.available = exitCode === 0 }
  }

  Loader {
    id: libraryLoader
    active: gridHost.wanted
    source: active ? "file://" + gridHost.libraryPath : ""
    onStatusChanged: if (status === Loader.Error) gridHost.loadFailed("AppLibrary.qml")
    onLoaded: gridHost.syncIconIndex()
  }

  Connections {
    target: libraryLoader.item
    ignoreUnknownSignals: true
    function onIconIndexChanged() { gridHost.syncIconIndex() }
  }

  Connections {
    target: libraryLoader.item ? gridHost.indexSource : null
    ignoreUnknownSignals: true
    function onIconIndexChanged() { gridHost.syncIconIndex() }
  }

  property var glassDock: null
  property var gridDecor: null

  function glassColorFor(orig, tint, baseAlpha) {
    var c = Qt.color(orig)
    var darkLift = (c.r < 0.04 && c.g < 0.04 && c.b < 0.04)
    var r = darkLift ? 0.078 : c.r
    var g = darkLift ? 0.094 : c.g
    var b = darkLift ? 0.133 : c.b
    var t = (typeof tint === "number" && isFinite(tint)) ? tint : 0.35
    var a = Math.max(baseAlpha, Math.min(0.86, baseAlpha + 0.28 * t))
    return Qt.rgba(r, g, b, a)
  }

  function attachGridGlass(gridRoot) {
    gridHost.gridDecor = null
    if (!gridRoot || !gridRoot.data) return
    var overlay = null
    for (var i = 0; i < gridRoot.data.length; i++) {
      var obj = gridRoot.data[i]
      if (obj && obj.contentItem !== undefined && obj.shown !== undefined) {
        overlay = obj
        break
      }
    }
    if (!overlay || !overlay.contentItem || !overlay.contentItem.children) return
    var scrim = null
    var foundSurfaces = []
    var kids = overlay.contentItem.children
    for (var j = 0; j < kids.length; j++) {
      var child = kids[j]
      if (!child) continue
      if (child.borderSpec !== undefined && child.contentTopInset !== undefined) {
        foundSurfaces.push({
          item: child,
          origColor: child.color,
          origBorder: child.borderSpec,
          borderWidth: (child.borderSpec && child.borderSpec.widths && typeof child.borderSpec.widths.top === "number")
            ? child.borderSpec.widths.top : 1,
          baseAlpha: foundSurfaces.length === 0 ? 0.58 : 0.66,
          layer: null
        })
      } else if (!scrim && child.color !== undefined && child.borderSpec === undefined) {
        scrim = child
      }
    }
    if (foundSurfaces.length === 0) return
    var comp = Qt.createComponent(Qt.resolvedUrl("LiquidGlassLayer.qml"))
    if (comp.status === Component.Ready) {
      for (var k = 0; k < foundSurfaces.length; k++) {
        var entry = foundSurfaces[k]
        var layerObj = comp.createObject(entry.item, {
          "anchors.fill": entry.item,
          "z": 5,
          "requireDockBackground": false,
          "rootRef": Qt.binding(function() { return gridHost.glassDock }),
          "radius": Qt.binding((function(target) { return function() { return target.radius } })(entry.item)),
          "baseColor": entry.origColor,
          "strengthScale": k === 0 ? 0.80 : 0.72
        })
        if (layerObj) {
          layerObj.baseColor = Qt.binding((function(l) { return function() { return l.menuBackground } })(layerObj))
          entry.layer = layerObj
        }
      }
    }
    gridHost.gridDecor = {
      scrim: scrim,
      origScrim: scrim ? scrim.color : null,
      applied: false,
      surfaces: foundSurfaces
    }
  }

  function syncGridGlass() {
    var list = gridHost.dockList()
    var d = list.length > 0 ? list[0] : null
    if (gridHost.glassDock !== d) gridHost.glassDock = d
    var decor = gridHost.gridDecor
    if (!decor) return
    var liquidOn = !!(d && d.glassStyle === "liquid" && d.surfaceGlass > 0)
    if (!liquidOn && !decor.applied) return
    decor.applied = liquidOn
    var bridge = (decor.surfaces.length > 0) ? decor.surfaces[0].layer : null
    if (decor.scrim) {
      // Keep scrim alpha below Hyprland's overlay ignore_alpha (0.30) so
      // only the app grid card blurs, keeping the desktop scrim crisp.
      if (liquidOn) decor.scrim.color = Qt.rgba(0, 0, 0, 0.22)
      else if (bridge) decor.scrim.color = Qt.binding((function(l) { return function() { return l.menuScrim } })(bridge))
      else decor.scrim.color = decor.origScrim
    }
    for (var i = 0; i < decor.surfaces.length; i++) {
      var s = decor.surfaces[i]
      if (liquidOn) {
        s.item.color = Qt.binding((function(entryRef) {
          return function() {
            var dock = gridHost.glassDock
            var base = entryRef.layer ? entryRef.layer.menuBackground : entryRef.origColor
            var tint = dock ? dock.glassTint : 0.35
            return gridHost.glassColorFor(base, tint, entryRef.baseAlpha)
          }
        })(s))
        if (s.origBorder && s.origBorder.widths) {
          s.item.borderSpec = {
            color: "transparent",
            widths: s.origBorder.widths,
            gradient: { colors: [], angle: 0, enabled: false }
          }
        }
      } else if (s.layer) {
        s.item.color = Qt.binding((function(l) { return function() { return l.menuBackground } })(s.layer))
        s.item.borderSpec = Qt.binding((function(l, w) { return function() { return l.menuBorderSpec(w) } })(s.layer, s.borderWidth))
      } else {
        s.item.color = s.origColor
        s.item.borderSpec = s.origBorder
      }
    }
  }

  Connections {
    target: gridHost.glassDock
    ignoreUnknownSignals: true
    function onGlassStyleChanged() { gridHost.syncGridGlass() }
    function onSurfaceGlassChanged() { gridHost.syncGridGlass() }
    function onGlassTintChanged() { gridHost.syncGridGlass() }
  }

  Loader {
    id: gridLoader
    active: gridHost.wanted && libraryLoader.status === Loader.Ready
    source: active ? "file://" + gridHost.gridPath : ""
    onStatusChanged: if (status === Loader.Error) gridHost.loadFailed("AppGrid.qml")
    onLoaded: {
      item.appLibrary = libraryLoader.item
      item.dock = gridDock
      gridHost.attachGridGlass(item)
      gridHost.syncGridGlass()
      if (gridHost.pendingOpen) item.open()
      gridHost.pendingOpen = false
    }
  }
}
