#!/usr/bin/env bash
# Live: a tile's attention bounce does what its setting says, in the running
# dock (DockAttention.qml carrying out DockAttention.js), for attention raised
# through the dock's real paths.
#
# What it proves: once, source-specific settings, a hidden dock holding a hop,
# focus, high hop height, and brief's failed-task bounce, countdown restart
# and pause. A peek while hidden is its own suite (attention-peek.sh); launches
# from elsewhere are launch-bounce.sh. Hops are counted off the tile's own
# bounceY by attention-shell.qml.
#
# The suite's window is a foot terminal with bell.urgent on, opened on an
# unused workspace without the focus (silent): its bell is a real XDG
# activation request. The dock runs as a second Quickshell instance on a
# byte-copy of the config under a redirected HOME (tests/live/probe.sh), on a
# headless output. The probe forces autohide on its copy; these checks drive
# dockVisible directly through the fixture. Nothing appears on the owner's
# screen; only the window and output this run created are removed.

set -u
cd "$(dirname "${BASH_SOURCE[0]}")" || exit 1
# shellcheck source=tests/live/probe.sh
. ./probe.sh
# shellcheck source=tests/live/attention-lib.sh
. ./attention-lib.sh
attention_start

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

attention_finish "ATTENTION PASSED: once, hidden, focus, high and brief behave as set"
