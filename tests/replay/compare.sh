#!/usr/bin/env bash
# Vergleicht die Rechenausgaben zweier Staende, ohne LaTeX: alle Lua-Aufrufe der
# Dokumentationen (tests/replay/calls) laufen mit beiden Staenden.
# Aufruf aus der Wurzel des Repositorys:
#   tests/replay/compare.sh <alter Stand> [Paket ..]      z. B. compare.sh origin/main hhgym-complex
# Neu ist immer der Arbeitsordner. Umgebung: LUA (texlua oder lua5.3), JOBS.
# Ergebnis 0: alles gleich oder nur in der letzten Stelle anders.
set -uo pipefail
base="${1:?alter Stand fehlt}"; shift
root="$(git rev-parse --show-toplevel)"
LUA="${LUA:-$(command -v texlua || command -v lua5.3)}"
JOBS="${JOBS:-$(nproc)}"
work="$(mktemp -d)"
trap 'git -C "$root" worktree remove --force "$work/alt" 2>/dev/null; rm -rf "$work"' EXIT
git -C "$root" worktree add -q --detach "$work/alt" "$base" || exit 2
[[ $# -gt 0 ]] || set -- $(cd "$root/tests/replay/calls" && ls -d */ | tr -d /)
one() { # $1 .calls
  local c="$1" doc pkg w side src
  doc=$(basename "$c" .calls); pkg=$(basename "$(dirname "$c")"); w="$work/$doc"
  for side in alt neu; do
    src="$root"; [[ $side == alt ]] && src="$work/alt"
    mkdir -p "$w/$side/run" "$w/$side/out"
    cp -r "$src/$pkg/." "$w/$side/run/"; rm -f "$w/$side/run/"*.pdf
    [[ -d "$(dirname "$c")/files" ]] && cp -r "$(dirname "$c")/files/." "$w/$side/run/"
    (cd "$w/$side/run" && "$LUA" "$root/tests/replay/replay.lua" "$src" "$c" "$w/$side/out" 2> "$w/$side/err")
  done
  "$LUA" "$root/tests/replay/diff.lua" "$w/alt/out" "$w/neu/out" "$doc" > "$w/bericht"; local s=$?
  # Fehler, die es vorher nicht gab
  local e; e=$(grep -c ' Aufruf [0-9]*: ' "$w/neu/err"); local a; a=$(grep -c ' Aufruf [0-9]*: ' "$w/alt/err")
  [[ $e -gt $a ]] && { grep ' Aufruf [0-9]*: ' "$w/neu/err" | head -3 | cut -c1-300 >> "$w/bericht"; s=1; }
  cat "$w/bericht"; rm -rf "$w"; return $s
}
export -f one; export root work LUA
for p in "$@"; do ls "$root/tests/replay/calls/$p"/*.calls 2>/dev/null; done \
  | xargs -P "$JOBS" -I{} bash -c 'one "$1"' _ {}
