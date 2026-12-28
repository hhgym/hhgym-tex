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
\usetikzwaveslibrary{animation}   % oder später in der Präambel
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

## Herkunft und Lizenz

Neuentwicklung. Verwandte Themen behandeln pst-massspring, pst-chladni,
pst-osci, pst-am und pst-moire. Von ihnen kamen Anregungen, aber kein Code.

Idee und Entwicklung: Marcel Pietschmann und Peter Kreißig,
Heinrich-Hertz-Gymnasium Berlin. Programm und Dokumentation sind mit Hilfe von
[Claude](https://claude.ai) entstanden, dem KI-Assistenten von Anthropic.
Lizenz: LPPL 1.3c oder später.
