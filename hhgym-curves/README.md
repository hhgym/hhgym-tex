# hhgym-curves

**Kurven einmal beschreiben und dann zeichnen, untersuchen und weiterverwenden.**

Eine Kurve ist für hhgym-curves mehr als eine Punktfolge. Man beschreibt sie
als Parameterkurve, Polarkurve, Funktionsgraph, implizite Gleichung oder
komplexen Ausdruck, oder man nimmt eine der bekannten Kurven aus dem Katalog.
Mit dem Namen der Kurve zeichnen kurze Befehle dann Tangenten, Normalen und
Krümmungskreise, markieren Scheitel und Wendepunkte und geben Länge, Fläche
und Krümmung als Zahl aus.

Aus einer Kurve entstehen weitere: Evolute und Evolvente, Parallel- und
Fußpunktkurve, Kaustik und Einhüllende einer Schar. Auch diese sind wieder
Kurven, die man benennen, zeichnen und untersuchen kann. So wird sichtbar,
dass die helle Linie in der Kaffeetasse eine Kaustik ist und die rutschende
Leiter eine Astroide einhüllt.

Das Paket gibt glatte Bézierkurven mit wenigen Stützstellen aus. Die Bilder
bleiben klein und lassen sich beliebig vergrößern. Bibliotheken ergänzen
Rollkurven, Gelenkgetriebe, Bézierkurven und Raumkurven.

## Dokumentation

- Deutsch: [hhgym-curves-doc-de.pdf](hhgym-curves-doc-de.pdf)
- English: [hhgym-curves-doc-en.pdf](hhgym-curves-doc-en.pdf)

## Laden

```latex
\usepackage{hhgym-curves}
\usepackage[roulettes,linkages]{hhgym-curves}   % oder gleich mit Bibliotheken
\hhgymuselibrary{curves}{space}   % oder später in der Präambel
```

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`. Ergebnisse
werden zwischengespeichert; danach reicht auch `pdflatex` ohne
`-shell-escape`.

## Bibliotheken

| Bibliothek | Inhalt |
|---|---|
| `roulettes` | Rollkurven beliebiger Kurven |
| `linkages` | Viergelenk, Koppelkurven |
| `bezier` | Bézier- und B-Spline-Kurven, aus [hhgym-numerics](../hhgym-numerics/) |
| `space` | Frenet-Rahmen, Krümmung und Windung, Schläuche |

## Benötigt

| Paket | wofür |
|---|---|
| [hhgym-base](../hhgym-base/) | gemeinsame Basis der Sammlung, wird selbst geladen |
| [hhgym-cas](../hhgym-cas/) | Rechenmodule der Sammlung, wird selbst geladen |
| TikZ | zeichnet alles |
| amsmath | Formeln des Katalogs |
| [hhgym-numerics](../hhgym-numerics/) | nur für die Bibliothek `bezier` |

## Herkunft und Lizenz

Neuentwicklung. Einzelne Themen behandeln auch pst-bezier, pst-plot, pst-func
und pst-knot; ihr Code wurde nicht übernommen.

Idee und Entwicklung: Marcel Pietschmann und Peter Kreißig,
Heinrich-Hertz-Gymnasium Berlin. Programm und Dokumentation sind mit Hilfe von
[Claude](https://claude.ai) entstanden, dem KI-Assistenten von Anthropic.
Lizenz: LPPL 1.3c oder später.
