-- hhgym-base-fit.lua -- Verteilungen an Daten anpassen, Guete der Anpassung
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local F = require('hhgym-base-fit')
--   r = F.fit(name, s, {method=, fixed=})   s: Datenreihe aus hhgym-base-statistics, ohne Klassen
--     method = "likelihood" (Vorgabe) oder "moments"; fixed: festgehaltene Angaben, z. B. {n=10}
--     r.d       angepasste Verteilung (hhgym-base-distributions)
--     r.params  { {"mu", 3.2}, {"sigma", 1.1} } geschaetzte Parameter, r.text = "mu=3.2,sigma=1.1"
--     r.loglik, r.aic, r.bic
--   F.given(d, s)                           dasselbe fuer eine vorgegebene Verteilung (params leer)
--   F.names                                 moegliche Verteilungen
--   F.ks(d, s)                              -> D, Stelle      groesster Abstand der Verteilungsfunktionen
--   F.kolmogorov(D, n)                      P-Wert, wenn d ohne die Daten festgelegt wurde
--   F.bootstrap(r, s, trials, rng, o)       P-Wert fuer angepasste Verteilungen durch Simulation
--   F.chi(d, s, {classes=, k=, least=5})    Chi-Quadrat-Anpassungstest: {cells={lo,hi,o,e}}, x, df, p
--   F.points(s), F.band(i, n, level)        geordnete Werte; Schwankungsbereich des i-ten Anteils
-- Fehler werden als Text mit error(.., 0) gemeldet.
local F = {}
local V = require("hhgym-base-distributions")
local S = require("hhgym-base-statistics")
local floor, ceil, abs, sqrt, log, exp, pi, inf = math.floor, math.ceil, math.abs, math.sqrt, math.log, math.exp, math.pi, math.huge
local max, min = math.max, math.min
local function bad(s) error(s, 0) end
local euler = 0.57721566490153286

local function mean(s, f)
  local t = 0
  for i, x in ipairs(s.x) do t = t + s.h[i] * f(x) end
  return t / s.n
end
local function digamma(x)
  local r = 0
  while x < 12 do r = r - 1 / x x = x + 1 end
  local q = 1 / (x * x)
  return r + log(x) - 0.5 / x - q * (1 / 12 - q * (1 / 120 - q * (1 / 252 - q * (1 / 240 - q / 132))))
end
local function trigamma(x)
  local r = 0
  while x < 12 do r = r + 1 / (x * x) x = x + 1 end
  local i = 1 / x
  local q = i * i
  return r + i + q / 2 + q * i * (1 / 6 - q * (1 / 30 - q * (1 / 42 - q / 30)))
end
-- Nullstelle einer monotonen Funktion fuer x > 0
local function root(f, x)
  local a, b = x, x
  local fa = f(a)
  if fa == 0 then return a end
  local fb = fa
  for _ = 1, 200 do
    a, b = a / 1.5, b * 1.5
    fa, fb = f(a), f(b)
    if fa * fb <= 0 then break end
  end
  if not (fa * fb <= 0) then bad("die Schaetzung findet keine Loesung") end
  for _ = 1, 200 do
    local c = (a + b) / 2
    local fc = f(c)
    if fc * fa > 0 then a, fa = c, fc else b = c end
    if b - a < 1e-15 * c then break end
  end
  return (a + b) / 2
end
-- Newton-Verfahren fuer zwei Gleichungen g(u,v) = 0 mit halbierten Schritten
local function newton(g, u, v, ok)
  local a, b = g(u, v)
  for _ = 1, 200 do
    local hu, hv = 1e-6 * max(abs(u), 1e-3), 1e-6 * max(abs(v), 1e-3)
    local a1, b1 = g(u + hu, v)
    local a2, b2 = g(u - hu, v)
    local a3, b3 = g(u, v + hv)
    local a4, b4 = g(u, v - hv)
    local p, q, r, s = (a1 - a2) / (2 * hu), (a3 - a4) / (2 * hv), (b1 - b2) / (2 * hu), (b3 - b4) / (2 * hv)
    local det = p * s - q * r
    if det == 0 or det ~= det then break end
    local du, dv = (a * s - b * q) / det, (b * p - a * r) / det
    local t, done = 1, false
    for _ = 1, 40 do
      local x, y = u - t * du, v - t * dv
      if ok(x, y) then
        local c, d = g(x, y)
        if c * c + d * d < a * a + b * b then u, v, a, b, done = x, y, c, d, true break end
      end
      t = t / 2
    end
    if not done or abs(t * du) < 1e-14 * max(1, abs(u)) and abs(t * dv) < 1e-14 * max(1, abs(v)) then break end
  end
  if a * a + b * b > 1e-12 then bad("die Schaetzung findet keine Loesung") end
  return u, v
end

------------------------------------------------------------------------
-- 1. Schaetzer: est[name](s, moments, fixed) -> { {Name, Wert}, ... }
------------------------------------------------------------------------
local est = {}
local function positive(s, name) if s.min <= 0 then bad(name .. ": alle Werte muessen positiv sein") end end
local function spread(s, name) if s.max <= s.min then bad(name .. ": alle Werte sind gleich") end end
local function whole(s, name) for _, x in ipairs(s.x) do if x ~= floor(x) or x < 0 then bad(name .. ": nur natuerliche Zahlen") end end end
function est.normal(s) spread(s, "normal") return { { "mu", s.mean }, { "sigma", s:sd(0) } } end
function est.exponential(s)
  if s.min < 0 or s.max <= 0 then bad("exponential: keine negativen Werte") end
  return { { "lambda", 1 / s.mean } }
end
function est.poisson(s) whole(s, "poisson") if s.mean == 0 then bad("poisson: nur Nullen") end return { { "lambda", s.mean } } end
function est.geometric(s)
  whole(s, "geometric")
  if s.max == s.min and s.min <= 1 then bad("geometric: alle Werte sind gleich") end
  if s.min >= 1 then return { { "p", 1 / s.mean } } end
  return { { "p", 1 / (1 + s.mean) } }, "count=failures"
end
function est.bernoulli(s)
  if s.min ~= 0 or s.max ~= 1 or #s.x ~= 2 then bad("bernoulli: Werte 0 und 1, beide muessen vorkommen") end
  return { { "p", s.mean } }
end
function est.binomial(s, _, fixed)
  whole(s, "binomial")
  local n = fixed.n or bad("binomial braucht n, z. B. fit={binomial={n=10}}")
  if n < s.max or n ~= floor(n) then bad("binomial: n ist kleiner als der groesste Wert") end
  if s.max == 0 or s.min == n then bad("binomial: p waere 0 oder 1") end
  return { { "p", s.mean / n } }, "n=" .. string.format("%d", floor(n))
end
function est.uniform(s) whole(s, "uniform") return { { "a", s.min }, { "b", s.max } } end
est["continuous uniform"] = function(s, moments)
  spread(s, "continuous uniform")
  if moments then local w = sqrt(3) * s:sd(0) return { { "a", s.mean - w }, { "b", s.mean + w } } end
  return { { "a", s.min }, { "b", s.max } }
end
function est.lognormal(s, moments)
  positive(s, "lognormal") spread(s, "lognormal")
  if moments then
    local v = log(1 + s:variance(0) / s.mean ^ 2)
    return { { "mu", log(s.mean) - v / 2 }, { "sigma", sqrt(v) } }
  end
  local m = mean(s, log)
  return { { "mu", m }, { "sigma", sqrt(mean(s, function(x) return (log(x) - m) ^ 2 end)) } }
end
function est.laplace(s, moments)
  spread(s, "laplace")
  if moments then return { { "mu", s.mean }, { "s", s:sd(0) / sqrt(2) } } end
  local m = s:quantile(0.5)
  return { { "mu", m }, { "s", mean(s, function(x) return abs(x - m) end) } }
end
function est.rayleigh(s, moments)
  if s.min < 0 or s.max <= 0 then bad("rayleigh: keine negativen Werte") end
  return { { "sigma", moments and s.mean * sqrt(2 / pi) or sqrt(mean(s, function(x) return x * x end) / 2) } }
end
function est.maxwell(s, moments)
  if s.min < 0 or s.max <= 0 then bad("maxwell: keine negativen Werte") end
  return { { "sigma", moments and s.mean * sqrt(pi / 8) or sqrt(mean(s, function(x) return x * x end) / 3) } }
end
function est.pareto(s, moments)
  positive(s, "pareto") spread(s, "pareto")
  if moments then
    local q = 1 + sqrt(1 + s.mean ^ 2 / s:variance(0))
    return { { "shape", q }, { "min", s.mean * (q - 1) / q } }
  end
  return { { "shape", 1 / mean(s, function(x) return log(x / s.min) end) }, { "min", s.min } }
end
function est.gamma(s, moments)
  positive(s, "gamma") spread(s, "gamma")
  local k = s.mean ^ 2 / s:variance(0)
  if not moments then
    local c = log(s.mean) - mean(s, log)
    k = (3 - c + sqrt((c - 3) ^ 2 + 24 * c)) / (12 * c)
    for _ = 1, 50 do
      local d = (log(k) - digamma(k) - c) / (1 / k - trigamma(k))
      if d >= k then d = k / 2 end
      k = k - d
      if abs(d) < 1e-14 * k then break end
    end
  end
  return { { "shape", k }, { "scale", s.mean / k } }
end
function est.weibull(s, moments)
  positive(s, "weibull") spread(s, "weibull")
  local cv = s:sd(0) / s.mean
  if moments then
    local k = root(function(k) return exp(V.lgamma(1 + 2 / k) - 2 * V.lgamma(1 + 1 / k)) - 1 - cv * cv end, max(0.2, 1.2 / cv))
    return { { "shape", k }, { "scale", s.mean / exp(V.lgamma(1 + 1 / k)) } }
  end
  local ml, top = mean(s, log), s.max
  local k = root(function(k)
    local a, b = 0, 0
    for i, x in ipairs(s.x) do local w = s.h[i] * (x / top) ^ k a, b = a + w, b + w * log(x) end
    return b / a - 1 / k - ml
  end, max(0.2, 1.2 / cv))
  return { { "shape", k }, { "scale", top * mean(s, function(x) return (x / top) ^ k end) ^ (1 / k) } }
end
function est.gumbel(s, moments)
  spread(s, "gumbel")
  local b = s:sd(0) * sqrt(6) / pi
  if moments then return { { "mu", s.mean - euler * b }, { "beta", b } } end
  local function weights(b)
    local a, c = 0, 0
    for i, x in ipairs(s.x) do local w = s.h[i] * exp(-(x - s.min) / b) a, c = a + w, c + w * x end
    return a, c
  end
  b = root(function(b) local a, c = weights(b) return s.mean - c / a - b end, b)
  return { { "mu", s.min - b * log(weights(b) / s.n) }, { "beta", b } }
end
function est.logistic(s, moments)
  spread(s, "logistic")
  local b = s:sd(0) * sqrt(3) / pi
  if moments then return { { "mu", s.mean }, { "s", b } } end
  local w = s:sd(0)
  local m, c = newton(function(m, c)
    return mean(s, function(x) return math.tanh and math.tanh((x - m) / (2 * c)) or 1 - 2 / (1 + exp((x - m) / c)) end),
      mean(s, function(x) local z = (x - m) / c return z * (1 - 2 / (1 + exp(z))) end) - 1
  end, s:quantile(0.5), b, function(_, c) return c > 1e-6 * w end)
  return { { "mu", m }, { "s", c } }
end
function est.cauchy(s, moments)
  spread(s, "cauchy")
  if moments then bad("cauchy hat keine Momente; method=likelihood") end
  if #s.x < 3 then bad("cauchy braucht mindestens drei verschiedene Werte") end
  local q1, med, q3 = s:quartiles("rank")
  local w = max((q3 - q1) / 2, 1e-3 * (s.max - s.min))
  local m, c = newton(function(m, c)
    return mean(s, function(x) local z = (x - m) / c return z / (1 + z * z) end),
      mean(s, function(x) local z = (x - m) / c return 1 / (1 + z * z) end) - 0.5
  end, med, w, function(_, c) return c > 1e-6 * w end)
  return { { "t", m }, { "s", c } }
end
function est.beta(s, moments)
  if s.min <= 0 or s.max >= 1 then bad("beta: alle Werte muessen zwischen 0 und 1 liegen") end
  spread(s, "beta")
  local m, v = s.mean, s:variance(0)
  local n = m * (1 - m) / v - 1
  local a, b = m * n, (1 - m) * n
  if moments then return { { "a", a }, { "b", b } } end
  local l1, l2 = mean(s, log), mean(s, function(x) return log(1 - x) end)
  a, b = newton(function(a, b) local d = digamma(a + b) return digamma(a) - d - l1, digamma(b) - d - l2 end, a, b, function(a, b) return a > 0 and b > 0 end)
  return { { "a", a }, { "b", b } }
end
F.names = {}
for k in pairs(est) do F.names[k] = true end

------------------------------------------------------------------------
-- 2. Anpassung
------------------------------------------------------------------------
function F.loglik(d, s)
  local t = 0
  for i, x in ipairs(s.x) do
    -- der kleinste Wert ist oft selbst der Rand; Rundung im letzten Bit abfangen
    local f = d:f(x < d.lo and d.lo - x < 1e-12 * abs(x) and d.lo or x > d.hi and x - d.hi < 1e-12 * abs(x) and d.hi or x)
    if not (f > 0) then return -inf end
    t = t + s.h[i] * log(f)
  end
  return t
end
local function rate(r, s)
  local k = #r.params
  r.k, r.n = k, s.n
  r.loglik = F.loglik(r.d, s)
  r.aic, r.bic = 2 * k - 2 * r.loglik, k * log(s.n) - 2 * r.loglik
  return r
end
function F.fit(name, s, o)
  o = o or {}
  local f = est[name] or bad("fit=" .. name .. " gibt es nicht")
  if o.method and o.method ~= "likelihood" and o.method ~= "moments" then bad("method ist likelihood oder moments") end
  if s.n ~= floor(s.n) then bad("die Anpassung braucht ganze Anzahlen") end
  local p, extra = f(s, o.method == "moments", o.fixed or {})
  local T = {}
  for i, e in ipairs(p) do T[i] = e[1] .. "=" .. string.format("%.17g", e[2]) end
  if extra then T[#T + 1] = extra end
  local text = table.concat(T, ",")
  if name:find("uniform") then text = string.format("%.17g..%.17g", p[1][2], p[2][2]) end
  local why
  local d = V.new(name, text, function(t) why = t end) or bad(why or name)
  return rate({ name = name, d = d, params = p, text = text, fitted = true, extra = extra }, s)
end
function F.given(d, s) return rate({ name = d.name, d = d, params = {}, fitted = false }, s) end

------------------------------------------------------------------------
-- 3. Kolmogorow-Smirnow
------------------------------------------------------------------------
function F.ks(d, s)
  local D, at, c = 0, s.x[1], 0
  for i, x in ipairs(s.x) do
    local u = d:cdf(x)
    local l = d.discrete and u - d:f(x) or u
    local a, b = abs(l - c / s.n), nil
    c = c + s.h[i]
    b = abs(c / s.n - u)
    if a > D then D, at = a, x end
    if b > D then D, at = b, x end
  end
  return D, at
end
-- exakt nach Marsaglia, Tsang und Wang (2003), fuer grosse n die Grenzverteilung
function F.kolmogorov(D, n)
  if D <= 0 then return 1 end
  if D >= 1 then return 0 end
  if n > 400 then
    local t, s = (sqrt(n) + 0.12 + 0.11 / sqrt(n)) * D, 0
    if t < 0.2 then return 1 end
    for j = 1, 100 do local e = 2 * (j % 2 == 1 and 1 or -1) * exp(-2 * j * j * t * t) s = s + e if abs(e) < 1e-17 then break end end
    return max(0, min(1, s))
  end
  local k = floor(n * D) + 1
  local m, h = 2 * k - 1, k - n * D
  local H = {}
  for i = 1, m do H[i] = {} for j = 1, m do H[i][j] = i - j + 1 >= 0 and 1 or 0 end end
  for i = 1, m do H[i][1] = H[i][1] - h ^ i H[m][i] = H[m][i] - h ^ (m - i + 1) end
  H[m][1] = H[m][1] + (2 * h - 1 > 0 and (2 * h - 1) ^ m or 0)
  for i = 1, m do for j = 1, m do for g = 1, i - j + 1 do H[i][j] = H[i][j] / g end end end
  local function mul(A, B)
    local C = {}
    for i = 1, m do
      local r, a = {}, A[i]
      for j = 1, m do local t = 0 for l = 1, m do t = t + a[l] * B[l][j] end r[j] = t end
      C[i] = r
    end
    return C
  end
  local R, eR, B, eB, e = nil, 0, H, 0, n
  while e > 0 do
    if e % 2 == 1 then R, eR = R and mul(R, B) or B, eR + eB if R[k][k] > 1e140 then for i = 1, m do local r = {} for j = 1, m do r[j] = R[i][j] * 1e-140 end R[i] = r end eR = eR + 140 end end
    e = e // 2
    if e > 0 then B, eB = mul(B, B), 2 * eB if B[k][k] > 1e140 then for i = 1, m do for j = 1, m do B[i][j] = B[i][j] * 1e-140 end end eB = eB + 140 end end
  end
  local p = R[k][k]
  for i = 1, n do p = p * i / n if p < 1e-140 then p, eR = p * 1e140, eR - 140 end end
  return max(0, min(1, 1 - p * 10.0 ^ eR))
end
-- P-Wert mit geschaetzten Parametern: Stichproben aus der angepassten Verteilung neu anpassen
function F.bootstrap(r, s, trials, rng, o)
  local draw = require("hhgym-base-simulation").sampler(r.d, rng)
  local D, c, t = F.ks(r.d, s), 0, 0
  for _ = 1, trials do
    local X = {}
    for i = 1, s.n do X[i] = draw() end
    local z = S.new(X)
    local ok, q = pcall(F.fit, r.name, z, o)
    if ok then
      t = t + 1
      if F.ks(q.d, z) >= D - 1e-12 then c = c + 1 end
    end
  end
  if t == 0 then bad("die Simulation des P-Werts gelingt nicht") end
  return (c + 1) / (t + 1), t
end

------------------------------------------------------------------------
-- 4. Chi-Quadrat-Anpassungstest
------------------------------------------------------------------------
-- edges: Klassengrenzen; die aeusseren Klassen reichen bis an den Rand des Traegers
function F.chi(d, s, o)
  local C, least, n = {}, (o.least or 5) * (1 - 1e-9), s.n
  if d.discrete and not o.edges then
    local a = d.lo > -inf and d.lo or min(s.min, d:quantile(1e-6))
    local b = max(s.max, d:quantile(1 - 1e-6))
    if b - a > 5000 then bad("zu viele Werte fuer den Chi-Quadrat-Test; classes angeben") end
    local H = {}
    for i, x in ipairs(s.x) do H[x] = s.h[i] end
    for k = floor(a), floor(b) do C[#C + 1] = { lo = k, hi = k, o = H[k] or 0, e = n * d:f(k) } end
    C[#C].e = n * (C[#C].lo > d.lo and d:sf(C[#C].lo - 1) or 1)
    C[#C].hi = d.hi
    if d.lo == -inf then C[1].e, C[1].lo = n * d:cdf(C[1].hi), -inf end
  else
    local E = o.edges
    if not E then            -- gleich wahrscheinliche Klassen
      local k = o.count or max(3, min(floor(n / least + 1e-9), ceil(2 * n ^ 0.4)))
      E = { d.lo }
      for i = 1, k - 1 do E[#E + 1] = d:quantile(i / k) end
      E[#E + 1] = d.hi
    else
      E = table.move(E, 1, #E, 1, {})
      E[1], E[#E] = min(E[1], d.lo), max(E[#E], d.hi)
    end
    local last = 0
    for i = 2, #E do
      -- [a;b), bei stetigen Verteilungen ohne Unterschied; die letzte Klasse mit Rand
      local c = i == #E and 1 or d:cdf(E[i]) - (d.discrete and d:f(E[i]) or 0)
      local e = { lo = E[i - 1], hi = E[i], o = 0, e = n * (c - last) }
      last = c
      for j, x in ipairs(s.x) do if (x >= e.lo or i == 2) and (x < e.hi or i == #E) then e.o = e.o + s.h[j] end end
      C[i - 1] = e
    end
  end
  -- Klassen mit kleinen erwarteten Anzahlen zusammenfassen
  local T = {}
  for _, c in ipairs(C) do
    local l = T[#T]
    if l and l.e < least then l.hi, l.o, l.e = c.hi, l.o + c.o, l.e + c.e else T[#T + 1] = { lo = c.lo, hi = c.hi, o = c.o, e = c.e } end
  end
  while #T > 1 and T[#T].e < least do local l = table.remove(T) local m = T[#T] m.hi, m.o, m.e = l.hi, m.o + l.o, m.e + l.e end
  local x = 0
  for _, c in ipairs(T) do x = x + (c.o - c.e) ^ 2 / c.e end
  local df = #T - 1 - (o.k or 0)
  if df < 1 then bad("Chi-Quadrat-Anpassungstest: zu wenige Klassen mit erwarteter Anzahl ab " .. (o.least or 5)) end
  return { cells = T, x = x, df = df, p = V.new("chi squared", "df=" .. df, bad):sf(x) }
end

------------------------------------------------------------------------
-- 5. Quantil-Quantil-Diagramm
------------------------------------------------------------------------
function F.points(s)
  local X = {}
  for i, x in ipairs(s.x) do for _ = 1, s.h[i] do X[#X + 1] = x end end
  return X
end
-- der i-te von n Anteilen F(X) ist Beta(i, n-i+1)-verteilt
function F.band(i, n, level)
  local d = V.new("beta", "a=" .. i .. ",b=" .. n - i + 1, bad)
  return d:quantile((1 - level) / 2), d:quantile((1 + level) / 2)
end
return F
