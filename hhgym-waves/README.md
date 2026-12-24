# hhgym-waves 0.7

Schwingungen und Wellen mit TikZ, gerechnet aus Wellenlänge, Frequenz,
Geschwindigkeit, Amplitude und Phase. Eigenständige Neuentwicklung.

- Wellen benennen mit `\wavedef`: sinusförmig, Rechteck, Dreieck, Sägezahn,
  gedämpft, Wellenberg (`pulse`), Wellengruppe (`packet`, auch mit Dispersion),
  Überlagerung (`sum`), Reflexion (`reflect`), stehende Welle (`standing`),
  eigener Term (`u={…}`). Angaben mit Einheit wie `440 Hz` sind möglich.
- Umgebung `wavescene` mit Orts- oder Zeitachse; `\drawwave`,
  `\waveSnapshots`, `\waveEnvelope`, `\waveNodes`, `\waveEnd`, `\wavePoint`,
  `\waveMeasure`, `\waveAddition`, `\wavePhasor`, `\waveParticles`,
  `\waveDensity`.
- Werte: `\waveValue`, `\waveRawValue`, `\waveStore` (Wellenlänge, Periode,
  Schwebungsfrequenz, Gruppengeschwindigkeit, Auslenkung an einer Stelle, …).

| Bibliothek | Inhalt |
|---|---|
| `oscillations` | Feder- und Fadenpendel (auch mit großer Auslenkung), Dämpfung, trockene Reibung, erzwungene Schwingung, gekoppelte Schwinger, eigene Bewegungsgleichung: `\waveOscillator`, `\waveSpring`, `\wavePhaseSpace`, `\waveEnergy`, `\waveResonance` |
| `tank` | Wellenwanne: Interferenz von Quellen, Doppelspalt und Gitter, Beugung an Öffnungen und Kanten, Brechung und Totalreflexion, Doppler-Effekt und Machkegel, Huygens, Gangunterschied; Reflexion vor Spaltwänden; Becken mit Hindernissen, festen Rändern und flacher werdendem Wasser; als Wellenfronten, Momentbild, Intensität, Schnitt oder Oberfläche: `\waveTank`, `\waveSection`, `\wavePaths`, `\waveHuygens`, `\waveSurface` |
| `modes` | Eigenschwingungen von Saite, Luftsäule (Auslenkung, Druck, Teilchen), Biegestab, Membran und Platte; Knotenlinien, Chladni-Figuren, gezupfte Saite, Obertöne im Vergleich: `\waveResonator`, `\waveMode`, `\waveOvertones` (lädt `tank`) |
| `signals` | Fourier-Reihen und Spektrum, Amplituden- und Frequenzmodulation, Demodulation, Gleichrichtung, Tiefpass, Abtastung mit Quantisierung und Aliasing, Oszilloskop mit Trigger, Cursorn und XY-Betrieb: `\waveSpectrum`, `\waveSamples`, `\waveScope` |
| `moire` | Überlagerte Linien-, Kreis-, Strahlen-, Zonen- und Punktgitter, Glass-Muster, berechnete Streifen und ihr Abstand: `\waveMoire` |
| `chaos` | Nichtlineare Schwingungen: Duffing-, Van-der-Pol-Schwinger und Doppelpendel, Poincaré-Schnitt, Bifurkationsdiagramm, Lyapunow-Exponent, geneigte Resonanzkurve: `\wavePoincare`, `\waveBifurcation`, `\waveSeparation`, `\waveBentResonance` (lädt `oscillations`) |
| `acoustics` | Schallquellen und Pegel in dB, Pegelskala, Hörfläche mit Kurven gleicher Lautstärke, Schwebungen zum Anhören (WAV), Kundtsches Rohr: `\waveLevels`, `\waveHearing`, `\waveBeatZones`, `\waveSound`, `\waveKundt` (lädt `modes`) |
| `space` | Kugelwellen, Abstandsgesetz, Wasserwellen mit Teilchenbahnen, Erdbebenwellen im Block und durch die Erde (PREM), Laufzeiten, Seismogramm: `\waveSphere`, `\waveInverseSquare`, `\waveWater`, `\waveBlock`, `\waveEarth`, `\waveTravelTimes`, `\waveSeismogram` |
| `data` | Messwerte aus CSV-Dateien zeichnen, auf dem Oszilloskop zeigen, zerlegen und mit Ausgleichskurven vergleichen (Schwingung, Exponentialkurve, Gerade, Spalt, Doppelspalt): `\waveLoad`, `\waveData`, `\waveResiduals` (lädt `signals`) |
| `worksheet` | Zufallsaufgaben mit Bild und Lösungsweg (11 Typen, deutsch und englisch), Lücken, Wertetabellen, Zuordnen, Zeichenpapier: `\waveTask`, `\waveSolution`, `\waveSheet`, `\waveBlank`, `\waveTable`, `\waveMatch`, `\wavePaper` |
| `animation` | Bildfolgen und bewegte Bilder (Paket `animate`): `\waveFrames`, `\waveAnimate` |

```latex
\usepackage[oscillations,modes]{hhgym-waves}  % oder \usetikzwaveslibrary{…}
\begin{wavescene}[length=6]
  \wavedef{A}{wavelength=3, amplitude=0.7}
  \drawwave[members, envelope, time=0.1T]{standing=A, at=6, end=fixed}
  \waveEnd{6}
\end{wavescene}
```

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`. Jeder Befehl
speichert sein Ergebnis in `\jobname-wv<n>.tex`; danach reicht auch `pdflatex`
ohne `-shell-escape`. Farbbilder der Wellenwanne liegen daneben als PNG. Braucht `hhgym-base`.

Wellenoptik gehört zu hhgym-lux.

Doku: `hhgym-waves-doc-de.pdf` (deutsch) und `hhgym-waves-doc-en.pdf` (englisch)
mit gemeinsamem Inhalt in `hhgym-waves-doc-body.tex`.

Lizenz: LPPL 1.3c oder später.
