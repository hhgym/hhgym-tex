-- hhgym-cas-input.lua -- Optionen lesen und Ausdruecke zu Zahlen auswerten
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local K = require('hhgym-cas-input')
--   K.parse("a=1, b={x,y}, flag")   { map = { a = "1", b = "x,y", flag = true }, order = { { k =, v =, raw = }, .. } }
--   K.findeq(s)                     Stelle des ersten = auf oberster Ebene oder nil
--   K.mathenv("deg" | "rad", extra) Namen und Funktionen fuer Ausdruecke, Winkel in Grad oder Bogenmass
--   K.eval("sqrt(2)/2", env)        Zahl; sonst nil und Fehlertext (Vorgabe: K.degenv)
local K = {}
local S = require("hhgym-cas-text")
local trim = S.trim
local compile = require("hhgym-cas-reader").compile
local floor, ceil, sqrt, exp, log, pi = math.floor, math.ceil, math.sqrt, math.exp, math.log, math.pi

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
  for _, item in ipairs(S.splittop(str)) do
    item = trim(item)
    if item ~= "" then
      local eq = K.findeq(item)
      local k, v
      if eq then k = trim(item:sub(1, eq - 1)); v = S.stripbraces(item:sub(eq + 1))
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

-- Zahl oder Ausdruck auswerten: Zahl bzw. nil, Fehlertext
function K.eval(v, env)
  if type(v) == "number" then return v end
  if v == nil or v == true then return nil end
  v = S.stripbraces(tostring(v))
  if v == "" then return nil end
  local x = tonumber(v)
  if x then return x end
  local f, err = compile(v, "", env or K.degenv)
  if not f then return nil, "Ausdruck '" .. v .. "' nicht lesbar" end
  local ok, r = pcall(f)
  if ok and type(r) == "number" then return r end
  return nil, "Ausdruck '" .. v .. "' ergibt keine Zahl"
end

return K
