-- hhgym-cartesian-spheres.lua -- Bibliothek spheres: Kreise, Kugeln und Tangenten zeichnen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Rechnung: hhgym-cartesian-calc-spheres.lua
local C = require("hhgym-cartesian")
local O = require("hhgym-cartesian-calc-objects")
local P = require("hhgym-cartesian-calc-planes")
local B = require("hhgym-cartesian-calc-spheres")
local H = require("hhgym-cartesian-calc-tools")
local K = require("hhgym-base")
local M = {}
local set, bool, trim, number, list = C.set, K.bool, K.trim, C.number, C.list
local add, sub, norm = C.vadd, C.vsub, C.vnorm

------------------------------------------------------------------------
-- Festlegen
------------------------------------------------------------------------
function M.define(dim, name, s)
  local ok, err = O.guarded(B.define, name, C.clock(s), dim)
  if not ok then C.warn(err) end
end

------------------------------------------------------------------------
-- Zeichnen
------------------------------------------------------------------------
local function floats(v) return C.coordinates(v) end
local unit, basis, ring = C.unit, C.basis, C.ring
local function value(k) return math.sqrt(O.floats({ k.r2 })[1]) end
local function lang() return C.scenelang() end
local function toward(k)                   -- Richtung des gezeichneten Radius
  return k.dim == 2 and { math.cos(0.6), math.sin(0.6) } or { 0, math.cos(0.5), math.sin(0.5) }
end
-- Teile, die Kugeln und Kreise gemeinsam haben
function M.showradius(L, op, c, q, r2, dash)
  if not op.radius or op.radius == "false" then return end
  C.emit { type = "path", pts = { c, q }, color = "black", width = 0.7, dash = dash }
  local text = op.radius == "value" and "$" .. O.numtex(H.root(r2), { lang = lang() }) .. "$" or (op.radius == true or op.radius == "true") and "$r$" or op.radius
  C.label(L, { c, q }, text, "radius", "above", 0.06, "black", 0.5)
end
function M.showposition(L, op, c, n)       -- Ortsvektor des Mittelpunkts
  if not C.wants(op, "position") or norm(c) < 1e-9 then return end
  local _, all = C.wants(op)
  local col, z = C.color({}, "cartarrow"), C.times(0, c)
  C.arrow(z, c, col, 0.8)
  C.label(L, { z, c }, C.vectorname(op, "m", n, P.nametex(n), all), "m", nil, 0.08, col, 0.5)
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
    M.showradius(L, op, c, add(c, toward(k), r), k.r2, k.dim == 3)
    M.showposition(L, op, c, k.name)
    -- Name am Rand
    local w = math.rad(number(op.at, 137, "at"))
    local e = k.dim == 2 and { math.cos(w), math.sin(w) } or { 0, math.cos(w), math.sin(w) }
    C.label(L, { add(c, e, r) }, C.caption(op, "$" .. P.nametex(k.name) .. "$"), n, (math.sin(w) < 0 and "below" or "above") .. (math.cos(w) < 0 and " left" or " right"), 0.08, col)
  end
  C.unused(L)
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

return M
