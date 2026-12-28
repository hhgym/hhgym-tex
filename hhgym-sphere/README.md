# hhgym-sphere

**Geometrie auf der Kugel: Großkreise, Dreiecke und Winkel zeichnen und messen.**

Auf der Kugel sind die geraden Linien Großkreise, und die Winkelsumme im
Dreieck ist größer als 180°. Mit hhgym-sphere konstruiert man in dieser
Geometrie fast wie in der Ebene. Man legt Punkte durch Länge und Breite fest,
verbindet sie, fällt Lote, schneidet Kreise und trägt Winkel an.

Die Rückseite der Kugel erscheint gestrichelt hinter einer halb durchsichtigen
Kugel. So bleibt der räumliche Eindruck erhalten, und nichts geht verloren.
Beschriftungen suchen sich selbst einen Platz, an dem sie keine Linie
verdecken.

Längen, Winkel, sphärischer Exzess und Flächeninhalt werden gemessen und
stehen als Zahlen im Text zur Verfügung. Ein eigener Befehl löst sphärische
Dreiecke aus drei gegebenen Größen. Anwendungen sind Flugrouten und
Entfernungen auf der Erde, Koordinatensysteme am Himmel und der Vergleich mit
der ebenen und der hyperbolischen Geometrie. Für diese gibt es das
Schwesterpaket hhgym-hyperbolic mit denselben Befehlen.

## Dokumentation

- Deutsch: [hhgym-sphere-doc-de.pdf](hhgym-sphere-doc-de.pdf)
- English: [hhgym-sphere-doc-en.pdf](hhgym-sphere-doc-en.pdf)

## Laden

```latex
\usepackage{hhgym-sphere}
```

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`. Ergebnisse
werden zwischengespeichert; danach reicht auch `pdflatex` ohne
`-shell-escape`.

## Benötigt

| Paket | wofür |
|---|---|
| [hhgym-base](../hhgym-base/) | gemeinsame Basis der Sammlung, wird selbst geladen |
| [hhgym-cas](../hhgym-cas/) | Rechenmodule der Sammlung, wird selbst geladen |
| TikZ | zeichnet alles |

## Herkunft und Lizenz

Neuentwicklung ohne Vorlage unter den PSTricks-Paketen. Entstanden ist sie als
Grundlage für die Himmelskugel, die Neufassung von pst-eqhz, heute Bibliothek
`sky` von hhgym-astro.

Idee und Entwicklung: Marcel Pietschmann und Peter Kreißig,
Heinrich-Hertz-Gymnasium Berlin. Programm und Dokumentation sind mit Hilfe von
[Claude](https://claude.ai) entstanden, dem KI-Assistenten von Anthropic.
Lizenz: LPPL 1.3c oder später.
