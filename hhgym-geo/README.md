# hhgym-geo

**Landkarten und Globen in über dreißig Entwürfen, gezeichnet aus freien Kartendaten.**

Eine Kugel lässt sich nicht verzerrungsfrei auf ein Blatt legen. Darum gibt es
so viele Kartennetzentwürfe, und darum lohnt es sich, sie zu vergleichen.
hhgym-geo zeichnet dieselbe Karte in jedem dieser Entwürfe, vom Mercator-Netz
bis zum Dymaxion-Ikosaeder, und als Globus in Parallel- oder
Zentralperspektive. Zu jedem Entwurf gibt es auf Wunsch Konstruktionsskizze,
Formeln und Verzerrungsbild.

Die Karte baut man aus Schichten auf: Meer, Land, Flüsse, Grenzen, Gradnetz,
Städte. Darauf liegen Großkreise und Loxodromen, Entfernungskreise, die
Tag-Nacht-Grenze zu einem beliebigen Datum oder die Ränder der Erdplatten.
Entfernungen, Kurswinkel und Flächen misst das Paket auf der Kugel.

Themenkarten färben Länder nach Zahlen ein, physische Karten zeigen Höhen und
Tiefen, weitere Schichten Klima, Zeitzonen, Strömungen, Winde und historische
Grenzen. Für den Unterricht gibt es stumme Karten und Ortsquiz mit Lösungen.
Alle Kartendaten liegen dem Paket bei; ihre Quellen nennt.

## Dokumentation

- Deutsch: [hhgym-geo-doc-de.pdf](hhgym-geo-doc-de.pdf)
- English: [hhgym-geo-doc-en.pdf](hhgym-geo-doc-en.pdf)

## Laden

```latex
\usepackage{hhgym-geo}
```

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`. Ergebnisse
werden zwischengespeichert; danach reicht auch `pdflatex` ohne
`-shell-escape`.

## Benötigt

| Paket | wofür |
|---|---|
| [hhgym-base](../hhgym-base/) | gemeinsame Basis der Sammlung, wird selbst geladen |
| TikZ | zeichnet alles |
| amsmath, array | Formeln und Tabellen |
| animate | nur für Animationen |
| [hhgym-sphere](../hhgym-sphere/), [hhgym-astro](../hhgym-astro/) | wahlweise |

## Daten

Natural Earth (gemeinfrei), ETOPO (NOAA, gemeinfrei), Köppen-Geiger nach Rubel
u. a. 2017, Plattengrenzen aus pst-geo (LPPL). Historische Grenzen:
`hhgym-geo-data-clio*.lua` aus Cliopatria
([Seshat Global History Databank](https://github.com/Seshat-Global-History-Databank/cliopatria),
CC BY 4.0; verändert: einzelne Jahre ausgewählt, vereinfacht),
`hhgym-geo-data-ohm*.lua` aus [OpenHistoricalMap](https://www.openhistoricalmap.org)
(gemeinfrei, CC0). Die GPL-lizenzierten Karten von historical-basemaps liegen
nicht bei, lassen sich aber als GeoJSON-Datei einlesen
(`\mapHistorical[file=...]`).

## Herkunft und Lizenz

pst-geo von Manuel Luque, Giuseppe Matarazzo und Herbert Voß. Die Ideen sind
für TikZ neu umgesetzt, ohne PSTricks-Code; übernommen sind nur die
Plattengrenzen.

Idee und Entwicklung: Marcel Pietschmann und Peter Kreißig,
Heinrich-Hertz-Gymnasium Berlin. Programm und Dokumentation sind mit Hilfe von
[Claude](https://claude.ai) entstanden, dem KI-Assistenten von Anthropic.
Lizenz: LPPL 1.3c oder später.
