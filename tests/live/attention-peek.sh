#!/usr/bin/env bash
# Live: with autohide, a hidden dock's tile rises over the screen edge at its
# own place as it hops, without the dock showing; "wait" shows nothing; a
# launch peeks too; a peek in the air when the urgency ends lands rather than
# vanishing. Shares the attention fixture with attention.sh (attention-lib.sh,
# attention-shell.qml).

set -u
cd "$(dirname "${BASH_SOURCE[0]}")" || exit 1
# shellcheck source=tests/live/probe.sh
. ./probe.sh
# shellcheck source=tests/live/attention-lib.sh
. ./attention-lib.sh
attention_start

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
read -r hops shown offset icon done <<<"$(t report | python3 -c 'import json,sys
d = json.load(sys.stdin)
print(d["hops"], round(d["peekShown"], 1), round(d["peekOffset"], 1), d["icon"], round(d["peekNow"], 1))')"
# Over the edge: more than half the icon, never far above it (the hop's own
# height is the most it adds), at its tile's place; after the hop it rests.
if [ "$hops" = 1 ] && python3 -c 'import sys; s, o, i, n = map(float, sys.argv[1:]); sys.exit(0 if 0.5 * i < s < i + 30 and 0 <= o <= 2 and n <= 0.5 else 1)' "$shown" "$offset" "$icon" "$done"; then
  note "peek: one hop, ${shown}px of a ${icon}px icon over the edge, ${offset}px from its tile (then hidden)"
else
  red "peek: hops=$hops, ${shown}px over the edge (icon ${icon}px), ${offset}px off its tile, now=${done}px"
fi
[ "$(t screen | field visible)" = False ] && note "the dock stayed hidden" || red "peeking revealed the dock"
t clear "$TARGET" >/dev/null
sleep 0.8
# Focusing the app mid-hop ends the request; the peek in the air still lands.
arm
t clearwhenhigh "$TARGET" >/dev/null
t notify "$TARGET" >/dev/null
sleep 1.5
read -r cleared cuts now <<<"$(t report | python3 -c 'import json,sys
d = json.load(sys.stdin)
print(d["clearedHigh"], d["peekCuts"], round(d["peekNow"], 1))')"
if [ "$cleared" = True ] && [ "$cuts" = 0 ] && python3 -c 'import sys; sys.exit(0 if float(sys.argv[1]) <= 0.5 else 1)' "$now"; then
  note "urgency ended mid-air: the peek landed rather than vanishing"
else
  red "urgency ended mid-air: cleared=$cleared, the peek vanished $cuts time(s) from high, now=${now}px"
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

attention_finish "ATTENTION-PEEK PASSED: hidden peek, wait, landing and launch peek"
