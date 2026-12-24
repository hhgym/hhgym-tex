# hhgym-geo 0.3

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
  historische Grenzen vom Jahr 1 bis 1994 (Cliopatria oder OpenHistoricalMap,
  auch eigene GeoJSON-Dateien).
- Städte (rund 1250, mit deutschen Namen), Punkte, Beschriftungen,
  TikZ-Koordinaten `(map-Name)`; Orthodromen, Loxodromen, Großkreise,
  Entfernungskreise, Kugelkappen, Polygone.
- Tag-Nacht-Grenze mit Dämmerung, Weg des Sonnenbildpunkts (Analemma),
  Sonnenstand an einem Ort, Plattengrenzen.
- Arbeitsblätter: stumme Karten, Ortsquiz mit Lösungsliste, Lösungsschalter
  über `\hhgymset{solutions}`; Animationen (Paket animate).
- Zusammenspiel: Karte auf der Kugel von hhgym-sphere, Finsterniskarten von
  hhgym-astro.

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`. Jede Karte
wird in `\jobname-map<n>.tex` zwischengespeichert; danach reicht auch
`pdflatex` ohne `-shell-escape`. Unter pdflatex wird jede Karte sofort als
PDF-Formular ausgegeben, so dass auch mehrere große Karten auf eine Seite passen.

Dateien: hhgym-geo.sty, hhgym-geo.lua, hhgym-geo-proj.lua, hhgym-geo-thematic.lua,
hhgym-geo-physical.lua, hhgym-geo-data-*.lua, Doku hhgym-geo-doc-de/en.tex/.pdf
(mit hhgym-geo-doc-*.tex).

Daten: Natural Earth (gemeinfrei), ETOPO (NOAA, gemeinfrei), Köppen-Geiger nach
Rubel u. a. 2017, Plattengrenzen aus pst-geo (LPPL). Historische Grenzen:
hhgym-geo-data-clio*.lua aus Cliopatria (Seshat Global History Databank,
https://github.com/Seshat-Global-History-Databank/cliopatria, CC BY 4.0;
verändert: einzelne Jahre ausgewählt, vereinfacht), hhgym-geo-data-ohm*.lua aus
OpenHistoricalMap (https://www.openhistoricalmap.org, gemeinfrei, CC0).
Die GPL-lizenzierten Karten von historical-basemaps liegen nicht bei, lassen
sich aber als GeoJSON-Datei einlesen (`\mapHistorical[file=...]`).
Lizenz des Pakets: LPPL 1.3c oder später.
