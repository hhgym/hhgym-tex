#!/usr/bin/env bash
# Bestimmt, welche Paketordner ihre Dokumentation neu bauen muessen.
# Aufruf: plan-docs.sh all            -> alle Pakete mit Doku
#         plan-docs.sh <alt> <neu>     -> nur Pakete, in deren Ordner sich
#                                         beim Push eine Quelldatei geaendert hat
# Pakete, die ein geaendertes Paket nur laden (z. B. alles, was hhgym-base
# nutzt), werden NICHT mitgebaut. Steht in einer Commit-Nachricht des Pushs
# "[docs all]", werden alle Dokus gebaut.
# Ausgabe: JSON-Liste der Ordner, z. B. ["hhgym-sphere"]
set -euo pipefail

# alle Ordner mit mindestens einer Doku <paket>-doc-<sprache>.tex
mapfile -t withdoc < <(ls -d */ | tr -d / | while read -r d; do
  compgen -G "$d/$d-doc-[a-z][a-z].tex" >/dev/null && echo "$d"; done)

if [[ "${1:-all}" == all || -z "${2:-}" ]] \
   || git log --format=%B "$1..$2" | grep -qF '[docs all]'; then
  build=("${withdoc[@]}")
else
  # geaenderte Quelldateien (keine PDFs, keine READMEs) -> ihre Ordner
  declare -A mark=()
  while read -r d; do [[ -n "$d" ]] && mark[$d]=1; done < <(
    git diff --name-only "$1" "$2" -- '*.tex' '*.sty' '*.lua' '*.cls' \
      | grep / | cut -d/ -f1 | sort -u)
  build=()
  for d in "${withdoc[@]}"; do [[ -n "${mark[$d]:-}" ]] && build+=("$d"); done
fi

printf '%s\n' "${build[@]}" | jq -R . | jq -cs 'map(select(length>0))'
