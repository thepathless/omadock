import QtQuick
import Quickshell.Io
import Quickshell.Hyprland
import "../DockLaunch.js" as DockLaunch

// Launches the dock did not start bounce too (launchBounceFrom: "anywhere"),
// as on macOS. scripts/launch-watch.py reports each desktop entry GIO
// launches; every dock marks the tile it belongs to as starting, exactly as
// its own launches do (markLaunching: until the app gains a window, or the
// launch timeout). One watcher serves all docks; it runs only while one of
// them wants it.
Item {
  id: watch
  visible: false
  // The docks (DockHost's Variants instances).
  property var docks: []

  readonly property bool wanted: DockLaunch.wanted(watch.docks)
  // DockLaunch.watchStep's state: the process runs only in "running", and the
  // retry timer only in "backoff", so neither outlives the demand for it.
  property string phase: "off"
  property int retries: 0
  property double runStarted: 0
  function step(event) { watch.phase = DockLaunch.watchStep(watch.phase, event) }
  onWantedChanged: {
    if (!watch.wanted) watch.retries = 0
    watch.step(watch.wanted ? "want" : "unwant")
  }
  onPhaseChanged: if (watch.phase === "running") watch.runStarted = Date.now()
  Component.onCompleted: if (watch.wanted) watch.step("want")

  function launched(desktopId) {
    var list = watch.docks || []
    var focused = Hyprland.focusedMonitor ? String(Hyprland.focusedMonitor.name) : ""
    var marks = DockLaunch.marks(list, desktopId, focused)
    for (var i = 0; i < list.length; i++) {
      if (marks[i]) {
        watch.retries = 0
        list[i].markLaunching(marks[i].appId, marks[i].windows)
      }
    }
  }

  Process {
    id: proc
    running: watch.phase === "running"
    command: ["python3", decodeURIComponent(Qt.resolvedUrl("../scripts/launch-watch.py").toString().replace(/^file:\/\//, ""))]
    stdout: SplitParser {
      splitMarker: "\n"
      onRead: function(line) {
        var launch = DockLaunch.parseLaunch(line)
        if (launch) watch.launched(launch.id)
      }
    }
    // Stopped on purpose ("stopping"), or ended on its own (a session bus
    // restart): watchStep tells them apart. Consecutive quick exits back off
    // 5s, 10s ... capped at 60s instead of waking forever every 5 seconds
    // when busctl or the session bus is unavailable.
    onExited: {
      if (watch.phase === "running") {
        if (Date.now() - watch.runStarted < 10000) watch.retries = Math.min(6, watch.retries + 1)
        else watch.retries = 0
      }
      watch.step("exited")
    }
  }
  Timer {
    id: retry
    interval: Math.min(60000, 5000 * Math.pow(2, Math.max(0, watch.retries - 1)))
    running: watch.phase === "backoff"
    onTriggered: watch.step("retry")
  }
}
