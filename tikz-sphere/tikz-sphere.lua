-- tikz-sphere.lua -- Rechenkern fuer tikz-sphere (spaerische Geometrie mit TikZ)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Wird von tikz-sphere.sty aufgerufen: unter LuaLaTeX per dofile, unter
-- pdfLaTeX per "texlua" (-shell-escape). Das Ergebnis ist eine .tex-Datei mit
-- fertigem TikZ-Code, die tikz-sphere.sty einliest (Cache mit MD5-Pruefung).

local S = {}
S.version = "0.1"

local sin, cos, sqrt, abs = math.sin, math.cos, math.sqrt, math.abs
local floor, ceil, max, min, pi = math.floor, math.ceil, math.max, math.min, math.pi
local rad, deg = pi / 180, 180 / pi
local function atan2(y, x) return math.atan(y, x) end
local function clamp(x) if x > 1 then return 1 elseif x < -1 then return -1 end return x end
local function acosd(x) return math.acos(clamp(x)) * deg end
local function asind(x) return math.asin(clamp(x)) * deg end

-- ---------------------------------------------------------------- Vektoren
local function vec(x, y, z) return { x, y, z } end
local function dot(a, b) return a[1] * b[1] + a[2] * b[2] + a[3] * b[3] end
local function cross(a, b)
  return { a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1] }
end
local function add(a, b) return { a[1] + b[1], a[2] + b[2], a[3] + b[3] } end
local function sub(a, b) return { a[1] - b[1], a[2] - b[2], a[3] - b[3] } end
local function mul(s, a) return { s * a[1], s * a[2], s * a[3] } end
local function lin(s, a, t, b) return { s * a[1] + t * b[1], s * a[2] + t * b[2], s * a[3] + t * b[3] } end
local function len(a) return sqrt(dot(a, a)) end
local function unit(a)
  local l = len(a)
  if l < 1e-12 then return nil end
  return { a[1] / l, a[2] / l, a[3] / l }
end
local function angle(a, b) return acosd(dot(a, b) / (len(a) * len(b))) end
-- ein beliebiger Einheitsvektor senkrecht zu a
local function perp(a)
  local t = abs(a[1]) < 0.9 and vec(1, 0, 0) or vec(0, 1, 0)
  return unit(sub(t, mul(dot(t, a), a)))
end
-- Tangentenrichtung in a zum Punkt b (Grosskreis)
local function tangent(a, b)
  return unit(sub(b, mul(dot(a, b), a)))
end
-- Drehung von a um die Einheitsachse k um t Grad (Rodrigues)
local function rotate(a, k, t)
  local c, s = cos(t * rad), sin(t * rad)
  local kxa = cross(k, a)
  return add(add(mul(c, a), mul(s, kxa)), mul(dot(k, a) * (1 - c), k))
end

-- ---------------------------------------------------------------- Zahlen
-- Ausdruecke werden in Lua ausgewertet, Winkelfunktionen in Grad.
local numenv = {
  sin = function(x) return sin(x * rad) end, cos = function(x) return cos(x * rad) end,
  tan = function(x) return math.tan(x * rad) end,
  asin = function(x) return asind(x) end, acos = function(x) return acosd(x) end,
  atan = function(y, x) return x and atan2(y, x) * deg or math.atan(y) * deg end,
  sqrt = sqrt, abs = abs, exp = math.exp, ln = math.log, log = math.log,
  pi = pi, e = math.exp(1), floor = floor, ceil = ceil, min = min, max = max,
  rad = function(x) return x * rad end, deg = function(x) return x * deg end,
}
local function num(s)
  if type(s) == "number" then return s end
  if s == nil or s == "" then return nil end
  local f, err = load("return " .. s, "Zahl", "t", numenv)
  if not f then error("tikz-sphere: Ausdruck '" .. s .. "' nicht lesbar: " .. err) end
  local ok, v = pcall(f)
  if not ok or type(v) ~= "number" then
    error("tikz-sphere: Ausdruck '" .. s .. "' ergibt keine Zahl")
  end
  return v
end
S.num = num

local function fmt(v) return string.format("%.4f", v):gsub("0+$", ""):gsub("%.$", "") end
local function warn(msg)
  if texio and texio.write_nl then texio.write_nl("tikz-sphere Warnung: " .. msg)
  else io.stderr:write("tikz-sphere Warnung: " .. msg .. "\n") end
end

-- ---------------------------------------------------------------- Bezugssysteme
local function newframe(p, zero, left)
  local e1 = unit(sub(zero, mul(dot(zero, p), p))) or perp(p)
  local e2 = cross(p, e1)
  if left then e2 = mul(-1, e2) end
  return { p = p, e1 = e1, e2 = e2, left = left }
end
local function fpoint(f, lon, lat)
  local cl = cos(lat * rad)
  return add(add(mul(cl * cos(lon * rad), f.e1), mul(cl * sin(lon * rad), f.e2)), mul(sin(lat * rad), f.p))
end
local function fcoords(f, x)
  local lon = atan2(dot(x, f.e2), dot(x, f.e1)) * deg
  if lon < 0 then lon = lon + 360 end
  return lon, asind(dot(x, f.p))
end

-- ---------------------------------------------------------------- Kreise
-- Kreis um den Mittelpunkt c mit Winkelradius r; Startrichtung e1
local function circle(c, r, e1)
  e1 = e1 or perp(c)
  local e2 = cross(c, e1)
  local cr, sr = cos(r * rad), sin(r * rad)
  return function(t)
    local ct, st = cos(t * rad), sin(t * rad)
    return { cr * c[1] + sr * (ct * e1[1] + st * e2[1]),
             cr * c[2] + sr * (ct * e1[2] + st * e2[2]),
             cr * c[3] + sr * (ct * e1[3] + st * e2[3]) }
  end, e1, e2
end
local function sample(f, t0, t1, step)
  local n = max(2, ceil(abs(t1 - t0) / (step or 2)))
  local pts = {}
  for i = 0, n do pts[#pts + 1] = f(t0 + (t1 - t0) * i / n) end
  return pts
end
-- Winkel von x um den Mittelpunkt c, gemessen ab e1 gegen den Uhrzeigersinn
local function circangle(x, e1, e2)
  local t = atan2(dot(x, e2), dot(x, e1)) * deg
  if t < 0 then t = t + 360 end
  return t
end
-- Schnitt zweier Kreise (Mittelpunkt, Winkelradius)
local function cinter(c1, r1, c2, r2)
  local d = dot(c1, c2)
  if abs(d) > 1 - 1e-12 then return nil end
  local h1, h2 = cos(r1 * rad), cos(r2 * rad)
  local a = (h1 - d * h2) / (1 - d * d)
  local b = (h2 - d * h1) / (1 - d * d)
  local base = lin(a, c1, b, c2)
  local n = cross(c1, c2)
  local t2 = (1 - dot(base, base)) / dot(n, n)
  if t2 < -1e-12 then return nil end
  local t = sqrt(max(0, t2))
  return add(base, mul(t, n)), sub(base, mul(t, n))
end

-- ---------------------------------------------------------------- Projektion
local function newview(P)
  local az, el = num(P.view[1]), num(P.view[2])
  local V = {}
  V.v = vec(cos(el * rad) * cos(az * rad), cos(el * rad) * sin(az * rad), sin(el * rad))
  V.r = vec(-sin(az * rad), cos(az * rad), 0)
  V.u = cross(V.v, V.r)
  V.R = num(P.radius) or 3
  V.central = (P.projection == "central")
  V.d = num(P.distance) or 5
  if V.d <= 1.05 then V.d = 1.05 end
  V.h = V.central and 1 / V.d or 0   -- sichtbar: p.v >= h
  function V.proj(p)
    if V.central then
      local k = V.d / (V.d - dot(p, V.v))
      return V.R * k * dot(p, V.r), V.R * k * dot(p, V.u)
    end
    return V.R * dot(p, V.r), V.R * dot(p, V.u)
  end
  function V.depth(p) return dot(p, V.v) - V.h end
  return V
end

-- ---------------------------------------------------------------- Ausgabe
local Out = {}
Out.__index = Out
local function newout(V)
  return setmetatable({ V = V, layers = {}, coords = {}, values = {}, obst = {},
    labels = {}, placed = {}, defs = {} }, Out)
end
local LAYERS = { "backfill", "back", "backdots", "backlabels", "plane", "sphere", "frontfill",
  "front", "dots", "labels", "top" }
function Out:add(layer, s)
  local L = self.layers[layer]
  if not L then L = {}; self.layers[layer] = L end
  L[#L + 1] = s
end
function Out:pt(p)
  local x, y = self.V.proj(p)
  return "(" .. fmt(x) .. "," .. fmt(y) .. ")"
end
function Out:obstacle(p, w)
  local x, y = self.V.proj(p)
  self.obst[#self.obst + 1] = { x, y, w }
end

-- Stilnamen: Stil n aus TeX heisst "geo@s<n>"
local function st(n, extra)
  local s = n and ("geo@s" .. n) or ""
  if extra then s = (s ~= "" and (s .. ",") or "") .. extra end
  return s
end

-- Polylinie (Punkte auf der Kugel) zerlegen: vorne/hinten, ober-/unterhalb
-- einer Schnittebene (Pol cut). o = { style=, cut=, cutstyle=, back=, force= }
function Out:curve(pts, o)
  local V = self.V
  local cut = o.cut
  local function cls(p)
    local front = o.force or V.depth(p) >= 0
    local above = (not cut) or dot(p, cut) >= 0
    return front, above
  end
  local function split(a, b, fa, fb)
    -- Teilungspunkt zwischen a und b fuer die Funktionswerte fa, fb (Vorzeichenwechsel)
    local t = fa / (fa - fb)
    return unit(lin(1 - t, a, t, b)) or a
  end
  -- Teilstuecke sammeln
  local runs, cur, ckey = {}, nil, nil
  local function key(front, above) return (front and "f" or "b") .. (above and "a" or "u") end
  local function push(p, k)
    if k ~= ckey then
      if cur and #cur > 1 then runs[#runs + 1] = { key = ckey, pts = cur } end
      cur, ckey = { cur[#cur] }, k
    end
    if cur[#cur] ~= p then cur[#cur + 1] = p end
  end
  local prev, pf, pa
  for i, p in ipairs(pts) do
    local f, a = cls(p)
    if prev then
      -- Wechsel innerhalb des Segments aufloesen (bis zu zwei Wechsel)
      local events = {}
      if f ~= pf and not o.force then
        local da, db = V.depth(prev), V.depth(p)
        events[#events + 1] = { t = da / (da - db), kind = "f" }
      end
      if cut and a ~= pa then
        local ca, cb = dot(prev, cut), dot(p, cut)
        events[#events + 1] = { t = ca / (ca - cb), kind = "a" }
      end
      table.sort(events, function(x, y) return x.t < y.t end)
      local ff, aa = pf, pa
      for _, ev in ipairs(events) do
        local q = unit(lin(1 - ev.t, prev, ev.t, p)) or p
        if cur[#cur] ~= q then cur[#cur + 1] = q end
        if ev.kind == "f" then ff = not ff else aa = not aa end
        push(q, key(ff, aa))
      end
      push(p, key(f, a))
    else
      cur, ckey = { p }, key(f, a)
    end
    prev, pf, pa = p, f, a
  end
  if cur and #cur > 1 then runs[#runs + 1] = { key = ckey, pts = cur } end
  -- ausgeben
  for _, run in ipairs(runs) do
    local front, above = run.key:sub(1, 1) == "f", run.key:sub(2, 2) == "a"
    local style = o.style
    local skip = false
    if not above then
      if o.cutstyle == "none" then skip = true
      elseif o.cutstyle then style = o.cutstyle end
    end
    if not front and not o.back then skip = true end
    if not skip then
      local b = {}
      for i, p in ipairs(run.pts) do
        b[#b + 1] = self:pt(p)
        if i % 2 == 1 then self:obstacle(p, (front and 1 or 0.25) * (o.weight or 1)) end
      end
      local stl = (style == o.style) and st(o.style) or style
      if not front then stl = (stl ~= "" and stl .. "," or "") .. "geo back" end
      self:add(front and (o.layer or "front") or "back",
        "\\draw[" .. stl .. "] " .. table.concat(b, "--") .. ";")
    end
  end
end

-- Flaeche (geschlossener Polygonzug auf der Kugel) vorne/hinten fuellen
function Out:fill(ring, style)
  local V = self.V
  local cc = V.h          -- Silhouettenkreis: Mittelpunkt v, Radius acos(h)
  local function clip(sign)
    local res, n = {}, #ring
    local exitp
    local function inside(p) return sign * V.depth(p) >= 0 end
    local function silarc(a, b)
      -- Bogen auf dem Silhouettenkreis von a nach b (kurzer Weg)
      local f, e1, e2 = circle(V.v, acosd(cc), unit(sub(a, mul(dot(a, V.v), V.v))))
      local tb = circangle(b, e1, e2)
      if tb > 180 then tb = tb - 360 end
      local pts = sample(f, 0, tb, 3)
      for i = 2, #pts - 1 do res[#res + 1] = pts[i] end
    end
    local firstentry, pending
    for i = 1, n do
      local a, b = ring[i], ring[i % n + 1]
      local ia, ib = inside(a), inside(b)
      if ia then res[#res + 1] = a end
      if ia ~= ib then
        local da, db = V.depth(a), V.depth(b)
        local t = da / (da - db)
        local q = unit(lin(1 - t, a, t, b)) or a
        if ia then -- verlassen
          res[#res + 1] = q
          pending = q
        else       -- eintreten
          if pending then silarc(pending, q); pending = nil
          else firstentry = q end
          res[#res + 1] = q
        end
      end
    end
    if pending and firstentry then silarc(pending, firstentry) end
    return res
  end
  for _, side in ipairs({ 1, -1 }) do
    local poly = clip(side)
    if #poly >= 3 then
      local b = {}
      for _, p in ipairs(poly) do b[#b + 1] = self:pt(p) end
      local stl = st(style)
      if side < 0 then stl = stl .. ",geo back fill" end
      self:add(side > 0 and "frontfill" or "backfill",
        "\\fill[" .. stl .. "] " .. table.concat(b, "--") .. "--cycle;")
    end
  end
end

-- ---------------------------------------------------------------- Beschriftung
local DIRS = { 0, 45, 90, 135, 180, 225, 270, 315, 22.5, 67.5, 112.5, 157.5, 202.5, 247.5, 292.5, 337.5 }
local NAMED = {
  right = 0, ["above right"] = 45, above = 90, ["above left"] = 135, left = 180,
  ["below left"] = 225, below = 270, ["below right"] = 315,
}
function Out:place(L)
  -- L = { x, y, w, h (cm, inkl. Rand), pos = nil|Winkel|"center", gap, pref }
  local gap = L.gap or 0.08
  local function box(dirdeg, extra)
    local c, s = cos(dirdeg * rad), sin(dirdeg * rad)
    -- Abstand so, dass die Box ausserhalb eines Kreises mit Radius gap liegt
    local dx = c * (gap + extra) + c * L.w / 2
    local dy = s * (gap + extra) + s * L.h / 2
    return L.x + dx, L.y + dy
  end
  if L.pos == "center" then return L.x, L.y end
  if L.pos then return box(L.pos, 0) end
  local best, bx, by = math.huge, L.x, L.y
  for _, extra in ipairs({ 0, 0.15, 0.35 }) do
    for _, d in ipairs(DIRS) do
      local cx, cy = box(d, extra)
      local x0, x1, y0, y1 = cx - L.w / 2, cx + L.w / 2, cy - L.h / 2, cy + L.h / 2
      local cost = 0
      for _, o in ipairs(self.obst) do
        if o[1] > x0 and o[1] < x1 and o[2] > y0 and o[2] < y1 then cost = cost + o[3] end
      end
      for _, q in ipairs(self.placed) do
        local ox = min(x1, q[2]) - max(x0, q[1])
        local oy = min(y1, q[4]) - max(y0, q[3])
        if ox > 0 and oy > 0 then cost = cost + 100 * ox * oy / (L.w * L.h) + 20 end
      end
      local diff = abs(((d - (L.pref or d)) + 180) % 360 - 180)
      cost = cost + diff / 90 + extra * 4
      if cost < best then best, bx, by = cost, cx, cy end
    end
    if best < 0.6 then break end
  end
  return bx, by
end
function Out:label(p, o, scale)
  local V = self.V
  local x, y = V.proj(scale and mul(scale, p) or p)
  local front = V.depth(p) >= 0
  local pos = o.pos
  if pos and NAMED[pos] then pos = NAMED[pos] elseif pos and pos ~= "center" then pos = num(pos) end
  local pref = o.pref and num(o.pref)
  if not pref then
    local cx, cy = V.proj({ 0, 0, 0 })
    pref = (abs(x - cx) + abs(y - cy) > 1e-6) and atan2(y - cy, x - cx) * deg or 90
  end
  local L = { x = x, y = y, w = (num(o.w) or 0.5) + 0.1, h = (num(o.h) or 0.3) + 0.1,
    pos = pos, pref = pref, gap = num(o.gap) }
  local cx, cy = self:place(L)
  self.placed[#self.placed + 1] = { cx - L.w / 2, cx + L.w / 2, cy - L.h / 2, cy + L.h / 2 }
  local stl = "geo label," .. st(o.style)
  if not front and not o.force then stl = stl .. ",geo back label" end
  self:add(front and "labels" or "backlabels",
    "\\node[" .. stl .. ",anchor=center] at (" .. fmt(cx) .. "," .. fmt(cy) .. ") {\\geo@T{" .. o.text .. "}};")
end

function Out:write(file, hash)
  local f = assert(io.open(file, "w"))
  f:write("\\geocachedhash{" .. hash .. "}%\n")
  for _, d in ipairs(self.defs) do f:write(d, "\n") end
  f:write("\\coordinate (geo-O) at (0,0);\n")
  for _, c in ipairs(self.coords) do f:write(c, "\n") end
  for _, name in ipairs(LAYERS) do
    for _, s in ipairs(self.layers[name] or {}) do f:write(s, "\n") end
  end
  f:write("\\endinput\n")
  f:close()
end

-- ---------------------------------------------------------------- Szene
function S.run(P)
  local V = newview(P)
  local out = newout(V)
  local pts, frames = {}, {}
  local digits = num(P.digits) or 2
  frames.world = newframe(vec(0, 0, 1), vec(1, 0, 0), false)

  local function getp(name, op)
    local p = pts[name]
    if not p then
      warn("Punkt '" .. tostring(name) .. "' unbekannt (" .. (op or "?") .. ")")
    end
    return p
  end
  local function getf(name)
    local f = frames[name or "world"]
    if not f then warn("Bezugssystem '" .. tostring(name) .. "' unbekannt"); f = frames.world end
    return f
  end
  local function setval(name, v)
    local r = string.format("%." .. digits .. "f", v)
    out.defs[#out.defs + 1] = "\\expandafter\\gdef\\csname geo@val@" .. name .. "\\endcsname{" .. r .. "}%"
    out.defs[#out.defs + 1] = "\\expandafter\\gdef\\csname geo@raw@" .. name .. "\\endcsname{" ..
      string.format("%.10g", v) .. "}%"
  end
  local function copts(o)
    return { style = o.style, cut = o.cut and getp(o.cut, "cut"), cutstyle = o.cutstyle,
      back = (o.back == nil) and P.hidden or o.back, layer = o.layer,
      weight = o.weight and num(o.weight) }
  end
  -- Innenwinkel in b zwischen den Grosskreisen nach a und c
  local function vangle(a, b, c)
    local ta, tc = tangent(b, a), tangent(b, c)
    if not ta or not tc then return 0 end
    return acosd(dot(ta, tc))
  end

  local H = {}
  -- Bezugssystem: pole, zero (Punktnamen), left
  function H.frame(o)
    local p, z = getp(o.pole, "frame"), getp(o.zero, "frame")
    if p and z then frames[o.name] = newframe(p, z, o.left) end
  end
  function H.point(o)
    if o.xyz then
      local v = unit(vec(num(o.xyz[1]), num(o.xyz[2]), num(o.xyz[3])))
      if v then pts[o.name] = v end
    else
      pts[o.name] = fpoint(getf(o.frame), num(o.lon), num(o.lat))
    end
  end
  function H.antipode(o) local a = getp(o.a, "antipode"); if a then pts[o.name] = mul(-1, a) end end
  function H.midpoint(o)
    local a, b = getp(o.a, "midpoint"), getp(o.b, "midpoint")
    if a and b then pts[o.name] = unit(add(a, b)) or a end
  end
  function H.pole(o)
    local a, b = getp(o.a, "pole"), getp(o.b, "pole")
    if a and b then pts[o.name] = unit(cross(a, b)) end
  end
  function H.inter(o)
    local a, b, c, d = getp(o.a), getp(o.b), getp(o.c), getp(o.d)
    if not (a and b and c and d) then return end
    local x = unit(cross(cross(a, b), cross(c, d)))
    if not x then warn("Grosskreise fallen zusammen"); return end
    pts[o.name] = x; if o.name2 then pts[o.name2] = mul(-1, x) end
  end
  function H.cinter(o)
    local c1, c2 = getp(o.c1), getp(o.c2)
    if not (c1 and c2) then return end
    local x, y = cinter(c1, num(o.r1), c2, num(o.r2))
    if not x then warn("Kreise um " .. o.c1 .. " und " .. o.c2 .. " schneiden sich nicht"); return end
    pts[o.name] = x; if o.name2 then pts[o.name2] = y end
  end
  function H.onarc(o)
    local a, b = getp(o.a), getp(o.b)
    if not (a and b) then return end
    local w = angle(a, b)
    local t = num(o.t)
    local f = circle(unit(cross(a, b)) or perp(a), 90, a)
    pts[o.name] = f(w * t)
  end
  function H.dest(o)
    local a = getp(o.a, "destination")
    if not a then return end
    local f = getf(o.frame)
    local n = tangent(a, f.p) or perp(a)
    local e = cross(n, a)
    if f.left then e = mul(-1, e) end
    local b, s = num(o.bearing), num(o.dist)
    local dir = lin(cos(b * rad), n, sin(b * rad), e)
    pts[o.name] = lin(cos(s * rad), a, sin(s * rad), dir)
  end
  function H.rotate(o)
    local a, k = getp(o.a), getp(o.axis)
    if a and k then pts[o.name] = rotate(a, k, num(o.angle)) end
  end
  function H.foot(o)   -- Lotfusspunkt von a auf den Grosskreis mit Pol k
    local a, k = getp(o.a), getp(o.pole)
    if a and k then
      local f = unit(sub(a, mul(dot(a, k), k)))
      if f then pts[o.name] = f else warn("Lotfusspunkt von " .. o.a .. " unbestimmt") end
    end
  end
  function H.polar(o)
    local a, b, c = getp(o.a), getp(o.b), getp(o.c)
    if not (a and b and c) then return end
    local s = dot(cross(a, b), c) >= 0 and 1 or -1
    pts[o.n1] = unit(mul(s, cross(b, c)))
    pts[o.n2] = unit(mul(s, cross(c, a)))
    pts[o.n3] = unit(mul(s, cross(a, b)))
  end
  -- Zeichnen
  function H.great(o)
    local c
    if o.pole then c = getp(o.pole) else
      local a, b = getp(o.a), getp(o.b); if not (a and b) then return end
      c = unit(cross(a, b))
    end
    if not c then return end
    local f = circle(c, 90)
    out:curve(sample(f, 0, 360, 2), copts(o))
  end
  function H.arc(o)
    local a, b = getp(o.a), getp(o.b)
    if not (a and b) then return end
    local c = unit(cross(a, b)) or perp(a)
    local w = angle(a, b)
    local f = circle(c, 90, a)
    out:curve(sample(f, 0, o.major and (w - 360) or w, 2), copts(o))
  end
  function H.circle(o)
    local c = getp(o.c)
    if not c then return end
    local r = num(o.r)
    local f = circle(c, r)
    out:curve(sample(f, 0, 360, 2), copts(o))
  end
  function H.carc(o)   -- Bogen um c von a nach b (gegen den Uhrzeigersinn, cw: im Uhrzeigersinn)
    local c, a, b = getp(o.c), getp(o.a), getp(o.b)
    if not (c and a and b) then return end
    local e1 = tangent(c, a) or perp(c)
    local r = angle(c, a)
    local f, _, e2 = circle(c, r, e1)
    local tb = circangle(b, e1, e2)
    if o.short then
      if tb > 180 then tb = tb - 360 end
    elseif o.cw then tb = tb - 360 end
    out:curve(sample(f, 0, tb, 2), copts(o))
  end
  function H.meridian(o)
    local f, lon = getf(o.frame), num(o.lon)
    out:curve(sample(function(t) return fpoint(f, lon, t) end, num(o.lat1), num(o.lat2), 2), copts(o))
  end
  function H.parallel(o)
    local f, lat = getf(o.frame), num(o.lat)
    out:curve(sample(function(t) return fpoint(f, t, lat) end, num(o.lon1), num(o.lon2), 2), copts(o))
  end
  function H.grid(o)
    local f = getf(o.frame)
    local dlon, dlat = num(o.lonstep), num(o.latstep)
    local co = copts(o)
    co.weight = co.weight or 0.15
    local lon = 0
    while lon < 360 - 1e-9 do
      if not (o.skipzero and abs(lon) < 1e-9) then
        out:curve(sample(function(t) return fpoint(f, lon, t) end, -90, 90, 2), co)
      end
      lon = lon + dlon
    end
    local lat = dlat
    while lat < 90 - 1e-9 do
      for _, s in ipairs({ 1, -1 }) do
        out:curve(sample(function(t) return fpoint(f, t, s * lat) end, 0, 360, 2), co)
      end
      lat = lat + dlat
    end
    if o.equator then out:curve(sample(function(t) return fpoint(f, t, 0) end, 0, 360, 2), co) end
  end
  function H.sphere(o)
    -- Umriss = Kreis um v mit Radius acos(h); Flaeche als Scheibe
    local f = circle(V.v, acosd(V.h), V.u)
    local ring = sample(f, 0, 360, 2)
    local b = {}
    for _, p in ipairs(ring) do b[#b + 1] = out:pt(p) end
    local path = table.concat(b, "--") .. "--cycle"
    if o.shade then out:add("sphere", "\\path[geo sphere," .. st(o.style) .. "] " .. path .. ";") end
    if o.outline then out:add("front", "\\draw[geo outline] " .. path .. ";") end
  end
  function H.disc(o)   -- ebene Kreisscheibe (Schnitt der Kugel mit einer Ebene)
    local c = getp(o.c)
    if not c then return end
    local ring = sample(circle(c, num(o.r) or 90), 0, 360, 3)
    local b = {}
    for _, p in ipairs(ring) do b[#b + 1] = out:pt(p) end
    out:add(o.layer or "plane", "\\fill[" .. st(o.style) .. "] " .. table.concat(b, "--") .. "--cycle;")
  end
  function H.polygon(o)
    local list = {}
    for _, n in ipairs(o.pts) do local p = getp(n, "polygon"); if not p then return end; list[#list + 1] = p end
    local n = #list
    local ring = {}
    local last = o.closed and n or n - 1
    for i = 1, last do
      local a, b = list[i], list[i % n + 1]
      local c = unit(cross(a, b)) or perp(a)
      local seg = sample(circle(c, 90, a), 0, angle(a, b), 2)
      for j = 1, #seg - 1 do ring[#ring + 1] = seg[j] end
      if not o.closed and i == last then ring[#ring + 1] = seg[#seg] end
    end
    if o.fill and o.closed then out:fill(ring, o.fill) end
    if o.draw ~= false then
      if o.closed then ring[#ring + 1] = ring[1] end
      out:curve(ring, copts(o))
    end
  end
  function H.angle(o)
    local a, b, c = getp(o.a), getp(o.b), getp(o.c)
    if not (a and b and c) then return end
    local r = num(o.r) or 8
    local ta, tc = tangent(b, a), tangent(b, c)
    if not (ta and tc) then return end
    local f, e1, e2 = circle(b, r, ta)
    local tb = circangle(lin(cos(r * rad), b, sin(r * rad), tc), e1, e2)
    if tb > 180 then tb = tb - 360 end
    if o.fill then
      local ring = { b }
      for _, p in ipairs(sample(f, 0, tb, 2)) do ring[#ring + 1] = p end
      out:fill(ring, o.fill)
    end
    out:curve(sample(f, 0, tb, 2), copts(o))
    if o.text then
      local m = f(tb / 2)
      local lp = lin(cos((num(o.labelr) or 2.1 * r) * rad), b,
        sin((num(o.labelr) or 2.1 * r) * rad), tangent(b, m) or ta)
      out:label(lp, { text = o.text, w = o.w, h = o.h, style = o.lstyle, pos = "center" })
    end
  end
  function H.dot(o)
    for _, n in ipairs(o.pts) do
      local p = getp(n, "dot")
      if p then
        local front = V.depth(p) >= 0
        out:add(front and "dots" or "backdots", "\\node[geo dot," .. st(o.style) ..
          (front and "" or ",geo back dot") .. "] at " .. out:pt(p) .. " {};")
        out:obstacle(p, front and 3 or 1)
      end
    end
  end
  function H.label(o)
    local p
    if o.b then -- Beschriftung in der Mitte des Bogens a-b
      local a, b = getp(o.a), getp(o.b)
      if not (a and b) then return end
      p = unit(add(a, b)) or a
    else
      p = getp(o.a, "label")
    end
    if p then out:label(p, o, num(o.scale)) end
  end
  function H.coord(o)
    local p = getp(o.a, "coordinate")
    if p then
      local s = num(o.scale) or 1
      local x, y = V.proj(mul(s, p))
      out.coords[#out.coords + 1] = "\\coordinate (geo-" .. o.name .. ") at (" .. fmt(x) .. "," .. fmt(y) .. ");"
      if s ~= 1 then
        out:obstacle(mul(s, p), 2)
        -- Strahl vom Mittelpunkt als Hindernis
        for i = 1, 9 do out:obstacle(mul(s * i / 10, p), 1) end
      end
    end
  end
  function H.tikz(o) out:add(o.layer or "top", "\\geo@K{" .. o.id .. "}") end
  -- Messen
  function H.dist(o)
    local a, b = getp(o.a), getp(o.b)
    if a and b then setval(o.name, angle(a, b)) end
  end
  function H.angleval(o)
    local a, b, c = getp(o.a), getp(o.b), getp(o.c)
    if a and b and c then setval(o.name, vangle(a, b, c)) end
  end
  local function polyexcess(list)
    local n, s = #list, 0
    for i = 1, n do
      s = s + vangle(list[(i - 2) % n + 1], list[i], list[i % n + 1])
    end
    return s - (n - 2) * 180
  end
  function H.area(o)
    local list = {}
    for _, n in ipairs(o.pts) do local p = getp(n); if not p then return end; list[#list + 1] = p end
    local E = polyexcess(list)
    setval(o.name, E)
    setval(o.name .. "-sr", E * rad)
    setval(o.name .. "-R", E * rad * V.R * V.R)
  end
  function H.coords(o)
    local a = getp(o.a)
    if a then
      local lon, lat = fcoords(getf(o.frame), a)
      setval(o.name .. "-lon", lon); setval(o.name .. "-lat", lat)
    end
  end
  function H.tridata(o)
    local A, B, C = getp(o.a), getp(o.b), getp(o.c)
    if not (A and B and C) then return end
    local n = o.name
    local a, b, c = angle(B, C), angle(C, A), angle(A, B)
    local al, be, ga = vangle(B, A, C), vangle(A, B, C), vangle(A, C, B)
    setval(n .. "-a", a); setval(n .. "-b", b); setval(n .. "-c", c)
    setval(n .. "-alpha", al); setval(n .. "-beta", be); setval(n .. "-gamma", ga)
    local E = al + be + ga - 180
    setval(n .. "-excess", E); setval(n .. "-perimeter", a + b + c)
    setval(n .. "-sr", E * rad); setval(n .. "-R", E * rad * V.R * V.R)
  end

  for i, o in ipairs(P.ops or {}) do
    local h = H[o[1]]
    if not h then warn("unbekannte Operation " .. tostring(o[1]))
    else
      local ok, err = pcall(h, o)
      if not ok then warn("Fehler in Schritt " .. i .. " (" .. o[1] .. "): " .. tostring(err)) end
    end
  end
  -- Koordinaten aller Punkte
  local names = {}
  for k in pairs(pts) do names[#names + 1] = k end
  table.sort(names)
  for _, k in ipairs(names) do
    local x, y = V.proj(pts[k])
    table.insert(out.coords, 1, "\\coordinate (geo-" .. k .. ") at (" .. fmt(x) .. "," .. fmt(y) .. ");")
  end
  out:write(P.outfile, P.hash)
end

-- ---------------------------------------------------------------- Dreiecksaufloesung
-- Gegeben: drei der Groessen a, b, c, alpha, beta, gamma (Grad).
-- Liefert eine Liste von Loesungen { a=, b=, c=, alpha=, beta=, gamma= }.
local function sss(a, b, c)
  local function ang(x, y, z) -- Winkel gegenueber x
    return acosd((cos(x * rad) - cos(y * rad) * cos(z * rad)) / (sin(y * rad) * sin(z * rad)))
  end
  return { ang(a, b, c), ang(b, c, a), ang(c, a, b) }
end
local function aaa(A, B, C)
  local function side(x, y, z)
    return acosd((cos(x * rad) + cos(y * rad) * cos(z * rad)) / (sin(y * rad) * sin(z * rad)))
  end
  return { side(A, B, C), side(B, C, A), side(C, A, B) }
end
-- Napier: aus a, b, alpha, beta -> c, gamma
local function napier(a, b, A, B)
  local tc = math.tan((a + b) / 2 * rad) * cos((A + B) / 2 * rad) / cos((A - B) / 2 * rad)
  local c = 2 * math.atan(tc) * deg
  if c < 0 then c = c + 360 end
  local cg = math.tan((A + B) / 2 * rad) * cos((a + b) / 2 * rad) / cos((a - b) / 2 * rad)
  local g = 2 * math.atan(1 / cg) * deg
  if g < 0 then g = g + 360 end
  return c, g
end
local function solve_canon(kind, x, y, z)
  -- liefert Listen von {s1,s2,s3,A1,A2,A3}
  if kind == "SSS" then
    local A = sss(x, y, z); return { { x, y, z, A[1], A[2], A[3] } }
  elseif kind == "AAA" then
    local s = aaa(x, y, z); return { { s[1], s[2], s[3], x, y, z } }
  elseif kind == "SAS" then -- s2=x, s3=y, A1=z
    local s1 = acosd(cos(x * rad) * cos(y * rad) + sin(x * rad) * sin(y * rad) * cos(z * rad))
    local A = sss(s1, x, y); return { { s1, x, y, A[1], A[2], A[3] } }
  elseif kind == "ASA" then -- A2=x, A3=y, s1=z
    local A1 = acosd(-cos(x * rad) * cos(y * rad) + sin(x * rad) * sin(y * rad) * cos(z * rad))
    local s = aaa(A1, x, y); return { { s[1], s[2], s[3], A1, x, y } }
  elseif kind == "SSA" or kind == "AAS" then
    local res = {}
    if kind == "SSA" then -- s1=x, s2=y, A1=z -> A2
      local sB = sin(y * rad) * sin(z * rad) / sin(x * rad)
      if abs(sB) <= 1 + 1e-12 then
        local B0 = asind(sB)
        for _, B in ipairs({ B0, 180 - B0 }) do
          local c, g = napier(x, y, z, B)
          res[#res + 1] = { x, y, c, z, B, g }
        end
      end
    else -- A1=x, A2=y, s1=z -> s2
      local sb = sin(z * rad) * sin(y * rad) / sin(x * rad)
      if abs(sb) <= 1 + 1e-12 then
        local b0 = asind(sb)
        for _, b in ipairs({ b0, 180 - b0 }) do
          local c, g = napier(z, b, x, y)
          res[#res + 1] = { z, b, c, x, y, g }
        end
      end
    end
    return res
  end
end
local function valid(t)
  for i = 1, 6 do if not (t[i] > 1e-9 and t[i] < 180 - 1e-9) or t[i] ~= t[i] then return false end end
  -- Kosinussatz pruefen
  for i = 1, 3 do
    local j, k = i % 3 + 1, (i + 1) % 3 + 1
    local lhs = cos(t[i] * rad)
    local rhs = cos(t[j] * rad) * cos(t[k] * rad) + sin(t[j] * rad) * sin(t[k] * rad) * cos(t[i + 3] * rad)
    if abs(lhs - rhs) > 1e-7 then return false end
  end
  return true
end
function S.solve(G)
  local keys = { "a", "b", "c", "alpha", "beta", "gamma" }
  local given = {}
  for i, k in ipairs(keys) do if G[k] and G[k] ~= "" then given[i] = num(G[k]) end end
  local perms = { { 1, 2, 3 }, { 2, 3, 1 }, { 3, 1, 2 }, { 1, 3, 2 }, { 3, 2, 1 }, { 2, 1, 3 } }
  local patterns = {
    { "SSS", { 1, 2, 3 } }, { "AAA", { 4, 5, 6 } }, { "SAS", { 2, 3, 4 } },
    { "ASA", { 5, 6, 1 } }, { "SSA", { 1, 2, 4 } }, { "AAS", { 4, 5, 1 } },
  }
  local count = 0
  for _ in pairs(given) do count = count + 1 end
  if count ~= 3 then error("tikz-sphere: genau drei Groessen angeben") end
  for _, perm in ipairs(perms) do
    -- kanonischer Index i entspricht urspruenglichem Index perm[i] (Seiten) bzw. perm[i]+3
    local function orig(ci) if ci <= 3 then return perm[ci] else return perm[ci - 3] + 3 end end
    for _, pat in ipairs(patterns) do
      local ok = true
      local vals = {}
      for j, ci in ipairs(pat[2]) do
        local v = given[orig(ci)]
        if v == nil then ok = false break end
        vals[j] = v
      end
      if ok then
        local sols = {}
        for _, t in ipairs(solve_canon(pat[1], vals[1], vals[2], vals[3]) or {}) do
          if valid(t) then
            local r = {}
            for ci = 1, 6 do r[keys[orig(ci)]] = t[ci] end
            sols[#sols + 1] = r
          end
        end
        return sols, pat[1]
      end
    end
  end
  error("tikz-sphere: Kombination der Angaben nicht erkannt")
end
function S.runsolve(G)
  local ok, sols, kind = pcall(S.solve, G)
  local f = assert(io.open(G.outfile, "w"))
  f:write("\\geocachedhash{" .. G.hash .. "}%\n")
  local digits = num(G.digits) or 2
  local function def(n, v, int)
    f:write("\\expandafter\\gdef\\csname geo@val@" .. n .. "\\endcsname{" ..
      (int and tostring(v) or string.format("%." .. digits .. "f", v)) .. "}%\n")
    f:write("\\expandafter\\gdef\\csname geo@raw@" .. n .. "\\endcsname{" ..
      string.format("%.10g", v) .. "}%\n")
  end
  if not ok then
    f:write("\\PackageWarning{tikz-sphere}{" .. tostring(sols):gsub("[\\{}]", "") .. "}%\n")
    def(G.name .. "-solutions", 0, true)
  else
    def(G.name .. "-solutions", #sols, true)
    for i, s in ipairs(sols) do
      local n = (i == 1) and G.name or (G.name .. i)
      for k, v in pairs(s) do def(n .. "-" .. k, v) end
      local E = s.alpha + s.beta + s.gamma - 180
      def(n .. "-excess", E); def(n .. "-sr", E * rad)
    end
  end
  f:write("\\endinput\n")
  f:close()
end

return S
