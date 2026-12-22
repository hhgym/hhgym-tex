-- hhgym-base.lua -- Grundfunktionen der tikz-hhgym-Pakete: Optionen, Zahlen, Ausgabe
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local K = require('hhgym-base')
--   K.trim(s), K.splittop(s, sep), K.stripbraces(s)
--   K.parse(s)              -> { map = {schluessel = wert|true}, order = {{k,v,raw}} }
--   K.mathenv('deg'|'rad')  -> Umgebung fuer Ausdruecke (Winkel in Grad oder Bogenmass)
--   K.eval(s, env)          -> Zahl oder nil, Fehlertext
--   K.bool(v, default), K.fmt(x, digits), K.warner(paket)
local K = {}

local floor, ceil, sqrt, exp, log = math.floor, math.ceil, math.sqrt, math.exp, math.log
local pi = math.pi

function K.trim(s) return (tostring(s):gsub("^%s+", ""):gsub("%s+$", "")) end
local trim = K.trim

-- an Trennzeichen der obersten Ebene trennen ({}, (), [] werden beachtet;
-- der TeX-Abstand \, trennt nicht)
function K.splittop(s, sep)
  sep = sep or ","
  s = s or ""
  local out, depth, cur = {}, 0, {}
  for i = 1, #s do
    local ch = s:sub(i, i)
    if ch == "{" or ch == "(" or ch == "[" then depth = depth + 1
    elseif ch == "}" or ch == ")" or ch == "]" then depth = depth - 1 end
    local thin = ch == "," and s:sub(i - 1, i - 1) == "\\" and s:sub(i - 2, i - 2) ~= "\\"
    if ch == sep and depth == 0 and not thin then
      out[#out + 1] = table.concat(cur); cur = {}
    else cur[#cur + 1] = ch end
  end
  out[#out + 1] = table.concat(cur)
  return out
end

-- aeussere, zusammengehoerende Klammern {..} entfernen
function K.stripbraces(s)
  s = trim(s or "")
  while s:sub(1, 1) == "{" and s:sub(-1) == "}" do
    local depth, ok = 0, true
    for i = 1, #s do
      local ch = s:sub(i, i)
      if ch == "{" then depth = depth + 1 elseif ch == "}" then depth = depth - 1 end
      if depth == 0 and i < #s then ok = false; break end
    end
    if not ok then break end
    s = trim(s:sub(2, -2))
  end
  return s
end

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
local function sinh(x) return (exp(x) - exp(-x)) / 2 end
local function cosh(x) return (exp(x) + exp(-x)) / 2 end
local function tanh(x) local a, b = exp(x), exp(-x) return (a - b) / (a + b) end
local function sign(x) return x > 0 and 1 or (x < 0 and -1 or 0) end
local function clamp1(x) if x > 1 then return 1 elseif x < -1 then return -1 end return x end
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

-- Zahl oder Ausdruck auswerten: Zahl bzw. nil, Fehlertext
function K.eval(v, env)
  if type(v) == "number" then return v end
  if v == nil or v == true then return nil end
  v = K.stripbraces(tostring(v))
  if v == "" then return nil end
  local x = tonumber(v)
  if x then return x end
  local f, err = load("return " .. v, "Ausdruck", "t", env or K.degenv)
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

-- feste Nachkommastellen, Nullen am Ende weg, nie "-0", nan -> 0
function K.fmt(x, digits)
  if x ~= x then x = 0 end
  local s = string.format("%." .. (digits or 4) .. "f", x)
  if s:find("%.") then s = s:gsub("0+$", ""):gsub("%.$", "") end
  if s == "-0" then s = "0" end
  return s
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
