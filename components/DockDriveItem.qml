import QtQuick
import QtQuick.Effects
import Quickshell
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "../DockIcons.js" as DockIcons

Item {
  id: ditem

  property var rootRef: null
  readonly property var root: rootRef
  readonly property var motion: ditem.root ? ditem.root.motion : null

  property string dev: ""
  property string mountpoint: ""
  property string name: "USB Drive"
  property string size: ""
  property string space: ""
  property string fstype: ""
  property string icon: "folder"
  property real homeCenter: 0

  signal openStackRequested(string path, string name, real cx, real cy)
  signal menuRequested(string dev, string mountpoint, string name, string space, real cx, real cy)

  width: root ? (root.iconSlot * (root.waveHover ? ditem.magnifyScale : 1)) : 0
  height: root ? root.iconSlot : 0
  z: Math.round(ditem.magnifyScale * 100)

  readonly property bool isOpen: root ? root.activeStackFolder === ditem.mountpoint : false

  property real magnifyScale: {
    if (!root) return 1
    if (root.waveHover) return root.magnifyScaleAt(ditem.homeCenter)
    if (root.hoverEffect !== "zoom") return 1
    return driveArea.containsMouse ? root.zoomPeak : 1
  }

  // The magnified art rises above the slot; the click area follows it.
  readonly property real artOverhang: root ? root.artBox(ditem.magnifyScale, ditem.height).rise : 0

  readonly property string resolvedSource: {
    var _tv = root ? root.themeVersion : 0
    var iconName = ditem.icon || "drive-removable-media-usb"
    if (iconName.indexOf("/") === 0 || iconName.indexOf("file://") === 0) return iconName
    var fileUri = DockIcons.resolveDriveIcon(iconName, root ? root.iconThemeRef.iconTheme : "Yaru", root ? root.appLibrary : null, root ? root.folderColor : "theme")
    if (fileUri && fileUri !== "") return fileUri
    return root && root.appLibrary ? root.appLibrary.iconSource("drive-removable-media-usb") : "file:///usr/share/icons/Yaru/256x256/devices/drive-removable-media-usb.png"
  }

  readonly property bool isSymbolic: resolvedSource.indexOf("symbolic") >= 0

  Behavior on magnifyScale {
    enabled: !!ditem.motion && ditem.motion.hover > 0 && !(ditem.root && ditem.root.waveHover)
    NumberAnimation { duration: (ditem.motion ? ditem.motion.hover : 0); easing.type: Easing.OutQuad }
  }

  // Its place among the plates (DockCard.plateEdges).
  property int plateSlot: -1

  // A plate of its own with always-on plate labels, like the Omarchy
  // button: a drive has no name on the dock (its tooltip says it).
  TilePlate {
    id: drivePlate
    rootRef: ditem.rootRef
    hovered: driveArea.containsMouse
    slot: ditem.plateSlot
  }

  Item {
    id: iconSlot
    width: root ? root.iconSlot : 0
    height: root ? root.iconSlot : 0
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.verticalCenter: parent.verticalCenter

    // Symbolic icons are grey templates; in the original style they take
    // the folder colour, as folder icons do. Every other case goes through
    // the dock's icon style.
    readonly property bool themedSymbolic: ditem.isSymbolic && (!root || root.iconStyle === "original" || (root.iconHoverOriginal && driveArea.containsMouse))

    DockIconArt {
      id: driveIconImg
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.bottom: parent.bottom
      anchors.bottomMargin: root ? root.iconArtBottom : 0
      width: (root ? root.baseIconArt : 32) * ditem.magnifyScale
      height: width
      source: ditem.resolvedSource
      renderSize: root ? root.maxIconArt : 64
      visible: String(source) !== "" && !iconSlot.themedSymbolic
      iconStyle: root ? root.iconStyle : "original"
      // On its plate the mono/dots tint is chosen against the plate.
      tint: (root && drivePlate.visible) ? root.plateIconTintColor : (root ? root.iconTintColor : Commons.Color.bar.text)
      toneInvert: ditem.isSymbolic ? 1 : -1
      allowReveal: !ditem.isSymbolic
      grid: root ? root.iconGrid : 16
      outputScale: root ? root.outputScale : 1
      contrast: root ? root.iconContrast : 0
      strength: root ? root.iconStrength : 1
      dropShadow: root ? root.iconShadow : false
      shadowStrength: root ? root.shadowStrength : 0.4
      showOriginal: root ? (root.iconHoverOriginal && driveArea.containsMouse) : false
      hovered: driveArea.containsMouse
      hoverFx: root ? root.hoverFx : null
    }

    HoverFx {
      anchors.fill: driveIconImg
      visible: iconSlot.themedSymbolic
      hovered: driveArea.containsMouse
      hoverFx: root ? root.hoverFx : null

      Image {
        id: symbolicImg
        anchors.fill: parent
        source: ditem.resolvedSource
        sourceSize: Qt.size((root ? root.iconSize : 36) * 4, (root ? root.iconSize : 36) * 4)
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        smooth: true
        mipmap: true
        visible: false
      }

      MultiEffect {
        anchors.fill: symbolicImg
        source: symbolicImg
        // Symbolic icons are dark grey; colorization keeps the source's
        // lightness, so lift it to white first or light colours come out grey.
        brightness: 1.0
        colorization: 1.0
        colorizationColor: drivePlate.visible ? drivePlate.ink : (root ? root.symbolicIconColor : "#ffffff")
      }
    }
  }

  // Open stack: the same accent bar an app with focus shows.
  DockIndicator {
    rootRef: ditem.rootRef
    visible: ditem.isOpen
    anchors.bottom: parent.bottom
    anchors.bottomMargin: Style.space(1) + (root ? root.indicatorLift : 0)
    anchors.horizontalCenter: parent.horizontalCenter
    kind: "active"
  }

  MouseArea {
    id: driveArea
    anchors.fill: parent
    anchors.topMargin: -ditem.artOverhang
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    cursorShape: Qt.PointingHandCursor

    onClicked: function(mouse) {
      var targetWin = root ? root.contentItemRef : null
      if (mouse.button === Qt.RightButton) {
        var mappedPos = targetWin ? ditem.mapToItem(targetWin, ditem.width / 2, 0) : null
        if (!mappedPos) return
        ditem.menuRequested(ditem.dev, ditem.mountpoint, ditem.name, ditem.space, mappedPos.x, 0)
      } else {
        var centerPos = targetWin ? ditem.mapToItem(targetWin, ditem.width / 2, 0) : null
        if (!centerPos) return
        ditem.openStackRequested(ditem.mountpoint, ditem.name, centerPos.x, centerPos.y)
      }
    }
  }

  // Hover tooltip
  HoverTooltip {
    dockRoot: root
    text: ditem.name + (ditem.space !== "" ? (" (USB • " + ditem.space + ")") : " (USB Drive)")
    hovered: driveArea.containsMouse
    blocked: (!root || !root.showTooltips || root.activeStackFolder !== "")
    showTooltips: root ? root.showTooltips : true
    tooltipDelay: root ? root.tooltipDelay : 450
    contextAppId: root ? root.contextAppId : ""
  }
}
