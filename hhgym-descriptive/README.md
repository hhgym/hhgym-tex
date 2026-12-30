# hhgym-descriptive

**Räumliche Körper in allen Bildern der darstellenden Geometrie, vom Dreitafelbild bis zur Perspektive.**

Die darstellende Geometrie zeigt einen Körper auf einem ebenen Blatt so, dass
man ihn sich vorstellen oder ausmessen kann. In hhgym-descriptive beschreibt
man den Körper nur einmal räumlich. Daraus entstehen Grund-, Auf- und
Seitenriss, Axonometrie, Schrägbild, Perspektive oder kotierte Projektion, je
nachdem, welche Projektion man wählt.

Welche Kante sichtbar ist, muss niemand angeben. Das Paket zerlegt jede Kante
an allen Stellen, an denen sich die Sichtbarkeit ändern kann, und prüft jedes
Stück einzeln. Sichtbare Kanten erscheinen durchgezogen, verdeckte
gestrichelt. Dazu kommen Ordnungslinien, Rissachsen, Fluchtpunkte, Horizont,
Höhenlinien und Schatten.

Für den Unterricht lassen sich Konstruktionen Schritt für Schritt zeigen,
Lösungen ein- und ausschalten und Bilder auf Kästchen- oder Isometriepapier
setzen. Bibliotheken ergänzen Durchdringungen und Abwicklungen, Konstruktionen
in Rissen, Bemaßung, Verfahren der Perspektive, Dächer und Gelände sowie
Arbeitsblätter. Ist hhgym-solids geladen, stehen alle seine Körper zur
Verfügung.

## Dokumentation

- Deutsch: [hhgym-descriptive-doc-de.pdf](hhgym-descriptive-doc-de.pdf)
- English: [hhgym-descriptive-doc-en.pdf](hhgym-descriptive-doc-en.pdf)

## Laden

```latex
\usepackage{hhgym-descriptive}
\usepackage[cut,monge]{hhgym-descriptive}   % oder gleich mit Bibliotheken
\hhgymuselibrary{descriptive}{worksheet}   % oder später in der Präambel
```

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`. Ergebnisse
werden zwischengespeichert; danach reicht auch `pdflatex` ohne
`-shell-escape`.

## Bibliotheken

| Bibliothek | Inhalt |
|---|---|
| `cut` | Durchdringung, Bohrung, Schnitt, wahre Gestalt, Abwicklung |
| `monge` | Spuren, Deckgeraden, Drehung, Umklappung, Schatten in Rissen |
| `dimension` | Bemaßung, Mittellinien, Schnittverlauf |
| `perspective` | Durchschnitts- und Fluchtpunktverfahren, Messpunkte, Spiegelung |
| `terrain` | Gelände, Damm und Einschnitt, Dächer, Gauben (lädt `cut`) |
| `worksheet` | Würfelgebäude, Zuordnungsblätter, Vorlagen |

## Benötigt

| Paket | wofür |
|---|---|
| [hhgym-base](../hhgym-base/) | gemeinsame Basis der Sammlung, wird selbst geladen |
| [hhgym-cas](../hhgym-cas/) | Rechenmodule der Sammlung, wird selbst geladen |
| TikZ | zeichnet alles |
| animate | nur für Animationen |
| [hhgym-solids](../hhgym-solids/) | wahlweise, für den großen Körperkatalog (LuaLaTeX) |

## Herkunft und Lizenz

Neuentwicklung ohne Vorlage unter den PSTricks-Paketen. Bemaßung und
Linienarten folgen DIN 406 und DIN ISO 128, die dimetrische Ansicht DIN 5.

Idee und Entwicklung: Marcel Pietschmann und Peter Kreißig,
Heinrich-Hertz-Gymnasium Berlin. Programm und Dokumentation sind mit Hilfe von
[Claude](https://claude.ai) entstanden, dem KI-Assistenten von Anthropic.
Lizenz: LPPL 1.3c oder später.
