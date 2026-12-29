-- hhgym-cas-statistics.lua -- Beschreibende Statistik: Kennzahlen, Klassen, Regression
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local S = require('hhgym-cas-statistics')
--   s = S.new{3, 5, 2, 5}                  Datenreihe (Zahlen); S.new(werte, anzahlen) mit Haeufigkeiten
--     s.n, s.x (geordnete verschiedene Werte), s.h (Anzahlen), s.min, s.max, s.sum, s.mean
--     s:rank(k)                            k-ter Wert der geordneten Reihe
--     s:quantile(p, art), s:quartiles(art) -> q1, median, q3
--       art = "rank"   Wert an der Stelle ceil(np), bei ganzzahligem np Mittel zweier Werte (Vorgabe)
--             "halves" Mediane der beiden Haelften ohne den mittleren Wert (nur Quartile)
--             "hinges" ebenso, aber mit dem mittleren Wert in beiden Haelften (nur Quartile)
--             "linear" lineare Interpolation wie in Tabellenkalkulationen
--     s:variance(d), s:sd(d)               Teiler n - d (d = 0 oder 1)
--     s:modes(), s:deviation() mittlere Abweichung vom Mittelwert, s:mad() Median der Abweichungen
--     s:skewness(), s:kurtosis(), s:geometric(), s:harmonic()
--     s:outliers(k, art) -> Liste, unterer und oberer Antennenwert (k = 1.5 Quartilsabstaende)
--   S.classify(s, edges)                   Klassen [a;b), letzte [a;b]: {lo=, hi=, h=}
--   S.edges(s, {count=|width=|start=})     Klassengrenzen; ohne Angabe Anzahl nach Wurzel n
--   S.grouped(classes)                     Kennzahlen aus Klassen: n, mean, variance, quantile
--   S.regression(X, Y, art)                linear proportional quadratic cubic polyN exponential power
--                                          logarithmic -> {f=, c={..}, r2=, kind=, sse=}
--   S.pair(X, Y)                           mx my sxx syy sxy (Teiler n), r;  S.spearman(X, Y)
local S = {}
local N = require("hhgym-cas-num")
local floor, ceil, abs, sqrt, log, exp, huge = math.floor, math.ceil, math.abs, math.sqrt, math.log, math.exp, math.huge
local max, min = math.max, math.min
local B = {}
B.__index = B
local function stop(s) error(s, 0) end

function S.new(X, H)
  local C, V, n = {}, {}, 0
  for i, x in ipairs(X) do
    local h = H and H[i] or 1
    if h < 0 then stop("negative Haeufigkeit") end
    if h > 0 then
      if not C[x] then C[x] = 0 V[#V + 1] = x end
      C[x] = C[x] + h
      n = n + h
    end
  end
  if n == 0 then stop("die Datenreihe ist leer") end
  table.sort(V)
  local s = setmetatable({ x = V, h = {}, n = n, cum = {}, sum = 0 }, B)
  local c = 0
  for i, x in ipairs(V) do
    s.h[i] = C[x]
    c = c + C[x]
    s.cum[i] = c
    s.sum = s.sum + x * C[x]
  end
  s.min, s.max, s.mean = V[1], V[#V], s.sum / n
  s.whole = n == floor(n)
  for _, h in ipairs(s.h) do if h ~= floor(h) then s.whole = false end end
  return s
end
function B:rank(k)
  local a, b = 1, #self.x
  while a < b do
    local m = (a + b) // 2
    if self.cum[m] >= k - 1e-9 then b = m else a = m + 1 end
  end
  return self.x[a]
end
function B:quantile(p, kind)
  local n = self.n
  if not self.whole then            -- relative Haeufigkeiten: Umkehrung der Summenfunktion
    local t = p * n
    for i, c in ipairs(self.cum) do
      if abs(c - t) < 1e-9 * n and self.x[i + 1] then return (self.x[i] + self.x[i + 1]) / 2 end
      if c > t then return self.x[i] end
    end
    return self.max
  end
  if kind == "linear" then
    local t = (n - 1) * p + 1
    local k = floor(t + 1e-9)
    local a = self:rank(k)
    return k >= n and a or a + max(0, t - k) * (self:rank(k + 1) - a)
  end
  local t = n * p
  local k = floor(t + 0.5)
  if abs(t - k) < 1e-9 then
    if k < 1 then return self.min elseif k >= n then return self.max end
    return (self:rank(k) + self:rank(k + 1)) / 2
  end
  return self:rank(ceil(t))
end
function B:median() return self:quantile(0.5) end
function B:quartiles(kind)
  kind = kind or "rank"
  local med, n = self:median(), self.n
  if kind == "halves" or kind == "hinges" then
    if not self.whole then stop("quartiles=" .. kind .. " braucht ganze Anzahlen") end
    if n == 1 then return med, med, med end
    local m = kind == "halves" and n // 2 or (n + 1) // 2
    m = floor(m)
    local function mid(a) return (self:rank(a + (m + 1) // 2) + self:rank(a + m // 2 + 1)) / 2 end
    return mid(0), med, mid(n - m)
  elseif kind ~= "rank" and kind ~= "linear" then stop("quartiles=" .. tostring(kind) .. " unbekannt (rank, halves, hinges, linear)") end
  return self:quantile(0.25, kind), med, self:quantile(0.75, kind)
end
function B:moment(k, c)
  local s = 0
  c = c or self.mean
  for i, x in ipairs(self.x) do s = s + self.h[i] * (x - c) ^ k end
  return s / self.n
end
function B:variance(d)
  if d == 1 and self.n <= 1 then stop("der Teiler n-1 braucht mindestens zwei Werte") end
  return self:moment(2) * self.n / (self.n - (d or 0))
end
function B:sd(d) return sqrt(self:variance(d)) end
function B:deviation()
  local s = 0
  for i, x in ipairs(self.x) do s = s + self.h[i] * abs(x - self.mean) end
  return s / self.n
end
function B:mad()
  local X, med = {}, self:median()
  for i, x in ipairs(self.x) do X[i] = abs(x - med) end
  return S.new(X, self.h):median()
end
function B:modes()
  local top, T = 0, {}
  for _, h in ipairs(self.h) do top = max(top, h) end
  for i, h in ipairs(self.h) do if h == top then T[#T + 1] = self.x[i] end end
  return T, top
end
function B:skewness() return self:moment(3) / self:moment(2) ^ 1.5 end
function B:kurtosis() return self:moment(4) / self:moment(2) ^ 2 - 3 end
function B:geometric()
  if self.min <= 0 then stop("das geometrische Mittel braucht positive Werte") end
  local s = 0
  for i, x in ipairs(self.x) do s = s + self.h[i] * log(x) end
  return exp(s / self.n)
end
function B:harmonic()
  if self.min <= 0 then stop("das harmonische Mittel braucht positive Werte") end
  local s = 0
  for i, x in ipairs(self.x) do s = s + self.h[i] / x end
  return self.n / s
end
function B:outliers(k, kind)
  local q1, _, q3 = self:quartiles(kind)
  local w = (k or 1.5) * (q3 - q1)
  local lo, hi = q1 - w - 1e-12 * abs(q1), q3 + w + 1e-12 * abs(q3)
  local T, a, b = {}, nil, nil
  for _, x in ipairs(self.x) do
    if x < lo or x > hi then T[#T + 1] = x else a, b = a or x, x end
  end
  return T, min(a or q1, q1), max(b or q3, q3)
end

------------------------------------------------------------------------
-- Klassen
------------------------------------------------------------------------
local function nice(w)
  local e = 10 ^ floor(log(w, 10) + 1e-12)
  for _, f in ipairs { 1, 2, 2.5, 5, 10 } do if f * e >= w * (1 - 1e-9) then return f * e end end
  return 10 * e
end
function S.edges(s, o)
  o = o or {}
  local span = s.max - s.min
  if span == 0 then span = max(1, abs(s.max) * 0.1) end
  local w = o.width
  local a = o.start
  if o.count and not w then
    if a then w = (s.max - a) / o.count
    else
      w = nice(span / o.count)
      a = floor(s.min / w + 1e-9) * w
      if a + o.count * w < s.max - 1e-9 * span then w = span / o.count a = s.min end
    end
    local E = {}
    for i = 0, o.count do E[i + 1] = a + i * w end
    return E
  end
  w = w or nice(span / max(1, min(20, ceil(sqrt(s.n)))))
  if w <= 0 then stop("die Klassenbreite muss positiv sein") end
  a = a or floor(s.min / w + 1e-9) * w
  if (s.max - a) / w > 1000 then stop("zu viele Klassen") end
  local E = { a }
  repeat E[#E + 1] = a + #E * w until E[#E] >= s.max - 1e-9 * w
  return E
end
function S.classify(s, E)
  local T = {}
  for i = 1, #E - 1 do
    if E[i + 1] <= E[i] then stop("Klassengrenzen muessen aufsteigen") end
    T[i] = { lo = E[i], hi = E[i + 1], h = 0 }
  end
  local lost, eps = 0, 1e-9 * (E[#E] - E[1]) / #T
  for i, x in ipairs(s.x) do
    local hit
    for j, c in ipairs(T) do
      if x >= c.lo - eps and (x < c.hi - eps or j == #T and x <= c.hi + eps) then hit = c break end
    end
    if hit then hit.h = hit.h + s.h[i] else lost = lost + s.h[i] end
  end
  return T, lost
end
-- Klassierte Daten: Rechnung mit Klassenmitten, Quantile durch lineare Interpolation
function S.grouped(T)
  local n, m, v = 0, 0, 0
  for _, c in ipairs(T) do n = n + c.h m = m + c.h * (c.lo + c.hi) / 2 end
  if n == 0 then stop("die Klassen sind leer") end
  m = m / n
  for _, c in ipairs(T) do v = v + c.h * ((c.lo + c.hi) / 2 - m) ^ 2 end
  local g = { n = n, mean = m }
  function g:variance(d) return v / (n - (d or 0)) end
  function g:quantile(p)
    local s, last = 0, nil
    for _, c in ipairs(T) do
      if c.h > 0 then
        if s + c.h >= p * n - 1e-12 * n then return c.lo + (c.hi - c.lo) * max(0, p * n - s) / c.h end
        s, last = s + c.h, c.hi
      end
    end
    return last
  end
  return g
end

------------------------------------------------------------------------
-- Zwei Merkmale
------------------------------------------------------------------------
local function ranks(X)
  local I, R = {}, {}
  for i = 1, #X do I[i] = i end
  table.sort(I, function(a, b) return X[a] < X[b] or X[a] == X[b] and a < b end)
  local i = 1
  while i <= #I do
    local j = i
    while j < #I and X[I[j + 1]] == X[I[i]] do j = j + 1 end
    for k = i, j do R[I[k]] = (i + j) / 2 end
    i = j + 1
  end
  return R
end
function S.pair(X, Y)
  local n, p = #X, { mx = 0, my = 0, sxx = 0, syy = 0, sxy = 0 }
  if n < 2 then stop("dazu gehoeren mindestens zwei Punkte") end
  for i = 1, n do p.mx = p.mx + X[i] / n p.my = p.my + Y[i] / n end
  for i = 1, n do
    local u, v = X[i] - p.mx, Y[i] - p.my
    p.sxx, p.syy, p.sxy = p.sxx + u * u / n, p.syy + v * v / n, p.sxy + u * v / n
  end
  p.n = n
  if p.sxx > 0 and p.syy > 0 then p.r = p.sxy / sqrt(p.sxx * p.syy) end
  return p
end
function S.spearman(X, Y) return S.pair(ranks(X), ranks(Y)).r end

local degree = { linear = 1, quadratic = 2, cubic = 3 }
function S.regression(X, Y, kind)
  local n = #X
  local d = degree[kind] or tonumber(tostring(kind):match("^poly(%d+)$"))
  local R = { kind = kind }
  local function polynomial(U, V, deg)
    if n < deg + 1 then stop("zu wenige Punkte fuer diese Regression") end
    -- verschobene und gestreckte Stellen, damit die Rechnung genau bleibt
    local lo, hi = huge, -huge
    for _, u in ipairs(U) do lo, hi = min(lo, u), max(hi, u) end
    if hi == lo then stop("alle x-Werte sind gleich") end
    local m, w = (lo + hi) / 2, (hi - lo) / 2
    local A, b = {}, {}
    for i = 0, deg do
      A[i + 1], b[i + 1] = {}, 0
      for j = 0, deg do local s = 0 for k = 1, n do s = s + ((U[k] - m) / w) ^ (i + j) end A[i + 1][j + 1] = s end
      for k = 1, n do b[i + 1] = b[i + 1] + V[k] * ((U[k] - m) / w) ^ i end
    end
    local c = require("hhgym-cas-matrix").solve(A, b, 0) or stop("die Regression ist nicht eindeutig")
    -- zurueck auf Potenzen von x
    local P = { 0 }
    for i = deg, 0, -1 do
      local T = {}
      for j = 1, #P + 1 do T[j] = ((P[j - 1] or 0) - (P[j] or 0) * m) / w end
      if i == deg then T = { 0 } end
      T[1] = T[1] + c[i + 1]
      P = T
    end
    return P, function(x) local t, s = (x - m) / w, 0 for i = deg, 0, -1 do s = s * t + c[i + 1] end return s end
  end
  local function logs(V, what)
    local T = {}
    for i, v in ipairs(V) do if v <= 0 then stop("diese Regression braucht positive " .. what .. "-Werte") end T[i] = log(v) end
    return T
  end
  if d then R.c, R.f = polynomial(X, Y, d) R.degree = d
  elseif kind == "proportional" then
    local a, b = 0, 0
    for i = 1, n do a, b = a + X[i] * Y[i], b + X[i] ^ 2 end
    if b == 0 then stop("alle x-Werte sind 0") end
    R.c = { 0, a / b }
    R.f = function(x) return R.c[2] * x end
  elseif kind == "exponential" then
    local c = polynomial(X, logs(Y, "y"), 1)
    R.c = { exp(c[1]), exp(c[2]) }
    R.f = function(x) return exp(c[1] + c[2] * x) end
  elseif kind == "power" then
    local c = polynomial(logs(X, "x"), logs(Y, "y"), 1)
    R.c = { exp(c[1]), c[2] }
    R.f = function(x) return x > 0 and exp(c[1] + c[2] * log(x)) or 0 / 0 end
  elseif kind == "logarithmic" then
    local c = polynomial(logs(X, "x"), Y, 1)
    R.c = c
    R.f = function(x) return x > 0 and c[1] + c[2] * log(x) or 0 / 0 end
  else stop("fit=" .. tostring(kind) .. " unbekannt (linear, proportional, quadratic, cubic, poly4, exponential, power, logarithmic)") end
  local my, e, t = 0, 0, 0
  for i = 1, n do my = my + Y[i] / n end
  for i = 1, n do e = e + (Y[i] - R.f(X[i])) ^ 2 t = t + (Y[i] - my) ^ 2 end
  R.sse = e
  R.r2 = t > 0 and 1 - e / t or 1
  return R
end
return S
