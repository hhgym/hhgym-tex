# hhgym-lux

**Strahlen- und Wellenoptik, bei der jeder Strahl wirklich gebrochen wird.**

hhgym-lux ist eine optische Bank auf dem Papier. Man stellt Linsen, Spiegel,
Prismen und andere Körper auf und schickt Licht hindurch. Den Weg der Strahlen
muss niemand ausrechnen: Brechung, Totalreflexion, Farbzerlegung und
Abbildungsfehler folgen aus dem Brechungsgesetz und den Daten echter Gläser.

Für die Schule zeichnet ein Befehl die Bildkonstruktion mit Parallel-,
Mittelpunkt- und Brennpunktstrahl, auch durch mehrere Linsen und mit
virtuellen Bildern. Brennweite, Bildweite, Abbildungsmaßstab und Winkel stehen
als Zahlen bereit. Damit lassen sich Aufgaben und Lösungen schreiben, die zum
Bild passen.

Bibliotheken führen vom Mikroskop und Fernrohr über Regenbogen und Halos bis
zu Interferenz, Holografie, Polarisation und Laser. Dazu kommen Symbole für
Versuchsaufbauten, die sich selbst ausrichten, und Arbeitsblätter mit
Rechenweg. Spektren teilt sich das Paket mit hhgym-astro, Wellen mit
hhgym-waves.

## Dokumentation

- Deutsch: [hhgym-lux-doc-de.pdf](hhgym-lux-doc-de.pdf)
- English: [hhgym-lux-doc-en.pdf](hhgym-lux-doc-en.pdf)

## Laden

```latex
\usepackage{hhgym-lux}
\usepackage[instruments,objectives]{hhgym-lux}   % oder gleich mit Bibliotheken
\usetikzluxlibrary{animation}   % oder später in der Präambel
```

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`. Ergebnisse
werden zwischengespeichert; danach reicht auch `pdflatex` ohne
`-shell-escape`.

## Bibliotheken

| Bibliothek | Inhalt |
|---|---|
| `instruments` | Lupe, Mikroskop, Fernrohre, Auge, Kamera, Projektor, Lichtleiter |
| `objectives` | Objektive aus mehreren Linsen, Punktbild, Schärfentiefe |
| `phenomena` | Regenbogen, Luftspiegelung, Abbildungsfehler, Schatten |
| `atmosphere` | Halos, Glorie, Streuung, Abendrot |
| `waves` | Doppelspalt, Gitter, dünne Schichten, Interferometer |
| `fourier` | Abbe-Theorie, Raumfilter, Hologramme, Zonenplatte |
| `polarization` | Polarisatoren, Brewster-Winkel, Doppelbrechung |
| `color` | Farbe aus Spektren, Normfarbtafel, Farbmischung |
| `astro` | Spektren aus hhgym-astro, Spektrograph, Sternbild |
| `laser` | Gauß-Bündel, Resonator, Stabilität, Niveaus |
| `setup` | Symbole für Geräte, die sich selbst ausrichten |
| `worksheet` | Aufgaben mit Zufallswerten und Rechenweg |
| `animation` | Filmstreifen und Animationen |

## Benötigt

| Paket | wofür |
|---|---|
| [hhgym-base](../hhgym-base/) | gemeinsame Basis der Sammlung, wird selbst geladen |
| [hhgym-cas](../hhgym-cas/) | Rechenmodule der Sammlung, wird selbst geladen |
| TikZ | zeichnet alles |
| amsmath, graphicx | für einige Bibliotheken |
| animate | für die Bibliothek `animation` |
| [hhgym-astro](../hhgym-astro/) | nur für die Bibliothek `astro` |

## Herkunft und Lizenz

Neuentwicklung. Anregungen kamen von pst-optic, pst-optexp, pst-lens,
tikz-optics und optikz; ihr Code wurde nicht übernommen.

Idee und Entwicklung: Marcel Pietschmann und Peter Kreißig,
Heinrich-Hertz-Gymnasium Berlin. Programm und Dokumentation sind mit Hilfe von
[Claude](https://claude.ai) entstanden, dem KI-Assistenten von Anthropic.
Lizenz: LPPL 1.3c oder später.
