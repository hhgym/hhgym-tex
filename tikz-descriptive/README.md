# tikz-descriptive 0.2

Darstellende Geometrie mit TikZ. Erweiterungspaket der Sammlung
tikz-hhgym; nutzt auf Wunsch alle Körper von tikz-solids.

- Umgebung `dgscene` mit `projection=`:
  - `multiview`: Zwei-/Dreitafelbild (europäisch/amerikanisch), Rissachsen,
    Ordnungslinien mit 45°-Linie oder Viertelkreisen, Rissnamen;
    `\dgAuxView`: Seitenrisse für wahre Länge, Ebene als Gerade, wahre Gestalt.
  - `isometric`, `dimetric` (DIN 5), `trimetric`, `orthographic`, `pohlke`.
  - `cavalier`, `cabinet` (Schrägbild), `oblique`, `military`.
  - `perspective`: 1/2/3 Fluchtpunkte, Horizont, Hauptpunkt, Distanzpunkte,
    Fluchtstrahlen, `\dgVanishingPoint`.
  - `cotated`: Grundriss mit Koten, `\dgGraduate`, `\dgPlaneContours`,
    `\dgRoof` (Dachausmittlung, auch mit Giebeln), `\dgTerrain` + `\dgProfile`
    (Geländeschnitt).
- Exakte Sichtbarkeit (sichtbar durchgezogen, verdeckt gestrichelt),
  Flächen nach Tiefe geordnet, Abtönung nach dem Licht.
- Schatten (`shadows`): Eigen- und Schlagschatten auf Boden, Wand und Körper,
  Parallel- (`light`) oder Zentralbeleuchtung (`light point`),
  `\dgShadowPoint` mit Lichtstrahl; in jeder Projektion, auch in Rissen.
- Körper: `\dgSolid` (Würfel, Quader, Prisma, Pyramide, Stumpf, Zylinder,
  Kegel, Kugel, Keil, Haus, eigene Polyeder; mit tikz-solids alle dortigen),
  `\dgPoint`, `\dgLine`, `\dgPolygon`, `\dgIntersection` (Durchstoßpunkt),
  `\dgLabel`, `\dgAxes`, `\dgTikz` (benannte Punkte als TikZ-Koordinaten).
- Unterricht: `\dgStep` + `step=k` (Konstruktion Schritt für Schritt),
  Lösungsschalter (`solution`, `solution views`, `\dgSolutions`,
  `\dgIfSolutions`, Paketoption `solutions`), Papier `grid`/`iso`/`isodots`.
- `\dgCircle` (Kreis in jeder Projektion, Acht-Punkte-Konstruktion), `steps=all|beamer`
  (alle Schritte aus einer Szene, Beamer-Überlagerungen), `\dgAnimation`
  (Animation oder Filmstreifen), exakte Umrisse von Kugel, Zylinder, Kegel,
  Beschriftung weicht Linien und Namen aus.
- Bibliotheken (`\usetikzdescriptivelibrary{...}` oder als Paketoption):
  - `cut`: `\dgBoolean` (Durchdringung, Differenz, Schnittmenge), `\dgDrill`,
    `\dgCut` mit Schraffur, `\dgTrueShape`, `\dgDevelopment`, Körper `pipe`.
  - `monge`: `\dgTracePoints`, `\dgTraceLines`, `\dgCoverLine`, `\dgRotate`,
    `\dgRabatment`, `\dgTrueLength`, `\dgShadowLine`, `\dgShadowConstruction`.
  - `dimension`: `\dgDimension`, `\dgDiameter`, `\dgRadius`, `\dgAngle`,
    `\dgCenterLine(s)`, `\dgSectionLine` (nach DIN 406).
  - `perspective`: `\dgPerspective` (Architekten-, Durchschnitt-,
    Messpunktverfahren), `\dgMirror`.
  - `terrain`: `\dgTerrainFunction`, `\dgTerrainSurface`, `\dgEarthwork`
    (Einschnitt und Damm), `\dgDormer`, Dächer mit Überstand und Traufhöhen.
  - `worksheet`: Würfelgebäude (`cubes`), `\dgPlanNumbers`, `\dgMatching`,
    `\dgWorksheet`.
- Werte: `\dgRawValue`/`\dgValue` (Länge, Neigung, Winkel, Fläche, Volumen,
  Achsenwinkel/-verkürzung, Intervall, Firsthöhe).

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`. Jede Szene wird in `\jobname-dg<n>.tex`
zwischengespeichert (MD5-Prüfung); Paketoption `recompute` rechnet alles neu.

Dateien: tikz-descriptive.sty, tikz-descriptive.lua, tikz-descriptive-pdf.lua,
je Bibliothek tikzdescriptivelibrary<name>.code.tex und
tikz-descriptive-<name>.lua, dazu hhgym-base; Doku deutsch
(tikz-descriptive-doc-de.tex/.pdf) und englisch (tikz-descriptive-doc-en.tex/.pdf)
mit gemeinsamem Inhalt tikz-descriptive-doc-body.tex und
tikz-descriptive-doc-libs.tex, Titelseite
tikz-descriptive-doc-title.tex, Titelbild tikz-descriptive-doc-titlepic.tex,
hhgym-doc.sty (nur für die Doku). Die Doku lädt zusätzlich tikz-solids
(und damit luadraw) für ein Beispiel.

Lizenz: LPPL 1.3c oder später.
