# hhgym-astro 0.15

Astronomie und Astrophysik mit TikZ und pgfplots für den Unterricht.

- Größen mit Einheiten (`1.2 Msun`, `70 km/(s Mpc)`), Umrechnung mit
  Dimensionsprüfung, Satz mit siunitx
- Naturkonstanten (CODATA 2018, SI 2019) und Nominalwerte (IAU 2015 B3)
  mit Formelzeichen, Namen und Quelle
- Himmelskörper als Objekte (`\astroobject`), abgeleitete Größen
- Modellkurven und Kurvenscharen in pgfplots-Achsen (`\addastroplot`),
  Gültigkeitsbereiche, Achsenbeschriftungen aus dem Modell
- Messdaten aus CSV-Dateien und reproduzierbare synthetische Messwerte
  (`\astrodata`, `\addastrodata`)
- Anpassung an Messwerte (Levenberg-Marquardt) mit Fehlern, χ², Residuen
- Bibliothek `sky`: Himmelskugel mit Horizont- und Äquatorsystem (früher
  tikz-eqhz; Befehle `\eqhz…` heißen jetzt `\sky…`) und
  Beobachtungsplanung nach STARALT: Höhe über die Nacht mit Dämmerung, Mond
  und Luftmasse (`\astrostaralt`), Bahn am Himmel (`\astrostartrack`),
  Höhe um Mitternacht über das Jahr (`\astrostarobs`), beobachtbare Zeit je
  Nacht (`\astroobservable`), Auf- und Untergänge, Kulmination, Dämmerung
  (`\astroRiseSet`, `\astroTwilight`, `\astroAltAz`); Orte und Ziele mit
  `\astrosite`, `\astrotarget`, helle Sterne und Messierobjekte eingebaut,
  Ziellisten im STARALT-Format; Sternkarte für Ort, Datum und Uhrzeit
  (`\astroskychart`) mit Sternen bis 5ᵐ, Sternbildern, Milchstraße,
  Ekliptik, Planeten und Mond
  sowie Sonnenlauf: Sonnenstandsdiagramm (`\astrosunpath`, wahre Ortszeit
  oder Zonenzeit, Horizontprofil), Zeitgleichung (`\astroequationoftime`),
  Analemma (`\astroanalemma`), Tageslänge (`\astrodaylength`), Sonnenzeiten
  über das Jahr mit Dämmerung und Sommerzeit (`\astrosuntimes`), Werte
  (`\astroSun`)
- Bibliothek `radiation`: Planck-Kurven (Wellenlänge, Frequenz) mit
  Maximum und sichtbarem Bereich, Rayleigh-Jeans und Wien mit
  Gültigkeitsbereich, Wien, Stefan-Boltzmann, Linienprofile (Gauß, Lorentz,
  Voigt), Doppler, Lambert-Beer, zusammengesetzte Spektren mit Absorptions-
  und Emissionslinien (Daten aus pgf-spectra) und SED, Quasarspektren
  (Vorlage nach dem SDSS-Komposit, Lyman-α-Wald, Ruhesystem-Achse),
  Absorptionssysteme (interstellar mit DIBs und Staubrötung, intergalaktisch
  bis zum Gunn-Peterson-Trog, intervenierend mit eigenem z, beliebige Ionen
  mit Säulendichte, DLA, BAL-Tröge; Atomdaten nach Morton 2003),
  Wachstumskurve, Farbbänder, Farben von
  Schwarzkörpern, zweite Achse in Frequenz, Energie oder Wellenzahl
- Bibliothek `solarsystem`: Sonnensystem zu einem beliebigen Datum mit
  Bahnen, Planetenorten, Sichtlinien und Ekliptikkarte (früher
  tikz-solarsystem; Umgebung `skychart` heißt jetzt `eclipticchart` mit
  `\chartgrid`, `\zodiac`, `\chartpath`, `\chartplanet`); dazu
  Zwergplaneten, Asteroiden und Kometen (Elemente aus der JPL Small-Body
  Database, Kometenschweif) und eigene Kleinkörper (`\solarbody`),
  Lichtlaufzeit, Mond mit Phase (`\astromoon`, `\astroMoonValue`,
  Phasentabellen), Finsternisse (Liste, nächste Finsternis, Schattenbild,
  Karte der Sichtbarkeit auf hhgym-geo mit Totalitätszone und Linien gleicher
  Bedeckung, Umstände an einem Ort mit `\astroEclipseAt`),
  Oppositionen, Konjunktionen, größte Elongationen und Durchgänge,
  Jupitermonde (Fernglasansicht und Kurvendiagramm), Saturn mit
  Ringöffnung und den Saturnmonden zum Datum (Ansicht und Kurvendiagramm), Mondphasen auf der Bahn und Jahreszeiten als
  didaktische Szenen mit `labels=solution` für Arbeitsblätter,
  Animation über eine Datumsfolge (`\astroanimate`, Paket animate)
- Bibliothek `orbits`: Kepler-Bahnen (Ellipse, Parabel, Hyperbel) aus
  Bahnelementen oder Ort und Geschwindigkeit, Körper zu Zeit oder Phase mit
  Geschwindigkeitspfeil, Flächensatz, Vis-viva, effektives Potential,
  Kepler-Gleichung, Hohmann-Übergang, Roche-Potential mit Höhenlinien,
  Lagrange-Punkte, Roche-Grenze (Eggleton), numerische Bahnen im Feld
  mehrerer Massen (Kanonenkugel, Swing-by)
- Bibliothek `stars`: Hertzsprung-Russell- und Farben-Helligkeits-Diagramm
  (`\astrohrd`) mit 40 bekannten Sternen, Linien gleichen Radius,
  Hauptreihe mit Massen, Spektralklassen und schematischem Entwicklungsweg
  der Sonne; P-Pdot-Diagramm der Pulsare (`\astroppdot`); Werte
  (`\astroStar`); Modelle Masse-Leuchtkraft, Masse-Radius, Lebensdauer,
  Anfangsmassenfunktion, Lane-Emden (Polytropen), Supernovae Ia (Arnett)
  und II-P, Cepheiden, Entfernungsmodul
- Bibliothek `lightcurves`: Transitlichtkurven mit Randverdunkelung,
  Kontakten, Sekundärbedeckung und Phasenkurve (`\astrotransit`), Skizze
  (`\astrotransitsketch`), Werte (`\astroTransit`), Bedeckungsveränderliche
  (`\astroeclipsingbinary`), Radialgeschwindigkeit (`\astrorvcurve`),
  Pulsationsveränderliche (`\astropulsation`), Masse-Radius von Planeten
  (`\astroplanetmr`), schematische Transmissionsspektren
  (`\astrotransmission`)
- Bibliothek `galaxies`: Rotationskurven aus Bulge, Scheibe, Gas und Halo
  (`\astrorotationcurve`, Vorgabe Milchstraße), Dichteprofile NFW, Einasto,
  Burkert, pseudo-isotherm, SIS, Hernquist, Plummer, Jaffe
  (`\astrodensityprofiles`), Sérsic-Profile (`\astrosersic`),
  BPT-Diagramme (`\astrobpt`), Jeans-Diagramm (`\astrojeans`), Werte
  (`\astroGalaxy`); Modelle Schechter, Tully-Fisher, Faber-Jackson
- Bibliothek `cosmology`: Friedmann-Modelle (Planck 2018, Einstein-de
  Sitter, offen, geschlossen, de Sitter, Milne, eigene mit w), Skalenfaktor
  (`\astroscalefactor`), Entfernungsmaße (`\astrodistances`),
  Hubble-Diagramm (`\astrohubblediagram`), Dichteentwicklung
  (`\astrodensities`), Abbremsparameter (`\astrodeceleration`), Werte
  (`\astroCosmo`)
- Bibliothek `compact`: Linsenbilder und Einsteinring (`\astrolensimages`),
  Linsengeometrie (`\astrolensgeometry`), Mikrolinsen-Lichtkurven
  (`\astromicrolensing`), Gravitationswellen-Chirp (`\astrochirp`),
  Masse-Radius-Diagramm für Neutronensterne (TOV, Zustandsgleichungen SLy,
  APR4, MPA1, H4, WFF1, MS1) und Weiße Zwerge (`\astromassradius`),
  effektives Potential (`\astroeffpotential`), Werte (`\astroCompact`)
- Bibliothek `solar`: Fleckenzyklus (`\astrosunspots`),
  Schmetterlingsdiagramm (`\astrobutterfly`), differentielle Rotation
  (`\astrodiffrotation`, `\astrodiffrotationdisk`), Randverdunkelung
  (`\astrolimbdarkening`, `\astrolimbdisk`), Sonnenwind nach Parker
  (`\astroparker`) und Parker-Spirale (`\astroparkerspiral`), Werte
  (`\astroSolar`)

```latex
\usepackage[sky,radiation,solarsystem,orbits,stars,lightcurves,galaxies,cosmology,compact,solar]{hhgym-astro}
% oder \usetikzastrolibrary{sky,radiation,solarsystem,orbits,stars,lightcurves,galaxies,cosmology,compact,solar}
```


Braucht hhgym-base (Ordner `../hhgym-base`), pgfplots, siunitx; die
Bibliothek sky zusätzlich hhgym-sphere (`../hhgym-sphere`), die Bibliothek
radiation pgf-spectra (TeX Live, ab 3.0.1); Finsterniskarten brauchen
hhgym-geo (`../hhgym-geo`), `\astroanimate` das Paket animate.
Übersetzen: lualatex (empfohlen) oder pdflatex -shell-escape.
Dokumentation: hhgym-astro-doc-de.pdf, hhgym-astro-doc-en.pdf.
Lizenz: LPPL 1.3c oder später.
