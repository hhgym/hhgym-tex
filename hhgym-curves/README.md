# hhgym-curves 0.1

Ebene Kurven und Raumkurven mit TikZ. Eigenständige Neuentwicklung; einzelne
Themen kennt man aus pst-plot, pst-func, pst-bezier und ähnlichen Paketen.

- Kurven angeben: explizit, parametrisch, polar, implizit, komplex, als Strecke
  oder aus dem Katalog (45 ebene, 8 räumliche Kurven, `\curveCatalog`); eigene
  Namen mit `\curvedef`, zeichnen mit `\drawcurve` (auch Färbung nach Krümmung).
- Abgeleitete Kurven: Evolute, Evolvente, Parallel-, Fußpunkt- und
  Radialkurve, Inversion, Konchoide, Kaustik (Spiegelung und Brechung),
  Hüllkurve einer Schar.
- Geometrie am Punkt: `\curvePoint`, `\curveDots`, `\curveTangent`,
  `\curveNormal`, `\curveOsculating`, `\curveComb`, `\curveSpecial` (Scheitel,
  Wendepunkte, Spitzen, …), `\curveIntersections`, `\curvePedal`,
  `\curveUnwind`, `\curveRays`, `\curveStrings`.
- Scharen: `\drawfamily`, `\drawlevels`, `\drawtrajectories`.
- Werte: `\curveValue`, `\curveRawValue`, `\curveStore` (Länge, Fläche,
  Krümmung, …).

| Bibliothek | Inhalt |
|---|---|
| `roulettes` | `\drawroulette`: Kurven rollen auf Geraden und Kurven |
| `linkages` | `\drawlinkage`: Gelenkgetriebe und ihre Koppelkurven |
| `bezier` | `\bezierConstruction` (de Casteljau), `\bezierPolygon`, `\bezierSplit`, `\bezierElevate`, `\bezierHodograph`, `\bezierBasis` |
| `space` | Umgebung `spacecurvescene`; `\curveFrame`, `\curvePlane`, `\curveProjection`, `\curveSurface`, `\curveTube`, `\curveAxes` |

```latex
\usepackage[roulettes,space]{hhgym-curves}  % oder \usetikzcurveslibrary{…}
```

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`. Jede Figur
wird in `\jobname-cv<n>.tex` zwischengespeichert; danach reicht auch
`pdflatex` ohne `-shell-escape`. Braucht `hhgym-base`.

Doku: `hhgym-curves-doc-de.pdf` (deutsch) und `hhgym-curves-doc-en.pdf`
(englisch) mit gemeinsamem Inhalt in `hhgym-curves-doc-body.tex`.

Lizenz: LPPL 1.3c oder später.
