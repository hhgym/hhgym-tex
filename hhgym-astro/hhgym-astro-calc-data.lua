-- hhgym-astro-calc-data.lua -- Datensaetze von hhgym-astro mit Namen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter (die Daten selbst: Lizenz siehe Kopf der CSV-Dateien).
--
--   local D = require('hhgym-astro-calc-data')
--   T, info = D.open(name, file)   Tabelle {names, cols, n} wie readcsv; file: eigene oder heruntergeladene Datei
--   D.sets[name]                   Beschreibung, siehe unten;  D.order  Namen in der Reihenfolge der Dokumentation
--   D.column(info, name, lang)     Beschriftung: Text, Formelzeichen, Einheit als Text oder nil
--   D.label(info, name, lang)      "Entfernung $d$ in pc"; bei unbekannten Spalten und Termen der Name selbst
--
-- Beschreibung: title {de, en}; columns = { {name, de, en, Zeichen, Einheit}, ... }
--   file    mitgelieferte CSV-Datei;  make   Funktion fuer Daten, die schon in einem Rechenmodul stehen
--   get     Adresse zum Herunterladen, wenn die Daten nicht mitgeliefert werden;  map  Spaltenname = Spalte der Datei
--   source, url, license {de, en}, note {de, en}
local D = { sets = {}, order = {} }
local G = require("hhgym-base-plot")

local function set(name, s) s.name = name D.sets[name] = s D.order[#D.order + 1] = name end
local BYSA = { "CC BY-SA 4.0", "CC BY-SA 4.0" }
local N0 = { "name", "Name", "name" }
local CON = { "constellation", "Sternbild", "constellation" }
local RA, DE = { "ra", "Rektaszension", "right ascension", "\\alpha", "\\degree" }, { "dec", "Deklination", "declination", "\\delta", "\\degree" }

set("stars", { file = "hhgym-astro-data-stars.csv", title = { "Sterne bis 6,5 mag oder bis 25 pc", "Stars down to 6.5 mag or within 25 pc" },
  source = "HYG Database 4.1", url = "https://codeberg.org/astronexus/hyg", license = BYSA,
  columns = { N0, CON, RA, DE, { "distance", "Entfernung", "distance", "d", "\\hhpc" },
    { "magnitude", "scheinbare Helligkeit", "apparent magnitude", "m" }, { "absolute magnitude", "absolute Helligkeit", "absolute magnitude", "M" },
    { "color", "Farbindex", "colour index", "B-V" }, { "spectrum", "Spektraltyp", "spectral type" }, { "class", "Spektralklasse", "spectral class" },
    { "luminosity", "Leuchtkraft", "luminosity", "L", "\\hhLsun" } } })
set("clusters", { file = "hhgym-astro-data-clusters.csv", title = { "Vier offene Sternhaufen", "Four open clusters" },
  source = "ESA/Gaia/DPAC, Gaia DR3", url = "https://www.cosmos.esa.int/web/gaia/data-release-3", license = { "CC BY-NC 3.0 IGO", "CC BY-NC 3.0 IGO" }, noncommercial = true,
  columns = { { "cluster", "Haufen", "cluster" }, { "parallax", "Parallaxe", "parallax", "p", "\\milli\\arcsecond" }, { "magnitude", "scheinbare Helligkeit", "apparent magnitude", "G" },
    { "color", "Farbindex", "colour index", "G_\\mathrm{BP}-G_\\mathrm{RP}" }, { "absolute magnitude", "absolute Helligkeit", "absolute magnitude", "M_G" } } })
set("deepsky", { file = "hhgym-astro-data-deepsky.csv", title = { "Sternhaufen und Nebel", "Star clusters and nebulae" },
  source = "OpenNGC", url = "https://github.com/mattiaverga/OpenNGC", license = BYSA,
  columns = { N0, { "messier", "Messier-Nummer", "Messier number" }, CON, RA, DE, { "type", "Art", "type" }, { "size", "Größe", "size", "\\theta", "\\arcminute" },
    { "magnitude", "scheinbare Helligkeit", "apparent magnitude", "m" }, { "common name", "Eigenname", "common name" } } })
set("galaxies", { file = "hhgym-astro-data-galaxies.csv", title = { "Galaxien aus NGC und IC", "Galaxies of NGC and IC" },
  source = "OpenNGC", url = "https://github.com/mattiaverga/OpenNGC", license = BYSA,
  columns = { N0, { "messier", "Messier-Nummer", "Messier number" }, CON, RA, DE, { "hubble type", "Hubble-Typ", "Hubble type" }, { "type", "Art", "type" },
    { "size", "große Achse", "major axis", "a", "\\arcminute" }, { "minor axis", "kleine Achse", "minor axis", "b", "\\arcminute" }, { "magnitude", "scheinbare Helligkeit", "apparent magnitude", "B" },
    { "surface brightness", "Flächenhelligkeit", "surface brightness", "\\mu" }, { "velocity", "Radialgeschwindigkeit", "radial velocity", "v", "\\kilo\\metre\\per\\second" },
    { "redshift", "Rotverschiebung", "redshift", "z" } } })
set("hubble", { file = "hhgym-astro-data-hubble.csv", title = { "Hubbles Messwerte von 1929", "Hubble's measurements of 1929" },
  source = "E. Hubble (1929), PNAS 15, 168", url = "https://doi.org/10.1073/pnas.15.3.168", license = { "Zahlen aus einer Veröffentlichung", "numbers from a publication" },
  columns = { N0, { "distance", "Entfernung", "distance", "d", "\\mega\\hhpc" }, { "velocity", "Radialgeschwindigkeit", "radial velocity", "v", "\\kilo\\metre\\per\\second" } } })
set("exoplanets", { file = "hhgym-astro-data-exoplanets.csv", title = { "Exoplaneten", "Exoplanets" },
  source = "NASA Exoplanet Archive", url = "https://exoplanetarchive.ipac.caltech.edu/", license = { "ohne genannte Lizenz, mit Danksagung", "no licence stated, with acknowledgement" },
  columns = { N0, { "star", "Stern", "star" }, { "year", "Jahr der Entdeckung", "year of discovery" }, { "method", "Methode", "method" }, { "period", "Umlaufzeit", "orbital period", "T", "\\day" },
    { "axis", "große Halbachse", "semi-major axis", "a", "\\hhau" }, { "radius", "Radius", "radius", "R", "\\hhRearth" }, { "mass", "Masse", "mass", "m", "\\hhMearth" },
    { "temperature", "Gleichgewichtstemperatur", "equilibrium temperature", "T_\\mathrm{eq}", "\\kelvin" }, { "star temperature", "Temperatur des Sterns", "stellar temperature", "T_\\ast", "\\kelvin" },
    { "star radius", "Radius des Sterns", "stellar radius", "R_\\ast", "\\hhRsun" }, { "star mass", "Masse des Sterns", "stellar mass", "M_\\ast", "\\hhMsun" }, { "distance", "Entfernung", "distance", "d", "\\hhpc" } } })
set("planets", { title = { "Planeten des Sonnensystems", "Planets of the Solar System" }, source = "NASA/JPL", url = "https://ssd.jpl.nasa.gov/planets/", license = { "gemeinfrei", "public domain" },
  columns = { N0, { "axis", "große Halbachse", "semi-major axis", "a", "\\hhau" }, { "period", "Umlaufzeit", "orbital period", "T", "\\hhyr" }, { "mass", "Masse", "mass", "m", "\\hhMearth" }, { "radius", "Radius", "radius", "R", "\\hhRearth" } },
  make = function(lang)
    local orbit = { { 0.3871, 0.2408 }, { 0.7233, 0.6152 }, { 1, 1 }, { 1.5237, 1.8808 }, { 5.2029, 11.862 }, { 9.537, 29.457 }, { 19.189, 84.02 }, { 30.07, 164.8 } }
    local R = {}
    for i, p in ipairs(require("hhgym-astro-calc-lightcurves").planets) do
      if orbit[i] then R[i] = { lang == "de" and p[1] or p[2], orbit[i][1], orbit[i][2], p[3], p[4] } end
    end
    return R
  end })
set("asteroids", { file = "hhgym-astro-data-asteroids.csv", title = { "Erdnahe Asteroiden, Zufallsstichprobe", "Near-Earth asteroids, random sample" },
  source = "NASA/JPL Small-Body Database", url = "https://ssd-api.jpl.nasa.gov/doc/sbdb_query.html", license = { "gemeinfrei", "public domain" },
  columns = { N0, { "year", "Jahr der Entdeckung", "year of discovery" }, { "absolute magnitude", "absolute Helligkeit", "absolute magnitude", "H" }, { "diameter", "Durchmesser", "diameter", "D", "\\kilo\\metre" },
    { "hazardous", "potenziell gefährlich", "potentially hazardous" }, { "orbit", "Bahntyp", "orbit class" } } })
set("pulsars", { title = { "Zehn bekannte Pulsare", "Ten well-known pulsars" }, source = "ATNF Pulsar Catalogue", url = "https://www.atnf.csiro.au/research/pulsar/psrcat/", license = { "einzelne Werte", "single values" },
  columns = { N0, { "period", "Periode", "period", "P", "\\second" }, { "derivative", "Periodenzunahme", "period derivative", "\\dot P" } },
  make = function(lang)
    local R = {}
    for i, p in ipairs(require("hhgym-astro-calc-stars").pulsars) do R[i] = { lang == "de" and p[1] or p[2], p[3], p[4] } end
    return R
  end })
set("cycles", { title = { "Sonnenfleckenzyklen 1 bis 25", "Sunspot cycles 1 to 25" }, source = "WDC-SILSO", url = "https://www.sidc.be/SILSO/", license = { "einzelne, gerundete Werte", "single, rounded values" },
  columns = { { "number", "Zyklus", "cycle", "n" }, { "start", "Beginn", "start" }, { "maximum", "Maximum", "maximum", "R_\\mathrm{max}" }, { "length", "Länge", "length", "\\Delta t", "\\hhyr" } },
  make = function()
    local R, c = {}, require("hhgym-astro-calc-solar").cycles
    for i, x in ipairs(c) do R[i] = { x[1], x[2], x[3], c[i + 1] and math.floor((c[i + 1][2] - x[2]) * 10 + 0.5) / 10 or "" } end
    return R
  end })
set("storms", { file = "hhgym-astro-data-storms.csv", title = { "Magnetische Stürme je Jahr seit 1932", "Magnetic storms per year since 1932" },
  source = "GFZ, Kp-Index", url = "https://kp.gfz.de/en/data", license = { "CC BY 4.0", "CC BY 4.0" },
  columns = { { "year", "Jahr", "year" }, { "days", "Tage", "days" }, { "ap", "mittlerer Index", "mean index", "A_p" }, { "storm days", "Sturmtage", "storm days" }, { "strong storm days", "Tage mit starkem Sturm", "days with a strong storm" } } })
set("asteroidbelt", { file = "hhgym-astro-data-asteroidbelt.csv", title = { "Asteroiden des Hauptgürtels, Zufallsstichprobe", "Main-belt asteroids, random sample" },
  source = "NASA/JPL Small-Body Database", url = "https://ssd-api.jpl.nasa.gov/doc/sbdb_query.html", license = { "gemeinfrei", "public domain" },
  columns = { N0, { "axis", "große Halbachse", "semi-major axis", "a", "\\hhau" }, { "eccentricity", "Exzentrizität", "eccentricity", "e" }, { "inclination", "Bahnneigung", "inclination", "i", "\\degree" }, { "absolute magnitude", "absolute Helligkeit", "absolute magnitude", "H" } } })
set("quasars", { file = "hhgym-astro-data-quasars.csv", title = { "Quasare, Zufallsstichprobe", "Quasars, random sample" },
  source = "SDSS, Data Release 17", url = "https://skyserver.sdss.org/dr17/", license = { "gemeinfrei", "public domain" },
  columns = { { "redshift", "Rotverschiebung", "redshift", "z" }, { "magnitude", "Helligkeit im i-Band", "i-band magnitude", "i" }, { "magnitude g", "Helligkeit im g-Band", "g-band magnitude", "g" }, RA, DE } })
local LAMBDA = { "wavelength", "Wellenlänge", "wavelength", "\\lambda", "\\nano\\metre" }
set("sun", { file = "hhgym-astro-data-sun.csv", title = { "Sonnenspektrum von 203 nm bis 2730 nm", "Solar spectrum from 203 nm to 2730 nm" },
  source = "TSIS-1 HSRS (Coddington et al. 2021)", url = "https://lasp.colorado.edu/lisird/data/tsis1_hsrs_p1nm", license = { "ohne genannte Lizenz", "no licence stated" },
  columns = { LAMBDA, { "irradiance", "Bestrahlungsstärke", "irradiance", "E", "irr" } } })
set("sunlight", { file = "hhgym-astro-data-sunlight.csv", title = { "Sonnenspektrum im Sichtbaren, fein aufgelöst", "Solar spectrum in the visible, high resolution" },
  source = "TSIS-1 HSRS (Coddington et al. 2021)", url = "https://lasp.colorado.edu/lisird/data/tsis1_hsrs_p1nm", license = { "ohne genannte Lizenz", "no licence stated" },
  columns = { LAMBDA, { "irradiance", "Bestrahlungsstärke", "irradiance", "E", "irr" } } })
set("spectra", { file = "hhgym-astro-data-spectra.csv", title = { "Zwölf Musterspektren von Sternen und Galaxien", "Twelve template spectra of stars and galaxies" },
  source = "SDSS, Data Release 7", url = "https://classic.sdss.org/dr7/algorithms/spectemplates/", license = { "gemeinfrei", "public domain" },
  columns = { LAMBDA, { "O", "Stern der Klasse O", "class O star" }, { "B", "Stern der Klasse B", "class B star" }, { "A", "Stern der Klasse A", "class A star" }, { "F", "Stern der Klasse F", "class F star" }, { "G", "Stern der Klasse G", "class G star" }, { "K", "Stern der Klasse K", "class K star" }, { "M1", "Stern der Klasse M1", "class M1 star" }, { "M5", "Stern der Klasse M5", "class M5 star" }, { "white dwarf", "Weißer Zwerg", "white dwarf" }, { "carbon star", "Kohlenstoffstern", "carbon star" }, { "elliptical galaxy", "elliptische Galaxie", "elliptical galaxy" }, { "spiral galaxy", "Spiralgalaxie", "spiral galaxy" } } })
set("galaxyspectrum", { file = "hhgym-astro-data-galaxyspectrum.csv", title = { "Spektrum einer Galaxie mit starker Sternentstehung", "Spectrum of a starburst galaxy" },
  source = "SDSS, Data Release 7", url = "https://registry.opendata.aws/sdss/", license = { "gemeinfrei", "public domain" }, columns = { LAMBDA, { "flux", "Fluss", "flux", "F" } } })
set("quasarspectrum", { file = "hhgym-astro-data-quasarspectrum.csv", title = { "Spektrum eines fernen Quasars", "Spectrum of a distant quasar" },
  source = "SDSS, Data Release 7", url = "https://registry.opendata.aws/sdss/", license = { "gemeinfrei", "public domain" }, columns = { LAMBDA, { "flux", "Fluss", "flux", "F" } } })
set("quasarrest", { file = "hhgym-astro-data-quasarrest.csv", title = { "Musterspektrum eines Quasars im Ruhesystem", "Template spectrum of a quasar at rest" },
  source = "SDSS, Data Release 7", url = "https://classic.sdss.org/dr7/algorithms/spectemplates/", license = { "gemeinfrei", "public domain" }, columns = { LAMBDA, { "flux", "Fluss", "flux", "F" } } })
local SILSO = { "CC BY-NC 4.0", "CC BY-NC 4.0" }
set("sunspots", { file = "hhgym-astro-data-sunspots.csv", title = { "Sonnenfleckenrelativzahl, Jahreswerte seit 1700", "Sunspot number, yearly since 1700" }, noncommercial = true,
  source = "WDC-SILSO, Royal Observatory of Belgium, Brussels", url = "https://www.sidc.be/SILSO/", license = SILSO, columns = { { "year", "Jahr", "year" }, { "number", "Fleckenrelativzahl", "sunspot number", "R" } } })
set("sunspotsmonthly", { file = "hhgym-astro-data-sunspotsmonthly.csv", title = { "Sonnenfleckenrelativzahl, Monatswerte seit 1749", "Sunspot number, monthly since 1749" }, noncommercial = true,
  source = "WDC-SILSO, Royal Observatory of Belgium, Brussels", url = "https://www.sidc.be/SILSO/", license = SILSO, columns = { { "year", "Jahr", "year" }, { "number", "Fleckenrelativzahl", "sunspot number", "R" } } })
set("supernovae", { get = "https://github.com/PantheonPlusSH0ES/DataRelease", default = "Pantheon+SH0ES.dat", title = { "Supernovae vom Typ Ia (Pantheon+)", "Type Ia supernovae (Pantheon+)" },
  source = "Pantheon+SH0ES (Scolnic et al. 2022, Brout et al. 2022)", url = "https://github.com/PantheonPlusSH0ES/DataRelease", license = { "ohne genannte Lizenz", "no licence stated" }, sep = "space",
  map = { name = "CID", redshift = "zHD", modulus = "MU_SH0ES", error = "MU_SH0ES_ERR_DIAG" },
  columns = { N0, { "redshift", "Rotverschiebung", "redshift", "z" }, { "modulus", "Entfernungsmodul", "distance modulus", "m-M" }, { "error", "Fehler des Moduls", "error of the modulus" } } })

-- Daten, die nicht mitgeliefert werden: { Inhalt, Adresse, Lizenz oder Hinweis, Untersuchung }
D.downloads = {
  { { "Supernovae vom Typ Ia (Pantheon+), 1701 Messungen", "Type Ia supernovae (Pantheon+), 1701 measurements" }, "https://github.com/PantheonPlusSH0ES/DataRelease", { "ohne genannte Lizenz", "no licence stated" }, { "Hubble-Diagramm bis zu großen Entfernungen; \\texttt{dataset=supernovae}", "Hubble diagram out to large distances; \\texttt{dataset=supernovae}" } },
  { { "Pulsare (ATNF), über 4000", "Pulsars (ATNF), more than 4000" }, "https://www.atnf.csiro.au/research/pulsar/psrcat/", { "ohne genannte Lizenz, Manchester et al. (2005) zitieren", "no licence stated, cite Manchester et al. (2005)" }, { "zwei Gruppen von Perioden, $P$-$\\dot P$-Diagramm", "two groups of periods, $P$-$\\dot P$ diagram" } },
  { { "Gravitationswellen (GWTC)", "Gravitational waves (GWTC)" }, "https://gwosc.org/", { "CC BY 4.0", "CC BY 4.0" }, { "Massen verschmelzender Schwarzer Löcher, abgestrahlte Masse", "masses of merging black holes, radiated mass" } },
  { { "Gammablitze (Fermi GBM)", "Gamma-ray bursts (Fermi GBM)" }, "https://catalog.data.gov/dataset/fermi-gbm-burst-catalog", { "ohne genannte Lizenz", "no licence stated" }, { "kurze und lange Blitze: Histogramm der Dauer", "short and long bursts: histogram of the duration" } },
  { { "Supernova-Überreste (D. A. Green)", "Supernova remnants (D. A. Green)" }, "https://www.mrao.cam.ac.uk/projects/surveys/snrs/", { "urheberrechtlich geschützt", "copyrighted" }, { "Verteilung in der Milchstraße", "distribution in the Milky Way" } },
  { { "Quasare (SDSS DR16Q), 750\\,414", "Quasars (SDSS DR16Q), 750\\,414" }, "https://www.sdss4.org/dr17/algorithms/qso_catalog/", { "gemeinfrei, sehr große Dateien", "public domain, very large files" }, { "vollständiger Katalog statt der Stichprobe", "complete catalogue instead of the sample" } },
  { { "Quasare: Massen der Schwarzen Löcher (Wu und Shen 2022)", "Quasars: black hole masses (Wu and Shen 2022)" }, "https://arxiv.org/abs/2209.03987", { "Hinweise der Autoren beachten", "see the notes of the authors" }, { "Masse und Leuchtkraft", "mass and luminosity" } },
  { { "Sternspektren (Pickles-Atlas), 131", "Stellar spectra (Pickles atlas), 131" }, "https://www.stsci.edu/hst/instrumentation/reference-data-for-calibration-and-tools/astronomical-catalogs/pickles-atlas", { "ohne genannte Lizenz", "no licence stated" }, { "Spektralklassen feiner unterteilt, auch Riesen", "finer spectral classes, also giants" } },
  { { "Exoplanet WASP-39 b (James-Webb-Teleskop)", "Exoplanet WASP-39 b (James Webb telescope)" }, "https://zenodo.org/records/10161743", { "CC BY 4.0, 1,7 GB", "CC BY 4.0, 1.7 GB" }, { "Wasser, CO$_2$ und SO$_2$ in der Atmosphäre", "water, CO$_2$ and SO$_2$ in the atmosphere" } },
  { { "Sonneneruptionen (NOAA, GOES)", "Solar flares (NOAA, GOES)" }, "https://www.ncei.noaa.gov/products/space-weather/legacy-data/solar-flares-events", { "Hinweise der Seite beachten", "see the notes of the site" }, { "Eruptionen im Fleckenzyklus", "flares during the sunspot cycle" } },
  { { "Koronale Massenauswürfe (SOHO/LASCO)", "Coronal mass ejections (SOHO/LASCO)" }, "https://cdaw.gsfc.nasa.gov/CME_list/", { "Hinweise der Seite beachten", "see the notes of the site" }, { "Geschwindigkeiten, Häufigkeit im Zyklus", "speeds, frequency during the cycle" } },
  { { "Meteoriten (NASA)", "Meteorites (NASA)" }, "https://catalog.data.gov/dataset/meteorite-landings", { "ohne genannte Lizenz", "no licence stated" }, { "Verteilung der Massen, Funde und Fälle", "distribution of masses, finds and falls" } },
  { { "Alle Sterne von Gaia", "All stars of Gaia" }, "https://gea.esac.esa.int/archive/", { "CC BY-NC 3.0 IGO, nicht kommerziell", "CC BY-NC 3.0 IGO, non-commercial" }, { "weitere Sternhaufen; Spalten \\texttt{phot\\_g\\_mean\\_mag}, \\texttt{bp\\_rp}, \\texttt{parallax}", "more star clusters; columns \\texttt{phot\\_g\\_mean\\_mag}, \\texttt{bp\\_rp}, \\texttt{parallax}" } },
}

local cache = {}
function D.open(name, file, lang)
  local s = D.sets[name]
  if not s then error("Datensatz '" .. tostring(name) .. "' gibt es nicht (vorhanden: " .. table.concat(D.order, ", ") .. ")", 0) end
  local key = name .. "|" .. (file or "") .. "|" .. (lang or "")
  if cache[key] then return cache[key], s end
  local T
  if s.make and not file then
    T = { names = {}, cols = {}, n = 0 }
    for k, c in ipairs(s.columns) do T.names[k], T.cols[c[1]] = c[1], {} T.cols[k] = T.cols[c[1]] end
    for i, r in ipairs(s.make(lang)) do T.n = i for k in ipairs(T.names) do T.cols[k][i] = r[k] end end
  else
    local path, err = file or s.file or s.default
    if not G.findfile(path) then
      if s.get then error("Datensatz '" .. name .. "': die Datei '" .. path .. "' fehlt; sie wird nicht mitgeliefert, bitte herunterladen von " .. s.get, 0) end
      error("Datensatz '" .. name .. "': die Datei '" .. path .. "' fehlt" .. (s.noncommercial and " (nicht im CTAN-Paket enthalten, siehe https://github.com/hhgym/hhgym-tex)" or ""), 0)
    end
    T, err = G.readcsv(path, { sep = (not s.file) and s.sep or nil, header = s.header, skip = s.skip })
    if not T then error(err, 0) end
    for new, old in pairs(s.map or {}) do
      if T.cols[old] and not T.cols[new] then T.cols[new] = T.cols[old] T.names[#T.names + 1] = new end
    end
  end
  cache[key] = T
  return T, s
end

local units = { ["\\hhpc"] = "pc", ["\\mega\\hhpc"] = "Mpc", ["\\degree"] = "$^\\circ$", ["\\milli\\arcsecond"] = "mas", ["\\arcminute"] = "$'$",
  ["\\hhLsun"] = "$L_\\odot$", ["\\hhMsun"] = "$M_\\odot$", ["\\hhRsun"] = "$R_\\odot$", ["\\hhMearth"] = "$M_\\oplus$", ["\\hhRearth"] = "$R_\\oplus$",
  ["\\kilo\\metre\\per\\second"] = "km/s", ["\\kilo\\metre"] = "km", ["\\kelvin"] = "K", ["\\second"] = "s", ["\\nano\\metre"] = "nm", irr = "W/(m$^2\\,$nm)",
  ["\\day"] = { "Tagen", "days" }, ["\\hhyr"] = { "Jahren", "years" }, ["\\hhau"] = { "AE", "au" } }
function D.column(s, name, lang)
  local de = lang == "de"
  for _, c in ipairs(s and s.columns or {}) do
    if c[1] == name then
      local u = c[5] and (units[c[5]] or c[5])
      if type(u) == "table" then u = u[de and 1 or 2] end
      return de and c[2] or c[3], c[4], u
    end
  end
end
-- Einheit fuer hhgym-base-units ("km/s"), ohne Einheit "1"
local plain = { ["\\hhpc"] = "pc", ["\\mega\\hhpc"] = "Mpc", ["\\kilo\\metre\\per\\second"] = "km/s", ["\\kilo\\metre"] = "km", ["\\kelvin"] = "K", ["\\second"] = "s",
  ["\\day"] = "d", ["\\hhyr"] = "yr", ["\\hhau"] = "au", ["\\hhMearth"] = "Mearth", ["\\hhRearth"] = "Rearth", ["\\hhMsun"] = "Msun", ["\\hhRsun"] = "Rsun", ["\\hhLsun"] = "Lsun", ["\\nano\\metre"] = "nm" }
function D.unit(s, name)
  for i, c in ipairs(s.columns) do if c[1] == name or tostring(i) == name then return plain[c[5] or ""] or "1" end end
  return "1"
end
function D.label(s, name, lang)
  local t, sym, u = D.column(s, name, lang)
  if t then return t .. (sym and " $" .. sym .. "$" or "") .. (u and " in " .. u or "") end
  local inner = name:match("^log10%((.*)%)$") or name:match("^lg%((.*)%)$")
  if inner then
    t, sym, u = D.column(s, inner, lang)
    if t and sym then return "$\\lg " .. sym .. "$ (" .. t .. (u and " in " .. u or "") .. ")" end
  end
  return name
end
return D
