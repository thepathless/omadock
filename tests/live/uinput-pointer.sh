#!/usr/bin/env bash
# A REAL pointer for the live suites: a transient absolute uinput device that
# moves the cursor with motion events, across the whole layout (headless
# outputs included). Source it, start it after the output exists, then move it.
#
# Why not `hyprctl dispatch cursor.move`: that is a warp. The cursor appears in
# its new place with no motion delivered to the surface under it, so a dock's
# hover never engages and a suite that drives hover that way asserts resting
# state forever (tests/live/macos-tooltip.sh was red for a release this way,
# with 14 assertions failing on every tree). uinput absolute motion is the
# mechanism that does hover the real dock.
#
#   . tests/live/uinput-pointer.sh
#   pointer_start || exit 1                 # the layout is read here
#   read -r SCR MX MY MW MH MS <<<"$(pointer_screen_geometry "$HEADLESS_OWNER_MONITORS")"
#   pointer_sweep $((MX + x0)) $((MY + y0)) $((MX + x)) $((MY + y))
#   pointer_move $x $y                      # a small nudge inside a tile
#   pointer_stop                            # destroys the device
#   pointer_restore "$ox" "$oy"             # warp the owner's cursor back
#
# Fails closed: no python3, no hyprctl or a /dev/uinput the user cannot write
# is reported and refused rather than silently testing nothing. pointer_stop
# is safe to call twice and from a cleanup trap; pointer_devices must read 0
# afterwards or the suite leaves an input device behind.

POINTER_HELPER="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/uinput-pointer.py"
POINTER_PID=""

# The layout's logical size: the absolute device's range, so a global point
# maps to itself on every output.
pointer_layout() {
  hyprctl -j monitors | python3 -c '
import json, sys
m = json.load(sys.stdin)
print(max(x["x"] + int(x["width"] / x["scale"]) for x in m),
      max(x["y"] + int(x["height"] / x["scale"]) for x in m))'
}

# The headless output's geometry, as the globals a pointer move uses: the
# monitor the probe is on is the one that was not there before. Argument: the
# owner's monitor list recorded before the output was created.
pointer_screen_geometry() {
  local monfile m
  monfile=$(mktemp "${TMPDIR:-/tmp}/omadock-pointer-monitors-XXXXXX") || return 1
  hyprctl -j monitors > "$monfile" 2>/dev/null || { rm -f "$monfile"; return 1; }
  m=$(python3 - "$monfile" "$1" <<'PY'
import json, sys
owner = set(sys.argv[2].replace("*", "").split())
m = next((m for m in json.load(open(sys.argv[1])) if m["name"] not in owner), None)
if m is None:
    sys.exit(1)
print(m["name"], m["x"], m["y"], m["width"], m["height"], m["scale"])
PY
)
  rm -f "$monfile"
  [ -n "$m" ] && printf '%s\n' "$m"
}

pointer_start() {
  local size ready
  command -v python3 >/dev/null || { echo "pointer: no python3 on PATH" >&2; return 1; }
  command -v hyprctl >/dev/null || { echo "pointer: no hyprctl on PATH" >&2; return 1; }
  [ -w /dev/uinput ] || { echo "pointer: /dev/uinput is not writable" >&2; return 1; }
  size=$(pointer_layout) || return 1
  # `coproc NAME` sets NAME_PID itself, which is what pointer_stop waits on.
  coproc POINTER { exec python3 "$POINTER_HELPER" $size; }
  read -r -t 5 -u "${POINTER[0]}" ready || ready=""
  if [ "$ready" != "ready" ]; then
    echo "pointer: the device did not start (${ready:-no answer})" >&2
    pointer_stop
    return 1
  fi
  echo "pointer: an absolute uinput device over ${size// /x}"
}

_pointer_cmd() {
  [ -n "$POINTER_PID" ] || return 1
  local ack
  printf '%s\n' "$*" >&"${POINTER[1]}" || return 1
  read -r -t 5 -u "${POINTER[0]}" ack || ack=""
  [ "$ack" = "ok" ] || { echo "pointer: ${ack:-no answer} for: $*" >&2; return 1; }
}

# Nine motions over 120 ms: a hand moving onto a tile, not a teleport.
pointer_sweep() { _pointer_cmd sweep "$1" "$2" "$3" "$4"; }
pointer_move() { _pointer_cmd move "$1" "$2"; }

pointer_stop() {
  [ -n "$POINTER_PID" ] || return 0
  _pointer_cmd quit >/dev/null 2>&1
  wait "$POINTER_PID" 2>/dev/null
  POINTER_PID=""
  unset POINTER
}

# The global rect of the layer `pid` owns on `screen`: x y w h.
#
# A pointer target measured from the output's bottom assumes the probe's
# surface sits there, and it need not: another dock on the same output takes
# an exclusive zone and lifts it (the owner's dock follows a new output too),
# so the tile is not where the output's height says. tests/live/macos-tooltip.sh
# was 14 assertions red for a release on exactly this - every hover landed
# outside its surface, in the other dock's strip. Matching the layer by the
# probe's own PID cannot pick the wrong one.
pointer_layer_rect() {
  local dump rect
  dump=$(mktemp "${TMPDIR:-/tmp}/omadock-pointer-layers-XXXXXX") || return 1
  hyprctl -j layers > "$dump" 2>/dev/null || { rm -f "$dump"; return 1; }
  # The dump goes through a file, not the pipe: a heredoc program would take
  # the pipe's place as stdin and the script would read itself as JSON.
  rect=$(python3 - "$dump" "$1" "${2:-0}" <<'PY'
import json, sys
screen, want = sys.argv[2], int(sys.argv[3])
l = next((l for mon, m in json.load(open(sys.argv[1])).items() if mon == screen
          for arr in (m.get("levels") or {}).values() for l in arr
          if l.get("pid") == want and str(l.get("namespace", "")).startswith("omadock")), None)
if l is None:
    sys.exit(1)
print(l["x"], l["y"], l["w"], l["h"])
PY
)
  rm -f "$dump"
  [ -n "$rect" ] && printf '%s\n' "$rect"
}

# Where the pointer really is, against where it was sent. A silent miss is
# what let this suite assert resting state for a release, so a move is
# checked, not assumed. The device's integer range rounds by up to a pixel.
pointer_landed() {
  local cur cx cy dx dy
  cur=$(hyprctl -j cursorpos | python3 -c 'import json,sys; d=json.load(sys.stdin); print(d["x"], d["y"])')
  printf '   pointer -> %s (asked %s,%s)\n' "$cur" "$1" "$2"
  read -r cx cy <<<"$cur"
  dx=$((cx - $1)); dy=$((cy - $2))
  [ "${dx#-}" -le 2 ] && [ "${dy#-}" -le 2 ]
}

# The owner's cursor goes back where they left it (a warp is fine for that).
pointer_restore() {
  hyprctl dispatch "hl.dsp.cursor.move({ x = ${1:-0}, y = ${2:-0} })" >/dev/null 2>&1
}

# How many live pointers this suite's device left behind; a clean run reads 0.
pointer_devices() {
  grep -c "omadock-live-pointer" /proc/bus/input/devices 2>/dev/null || true
}
