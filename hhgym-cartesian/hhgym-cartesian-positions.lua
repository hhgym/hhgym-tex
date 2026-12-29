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
  if r.ball then return C.ballintersection(op, r, N) end
  if not draw(r, op.name and trim(op.name) or r.point and "S" or "s") then O.fail(table.concat(N, ", ") .. ": kein Schnittpunkt und keine Schnittgerade (" .. r.kind .. ")") end
end

-- Entscheidungsbaum
local schemeknown = set "highlight,results,color,scale,width,texts"
function M.scheme(q)
  local m = C.options(q.opts, schemeknown, "\\cartPositionScheme")
  local s, err = O.guarded(function()
    local art, path = trim(C.clock(q.expr)), {}
    local arts = { ["point line"] = 1, ["point plane"] = 1, lines = 1, ["plane lines"] = 1, ["line plane"] = 1, planes = 1, ["three planes"] = 1 }
    local brief = {}
    if not arts[art] and not R.trees[art] then
      local r, G, F, A = R.classify(list(art))
      art, path = r.art, r.path
      if bool(m.results, true) and bool(m.highlight, true) then brief = R.brief(r, G, F, A, { lang = q.lang }) end
      if not bool(m.highlight, true) then path = {} end
    end
    local function height(d) return brief[d] and brief[d][2] or 0 end
    -- jede Formelzeile hoechstens so breit wie der Kasten
    local function result(b)
      if not b then return "" end
      local L = {}
      for x in (b[1]:gsub("%$\\\\%$", "$\1$") .. "\1"):gmatch("(.-)\1") do L[#L + 1] = x:find("^%$[^$]*%$$") and "\\cartfit{" .. x .. "}" or x end
      local t = table.concat(L, "\\\\")
      return "\\\\[2pt]{\\normalfont\\scriptsize\\arraycolsep=1pt " .. t .. "}"
    end
    local y = { [0] = 0 }          -- Hoehen der Ebenen des Baums
    local T = R.scheme(art, { lang = q.lang, texts = C.texts(q.opts, "texts") })
    local wide = number(m.width, ({ ["three planes"] = 2.3, spheres = 2.2, circles = 2.2 })[art] or 2.6, "width")
    for d = 1, 3 do y[d] = y[d - 1] + (art == "three planes" and 2.8 or 2.1) + (height(d - 1) + math.max(height(d), brief.result and brief.result[2] or 0)) / 2 end
    local col = q.bw and "black" or m.color or "cartresult"
    local out, leaf = {}, 0
    local on0 = #path > 0
    local count = 0
    -- liefert die Mitte des Teilbaums; on: Knoten auf dem Weg
    local limit = tonumber(m.step) or math.huge      -- Bildfolge: Weg bis zu dieser Tiefe
    C.stepcount(#path + 1)
    local function walk(t, depth, on)
      local seen = on and depth < limit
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
      out[#out + 1] = ("\\node[%s,text width=%.2fcm%s] (cartn%d) at (%.3f,%.3f) {%s};"):format(type(t) == "string" and "cart result" or "cart question", wide - 0.27 + (on and type(t) == "table" and brief[depth] and 0.9 or 0),
        seen and (",draw=" .. col .. ",line width=1.1pt") or "", id, x, -y[depth],
        type(t) == "string" and t .. (seen and result(brief.result) or "") or t[1] .. (seen and result(brief[depth]) or ""))
      for _, e in ipairs(type(t) == "table" and t.E or {}) do
        out[#out + 1] = ("\\draw[cart branch%s] (cartn%d) -- node[cart answer] {%s} (cartn%d);"):format(e[3] and depth + 1 < limit and (",draw=" .. col .. ",line width=1.1pt") or "", id, e[2], e[1])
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
-- Musterbilder zu allen Lagen
------------------------------------------------------------------------
local X = require("hhgym-cartesian-pictures")
local plane, line, dot, level, red = X.plane, X.line, X.dot, X.level, "cartresult"
local two, three = X.two, X.three
local function wall(text, color) return plane(text, "(0,1.5,-1.1)", "(3,0,0)", "(0,0.6,2.2)", color) end
local function floor() return level("$E$", 0) end
local pictures = {
  ["point line on"] = function() return line("$g$", "(0,0,0)", "(0,3,1)", nil, ",pos=0.85") .. dot("$A$", "(0,1.5,0.5)") end,
  ["point line off"] = function() return line("$g$", "(0,0,0)", "(0,3,1)", nil, ",pos=0.85") .. dot("$A$", "(0,1.2,1.2)") end,
  ["point plane on"] = function() return floor() .. dot("$A$", "(1.6,1.5,0)") end,
  ["point plane off"] = function() return floor() .. dot("$A$", "(1.6,2.2,1.2)") end,
  ["lines identical"] = function() return line("$g=h$", "(0,0,0)", "(0,3,1)", nil, ",pos=0.9", "g") .. line(nil, "(0,1.35,0.45)", "(0,3,1)", red, ",dashed", "h") end,
  ["lines parallel"] = function() return line("$g$", "(0,0,0.8)", "(0,3,1.8)") .. line("$h$", "(0,0,0)", "(0,3,1)", "cartarrow", ",pos=below") end,
  ["lines intersecting"] = function() return line("$g$", "(0,0,0)", "(0,3,1.6)", nil, ",pos=0.85") .. line("$h$", "(0,0,1.6)", "(0,3,0)", "cartarrow", ",pos=0.85") .. dot("$S$", "(0,1.5,0.8)") end,
  ["lines skew"] = function() return plane("none", "(0,0,0)", "(3,0,0)", "(0,3.4,0)", "black!30") .. plane("none", "(0,0,1.3)", "(3,0,0)", "(0,3.4,0)", "black!30")
    .. line("$g$", "(1.5,0,1.3)", "(1.5,3.4,1.3)", nil, ",pos=0.85") .. line("$h$", "(3,0.8,0)", "(0,2.6,0)", "cartarrow", ",pos={0.8 below}") end,
  ["line plane contained"] = function() return floor() .. line("$g$", "(2.4,0.3,0)", "(0.8,3.1,0)") end,
  ["line plane parallel"] = function() return floor() .. line("$g$", "(2.4,0.3,1)", "(0.8,3.1,1)") end,
  ["line plane intersecting"] = function() return floor() .. line("$g$", "(1.5,1,-1.2)", "(1.5,2.4,1.2)", nil, ",pos=0.9") .. dot("$S$", "(1.5,1.7,0)", "right") end,
  ["planes identical"] = function() return level("$E=F$", 0, nil, "left", "E", "F") end,
  ["planes parallel"] = function() return level("$E$", 1.1) .. level("$F$", 0, two) end,
  ["planes intersecting"] = function() return floor() .. wall("$F$", two) .. line("$s$", "(0,1.8,0)", "(3,1.8,0)", red, ",pos={0.15 below right}") end,
  ["three planes point"] = function() return plane("$E$", "(-1.5,-1.5,0)", "(3,0,0)", "(0,3,0)") .. plane("$F$", "(0,-1.5,-1.5)", "(0,3,0)", "(0,0,3)", two)
    .. plane("$G$", "(-1.5,0,-1.5)", "(3,0,0)", "(0,0,3)", three) .. dot("$S$", "(0,0,0)", "above right") end,
  ["three planes line"] = function() return plane("$E$", "(0,-1.6,0)", "(3,0,0)", "(0,3.2,0)") .. plane("$F$", "(0,-0.8,-1.3)", "(3,0,0)", "(0,1.6,2.6)", two)
    .. plane("$G$", "(0,0.8,-1.3)", "(3,0,0)", "(0,-1.6,2.6)", three) .. line("$s$", "(0,0,0)", "(3,0,0)", red) end,
  ["three planes prism"] = function() return plane("$E$", "(0,-1.6,-0.6)", "(3,0,0)", "(0,3.2,0)") .. plane("$F$", "(0,-1.3,-1.11)", "(3,0,0)", "(0,1.6,2.72)", two, "left")
    .. plane("$G$", "(0,-0.3,1.61)", "(3,0,0)", "(0,1.6,-2.72)", three) .. line(nil, "(0,-1,-0.6)", "(3,-1,-0.6)", red) .. line(nil, "(0,1,-0.6)", "(3,1,-0.6)", red) .. line(nil, "(0,0,1.1)", "(3,0,1.1)", red) end,
  ["three planes two"] = function() return level("$E$", 0.6) .. level("$F$", -0.6, two) .. wall("$G$", three) .. line(nil, "(0,1.9636,0.6)", "(3,1.9636,0.6)", red) .. line(nil, "(0,1.6364,-0.6)", "(3,1.6364,-0.6)", red) end,
  ["three planes parallel"] = function() return level("$E$", 1.8) .. level("$F$", 0.9, two) .. level("$G$", 0, three) end,
  ["three planes identical"] = function() return level("$E=F=G$", 0, nil, "left", "E", "F") end,
  ["three planes two identical"] = function() return level("$E=F$", 0, nil, "left", "E", "F") .. wall("$G$", three) .. line("$s$", "(0,1.8,0)", "(3,1.8,0)", red, ",pos={0.15 below right}") end,
  ["three planes identical parallel"] = function() return level("$E=F$", 1.1, nil, "left", "E", "F") .. level("$G$", 0, three) end,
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
function M.picture(q)
  return X.render(q, "\\cartPositionPicture", pictures, words, function(k)
    if not k:find(",") then return nil end
    local r = R.classify(list(k))
    return (r.art == "plane lines" and "lines" or r.art) .. " " .. r.kind
  end)
end
return M
