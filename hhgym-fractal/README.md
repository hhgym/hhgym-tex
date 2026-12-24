# hhgym-fractal 0.2

Fraktale mit TikZ. Neufassung der Ideen von pst-fractal (und mehr), ohne
PSTricks-Code und ohne PSTricks-Namen.

- Fluchtzeit-Fraktale: `\mandelbrot`, `\juliaset`, `\escapefractal`
  (Potenzen, Burning Ship, Tricorn, Celtic, Phoenix, McMullen, Newton, eigene
  Formel …), `\burningship`, `\buddhabrot`; acht Färbungen, eigene Paletten
  (`\definefractalpalette`), Druckstil schwarzweiß, Antialiasing; Ergebnis als
  PNG in echten Koordinaten.
- Dynamische Systeme: `\fractalorbit`, `\bifurcationdiagram`,
  `\cobwebdiagram`, `\henonmap`, `\lyapunovfractal`.
- IFS: `\ifsfractal` (14 fertige Systeme wie Farn, Drachen, Lévy, Vicsek,
  eigene Abbildungen; Punkte, Bild oder Kopien; Moran-Dimension).
- Klassische Mengen: `\cantorset`, `\sierpinskitriangle`,
  `\sierpinskicarpet`, `\kochcurve`, `\kochsnowflake`,
  `\apolloniangasket`.
- Raumfüllende Kurven: `\hilbertcurve`, `\peanocurve`, `\moorecurve`,
  `\zordercurve`.
- L-Systeme (`\lsystem`, über 30 Vorlagen, Zufallsregeln, Blätter), Fibonacci-Wort und -Schneeflocke.
- Bäume: `\pythagorastree`, `\fractaltree`; `\phyllotaxis`.
- Zufallsfraktale: `\fractalprofile`, `\fractallandscape`.
- Bibliotheken (`\usetikzfractallibrary{…}` oder Paketoption):
  - `zoom`: `\fractalzoom`, `\mandelbrotjulia`, `\juliamap`,
    `\fractalanimation`
  - `3d`: `\mengersponge`, `\cubefractal`, `\sierpinskitetrahedron`,
    `\sierpinskipyramid`, `\sierpinskioctahedron`, `\hilbertspacecurve`,
    `\spacelsystem`
  - `kleinian`: `\inversionfractal`, `\schottkycircles`,
    `\kleinianlimitset`, `\trianglegroup`
  - `dimension`: `\boxcounting`, `\boxcountingplot`, `\boxcountingtable`
  - `worksheet`: `\fractalsteps`, `\fractaltable`, `\orbittable` (Lösungen
    mit `\hhgymset{solutions}`)
- Kennzahlen (Dimension, Länge, Fläche …) mit `\fractalValue`.

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`. Jede Figur
wird in `\jobname-fr<n>.tex` (ggf. mit PNG) zwischengespeichert; danach reicht
auch `pdflatex` ohne `-shell-escape`. Einfache Fraktale rechnet das Paket dann
sogar ohne Cache direkt in TeX (`engine=tex`).

Geändert gegenüber 0.1: Das Newton-Verfahren rechnet ohne `power` jetzt mit
`z^3-1`.

Dateien: hhgym-fractal.sty, hhgym-fractal.lua, hhgym-fractal-tex.tex, je Bibliothek
hhgymfractallibrary<name>.code.tex und hhgym-fractal-<name>.lua; Doku deutsch
(hhgym-fractal-doc-de.tex/.pdf) und englisch (hhgym-fractal-doc-en.tex/.pdf) mit
gemeinsamem Inhalt hhgym-fractal-doc-body.tex und hhgym-fractal-doc-libs.tex, Titelbild
hhgym-fractal-doc-titlepic.tex, hhgym-doc.sty v1.1 (nur für die Doku).

Lizenz: LPPL 1.3c oder später.
