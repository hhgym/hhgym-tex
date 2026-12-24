# hhgym-tex

TikZ-Pakete für Mathematik, Physik und Astronomie im Unterricht, viele als
Nachbau von PSTricks-Paketen, aber als eigenständige Neufassung ohne
PSTricks-Code und meist ohne PSTricks-Befehlsnamen. Die Pakete wurden mit
Hilfe von [Claude](https://claude.ai) (KI-Assistent von Anthropic) entwickelt. Die Rechnung läuft bei allen
Paketen in Lua (LuaLaTeX empfohlen, pdfLaTeX mit `-shell-escape`).

## Pakete

| Paket | Version | Inhalt | Vorbild | Braucht |
|---|---|---|---|---|
| [hhgym-astro](hhgym-astro/) | 0.15 | Astronomie und Astrophysik: Konstanten und Einheiten, Modellkurven und Messdaten mit pgfplots, Anpassung an Messwerte; Bibliotheken `sky` (Himmelskugel, früher tikz-eqhz; Beobachtungsplanung nach STARALT, Sternkarte, Sonnenstandsdiagramm, Zeitgleichung, Tageslänge), `radiation` (Planck-Kurven, Linienprofile, Spektren mit Quasar-Vorlage und Absorptionssystemen, Farbbänder) `solarsystem` (Sonnensystem für ein beliebiges Datum mit Kleinkörpern, Mond, Finsternissen, Ereignissen, Jupiter- und Saturnmonden, Finsterniskarten auf hhgym-geo, Jahreszeiten, Animation; früher tikz-solarsystem), `orbits` (Kepler-Bahnen, Potentiale, Hohmann, Roche, Lagrange), `stars` (HR-Diagramm, Pulsare, Sternmodelle), `lightcurves` (Transits, Bedeckungsveränderliche, Radialgeschwindigkeit, Exoplaneten), `galaxies` (Rotationskurven, Dichteprofile, Sérsic, BPT, Jeans) `cosmology` (Friedmann-Modelle, Entfernungen, Hubble-Diagramm), `compact` (Gravitationslinsen, Gravitationswellen, Neutronensterne und Weiße Zwerge) und `solar` (Fleckenzyklus, Schmetterlingsdiagramm, Rotation, Randverdunkelung, Sonnenwind) | pst-eqhz (sky), pst-solarsystem (solarsystem) | hhgym-base, pgfplots, siunitx; sky: hhgym-sphere; radiation: pgf-spectra |
| [hhgym-conics](hhgym-conics/) | 0.2 | Kegelschnitte und Quadriken, Dandelin-Kugeln; Bibliotheken für Schnitte und Büschel, projektive Geometrie, Konstruktionen, Bahnen und Spiegel, Regelflächen, Arbeitsblätter | pst-hyperboloid, pst-ellipsoid | hhgym-base |
| [hhgym-curves](hhgym-curves/) | 0.1 | Ebene Kurven und Raumkurven: explizit, parametrisch, polar, implizit, komplex; Katalog mit über 50 benannten Kurven; Evolute, Evolvente, Parallel- und Fußpunktkurve, Kaustik, Hüllkurven, Inversion; Krümmung, Bogenlänge, besondere Punkte; Kurvenscharen, Orthogonaltrajektorien; Bibliotheken `roulettes` (Rollkurven), `linkages` (Gelenkgetriebe), `bezier` (Bézierkurven, de Casteljau) und `space` (Raumkurven, Frenet-Dreibein) | – | hhgym-base |
| [hhgym-descriptive](hhgym-descriptive/) | 0.2 | Darstellende Geometrie: Zwei-/Dreitafelbild, Axonometrie, Schrägbild, Zentralprojektion, kotierte Projektion, Schatten; Bibliotheken `cut` (Durchdringungen, Bohrungen, Schnitte, Abwicklungen), `monge` (Spuren, Drehung, Umklappung), `dimension` (Bemaßung), `perspective` (Verfahren, Spiegelung), `terrain` (Gelände, Erdbau, Dächer, Gauben), `worksheet` (Würfelgebäude, Vorlagen) | – | hhgym-base, optional hhgym-solids |
| [hhgym-fieldlines](hhgym-fieldlines/) | 0.3 | Feldlinien, Äquipotentiallinien, Vektorpfeile für elektrische, magnetische und Gravitationsfelder in 2D und 3D; Bibliotheken `matter` (Dielektrika, Eisenkerne, Leiter beliebiger Form, Faradayscher Käfig), `flow` (Strömung um Hindernisse und Tragflügel, Wärmeleitung), `induction` (Leiterschleifen, Generator, Zeitdiagramme), `hertz` (Dipolstrahlung, Antennendiagramme) und `worksheet` (Aufgaben mit Lösungsschalter) | pst-electricfield, pst-magneticfield, pst-hertz | hhgym-base, optional luadraw |
| [hhgym-fractal](hhgym-fractal/) | 0.2 | Fraktale: Mandelbrot- und Julia-Mengen und viele Varianten, Lyapunov, IFS, L-Systeme mit Zufallsregeln, raumfüllende Kurven, einfache Fraktale auch ohne Lua; Bibliotheken `zoom` (Zoomfolgen, Julia-Atlas, Animation), `3d` (Menger-Schwamm, Sierpinski-Tetraeder, Pflanzen), `kleinian` (Kreisspiegelungen, Indras Perlen, Dreiecksgruppen), `dimension` (Box-Counting mit Regression) und `worksheet` (Aufgaben mit Lösungsschalter) | pst-fractal | hhgym-base |
| [hhgym-geo](hhgym-geo/) | 0.3 | Weltkarten, über 30 Kartennetzentwürfe (auch Goode, Dymaxion) und Globen; Entwürfe erklärt (Konstruktionsskizze, Formeln, Tissot, Verzerrungskarten); Themenkarten (Flächenfärbung, Legende, Diagramme, Symbole), Relief, Klimazonen, Zeitzonen, Meeresströmungen, Windgürtel, historische Grenzen, Verwaltungsgebiete aller Länder, Quiz mit Lösungsschalter, Animation | pst-geo | hhgym-base |
| [hhgym-hyperbolic](hhgym-hyperbolic/) | 0.2 | Hyperbolische Geometrie: Poincaré, Klein, Halbebene, Streifen, Hyperboloid, Halbkugel; Isometrien, Parkettierungen (Dreiecksgruppen, eigene Motive), Modellvergleich, Unterrichtsszenen, Arbeitsblätter | – | hhgym-base |
| [hhgym-logic](hhgym-logic/) | 0.8 | Aussagenlogik: Wahrheitstabellen aus Ausdrücken wie `(A \lor B) \to C` (auch NAND, NOR, XNOR) mit Teilausdrücken, hervorgehobenen Zeilen und Spalten, booktabs, tabularray oder als gespeicherte Zeilen; kürzeste Form, Umwandlung in Normalformen Schritt für Schritt; Gleichwertigkeit, Folgerung, Tautologie, Gegenbeispiele; Bibliotheken `karnaugh` (Tafeln bis sechs Variablen mit Blöcken, Verfahren von Quine und McCluskey), `gates` (Schaltnetze nach IEC oder in US-Form, nur NAND oder NOR, Addierer, Signale), `proofs` (geprüfte Umformungen, Wahrheitsbäume, Resolution, natürliches Schließen auch mit Quantoren, indirekter Beweis, Widerspruchsbeweis), `diagrams` (Syntaxbäume, Entscheidungsbäume und -diagramme), `predicates` (Quantoren mit zwei bis vier Variablen als Matrix, verneinen, auswerten, Gegenbeispiele zu Schlüssen), `sentences` (Aussagen und Beweise in Sätzen), `worksheet` (Aufgaben mit Lösungen, Lückentabellen, Zuordnen, Logikrätsel), `animation` (Schritt für Schritt, auch in beamer) | – | hhgym-base, optional booktabs, tabularray; animation: animate |
| [hhgym-lux](hhgym-lux/) | 0.7 | Strahlen- und Wellenoptik mit echter Brechung: ideale und echte Linsen (Radien, Glas, asphärisch), ebene, sphärische und parabolische Spiegel, Prismen, Platten, Kugeln, Grenzflächen; Strahlen und Bündel mit Totalreflexion, Teilreflexion nach Fresnel und Farbzerlegung; Bildkonstruktion auch durch mehrere Linsen, mit virtuellen Gegenständen und rückwärts vom Bild zum Urbild; Glaskatalog; Werte wie Bildweite, Maßstab und Winkel; Bibliotheken `instruments` (Lupe, Mikroskop, Fernrohre, Auge mit Brille, Kamera, Projektor, Lichtleiter, Lupeneffekt), `objectives` (Objektive aus echten Gläsern, Pupillen, Vignettierung, Schärfentiefe), `phenomena` (Regenbogen, Luftspiegelung, Abbildungsfehler, Schatten, scheinbare Tiefe), `atmosphere` (Halos, Glorie, Streuung, Abendrot, Himmelspolarisation), `waves` (Spalte, Gitter, Lochblende, Kante, Wellenfelder, Huygens, dünne Schichten, Newtonsche Ringe, Interferometer), `fourier` (Abbe-Versuch, Raumfilter, Holografie, Zonenplatte), `polarization` (Polarisatoren, Verzögerungsplatten, Malus, Brewster-Winkel, Doppelbrechung), `color` (Farbe aus gemessenen oder berechneten Spektren, Filter, Normfarbtafel, Augenkurven, Farbmischung), `astro` (Sternspektren, Spektrograf, Sternbild am Fernrohr), `laser` (Gaußstrahl, Resonator, Moden, Niveauschema), `setup` (Versuchsaufbauten mit über 70 Geräten, die sich selbst ausrichten, Strahlen, Fasern und Drähte), `worksheet` (Zufallsaufgaben mit Rechenweg, Aufgabenblätter) und `animation` (Bildfolgen und Animationen) | pst-optic, pst-optexp, pst-lens | hhgym-base |
| [hhgym-sets](hhgym-sets/) | 0.12 | Mengendiagramme: Venn-Diagramme aus bis zu drei Kreisen und frei angeordnete Kreise; Bereiche nach Mengenausdrücken wie `(A \cap B) \setminus C` füllen, umranden und beschriften; fehlende Anzahlen ergänzen, Widersprüche melden; Elemente einsortieren; Werte, Aufzählungen und Formeln im Text; Euler-Diagramme mit beliebigen Formen, Zahlenbereichen ℕ bis ℍ (auch ℚ⁺, ℚ⁻) und flächentreuen Kreisen oder Ellipsen; Venn-Diagramme mit vier bis sieben Mengen (Ellipsen, Venn, Edwards, Dreiecke, Sinuskurven, drehsymmetrisch); Logik mit Venn-Bildern zu Aussagen, De Morgan, Syllogismen und Carroll-Diagrammen (Tabellen und Tafeln aus hhgym-logic); kartesisches Produkt, Relationen, Abbildungen, Hasse-Diagramme, Potenzmenge und Intervalle mit geprüften Eigenschaften; Punktmengen der Ebene aus Ungleichungen; Teiler, Primfaktoren, ggT und kgV; Siebformel Schritt für Schritt; Hilberts Hotel, Abzählen der Brüche und Cantors Diagonalverfahren; UpSet-Diagramme für viele Mengen, auch aus Umfragedaten; Kugeln im Raum mit allen 16 Bereichen, aufgeschnitten oder auseinandergezogen; Zufallsaufgaben aus 24 Typen mit Lösungen, Aufgabenblätter, Bildfolgen und Animationen; Befehle von venndiagram | pst-venn | hhgym-base; logic, worksheet: hhgym-logic; animation: animate |
| [hhgym-solids](hhgym-solids/) | 0.2 | Räumliche Körper mit Licht, Schnitten und Netzen auf Basis von luadraw (nur LuaLaTeX); Bibliotheken `boolean` (Bohrungen, Durchdringungen), `polyhedra` (Johnson-Körper, Sterne, Zonoeder, Würfelgebäude), `surfaces` (Quadriken, Minimalflächen, Knoten, Kurven auf Flächen), `textures` (Text und Bilder auf Flächen), `shells` (Muscheln), `ribbons` (Bänder), `measure` (Maße), `worksheet` (Ansichten, Netz-Rätsel) und `animation` | pst-solides3d, pst-shell, pst-rubans | hhgym-base, luadraw, optional hhgym-curves, animate |
| [hhgym-sphere](hhgym-sphere/) | 0.1 | Sphärische Geometrie: Groß- und Kleinkreise, Dreiecke, Gradnetze | – | hhgym-base |
| [hhgym-spirograph](hhgym-spirograph/) | 0.2 | Spirograph-Kurven mit Zahnrädern; Bibliotheken für unrunde Räder, Räder in Rädern, Gummiband, Harmonograph, Kugel, Animation, Aufgaben | pst-spirograph, pst-sphericaltrochoid | hhgym-base (sphere: hhgym-sphere) |
| [hhgym-stochastics](hhgym-stochastics/) | 0.11 | Stochastik: ein Zufallsexperiment einmal angeben und daraus Baumdiagramm, umgekehrten Baum, Vierfeldertafel und größere Tafeln, Einheitsquadrat und Doppelbaum zeichnen; fehlende Werte mit exakten Brüchen berechnen, Widersprüche melden; Urnen, Würfe, Bernoulli-Ketten, freie Bäume, verkürzter Binomialbaum; Werte und Rechnungen im Text (Pfadregeln, bedingte Wahrscheinlichkeit, Satz von Bayes, Unabhängigkeit); Lücken mit Lösungen; Bibliothek distributions: Zufallsgrößen, Säulendiagramme, Histogramme und Dichten von 30 Verteilungen, Kenngrößen mit Formeln (Schiefe, Wölbung, Entropie, erzeugende und charakteristische Funktion), σ-Umgebungen, Näherung durch die Normalverteilung, Tabellen wie in der Formelsammlung; Bibliothek inference: Hypothesentests mit Fehlern 1. und 2. Art, Güte, p-Wert, t- und χ²-Test, Prognose- und Konfidenzintervalle, Stichprobenumfang; Bibliothek experiments: Münzen, Würfel, Urnen, Glücksräder, Spielkarten, Lottoschein, Galtonbrett, Pascalsches Dreieck, Ergebnismengen und Abzählverfahren; Bibliothek simulation: Gesetz der großen Zahlen, zentraler Grenzwertsatz, Konfidenzintervalle, Irrfahrt, Monte-Carlo-Methode, Buffon, Ziegenproblem, Geburtstagsproblem, Sammelbilder; Bibliothek data: Häufigkeitstabellen, Säulen-, Kreis- und Stängel-Blatt-Diagramme, Histogramme, Boxplots, Kennzahlen, Regression und Korrelation, CSV-Import; Bibliothek processes: Markow-Ketten mit Übergangsgraph, Übergangsmatrix, stationärer Verteilung und absorbierenden Zuständen; Bibliothek joint: zwei Zufallsgrößen mit gemeinsamer Verteilung, Kovarianz, Summen und zweidimensionaler Normalverteilung; Bibliothek bayes: Vermutungen Schritt für Schritt ändern; Bibliothek fit: Verteilungen an Daten anpassen, Q-Q-Diagramm; Bibliothek compare: zwei und mehr Stichproben vergleichen, Rangtests, Varianzanalyse; Bibliothek time: Poisson-Prozess, Warteschlangen, Brownsche Bewegung; Bibliothek worksheet: Zufallsaufgaben aus 30 Typen mit Lösungen, auch im Abiturstil, Aufgabenblätter, Zuordnen; Bibliothek animation: Bildfolgen und Animationen, Bäume und Tafeln Schritt für Schritt (auch in beamer) | – | hhgym-base; animation: animate |
| [hhgym-waves](hhgym-waves/) | 0.7 | Schwingungen und Wellen aus ihren physikalischen Größen: Momentbild und Zeitdiagramm, Wellenberge, Überlagerung, Schwebung, Reflexion am festen und losen Ende, stehende Wellen mit Knoten und Bäuchen, Wellengruppen mit Dispersion, Längswellen als Teilchen und Dichte, Zeigerdiagramme, Maße und Werte; Bibliothek `oscillations` (Feder- und Fadenpendel, Dämpfung, Resonanz, gekoppelte Schwinger, Phasenraum, Energie) und `tank` (Wellenwanne: Interferenz, Doppelspalt, Beugung, Reflexion, Becken mit Hindernissen, Brechung, Huygens, Doppler-Effekt, Machkegel) und `modes` (Eigenschwingungen von Saite, Pfeife, Stab, Membran und Platte, Chladni-Figuren) und `signals` (Fourier-Reihen, AM und FM, Abtastung, Oszilloskop), `moire` (Moiré-Muster), `chaos` (Duffing-Schwinger, Doppelpendel, Poincaré-Schnitt), `acoustics` (Schallpegel, Hörfläche, hörbare Schwebung, Kundtsches Rohr), `space` (Kugel-, Wasser- und Erdbebenwellen), `data` (Messwerte aus CSV-Dateien mit Ausgleichskurven), `worksheet` (Aufgaben mit Lösungen) und `animation` | – | hhgym-base |
| [hhgym-base](hhgym-base/) | 0.2 | Gemeinsame Basis: TeX-Lua-Brücke mit Cache, gemeinsame Einstellungen (`\hhgymset`: Sprache, Lösungen, Druckstil), Lua-Module für Optionen, Vektoren, komplexe Zahlen, PNG, Astronomie, 3D-Ansicht, Kurven, Numerik, Einheiten und Konstanten, pgfplots-Ausgabe, Modellregister, Astrophysik, Strahlung | – | – |
| [hhgym-doc](hhgym-doc/) | 1.1 | Gemeinsames Layout aller Dokumentationen (Klasse tkz-doc) | – | tkz-doc |

Frühere Pakete, die in hhgym-astro aufgegangen sind: **tikz-eqhz** heißt jetzt
`\usepackage[sky]{hhgym-astro}`, **tikz-solarsystem** heißt jetzt
`\usepackage[solarsystem]{hhgym-astro}` (Umgebung `skychart` jetzt
`eclipticchart` mit `\chartgrid`, `\chartpath`, `\chartplanet`).

Jeder Ordner enthält das Paket (`.sty`, ggf. `.lua` und Datendateien), die
Dokumentation als PDF (deutsch `-doc-de.pdf`, teils auch englisch `-doc-en.pdf`) mit ihren
Quellen und eine README.

Die Dokumentations-PDFs baut GitHub Actions bei jedem Push auf `main`
automatisch mit LuaLaTeX (Workflow [`docs.yml`](.github/workflows/docs.yml)):
neu gebaut werden nur die Pakete, in deren Ordner sich beim Commit etwas
geändert hat; die fertigen PDFs committet der Workflow ins Repository.
Pakete, die ein geändertes Paket (z. B. `hhgym-base`) nur laden, werden nicht
mitgebaut. Steht `[docs all]` in der Commit-Nachricht, werden alle
Dokumentationen gebaut; über „Run workflow“ im Reiter *Actions* lassen sich
alle (oder ausgewählte) auch von Hand neu bauen.

## Installation

Das Repository (oder einzelne Paketordner) in den persönlichen TeX-Baum legen,
z. B.

```sh
git clone https://github.com/hhgym/hhgym-tex.git "$(kpsewhich -var-value TEXMFHOME)/tex/latex/hhgym-tex"
```

TeX findet dort alle Dateien, auch über Ordnergrenzen hinweg (die Pakete laden
`hhgym-base`, die Bibliothek sky von hhgym-astro lädt hhgym-sphere, die Dokumentationen laden `hhgym-doc.sty`). Bei MiKTeX den Ordner
als eigene Wurzel eintragen und die Dateinamen-Datenbank aktualisieren.

Ohne Installation geht es auch mit Suchpfaden:

```sh
TEXINPUTS=/pfad/zu/hhgym-tex//: LUAINPUTS=/pfad/zu/hhgym-tex//: lualatex datei.tex
```

## Gemeinsame Bedienung

- Werte: `\<präfix>Value{…}` gibt formatiert aus (meist mit optionalem Zahlformat), `\<präfix>RawValue{…}` die rohe Zahl
  (`\geoValue`, `\conicValue`, `\dgValue`, `\solidValue`, `\mapValue`, `\fractalValue`,
  `\solarValue`, `\spirographValue`, `\flValue`, `\curveValue`, `\waveValue`, `\luxValue`, `\setsValue`, `\logicValue`, jeweils mit `…RawValue`).
- Rechenausdrücke in Optionen: Winkelfunktionen (`sin`, `cos`, `tan`, `asin`, `atan` …) rechnen in allen
  Paketen in Grad wie TikZ; `rad(x)` und `deg(x)` rechnen um.
- Szenen als Umgebung `<name>scene` (z. B. `spherescene`, `mapscene`, `celestialscene`, `spacecurvescene`, `wavescene`, `luxscene`, `setsscene`),
  Voreinstellungen mit `\<paket>set`.
- `\hhgymset{language=auto|de|en, solutions=true|false, print=color|bw}` gilt für alle Pakete:
  `language=auto` folgt babel, `solutions` schaltet Lösungen (`\hhgymIfSolutions{mit}{ohne}`),
  `print=bw` setzt alle Farben in Graustufen.
- 3D-Blickrichtung in allen Paketen `view={az}{el}` (Azimut und Höhe in Grad); hhgym-solids
  gibt sie als `viewdir={az, 90-el}` an luadraw weiter.
- Verdeckte Linien tragen zusätzlich den gemeinsamen Stil `hhgym hidden` (zunächst leer):
  `\tikzset{hhgym hidden/.style={densely dotted}}` ändert sie in allen Paketen.

## Voraussetzungen

- TikZ/pgf.
- Der Ordner `hhgym-base` (in diesem Repository): Alle Pakete bauen darauf auf; wer ein Paket
  einzeln weitergibt, gibt `hhgym-base` mit.
- hhgym-solids braucht
  [luadraw](https://github.com/pfradin/luadraw) und LuaLaTeX.
- Dokumentationen: Klasse `tkz-doc` und `hhgym-doc` (in diesem Repository).

## Lizenz

Alle Pakete stehen unter der LaTeX Project Public License, Version 1.3c oder
(nach Wahl) einer späteren Version: <https://www.latex-project.org/lppl.txt>.
Siehe [LICENSE](LICENSE). Kartendaten in hhgym-geo stammen aus Natural Earth
(gemeinfrei), Höhen aus ETOPO (NOAA, gemeinfrei), Klimaklassen aus Rubel u. a.
(2017), die Plattengrenzen aus pst-geo (LPPL). Die historischen Grenzen
stammen aus Cliopatria (`hhgym-geo/hhgym-geo-data-clio*.lua`, CC BY 4.0, Seshat
Global History Databank; bei Verwendung bitte als Quelle nennen) und aus
OpenHistoricalMap (`hhgym-geo/hhgym-geo-data-ohm*.lua`, gemeinfrei, CC0).
