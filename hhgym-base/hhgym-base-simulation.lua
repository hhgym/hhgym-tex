-- hhgym-base-simulation.lua -- Zufallsversuche simulieren
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local S = require('hhgym-base-simulation')
--   draw = S.sampler(d, rng)                   d wie in hhgym-base-distributions; draw() zieht einen Wert
--   S.binomial(n, p, rng)                      Trefferzahl aus n einzelnen Versuchen
--   S.walk(steps, rng, p, dim)                 Irrfahrt: Liste der Orte {x} oder {x,y}, ab dem Start
--   S.buffon(needles, len, dist, rng)          Nadeln {y, winkel, hit=}, dazu die Zahl der Treffer
--   S.buffonprob(len, dist)                    Trefferwahrscheinlichkeit (auch lange Nadeln)
--   S.monty(trials, doors, open, switch, rng)  Ziegenproblem: Liste true/false
--   S.montyprob(doors, open, switch)           -> Zaehler, Nenner
--   S.birthday(people, days)                   P(mindestens ein gemeinsamer Geburtstag)
--   S.birthdaytrial(people, days, rng)         true, wenn zwei am selben Tag
--   S.collector(n, rng)                        Kaeufe bis zur vollstaendigen Sammlung
--   S.collectordist(n, max)                    {[k]=P(T=k)}; S.collectormean(n), S.collectorvar(n)
--   S.sumdist(values, probs, n)                Verteilung der Summe als sortierte Liste {x, p}
--   S.stats(list)                              -> Mittelwert, Standardabweichung (n-1)
-- rng ist ein Generator aus hhgym-base-num: N.rng(seed). Gleicher Startwert, gleiche Folge.
local S = {}
local floor, abs, sqrt, pi, inf = math.floor, math.abs, math.sqrt, math.pi, math.huge
local max, min, sin, cos = math.max, math.min, math.sin, math.cos

-- Umkehrung der Verteilungsfunktion mit Tabelle; in den Raendern genau ueber d:quantile
function S.sampler(d, rng)
  local X, F = {}, {}
  if d.discrete then
    local a, b
    if d.points then for i, x in ipairs(d.points) do X[i] = x end
    else
      a = d.lo > -inf and d.hi - d.lo <= 5000 and d.lo or d:quantile(1e-9)
      b = d.hi < inf and d.hi - d.lo <= 5000 and d.hi or d:quantile(1 - 1e-9)
      if d.hi == inf and b - a > 20000 then b = a + 20000 end      -- lange Auslaeufer: dahinter ueber d:quantile
      if b - a > 200000 then error("die Verteilung hat zu viele Werte zum Ziehen", 0) end
      for k = a, b do X[#X + 1] = floor(k) end
    end
    for i, x in ipairs(X) do F[i] = d:cdf(x) end
    local n = #X
    return function()
      local u = rng.uniform()
      if u > F[n] or a and a > d.lo and u <= F[1] then return d:quantile(u) end
      local lo, hi = 1, n                       -- kleinstes i mit F[i] >= u
      while lo < hi do
        local m = (lo + hi) // 2
        if F[m] >= u then hi = m else lo = m + 1 end
      end
      return X[lo]
    end
  end
  local a = d.lo > -inf and d.lo or d:quantile(1e-4)
  local b = d.hi < inf and d.hi or d:quantile(1 - 1e-4)
  local ql, qh = d:quantile(1e-4), d:quantile(1 - 1e-4)
  a, b = max(a, ql), min(b, qh)
  -- Tabelle so fein, dass die Strecke hoechstens 1e-5 abweicht
  local function refine(x1, f1, x2, f2, depth)
    local x = (x1 + x2) / 2
    local f = d:cdf(x)
    if depth < 40 and abs(f - (f1 + f2) / 2) > 1e-5 then
      refine(x1, f1, x, f, depth + 1)
      refine(x, f, x2, f2, depth + 1)
    else X[#X + 1], F[#F + 1] = x2, f2 end
  end
  X[1], F[1] = a, d:cdf(a)
  for i = 1, 200 do
    local x = a + (b - a) * i / 200
    refine(X[#X], F[#F], x, d:cdf(x), 1)
  end
  local n = #X - 1
  return function()
    local u = rng.uniform()
    if u <= F[1] or u >= F[n + 1] then return d:quantile(u) end
    local lo, hi = 1, n + 1
    while hi - lo > 1 do
      local m = (lo + hi) // 2
      if F[m] >= u then hi = m else lo = m end
    end
    local w = F[hi] - F[lo]
    return X[lo] + (w > 0 and (u - F[lo]) / w or 0.5) * (X[hi] - X[lo])
  end
end
function S.binomial(n, p, rng)
  local k = 0
  for _ = 1, n do if rng.uniform() < p then k = k + 1 end end
  return k
end
function S.stats(L)
  local s, r, n = 0, 0, #L
  for _, x in ipairs(L) do s = s + x end
  local m = s / n
  for _, x in ipairs(L) do r = r + (x - m) ^ 2 end
  return m, n > 1 and sqrt(r / (n - 1)) or 0
end

function S.walk(steps, rng, p, dim)
  local x, y = 0, 0
  local T = { { 0, 0 } }
  for i = 1, steps do
    if dim == 2 then
      local k = rng.int(1, 4)
      if k == 1 then x = x + 1 elseif k == 2 then x = x - 1 elseif k == 3 then y = y + 1 else y = y - 1 end
    else x = x + (rng.uniform() < p and 1 or -1) end
    T[i + 1] = { x, y }
  end
  return T
end

-- Abstand der Mitte zur naechsten unteren Linie in [0, dist), Winkel in [0, pi)
function S.buffon(needles, len, dist, rng)
  local T, hits = {}, 0
  for i = 1, needles do
    local y, w = rng.uniform(0, dist), rng.uniform(0, pi)
    local h = len / 2 * sin(w)
    local hit = y - h <= 0 or y + h >= dist
    if hit then hits = hits + 1 end
    T[i] = { y, w, hit = hit }
  end
  return T, hits
end
function S.buffonprob(l, d)
  if l <= d then return 2 * l / (pi * d) end
  return 2 / pi * math.acos(d / l) + 2 * l / (pi * d) * (1 - sqrt(1 - (d / l) ^ 2))
end

function S.monty(trials, doors, open, switch, rng)
  local T = {}
  for i = 1, trials do
    local car, first = rng.int(1, doors), rng.int(1, doors)
    if not switch then T[i] = car == first
    else
      -- der Spielleiter oeffnet open Tueren mit Ziegen, gewechselt wird auf eine der uebrigen
      local goats = {}
      for k = 1, doors do if k ~= car and k ~= first then goats[#goats + 1] = k end end
      local shut = {}
      for k = 1, doors do if k ~= first then shut[k] = true end end
      for _ = 1, open do shut[table.remove(goats, rng.int(1, #goats))] = nil end
      local rest = {}
      for k = 1, doors do if shut[k] then rest[#rest + 1] = k end end
      T[i] = rest[rng.int(1, #rest)] == car
    end
  end
  return T
end
function S.montyprob(doors, open, switch)
  if not switch then return 1, doors end
  return doors - 1, doors * (doors - 1 - open)
end

function S.birthday(people, days)
  local q = 1
  for i = 0, people - 1 do q = q * max(0, days - i) / days end
  return 1 - q
end
function S.birthdaytrial(people, days, rng)
  local seen = {}
  for _ = 1, people do
    local d = rng.int(1, days)
    if seen[d] then return true end
    seen[d] = true
  end
  return false
end

function S.collector(n, rng)
  local seen, k, c = {}, 0, 0
  while c < n do
    k = k + 1
    local x = rng.int(1, n)
    if not seen[x] then seen[x] = true c = c + 1 end
  end
  return k
end
-- Markow-Kette ueber die Zahl der verschiedenen Bilder
function S.collectordist(n, last)
  local P, T = { [0] = 1 }, {}
  for j = 1, n do P[j] = 0 end
  for k = 1, last do
    local new = P[n - 1] * 1 / n
    T[k] = new
    for j = n - 1, 1, -1 do P[j] = P[j] * j / n + P[j - 1] * (n - j + 1) / n end
    P[0] = 0
  end
  return T
end
function S.collectormean(n) local s = 0 for i = 1, n do s = s + n / i end return s end
function S.collectorvar(n) local s = 0 for i = 1, n do s = s + (1 - i / n) / (i / n) ^ 2 end return s end

function S.sumdist(values, probs, n)
  local T = { [0] = { 0, 1 } }
  local function key(x) return floor(x * 1e6 + 0.5) end
  for _ = 1, n do
    local U, c = {}, 0
    for _, e in pairs(T) do
      for i, v in ipairs(values) do
        local x = e[1] + v
        local k = key(x)
        if U[k] then U[k][2] = U[k][2] + e[2] * probs[i]
        else c = c + 1 U[k] = { x, e[2] * probs[i] } end
      end
    end
    if c > 20000 then error("die Summe hat zu viele verschiedene Werte", 0) end
    T = U
  end
  local L = {}
  for _, e in pairs(T) do L[#L + 1] = e end
  table.sort(L, function(a, b) return a[1] < b[1] end)
  return L
end
return S
