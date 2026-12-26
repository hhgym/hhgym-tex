-- hhgym-base-floating.lua -- Rechnerzahlen, Rundungsfehler, Intervalle, duale Zahlen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local F = require('hhgym-base-floating')
--   F.round(x, p)                  auf p geltende Dezimalstellen gerundet (5 wird aufgerundet)
--   F.formats                      half, single, double: { e = Bits des Exponenten, m = Bits der Mantisse }
--   F.encode(x, e, m)              { sign, exponent (gespeichert), bits = Mantisse als "0101..", value,
--                                  power, kind = "normal"|"subnormal"|"zero"|"infinite" }; zur geraden Mantisse gerundet
--   F.list(b, p, e1, e2, sub)      positive Gleitkommazahlen zur Basis b mit p Stellen und Exponenten
--                                  e1 bis e2, aufsteigend: { {v=, e=, m=}, .. }; sub: auch nicht normalisierte
--   F.nearest(L, x)                naechste Zahl der Liste, bei Gleichstand die mit gerader Mantisse
--   F.trace(t, A, env)             Term t (hhgym-base-term) mit der Arithmetik A auswerten: Ergebnis und
--                                  Liste { {t=, v=}, .. } aller Zwischenergebnisse ohne Wiederholung
--   F.rounded(p), F.dual(), F.interval()   Arithmetiken fuer F.trace: Zahlen mit p Stellen,
--                                  {Wert, Ableitung}, {unten, oben}
--   F.quotient[art](f, x, h)       Differenzenquotient; art: forward, backward, central, five point, second
--   F.order[art], F.gain[art]      Ordnung des Fehlers; Abstand der Potenzen von h (1 oder 2)
--   F.richardson(f, x, h, art, n)  Schema r[i][j], i = 0..n, Schrittweiten h/2^i
--   F.sum(L, p, kahan)             Summe mit p Stellen: Ergebnis und Schritte { {x=, y=, s=, c=}, .. }
local F = {}
local M = require("hhgym-base-term")
local floor, abs, max, min, huge = math.floor, math.abs, math.max, math.min, math.huge
local function finite(x) return x == x and abs(x) < huge end

function F.round(x, p)
  if x == 0 or not finite(x) then return x end
  return tonumber(("%." .. p - 1 .. "e"):format(x * (1 + 2e-15)))
end

------------------------------------------------------------------------
-- Rechnerzahlen
------------------------------------------------------------------------
F.formats = { half = { e = 5, m = 10 }, single = { e = 8, m = 23 }, double = { e = 11, m = 52 } }
local function even(x)                                       -- runden, bei .5 zur geraden Zahl
  local n = floor(x)
  local d = x - n
  if d > 0.5 or d == 0.5 and n % 2 == 1 then n = n + 1 end
  return n
end
function F.encode(x, e, m)
  local bias = 2 ^ (e - 1) - 1
  local r = { sign = (x < 0 or 1 / x < 0) and 1 or 0 }
  x = abs(x)
  local function bits(n) local t = {} for i = m, 1, -1 do t[i] = floor(n % 2) n = floor(n / 2) end return table.concat(t) end
  local lowest = 1 - bias
  local k, n = lowest, 0
  if x > 0 and x < huge then
    k = floor(math.log(x, 2))
    if 2.0 ^ k > x then k = k - 1 elseif 2.0 ^ (k + 1) <= x then k = k + 1 end
    k = max(k, lowest)
    n = even(x / 2.0 ^ k * 2.0 ^ m)
    if n >= 2 ^ (m + 1) then k, n = k + 1, n / 2 end
  end
  if x == huge or k > bias then
    r.kind, r.exponent, r.bits, r.value = "infinite", 2 ^ e - 1, bits(0), huge
  elseif n < 2 ^ m then
    r.kind, r.exponent, r.bits, r.value, r.power = n == 0 and "zero" or "subnormal", 0, bits(n), n * 2.0 ^ (k - m), k
  else r.kind, r.exponent, r.bits, r.value, r.power = "normal", k + bias, bits(n - 2 ^ m), n * 2.0 ^ (k - m), k end
  r.exponent = floor(r.exponent)
  r.mantissa = r.power and n / 2.0 ^ m
  if r.sign == 1 then r.value = -r.value end
  return r
end
function F.list(b, p, e1, e2, sub)
  local L, lo, hi = {}, floor(b ^ (p - 1) + 0.5), floor(b ^ p + 0.5) - 1
  local function put(m, e) L[#L + 1] = { v = e >= p - 1 and m * b ^ (e - p + 1) or m / b ^ (p - 1 - e), e = e, m = m } end
  if sub then for m = 1, lo - 1 do put(m, e1) L[#L].sub = true end end
  for e = e1, e2 do for m = lo, hi do put(m, e) end end
  return L
end
function F.nearest(L, x)
  local best
  for _, q in ipairs(L) do
    local d, c = abs(q.v - x), best and abs(best.v - x)
    if not best or d < c - 1e-12 * abs(x) or abs(d - c) <= 1e-12 * abs(x) and q.m % 2 == 0 then best = q end
  end
  return best
end

------------------------------------------------------------------------
-- Terme mit anderer Arithmetik auswerten
------------------------------------------------------------------------
function F.trace(t, A, env)
  local L, seen = {}, {}
  local function go(u)
    local o = u.op
    if o == "num" then return A.num(u.v + 0.0) end
    if o == "const" then return A.num(u.name == "pi" and math.pi or math.exp(1)) end
    if o == "var" then return env[u.name] end
    local key = M.tex(u)
    if seen[key] then return seen[key] end
    local v
    if o == "neg" then v = A.neg(go(u.a)) return v end
    if o == "fun" then v = A.fun(u.name, go(u.a), u)
    else
      local a, b = go(u.a), go(u.b)
      v = A[o](a, b, u)
    end
    seen[key] = v
    L[#L + 1] = { t = u, v = v }
    return v
  end
  return go(t), L
end
local X = M.var
local value = {}                                             -- Funktionen und Ableitungen zum Namen
local function fun(name)
  if not value[name] then
    local t = M.parse(name .. "(x)")
    value[name] = { M.compile(t), M.compile(M.diff(t)) }
  end
  return value[name]
end
function F.rounded(p)
  local r = function(x) return F.round(x, p) end
  return { num = r, neg = function(a) return -a end, fun = function(n, a) return r(fun(n)[1](a)) end,
    add = function(a, b) return r(a + b) end, sub = function(a, b) return r(a - b) end, mul = function(a, b) return r(a * b) end,
    div = function(a, b) return r(a / b) end, pow = function(a, b) return r(a ^ b) end }
end
function F.dual()
  return { num = function(x) return { x, 0 } end, neg = function(a) return { -a[1], -a[2] } end,
    fun = function(n, a) local f = fun(n) return { f[1](a[1]), a[2] == 0 and 0 or f[2](a[1]) * a[2] } end,
    add = function(a, b) return { a[1] + b[1], a[2] + b[2] } end, sub = function(a, b) return { a[1] - b[1], a[2] - b[2] } end,
    mul = function(a, b) return { a[1] * b[1], a[2] * b[1] + a[1] * b[2] } end,
    div = function(a, b) return { a[1] / b[1], (a[2] * b[1] - a[1] * b[2]) / b[1] ^ 2 } end,
    pow = function(a, b)
      local v = a[1] ^ b[1]
      if b[2] == 0 then return { v, b[1] == 0 and 0 or b[1] * a[1] ^ (b[1] - 1) * a[2] } end
      return { v, v * (b[2] * math.log(a[1]) + b[1] * a[2] / a[1]) }
    end }
end
local growing = { atan = 1, sinh = 1, tanh = 1, exp = 1, cbrt = 1, asin = 1, sqrt = 1, ln = 1, lg = 1 }
function F.interval()
  local A = {}
  local function hull(...)
    local a, b = huge, -huge
    for _, v in ipairs { ... } do
      if v ~= v then return { -huge, huge } end
      a, b = min(a, v), max(b, v)
    end
    return { a, b }
  end
  A.num = function(x) return { x, x } end
  A.neg = function(a) return { -a[2], -a[1] } end
  A.add = function(a, b) return { a[1] + b[1], a[2] + b[2] } end
  A.sub = function(a, b) return { a[1] - b[2], a[2] - b[1] } end
  A.mul = function(a, b) return hull(a[1] * b[1], a[1] * b[2], a[2] * b[1], a[2] * b[2]) end
  A.div = function(a, b)
    if b[1] <= 0 and b[2] >= 0 then return { -huge, huge } end
    return hull(a[1] / b[1], a[1] / b[2], a[2] / b[1], a[2] / b[2])
  end
  A.pow = function(a, b)
    local n = b[1]
    if n == b[2] and n == floor(n) then
      if n < 0 then return A.div({ 1, 1 }, A.pow(a, { -n, -n })) end
      if n % 2 == 0 then
        local u, v = abs(a[1]) ^ n, abs(a[2]) ^ n
        return { a[1] <= 0 and a[2] >= 0 and 0 or min(u, v), max(u, v) }
      end
      return { a[1] ^ n, a[2] ^ n }
    end
    if a[1] < 0 then return { -huge, huge } end
    return hull(a[1] ^ b[1], a[1] ^ b[2], a[2] ^ b[1], a[2] ^ b[2])
  end
  local function wave(a, top)                                -- Kosinus, um top verschoben
    local f = function(x) return math.cos(x - top) end
    local r = hull(f(a[1]), f(a[2]))
    local function hits(p) return math.ceil((a[1] - p) / (2 * math.pi) - 1e-12) <= floor((a[2] - p) / (2 * math.pi) + 1e-12) end
    if hits(top) then r[2] = 1 end
    if hits(top + math.pi) then r[1] = -1 end
    return r
  end
  A.fun = function(n, a)
    if n == "cos" then return wave(a, 0) elseif n == "sin" then return wave(a, math.pi / 2) end
    if n == "abs" then return { a[1] <= 0 and a[2] >= 0 and 0 or min(abs(a[1]), abs(a[2])), max(abs(a[1]), abs(a[2])) } end
    if n == "cosh" then local b = A.fun("abs", a) return { math.cosh and math.cosh(b[1]) or fun(n)[1](b[1]), fun(n)[1](b[2]) } end
    local f = fun(n)[1]
    if n == "acos" then return hull(f(max(-1, a[1])), f(min(1, a[2]))) end
    if n == "tan" then
      if floor(a[1] / math.pi + 0.5) ~= floor(a[2] / math.pi + 0.5) then return { -huge, huge } end
      return { f(a[1]), f(a[2]) }
    end
    if growing[n] then
      local u, v = a[1], a[2]
      if n == "asin" then u, v = max(-1, u), min(1, v) end
      if (n == "sqrt" or n == "ln" or n == "lg") then u, v = max(0, u), max(0, v) end
      return { f(u), f(v) }
    end
    return { -huge, huge }
  end
  return A
end

------------------------------------------------------------------------
-- Differenzenquotienten
------------------------------------------------------------------------
F.quotient = {
  forward = function(f, x, h) return (f(x + h) - f(x)) / h end,
  backward = function(f, x, h) return (f(x) - f(x - h)) / h end,
  central = function(f, x, h) return (f(x + h) - f(x - h)) / (2 * h) end,
  ["five point"] = function(f, x, h) return (f(x - 2 * h) - 8 * f(x - h) + 8 * f(x + h) - f(x + 2 * h)) / (12 * h) end,
  second = function(f, x, h) return (f(x + h) - 2 * f(x) + f(x - h)) / h ^ 2 end }
F.order = { forward = 1, backward = 1, central = 2, ["five point"] = 4, second = 2 }
F.gain = { forward = 1, backward = 1, central = 2, ["five point"] = 2, second = 2 }
function F.richardson(f, x, h, kind, n)
  local r = {}
  for i = 0, n do
    r[i] = { [0] = F.quotient[kind](f, x, h / 2 ^ i) }
    for j = 1, i do
      local q = 2 ^ (F.order[kind] + (j - 1) * F.gain[kind])
      r[i][j] = r[i][j - 1] + (r[i][j - 1] - r[i - 1][j - 1]) / (q - 1)
    end
  end
  return r
end

------------------------------------------------------------------------
-- Summieren mit begrenzter Stellenzahl
------------------------------------------------------------------------
function F.sum(L, p, kahan)
  local r = function(x) return F.round(x, p) end
  local s, c, S = 0, 0, {}
  for i, x in ipairs(L) do
    x = r(x)
    local y = kahan and r(x - c) or x
    local t = r(s + y)
    if kahan then c = r(r(t - s) - y) end
    s = t
    S[i] = { x = x, y = y, s = s, c = c }
  end
  return s, S
end
return F
