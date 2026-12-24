# hhgym-base – gemeinsame Basis der Pakete der Sammlung tikz-hhgym

Wird von den Paketen selbst geladen; Nutzerinnen und Nutzer brauchen nur den
Ordner im TeX-Suchpfad (wie die übrigen Paketordner).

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
| `hhgym-base.lua` | Optionen zerlegen (`trim`, `splittop`, `stripbraces`, `parse`), Ausdrücke auswerten (`eval`, `mathenv`), `bool`, Zahlformat `fmt`, Warnungen, Cache-Kopfzeile |
| `hhgym-vec.lua` | Vektoren `{x,y,z}` und 3×3-Matrizen (Skalarprodukt, Kreuzprodukt, Drehungen, Newell-Normale, …) |
| `hhgym-complex.lua` | komplexe Zahlen (Funktionen und Zahlen mit Rechenzeichen für Formeln) |
| `hhgym-png.lua` | PNG-Dateien schreiben (Farbkarten, Fraktale) |
| `hhgym-view.lua` | gemeinsame 3D-Ansicht: Blickrichtung aus Azimut und Höhe (Bildachsen rechts/oben/zum Betrachter), Parallel- und Zentralprojektion, Umrechnung der tikz-3dplot-Winkel, `view={az}{el}` lesen (`View.angles`), Übergabe an luadraw (`View.luadraw` → `viewdir={az, 90-el}`) |
| `hhgym-curves.lua` | Kurvenkern: ebene Parameterkurven abtasten, Ableitungen, Tangente, Krümmung und Krümmungsmittelpunkt, Evolute, Abschneiden am Rechteck, Rollkurven (Hypo-/Epitrochoiden, Zahnstange); Kurvenstücke mit Ableitungen bis zur Ordnung 4 und Bogenlänge, abgeleitete Kurven (Evolvente, Parallel-, Fußpunkt-, Radialkurve, Inversion, Konchoide, Kaustik), Hüllkurven, implizite Kurven, Bézier-Ausgabe, Scheitel, Wendepunkte, Spitzen, Schnittpunkte, Fläche, Frenet-Dreibein; genutzt von tikz-curves, tikz-conics und tikz-spirograph |
| `hhgym-csg.lua` | Boolesche Operationen mit Polyedern (Vereinigung, Durchschnitt, Differenz), Halbraumschnitte mit Schnittfläche, Durchdringungskurven, Zerlegung ebener Vielecke mit Löchern in konvexe Stücke; genutzt von tikz-solids und tikz-descriptive |
| `hhgym-astro.lua` | Astronomiekern: Julianisches Datum, Kalenderdatum, Sternzeit, Schiefe der Ekliptik, Präzession, Bahnelemente (Standish, JPL) und Planetenorte, Kleinkörper (JPL SBDB, eigene Elemente), Sonnenstand, Bildpunkt der Sonne, Koordinatenumrechnung |
| `hhgym-num.lua` | Numerik: Nullstellen (Brent), Integrale (Gauss-Kronrod), Differentialgleichungen (Dormand-Prince, Leapfrog), Splines, Spezialfunktionen (erf, Gamma, Bessel-Funktionen beliebiger Ordnung mit Nullstellen, Fresnel-Integrale, elliptische Integrale nach Carlson, Voigt-Profil, Lambert W), reproduzierbare Zufallszahlen, lineare und nichtlineare Anpassung (Levenberg-Marquardt) |
| `hhgym-units.lua` | Einheiten und Konstanten: Größen wie `1.2 Msun` oder `70 km/(s Mpc)` lesen, Dimensionsprüfung, Umrechnung, siunitx-Einheiten; Naturkonstanten (CODATA 2018, SI 2019) und Nominalwerte für Sonne, Erde, Jupiter (IAU 2015 B3); Referenzobjekte |
| `hhgym-plot.lua` | Ausgabe für pgfplots: Funktionen abtasten (auch logarithmisch, mit Lücken an Polstellen), `\addplot`-Koordinaten, Messpunkte mit Fehlerbalken, CSV lesen und schreiben |
| `hhgym-model.lua` | Modellregister: Modelle mit Parametern, Einheiten, Formel, Art (exakt, Näherung, empirisch, numerisch), Gültigkeitsbereich und Quelle |
| `hhgym-astrophys.lua` | Astrophysikalische Grundmodelle (Kepler, Kreisbahn- und Fluchtgeschwindigkeit, Gravitation, Strahlungsfluss, Hubble-Lemaître, Potenzgesetz, Gerade) und abgeleitete Größen von Himmelskörpern |
| `hhgym-observe.lua` | Beobachtungsplanung: Orte, Ziele (helle Sterne aus dem Yale Bright Star Catalogue, Messierobjekte, Körper des Sonnensystems, STARALT-Listen), Präzession, Höhe und Azimut, Luftmasse, Auf- und Untergänge, Kulmination, Dämmerung, beobachtbare Zeit |
| `hhgym-skydata.lua` | Daten der Sternkarte: 1630 Sterne bis 5ᵐ (BSC5), Sternbildlinien, -namen (deutsch, lateinisch, englisch) und Milchstraße aus d3-celestial (BSD-3, © 2015 Olaf Frohn) |
| `hhgym-stars.lua` | Sterne: Liste bekannter Sterne und Pulsare, bolometrische Korrektur, Farbindex und Temperatur, Hauptreihe (Masse-Leuchtkraft, Masse-Radius), Lane-Emden, Arnett-Modell, Anfangsmassenfunktion, Cepheiden; Modelle für pgfplots |
| `hhgym-lightcurves.lua` | Lichtkurven: Transit mit quadratischer Randverdunkelung (numerisch), Bahn nach Winn (2010), Kontakte, Phasenkurve, Bedeckungsveränderliche, Radialgeschwindigkeit, Pulsationsvorlagen, Masse-Radius von Planeten, schematische Transmissionsspektren |
| `hhgym-galaxies.lua` | Galaxien: Dichteprofile und Rotationskurven (NFW, Einasto, Burkert, pseudo-isotherm, SIS, Hernquist, Plummer, Jaffe, Exponentialscheibe nach Freeman), Halos aus M200 und c, Milchstraßenmodell, Sérsic, BPT-Trennlinien, Jeans-Masse, Schechter, Tully-Fisher |
| `hhgym-cosmology.lua` | Kosmologie: E(z), Entfernungen (Hogg 1999), Alter, Rückschauzeit, a(t) mit Rekollaps, Dichteentwicklung, Abbremsparameter, Horizont, Modelluniversen (Planck 2018 u. a.) |
| `hhgym-compact.lua` | Kompakte Objekte: Gravitationslinsen (Einsteinradius, Bilder, Verstärkung, Paczyński), Gravitationswellen-Chirp, TOV-Gleichungen mit stückweisen Polytropen (Read 2009), Weiße Zwerge (Nauenberg), effektives Potential |
| `hhgym-solar.lua` | Sonne: Fleckenzyklen (Hathaway, SILSO-Zyklen 1–25), Spörer-Gesetz, synthetisches Schmetterlingsdiagramm, differentielle Rotation, Randverdunkelung, isothermer Parker-Wind (Lambert W), Parker-Spirale |
| `hhgym-ephem.lua` | Mond (Meeus Kap. 47, vollständige Reihen), Sonne (VSOP87), Nutation, ΔT, Mondphasen und ihre Zeiten, Sonnen- und Mondfinsternisse, Konjunktionen, Oppositionen, größte Elongationen und Durchgänge, Galileische Monde (Meeus Kap. 44), Öffnung der Saturnringe, Saturnmonde zum Datum, Finsterniskarten (Erdellipsoid WGS 84) und Umstände am Ort, geozentrische Orte mit Lichtlaufzeit |
| `hhgym-orbits.lua` | Kepler-Bahnen (Ellipse, Parabel, Hyperbel), Kepler-Gleichung, Ort und Geschwindigkeit zur Zeit, Bahn aus Ort und Geschwindigkeit, Hohmann-Übergang, Roche-Potential, Lagrange-Punkte, Eggleton-Formel, Höhenlinien (Marching Squares), Bahnintegration im Feld mehrerer Massen |
| `hhgym-atomic.lua` | Resonanzlinien (λ, f, Γ nach Morton 2003) für 23 Ionen, Optiktiefe aus Säulendichte (Voigt), Äquivalentbreite und Wachstumskurve, Lyman-Kante, diffuse interstellare Bänder, Staubrötung (Cardelli et al. 1989, SMC), mittlere IGM-Absorption |
| `hhgym-waves.lua` | Wellenkern ohne Farben und Einheiten, für tikz-waves und tikz-lux: fortschreitende Wellen, Wellenberge, Wellengruppen, Reflexion, Überlagerung, Einhüllende, Knoten und Bäuche, Übergang zwischen Medien, Eigenfrequenzen, Schwebung, Dispersion; ebene Felder mehrerer Quellen (komplexe Amplitude), Gangunterschiedshyperbeln, Huygens-Konstruktion, Beugungsfeld hinter Öffnungen einer Wand, Brechung und Totalreflexion an einer Grenze, Feld einer bewegten Quelle, Strahlen bei ortsabhängiger Geschwindigkeit, Doppler-Effekt und Machkegel |
| `hhgym-oscillation.lua` | Schwingungen: gedämpfter und angetriebener Federschwinger (geschlossen), trockene Reibung, Fadenpendel mit beliebiger Auslenkung (Runge-Kutta, genaue Periode über K), eigene Bewegungsgleichung, Resonanz und Phasenverzögerung, gekoppelte Schwinger mit Eigenschwingungen; genutzt von tikz-waves |
| `hhgym-modes.lua` | Eigenschwingungen: Biegestab mit freien, eingespannten und gestützten Enden, runde Membran, runde Platte mit drei Randarten, freie Rechteckplatte (Ritz-Verfahren), modifizierte Bessel-Funktion I beliebiger Ordnung; genutzt von tikz-waves |
| `hhgym-signals.lua` | Signale: Fourier-Reihen, Linienspektren, diskrete Fourier-Transformation, Spektren von AM und FM, Hüllkurvendetektor, RC-Tiefpass, Quantisierung, Aliasing, Rekonstruktion; genutzt von tikz-waves |
| `hhgym-basin.lua` | Wellengleichung auf einem Gitter (finite Differenzen): Becken mit Hindernissen, festen und offenen Rändern, ortsabhängiger Tiefe |
| `hhgym-chaos.lua` | Nichtlineare Schwinger: Duffing, Doppelpendel, Poincaré-Schnitte, Lyapunow-Exponent, Resonanzkurve |
| `hhgym-acoustics.lua` | Schallpegel, Kurven gleicher Lautstärke (ISO 226:2003), Hörschwelle, Frequenzgruppe, WAV-Dateien |
| `hhgym-seismic.lua` | Erdbebenwellen: Geschwindigkeiten nach PREM, Strahlen und Laufzeiten von P, S, PcP, ScS, PKP, PKIKP, SKS |
| `hhgym-expr.lua` | Ausdrücke für Mengen und Aussagen: in LaTeX, Wörtern oder Zeichen lesen (auch NAND, NOR, XNOR und `AB` für „A und B“), Wahrheitswerte für alle Grundbereiche, mit wählbaren Zeichen setzen; genutzt von tikz-sets und tikz-logic |
| `hhgym-sets.lua` | Mengen: unvollständige Anzahlen ergänzen und Widersprüche finden, Elemente einsortieren (Ausdrücke aus `hhgym-expr.lua`); genutzt von tikz-sets |
| `hhgym-relations.lua` | Relationen aus Paaren oder Regeln lesen, Eigenschaften, Hüllen, Äquivalenzklassen, Abbildungen (injektiv, surjektiv), Verkettung, Hasse-Diagramm; Intervalle lesen und nach Mengenausdrücken verknüpfen; genutzt von tikz-sets |
| `hhgym-spheres.lua` | Körper aus Kugeln (Schnitt, Vereinigung, Differenz): vorderste Fläche je Sehstrahl, sichtbare Kanten und Umrisse, Schnittebene, Volumen und Schwerpunkte der Teile; genutzt von tikz-sets |
| `hhgym-regions.lua` | Bereiche zwischen geschlossenen Kurven (Ellipsen, Vielecke, abgerundete Rechtecke, glatte Kurven, Bézierpfade): Zerlegung in Bögen, Rand beliebiger Verknüpfungen ohne Clipping, Flächeninhalt, zusammenhängende Stücke, freieste Stelle für Beschriftungen, Verteilung mehrerer Punkte; Kurven aus mehreren Zügen und mit Selbstschnitten; genutzt von tikz-sets |
| `hhgym-euler.lua` | Flächentreue Euler-Diagramme: Kreise oder Ellipsen zu gegebenen Anzahlen oder nur zur gewünschten Lage, erreichte Flächen und Abweichung; genutzt von tikz-sets |
| `hhgym-inequalities.lua` | Punktmengen der Ebene aus Gleichungen und Ungleichungen: lesen, in Flächen, Bögen und Ecken zerlegen, entscheiden, welche Ränder und Ecken dazugehören; genutzt von tikz-sets |
| `hhgym-divisors.lua` | Primfaktoren, Teiler, ggT und kgV, Faktoren auf Venn-Bereiche verteilen; genutzt von tikz-sets |
| `hhgym-infinite.lua` | Unendliche Mengen: Wege durch das Gitter, n-tes Element und Platz in ℤ, ℕ×ℕ, ℚ oder den Werten eines Terms, Hilberts Hotel, Ziffern für das Diagonalverfahren; genutzt von tikz-sets |
| `hhgym-upset.lua` | Schnittgrößen vieler Mengen aus Anzahlen, Elementen oder CSV-Umfragen, sortieren und filtern; genutzt von tikz-sets |
| `hhgym-numbersets.lua` | Zahlen (auch in LaTeX) den Bereichen ℕ, ℤ, ℚ, ℝ, ℂ, ℍ zuordnen; genutzt von tikz-sets |
| `hhgym-venn.lua` | Kurven für Venn-Diagramme mit drei bis sieben Mengen (Ellipsen, Venn, Edwards, Dreiecke, Sinuskurven, drehsymmetrisch, Carroll); genutzt von tikz-sets |
| `hhgym-logic.lua` | Aussagenlogik: Terme vereinfachen (Quine-McCluskey, mit beliebigen Werten), Normalformen, Teilausdrücke, Syllogismen prüfen; genutzt von tikz-logic und tikz-sets |
| `hhgym-rational.lua` | Exakte Brüche: lesen (Brüche, Dezimalzahlen, Prozente), rechnen, vergleichen; bei zu großen Zahlen weiter mit Dezimalzahlen; genutzt von tikz-stochastics |
| `hhgym-probability.lua` | Zufallsexperimente: Wahrscheinlichkeiten aus unvollständigen Angaben, mehrstufige Experimente, Ereignisse wie `r=2` oder `sum>=10`, bedingte Wahrscheinlichkeit, Bäume in beliebiger Reihenfolge; genutzt von tikz-stochastics |
| `hhgym-distributions.lua` | Verteilungen (30 Verteilungen von Bernoulli bis Vasicek, auch die nichtzentrale t-Verteilung, eigene Tabellen und Dichten): Wahrscheinlichkeit, beide Ränder, Quantile, Kennzahlen, Ereignisse als Vereinigung von Intervallen; genutzt von tikz-stochastics |
| `hhgym-characteristics.lua` | Kenngrößen aller Verteilungen: Momente, Variationskoeffizient, Schiefe, Wölbung, Modus, Entropie, momenterzeugende, wahrscheinlichkeitserzeugende und charakteristische Funktion, dazu die Formeln in LaTeX; genutzt von tikz-stochastics |
| `hhgym-inference.lua` | Beurteilende Statistik: Binomial-, Gauß-, t- und χ²-Test (Ablehnungsbereich, Fehler, Güte, p-Wert), Prognose- und Konfidenzintervalle (Wilson, Wald, Clopper-Pearson, Mittelwert), Stichprobenumfang; genutzt von tikz-stochastics |
| `hhgym-combinatorics.lua` | Abzählen mit beliebig großen Zahlen: Fakultät, Binomialkoeffizient, Auswahlen mit und ohne Reihenfolge und Wiederholung, Anordnungen, Aufzählen aller Auswahlen; genutzt von tikz-stochastics |
| `hhgym-simulation.lua` | Zufallsversuche: Ziehen aus beliebigen Verteilungen, Irrfahrt, Buffon, Ziegenproblem, Geburtstage, Sammelbilder, Verteilung einer Summe; genutzt von tikz-stochastics |
| `hhgym-statistics.lua` | beschreibende Statistik: Kennzahlen, Quartile, Klassen, Korrelation, Regression; genutzt von tikz-stochastics |
| `hhgym-markov.lua` | Markow-Ketten mit exakten Brüchen: Potenzen, Klassen, stationäre Verteilung, Grenzverteilung, Trefferwahrscheinlichkeit und mittlere Schrittzahl; genutzt von tikz-stochastics |
| `hhgym-joint.lua` | zwei Zufallsgrößen: gemeinsame Verteilung mit exakten Brüchen, Ränder, bedingte Verteilungen, Kovarianz, Verteilung von Ausdrücken wie X+Y; zweidimensionale Normalverteilung mit Ereignissen, die durch Geraden begrenzt sind; genutzt von tikz-stochastics |
| `hhgym-bayes.lua` | Vermutungen mit Beobachtungen schrittweise ändern (Satz von Bayes), konjugierte Beta-, Gamma- und Normalverteilung; genutzt von tikz-stochastics |
| `hhgym-fit.lua` | Verteilungen an Daten anpassen (Maximum-Likelihood, Momente), Kolmogorow-Smirnow- und χ²-Anpassungstest, Punkte und Band für Q-Q-Diagramme; genutzt von tikz-stochastics |
| `hhgym-samples.lua` | Stichproben vergleichen: z-, t-, Welch-, F-Test, Anteile, Korrelation, Vorzeichen- und Rangtests (exakt oder genähert), Varianzanalyse, Kruskal-Wallis; genutzt von tikz-stochastics |
| `hhgym-timeprocess.lua` | Poisson-Prozess, Warteschlangen mit mehreren Schaltern und begrenzten Plätzen, Brownsche Bewegung: Kennzahlen, Wahrscheinlichkeiten, Simulation; genutzt von tikz-stochastics |
| `hhgym-laws.lua` | Aussagen Schritt für Schritt in die disjunktive oder konjunktive Normalform umwandeln, mit Gesetzesnamen auf Deutsch und Englisch; genutzt von tikz-logic |
| `hhgym-worksheet.lua` | Aufgaben mit Zufallszahlen: Würfel mit fester Startzahl, Text, Bild, Lücken, Lösung und ganze Blätter aus einer Tabelle von Aufgabentypen; genutzt von tikz-waves, tikz-sets und tikz-stochastics |
| `hhgym-film.code.tex` | Bildfolgen und Animationen (`\hhgym@newfilm` legt `\<name>Frames`, `\<name>Animate`, `\<name>Time` und `\<name>Frame` an) mit gemeinsamem, selbst gemessenem Ausschnitt; genutzt von tikz-lux, tikz-waves, tikz-sets und tikz-stochastics |
| `hhgym-draw.lua` | Hilfen für zeichnende Rechenkerne: eigene und TikZ-Optionen trennen, Zahlen, Bereiche, Listen, Punkte und Terme lesen, Funktionsgraphen als Bézierkurven mit Knicken und Sprüngen, Nulllinien auf einem Raster, PGF-Pfade, Knoten und Koordinaten ausgeben, Schalter `solution`; genutzt von tikz-waves, tikz-sets und tikz-logic |
| `hhgym-radiation.lua` | Strahlung: Planck (Wellenlänge, Frequenz), Rayleigh-Jeans, Wien, Verschiebungsgesetz, Stefan-Boltzmann, Linienprofile (Gauß, Lorentz, Voigt), Doppler, Lambert-Beer; zusammengesetzte Spektren mit Liniendaten aus pgf-spectra (über kpse); Farben von Wellenlängen und Schwarzkörpern (aus `hhgym-color.lua`); Umrechnung Wellenlänge/Frequenz/Energie/Wellenzahl |
| `hhgym-color.lua` | Farben des Lichts: Wellenlänge (kräftig oder nach CIE 1931), Schwarzkörper, Spektrum; Normspektralwerte in 5-nm-Schritten, Farbort, Umrechnung XYZ/sRGB; genutzt von tikz-lux und hhgym-radiation (tikz-astro) |
| `hhgym-spectra.lua` | Lichter und Filter als Spektren: Normlichtarten, Schwarzkörper, LED, Laser, Spektrallampen, Formeln, Messdateien (Detektor, Untergrund, Referenz); Normfarbwerte, sRGB, CIELAB, Farbtemperatur, farbtongleiche Wellenlänge, Bradford-Anpassung |
| `hhgym-colordata.lua` | Tabellen dazu (Tageslicht, Leuchtstofflampen, LED, Zapfen; aus colour-science, BSD-Lizenz) |
| `hhgym-polarization.lua` | Polarisation mit Stokes-Vektoren und Müller-Matrizen; doppelbrechende Kristalle |
| `hhgym-optics.lua` | Strahlenoptik: Glaskatalog mit Sellmeier-Formeln, Brechungsgesetz, Fresnel-Formeln, Grenz- und Brewster-Winkel, Prisma, Matrizenoptik dicker Linsen, Abbildungsgleichung, Strahlverfolgung durch Strecken, Kreise und Kegelschnitte, Regenbogenwinkel, gekrümmte Strahlen bei veränderlicher Brechzahl; Beugung an Spalten, Lochblende und Kante im Fern- und Nahfeld, Gitterwinkel, dünne Schichten; genutzt von tikz-lux |

Lua-Module werden in den Rechenkernen mit `require('hhgym-…')` geladen und
über kpathsea gefunden (unter LuaLaTeX und unter `texlua`).

Rechenkern eines Pakets aufrufen (TeX-Seite):

```latex
\RequirePackage{hhgym-base}
\edef\xy@hash{\hhgym@mdfive\xy@params}
\hhgym@luacompute{tikz-xy}{run}{\unexpanded\expandafter{\xy@params},}
  {\xy@hash}{\jobname-xy}{\ifxy@cache}
\ifhhgym@valid \hhgym@input{\hhgym@texfile} \fi
```

Ausdrücke für `hhgym-expr.lua` unverändert übergeben: `\hhgym@query{tikz-xy}{fun([==[A \cap B]==])}`
wie `\hhgym@luacall`; `\hhgym@freeze` schützt die Rechenzeichen in einer eigenen Gruppe.

Einzelne Lua-Rechnung mit Ergebnis als Text (z. B. für die Bibliothek solarsystem von tikz-astro):

```latex
\hhgym@useluacall        % einmal in der Präambel des Pakets
\hhgym@luacall{tikz-xy}{place('mars','2460390.5')}  % -> \hhgym@result
```

Unter pdfLaTeX stehen die Ergebnisse im Cache `\jobname.hhlc`; fehlt ein
Eintrag, rechnet `texlua` (braucht `-shell-escape`).

Lizenz: LPPL 1.3c oder später.
