-- hhgym-base-inference.lua -- Beurteilende Statistik: Tests, Prognose- und Konfidenzintervalle
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local I = require('hhgym-base-inference')
--   T = I.test{ n=100, p0="0.5", side="right", alpha=0.05, p1="0.6", observed=57 }    Binomialtest
--       I.test{ n=25, mu0=50, sigma=4, mean=51.2, ... }    Gauss-Test (sigma) oder t-Test (sd), auch mit mu1
--       I.test{ counts={{..},{..}} }                        Chi-Quadrat-Test (Unabhaengigkeit)
--       I.test{ counts={..}, probabilities={..} }           Chi-Quadrat-Test (Anpassung)
--     side: left, right, two; critical: Zahl, {a,b} oder "optimal"; method: exact, normal
--     T.null, T.alt       Verteilungen der Pruefgroesse (hhgym-base-distributions)
--     T.lo, T.hi          verworfen wird bei x <= lo oder x >= hi (nil: Seite leer)
--     T.alpha, T.beta     tatsaechliche Fehler; T.pvalue, T.x, T.rejected mit Beobachtung
--     T.power(v)          Wahrscheinlichkeit fuer "verwerfen", wenn v der wahre Wert ist
--   I.prognosis{ n=, p=, level=, z=, method="sigma"|"exact" }
--   I.confidence{ n=, k=, h=, level=, z=, method="wilson"|"wald"|"exact" }
--   I.confidence{ n=, mean=, sigma=|sd=, level= }
--   I.lengthsize{ length=, level=, z=, p=|sigma= }          Umfang fuer eine Intervalllaenge
--   I.testsize{ p0=, p1=, alpha=, beta=, side= }            Umfang fuer beide Fehler
-- Fehler werden als Text mit error(.., 0) gemeldet.
local I = {}
local V = require("hhgym-base-distributions")
local floor, ceil, abs, sqrt, log, inf = math.floor, math.ceil, math.abs, math.sqrt, math.log, math.huge
local max, min = math.max, math.min
local bad = function(s) error(s, 0) end
local g15 = function(x) return type(x) == "string" and x or string.format("%.15g", x) end

local function dist(name, text)
  local why
  local d = V.new(name, text, function(s) why = s end)
  if not d then bad(why or name) end
  return d
end
local function binomial(n, p) return dist("binomial", "n=" .. n .. ",p=" .. g15(p)) end
local function normal(mu, s) return dist("normal", "mu=" .. g15(mu) .. ",sigma=" .. g15(s)) end
I.binomial, I.normal = binomial, normal
local function need(c, s) if not c then bad(s) end return c end

-- z zur Sicherheitswahrscheinlichkeit: P(|Z| <= z) = level
function I.z(level)
  need(level and level > 0 and level < 1, "die Sicherheitswahrscheinlichkeit muss zwischen 0 und 1 liegen")
  return dist("normal", "mu=0,sigma=1"):quantile((1 + level) / 2)
end

------------------------------------------------------------------------
-- 1. Tests
------------------------------------------------------------------------
-- Rand des Ablehnungsbereichs mit hoechstens a in diesem Teil
local function lower(d, a)
  if d.points then                       -- Wertetabelle, auch mit halben Zahlen
    local c
    for _, x in ipairs(d.points) do if d:cdf(x) <= a * (1 + 1e-12) then c = x else break end end
    return c
  end
  local c = d:quantile(a)
  if d.discrete then
    if d:cdf(c) > a * (1 + 1e-12) then c = c - 1 end
    if c < d.lo then return nil end
  end
  return c
end
local function upper(d, a)
  if d.points then
    local c
    for i = #d.points, 1, -1 do if d:sf(d.points[i] - 1e-6) <= a * (1 + 1e-12) then c = d.points[i] else break end end
    return c
  end
  if not d.discrete then
    -- ueber die obere Flaeche, damit kleine a genau bleiben
    return d:quantile(1 - a)
  end
  local c = d:quantile(1 - a) + 1
  while c > d.lo and d:sf(c - 2) <= a * (1 + 1e-12) do c = c - 1 end
  if c > d.hi then return nil end
  return floor(c)
end
local function upperp(d, x) return d.points and d:sf(x - 1e-6) or d.discrete and d:sf(x - 1) or d:sf(x) end      -- P(X >= x)
local function regionp(d, lo, hi)
  return (lo and d:cdf(lo) or 0) + (hi and upperp(d, hi) or 0)
end

local function setregion(T, o)
  local d, a, s = T.null, o.alpha, T.side
  local c = o.critical
  if type(c) == "table" then
    need(s == "two" and c[1] and c[2] and c[1] < c[2], "critical={a,b} gehoert zu side=two mit a<b")
    T.lo, T.hi = c[1], c[2]
  elseif c == "optimal" then
    need(T.kind == "binomial" and T.p1, "critical=optimal braucht p0 und p1")
    local p, q = T.p0, T.p1
    local k = T.n * log((1 - p) / (1 - q)) / log(q * (1 - p) / (p * (1 - q)))
    -- verworfen wird, wo H1 die groessere Wahrscheinlichkeit hat
    if s == "right" then T.hi = floor(k + 1e-9) + 1 else T.lo = ceil(k - 1e-9) - 1 end
  elseif c then
    need(s ~= "two", "side=two braucht critical={a,b}")
    if s == "right" then T.hi = c else T.lo = c end
  elseif T.kind == "binomial" and o.method == "normal" then
    local mu, sg, h = d.mean, sqrt(d.var), o.correction and 0.5 or 0
    local N = normal(0, 1)
    local z = N:quantile(1 - (s == "two" and a / 2 or a))
    T.z, T.border = z, {}
    if s ~= "left" then T.border.hi = mu + z * sg + h T.hi = ceil(T.border.hi - 1e-9) if T.hi > d.hi then T.hi = nil end end
    if s ~= "right" then T.border.lo = mu - z * sg - h T.lo = floor(T.border.lo + 1e-9) if T.lo < 0 then T.lo = nil end end
  else
    local part = s == "two" and a / 2 or a
    if s ~= "right" then T.lo = lower(d, part) end
    if s ~= "left" then T.hi = upper(d, part) end
  end
end
local function finish(T, o)
  T.level = o.alpha
  setregion(T, o)
  T.alpha = regionp(T.null, T.lo, T.hi)
  if T.alt then
    -- Gegenwahrscheinlichkeit direkt, damit kleine beta genau bleiben
    local d = T.alt
    if not T.hi then T.beta = T.lo and d:sf(T.lo) or 1
    elseif not T.lo then T.beta = d.discrete and d:cdf(T.hi - 1) or d:cdf(T.hi)
    else T.beta = max(0, (d.discrete and d:cdf(T.hi - 1) or d:cdf(T.hi)) - d:cdf(T.lo)) end
  end
  function T.rejects(x) return T.lo ~= nil and x <= T.lo + 1e-9 or T.hi ~= nil and x >= T.hi - 1e-9 end
  if T.x then
    T.rejected = T.rejects(T.x)
    local l, u = T.null:cdf(T.x), upperp(T.null, T.x)
    T.pvalue = T.side == "right" and u or T.side == "left" and l or min(1, 2 * min(l, u))
  end
  return T
end
-- I.finish(T, {alpha=, critical=}): Ablehnungsbereich, Fehler und P-Wert zu T = {null=, side=, x=, kind=}
I.finish = finish
local function sided(o, a, b)
  local s = o.side
  if s == "both" then s = "two" end
  if not s then s = not b and "two" or b > a and "right" or "left" end
  need(s == "two" or s == "left" or s == "right", "side=" .. tostring(s) .. " unbekannt (left, right, two)")
  return s
end

function I.test(o)
  o.alpha = o.alpha or 0.05
  need(o.alpha > 0 and o.alpha < 1, "alpha muss zwischen 0 und 1 liegen")
  if o.counts then return I.chitest(o) end
  local num = function(x) return type(x) == "string" and need(I.value(x), "'" .. tostring(x) .. "' ist keine Zahl") or x end
  local T = { n = o.n }
  if o.p0 then
    need(o.n and o.n >= 1 and floor(o.n) == o.n, "n muss eine natuerliche Zahl sein")
    T.n = floor(o.n)
    T.kind, T.p0, T.p1 = "binomial", num(o.p0), num(o.p1)
    need(T.p0 > 0 and T.p0 < 1 and (not T.p1 or T.p1 > 0 and T.p1 < 1), "p0 und p1 muessen zwischen 0 und 1 liegen")
    T.side = sided(o, T.p0, T.p1)
    T.v0, T.v1, T.x = T.p0, T.p1, o.observed
    T.null, T.alt = binomial(T.n, o.p0), o.p1 and binomial(T.n, o.p1)
    finish(T, o)
    function T.power(p)
      if p <= 0 then return T.rejects(0) and 1 or 0 elseif p >= 1 then return T.rejects(T.n) and 1 or 0 end
      return regionp(binomial(T.n, p), T.lo, T.hi)
    end
    return T
  elseif o.mu0 then
    need(o.n and o.n >= 1, "n fehlt")
    T.v0, T.v1, T.mean = num(o.mu0), num(o.mu1), o.mean
    T.side = sided(o, T.v0, T.v1)
    if o.sigma then
      T.kind, T.sigma, T.se = "normal", num(o.sigma), num(o.sigma) / sqrt(o.n)
      T.null, T.alt, T.x = normal(T.v0, T.se), T.v1 and normal(T.v1, T.se), o.mean
      finish(T, o)
      function T.power(v) return regionp(normal(v, T.se), T.lo, T.hi) end
      return T
    end
    need(o.sd, "sigma (bekannt) oder sd (aus der Stichprobe) fehlt")
    need(o.n >= 2, "der t-Test braucht n >= 2")
    T.kind, T.sd, T.se, T.df = "student", num(o.sd), num(o.sd) / sqrt(o.n), o.n - 1
    T.null = dist("student", "df=" .. g15(T.df))
    if o.mean then T.x = (o.mean - T.v0) / T.se end
    -- ist v der wahre Mittelwert, dann ist t nichtzentral verteilt mit delta = (v - mu0) / (sd / sqrt(n))
    local function shifted(v)
      local dl = (v - T.v0) / T.se
      return dist("student", "df=" .. g15(T.df) .. (dl ~= 0 and ",delta=" .. g15(dl) or "")), dl
    end
    if T.v1 then T.alt, T.delta = shifted(T.v1) end
    finish(T, o)
    function T.power(v) return regionp(shifted(v), T.lo, T.hi) end
    return T
  end
  bad("ein Test braucht p0, mu0 oder counts")
end
I.value = function(s) local Q = require("hhgym-base-rational") local v = Q.parse(s) return v and Q.value(v) or require("hhgym-base").eval(s) end

function I.chitest(o)
  local T = { kind = "chi", side = "right", counts = o.counts, expected = {}, parts = {} }
  local S, x = o.counts, 0
  need(#S >= 2, "counts braucht mindestens zwei Eintraege")
  if type(S[1]) == "table" then
    T.table = true
    local nc, R, C, N = #S[1], {}, {}, 0
    need(nc >= 2, "counts braucht mindestens zwei Spalten")
    for i, r in ipairs(S) do
      need(#r == nc, "alle Zeilen von counts brauchen gleich viele Zahlen")
      for j, v in ipairs(r) do R[i] = (R[i] or 0) + v C[j] = (C[j] or 0) + v N = N + v end
    end
    for i, r in ipairs(S) do
      T.expected[i], T.parts[i] = {}, {}
      for j, v in ipairs(r) do
        local e = R[i] * C[j] / N
        need(e > 0, "eine Zeile oder Spalte von counts ist leer")
        T.expected[i][j], T.parts[i][j] = e, (v - e) ^ 2 / e
        x = x + T.parts[i][j]
      end
    end
    T.rows, T.columns, T.n, T.df = R, C, N, (#S - 1) * (nc - 1)
  else
    local N, w = 0, 0
    for _, v in ipairs(S) do N = N + v end
    local W = o.probabilities
    if not W then W = {} for i = 1, #S do W[i] = 1 / #S end end
    need(#W == #S, "probabilities braucht so viele Eintraege wie counts")
    for _, v in ipairs(W) do w = w + v end
    need(abs(w - 1) < 1e-6, "probabilities ergeben zusammen nicht 1")
    for i, v in ipairs(S) do
      local e = N * W[i]
      need(e > 0, "probabilities muessen positiv sein")
      T.expected[i], T.parts[i] = e, (v - e) ^ 2 / e
      x = x + T.parts[i]
    end
    T.n, T.df, T.weights = N, #S - 1 - (o.estimated or 0), W
    need(T.df >= 1, "zu wenige Klassen")
  end
  T.x = x
  T.null = dist("chi squared", "df=" .. T.df)
  return finish(T, o)
end

------------------------------------------------------------------------
-- 2. Intervalle: { lo, hi, z, level, kind, method, .. }
------------------------------------------------------------------------
local function levels(o)
  local z, level = o.z, o.level
  if z then level = level or 1 - 2 * normal(0, 1):sf(z) else level = level or 0.95 z = I.z(level) end
  return z, level
end
function I.prognosis(o)
  local z, level = levels(o)
  need(o.n and o.p, "das Prognoseintervall braucht n und p")
  local d = binomial(o.n, o.p)
  local mu, sg = d.mean, sqrt(d.var)
  local r = { kind = "prognosis", z = z, level = level, mu = mu, sigma = sg, n = o.n, dist = d, method = o.method or "sigma" }
  if r.method == "sigma" then
    r.lo, r.hi = mu - z * sg, mu + z * sg
    r.a, r.b = max(0, ceil(r.lo - 1e-9)), min(o.n, floor(r.hi + 1e-9))
  elseif r.method == "exact" then
    -- kleinster zu mu symmetrischer Bereich mit mindestens level
    local a, b = floor(mu + 1e-9), ceil(mu - 1e-9)
    if a == b then else if mu - a < b - mu then b = a else a = mu - a > b - mu and b or a end end
    while d:cdf(b) - d:cdf(a - 1) < level * (1 - 1e-12) do
      local u, v = a > 0 and mu - (a - 1) or inf, b < o.n and b + 1 - mu or inf
      if u == inf and v == inf then break end
      if u <= v + 1e-9 then a = a - 1 end
      if v <= u + 1e-9 then b = b + 1 end
    end
    r.lo, r.hi, r.a, r.b = a, b, floor(a), floor(b)
  else bad("method=" .. tostring(o.method) .. " unbekannt (sigma, exact)") end
  r.prob = r.b >= r.a and d:cdf(r.b) - d:cdf(r.a - 1) or 0
  return r
end
function I.confidence(o)
  local z, level = levels(o)
  local n = need(o.n, "n fehlt")
  if o.mean then
    local r = { kind = "mean", level = level, n = n, center = o.mean }
    if o.sigma then r.z, r.s, r.method = z, o.sigma, "normal"
    else
      need(o.sd, "sigma (bekannt) oder sd (aus der Stichprobe) fehlt")
      need(n >= 2, "n muss mindestens 2 sein")
      r.s, r.method = o.sd, "student"
      r.z = o.z or dist("student", "df=" .. g15(n - 1)):quantile((1 + level) / 2)
    end
    local w = r.z * r.s / sqrt(n)
    r.lo, r.hi = o.mean - w, o.mean + w
    return r
  end
  local h = o.h or o.k and o.k / n
  need(h, "das Konfidenzintervall braucht k, h oder mean")
  need(h >= 0 and h <= 1, "der Anteil muss zwischen 0 und 1 liegen")
  local r = { kind = "proportion", z = z, level = level, n = n, center = h, k = o.k, method = o.method or "wilson" }
  if r.method == "wald" then
    local w = z * sqrt(h * (1 - h) / n)
    r.lo, r.hi = h - w, h + w
  elseif r.method == "wilson" then
    local c = z * z / n
    local m, w = (h + c / 2) / (1 + c), sqrt(c * h * (1 - h) + c * c / 4) / (1 + c)
    r.lo, r.hi = h == 0 and 0 or m - w, h == 1 and 1 or m + w
  elseif r.method == "exact" then
    local k = o.k or floor(h * n + 0.5)
    need(abs(k - h * n) < 1e-6 * n, "method=exact braucht eine ganze Trefferzahl k")
    local a = (1 - level) / 2
    r.lo = k == 0 and 0 or dist("beta", "a=" .. g15(k) .. ",b=" .. g15(n - k + 1)):quantile(a)
    r.hi = k == n and 1 or dist("beta", "a=" .. g15(k + 1) .. ",b=" .. g15(n - k)):quantile(1 - a)
    r.k = k
  else bad("method=" .. tostring(o.method) .. " unbekannt (wilson, wald, exact)") end
  return r
end

------------------------------------------------------------------------
-- 3. Stichprobenumfang
------------------------------------------------------------------------
function I.lengthsize(o)
  local z, level = levels(o)
  local L = need(o.length and o.length > 0 and o.length, "length fehlt")
  local p = o.p or 0.5
  local s = o.sigma or sqrt(p * (1 - p))
  local x = (2 * z * s / L) ^ 2
  return { n = ceil(x - 1e-9), exact = x, z = z, level = level, s = s, p = p, length = L }
end
-- kleinstes n, bei dem der Test beide Fehler einhaelt
function I.testsize(o)
  need(o.alpha and o.beta, "alpha und beta fehlen")
  local v0, v1 = I.value(g15(o.p0 or o.mu0)), I.value(g15(o.p1 or o.mu1))
  need(v0 and v1 and v0 ~= v1, "zwei verschiedene Werte p0 und p1 oder mu0 und mu1 noetig")
  local N = normal(0, 1)
  local two = o.side == "two"
  local za, zb = N:quantile(1 - (two and o.alpha / 2 or o.alpha)), N:quantile(1 - o.beta)
  if o.mu0 then
    local x = ((za + zb) * need(o.sigma, "sigma fehlt") / (v1 - v0)) ^ 2
    return { n = ceil(x - 1e-9), exact = x, za = za, zb = zb }
  end
  local x = ((za * sqrt(v0 * (1 - v0)) + zb * sqrt(v1 * (1 - v1))) / (v1 - v0)) ^ 2
  need(x < 2e5, "der noetige Stichprobenumfang ist zu gross")
  local n = x < 3000 and 1 or floor(0.8 * x)
  while true do
    local T = I.test { n = n, p0 = o.p0, p1 = o.p1, alpha = o.alpha, side = o.side }
    if (T.lo or T.hi) and T.beta <= o.beta * (1 + 1e-12) then return { n = n, exact = x, test = T, za = za, zb = zb } end
    n = n + 1
  end
end

return I
