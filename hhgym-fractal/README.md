# hhgym-fractal

**Fraktale vom Sierpinski-Dreieck bis zur Mandelbrot-Menge, samt ihren Kennzahlen.**

Fraktale entstehen aus einfachen Regeln, die man immer wieder anwendet.
hhgym-fractal macht diese Regeln sichtbar. Ein Befehl genügt für Koch-Kurve,
Sierpinski-Dreieck, Farn oder Pythagoras-Baum, und mit der Option `depth`
sieht man jede Stufe einzeln. Eigene Ersetzungsregeln, Abbildungen und Formeln
sind genauso möglich wie die bekannten Beispiele.

Mandelbrot- und Julia-Mengen rechnet das Paket Bildpunkt für Bildpunkt aus und
legt sie als Bild ab, das in jede TikZ-Zeichnung passt. Bahnen einzelner
Punkte, Spinnwebdiagramm und Feigenbaum-Diagramm zeigen, wie aus einer
schlichten Iteration Chaos entsteht.

Zu den meisten Figuren liefert das Paket Zahlen: fraktale Dimension, Längen,
Flächen, Zahl der Teile. Damit lassen sich Aufgaben stellen und Lösungen
prüfen. Bibliotheken ergänzen Zoomfolgen, räumliche Fraktale,
Kreisspiegelungen, Box-Counting und Arbeitsblätter.

## Dokumentation

- Deutsch: [hhgym-fractal-doc-de.pdf](hhgym-fractal-doc-de.pdf)
- English: [hhgym-fractal-doc-en.pdf](hhgym-fractal-doc-en.pdf)

## Laden

```latex
\usepackage{hhgym-fractal}
\usepackage[zoom,3d]{hhgym-fractal}   % oder gleich mit Bibliotheken
\hhgymuselibrary{fractal}{worksheet}   % oder später in der Präambel
```

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`. Ergebnisse
werden zwischengespeichert; danach reicht auch `pdflatex` ohne
`-shell-escape`.

## Bibliotheken

| Bibliothek | Inhalt |
|---|---|
| `zoom` | Zoomfolgen, Julia-Menge zu einem Punkt, Animation |
| `3d` | Menger-Schwamm, Sierpinski-Tetraeder und mehr |
| `kleinian` | Spiegelungen, Grenzmengen, Dreiecksgruppen |
| `dimension` | Dimension auszählen, Ausgleichsgerade |
| `worksheet` | Iterationsschritte, Längen und Flächen mit Lösung |

## Benötigt

| Paket | wofür |
|---|---|
| [hhgym-base](../hhgym-base/) | gemeinsame Basis der Sammlung, wird selbst geladen |
| [hhgym-cas](../hhgym-cas/) | Rechenmodule der Sammlung, wird selbst geladen |
| TikZ | zeichnet alles |
| animate | nur für Animationen |

## Herkunft und Lizenz

pst-fractal von Herbert Voß, Manuel Luque und Jürgen Gilg. Alle Figuren jenes
Pakets gibt es auch hier; sie sind für TikZ neu geschrieben, ohne
PSTricks-Code.

Idee und Entwicklung: Marcel Pietschmann und Peter Kreißig,
Heinrich-Hertz-Gymnasium Berlin. Programm und Dokumentation sind mit Hilfe von
[Claude](https://claude.ai) entstanden, dem KI-Assistenten von Anthropic.
Lizenz: LPPL 1.3c oder später.
