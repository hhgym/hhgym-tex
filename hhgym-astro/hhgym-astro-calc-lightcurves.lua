-- hhgym-astro-calc-lightcurves.lua -- Lichtkurven: Exoplanetentransit mit Randverdunkelung,
-- Sekundaerbedeckung und Phasenkurve, Bedeckungsveraenderliche, Radialgeschwindigkeit,
-- Pulsationsveraenderliche (Vorlagen), Masse-Radius von Planeten, Transmissionsspektren.
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local LC = require('hhgym-astro-calc-lightcurves')   (registriert Modelle in hhgym-base-model)
--   LC.blocked(z, p, u1, u2)  -> verdeckter Anteil des Sternlichts (Planet p, Abstand z in R*)
--   LC.system(par)            -> Bahn: par.P (d), par.a (a/R*), par.inc (Grad), par.e, par.w (Grad)
--   LC.pos(sys, t)            -> X, Y, Z (in R*), Z > 0: Planet vor dem Stern; t in d ab Transitmitte
--   LC.transit(sys, t)        -> relativer Fluss (Transit, Sekundaerbedeckung, Phasenkurve)
--   LC.contacts(sys)          -> t1..t4 (d), Tiefe, b, T14, T23
--   LC.binary(par, t)         -> relativer Fluss eines Bedeckungsveraenderlichen
--   LC.rv(par, t)             -> Radialgeschwindigkeit (m/s)
local U = require('hhgym-base-units')
local N = require('hhgym-cas-num')
local Mo = require('hhgym-base-model')
local OR = require('hhgym-astro-calc-orbits')
local AT = require('hhgym-lux-calc-atomic')
local LC = {}

local sin, cos, sqrt, pi, abs, acos, asin = math.sin, math.cos, math.sqrt, math.pi, math.abs, math.acos, math.asin
local exp, log, atan = math.exp, math.log, math.atan
local rad = math.rad
local G = U.const.G.value
local day = 86400

-----------------------------------------------------------------------------
-- Randverdunkelung und Bedeckung
-----------------------------------------------------------------------------
-- Intensitaet I(r)/I(0), r in Sternradien; quadratisches Gesetz
local function I(r, u1, u2)
  local mu = sqrt(math.max(0, 1 - r * r))
  return 1 - u1 * (1 - mu) - u2 * (1 - mu) ^ 2
end
LC.intensity = I
-- Gesamtfluss der Scheibe (analytisch): pi (1 - u1/3 - u2/6)
local function F0(u1, u2) return pi * (1 - u1 / 3 - u2 / 6) end

-- Anteil des Sternlichts, den eine dunkle Scheibe (Radius p, Mittenabstand z) verdeckt.
-- Numerisch: Integral ueber Ringe des Sterns, je Ring der Bogen innerhalb der Scheibe.
function LC.blocked(z, p, u1, u2, n)
  u1, u2 = u1 or 0, u2 or 0
  z = abs(z)
  if z >= 1 + p or p <= 0 then return 0 end
  local r0, r1 = math.max(0, z - p), math.min(1, z + p)
  if r1 <= r0 then return 0 end
  n = n or 160
  -- Stuetzstellen dichter am Rand (r = 1): Substitution r = r1 - (r1-r0) s^2 bei r1 = 1
  local function arc(r)
    if z < 1e-9 then return r < p and pi or 0 end
    if r <= 0 then return p > z and pi or 0 end
    if r < p - z then return pi end
    local c = (r * r + z * z - p * p) / (2 * r * z)
    if c <= -1 then return pi end
    if c >= 1 then return 0 end
    return acos(c)
  end
  local function simpson(a, b, m, g)
    if b <= a then return 0 end
    local h = (b - a) / m
    local sum = 0
    for i = 0, m do
      local r = a + i * h
      local w = (i == 0 or i == m) and 1 or (i % 2 == 1 and 4 or 2)
      sum = sum + w * g(r)
    end
    return sum * h / 3
  end
  local function g(r) return I(r, u1, u2) * 2 * r * arc(r) end
  -- innerhalb r < p - z liegt der ganze Ring in der Scheibe (Bogen pi): eigenes Teilintervall
  local rs = math.min(r1, p - z)
  local sum = 0
  if rs > r0 then
    sum = simpson(r0, rs, 40, function(r) return I(r, u1, u2) * 2 * pi * r end)
    r0 = rs
  end
  -- Wurzelverhalten an den Raendern: Substitution r = r0 + (r1-r0)(1 - cos u)/2
  sum = sum + simpson(0, pi, n, function(u)
    local r = r0 + (r1 - r0) * (1 - cos(u)) / 2
    return g(r) * (r1 - r0) * sin(u) / 2
  end)
  return sum / F0(u1, u2)
end

-- Ueberdeckter Anteil einer gleichmaessig hellen Scheibe (Radius p) durch eine
-- Scheibe vom Radius 1 im Abstand z (Planet hinter dem Stern)
function LC.overlap(z, p)
  z = abs(z)
  if z >= 1 + p then return 0 end
  if z <= 1 - p then return 1 end
  if z <= p - 1 then return 1 / (p * p) end
  local k0 = acos((p * p + z * z - 1) / (2 * p * z))
  local k1 = acos((1 - p * p + z * z) / (2 * z))
  local A = p * p * k0 + k1 - 0.5 * sqrt(math.max(0, 4 * z * z - (1 + z * z - p * p) ^ 2))
  return A / (pi * p * p)
end

-----------------------------------------------------------------------------
-- Bahn (Winn 2010): Transitmitte bei t = 0
-----------------------------------------------------------------------------
function LC.system(par)
  local s = { P = par.P or 3, a = par.a or 10, e = par.e or 0, w = par.w or 90,
    p = par.p or 0.1, u1 = par.u1 or 0.4, u2 = par.u2 or 0.25, fp = par.fp or 0,
    ag = par.ag, night = par.night or 0 }
  if par.b then
    local f = (1 - s.e * s.e) / (1 + s.e * sin(rad(s.w)))
    s.inc = math.deg(acos(math.min(1, par.b / (s.a * f))))
  else s.inc = par.inc or 90 end
  s.n = 2 * pi / s.P
  -- Perizentrumszeit relativ zur Transitmitte: wahre Anomalie im Transit f = 90 - w
  local ft = rad(90 - s.w)
  local E = 2 * atan(sqrt(1 - s.e) * sin(ft / 2), sqrt(1 + s.e) * cos(ft / 2))
  local M = E - s.e * sin(E)
  s.tp = -M / s.n
  s.b = s.a * cos(rad(s.inc)) * (1 - s.e * s.e) / (1 + s.e * sin(rad(s.w)))
  -- Rueckstrahlung (Lambert-Kugel): fp = Ag (p/a)^2
  if s.ag then s.fp = s.ag * (s.p / s.a) ^ 2 end
  return s
end
function LC.pos(s, t)
  local M = s.n * (t - s.tp)
  local E = OR.kepler_E(M, s.e)
  local f = 2 * atan(sqrt(1 + s.e) * sin(E / 2), sqrt(1 - s.e) * cos(E / 2))
  local r = s.a * (1 - s.e * cos(E))
  local wf = rad(s.w) + f
  local ci, si = cos(rad(s.inc)), sin(rad(s.inc))
  return -r * cos(wf), -r * sin(wf) * ci, r * sin(wf) * si, wf
end
-- Lambert-Phasenfunktion zum Phasenwinkel alpha
function LC.lambert(alpha)
  alpha = abs(alpha)
  return (sin(alpha) + (pi - alpha) * cos(alpha)) / pi
end
function LC.transit(s, t)
  local X, Y, Z, wf = LC.pos(s, t)
  local z = sqrt(X * X + Y * Y)
  local F = 1
  -- Phasenwinkel: cos alpha = -sin(w+f) sin i (alpha = 0: volle Phase hinter dem Stern)
  local ca = -sin(wf) * sin(rad(s.inc))
  local alpha = acos(math.max(-1, math.min(1, ca)))
  local fpl = 0
  if s.fp > 0 then
    fpl = s.night * s.fp + (1 - s.night) * s.fp * LC.lambert(alpha)
  end
  if Z > 0 then
    F = F - LC.blocked(z, s.p, s.u1, s.u2)
  elseif fpl > 0 then
    fpl = fpl * (1 - LC.overlap(z, s.p))
  end
  return (F + fpl) / (1 + (s.fp > 0 and s.fp * s.night or 0))
end
-- Kontaktzeiten durch Nullstellensuche um die Transitmitte
function LC.contacts(s)
  local function zz(t) local X, Y = LC.pos(s, t); return sqrt(X * X + Y * Y) end
  local function root(level, sgn)
    local a, b = 0, sgn * s.P / 4
    if zz(b) < level then return nil end
    if zz(a) >= level then return a end
    return N.brent(function(t) return zz(t) - level end, a, b, 1e-15 * s.P)
  end
  local c = {}
  c.t1, c.t4 = root(1 + s.p, -1), root(1 + s.p, 1)
  c.t2, c.t3 = root(1 - s.p, -1), root(1 - s.p, 1)
  if zz(0) > 1 - s.p then c.t2, c.t3 = nil, nil end
  if zz(0) >= 1 + s.p then c.t1, c.t4 = nil, nil end
  c.T14 = c.t1 and (c.t4 - c.t1) or 0
  c.T23 = c.t2 and (c.t3 - c.t2) or 0
  c.depth = 1 - LC.transit(s, 0)
  c.b = s.b
  return c
end

-----------------------------------------------------------------------------
-- Bedeckungsveraenderliche: zwei kugelfoermige Sterne mit Randverdunkelung
-- par: P (d), r1, r2 (Radien in Einheiten des Abstands), J (Flaechenhelligkeit 2/1),
-- inc (Grad), e, w (Grad), u1a, u2a, u1b, u2b
-----------------------------------------------------------------------------
function LC.binary(par, t)
  local s = LC.system { P = par.P, a = 1 / par.r1, e = par.e, w = par.w, inc = par.inc, p = par.r2 / par.r1 }
  local X, Y, Z = LC.pos(s, t)        -- Stern 2 relativ zu Stern 1, in r1
  local z = sqrt(X * X + Y * Y)
  local k = par.r2 / par.r1
  local L1 = F0(par.u1a, par.u2a)
  local L2 = par.J * k * k * F0(par.u1b, par.u2b)
  local F1, F2 = L1, L2
  if Z > 0 then
    F1 = L1 * (1 - LC.blocked(z, k, par.u1a, par.u2a))
  else
    -- Stern 1 vor Stern 2: in Einheiten von r2
    F2 = L2 * (1 - LC.blocked(z / k, 1 / k, par.u1b, par.u2b))
  end
  return (F1 + F2) / (L1 + L2)
end

-----------------------------------------------------------------------------
-- Radialgeschwindigkeit: v = K (cos(f + w) + e cos w) + gamma, t ab Perizentrum
-----------------------------------------------------------------------------
function LC.K(P, mp, ms, inc, e)
  return (2 * pi * G / P) ^ (1 / 3) * mp * sin(rad(inc or 90)) / (ms + mp) ^ (2 / 3) / sqrt(1 - (e or 0) ^ 2)
end
function LC.rv(par, t)
  local n = 2 * pi / par.P
  local E = OR.kepler_E(n * (t - (par.tp or 0)), par.e or 0)
  local e = par.e or 0
  local f = 2 * atan(sqrt(1 + e) * sin(E / 2), sqrt(1 - e) * cos(E / 2))
  local w = rad(par.w or 90)
  return par.K * (cos(f + w) + e * cos(w)) + (par.gamma or 0)
end

-----------------------------------------------------------------------------
-- Pulsationsveraenderliche: asymmetrische Vorlagen (schneller Anstieg, langsamer Abfall)
-----------------------------------------------------------------------------
LC.templates = {
  cepheid = { amp = 0.8, rise = 0.30, P = 5.366, mean = 3.95, de = "$\\delta$ Cephei", en = "$\\delta$ Cephei" },
  rrab = { amp = 1.0, rise = 0.15, P = 0.567, mean = 7.7, de = "RR Lyrae (ab)", en = "RR Lyrae (ab)" },
  rrc = { amp = 0.5, rise = 0.45, P = 0.32, mean = 7.7, de = "RR Lyrae (c)", en = "RR Lyrae (c)" },
  mira = { amp = 6.0, rise = 0.40, P = 332, mean = 6.0, de = "Mira", en = "Mira" },
}
-- Helligkeitsverlauf (mag, Maximum bei Phase 0): Kosinusflanken
function LC.pulsation(phi, amp, rise)
  phi = phi - math.floor(phi)
  local x
  if phi < 1 - rise then x = (1 - cos(pi * phi / (1 - rise))) / 2          -- Abfall: 0 -> 1
  else x = (1 + cos(pi * (phi - (1 - rise)) / rise)) / 2 end              -- Anstieg: 1 -> 0
  return amp * (x - 0.5)
end

-----------------------------------------------------------------------------
-- Masse-Radius von Planeten (Erdeinheiten)
-----------------------------------------------------------------------------
-- Chen & Kipping (2017): stueckweise Potenzgesetze
function LC.forecaster(M)
  if M < 2.04 then return 1.008 * M ^ 0.279 end
  if M < 132 then return 0.808 * M ^ 0.589 end
  if M < 26600 then return 17.74 * M ^ -0.044 end
  return 0.00143 * M ^ 0.881
end
-- Zeng et al. (2016): Gesteinsplaneten mit Eisenkernanteil cmf
function LC.rocky(M, cmf) return (1.07 - 0.21 * cmf) * M ^ (1 / 3.7) end
-- Planeten: Name de/en, Masse (Erdmassen), Radius (Erdradien), Sonnensystem?
LC.planets = {
  { "Merkur", "Mercury", 0.0553, 0.383, true }, { "Venus", "Venus", 0.815, 0.949, true },
  { "Erde", "Earth", 1, 1, true }, { "Mars", "Mars", 0.107, 0.532, true },
  { "Jupiter", "Jupiter", 317.8, 11.21, true }, { "Saturn", "Saturn", 95.2, 9.45, true },
  { "Uranus", "Uranus", 14.5, 4.01, true }, { "Neptun", "Neptune", 17.1, 3.88, true },
  { "TRAPPIST-1 b", "TRAPPIST-1 b", 1.374, 1.116 }, { "TRAPPIST-1 c", "TRAPPIST-1 c", 1.308, 1.097 },
  { "TRAPPIST-1 d", "TRAPPIST-1 d", 0.388, 0.788 }, { "TRAPPIST-1 e", "TRAPPIST-1 e", 0.692, 0.920 },
  { "TRAPPIST-1 f", "TRAPPIST-1 f", 1.039, 1.045 }, { "TRAPPIST-1 g", "TRAPPIST-1 g", 1.321, 1.129 },
  { "TRAPPIST-1 h", "TRAPPIST-1 h", 0.326, 0.755 },
  { "GJ 1214 b", "GJ 1214 b", 8.17, 2.74 }, { "55 Cnc e", "55 Cnc e", 7.99, 1.88 },
  { "K2-18 b", "K2-18 b", 8.63, 2.61 }, { "HD 209458 b", "HD 209458 b", 219, 15.5 },
  { "WASP-39 b", "WASP-39 b", 89, 14.2 }, { "WASP-12 b", "WASP-12 b", 467, 21.3 },
}

-----------------------------------------------------------------------------
-- Transmissionsspektrum (schematisch): effektive Hoehe z(lambda) = H ln(sigma/sigma0)
-----------------------------------------------------------------------------
-- Banden: Mitte (um), relative Staerke, Breite (um)
LC.bands = {
  H2O = { { 0.94, 0.3, 0.03 }, { 1.15, 0.5, 0.04 }, { 1.40, 1.0, 0.07 }, { 1.90, 1.2, 0.08 },
    { 2.70, 2.0, 0.15 }, { 6.3, 2.0, 0.3 } },
  CO2 = { { 2.0, 0.4, 0.04 }, { 2.7, 1.0, 0.06 }, { 4.3, 5.0, 0.08 }, { 15.0, 3.0, 0.5 } },
  CH4 = { { 1.15, 0.3, 0.04 }, { 1.7, 0.7, 0.06 }, { 2.3, 1.0, 0.08 }, { 3.3, 3.0, 0.1 }, { 7.7, 2.0, 0.3 } },
  CO = { { 2.35, 0.5, 0.05 }, { 4.6, 2.0, 0.1 } },
  SO2 = { { 4.05, 1.0, 0.05 }, { 7.3, 1.0, 0.2 } },
  NH3 = { { 1.5, 0.4, 0.06 }, { 2.0, 0.4, 0.06 }, { 3.0, 1.0, 0.1 }, { 10.5, 2.0, 0.4 } },
}
-- Atomlinien aus hhgym-lux-calc-atomic (Na I, K I) mit Lorentzfluegeln der Breite wl (um)
function LC.sigma(lam, mix, wl)
  local s = mix.rayleigh * (lam / 0.5) ^ -4
  for sp, X in pairs(mix.molecules or {}) do
    local b = LC.bands[sp]
    if b then
      for _, q in ipairs(b) do
        s = s + X * q[2] * exp(-(lam - q[1]) ^ 2 / (2 * q[3] * q[3]))
      end
    end
  end
  for ion, X in pairs(mix.atoms or {}) do
    local L = AT.ions[ion]
    if L then
      for _, q in ipairs(L) do
        local l0 = q[1] * 1e-4
        local d = (lam - l0) / wl
        s = s + X * q[2] / (1 + d * d)
      end
    end
  end
  return s
end
function LC.transmission(lam, par)
  local s = LC.sigma(lam, par, par.width or 0.002)
  local z = par.H * log(s)
  if par.cloud and z < par.cloud * par.H then z = par.cloud * par.H end
  return ((par.p + z) ) ^ 2
end

-----------------------------------------------------------------------------
-- Modelle fuer pgfplots
-----------------------------------------------------------------------------
Mo.register{
  name = "planet-mass-radius", kind = "empirical",
  de = "Masse-Radius-Beziehung von Planeten", en = "mass-radius relation of planets",
  x = { sym = "M", unit = "Mearth", de = "Masse", en = "mass" },
  y = { sym = "R", unit = "Rearth", de = "Radius", en = "radius" },
  params = {},
  f = function(M) return LC.forecaster(M / U.const.Mearth.value) * U.const.Rearth.value end,
  formula = "R \\propto M^{0{,}28},\\ M^{0{,}59},\\ M^{-0{,}04}", ref = "Chen \\& Kipping (2017)",
}
Mo.register{
  name = "rocky-mass-radius", kind = "approx",
  de = "Masse-Radius von Gesteinsplaneten", en = "mass-radius of rocky planets",
  x = { sym = "M", unit = "Mearth", de = "Masse", en = "mass" },
  y = { sym = "R", unit = "Rearth", de = "Radius", en = "radius" },
  params = { { "cmf", "0.33", sym = "\\mathrm{CMF}", de = "Massenanteil des Eisenkerns", en = "core mass fraction" } },
  f = function(M, P) return LC.rocky(M / U.const.Mearth.value, P.cmf) * U.const.Rearth.value end,
  formula = "R/R_\\oplus = (1{,}07 - 0{,}21\\,\\mathrm{CMF})(M/M_\\oplus)^{1/3{,}7}", ref = "Zeng et al.\\ (2016)",
}
Mo.register{
  name = "lambert-phase", kind = "exact",
  de = "Phasenfunktion einer Lambert-Kugel", en = "phase function of a Lambert sphere",
  x = { sym = "\\alpha", unit = "deg", de = "Phasenwinkel", en = "phase angle" },
  y = { sym = "\\Phi", unit = "1", de = "Phasenfunktion", en = "phase function" },
  params = {},
  f = function(a) return LC.lambert(a) end,
  formula = "\\Phi(\\alpha) = \\frac{\\sin\\alpha + (\\pi-\\alpha)\\cos\\alpha}{\\pi}", ref = "Lambert (1760)",
}
Mo.register{
  name = "rv-semi-amplitude", kind = "exact",
  de = "Halbamplitude der Radialgeschwindigkeit", en = "radial-velocity semi-amplitude",
  x = { sym = "P", unit = "d", de = "Umlaufzeit", en = "orbital period" },
  y = { sym = "K", unit = "m/s", de = "Halbamplitude", en = "semi-amplitude" },
  params = { { "planet", "1 Mjup", sym = "m", de = "Planetenmasse", en = "planet mass" },
    { "star", "1 Msun", sym = "M", objkey = "mass", de = "Sternmasse", en = "stellar mass" } },
  f = function(P, Q) return LC.K(P, Q.planet, Q.star, 90, 0) end,
  formula = "K = \\left(\\frac{2\\pi G}{P}\\right)^{1/3}\\frac{m\\sin i}{(M+m)^{2/3}}\\frac{1}{\\sqrt{1-e^2}}", ref = "",
}

return LC
