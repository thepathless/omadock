import QtQuick 6.11

// The wave's pointer, cushioned: the dock follows the cursor with a short lag
// instead of taking its position on the spot (the macOS dock's slightly
// weighted feel).
//
// Cushioning the raw reading with a Behavior is what this replaces, and the
// reason is measured: the wave's target IS the pointer, which moves on every
// input event (125/s here), so the Behavior restarts its whole easing per
// event. The row then trails the cursor by the easing's full duration and the
// frame pacing collapses (30-33% of frames more than 25 ms late, against 7-10%
// when the row takes the pointer directly); at 0 ms each retarget leaves a
// running animation behind that pegs a core.
//
// A frame-driven follow (FrameAnimation) is not it either: asking for a frame
// on every tick doubles the draws per vsync and measured 21-49% late frames.
// So the cushion is applied per EVENT, stepping a time-based decay toward the
// pointer: the row keeps exactly the update cadence it has when following the
// pointer directly (60 fps, 7-9% late), and the filter only shapes where it
// lands. A single ease finishes the last few pixels once the pointer pauses.
// Nothing runs while the pointer is still, so an idle dock costs nothing.
//
// `presence` is the other half of the macOS feel: arriving at the dock grows
// the row from nothing over ~170ms instead of snapping every tile to full
// size on the first motion event, and leaving shrinks it back from the last
// reading. One ease per arrival/departure, never retargeted by pointer motion.
Item {
  id: follower
  // Not drawn: it owns the follow, nothing else.
  width: 0; height: 0; visible: false

  property var dockRoot: null
  property var hover: null
  readonly property var root: follower.dockRoot
  readonly property var motion: follower.root ? follower.root.motion : null
  // Lag time constant in ms: 0 (animations off) follows the pointer exactly.
  readonly property real tau: follower.motion ? follower.motion.follow : 0

  // Only the wave needs a cushion; zoom and off read no pointer at all.
  readonly property bool tracking: !!follower.hover && follower.hover.hovered
    && (!follower.root || follower.root.waveHover)
  // The pointer in the row's unmagnified frame (read where the wave cannot
  // reach it), or far away while it is off the dock.
  readonly property real target: follower.tracking
    ? follower.root.wavePointerAt(follower.hover.point.scenePosition.x) : -1e6
  // What every tile reads.
  property real value: -1e6
  // How much of the wave is on screen (0..1): the macOS dock does not snap its
  // icons to full size the instant the pointer touches it, it grows them. One
  // ease per arrival and per departure - never retargeted by pointer motion,
  // because that is what makes the row trail the cursor.
  property real presence: 0

  // Wall clock of the previous step: the lag is a decay in TIME, so a slow
  // sweep and a flick are cushioned by the same amount.
  property double lastAt: 0

  function snap() { rest.stop(); settle.stop(); follower.value = follower.target }

  function easePresence(to) {
    arrival.stop()
    if (!follower.motion || follower.motion.level === "off") { follower.presence = to; return }
    arrival.from = follower.presence
    arrival.to = to
    arrival.duration = follower.motion.level === "reduced" ? 90 : 170
    arrival.start()
  }
  NumberAnimation {
    id: arrival
    target: follower
    property: "presence"
    easing.type: Easing.OutCubic
  }

  onTargetChanged: {
    // Off the dock the reading is meaningless; the last one is kept so the
    // presence ease has somewhere to shrink from.
    if (!follower.tracking) return
    if (follower.tau <= 0) { follower.snap(); return }
    settle.stop()
    var now = Date.now()
    if (follower.lastAt === 0) follower.value = follower.target
    else follower.value += (follower.target - follower.value)
      * (1 - Math.exp(-Math.min(50, Math.max(1, now - follower.lastAt)) / follower.tau))
    follower.lastAt = now
    rest.restart()
  }
  onTrackingChanged: {
    if (follower.tracking) {
      follower.value = follower.target
      follower.lastAt = 0
      follower.easePresence(1)
    } else {
      // A settle ease still running would chase the off-dock sentinel and
      // skip the departure shrink.
      rest.stop()
      settle.stop()
      follower.easePresence(0)
    }
  }
  onTauChanged: if (follower.tau <= 0 && follower.tracking) follower.snap()

  // The pointer has paused: ease the last few pixels of lag out.
  Timer {
    id: rest
    interval: 45
    onTriggered: if (follower.tracking && Math.abs(follower.value - follower.target) > 0.05) settle.restart()
  }
  NumberAnimation {
    id: settle
    target: follower; property: "value"
    to: follower.target
    duration: follower.motion ? Math.round(follower.motion.follow * 2.5) : 0
    easing.type: Easing.OutCubic
  }
}
