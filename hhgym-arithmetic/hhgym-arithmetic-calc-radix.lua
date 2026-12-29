-- hhgym-arithmetic-calc-radix.lua -- Zahlen in beliebigen Zahlensystemen, exakt und beliebig lang
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local B = require('hhgym-arithmetic-calc-radix')
--   x = B.parse("1F.8", 16)     auch "0x1F", "0b101", "0o17", "1|30|15" (Ziffern als Zahlen, Basis > 36),
--                               "0.0(0011)" mit Periode; nil, Fehlertext
--       x = {b=, neg=, int={..}, frac={..}, rep={..}}   Ziffernwerte, hoechste Stelle zuerst
--   B.from(z, b)                Zahl aus hhgym-arithmetic-calc-numerals im System zur Basis b
--   B.value(x)                  zurueck als Zahl von hhgym-arithmetic-calc-numerals
--   B.division(ziffern, b)      {{zahl, quotient, rest}, ...} (Dezimalziffern als Text)
--   B.multiplication(q, b, n)   {{bruch, produkt, ziffer}, ...} fuer die Stellen nach dem Komma
--   B.power(b, k)               b^k als Dezimalziffern (k >= 0)
--   B.digit(v), B.tex(x, o)     Ziffer 0-9A-Z; Formel, o = {lang=, group=, index=true|false}
local B = {}
local K = require("hhgym-base")
local N = require("hhgym-arithmetic-calc-numerals")
local Q = require("hhgym-cas-rational")
local trim = K.trim

function B.digit(v) return v < 10 and tostring(v) or v < 36 and string.char(55 + v) or tostring(v) end

-- Dezimalziffern s durch b: Quotient, Rest
local function divide(s, b)
  local r, L = 0, {}
  for d in s:gmatch("%d") do
    r = r * 10 + math.tointeger(tonumber(d))
    L[#L + 1] = r // b
    r = r % b
  end
  local q = {}
  for i, v in ipairs(L) do q[i] = tostring(v) end
  q = table.concat(q):gsub("^0+", "")
  return q == "" and "0" or q, r
end
-- Dezimalziffern s mal b plus c
local function timesplus(s, b, c)
  local L = {}
  for i = #s, 1, -1 do
    c = c + math.tointeger(tonumber(s:sub(i, i))) * b
    L[#L + 1] = tostring(c % 10)
    c = c // 10
  end
  local r = ((c > 0 and tostring(c) or "") .. table.concat(L):reverse()):gsub("^0+", "")
  return r == "" and "0" or r
end
function B.power(b, k)
  local s = "1"
  for _ = 1, k do s = timesplus(s, b, 0) end
  return s
end
function B.division(s, b)
  local L = {}
  repeat
    local q, r = divide(s, b)
    L[#L + 1] = { s, q, r }
    s = q
  until s == "0"
  return L
end
function B.multiplication(q, b, n)
  local L, seen = {}, {}
  while not Q.iszero(q) and #L < (n or 60) do
    local key = q.n and q.n .. "/" .. q.d
    if key and seen[key] then L.period = seen[key] break end
    if key then seen[key] = #L + 1 end
    local p = q * b
    local d = Q.value(Q.floor(p)) // 1 | 0
    L[#L + 1] = { q, p, d }
    q = p - Q.new(d)
  end
  L.open = not L.period and not Q.iszero(q)
  return L
end
-- gebrochener Teil einer Zahl
function B.fraction(z)
  if z.frac .. z.rep == "" then return Q.new(0) end
  return N.parse("0." .. z.frac .. (z.rep ~= "" and "(" .. z.rep .. ")" or "")).q
end
function B.from(z, b, limit)
  local x = { b = b, neg = z.neg, int = {}, frac = {}, rep = {} }
  local D = B.division(z.int, b)
  for i = #D, 1, -1 do x.int[#x.int + 1] = D[i][3] end
  local M = B.multiplication(B.fraction(z), b, limit)
  for i, m in ipairs(M) do
    local t = M.period and i >= M.period and x.rep or x.frac
    t[#t + 1] = m[3]
  end
  x.open = M.open
  return x
end

local prefix = { ["0x"] = 16, ["0b"] = 2, ["0o"] = 8 }
function B.parse(s, b)
  local t = K.stripbraces(tostring(s)):gsub("^%$(.*)%$$", "%1"):gsub("\\[,;:! ]", ""):gsub("~", "")
  t = trim(t)
  local neg = t:sub(1, 1) == "-"
  t = t:gsub("^[%+%-]%s*", "")
  local p = prefix[t:sub(1, 2):lower()]
  if p and (b == nil or b == p) then b, t = p, t:sub(3) end
  b = b or 10
  local x = { b = b, neg = neg, int = {}, frac = {}, rep = {} }
  local int, rest = t:match("^([^%.,]*)[%.,]?(.*)$")
  local frac, per = rest:match("^(.-)%((.*)%)$")
  frac, per = frac or rest, per or ""
  local function read(u, to)
    if trim(u) == "" then return true end
    if b > 36 or u:find("|", 1, true) then
      for d in (u .. "|"):gmatch("([^|]*)|") do
        d = trim(d)
        if d ~= "" then
          local v = math.tointeger(tonumber(d))
          if not v or v < 0 or v >= b then return false, d end
          to[#to + 1] = v
        end
      end
    else
      for c in u:gsub("%s", ""):gmatch(".") do
        local v = c:match("%w") and tonumber(c, 36)
        if not v or v >= b then return false, c end
        to[#to + 1] = v
      end
    end
    return true
  end
  for _, e in ipairs { { int, x.int }, { frac, x.frac }, { per, x.rep } } do
    local ok, c = read(e[1], e[2])
    if not ok then return nil, "'" .. c .. "' ist keine Ziffer zur Basis " .. b end
  end
  while #x.int > 1 and x.int[1] == 0 do table.remove(x.int, 1) end
  if #x.int == 0 then x.int[1] = 0 end
  return x
end
function B.value(x)
  local s = "0"
  for _, d in ipairs(x.int) do s = timesplus(s, x.b, d) end
  local q, w = Q.new(0), Q.new(1)
  for _, d in ipairs(x.frac) do w = w / x.b; q = q + w * d end
  if #x.rep > 0 then
    local r, u = Q.new(0), Q.new(1)
    for _, d in ipairs(x.rep) do r = r * x.b + Q.new(d); u = u * x.b end
    q = q + w * r / (u - Q.new(1))
  end
  local f = N.fromq(q)
  local z = f.rep ~= "" and N.parse((x.neg and "-" or "") .. s .. "." .. f.frac .. "(" .. f.rep .. ")", true)
  if z then return z end
  z = N.make(x.neg, s, f.frac)
  z.rep = f.rep          -- sehr lange Perioden: z.q ist gerundet
  return z
end

function B.tex(x, o)
  o = o or {}
  local b = x.b
  local wide = b > 36
  local g = tonumber(o.group)
  local function put(L, right)
    local s = {}
    for i, d in ipairs(L) do
      if wide and i > 1 then s[#s + 1] = "\\,|\\," 
      elseif g and g > 0 and i > 1 and (right and #L - i + 1 or i - 1) % g == 0 then s[#s + 1] = "\\," end
      s[#s + 1] = wide and tostring(d) or B.digit(d)
    end
    return table.concat(s)
  end
  local s = put(x.int, true)
  if #x.frac + #x.rep > 0 then
    s = s .. N.decimalsign(o.lang) .. put(x.frac)
    if #x.rep > 0 then s = s .. "\\overline{" .. put(x.rep) .. "}" end
  end
  if x.open then s = s .. "\\dots" end
  if not wide and b > 10 then s = "\\mathrm{" .. s .. "}" end
  if wide then s = "(" .. s .. ")" end
  if o.index ~= false then s = s .. "_{" .. b .. "}" end
  return (x.neg and "-" or "") .. s
end
return B
