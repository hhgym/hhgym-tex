-- tikz-fieldlines.lua
-- Rechenkern des LaTeX-Pakets tikz-fieldlines.
--
-- Copyright (C) 2026 Marcel
-- This work may be distributed and/or modified under the conditions of the
-- LaTeX Project Public License, version 1.3c or later.
--
-- Alle Quellen leben im dreidimensionalen Raum. Die 2D-Darstellung ist der
-- Schnitt z = 0; in 3D werden die Ergebnisse mit der Projektionsmatrix von
-- tikz-pst3d auf die Zeichenebene abgebildet und nach Tiefe sortiert.
--
-- Einheiten (alle Konstanten = 1):
--   elektrisch:  E = q r/|r|^3,   V = q/|r|
--   Gravitation: g = -m r/|r|^3,  V = -m/|r|
--   magnetisch:  B in Einheiten mu0/(2 pi); Ringstroeme exakt ueber die
--                vollstaendigen elliptischen Integrale K, E (AGM),
--                gerade Leiter mit Biot-Savart.
-- Feldlinien: RK4 entlang der normierten Feldrichtung, Schrittweite
-- passt sich dem Abstand zur naechsten Quelle an.

local M = {}
M.version = "0.2"

local sqrt, abs, pi, floor, ceil, min, max, cos, sin, log =
  math.sqrt, math.abs, math.pi, math.floor, math.ceil, math.min, math.max,
  math.cos, math.sin, math.log
local function atan2(y, x) return math.atan(y, x) end
local huge = math.huge

---------------------------------------------------------------------------
-- Vektorhilfen
---------------------------------------------------------------------------
local function norm3(x, y, z)
  local n = sqrt(x * x + y * y + z * z)
  if n == 0 then return 1, 0, 0 end
  return x / n, y / n, z / n
end
local function cross(ax, ay, az, bx, by, bz)
  return ay * bz - az * by, az * bx - ax * bz, ax * by - ay * bx
end
-- zwei Einheitsvektoren senkrecht zu n mit e1 x e2 = n
local function basis(nx, ny, nz)
  local ax, ay, az = 1, 0, 0
  if abs(nx) > 0.8 then ax, ay, az = 0, 1, 0 end
  -- bevorzugt e1 in der xy-Ebene, damit 2D-Schnitte sauber bleiben
  if abs(nz) < 0.999 then ax, ay, az = 0, 0, 1 end
  local e1x, e1y, e1z = norm3(cross(ax, ay, az, nx, ny, nz))
  local e2x, e2y, e2z = cross(nx, ny, nz, e1x, e1y, e1z)
  return e1x, e1y, e1z, e2x, e2y, e2z
end

---------------------------------------------------------------------------
-- Ringstrom: K(m), E(m) ueber das arithmetisch-geometrische Mittel
---------------------------------------------------------------------------
local function ellipKE(m)
  local a, b = 1.0, sqrt(1.0 - m)
  local c2sum, pow = m, 1
  for _ = 1, 30 do
    local an = 0.5 * (a + b)
    local cn = 0.5 * (a - b)
    b = sqrt(a * b)
    a = an
    c2sum = c2sum + pow * 2 * cn * cn
    pow = pow * 2
    if abs(cn) < 1e-15 then break end
  end
  local K = pi / (2 * a)
  return K, K * (1 - 0.5 * c2sum)
end
M.ellipKE = ellipKE

-- Feld eines Rings (Radius a, Strom I) in Zylinderkoordinaten (rho>=0, z)
local function ringfield(a, I, rho, z)
  local r2 = rho * rho + z * z
  local alpha2 = a * a + r2 - 2 * a * rho
  local beta2 = a * a + r2 + 2 * a * rho
  if alpha2 < 1e-24 then return 0, 0 end
  local beta = sqrt(beta2)
  local m = 1 - alpha2 / beta2
  if m < 0 then m = 0 end
  local K, E = ellipKE(m)
  local Bz = I / beta * ((a * a - r2) / alpha2 * E + K)
  local Br = 0
  if rho > 1e-12 then
    Br = I * z / (rho * beta) * ((a * a + r2) / alpha2 * E - K)
  end
  return Br, Bz
end

local function loopB(l, px, py, pz)
  local rx, ry, rz = px - l.cx, py - l.cy, pz - l.cz
  local z = rx * l.nx + ry * l.ny + rz * l.nz
  local qx, qy, qz = rx - z * l.nx, ry - z * l.ny, rz - z * l.nz
  local rho = sqrt(qx * qx + qy * qy + qz * qz)
  local br, bz = ringfield(l.a, l.I, rho, z)
  if rho > 1e-12 then br = br / rho else br = 0 end
  return br * qx + bz * l.nx, br * qy + bz * l.ny, br * qz + bz * l.nz
end

local function wireB(w, px, py, pz)
  local rx, ry, rz = px - w.x, py - w.y, pz - w.z
  local t = rx * w.ux + ry * w.uy + rz * w.uz
  local qx, qy, qz = rx - t * w.ux, ry - t * w.uy, rz - t * w.uz
  local d2 = qx * qx + qy * qy + qz * qz
  if d2 < 1e-24 then return 0, 0, 0 end
  local f
  if w.infinite then
    f = w.I / d2
  else
    local s1, s2 = t, t - w.L
    f = w.I / (2 * d2) * (s1 / sqrt(s1 * s1 + d2) - s2 / sqrt(s2 * s2 + d2))
  end
  local cx, cy, cz = cross(w.ux, w.uy, w.uz, qx, qy, qz)
  return f * cx, f * cy, f * cz
end


---------------------------------------------------------------------------
-- Hilfen
---------------------------------------------------------------------------
local function pt3(t)
  if not t then return 0, 0, 0 end
  return t[1] or 0, t[2] or 0, t[3] or 0
end
local function asinh(x)
  if x < 0 then return -log(-x + sqrt(x * x + 1)) end
  return log(x + sqrt(x * x + 1))
end
local function reflect(px, py, pz, cx, cy, cz, nx, ny, nz)
  local d = (px - cx) * nx + (py - cy) * ny + (pz - cz) * nz
  return px - 2 * d * nx, py - 2 * d * ny, pz - 2 * d * nz
end
local function reflectv(vx, vy, vz, nx, ny, nz)
  local d = vx * nx + vy * ny + vz * nz
  return vx - 2 * d * nx, vy - 2 * d * ny, vz - 2 * d * nz
end
local function fmt(v) return string.format("%.6g", v) end

local function style_sign(base, q)
  if q > 0 then return "fl positive " .. base
  elseif q < 0 then return "fl negative " .. base end
  return "fl neutral " .. base
end
local function withstyle(st, extra)
  if extra and extra ~= "" then return st .. "," .. extra end
  return st
end

---------------------------------------------------------------------------
-- Elemente
--   e.field   'E' | 'B' | 'G'
--   e:F(x,y,z), e:V(x,y,z), e:dist(x,y,z), e:hit(x,y,z), e:hide(x,y,z)
--   e:seeds(n, ctx) -> { {x,y,z, sgn}, ... }
--   e:draw(o, P)
---------------------------------------------------------------------------
local E = {}   -- Konstruktoren

local function zero() return 0, 0, 0 end
local function nohit() return false end
local function far() return huge end

local function base(t)
  t.F = t.F or zero
  t.V = t.V or function() return 0 end
  t.dist = t.dist or far
  t.hit = t.hit or nohit
  t.hide = t.hide or nohit
  t.amount = t.amount or 0
  t.r = t.r or 0
  return t
end

-- Punktladung bzw. Kugel (hohl: Feld 0 innen)
function E.charge(s, ctx)
  local x, y, z = pt3(s.p)
  local q, r = s.q or 1, s.r or 0.15
  local hollow = s.hollow
  local e = base({ field = s.field or "E", kind = "charge", x = x, y = y, z = z,
                   q = q, amount = q, r = r, src = s })
  local sgn = (e.field == "G") and -1 or 1
  function e:F(px, py, pz)
    local dx, dy, dz = px - x, py - y, pz - z
    local r2 = dx * dx + dy * dy + dz * dz
    if r2 < 1e-24 then return 0, 0, 0 end
    local f
    if r2 < r * r then
      if hollow then return 0, 0, 0 end
      if e.field == "G" then f = sgn * q / (r * r * r)       -- homogene Kugel
      else f = q / (r2 * sqrt(r2)) end
    else
      f = sgn * q / (r2 * sqrt(r2))
    end
    return f * dx, f * dy, f * dz
  end
  function e:V(px, py, pz)
    local d = sqrt((px - x) ^ 2 + (py - y) ^ 2 + (pz - z) ^ 2)
    if d < r then
      if hollow then return sgn * q / r end
      if e.field == "G" then return sgn * q * (3 * r * r - d * d) / (2 * r * r * r) end
      d = max(d, 1e-9)
    end
    return sgn * q / d
  end
  function e:dist(px, py, pz)
    return sqrt((px - x) ^ 2 + (py - y) ^ 2 + (pz - z) ^ 2)
  end
  function e:hit(px, py, pz)
    return (px - x) ^ 2 + (py - y) ^ 2 + (pz - z) ^ 2 < (0.9 * r) ^ 2
  end
  function e:snap(px, py, pz)
    local d = self:dist(px, py, pz)
    if d < 1e-12 then return px, py, pz end
    return x + (px - x) * r / d, y + (py - y) * r / d, z + (pz - z) * r / d
  end
  e.cx, e.cy, e.cz = x, y, z
  return e
end

-- unendlich langer (2D) oder endlicher geladener Stab
function E.rod(s, ctx)
  local ax, ay, az = pt3(s.p)
  local q, r = s.q or 1, s.r or 0.06
  local e = base({ field = "E", kind = "rod", amount = q, r = r, src = s })
  local infinite = (s.q2 == nil)
  local ux, uy, uz, L = 0, 0, 1, 0
  local bx, by, bz = ax, ay, az
  if not infinite then
    bx, by, bz = pt3(s.q2)
    L = sqrt((bx - ax) ^ 2 + (by - ay) ^ 2 + (bz - az) ^ 2)
    ux, uy, uz = norm3(bx - ax, by - ay, bz - az)
  end
  local lam = infinite and q or q / L
  e.ax, e.ay, e.az, e.bx, e.by, e.bz, e.ux, e.uy, e.uz, e.L, e.infinite =
    ax, ay, az, bx, by, bz, ux, uy, uz, L, infinite
  e.cx, e.cy, e.cz = (ax + bx) / 2, (ay + by) / 2, (az + bz) / 2
  local function decomp(px, py, pz)
    local rx, ry, rz = px - ax, py - ay, pz - az
    local t = rx * ux + ry * uy + rz * uz
    local qx, qy, qz = rx - t * ux, ry - t * uy, rz - t * uz
    return t, qx, qy, qz, qx * qx + qy * qy + qz * qz
  end
  function e:F(px, py, pz)
    local t, qx, qy, qz, d2 = decomp(px, py, pz)
    if d2 < 1e-20 then d2 = 1e-20 end
    if infinite then
      local f = 2 * lam / d2
      return f * qx, f * qy, f * qz
    end
    local s1, s2 = t, t - L
    local r1, r2 = sqrt(s1 * s1 + d2), sqrt(s2 * s2 + d2)
    local fp = lam / d2 * (s1 / r1 - s2 / r2)    -- senkrecht (mal Vektor q)
    local fa = lam * (1 / r2 - 1 / r1)          -- parallel
    return fp * qx + fa * ux, fp * qy + fa * uy, fp * qz + fa * uz
  end
  function e:V(px, py, pz)
    local t, _, _, _, d2 = decomp(px, py, pz)
    local d = sqrt(max(d2, 1e-18))
    if infinite then return -2 * lam * log(d) end
    return lam * (asinh(t / d) - asinh((t - L) / d))
  end
  function e:dist(px, py, pz)
    local t, qx, qy, qz, d2 = decomp(px, py, pz)
    if infinite then return sqrt(d2) end
    local tc = max(0, min(L, t))
    return sqrt(d2 + (t - tc) ^ 2)
  end
  function e:hit(px, py, pz) return self:dist(px, py, pz) < 0.9 * r end
  return e
end

-- geladene Platte = Schar paralleler Stabladungen
function E.plate(s, ctx)
  local cx, cy, cz = pt3(s.p)
  local nx, ny, nz = norm3(pt3(s.axis))
  local w, th, q = s.w or 4, s.th or 0.1, s.q or 1
  local h = s.h or w
  local e1x, e1y, e1z, e2x, e2y, e2z
  if ctx.dim == 2 then
    e1x, e1y, e1z = norm3(-ny, nx, 0)
    e2x, e2y, e2z = 0, 0, 1
  else
    e1x, e1y, e1z, e2x, e2y, e2z = basis(nx, ny, nz)
  end
  local N = max(16, min(60, ceil(w / 0.08)))
  local rods = {}
  for k = 1, N do
    local t = -w / 2 + (k - 0.5) * w / N
    local px, py, pz = cx + t * e1x, cy + t * e1y, cz + t * e1z
    rods[k] = E.rod({ p = { px - h / 2 * e2x, py - h / 2 * e2y, pz - h / 2 * e2z },
                      q2 = { px + h / 2 * e2x, py + h / 2 * e2y, pz + h / 2 * e2z },
                      q = q / N }, ctx)
  end
  local e = base({ field = "E", kind = "plate", amount = q, r = th / 2, src = s,
    cx = cx, cy = cy, cz = cz, nx = nx, ny = ny, nz = nz, w = w, h = h, th = th,
    e1x = e1x, e1y = e1y, e1z = e1z, e2x = e2x, e2y = e2y, e2z = e2z })
  function e:F(px, py, pz)
    local fx, fy, fz = 0, 0, 0
    for k = 1, N do
      local a, b, c = rods[k]:F(px, py, pz)
      fx, fy, fz = fx + a, fy + b, fz + c
    end
    return fx, fy, fz
  end
  function e:V(px, py, pz)
    local v = 0
    for k = 1, N do v = v + rods[k]:V(px, py, pz) end
    return v
  end
  local function local3(px, py, pz)
    local rx, ry, rz = px - cx, py - cy, pz - cz
    return rx * e1x + ry * e1y + rz * e1z, rx * e2x + ry * e2y + rz * e2z,
           rx * nx + ry * ny + rz * nz
  end
  function e:dist(px, py, pz)
    local u, v, n = local3(px, py, pz)
    local du = max(0, abs(u) - w / 2)
    local dv = max(0, abs(v) - h / 2)
    return max(sqrt(du * du + dv * dv + n * n), 0.5 * w / N)
  end
  function e:hit(px, py, pz)
    local u, v, n = local3(px, py, pz)
    return abs(n) < th / 2 and abs(u) < w / 2 and abs(v) < h / 2
  end
  function e:mirror(cx0, cy0, cz0, mx, my, mz)
    local c = {}
    for k, v in pairs(s) do c[k] = v end
    c.p = { reflect(cx, cy, cz, cx0, cy0, cz0, mx, my, mz) }
    c.axis = { reflectv(nx, ny, nz, mx, my, mz) }
    c.q = -q
    return E.plate(c, ctx)
  end
  return e
end

-- Ringladung (Potential ueber das vollstaendige elliptische Integral K)
function E.ring(s, ctx)
  local cx, cy, cz = pt3(s.p)
  local nx, ny, nz = norm3(pt3(s.axis))
  local a, q, r = s.R or 1, s.q or 1, s.r or 0.07
  local e = base({ field = "E", kind = "ring", amount = q, r = r, src = s,
    cx = cx, cy = cy, cz = cz, nx = nx, ny = ny, nz = nz, a = a })
  local function cyl(px, py, pz)
    local rx, ry, rz = px - cx, py - cy, pz - cz
    local z = rx * nx + ry * ny + rz * nz
    local rho = sqrt(max(0, rx * rx + ry * ry + rz * rz - z * z))
    return rho, z
  end
  local function Vc(rho, z)
    local s2 = (a + rho) ^ 2 + z * z
    local m = 4 * a * rho / s2
    if m >= 1 then m = 1 - 1e-15 end
    local K = ellipKE(m)
    return 2 * q / pi * K / sqrt(s2)
  end
  function e:V(px, py, pz) return Vc(cyl(px, py, pz)) end
  function e:F(px, py, pz)
    local hh = 1e-5 * max(a, 1)
    local fx = -(self:V(px + hh, py, pz) - self:V(px - hh, py, pz)) / (2 * hh)
    local fy = -(self:V(px, py + hh, pz) - self:V(px, py - hh, pz)) / (2 * hh)
    local fz = -(self:V(px, py, pz + hh) - self:V(px, py, pz - hh)) / (2 * hh)
    return fx, fy, fz
  end
  function e:dist(px, py, pz)
    local rho, z = cyl(px, py, pz)
    return sqrt((rho - a) ^ 2 + z * z)
  end
  function e:hit(px, py, pz) return self:dist(px, py, pz) < 0.9 * r end
  return e
end

-- Punktdipol (z. B. Bildladung einer Kugel im homogenen Feld)
function E.dipole(s, ctx)
  local x, y, z = pt3(s.p)
  local px_, py_, pz_ = pt3(s.m)
  local e = base({ field = "E", kind = "dipole", image = s.image, src = s })
  function e:F(px, py, pz)
    local dx, dy, dz = px - x, py - y, pz - z
    local r2 = dx * dx + dy * dy + dz * dz
    if r2 < 1e-20 then return 0, 0, 0 end
    local r = sqrt(r2)
    local pr = (px_ * dx + py_ * dy + pz_ * dz) / r2
    local f = 1 / (r2 * r)
    return f * (3 * pr * dx - px_), f * (3 * pr * dy - py_), f * (3 * pr * dz - pz_)
  end
  function e:V(px, py, pz)
    local dx, dy, dz = px - x, py - y, pz - z
    local r2 = max(dx * dx + dy * dy + dz * dz, 1e-18)
    return (px_ * dx + py_ * dy + pz_ * dz) / (r2 * sqrt(r2))
  end
  return e
end

-- homogenes Feld
function E.uniform(s, ctx)
  local ux, uy, uz = pt3(s.vec)
  local e = base({ field = s.field, kind = "uniform", ux = ux, uy = uy, uz = uz,
                   nlines = s.lines, marks = s.marks, grid = s.grid or 0.8, src = s })
  function e:F() return ux, uy, uz end
  function e:V(px, py, pz) return -(ux * px + uy * py + uz * pz) end
  return e
end

-- Ringstrom / Spule / Magnet (Feld B)
function E.body(s, ctx)
  local x, y, z = pt3(s.p)
  local nx, ny, nz = norm3(pt3(s.axis))
  local n, L, I, a
  if s.kind == "coil" then
    n, L, I, a = max(1, floor((s.N or 1) + 0.5)), s.L or 0, s.I or 1, s.R or 1
    if n == 1 then L = 0 end
  else
    n, L, a = 12, s.L or 2, (s.w or 0.6) / 2
    I = s.strength or 1
  end
  local e = base({ field = "B", kind = s.kind, x = x, y = y, z = z, nx = nx, ny = ny,
    nz = nz, n = n, len = L, a = a, I = I, strength = s.strength, src = s,
    cx = x, cy = y, cz = z })
  local e1x, e1y, e1z, e2x, e2y, e2z = basis(nx, ny, nz)
  if ctx.dim == 2 then
    if abs(nz) > 1e-9 then error("tikz-fieldlines: in 2D muss die Achse in der Zeichenebene liegen") end
    e1x, e1y, e1z = norm3(-ny, nx, 0)
    e2x, e2y, e2z = cross(nx, ny, nz, e1x, e1y, e1z)
  end
  e.e1x, e.e1y, e.e1z, e.e2x, e.e2y, e.e2z = e1x, e1y, e1z, e2x, e2y, e2z
  local loops = {}
  for k = 1, n do
    local t = 0
    if n > 1 then t = -L / 2 + (k - 1) * L / (n - 1) end
    loops[k] = { cx = x + t * nx, cy = y + t * ny, cz = z + t * nz,
                 nx = nx, ny = ny, nz = nz, a = a, I = I, t = t }
  end
  e.loops = loops
  function e:F(px, py, pz)
    local fx, fy, fz = 0, 0, 0
    for k = 1, n do
      local bx, by, bz = loopB(loops[k], px, py, pz)
      fx, fy, fz = fx + bx, fy + by, fz + bz
    end
    return fx, fy, fz
  end
  function e:dist(px, py, pz)
    local rx, ry, rz = px - x, py - y, pz - z
    local zz = rx * nx + ry * ny + rz * nz
    local rho = sqrt(max(0, rx * rx + ry * ry + rz * rz - zz * zz))
    local zc = max(-L / 2, min(L / 2, zz))
    return sqrt((rho - a) ^ 2 + (zz - zc) ^ 2)
  end
  if s.kind == "magnet" then
    function e:hide(px, py, pz)
      local rx, ry, rz = px - x, py - y, pz - z
      local zz = rx * nx + ry * ny + rz * nz
      if abs(zz) >= L / 2 then return false end
      local u = rx * e1x + ry * e1y + rz * e1z
      local v = rx * e2x + ry * e2y + rz * e2z
      return abs(u) < a and abs(v) < a
    end
  end
  return e
end

-- gerader Leiter (Feld B)
function E.wire(s, ctx)
  local x, y, z = pt3(s.p)
  local e = base({ field = "B", kind = "wire", x = x, y = y, z = z, I = s.I or 1,
                   r = s.r or 0.08, src = s, cx = x, cy = y, cz = z })
  if s.q then
    local x2, y2, z2 = pt3(s.q)
    e.x2, e.y2, e.z2 = x2, y2, z2
    e.ux, e.uy, e.uz = norm3(x2 - x, y2 - y, z2 - z)
    e.L = sqrt((x2 - x) ^ 2 + (y2 - y) ^ 2 + (z2 - z) ^ 2)
    e.infinite = false
    e.cx, e.cy, e.cz = (x + x2) / 2, (y + y2) / 2, (z + z2) / 2
  else
    e.ux, e.uy, e.uz = 0, 0, 1
    e.infinite = true
  end
  function e:F(px, py, pz) return wireB(self, px, py, pz) end
  function e:dist(px, py, pz)
    local rx, ry, rz = px - x, py - y, pz - z
    local t = rx * self.ux + ry * self.uy + rz * self.uz
    if not self.infinite then t = max(0, min(self.L, t)) end
    return sqrt((rx - t * self.ux) ^ 2 + (ry - t * self.uy) ^ 2 + (rz - t * self.uz) ^ 2)
  end
  return e
end

-- geerdete leitende Ebene
function E.plane(s, ctx)
  local cx, cy, cz = pt3(s.p)
  local nx, ny, nz = norm3(pt3(s.axis))
  local e = base({ field = "E", kind = "plane", conductor = true, src = s,
    cx = cx, cy = cy, cz = cz, nx = nx, ny = ny, nz = nz })
  function e:hide(px, py, pz)
    return (px - cx) * nx + (py - cy) * ny + (pz - cz) * nz < 0
  end
  function e:hit(px, py, pz)
    return (px - cx) * nx + (py - cy) * ny + (pz - cz) * nz < 1e-6
  end
  function e:dist(px, py, pz)
    return abs((px - cx) * nx + (py - cy) * ny + (pz - cz) * nz)
  end
  function e:snap(px, py, pz)
    local d = (px - cx) * nx + (py - cy) * ny + (pz - cz) * nz
    return px - d * nx, py - d * ny, pz - d * nz
  end
  -- Spiegelbild eines Elements
  function e:images(list)
    local out = {}
    for _, el in ipairs(list) do
      if el.kind == "charge" then
        local mx, my, mz = reflect(el.x, el.y, el.z, cx, cy, cz, nx, ny, nz)
        local im = E.charge({ p = { mx, my, mz }, q = -el.q, r = el.r }, ctx)
        out[#out + 1] = im
      elseif el.kind == "rod" then
        local c = { q = -el.amount, r = el.r }
        c.p = { reflect(el.ax, el.ay, el.az, cx, cy, cz, nx, ny, nz) }
        if not el.infinite then c.q2 = { reflect(el.bx, el.by, el.bz, cx, cy, cz, nx, ny, nz) } end
        out[#out + 1] = E.rod(c, ctx)
      elseif el.kind == "plate" then
        out[#out + 1] = el:mirror(cx, cy, cz, nx, ny, nz)
      elseif el.kind == "ring" then
        local c = { q = -el.amount, R = el.a, r = el.r }
        c.p = { reflect(el.cx, el.cy, el.cz, cx, cy, cz, nx, ny, nz) }
        c.axis = { reflectv(el.nx, el.ny, el.nz, nx, ny, nz) }
        out[#out + 1] = E.ring(c, ctx)
      end
    end
    for _, im in ipairs(out) do im.image = true end
    return out
  end
  return e
end

-- leitende Kugel (geerdet, neutral oder mit Gesamtladung Q)
function E.sphere(s, ctx)
  local cx, cy, cz = pt3(s.p)
  local R = s.R or 1
  local e = base({ field = "E", kind = "sphere", conductor = true, src = s,
    cx = cx, cy = cy, cz = cz, a = R, r = R })
  function e:hide(px, py, pz)
    return (px - cx) ^ 2 + (py - cy) ^ 2 + (pz - cz) ^ 2 < R * R
  end
  function e:hit(px, py, pz)
    return (px - cx) ^ 2 + (py - cy) ^ 2 + (pz - cz) ^ 2 < (R * (1 + 1e-4)) ^ 2
  end
  function e:dist(px, py, pz)
    return abs(sqrt((px - cx) ^ 2 + (py - cy) ^ 2 + (pz - cz) ^ 2) - R)
  end
  function e:snap(px, py, pz)
    local d = sqrt((px - cx) ^ 2 + (py - cy) ^ 2 + (pz - cz) ^ 2)
    if d < 1e-12 then return px, py, pz end
    return cx + (px - cx) * R / d, cy + (py - cy) * R / d, cz + (pz - cz) * R / d
  end
  function e:images(list)
    local out = {}
    local Qind = 0
    for _, el in ipairs(list) do
      if el.kind == "charge" then
        local dx, dy, dz = el.x - cx, el.y - cy, el.z - cz
        local d = sqrt(dx * dx + dy * dy + dz * dz)
        if d <= R then error("tikz-fieldlines: Ladung innerhalb der leitenden Kugel") end
        local f = R * R / (d * d)
        local qi = -el.q * R / d
        Qind = Qind + qi
        out[#out + 1] = E.charge({ p = { cx + f * dx, cy + f * dy, cz + f * dz }, q = qi,
                                   r = 1e-6 }, ctx)
      elseif el.kind == "uniform" and el.field == "E" then
        out[#out + 1] = E.dipole({ p = { cx, cy, cz },
          m = { R ^ 3 * el.ux, R ^ 3 * el.uy, R ^ 3 * el.uz } }, ctx)
      elseif not el.conductor and el.kind ~= "dipole" then
        error("tikz-fieldlines: neben einer leitenden Kugel sind nur Punktladungen "
          .. "und homogene Felder moeglich")
      end
    end
    -- neutral: induzierte Ladung ausgleichen; Gesamtladung Q dazu
    local Qc = 0
    if s.mode == "neutral" then Qc = -Qind
    elseif s.mode == "charged" then Qc = (s.Q or 0) - Qind end
    if Qc ~= 0 then
      out[#out + 1] = E.charge({ p = { cx, cy, cz }, q = Qc, r = 1e-6 }, ctx)
    end
    for _, im in ipairs(out) do im.image = true end
    e.total = (s.mode == "grounded") and Qind or (Qind + Qc)
    return out
  end
  return e
end
---------------------------------------------------------------------------
local function num(v)
  if abs(v) < 5e-5 then return "0" end
  local s = string.format("%.4f", v)
  s = s:gsub("0+$", ""):gsub("%.$", "")
  return s
end

local Out = {}
Out.__index = Out

-- P.proj: 12 Zahlen (3x3-Matrix zeilenweise + Verschiebung) oder
-- P.projector: function(x,y,z) -> X, Y, Tiefe;  P.unit: Einheit der Ausgabe
local function newout(P)
  local o = setmetatable({ P = P, items = {}, seq = 0, unit = P.unit or "" }, Out)
  if P.projector then
    o.projf = P.projector
  elseif P.proj then
    local A = P.proj
    o.A = A
    o.projf = function(x, y, z)
      return A[1] * x + A[2] * y + A[3] * z + A[10],
             A[4] * x + A[5] * y + A[6] * z + A[11],
             A[7] * x + A[8] * y + A[9] * z + A[12]
    end
  else
    o.projf = function(x, y, z) return x, y, 0 end
  end
  o.sort = (P.dim == 3)
  -- Laengenmassstab der Projektion (fuer Radien)
  local X0, Y0 = o.projf(0, 0, 0)
  local s = 0
  for _, e in ipairs({ { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } }) do
    local X, Y = o.projf(e[1], e[2], e[3])
    s = max(s, sqrt((X - X0) ^ 2 + (Y - Y0) ^ 2))
  end
  if P.dim == 2 then
    local X = o.projf(1, 0, 0)
    s = abs(X - X0)
  end
  o.s = (s > 0) and s or 1
  -- Sichtrichtung (zum Betrachter) als Gradient der Tiefe
  local _, _, D0 = o.projf(0, 0, 0)
  local _, _, Dx = o.projf(1, 0, 0)
  local _, _, Dy = o.projf(0, 1, 0)
  local _, _, Dz = o.projf(0, 0, 1)
  o.view = { Dx - D0, Dy - D0, Dz - D0 }
  return o
end

function Out:proj(x, y, z) return self.projf(x, y, z) end

function Out:coord(x, y, z)
  local X, Y = self.projf(x, y, z)
  local u = self.unit
  return "(" .. num(X) .. u .. "," .. num(Y) .. u .. ")"
end

function Out:len(r)
  return num(r * self.s) .. self.unit
end

function Out:add(depth, tex, layer)
  self.seq = self.seq + 1
  self.items[#self.items + 1] = { d = depth or 0, n = self.seq, t = tex,
                                  back = (layer == "back") }
end

function Out:flush(writeln)
  local items = self.items
  table.sort(items, function(a, b)
    if a.back ~= b.back then return a.back end
    if self.sort and a.d ~= b.d then return a.d < b.d end
    return a.n < b.n
  end)
  for _, it in ipairs(items) do writeln(it.t) end
end

function Out:write(file, hash)
  local f = assert(io.open(file, "w"))
  f:write("\\hhgymcachedhash{", hash, "}%\n")
  self:flush(function(t) f:write(t, "\n") end)
  f:close()
end

-- Douglas-Peucker-artiges Ausduennen (gierig) auf 2D-Bildkoordinaten
local function simplify(pts, tol)
  if #pts < 3 or tol <= 0 then return pts end
  local out = { pts[1] }
  local ai = 1
  for i = 3, #pts do
    local a, c = pts[ai], pts[i]
    local dx, dy = c.X - a.X, c.Y - a.Y
    local dl = sqrt(dx * dx + dy * dy)
    local ok = true
    if dl > 0 then
      for j = ai + 1, i - 1 do
        local b = pts[j]
        if abs((b.X - a.X) * dy - (b.Y - a.Y) * dx) / dl > tol then ok = false break end
      end
    end
    if not ok or i - ai > 300 then
      out[#out + 1] = pts[i - 1]
      ai = i - 1
    end
  end
  out[#out + 1] = pts[#pts]
  return out
end

-- Weltpunkte -> Bildpunkte {X,Y,D, x,y,z}
function Out:screen(pts)
  local r = {}
  for i = 1, #pts do
    local p = pts[i]
    local X, Y, D = self.projf(p[1], p[2], p[3])
    r[i] = { X = X, Y = Y, D = D }
  end
  return r
end

function Out:pathstr(sp, i1, i2)
  local t = {}
  local unit = self.unit
  for i = i1, i2 do
    t[#t + 1] = "(" .. num(sp[i].X) .. unit .. "," .. num(sp[i].Y) .. unit .. ")"
  end
  return table.concat(t, "--")
end

-- Polylinie ausgeben (2D: in einem Stueck, 3D: in Stuecken nach Tiefe)
function Out:polyline(style, sp, closed)
  if #sp < 2 then return end
  if not self.sort then
    local s = self:pathstr(sp, 1, #sp)
    if closed then s = s .. "--cycle" end
    self:add(0, "\\flpath{" .. style .. "}{" .. s .. "}")
  else
    local chunk = 6
    local i = 1
    while i < #sp do
      local j = min(#sp, i + chunk)
      local d = 0
      for k = i, j do d = d + sp[k].D end
      self:add(d / (j - i + 1), "\\flpath{" .. style .. "}{" .. self:pathstr(sp, i, j) .. "}")
      i = j
    end
  end
end

-- kurzes Pfeilstueck an Weltpunkt p mit Richtung t
function Out:arrow(style, x, y, z, tx, ty, tz, eps, bias)
  local a = self:coord(x - eps * tx, y - eps * ty, z - eps * tz)
  local b = self:coord(x + eps * tx, y + eps * ty, z + eps * tz)
  local _, _, D = self:proj(x, y, z)
  self:add(D + 1e-6 + (bias or 0), "\\flpath{" .. style .. "}{" .. a .. "--" .. b .. "}")
end

---------------------------------------------------------------------------
-- sichtbare Stuecke einer Linie (im Kasten, nicht im Magneten)
---------------------------------------------------------------------------
local function inbox(P, p)
  local b = P.box
  return p[1] >= b[1] and p[1] <= b[2] and p[2] >= b[3] and p[2] <= b[4]
     and p[3] >= b[5] - 1e-9 and p[3] <= b[6] + 1e-9
end

-- Schnitt der Strecke p(in) -> q(out) mit dem Kasten
local function boxcut(P, p, q)
  local b = P.box
  local t = 1
  for k = 1, 3 do
    local lo, hi = b[2 * k - 1], b[2 * k]
    local d = q[k] - p[k]
    if q[k] > hi and d ~= 0 then t = min(t, (hi - p[k]) / d) end
    if q[k] < lo and d ~= 0 then t = min(t, (lo - p[k]) / d) end
  end
  t = max(0, t)
  return { p[1] + t * (q[1] - p[1]), p[2] + t * (q[2] - p[2]), p[3] + t * (q[3] - p[3]) }
end

local function pieces(P, pts, inmagnet)
  local res, cur = {}, nil
  local prev, prevok
  for i = 1, #pts do
    local p = pts[i]
    local ok = inbox(P, p) and not inmagnet(p[1], p[2], p[3])
    if ok then
      if not cur then
        cur = {}
        if prev and not inbox(P, prev) then cur[1] = boxcut(P, p, prev) end
      end
      cur[#cur + 1] = p
    elseif cur then
      if not inbox(P, p) then cur[#cur + 1] = boxcut(P, prev, p) end
      if #cur > 1 then res[#res + 1] = cur end
      cur = nil
    end
    prev, prevok = p, ok
  end
  if cur and #cur > 1 then res[#res + 1] = cur end
  return res
end

local function arclen(pts)
  local L = { 0 }
  for i = 2, #pts do
    local a, b = pts[i - 1], pts[i]
    L[i] = L[i - 1] + sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2 + (b[3] - a[3]) ^ 2)
  end
  return L
end

-- sichtbare Linienstuecke und Pfeilpositionen
local function contours(V, map, u1, u2, v1, v2, res, levels)
  local nu = max(2, ceil((u2 - u1) / res))
  local nv = max(2, ceil((v2 - v1) / res))
  local du, dv = (u2 - u1) / nu, (v2 - v1) / nv
  local G = {}
  for i = 0, nu do
    local col = {}
    for j = 0, nv do
      local x, y, z = map(u1 + i * du, v1 + j * dv)
      col[j] = V(x, y, z)
    end
    G[i] = col
  end
  local result = {}
  for _, lv in ipairs(levels) do
    -- Segmente: Kantenschluessel -> Punkt
    local segs = {}
    local function edgept(i1, j1, i2, j2)
      local a, b = G[i1][j1] - lv, G[i2][j2] - lv
      local t = a / (a - b)
      local u = u1 + (i1 + t * (i2 - i1)) * du
      local v = v1 + (j1 + t * (j2 - j1)) * dv
      local key
      if i1 == i2 then key = "v" .. i1 .. ":" .. min(j1, j2)
      else key = "h" .. min(i1, i2) .. ":" .. j1 end
      return key, u, v
    end
    for i = 0, nu - 1 do
      for j = 0, nv - 1 do
        local a, b, c, d = G[i][j] - lv, G[i + 1][j] - lv, G[i + 1][j + 1] - lv, G[i][j + 1] - lv
        local code = (a > 0 and 1 or 0) + (b > 0 and 2 or 0) + (c > 0 and 4 or 0) + (d > 0 and 8 or 0)
        if code ~= 0 and code ~= 15 then
          -- Kanten: 0 unten (i,j)-(i+1,j), 1 rechts, 2 oben, 3 links
          local E = {}
          local function e(k)
            if not E[k] then
              if k == 0 then E[k] = { edgept(i, j, i + 1, j) }
              elseif k == 1 then E[k] = { edgept(i + 1, j, i + 1, j + 1) }
              elseif k == 2 then E[k] = { edgept(i, j + 1, i + 1, j + 1) }
              else E[k] = { edgept(i, j, i, j + 1) } end
            end
            return E[k]
          end
          local pairs_ = {}
          local tbl = {
            [1] = { { 3, 0 } }, [2] = { { 0, 1 } }, [3] = { { 3, 1 } },
            [4] = { { 1, 2 } }, [6] = { { 0, 2 } }, [7] = { { 3, 2 } },
            [8] = { { 2, 3 } }, [9] = { { 2, 0 } }, [11] = { { 2, 1 } },
            [12] = { { 1, 3 } }, [13] = { { 1, 0 } }, [14] = { { 0, 3 } },
          }
          if code == 5 or code == 10 then
            local center = (a + b + c + d) / 4
            if (code == 5) == (center > 0) then
              pairs_ = { { 3, 2 }, { 1, 0 } }
            else
              pairs_ = { { 3, 0 }, { 1, 2 } }
            end
          else
            pairs_ = tbl[code]
          end
          for _, pr in ipairs(pairs_) do
            local p, q = e(pr[1]), e(pr[2])
            segs[#segs + 1] = { p, q }
          end
        end
      end
    end
    -- Segmente zu Linienzuegen verbinden
    local adj = {}
    for k, s in ipairs(segs) do
      for e = 1, 2 do
        local key = s[e][1]
        local l = adj[key]
        if not l then l = {} adj[key] = l end
        l[#l + 1] = k
      end
    end
    local used = {}
    local function other(k, key)
      local s = segs[k]
      if s[1][1] == key then return s[2] end
      return s[1]
    end
    local function nextseg(key, from)
      for _, k in ipairs(adj[key] or {}) do
        if not used[k] and k ~= from then return k end
      end
    end
    for k0 = 1, #segs do
      if not used[k0] then
        used[k0] = true
        local s = segs[k0]
        local chain = { s[1], s[2] }
        -- vorwaerts
        local key, last = s[2][1], k0
        while true do
          local k = nextseg(key, last)
          if not k then break end
          used[k] = true
          local p = other(k, key)
          chain[#chain + 1] = p
          key, last = p[1], k
        end
        local closed = (key == s[1][1]) and #chain > 3
        if not closed then
          key, last = s[1][1], k0
          local front = {}
          while true do
            local k = nextseg(key, last)
            if not k then break end
            used[k] = true
            local p = other(k, key)
            front[#front + 1] = p
            key, last = p[1], k
          end
          if #front > 0 then
            local c2 = {}
            for i = #front, 1, -1 do c2[#c2 + 1] = front[i] end
            for i = 1, #chain do c2[#c2 + 1] = chain[i] end
            chain = c2
          end
        end
        local pts = {}
        for i, p in ipairs(chain) do
          local x, y, z = map(p[2], p[3])
          pts[i] = { x, y, z }
        end
        result[#result + 1] = { pts = pts, closed = closed }
      end
    end
  end
  return result
end


---------------------------------------------------------------------------
-- Szene aufbauen
---------------------------------------------------------------------------
local function build(P)
  local ctx = { dim = P.dim }
  local real, conductors = {}, {}
  for _, s in ipairs(P.sources) do
    local k = s.kind
    local e
    if k == "charge" then e = E.charge(s, ctx)
    elseif k == "mass" then
      local c = {}
      for kk, v in pairs(s) do c[kk] = v end
      c.q, c.field, c.r = s.m or 1, "G", s.r or 0.2
      if c.q <= 0 then error("tikz-fieldlines: Massen muessen positiv sein") end
      e = E.charge(c, ctx)
      e.kind = "mass"
    elseif k == "rod" then e = E.rod(s, ctx)
    elseif k == "plate" then e = E.plate(s, ctx)
    elseif k == "ring" then e = E.ring(s, ctx)
    elseif k == "uniform" then e = E.uniform(s, ctx)
    elseif k == "coil" or k == "magnet" then e = E.body(s, ctx)
    elseif k == "wire" then e = E.wire(s, ctx)
    elseif k == "plane" then e = E.plane(s, ctx)
    elseif k == "sphere" then e = E.sphere(s, ctx)
    else error("tikz-fieldlines: unbekannte Quelle " .. tostring(k)) end
    e.style = s.style or ""
    e.label = s.label
    if e.conductor then conductors[#conductors + 1] = e else real[#real + 1] = e end
  end
  if #conductors > 1 then
    error("tikz-fieldlines: hoechstens ein Leiter je Szene")
  end
  -- 2D-Pruefungen
  if P.dim == 2 then
    for _, e in ipairs(real) do
      local s = e.src
      local _, _, z = pt3(s.p)
      if abs(z) > 1e-12 then
        error("tikz-fieldlines: in 2D muessen alle Quellen in der Ebene z = 0 liegen")
      end
      if e.kind == "wire" and not e.infinite then
        error("tikz-fieldlines: in 2D steht ein Leiter senkrecht zur Ebene; nur einen Punkt angeben")
      end
      if e.kind == "rod" and not e.infinite and abs(e.bz) > 1e-12 then
        error("tikz-fieldlines: in 2D muss ein Stab in der Ebene liegen")
      end
      if (e.kind == "plate" or e.kind == "ring") and abs(e.nz) > 1e-9 then
        error("tikz-fieldlines: in 2D muss die Achse in der Zeichenebene liegen")
      end
    end
  end
  if P.dim == 3 then
    for _, e in ipairs(real) do
      if e.kind == "rod" and e.infinite then
        error("tikz-fieldlines: in 3D braucht ein Stab zwei Endpunkte")
      end
    end
  end
  local all = {}
  for _, e in ipairs(real) do all[#all + 1] = e end
  local cond = conductors[1]
  if cond then
    all[#all + 1] = cond
    local Ereal = {}
    for _, e in ipairs(real) do if e.field == "E" then Ereal[#Ereal + 1] = e end end
    for _, im in ipairs(cond:images(Ereal)) do all[#all + 1] = im end
  end
  local C = { all = all, real = real, cond = cond, by = { E = {}, B = {}, G = {} } }
  for _, e in ipairs(all) do
    if e.field and C.by[e.field] then
      local l = C.by[e.field]
      l[#l + 1] = e
    end
  end
  -- Summenfelder
  C.F, C.V, C.near, C.hitters = {}, {}, {}, {}
  for f, list in pairs(C.by) do
    local n = #list
    C.F[f] = function(x, y, z)
      local fx, fy, fz = 0, 0, 0
      for i = 1, n do
        local a, b, c = list[i]:F(x, y, z)
        fx, fy, fz = fx + a, fy + b, fz + c
      end
      return fx, fy, fz
    end
    C.V[f] = function(x, y, z)
      local v = 0
      for i = 1, n do v = v + list[i]:V(x, y, z) end
      return v
    end
    local nonimg, hit = {}, {}
    for _, e in ipairs(list) do
      if not e.image then
        nonimg[#nonimg + 1] = e
        if e.hit ~= nohit then hit[#hit + 1] = e end
      end
    end
    C.near[f] = function(x, y, z)
      local d = huge
      for i = 1, #nonimg do
        local v = nonimg[i]:dist(x, y, z)
        if v < d then d = v end
      end
      return d
    end
    C.hitters[f] = hit
  end
  -- alle Koerper, an denen Bahnen enden
  local hitall = {}
  for _, e in ipairs(all) do
    if not e.image and e.hit ~= nohit then hitall[#hitall + 1] = e end
  end
  C.hitall = hitall
  C.hidden = function(x, y, z)
    for _, e in ipairs(all) do
      if not e.image and e:hide(x, y, z) then return true end
    end
    return false
  end
  -- Feld fuer "auto"
  local function has(f, pred)
    for _, e in ipairs(C.by[f]) do if not e.image and pred(e) then return true end end
    return false
  end
  local function notuni(e) return e.kind ~= "uniform" and not e.conductor end
  local function any(e) return true end
  if has("E", notuni) then C.auto = "E"
  elseif has("B", notuni) then C.auto = "B"
  elseif has("G", notuni) then C.auto = "G"
  elseif has("E", any) then C.auto = "E"
  elseif has("B", any) then C.auto = "B"
  elseif has("G", any) then C.auto = "G" end
  -- Kasten
  local b = P.box
  if P.dim == 2 then b[5], b[6] = 0, 0 end
  local size = max(b[2] - b[1], b[4] - b[3], b[6] - b[5])
  local m = (P.margin or 0.1) * size
  P.ext = { b[1] - m, b[2] + m, b[3] - m, b[4] + m, b[5] - m, b[6] + m }
  if P.dim == 2 then P.ext[5], P.ext[6] = -1, 1 end
  P.tol = (P.tolerance or 0.0005) * size
  C.size = size
  return C
end

local function fieldof(C, R, allowB)
  local f = R.field
  if not f or f == "auto" or f == "" then f = C.auto end
  if f == "electric" then f = "E" elseif f == "magnetic" then f = "B"
  elseif f == "gravity" then f = "G" end
  if not f then error("tikz-fieldlines: kein Feld in der Szene") end
  if f == "B" and allowB == false then
    error("tikz-fieldlines: fuer Magnetfelder gibt es kein Potential")
  end
  return f
end

---------------------------------------------------------------------------
-- Feldlinien verfolgen
---------------------------------------------------------------------------
local function newtracer(C, f, P, R)
  local T = {}
  local F, near, hitters = C.F[f], C.near[f], C.hitters[f]
  local flat = (P.dim == 2)
  local function dir(x, y, z, sgn)
    local fx, fy, fz = F(x, y, z)
    if flat then fz = 0 end
    local n = sqrt(fx * fx + fy * fy + fz * fz)
    if n < 1e-280 or n ~= n then return nil end
    return sgn * fx / n, sgn * fy / n, sgn * fz / n
  end
  local function rk4(x, y, z, h, sgn)
    local ax, ay, az = dir(x, y, z, sgn)
    if not ax then return nil end
    local bx, by, bz = dir(x + 0.5 * h * ax, y + 0.5 * h * ay, z + 0.5 * h * az, sgn)
    if not bx then return nil end
    local cx, cy, cz = dir(x + 0.5 * h * bx, y + 0.5 * h * by, z + 0.5 * h * bz, sgn)
    if not cx then return nil end
    local dx, dy, dz = dir(x + h * cx, y + h * cy, z + h * cz, sgn)
    if not dx then return nil end
    return x + h * (ax + 2 * bx + 2 * cx + dx) / 6,
           y + h * (ay + 2 * by + 2 * cy + dy) / 6,
           z + h * (az + 2 * bz + 2 * cz + dz) / 6, ax, ay, az
  end
  local ext = P.ext
  local hmax = R.step
  local hmin = hmax / 20
  function T.trace(x0, y0, z0, sgn, start)
    local pts = { { x0, y0, z0 } }
    local x, y, z = x0, y0, z0
    local len = 0
    local px, py, pz
    local excl = start and 2 * max(start.r or 0, hmax) or 0
    for _ = 1, R.maxsteps do
      local h = 0.2 * near(x, y, z)
      if h > hmax then h = hmax elseif h < hmin then h = hmin end
      local nx, ny, nz, ax, ay, az = rk4(x, y, z, h, sgn)
      if not nx then return pts, "stall" end
      if px and ax * px + ay * py + az * pz < -0.3 then return pts, "stall" end
      px, py, pz = ax, ay, az
      x, y, z = nx, ny, nz
      len = len + h
      pts[#pts + 1] = { x, y, z }
      for i = 1, #hitters do
        local e = hitters[i]
        if (e ~= start or len > excl) and e:hit(x, y, z) then
          if e.snap then pts[#pts] = { e:snap(x, y, z) } end
          return pts, "sink", e
        end
      end
      if len > 20 * hmax then
        local d2 = (x - x0) ^ 2 + (y - y0) ^ 2 + (z - z0) ^ 2
        if d2 < (1.5 * h) ^ 2 then
          pts[#pts] = { x0, y0, z0 }
          return pts, "closed"
        end
      end
      if x < ext[1] or x > ext[2] or y < ext[3] or y > ext[4]
         or z < ext[5] or z > ext[6] then
        return pts, "out"
      end
      if len > R.maxlength then return pts, "max" end
    end
    return pts, "max"
  end
  function T.both(x0, y0, z0, start)
    local fw, why, e1 = T.trace(x0, y0, z0, 1, start)
    if why == "closed" then return fw, nil, nil end
    local bw, _, e2 = T.trace(x0, y0, z0, -1, start)
    local pts = {}
    for i = #bw, 2, -1 do pts[#pts + 1] = bw[i] end
    for i = 1, #fw do pts[#pts + 1] = fw[i] end
    return pts, e2, e1
  end
  return T
end

local function reverse(t)
  local r = {}
  for i = #t, 1, -1 do r[#r + 1] = t[i] end
  return r
end

-- Startrichtungen auf der Kugel (Fibonacci-Gitter), Pol auf e
local function spheredirs(n, e)
  local d = {}
  local ga = pi * (3 - sqrt(5))
  local e1x, e1y, e1z, e2x, e2y, e2z
  if e then e1x, e1y, e1z, e2x, e2y, e2z = basis(e[1], e[2], e[3]) end
  for k = 0, n - 1 do
    local z = 1 - (2 * k + 1) / n
    local r = sqrt(max(0, 1 - z * z))
    local phi = k * ga
    local ux, uy, uz = r * cos(phi), r * sin(phi), z
    if e then
      ux, uy, uz = ux * e1x + uy * e2x + uz * e[1],
                   ux * e1y + uy * e2y + uz * e[2],
                   ux * e1z + uy * e2z + uz * e[3]
    end
    d[#d + 1] = { ux, uy, uz }
  end
  return d
end

local function count_for(R, amount)
  if R.proportional then return max(1, floor(R.lines * abs(amount) + 0.5)) end
  return max(1, floor(R.lines + 0.5))
end

local function nearest_other(list, c)
  local best, bd
  for _, o in ipairs(list) do
    if o ~= c and o.cx and not o.image and not o.conductor then
      local d = (o.cx - c.cx) ^ 2 + (o.cy - c.cy) ^ 2 + (o.cz - c.cz) ^ 2
      if not bd or d < bd then best, bd = o, d end
    end
  end
  return best
end

-- Startpunkte an einem Element
local function seeds_of(e, n, P, R, C, list)
  local S = {}
  local dim = P.dim
  local k = e.kind
  if k == "charge" or k == "mass" or (k == "rod" and e.infinite and dim == 2) then
    local cx, cy, cz = e.cx, e.cy, e.cz
    local r = e.r
    local o = nearest_other(list, e)
    if dim == 2 then
      local a0 = R.startangle * pi / 180
      if o then a0 = a0 + atan2(o.cy - cy, o.cx - cx) end
      for j = 0, n - 1 do
        local a = a0 + 2 * pi * j / n
        S[#S + 1] = { cx + r * cos(a), cy + r * sin(a), 0 }
      end
    else
      local dirv
      if o then dirv = { norm3(o.cx - cx, o.cy - cy, o.cz - cz) } end
      for _, d in ipairs(spheredirs(n, dirv)) do
        S[#S + 1] = { cx + r * d[1], cy + r * d[2], cz + r * d[3] }
      end
    end
  elseif k == "rod" then
    -- entlang des Stabs auf beiden Seiten (2D) bzw. ringsum (3D)
    local r = e.r
    local e1x, e1y, e1z, e2x, e2y, e2z = basis(e.ux, e.uy, e.uz)
    if dim == 2 then
      e1x, e1y, e1z = -e.uy, e.ux, 0
      local m = max(1, floor(n / 2 + 0.5))
      for j = 1, m do
        local t = e.L * (j - 0.5) / m
        for _, sg in ipairs({ 1, -1 }) do
          S[#S + 1] = { e.ax + t * e.ux + sg * r * e1x, e.ay + t * e.uy + sg * r * e1y, 0 }
        end
      end
    else
      local m = max(1, ceil(n / 4))
      local j = 0
      for i = 1, m do
        local t = e.L * (i - 0.5) / m
        for a = 0, 3 do
          j = j + 1
          if j > n then break end
          local ph = (a + 0.5 * (i % 2)) * pi / 2
          local c, s = cos(ph), sin(ph)
          S[#S + 1] = { e.ax + t * e.ux + r * (c * e1x + s * e2x),
                        e.ay + t * e.uy + r * (c * e1y + s * e2y),
                        e.az + t * e.uz + r * (c * e1z + s * e2z) }
        end
      end
    end
  elseif k == "plate" then
    local off = e.th / 2 + 0.002 * C.size
    if dim == 2 then
      local m = max(1, floor(n / 2 + 0.5))
      for j = 1, m do
        local t = 0.96 * e.w * ((j - 0.5) / m - 0.5)
        for _, sg in ipairs({ 1, -1 }) do
          S[#S + 1] = { e.cx + t * e.e1x + sg * off * e.nx, e.cy + t * e.e1y + sg * off * e.ny, 0 }
        end
      end
    else
      local m = max(1, floor(sqrt(n / 2) + 0.5))
      for i = 1, m do
        for j = 1, m do
          local u = 0.9 * e.w * ((i - 0.5) / m - 0.5)
          local v = 0.9 * e.h * ((j - 0.5) / m - 0.5)
          for _, sg in ipairs({ 1, -1 }) do
            S[#S + 1] = { e.cx + u * e.e1x + v * e.e2x + sg * off * e.nx,
                          e.cy + u * e.e1y + v * e.e2y + sg * off * e.ny,
                          e.cz + u * e.e1z + v * e.e2z + sg * off * e.nz }
          end
        end
      end
    end
  elseif k == "ring" then
    local e1x, e1y, e1z, e2x, e2y, e2z = basis(e.nx, e.ny, e.nz)
    local r = e.r
    if dim == 2 then
      e1x, e1y, e1z = norm3(-e.ny, e.nx, 0)
      local m = max(1, floor(n / 2 + 0.5))
      for _, sg in ipairs({ 1, -1 }) do
        local px, py = e.cx + sg * e.a * e1x, e.cy + sg * e.a * e1y
        for j = 0, m - 1 do
          local a = 2 * pi * (j + 0.5) / m
          S[#S + 1] = { px + r * cos(a), py + r * sin(a), 0 }
        end
      end
    else
      for j = 1, n do
        local ph = 2 * pi * (j - 0.5) / n
        local tu = 2 * pi * ((j % 3) / 3 + 1 / 6)
        local rx, ry, rz = cos(ph) * e1x + sin(ph) * e2x, cos(ph) * e1y + sin(ph) * e2y,
                           cos(ph) * e1z + sin(ph) * e2z
        local c, s = cos(tu), sin(tu)
        S[#S + 1] = { e.cx + (e.a + r * c) * rx + r * s * e.nx,
                      e.cy + (e.a + r * c) * ry + r * s * e.ny,
                      e.cz + (e.a + r * c) * rz + r * s * e.nz }
      end
    end
  elseif k == "coil" or k == "magnet" then
    if dim == 2 then
      for j = 1, n do
        local t = e.a * R.spread * ((2 * j - 1) / n - 1)
        S[#S + 1] = { e.x + t * e.e1x, e.y + t * e.e1y, 0 }
      end
    else
      local ga = pi * (3 - sqrt(5))
      for j = 1, n do
        local r = e.a * R.spread * sqrt((j - 0.5) / n)
        local u, v = r * cos(j * ga), r * sin(j * ga)
        S[#S + 1] = { e.x + u * e.e1x + v * e.e2x, e.y + u * e.e1y + v * e.e2y,
                      e.z + u * e.e1z + v * e.e2z }
      end
    end
  elseif k == "wire" then
    local mx, my, mz = e.cx, e.cy, e.cz
    local e1x, e1y, e1z = basis(e.ux, e.uy, e.uz)
    if dim == 2 then
      e1x, e1y, e1z = 1, 0, 0
      local others = {}
      for _, w in ipairs(list) do if w.kind == "wire" then others[#others + 1] = w end end
      local o = nearest_other(others, e)
      if o then e1x, e1y = norm3(e.cx - o.cx, e.cy - o.cy, 0) end
    end
    for j = 1, n do
      local d = e.r + j * R.spacing
      S[#S + 1] = { mx + d * e1x, my + d * e1y, mz + d * e1z }
    end
  elseif k == "uniform" then
    local ux, uy, uz = norm3(e.ux, e.uy, e.uz)
    local b = P.box
    local cx, cy, cz = (b[1] + b[2]) / 2, (b[3] + b[4]) / 2, (b[5] + b[6]) / 2
    local D = 0.5 * sqrt((b[2] - b[1]) ^ 2 + (b[4] - b[3]) ^ 2 + (b[6] - b[5]) ^ 2)
    local pts = {}
    if dim == 2 then
      if abs(ux) + abs(uy) < 1e-9 then return S end
      local px, py = norm3(-uy, ux, 0)
      for j = 1, n do
        local t = D * ((2 * j - 1) / n - 1)
        pts[#pts + 1] = { cx + t * px, cy + t * py, 0 }
      end
    else
      local e1x, e1y, e1z, e2x, e2y, e2z = basis(ux, uy, uz)
      local m = max(1, floor(sqrt(n) + 0.5))
      for i = 1, m do
        for j = 1, m do
          local s1 = D * ((2 * i - 1) / m - 1)
          local s2 = D * ((2 * j - 1) / m - 1)
          pts[#pts + 1] = { cx + s1 * e1x + s2 * e2x, cy + s1 * e1y + s2 * e2y,
                            cz + s1 * e1z + s2 * e2z }
        end
      end
    end
    -- Punkte in Hindernissen stromaufwaerts verschieben
    for _, p in ipairs(pts) do
      local x, y, z = p[1], p[2], p[3]
      local ok = false
      for _ = 1, 400 do
        local blocked = C.hidden(x, y, z)
        if not blocked then
          for _, h in ipairs(C.hitall) do
            if h:hit(x, y, z) then blocked = true break end
          end
        end
        if not blocked then ok = true break end
        x, y, z = x - 0.01 * C.size * ux, y - 0.01 * C.size * uy, z - 0.01 * C.size * uz
      end
      if ok then S[#S + 1] = { x, y, z } end
    end
  end
  return S
end

local function parse_starts(str, env)
  local out = {}
  if not str or str == "" then return out end
  for inner in str:gmatch("%(([^()]*)%)") do
    local f = load("return " .. inner, "start point", "t", env)
    if f then
      local ok, a, b, c = pcall(f)
      if ok and a then out[#out + 1] = { a, b or 0, c or 0 } end
    end
  end
  return out
end

local mathenv = {
  sqrt = sqrt, sin = sin, cos = cos, tan = math.tan, exp = math.exp,
  ln = log, log = log, abs = abs, pi = pi, atan = math.atan,
  sind = function(a) return sin(a * pi / 180) end,
  cosd = function(a) return cos(a * pi / 180) end,
}

-- Oberflaechenpunkte eines Leiters mit Normalen und Gewichten
local function surface_samples(cond, P, C, spacing)
  local out = {}
  local b = P.box
  local function inb(x, y, z)
    return x >= b[1] and x <= b[2] and y >= b[3] and y <= b[4]
       and z >= b[5] - 1e-9 and z <= b[6] + 1e-9
  end
  if cond.kind == "plane" then
    local D = 0.75 * sqrt((b[2] - b[1]) ^ 2 + (b[4] - b[3]) ^ 2 + (b[6] - b[5]) ^ 2)
    local mx, my, mz = (b[1] + b[2]) / 2, (b[3] + b[4]) / 2, (b[5] + b[6]) / 2
    local d = (mx - cond.cx) * cond.nx + (my - cond.cy) * cond.ny + (mz - cond.cz) * cond.nz
    mx, my, mz = mx - d * cond.nx, my - d * cond.ny, mz - d * cond.nz
    if P.dim == 2 then
      local tx, ty = -cond.ny, cond.nx
      local m = ceil(2 * D / spacing)
      for i = 0, m do
        local s = -D + i * spacing
        local x, y = mx + s * tx, my + s * ty
        if inb(x, y, 0) then out[#out + 1] = { x, y, 0, cond.nx, cond.ny, 0, spacing } end
      end
    else
      local e1x, e1y, e1z, e2x, e2y, e2z = basis(cond.nx, cond.ny, cond.nz)
      local m = ceil(2 * D / spacing)
      for i = 0, m do
        for j = 0, m do
          local s, t = -D + i * spacing, -D + j * spacing
          local x, y, z = mx + s * e1x + t * e2x, my + s * e1y + t * e2y, mz + s * e1z + t * e2z
          if inb(x, y, z) then
            out[#out + 1] = { x, y, z, cond.nx, cond.ny, cond.nz, spacing * spacing }
          end
        end
      end
    end
  else
    local R = cond.a
    if P.dim == 2 then
      local m = max(12, ceil(2 * pi * R / spacing))
      for i = 0, m - 1 do
        local a = 2 * pi * i / m
        out[#out + 1] = { cond.cx + R * cos(a), cond.cy + R * sin(a), 0, cos(a), sin(a), 0,
                          2 * pi * R / m }
      end
    else
      local m = max(30, ceil(4 * pi * R * R / (spacing * spacing)))
      for _, d in ipairs(spheredirs(m)) do
        out[#out + 1] = { cond.cx + R * d[1], cond.cy + R * d[2], cond.cz + R * d[3],
                          d[1], d[2], d[3], 4 * pi * R * R / m }
      end
    end
  end
  -- Flaechenladungsdichte ~ E.n direkt vor der Oberflaeche
  local F = C.F.E
  local eps = 1e-4 * C.size
  for _, s in ipairs(out) do
    local fx, fy, fz = F(s[1] + eps * s[4], s[2] + eps * s[5], s[3] + eps * s[6])
    s[8] = fx * s[4] + fy * s[5] + fz * s[6]
  end
  return out
end

local function compute_lines(C, P, R)
  local f = fieldof(C, R)
  local T = newtracer(C, f, P, R)
  local lines = {}
  local starts = parse_starts(R.starts, mathenv)
  if #starts > 0 then
    for _, s in ipairs(starts) do
      lines[#lines + 1] = (T.both(s[1], s[2], P.dim == 2 and 0 or s[3]))
    end
    return lines
  end
  local list = C.by[f]
  local others = 0
  for _, e in ipairs(list) do
    if not e.image and e.kind ~= "uniform" and not e.conductor then others = others + 1 end
  end
  local function nfor(e)
    if e.kind == "uniform" then
      if e.nlines and e.nlines >= 0 then return floor(e.nlines + 0.5) end
      return (others == 0) and max(1, floor(R.lines + 0.5)) or 0
    end
    if f == "B" then return max(1, floor(R.lines + 0.5)) end
    return count_for(R, e.amount)
  end
  local nin = 0
  if f == "E" then
    for _, e in ipairs(list) do
      if not e.image and not e.conductor and e.kind ~= "uniform" and e.amount > 0 then
        for _, s in ipairs(seeds_of(e, nfor(e), P, R, C, list)) do
          local pts, why, sink = T.trace(s[1], s[2], s[3], 1, e)
          if why == "sink" and sink.conductor then nin = nin + 1 end
          lines[#lines + 1] = pts
        end
      end
    end
    for _, e in ipairs(list) do
      if not e.image and not e.conductor and e.kind ~= "uniform" and e.amount < 0 then
        for _, s in ipairs(seeds_of(e, nfor(e), P, R, C, list)) do
          local pts, why, sink = T.trace(s[1], s[2], s[3], -1, e)
          if not (why == "sink" and sink.amount and sink.amount > 0 and not sink.conductor) then
            lines[#lines + 1] = reverse(pts)
          end
        end
      end
    end
  elseif f == "G" then
    for _, e in ipairs(list) do
      if e.kind == "mass" then
        for _, s in ipairs(seeds_of(e, nfor(e), P, R, C, list)) do
          lines[#lines + 1] = reverse((T.trace(s[1], s[2], s[3], -1, e)))
        end
      end
    end
  else
    for _, e in ipairs(list) do
      if e.kind == "coil" or e.kind == "magnet" or e.kind == "wire" then
        for _, s in ipairs(seeds_of(e, nfor(e), P, R, C, list)) do
          lines[#lines + 1] = (T.both(s[1], s[2], s[3]))
        end
      end
    end
  end
  -- homogene Felder
  for _, e in ipairs(list) do
    if e.kind == "uniform" then
      local n = nfor(e)
      if n > 0 then
        for _, s in ipairs(seeds_of(e, n, P, R, C, list)) do
          local pts, ea, eb = T.both(s[1], s[2], s[3])
          if eb and eb.conductor then nin = nin + 1 end
          lines[#lines + 1] = pts
        end
      end
    end
  end
  -- Linien, die an der positiv geladenen Seite eines Leiters beginnen
  local cond = C.cond
  if f == "E" and cond then
    local smp = surface_samples(cond, P, C, (P.dim == 2) and C.size / 400 or C.size / 60)
    local qp, qm = 0, 0
    for _, s in ipairs(smp) do
      if s[8] > 0 then qp = qp + s[8] * s[7] else qm = qm - s[8] * s[7] end
    end
    local nout = 0
    if nin > 0 and qm > 0 then
      nout = floor(nin * qp / qm + 0.5)
    elseif cond.total and cond.total > 0 then
      nout = count_for(R, cond.total)
    end
    if nout > 0 and qp > 0 then
      local acc, j = 0, 1
      for _, s in ipairs(smp) do
        if s[8] > 0 then
          acc = acc + s[8] * s[7]
          while j <= nout and acc >= (j - 0.5) / nout * qp do
            local eps = 0.003 * C.size
            lines[#lines + 1] = (T.trace(s[1] + eps * s[4], s[2] + eps * s[5],
              s[3] + eps * s[6], 1, cond))
            j = j + 1
          end
        end
      end
    end
  end
  return lines
end

---------------------------------------------------------------------------
-- Farbtabellen und PNG
---------------------------------------------------------------------------
local cmaps = {
  bwr = { { 0.10, 0.25, 0.65 }, { 0.45, 0.65, 0.95 }, { 1, 1, 1 }, { 0.98, 0.60, 0.45 }, { 0.70, 0.08, 0.10 } },
  viridis = { { 0.267, 0.005, 0.329 }, { 0.229, 0.322, 0.546 }, { 0.128, 0.567, 0.551 },
              { 0.369, 0.789, 0.383 }, { 0.993, 0.906, 0.144 } },
  gray = { { 0.15, 0.15, 0.15 }, { 1, 1, 1 } },
  jet = { { 0, 0, 0.55 }, { 0, 0.2, 1 }, { 0, 0.9, 1 }, { 0.6, 1, 0.4 }, { 1, 0.85, 0 },
          { 1, 0.2, 0 }, { 0.55, 0, 0 } },
  hot = { { 0.05, 0, 0 }, { 0.75, 0.05, 0 }, { 1, 0.6, 0 }, { 1, 1, 0.5 }, { 1, 1, 1 } },
  terrain = { { 0.15, 0.25, 0.6 }, { 0.2, 0.6, 0.9 }, { 0.4, 0.75, 0.4 }, { 0.85, 0.8, 0.5 },
              { 0.6, 0.45, 0.35 }, { 1, 1, 1 } },
}
local function cmap(name, t)
  local st = cmaps[name] or cmaps.viridis
  if t ~= t then t = 0 end
  t = max(0, min(1, t))
  local n = #st - 1
  local f = t * n
  local i = min(n - 1, floor(f))
  f = f - i
  local a, b = st[i + 1], st[i + 2]
  return a[1] + f * (b[1] - a[1]), a[2] + f * (b[2] - a[2]), a[3] + f * (b[3] - a[3])
end
local function rgbstyle(r, g, b)
  return string.format("{rgb,1:red,%.3f;green,%.3f;blue,%.3f}", r, g, b)
end

local crctable
local function crc32(s)
  if not crctable then
    crctable = {}
    for i = 0, 255 do
      local c = i
      for _ = 1, 8 do
        if c & 1 == 1 then c = 0xEDB88320 ~ (c >> 1) else c = c >> 1 end
      end
      crctable[i] = c
    end
  end
  local c = 0xFFFFFFFF
  for i = 1, #s do c = crctable[(c ~ s:byte(i)) & 0xFF] ~ (c >> 8) end
  return c ~ 0xFFFFFFFF
end
local function pngchunk(typ, data)
  return string.pack(">I4", #data) .. typ .. data .. string.pack(">I4", crc32(typ .. data))
end
local function writepng(fname, w, h, rows)
  local f = assert(io.open(fname, "wb"))
  f:write("\137PNG\r\n\26\n")
  f:write(pngchunk("IHDR", string.pack(">I4I4BBBBB", w, h, 8, 6, 0, 0, 0)))
  f:write(pngchunk("IDAT", zlib.compress(table.concat(rows), 9)))
  f:write(pngchunk("IEND", ""))
  f:close()
end

-- Wertebereich fuer Farben
local function quantile(t, q)
  local s = {}
  for i, v in ipairs(t) do s[i] = v end
  table.sort(s)
  if #s == 0 then return 0 end
  return s[max(1, min(#s, floor(q * #s + 0.5)))]
end

local function colorfun(f, vals, R)
  local gamma = R.gamma or 0.6
  if f == "E" then
    local absv = {}
    for i, v in ipairs(vals) do absv[i] = abs(v) end
    local vmax = R.vmax
    if not vmax or vmax == "auto" then vmax = quantile(absv, 0.97) end
    local vmin = R.vmin
    if vmin and vmin ~= "auto" then
      return function(v)
        local t = (v - vmin) / (vmax - vmin)
        return cmap(R.colormap, max(0, min(1, t)) ^ gamma)
      end
    end
    if vmax <= 0 then vmax = 1 end
    return function(v)
      local t = max(-1, min(1, v / vmax))
      local s = (t < 0) and -1 or 1
      return cmap(R.colormap, 0.5 + 0.5 * s * abs(t) ^ gamma)
    end
  else
    local vmin, vmax = R.vmin, R.vmax
    if not vmin or vmin == "auto" then vmin = quantile(vals, 0.02) end
    if not vmax or vmax == "auto" then vmax = quantile(vals, 1) end
    if vmax <= vmin then vmax = vmin + 1 end
    return function(v)
      local t = max(0, min(1, (v - vmin) / (vmax - vmin)))
      return cmap(R.colormap, t ^ gamma)
    end
  end
end

---------------------------------------------------------------------------
-- Linien: sichtbare Stuecke und Pfeile
---------------------------------------------------------------------------
local function line_data(P, R, lines, hidden, minlen)
  local out = {}
  for _, line in ipairs(lines) do
    local closed = false
    if #line > 3 then
      local a, b = line[1], line[#line]
      closed = (a[1] == b[1] and a[2] == b[2] and a[3] == b[3])
    end
    local ps = pieces(P, line, hidden)
    if #ps ~= 1 or #ps[1] < #line then closed = false end
    for _, pc in ipairs(ps) do
      local item = { pts = pc, closed = closed, arrows = {} }
      local L = arclen(pc)
      local total = L[#L]
      if total > minlen then
        for _, f in ipairs(R.arrowpos or {}) do
          if closed then f = (f + 0.381966 * (#out % 5)) % 1 end
          local s = f * total
          local j = 2
          while j < #pc and L[j] < s do j = j + 1 end
          local a, b = pc[j - 1], pc[j]
          local seg = L[j] - L[j - 1]
          local u = 0
          if seg > 0 then u = (s - L[j - 1]) / seg end
          local tx, ty, tz = norm3(b[1] - a[1], b[2] - a[2], b[3] - a[3])
          item.arrows[#item.arrows + 1] = { a[1] + u * (b[1] - a[1]),
            a[2] + u * (b[2] - a[2]), a[3] + u * (b[3] - a[3]), tx, ty, tz }
        end
      end
      out[#out + 1] = item
    end
  end
  return out
end

local function emit_linedata(o, P, style, data, eps, bias)
  for _, it in ipairs(data) do
    local sp = simplify(o:screen(it.pts), P.tol * o.s)
    if bias then for _, p in ipairs(sp) do p.D = p.D + bias end end
    o:polyline(style, sp, it.closed and not o.sort)
    for _, a in ipairs(it.arrows) do
      o:arrow(style .. ",fl arrow", a[1], a[2], a[3], a[4], a[5], a[6], eps, bias)
    end
  end
end

-- Punkte auf die Potentialflaeche heben
local function liftpts(pts, lift)
  for _, p in ipairs(pts) do p[3] = lift(p[1], p[2]) end
  return pts
end

---------------------------------------------------------------------------
-- Ebenen fuer Konturen und Pfeile
---------------------------------------------------------------------------
local function planemap(P, plane, at)
  local b = P.box
  if P.dim == 2 or plane == "xy" or plane == nil then
    return function(u, v) return u, v, (P.dim == 2) and 0 or (at or 0) end, b[1], b[2], b[3], b[4]
  elseif plane == "xz" then
    return function(u, v) return u, at, v end, b[1], b[2], b[5], b[6]
  else
    return function(u, v) return at, u, v end, b[3], b[4], b[5], b[6]
  end
end

local function default_levels(C, f, V, map, u1, u2, v1, v2, count)
  local pointonly, qmax, haspos, hasneg = true, 0, false, false
  for _, e in ipairs(C.by[f]) do
    if not e.image and not e.conductor then
      if e.kind ~= "charge" and e.kind ~= "mass" then pointonly = false end
      if e.amount > 0 then haspos = true elseif e.amount < 0 then hasneg = true end
      qmax = max(qmax, abs(e.amount))
    end
  end
  local lv = {}
  if C.cond then pointonly = false end
  if pointonly and qmax > 0 then
    local base = { 0.1, 0.2, 0.3, 0.5, 0.75, 1, 1.5, 2, 3, 5 }
    if f == "E" then
      for _, v in ipairs(base) do
        if haspos then lv[#lv + 1] = v * qmax end
        if hasneg then lv[#lv + 1] = -v * qmax end
      end
      if haspos and hasneg then lv[#lv + 1] = 0 end
    else
      for _, v in ipairs(base) do lv[#lv + 1] = -v * qmax end
    end
    return lv
  end
  -- sonst: gleichmaessig verteilte Quantile der Werte im Bild
  local vals = {}
  for i = 0, 40 do
    for j = 0, 40 do
      local x, y, z = map(u1 + (u2 - u1) * i / 40, v1 + (v2 - v1) * j / 40)
      if not C.hidden(x, y, z) then vals[#vals + 1] = V(x, y, z) end
    end
  end
  for k = 1, count do lv[k] = quantile(vals, (k - 0.5) / count) end
  return lv
end

---------------------------------------------------------------------------
-- Anforderungen berechnen und ausgeben
---------------------------------------------------------------------------
local H = {}   -- Handler je Art: function(o, C, P, R) -> data

function H.lines(o, C, P, R)
  local lines = compute_lines(C, P, R)
  if R.onsurface and C.lift then
    for _, l in ipairs(lines) do liftpts(l, C.lift) end
  end
  local data = line_data(P, R, lines, C.hidden, 0.03 * C.size)
  if o then emit_linedata(o, P, R.styleid, data, 0.004 * C.size, R.onsurface and C.bias) end
  return data
end

function H.equipotentials(o, C, P, R)
  local f = fieldof(C, R, false)
  local V = C.V[f]
  local map, u1, u2, v1, v2 = planemap(P, R.plane, R.at)
  if R.onsurface and C.lift then map, u1, u2, v1, v2 = planemap(P, "xy", 0) end
  local levels = {}
  for k, v in ipairs(R.values or {}) do levels[k] = v end
  if #levels == 0 then levels = default_levels(C, f, V, map, u1, u2, v1, v2, R.count or 12) end
  for k = 1, #levels do levels[k] = levels[k] * (R.factor or 1) end
  local cs = contours(V, map, u1, u2, v1, v2, R.res, levels)
  local out = {}
  for _, c in ipairs(cs) do
    -- Teile in Leitern weglassen
    for _, pc in ipairs(pieces(P, c.pts, C.hidden)) do
      if R.onsurface and C.lift then liftpts(pc, C.lift) end
      out[#out + 1] = { pts = pc, closed = c.closed and #pc == #c.pts }
    end
  end
  if o then
    for _, c in ipairs(out) do
      local sp = simplify(o:screen(c.pts), P.tol * o.s)
      if R.onsurface and C.bias then for _, p in ipairs(sp) do p.D = p.D + C.bias end end
      if c.closed and o.sort then sp[#sp + 1] = sp[1] end
      o:polyline(R.styleid, sp, c.closed)
    end
  end
  return out
end

function H.vectors(o, C, P, R)
  local f = fieldof(C, R)
  local F, near = C.F[f], C.near[f]
  local map, u1, u2, v1, v2 = planemap(P, R.plane, R.at)
  local h = R.spacing
  local nu = floor((u2 - u1) / h + 1e-9)
  local nv = floor((v2 - v1) / h + 1e-9)
  local ou = u1 + ((u2 - u1) - nu * h) / 2
  local ov = v1 + ((v2 - v1) - nv * h) / 2
  local pts, fmax, fmin = {}, 0, huge
  local flat = (P.dim == 2)
  local minsep = (R.minsep and R.minsep > 0) and R.minsep or 0.4 * h
  for i = 0, nu do
    for j = 0, nv do
      local x, y, z = map(ou + i * h, ov + j * h)
      local blocked = C.hidden(x, y, z) or near(x, y, z) < minsep
      if not blocked then
        for _, e in ipairs(C.hitall) do if e:hit(x, y, z) then blocked = true break end end
      end
      if not blocked then
        local fx, fy, fz = F(x, y, z)
        if flat then fz = 0 end
        local fl = sqrt(fx * fx + fy * fy + fz * fz)
        if fl > 0 then
          pts[#pts + 1] = { x, y, z, fx / fl, fy / fl, fz / fl, fl }
          fmax, fmin = max(fmax, fl), min(fmin, fl)
        end
      end
    end
  end
  local lmin, lmax = log(max(fmin, 1e-300)), log(max(fmax, 1e-300))
  local out = {}
  for _, p in ipairs(pts) do
    local l = R.length
    if R.scaling == "linear" then l = R.length * p[7] / fmax
    elseif R.scaling == "log" and lmax > lmin + 1e-12 then
      l = R.length * (0.2 + 0.8 * (log(p[7]) - lmin) / (lmax - lmin))
    end
    local hx, hy, hz = 0.5 * l * p[4], 0.5 * l * p[5], 0.5 * l * p[6]
    out[#out + 1] = { { p[1] - hx, p[2] - hy, p[3] - hz }, { p[1] + hx, p[2] + hy, p[3] + hz } }
  end
  if o then
    for _, v in ipairs(out) do
      local a, b = v[1], v[2]
      local _, _, d = o:proj((a[1] + b[1]) / 2, (a[2] + b[2]) / 2, (a[3] + b[3]) / 2)
      o:add(d, "\\flpath{" .. R.styleid .. "}{" .. o:coord(a[1], a[2], a[3]) .. "--" ..
        o:coord(b[1], b[2], b[3]) .. "}")
    end
  end
  return out
end

-- Bahn eines geladenen (oder ungeladenen) Teilchens
function H.trajectory(o, C, P, R)
  local q, m = R.q or 1, R.m or 1
  if m <= 0 then m = 1 end
  local x, y, z = pt3(R.p)
  local vx, vy, vz = pt3(R.v)
  local flat = (P.dim == 2)
  if flat then z, vz = 0, 0 end
  local FE, FB, FG = C.F.E, C.F.B, C.F.G
  local qm = q / m
  local function acc(px, py, pz, ux, uy, uz)
    local ex, ey, ez = FE(px, py, pz)
    local bx, by, bz = FB(px, py, pz)
    local gx, gy, gz = FG(px, py, pz)
    local ax = qm * (ex + uy * bz - uz * by) + gx
    local ay = qm * (ey + uz * bx - ux * bz) + gy
    local az = qm * (ez + ux * by - uy * bx) + gz
    if flat then az = 0 end
    return ax, ay, az
  end
  local T = R.time or 10
  local n = (R.dt and R.dt > 0) and ceil(T / R.dt) or 4000
  local dt = T / n
  local pts = { { x, y, z } }
  local ext = P.ext
  local ended = "time"
  for _ = 1, n do
    local k1x, k1y, k1z = acc(x, y, z, vx, vy, vz)
    local k1vx, k1vy, k1vz = vx, vy, vz
    local x2, y2, z2 = x + 0.5 * dt * k1vx, y + 0.5 * dt * k1vy, z + 0.5 * dt * k1vz
    local v2x, v2y, v2z = vx + 0.5 * dt * k1x, vy + 0.5 * dt * k1y, vz + 0.5 * dt * k1z
    local k2x, k2y, k2z = acc(x2, y2, z2, v2x, v2y, v2z)
    local x3, y3, z3 = x + 0.5 * dt * v2x, y + 0.5 * dt * v2y, z + 0.5 * dt * v2z
    local v3x, v3y, v3z = vx + 0.5 * dt * k2x, vy + 0.5 * dt * k2y, vz + 0.5 * dt * k2z
    local k3x, k3y, k3z = acc(x3, y3, z3, v3x, v3y, v3z)
    local x4, y4, z4 = x + dt * v3x, y + dt * v3y, z + dt * v3z
    local v4x, v4y, v4z = vx + dt * k3x, vy + dt * k3y, vz + dt * k3z
    local k4x, k4y, k4z = acc(x4, y4, z4, v4x, v4y, v4z)
    x = x + dt / 6 * (k1vx + 2 * v2x + 2 * v3x + v4x)
    y = y + dt / 6 * (k1vy + 2 * v2y + 2 * v3y + v4y)
    z = z + dt / 6 * (k1vz + 2 * v2z + 2 * v3z + v4z)
    vx = vx + dt / 6 * (k1x + 2 * k2x + 2 * k3x + k4x)
    vy = vy + dt / 6 * (k1y + 2 * k2y + 2 * k3y + k4y)
    vz = vz + dt / 6 * (k1z + 2 * k2z + 2 * k3z + k4z)
    if flat then z, vz = 0, 0 end
    pts[#pts + 1] = { x, y, z }
    local stop = false
    for _, e in ipairs(C.hitall) do
      if e:hit(x, y, z) then stop = true break end
    end
    if stop then ended = "hit" break end
    if x < ext[1] or x > ext[2] or y < ext[3] or y > ext[4] or z < ext[5] or z > ext[6] then
      ended = "out" break
    end
  end
  local data = line_data(P, R, { pts }, C.hidden, 0.03 * C.size)
  if o then
    emit_linedata(o, P, R.styleid, data, 0.004 * C.size)
    local x0, y0, z0 = pt3(R.p)
    if R.markstart then
      local _, _, d = o:proj(x0, y0, z0)
      o:add(d + 1e-6, "\\flpath{fl start mark}{" .. o:coord(x0, y0, z0) ..
        " circle[radius=" .. o:len(0.04 * C.size / 6) .. "]}")
    end
    if R.particle then
      local p = pts[#pts]
      local st = "fl particle"
      local lab = ""
      if q > 0 then st, lab = "fl particle,fl positive charge", "\\flplus"
      elseif q < 0 then st, lab = "fl particle,fl negative charge", "\\flminus" end
      local _, _, d = o:proj(p[1], p[2], p[3])
      o:add(d + 2e-6, "\\flball{" .. st .. "}{" .. o:coord(p[1], p[2], p[3]) .. "}{" ..
        o:len(R.pr or 0.1) .. "}{" .. lab .. "}")
    end
  end
  return data
end

-- Farbbild des Potentials (2D)
function H.map(o, C, P, R)
  if P.dim ~= 2 then error("tikz-fieldlines: \\potentialmap gibt es nur in 2D") end
  local f = fieldof(C, R, false)
  local V = C.V[f]
  local b = P.box
  local res = (R.res and R.res > 0) and R.res or C.size / 250
  local nx = max(2, ceil((b[2] - b[1]) / res))
  local ny = max(2, ceil((b[4] - b[3]) / res))
  local vals, mask = {}, {}
  for j = 1, ny do
    local y = b[4] - (j - 0.5) * (b[4] - b[3]) / ny
    for i = 1, nx do
      local x = b[1] + (i - 0.5) * (b[2] - b[1]) / nx
      local k = (j - 1) * nx + i
      vals[k] = V(x, y, 0)
      mask[k] = C.hidden(x, y, 0)
    end
  end
  local good = {}
  for k, v in ipairs(vals) do if not mask[k] then good[#good + 1] = v end end
  local col = colorfun(f, good, R)
  local rows = {}
  for j = 1, ny do
    local t = { "\0" }
    for i = 1, nx do
      local k = (j - 1) * nx + i
      if mask[k] then t[#t + 1] = "\0\0\0\0"
      else
        local r, g, bb = col(vals[k])
        t[#t + 1] = string.char(floor(255 * r + 0.5), floor(255 * g + 0.5),
                                floor(255 * bb + 0.5), 255)
      end
    end
    rows[j] = table.concat(t)
  end
  local file = (P.pngbase or "fieldlines") .. "-" .. R.id .. ".png"
  writepng(file, nx, ny, rows)
  if o then
    o:add(-huge, "\\flimage{" .. file .. "}{" .. num(b[1]) .. "}{" .. num(b[3]) .. "}{" ..
      num(b[2]) .. "}{" .. num(b[4]) .. "}{" .. R.styleid .. "}", "back")
  end
  return file
end

-- Potentialgebirge / Potentialtrichter (3D)
function H.surface(o, C, P, R)
  if P.dim ~= 3 then error("tikz-fieldlines: \\potentialsurface gibt es nur in 3D") end
  local lift = C.lift
  local b = P.box
  local n = max(4, floor((R.samples or 40) + 0.5))
  local lo, hi = C.liftlo, C.lifthi
  local Z = {}
  for i = 0, n do
    Z[i] = {}
    for j = 0, n do
      local x = b[1] + (b[2] - b[1]) * i / n
      local y = b[3] + (b[4] - b[3]) * j / n
      Z[i][j] = lift(x, y)
    end
  end
  if o then
    for i = 0, n - 1 do
      for j = 0, n - 1 do
        local xs = { b[1] + (b[2] - b[1]) * i / n, b[1] + (b[2] - b[1]) * (i + 1) / n }
        local ys = { b[3] + (b[4] - b[3]) * j / n, b[3] + (b[4] - b[3]) * (j + 1) / n }
        local c = { { xs[1], ys[1], Z[i][j] }, { xs[2], ys[1], Z[i + 1][j] },
                    { xs[2], ys[2], Z[i + 1][j + 1] }, { xs[1], ys[2], Z[i][j + 1] } }
        local zm, d = 0, 0
        local s = {}
        for k = 1, 4 do
          zm = zm + c[k][3] / 4
          local _, _, D = o:proj(c[k][1], c[k][2], c[k][3])
          d = d + D / 4
          s[k] = o:coord(c[k][1], c[k][2], c[k][3])
        end
        local t = (hi > lo) and (zm - lo) / (hi - lo) or 0.5
        local r, g, bb = cmap(R.colormap, t)
        o:add(d, "\\flpath{" .. R.styleid .. ",fill=" .. rgbstyle(r, g, bb) .. "}{" ..
          table.concat(s, "--") .. "--cycle}")
      end
    end
  end
  return Z
end

-- Hertzscher Dipol: Feldlinien als Hoehenlinien von
--   Psi = sin^2(theta) * ( cos(kr - phi)/(kr) - sin(kr - phi) )
function H.hertz(o, C, P, R)
  if P.dim ~= 2 then error("tikz-fieldlines: \\hertzdipole gibt es nur in 2D") end
  local x0, y0 = pt3(R.p)
  local ang = (R.angle or 90) * pi / 180
  local ax, ay = cos(ang), sin(ang)
  local k = 2 * pi / (R.wavelength or 2)
  local ph = (R.phase or 0) * pi / 180
  local rmin = 0.03 * (R.wavelength or 2)
  local function Psi(x, y)
    local dx, dy = x - x0, y - y0
    local r = sqrt(dx * dx + dy * dy)
    if r < rmin then r = rmin end
    local c = (dx * ax + dy * ay) / r
    local s2 = 1 - c * c
    local u = k * r - ph
    return s2 * (cos(u) / (k * r) - sin(u))
  end
  local levels = R.values or {}
  if #levels == 0 then levels = { -3, -1.5, -0.9, -0.6, -0.3, -0.1, 0.1, 0.3, 0.6, 0.9, 1.5, 3 } end
  local map, u1, u2, v1, v2 = planemap(P, "xy", 0)
  local cs = contours(function(x, y) return Psi(x, y) end, map, u1, u2, v1, v2,
    (R.res and R.res > 0) and R.res or C.size / 300, levels)
  if o then
    for _, c in ipairs(cs) do
      local sp = simplify(o:screen(c.pts), P.tol * o.s)
      o:polyline(R.styleid, sp, c.closed)
    end
    local L = (R.len or 0.4) / 2
    local sg = cos(ph) >= 0 and 1 or -1
    o:add(0, "\\flpath{fl dipole}{" .. o:coord(x0 - L * ax, y0 - L * ay, 0) .. "--" ..
      o:coord(x0 + L * ax, y0 + L * ay, 0) .. "}")
    o:add(0, "\\flball{" .. style_sign("charge", sg) .. "}{" .. o:coord(x0 + L * ax, y0 + L * ay, 0)
      .. "}{" .. o:len(0.06) .. "}{}")
    o:add(0, "\\flball{" .. style_sign("charge", -sg) .. "}{" .. o:coord(x0 - L * ax, y0 - L * ay, 0)
      .. "}{" .. o:len(0.06) .. "}{}")
  end
  return cs
end

-- elektromagnetische Welle (Momentaufnahme)
function H.wave(o, C, P, R)
  local x0, y0, z0 = pt3(R.p)
  local dx, dy, dz = norm3(pt3(R.dir or { 1, 0, 0 }))
  local ex, ey, ez
  if P.dim == 2 then ex, ey, ez = -dy, dx, 0
  else
    ex, ey, ez = pt3(R.pol or { 0, 0, 1 })
    local d = ex * dx + ey * dy + ez * dz
    ex, ey, ez = norm3(ex - d * dx, ey - d * dy, ez - d * dz)
  end
  local bx, by, bz = cross(dx, dy, dz, ex, ey, ez)
  local L, lam, A = R.len or 6, R.wavelength or 2, R.amplitude or 1
  local k, ph = 2 * pi / lam, (R.phase or 0) * pi / 180
  local N = max(40, ceil(L / lam * 48))
  local function curve(vx, vy, vz)
    local pts = {}
    for i = 0, N do
      local s = L * i / N
      local a = A * cos(k * s - ph)
      pts[#pts + 1] = { x0 + s * dx + a * vx, y0 + s * dy + a * vy, z0 + s * dz + a * vz }
    end
    return pts
  end
  if o then
    o:polyline("fl wave axis", o:screen({ { x0, y0, z0 }, { x0 + L * dx, y0 + L * dy, z0 + L * dz } }), false)
    local nv = max(1, floor((R.vectors or 8) * L / lam + 0.5))
    for _, comp in ipairs({ { "E", ex, ey, ez }, { "B", bx, by, bz } }) do
      if comp[1] == "E" or (P.dim == 3 and R.showB ~= false) then
        local st = (comp[1] == "E") and "fl wave E" or "fl wave B"
        o:polyline(st, o:screen(curve(comp[2], comp[3], comp[4])), false)
        for i = 0, nv do
          local s = L * i / nv
          local a = A * cos(k * s - ph)
          if abs(a) > 0.05 * A then
            local px, py, pz = x0 + s * dx, y0 + s * dy, z0 + s * dz
            local qx, qy, qz = px + a * comp[2], py + a * comp[3], pz + a * comp[4]
            local _, _, d = o:proj((px + qx) / 2, (py + qy) / 2, (pz + qz) / 2)
            o:add(d, "\\flpath{" .. st .. ",fl wave vector}{" .. o:coord(px, py, pz) .. "--" ..
              o:coord(qx, qy, qz) .. "}")
          end
        end
      end
    end
    local _, _, d = o:proj(x0 + L * dx, y0 + L * dy, z0 + L * dz)
    o:add(d, "\\flpath{fl wave axis,fl arrow}{" .. o:coord(x0 + (L - 0.01) * dx,
      y0 + (L - 0.01) * dy, z0 + (L - 0.01) * dz) .. "--" .. o:coord(x0 + L * dx, y0 + L * dy, z0 + L * dz) .. "}")
  end
end

-- Feldstaerke an einem Punkt
local function numtex(v, digits, comma)
  local s = string.format("%." .. digits .. "g", v)
  if s:find("e") then
    local m, e = s:match("^(.-)e([-+]%d+)$")
    s = m .. "\\cdot 10^{" .. tonumber(e) .. "}"
  end
  if comma then s = s:gsub("%.", "{,}") end
  return s
end

function H.probe(o, C, P, R)
  local f = fieldof(C, R)
  local x, y, z = pt3(R.p)
  if P.dim == 2 then z = 0 end
  local fx, fy, fz = C.F[f](x, y, z)
  if P.dim == 2 then fz = 0 end
  local fl = sqrt(fx * fx + fy * fy + fz * fz)
  if o and fl > 0 then
    local l = (R.len and R.len > 0) and R.len or (R.scale or 1) * fl
    local ux, uy, uz = fx / fl, fy / fl, fz / fl
    local qx, qy, qz = x + l * ux, y + l * uy, z + l * uz
    local _, _, d = o:proj(x, y, z)
    o:add(d + 1e-5, "\\flpath{" .. R.styleid .. "}{" .. o:coord(x, y, z) .. "--" .. o:coord(qx, qy, qz) .. "}")
    o:add(d + 2e-5, "\\flpath{fl probe point}{" .. o:coord(x, y, z) .. " circle[radius=" ..
      o:len(0.006 * C.size) .. "]}")
    if R.showlabel ~= false then
      local X0, Y0 = o:proj(x, y, z)
      local X1, Y1 = o:proj(qx, qy, qz)
      local an = floor(atan2(Y1 - Y0, X1 - X0) * 180 / pi + 180.5) % 360
      local val = numtex(fl, R.digits or 2, R.comma ~= false)
      o:add(d + 3e-5, "\\flnode{fl probe label,anchor=" .. an .. "}{" .. o:coord(qx, qy, qz) ..
        "}{\\flvalue{" .. val .. "}{" .. f .. "}}")
    end
  end
  return fl
end

---------------------------------------------------------------------------
-- Quellen zeichnen
---------------------------------------------------------------------------
-- Polygon an Halbraum (p - c).n <= 0 abschneiden
local function clippoly(poly, cx, cy, cz, nx, ny, nz)
  local out = {}
  local n = #poly
  for i = 1, n do
    local a, b = poly[i], poly[i % n + 1]
    local da = (a[1] - cx) * nx + (a[2] - cy) * ny + (a[3] - cz) * nz
    local db = (b[1] - cx) * nx + (b[2] - cy) * ny + (b[3] - cz) * nz
    if da <= 0 then out[#out + 1] = a end
    if (da < 0 and db > 0) or (da > 0 and db < 0) then
      local t = da / (da - db)
      out[#out + 1] = { a[1] + t * (b[1] - a[1]), a[2] + t * (b[2] - a[2]), a[3] + t * (b[3] - a[3]) }
    end
  end
  return out
end

local function polystr(o, poly)
  local s = {}
  for i, p in ipairs(poly) do s[i] = o:coord(p[1], p[2], p[3]) end
  return table.concat(s, "--") .. "--cycle"
end

local function draw_induced(o, C, P, cond, spacing)
  local smp = surface_samples(cond, P, C, spacing)
  local smax = 0
  for _, s in ipairs(smp) do smax = max(smax, abs(s[8])) end
  if smax <= 0 then return end
  for _, s in ipairs(smp) do
    local rel = abs(s[8]) / smax
    if rel > 0.06 then
      local off = 0.012 * C.size
      local x, y, z = s[1] - off * s[4], s[2] - off * s[5], s[3] - off * s[6]
      local _, _, d = o:proj(x, y, z)
      local vis = true
      if o.sort then
        vis = (s[4] * o.view[1] + s[5] * o.view[2] + s[6] * o.view[3]) > 0
        if cond.kind == "plane" then vis = true end
      end
      if vis then
        local st = (s[8] > 0) and "fl induced positive" or "fl induced negative"
        local lab = (s[8] > 0) and "\\flplus" or "\\flminus"
        o:add(d + 1e-3, "\\flnode{" .. st .. ",opacity=" .. string.format("%.2f", 0.25 + 0.75 * rel) ..
          "}{" .. o:coord(x, y, z) .. "}{" .. lab .. "}")
      end
    end
  end
end

local function emit_sources(o, C, P)
  local dim = P.dim
  local lift = C.lift
  local function Z(x, y, z)
    if lift then return lift(x, y) end
    return z
  end
  local function depth(x, y, z)
    local _, _, D = o:proj(x, y, z)
    return D
  end
  for _, e in ipairs(C.all) do
    if not e.image then
      local k = e.kind
      local extra = e.style
      if k == "charge" or k == "mass" then
        local st, lab
        if k == "mass" then st, lab = "fl mass", ""
        else
          st = style_sign("charge", e.q)
          lab = (e.q > 0) and "\\flplus" or ((e.q < 0) and "\\flminus" or "")
          if e.src.hollow then st = st .. ",fl hollow" end
        end
        if e.label then lab = e.label end
        local z = Z(e.x, e.y, e.z)
        o:add(depth(e.x, e.y, z) + (C.bias or 0), "\\flball{" .. withstyle(st, extra) .. "}{" ..
          o:coord(e.x, e.y, z) .. "}{" .. o:len(e.r) .. "}{" .. lab .. "}")
      elseif k == "rod" then
        if dim == 2 and e.infinite then
          local lab = (e.amount > 0) and "\\flplus" or ((e.amount < 0) and "\\flminus" or "")
          o:add(0, "\\flball{" .. withstyle(style_sign("charge", e.amount), extra) .. "}{" ..
            o:coord(e.ax, e.ay, 0) .. "}{" .. o:len(e.r * 2) .. "}{" .. lab .. "}")
        elseif dim == 2 then
          local nx, ny = -e.uy * e.r, e.ux * e.r
          local poly = { { e.ax + nx, e.ay + ny, 0 }, { e.bx + nx, e.by + ny, 0 },
                         { e.bx - nx, e.by - ny, 0 }, { e.ax - nx, e.ay - ny, 0 } }
          o:add(0, "\\flpath{" .. withstyle(style_sign("rod", e.amount), extra) .. "}{" .. polystr(o, poly) .. "}")
        else
          local pts = {}
          local ax, ay, az, bx, by, bz = e.ax, e.ay, e.az, e.bx, e.by, e.bz
          if e.infinite then az, bz = P.box[5], P.box[6] end
          for j = 0, 24 do
            local t = j / 24
            pts[#pts + 1] = { ax + t * (bx - ax), ay + t * (by - ay), az + t * (bz - az) }
          end
          o:polyline(withstyle(style_sign("rod 3d", e.amount), extra), o:screen(pts), false)
        end
      elseif k == "plate" then
        local poly = {}
        if dim == 2 then
          local w, t = e.w / 2, e.th / 2
          for _, c in ipairs({ { -w, -t }, { w, -t }, { w, t }, { -w, t } }) do
            poly[#poly + 1] = { e.cx + c[1] * e.e1x + c[2] * e.nx, e.cy + c[1] * e.e1y + c[2] * e.ny, 0 }
          end
          o:add(0, "\\flpath{" .. withstyle(style_sign("plate", e.amount), extra) .. "}{" .. polystr(o, poly) .. "}")
        else
          local w, h = e.w / 2, e.h / 2
          local dsum = 0
          for _, c in ipairs({ { -w, -h }, { w, -h }, { w, h }, { -w, h } }) do
            local p = { e.cx + c[1] * e.e1x + c[2] * e.e2x, e.cy + c[1] * e.e1y + c[2] * e.e2y,
                        e.cz + c[1] * e.e1z + c[2] * e.e2z }
            poly[#poly + 1] = p
            dsum = dsum + depth(p[1], p[2], p[3]) / 4
          end
          o:add(dsum, "\\flpath{" .. withstyle(style_sign("plate 3d", e.amount), extra) .. "}{" .. polystr(o, poly) .. "}")
        end
      elseif k == "ring" then
        local e1x, e1y, e1z, e2x, e2y, e2z = basis(e.nx, e.ny, e.nz)
        if dim == 2 then
          e1x, e1y = norm3(-e.ny, e.nx, 0)
          for _, sg in ipairs({ 1, -1 }) do
            local lab = (e.amount > 0) and "\\flplus" or ((e.amount < 0) and "\\flminus" or "")
            o:add(0, "\\flball{" .. withstyle(style_sign("charge", e.amount), extra) .. "}{" ..
              o:coord(e.cx + sg * e.a * e1x, e.cy + sg * e.a * e1y, 0) .. "}{" .. o:len(e.r * 1.6) .. "}{}")
          end
        else
          local pts = {}
          for j = 0, 64 do
            local ph = 2 * pi * j / 64
            local c, s = cos(ph), sin(ph)
            pts[#pts + 1] = { e.cx + e.a * (c * e1x + s * e2x), e.cy + e.a * (c * e1y + s * e2y),
                              e.cz + e.a * (c * e1z + s * e2z) }
          end
          o:polyline(withstyle(style_sign("ring 3d", e.amount), extra), o:screen(pts), false)
        end
      elseif k == "uniform" then
        if dim == 2 and e.marks and abs(e.ux) + abs(e.uy) < 1e-12 and e.uz ~= 0 then
          local b = P.box
          local g = e.grid
          local nx, ny = floor((b[2] - b[1]) / g), floor((b[4] - b[3]) / g)
          local ox = b[1] + ((b[2] - b[1]) - nx * g) / 2
          local oy = b[3] + ((b[4] - b[3]) - ny * g) / 2
          local dir = (e.uz > 0) and 1 or -1
          for i = 0, nx do
            for j = 0, ny do
              local x, y = ox + i * g, oy + j * g
              if not C.hidden(x, y, 0) then
                o:add(-1, "\\flwire{fl field mark" .. ((extra ~= "") and ("," .. extra) or "") ..
                  "}{fl field mark sym}{" .. o:coord(x, y, 0) .. "}{" .. o:len(0.09 * g) .. "}{" .. dir .. "}", "back")
              end
            end
          end
        end
      elseif k == "plane" then
        local b = P.box
        if dim == 2 then
          local poly = { { b[1], b[3], 0 }, { b[2], b[3], 0 }, { b[2], b[4], 0 }, { b[1], b[4], 0 } }
          -- Leiterseite: (p - c).n <= 0
          poly = clippoly(poly, e.cx, e.cy, e.cz, e.nx, e.ny, 0)
          if #poly > 2 then
            o:add(-1, "\\flpath{" .. withstyle("fl conductor", extra) .. "}{" .. polystr(o, poly) .. "}", "back")
          end
          local tx, ty = -e.ny, e.nx
          local D = C.size * 2
          o:add(1, "\\flpath{fl conductor edge}{" .. o:coord(e.cx - D * tx, e.cy - D * ty, 0) ..
            "--" .. o:coord(e.cx + D * tx, e.cy + D * ty, 0) .. "}")
        else
          local e1x, e1y, e1z, e2x, e2y, e2z = basis(e.nx, e.ny, e.nz)
          local D = C.size * 2
          local poly = {}
          for _, c in ipairs({ { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }) do
            poly[#poly + 1] = { e.cx + D * (c[1] * e1x + c[2] * e2x), e.cy + D * (c[1] * e1y + c[2] * e2y),
                                e.cz + D * (c[1] * e1z + c[2] * e2z) }
          end
          local hs = { { 1, 0, 0, b[2] }, { -1, 0, 0, -b[1] }, { 0, 1, 0, b[4] }, { 0, -1, 0, -b[3] },
                       { 0, 0, 1, b[6] }, { 0, 0, -1, -b[5] } }
          for _, h in ipairs(hs) do
            poly = clippoly(poly, h[1] * h[4], h[2] * h[4], h[3] * h[4], h[1], h[2], h[3])
            if #poly < 3 then break end
          end
          if #poly > 2 then
            local d = 0
            for _, p in ipairs(poly) do d = d + depth(p[1], p[2], p[3]) / #poly end
            o:add(d, "\\flpath{" .. withstyle("fl conductor 3d", extra) .. "}{" .. polystr(o, poly) .. "}")
          end
        end
        if e.src.induced ~= false then
          draw_induced(o, C, P, e, e.src.spacing or C.size / 25)
        end
      elseif k == "sphere" then
        o:add(depth(e.cx, e.cy, e.cz), "\\flball{" .. withstyle("fl conductor sphere", extra) ..
          "}{" .. o:coord(e.cx, e.cy, e.cz) .. "}{" .. o:len(e.a) .. "}{}")
        if e.src.induced ~= false then
          draw_induced(o, C, P, e, e.src.spacing or C.size / 25)
        end
      elseif k == "wire" then
        local st = withstyle("fl wire", extra)
        if dim == 2 then
          o:add(0, "\\flwire{" .. st .. "}{fl wire mark}{" .. o:coord(e.x, e.y, 0) ..
            "}{" .. o:len(e.r) .. "}{" .. ((e.I >= 0) and 1 or -1) .. "}")
        else
          local ax, ay, az, bx, by, bz = e.x, e.y, e.z, e.x2, e.y2, e.z2
          if e.infinite then ax, ay, az, bx, by, bz = e.x, e.y, P.box[5], e.x, e.y, P.box[6] end
          local pts = {}
          for j = 0, 24 do
            local t = j / 24
            pts[#pts + 1] = { ax + t * (bx - ax), ay + t * (by - ay), az + t * (bz - az) }
          end
          o:polyline(withstyle("fl wire 3d", extra), o:screen(pts), false)
          local dx, dy, dz = norm3(bx - ax, by - ay, bz - az)
          if e.I < 0 then dx, dy, dz = -dx, -dy, -dz end
          o:arrow(withstyle("fl wire 3d", extra) .. ",fl current", (ax + bx) / 2, (ay + by) / 2,
            (az + bz) / 2, dx, dy, dz, 0.15)
        end
      elseif k == "coil" or k == "magnet" then
        local e1x, e1y, e1z, e2x, e2y, e2z = e.e1x, e.e1y, e.e1z, e.e2x, e.e2y, e.e2z
        local nx, ny, nz = e.nx, e.ny, e.nz
        local ext = (extra ~= "") and ("," .. extra) or ""
        if k == "coil" then
          if dim == 2 then
            if e.src.outline then
              local h, a = e.len / 2, e.a
              local poly = {}
              for _, c in ipairs({ { -h, -a }, { h, -a }, { h, a }, { -h, a } }) do
                poly[#poly + 1] = { e.x + c[1] * nx + c[2] * e1x, e.y + c[1] * ny + c[2] * e1y, 0 }
              end
              o:add(0, "\\flpath{fl coil body" .. ext .. "}{" .. polystr(o, poly) .. "}")
            end
            for _, l in ipairs(e.loops) do
              for _, sd in ipairs({ 1, -1 }) do
                local px, py = l.cx + sd * l.a * e1x, l.cy + sd * l.a * e1y
                local cz = nx * (sd * e1y) - ny * (sd * e1x)
                local dir = (cz * l.I >= 0) and 1 or -1
                o:add(0, "\\flwire{fl coil" .. ext .. "}{fl coil mark}{" .. o:coord(px, py, 0) ..
                  "}{" .. o:len(e.src.wr or 0.08) .. "}{" .. dir .. "}")
              end
            end
          else
            for _, l in ipairs(e.loops) do
              local pts = {}
              local best, bestd = 0, -huge
              for j = 0, 64 do
                local phi = 2 * pi * j / 64
                local c, s = cos(phi), sin(phi)
                local x = l.cx + l.a * (c * e1x + s * e2x)
                local y = l.cy + l.a * (c * e1y + s * e2y)
                local z = l.cz + l.a * (c * e1z + s * e2z)
                pts[#pts + 1] = { x, y, z }
                local D = depth(x, y, z)
                if D > bestd and j < 64 then best, bestd = phi, D end
              end
              o:polyline("fl coil 3d" .. ext, o:screen(pts), false)
              local c, s = cos(best), sin(best)
              local sg = (l.I >= 0) and 1 or -1
              o:arrow("fl coil 3d" .. ext .. ",fl current",
                l.cx + l.a * (c * e1x + s * e2x), l.cy + l.a * (c * e1y + s * e2y),
                l.cz + l.a * (c * e1z + s * e2z),
                sg * (-s * e1x + c * e2x), sg * (-s * e1y + c * e2y), sg * (-s * e1z + c * e2z), 0.12)
            end
          end
        else
          local h, a = e.len / 2, e.a
          local north, south = "fl magnet north" .. ext, "fl magnet south" .. ext
          local nlab, slab = "N", "S"
          if (e.strength or 1) < 0 then north, south, nlab, slab = south, north, "S", "N" end
          local labels = e.src.labels ~= false
          local function W(t, u, v)
            return e.x + t * nx + u * e1x + v * e2x, e.y + t * ny + u * e1y + v * e2y,
                   e.z + t * nz + u * e1z + v * e2z
          end
          if dim == 2 then
            local function C2(t, u) return o:coord(W(t, u, 0)) end
            o:add(0, "\\flpath{" .. south .. "}{" .. C2(-h, -a) .. "--" .. C2(0, -a) ..
              "--" .. C2(0, a) .. "--" .. C2(-h, a) .. "--cycle}")
            o:add(0, "\\flpath{" .. north .. "}{" .. C2(0, -a) .. "--" .. C2(h, -a) ..
              "--" .. C2(h, a) .. "--" .. C2(0, a) .. "--cycle}")
            if labels then
              o:add(0, "\\flnode{fl pole label}{" .. C2(h / 2, 0) .. "}{" .. nlab .. "}")
              o:add(0, "\\flnode{fl pole label}{" .. C2(-h / 2, 0) .. "}{" .. slab .. "}")
            end
          else
            local Vw = o.view
            local function facing(vx, vy, vz) return Vw[1] * vx + Vw[2] * vy + Vw[3] * vz > 1e-9 end
            local function quad(style, c1, c2, c3, c4)
              local pts = { c1, c2, c3, c4 }
              local d = 0
              for q = 1, 4 do d = d + depth(pts[q][1], pts[q][2], pts[q][3]) / 4 end
              o:add(d, "\\flpath{" .. style .. "}{" .. polystr(o, pts) .. "}")
              return d
            end
            local function half(style, t1, t2, endsign, label)
              local dmax = -huge
              local function V3(t, u, v) return { W(t, u, v) } end
              if facing(e1x, e1y, e1z) then
                dmax = max(dmax, quad(style, V3(t1, a, -a), V3(t2, a, -a), V3(t2, a, a), V3(t1, a, a)))
              else
                dmax = max(dmax, quad(style, V3(t1, -a, -a), V3(t2, -a, -a), V3(t2, -a, a), V3(t1, -a, a)))
              end
              if facing(e2x, e2y, e2z) then
                dmax = max(dmax, quad(style, V3(t1, -a, a), V3(t2, -a, a), V3(t2, a, a), V3(t1, a, a)))
              else
                dmax = max(dmax, quad(style, V3(t1, -a, -a), V3(t2, -a, -a), V3(t2, a, -a), V3(t1, a, -a)))
              end
              local te = (endsign > 0) and t2 or t1
              if facing(endsign * nx, endsign * ny, endsign * nz) then
                dmax = max(dmax, quad(style, V3(te, -a, -a), V3(te, a, -a), V3(te, a, a), V3(te, -a, a)))
              end
              if labels then
                local cx, cy, cz = W((t1 + t2) / 2, 0, 0)
                o:add(dmax + 1e-6, "\\flnode{fl pole label}{" .. o:coord(cx, cy, cz) .. "}{" .. label .. "}")
              end
            end
            half(south, -h, 0, -1, slab)
            half(north, 0, h, 1, nlab)
          end
        end
      end
    end
  end
end

---------------------------------------------------------------------------
-- Ablauf
---------------------------------------------------------------------------
local defaults = {
  lines = { lines = 8, proportional = true, startangle = 0, starts = "",
            arrowpos = { 0.5 }, step = 0, maxsteps = 6000, maxlength = 0, spread = 0.9,
            spacing = 0.4 },
  equipotentials = { values = {}, factor = 1, res = 0, plane = "xy", at = 0, count = 12 },
  vectors = { spacing = 0.5, length = 0.4, scaling = "log", minsep = 0,
              plane = "xy", at = 0 },
  trajectory = { q = 1, m = 1, v = { 1, 0, 0 }, time = 10, dt = 0, arrowpos = { 0.5 } },
  map = { colormap = "auto", gamma = 0.6, res = 0 },
  surface = { colormap = "terrain", scale = 1, samples = 40 },
  hertz = { wavelength = 2, phase = 0, angle = 90 },
  wave = { wavelength = 2, amplitude = 1, len = 6, phase = 0, vectors = 8 },
  probe = { scale = 1, len = 0, digits = 2 },
}

local function prepare_request(C, P, R)
  for k, v in pairs(defaults[R.kind] or {}) do
    if R[k] == nil then R[k] = v end
  end
  if R.kind == "lines" then
    if not R.step or R.step <= 0 then R.step = 0.01 * C.size end
    if not R.maxlength or R.maxlength <= 0 then R.maxlength = 4 * C.size end
  elseif R.kind == "equipotentials" then
    if not R.res or R.res <= 0 then R.res = 0.008 * C.size end
  elseif R.kind == "map" then
    if R.colormap == "auto" or R.colormap == "" then
      R.colormap = (fieldof(C, R, false) == "E") and "bwr" or "viridis"
    end
  end
  R.styleid = R.styleid or ("fl@req" .. tostring(R.id))
  return R
end

-- Potentialflaeche vorbereiten (falls angefordert)
local function setup_lift(C, P)
  for _, R in ipairs(P.requests or {}) do
    if R.kind == "surface" then
      local f = fieldof(C, R, false)
      local V = C.V[f]
      local s = R.scale or 1
      local lo = (R.vmin and R.vmin ~= "auto") and R.vmin or P.box[5]
      local hi = (R.vmax and R.vmax ~= "auto") and R.vmax or P.box[6]
      C.liftlo, C.lifthi = lo, hi
      C.lift = function(x, y)
        local v = s * V(x, y, 0)
        if v ~= v then v = lo end
        return max(lo, min(hi, v))
      end
      C.bias = 0.03 * C.size
      return
    end
  end
end

local function process(o, C, P)
  setup_lift(C, P)
  local results = {}
  for _, R in ipairs(P.requests or {}) do
    prepare_request(C, P, R)
    local h = H[R.kind]
    if not h then error("tikz-fieldlines: unbekannte Darstellung " .. tostring(R.kind)) end
    results[#results + 1] = h(o, C, P, R)
  end
  if P.drawsources ~= false then emit_sources(o, C, P) end
  return results
end

-- Einstieg fuer das LaTeX-Paket
function M.run(P)
  local C = build(P)
  local o = newout(P)
  P.pngbase = P.pngbase or (P.outfile and P.outfile:gsub("%.tex$", "")) or "fieldlines"
  process(o, C, P)
  o:write(P.outfile, P.hash)
end

---------------------------------------------------------------------------
-- Lua-Schnittstelle (z. B. fuer luadraw)
---------------------------------------------------------------------------
local Scene = {}
Scene.__index = Scene

local function vec(t, default)
  if t == nil then return default end
  if type(t) == "table" then
    if t.x then return { t.x, t.y, t.z or 0 } end
    if t.re then return { t.re, t.im, 0 } end
    return { t[1] or 0, t[2] or 0, t[3] or 0 }
  end
  if type(t) == "number" then return { t, 0, 0 } end
  return default
end
local function axis_of(a, default)
  if a.axis then return vec(a.axis) end
  if a.angle then
    local ang = a.angle * pi / 180
    return { cos(ang), sin(ang), 0 }
  end
  return default or { 1, 0, 0 }
end

function M.scene(a)
  a = a or {}
  local b = a.box or { -5, 5, -4, 4, -4, 4 }
  return setmetatable({ dim = a.dim or 2,
    box = { b[1], b[2], b[3], b[4], b[5] or -4, b[6] or 4 },
    margin = a.margin, tolerance = a.tolerance, sources = {}, nreq = 0 }, Scene)
end

function Scene:add(s) self.sources[#self.sources + 1] = s; self.C = nil; return self end
local function at(a) return vec(a.at or a[1], { 0, 0, 0 }) end
function Scene:charge(a)
  return self:add({ kind = "charge", q = a.q or 1, p = at(a), r = a.radius,
    hollow = a.hollow, label = a.label, style = a.style or "" })
end
function Scene:mass(a)
  return self:add({ kind = "mass", m = a.m or 1, p = at(a), r = a.radius,
    label = a.label, style = a.style or "" })
end
function Scene:rod(a)
  local s = { kind = "rod", q = a.q or 1, r = a.radius, style = a.style or "" }
  if a.from then s.p, s.q2 = vec(a.from), vec(a.to) else s.p = at(a) end
  return self:add(s)
end
function Scene:plate(a)
  return self:add({ kind = "plate", q = a.q or 1, p = at(a), axis = axis_of(a, { 0, 1, 0 }),
    w = a.width or 4, h = a.depth, th = a.thickness or 0.1, style = a.style or "" })
end
function Scene:ringcharge(a)
  return self:add({ kind = "ring", q = a.q or 1, p = at(a), axis = axis_of(a),
    R = a.radius or 1, style = a.style or "" })
end
function Scene:uniform(a)
  local f, v = "E", a.E
  if a.B then f, v = "B", a.B elseif a.g then f, v = "G", a.g end
  return self:add({ kind = "uniform", field = f, vec = vec(v, { 1, 0, 0 }), lines = a.lines,
    marks = a.marks ~= false, grid = a.grid, style = a.style or "" })
end
function Scene:coil(a)
  return self:add({ kind = "coil", p = at(a), axis = axis_of(a),
    R = a.radius or 1, L = a.length or 2, N = a.turns or 6, I = a.I or 1,
    wr = a.wireradius or 0.08, outline = a.outline or false, style = a.style or "" })
end
function Scene:currentloop(a)
  return self:add({ kind = "coil", p = at(a), axis = axis_of(a),
    R = a.radius or 1, L = 0, N = 1, I = a.I or 1, wr = a.wireradius or 0.08,
    outline = false, style = a.style or "" })
end
function Scene:magnet(a)
  return self:add({ kind = "magnet", p = at(a), axis = axis_of(a),
    L = a.length or 2, w = a.width or 0.6, strength = a.strength or 1,
    labels = (a.labels ~= false), style = a.style or "" })
end
function Scene:wire(a)
  local s = { kind = "wire", I = a.I or 1, r = a.radius, style = a.style or "" }
  if a.from then s.p, s.q = vec(a.from), vec(a.to) else s.p = at(a) end
  return self:add(s)
end
function Scene:groundplane(a)
  return self:add({ kind = "plane", p = at(a), axis = axis_of(a, { 0, 1, 0 }),
    induced = a.induced, spacing = a.spacing, style = a.style or "" })
end
function Scene:conductingsphere(a)
  local mode = "grounded"
  if a.neutral then mode = "neutral" elseif a.Q then mode = "charged" end
  return self:add({ kind = "sphere", p = at(a), R = a.radius or 1, mode = mode, Q = a.Q,
    induced = a.induced, spacing = a.spacing, style = a.style or "" })
end

function Scene:context()
  if not self.C then
    local src = {}
    for i, s in ipairs(self.sources) do
      local c = {}
      for k, v in pairs(s) do c[k] = v end
      src[i] = c
    end
    local P = { dim = self.dim, box = { table.unpack(self.box) }, margin = self.margin,
                tolerance = self.tolerance, sources = src }
    self.P, self.C = P, build(P)
  end
  return self.C, self.P
end

-- Lua-Optionsnamen -> interne Felder
local function opts2req(kind, a)
  a = a or {}
  local R = { kind = kind }
  for k, v in pairs(a) do R[k] = v end
  if a.arrows then R.arrowpos = a.arrows end
  if a.resolution then R.res = a.resolution end
  if a.starts and type(a.starts) ~= "string" then
    local t = {}
    for _, p in ipairs(a.starts) do
      local v = vec(p)
      t[#t + 1] = "(" .. v[1] .. "," .. v[2] .. "," .. v[3] .. ")"
    end
    R.starts = table.concat(t, " ")
  end
  if kind == "vectors" then R.spacing = a.grid or a.spacing; R.minsep = a.mindist end
  if a.at and kind ~= "equipotentials" and kind ~= "vectors" then R.p = vec(a.at) end
  if kind == "equipotentials" or kind == "vectors" then R.at = a.at end
  if a.v then R.v = vec(a.v) end
  if a.min then R.vmin = a.min end
  if a.max then R.vmax = a.max end
  if a.length and kind ~= "vectors" then R.len = a.length end
  if a.onsurface then R.onsurface = true end
  return R
end

local function topoints(dim, pl)
  local ld = rawget(_G, "luadraw")
  local r = {}
  for i, p in ipairs(pl) do
    if ld and dim == 3 then r[i] = ld.pt3d.M(p[1], p[2], p[3])
    elseif ld then r[i] = ld.cpx.Z(p[1], p[2])
    else r[i] = { p[1], p[2], p[3] } end
  end
  return r
end

function Scene:data(kind, a)
  local C, P = self:context()
  local R = opts2req(kind, a)
  R.id = "data"
  prepare_request(C, P, R)
  return H[kind](nil, C, P, R)
end
local function aslists(dim, d)
  local L = {}
  for _, it in ipairs(d) do L[#L + 1] = topoints(dim, it.pts or it) end
  return L
end
function Scene:fieldlines(a) return aslists(self.dim, self:data("lines", a)) end
function Scene:equipotentials(a) return aslists(self.dim, self:data("equipotentials", a)) end
function Scene:vectors(a) return aslists(self.dim, self:data("vectors", a)) end
function Scene:trajectory(a) return aslists(self.dim, self:data("trajectory", a)) end
function Scene:field(x, y, z, f)
  local C = self:context()
  return C.F[f or C.auto](x, y, z or 0)
end
function Scene:potential(x, y, z, f)
  local C = self:context()
  return C.V[f or C.auto](x, y, z or 0)
end

local function luadraw_projector(g, dim)
  local ld = rawget(_G, "luadraw")
  if not ld then error("tikz-fieldlines: luadraw ist nicht geladen") end
  local function parse(s)
    local a, b = s:match("^%(([^,]+),([^)]+)%)$")
    return tonumber(a), tonumber(b)
  end
  if dim == 2 then
    return function(x, y, z)
      local X, Y = parse(g:Coord(ld.cpx.Z(x, y)))
      return X, Y, 0
    end
  end
  local N = g.Normal
  local ident = ld.isID(g.matrix)
  return function(x, y, z)
    local c = g:Proj3d(ld.pt3d.M(x, y, z))
    if not ident then c = g:Mtransform({ c })[1] end
    local X, Y = parse(g:Coord(c))
    return X, Y, N.x * x + N.y * y + N.z * z
  end
end

-- sc:Draw(g, { fieldlines=..., equipotentials=..., vectors=..., trajectories=...,
--              surface=..., probes=..., sources=true })
function Scene:Draw(g, a)
  a = a or {}
  local C, P = self:context()
  P.projector = luadraw_projector(g, self.dim)
  P.unit = ""
  local o = newout(P)
  local basestyle = { lines = "fl field line", equipotentials = "fl equipotential",
    vectors = "fl vector", trajectory = "fl trajectory", surface = "fl surface",
    probe = "fl probe", wave = "fl wave", hertz = "fl field line" }
  local reqs, defs = {}, {}
  M.styleid = M.styleid or 0
  for _, key in ipairs({ { "surface", "surface" }, { "vectors", "vectors" },
      { "equipotentials", "equipotentials" }, { "fieldlines", "lines" },
      { "trajectories", "trajectory" }, { "probes", "probe" } }) do
    local list = a[key[1]]
    if list then
      if list == true then list = { {} } end
      if type(list[1]) ~= "table" or list.style or list.lines then list = { list } end
      for _, opts in ipairs(list) do
        local R = opts2req(key[2], opts)
        M.styleid = M.styleid + 1
        R.id = "ld" .. M.styleid
        R.styleid = "fl@req" .. R.id
        defs[#defs + 1] = "\\tikzset{" .. R.styleid .. "/.style={" .. basestyle[key[2]] ..
          (opts.style and ("," .. opts.style) or "") .. "}}"
        reqs[#reqs + 1] = R
      end
    end
  end
  P.requests = reqs
  P.drawsources = (a.sources ~= false)
  P.pngbase = "fieldlines-ld"
  process(o, C, P)
  for _, d in ipairs(defs) do g:Writeln(d) end
  o:flush(function(t) g:Writeln(t) end)
  P.projector = nil
end

return M
