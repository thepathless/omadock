#!/usr/bin/env bash
# Staging and reverting the writes one icon-theme apply makes.
#
# Sourced by scripts/icon-theme.sh; never run on its own. Every setting is
# installed with one rename inside the directory object that already exists
# (commit_tmp), and every revert takes the live revision out of that object
# before judging it (_bound_rollback), so a concurrent settings write is
# preserved instead of overwritten - see the note above _take for why the
# check cannot be a path lookup.
#
# `$HOME` only: every path this file touches was pre-flighted by the caller.

set -uo pipefail

_APPLY_BK_DIR=""
_APPLY_IDX=0
_APPLY_OWNED_FILES=()
_APPLY_PRE_BKS=()
_APPLY_OWNED_COPIES=()
_APPLY_FILE_IDS=()
_APPLY_FILE_STAMPS=()
_APPLY_DIR_IDS=()
_APPLY_CREATED_DIRS=()
_APPLY_CREATED_DIR_IDS=()

# Identity of an object, not of its name: `%d:%i` of what the path resolves to.
# A directory replaced at a path keeps the name and gets a new inode, so this is
# what separates "the object this apply wrote" from "whatever is there now".
_path_id() {
  stat -L -c '%d:%i' -- "$1" 2>/dev/null
}

# Modification timestamp with nanosecond precision (`mv` preserves mtime; writes update it).
_file_stamp() {
  stat -L -c '%.Y' -- "$1" 2>/dev/null
}

# True when another process holds an open writable descriptor (O_WRONLY/O_RDWR)
# on $1. Renaming a file via _take leaves open descriptors attached to $slot/live.
_has_write_fd() {
  local target=$1 self=${BASHPID:-$$} fd pid fdnum line flags
  for fd in /proc/[0-9]*/fd/*; do
    [ "$fd" -ef "$target" ] || continue
    pid=${fd#/proc/}
    pid=${pid%%/*}
    [ "$pid" = "$self" ] && continue
    fdnum=${fd##*/}
    while IFS= read -r line; do
      case $line in
        flags:*)
          flags=${line#flags:}
          flags=${flags//[[:space:]]/}
          case $flags in
            ''|*[!0-7]*) ;;
            *) (( (8#$flags & 3) != 0 )) && return 0 ;;
          esac
          break
          ;;
      esac
    done < "/proc/$pid/fdinfo/$fdnum" 2>/dev/null || true
  done
  return 1
}

_is_owned_taken() {
  local taken=$1 file_id=$2 fstamp=$3 owned=$4
  [ -n "$file_id" ] && [ -n "$fstamp" ] || return 1
  [ "$(_path_id "$taken" || true)" = "$file_id" ] || return 1
  [ "$(_file_stamp "$taken" || true)" = "$fstamp" ] || return 1
  { [ -z "$owned" ] || _files_equal "$taken" "$owned"; } || return 1
  ! _has_write_fd "$taken"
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

# --- taking a revision out of the way ----------------------------------------
#
# A revert has to answer one question about bytes, not about a path: are the
# bytes now live the ones this apply wrote? Two path lookups cannot answer it -
# a settings writer that does not take Omarchy's theme lock (a daemon, a KDE
# tool, an editor) can write between the check and the replacement, and a
# rename over the path would then discard what it wrote. So the revert *takes*
# the live revision out of the directory with one rename and inspects what it
# took:
#
#   _take      one rename: the name that comes back holds the revision that was
#              live at that instant, and the path is free of it
#   inspect    the decision is made on those bytes, which cannot move
#   _give_back puts a foreign revision back under its name, and only into a free
#              path (`mv -n`), so a newer write that appeared meanwhile wins
#
# Nothing a writer does in that window is discarded: either its revision is
# handed back untouched, or it is newer than the path and is kept there while
# the revision we hold is reported instead of deleted.

# 1 base (relative to the cwd, which is the bound directory) -> prints the slot
# directory holding ./live, the revision that was live at the instant of the
# rename. rc 2: nothing was taken.
_take() {
  local base=$1 slot
  slot=$(mktemp -d "./.omadock-take.XXXXXX" 2>/dev/null) || return 2
  if ! mv -- "./$base" "$slot/live" 2>/dev/null; then
    rmdir -- "$slot" 2>/dev/null || true
    return 2
  fi
  printf '%s' "$slot"
}

# 1 taken  2 base: hand a revision back to its own name, only into a free path,
# and only when the name really carries it afterwards (`mv -n` reports success
# when it skips an occupied destination).
_give_back() {
  local taken=$1 base=$2 id
  if [ -e "./$base" ] || [ -L "./$base" ]; then return 1; fi
  id=$(_path_id "$taken")
  # -T refuses moving $taken inside a concurrently created directory at ./$base.
  mv -n -T -- "$taken" "./$base" 2>/dev/null || return 1
  [ -n "$id" ] && [ "$(_path_id "./$base")" = "$id" ]
}

# Restore or remove one target inside the directory object this apply wrote it
# in. The subshell's working directory is a kernel reference to that object, so
# the mutation lands in what was verified, never in a directory that replaced
# the path in between (`stat .` is that object by construction; the path is
# then read from outside to notice a swap that happened before the cd), and the
# file is taken out before it is judged, so the revision reverted is the one
# that was live.
#   1 dir  2 dir identity  3 basename  4 file identity  5 file mtime
#   6 what we wrote  7 the pre-apply copy ("" removes it)
# rc: 0 restored, 4 removed, 2 preserved, 3 gone, 1 failed (recovery recorded).
_bound_rollback() {
  local dir=$1 want=$2 base=$3 file_id=$4 fstamp=$5 owned=$6 pre=$7
  (
    local slot taken id stage stage_id
    cd -- "$dir" 2>/dev/null || exit 1
    [ -n "$want" ] && [ "$(_path_id .)" = "$want" ] || exit 2
    [ "$(_path_id "$dir")" = "$want" ] || exit 2
    # An unlinked directory cannot receive names any more: the target went with
    # the directory it was in (omarchy-theme-set's replacement), so there is
    # nothing here to revert.
    [ "$(stat -c '%h' -- . 2>/dev/null)" = "0" ] && exit 3
    [ -L "./$base" ] && exit 2
    [ -e "./$base" ] || exit 3
    [ -f "./$base" ] || exit 2
    # Pre-flight only, to leave an obviously foreign file undisturbed: the
    # authoritative test is the one on the bytes taken below, which cannot be
    # stale.
    [ -n "$file_id" ] && [ "$(_path_id "./$base")" = "$file_id" ] || exit 2
    [ -n "$owned" ] && _files_equal "./$base" "$owned" || exit 2

    if ! slot=$(_take "$base"); then
      # Nothing taken: say why. The directory this subshell is bound to may
      # have been unlinked (its target went with it) or replaced at the path.
      [ "$(stat -c '%h' -- . 2>/dev/null)" = "0" ] && exit 3
      [ "$(_path_id "$dir")" = "$want" ] || exit 2
      exit 1
    fi
    taken="$slot/live"
    if _is_owned_taken "$taken" "$file_id" "$fstamp" "$owned"; then
      # Ours: the revision taken is the one this apply wrote, with no open writer.
      if [ -z "$pre" ]; then
        rm -f -- "$taken" && rmdir -- "$slot" 2>/dev/null
        exit 4
      else
        stage="$slot/restore"
        stage_id=""
        if cp -p -- "$pre" "$stage" 2>/dev/null; then
          stage_id=$(_path_id "$stage")
          if _is_owned_taken "$taken" "$file_id" "$fstamp" "$owned"; then
            # -T keeps $stage from landing inside a concurrently recreated dir.
            if mv -n -T -- "$stage" "./$base" 2>/dev/null && [ "$(_path_id "./$base")" = "$stage_id" ]; then
              if _is_owned_taken "$taken" "$file_id" "$fstamp" "$owned"; then
                rm -f -- "$taken"
                rmdir -- "$slot" 2>/dev/null
                exit 0
              fi
              echo "icon-theme: concurrent open write on $dir/$base; newer revision is kept at $taken" >&2
              exit 1
            fi
          else
            # A writer modified or opened $taken during cp; preserve it.
            rm -f -- "$stage" 2>/dev/null
            if _give_back "$taken" "$base"; then
              rmdir -- "$slot" 2>/dev/null
              exit 2
            fi
            echo "icon-theme: a newer write holds $dir/$base; the revision this apply displaced is kept at $taken" >&2
            exit 1
          fi
        fi
        # Restore failed ($pre backup must be retained): return $taken if path is
        # still free so it is not left missing, but always exit 1 (never 2).
        rm -f -- "$stage" 2>/dev/null
        if _give_back "$taken" "$base"; then
          rmdir -- "$slot" 2>/dev/null
          exit 1
        fi
        echo "icon-theme: a newer write holds $dir/$base; the revision this apply displaced is kept at $taken" >&2
        exit 1
      fi
    fi
    # Not ours, or an open write descriptor holds it: hand it back untouched.
    if _give_back "$taken" "$base"; then
      rmdir -- "$slot" 2>/dev/null
      exit 2
    fi
    # Something even newer holds the path: keep it, and report the revision we
    # are holding rather than deleting it.
    echo "icon-theme: a newer write holds $dir/$base; the revision this apply displaced is kept at $taken" >&2
    exit 1
  )
}

# Remove a directory this apply created, by identity, from inside its parent.
# Same protocol: the directory is taken out first, then judged - a writer that
# added entries to it in between keeps them.
# rc: 0 removed, 2 preserved, 3 already gone, 1 failed.
_bound_rmdir() {
  local parent=$1 want=$2 base=$3
  (
    local slot taken
    cd -- "$parent" 2>/dev/null || exit 1
    [ -L "./$base" ] && exit 2
    [ -d "./$base" ] || exit 3
    [ -n "$want" ] && [ "$(_path_id "./$base")" = "$want" ] || exit 2
    _dir_has_entries "./$base" && exit 2

    if ! slot=$(_take "$base"); then
      [ -d "./$base" ] || exit 3
      exit 1
    fi
    taken="$slot/live"
    if [ -d "$taken" ] && [ ! -L "$taken" ] &&
       { [ -z "$want" ] || [ "$(_path_id "$taken")" = "$want" ]; } &&
       ! _dir_has_entries "$taken"; then
      if rmdir -- "$taken" 2>/dev/null; then
        rmdir -- "$slot" 2>/dev/null
        exit 0
      fi
    fi
    if _give_back "$taken" "$base"; then
      rmdir -- "$slot" 2>/dev/null
      exit 2
    fi
    echo "icon-theme: a newer entry holds $parent/$base; the directory this apply created is kept at $taken" >&2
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
  local tmp=$1 file=$2 pre_bk="" owned_bk="" dir base ids rc did fid pre_rec fstamp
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
    fstamp=$(_file_stamp "$stage") || { rm -f -- "$stage"; exit 1; }
    mv -- "$stage" "./$base" || { rm -f -- "$stage"; exit 1; }
    # A rename keeps the inode; anything else is not the atomic write this
    # promises, so it is a failure and never recorded as an owned file.
    [ "$(_path_id "./$base")" = "$fid" ] || exit 1
    printf '%s|%s|%s|%s\n' "$did" "$fid" "$pre_rec" "$fstamp"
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
    IFS='|' read -r did fid pre_rec fstamp <<<"$ids"
    _APPLY_IDX=$((_APPLY_IDX + 1))
    _APPLY_OWNED_FILES+=("$file")
    _APPLY_PRE_BKS+=("$pre_rec")
    _APPLY_OWNED_COPIES+=("$owned_bk")
    _APPLY_FILE_IDS+=("$fid")
    _APPLY_FILE_STAMPS+=("$fstamp")
    _APPLY_DIR_IDS+=("$did")
  fi
}

_rollback_apply() {
  local i target pre_bk owned_bk file_id file_stamp dir_id dir failed=0 rec_entries=() rc
  for ((i = ${#_APPLY_OWNED_FILES[@]} - 1; i >= 0; i--)); do
    target=${_APPLY_OWNED_FILES[$i]}
    pre_bk=${_APPLY_PRE_BKS[$i]}
    owned_bk=${_APPLY_OWNED_COPIES[$i]}
    file_id=${_APPLY_FILE_IDS[$i]}
    file_stamp=${_APPLY_FILE_STAMPS[$i]}
    dir_id=${_APPLY_DIR_IDS[$i]}
    _bound_rollback "$(dirname -- "$target")" "$dir_id" "$(basename -- "$target")" \
      "$file_id" "$file_stamp" "$owned_bk" "$pre_bk"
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
