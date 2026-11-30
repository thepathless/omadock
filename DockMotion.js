// The dock's animation policy (Settings → Motion & Effects → Animations):
// one plan every Behavior and effect reads (Dock.motion), so a level change
// reaches all of them and no file keeps its own idea of "fast". Plain JS with
// no Qt globals, so the node tests run it in a vm context like DockLabels.js.
//
// Timings: fast for fades and colours, base for layout, row items and
// popups, slow for the autohide slide; hover and press keep the magnifier's
// and the press dip's own short timings. Easing: OutCubic entering, InCubic
// leaving (callers pick by direction).
//
//   layout    widths and positions ease (row items, dividers, the card)
//   scale     entering and leaving elements scale (0.6 to 1)
//   rise      popups and tooltips rise a few pixels as they appear
//   oneShots  launch/urgent bounce, pulse, glow ripple, glitch
//   reveal    label typewriter / scramble
//   fade      opacity eases (Reduced keeps only this)
//
// `hover` eases the magnifier's own short step, for zoom. The wave does not use
// it: its target IS the pointer, and easing a target that moves on every event
// only makes the row trail the cursor by the easing's whole duration. It is
// also the one animation an input event can retarget, so at 0 ms (animations
// off) each retarget leaves a running animation behind and the dock pegs a
// core; the tiles disable the Behavior in wave mode and with animations off.
//
// `follow` is the wave's cushion instead (DockWaveFollower): the lag's time
// constant in ms, stepped once per pointer event so the row keeps the update
// cadence it has when it takes the pointer directly, and traded for the macOS
// dock's slightly weighted feel instead of the trailing a Behavior produced.
// Reduced halves it; Off takes the pointer.

var LEVELS = ["full", "reduced", "off"]

function normalizeLevel(v) {
  var s = String(v === undefined || v === null ? "" : v).toLowerCase()
  return LEVELS.indexOf(s) >= 0 ? s : "full"
}

function plan(level) {
  var l = normalizeLevel(level)
  var on = l !== "off"
  var full = l === "full"
  return {
    level: l,
    fast: on ? 120 : 0, base: on ? 180 : 0, slow: on ? 300 : 0,
    hover: on ? 110 : 0, press: on ? 90 : 0,
    follow: full ? 45 : on ? 24 : 0,
    layout: full, scale: full, rise: full, oneShots: full, reveal: full,
    fade: on
  }
}
