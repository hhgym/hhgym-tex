-- hhgym-radiation.lua -- Strahlung und Spektroskopie
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Schwarzkoerper (Planck, Rayleigh-Jeans, Wien), Wiensches Verschiebungsgesetz,
-- Stefan-Boltzmann, Linienprofile, Dopplerverschiebung, Lambert-Beer,
-- zusammengesetzte Spektren (Kontinuum, Absorptions- und Emissionslinien, SED),
-- Farben (Wellenlaenge, Schwarzkoerper) und Umrechnung Wellenlaenge/Frequenz/
-- Energie/Wellenzahl. Liniendaten liest das Modul aus den Dateien von
-- pgf-spectra (NIST bzw. Reader/Corliss), gefunden ueber kpse.
local U  = require('hhgym-units')
local N  = require('hhgym-num')
local K  = require('hhgym-base')
local Mo = require('hhgym-model')
local AT = require('hhgym-atomic')

local exp, log, sqrt, pi, abs = math.exp, math.log, math.sqrt, math.pi, math.abs
local c, h, kB = U.const.c.value, U.const.h.value, U.const.kB.value
local sigma = U.const.sigma.value
local bwien = U.const.wien.value                 -- m K
local XNU = 2.8214393721220787                   -- Maximum von x^3/(e^x-1)
local XLAM = 4.965114231744276                   -- Maximum von x^5/(e^x-1)

local R = {}

-- e^x - 1 ohne Ausloeschung
local function expm1(x)
  if abs(x) < 1e-5 then return x * (1 + x / 2 + x * x / 6) end
  return exp(x) - 1
end

-----------------------------------------------------------------------------
-- Schwarzkoerper (SI): B_lambda in W m^-3 sr^-1, B_nu in W m^-2 sr^-1 Hz^-1
-----------------------------------------------------------------------------
function R.planck_lambda(l, T)
  if l <= 0 or T <= 0 then return 0 end
  local x = h * c / (l * kB * T)
  if x > 700 then return 0 end
  return 2 * h * c * c / l ^ 5 / expm1(x)
end
function R.planck_nu(nu, T)
  if nu <= 0 or T <= 0 then return 0 end
  local x = h * nu / (kB * T)
  if x > 700 then return 0 end
  return 2 * h * nu ^ 3 / (c * c) / expm1(x)
end
function R.rj_lambda(l, T) return 2 * c * kB * T / l ^ 4 end
function R.rj_nu(nu, T) return 2 * nu * nu * kB * T / (c * c) end
function R.wien_lambda(l, T) return 2 * h * c * c / l ^ 5 * exp(-h * c / (l * kB * T)) end
function R.wien_nu(nu, T) return 2 * h * nu ^ 3 / (c * c) * exp(-h * nu / (kB * T)) end
function R.lambda_max(T) return bwien / T end
function R.nu_max(T) return XNU * kB * T / h end
R.XNU, R.XLAM = XNU, XLAM

-----------------------------------------------------------------------------
-- Linienprofile, auf das Maximum 1 normiert; w = Halbwertsbreite (FWHM)
-----------------------------------------------------------------------------
local LN2 = log(2)
function R.gauss_profile(d, w) return exp(-4 * LN2 * (d / w) ^ 2) end
function R.lorentz_profile(d, g) return 1 / (1 + (2 * d / g) ^ 2) end
-- Voigt: Gauss-FWHM wg, Lorentz-FWHM wl
function R.voigt_profile(d, wg, wl)
  if wg <= 0 then return R.lorentz_profile(d, wl) end
  if wl <= 0 then return R.gauss_profile(d, wg) end
  local s, g = wg / (2 * sqrt(2 * LN2)), wl / 2
  return N.voigt(d, s, g) / N.voigt(0, s, g)
end
-- Halbwertsbreite des Voigt-Profils (Olivero und Longbothum 1977, 0,02 %)
function R.voigt_fwhm(wg, wl) return 0.5346 * wl + sqrt(0.2166 * wl * wl + wg * wg) end
function R.profile(kind, d, w, wl)
  if kind == "lorentz" then return R.lorentz_profile(d, w) end
  if kind == "voigt" then return R.voigt_profile(d, w, wl or w) end
  return R.gauss_profile(d, w)
end
-- thermische Dopplerbreite (FWHM) einer Linie: lambda0 (m), T (K), Masse (kg)
function R.thermal_fwhm(l0, T, m) return l0 * sqrt(8 * kB * T * LN2 / (m * c * c)) end

-----------------------------------------------------------------------------
-- Doppler
-----------------------------------------------------------------------------
function R.doppler_classical(l0, v) return l0 * (1 + v / c) end
function R.doppler_relativistic(l0, v)
  local b = v / c
  if b >= 1 or b <= -1 then return 0 / 0 end
  return l0 * sqrt((1 + b) / (1 - b))
end
function R.z_of_v(v) local b = v / c return sqrt((1 + b) / (1 - b)) - 1 end
function R.v_of_z(z) local q = (1 + z) ^ 2 return c * (q - 1) / (q + 1) end

-----------------------------------------------------------------------------
-- Umrechnung Wellenlaenge / Frequenz / Energie / Wellenzahl (SI)
-----------------------------------------------------------------------------
local function spectral_kind(d)
  local function eq(a) return U.same(d, a) end
  if eq({ 1, 0, 0, 0, 0 }) then return "length" end
  if eq({ 0, 0, -1, 0, 0 }) then return "frequency" end
  if eq({ 2, 1, -2, 0, 0 }) then return "energy" end
  if eq({ -1, 0, 0, 0, 0 }) then return "wavenumber" end
  return nil
end
R.spectral_kind = spectral_kind
local function to_nu(x, kind)
  if kind == "length" then return c / x end
  if kind == "frequency" then return x end
  if kind == "energy" then return x / h end
  if kind == "wavenumber" then return c * x end
end
local function from_nu(nu, kind)
  if kind == "length" then return c / nu end
  if kind == "frequency" then return nu end
  if kind == "energy" then return h * nu end
  if kind == "wavenumber" then return nu / c end
end
-- x in Einheit 'from' -> Zahl in Einheit 'to' (beide Texte, z. B. nm, THz, eV, 1/cm)
function R.spectral(x, from, to)
  local uf, e1 = U.parse(from)
  if not uf then return nil, e1 end
  local ut, e2 = U.parse(to)
  if not ut then return nil, e2 end
  local kf, kt = spectral_kind(uf.d), spectral_kind(ut.d)
  if not kf then return nil, from .. " ist keine Wellenlänge, Frequenz, Energie oder Wellenzahl" end
  if not kt then return nil, to .. " ist keine Wellenlänge, Frequenz, Energie oder Wellenzahl" end
  return from_nu(to_nu(x * uf.f, kf), kt) / ut.f
end

-----------------------------------------------------------------------------
-- Farben
-----------------------------------------------------------------------------
-- Wellenlaenge (nm) -> r, g, b in [0,1] (Verfahren nach Bruton, Gamma 0.8,
-- Helligkeitsabfall an den Raendern des sichtbaren Bereichs)
function R.wl_rgb(l, gamma)
  gamma = gamma or 0.8
  local r, g, b = 0, 0, 0
  if l >= 380 and l < 440 then r, g, b = -(l - 440) / 60, 0, 1
  elseif l >= 440 and l < 490 then r, g, b = 0, (l - 440) / 50, 1
  elseif l >= 490 and l < 510 then r, g, b = 0, 1, -(l - 510) / 20
  elseif l >= 510 and l < 580 then r, g, b = (l - 510) / 70, 1, 0
  elseif l >= 580 and l < 645 then r, g, b = 1, -(l - 645) / 65, 0
  elseif l >= 645 and l <= 780 then r, g, b = 1, 0, 0 end
  local f = 0
  if l >= 380 and l < 420 then f = 0.3 + 0.7 * (l - 380) / 40
  elseif l >= 420 and l <= 700 then f = 1
  elseif l > 700 and l <= 780 then f = 0.3 + 0.7 * (780 - l) / 80 end
  local function a(v) return v > 0 and (v * f) ^ gamma or 0 end
  return a(r), a(g), a(b)
end

-- CIE-1931-Normspektralwerte, analytische Naeherung (Wyman, Sloan, Shirley 2013)
local function g3(l, mu, s1, s2)
  local s = l < mu and s1 or s2
  return exp(-0.5 * ((l - mu) / s) ^ 2)
end
function R.cie(l)
  local x = 1.056 * g3(l, 599.8, 37.9, 31.0) + 0.362 * g3(l, 442.0, 16.0, 26.7)
          - 0.065 * g3(l, 501.1, 20.4, 26.2)
  local y = 0.821 * g3(l, 568.8, 46.9, 40.5) + 0.286 * g3(l, 530.9, 16.3, 31.1)
  local z = 1.217 * g3(l, 437.0, 11.8, 36.0) + 0.681 * g3(l, 459.0, 26.0, 13.8)
  return x, y, z
end
local function srgb_gamma(v)
  if v <= 0.0031308 then return 12.92 * v end
  return 1.055 * v ^ (1 / 2.4) - 0.055
end
-- Farbe eines Schwarzkoerpers der Temperatur T (sRGB, hellste Komponente = 1)
function R.blackbody_rgb(T)
  local X, Y, Z = 0, 0, 0
  for l = 380, 780, 2 do
    local B = R.planck_lambda(l * 1e-9, T)
    local x, y, z = R.cie(l)
    X, Y, Z = X + B * x, Y + B * y, Z + B * z
  end
  local r = 3.2406 * X - 1.5372 * Y - 0.4986 * Z
  local g = -0.9689 * X + 1.8758 * Y + 0.0415 * Z
  local b = 0.0557 * X - 0.2040 * Y + 1.0570 * Z
  r, g, b = math.max(r, 0), math.max(g, 0), math.max(b, 0)
  local m = math.max(r, g, b)
  if m <= 0 then return 0, 0, 0 end
  return srgb_gamma(r / m), srgb_gamma(g / m), srgb_gamma(b / m)
end
function R.rgbspec(r, g, b)
  return string.format("{rgb,1:red,%.4f;green,%.4f;blue,%.4f}", r, g, b)
end

-----------------------------------------------------------------------------
-- Liniendaten aus pgf-spectra
-----------------------------------------------------------------------------
local linecache = {}
local function datafile(set)
  local name = "pgf-spectra.data." .. set .. ".tex"
  if kpse and kpse.find_file then
    local ok, p = pcall(kpse.find_file, name, "tex")
    if not ok then
      pcall(kpse.set_program_name, "luatex")
      ok, p = pcall(kpse.find_file, name, "tex")
    end
    if ok and p then return p end
  end
  return name
end
local function loadset(set)
  if linecache[set] then return linecache[set] end
  local path = datafile(set)
  local f = path and io.open(path, "r")
  if not f then return nil, "Liniendaten " .. set .. " von pgf-spectra nicht gefunden" end
  local s = f:read("*a"); f:close()
  local t = {}
  for el, body in s:gmatch("\\pgfspectra@elt@search{#1}{([%a]+)}{(.-)}{ALL") do
    local lines = {}
    for wl, I, q in body:gmatch("%[%s*([%d%.eE%+%-]+)%s+([%d%.eE%+%-]+)%s+([%d%-]+)%s*%]") do
      lines[#lines + 1] = { tonumber(wl), tonumber(I), tonumber(q) }
    end
    t[el] = lines
  end
  linecache[set] = t
  return t
end
-- Linien eines Elements: { {lambda_nm, I_rel (0..1), q}, ... }
-- opts: data = NIST|LSE, charge = 0|1|all, imin (relativ), from, to (nm)
function R.element_lines(el, opts)
  opts = opts or {}
  local set = (opts.data or "NIST"):upper()
  local t, e = loadset(set)
  if not t then return nil, e end
  local L = t[el]
  if not L then return nil, "Element '" .. el .. "' nicht in den Daten " .. set end
  local charge = opts.charge
  local sel, imax = {}, 0
  for _, l in ipairs(L) do
    if charge == nil or charge == "all" or tonumber(charge) == l[3] then
      if (not opts.from or l[1] >= opts.from) and (not opts.to or l[1] <= opts.to) then
        sel[#sel + 1] = l
        if l[2] > imax then imax = l[2] end
      end
    end
  end
  local out = {}
  for _, l in ipairs(sel) do
    local ir = imax > 0 and l[2] / imax or 0
    if ir >= (opts.imin or 0) then out[#out + 1] = { l[1], ir, l[3] } end
  end
  return out
end

-----------------------------------------------------------------------------
-- Zusammengesetzte Spektren
-----------------------------------------------------------------------------
-- spec (Text): continuum=planck|flat|power-law|none, T, eps, scale, k, lambda0,
--   components={{T=5000 K, label=Stern}, {T=50 K, scale=1e6, label=Staub}},
--   absorption={H, Na}, emission={H}, lines={656.28/0.6, 486.13/0.4},
--   depth=0.8, strength=1, width=0.3 nm, lorentz width=, profile=gauss|lorentz|voigt,
--   data=NIST|LSE, charge=0|1|all, Imin=0.05, z=, v=, from=, to= (Linienauswahl)
-- Ergebnis: Tabelle mit f(lambda_SI) -> Intensitaet, Komponenten, Linien, Einheit
local function q(s, unit)
  local x, e = U.quantity(tostring(s), unit)
  if not x then error(e, 0) end
  return x
end
local function component(spec, base)
  local O = type(spec) == "table" and spec or K.parse(spec)
  local m = O.map
  local kind = m.type or m.continuum or base or "planck"
  local T = m.T and q(m.T, "K") or 5772
  local eps = m.eps and (K.eval(m.eps) or 1) or 1
  local scale = m.scale and (K.eval(m.scale) or 1) or 1
  local comp = { kind = kind, label = m.label, T = T }
  if kind == "planck" or kind == "graybody" then
    comp.f = function(l) return scale * eps * R.planck_lambda(l, T) end
  elseif kind == "flat" then
    comp.f = function() return scale end
  elseif kind == "power-law" then
    local k = K.eval(m.k or "-2") or -2
    local l0 = m.lambda0 and q(m.lambda0, "nm") or 500e-9
    comp.f = function(l) return scale * (l / l0) ^ k end
  elseif kind == "quasar" then
    comp.f = function(l) return scale * R.quasar_continuum(l) end
  elseif kind == "none" then
    comp.f = function() return 0 end
  else
    error("Kontinuum '" .. kind .. "' unbekannt (planck, flat, power-law, quasar, none)", 0)
  end
  return comp
end

-- Quasar-Vorlage: Emissionslinien mit Ruhewellenlaenge (nm, Vakuum),
-- Aequivalentbreite im Ruhesystem (nm) und Art (breit/schmal). Richtwerte,
-- angelehnt an das SDSS-Komposit von Vanden Berk et al. (2001, AJ 122, 549).
R.quasar_lines = {
  { "Lya",    121.567, 9.3,  "broad",  "Ly$\\alpha$" },
  { "NV",     124.0,   0.6,  "broad",  "N\\,\\textsc{v}" },
  { "OI",     130.5,   0.2,  "broad",  "O\\,\\textsc{i}" },
  { "CII",    133.5,   0.06, "broad",  "C\\,\\textsc{ii}" },
  { "SiIV",   139.8,   0.81, "broad",  "Si\\,\\textsc{iv}" },
  { "CIV",    154.9,   2.38, "broad",  "C\\,\\textsc{iv}" },
  { "HeII",   164.0,   0.1,  "broad",  "He\\,\\textsc{ii}" },
  { "CIII]",  190.9,   2.12, "broad",  "C\\,\\textsc{iii}]" },
  { "MgII",   279.9,   3.23, "broad",  "Mg\\,\\textsc{ii}" },
  { "[NeV]",  342.6,   0.12, "narrow", "[Ne\\,\\textsc{v}]" },
  { "[OII]",  372.8,   0.16, "narrow", "[O\\,\\textsc{ii}]" },
  { "[NeIII]",386.9,   0.14, "narrow", "[Ne\\,\\textsc{iii}]" },
  { "Hd",     410.3,   0.5,  "broad",  "H$\\delta$" },
  { "Hg",     434.2,   1.26, "broad",  "H$\\gamma$" },
  { "Hb",     486.3,   4.62, "broad",  "H$\\beta$" },
  { "[OIII]4959", 496.0, 0.35, "narrow", "[O\\,\\textsc{iii}]" },
  { "[OIII]",  500.8,  1.32, "narrow", "[O\\,\\textsc{iii}]" },
  { "HeI",    587.7,   0.15, "broad",  "He\\,\\textsc{i}" },
  { "Ha",     656.5,  19.45, "broad",  "H$\\alpha$" },
}
-- Kontinuum der Vorlage: f_lambda ~ lambda^-1.56 (alpha_nu = -0.44), ab 500 nm
-- lambda^0.45 (alpha_nu = -2.45, Wirtsgalaxie), normiert auf 1 bei 145 nm
function R.quasar_continuum(l)
  local x = l * 1e9
  if x < 500 then return (x / 145) ^ -1.56 end
  return (500 / 145) ^ -1.56 * (x / 500) ^ 0.45
end
local LYA, LYLIM = 121.567e-9, 91.1753e-9
R.LYA, R.LYLIM = LYA, LYLIM

function R.spectrum(spec)
  local ok, res = pcall(function()
    local O = K.parse(spec)
    local m = O.map
    local S = { comps = {}, absl = {}, emil = {} }
    -- Kontinuum
    local template = m.template and K.trim(m.template)
    if template == "quasar" and not m.continuum and not m.components then m.continuum = "quasar" end
    if m.components then
      for _, cs in ipairs(K.splittop(m.components)) do
        cs = K.trim(K.stripbraces(K.trim(cs)))
        if cs ~= "" then S.comps[#S.comps + 1] = component(cs) end
      end
    else
      S.comps[1] = component(O, m.continuum or "planck")
    end
    local planck = false
    for _, cp in ipairs(S.comps) do if cp.kind == "planck" or cp.kind == "graybody" then planck = true end end
    S.planck = planck
    -- Rotverschiebung
    local z = 0
    if m.z then z = K.eval(m.z) or 0 end
    if m.v then z = R.z_of_v(q(m.v, "km/s")) end
    S.z = z
    local shiftcont = K.bool(m["shift continuum"], template == "quasar")
    -- Linien
    local width = q(m.width or "0.3 nm", "nm")
    local lwidth = m["lorentz width"] and q(m["lorentz width"], "nm") or width
    local prof = m.profile or "gauss"
    local depth = K.eval(m.depth or "0.8") or 0.8
    if depth >= 1 then depth = 0.999 end
    local strength = K.eval(m.strength or "1") or 1
    local sel = {
      data = m.data, charge = m.charge or "0",
      imin = K.eval(m.Imin or m.imin or "0") or 0,
      from = m["lines from"] and q(m["lines from"], "nm") * 1e9 or 300,
      to = m["lines to"] and q(m["lines to"], "nm") * 1e9 or 1100,
    }
    local function addel(list, target)
      for _, el in ipairs(K.splittop(list)) do
        el = K.trim(el)
        if el ~= "" then
          local L, e = R.element_lines(el, sel)
          if not L then error(e, 0) end
          for _, l in ipairs(L) do target[#target + 1] = { l[1] * 1e-9, l[2], el } end
        end
      end
    end
    -- Breite in km/s (fuer alle Linien ohne eigene Breite)
    local vwidth = m["velocity width"] and q(m["velocity width"], "km/s") or nil
    if template == "quasar" then
      local vb = q(m["broad width"] or "4000 km/s", "km/s")
      local vn = q(m["narrow width"] or "500 km/s", "km/s")
      local only
      if m["quasar lines"] then
        only = {}
        for _, n in ipairs(K.splittop(m["quasar lines"])) do only[K.trim(n)] = true end
      end
      for _, L in ipairs(R.quasar_lines) do
        if not only or only[L[1]] then
          local v = L[4] == "narrow" and vn or vb
          local lam = L[2] * 1e-9
          -- Hoehe ueber dem Kontinuum aus der Aequivalentbreite (Gauss-Profil)
          local hgt = (L[3] * 1e-9) / (1.0645 * lam * v / c)
          S.emil[#S.emil + 1] = { lam, hgt, L[5], v }
        end
      end
    end
    if m.absorption then addel(m.absorption, S.absl) end
    if m.emission then addel(m.emission, S.emil) end
    if m.lines then
      local target = (m.continuum == "none" and not m.components) and S.emil or S.absl
      if m["line type"] == "emission" then target = S.emil elseif m["line type"] == "absorption" then target = S.absl end
      for _, it in ipairs(K.splittop(m.lines)) do
        it = K.trim(it)
        if it ~= "" then
          local a, b = it:match("^(.-)/(.*)$")
          local lam = q(a or it, "nm")
          target[#target + 1] = { lam, tonumber(b) or 1, "" }
        end
      end
    end
    if vwidth then
      for _, t in ipairs({ S.absl, S.emil }) do
        for _, l in ipairs(t) do if not l[4] then l[4] = vwidth end end
      end
    end
    -- Verschiebung der Linienorte
    for _, t in ipairs({ S.absl, S.emil }) do
      for _, l in ipairs(t) do l[1] = l[1] * (1 + z) end
    end
    local wobs = width * (1 + z)
    local wlobs = lwidth * (1 + z)
    local reach = 12 * math.max(wobs, wlobs) + (prof ~= "gauss" and 200 * wlobs or 0)
    local function sumprof(list, lam, weight)
      local s = 0
      for _, l in ipairs(list) do
        local d = lam - l[1]
        if l[4] then
          local w = l[1] * l[4] / c
          local rr = 12 * w + (prof ~= "gauss" and 200 * w or 0)
          if abs(d) < rr then s = s + weight(l[2]) * R.profile(prof, d, w, w) end
        elseif abs(d) < reach then s = s + weight(l[2]) * R.profile(prof, d, wobs, wlobs) end
      end
      return s
    end
    -- Lyman-alpha-Wald: zufaellige Absorber zwischen Lyman-Kante und Lyman alpha
    S.forest = {}
    local forest = m.forest and K.bool(m.forest, true)
    if forest and z > 0 then
      local rng = N.rng(tonumber(m.seed) or 1)
      local dens = K.eval(m["forest density"] or "1") or 1
      local g = 2.47
      local zmin = math.max(0, LYLIM * (1 + z) / LYA - 1)
      local zmax = z
      local a0, a1 = (1 + zmin) ^ (g + 1), (1 + zmax) ^ (g + 1)
      local nexp = dens * 6.1 * (a1 - a0) / (g + 1)
      local n = math.floor(nexp + rng.uniform())
      local fw = q(m["forest width"] or "60 km/s", "km/s")
      for _ = 1, n do
        local za = (a0 + rng.uniform() * (a1 - a0)) ^ (1 / (g + 1)) - 1
        local t0 = math.min(50, 0.1 * rng.uniform() ^ -2)
        S.forest[#S.forest + 1] = { LYA * (1 + za), t0, fw }
      end
    end
    -- Ly-beta-Wald: jeder Absorber des Waldes absorbiert auch in Ly beta
    local LYB = 102.57223e-9
    if forest and K.bool(m["lyman beta"], true) then
      local n = #S.forest
      for i = 1, n do
        local a = S.forest[i]
        S.forest[#S.forest + 1] = { a[1] / LYA * LYB, a[2] * 0.1602, a[3] }
      end
    end
    -- Absorptionssysteme: Linien mit Saeulendichte (Voigt, Atomdaten nach Morton 2003)
    S.sys, S.syslabels, S.smooth = {}, {}, {}
    local function addion(ion, Ncm, b, zs, label, custom)
      local lines = custom or AT.ions[ion]
      if not lines then
        error("Ion '" .. ion .. "' nicht in der Tabelle; lambda=, f= (und gamma=) angeben", 0)
      end
      local best, bl
      for _, L in ipairs(lines) do
        local lam0 = L[1] * 1e-10 * (1 + zs)
        local t0 = AT.tau0(Ncm, L[2], L[1], b / 1e3)
        local a = AT.a(L[3] or 0, L[1], b / 1e3)
        S.sys[#S.sys + 1] = { lam0, t0, a, b, AT.reach(t0, a, 1e-4) }
        if not best or L[2] * L[1] > best then best, bl = L[2] * L[1], lam0 end
      end
      S.syslabels[#S.syslabels + 1] = { bl, label or AT.ionlabel(ion), zs, ion, log(Ncm) / log(10) }
      if ion == "H I" then
        S.smooth[#S.smooth + 1] = function(lam)
          return AT.tau_lyman_limit(Ncm, lam / (1 + zs) * 1e10)
        end
      end
    end
    local function colN(Om, ion, custom, b)
      local mm = Om.map
      if mm.logN then return 10 ^ (K.eval(mm.logN) or 0) end
      if mm.N then
        local sN = K.trim(mm.N)
        local num, rest = sN:match("^(%S+)%s*(.*)$")
        if rest == "" then return tonumber(num) end
        return q(sN, "1/cm^2") * 1e-4
      end
      if mm.ew then
        local lines = custom or AT.ions[ion]
        if not lines then error("Ion '" .. ion .. "' unbekannt", 0) end
        local L = lines[1]
        for _, x in ipairs(lines) do if x[2] * x[1] > L[2] * L[1] then L = x end end
        local W = q(mm.ew, "AA") * 1e10
        local Nc = AT.column_from_ew(W / L[1], L[2], L[1], L[3] or 0, b / 1e3)
        if not Nc then error("Aequivalentbreite " .. mm.ew .. " ist fuer " .. ion .. " nicht erreichbar", 0) end
        return Nc
      end
      error("Absorber " .. ion .. ": logN=, N= oder ew= fehlt", 0)
    end
    if m.absorbers then
      local alist = K.trim(m.absorbers)
      -- ein einzelner Absorber verliert beim Einlesen seine Klammern
      local items = alist:sub(1, 1) == "{" and K.splittop(alist) or { alist }
      for _, as in ipairs(items) do
        as = K.trim(K.stripbraces(K.trim(as)))
        if as ~= "" then
          local Oa = K.parse(as)
          local ma = Oa.map
          local zs = ma.z and (K.eval(ma.z) or 0) or z
          if ma.v then zs = (1 + zs) * (1 + R.z_of_v(q(ma.v, "km/s"))) - 1 end
          local b = q(ma.b or "20 km/s", "km/s")
          if ma.columns then
            local Oc = K.parse(K.stripbraces(K.trim(ma.columns)))
            for _, it in ipairs(Oc.order) do
              local ion = AT.ionname(it.k)
              addion(ion, 10 ^ (K.eval(it.v or "0") or 0), b, zs)
            end
          else
            local ion = AT.ionname(ma.ion or "H I")
            local custom
            if ma.lambda then
              custom = { { q(ma.lambda, "nm") * 1e10, K.eval(ma.f or "0.5") or 0.5,
                ma.gamma and q(ma.gamma, "1/s") or 0 } }
            end
            addion(ion, colN(Oa, ion, custom, b), b, zs, ma.label, custom)
          end
        end
      end
    end
    -- interstellares Medium der Milchstrasse (z = 0)
    local ebv = m.ebv and (K.eval(m.ebv) or 0) or nil
    if m.interstellar then
      local ism = K.trim(K.stripbraces(K.trim(m.interstellar)))
      local e = ebv or 0.1
      local bism = m["interstellar b"] and q(m["interstellar b"], "km/s") or nil
      if ism == "standard" or ism == "true" or ism == "" then
        for _, it in ipairs(AT.ism_standard) do
          addion(it[1], 10 ^ (it[2] + log(math.max(e, 1e-6) / 0.1) / log(10)), bism or it[3] * 1e3, 0)
        end
      else
        local Oc = K.parse(ism)
        for _, it in ipairs(Oc.order) do
          local ion = AT.ionname(it.k)
          addion(ion, 10 ^ (K.eval(it.v or "0") or 0), bism or 5e3, 0)
        end
      end
      if K.bool(m.dibs, true) then
        for _, d in ipairs(AT.dibs) do
          local l0, w = d[1] * 1e-10, d[2] * 1e-10
          local W = d[3] * e * 1e-10
          local t0 = W / (1.0645 * w)       -- schwache Baender: Tiefe ~ W/(1.06 FWHM)
          S.smooth[#S.smooth + 1] = function(lam)
            local dd = lam - l0
            if abs(dd) > 6 * w then return 0 end
            return t0 * R.gauss_profile(dd, w)
          end
          S.syslabels[#S.syslabels + 1] = { l0, "DIB " .. d[4], 0, "DIB", nil }
        end
      end
    end
    -- mittlere Absorption des IGM (Gunn-Peterson-Trog bei hohem z)
    local igm = m.igm and K.trim(m.igm) or (K.bool(m["gunn peterson"], false) and "mean" or "none")
    if igm == "mean" and z > 0 then
      S.smooth[#S.smooth + 1] = function(lam)
        local t = 0
        local za = lam / LYA - 1
        if za < z and za > 0 then t = t + AT.tau_eff_lya(za) end
        local zb = lam / LYB - 1
        if zb < z and zb > 0 then t = t + 0.1602 * AT.tau_eff_lya(zb) end
        return t
      end
    end
    -- BAL-Troege: breite, blauverschobene Absorption der Resonanzlinien
    if m.bal then
      local Ob = K.parse(K.stripbraces(K.trim(m.bal)))
      local mb = Ob.map
      local v1 = q(mb["v min"] or "3000 km/s", "km/s")
      local v2 = q(mb["v max"] or "15000 km/s", "km/s")
      local dep = K.eval(mb.depth or "0.7") or 0.7
      if dep >= 1 then dep = 0.999 end
      local tmax = -log(1 - dep)
      local soft = 0.1 * (v2 - v1)
      local ions = mb.ions and K.splittop(K.stripbraces(K.trim(mb.ions))) or { "C IV", "Si IV", "N V" }
      for _, ion in ipairs(ions) do
        ion = AT.ionname(ion)
        local L = AT.ions[ion]
        if not L then error("BAL: Ion '" .. ion .. "' unbekannt", 0) end
        local l0 = 0
        for _, x in ipairs(L) do l0 = l0 + x[1] end
        l0 = l0 / #L * 1e-10 * (1 + z)
        S.smooth[#S.smooth + 1] = function(lam)
          local v = (1 - lam / l0) * c
          if v < v1 - 3 * soft or v > v2 + 3 * soft then return 0 end
          local s1 = 1 / (1 + exp(-(v - v1) / (0.3 * soft)))
          local s2 = 1 / (1 + exp((v - v2) / (0.3 * soft)))
          return tmax * s1 * s2
        end
        S.syslabels[#S.syslabels + 1] = { l0 * (1 - 0.5 * (v1 + v2) / c), "BAL " .. AT.ionlabel(ion), z, ion, nil }
      end
    end
    -- Staubroetung: Milchstrasse (ebv, z = 0) und Wirt (host ebv, bei z)
    local dust = {}
    if ebv and ebv > 0 and K.bool(m.reddening, true) then
      local law = m["dust law"] and K.trim(m["dust law"]) or "mw"
      local RV = K.eval(m.RV or "3.1") or 3.1
      dust[#dust + 1] = function(lam) return ebv * AT.extinction(lam, law, RV) end
    end
    if m["host ebv"] then
      local he = K.eval(m["host ebv"]) or 0
      local law = m["host dust law"] and K.trim(m["host dust law"]) or "smc"
      dust[#dust + 1] = function(lam) return he * AT.extinction(lam / (1 + z), law, 3.1) end
    end
    S.dust = function(lam)
      if #dust == 0 then return 1 end
      local A = 0
      for _, f in ipairs(dust) do A = A + f(lam) end
      return 10 ^ (-0.4 * A)
    end
    local tauLL = K.eval(m["lyman limit"] or (forest and "2" or "0")) or 0
    local lamLL = LYLIM * (1 + z)
    local tau = function(I) return -log(1 - depth * I) end
    local cont = function(lam)
      local l = shiftcont and lam / (1 + z) or lam
      local s = 0
      for _, cp in ipairs(S.comps) do s = s + cp.f(l) end
      return s
    end
    S.continuum = cont
    S.component = function(i) return S.comps[i] and S.comps[i].f end
    -- Hoehe der Emissionslinien: relativ zum Kontinuum bei der Linie, ohne Kontinuum 1
    local nocont = true
    for _, cp in ipairs(S.comps) do if cp.kind ~= "none" then nocont = false end end
    S.nocont = nocont
    S.transmission = function(lam)
      local t = 0
      if #S.absl > 0 then t = sumprof(S.absl, lam, tau) end
      for _, a in ipairs(S.forest) do
        local w = a[1] * a[3] / c
        local d = lam - a[1]
        if abs(d) < 8 * w then t = t + a[2] * R.gauss_profile(d, w) end
      end
      if tauLL > 0 and lam < lamLL then t = t + tauLL * (lam / lamLL) ^ 3 end
      for _, L in ipairs(S.sys) do
        local x = (lam / L[1] - 1) * c / L[4]
        if abs(x) < L[5] then t = t + L[2] * AT.H(L[3], x) end
      end
      for _, f in ipairs(S.smooth) do t = t + f(lam) end
      local D = S.dust(lam)
      if t == 0 then return D end
      return exp(-t) * D
    end
    S.f = function(lam)
      local C = cont(lam)
      local T = S.transmission(lam)
      local I = C * T
      if #S.emil > 0 then
        local ref = nocont and 1 or C
        local D = S.dust(lam)
        -- Emission liegt hinter den Absorbern: auch sie wird geschwaecht
        local Tl = D > 0 and T / D or 0
        I = I + ref * strength * sumprof(S.emil, lam, function(x) return x end) * (shiftcont and Tl or 1) * D
      end
      return I
    end
    return S
  end)
  if not ok then return nil, res end
  return res
end

-----------------------------------------------------------------------------
-- Modelle
-----------------------------------------------------------------------------
local Tpar = { "T", "5772 K", sym = "T", objkey = "temperature", de = "Temperatur", en = "temperature" }
local epspar = { "eps", "1", sym = "\\varepsilon", de = "Emissionsgrad", en = "emissivity" }
local lampar = { "lambda0", "656.28 nm", sym = "\\lambda_0", de = "Ruhewellenlänge", en = "rest wavelength" }

local function xl(T, l) return h * c / (l * kB * T) end

Mo.register{
  name = "planck-lambda", aliases = { "planck" }, kind = "exact",
  de = "Plancksches Strahlungsgesetz (Wellenlänge)", en = "Planck's law (wavelength)",
  x = { sym = "\\lambda", unit = "nm", de = "Wellenlänge", en = "wavelength" },
  y = { sym = "B_\\lambda", unit = "kW/(m^2 sr nm)", de = "spektrale Strahldichte", en = "spectral radiance" },
  params = { Tpar, epspar },
  f = function(l, P) return P.eps * R.planck_lambda(l, P.T) end,
  peak = function(P) return R.lambda_max(P.T) end,
  formula = "B_\\lambda = \\varepsilon\\,\\frac{2hc^2}{\\lambda^5}\\,\\frac{1}{e^{hc/(\\lambda k_\\mathrm{B}T)}-1}",
  ref = "Planck (1900)",
}
Mo.register{
  name = "planck-nu", kind = "exact",
  de = "Plancksches Strahlungsgesetz (Frequenz)", en = "Planck's law (frequency)",
  x = { sym = "\\nu", unit = "THz", de = "Frequenz", en = "frequency" },
  y = { sym = "B_\\nu", unit = "nW/(m^2 sr Hz)", de = "spektrale Strahldichte", en = "spectral radiance" },
  params = { Tpar, epspar },
  f = function(nu, P) return P.eps * R.planck_nu(nu, P.T) end,
  peak = function(P) return R.nu_max(P.T) end,
  formula = "B_\\nu = \\varepsilon\\,\\frac{2h\\nu^3}{c^2}\\,\\frac{1}{e^{h\\nu/(k_\\mathrm{B}T)}-1}",
  ref = "Planck (1900)",
}
Mo.register{
  name = "rayleigh-jeans-lambda", aliases = { "rayleigh-jeans" }, kind = "approx",
  de = "Rayleigh-Jeans-Gesetz (Wellenlänge)", en = "Rayleigh-Jeans law (wavelength)",
  x = { sym = "\\lambda", unit = "nm", de = "Wellenlänge", en = "wavelength" },
  y = { sym = "B_\\lambda", unit = "kW/(m^2 sr nm)", de = "spektrale Strahldichte", en = "spectral radiance" },
  params = { Tpar, epspar },
  f = function(l, P) return P.eps * R.rj_lambda(l, P.T) end,
  valid = function(l, P) return xl(P.T, l) < 0.2 end,
  validtext_de = "für $hc/(\\lambda k_\\mathrm{B}T) < 0{,}2$ (Fehler unter \\SI{10}{\\percent})",
  validtext_en = "for $hc/(\\lambda k_\\mathrm{B}T) < 0.2$ (error below \\SI{10}{\\percent})",
  formula = "B_\\lambda = \\frac{2ck_\\mathrm{B}T}{\\lambda^4}", ref = "Rayleigh (1900), Jeans (1905)",
}
Mo.register{
  name = "rayleigh-jeans-nu", kind = "approx",
  de = "Rayleigh-Jeans-Gesetz (Frequenz)", en = "Rayleigh-Jeans law (frequency)",
  x = { sym = "\\nu", unit = "THz", de = "Frequenz", en = "frequency" },
  y = { sym = "B_\\nu", unit = "nW/(m^2 sr Hz)", de = "spektrale Strahldichte", en = "spectral radiance" },
  params = { Tpar, epspar },
  f = function(nu, P) return P.eps * R.rj_nu(nu, P.T) end,
  valid = function(nu, P) return h * nu / (kB * P.T) < 0.2 end,
  validtext_de = "für $h\\nu/(k_\\mathrm{B}T) < 0{,}2$", validtext_en = "for $h\\nu/(k_\\mathrm{B}T) < 0.2$",
  formula = "B_\\nu = \\frac{2\\nu^2k_\\mathrm{B}T}{c^2}", ref = "Rayleigh (1900), Jeans (1905)",
}
Mo.register{
  name = "wien-lambda", aliases = { "wien-approximation" }, kind = "approx",
  de = "Wiensches Strahlungsgesetz (Wellenlänge)", en = "Wien approximation (wavelength)",
  x = { sym = "\\lambda", unit = "nm", de = "Wellenlänge", en = "wavelength" },
  y = { sym = "B_\\lambda", unit = "kW/(m^2 sr nm)", de = "spektrale Strahldichte", en = "spectral radiance" },
  params = { Tpar, epspar },
  f = function(l, P) return P.eps * R.wien_lambda(l, P.T) end,
  valid = function(l, P) return xl(P.T, l) > 3 end,
  validtext_de = "für $hc/(\\lambda k_\\mathrm{B}T) > 3$ (Fehler unter \\SI{5}{\\percent})",
  validtext_en = "for $hc/(\\lambda k_\\mathrm{B}T) > 3$ (error below \\SI{5}{\\percent})",
  formula = "B_\\lambda = \\frac{2hc^2}{\\lambda^5}\\,e^{-hc/(\\lambda k_\\mathrm{B}T)}", ref = "Wien (1896)",
}
Mo.register{
  name = "wien-nu", kind = "approx",
  de = "Wiensches Strahlungsgesetz (Frequenz)", en = "Wien approximation (frequency)",
  x = { sym = "\\nu", unit = "THz", de = "Frequenz", en = "frequency" },
  y = { sym = "B_\\nu", unit = "nW/(m^2 sr Hz)", de = "spektrale Strahldichte", en = "spectral radiance" },
  params = { Tpar, epspar },
  f = function(nu, P) return P.eps * R.wien_nu(nu, P.T) end,
  valid = function(nu, P) return h * nu / (kB * P.T) > 3 end,
  validtext_de = "für $h\\nu/(k_\\mathrm{B}T) > 3$", validtext_en = "for $h\\nu/(k_\\mathrm{B}T) > 3$",
  formula = "B_\\nu = \\frac{2h\\nu^3}{c^2}\\,e^{-h\\nu/(k_\\mathrm{B}T)}", ref = "Wien (1896)",
}
Mo.register{
  name = "wien-displacement", aliases = { "wien" }, kind = "exact",
  de = "Wiensches Verschiebungsgesetz", en = "Wien's displacement law",
  x = { sym = "T", unit = "K", de = "Temperatur", en = "temperature" },
  y = { sym = "\\lambda_\\mathrm{max}", unit = "nm", de = "Wellenlänge des Maximums", en = "wavelength of the maximum" },
  params = {},
  f = function(T) return R.lambda_max(T) end,
  formula = "\\lambda_\\mathrm{max} = \\frac{b}{T}", ref = "Wien (1893)",
}
Mo.register{
  name = "wien-frequency", kind = "exact",
  de = "Wiensches Verschiebungsgesetz (Frequenz)", en = "Wien's displacement law (frequency)",
  x = { sym = "T", unit = "K", de = "Temperatur", en = "temperature" },
  y = { sym = "\\nu_\\mathrm{max}", unit = "THz", de = "Frequenz des Maximums", en = "frequency of the maximum" },
  params = {},
  f = function(T) return R.nu_max(T) end,
  formula = "\\nu_\\mathrm{max} = 2{,}821\\,\\frac{k_\\mathrm{B}T}{h}", ref = "Wien (1893)",
}
Mo.register{
  name = "stefan-boltzmann", kind = "exact",
  de = "Stefan-Boltzmann-Gesetz", en = "Stefan-Boltzmann law",
  x = { sym = "T", unit = "K", de = "Temperatur", en = "temperature" },
  y = { sym = "M", unit = "MW/m^2", de = "spezifische Ausstrahlung", en = "radiant exitance" },
  params = { epspar },
  f = function(T, P) return P.eps * sigma * T ^ 4 end,
  formula = "M = \\varepsilon\\,\\sigma T^4", ref = "Stefan (1879), Boltzmann (1884)",
}
Mo.register{
  name = "luminosity", aliases = { "stefan-boltzmann-luminosity" }, kind = "exact",
  de = "Leuchtkraft (Stefan-Boltzmann)", en = "luminosity (Stefan-Boltzmann)",
  x = { sym = "T", unit = "K", de = "Temperatur", en = "temperature" },
  y = { sym = "L", unit = "Lsun", de = "Leuchtkraft", en = "luminosity" },
  params = { { "R", "1 Rsun", sym = "R", objkey = "radius", de = "Radius", en = "radius" }, epspar },
  f = function(T, P) return 4 * pi * P.R ^ 2 * P.eps * sigma * T ^ 4 end,
  formula = "L = 4\\pi R^2\\,\\varepsilon\\sigma T^4", ref = "Stefan (1879), Boltzmann (1884)",
}
local wpar = { "fwhm", "0.1 nm", sym = "\\Delta\\lambda", de = "Halbwertsbreite", en = "full width at half maximum" }
Mo.register{
  name = "gauss-line", kind = "exact",
  de = "Gauß-Profil (Dopplerverbreiterung)", en = "Gaussian profile (Doppler broadening)",
  x = { sym = "\\lambda", unit = "nm", de = "Wellenlänge", en = "wavelength" },
  y = { sym = "\\phi", unit = "1", de = "Linienprofil", en = "line profile" },
  params = { lampar, wpar },
  f = function(l, P) return R.gauss_profile(l - P.lambda0, P.fwhm) end,
  formula = "\\phi = e^{-4\\ln 2\\,(\\lambda-\\lambda_0)^2/\\Delta\\lambda^2}", ref = "",
}
Mo.register{
  name = "lorentz-line", kind = "exact",
  de = "Lorentz-Profil (Stoß- und natürliche Verbreiterung)", en = "Lorentzian profile (pressure and natural broadening)",
  x = { sym = "\\lambda", unit = "nm", de = "Wellenlänge", en = "wavelength" },
  y = { sym = "\\phi", unit = "1", de = "Linienprofil", en = "line profile" },
  params = { lampar, wpar },
  f = function(l, P) return R.lorentz_profile(l - P.lambda0, P.fwhm) end,
  formula = "\\phi = \\frac{1}{1+4(\\lambda-\\lambda_0)^2/\\Delta\\lambda^2}", ref = "",
}
Mo.register{
  name = "voigt-line", kind = "exact",
  de = "Voigt-Profil (Faltung aus Gauß und Lorentz)", en = "Voigt profile (Gaussian convolved with Lorentzian)",
  x = { sym = "\\lambda", unit = "nm", de = "Wellenlänge", en = "wavelength" },
  y = { sym = "\\phi", unit = "1", de = "Linienprofil", en = "line profile" },
  params = { lampar, { "fwhm", "0.1 nm", sym = "\\Delta\\lambda_\\mathrm{G}", de = "Gauß-Halbwertsbreite", en = "Gaussian FWHM" },
    { "lorentz", "0.1 nm", sym = "\\Delta\\lambda_\\mathrm{L}", de = "Lorentz-Halbwertsbreite", en = "Lorentzian FWHM" } },
  f = function(l, P) return R.voigt_profile(l - P.lambda0, P.fwhm, P.lorentz) end,
  formula = "\\phi = (G * L)(\\lambda-\\lambda_0)", ref = "Voigt (1912), Humlíček (1982)",
}
-- Wachstumskurve: Aequivalentbreite einer Absorptionslinie ueber der Saeulendichte
Mo.register{
  name = "curve-of-growth", aliases = { "cog" }, kind = "numeric",
  de = "Wachstumskurve einer Absorptionslinie (Voigt)", en = "curve of growth of an absorption line (Voigt)",
  x = { sym = "N", unit = "1/cm^2", de = "Säulendichte", en = "column density" },
  y = { sym = "W_\\lambda", unit = "AA", de = "Äquivalentbreite", en = "equivalent width" },
  params = {
    { "lambda0", "1215.67 AA", sym = "\\lambda_0", de = "Ruhewellenlänge", en = "rest wavelength" },
    { "f", "0.4164", sym = "f", de = "Oszillatorstärke", en = "oscillator strength" },
    { "gamma", "6.265e8 1/s", sym = "\\Gamma", de = "Dämpfungskonstante", en = "damping constant" },
    { "b", "30 km/s", sym = "b", de = "Dopplerparameter", en = "Doppler parameter" },
  },
  f = function(Nsi, P)
    local lamA = P.lambda0 * 1e10
    return AT.ew_rel(Nsi * 1e-4, P.f, lamA, P.gamma, P.b / 1e3) * P.lambda0
  end,
  formula = "W_\\lambda = \\lambda_0\\,\\frac{b}{c}\\int\\bigl(1-e^{-\\tau_0 H(a,x)}\\bigr)\\,\\mathrm{d}x",
  ref = "Spitzer (1978); Atomdaten Morton (2003)",
}
Mo.register{
  name = "doppler-classical", aliases = { "doppler" }, kind = "approx",
  de = "Dopplereffekt (klassisch)", en = "Doppler effect (classical)",
  x = { sym = "v_r", unit = "km/s", de = "Radialgeschwindigkeit", en = "radial velocity" },
  y = { sym = "\\lambda", unit = "nm", de = "beobachtete Wellenlänge", en = "observed wavelength" },
  params = { lampar },
  f = function(v, P) return R.doppler_classical(P.lambda0, v) end,
  valid = function(v) return abs(v) < 0.1 * c end,
  validtext_de = "nur für $|v_r| \\ll c$", validtext_en = "only for $|v_r| \\ll c$",
  formula = "\\lambda = \\lambda_0\\left(1+\\frac{v_r}{c}\\right)", ref = "Doppler (1842)",
}
Mo.register{
  name = "doppler-relativistic", kind = "exact",
  de = "Dopplereffekt (relativistisch, radial)", en = "Doppler effect (relativistic, radial)",
  x = { sym = "v_r", unit = "km/s", de = "Radialgeschwindigkeit", en = "radial velocity" },
  y = { sym = "\\lambda", unit = "nm", de = "beobachtete Wellenlänge", en = "observed wavelength" },
  params = { lampar },
  f = function(v, P) return R.doppler_relativistic(P.lambda0, v) end,
  formula = "\\lambda = \\lambda_0\\sqrt{\\frac{1+v_r/c}{1-v_r/c}}", ref = "Einstein (1905)",
}
Mo.register{
  name = "redshift", kind = "exact",
  de = "Rotverschiebung (relativistischer Doppler)", en = "redshift (relativistic Doppler)",
  x = { sym = "v_r", unit = "km/s", de = "Radialgeschwindigkeit", en = "radial velocity" },
  y = { sym = "z", unit = "1", de = "Rotverschiebung", en = "redshift" },
  params = {},
  f = function(v) return R.z_of_v(v) end,
  formula = "z = \\sqrt{\\frac{1+v_r/c}{1-v_r/c}}-1", ref = "Einstein (1905)",
}
Mo.register{
  name = "lambert-beer", kind = "exact",
  de = "Lambert-Beer-Gesetz", en = "Beer-Lambert law",
  x = { sym = "d", unit = "cm", de = "Schichtdicke", en = "path length" },
  y = { sym = "I/I_0", unit = "1", de = "relative Intensität", en = "relative intensity" },
  params = { { "alpha", "1 1/cm", sym = "\\alpha", de = "Absorptionskoeffizient", en = "absorption coefficient" } },
  f = function(d, P) return exp(-P.alpha * d) end,
  formula = "I = I_0\\,e^{-\\alpha d} = I_0\\,e^{-\\tau}", ref = "Bouguer (1729), Lambert (1760), Beer (1852)",
}

-- Modell aus einem zusammengesetzten Spektrum (fuer \addastroplot{spectrum=...})
-- part: nil (gesamt), 'continuum', 'transmission' oder Nummer einer Komponente
function R.model(S, name, part, frame)
  local f = S.f
  local yunit = S.planck and "kW/(m^2 sr nm)" or "1"
  local ysym = S.planck and "B_\\lambda" or "I"
  if part == "continuum" then f = S.continuum
  elseif part == "transmission" then f = S.transmission; yunit = "1"; ysym = "T"
  elseif tonumber(part) then
    f = S.component(tonumber(part))
    if not f then return nil, "Komponente " .. part .. " gibt es nicht" end
  end
  return {
    name = name, kind = "exact", params = {}, pindex = {},
    de = "Spektrum " .. name, en = "spectrum " .. name,
    x = { sym = "\\lambda", unit = "nm", de = "Wellenlänge", en = "wavelength" },
    y = { sym = ysym, unit = yunit, de = "Intensität", en = "intensity" },
    f = (frame == "rest") and function(l) return f(l * (1 + S.z)) end or function(l) return f(l) end,
    label = tonumber(part) and S.comps[tonumber(part)].label or nil,
    spectrum = S,
  }
end

return R
