-- hhgym-base-regions.lua -- Bereiche zwischen geschlossenen ebenen Kurven
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Eigenstaendiges Rechenmodul ohne Kenntnis von TikZ oder Mengen:
--   local R = require('hhgym-base-regions')
--   c = R.ellipse(x, y, a, b, winkel)   Kreis/Ellipse (Winkel in Grad)
--   c = R.polygon({{x,y},..}), R.rect(x1, y1, x2, y2, rundung), R.smooth(punkte)
--   c = R.path(stuecke)                 kubische Bezierstuecke {x0,y0,x1,y1,x2,y2,x3,y3}
--   c = R.join({c1, c2, ..})            Menge aus mehreren Zuegen (gerade-ungerade-Regel)
--   A = R.arrange({c1, c2, ..})         Kurven zerlegen; c.free = true: die Kurve darf
--                                       sich selbst schneiden
--   A:code(x, y)                        Bit i-1: Punkt liegt innerhalb von Kurve i
--   G = A:region(f)                     Bereich aller Punkte mit f(code) = true:
--        G.area, G.loops (Randzuege aus Bezierstuecken, Inneres links),
--        G.pieces = {{area=, loops=}, ..} zusammenhaengende Stuecke, groesstes zuerst
--   A:areas()                           Flaeche aller Grundbereiche: {[code] = Flaeche}
--   R.pole(piece, wx, wy)               Punkt mit groesstem Randabstand, Abstand
--   R.spread(piece, n, q)               n verteilte Punkte (q = Streckung in y)
--        piece.avoid = {{x,y,radius},..}  Kreise, die frei bleiben sollen
--
-- Verfahren: Alle Kurven werden an ihren Schnittpunkten in Boegen geteilt. Der
-- Rand eines Bereichs besteht aus den Boegen, deren linke und rechte Seite sich
-- in f unterscheiden; sie werden zu geschlossenen Zuegen verkettet. Gemeinsame
-- Randstuecke zweier Kurven zaehlen einmal.
local R = {}
local abs, sqrt, min, max, huge, floor = math.abs, math.sqrt, math.min, math.max, math.huge, math.floor
local sin, cos, atan, pi = math.sin, math.cos, math.atan, math.pi

------------------------------------------------------------------------
-- 1. Bezierstuecke
------------------------------------------------------------------------
local function pt(b, t)
  local s = 1 - t
  local p, q, r, u = s * s * s, 3 * s * s * t, 3 * s * t * t, t * t * t
  return p * b[1] + q * b[3] + r * b[5] + u * b[7], p * b[2] + q * b[4] + r * b[6] + u * b[8]
end
local function dpt(b, t)
  local s = 1 - t
  local p, q, r = 3 * s * s, 6 * s * t, 3 * t * t
  return p * (b[3] - b[1]) + q * (b[5] - b[3]) + r * (b[7] - b[5]),
    p * (b[4] - b[2]) + q * (b[6] - b[4]) + r * (b[8] - b[6])
end
-- Teilstueck von t1 bis t2
local function sub(b, t1, t2)
  if t1 <= 0 and t2 >= 1 then return b end
  local x0, y0 = pt(b, t1)
  local x3, y3 = pt(b, t2)
  local h = (t2 - t1) / 3
  local u0, v0 = dpt(b, t1)
  local u3, v3 = dpt(b, t2)
  return { x0, y0, x0 + h * u0, y0 + h * v0, x3 - h * u3, y3 - h * v3, x3, y3, line = b.line }
end
R.point, R.deriv, R.sub = pt, dpt, sub
local function line(x0, y0, x1, y1)
  return { x0, y0, (2 * x0 + x1) / 3, (2 * y0 + y1) / 3, (x0 + 2 * x1) / 3, (y0 + 2 * y1) / 3, x1, y1, line = true }
end
local function reversed(b) return { b[7], b[8], b[5], b[6], b[3], b[4], b[1], b[2], line = b.line } end
-- Beitrag zu 1/2 Integral (x dy - y dx)
local function area(b)
  return (3 * (b[1] * b[4] - b[3] * b[2]) * 2 + 3 * (b[1] * b[6] - b[5] * b[2]) + (b[1] * b[8] - b[7] * b[2])
    + 3 * (b[3] * b[6] - b[5] * b[4]) + 3 * (b[3] * b[8] - b[7] * b[4]) + 6 * (b[5] * b[8] - b[7] * b[6])) / 20
end

------------------------------------------------------------------------
-- 2. Kurven
------------------------------------------------------------------------
local function close(L)
  local a = 0
  for _, b in ipairs(L) do a = a + area(b) end
  if a < 0 then
    local M = {}
    for i = #L, 1, -1 do M[#M + 1] = reversed(L[i]) end
    L, a = M, -a
  end
  L.area = a
  return L
end
function R.path(L)
  local M = {}
  for _, b in ipairs(L) do
    if abs(b[1] - b[7]) + abs(b[2] - b[8]) + abs(b[1] - b[3]) + abs(b[2] - b[4]) > 1e-9 then M[#M + 1] = b end
  end
  local a, z = M[1], M[#M]
  if a and abs(z[7] - a[1]) + abs(z[8] - a[2]) > 1e-9 then M[#M + 1] = line(z[7], z[8], a[1], a[2]) end
  return close(M)
end
-- Bogen einer Ellipse als Bezierstuecke
local function arcs(x, y, a, b, rot, t1, t2, n)
  local L, h = {}, (t2 - t1) / n
  local k = 4 / 3 * math.tan(h / 4)
  local cr, sr = cos(rot), sin(rot)
  local function T(u, v) return x + cr * u - sr * v, y + sr * u + cr * v end
  for i = 0, n - 1 do
    local p, q = t1 + i * h, t1 + (i + 1) * h
    local c1, s1, c2, s2 = cos(p), sin(p), cos(q), sin(q)
    local x0, y0 = T(a * c1, b * s1)
    local x1, y1 = T(a * (c1 - k * s1), b * (s1 + k * c1))
    local x2, y2 = T(a * (c2 + k * s2), b * (s2 - k * c2))
    local x3, y3 = T(a * c2, b * s2)
    L[#L + 1] = { x0, y0, x1, y1, x2, y2, x3, y3 }
  end
  return L
end
function R.ellipse(x, y, a, b, rot)
  local L = arcs(x, y, a, b or a, math.rad(rot or 0), 0, 2 * pi, 8)
  L[8][7], L[8][8] = L[1][1], L[1][2]
  L.center = { x, y }
  return close(L)
end
function R.polygon(P)
  local L = {}
  for i, p in ipairs(P) do
    local q = P[i % #P + 1]
    L[i] = line(p[1], p[2], q[1], q[2])
  end
  return R.path(L)
end
function R.rect(x1, y1, x2, y2, r)
  if x1 > x2 then x1, x2 = x2, x1 end
  if y1 > y2 then y1, y2 = y2, y1 end
  r = min(r or 0, (x2 - x1) / 2, (y2 - y1) / 2)
  if r <= 0 then return R.polygon({ { x1, y1 }, { x2, y1 }, { x2, y2 }, { x1, y2 } }) end
  local L = {}
  local function add(cx, cy, k)
    local M = arcs(cx, cy, r, r, 0, k * pi / 2, (k + 1) * pi / 2, 2)
    if #L > 0 then L[#L + 1] = line(L[#L][7], L[#L][8], M[1][1], M[1][2]) end
    L[#L + 1], L[#L + 2] = M[1], M[2]
  end
  add(x2 - r, y1 + r, 3); add(x2 - r, y2 - r, 0); add(x1 + r, y2 - r, 1); add(x1 + r, y1 + r, 2)
  return R.path(L)
end
-- glatte geschlossene Kurve durch Punkte (Catmull-Rom, Spannung wie TikZ smooth cycle)
function R.smooth(P, tension)
  local L, n, k = {}, #P, (tension or 0.55) * 0.5555
  for i = 1, n do
    local o, p, q, r = P[(i - 2) % n + 1], P[i], P[i % n + 1], P[(i + 1) % n + 1]
    L[i] = { p[1], p[2], p[1] + k * (q[1] - o[1]), p[2] + k * (q[2] - o[2]),
      q[1] - k * (r[1] - p[1]), q[2] - k * (r[2] - p[2]), q[1], q[2] }
  end
  return R.path(L)
end
function R.join(L)
  if #L == 1 then return L[1] end
  local J = { parts = L, area = 0 }
  for _, c in ipairs(L) do for _, b in ipairs(c) do J[#J + 1] = b end end
  return J
end
function R.bbox(L, bb)
  bb = bb or { huge, huge, -huge, -huge }
  for _, b in ipairs(L) do
    for i = 0, 8 do
      local x, y = pt(b, i / 8)
      bb[1], bb[2], bb[3], bb[4] = min(bb[1], x), min(bb[2], y), max(bb[3], x), max(bb[4], y)
    end
  end
  return bb
end

------------------------------------------------------------------------
-- 3. Zerlegung
------------------------------------------------------------------------
-- in x und y monotone Stuecke
local function monotone(b)
  if b.line then return { b } end
  local T = {}
  for k = 1, 2 do
    local a0, a1, a2 = b[k + 2] - b[k], b[k + 4] - b[k + 2], b[k + 6] - b[k + 4]
    local A, B, C = a0 - 2 * a1 + a2, 2 * (a1 - a0), a0
    if abs(A) < 1e-12 * (abs(B) + abs(C) + 1e-30) then
      if B ~= 0 then T[#T + 1] = -C / B end
    else
      local D = B * B - 4 * A * C
      if D > 0 then
        D = sqrt(D)
        T[#T + 1], T[#T + 2] = (-B - D) / (2 * A), (-B + D) / (2 * A)
      end
    end
  end
  table.sort(T)
  local L, t = {}, 0
  for _, u in ipairs(T) do
    if u > t + 1e-7 and u < 1 - 1e-7 then L[#L + 1] = sub(b, t, u); t = u end
  end
  L[#L + 1] = sub(b, t, 1)
  -- gerundete Anschluesse schliessen
  for i = 2, #L do L[i][1], L[i][2] = L[i - 1][7], L[i - 1][8] end
  return L
end
-- Parameter mit Koordinate k (1 = x, 2 = y) gleich v auf einem monotonen Stueck
local function solve(b, k, v)
  local lo, hi = 0, 1
  local up = b[6 + k] > b[k]
  local t = (v - b[k]) / (b[6 + k] - b[k])
  if t ~= t then t = 0.5 end
  if b.line then return max(0, min(1, t)) end
  t = max(0, min(1, t))
  for _ = 1, 60 do
    local x, y = pt(b, t)
    local e = (k == 1 and x or y) - v
    if abs(e) < 1e-15 then break end
    if (e > 0) == up then hi = t else lo = t end
    local u, w = dpt(b, t)
    local d = k == 1 and u or w
    local s = t - e / d
    if not (s > lo and s < hi) then s = (lo + hi) / 2 end
    if abs(s - t) < 1e-15 then t = s break end
    t = s
  end
  return t
end
-- liegt (x, y) auf dem monotonen Stueck? -> Parameter
local function on(b, x, y, tol)
  if x < b.x1 - tol or x > b.x2 + tol or y < b.y1 - tol or y > b.y2 + tol then return end
  local k = b.x2 - b.x1 > b.y2 - b.y1 and 1 or 2
  local t = solve(b, k, k == 1 and max(b.x1, min(b.x2, x)) or max(b.y1, min(b.y2, y)))
  local px, py = pt(b, t)
  if abs(px - x) + abs(py - y) < 4 * tol then return t end
end
local function box(b)
  b.x1, b.x2 = min(b[1], b[7]), max(b[1], b[7])
  b.y1, b.y2 = min(b[2], b[8]), max(b[2], b[8])
  return b
end

-- Schnittpunkte zweier monotoner Stuecke: hit(s, t)
local function crossings(p, q, tol, size, hit)
  if p.x1 > q.x2 + tol or q.x1 > p.x2 + tol or p.y1 > q.y2 + tol or q.y1 > p.y2 + tol then return end
  local ends = {}
  local function mark(s, t)
    if not (s and t) then return end
    for _, e in ipairs(ends) do
      if abs(e[3] - (pt(p, s))) + abs(e[4] - select(2, pt(p, s))) < 8 * tol then return end
    end
    local x, y = pt(p, s)
    ends[#ends + 1] = { s, t, x, y }
  end
  mark(0, on(q, p[1], p[2], tol)); mark(1, on(q, p[7], p[8], tol))
  mark(on(p, q[1], q[2], tol), 0); mark(on(p, q[7], q[8], tol), 1)
  for _, e in ipairs(ends) do hit(e[1], e[2]) end
  if #ends >= 2 then            -- gemeinsames Randstueck?
    local x, y = pt(p, (ends[1][1] + ends[2][1]) / 2)
    if on(q, x, y, tol) then return end
  end
  if p.line and q.line then
    local ux, uy, vx, vy = p[7] - p[1], p[8] - p[2], q[7] - q[1], q[8] - q[2]
    local d = ux * vy - uy * vx
    if abs(d) < 1e-14 * size * size then return end
    local wx, wy = q[1] - p[1], q[2] - p[2]
    local s, t = (wx * vy - wy * vx) / d, (wx * uy - wy * ux) / d
    if s >= 0 and s <= 1 and t >= 0 and t <= 1 then hit(s, t) end
    return
  end
  local small = 2e-3 * size
  local function newton(s, t)
    for _ = 1, 40 do
      local x, y = pt(p, s)
      local X, Z = pt(q, t)
      local ex, ey = X - x, Z - y
      if abs(ex) + abs(ey) < 1e-13 * size then break end
      local ux, uy = dpt(p, s)
      local vx, vy = dpt(q, t)
      local d = ux * vy - uy * vx
      if abs(d) < 1e-14 then break end
      local ds, dt = (ex * vy - ey * vx) / d, (ex * uy - ey * ux) / d
      ds, dt = max(-0.2, min(0.2, ds)), max(-0.2, min(0.2, dt))
      s, t = max(0, min(1, s + ds)), max(0, min(1, t + dt))
    end
    local x, y = pt(p, s)
    local X, Z = pt(q, t)
    if abs(X - x) + abs(Z - y) < 0.1 * tol then hit(s, t) end
  end
  local function rec(a1, a2, ax1, ay1, ax2, ay2, b1, b2, bx1, by1, bx2, by2, depth)
    if min(ax1, ax2) > max(bx1, bx2) or min(bx1, bx2) > max(ax1, ax2) or
      min(ay1, ay2) > max(by1, by2) or min(by1, by2) > max(ay1, ay2) then return end
    local la = max(abs(ax2 - ax1), abs(ay2 - ay1))
    local lb = max(abs(bx2 - bx1), abs(by2 - by1))
    if (la < small and lb < small) or depth > 24 then newton((a1 + a2) / 2, (b1 + b2) / 2) return end
    if la >= lb then
      local m = (a1 + a2) / 2
      local x, y = pt(p, m)
      rec(a1, m, ax1, ay1, x, y, b1, b2, bx1, by1, bx2, by2, depth + 1)
      rec(m, a2, x, y, ax2, ay2, b1, b2, bx1, by1, bx2, by2, depth + 1)
    else
      local m = (b1 + b2) / 2
      local x, y = pt(q, m)
      rec(a1, a2, ax1, ay1, ax2, ay2, b1, m, bx1, by1, x, y, depth + 1)
      rec(a1, a2, ax1, ay1, ax2, ay2, m, b2, x, y, bx2, by2, depth + 1)
    end
  end
  rec(0, 1, p[1], p[2], p[7], p[8], 0, 1, q[1], q[2], q[7], q[8], 0)
end

local A = {}
A.__index = A

local function inside(C, x, y)
  local n = false
  for _, b in ipairs(C) do
    if y >= b.y1 and y < b.y2 and x < b.x2 then
      if x < b.x1 then n = not n
      else
        local px = pt(b, solve(b, 2, y))
        if x < px then n = not n end
      end
    end
  end
  return n
end
function A:code(x, y)
  local c = 0
  for i, C in ipairs(self.curves) do if inside(C, x, y) then c = c ~ self.bit[i] end end
  return c
end

function R.arrange(curves)
  local S = setmetatable({ curves = {}, arcs = {}, bit = {} }, A)
  local bb = { huge, huge, -huge, -huge }
  local free = {}
  for i, c in ipairs(curves) do
    for _, l in ipairs(c.parts or { c }) do
      local M = {}
      for _, b in ipairs(l) do for _, m in ipairs(monotone(b)) do M[#M + 1] = box(m) end end
      local k = #S.curves + 1
      S.curves[k], S.bit[k], free[k] = M, 1 << (i - 1), c.free or l.free
    end
    R.bbox(c, bb)
  end
  local size = max(bb[3] - bb[1], bb[4] - bb[2], 1e-9)
  local tol = 1e-6 * size
  S.size, S.tol, S.bbox = size, tol, bb
  -- Schnittpunkte sammeln: cut[i] = { {k, t, v}, .. } (Stueck k, Parameter t, Punkt v)
  local V, cut = {}, {}
  local function vertex(x, y)
    for i, v in ipairs(V) do if abs(v[1] - x) + abs(v[2] - y) < 8 * tol then return i end end
    V[#V + 1] = { x, y }
    return #V
  end
  for i in ipairs(S.curves) do cut[i] = {} end
  for i = 1, #S.curves - 1 do
    for j = i + 1, #S.curves do
      for k, p in ipairs(S.curves[i]) do
        for l, q in ipairs(S.curves[j]) do
          crossings(p, q, tol, size, function(s, t)
            local v = vertex(pt(p, s))
            cut[i][#cut[i] + 1] = { k, s, v }
            cut[j][#cut[j] + 1] = { l, t, v }
          end)
        end
      end
    end
  end
  -- Selbstschnitte freier Kurven, ohne die gemeinsamen Enden benachbarter Stuecke
  for i, C in ipairs(S.curves) do
    for k = 1, free[i] and #C or 0 do
      for l = k + 1, #C do
        crossings(C[k], C[l], tol, size, function(s, t)
          if (l == k + 1 and s > 0.999 and t < 0.001) or (k == 1 and l == #C and s < 0.001 and t > 0.999) then return end
          local v = vertex(pt(C[k], s))
          cut[i][#cut[i] + 1] = { k, s, v }
          cut[i][#cut[i] + 1] = { l, t, v }
        end)
      end
    end
  end
  -- gleicher Schnitt? Bei freien Kurven kann dazwischen eine ganze Schleife liegen
  local function same(i, c, d)
    if c[3] ~= d[3] then return false end
    if not free[i] then return true end
    local C, v = S.curves[i], V[c[3]]
    local function near(k, t)
      local x, y = pt(C[k], t)
      return abs(x - v[1]) + abs(y - v[2]) < 20 * tol
    end
    if c[1] == d[1] and c[2] <= d[2] then return near(c[1], (c[2] + d[2]) / 2) end
    return d[1] == c[1] % #C + 1 and near(c[1], (c[2] + 1) / 2) and near(d[1], d[2] / 2)
  end
  S.vertices = V
  -- Boegen
  for i, C in ipairs(S.curves) do
    local L = cut[i]
    table.sort(L, function(a, b) if a[1] ~= b[1] then return a[1] < b[1] end return a[2] < b[2] end)
    local P = {}
    for _, c in ipairs(L) do
      local z = P[#P]
      if not z or not same(i, z, c) then P[#P + 1] = c end
    end
    while #P > 1 and same(i, P[#P], P[1]) do P[#P] = nil end
    if #P == 0 then
      S.arcs[#S.arcs + 1] = { curve = i, v1 = -i, v2 = -i, table.unpack(C) }
    end
    for a, c in ipairs(P) do
      local d = P[a % #P + 1]
      local arc = { curve = i, v1 = c[3], v2 = d[3] }
      local k, t = c[1], c[2]
      local wrap = d[1] < k or (d[1] == k and d[2] <= t)
      while true do
        if k == d[1] and not wrap then
          if d[2] - t > 1e-10 then arc[#arc + 1] = sub(C[k], t, d[2]) end
          break
        end
        if t < 1 - 1e-10 then arc[#arc + 1] = sub(C[k], t, 1) end
        k, t = k + 1, 0
        if k > #C then k, wrap = 1, false end
      end
      if #arc > 0 then
        local f, g = arc[1], arc[#arc]
        if f == C[c[1]] then f = { table.unpack(f, 1, 8) }; f.line = arc[1].line; arc[1] = f end
        f[1], f[2] = V[arc.v1][1], V[arc.v1][2]
        if g == C[d[1]] or g == C[(d[1] - 2) % #C + 1] then g = { table.unpack(g, 1, 8) }; g.line = arc[#arc].line; arc[#arc] = g end
        g[7], g[8] = V[arc.v2][1], V[arc.v2][2]
        S.arcs[#S.arcs + 1] = arc
      end
    end
  end
  -- Seiten bestimmen, doppelte Boegen streichen
  local seen, keep = {}, {}
  for _, a in ipairs(S.arcs) do
    -- Stelle weit weg von den Enden
    local len, best = 0, 0
    for _, b in ipairs(a) do
      local l = max(abs(b[7] - b[1]), abs(b[8] - b[2]))
      len = len + l
      if l > best then best = l; a.mid = b end
    end
    if len > 20 * tol then
      local x, y = pt(a.mid, 0.5)
      local u, w = dpt(a.mid, 0.5)
      local h = sqrt(u * u + w * w)
      local e = min(40 * tol, 0.05 * best)
      a.left, a.right = S:code(x - e * w / h, y + e * u / h), S:code(x + e * w / h, y - e * u / h)
      local dup
      for _, s in ipairs(seen) do
        if (s.v1 == a.v1 and s.v2 == a.v2) or (s.v1 == a.v2 and s.v2 == a.v1) then
          -- gleicher Verlauf, wenn der Mittelpunkt auf dem anderen Bogen liegt
          for _, b in ipairs(s) do
            local bx = box({ b[1], b[2], b[3], b[4], b[5], b[6], b[7], b[8], line = b.line })
            if on(bx, x, y, 4 * tol) then dup = true break end
          end
        end
        if dup then break end
      end
      if not dup then
        if a.v1 > 0 then seen[#seen + 1] = a end
        keep[#keep + 1] = a
      end
    end
  end
  S.arcs = keep
  return S
end

local function flatten(loop, n)
  local P = {}
  for _, b in ipairs(loop) do
    local m = b.line and 1 or n or 6
    for i = 0, m - 1 do P[#P + 1] = { pt(b, i / m) } end
  end
  return P
end
R.flatten = flatten
local function inpoly(P, x, y)
  local r, j = false, #P
  for i = 1, #P do
    local a, b = P[i], P[j]
    if (a[2] > y) ~= (b[2] > y) and x < (b[1] - a[1]) * (y - a[2]) / (b[2] - a[2]) + a[1] then r = not r end
    j = i
  end
  return r
end

function A:region(f)
  local memo = {}
  local function F(c) if memo[c] == nil then memo[c] = f(c) and true or false end return memo[c] end
  local E, from = {}, {}
  for _, a in ipairs(self.arcs) do
    local l, r = F(a.left), F(a.right)
    if l ~= r then
      local e = { v1 = a.v1, v2 = a.v2 }
      if l then for i, b in ipairs(a) do e[i] = b end
      else
        e.v1, e.v2 = a.v2, a.v1
        for i = #a, 1, -1 do e[#e + 1] = reversed(a[i]) end
      end
      E[#E + 1] = e
      from[e.v1] = from[e.v1] or {}
      table.insert(from[e.v1], e)
    end
  end
  -- Richtung kurz nach dem Anfang bzw. vor dem Ende eines Bogens
  local h = 1e-3 * self.size
  local function away(b, x, y, back)
    local t = 1
    for _ = 1, 30 do
      local px, py = pt(b, back and 1 - t or t)
      local d = max(abs(px - x), abs(py - y))
      if d <= h then return atan(py - y, px - x) end
      t = t * max(0.1, min(0.8, h / d))
    end
    local px, py = pt(b, back and 1 - t or t)
    return atan(py - y, px - x)
  end
  local loops = {}
  for _, e0 in ipairs(E) do
    if not e0.used then
      local loop, e = {}, e0
      local guard = 0
      repeat
        e.used = true
        for _, b in ipairs(e) do loop[#loop + 1] = b end
        local nxt
        if e.v2 == e0.v1 and #from[e.v2] == 1 then nxt = e0
        else
          local z = e[#e]
          local a = away(z, z[7], z[8], true)
          local best = huge
          for _, c in ipairs(from[e.v2] or {}) do
            if not c.used or c == e0 then
              local d = (a - away(c[1], c[1][1], c[1][2])) % (2 * pi)
              if d < 1e-9 then d = 2 * pi end
              if d < best then best, nxt = d, c end
            end
          end
        end
        guard = guard + 1
        e = nxt
      until not e or e == e0 or guard > 5000
      local s = 0
      for _, b in ipairs(loop) do s = s + area(b) end
      loop.area = s
      if abs(s) > 1e-9 * self.size ^ 2 then loops[#loops + 1] = loop end
    end
  end
  local G = { loops = loops, area = 0, pieces = {} }
  local holes = {}
  for _, l in ipairs(loops) do
    G.area = G.area + l.area
    l.poly = flatten(l, 8)
    if l.area > 0 then G.pieces[#G.pieces + 1] = { area = l.area, loops = { l }, size = self.size } else holes[#holes + 1] = l end
  end
  for _, o in ipairs(holes) do
    local x, y = pt(o[1], 0.5)
    local best
    for _, p in ipairs(G.pieces) do
      if inpoly(p.loops[1].poly, x, y) and (not best or p.loops[1].area < best.loops[1].area) then best = p end
    end
    if best then best.loops[#best.loops + 1] = o; best.area = best.area + o.area end
  end
  table.sort(G.pieces, function(a, b) return a.area > b.area end)
  return G
end

-- Flaechen aller Grundbereiche auf einmal, ohne Verkettung der Raender
function A:areas()
  local F = {}
  for _, a in ipairs(self.arcs) do
    local s = 0
    for _, b in ipairs(a) do s = s + area(b) end
    F[a.left] = (F[a.left] or 0) + s
    F[a.right] = (F[a.right] or 0) - s
  end
  F[0] = nil
  return F
end

------------------------------------------------------------------------
-- 4. Plaetze fuer Beschriftungen
------------------------------------------------------------------------
-- Abstand zum Rand, innen positiv; q > 1 streckt senkrechte Abstaende
local function clearance(piece, x, y, q)
  local d, n = huge, false
  for _, l in ipairs(piece.loops) do
    local P = l.poly
    local j = #P
    for i = 1, #P do
      local a, b = P[j], P[i]
      if (a[2] > y) ~= (b[2] > y) and x < (b[1] - a[1]) * (y - a[2]) / (b[2] - a[2]) + a[1] then n = not n end
      local ux, uy, wx, wy = b[1] - a[1], q * (b[2] - a[2]), x - a[1], q * (y - a[2])
      local u2 = ux * ux + uy * uy
      local t = u2 > 0 and max(0, min(1, (wx * ux + wy * uy) / u2)) or 0
      local ex, ey = wx - t * ux, wy - t * uy
      local e = ex * ex + ey * ey
      if e < d then d = e end
      j = i
    end
  end
  d = sqrt(d)
  if not n then return -d end
  for _, o in ipairs(piece.avoid or {}) do
    d = min(d, sqrt((x - o[1]) ^ 2 + (q * (y - o[2])) ^ 2) - o[3])
  end
  return d
end
R.clearance = clearance
local function pbox(piece) return R.bbox(piece.loops[1]) end
-- Bei gleich guten Plaetzen entscheiden kleine Vorlieben wx, wy (rechts, oben)
function R.pole(piece, wx, wy, q)
  q = q or 1
  local bb = pbox(piece)
  local w, h = bb[3] - bb[1], bb[4] - bb[2]
  local function score(x, y)
    local d = clearance(piece, x, y, q)
    return d + 0.03 * abs(d) * ((wx or 0) * (x - bb[1]) / w + (wy or 0) * (y - bb[2]) / h), d
  end
  local C, n = {}, 23
  for i = 1, n do
    for j = 1, n do
      local x, y = bb[1] + w * (i - 0.5) / n, bb[2] + h * (j - 0.5) / n
      C[#C + 1] = { (score(x, y)), x, y }
    end
  end
  table.sort(C, function(a, b) return a[1] > b[1] end)
  local best
  for k = 1, 4 do
    local c = C[k]
    local s, x, y, st = c[1], c[2], c[3], max(w, h) / n
    while st > 1e-5 * max(w, h) do
      local moved = false
      for a = 0, 11 do
        local u, v = x + st * cos(a * pi / 6), y + st * sin(a * pi / 6)
        local z = score(u, v)
        if z > s + 1e-12 then s, x, y, moved = z, u, v, true end
      end
      if not moved then st = st / 2 end
    end
    if not best or s > best[1] + 1e-9 then best = { s, x, y } end
  end
  return best[2], best[3], select(2, score(best[2], best[3]))
end

-- n Punkte im Stueck verteilen: untereinander und zum Rand moeglichst grosser Abstand
function R.spread(piece, n, q)
  q = q or 1
  local px, py, pd = R.pole(piece, 0, 0, q)
  if n <= 1 then return { { px, py } }, pd end
  local bb = pbox(piece)
  local w, h = bb[3] - bb[1], bb[4] - bb[2]
  -- Dichtestes Gitter, das noch n Plaetze hat; Abstand g, Randabstand mindestens g/2
  local function lattice(g, ox, oy)
    local P = {}
    local dy = g * sqrt(3) / 2 / q
    for j = -floor(h / dy) - 2, floor(h / dy) + 2 do
      local y = py + (j + oy) * dy
      if y > bb[2] and y < bb[4] then
        for i = -floor(w / g) - 2, floor(w / g) + 2 do
          local x = px + (i + ox + (j % 2) / 2) * g
          if x > bb[1] and x < bb[3] then
            local d = clearance(piece, x, y, q)
            if d > 0.5 * g then P[#P + 1] = { x, y, d } end
          end
        end
      end
    end
    return P
  end
  local shifts = { { 0, 0 }, { 0.5, 0 }, { 0, 0.5 }, { 0.5, 0.5 }, { 0.25, 0.33 }, { 0.25, 0.66 } }
  local g, best = 2 * sqrt(piece.area / n), nil
  for _ = 1, 40 do
    for _, s in ipairs(shifts) do
      local P = lattice(g, s[1], s[2])
      if #P >= n and (not best or #P < #best) then best = P end
    end
    if best then break end
    g = g * 0.92
  end
  if not best then best = {} for i = 1, n do best[i] = { px, py, pd } end end
  -- ueberzaehlige Plaetze: die randnaechsten fallen weg
  table.sort(best, function(a, b)
    if abs(a[3] - b[3]) > 1e-9 then return a[3] > b[3] end
    if a[2] ~= b[2] then return a[2] > b[2] end
    return a[1] < b[1] end)
  while #best > n do best[#best] = nil end
  -- etwas auseinanderziehen
  local st = 0.15 * g
  local function worth(i, x, y)
    local d = 2 * clearance(piece, x, y, q)
    for j, p in ipairs(best) do
      if j ~= i then
        local e = sqrt((p[1] - x) ^ 2 + (q * (p[2] - y)) ^ 2)
        if e < d then d = e end
      end
    end
    return d
  end
  for _ = 1, 40 do
    local moved = false
    for i, p in ipairs(best) do
      local s = worth(i, p[1], p[2])
      for a = 0, 7 do
        local x, y = p[1] + st * cos(a * pi / 4), p[2] + st * sin(a * pi / 4)
        local z = worth(i, x, y)
        if z > s + 1e-6 * g then s, p[1], p[2], moved = z, x, y, true end
      end
    end
    if not moved then st = st / 2; if st < 0.01 * g then break end end
  end
  -- Lesereihenfolge: zeilenweise von oben
  table.sort(best, function(a, b)
    if abs(a[2] - b[2]) > 0.3 * g / q then return a[2] > b[2] end
    return a[1] < b[1] end)
  return best, g / 2
end

return R
