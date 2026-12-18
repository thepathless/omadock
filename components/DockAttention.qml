import QtQuick
import qs.Commons
import "../DockAttention.js" as DockAttention

// A tile's bounce and pulse. DockAttention.js decides what shows and when an
// attention request ends; this runs the hop, the pulse and the brief
// countdown, and tells it when a request arrives, a hop lands or the
// countdown runs out. The tile reads bounceY, pulse and launchLanding.
Item {
  id: att
  visible: false

  property var root: null
  property var motion: null
  // The tile is marked urgent and is not in front (DockItem.urgent).
  property bool urgent: false
  property bool starting: false
  // The keys urgentMap can hold for the tile: its app id and window addresses.
  property var keys: []
  property bool taskFailed: false
  property var taskInfo: null
  // The tile's icon and its centre (tile coordinates), for the peek over a
  // hidden dock's edge.
  property url iconSource
  property real iconCenterX: 0
  // Whether the tile's own RowSlot is actually shown (not hidden by fit
  // overflow, fully tiled/minimized, or leaving): a hidden slot has no place
  // to peek from. Stop at the slot: the card above it is transparent while
  // autohide hides the dock, and a peek must still show over the edge then.
  readonly property bool tileShown: {
    var p = att.parent
    while (p && !(typeof p.appear === "number" && typeof p.shown === "boolean")) p = p.parent
    return !!p && p.visible && p.wanted === true && p.appear > 0.001
  }

  // rest | once | brief | focus (DockAttention.js)
  property string mode: "rest"
  readonly property var view: DockAttention.view(att.mode, {
    launching: att.starting,
    urgent: att.urgent,
    launchBounce: att.root ? att.root.launchBounce : true,
    oneShots: att.oneShots,
    shown: att.root ? att.root.dockVisible : false,
    surface: !(att.root && att.root.floatingWatch && att.root.floatingWatch.scratchpadOpen),
    // Hidden by autohide: not yielding to Omarchy's own dock, not always shown.
    autohidden: !!att.root && att.root.autohide && !att.root.dockVisible
      && !(att.root.floatingWatch && att.root.floatingWatch.yieldDock),
    attentionHop: att.root ? att.root.attentionHop : "same",
    hiddenBounce: att.root ? att.root.hiddenBounce : "wait",
    tileShown: att.tileShown
  })

  property real pulse: 1.0
  // A launch that ended with the icon in the air: its last hop is still
  // landing. "When running" pinned names (labelPinned) wait for it, so the
  // tile widens once the bounce is over. Read from the icon's height, not
  // the animation's running, which turns false at once though the hop
  // runs to its end.
  property bool launchLanding: false
  onStartingChanged: att.launchLanding = !att.starting && att.bounceY < 0

  readonly property bool oneShots: !!att.motion && att.motion.oneShots

  // An attention request for the tile: `eventKind` names the event's source,
  // "" none (DockAttention.requests). Requests are queued and folded late
  // through a child Timer (not Qt.callLater, which would outlive the tile and
  // call into a torn-down delegate) because `urgent` can change before the
  // bindings that name the source (taskFailed, urgentMap) have, and two in
  // one tick must both count.
  property var queued: []
  function ask(eventKind) {
    att.queued = att.queued.concat([eventKind || ""])
    drainLater.restart()
  }
  Timer {
    id: drainLater
    interval: 0
    onTriggered: att.drain()
  }
  function drain() {
    var kinds = att.queued
    att.queued = []
    if (!att.urgent || !att.root || !kinds.length) return
    var next = DockAttention.requests(att.mode, kinds, att.root.urgentMap, att.keys, att.taskFailed, att.root)
    if (next.counts) att.serial++
    att.mode = DockAttention.settle(next.state, att.oneShots)
    if (next.restartCalm) {
      att.calmLeft = DockAttention.countdownMs(att.root)
      att.calmFrom = Date.now()
      if (calm.running) calm.restart()
    }
  }
  // Counts requests, so a hop knows whether one arrived while it was in the air.
  property int serial: 0
  onUrgentChanged: {
    if (att.urgent) att.ask("")
    else att.mode = "rest"
  }
  // A task that fails is a request of its own, also on a tile already urgent;
  // watching the record (not just the boolean) makes a repeated error count.
  onTaskInfoChanged: if (att.taskInfo && att.taskInfo.status === "error") att.ask("window")
  onOneShotsChanged: att.mode = DockAttention.settle(att.mode, att.oneShots)
  Component.onCompleted: att.ask("")

  Connections {
    target: att.root
    // A new urgency event for this tile while it is still marked urgent.
    function onUrgentEventsChanged() {
      if (DockAttention.concerns(att.keys, att.root.urgentEventKeys)) att.ask(att.root.urgentEventKind)
    }
  }

  // Spends only time the dock is shown: an autohidden dock still bounces when
  // it comes up, and hiding it keeps what is left rather than starting over.
  property real calmLeft: 10000
  property real calmFrom: 0
  Timer {
    id: calm
    interval: Math.max(1, att.calmLeft)
    running: att.view.countdown
    onRunningChanged: {
      if (calm.running) att.calmFrom = Date.now()
      else att.calmLeft = DockAttention.spend(att.calmLeft, att.calmFrom, Date.now())
    }
    onTriggered: att.mode = DockAttention.calmed(att.mode)
  }

  // The pulse finishes its breath before it rests; without one-shots it
  // never starts.
  readonly property bool pulsing: att.view.pulse
  onPulsingChanged: if (!att.pulsing && !att.oneShots) att.pulse = 1.0
  SequentialAnimation on pulse {
    running: att.pulsing
    alwaysRunToEnd: true
    loops: Animation.Infinite
    NumberAnimation { from: 1.0; to: 0.35; duration: 650; easing.type: Easing.InOutQuad }
    NumberAnimation { from: 0.35; to: 1.0; duration: 650; easing.type: Easing.InOutQuad }
  }

  // One hop: the height and the state it leaves in are taken at take-off, so
  // a request arriving mid-air shapes the next hop, not this one. The hop in
  // flight lands before the bounce stops (a window appearing mid-air used to
  // snap the icon down).
  property real lift: 0
  property real hopHeight: 1
  property string tookOffIn: "rest"
  property int tookOffSerial: 0
  property real peekX: 0
  readonly property bool peeking: att.view.peek
  // The icon centre in the dock's layer, read again at every hop: the hidden
  // row can change (an app opens or closes) without the layer resizing.
  function placePeek() {
    if (att.parent && att.root && att.root.contentItemRef)
      att.peekX = att.parent.mapToItem(att.root.contentItemRef, att.iconCenterX, 0).x
  }
  onPeekingChanged: if (att.peeking) att.placePeek()
  onTileShownChanged: if (att.peeking) att.placePeek()
  Connections {
    target: att.peeking && att.root ? att.root.contentItemRef : null
    function onWidthChanged() { att.placePeek() }
  }
  // Whether the hop in the air took off as a peek: it lands as one, though
  // the app gains its window or the countdown ends mid-air, while the edge
  // still shows it (view.peekable).
  property bool tookOffPeek: false
  readonly property bool peekInAir: att.tookOffPeek && att.view.peekable && att.lift > 0
  function takeOff() {
    att.tookOffPeek = att.peeking
    if (att.peeking) att.placePeek()
    att.hopHeight = att.view.hop
    att.tookOffIn = att.mode
    att.tookOffSerial = att.serial
  }
  readonly property real bounceY: -Style.space(13) * att.hopHeight * att.lift
  SequentialAnimation on lift {
    running: att.view.bounce
    onStopped: att.launchLanding = false
    alwaysRunToEnd: true
    loops: Animation.Infinite
    ScriptAction { script: att.takeOff() }
    NumberAnimation { from: 0; to: 1; duration: 260; easing.type: Easing.OutQuad }
    NumberAnimation { to: 0; duration: 260; easing.type: Easing.OutBounce }
    ScriptAction { script: { att.launchLanding = false; att.mode = DockAttention.landed(att.mode, att.tookOffIn, att.tookOffSerial === att.serial) } }
    PauseAnimation { duration: att.view.alerting ? 380 : 220 }
  }

  // The peek, in the dock's layer only while a visible tile is peeking or
  // landing a peek hop; it is not kept alive just because the tile is urgent
  // or needs the dock to rise.
  Loader {
    active: !!att.root && att.tileShown && (att.peeking || att.peekInAir)
    parent: att.root ? att.root.contentItemRef : null
    sourceComponent: DockAttentionPeek {
      dock: att.root
      source: att.iconSource
      lift: att.peekInAir ? att.lift : 0
      hopHeight: att.hopHeight
      centerX: att.peekX
      edgeY: att.root && att.root.contentItemRef ? att.root.contentItemRef.height : 0
    }
  }
}
