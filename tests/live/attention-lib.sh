# Shared helpers and fixture setup for the attention live suites
# (attention.sh, attention-peek.sh, launch-bounce.sh). Source after probe.sh,
# call attention_start, run the checks, then attention_finish with the pass line.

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

attention_start() {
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
}

attention_finish() {
  local passed_msg="$1" after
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
    echo "$passed_msg"
  else
    echo "ATTENTION FAILED" >&2
  fi
  exit "$fail"
}
