# hhgym-relativity

**Raumzeitdiagramme der Relativitätstheorie: Einen Vorgang einmal beschreiben und aus jedem Bezugssystem zeichnen.**

In der Relativitätstheorie hängt es vom Bezugssystem ab, welche Ereignisse
gleichzeitig sind, wie lang ein Raumschiff ist und wie schnell eine Uhr geht.
Ein Minkowski-Diagramm zeigt das auf einen Blick, von Hand ist es aber mühsam
zu zeichnen: Achsen, Maßstäbe und Schnittpunkte müssen zueinander passen.

Mit hhgym-relativity beschreibt man den Vorgang einmal, mit Ereignissen,
Weltlinien und Lichtsignalen. Alle Lagen rechnet das Paket mit der
Lorentz-Transformation aus. Eine einzige Option bestimmt, welches Bezugssystem
rechtwinklig erscheint. Ändert man die Geschwindigkeit, passen sich Achsen,
Schnittpunkte und Zahlen an.

## Dokumentation

- Deutsch: [hhgym-relativity-doc-de.pdf](hhgym-relativity-doc-de.pdf)
- English: [hhgym-relativity-doc-en.pdf](hhgym-relativity-doc-en.pdf)

## Laden

```latex
\usepackage{hhgym-relativity}
\usepackage[construction,clocks,scenes,ether,optics,dynamics,gravity,experiments,fields,acceleration,blackholes,cones,worksheet,animation]{hhgym-relativity}   % oder gleich mit Bibliotheken
\usetikzrelativitylibrary{construction,clocks,scenes,ether,optics,dynamics,gravity,experiments,fields,acceleration,blackholes,cones,worksheet,animation}   % oder später in der Präambel
```

```latex
\begin{spacetimescene}[v=0.6, rest=S, x=-1:4, t=-1:6]
  \relEvent[frame=S']{E1}{(0,1)}   % eine Stunde Bordzeit
  \relSignal{E1}{S}{E2}            % Licht zur Station
  \relSignal{E2}{S'}{E3}           % Antwort zum Raumschiff
\end{spacetimescene}
```

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`. Ergebnisse
werden zwischengespeichert; danach reicht auch `pdflatex` ohne
`-shell-escape`.

## Bibliotheken

| Bibliothek | Inhalt |
|---|---|
| `construction` | Maßstab und Achsen Schritt für Schritt konstruieren, Eichhyperbeln, Galilei und Lorentz im Vergleich, zwei Koordinatensysteme |
| `clocks` | Lichtuhr, Zeigeruhren, Uhrenpaare, Synchronisation, Zeitdilatation, Längenmessung, Einsteins Zug |
| `scenes` | Zwillinge mit Grußsignalen, Panzer und Graben, Garage, Raumschiffe, Geschwindigkeitsaddition, Hyperlicht, Flotte, Myonen |
| `ether` | Interferometer von Michelson und Morley, Streifenverschiebung, Ätherwind, Lichtwege, Aberration, Versuch von Fizeau, Tabelle der Experimente |
| `optics` | Dopplereffekt, Wellenfronten, Spektrallinien, gebündeltes Licht, Sternenhimmel aus dem Raumschiff, Terrell-Drehung, Aussehen schneller Körper |
| `dynamics` | Lorentzfaktor, Energie und Impuls, Versuch von Bertozzi, Bahn im Magnetfeld, Stöße und Zerfälle, Compton-Effekt, gleichmäßig beschleunigte Rakete, Bells Raumschiffe |
| `gravity` | Allgemeine Relativität: Lichtkegel am Schwarzen Loch, Kruskal- und Penrose-Diagramm, Trichterfläche, freier Fall, Lichtwege, Bahnen, Uhren im Schwerefeld, GPS |
| `experiments` | Atomuhren im Flugzeug (Hafele, Keating), Dopplereffekt schneller Atome (Ives, Stilwell), Licht im Schwerefeld (Pound, Rebka), Sagnac-Effekt |
| `fields` | Feld schneller Ladungen, Abstrahlung beim Abbremsen, Leiter und bewegte Ladung, Magnetfeld als elektrisches Feld, Magnet und Spule |
| `acceleration` | Zwillinge mit sanfter Umkehr, rotierende Scheibe (Ehrenfest) |
| `blackholes` | Rotierende und geladene Schwarze Löcher: Ergosphäre, mitgeführtes Licht, besondere Bahnen, Lichtkegel, Penrose-Diagramm |
| `cones` | Lichtkegel mit zwei Raumrichtungen, Ebenen der Gleichzeitigkeit, Schnitte, kreisender Körper |
| `worksheet` | Diagramme leer und ausgefüllt zum Ausdrucken, Diagrammpapier, Maßstabsstreifen, Tabellen mit Lücken, Aufgaben mit Zufallszahlen und Lösungen |
| `animation` | Schritte für Folien, Bildfolgen und Animationen im PDF, wandernde Linie der Gleichzeitigkeit |

## Benötigt

| Paket | wofür |
|---|---|
| [hhgym-base](../hhgym-base/) | gemeinsame Basis der Sammlung, wird selbst geladen |
| [hhgym-cas](../hhgym-cas/) | Rechenmodule der Sammlung, wird selbst geladen |
| [hhgym-lux](../hhgym-lux/) | nur für die Bibliothek `optics` (Farben); muss installiert sein, wird nicht geladen |
| [hhgym-astro](../hhgym-astro/) | nur für die Bibliothek `optics` (Sterne); muss installiert sein, wird nicht geladen |
| TikZ | zeichnet alles |
| animate | nur für die Bibliothek `animation` |

## Rechenmodule

Reines Lua, geladen mit `require("hhgym-relativity-calc-…")`:

| Datei | Inhalt |
|---|---|
| `hhgym-relativity-calc-relativity.lua` | Spezielle Relativitätstheorie mit c = 1: Lorentzfaktor, Addition von Geschwindigkeiten, Rapidität, Dopplerfaktor, Lorentz-Transformation zwischen beliebig bewegten und verschobenen Systemen, Raumzeitabstand; dieselben Funktionen für die Galilei-Transformation |
| `hhgym-relativity-calc-schwarzschild.lua` | Schwarzes Loch ohne Drehung in Einheiten des Schwarzschild-Radius: Lichtkegel in drei Koordinaten, freier Fall, Kruskal- und Penrose-Koordinaten, Trichterfläche, Lichtwege, Bahnen, Uhren im Schwerefeld |

## Herkunft und Lizenz

Die Vorlagen stammen von **Peter Kreißig**: Seinem Skript „Relativitätstheorie“
folgen viele Abbildungen, ebenso der Gedanke, jeden Vorgang aus beiden
Bezugssystemen zu zeigen, und der Zirkelbogen zum Ablesen. Die Abbildungen sind
neu programmiert; Texte und Aufgaben des Skripts sind nicht enthalten.

Idee und Entwicklung: Marcel Pietschmann und Peter Kreißig,
Heinrich-Hertz-Gymnasium Berlin. Programm und Dokumentation sind mit Hilfe von
[Claude](https://claude.ai) entstanden, dem KI-Assistenten von Anthropic.
Lizenz: LPPL 1.3c oder später.
