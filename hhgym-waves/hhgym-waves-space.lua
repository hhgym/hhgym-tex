-- hhgym-waves-space.lua -- Bibliothek space: Wellen im Raum
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Kugelwelle (sphere), Abstandsgesetz (inverse), Wasserwelle mit Teilchenbahnen (water),
-- Raumwellen und Oberflaechenwellen im Gesteinsblock (block), Strahlen durch die Erde
-- (earth), Laufzeitkurven (traveltimes), Seismogramm (seismogram).
-- Beschreibungen: water (lineare Theorie), seismic (Laufzeiten).
return function(T)
if not T.tank then require("hhgym-waves-tank")(T) end
local K, D, W, R = T.K, T.D, T.W, T.R
local View, E, N = require("hhgym-base-view"), require("hhgym-waves-calc-seismic"), require("hhgym-cas-num")
local warn, num, fmt, quantity, sty, cmd = R.warn, R.num, K.fmt, T.quantity, T.sty, T.cmd
local pi, sin, cos, sqrt, abs, exp = math.pi, math.sin, math.cos, math.sqrt, math.abs, math.exp
local max, min, floor, ceil, huge = math.max, math.min, math.floor, math.ceil, math.huge

for k in pairs(D.set("water;gravity;seismic")) do T.known[k] = true end

------------------------------------------------------------------------
-- 1. Beschreibungen
------------------------------------------------------------------------
-- Wasserwelle kleiner Hoehe: aus Wellenlaenge (oder Frequenz) und Tiefe folgt die Geschwindigkeit
function T.kinds.water(m)
  local g, h, A = quantity(m.gravity, 9.81), quantity(m.depth), quantity(m.amplitude, 0.3)
  if h and h <= 0 then warn("depth muss groesser als 0 sein") h = nil end
  local function omega(k) return sqrt(g * k * (h and (1 - exp(-2 * k * h)) / (1 + exp(-2 * k * h)) or 1)) end
  local lam, f = quantity(m.wavelength), quantity(m.frequency)
  if not f and m.period then f = 1 / quantity(m.period, 1) end
  local k
  if lam then k = 2 * pi / lam
    if f and abs(omega(k) / (2 * pi * f) - 1) > 1e-3 then warn("water: die Frequenz folgt aus Wellenlaenge und Tiefe") end
  elseif f then
    local w = 2 * pi * f
    k = w * w / g
    for _ = 1, 200 do      -- Fixpunkt, gedaempft (konvergiert auch in flachem Wasser)
      local z = omega(k)
      k = k * (w / z)
    end
  else k = 2 * pi / 4 end
  local w = omega(k)
  local phi, dir = math.rad(num(m.phase, 0)), m.direction == "left" and -1 or 1
  local o = W.harmonic({ A = A, k = k, w = w, phi = phi, dir = dir, damp = 0, tdamp = 0 })
  if A * k > 0.45 then warn("water: so steile Wellen brechen (Hoehe hoechstens 1/7 der Wellenlaenge)") end
  -- Halbachsen der Bahn in der Hoehe z (Ruhelage, z <= 0)
  local function axes(z)
    if not h then local e = A * exp(k * z) return e, e end
    local q = 1 - exp(-2 * k * h)
    local a, b = exp(k * z), exp(-k * (z + 2 * h))
    return A * (a + b) / q, A * (a - b) / q
  end
  o.water = { h = h, axes = axes }
  function o.water.move(x, z, t)
    local a, b = axes(z)
    local q = k * x - dir * w * t + phi
    if dir < 0 then q = k * x + w * t + phi end
    return x + a * cos(q), z + b * sin(q)
  end
  local cg = (omega(k * 1.0001) - omega(k * 0.9999)) / (0.0002 * k)
  function o.values(key)
    local q, at = key:match("^orbit (%a+)%s+at%s+(.+)$")
    if q then
      local a, b = axes(-abs(quantity(at, 0)))
      return q == "width" and 2 * a or q == "height" and 2 * b or nil
    end
    if key == "group speed" then return cg end
    if key == "steepness" then return 2 * A * k / (2 * pi) end
    if key == "depth" then return h end
  end
  return o
end

local rad = math.rad
function T.kinds.seismic()
  local o = { kind = "seismic", breaksx = function() return {} end, breakst = function() return {} end, hx = 1, ht = 1 }
  function o.f() return 0 end
  function o.values(key)
    local ph, at = key:match("^(%a+)%s+at%s+(.+)$")
    if ph then
      local a = rad(num(at, 0))
      if ph == "delay" then
        local p, s = E.arrival("P", a), E.arrival("S", a)
        return p and s and s - p
      end
      if not E.phases[ph] then return end
      return (E.arrival(ph, a))
    end
    at = key:match("^distance for%s+(.+)$")
    if at then                  -- Entfernung in Grad aus S-P
      local d = quantity(at, 60)
      return N.brent(function(x)
        local p, s = E.arrival("P", rad(x)), E.arrival("S", rad(x))
        return (s and p and s - p or 1e4) - d end, 1, 98, 1e-6)
    end
  end
  return o
end

------------------------------------------------------------------------
-- 2. Kugelwelle
------------------------------------------------------------------------
local K_sph = D.set("time;radius;view;display;center;cut;axes;contrast;solution;tank colors;bw;source;samples;outline")
function cmd.sphere(q)
  local out = T.out
  local o = T.get(q)
  if not o then return end
  if not (o.k and o.w) then warn("\\waveSphere braucht eine sinusfoermige Welle") return end
  local m, rest = D.split(q.opts, K_sph)
  local lam = 2 * pi / o.k
  local rmax, t = quantity(m.radius, 3 * lam), T.timeof(o, m.time)
  local az, el = View.angles(m.view, 35, 25)
  local P = View.new({ az = az, el = el })
  local C = T.tank.colors(m)
  local show = m.display or "snapshot"
  local ph = o.phi or 0
  local function wavecolor(r, shade)
    local a, b, c
    if show == "intensity" then
      local u = min(1, (0.35 * lam * num(m.contrast, 1) / max(r, 1e-9)) ^ 2) ^ 0.5
      a, b, c = C[4][1] + u * (C[5][1] - C[4][1]), C[4][2] + u * (C[5][2] - C[4][2]), C[4][3] + u * (C[5][3] - C[4][3])
    elseif show == "fronts" then a, b, c = 1, 1, 1
    else
      -- Amplitude ~ 1/r, ab einer Wellenlaenge abgeschwaecht dargestellt (~ r^-1/2)
      local u = sin(o.k * r - o.w * t + ph) * min(1, num(m.contrast, 1) * sqrt(0.6 * lam / max(r, 1e-9)))
      local e = u < 0 and C[1] or C[3]
      u = abs(u)
      a, b, c = C[2][1] + u * (e[1] - C[2][1]), C[2][2] + u * (e[2] - C[2][2]), C[2][3] + u * (e[3] - C[2][3])
    end
    return ("%s,%s,%s"):format(fmt(max(0, a * shade), 3), fmt(max(0, b * shade), 3), fmt(max(0, c * shade), 3))
  end
  out:open("shift={" .. out:co(R.point(m.center) or { 0, 0 }) .. "},wave square units")
  local cut = K.bool(m.cut, true)
  -- Kugel, davor ein ausgeschnittenes Achtel mit den drei Schnittflaechen
  out:track(-rmax, -rmax) out:track(rmax, rmax)
  local kinds = K.bool(m.outline, true) and sty("wave ball", rest) or "wave ball,draw=none"
  out:emit(("\\path[%s] (0,0) circle[radius=%s];"):format(kinds, fmt(rmax)))
  if cut then
    local v = P.v
    local s = { v[1] >= 0 and 1 or -1, v[2] >= 0 and 1 or -1, v[3] >= 0 and 1 or -1 }
    local e = {}
    for i = 1, 3 do local p = { 0, 0, 0 } p[i] = s[i] local x, y = P.proj(p) e[i] = { x, y } end
    local kp = 0.5522847498
    local function quarter(a, b, r, closed)
      local function pt(u, w) return out:xy(r * (u * a[1] + w * b[1]), r * (u * a[2] + w * b[2])) end
      local c = out.p .. "C" .. pt(1, kp) .. pt(kp, 1) .. pt(0, 1)
      if closed then return out.p .. "M" .. pt(0, 0) .. out.p .. "L" .. pt(1, 0) .. c .. out.p .. "Z" end
      return out.p .. "M" .. pt(1, 0) .. c
    end
    local n = max(8, min(400, floor(num(m.samples, 22) * rmax / lam)))
    for i, f in ipairs({ { 1, 2, 1 }, { 2, 3, 0.86 }, { 1, 3, 0.93 } }) do
      local a, b = e[f[1]], e[f[2]]
      if show == "fronts" then n = 1 end
      for j = n, 1, -1 do
        out:emit("\\definecolor{wvquad}{rgb}{" .. wavecolor((j - 0.5) * rmax / n, f[3]) .. "}")
        out:path("fill=wvquad", quarter(a, b, rmax * j / n, true))
      end
      if show == "fronts" then
        for _, r in ipairs(W.crests(o.k, ph, o.w * t, rmax, false)) do
          if r > 1e-6 then out:path("wave front", quarter(a, b, r)) end
        end
      end
      out:path("wave ball edge", quarter(a, b, rmax, true))
    end
    if m.axes then
      for i, l in ipairs({ "x", "y", "z" }) do
        out:line("wave sphere axis", { rmax * e[i][1], rmax * e[i][2] }, { 1.25 * rmax * e[i][1], 1.25 * rmax * e[i][2] })
        out:node("wave label", { 1.36 * rmax * e[i][1], 1.36 * rmax * e[i][2] }, "$" .. l .. "$")
      end
    end
  end
  if K.bool(m.source, cut) then out:node("wave dot,wave source", { 0, 0 }) end
  out:close()
end

-- Abstandsgesetz: gleiche Leistung durch 1, 4, 9 Felder
local K_inv = D.set("n;size;spacing;view;center;labels;solution")
function cmd.inverse(q)
  local out = T.out
  local m, rest = D.split(q.opts, K_inv)
  local n, s, d = max(1, min(6, floor(num(m.n, 3)))), num(m.size, 0.9), num(m.spacing, 2.2)
  local az, el = View.angles(m.view, -65, 15)
  local P = View.new({ az = az, el = el })
  local function pt(x, y, z) local a, b = P.proj({ x, y, z }) return { a, b } end
  out:open("shift={" .. out:co(R.point(m.center) or { 0, 0 }) .. "},x=1cm,y=1cm")
  local far = P.v[1] < 0       -- Reihenfolge von hinten nach vorn
  local seq = {}
  for i = 1, n do seq[i] = far and i or n + 1 - i end
  if far then local r = {} for i = n, 1, -1 do r[#r + 1] = i end seq = r else for i = 1, n do seq[i] = i end end
  local corner = { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }
  local function rays(i)       -- Kantenstrahlen zwischen Flaeche i-1 und i
    for _, c in ipairs(corner) do
      out:line("wave ray line", pt((i - 1) * d, (i - 1) * s / 2 * c[1], (i - 1) * s / 2 * c[2]), pt(i * d, i * s / 2 * c[1], i * s / 2 * c[2]))
    end
  end
  for _, i in ipairs(seq) do
    if not far then rays(i) end
    local h = i * s / 2
    local L = {}
    for j, c in ipairs(corner) do L[j] = pt(i * d, h * c[1], h * c[2]) end
    out:poly(sty("wave area", rest), L, true)
    for j = 1, i - 1 do
      out:line("wave area line", pt(i * d, -h + j * s, -h), pt(i * d, -h + j * s, h))
      out:line("wave area line", pt(i * d, -h, -h + j * s), pt(i * d, h, -h + j * s))
    end
    if far then rays(i) end
    if K.bool(m.labels, true) then
      local b = pt(i * d, 0, -h)
      local z = i == 1 and "" or fmt(i)
      out:node("wave label,below", { b[1], b[2] - 0.12 }, "$" .. z .. "r$: $" .. (i == 1 and "I" or "\\tfrac{I}{" .. i * i .. "}") .. "$")
    end
  end
  out:node("wave dot,wave source", { 0, 0 })
  out:close()
end

------------------------------------------------------------------------
-- 3. Wasserwelle
------------------------------------------------------------------------
local K_wat = D.set(T.common .. "columns;rows;depth;orbits;particles;arrows;surface;bottom;axes;rest;layers")
function cmd.water(q)
  local out = T.out
  local o = T.get(q)
  if not o then return end
  if not o.water then warn("\\waveWater braucht eine Beschreibung mit water") return end
  local m, rest = D.split(q.opts, K_wat)
  m.versus = "space"
  local V = T.viewof(q, m, o)
  local a, b, t = V.a, V.b, V.t
  local w = o.water
  local H = m.depth and quantity(m.depth, 1) or w.h or 0.55 * 2 * pi / o.k
  local on = function(k, d) return K.bool(m[k], d) end
  -- Oberflaeche aus den Bahnen der obersten Teilchen (an den Raendern beschnitten)
  local L, n = {}, max(40, ceil((b - a) * o.k / (2 * pi) * 48))
  local e = 1.2 * (w.axes(0))
  out:emit("\\begin{scope}")
  out:emit(("\\clip (%s,%s) rectangle (%s,%s);"):format(fmt(a, 5), fmt(-H, 5), fmt(b, 5), fmt(3 * (o.A or 1), 5)))
  for i = 0, n do L[#L + 1] = { w.move(a - e + (b - a + 2 * e) * i / n, 0, t) } end
  local bb = { table.unpack(out.bb) }
  local z = { table.unpack(L) }
  z[#z + 1], z[#z + 2] = { b + e, -H }, { a - e, -H }
  out:poly("wave water", z, true)
  if on("layers", false) then
    for j = 1, 5 do
      local M = {}
      for i = 0, n do M[i + 1] = { w.move(a - e + (b - a + 2 * e) * i / n, -H * j / 6, t) } end
      out:poly("wave water layer", M)
    end
  end
  if on("surface", true) then out:poly(sty("wave line", rest), L) end
  out:emit("\\end{scope}")
  out.bb = bb
  out:track(a, -H) out:track(b, o.A)
  local nc, nr = max(1, floor(num(m.columns, 5))), max(1, floor(num(m.rows, 4)))
  for i = 1, nc do
    local x = a + (b - a) * (i - 0.5) / nc
    for j = 0, nr - 1 do
      local y = -H * j / (nr - (w.h and H >= w.h - 1e-9 and 1 or 0))
      if nr == 1 then y = 0 end
      local ra, rb = w.axes(y)
      if on("orbits", true) and ra > 0.01 then
        out:emit(("\\draw[wave orbit] (%s,%s) ellipse[x radius=%s,y radius=%s];"):format(fmt(x, 5), fmt(y, 5), fmt(ra, 5), fmt(rb, 5)))
      end
      if on("rest", false) then out:node("wave dot,wave rest", { x, y }) end
      if on("particles", true) then
        local px, py = w.move(x, y, t)
        if m.arrows then
          local h = 1e-4 / o.w
          local x2, y2 = w.move(x, y, t + h)
          out:line("wave velocity", { px, py }, { px + (x2 - px) / 1e-4, py + (y2 - py) / 1e-4 })
        end
        out:node("wave dot,wave particle", { px, py })
      end
    end
  end
  if on("bottom", w.h ~= nil and H >= w.h - 1e-9) then
    out:emit(("\\path[wave wall] (%s,%s) rectangle ([yshift=-2.5mm]%s,%s);"):format(fmt(a, 5), fmt(-H, 5), fmt(b, 5), fmt(-H, 5)))
    out:line("wave wall line", { a, -H }, { b, -H })
  end
end

------------------------------------------------------------------------
-- 4. Gesteinsblock
------------------------------------------------------------------------
local K_blk = D.set("size;grid;view;wavelength;amplitude;time;center;arrows;labels;solution;rest;label")
local names = { P = true, S = true, SV = true, SH = true, Love = true, Rayleigh = true }
function cmd.block(q)
  local out = T.out
  local m, rest = D.split(q.opts, K_blk)
  local kind = K.trim(q.args[1])
  if not names[kind] then warn("\\waveBlock: P, S, SH, Rayleigh oder Love erwartet") return end
  if kind == "SV" then kind = "S" end
  local sz = R.list(m.size)
  local sx, sy, sh = sz[1] or 7, sz[2] or 1.8, sz[3] or 1.8
  local h = num(m.grid, 0.2)
  local nx, ny, nz = max(2, floor(sx / h + 0.5)), max(1, floor(sy / h + 0.5)), max(1, floor(sh / h + 0.5))
  local lam, A = num(m.wavelength, 3), num(m.amplitude, 0.18)
  local k = 2 * pi / lam
  local t = m.time and tostring(m.time):match("^(.-)%s*T$")
  t = t and (K.eval(t == "" and "1" or t) or 0) or num(m.time, 0)
  -- Verschiebung (x laengs, y quer, z nach oben, Oberflaeche z = 0)
  local function u(x, y, z)
    local p = k * x - 2 * pi * t
    if kind == "P" then return A * sin(p), 0, 0 end
    if kind == "S" then return 0, 0, A * sin(p) end
    if kind == "SH" then return 0, A * sin(p), 0 end
    if kind == "Love" then return 0, A * exp(k * z / 1.6) * sin(p), 0 end
    -- Rayleigh, Poissonzahl 1/4; Hoehe an der Oberflaeche A
    local a, b = exp(0.8475 * k * z), exp(0.3933 * k * z)
    return -A / 0.6204 * (a - 0.5773 * b) * sin(p), 0, -A / 0.6204 * (-0.8475 * a + 1.4679 * b) * cos(p)
  end
  local az, el = View.angles(m.view, -65, 25)
  local P = View.new({ az = az, el = el })
  local function at(x, y, z)
    local a, b, c = u(x, y, z)
    local X, Y = P.proj({ x + a, y + b, z + c })
    return { X, Y }
  end
  out:open("shift={" .. out:co(R.point(m.center) or { 0, 0 }) .. "},x=1cm,y=1cm")
  local v = P.v
  local x0, y0 = v[1] >= 0 and sx or 0, v[2] >= 0 and sy or 0
  local Q = {}
  local function face(style, n1, n2, f, g)
    for i = 0, n1 - 1 do for j = 0, n2 - 1 do
      local c = { g(i + 0.5, j + 0.5) }
      Q[#Q + 1] = { P.depth(c), style, at(f(i, j)), at(f(i + 1, j)), at(f(i + 1, j + 1)), at(f(i, j + 1)), #Q }
    end end
  end
  local dx, dy, dz = sx / nx, sy / ny, sh / nz
  local top = v[3] >= 0 and 0 or -sh
  local function F(i, j) return i * dx, j * dy, top end
  face("wave block top", nx, ny, F, F)
  local function G(i, j) return i * dx, y0, -j * dz end
  face("wave block front", nx, nz, G, G)
  local function H(i, j) return x0, i * dy, -j * dz end
  face("wave block side", ny, nz, H, H)
  table.sort(Q, function(a, b) if abs(a[1] - b[1]) > 1e-9 then return a[1] < b[1] end return a[7] < b[7] end)
  for _, c in ipairs(Q) do out:poly(sty("wave block," .. c[2], rest), { c[3], c[4], c[5], c[6] }, true) end
  if K.bool(m.arrows, true) then
    -- unter dem Block: Ausbreitung; am Block: Schwingungsrichtung
    local ly = v[2] >= 0 and sy + 0.55 or -0.55
    local a, b = { P.proj({ sx / 2 - 1, ly, -sh }) }, { P.proj({ sx / 2 + 1, ly, -sh }) }
    out:line("wave direction", a, b)
    local e = kind == "P" and { 1, 0, 0 } or kind == "S" and { 0, 0, 1 } or (kind == "SH" or kind == "Love") and { 0, 1, 0 }
    local c = { v[1] >= 0 and -0.6 or sx + 0.6, sy / 2, -sh / 2 }
    if e then
      local f = { P.proj({ c[1] - 0.45 * e[1], c[2] - 0.45 * e[2], c[3] - 0.45 * e[3] }) }
      local g = { P.proj({ c[1] + 0.45 * e[1], c[2] + 0.45 * e[2], c[3] + 0.45 * e[3] }) }
      out:line("wave block motion", f, g)
    else
      -- Rayleigh: Ellipse gegen die Rollrichtung
      local L = {}
      for i = 0, 40 do
        local s = 2 * pi * i / 44
        L[i + 1] = { P.proj({ c[1] - 0.29 * sin(-s), c[2], c[3] - 0.42 * cos(-s) }) }
      end
      out:poly("wave block motion,-{Stealth[length=5pt]}", L)
    end
  end
  if m.label then
    local a, b = P.proj({ sx / 2, sy / 2, 0 })
    local _, y = P.proj({ sx / 2, v[2] >= 0 and 0 or sy, 0 })
    out:node("wave label,above", { a, y + A + 0.05 }, m.label)
  end
  out:close()
end

------------------------------------------------------------------------
-- 5. Strahlen durch die Erde, Laufzeiten, Seismogramm
------------------------------------------------------------------------
local function phaselist(v, default)
  local L = {}
  for _, p in ipairs(K.splittop(K.stripbraces(v and v ~= true and v or default))) do
    p = K.trim(p)
    if E.phases[p] then L[#L + 1] = p else warn("Phase '" .. p .. "' unbekannt (P, S, PcP, ScS, PKP, PKIKP, SKS)") end
  end
  return L
end
local function style(p) return "wave seismic " .. (p:match("^S") and (p == "S" and "S" or "SK") or (p == "P" and "P" or p == "PKIKP" and "PI" or "PK")) end
local function extent(p)
  local lo, hi = huge, 0
  for _, e in ipairs(E.table(p)) do lo, hi = min(lo, e[2]), max(hi, e[2]) end
  return math.deg(lo), math.deg(hi)
end
local K_ear = D.set("radius;phases;step;source;both;shadow;labels;scale;center;distances;solution;lang;stations;layers")
function cmd.earth(q)
  local out = T.out
  local m, rest = D.split(q.opts, K_ear)
  local en = m.lang == "en"
  local r0 = num(m.radius, 3)
  local z = r0 / E.R
  local a0 = num(m.source, 90)
  local L = phaselist(m.phases, "P,PKP,PKIKP")
  local both = K.bool(m.both, true)
  out:open("shift={" .. out:co(R.point(m.center) or { 0, 0 }) .. "},x=1cm,y=1cm")
  local function pt(r, d) local a = rad(a0) - d return { z * r * cos(a), z * r * sin(a) } end
  out:emit(("\\path[wave earth mantle] (0,0) circle[radius=%s];"):format(fmt(r0)))
  out:emit(("\\path[wave earth core] (0,0) circle[radius=%s];"):format(fmt(z * E.cmb)))
  out:emit(("\\path[wave earth inner core] (0,0) circle[radius=%s];"):format(fmt(z * E.icb)))
  out:track(-r0, -r0) out:track(r0, r0)
  local step = num(m.step, 10)
  for _, p in ipairs(L) do
    local lo, hi = extent(p)
    local want = m.distances and R.list(m.distances)
    if not want then
      want = {}
      for d = ceil(max(lo, step) / step - 1e-9) * step, min(hi, 179.9), step do want[#want + 1] = d end
      if (p == "P" or p == "S") and hi - (want[#want] or 0) > 0.3 * step then want[#want + 1] = hi - 0.2 end
    end
    for _, d in ipairs(want) do
      local _, pp = E.arrival(p, rad(d))
      if pp then
        local _, _, path = E.ray(p, pp, true)
        if path then
          -- jeden Schalenrand braucht das Bild nicht
          local keep = {}
          for i, e in ipairs(path) do
            local near = #path / 2
            if i == 1 or i == #path or i % 6 == 0 or abs(e[1] - E.cmb) < 8 or abs(e[1] - E.icb) < 8 or abs(i - near) < 4 then keep[#keep + 1] = e end
          end
          for s = 1, both and 2 or 1 do
            local P = {}
            for i, e in ipairs(keep) do P[i] = pt(e[1], s == 1 and e[2] or -e[2]) end
            out:poly(sty(style(p), rest), P)
          end
        end
      end
    end
  end
  out:emit(("\\path[draw,wave earth edge] (0,0) circle[radius=%s];"):format(fmt(r0)))
  if m.shadow then
    -- ohne unmittelbare P-Wellen: zwischen der Streifwelle am Kern und PKP
    local _, a = extent("P")
    local b = extent("PKP")
    for s = 1, both and 2 or 1 do
      local c, d = a0 - (s == 1 and a or -a), a0 - (s == 1 and b or -b)
      out:emit(("\\draw[wave earth shadow] (%s:%s) arc[start angle=%s,end angle=%s,radius=%s];"):format(fmt(c), fmt(r0 + 0.12), fmt(c),
        fmt(d), fmt(r0 + 0.12)))
      local h = rad((c + d) / 2)
      if K.bool(m.labels, true) then
        out:node("wave label,anchor=" .. (abs(cos(h)) < 0.35 and (sin(h) > 0 and "south" or "north") or cos(h) > 0 and "west" or "east"), { (r0 + 0.2) * cos(h), (r0 + 0.2) * sin(h) }, en and "shadow zone" or "Schattenzone")
        for _, e in ipairs({ { c, a }, { d, b } }) do
          out:node("wave tick label,anchor=" .. fmt((e[1] + 180) % 360), { (r0 + 0.2) * cos(rad(e[1])), (r0 + 0.2) * sin(rad(e[1])) },
            "$" .. fmt(e[2], 0) .. "^\\circ$")
        end
      end
    end
  end
  if m.layers then
    local tx = en and { "mantle", "outer core", "inner core" } or { "Mantel", "äußerer Kern", "innerer Kern" }
    for i, r in ipairs({ (E.R + E.cmb) / 2, (E.cmb + E.icb) / 2, 0 }) do
      out:node("wave earth label", { 0, -z * r }, tx[i])
    end
  end
  for i, d in ipairs(R.list(m.stations)) do
    local p = pt(E.R, rad(d))
    out:emit(("\\node[wave station,rotate=%s] at (%s,%s) {};"):format(fmt(a0 - d - 90), fmt(p[1]), fmt(p[2])))
    out:coordinate("station-" .. i, p)
  end
  local p = pt(E.R, 0)
  out:node("wave earthquake", p)
  out:coordinate("focus", p)
  out:close()
end

-- Laufzeit (Minuten) ueber der Entfernung (Grad)
local K_tt = D.set(T.common .. "phases;labels;delay;lang")
function cmd.traveltimes(q)
  local out = T.out
  local m, rest = D.split(q.opts, K_tt)
  local xa, xb = q.a or 0, q.b or 180
  if m.domain then xa, xb = R.range(m.domain) end
  for _, p in ipairs(phaselist(m.phases, "P,S,PKP,PKIKP")) do
    local L, last = {}, nil
    local n = 240
    for i = 0, n do
      local d = xa + (xb - xa) * i / n
      local t = d > 0 and E.arrival(p, rad(d)) or d == 0 and (p == "P" or p == "S") and 0
      if t then L[#L + 1] = { d, t / 60 }; last = L[#L]
      elseif #L > 1 then out:poly(sty(style(p), rest), L) L = {} end
    end
    if #L > 1 then out:poly(sty(style(p), rest), L) end
    if last and K.bool(m.labels, true) then out:node((p == "PKIKP" and "wave label,below" or "wave label,above") .. ",text=black", { last[1], last[2] }, p) end
  end
  if m.delay then
    for _, d in ipairs(R.list(m.delay)) do
      local a, b = E.arrival("P", rad(d)), E.arrival("S", rad(d))
      if a and b then
        out:line("wave measure", { d, a / 60 }, { d, b / 60 })
        out:node("wave measure label,right", { d, (a + b) / 120 }, "$\\wvnum{" .. fmt((b - a) / 60, 1) .. "}\\,\\mathrm{min}$")
      end
    end
  end
end

-- schematisches Seismogramm: Einsaetze berechnet, Formen erfunden
local K_seis = D.set(T.common .. "distance;seed;noise;labels;shift;scale;surface")
function cmd.seismogram(q)
  local out = T.out
  local m, rest = D.split(q.opts, K_seis)
  local d = quantity(q.args[1], 60)
  local a, b = q.a or 0, q.b or 40
  if m.domain then a, b = R.range(m.domain) end
  local tp, ts = E.arrival("P", rad(d)), E.arrival("S", rad(d))
  local tk = not tp and (E.arrival("PKP", rad(d)) or E.arrival("PKIKP", rad(d)))
  local tl = d * 111.19 / 4.0 -- Love- und Rayleigh-Wellen, rund 4,0 bis 3,3 km/s
  local te = d * 111.19 / 3.3
  local z = N.rng(num(m.seed, 1)).uniform
  local comp = {}
  local function burst(t0, amp, per, len)
    for _ = 1, 4 do
      comp[#comp + 1] = { t0, amp * (0.4 + 0.4 * z()), 2 * pi / (per * (0.75 + 0.5 * z())), len * (0.6 + 0.8 * z()), 2 * pi * z() }
    end
  end
  if tp or tk then burst(tp or tk, tp and 0.2 or 0.12, 14, 70) end
  if ts then burst(ts, 0.38, 24, 110) end
  local noise = num(m.noise, 0.02)
  local ns = {}
  for i = 1, 6 do ns[i] = { noise * (0.3 + 0.5 * z()), 2 * pi / (6 + 12 * z()), 2 * pi * z() } end
  local surf = K.bool(m.surface, true)
  local ph = 2 * pi * z()
  local function f(t)
    local y = 0
    for _, c in ipairs(ns) do y = y + c[1] * sin(c[2] * t + c[3]) end
    for _, c in ipairs(comp) do
      local u = t - c[1]
      if u > 0 then y = y + c[2] * min(1, u / 5) * exp(-u / c[4]) * sin(c[3] * u + c[5]) end
    end
    if surf and t > tl then
      -- lange Wellen zuerst: Periode sinkt von rund 60 auf 20 s
      local u = t - tl
      local s = (te - tl) * 1.1 + 60
      local g = (u / s) ^ 0.8 * exp(1 - (u / s) ^ 1.2) * 0.8
      y = y + g * sin(ph + 2 * pi * (u / 60 + u * u / (s * 180)))
    end
    return y
  end
  local sc, sh = quantity(m.scale, 1), quantity(m.shift, 0)
  local n = min(6000, ceil((b - a) * 60 / 2.5))
  local L = {}
  for i = 0, n do local t = a + (b - a) * i / n L[i + 1] = { t, sh + sc * f(t * 60) } end
  out:poly(sty("wave seismogram", rest), L)
  if K.bool(m.labels, true) then
    for _, e in ipairs({ { tp, "P" }, { tk or nil, "PKP" }, { ts, "S" }, { surf and tl, "L" } }) do
      if e[1] and e[1] / 60 < b then
        out:line("wave arrival", { e[1] / 60, sh - 0.75 * sc }, { e[1] / 60, sh + 0.75 * sc })
        out:node("wave label,above", { e[1] / 60, sh + 0.75 * sc }, e[2])
      end
    end
  end
end
end
