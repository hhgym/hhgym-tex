#!/usr/bin/env bash
# Bestimmt, welche Paketordner ihre Dokumentation neu bauen muessen.
# Aufruf: plan-docs.sh all            -> alle Pakete mit Doku
#         (ebenso, wenn sich etwas unter .github/ geaendert hat)
#         plan-docs.sh <alt> <neu>     -> nur geaenderte Pakete und solche,
#                                         die ein geaendertes Paket laden
# Ausgabe: JSON-Liste der Ordner, z. B. ["tikz-sphere","tikz-eqhz"]
set -euo pipefail

# alle Ordner mit mindestens einer Doku <paket>-doc-<sprache>.tex
mapfile -t withdoc < <(ls -d */ | tr -d / | while read -r d; do
  compgen -G "$d/$d-doc-[a-z][a-z].tex" >/dev/null && echo "$d"; done)

# Aenderung am Bauprozess selbst -> alles neu bauen
if [[ "${1:-all}" == all || -z "${2:-}" || "$1" =~ ^0+$ ]] \
   || [[ -n "$(git diff --name-only "$1" "$2" -- .github/ 2>/dev/null)" ]]; then
  build=("${withdoc[@]}")
else
  # geaenderte Quelldateien (keine PDFs, keine READMEs)
  mapfile -t changed < <(git diff --name-only "$1" "$2" -- '*.tex' '*.sty' '*.lua' '*.cls' \
    | grep / | cut -d/ -f1 | sort -u)
  # transitiv: Pakete, die ein geaendertes Paket per \usepackage/\RequirePackage laden
  declare -A mark=()
  for c in "${changed[@]}"; do mark[$c]=1; done
  grew=1
  while (( grew )); do
    grew=0
    for p in $(ls -d */ | tr -d /); do
      [[ -n "${mark[$p]:-}" ]] && continue
      for c in "${!mark[@]}"; do
        if grep -qE "\\\\(usepackage|RequirePackage)(\\[[^]]*\\])?\\{[^}]*\\b$c\\b" \
             "$p"/*.tex "$p"/*.sty 2>/dev/null; then
          mark[$p]=1; grew=1; break
        fi
      done
    done
  done
  build=()
  for d in "${withdoc[@]}"; do [[ -n "${mark[$d]:-}" ]] && build+=("$d"); done
fi

printf '%s\n' "${build[@]}" | jq -R . | jq -cs 'map(select(length>0))'
