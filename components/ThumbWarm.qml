import QtQuick
import Quickshell.Hyprland
import Quickshell.Wayland._Screencopy
import qs.Commons
import "thumbs"
import "../DockOutput.js" as DockOutput
import "../DockLabels.js" as DockLabels

// Takes a still of each pinned/running/grouped entry's front window as the
// pointer reaches the dock, into the store the previews read (Thumbs), so the
// first preview opens with its picture too. One window at a time: a capture
// is a window-sized buffer, and only the card-sized still is kept. The queue
// and any in-flight capture stop when the pointer leaves, tooltips turn off
// or the output sleeps.
//
// Drawn nowhere: a clipped 1 px item behind the card panels, since a capture
// has to sit in a scene.
Item {
  id: warm

  property var rootRef: null
  readonly property var root: warm.rootRef
  readonly property bool hovered: !!(warm.root && warm.root.cardHover && warm.root.cardHover.hovered)
  readonly property bool enabled: !!(warm.root && warm.root.showTooltips && warm.root.advancedTooltips)
  // Same gate as the previews' own captures (DockOutput.js).
  readonly property bool canCapture: !!warm.root && DockOutput.outputAwake(warm.root.dockScreen ? warm.root.dockScreen.name : "",
    warm.root.dockScreen ? Hyprland.monitorFor(warm.root.dockScreen) : null, warm.root.monitorRev)
  readonly property bool active: warm.hovered && warm.enabled && warm.canCapture
  readonly property real frameW: Math.max(1, DockLabels.tooltipCaptionWidth(Style.space) - 2)
  readonly property real frameH: Math.max(1, Math.round(DockLabels.tooltipCaptionWidth(Style.space) / 1.6) - 2)
  // A still this recent is not taken again.
  readonly property int freshMs: 4000

  property var queue: []
  property string current: ""
  property string grabbing: ""

  width: 1
  height: 1
  clip: true
  z: -1

  onActiveChanged: if (warm.active) warm.fill(); else warm.cancel()
  Component.onCompleted: if (warm.active) warm.fill()

  Connections {
    target: warm.root
    function onDockModelChanged() { if (warm.active) warm.fill() }
  }

  function cancel() {
    guard.stop()
    finishGuard.stop()
    warm.queue = []
    warm.current = ""
    warm.grabbing = ""
  }

  function fill() {
    if (!warm.active) { warm.cancel(); return }
    var root = warm.root
    var model = root.dockModel || ({})
    var rows = (model.pinned || []).concat(model.running || [], model.grouped || [])
    var q = []
    for (var i = 0; i < rows.length; i++) {
      var wins = root.visibleWindows(rows[i].windowList || [])
      if (!wins || wins.length === 0) continue
      var at = Math.max(0, root.focusedIndex(wins))
      var address = wins[at < wins.length ? at : 0].address
      if (address && address !== warm.current && !Thumbs.fresh(address, warm.freshMs) && q.indexOf(address) < 0) q.push(address)
    }
    warm.queue = q
    if (warm.current === "") warm.next()
  }

  // The capture is rebuilt for each window: a fresh item starts clean.
  function next() {
    guard.stop()
    finishGuard.stop()
    warm.current = ""
    warm.grabbing = ""
    if (!warm.active) { warm.queue = []; return }
    while (warm.queue.length > 0 && Thumbs.fresh(warm.queue[0], warm.freshMs)) warm.queue.shift()
    if (warm.queue.length === 0) return
    Qt.callLater(function() {
      if (warm.current !== "" || !warm.active || warm.queue.length === 0) return
      var address = ""
      while (warm.queue.length > 0) {
        var candidate = warm.queue.shift()
        if (candidate && !Thumbs.fresh(candidate, warm.freshMs)) { address = candidate; break }
      }
      if (address === "") { warm.queue = []; return }
      warm.current = address
      guard.restart()
    })
  }

  // A window that never delivers a frame does not hold the queue.
  Timer {
    id: guard
    interval: 500
    onTriggered: if (warm.current !== "") warm.next()
  }

  // A grab that never calls back also does not hold the queue.
  Timer {
    id: finishGuard
    interval: 300
    onTriggered: if (warm.grabbing !== "" && warm.current === warm.grabbing) warm.next()
  }

  function stored(address) {
    if (warm.current !== address) return
    warm.grabbing = ""
    finishGuard.stop()
    warm.next()
  }

  Loader {
    active: warm.current !== "" && warm.active
    // A StillFrame: the queue may move on, or stop, while a still is taken.
    sourceComponent: StillFrame {
      id: shot
      readonly property string address: warm.current
      readonly property real aspect: (view.sourceSize.width > 0 && view.sourceSize.height > 0)
        ? view.sourceSize.width / view.sourceSize.height : warm.frameW / warm.frameH
      width: aspect >= warm.frameW / warm.frameH ? warm.frameW : warm.frameH * aspect
      height: width / aspect

      ScreencopyView {
        id: view
        parent: shot.stage
        width: shot.width
        height: shot.height
        constraintSize: Qt.size(warm.frameW, warm.frameH)
        live: true
        captureSource: warm.root ? warm.root.liveToplevelForAddress(shot.address) : null
        onHasContentChanged: if (hasContent) { live = false; guard.stop(); keep.restart() }
        onStopped: captureSource = null
      }

      Timer {
        id: keep
        interval: 32
        onTriggered: {
          var address = shot.address
          if (!view.hasContent || shot.width < 2 || shot.height < 2) { warm.next(); return }
          warm.grabbing = address
          finishGuard.restart()
          shot.keep(address, shot.aspect, function() { warm.stored(address) })
        }
      }
    }
  }
}
