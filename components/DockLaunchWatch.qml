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
  function step(event) { watch.phase = DockLaunch.watchStep(watch.phase, event) }
  onWantedChanged: watch.step(watch.wanted ? "want" : "unwant")
  Component.onCompleted: if (watch.wanted) watch.step("want")

  function launched(desktopId) {
    var list = watch.docks || []
    var focused = Hyprland.focusedMonitor ? String(Hyprland.focusedMonitor.name) : ""
    var marks = DockLaunch.marks(list, desktopId, focused)
    for (var i = 0; i < list.length; i++)
      if (marks[i]) list[i].markLaunching(marks[i].appId, marks[i].windows)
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
    // restart): watchStep tells them apart.
    onExited: watch.step("exited")
  }
  Timer {
    id: retry
    interval: 5000
    running: watch.phase === "backoff"
    onTriggered: watch.step("retry")
  }
}
