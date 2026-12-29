-- hhgym-cartesian-products.lua -- Bibliothek products: Skalar-, Vektor- und Spatprodukt, Flaechen und Koerper
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Rechnung: hhgym-cartesian-calc-products.lua
local C = require("hhgym-cartesian")
local O = require("hhgym-cartesian-calc-objects")
local Q = require("hhgym-cartesian-calc-products")
local K = require("hhgym-base")
local M = {}
local set, bool, trim, number, list = C.set, K.bool, K.trim, C.number, C.list
local add, sub, norm = C.vadd, C.vsub, C.vnorm

------------------------------------------------------------------------
-- Rechenwege
------------------------------------------------------------------------
local function way(what, name, known, f)
  C.stepknown[what], C.stepnames[what] = set("layout,variables,gap," .. known), name
  C.ways[what] = function(q, o, m)
    o.figure = m.figure
    local gap = bool(m.gap, false)
    o.check = bool(m.check, false) and not gap
    local r = f(list(q.expr), o)
    if gap then r.note = nil end           -- der Zusatz wuerde das Ergebnis verraten
    return r
  end
end
way("dot", "Dot", "", Q.dot)
way("project", "Project", "name", Q.project)
way("cross", "Cross", "name,check", Q.cross)
way("triple", "Triple", "", Q.triple)
way("area", "Area", "name,figure", Q.area)
way("volume", "Volume", "name,figure", Q.volume)
way("hesse", "Hesse", "", function(N, o) return Q.hesse(N[1] or "", o) end)

------------------------------------------------------------------------
-- Zeichnen
------------------------------------------------------------------------
local function dot(a, b) local s = 0 for i = 1, #a do s = s + a[i] * b[i] end return s end
local function times(k, v) local r = {} for i, x in ipairs(v) do r[i] = k * x end return r end
local function base(op, r)                 -- Ecke, an der die Vektoren beginnen
  if op.from and op.from ~= true then return op.from == "O" and times(0, C.coordinates(r.V[1].v)) or C.coordinates(O.vector(op.from)) end
  return C.coordinates(r.p)
end
local function corner(p, a, b, s, col)
  a, b = times(s / norm(a), a), times(s / norm(b), b)
  C.emit { type = "path", pts = { add(p, a), add(add(p, a), b), add(p, b) }, color = col, width = 0.6 }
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
  local n = C.scenedim() == 3 and { a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1] }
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
-- Musterbilder
------------------------------------------------------------------------
local X = require("hhgym-cartesian-pictures")
local A, B2, H = "(3,0,0)", "(0.6,3,0)", "(0.3,0.8,2)"
-- Figur aus Zahlen, die Pfeile einzeln beschriftet
local function figure(kind, arrows, more)
  local N = arrows == 2 and A .. "," .. B2 or A .. "," .. B2 .. "," .. H
  local s = ("\\cartSpan[figure=%s,arrows=false%s]{%s}"):format(kind, more or "", N)
  s = s .. X.arrow("$\\vec{a}$", "(0,0,0)", A, nil, ",pos=above left") .. X.arrow("$\\vec{b}$", "(0,0,0)", B2, nil, ",pos={0.65 above}")
  if arrows == 3 then s = s .. X.arrow("$\\vec{c}$", "(0,0,0)", H) end
  return s .. X.base("(0,0,0)")
end
local function up(d, text) return X.arrow("$" .. text .. "$", "(0,0,0)", d, "cartresult", ",pos={0.9 right}") end
local function flat(a, more) return X.arrow("$\\vec{b}$", "(0,0,0)", "(0,3,0)", nil, ",pos={0.9 below}") .. X.arrow("$\\vec{a}$", "(0,0,0)", a) .. (more or "") .. X.base("(0,0,0)") end
local function shadow(y, z) return X.arrow("$\\vec{a}_{\\vec{b}}$", "(0,0,0)", "(0," .. y .. ",0)", "cartresult", ",pos=below,width=1.5") .. ("\\cartSegment[dashed,color=black!60]{(0,%s,%s),(0,%s,0)}\\cartAngleArc[radius=0.5,label=none,color=black!60]{(0,%s,%s),(0,%s,0),(0,3,0)}"):format(y, z, y, y, z, y) end
local pictures = {
  ["projection acute"] = function() return flat("(0,1.7,1.6)", shadow("1.7", "1.6")) end,
  ["projection orthogonal"] = function() return flat("(0,0,1.6)", "\\cartAngleArc[radius=0.6]{(0,0,1),(0,0,0),(0,1,0)}") end,
  ["projection obtuse"] = function() return flat("(0,-1.4,1.6)", shadow("-1.4", "1.6")) end,
  ["cross"] = function() return figure("parallelogram", 2) .. up("(0,0,2)", "\\vec{a}\\times\\vec{b}") end,
  ["cross reversed"] = function() return figure("parallelogram", 2) .. up("(0,0,-2)", "\\vec{b}\\times\\vec{a}") end,
  ["parallelogram"] = function() return figure("parallelogram", 2, ",label={$|\\vec{a}\\times\\vec{b}|$}") end,
  ["triangle"] = function() return figure("triangle", 2) .. "\\cartSegment[dashed,color=black!55]{(3,0,0),(3.6,3,0),(0.6,3,0)}" end,
  ["parallelepiped"] = function() return figure("parallelepiped", 3) end,
  ["prism"] = function() return figure("prism", 3) end,
  ["pyramid"] = function() return figure("pyramid", 3) end,
  ["tetrahedron"] = function() return figure("tetrahedron", 3) end,
  ["height"] = function() return figure("parallelepiped", 3, ",height") .. up("(0,0,2.8)", "\\vec{a}\\times\\vec{b}") end,
  ["coplanar"] = function() return X.level("$E$", 0) .. X.arrow("$\\vec{a}$", "(1.4,0.8,0)", "(1.3,0.4,0)") .. X.arrow("$\\vec{b}$", "(1.4,0.8,0)", "(0.4,1.8,0)", nil, ",pos=below") .. X.arrow("$\\vec{c}$", "(1.4,0.8,0)", "(-1,1,0)") .. X.base("(1.4,0.8,0)") end,
}
local words = {
  ["projection acute"] = { "$\\vec{a}\\cdot\\vec{b}>0$", "$\\vec{a}\\cdot\\vec{b}>0$" }, ["projection orthogonal"] = { "$\\vec{a}\\cdot\\vec{b}=0$", "$\\vec{a}\\cdot\\vec{b}=0$" }, ["projection obtuse"] = { "$\\vec{a}\\cdot\\vec{b}<0$", "$\\vec{a}\\cdot\\vec{b}<0$" },
  ["cross"] = { "Vektorprodukt", "cross product" }, ["cross reversed"] = { "vertauschte Reihenfolge", "reversed order" }, ["parallelogram"] = { "Parallelogramm", "parallelogram" }, ["triangle"] = { "Dreieck, die Hälfte", "triangle, one half" },
  ["parallelepiped"] = { "Spat", "parallelepiped" }, ["prism"] = { "Prisma, die Hälfte", "prism, one half" }, ["pyramid"] = { "Pyramide, ein Drittel", "pyramid, one third" }, ["tetrahedron"] = { "dreiseitig, ein Sechstel", "triangular, one sixth" },
  ["height"] = { "Grundfläche mal Höhe", "base times height" }, ["coplanar"] = { "Spatprodukt 0", "triple product 0" },
}
M.pictures = pictures
function M.picture(q) return X.render(q, "\\cartProductPicture", pictures, words) end
return M
