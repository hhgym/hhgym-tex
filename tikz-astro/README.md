# tikz-astro 0.1

Astronomie und Astrophysik mit TikZ und pgfplots für den Unterricht.

- Größen mit Einheiten (`1.2 Msun`, `70 km/(s Mpc)`), Umrechnung mit
  Dimensionsprüfung, Satz mit siunitx
- Naturkonstanten (CODATA 2018, SI 2019) und Nominalwerte (IAU 2015 B3)
  mit Formelzeichen, Namen und Quelle
- Himmelskörper als Objekte (`\astroobject`), abgeleitete Größen
- Modellkurven und Kurvenscharen in pgfplots-Achsen (`\addastroplot`),
  Gültigkeitsbereiche, Achsenbeschriftungen aus dem Modell
- Messdaten aus CSV-Dateien und reproduzierbare synthetische Messwerte
  (`\astrodata`, `\addastrodata`)
- Anpassung an Messwerte (Levenberg-Marquardt) mit Fehlern, χ², Residuen
- Bibliothek `sky`: Himmelskugel mit Horizont- und Äquatorsystem (früher
  tikz-eqhz; Befehle `\eqhz…` heißen jetzt `\sky…`)

```latex
\usepackage[sky]{tikz-astro}   % oder \usetikzastrolibrary{sky}
```

Geplant: Bibliotheken radiation, orbits, stars, lightcurves, galaxies,
cosmology, compact, solar.

Braucht hhgym-base (Ordner `../hhgym-base`), pgfplots, siunitx; die
Bibliothek sky zusätzlich tikz-sphere (`../tikz-sphere`).
Übersetzen: lualatex (empfohlen) oder pdflatex -shell-escape.
Dokumentation: tikz-astro-doc-de.pdf, tikz-astro-doc-en.pdf.
Lizenz: LPPL 1.3c oder später.
