-- hhgym-astro-calc-stars.lua -- Sterne: Zustandsgroessen, empirische Beziehungen, Polytropen,
-- Supernova- und Pulsarmodelle, kleine Sternliste fuer HR-Diagramme
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local S = require('hhgym-astro-calc-stars')   (registriert Modelle in hhgym-base-model)
--   S.list                 -> mitgelieferte Sterne (gerundete Literaturwerte)
--   S.bc(T)                -> bolometrische Korrektur (Flower 1996, Torres 2010)
--   S.teff_bv(bv), S.bv_teff(T)  -> Farbindex B-V <-> effektive Temperatur
--   S.ml(M), S.mr(M), S.zams(M)  -> Hauptreihe (Potenzgesetze), Werte in Sonneneinheiten
--   S.lane_emden(n, xmax, h)     -> Liste {xi, theta, dtheta} bis zur ersten Nullstelle
--   S.arnett(t, MNi, taum)       -> Leuchtkraft einer Typ-Ia-Supernova (W), t in Tagen
--   S.pulsars              -> bekannte Pulsare {name, P, Pdot}
local U = require('hhgym-base-units')
local Mo = require('hhgym-base-model')
local S = {}

local exp, log, log10, sqrt, pi = math.exp, math.log, math.log10, math.sqrt, math.pi
local Lsun, Rsun, Msun = U.const.Lsun.value, U.const.Rsun.value, U.const.Msun.value
local Tsun = 5772
local yr = 365.25 * 86400
S.Mbolsun = 4.74      -- IAU 2015 B2

-----------------------------------------------------------------------------
-- Mitgelieferte Sterne: Name (de, en), Spektraltyp, Teff (K), L (Lsun), B-V, M_V,
-- Gruppe (ms Hauptreihe, giant Riese, supergiant Ueberriese, wd Weisser Zwerg),
-- label: im Diagramm beschriften. Gerundete Literaturwerte (Richtwerte).
-----------------------------------------------------------------------------
S.list = {
  { "Sonne", "Sun", "G2\\,V", 5772, 1, 0.65, 4.83, "ms", label = true },
  { "Sirius A", "Sirius A", "A1\\,V", 9940, 25.4, 0.00, 1.42, "ms", label = true },
  { "Sirius B", "Sirius B", "DA2", 25000, 0.025, -0.03, 11.18, "wd", label = true },
  { "Canopus", "Canopus", "A9\\,II", 7350, 10700, 0.15, -5.53, "supergiant" },
  { "Arktur", "Arcturus", "K1.5\\,III", 4290, 170, 1.23, -0.30, "giant", label = true },
  { "$\\alpha$ Cen A", "$\\alpha$ Cen A", "G2\\,V", 5790, 1.52, 0.71, 4.38, "ms" },
  { "$\\alpha$ Cen B", "$\\alpha$ Cen B", "K1\\,V", 5260, 0.50, 0.88, 5.71, "ms" },
  { "Proxima Cen", "Proxima Cen", "M5.5\\,V", 3040, 0.0017, 1.82, 15.5, "ms", label = true },
  { "Wega", "Vega", "A0\\,V", 9600, 40, 0.00, 0.58, "ms", label = true },
  { "Rigel", "Rigel", "B8\\,Ia", 12100, 120000, -0.03, -7.84, "supergiant", label = true },
  { "Prokyon A", "Procyon A", "F5\\,IV", 6530, 6.9, 0.42, 2.66, "ms" },
  { "Prokyon B", "Procyon B", "DQZ", 7740, 0.00049, nil, 13.0, "wd" },
  { "Achernar", "Achernar", "B6\\,V", 15000, 3150, -0.16, -1.46, "ms" },
  { "Beteigeuze", "Betelgeuse", "M1\\,Ia", 3600, 100000, 1.85, -5.85, "supergiant", label = true },
  { "Hadar", "Hadar", "B1\\,III", 25000, 41700, -0.23, -5.42, "giant" },
  { "Altair", "Altair", "A7\\,V", 7700, 10.6, 0.22, 2.22, "ms" },
  { "Aldebaran", "Aldebaran", "K5\\,III", 3910, 440, 1.54, -0.64, "giant", label = true },
  { "Antares", "Antares", "M1\\,Ib", 3570, 75900, 1.83, -5.28, "supergiant" },
  { "Spica", "Spica", "B1\\,III--IV", 22400, 20500, -0.23, -3.55, "giant", label = true },
  { "Pollux", "Pollux", "K0\\,III", 4670, 33, 1.00, 1.08, "giant" },
  { "Fomalhaut", "Fomalhaut", "A3\\,V", 8590, 16.6, 0.09, 1.72, "ms" },
  { "Deneb", "Deneb", "A2\\,Ia", 8500, 196000, 0.09, -8.38, "supergiant", label = true },
  { "Mimosa", "Mimosa", "B0.5\\,III", 27000, 34000, -0.24, -3.92, "giant" },
  { "Regulus", "Regulus", "B8\\,IV", 12460, 288, -0.11, -0.52, "ms" },
  { "Polarstern", "Polaris", "F7\\,Ib", 6000, 1260, 0.60, -3.6, "supergiant", label = true },
  { "Bellatrix", "Bellatrix", "B2\\,III", 22000, 9200, -0.22, -2.78, "giant" },
  { "$\\zeta$ Pup", "$\\zeta$ Pup", "O4\\,I", 40000, 550000, -0.27, -5.95, "supergiant" },
  { "$\\tau$ Ceti", "$\\tau$ Ceti", "G8\\,V", 5340, 0.52, 0.72, 5.69, "ms" },
  { "$\\varepsilon$ Eri", "$\\varepsilon$ Eri", "K2\\,V", 5080, 0.34, 0.88, 6.19, "ms" },
  { "61 Cyg A", "61 Cyg A", "K5\\,V", 4530, 0.15, 1.18, 7.49, "ms" },
  { "Barnards Pfeilstern", "Barnard's Star", "M4\\,V", 3130, 0.0035, 1.73, 13.2, "ms" },
  { "Wolf 359", "Wolf 359", "M6\\,V", 2800, 0.0011, 2.0, 16.6, "ms" },
  { "Lalande 21185", "Lalande 21185", "M2\\,V", 3550, 0.021, 1.44, 10.46, "ms" },
  { "40 Eri B", "40 Eri B", "DA4", 16500, 0.013, 0.04, 11.0, "wd" },
  { "Van Maanens Stern", "Van Maanen's Star", "DZ7", 6000, 0.00017, 0.55, 14.2, "wd" },
  { "Denebola", "Denebola", "A3\\,V", 8500, 15, 0.09, 1.92, "ms" },
  { "Kochab", "Kochab", "K4\\,III", 4030, 390, 1.47, -0.87, "giant" },
  { "Mirfak", "Mirfak", "F5\\,Ib", 6350, 5000, 0.48, -4.5, "supergiant" },
  { "Gacrux", "Gacrux", "M3.5\\,III", 3630, 820, 1.60, -0.56, "giant" },
  { "Adhara", "Adhara", "B2\\,II", 22200, 38700, -0.21, -4.1, "giant" },
}
local function key(s) return (tostring(s):lower():gsub("[%s%$\\%-_']", "")) end
S.index = {}
for _, s in ipairs(S.list) do
  S.index[key(s[1])] = s
  S.index[key(s[2])] = s
end
function S.find(name) return S.index[key(name)] end

-----------------------------------------------------------------------------
-- Farben und Helligkeiten
-----------------------------------------------------------------------------
-- bolometrische Korrektur BC_V(Teff): Flower (1996), Koeffizienten nach Torres (2010)
function S.bc(T)
  local x = log10(T)
  local c
  if x < 3.70 then
    c = { -0.190537291496456e5, 0.155144866764412e5, -0.421278819301717e4, 0.381476328422343e3 }
  elseif x < 3.90 then
    c = { -0.370510203809015e5, 0.385672629965804e5, -0.150651486316025e5, 0.261724637119416e4,
      -0.170623810323864e3 }
  else
    c = { -0.118115450538963e6, 0.137145973583929e6, -0.636233812100225e5, 0.147412923562646e5,
      -0.170587278406872e4, 0.788731721804990e2 }
  end
  local s = 0
  for i = #c, 1, -1 do s = s * x + c[i] end
  return s
end
-- absolute visuelle Helligkeit aus L (Lsun) und T
function S.mv(L, T) return S.Mbolsun - 2.5 * log10(L) - S.bc(T) end
-- Leuchtkraft (Lsun) aus M_V und T
function S.lum(MV, T) return 10 ^ ((S.Mbolsun - MV - S.bc(T)) / 2.5) end

-- B-V <-> Teff fuer Hauptreihensterne: Tabelle nach Pecaut & Mamajek (2013), log T interpoliert
local BVT = { { 2650, 2.00 }, { 3060, 1.80 }, { 3550, 1.49 }, { 3850, 1.40 }, { 4440, 1.15 },
  { 5280, 0.82 }, { 5660, 0.68 }, { 5770, 0.65 }, { 5920, 0.59 }, { 6510, 0.44 }, { 7220, 0.30 },
  { 8080, 0.15 }, { 9700, 0.00 }, { 15700, -0.159 }, { 31400, -0.30 }, { 41400, -0.33 } }
function S.bv_teff(T)
  if T <= BVT[1][1] then return BVT[1][2] end
  if T >= BVT[#BVT][1] then return BVT[#BVT][2] end
  for i = 1, #BVT - 1 do
    local a, b = BVT[i], BVT[i + 1]
    if T <= b[1] then
      local u = (log10(T) - log10(a[1])) / (log10(b[1]) - log10(a[1]))
      return a[2] + u * (b[2] - a[2])
    end
  end
end
function S.teff_bv(bv)
  if bv >= BVT[1][2] then return BVT[1][1] end
  if bv <= BVT[#BVT][2] then return BVT[#BVT][1] end
  for i = 1, #BVT - 1 do
    local a, b = BVT[i], BVT[i + 1]
    if bv >= b[2] then
      local u = (bv - a[2]) / (b[2] - a[2])
      return 10 ^ (log10(a[1]) + u * (log10(b[1]) - log10(a[1])))
    end
  end
end
-- Ballesteros (2012): Teff aus B-V fuer Schwarzkoerper-aehnliche Sterne
function S.ballesteros(bv) return 4600 * (1 / (0.92 * bv + 1.7) + 1 / (0.92 * bv + 0.62)) end

-- Radius (Rsun) aus L (Lsun) und T
function S.radius(L, T) return sqrt(L) / (T / Tsun) ^ 2 end
-- L (Lsun) bei Radius R (Rsun) und T
function S.lumR(R, T) return R * R * (T / Tsun) ^ 4 end

-- Spektralklassen: Grenzen (K) und Mitte fuer Achsenbeschriftung
S.classes = { { "O", 30000, 50000 }, { "B", 10000, 30000 }, { "A", 7500, 10000 }, { "F", 6000, 7500 },
  { "G", 5200, 6000 }, { "K", 3700, 5200 }, { "M", 2400, 3700 } }
function S.class(T)
  for _, c in ipairs(S.classes) do if T >= c[2] then return c[1] end end
  return "M"
end

-----------------------------------------------------------------------------
-- Hauptreihe (stueckweise Potenzgesetze; Duric 2004, Salaris & Cassisi 2005)
-----------------------------------------------------------------------------
S.mlexp = nil   -- fester Exponent, sonst stueckweise
function S.ml(M, a)
  if a then return M ^ a end
  if M < 0.43 then return 0.23 * M ^ 2.3 end
  if M < 2 then return M ^ 4 end
  if M < 55 then return 1.4 * M ^ 3.5 end
  return 32000 * M
end
function S.mr(M)
  if M < 1 then return M ^ 0.8 end
  return M ^ 0.57
end
function S.zams(M)
  local L, R = S.ml(M), S.mr(M)
  return Tsun * (L / (R * R)) ^ 0.25, L, R
end
-- Hauptreihen-Lebensdauer (Jahre): t = 10^10 a * M / L
function S.lifetime(M, a) return 1e10 * M / S.ml(M, a) end

-- schematischer Entwicklungsweg eines Sterns mit 1 Sonnenmasse (log Teff, log L)
S.suntrack = {
  { 3.746, -0.15, "ZAMS", "north west" }, { 3.7613, 0.0 }, { 3.765, 0.25, "TAMS", "south east" }, { 3.73, 0.33 },
  { 3.69, 0.42 }, { 3.665, 0.6, "RGB", "west" }, { 3.62, 1.3 }, { 3.57, 2.2 }, { 3.50, 3.0 },
  { 3.47, 3.35, "He-Flash", "west" }, { 3.66, 1.75, "HB", "east" }, { 3.68, 1.7 }, { 3.64, 1.9 }, { 3.58, 2.6, "AGB", "east" },
  { 3.50, 3.3 }, { 3.47, 3.6 }, { 3.6, 3.65 }, { 4.0, 3.65 }, { 4.5, 3.6, "PN", "south" }, { 5.0, 3.3 },
  { 5.05, 2.5 }, { 4.95, 1.2 }, { 4.7, -0.3 }, { 4.4, -1.6, "WD", "north east" }, { 4.0, -3.0 }, { 3.8, -3.9 } }

-----------------------------------------------------------------------------
-- Anfangsmassenfunktion (normiert auf xi(1) = 1)
-----------------------------------------------------------------------------
function S.imf(m, kind)
  if kind == "kroupa" then
    if m < 0.08 then return (m / 0.08) ^ -0.3 * (0.08 / 0.5) ^ -1.3 * 0.5 ^ -2.3 end
    if m < 0.5 then return (m / 0.5) ^ -1.3 * 0.5 ^ -2.3 end
    return m ^ -2.3
  elseif kind == "chabrier" then
    if m <= 1 then
      local c = 0.158 / (m * log(10)) * exp(-(log10(m) - log10(0.079)) ^ 2 / (2 * 0.69 ^ 2))
      local c1 = 0.158 / log(10) * exp(-(log10(0.079)) ^ 2 / (2 * 0.69 ^ 2))
      return c / c1
    end
    return m ^ -2.3
  end
  return m ^ -2.35
end

-----------------------------------------------------------------------------
-- Lane-Emden-Gleichung (Polytrope n): theta'' + 2/xi theta' + theta^n = 0
-----------------------------------------------------------------------------
local LEcache = {}
function S.lane_emden(n, h)
  h = h or 0.002
  local ck = n .. "/" .. h
  if LEcache[ck] then return LEcache[ck] end
  local xi = 1e-4
  local th = 1 - xi * xi / 6 + n * xi ^ 4 / 120
  local dth = -xi / 3 + n * xi ^ 3 / 30
  local function f(x, y, z)
    local yn = y > 0 and y ^ n or 0
    return z, -yn - 2 * z / x
  end
  local out = { { 0, 1, 0 } }
  local xmax = n >= 5 and 40 or 40
  while xi < xmax do
    local k1y, k1z = f(xi, th, dth)
    local k2y, k2z = f(xi + h / 2, th + h / 2 * k1y, dth + h / 2 * k1z)
    local k3y, k3z = f(xi + h / 2, th + h / 2 * k2y, dth + h / 2 * k2z)
    local k4y, k4z = f(xi + h, th + h * k3y, dth + h * k3z)
    local nth = th + h / 6 * (k1y + 2 * k2y + 2 * k3y + k4y)
    local ndth = dth + h / 6 * (k1z + 2 * k2z + 2 * k3z + k4z)
    if nth <= 0 then
      local x1 = xi + h * th / (th - nth)
      out[#out + 1] = { x1, 0, dth }
      LEcache[ck] = out
      out.xi1 = x1
      return out
    end
    xi, th, dth = xi + h, nth, ndth
    out[#out + 1] = { xi, th, dth }
  end
  LEcache[ck] = out
  return out
end
function S.theta(xi, n)
  local t = S.lane_emden(n)
  if xi <= 0 then return 1 end
  local lo, hi = 1, #t
  if xi >= t[hi][1] then return t[hi][2] end
  while hi - lo > 1 do
    local m = math.floor((lo + hi) / 2)
    if t[m][1] <= xi then lo = m else hi = m end
  end
  local a, b = t[lo], t[hi]
  return a[2] + (b[2] - a[2]) * (xi - a[1]) / (b[1] - a[1])
end

-----------------------------------------------------------------------------
-- Supernovae: Arnett-Modell Typ Ia (Ni-56 -> Co-56 -> Fe-56), Typ-II-Vorlage
-----------------------------------------------------------------------------
local tNi, tCo = 8.8, 111.3                   -- Tage (mittlere Lebensdauer)
local eNi, eCo = 3.9e10 * 1e-4, 6.78e9 * 1e-4  -- W/kg (aus erg/s/g)
function S.decay(t, MNi)
  return MNi * ((eNi - eCo) * exp(-t / tNi) + eCo * exp(-t / tCo))
end
function S.arnett(t, MNi, taum)
  if t <= 0 then return 0 end
  local x = t / taum
  local y = taum / (2 * tNi)
  local s = taum * (tCo - tNi) / (2 * tCo * tNi)
  local n = 200
  local h = x / n
  local IA, IB = 0, 0
  for i = 0, n do
    local z = i * h
    local w = (i == 0 or i == n) and 1 or (i % 2 == 1 and 4 or 2)
    IA = IA + w * 2 * z * exp(-2 * z * y + z * z)
    IB = IB + w * 2 * z * exp(-2 * z * y + 2 * z * s + z * z)
  end
  IA, IB = IA * h / 3, IB * h / 3
  return MNi * exp(-x * x) * ((eNi - eCo) * IA + eCo * IB)
end
-- schematische Typ-II-P-Lichtkurve: Anstieg, Plateau, Abfall auf den Co-Schwanz
function S.snii(t, Lp, tp, MNi)
  if t <= 0 then return 0 end
  local tail = S.decay(t, MNi)
  local rise = 1 - exp(-t / 3)
  local plateau = Lp * rise * (1 - 0.25 * t / tp)
  local drop = 1 / (1 + exp((t - tp) / 5))
  return plateau * drop + tail * (1 - drop) + tail * drop * 0.2
end

-----------------------------------------------------------------------------
-- Pulsare: bekannte Objekte (P in s, Pdot in s/s)
-----------------------------------------------------------------------------
S.pulsars = {
  { "Krebs", "Crab", 0.0334, 4.21e-13 },
  { "Vela", "Vela", 0.0893, 1.25e-13 },
  { "Geminga", "Geminga", 0.237, 1.10e-14 },
  { "CP 1919+21", "CP 1919+21", 1.337, 1.35e-15 },
  { "Hulse-Taylor", "Hulse-Taylor", 0.0590, 8.6e-18 },
  { "PSR J0437$-$4715", "PSR J0437$-$4715", 0.00576, 5.7e-20 },
  { "PSR B1937+21", "PSR B1937+21", 0.00156, 1.05e-19 },
  { "Doppelpulsar A", "Double Pulsar A", 0.0227, 1.76e-18 },
  { "SGR 1806$-$20", "SGR 1806$-$20", 7.55, 7.5e-10 },
  { "PSR B0329+54", "PSR B0329+54", 0.715, 2.05e-15 },
}
S.Ipulsar = 1e38    -- Traegheitsmoment kg m^2
function S.pulsarB(P, Pd) return 3.2e19 * sqrt(P * Pd) end      -- Gauss
function S.pulsarAge(P, Pd) return P / (2 * Pd) / yr end         -- Jahre
function S.pulsarEdot(P, Pd) return 4 * pi * pi * S.Ipulsar * Pd / P ^ 3 end  -- W

-----------------------------------------------------------------------------
-- Cepheiden
-----------------------------------------------------------------------------
S.plcal = {
  benedict = { "V", -2.43, -4.05, "Benedict et al.\\ (2007)" },
  ["benedict-k"] = { "K", -3.32, -5.71, "Benedict et al.\\ (2007)" },
}

-----------------------------------------------------------------------------
-- Modelle fuer pgfplots
-----------------------------------------------------------------------------
local Mpar = { "mass", "1 Msun", sym = "M", objkey = "mass", de = "Masse", en = "mass" }
Mo.register{
  name = "mass-luminosity", kind = "empirical",
  de = "Masse-Leuchtkraft-Beziehung der Hauptreihe", en = "main-sequence mass-luminosity relation",
  x = { sym = "M", unit = "Msun", de = "Masse", en = "mass" },
  y = { sym = "L", unit = "Lsun", de = "Leuchtkraft", en = "luminosity" },
  params = { { "a", "0", sym = "a", de = "Exponent (0: stückweise)", en = "exponent (0: piecewise)" } },
  f = function(M, P) local a = P.a ~= 0 and P.a or nil; return S.ml(M / Msun, a) * Lsun end,
  valid = function(M) return M > 0.08 * Msun and M < 120 * Msun end,
  validtext_de = "für $0{,}08 < M/M_\\odot < 120$", validtext_en = "for $0.08 < M/M_\\odot < 120$",
  formula = "L/L_\\odot = 0{,}23\\,(M/M_\\odot)^{2{,}3},\\ (M/M_\\odot)^{4},\\ 1{,}4\\,(M/M_\\odot)^{3{,}5},\\ 32\\,000\\,M/M_\\odot",
  ref = "Duric (2004)",
}
Mo.register{
  name = "mass-radius", kind = "empirical",
  de = "Masse-Radius-Beziehung der Hauptreihe", en = "main-sequence mass-radius relation",
  x = { sym = "M", unit = "Msun", de = "Masse", en = "mass" },
  y = { sym = "R", unit = "Rsun", de = "Radius", en = "radius" },
  params = {},
  f = function(M) return S.mr(M / Msun) * Rsun end,
  valid = function(M) return M > 0.08 * Msun and M < 120 * Msun end,
  formula = "R/R_\\odot = (M/M_\\odot)^{0{,}8}\\ (M<M_\\odot),\\ (M/M_\\odot)^{0{,}57}",
  ref = "Demircan \\& Kahraman (1991)",
}
Mo.register{
  name = "ms-lifetime", kind = "approx",
  de = "Verweildauer auf der Hauptreihe", en = "main-sequence lifetime",
  x = { sym = "M", unit = "Msun", de = "Masse", en = "mass" },
  y = { sym = "t", unit = "yr", de = "Lebensdauer", en = "lifetime" },
  params = {},
  f = function(M) return S.lifetime(M / Msun) * yr end,
  valid = function(M) return M > 0.08 * Msun and M < 120 * Msun end,
  formula = "t \\approx 10^{10}\\,\\mathrm{a}\\cdot\\frac{M/M_\\odot}{L/L_\\odot}", ref = "",
}
Mo.register{
  name = "stefan-boltzmann-radius", kind = "exact",
  de = "Leuchtkraft bei festem Radius (Linie im HRD)", en = "luminosity at fixed radius (line in the HRD)",
  x = { sym = "T", unit = "K", de = "effektive Temperatur", en = "effective temperature" },
  y = { sym = "L", unit = "Lsun", de = "Leuchtkraft", en = "luminosity" },
  params = { { "radius", "1 Rsun", sym = "R", objkey = "radius", de = "Radius", en = "radius" } },
  f = function(T, P) return 4 * pi * P.radius ^ 2 * U.const.sigma.value * T ^ 4 end,
  formula = "L = 4\\pi R^2\\sigma T^4", ref = "Stefan (1879), Boltzmann (1884)",
}
Mo.register{
  name = "imf", kind = "empirical",
  de = "Anfangsmassenfunktion (normiert bei $1\\,M_\\odot$)", en = "initial mass function (normalised at $1\\,M_\\odot$)",
  x = { sym = "m", unit = "Msun", de = "Masse", en = "mass" },
  y = { sym = "\\xi(m)/\\xi(1)", unit = "1", de = "relative Häufigkeit", en = "relative number" },
  params = { { "kind", "0", sym = "k", de = "0 Salpeter, 1 Kroupa, 2 Chabrier", en = "0 Salpeter, 1 Kroupa, 2 Chabrier" } },
  f = function(m, P)
    local k = ({ [0] = "salpeter", [1] = "kroupa", [2] = "chabrier" })[math.floor(P.kind + 0.5)] or "salpeter"
    return S.imf(m / Msun, k)
  end,
  formula = "\\xi(m) \\propto m^{-2{,}35}", ref = "Salpeter (1955), Kroupa (2001), Chabrier (2003)",
}
Mo.register{
  name = "lane-emden", kind = "numeric",
  de = "Lane-Emden-Gleichung (Polytrope)", en = "Lane-Emden equation (polytrope)",
  x = { sym = "\\xi", unit = "1", de = "dimensionsloser Radius", en = "dimensionless radius" },
  y = { sym = "\\theta", unit = "1", de = "Lösung", en = "solution" },
  params = { { "n", "3", sym = "n", de = "Polytropenindex", en = "polytropic index" } },
  f = function(x, P) return S.theta(x, P.n) end,
  formula = "\\frac{1}{\\xi^2}\\frac{\\mathrm d}{\\mathrm d\\xi}\\left(\\xi^2\\frac{\\mathrm d\\theta}{\\mathrm d\\xi}\\right) = -\\theta^n",
  ref = "Lane (1870), Emden (1907)",
}
Mo.register{
  name = "polytrope-density", kind = "numeric",
  de = "Dichteprofil einer Polytrope", en = "density profile of a polytrope",
  x = { sym = "r/R", unit = "1", de = "relativer Radius", en = "relative radius" },
  y = { sym = "\\rho/\\rho_c", unit = "1", de = "relative Dichte", en = "relative density" },
  params = { { "n", "3", sym = "n", de = "Polytropenindex", en = "polytropic index" } },
  f = function(x, P)
    local t = S.lane_emden(P.n)
    local x1 = t.xi1 or t[#t][1]
    local th = S.theta(x * x1, P.n)
    return th > 0 and th ^ P.n or 0
  end,
  formula = "\\rho = \\rho_c\\,\\theta^n(\\xi)", ref = "Emden (1907)",
}
Mo.register{
  name = "sn-ia-arnett", kind = "numeric",
  de = "Lichtkurve einer Supernova Typ Ia (Arnett-Modell)", en = "type Ia supernova light curve (Arnett model)",
  x = { sym = "t", unit = "d", de = "Zeit nach der Explosion", en = "time after explosion" },
  y = { sym = "L", unit = "W", de = "Leuchtkraft", en = "luminosity" },
  params = { { "nickel", "0.6 Msun", sym = "M_\\mathrm{Ni}", de = "Nickelmasse", en = "nickel mass" },
    { "taum", "10 d", sym = "\\tau_m", de = "Diffusionszeit", en = "diffusion time" } },
  f = function(t, P) return S.arnett(t / 86400, P.nickel, P.taum / 86400) end,
  formula = "L(t) = M_\\mathrm{Ni}\\,e^{-x^2}\\!\\left[(\\varepsilon_\\mathrm{Ni}-\\varepsilon_\\mathrm{Co})\\!\\int_0^x\\!A\\,\\mathrm dz + \\varepsilon_\\mathrm{Co}\\!\\int_0^x\\!B\\,\\mathrm dz\\right]",
  ref = "Arnett (1982), Valenti et al.\\ (2008)",
}
Mo.register{
  name = "ni-co-decay", kind = "exact",
  de = "Energiefreisetzung des Zerfalls Ni-56 $\\to$ Co-56 $\\to$ Fe-56", en = "energy release of the decay Ni-56 $\\to$ Co-56 $\\to$ Fe-56",
  x = { sym = "t", unit = "d", de = "Zeit nach der Explosion", en = "time after explosion" },
  y = { sym = "L", unit = "W", de = "Leistung", en = "power" },
  params = { { "nickel", "0.6 Msun", sym = "M_\\mathrm{Ni}", de = "Nickelmasse", en = "nickel mass" } },
  f = function(t, P) return S.decay(t / 86400, P.nickel) end,
  formula = "L = M_\\mathrm{Ni}\\left[(\\varepsilon_\\mathrm{Ni}-\\varepsilon_\\mathrm{Co})e^{-t/\\tau_\\mathrm{Ni}} + \\varepsilon_\\mathrm{Co}e^{-t/\\tau_\\mathrm{Co}}\\right]",
  ref = "Nadyozhin (1994)",
}
Mo.register{
  name = "sn-iip-template", kind = "approx",
  de = "schematische Lichtkurve einer Supernova Typ II-P (Vorlage)", en = "schematic type II-P supernova light curve (template)",
  x = { sym = "t", unit = "d", de = "Zeit nach der Explosion", en = "time after explosion" },
  y = { sym = "L", unit = "W", de = "Leuchtkraft", en = "luminosity" },
  params = { { "plateau", "1e35 W", sym = "L_\\mathrm{p}", de = "Plateauleuchtkraft", en = "plateau luminosity" },
    { "length", "100 d", sym = "t_\\mathrm{p}", de = "Plateaudauer", en = "plateau length" },
    { "nickel", "0.05 Msun", sym = "M_\\mathrm{Ni}", de = "Nickelmasse", en = "nickel mass" } },
  f = function(t, P) return S.snii(t / 86400, P.plateau, P.length / 86400, P.nickel) end,
  formula = "\\text{Vorlage}", ref = "",
}
Mo.register{
  name = "cepheid-pl", kind = "empirical",
  de = "Perioden-Leuchtkraft-Beziehung der Cepheiden", en = "Cepheid period-luminosity relation",
  x = { sym = "P", unit = "d", de = "Periode", en = "period" },
  y = { sym = "M_V", unit = "1", de = "absolute Helligkeit", en = "absolute magnitude" },
  params = { { "band", "0", sym = "b", de = "0: V-Band, 1: K-Band", en = "0: V band, 1: K band" } },
  f = function(P, Q)
    local c = Q.band >= 0.5 and S.plcal["benedict-k"] or S.plcal.benedict
    return c[2] * (log10(P / 86400) - 1) + c[3]
  end,
  formula = "M_V = -2{,}43\\,(\\log P/\\mathrm d - 1) - 4{,}05", ref = "Benedict et al.\\ (2007)",
}
Mo.register{
  name = "distance-modulus", kind = "exact",
  de = "Entfernungsmodul", en = "distance modulus",
  x = { sym = "d", unit = "pc", de = "Entfernung", en = "distance" },
  y = { sym = "m-M", unit = "1", de = "Entfernungsmodul", en = "distance modulus" },
  params = {},
  f = function(d) return 5 * log10(d / U.parse("pc").f) - 5 end,
  formula = "m - M = 5\\log_{10}\\frac{d}{10\\,\\mathrm{pc}}", ref = "",
}

return S
