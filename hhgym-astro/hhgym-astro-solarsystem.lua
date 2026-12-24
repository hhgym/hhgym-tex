-- hhgym-astro-solarsystem.lua -- Rechenkern der Bibliothek solarsystem von hhgym-astro
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Wird von hhgymastrolibrarysolarsystem.code.tex ueber \hhgym@luacall aufgerufen (LuaLaTeX
-- direkt, pdfLaTeX ueber texlua mit Cache). Jede Funktion bekommt alle
-- Angaben als Argumente und liefert eine Zeile Text zurueck.
-- Die Astronomie (Zeit, Bahnelemente, Orte) steckt in hhgym-base-astro.
--
-- Szene sc = {center='sun', eq=true, az=0, el=90, unit=1, scale='linear', fn='r^0.4'}
local M = {}
local A = require("hhgym-base-astro")
local K = require("hhgym-base")
local sin, cos, sqrt, abs, floor = math.sin, math.cos, math.sqrt, math.abs, math.floor
local rad, deg = math.rad, math.deg
local concat = table.concat

local function f10(v)
  if abs(v) < 1e-14 then return "0" end
  return string.format("%.10f", v)
end
local function xy(X, Y) return string.format("(%.4f,%.4f)", X, Y) end

-- Projektion x, y, z (AE) -> X, Y (cm)
-- Abstandsfunktion: Winkelfunktionen in Grad wie in allen hhgym-Paketen (rad/deg rechnen um)
local fnenv = K.mathenv("deg", {
  sind = function(x) return sin(rad(x)) end, cosd = function(x) return cos(rad(x)) end })
local function projector(sc)
  local caz, saz = cos(rad(sc.az or 0)), sin(rad(sc.az or 0))
  local cel, sel = cos(rad(sc.el or 90)), sin(rad(sc.el or 90))
  local unit, scale = sc.unit or 1, sc.scale or "linear"
  local fn
  if scale == "function" then
    local f = load("return function(r) return " .. (sc.fn or "r") .. " end", "distance function", "t", fnenv)
    fn = f and f() or function(r) return r end
  end
  return function(x, y, z)
    local r = sqrt(x * x + y * y + z * z)
    local k = 0
    if r >= 1e-12 then
      if scale == "sqrt" then k = unit / sqrt(r)
      elseif scale == "log" then k = unit * math.log(1 + r) / math.log(2) / r
      elseif scale == "function" then k = unit * fn(r) / r
      else k = unit end
    end
    return k * (x * caz - y * saz), k * ((x * saz + y * caz) * sel + z * cel)
  end
end
local function center(sc, jd)
  if (sc.center or "sun") == "sun" then return 0, 0, 0 end
  return A.helio(sc.center, jd, sc.eq)
end

-- Julianisches Datum aus Datum und Uhrzeit (UT)
function M.jd(ds, ts) return string.format("%.8f", A.parsejd(ds, ts, 0)) end
-- Kalenderdatum
function M.date(jd, lang)
  local y, m, d = A.caldate(tonumber(jd))
  if lang == "en" then return string.format("%d-%02d-%02d", y, m, d) end
  return string.format("%d.%d.%d", d, m, y)
end
-- Praezession seit J2000 (Grad), 0 fuer equinox=J2000
function M.precession(jd, eq) return f10(eq and A.precession(tonumber(jd)) or 0) end

-- Ort eines Koerpers in der Szene -> "X,Y"
function M.place(key, jd, sc)
  jd = tonumber(jd)
  local x, y, z = A.helio(key, jd, sc.eq)
  local cx, cy, cz = center(sc, jd)
  local X, Y = projector(sc)(x - cx, y - cy, z - cz)
  return f10(X) .. "," .. f10(Y)
end
-- Punkt der Bahn beim Argument der Breite u (addom: u zaehlt vom Perihel) -> "X,Y"
function M.orbitpoint(key, jd, sc, u, addom)
  jd = tonumber(jd)
  local el = A.elements(key, jd, sc.eq)
  if addom then u = u + el.om end
  local x, y, z = A.orbitpos(el, u)
  local cx, cy, cz = center(sc, jd)
  local X, Y = projector(sc)(x - cx, y - cy, z - cz)
  return f10(X) .. "," .. f10(Y)
end
-- Bahnstueck u0..u1 (Grad) in n Schritten -> TikZ-Pfad
function M.orbit(key, jd, sc, u0, u1, n)
  jd = tonumber(jd)
  local el = A.elements(key, jd, sc.eq)
  local cx, cy, cz = center(sc, jd)
  local P = projector(sc)
  local t = {}
  for i = 0, n do
    local x, y, z = A.orbitpos(el, u0 + (u1 - u0) * i / n)
    t[#t + 1] = xy(P(x - cx, y - cy, z - cz))
  end
  return concat(t, " -- ")
end
-- Weg eines Koerpers relativ zum Zentrum -> TikZ-Pfad
function M.path(key, jda, step, n, sc)
  jda, step = tonumber(jda), tonumber(step)
  local P = projector(sc)
  local t = {}
  for i = 0, n do
    local jd = jda + i * step
    local x, y, z = A.helio(key, jd, sc.eq)
    local cx, cy, cz = center(sc, jd)
    t[#t + 1] = xy(P(x - cx, y - cy, z - cz))
  end
  return concat(t, " -- ")
end

-- geozentrisch: x, y, z, Abstand, Laenge, Breite
-- mit Lichtlaufzeit: der Koerper wird dort gesehen, wo er vor r/c war
local LT = 0.0057755183   -- Tage je AE
local function geo(key, jd, eq)
  local ex, ey, ez = A.helio("earth", jd, eq)
  local bx, by, bz, x, y, z
  local r = 0
  for _ = 1, 3 do
    bx, by, bz = A.helio(key, jd - r * LT, eq)
    x, y, z = bx - ex, by - ey, bz - ez
    r = sqrt(x * x + y * y + z * z)
  end
  local lon = deg(math.atan(y, x))
  if lon < 0 then lon = lon + 360 end
  return x, y, z, r, lon, deg(math.asin(z / r)), ex, ey, ez, bx, by, bz
end
-- geozentrische Laenge und Breite -> "lon,lat"
function M.geo(key, jd, eq)
  local _, _, _, _, lon, lat = geo(key, tonumber(jd), eq)
  return f10(lon) .. "," .. f10(lat)
end
-- geozentrischer Weg -> "lon,lat;lon,lat;..."
function M.skypath(key, jda, step, n, eq)
  jda, step = tonumber(jda), tonumber(step)
  local t = {}
  for i = 0, n do
    local _, _, _, _, lon, lat = geo(key, jda + i * step, eq)
    t[#t + 1] = string.format("%.6f,%.6f", lon, lat)
  end
  return concat(t, ";")
end

-- Art eines Koerpers: planet, dwarf, asteroid, comet
function M.kind(key)
  local b = A.bodydata(key)
  if b then return b.kind end
  return A.standish[key] and "planet" or "unknown"
end
-- Kometenschweif: Dreieck von Kopf weg von der Sonne, Laenge len/r (AE), Breite w (cm)
function M.tail(key, jd, sc, len, w)
  jd, len, w = tonumber(jd), tonumber(len) or 0.6, tonumber(w) or 0.12
  local x, y, z = A.helio(key, jd, sc.eq)
  local r = sqrt(x * x + y * y + z * z)
  local L = math.min(len / math.max(r, 0.05), 3 * r)
  if r > 5 then return "" end
  local cx, cy, cz = center(sc, jd)
  local P = projector(sc)
  local X0, Y0 = P(x - cx, y - cy, z - cz)
  local f = 1 + L / r
  local X1, Y1 = P(x * f - cx, y * f - cy, z * f - cz)
  local dx, dy = X1 - X0, Y1 - Y0
  local l = sqrt(dx * dx + dy * dy)
  if l < 1e-6 then return "" end
  local nx, ny = -dy / l * w / 2, dx / l * w / 2
  return xy(X0 + nx * 0.3, Y0 + ny * 0.3) .. " -- " .. xy(X1 + nx, Y1 + ny) .. " to[bend left=12] " ..
    xy(X1 - nx, Y1 - ny) .. " -- " .. xy(X0 - nx * 0.3, Y0 - ny * 0.3) .. " -- cycle"
end
-- eigene Elemente pruefen und vereinheitlichen
function M.bodyspec(name, spec)
  return name .. "|" .. (require("hhgym-astro").bodyspec(spec))
end

-- Zahlenwerte fuer \solarValue
function M.value(key, q, jd, eq)
  jd = tonumber(jd)
  local v
  if q == "longitude" or q == "latitude" or q == "distance" then
    local x, y, z = A.helio(key, jd, eq)
    local r = sqrt(x * x + y * y + z * z)
    if q == "distance" then v = r
    elseif q == "latitude" then v = r > 0 and deg(math.asin(z / r)) or 0
    else v = deg(math.atan(y, x)); if v < 0 then v = v + 360 end end
  elseif q == "x" or q == "y" or q == "z" then
    local x, y, z = A.helio(key, jd, eq)
    v = (q == "x" and x) or (q == "y" and y) or z
  elseif q == "geo longitude" or q == "geo latitude" or q == "geo distance" then
    local _, _, _, r, lon, lat = geo(key, jd, eq)
    v = (q == "geo distance" and r) or (q == "geo latitude" and lat) or lon
  elseif q == "elongation" then
    local x, y, z, r, _, _, ex, ey, ez = geo(key, jd, eq)
    local c = -(x * ex + y * ey + z * ez) / r / sqrt(ex * ex + ey * ey + ez * ez)
    v = deg(math.acos(math.max(-1, math.min(1, c))))
  elseif q == "phase" then
    local x, y, z, r, _, _, _, _, _, bx, by, bz = geo(key, jd, eq)
    v = (1 + (x * bx + y * by + z * bz) / r / sqrt(bx * bx + by * by + bz * bz)) / 2
  elseif q == "ra" or q == "dec" then
    local _, _, _, _, lon, lat = geo(key, jd, eq)
    local ra, dec = A.ecl2equ(lon, lat, eq and A.obliquity(jd) or A.obliquity(2451545))
    v = q == "ra" and ra / 15 or dec
  elseif q == "period" then
    v = A.elements(key, jd, eq).a ^ 1.5
  elseif q == "synodic" then
    local P1 = A.elements(key, jd, eq).a ^ 1.5
    local P0 = A.elements("earth", jd, eq).a ^ 1.5
    v = abs(1 / (1 / P0 - 1 / P1)) * 365.25
  elseif q == "eccentricity" then v = A.elements(key, jd, eq).e
  elseif q == "semimajor" then v = A.elements(key, jd, eq).a
  elseif q == "inclination" then v = A.elements(key, jd, eq).I
  elseif q == "node" then local el = A.elements(key, jd, eq); v = el.O + el.p
  elseif q == "perihelion" then local el = A.elements(key, jd, eq); v = el.w + el.p
  else
    return "nan"
  end
  return f10(v)
end

return M
