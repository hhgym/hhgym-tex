# hhgym-cartesian

**Analytische Geometrie: Punkte, Vektoren, Geraden und Ebenen im Koordinatensystem, mit Rechenweg.**

Punkte und Vektoren legt man einmal unter einem Namen fest. Danach stehen sie
überall bereit: im Koordinatensystem, im Text und in Rechnungen mit
vollständigem Rechenweg. Gerechnet wird genau, also mit Brüchen, Wurzeln und
auf Wunsch mit Parametern.

Ein Vektor ist hier zuerst ein Tupel von Zahlen, ein Pfeil nur ein Bild davon.
Darum kommen die Rechenbefehle ohne Zeichnung aus, und beim Zeichnen gibt man
an, wo der Pfeil beginnt.

## Dokumentation

- Deutsch: [hhgym-cartesian-doc-de.pdf](hhgym-cartesian-doc-de.pdf)
- English: [hhgym-cartesian-doc-en.pdf](hhgym-cartesian-doc-en.pdf)

## Laden

```latex
\usepackage{hhgym-cartesian}
```

Übersetzen: nur `lualatex`.

```latex
\cartDefine{A=(3,1,2), B=(1,4,3)}
\begin{cartscene}
  \cartAxes
  \cartPoint[lines=path]{A,B}
  \cartArrow{AB}
\end{cartscene}
\cartLength{AB}
```

## Befehle

| Befehl | Inhalt |
|---|---|
| `\cartDefine`, `\cartClear` | Punkte, Vektoren und Zahlen festlegen, freigeben |
| `\cartShow`, `\cartValue`, `\cartRawValue` | Koordinaten und Längen im Text |
| `cartscene`, `\cartAxes` | Bild im Raum, als Schrägbild oder in der Ebene (`dim=2`) |
| `\cartPoint`, `\cartArrow`, `\cartSegment` | Punkte, Pfeile, Strecken und Vielecke |
| `\cartSum`, `\cartMultiples` | Addition und Vielfache als Bild |
| `\cartCombine`, `\cartConnect`, `\cartLength`, `\cartUnit`, `\cartMidpoint` | Rechenwege |
| `\cartDecompose` | Vektor als Linearkombination, über ein Gleichungssystem |

## Bibliotheken

`\usepackage[planes]{hhgym-cartesian}` oder `\usetikzcartesianlibrary{planes}`; `all` lädt alle.

| Bibliothek | Inhalt |
|---|---|
| `planes` | Geraden und Ebenen: Parameter-, Normalen- und Koordinatenform mit Umrechnung, Punktprobe, Spurpunkte, Spurgeraden, Gleichungssysteme und ihre Lösungsmengen |
| `metric` | Lotfußpunkte, Abstände, Winkel und Spiegelungen mit Rechenweg und Bild, Musterbilder |
| `products` | Skalar-, Vektor- und Spatprodukt, Projektion, Flächeninhalte, Volumen, Hessesche Normalenform, Musterbilder |
| `families` | Geraden- und Ebenenscharen: Lage mit Fallunterscheidung, Parameter aus Bedingungen, gemeinsame Punkte, Trägergerade und Trägerebene, Musterbilder |
| `spheres` | Kreise in der Ebene und Kugeln im Raum: Gleichungen, Lage zu Punkt, Gerade, Ebene und Kugel, Schnittkreise, Tangenten, Tangentialebenen, Musterbilder |
| `construct` | Konstruieren wie in tkz-euclide, im Raum und in der Ebene: Schwerpunkt, Lotfußpunkt, Drehung, Umkugel und mehr, Vielecke, Kreise im Raum, Bögen, Markierungen |
| `bodies` | Pyramide, Prisma, Quader, Zylinder, Kegel aus eigenen Punkten, Schnitte mit beliebigen Ebenen und den Koordinatenebenen, wahre Gestalt |
| `projections` | Schatten, Parallel- und Zentralprojektion, Grund-, Auf- und Seitenriss mit hhgym-descriptive |
| `figures` | 23 fertige Abbildungen zur Raumgeometrie |
| `animation` | Bild, Rechenweg oder Schema Schritt für Schritt, Bildfolgen, Filme im PDF, Folien, zehn fertige Filme |
| `positions` | Lagebeziehungen von Punkten, Geraden und Ebenen mit Rechenweg, Musterbilder, Schnittpunkte und Schnittgeraden, Fallunterscheidung als Schema |

## Benötigt

| Paket | wofür |
|---|---|
| [hhgym-base](../hhgym-base/) | gemeinsame Basis der Sammlung, wird selbst geladen |
| [hhgym-cas](../hhgym-cas/) | rechnet genau, wird selbst geladen |
| [hhgym-solids](../hhgym-solids/) | zeichnet im Raum, wird selbst geladen |
| TikZ | zeichnet alles |
| amsmath | setzt die Rechenwege |
| [hhgym-descriptive](../hhgym-descriptive/) | nur für `\cartViews` (Bibliothek `projections`) |
| luadraw | ab Version 3.8, für hhgym-solids |

## Rechenmodule

Reines Lua, geladen mit `require("hhgym-cartesian-calc-…")`:

| Datei | Inhalt |
|---|---|
| `hhgym-cartesian-calc-objects.lua` | Punkte und Vektoren unter gemeinsamen Namen mit hhgym-cas, Linearkombinationen, Gleichungssysteme, Rechenwege |
| `hhgym-cartesian-calc-planes.lua` | Geraden und Ebenen, Formen, Umrechnung, Spuren, Gleichungssysteme, Lösungsmenge als Punkt, Gerade oder Ebene |
| `hhgym-cartesian-calc-metric.lua` | Lotfußpunkte, Abstände, Winkel, Spiegelungen |
| `hhgym-cartesian-calc-products.lua` | Produkte, Projektion, Flächen, Volumen, Hessesche Normalenform |
| `hhgym-cartesian-calc-families.lua` | Scharen: kritische Werte, Fallunterscheidung, Parameter aus Bedingungen, gemeinsame Punkte |
| `hhgym-cartesian-calc-spheres.lua` | Kreise und Kugeln: Gleichung, Lage, Schnittgebilde, Tangenten |
| `hhgym-cartesian-calc-construct.lua` | Konstruktionen und Abbildungen: Punkte, Vektoren, Geraden, Ebenen, Vielecke, Kreise im Raum, Kugeln |
| `hhgym-cartesian-calc-bodies.lua` | Körper, konvexe Hülle, Schnitte, Volumen, Schwerpunkt, wahre Gestalt |
| `hhgym-cartesian-calc-positions.lua` | Lagebeziehungen: Einordnung, Rechenweg, Entscheidungsbaum |

## Herkunft und Lizenz

Eigene Entwicklung. Im Raum zeichnet hhgym-solids mit luadraw von Patrick Fradin.

Idee und Entwicklung: Marcel Pietschmann und Peter Kreißig,
Heinrich-Hertz-Gymnasium Berlin. Programm und Dokumentation sind mit Hilfe von
[Claude](https://claude.ai) entstanden, dem KI-Assistenten von Anthropic.
Lizenz: LPPL 1.3c oder später.
