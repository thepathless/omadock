import QtQuick

// The life of one tooltip, shared by every tooltip in the dock.
// `want` is the caller's condition (hovered, dwell done, not blocked).
// The tooltip fades in when wanted, stays hideDelay ms after it no longer
// is, then fades out; `alive` keeps its popup window until the fade ends.
// While any tooltip is alive the dock is "warm" (dockRoot.tooltipsAlive),
// and callers skip the dwell, so moving from icon to icon does not make the
// user wait again.
//
// Handoff: when another tooltip comes alive (the count goes up) while this
// one is no longer wanted, this one yields at once instead of holding and
// fading. Two window previews are large enough to overlap, and the old one
// lingering under the new one read as a ghost. Leaving the dock for nothing
// keeps the hold and the fade.
Item {
  id: life

  property var dockRoot: null
  property bool want: false
  property int hideDelay: 200
  property int fadeMs: dockRoot ? dockRoot.motion.fast : 120
  // Whether the tooltip lifts as it fades in (Full only), for TooltipWindow.
  readonly property bool rises: dockRoot ? dockRoot.motion.rise : true

  property bool alive: false
  // 0 = hidden, 1 = shown; drives opacity and the small rise.
  property real level: 0
  Behavior on level {
    enabled: !life.yielding && !life.takingOver
    NumberAnimation { duration: life.fadeMs; easing.type: Easing.OutCubic }
  }
  // True from the moment another tooltip takes over until this one is gone.
  property bool yielding: false
  // True while this tooltip is taking over from another: it is drawn whole
  // at once, so the swap is one frame and not a fade out of nothing.
  property bool takingOver: false

  width: 0
  height: 0

  readonly property bool warm: dockRoot ? dockRoot.tooltipsAlive > 0 : false

  onWantChanged: {
    if (life.want) {
      hold.stop()
      release.stop()
      life.yielding = false
      life.takingOver = life.warm && !life.alive
      life.alive = true
      life.level = 1
      life.takingOver = false
    } else if (life.alive) {
      hold.restart()
    }
  }

  Timer {
    id: hold
    interval: life.hideDelay
    onTriggered: life.level = 0
  }

  // Another tooltip came alive while this one was held or fading.
  property int _seenAlive: dockRoot ? dockRoot.tooltipsAlive : 0
  Connections {
    target: life.dockRoot
    function onTooltipsAliveChanged() {
      var more = life.dockRoot.tooltipsAlive > life._seenAlive
      life._seenAlive = life.dockRoot.tooltipsAlive
      if (!more || life.want || !life.alive || life.yielding) return
      hold.stop()
      life.yielding = true
      life.level = 0
      release.restart()
    }
  }

  // A yielding tooltip is drawn empty for a couple of frames before its popup
  // goes: a compositor that fades closing popups (Hyprland can) would
  // otherwise fade out the last full frame, which is the ghost again.
  Timer {
    id: release
    interval: 34
    onTriggered: if (!life.want) { life.alive = false; life.yielding = false }
  }

  onLevelChanged: if (life.level === 0 && !life.want && !life.yielding) life.alive = false

  property bool _counted: false
  onAliveChanged: {
    if (!life.dockRoot) return
    if (life.alive && !life._counted) { life.dockRoot.tooltipsAlive++; life._counted = true }
    else if (!life.alive && life._counted) { life.dockRoot.tooltipsAlive--; life._counted = false }
  }
  Component.onDestruction: if (life._counted && life.dockRoot) life.dockRoot.tooltipsAlive--
}
