# hhgym-conics

**Kegelschnitte in der Ebene und Quadriken im Raum, mit allem, was in der Schule und im Studium dazugehört.**

Eine Ellipse kann man durch ihre Halbachsen beschreiben, durch zwei
Brennpunkte, durch Brennpunkt, Leitlinie und Exzentrizität, durch eine
Gleichung zweiten Grades oder durch fünf Punkte. hhgym-conics versteht alle
diese Angaben, erkennt die Art des Kegelschnitts selbst und zeichnet auf
Wunsch Brennpunkte, Achsen, Asymptoten, Tangenten, Brennstrahlen oder die
Gärtnerkonstruktion dazu.

Im Raum zeichnet das Paket Ellipsoide, Hyperboloide, Kegel, Paraboloide und
Zylinder als schattierte Flächen mit richtiger Verdeckung. Ebene Schnitte
werden berechnet und als Kegelschnitt erkannt. Die Dandelin-Kugeln zeigen,
warum der Schnitt eines Kegels Brennpunkte hat, und zwar räumlich und als
ebenes Schnittbild.

Bibliotheken führen weiter: zu den Sätzen von Pascal und Brianchon, zu
Ellipsenzirkeln, zu Planetenbahnen und Parabolspiegeln, zu Regelflächen und zu
fertigen Arbeitsblättern. Alle berechneten Größen, etwa Exzentrizität oder
Flächeninhalt, lassen sich im Text abfragen. Bild und Rechnung passen dadurch
immer zusammen.

## Dokumentation

- Deutsch: [hhgym-conics-doc-de.pdf](hhgym-conics-doc-de.pdf)
- English: [hhgym-conics-doc-en.pdf](hhgym-conics-doc-en.pdf)

## Laden

```latex
\usepackage{hhgym-conics}
\usepackage[intersections,projective]{hhgym-conics}   % oder gleich mit Bibliotheken
\hhgymuselibrary{conics}{links}   % oder später in der Präambel
```

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`. Ergebnisse
werden zwischengespeichert; danach reicht auch `pdflatex` ohne
`-shell-escape`.

## Bibliotheken

| Bibliothek | Inhalt |
|---|---|
| `intersections` | Kegelschnitt mit Gerade oder Kegelschnitt, Büschel |
| `projective` | Pascal, Brianchon, Pol und Polare, Projektionen |
| `constructions` | Papierfalten, Fadenkonstruktion, Ellipsenzirkel, Leitkreis |
| `physics` | Kepler-Bahnen, Wurfparabeln, Spiegel |
| `quadrics` | Hauptachsen, Tangentialebenen, Schnittkurven |
| `ruled` | Wendelfläche, Möbiusband, Konoide, Abwicklungen |
| `worksheet` | Aufgaben zu Kegelschnitten mit Lösung |
| `links` | Kegelschnitte als Kurven, auf der Kugel, als Planetenbahnen |

## Benötigt

| Paket | wofür |
|---|---|
| [hhgym-base](../hhgym-base/) | gemeinsame Basis der Sammlung, wird selbst geladen |
| [hhgym-cas](../hhgym-cas/) | Rechenmodule der Sammlung, wird selbst geladen |
| [hhgym-astro](../hhgym-astro/) | für die Bibliotheken `links` und `physics` (Bahnen); muss installiert sein, wird nicht geladen |
| TikZ | zeichnet alles |
| animate | nur für Animationen |
| [hhgym-curves](../hhgym-curves/), [hhgym-sphere](../hhgym-sphere/) | nur für die Bibliothek `links`, je nach Befehl |

## Herkunft und Lizenz

pst-hyperboloid und pst-ellipsoid von Manuel Luque und Herbert Voß. Ihre Ideen
sind für TikZ neu umgesetzt, ohne PSTricks-Code.

Idee und Entwicklung: Marcel Pietschmann und Peter Kreißig,
Heinrich-Hertz-Gymnasium Berlin. Programm und Dokumentation sind mit Hilfe von
[Claude](https://claude.ai) entstanden, dem KI-Assistenten von Anthropic.
Lizenz: LPPL 1.3c oder später.
