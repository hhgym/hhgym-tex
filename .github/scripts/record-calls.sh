#!/usr/bin/env bash
# Baut die Dokumentationen eines Pakets und schreibt dabei alle Lua-Aufrufe mit.
# Aufruf aus der Wurzel des Repositorys: record-calls.sh <paketordner>
# Ergebnis: _rec/<paket>/ mit den .rec-Dateien, den .lua-Dateien der Rechnungen, ihren
# Ergebnissen (.tex) und weiteren Dateien, die die Dokumentation selbst schreibt (z. B. CSV).
set -uo pipefail
pkg="$1"
sed -i "/^\\\\endinput/d" hhgym-base/hhgym-base.sty
cat tests/replay/record.tex >> hhgym-base/hhgym-base.sty
.github/scripts/build-docs.sh "$pkg"
status=$?
git checkout -q hhgym-base/hhgym-base.sty
mkdir -p "_rec/$pkg"
git ls-files -o "$pkg" | grep -vE '\.(aux|log|out|toc|fls|fdb_latexmk|synctex\.gz|idx|ind|ilg|pdf|png|latexmk\.txt)$' \
  | while IFS= read -r f; do
      mkdir -p "_rec/$(dirname "$f")"
      cp "$f" "_rec/$f"
    done
exit $status
