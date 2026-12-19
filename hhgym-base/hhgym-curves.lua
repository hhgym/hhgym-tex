-- hhgym-curves.lua -- Kurvenkern der tikz-hhgym-Pakete
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Werkzeuge fuer ebene Parameterkurven t -> {x, y} und Rollkurven.
-- Genutzt von tikz-conics und tikz-spirograph, Grundlage fuer tikz-curves.
--   local Cu = require('hhgym-curves')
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
local curves = {}
local sqrt, abs, sin, cos, pi = math.sqrt, math.abs, math.sin, math.cos, math.pi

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

return curves
