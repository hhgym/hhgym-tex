#!/usr/bin/env bash
# Vergleicht die Ausgaben von Paketen, deren Rechnung LaTeX braucht (hhgym-euclid,
# hhgym-solids, hhgym-descriptive): baut die Dokumentation mit altem und neuem Stand
# und vergleicht alle von den Paketen geschriebenen Dateien.
# Aufruf aus der Wurzel des Repositorys: compare-tex.sh <alter Stand> <paketordner>
set -uo pipefail
status=0; base="$1"; pkg="$2"; root="$PWD"; work=$(mktemp -d)
git worktree add -q --detach "$work/alt" "$base" || exit 2
git worktree add -q --detach "$work/neu" HEAD || exit 2
# gleicher Text der Dokumentation auf beiden Seiten, verglichen werden nur die Pakete
cp "$work/neu/$pkg"/*-doc-*.tex "$work/alt/$pkg/"
export SOURCE_DATE_EPOCH=1700000000
for s in alt neu; do
  (cd "$work/$s" && "$root/.github/scripts/build-docs.sh" "$pkg" > "$work/$s.log" 2>&1; echo $? > "$work/$s.status"
   mkdir -p "$work/out/$s" "$work/text/$s"
   # demo-out.tkz zeichnet luadraw selbst, die Reihenfolge der Kanten wechselt von Lauf zu Lauf
   git ls-files -o "$pkg" | grep -E '\.(tex|tkz|lua|csv)$' | grep -v '/demo-out\.tkz$' | while IFS= read -r f; do cp "$f" "$work/out/$s/$(basename "$f")"; done
   # Werte im Text (z. B. \euclidValue) stehen nur im PDF
   for p in "$pkg"/*-doc-??.pdf; do pdftotext -layout "$p" "$work/text/$s/$(basename "$p" .pdf).txt" 2>/dev/null; done) &
done
wait
for s in alt neu; do [[ $(cat "$work/$s.status") == 0 ]] || { echo "::error::$pkg laesst sich mit Stand $s nicht bauen"; tail -40 "$work/$s.log"; exit 1; }; done
echo "$(ls "$work/out/alt" | wc -l) Dateien im alten, $(ls "$work/out/neu" | wc -l) im neuen Stand"
texlua tests/replay/diff.lua "$work/out/alt" "$work/out/neu" "$pkg" 10 || status=1
# Die Dokumentation von hhgym-solids ist auf einigen Seiten von Lauf zu Lauf verschieden,
# auch bei gleichem Code: Ihr PDF-Text ist deshalb nur ein Hinweis.
texlua tests/replay/diff.lua "$work/text/alt" "$work/text/neu" "$pkg (PDF-Text)" 10 || {
  if [[ $pkg == hhgym-solids ]]; then echo "Hinweis: nur der PDF-Text weicht ab, bitte ansehen."; else status=1; fi; }
exit $status
