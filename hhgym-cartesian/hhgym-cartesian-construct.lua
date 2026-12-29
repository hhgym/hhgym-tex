-- hhgym-cartesian-construct.lua -- Bibliothek construct: konstruieren und frei zeichnen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Rechnung: hhgym-cartesian-calc-construct.lua
local C = require("hhgym-cartesian")
local O = require("hhgym-cartesian-calc-objects")
local P = require("hhgym-cartesian-calc-planes")
local B = require("hhgym-cartesian-calc-spheres")
local T = require("hhgym-cartesian-calc-construct")
local E = require("hhgym-cas-expression")
local S = require("hhgym-cas-text")
local K = require("hhgym-base")
local M = {}
local set, bool, trim, number, list = C.set, K.bool, K.trim, C.number, C.list
local add, sub, norm = C.vadd, C.vsub, C.vnorm

local plain = { line = function(n, s) P.define("line", n, s) end, plane = function(n, s) P.define("plane", n, s) end,
  sphere = function(n, s) B.define(n, s, 3) end, circle = function(n, s) B.define(n, s, 2) end }
function M.define(target, opts, names, s)
  opts, s = trim(C.clock(opts or "")), C.clock(s)
  local ok, err = O.guarded(function()
    if opts == "" and plain[target] then plain[target](trim(names), s) else T.define(target, names, opts, s) end
    return true
  end)
  if not ok then C.warn(err) end
  if C.scenedim() then C.names() end
end

------------------------------------------------------------------------
-- Hilfen
------------------------------------------------------------------------
local function dot(a, b) local s = 0 for i = 1, #a do s = s + a[i] * b[i] end return s end
local function unit(v) local n = norm(v) if n < 1e-9 then return end local r = {} for i, x in ipairs(v) do r[i] = x / n end return r end
local function cross(a, b) return { a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1] } end
local function floats(v) return C.coordinates(v) end
local function ring(c, r, n)
  local u, v = { 1, 0 }, { 0, 1 }
  if #c == 3 then
    n = unit(n)
    u = math.abs(n[3]) > 1 - 1e-9 and { 1, 0, 0 } or unit { -n[2], n[1], 0 }
    v = cross(n, u)
  end
  local pts = {}
  for i = 0, 90 do local w = math.rad(4 * i) pts[i + 1] = add(add(c, u, r * math.cos(w)), v, r * math.sin(w)) end
  return pts, u, v
end
-- Ecken eines Vielecks: Name eines Vielecks oder Punkte
function M.corners(s)
  local g = T.polygons[trim(s)]
  if g then
    local V = {}
    for i, v in ipairs(g.V) do V[i] = O.floats(v) end
    return V, g.names or {}, g.V
  end
  local V, N, X = {}, {}, {}
  for i, w in ipairs(list(s)) do
    w = C.resolve(w)
    X[i] = T.point(w)
    V[i], N[i] = O.floats(X[i]), O.kind(w) == "point" and w or w == "O" and w or nil
  end
  if #V < 3 then O.fail("mindestens drei Ecken erwartet") end
  return V, N, X
end
-- "A,B; C,D" in Gruppen
local function groups(s, n, what)
  local r = {}
  for _, g in ipairs(S.splittop(s, ";")) do
    local L = list(g)
    if #L ~= n then O.fail(what) end
    for i, w in ipairs(L) do L[i] = floats(T.point(C.resolve(w))) end
    r[#r + 1] = L
  end
  return r
end
local function outward(V, i)               -- Richtung vom Schwerpunkt der Ecken weg
  local c = sub(V[1], V[1])
  for _, v in ipairs(V) do c = add(c, v, 1 / #V) end
  return c
end

------------------------------------------------------------------------
-- Vielecke, Kreise, Boegen
------------------------------------------------------------------------
C.known.polygon = set "label,color,fill,opacity,width,dashed,border,points,lengths,vectors,pos,dist"
-- Ecken mit Namen, vom Schwerpunkt weg beschriftet
function M.vertices(op, L, V, N, col, all)
  local c = outward(V)
  for i, v in ipairs(V) do
    if N[i] or all then
      C.emit { type = "dot", p = v, color = col }
      if N[i] then C.label(L, { v, c }, "$" .. O.nametex(N[i]) .. "$", N[i], "away", 0.1, col) end
    end
  end
end
function C.commands.polygon(op, s)
  local L = C.placing(op)
  local V, N, X = M.corners(s)
  for _, v in ipairs(V) do if #v ~= C.scenedim() then O.fail("die Ecken haben " .. #v .. " Koordinaten, das Bild " .. C.scenedim()) end end
  local col = C.color(op, "cartarrow")
  local o = number(op.opacity, 0.35, "opacity")
  if o > 0 and bool(op.fill, true) or type(op.fill) == "string" and op.fill ~= "false" then
    C.emit { type = "face", pts = V, color = type(op.fill) == "string" and op.fill ~= "true" and op.fill or col, opacity = o }
  end
  if op.border ~= "false" then
    local Q = { table.unpack(V) }
    Q[#Q + 1] = V[1]
    C.emit { type = "path", pts = Q, color = type(op.border) == "string" and op.border or col, width = number(op.width, 0.9, "width"), dash = bool(op.dashed, false) }
  end
  if bool(op.points, false) then M.vertices(op, L, V, N, C.color({}, "cartpoint"), true) end
  if bool(op.lengths, false) then
    for i, v in ipairs(V) do
      local j = i % #V + 1
      local d = T.root(T.square(T.sub(X[j], X[i])))
      C.label(L, { v, V[j] }, "$" .. O.numtex(d, { lang = C.scenelang() }) .. "$", "length" .. i, nil, 0.08, C.color({}, "black"), 0.5)
    end
  end
  if C.wants(op, "position") then
    for i, v in ipairs(V) do if norm(v) > 1e-9 then C.arrow(sub(v, v), v, C.color({}, "cartarrow"), 0.8) end end
  end
  if op.label then
    local c = outward(V)
    C.label(L, { c }, op.label ~= true and C.caption(op, nil) or nil, "polygon", "center", 0, C.color({}, "black"))
  end
  C.unused(L)
end

-- Kreise im Raum; alles andere zeichnet die Bibliothek spheres
C.known.circle = set "label,at,color,opacity,width,dashed,center,radius,equator,vectors,names,pos,dist"
function C.commands.circle(op, s)
  for _, n in ipairs(list(s)) do
    local k = T.circles[n]
    if not k then
      if op.dashed ~= nil then local d = {} for a, b in pairs(op) do d[a] = b end op = d op.dashed = nil end
      C.commands.sphere(op, n)
    else
      local L = C.placing(op)
      local c, r = floats(k.c), math.sqrt(O.floats({ k.r2 })[1])
      local w = O.floats(k.n)
      local pts, u, v = ring(c, r, w)
      local col = C.color(op, "cartline")
      local o = number(op.opacity, 0, "opacity")
      if o > 0 then C.emit { type = "face", pts = pts, color = col, opacity = o } end
      C.emit { type = "path", pts = pts, color = col, width = number(op.width, 1.1, "width"), dash = bool(op.dashed, false) }
      if bool(op.center, false) then C.emit { type = "dot", p = c, color = "black" } C.label(L, { c }, "$M$", "center", "below", 0.1, "black") end
      if op.radius and op.radius ~= "false" then
        local q = add(add(c, u, r * math.cos(0.6)), v, r * math.sin(0.6))
        C.emit { type = "path", pts = { c, q }, color = "black", width = 0.7 }
        local text = op.radius == "value" and "$" .. O.numtex(T.root(k.r2), { lang = C.scenelang() }) .. "$" or (op.radius == true or op.radius == "true") and "$r$" or op.radius
        C.label(L, { c, q }, text, "radius", "above", 0.06, "black", 0.5)
      end
      local _, all = C.wants(op)
      if C.wants(op, "position") and norm(c) > 1e-9 then
        local vc = C.color({}, "cartarrow")
        C.arrow({ 0, 0, 0 }, c, vc, 0.8)
        C.label(L, { { 0, 0, 0 }, c }, C.vectorname(op, "m", n, O.nametex(n), all), "m", nil, 0.08, vc, 0.5)
      end
      if C.wants(op, "normal") then
        local e, nc = unit(w), C.color({}, "cartpoint")
        C.arrow(c, add(c, e, 1.2), nc, 1)
        C.label(L, { c, add(c, e, 1.2) }, C.vectorname(op, "n", n, O.nametex(n), all), "n", nil, 0.08, nc, 0.8)
      end
      local a = math.rad(number(op.at, 40, "at"))
      local e = add(add(c, u, r * math.cos(a)), v, r * math.sin(a))
      C.label(L, { e }, C.caption(op, "$" .. P.nametex(n) .. "$"), n, "above right", 0.08, col)
      C.unused(L)
    end
  end
end

-- Bogen um Z von A in Richtung B, oder A gedreht um eine Achse
C.known.arc = set "label,color,width,dashed,arrow,around,angle,long,fill,opacity,pos,dist"
function C.commands.arc(op, s)
  local L = C.placing(op)
  local col = C.color(op, "cartresult")
  local N = list(s)
  local c, a, w, e
  if op.around then
    if #N ~= 1 then O.fail("around: genau ein Punkt erwartet") end
    local p = floats(T.point(N[1]))
    w = math.rad(number(op.angle, 360, "angle"))
    T.names({ op.around }, function(Q)
      if P.flats[Q[1]] then
        local F = P.floats(T.flat(Q[1], "line"))
        local u = unit(F.D[1])
        c = add(F.p, u, dot(sub(p, F.p), u))
        a = sub(p, c)
        e = cross(u, a)
      else
        c = floats(T.point(Q[1]))
        if #c == 3 then O.fail("im Raum wird um eine Gerade gedreht") end
        a = sub(p, c)
        e = { -a[2], a[1] }
      end
    end)
  else
    if #N ~= 3 then O.fail("Mittelpunkt, Anfangspunkt und Richtung erwartet, zum Beispiel M,A,B") end
    for i, x in ipairs(N) do N[i] = floats(T.point(x)) end
    c, a = N[1], sub(N[2], N[1])
    local b = sub(N[3], N[1])
    local u = unit(a)
    local q = u and unit(b)
    if not q then O.fail("Mittelpunkt und Punkt fallen zusammen") end
    w = math.acos(math.max(-1, math.min(1, dot(u, q))))
    local h = unit(sub(q, add(sub(u, u), u, dot(u, q))))
    if not h then O.fail("die drei Punkte liegen auf einer Geraden, der Bogen ist nicht eindeutig") end
    e = add(sub(u, u), h, norm(a))
    if bool(op.long, false) then w = w - 2 * math.pi end
  end
  if norm(a) < 1e-9 then O.fail("der Bogen hat den Radius 0") end
  local pts, n = {}, math.max(4, math.ceil(math.abs(math.deg(w)) / 4))
  for i = 0, n do local t = w * i / n pts[i + 1] = add(add(c, a, math.cos(t)), e, math.sin(t)) end
  if bool(op.fill, false) or type(op.fill) == "string" and op.fill ~= "false" then
    local Q = { c, table.unpack(pts) }
    C.emit { type = "face", pts = Q, color = type(op.fill) == "string" and op.fill ~= "true" and op.fill or col, opacity = number(op.opacity, 0.3, "opacity") }
  end
  C.emit { type = "path", pts = pts, color = col, width = number(op.width, 0.9, "width"), dash = bool(op.dashed, false), arrow = bool(op.arrow, false) }
  if op.label then
    local m = pts[math.floor(#pts / 2) + 1]
    C.label(L, { m }, op.label ~= true and C.caption(op, nil) or nil, "arc", "above right", 0.08, col)
  end
  C.unused(L)
end

------------------------------------------------------------------------
-- Markierungen
------------------------------------------------------------------------
C.known.marksegments = set "mark,size,color,width,at"
function C.commands.marksegments(op, s)
  local m = op.mark or "|"
  if not (m:find("^|+$") or m == "x" or m == "o") then O.fail("mark: erwartet wird |, ||, |||, x oder o") end
  for _, g in ipairs(groups(s, 2, "Punktpaare erwartet, zum Beispiel A,B; C,D")) do
    C.emit { type = "mark", pts = g, mark = m, t = number(op.at, 0.5, "at"), size = number(op.size, 0.2, "size"), width = number(op.width, 0.7, "width"), color = C.color(op, "cartresult") }
  end
end
C.known.markrightangle = set "size,color,width,fill,opacity,dot"
function C.commands.markrightangle(op, s)
  local col = C.color(op, "cartresult")
  local h = number(op.size, 0.35, "size")
  for _, g in ipairs(groups(s, 3, "drei Punkte erwartet, der Scheitel in der Mitte: A,B,C")) do
    local p, u, v = g[2], unit(sub(g[1], g[2])), unit(sub(g[3], g[2]))
    if not u or not v then O.fail("Scheitel und Schenkelpunkt fallen zusammen") end
    if math.abs(dot(u, v)) > 1e-7 then C.warn(("%s: der Winkel ist kein rechter, sondern %.1f Grad"):format(s, math.deg(math.acos(dot(u, v))))) end
    local a, b, c = add(p, u, h), add(add(p, u, h), v, h), add(p, v, h)
    if op.fill and op.fill ~= "false" then
      C.emit { type = "face", pts = { p, a, b, c }, color = type(op.fill) == "string" and op.fill ~= "true" and op.fill or col, opacity = number(op.opacity, 0.4, "opacity") }
    end
    C.emit { type = "path", pts = { a, b, c }, color = col, width = number(op.width, 0.7, "width") }
    if bool(op.dot, false) then C.emit { type = "dot", p = add(add(p, u, 0.45 * h), v, 0.45 * h), color = col } end
  end
end
M.unit, M.cross, M.dot, M.ring, M.groups = unit, cross, dot, ring, groups
return M
