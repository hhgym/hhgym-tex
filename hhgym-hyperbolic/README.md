# hhgym-hyperbolic

**Geometrie, in der die Winkelsumme kleiner als 180° ist: Konstruktionen in sechs Modellen.**

In der hyperbolischen Ebene gibt es zu einer Geraden durch einen Punkt viele
Parallelen, und große Dreiecke haben winzige Winkel. Vorstellen kann man sich
das nur in Modellen. hhgym-hyperbolic zeichnet in sechs davon: in den
Kreisscheiben von Poincaré und Klein, in der Halbebene, im Streifen und
räumlich auf Hyperboloid und Halbkugel.

Man konstruiert wie mit Zirkel und Lineal: Punkte festlegen, Geraden ziehen,
Lote fällen, Kreise schlagen, Winkel antragen. Gerechnet wird unabhängig vom
Modell. Darum lässt sich dieselbe Konstruktion ohne Änderung in ein anderes
Modell übertragen, und Längen, Winkel und Flächen bleiben dabei gleich. Die
Befehle heißen wie in hhgym-sphere. So kann man die Geometrie der Kugel und
die hyperbolische Geometrie nebeneinanderstellen.

Bibliotheken zeichnen Parkettierungen mit eigenen Motiven, Isometrien mit
ihren Bahnen, den Vergleich mehrerer Modelle, fertige Szenen für den
Unterricht und Arbeitsblätter.

## Dokumentation

- Deutsch: [hhgym-hyperbolic-doc-de.pdf](hhgym-hyperbolic-doc-de.pdf)
- English: [hhgym-hyperbolic-doc-en.pdf](hhgym-hyperbolic-doc-en.pdf)

## Laden

```latex
\usepackage{hhgym-hyperbolic}
\usepackage[tilings,isometries]{hhgym-hyperbolic}   % oder gleich mit Bibliotheken
\hhgymuselibrary{hyperbolic}{worksheet}   % oder später in der Präambel
```

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`. Ergebnisse
werden zwischengespeichert; danach reicht auch `pdflatex` ohne
`-shell-escape`.

## Bibliotheken

| Bibliothek | Inhalt |
|---|---|
| `tilings` | Dreiecksgruppen, eigene Motive, verformte Kacheln |
| `isometries` | benannte Isometrien, Bahnen, Fixkurven |
| `compare` | eine Konstruktion in mehreren Modellen |
| `scenes` | Winkelsumme, Parallelen und weitere fertige Szenen |
| `worksheet` | Leere Modelle, Netze, Lösungen |

## Benötigt

| Paket | wofür |
|---|---|
| [hhgym-base](../hhgym-base/) | gemeinsame Basis der Sammlung, wird selbst geladen |
| [hhgym-cas](../hhgym-cas/) | Rechenmodule der Sammlung, wird selbst geladen |
| TikZ | zeichnet alles |
| animate | nur für Animationen |

## Herkunft und Lizenz

Die Idee der Parkettierungen `\hypTiling` stammt aus pst-hypertiling. Alles
andere ist eine Neuentwicklung; PSTricks-Code wurde nicht verwendet.

Idee und Entwicklung: Marcel Pietschmann und Peter Kreißig,
Heinrich-Hertz-Gymnasium Berlin. Programm und Dokumentation sind mit Hilfe von
[Claude](https://claude.ai) entstanden, dem KI-Assistenten von Anthropic.
Lizenz: LPPL 1.3c oder später.
