-- hhgym-astro-calc-cosmology.lua -- Friedmann-Lemaitre-Kosmologie: Expansionsfunktion E(z),
-- Entfernungen, Alter und Rueckschauzeit, Skalenfaktor a(t), Dichteentwicklung,
-- Abbremsparameter, Modelluniversen.
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local C = require('hhgym-astro-calc-cosmology')   (registriert Modelle in hhgym-base-model)
--   C.model(spec)   -> Kosmologie aus "planck18" oder "H0=70, Om=0.3, Ol=0.7, w=-1"
--   c:E(z), c:DC(z), c:DM(z), c:DL(z), c:DA(z) (Mpc), c:mu(z)
--   c:age(z), c:lookback(z), c:tau(a) (Gyr), c:q(z), c:H(z), c:omega(a)
--   C.presets       -> Planck 2018, Einstein-de Sitter, offen, geschlossen, de Sitter, Milne, Strahlung
local K = require('hhgym-base')
local U = require('hhgym-base-units')
local N = require('hhgym-cas-num')
local Mo = require('hhgym-base-model')
local C = {}

local sqrt, log, log10, exp, sin, sinh, abs = math.sqrt, math.log, math.log10, math.exp, math.sin,
  function(x) return (math.exp(x) - math.exp(-x)) / 2 end, math.abs
C.c = 299792.458            -- km/s
C.T0 = 2.7255               -- K (Fixsen 2009)
local Mpc_km = 3.0856775814913673e19
local Gyr_s = 3.15576e16

-- Strahlungsdichte heute aus T0 und h (Photonen + 3 masselose Neutrinos)
function C.omega_r(H0, Neff)
  local h = H0 / 100
  local og = 2.469e-5 / (h * h) * (C.T0 / 2.7255) ^ 4
  return og * (1 + 0.2271 * (Neff or 3.046))
end

C.presets = {
  planck18 = { H0 = 67.4, Om = 0.315, Ol = 0.685, rad = true, flat = true, de = "Planck 2018 ($\\Lambda$CDM)", en = "Planck 2018 ($\\Lambda$CDM)" },
  lcdm = { H0 = 70, Om = 0.3, Ol = 0.7, rad = true, flat = true, de = "$\\Lambda$CDM", en = "$\\Lambda$CDM" },
  eds = { H0 = 67.4, Om = 1, Ol = 0, de = "Einstein-de Sitter", en = "Einstein-de Sitter" },
  open = { H0 = 67.4, Om = 0.3, Ol = 0, de = "offen ($\\Omega_m = 0{,}3$)", en = "open ($\\Omega_m = 0.3$)" },
  closed = { H0 = 67.4, Om = 3, Ol = 0, de = "geschlossen ($\\Omega_m = 3$)", en = "closed ($\\Omega_m = 3$)" },
  desitter = { H0 = 67.4, Om = 0, Ol = 1, de = "de Sitter", en = "de Sitter" },
  milne = { H0 = 67.4, Om = 0, Ol = 0, de = "Milne (leer)", en = "Milne (empty)" },
  radiation = { H0 = 67.4, Om = 0, Ol = 0, Or = 1, de = "nur Strahlung", en = "radiation only" },
}
C.order = { "planck18", "eds", "open", "closed", "desitter", "milne", "radiation" }

local M = {}
M.__index = M

-- Kosmologie aus Tabelle oder Text
function C.model(spec)
  if type(spec) == "table" and getmetatable(spec) == M then return spec end
  local p = {}
  if type(spec) == "table" then for k, v in pairs(spec) do p[k] = v end
  else
    local O = K.parse(K.stripbraces(tostring(spec or "planck18")))
    for _, it in ipairs(O.order) do
      if it.v == nil and C.presets[it.k] then
        for k, v in pairs(C.presets[it.k]) do p[k] = v end
        p.name = it.k
      end
    end
    for k, v in pairs(O.map) do
      if v ~= true then
        if k == "label" then p.label = v
        elseif k == "H0" then
          local x = K.eval(v)
          if not x then
            local q, e = U.quantity(v, "km/(s Mpc)", "km/(s Mpc)")
            if not q then error(e, 0) end
            x = q / U.parse("km/(s Mpc)").f
          end
          p.H0 = x
        elseif k == "Om" or k == "Ol" or k == "Or" or k == "Ok" or k == "w" or k == "wa" or k == "Neff" then
          p[k] = K.eval(v) or error("Wert " .. k .. "=" .. v .. " ungültig", 0)
        elseif k == "radiation" then p.rad = K.bool(v, true)
        elseif k == "flat" then p.flat = K.bool(v, true)
        end
      end
    end
    if not p.Om and not p.name then for k, v in pairs(C.presets.planck18) do if p[k] == nil then p[k] = v end end end
  end
  local c = setmetatable({}, M)
  c.H0 = p.H0 or 67.4
  c.Om = p.Om or 0.3
  c.Ol = p.Ol or 0
  c.Or = p.Or or (p.rad and C.omega_r(c.H0, p.Neff) or 0)
  if p.flat and p.Ok == nil and not (type(spec) == "string" and spec:match("Ol%s*=")) then
    c.Ol = 1 - c.Om - c.Or
  end
  if p.Ok then c.Ok = p.Ok; c.Ol = 1 - c.Om - c.Or - c.Ok   -- Ok gegeben: Lambda daraus
  else c.Ok = 1 - c.Om - c.Ol - c.Or end
  if abs(c.Ok) < 1e-10 then c.Ok = 0 end
  c.w = p.w or -1
  c.wa = p.wa or 0
  c.name, c.label, c.de, c.en = p.name, p.label, p.de, p.en
  c.DH = C.c / c.H0                         -- Mpc
  c.tH = Mpc_km / c.H0 / Gyr_s              -- Gyr
  return c
end

-- Dunkle Energie: rho/rho0 als Funktion von a (CPL w = w0 + wa (1-a))
function M:fde(a)
  if self.w == -1 and self.wa == 0 then return 1 end
  return a ^ (-3 * (1 + self.w + self.wa)) * exp(-3 * self.wa * (1 - a))
end
function M:E2a(a)
  return self.Or / a ^ 4 + self.Om / a ^ 3 + self.Ok / (a * a) + self.Ol * self:fde(a)
end
function M:E(z) return sqrt(math.max(self:E2a(1 / (1 + z)), 0)) end
function M:H(z) return self.H0 * self:E(z) end

local function integ(f, a, b)
  if a == b then return 0 end
  local v = N.integrate and N.integrate(f, a, b, 1e-10)
  if v then return v end
  -- Simpson als Rueckfall
  local n = 400
  local h = (b - a) / n
  local s = f(a) + f(b)
  for i = 1, n - 1 do s = s + (i % 2 == 1 and 4 or 2) * f(a + i * h) end
  return s * h / 3
end
C.integ = integ

-- Mitbewegte Entfernung (Mpc)
function M:DC(z)
  if z <= 0 then return 0 end
  -- Substitution u = ln(1+z) fuer grosse z
  return self.DH * integ(function(u) local zz = exp(u) - 1; return exp(u) / self:E(zz) end, 0, log(1 + z))
end
function M:DM(z)
  local dc = self:DC(z)
  if self.Ok > 0 then local s = sqrt(self.Ok); return self.DH / s * sinh(s * dc / self.DH) end
  if self.Ok < 0 then local s = sqrt(-self.Ok); return self.DH / s * sin(s * dc / self.DH) end
  return dc
end
function M:DL(z) return (1 + z) * self:DM(z) end
function M:DA(z) return self:DM(z) / (1 + z) end
function M:mu(z) return 5 * log10(self:DL(z) * 1e5) end   -- 10 pc = 1e-5 Mpc
-- Rueckschauzeit und Lichtlaufentfernung
function M:lookback(z)
  if z <= 0 then return 0 end
  return self.tH * integ(function(u) local zz = exp(u) - 1; return 1 / self:E(zz) end, 0, log(1 + z))
end
-- Zeit seit dem Urknall bis zum Skalenfaktor a (Gyr), endlich wenn Materie oder Strahlung
function M:t(a)
  -- t = tH int_0^a da' / (a' E(a')) = tH int_0^a a' da' / sqrt(a'^4 E^2)
  local f = function(x)
    if x <= 0 then
      if self.Or > 0 then return 0 end
      return 0
    end
    local v = x ^ 4 * self:E2a(x)
    if v <= 0 then return 0 end
    return x / sqrt(v)
  end
  -- Substitution x = s^2 gegen die Wurzelsingularitaet bei a -> 0 (Materie: ~ sqrt(a))
  return self.tH * integ(function(s) return 2 * s * f(s * s) end, 0, sqrt(a))
end
function M:age(z) return self:t(1 / (1 + (z or 0))) end
-- Zeit relativ zu heute: tau(a) = tH int_1^a da'/(a' E)
function M:tau(a)
  return self.tH * integ(function(u) local x = exp(u); return 1 / sqrt(math.max(self:E2a(x), 1e-300)) end, 0, log(a))
end
-- Abbremsparameter q = 1/2 sum Omega_i(z) (1 + 3 w_i)
function M:omega(a)
  local E2 = self:E2a(a)
  return { m = self.Om / a ^ 3 / E2, r = self.Or / a ^ 4 / E2, l = self.Ol * self:fde(a) / E2,
    k = self.Ok / (a * a) / E2 }
end
function M:q(z)
  local a = 1 / (1 + z)
  local o = self:omega(a)
  local w = self.w + self.wa * (1 - a)
  return 0.5 * o.m + o.r + 0.5 * o.l * (1 + 3 * w)
end
-- Rotverschiebung, bei der q das Vorzeichen wechselt (Beginn der Beschleunigung)
function M:ztrans()
  if self:q(0) >= 0 then return nil end
  local a, b = 0, 20
  if self:q(b) < 0 then return nil end
  for _ = 1, 100 do local m = (a + b) / 2; if self:q(m) < 0 then a = m else b = m end end
  return (a + b) / 2
end
-- Gleichheitszeitpunkte
function M:aeq() return self.Or > 0 and self.Om > 0 and self.Or / self.Om or nil end
function M:amL() return (self.Om > 0 and self.Ol > 0) and (self.Om / self.Ol) ^ (1 / 3) or nil end
-- Teilchenhorizont (mitbewegt, Mpc)
function M:horizon(z)
  local a = 1 / (1 + (z or 0))
  return self.DH * integ(function(s) local x = s * s; local v = x ^ 4 * self:E2a(x)
    if v <= 0 then return 0 end return 2 * s / sqrt(v) end, 0, sqrt(a))
end
-- Groesster Skalenfaktor bei Rekollaps (sonst nil)
function M:amax()
  if self:E2a(1e3) > 0 and self:E2a(10) > 0 and self:E2a(1e6) > 0 then return nil end
  local a, b = 1, 1e6
  for _ = 1, 200 do local m = (a + b) / 2; if self:E2a(m) > 0 then a = m else b = m end end
  return a
end
-- Kurve a(t) als Punktliste {t (Gyr seit heute oder Urknall), a}
function M:atcurve(amin, amaxplot, n, relative)
  n = n or 120
  local pts = {}
  local am = self:amax()
  local top = am and math.min(am, amaxplot) or amaxplot
  local bang = (self.Om > 0 or self.Or > 0)
  local t0 = relative and self:tau(1) or 0
  local lo = (bang and not relative) and 0 or amin
  for k = 0, n do
    local a
    if bang then a = lo + (top - lo) * (k / n) ^ 2 else a = amin * (top / amin) ^ (k / n) end
    if a > 0 then
      local t
      if relative then t = self:tau(a) else t = self:t(a) end
      pts[#pts + 1] = { t, a }
    elseif bang then
      pts[#pts + 1] = { relative and -self:t(1) or 0, 0 }
    end
  end
  if relative and bang then pts[1] = { -self:t(1), 0 } end
  if am and am <= amaxplot then
    -- Rekollaps: Spiegelung am Maximum
    local tm = relative and (self:t(am) - self:t(1)) or self:t(am)
    if relative then
      for i = 1, #pts do pts[i][1] = self:t(pts[i][2]) - self:t(1) end
      pts[1][1] = -self:t(1)
    end
    local m = #pts
    for i = m - 1, 1, -1 do pts[#pts + 1] = { 2 * tm - pts[i][1], pts[i][2] } end
  end
  return pts
end

-----------------------------------------------------------------------------
-- Modelle fuer \astroAddPlot (x = Rotverschiebung z)
-----------------------------------------------------------------------------
local cpar = {
  { "H0", "67.4 km/(s Mpc)", sym = "H_0", unit = "km/(s Mpc)", de = "Hubble-Konstante", en = "Hubble constant" },
  { "Om", "0.315", sym = "\\Omega_m", de = "Materiedichte", en = "matter density" },
  { "Ol", "0.685", sym = "\\Omega_\\Lambda", de = "Dunkle Energie", en = "dark energy" },
  { "w", "-1", sym = "w", de = "Zustandsgleichung der Dunklen Energie", en = "dark-energy equation of state" },
}
local Hf = U.parse("km/(s Mpc)").f
local cache = {}
local function cosmo(P)
  local key = P.H0 .. "|" .. P.Om .. "|" .. P.Ol .. "|" .. P.w
  local c = cache[key]
  if not c then
    c = C.model({ H0 = P.H0 / Hf, Om = P.Om, Ol = P.Ol, w = P.w, rad = true })
    cache[key] = c
  end
  return c
end
local function zmodel(name, de, en, ysym, yunit, yde, yen, f, formula)
  Mo.register{
    name = name, kind = "numeric", de = de, en = en,
    x = { sym = "z", unit = "1", de = "Rotverschiebung", en = "redshift" },
    y = { sym = ysym, unit = yunit or "1", de = yde, en = yen },
    params = cpar,
    f = function(z, P) return f(cosmo(P), z) end,
    valid = function(z) return z >= 0 end,
    formula = formula, ref = "Hogg (1999), Planck 2018 VI",
  }
end
local Mpc = U.parse("Mpc").f
local Gyr = 1e9 * U.parse("yr").f
zmodel("cosmo-distance-modulus", "Entfernungsmodul im Friedmann-Modell", "distance modulus in a Friedmann model",
  "\\mu", nil, "Entfernungsmodul", "distance modulus", function(c, z) return c:mu(z) end,
  "\\mu = 5\\lg(D_L/10\\,\\mathrm{pc})")
zmodel("cosmo-luminosity-distance", "Leuchtkraftentfernung", "luminosity distance",
  "D_L", "Mpc", "Leuchtkraftentfernung", "luminosity distance", function(c, z) return c:DL(z) * Mpc end,
  "D_L = (1+z)\\,D_M")
zmodel("cosmo-comoving-distance", "mitbewegte Entfernung", "comoving distance",
  "D_C", "Mpc", "mitbewegte Entfernung", "comoving distance", function(c, z) return c:DC(z) * Mpc end,
  "D_C = \\frac{c}{H_0}\\int_0^z \\frac{\\mathrm{d}z'}{E(z')}")
zmodel("cosmo-angular-distance", "Winkeldurchmesserentfernung", "angular diameter distance",
  "D_A", "Mpc", "Winkeldurchmesserentfernung", "angular diameter distance", function(c, z) return c:DA(z) * Mpc end,
  "D_A = D_M/(1+z)")
zmodel("cosmo-lookback", "Rückschauzeit", "lookback time",
  "t_L", "Gyr", "Rückschauzeit", "lookback time", function(c, z) return c:lookback(z) * Gyr end,
  "t_L = \\frac{1}{H_0}\\int_0^z \\frac{\\mathrm{d}z'}{(1+z')E(z')}")
zmodel("cosmo-age", "Alter des Universums bei z", "age of the universe at z",
  "t", "Gyr", "Alter", "age", function(c, z) return c:age(z) * Gyr end,
  "t(z) = \\frac{1}{H_0}\\int_z^\\infty \\frac{\\mathrm{d}z'}{(1+z')E(z')}")
zmodel("cosmo-hubble", "Hubble-Parameter H(z)", "Hubble parameter H(z)",
  "H", "km/(s Mpc)", "Hubble-Parameter", "Hubble parameter", function(c, z) return c:H(z) * Hf end,
  "H = H_0\\sqrt{\\Omega_r(1+z)^4 + \\Omega_m(1+z)^3 + \\Omega_k(1+z)^2 + \\Omega_\\Lambda}")
zmodel("cosmo-deceleration", "Abbremsparameter q(z)", "deceleration parameter q(z)",
  "q", nil, "Abbremsparameter", "deceleration parameter", function(c, z) return c:q(z) end,
  "q = \\tfrac12\\sum_i \\Omega_i(z)(1+3w_i)")
Mo.register{
  name = "cmb-temperature", kind = "exact",
  de = "Temperatur der Hintergrundstrahlung", en = "temperature of the background radiation",
  x = { sym = "z", unit = "1", de = "Rotverschiebung", en = "redshift" },
  y = { sym = "T", unit = "K", de = "Temperatur", en = "temperature" },
  params = { { "T0", "2.7255 K", sym = "T_0", unit = "K", de = "Temperatur heute", en = "temperature today" } },
  f = function(z, P) return P.T0 * (1 + z) end,
  valid = function(z) return z >= 0 end,
  formula = "T = T_0(1+z)", ref = "Fixsen (2009)",
}

return C
