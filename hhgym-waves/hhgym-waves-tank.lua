-- hhgym-waves-tank.lua -- Bibliothek tank: Wellenwanne (Wellen in der Ebene)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Beschreibungen (T.kinds): sources, plane, slits/openings, incidence (Brechung), moving,
--   basin (Becken mit Hindernissen und Tiefen, Differenzenverfahren aus hhgym-base-basin.lua).
-- Ein Wellenfeld o hat zusaetzlich zu den Eintraegen einer Welle
--   o.field(x,y,t)  Auslenkung;  o.U(x,y) -> re, im (ohne Zeitfaktor; nil bei bewegter Quelle)
--   o.src           Quellen {x, y, A, phi, decay};  o.box  Vorgabe fuer den Ausschnitt
-- Fuer die Befehle des Kerns ist o die Welle entlang der x-Achse (y = 0).
return function(T)
local K, D, W, R, N = T.K, T.D, T.W, T.R, require("hhgym-base-num")
local warn, num, fmt, quantity = R.warn, R.num, K.fmt, T.quantity
local pi, sin, cos, sqrt, abs, atan = math.pi, math.sin, math.cos, math.sqrt, math.abs, math.atan
local max, min, floor, ceil, huge = math.max, math.min, math.floor, math.ceil, math.huge
local sty, timeof = T.sty, T.timeof

for key in pairs(D.set("sources;spacing;phases;amplitudes;decay;plane;slits;slit width;openings;incidence;" ..
  "second speed;second wavelength;reflected;moving;position;" ..
  "basin;obstacles;walls;points")) do T.known[key] = true end

------------------------------------------------------------------------
-- 1. Wellenfelder
------------------------------------------------------------------------
-- Wellenlaenge, Frequenz, Geschwindigkeit (Vorgabe: Wellenlaenge 1, Geschwindigkeit 1)
local function basics(m)
  local lam, f, c = quantity(m.wavelength), quantity(m.frequency), quantity(m.speed)
  if not f and m.period then f = 1 / quantity(m.period, 1) end
  if lam and f and c and abs(lam * f - c) > 1e-6 * abs(c) then
    warn("wavelength, frequency und speed passen nicht zusammen; speed wird neu berechnet")
  end
  if not (lam and f) then
    c = c or 1
    lam = lam or f and c / f or 1
    f = f or c / lam
  end
  return lam, f, lam * f, quantity(m.amplitude, 1), math.rad(num(m.phase, 0))
end
local function base(m, kind)
  local lam, f, c, A, phi = basics(m)
  return { kind = "field", fieldkind = kind, lam = lam, c = c, k = 2 * pi / lam, w = 2 * pi * f, A = A, phi = phi,
    dir = 1, hx = lam / 12, ht = 1 / f / 12, breaksx = function() return {} end,
    breakst = function() return {} end, box = { -4 * lam, 4 * lam, -3 * lam, 3 * lam } }
end
local function finish(o)
  if o.U then
    function o.field(x, y, t)
      local re, im = o.U(x, y)
      return W.at(re, im, o.w * t)
    end
    function o.psi(x, t)
      local re, im = o.U(x, 0)
      local c, s = cos(o.w * t), sin(o.w * t)
      return re * c + im * s, im * c - re * s
    end
  end
  function o.f(x, t) return o.field(x, 0, t) end
  return o
end
-- "(x,y)" aus einer Wertangabe
local function pointof(s) return s and R.point(s:match("%b()"), quantity) end

local function pathdiff(o, p)
  local a, b = o.src[1], o.src[2]
  return abs(sqrt((p[1] - a.x) ^ 2 + (p[2] - a.y) ^ 2) - sqrt((p[1] - b.x) ^ 2 + (p[2] - b.y) ^ 2))
end
-- Werte, die alle Felder kennen; own(key) ergaenzt
local function setvalues(o, own)
  function o.values(key)
    local q, at = key:match("^(.-)%s+at%s+(.+)$")
    if q then
      local p = pointof(at)
      if not p or not p[2] then return own and own(key) end
      if q == "displacement" then
        local t = K.splittop(at:match("^%((.*)%)$") or "")[3]
        return o.field(p[1], p[2], timeof(o, t))
      end
      if o.U and (q == "amplitude" or q == "intensity") then
        local a, b = o.U(p[1], p[2])
        a = a * a + b * b
        return q == "intensity" and a or sqrt(a)
      end
      if q == "path difference" and o.src and #o.src > 1 then return pathdiff(o, p) end
      return own and own(q, p)
    end
    local kind, n = key:match("^(m[axin]+imum)%s+(%d+)$")   -- Richtung im Fernfeld (Grad)
    if kind and o.spacing then
      local s = (kind == "maximum" and tonumber(n) or tonumber(n) - 0.5) * o.lam / o.spacing
      return s <= 1 and math.deg(math.asin(s)) or nil
    end
    if key == "nodal lines" and o.src and #o.src == 2 then
      local c = 0
      for _, h in ipairs(W.hyperbolas(o.src[1], o.src[2], o.k)) do if h.kind == "min" then c = c + 1 end end
      return c
    end
    return own and own(key)
  end
end

local function sources(m)
  local o = base(m, "sources")
  local n, L = nil, {}
  local s = quantity(m.spacing, 2 * o.lam)
  if type(m.sources) == "string" and m.sources:find("%(") then L = R.points(m.sources, quantity)
  else
    n = max(1, floor(num(m.sources, 1) + 0.5))
    local c = pointof(m.position) or { 0, 0 }
    for i = 1, n do L[i] = { c[1], c[2] + ((n + 1) / 2 - i) * s } end
  end
  local ph, am = R.list(m.phases), R.list(m.amplitudes, quantity)
  o.src = {}
  local reach = 0
  for i, p in ipairs(L) do
    o.src[i] = { x = p[1], y = p[2], A = am[i] or o.A, phi = o.phi + math.rad(ph[i] or 0), decay = num(m.decay, 0) }
    reach = max(reach, abs(p[2]))
  end
  if #L == 2 then s = sqrt((L[1][1] - L[2][1]) ^ 2 + (L[1][2] - L[2][2]) ^ 2) end
  if n and n > 1 or #L == 2 then o.spacing = s end
  o.box[3], o.box[4] = min(o.box[3], -reach - o.lam), max(o.box[4], reach + o.lam)
  o.U = W.field(o.src, o.k, quantity(m.damping, 0))
  if m.start then            -- Wellen, die sich seit t = 0 ausbreiten
    o.started = true
    function o.field(x, y, t)
      local re, im = 0, 0
      for _, q in ipairs(o.src) do
        if sqrt((x - q.x) ^ 2 + (y - q.y) ^ 2) <= o.c * t then
          local a, b = W.field({ q }, o.k, quantity(m.damping, 0))(x, y)
          re, im = re + a, im + b
        end
      end
      return W.at(re, im, o.w * t)
    end
    local U, g = o.U, o.field
    o.U = nil
    finish(o)
    o.U, o.field = U, g
  else finish(o) end
  setvalues(o)
  return o
end
T.kinds.sources = sources

function T.kinds.plane(m)
  local o = base(m, "plane")
  local am, ph = R.list(m.amplitudes, quantity), R.list(m.phases)
  o.planes = {}
  for i, a in ipairs(R.list(m.plane == true and "0" or m.plane)) do
    o.planes[i] = { dir = math.rad(a), A = am[i] or o.A, phi = o.phi + math.rad(ph[i] or 0) }
  end
  o.U = W.field(o.planes, o.k, quantity(m.damping, 0))
  setvalues(o)
  return finish(o)
end

local function slits(m)
  local o = base(m, "slits")
  local L, lam = {}, o.lam
  if m.openings then
    for _, q in ipairs(K.splittop(K.stripbraces(m.openings))) do
      local a, b = R.range(q, quantity)
      if a then L[#L + 1] = { min(a, b), max(a, b) } else warn("openings: Bereich wie -1:1 erwartet") end
    end
    table.sort(L, function(a, b) return a[1] > b[1] end)
  else
    local n = max(1, floor(num(m.slits, 1) + 0.5))
    local s, b = quantity(m.spacing, 3 * lam), quantity(m["slit width"], n == 1 and 2 * lam or 0.5 * lam)
    if n > 1 and b >= s then warn("slit width ist nicht kleiner als spacing"); b = 0.9 * s end
    for i = 1, n do
      local y = ((n + 1) / 2 - i) * s
      L[i] = { y - b / 2, y + b / 2 }
    end
    if n > 1 then o.spacing = s end
    o.slitwidth = b
  end
  if #L == 0 then L[1] = { -lam, lam } end
  if #L == 2 then o.spacing = (L[1][1] + L[1][2] - L[2][1] - L[2][2]) / 2 end
  o.openings, o.alpha = L, math.rad(num(m.incidence, 0))
  o.src, o.wall = {}, true
  local reach = 0
  for i, q in ipairs(L) do
    local y = (q[1] + q[2]) / 2
    o.src[i] = { x = 0, y = y, A = o.A, phi = o.phi + o.k * sin(o.alpha) * y }
    if abs(q[2]) < 50 * lam and abs(q[1]) < 50 * lam then reach = max(reach, abs(q[1]), abs(q[2])) end
  end
  o.box = { -2 * lam, 6 * lam, min(-3 * lam, -reach - lam), max(3 * lam, reach + lam) }
  o.behind = W.apertures({ openings = L, k = o.k, A = o.A, phi = o.phi, alpha = o.alpha })
  o.U, o.reflected = o.behind, m.reflected and K.bool(m.reflected, true)
  if o.reflected then
    -- schallharte Wand: einlaufende und gespiegelte Welle, vermindert um das gespiegelte
    -- Beugungsfeld; so sind Hoehe und Stroemung in den Oeffnungen stetig
    function o.before(x, y, re, im)
      local kx, p = o.k * cos(o.alpha) * x, o.k * sin(o.alpha) * y + o.phi
      return 2 * o.A * cos(kx) * cos(p) - re, 2 * o.A * cos(kx) * sin(p) - im
    end
    function o.U(x, y)
      if x >= 0 then return o.behind(x, y) end
      return o.before(x, y, o.behind(-x, y))
    end
  end
  setvalues(o, function(key)
    local n = key:match("^slit minimum (%d+)$")
    if n then
      local s = tonumber(n) * lam / (L[1][2] - L[1][1])
      return s <= 1 and math.deg(math.asin(s)) or nil
    end
  end)
  return finish(o)
end
T.kinds.slits, T.kinds.openings = slits, slits

function T.kinds.incidence(m)
  if m.slits or m.openings then return slits(m) end
  local o = base(m, "interface")
  local c2 = quantity(m["second speed"])
  if not c2 and m["second wavelength"] then c2 = quantity(m["second wavelength"], o.lam) * o.c / o.lam end
  c2 = c2 or 0.6 * o.c
  o.alpha, o.c2 = math.rad(num(m.incidence, 0)), c2
  local U, I = W.interface({ k = o.k, c1 = o.c, c2 = c2, alpha = o.alpha, A = o.A, phi = o.phi,
    reflected = m.reflected and K.bool(m.reflected, true) })
  o.U, o.info, o.reflected = U, I, m.reflected and K.bool(m.reflected, true)
  o.beta, o.lam2 = I.beta, o.lam * c2 / o.c
  setvalues(o, function(key)
    if key == "refraction angle" then return o.beta and math.deg(o.beta) end
    if key == "incidence" then return math.deg(o.alpha) end
    if key == "critical angle" then return I.critical and math.deg(I.critical) end
    if key == "second wavelength" then return o.lam2 end
    if key == "second speed" then return c2 end
    if key == "reflection factor" then return I.r end
    if key == "transmission factor" then return I.t end
  end)
  return finish(o)
end

-- Hindernisse "rect (x1,y1)(x2,y2), circle (x,y) r, polygon (..)(..)(..), line (..)(..) breite"
local function obstacles(v, lam)
  local L = {}
  local thin = 0.1 * lam            -- duenner loest das Raster nicht auf
  for name, a in K.stripbraces(tostring(v)):gmatch("(%a+)([^%a]+)") do
    local P = R.points(a, quantity)
    local r = K.eval((a:gsub("%b()", ""):gsub("[,%s]+$", "")))
    if name == "rect" and #P >= 2 then
      local p, q = P[1], P[2]
      local u, w = { min(p[1], q[1]), min(p[2], q[2]) }, { max(p[1], q[1]), max(p[2], q[2]) }
      for i = 1, 2 do local d = (thin - w[i] + u[i]) / 2 if d > 0 then u[i], w[i] = u[i] - d, w[i] + d end end
      L[#L + 1] = { pts = { u, { w[1], u[2] }, w, { u[1], w[2] } },
        inside = function(x, y) return x >= u[1] and x <= w[1] and y >= u[2] and y <= w[2] end }
    elseif name == "circle" and #P >= 1 then
      local p, rad = P[1], r or lam / 2
      L[#L + 1] = { circle = { p[1], p[2], rad }, inside = function(x, y) return (x - p[1]) ^ 2 + (y - p[2]) ^ 2 <= rad * rad end }
    elseif name == "line" and #P >= 2 then
      for i = 1, #P - 1 do
        local p, q, d = P[i], P[i + 1], max(thin, r or 0.15 * lam) / 2
        local ux, uy = q[1] - p[1], q[2] - p[2]
        local len = max(1e-9, sqrt(ux * ux + uy * uy))
        ux, uy = ux / len, uy / len
        L[#L + 1] = { pts = { { p[1] - d * uy, p[2] + d * ux }, { q[1] - d * uy, q[2] + d * ux }, { q[1] + d * uy, q[2] - d * ux },
            { p[1] + d * uy, p[2] - d * ux } }, inside = function(x, y)
          local s, t = (x - p[1]) * ux + (y - p[2]) * uy, (y - p[2]) * ux - (x - p[1]) * uy
          return s >= 0 and s <= len and abs(t) <= d
        end }
      end
    elseif name == "polygon" and #P >= 3 then
      L[#L + 1] = { pts = P, inside = function(x, y)
        local c, j = false, #P
        for i = 1, #P do
          local p, q = P[i], P[j]
          if (p[2] > y) ~= (q[2] > y) and x < (q[1] - p[1]) * (y - p[2]) / (q[2] - p[2]) + p[1] then c = not c end
          j = i
        end
        return c
      end }
    else warn("obstacles: '" .. name .. "' nicht lesbar (rect, circle, polygon, line)") end
  end
  return L
end

function T.kinds.basin(m)
  local z = {}
  for k, v in pairs(m) do z[k] = v end
  z.start, z.basin = nil, nil
  local slitted = m.slits or m.openings
  local s = slitted and slits(z) or (m.sources or m.position) and sources(z)
  local o = base(m, "basin")
  local L = type(m.basin) == "string" and K.splittop(K.stripbraces(m.basin)) or {}
  local a, b = R.range(L[1], quantity)
  local c, d = R.range(L[2], quantity)
  o.box = { a or o.box[1], b or o.box[2], c or o.box[3], d or o.box[4] }
  o.obstacles = m.obstacles and obstacles(m.obstacles, o.lam) or {}
  if slitted then                     -- Wand x = 0 mit Oeffnungen
    local h, y = 0.075 * o.lam, o.box[4]
    for i = 1, #s.openings + 1 do
      local p = s.openings[i]
      local e = p and min(o.box[4], p[2]) or o.box[3]
      if y - e > 1e-9 then
        local y2, y1 = y, e
        if y2 == o.box[4] then y2 = y2 + 1e-6 end
        o.obstacles[#o.obstacles + 1] = { wall = true, pts = { { -h, y1 }, { h, y1 }, { h, y }, { -h, y } },
          inside = function(u, v) return abs(u) <= h and v >= y1 and v <= y2 end }
      end
      y = p and p[1] or y
    end
    o.spacing, o.slitwidth, o.openings = s.spacing, s.slitwidth, s.openings
  end
  if not slitted and s then o.src, o.spacing = s.src, s.spacing end
  if o.src then
    for i = #o.src, 1, -1 do
      local p = o.src[i]
      if p.x <= o.box[1] or p.x >= o.box[2] or p.y <= o.box[3] or p.y >= o.box[4] then
        warn("Quelle " .. i .. " liegt ausserhalb des Beckens") table.remove(o.src, i) end
    end
  end
  local sides = { left = 1, right = 2, bottom = 3, top = 4 }
  local edges, closed = { "open", "open", "open", "open" }, 0
  if m.walls then
    for _, w in ipairs(m.walls == true and { "all" } or K.splittop(K.stripbraces(m.walls))) do
      w = K.trim(w)
      if sides[w] then edges[sides[w]] = "wall" elseif w == "all" then edges = { "wall", "wall", "wall", "wall" }
      elseif w ~= "none" then warn("walls=" .. w .. " unbekannt (left, right, bottom, top, all)") end
    end
  end
  for i = 1, 4 do if edges[i] == "wall" then closed = closed + 1 end end
  o.edges = edges
  local plane
  if not o.src then
    local al = R.list(m.plane == true and "0" or m.plane or m.incidence or "0")[1] or 0
    if abs(al) > 80 then warn("Becken: die ebene Welle laeuft von links ein, plane zwischen -80 und 80") al = max(-80, min(80, al)) end
    if edges[1] == "wall" then warn("Becken: eine ebene Welle braucht einen offenen linken Rand") edges[1] = "open" end
    plane = { dir = math.rad(al), A = o.A, phi = o.phi }
    o.alpha, o.plane = plane.dir, true
  end
  local depth = m.depth and R.fun(m.depth, "x,y")
  o.depth = depth
  -- ringsum geschlossen: etwas Reibung, damit sich ein Endzustand einstellt
  local loss = m.damping and quantity(m.damping, 0) or closed == 4 and 0.06 / o.lam or 0
  local obs = o.obstacles
  local transient = (m.start or m.pulse) and o.src and true
  if (m.start or m.pulse) and not o.src then warn("Becken: start und pulse brauchen Quellen") end
  local B = require("hhgym-base-basin")
  local key = { fmt(o.lam, 9), fmt(o.c, 9), fmt(o.A, 9), fmt(o.phi, 9), tostring(m.obstacles), tostring(m.depth), fmt(loss, 9),
    tostring(transient), tostring(m.pulse), fmt(num(m.points, 12)), table.concat(edges, ","), tostring(plane and plane.dir) }
  for _, v in ipairs(o.box) do key[#key + 1] = fmt(v, 9) end
  for _, p in ipairs(o.src or {}) do key[#key + 1] = ("%.9g,%.9g,%.9g,%.9g"):format(p.x, p.y, p.A, p.phi) end
  for _, p in ipairs(o.openings or {}) do key[#key + 1] = ("%.9g,%.9g"):format(p[1], p[2]) end
  key = table.concat(key, ";")
  B.kept = B.kept or {}               -- mehrere Bilder desselben Beckens im selben Lauf
  local function solution()
    if B.kept[key] == nil then
      local r, err = B.solve({ box = o.box, lam = o.lam, c = o.c, sources = o.src, plane = plane, edges = edges,
        medium = depth, loss = loss * o.c, start = transient, pulse = m.pulse and true, points = num(m.points, 12),
        solid = #obs > 0 and function(x, y)
          for _, p in ipairs(obs) do if p.inside(x, y) then return true end end
          return false
        end or nil })
      if not r then warn(err) elseif r.info.change and r.info.change > 0.03 and closed < 4 then
        warn("Becken: noch nicht ganz eingeschwungen (Aenderung " .. fmt(100 * r.info.change, 1) .. " % je Periode)") end
      B.kept[key] = r or false
    end
    return B.kept[key]
  end
  if transient then
    o.started = true
    local last, f
    function o.field(x, y, t)
      if t ~= last then
        local r = solution()
        last, f = t, r and r.at(t) or function() return 0 end
      end
      return f(x, y)
    end
    finish(o)
  else
    local U
    function o.U(x, y)
      if not U then local r = solution() U = r and r.U or function() return 0, 0 end end
      return U(x, y)
    end
    finish(o)
  end
  if depth then      -- trockenes Land bleibt durchsichtig
    for i = 0, 40 do for j = 0, 40 do
      if depth(o.box[1] + (o.box[2] - o.box[1]) * i / 40, o.box[3] + (o.box[4] - o.box[3]) * j / 40) <= 0 then
        o.inside = function(x, y) return depth(x, y) > 0 end
      end
    end end
  end
  setvalues(o, function(key2, p)
    if p and depth then
      local r = max(0, depth(p[1], p[2]))
      if key2 == "depth" then return r elseif key2 == "speed" then return o.c * sqrt(r)
      elseif key2 == "wavelength" then return o.lam * sqrt(r) end
    end
  end)
  return o
end

function T.kinds.moving(m)
  local o = base(m, "moving")
  local v = m.moving
  local p = pointof(m.position) or { 0, 0 }
  v = type(v) == "string" and v:find("^{?%s*%(") and R.point(v:match("%b()"), quantity) or { quantity(v, 0.5 * o.c), 0 }
  o.v, o.pos = v, p
  local s = sqrt(v[1] ^ 2 + v[2] ^ 2)
  o.speed, o.mach = s, W.mach(o.c, s)
  o.field = W.movingfield({ x = p[1], y = p[2], vx = v[1], vy = v[2], c = o.c, w = o.w, A = o.A, phi = o.phi,
    decay = num(m.decay, 0) })
  function o.place(t) return p[1] + v[1] * t, p[2] + v[2] * t end
  local f = o.w / (2 * pi)
  setvalues(o, function(key, at)
    if at and key == "frequency" then       -- ruhender Beobachter, zur Zeit 0
      local dx, dy = at[1] - p[1], at[2] - p[2]
      local tau = W.retarded(dx, dy, v[1], v[2], o.c)[1]
      if not tau or tau == 0 then return end
      local n = ((dx + v[1] * tau) * v[1] + (dy + v[2] * tau) * v[2]) / (o.c * tau)
      return f / abs(1 - n / o.c)
    end
    if key == "frequency ahead" then return W.doppler(f, o.c, s) end
    if key == "frequency behind" then return W.doppler(f, o.c, -s) end
    if key == "wavelength ahead" then return s < o.c and (o.c - s) / f or nil end
    if key == "wavelength behind" then return (o.c + s) / f end
    if key == "source speed" then return s end
    if key == "mach number" then return s / o.c end
    if key == "mach angle" then return o.mach and math.deg(o.mach) end
  end)
  return finish(o)
end

------------------------------------------------------------------------
-- 2. Hilfen zum Zeichnen
------------------------------------------------------------------------
local cmd = T.cmd
local function fieldof(q)
  local o = T.get(q)
  if o and o.kind ~= "field" then warn("'" .. q.args[1] .. "' ist kein Wellenfeld der Bibliothek tank") return nil end
  return o
end
local function boxof(o, m)
  local a, b = R.range(m["x domain"], quantity)
  local c, d = R.range(m["y domain"], quantity)
  local B = o.box
  return { a or B[1], b or B[2], c or B[3], d or B[4] }
end
local function pt(x, y) return "(" .. fmt(x, 5) .. "," .. fmt(y, 5) .. ")" end
-- Bereich, der auf ein Rechteck beschnitten ist
local function clipped(B, f)
  local out = T.out
  if B[1] >= B[2] or B[3] >= B[4] then return end
  out:open("")
  out:emit("\\clip " .. pt(B[1], B[3]) .. " rectangle " .. pt(B[2], B[4]) .. ";")
  f()
  out.bb = { B[1], B[3], B[2], B[4] }     -- Beschnittenes zaehlt nicht zur Bildgroesse
  out:close()
  out:track(B[1], B[3]); out:track(B[2], B[4])
end
local function circle(style, x, y, r) T.out:emit("\\draw[" .. style .. "] " .. pt(x, y) .. " circle[radius=" .. fmt(r, 5) .. "];") end

-- Farben aus TeX: "r,g,b;r,g,b;..." -> Tal, Null, Berg, dunkel, hell
local function colors(m)
  local L = {}
  for c in tostring(m["tank colors"] and K.stripbraces(m["tank colors"]) or ""):gmatch("[^;]+") do
    local p = {}
    for x in c:gmatch("[%d%.]+") do p[#p + 1] = tonumber(x) end
    L[#L + 1] = p
  end
  local def = { { .03, .22, .38 }, { .45, .72, .84 }, { 1, 1, 1 }, { .02, .08, .14 }, { .85, .96, 1 } }
  for i = 1, 5 do if not (L[i] and #L[i] == 3) then L[i] = def[i] end end
  if m.bw then
    for i, p in ipairs(L) do local g = .299 * p[1] + .587 * p[2] + .114 * p[3] L[i] = { g, g, g } end
  end
  return L
end
local function mix(a, b, s) return a[1] + (b[1] - a[1]) * s, a[2] + (b[2] - a[2]) * s, a[3] + (b[3] - a[3]) * s end
local function wavecolor(C, u)     -- u in -1 .. 1
  if u < 0 then return mix(C[2], C[1], min(1, -u)) end
  return mix(C[2], C[3], min(1, u))
end

local function value(o, what, t)
  if what == "intensity" or what == "amplitude" then
    if not o.U then warn("intensity gibt es bei bewegter Quelle nicht") return nil end
    return function(x, y)
      local a, b = o.U(x, y)
      a = a * a + b * b
      return what == "intensity" and a or sqrt(a)
    end
  end
  if o.started or not o.U then return function(x, y) return o.field(x, y, t) end end
  local c, s = cos(o.w * t), sin(o.w * t)
  return function(x, y) local re, im = o.U(x, y) return im * c - re * s end
end

-- Beugungsfeld auf einem Gitter mit 16 Punkten je Wellenlaenge, dazwischen bilinear
local function smooth(o, B)
  local x0, h = 0, o.lam / 16
  local nx, ny = ceil(max(0, B[2], o.reflected and -B[1] or 0) / h) + 1, ceil((B[4] - B[3]) / h) + 1
  local G = {}
  local function at(i, j)
    local key = j * (nx + 1) + i
    local g = G[key]
    if not g then
      g = { o.behind(x0 + i * h, B[3] + j * h) }
      G[key] = g
    end
    return g
  end
  local f
  function f(x, y)
    if x < 0 and o.reflected then return o.before(x, y, f(-x, y)) end
    if x < 0 or (nx + 1) * (ny + 1) > 1e6 then return o.U(x, y) end
    local u, v = x / h, (y - B[3]) / h
    local i, j = floor(u), floor(v)
    u, v = u - i, v - j
    local a, b, c, d = at(i, j), at(i + 1, j), at(i, j + 1), at(i + 1, j + 1)
    local p, q, r, s = (1 - u) * (1 - v), u * (1 - v), (1 - u) * v, u * v
    return p * a[1] + q * b[1] + r * c[1] + s * d[1], p * a[2] + q * b[2] + r * c[2] + s * d[2]
  end
  return f
end

-- Farbbild (PNG); Helligkeit nach dem 98-%-Wert, damit Spitzen an den Quellen nicht stoeren
local function image(q, o, m, B, what, t)
  local f = value(o, what, t)
  if not f then return end
  local PNG = require("hhgym-base-png")
  local nx = max(8, floor(num(m.samples, 240)))
  local h = (B[2] - B[1]) / nx
  local ny = max(4, floor((B[4] - B[3]) / h + 0.5))
  if nx * ny > 4e6 then warn("Farbbild zu gross; samples verkleinern") return end
  if o.wall then f = value({ U = smooth(o, B), w = o.w }, what, t) end
  local v, s = {}, {}
  for j = 1, ny do
    local y = B[4] - (j - 0.5) * (B[4] - B[3]) / ny
    for i = 1, nx do
      local x = B[1] + (i - 0.5) * h
      local z = (not o.inside or o.inside(x, y)) and f(x, y) or 0
      v[#v + 1] = z
      -- hinter einer Wand richtet sich die Helligkeit nach dem gebeugten Feld
      if not (o.wall and what == "intensity" and not o.reflected and B[1] + (i - 0.5) * h < 0.5 * o.lam) then s[#s + 1] = abs(z) end
    end
  end
  table.sort(s)
  local top = max(s[ceil(0.98 * #s)] or 1, 1e-9) / num(m.contrast, 1)
  local C, rows, byte = colors(m), {}, PNG.byte
  for j = 1, ny do
    local r = {}
    for i = 1, nx do
      local u = v[(j - 1) * nx + i] / top
      local a, b, c
      if what == "intensity" then a, b, c = mix(C[4], C[5], min(1, u)) else a, b, c = wavecolor(C, u) end
      if o.inside then      -- ausserhalb durchsichtig, mit einem Punkt Rand unter der Randlinie
        local x, y = B[1] + (i - 0.5) * h, B[4] - (j - 0.5) * (B[4] - B[3]) / ny
        r[i] = string.char(byte(a), byte(b), byte(c), o.inside(x, y) and 255 or 0)
      else r[i] = string.char(byte(a), byte(b), byte(c)) end
    end
    rows[j] = table.concat(r)
  end
  local file = q.outfile:gsub("%.tex$", "") .. "-" .. what:sub(1, 1) .. ".png"
  PNG.write(file, nx, ny, rows, { alpha = o.inside and true })
  T.out:track(B[1], B[3]); T.out:track(B[2], B[4])
  T.out:emit("\\wvImage{" .. file .. "}" .. ("{%s}{%s}{%s}{%s}"):format(fmt(B[1], 5), fmt(B[3], 5), fmt(B[2], 5), fmt(B[4], 5)))
end

-- groesste Entfernung eines Punktes zu den Ecken
local function reachof(B, x, y)
  local r = 0
  for _, p in ipairs({ { B[1], B[3] }, { B[1], B[4] }, { B[2], B[3] }, { B[2], B[4] } }) do
    r = max(r, sqrt((p[1] - x) ^ 2 + (p[2] - y) ^ 2))
  end
  return r
end
local kinds = { { false, "wave front" }, { true, "wave trough" } }
local function each(m, f)
  for i, z in ipairs(kinds) do if i == 1 or m.troughs then f(z[1], z[2]) end end
end
-- gerade Wellenfronten einer ebenen Welle: k (cos a x + sin a y) + phi - wt = Berg
local function planefronts(m, B, k, a, phi, wt)
  local ca, sa = cos(a), sin(a)
  local lo, hi, len = huge, -huge, reachof(B, (B[1] + B[2]) / 2, (B[3] + B[4]) / 2) + 1e-6
  local mx, my = (B[1] + B[2]) / 2, (B[3] + B[4]) / 2
  local mid = ca * mx + sa * my
  lo, hi = mid - len, mid + len
  each(m, function(trough, style)
    local p = (trough and 1.5 or 0.5) * pi - phi + wt
    for j = ceil((k * lo - p) / (2 * pi)), floor((k * hi - p) / (2 * pi)) do
      local s = (p + 2 * pi * j) / k - mid
      local x, y = mx + s * ca, my + s * sa
      T.out:line(style, { x - len * sa, y + len * ca }, { x + len * sa, y - len * ca })
    end
  end)
end
-- Wellenberge des wirklichen Feldes: Re(U exp(-iwt)) = 0 bei Im > 0
local function crestlines(o, m, B, t)
  local c, s = cos(o.w * t), sin(o.w * t)
  local d = o.lam / 14
  local nx, ny = min(400, ceil((B[2] - B[1]) / d)), min(400, ceil((B[4] - B[3]) / d))
  local top = 0
  local function F(x, y)
    local re, im = o.U(x, y)
    return re * c + im * s, im * c - re * s
  end
  for i = 0, 20 do for j = 0, 20 do
    local a, b = F(B[1] + (B[2] - B[1]) * i / 20, B[3] + (B[4] - B[3]) * j / 20)
    top = max(top, a * a + b * b) end end
  local limit = 0.025 * sqrt(top)
  each(m, function(trough, style)
    local sg = trough and -1 or 1
    for _, l in ipairs(D.contour(F, B[1], B[2], B[3], B[4], nx, ny, function(e) return sg * e > limit end)) do
      if #l > 3 then T.out:poly(style, l, l.closed) end
    end
  end)
end

local function fronts(o, m, B, t)
  local wt = o.w * t
  local function rings(L, B2)
    clipped(B2, function()
      for _, p in ipairs(L) do
        each(m, function(trough, style)
          for _, r in ipairs(W.crests(o.k, p.phi, wt, reachof(B2, p.x, p.y), trough, o.started)) do
            circle(style, p.x, p.y, r)
          end
        end)
      end
    end)
  end
  if o.fieldkind == "basin" then
    if o.U then clipped(B, function() crestlines(o, m, B, t) end)
    else warn("Becken mit start oder pulse: display=snapshot benutzen") end
  elseif o.fieldkind == "sources" then
    if m.fronts == "field" and not o.started then clipped(B, function() crestlines(o, m, B, t) end) else rings(o.src, B) end
  elseif o.fieldkind == "plane" then
    clipped(B, function() for _, p in ipairs(o.planes) do planefronts(m, B, o.k, p.dir, p.phi, wt) end end)
  elseif o.fieldkind == "slits" then
    local L, Z = { B[1], min(0, B[2]), B[3], B[4] }, { max(0, B[1]), B[2], B[3], B[4] }
    clipped(L, function()
      planefronts(m, L, o.k, o.alpha, o.phi, wt)
      if o.reflected then
        T.out:open("wave reflected fronts")
        planefronts(m, L, o.k, pi - o.alpha, o.phi, wt)
        T.out:close()
      end
    end)
    local small = true
    for _, q in ipairs(o.openings) do if q[2] - q[1] > 1.01 * o.lam then small = false end end
    if m.fronts == "sources" or small and m.fronts ~= "field" then
      -- Zylinderwellen laufen im Fernfeld eine Achtelperiode nach (Phase -45 Grad)
      local S = {}
      for i, s in ipairs(o.src) do S[i] = { x = s.x, y = s.y, phi = s.phi - pi / 4 } end
      rings(S, Z)
    else clipped(Z, function() crestlines(o, m, { max(Z[1], 1e-6 * o.lam), Z[2], Z[3], Z[4] }, t) end) end
  elseif o.fieldkind == "interface" then
    local L, Z = { B[1], min(0, B[2]), B[3], B[4] }, { max(0, B[1]), B[2], B[3], B[4] }
    clipped(L, function()
      planefronts(m, L, o.k, o.alpha, o.phi, wt)
      if o.reflected then
        T.out:open("wave reflected fronts")
        local a, b = o.info.r, 0
        -- Phase der gespiegelten Welle aus dem Feld an der Grenze
        local re, im = o.U(1e-12, 0)
        re, im = re / o.A - cos(o.phi), im / o.A - sin(o.phi)
        if a > 1e-9 then planefronts(m, L, o.k, pi - o.alpha, atan(im, re), wt) end
        T.out:close()
      end
    end)
    if o.beta then
      local re, im = o.U(1e-12, 0)
      clipped(Z, function() planefronts(m, Z, o.info.k2, o.beta, atan(im, re), wt) end)
    end
  else
    clipped(B, function()
      local rm = 0
      local x, y = o.place(t)
      rm = reachof(B, x, y)
      -- bis zum Verlassen des Ausschnitts zurueck, auch bei schneller Quelle
      local T0 = 2 * pi / o.w
      local n = min(400, ceil((rm / min(o.c, max(1e-9, abs(o.c - o.speed)))) / T0) + 1)
      each(m, function(trough, style)
        local p = (o.phi - (trough and 1.5 or 0.5) * pi) / o.w     -- Berge verlassen die Quelle bei p + j T0
        local j = floor((t - p) / T0)
        for i = 0, n do
          local te = p + (j - i) * T0
          local a, b = o.place(te)
          local r = o.c * (t - te)
          local d = sqrt(max(0, max(B[1] - a, 0, a - B[2]) ^ 2 + max(B[3] - b, 0, b - B[4]) ^ 2))
          if r > 1e-9 and r > d and r < reachof(B, a, b) and r < 150 then
            circle(style, a, b, r)
            if m.centers and not trough then T.out:node("wave dot,wave center", { a, b }) end
          end
        end
      end)
    end)
  end
end

-- "1/2 lambda" fuer den Gangunterschied j/2
local function orderlabel(d)
  d = abs(d)
  if d == 0 then return "$0$" end
  if d == floor(d) then return "$" .. (d == 1 and "" or fmt(d)) .. "\\lambda$" end
  return "$\\tfrac{" .. fmt(2 * d) .. "}{2}\\lambda$"
end
local function nodal(o, m, B)
  if not o.src or #o.src < 2 then warn("nodal lines braucht mindestens zwei Quellen") return end
  local Z = o.wall and { max(0, B[1]), B[2], B[3], B[4] } or B
  local want = { min = m["nodal lines"], max = m["antinodal lines"] }
  local labels = {}
  if #o.src > 2 then       -- mehr Quellen: Hauptmaxima im Fernfeld
    if not o.spacing then warn("nodal lines: nur bei gleichen Abstaenden") return end
    if want.min then warn("nodal lines gibt es nur bei zwei Quellen; antinodal lines zeigt die Hauptmaxima") end
    if not want.max then return end
    clipped(Z, function()
      local x0, len = o.src[1].x, 2 * reachof(B, 0, 0)
      local y0 = (o.src[1].y + o.src[#o.src].y) / 2
      for j = -floor(o.spacing / o.lam + 1e-9), floor(o.spacing / o.lam + 1e-9) do
        local s = j * o.lam / o.spacing + (o.alpha and sin(o.alpha) or 0)
        if abs(s) < 1 then
          local c = sqrt(1 - s * s)
          T.out:line("wave antinodal line", { x0, y0 }, { x0 + len * c, y0 + len * s })
          if not o.wall then T.out:line("wave antinodal line", { x0, y0 }, { x0 - len * c, y0 + len * s }) end
          local r = min((Z[2] - x0) / max(c, 1e-9), s > 0 and (Z[4] - y0) / s or s < 0 and (Z[3] - y0) / s or huge)
          labels[#labels + 1] = { x0 + r * c, y0 + r * s, orderlabel(j) }
        end
      end
    end)
  else
    clipped(Z, function()
      local len = 2 * reachof(B, o.src[1].x, o.src[1].y)
      for _, h in ipairs(W.hyperbolas(o.src[1], o.src[2], o.k)) do
        if want[h.kind] and h.b > 1e-6 * o.lam then
          local U = math.log(2 * len / h.b + 1)
          local n = 40
          local e = 1e-5
          T.out:param(h.kind == "min" and "wave nodal line" or "wave antinodal line", h.point, function(u)
            local a, b = h.point(u + e)
            local c, d = h.point(u - e)
            return (a - c) / (2 * e), (b - d) / (2 * e) end, -U, U, n)
          -- Austritt aus dem Ausschnitt, rechter Ast
          for _, sg in ipairs({ -1, 1 }) do
            local best
            for i = 0, 400 do
              local x, y = h.point(sg * U * i / 400)
              if x > Z[2] or x < Z[1] - 1e-9 or y > Z[4] or y < Z[3] then best = { x, y } break end
            end
            if best and best[1] > (o.src[1].x + o.src[2].x) / 2 + 0.05 * o.lam then
              local d = ((o.src[1].phi or 0) == (o.src[2].phi or 0)) and h.m or h.diff / o.lam
              labels[#labels + 1] = { min(Z[2], best[1]), max(Z[3], min(Z[4], best[2])),
                abs(2 * d - floor(2 * d + 0.5)) < 1e-6 and orderlabel(floor(2 * d + 0.5) / 2) or "$\\wvnum{" .. fmt(abs(d), 3) .. "}\\lambda$" }
            end
          end
        end
      end
    end)
  end
  if m.labels then
    for _, l in ipairs(labels) do
      local e = 1e-6 * o.lam + 0.004 * (B[4] - B[3])
      local side = l[2] > B[4] - e and "above" or l[2] < B[3] + e and "below" or "right"
      T.out:node("wave order label," .. side, { l[1], l[2] }, l[3])
    end
  end
end

-- Kurve entlang x = at (nach rechts) oder y = at (nach oben)
local K_sec = D.set("at;along;quantity;height;shift;time;x domain;y domain;scale;axis;solution;tank colors;bw;fill")
local function section(o, m, rest, B)
  local what = m.quantity or "intensity"
  local f = value(o, what, timeof(o, m.time))
  if not f then return end
  local horizontal = m.along == "x"
  local a, b = B[horizontal and 1 or 3], B[horizontal and 2 or 4]
  if horizontal and o.wall and m["x domain"] == nil then a = max(a, 0) end
  local at = quantity(m.at, horizontal and 0 or B[2])
  local g = horizontal and function(s) return f(s, at) end or function(s) return f(at, s) end
  local top = 1e-9
  for i = 0, 600 do top = max(top, abs(g(a + (b - a) * i / 600))) end
  local H = quantity(m.height, 1.5 * o.lam)
  local sc = m.scale and quantity(m.scale) or H / top
  local z0 = at + quantity(m.shift, 0)
  local run = D.graph(function(s) return z0 + sc * g(s) end, a, b, o.lam / 14, horizontal and a < 0 and b > 0 and { 0 } or nil)
  if not horizontal then
    for _, r in ipairs(run) do
      for i = 1, #r, 2 do r[i], r[i + 1] = r[i + 1], r[i] end
    end
  end
  local p, q = horizontal and { a, z0 } or { z0, a }, horizontal and { b, z0 } or { z0, b }
  if m.fill then
    local s = T.out:runstr(run) .. T.out.p .. "L" .. T.out:xy(q[1], q[2]) .. T.out.p .. "L" .. T.out:xy(p[1], p[2]) .. T.out.p .. "Z"
    T.out:path("wave section fill", s)
  end
  if K.bool(m.axis, true) then T.out:line("wave section axis", p, q) end
  T.out:run(sty("wave section", rest), run)
end
function cmd.section(q)
  local o = fieldof(q)
  if not o then return end
  local m, rest = D.split(q.opts, K_sec)
  section(o, m, rest, boxof(o, m))
end

local function wall(o, m, B)
  if B[1] > 0 or B[2] < 0 then return end
  local h, y = quantity(m.wall, 0.15 * o.lam) / 2, B[4]
  for i = 1, #o.openings + 1 do
    local p = o.openings[i]
    local e = p and max(B[3], min(B[4], p[2])) or B[3]
    if y - e > 1e-9 then T.out:rect("wave barrier", -h, e, h, y) end
    y = p and max(B[3], min(y, p[1])) or y
  end
end
-- Einfallslot, Strahlen und Winkel an der Grenze
local function rays(o, m, B)
  local L = 0.85 * min(-B[1], B[2], (B[4] - B[3]) / 2)
  local a, b = o.alpha, o.beta
  T.out:line("wave normal", { -L, 0 }, { L, 0 })
  T.out:line("wave ray", { -L * cos(a), -L * sin(a) }, { 0, 0 })
  if b then T.out:line("wave ray", { 0, 0 }, { L * cos(b), L * sin(b) }) end
  if o.reflected or not b then T.out:line("wave ray,wave reflected ray", { 0, 0 }, { -L * cos(a), L * sin(a) }) end
  local function arc(from, to, r, text)
    if abs(to - from) < 1e-3 then return end
    T.out:emit(("\\draw[wave angle mark] %s arc[start angle=%s,end angle=%s,radius=%s];"):format(
      pt(r * cos(from), r * sin(from)), fmt(math.deg(from)), fmt(math.deg(to)), fmt(r)))
    local c = (from + to) / 2
    local d = max(1.3, 0.35 / abs(to - from) * 2) * r     -- spitze Winkel: weiter aussen
    T.out:node("wave angle label", { d * cos(c), d * sin(c) }, text)
  end
  arc(pi, pi + a, 0.45 * L, "$\\alpha$")
  if b then arc(0, b, 0.45 * L, "$\\beta$") end
end

local function show(o, m, B, t)
  if o.wall then wall(o, m, B) end
  if o.fieldkind == "interface" and B[1] < 0 and B[2] > 0 then T.out:line("wave interface", { 0, B[3] }, { 0, B[4] }) end
  if o.fieldkind == "basin" then
    clipped(B, function()
      if o.depth then
        local function lines(style, d)
          for _, l in ipairs(D.contour(function(x, y) return o.depth(x, y) - d end, B[1], B[2], B[3], B[4], 120, 90)) do
            T.out:poly(style, l, l.closed)
          end
        end
        for _, d in ipairs(R.list(m["depth lines"])) do lines("wave depth line", d) end
        if o.inside then lines("wave shore", 1e-6) end
      end
      if m.rays then
        if not o.plane then warn("rays braucht im Becken eine ebene Welle") else
          local n = max(1, floor(num(m.rays, 7)))
          local function c(x, y) return o.c * sqrt(max(0.0025, o.depth and o.depth(x, y) or 1)) end
          for i = 1, n do
            local y = B[3] + (B[4] - B[3]) * (i - 0.5) / n
            local L = {}
            for _, p in ipairs(W.trace(c, B[1], y, o.alpha, 3 * (B[2] - B[1]) / o.c, 600)) do
              local x, v = p[1] or p.x, p[2] or p.y
              if x < B[1] - 1e-6 or x > B[2] or v < B[3] or v > B[4] or o.depth and o.depth(x, v) <= 0.0025 then break end
              local hit
              for _, q in ipairs(o.obstacles) do hit = hit or q.inside(x, v) end
              if hit then break end
              L[#L + 1] = { x, v }
            end
            if #L > 1 then T.out:poly("wave ray", L) end
          end
        end
      end
      for _, p in ipairs(o.obstacles) do
        if p.circle then circle("wave barrier", table.unpack(p.circle)) else T.out:poly("wave barrier", p.pts, true) end
      end
    end)
    for i, e in ipairs(o.edges) do
      if e == "wall" then
        local x1, x2, y1, y2 = table.unpack(o.box)
        T.out:line("wave basin wall", { i == 2 and x2 or x1, i == 4 and y2 or y1 }, { i == 1 and x1 or x2, i == 3 and y1 or y2 })
      end
    end
  end
  if o.src and (o.fieldkind == "sources" or o.fieldkind == "basin") and K.bool(m.marks, true) then
    for i, s in ipairs(o.src) do
      if s.x >= B[1] and s.x <= B[2] and s.y >= B[3] and s.y <= B[4] then
        T.out:node("wave dot,wave source", { s.x, s.y })
        T.out:coordinate("source-" .. i, { s.x, s.y })
      end
    end
  elseif o.fieldkind == "moving" and K.bool(m.marks, true) then
    local x, y = o.place(t)
    if o.speed > 0 and m.velocity then
      T.out:line("wave velocity", { x, y }, { x + o.v[1] * o.lam / o.c, y + o.v[2] * o.lam / o.c })
    end
    T.out:node("wave dot,wave source", { x, y })
    T.out:coordinate("source-1", { x, y })
  end
  if m.cone then
    if o.mach then
      local x, y = o.place(t)
      local d, r = atan(-o.v[2], -o.v[1]), reachof(B, x, y)
      clipped(B, function()
        for _, s in ipairs({ -1, 1 }) do
          T.out:line("wave cone", { x, y }, { x + r * cos(d + s * o.mach), y + r * sin(d + s * o.mach) })
        end
      end)
    else warn("cone: die Quelle ist nicht schneller als die Welle") end
  end
end

T.tank = { image = image, boxof = boxof, colors = colors, setvalues = setvalues, clipped = clipped, pt = pt }

local K_tank = D.set("time;x domain;y domain;display;samples;contrast;troughs;fronts;nodal lines;antinodal lines;" ..
  "labels;marks;velocity;centers;cone;rays;depth lines;wall;frame;section at;section quantity;section height;solution;tank colors;bw")
function cmd.tank(q)
  local o = fieldof(q)
  if not o then return end
  if o.fieldkind == "mode" then warn("\\waveTank: fuer Membranen und Platten \\waveMode benutzen") return end
  local m, rest = D.split(q.opts, K_tank)
  local B, t = boxof(o, m), timeof(o, m.time)
  local d = {}
  for _, s in ipairs(K.splittop(K.stripbraces(m.display and tostring(m.display) or "fronts"))) do d[K.trim(s)] = true end
  for s in pairs(d) do
    if not (s == "snapshot" or s == "intensity" or s == "fronts" or s == "section" or s == "none") then
      warn("display=" .. s .. " unbekannt (fronts, snapshot, intensity, section)") end
  end
  if d.intensity then image(q, o, m, B, "intensity", t) elseif d.snapshot then image(q, o, m, B, "displacement", t)
  elseif o.fieldkind == "interface" and B[2] > 0 then
    T.out:rect("wave shallow", max(0, B[1]), B[3], B[2], B[4])
  end
  if d.fronts then
    if d.snapshot or d.intensity then T.out:open("wave fronts on image") end
    fronts(o, m, B, t)
    if d.snapshot or d.intensity then T.out:close() end
  end
  if m["nodal lines"] or m["antinodal lines"] then nodal(o, m, B) end
  show(o, m, B, t)
  if m.rays then if o.fieldkind == "interface" then rays(o, m, B) elseif o.fieldkind ~= "basin" then warn("rays gibt es nur bei der Brechung und im Becken") end end
  if K.bool(m.frame, true) then T.out:rect(sty("wave tank frame", rest), B[1], B[3], B[2], B[4]) end
  if d.section then
    local at = quantity(m["section at"], B[2])
    if at < B[2] - 1e-9 then T.out:line("wave section line", { at, B[3] }, { at, B[4] }) end
    section(o, { at = fmt(at), shift = fmt(B[2] - at + 0.3 * o.lam), quantity = m["section quantity"],
      height = m["section height"], time = m.time, fill = true }, "", B)
  end
end

------------------------------------------------------------------------
-- 3. Gangunterschied, Huygens, raeumliche Ansicht
------------------------------------------------------------------------
local K_paths = D.set("labels;difference;label;solution;tank colors;bw;precision")
function cmd.paths(q)
  local o = fieldof(q)
  if not o then return end
  if not o.src then warn("\\wavePaths braucht Quellen oder Spalte") return end
  local m, rest = D.split(q.opts, K_paths)
  local p = R.point(q.args[2], quantity)
  if not p or not p[2] then warn("\\wavePaths: Punkt (x,y) erwartet") return end
  local L = {}
  for i, s in ipairs(o.src) do L[i] = { s = s, r = sqrt((p[1] - s.x) ^ 2 + (p[2] - s.y) ^ 2) } end
  for i, l in ipairs(L) do
    T.out:line(sty(T.member(i) .. ",wave path line", rest), { l.s.x, l.s.y }, p)
    if m.labels then
      T.out:emit(("\\path %s -- node[wave path label,%s] {$\\wvnum{%s}\\,\\lambda$} %s;"):format(pt(l.s.x, l.s.y),
        i == 1 and "above" or "below", fmt(l.r / o.lam, 3), pt(p[1], p[2])))
    end
  end
  if K.bool(m.difference, true) and #L == 2 then
    local far, near = L[1], L[2]
    if far.r < near.r then far, near = near, far end
    local d = far.r - near.r
    if d > 1e-3 * o.lam then
      -- Kreisbogen um P durch die nahe Quelle schneidet den laengeren Weg
      local ux, uy = (p[1] - far.s.x) / far.r, (p[2] - far.s.y) / far.r
      local e = { far.s.x + d * ux, far.s.y + d * uy }
      local a1, a2 = math.deg(atan(near.s.y - p[2], near.s.x - p[1])), math.deg(atan(e[2] - p[2], e[1] - p[1]))
      if a2 - a1 > 180 then a2 = a2 - 360 elseif a1 - a2 > 180 then a2 = a2 + 360 end
      T.out:emit(("\\draw[wave path arc] %s arc[start angle=%s,end angle=%s,radius=%s];"):format(pt(near.s.x, near.s.y),
        fmt(a1), fmt(a2), fmt(near.r)))
      T.out:line("wave path difference", { far.s.x, far.s.y }, e)
      if m.label then
        T.out:node("wave path label," .. (far == L[1] and "above left" or "below right") .. ",wave difference label", { far.s.x + d / 2 * ux, far.s.y + d / 2 * uy },
          m.label == true and "$\\Delta s=\\wvnum{" .. fmt(d / o.lam, 3) .. "}\\,\\lambda$" or m.label)
      end
    end
  end
  T.out:node("wave dot,wave point", p)
end

local K_huy = D.set("n;at;radius;rays;angle;size;solution;tank colors;bw;reflection;refraction;normal")
function cmd.huygens(q)
  local o = fieldof(q)
  if not o then return end
  local m, rest = D.split(q.opts, K_huy)
  local n, r = max(1, floor(num(m.n, 7))), quantity(m.radius, o.lam)
  local size = quantity(m.size, 4 * o.lam)
  local function run(h)
    h.n, h.samples = n, 60
    local wv, fr = W.huygens(h)
    local a0, a1 = h.arc[1], h.arc[2]
    for _, w in ipairs(wv) do
      T.out:emit(("\\draw[wave wavelet] %s arc[start angle=%s,end angle=%s,radius=%s];"):format(
        pt(w.x + w.r * cos(math.rad(a0)), w.y + w.r * sin(math.rad(a0))), fmt(a0), fmt(a1), fmt(w.r)))
    end
    if m.rays then
      for i = 1, n do
        local j = n > 1 and floor((i - 1) / (n - 1) * (#fr - 1) + 0.5) + 1 or 1
        local e = fr[j]
        if e then
          local s = h.a + (h.b - h.a) * (n > 1 and (i - 1) / (n - 1) or 0)
          local x, y = h.point(s)
          if (e[1] - x) ^ 2 + (e[2] - y) ^ 2 > 1e-4 * o.lam ^ 2 then T.out:line("wave ray", { x, y }, e) end
        end
      end
    end
    for i = 1, n do
      local x, y = h.point(h.a + (h.b - h.a) * (n > 1 and (i - 1) / (n - 1) or 0))
      T.out:node("wave dot,wave center", { x, y })
    end
    if #fr > 1 then T.out:poly(sty(h.style or "wave new front", rest), fr) end
  end
  if o.fieldkind == "sources" then
    local s, r0 = o.src[1], quantity(m.at, 2 * o.lam)
    local h = math.rad(num(m.angle, 120)) / 2
    local a = math.deg(h)
    local P = function(u) return s.x + r0 * cos(u), s.y + r0 * sin(u) end
    T.out:emit(("\\draw[wave old front] %s arc[start angle=%s,end angle=%s,radius=%s];"):format(pt(P(-h)), fmt(-a), fmt(a), fmt(r0)))
    -- Boegen nach aussen: ueber der Tangente
    local wv, fr = W.huygens({ point = P, a = -h, b = h, t = r, n = n, side = -1, samples = 60 })
    for _, w in ipairs(wv) do
      local d = math.deg(atan(w.y - s.y, w.x - s.x))
      T.out:emit(("\\draw[wave wavelet] %s arc[start angle=%s,end angle=%s,radius=%s];"):format(
        pt(w.x + w.r * cos(math.rad(d - 90)), w.y + w.r * sin(math.rad(d - 90))), fmt(d - 90), fmt(d + 90), fmt(w.r)))
      if m.rays then T.out:line("wave ray", { w.x, w.y }, { w.x + r * cos(math.rad(d)), w.y + r * sin(math.rad(d)) }) end
      T.out:node("wave dot,wave center", { w.x, w.y })
    end
    T.out:poly(sty("wave new front", rest), fr)
    T.out:node("wave dot,wave source", { s.x, s.y })
  elseif o.fieldkind == "plane" then
    local al, x0 = o.planes[1].dir, quantity(m.at, 0)
    local ca, sa = cos(al), sin(al)
    local P = function(u) return x0 * ca - u * sa, x0 * sa + u * ca end
    T.out:line("wave old front", { P(-size / 2) }, { P(size / 2) })
    run({ point = P, a = -size / 2, b = size / 2, t = r, side = -1, arc = { math.deg(al) - 90, math.deg(al) + 90 } })
  elseif o.fieldkind == "slits" then
    for _, p in ipairs(o.openings) do
      local w = p[2] - p[1]
      -- Quellen in der Mitte gleicher Streifen, die Front reicht von der ersten bis zur letzten
      local e = n > 1 and w / (2 * n) or w / 2 - 1e-6 * w
      run({ point = function(u) return 0, u end, arrival = function(u) return u * sin(o.alpha) end,
        a = p[1] + e, b = p[2] - e, t = r + p[1] * sin(o.alpha), side = -1, arc = { -90, 90 } })
    end
    local ext = 0
    for _, p in ipairs(o.openings) do ext = max(ext, abs(p[1]), abs(p[2])) end
    wall(o, m, { -1, 1, -min(ext, 50 * o.lam) - o.lam, min(ext, 50 * o.lam) + o.lam })
  elseif o.fieldkind == "interface" then
    local al, s2 = o.alpha, size / 2
    local ca, sa = cos(al), sin(al)
    local t = size * sa / o.c           -- Laufzeit vom unteren zum oberen Rand
    local arr = function(u) return (u + s2) * sa / o.c end
    local refl, refr = m.reflection, K.bool(m.refraction, true)
    if al < 1e-6 then warn("\\waveHuygens: bei der Brechung ist ein Einfallswinkel groesser 0 noetig") return end
    T.out:line("wave interface", { 0, -1.2 * s2 }, { 0, 1.2 * s2 })
    -- einlaufende Front beim Auftreffen unten: von (0,-s2) senkrecht zum Strahl
    local len = size * ca
    T.out:line("wave old front", { 0, -s2 }, { -len * sa, -s2 + len * ca })
    for i = 1, n do
      local u = -s2 + size * (n > 1 and (i - 1) / (n - 1) or 0)
      local d = (u + s2) * sa
      if d > 1e-6 then T.out:line("wave ray", { -d * ca, u - d * sa }, { 0, u }) end
    end
    if refr then
      if o.beta then
        run({ point = function(u) return 0, u end, arrival = arr, a = -s2, b = s2, speed = o.c2, t = t, side = -1, arc = { -90, 90 } })
      else warn("Totalreflexion: keine gebrochene Front") end
    end
    if refl or not o.beta then
      run({ point = function(u) return 0, u end, arrival = arr, a = -s2, b = s2, speed = o.c, t = t, side = 1,
        arc = { 90, 270 }, style = "wave new front,wave reflected front" })
    end
  else warn("\\waveHuygens: nicht fuer eine bewegte Quelle") end
end

-- Wasseroberflaeche in Parallelprojektion
local K_surf = D.set("time;x domain;y domain;view;samples;height;mesh;solution;tank colors;bw;quantity")
function cmd.surface(q)
  local o = fieldof(q)
  if not o then return end
  local m, rest = D.split(q.opts, K_surf)
  local V = require("hhgym-base-view")
  local az, el = V.angles(m.view, -60, 35)
  local P = V.new({ az = az, el = el })
  local B, f = boxof(o, m), value(o, m.quantity, timeof(o, m.time))
  if not f then return end
  local nx = max(4, min(150, floor(num(m.samples, 48))))
  -- Flaechenstuecke {Tiefe, vier Ecken {x, y, Hoehe}}: Rechteckgitter oder Kreisscheibe
  local G, ny, hx = {}, nil, nil
  if o.radius then
    nx = max(3, floor(nx / 3))
    ny, hx = 4 * nx, o.radius / nx
    for i = 0, nx do
      G[i] = {}
      for j = 0, ny do
        local a = 2 * pi * (j % ny) / ny
        local x, y = i * hx * cos(a), i * hx * sin(a)
        G[i][j] = { x, y, f(x, y) }
      end
    end
  else
    hx = (B[2] - B[1]) / nx
    ny = max(4, floor((B[4] - B[3]) / hx + 0.5))
    for i = 0, nx do
      G[i] = {}
      for j = 0, ny do
        local x, y = B[1] + i * hx, B[3] + j * (B[4] - B[3]) / ny
        G[i][j] = { x, y, f(x, y) }
      end
    end
  end
  local top = {}
  for i = 0, nx do for j = 0, ny do top[#top + 1] = abs(G[i][j][3]) end end
  table.sort(top)
  top = max(1e-9, top[ceil((o.radius and 1 or 0.98) * #top)])
  if o.fieldkind == "mode" then top = max(1e-9, o.A) end
  local sc = quantity(m.height, o.surfaceheight or 0.35 * o.lam) / top
  local function pos(p)
    local x, y = P.proj({ p[1], p[2], sc * max(-1.5 * top, min(1.5 * top, p[3])) })
    return { x, y }
  end
  local quads = {}
  for i = 0, nx - 1 do
    for j = 0, ny - 1 do
      local a, b, c, d = G[i][j], G[i + 1][j], G[i + 1][j + 1], G[i][j + 1]
      local x, y = (a[1] + b[1] + c[1] + d[1]) / 4, (a[2] + b[2] + c[2] + d[2]) / 4
      quads[#quads + 1] = { P.depth({ x, y, 0 }), i, j, a, b, c, d }
    end
  end
  table.sort(quads, function(a, b)
    if abs(a[1] - b[1]) > 1e-9 then return a[1] < b[1] end
    if a[2] ~= b[2] then return a[2] < b[2] end
    return a[3] < b[3] end)
  local C = colors(m)
  local st = sty("wave surface" .. (K.bool(m.mesh, true) and "" or ",draw=wvquad"), rest)
  for _, d in ipairs(quads) do
    local e, g1, h, k = d[4], d[5], d[6], d[7]
    local u = (e[3] + g1[3] + h[3] + k[3]) / 4 / top
    -- Neigung in x-Richtung (Licht von links) aus den Diagonalen des Vierecks
    local ax, ay, az, bx, by, bz = h[1] - e[1], h[2] - e[2], h[3] - e[3], k[1] - g1[1], k[2] - g1[2], k[3] - g1[3]
    local n = ax * by - ay * bx
    local g = abs(n) > 1e-12 and (az * by - ay * bz) / n * sc * 0.25 or 0
    local a, b, c = wavecolor(C, u)
    a, b, c = a + g, b + g, c + g
    local cl = function(x) return fmt(max(0, min(1, x)), 3) end
    T.out:emit(("\\definecolor{wvquad}{rgb}{%s,%s,%s}"):format(cl(a), cl(b), cl(c)))
    T.out:poly(st, { pos(e), pos(g1), pos(h), pos(k) }, true)
  end
end
end
