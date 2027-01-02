# hhgym-stochastics

**Ein Zufallsexperiment angeben und daraus Baum, Tafel, Diagramm und Rechnung erhalten.**

In der Stochastik gibt es für dieselbe Situation viele Bilder: Baumdiagramm,
umgekehrter Baum, Vierfeldertafel, Einheitsquadrat. Setzt man sie einzeln,
passen die Zahlen leicht nicht zusammen. In hhgym-stochastics beschreibt man
das Zufallsexperiment einmal, und jede Darstellung entsteht daraus. Fehlende
Wahrscheinlichkeiten ergänzt das Paket mit exakten Brüchen, Widersprüche
meldet es.

Auch der Text rechnet mit. Einzelne Werte, bedingte Wahrscheinlichkeiten und
ganze Rechenwege lassen sich abrufen, etwa die Formel von Bayes mit den Zahlen
der Aufgabe. Ändert man eine Angabe, ändern sich Bilder und Rechnung
gemeinsam.

Die Bibliotheken decken den übrigen Stoff der Schule ab und gehen darüber
hinaus: Verteilungen mit ihren Kenngrößen, Hypothesentests,
Konfidenzintervalle, Münzen, Würfel und Karten, Simulationen, das Auswerten
von Daten, Markow-Ketten und Zufallsprozesse. Dazu kommen Aufgabenblätter mit
Zufallswerten und Animationen.

## Dokumentation

- Deutsch: [hhgym-stochastics-doc-de.pdf](hhgym-stochastics-doc-de.pdf)
- English: [hhgym-stochastics-doc-en.pdf](hhgym-stochastics-doc-en.pdf)

## Laden

```latex
\usepackage{hhgym-stochastics}
\usepackage[distributions,inference]{hhgym-stochastics}   % oder gleich mit Bibliotheken
\hhgymuselibrary{stochastics}{animation}   % oder später in der Präambel
```

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`. Ergebnisse
werden zwischengespeichert; danach reicht auch `pdflatex` ohne
`-shell-escape`.

## Bibliotheken

| Bibliothek | Inhalt |
|---|---|
| `distributions` | 30 Verteilungen, Kenngrößen, Normalnäherung, Tabellen |
| `inference` | Hypothesentests, Prognose- und Konfidenzintervalle |
| `experiments` | Münzen, Würfel, Urnen, Karten, Galtonbrett, Ergebnismengen |
| `combinatorics` | Abzählen im Bild: Urnenmodell, Zählprinzipien, Pascalsches Dreieck, Wege, Fächer, besondere Zahlen |
| `simulation` | Gesetz der großen Zahlen, Monte-Carlo, Ziegenproblem |
| `data` | Kennzahlen, Diagramme, Regression, CSV-Dateien |
| `processes` | Übergangsgraph, Matrix, Grenzverteilung |
| `joint` | gemeinsame Verteilung, Kovarianz, Korrelation |
| `bayes` | Vermutungen nach jeder Beobachtung ändern |
| `fit` | Verteilungen an Daten anpassen und prüfen |
| `compare` | t-, F- und Rangtests |
| `time` | Poisson-Prozess, Warteschlangen, Brownsche Bewegung |
| `worksheet` | Aufgaben mit Zufallswerten und Lösungen |
| `animation` | Bildfolgen und Animationen |

## Benötigt

| Paket | wofür |
|---|---|
| [hhgym-base](../hhgym-base/) | gemeinsame Basis der Sammlung, wird selbst geladen |
| [hhgym-cas](../hhgym-cas/) | Rechenmodule der Sammlung, wird selbst geladen |
| TikZ | zeichnet alles |
| amsmath | Formeln |
| pgfplots | für die Bibliothek `distributions` |
| animate | für die Bibliothek `animation` |

## Rechenmodule

Reines Lua, geladen mit `require("hhgym-stochastics-calc-…")`:

| Datei | Inhalt |
|---|---|
| `hhgym-stochastics-calc-bayes.lua` | Vermutungen mit Beobachtungen schrittweise ändern (Satz von Bayes), konjugierte Beta-, Gamma- und Normalverteilung |
| `hhgym-stochastics-calc-counting.lua` | Abzählen als Text: Formeln, Zahlen und Rechenwege für Auswahlen, Wörter, Stellen mit Bedingungen, Sitzordnungen, Wege und Pokerblätter |
| `hhgym-stochastics-calc-joint.lua` | zwei Zufallsgrößen: gemeinsame Verteilung mit exakten Brüchen, Ränder, bedingte Verteilungen, Kovarianz, Verteilung von Ausdrücken wie X+Y; zweidimensionale Normalverteilung mit Ereignissen, die durch Geraden begrenzt sind |
| `hhgym-stochastics-calc-probability.lua` | Zufallsexperimente: Wahrscheinlichkeiten aus unvollständigen Angaben, mehrstufige Experimente, Ereignisse wie `r=2` oder `sum>=10`, bedingte Wahrscheinlichkeit, Bäume in beliebiger Reihenfolge |
| `hhgym-stochastics-calc-simulation.lua` | Zufallsversuche: Ziehen aus beliebigen Verteilungen, Irrfahrt, Buffon, Ziegenproblem, Geburtstage, Sammelbilder, Verteilung einer Summe |
| `hhgym-stochastics-calc-timeprocess.lua` | Poisson-Prozess, Warteschlangen mit mehreren Schaltern und begrenzten Plätzen, Brownsche Bewegung: Kennzahlen, Wahrscheinlichkeiten, Simulation |

## Herkunft und Lizenz

Neuentwicklung. Anregungen kamen unter anderem von tkz-bernoulli, mptrees,
pst-func, pst-poker, JeuxCartes, luastats und statistics; ihr Code wurde nicht
übernommen.

Idee und Entwicklung: Marcel Pietschmann und Peter Kreißig,
Heinrich-Hertz-Gymnasium Berlin. Programm und Dokumentation sind mit Hilfe von
[Claude](https://claude.ai) entstanden, dem KI-Assistenten von Anthropic.
Lizenz: LPPL 1.3c oder später.
