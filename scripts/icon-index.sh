#!/usr/bin/env bash
# The icon index the dock resolves names through: one "name -> absolute path"
# line per artwork name, theme-first and size-first.
#
#   icon-index.sh <theme-id> [<inherited-theme> ...]
#
# The first argument is the desktop's active icon theme and the rest are the
# themes it inherits from, in lookup order (DockIconTheme.chain). Every theme in
# that chain is searched before any other theme, so an active theme's artwork
# is never replaced by a stranger's; inside a theme the largest artwork wins
# (scalable, then 256x256, 128, 96 ... 16), because `find` lists a theme's
# 16x16 folder first and that is how WhiteSur's dark 16px outline was drawn
# instead of its blue folder. Everything else on disk is the last resort
# (group 99), which keeps a theme that names an icon it does not ship
# resolvable.
#
# `mimetypes` and `mimes` are both indexed: WhiteSur keeps its file-type art
# under mimes/, while most themes use mimetypes/.
#
# Results are cached under $XDG_CACHE_HOME/omadock/ (default ~/.cache/omadock)
# keyed by the theme chain. A hit is served when the cache file is newer than
# every theme/fallback directory the scan would walk — no find/awk on the
# hot path. Set OMADOCK_ICON_INDEX_NO_CACHE=1 to force a rebuild.
#
# shortcut: the key is the theme chain, not XDG_DATA_DIRS; changing that
# variable with the same chain serves the old index until the cache is
# cleared (rare, and only affects icons outside the listed roots).
#
# Prints one path per line, in no particular order: the caller's parser keeps
# the first occurrence of each name.

set -uo pipefail

groups=()
g=0
for theme in "$@"; do
  groups+=("$g:$HOME/.icons/$theme" "$g:$HOME/.local/share/icons/$theme" \
           "$g:/usr/share/icons/$theme" "$g:/usr/local/share/icons/$theme")
  g=$((g + 1))
done
groups+=("99:$HOME/.icons" "99:$HOME/.local/share/icons")
IFS=":"; for d in ${XDG_DATA_DIRS:-/usr/local/share:/usr/share}; do
  groups+=("99:$d/icons")
done; unset IFS

# The directories the freshness check walks. Every theme path above is a child
# of one of these, and artwork sits at most four levels below (theme/size/
# context/file), so these roots at depth 4 cover the whole scan - once each,
# where the per-theme paths would re-walk the same trees.
roots=()
add_root() {
  local have
  for have in "${roots[@]}"; do [ "$have" = "$1" ] && return; done
  roots+=("$1")
}
add_root "$HOME/.icons"
add_root "$HOME/.local/share/icons"
IFS=":"; for d in ${XDG_DATA_DIRS:-/usr/local/share:/usr/share}; do add_root "$d/icons"; done; unset IFS
add_root /usr/share/pixmaps

cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/omadock"
# Theme chain becomes the file key; empty argv still gets a stable name.
theme_key=$(printf '%s' "${*:-fallback}" | tr -c 'A-Za-z0-9._-' '_')
cache_file="$cache_dir/icon-index-${theme_key}.cache"

# A cache is fresh when nothing under any scanned directory is newer than it.
# The walk is metadata-only and bounded: icon artwork lives at
# <theme>/<size>/<context>/<file>, so depth 4 reaches it from the icon roots.
# Testing only the directory's own mtime would miss a package update that
# replaces files inside an existing theme (an install rewrites the size
# directory's contents, not the theme root).
cache_is_fresh() {
  local cache="$1" base
  [ -f "$cache" ] || return 1
  for base in "${roots[@]}"; do
    [ -d "$base" ] || continue
    if [ -n "$(find -L "$base" -maxdepth 4 -newer "$cache" -print -quit 2>/dev/null)" ]; then
      return 1
    fi
  done
  return 0
}

if [ "${OMADOCK_ICON_INDEX_NO_CACHE:-0}" != "1" ] && cache_is_fresh "$cache_file"; then
  cat -- "$cache_file"
  exit 0
fi

build_index() {
  {
    for entry in "${groups[@]}"; do
      group=${entry%%:*}
      base=${entry#*:}
      [ -d "$base" ] || continue
      for ext in svg png; do
        # -L: a theme can share another theme's artwork through a symlinked
        # size directory (WhiteSur-dark/apps/scalable -> ../../WhiteSur/apps/
        # scalable). find(1) does not follow it, so the active dark theme had
        # no scalable app icons, and every name it does not ship at 22/16px
        # resolved from the inherited hicolor/breeze art instead of the
        # artwork it shares.
        find -L "$base" \( -path "*/apps/*" -o -path "*/devices/*" -o -path "*/places/*" \
          -o -path "*/mimetypes/*" -o -path "*/mimes/*" \) -name "*.$ext" 2>/dev/null \
          | while IFS= read -r file; do printf "%s\t%s\n" "$group" "$file"; done
      done
    done
    for ext in svg png; do
      find /usr/share/pixmaps -maxdepth 1 -name "*.$ext" 2>/dev/null \
        | while IFS= read -r file; do printf "99\t%s\n" "$file"; done
    done
  } | awk -F"\t" '
    {
      g = $1 + 0; p = $2
      n = p; sub(/.*\//, "", n); sub(/\.[^.]*$/, "", n)
      if (n == "") next
      rank = 0
      m = split(p, parts, "/")
      for (i = 1; i <= m; i++) {
        tok = parts[i]
        if (tok == "scalable") rank = 100000
        else if (tok == "symbolic") { if (rank < 1) rank = 1 }
        else if (tok ~ /^[0-9]+x[0-9]+/) {
          s = tok; sub(/x.*/, "", s); s = s + 0
          if (tok ~ /@[0-9]+x/) s = s * 2
          if (s > rank) rank = s
        } else if (tok ~ /^[0-9]+$/) {
          s = tok + 0
          if (s > rank) rank = s
        }
      }
      if (p ~ /\.svg$/) rank = rank + 0.5
      if (!(n in bestGroup) || g < bestGroup[n] || (g == bestGroup[n] && rank > bestRank[n])) {
        bestGroup[n] = g; bestRank[n] = rank; path[n] = p
      }
    }
    END { for (n in path) print path[n] }'
}

# Stage through a temp file so a crashed scan never leaves a half-written
# cache that later runs would treat as fresh.
mkdir -p -- "$cache_dir"
tmp_cache=$(mktemp --tmpdir="$cache_dir" "icon-index-${theme_key}.XXXXXX")
# shellcheck disable=SC2064
trap 'rm -f -- "$tmp_cache"' EXIT
build_index >"$tmp_cache"
# Publish atomically, then print (callers still get stdout either way).
if [ "${OMADOCK_ICON_INDEX_NO_CACHE:-0}" != "1" ]; then
  mv -f -- "$tmp_cache" "$cache_file"
  trap - EXIT
  cat -- "$cache_file"
else
  cat -- "$tmp_cache"
fi
