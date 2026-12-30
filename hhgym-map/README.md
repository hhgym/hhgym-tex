# hhgym-map

**Landkarten und Globen in über dreißig Entwürfen, gezeichnet aus freien Kartendaten.**

Eine Kugel lässt sich nicht verzerrungsfrei auf ein Blatt legen. Darum gibt es
so viele Kartennetzentwürfe, und darum lohnt es sich, sie zu vergleichen.
hhgym-map zeichnet dieselbe Karte in jedem dieser Entwürfe, vom Mercator-Netz
bis zum Dymaxion-Ikosaeder, und als Globus in Parallel- oder
Zentralperspektive. Zu jedem Entwurf gibt es auf Wunsch Konstruktionsskizze,
Formeln und Verzerrungsbild.

Die Karte baut man aus Schichten auf: Meer, Land, Flüsse, Grenzen, Gradnetz,
Städte. Darauf liegen Großkreise und Loxodromen, Entfernungskreise, die
Tag-Nacht-Grenze zu einem beliebigen Datum oder die Ränder der Erdplatten.
Entfernungen, Kurswinkel und Flächen misst das Paket auf der Kugel.

Themenkarten färben Länder nach Zahlen ein, physische Karten zeigen Höhen und
Tiefen, weitere Schichten Klima, Zeitzonen, Strömungen, Winde und historische
Grenzen. Drei Bibliotheken ergänzen Uhrzeiten rund um die Welt, Höhenprofile und
Sichtlinien im Gelände sowie Kartenkunde mit UTM-Gitter und Missweisung. Für den
Unterricht gibt es stumme Karten und Ortsquiz mit Lösungen. Alle Kartendaten
liegen dem Paket bei.

## Dokumentation

- Deutsch: [hhgym-map-doc-de.pdf](hhgym-map-doc-de.pdf)
- English: [hhgym-map-doc-en.pdf](hhgym-map-doc-en.pdf)

## Laden

```latex
\usepackage{hhgym-map}
\usepackage[timezones,terrain]{hhgym-map}   % oder gleich mit Bibliotheken
\hhgymuselibrary{map}{cartography}   % oder später in der Präambel
```

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`. Ergebnisse
werden zwischengespeichert; danach reicht auch `pdflatex` ohne
`-shell-escape`.

## Bibliotheken

| Bibliothek | Inhalt |
|---|---|
| `timezones` | Uhrzeiten weltweit, Weltuhr, Zeitbänder, Sommerzeit, Datumsgrenze, Flugzeiten |
| `terrain` | Höhen, Höhenprofile (auch aus GPX), Sichtlinien, Höhenlinien, Geländebilder mit Schummerung |
| `cartography` | Koordinaten, UTM, Missweisung, Windrose, Antipoden, wahre Größe, Horizont |

## Benötigt

| Paket | wofür |
|---|---|
| [hhgym-base](../hhgym-base/) | gemeinsame Basis der Sammlung, wird selbst geladen |
| [hhgym-cas](../hhgym-cas/) | Rechenmodule der Sammlung, wird selbst geladen |
| [hhgym-astro](../hhgym-astro/) | Sonnenstand und Zeitzonen; muss installiert sein, wird nicht geladen |
| TikZ | zeichnet alles |
| amsmath, array | Formeln und Tabellen |
| graphicx | nur für die Bibliothek `terrain` |
| animate | nur für Animationen |
| [hhgym-sphere](../hhgym-sphere/) | wahlweise |

## Daten

Natural Earth (gemeinfrei), ETOPO (NOAA, gemeinfrei), Köppen-Geiger nach Rubel
u. a. 2017, Plattengrenzen aus pst-geo (LPPL). Historische Grenzen:
`hhgym-map-data-clio*.lua` aus Cliopatria
([Seshat Global History Databank](https://github.com/Seshat-Global-History-Databank/cliopatria),
CC BY 4.0; verändert: einzelne Jahre ausgewählt, vereinfacht),
`hhgym-map-data-ohm*.lua` aus [OpenHistoricalMap](https://www.openhistoricalmap.org)
(gemeinfrei, CC0). Die GPL-lizenzierten Karten von historical-basemaps liegen
nicht bei, lassen sich aber als GeoJSON-Datei einlesen
(`\mapHistorical[file=...]`).

Zeitzonen: Regeln der IANA-Datenbank 2026f (gemeinfrei). Höhenraster
`hhgym-map-dem-world/-europe/-centraleurope.dat`: gemittelt aus den Terrain Tiles
von Mapzen/Tilezen (ETOPO1, GMTED2010, SRTM; gemeinfrei). Höhenraster
`hhgym-map-dem-harz/-zugspitze/-matterhorn/-elbe/-berlin.dat`: Ausschnitte aus
Copernicus GLO-90, produced using Copernicus WorldDEM-90 © DLR e.V. 2010-2014 and
© Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the
European Union and ESA; all rights reserved. Erdmagnetfeld: World Magnetic Model
2025 (NOAA und British Geological Survey, gemeinfrei).

## Rechenmodule

Reines Lua, geladen mit `require("hhgym-map-calc-…")`:

| Datei | Inhalt |
|---|---|
| `hhgym-map-calc-dem.lua` | Höhenraster lesen (eigenes Format, SRTM, GeoTIFF, ESRI ASCII), Höhe an einem Punkt, GPX- und CSV-Wege |
| `hhgym-map-calc-geodesy.lua` | UTM und Meldegitter (WGS 84), Meridiankonvergenz, Erdmagnetfeld (WMM2025), Horizont |

## Herkunft und Lizenz

pst-geo von Manuel Luque, Giuseppe Matarazzo und Herbert Voß. Die Ideen sind
für TikZ neu umgesetzt, ohne PSTricks-Code; übernommen sind nur die
Plattengrenzen.

Idee und Entwicklung: Marcel Pietschmann und Peter Kreißig,
Heinrich-Hertz-Gymnasium Berlin. Programm und Dokumentation sind mit Hilfe von
[Claude](https://claude.ai) entstanden, dem KI-Assistenten von Anthropic.
Lizenz: LPPL 1.3c oder später.
