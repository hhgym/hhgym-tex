-- hhgym-astro-calc-astrophys.lua -- Astrophysikalische Modelle der hhgym-tex-Pakete
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local AP = require('hhgym-astro-calc-astrophys')   (registriert die Modelle in hhgym-base-model)
--   AP.complete(obj)  -> ergaenzt fehlende Groessen eines Objekts (L, R, T ueber
--                        Stefan-Boltzmann), Rueckgabe: Liste der ergaenzten Namen
--   AP.derived(obj, q)-> abgeleitete Groesse (gravity, escape velocity, density, ...)
--   AP.quantities     -> bekannte Groessen mit Dimension und Formelzeichen
-- Version 0.1 enthaelt die Grundmodelle (Kepler, Gravitation, Strahlungsfluss,
-- Hubble-Gesetz, Potenzgesetz, Gerade); weitere Gebiete folgen stufenweise.
local U = require('hhgym-base-units')
local Mo = require('hhgym-base-model')
local AP = {}

local pi, sqrt = math.pi, math.sqrt
local G, c = U.const.G.value, U.const.c.value
local sigma = U.const.sigma.value

-----------------------------------------------------------------------------
-- Groessen von Objekten
-----------------------------------------------------------------------------
AP.quantities = {
  mass        = { unit = "kg",  sym = "M", de = "Masse", en = "mass" },
  radius      = { unit = "m",   sym = "R", de = "Radius", en = "radius" },
  temperature = { unit = "K",   sym = "T_\\mathrm{eff}", de = "effektive Temperatur", en = "effective temperature" },
  luminosity  = { unit = "W",   sym = "L", de = "Leuchtkraft", en = "luminosity" },
  distance    = { unit = "m",   sym = "d", de = "Entfernung", en = "distance" },
  semimajor   = { unit = "m",   sym = "a", de = "große Halbachse", en = "semi-major axis" },
  period      = { unit = "s",   sym = "P", de = "Umlaufzeit", en = "orbital period" },
  eccentricity = { unit = "1",  sym = "e", de = "Exzentrizität", en = "eccentricity" },
  inclination = { unit = "deg", sym = "i", de = "Bahnneigung", en = "inclination" },
  albedo      = { unit = "1",   sym = "A", de = "Albedo", en = "albedo" },
  gravity     = { unit = "m/s^2", sym = "g", de = "Fallbeschleunigung an der Oberfläche", en = "surface gravity", derived = true },
  ["escape velocity"] = { unit = "km/s", sym = "v_\\mathrm{esc}", de = "Fluchtgeschwindigkeit", en = "escape velocity", derived = true },
  density     = { unit = "kg/m^3", sym = "\\bar\\rho", de = "mittlere Dichte", en = "mean density", derived = true },
  flux        = { unit = "W/m^2", sym = "F", de = "Strahlungsflussdichte beim Beobachter", en = "flux at observer", derived = true },
}
-- deutsche Namen
local qalias = {
  Masse = "mass", Radius = "radius", Temperatur = "temperature", Leuchtkraft = "luminosity",
  Entfernung = "distance", Halbachse = "semimajor", ["semi-major axis"] = "semimajor",
  Umlaufzeit = "period", Periode = "period", ["Exzentrizität"] = "eccentricity",
  Bahnneigung = "inclination", Fallbeschleunigung = "gravity", Fluchtgeschwindigkeit = "escape velocity",
  Dichte = "density", Fluss = "flux", mag = nil, ["escape-velocity"] = "escape velocity",
}
function AP.qname(q) return qalias[q] or q end

-- Stefan-Boltzmann: zwei von L, R, T ergeben die dritte
function AP.complete(o)
  local added = {}
  if o.radius and o.temperature and not o.luminosity then
    o.luminosity = 4 * pi * o.radius ^ 2 * sigma * o.temperature ^ 4; added[#added + 1] = "luminosity"
  elseif o.luminosity and o.temperature and not o.radius then
    o.radius = sqrt(o.luminosity / (4 * pi * sigma * o.temperature ^ 4)); added[#added + 1] = "radius"
  elseif o.luminosity and o.radius and not o.temperature then
    o.temperature = (o.luminosity / (4 * pi * o.radius ^ 2 * sigma)) ^ 0.25; added[#added + 1] = "temperature"
  end
  return added
end

function AP.derived(o, q)
  if o[q] then return o[q] end
  if q == "gravity" and o.mass and o.radius then return G * o.mass / o.radius ^ 2 end
  if q == "escape velocity" and o.mass and o.radius then return sqrt(2 * G * o.mass / o.radius) end
  if q == "density" and o.mass and o.radius then return o.mass / (4 / 3 * pi * o.radius ^ 3) end
  if q == "flux" and o.luminosity and o.distance then return o.luminosity / (4 * pi * o.distance ^ 2) end
  return nil
end

-----------------------------------------------------------------------------
-- Grundmodelle
-----------------------------------------------------------------------------
local Mpar = { "M", "1 Msun", sym = "M", objkey = "mass", de = "Zentralmasse", en = "central mass" }

Mo.register{
  name = "kepler-period", aliases = { "kepler3" }, kind = "exact",
  de = "Drittes Keplersches Gesetz", en = "Kepler's third law",
  x = { sym = "a", unit = "au", de = "große Halbachse", en = "semi-major axis" },
  y = { sym = "T", unit = "yr", de = "Umlaufzeit", en = "orbital period" },
  params = { Mpar, { "m", "0 kg", sym = "m", objkey = "mass", de = "Masse des umlaufenden Körpers", en = "mass of the orbiting body" } },
  f = function(a, P) return 2 * pi * sqrt(a ^ 3 / (G * (P.M + P.m))) end,
  inverse = function(T, P) return (G * (P.M + P.m) * (T / (2 * pi)) ^ 2) ^ (1 / 3) end,
  formula = "T = 2\\pi\\sqrt{\\frac{a^3}{G\\,(M+m)}}",
  ref = "Newton, Principia (1687)",
}

Mo.register{
  name = "circular-velocity", kind = "exact",
  de = "Kreisbahngeschwindigkeit", en = "circular orbital velocity",
  x = { sym = "r", unit = "au", de = "Bahnradius", en = "orbital radius" },
  y = { sym = "v", unit = "km/s", de = "Bahngeschwindigkeit", en = "orbital velocity" },
  params = { Mpar },
  f = function(r, P) return sqrt(G * P.M / r) end,
  formula = "v = \\sqrt{\\frac{GM}{r}}", ref = "Newton",
}

Mo.register{
  name = "escape-velocity", kind = "exact",
  de = "Fluchtgeschwindigkeit", en = "escape velocity",
  x = { sym = "r", unit = "au", de = "Abstand", en = "distance" },
  y = { sym = "v_\\mathrm{esc}", unit = "km/s", de = "Fluchtgeschwindigkeit", en = "escape velocity" },
  params = { Mpar },
  f = function(r, P) return sqrt(2 * G * P.M / r) end,
  formula = "v_\\mathrm{esc} = \\sqrt{\\frac{2GM}{r}}", ref = "Newton",
}

Mo.register{
  name = "gravity-force", kind = "exact",
  de = "Gravitationsgesetz", en = "Newton's law of gravitation",
  x = { sym = "r", unit = "Rearth", de = "Abstand", en = "distance" },
  y = { sym = "F", unit = "N", de = "Gravitationskraft", en = "gravitational force" },
  params = { { "M", "1 Mearth", sym = "M", objkey = "mass", de = "Zentralmasse", en = "central mass" },
    { "m", "1 kg", sym = "m", objkey = "mass", de = "Probemasse", en = "test mass" } },
  f = function(r, P) return G * P.M * P.m / r ^ 2 end,
  formula = "F = G\\,\\frac{Mm}{r^2}", ref = "Newton",
}

Mo.register{
  name = "gravity-potential", kind = "exact",
  de = "Gravitationspotential", en = "gravitational potential",
  x = { sym = "r", unit = "Rearth", de = "Abstand", en = "distance" },
  y = { sym = "\\Phi", unit = "MJ/kg", de = "Potential", en = "potential" },
  params = { { "M", "1 Mearth", sym = "M", objkey = "mass", de = "Zentralmasse", en = "central mass" } },
  f = function(r, P) return -G * P.M / r end,
  formula = "\\Phi = -\\frac{GM}{r}", ref = "Newton",
}

Mo.register{
  name = "flux", aliases = { "inverse-square" }, kind = "exact",
  de = "Strahlungsflussdichte (Abstandsgesetz)", en = "flux (inverse-square law)",
  x = { sym = "d", unit = "au", de = "Abstand", en = "distance" },
  y = { sym = "F", unit = "W/m^2", de = "Strahlungsflussdichte", en = "flux" },
  params = { { "L", "1 Lsun", sym = "L", objkey = "luminosity", de = "Leuchtkraft", en = "luminosity" } },
  f = function(d, P) return P.L / (4 * pi * d ^ 2) end,
  formula = "F = \\frac{L}{4\\pi d^2}", ref = "",
}

Mo.register{
  name = "hubble-law", aliases = { "hubble" }, kind = "approx",
  de = "Hubble-Lemaître-Gesetz", en = "Hubble-Lemaître law",
  x = { sym = "d", unit = "Mpc", de = "Entfernung", en = "distance" },
  y = { sym = "v", unit = "km/s", de = "Fluchtgeschwindigkeit", en = "recession velocity" },
  params = { { "H0", "70 km/(s Mpc)", sym = "H_0", de = "Hubble-Konstante", en = "Hubble constant" } },
  f = function(d, P) return P.H0 * d end,
  valid = function(d, P) return P.H0 * d < 0.1 * c end,
  validtext_de = "nur für kleine Rotverschiebungen ($v \\ll c$)",
  validtext_en = "only for small redshifts ($v \\ll c$)",
  formula = "v = H_0\\,d", ref = "Lemaître (1927), Hubble (1929)",
}

Mo.register{
  name = "power-law", kind = "empirical", generic = true,
  de = "Potenzgesetz", en = "power law",
  x = { sym = "x", unit = "1", de = "x", en = "x" },
  y = { sym = "y", unit = "1", de = "y", en = "y" },
  params = { { "A", "1", sym = "A" }, { "k", "1", sym = "k" } },
  f = function(x, P) return P.A * x ^ P.k end,
  formula = "y = A\\,x^k",
}

Mo.register{
  name = "linear", kind = "empirical", generic = true,
  de = "Gerade", en = "straight line",
  x = { sym = "x", unit = "1", de = "x", en = "x" },
  y = { sym = "y", unit = "1", de = "y", en = "y" },
  params = { { "a", "0", sym = "a" }, { "b", "1", sym = "b" } },
  f = function(x, P) return P.a + P.b * x end,
  formula = "y = a + b\\,x",
}

return AP
