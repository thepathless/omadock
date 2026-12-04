#!/usr/bin/env bash
# Icon themes for the whole desktop.
#
#   icon-theme.sh list            one "id|Name|Inherits" line per complete theme
#   icon-theme.sh apply <id>      make an installed <id> the desktop's icon theme
#   icon-theme.sh install         fetch, verify and apply the WhiteSur (macOS) icons
#
# `list` reads the index.theme of every icon directory the freedesktop spec
# names, but only advertises a directory that actually has icon artwork: an
# index.theme left behind by an interrupted copy is not a theme. `apply` refuses
# an id that is not installed and complete before it writes anything. `apply`
# writes the same places the desktop reads: gsettings (GTK and, with
# QT_QPA_PLATFORMTHEME=gtk3, Qt), both GTK settings files, ~/.icons/default,
# the staged Omarchy theme, and KDE/Qt config files when they exist. Existing
# keys in those files are preserved; nothing outside $HOME is written and no
# privilege is requested.
#
# `install` fetches the pinned commit (never its tag) into a staging directory
# outside the icon roots, checks out that commit detached and verifies what
# landed, runs upstream's installer there, verifies the resulting theme, and
# only then moves complete theme directories into ~/.local/share/icons. A
# remote that cannot serve the commit any more is a loud failure, not a
# different build. A failed or interrupted
# download/install therefore leaves no half-populated theme for `list` to
# advertise, and a retry starts from a clean stage. An already-installed
# WhiteSur is applied without downloading again.
#
# Usage from a QML panel: the theme id is passed as an argument, never spliced
# into a command line.

set -uo pipefail

theme_dirs() {
  printf '%s\n' "$HOME/.icons" "$HOME/.local/share/icons" /usr/share/icons
}

# The same rule as DockIconTheme.safeId: an id is a directory name, passed as
# one argv element to gsettings, never parsed by a shell.
valid_id() {
  local id=${1:-}
  # Exact byte set, not a locale-sensitive range: `[A-Za-z]` under a UTF-8
  # locale can accept non-ASCII letters, which is why this is a case pattern.
  case "$id" in
    ''|[!ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789]*) return 1 ;;
  esac
  case "$id" in
    *[!ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789._+-]*) return 1 ;;
  esac
  return 0
}

# An index.theme without any artwork is what an interrupted install leaves
# behind. Find one real icon file (Yaru and friends put it under 16x16/apps,
# not a top-level apps) so that prefix is never advertised or applied.
theme_complete() {
  local dir=$1 found
  [ -f "$dir/index.theme" ] || return 1
  # -L follows a size directory shared through a symlink, as icon-index.sh
  # does: a theme can carry another theme's artwork that way, and it is still
  # complete (WhiteSur-dark/apps/scalable -> ../../WhiteSur/apps/scalable).
  found=$(find -L "$dir" -type f \( -path '*/apps/*' -o -path '*/places/*' \
    -o -path '*/devices/*' -o -path '*/mimetypes/*' \) -print -quit 2>/dev/null)
  [ -n "$found" ]
}

# The first installed, complete copy of an id, in the freedesktop lookup order.
theme_path() {
  local id=$1 base
  while IFS= read -r base; do
    if [ -f "$base/$id/index.theme" ] && theme_complete "$base/$id"; then
      printf '%s\n' "$base/$id"
      return 0
    fi
  done < <(theme_dirs)
  return 1
}

# Split an index.theme into "Name" and "Inherits", from its [Icon Theme]
# section only: later sections (ScaledDirectories etc.) carry no theme name.
index_field() {
  awk -v want="$1" '
    /^\[/ { main = ($0 == "[Icon Theme]") ; next }
    main && index($0, want "=") == 1 { print substr($0, length(want) + 2); exit }
  ' "$2"
}

list_themes() {
  local base dir id name inherits
  while IFS= read -r base; do
    [ -d "$base" ] || continue
    for dir in "$base"/*; do
      [ -f "$dir/index.theme" ] || continue
      id=$(basename "$dir")
      # hicolor/default/locolor are lookup fallbacks, not choosable themes.
      case "$id" in
        .*) continue ;;
        hicolor|locolor|default|default-dark) continue ;;
      esac
      valid_id "$id" || continue
      theme_complete "$dir" || continue
      name=$(index_field Name "$dir/index.theme")
      [ -n "$name" ] || continue
      inherits=$(index_field Inherits "$dir/index.theme")
      printf '%s|%s|%s\n' "$id" "$name" "$inherits"
    done
  done < <(theme_dirs)
}

# Reject managed symlinks, non-regular targets, non-directory ancestors, and
# unwritable paths/parents before mutating any config file or gsettings.
preflight_target() {
  local file=$1 anc writable=""
  if [ -L "$file" ]; then
    echo "icon-theme: refusing managed symlink: $file" >&2
    return 7
  fi
  if [ -e "$file" ] && [ ! -f "$file" ]; then
    echo "icon-theme: target is not a regular file: $file" >&2
    return 1
  fi
  if [ -e "$file" ] && [ ! -w "$file" ]; then
    echo "icon-theme: cannot write to $file" >&2
    return 1
  fi
  anc=$(dirname "$file")
  while [ "$anc" != "/" ]; do
    if [ -e "$anc" ] || [ -L "$anc" ]; then
      if [ ! -d "$anc" ]; then
        echo "icon-theme: ancestor is not a directory: $anc" >&2
        return 1
      fi
      if [ -z "$writable" ]; then
        if [ ! -w "$anc" ]; then
          echo "icon-theme: directory is not writable: $anc" >&2
          return 1
        fi
        writable=1
      fi
    fi
    [ "$anc" = "$HOME" ] && break
    anc=$(dirname "$anc")
  done
  if [ -z "$writable" ]; then
    echo "icon-theme: no writable parent directory for $file" >&2
    return 1
  fi
  return 0
}

preflight_apply_targets() {
  local staged="$HOME/.local/state/omarchy/current/theme/icons.theme"
  local d opt
  for d in "$HOME/.config/gtk-3.0" "$HOME/.config/gtk-4.0" "$HOME/.icons/default" "$HOME/.config/qt5ct" "$HOME/.config/qt6ct"; do
    if [ -L "$d" ]; then
      echo "icon-theme: refusing managed symlink: $d" >&2
      return 7
    fi
  done
  preflight_target "$HOME/.config/gtk-3.0/settings.ini" || return $?
  preflight_target "$HOME/.config/gtk-4.0/settings.ini" || return $?
  preflight_target "$HOME/.icons/default/index.theme" || return $?
  if [ -d "$(dirname "$staged")" ] || [ -e "$staged" ] || [ -L "$staged" ]; then
    preflight_target "$staged" || return $?
  fi
  for opt in "$HOME/.config/kdeglobals" "$HOME/.config/qt5ct/qt5ct.conf" "$HOME/.config/qt6ct/qt6ct.conf"; do
    if [ -e "$opt" ] || [ -L "$opt" ]; then
      preflight_target "$opt" || return $?
    fi
  done
}

_APPLY_BK_DIR=""
_APPLY_IDX=0
_APPLY_OWNED_FILES=()
_APPLY_PRE_BKS=()
_APPLY_OWNED_COPIES=()
_APPLY_FILE_IDS=()
_APPLY_DIR_IDS=()
_APPLY_CREATED_DIRS=()
_APPLY_CREATED_DIR_IDS=()

# Identity of an object, not of its name: `%d:%i` of what the path resolves to.
# A directory replaced at a path keeps the name and gets a new inode, so this is
# what separates "the object this apply wrote" from "whatever is there now".
_path_id() {
  stat -L -c '%d:%i' -- "$1" 2>/dev/null
}

_files_equal() {
  local a=$1 b=$2
  if command -v cmp >/dev/null 2>&1; then
    cmp -s -- "$a" "$b" 2>/dev/null
    return $?
  fi
  [ "$(cksum < "$a" 2>/dev/null)" = "$(cksum < "$b" 2>/dev/null)" ]
}

_dir_has_entries() {
  local d=$1 f
  for f in "$d"/* "$d"/.[!.]* "$d"/..?*; do
    { [ -e "$f" ] || [ -L "$f" ]; } && return 0
  done
  return 1
}

# Restore or remove one target inside the directory object this apply wrote it
# in: the subshell's working directory is a kernel reference to that object, so
# the mutation lands in what was verified, never in a directory that replaced
# the path in between (`stat .` is that object by construction; the path is
# then read from outside to notice a swap that happened before the cd).
# Omarchy's theme switch deletes current/theme and moves a new one in, which is
# how a rollback would otherwise restore an old icons.theme into it.
#   1 dir  2 dir identity  3 basename  4 file identity  5 what we wrote
#   6 the pre-apply copy ("" removes it)
# rc: 0 restored, 4 removed, 2 preserved, 3 gone, 1 failed (recovery recorded).
_bound_rollback() {
  local dir=$1 want=$2 base=$3 file_id=$4 owned=$5 pre=$6
  (
    cd -- "$dir" 2>/dev/null || exit 1
    [ -n "$want" ] && [ "$(_path_id .)" = "$want" ] || exit 2
    [ "$(_path_id "$dir")" = "$want" ] || exit 2
    [ -L "./$base" ] && exit 2
    [ -e "./$base" ] || exit 3
    [ -f "./$base" ] || exit 2
    [ -n "$file_id" ] && [ "$(_path_id "./$base")" = "$file_id" ] || exit 2
    [ -n "$owned" ] && _files_equal "./$base" "$owned" || exit 2
    if [ -z "$pre" ]; then
      rm -f -- "./$base" && exit 4
      [ "$(_path_id "$dir")" = "$want" ] && exit 1
      exit 2
    fi
    tmp=$(mktemp "./.omadock-rollback.XXXXXX") || { [ "$(_path_id "$dir")" = "$want" ] && exit 1; exit 2; }
    if cp -p -- "$pre" "$tmp" && mv -- "$tmp" "./$base"; then exit 0; fi
    rm -f -- "$tmp"
    [ "$(_path_id "$dir")" = "$want" ] && exit 1
    exit 2
  )
}

# Remove a directory this apply created, by identity, from inside its parent.
# rc: 0 removed, 2 preserved, 3 already gone, 1 failed.
_bound_rmdir() {
  local parent=$1 want=$2 base=$3
  (
    cd -- "$parent" 2>/dev/null || exit 1
    [ -L "./$base" ] && exit 2
    [ -d "./$base" ] || exit 3
    [ -n "$want" ] && [ "$(_path_id "./$base")" = "$want" ] || exit 2
    _dir_has_entries "./$base" && exit 2
    rmdir -- "./$base" && exit 0
    exit 1
  )
}

_ensure_dir() {
  local dir=$1 cur=$1 part i did missing=()
  if [ -z "${_APPLY_BK_DIR:-}" ]; then
    mkdir -p -- "$dir" || { echo "icon-theme: failed creating $dir" >&2; return 1; }
    return 0
  fi
  while [ "$cur" != "/" ] && [ "$cur" != "." ]; do
    [ -e "$cur" ] || [ -L "$cur" ] && break
    missing+=("$cur")
    cur=$(dirname "$cur")
  done
  for ((i = ${#missing[@]} - 1; i >= 0; i--)); do
    part=${missing[$i]}
    if mkdir -- "$part" 2>/dev/null; then
      did=$(_path_id "$part" || true)
      _APPLY_CREATED_DIRS+=("$part")
      _APPLY_CREATED_DIR_IDS+=("$did")
    elif [ ! -d "$part" ] || [ -L "$part" ]; then
      echo "icon-theme: failed creating $part" >&2
      return 1
    fi
  done
  [ -d "$dir" ] && [ ! -L "$dir" ] || { echo "icon-theme: failed creating $dir" >&2; return 1; }
}

# Install a staged file as $file inside the directory object $file names now: the
# subshell cd's into it, records its identity from `.`, stages the content there
# and renames inside it, so the recorded identity and the installed file belong
# to the object verified, never to a path swapped afterwards. The installed
# identity is the new file's inode read before the rename (rename preserves it),
# so rollback can tell our write from anyone else's.
commit_tmp() {
  local tmp=$1 file=$2 pre_bk="" owned_bk="" dir base ids rc did fid pre_rec
  if [ -L "$file" ]; then
    rm -f "$tmp"
    echo "icon-theme: refusing managed symlink: $file" >&2
    return 7
  fi
  if [ -n "${_APPLY_BK_DIR:-}" ]; then
    if [ -e "$file" ] && [ ! -f "$file" ]; then
      rm -f "$tmp"
      echo "icon-theme: target is not a regular file: $file" >&2
      return 1
    fi
    pre_bk="$_APPLY_BK_DIR/pre_${_APPLY_IDX}"
    owned_bk="$_APPLY_BK_DIR/owned_${_APPLY_IDX}"
    if ! cp -p -- "$tmp" "$owned_bk"; then
      rm -f "$tmp" "$owned_bk"
      echo "icon-theme: failed staging rollback record for $file" >&2
      return 1
    fi
  fi
  dir=$(dirname -- "$file")
  base=$(basename -- "$file")
  ids=$(
    cd -- "$dir" 2>/dev/null || exit 1
    did=$(_path_id .) || exit 1
    [ -n "$did" ] && [ "$(_path_id "$dir")" = "$did" ] || exit 1
    pre_rec=""
    if [ -n "$pre_bk" ] && { [ -e "./$base" ] || [ -L "./$base" ]; }; then
      [ -L "./$base" ] && exit 2
      [ -f "./$base" ] || exit 1
      cp -p -- "./$base" "$pre_bk" || exit 1
      pre_rec=$pre_bk
    fi
    stage=$(mktemp "./.omadock-commit.XXXXXX") || exit 1
    cp -p -- "$tmp" "$stage" || { rm -f -- "$stage"; exit 1; }
    fid=$(_path_id "$stage") || { rm -f -- "$stage"; exit 1; }
    mv -- "$stage" "./$base" || { rm -f -- "$stage"; exit 1; }
    # A rename keeps the inode; anything else is not the atomic write this
    # promises, so it is a failure and never recorded as an owned file.
    [ "$(_path_id "./$base")" = "$fid" ] || exit 1
    printf '%s|%s|%s\n' "$did" "$fid" "$pre_rec"
  )
  rc=$?
  rm -f "$tmp"
  if [ "$rc" -ne 0 ]; then
    rm -f "$pre_bk" "$owned_bk"
    if [ "$rc" -eq 2 ]; then
      echo "icon-theme: refusing managed symlink: $file" >&2
      return 7
    fi
    echo "icon-theme: failed updating $file" >&2
    return 1
  fi
  if [ -n "${_APPLY_BK_DIR:-}" ]; then
    IFS='|' read -r did fid pre_rec <<<"$ids"
    _APPLY_IDX=$((_APPLY_IDX + 1))
    _APPLY_OWNED_FILES+=("$file")
    _APPLY_PRE_BKS+=("$pre_rec")
    _APPLY_OWNED_COPIES+=("$owned_bk")
    _APPLY_FILE_IDS+=("$fid")
    _APPLY_DIR_IDS+=("$did")
  fi
}

write_plain() {
  local file=$1 text=$2 tmp
  if [ -L "$file" ]; then
    echo "icon-theme: refusing managed symlink: $file" >&2
    return 7
  fi
  tmp=$(mktemp "${file}.XXXXXX") || { echo "icon-theme: failed writing $file" >&2; return 1; }
  if ! printf '%s\n' "$text" > "$tmp"; then
    rm -f "$tmp"
    echo "icon-theme: failed writing $file" >&2
    return 1
  fi
  commit_tmp "$tmp" "$file"
}

# Replace or add gtk-icon-theme-name in a GTK settings file, keeping every
# other key. A file without a [Settings] section gets one.
write_gtk_settings() {
  local file=$1 theme=$2 tmp
  _ensure_dir "$(dirname "$file")" || return 1
  if [ -L "$file" ]; then
    echo "icon-theme: refusing managed symlink: $file" >&2
    return 7
  fi
  if [ ! -f "$file" ]; then
    write_plain "$file" $'[Settings]\ngtk-icon-theme-name='"$theme"
    return $?
  fi
  tmp=$(mktemp "${file}.XXXXXX") || { echo "icon-theme: failed updating $file" >&2; return 1; }
  if grep -q '^\[Settings\]' "$file"; then
    if ! awk -v t="$theme" '
      /^\[Settings\]/ { print; if (!done) { print "gtk-icon-theme-name=" t; done = 1 } ; next }
      /^gtk-icon-theme-name=/ { if (!done) { print "gtk-icon-theme-name=" t; done = 1 } ; next }
      { print }
      END { if (!done) print "gtk-icon-theme-name=" t }
    ' "$file" > "$tmp"; then
      rm -f "$tmp"
      echo "icon-theme: failed updating $file" >&2
      return 1
    fi
  else
    if ! { printf '[Settings]\ngtk-icon-theme-name=%s\n' "$theme"; cat "$file"; } > "$tmp"; then
      rm -f "$tmp"
      echo "icon-theme: failed updating $file" >&2
      return 1
    fi
  fi
  commit_tmp "$tmp" "$file"
}

# [Icons] Theme= in kdeglobals, when KDE applications are configured here.
write_kde() {
  local file=$HOME/.config/kdeglobals theme=$1 tmp
  if [ -L "$file" ]; then
    echo "icon-theme: refusing managed symlink: $file" >&2
    return 7
  fi
  [ -f "$file" ] || return 0
  tmp=$(mktemp "${file}.XXXXXX") || { echo "icon-theme: failed updating $file" >&2; return 1; }
  # Only [Icons] owns this key: a Theme= line in another section is somebody
  # else's setting and must survive (the header promises every other key is
  # preserved), so the rules track the section they are in.
  if ! awk -v t="$theme" '
    /^\[/ { section = $0 }
    $0 == "[Icons]" { print; if (!done) { print "Theme=" t; done = 1 } ; next }
    section == "[Icons]" && /^Theme=/ { if (!done) { print "Theme=" t; done = 1 } ; next }
    { print }
    END { if (!done) print "[Icons]\nTheme=" t }
  ' "$file" > "$tmp"; then
    rm -f "$tmp"
    echo "icon-theme: failed updating $file" >&2
    return 1
  fi
  commit_tmp "$tmp" "$file"
}

# icon_theme= in a qt5ct/qt6ct config, when one is in use.
write_qtct() {
  local file=$1 theme=$2 tmp
  if [ -L "$file" ]; then
    echo "icon-theme: refusing managed symlink: $file" >&2
    return 7
  fi
  [ -f "$file" ] || return 0
  tmp=$(mktemp "${file}.XXXXXX") || { echo "icon-theme: failed updating $file" >&2; return 1; }
  if grep -q '^icon_theme=' "$file"; then
    if ! sed "s|^icon_theme=.*|icon_theme=$theme|" "$file" > "$tmp"; then
      rm -f "$tmp"
      echo "icon-theme: failed updating $file" >&2
      return 1
    fi
  else
    if ! { cat "$file"; printf 'icon_theme=%s\n' "$theme"; } > "$tmp"; then
      rm -f "$tmp"
      echo "icon-theme: failed updating $file" >&2
      return 1
    fi
  fi
  commit_tmp "$tmp" "$file"
}

_rollback_apply() {
  local i target pre_bk owned_bk file_id dir_id dir failed=0 rec_entries=() rc
  for ((i = ${#_APPLY_OWNED_FILES[@]} - 1; i >= 0; i--)); do
    target=${_APPLY_OWNED_FILES[$i]}
    pre_bk=${_APPLY_PRE_BKS[$i]}
    owned_bk=${_APPLY_OWNED_COPIES[$i]}
    file_id=${_APPLY_FILE_IDS[$i]}
    dir_id=${_APPLY_DIR_IDS[$i]}
    _bound_rollback "$(dirname -- "$target")" "$dir_id" "$(basename -- "$target")" \
      "$file_id" "$owned_bk" "$pre_bk"
    rc=$?
    case $rc in
      0|4) ;;
      2) echo "icon-theme: preserving concurrent change to $target" >&2 ;;
      3) [ -n "$pre_bk" ] && echo "icon-theme: preserving concurrent removal of $target" >&2 ;;
      *)
        failed=1
        rec_entries+=("$target"$'\t'"${pre_bk:-<remove>}")
        echo "icon-theme: rollback failed restoring $target" >&2
        ;;
    esac
  done

  for ((i = ${#_APPLY_CREATED_DIRS[@]} - 1; i >= 0; i--)); do
    dir=${_APPLY_CREATED_DIRS[$i]}
    dir_id=${_APPLY_CREATED_DIR_IDS[$i]}
    _bound_rmdir "$(dirname -- "$dir")" "$dir_id" "$(basename -- "$dir")"
    rc=$?
    case $rc in
      0|3) ;;
      2) echo "icon-theme: preserving concurrent change to $dir" >&2 ;;
      *)
        failed=1
        rec_entries+=("$dir"$'\t'"<rmdir>")
        echo "icon-theme: rollback failed removing $dir" >&2
        ;;
    esac
  done

  if [ "$failed" -ne 0 ]; then
    printf '%s\n' "${rec_entries[@]}" > "$_APPLY_BK_DIR/recovery.tsv" 2>/dev/null || true
    echo "icon-theme: rollback incomplete; recovery data retained at $_APPLY_BK_DIR" >&2
    return 1
  fi
  rm -rf -- "$_APPLY_BK_DIR"
}

apply_gsettings() {
  local theme=$1 g_err
  command -v gsettings >/dev/null 2>&1 || return 0
  if ! g_err=$(gsettings set org.gnome.desktop.interface icon-theme "$theme" 2>&1); then
    echo "icon-theme: gsettings failed${g_err:+: $g_err}" >&2
    return 1
  fi
}

apply_theme() {
  local theme=$1 staged="$HOME/.local/state/omarchy/current/theme/icons.theme"
  local ok=1 rc=1

  preflight_apply_targets || return $?

  acquire_theme_set_lock

  _APPLY_BK_DIR=$(mktemp -d "${TMPDIR:-/tmp}/.omadock-theme-apply.XXXXXX") || {
    echo "icon-theme: failed allocating backup directory" >&2
    release_theme_set_lock
    return 1
  }
  _APPLY_IDX=0
  _APPLY_OWNED_FILES=()
  _APPLY_PRE_BKS=()
  _APPLY_OWNED_COPIES=()
  _APPLY_FILE_IDS=()
  _APPLY_DIR_IDS=()
  _APPLY_CREATED_DIRS=()
  _APPLY_CREATED_DIR_IDS=()

  write_gtk_settings "$HOME/.config/gtk-3.0/settings.ini" "$theme" &&
    write_gtk_settings "$HOME/.config/gtk-4.0/settings.ini" "$theme" &&
    _ensure_dir "$HOME/.icons/default" &&
    write_plain "$HOME/.icons/default/index.theme" $'[Icon Theme]\nInherits='"$theme" &&
    { [ ! -d "$(dirname "$staged")" ] || write_plain "$staged" "$theme"; } &&
    write_kde "$theme" &&
    write_qtct "$HOME/.config/qt5ct/qt5ct.conf" "$theme" &&
    write_qtct "$HOME/.config/qt6ct/qt6ct.conf" "$theme" &&
    apply_gsettings "$theme" &&
    ok=0 || rc=$?

  if [ "$ok" -ne 0 ]; then
    _rollback_apply || true
    _APPLY_BK_DIR=""
    release_theme_set_lock
    return "$rc"
  fi
  rm -rf -- "$_APPLY_BK_DIR"
  _APPLY_BK_DIR=""
  release_theme_set_lock
  printf '%s\n' "$theme"
}

# The one theme the dock offers to fetch for you: WhiteSur, a macOS Big Sur
# look. The download is a full commit, not the tag it was published under: a
# tag can be moved, and this script executes what it fetched, so the commit is
# the only name for the code that cannot drift. Upstream tag for this commit:
# 2026-09-10 (the release verified in 2026-10). The installer runs against a
# staging directory under ~/.local/share, outside the icon roots, so `list`
# never sees a partial theme.
#
# To re-pin after checking a newer release, resolve its tag and change
# WHITESUR_COMMIT and the tag name in this comment together:
#   git ls-remote https://github.com/vinceliuice/WhiteSur-icon-theme.git \
#     'refs/tags/<tag>' 'refs/tags/<tag>^{}'
# A `^{}` line is the commit when the tag is annotated; for a lightweight tag
# the plain ref already is the commit.
WHITESUR_REPO=https://github.com/vinceliuice/WhiteSur-icon-theme.git
WHITESUR_COMMIT=73d8040da51a9ed74e47c7366e7e9ff437601a5c
WHITESUR_STAGE=""
WHITESUR_BACKUP=""

# One icon-theme change at a time. A second install that starts while the
# first is still fetching would otherwise see neither a complete theme nor a
# destination, then move its own copy into the directory the first just made
# (mv nests it under WhiteSur/WhiteSur). It would also race the final apply.
# apply takes the same lock so a choice made during an install lands after the
# install instead of being overwritten by it. flock releases on exit, including
# SIGKILL, so a dead owner never blocks the next run.
LOCK_HELD=""

reclaim_stale_stages() {
  local dir pid
  [ "$LOCK_HELD" = 1 ] || return 0
  for dir in "$HOME/.local/share"/.omadock-whitesur.* "$HOME/.local/share"/.omadock-backup.*; do
    [ -d "$dir" ] || continue
    # No PID file means the stage predates this lock protocol; without proof
    # that its owner is dead, leave it alone.
    [ -f "$dir/pid" ] || continue
    pid=$(cat "$dir/pid" 2>/dev/null || true)
    case "$pid" in ''|*[!0-9]*) continue ;; esac
    kill -0 "$pid" 2>/dev/null && continue
    rm -rf "$dir"
  done
}

acquire_theme_lock() {
  local wait=${OMADOCK_ICON_LOCK_WAIT:-150}
  # Fail closed: silently proceeding without a lock is the race this function
  # exists to stop. util-linux (flock) ships with the rest of the stack.
  if ! command -v flock >/dev/null 2>&1; then
    echo "icon-theme: flock is required to serialise icon theme changes" >&2
    return 8
  fi
  # Lock the icon root itself: no lock file to leave behind, and every theme
  # move happens inside this directory's inode.
  mkdir -p "$HOME/.local/share/icons" || return 1
  exec 9<"$HOME/.local/share/icons" || return 1
  if ! flock -w "$wait" 9; then
    echo "icon-theme: another icon theme change is already running; try again shortly" >&2
    return 7
  fi
  LOCK_HELD=1
  reclaim_stale_stages
}

# Omarchy's own lock for `omarchy-theme-set`, which deletes
# current/theme and moves the next theme in (rm -rf + mv) while holding it.
# Joining means the staged icons.theme cannot be swapped mid-apply. It is an
# extra layer, not the guarantee: the identity binding protects rollback even
# from a writer that ignores this lock, so a switch in flight costs the wait.
THEME_SET_LOCK=""
acquire_theme_set_lock() {
  local lock
  [ -n "$THEME_SET_LOCK" ] && return 0
  lock="${XDG_RUNTIME_DIR:-/tmp}/omarchy-theme-set.lock"
  # Writability first: `exec 7>"$lock" 2>/dev/null` would send this shell's own
  # stderr to /dev/null for good (redirections on a bare `exec` are permanent).
  # A lock we cannot open is skipped, not fatal.
  [ -w "$(dirname -- "$lock")" ] || return 0
  { [ -e "$lock" ] && [ ! -w "$lock" ]; } && return 0
  exec 7>"$lock" || return 0
  if flock -w "${OMADOCK_THEME_LOCK_WAIT:-30}" 7; then
    THEME_SET_LOCK=$lock
    return 0
  fi
  exec 7>&-
  echo "icon-theme: a theme switch is in progress; applying without its lock (identity checks still protect it)" >&2
  return 0
}

release_theme_set_lock() {
  [ -n "$THEME_SET_LOCK" ] || return 0
  exec 7>&-
  THEME_SET_LOCK=""
}

cleanup_whitesur() {
  [ -n "$WHITESUR_STAGE" ] && rm -rf "$WHITESUR_STAGE"
  [ -n "$WHITESUR_BACKUP" ] && rm -rf "$WHITESUR_BACKUP"
  WHITESUR_STAGE=""
  WHITESUR_BACKUP=""
}

# Put any displaced incomplete theme directories back after a failed move.
restore_whitesur_backup() {
  local dest=$1 old name
  [ -n "$WHITESUR_BACKUP" ] || return 0
  for old in "$WHITESUR_BACKUP"/*; do
    [ -e "$old" ] || continue
    name=$(basename "$old")
    rm -rf "$dest/$name"
    mv "$old" "$dest/$name" 2>/dev/null || true
  done
}

# Fetch exactly $WHITESUR_COMMIT into $1, detached. Nothing is requested by
# branch or tag: a shallow fetch of the commit itself fails when the remote no
# longer serves it, so a moved tag or a dropped commit cannot quietly become
# what gets executed. The checkout is verified against the constant a second
# time, because that is the promise the next step (running upstream's
# installer) depends on.
fetch_whitesur() {
  local dir=$1
  git init --quiet "$dir" || return 1
  git -C "$dir" remote add origin "$WHITESUR_REPO" || return 1
  # GIT_TERMINAL_PROMPT=0 stops a private/redirected URL from waiting for
  # credentials; `timeout` bounds a hotel-wifi connection that never answers.
  # --foreground keeps the fetch in this script's process group, so a
  # terminal's Ctrl-C (or a shell shutdown killing the group) reaches git too;
  # without it timeout starts a new group, the signal misses the download and
  # the trap waits for something nobody is watching.
  if command -v timeout >/dev/null 2>&1; then
    GIT_TERMINAL_PROMPT=0 timeout --foreground "${OMADOCK_ICON_TIMEOUT:-120}" \
      git -C "$dir" fetch --quiet --depth 1 origin "$WHITESUR_COMMIT" || return 1
  else
    GIT_TERMINAL_PROMPT=0 git -C "$dir" fetch --quiet --depth 1 origin "$WHITESUR_COMMIT" || return 1
  fi
  git -C "$dir" checkout --quiet --detach FETCH_HEAD || return 1
  [ "$(git -C "$dir" rev-parse HEAD 2>/dev/null)" = "$WHITESUR_COMMIT" ]
}

install_whitesur() {
  command -v git >/dev/null 2>&1 || { echo "icon-theme: git is not installed" >&2; return 3; }
  acquire_theme_lock || return $?

  local dest="$HOME/.local/share/icons" stage backup name dir rc
  # A complete WhiteSur already on disk is still installed; apply it without
  # touching the network or duplicating directories. This makes a second click
  # idempotent even if the UI entry reappears.
  if [ -n "$(theme_path WhiteSur)" ]; then
    apply_theme WhiteSur
    return $?
  fi

  mkdir -p "$HOME/.local/share" "$dest" || return 1
  stage=$(mktemp -d "$HOME/.local/share/.omadock-whitesur.XXXXXX") || return 1
  if ! printf '%s\n' "$$" > "$stage/pid"; then
    rm -rf "$stage"
    return 1
  fi
  WHITESUR_STAGE=$stage
  WHITESUR_BACKUP=""
  trap cleanup_whitesur EXIT INT TERM HUP

  # Git's own stderr (a proxy URL, a resolved host, a certificate subject) is
  # noise for the settings row, so it goes to the stage's log and only one
  # honest sentence reaches stderr. The stage, log and all go with the trap.
  fetch_whitesur "$stage/src" >"$stage/clone.log" 2>&1
  rc=$?
  if [ "$rc" -ne 0 ]; then
    echo "icon-theme: could not download WhiteSur at the pinned commit $WHITESUR_COMMIT; check your connection and try again, or re-pin if upstream no longer serves that commit" >&2
    return 4
  fi

  # No -t flag: upstream's default variant is the blue macOS set, and its
  # --theme list accepts only colour names, not "blue". Everything it writes
  # goes to the stage, not to the icon roots.
  mkdir -p "$stage/icons" || return 1
  ( cd "$stage/src" && bash ./install.sh -d "$stage/icons" >"$stage/install.log" 2>&1 )
  rc=$?
  if [ "$rc" -ne 0 ]; then
    echo "icon-theme: the WhiteSur installer failed; nothing was changed" >&2
    return 5
  fi
  if ! theme_complete "$stage/icons/WhiteSur"; then
    echo "icon-theme: the WhiteSur installer finished without a complete theme; nothing was changed" >&2
    return 5
  fi

  backup=$(mktemp -d "$HOME/.local/share/.omadock-backup.XXXXXX") || return 1
  if ! printf '%s\n' "$$" > "$backup/pid"; then
    rm -rf "$backup"
    return 1
  fi
  WHITESUR_BACKUP=$backup
  # Move only complete staged directories. Existing complete variants win;
  # an incomplete copy (from an older interrupted run) is displaced and
  # restored if the move fails. Each moved directory is complete on its own,
  # so even a kill between moves cannot expose a half-populated theme.
  for dir in "$stage/icons"/*; do
    [ -d "$dir" ] || continue
    [ -f "$dir/index.theme" ] || continue
    name=$(basename "$dir")
    valid_id "$name" || continue
    theme_complete "$dir" || continue
    if [ -e "$dest/$name" ]; then
      theme_complete "$dest/$name" && continue
      if ! mv "$dest/$name" "$backup/$name"; then
        echo "icon-theme: could not replace $name" >&2
        restore_whitesur_backup "$dest"
        return 1
      fi
    fi
    if ! mv "$dir" "$dest/$name"; then
      echo "icon-theme: could not install $name" >&2
      restore_whitesur_backup "$dest"
      return 1
    fi
  done

  apply_theme WhiteSur
}

case "${1:-}" in
  list) list_themes ;;
  install) install_whitesur ;;
  apply)
    theme=${2:-}
    # A theme id is a directory name: anything else is refused before it can
    # reach a file path or a gsettings value.
    if ! valid_id "$theme"; then
      echo "icon-theme: invalid theme id" >&2
      exit 2
    fi
    # A choice made while an install is in flight waits for it, then applies
    # its own theme; otherwise the installer's final apply would overwrite it.
    acquire_theme_lock || exit $?
    if [ -z "$(theme_path "$theme")" ]; then
      echo "icon-theme: theme is not installed: $theme" >&2
      exit 6
    fi
    apply_theme "$theme"
    ;;
  *)
    echo "usage: icon-theme.sh list | icon-theme.sh install | icon-theme.sh apply <theme-id>" >&2
    exit 2
    ;;
esac
