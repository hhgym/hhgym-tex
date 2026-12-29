-- hhgym-cas-distributions.lua -- Zufallsgroessen: Verteilungen, Quantile, Kennzahlen, Ereignisse
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local V = require('hhgym-cas-distributions')
--   local d = V.new(name, params, warn)   params: Text wie "n=50,p=0.4" oder "1..6"
--     name: siehe V.names; dazu V.custom (Wertetabelle), V.density (eigene Dichte)
--   d.discrete, d.lo, d.hi      Art und Traeger (auch +-inf)
--   d:f(x)                      Wahrscheinlichkeit P(X=x) oder Dichte
--   d:cdf(x), d:sf(x)           P(X<=x), P(X>x), beide auch in den Raendern genau
--   d:quantile(p)               kleinstes x mit P(X<=x) >= p
--   d.mean, d.var, d.mode       Kennzahlen (nil: existiert nicht); d.meanq, d.varq exakt
--   d:exact(x)                  P(X=x) als Bruch oder nil
--   V.event(text, d, "X")       Ereignis: "X<=20", "15<=X<=25", "|X-mu|>=2sigma", and or not
--   V.prob(d, E)                Wahrscheinlichkeit als hhgym-cas-rational (exakt, wenn moeglich)
--   d.infinite = {mean=,var=}   Moment ist unendlich (nil und nicht infinite: gibt es nicht)
--   Schiefe, Woelbung, erzeugende und charakteristische Funktion: hhgym-cas-characteristics
--   V.quad(f,a,b,c)             Integral, auch bis inf und mit Singularitaeten an den Enden
--   V.phi(z), V.probit(p), V.zeta(s,a), V.binomial(k,n,p), V.ibeta(x,a,b), V.igamma(a,x)
--   draw = V.sampler(d, rng)    draw() zieht einen Wert; rng = N.rng(seed) aus hhgym-cas-num
local V = {}
local K, S = require("hhgym-cas-input"), require("hhgym-cas-text")
local Q = require("hhgym-cas-rational")
local N = require("hhgym-cas-num")
local floor, ceil, abs, exp, log, sqrt, pi, inf = math.floor, math.ceil, math.abs, math.exp, math.log, math.sqrt, math.pi, math.huge
local max, min = math.max, math.min
local strip = S.stripbraces

------------------------------------------------------------------------
-- 1. Spezielle Funktionen, genau auf etwa 13 Stellen
------------------------------------------------------------------------
-- ln Gamma(x+1) - Stirling-Hauptteil
local function stirling(n)
  if n > 15 then
    local m = n * n
    return (1 / 12 - (1 / 360 - (1 / 1260 - (1 / 1680 - 1 / 1188 / m) / m) / m) / m) / n
  end
  if n == 0 then return 0 end
  -- nach oben schieben: Gamma(n+1) = Gamma(n+k+1) / ((n+1)..(n+k))
  local s, k = 0, n
  while k <= 15 do k = k + 1 s = s + log(k) end
  return (k + 0.5) * log(k) - k + stirling(k) - s - (n + 0.5) * log(n) + n
end
local lgamma = N.lgamma
V.lgamma = lgamma
-- x ln(x/m) + m - x ohne Ausloeschung
local function deviance(x, m)
  if abs(x - m) < 0.1 * (x + m) then
    local v = (x - m) / (x + m)
    local s = (x - m) * v
    local e = 2 * x * v
    v = v * v
    for j = 1, 1000 do
      e = e * v
      local t = s + e / (2 * j + 1)
      if t == s then return t end
      s = t
    end
  end
  return x * log(x / m) + m - x
end
local function poisson(x, l)
  if l == 0 then return x == 0 and 1 or 0 end
  if x < 0 then return 0 end
  if x == 0 then return exp(-l) end
  return exp(-stirling(x) - deviance(x, l)) / sqrt(2 * pi * x)
end
local function binomial(x, n, p, q)
  q = q or 1 - p
  if x < 0 or x > n then return 0 end
  if p == 0 then return x == 0 and 1 or 0 end
  if q == 0 then return x == n and 1 or 0 end
  if x == 0 then return exp(p < 0.1 and -deviance(n, n * q) - n * p or n * log(q)) end
  if x == n then return exp(q < 0.1 and -deviance(n, n * p) - n * q or n * log(p)) end
  local c = stirling(n) - stirling(x) - stirling(n - x) - deviance(x, n * p) - deviance(n - x, n * q)
  return exp(c) * sqrt(n / (2 * pi * x * (n - x)))
end
V.binomial, V.poisson = binomial, poisson
-- unvollstaendige Betafunktion: I_x(a,b) und 1 - I_x(a,b)
local function ibeta(x, a, b, y)
  y = y or 1 - x
  if x <= 0 then return 0, 1 end
  if y <= 0 then return 1, 0 end
  if x > (a + 1) / (a + b + 2) then local u, v = ibeta(y, b, a, x) return v, u end
  local front = binomial(a, a + b, x, y) * b / (a + b)
  local tiny = 1e-300
  local c, d = 1, 1 - (a + b) * x / (a + 1)
  if abs(d) < tiny then d = tiny end
  d = 1 / d
  local h = d
  for m = 1, 20000 do
    local e = m * (b - m) * x / ((a + 2 * m - 1) * (a + 2 * m))
    d = 1 + e * d if abs(d) < tiny then d = tiny end
    c = 1 + e / c if abs(c) < tiny then c = tiny end
    d = 1 / d h = h * d * c
    e = -(a + m) * (a + b + m) * x / ((a + 2 * m) * (a + 2 * m + 1))
    d = 1 + e * d if abs(d) < tiny then d = tiny end
    c = 1 + e / c if abs(c) < tiny then c = tiny end
    d = 1 / d
    h = h * d * c
    if abs(d * c - 1) < 4e-15 then break end
  end
  local r = min(1, front * h)
  return r, 1 - r
end
V.ibeta = ibeta
-- unvollstaendige Gammafunktion: P(a,x), Q(a,x)
local function igamma(a, x)
  if x <= 0 then return 0, 1 end
  if x == inf then return 1, 0 end
  local front = poisson(a, x)       -- x^a e^-x / Gamma(a+1)
  if x < a + 1 then
    local s, t, n = 1, 1, a
    for _ = 1, 100000 do
      n = n + 1
      t = t * x / n
      s = s + t
      if t < s * 1e-16 then break end
    end
    local r = min(1, front * s)
    return r, 1 - r
  end
  local tiny = 1e-300
  local b, c = x + 1 - a, 1 / tiny
  local d = 1 / b
  local h = d
  for i = 1, 100000 do
    local e = -i * (i - a)
    b = b + 2
    d = e * d + b if abs(d) < tiny then d = tiny end
    c = b + e / c if abs(c) < tiny then c = tiny end
    d = 1 / d
    h = h * d * c
    if abs(d * c - 1) < 4e-15 then break end
  end
  local r = min(1, front * a * h)
  return 1 - r, r
end
V.igamma = igamma
-- Standardnormalverteilung: Phi(z), 1 - Phi(z)
local function phi(z)
  if z == 0 then return 0.5, 0.5 end
  local _, u = igamma(0.5, z * z / 2)
  u = u / 2
  if z > 0 then return 1 - u, u end
  return u, 1 - u
end
V.phi = phi

-- Quantil der Standardnormalverteilung (Startwert nach Newton-Halley verbessert)
local function probit(p)
  if p <= 0 then return -inf elseif p >= 1 then return inf end
  if p == 0.5 then return 0 end
  local q = min(p, 1 - p)
  local t = sqrt(-2 * log(q))
  local z = -(t - (2.515517 + t * (0.802853 + t * 0.010328)) / (1 + t * (1.432788 + t * (0.189269 + t * 0.001308))))
  for _ = 1, 4 do
    local e = (phi(z) - q) * sqrt(2 * pi) * exp(z * z / 2)
    local s = e / (1 + z * e / 2)
    z = z - s
    if abs(s) < 1e-15 * abs(z) then break end
  end
  return p < 0.5 and z or -z
end
V.probit = probit
-- Integral mit doppelt exponentieller Substitution; Singularitaeten nur an den Enden.
-- b = inf erlaubt, c ist dann die Groessenordnung von x - a
local sinh, cosh = require("hhgym-cas-real").sinh, require("hhgym-cas-real").cosh
local function quad(f, a, b, c)
  if a == -inf and b == inf then return quad(f, -inf, 0, c) + quad(f, 0, inf, c) end
  if a == -inf then return quad(function(x) return f(-x) end, -b, inf, c) end
  local s, h = 0, 1 / 16
  if b == inf then
    c = c or 1
    for i = -68, 80 do
      local u = i * h
      local e = c * exp(pi / 2 * sinh(u))
      local w = e * pi / 2 * cosh(u)
      local y = w < 1e300 and f(a + e) or 0
      if y == y and y ~= 0 and abs(y) < inf then s = s + w * y end
    end
    return s * h
  end
  if b <= a then return 0 end
  local r = (b - a) / 2
  for i = -64, 64 do
    local u = i * h
    local v = pi / 2 * sinh(abs(u))
    local d = r * exp(-v) / cosh(v)      -- Abstand vom naeheren Ende
    local w = r * pi / 2 * cosh(u) / cosh(v) ^ 2
    local x = u < 0 and a + d or b - d
    if d > 0 then
      local y = f(x)
      if y == y and abs(y) < inf then s = s + w * y end
    end
  end
  return s * h
end
V.quad = quad
-- Hurwitzsche Zetafunktion, s > 1
local function zeta(s, a)
  a = a or 1
  local r = 0
  while a < 14 do r = r + a ^ -s a = a + 1 end
  r = r + a ^ (1 - s) / (s - 1) + a ^ -s / 2
  local t = s * a ^ (-s - 1)
  for j, b in ipairs { 1 / 12, -1 / 720, 1 / 30240, -1 / 1209600, 1 / 47900160, -691 / 1307674368000 } do
    r = r + b * t
    t = t * (s + 2 * j - 1) * (s + 2 * j) / (a * a)
  end
  return r
end
V.zeta = zeta
-- Integral ueber x^(a-1) / (e^(x-mu) - 1) / Gamma(a) = Li_a(e^mu), mu <= 0
local function bose(a, mu)
  if mu == 0 then return zeta(a) end
  if mu < -1 then
    local s = 0
    for j = 1, 200 do local t = exp(j * mu) * j ^ -a s = s + t if t < 1e-17 * s then break end end
    return s
  end
  local g = lgamma(a)
  local function f(x)
    local y = x - mu
    return exp((a - 1) * log(x) - g - y) / (y < 1e-5 and y - y * y / 2 or 1 - exp(-y))
  end
  return quad(f, 0, -mu) + quad(f, -mu, 1) + quad(f, 1, inf, max(1, a))
end
V.bose = bose

------------------------------------------------------------------------
-- 2. Gemeinsames Verhalten
------------------------------------------------------------------------
local B = {}
B.__index = B
local function make(t) return setmetatable(t, B) end
function B:cdf(x)
  if x == inf then return 1 elseif x == -inf then return 0 end
  if self.discrete and not self.points then x = floor(x + 1e-9) end
  if x < self.lo then return 0 elseif x >= self.hi then return 1 end
  return (self.tails(x))
end
function B:sf(x)
  if x == inf then return 0 elseif x == -inf then return 1 end
  if self.discrete and not self.points then x = floor(x + 1e-9) end
  if x < self.lo then return 1 elseif x >= self.hi then return 0 end
  local _, u = self.tails(x)
  return u
end
function B:f(x)
  if x < self.lo or x > self.hi then return 0 end
  if self.discrete and not self.points then
    local k = floor(x + 0.5)
    if abs(x - k) > 1e-9 then return 0 end
    x = k
  end
  return self.density(x)
end
function B:exact(x)
  if not self.pmfq then return nil end
  local v = self.pmfq(x)
  return v and Q.exact(v) and v or nil
end
function B:quantile(p)
  if p < 0 or p > 1 then return nil end
  if p == 0 then return self.lo end
  if p == 1 then return self.hi end
  if p == 0.5 and self.median0 and self:cdf(self.median0) == 0.5 then return self.median0 end
  if self.points then
    for _, x in ipairs(self.points) do if self:cdf(x) >= p - 1e-13 then return x end end
    return self.hi
  end
  local function low(x) if p <= 0.5 then return self:cdf(x) < p * (1 - 1e-13) end return self:sf(x) > (1 - p) * (1 + 1e-13) + 1e-16 end
  local a, b = self.lo, self.hi
  local c = self.median0 or self.mean or 0
  local w = max(1e-3, self.var and sqrt(self.var) or 1)
  if a == -inf then a = c - w while not low(a) do w = w * 2 a = c - w end end
  if b == inf then w = max(1, w) b = max(a, c) + w while low(b) do w = w * 2 b = max(a, c) + w end end
  if self.discrete then
    a, b = floor(a) - 1, ceil(b)
    while b - a > 1 do
      local m = (a + b) // 1 // 2
      if low(m) then a = m else b = m end
    end
    return floor(b)
  end
  for _ = 1, 200 do
    local m = (a + b) / 2
    if m == a or m == b then break end
    if low(m) then a = m else b = m end
  end
  return (a + b) / 2
end
-- Bereich, in dem fast die ganze Wahrscheinlichkeit liegt
function B:range(eps)
  eps = eps or self.eps or 1e-3
  local a, b = self.lo, self.hi
  if self.points then return a, b end
  local function wide(q) return self:quantile(q) end
  local span = b - a
  if self.discrete then
    if span <= 12 then return a, b end
    return max(a, wide(eps) - 1), min(b, wide(1 - eps) + 1)
  end
  if a == -inf or self.trim and self.trim ~= "upper" then a = wide(eps) end
  if b == inf or self.trim then b = wide(1 - eps) end
  return a, b
end

------------------------------------------------------------------------
-- 3. Verteilungen
------------------------------------------------------------------------
local bad = function(s) error(s, 0) end
local function param(o, k, alt)
  local v = o[k]
  if v == nil then for _, a in ipairs(alt or {}) do v = v or o[a] end end
  if v == nil then bad(k .. " fehlt") end
  local x, style = Q.parse(strip(tostring(v)))
  if not x then
    local y = K.eval(v)
    if not y then bad(k .. "=" .. tostring(v) .. " ist keine Zahl") end
    x = Q.float(y)
  end
  return Q.value(x), x, style
end
local function whole(o, k, alt)
  local x = param(o, k, alt)
  local i = math.tointeger(x) or floor(x + 0.5)
  if abs(i - x) > 1e-9 or i < 0 then bad(k .. " muss eine natuerliche Zahl sein") end
  return i
end
local function choose(n, k)       -- exakt als Bruch, sonst Gleitkommazahl
  if k < 0 or k > n then return Q.new(0) end
  k = min(k, n - k)
  local r = Q.new(1)
  for i = 1, k do r = r * Q.new(n - k + i, i) end
  return r
end
V.choose = choose
local function bounds(text, o)
  local a, b = strip(text or ""):match("^%s*(.-)%s*%.%.%s*(.-)%s*$")
  if a then return a, b end
  if o.a and o.b then return o.a, o.b end
  if o.from and o.to then return o.from, o.to end
  bad("Grenzen fehlen, etwa 1..6")
end

local make_ = {}
function make_.binomial(o)
  local n = whole(o, "n")
  local p, pq, style = param(o, "p")
  if p < 0 or p > 1 then bad("p muss zwischen 0 und 1 liegen") end
  local q = Q.value(1 - pq)
  return { discrete = true, lo = 0, hi = n, n = n, p = p, pq = pq, style = style,
    density = function(k) return binomial(k, n, p, q) end,
    tails = function(k) local u, l = ibeta(p, k + 1, n - k, q) return l, u end,
    pmfq = n <= 60 and function(k) return choose(n, k) * pq ^ k * (1 - pq) ^ (n - k) end or nil,
    mean = n * p, var = n * p * q, meanq = pq * n, varq = pq * (1 - pq) * n,
    mode = min(n, floor((n + 1) * p + 1e-12)) }
end
function make_.hypergeometric(o)
  local A, M, n = whole(o, "N"), whole(o, "M"), whole(o, "n")
  if M > A or n > A then bad("M und n duerfen nicht groesser als N sein") end
  local lo, hi = max(0, n + M - A), min(n, M)
  local p = n / A
  local function f(k) return binomial(k, M, p) * binomial(n - k, A - M, p) / binomial(n, A, p) end
  if n == A or n == 0 then f = function(k) return k == lo and 1 or 0 end end
  local function tails(k)
    local l, u = 0, 0
    if k * A < n * M then for i = lo, k do l = l + f(i) end return l, 1 - l end
    for i = hi, k + 1, -1 do u = u + f(i) end
    return 1 - u, u
  end
  local mq = Q.new(n * M, A)
  local vq = A > 1 and mq * Q.new(A - M, A) * Q.new(A - n, A - 1) or Q.new(0)
  return { discrete = true, lo = lo, hi = hi, N = A, M = M, n = n, density = f, tails = tails,
    pmfq = function(k) return choose(M, k) * choose(A - M, n - k) / choose(A, n) end,
    mean = Q.value(mq), var = Q.value(vq), meanq = mq, varq = vq, style = "fraction",
    mode = floor((n + 1) * (M + 1) / (A + 2) + 1e-12) }
end
make_["negative binomial"] = function(o)
  local r = whole(o, "r", { "k" })
  local p, pq, style = param(o, "p")
  if p <= 0 or p > 1 then bad("p muss groesser als 0 und hoechstens 1 sein") end
  if r < 1 then bad("r muss mindestens 1 sein") end
  local s = o.count == "failures" and r or 0          -- X zaehlt sonst die Versuche
  return { discrete = true, lo = r - s, hi = p == 1 and r - s or inf, r = r, p = p, pq = pq, style = style, shift = s,
    density = function(x) x = x + s return binomial(r, x, p) * r / x end,
    tails = function(x) return ibeta(p, r, x + s - r + 1) end,
    pmfq = function(x) x = x + s if x > 60 then return nil end return choose(x - 1, r - 1) * pq ^ r * (1 - pq) ^ (x - r) end,
    mean = r / p - s, var = r * (1 - p) / p ^ 2, meanq = Q.lift(r) / pq - s, varq = (1 - pq) * r / (pq * pq),
    mode = r > 1 and floor((r - 1) / p + 1e-12) + 1 - s or 1 - s }
end
function make_.geometric(o)
  o.r = "1"
  return make_["negative binomial"](o)
end
function make_.poisson(o, text)
  if not o.lambda and not o.mu and Q.parse(strip(text)) then o.lambda = text end
  local l, _, style = param(o, "lambda", { "mu", "l" })
  if l < 0 then bad("lambda darf nicht negativ sein") end
  return { discrete = true, lo = 0, hi = inf, lambda = l, style = style ~= "fraction" and style or "decimal",
    density = function(k) return poisson(k, l) end,
    tails = function(k) local u, v = igamma(k + 1, l) return v, u end,
    mean = l, var = l, mode = floor(l) }
end
function make_.uniform(o, text)
  local a, b = bounds(text, o)
  a, b = whole({ a = a }, "a"), whole({ b = b }, "b")
  if b < a then a, b = b, a end
  local m = b - a + 1
  return { discrete = true, lo = a, hi = b, m = m, style = "fraction",
    density = function() return 1 / m end,
    tails = function(k) return (k - a + 1) / m, (b - k) / m end,
    pmfq = function(k) return Q.new((k < a or k > b) and 0 or 1, m) end,
    mean = (a + b) / 2, var = (m * m - 1) / 12, meanq = Q.new(a + b, 2), varq = Q.new(m * m - 1, 12) }
end
make_["continuous uniform"] = function(o, text)
  local a, b = bounds(text, o)
  a, b = param({ a = a }, "a"), param({ b = b }, "b")
  if b <= a then bad("die obere Grenze muss groesser sein") end
  return { lo = a, hi = b, a = a, b = b, density = function() return 1 / (b - a) end,
    tails = function(x) return (x - a) / (b - a), (b - x) / (b - a) end, jumps = { a, b },
    mean = (a + b) / 2, var = (b - a) ^ 2 / 12 }
end
function make_.normal(o)
  local mu = (o.mu or o.mean) and param(o, "mu", { "mean" }) or 0
  local s = o.var and sqrt(param(o, "var")) or (o.sigma or o.sd) and param(o, "sigma", { "sd" }) or 1
  if s <= 0 then bad("sigma muss positiv sein") end
  return { lo = -inf, hi = inf, mu = mu, sigma = s,
    density = function(x) return exp(-((x - mu) / s) ^ 2 / 2) / (s * sqrt(2 * pi)) end,
    tails = function(x) return phi((x - mu) / s) end,
    mean = mu, var = s * s, mode = mu, median0 = mu }
end
function make_.exponential(o, text)
  if not o.lambda and Q.parse(strip(text)) then o.lambda = text end
  local l = o.mean and 1 / param(o, "mean") or param(o, "lambda", { "rate", "l" })
  if l <= 0 then bad("lambda muss positiv sein") end
  return { lo = 0, hi = inf, lambda = l, jumps = { 0 }, density = function(x) return l * exp(-l * x) end,
    tails = function(x) return igamma(1, l * x) end,
    mean = 1 / l, var = 1 / l ^ 2, mode = 0 }
end
local function gammalike(k, s)
  return { lo = 0, hi = inf,
    density = function(x)
      if x == 0 then return k < 1 and inf or k == 1 and 1 / s or 0 end
      if k < 1 then return poisson(k, x / s) * k / x end
      return poisson(k - 1, x / s) / s
    end,
    tails = function(x) return igamma(k, x / s) end,
    mean = k * s, var = k * s * s, mode = k >= 1 and (k - 1) * s or 0, pole = k < 1, jumps = k <= 1 and { 0 } or nil }
end
function make_.gamma(o)
  local k = param(o, "shape", { "k", "alpha" })
  local s = o.rate and 1 / param(o, "rate") or o.scale and param(o, "scale") or 1
  if k <= 0 or s <= 0 then bad("shape und scale muessen positiv sein") end
  return gammalike(k, s)
end
make_["chi squared"] = function(o, text)
  if not o.df and Q.parse(strip(text)) then o.df = text end
  local n = param(o, "df", { "n" })
  if n <= 0 then bad("df muss positiv sein") end
  local d = gammalike(n / 2, 2)
  d.df = n
  return d
end
function make_.beta(o)
  local a, b = param(o, "a", { "alpha" }), param(o, "b", { "beta" })
  if a <= 0 or b <= 0 then bad("a und b muessen positiv sein") end
  local c = exp(lgamma(a + b) - lgamma(a) - lgamma(b))
  return { lo = 0, hi = 1, a = a, b = b, jumps = { a <= 1 and 0 or nil, b <= 1 and 1 or nil },
    density = function(x)
      if x == 0 and a <= 1 then return a < 1 and inf or b end
      if x == 1 and b <= 1 then return b < 1 and inf or a end
      if a >= 1 and b >= 1 then return a + b > 2 and binomial(a - 1, a + b - 2, x) * (a + b - 1) or 1 end
      return c * x ^ (a - 1) * (1 - x) ^ (b - 1)
    end,
    tails = function(x) return ibeta(x, a, b) end,
    mean = a / (a + b), var = a * b / ((a + b) ^ 2 * (a + b + 1)),
    mode = a > 1 and b > 1 and (a - 1) / (a + b - 2) or a <= 1 and b > 1 and 0 or a > 1 and b <= 1 and 1 or a == 1 and b < 1 and 1 or b == 1 and a < 1 and 0 or nil, pole = a < 1 or b < 1 }
end
function make_.student(o, text)
  if not o.df and Q.parse(strip(text)) then o.df = text end
  local n = param(o, "df", { "n" })
  if n <= 0 then bad("df muss positiv sein") end
  local c = exp(lgamma((n + 1) / 2) - lgamma(n / 2)) / sqrt(n * pi)
  return { lo = -inf, hi = inf, df = n, median0 = 0,
    density = function(x) return c * exp(-(n + 1) / 2 * log(1 + x * x / n)) end,
    tails = function(x)
      if x == 0 then return 0.5, 0.5 end
      local u = ibeta(n / (n + x * x), n / 2, 0.5, x * x / (n + x * x)) / 2
      if x > 0 then return 1 - u, u end
      return u, 1 - u
    end,
    mean = n > 1 and 0 or nil, var = n > 2 and n / (n - 2) or nil, mode = 0 }
end
function make_.fisher(o)
  local a, b = param(o, "df1", { "m" }), param(o, "df2", { "n" })
  if a <= 0 or b <= 0 then bad("df1 und df2 muessen positiv sein") end
  return { lo = 0, hi = inf, df1 = a, df2 = b, median0 = 1,
    density = function(x)
      if x == 0 then return a < 2 and inf or a == 2 and 1 or 0 end
      local y = a * x + b
      -- Dichte ueber die Betadichte von u = a x / (a x + b)
      local lu = lgamma((a + b) / 2) - lgamma(a / 2) - lgamma(b / 2) + (a / 2 - 1) * log(a * x / y) + (b / 2 - 1) * log(b / y)
      return exp(lu) * a * b / (y * y)
    end,
    tails = function(x) return ibeta(a * x / (a * x + b), a / 2, b / 2, b / (a * x + b)) end,
    mean = b > 2 and b / (b - 2) or nil,
    var = b > 4 and 2 * b * b * (a + b - 2) / (a * (b - 2) ^ 2 * (b - 4)) or nil,
    infinite = { mean = b <= 2, var = b > 2 and b <= 4 },
    mode = a > 2 and (a - 2) / a * b / (b + 2) or 0, pole = a < 2, jumps = a <= 2 and { 0 } or nil }
end
------------------------------------------------------------------------
-- 3b. Weitere Verteilungen
------------------------------------------------------------------------
-- infinite = { mean=, var= }: das Moment ist unendlich (sonst gibt es keines)
-- eps: Rand, der im Bild wegfaellt, bei Verteilungen mit langen Auslaeufern
function make_.bernoulli(o, text)
  if not o.p and Q.parse(strip(text)) then o.p = text end
  o.n = "1"
  local d = make_.binomial(o)
  d.mode = d.p > 0.5 and 1 or d.p < 0.5 and 0 or nil
  return d
end
function make_.logarithmic(o, text)
  if not o.p and Q.parse(strip(text)) then o.p = text end
  local p = param(o, "p")
  if p <= 0 or p >= 1 then bad("p muss zwischen 0 und 1 liegen") end
  local c = -1 / log(1 - p)
  if p < 1e-3 then c = 1 / (p * (1 + p * (1 / 2 + p * (1 / 3 + p * (1 / 4 + p / 5))))) end
  return { discrete = true, lo = 1, hi = inf, p = p, style = "decimal", factor = c,
    density = function(k) return c * exp(k * log(p)) / k end,
    tails = function(k)
      local s, t, j = 0, exp((k + 1) * log(p)), floor(k) + 1
      while true do
        local e = t / j
        s = s + e
        if e < s * 1e-17 * (1 - p) or e == 0 then break end
        t, j = t * p, j + 1
      end
      return 1 - c * s, c * s
    end,
    mean = c * p / (1 - p), var = c * p * (1 - c * p) / (1 - p) ^ 2, mode = 1 }
end
function make_.zipf(o, text)
  if not o.s and Q.parse(strip(text)) then o.s = text end
  local s = param(o, "s", { "a" })
  if o.N then
    local n = whole(o, "N")
    if n < 1 or n > 1000000 then bad("N muss zwischen 1 und 1000000 liegen") end
    local H = { [0] = 0 }
    for k = 1, n do H[k] = H[k - 1] + k ^ -s end
    local m1, m2 = 0, 0
    for k = 1, n do m1 = m1 + k ^ (1 - s) end
    m1 = m1 / H[n]
    for k = 1, n do m2 = m2 + (k - m1) ^ 2 * k ^ -s end
    return { discrete = true, lo = 1, hi = n, s = s, N = n, style = "decimal", norm = H[n],
      density = function(k) return k ^ -s / H[n] end,
      tails = function(k) k = floor(k) return H[k] / H[n], (H[n] - H[k]) / H[n] end,
      mean = m1, var = m2 / H[n], mode = s > 0 and 1 or s < 0 and n or nil }
  end
  if s <= 1 then bad("ohne N muss s groesser als 1 sein") end
  local z = zeta(s)
  local m = s > 2 and zeta(s - 1) / z or nil
  return { discrete = true, lo = 1, hi = inf, s = s, style = "decimal", norm = z, eps = s < 2 and 0.1 or 0.02,
    density = function(k) return k ^ -s / z end,
    tails = function(k) local u = zeta(s, floor(k) + 1) / z return 1 - u, u end,
    mean = m, var = s > 3 and zeta(s - 2) / z - m * m or nil, mode = 1,
    infinite = { mean = s <= 2, var = s > 2 and s <= 3 } }
end
function make_.triangular(o)
  local a, b = param(o, "a", { "from" }), param(o, "b", { "to" })
  local c = (o.c or o.mode) and param(o, "c", { "mode" }) or (a + b) / 2
  if not (a < b and a <= c and c <= b) then bad("es muss a <= c <= b und a < b gelten") end
  return { lo = a, hi = b, a = a, b = b, c = c, jumps = { a == c and a or nil, b == c and b or nil },
    density = function(x)
      if x < c then return 2 * (x - a) / ((b - a) * (c - a)) elseif x > c then return 2 * (b - x) / ((b - a) * (b - c)) end
      return 2 / (b - a)
    end,
    tails = function(x)
      if x <= c then local l = c > a and (x - a) ^ 2 / ((b - a) * (c - a)) or 0 return l, 1 - l end
      local u = (b - x) ^ 2 / ((b - a) * (b - c))
      return 1 - u, u
    end,
    mean = (a + b + c) / 3, var = (a * a + b * b + c * c - a * b - a * c - b * c) / 18, mode = c }
end
function make_.lognormal(o)
  local mu = o.mu and param(o, "mu") or 0
  local s = o.sigma and param(o, "sigma") or 1
  if s <= 0 then bad("sigma muss positiv sein") end
  local w = s * s
  return { lo = 0, hi = inf, mu = mu, sigma = s, trim = "upper", eps = 0.01, median0 = exp(mu),
    density = function(x) if x <= 0 then return 0 end return exp(-((log(x) - mu) / s) ^ 2 / 2) / (x * s * sqrt(2 * pi)) end,
    tails = function(x) if x <= 0 then return 0, 1 end return phi((log(x) - mu) / s) end,
    mean = exp(mu + w / 2), var = (exp(w) - 1) * exp(2 * mu + w), mode = exp(mu - w) }
end
function make_.logistic(o)
  local mu = (o.mu or o.mean) and param(o, "mu", { "mean" }) or 0
  local s = (o.s or o.scale) and param(o, "s", { "scale" }) or 1
  if s <= 0 then bad("s muss positiv sein") end
  return { lo = -inf, hi = inf, mu = mu, s = s, median0 = mu,
    density = function(x) local e = exp(-abs(x - mu) / s) return e / (s * (1 + e) ^ 2) end,
    tails = function(x) local z = (x - mu) / s return 1 / (1 + exp(-z)), 1 / (1 + exp(z)) end,
    mean = mu, var = (pi * s) ^ 2 / 3, mode = mu }
end
function make_.laplace(o)
  local mu = (o.mu or o.mean) and param(o, "mu", { "mean" }) or 0
  local s = (o.s or o.scale) and param(o, "s", { "scale" }) or 1
  if s <= 0 then bad("s muss positiv sein") end
  return { lo = -inf, hi = inf, mu = mu, s = s, median0 = mu,
    density = function(x) return exp(-abs(x - mu) / s) / (2 * s) end,
    tails = function(x)
      local u = exp(-abs(x - mu) / s) / 2
      if x > mu then return 1 - u, u end
      return u, 1 - u
    end,
    mean = mu, var = 2 * s * s, mode = mu }
end
function make_.rayleigh(o)
  local s = (o.sigma or o.s or o.scale) and param(o, "sigma", { "s", "scale" }) or 1
  if s <= 0 then bad("sigma muss positiv sein") end
  return { lo = 0, hi = inf, sigma = s,
    density = function(x) return x / (s * s) * exp(-(x / s) ^ 2 / 2) end,
    tails = function(x) return igamma(1, (x / s) ^ 2 / 2) end,
    mean = s * sqrt(pi / 2), var = (2 - pi / 2) * s * s, mode = s }
end
-- Betrag der Geschwindigkeit: sigma = sqrt(k T / m)
function make_.maxwell(o)
  local s = (o.sigma or o.s or o.scale) and param(o, "sigma", { "s", "scale" }) or 1
  if s <= 0 then bad("sigma muss positiv sein") end
  return { lo = 0, hi = inf, sigma = s,
    density = function(x) return sqrt(2 / pi) * x * x / s ^ 3 * exp(-(x / s) ^ 2 / 2) end,
    tails = function(x) return igamma(1.5, (x / s) ^ 2 / 2) end,
    mean = 2 * s * sqrt(2 / pi), var = (3 - 8 / pi) * s * s, mode = sqrt(2) * s }
end
-- Maximum vieler Werte: P(X<=x) = exp(-exp(-(x-mu)/beta))
function make_.gumbel(o)
  local mu = o.mu and param(o, "mu") or 0
  local b = (o.beta or o.s or o.scale) and param(o, "beta", { "s", "scale" }) or 1
  if b <= 0 then bad("beta muss positiv sein") end
  return { lo = -inf, hi = inf, mu = mu, beta = b, median0 = mu - b * log(log(2)),
    density = function(x) local z = (x - mu) / b if z < -700 then return 0 end return exp(-z - exp(-z)) / b end,
    tails = function(x)
      local z = (x - mu) / b
      if z < -700 then return 0, 1 end
      local u, l = igamma(1, exp(-z))
      return l, u
    end,
    mean = mu + b * 0.57721566490153286, var = (pi * b) ^ 2 / 6, mode = mu }
end
function make_.weibull(o)
  local k = param(o, "shape", { "k" })
  local l = o.rate and 1 / param(o, "rate") or (o.scale or o.lambda) and param(o, "scale", { "lambda" }) or 1
  if k <= 0 or l <= 0 then bad("shape und scale muessen positiv sein") end
  local g = function(i) return exp(lgamma(1 + i / k)) end
  -- fuer grosse k ist die Differenz der Momente ungenau, dann wird ueber v = (x/l)^k integriert
  local m = g(1)
  local v = k < 20 and g(2) - m * m or quad(function(t) return (exp(log(t) / k) - m) ^ 2 * exp(-t) end, 0, 1) + quad(function(t) return (exp(log(t) / k) - m) ^ 2 * exp(-t) end, 1, inf)
  return { lo = 0, hi = inf, shape = k, scale = l, jumps = k <= 1 and { 0 } or nil, pole = k < 1, eps = k < 1 and 0.02 or nil,
    trim = k > 5 or nil,
    density = function(x)
      if x == 0 then return k < 1 and inf or k == 1 and 1 / l or 0 end
      local z = (x / l) ^ k
      return k * z * exp(-z) / x
    end,
    tails = function(x) return igamma(1, (x / l) ^ k) end,
    mean = l * m, var = l * l * v, mode = k > 1 and l * ((k - 1) / k) ^ (1 / k) or 0 }
end
function make_.pareto(o)
  local a = param(o, "shape", { "alpha", "k" })
  local m = (o.min or o.xmin) and param(o, "min", { "xmin" }) or 1
  if a <= 0 or m <= 0 then bad("shape und min muessen positiv sein") end
  return { lo = m, hi = inf, shape = a, min = m, jumps = { m }, eps = a <= 1 and 0.1 or 0.02,
    density = function(x) return a / x * exp(a * log(m / x)) end,
    tails = function(x) return igamma(1, a * log(x / m)) end,
    mean = a > 1 and a * m / (a - 1) or nil, var = a > 2 and a * m * m / ((a - 1) ^ 2 * (a - 2)) or nil, mode = m,
    infinite = { mean = a <= 1, var = a > 1 and a <= 2 } }
end
function make_.cauchy(o)
  local t = (o.t or o.center or o.mu) and param(o, "t", { "center", "mu" }) or 0
  local s = (o.s or o.scale or o.gamma) and param(o, "s", { "scale", "gamma" }) or 1
  if s <= 0 then bad("s muss positiv sein") end
  return { lo = -inf, hi = inf, t = t, s = s, median0 = t, eps = 0.03,
    density = function(x) local z = (x - t) / s return 1 / (pi * s * (1 + z * z)) end,
    tails = function(x)
      local z = (x - t) / s
      if z == 0 then return 0.5, 0.5 end
      local u = math.atan(1, abs(z)) / pi
      if z > 0 then return 1 - u, u end
      return u, 1 - u
    end, mode = t }
end
make_["bose einstein"] = function(o)
  local s = o.s and param(o, "s") or 2
  local mu = o.mu and param(o, "mu") or 0
  local c = o.scale and param(o, "scale") or 1
  if c <= 0 then bad("scale muss positiv sein") end
  local m = mu / c
  if m > 0 then bad("mu darf nicht positiv sein") end
  if s <= (m == 0 and 0 or -1) then bad("s ist zu klein: fuer mu=0 muss s>0 sein, sonst s>-1") end
  local lg, z = lgamma(s + 1), bose(s + 1, m)
  local function f(x)                    -- Dichte fuer scale=1
    if x == 0 then
      if m < 0 then return s < 0 and inf or s == 0 and 1 / (exp(-m) - 1) / z or 0 end
      return s < 1 and inf or s == 1 and 1 / z or 0
    end
    local y = x - m
    return exp(s * log(x) - lg - y) / (y < 1e-5 and y - y * y / 2 or 1 - exp(-y)) / z
  end
  local function lower(x)
    if m == 0 or x <= -m then return quad(f, 0, x) end
    return quad(f, 0, -m) + quad(f, -m, x)
  end
  local function upper(x)
    local t = 0
    for j = 1, 2000 do
      local _, u = igamma(s + 1, j * x)
      local e = exp(j * m) * j ^ -(s + 1) * u
      t = t + e
      if e < 1e-17 * t or e == 0 then break end
    end
    return t / z
  end
  local r = {}
  for i = 1, 4 do r[i] = exp(lgamma(s + 1 + i) - lg) * bose(s + 1 + i, m) / z end
  local mode
  if s > (m == 0 and 1 or 0) then          -- s (1 - e^(m-x)) = x
    local a, b = 1e-12, s
    for _ = 1, 100 do local h = (a + b) / 2 if s * (1 - exp(m - h)) > h then a = h else b = h end end
    mode = c * (a + b) / 2
  else mode = 0 end
  return { lo = 0, hi = inf, s = s, mu = mu, scale = c, raw = r, norm = z, pole = f(0) == inf, jumps = f(0) > 0 and { 0 } or nil,
    density = function(x) return f(x / c) / c end,
    tails = function(x)
      x = x / c
      if x > max(1, s) then local u = upper(x) return 1 - u, u end
      local l = lower(x)
      return l, 1 - l
    end,
    mean = c * r[1], var = c * c * (r[2] - r[1] ^ 2), mode = mode }
end
-- Mittel einer Funktion der Standardnormalverteilung
local function gaussmean(g)
  local s, h = 0, 1 / 16
  for i = -152, 152 do local z = i * h s = s + g(z) * exp(-z * z / 2) end
  return s * h / sqrt(2 * pi)
end
V.gaussmean = gaussmean
function make_.vasicek(o)
  local p, r = param(o, "p", { "pd" }), param(o, "rho", { "r2", "R2" })
  if p <= 0 or p >= 1 or r <= 0 or r >= 1 then bad("p und rho muessen zwischen 0 und 1 liegen") end
  local c, a, b = probit(p), sqrt(1 - r), sqrt(r)
  local function y(x) return (a * probit(x) - c) / b end
  local function at(z) return (phi((c + b * z) / a)) end      -- Ausfallquote zum Faktor z
  local v = gaussmean(function(z) return (at(z) - p) ^ 2 end)
  return { lo = 0, hi = 1, p = p, rho = r, at = at, pole = r > 0.5, trim = r <= 0.5,
    density = function(x)
      if x <= 0 or x >= 1 then return r < 0.5 and 0 or r > 0.5 and inf or abs(c) < 1e-15 and 1 or (x <= 0) == (c < 0) and inf or 0 end
      local u, t = probit(x), y(x)
      return a / b * exp((u * u - t * t) / 2)
    end,
    tails = function(x) return phi(y(x)) end,
    mean = p, var = v, mode = r < 0.5 and (phi(a / (1 - 2 * r) * c)) or nil }
end
-- nichtzentrale t-Verteilung: T = (Z + delta) / sqrt(W/n) mit W aus der Chi-Quadrat-Verteilung
local function noncentral(n, dl)
  local lc = (n / 2) * log(n / 2) - lgamma(n / 2) + log(2)
  local function g(s) return s > 0 and exp(lc + (n - 1) * log(s) - n * s * s / 2) or 0 end     -- Dichte von sqrt(W/n)
  local top = sqrt(max(0, n - 1) / n)
  local w = 1 / sqrt(2 * n)
  local function integral(f, t)
    local C = { 0, max(0, top - 5 * w), top, top + 5 * w, top + 14 * w }
    if t and t ~= 0 then for _, e in ipairs { -8, -3, 0, 3, 8 } do C[#C + 1] = (dl + e) / t end end
    table.sort(C)
    local s, last = 0, 0
    for _, c in ipairs(C) do
      if c > last * (1 + 1e-9) and c <= top + 14 * w + 1e-12 then s = s + quad(f, last, c) last = c end
    end
    return s
  end
  local moments = {}
  local m = { dl, 1 + dl ^ 2, 3 * dl + dl ^ 3, 3 + 6 * dl ^ 2 + dl ^ 4 }
  for i = 1, 4 do if n > i then moments[i] = exp(i / 2 * log(n / 2) + lgamma((n - i) / 2) - lgamma(n / 2)) * m[i] end end
  local d = { lo = -inf, hi = inf, df = n, delta = dl, family = "noncentral student", median0 = dl, eps = n <= 2 and 0.02 or nil, raw = moments, integral = integral, sdensity = g,
    density = function(t) return integral(function(s) return s * g(s) * exp(-(t * s - dl) ^ 2 / 2) end, t) / sqrt(2 * pi) end,
    tails = function(t)
      if t == 0 then return phi(-dl) end
      local l = integral(function(s) return g(s) * (phi(t * s - dl)) end, t)
      if l < 0.5 then return l, 1 - l end
      local u = integral(function(s) return g(s) * (phi(dl - t * s)) end, t)
      return 1 - u, u
    end,
    mean = moments[1], var = n > 2 and n * (1 + dl * dl) / (n - 2) - moments[1] ^ 2 or nil,
    infinite = { var = n > 1 and n <= 2 } }
  return d
end
local central = make_.student
function make_.student(o, text)
  local dl = (o.delta or o.ncp) and param(o, "delta", { "ncp" }) or 0
  local d = central(o, text)
  if dl ~= 0 then d = noncentral(d.df, dl) end
  d.infinite = { var = d.df > 1 and d.df <= 2 }
  if d.df <= 2 then d.eps = 0.02 end
  return d
end
V.names = {}
for k in pairs(make_) do V.names[k] = true end

function V.new(name, text, warn)
  warn = warn or function() end
  text = strip(text == true and "" or tostring(text or ""))
  local o = {}
  for _, it in ipairs(K.parse(text).order) do if it.v ~= nil then o[it.k] = it.v end end
  if not make_[name] then warn("Verteilung '" .. name .. "' unbekannt") return nil end
  local ok, d = pcall(make_[name], o, text)
  if not ok then warn(name .. ": " .. tostring(d)) return nil end
  d.name = d.family or name
  return make(d)
end

-- Wertetabelle: L = { {x=Zahl, xq=Bruch, p=Bruch, text=..}, ... }
function V.custom(L, style)
  table.sort(L, function(a, b) return a.x < b.x end)
  local T = {}
  for _, e in ipairs(L) do       -- gleiche Werte zusammenfassen
    local l = T[#T]
    if l and abs(l.x - e.x) < 1e-12 then l.p = l.p + e.p
    else T[#T + 1] = { x = e.x, xq = e.xq or Q.lift(e.x), p = e.p, text = e.text } end
  end
  local m, s = Q.new(0), Q.new(0)
  local X, at, sum = {}, {}, Q.new(0)
  for i, e in ipairs(T) do
    m = m + e.xq * e.p
    s = s + e.xq * e.xq * e.p
    sum = sum + e.p
    e.sum = sum
    X[i], at[e.x] = e.x, e
  end
  local function find(x) for _, e in ipairs(T) do if abs(e.x - x) < 1e-9 then return e end end end
  local v = s - m * m
  local best = T[1]
  for _, e in ipairs(T) do if Q.value(e.p) > Q.value(best.p) + 1e-12 then best = e end end
  return make { name = "values", discrete = true, points = X, table = T, lo = X[1], hi = X[#X], style = style,
    density = function(x) local e = find(x) return e and Q.value(e.p) or 0 end,
    tails = function(x)
      local c = 0
      for _, e in ipairs(T) do if e.x <= x + 1e-9 then c = Q.value(e.sum) end end
      return c, 1 - c
    end,
    pmfq = function(x) local e = find(x) return e and e.p or Q.new(0) end,
    mean = Q.value(m), var = Q.value(v), meanq = m, varq = v, mode = best and best.x }
end
-- eigene Dichte f auf [a,b]; b oder a duerfen unendlich sein
function V.density(f, a, b, warn)
  local function integral(g, u, v)
    if v <= u then return 0 end
    if u == -inf and v == inf then return integral(g, -inf, 0) + integral(g, 0, inf) end
    if v == inf then return N.integrate_inf(g, u, 1e-10) end
    if u == -inf then return N.integrate_inf(function(t) return g(-t) end, -v, 1e-10) end
    local s, n = 0, 8          -- in Stuecken, damit Knicke und schmale Berge gefunden werden
    for i = 1, n do s = s + N.integrate(g, u + (v - u) * (i - 1) / n, u + (v - u) * i / n, 1e-11) end
    return s
  end
  local all = integral(f, a, b)
  if abs(all - 1) > 1e-6 and warn then warn("die Dichte hat das Integral " .. S.fmt(all, 6) .. " statt 1") end
  local mean = integral(function(x) return x * f(x) end, a, b)
  local var = integral(function(x) return (x - mean) ^ 2 * f(x) end, a, b)
  return make { name = "density", lo = a, hi = b, density = f, jumps = { a, b }, area = all,
    tails = function(x) return integral(f, a, x), integral(f, x, b) end, mean = mean, var = var }
end

------------------------------------------------------------------------
-- 4. Ereignisse
------------------------------------------------------------------------
local rels = { ["<="] = true, [">="] = true, ["~="] = true, ["<"] = true, [">"] = true, ["="] = true }
local function close(a, b) return a == b or abs(a) ~= inf and abs(b) ~= inf and abs(a - b) <= 1e-9 * max(1, abs(a), abs(b)) end
local function compare(a, op, b)
  local eq = close(a, b)
  if op == "=" then return eq elseif op == "~=" then return not eq end
  if op == "<=" then return eq or a < b elseif op == ">=" then return eq or a > b end
  if op == "<" then return not eq and a < b end
  return not eq and a > b
end
local function normalize(s)
  s = s:gsub("\\leqslant", "<="):gsub("\\geqslant", ">="):gsub("\\leq?%f[%A]", "<="):gsub("\\geq?%f[%A]", ">=")
    :gsub("\\neq?%f[%A]", "~="):gsub("\\lt%f[%A]", "<"):gsub("\\gt%f[%A]", ">"):gsub("≤", "<="):gsub("≥", ">="):gsub("≠", "~=")
    :gsub("\\land%f[%A]", " and "):gsub("\\cap%f[%A]", " and "):gsub("\\lor%f[%A]", " or "):gsub("\\cup%f[%A]", " or ")
    :gsub("\\neg%f[%A]", " not "):gsub("\\[lr]?vert%f[%A]", "|"):gsub("\\cdot%f[%A]", "*"):gsub("!=", "~=")
    :gsub("\\[,;! ]", ""):gsub("\\frac%s*(%b{})%s*(%b{})", function(a, b) return "((" .. a:sub(2, -2) .. ")/(" .. b:sub(2, -2) .. "))" end)
    :gsub("\\sqrt%s*(%b{})", function(a) return "sqrt(" .. a:sub(2, -2) .. ")" end)
    :gsub("{,}", "."):gsub("\\(%a+)", "%1"):gsub("%-%s*%-", "+")     -- in Lua beginnt -- einen Kommentar
  return s
end
V.normalize = normalize
function V.env(d)
  return K.mathenv("deg", { mu = d.mean, sigma = d.var and sqrt(d.var), n = d.n, p = d.p, lambda = d.lambda })
end
function V.number(s, d)
  s = normalize(s):gsub("(%d)%s*(%a)", function(a, b) return b:match("[eE]") and a .. b or a .. "*" .. b end)
  return K.eval(s, d and V.env(d))
end
-- Teil einer Ungleichung: Zahl oder a + b X, auch im Betrag
local function side(s, X, d)
  s = S.trim(s)
  local c = V.number(s, d)
  if c then return { c = c } end
  local inner = s:match("^|(.*)|$")
  local t = (" " .. (inner or s) .. " "):gsub("(%d)%s*%f[%a]", "%1*")
  local hit
  t = t:gsub("%f[%w_]" .. X:gsub("%p", "%%%0") .. "%f[^%w_]", function() hit = true return "(XX)" end)
  if not hit then error("'" .. s .. "' nicht lesbar", 0) end
  local e = V.env(d)
  local function at(x)
    e.XX = x
    return K.eval(t, e) or error("'" .. s .. "' nicht lesbar", 0)
  end
  local a = at(0)
  local b = at(1) - a
  if abs(at(2) - a - 2 * b) > 1e-9 or b == 0 then error("'" .. s .. "' muss linear in " .. X .. " sein", 0) end
  return { a = a, b = b, abs = inner ~= nil }
end
local function apply(g, x) if g.c then return g.c end local y = g.a + g.b * x return g.abs and abs(y) or y end
-- Text -> { holds = function(x), at = Sprungstellen }
function V.event(text, d, X)
  X = X or "X"
  local cuts = {}
  local parse
  local function chain(s)
    -- in Seiten und Vergleichszeichen zerlegen
    local parts, ops, cur, depth, i = {}, {}, "", 0, 1
    while i <= #s do
      local c, two = s:sub(i, i), s:sub(i, i + 1)
      if c == "(" or c == "{" then depth = depth + 1 elseif c == ")" or c == "}" then depth = depth - 1 end
      local op = depth == 0 and (rels[two] and two or rels[c] and c)
      if op then parts[#parts + 1], ops[#ops + 1], cur = cur, op, "" i = i + #op
      else cur = cur .. c i = i + 1 end
    end
    parts[#parts + 1] = cur
    if #ops == 0 then error("'" .. s .. "' enthaelt keinen Vergleich", 0) end
    local G = {}
    for k, p in ipairs(parts) do G[k] = side(p, X, d) end
    for k = 1, #ops do
      local g, h = G[k], G[k + 1]
      if g.c then g, h = h, g end
      if not g.c then
        if not h.c then error("'" .. s .. "': auf einer Seite muss eine Zahl stehen", 0) end
        for _, y in ipairs(g.abs and { h.c, -h.c } or { h.c }) do
          local x = (y - g.a) / g.b
          if close(x, floor(x + 0.5)) then x = floor(x + 0.5) end
          cuts[#cuts + 1] = x
        end
      end
    end
    return function(x)
      for k, op in ipairs(ops) do if not compare(apply(G[k], x), op, apply(G[k + 1], x)) then return false end end
      return true
    end
  end
  local function find(s, word)        -- Wort auf oberster Ebene
    local depth = 0
    for i = 1, #s do
      local c = s:sub(i, i)
      if c == "(" then depth = depth + 1 elseif c == ")" then depth = depth - 1 end
      if depth == 0 and s:sub(i, i + #word - 1) == word and not s:sub(i - 1, i - 1):match("%w") and not s:sub(i + #word, i + #word):match("%w") then return i end
    end
  end
  function parse(s)
    s = S.trim(s)
    local i = find(s, "or")
    if i then local a, b = parse(s:sub(1, i - 1)), parse(s:sub(i + 2)) return function(x) return a(x) or b(x) end end
    i = find(s, "and")
    if i then local a, b = parse(s:sub(1, i - 1)), parse(s:sub(i + 3)) return function(x) return a(x) and b(x) end end
    if s:match("^not%f[%W]") then local a = parse(s:sub(4)) return function(x) return not a(x) end end
    if s:match("^%b()$") and s:find("[<>=]") then return parse(s:sub(2, -2)) end
    return chain(s)
  end
  local ok, f = pcall(parse, strip(normalize(text)))
  if not ok then return nil, f end
  table.sort(cuts)
  local at = {}
  for _, x in ipairs(cuts) do if not at[1] or not close(at[#at], x) then at[#at + 1] = x end end
  return { holds = f, at = at, text = text }
end
function V.meet(E, F)
  local at = {}
  for _, x in ipairs(E.at) do at[#at + 1] = x end
  for _, x in ipairs(F.at) do at[#at + 1] = x end
  table.sort(at)
  local u = {}
  for _, x in ipairs(at) do if not u[1] or not close(u[#u], x) then u[#u + 1] = x end end
  return { holds = function(x) return E.holds(x) and F.holds(x) end, at = u }
end
-- Ereignis als Liste von Intervallen { a, b, mit a?, mit b? }
function V.intervals(E)
  local at, L, cur = E.at, {}, nil
  local function add(a, b, ca, cb, yes)
    if not yes then cur = nil return end
    if cur then cur[2], cur[4] = b, cb else cur = { a, b, ca, cb } L[#L + 1] = cur end
  end
  local m = #at
  if m == 0 then add(-inf, inf, false, false, E.holds(0)) return L end
  add(-inf, at[1], false, false, E.holds(at[1] - 1 - abs(at[1])))
  for i, x in ipairs(at) do
    add(x, x, true, true, E.holds(x))
    local y = at[i + 1]
    if y then add(x, y, false, false, E.holds((x + y) / 2)) else add(x, inf, false, false, E.holds(x + 1 + abs(x))) end
  end
  return L
end
-- kleinster und groesster Wert einer ganzzahligen Zufallsgroesse im Intervall
function V.integers(d, I)
  local a, b = I[1], I[2]
  if a ~= -inf then local c = ceil(a - 1e-9) if not I[3] and close(c, a) then c = c + 1 end a = c end
  if b ~= inf then local c = floor(b + 1e-9) if not I[4] and close(c, b) then c = c - 1 end b = c end
  return max(a, d.lo), min(b, d.hi)
end
function V.values(d, I)               -- Werte einer Tabelle im Intervall
  local L = {}
  for _, x in ipairs(d.points) do
    if (x > I[1] or I[3] and close(x, I[1])) and not (not I[3] and close(x, I[1]))
      and (x < I[2] or I[4] and close(x, I[2])) and not (not I[4] and close(x, I[2])) then L[#L + 1] = x end
  end
  return L
end
local function sumup(d, a, b)         -- a..b ganzzahlig
  if b < a then return Q.new(0) end
  if a <= d.lo and b >= d.hi then return Q.new(1) end
  if d.pmfq and b - a <= 60 and b ~= inf then
    local s = Q.new(0)
    for k = a, b do
      local v = d.pmfq(k)
      if not v then s = nil break end
      s = s + v
      if not Q.precise(s) then s = nil break end
    end
    if s and Q.exact(s) then return s end
  end
  if d.pmfq and a <= d.lo and d.hi ~= inf and d.hi - b <= 60 or d.pmfq and b >= d.hi and a - d.lo <= 60 then
    local s = Q.new(1)
    for k = a <= d.lo and b + 1 or d.lo, a <= d.lo and d.hi or a - 1 do
      local v = d.pmfq(k)
      if not v then s = nil break end
      s = s - v
      if not Q.precise(s) then s = nil break end
    end
    if s and Q.exact(s) then return s end
  end
  if b - a < 25 then
    local s = 0
    for k = a, b do s = s + d:f(k) end
    return Q.float(s)
  end
  if d:cdf(a - 1) > 0.5 then return Q.float(max(0, d:sf(a - 1) - d:sf(b))) end
  return Q.float(max(0, b == inf and d:sf(a - 1) or d:cdf(b) - d:cdf(a - 1)))
end
function V.prob(d, E)
  local s = Q.new(0)
  for _, I in ipairs(V.intervals(E)) do
    if d.points then for _, x in ipairs(V.values(d, I)) do s = s + d.pmfq(x) end
    elseif d.discrete then s = s + sumup(d, V.integers(d, I))
    elseif I[2] > I[1] then
      if I[1] <= d.lo and I[2] >= d.hi then s = s + 1
      elseif I[1] <= d.lo then s = s + Q.float(d:cdf(I[2]))
      elseif I[2] >= d.hi then s = s + Q.float(d:sf(I[1]))
      elseif d:cdf(I[1]) > 0.5 then s = s + Q.float(d:sf(I[1]) - d:sf(I[2]))
      else s = s + Q.float(d:cdf(I[2]) - d:cdf(I[1])) end
    end
  end
  return s
end
-- kleinstes n mit P(mindestens k Treffer) >= c
function V.trials(p, k, c)
  if p <= 0 or c >= 1 then return nil end
  local function ok(n) return n >= k and (ibeta(p, k, n - k + 1)) >= c - 1e-13 end
  local a, b = k - 1, k
  while not ok(b) do a = b b = b * 2 if b > 1e12 then return nil end end
  while b - a > 1 do local m = (a + b) // 2 if ok(m) then b = m else a = m end end
  return b
end

-- Umkehrung der Verteilungsfunktion mit Tabelle; in den Raendern genau ueber d:quantile
function V.sampler(d, rng)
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

return V
