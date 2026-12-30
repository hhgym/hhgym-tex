# hhgym-solids

**Körper im Raum: schneiden, aufklappen, durchbohren und ausmessen.**

Mit hhgym-solids zeichnet man räumliche Körper so einfach wie sonst einen
Kreis. Ein Befehl mit dem Namen des Körpers genügt, vom Würfel über alle
platonischen und archimedischen Körper bis zu Torus, Rotationskörper und
Funktionsfläche. Verdeckte Kanten, Licht und Schattierung ergeben sich von
selbst.

Jeder Körper lässt sich verändern: abstumpfen, durch seinen dualen Körper
ersetzen, zu einem Rahmen aushöhlen oder halb aufklappen. Ebenen schneiden
ihn, und das Paket berechnet und färbt die Schnittfläche. Netze mit
Klebelaschen kann man ausdrucken und basteln. Volumen, Oberfläche und die Zahl
der Ecken, Kanten und Flächen stehen als Werte bereit.

Das Paket baut auf luadraw auf und verbirgt dessen Lua-Code hinter
gewöhnlichen LaTeX-Befehlen. Wer mehr will, kommt an den Rechenkern heran.
Bibliotheken ergänzen Bohrungen und Durchdringungen, viele weitere Polyeder,
besondere Flächen, Text und Bilder auf Flächen, Maße, Arbeitsblätter und
Animationen.

## Dokumentation

- Deutsch: [hhgym-solids-doc-de.pdf](hhgym-solids-doc-de.pdf)
- English: [hhgym-solids-doc-en.pdf](hhgym-solids-doc-en.pdf)

## Laden

```latex
\usepackage{hhgym-solids}
\usepackage[boolean,polyhedra]{hhgym-solids}   % oder gleich mit Bibliotheken
\hhgymuselibrary{solids}{animation}   % oder später in der Präambel
```

Übersetzen: nur `lualatex`.

## Bibliotheken

| Bibliothek | Inhalt |
|---|---|
| `boolean` | Vereinigung, Differenz, Durchschnitt, Bohrungen, Schnittkurven |
| `polyhedra` | Johnson- und catalanische Körper, Sterne, Zonoeder, Würfelgebäude |
| `surfaces` | Quadriken, besondere Flächen, Knoten, Kurven auf Flächen |
| `textures` | Text und Bilder auf ebenen und gekrümmten Flächen |
| `shells` | Muscheln und Schneckenhäuser |
| `ribbons` | Bänder auf Flächen, Doppelhelix |
| `measure` | Längen, Winkel, Höhen, Diagonalen |
| `formulas` | Volumen und Oberfläche mit Rechenweg, auch für zusammengesetzte Körper: `\solidVolumeSteps`, `\solidSurfaceSteps` |
| `worksheet` | Ansichten, Baupläne, Würfelnetz-Rätsel |
| `animation` | Filmstreifen und Animationen |

## Benötigt

| Paket | wofür |
|---|---|
| [hhgym-base](../hhgym-base/) | gemeinsame Basis der Sammlung, wird selbst geladen |
| [hhgym-cas](../hhgym-cas/) | Rechenmodule der Sammlung, wird selbst geladen |
| TikZ | zeichnet alles |
| amsmath | für die Bibliothek `formulas` |
| luadraw | ab Version 3.8, zeichnet die Körper |
| animate | für die Bibliothek `animation` |

Fehlt luadraw in der TeX-Verteilung, kopiert man den Inhalt von `files/` aus
[github.com/pfradin/luadraw](https://github.com/pfradin/luadraw) nach
`~/texmf/tex/lualatex/luadraw/`.

## Rechenmodule

Reines Lua, geladen mit `require("hhgym-solids-calc-…")`:

| Datei | Inhalt |
|---|---|
| `hhgym-solids-calc-formulas.lua` | Volumen und Oberfläche mit Rechenweg, fehlende Maße berechnen |

## Herkunft und Lizenz

pst-solides3d von Jean-Paul Vignault, Manuel Luque und Arnaud Schmittbuhl, für
TikZ neu geschrieben ohne PSTricks-Code; Muscheln und Bänder folgen den Ideen
von pst-shell und pst-rubans. Gezeichnet wird mit luadraw von Patrick Fradin.

Idee und Entwicklung: Marcel Pietschmann und Peter Kreißig,
Heinrich-Hertz-Gymnasium Berlin. Programm und Dokumentation sind mit Hilfe von
[Claude](https://claude.ai) entstanden, dem KI-Assistenten von Anthropic.
Lizenz: LPPL 1.3c oder später.
