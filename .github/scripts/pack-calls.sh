#!/usr/bin/env bash
# Packt die Aufzeichnungen aus _rec/rec-<paket>/ nach tests/replay/calls/<paket>/ und prueft,
# ob die Wiederholung ohne LaTeX dasselbe ergibt wie der LaTeX-Lauf.
# Bericht: tests/replay/calls/PRUEFUNG.txt
set -uo pipefail
root="$PWD"; dest="$root/tests/replay/calls"; rep="$dest/PRUEFUNG.txt"
rm -rf "$dest"; mkdir -p "$dest"
lua() { texlua "$@"; }
: > "$rep"
for d in _rec/rec-*/; do
  pkg=$(basename "$d"); pkg=${pkg#rec-}; src="$root/$d/$pkg"; [[ -d "$src" ]] || src="$root/$d"
  for r in "$src"/*.rec; do
    [[ -s "$r" ]] || { echo "$pkg: $(basename "$r") ohne Aufrufe" >> "$rep"; continue; }
    doc=$(basename "$r" .rec); mkdir -p "$dest/$pkg"
    lua tests/replay/pack.lua "$src" "$doc" "$dest/$pkg/$doc.calls" "/tmp/$doc.expected" || { echo "$doc: packen gescheitert" >> "$rep"; continue; }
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
      n=$((n+1)); cmp -s <(sed "s#$o/##g" "$f" | sort) <(sort "$src/$(basename "$f")") || { bad=$((bad+1)); [[ $bad -le 3 ]] && diff <(sed "s#$o/##g" "$f") "$src/$(basename "$f")" | cut -c1-200 | head -4 >> "$rep"; }
    done
    # LaTeX setzt beim Auslesen Leerzeichen hinter Befehle: ohne Leerzeichen vergleichen
    norm() { tr -d ' \t' < "$1"; }
    v=$(diff <(norm "$o/values.txt") <(norm "/tmp/$doc.expected") | grep -c '^<')
    paste -d $'\001' <(norm "$o/values.txt") <(norm "/tmp/$doc.expected") | awk -F $'\001' '$1 != $2 { i = 1; while (substr($1, i, 1) == substr($2, i, 1)) i++
      printf "  %s | wiederholt: %s | LaTeX: %s\n", substr($1, 1, 40), substr($1, i > 15 ? i - 15 : 1, 45), substr($2, i > 15 ? i - 15 : 1, 45) }' | head -12 >> "$rep"
    grep -vi "warnung" "$w/err" | head -c 600 >> "$rep"
    echo "$doc: $n Dateien, $bad verschieden; $(wc -l < "$o/values.txt") Texte, $v verschieden; $(grep -c 'Aufruf.*: ' "$w/err") Fehler; ${t}s; $(stat -c %s "$c") Byte" >> "$rep"
    rm -rf "$w"
  done
done
cat "$rep"
