-- hhgym-waves-calc-chaos.lua -- nichtlineare Schwingungen und Chaos
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Winkel im Bogenmass; Bewegungsgleichungen x'' = acc(x, v, t).
--   C.walk(acc, x, v, t, h, n)        n Schritte Runge-Kutta 4 -> x, v, t
--   C.strobe{acc=, x0=, v0=, period=, phase=, skip=, count=, steps=}
--       -> Liste {x, v}: Zustand einmal je Periode (Poincare-Schnitt), nach skip Perioden
--   C.lyapunov{acc=, x0=, v0=, period=, skip=, count=, steps=}   groesster Ljapunow-Exponent
--   C.backbone{a=, b=, d=, F=, top=, n=}   Duffing-Resonanzkurve (harmonische Balance):
--       zwei Aeste { {W, A, stabil}, ... } zu x'' + 2 d x' + a x + b x^3 = F cos(W t)
--   C.double{l1=, l2=, m1=, m2=, g=, a1=, a2=, w1=, w2=, d=}   Doppelpendel (d: Reibung)
--       o.state(t) -> a1, a2, w1, w2;  o.energy(a1, a2, w1, w2) -> kinetisch, potentiell
--       o.section{skip=, count=} -> Liste {a2, w2} bei a1 = 0, w1 > 0;  o.lyapunov(T)
local C = {}
local sin, cos, sqrt, abs, pi, log = math.sin, math.cos, math.sqrt, math.abs, math.pi, math.log
local floor, max, min = math.floor, math.max, math.min

function C.walk(acc, x, v, t, h, n)
  local g = h / 2
  for _ = 1, n do
    local a1 = acc(x, v, t)
    local v2 = v + g * a1
    local a2 = acc(x + g * v, v2, t + g)
    local v3 = v + g * a2
    local a3 = acc(x + g * v2, v3, t + g)
    local v4 = v + h * a3
    local a4 = acc(x + h * v3, v4, t + h)
    x = x + h / 6 * (v + 2 * v2 + 2 * v3 + v4)
    v = v + h / 6 * (a1 + 2 * a2 + 2 * a3 + a4)
    t = t + h
  end
  return x, v, t
end

function C.strobe(q)
  local P, n = q.period, q.steps or 100
  local h = P / n
  local x, v, t = q.x0, q.v0, 0
  local ph = (q.phase or 0) % 1
  if ph > 0 then x, v, t = C.walk(q.acc, x, v, 0, ph * P / n, n) end
  local L = {}
  for i = 1, (q.skip or 0) + q.count do
    x, v = C.walk(q.acc, x, v, t, h, n)
    t = (i + ph) * P
    if x ~= x or abs(x) > 1e8 then break end
    if i > (q.skip or 0) then L[#L + 1] = { x, v } end
  end
  return L, x, v
end

function C.lyapunov(q)
  local n = q.steps or 100
  local h, d0 = q.period / n, 1e-7
  local x, v, t = q.x0, q.v0, 0
  x, v, t = C.walk(q.acc, x, v, t, h, n * (q.skip or 50))
  local y, u = x + d0, v
  local s, m = 0, q.count or 400
  for _ = 1, m do
    local t1
    x, v, t1 = C.walk(q.acc, x, v, t, h, n)
    y, u = C.walk(q.acc, y, u, t, h, n)
    t = t1
    local d = max(1e-300, sqrt((y - x) ^ 2 + (u - v) ^ 2))
    s = s + log(d / d0)
    y, u = x + (y - x) * d0 / d, v + (u - v) * d0 / d
  end
  return s / (m * q.period)
end

function C.backbone(q)
  local a, b, d, F = q.a, q.b, q.d, q.F
  local n, top = q.n or 400, q.top
  local lo, hi = {}, {}
  -- (W^2)^2 - 2 (K - 2 d^2) W^2 + K^2 - F^2/A^2 = 0 mit K = a + 3/4 b A^2
  for i = 1, n do
    local A = top * i / n
    local K = a + 0.75 * b * A * A
    local p = K - 2 * d * d
    local D = p * p - K * K + F * F / (A * A)
    if D >= 0 then
      for s, L in pairs({ [-1] = lo, [1] = hi }) do
        local z = p + s * sqrt(D)
        if z > 0 then
          -- stabil: (K - W^2)(K + 3/2 b A^2 - W^2) + 4 d^2 W^2 > 0
          L[#L + 1] = { sqrt(z), A, (K - z) * (K + 1.5 * b * A * A - z) + 4 * d * d * z > 0 }
        end
      end
    end
  end
  return lo, hi
end

function C.double(q)
  local l1, l2, m1, m2, g, d = q.l1 or 1, q.l2 or 1, q.m1 or 1, q.m2 or 1, q.g or 9.81, q.d or 0
  local M = m1 + m2
  local function acc(a, b, u, w)
    local e = a - b
    local s, c = sin(e), cos(e)
    local D = m1 + m2 * s * s
    local p = -(m2 * l1 * u * u * s * c + m2 * l2 * w * w * s + M * g * sin(a) - m2 * g * sin(b) * c) / (l1 * D)
    local r = (M * l1 * u * u * s + m2 * l2 * w * w * s * c + M * g * sin(a) * c - M * g * sin(b)) / (l2 * D)
    return p - 2 * d * u, r - 2 * d * w
  end
  local h = 0.004 * sqrt(min(l1, l2) / g) * 2
  local function step(a, b, u, w, z)
    local p1, r1 = acc(a, b, u, w)
    local u2, w2 = u + z / 2 * p1, w + z / 2 * r1
    local p2, r2 = acc(a + z / 2 * u, b + z / 2 * w, u2, w2)
    local u3, w3 = u + z / 2 * p2, w + z / 2 * r2
    local p3, r3 = acc(a + z / 2 * u2, b + z / 2 * w2, u3, w3)
    local u4, w4 = u + z * p3, w + z * r3
    local p4, r4 = acc(a + z * u3, b + z * w3, u4, w4)
    return a + z / 6 * (u + 2 * u2 + 2 * u3 + u4), b + z / 6 * (w + 2 * w2 + 2 * w3 + w4),
      u + z / 6 * (p1 + 2 * p2 + 2 * p3 + p4), w + z / 6 * (r1 + 2 * r2 + 2 * r3 + r4)
  end
  local o = { l1 = l1, l2 = l2, m1 = m1, m2 = m2, g = g, step = h }
  local start = { q.a1 or 1, q.a2 or 1, q.w1 or 0, q.w2 or 0 }
  local tab, last = { [0] = start }, 0
  function o.state(t)
    t = max(0, t)
    local i = floor(t / h)
    while last < i do
      local s = tab[last]
      tab[last + 1] = { step(s[1], s[2], s[3], s[4], h) }
      last = last + 1
    end
    local s, z = tab[i], t - i * h
    if z < 1e-12 then return s[1], s[2], s[3], s[4] end
    return step(s[1], s[2], s[3], s[4], z)
  end
  function o.energy(a, b, u, w)
    return M / 2 * (l1 * u) ^ 2 + m2 / 2 * (l2 * w) ^ 2 + m2 * l1 * l2 * u * w * cos(a - b),
      M * g * l1 * (1 - cos(a)) + m2 * g * l2 * (1 - cos(b))
  end
  function o.section(p)
    local a, b, u, w = table.unpack(start)
    local L, seen = {}, 0
    for _ = 1, 4000000 do
      local a2, b2, u2, w2 = step(a, b, u, w, h)
      -- Durchgang von a1 durch die Senkrechte (auch nach ganzen Umlaeufen) nach rechts
      if floor(a2 / (2 * pi)) > floor(a / (2 * pi)) then
        local z = (2 * pi * floor(a2 / (2 * pi)) - a) / (a2 - a) * h
        for _ = 1, 3 do      -- Newton auf a(z) = Vielfaches von 2 pi
          local e, _, f = step(a, b, u, w, z)
          z = z - (e - 2 * pi * floor(a2 / (2 * pi))) / f
        end
        local _, e, _, f = step(a, b, u, w, z)
        seen = seen + 1
        if seen > (p.skip or 0) then L[#L + 1] = { e, f } end
        if #L >= p.count then break end
      end
      a, b, u, w = a2, b2, u2, w2
    end
    return L
  end
  function o.lyapunov(T)
    local d0, z = 1e-8, 50
    local a, b, u, w = table.unpack(start)
    local a2, b2, u2, w2 = a + d0, b, u, w
    local s, n = 0, floor(T / (z * h))
    for _ = 1, n do
      for _ = 1, z do
        a, b, u, w = step(a, b, u, w, h)
        a2, b2, u2, w2 = step(a2, b2, u2, w2, h)
      end
      local e = max(1e-300, sqrt((a2 - a) ^ 2 + (b2 - b) ^ 2 + (u2 - u) ^ 2 + (w2 - w) ^ 2))
      s = s + log(e / d0)
      local k = d0 / e
      a2, b2, u2, w2 = a + k * (a2 - a), b + k * (b2 - b), u + k * (u2 - u), w + k * (w2 - w)
    end
    return s / (n * z * h)
  end
  return o
end

return C
