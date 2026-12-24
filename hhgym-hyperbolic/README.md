# hhgym-hyperbolic 0.2

Hyperbolische Geometrie mit TikZ, Gegenstück zu hhgym-sphere (gleiche
`\geo...`-Befehle, Umgebung `hyperbolicscene`).

- Modelle: Poincaré-Scheibe (`poincare`), Klein-Scheibe (`klein`), Halbebene
  (`halfplane`), Streifen (`band`), räumlich Hyperboloid (`hyperboloid`) und
  Halbkugel (`hemisphere`) mit berechneter Verdeckung, Modellebenen und
  Projektionsstrahlen; Umrechnung mit `\geoCoordinates`.
- Konstruktionen: Punkte und Fernpunkte, Geraden, Strecken, Strahlen, Kreise,
  Horozyklen, Abstandslinien, Lote, gemeinsames Lot, Pol und Polare,
  Halbierende, besondere Punkte des Dreiecks, Schnittpunkte, freie Kurven,
  Winkel, Vielecke, automatische Beschriftung.
- Messen (Länge, Winkel, Defekt, Fläche) und Dreiecke auflösen
  (`\hypSolveTriangle`).
- Regelmäßige Parkettierungen {p,q} (`\geoTiling`, Idee aus pst-hypertiling),
  auch mit eigenem Motiv; Animation oder Filmstreifen mit `\hypAnimate`.

| Bibliothek | Inhalt |
|---|---|
| `tilings` | `\geoTriangleTiling` (Dreiecksgruppen p, q, r, auch unendlich), `\geoShapeTiling` (verformte Kacheln), eigene Motive |
| `isometries` | `\geoIsometry`, `\geoApply`, `\geoTransform`, `\geoOrbit`, `\geoFlow`, `\geoFixed`, `\geoMirrors`, `\geoIsometryData` |
| `compare` | `\hypCompare` (Modelle nebeneinander), `\hypLift` (Schale und Modellebenen) |
| `scenes` | `\hypAngleSum`, `\hypParallels`, `\hypQuadrilateral`, `\hypPythagoras`, `\hypCircles` |
| `worksheet` | `\hypBlankModels`, `\hypTriangleTask`; Lösungen mit `\hhgymset{solutions}` |

```latex
\usepackage[tilings,isometries]{hhgym-hyperbolic}  % oder \usetikzhyperboliclibrary{…}
```

Übersetzen: `lualatex` oder `pdflatex -shell-escape` (Ergebnisse werden in
`\jobname-hyp<n>.tex` zwischengespeichert). Voraussetzung: TikZ und hhgym-base;
`\hypAnimate` als Animation braucht das Paket animate.

Dokumentation: `hhgym-hyperbolic-doc-de.pdf` und `hhgym-hyperbolic-doc-en.pdf`.
Entwickelt mit Hilfe von Claude (Anthropic). Lizenz: LPPL 1.3c oder später.
