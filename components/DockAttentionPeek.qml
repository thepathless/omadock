import QtQuick
import qs.Commons
import qs.Commons as Commons

// The bouncing icon of an autohidden dock's tile, rising over the screen edge
// as it hops (hiddenBounce: "peek"), the way the macOS Dock shows an app that
// asks for attention without revealing itself. DockAttention.qml creates it in
// the dock's layer, outside the card and the layer's input mask; only the
// reveal strip's bottom edge band stays interactive, as it is while hidden.
Item {
  id: peek
  property var dock: null
  property url source
  // 0 at the edge, 1 at the top of the hop (DockAttention's lift).
  property real lift: 0
  property real hopHeight: 1
  // Where the tile's icon centre is, and the bottom edge, in the layer. The
  // peek's own parent is its Loader, so the layer's height is passed in.
  property real centerX: 0
  property real edgeY: 0

  readonly property real size: peek.dock ? peek.dock.baseIconArt : 48
  // How far the icon rises at the top of the hop: most of it, plus the hop.
  readonly property real rise: peek.size * 0.85 + Style.space(13) * peek.hopHeight

  width: peek.size
  height: peek.size
  x: Math.round(peek.centerX - peek.size / 2)
  y: peek.edgeY - peek.lift * peek.rise
  visible: peek.lift > 0.001

  DockIconArt {
    anchors.fill: parent
    source: peek.source
    renderSize: peek.dock ? peek.dock.maxIconArt : 64
    iconStyle: peek.dock ? peek.dock.iconStyle : "original"
    tint: peek.dock ? peek.dock.iconTintColor : Commons.Color.bar.text
    grid: peek.dock ? peek.dock.iconGrid : 16
    outputScale: peek.dock ? peek.dock.outputScale : 1
    contrast: peek.dock ? peek.dock.iconContrast : 0
    strength: peek.dock ? peek.dock.iconStrength : 1
    dropShadow: peek.dock ? peek.dock.iconShadow : false
    shadowStrength: peek.dock ? peek.dock.shadowStrength : 0.4
  }
}
