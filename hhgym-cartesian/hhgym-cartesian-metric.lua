-- hhgym-cartesian-metric.lua -- Bibliothek metric: Abstaende, Winkel, Spiegelungen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Rechnung: hhgym-cartesian-calc-metric.lua
local C = require("hhgym-cartesian")
local O = require("hhgym-cartesian-calc-objects")
local P = require("hhgym-cartesian-calc-planes")
local R = require("hhgym-cartesian-calc-positions")
local M = require("hhgym-cartesian-calc-metric")
local S = require("hhgym-cas-text")
local K = require("hhgym-base")
local set, bool, trim, number, list = C.set, K.bool, K.trim, C.number, C.list
local add, sub, norm = C.vadd, C.vsub, C.vnorm

------------------------------------------------------------------------
-- Rechenwege
------------------------------------------------------------------------
local function way(what, name, known, f)
  C.stepknown[what], C.stepnames[what] = set(known), name
  C.ways[what] = function(q, o, m)
    o.gap = bool(m.gap, false)
    return f(list(q.expr), o, m)
  end
end
way("distance", "Distance", "layout,variables,gap,method,name", function(N, o, m) o.method = m.method return M.distance(N, o) end)
way("foot", "Foot", "layout,variables,gap,name", function(N, o) return M.foot(N, o) end)
way("angle", "Angle", "layout,variables,gap,digits,name", function(N, o, m) o.digits = tonumber(m.digits) or 1 return M.angle(N, o) end)
way("reflect", "Reflect", "layout,variables,gap,name,foot", function(N, o, m)
  if #N ~= 2 then O.fail("zwei Objekte erwartet, zum Beispiel A,E") end
  o.foot = m.foot
  return M.reflect(N[1], N[2], o)
end)

------------------------------------------------------------------------
-- Zeichnen
------------------------------------------------------------------------
local function unit(v)
  local n = norm(v)
  if n < 1e-9 then return nil end
  local r = {}
  for i, x in ipairs(v) do r[i] = x / n end
  return r
end
local function dot(a, b) local s = 0 for i = 1, #a do s = s + a[i] * b[i] end return s end
local function floats(v) return C.coordinates(v) end
local function flat(n) return P.flats[trim(n)] end
local function corner(p, a, b, s, col)     -- Zeichen fuer den rechten Winkel
  C.emit { type = "path", pts = { add(p, a, s), add(add(p, a, s), b, s), add(p, b, s) }, color = col, width = 0.6 }
end
-- Richtung in einer Geraden oder Ebene, von p moeglichst zum Ursprung hin
local function inside(f, p)
  if f.kind == "line" then return unit(floats(f.D[1])) end
  local n = unit(floats(f.n))
  local d = add({ 0, 0, 0 }, p, -1)
  d = sub(d, add({ 0, 0, 0 }, n, dot(d, n)))
  return unit(d) or unit(floats(f.D[1]))
end

C.known.perpendicular = set "name,label,mark,dot,coordinates,color,width,dashed,size,pos,dist"
function C.commands.perpendicular(op, s)
  local N = list(s)
  local z = M.nearest(N)
  if z.zero then O.fail(table.concat(N, ", ") .. ": der Abstand ist 0, ein Lot gibt es nicht") end
  local col = C.color(op, "cartresult")
  local a, b = floats(z.a), floats(z.b)
  local L = C.placing(op)
  C.emit { type = "path", pts = { a, b }, color = col, width = number(op.width, 0.9, "width"), dash = bool(op.dashed, true) }
  local text
  if op.label == "value" or op.label == "length" then
    local x = O.numtex(z.d, { lang = C.scenelang() })
    text = "$" .. x .. "$"
  elseif op.label and op.label ~= "none" then text = op.label end
  if text then C.label(L, { a, b }, text, "d", "right", 0.14, col, 0.5) end
  -- Fusspunkte
  local own = op.name and list(op.name) or {}
  local skew = z.kind == "line line" and z.relation == "general"
  local feet = z.kind == "point point" and {} or skew and { { z.a, "F", a, b, z.first }, { z.b, "G", b, a, z.second } } or { { z.b, "F", b, a, z.second } }
  for i, f in ipairs(feet) do
    if bool(op.mark, true) then
      local e = inside(f[5].f, f[3])
      if e then corner(f[3], e, unit(sub(f[4], f[3])), number(op.size, 0.3, "size"), col) end
    end
    if bool(op.dot, true) then
      if own[i] then
        O.set(own[i], f[1], "point")
        C.names()
        local t = bool(op.coordinates, false) and O.pointtex(own[i], f[1], { lang = C.scenelang() }) or O.nametex(own[i])
        C.label(L, { f[3], f[3] }, "$" .. t .. "$", own[i], "below right", 0.1, col)
      end
      C.emit { type = "dot", p = f[3], color = col }
    elseif own[i] then O.set(own[i], f[1], "point") C.names() end
  end
  C.unused(L)
end

C.known.reflection = set "name,color,dashed,line,dot,coordinates,label,pos,dist,width"
function C.commands.reflection(op, s)
  local N = list(s)
  if #N ~= 2 then O.fail("zwei Objekte erwartet, zum Beispiel A,E") end
  local col = C.color(op, "cartresult")
  local f = flat(N[1])
  if f and f.kind == "line" then
    local r = M.reflect(N[1], N[2], { name = op.name })
    return C.commands.line({ color = col, label = op.label, width = op.width, dashed = op.dashed, pos = op.pos, dist = op.dist }, r.value.name)
  end
  for i, n in ipairs(S.splittop(S.stripbraces(N[1]), "+")) do     -- A+B+C: mehrere Punkte
    n = trim(n)
    local own = op.name and list(op.name)[i]
    local r = M.reflect(n, N[2], { name = own })
    own = own or O.kind(n) and n .. "1" or "A1"
    C.names()
    if bool(op.line, true) then
      C.emit { type = "path", pts = { floats(O.vector(n)), floats(r.value) }, color = "black!55", width = 0.6, dash = bool(op.dashed, true) }
    end
    C.commands.point({ color = col, coordinates = op.coordinates, dot = op.dot, label = op.label, pos = op.pos, dist = op.dist }, own)
  end
end

-- Winkel: A,B,C (Scheitel B) oder zwei Geraden, Gerade und Ebene, zwei Ebenen
local function legs(N)
  if #N == 3 then
    local b = floats(O.vector(N[2]))
    return b, unit(sub(floats(O.vector(N[1])), b)), unit(sub(floats(O.vector(N[3])), b))
  end
  local w, q = M.measure(N)
  if q.k == "vector vector" then
    local o = {} for i = 1, #q.u do o[i] = 0 end
    return o, unit(floats(q.u)), unit(floats(q.v))
  end
  local r = R.classify(N)
  local f, g = q.a.f, q.b.f
  if q.k == "line line" then
    if not r.point then O.fail("die Geraden schneiden sich nicht, der Winkel hat keinen Scheitel im Bild") end
    local u, v = unit(floats(f.D[1])), unit(floats(g.D[1]))
    if dot(u, v) < 0 then v = add({ 0, 0, #v == 3 and 0 or nil }, v, -1) end
    return floats(r.point), u, v
  elseif q.k == "line plane" then
    if not r.point then O.fail("Gerade und Ebene schneiden sich nicht in einem Punkt") end
    local u, n = unit(floats(f.D[1])), unit(floats(g.n))
    if u[3] < 0 then u = add({ 0, 0, 0 }, u, -1) end
    local v = unit(sub(u, add({ 0, 0, 0 }, n, dot(u, n)))) or inside(g, floats(r.point))
    return floats(r.point), u, v
  end
  if not r.line then O.fail("die Ebenen haben keine Schnittgerade") end
  local d, p = unit(floats(r.line.D[1])), floats(r.line.p)
  local function across(n) return { d[2] * n[3] - d[3] * n[2], d[3] * n[1] - d[1] * n[3], d[1] * n[2] - d[2] * n[1] } end
  local u, v = unit(across(unit(floats(f.n)))), unit(across(unit(floats(g.n))))
  if dot(u, v) < 0 then v = add({ 0, 0, 0 }, v, -1) end
  if u[3] + v[3] < 0 then u, v = add({ 0, 0, 0 }, u, -1), add({ 0, 0, 0 }, v, -1) end
  return p, u, v
end
C.known.anglearc = set "radius,label,color,width,legs,at,digits,pos,dist"
function C.commands.anglearc(op, s)
  local N = list(s)
  local p, u, v = legs(N)
  if not u or not v then O.fail("Scheitel und Schenkelpunkt fallen zusammen") end
  if op.at then p = floats(O.vector(op.at)) end
  local r = number(op.radius, 1, "radius")
  local col = C.color(op, "cartresult")
  local w = math.acos(math.max(-1, math.min(1, dot(u, v))))
  local right = math.abs(w - math.pi / 2) < 1e-9
  local mid
  if bool(op.legs, false) then
    for _, e in ipairs { u, v } do C.emit { type = "path", pts = { p, add(p, e, 1.5 * r) }, color = col, width = 0.6, dash = true } end
  end
  if right then
    corner(p, u, v, 0.4 * r, col)
    mid = add(add(p, u, 0.4 * r), v, 0.4 * r)
  else
    local e = unit(sub(v, add(sub(u, u), u, dot(u, v))))
    if not e then O.fail("der Winkel ist 0 oder 180 Grad") end
    local pts, n = {}, math.max(6, math.ceil(math.deg(w) / 5))
    for i = 0, n do
      local t = w * i / n
      pts[#pts + 1] = add(add(p, u, r * math.cos(t)), e, r * math.sin(t))
    end
    C.emit { type = "path", pts = pts, color = col, width = number(op.width, 0.9, "width") }
    mid = pts[math.floor(#pts / 2) + 1]
  end
  local L = C.placing(op)
  local text
  if op.label == "value" then
    local g = math.deg(w)
    local e = math.abs(g - math.floor(g + 0.5)) < 1e-7
    local d = S.fmt(g, e and 0 or tonumber(op.digits) or 1)
    if C.scenelang() ~= "en" then d = d:gsub("%.", "{,}") end
    text = "$" .. d .. "^{\\circ}$"
  else text = C.caption(op, not right and "$\\alpha$" or nil) end
  if text then
    local far = add(mid, sub(mid, p), 0.35)
    C.label(L, { far, far }, text, "angle", "center", 0, col, 0.5)
  end
  C.unused(L)
end
return M
