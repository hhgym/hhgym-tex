-- hhgym-base-curves.lua -- Kurvenkern der hhgym-tex-Pakete
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Werkzeuge fuer ebene Parameterkurven t -> {x, y} und Rollkurven.
-- Genutzt von hhgym-conics, hhgym-spirograph und hhgym-curves.
--   local Cu = require('hhgym-base-curves')
--   Cu.sample(f, t1, t2, n)          Punktliste
--   Cu.derivs(f, t, h)               Punkt, 1. und 2. Ableitung (numerisch)
--   Cu.tangent(f, t, h)              Punkt, Einheitstangente
--   Cu.curvature(f, t, h)            Punkt, Kruemmung, Kruemmungsmittelpunkt (oder nil)
--   Cu.evolute(f, t1, t2, n, h)      Kruemmungsmittelpunkte (Luecken = false)
--   Cu.clip_box(pts, box)            Polylinie an {x1, y1, x2, y2} abschneiden -> Zuege
--   Cu.runs(pts)                     Polylinie an Luecken (false) zerlegen -> Zuege
--   Cu.roll(mode, R, r, t)           rollender Kreis (Radius r) auf Kreis R bzw. Gerade:
--                                    Mittelpunkt cx, cy und Drehwinkel des Rades (Bogenmass)
--   Cu.trochoid(mode, R, r, d, alpha) Funktion t -> {x, y} des Punkts im Abstand d
--   Cu.piece(f, a, b, o)             Kurvenstueck mit Ableitungen, Bogenlaenge (s. u.)
--   Cu.bezfit, clip_bez              Ausgabe als kubische Bezierkurven
--   Cu.derived.*                     Evolute, Evolvente, Parallel-, Fusspunktkurve, Kaustik ...
--   Cu.rolling, line_envelope        Rollkurven beliebiger Kurven, Einhuellende von Geraden
--   Cu.contours(f, box, nx, ny, levels)  Hoehenlinien von f(x, y) als Polylinien
--   Cu.implicit, spline              implizite Kurven, Splines durch Punkte
--   Cu.vertices, inflections, cusps, intersect, area, frenet
local curves = {}
local sqrt, abs, sin, cos, pi, floor = math.sqrt, math.abs, math.sin, math.cos, math.pi, math.floor

function curves.sample(f, t1, t2, n)
  local pts = {}
  for i = 0, n do pts[#pts+1] = f(t1 + (t2 - t1) * i / n) end
  return pts
end

-- erste und zweite Ableitung numerisch (h passend zur Parametrisierung)
function curves.derivs(f, t, h)
  h = h or 1e-3
  local p0, p1, p2 = f(t - h), f(t), f(t + h)
  local d1 = { (p2[1]-p0[1])/(2*h), (p2[2]-p0[2])/(2*h) }
  local d2 = { (p2[1]-2*p1[1]+p0[1])/(h*h), (p2[2]-2*p1[2]+p0[2])/(h*h) }
  return p1, d1, d2
end

function curves.tangent(f, t, h)
  local p, d1 = curves.derivs(f, t, h)
  local n = sqrt(d1[1]^2 + d1[2]^2)
  return p, { d1[1]/n, d1[2]/n }
end

-- Kruemmung, Kruemmungsmittelpunkt
function curves.curvature(f, t, h)
  local p, d1, d2 = curves.derivs(f, t, h)
  local s2 = d1[1]^2 + d1[2]^2
  local cr = d1[1]*d2[2] - d1[2]*d2[1]
  if abs(cr) < 1e-14 then return p, 0, nil end
  local k = cr / s2^1.5
  local center = { p[1] - d1[2] * s2 / cr, p[2] + d1[1] * s2 / cr }
  return p, k, center
end

-- Evolute als Punktliste (Kruemmungsmittelpunkte)
function curves.evolute(f, t1, t2, n, h)
  local pts = {}
  for i = 0, n do
    local _, _, c = curves.curvature(f, t1 + (t2-t1)*i/n, h)
    if c then pts[#pts+1] = c else pts[#pts+1] = false end
  end
  return pts
end

-- Polylinie (mit Luecken = false) an Rechteck abschneiden -> Liste von Zuegen
function curves.clip_box(pts, box)
  local runs, cur = {}, nil
  local function inside(p) return p[1] >= box[1] and p[1] <= box[3] and p[2] >= box[2] and p[2] <= box[4] end
  local function clipseg(p, q)
    local t0, t1 = 0, 1
    local dx, dy = q[1]-p[1], q[2]-p[2]
    local P = { -dx, dx, -dy, dy }
    local Q = { p[1]-box[1], box[3]-p[1], p[2]-box[2], box[4]-p[2] }
    for i = 1, 4 do
      if P[i] == 0 then if Q[i] < 0 then return nil end
      else
        local r = Q[i] / P[i]
        if P[i] < 0 then if r > t1 then return nil elseif r > t0 then t0 = r end
        else if r < t0 then return nil elseif r < t1 then t1 = r end end
      end
    end
    return { p[1]+t0*dx, p[2]+t0*dy }, { p[1]+t1*dx, p[2]+t1*dy }, t0, t1
  end
  for i = 1, #pts - 1 do
    local p, q = pts[i], pts[i+1]
    if p and q then
      local a, b, t0, t1 = clipseg(p, q)
      if a then
        if not cur or t0 > 0 then cur = { a }; runs[#runs+1] = cur end
        cur[#cur+1] = b
        if t1 < 1 then cur = nil end
      else cur = nil end
    else cur = nil end
  end
  local res = {}
  for _, r in ipairs(runs) do if #r >= 2 then res[#res+1] = r end end
  return res
end

-- Polylinie in Zuege zerlegen (Luecken = false)
function curves.runs(pts)
  local runs, cur = {}, nil
  for _, p in ipairs(pts) do
    if p then
      if not cur then cur = {}; runs[#runs+1] = cur end
      cur[#cur+1] = p
    else cur = nil end
  end
  local res = {}
  for _, r in ipairs(runs) do if #r >= 2 then res[#res+1] = r end end
  return res
end

-- Rollkurven: mode = inside (Hypotrochoide), outside (Epitrochoide), rack (Gerade)
--   inside : C = (R-r) e^{it},  Drehwinkel -(R-r)/r t
--   outside: C = (R+r) e^{it},  Drehwinkel  (R+r)/r t + pi
--   rack   : C = (t, r),        Drehwinkel -t/r - pi/2
function curves.rollrate(mode, R, r)
  if mode == "inside" then return -(R - r) / r, 0
  elseif mode == "outside" then return (R + r) / r, pi
  else return -1 / r, -pi / 2 end
end
function curves.roll(mode, R, r, t)
  local k, base = curves.rollrate(mode, R, r)
  local cx, cy
  if mode == "inside" then cx, cy = (R - r) * cos(t), (R - r) * sin(t)
  elseif mode == "outside" then cx, cy = (R + r) * cos(t), (R + r) * sin(t)
  else cx, cy = t, r end
  return cx, cy, k * t + base
end
function curves.trochoid(mode, R, r, d, alpha)
  alpha = alpha or 0
  return function(t)
    local cx, cy, phi = curves.roll(mode, R, r, t)
    return { cx + d * cos(phi + alpha), cy + d * sin(phi + alpha) }
  end
end

------------------------------------------------------------------------
-- Kurvenstuecke: beliebige Dimension, genaue Ableitungen, Bogenlaenge
--   P = curves.piece(f, a, b, {closed=, h=})   f: t -> {x, y[, z]} oder nil
--   P:p(t)                  Punkt (nil, wo f nicht definiert ist)
--   P:jet(t)                Punkt, 1. und 2. Ableitung (Fehler O(h^4), am Rand einseitig)
--   P:d3(t)                 3. Ableitung
--   P:tangent(t)            Punkt, Einheitstangente (in Spitzen als Grenzwert)
--   P:kappa(t)              ebene Kruemmung (mit Vorzeichen), Kruemmungsmittelpunkt
--   P:S(t), P:L(), P:tofS(s) Bogenlaenge ab a, Gesamtlaenge, Umkehrung
------------------------------------------------------------------------
local Piece = {}
Piece.__index = Piece
curves.Piece = Piece
local HUGE = 1e4

local function good(p)
  if not p then return false end
  for i = 1, #p do
    local x = p[i]
    if type(x) ~= "number" or x ~= x or x > HUGE or x < -HUGE then return false end
  end
  return #p > 0
end

function curves.piece(f, a, b, o)
  o = o or {}
  local P = setmetatable({ a = a, b = b, closed = o.closed or false,
    h = o.h or abs(b - a) / 1000 }, Piece)
  P.raw = f
  return P
end
function Piece:p(t)
  if self.closed and (t < self.a or t > self.b) then
    t = self.a + (t - self.a) % (self.b - self.a)
  end
  local p = self.raw(t)
  if good(p) then return p end
  return nil
end
local function lin(cs, ps, k)
  local r = {}
  for i = 1, #ps[1] do
    local s = 0
    for j = 1, #cs do s = s + cs[j] * ps[j][i] end
    r[i] = s * k
  end
  return r
end
local C1, C2 = { 1/12, -8/12, 0, 8/12, -1/12 }, { -1/12, 16/12, -30/12, 16/12, -1/12 }
local F1, F2 = { -25/12, 4, -3, 4/3, -1/4, 0 }, { 45/12, -154/12, 214/12, -156/12, 61/12, -10/12 }
function Piece:jet(t)
  local h = self.h
  local lo, hi = self.a, self.b
  local ps = {}
  if self.closed or (t - 2*h >= lo and t + 2*h <= hi) then
    for j = 1, 5 do
      ps[j] = self:p(t + (j - 3) * h)
      if not ps[j] then return nil end
    end
    return ps[3], lin(C1, ps, 1/h), lin(C2, ps, 1/(h*h))
  end
  local s = (t - 2*h < lo) and h or -h
  for j = 1, 6 do
    ps[j] = self:p(t + (j - 1) * s)
    if not ps[j] then return nil end
  end
  return ps[1], lin(F1, ps, 1/s), lin(F2, ps, 1/(s*s))
end
function Piece:d3(t)
  local h = 2 * self.h
  if not self.closed then t = math.min(math.max(t, self.a + 3*h), self.b - 3*h) end
  local ps = {}
  for j = 1, 7 do ps[j] = self:p(t + (j - 4) * h); if not ps[j] then return nil end end
  return lin({ 1/8, -1, 13/8, 0, -13/8, 1, -1/8 }, ps, 1/(h*h*h))
end
local function len(v) local s = 0 for i = 1, #v do s = s + v[i]*v[i] end return sqrt(s) end
curves.len = len
-- typische Geschwindigkeit (fuer Schwellen)
function Piece:vscale()
  if not self.vs then
    local s, n = 0, 0
    for i = 0, 20 do
      local _, d = self:jet(self.a + (self.b - self.a) * (i + 0.37) / 21.5)
      if d then s = s + len(d); n = n + 1 end
    end
    self.vs = n > 0 and s / n or 1
  end
  return self.vs
end
function Piece:tangent(t)
  local p, d, dd = self:jet(t)
  if not p then return nil end
  local n = len(d)
  if n < 1e-6 * self:vscale() then
    -- Spitze: Richtung aus der zweiten Ableitung (Laufrichtung danach)
    d = dd; n = len(d)
    if n == 0 then return p, nil end
    if not self.closed and t + 2*self.h > self.b then n = -n end
  end
  local u = {}
  for i = 1, #d do u[i] = d[i] / n end
  return p, u
end
function Piece:kappa(t)
  local p, d, dd = self:jet(t)
  if not p then return nil end
  local s2 = d[1]^2 + d[2]^2
  local cr = d[1]*dd[2] - d[2]*dd[1]
  if s2 < 1e-12 * self:vscale()^2 then return nil end
  local k = cr / s2^1.5
  if abs(k) < 1e-7 then return k, nil, p end
  return k, { p[1] - d[2]*s2/cr, p[2] + d[1]*s2/cr }, p
end
-- Bogenlaenge: Gauss-Legendre (5 Punkte) auf Zellen
local GX = { 0, 0.5384693101056831, -0.5384693101056831, 0.9061798459386640, -0.9061798459386640 }
local GW = { 0.5688888888888889, 0.4786286704993665, 0.4786286704993665, 0.2369268850561891, 0.2369268850561891 }
function curves.gauss(g, a, b)
  local m, r, s = (a + b)/2, (b - a)/2, 0
  for i = 1, 5 do s = s + GW[i] * g(m + r*GX[i]) end
  return s * r
end
function Piece:speed(t)
  local _, d = self:jet(t)
  return d and len(d) or 0
end
local NS = 240
function Piece:table()
  if self.tab then return self.tab end
  local T, w = { [0] = 0 }, (self.b - self.a) / NS
  local g = function(t) return self:speed(t) end
  for i = 1, NS do T[i] = T[i-1] + curves.gauss(g, self.a + (i-1)*w, self.a + i*w) end
  self.tab = T
  return T
end
function Piece:L() return self:table()[NS] end
function Piece:S(t)
  local T, per = self:table(), 0
  if self.closed and (t < self.a or t > self.b) then
    local n = floor((t - self.a) / (self.b - self.a))
    per = n * T[NS]; t = t - n * (self.b - self.a)
  end
  local w = (self.b - self.a) / NS
  local i = math.max(0, math.min(NS - 1, floor((t - self.a) / w)))
  return per + T[i] + curves.gauss(function(x) return self:speed(x) end, self.a + i*w, t)
end
function Piece:tofS(s)
  local T, per = self:table(), 0
  local L = T[NS]
  if self.closed and (s < 0 or s > L) then
    local n = floor(s / L); per = n * (self.b - self.a); s = s - n * L
  end
  s = math.max(0, math.min(L, s))
  local lo, hi = 0, NS
  while hi - lo > 1 do local m = (lo + hi) // 2; if T[m] <= s then lo = m else hi = m end end
  local w = (self.b - self.a) / NS
  local ta, tb = self.a + lo*w, self.a + hi*w
  local a0 = ta
  local g = function(x) return self:speed(x) end
  local t = ta + (tb - ta) * (T[hi] > T[lo] and (s - T[lo]) / (T[hi] - T[lo]) or 0)
  for _ = 1, 30 do
    local e = T[lo] + curves.gauss(g, a0, t) - s
    if abs(e) < 1e-10 * math.max(L, 1e-9) then break end
    if e > 0 then tb = t else ta = t end
    local v = self:speed(t)
    local tn = v > 0 and t - e / v or (ta + tb) / 2
    if tn <= ta or tn >= tb then tn = (ta + tb) / 2 end
    t = tn
  end
  return per + t
end

------------------------------------------------------------------------
-- Ausgabe als kubische Bezierkurven (Hermite, adaptiv)
--   curves.bezfit(P, t1, t2, {tol=, n=}) -> Zuege { {start, {c1,c2,p}, ...}, ... }
------------------------------------------------------------------------
local function lerpn(a, b, s)
  local r = {}
  for i = 1, #a do r[i] = a[i] + (b[i] - a[i]) * s end
  return r
end
curves.lerp = lerpn
local function bezat(p0, c1, c2, p3, s)
  local u = 1 - s
  local A, B, C, D = u*u*u, 3*u*u*s, 3*u*s*s, s*s*s
  local r = {}
  for i = 1, #p0 do r[i] = A*p0[i] + B*c1[i] + C*c2[i] + D*p3[i] end
  return r
end
curves.bezat = bezat
local function distn(a, b) local s = 0 for i = 1, #a do s = s + (a[i]-b[i])^2 end return sqrt(s) end
curves.dist = distn
function curves.bezfit(P, t1, t2, o)
  o = o or {}
  local tol, n = o.tol or 0.002, o.n or 48
  local runs, cur = {}, nil
  local function node(t)
    local p, d = P:jet(t)
    if not p then p = P:p(t) end
    return { t = t, p = p, d = d }
  end
  local function seg(A, B, depth)
    if not A.p and not B.p then
      if depth < 3 then
        local M = node((A.t + B.t)/2); seg(A, M, depth + 1); seg(M, B, depth + 1)
      else cur = nil end
      return
    end
    if not (A.p and B.p) then
      if depth < 12 then
        local M = node((A.t + B.t)/2); seg(A, M, depth + 1); seg(M, B, depth + 1)
      else cur = nil end
      return
    end
    local h, c1, c2 = B.t - A.t, {}, {}
    if A.d and B.d then
      for i = 1, #A.p do
        c1[i] = A.p[i] + A.d[i]*h/3; c2[i] = B.p[i] - B.d[i]*h/3
      end
    else c1, c2 = lerpn(A.p, B.p, 1/3), lerpn(A.p, B.p, 2/3) end
    local err, gap = 0, false
    for _, s in ipairs({ 0.21, 0.5, 0.79 }) do
      local q = P:p(A.t + s*h)
      if q then err = math.max(err, distn(q, bezat(A.p, c1, c2, B.p, s))) else gap = true end
    end
    if gap or err > tol then
      if depth < 12 then
        local M = node((A.t + B.t)/2)
        seg(A, M, depth + 1); seg(M, B, depth + 1)
        return
      end
      -- nicht aufloesbar: Sprung (Luecke) oder Knick (Strecke)
      if gap or distn(A.p, B.p) > 20*tol then cur = nil; return end
      c1, c2 = lerpn(A.p, B.p, 1/3), lerpn(A.p, B.p, 2/3)
    end
    if not cur then cur = { A.p }; runs[#runs+1] = cur end
    cur[#cur+1] = { c1, c2, B.p, A.t, B.t }
  end
  local A = node(t1)
  for i = 1, n do
    local B = node(t1 + (t2 - t1)*i/n)
    seg(A, B, 0)
    A = B
  end
  return runs
end
-- Teilstueck [s0, s1] einer kubischen Bezierkurve
function curves.bezsub(p0, c1, c2, p3, s0, s1)
  local function split(a, b, c, d, s)
    local ab, bc, cd = lerpn(a, b, s), lerpn(b, c, s), lerpn(c, d, s)
    local abc, bcd = lerpn(ab, bc, s), lerpn(bc, cd, s)
    local m = lerpn(abc, bcd, s)
    return { a, ab, abc, m }, { m, bcd, cd, d }
  end
  local l = split(p0, c1, c2, p3, s1)
  if s0 <= 0 then return l end
  local _, r = split(l[1], l[2], l[3], l[4], s0 / s1)
  return r
end
-- Zuege aus bezfit an {x1, y1, x2, y2} abschneiden
function curves.clip_bez(runs, box)
  local function inside(p)
    return p[1] >= box[1] - 1e-9 and p[1] <= box[3] + 1e-9
      and p[2] >= box[2] - 1e-9 and p[2] <= box[4] + 1e-9
  end
  local out, cur = {}, nil
  local function put(b, ta, tb)
    if not cur then cur = { b[1] }; out[#out+1] = cur end
    cur[#cur+1] = { b[2], b[3], b[4], ta, tb }
  end
  for _, r in ipairs(runs) do
    cur = nil
    local p = r[1]
    for i = 2, #r do
      local s = r[i]
      if inside(p) and inside(s[1]) and inside(s[2]) and inside(s[3]) then put({ p, s[1], s[2], s[3] }, s[4], s[5])
      else
        -- Wechsel innen/aussen suchen
        local N, cuts, was = 16, { 0 }, inside(p)
        for k = 1, N do
          local now = inside(bezat(p, s[1], s[2], s[3], k/N))
          if now ~= was then
            local lo, hi = (k-1)/N, k/N
            for _ = 1, 30 do
              local m = (lo + hi)/2
              if inside(bezat(p, s[1], s[2], s[3], m)) == was then lo = m else hi = m end
            end
            cuts[#cuts+1] = (lo + hi)/2; was = now
          end
        end
        cuts[#cuts+1] = 1
        for k = 1, #cuts - 1 do
          local a, b = cuts[k], cuts[k+1]
          if b - a > 1e-9 then
            if inside(bezat(p, s[1], s[2], s[3], (a + b)/2)) then
              put(curves.bezsub(p, s[1], s[2], s[3], a, b), s[4] + a*(s[5]-s[4]), s[4] + b*(s[5]-s[4]))
              if b < 1 then cur = nil end
            else cur = nil end
          end
        end
      end
      p = s[3]
    end
  end
  return out
end

------------------------------------------------------------------------
-- Abgeleitete Kurven: Funktionen t -> Punkt zu einem ebenen Stueck P
------------------------------------------------------------------------
local D = {}
curves.derived = D
local function cross2(a, b) return a[1]*b[2] - a[2]*b[1] end
function D.evolute(P)
  return function(t) local _, c = P:kappa(t) return c end
end
-- Evolvente: Faden der Laenge c, der sich ab t0 von der Kurve loest
function D.involute(P, t0, c)
  local s0 = P:S(t0)
  return function(t)
    local p, T = P:tangent(t)
    if not T then return nil end
    local l = P:S(t) - s0 - (c or 0)
    return { p[1] - l*T[1], p[2] - l*T[2] }
  end
end
function D.parallel(P, d)
  return function(t)
    local p, T = P:tangent(t)
    if not T then return nil end
    return { p[1] - d*T[2], p[2] + d*T[1] }
  end
end
-- Lotfusspunkt von M auf Tangente (f = 1), Spiegelpunkt (f = 2), auf Normale (normal)
function D.pedal(P, M, f, normal)
  return function(t)
    local p, T = P:tangent(t)
    if not T then return nil end
    if normal then T = { -T[2], T[1] } end
    local s = (M[1]-p[1])*T[1] + (M[2]-p[2])*T[2]
    local q = { p[1] + s*T[1], p[2] + s*T[2] }
    if f == 2 then return { 2*q[1] - M[1], 2*q[2] - M[2] } end
    return q
  end
end
-- Einhuellende der Geraden n(t).X = q(t); g(t) -> {n1, n2, q}
function curves.line_envelope(g, a, b, closed)
  local G = curves.piece(g, a, b, { closed = closed })
  return function(t)
    local v, d = G:jet(t)
    if not v then return nil end
    local det = v[1]*d[2] - v[2]*d[1]
    if abs(det) < 1e-9 * (len(v) * len(d) + 1e-12) then return nil end
    return { (v[3]*d[2] - v[2]*d[3]) / det, (v[1]*d[3] - v[3]*d[1]) / det }
  end
end
function D.negpedal(P, M)
  return curves.line_envelope(function(t)
    local p = P:p(t)
    if not p then return nil end
    local n1, n2 = p[1]-M[1], p[2]-M[2]
    return { n1, n2, n1*p[1] + n2*p[2] }
  end, P.a, P.b, P.closed)
end
function D.inverse(P, M, r)
  return function(t)
    local p = P:p(t)
    if not p then return nil end
    local x, y = p[1]-M[1], p[2]-M[2]
    local k = r*r / (x*x + y*y)
    return { M[1] + k*x, M[2] + k*y }
  end
end
function D.radial(P, M)
  return function(t)
    local _, c, p = P:kappa(t)
    if not c then return nil end
    return { M[1] + c[1] - p[1], M[2] + c[2] - p[2] }
  end
end
function D.conchoid(P, M, d)
  return function(t)
    local p = P:p(t)
    if not p then return nil end
    local x, y = p[1]-M[1], p[2]-M[2]
    local n = sqrt(x*x + y*y)
    if n < 1e-12 then return nil end
    return { p[1] + d*x/n, p[2] + d*y/n }
  end
end
-- Strahl am Kurvenpunkt: light = {point = {x,y}} oder {dir = {dx,dy}};
-- eta = nil: Spiegelung, sonst Brechung (n1/n2).  Rueckgabe p, einfallend, ausfallend
function curves.ray(P, t, light, eta)
  local p, T = P:tangent(t)
  if not T then return nil end
  local d = light.dir
  if not d then
    d = { p[1]-light.point[1], p[2]-light.point[2] }
    local n = len(d)
    if n < 1e-12 then return nil end
    d = { d[1]/n, d[2]/n }
  end
  local N = { -T[2], T[1] }
  local c = d[1]*N[1] + d[2]*N[2]
  if not eta then return p, d, { d[1] - 2*c*N[1], d[2] - 2*c*N[2] } end
  if c > 0 then N = { -N[1], -N[2] } else c = -c end
  local k = 1 - eta*eta*(1 - c*c)
  if k < 0 then return p, d, nil end
  local q = eta*c - sqrt(k)
  return p, d, { eta*d[1] + q*N[1], eta*d[2] + q*N[2] }
end
function D.caustic(P, light, eta, realonly)
  local R = curves.piece(function(t)
    local _, _, r = curves.ray(P, t, light, eta)
    return r
  end, P.a, P.b, { closed = P.closed })
  return function(t)
    local p, d = P:jet(t)
    local r, rr = R:jet(t)
    if not (p and r) then return nil end
    local det = cross2(rr, r)
    if abs(det) < 1e-9 * (len(rr) + 1e-12) then return nil end
    local l = -cross2(d, r) / det
    if realonly and l < 0 then return nil end
    return { p[1] + l*r[1], p[2] + l*r[2] }
  end
end
-- Rollkurve: G rollt auf F ohne Gleiten; place(t) -> Transformation des rollenden
-- Koerpers {c, s, x, y} (Drehung und Verschiebung); side = 1: G liegt links von F
function curves.rolling(F, G, side, tF0, tG0)
  local s0, u0 = F:S(tF0 or F.a), G:S(tG0 or G.a)
  return function(t)
    local p, T = F:tangent(t)
    if not T then return nil end
    local s = F:S(t) - s0
    local u = G:tofS(u0 + side*s)
    local q, Q = G:tangent(u)
    if not Q then return nil end
    if side < 0 then Q = { -Q[1], -Q[2] } end
    local c, sn = T[1]*Q[1] + T[2]*Q[2], T[2]*Q[1] - T[1]*Q[2]
    return { c, sn, p[1] - c*q[1] + sn*q[2], p[2] - sn*q[1] - c*q[2] }, p
  end
end
function curves.apply(M, q)
  return { M[1]*q[1] - M[2]*q[2] + M[3], M[2]*q[1] + M[1]*q[2] + M[4] }
end

------------------------------------------------------------------------
-- Implizite Kurven: Linienzug -> glattes Stueck (gleichmaessig, Newton, Spline)
--   curves.implicit(F, box, n) -> Liste von Stuecken; box = {x1, y1, x2, y2}
------------------------------------------------------------------------
function curves.resample(line, step)
  local s = { 0 }
  for i = 2, #line do s[i] = s[i-1] + distn(line[i], line[i-1]) end
  local L = s[#line]
  local n = math.max(4, math.ceil(L / step))
  local out, j = {}, 1
  for i = 0, n do
    local x = L*i/n
    while j < #line - 1 and s[j+1] < x do j = j + 1 end
    local w = s[j+1] - s[j]
    out[#out+1] = lerpn(line[j], line[j+1], w > 0 and (x - s[j])/w or 0)
  end
  return out
end
-- kubischer Spline durch Punkte (Parameter: Sehnenlaenge, normiert auf 0..1)
function curves.spline(pts, closed)
  local N = require("hhgym-cas-num")
  local q, ext = {}, 0
  if closed then
    -- Ueberlappung auf beiden Seiten macht die Naht glatt
    local m = #pts
    ext = math.min(m, 8)
    for i = m - ext + 1, m do q[#q+1] = pts[i] end
    for i = 1, m do q[#q+1] = pts[i] end
    for i = 1, ext + 1 do q[#q+1] = pts[(i - 1) % m + 1] end
  else q = pts end
  local s = { 0 }
  for i = 2, #q do s[i] = s[i-1] + math.max(1e-9, distn(q[i], q[i-1])) end
  local i0, i1 = 1 + ext, closed and ext + #pts + 1 or #q
  local g = {}
  for c = 1, #pts[1] do
    local y = {}
    for i = 1, #q do y[i] = q[i][c] end
    g[c] = N.spline(s, y)
  end
  local sa, sb = s[i0], s[i1]
  return function(u)
    local x, r = sa + (sb - sa)*u, {}
    for c = 1, #g do r[c] = g[c](x) end
    return r
  end
end
-----------------------------------------------------------------------------
-- Hoehenlinien (marching squares): f(x,y), box = {x0,x1,y0,y1}, n = Gitter
-- Rueckgabe: { [level] = { {x1,y1,x2,y2,...}, ... } } (Polylinien)
-----------------------------------------------------------------------------
function curves.contours(f, box, nx, ny, levels)
  local x0, x1, y0, y1 = box[1], box[2], box[3], box[4]
  local dx, dy = (x1 - x0) / nx, (y1 - y0) / ny
  local F = {}
  for i = 0, nx do
    F[i] = {}
    for j = 0, ny do F[i][j] = f(x0 + i * dx, y0 + j * dy) end
  end
  local out = {}
  for _, lev in ipairs(levels) do
    local segs = {}
    local function ip(xa, ya, fa, xb, yb, fb)
      local t = (lev - fa) / (fb - fa)
      return xa + t * (xb - xa), ya + t * (yb - ya)
    end
    for i = 0, nx - 1 do
      for j = 0, ny - 1 do
        local xa, xb, ya, yb = x0 + i * dx, x0 + (i + 1) * dx, y0 + j * dy, y0 + (j + 1) * dy
        local f00, f10, f11, f01 = F[i][j], F[i + 1][j], F[i + 1][j + 1], F[i][j + 1]
        -- Zellen mit undefinierten Werten (nil) auslassen
        if f00 == nil or f10 == nil or f11 == nil or f01 == nil then goto continue end
        local pts = {}
        local function edge(xa_, ya_, fa, xb_, yb_, fb)
          if xb_ < xa_ or (xb_ == xa_ and yb_ < ya_) then
            xa_, ya_, fa, xb_, yb_, fb = xb_, yb_, fb, xa_, ya_, fa
          end
          if (fa < lev) ~= (fb < lev) then
            local px, py = ip(xa_, ya_, fa, xb_, yb_, fb)
            pts[#pts + 1] = { px, py }
          end
        end
        edge(xa, ya, f00, xb, ya, f10)
        edge(xb, ya, f10, xb, yb, f11)
        edge(xb, yb, f11, xa, yb, f01)
        edge(xa, yb, f01, xa, ya, f00)
        if #pts == 2 then segs[#segs + 1] = { pts[1], pts[2] }
        elseif #pts == 4 then
          local c = (f00 + f10 + f11 + f01) / 4
          if (c < lev) == (f00 < lev) then
            segs[#segs + 1] = { pts[1], pts[2] }; segs[#segs + 1] = { pts[3], pts[4] }
          else
            segs[#segs + 1] = { pts[1], pts[4] }; segs[#segs + 1] = { pts[2], pts[3] }
          end
        end
        ::continue::
      end
    end
    -- Segmente zu Linien verbinden
    local key = function(p) return string.format("%.9g,%.9g", p[1], p[2]) end
    local ends = {}
    for k, s in ipairs(segs) do
      for e = 1, 2 do
        local kk = key(s[e])
        ends[kk] = ends[kk] or {}
        table.insert(ends[kk], { k, e })
      end
    end
    local used, lines = {}, {}
    local function nextseg(p, cur)
      for _, it in ipairs(ends[key(p)] or {}) do
        if not used[it[1]] and it[1] ~= cur then return it end
      end
    end
    for k, s in ipairs(segs) do
      if not used[k] then
        used[k] = true
        local line = { s[1], s[2] }
        -- vorwaerts
        local cur, p = k, s[2]
        while true do
          local it = nextseg(p, cur)
          if not it then break end
          used[it[1]] = true
          local q = segs[it[1]][3 - it[2]]
          line[#line + 1] = q; p = q; cur = it[1]
        end
        -- rueckwaerts
        cur, p = k, s[1]
        while true do
          local it = nextseg(p, cur)
          if not it then break end
          used[it[1]] = true
          local q = segs[it[1]][3 - it[2]]
          table.insert(line, 1, q); p = q; cur = it[1]
        end
        lines[#lines + 1] = line
      end
    end
    out[#out + 1] = { level = lev, lines = lines }
  end
  return out
end
function curves.implicit(F, box, n)
  n = n or 120
  local w, h = box[3]-box[1], box[4]-box[2]
  local nx = math.max(8, math.ceil(n * w / math.max(w, h)))
  local ny = math.max(8, math.ceil(n * h / math.max(w, h)))
  local cell = w / nx
  local ox, oy = 0.00317*cell, 0.00713*cell      -- Gitter nicht genau durch Nullstellen
  local function safe(x, y)
    local v = F(x, y)
    if type(v) ~= "number" or v ~= v or abs(v) == math.huge then return nil end
    return v
  end
  local C = curves.contours(safe, { box[1]-ox, box[3]+ox, box[2]-oy, box[4]+oy }, nx, ny, { 0 })
  local function newton(p)
    local x, y, e = p[1], p[2], 1e-5*cell
    for _ = 1, 6 do
      local v = safe(x, y)
      local a, b, c, d = safe(x+e, y), safe(x-e, y), safe(x, y+e), safe(x, y-e)
      if not (v and a and b and c and d) then return p end
      local gx, gy = (a-b)/(2*e), (c-d)/(2*e)
      local g2 = gx*gx + gy*gy
      if g2 < 1e-16 then break end
      local sx, sy = v*gx/g2, v*gy/g2
      local l = sqrt(sx*sx + sy*sy)
      if l > cell then return p end
      x, y = x - sx, y - sy
      if l < 1e-12 then break end
    end
    return { x, y }
  end
  local pieces = {}
  for _, line in ipairs(C[1].lines) do
    if #line >= 3 then
      -- Polstellen: Vorzeichenwechsel ohne Nullstelle verwerfen
      local mid = newton(line[#line // 2 + 1])
      local v = safe(mid[1], mid[2])
      if v and abs(v) < 1e-3 * (1 + abs(safe(mid[1] + cell, mid[2] + cell) or 1)) then
        local closed = distn(line[1], line[#line]) < 1e-6*cell
        local q = curves.resample(line, cell)
        for i = 1, #q do q[i] = newton(q[i]) end
        if closed then q[#q] = nil end
        -- an Knicken (Doppelpunkte, Spitzen) teilen
        local m, breaks = #q, {}
        for i = closed and 1 or 2, closed and m or m - 1 do
          local a, b, c = q[(i-2) % m + 1], q[i], q[i % m + 1]
          local ux, uy, vx, vy = b[1]-a[1], b[2]-a[2], c[1]-b[1], c[2]-b[2]
          local cs = (ux*vx + uy*vy) / (sqrt((ux*ux+uy*uy)*(vx*vx+vy*vy)) + 1e-30)
          if cs < 0.7 then breaks[#breaks+1] = i end
        end
        if closed and #breaks > 0 then
          local r, k = {}, breaks[1]
          for i = 0, m do r[#r+1] = q[(k - 1 + i) % m + 1] end
          for i = 1, #breaks do breaks[i] = breaks[i] - k + 1 end
          table.remove(breaks, 1)
          q, closed = r, false
        end
        if closed then
          pieces[#pieces+1] = curves.piece(curves.spline(q, true), 0, 1, { closed = true, h = 0.4/#q })
        else
          local from = 1
          breaks[#breaks+1] = #q
          for _, to in ipairs(breaks) do
            if to - from >= 3 then
              local r = {}
              for i = from, to do r[#r+1] = q[i] end
              pieces[#pieces+1] = curves.piece(curves.spline(r, false), 0, 1, { h = 0.4/#r })
            end
            from = to
          end
        end
      end
    end
  end
  return pieces
end

------------------------------------------------------------------------
-- Besondere Punkte ebener Stuecke
------------------------------------------------------------------------
-- Scheitel (Extrema der Kruemmung) -> Parameterliste
function curves.vertices(P, n)
  local N = require("hhgym-cas-num")
  n = n or 720
  local w = (P.b - P.a) / n
  local ts, ks, lo, hi = {}, {}, math.huge, -math.huge
  for i = 0, n - 1 do
    local t = P.a + (i + 0.5) * w
    local k = P:kappa(t)
    ts[#ts+1] = t; ks[#ks+1] = k or false
    if k then lo, hi = math.min(lo, k), math.max(hi, k) end
  end
  local out = {}
  if hi - lo < 1e-6 * math.max(abs(hi), abs(lo), 1e-6) then return out end
  local first, last = P.closed and 1 or 2, P.closed and n or n - 1
  for i = first, last do
    local a, b, c = ks[(i-2) % n + 1], ks[i], ks[i % n + 1]
    if a and b and c and (b - a) * (c - b) < 0 and abs(a - b) + abs(b - c) > 1e-10*(hi - lo) then
      local sg = b > a and -1 or 1
      local t = N.minimize(function(x) return sg * (P:kappa(x) or 0) end, ts[i] - w, ts[i] + w, 1e-9)
      if type(t) == "number" then
        -- Unendlichkeitsstellen (Spitzen) sind keine Scheitel
        local kt = P:kappa(t)
        if kt and P:speed(t) > 1e-3 * P:vscale() then
          if P.closed then t = P.a + (t - P.a) % (P.b - P.a) end
          out[#out+1] = t
        end
      end
    end
  end
  table.sort(out)
  return out
end
local function zeros(g, a, b, n, closed)
  local out = {}
  local w = (b - a) / n
  local t0 = a + 0.013*w
  local g0 = g(t0)
  for i = 1, n do
    local t1 = a + (i + 0.013)*w
    if not closed then t1 = math.min(b, t1) end
    local g1 = g(t1)
    if g0 and g1 and g0*g1 < 0 then
      local lo, hi, gl = t0, t1, g0
      for _ = 1, 50 do
        local m = (lo + hi)/2
        local gm = g(m)
        if not gm then break end
        if gm*gl > 0 then lo, gl = m, gm else hi = m end
      end
      local t = (lo + hi)/2
      -- Polstellen aussondern
      local gt = g(t)
      if gt and abs(gt) <= math.max(abs(g0), abs(g1)) then out[#out+1] = t end
    end
    t0, g0 = t1, g1
  end
  return out
end
curves.zeros = zeros
function curves.inflections(P, n)
  local r = {}
  for _, t in ipairs(zeros(function(x) return (P:kappa(x)) end, P.a, P.b, n or 720, P.closed)) do
    if P.closed then t = P.a + (t - P.a) % (P.b - P.a) end
    if P:speed(t) > 1e-3 * P:vscale() then r[#r+1] = t end
  end
  return r
end
-- Spitzen: Geschwindigkeit 0 (im Inneren oder an der Naht)
function curves.cusps(P, n)
  local N = require("hhgym-cas-num")
  n = n or 720
  local w, v = (P.b - P.a)/n, {}
  for i = 0, n - 1 do v[i+1] = P:speed(P.a + (i + 0.5)*w) end
  local out = {}
  for i = P.closed and 1 or 2, P.closed and n or n - 1 do
    local a, b, c = v[(i-2) % n + 1], v[i], v[i % n + 1]
    if b < a and b <= c and b < 0.1*P:vscale() then
      local t0 = P.a + (i - 0.5)*w
      local t = N.minimize(function(x) return P:speed(x) end, t0 - w, t0 + w, 1e-10)
      if type(t) == "number" and P:speed(t) < 1e-4*P:vscale() then
        if P.closed then t = P.a + (t - P.a) % (P.b - P.a) end
        if P.b - t < 1e-6*(P.b - P.a) then t = P.closed and P.a or t end
        out[#out+1] = t
      end
    end
  end
  table.sort(out)
  return out
end
-- Schnittpunkte zweier Stuecke (P == Q: Selbstschnitte) -> { {t, u, {x, y}}, ... }
function curves.intersect(P, Q, n)
  n = n or 400
  local self = P == Q
  local function poly(R)
    local L = {}
    for i = 0, n do
      local t = R.a + (R.b - R.a) * (i == 0 and 0 or i == n and 1 or (i + 0.137)/(n + 0.274))
      L[i] = { t = t, p = R:p(t) }
    end
    return L
  end
  local A = poly(P)
  local B = self and A or poly(Q)
  local out = {}
  for i = 0, n - 1 do
    local a, b = A[i].p, A[i+1].p
    if a and b then
      local ax, bx = math.min(a[1], b[1]), math.max(a[1], b[1])
      local ay, by = math.min(a[2], b[2]), math.max(a[2], b[2])
      for j = self and i + 2 or 0, n - 1 do
        local c, d = B[j].p, B[j+1].p
        if c and d and not (self and P.closed and i == 0 and j == n - 1)
          and math.max(c[1], d[1]) >= ax and math.min(c[1], d[1]) <= bx
          and math.max(c[2], d[2]) >= ay and math.min(c[2], d[2]) <= by then
          local r, s = { b[1]-a[1], b[2]-a[2] }, { d[1]-c[1], d[2]-c[2] }
          local det = cross2(r, s)
          if abs(det) > 1e-14 then
            local ca = { c[1]-a[1], c[2]-a[2] }
            local x, y = cross2(ca, s)/det, cross2(ca, r)/det
            if x >= -1e-6 and x <= 1 + 1e-6 and y >= -1e-6 and y <= 1 + 1e-6 then
              local t, u = A[i].t + x*(A[i+1].t - A[i].t), B[j].t + y*(B[j+1].t - B[j].t)
              for _ = 1, 8 do
                local p, dp = P:jet(t)
                local q, dq = Q:jet(u)
                if not (p and q) then break end
                local dt = cross2(dp, dq)
                if abs(dt) < 1e-14 then break end
                local e = { q[1]-p[1], q[2]-p[2] }
                local s1, s2 = cross2(e, dq)/dt, cross2(e, dp)/dt
                if abs(s1) > 3*(P.b-P.a)/n or abs(s2) > 3*(Q.b-Q.a)/n then break end
                t, u = t + s1, u + s2
                if not P.closed then t = math.min(math.max(t, P.a), P.b) end
                if not Q.closed then u = math.min(math.max(u, Q.a), Q.b) end
              end
              local p = P:p(t)
              local dup = not p
              for _, o in ipairs(out) do
                if p and distn(o[3], p) < 1e-5 and (not self or true) then dup = true end
              end
              if not dup then out[#out+1] = { t, u, p } end
            end
          end
        end
      end
    end
  end
  return out
end
-- Flaeche (Leibniz) und Schwerpunkt eines geschlossenen Stuecks
function curves.area(P)
  local function g(k)
    return function(t)
      local p, d = P:jet(t)
      if not p then return 0 end
      local c = p[1]*d[2] - p[2]*d[1]
      return k == 0 and c/2 or c*p[k]/3
    end
  end
  local n, w = 200, (P.b - P.a)/200
  local r = { 0, 0, 0 }
  for i = 1, n do
    for k = 0, 2 do r[k+1] = r[k+1] + curves.gauss(g(k), P.a + (i-1)*w, P.a + i*w) end
  end
  return r[1], abs(r[1]) > 1e-12 and { r[2]/r[1], r[3]/r[1] } or nil
end

------------------------------------------------------------------------
-- Raumkurven: Frenet-Rahmen, Kruemmung, Torsion
------------------------------------------------------------------------
function curves.frenet(P, t)
  local V = require("hhgym-cas-vec")
  local p, d, dd = P:jet(t)
  if not p then return nil end
  local v = V.norm(d)
  if v < 1e-12 then return nil end
  local T = V.scale(1/v, d)
  local c = V.cross(d, dd)
  local n = V.norm(c)
  local k = n / v^3
  if k < 1e-8 then return { p = p, T = T, k = 0, tau = 0 } end
  local B = V.scale(1/n, c)
  local ddd = P:d3(t)
  return { p = p, T = T, B = B, N = V.cross(B, T), k = k,
    tau = ddd and V.dot(c, ddd) / (n*n) or 0 }
end

return curves
