# tikz-lux 0.1

Strahlenoptik mit TikZ. Eigenständige Neuentwicklung; Anregungen kommen von
pst-optic, pst-optexp, tikz-optics und optikz.

- Szene: Umgebung `luxscene` (optische Achse, Umgebungsstoff, Wellenlänge,
  Vorzeichen, übertriebene Dispersion).
- Bauteile: `\luxLens` (ideal oder echt aus Radien, Glas oder Brennweite, auch
  asphärisch), `\luxMirror` (eben, hohl, erhaben, parabolisch), `\luxPrism`,
  `\luxPlate`, `\luxBall`, `\luxMedium`, `\luxInterface`, `\luxAperture`,
  `\luxScreen`; dazu `\luxAxis`, `\luxDim`.
- Strahlen: `\luxRay`, `\luxBeam` mit Brechung, Totalreflexion, Teilreflexion
  nach Fresnel, weißem Licht und Winkelangaben.
- Bildkonstruktion: `\luxObject`, `\luxImage` (auch durch mehrere Linsen).
- Werte: `\luxValue`, `\luxRawValue`, `\luxStore` (Bildweite, Maßstab, Winkel,
  …) und Formeln ohne Szene mit `\luxCalc`; Farben mit `\luxDefineColor`.

```latex
\usepackage{tikz-lux}
\begin{luxscene}[axis={-6}{5}]
  \luxLens[name=L, f=2, focal points]{0}
  \luxObject[name=G]{-5}
  \luxImage[principal rays]{L}{G}
\end{luxscene}
```

Geplant sind Bibliotheken für Instrumente, Naturphänomene, Wellenoptik,
Versuchsaufbauten, Polarisation, Farbe und Arbeitsblätter.

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`. Jeder Befehl
wird in `\jobname-lx<n>.tex` zwischengespeichert; danach reicht auch
`pdflatex` ohne `-shell-escape`. Braucht `hhgym-base`.

Doku: `tikz-lux-doc-de.pdf` (deutsch) und `tikz-lux-doc-en.pdf` (englisch) mit
gemeinsamem Inhalt in `tikz-lux-doc-body.tex`.

Lizenz: LPPL 1.3c oder später.
