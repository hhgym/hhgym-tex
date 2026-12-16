# tikz-geo 0.1

Weltkarten, Kartennetzentwürfe und Globen mit TikZ. Neufassung der Ideen von
pst-geo, ohne PSTricks-Code und ohne PSTricks-Namen.

- Umgebung `worldmap` mit 26 Entwürfen (Mercator, Robinson, Mollweide, Equal
  Earth, Winkel-Tripel, Kegel- und Azimutalentwürfe, Globus, Perspektive …),
  freiem Mittelmeridian, Ausschnitten (`region`) und zwei Auflösungen.
- Land, Meer, Seen, Flüsse, Küsten, Grenzen; Länder (deutsche/englische Namen,
  ISO-Codes, Kontinente, politisch eingefärbt); Bundesländer, österr. Länder,
  Schweizer Kantone, US-Staaten u. a.
- Städte (rund 1250, mit deutschen Namen), Punkte, Beschriftungen,
  TikZ-Koordinaten `(map-Name)`.
- Orthodromen, Loxodromen, Großkreise, Entfernungskreise (Erdbebenwellen),
  Kugelkappen, Polygone, Tissotsche Indikatrix, Wendekreise.
- Tag-Nacht-Grenze mit Dämmerung für Datum und Uhrzeit, Plattengrenzen.
- Entfernungen und Kurse (`\mapDistance`, `\mapMeasure`, `\mapValue`),
  Maßstabsleiste.

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`. Jede Karte
wird in `\jobname-map<n>.tex` zwischengespeichert; danach reicht auch
`pdflatex` ohne `-shell-escape`. Unter pdflatex ist der Speicher pro Seite
begrenzt (etwa 100 000 Kartenpunkte).

Dateien: tikz-geo.sty, tikz-geo.lua, tikz-geo-data-{110m,50m,places,states,plates}.lua,
tikz-geo-doc-de.tex/.pdf, hhgym-doc.sty (nur für die Doku).

Daten: Natural Earth (gemeinfrei); Plattengrenzen aus pst-geo (LPPL).
Lizenz: LPPL 1.3c oder später.
