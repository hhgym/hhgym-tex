# hhgym-spirograph

**Das Zeichenspielzeug aus Zahnrad und Stift, mit der Mathematik dahinter.**

Ein kleines Zahnrad mit Löchern rollt in einem Zahnkranz, ein Stift steckt in
einem der Löcher, und auf dem Papier entsteht ein Stern. Viele kennen dieses
Spielzeug. hhgym-spirograph zeichnet seine Kurven und auf Wunsch auch Kranz,
Rad, Löcher und Stift, sogar mitten in der Bewegung.

Wie beim Spielzeug gibt man die Zahl der Zähne und das Loch an. Das Paket
rechnet aus, nach wie vielen Umläufen sich die Kurve schließt und wie viele
Bögen sie hat. Dahinter steckt der größte gemeinsame Teiler der beiden
Zähnezahlen. Damit eignet sich das Thema von der fünften Klasse bis zur
Untersuchung von Parameterkurven. Für die reine Mathematik gibt es Rollkurven
mit beliebigen Radien.

Bibliotheken gehen über das Spielzeug hinaus: ovale und dreieckige Kränze,
Räder in Rädern, ein Gummiband zwischen zwei Rädern, der Harmonograph mit
seinen Pendeln, Rollkurven auf der Kugel, Animationen und Aufgaben mit
Lösungen.

## Dokumentation

- Deutsch: [hhgym-spirograph-doc-de.pdf](hhgym-spirograph-doc-de.pdf)
- English: [hhgym-spirograph-doc-en.pdf](hhgym-spirograph-doc-en.pdf)

## Laden

```latex
\usepackage{hhgym-spirograph}
\usepackage[shapes,nested]{hhgym-spirograph}   % oder gleich mit Bibliotheken
\hhgymuselibrary{spirograph}{worksheet}   % oder später in der Präambel
```

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`. Ergebnisse
werden zwischengespeichert; danach reicht auch `pdflatex` ohne
`-shell-escape`.

## Bibliotheken

| Bibliothek | Inhalt |
|---|---|
| `shapes` | ovale, dreieckige und eigene Formen |
| `nested` | Räder, die in Rädern rollen |
| `rubberband` | Gummiband zwischen zwei Rädern, auch räumlich |
| `harmonograph` | Harmonograph und Lissajous-Figuren mit Dämpfung |
| `sphere` | ein Kreis rollt auf der Kugel |
| `animation` | das rollende Rad Schritt für Schritt |
| `worksheet` | ggT und Zahl der Bögen, Kurven vorhersagen |

## Benötigt

| Paket | wofür |
|---|---|
| [hhgym-base](../hhgym-base/) | gemeinsame Basis der Sammlung, wird selbst geladen |
| [hhgym-cas](../hhgym-cas/) | Rechenmodule der Sammlung, wird selbst geladen |
| TikZ | zeichnet alles |
| [hhgym-sphere](../hhgym-sphere/) | nur für die Bibliothek `sphere` |
| animate | für die Bibliothek `animation` |

## Herkunft und Lizenz

pst-spirograph von Manuel Luque und Herbert Voß, für die Kugel
pst-sphericaltrochoid. Die Ideen sind für TikZ neu umgesetzt, ohne
PSTricks-Code.

Idee und Entwicklung: Marcel Pietschmann und Peter Kreißig,
Heinrich-Hertz-Gymnasium Berlin. Programm und Dokumentation sind mit Hilfe von
[Claude](https://claude.ai) entstanden, dem KI-Assistenten von Anthropic.
Lizenz: LPPL 1.3c oder später.
