-- hhgym-cartesian-positions.lua -- Bibliothek positions: Lagebeziehungen, Schnittgebilde, Entscheidungsschema
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Rechnung: hhgym-cartesian-calc-positions.lua
local C = require("hhgym-cartesian")
local O = require("hhgym-cartesian-calc-objects")
local P = require("hhgym-cartesian-calc-planes")
local R = require("hhgym-cartesian-calc-positions")
local K = require("hhgym-base")
local M = {}
local set, bool, trim, number, list = C.set, K.bool, K.trim, C.number, C.list

C.stepknown.position, C.stepnames.position = set "layout,variables,name,gap", "Position"
C.ways.position = function(q, o, m)
  local r = R.steps(list(q.expr), o)
  local gap = bool(m.gap, false)
  m.gap = nil                              -- das Kaestchen steht im Antwortsatz
  r.note = gap and r.gap or r.text
  return r
end

-- Schnittgebilde im Bild; pairs: je zwei Ebenen
C.known.intersection = set "name,pairs,label,coordinates,dot,color,width,dashed,pos,dist"
function C.commands.intersection(op, s)
  local N = list(s)
  local col = op.color or "cartresult"
  local function draw(r, n)
    if r.point then
      O.set(n, r.point, "point")
      C.names()
      C.commands.point({ color = col, label = op.label, coordinates = op.coordinates, dot = op.dot, pos = op.pos, dist = op.dist }, n)
    elseif r.line then
      r.line.kind = "line"
      P.store(n, P.finish(r.line))
      C.commands.line({ color = col, label = op.label, width = op.width, dashed = op.dashed, pos = op.pos, dist = op.dist }, n)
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
  if not draw(r, op.name and trim(op.name) or r.point and "S" or "s") then O.fail(table.concat(N, ", ") .. ": kein Schnittpunkt und keine Schnittgerade (" .. r.kind .. ")") end
end

-- Entscheidungsbaum
local schemeknown = set "highlight,color,scale,width"
function M.scheme(q)
  local m = C.options(q.opts, schemeknown, "\\cartPositionScheme")
  local s, err = O.guarded(function()
    local art, path = trim(q.expr), {}
    local arts = { lines = 1, ["plane lines"] = 1, ["line plane"] = 1, planes = 1, ["three planes"] = 1 }
    if not arts[art] then
      local r = R.classify(list(art))
      art, path = r.art, r.path
      if not bool(m.highlight, true) then path = {} end
    end
    local T = R.scheme(art, { lang = q.lang })
    local wide = number(m.width, art == "three planes" and 2.3 or 2.6, "width")
    local col = q.bw and "black" or m.color or "cartresult"
    local out, leaf = {}, 0
    local on0 = #path > 0
    local count = 0
    -- liefert die Mitte des Teilbaums; on: Knoten auf dem Weg
    local function walk(t, depth, on)
      count = count + 1
      local id = count
      local x
      if type(t) == "string" then
        x = leaf * (wide + 0.15)
        leaf = leaf + 1
      else
        local X, E_ = {}, {}
        for i = 2, #t do
          local yes = on and path[depth + 1] == i - 1
          local c, cid = walk(t[i][2], depth + 1, yes)
          X[#X + 1] = c
          E_[#E_ + 1] = { cid, t[i][1], yes }
        end
        x = (X[1] + X[#X]) / 2
        t.x, t.E = x, E_
      end
      out[#out + 1] = ("\\node[%s,text width=%.2fcm%s] (cartn%d) at (%.3f,%.3f) {%s};"):format(type(t) == "string" and "cart result" or "cart question", wide - 0.27,
        on and (",draw=" .. col .. ",line width=1.1pt") or "", id, x, -depth * (art == "three planes" and 2.8 or 2.1), type(t) == "string" and t or t[1])
      for _, e in ipairs(type(t) == "table" and t.E or {}) do
        out[#out + 1] = ("\\draw[cart branch%s] (cartn%d) -- node[cart answer] {%s} (cartn%d);"):format(e[3] and (",draw=" .. col .. ",line width=1.1pt") or "", id, e[2], e[1])
      end
      return x, id
    end
    walk(T, 0, on0)
    return ("\\begin{tikzpicture}[cart scheme,x=%scm,y=%scm]"):format(number(m.scale, 1, "scale"), number(m.scale, 1, "scale")) .. table.concat(out) .. "\\end{tikzpicture}"
  end)
  if not s then C.warn(err) return "\\textbf{??}" end
  return s
end
return M
