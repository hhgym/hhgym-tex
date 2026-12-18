# tikz-solarsystem 0.1

Sonnensystem mit TikZ für ein beliebiges Datum: Planetenbahnen (Teil
nördlich/südlich der Ekliptik, Knoten, Apsiden), Planetenorte, Wege über
eine Zeitspanne (auch geozentrisch: Planetenschleifen, Venus-Pentagramm),
Flächensatz, Sichtlinien, Himmelskarte der Ekliptik mit Tierkreis, Zahlen
(helio-/geozentrische Koordinaten, RA/Dec, Elongation, Phase, Umlaufzeiten)
und Tabellen. Neufassung der Ideen von pst-solarsystem, ohne PSTricks-Namen.

Bahnelemente: E. M. Standish (JPL), Tabelle 1800–2050, meist besser als 0,1°.

Übersetzen: lualatex, oder pdflatex -shell-escape (rechnet über texlua;
die Ergebnisse stehen danach in \jobname.hhlc, spätere Läufe ohne
Änderungen brauchen kein -shell-escape mehr).
Benötigt TikZ und hhgym-base (Astronomiekern hhgym-astro.lua).

Dateien: tikz-solarsystem.sty, tikz-solarsystem.lua,
tikz-solarsystem-doc-de.tex/.pdf, hhgym-doc.sty (nur für die Doku).
Lizenz: LPPL 1.3c oder später.
