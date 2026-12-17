#!/usr/bin/env bash
# Baut alle Dokumentationen <paket>-doc-<sprache>.tex eines Paketordners mit LuaLaTeX.
# Aufruf aus der Wurzel des Repositorys: build-docs.sh <paketordner>
# Scheitert eine Doku, wird ihr PDF geloescht (damit kein halbes PDF committet wird)
# und das Ende von Log und latexmk-Ausgabe als Annotation gemeldet.
# luadraw schreibt seine Bilder (_luadraw/*.tkz) im selben Lauf, der sie
# einbindet, teils bei jedem Lauf neu; latexmk soll deshalb ihretwegen nicht
# erneut uebersetzen (sonst wird die Doku nie stabil).
set -uo pipefail
pkg="$1"
root="$(pwd)"
export TEXINPUTS="$root//:" LUAINPUTS="$root//:"
# reproduzierbare PDFs: SOURCE_DATE_EPOCH setzt der Workflow (Zeit des Commits)
export SOURCE_DATE_EPOCH="${SOURCE_DATE_EPOCH:-$(date +%s)}" FORCE_SOURCE_DATE=1
cd "$pkg"
annotate() { # $1 Datei, $2 Titel, stdin Text
  local msg
  msg=$(head -c 3500 | sed 's/%/%25/g; s/\r//g' | awk '{printf "%s%%0A", $0}')
  [[ -n "$msg" ]] && echo "::error file=$pkg/$1,title=$2::$msg"
  return 0
}
status=0
for tex in "$pkg"-doc-[a-z][a-z].tex; do
  base="${tex%.tex}"
  echo "::group::$pkg/$tex"
  if latexmk -lualatex -interaction=nonstopmode -halt-on-error -file-line-error \
       -e '$max_repeat=8' -e '$hash_calc_ignore_pattern{"tkz"} = ".";' "$tex" 2>&1 | tee "$base.latexmk.txt"; then
    echo "::endgroup::"
    continue
  fi
  echo "::endgroup::"
  status=1
  rm -f "$base.pdf"
  echo "::error file=$pkg/$tex::Dokumentation $tex liess sich nicht uebersetzen"
  [[ -f "$base.log" ]] && grep -m3 -A8 -E '^(! |[^ ]*:[0-9]+: )' "$base.log" | annotate "$tex" "LaTeX-Fehler"
  tail -n 25 "$base.latexmk.txt" | annotate "$tex" "latexmk (Ende der Ausgabe)"
done
exit $status
