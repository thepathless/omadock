// Offscreen TooltipLife regression test, run by tests/unit/test_tooltip_life.py
// when qmltestrunner is installed. TooltipLife.qml is copied beside this file
// in a temp directory by that test.
import QtQuick
import QtTest

Item {
  id: host
  width: 10; height: 10
  QtObject {
    id: mock
    property int tooltipsAlive: 0
    property int tooltipClaims: 0
    property var motion: ({ fast: 10, slow: 100, base: 100, rise: true })
  }
  TooltipLife { id: a; dockRoot: mock; want: false }
  TooltipLife { id: b; dockRoot: mock; want: false }

  TestCase {
    name: "TooltipLife"
    function test_reclaim_within_release() {
      a.want = true
      compare(a.alive, true)
      wait(30)
      compare(a.level, 1)
      a.want = false
      compare(a.alive, true)
      b.want = true
      compare(a.yielding, true)
      compare(a.level, 0)
      compare(b.alive, true)
      wait(20)
      compare(b.level, 1)
      a.want = true
      compare(a.alive, true)
      compare(a.level, 1)
      compare(a.yielding, false)
      b.want = false
      compare(b.yielding, true)
      compare(b.level, 0)
      wait(70)
      compare(b.alive, false)
      compare(a.alive, true)
      compare(a.level, 1)
      a.want = false
      b.want = false
    }
    function test_leave_keeps_hold_fade() {
      a.want = false; b.want = false
      wait(50)
      a.want = true
      compare(a.alive, true)
      wait(30)
      compare(a.level, 1)
      a.want = false
      compare(a.alive, true)
      compare(a.level, 1)
      wait(240)
      compare(a.alive, false)
    }
  }
}
