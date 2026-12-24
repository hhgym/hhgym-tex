# hhgym-fieldlines

Feldlinien, Äquipotentiallinien und Vektorpfeile für elektrische Felder,
Gravitationsfelder und Magnetfelder mit TikZ, in 2D und 3D. Die Rechnung
läuft in Lua. Das Paket löst tikz-electricfield und tikz-magneticfield ab.
Es ist bewusst nicht PSTricks-kompatibel.

Version 0.3, 2026-12-21. Lizenz: LPPL 1.3c oder neuer.

## Dateien

| Datei                        | Inhalt                                   |
|------------------------------|------------------------------------------|
| `hhgym-fieldlines.sty`        | LaTeX-Paket                              |
| `hhgym-fieldlines.lua`        | Rechenkern (auch als Lua-Modul nutzbar)  |
| `hhgym-fieldlines-planar.lua` | Körper in ebenen Feldern (Randelemente)  |
| `hhgym-fieldlines-induction.lua`, `hhgym-fieldlines-hertz.lua` | Rechnung zu `induction` und `hertz` |
| `hhgymfieldlineslibrary<name>.code.tex` | Bibliotheken `matter`, `flow`, `induction`, `hertz`, `worksheet` |
| `hhgym-fieldlines-doc-de.tex`, `-doc-en.tex` | Dokumentation deutsch / englisch |
| `hhgym-fieldlines-doc-body.tex`, `-doc-libs.tex` | gemeinsamer Text beider Dokumentationen |
| `hhgym-fieldlines-doc-title.tex`, `-doc-titlepic.tex` | Titelseite und Titelbild |
| `hhgym-fieldlines-doc-de.pdf`, `-doc-en.pdf` | übersetzte Dokumentationen |

Alle `.sty`-, `.lua`- und `.code.tex`-Dateien ins Dokumentverzeichnis oder nach
`~/texmf/tex/latex/hhgym-fieldlines/` legen.

## Voraussetzungen

TikZ und hhgym-base (Blickrichtung in 3D über hhgym-base-view; tikz-3dplot wird
nicht mehr gebraucht, eine mit `\tdplotsetmaincoords` gesetzte Richtung gilt
aber weiter, wenn tikz-3dplot geladen ist). Übersetzen mit `lualatex`, oder mit
`pdflatex -shell-escape` (Cache-Dateien `<jobname>-fl<n>.tex`; mit
aktuellem Cache auch ohne `-shell-escape`). Optional: luadraw unter LuaLaTeX.

## Beispiel

```latex
\usepackage{hhgym-fieldlines}
...
\begin{fieldscene}[xrange=-4:4,yrange=-3:3]
  \charge(-1.5,0)
  \charge[q=-1](1.5,0)
  \charge[q=0.5](0,2)
  \fieldlines[red]
  \equipotentials[blue]
\end{fieldscene}

\begin{fieldscene}[3d,view={70}{120},axes,xrange=-3:3,yrange=-3:3,zrange=-3:3]
  \coil[axis={0,0,1},turns=5](0,0,0)
  \fieldlines[lines=12]
\end{fieldscene}
```

Quellen (beliebig viele, frei platziert): `\charge`, `\mass`, `\rod`,
`\plate`, `\ringcharge`, `\uniformfield`, `\coil`, `\currentloop`,
`\magnet`, `\wire`. Leiter: `\groundplane`, `\conductingsphere`
(Spiegelladungen, Influenz).

Darstellungen: `\fieldlines`, `\equipotentials`, `\fieldvectors`,
`\trajectory` (Lorentzkraft, Fadenstrahlrohr, Wien-Filter, Satellitenbahnen),
`\potentialmap` (Farbbild), `\potentialsurface` (3D-Potentialgebirge),
`\hertzdipole`, `\emwave`, `\fieldstrength`.

Fertige Anordnungen: `\capacitor`, `\helmholtz`, `\earthmoon`,
`\currentbalance`. Animationen: `\fieldanimation` (Paket `animate`).
Vorgaben: `\fieldlinesset`.

## Bibliotheken

`\usepackage[matter,flow]{hhgym-fieldlines}` oder
`\usetikzfieldlineslibrary{matter,flow}`:

| Bibliothek | Befehle |
|---|---|
| `matter` | `\dielectric`, `\ferromagnet` (auch Supraleiter), `\conductor` beliebiger Form, `\faradaycage`, `\conductingsheet` |
| `flow` | `\uniformflow`, `\flowsource`, `\vortex`, `\obstacle` (auch NACA-Profile mit Auftrieb), `\streamlines`, `\speedmap`, `\pressuremap`; Wärme: `\heatbody`, `\heatconductor`, `\insulator`, `\heatsource`, `\heatsheet`, `\heatlines`, `\isotherms`, `\temperaturemap` |
| `induction` | `\inductionloop`, `\slidingrod`, `\inductiongraph` |
| `hertz` | `\hertzseries`, `\hertzmagnetic`, `\hertzmap`, `\hertzzones`, `\radiationpattern` (2D und 3D, auch Gruppenstrahler) |
| `worksheet` | `\taskpoints`, `\taskgrid`; Lösungen mit `\hhgymset{solutions}` |

## Neu in 0.3

Fünf Bibliotheken (siehe oben), beliebig viele leitende Kugeln und Ebenen in
einer Szene, wirklich ebene Felder (`geometry=planar`), begrenzte Feldbereiche
(`\fieldregion`), geschlossene magnetische Feldlinien, Hertzscher Dipol in 3D,
Animationen und Bildreihen mit `\fieldanimation`, Schlüssel `unknown`,
`solution` und `task only` für Arbeitsblätter, Schwarzweißdruck mit
gestrichelten Äquipotentiallinien.

## Dokumentation (2026-12-20)

Neu im einheitlichen Stil der Sammlung (tkz-doc, hhgym-doc-Titelseite mit
eigenem Titelbild), auf Deutsch und Englisch, mit Befehlskasten und
mindestens einem Beispiel für jeden Befehl, Abschnitten zum mathematischen
Hintergrund, zum Titelbild und zur Herkunft. Dabei behoben: `\capacitor[angle=..]`
und `\helmholtz[angle=..]` drehten die Platten bzw. Ringe nicht mit.

## Neu in 0.2

Ausgedehnte Quellen und homogene Felder, leitende Ebene und Kugel,
Teilchenbahnen, Potential als Farbbild und Gebirge, Hertzscher Dipol und
EM-Welle, fertige Szenen, Feldstärke-Beschriftung, Animationsbeispiel.

Lua/luadraw: `local fl = require('hhgym-fieldlines')`, dann
`fl.scene{dim=3, box={...}}`, `sc:charge{...}`, `sc:fieldlines{...}` oder
`sc:Draw(g, {...})`.
