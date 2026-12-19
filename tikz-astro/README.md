# tikz-astro 0.4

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
- Bibliothek `radiation`: Planck-Kurven (Wellenlänge, Frequenz) mit
  Maximum und sichtbarem Bereich, Rayleigh-Jeans und Wien mit
  Gültigkeitsbereich, Wien, Stefan-Boltzmann, Linienprofile (Gauß, Lorentz,
  Voigt), Doppler, Lambert-Beer, zusammengesetzte Spektren mit Absorptions-
  und Emissionslinien (Daten aus pgf-spectra) und SED, Quasarspektren
  (Vorlage nach dem SDSS-Komposit, Lyman-α-Wald, Ruhesystem-Achse),
  Absorptionssysteme (interstellar mit DIBs und Staubrötung, intergalaktisch
  bis zum Gunn-Peterson-Trog, intervenierend mit eigenem z, beliebige Ionen
  mit Säulendichte, DLA, BAL-Tröge; Atomdaten nach Morton 2003),
  Wachstumskurve, Farbbänder, Farben von
  Schwarzkörpern, zweite Achse in Frequenz, Energie oder Wellenzahl

```latex
\usepackage[sky,radiation]{tikz-astro}   % oder \usetikzastrolibrary{sky,radiation}
```

Geplant: Bibliotheken orbits, stars, lightcurves, galaxies, cosmology,
compact, solar.

Braucht hhgym-base (Ordner `../hhgym-base`), pgfplots, siunitx; die
Bibliothek sky zusätzlich tikz-sphere (`../tikz-sphere`), die Bibliothek
radiation pgf-spectra (TeX Live, ab 3.0.1).
Übersetzen: lualatex (empfohlen) oder pdflatex -shell-escape.
Dokumentation: tikz-astro-doc-de.pdf, tikz-astro-doc-en.pdf.
Lizenz: LPPL 1.3c oder später.
