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

C.known.reflection = set "name,color,dashed,line,dot,coordinates,label,pos,dist,width,vectors,opacity,shape"
function C.commands.reflection(op, s)
  local N = list(s)
  if #N ~= 2 then O.fail("zwei Objekte erwartet, zum Beispiel A,E") end
  local col = C.color(op, "cartresult")
  local f = flat(N[1])
  if f then
    local r = M.reflect(N[1], N[2], { name = op.name })
    if f.kind == "plane" then
      return C.commands.plane({ color = op.color or "cartresult!50", label = op.label, opacity = op.opacity, shape = op.shape, vectors = op.vectors, pos = op.pos, dist = op.dist }, r.value.name)
    end
    return C.commands.line({ color = col, label = op.label, width = op.width, dashed = op.dashed, vectors = op.vectors, pos = op.pos, dist = op.dist }, r.value.name)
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
    C.commands.point({ color = col, coordinates = op.coordinates, dot = op.dot, label = op.label, vectors = op.vectors, pos = op.pos, dist = op.dist }, own)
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

------------------------------------------------------------------------
-- Musterbilder: Abstaende, Winkel, Spiegelungen
------------------------------------------------------------------------
local X = require("hhgym-cartesian-pictures")
local plane, line, dot, level, red = X.plane, X.line, X.dot, X.level, "cartresult"
local two = X.two
local function seg(p, q, text, more) return ("\\cartSegment[label={%s},color=cartresult,dashed%s]{%s,%s}"):format(text or "none", more or "", p, q) end
local function arc(a, b, c, more) return ("\\cartAngleArc[%s]{%s,%s,%s}"):format(more or "radius=0.9", a, b, c) end
local function mark(a, b, c) return arc(a, b, c, "radius=0.6,label=none") end
local side = ",pos={0.5 right}"
local pictures = {
  ["distance points"] = function() return dot("$A$", "(0,0,0)", "below", "cartpoint") .. dot("$B$", "(0,2.8,1.2)", "above", "cartpoint") .. seg("(0,0,0)", "(0,2.8,1.2)", "$d$", ",pos=above") end,
  ["distance point line"] = function() return line("$g$", "(0,-0.3,-0.15)", "(0,3,1.5)", nil, ",pos=0.9") .. dot("$A$", "(0,0.7,2.1)", "above", "cartpoint") .. seg("(0,0.7,2.1)", "(0,1.4,0.7)", "$d$", side) .. dot("$F$", "(0,1.4,0.7)", "below") .. mark("(0,0.7,2.1)", "(0,1.4,0.7)", "(0,3,1.5)") end,
  ["distance point plane"] = function() return level("$E$", 0) .. dot("$A$", "(1.5,1.7,1.7)", "above", "cartpoint") .. seg("(1.5,1.7,1.7)", "(1.5,1.7,0)", "$d$", side) .. dot("$F$", "(1.5,1.7,0)", "below") .. mark("(1.5,1.7,1.7)", "(1.5,1.7,0)", "(1.5,3,0)") end,
  ["distance lines parallel"] = function() return line("$g$", "(0,0.2,1.4)", "(0,3.2,2.4)", nil, ",pos=0.9") .. line("$h$", "(0,0,0)", "(0,3,1)", "cartarrow", ",pos={0.9 below}") .. seg("(0,1.1,1.7)", "(0,1.5,0.5)", "$d$", side) .. mark("(0,1.1,1.7)", "(0,1.5,0.5)", "(0,3,1)") end,
  ["distance lines skew"] = function() return plane("none", "(0,0,0)", "(3,0,0)", "(0,3.4,0)", "black!30") .. plane("none", "(0,0,1.5)", "(3,0,0)", "(0,3.4,0)", "black!30")
    .. line("$g$", "(1.5,0,1.5)", "(1.5,3.4,1.5)", nil, ",pos=0.85") .. line("$h$", "(3,0.8,0)", "(0,2.6,0)", "cartarrow", ",pos={0.8 below}")
    .. seg("(1.5,1.7,1.5)", "(1.5,1.7,0)", "$d$", side) .. dot("$F$", "(1.5,1.7,1.5)") .. dot("$G$", "(1.5,1.7,0)", "below") end,
  ["distance line plane"] = function() return level("$E$", 0) .. line("$g$", "(2.4,0.3,1.3)", "(0.8,3.1,1.3)", nil, ",pos=0.85") .. seg("(1.6,1.7,1.3)", "(1.6,1.7,0)", "$d$", side) .. mark("(1.6,1.7,1.3)", "(1.6,1.7,0)", "(1.6,3,0)") end,
  ["distance planes"] = function() return level("$E$", 1.3) .. level("$F$", 0, two) .. seg("(1.5,1.7,1.3)", "(1.5,1.7,0)", "$d$", side) .. mark("(1.5,1.7,1.3)", "(1.5,1.7,0)", "(1.5,3,0)") end,
  ["angle vectors"] = function() return X.arrow("$\\vec{a}$", "(0,0,0)", "(0,2.8,0.2)", "cartarrow", ",pos=below") .. X.arrow("$\\vec{b}$", "(0,0,0)", "(0,1.4,1.9)") .. arc("(0,2.8,0.2)", "(0,0,0)", "(0,1.4,1.9)", "radius=1") end,
  ["angle lines"] = function() return line("$g$", "(0,0,0)", "(0,3,1.6)", nil, ",pos={0.95 above}") .. line("$h$", "(0,0,1.6)", "(0,3,0)", "cartarrow", ",pos={0.95 below}") .. arc("(0,3,1.6)", "(0,1.5,0.8)", "(0,3,0)", "radius=0.8") .. dot("$S$", "(0,1.5,0.8)") end,
  ["angle line plane"] = function() return level("$E$", 0) .. line("$g$", "(1.5,0.6,-1)", "(1.5,3,1.4)", nil, ",pos=0.95") .. seg("(1.5,1.6,0)", "(1.5,3.2,0)") .. arc("(1.5,3.2,0)", "(1.5,1.6,0)", "(1.5,3,1.4)", "radius=0.9") .. dot("$S$", "(1.5,1.6,0)", "left") end,
  ["angle planes"] = function() return plane("$E$", "(0,-1.6,0)", "(3,0,0)", "(0,3.2,0)") .. plane("$F$", "(0,-0.8,-1.3)", "(3,0,0)", "(0,1.6,2.6)", two) .. line("$s$", "(0,0,0)", "(3,0,0)", red, ",pos={0.2 below right}") .. arc("(3,1.6,0)", "(3,0,0)", "(3,0.8,1.3)", "radius=0.9") end,
  ["reflection point point"] = function() return dot("$A$", "(0,0,0)", "above", "cartpoint") .. seg("(0,0,0)", "(0,3,1.2)") .. dot("$Z$", "(0,1.5,0.6)", "above", "cartline") .. dot("$A'$", "(0,3,1.2)") end,
  ["reflection point line"] = function() return line("$g$", "(0,-0.3,-0.15)", "(0,3,1.5)", nil, ",pos=0.95") .. dot("$A$", "(0,0.9,1.7)", "above", "cartpoint") .. seg("(0,0.9,1.7)", "(0,1.9,-0.3)") .. dot("$F$", "(0,1.4,0.7)", "right", "black") .. dot("$A'$", "(0,1.9,-0.3)", "below") .. mark("(0,0.9,1.7)", "(0,1.4,0.7)", "(0,-0.3,-0.15)") end,
  ["reflection point plane"] = function() return level("$E$", 0) .. seg("(1.5,1.7,1.4)", "(1.5,1.7,-1.4)") .. dot("$A$", "(1.5,1.7,1.4)", "above", "cartpoint") .. dot("$F$", "(1.5,1.7,0)", "left", "black") .. dot("$A'$", "(1.5,1.7,-1.4)", "below") .. mark("(1.5,1.7,1.4)", "(1.5,1.7,0)", "(1.5,3,0)") end,
  ["reflection line plane"] = function() return level("$E$", 0) .. line("$g$", "(1.5,1.7,0)", "(1.5,0.4,1.4)", nil, ",pos=0.8", "g") .. line("$g'$", "(1.5,1.7,0)", "(1.5,0.4,-1.4)", red, ",pos={0.8 below}", "g'") .. dot("$S$", "(1.5,1.7,0)", "right", "black") end,
  ["reflection plane plane"] = function() return plane("$F$", "(0,-1.6,0)", "(3,0,0)", "(0,3.2,0)") .. plane("$E$", "(0,0,0)", "(3,0,0)", "(0,0.8,2)", two) .. plane("none", "(0,0,0)", "(3,0,0)", "(0,0.8,-2)", "cartresult!50", nil, "E'") .. "\\cartPoint[dot=false,label={$E'$},color=black,pos=center]{(2.4,0.62,-1.55)}" end,
}
local words = {
  ["distance points"] = { "Punkt, Punkt", "point, point" }, ["distance point line"] = { "Punkt, Gerade", "point, line" }, ["distance point plane"] = { "Punkt, Ebene", "point, plane" },
  ["distance lines parallel"] = { "parallele Geraden", "parallel lines" }, ["distance lines skew"] = { "windschiefe Geraden", "skew lines" }, ["distance line plane"] = { "Gerade, Ebene", "line, plane" }, ["distance planes"] = { "Ebene, Ebene", "plane, plane" },
  ["angle vectors"] = { "Vektoren", "vectors" }, ["angle lines"] = { "Gerade, Gerade", "line, line" }, ["angle line plane"] = { "Gerade, Ebene", "line, plane" }, ["angle planes"] = { "Ebene, Ebene", "plane, plane" },
  ["reflection point point"] = { "Punkt an Punkt", "point in point" }, ["reflection point line"] = { "Punkt an Gerade", "point in line" }, ["reflection point plane"] = { "Punkt an Ebene", "point in plane" },
  ["reflection line plane"] = { "Gerade an Ebene", "line in plane" }, ["reflection plane plane"] = { "Ebene an Ebene", "plane in plane" },
}
M.pictures = pictures
function M.picture(q) return X.render(q, "\\cartMetricPicture", pictures, words) end
return M
