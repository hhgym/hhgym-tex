-- hhgym-base.lua -- Grundfunktionen der hhgym-tex-Pakete: Optionen, Zahlen, Ausgabe
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local K = require('hhgym-base')
--   K.trim(s), K.splittop(s, sep), K.stripbraces(s)
--   K.parse(s)              -> { map = {schluessel = wert|true}, order = {{k,v,raw}} }
--   K.mathenv('deg'|'rad')  -> Umgebung fuer Ausdruecke (Winkel in Grad oder Bogenmass)
--   K.eval(s, env)          -> Zahl oder nil, Fehlertext
--   K.compile(s, "x, y", env) -> Funktion f(x, y) oder nil, Fehlertext; Schreibweise siehe hhgym-cas-reader
--   K.bool(v, default), K.fmt(x, digits), K.warner(paket)
--   K.text(v, default)      -> Text ohne Klammern; Vorgabe, wenn v fehlt oder nur ein Schalter ist
--   K.items(s, sep)         -> Teile zwischen den Zeichen sep (Vorgabe ";"), ohne leere
--   K.groups(v)             -> Inhalte der Gruppen {a}{b}
--   K.join(...)             -> Optionen mit Komma verbinden, leere und nil weglassen
--   K.concat(...)           -> Listen aneinanderhaengen;  K.strings(L) -> Liste aus Texten
--   K.multiples(a, b, st)   -> Vielfache von st in [a, b] (hoechstens 400)
local K = {}

local floor, ceil, sqrt, exp, log = math.floor, math.ceil, math.sqrt, math.exp, math.log
local pi = math.pi

-- Text und Zahlausgabe wie im Rechenpaket hhgym-cas
local S = require("hhgym-cas-text")
K.trim, K.splittop, K.stripbraces, K.fmt = S.trim, S.splittop, S.stripbraces, S.fmt
local trim = K.trim

-- Position des ersten '=' auf oberster Ebene (oder nil)
function K.findeq(item)
  local depth = 0
  for i = 1, #item do
    local ch = item:sub(i, i)
    if ch == "{" or ch == "(" or ch == "[" then depth = depth + 1
    elseif ch == "}" or ch == ")" or ch == "]" then depth = depth - 1
    elseif ch == "=" and depth == 0 then return i end
  end
  return nil
end

-- "a=1, b={x,y}, flag" -> map (letzter Wert gilt; Schalter = true) und order
function K.parse(str)
  local O = { map = {}, order = {} }
  if not str then return O end
  for _, item in ipairs(K.splittop(str)) do
    item = trim(item)
    if item ~= "" then
      local eq = K.findeq(item)
      local k, v
      if eq then k = trim(item:sub(1, eq - 1)); v = K.stripbraces(item:sub(eq + 1))
      else k = item; v = nil end
      k = k:gsub("%s+", " ")
      O.map[k] = v == nil and true or v
      O.order[#O.order + 1] = { k = k, v = v, raw = item }
    end
  end
  return O
end

-- Umgebungen fuer Ausdruecke wie '360/7' oder 'sqrt(2)/2'
local R = require("hhgym-cas-real")
local sinh, cosh, tanh, sign, clamp1 = R.sinh, R.cosh, R.tanh, R.sign, R.clamp
function K.mathenv(unit, extra)
  local env = {
    sqrt = sqrt, abs = math.abs, exp = exp, ln = log, log = log,
    pi = pi, e = exp(1), phi = (1 + sqrt(5)) / 2,
    floor = floor, ceil = ceil, min = math.min, max = math.max, mod = math.fmod,
    rad = math.rad, deg = math.deg, round = function(x) return floor(x + 0.5) end,
    pow = function(a, b) return a ^ b end, sign = sign,
    sinh = sinh, cosh = cosh, tanh = tanh, random = math.random,
  }
  if unit == "rad" then
    env.sin, env.cos, env.tan = math.sin, math.cos, math.tan
    env.asin, env.acos = math.asin, math.acos
    env.atan = function(y, x) return x and math.atan(y, x) or math.atan(y) end
    env.atan2 = function(y, x) return math.atan(y, x) end
  else
    local r, d = pi / 180, 180 / pi
    env.sin = function(x) return math.sin(x * r) end
    env.cos = function(x) return math.cos(x * r) end
    env.tan = function(x) return math.tan(x * r) end
    env.asin = function(x) return math.asin(clamp1(x)) * d end
    env.acos = function(x) return math.acos(clamp1(x)) * d end
    env.atan = function(y, x) return (x and math.atan(y, x) or math.atan(y)) * d end
    env.atan2 = function(y, x) return math.atan(y, x) * d end
  end
  for k, v in pairs(extra or {}) do env[k] = v end
  return env
end
K.degenv = K.mathenv("deg")
K.radenv = K.mathenv("rad")

K.compile = require("hhgym-cas-reader").compile
-- Zahl oder Ausdruck auswerten: Zahl bzw. nil, Fehlertext
function K.eval(v, env)
  if type(v) == "number" then return v end
  if v == nil or v == true then return nil end
  v = K.stripbraces(tostring(v))
  if v == "" then return nil end
  local x = tonumber(v)
  if x then return x end
  local f, err = K.compile(v, "", env or K.degenv)
  if not f then return nil, "Ausdruck '" .. v .. "' nicht lesbar" end
  local ok, r = pcall(f)
  if ok and type(r) == "number" then return r end
  return nil, "Ausdruck '" .. v .. "' ergibt keine Zahl"
end

function K.bool(v, default)
  if v == nil then return default end
  if v == true or v == false then return v end
  local s = trim(tostring(v)):lower()
  if s == "false" or s == "none" or s == "no" or s == "0" or s == "off" then return false end
  return true
end

-- Hilfen fuer Texte und Listen
function K.text(v, default)
  if v == nil or v == true then return default end
  return trim(K.stripbraces(tostring(v)))
end
function K.items(s, sep)
  local L = {}
  for x in tostring(s or ""):gmatch("[^" .. (sep or ";") .. "]+") do
    x = trim(x)
    if x ~= "" then L[#L + 1] = x end
  end
  return L
end
function K.groups(v)
  local L = {}
  if type(v) == "string" then for g in v:gmatch("%b{}") do L[#L + 1] = trim(g:sub(2, -2)) end end
  return L
end
function K.join(...)
  local t = {}
  for i = 1, select("#", ...) do
    local s = select(i, ...)
    if s and s ~= "" then t[#t + 1] = s end
  end
  return table.concat(t, ",")
end
function K.concat(...)
  local r = {}
  for _, L in ipairs { ... } do for _, x in ipairs(L) do r[#r + 1] = x end end
  return r
end
function K.strings(L) local t = {} for i, x in ipairs(L) do t[i] = tostring(x) end return t end
function K.multiples(a, b, st)
  local L = {}
  if st and st > 0 and (b - a) / st < 400 then
    for i = ceil(a / st - 1e-9), floor(b / st + 1e-9) do L[#L + 1] = i * st end
  end
  return L
end

-- Warnungen ins Log (unter texlua auf stderr); label Vorgabe "Warnung"
function K.warner(pkg, label)
  local head = pkg .. " " .. (label or "Warnung") .. ": "
  return function(msg)
    if texio and texio.write_nl then
      texio.write_nl("term and log", head .. msg)
    else
      io.stderr:write(head .. msg .. "\n")
    end
  end
end

-- Kopfzeile jeder Ergebnisdatei (siehe hhgym-base.sty)
function K.cachehead(hash) return "\\hhgymcachedhash{" .. (hash or "") .. "}%" end

return K
