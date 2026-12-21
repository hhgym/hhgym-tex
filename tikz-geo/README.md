# tikz-geo 0.2

Weltkarten, Kartennetzentwürfe und Globen mit TikZ. Neufassung der Ideen von
pst-geo, ohne PSTricks-Code und ohne PSTricks-Namen.

- Umgebung `mapscene` mit über 30 Entwürfen (Mercator, Robinson, Mollweide,
  Equal Earth, Winkel-Tripel, Kegel- und Azimutalentwürfe, Globus,
  Perspektive, Goode und andere unterbrochene Entwürfe, Dymaxion …), freiem
  Mittelmeridian, Ausschnitten (`region`) und automatischer Datenauflösung.
- Entwürfe erklärt: Konstruktionsskizze (Kugel mit Zylinder, Kegel, Ebene oder
  Ikosaeder und Projektionsstrahlen), Formeln, Eigenschaften, Steckbriefe,
  Tissotsche Indikatrix mit Zahlenwerten, Verzerrungskarten, Vergleichstabelle.
- Land, Meer, Seen, Flüsse, Küsten, Grenzen; Länder (deutsche/englische Namen,
  ISO-Codes, Kontinente, politisch eingefärbt); Verwaltungsgebiete aller Länder.
- Themenkarten: Flächenfärbung (Einwohner, Dichte, BIP, Einkommen … oder eigene
  Daten/CSV), Legende, Kreis- und Säulendiagramme, proportionale Symbole.
- Physische Karten: Höhen- und Tiefenschichten, Gipfel, Namen; Klimazonen
  (Köppen-Geiger, Beleuchtungszonen), Zeitzonen, Meeresströmungen, Windgürtel,
  historische Grenzen 1815–1994.
- Städte (rund 1250, mit deutschen Namen), Punkte, Beschriftungen,
  TikZ-Koordinaten `(map-Name)`; Orthodromen, Loxodromen, Großkreise,
  Entfernungskreise, Kugelkappen, Polygone.
- Tag-Nacht-Grenze mit Dämmerung, Weg des Sonnenbildpunkts (Analemma),
  Sonnenstand an einem Ort, Plattengrenzen.
- Arbeitsblätter: stumme Karten, Ortsquiz mit Lösungsliste, Lösungsschalter
  über `\hhgymset{solutions}`; Animationen (Paket animate).
- Zusammenspiel: Karte auf der Kugel von tikz-sphere, Finsterniskarten von
  tikz-astro.

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`. Jede Karte
wird in `\jobname-map<n>.tex` zwischengespeichert; danach reicht auch
`pdflatex` ohne `-shell-escape`. Unter pdflatex wird jede Karte sofort als
PDF-Formular ausgegeben, so dass auch mehrere große Karten auf eine Seite passen.

Dateien: tikz-geo.sty, tikz-geo.lua, tikz-geo-proj.lua, tikz-geo-thematic.lua,
tikz-geo-physical.lua, tikz-geo-data-*.lua, Doku tikz-geo-doc-de/en.tex/.pdf
(mit tikz-geo-doc-*.tex).

Daten: Natural Earth (gemeinfrei), ETOPO (NOAA, gemeinfrei), Köppen-Geiger nach
Rubel u. a. 2017, Plattengrenzen aus pst-geo (LPPL). Die historischen Grenzen
(tikz-geo-data-hist*.lua) stammen aus historical-basemaps und stehen unter der
GNU GPL 3.0.
Lizenz des Pakets: LPPL 1.3c oder später.
