# tikz-fractal 0.1

Fraktale mit TikZ. Neufassung der Ideen von pst-fractal (und mehr), ohne
PSTricks-Code und ohne PSTricks-Namen.

- Fluchtzeit-Fraktale: `\mandelbrot`, `\juliaset`, `\escapefractal`
  (Potenzen, Burning Ship, Tricorn, Newton, eigene Formel), glatte Färbung,
  Paletten, Antialiasing; Ergebnis als PNG in echten Koordinaten.
- Dynamische Systeme: `\fractalorbit`, `\bifurcationdiagram`,
  `\cobwebdiagram`, `\henonmap`.
- IFS: `\ifsfractal` (14 fertige Systeme wie Farn, Drachen, Lévy, Vicsek,
  eigene Abbildungen; Punkte, Bild oder Kopien; Moran-Dimension).
- Klassische Mengen: `\cantorset`, `\sierpinskitriangle`,
  `\sierpinskicarpet`, `\kochcurve`, `\kochsnowflake`,
  `\apolloniangasket`.
- L-Systeme (`\lsystem`, 21 Vorlagen), Fibonacci-Wort und -Schneeflocke.
- Bäume: `\pythagorastree`, `\fractaltree`; `\phyllotaxis`.
- Zufallsfraktale: `\fractalprofile`, `\fractallandscape`.
- Kennzahlen (Dimension, Länge, Fläche …) mit `\fractalValue`.

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`. Jede Figur
wird in `\jobname-fr<n>.tex` (ggf. mit PNG) zwischengespeichert; danach reicht
auch `pdflatex` ohne `-shell-escape`.

Dateien: tikz-fractal.sty, tikz-fractal.lua, Doku deutsch
(tikz-fractal-doc-de.tex/.pdf) und englisch (tikz-fractal-doc-en.tex/.pdf) mit
gemeinsamem Inhalt tikz-fractal-doc-body.tex, Titelbild
tikz-fractal-doc-titlepic.tex, hhgym-doc.sty v1.1 (nur für die Doku).

Lizenz: LPPL 1.3c oder später.
