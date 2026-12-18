# tikz-hhgym

TikZ-Pakete für Mathematik, Physik und Astronomie im Unterricht, viele als
Nachbau von PSTricks-Paketen, aber als eigenständige Neufassung ohne
PSTricks-Code und meist ohne PSTricks-Befehlsnamen. Die Pakete wurden mit
Hilfe von [Claude](https://claude.ai) (KI-Assistent von Anthropic) entwickelt. Die Rechnung läuft bei den
meisten Paketen in Lua (LuaLaTeX empfohlen, pdfLaTeX mit `-shell-escape`).

## Pakete

| Paket | Version | Inhalt | Vorbild |
|---|---|---|---|
| [tikz-conics](tikz-conics/) | 0.1 | Kegelschnitte und Quadriken, ebene Schnitte, Dandelin-Kugeln | pst-hyperboloid, pst-ellipsoid |
| [tikz-descriptive](tikz-descriptive/) | 0.1 | Darstellende Geometrie: Zwei-/Dreitafelbild, Axonometrie, Schnitte (nur LuaLaTeX) | – |
| [tikz-eqhz](tikz-eqhz/) | 0.2 | Himmelskugel mit Horizont- und Äquatorsystem (baut auf tikz-sphere auf) | pst-eqhz |
| [tikz-fieldlines](tikz-fieldlines/) | 0.2 | Feldlinien, Äquipotentiallinien, Vektorpfeile für elektrische, magnetische und Gravitationsfelder in 2D und 3D | pst-electricfield, pst-magneticfield |
| [tikz-fractal](tikz-fractal/) | 0.1 | Fraktale: Mandelbrot- und Julia-Mengen, IFS, L-Systeme u. a. | pst-fractal |
| [tikz-geo](tikz-geo/) | 0.1 | Weltkarten, Kartennetzentwürfe und Globen (Natural-Earth-Daten) | pst-geo |
| [tikz-hyperbolic](tikz-hyperbolic/) | 0.1 | Hyperbolische Geometrie: Poincaré, Klein, Halbebene, Hyperboloid | – |
| [tikz-solarsystem](tikz-solarsystem/) | 0.1 | Sonnensystem für ein beliebiges Datum: Bahnen, Planetenorte, Schleifen | pst-solarsystem |
| [tikz-solids](tikz-solids/) | 0.1 | Räumliche Körper mit Licht und Schattierung auf Basis von luadraw (nur LuaLaTeX) | pst-solides3d |
| [tikz-sphere](tikz-sphere/) | 0.1 | Sphärische Geometrie: Groß- und Kleinkreise, Dreiecke, Gradnetze | – |
| [tikz-spirograph](tikz-spirograph/) | 0.1 | Spirograph-Kurven (Hypo-, Epi-, Trochoiden) mit Zahnrädern | pst-spirograph |
| [hhgym-base](hhgym-base/) | 0.1 | Gemeinsame Basis: TeX-Lua-Brücke mit Cache, Lua-Module für Optionen, Vektoren, komplexe Zahlen, PNG | – |
| [hhgym-doc](hhgym-doc/) | 1.1 | Gemeinsames Layout aller Dokumentationen (Klasse tkz-doc) | – |

Jeder Ordner enthält das Paket (`.sty`, ggf. `.lua` und Datendateien), die
Dokumentation als PDF (deutsch `-doc-de.pdf`, teils auch englisch `-doc-en.pdf`) mit ihren
Quellen und eine README.

Die Dokumentations-PDFs baut GitHub Actions bei jedem Push auf `main`
automatisch mit LuaLaTeX (Workflow [`docs.yml`](.github/workflows/docs.yml)):
neu gebaut werden die geänderten Pakete und alle Pakete, die sie laden; die
fertigen PDFs committet der Workflow ins Repository. Über „Run workflow“ im
Reiter *Actions* lassen sich alle (oder ausgewählte) Dokumentationen von Hand
neu bauen.

## Installation

Das Repository (oder einzelne Paketordner) in den persönlichen TeX-Baum legen,
z. B.

```sh
git clone https://github.com/hhgym/tikz-hhgym.git "$(kpsewhich -var-value TEXMFHOME)/tex/latex/tikz-hhgym"
```

TeX findet dort alle Dateien, auch über Ordnergrenzen hinweg (die Pakete laden
`hhgym-base`, tikz-eqhz lädt tikz-sphere, die Dokumentationen laden `hhgym-doc.sty`). Bei MiKTeX den Ordner
als eigene Wurzel eintragen und die Dateinamen-Datenbank aktualisieren.

Ohne Installation geht es auch mit Suchpfaden:

```sh
TEXINPUTS=/pfad/zu/tikz-hhgym//: LUAINPUTS=/pfad/zu/tikz-hhgym//: lualatex datei.tex
```

## Voraussetzungen

- TikZ/pgf; tikz-fieldlines zusätzlich tikz-3dplot.
- Der Ordner `hhgym-base` (in diesem Repository): Alle Pakete außer
  tikz-solarsystem und tikz-spirograph bauen darauf auf; wer ein Paket
  einzeln weitergibt, gibt `hhgym-base` mit.
- tikz-solids und tikz-descriptive brauchen
  [luadraw](https://github.com/pfradin/luadraw) und LuaLaTeX.
- Dokumentationen: Klasse `tkz-doc` und `hhgym-doc` (in diesem Repository).

## Lizenz

Alle Pakete stehen unter der LaTeX Project Public License, Version 1.3c oder
(nach Wahl) einer späteren Version: <https://www.latex-project.org/lppl.txt>.
Siehe [LICENSE](LICENSE). Kartendaten in tikz-geo stammen aus Natural Earth
(gemeinfrei), die Plattengrenzen aus pst-geo (LPPL).
