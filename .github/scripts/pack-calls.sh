#!/usr/bin/env bash
# Packt die Aufzeichnungen aus _rec/rec-<paket>/ nach tests/replay/calls/<paket>/ und prueft,
# ob die Wiederholung ohne LaTeX dasselbe ergibt wie der LaTeX-Lauf.
# Bericht: tests/replay/calls/PRUEFUNG.txt
set -uo pipefail
root="$PWD"; dest="$root/tests/replay/calls"; rep="$dest/PRUEFUNG.txt"; tmp=$(mktemp -d)
rm -rf "$dest"; mkdir -p "$dest"
# Texte vergleichbar machen. Beim Auslesen eines Makros laesst LuaTeX \par weg, zaehlt hinter ~
# eine Nummer mit und setzt Leerzeichen hinter Befehle. Die Reihenfolge der Zeilen haengt bei
# manchen Paketen von pairs() ab und ist deshalb von Lauf zu Lauf verschieden.
norm() { sed -E 's/\\par([^a-zA-Z]|$)/\1/g; s/~[0-9]+/~/g' "$1" | tr -d ' \t' | sort; }
pack() {
  local d="$1" pkg src r doc c w o s t n bad f v
  pkg=$(basename "$d"); pkg=${pkg#rec-}; src="$root/$d/$pkg"; [[ -d "$src" ]] || src="$root/$d"
  for r in "$src"/*.rec; do
    [[ -s "$r" ]] || { echo "$pkg: $(basename "$r") ohne Aufrufe"; continue; }
    doc=$(basename "$r" .rec); mkdir -p "$dest/$pkg"
    texlua tests/replay/pack.lua "$src" "$doc" "$dest/$pkg/$doc.calls" "$tmp/$doc.expected" > /dev/null || echo "$doc: packen gescheitert"
  done
  # Dateien, die die Dokumentation selbst schreibt und die Rechnung liest
  find "$src" -type f ! -name '*.rec' ! -name '*.lua' ! -name '*.tex' ! -name '*.tkz' ! -name '*.hhlc' ! -name '*.wav' ! -name '*.atfi' -size -200k \
    | while read -r f; do mkdir -p "$dest/$pkg/files"; cp "$f" "$dest/$pkg/files/"; done
  for c in "$dest/$pkg"/*.calls; do
    [[ -f "$c" ]] || continue
    doc=$(basename "$c" .calls); w=$(mktemp -d); o="$w/out"; mkdir -p "$o" "$w/run"
    cp -r "$root/$pkg/." "$w/run/"; [[ -d "$dest/$pkg/files" ]] && cp -r "$dest/$pkg/files/." "$w/run/"
    s=$(date +%s)
    (cd "$w/run" && texlua "$root/tests/replay/replay.lua" "$root" "$c" "$o" 2> "$w/err")
    t=$(($(date +%s) - s))
    bad=0; n=0
    for f in "$o"/*.tex; do
      [[ -f "$f" ]] || continue
      n=$((n+1)); cmp -s <(sed "s#$o/##g" "$f" | sort) <(sort "$src/$(basename "$f")") || { bad=$((bad+1)); echo "  Datei $(basename "$f") verschieden"; }
    done
    diff <(norm "$o/values.txt") <(norm "$tmp/$doc.expected") | grep '^[<>]' > "$w/diff"
    v=$(grep -c '^<' "$w/diff")
    sed 's/^</  wiederholt:/; s/^>/  LaTeX:     /' "$w/diff" | cut -c1-200 | head -8
    grep -vi "warnung" "$w/err" | head -c 600
    echo "$doc: $n Dateien, $bad verschieden; $(wc -l < "$o/values.txt") Zeilen Text, $v verschieden; $(grep -c 'Aufruf.*: ' "$w/err") Fehler; ${t}s; $(stat -c %s "$c") Byte"
    rm -rf "$w"
  done
}
for d in _rec/rec-*/; do
  while (( $(jobs -rp | wc -l) >= ${JOBS:-$(nproc)} )); do wait -n; done
  pack "$d" > "$tmp/$(basename "$d").bericht" 2>&1 &
done
wait
cat "$tmp"/*.bericht > "$rep"
cat "$rep"
