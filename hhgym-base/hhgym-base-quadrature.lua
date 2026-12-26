-- hhgym-base-quadrature.lua -- Integrale naehern, mit allen Zwischenwerten (fuer mehrere Pakete)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local I = require('hhgym-base-quadrature')
--   r = I.run{ f=, a=, b=, rule=, n=, cuts=, at=, points=, seed=, order=, tol= }
--     rule: "left", "right", "midpoint", "lower", "upper", "random", "at", "points" (Riemann-Summen),
--           "trapezoid", "simpson", "simpson 3/8", "boole" (Newton-Cotes), "gauss", "adaptive", "monte carlo"
--     r.strips  { {a=, b=, h=, nodes={ {x=, y=, w=}, .. }, area=}, .. }, r.sum, r.h groesste Breite
--               bei Riemann-Summen steht die Zwischenstelle in nodes[1]
--     monte carlo: r.points { {x, y, zaehlt=1|-1|0}, .. }, r.box {y1, y2}, r.hits, r.area
--   I.family[rule]              "riemann" | "cotes" | "gauss" | "adaptive" | "random"
--   I.cotes[rule]               { den = 6, 1, 4, 1 }  Gewichte auf einem Streifen
--   I.legendre(k)               Stellen und Gewichte auf [-1, 1]
--   I.extremum(f, a, b, s)      kleinster (s = 1) oder groesster (s = -1) Wert auf [a, b]: Stelle, Wert
--   I.error(rule, order)        Fehlerschranke (b-a) * h^p / c * max|f^(d)|: d, p, c
--   I.romberg(f, a, b, k)       Schema R[i][j], i, j ab 0
--   I.exact(f, a, b)            Vergleichswert; Grenzen duerfen unendlich sein oder Pole haben.
--                               nil: das Integral existiert nicht oder ist so nicht zu bestimmen
--   I.double{ f=, x1=, x2=, y1=, y2=, n=, m=, at= }   Saeulen { {x1=,x2=,y1=,y2=,z=}, .. }, Summe
local I = {}
local N = require("hhgym-base-num")
local abs, max, min, floor, sqrt, pi, huge = math.abs, math.max, math.min, math.floor, math.sqrt, math.pi, math.huge
local function finite(x) return type(x) == "number" and x == x and abs(x) < huge end

I.family = { left = "riemann", right = "riemann", midpoint = "riemann", lower = "riemann", upper = "riemann", random = "riemann",
  at = "riemann", points = "riemann", trapezoid = "cotes", simpson = "cotes", ["simpson 3/8"] = "cotes", boole = "cotes",
  gauss = "gauss", adaptive = "adaptive", ["monte carlo"] = "random" }
I.cotes = { trapezoid = { den = 2, 1, 1 }, simpson = { den = 6, 1, 4, 1 }, ["simpson 3/8"] = { den = 8, 1, 3, 3, 1 },
  boole = { den = 90, 7, 32, 12, 32, 7 } }

function I.legendre(k)
  local X, W = {}, {}
  for i = 1, k do
    local x = math.cos(pi * (i - 0.25) / (k + 0.5))
    local dp
    for _ = 1, 50 do
      local p0, p1 = 1, x
      for j = 2, k do p0, p1 = p1, ((2 * j - 1) * x * p1 - (j - 1) * p0) / j end
      if k == 1 then p0, p1 = 1, x end
      dp = k * (x * p1 - p0) / (x * x - 1)
      local d = p1 / dp
      x = x - d
      if abs(d) < 1e-16 then break end
    end
    if abs(x) < 1e-15 then x = 0.0 end
    X[k + 1 - i], W[k + 1 - i] = x, 2 / ((1 - x * x) * dp * dp)
  end
  return X, W
end

function I.extremum(f, a, b, s, n)
  n = n or 48
  local function g(x) local y = f(x) return finite(y) and s * y or huge end
  local best, x = huge, a
  for i = 0, n do
    local t = i == n and b or a + (b - a) * i / n
    local y = g(t)
    if y < best - 1e-14 * max(1, abs(best == huge and 0 or best)) then best, x = y, t end
  end
  local d = (b - a) / n
  local t, y = N.minimize(g, max(a, x - d), min(b, x + d), 1e-11)
  if y < best - 1e-11 * max(1, abs(best)) then x = t end
  return x, f(x)
end

local function partition(o)
  if o.cuts then return o.cuts end
  local c = {}
  for i = 0, o.n do c[i + 1] = i == o.n and o.b or o.a + (o.b - o.a) * i / o.n end
  return c
end
-- zufaellige Zerlegung in n Streifen, keiner schmaler als ein Drittel der mittleren Breite
function I.randomcuts(a, b, n, seed)
  local r, w, s = N.rng(seed or 1), {}, 0
  for i = 1, n do w[i] = 0.5 + r.uniform() * 1.5 s = s + w[i] end
  local c, t = { a }, 0
  for i = 1, n do t = t + w[i] c[i + 1] = i == n and b or a + (b - a) * t / s end
  return c
end

local function strip(f, a, b, T, W)
  local e = { a = a, b = b, h = b - a, nodes = {}, area = 0 }
  for i, t in ipairs(T) do
    local x = t == 0 and a or t == 1 and b or a + t * (b - a)
    local y = f(x)
    e.nodes[i] = { x = x, y = y, w = W[i] * e.h }
    e.area = e.area + W[i] * e.h * y
  end
  return e
end
local function cotes(rule)
  local c = I.cotes[rule]
  local X, W = {}, {}
  for i, v in ipairs(c) do X[i], W[i] = (i - 1) / (#c - 1), v / c.den end
  return X, W
end

function I.run(o)
  local f, rule = o.f, o.rule
  local r = { strips = {}, sum = 0, rule = rule }
  if rule == "monte carlo" then
    local _, lo = I.extremum(f, o.a, o.b, 1, 200)
    local _, hi = I.extremum(f, o.a, o.b, -1, 200)
    lo, hi = min(0, lo), max(0, hi)
    local g, hits = N.rng(o.seed or 1), 0
    r.points, r.box = {}, { lo, hi }
    for i = 1, o.n do
      local x, y = g.uniform(o.a, o.b), g.uniform(lo, hi)
      local v = f(x)
      local z = y > 0 and y <= v and 1 or y < 0 and y >= v and -1 or 0
      hits = hits + z
      r.points[i] = { x, y, z }
    end
    r.hits, r.area = hits, (o.b - o.a) * (hi - lo)
    r.sum = r.area * hits / o.n
    return r
  end
  if rule == "adaptive" then                                -- Simpson, Streifen halbieren, bis der Fehler klein genug ist
    local X, W = cotes("simpson")
    local count = 0
    local function rec(a, b, tol, depth)
      local e, m = strip(f, a, b, X, W), (a + b) / 2
      local l, k = strip(f, a, m, X, W), strip(f, m, b, X, W)
      count = count + 1
      if depth <= 0 or count > 2000 or abs(l.area + k.area - e.area) <= 15 * tol then r.strips[#r.strips + 1] = e return end
      rec(a, m, tol / 2, depth - 1)
      rec(m, b, tol / 2, depth - 1)
    end
    rec(o.a, o.b, o.tol or 0.001, 20)
  else
    local c, X, W = partition(o)
    if I.cotes[rule] then X, W = cotes(rule)
    elseif rule == "gauss" then
      X, W = I.legendre(o.order or 2)
      for i = 1, #X do X[i], W[i] = (X[i] + 1) / 2, W[i] / 2 end
    end
    local g = rule == "random" and N.rng(o.seed or 1)
    for i = 1, #c - 1 do
      local a, b = c[i], c[i + 1]
      if X then r.strips[i] = strip(f, a, b, X, W)
      else
        local x
        if rule == "left" then x = a elseif rule == "right" then x = b
        elseif rule == "lower" then x = I.extremum(f, a, b, 1, #c > 200 and 8 or 48)
        elseif rule == "upper" then x = I.extremum(f, a, b, -1, #c > 200 and 8 or 48)
        elseif rule == "random" then x = g.uniform(a, b)
        elseif rule == "points" then x = o.points[i] or (a + b) / 2
        else x = a + (rule == "at" and o.at or 0.5) * (b - a) end
        local y = f(x)
        r.strips[i] = { a = a, b = b, h = b - a, nodes = { { x = x, y = y, w = b - a } }, area = y * (b - a) }
      end
    end
  end
  r.h, r.equal = 0, true
  for _, e in ipairs(r.strips) do
    r.sum = r.sum + e.area
    r.h = max(r.h, e.h)
    if abs(e.h - r.strips[1].h) > 1e-9 * abs(o.b - o.a) then r.equal = false end
  end
  return r
end

function I.error(rule, order)
  if rule == "left" or rule == "right" then return 1, 1, 2 end
  if rule == "midpoint" then return 2, 2, 24 end
  if I.family[rule] == "riemann" then return 1, 1, 1 end
  if rule == "trapezoid" then return 2, 2, 12 end
  if rule == "simpson" then return 4, 4, 2880 end
  if rule == "simpson 3/8" then return 4, 4, 6480 end
  if rule == "boole" then return 6, 6, 1935360 end
  if rule == "gauss" then
    local k = order or 2
    local function fac(n) local p = 1 for i = 2, n do p = p * i end return p end
    return 2 * k, 2 * k, floor((2 * k + 1) * fac(2 * k) ^ 3 / fac(k) ^ 4 + 0.5)
  end
end

function I.romberg(f, a, b, k)
  local R = {}
  for i = 0, k do
    R[i] = { [0] = I.run { f = f, a = a, b = b, rule = "trapezoid", n = 2 ^ i }.sum }
    for j = 1, i do R[i][j] = R[i][j - 1] + (R[i][j - 1] - R[i - 1][j - 1]) / (4.0 ^ j - 1) end
  end
  return R
end

local function sinh(x) return (math.exp(x) - math.exp(-x)) / 2 end
local function cosh(x) return (math.exp(x) + math.exp(-x)) / 2 end
-- doppelt exponentielle Substitution: vertraegt Pole am Rand und unendliche Grenzen
local function dexp(f, a, b)
  local X
  if a == -huge and b == huge then X = function(u) local s = pi / 2 * sinh(u) return sinh(s), pi / 2 * cosh(u) * cosh(s) end
  elseif b == huge then X = function(u) local e = math.exp(pi / 2 * sinh(u)) return a + e, pi / 2 * cosh(u) * e end
  elseif a == -huge then X = function(u) local e = math.exp(pi / 2 * sinh(u)) return b - e, pi / 2 * cosh(u) * e end
  else
    X = function(u)
      local s = pi / 2 * sinh(u)
      local d = 1 / (1 + math.exp(2 * abs(s)))              -- Abstand vom naeheren Rand, geteilt durch b - a
      return s < 0 and a + (b - a) * d or b - (b - a) * d, (b - a) * pi / 4 * cosh(u) / cosh(s) ^ 2
    end
  end
  local function value(u)
    local x, d = X(u)
    if x == a or x == b or not finite(d) then return 0, true end
    local y = f(x) * d
    if y ~= y then return 0, true end
    return y
  end
  local function total(h)
    local s, big, tail = 0, 0, 0
    for _, dir in ipairs { 1, -1 } do
      local last = 0
      for i = dir == 1 and 0 or 1, floor(6 / h) do
        local y, out = value(dir * i * h)
        if out then break end
        if abs(y) == huge then return nil end
        s, big, last = s + y, max(big, abs(y)), abs(y)
      end
      tail = max(tail, last)
    end
    return s * h, big, tail
  end
  local s1, big, tail = total(1 / 16)
  local s2 = total(1 / 32)
  if not s1 or not s2 or tail > 1e-6 * big or abs(s1 - s2) > 1e-6 * max(1, abs(s2)) then return nil end
  return s2, true
end
function I.exact(f, a, b)
  if a == b then return 0 end
  if a > b then local s = I.exact(f, b, a) return s and -s end
  if a > -huge and b < huge and finite(f(a)) and finite(f(b)) then
    local mean = 0
    for i = 1, 400 do
      local y = f(a + (b - a) * i / 401)
      if not finite(y) then return nil end
      mean = mean + abs(y) / 400
    end
    local _, top = I.extremum(function(x) return abs(f(x)) end, a, b, -1, 400)
    if not finite(top) or top > 1e5 * max(1, mean) then return nil end        -- Pol im Innern
    local s = N.integrate(f, a, b, 1e-13, 24)
    return finite(s) and s or nil
  end
  return (dexp(f, a, b))
end

function I.double(o)
  local L, s, at = {}, 0, o.at or 0.5
  local dx, dy = (o.x2 - o.x1) / o.n, (o.y2 - o.y1) / o.m
  for i = 0, o.n - 1 do
    for j = 0, o.m - 1 do
      local x, y = o.x1 + i * dx, o.y1 + j * dy
      local z = o.f(x + at * dx, y + at * dy)
      if finite(z) then
        L[#L + 1] = { x1 = x, x2 = x + dx, y1 = y, y2 = y + dy, z = z }
        s = s + z * dx * dy
      end
    end
  end
  return L, s, dx, dy
end
return I
