pragma Singleton
import QtQuick

// The last still of each window the previews have shown, kept small, so a
// preview opens with a picture at once instead of an empty card while the
// compositor delivers a fresh frame (60 to 90 ms). A singleton: every dock
// and every card stack shares the one store.
//
// An entry holds the ItemGrabResult itself, whose url is only good while the
// result lives. `max` entries, oldest out first: a card-sized image each, so
// the whole store stays in the low megabytes.
QtObject {
  id: thumbs

  readonly property int max: 32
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
  }
}
