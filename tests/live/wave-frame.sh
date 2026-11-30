#!/usr/bin/env bash
# Live (NON-INTRUSIVE): the wave's arrival and departure, measured frame by
# frame on the real row.
#
# components/DockWaveFollower.qml eases a presence factor 0 -> 1 over 170 ms
# (90 ms with Animations: Reduced) when the pointer arrives, and back out from
# the last reading when it leaves. That shape is what distinguishes the macOS
# dock's grow from a snap, and what makes it one ease per arrival instead of one
# per pointer event - the retargeting that once made the row trail the cursor.
#
# A unit test can only read the source. This suite drives a real pointer onto a
# real tile with uinput (tests/live/uinput-pointer.sh: a warp delivers no motion
# and never hovers anything) and samples the dock's own `wavePresence` and the
# tile's `magnifyScale` once per rendered frame (wave-frame-shell.qml). What it
# asserts, and why:
#
#   - the arrival reaches 1 and the departure 0 (the ease completes);
#   - each takes ~170 ms: 110..250 ms of measured frames (the macOS dock's own
#     grow is ~150 ms; the window absorbs frame quantisation at both ends);
#   - presence is monotonic through each, and holds at its end - a per-event
#     retarget restarts the ease, which shows as a dip, and a sweep delivers
#     several motion events during the ease on purpose;
#   - at least four intermediate frames, so "it snapped" cannot pass;
#   - the worst frame gap inside the ease is under 120 ms: a stalled row (the
#     removed magnifier Behavior once cost 299 jiffies / 3 s) is one huge gap.
#
# The numbers it prints are the dataset: the 170 ms is a feel value that can be
# tuned from these, and a regression that changes the shape changes them.
#
# Runs on a headless output (`hyprctl output create headless`) against the
# probe's own HOME with the dock always visible (autohide off in the probe's
# copy); the owner's config is only read, the pointer is put back where it was,
# and probe_cleanup re-checks the owner's file md5, shell PID and monitor list.

set -u
cd "$(dirname "${BASH_SOURCE[0]}")/../.." || exit 1

OWNER_CFG="${HOME}/.config/omarchy/omadock.json"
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
[ -w /dev/uinput ] || { echo "   cannot drive hover: /dev/uinput is not writable" >&2; exit 1; }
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
  headless_stop >/dev/null 2>&1
}
trap cleanup EXIT

echo "-- pre-flight: a headless output, the owner's config and cursor recorded"
headless_start "$OWNER_CFG" || { echo "   FAIL: no headless output" >&2; exit 1; }
# The probe must not hide itself when the pointer leaves the row: the ease's
# departure is measured with the pointer still on the output. headless_start
# pins autohide on, so the suite's own copy turns it off before probe.sh reads
# it. The dock is on a headless output and reserves no edge (probe_start).
python3 - "$PROBE_CFG_SRC" <<'PY'
import json, sys
conf = json.load(open(sys.argv[1]))
conf["autohide"] = False
conf["intelligentAutohide"] = False
json.dump(conf, open(sys.argv[1], "w"), indent=2)
PY
PROBE_BODY="$PWD/tests/live/wave-frame-shell.qml"
export PROBE_BODY
# shellcheck source=tests/live/probe.sh
. tests/live/probe.sh

probe_start || { echo "   FAIL: the probe never started" >&2; exit 1; }
# probe.sh checked its *source* (the suite's synthetic copy); from here on it
# must re-check the owner's own file, which is the one that must not move.
PROBE_OWNER_CFG="$OWNER_CFG"
PROBE_OWNER_MD5=$(owner_md5)
body() { qs -p "$PROBE_DIR" ipc call omadock-test "$@"; }
state() { body read 2>/dev/null; }
jget() { python3 -c 'import json,sys; d=json.load(sys.stdin); print(d.get(sys.argv[1]))' "$1" 2>/dev/null; }

geo=$(pointer_screen_geometry "$HEADLESS_OWNER_MONITORS") || { fail "the headless output vanished"; exit 1; }
read -r SCREEN MX MY MW MH MS <<<"$geo"
note "screen $SCREEN at $MX,$MY ${MW}x${MH}, scale $MS"
[ "$MS" = "1" ] || fail "the probe output is scaled ($MS); the pointer mapping assumes 1"

# The macOS look: the wave and its 1.6 peak. Applied by name, the way the
# settings panel does it.
probe_ipc applyPreset macOS >/dev/null 2>&1 || fail "applyPreset macOS did not answer"
for _ in $(seq 20); do
  cur=$(state)
  [ "$(printf '%s' "$cur" | jget preset)" = "builtin_macos" ] && break
  sleep 0.25
done
cur=$(state)
[ "$(printf '%s' "$cur" | jget preset)" = "builtin_macos" ] || fail "the macOS preset never reached the dock"
[ "$(printf '%s' "$cur" | jget hoverEffect)" = "wave" ] || fail "the macOS look is not on the wave hover"
[ "$(printf '%s' "$cur" | jget dockVisible)" = "True" ] || fail "the probe dock is not visible on its own output"
note "look: $(printf '%s' "$cur" | jget preset), hover $(printf '%s' "$cur" | jget hoverEffect), peak $(printf '%s' "$cur" | jget peak)"

# A probe HOME has no pins; the fixture pins one through the dock's own toggle.
prepare=$(body prepare) || fail "the prepare step did not answer"
PROBE_APP=$(printf '%s' "$prepare" | jget app)
for _ in $(seq 20); do
  cur=$(state)
  [ "$(printf '%s' "$cur" | jget tile)" != "None" ] && break
  sleep 0.25
done
cur=$(state)
[ "$(printf '%s' "$cur" | jget tile)" != "None" ] || { fail "no app tile on the probe dock"; exit 1; }
note "tile: $PROBE_APP"

pointer_start || { fail "cannot drive hover: no uinput pointer"; exit 1; }
LAYER=$(pointer_layer_rect "$SCREEN" "$PROBE_PID") || { fail "the probe's layer is not on the output"; exit 1; }
read -r LX LY _LW _LH <<<"$LAYER"
# The centre of the tile's drawn art in screen coordinates: the fixture speaks
# window coordinates and the probe's own layer says where that window is.
tile_point() {
  state | python3 -c '
import json, sys
x = json.load(sys.stdin)["tile"]["icon"]
print(round(x["x"] + x["w"] / 2), round(x["y"] + x["h"] / 2))'
}
hovered() { python3 -c 'import json,sys; print(json.load(sys.stdin).get("hover",{}).get("card"))' 2>/dev/null; }
# A place on the output that is not the row: the ease starts from nothing.
AWAY_X=$((MX + 30)); AWAY_Y=$((MY + 30))
read -r px py <<<"$(tile_point)"; GX=$((LX + px)); GY=$((LY + py))
pointer_sweep "$AWAY_X" "$AWAY_Y" "$GX" "$GY"
# The premise that matters is the card's own hover, not the cursor ballistics:
# the compositor can report the pointer a few px off while the surface under it
# is hovered (pointer_landed is the narrower check the tooltip suite uses).
LANDED=0
for i in $(seq 12); do
  [ "$(state | hovered)" = "True" ] && LANDED=1 && break
  [ "$i" = "6" ] && pointer_move "$((GX + 6))" "$((GY + 4))"
  sleep 0.3
done
[ "$LANDED" = "1" ] || fail "the pointer never hovered the tile (asked $GX,$GY)"
# The icon index lands a few seconds after the dock starts and can swap a pin's
# artwork once; the tile's box is read after it, not mid-flip.
sleep 5
# Off the row, and the row settles at rest: a real arrival starts at nothing.
pointer_move "$AWAY_X" "$AWAY_Y"
sleep 0.8
REST=$(state)
[ "$(printf '%s' "$REST" | jget presence)" = "0.0" ] || note "presence at rest: $(printf '%s' "$REST" | jget presence)"
read -r px py <<<"$(tile_point)"; GX=$((LX + px)); GY=$((LY + py))
note "the tile's art centre is at $GX,$GY on the output"

echo
echo "-- arrival: a hand moving onto the tile"
body begin >/dev/null || fail "begin did not answer"
pointer_sweep "$AWAY_X" "$AWAY_Y" "$GX" "$GY"
sleep 0.55
# A hand is never perfectly still: one small motion while the row is grown must
# not restart the ease (a per-event retarget shows as a dip in the samples).
pointer_move "$((GX + 2))" "$((GY + 2))"
sleep 0.55
body report > "$PROBE_DIR/arrival.json" 2>/dev/null || fail "the arrival report did not answer"
held=$(state)
note "after the arrival: presence $(printf '%s' "$held" | jget presence), card hovered $(printf '%s' "$held" | hovered), visible $(printf '%s' "$held" | jget dockVisible)"

echo
echo "-- departure: the pointer leaves the row"
body begin >/dev/null || fail "begin did not answer"
pointer_move "$AWAY_X" "$AWAY_Y"
sleep 1.2
body report > "$PROBE_DIR/departure.json" 2>/dev/null || fail "the departure report did not answer"

read -r OX OY <<<"$CURSOR"
pointer_restore "$OX" "$OY"
pointer_stop
[ "$(pointer_devices)" = "0" ] || fail "the pointer device outlived the suite"

echo
echo "-- the ease, from the dock's own frames"
python3 - "$PROBE_DIR/arrival.json" "$PROBE_DIR/departure.json" <<'PY' || fail "the wave's arrival ease"
import json, sys
ok = True

def bad(msg):
    global ok
    print("   FAIL: " + msg, file=sys.stderr)
    ok = False

def read(path):
    try:
        return json.load(open(path))
    except Exception as e:
        bad("%s: no report (%s)" % (path, e))
        return {"samples": []}

def measure(name, samples, rising, peak):
    global ok
    if len(samples) < 6:
        bad("%s: only %d frames sampled (the dock did not render)" % (name, len(samples)))
        return None
    full, empty = (0.995, 0.005) if rising else (0.995, 0.005)
    if rising:
        start = next((i for i, s in enumerate(samples) if s["p"] > 0.0005), None)
        end = next((i for i in range(start or 0, len(samples)) if samples[i]["p"] >= full), None) if start is not None else None
        if start is None or end is None:
            bad("%s: presence never rose from 0 to 1 (%r -> %r)" % (
                name, samples[0]["p"], samples[-1]["p"]))
            return None
        after = samples[end + 1:]
        if after and min(s["p"] for s in after) < 0.99:
            bad("%s: presence did not hold after the arrival (dipped to %.3f)" % (
                name, min(s["p"] for s in after)))
    else:
        start = next((i for i, s in enumerate(samples) if s["p"] < full), None)
        end = next((i for i in range(start or 0, len(samples)) if samples[i]["p"] <= empty), None) if start is not None else None
        if start is None or end is None:
            bad("%s: presence never fell from 1 to 0 (%r -> %r)" % (
                name, samples[0]["p"], samples[-1]["p"]))
            return None
        after = samples[end + 1:]
        if after and max(s["p"] for s in after) > 0.01:
            bad("%s: presence did not stay at 0 after the departure (rose to %.3f)" % (
                name, max(s["p"] for s in after)))

    window = samples[start:end + 1]
    span = window[-1]["t"] - window[0]["t"]
    gaps = [window[i + 1]["t"] - window[i]["t"] for i in range(len(window) - 1)]
    worst = max(gaps) if gaps else 0
    middle = [s["p"] for s in window if 0.02 < s["p"] < 0.98]
    print("   %s: %.1f ms over %d frames, worst frame %.1f ms, %d intermediate values" % (
        name, span, len(window), worst, len(middle)))
    print("   %s: presence %s" % (name, " ".join("%.2f" % s["p"] for s in window)))
    if not 110 <= span <= 250:
        bad("%s: the ease took %.1f ms, not the look's ~170" % (name, span))
    if len(window) < 5:
        bad("%s: only %d frames in the ease; it snapped" % (name, len(window)))
    if len(middle) < 4:
        bad("%s: only %d intermediate values; the ease is not animated" % (name, len(middle)))
    if worst > 120:
        bad("%s: a frame took %.1f ms inside the ease (the row stalled)" % (name, worst))
    for a, b in zip(window, window[1:]):
        step = b["p"] - a["p"]
        if rising and step < -1e-6:
            bad("%s: presence fell %.3f mid-arrival (the ease was retargeted)" % (name, -step))
        if not rising and step > 1e-6:
            bad("%s: presence rose %.3f mid-departure (the ease was retargeted)" % (name, step))
    return span, window

arrival = read(sys.argv[1])
departure = read(sys.argv[2])
if arrival.get("preset") != "builtin_macos":
    bad("the arrival was measured on %r, not the macOS look" % arrival.get("preset"))
peak = float(arrival.get("peak") or 0)
if peak < 1.2:
    bad("the dock is not magnifying (peak %.2f)" % peak)

a = measure("arrival", arrival.get("samples") or [], True, peak)
d = measure("departure", departure.get("samples") or [], False, peak)
if a:
    scales = [s["s"] for s in a[1]]
    if max(scales) < 1 + (peak - 1) * 0.8:
        bad("arrival: the tile only reached %.3f of the %.2f peak" % (max(scales), peak))
    else:
        print("   arrival: the tile grew to %.3f (peak %.2f) with the presence ease" % (
            max(scales), peak))
if d:
    rest = [s["s"] for s in departure.get("samples") or []]
    if rest and rest[-1] > 1.02:
        bad("departure: the tile stayed magnified (%.3f)" % rest[-1])

sys.exit(0 if ok else 1)
PY

echo
echo "-- the dock's log and the owner's side"
ERR_RE="(TypeError|ReferenceError|is not a function|is not defined|Cannot read property|Unable to assign)"
if grep -inE "$ERR_RE" "$PROBE_DIR/probe.log" | head -5 > "$PROBE_DIR/log-errors.txt" && [ -s "$PROBE_DIR/log-errors.txt" ]; then
  sed 's/^/   /' "$PROBE_DIR/log-errors.txt" >&2
  fail "a runtime error in the dock's log while the wave ran"
else
  note "no runtime error in the dock's log"
fi
[ "$(owner_md5)" = "$OWNER_MD5" ] || fail "the owner's omadock.json changed"
note "owner's omadock.json unchanged (md5 $OWNER_MD5)"
probe_cleanup || exit 1
headless_stop || fail "the owner's monitor list did not come back"
[ "$(monitor_state)" = "$OWNER_MONITORS" ] || fail "the owner's monitor list is not back"

echo
if [ "$fail" = "0" ]; then
  echo "WAVE-FRAME PASSED: the wave grows the row over ~170 ms on arrival and recedes on departure, once per crossing, at a steady frame pace"
else
  echo "WAVE-FRAME FAILED" >&2
fi
exit $fail
