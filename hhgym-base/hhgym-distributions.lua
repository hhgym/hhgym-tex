-- hhgym-distributions.lua -- Zufallsgroessen: Verteilungen, Quantile, Kennzahlen, Ereignisse
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local V = require('hhgym-distributions')
--   local d = V.new(name, params, warn)   params: Text wie "n=50,p=0.4" oder "1..6"
--     name: siehe V.names; dazu V.custom (Wertetabelle), V.density (eigene Dichte)
--   d.discrete, d.lo, d.hi      Art und Traeger (auch +-inf)
--   d:f(x)                      Wahrscheinlichkeit P(X=x) oder Dichte
--   d:cdf(x), d:sf(x)           P(X<=x), P(X>x), beide auch in den Raendern genau
--   d:quantile(p)               kleinstes x mit P(X<=x) >= p
--   d.mean, d.var, d.mode       Kennzahlen (nil: existiert nicht); d.meanq, d.varq exakt
--   d:exact(x)                  P(X=x) als Bruch oder nil
--   V.event(text, d, "X")       Ereignis: "X<=20", "15<=X<=25", "|X-mu|>=2sigma", and or not
--   V.prob(d, E)                Wahrscheinlichkeit als hhgym-rational (exakt, wenn moeglich)
--   V.phi(z), V.binomial(k,n,p), V.ibeta(x,a,b), V.igamma(a,x)
local V = {}
local K = require("hhgym-base")
local Q = require("hhgym-rational")
local N = require("hhgym-num")
local floor, ceil, abs, exp, log, sqrt, pi, inf = math.floor, math.ceil, math.abs, math.exp, math.log, math.sqrt, math.pi, math.huge
local max, min = math.max, math.min
local strip = K.stripbraces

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
local function lgamma(x)
  if x < 1 then return lgamma(x + 1) - log(x) end
  local n = x - 1
  if n == 0 then return 0 end
  return (n + 0.5) * log(n) - n + 0.5 * log(2 * pi) + stirling(n)
end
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
  eps = eps or 1e-3
  local a, b = self.lo, self.hi
  if self.points then return a, b end
  local function wide(q) return self:quantile(q) end
  local span = b - a
  if self.discrete then
    if span <= 12 then return a, b end
    return max(a, wide(eps) - 1), min(b, wide(1 - eps) + 1)
  end
  if a == -inf or self.trim then a = wide(eps) end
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
  return { lo = 0, hi = 1, jumps = { a <= 1 and 0 or nil, b <= 1 and 1 or nil },
    density = function(x)
      if x == 0 and a <= 1 then return a < 1 and inf or b end
      if x == 1 and b <= 1 then return b < 1 and inf or a end
      if a >= 1 and b >= 1 then return a + b > 2 and binomial(a - 1, a + b - 2, x) * (a + b - 1) or 1 end
      return c * x ^ (a - 1) * (1 - x) ^ (b - 1)
    end,
    tails = function(x) return ibeta(x, a, b) end,
    mean = a / (a + b), var = a * b / ((a + b) ^ 2 * (a + b + 1)),
    mode = a > 1 and b > 1 and (a - 1) / (a + b - 2) or nil, pole = a < 1 or b < 1 }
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
    mode = a > 2 and (a - 2) / a * b / (b + 2) or 0, pole = a < 2, jumps = a <= 2 and { 0 } or nil }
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
  d.name = name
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
  if abs(all - 1) > 1e-6 and warn then warn("die Dichte hat das Integral " .. K.fmt(all, 6) .. " statt 1") end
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
  s = K.trim(s)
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
    s = K.trim(s)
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
      if not Q.exact(s) then s = nil break end
    end
    if s then return s end
  end
  if d.pmfq and a <= d.lo and d.hi ~= inf and d.hi - b <= 60 or d.pmfq and b >= d.hi and a - d.lo <= 60 then
    local s = Q.new(1)
    for k = a <= d.lo and b + 1 or d.lo, a <= d.lo and d.hi or a - 1 do
      local v = d.pmfq(k)
      if not v then s = nil break end
      s = s - v
      if not Q.exact(s) then s = nil break end
    end
    if s then return s end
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

return V
