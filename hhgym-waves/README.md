# hhgym-waves

**Schwingungen und Wellen, gezeichnet aus Wellenlänge, Frequenz und Amplitude.**

Eine Welle hat zwei Bilder: das Momentbild entlang des Weges und das
Zeitdiagramm an einem Ort. Beide werden gern verwechselt. In hhgym-waves
beschreibt man die Welle einmal durch ihre physikalischen Größen und ruft dann
jedes Bild mit einem kurzen Befehl ab. So sieht man, wie beide
zusammengehören.

Wellen lassen sich überlagern und an festen oder losen Enden zurückwerfen.
Stehende Wellen, Schwebungen und Wellengruppen entstehen dabei von selbst,
ebenso Knoten, Bäuche und Einhüllende. Teilchen des Trägers, Verdichtungen und
Zeiger zeigen, was sich bei Quer- und Längswellen wirklich bewegt. Alle Werte
stehen auch als Zahlen bereit.

Die Bibliotheken behandeln Pendel und Resonanz, die Wellenwanne mit
Interferenz und Beugung, Eigenschwingungen von Saiten und Platten,
Fourier-Reihen und Oszilloskop, Akustik, Chaos und Wellen im Raum.
Arbeitsblätter und Animationen runden das Paket ab. Um Licht kümmert sich das
Schwesterpaket hhgym-lux.

## Dokumentation

- Deutsch: [hhgym-waves-doc-de.pdf](hhgym-waves-doc-de.pdf)
- English: [hhgym-waves-doc-en.pdf](hhgym-waves-doc-en.pdf)

## Laden

```latex
\usepackage{hhgym-waves}
\usepackage[oscillations,tank]{hhgym-waves}   % oder gleich mit Bibliotheken
\hhgymuselibrary{waves}{animation}   % oder später in der Präambel
```

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`. Ergebnisse
werden zwischengespeichert; danach reicht auch `pdflatex` ohne
`-shell-escape`.

## Bibliotheken

| Bibliothek | Inhalt |
|---|---|
| `oscillations` | Pendel, Dämpfung, Resonanz, gekoppelte Pendel, Phasenraum |
| `tank` | Interferenz, Doppelspalt, Beugung, Brechung, Doppler-Effekt |
| `modes` | Saiten, Pfeifen, Stäbe, Membranen, Platten |
| `signals` | Fourier-Reihen, Modulation, Abtastung, Oszilloskop |
| `moire` | Muster aus überlagerten Rastern |
| `chaos` | nichtlineare Schwingungen und Chaos |
| `acoustics` | Schallpegel, Hören, Tonleitern |
| `space` | Kugel-, Wasser- und Erdbebenwellen |
| `data` | Messwerte aus Dateien, Anpassung |
| `worksheet` | Aufgaben mit Zufallswerten und Lösungen |
| `animation` | Filmstreifen und Animationen |

## Benötigt

| Paket | wofür |
|---|---|
| [hhgym-base](../hhgym-base/) | gemeinsame Basis der Sammlung, wird selbst geladen |
| [hhgym-cas](../hhgym-cas/) | Rechenmodule der Sammlung, wird selbst geladen |
| TikZ | zeichnet alles |
| amsmath | Beschriftungen |
| animate | für die Bibliothek `animation` |

## Rechenmodule

Reines Lua, geladen mit `require("hhgym-waves-calc-…")`:

| Datei | Inhalt |
|---|---|
| `hhgym-waves-calc-acoustics.lua` | Schallpegel, Kurven gleicher Lautstärke (ISO 226:2003), Hörschwelle, Frequenzgruppe, WAV-Dateien |
| `hhgym-waves-calc-basin.lua` | Wellengleichung auf einem Gitter (finite Differenzen): Becken mit Hindernissen, festen und offenen Rändern, ortsabhängiger Tiefe |
| `hhgym-waves-calc-chaos.lua` | Nichtlineare Schwinger: Duffing, Doppelpendel, Poincaré-Schnitte, Lyapunow-Exponent, Resonanzkurve |
| `hhgym-waves-calc-modes.lua` | Eigenschwingungen: Biegestab mit freien, eingespannten und gestützten Enden, runde Membran, runde Platte mit drei Randarten, freie Rechteckplatte (Ritz-Verfahren), modifizierte Bessel-Funktion I beliebiger Ordnung |
| `hhgym-waves-calc-oscillation.lua` | Schwingungen: gedämpfter und angetriebener Federschwinger (geschlossen), trockene Reibung, Fadenpendel mit beliebiger Auslenkung (Runge-Kutta, genaue Periode über K), eigene Bewegungsgleichung, Resonanz und Phasenverzögerung, gekoppelte Schwinger mit Eigenschwingungen |
| `hhgym-waves-calc-seismic.lua` | Erdbebenwellen: Geschwindigkeiten nach PREM, Strahlen und Laufzeiten von P, S, PcP, ScS, PKP, PKIKP, SKS |
| `hhgym-waves-calc-signals.lua` | Signale: Fourier-Reihen, Linienspektren, diskrete Fourier-Transformation, Spektren von AM und FM, Hüllkurvendetektor, RC-Tiefpass, Quantisierung, Aliasing, Rekonstruktion |
| `hhgym-waves-calc-waves.lua` | Wellenkern ohne Farben und Einheiten, für hhgym-waves und hhgym-lux: fortschreitende Wellen, Wellenberge, Wellengruppen, Reflexion, Überlagerung, Einhüllende, Knoten und Bäuche, Übergang zwischen Medien, Eigenfrequenzen, Schwebung, Dispersion; ebene Felder mehrerer Quellen (komplexe Amplitude), Gangunterschiedshyperbeln, Huygens-Konstruktion, Beugungsfeld hinter Öffnungen einer Wand, Brechung und Totalreflexion an einer Grenze, Feld einer bewegten Quelle, Strahlen bei ortsabhängiger Geschwindigkeit, Doppler-Effekt und Machkegel |

## Herkunft und Lizenz

Neuentwicklung. Verwandte Themen behandeln pst-massspring, pst-chladni,
pst-osci, pst-am und pst-moire. Von ihnen kamen Anregungen, aber kein Code.

Idee und Entwicklung: Marcel Pietschmann und Peter Kreißig,
Heinrich-Hertz-Gymnasium Berlin. Programm und Dokumentation sind mit Hilfe von
[Claude](https://claude.ai) entstanden, dem KI-Assistenten von Anthropic.
Lizenz: LPPL 1.3c oder später.
