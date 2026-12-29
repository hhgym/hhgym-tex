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
    local arts = { ["point line"] = 1, ["point plane"] = 1, lines = 1, ["plane lines"] = 1, ["line plane"] = 1, planes = 1, ["three planes"] = 1 }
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
    return ("\\begin{tikzpicture}[x=%scm,y=%scm,cart scheme]"):format(number(m.scale, 1, "scale"), number(m.scale, 1, "scale")) .. table.concat(out) .. "\\end{tikzpicture}"
  end)
  if not s then C.warn(err) return "\\textbf{??}" end
  return s
end
------------------------------------------------------------------------
-- Musterbilder zu allen Lagen: Parallelogramme und Strecken ohne Achsen
------------------------------------------------------------------------
local two, three = "cartarrow!60", "cartline!60"
local function plane(text, p, u, v, color, pos)
  return ("\\cartPlane[shape=parallelogram,label={%s}%s%s]{cartZ: %s+r*%s+s*%s}"):format(text, color and ",color=" .. color or "", pos and ",pos=" .. pos or "", p, u, v)
end
local function line(text, p, q, color, more) return ("\\cartSegment[label={%s},color=%s,width=1.2%s]{%s,%s}"):format(text or "none", color or "cartline", more or "", p, q) end
local function dot(text, p, pos) return ("\\cartPoint[label={%s},color=cartresult,pos=%s]{%s}"):format(text, pos or "above", p) end
local floor = plane("$E$", "(0,0,0)", "(3,0,0)", "(0,3.4,0)")
local function level(text, z, color, pos) return plane(text, "(0,0," .. z .. ")", "(3,0,0)", "(0,3.4,0)", color, pos) end
local function wall(text, color) return plane(text, "(0,1.5,-1.1)", "(3,0,0)", "(0,0.6,2.2)", color) end
local red = "cartresult"
local pictures = {
  ["point line on"] = line("$g$", "(0,0,0)", "(0,3,1)", nil, ",pos=0.85") .. dot("$A$", "(0,1.5,0.5)"),
  ["point line off"] = line("$g$", "(0,0,0)", "(0,3,1)", nil, ",pos=0.85") .. dot("$A$", "(0,1.2,1.2)"),
  ["point plane on"] = floor .. dot("$A$", "(1.6,1.5,0)"),
  ["point plane off"] = floor .. dot("$A$", "(1.6,1.5,1.2)"),
  ["lines identical"] = line("$g=h$", "(0,0,0)", "(0,3,1)", nil) .. line(nil, "(0,0,0)", "(0,3,1)", red, ",dashed"),
  ["lines parallel"] = line("$g$", "(0,0,0.8)", "(0,3,1.8)") .. line("$h$", "(0,0,0)", "(0,3,1)", "cartarrow", ",pos=below"),
  ["lines intersecting"] = line("$g$", "(0,0,0)", "(0,3,1.6)", nil, ",pos=0.85") .. line("$h$", "(0,0,1.6)", "(0,3,0)", "cartarrow", ",pos=0.85") .. dot("$S$", "(0,1.5,0.8)"),
  ["lines skew"] = plane("none", "(0,0,0)", "(3,0,0)", "(0,3.4,0)", "black!30") .. plane("none", "(0,0,1.3)", "(3,0,0)", "(0,3.4,0)", "black!30")
    .. line("$g$", "(1.5,0,1.3)", "(1.5,3.4,1.3)", nil, ",pos=0.85") .. line("$h$", "(3,0.8,0)", "(0,2.6,0)", "cartarrow", ",pos=0.2"),
  ["line plane contained"] = floor .. line("$g$", "(2.4,0.3,0)", "(0.8,3.1,0)"),
  ["line plane parallel"] = floor .. line("$g$", "(2.4,0.3,1)", "(0.8,3.1,1)"),
  ["line plane intersecting"] = floor .. line("$g$", "(1.5,1,-1.2)", "(1.5,2.4,1.2)", nil, ",pos=0.9") .. dot("$S$", "(1.5,1.7,0)", "right"),
  ["planes identical"] = level("$E=F$", 0, nil, "left"),
  ["planes parallel"] = level("$E$", 1.1) .. level("$F$", 0, two),
  ["planes intersecting"] = floor .. wall("$F$", two) .. line("$s$", "(0,1.8,0)", "(3,1.8,0)", red, ",pos={0.15,below right}"),
  ["three planes point"] = plane("$E$", "(-1.5,-1.5,0)", "(3,0,0)", "(0,3,0)") .. plane("$F$", "(0,-1.5,-1.5)", "(0,3,0)", "(0,0,3)", two)
    .. plane("$G$", "(-1.5,0,-1.5)", "(3,0,0)", "(0,0,3)", three) .. dot("$S$", "(0,0,0)", "above right"),
  ["three planes line"] = plane("$E$", "(0,-1.6,0)", "(3,0,0)", "(0,3.2,0)") .. plane("$F$", "(0,-0.8,-1.3)", "(3,0,0)", "(0,1.6,2.6)", two)
    .. plane("$G$", "(0,0.8,-1.3)", "(3,0,0)", "(0,-1.6,2.6)", three) .. line("$s$", "(0,0,0)", "(3,0,0)", red),
  ["three planes prism"] = plane("$E$", "(0,-1.6,-0.6)", "(3,0,0)", "(0,3.2,0)") .. plane("$F$", "(0,-1.3,-1.11)", "(3,0,0)", "(0,1.6,2.72)", two, "left")
    .. plane("$G$", "(0,-0.3,1.61)", "(3,0,0)", "(0,1.6,-2.72)", three) .. line(nil, "(0,-1,-0.6)", "(3,-1,-0.6)", red) .. line(nil, "(0,1,-0.6)", "(3,1,-0.6)", red) .. line(nil, "(0,0,1.1)", "(3,0,1.1)", red),
  ["three planes two"] = level("$E$", 0.6) .. level("$F$", -0.6, two) .. wall("$G$", three) .. line(nil, "(0,1.9636,0.6)", "(3,1.9636,0.6)", red) .. line(nil, "(0,1.6364,-0.6)", "(3,1.6364,-0.6)", red),
  ["three planes parallel"] = level("$E$", 1.8) .. level("$F$", 0.9, two) .. level("$G$", 0, three),
  ["three planes identical"] = level("$E=F=G$", 0, nil, "left"),
  ["three planes two identical"] = level("$E=F$", 0, nil, "left") .. wall("$G$", three) .. line("$s$", "(0,1.8,0)", "(3,1.8,0)", red, ",pos={0.15,below right}"),
  ["three planes identical parallel"] = level("$E=F$", 1.1, nil, "left") .. level("$G$", 0, three),
}
local words = {
  ["point line on"] = { "Punkt auf der Geraden", "point on the line" }, ["point line off"] = { "Punkt nicht auf der Geraden", "point not on the line" },
  ["point plane on"] = { "Punkt in der Ebene", "point in the plane" }, ["point plane off"] = { "Punkt nicht in der Ebene", "point not in the plane" },
  ["lines identical"] = { "identisch", "identical" }, ["lines parallel"] = { "echt parallel", "parallel" }, ["lines intersecting"] = { "Schnittpunkt", "one common point" }, ["lines skew"] = { "windschief", "skew" },
  ["line plane contained"] = { "Gerade in der Ebene", "line in the plane" }, ["line plane parallel"] = { "echt parallel", "parallel" }, ["line plane intersecting"] = { "Schnittpunkt", "one common point" },
  ["planes identical"] = { "identisch", "identical" }, ["planes parallel"] = { "echt parallel", "parallel" }, ["planes intersecting"] = { "Schnittgerade", "line of intersection" },
  ["three planes point"] = { "ein gemeinsamer Punkt", "one common point" }, ["three planes line"] = { "gemeinsame Gerade", "common line" }, ["three planes prism"] = { "drei parallele Geraden", "three parallel lines" },
  ["three planes two"] = { "zwei echt parallel", "two parallel" }, ["three planes parallel"] = { "alle echt parallel", "all parallel" }, ["three planes identical"] = { "alle identisch", "all identical" },
  ["three planes two identical"] = { "zwei identisch, Schnittgerade", "two identical, common line" }, ["three planes identical parallel"] = { "zwei identisch, echt parallel", "two identical, parallel" },
}
M.pictures = pictures
local pictureknown = set "caption,scale"
function M.picture(q)
  local m = C.options(q.opts, pictureknown, "\\cartPositionPicture")
  local s, err = O.guarded(function()
    local k = trim(q.expr)
    if not pictures[k] then
      if not k:find(",") then O.fail("\\cartPositionPicture: die Lage '" .. k .. "' gibt es nicht") end
      local r = R.classify(list(k))
      k = (r.art == "plane lines" and "lines" or r.art) .. " " .. r.kind
    end
    local t = ("\\begin{cartscene}[scale=%g]%s\\end{cartscene}\\cartClear{cartZ}"):format(number(m.scale, 0.8, "scale"), pictures[k])
    if bool(m.caption, false) then t = "\\begin{tabular}[b]{@{}c@{}}" .. t .. "\\\\ \\footnotesize " .. words[k][q.lang == "en" and 2 or 1] .. "\\end{tabular}" end
    return t
  end)
  if not s then C.warn(err) return "\\textbf{??}" end
  return s
end
return M
