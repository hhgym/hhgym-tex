-- hhgym-astro-calc-solar.lua -- Sonne: Fleckenzyklus (Hathaway-Form, Sporer-Gesetz,
-- synthetisches Schmetterlingsdiagramm), differentielle Rotation, Randverdunkelung,
-- isothermer Sonnenwind nach Parker mit Parker-Spirale.
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local S = require('hhgym-astro-calc-solar')   (registriert Modelle in hhgym-base-model)
--   S.cycles                    -> Zyklen 1 bis 25: Beginn (Jahr), Maximum (geglaettet, SILSO V2, gerundet)
--   S.hathaway(t, t0, A)         -> Fleckenrelativzahl eines Zyklus (Hathaway et al. 1994)
--   S.sunspots(t)                -> Summe der Zyklen (Modell, keine Messwerte)
--   S.butterfly(from, to, seed)  -> synthetische Flecken {t, Breite}
--   S.omega(lat)                 -> Rotationsrate (Grad/Tag), Snodgrass & Ulrich 1990
--   S.limb(mu, law)              -> Randverdunkelung I(mu)/I(1)
--   S.parker(r, T)               -> Sonnenwindgeschwindigkeit (km/s), r in Sonnenradien
local K = require('hhgym-base')
local U = require('hhgym-base-units')
local N = require('hhgym-cas-num')
local Mo = require('hhgym-base-model')
local S = {}

local exp, log, sqrt, pi, sin, cos, abs = math.exp, math.log, math.sqrt, math.pi, math.sin, math.cos, math.abs

-----------------------------------------------------------------------------
-- Fleckenzyklen: Beginn (Minimum) und Maximum der geglaetteten Monatsmittel
-- (SILSO, Version 2; gerundet; Zyklus 25 vorlaeufig)
-----------------------------------------------------------------------------
S.cycles = {
  { 1, 1755.2, 144.1 }, { 2, 1766.5, 193.0 }, { 3, 1775.5, 264.3 }, { 4, 1784.7, 235.3 },
  { 5, 1798.3, 82.0 }, { 6, 1810.6, 81.2 }, { 7, 1823.3, 119.2 }, { 8, 1833.9, 244.9 },
  { 9, 1843.5, 219.9 }, { 10, 1855.9, 186.2 }, { 11, 1867.2, 234.0 }, { 12, 1878.9, 124.4 },
  { 13, 1890.2, 146.5 }, { 14, 1902.0, 107.1 }, { 15, 1913.6, 175.7 }, { 16, 1923.6, 130.2 },
  { 17, 1933.8, 198.6 }, { 18, 1944.2, 218.7 }, { 19, 1954.3, 285.0 }, { 20, 1964.8, 156.6 },
  { 21, 1976.2, 232.9 }, { 22, 1986.7, 212.5 }, { 23, 1996.4, 180.3 }, { 24, 2008.9, 116.4 },
  { 25, 2019.9, 160.9 },
}

-- Hathaway, Wilson & Reichmann (1994): R(t) = a x^3 / (exp(x^2/b^2) - c), x = t - t0 in Monaten
-- b = 27,12 + 25,15/(a*1000)^(1/4), c = 0,71; a so gewaehlt, dass das Maximum A ist
local function hshape(x, a, b, c)
  if x <= 0 then return 0 end
  return a * x ^ 3 / (exp(x * x / (b * b)) - c)
end
local acache = {}
function S.hathaway_a(A)
  if acache[A] then return acache[A] end
  local function peak(a)
    local b = 27.12 + 25.15 / (a * 1000) ^ 0.25
    local m = 0
    for x = 1, 200 do m = math.max(m, hshape(x, a, b, 0.71)) end
    return m
  end
  local lo, hi = 1e-5, 1e-1
  for _ = 1, 60 do
    local mid = sqrt(lo * hi)
    if peak(mid) < A then lo = mid else hi = mid end
  end
  acache[A] = sqrt(lo * hi)
  return acache[A]
end
function S.hathaway(t, t0, A)
  local a = S.hathaway_a(A)
  local b = 27.12 + 25.15 / (a * 1000) ^ 0.25
  return hshape((t - t0) * 12, a, b, 0.71)
end
function S.cycleat(t)
  local cur
  for _, c in ipairs(S.cycles) do if c[2] <= t then cur = c end end
  return cur
end
-- Modell der Fleckenrelativzahl: Summe der ueberlappenden Zyklen
function S.sunspots(t, list)
  local s = 0
  for _, c in ipairs(list or S.cycles) do
    if t >= c[2] and t < c[2] + 16 then s = s + S.hathaway(t, c[2], c[3]) end
  end
  return s
end

-- Sporer-Gesetz: mittlere Breite der Flecken (Grad) im Zyklus, Hathaway (2011)
function S.latitude(tau)  -- tau in Jahren seit Zyklusbeginn
  return 28 * exp(-tau * 12 / 90)
end
-- Synthetisches Schmetterlingsdiagramm: Liste {t, Breite, Flaeche}
function S.butterfly(from, to, seed, density)
  local R = N.rng(seed or 1)
  local out = {}
  local dt = 27.2753 / 365.25   -- eine Carrington-Rotation in Jahren
  density = density or 0.12
  local t = from
  while t <= to do
    for _, c in ipairs(S.cycles) do
      local tau = t - c[2]
      if tau >= -1 and tau < 14 then
        local Rz = S.hathaway(t, c[2], c[3])
        local n = math.floor(Rz * density + R.uniform())
        local lat0 = S.latitude(math.max(tau, 0))
        for _ = 1, n do
          local lat = R.normal(lat0, 3 + 0.15 * lat0)
          if lat > 2 then
            local hemi = R.uniform() < 0.5 and -1 or 1
            out[#out + 1] = { t + R.uniform(0, dt), hemi * lat, R.uniform() }
          end
        end
      end
    end
    t = t + dt
  end
  return out
end

-----------------------------------------------------------------------------
-- Differentielle Rotation (Snodgrass & Ulrich 1990, Doppler; siderisch, Grad/Tag)
-----------------------------------------------------------------------------
S.rotlaws = {
  doppler = { 14.713, -2.396, -1.787, ref = "Snodgrass \\& Ulrich (1990)" },
  spots = { 14.531, -2.75, 0, ref = "Howard et al. (1984)" },
}
function S.omega(lat, law)
  local c = S.rotlaws[law or "doppler"] or S.rotlaws.doppler
  local s2 = sin(math.rad(lat)) ^ 2
  return c[1] + c[2] * s2 + c[3] * s2 * s2
end
function S.period(lat, law, synodic)
  local w = S.omega(lat, law)
  if synodic then w = w - 360 / 365.256363 end   -- Bewegung der Erde
  return 360 / w
end

-----------------------------------------------------------------------------
-- Randverdunkelung I(mu)/I(1), mu = cos theta = sqrt(1 - r^2)
-----------------------------------------------------------------------------
S.limblaws = {
  eddington = { de = "Eddington (grau)", en = "Eddington (grey)" },
  linear = { de = "linear, $u = 0{,}6$", en = "linear, $u = 0.6$" },
  quadratic = { de = "quadratisch (V-Band)", en = "quadratic (V band)" },
}
function S.limb(mu, law, u1, u2)
  law = law or "eddington"
  if law == "eddington" then return (2 + 3 * mu) / 5 end
  if law == "linear" then u1 = u1 or 0.6; return 1 - u1 * (1 - mu) end
  if law == "quadratic" then
    u1, u2 = u1 or 0.47, u2 or 0.23      -- Sonne im V-Band (Pierce & Slaughter 1977, genaehert)
    return 1 - u1 * (1 - mu) - u2 * (1 - mu) ^ 2
  end
  error("Randverdunkelung '" .. tostring(law) .. "' unbekannt", 0)
end

-----------------------------------------------------------------------------
-- Isothermer Sonnenwind (Parker 1958): u - ln u = 4 ln(r/rc) + 4 rc/r - 3, u = (v/cs)^2
-----------------------------------------------------------------------------
local mp, kB = 1.67262192e-27, U.const.kB.value
local GM = U.const.G.value * U.const.Msun.value
local Rsun = U.const.Rsun.value
local AU = 1.495978707e11
-- unterer Zweig W_{-1} der Lambert-W-Funktion fuer -1/e < x < 0
local function lambertWm1(x)
  if x >= 0 or x < -1 / exp(1) then return nil end
  local w = (x > -0.25) and (log(-x) - log(-log(-x))) or (-1 - sqrt(2 * (1 + exp(1) * x)))
  for _ = 1, 100 do
    local ew = exp(w)
    local f = w * ew - x
    local wn = w - f / (ew * (w + 1) - (w + 2) * f / (2 * w + 2))
    if abs(wn - w) < 1e-14 * abs(wn) then return wn end
    w = wn
  end
  return w
end
function S.parker_cs(T) return sqrt(2 * kB * T / mp) end   -- m/s, vollstaendig ionisierter Wasserstoff
function S.parker_rc(T) return GM / (2 * S.parker_cs(T) ^ 2) end   -- m
-- Geschwindigkeit (km/s) bei r (Sonnenradien) und Koronatemperatur T (K)
function S.parker(r, T, branch)
  local cs = S.parker_cs(T)
  local rc = S.parker_rc(T)
  local x = r * Rsun / rc
  local D = 4 * log(x) + 4 / x - 3
  -- u - ln u = D  ->  u = -W(-exp(-D))
  local arg = -exp(-D)
  local u
  local super = (branch == "super") or (branch == nil and x > 1)
  if abs(x - 1) < 1e-9 then u = 1
  elseif super then u = -lambertWm1(arg)
  else u = -N.lambertW(arg) end
  return sqrt(u) * cs / 1000
end
-- Winkel der Parker-Spirale (Grad gegen die Radialrichtung) bei r (AE)
S.omega_sun = 2 * pi / (25.38 * 86400)
function S.spiralangle(rAU, v)
  return math.deg(math.atan(S.omega_sun * rAU * AU / (v * 1000)))
end

-----------------------------------------------------------------------------
-- Modelle
-----------------------------------------------------------------------------
Mo.register{
  name = "sunspot-cycle", kind = "empirical",
  de = "Form eines Fleckenzyklus (Hathaway)", en = "shape of a sunspot cycle (Hathaway)",
  x = { sym = "t", unit = "yr", de = "Zeit seit Zyklusbeginn", en = "time since cycle start" },
  y = { sym = "R", unit = "1", de = "Fleckenrelativzahl", en = "sunspot number" },
  params = { { "A", "180", sym = "A", de = "Maximum", en = "maximum" } },
  f = function(t, P) return S.hathaway(t / U.parse("yr").f, 0, P.A) end,
  valid = function(t) return t >= 0 end,
  formula = "R = \\frac{a\\,x^3}{e^{x^2/b^2} - c},\\ x\\ \\mathrm{in\\ Monaten}", ref = "Hathaway, Wilson \\& Reichmann (1994)",
}
Mo.register{
  name = "sporer", kind = "empirical",
  de = "Spörer-Gesetz: mittlere Breite der Flecken", en = "Spörer's law: mean latitude of spots",
  x = { sym = "t", unit = "yr", de = "Zeit seit Zyklusbeginn", en = "time since cycle start" },
  y = { sym = "\\varphi", unit = "1", de = "Breite (Grad)", en = "latitude (degrees)" },
  params = {},
  f = function(t) return S.latitude(t / U.parse("yr").f) end,
  valid = function(t) return t >= 0 end,
  formula = "\\varphi = 28^\\circ\\,e^{-t/(90\\,\\mathrm{Monate})}", ref = "Hathaway (2011)",
}
Mo.register{
  name = "solar-rotation", kind = "empirical",
  de = "differentielle Rotation der Sonne", en = "differential rotation of the Sun",
  x = { sym = "\\varphi", unit = "1", de = "Breite (Grad)", en = "latitude (degrees)" },
  y = { sym = "P", unit = "d", de = "siderische Rotationsperiode", en = "sidereal rotation period" },
  params = {},
  f = function(lat) return S.period(lat) * 86400 end,
  formula = "\\Omega = A + B\\sin^2\\varphi + C\\sin^4\\varphi", ref = "Snodgrass \\& Ulrich (1990)",
}
Mo.register{
  name = "parker-wind", kind = "exact",
  de = "isothermer Sonnenwind (Parker)", en = "isothermal solar wind (Parker)",
  x = { sym = "r", unit = "Rsun", de = "Abstand", en = "distance" },
  y = { sym = "v", unit = "km/s", de = "Geschwindigkeit", en = "speed" },
  params = { { "T", "1e6 K", sym = "T", unit = "K", de = "Koronatemperatur", en = "coronal temperature" } },
  f = function(r, P) return S.parker(r / Rsun, P.T) * 1000 end,
  valid = function(r) return r >= Rsun end,
  formula = "\\frac{v^2}{c_s^2} - \\ln\\frac{v^2}{c_s^2} = 4\\ln\\frac{r}{r_c} + \\frac{4r_c}{r} - 3", ref = "Parker (1958)",
}
Mo.register{
  name = "limb-darkening", kind = "approx",
  de = "Randverdunkelung der Sonne", en = "limb darkening of the Sun",
  x = { sym = "r/R", unit = "1", de = "Abstand von der Scheibenmitte", en = "distance from disk centre" },
  y = { sym = "I/I_0", unit = "1", de = "Intensität", en = "intensity" },
  params = { { "u1", "0.47", sym = "u_1", de = "linearer Koeffizient", en = "linear coefficient" },
    { "u2", "0.23", sym = "u_2", de = "quadratischer Koeffizient", en = "quadratic coefficient" } },
  f = function(r, P) if r >= 1 then return 0 end return S.limb(sqrt(1 - r * r), "quadratic", P.u1, P.u2) end,
  valid = function(r) return r >= 0 and r <= 1 end,
  formula = "I/I_0 = 1 - u_1(1-\\mu) - u_2(1-\\mu)^2,\\ \\mu = \\sqrt{1 - r^2/R^2}", ref = "",
}

return S
