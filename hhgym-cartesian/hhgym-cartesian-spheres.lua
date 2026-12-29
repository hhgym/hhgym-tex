-- hhgym-cartesian-spheres.lua -- Bibliothek spheres: Kreise und Kugeln zeichnen, Gleichungen und Rechenwege setzen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Rechnung: hhgym-cartesian-calc-spheres.lua
local C = require("hhgym-cartesian")
local O = require("hhgym-cartesian-calc-objects")
local P = require("hhgym-cartesian-calc-planes")
local B = require("hhgym-cartesian-calc-spheres")
local K = require("hhgym-base")
local X = require("hhgym-cartesian-pictures")
local M = {}
local set, bool, trim, number, list = C.set, K.bool, K.trim, C.number, C.list
local add, sub, norm = C.vadd, C.vsub, C.vnorm

------------------------------------------------------------------------
-- Festlegen, Gleichungen, Rechenwege
------------------------------------------------------------------------
function M.define(dim, name, s)
  local ok, err = O.guarded(B.define, name, C.clock(s), dim)
  if not ok then C.warn(err) end
end
local formknown = set "form,name,variables"
function M.form(q)
  return C.query(function()
    local m = C.options(q.opts, formknown, "\\cartSphereForm")
    return B.show(q.expr, m.form, { lang = q.lang, variables = m.variables, named = bool(m.name, true) })
  end, q)
end
C.stepknown.sphereconvert, C.stepnames.sphereconvert = set "layout,gap,to,variables", "SphereConvert"
C.ways.sphereconvert = function(q, o, m) o.to = m.to return B.convert(q.expr, o) end
C.stepknown.tangent, C.stepnames.tangent = set "layout,gap,name,variables", "Tangent"
C.ways.tangent = function(q, o, m) o.name = m.name return B.tangent(list(q.expr), o) end

------------------------------------------------------------------------
-- Zeichnen
------------------------------------------------------------------------
local function floats(v) return C.coordinates(v) end
local function unit(v) local n = norm(v) local r = {} for i, x in ipairs(v) do r[i] = x / n end return r end
local function cross(a, b) return { a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1] } end
local function basis(n)                    -- zwei Einheitsvektoren quer zu n, der erste waagerecht
  n = unit(n)
  local u = math.abs(n[3]) > 1 - 1e-9 and { 1, 0, 0 } or unit { -n[2], n[1], 0 }
  return u, cross(n, u)
end
local function ring(c, r, n)               -- Kreis als Streckenzug
  local pts = {}
  local u, v = { 1, 0 }, { 0, 1 }
  if #c == 3 then u, v = basis(n) end
  for i = 0, 90 do
    local w = math.rad(4 * i)
    pts[i + 1] = add(add(c, u, r * math.cos(w)), v, r * math.sin(w))
  end
  return pts
end
local function value(k) return math.sqrt(O.floats({ k.r2 })[1]) end
local function lang() return C.scenelang() end
local function toward(k)                   -- Richtung des gezeichneten Radius
  return k.dim == 2 and { math.cos(0.6), math.sin(0.6) } or { 0, math.cos(0.5), math.sin(0.5) }
end
C.known.sphere = set "label,at,color,opacity,width,center,radius,equator,vectors,names,pos,dist"
function C.commands.sphere(op, s)
  local L = C.placing(op)
  for _, n in ipairs(list(s)) do
    local k = B.get(n)
    if k.dim ~= C.scenedim() then O.fail(n .. " hat " .. k.dim .. " Koordinaten, das Bild " .. C.scenedim()) end
    local c, r = floats(k.c), value(k)
    local col = C.color(op, "cartline")
    if k.dim == 3 then
      if not C.visible() then C.emit { type = "path", pts = { add(c, { r, r, r }, -1), add(c, { r, r, r }) } }
      else tsolids.scene:add("solid", ("r=%.6f,shift={%.6f,%.6f,%.6f},opacity=%g,edges=false,fill=%s"):format(r, c[1], c[2], c[3], number(op.opacity, 0.3, "opacity"), col .. "!55!white"), "sphere") end
      for _, d in ipairs { -1, 1 } do C.hint(add(c, { r, r, r }, d)) end
      if bool(op.equator, false) then C.emit { type = "path", pts = ring(c, r, { 0, 0, 1 }), color = col, width = 0.5 } end
    else
      local o = number(op.opacity, 0, "opacity")
      if o > 0 then C.emit { type = "face", pts = ring(c, r), color = col, opacity = o } end
      C.emit { type = "path", pts = ring(c, r), color = col, width = number(op.width, 1, "width") }
    end
    if bool(op.center, true) then
      C.emit { type = "dot", p = c, color = "black" }
      C.label(L, { c }, "$" .. (k.center and O.nametex(k.center) or "M") .. "$", "center", "below", 0.1, "black")
    end
    if op.radius and op.radius ~= "false" then
      local q = add(c, toward(k), r)
      C.emit { type = "path", pts = { c, q }, color = "black", width = 0.7, dash = k.dim == 3 }
      local text = op.radius == "value" and "$" .. O.numtex(B.radius(k), { lang = lang() }) .. "$" or (op.radius == true or op.radius == "true") and "$r$" or op.radius
      C.label(L, { c, q }, text, "radius", "above", 0.06, "black", 0.5)
    end
    if C.wants(op, "position") and norm(c) > 1e-9 then
      local _, all = C.wants(op)
      local z = {}
      for i in ipairs(c) do z[i] = 0 end
      local vc = C.color({}, "cartarrow")
      C.arrow(z, c, vc, 0.8)
      C.label(L, { z, c }, C.vectorname(op, "m", k.name, P.nametex(k.name), all), "m", nil, 0.08, vc, 0.5)
    end
    -- Name am Rand
    local w = math.rad(number(op.at, 137, "at"))
    local e = k.dim == 2 and { math.cos(w), math.sin(w) } or { 0, math.cos(w), math.sin(w) }
    C.label(L, { add(c, e, r) }, C.caption(op, "$" .. P.nametex(k.name) .. "$"), n, (math.sin(w) < 0 and "below" or "above") .. (math.cos(w) < 0 and " left" or " right"), 0.08, col)
  end
  C.unused(L)
end

local function points(op, T, names, col)
  for i, p in ipairs(T) do
    O.set(names[i], p, "point")
    C.names()
    C.commands.point({ color = col, label = op.label, coordinates = op.coordinates, dot = op.dot, vectors = op.vectors, pos = op.pos, dist = op.dist }, names[i])
  end
end
local function circle(op, z, text, key)    -- Schnittkreis mit Mittelpunkt
  local col = C.color(op, "cartresult")
  local c, L = floats(z.c), C.placing(op)
  local r = math.sqrt(O.floats({ z.r2 })[1])
  C.emit { type = "path", pts = ring(c, r, O.floats(z.n)), color = col, width = number(op.width, 1.2, "width"), dash = bool(op.dashed, false) }
  if bool(op.dot, true) then
    C.emit { type = "dot", p = c, color = col }
    C.label(L, { c }, C.caption(op, text), key, "right", 0.1, col)
  end
  C.unused(L)
  return c, r
end
-- Schnittpunkte und Schnittkreise, von \cartIntersection
function C.ballintersection(op, r, N)
  if r.circle then
    local n = op.name and trim(op.name)
    if n then O.set(n, r.circle.c, "point") C.names() end
    local c = circle(op, r.circle, n and "$" .. O.nametex(n) .. "$" or "$M'$", n or "center")
    if C.wants(op, "normal") and r.circle.n then
      C.arrow(c, add(c, unit(O.floats(r.circle.n)), 1.2), C.color({}, "cartpoint"), 0.9)
    end
  elseif r.points then points(op, r.points, B.pointnames(r, #r.points, { name = op.name }), C.color(op, "cartresult"))
  else O.fail(table.concat(N, ", ") .. ": kein gemeinsamer Punkt (" .. r.kind .. ")") end
end

C.known.tangent = set "name,label,color,opacity,size,width,radius,points,vectors,names,pos,dist"
function C.commands.tangent(op, s)
  local N = list(s)
  local r = B.tangent(N, { name = op.name, lang = lang() })
  local k = r.k
  if k.dim ~= C.scenedim() then O.fail(k.name .. " hat " .. k.dim .. " Koordinaten, das Bild " .. C.scenedim()) end
  local col, L = C.color(op, "cartresult"), C.placing(op)
  local c, rad = floats(k.c), value(k)
  local size = number(op.size, 1.1 * rad, "size")
  if size <= 0 then O.fail("size: positive Zahl erwartet") end
  local from                               -- Punkt ausserhalb
  for _, x in ipairs(N) do if not B.balls[x] and not P.flats[x] then from = floats(O.vector(x)) end end
  if r.circle then                         -- Beruehrkegel
    local m, q = floats(r.circle.c), math.sqrt(O.floats({ r.circle.r2 })[1])
    local R = ring(m, q, O.floats(r.circle.n))
    C.emit { type = "path", pts = R, color = col, width = number(op.width, 1.2, "width") }
    for i = 1, 90, 6 do C.emit { type = "path", pts = { from, R[i] }, color = col, width = 0.5 } end
    return C.unused(L)
  end
  for i, n in ipairs(r.flats) do
    local p = floats(r.touch[i])
    local e = unit(sub(p, c))
    if k.dim == 2 then
      local u = { -e[2], e[1] }
      local a, b = add(p, u, -size), add(p, u, size)
      if from and norm(sub(from, p)) > 1e-9 then
        u = unit(sub(p, from))
        a, b = add(from, u, -0.3 * size), add(p, u, size)
      elseif b[2] < a[2] then a, b = b, a end
      C.emit { type = "path", pts = { a, b }, color = col, width = number(op.width, 1.2, "width") }
      C.label(L, { a, b }, C.caption(op, "$" .. P.nametex(n) .. "$"), n, nil, 0.08, col, 0.95)
    else
      local u, v = basis(e)
      local Q = {}
      for j, z in ipairs { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do Q[j] = add(add(p, u, z[1] * size), v, z[2] * size) end
      C.emit { type = "face", pts = Q, color = op.color or C.color({}, "cartplane"), opacity = number(op.opacity, 0.5, "opacity"), border = "black!60" }
      C.label(L, { Q[3] }, C.caption(op, "$" .. P.nametex(n) .. "$"), n, "above", 0.08, "black")
    end
    if bool(op.radius, true) then
      C.emit { type = "path", pts = { c, p }, color = "black", width = 0.6, dash = true }
    end
    if bool(op.points, true) then C.emit { type = "dot", p = p, color = col } end
    if C.wants(op, "normal") then
      local _, all = C.wants(op)
      local w = C.color({}, "cartpoint")
      C.arrow(p, add(p, e, 1.2), w, 1)
      C.label(L, { p, add(p, e, 1.2) }, C.vectorname(op, "n", n, P.nametex(n), all or #r.flats > 1), "n", nil, 0.08, w, 0.8)
    end
  end
  C.unused(L)
end

------------------------------------------------------------------------
-- Musterbilder
------------------------------------------------------------------------
local two = X.two
local function ball(c, r, name, at, side, color)
  return ("\\cartDefineSphere{cartB%s}{(%s),r=%s}\\cartSphere[label=none,center=false,vectors=false,color=%s]{cartB%s}\\cartPoint[dot=false,label={$%s$},color=%s,pos=%s,vectors=false]{(0,%.4f,%.4f)}")
    :format(name, c, r, color, name, name, color, side, at[1], at[2])
end
local function K1() return ball("0,0,0", "1.4", "K", { 1.02, -1 }, "below right", "cartline") .. X.dot("$M$", "(0,0,0)", "below", "black") end
local function seg(p, q, text, side) return ("\\cartSegment[label={%s},color=black,width=0.7,dashed,pos={0.5 %s}]{%s,%s}"):format(text or "none", side or "above", p, q) end
local dot, line, plane = X.dot, X.line, X.plane
local function ringat(x, r, z)             -- Kreis in der Ebene x3 = z oder x2 = x
  local t = {}
  for i = 0, 36 do
    local w = math.rad(10 * i)
    t[#t + 1] = z and ("(%.4f,%.4f,%.4f)"):format(r * math.cos(w), r * math.sin(w), z) or ("(%.4f,%.4f,%.4f)"):format(r * math.cos(w), x, r * math.sin(w))
  end
  return "\\cartSegment[label=none,color=cartresult,width=1.3]{" .. table.concat(t, ",") .. "}"
end
local function pair(y, r)
  return K1() .. ball("0," .. y .. ",0", r, "L", { y + 0.71 * r, 0.71 * r }, "above right", "cartarrow") .. dot("$N$", "(0," .. y .. ",0)", "below", "black")
end
local pictures = {
  ["point inside"] = function() return K1() .. dot("$A$", "(0,0.5,0.6)", "above") .. seg("(0,0,0)", "(0,0.5,0.6)") end,
  ["point on"] = function() return K1() .. dot("$A$", "(0,0.99,0.99)", "above right") .. seg("(0,0,0)", "(0,0.99,0.99)", "$r$") end,
  ["point outside"] = function() return K1() .. dot("$A$", "(0,1.7,1.4)", "above right") .. seg("(0,0,0)", "(0,1.7,1.4)", "$d$") end,
  ["line secant"] = function() return K1() .. line("$g$", "(0,-2,0.5)", "(0,2.2,0.5)", nil, ",pos={0.97 above}") .. dot("$S_1$", "(0,-1.3077,0.5)", "above left") .. dot("$S_2$", "(0,1.3077,0.5)", "below right") .. seg("(0,0,0)", "(0,0,0.5)", "$d$", "right") end,
  ["line tangent"] = function() return K1() .. line("$g$", "(0,-2,1.4)", "(0,2.2,1.4)", nil, ",pos={0.97 above}") .. dot("$T$", "(0,0,1.4)", "above") .. seg("(0,0,0)", "(0,0,1.4)", "$r$", "right") end,
  ["line passant"] = function() return K1() .. line("$g$", "(0,-2,1.9)", "(0,2.2,1.9)", nil, ",pos={0.97 above}") .. seg("(0,0,0)", "(0,0,1.9)", "$d$", "right") end,
  ["plane circle"] = function() return K1() .. X.plane("$E$", "(-1.8,-1.8,0.7)", "(3.6,0,0)", "(0,3.6,0)") .. ringat(0, 1.2124, 0.7) .. dot("$M'$", "(0,0,0.7)", "right") .. seg("(0,0,0)", "(0,0,0.7)", "$d$", "right") end,
  ["plane tangent"] = function() return K1() .. X.plane("$E$", "(-1.8,-1.8,1.4)", "(3.6,0,0)", "(0,3.6,0)") .. dot("$T$", "(0,0,1.4)", "above") .. seg("(0,0,0)", "(0,0,1.4)", "$r$", "right") end,
  ["plane none"] = function() return K1() .. X.plane("$E$", "(-1.8,-1.8,1.9)", "(3.6,0,0)", "(0,3.6,0)") .. seg("(0,0,0)", "(0,0,1.9)", "$d$", "right") end,
  ["spheres outside"] = function() return pair("2.7", "0.9") .. seg("(0,0,0)", "(0,2.7,0)", "$d$") end,
  ["spheres external"] = function() return pair("2.3", "0.9") .. seg("(0,0,0)", "(0,2.3,0)") .. dot("$T$", "(0,1.4,0)", "above") end,
  ["spheres intersecting"] = function() return pair("1.8", "1") .. seg("(0,0,0)", "(0,1.8,0)") .. ringat(1.1667, 0.7738) end,
  ["spheres internal"] = function() return pair("0.7", "0.7") .. seg("(0,0,0)", "(0,1.4,0)") .. dot("$T$", "(0,1.4,0)", "right") end,
  ["spheres within"] = function() return pair("0.5", "0.6") .. seg("(0,0,0)", "(0,0.5,0)") end,
  ["tangent cone"] = function()
    return K1() .. "\\cartDrawTangent[vectors=false]{cartBK,(0,3.2,0)}" .. dot("$A$", "(0,3.2,0)", "right", "cartpoint") .. seg("(0,0,0)", "(0,3.2,0)")
  end,
}
local words = {
  ["point inside"] = { "$d<r$: innerhalb", "$d<r$: inside" }, ["point on"] = { "$d=r$: auf der Kugel", "$d=r$: on the sphere" }, ["point outside"] = { "$d>r$: außerhalb", "$d>r$: outside" },
  ["line secant"] = { "Sekante", "secant" }, ["line tangent"] = { "Tangente", "tangent" }, ["line passant"] = { "Passante", "no common point" },
  ["plane circle"] = { "Schnittkreis", "circle of intersection" }, ["plane tangent"] = { "Tangentialebene", "tangent plane" }, ["plane none"] = { "kein gemeinsamer Punkt", "no common point" },
  ["spheres outside"] = { "getrennt", "separate" }, ["spheres external"] = { "berühren sich außen", "touching from outside" }, ["spheres intersecting"] = { "Schnittkreis", "circle of intersection" },
  ["spheres internal"] = { "berühren sich innen", "touching from inside" }, ["spheres within"] = { "ineinander", "one inside the other" }, ["tangent cone"] = { "Berührkegel", "tangent cone" },
}
M.pictures = pictures

local function find(k)                     -- Name zu Objekten
  if #list(k) < 2 then return end
  local r = B.classify(list(k))
  local a = r.art:match("^(%a+) ")
  local n = a and a .. " " .. r.kind or "spheres " .. r.kind
  if not words[n] then O.fail("zu dieser Lage gibt es kein Bild (" .. r.kind .. ")") end
  return n
end
function M.picture(q)
  local s = X.render(q, "\\cartSpherePicture", pictures, words, find)
  B.balls.cartBK, B.balls.cartBL = nil, nil
  return s
end
return M
