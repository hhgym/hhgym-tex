#!/usr/bin/env bash
# Baut alle Dokumentationen <paket>-doc-<sprache>.tex eines Paketordners mit LuaLaTeX.
# Aufruf aus der Wurzel des Repositorys: build-docs.sh <paketordner>
set -euo pipefail
pkg="$1"
root="$(pwd)"
export TEXINPUTS="$root//:" LUAINPUTS="$root//:"
# reproduzierbare PDFs: SOURCE_DATE_EPOCH setzt der Workflow (Zeit des Commits)
export SOURCE_DATE_EPOCH="${SOURCE_DATE_EPOCH:-$(date +%s)}" FORCE_SOURCE_DATE=1
cd "$pkg"
status=0
for tex in "$pkg"-doc-[a-z][a-z].tex; do
  echo "::group::$pkg/$tex"
  if ! latexmk -lualatex -interaction=nonstopmode -halt-on-error -file-line-error "$tex"; then
    echo "::error file=$pkg/$tex::Dokumentation $tex liess sich nicht uebersetzen"
    status=1
  fi
  echo "::endgroup::"
done
exit $status
