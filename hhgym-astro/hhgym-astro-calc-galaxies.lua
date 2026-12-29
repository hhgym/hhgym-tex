-- hhgym-astro-calc-galaxies.lua -- Galaxien: Massenmodelle (Dichteprofile, Rotationskurven),
-- Flaechenhelligkeit (Sersic), Leuchtkraftfunktion (Schechter), Skalenrelationen,
-- BPT-Trennlinien, Jeans-Masse.
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local G = require('hhgym-astro-calc-galaxies')   (registriert Modelle in hhgym-base-model)
--   Interne Einheiten: kpc, Sonnenmassen, km/s.
--   G.component(kind, par)  -> Komponente {kind, rho(r), M(r), v2(R)}
--   G.parse(spec)           -> Komponente aus "nfw, M200=1e12, c=12" usw.
--   G.milkyway              -> Vorgaben fuer bulge, disk, gas, halo
--   G.sersic_b(n), G.sersic_mu(R, Re, n, mue)
--   G.bpt[diagram]          -> Trennlinien (Kewley 2001, Kauffmann 2003, ...)
--   G.jeans(n, T, mu)       -> Jeans-Masse in Sonnenmassen
local K = require('hhgym-base')
local U = require('hhgym-base-units')
local N = require('hhgym-cas-num')
local Mo = require('hhgym-base-model')
local G = {}

local exp, log, log10, sqrt, pi, atan = math.exp, math.log, math.log10, math.sqrt, math.pi, math.atan
G.G = 4.30091727e-6            -- kpc (km/s)^2 / Msun
local kpc = 3.0856775814913673e19   -- m
local Msun = U.const.Msun.value
G.H0 = 70                      -- km/s/Mpc fuer M200
local function rhocrit(H0)     -- Msun/kpc^3
  local H = (H0 or G.H0) / 1000  -- km/s/kpc
  return 3 * H * H / (8 * pi * G.G)
end
G.rhocrit = rhocrit

-- untere unvollstaendige Gammafunktion gamma(s, x) (Reihe bzw. Kettenbruch)
local function lowergamma(s, x)
  if x <= 0 then return 0 end
  if x < s + 1 then
    local term, sum = 1 / s, 1 / s
    for k = 1, 500 do
      term = term * x / (s + k)
      sum = sum + term
      if term < sum * 1e-15 then break end
    end
    return sum * exp(-x + s * log(x))
  end
  -- Kettenbruch fuer Gamma(s, x) (Lentz)
  local b, c, d = x + 1 - s, 1e300, 1 / (x + 1 - s)
  local h = d
  for i = 1, 500 do
    local an = -i * (i - s)
    b = b + 2
    d = an * d + b; if math.abs(d) < 1e-300 then d = 1e-300 end
    c = b + an / c; if math.abs(c) < 1e-300 then c = 1e-300 end
    d = 1 / d
    local del = d * c
    h = h * del
    if math.abs(del - 1) < 1e-15 then break end
  end
  return N.gamma(s) - exp(-x + s * log(x)) * h
end
G.lowergamma = lowergamma

-----------------------------------------------------------------------------
-- Komponenten. Kugelsymmetrisch: rho(r), M(r); v^2 = G M(r) / r.
-- Duenne Exponentialscheibe (Freeman 1970): v^2 = 4 pi G Sigma0 Rd y^2 (I0K0 - I1K1).
-----------------------------------------------------------------------------
G.kinds = {
  hernquist = { de = "Hernquist", en = "Hernquist", par = { "M", "a" } },
  plummer = { de = "Plummer", en = "Plummer", par = { "M", "a" } },
  jaffe = { de = "Jaffe", en = "Jaffe", par = { "M", "a" } },
  nfw = { de = "NFW", en = "NFW", par = { "rho0", "rs" } },
  einasto = { de = "Einasto", en = "Einasto", par = { "rho0", "rs", "alpha" } },
  burkert = { de = "Burkert", en = "Burkert", par = { "rho0", "rs" } },
  isothermal = { de = "pseudo-isotherm", en = "pseudo-isothermal", par = { "rho0", "rs" } },
  sis = { de = "singulär isotherm", en = "singular isothermal", par = { "v" } },
  disk = { de = "Exponentialscheibe", en = "exponential disk", par = { "M", "Rd" } },
  point = { de = "Punktmasse", en = "point mass", par = { "M" } },
}
G.order = { "nfw", "einasto", "burkert", "isothermal", "sis", "hernquist", "plummer", "jaffe" }

function G.component(kind, p)
  local c = { kind = kind, p = p }
  local rho, M
  if kind == "hernquist" then
    local Mt, a = p.M, p.a
    rho = function(r) return Mt * a / (2 * pi * r * (r + a) ^ 3) end
    M = function(r) return Mt * r * r / (r + a) ^ 2 end
  elseif kind == "plummer" then
    local Mt, a = p.M, p.a
    rho = function(r) return 3 * Mt / (4 * pi * a ^ 3) * (1 + r * r / (a * a)) ^ -2.5 end
    M = function(r) return Mt * r ^ 3 / (r * r + a * a) ^ 1.5 end
  elseif kind == "jaffe" then
    local Mt, a = p.M, p.a
    rho = function(r) return Mt * a / (4 * pi * r * r * (r + a) ^ 2) end
    M = function(r) return Mt * r / (r + a) end
  elseif kind == "nfw" then
    local r0, rs = p.rho0, p.rs
    rho = function(r) local x = r / rs; return r0 / (x * (1 + x) ^ 2) end
    M = function(r) local x = r / rs; return 4 * pi * r0 * rs ^ 3 * (log(1 + x) - x / (1 + x)) end
  elseif kind == "einasto" then
    local r0, rs, al = p.rho0, p.rs, p.alpha or 0.17
    local d = 2 / al
    rho = function(r) return r0 * exp(-d * ((r / rs) ^ al - 1)) end
    M = function(r)
      local s = 3 / al
      return 4 * pi * r0 * rs ^ 3 * exp(d) / al * d ^ (-s) * lowergamma(s, d * (r / rs) ^ al)
    end
  elseif kind == "burkert" then
    local r0, rs = p.rho0, p.rs
    rho = function(r) local x = r / rs; return r0 / ((1 + x) * (1 + x * x)) end
    M = function(r)
      local x = r / rs
      return pi * r0 * rs ^ 3 * (2 * log(1 + x) + log(1 + x * x) - 2 * atan(x))
    end
  elseif kind == "isothermal" then
    local r0, rs = p.rho0, p.rs
    rho = function(r) local x = r / rs; return r0 / (1 + x * x) end
    M = function(r) local x = r / rs; return 4 * pi * r0 * rs ^ 3 * (x - atan(x)) end
  elseif kind == "sis" then
    local v = p.v
    rho = function(r) return v * v / (4 * pi * G.G * r * r) end
    M = function(r) return v * v * r / G.G end
  elseif kind == "point" then
    local Mt = p.M
    rho = function() return 0 end
    M = function() return Mt end
  elseif kind == "disk" then
    local Mt, Rd = p.M, p.Rd
    local S0 = Mt / (2 * pi * Rd * Rd)
    c.sigma = function(R) return S0 * exp(-R / Rd) end
    rho = function() return 0 end
    M = function(R) return Mt * (1 - (1 + R / Rd) * exp(-R / Rd)) end   -- Masse innerhalb R (Projektion)
    c.v2 = function(R)
      if R <= 0 then return 0 end
      local y = R / (2 * Rd)
      if y > 15 then return G.G * Mt / R end
      return 4 * pi * G.G * S0 * Rd * y * y *
        (N.besselI0(y) * N.besselK0(y) - N.besselI1(y) * N.besselK1(y))
    end
  else
    error("unbekannte Komponente '" .. tostring(kind) .. "'")
  end
  c.rho, c.M = rho, M
  c.v2 = c.v2 or function(r) if r <= 0 then return 0 end return G.G * M(r) / r end
  c.v = function(r) return sqrt(math.max(c.v2(r), 0)) end
  return c
end

-- Halo aus M200 und Konzentration c (bezogen auf 200-fache kritische Dichte)
local function from200(kind, p)
  local M200, cc = p.M200, p.c or 10
  local r200 = (3 * M200 / (4 * pi * 200 * rhocrit(p.H0))) ^ (1 / 3)
  local rs = r200 / cc
  local unit = G.component(kind, { rho0 = 1, rs = rs, alpha = p.alpha })
  return M200 / unit.M(r200), rs, r200
end

-- Einheiten der Parameter (Zahlen ohne Einheit gelten in diesen Einheiten)
G.punits = { M = "Msun", M200 = "Msun", a = "kpc", rs = "kpc", Rd = "kpc", r200 = "kpc",
  rho0 = "Msun/kpc^3", v = "km/s", sigma = "km/s" }

-- Komponente aus Text "nfw, M200=1e12, c=12" oder "hernquist, M=1e10, a=0.6"
function G.parse(spec, default)
  if type(spec) == "table" then return spec end
  spec = K.stripbraces(tostring(spec or ""))
  local O = K.parse(spec)
  local kind
  for _, it in ipairs(O.order) do
    if it.v == nil and G.kinds[it.k] then kind = it.k end
  end
  kind = kind or default
  if not kind then error("Komponente ohne Typ: " .. spec) end
  local p = {}
  for k, v in pairs(O.map) do
    if v ~= true then
      local x = K.eval(v)
      if x == nil then
        local un = G.punits[k]
        if not un then error("Komponente " .. kind .. ": Wert '" .. v .. "' für " .. k .. " ungültig", 0) end
        local q, e = U.quantity(v, un, un)
        if not q then error(e, 0) end
        x = q / U.parse(un).f
      end
      p[K.trim(k)] = x
    end
  end
  if G.kinds[kind].par[1] == "rho0" and p.M200 then
    p.rho0, p.rs, p.r200 = from200(kind, p)
  end
  if kind == "sis" then p.v = p.v or p.sigma and p.sigma * sqrt(2) or 200 end
  for _, q in ipairs(G.kinds[kind].par) do
    if p[q] == nil and not (q == "alpha") then error("Komponente " .. kind .. ": " .. q .. " fehlt") end
  end
  local c = G.component(kind, p)
  c.spec = spec
  return c
end

-- Milchstrasse (Richtwerte, z. B. nach Bland-Hawthorn & Gerhard 2016, McMillan 2017)
G.milkyway = {
  bulge = "hernquist, M=1.0e10, a=0.6",
  disk = "disk, M=5.0e10, Rd=2.6",
  gas = "disk, M=1.0e10, Rd=5",
  halo = "nfw, M200=1.0e12, c=12",
}

-- Galaxie aus Komponenten (Tabelle name -> spec); Summe der v^2
function G.galaxy(specs)
  local g = { parts = {}, names = {} }
  for _, nm in ipairs({ "bulge", "disk", "gas", "halo" }) do
    local s = specs[nm]
    if s ~= nil and s ~= false and K.trim(tostring(s)) ~= "false" and K.trim(tostring(s)) ~= "none" then
      local def = nm == "bulge" and "hernquist" or nm == "halo" and "nfw" or "disk"
      g.parts[nm] = G.parse(s, def)
      g.names[#g.names + 1] = nm
    end
  end
  function g.v2(R, which)
    local s = 0
    for _, nm in ipairs(g.names) do
      if not which or which[nm] then s = s + g.parts[nm].v2(R) end
    end
    return s
  end
  function g.v(R, which) return sqrt(math.max(g.v2(R, which), 0)) end
  function g.M(R, which)   -- dynamische Masse innerhalb R aus v^2 R / G
    return g.v2(R, which) * R / G.G
  end
  function g.mass(which)  -- Gesamtmasse der endlichen Komponenten
    local s = 0
    for _, nm in ipairs(g.names) do
      local c = g.parts[nm]
      if (not which or which[nm]) and c.p.M then s = s + c.p.M end
    end
    return s
  end
  return g
end

-----------------------------------------------------------------------------
-- Sersic-Profil: I(R) = Ie exp(-bn [(R/Re)^(1/n) - 1])
-----------------------------------------------------------------------------
function G.sersic_b(n)
  if n < 0.36 then return 2 * n - 1 / 3 + 0.009876 / n end  -- MacArthur et al. 2003
  return 2 * n - 1 / 3 + 4 / (405 * n) + 46 / (25515 * n * n) + 131 / (1148175 * n ^ 3) -
    2194697 / (30690717750 * n ^ 4)
end
function G.sersic_I(R, Re, n) return exp(-G.sersic_b(n) * ((R / Re) ^ (1 / n) - 1)) end
function G.sersic_mu(R, Re, n, mue)
  return (mue or 0) + 2.5 * G.sersic_b(n) / log(10) * ((R / Re) ^ (1 / n) - 1)
end

-----------------------------------------------------------------------------
-- BPT-Diagramme (log [OIII]/Hbeta ueber log [NII]/Halpha, [SII]/Halpha, [OI]/Halpha)
-----------------------------------------------------------------------------
G.bpt = {
  nii = {
    xlabel = "\\log([\\mathrm{N\\,II}]\\,\\lambda6584/\\mathrm{H}\\alpha)",
    xmin = -2.0, xmax = 1.0,
    kewley = { f = function(x) return 0.61 / (x - 0.47) + 1.19 end, xmax = 0.47 },
    kauffmann = { f = function(x) return 0.61 / (x - 0.05) + 1.30 end, xmax = 0.05 },
    seyfert = { f = function(x) return 1.05 * x + 0.45 end, ref = "Schawinski et al. (2007)" },
  },
  sii = {
    xlabel = "\\log([\\mathrm{S\\,II}]\\,\\lambda\\lambda6717,31/\\mathrm{H}\\alpha)",
    xmin = -1.2, xmax = 0.8,
    kewley = { f = function(x) return 0.72 / (x - 0.32) + 1.30 end, xmax = 0.32 },
    seyfert = { f = function(x) return 1.89 * x + 0.76 end, ref = "Kewley et al. (2006)" },
  },
  oi = {
    xlabel = "\\log([\\mathrm{O\\,I}]\\,\\lambda6300/\\mathrm{H}\\alpha)",
    xmin = -2.2, xmax = 0.0,
    kewley = { f = function(x) return 0.73 / (x + 0.59) + 1.33 end, xmax = -0.59 },
    seyfert = { f = function(x) return 1.18 * x + 1.30 end, ref = "Kewley et al. (2006)" },
  },
}
-- Einordnung eines Punktes im [NII]-Diagramm
function G.bptclass(x, y, diagram)
  local D = G.bpt[diagram or "nii"]
  local above_k = x >= D.kewley.xmax or y > D.kewley.f(x)
  if not above_k then
    if D.kauffmann and (x >= D.kauffmann.xmax or y > D.kauffmann.f(x)) then return "composite" end
    return "starforming"
  end
  if y > D.seyfert.f(x) then return "seyfert" end
  return "liner"
end

-----------------------------------------------------------------------------
-- Jeans-Masse M_J = (5 k T / (G mu m_H))^(3/2) (3 / (4 pi rho))^(1/2)
-- n Teilchendichte in cm^-3, T in K -> Sonnenmassen
-----------------------------------------------------------------------------
local kB, GN, mH = U.const.kB.value, U.const.G.value, 1.6735575e-27
function G.jeans(n, T, mu)
  mu = mu or 2.33
  local rho = n * 1e6 * mu * mH
  return (5 * kB * T / (GN * mu * mH)) ^ 1.5 * (3 / (4 * pi * rho)) ^ 0.5 / Msun
end
function G.jeans_length(n, T, mu)   -- pc
  mu = mu or 2.33
  local rho = n * 1e6 * mu * mH
  return sqrt(15 * kB * T / (4 * pi * GN * mu * mH * rho)) / 3.0856775814913673e16
end
-- Phasen des interstellaren Mediums (Richtwerte n in cm^-3, T in K)
G.ism = {
  { "Molekülwolkenkern", "molecular cloud core", 1e5, 10, anchor = "south" },
  { "Molekülwolke", "molecular cloud", 1e3, 15, anchor = "east" },
  { "kaltes neutrales Gas", "cold neutral medium", 30, 80 },
  { "warmes neutrales Gas", "warm neutral medium", 0.4, 8000, anchor = "north" },
  { "warmes ionisiertes Gas", "warm ionised medium", 0.2, 8000, hide = true },
  { "H\\,II-Gebiet", "H\\,II region", 1e2, 1e4, anchor = "south" },
  { "heißes Gas", "hot ionised medium", 3e-3, 1e6 },
}

-----------------------------------------------------------------------------
-- Leuchtkraftfunktion (Schechter 1976); Richtwerte Blanton et al. 2003 (r-Band, h=0.7)
-----------------------------------------------------------------------------
function G.schechter_L(L, phistar, Lstar, alpha)
  local x = L / Lstar
  return phistar / Lstar * x ^ alpha * exp(-x)
end
function G.schechter_M(Mag, phistar, Mstar, alpha)
  local x = 10 ^ (0.4 * (Mstar - Mag))
  return 0.4 * log(10) * phistar * x ^ (alpha + 1) * exp(-x)
end

-----------------------------------------------------------------------------
-- Modelle fuer \addastroplot
-----------------------------------------------------------------------------
local function vmodel(name, kind, de, en, params, mk, formula, ref)
  Mo.register{
    name = name, kind = "exact", de = de, en = en,
    x = { sym = "r", unit = "kpc", de = "Radius", en = "radius" },
    y = { sym = "v", unit = "km/s", de = "Kreisbahngeschwindigkeit", en = "circular velocity" },
    params = params,
    f = function(r, P)
      local c = G.component(kind, mk(P))
      return c.v(r / kpc) * 1000
    end,
    valid = function(r) return r > 0 end,
    formula = formula, ref = ref,
  }
end
local Mpar = { "M", "1e10 Msun", sym = "M", unit = "Msun", de = "Masse", en = "mass" }
vmodel("hernquist-velocity", "hernquist", "Rotationskurve Hernquist-Profil (Bulge)",
  "rotation curve of a Hernquist profile (bulge)",
  { Mpar, { "a", "0.6 kpc", sym = "a", unit = "kpc", de = "Skalenradius", en = "scale radius" } },
  function(P) return { M = P.M / Msun, a = P.a / kpc } end,
  "v^2 = G M r / (r+a)^2", "Hernquist (1990)")
vmodel("disk-velocity", "disk", "Rotationskurve einer Exponentialscheibe", "rotation curve of an exponential disk",
  { { "M", "5e10 Msun", sym = "M", unit = "Msun", de = "Masse", en = "mass" },
    { "Rd", "2.6 kpc", sym = "R_d", unit = "kpc", de = "Skalenlänge", en = "scale length" } },
  function(P) return { M = P.M / Msun, Rd = P.Rd / kpc } end,
  "v^2 = 4\\pi G\\Sigma_0 R_d\\,y^2\\,[I_0K_0 - I_1K_1](y),\\ y = R/(2R_d)", "Freeman (1970)")
local rho0par = { "rho0", "1e7 Msun/kpc^3", sym = "\\rho_0", unit = "Msun/kpc^3", de = "Dichteparameter", en = "density parameter" }
local rspar = { "rs", "20 kpc", sym = "r_s", unit = "kpc", de = "Skalenradius", en = "scale radius" }
local function rmk(P) return { rho0 = P.rho0 / Msun * kpc ^ 3, rs = P.rs / kpc, alpha = P.alpha } end
vmodel("nfw-velocity", "nfw", "Rotationskurve NFW-Halo", "rotation curve of an NFW halo",
  { rho0par, rspar }, rmk, "\\rho = \\rho_0 / [(r/r_s)(1+r/r_s)^2]", "Navarro, Frenk \\& White (1997)")
vmodel("burkert-velocity", "burkert", "Rotationskurve Burkert-Halo", "rotation curve of a Burkert halo",
  { rho0par, { "rs", "8 kpc", sym = "r_0", unit = "kpc", de = "Kernradius", en = "core radius" } }, rmk,
  "\\rho = \\rho_0 r_0^3 / [(r+r_0)(r^2+r_0^2)]", "Burkert (1995)")
vmodel("isothermal-velocity", "isothermal", "Rotationskurve pseudo-isothermer Halo",
  "rotation curve of a pseudo-isothermal halo",
  { { "rho0", "5e7 Msun/kpc^3", sym = "\\rho_0", unit = "Msun/kpc^3", de = "Zentraldichte", en = "central density" },
    { "rs", "5 kpc", sym = "r_c", unit = "kpc", de = "Kernradius", en = "core radius" } }, rmk,
  "\\rho = \\rho_0 / (1 + r^2/r_c^2)", "Begeman et al. (1991)")
vmodel("einasto-velocity", "einasto", "Rotationskurve Einasto-Halo", "rotation curve of an Einasto halo",
  { { "rho0", "2e6 Msun/kpc^3", sym = "\\rho_{-2}", unit = "Msun/kpc^3", de = "Dichte bei r_{-2}", en = "density at r_{-2}" },
    { "rs", "20 kpc", sym = "r_{-2}", unit = "kpc", de = "Radius mit Steigung -2", en = "radius of slope -2" },
    { "alpha", "0.17", sym = "\\alpha", de = "Formparameter", en = "shape parameter" } }, rmk,
  "\\rho = \\rho_{-2}\\exp\\{-\\tfrac{2}{\\alpha}[(r/r_{-2})^\\alpha - 1]\\}", "Einasto (1965)")

Mo.register{
  name = "sersic", kind = "empirical",
  de = "Sérsic-Profil der Flächenhelligkeit", en = "Sérsic surface-brightness profile",
  generic = true,
  x = { sym = "R/R_e", de = "Radius in Effektivradien", en = "radius in effective radii" },
  y = { sym = "I/I_e", de = "Flächenhelligkeit relativ", en = "relative surface brightness" },
  params = { { "n", "4", sym = "n", de = "Sérsic-Index", en = "Sérsic index" } },
  f = function(x, P) return G.sersic_I(x, 1, P.n) end,
  valid = function(x) return x >= 0 end,
  formula = "I = I_e \\exp\\{-b_n[(R/R_e)^{1/n} - 1]\\}", ref = "Sérsic (1963), Ciotti \\& Bertin (1999)",
}
Mo.register{
  name = "sersic-mu", kind = "empirical",
  de = "Sérsic-Profil in mag/arcsec^2", en = "Sérsic profile in mag/arcsec^2",
  generic = true,
  x = { sym = "R/R_e", de = "Radius in Effektivradien", en = "radius in effective radii" },
  y = { sym = "\\mu - \\mu_e", de = "Flächenhelligkeit (mag)", en = "surface brightness (mag)" },
  params = { { "n", "4", sym = "n", de = "Sérsic-Index", en = "Sérsic index" },
    { "mue", "0", sym = "\\mu_e", de = "Flächenhelligkeit bei R_e", en = "surface brightness at R_e" } },
  f = function(x, P) return G.sersic_mu(x, 1, P.n, P.mue) end,
  valid = function(x) return x >= 0 end,
  formula = "\\mu = \\mu_e + 1{,}0857\\,b_n[(R/R_e)^{1/n} - 1]", ref = "Sérsic (1963)",
}
Mo.register{
  name = "schechter", kind = "empirical",
  de = "Schechter-Leuchtkraftfunktion (Magnituden)", en = "Schechter luminosity function (magnitudes)",
  generic = true,
  x = { sym = "M", de = "absolute Helligkeit", en = "absolute magnitude" },
  y = { sym = "\\Phi", de = "Anzahldichte je mag und Mpc^3", en = "number density per mag and Mpc^3" },
  params = { { "phistar", "0.0090", sym = "\\Phi^*", de = "Normierung (Mpc^-3)", en = "normalisation (Mpc^-3)" },
    { "Mstar", "-21.2", sym = "M^*", de = "charakteristische Helligkeit", en = "characteristic magnitude" },
    { "alpha", "-1.05", sym = "\\alpha", de = "Steigung am schwachen Ende", en = "faint-end slope" } },
  f = function(Mg, P) return G.schechter_M(Mg, P.phistar, P.Mstar, P.alpha) end,
  formula = "\\Phi(M) = 0{,}4\\ln 10\\,\\Phi^* x^{\\alpha+1} e^{-x},\\ x = 10^{0{,}4(M^*-M)}",
  ref = "Schechter (1976), Blanton et al. (2003)",
}
Mo.register{
  name = "baryonic-tully-fisher", kind = "empirical",
  de = "baryonische Tully-Fisher-Beziehung", en = "baryonic Tully-Fisher relation",
  x = { sym = "v_f", unit = "km/s", de = "Rotationsgeschwindigkeit", en = "rotation velocity" },
  y = { sym = "M_b", unit = "Msun", de = "baryonische Masse", en = "baryonic mass" },
  params = { { "A", "47", sym = "A", de = "Normierung (Msun/(km/s)^4)", en = "normalisation (Msun/(km/s)^4)" },
    { "slope", "4", sym = "s", de = "Exponent", en = "slope" } },
  f = function(v, P) return P.A * (v / 1000) ^ P.slope * Msun end,
  valid = function(v) return v > 20e3 and v < 350e3 end,
  formula = "M_b = A\\,v_f^{\\,s}", ref = "McGaugh (2012)",
}
Mo.register{
  name = "faber-jackson", kind = "empirical",
  de = "Faber-Jackson-Beziehung", en = "Faber-Jackson relation",
  x = { sym = "\\sigma", unit = "km/s", de = "Geschwindigkeitsdispersion", en = "velocity dispersion" },
  y = { sym = "L", unit = "Lsun", de = "Leuchtkraft", en = "luminosity" },
  params = { { "L0", "2e10 Lsun", sym = "L_0", unit = "Lsun", de = "Leuchtkraft bei 200 km/s", en = "luminosity at 200 km/s" } },
  f = function(s, P) return P.L0 * (s / 200e3) ^ 4 end,
  valid = function(s) return s > 50e3 and s < 450e3 end,
  formula = "L = L_0\\,(\\sigma/200\\,\\mathrm{km\\,s^{-1}})^4", ref = "Faber \\& Jackson (1976)",
}
Mo.register{
  name = "jeans-mass", kind = "exact",
  de = "Jeans-Masse über der Temperatur", en = "Jeans mass versus temperature",
  x = { sym = "T", unit = "K", de = "Temperatur", en = "temperature" },
  y = { sym = "M_J", unit = "Msun", de = "Jeans-Masse", en = "Jeans mass" },
  params = { { "n", "100", sym = "n", de = "Teilchendichte (cm^-3)", en = "number density (cm^-3)" },
    { "mu", "2.33", sym = "\\mu", de = "mittlere Teilchenmasse (m_H)", en = "mean particle mass (m_H)" } },
  f = function(T, P) return G.jeans(P.n, T, P.mu) * Msun end,
  valid = function(T) return T > 0 end,
  formula = "M_J = \\left(\\frac{5kT}{G\\mu m_H}\\right)^{3/2}\\left(\\frac{3}{4\\pi\\rho}\\right)^{1/2}",
  ref = "Jeans (1902)",
}

return G
