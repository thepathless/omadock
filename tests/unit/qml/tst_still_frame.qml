// Offscreen StillFrame regression test, run by tests/unit/test_still_frame.py
// when qmltestrunner is installed. components/thumbs is copied beside this
// file in a temp directory by that test.
//
// The crash itself needs a threaded render loop. What is checked here is what
// prevents it: the grabbed item outlives the frame until the grab reports back
// (before the fix it went with the preview, taking the pending result along).
import QtQuick
import QtTest
import "thumbs"

Item {
  id: host
  width: 100; height: 100

  Component {
    id: frames
    StillFrame {
      id: frame
      width: 40; height: 20
      Rectangle { parent: frame.stage; width: 40; height: 20; color: "red" }
    }
  }

  Image { id: probe; cache: false }

  TestCase {
    name: "StillFrame"
    when: windowShown

    property int released: 0

    function makeFrame() {
      released = 0
      var frame = frames.createObject(host)
      frame.stage.Component.destruction.connect(function() { released++ })
      return frame
    }

    function test_keep_stores_a_2x_still() {
      var frame = makeFrame()
      var done = 0
      compare(frame.stage.width, 40)
      verify(frame.keep("0xa", 2, function() { done++ }))
      verify(!frame.keep("0xa", 2), "one grab per stage at a time")
      tryVerify(function() { return done === 1 })
      var entry = Thumbs.get("0xa")
      compare(entry.aspect, 2)
      probe.source = entry.url
      tryCompare(probe, "implicitWidth", 80)
      compare(probe.implicitHeight, 40)
      frame.destroy()
      tryCompare(this, "released", 1)
    }

    function test_frame_destroyed_mid_grab() {
      var frame = makeFrame()
      var stage = frame.stage
      var reported = 0, done = 0
      verify(frame.keep("0xb", 2, function() { done++ }))
      stage.grabbingChanged.connect(function() { reported++ })
      frame.destroy()
      tryVerify(function() { return reported === 1 }, 2000, "the grab must report back after its frame is gone")
      compare(done, 0)
      compare(Thumbs.get("0xb"), null)
      tryCompare(this, "released", 1, 2000, "the stage is released")
    }

    function test_idle_stage_goes_with_its_frame() {
      var frame = makeFrame()
      wait(20)
      compare(released, 0)
      frame.destroy()
      tryCompare(this, "released", 1)
    }
  }
}
