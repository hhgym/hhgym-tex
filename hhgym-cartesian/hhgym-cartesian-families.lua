-- hhgym-cartesian-families.lua -- Bibliothek planes: mehrere Elemente einer Schar zeichnen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Rechnung: hhgym-cartesian-calc-families.lua
local C = require("hhgym-cartesian")
local O = require("hhgym-cartesian-calc-objects")
local P = require("hhgym-cartesian-calc-planes")
local F = require("hhgym-cartesian-calc-families")
local K = require("hhgym-base")
local set, trim, list = C.set, K.trim, C.list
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
