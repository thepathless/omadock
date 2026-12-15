import QtQuick
import Quickshell.Hyprland
import Quickshell.Wayland._Screencopy
import qs.Commons
import "thumbs"
import "../DockOutput.js" as DockOutput
import "../DockLabels.js" as DockLabels

// Takes a still of every running app's front window as the pointer reaches
// the dock, into the store the previews read (Thumbs), so the first preview
// opens with its picture too. One window at a time: a capture is a
// window-sized buffer, and only the card-sized still is kept.
//
// Drawn nowhere: a clipped 1 px item, since a capture has to sit in a scene.
Item {
  id: warm

  property var rootRef: null
  readonly property var root: warm.rootRef
  readonly property bool hovered: !!(warm.root && warm.root.cardHover && warm.root.cardHover.hovered)
  // Same gate as the previews' own captures (DockOutput.js).
  readonly property bool canCapture: !!warm.root && DockOutput.outputAwake(warm.root.dockScreen ? warm.root.dockScreen.name : "",
    warm.root.dockScreen ? Hyprland.monitorFor(warm.root.dockScreen) : null, warm.root.monitorRev)
  readonly property real frameW: Math.max(1, DockLabels.tooltipCaptionWidth(Style.space) - 2)
  readonly property real frameH: Math.max(1, Math.round(DockLabels.tooltipCaptionWidth(Style.space) / 1.6) - 2)
  // A still this recent is not taken again.
  readonly property int freshMs: 4000

  property var queue: []
  property string current: ""

  width: 1
  height: 1
  clip: true

  onHoveredChanged: if (warm.hovered) warm.fill()

  function fill() {
    var root = warm.root
    if (!root || !root.showTooltips || !root.advancedTooltips || !warm.canCapture) return
    var model = root.dockModel || ({})
    var rows = (model.pinned || []).concat(model.running || [])
    var q = []
    for (var i = 0; i < rows.length; i++) {
      var wins = root.visibleWindows(rows[i].windowList || [])
      if (!wins || wins.length === 0) continue
      var at = Math.max(0, root.focusedIndex(wins))
      var address = wins[at < wins.length ? at : 0].address
      if (address && !Thumbs.fresh(address, warm.freshMs) && q.indexOf(address) < 0) q.push(address)
    }
    warm.queue = q
    if (warm.current === "") warm.next()
  }

  // The capture is rebuilt for each window: a fresh item starts clean.
  function next() {
    guard.stop()
    warm.current = ""
    if (warm.queue.length === 0) return
    Qt.callLater(function() {
      if (warm.current !== "" || warm.queue.length === 0) return
      warm.current = warm.queue.shift()
      guard.restart()
    })
  }

  // A window that never delivers a frame does not hold the queue.
  Timer {
    id: guard
    interval: 500
    onTriggered: warm.next()
  }

  Loader {
    active: warm.current !== "" && warm.canCapture
    sourceComponent: ScreencopyView {
      id: shot
      readonly property string address: warm.current
      readonly property real aspect: (sourceSize.width > 0 && sourceSize.height > 0)
        ? sourceSize.width / sourceSize.height : warm.frameW / warm.frameH
      constraintSize: Qt.size(warm.frameW, warm.frameH)
      width: aspect >= warm.frameW / warm.frameH ? warm.frameW : warm.frameH * aspect
      height: width / aspect
      live: true
      captureSource: warm.root ? warm.root.liveToplevelForAddress(shot.address) : null
      onHasContentChanged: if (hasContent) { live = false; keep.restart() }
      onStopped: captureSource = null

      Timer {
        id: keep
        interval: 32
        onTriggered: {
          var address = shot.address
          var aspect = shot.aspect
          if (!shot.hasContent || shot.width < 2 || shot.height < 2) { warm.next(); return }
          shot.grabToImage(function(result) {
            Thumbs.put(address, result, aspect)
            if (warm.current === address) warm.next()
          }, Qt.size(Math.round(shot.width * 2), Math.round(shot.height * 2)))
        }
      }
    }
  }
}
