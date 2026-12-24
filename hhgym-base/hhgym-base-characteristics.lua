-- hhgym-base-characteristics.lua -- Kenngroessen und erzeugende Funktionen von Zufallsgroessen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local C = require('hhgym-base-characteristics')      d: Verteilung aus hhgym-base-distributions
--   C.mean(d), C.var(d), C.sd(d), C.cv(d), C.skewness(d), C.kurtosis(d), C.excess(d)
--   C.mode(d)            nil: nicht eindeutig
--   C.moment(d, k)       E(X^k) fuer k = 1..4
--   C.entropy(d)         Entropie in nat (stetig: differentielle Entropie)
--   C.mgf(d, t), C.pgf(d, z), C.cf(d, t) -> Realteil, Imaginaerteil
--   C.domain(d)          groesstes t0, so dass E(e^(tX)) fuer 0 <= t < t0 existiert (0: nur t <= 0;
--                        -1: nur t = 0)
--   C.symbols(d)         Formeln in LaTeX: point, cdf, mean, var, cv, skewness, excess, mode, median,
--                        entropy, mgf, pgf, cf (soweit es eine geschlossene Formel gibt)
-- Werte: Zahl, math.huge (unendlich) oder nil (gibt es nicht)
local C = {}
local V = require("hhgym-base-distributions")
local abs, exp, log, sqrt, pi, inf, floor = math.abs, math.exp, math.log, math.sqrt, math.pi, math.huge, math.floor
local cos, sin, atan, max, min = math.cos, math.sin, math.atan, math.max, math.min
local lgamma, quad, zeta = V.lgamma, V.quad, V.zeta

------------------------------------------------------------------------
-- 1. Komplexe Zahlen
------------------------------------------------------------------------
local Z = {}
Z.__index = Z
local function z(re, im) return setmetatable({ re, im or 0 }, Z) end
local function lift(a) return type(a) == "number" and z(a) or a end
function Z.__add(a, b) a, b = lift(a), lift(b) return z(a[1] + b[1], a[2] + b[2]) end
function Z.__sub(a, b) a, b = lift(a), lift(b) return z(a[1] - b[1], a[2] - b[2]) end
function Z.__mul(a, b) a, b = lift(a), lift(b) return z(a[1] * b[1] - a[2] * b[2], a[1] * b[2] + a[2] * b[1]) end
function Z.__div(a, b)
  a, b = lift(a), lift(b)
  local n = b[1] * b[1] + b[2] * b[2]
  return z((a[1] * b[1] + a[2] * b[2]) / n, (a[2] * b[1] - a[1] * b[2]) / n)
end
function Z.__unm(a) return z(-a[1], -a[2]) end
local function size(a) return sqrt(a[1] * a[1] + a[2] * a[2]) end
local function cexp(a) a = lift(a) local e = exp(a[1]) return z(e * cos(a[2]), e * sin(a[2])) end
local function clog(a) a = lift(a) return z(log(size(a)), atan(a[2], a[1])) end
local function cpow(a, k) a = lift(a) if size(a) == 0 then return z(k == 0 and 1 or 0) end return cexp(clog(a) * k) end
-- Integral einer komplexen Funktion
local function cquad(f, a, b, c)
  local memo = {}
  local function g(x) local v = memo[x] if not v then v = lift(f(x)) memo[x] = v end return v end
  return z(quad(function(x) return g(x)[1] end, a, b, c), quad(function(x) return g(x)[2] end, a, b, c))
end

------------------------------------------------------------------------
-- 2. Erwartungswert einer Funktion
------------------------------------------------------------------------
-- diskret: Summe; stetig: Integral, geteilt am Median und am Modus
local function expect(d, g, more, scale)
  local s = 0
  if d.points then for _, x in ipairs(d.points) do s = s + g(x) * d:f(x) end return s end
  if d.discrete then
    local c = floor(d.mode or d.mean or d.lo)
    for k = c, d.hi == inf and c + 5000000 or d.hi do
      local p = d:f(k)
      s = s + g(k) * p
      if p < 1e-22 and (p == 0 or k > c + 10) then break end
    end
    for k = c - 1, d.lo, -1 do
      local p = d:f(k)
      s = s + g(k) * p
      if p == 0 or p < 1e-22 and k < c - 10 then break end
    end
    return s
  end
  local q1, q2, q3 = d:quantile(0.25), d:quantile(0.5), d:quantile(0.75)
  local w = q3 - q1
  local cuts = { d.lo }
  for _, x in ipairs { q1 - 3 * w, q1, d.mode or q2, q2, q3, q3 + 3 * w } do cuts[#cuts + 1] = x end
  if d.c then cuts[#cuts + 1] = d.c end
  for _, x in ipairs(more or {}) do cuts[#cuts + 1] = x end
  cuts[#cuts + 1] = d.hi
  table.sort(cuts)
  local function f(x) local p = d:f(x) if p == 0 or p == inf then return 0 end return g(x) * p end
  for i = 2, #cuts do
    local a, b = cuts[i - 1], cuts[i]
    if a >= d.lo and b <= d.hi and b > a then s = s + quad(f, a, b, scale or w) end
  end
  return s
end
C.expect = expect

------------------------------------------------------------------------
-- 3. Momente
------------------------------------------------------------------------
local function infinite(d, k) return d.infinite and d.infinite[k] and inf or nil end
function C.mean(d) return d.mean or infinite(d, "mean") end
function C.var(d) return d.var or infinite(d, "var") end
function C.sd(d) local v = C.var(d) return v and sqrt(v) end
function C.cv(d)
  local m, s = C.mean(d), C.sd(d)
  if not m or not s or m == 0 or m == inf then return nil end
  return s / m
end
-- aus Momenten um 0: Schiefe, Exzess; true: unendlich
local function central(r)
  local m, v = r[1], r[2] - r[1] ^ 2
  local a = r[3] and (r[3] - 3 * m * r[2] + 2 * m ^ 3) / v ^ 1.5
  local b = r[4] and (r[4] - 4 * m * r[3] + 6 * m * m * r[2] - 3 * m ^ 4) / v ^ 2 - 3
  return a, b
end
-- Modus; bei eigenen Dichten und der nichtzentralen t-Verteilung gesucht. nil: nicht eindeutig
function C.mode(d)
  if d.mode or d.discrete or d.name ~= "density" and d.name ~= "noncentral student" then return d.mode end
  local a, b = d.lo, d.hi
  if a == -inf then a = d:quantile(0.02) end
  if b == inf then b = d:quantile(0.98) end
  local best, at = -1, a
  local h = (b - a) / 200
  for i = 0, 200 do local y = d:f(a + i * h) if y > best * (1 + 1e-12) then best, at = y, a + i * h end end
  local l, r = max(a, at - h), min(b, at + h)
  for _ = 1, 60 do
    local x, y = l + (r - l) / 3, r - (r - l) / 3
    if d:f(x) < d:f(y) then l = x else r = y end
  end
  return (l + r) / 2
end
local shape = {}                     -- d -> Schiefe, Exzess
function shape.binomial(d) local q, v = 1 - d.p, d.var return (q - d.p) / sqrt(v), (1 - 6 * d.p * q) / v end
shape.bernoulli = shape.binomial
shape["negative binomial"] = function(d)
  local p, r = d.p, d.r
  return (2 - p) / sqrt(r * (1 - p)), 6 / r + p * p / (r * (1 - p))
end
shape.geometric = shape["negative binomial"]
function shape.poisson(d) return 1 / sqrt(d.lambda), 1 / d.lambda end
function shape.uniform(d) local m = d.m return 0, -6 * (m * m + 1) / (5 * (m * m - 1)) end
function shape.logarithmic(d)
  local p, k = d.p, d.factor * d.p
  local q = 1 - p
  return central { k / q, k / q ^ 2, k * (1 + p) / q ^ 3, k * (1 + 4 * p + p * p) / q ^ 4 }
end
function shape.zipf(d)
  if d.N then return nil end
  local s, r = d.s, {}
  for i = 1, 4 do if s > i + 1 then r[i] = zeta(s - i) / d.norm end end
  if not r[2] then return nil, nil, true end
  local a, b = central(r)
  return a or inf, b or inf, true
end
shape["continuous uniform"] = function() return 0, -6 / 5 end
function shape.normal() return 0, 0 end
function shape.exponential() return 2, 6 end
function shape.gamma(d) return 2 * sqrt(d.var) / d.mean, 6 * d.var / d.mean ^ 2 end
shape["chi squared"] = shape.gamma
function shape.beta(d)
  local a, b = d.a, d.b
  local n = a + b
  return 2 * (b - a) * sqrt(n + 1) / ((n + 2) * sqrt(a * b)), 6 * ((a - b) ^ 2 * (n + 1) - a * b * (n + 2)) / (a * b * (n + 2) * (n + 3))
end
function shape.student(d)
  local n = d.df
  return n > 3 and 0 or nil, n > 4 and 6 / (n - 4) or n > 2 and inf or nil, true
end
shape["noncentral student"] = function(d)
  local n, r = d.df, d.raw
  if n <= 2 then return nil, nil, true end
  local a, b = central(r)
  return a, b or inf, true
end
function shape.fisher(d)
  local a, b = d.df1, d.df2
  local s, k
  if b > 6 then s = (2 * a + b - 2) * sqrt(8 * (b - 4)) / ((b - 6) * sqrt(a * (a + b - 2))) elseif b > 4 then s = inf end
  if b > 8 then k = 12 * (a * (5 * b - 22) * (a + b - 2) + (b - 4) * (b - 2) ^ 2) / (a * (b - 6) * (b - 8) * (a + b - 2)) elseif b > 4 then k = inf end
  return s, k, true
end
function shape.triangular(d)
  local a, b, c = d.a, d.b, d.c
  return sqrt(2) * (a + b - 2 * c) * (2 * a - b - c) * (a - 2 * b + c) / (5 * (18 * d.var) ^ 1.5), -3 / 5
end
function shape.lognormal(d)
  local w = exp(d.sigma ^ 2)
  return (w + 2) * sqrt(w - 1), w ^ 4 + 2 * w ^ 3 + 3 * w * w - 6
end
function shape.laplace() return 0, 3 end
function shape.rayleigh() return 2 * sqrt(pi) * (pi - 3) / (4 - pi) ^ 1.5, -(6 * pi ^ 2 - 24 * pi + 16) / (4 - pi) ^ 2 end
function shape.maxwell() return 2 * sqrt(2) * (16 - 5 * pi) / (3 * pi - 8) ^ 1.5, 4 * (40 * pi - 96 - 3 * pi ^ 2) / (3 * pi - 8) ^ 2 end
function shape.gumbel() return 12 * sqrt(6) * zeta(3) / pi ^ 3, 12 / 5 end
function shape.logistic() return 0, 6 / 5 end
function shape.weibull(d)
  if d.shape > 5 then return nil end           -- Ausloeschung: numerisch
  local r = {}
  for i = 1, 4 do r[i] = exp(lgamma(1 + i / d.shape)) end
  return central(r)
end
function shape.pareto(d)
  local a = d.shape
  local s, k
  if a > 3 then s = 2 * (1 + a) / (a - 3) * sqrt((a - 2) / a) elseif a > 2 then s = inf end
  if a > 4 then k = 6 * (a ^ 3 + a * a - 6 * a - 2) / (a * (a - 3) * (a - 4)) elseif a > 2 then k = inf end
  return s, k, true
end
function shape.cauchy() return nil, nil, true end
shape["bose einstein"] = function(d) return central(d.raw) end
function shape.vasicek(d)
  local s = sqrt(d.var)
  return V.gaussmean(function(u) return ((d.at(u) - d.p) / s) ^ 3 end), V.gaussmean(function(u) return ((d.at(u) - d.p) / s) ^ 4 end) - 3
end
local cache = setmetatable({}, { __mode = "k" })
local function both(d)
  local e = cache[d]
  if e then return e[1], e[2] end
  local s, k, final
  if d.var and d.var <= 1e-300 then final = true            -- nur ein Wert
  elseif shape[d.name] then s, k, final = shape[d.name](d) end
  if not final and d.mean and d.var and not (s and k) then
    local m, g = d.mean, sqrt(d.var)
    s = expect(d, function(x) return ((x - m) / g) ^ 3 end)
    k = expect(d, function(x) return ((x - m) / g) ^ 4 end) - 3
    if abs(s) < 1e-13 then s = 0 end
  end
  cache[d] = { s, k }
  return s, k
end
function C.skewness(d) return (both(d)) end
function C.excess(d) local _, k = both(d) return k end
function C.kurtosis(d) local _, k = both(d) return k and k + 3 end
function C.moment(d, k)
  if k == 0 then return 1 end
  if k ~= 1 and k ~= 2 and k ~= 3 and k ~= 4 then return nil, "k muss 1, 2, 3 oder 4 sein" end
  if d.points then return expect(d, function(x) return x ^ k end) end
  local m, v = C.mean(d), C.var(d)
  if k == 1 then return m end
  if m == inf then return inf end
  if not m or not v then return nil end
  if v == inf then return (k == 2 or k == 4 or d.lo >= 0) and inf or nil end
  if k == 2 then return v + m * m end
  if v <= 1e-300 then return m ^ k end
  local s, e = both(d)
  if s == inf then return inf end
  if not s then return k == 4 and e == inf and inf or nil end
  local m3 = s * v ^ 1.5
  if k == 3 then return m3 + 3 * m * v + m ^ 3 end
  if not e or e == inf then return e end
  return (e + 3) * v * v + 4 * m * m3 + 6 * m * m * v + m ^ 4
end

------------------------------------------------------------------------
-- 4. Entropie
------------------------------------------------------------------------
local euler = 0.57721566490153286
local entropy = {}
entropy["continuous uniform"] = function(d) return log(d.b - d.a) end
function entropy.uniform(d) return log(d.m) end
function entropy.normal(d) return 0.5 * log(2 * pi * d.sigma ^ 2) + 0.5 end
function entropy.exponential(d) return 1 - log(d.lambda) end
function entropy.triangular(d) return 0.5 + log((d.b - d.a) / 2) end
function entropy.lognormal(d) return d.mu + 0.5 + 0.5 * log(2 * pi) + log(d.sigma) end
function entropy.laplace(d) return 1 + log(2 * d.s) end
function entropy.rayleigh(d) return 1 + log(d.sigma / sqrt(2)) + euler / 2 end
function entropy.maxwell(d) return log(d.sigma * sqrt(2 * pi)) + euler - 0.5 end
function entropy.gumbel(d) return log(d.beta) + euler + 1 end
function entropy.logistic(d) return log(d.s) + 2 end
function entropy.weibull(d) return euler * (1 - 1 / d.shape) + log(d.scale / d.shape) + 1 end
function entropy.pareto(d) return log(d.min / d.shape) + 1 / d.shape + 1 end
function entropy.cauchy(d) return log(4 * pi * d.s) end
function entropy.zipf(d)
  if d.N then return nil end
  -- sum ln(k) k^-s = -zeta'(s)
  local s, h = d.s, 1e-3 * min(1, d.s - 1)
  local dz = (8 * (zeta(s + h) - zeta(s - h)) - (zeta(s + 2 * h) - zeta(s - 2 * h))) / (12 * h)
  return -s * dz / d.norm + log(d.norm)
end
function C.entropy(d)
  local f = entropy[d.name]
  local v = f and f(d)
  if v then return v end
  -- ln f nahe den Raendern unschaedlich: x ln x -> 0
  return expect(d, function(x) local p = d:f(x) return p > 0 and p < inf and -log(p) or 0 end)
end

------------------------------------------------------------------------
-- 5. Erzeugende und charakteristische Funktion
------------------------------------------------------------------------
-- E(e^(sX)) fuer komplexes s; nur wo es eine geschlossene Form gibt
local E = {}
-- (e^w - 1) / w
local function phi1(w)
  if size(w) < 1e-2 then return 1 + w * (0.5 + w * (1 / 6 + w * (1 / 24 + w * (1 / 120 + w * (1 / 720))))) end
  return (cexp(w) - 1) / w
end
-- diskret ueber G(z) = E(z^X)
local G = {}
function G.binomial(d, u) return cpow(1 - d.p + d.p * u, d.n) end
G.bernoulli = G.binomial
G["negative binomial"] = function(d, u) return cpow(d.p * u / (1 - (1 - d.p) * u), d.r) * cpow(u, -d.shift) end
G.geometric = G["negative binomial"]
function G.poisson(d, u) return cexp(d.lambda * (u - 1)) end
function G.logarithmic(d, u) return clog(1 - d.p * u) / log(1 - d.p) end
function G.uniform(d, u)
  if d.m <= 60 then local s = z(0) for k = d.lo, d.hi do s = s + cpow(u, k) end return s / d.m end
  if size(u - 1) < 1e-9 then return cpow(u, (d.lo + d.hi) / 2) end
  return cpow(u, d.lo) * (1 - cpow(u, d.m)) / (1 - u) / d.m
end
E["continuous uniform"] = function(d, s) return cexp(s * d.a) * phi1(s * (d.b - d.a)) end
function E.normal(d, s) return cexp(s * d.mu + s * s * (d.sigma ^ 2 / 2)) end
function E.exponential(d, s) return d.lambda / (d.lambda - s) end
function E.gamma(d, s) return cpow(1 - s * (d.var / d.mean), -d.mean ^ 2 / d.var) end
E["chi squared"] = E.gamma
function E.laplace(d, s) return cexp(s * d.mu) / (1 - s * s * d.s ^ 2) end
-- fuer negative reelle s heben sich grosse Terme auf, dann wird numerisch integriert
function E.rayleigh(d, s)
  local x = d.sigma * s[1]
  if s[2] ~= 0 or x < -3 then return nil end
  return z(1 + x * exp(x * x / 2) * sqrt(2 * pi) * (V.phi(x)))
end
function E.maxwell(d, s)
  local x = d.sigma * s[1]
  if s[2] ~= 0 or x < -3 then return nil end
  return z(2 * (1 + x * x) * exp(x * x / 2) * (V.phi(x)) + sqrt(2 / pi) * x)
end
-- Gamma(1 - beta s)
function E.gumbel(d, s)
  local w, f = 1 - s * d.beta, z(1)
  while w[1] < 15 do f = f * w w = w + 1 end
  local i = 1 / w
  local q = i * i
  local l = (w - 0.5) * clog(w) - w + 0.5 * log(2 * pi) + i * (1 / 12 + q * (-1 / 360 + q * (1 / 1260 + q * (-1 / 1680 + q * (1 / 1188)))))
  return cexp(l + s * d.mu) / f
end
function E.logistic(d, s)
  local w = pi * d.s * s
  if size(w) < 1e-8 then return cexp(d.mu * s) end
  -- w / sin(w)
  local i = z(0, 1)
  return cexp(d.mu * s) * w * 2 * i / (cexp(i * w) - cexp(-(i * w)))
end
function E.triangular(d, s)
  -- Mischung zweier Dreiecke; g(w) = 2 (e^w - 1 - w) / w^2
  local function g(w)
    if size(w) < 0.5 then
      local t, r = z(1), z(1)
      for j = 3, 22 do t = t * w / j r = r + t end
      return r
    end
    return 2 * (cexp(w) - 1 - w) / (w * w)
  end
  local a, b, c = d.a, d.b, d.c
  return cexp(s * c) * ((c - a) * g(s * (a - c)) + (b - c) * g(s * (b - c))) / (b - a)
end
function E.beta(d, s)                -- 1F1(a; a+b; s)
  if size(s) > 25 then return nil end
  local a, n, back = d.a, d.a + d.b, false
  if s[1] < 0 then a, back = d.b, true end
  local w = back and -s or s
  local t, r = z(1), z(1)
  for k = 0, 2000 do
    t = t * w * ((a + k) / ((n + k) * (k + 1)))
    r = r + t
    if size(t) < 1e-17 * size(r) and k > size(s) then break end
  end
  return back and cexp(s) * r or r
end
function E.vasicek(d, s)
  local re = V.gaussmean(function(u) return cexp(s * d.at(u))[1] end)
  return z(re, s[2] == 0 and 0 or V.gaussmean(function(u) return cexp(s * d.at(u))[2] end))
end
function E.weibull(d, s) if d.shape == 1 then return 1 / (1 - s * d.scale) end end
E["bose einstein"] = function(d, s)
  if s[2] ~= 0 then return nil end
  local a, m, t = d.s, d.mu / d.scale, s[1] * d.scale
  local g = lgamma(a + 1)
  local function f(x)
    local y = x - m
    return exp(a * log(x) - g - y + t * x) / (y < 1e-5 and y - y * y / 2 or 1 - exp(-y))
  end
  local r = 1 / (1 - t)
  return z(((m < 0 and quad(f, 0, -m) or 0) + quad(f, -m, max(1, -2 * m)) + quad(f, max(1, -2 * m), inf, max(1, a) * r)) / d.norm)
end
local limit = {
  exponential = function(d) return d.lambda end, gamma = function(d) return d.mean / d.var end,
  ["chi squared"] = function() return 0.5 end, logistic = function(d) return 1 / d.s end,
  laplace = function(d) return 1 / d.s end, gumbel = function(d) return 1 / d.beta end,
  ["negative binomial"] = function(d) return -log(1 - d.p) end, logarithmic = function(d) return -log(d.p) end,
  weibull = function(d) return d.shape > 1 and inf or d.shape == 1 and 1 / d.scale or 0 end,
  ["bose einstein"] = function(d) return 1 / d.scale end,
  zipf = function(d) return d.N and inf or 0 end,
  lognormal = function() return 0 end, pareto = function() return 0 end, fisher = function() return 0 end,
  student = function() return -1 end, ["noncentral student"] = function() return -1 end, cauchy = function() return -1 end,
}
limit.geometric = limit["negative binomial"]
function C.domain(d)
  local f = limit[d.name]
  if f then return f(d) end
  if d.name == "density" and d.hi == inf then return nil end      -- unbekannt
  return inf
end
function C.mgf(d, t)
  if t == 0 then return 1 end
  local b = C.domain(d)
  if b == -1 then return nil end
  if b == nil and (t > 0 or d.lo == -inf) then return nil end
  if t > 0 and t >= b then
    -- am Rand kann der Wert noch endlich sein; das wird nicht unterschieden
    return inf
  end
  if t < 0 and (d.name == "logistic" or d.name == "laplace") and -t >= b then return inf end
  if G[d.name] then return G[d.name](d, z(exp(t)))[1] end
  local v = E[d.name] and E[d.name](d, z(t))
  if v then return v[1] end
  if d.discrete and not d.points and t ~= 0 then
    local s = 0
    for k = d.lo, d.hi == inf and d.lo + 10000000 or d.hi do
      local e = d:f(k) * exp(t * k)
      s = s + e
      if t < 0 and e < 1e-18 * s and k > d.lo + 3 then break end
    end
    return s
  end
  -- der Gipfel von e^(tx) f(x) kann weit ausserhalb der Mitte liegen
  local more, w = nil, nil
  if t > 0 and d.hi == inf then
    local function h(x) local p = d:f(x) return p > 0 and p < inf and log(p) + t * x or -inf end
    local a = max(d.lo, d.mode or d:quantile(0.5))
    local u = d:quantile(0.75) - d:quantile(0.25)
    local s = u
    while h(a + 2 * s) > h(a + s) and s < 1e12 * u do s = 2 * s end
    local l, r = a, a + 2 * s
    for _ = 1, 80 do
      local x, y = l + (r - l) / 3, r - (r - l) / 3
      if h(x) < h(y) then l = x else r = y end
    end
    local c = (l + r) / 2
    w = u
    while h(c + w) > h(c) - 1 and w < 1e12 * u do w = 1.5 * w end
    while h(c + w) < h(c) - 4 and w > 1e-6 * u do w = w / 1.5 end
    if c > d:quantile(0.75) then more = { c - 8 * w, c - 3 * w, c, c + 3 * w, c + 8 * w }
    else w = b < inf and max(u, 1 / (b - t)) or u end
  end
  return expect(d, function(x) return exp(t * x) end, more, w)
end
function C.pgf(d, u)
  if not d.discrete or d.lo < 0 then return nil end
  if d.points then
    for _, x in ipairs(d.points) do if x ~= floor(x) then return nil end end
    return expect(d, function(x) return x == 0 and 1 or u ^ x end)
  end
  if u == 1 then return 1 end
  if u > 1 and u >= exp(C.domain(d)) then return inf end
  if u > 0 and G[d.name] then return G[d.name](d, z(u))[1] end
  if u < 0 and d.hi == inf and -u > exp(C.domain(d)) then return nil end
  local s = 0
  for k = d.lo, d.hi == inf and d.lo + 10000000 or d.hi do
    local w = d:f(k) * (k == 0 and 1 or u ^ k)
    s = s + w
    if d.hi == inf and abs(w) < 1e-18 * max(abs(s), 1e-300) and k > (d.mode or d.lo) + 10 then break end
  end
  return s
end

-- charakteristische Funktion der restlichen Verteilungen, t > 0
local F = {}
function F.cauchy(d, t) return cexp(z(-d.s * t, d.t * t)) end
function F.student(d, t)
  -- K_v(x) x^v / (Gamma(v) 2^(v-1)), x = t sqrt(n), v = n/2
  local v, x = d.df / 2, t * sqrt(d.df)
  local c = v * log(x) - lgamma(v) - (v - 1) * log(2)
  -- groesster Wert des Integranden
  local top = math.log(v / x + sqrt((v / x) ^ 2 + 1))
  local function f(u) return 0.5 * (exp(c - x * math.cosh(u) + v * u) + exp(c - x * math.cosh(u) - v * u)) end
  return z((top > 0 and quad(f, 0, top) or 0) + quad(f, top, top + 3) + quad(f, top + 3, top + 40))
end
F["noncentral student"] = function(d, t)
  local function part(g) return d.integral(function(s) return s > 0 and d.sdensity(s) * exp(-t * t / (2 * s * s)) * g(d.delta * t / s) or 0 end) end
  return z(part(cos), part(sin))
end
-- Weg in der komplexen Ebene um den Winkel w gedreht: x = a + r e^(iw)
local function turned(d, t, w, density, a, c)
  local e = cexp(z(0, w))
  local r = cquad(function(r) return density(e * r) * cexp(z(0, t) * (e * r)) * e end, 0, inf, c)
  return r * cexp(z(0, t * a))
end
function F.pareto(d, t)
  local a, m = d.shape, d.min
  return turned(d, t, pi / 2, function(y) return a / m * cpow(1 + y / m, -a - 1) end, m, min(m, 1 / t))
end
function F.fisher(d, t)
  local a, b = d.df1 / 2, d.df2 / 2
  local c = lgamma(a + b) - lgamma(a) - lgamma(b) + a * log(a / b)
  return turned(d, t, pi / 2, function(y) return cexp(c + (a - 1) * clog(y) - (a + b) * clog(1 + y * (a / b))) end, 0, min(1, 1 / t))
end
function F.lognormal(d, t)
  if d.sigma < 0.5 then return nil end
  local s, mu = d.sigma, d.mu
  local w = min(pi / 2, s)
  return turned(d, t, w, function(y) local l = clog(y) - mu return cexp(-(l * l) / (2 * s * s)) / (y * (s * sqrt(2 * pi))) end, 0, exp(mu))
end
function F.weibull(d, t)
  if d.shape >= 1 then return nil end
  local k, l = d.shape, d.scale
  return turned(d, t, min(pi / 2, pi / (3 * k)), function(y) local u = cpow(y / l, k) return k * u * cexp(-u) / y end, 0, l)
end
function F.zipf(d, t)
  if d.N then
    local a, b = 0, 0
    for k = 1, d.N do local p = d:f(k) a, b = a + p * cos(k * t), b + p * sin(k * t) end
    return z(a, b)
  end
  -- Li_s(e^(it)) als Integral ueber x^(s-1) / (e^(x-it) - 1) / Gamma(s)
  t = t % (2 * pi)
  if t > pi then local v = F.zipf(d, 2 * pi - t) return z(v[1], -v[2]) end
  if t < 1e-12 then return z(1) end
  local s = d.s
  local g = lgamma(s)
  local function f(x) return exp((s - 1) * log(x) - g) / (cexp(z(x, -t)) - 1) end
  return (cquad(f, 0, t) + cquad(f, t, 2 * t + 1) + cquad(f, 2 * t + 1, inf, max(1, s))) / d.norm
end
-- schnell fallende oder begrenzte Dichten: Stuecke von hoechstens einer Schwingung
local function panels(d, t)
  local a, b = d.lo, d.hi
  local m, w = d:quantile(0.5), max(d:quantile(0.75) - d:quantile(0.25), 1e-9)
  if a == -inf then a = m while d:f(a) * w > 1e-18 and a > m - 1e4 * w do a = a - w end end
  if b == inf then b = m while d:f(b) * w > 1e-18 and b < m + 1e4 * w do b = b + w end end
  local n = max(8, math.ceil((b - a) / min(2 * pi / t, 4 * w)))
  if n > 4000 then return nil end
  local s = z(0)
  for i = 1, n do s = s + cquad(function(x) local p = d:f(x) if p == inf then p = 0 end return z(p * cos(t * x), p * sin(t * x)) end, a + (b - a) * (i - 1) / n, a + (b - a) * i / n) end
  return s
end
function C.cf(d, t)
  if t == 0 then return 1, 0 end
  if t < 0 then local a, b = C.cf(d, -t) return a, b and -b end
  local v
  if G[d.name] then v = G[d.name](d, cexp(z(0, t)))
  elseif E[d.name] then v = E[d.name](d, z(0, t)) end
  if not v and F[d.name] then v = F[d.name](d, t) end
  if not v and d.discrete then
    v = z(expect(d, function(x) return cos(t * x) end), expect(d, function(x) return sin(t * x) end))
  end
  v = v or panels(d, t)
  if not v then return nil end
  return v[1], v[2]
end

------------------------------------------------------------------------
-- 6. Formeln
------------------------------------------------------------------------
local S = {}
S.bernoulli = {
  point = "p^k (1-p)^{1-k}", mean = "p", var = "p(1-p)", cv = "\\sqrt{\\frac{1-p}{p}}",
  skewness = "\\frac{1-2p}{\\sqrt{p(1-p)}}", excess = "\\frac{1-6p(1-p)}{p(1-p)}",
  entropy = "-p\\ln p-(1-p)\\ln(1-p)", mgf = "1-p+p\\,e^{t}", pgf = "1-p+p\\,z", cf = "1-p+p\\,e^{it}" }
S.binomial = {
  point = "\\binom{n}{k} p^k (1-p)^{n-k}", cdf = "\\sum_{i=0}^{\\lfloor x\\rfloor}\\binom{n}{i} p^i (1-p)^{n-i}",
  mean = "np", var = "np(1-p)", cv = "\\sqrt{\\frac{1-p}{np}}", skewness = "\\frac{1-2p}{\\sqrt{np(1-p)}}",
  excess = "\\frac{1-6p(1-p)}{np(1-p)}", mode = "\\lfloor (n+1)p\\rfloor",
  mgf = "(1-p+p\\,e^{t})^n", pgf = "(1-p+p\\,z)^n", cf = "(1-p+p\\,e^{it})^n" }
S.hypergeometric = {
  point = "\\frac{\\binom{M}{k}\\binom{N-M}{n-k}}{\\binom{N}{n}}", mean = "n\\frac{M}{N}",
  var = "n\\frac{M}{N}\\left(1-\\frac{M}{N}\\right)\\frac{N-n}{N-1}", cv = "\\sqrt{\\frac{(N-M)(N-n)}{nM(N-1)}}",
  skewness = "\\frac{(N-2M)(N-2n)\\sqrt{N-1}}{(N-2)\\sqrt{nM(N-M)(N-n)}}",
  mode = "\\left\\lfloor\\frac{(n+1)(M+1)}{N+2}\\right\\rfloor",
  mgf = "\\sum_{k} P(X=k)\\,e^{tk}", pgf = "\\sum_{k} P(X=k)\\,z^{k}", cf = "\\sum_{k} P(X=k)\\,e^{itk}" }
S["negative binomial"] = {
  point = "\\binom{k-1}{r-1} p^r (1-p)^{k-r}", mean = "\\frac{r}{p}", var = "\\frac{r(1-p)}{p^2}", cv = "\\sqrt{\\frac{1-p}{r}}",
  skewness = "\\frac{2-p}{\\sqrt{r(1-p)}}", excess = "\\frac{6}{r}+\\frac{p^2}{r(1-p)}",
  mode = "\\left\\lfloor\\frac{r-1}{p}\\right\\rfloor+1",
  mgf = "\\left(\\frac{p\\,e^{t}}{1-(1-p)e^{t}}\\right)^{r}", pgf = "\\left(\\frac{p\\,z}{1-(1-p)z}\\right)^{r}",
  cf = "\\left(\\frac{p\\,e^{it}}{1-(1-p)e^{it}}\\right)^{r}" }
S["negative binomial/failures"] = {
  point = "\\binom{k+r-1}{r-1} p^r (1-p)^{k}", mean = "\\frac{r(1-p)}{p}", var = "\\frac{r(1-p)}{p^2}", cv = "\\frac{1}{\\sqrt{r(1-p)}}",
  skewness = "\\frac{2-p}{\\sqrt{r(1-p)}}", excess = "\\frac{6}{r}+\\frac{p^2}{r(1-p)}",
  mode = "\\left\\lfloor\\frac{(r-1)(1-p)}{p}\\right\\rfloor",
  mgf = "\\left(\\frac{p}{1-(1-p)e^{t}}\\right)^{r}", pgf = "\\left(\\frac{p}{1-(1-p)z}\\right)^{r}",
  cf = "\\left(\\frac{p}{1-(1-p)e^{it}}\\right)^{r}" }
S.geometric = {
  point = "p(1-p)^{k-1}", cdf = "1-(1-p)^{\\lfloor x\\rfloor}", mean = "\\frac{1}{p}", var = "\\frac{1-p}{p^2}", cv = "\\sqrt{1-p}",
  skewness = "\\frac{2-p}{\\sqrt{1-p}}", excess = "6+\\frac{p^2}{1-p}", mode = "1",
  median = "\\left\\lceil\\frac{-\\ln 2}{\\ln(1-p)}\\right\\rceil",
  entropy = "-\\ln p-\\frac{1-p}{p}\\ln(1-p)",
  mgf = "\\frac{p\\,e^{t}}{1-(1-p)e^{t}}", pgf = "\\frac{p\\,z}{1-(1-p)z}", cf = "\\frac{p\\,e^{it}}{1-(1-p)e^{it}}" }
S["geometric/failures"] = {
  point = "p(1-p)^{k}", cdf = "1-(1-p)^{\\lfloor x\\rfloor+1}", mean = "\\frac{1-p}{p}", var = "\\frac{1-p}{p^2}", cv = "\\frac{1}{\\sqrt{1-p}}",
  skewness = "\\frac{2-p}{\\sqrt{1-p}}", excess = "6+\\frac{p^2}{1-p}", mode = "0",
  median = "\\left\\lceil\\frac{-\\ln 2}{\\ln(1-p)}\\right\\rceil-1",
  entropy = "-\\ln p-\\frac{1-p}{p}\\ln(1-p)",
  mgf = "\\frac{p}{1-(1-p)e^{t}}", pgf = "\\frac{p}{1-(1-p)z}", cf = "\\frac{p}{1-(1-p)e^{it}}" }
S.poisson = {
  point = "\\frac{\\lambda^k}{k!}e^{-\\lambda}", cdf = "e^{-\\lambda}\\sum_{i=0}^{\\lfloor x\\rfloor}\\frac{\\lambda^i}{i!}",
  mean = "\\lambda", var = "\\lambda", cv = "\\frac{1}{\\sqrt{\\lambda}}", skewness = "\\frac{1}{\\sqrt{\\lambda}}", excess = "\\frac{1}{\\lambda}",
  mode = "\\lfloor\\lambda\\rfloor", mgf = "e^{\\lambda(e^{t}-1)}", pgf = "e^{\\lambda(z-1)}", cf = "e^{\\lambda(e^{it}-1)}" }
S.uniform = {
  point = "\\frac{1}{m},\\ m=b-a+1", cdf = "\\frac{\\lfloor x\\rfloor-a+1}{m}", mean = "\\frac{a+b}{2}", var = "\\frac{m^2-1}{12}", skewness = "0",
  cv = "\\frac{1}{a+b}\\sqrt{\\frac{m^2-1}{3}}", excess = "-\\frac{6(m^2+1)}{5(m^2-1)}", entropy = "\\ln m",
  mgf = "\\frac{1}{m}\\sum_{k=a}^{b}e^{tk}", pgf = "\\frac{1}{m}\\sum_{k=a}^{b}z^{k}", cf = "\\frac{1}{m}\\sum_{k=a}^{b}e^{itk}" }
S.logarithmic = {
  point = "\\frac{-1}{\\ln(1-p)}\\cdot\\frac{p^k}{k}", mean = "\\frac{-p}{(1-p)\\ln(1-p)}",
  var = "\\frac{-p\\,(p+\\ln(1-p))}{(1-p)^2\\ln^2(1-p)}", cv = "\\sqrt{-\\frac{p+\\ln(1-p)}{p}}", mode = "1",
  mgf = "\\frac{\\ln(1-p\\,e^{t})}{\\ln(1-p)}", pgf = "\\frac{\\ln(1-p\\,z)}{\\ln(1-p)}", cf = "\\frac{\\ln(1-p\\,e^{it})}{\\ln(1-p)}" }
S.zipf = {
  point = "\\frac{k^{-s}}{\\zeta(s)}", mean = "\\frac{\\zeta(s-1)}{\\zeta(s)}", var = "\\frac{\\zeta(s-2)}{\\zeta(s)}-E(X)^2", mode = "1",
  mgf = "\\frac{\\mathrm{Li}_s(e^{t})}{\\zeta(s)}", pgf = "\\frac{\\mathrm{Li}_s(z)}{\\zeta(s)}", cf = "\\frac{\\mathrm{Li}_s(e^{it})}{\\zeta(s)}" }
S["zipf/finite"] = {
  point = "\\frac{k^{-s}}{H_{N,s}},\\ H_{N,s}=\\sum_{i=1}^{N}i^{-s}", mean = "\\frac{H_{N,s-1}}{H_{N,s}}",
  var = "\\frac{H_{N,s-2}}{H_{N,s}}-E(X)^2", mgf = "\\frac{1}{H_{N,s}}\\sum_{k=1}^{N}\\frac{e^{tk}}{k^s}",
  pgf = "\\frac{1}{H_{N,s}}\\sum_{k=1}^{N}\\frac{z^{k}}{k^s}", cf = "\\frac{1}{H_{N,s}}\\sum_{k=1}^{N}\\frac{e^{itk}}{k^s}" }
S["continuous uniform"] = {
  point = "\\frac{1}{b-a}", cdf = "\\frac{x-a}{b-a}", mean = "\\frac{a+b}{2}", var = "\\frac{(b-a)^2}{12}", cv = "\\frac{b-a}{\\sqrt{3}\\,(a+b)}",
  skewness = "0", excess = "-\\frac{6}{5}", median = "\\frac{a+b}{2}", entropy = "\\ln(b-a)",
  mgf = "\\frac{e^{tb}-e^{ta}}{t(b-a)}", cf = "\\frac{e^{itb}-e^{ita}}{it(b-a)}" }
S.triangular = {
  point = "\\begin{cases}\\frac{2(x-a)}{(b-a)(c-a)}&a\\le x<c\\\\\\frac{2(b-x)}{(b-a)(b-c)}&c\\le x\\le b\\end{cases}",
  cdf = "\\begin{cases}\\frac{(x-a)^2}{(b-a)(c-a)}&a\\le x<c\\\\1-\\frac{(b-x)^2}{(b-a)(b-c)}&c\\le x\\le b\\end{cases}",
  mean = "\\frac{a+b+c}{3}", var = "\\frac{a^2+b^2+c^2-ab-ac-bc}{18}",
  skewness = "\\frac{\\sqrt{2}\\,(a+b-2c)(2a-b-c)(a-2b+c)}{5\\,(a^2+b^2+c^2-ab-ac-bc)^{3/2}}", excess = "-\\frac{3}{5}", mode = "c",
  entropy = "\\frac{1}{2}+\\ln\\frac{b-a}{2}",
  mgf = "2\\,\\frac{(b-c)e^{at}-(b-a)e^{ct}+(c-a)e^{bt}}{(b-a)(c-a)(b-c)t^2}",
  cf = "-2\\,\\frac{(b-c)e^{iat}-(b-a)e^{ict}+(c-a)e^{ibt}}{(b-a)(c-a)(b-c)t^2}" }
S.normal = {
  point = "\\frac{1}{\\sigma\\sqrt{2\\pi}}\\,e^{-\\frac{1}{2}\\left(\\frac{x-\\mu}{\\sigma}\\right)^2}", cdf = "\\Phi\\left(\\frac{x-\\mu}{\\sigma}\\right)",
  mean = "\\mu", var = "\\sigma^2", cv = "\\frac{\\sigma}{\\mu}", skewness = "0", excess = "0", mode = "\\mu", median = "\\mu",
  entropy = "\\frac{1}{2}\\ln(2\\pi e\\sigma^2)", mgf = "e^{\\mu t+\\frac{1}{2}\\sigma^2t^2}", cf = "e^{i\\mu t-\\frac{1}{2}\\sigma^2t^2}" }
S.lognormal = {
  point = "\\frac{1}{x\\sigma\\sqrt{2\\pi}}\\,e^{-\\frac{(\\ln x-\\mu)^2}{2\\sigma^2}}", cdf = "\\Phi\\left(\\frac{\\ln x-\\mu}{\\sigma}\\right)",
  mean = "e^{\\mu+\\frac{1}{2}\\sigma^2}", var = "(e^{\\sigma^2}-1)\\,e^{2\\mu+\\sigma^2}", cv = "\\sqrt{e^{\\sigma^2}-1}",
  skewness = "(e^{\\sigma^2}+2)\\sqrt{e^{\\sigma^2}-1}", excess = "e^{4\\sigma^2}+2e^{3\\sigma^2}+3e^{2\\sigma^2}-6",
  mode = "e^{\\mu-\\sigma^2}", median = "e^{\\mu}", entropy = "\\mu+\\frac{1}{2}\\ln(2\\pi e\\sigma^2)" }
S.exponential = {
  point = "\\lambda e^{-\\lambda x}", cdf = "1-e^{-\\lambda x}", mean = "\\frac{1}{\\lambda}", var = "\\frac{1}{\\lambda^2}", cv = "1",
  skewness = "2", excess = "6", mode = "0", median = "\\frac{\\ln 2}{\\lambda}", entropy = "1-\\ln\\lambda",
  mgf = "\\frac{\\lambda}{\\lambda-t}", cf = "\\frac{\\lambda}{\\lambda-it}" }
S.gamma = {
  point = "\\frac{x^{k-1}e^{-x/\\theta}}{\\Gamma(k)\\,\\theta^k}", cdf = "P\\left(k,\\frac{x}{\\theta}\\right)", mean = "k\\theta", var = "k\\theta^2",
  cv = "\\frac{1}{\\sqrt{k}}", skewness = "\\frac{2}{\\sqrt{k}}", excess = "\\frac{6}{k}", mode = "(k-1)\\theta",
  entropy = "k+\\ln(\\theta\\,\\Gamma(k))+(1-k)\\psi(k)", mgf = "(1-\\theta t)^{-k}", cf = "(1-i\\theta t)^{-k}" }
S["chi squared"] = {
  point = "\\frac{x^{n/2-1}e^{-x/2}}{2^{n/2}\\,\\Gamma(n/2)}", cdf = "P\\left(\\frac{n}{2},\\frac{x}{2}\\right)", mean = "n", var = "2n",
  cv = "\\sqrt{\\frac{2}{n}}", skewness = "\\sqrt{\\frac{8}{n}}", excess = "\\frac{12}{n}", mode = "n-2",
  entropy = "\\frac{n}{2}+\\ln\\left(2\\,\\Gamma(\\frac{n}{2})\\right)+\\left(1-\\frac{n}{2}\\right)\\psi(\\frac{n}{2})",
  mgf = "(1-2t)^{-n/2}", cf = "(1-2it)^{-n/2}" }
S.beta = {
  point = "\\frac{x^{a-1}(1-x)^{b-1}}{B(a,b)}", cdf = "I_x(a,b)", mean = "\\frac{a}{a+b}", var = "\\frac{ab}{(a+b)^2(a+b+1)}",
  cv = "\\sqrt{\\frac{b}{a(a+b+1)}}", skewness = "\\frac{2(b-a)\\sqrt{a+b+1}}{(a+b+2)\\sqrt{ab}}",
  excess = "\\frac{6\\left((a-b)^2(a+b+1)-ab(a+b+2)\\right)}{ab(a+b+2)(a+b+3)}", mode = "\\frac{a-1}{a+b-2}",
  mgf = "{}_1F_1(a;a+b;t)", cf = "{}_1F_1(a;a+b;it)" }
S.student = {
  point = "\\frac{\\Gamma(\\frac{n+1}{2})}{\\sqrt{n\\pi}\\,\\Gamma(\\frac{n}{2})}\\left(1+\\frac{x^2}{n}\\right)^{-\\frac{n+1}{2}}",
  mean = "0", var = "\\frac{n}{n-2}", skewness = "0", excess = "\\frac{6}{n-4}", mode = "0", median = "0",
  cf = "\\frac{K_{n/2}(\\sqrt{n}\\,|t|)\\,(\\sqrt{n}\\,|t|)^{n/2}}{\\Gamma(\\frac{n}{2})\\,2^{n/2-1}}" }
S["noncentral student"] = {
  point = "\\int_0^\\infty s\\,\\varphi(xs-\\delta)\\,g(s)\\,ds", cdf = "\\int_0^\\infty \\Phi(xs-\\delta)\\,g(s)\\,ds",
  mean = "\\delta\\sqrt{\\frac{n}{2}}\\,\\frac{\\Gamma(\\frac{n-1}{2})}{\\Gamma(\\frac{n}{2})}", var = "\\frac{n(1+\\delta^2)}{n-2}-E(X)^2" }
S.fisher = {
  point = "\\frac{m^{m/2}n^{n/2}}{B(\\frac{m}{2},\\frac{n}{2})}\\cdot\\frac{x^{m/2-1}}{(mx+n)^{(m+n)/2}}",
  cdf = "I_{\\frac{mx}{mx+n}}\\left(\\frac{m}{2},\\frac{n}{2}\\right)", mean = "\\frac{n}{n-2}", var = "\\frac{2n^2(m+n-2)}{m(n-2)^2(n-4)}",
  cv = "\\sqrt{\\frac{2(m+n-2)}{m(n-4)}}", skewness = "\\frac{(2m+n-2)\\sqrt{8(n-4)}}{(n-6)\\sqrt{m(m+n-2)}}",
  excess = "\\frac{12\\left(m(5n-22)(m+n-2)+(n-4)(n-2)^2\\right)}{m(n-6)(n-8)(m+n-2)}", mode = "\\frac{m-2}{m}\\cdot\\frac{n}{n+2}" }
S.laplace = {
  point = "\\frac{1}{2s}\\,e^{-|x-\\mu|/s}", cdf = "\\frac{1}{2}+\\frac{1}{2}\\operatorname{sgn}(x-\\mu)\\left(1-e^{-|x-\\mu|/s}\\right)", mean = "\\mu", var = "2s^2",
  cv = "\\frac{\\sqrt{2}\\,s}{\\mu}", skewness = "0", excess = "3", mode = "\\mu", median = "\\mu", entropy = "1+\\ln(2s)",
  mgf = "\\frac{e^{\\mu t}}{1-s^2t^2}", cf = "\\frac{e^{i\\mu t}}{1+s^2t^2}" }
S.rayleigh = {
  point = "\\frac{x}{\\sigma^2}\\,e^{-\\frac{x^2}{2\\sigma^2}}", cdf = "1-e^{-\\frac{x^2}{2\\sigma^2}}", mean = "\\sigma\\sqrt{\\frac{\\pi}{2}}",
  var = "\\frac{4-\\pi}{2}\\,\\sigma^2", cv = "\\sqrt{\\frac{4-\\pi}{\\pi}}", skewness = "\\frac{2\\sqrt{\\pi}\\,(\\pi-3)}{(4-\\pi)^{3/2}}",
  excess = "-\\frac{6\\pi^2-24\\pi+16}{(4-\\pi)^2}", mode = "\\sigma", median = "\\sigma\\sqrt{2\\ln 2}", entropy = "1+\\ln\\frac{\\sigma}{\\sqrt{2}}+\\frac{\\gamma}{2}",
  mgf = "1+\\sigma t\\,e^{\\sigma^2t^2/2}\\sqrt{2\\pi}\\,\\Phi(\\sigma t)" }
S.maxwell = {
  point = "\\sqrt{\\frac{2}{\\pi}}\\cdot\\frac{x^2}{\\sigma^3}\\,e^{-\\frac{x^2}{2\\sigma^2}}",
  cdf = "2\\,\\Phi\\left(\\frac{x}{\\sigma}\\right)-1-\\sqrt{\\frac{2}{\\pi}}\\cdot\\frac{x}{\\sigma}\\,e^{-\\frac{x^2}{2\\sigma^2}}", mean = "2\\sigma\\sqrt{\\frac{2}{\\pi}}",
  var = "\\frac{3\\pi-8}{\\pi}\\,\\sigma^2", cv = "\\sqrt{\\frac{3\\pi-8}{8}}", skewness = "\\frac{2\\sqrt{2}\\,(16-5\\pi)}{(3\\pi-8)^{3/2}}",
  excess = "\\frac{4(40\\pi-96-3\\pi^2)}{(3\\pi-8)^2}", mode = "\\sqrt{2}\\,\\sigma", entropy = "\\ln\\left(\\sigma\\sqrt{2\\pi}\\right)+\\gamma-\\frac{1}{2}",
  mgf = "2(1+\\sigma^2t^2)\\,e^{\\sigma^2t^2/2}\\,\\Phi(\\sigma t)+\\sqrt{\\frac{2}{\\pi}}\\,\\sigma t" }
S.gumbel = {
  point = "\\frac{1}{\\beta}\\,e^{-\\left(z+e^{-z}\\right)},\\ z=\\frac{x-\\mu}{\\beta}", cdf = "\\exp\\left(-e^{-(x-\\mu)/\\beta}\\right)", mean = "\\mu+\\gamma\\beta",
  var = "\\frac{\\pi^2\\beta^2}{6}", skewness = "\\frac{12\\sqrt{6}\\,\\zeta(3)}{\\pi^3}", excess = "\\frac{12}{5}", mode = "\\mu", median = "\\mu-\\beta\\ln(\\ln 2)",
  entropy = "\\ln\\beta+\\gamma+1", mgf = "\\Gamma(1-\\beta t)\\,e^{\\mu t}", cf = "\\Gamma(1-i\\beta t)\\,e^{i\\mu t}" }
S.logistic = {
  point = "\\frac{e^{-(x-\\mu)/s}}{s\\left(1+e^{-(x-\\mu)/s}\\right)^2}", cdf = "\\frac{1}{1+e^{-(x-\\mu)/s}}", mean = "\\mu", var = "\\frac{\\pi^2s^2}{3}",
  cv = "\\frac{\\pi s}{\\sqrt{3}\\,\\mu}", skewness = "0", excess = "\\frac{6}{5}", mode = "\\mu", median = "\\mu", entropy = "2+\\ln s",
  mgf = "\\frac{\\pi st}{\\sin(\\pi st)}\\,e^{\\mu t}", cf = "\\frac{\\pi st}{\\sinh(\\pi st)}\\,e^{i\\mu t}" }
S.weibull = {
  point = "\\frac{k}{\\lambda}\\left(\\frac{x}{\\lambda}\\right)^{k-1}e^{-(x/\\lambda)^k}", cdf = "1-e^{-(x/\\lambda)^k}", mean = "\\lambda\\,\\Gamma\\left(1+\\frac{1}{k}\\right)",
  var = "\\lambda^2\\left(\\Gamma\\left(1+\\frac{2}{k}\\right)-\\Gamma\\left(1+\\frac{1}{k}\\right)^2\\right)", mode = "\\lambda\\left(\\frac{k-1}{k}\\right)^{1/k}",
  median = "\\lambda(\\ln 2)^{1/k}", entropy = "\\gamma\\left(1-\\frac{1}{k}\\right)+\\ln\\frac{\\lambda}{k}+1" }
S.cauchy = {
  point = "\\frac{1}{\\pi}\\cdot\\frac{s}{s^2+(x-t_0)^2}", cdf = "\\frac{1}{2}+\\frac{1}{\\pi}\\arctan\\frac{x-t_0}{s}", mode = "t_0", median = "t_0",
  entropy = "\\ln(4\\pi s)", cf = "e^{it_0t-s|t|}" }
S.pareto = {
  point = "\\frac{k\\,x_{\\min}^k}{x^{k+1}}", cdf = "1-\\left(\\frac{x_{\\min}}{x}\\right)^k", mean = "\\frac{k\\,x_{\\min}}{k-1}",
  var = "\\frac{k\\,x_{\\min}^2}{(k-1)^2(k-2)}", cv = "\\frac{1}{\\sqrt{k(k-2)}}", skewness = "\\frac{2(1+k)}{k-3}\\sqrt{\\frac{k-2}{k}}",
  excess = "\\frac{6(k^3+k^2-6k-2)}{k(k-3)(k-4)}", mode = "x_{\\min}", median = "x_{\\min}\\,2^{1/k}",
  entropy = "\\ln\\frac{x_{\\min}}{k}+\\frac{1}{k}+1",
  cf = "k\\,(-ix_{\\min}t)^k\\,\\Gamma(-k,-ix_{\\min}t)" }
S["bose einstein"] = {
  point = "\\frac{1}{c}\\cdot\\frac{x^s}{e^{(x-\\mu)/\\theta}-1},\\ c=\\theta^{s+1}\\,\\Gamma(s+1)\\,\\mathrm{Li}_{s+1}(e^{\\mu/\\theta})",
  mean = "\\theta(s+1)\\,\\frac{\\mathrm{Li}_{s+2}(e^{\\mu/\\theta})}{\\mathrm{Li}_{s+1}(e^{\\mu/\\theta})}",
  var = "\\theta^2(s+1)(s+2)\\,\\frac{\\mathrm{Li}_{s+3}(e^{\\mu/\\theta})}{\\mathrm{Li}_{s+1}(e^{\\mu/\\theta})}-E(X)^2" }
S.vasicek = {
  point = "\\sqrt{\\frac{1-\\varrho}{\\varrho}}\\,e^{\\frac{1}{2}\\left(\\Phi^{-1}(x)^2-y^2\\right)},\\ y=\\frac{\\sqrt{1-\\varrho}\\,\\Phi^{-1}(x)-\\Phi^{-1}(p)}{\\sqrt{\\varrho}}",
  cdf = "\\Phi\\left(\\frac{\\sqrt{1-\\varrho}\\,\\Phi^{-1}(x)-\\Phi^{-1}(p)}{\\sqrt{\\varrho}}\\right)", mean = "p",
  var = "\\Phi_2\\left(\\Phi^{-1}(p),\\Phi^{-1}(p);\\varrho\\right)-p^2", mode = "\\Phi\\left(\\frac{\\sqrt{1-\\varrho}}{1-2\\varrho}\\,\\Phi^{-1}(p)\\right)",
  median = "\\Phi\\left(\\frac{\\Phi^{-1}(p)}{\\sqrt{1-\\varrho}}\\right)" }
-- Formeln; solche, die fuer diese Parameter nicht gelten, fehlen
function C.symbols(d)
  local T = {}
  local n = d.name
  if (n == "geometric" or n == "negative binomial") and d.shift > 0 then n = n .. "/failures" end
  if n == "zipf" and d.N then n = "zipf/finite" end
  for k, v in pairs(S[n] or {}) do T[k] = v end
  if n == "gamma" and d.mode == 0 or n == "chi squared" and d.df < 2 or n == "fisher" and d.df1 <= 2 or n == "weibull" and d.shape <= 1
    or n:find("^negative") and d.r == 1 then T.mode = nil end
  if n == "beta" and not (d.a > 1 and d.b > 1) then T.mode = nil end
  if n == "bernoulli" then T.mode = nil end
  if n == "vasicek" and d.rho >= 0.5 then T.mode = nil end
  if n == "triangular" and (d.c == d.a or d.c == d.b) then T.mgf, T.cf = nil, nil end
  if n == "geometric" and d.p == 1 then T.median = nil end
  if T.excess then
    T.kurtosis = T.excess == "0" and "3" or tonumber(T.excess) and tostring(3 + floor(tonumber(T.excess))) or "3" .. (T.excess:match("^%-") and "" or "+") .. T.excess
  end
  return T
end

return C
