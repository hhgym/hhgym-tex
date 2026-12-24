-- hhgym-base-rational.lua -- Bruchrechnung mit exakten Bruechen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local Q = require('hhgym-base-rational')
--   Q.new(3, 6)             1/2; gekuerzt, Nenner positiv
--   Q.parse("2/4")          1/2, "fraction", {2, 4}   (Schreibweise und ungekuerzte Form)
--   Q.parse("12.5\\%")      1/8, "percent"; auch "0.125" ("decimal"), "7" ("integer"),
--                           \frac{1}{2}, Terme wie "1-0.2" und "2/3*0.5"; sonst nil
--   + - * / == < <= und das Vorzeichen; mit Zahlen mischbar
--   Q.value(a)              Gleitkommazahl;  Q.exact(a) -> true|false
-- Werden Zaehler oder Nenner zu gross fuer ganze 64-Bit-Zahlen, rechnet das Modul mit
-- Gleitkommazahlen weiter (a.x gesetzt, n und d fehlen).
local Q = {}
local K = require("hhgym-base")
local abs, floor = math.abs, math.floor
local mt = {}
mt.__index = mt
local limit = 4e18

local function gcd(a, b)
  a, b = abs(a), abs(b)
  while b ~= 0 do a, b = b, a % b end
  return a
end
Q.gcd = gcd
local function float(x) return setmetatable({ x = x }, mt) end
function Q.new(n, d)
  d = d or 1
  if d == 0 then return nil end
  if math.type(n) ~= "integer" then n = math.tointeger(n) end
  if math.type(d) ~= "integer" then d = math.tointeger(d) end
  local g = gcd(n, d)
  if d < 0 then g = -g end
  if g == 0 then g = 1 end
  return setmetatable({ n = n // g, d = d // g }, mt)
end
function Q.float(x) return float(x) end
local function value(a)
  if type(a) == "number" then return a end
  return a.x or a.n / a.d
end
Q.value = value
function Q.exact(a) return a.x == nil end
local function lift(a)
  if type(a) ~= "number" then return a end
  local i = math.tointeger(a)
  return i and Q.new(i, 1) or float(a)
end
Q.lift = lift
-- n1*f1 + n2*f2 ueber d als Bruch, wenn alles in ganze Zahlen passt
local function safe(...)
  for _, x in ipairs { ... } do if abs(x) > limit then return false end end
  return true
end
function mt.__add(a, b)
  a, b = lift(a), lift(b)
  if a.x or b.x then return float(value(a) + value(b)) end
  local g = gcd(a.d, b.d)
  local u, v = b.d // g, a.d // g
  if not safe(a.n * 1.0 * u, b.n * 1.0 * v, a.n * 1.0 * u + b.n * 1.0 * v, a.d * 1.0 * u) then
    return float(value(a) + value(b))
  end
  return Q.new(a.n * u + b.n * v, a.d * u)
end
function mt.__unm(a) return a.x and float(-a.x) or setmetatable({ n = -a.n, d = a.d }, mt) end
function mt.__sub(a, b) return lift(a) + (-lift(b)) end
function mt.__mul(a, b)
  a, b = lift(a), lift(b)
  if a.x or b.x then return float(value(a) * value(b)) end
  local g, h = gcd(a.n, b.d), gcd(b.n, a.d)
  if g == 0 then g = 1 end
  if h == 0 then h = 1 end
  local n1, d2, n2, d1 = a.n // g, b.d // g, b.n // h, a.d // h
  if not safe(n1 * 1.0 * n2, d1 * 1.0 * d2) then return float(value(a) * value(b)) end
  return Q.new(n1 * n2, d1 * d2)
end
function mt.__div(a, b)
  a, b = lift(a), lift(b)
  if value(b) == 0 then return nil end
  if a.x or b.x then return float(value(a) / value(b)) end
  return a * Q.new(b.d, b.n)
end
local eps = 1e-12
-- Vergleich: exakt, solange beide Brueche exakt sind
function Q.cmp(a, b)
  local c = lift(a) - lift(b)
  if c.x then return abs(c.x) < eps and 0 or c.x > 0 and 1 or -1 end
  return c.n == 0 and 0 or c.n > 0 and 1 or -1
end
mt.__eq = function(a, b) return Q.cmp(a, b) == 0 end
mt.__lt = function(a, b) return Q.cmp(a, b) < 0 end
mt.__le = function(a, b) return Q.cmp(a, b) <= 0 end
function Q.iszero(a) return Q.cmp(a, 0) == 0 end
function mt.__pow(a, k)
  local r = Q.new(1, 1)
  for _ = 1, k do r = r * a end
  return r
end
mt.__tostring = function(a) return a.x and tostring(a.x) or a.d == 1 and tostring(a.n) or a.n .. "/" .. a.d end

-- Dezimalzahl als Bruch
local function decimal(s)
  local sg, i, f = s:match("^([%+%-]?)(%d*)%.?(%d*)$")
  if not sg or i .. f == "" then return nil end
  local digits = (i .. f):gsub("^0+", "")
  if #digits > 18 or #f > 18 then return float(tonumber(s)) end
  local n = math.tointeger(tonumber(digits == "" and "0" or digits))
  return Q.new(sg == "-" and -n or n, math.tointeger(10 ^ #f))
end

-- Terme aus Zahlen, + - * / ^ und Klammern
local function term(s)
  local p = 1
  local sum
  local function skip() p = s:find("%S", p) or #s + 1 end
  local function atom()
    skip()
    local c = s:sub(p, p)
    if c == "(" then
      p = p + 1
      local v = sum()
      skip()
      if s:sub(p, p) ~= ")" then error("", 0) end
      p = p + 1
      return v
    elseif c == "-" then p = p + 1 return -atom()
    end
    local num = s:match("^%d*%.?%d*", p)
    if num == "" or num == "." then error("", 0) end
    p = p + #num
    local v = decimal(num)
    skip()
    if s:sub(p, p) == "%" then p = p + 1; v = v / 100 end
    return v
  end
  local function power()
    local v = atom()
    skip()
    if s:sub(p, p) == "^" then
      p = p + 1
      local e = atom()
      if e.x or e.d ~= 1 or e.n < 0 or e.n > 1000 then error("", 0) end
      v = v ^ e.n
    end
    return v
  end
  local function product()
    local v = power()
    while true do
      skip()
      local c = s:sub(p, p)
      if c == "*" then p = p + 1; v = v * power()
      elseif c == "/" then p = p + 1; v = v / power(); if not v then error("", 0) end
      else return v end
    end
  end
  function sum()
    local v = product()
    while true do
      skip()
      local c = s:sub(p, p)
      if c == "+" then p = p + 1; v = v + product()
      elseif c == "-" then p = p + 1; v = v - product()
      else return v end
    end
  end
  local ok, v = pcall(sum)
  if not ok then return nil end
  skip()
  return p > #s and v or nil
end

function Q.parse(s)
  if type(s) == "number" then s = K.fmt(s, 15) end
  s = K.stripbraces(tostring(s)):gsub("^%$(.*)%$$", "%1"):gsub("\\%%", "%%"):gsub("\\,", "")
  s = s:gsub("\\[dtn]?i?c?e?frac%s*(%b{})%s*(%b{})", function(a, b)
    return "(" .. a:sub(2, -2) .. ")/(" .. b:sub(2, -2) .. ")" end)
  s = s:gsub("\\cdot%f[%A]", "*"):gsub("\\times%f[%A]", "*")
  local a, b = s:match("^%(?%s*(%d+)%s*%)?%s*/%s*%(?%s*(%d+)%s*%)?$")
  if a and tonumber(b) ~= 0 then
    a, b = math.tointeger(tonumber(a)), math.tointeger(tonumber(b))
    if not a or not b then return term(s), "decimal" end
    return Q.new(a, b), "fraction", { a, b }
  end
  local body = s:match("^(.-)%s*%%%s*$")      -- Prozentzeichen am Ende gilt fuer den ganzen Term
  local v
  if body and not body:find("%%") then v = term(body); v = v and v / 100 else v = term(s) end
  if not v then return nil end
  if s:find("%%") then return v, "percent" end
  if s:find("/") then return v, "fraction" end
  if s:find("%.") then return v, "decimal" end
  return v, "integer"
end

return Q
