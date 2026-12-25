# hhgym-numerics

**Numerische Verfahren Schritt für Schritt: im Bild, als Tabelle und als Rechenweg.**

hhgym-numerics zeigt, wie numerische Verfahren arbeiten. Man gibt die Funktion,
das Verfahren und den Startwert einmal an. Daraus entstehen ein Bild mit allen
Tangenten oder Intervallen, eine Tabelle der Näherungen und der ausgeschriebene
Rechenweg.

Diese Fassung behandelt Nullstellen: Bisektion, Newton-, Halley- und
Sekantenverfahren, Regula falsi, Illinois und Brent, dazu das Horner-Schema und
alle Nullstellen eines Polynoms zugleich. Ableitungen bestimmt das Paket selbst.
Tabellen und Rechenwege gibt es auch mit Lücken und mit Lösungen in Rot, Bilder
auch schrittweise und für den Schwarzweißdruck.

## Dokumentation

- Deutsch: [hhgym-numerics-doc-de.pdf](hhgym-numerics-doc-de.pdf)
- English: [hhgym-numerics-doc-en.pdf](hhgym-numerics-doc-en.pdf)

## Laden

```latex
\usepackage{hhgym-numerics}

\numMethod{A}{newton, f=x^2-2, start=2, steps=3}
\numPlot[zoom]{A}
\numTable[correct]{A}
\numSteps{A}
```

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`.

## Befehle

| Befehl | Inhalt |
|---|---|
| `\numMethod` | ein Verfahren mit Funktion und Startwerten speichern |
| `\numPlot` | Graph mit Tangenten, Sekanten oder Intervallen, mit Lupe |
| `\numTable` | Näherungen als Tabelle |
| `\numSteps`, `\numFormula` | Rechenweg und Formel |
| `\numValue`, `\numRawValue`, `\numStore` | einzelne Werte |
| `\numCompare`, `\numComparePlot` | Verfahren vergleichen, als Tabelle und als Diagramm |
| `\numSearch` | Startintervalle mit einer Wertetabelle suchen |
| `\numHorner` | Horner-Schema, Nullstellen abspalten |
| `\numRootsPlot`, `\numRootsTable` | alle Nullstellen eines Polynoms zugleich, auch komplexe |
| `\numgap`, `\numsolution`, `\numset` | Lücken, Lösungen, Voreinstellungen |

## Benötigt

| Paket | wofür |
|---|---|
| [hhgym-base](../hhgym-base/) | gemeinsame Basis der Sammlung, wird selbst geladen |
| TikZ | zeichnet alles |
| amsmath | Formeln |

## Herkunft und Lizenz

Neuentwicklung. Fremder Code wurde nicht übernommen.

Idee und Entwicklung: Marcel Pietschmann und Peter Kreißig,
Heinrich-Hertz-Gymnasium Berlin. Programm und Dokumentation sind mit Hilfe von
[Claude](https://claude.ai) entstanden, dem KI-Assistenten von Anthropic.
Lizenz: LPPL 1.3c oder später.
