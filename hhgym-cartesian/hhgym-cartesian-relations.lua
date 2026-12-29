-- hhgym-cartesian-relations.lua -- Bibliothek construct: Beziehungen zwischen Objekten zeichnen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Schnittgebilde, Lot, Spiegelbild, Winkelbogen, aufgespannte Figuren, Projektion eines Vektors, Scharen.
-- Die Werte liefern die calc-Module; Rechenwege setzt hhgym-cartesian-steps.lua.
local C = require("hhgym-cartesian")
local O = require("hhgym-cartesian-calc-objects")
local P = require("hhgym-cartesian-calc-planes")
local R = require("hhgym-cartesian-calc-positions")
local M = require("hhgym-cartesian-calc-metric")
local Q = require("hhgym-cartesian-calc-products")
local F = require("hhgym-cartesian-calc-families")
local Ball = require("hhgym-cartesian-calc-spheres")
local S = require("hhgym-cas-text")
local K = require("hhgym-base")
local set, bool, trim, number, list = C.set, K.bool, K.trim, C.number, C.list
local add, sub, norm = C.vadd, C.vsub, C.vnorm
local dot, cross, unit, times, ring, corner = C.dot, C.cross, C.unit, C.times, C.ring, C.corner

------------------------------------------------------------------------
-- Schnittgebilde
------------------------------------------------------------------------
local function points(op, T, names, col)
  for i, p in ipairs(T) do
    O.set(names[i], p, "point")
    C.names()
    C.commands.point({ color = col, label = op.label, coordinates = op.coordinates, dot = op.dot, vectors = op.vectors, pos = op.pos, dist = op.dist }, names[i])
  end
end
local function circle(op, z, text, key)    -- Schnittkreis mit Mittelpunkt
  local col = C.color(op, "cartresult")
  local c, L = C.coordinates(z.c), C.placing(op)
  local r = math.sqrt(O.floats({ z.r2 })[1])
  C.emit { type = "path", pts = ring(c, r, O.floats(z.n)), color = col, width = number(op.width, 1.2, "width"), dash = bool(op.dashed, false) }
  if bool(op.dot, true) then
    C.emit { type = "dot", p = c, color = col }
    C.label(L, { c }, C.caption(op, text), key, "right", 0.1, col)
  end
  C.unused(L)
  return c, r
end
-- Schnittpunkte und Schnittkreise
local function ballintersection(op, r, N)
  if r.circle then
    local n = op.name and trim(op.name)
    if n then O.set(n, r.circle.c, "point") C.names() end
    local c = circle(op, r.circle, n and "$" .. O.nametex(n) .. "$" or "$M'$", n or "center")
    if C.wants(op, "normal") and r.circle.n then
      C.arrow(c, add(c, unit(O.floats(r.circle.n)), 1.2), C.color({}, "cartpoint"), 0.9)
    end
  elseif r.points then points(op, r.points, Ball.pointnames(r, #r.points, { name = op.name }), C.color(op, "cartresult"))
  else O.fail(table.concat(N, ", ") .. ": kein gemeinsamer Punkt (" .. r.kind .. ")") end
end

-- Schnittgebilde im Bild; pairs: je zwei Ebenen
C.known.intersection = set "name,pairs,label,coordinates,dot,color,width,dashed,pos,dist,vectors"
function C.commands.intersection(op, s)
  local N = list(s)
  local col = op.color or "cartresult"
  local function draw(r, n)
    if r.point then
      O.set(n, r.point, "point")
      C.names()
      C.commands.point({ color = col, label = op.label, coordinates = op.coordinates, dot = op.dot, vectors = op.vectors, pos = op.pos, dist = op.dist }, n)
    elseif r.line then
      r.line.kind = "line"
      P.store(n, P.finish(r.line))
      C.commands.line({ color = col, label = op.label, width = op.width, dashed = op.dashed, vectors = op.vectors, pos = op.pos, dist = op.dist }, n)
    end
    return r.point or r.line
  end
  if bool(op.pairs, false) and #N == 3 then
    local own = op.name and list(op.name) or {}
    local found
    for i, q in ipairs { { 1, 2 }, { 1, 3 }, { 2, 3 } } do
      if draw(R.classify { N[q[1]], N[q[2]] }, own[i] or "s" .. i) then found = true end
    end
    if not found then O.fail("die Ebenen schneiden sich nicht") end
    return
  end
  local r = R.classify(N)
  if r.ball then return ballintersection(op, r, N) end
  if not draw(r, op.name and trim(op.name) or r.point and "S" or "s") then O.fail(table.concat(N, ", ") .. ": kein Schnittpunkt und keine Schnittgerade (" .. r.kind .. ")") end
end

------------------------------------------------------------------------
-- Lot, Spiegelbild, Winkel
------------------------------------------------------------------------
local function floats(v) return C.coordinates(v) end
local function flat(n) return P.flats[trim(n)] end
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
  local u, v = unit(cross(d, unit(floats(f.n)))), unit(cross(d, unit(floats(g.n))))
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
-- Aufgespannte Figuren, Projektion eines Vektors
------------------------------------------------------------------------
local function base(op, r)                 -- Ecke, an der die Vektoren beginnen
  if op.from and op.from ~= true then return op.from == "O" and times(0, C.coordinates(r.V[1].v)) or C.coordinates(O.vector(op.from)) end
  return C.coordinates(r.p)
end
C.known.span = set "figure,from,color,opacity,arrows,cross,height,label,pos,dist"
function C.commands.span(op, s)
  local r = Q.shape(list(s), op.figure)
  local L = C.placing(op)
  local p = base(op, r)
  local V = {}
  for i, v in ipairs(r.V) do V[i] = C.coordinates(v.v) end
  local col = C.color(op, "cartplane")
  local op3 = #V == 3
  local opacity = number(op.opacity, op3 and 0.15 or 0.4, "opacity")
  local function face(...) C.emit { type = "face", pts = { ... }, color = col, opacity = opacity, border = "black!70" } end
  local a, b, c = V[1], V[2], V[3]
  local mid
  if r.figure == "quadrilateral" then
    local T = {}
    for i, x in ipairs(r.corners) do T[i] = C.coordinates(x) end
    p = T[1]
    face(table.unpack(T))
    mid = times(0.25, add(add(T[1], T[2]), add(T[3], T[4])))
  else
    local pa, pb = add(p, a), add(p, b)
    local pab = add(pa, b)
    if r.figure == "parallelogram" then face(p, pa, pab, pb) mid = add(p, add(a, b), 0.5)
    elseif r.figure == "triangle" then face(p, pa, pb) mid = add(p, add(a, b), 1 / 3)
    else
      local pc = add(p, c)
      if r.figure == "parallelepiped" then
        face(p, pa, pab, pb) face(pc, add(pa, c), add(pab, c), add(pb, c)) face(p, pa, add(pa, c), pc) face(pb, pab, add(pab, c), add(pb, c)) face(p, pb, add(pb, c), pc) face(pa, pab, add(pab, c), add(pa, c))
        mid = add(p, add(add(a, b), c), 0.5)
      elseif r.figure == "prism" then
        face(p, pa, pb) face(pc, add(pa, c), add(pb, c)) face(p, pa, add(pa, c), pc) face(p, pb, add(pb, c), pc) face(pa, pb, add(pb, c), add(pa, c))
        mid = add(add(p, add(a, b), 1 / 3), c, 0.5)
      elseif r.figure == "pyramid" then
        face(p, pa, pab, pb) face(p, pa, pc) face(pa, pab, pc) face(pab, pb, pc) face(pb, p, pc)
        mid = add(add(p, add(a, b), 0.375), c, 0.25)
      else
        face(p, pa, pb) face(p, pa, pc) face(pa, pb, pc) face(pb, p, pc)
        mid = add(p, add(add(a, b), c), 0.25)
      end
    end
  end
  if bool(op.arrows, not r.points) and r.figure ~= "quadrilateral" then
    for i, v in ipairs(r.V) do
      local ac = C.scene.env.bw and "black" or "cartarrow"
      C.arrow(p, add(p, V[i]), ac, 1)
      if r.V[i].named then C.label(L, { p, add(p, V[i]) }, "$" .. v.tex .. "$", ({ "a", "b", "c" })[i], nil, 0.08, ac, 0.5) end
    end
  end
  local red = C.scene.env.bw and "black" or "cartresult"
  local n = C.scenedim() == 3 and cross(a, b)
  if op.cross and op.cross ~= "false" then
    if not n then O.fail("cross: das Vektorprodukt gibt es nur im Raum") end
    if norm(n) < 1e-9 then O.fail("die Vektoren sind parallel") end
    local d = times((op.cross == true or op.cross == "true") and 1 or number(op.cross, 1, "cross"), n)
    C.arrow(p, add(p, d), red, 1)
    corner(p, d, a, 0.25, red)
    C.label(L, { p, add(p, d) }, "$" .. (r.points and "\\vec{n}" or r.V[1].tex .. "\\times " .. r.V[2].tex) .. "$", "cross", nil, 0.08, red, 0.8)
  end
  if bool(op.height, false) then
    if not op3 then O.fail("height: eine Höhe hat hier nur ein Körper") end
    if norm(n) < 1e-9 then O.fail("die Vektoren sind parallel") end
    local top = add(p, c)
    local e = times(1 / norm(n), n)
    local h = dot(c, e)
    if math.abs(h) < 1e-9 then O.fail("der Körper hat die Höhe 0") end
    local foot = add(top, e, -h)
    C.emit { type = "path", pts = { top, foot }, color = red, width = 0.9, dash = true }
    corner(foot, times(h, e), a, 0.25, red)
    C.label(L, { top, foot }, "$h$", "h", "right", 0.08, red, 0.5)
  end
  local text
  if op.label == "value" then
    local f = op3 and Q.volume or Q.area
    text = "$" .. f(list(s), { figure = r.figure, lang = C.scenelang() }).tex:gsub("\\approx.*", "") .. "$"
  elseif op.label and op.label ~= "none" then text = op.label end
  if text then C.label(L, { mid, mid }, text, "figure", "center", 0, "black", 0.5) end
  C.unused(L)
end

C.known.projection = set "from,name,color,label,mark,arrows,pos,dist"
function C.commands.projection(op, s)
  local N = list(s)
  local r = Q.project(N, { name = op.name })
  if op.name then C.names() end
  local t = Q.shape(N, "parallelogram")
  local p = base(op, t)
  local a, b, v = C.coordinates(t.V[1].v), C.coordinates(t.V[2].v), C.coordinates(r.value)
  local L = C.placing(op)
  local col, ac = C.color(op, "cartresult"), C.scene.env.bw and "black" or "cartarrow"
  local d = sub(a, v)
  if bool(op.arrows, true) then
    for i, x in ipairs { a, b } do
      C.arrow(p, add(p, x), ac, 1)
      if t.V[i].named then C.label(L, { p, add(p, x) }, "$" .. t.V[i].tex .. "$", ({ "a", "b" })[i], i == 2 and "below" or nil, 0.08, ac, i == 2 and 0.85 or 0.5) end
    end
  end
  if norm(d) > 1e-9 then
    C.emit { type = "path", pts = { add(p, a), add(p, v) }, color = "black!60", width = 0.7, dash = true }
    if bool(op.mark, true) then corner(add(p, v), d, b, 0.2, "black!60") end
  end
  if norm(v) > 1e-9 then
    C.arrow(p, add(p, v), col, 1.5)
    C.label(L, { p, add(p, v) }, C.caption(op, "$" .. (op.name and O.nametex(op.name) or t.V[1].named and t.V[2].named and t.V[1].tex .. "_{" .. t.V[2].tex .. "}" or "\\vec{p}") .. "$"), "projection", "below", 0.08, col, 0.5)
  else C.emit { type = "dot", p = p, color = col } end
  C.unused(L)
end

------------------------------------------------------------------------
-- Scharen
------------------------------------------------------------------------
C.known.family = set "values,color,to color,labels,common,carrier,shape,from,to,width,opacity,dashed,vectors,names,pos,dist"
function C.commands.family(op, s)
  local V = list(op.values or "-1,0,1,2")
  for _, n in ipairs(list(s)) do
    local ids = {}
    for i, v in ipairs(V) do ids[i] = F.member(n, v) end
    local a, b = op.color or "cartarrow", op["to color"] or "cartresult"
    local kind = P.flats[ids[1]] and P.flats[ids[1]].kind or "point"
    for i, id in ipairs(ids) do
      local col = #ids > 1 and ("%s!%d!%s"):format(b, math.floor(100 * (i - 1) / (#ids - 1) + 0.5), a) or a
      if i == 1 then col = a elseif i == #ids then col = b end
      local label
      if op.labels == "none" or op.labels == "false" then label = "none"
      elseif op.labels == "value" then
        label = "$" .. F.parameter { n } .. "=" .. (O.shown[id] or ""):match("([^,{]*[^{]*)}$"):gsub("^.*,", "") .. "$"
      end
      local q = { color = col, label = label, from = op.from, to = op.to, width = op.width, dashed = op.dashed, vectors = op.vectors, names = op.names, pos = op.pos, dist = op.dist }
      if kind == "plane" then q.shape, q.opacity, q.from, q.to, q.width, q.dashed = op.shape, op.opacity, nil, nil, nil, nil end
      if kind == "point" then q = { color = col, label = label, vectors = op.vectors, pos = op.pos, dist = op.dist } end
      C.commands[kind](q, id)
    end
    if op.common and op.common ~= "false" then
      local own = op.common ~= true and op.common ~= "true" and trim(op.common) or nil
      local r = F.common(n, { name = own })
      local id = own or r.kind == "point" and "S" or "s"
      if r.kind == "point" then C.commands.point({ color = "black" }, id) C.names()
      elseif r.kind == "line" then C.commands.line({ color = "black", width = 1.4 }, id)
      else O.fail("common: " .. n .. " hat keine gemeinsamen Punkte") end
    end
    if op.carrier and op.carrier ~= "false" then
      local own = op.carrier ~= true and op.carrier ~= "true" and trim(op.carrier) or "E"
      if F.carrier(n, { name = own }).kind ~= "plane" then O.fail("carrier: die Geraden " .. n .. " liegen nicht in einer Ebene") end
      C.commands.plane({ color = "black!30", shape = op.shape }, own)
    end
  end
end
return C
