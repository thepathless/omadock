#!/usr/bin/env bash
# Live: launchBounceFrom: apps launched through GIO elsewhere (gtk-launch, as
# Omarchy's launcher does) bounce their pinned tile with "anywhere", and not
# with "dock"; opening an app already running bounces nothing and leaves its
# window's alerts alone; the watcher runs only while wanted, is restarted when
# it dies, and leaves nothing behind. Shares the attention fixture with
# attention.sh (attention-lib.sh, attention-shell.qml).

set -u
cd "$(dirname "${BASH_SOURCE[0]}")" || exit 1
# shellcheck source=tests/live/probe.sh
. ./probe.sh
# shellcheck source=tests/live/attention-lib.sh
. ./attention-lib.sh
attention_start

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
  if [ -z "$old" ]; then
    red "no watcher was running to kill"
  else
    kill "$old" 2>/dev/null
    new=""
    for _ in $(seq $((9 * 4))); do
      current=$(watchers)
      if [ "$(printf '%s\n' "$current" | grep -c .)" = 1 ] && [ "$current" != "$old" ] && kill -0 "$current" 2>/dev/null; then
        new="$current"; break
      fi
      sleep 0.25
    done
    if [ -n "$new" ]; then
      note "a watcher that died was started again"
    else
      red "a watcher that died was not started again"
    fi
  fi
  # Turned off: the watcher and its bus monitor go.
  bus=$(watcher=$(watchers | head -1); [ -n "$watcher" ] && pgrep -P "$watcher" busctl || true)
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

attention_finish "LAUNCH-BOUNCE PASSED: dock, anywhere, already-running, watcher lifecycle"
