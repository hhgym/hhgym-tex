-- hhgym-base-venn.lua -- Kurven fuer Venn-Diagramme mit 3 bis 7 Mengen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local V = require('hhgym-base-venn')
--   c = V.curves(form, n)   n geschlossene Kurven (Bezierstuecke wie in hhgym-base-regions),
--                           Mitte etwa (0,0), oder nil, wenn es die Form fuer n nicht gibt
--   V.range[form] = {kleinstes n, groesstes n, nur = {..}}
--   V.list(n)               Formen fuer n Mengen
-- Formen: ellipses (4, 5), venn (3-6), edwards (3-7), triangles (6), sine (3-6),
--         symmetric (3, 5, 7), carroll (2-5, Quadrat nach L. Carroll 1896), circles (3-7; ab 4 kein Venn-Diagramm)
-- Quellen: Venn 1880 (venn, ellipses 4), Gruenbaum 1975 (ellipses 5), Edwards 1989
-- (edwards), Carroll 2000 (triangles), Smith (sine). Die Kurve fuer symmetric 7 ist mit
-- einer vollstaendigen Suche nach den Kreuzungsfolgen und linearer Optimierung berechnet.
local V = {}
local R = require("hhgym-base-regions")
local sin, cos, pi, abs, min, sqrt = math.sin, math.cos, math.pi, math.abs, math.min, math.sqrt

V.range = { ellipses = { 4, 5 }, venn = { 3, 6 }, edwards = { 3, 7 }, triangles = { 6, 6 },
  sine = { 3, 6 }, carroll = { 2, 5 }, symmetric = { 3, 7, odd = true }, circles = { 3, 7 } }
V.order = { "ellipses", "venn", "edwards", "triangles", "sine", "symmetric", "carroll", "circles" }
local function fits(form, n)
  local r = V.range[form]
  return r and n >= r[1] and n <= r[2] and not (r.odd and n % 2 == 0)
end
function V.list(n)
  local L = {}
  for _, f in ipairs(V.order) do if fits(f, n) then L[#L + 1] = f end end
  return L
end

-- geschlossene Kurve P(t), t in [0, 1], mit Ableitung aus dem Differenzenquotienten
local function closed(P, n)
  local L, h = {}, 1 / n
  local function D(t)
    local e = 1e-5
    local x1, y1 = P(t - e)
    local x2, y2 = P(t + e)
    return (x2 - x1) / (2 * e), (y2 - y1) / (2 * e)
  end
  for i = 0, n - 1 do
    local x0, y0 = P(i * h)
    local x1, y1 = P((i + 1) % n * h)
    local u0, v0 = D(i * h)
    local u1, v1 = D((i + 1) % n * h)
    L[#L + 1] = { x0, y0, x0 + h / 3 * u0, y0 + h / 3 * v0, x1 - h / 3 * u1, y1 - h / 3 * v1, x1, y1 }
  end
  return R.path(L)
end
local function polar(r, n, turn)
  return closed(function(t)
    local a = 2 * pi * t
    local q = r(a)
    return q * cos(a + (turn or 0)), q * sin(a + (turn or 0))
  end, n)
end

local make = {}
function make.circles(n)
  local L, q = {}, n == 3 and 0.62 or 0.55 / sin(pi / n)
  for i = 1, n do
    local a = pi / 2 + pi / n - 2 * pi * (i - 1) / n
    if n == 3 then a = pi * (5 / 6 - 2 * (i - 1) / 3) end
    L[i] = R.ellipse(q * cos(a), q * sin(a), 1)
  end
  return L
end
function make.ellipses(n)
  local L = {}
  if n == 4 then
    for i, e in ipairs({ { .35, .47, .35, .2, 135 }, { .5, .57, .33, .15, 135 }, { .5, .57, .33, .15, 45 }, { .65, .47, .35, .2, 45 } }) do
      L[i] = R.ellipse(e[1] - 0.5, e[2] - 0.5, e[3], e[4], e[5])
    end
  else
    for i = 1, 5 do
      local d = 90 - 72 * (i - 1)
      L[i] = R.ellipse(0.21 * cos(math.rad(d)), 0.21 * sin(math.rad(d)), 1, 0.64, d + 20)
    end
  end
  return L
end
-- nach Edwards: zwei Halbebenen (hier Rechtecke), Kreis, dann Zahnraeder mit 2, 4, 8, ..
-- Zaehnen um den Kreis
function make.edwards(n)
  local L = { R.rect(0, -1.62, 1.74, 1.62, 0.2), R.rect(-1.62, 0, 1.62, 1.74, 0.2), R.ellipse(0, 0, 1) }
  for k = 4, n do
    local a, m = 0.5 * 0.62 ^ (k - 4), 2 ^ (k - 3)
    L[k] = polar(function(t) return 1 + a * cos(m * t) end, 12 * m)
  end
  return L
end
function make.triangles()
  local L = {}
  for i, t in ipairs({ { -69277, -32868, 135580, 121186, 70900, 199427 }, { 333561, 225349, 61764, 76805, 38980, 182461 },
    { 81988, -44426, 38444, 206222, 121044, 165111 }, { -60184, 274046, 142476, 39903, 103276, 183962 },
    { 131886, 385785, 38136, 111491, 94208, 24690 }, { 203271, 9619, 39604, 82683, 84652, 206669 } }) do
    local P = {}
    for k = 1, 3 do P[k] = { (t[2 * k - 1] - 85000) / 2e5, (t[2 * k] - 130000) / 2e5 } end
    L[i] = R.polygon(P)
  end
  return L
end
-- Menge i liegt unter y = sin(2^(i-1) x)/2^(i-1); Streckung in y fuer bessere Lesbarkeit
V.sinebox = { -pi, -2.7, pi, 2.7 }
function make.sine(n)
  local L, b, s = {}, V.sinebox, 1.9
  for i = 1, n do
    local w = 2 ^ (i - 1)
    local m = 8 * w
    local P, h = {}, 2 * pi / m
    for j = 0, m - 1 do
      local x0, x1 = j * h, (j + 1) * h
      local y0, y1 = s * sin(w * x0) / w, s * sin(w * x1) / w
      local d0, d1 = s * cos(w * x0), s * cos(w * x1)
      P[#P + 1] = { x0 - pi, y0, x0 - pi + h / 3, y0 + h / 3 * d0, x1 - pi - h / 3, y1 - h / 3 * d1, x1 - pi, y1 }
    end
    P[1][1], P[1][2], P[#P][7], P[#P][8] = b[1], 0, b[3], 0
    local function line(x0, y0, x1, y1)
      P[#P + 1] = { x0, y0, (2 * x0 + x1) / 3, (2 * y0 + y1) / 3, (x0 + 2 * x1) / 3, (y0 + 2 * y1) / 3, x1, y1, line = true }
    end
    line(b[3], 0, b[3], b[2]); line(b[3], b[2], b[1], b[2]); line(b[1], b[2], b[1], 0)
    L[i] = R.path(P)
  end
  return L
end
-- Venns Konstruktion: Jede neue Kurve schlaengelt sich um die vorige und wechselt in
-- jedem Bogen zwischen zwei Schnittpunkten einmal die Seite.
function make.venn(n)
  local M = 2400
  local Q = {}
  for i, c in ipairs({ { -0.55, 0.2 }, { 0.55, 0.2 }, { 0, -0.7 } }) do
    Q[i] = {}
    for j = 0, M - 1 do Q[i][j + 1] = { c[1] + cos(2 * pi * j / M), c[2] + sin(2 * pi * j / M) } end
  end
  local w = 0.2
  local function inside(P, x, y)
    local r, j = false, #P
    for i = 1, #P do
      local a, b = P[i], P[j]
      if (a[2] > y) ~= (b[2] > y) and x < (b[1] - a[1]) * (y - a[2]) / (b[2] - a[2]) + a[1] then r = not r end
      j = i
    end
    return r
  end
  while #Q < n do
    local k = Q[#Q]
    -- Bogenlaenge und Schnittstellen mit den frueheren Kurven
    local S, flips = { 0 }, {}
    for i = 2, M + 1 do
      local a, b = k[i - 1], k[(i - 1) % M + 1]
      S[i] = S[i - 1] + sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2)
    end
    for c = 1, #Q - 1 do
      local C = {}
      for i = 1, M, 4 do C[#C + 1] = Q[c][i] end
      local before = inside(C, k[M][1], k[M][2])
      for i = 1, M do
        local now = inside(C, k[i][1], k[i][2])
        if now ~= before then flips[#flips + 1] = S[i] end
        before = now
      end
    end
    table.sort(flips)
    local m, total = #flips, S[M + 1]
    flips[m + 1] = flips[1] + total
    local gap = {}
    for i = 1, m do gap[i] = flips[i + 1] - flips[i] end
    gap[m + 1] = gap[1]
    local N, p = {}, 1
    for i = 1, M do
      local s = S[i]
      if s < flips[1] then s = s + total end
      p = 1
      while p < m and s >= flips[p + 1] do p = p + 1 end
      local t = (s - flips[p]) / gap[p]
      local g = (1 - t) * gap[p] + t * gap[p + 1]
      local a, b = k[(i - 2) % M + 1], k[i % M + 1]
      local dx, dy = b[1] - a[1], b[2] - a[2]
      local h = sqrt(dx * dx + dy * dy)
      local u = cos(pi * (p - 1 + t))
      local e = min(w, 0.4 * g) * (1 - 2 / (math.exp(5 * u) + 1))       -- tanh(2.5 u)
      N[i] = { k[i][1] + e * dy / h, k[i][2] - e * dx / h }
    end
    Q[#Q + 1] = N
    w = w * 0.5
  end
  local L = {}
  for i = 1, n do
    if i <= 3 then
      local c = ({ { -0.55, 0.2 }, { 0.55, 0.2 }, { 0, -0.7 } })[i]
      L[i] = R.ellipse(c[1], c[2], 1)
    else
      local P, q = {}, i == 4 and 20 or i == 5 and 10 or 6
      for j = 1, M, q do P[#P + 1] = Q[i][j] end
      L[i] = R.smooth(P, 0.3)
    end
  end
  return L
end
-- Lewis Carroll: Menge 1 obere, Menge 2 linke Haelfte des Quadrats; dann ein inneres
-- Quadrat (3 Mengen) oder zwei gekreuzte Rechtecke (4), zuletzt die halben Felder (5)
V.carrollsize = { 0.55, 0.42, 0.8 }
function make.carroll(n)
  local q, a, b = table.unpack(V.carrollsize)
  local L = { R.rect(-1, 0, 1, 1), R.rect(-1, -1, 0, 1) }
  if n == 3 then L[3] = R.rect(-q, -q, q, q) end
  if n >= 4 then L[3], L[4] = R.rect(-b, -a, b, a), R.rect(-a, -b, a, b) end
  if n == 5 then
    local T = {}
    for _, s in ipairs({ 1, -1 }) do
      T[#T + 1] = R.polygon({ { 0, 0 }, { s * a, a }, { s * a, -a } })
      T[#T + 1] = R.polygon({ { s * a, 0 }, { s * b, a }, { s * a, a }, { s, 1 }, { s, -1 }, { s * a, -a }, { s * b, -a } })
      for _, u in ipairs({ 1, -1 }) do T[#T + 1] = R.polygon({ { 0, u * a }, { s * a, u * a }, { s * a, u * b } }) end
    end
    L[5] = R.join(T)
  end
  return L
end
-- Radius der symmetrischen Kurve fuer 7 Mengen als Fourierreihe
local sc = { 0.1159, 0.0642, -0.1278, 0.027, -0.0194, 0.0369, 0.0025, 0.0139, -0.0038, -0.0094, 0.0067, 0.0081, -0.0042,
  0.0021, -0.0017, -0.0018, -0.0026, 0.0015, 0.0002, 0.0025, 0.0008, 0.0008, -0.002, -0.002, 0.001, -0.0019 }
local ss = { -0.0439, 0.167, 0.0598, 0.005, 0.041, 0.021, -0.0066, 0.0016, -0.0229, -0.0001, 0.0074, -0.0069, -0.0067,
  -0.0004, 0.0002, 0.0011, -0.0023, 0.0004, -0.0012, 0, 0.0016, 0.0016, 0.0021, -0.0019, 0.0009, 0.0007 }
function make.symmetric(n)
  if n == 3 then return make.circles(3) elseif n == 5 then return make.ellipses(5) end
  local function r(t)
    local v = 0.673
    for k = 1, #sc do v = v + sc[k] * cos(k * t) + ss[k] * sin(k * t) end
    return v
  end
  local L = {}
  for i = 1, 7 do L[i] = polar(r, 112, -2 * pi * (i - 1) / 7) end
  return L
end

function V.curves(form, n)
  if fits(form, n) then return make[form](n) end
end
return V
