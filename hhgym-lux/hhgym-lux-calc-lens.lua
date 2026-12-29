-- hhgym-lux-calc-lens.lua -- Objektive aus mehreren Linsen: Hauptebenen, Pupillen,
--                   Strahlen im Raum, Vignettierung, Schaerfentiefe
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local LS = require('hhgym-lux-calc-lens')
--   LS.catalog[name]       -> Vorschrift { {R, d, Stoff [, halbe Hoehe]}, ... }, stop = {i, s}
--                             R in Lichtrichtung positiv, d = Abstand zur naechsten Flaeche,
--                             Stoff hinter der Flaeche (nil = Luft); die Blende steht s hinter
--                             der Flaeche i, stop.r = groesster Blendenradius
--   LS.new(spec, nm)       -> System S; S.x[i] = Scheitel, S.s = Flaechen, S.length
--   LS.scale(spec, k)      -> Vorschrift, alle Laengen mal k
--   S:cardinal(nm)         -> f, Hauptebene H, H' (Orte auf der Achse), Brennpunkte F, F'
--   S:pupils(r, nm)        -> Eintrittspupille {x, r}, Austrittspupille {x, r}
--   S:trace(p, d, nm, r)   -> Bildstrahl p, d und Punkte {x, y, z}; nil, i, Punkte = an der
--                             Flaeche i abgeschnitten (i = 0: Blende)
--   S:start(w, u, v, r, nm)-> Strahl zum Feldwinkel w (Bogenmass) durch die Stelle (u, v)
--                             der Eintrittspupille (Einheitskreis)
--   S:open(w, r, nm, n)    -> freier Anteil der Pupille, Raster der freien Stellen
--   LS.dof(f, N, g, c)     -> naher, ferner Punkt, hyperfokale Entfernung
local LS = {}
local O = require("hhgym-lux-calc-optics")
local sqrt, abs, huge, tan, sin, cos = math.sqrt, math.abs, math.huge, math.tan, math.sin, math.cos

-- Bekannte Bauformen. Triplet, Tessar und Doppel-Gauss sind verbreitete Lehrbuchbeispiele,
-- Achromat, Tele und Retrofokus sind fuer dieses Paket gerechnet (Laengen in mm).
LS.catalog = {
  triplet = { { 22.01359, 3.258956, "N-SK16", 9.5 }, { -435.76044, 6.007551, nil, 9.5 },
    { -22.21328, 0.9999746, "F2", 5 }, { 20.29192, 4.750409, nil, 5 },
    { 79.68360, 2.952076, "N-SK16", 7.5 }, { -18.39533, 0, nil, 7.5 },
    stop = { 4, 0 }, maxstop = 4.8 },
  tessar = { { 1.628, 0.357, "1.6116/58.4", 0.78 }, { -27.57, 0.189, nil, 0.78 },
    { -3.457, 0.081, "1.6053/37.9", 0.62 }, { 1.582, 0.325, nil, 0.62 },
    { huge, 0.217, "1.5123/57.0", 0.68 }, { 1.920, 0.396, "1.6116/58.4", 0.68 }, { -2.4, 0, nil, 0.68 },
    stop = { 4, 0.1 }, maxstop = 0.58 },
  gauss = { { 56.20238, 8.75, "1.60738/56.65", 33 }, { 152.28580, 0.5, nil, 32 },
    { 37.68262, 12.5, "N-SK16", 19.5 }, { huge, 3.8, "1.60342/38.03", 19.5 }, { 24.23130, 30.116, nil, 19.5 },
    { -28.37731, 3.8, "1.60342/38.03", 19.5 }, { huge, 11, "N-SK16", 19.5 }, { -37.92546, 0.5, nil, 19.5 },
    { 177.41176, 7, "N-SK16", 26 }, { -79.46143, 0, nil, 26 }, stop = { 5, 16.369 }, maxstop = 13.3 },
  achromat = { { 59.5380, 7, "N-BK7", 17 }, { -40.9138, 3, "F2", 17 }, { -157.1307, 0, nil, 17 },
    stop = { 0, 0 }, maxstop = 17 },
  telephoto = { { 24.3297, 8, "N-BK7", 12.5 }, { -31.7745, 3, "F2", 12.5 }, { 376.4422, 30, nil, 12.5 },
    { -13.9238, 2, "N-BK7", 8 }, { -88.1774, 4, "F2", 8 }, { -32.6724, 0, nil, 8 },
    stop = { 3, 8 }, maxstop = 8.95 },
  retrofocus = { { -87.4959, 4, "N-BK7", 34 }, { 587.7488, 50, nil, 34 }, { 57.7608, 9, "N-SK16", 19 },
    { -114.8605, 16, nil, 19 }, { -36.4555, 4, "F2", 14 }, { 54.3018, 4, nil, 14 },
    { 87.7740, 9, "N-SK16", 19 }, { -41.8648, 0, nil, 19 }, stop = { 4, 5 }, maxstop = 14 },
}

function LS.scale(spec, k)
  local t = { stop = { spec.stop[1], spec.stop[2] * k }, maxstop = spec.maxstop and spec.maxstop * k }
  for i, s in ipairs(spec) do t[i] = { s[1] * k, s[2] * k, s[3], s[4] and s[4] * k } end
  return t
end

local Sys = {}
Sys.__index = Sys
local air = function() return 1 end
function LS.new(spec, nm)
  local S = setmetatable({ s = {}, x = {}, nm = nm or 587.5618 }, Sys)
  local x = 0
  for i, q in ipairs(spec) do
    local mat, err
    if q[3] then mat, err = O.material(q[3]) end
    if err then return nil, err end
    S.s[i] = { R = q[1], c = abs(q[1]) == huge and 0 or 1 / q[1], d = q[2], mat = mat, n = mat and mat.n or air, h = q[4] or huge }
    S.x[i] = x
    if i < #spec then x = x + q[2] end
  end
  S.length = x
  local st = spec.stop or { 1, 0 }
  S.stop = { i = st[1], x = (S.x[st[1]] or 0) + st[2] }
  S.maxstop = spec.maxstop or huge
  return S
end

-- Matrix von kurz vor der Flaeche a bis kurz hinter die Flaeche b
local function matrix(S, a, b, nm)
  local M = { 1, 0, 0, 1 }
  for i = a, b do
    local s = S.s[i]
    if i > a then M = O.mul(O.space(S.x[i] - S.x[i-1]), M) end
    M = O.mul(O.surface(s.c == 0 and huge or s.R, i > 1 and S.s[i-1].n(nm) or 1, s.n(nm)), M)
  end
  return M
end
function Sys:cardinal(nm)
  local f, a, b = O.cardinal(matrix(self, 1, #self.s, nm or self.nm))
  return f, a, self.length + b, a - f, self.length + b + f
end
function Sys:pupils(r, nm)
  nm = nm or self.nm
  local i, x = self.stop.i, self.stop.x
  local A = i > 0 and O.mul(O.space(x - self.x[i]), matrix(self, 1, i, nm)) or { 1, x, 0, 1 }
  local en = { x = A[2] / A[1], r = abs(r / A[1]) }
  local ex = { x = x, r = r }
  if i < #self.s then
    local B = O.mul(matrix(self, i + 1, #self.s, nm), O.space(self.x[i+1] - x))
    ex = { x = self.length - B[2] / B[4], r = abs(r / B[4]) }
  end
  return en, ex
end

-- Strahl im Raum; p, d: Punkt und Einheitsvektor {x, y, z}, x laengs der Achse
function Sys:trace(p, d, nm, r)
  nm = nm or self.nm
  local x, y, z, a, b, c = p[1], p[2], p[3], d[1], d[2], d[3]
  local n, pts = 1, { { x, y, z } }
  local function stop()
    if not r then return true end
    local t = (self.stop.x - x) / a
    local Y, Z = y + t * b, z + t * c
    return Y * Y + Z * Z <= r * r * (1 + 1e-9)
  end
  if self.stop.i == 0 and not stop() then return nil, 0, pts end
  for i, s in ipairs(self.s) do
    local t = (self.x[i] - x) / a                   -- bis zur Scheitelebene, dann zur Kugel
    local Y, Z = y + t * b, z + t * c
    local F = s.c * (Y * Y + Z * Z)
    local G = a - s.c * (Y * b + Z * c)
    local w = G * G - s.c * F
    if w < 0 then return nil, i, pts end
    t = t + F / (G + (a < 0 and -1 or 1) * sqrt(w))
    x, y, z = x + t * a, y + t * b, z + t * c
    pts[#pts+1] = { x, y, z }
    if y * y + z * z > s.h * s.h * (1 + 1e-9) then return nil, i, pts end
    local N1, N2, N3 = s.c * (x - self.x[i]) - 1, s.c * y, s.c * z     -- Normale gegen das Licht
    local ci = -(a * N1 + b * N2 + c * N3)
    local n2 = s.n(nm)
    local m = n / n2
    local k = 1 - m * m * (1 - ci * ci)
    if k < 0 then return nil, i, pts end
    local q = m * ci - sqrt(k)
    a, b, c = m * a + q * N1, m * b + q * N2, m * c + q * N3
    n = n2
    if i == self.stop.i and not stop() then
      local u = (self.stop.x - x) / a
      pts[#pts+1] = { self.stop.x, y + u * b, z + u * c }
      return nil, 0, pts
    end
  end
  return { x, y, z }, { a, b, c }, pts
end

-- Hauptstrahl zum Feldwinkel w: Hoehe in der Eintrittspupille, sodass er die Blendenmitte trifft
function Sys:aim(w, nm)
  local en = self:pupils(1, nm)
  local function miss(y0)
    local d = { cos(w), sin(w), 0 }
    local r, e, pts = self:trace({ en.x - 1e3 * d[1], y0 - 1e3 * d[2], 0 }, d, nm)
    if not r then return nil end
    local i = self.stop.i
    local p, q = pts[i+1], pts[i+2] or { r[1] + e[1], r[2] + e[2] }
    if i == #self.s then p, q = r, { r[1] + e[1], r[2] + e[2] } end
    return p[2] + (self.stop.x - p[1]) / (q[1] - p[1]) * (q[2] - p[2])
  end
  local h = {}
  for i, s in ipairs(self.s) do h[i] = s.h; s.h = huge end
  local a, b = 0, 1e-3 * abs((self:cardinal(nm)))
  local fa, fb = miss(a), miss(b)
  for _ = 1, 20 do
    if not fa or not fb or abs(fb - fa) < 1e-14 then break end
    local c = b - fb * (b - a) / (fb - fa)
    a, fa, b, fb = b, fb, c, miss(c)
    if fb and abs(fb) < 1e-9 then break end
  end
  for i, s in ipairs(self.s) do s.h = h[i] end
  return fb and b or 0, en
end
function Sys:start(w, u, v, r, nm, lead)
  self.aims = self.aims or {}
  local key = w .. "/" .. (nm or self.nm)
  if not self.aims[key] then self.aims[key] = { self:aim(w, nm) } end
  local y0, en = self.aims[key][1], self.aims[key][2]
  local d = { cos(w), sin(w), 0 }
  local p = { en.x, y0 + u * en.r * r, v * en.r * r }
  local t = (-(lead or 0) - p[1]) / d[1]
  return { p[1] + t * d[1], p[2] + t * d[2], p[3] }, d
end
function Sys:open(w, r, nm, n)
  n = n or 41
  local all, free, grid = 0, 0, {}
  for i = 1, n do
    local u = -1 + 2 * (i - 0.5) / n
    grid[i] = {}
    for j = 1, n do
      local v = -1 + 2 * (j - 0.5) / n
      if u * u + v * v <= 1 then
        all = all + 1
        local p, d = self:start(w, u, v, r, nm, 1)
        if self:trace(p, d, nm) then free = free + 1; grid[i][j] = true end
      end
    end
  end
  return free / all, grid
end

function LS.dof(f, N, g, c)
  local H = f * f / (N * c) + f
  return g * (H - f) / (H + g - 2 * f), g < H and g * (H - f) / (H - g) or huge, H
end

return LS
