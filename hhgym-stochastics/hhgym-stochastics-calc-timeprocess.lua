-- hhgym-stochastics-calc-timeprocess.lua -- Zufallsprozesse in stetiger Zeit
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local R = require('hhgym-stochastics-calc-timeprocess')
--   R.poisson(rate, T, rng)               Zeitpunkte der Ereignisse in (0,T]
--   q = R.queue{arrival=, service=, servers=1, capacity=}    Warteschlange M/M/c/K
--     q.rho Auslastung, q.p(n) Wahrscheinlichkeit fuer n Kunden, q.L, q.Lq, q.W, q.Wq (nil: waechst unbegrenzt)
--     q.wait P(ein Kunde muss warten), q.loss P(abgewiesen), q.busy mittlere Zahl besetzter Schalter
--     q.tail(t) P(Wartezeit > t)            nur ohne capacity
--     q.simulate(T, rng, start) -> Schritte {t, n}, dazu die mittlere Kundenzahl
--   b = R.brownian{drift=, volatility=, start=, kind=standard|geometric|bridge, time=, finish=}
--     b.mean(t), b.var(t), b.dist(t) Name und Angaben der Verteilung zur Zeit t
--     b.path(steps, rng) -> Liste {t, x};  b.hit(a, t) P(a wird bis t erreicht)
local R = {}
local V = require("hhgym-cas-distributions")
local floor, sqrt, exp, log, inf = math.floor, math.sqrt, math.exp, math.log, math.huge
local min, max = math.min, math.max
local function bad(s) error(s, 0) end

function R.poisson(rate, T, rng)
  if not (rate > 0) or not (T > 0) then bad("rate und time muessen positiv sein") end
  if rate * T > 20000 then bad("zu viele Ereignisse") end
  local E, t = {}, 0
  while true do
    t = t - log(rng.uniform()) / rate
    if t > T then return E end
    E[#E + 1] = t
  end
end

function R.queue(o)
  local l, u, c, K = o.arrival, o.service, o.servers or 1, o.capacity
  if not l or not u or l <= 0 or u <= 0 then bad("die Warteschlange braucht arrival und service (Raten, positiv)") end
  if c ~= floor(c) or c < 1 or c > 1000 then bad("servers muss eine natuerliche Zahl sein") end
  if K and (K ~= floor(K) or K < c or K > 100000) then bad("capacity: ganze Zahl, mindestens so gross wie servers") end
  c, K = floor(c), K and floor(K)
  local a, rho = l / u, l / (c * u)
  local q = { arrival = l, service = u, servers = c, capacity = K, load = a, rho = rho, stable = K ~= nil or rho < 1 }
  function q.simulate(T, rng, start)
    local n, t, S, area = start or 0, 0, {}, 0
    S[1] = { 0, n }
    while true do
      local r1 = (K and n >= K) and 0 or l
      local r2 = min(n, c) * u
      local d = -log(rng.uniform()) / (r1 + r2)
      if t + d > T then area = area + n * (T - t) break end
      area, t = area + n * d, t + d
      n = rng.uniform() * (r1 + r2) < r1 and n + 1 or n - 1
      S[#S + 1] = { t, n }
      if #S > 500000 then bad("zu viele Ereignisse") end
    end
    return S, area / T
  end
  if not q.stable then return q end
  -- Gewichte a^n/n! bzw. mit Faktor rho ab c Kunden, relativ zum groessten, damit nichts ueberlaeuft
  local w, sum = { [0] = 0 }, nil
  for n = 1, c do w[n] = w[n - 1] + log(a / n) end
  local top = -inf
  for n = 0, c do top = max(top, w[n]) end
  sum = 0
  for n = 0, c - 1 do sum = sum + exp(w[n] - top) end
  local wc = exp(w[c] - top)
  -- Summe und erstes Moment der geometrischen Folge ab c
  local g0, g1 = 0, 0
  if K then for j = K - c, 0, -1 do local r = rho ^ j g0, g1 = g0 + r, g1 + j * r end
  else g0, g1 = 1 / (1 - rho), rho / (1 - rho) ^ 2 end
  sum = sum + wc * g0
  function q.p(n)
    if n < 0 or n ~= floor(n) or K and n > K then return 0 end
    if n <= c then return exp(w[n] - top) / sum end
    return wc * rho ^ (n - c) / sum
  end
  function q.atleast(n)
    if n <= 0 then return 1 end
    if not K and n >= c then return wc * rho ^ (n - c) / (1 - rho) / sum end
    local s = 0
    for i = 0, n - 1 do s = s + q.p(i) end
    return max(0, 1 - s)
  end
  q.Lq = wc * g1 / sum
  q.loss = K and q.p(K) or 0
  local enter = l * (1 - q.loss)
  q.enter = enter
  q.busy = enter / u
  q.L = q.Lq + q.busy
  q.W, q.Wq = q.L / enter, q.Lq / enter
  if not K then
    q.wait = q.atleast(c)
    function q.tail(t) return t < 0 and 1 or q.wait * exp(-(c * u - l) * t) end
    -- Verweilzeit: Wartezeit und Bedienung
    function q.sojourn(t)
      if t <= 0 then return 1 end
      local d = c * u - l - u
      if math.abs(d) < 1e-9 * u then return exp(-u * t) * (1 + q.wait * u * t) end
      return exp(-u * t) * (1 + q.wait * u * (1 - exp(-d * t)) / d)
    end
  else q.wait = c == K and 0 or (function() local s = 0 for n = c, K - 1 do s = s + q.p(n) end return s / (1 - q.loss) end)() end
  return q
end

local function phi(z) return (V.phi(z)) end
function R.brownian(o)
  local m, s, x0, kind = o.drift or 0, o.volatility or 1, o.start, o.kind or "standard"
  if s <= 0 then bad("volatility muss positiv sein") end
  if kind ~= "standard" and kind ~= "geometric" and kind ~= "bridge" then bad("kind=" .. kind .. " unbekannt (standard, geometric, bridge)") end
  x0 = x0 or (kind == "geometric" and 1 or 0)
  if kind == "geometric" and x0 <= 0 then bad("start muss positiv sein") end
  local T = o.time or 1
  if T <= 0 then bad("time muss positiv sein") end
  local b = { drift = m, volatility = s, start = x0, kind = kind, time = T, finish = o.finish or x0 }
  if kind == "bridge" and m ~= 0 then bad("die Bruecke hat keine drift; das Ziel ist finish") end
  local nu = m - s * s / 2
  function b.mean(t)
    if kind == "geometric" then return x0 * exp(m * t) end
    if kind == "bridge" then return x0 + (b.finish - x0) * t / T end
    return x0 + m * t
  end
  function b.var(t)
    if kind == "geometric" then return x0 ^ 2 * exp(2 * m * t) * (exp(s * s * t) - 1) end
    if kind == "bridge" then return s * s * t * (T - t) / T end
    return s * s * t
  end
  function b.quantile(t, p)
    local z = V.probit(p)
    if kind == "geometric" then return x0 * exp(nu * t + s * sqrt(t) * z) end
    return b.mean(t) + sqrt(max(0, b.var(t))) * z
  end
  function b.dist(t)
    if t <= 0 or kind == "bridge" and t >= T then bad("die Zeit muss groesser als 0" .. (kind == "bridge" and " und kleiner als time" or "") .. " sein") end
    if kind == "geometric" then return "lognormal", string.format("mu=%.17g,sigma=%.17g", log(x0) + nu * t, s * sqrt(t)) end
    return "normal", string.format("mu=%.17g,sigma=%.17g", b.mean(t), sqrt(b.var(t)))
  end
  -- Spiegelungsprinzip, mit Drift nach Bachelier-Levy
  function b.hit(a, t)
    if kind == "bridge" then
      if t ~= T then bad("bei der Bruecke nur fuer die ganze Zeit") end
      local u, v = a - x0, a - b.finish
      return u * v <= 0 and 1 or exp(-2 * u * v / (s * s * T))
    end
    local d, k = a - x0, m
    if kind == "geometric" then
      if a <= 0 then return 0 end
      d, k = log(a / x0), nu
    end
    if d == 0 then return 1 end
    if d < 0 then d, k = -d, -k end
    local r = s * sqrt(t)
    local e = 2 * k * d / (s * s)
    local z = (-d - k * t) / r
    local f = phi(z)
    return phi((k * t - d) / r) + (f > 0 and exp(e + log(f)) or 0)
  end
  function b.path(steps, rng)
    local dt, x, P = T / steps, 0, { { 0, x0 } }
    local W = { [0] = 0 }
    for i = 1, steps do x = x + rng.normal(0, sqrt(dt)) W[i] = x end
    for i = 1, steps do
      local t = T * i / steps
      if kind == "geometric" then P[i + 1] = { t, x0 * exp(nu * t + s * W[i]) }
      elseif kind == "bridge" then P[i + 1] = { t, b.mean(t) + s * (W[i] - i / steps * W[steps]) }
      else P[i + 1] = { t, x0 + m * t + s * W[i] } end
    end
    return P
  end
  return b
end
return R
