# hhgym-astro

**Himmel, Sterne und Strahlung in Diagrammen, die aus physikalischen Größen und echten Daten gerechnet werden.**

Astronomie in der Schule lebt von Bildern, die stimmen: Wo steht ein Stern
heute Abend? Wie hell ist eine Lichtkurve während des Transits? Welche Farbe
hat ein Stern mit 4000 K? hhgym-astro beantwortet solche Fragen im Dokument
selbst. Man gibt Größen mit ihren Einheiten an, etwa Masse, Temperatur, Datum
oder Ort, und das Paket rechnet daraus Diagramme, Himmelsansichten und
Zahlenwerte.

Der Kern kennt Naturkonstanten, Einheiten und Himmelskörper. Er zeichnet
Modellkurven, liest Messdaten aus CSV-Dateien, erzeugt nachvollziehbare
künstliche Messwerte für Aufgaben und passt Modelle an Daten an. Die
Fachgebiete liegen in Bibliotheken, von der Himmelskugel über Planetenbahnen
und Spektren bis zur Kosmologie. Jede Bibliothek nutzt denselben Rechenkern,
sodass zum Beispiel die Sonne in der Sternkarte, im Sonnenstandsdiagramm und
auf der Weltkarte an derselben Stelle steht.

Mit den Bibliotheken `data` und `studies` untersucht man echte Messdaten: Wie
alt ist ein Sternhaufen, wie heiß ist die Sonne, warum hat der Asteroidengürtel
Lücken? Diagramm, Rechnung und Deutung lassen sich einstellen und als
Arbeitsblatt ausgeben. Die Dateien `hhgym-astro-data-*.csv` haben eigene
Lizenzen; `clusters`, `sunspots` und `sunspotsmonthly` sind nur für nicht
kommerzielle Zwecke frei.

Gedacht ist das Paket für Arbeitsblätter, Facharbeiten, Skripte und die
Vorbereitung von Beobachtungsabenden. Alle Diagramme sind gewöhnliche Bilder
von pgfplots und TikZ und lassen sich mit deren Mitteln ergänzen.

## Dokumentation

- Deutsch: [hhgym-astro-doc-de.pdf](hhgym-astro-doc-de.pdf)
- English: [hhgym-astro-doc-en.pdf](hhgym-astro-doc-en.pdf)

## Laden

```latex
\usepackage{hhgym-astro}
\usepackage[sky,radiation]{hhgym-astro}   % oder gleich mit Bibliotheken
\hhgymuselibrary{astro}{solar}   % oder später in der Präambel
```

Übersetzen: `lualatex` (empfohlen) oder `pdflatex -shell-escape`. Ergebnisse
werden zwischengespeichert; danach reicht auch `pdflatex` ohne
`-shell-escape`.

## Bibliotheken

| Bibliothek | Inhalt |
|---|---|
| `sky` | Himmelskugel, Beobachtungsplanung, Sternkarte, Sonnenstand, Zeitgleichung |
| `radiation` | Planck-Kurven, Linienprofile, Spektren, Absorption, Farbbänder |
| `solarsystem` | Planeten zu jedem Datum, Mond, Finsternisse, Ereignisse, Monde von Jupiter und Saturn |
| `orbits` | Kepler-Bahnen, Potentiale, Übergänge, Lagrange-Punkte |
| `stars` | HR-Diagramm, Farben-Helligkeits-Diagramm, Pulsare, Sternmodelle |
| `lightcurves` | Transits, Bedeckungsveränderliche, Radialgeschwindigkeit, Transmissionsspektren |
| `galaxies` | Rotationskurven, Dichte- und Sérsic-Profile, BPT-Diagramme |
| `cosmology` | Friedmann-Modelle, Entfernungsmaße, Hubble-Diagramm |
| `compact` | Gravitationslinsen, Gravitationswellen, Neutronensterne, Schwarze Löcher |
| `solar` | Fleckenzyklus, Schmetterlingsdiagramm, Randverdunkelung, Parker-Spirale |
| `sundial` | Zifferblätter für Sonnenuhren aller Art, Bauplan, Schattenstab, wahre Ortszeit |
| `calendar` | Kalenderblätter, Mondkalender, Jahreskreis, Osterdatum, zwölf Kalender umrechnen |
| `coordinates` | Sternzeit, Koordinaten von Himmelskörpern, Umrechnung zwischen sechs Systemen mit Rechenweg |

## Benötigt

| Paket | wofür |
|---|---|
| [hhgym-base](../hhgym-base/) | gemeinsame Basis der Sammlung, wird selbst geladen |
| [hhgym-cas](../hhgym-cas/) | Rechenmodule der Sammlung, wird selbst geladen |
| [hhgym-lux](../hhgym-lux/) | Strahlung und Spektrallinien; muss installiert sein, wird nicht geladen |
| TikZ | zeichnet alles |
| pgfplots, siunitx | Diagramme und Zahlen mit Einheiten |
| [hhgym-sphere](../hhgym-sphere/) | nur für die Bibliothek `sky` |
| pgf-spectra | nur für die Bibliothek `radiation` |
| [hhgym-map](../hhgym-map/) | nur für Finsterniskarten |

Die Bibliothek `sky` hieß früher tikz-eqhz (Befehle `\eqhz…` heißen jetzt
`\astro…`), die Bibliothek `solarsystem` früher tikz-solarsystem.

## Rechenmodule

Reines Lua, geladen mit `require("hhgym-astro-calc-…")`:

| Datei | Inhalt |
|---|---|
| `hhgym-astro-calc-astro.lua` | Astronomiekern: Julianisches Datum, Kalenderdatum, Sternzeit, Schiefe der Ekliptik, Präzession, Bahnelemente (Standish, JPL) und Planetenorte, Kleinkörper (JPL SBDB, eigene Elemente), Sonnenstand, Bildpunkt der Sonne, Koordinatenumrechnung |
| `hhgym-astro-calc-astrophys.lua` | Astrophysikalische Grundmodelle (Kepler, Kreisbahn- und Fluchtgeschwindigkeit, Gravitation, Strahlungsfluss, Hubble-Lemaître, Potenzgesetz, Gerade) und abgeleitete Größen von Himmelskörpern |
| `hhgym-astro-calc-calendar.lua` | zwölf Kalender umrechnen, Osterdatum, Feiertage, Kalenderwoche |
| `hhgym-astro-calc-compact.lua` | Kompakte Objekte: Gravitationslinsen (Einsteinradius, Bilder, Verstärkung, Paczyński), Gravitationswellen-Chirp, TOV-Gleichungen mit stückweisen Polytropen (Read 2009), Weiße Zwerge (Nauenberg), effektives Potential |
| `hhgym-astro-calc-coordinates.lua` | Sternzeit (mittlere, scheinbare, Umkehrung), Umrechnung zwischen Horizont-, Stundenwinkel-, Äquator-, Ekliptik-, galaktischem und supergalaktischem System mit Präzession, Nutation und Aberration |
| `hhgym-astro-calc-cosmology.lua` | Kosmologie: E(z), Entfernungen (Hogg 1999), Alter, Rückschauzeit, a(t) mit Rekollaps, Dichteentwicklung, Abbremsparameter, Horizont, Modelluniversen (Planck 2018 u. a.) |
| `hhgym-astro-calc-ephem.lua` | Mond (Meeus Kap. 47, vollständige Reihen), Sonne (VSOP87), Nutation, ΔT, Mondphasen und ihre Zeiten, Sonnen- und Mondfinsternisse, Konjunktionen, Oppositionen, größte Elongationen und Durchgänge, Galileische Monde (Meeus Kap. 44), Öffnung der Saturnringe, Saturnmonde zum Datum, Finsterniskarten (Erdellipsoid WGS 84) und Umstände am Ort, geozentrische Orte mit Lichtlaufzeit |
| `hhgym-astro-calc-galaxies.lua` | Galaxien: Dichteprofile und Rotationskurven (NFW, Einasto, Burkert, pseudo-isotherm, SIS, Hernquist, Plummer, Jaffe, Exponentialscheibe nach Freeman), Halos aus M200 und c, Milchstraßenmodell, Sérsic, BPT-Trennlinien, Jeans-Masse, Schechter, Tully-Fisher |
| `hhgym-astro-calc-lightcurves.lua` | Lichtkurven: Transit mit quadratischer Randverdunkelung (numerisch), Bahn nach Winn (2010), Kontakte, Phasenkurve, Bedeckungsveränderliche, Radialgeschwindigkeit, Pulsationsvorlagen, Masse-Radius von Planeten, schematische Transmissionsspektren |
| `hhgym-astro-calc-observe.lua` | Beobachtungsplanung: Orte, Ziele (helle Sterne aus dem Yale Bright Star Catalogue, Messierobjekte, Körper des Sonnensystems, STARALT-Listen), Präzession, Höhe und Azimut, Luftmasse, Auf- und Untergänge, Kulmination, Dämmerung, beobachtbare Zeit |
| `hhgym-astro-calc-orbits.lua` | Kepler-Bahnen (Ellipse, Parabel, Hyperbel), Kepler-Gleichung, Ort und Geschwindigkeit zur Zeit, Bahn aus Ort und Geschwindigkeit, Hohmann-Übergang, Roche-Potential, Lagrange-Punkte, Eggleton-Formel, Höhenlinien (Marching Squares), Bahnintegration im Feld mehrerer Massen |
| `hhgym-astro-calc-skydata.lua` | Daten der Sternkarte: 1630 Sterne bis 5ᵐ (BSC5), Sternbildlinien, -namen (deutsch, lateinisch, englisch) und Milchstraße aus d3-celestial (BSD-3, © 2015 Olaf Frohn) |
| `hhgym-astro-calc-solar.lua` | Sonne: Fleckenzyklen (Hathaway, SILSO-Zyklen 1–25), Spörer-Gesetz, synthetisches Schmetterlingsdiagramm, differentielle Rotation, Randverdunkelung, isothermer Parker-Wind (Lambert W), Parker-Spirale |
| `hhgym-astro-calc-stars.lua` | Sterne: Liste bekannter Sterne und Pulsare, bolometrische Korrektur, Farbindex und Temperatur, Hauptreihe (Masse-Leuchtkraft, Masse-Radius), Lane-Emden, Arnett-Modell, Anfangsmassenfunktion, Cepheiden; Modelle für pgfplots |
| `hhgym-astro-calc-sundial.lua` | Sonnenuhren: Stundenlinien, Datumslinien und Schattenpunkt auf beliebigen Ebenen, analemmatische Uhr |
| `hhgym-astro-calc-timezone.lua` | Zeitzonen nach IANA 2026f: Ortszeit, Sommerzeit und ihre Umstellung, Abkürzungen, Wochentag; genutzt von hhgym-map und hhgym-astro |

## Herkunft und Lizenz

Die Bibliothek `sky` geht auf pst-eqhz zurück, die Bibliothek `solarsystem`
auf pst-solarsystem; beide sind für TikZ neu geschrieben, ohne PSTricks-Code.
Vorbild für die Beobachtungsplanung ist STARALT, die Spektren bauen auf
pgf-spectra von Hugo Gomes auf.

Idee und Entwicklung: Marcel Pietschmann und Peter Kreißig,
Heinrich-Hertz-Gymnasium Berlin. Programm und Dokumentation sind mit Hilfe von
[Claude](https://claude.ai) entstanden, dem KI-Assistenten von Anthropic.
Lizenz: LPPL 1.3c oder später.
