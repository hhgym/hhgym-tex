# tikz-lux 0.6

Strahlen- und Wellenoptik mit TikZ. Eigenständige Neuentwicklung; Anregungen kommen von
pst-optic, pst-optexp, pst-lens, tikz-optics und optikz.

- Szene: Umgebung `luxscene` (optische Achse, Umgebungsstoff, Wellenlänge,
  Vorzeichen, übertriebene Dispersion).
- Bauteile: `\luxLens` (ideal oder echt aus Radien, Glas oder Brennweite, auch
  asphärisch), `\luxMirror` (eben, hohl, erhaben, parabolisch), `\luxPrism`,
  `\luxPlate`, `\luxBall`, `\luxMedium`, `\luxInterface`, `\luxAperture`,
  `\luxScreen`; dazu `\luxAxis`, `\luxDim`.
- Strahlen: `\luxRay`, `\luxBeam` mit Brechung, Totalreflexion, Teilreflexion
  nach Fresnel, weißem Licht und Winkelangaben.
- Bildkonstruktion: `\luxObject` (auch virtuell), `\luxImage` (auch durch mehrere
  Linsen), `\luxPreimage` (vom Bild zurück zum Urbild).
- Werte: `\luxValue`, `\luxRawValue`, `\luxStore` (Bildweite, Maßstab, Winkel,
  …) und Formeln ohne Szene mit `\luxCalc`; Farben mit `\luxDefineColor`.
- Bibliothek `instruments`: `\luxLoupe`, `\luxMicroscope`, `\luxTelescope` (Kepler,
  Galilei, Newton, Cassegrain), `\luxEye` (Fehlsichtigkeit, Brille), `\luxCamera`,
  `\luxProjector`, `\luxFiber`, `\luxMagnifier` (Lupeneffekt), `\luxEyeSymbol`.
- Bibliothek `phenomena`: `\luxRaindrop`, `\luxRainbow`, `\luxMirage`,
  `\luxAberration`, `\luxShadow`, `\luxApparentDepth`.
- Bibliothek `waves`: `\luxDiffraction` (Spalte, Lochblende, Kante; Fern- und
  Nahfeld), `\luxGrating`, `\luxWaveField`, `\luxHuygens`, `\luxThinFilm`,
  `\luxFilmColors`, `\luxNewtonRings`, `\luxInterferometer`.
- Bibliothek `polarization`: `\luxPolarization` (Kette aus Polarisatoren und Platten),
  `\luxPolarizationState`, `\luxMalus`, `\luxBrewster`, `\luxReflectance`,
  `\luxBirefringence`.
- Bibliothek `color`: Farbe aus gemessenen oder berechneten Spektren mit `\luxSpectrum`,
  `\luxFilter`, `\luxColorOf`; dazu `\luxSpectrumPlot`, `\luxColorPatch`,
  `\luxChromaticity`, `\luxEyeCurves`, `\luxColorSteps`, `\luxColorMix`.
- Bibliothek `setup`: Versuchsaufbauten in der Umgebung `luxsetup` mit `\luxDevice`
  (über 70 Geräte, richten sich selbst aus), `\luxLink` (Strahlen, Fasern, Drähte),
  `\luxGroup`, `\luxNewDevice`, `\luxUseDevice`.
- Bibliothek `worksheet`: `\luxTask` und `\luxSheet` (15 Aufgabentypen mit Zufallswerten),
  `\luxSolution` (Rechenweg), `\luxBlank`, `\luxPaper`.
- Bibliothek `animation`: `\luxFrames` (Bildfolge), `\luxAnimate` (Animation im PDF).

```latex
\usepackage[instruments,phenomena,waves,polarization,color,setup,worksheet,animation]{tikz-lux}   % Bibliotheken nach Bedarf
\begin{luxscene}[axis={-6}{5}]
  \luxLens[name=L, f=2, focal points]{0}
  \luxObject[name=G]{-5}
  \luxImage[principal rays]{L}{G}
\end{luxscene}
```

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`. Jeder Befehl
wird in `\jobname-lx<n>.tex` zwischengespeichert; danach reicht auch
`pdflatex` ohne `-shell-escape`. Braucht `hhgym-base`.

Doku: `tikz-lux-doc-de.pdf` (deutsch) und `tikz-lux-doc-en.pdf` (englisch) mit
gemeinsamem Inhalt in `tikz-lux-doc-body.tex`.

Lizenz: LPPL 1.3c oder später.
