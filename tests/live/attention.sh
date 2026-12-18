#!/usr/bin/env bash
# Live: a tile's attention bounce does what its setting says, in the running
# dock (DockAttention.qml carrying out DockAttention.js), for attention raised
# through the dock's real paths.
#
# What it proves, in order:
#   1. "once": a notification gives one hop; the icon stays marked urgent.
#      Each event follows its own source: with notifications "off", one for a
#      window's urgent tile adds no hop.
#   2. A hidden dock holds a "once" request: no hop while hidden, the hop when
#      it is shown.
#   3. "focus": a window that rings its bell (Hyprland's urgent event) keeps
#      hopping past the brief countdown, and stops when the urgency is cleared.
#   4. "high": an attention hop rises higher than with "same".
#   5. "brief" (the default): a failed task bounces; a second bell restarts
#      the countdown, and the bounce ends attentionSeconds (5 here, not the
#      default 10, so the setting is what ends it) after the last one, timed
#      from when the event reached the dock; hiding the dock pauses the
#      countdown instead of starting it over.
#   6. "peek": with autohide, a hidden dock's tile rises over the screen edge
#      at its own place as it hops, without the dock showing; "wait" shows
#      nothing; a launch peeks too; a peek in the air when the urgency ends
#      lands rather than vanishing.
#   7. launchBounceFrom: a desktop entry launched through GIO (gtk-launch, as
#      Omarchy's launcher does) bounces its pinned tile with "anywhere", and
#      not with "dock"; opening an app already running bounces nothing and
#      leaves its window's alerts alone; the watcher runs only while wanted,
#      is restarted when it dies, and leaves nothing behind.
#   8. The dock's log gains no error line across all of it.
#
# Hops are counted off the tile's own bounceY by a recorder in the fixture
# (attention-shell.qml), so a binding that never reaches the icon cannot pass.
#
# The suite's window is a foot terminal with bell.urgent on, opened on an
# unused workspace without the focus (silent): its bell is a real XDG
# activation request. The dock runs as a second Quickshell instance on a
# byte-copy of the config under a redirected HOME (tests/live/probe.sh), on a
# headless output with autohide off. Nothing appears on the owner's screen;
# only the window and output this run created are removed.

set -u
cd "$(dirname "${BASH_SOURCE[0]}")" || exit 1
# shellcheck source=tests/live/probe.sh
. ./probe.sh

PROBE_BODY="$PWD/attention-shell.qml"
export PROBE_BODY

TMPD=$(mktemp -d "${TMPDIR:-/tmp}/omadock-attention-XXXXXX") || exit 1
MAIN_SCREEN="omadock-attention"
WORKSPACE=88
TARGET="omadockattentionprobe"
MADE_OUTPUT=0
OURS=""
cleanup() {
  [ -n "$OURS" ] && hyprctl dispatch "hl.dsp.window.close({ window = \"address:$OURS\" })" >/dev/null 2>&1
  [ "$MADE_OUTPUT" = 1 ] && hyprctl output remove "$MAIN_SCREEN" >/dev/null 2>&1
  rm -rf "$TMPD"
}
trap cleanup EXIT

fail=0
note() { echo "   $*"; }
red() { echo "   FAIL: $*" >&2; fail=1; }
errlines() {
  grep -ciE "TypeError|ReferenceError|Unable to assign|is not a|Cannot read property" \
    "$(probe_log)" 2>/dev/null || true
}
monitor_list() {
  hyprctl -j monitors 2>/dev/null | python3 -c '
import json, sys
print(" ".join(m["name"] + ("*" if m["focused"] else "") for m in json.load(sys.stdin)))'
}
focused_monitor() { monitor_list | tr ' ' '\n' | grep '\*$' | tr -d '*'; }
probe_addresses() {
  hyprctl -j clients 2>/dev/null | python3 -c 'import json,sys
print(" ".join(c["address"] for c in json.load(sys.stdin) if c["class"] == sys.argv[1]))' "$TARGET"
}
t() { qs -p "$PROBE_DIR" ipc call omadock-test read "$1" "${2:-}" 2>/dev/null; }
field() { python3 -c 'import json,sys; print(json.load(sys.stdin).get(sys.argv[1], ""))' "$1"; }
ring() { touch "$TMPD/ring"; }

# The recorder's report as "<hops> <peak> <urgent>"; hops is -1 (which no
# check accepts) when the tile was missing, so a lost tile never reads as
# "no hop".
summary() {
  t report | python3 -c 'import json,sys
d = json.load(sys.stdin)
print(d["hops"] if d.get("found") else -1, round(d["peak"], 1), d["urgent"])'
}
# Arm the recorder on a tile: the suite's window, or the one named.
arm() { [ "$(t watch "${1:-$TARGET}" | field ok)" = True ] || echo "   FAIL: no tile to watch" >&2; }
# Watch the tile for `secs`, then report.
watch_for() { arm; sleep "$1"; summary; }
# Arm the recorder, then run the stimulus (the rest of the arguments), so a
# hop that starts at once is not missed; watch `secs`, then report. WATCH
# names another tile to watch.
observe() { local secs="$1"; shift; arm "${WATCH:-}"; "$@" >/dev/null; sleep "$secs"; summary; }
# Takeoffs recorded since `arm`, checked by a Python expression over `t`
# (the takeoff times), `e` (when urgency events reached the dock), `s`
# ([time, shown] as the dock was shown or hidden) and the names given as
# NAME=VALUE (all on the fixture's clock, ms).
takeoffs_ok() {
  local expr="$1"; shift
  t report | python3 -c 'import json,sys
d = json.load(sys.stdin)
env = dict(a.split("=") for a in sys.argv[2:])
env = {k: float(v) for k, v in env.items()}
t = d["takeoffs"]
ok = d.get("found") and eval(sys.argv[1], dict(env, t=t, e=d["events"], s=d["shows"], urgent=d["urgent"],
                                               any=any, min=min, max=max))
sys.exit(0 if ok else 1)' "$expr" "$@"
}
now() { t now | field now; }
# The probe dock's launch watcher processes (launch-watch.py), one per line.
watchers() { pgrep -P "$(probe_pids | head -1)" -f launch-watch.py; }
# Wait up to `secs` for the probe to run exactly `n` watchers.
watchers_become() {
  local n="$1" secs="$2" i
  for i in $(seq $((secs * 4))); do
    [ "$(watchers | wc -l)" = "$n" ] && return 0
    sleep 0.25
  done
  return 1
}
# Clear the urgency the way focusing the app does, and let the hop land.
reset_tile() { t clear "$TARGET" >/dev/null; t shown true >/dev/null; sleep 0.8; }

echo "-- premise: the probe dock on its own headless output, the suite's own window"
OWNER_MD5=$(md5sum "$HOME/.config/omarchy/omadock.json" | cut -d' ' -f1)
OWNER_MONITORS=$(monitor_list)
OWNER_FOCUSED=$(focused_monitor)
if hyprctl -j workspaces 2>/dev/null | python3 -c 'import json,sys; sys.exit(0 if any(w["name"] == sys.argv[1] for w in json.load(sys.stdin)) else 1)' "$WORKSPACE"; then
  echo "   REFUSING: workspace $WORKSPACE is in use" >&2
  exit 1
fi
if hyprctl monitors 2>/dev/null | grep -qE "^(Monitor|  )?${MAIN_SCREEN}\b"; then
  echo "   REFUSING: an output named $MAIN_SCREEN already exists" >&2
  exit 1
fi
if [ -n "$(probe_addresses)" ]; then
  echo "   REFUSING: a $TARGET window is already open" >&2
  exit 1
fi
# The suite's own desktop entry, for the launch checks: it starts nothing that
# shows a window, so its launch bounce runs until the dock's launch timeout.
LAUNCH_ID="omadocklaunchprobe"
mkdir -p "$TMPD/xdg/applications"
printf '[Desktop Entry]\nType=Application\nName=OmaDock Launch Probe\nExec=true\nIcon=application-x-executable\n' \
  >"$TMPD/xdg/applications/$LAUNCH_ID.desktop"
export XDG_DATA_HOME="$TMPD/xdg"
MAIN_SRC="$TMPD/main-cfg.json"
python3 - "$HOME/.config/omarchy/omadock.json" "$MAIN_SRC" "$MAIN_SCREEN" <<'PY' || exit 1
import json, sys
conf = json.load(open(sys.argv[1]))
conf.update(screen=sys.argv[3], multiMonitor=False, perMonitorApps=False, autohide=False,
            intelligentAutohide=False, animations="full", showUrgentHint=True, urgentOnNotification=True,
            urgentSound=False, urgentBounce="brief", notificationBounce="brief", attentionHop="same",
            launchBounce=True, launchBounceFrom="dock", hiddenBounce="wait", attentionSeconds=5)
json.dump(conf, open(sys.argv[2], "w"), indent=2)
PY
hyprctl output create headless "$MAIN_SCREEN" >/dev/null 2>&1 \
  || { echo "   FAIL: this compositor would not create a headless output" >&2; exit 1; }
MADE_OUTPUT=1
sleep 1
if [ "$(focused_monitor)" != "$OWNER_FOCUSED" ]; then
  red "the headless output took the owner's focus"
  [ -n "$OWNER_FOCUSED" ] && hyprctl dispatch "hl.dsp.focus({ monitor = \"$OWNER_FOCUSED\" })" >/dev/null 2>&1
fi
PROBE_OWNER_CFG="$MAIN_SRC"
if ! probe_start; then
  echo "   FAIL: the probe never started" >&2
  probe_cleanup >/dev/null 2>&1
  exit 1
fi
PROBE_OWNER_CFG="$HOME/.config/omarchy/omadock.json"
PROBE_OWNER_MD5="$OWNER_MD5"
t shown true >/dev/null
[ "$(t screen | field screen)" = "$MAIN_SCREEN" ] && note "the probe's dock is on $MAIN_SCREEN" \
  || red "the probe's dock is not on $MAIN_SCREEN"

# The window rings its bell (BEL) each time the suite touches the ring file.
cat >"$TMPD/ringer.sh" <<'SH'
#!/bin/sh
while :; do if [ -e "$1" ]; then rm -f "$1"; printf '\a'; fi; sleep 0.1; done
SH
chmod +x "$TMPD/ringer.sh"
hyprctl dispatch "hl.dsp.exec_cmd(\"foot --app-id=$TARGET -o bell.urgent=yes $TMPD/ringer.sh $TMPD/ring\", { workspace = \"$WORKSPACE silent\" })" >/dev/null 2>&1
for _ in $(seq 25); do
  OURS=$(probe_addresses)
  [ -n "$OURS" ] && [ "$(t target "$TARGET" | field ok)" = True ] && break
  sleep 0.3
done
if [ -z "$OURS" ] || [ "$(t target "$TARGET" | field ok)" != True ]; then
  red "the dock never showed a tile for the suite's window"
  probe_cleanup >/dev/null 2>&1
  exit 1
fi
[ "$(t target "$TARGET" | field front)" = False ] || red "the suite's window took the front"
note "raising attention on the real tile \"$TARGET\""
before=$(errlines)

echo "-- once: a notification gives one hop; the icon stays urgent"
t set notificationBounce=once >/dev/null
# "brief" would hop about three times in this window.
read -r hops peak urgent <<<"$(observe 2.5 t notify "$TARGET")"
if [ "$hops" = 1 ] && [ "$urgent" = True ]; then
  note "one hop (peak ${peak}px), then rest; the icon stays urgent"
else
  red "once gave hops=$hops urgent=$urgent (want 1, True)"
fi
reset_tile

echo "-- an event follows its own source: a notification set to off adds no hop"
t set urgentBounce=once >/dev/null
t set notificationBounce=off >/dev/null
# One arrives while the bell's hop is in the air, one after it has landed.
arm
t notifywhenhigh "$TARGET" >/dev/null
ring
sleep 2.5
read -r hops urgent mid <<<"$(t report | python3 -c 'import json,sys
d = json.load(sys.stdin)
print(d["hops"] if d.get("found") else -1, d["urgent"], d["notifiedHigh"])')"
read -r again _ still <<<"$(observe 2 t notify "$TARGET")"
if [ "$mid" = True ] && [ "$hops" = 1 ] && [ "$urgent" = True ] && [ "$again" = 0 ] && [ "$still" = True ]; then
  note "the bell hopped once; notifications mid-hop and after it added none"
else
  red "bell with a mid-hop notification ($mid): hops=$hops urgent=$urgent; then one after: hops=$again urgent=$still (want 1 True 0 True)"
fi
t set urgentBounce=brief >/dev/null
t set notificationBounce=once >/dev/null
reset_tile

echo "-- a hidden dock holds the hop until it is shown"
t shown false >/dev/null
read -r hops _ urgent <<<"$(observe 1.2 t notify "$TARGET")"
[ "$hops" = 0 ] && [ "$urgent" = True ] && note "no hop while hidden, though the icon is urgent" \
  || red "while hidden: hops=$hops urgent=$urgent (want 0, True)"
read -r hops _ _ <<<"$(observe 2.5 t shown true)"
[ "$hops" = 1 ] && note "shown: the owed hop played, once" || red "after showing: $hops hop(s) (want 1)"
reset_tile

echo "-- focus: a ringing window keeps hopping until the urgency is cleared"
t set urgentBounce=focus >/dev/null
read -r hops same_peak _ <<<"$(observe 3 ring)"
[ "$hops" -ge 3 ] && note "$hops hops in the first 3 s" || red "focus gave $hops hop(s) in 3 s (want >= 3)"
sleep 8
read -r hops _ _ <<<"$(watch_for 2)"
[ "$hops" -ge 2 ] && note "still hopping after 13 s ($hops in 2 s)" || red "focus stopped by 13 s ($hops hop(s) in 2 s)"
t clear "$TARGET" >/dev/null
sleep 1
read -r hops _ _ <<<"$(watch_for 1.5)"
[ "$hops" = 0 ] && note "cleared: it stopped" || red "after clearing: $hops hop(s) (want 0)"
reset_tile

echo "-- high: an attention hop rises higher"
t set attentionHop=high >/dev/null
read -r _ high_peak _ <<<"$(observe 2 ring)"
if python3 -c 'import sys; s, h = float(sys.argv[1]), float(sys.argv[2]); sys.exit(0 if s < 0 and h < s * 1.5 else 1)' "$same_peak" "$high_peak"; then
  note "high peak ${high_peak}px against ${same_peak}px"
else
  red "high peak ${high_peak}px is not well above ${same_peak}px"
fi
t set attentionHop=same >/dev/null
reset_tile

echo "-- brief (the default): a failed task bounces"
t set urgentBounce=brief >/dev/null
read -r hops _ urgent <<<"$(observe 2 probe_ipc reportTask "$TARGET" error 1 "probe" 1)"
[ "$hops" -ge 1 ] && [ "$urgent" = True ] && note "the failed task bounced ($hops hop(s))" \
  || red "a failed task gave hops=$hops urgent=$urgent (want >= 1, True)"
reset_tile

# Takeoffs are timed on the fixture's clock, from when the urgency event
# reached the dock. An attention hop takes 0.9 s with its pause, so the last
# takeoff of a countdown that ends at D falls in (D - 0.9 s, D]; a countdown
# a second short cannot reach past D - 0.93 s.
echo "-- brief: a second bell restarts the countdown; it ends attentionSeconds (5 s) after"
arm
t1=$(now); ring
sleep 3
t2=$(now); ring
sleep 7.5
if takeoffs_ok 'e and any(x > e[0] + 5100 for x in t)'; then
  note "still hopping past the first bell's five seconds"
else
  red "no hop after the first bell's five seconds, despite the second"
fi
if takeoffs_ok 'urgent and any(x > t2 for x in e) and t and min(x for x in e if x > t2) + 4070 < max(t) <= min(x for x in e if x > t2) + 5100' t2="$t2"; then
  note "ended five seconds after the second bell; the icon stays urgent"
else
  red "did not end five seconds after the second bell, or no longer urgent"
fi
reset_tile

echo "-- brief: hiding the dock pauses the countdown rather than restarting it"
arm
ring
sleep 2
t shown false >/dev/null
sleep 3
t shown true >/dev/null
sleep 6
# Left at the reveal: 5 s less the time shown before the dock hid.
if takeoffs_ok 'e and len(s) >= 2 and not s[-2][1] and s[-1][1] and t and s[-1][0] + 5000 - (s[-2][0] - e[0]) - 950 < max(t) <= s[-1][0] + 5000 - (s[-2][0] - e[0]) + 100'; then
  note "after the reveal it hopped only for what was left (about 3 s)"
else
  red "after the reveal: not just what was left of the countdown"
fi
reset_tile

echo "-- launches from elsewhere bounce with launchBounceFrom: anywhere"
pinned=""
for _ in $(seq 15); do
  pinned=$(t pin "$LAUNCH_ID" | field ok)
  [ "$pinned" = True ] && break
  sleep 0.3
done
if [ "$pinned" != True ]; then
  red "the dock never showed a tile for the suite's desktop entry"
else
  # A zero only counts when the tile was watched (summary reports -1 when the
  # tile is lost) and the launch happened.
  arm "$LAUNCH_ID"
  gtk-launch "$LAUNCH_ID" >/dev/null 2>&1 && launched=yes || launched=no
  sleep 2
  read -r hops _ _ <<<"$(summary)"
  if [ "$launched" != yes ]; then
    red "dock: could not launch the entry"
  elif [ "$hops" = 0 ]; then
    note "dock: a launch from elsewhere does not bounce"
  else
    red "dock: a launch from elsewhere hopped $hops time(s)"
  fi
  [ -z "$(watchers)" ] && note "dock: no launch watcher runs" || red "dock: a launch watcher runs"
  t set launchBounceFrom=anywhere >/dev/null
  watchers_become 1 3 || red "anywhere: the launch watcher did not start"
  sleep 1
  read -r hops _ _ <<<"$(WATCH="$LAUNCH_ID" observe 2 gtk-launch "$LAUNCH_ID")"
  [ "$hops" -ge 1 ] && note "anywhere: the gtk-launch bounced the pinned tile ($hops hop(s))" \
    || red "anywhere: the gtk-launch did not bounce the pinned tile"
  # An app already running, opened again through GIO (an Open With that
  # reuses its window): no bounce, and its window's own alerts still come.
  printf '[Desktop Entry]\nType=Application\nName=OmaDock Attention Probe\nExec=true\n' \
    >"$XDG_DATA_HOME/applications/$TARGET.desktop"
  # A zero counts only when the launch happened.
  arm
  gtk-launch "$TARGET" >/dev/null 2>&1 && launched=yes || launched=no
  sleep 1.5
  read -r hops _ _ <<<"$(summary)"
  read -r rang _ urgent <<<"$(observe 1.5 ring)"
  if [ "$launched" != yes ]; then
    red "running: could not open the app again through GIO"
  elif [ "$hops" = 0 ] && [ "$rang" -ge 1 ] && [ "$urgent" = True ]; then
    note "running: opening it again did not bounce, and its bell still did ($rang hop(s))"
  else
    red "running: opening it again gave $hops hop(s); its bell then gave $rang, urgent=$urgent (want 0, >= 1, True)"
  fi
  rm -f "$XDG_DATA_HOME/applications/$TARGET.desktop"
  reset_tile
  # Off and on again at once: one watcher afterwards, not two and not none.
  t set launchBounceFrom=dock >/dev/null
  t set launchBounceFrom=anywhere >/dev/null
  sleep 1.5
  [ "$(watchers | wc -l)" = 1 ] && note "off and on at once: one watcher" \
    || red "off and on at once: $(watchers | wc -l) watcher(s)"
  # A watcher that dies on its own is started again (after its 5 s backoff).
  old=$(watchers | head -1)
  [ -n "$old" ] && kill "$old"
  if watchers_become 1 9 && [ "$(watchers)" != "$old" ]; then
    note "a watcher that died was started again"
  else
    red "a watcher that died was not started again"
  fi
  # Turned off: the watcher and its bus monitor go.
  bus=$(pgrep -P "$(watchers | head -1)" busctl)
  t set launchBounceFrom=dock >/dev/null
  if watchers_become 0 3 && { [ -z "$bus" ] || ! kill -0 "$bus" 2>/dev/null; }; then
    note "off: the watcher and its bus monitor ended"
  else
    red "off: a watcher ($(watchers | tr '\n' ' ')) or its bus monitor (${bus:-none}) is left"
  fi
  # Let that launch time out, so a later launch check sees only its own.
  for _ in $(seq 30); do
    [ "$(t pending "$LAUNCH_ID" | field pending)" = False ] && break
    sleep 0.5
  done
  [ "$(t pending "$LAUNCH_ID" | field pending)" = False ] || red "the gtk-launch never timed out"
fi

echo "-- peek: an autohidden dock's tile rises over the edge; wait shows nothing"
# Last: autohide stays on from here.
t set autohide=true >/dev/null
t set notificationBounce=once >/dev/null
t shown false >/dev/null
sleep 0.5
read -r hops _ _ <<<"$(observe 1.2 t notify "$TARGET")"
shown=$(t report | field peekShown)
[ "$hops" = 0 ] && python3 -c 'import sys; sys.exit(0 if float(sys.argv[1]) == 0 else 1)' "$shown"   && note "wait: no hop and nothing over the edge" || red "wait: hops=$hops, ${shown}px over the edge (want 0, 0)"
t clear "$TARGET" >/dev/null
sleep 0.8
t set hiddenBounce=peek >/dev/null
# Watch first: the one hop can land before a slow IPC call returns.
t watch "$TARGET" >/dev/null
t notify "$TARGET" >/dev/null
sleep 2
read -r hops shown offset icon <<<"$(t report | python3 -c 'import json,sys
d = json.load(sys.stdin)
print(d["hops"], round(d["peekShown"], 1), round(d["peekOffset"], 1), d["icon"])')"
# Over the edge: more than half the icon, never far above it (the hop's own
# height is the most it adds), at its tile's place.
if [ "$hops" = 1 ] && python3 -c 'import sys; s, o, i = map(float, sys.argv[1:]); sys.exit(0 if 0.5 * i < s < i + 30 and 0 <= o <= 2 else 1)' "$shown" "$offset" "$icon"; then
  note "peek: one hop, ${shown}px of a ${icon}px icon over the edge, ${offset}px from its tile"
else
  red "peek: hops=$hops, ${shown}px over the edge (icon ${icon}px), ${offset}px off its tile"
fi
[ "$(t screen | field visible)" = False ] && note "the dock stayed hidden" || red "peeking revealed the dock"
t clear "$TARGET" >/dev/null
sleep 0.8
# Focusing the app mid-hop ends the request; the peek in the air still lands.
arm
t clearwhenhigh "$TARGET" >/dev/null
t notify "$TARGET" >/dev/null
sleep 1.5
read -r cleared cuts <<<"$(t report | python3 -c 'import json,sys
d = json.load(sys.stdin)
print(d["clearedHigh"], d["peekCuts"])')"
if [ "$cleared" = True ] && [ "$cuts" = 0 ]; then
  note "urgency ended mid-air: the peek landed rather than vanishing"
else
  red "urgency ended mid-air: cleared=$cleared, the peek vanished $cuts time(s) from high"
fi
# A launch while hidden peeks too (a launch has no "wait": it is not replayed),
# launched as a click on its tile launches it.
pinned=""
for _ in $(seq 15); do
  pinned=$(t pin "$LAUNCH_ID" | field ok)
  [ "$pinned" = True ] && break
  sleep 0.3
done
if [ "$pinned" != True ]; then
  red "the dock never showed a tile for the suite's desktop entry"
else
  t watch "$LAUNCH_ID" >/dev/null
  t launch "$LAUNCH_ID" >/dev/null
  sleep 1.5
  read -r hops shown <<<"$(t report | python3 -c 'import json,sys
d = json.load(sys.stdin)
print(d["hops"], round(d["peekShown"], 1))')"
  if [ "$hops" -ge 1 ] && python3 -c 'import sys; sys.exit(0 if float(sys.argv[1]) > 0 else 1)' "$shown"; then
    note "launch: peeked over the edge ($hops hop(s), ${shown}px)"
  else
    red "launch: hops=$hops, ${shown}px over the edge while hidden"
  fi
fi
[ "$(t screen | field visible)" = False ] || red "a launch peek revealed the dock"

after=$(errlines)
if [ "$after" -le "$before" ]; then
  note "the dock's log gained no error line ($before -> $after)"
else
  red "the dock's log gained $((after - before)) error line(s):"
  grep -iE "TypeError|ReferenceError|Unable to assign|is not a|Cannot read property" "$(probe_log)" | tail -5 | sed 's/^/     /' >&2
fi

probe_cleanup || fail=1
cleanup
MADE_OUTPUT=0
OURS=""
for _ in $(seq 10); do
  [ "$(monitor_list)" = "$OWNER_MONITORS" ] && break
  sleep 0.3
done
[ "$(monitor_list)" = "$OWNER_MONITORS" ] || red "the owner's outputs did not come back as they were"

if [ "$fail" = 0 ]; then
  echo "ATTENTION PASSED: once, hidden, focus, high, brief, launches from elsewhere and peek behave as set"
else
  echo "ATTENTION FAILED" >&2
fi
exit "$fail"
