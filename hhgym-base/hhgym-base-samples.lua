-- hhgym-base-samples.lua -- Stichproben vergleichen: t-, F-, Vorzeichen- und Rangtests, Varianzanalyse
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local C = require('hhgym-base-samples')
--   T = C.test(kind, {A, B, ..}, o)      A, B: Listen von Zahlen oder Kennzahlen {n=, mean=, sd=} bzw. {n=, k=}
--     kind: z (o.sigma = {s1, s2}), t (gleiche Varianzen), welch, paired, variance (F-Test), proportions,
--           correlation, sign, wilcoxon, mannwhitney, anova, kruskal
--     o.side = left | right | two (Vorgabe), o.alpha = 0.05, o.delta = Unterschied unter H0
--     o.method = auto | exact | normal (Rangtests), o.correction (Stetigkeitskorrektur, Vorgabe true)
--   T.null, T.x, T.pvalue, T.lo, T.hi, T.rejected wie in hhgym-base-inference; T.df, T.df2, T.se, T.diff, T.g
--   paired, sign, wilcoxon: T.D Unterschiede, T.ranks, T.plus, T.minus, T.zeros
--   mannwhitney, kruskal:   T.ranks[i][j], T.R Rangsummen;  anova: T.ssb, T.ssw, T.sst, T.msb, T.msw
--   C.ranks(X)                           Raenge mit Mittel bei gleichen Werten, dazu Summe t^3-t
local C = {}
local V = require("hhgym-base-distributions")
local I = require("hhgym-base-inference")
local Q = require("hhgym-base-rational")
local floor, abs, sqrt, min, max = math.floor, math.abs, math.sqrt, math.min, math.max
local function bad(s) error(s, 0) end
local function dist(name, text) return V.new(name, text, bad) end
local function g17(x) return string.format("%.17g", x) end

function C.stats(X)
  if X.mean or X.k then return X end
  local n, s, r = #X, 0, 0
  for _, x in ipairs(X) do s = s + x end
  local m = s / n
  for _, x in ipairs(X) do r = r + (x - m) ^ 2 end
  return { n = n, mean = m, sd = n > 1 and sqrt(r / (n - 1)) or 0, ss = r, sum = s }
end
function C.ranks(X)
  local I1 = {}
  for i = 1, #X do I1[i] = i end
  table.sort(I1, function(a, b) return X[a] < X[b] or X[a] == X[b] and a < b end)
  local R, ties, i = {}, 0, 1
  while i <= #X do
    local j = i
    while j < #X and abs(X[I1[j + 1]] - X[I1[i]]) <= 1e-12 * max(1, abs(X[I1[i]])) do j = j + 1 end
    for k = i, j do R[I1[k]] = (i + j) / 2 end
    local t = j - i + 1
    ties = ties + t ^ 3 - t
    i = j + 1
  end
  return R, ties
end
-- Verteilung einer Rangsumme: jeder Rang gehoert mit gleicher Wahrscheinlichkeit dazu (size: Anzahl fest)
local function ranksum(R, size)
  local W, total = {}, 0
  for i, r in ipairs(R) do W[i] = floor(2 * r + 0.5) total = total + W[i] end
  local F = {}
  for j = 0, size or 0 do F[j] = { [0] = j == 0 and 1 or 0 } for s = 1, total do F[j][s] = 0 end end
  if size then
    local seen = 0
    for i, w in ipairs(W) do
      seen = seen + w
      for j = min(size, i), 1, -1 do local a, b = F[j], F[j - 1] for s = seen, w, -1 do a[s] = a[s] + b[s - w] end end
    end
    return F[size], total
  end
  local f, seen = F[0], 0
  for _, w in ipairs(W) do
    seen = seen + w
    for s = seen, w, -1 do f[s] = f[s] + f[s - w] end
  end
  return f, total
end
local function tabled(f, total, shift)
  local n, L = 0, {}
  for s = 0, total do n = n + f[s] end
  for s = 0, total do if f[s] > 0 then
    local x = s / 2 - shift
    L[#L + 1] = { x = x == floor(x) and floor(x) or x, p = n < 2 ^ 53 and Q.new(floor(f[s]), floor(n)) or Q.float(f[s] / n) }
  end end
  return V.custom(L)
end
-- Rangsumme mit Normalnaeherung: z mit oder ohne Stetigkeitskorrektur
local function standard(x, mu, sd, correct)
  if sd <= 0 then bad("alle Werte sind gleich, der Test ist nicht moeglich") end
  local d = x - mu
  if correct then d = d > 0 and max(0, d - 0.5) or min(0, d + 0.5) end
  return d / sd
end
local function list(X, what) if X.mean or X.k or #X == 0 then bad(what .. " braucht die einzelnen Werte") end return X end

local make = {}
local function two(S, what) if #S ~= 2 then bad(what .. " braucht zwei Stichproben") end return C.stats(S[1]), C.stats(S[2]) end
local function sized(a, what) if not a.n or not a.mean or not a.sd or a.n < 2 then bad(what .. " braucht n (mindestens 2), mean und sd") end end
function make.z(S, o)
  local a, b = two(S, "der Gauss-Test")
  local s = o.sigma or bad("der Gauss-Test braucht sigma={s1,s2}")
  local s1, s2 = s[1], s[2] or s[1]
  if not a.mean or not b.mean or not a.n or not b.n then bad("der Gauss-Test braucht n und mean") end
  local se = sqrt(s1 * s1 / a.n + s2 * s2 / b.n)
  return { null = dist("normal", "mu=0,sigma=1"), diff = a.mean - b.mean, se = se, s1 = s1, s2 = s2, x = (a.mean - b.mean - o.delta) / se, g = { a, b } }
end
function make.t(S, o)
  local a, b = two(S, "der t-Test") sized(a, "der t-Test") sized(b, "der t-Test")
  local df = a.n + b.n - 2
  local sp = sqrt(((a.n - 1) * a.sd ^ 2 + (b.n - 1) * b.sd ^ 2) / df)
  local se = sp * sqrt(1 / a.n + 1 / b.n)
  if se == 0 then bad("alle Werte sind gleich, der Test ist nicht moeglich") end
  return { null = dist("student", "df=" .. df), df = df, pooled = sp, diff = a.mean - b.mean, se = se, x = (a.mean - b.mean - o.delta) / se, g = { a, b } }
end
function make.welch(S, o)
  local a, b = two(S, "der Welch-Test") sized(a, "der Welch-Test") sized(b, "der Welch-Test")
  local u, v = a.sd ^ 2 / a.n, b.sd ^ 2 / b.n
  if u + v == 0 then bad("alle Werte sind gleich, der Test ist nicht moeglich") end
  local df = (u + v) ^ 2 / (u * u / (a.n - 1) + v * v / (b.n - 1))
  local se = sqrt(u + v)
  return { null = dist("student", "df=" .. g17(df)), df = df, diff = a.mean - b.mean, se = se, x = (a.mean - b.mean - o.delta) / se, g = { a, b } }
end
local function differences(S, what, delta)
  local D = {}
  if #S == 1 then for i, x in ipairs(list(S[1], what)) do D[i] = x - delta end return D end
  if #S ~= 2 then bad(what .. " braucht zwei Stichproben") end
  local A, B = list(S[1], what), list(S[2], what)
  if #A ~= #B then bad(what .. ": beide Stichproben muessen gleich lang sein") end
  -- Rundung im letzten Bit soll keine verschiedenen Unterschiede erzeugen
  for i, x in ipairs(A) do local d = x - B[i] - delta D[i] = tonumber(string.format("%.12g", abs(d) < 1e-12 * max(abs(x), abs(B[i])) and 0 or d)) end
  return D
end
function make.paired(S, o)
  local D = differences(S, "der gepaarte t-Test", 0)
  local d = C.stats(D)
  if d.n < 2 then bad("der gepaarte t-Test braucht mindestens zwei Paare") end
  if d.sd == 0 then bad("alle Unterschiede sind gleich, der Test ist nicht moeglich") end
  return { null = dist("student", "df=" .. d.n - 1), df = d.n - 1, D = D, diff = d.mean, sd = d.sd, n = d.n, se = d.sd / sqrt(d.n), x = (d.mean - o.delta) / (d.sd / sqrt(d.n)), g = { d } }
end
function make.variance(S)
  local a, b = two(S, "der F-Test") if not a.sd or not b.sd then bad("der F-Test braucht n und sd") end
  if a.n < 2 or b.n < 2 or b.sd == 0 then bad("der F-Test braucht mindestens zwei verschiedene Werte je Stichprobe") end
  return { null = dist("fisher", "df1=" .. a.n - 1 .. ",df2=" .. b.n - 1), df = a.n - 1, df2 = b.n - 1, x = (a.sd / b.sd) ^ 2, g = { a, b } }
end
function make.proportions(S, o)
  local a, b = S[1], S[2]
  if #S ~= 2 or not a.k or not b.k or not a.n or not b.n then bad("proportions braucht k={k1,k2} und n={n1,n2}") end
  if a.k > a.n or b.k > b.n then bad("proportions: mehr Treffer als Versuche") end
  local p1, p2, p = a.k / a.n, b.k / b.n, (a.k + b.k) / (a.n + b.n)
  if p <= 0 or p >= 1 then bad("proportions: alle Ergebnisse sind gleich, der Test ist nicht moeglich") end
  local se = sqrt(p * (1 - p) * (1 / a.n + 1 / b.n))
  return { null = dist("normal", "mu=0,sigma=1"), p1 = p1, p2 = p2, p = p, diff = p1 - p2, se = se, x = (p1 - p2) / se, g = { a, b } }
end
function make.correlation(S)
  if #S ~= 2 then bad("correlation braucht zwei Stichproben") end
  local A, B = list(S[1], "correlation"), list(S[2], "correlation")
  if #A ~= #B or #A < 3 then bad("correlation braucht mindestens drei Wertepaare") end
  local r = require("hhgym-base-statistics").pair(A, B).r or bad("die Korrelation ist nicht bestimmt")
  if abs(r) >= 1 then bad("bei r=1 oder r=-1 ist der Test nicht moeglich") end
  return { null = dist("student", "df=" .. #A - 2), df = #A - 2, r = r, n = #A, x = r * sqrt((#A - 2) / (1 - r * r)) }
end
local function nonzero(D)
  local E, plus, zeros = {}, 0, 0
  for _, d in ipairs(D) do if d == 0 then zeros = zeros + 1 else E[#E + 1] = d if d > 0 then plus = plus + 1 end end end
  if #E == 0 then bad("alle Unterschiede sind 0") end
  return E, plus, zeros
end
function make.sign(S, o)
  local D = differences(S, "der Vorzeichentest", o.delta)
  local E, plus, zeros = nonzero(D)
  return { null = dist("binomial", "n=" .. #E .. ",p=1/2"), D = D, n = #E, plus = plus, minus = #E - plus, zeros = zeros, x = plus }
end
function make.wilcoxon(S, o)
  local D = differences(S, "der Wilcoxon-Test", o.delta)
  local E, _, zeros = nonzero(D)
  local A = {}
  for i, d in ipairs(E) do A[i] = abs(d) end
  local R, ties = C.ranks(A)
  local n, plus = #E, 0
  for i, d in ipairs(E) do if d > 0 then plus = plus + R[i] end end
  local T = { D = D, n = n, zeros = zeros, plus = plus, minus = n * (n + 1) / 2 - plus, ties = ties, mu = n * (n + 1) / 4,
    sd = sqrt(n * (n + 1) * (2 * n + 1) / 24 - ties / 48) }
  T.ranks = {}
  local k = 0
  for i, d in ipairs(D) do if d ~= 0 then k = k + 1 T.ranks[i] = R[k] end end
  T.exact = o.method == "exact" or o.method ~= "normal" and n <= 50
  if T.exact then
    if n > 200 then bad("exakt nur bis 200 Paare") end
    T.null, T.x = tabled(select(1, ranksum(R)), n * (n + 1), 0), plus
  else T.null, T.x = dist("normal", "mu=0,sigma=1"), standard(plus, T.mu, T.sd, o.correction) end
  T.w = plus
  return T
end
local function pooledranks(S, what)
  local Z, at = {}, {}
  for i, X in ipairs(S) do for j, x in ipairs(list(X, what)) do Z[#Z + 1] = x at[#at + 1] = { i, j } end end
  local R, ties = C.ranks(Z)
  local P, sums = {}, {}
  for i = 1, #S do P[i], sums[i] = {}, 0 end
  for k, e in ipairs(at) do P[e[1]][e[2]] = R[k] sums[e[1]] = sums[e[1]] + R[k] end
  return P, sums, R, ties
end
function make.mannwhitney(S, o)
  if #S ~= 2 then bad("der Mann-Whitney-Test braucht zwei Stichproben") end
  local X = S
  if o.delta ~= 0 then X = { {}, S[2] } for i, x in ipairs(list(S[1], "der Mann-Whitney-Test")) do X[1][i] = x - o.delta end end
  local P, sums, R, ties = pooledranks(X, "der Mann-Whitney-Test")
  local a, b = #S[1], #S[2]
  local N = a + b
  local T = { ranks = P, R = sums, ties = ties, n1 = a, n2 = b, mu = a * b / 2, sd = sqrt(a * b / 12 * (N + 1 - ties / (N * (N - 1)))) }
  T.u1 = sums[1] - a * (a + 1) / 2
  T.u2 = a * b - T.u1
  T.exact = o.method == "exact" or o.method ~= "normal" and N <= 50
  if T.exact then
    if N > 100 then bad("exakt nur bis zusammen 100 Werte") end
    T.null, T.x = tabled(select(1, ranksum(R, a)), N * (N + 1), a * (a + 1) / 2), T.u1
  else T.null, T.x = dist("normal", "mu=0,sigma=1"), standard(T.u1, T.mu, T.sd, o.correction) end
  T.w = T.u1
  return T
end
function make.anova(S)
  if #S < 2 then bad("die Varianzanalyse braucht mindestens zwei Gruppen") end
  local G, N, sum = {}, 0, 0
  for i, X in ipairs(S) do
    local g = C.stats(X) G[i] = g
    if not g.mean or not g.n or not g.sd then bad("die Varianzanalyse braucht n, mean und sd je Gruppe") end
    g.ss = g.ss or (g.n - 1) * g.sd ^ 2
    N, sum = N + g.n, sum + g.n * g.mean
  end
  local m, b, w = sum / N, 0, 0
  for _, g in ipairs(G) do b, w = b + g.n * (g.mean - m) ^ 2, w + g.ss end
  local d1, d2 = #G - 1, N - #G
  if d2 < 1 or w <= 0 then bad("die Varianzanalyse braucht Streuung innerhalb der Gruppen") end
  local T = { g = G, n = N, mean = m, ssb = b, ssw = w, sst = b + w, df = d1, df2 = d2, msb = b / d1, msw = w / d2 }
  T.x, T.null, T.side, T.eta = T.msb / T.msw, dist("fisher", "df1=" .. d1 .. ",df2=" .. d2), "right", b / (b + w)
  return T
end
function make.kruskal(S)
  if #S < 2 then bad("der Kruskal-Wallis-Test braucht mindestens zwei Gruppen") end
  local P, sums, _, ties = pooledranks(S, "der Kruskal-Wallis-Test")
  local N, h = 0, 0
  for i, X in ipairs(S) do N = N + #X h = h + sums[i] ^ 2 / #X end
  local c = 1 - ties / (N ^ 3 - N)
  if c <= 0 then bad("alle Werte sind gleich, der Test ist nicht moeglich") end
  local raw = 12 / (N * (N + 1)) * h - 3 * (N + 1)
  return { null = dist("chi squared", "df=" .. #S - 1), ranks = P, R = sums, n = N, df = #S - 1, side = "right", raw = raw, ties = ties, correct = c, x = raw / c }
end
C.kinds = {}
for k in pairs(make) do C.kinds[k] = true end

function C.test(kind, S, o)
  local f = make[kind] or bad("test=" .. tostring(kind) .. " unbekannt")
  for _, X in ipairs(S) do if not X.n and #X == 0 then bad("eine Stichprobe ist leer") end end
  local p = { alpha = o.alpha or 0.05, delta = o.delta or 0, sigma = o.sigma, method = o.method or "auto", correction = o.correction ~= false }
  if p.alpha <= 0 or p.alpha >= 1 then bad("alpha muss zwischen 0 und 1 liegen") end
  local side = o.side or "two"
  if side ~= "left" and side ~= "right" and side ~= "two" then bad("side=" .. tostring(side) .. " unbekannt (left, right, two)") end
  local T = f(S, p)
  T.kind, T.side, T.delta = kind, T.side or side, p.delta
  I.finish(T, p)
  -- Unterschied der Mittelwerte: Vertrauensbereich zum selben Niveau
  if T.se and T.diff and kind ~= "proportions" then
    local q = T.null:quantile(1 - p.alpha / 2)
    T.interval = { T.diff - q * T.se, T.diff + q * T.se, q = q }
  elseif kind == "proportions" then
    local q = T.null:quantile(1 - p.alpha / 2)
    local se = sqrt(T.p1 * (1 - T.p1) / T.g[1].n + T.p2 * (1 - T.p2) / T.g[2].n)
    T.interval = { T.diff - q * se, T.diff + q * se, q = q }
  end
  return T
end
return C
