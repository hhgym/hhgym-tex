-- hhgym-base-units.lua -- Konstanten, Einheiten und Referenzobjekte der hhgym-tex-Pakete
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local U = require('hhgym-base-units')
--   U.const[name]            -> { value (SI), unit, sym, de, en, src }
--   U.parse(unitstring)      -> { f = Faktor nach SI, d = {L,M,T,K,I}, tex = siunitx-Text } | nil, Fehler
--   U.convert(x, from, to)   -> Zahl | nil, Fehler (prueft die Dimension)
--   U.quantity("1.2 Msun", defaultunit) -> Wert in SI, Einheitentabelle
--   U.need(s, defaultunit, want) -> Wert in SI, sonst error(Text)
--   U.same(d1, d2), U.dimname(d)
--   U.ref[name]              -> Referenzobjekt (Sonne, Erde, Mond, Jupiter)
--   U.texunit(s)             -> siunitx-Text der Einheit (fuer \unit{...})
-- Quellen: CODATA 2018 (exakte SI-Definitionen 2019), IAU 2015 Resolution B3
-- (nominelle Sonnen- und Planetenwerte), IAU 2012 B2 (Astronomische Einheit).
local U = {}

local pi = math.pi

-----------------------------------------------------------------------------
-- Konstanten (SI)
-----------------------------------------------------------------------------
local c      = 299792458
local h      = 6.62607015e-34
local kB     = 1.380649e-23
local e      = 1.602176634e-19
local NA     = 6.02214076e23
local G      = 6.67430e-11
local au     = 149597870700
local GMsun  = 1.3271244e20
local GMearth = 3.986004e14
local GMjup  = 1.2668653e17
local yr     = 365.25 * 86400        -- julianisches Jahr
local pc     = 648000 / pi * au
local ly     = c * yr
local sigma  = 2 * pi ^ 5 * kB ^ 4 / (15 * h ^ 3 * c ^ 2)

local const = {
  c       = { c, "m/s", "c", "Lichtgeschwindigkeit", "speed of light", "SI (exakt)" },
  G       = { G, "m^3/(kg s^2)", "G", "Gravitationskonstante", "gravitational constant", "CODATA 2018" },
  h       = { h, "J s", "h", "Planck-Konstante", "Planck constant", "SI (exakt)" },
  hbar    = { h / (2 * pi), "J s", "\\hbar", "reduzierte Planck-Konstante", "reduced Planck constant", "SI (exakt)" },
  kB      = { kB, "J/K", "k_\\mathrm{B}", "Boltzmann-Konstante", "Boltzmann constant", "SI (exakt)" },
  e       = { e, "C", "e", "Elementarladung", "elementary charge", "SI (exakt)" },
  NA      = { NA, "1/mol", "N_\\mathrm{A}", "Avogadro-Konstante", "Avogadro constant", "SI (exakt)" },
  sigma   = { sigma, "W/(m^2 K^4)", "\\sigma", "Stefan-Boltzmann-Konstante", "Stefan-Boltzmann constant", "aus $h$, $c$, $k_\\mathrm{B}$" },
  wien    = { 2.897771955e-3, "m K", "b", "Wiensche Verschiebungskonstante", "Wien displacement constant", "CODATA 2018" },
  me      = { 9.1093837015e-31, "kg", "m_\\mathrm{e}", "Elektronenmasse", "electron mass", "CODATA 2018" },
  mp      = { 1.67262192369e-27, "kg", "m_\\mathrm{p}", "Protonenmasse", "proton mass", "CODATA 2018" },
  mn      = { 1.67492749804e-27, "kg", "m_\\mathrm{n}", "Neutronenmasse", "neutron mass", "CODATA 2018" },
  u       = { 1.66053906660e-27, "kg", "u", "atomare Masseneinheit", "atomic mass unit", "CODATA 2018" },
  eps0    = { 8.8541878128e-12, "C^2/(N m^2)", "\\varepsilon_0", "elektrische Feldkonstante", "vacuum permittivity", "CODATA 2018" },
  mu0     = { 1.25663706212e-6, "N/A^2", "\\mu_0", "magnetische Feldkonstante", "vacuum permeability", "CODATA 2018" },
  arad    = { 4 * sigma / c, "J/(m^3 K^4)", "a", "Strahlungskonstante", "radiation constant", "$4\\sigma/c$" },
  Rgas    = { NA * kB, "J/(mol K)", "R", "universelle Gaskonstante", "molar gas constant", "SI (exakt)" },
  au      = { au, "m", "\\mathrm{AE}", "Astronomische Einheit", "astronomical unit", "IAU 2012 B2 (exakt)" },
  pc      = { pc, "m", "\\mathrm{pc}", "Parsec", "parsec", "IAU 2015 B2 (exakt)" },
  ly      = { ly, "m", "\\mathrm{Lj}", "Lichtjahr", "light-year", "c mal julianisches Jahr" },
  yr      = { yr, "s", "\\mathrm{a}", "julianisches Jahr", "Julian year", "IAU" },
  GMsun   = { GMsun, "m^3/s^2", "GM_\\odot", "nominelle Gravitationskonstante der Sonne", "nominal solar mass parameter", "IAU 2015 B3" },
  Msun    = { GMsun / G, "kg", "M_\\odot", "Sonnenmasse", "solar mass", "$GM_\\odot/G$ (IAU 2015 B3, CODATA 2018)" },
  Rsun    = { 6.957e8, "m", "R_\\odot", "Sonnenradius (nominell)", "nominal solar radius", "IAU 2015 B3" },
  Lsun    = { 3.828e26, "W", "L_\\odot", "Sonnenleuchtkraft (nominell)", "nominal solar luminosity", "IAU 2015 B3" },
  Tsun    = { 5772, "K", "T_{\\mathrm{eff},\\odot}", "effektive Sonnentemperatur (nominell)", "nominal solar effective temperature", "IAU 2015 B3" },
  Ssun    = { 1361, "W/m^2", "S_\\odot", "Solarkonstante (nominell)", "nominal total solar irradiance", "IAU 2015 B3" },
  GMearth = { GMearth, "m^3/s^2", "GM_\\oplus", "nominelle Gravitationskonstante der Erde", "nominal Earth mass parameter", "IAU 2015 B3" },
  Mearth  = { GMearth / G, "kg", "M_\\oplus", "Erdmasse", "Earth mass", "$GM_\\oplus/G$" },
  Rearth  = { 6.3781e6, "m", "R_\\oplus", "Erdradius (Äquator, nominell)", "nominal equatorial Earth radius", "IAU 2015 B3" },
  GMjup   = { GMjup, "m^3/s^2", "GM_\\mathrm{J}", "nominelle Gravitationskonstante Jupiters", "nominal Jupiter mass parameter", "IAU 2015 B3" },
  Mjup    = { GMjup / G, "kg", "M_\\mathrm{J}", "Jupitermasse", "Jupiter mass", "$GM_\\mathrm{J}/G$" },
  Rjup    = { 7.1492e7, "m", "R_\\mathrm{J}", "Jupiterradius (Äquator, nominell)", "nominal equatorial Jupiter radius", "IAU 2015 B3" },
  Mmoon   = { 7.342e22, "kg", "M_\\mathrm{Mond}", "Mondmasse", "Moon mass", "IERS/JPL" },
  Rmoon   = { 1.7374e6, "m", "R_\\mathrm{Mond}", "Mondradius", "Moon radius", "IAU WGCCRE" },
  Tcmb    = { 2.7255, "K", "T_0", "Temperatur der Hintergrundstrahlung heute", "present CMB temperature", "Fixsen 2009" },
}
U.const = {}
for k, v in pairs(const) do
  U.const[k] = { value = v[1], unit = v[2], sym = v[3], de = v[4], en = v[5], src = v[6] }
end

-----------------------------------------------------------------------------
-- Einheiten: Faktor nach SI, Dimension {L, M, T, K, I}, siunitx-Makro
-----------------------------------------------------------------------------
-- p = Vorsilben erlaubt
local units = {}
local function def(names, f, d, tex, p)
  for _, n in ipairs(names) do units[n] = { f = f, d = d, tex = tex, p = p } end
end
local L, M, T, K, I = { 1, 0, 0, 0, 0 }, { 0, 1, 0, 0, 0 }, { 0, 0, 1, 0, 0 }, { 0, 0, 0, 1, 0 }, { 0, 0, 0, 0, 1 }
local ONE = { 0, 0, 0, 0, 0 }
local function D(l, m, t, k, i) return { l or 0, m or 0, t or 0, k or 0, i or 0 } end
-- Laenge
def({ "m" }, 1, L, "\\metre", true)
def({ "au", "AU", "AE" }, au, L, "\\hhau")
def({ "pc" }, pc, L, "\\hhpc", true)
def({ "ly", "Lj" }, ly, L, "\\hhly")
def({ "AA", "Angstrom", "\u{00C5}" }, 1e-10, L, "\\hhangstrom")
def({ "Rsun", "Rs" }, U.const.Rsun.value, L, "\\hhRsun")
def({ "Rearth", "Re" }, U.const.Rearth.value, L, "\\hhRearth")
def({ "Rjup", "RJ" }, U.const.Rjup.value, L, "\\hhRjup")
def({ "Rmoon" }, U.const.Rmoon.value, L, "\\hhRmoon")
-- Masse
def({ "g" }, 1e-3, M, "\\gram", true)
def({ "t" }, 1e3, M, "\\tonne")
def({ "Msun", "Ms" }, U.const.Msun.value, M, "\\hhMsun")
def({ "Mearth", "Me" }, U.const.Mearth.value, M, "\\hhMearth")
def({ "Mjup", "MJ" }, U.const.Mjup.value, M, "\\hhMjup")
def({ "Mmoon" }, U.const.Mmoon.value, M, "\\hhMmoon")
def({ "Da" }, U.const.u.value, M, "\\dalton")
-- Zeit
def({ "s" }, 1, T, "\\second", true)
def({ "min" }, 60, T, "\\minute")
def({ "h" }, 3600, T, "\\hour")
def({ "d" }, 86400, T, "\\day")
def({ "yr", "a" }, yr, T, "\\hhyr", true)
-- Temperatur, Strom, Stoffmenge (mol als Anzahl gezaehlt: 1 mol = N_A Teilchen)
def({ "K" }, 1, K, "\\kelvin", true)
def({ "A" }, 1, I, "\\ampere", true)
def({ "mol" }, NA, ONE, "\\mole")
-- abgeleitete SI-Einheiten
def({ "Hz" }, 1, D(0, 0, -1), "\\hertz", true)
def({ "N" }, 1, D(1, 1, -2), "\\newton", true)
def({ "Pa" }, 1, D(-1, 1, -2), "\\pascal", true)
def({ "J" }, 1, D(2, 1, -2), "\\joule", true)
def({ "W" }, 1, D(2, 1, -3), "\\watt", true)
def({ "C" }, 1, D(0, 0, 1, 0, 1), "\\coulomb", true)
def({ "V" }, 1, D(2, 1, -3, 0, -1), "\\volt", true)
def({ "T" }, 1, D(0, 1, -2, 0, -1), "\\tesla", true)
def({ "eV" }, e, D(2, 1, -2), "\\electronvolt", true)
-- cgs und astronomische Einheiten
def({ "erg" }, 1e-7, D(2, 1, -2), "\\hherg")
def({ "G", "gauss", "Gs" }, 1e-4, D(0, 1, -2, 0, -1), "\\hhgauss", true)
def({ "Jy" }, 1e-26, D(0, 1, -2), "\\hhjansky", true)
def({ "Lsun", "Ls" }, U.const.Lsun.value, D(2, 1, -3), "\\hhLsun")
def({ "c" }, c, D(1, 0, -1), "\\hhc")
-- Winkel (dimensionslos)
def({ "rad" }, 1, ONE, "\\radian", true)
def({ "deg", "\u{00B0}" }, pi / 180, ONE, "\\degree")
def({ "arcmin" }, pi / 10800, ONE, "\\arcminute")
def({ "arcsec" }, pi / 648000, ONE, "\\arcsecond")
def({ "mas" }, pi / 648000e3, ONE, "\\milli\\arcsecond")
def({ "sr" }, 1, ONE, "\\steradian")
-- dimensionslos
def({ "1", "" }, 1, ONE, "")
def({ "%" }, 0.01, ONE, "\\percent")
U.units = units

local prefixes = {
  { "da", 1e1, "\\deca" }, { "Y", 1e24, "\\yotta" }, { "Z", 1e21, "\\zetta" },
  { "E", 1e18, "\\exa" }, { "P", 1e15, "\\peta" }, { "T", 1e12, "\\tera" },
  { "G", 1e9, "\\giga" }, { "M", 1e6, "\\mega" }, { "k", 1e3, "\\kilo" },
  { "h", 1e2, "\\hecto" }, { "d", 1e-1, "\\deci" }, { "c", 1e-2, "\\centi" },
  { "m", 1e-3, "\\milli" }, { "u", 1e-6, "\\micro" }, { "\u{00B5}", 1e-6, "\\micro" },
  { "\u{03BC}", 1e-6, "\\micro" }, { "n", 1e-9, "\\nano" }, { "p", 1e-12, "\\pico" },
  { "f", 1e-15, "\\femto" }, { "a", 1e-18, "\\atto" }, { "z", 1e-21, "\\zepto" },
  { "y", 1e-24, "\\yocto" },
}

-- ein Einheitensymbol (ohne Potenz) -> f, d, tex
local function lookup(sym)
  local u = units[sym]
  if u then return u.f, u.d, u.tex end
  for _, p in ipairs(prefixes) do
    local pre = p[1]
    if sym:sub(1, #pre) == pre then
      local base = units[sym:sub(#pre + 1)]
      if base and base.p then return p[2] * base.f, base.d, p[3] .. base.tex end
    end
  end
  return nil
end

local function dpow(d, n) local r = {} for i = 1, 5 do r[i] = d[i] * n end return r end
local function dmul(a, b) local r = {} for i = 1, 5 do r[i] = a[i] + b[i] end return r end
function U.same(a, b)
  for i = 1, 5 do if math.abs(a[i] - b[i]) > 1e-12 then return false end end
  return true
end
local dimnames = { "m", "kg", "s", "K", "A" }
function U.dimname(d)
  local t = {}
  for i = 1, 5 do
    if d[i] ~= 0 then t[#t + 1] = dimnames[i] .. (d[i] ~= 1 and "^" .. d[i] or "") end
  end
  return #t > 0 and table.concat(t, " ") or "1"
end

-- Zerlegung: Faktoren getrennt durch Leerzeichen, '*', '.', '/'; Klammern;
-- Potenzen mit ^ (auch ^-1, ^(1/2)); ein '/' wirkt auf den folgenden Faktor
-- bzw. die folgende Klammer, "/" mehrfach: a/b/c = a b^-1 c^-1.
local function tokenize(s)
  local toks, i = {}, 1
  while i <= #s do
    local ch = s:sub(i, i)
    if ch:match("%s") or ch == "*" or ch == "\u{00B7}" then
      i = i + 1
    elseif ch == "." then
      toks[#toks + 1] = { t = "mul" }; i = i + 1
    elseif ch == "/" then
      toks[#toks + 1] = { t = "div" }; i = i + 1
    elseif ch == "(" then toks[#toks + 1] = { t = "(" }; i = i + 1
    elseif ch == ")" then toks[#toks + 1] = { t = ")" }; i = i + 1
    elseif ch == "^" then
      local rest = s:sub(i + 1)
      local num = rest:match("^%(([^)]*)%)")
      local len
      if num then len = #num + 2 else num = rest:match("^[+-]?%d+%.?%d*"); len = num and #num or 0 end
      if not num then return nil, "Potenz nach '^' fehlt" end
      local val
      if num:find("/") then
        local a, b = num:match("^%s*([+-]?%d+)%s*/%s*(%d+)%s*$")
        if not a then return nil, "Potenz '" .. num .. "' nicht lesbar" end
        val = tonumber(a) / tonumber(b)
      else val = tonumber(num) end
      if not val then return nil, "Potenz '" .. num .. "' nicht lesbar" end
      toks[#toks + 1] = { t = "pow", v = val }
      i = i + 1 + len
    else
      -- Symbol: alles bis zum naechsten Trennzeichen
      local j = i
      while j <= #s do
        local cj = s:sub(j, j)
        if cj:match("[%s%*%./%(%)%^]") then break end
        j = j + 1
      end
      -- mehrbytige Zeichen (·) als Trenner erkennen
      local sym = s:sub(i, j - 1)
      local a, b = sym:find("\u{00B7}", 1, true)
      if a then sym = sym:sub(1, a - 1); j = i + a - 1 end
      if sym == "" then j = j + 2 else toks[#toks + 1] = { t = "sym", v = sym } end
      i = j
    end
  end
  return toks
end

-- Rueckgabe: Liste von Faktoren { f, d, tex, n } (n = Exponent)
local function parsefactors(toks, pos, depth)
  local out = {}
  local sign = 1
  while pos <= #toks do
    local tk = toks[pos]
    if tk.t == ")" then
      if depth == 0 then return nil, "')' ohne '('" end
      return out, pos + 1
    elseif tk.t == "mul" then pos = pos + 1
    elseif tk.t == "div" then sign = -1; pos = pos + 1
    elseif tk.t == "(" or tk.t == "sym" then
      local group
      if tk.t == "(" then
        local g, np = parsefactors(toks, pos + 1, depth + 1)
        if not g then return nil, np end
        group, pos = g, np
      else
        local f, d, tex = lookup(tk.v)
        if not f and tonumber(tk.v) then
          -- reiner Zahlfaktor, z. B. "1000 km/s" oder "1e3 km/s"
          f, d, tex = tonumber(tk.v), { 0, 0, 0, 0, 0 }, "\\hhnum{" .. tk.v .. "}"
        end
        if not f then return nil, "unbekannte Einheit '" .. tk.v .. "'" end
        group = { { f = f, d = d, tex = tex, n = 1 } }
        pos = pos + 1
      end
      local p = 1
      if toks[pos] and toks[pos].t == "pow" then p = toks[pos].v; pos = pos + 1 end
      for _, fct in ipairs(group) do
        out[#out + 1] = { f = fct.f, d = fct.d, tex = fct.tex, n = fct.n * p * sign }
      end
      sign = 1
    else
      return nil, "Potenz ohne Einheit"
    end
  end
  if depth > 0 then return nil, "')' fehlt" end
  return out, pos
end

local function powtex(n)
  if n == 1 then return "" end
  if n == 2 then return "\\squared" end
  if n == 3 then return "\\cubed" end
  local s = (n == math.floor(n)) and string.format("%d", n) or string.format("%.4g", n)
  return "\\tothe{" .. s .. "}"
end

local cache = {}
function U.parse(s)
  s = tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if cache[s] then return cache[s] end
  if s == "" or s == "1" then
    local r = { f = 1, d = { 0, 0, 0, 0, 0 }, tex = "", src = s }
    cache[s] = r
    return r
  end
  local toks, err = tokenize(s)
  if not toks then return nil, err end
  local fs, err2 = parsefactors(toks, 1, 0)
  if not fs then return nil, err2 end
  local f, d = 1, { 0, 0, 0, 0, 0 }
  local num, den = {}, {}
  for _, x in ipairs(fs) do
    f = f * x.f ^ x.n
    d = dmul(d, dpow(x.d, x.n))
    if x.tex ~= "" then
      if x.n > 0 then num[#num + 1] = x.tex .. powtex(x.n)
      else den[#den + 1] = "\\per" .. x.tex .. powtex(-x.n) end
    end
  end
  local r = { f = f, d = d, tex = table.concat(num) .. table.concat(den), src = s }
  cache[s] = r
  return r
end

function U.texunit(s)
  local u = U.parse(s)
  return u and u.tex or ""
end

-- Umrechnung mit Dimensionspruefung
function U.convert(x, from, to)
  local a, ea = U.parse(from)
  if not a then return nil, ea end
  local b, eb = U.parse(to)
  if not b then return nil, eb end
  if not U.same(a.d, b.d) then
    return nil, "Einheiten '" .. from .. "' (" .. U.dimname(a.d) .. ") und '" .. to ..
      "' (" .. U.dimname(b.d) .. ") passen nicht zusammen"
  end
  return x * a.f / b.f
end

-- "1.2 Msun", "5772", "1.5e11 m", "3*10^8 m/s" -> Wert (SI), Einheit
-- default: Einheit, wenn keine angegeben ist; want: erwartete Dimension (Einheit)
function U.quantity(s, default, want)
  s = tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if s == "" then return nil, "Wert fehlt" end
  -- Zahl am Anfang (mit Exponent), danach optional die Einheit
  local num, rest = s:match("^([+-]?%d*%.?%d+[eE][+-]?%d+)(.*)$")
  if not num then num, rest = s:match("^([+-]?%d*%.?%d+)(.*)$") end
  if not num then num, rest = s:match("^([+-]?%d+%.)(.*)$") end
  local x
  if num then x = tonumber(num) end
  if not x then
    -- Ausdruck in Klammern: (2/3) Msun
    local ex, r2 = s:match("^(%b())(.*)$")
    if ex then
      local f = require("hhgym-cas-reader").compile(ex, "", math)
      local ok, v = pcall(f or function() end)
      if ok and type(v) == "number" then x, rest = v, r2 end
    end
  end
  if not x then return nil, "Zahl in '" .. s .. "' nicht lesbar" end
  rest = rest:gsub("^%s+", "")
  local unit = rest ~= "" and rest or (default or "")
  local u, err = U.parse(unit)
  if not u then return nil, err end
  if want then
    local w = U.parse(want)
    if w and not U.same(u.d, w.d) then
      return nil, "'" .. s .. "' hat die falsche Einheit (erwartet wie " .. want .. ")"
    end
  end
  return x * u.f, u
end

-----------------------------------------------------------------------------
-- Referenzobjekte (Werte in SI)
-----------------------------------------------------------------------------
-- wie U.quantity, bricht aber mit dem Fehlertext ab
function U.need(s, default, want)
  local x, e = U.quantity(tostring(s), default, want)
  if not x then error(e, 0) end
  return x
end

U.ref = {
  Sun = { type = "star", de = "Sonne", en = "Sun", sym = "\\odot",
    mass = U.const.Msun.value, radius = U.const.Rsun.value,
    luminosity = U.const.Lsun.value, temperature = U.const.Tsun.value },
  Earth = { type = "planet", de = "Erde", en = "Earth", sym = "\\oplus",
    mass = U.const.Mearth.value, radius = U.const.Rearth.value,
    semimajor = au, period = 365.256363004 * 86400, eccentricity = 0.0167 },
  Moon = { type = "moon", de = "Mond", en = "Moon", sym = "\\mathrm{Mond}",
    mass = U.const.Mmoon.value, radius = U.const.Rmoon.value,
    semimajor = 3.844e8, period = 27.321661 * 86400, eccentricity = 0.0549 },
  Jupiter = { type = "planet", de = "Jupiter", en = "Jupiter", sym = "\\mathrm{J}",
    mass = U.const.Mjup.value, radius = U.const.Rjup.value,
    semimajor = 5.2038 * au, period = 4332.59 * 86400, eccentricity = 0.0489 },
}
U.ref.Sonne, U.ref.Erde, U.ref.Mond = U.ref.Sun, U.ref.Earth, U.ref.Moon

return U
