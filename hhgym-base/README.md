# hhgym-base – gemeinsame Basis der Pakete der Sammlung hhgym-tex

Wird von den Paketen selbst geladen; Nutzerinnen und Nutzer brauchen nur den
Ordner im TeX-Suchpfad (wie die übrigen Paketordner). Gerechnet wird mit
[hhgym-cas](../hhgym-cas/), das ebenfalls im Suchpfad liegen muss.

Gemeinsame Einstellungen für alle Pakete (in der Präambel oder im Dokument,
wirken bis zum Ende der Gruppe):

```latex
\hhgymset{language=auto}   % auto (folgt babel), de oder en
\hhgymset{solutions=true}  % Lösungen zeigen; \hhgymIfSolutions{mit}{ohne}
\hhgymset{print=bw}        % alle Farben als Graustufen (xcolor), print=color zurück
\tikzset{hhgym hidden/.style={densely dotted}}  % verdeckte Linien aller Pakete
```

| Datei | Inhalt |
|---|---|
| `hhgym-base.sty` | Brücke zwischen TeX und den Lua-Rechenkernen: LuaLaTeX rechnet direkt, pdfLaTeX über `texlua` (mit `-shell-escape`), sonst aus dem Cache eines früheren Laufs (MD5-Prüfung, Kopfzeile `\hhgymcachedhash{…}`) |
| `hhgym-base.lua` | Optionen zerlegen (`trim`, `splittop`, `stripbraces`, `parse`), Ausdrücke auswerten (`eval`, `mathenv`), `bool`, Zahlformat `fmt`, Listen und Texte (`text`, `items`, `groups`, `join`, `concat`, `strings`, `multiples`), Warnungen, Cache-Kopfzeile |
| `hhgym-base-png.lua` | PNG-Dateien schreiben (Farbkarten, Fraktale) |
| `hhgym-base-view.lua` | gemeinsame 3D-Ansicht: Blickrichtung aus Azimut und Höhe (Bildachsen rechts/oben/zum Betrachter), Parallel- und Zentralprojektion, Umrechnung der tikz-3dplot-Winkel, `view={az}{el}` lesen (`View.angles`), Übergabe an luadraw (`View.luadraw` → `viewdir={az, 90-el}`) |
| `hhgym-base-curves.lua` | Kurvenkern: ebene Parameterkurven abtasten, Ableitungen, Tangente, Krümmung und Krümmungsmittelpunkt, Evolute, Abschneiden am Rechteck, Rollkurven (Hypo-/Epitrochoiden, Zahnstange); Kurvenstücke mit Ableitungen bis zur Ordnung 4 und Bogenlänge, abgeleitete Kurven (Evolvente, Parallel-, Fußpunkt-, Radialkurve, Inversion, Konchoide, Kaustik), Hüllkurven, implizite Kurven, Bézier-Ausgabe, Scheitel, Wendepunkte, Spitzen, Schnittpunkte, Fläche, Frenet-Dreibein; genutzt von hhgym-curves, hhgym-conics und hhgym-spirograph |
| `hhgym-base-csg.lua` | Boolesche Operationen mit Polyedern (Vereinigung, Durchschnitt, Differenz), Halbraumschnitte mit Schnittfläche, Durchdringungskurven, Zerlegung ebener Vielecke mit Löchern in konvexe Stücke; genutzt von hhgym-solids und hhgym-descriptive |
| `hhgym-base-units.lua` | Einheiten und Konstanten: Größen wie `1.2 Msun` oder `70 km/(s Mpc)` lesen, Dimensionsprüfung, Umrechnung, siunitx-Einheiten; Naturkonstanten (CODATA 2018, SI 2019) und Nominalwerte für Sonne, Erde, Jupiter (IAU 2015 B3); Referenzobjekte |
| `hhgym-base-plot.lua` | Ausgabe für pgfplots: Funktionen abtasten (auch logarithmisch, mit Lücken an Polstellen), `\addplot`-Koordinaten, Messpunkte mit Fehlerbalken, CSV lesen und schreiben |
| `hhgym-base-dataset.lua` | Zeilen einer Tabelle auswählen: Bedingungen, Terme aus Spalten, Sortieren, Zufallsstichprobe; genutzt von hhgym-astro und hhgym-stochastics |
| `hhgym-base-model.lua` | Modellregister: Modelle mit Parametern, Einheiten, Formel, Art (exakt, Näherung, empirisch, numerisch), Gültigkeitsbereich und Quelle |
| `hhgym-base-projection.lua` | Netzentwürfe der ganzen Kugel (Hammer, Mollweide, Plattkarte); genutzt von hhgym-map und hhgym-astro |
| `hhgym-base-resultlines.lua` | lange Ergebnisse von `\hhgym@luacall` für pdfLaTeX in Zeilen teilen |
| `hhgym-base-regions.lua` | Bereiche zwischen geschlossenen Kurven (Ellipsen, Vielecke, abgerundete Rechtecke, glatte Kurven, Bézierpfade): Zerlegung in Bögen, Rand beliebiger Verknüpfungen ohne Clipping, Flächeninhalt, zusammenhängende Stücke, freieste Stelle für Beschriftungen, Verteilung mehrerer Punkte; Kurven aus mehreren Zügen und mit Selbstschnitten; genutzt von hhgym-sets |
| `hhgym-base-inequalities.lua` | Punktmengen der Ebene aus Gleichungen und Ungleichungen: lesen, in Flächen, Bögen und Ecken zerlegen, entscheiden, welche Ränder und Ecken dazugehören; genutzt von hhgym-sets |
| `hhgym-base-euclidean.lua` | euklidischen Algorithmus zeichnen: Divisionskette, Rückwärtseinsetzen, Rechteck mit Quadraten; gerechnet wird mit `hhgym-cas-euclidean.lua`; genutzt von hhgym-arithmetic und hhgym-numerics |
| `hhgym-base-steps.code.tex` | Schritte einer Figur nebeneinander, als Film und auf Folien, fertige Filme (`\hhgym@newsteps`, `\hhgym@deffilm`); genutzt von hhgym-arithmetic und hhgym-numerics |
| `hhgym-base-levels.lua` | Energieniveaus für alle Pakete: Beschriftungen ohne Überlappung, Achsen, Photon als Welle, Lupe; genutzt von hhgym-atom und hhgym-quantum |
| `hhgym-base-figure.lua`, `hhgym-base-figure.code.tex` | Rahmen für Pakete, deren Befehle einzelne Bilder, Werte und Rechenwege liefern: Aufruf, Cache, Zahlen, Achsen, Rechenwege, Bibliotheken (`\hhgym@newfigures`); genutzt von hhgym-atom und hhgym-quantum |
| `hhgym-base-place.lua` | Lage der Beschriftungen für alle Pakete: `pos` und `dist` lesen (`0.3 below`, `0.3 from B`, `x=2.5`, Winkel, Längen), Lage an Punkt und Kurve; für TikZ-Knoten mit `Pl.tikz`; genutzt von allen Paketen, die beschriften |
| `hhgym-base-table.lua` | Tabellen zeichnen, Textbreiten schätzen, Lücken auswählen (`gapset`), runde Achsenteilung (`nice`); genutzt von hhgym-arithmetic, -numerics, -complex, -lux und -relativity |
| `hhgym-base-pascal.lua` | zeichnet das Pascalsche Dreieck; genutzt von hhgym-arithmetic und hhgym-stochastics |
| `hhgym-base-labels.lua` | Beschriftungen weichen Linien, Punkten und einander aus; genutzt von hhgym-relativity |
| `hhgym-base-worksheet.lua` | Aufgaben mit Zufallszahlen: Würfel mit fester Startzahl, Text, Bild, Lücken, Lösung und ganze Blätter aus einer Tabelle von Aufgabentypen; genutzt von hhgym-waves, hhgym-sets, hhgym-stochastics, hhgym-relativity und hhgym-euclid |
| `hhgym-base-film.code.tex` | Bildfolgen und Animationen (`\hhgym@newfilm` legt `\<name>Frames`, `\<name>Animate`, `\<name>Time` und `\<name>Frame` an) mit gemeinsamem, selbst gemessenem Ausschnitt; genutzt von hhgym-lux, hhgym-waves, hhgym-sets, hhgym-stochastics, hhgym-relativity, hhgym-euclid, hhgym-arithmetic und hhgym-numerics |
| `hhgym-base-draw.lua` | Hilfen für zeichnende Rechenkerne: eigene und TikZ-Optionen trennen, Zahlen, Bereiche, Listen, Punkte und Terme lesen, Funktionsgraphen als Bézierkurven mit Knicken und Sprüngen, Nulllinien auf einem Raster, PGF-Pfade, Knoten und Koordinaten ausgeben, Schalter `solution`; genutzt von hhgym-waves, hhgym-sets und hhgym-logic |
| `hhgym-base-listing.code.tex` | Listings mit Hervorhebung für LaTeX, tkz-euclide und tkz-elements: Stile `hhgym tkz` und `hhgym tkz lua`; genutzt von hhgym-euclid |

Lua-Module werden in den Rechenkernen mit `require('hhgym-base-…')` geladen und
über kpathsea gefunden (unter LuaLaTeX und unter `texlua`).

Rechenkern eines Pakets aufrufen (TeX-Seite):

```latex
\RequirePackage{hhgym-base}
\edef\xy@hash{\hhgym@mdfive\xy@params}
\hhgym@luacompute{hhgym-xy}{run}{\unexpanded\expandafter{\xy@params},}
  {\xy@hash}{\jobname-xy}{\ifxy@cache}
\ifhhgym@valid \hhgym@input{\hhgym@texfile} \fi
```

Ausdrücke für `hhgym-cas-expr.lua` unverändert übergeben: `\hhgym@query{hhgym-xy}{fun([==[A \cap B]==])}`
wie `\hhgym@luacall`; `\hhgym@freeze` schützt die Rechenzeichen in einer eigenen Gruppe.

Benutzt ein Paket Lua-Module eines anderen Pakets, prüft es zuerst, ob dieses installiert ist:
`\hhgym@needs{hhgym-map}{hhgym-astro}` liest `hhgym-astro-installed.tex` und meldet sonst einen Fehler.

Einzelne Lua-Rechnung mit Ergebnis als Text (z. B. für die Bibliothek solarsystem von hhgym-astro):

```latex
\hhgym@useluacall        % einmal in der Präambel des Pakets
\hhgym@luacall{hhgym-xy}{place('mars','2460390.5')}  % -> \hhgym@result
```

Unter pdfLaTeX stehen die Ergebnisse im Cache `\jobname.hhlc`; fehlt ein
Eintrag, rechnet `texlua` (braucht `-shell-escape`).

Lizenz: LPPL 1.3c oder später.
