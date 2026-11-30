#!/usr/bin/env bash
# Live (NON-INTRUSIVE): a real click on the visible top of a magnified icon
# must open the app.
#
# This is the one input path with no live gate until now. The wave draws a
# tile's artwork upward from the slot floor - ~18px above the slot at the macOS
# look's 1.6 peak - so the top of a magnified icon is painted outside the tile
# that owns it. Every surface in the chain that decides whether that click
# counts reads DockStyleLogic.artBox: the tile's MouseArea grows by the art's
# rise, the card's hover region reaches the same height and the window's input
# mask reaches it too. Unit tests can only read that wiring; this suite clicks
# it.
#
# The click is real: a uinput absolute device and a BTN_LEFT press/release
# (tests/live/uinput-pointer.sh - Wayland has no synthetic click, and a warp
# delivers no motion, so a dock never hovers). The app it clicks is a synthetic
# desktop entry the suite writes into its own XDG_DATA_HOME:
#
#   Exec=/bin/sh -c "echo edge > <marker>"
#
# so the marker file is the end-to-end proof that the click reached the tile's
# activation and the launch path - not just that some MouseArea saw a press.
# A second click 10px above the drawn art (still inside the card's hover, so
# the wave stays up) must do nothing: without it, a "click anywhere opens the
# app" would pass as well.
#
# Runs on a headless output against the probe's own HOME, with the dock always
# visible (autohide off in the suite's copy) and its own wave look, so the
# premise does not depend on the owner's settings. The owner's config is only
# read; the pointer goes back where it was and probe_cleanup re-checks the
# owner's file md5, shell PID and monitor list.

set -u
cd "$(dirname "${BASH_SOURCE[0]}")/../.." || exit 1

OWNER_CFG="${HOME}/.config/omarchy/omadock.json"
APP_ID="omadock-probe-click"
fail=0
fail() { echo "   FAIL: $*" >&2; fail=1; }
note() { echo "   $*"; }
owner_md5() { md5sum "$OWNER_CFG" 2>/dev/null | cut -d' ' -f1; }
monitor_state() {
  hyprctl -j monitors | python3 -c '
import json, sys
d = json.load(sys.stdin)
print(" ".join(m["name"] + ("*" if m["focused"] else "") for m in d))'
}
command -v hyprctl >/dev/null || { echo "   cannot run: no hyprctl on PATH" >&2; exit 1; }
command -v gtk-launch >/dev/null || { echo "   cannot launch: no gtk-launch on PATH" >&2; exit 1; }
[ -w /dev/uinput ] || { echo "   cannot click: /dev/uinput is not writable" >&2; exit 1; }

SCRATCH=$(mktemp -d "${TMPDIR:-/tmp}/omadock-click-XXXXXX") || exit 1
XDG_DIR="$SCRATCH/xdg"
MARK="$SCRATCH/clicked"
SYNTH="$SCRATCH/omadock.json"
mkdir -p "$XDG_DIR/applications"
cat > "$XDG_DIR/applications/$APP_ID.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=OmaDock Probe Click
Comment=Synthetic entry for tests/live/click-edge.sh
Exec=/bin/sh -c "echo edge > $MARK"
Icon=application-x-executable
Terminal=false
NoDisplay=false
EOF
python3 - "$OWNER_CFG" "$SYNTH" <<'PY'
import json, sys
conf = json.load(open(sys.argv[1]))
conf["autohide"] = False
conf["intelligentAutohide"] = False
# The premise: a magnifying wave, so the drawn art rises above its slot and
# there is a strip outside the tile to click.
conf["hoverEffect"] = "wave"
conf["magnifyPeak"] = 1.6
conf["animations"] = "full"
# A hover callout is its own surface and can sit over the art's top edge; this
# suite is about the click chain, so the row shows no tooltip.
conf["showTooltips"] = False
json.dump(conf, open(sys.argv[2], "w"), indent=2)
PY
OWNER_MD5=$(owner_md5)
OWNER_MONITORS=$(monitor_state)
CURSOR=$(hyprctl -j cursorpos | python3 -c 'import json,sys; d=json.load(sys.stdin); print(d["x"], d["y"])')

# shellcheck source=tests/live/headless.sh
. tests/live/headless.sh
# shellcheck source=tests/live/uinput-pointer.sh
. tests/live/uinput-pointer.sh
cleanup() {
  pointer_stop
  if [ -n "${CURSOR:-}" ]; then
    read -r ox oy <<<"$CURSOR"
    pointer_restore "$ox" "$oy"
  fi
  if declare -F probe_cleanup >/dev/null; then probe_cleanup >/dev/null 2>&1; fi
  rm -rf "$SCRATCH"
  headless_stop >/dev/null 2>&1
}
trap cleanup EXIT

echo "-- pre-flight: a synthetic app, a headless output and the owner's config"
headless_start "$SYNTH" || { echo "   FAIL: no headless output" >&2; exit 1; }
# headless_start pins autohide on for its own safety; this suite measures a
# visible row, so its copy turns it off again before probe.sh reads it.
python3 - "$PROBE_CFG_SRC" <<'PY'
import json, sys
conf = json.load(open(sys.argv[1]))
conf["autohide"] = False
conf["intelligentAutohide"] = False
json.dump(conf, open(sys.argv[1], "w"), indent=2)
PY
# The dock's app list, and gtk-launch's, are this directory: the synthetic
# entry is visible to both and the owner's data directory is never written.
export XDG_DATA_HOME="$XDG_DIR"
PROBE_BODY="$PWD/tests/live/click-edge-shell.qml"
export PROBE_BODY
# shellcheck source=tests/live/probe.sh
. tests/live/probe.sh

probe_start || { echo "   FAIL: the probe never started" >&2; exit 1; }
# probe_start hides the dock after applying its config; this suite measures a
# visible row, so it is shown again on its own headless output.
probe_ipc reveal >/dev/null 2>&1 || fail "reveal did not answer"
# probe.sh checked its *source*; from here on the owner's own file is the one
# that must not move.
PROBE_OWNER_CFG="$OWNER_CFG"
PROBE_OWNER_MD5=$(owner_md5)
body() { qs -p "$PROBE_DIR" ipc call omadock-test "$@"; }
state() { body read "$APP_ID" 2>/dev/null; }
jget() { python3 -c 'import json,sys; d=json.load(sys.stdin); print(d.get(sys.argv[1]))' "$1" 2>/dev/null; }
tile_field() { python3 -c 'import json,sys; print((json.load(sys.stdin).get("tile") or {}).get(sys.argv[1]))' "$1" 2>/dev/null; }
hovered() { python3 -c 'import json,sys; print(json.load(sys.stdin).get("hover",{}).get("card"))' 2>/dev/null; }

known=$(body prepare "$APP_ID" | jget known)
[ "$known" = "True" ] || { fail "the dock does not know the synthetic entry ($APP_ID)"; exit 1; }
for _ in $(seq 40); do
  cur=$(state)
  [ "$(printf '%s' "$cur" | jget tile)" != "None" ] && break
  sleep 0.25
done
cur=$(state)
[ "$(printf '%s' "$cur" | jget tile)" != "None" ] || { fail "the dock never built a tile for $APP_ID"; exit 1; }
[ "$(printf '%s' "$cur" | jget visible)" = "True" ] || fail "the probe dock is not visible on its own output"
[ "$(printf '%s' "$cur" | jget hoverEffect)" = "wave" ] || fail "the probe look is not the wave"
note "tile: $APP_ID, hover $(printf '%s' "$cur" | jget hoverEffect), peak $(printf '%s' "$cur" | jget peak)"

geo=$(pointer_screen_geometry "$HEADLESS_OWNER_MONITORS") || { fail "the headless output vanished"; exit 1; }
read -r SCREEN MX MY _MW _MH MS <<<"$geo"
[ "$MS" = "1" ] || fail "the probe output is scaled ($MS); the pointer mapping assumes 1"
pointer_start || { fail "cannot click: no uinput pointer"; exit 1; }
LAYER=$(pointer_layer_rect "$SCREEN" "$PROBE_PID") || { fail "the probe's layer is not on the output"; exit 1; }
read -r LX LY _LW _LH <<<"$LAYER"
AWAY_X=$((MX + 30)); AWAY_Y=$((MY + 30))

# Hover the tile until the wave has grown it, so the art is above its slot.
centre=$(state | python3 -c '
import json, sys
i = json.load(sys.stdin)["tile"]["icon"]
print(round(i["x"] + i["w"] / 2), round(i["y"] + i["h"] / 2))')
read -r cx cy <<<"$centre"
pointer_sweep "$AWAY_X" "$AWAY_Y" "$((LX + cx))" "$((LY + cy))"
grown=0
for _ in $(seq 20); do
  cur=$(state)
  if [ "$(printf '%s' "$cur" | hovered)" = "True" ] && python3 -c 'import json,sys; sys.exit(0 if (json.load(sys.stdin).get("tile") or {}).get("scale", 0) > 1.3 else 1)' <<<"$cur"; then
    grown=1
    break
  fi
  sleep 0.2
done
[ "$grown" = "1" ] || { fail "the tile never magnified under the pointer"; exit 1; }
cur=$(state)

# The point under test: the drawn art's own top edge, 3px inside it.
edge=$(printf '%s' "$cur" | python3 -c '
import json, sys
t = json.load(sys.stdin)["tile"]
i, b = t["icon"], t["box"]
x, y = round(i["x"] + i["w"] / 2), round(i["y"] + 3)
# 1 only when the point is really above the slot top: the strip the click used
# to lose. Otherwise the premise (a magnified icon) is not there.
print(x, y, 1 if y < b["y"] - 2 else 0)')
read -r ix iy strip <<<"$edge"
[ "$strip" = "1" ] || { fail "the art did not rise above its slot; there is no strip to click"; exit 1; }
EX=$((LX + ix)); EY=$((LY + iy))
note "hovered scale $(printf '%s' "$cur" | tile_field scale), art $(printf '%s' "$cur" | tile_field rise) px above its slot: clicking $EX,$EY"

echo
echo "-- click the visible top of the magnified icon"
pointer_click "$EX" "$EY"
for _ in $(seq 25); do [ -f "$MARK" ] && break; sleep 0.2; done
if [ -f "$MARK" ]; then
  note "the click launched the app: $(cat "$MARK")"
  [ "$(cat "$MARK")" = "edge" ] || fail "the marker holds \"$(cat "$MARK")\", not the app's own output"
else
  fail "a click on the art's top edge did not open the app"
fi

echo
echo "-- a click above the drawn art does nothing"
rm -f "$MARK"
pointer_move "$EX" "$((EY - 13))"
sleep 0.4
cur=$(state)
[ "$(printf '%s' "$cur" | hovered)" = "True" ] || fail "the wave collapsed above the card (the hover region must reach the art)"
python3 -c 'import json,sys; sys.exit(0 if (json.load(sys.stdin).get("tile") or {}).get("scale", 0) > 1.3 else 1)' <<<"$cur" \
  || fail "the tile un-magnified above the card"
pointer_click "$EX" "$((EY - 13))"
sleep 1.2
if [ -f "$MARK" ]; then
  fail "a click 10px above the drawn art still opened the app"
else
  note "no launch: the click area ends with the art plus its 4px cushion"
fi

echo
echo "-- the dock's log and the owner's side"
ERR_RE="(TypeError|ReferenceError|is not a function|is not defined|Cannot read property|Unable to assign)"
if grep -inE "$ERR_RE" "$PROBE_DIR/probe.log" | head -5 > "$PROBE_DIR/log-errors.txt" && [ -s "$PROBE_DIR/log-errors.txt" ]; then
  sed 's/^/   /' "$PROBE_DIR/log-errors.txt" >&2
  fail "a runtime error in the dock's log while the click was driven"
else
  note "no runtime error in the dock's log"
fi
[ "$(owner_md5)" = "$OWNER_MD5" ] || fail "the owner's omadock.json changed"
note "owner's omadock.json unchanged (md5 $OWNER_MD5)"
read -r OX OY <<<"$CURSOR"
pointer_restore "$OX" "$OY"
pointer_stop
[ "$(pointer_devices)" = "0" ] || fail "the pointer device outlived the suite"
probe_cleanup || exit 1
headless_stop || fail "the owner's monitor list did not come back"
[ "$(monitor_state)" = "$OWNER_MONITORS" ] || fail "the owner's monitor list is not back"

echo
if [ "$fail" = "0" ]; then
  echo "CLICK-EDGE PASSED: a click on the icon's top edge opens the app, and a click above the art opens nothing"
else
  echo "CLICK-EDGE FAILED" >&2
fi
exit $fail
