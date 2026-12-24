# hhgym-spirograph 0.2

Spirograph-Kurven mit TikZ: Ein Zahnrad mit Löchern rollt innen in einem
Zahnkranz (Hypotrochoide), außen an einem Zahnrad (Epitrochoide) oder auf
einer Zahnstange (Trochoide), oder der Kranz rollt um ein festes Rad; der Stift
im gewählten Loch oder auf einem Arm zeichnet die Kurve.

- `\spirograph`: Zahnräder (Trapez- oder Evolventenzähne), Löcher, Stift,
  Hilfskreise, Momentaufnahmen, automatisches Schließen über den ggT, Kopien,
  Regenbogenfarben, Kennzahlen (`\spirographValue`)
- `\trochoid` für beliebige Radien, `\spirogear` für einzelne Zahnräder

| Bibliothek | Inhalt |
|---|---|
| `shapes` | unrunde Kränze und Räder: Rennbahn, Ellipse, Dreieck, Viereck, Vieleck, Gleichdick, Welle |
| `nested` | `\spironested`: Räder in Rädern |
| `rubberband` | `\spirorubberband`: Gummiband zwischen zwei Zahnrädern in 3D |
| `harmonograph` | `\harmonograph`, `\lissajous`: Pendelfiguren mit Dämpfung |
| `sphere` | `\sphericaltrochoid`: Rollkurven auf der Kugel (mit hhgym-sphere) |
| `animation` | `\spirographframes`, `\spirographanimate` (mit animate) |
| `worksheet` | `\spirogcdtable`, `\spiroeuclid`, `\spiropredict`, `\spiromatch`: Aufgaben mit umschaltbarer Lösung |

```latex
\usepackage[shapes,harmonograph]{hhgym-spirograph} % oder \usetikzspirographlibrary{…}
```

Neufassung der Ideen von pst-spirograph und pst-sphericaltrochoid, ohne
PSTricks-Code und -Namen.

Übersetzen: `lualatex` oder `pdflatex -shell-escape`. Jedes Bild wird in
`\jobname-sp<n>.tex` zwischengespeichert; danach reicht auch `pdflatex` ohne
`-shell-escape`. Benötigt TikZ und `hhgym-base`.

Doku: `hhgym-spirograph-doc-de.pdf` (deutsch), `hhgym-spirograph-doc-en.pdf`
(englisch); gemeinsame Teile in `hhgym-spirograph-doc-core/-libs/-math.tex`.

Lizenz: LPPL 1.3c oder später.
