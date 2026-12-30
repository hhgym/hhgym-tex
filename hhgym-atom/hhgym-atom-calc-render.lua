-- hhgym-atom-calc-render.lua -- Orbitale als Bild: Flaechen im Raum, Punktwolken, Dichtebilder
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local G = require('hhgym-atom-calc-render')
--   G.view(az, el)                      Blickrichtung: { r=, u=, w= } Bildachsen rechts, oben, zum Betrachter
--   G.surface(file, orbs, c, R, V, o)   Flaechen |psi|^2 = c im Wuerfel [-R, R] als PNG mit Transparenz.
--                                       Je Bildpunkt wird der Sehstrahl bis zur Flaeche verfolgt.
--                                       o = { size=, colors = {{r,g,b}, ..} (je Orbital plus, minus), cut = funktion(x,y,z) }
--                                       Liefert hidden(p): liegt der Punkt p verdeckt?
--   G.cloud(file, orb, R, V, o)         n Punkte, mit der Wahrscheinlichkeitsdichte ausgewuerfelt
--   G.section(file, f, R, o)            Dichtebild von f(a, b) in einer Ebene
local G = {}
local PNG = require("hhgym-base-png")
local sqrt, cos, sin, rad, max, min, floor, abs, char = math.sqrt, math.cos, math.sin, math.rad, math.max, math.min, math.floor, math.abs, string.char

function G.view(az, el)
  local a, e = rad(az), rad(el)
  return { r = { -sin(a), cos(a), 0 }, u = { -sin(e) * cos(a), -sin(e) * sin(a), cos(e) }, w = { cos(e) * cos(a), cos(e) * sin(a), sin(e) } }
end
local function byte(v) return max(0, min(255, floor(v * 255 + 0.5))) end

function G.surface(file, orbs, c, R, V, o)
  local N, k = o.size or 300, sqrt(c)
  local r, u, w = V.r, V.u, V.w
  local cut, n = o.cut, #orbs
  local psi1 = orbs[1].psi
  -- welches Orbital umschliesst den Punkt? 0: keines; zweiter Wert: psi
  local function raw(x, y, z)
    if n == 1 then local v = psi1(x, y, z) if v > k or v < -k then return 1, v end return 0, v end
    local best, bv = 0, 0
    for i = 1, n do local v = orbs[i].psi(x, y, z) if abs(v) > abs(bv) then best, bv = i, v end end
    if abs(bv) > k then return best, bv end
    return 0, bv
  end
  local function inside(x, y, z)
    if cut and cut(x, y, z) then return 0, 0 end
    return raw(x, y, z)
  end
  local steps = o.steps or 90
  local h = 2 * R / steps
  local L = { 0.35, 0.45, 0.82 }                         -- Licht: rechts, oben, vorn
  local function trace(a, b, t1)
    -- von vorn (t = R) nach hinten
    local s = R * R - a * a - b * b
    if s <= 0 then return nil end
    s = sqrt(s)
    local ox, oy, oz = a * r[1] + b * u[1], a * r[2] + b * u[2], a * r[3] + b * u[3]
    local t = t1 or s
    local tp = t
    while t > -s do
      local x, y, z = ox + t * w[1], oy + t * w[2], oz + t * w[3]
      local i, v = inside(x, y, z)
      if i > 0 then
        local p, q = tp, t
        for _ = 1, 12 do
          local m = (p + q) / 2
          local j, vv = inside(ox + m * w[1], oy + m * w[2], oz + m * w[3])
          if j > 0 then q, i, v = m, j, vv else p = m end
        end
        return q, i, v, ox + q * w[1], oy + q * w[2], oz + q * w[3]
      end
      tp, t = t, t - h
    end
    return nil
  end
  local col = o.colors
  local function shade(a, b)
    local t, i, v, x, y, z = trace(a, b)
    if not t then return nil end
    local base = col[2 * i - (v > 0 and 1 or 0)] or col[(v > 0 and 1 or 2)]
    -- Schnittflaeche: der Strahl kam aus dem weggeschnittenen Teil
    if cut then
      local e = 0.02 * h
      local fx, fy, fz = x + e * w[1] * 3, y + e * w[2] * 3, z + e * w[3] * 3
      if cut(fx, fy, fz) and raw(fx, fy, fz) > 0 then
        local f = 0.55 + 0.45 * min(1, k / max(abs(v), 1e-12))
        return base[1] * f + (1 - f) * 0.15, base[2] * f + (1 - f) * 0.15, base[3] * f + (1 - f) * 0.15
      end
    end
    local psi, e = orbs[i].psi, 1e-3 * R
    local gx, gy, gz = psi(x + e, y, z) - psi(x - e, y, z), psi(x, y + e, z) - psi(x, y - e, z), psi(x, y, z + e) - psi(x, y, z - e)
    if v > 0 then gx, gy, gz = -gx, -gy, -gz end
    local l = sqrt(gx * gx + gy * gy + gz * gz)
    if l == 0 then l = 1 end
    local nr, nu, nw = (gx * r[1] + gy * r[2] + gz * r[3]) / l, (gx * u[1] + gy * u[2] + gz * u[3]) / l, (gx * w[1] + gy * w[2] + gz * w[3]) / l
    if nw < 0 and not cut then nw = -nw end
    local d = max(0, nr * L[1] + nu * L[2] + nw * L[3])
    local s = max(0, 2 * d * nw - L[3])
    local f, g = 0.42 + 0.62 * d, 0.42 * s ^ 24
    return base[1] * f + g, base[2] * f + g, base[3] * f + g
  end
  local px, hit = {}, {}
  local st = 2 * R / N
  for j = 1, N do
    local b = R - (j - 0.5) * st
    px[j], hit[j] = {}, {}
    for i = 1, N do
      local cr, cg, cb = shade(-R + (i - 0.5) * st, b)
      if cr then hit[j][i] = true px[j][i] = { cr, cg, cb, 1 } end
    end
  end
  -- Raender glaetten: vier Teilstrahlen je Randpunkt
  local rows = {}
  local clear = char(255, 255, 255, 0)
  for j = 1, N do
    local b = R - (j - 0.5) * st
    local row = {}
    for i = 1, N do
      local x = hit[j][i]
      local edge = (hit[j][i - 1] ~= x and i > 1) or (hit[j][i + 1] ~= x and i < N) or (j > 1 and hit[j - 1][i] ~= x) or (j < N and hit[j + 1][i] ~= x)
      if edge then
        local s1, s2, s3, m = 0, 0, 0, 0
        for _, d in ipairs { { -0.25, -0.25 }, { 0.25, -0.25 }, { -0.25, 0.25 }, { 0.25, 0.25 } } do
          local cr, cg, cb = shade(-R + (i - 0.5 + d[1]) * st, b + d[2] * st)
          if cr then s1, s2, s3, m = s1 + cr, s2 + cg, s3 + cb, m + 1 end
        end
        row[i] = m == 0 and clear or char(byte(s1 / m), byte(s2 / m), byte(s3 / m), byte(m / 4))
      elseif x then local p = px[j][i] row[i] = char(byte(p[1]), byte(p[2]), byte(p[3]), 255)
      else row[i] = clear end
    end
    rows[j] = table.concat(row)
  end
  PNG.write(file, N, N, rows, { alpha = true })
  return function(p)
    local a = p[1] * r[1] + p[2] * r[2] + p[3] * r[3]
    local b = p[1] * u[1] + p[2] * u[2] + p[3] * u[3]
    local t = p[1] * w[1] + p[2] * w[2] + p[3] * w[3]
    local q = trace(a, b)
    return q and q > t + 1e-3 * R or false
  end
end

function G.cloud(file, orb, R, V, o)
  local N = o.size or 500
  local rng = require("hhgym-cas-num").rng(o.seed or 1)
  local r, u = V.r, V.u
  local top = 0
  local n = 26
  for i = -n, n do for j = -n, n do for k = -n, n do
    local d = orb.psi(R * i / n * 0.9 + 1e-6, R * j / n * 0.9 + 1e-6, R * k / n * 0.9 + 1e-6) ^ 2
    if d > top then top = d end
  end end end
  top = top * 1.15
  -- s-Orbitale: die Spitze am Kern kappen, sonst dauert das Auswuerfeln zu lang
  local img = {}
  local dot = o.dot or 1.6
  local want, have, tries = o.points or 4000, 0, 0
  while have < want and tries < 3e6 do
    tries = tries + 1
    local x, y, z = (2 * rng.uniform() - 1) * R, (2 * rng.uniform() - 1) * R, (2 * rng.uniform() - 1) * R
    if not (o.slab and abs(y) > o.slab) then
      local v = orb.psi(x, y, z)
      if rng.uniform() * top < v * v then
        have = have + 1
        local a, b = (x * r[1] + y * r[2] + z * r[3] + R) / (2 * R) * N, (R - (x * u[1] + y * u[2] + z * u[3])) / (2 * R) * N
        for j = floor(b - dot), floor(b + dot) + 1 do for i = floor(a - dot), floor(a + dot) + 1 do
          if i >= 1 and i <= N and j >= 1 and j <= N then
            local d = sqrt((i - 0.5 - a) ^ 2 + (j - 0.5 - b) ^ 2)
            local cov = max(0, min(1, dot + 0.5 - d))
            local key = j * N + i
            if cov > 0 and (not img[key] or img[key][1] < cov) then img[key] = { cov, v > 0 and 1 or 2 } end
          end
        end end
      end
    end
  end
  local rows, clear = {}, char(255, 255, 255, 0)
  for j = 1, N do
    local row = {}
    for i = 1, N do
      local t = img[j * N + i]
      if t then local c = o.colors[t[2]] row[i] = char(byte(c[1]), byte(c[2]), byte(c[3]), byte(t[1] * 0.75)) else row[i] = clear end
    end
    rows[j] = table.concat(row)
  end
  PNG.write(file, N, N, rows, { alpha = true })
end

-- f(a, b) -> psi (mit Vorzeichen); Helligkeit nach |psi|^2, gestaucht mit gamma
function G.section(file, f, R, o)
  local N = o.size or 300
  local top, val = 0, {}
  for j = 1, N do
    val[j] = {}
    for i = 1, N do
      local v = f(-R + (i - 0.5) * 2 * R / N, R - (j - 0.5) * 2 * R / N)
      val[j][i] = v
      top = max(top, v * v)
    end
  end
  if o.top then top = min(top, o.top) end
  local rows = {}
  for j = 1, N do
    local row = {}
    for i = 1, N do
      local v = val[j][i]
      local t = min(1, v * v / top) ^ (o.gamma or 0.4)
      local c = o.colors[v >= 0 and 1 or 2]
      -- Farbe deckt mit der Dichte, hoechste Dichte dunkler
      local k = t > 0.7 and 1 - 0.45 * (t - 0.7) / 0.3 or 1
      row[i] = char(byte(c[1] * k), byte(c[2] * k), byte(c[3] * k), byte(min(1, t * 1.25)))
    end
    rows[j] = table.concat(row)
  end
  PNG.write(file, N, N, rows, { alpha = true })
end
return G
