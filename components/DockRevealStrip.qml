import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "../DockLayout.js" as DockLayout

// The thin band at the screen edge that reveals an autohidden dock: hover
// it, or bring a file drag to it. Dock.qml keeps it in the layer's input
// mask and reads its hover (revealHoverRef).
Item {
  id: strip
  property var rootRef: null
  readonly property var dock: rootRef
  property var card: null
  readonly property alias hover: revealHover

  anchors.bottom: parent.bottom
  readonly property var box: DockLayout.revealStripBox(strip.dock.revealArea, strip.parent ? strip.parent.width : 0,
    (strip.card && strip.card.dockCard.width > 0) ? strip.card.dockCard.width : Style.space(320),
    !!(strip.card && strip.card.stretch), strip.dock.placement.align, Style.gapsOut, Style.space(96),
    Math.max(48, Style.space(48)))
  x: box.x
  width: box.width
  // The card's handlers sit above the band an "edge" reveal keeps.
  height: DockLayout.revealStripHeight(strip.dock.revealArea, strip.dock.autohide && !strip.dock.floatingWatch.yieldDock,
    strip.dock.dockVisible, strip.dock.intelligentAutohide && !strip.dock.windowsOverlapDock, strip.dock.revealHeight, strip.dock.edgeGap + (strip.card ? strip.card.dockCard.height : 0))
  visible: height > 0

  HoverHandler {
    id: revealHover
    onHoveredChanged: strip.dock.syncVisibility()
  }

  // A drag reaching the edge reveals a hidden dock, like hovering does.
  DropArea {
    anchors.fill: parent
    keys: ["text/uri-list"]
    onEntered: strip.dock.externalDragOver = true
    onExited: if (!strip.card.folderDropActive) strip.dock.externalDragOver = false
  }

  Rectangle {
    id: revealStripRect
    anchors.bottom: parent.bottom
    x: Math.round((parent.width - width) / 2)
    Behavior on x {
      NumberAnimation { duration: strip.dock.motion.slow; easing.type: Easing.OutCubic }
    }
    width: revealHover.hovered ? Style.space(48) : Style.space(24)
    height: Style.space(3)
    radius: height / 2
    color: Util.alpha(Commons.Color.bar.text, revealHover.hovered ? 0.6 : 0.25)
    Behavior on width { NumberAnimation { duration: strip.dock.motion.fast; easing.type: Easing.OutCubic } }
    Behavior on color { ColorAnimation { duration: strip.dock.motion.fast } }
  }
}
