#!/usr/bin/env bash
# Live (NON-INTRUSIVE): a site popup lands on the web app's tile, and never on
# the browser that hosts it.
#
# Omarchy 4.5+ lifts a browser notification's origin out of `body` into
# `source` / `groupKey` and keeps the markup in `rawBody`. DockModel
# .findNotificationTargets resolves such a row to the PWA and returns it
# *exclusively* — the "WebApp Priority Rule" — so the host browser must not be
# credited. Before that rule read those fields, a WhatsApp notification badged
# the browser as well; this suite is the live gate on both halves.
#
# Everything here is the product's own path: the suite writes a `live.json`
# popup file into the probe's own HOME, the dock's real watcher
# (scripts/notification-popups.py through a Process in Dock.qml) delivers the
# rows, its 20ms debounce counts badges through DockNotifLogic
# .processNotifRowSticky, and the urgency bounce runs through
# handleNotificationReceived. The two apps are synthetic desktop entries in the
# suite's own XDG_DATA_HOME, pinned through the dock's own togglePin; the
# browser beside the PWA is a real second entry, so "nothing on the browser" is
# a claim about an app the dock can see and could have badged.
#
# The browser control: phase two adds a notification with no web origin from
# the browser itself, and that one must badge the browser. Without it, a suite
# that never badges the browser at all would pass as "not credited".
#
# Three premises worth knowing:
#  - The ids are the suite's own (`omadockprobesite` / `omadockprobebrowser`,
#    one token each: DockModel.isAppMatch shares any 4+ character token, so a
#    shared "omadock-probe-" prefix would make the two pins toggle each other
#    off) and the site is the suite's own `web.example.com`, so no real app on
#    the machine can claim either.
#  - Which id a badge is filed under is the dock's decision (a pinned entry may
#    be filed under its window class), so the suite asks the dock's own model
#    for the row it built and compares against that id.
#  - `pruneWindowState` drops a badge once its app has no window, and these
#    entries never run. So the dock's answer is read in the same turn it is
#    asked for (the fixture's `route`), never from a later read of the dock's
#    state, where it would be gone for a reason that is not the routing rule.
#
# Non-intrusive: a hidden second Quickshell instance on a byte-copy of the
# owner's config under a redirected HOME (tests/live/probe.sh). Nothing is shown
# on screen, the owner's config is only read, and probe_cleanup re-checks its
# md5 and the owner's shell PID.

set -u
cd "$(dirname "${BASH_SOURCE[0]}")/../.." || exit 1

OWNER_CFG="${HOME}/.config/omarchy/omadock.json"
PWA_ID="omadockprobesite"
BROWSER_ID="omadockprobebrowser"
PWA_NAME="Probe Web App"
BROWSER_NAME="Probe Browser"
SITE="web.example.com"
fail=0
fail() { echo "   FAIL: $*" >&2; fail=1; }
note() { echo "   $*"; }
owner_md5() { md5sum "$OWNER_CFG" 2>/dev/null | cut -d' ' -f1; }

command -v python3 >/dev/null || { echo "   cannot run: no python3 on PATH" >&2; exit 1; }
[ -f "$OWNER_CFG" ] || { echo "   cannot run: no config at $OWNER_CFG" >&2; exit 1; }

SCRATCH=$(mktemp -d "${TMPDIR:-/tmp}/omadock-webnotif-XXXXXX") || exit 1
XDG_DIR="$SCRATCH/xdg"
SYNTH="$SCRATCH/omadock.json"
STATE="{}"
mkdir -p "$XDG_DIR/applications"

# The web app as a real install looks: a Chrome-family PWA whose desktop entry
# carries the window class that browser gives it, and the site in its Exec.
cat > "$XDG_DIR/applications/$PWA_ID.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=$PWA_NAME
Comment=Synthetic PWA entry for tests/live/web-notif.sh
Exec=/bin/sh -c "exit 0" --app=https://$SITE/
Icon=application-x-executable
StartupWMClass=chrome-${SITE}__-Default
Terminal=false
NoDisplay=false
EOF
# The host browser: a second, distinct app the dock can badge if the routing
# rule is missing or wrong.
cat > "$XDG_DIR/applications/$BROWSER_ID.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=$BROWSER_NAME
Comment=Synthetic browser entry for tests/live/web-notif.sh
Exec=/bin/sh -c "exit 0"
Icon=application-x-executable
StartupWMClass=$BROWSER_ID
Terminal=false
NoDisplay=false
EOF

# The premise, pinned: badges and the urgency bounce on, no alert sound, one
# dock, nothing pinned, so the only entries that can be badged are the two here.
python3 - "$OWNER_CFG" "$SYNTH" <<'PY' || exit 1
import json, sys
conf = json.load(open(sys.argv[1]))
conf.update({
    "showNotificationBadges": True,
    "showUrgentHint": True,
    "urgentOnNotification": True,
    "urgentSound": False,
    "multiMonitor": False,
    "perMonitorApps": False,
    "showTooltips": False,
    "pinnedIds": [],
})
json.dump(conf, open(sys.argv[2], "w"), indent=2)
PY

# The dock's app list is this directory: both synthetic entries are visible to
# it and the owner's data directory is never written.
export XDG_DATA_HOME="$XDG_DIR"
PROBE_CFG_SRC="$SYNTH"
PROBE_BODY="$PWD/tests/live/web-notif-shell.qml"
export PROBE_CFG_SRC PROBE_BODY
# shellcheck source=tests/live/probe.sh
. tests/live/probe.sh

cleanup() {
  if [ -n "${PROBE_DIR:-}" ]; then probe_cleanup >/dev/null 2>&1; fi
  rm -rf "$SCRATCH"
}
trap cleanup EXIT

body() { qs -p "$PROBE_DIR" ipc call omadock-test "$@"; }
# One field of the dock's own report: `j badges`, `j rows.0.source`.
j() {
  python3 -c 'import json,sys
d = json.load(sys.stdin)
try:
    for key in sys.argv[1].split("."):
        d = d[int(key)] if isinstance(d, list) else d.get(key)
except (KeyError, IndexError, TypeError, ValueError):
    d = None
print(json.dumps(d) if isinstance(d, (dict, list)) else ("" if d is None else d))' "$1" 2>/dev/null
}
rows_count() { printf '%s' "$STATE" | j rows | python3 -c 'import json,sys
print(len(json.load(sys.stdin)))' 2>/dev/null || echo "?"; }
# A badge count out of a route answer, 0 when the app was not credited.
badge_of() {
  printf '%s' "$1" | python3 -c 'import json,sys
d = json.load(sys.stdin)
print(int((d.get("badges") or {}).get(sys.argv[1]) or 0))' "$2" 2>/dev/null || echo "?"
}
badges_of() { rfield "$1" badges; }
urgent_of() { rfield "$1" urgent; }
refresh() {
  STATE=$(body read 2>/dev/null || true)
  [ -n "$STATE" ] || STATE="{}"
}
# The id the dock files notifications to this app under, from its own model row.
key_for() {
  printf '%s' "$STATE" | python3 -c 'import json,sys
d = json.load(sys.stdin)
for row in d.get("model") or []:
    if row.get("name") == sys.argv[1]:
        print(row.get("appId") or row.get("id") or "")
        break' "$1" 2>/dev/null
}

# Rewrite the popup file the way the notification service does: a temp file in
# the same directory, renamed into place, so the watcher never reads a half
# written snapshot.
write_live() {
  local rows=$1 dir="$PROBE_DIR/home/.local/state/omarchy/notifications"
  mkdir -p "$dir" || return 1
  python3 - "$dir" "$rows" <<'PY' || return 1
import json, os, sys
directory, payload = sys.argv[1], json.loads(sys.argv[2])
rows = []
for index, row in enumerate(payload):
    rows.append({
        "app": row["app"], "appIcon": row.get("appIcon", ""),
        "summary": row.get("summary", ""), "body": row.get("body", ""),
        "source": row.get("source", ""), "groupKey": row.get("groupKey", ""),
        "rawBody": row.get("rawBody", ""),
        # Live float `ts` and string `key`, as Omarchy 4.5+ writes them: the
        # row identity the badge store dedupes on.
        "ts": 1765000000.0 + index, "key": "wn-%d" % (index + 1),
    })
tmp = os.path.join(directory, ".live.tmp")
with open(tmp, "w") as stream:
    json.dump(rows, stream)
os.replace(tmp, os.path.join(directory, "live.json"))
PY
}

# Wait (up to ~15s) for the dock's own snapshot to hold exactly N rows.
wait_rows() {
  local want=$1 i
  for i in $(seq 60); do
    refresh
    [ "$(rows_count)" = "$want" ] && return 0
    sleep 0.25
  done
  return 1
}

# The dock's own answer for the rows it is holding: {"badges": {...},
# "urgent": [...], "rows": [...]}, produced by DockNotifLogic's two entry points
# inside the running dock (see tests/live/web-notif-shell.qml).
route() { body route 2>/dev/null || echo "{}"; }
rfield() {
  printf '%s' "$1" | python3 -c 'import json,sys
d = json.load(sys.stdin)
print(json.dumps(d.get(sys.argv[1])))' "$2" 2>/dev/null
}

echo "-- pre-flight: a PWA, its host browser, and the probe dock"
probe_start || { echo "   FAIL: the probe never started" >&2; probe_cleanup >/dev/null 2>&1; exit 1; }
# probe.sh checked the synthetic copy it read; from here on the owner's own file
# is the one that must not move.
PROBE_OWNER_CFG="$OWNER_CFG"
PROBE_OWNER_MD5=$(owner_md5)

for id in "$PWA_ID" "$BROWSER_ID"; do
  pinned=$(body pin "$id" 2>/dev/null || true)
  if [ "$(printf '%s' "$pinned" | j known)" != "True" ]; then
    fail "the dock never resolved a desktop entry for $id ($pinned)"
  elif [ "$(printf '%s' "$pinned" | j pinned)" != "True" ]; then
    fail "$id is not pinned after the dock's own togglePin ($pinned)"
  else
    note "$id is pinned (StartupWMClass=$(printf '%s' "$pinned" | j entry.startup))"
  fi
done
refresh
PWA_KEY=$(key_for "$PWA_NAME")
BROWSER_KEY=$(key_for "$BROWSER_NAME")
if [ -z "$PWA_KEY" ] || [ -z "$BROWSER_KEY" ]; then
  fail "the dock's model has no row for the suite's entries (pwa='$PWA_KEY' browser='$BROWSER_KEY')"
else
  note "the dock files them under pwa=$PWA_KEY browser=$BROWSER_KEY"
fi

echo "-- a site popup: the web app is badged, the host browser is not"
# The row is what Omarchy 4.5+ really writes for a site popup: the D-Bus app is
# the browser that hosts it, the origin is only in `source`/`groupKey`, and the
# body carries no URL. Without the origin the row can only mean the browser,
# which is exactly the wrong answer this suite is here to catch.
web_row="[{\"app\":\"$BROWSER_NAME\",\"appIcon\":\"$BROWSER_ID\",\"summary\":\"Ana\",\"body\":\"see you at 6\",
  \"source\":\"$SITE\",\"groupKey\":\"web:$SITE\",\"rawBody\":\"<b>Ana</b>: see you at 6\"}]"
write_live "$web_row" || fail "could not write the popup file"
if ! wait_rows 1; then
  fail "the dock's watcher never delivered the popup (it saw $(rows_count) rows)"
else
  source_seen=$(printf '%s' "$STATE" | j rows.0.source)
  group_seen=$(printf '%s' "$STATE" | j rows.0.groupKey)
  if [ "$source_seen" != "$SITE" ] || [ "$group_seen" != "web:$SITE" ]; then
    fail "the watcher dropped the web origin (source='$source_seen' groupKey='$group_seen')"
  else
    note "the watcher delivered source=$source_seen groupKey=$group_seen"
  fi
  answer=$(route)
  if [ "$(badge_of "$answer" "$PWA_KEY")" != "1" ]; then
    fail "the web app's badge is '$(badge_of "$answer" "$PWA_KEY")', not 1; badges=$(badges_of "$answer")"
  else
    note "the web app's tile carries 1 badge"
  fi
  if [ "$(badge_of "$answer" "$BROWSER_KEY")" != "0" ]; then
    fail "the host browser was credited too ('$(badge_of "$answer" "$BROWSER_KEY")'); badges=$(badges_of "$answer")"
  else
    note "the host browser was not credited (badges=$(badges_of "$answer"))"
  fi
  if ! urgent_of "$answer" | grep -q "\"$PWA_KEY\""; then
    fail "the urgency bounce did not reach the web app (urgent=$(urgent_of "$answer"))"
  elif urgent_of "$answer" | grep -q "\"$BROWSER_KEY\""; then
    fail "the urgency bounce also reached the host browser (urgent=$(urgent_of "$answer"))"
  else
    note "the bounce reached the web app only (urgent=$(urgent_of "$answer"))"
  fi
fi

echo "-- control: a notification from the browser itself still badges it"
write_live "[{\"app\":\"$BROWSER_NAME\",\"appIcon\":\"$BROWSER_ID\",\"summary\":\"Ana\",\"body\":\"see you at 6\",
  \"source\":\"$SITE\",\"groupKey\":\"web:$SITE\",\"rawBody\":\"<b>Ana</b>: see you at 6\"},
  {\"app\":\"$BROWSER_NAME\",\"appIcon\":\"$BROWSER_ID\",\"summary\":\"Build finished\",\"body\":\"the site build passed\"}]" ||
  fail "could not rewrite the popup file"
if ! wait_rows 2; then
  fail "the dock never delivered the second popup (it saw $(rows_count) rows)"
else
  answer=$(route)
  if [ "$(badge_of "$answer" "$BROWSER_KEY")" != "1" ]; then
    fail "the browser's own notification did not badge it ('$(badge_of "$answer" "$BROWSER_KEY")'); badges=$(badges_of "$answer")"
  elif [ "$(badge_of "$answer" "$PWA_KEY")" != "1" ]; then
    fail "the web app's count changed when the browser's own notification arrived ('$(badge_of "$answer" "$PWA_KEY")')"
  else
    note "web app 1, browser 1: each app is credited only for its own popup"
  fi
fi

echo "-- the dock logged no runtime fault while it routed"
if grep -qE "TypeError|ReferenceError" "$(probe_log)" 2>/dev/null; then
  fail "the dock logged a runtime error:"
  grep -m3 -E "TypeError|ReferenceError" "$(probe_log)" | sed 's/^/     /' >&2
else
  note "no TypeError/ReferenceError in the probe log"
fi

probe_cleanup || fail "the probe session left something behind"

if [ "$fail" = "0" ]; then
  echo "WEB NOTIF PASSED: a site popup lands on the web app, never on its host browser"
else
  echo "WEB NOTIF FAILED" >&2
fi
exit $fail
