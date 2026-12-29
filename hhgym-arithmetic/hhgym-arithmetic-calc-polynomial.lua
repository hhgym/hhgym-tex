-- hhgym-arithmetic-calc-polynomial.lua -- Terme wie 2x, -3y^2, a: multiplizieren, zusammenfassen, setzen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local P = require('hhgym-arithmetic-calc-polynomial')
--   t = P.term("-3x^2y")       {c = Bruch, e = {x=2, y=1}, names = {"x","y"}}; Unlesbares wie "a-b" gilt als
--                              ein Buchstabe und steht in Klammern
--   P.mul(s, t)                Produkt zweier Terme
--   P.expand({{s,t},{u,v,w}})  Klammern ausmultiplizieren und zusammenfassen: Liste von Termen,
--                              jeder mit t.key und t.count (Zahl der Teilprodukte)
--   P.tex(t, o), P.sum(L, o)   Formel; o = {lang=, group=}
--   P.bracket(L, o)            (a+b)
local P = {}
local K = require("hhgym-base")
local N = require("hhgym-arithmetic-calc-numerals")
local Q = require("hhgym-cas-rational")
local trim = K.trim

function P.term(s)
  local src = trim(K.stripbraces(tostring(s)):gsub("^%$(.*)%$$", "%1"))
  local t = src
  local neg = false
  local sg, r = t:match("^([%+%-])%s*(.*)$")
  if sg then neg, t = sg == "-", r end
  local c = t:match("^%d+[%.,]?%d*%s*/%s*%d+") or t:match("^%d+[%.,]?%d*")
  local rest = c and t:sub(#c + 1) or t
  local z = N.parse(c or "1")
  local T = { c = neg and -z.q or z.q, e = {}, names = {}, decimal = z.kind == "decimal" }
  rest = trim(rest:gsub("^%s*\\cdot%s*", ""):gsub("^%s*%*", ""))
  local function add(name, k)
    if not T.e[name] then T.names[#T.names + 1] = name end
    T.e[name] = (T.e[name] or 0) + k
  end
  while rest ~= "" do
    local name = rest:match("^\\%a+") or rest:match("^%a")
    if not name then
      T = { c = Q.new(neg and -1 or 1), e = {}, names = {} }
      add("(" .. t .. ")", 1)
      return T
    end
    rest = rest:sub(#name + 1)
    local sub = rest:match("^_%b{}") or rest:match("^_%w")
    if sub then name, rest = name .. sub, rest:sub(#sub + 1) end
    name = name:gsub("^(\\%a+)$", "%1 ")
    local k = rest:match("^%^{(%d+)}") or rest:match("^%^(%d)")
    if k then rest = rest:gsub("^%^{%d+}", ""):gsub("^%^%d", "") end
    add(name, math.tointeger(tonumber(k or 1)))
    rest = trim(rest)
  end
  return T
end
function P.list(L)
  local T = {}
  for i, s in ipairs(L) do T[i] = P.term(s) end
  return T
end
function P.mul(s, t)
  local r = { c = s.c * t.c, e = {}, names = {}, decimal = s.decimal or t.decimal }
  for _, x in ipairs { s, t } do
    for _, n in ipairs(x.names) do
      if not r.e[n] then r.names[#r.names + 1] = n end
      r.e[n] = (r.e[n] or 0) + x.e[n]
    end
  end
  return r
end
function P.one() return { c = Q.new(1), e = {}, names = {} } end
function P.power(t, k) local r = P.one() for _ = 1, k do r = P.mul(r, t) end return r end
function P.key(t)
  local L = {}
  for _, n in ipairs(t.names) do if t.e[n] > 0 then L[#L + 1] = n .. "^" .. t.e[n] end end
  table.sort(L)
  return table.concat(L, "*")
end
-- Klammern ausmultiplizieren. Reihenfolge: nach den Hochzahlen der Buchstaben in der Folge ihres
-- Auftretens; mit squares zuerst die reinen Potenzen (a^2+b^2+c^2+2ab+...)
function P.expand(F, squares)
  local R = { P.one() }
  R[1].count = 1
  local rank, nr = {}, 0
  for _, f in ipairs(F) do
    for _, t in ipairs(f) do for _, n in ipairs(t.names) do if not rank[n] then nr = nr + 1; rank[n] = nr end end end
    local S, seen = {}, {}
    for _, r in ipairs(R) do
      for _, t in ipairs(f) do
        local p = P.mul(r, t)
        local k = P.key(p)
        if seen[k] then
          seen[k].c = seen[k].c + p.c
          seen[k].count = seen[k].count + r.count
          seen[k].decimal = seen[k].decimal or p.decimal
        else
          p.key, p.count = k, r.count
          seen[k] = p; S[#S + 1] = p
        end
      end
    end
    R = S
  end
  local function vec(t) local v = {} for n, k in pairs(t.e) do v[rank[n]] = k end return v end
  local function top(t) local v = {} for _, k in pairs(t.e) do v[#v + 1] = k end table.sort(v, function(a, b) return a > b end) return v end
  local function cmp(u, v) for i = 1, nr do local a, b = u[i] or 0, v[i] or 0 if a ~= b then return a > b end end return nil end
  for _, t in ipairs(R) do t.v, t.s = vec(t), top(t) end
  table.sort(R, function(a, b)
    if squares then local r = cmp(a.s, b.s) if r ~= nil then return r end end
    return cmp(a.v, b.v) or false end)
  return R
end

-- Betrag eines Terms; o.power: als Faktor in Klammern, wenn noetig
local function body(t, o)
  local c = t.c
  local z = N.fromq(c)
  z.neg = false
  local s = N.tex(z, { lang = o.lang, group = o.group, format = (t.decimal or not c.d or c.d == 1) and "decimal" or "fraction" })
  local L = {}
  local names = {}
  for _, n in ipairs(t.names) do if t.e[n] > 0 then names[#names + 1] = n end end
  table.sort(names, function(a, b)
    local pa, pb = a:sub(1, 1) == "(", b:sub(1, 1) == "("
    if pa ~= pb then return pb end
    return a < b end)
  for i, n in ipairs(names) do L[i] = n .. (t.e[n] > 1 and "^{" .. t.e[n] .. "}" or "") end
  if #L == 0 then return s end
  return (s == "1" and "" or s) .. table.concat(L)
end
local function negative(t) return Q.cmp(t.c, 0) < 0 end
function P.tex(t, o) return (negative(t) and "-" or "") .. body(t, o or {}) end
function P.abs(t, o) return body(t, o or {}) end
P.negative = negative
function P.sum(L, o)
  local s = {}
  for _, t in ipairs(L) do
    if not Q.iszero(t.c) then
      s[#s + 1] = (negative(t) and "-" or #s > 0 and "+" or "") .. body(t, o or {})
    end
  end
  return #s > 0 and table.concat(s) or "0"
end
-- eine Klammer; einzelne Terme ohne Klammer
function P.bracket(L, o) return "(" .. P.sum(L, o):gsub("^%((.*)%)$", function(s) return #L == 1 and s or nil end) .. ")" end
-- Term als Grundzahl einer Potenz
function P.base(t, o)
  local s = P.tex(t, o)
  if #t.names == 1 and Q.cmp(t.c, 1) == 0 and t.e[t.names[1]] == 1 then return s end
  if #t.names == 0 and not negative(t) and not s:find("\\frac") then return s end
  return "(" .. s .. ")"
end
return P
