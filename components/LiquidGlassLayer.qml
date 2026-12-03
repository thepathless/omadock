import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Crisp optical Liquid Glass overlay shared by the dock panels (DockSurface)
// and dock popups (FolderPopup, AppGroupPopup, StartMenu, DockContextMenu,
// HoverNamePlate). Unloaded completely when Liquid Glass is off.
Item {
  id: glass

  property var rootRef: null
  readonly property var root: rootRef
  property real radius: 0
  property real panelMode: 0
  property color baseColor: Commons.Color.bar.background
  // Multiplier over root.surfaceGlass (popups use a slightly gentler glaze).
  property real strengthScale: 1.0
  // Enables pointer-reactive specular rim glint when root.glassDynamic is on.
  property bool interactive: true
  // Dock panels follow root.showBackground; overlay panels (Settings, App Grid)
  // can opt out so they still wear Liquid Glass when the dock backdrop is off.
  property bool requireDockBackground: true

  readonly property color menuBackground: Commons.Color.menu.background
  readonly property color menuScrim: Commons.Color.menu.scrim
  function menuBorderSpec(borderWidth) { return Border.surfaceSpec("menu", "border", Commons.Color.menu.border, borderWidth) }
  function tintedMenuFill(tint) {
    var c = Qt.color(Commons.Color.menu.background)
    var base = (c.r < 0.04 && c.g < 0.04 && c.b < 0.04) ? Qt.color("#141822") : c
    var t = (typeof tint === "number" && isFinite(tint)) ? tint : 0.35
    return Qt.rgba(base.r, base.g, base.b, Math.max(0.58, Math.min(0.84, 0.58 + 0.26 * t)))
  }

  readonly property bool active: !!root && (!requireDockBackground || root.showBackground)
    && root.glassStyle === "liquid" && root.surfaceGlass > 0 && width > 1 && height > 1
    && (!parent || (parent.visible && parent.opacity > 0.005))
  readonly property bool dynamicEnabled: active && interactive && root.glassDynamic && root.animations !== "off"
  readonly property int animMs: (root && root.motion) ? root.motion.fast : 0

  visible: active

  property real smoothPointerActive: (dynamicEnabled && pointerWatch.hovered) ? 1.0 : 0.0
  Behavior on smoothPointerActive {
    enabled: glass.animMs > 0
    NumberAnimation { duration: glass.animMs; easing.type: Easing.OutCubic }
  }

  property real pointerX: width * 0.5
  property real pointerY: height * 0.35
  Behavior on pointerX {
    enabled: glass.dynamicEnabled && glass.animMs > 0
    NumberAnimation { duration: glass.animMs; easing.type: Easing.OutCubic }
  }
  Behavior on pointerY {
    enabled: glass.dynamicEnabled && glass.animMs > 0
    NumberAnimation { duration: glass.animMs; easing.type: Easing.OutCubic }
  }

  // Non-blocking watcher so clicks, drags, and icon HoverHandlers are untouched;
  // 2px deadzone avoids animation thrashing on high-polling-rate mice.
  HoverHandler {
    id: pointerWatch
    enabled: glass.dynamicEnabled
    blocking: false
    onPointChanged: {
      if (!hovered) return
      var nx = point.position.x
      var ny = point.position.y
      if (Math.abs(nx - glass.pointerX) >= 2.0) glass.pointerX = nx
      if (Math.abs(ny - glass.pointerY) >= 2.0) glass.pointerY = ny
    }
  }

  Loader {
    anchors.fill: parent
    active: glass.active
    sourceComponent: ShaderEffect {
      property real strength: glass.root ? Math.max(0, Math.min(1, glass.root.surfaceGlass * glass.strengthScale)) : 0
      property real refraction: glass.root ? Math.max(0, Math.min(1, glass.root.glassRefraction)) : 0.65
      property real lightMode: (glass.root && glass.root.isLight(glass.baseColor)) ? 1.0 : 0.0
      property real radius: glass.radius
      property real panelMode: glass.panelMode
      property real pointerActive: glass.dynamicEnabled ? glass.smoothPointerActive : 0.0
      property size size: Qt.size(width, height)
      property point pointer: Qt.point(glass.pointerX, glass.pointerY)
      fragmentShader: Qt.resolvedUrl("../shaders/liquidglass.frag.qsb")
    }
  }
}
