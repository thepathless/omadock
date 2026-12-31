pragma Singleton
import QtQuick

// The last still of each window the previews have shown, kept small, so a
// preview opens with a picture at once instead of an empty card while the
// compositor delivers a fresh frame (60 to 90 ms). A singleton: every dock
// and every card stack shares the one store.
//
// An entry holds the ItemGrabResult itself, whose url is only good while the
// result lives. At most 12 entries, oldest out first, each a card-sized 2x
// still (worst case about 6 MB total instead of an unbounded per-window
// buffer). `revision` changes on every put so bindings re-read the store.
QtObject {
  id: thumbs

  readonly property int max: 12
  property int revision: 0
  property var _byAddress: ({})
  property var _order: []

  function get(address) {
    var e = address ? thumbs._byAddress[address] : null
    return e ? e : null
  }

  // Whether the still for this window was taken within the last `ms`.
  function fresh(address, ms) {
    var e = thumbs.get(address)
    return !!e && Date.now() - e.at < ms
  }

  function put(address, result, aspect) {
    if (!address || !result || !result.url) return
    var at = thumbs._order.indexOf(address)
    if (at >= 0) thumbs._order.splice(at, 1)
    thumbs._order.push(address)
    thumbs._byAddress[address] = { url: result.url, result: result, aspect: aspect > 0 ? aspect : 1.6, at: Date.now() }
    while (thumbs._order.length > thumbs.max) delete thumbs._byAddress[thumbs._order.shift()]
    thumbs.revision++
  }

  // Stages: the items stills are grabbed from (see StillFrame). They belong to
  // this singleton, so a pending grab outlives the preview it was taken in.
  readonly property Item _attic: Item {}
  readonly property Component _stage: Component {
    Item {
      property bool grabbing: false
      property bool retired: false
      anchors.fill: parent
    }
  }

  function stageFor(host) {
    var stage = thumbs._stage.createObject(thumbs._attic)
    stage.parent = host
    return stage
  }

  // The frame is gone. An idle stage goes with it; one with a grab in flight
  // goes when the grab reports back. A popup closed before its next frame
  // never reports: its render thread has long stopped when the delay ends.
  function retire(stage) {
    if (!stage || stage.retired) return
    stage.retired = true
    stage.destroy(stage.grabbing ? 10000 : 0)
  }

  // One grab per stage at a time. A result that lands after the frame has
  // gone is dropped: the stage may have been emptied before it was drawn.
  function keep(stage, address, aspect, size, done) {
    if (!stage || stage.retired || stage.grabbing || !address) return false
    stage.grabbing = stage.grabToImage(function(result) {
      stage.grabbing = false
      if (stage.retired) { stage.destroy(); return }
      thumbs.put(address, result, aspect)
      if (done) done()
    }, size)
    return stage.grabbing
  }
}
