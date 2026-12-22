# tikz-waves 0.3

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
| `tank` | Wellenwanne: Interferenz von Quellen, Doppelspalt und Gitter, Beugung an Öffnungen und Kanten, Brechung und Totalreflexion, Doppler-Effekt und Machkegel, Huygens, Gangunterschied; als Wellenfronten, Momentbild, Intensität, Schnitt oder Oberfläche: `\waveTank`, `\waveSection`, `\wavePaths`, `\waveHuygens`, `\waveSurface` |

```latex
\usepackage[oscillations,tank]{tikz-waves}  % oder \usetikzwaveslibrary{…}
\begin{wavescene}[length=6]
  \wavedef{A}{wavelength=3, amplitude=0.7}
  \drawwave[members, envelope, time=0.1T]{standing=A, at=6, end=fixed}
  \waveEnd{6}
\end{wavescene}
```

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`. Jeder Befehl
speichert sein Ergebnis in `\jobname-wv<n>.tex`; danach reicht auch `pdflatex`
ohne `-shell-escape`. Farbbilder der Wellenwanne liegen daneben als PNG. Braucht `hhgym-base`.

Geplante Bibliotheken: Eigenschwingungen, Signale,
Moiré, Arbeitsblätter. Wellenoptik gehört zu tikz-lux.

Doku: `tikz-waves-doc-de.pdf` (deutsch) und `tikz-waves-doc-en.pdf` (englisch)
mit gemeinsamem Inhalt in `tikz-waves-doc-body.tex`.

Lizenz: LPPL 1.3c oder später.
