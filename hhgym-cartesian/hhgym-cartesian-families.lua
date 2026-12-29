-- hhgym-cartesian-families.lua -- Bibliothek families: Geraden- und Ebenenscharen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Rechnung: hhgym-cartesian-calc-families.lua
local C = require("hhgym-cartesian")
local O = require("hhgym-cartesian-calc-objects")
local P = require("hhgym-cartesian-calc-planes")
local F = require("hhgym-cartesian-calc-families")
local X = require("hhgym-cartesian-pictures")
local K = require("hhgym-base")
local M = {}
local set, bool, trim, list = C.set, K.bool, K.trim, C.list

------------------------------------------------------------------------
-- Elemente und Rechenwege
------------------------------------------------------------------------
local memberknown = set "name,form,variables,hide"
function M.member(q)
  return C.query(function()
    local m = C.options(q.opts, memberknown, "\\cartMember")
    local n, own, T = trim(q.expr), m.name and list(m.name) or {}, {}
    local o = { lang = q.lang, variables = m.variables }
    for i, s in ipairs(list(C.clock(q.second))) do
      local id = F.member(n, s, own[i])
      T[i] = P.flats[id] and P.show(id, m.form, o) or O.kind(id) == "point" and O.pointtex(id, O.vector(id), o) or O.nametex(id) .. "=" .. O.columntex(O.vector(id), o)
    end
    if C.scenedim() then C.names() end
    return bool(m.hide, false) and "" or table.concat(T, "\\qquad ")
  end, q)
end
local function way(what, name, known, f) C.stepknown[what], C.stepnames[what], C.ways[what] = set(known), name, f end
way("parameter", "Parameter", "layout,variables,gap", function(q, o, m)
  local r = F.find(list(q.expr), q.second, o)
  if r.tex and bool(m.gap, false) then
    r.note = r.note:gsub("%$[^$]*%$.*%.$", function(s) return "\\cartgap{" .. s:sub(1, -2) .. "}." end)
    m.gap = nil
  end
  if m.layout == "result" then r.tex = nil end
  return r
end)
way("common", "Common", "layout,variables,name", function(q, o) return F.common(q.expr, o) end)
way("carrier", "Carrier", "layout,variables,name", function(q, o) return F.carrier(q.expr, o) end)

------------------------------------------------------------------------
-- Zeichnen
------------------------------------------------------------------------
C.known.family = set "values,color,to color,labels,common,carrier,shape,from,to,width,opacity,dashed,vectors,names,pos,dist"
local shown = 0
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

------------------------------------------------------------------------
-- Musterbilder
------------------------------------------------------------------------
local plane, line, dot, level, red = X.plane, X.line, X.dot, X.level, "cartresult"
local shades = { "cartarrow", "cartresult!33!cartarrow", "cartresult!67!cartarrow", "cartresult" }
local function sub(n, i) return "$" .. n .. "_{" .. i .. "}$" end
-- waagerechte Gerade durch c in der Richtung w (Grad) der Ebene x_2, x_3
local function ray(text, w, c, r, color, name, back)
  local x, z = math.cos(math.rad(w)), math.sin(math.rad(w))
  return line(text, ("(%g,%.4f,%.4f)"):format(c[1], c[2] - (back or r) * x, c[3] - (back or r) * z), ("(%g,%.4f,%.4f)"):format(c[1], c[2] + r * x, c[3] + r * z), color, ",pos=0.95", name)
end
local pictures = {
  ["planes parallel"] = function() return level(sub("E", 3), 1.8, shades[4], nil, "a") .. level(sub("E", 2), 0.9, shades[2], nil, false) .. level(sub("E", 1), 0, shades[1], nil, false) end,
  ["planes pencil"] = function()
    local s = ""
    for i, w in ipairs { 0, 60, 120 } do
      local x, z = 1.6 * math.cos(math.rad(w)), 1.6 * math.sin(math.rad(w))
      s = s .. plane(sub("E", i), ("(0,%.4f,%.4f)"):format(-x, -z), "(3,0,0)", ("(0,%.4f,%.4f)"):format(2 * x, 2 * z), shades[i == 3 and 4 or i], nil, i == 1 and "a" or false)
    end
    return s .. line("$s$", "(-0.4,0,0)", "(3.4,0,0)", "black", ",pos={1 below left}")
  end,
  ["planes point"] = function()
    local s = ""
    for i, w in ipairs { 20, 140, 260 } do -- Ebenen durch S, die einen Kegel beruehren
      local c, d = math.cos(math.rad(w)), math.sin(math.rad(w))
      local u, v = { -d, c, 0 }, { 1.2 * c, 1.2 * d, 1 }
      s = s .. plane(sub("E", i), ("(%.4f,%.4f,%.4f)"):format(-1.3 * u[1] - 1.3 * v[1], -1.3 * u[2] - 1.3 * v[2], -1.3), ("(%.4f,%.4f,0)"):format(2.6 * u[1], 2.6 * u[2]),
        ("(%.4f,%.4f,2.6)"):format(2.6 * v[1], 2.6 * v[2]), shades[i == 3 and 4 or i], nil, i == 1 and "a" or false)
    end
    return s .. dot("$S$", "(0,0,0)", "above right", "black")
  end,
  ["lines parallel"] = function()
    local s = plane("$E$", "(0,-0.3,0)", "(3,0,0)", "(0,4.4,0)", "black!30", nil, false)
    for i = 1, 3 do s = s .. line(sub("g", i), ("(%g,0,0)"):format(3.4 - 0.9 * i), ("(%g,3,0)"):format(3.4 - 0.9 * i), shades[i == 3 and 4 or i], ",pos={1 right}", i == 1 and "a" or false) end
    return s
  end,
  ["lines pencil"] = function()
    local s = plane("$E$", "(-0.2,-0.2,0)", "(3.4,0,0)", "(0,4.6,0)", "black!30", nil, false)
    for i, w in ipairs { 0, 48, 115 } do
      local x, y = 1.5 * math.cos(math.rad(w)), 1.5 * math.sin(math.rad(w))
      s = s .. line(sub("g", i), ("(%.4f,%.4f,0)"):format(1.5 - x, 1.6 - y), ("(%.4f,%.4f,0)"):format(1.5 + x, 1.6 + y), shades[i == 3 and 4 or i], ",pos=0.97", i == 1 and "a" or false)
    end
    return s .. dot("$S$", "(1.5,1.6,0)", "above right", "black")
  end,
  ["lines space"] = function()
    local s = ""
    for i, w in ipairs { 290, 20, 110 } do
      local x, y = 0.95 * math.cos(math.rad(w)), 0.95 * math.sin(math.rad(w))
      s = s .. line(sub("g", i), ("(%.4f,%.4f,-1.5)"):format(-x, -y), ("(%.4f,%.4f,1.5)"):format(x, y), shades[i == 3 and 4 or i], ",pos=0.95", i == 1 and "a" or false)
    end
    return s .. dot("$S$", "(0,0,0)", "right", "black")
  end,
  ["lines skew"] = function()
    local s = ""
    for i = 1, 4 do
      local x, z = 3.4 - 0.85 * i, 0.55 * (i - 1)
      s = s .. line(sub("g", i), ("(%.4f,0,%.4f)"):format(x, 1.65 - z), ("(%.4f,3,%.4f)"):format(x, z), shades[i], ",pos=0.95", i == 1 and "a" or false)
    end
    return s
  end,
  ["line plane"] = function()
    local s = level("$E$", 0, "black!40", nil, "E")
    for i, w in ipairs { 0, -35, -70 } do s = s .. ray(sub("g", i), w, { 1.5, 0.6, 1.1 }, w == 0 and 2.4 or w == -35 and 2.25 or 1.7, shades[i == 3 and 4 or i], i == 1 and "a" or false, 0.6) end
    return s .. dot("$S$", "(1.5,0.6,1.1)", "above", "black")
      .. ("\\cartPoint[label=none,color=cartresult]{(1.5,%.4f,0)}\\cartPoint[label=none,color=cartresult]{(1.5,%.4f,0)}"):format(0.6 + 1.1 / math.tan(math.rad(35)), 0.6 + 1.1 / math.tan(math.rad(70)))
  end,
}
local words = {
  ["planes parallel"] = { "parallele Ebenen", "parallel planes" }, ["planes pencil"] = { "Ebenenbüschel", "pencil of planes" }, ["planes point"] = { "nur ein gemeinsamer Punkt", "only one common point" },
  ["lines parallel"] = { "parallele Geraden", "parallel lines" }, ["lines pencil"] = { "Geradenbüschel", "pencil of lines" }, ["lines space"] = { "gemeinsamer Punkt im Raum", "common point in space" },
  ["lines skew"] = { "paarweise windschief", "skew in pairs" }, ["line plane"] = { "eine Gerade ist parallel", "one line is parallel" },
}
M.pictures = pictures
function M.picture(q)
  return X.render(q, "\\cartFamilyPicture", pictures, words)
end
return M
