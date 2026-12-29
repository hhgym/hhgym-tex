-- hhgym-cartesian-steps.lua -- Rechenwege aller Rechenbibliotheken setzen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--   M.steps(q)      Rechenweg q.what mit q.opts, q.expr, q.second
--   M.load[name]()  meldet die Rechenwege einer Bibliothek an: equations, positions, metric, products, families;
--                   die der Bibliothek vectors gelten immer
-- way(Kennwort, Befehl ohne \cart, Optionen, f(q, o, m)): f liefert { rows =, tex =, note = } wie in den calc-Modulen
local C = require("hhgym-cartesian")
local O = require("hhgym-cartesian-calc-objects")
local B = require("hhgym-cas-latex")
local St = require("hhgym-cas-steps")
local K = require("hhgym-base")
local M = { load = {} }
local load = M.load
local set, bool, trim, list = C.set, K.bool, K.trim, C.list

local stepknown = {
  combine = set "layout,gap,digits", connect = set "layout,gap,digits", length = set "layout,gap,digits", unit = set "layout,gap,digits",
  midpoint = set "layout,gap,digits,name,ratio", decompose = set "layout,gap,digits,names,store",
}
local function pair(s)
  local L = list(s)
  if #L ~= 2 then O.fail("zwei Punkte erwartet, zum Beispiel {A,B}") end
  return L[1], L[2]
end
local ways = {
  combine = function(q, o) return O.combine(q.expr, o) end,
  connect = function(q, o) local a, b = pair(q.expr) return O.connect(a, b, o) end,
  length = function(q, o) return O.length(q.expr, o) end,
  unit = function(q, o) return O.unit(q.expr, o) end,
  midpoint = function(q, o, m) local a, b = pair(q.expr) return O.divide(a, b, m.ratio, o) end,
  decompose = function(q, o, m)
    local r = O.decompose(q.expr, list(q.second), o)
    if m.store then B.names[trim(m.store)] = r.matrix end
    return r
  end,
}
local stepnames = {}
local function way(what, name, known, f) stepknown[what], stepnames[what], ways[what] = set(known), name, f end

function load.equations()
  local P = require("hhgym-cartesian-calc-planes")
  local Ball = require("hhgym-cartesian-calc-spheres")
  way("convert", "Convert", "layout,gap,from,to,method,variables", function(q, o, m)
    if Ball.balls[trim(q.expr)] then o.to = m.to return Ball.convert(trim(q.expr), o) end
    o.from, o.method = m.from, m.method
    return P.convert(q.expr, m.to, o)
  end)
  way("test", "Test", "layout,variables", function(q, o) return P.test(q.expr, q.second, o) end)
  way("traces", "TracePointSteps", "layout,variables,names", function(q, o) return P.traces(q.expr, o) end)
  way("tracelines", "TraceLineSteps", "layout,variables", function(q, o) return P.tracelines(q.expr, o) end)
  way("system", "System", "layout,variables,store", function(q, o, m)
    local r = P.system(list(q.expr), o)
    if m.store then O.clear(m.store) B.names[trim(m.store)] = r.matrix end
    return r
  end)
end
function load.positions()
  local R = require("hhgym-cartesian-calc-positions")
  local Ball = require("hhgym-cartesian-calc-spheres")
  way("position", "Position", "layout,variables,name,gap", function(q, o, m)
    local r = R.steps(list(q.expr), o)
    local gap = bool(m.gap, false)
    m.gap = nil                              -- das Kaestchen steht im Antwortsatz
    r.note = gap and r.gap or r.text
    return r
  end)
  way("tangent", "Tangent", "layout,gap,name,variables", function(q, o, m) o.name = m.name return Ball.tangent(list(q.expr), o) end)
end
function load.metric()
  local D = require("hhgym-cartesian-calc-metric")
  way("distance", "Distance", "layout,variables,gap,method,name", function(q, o, m) local N = list(q.expr) o.method = m.method return D.distance(N, o) end)
  way("foot", "Foot", "layout,variables,gap,name", function(q, o) local N = list(q.expr) return D.foot(N, o) end)
  way("angle", "Angle", "layout,variables,gap,digits,name", function(q, o, m) local N = list(q.expr) o.digits = tonumber(m.digits) or 1 return D.angle(N, o) end)
  way("reflect", "Reflect", "layout,variables,gap,name,foot", function(q, o, m)
    local N = list(q.expr)
    if #N ~= 2 then O.fail("zwei Objekte erwartet, zum Beispiel A,E") end
    o.foot = m.foot
    return D.reflect(N[1], N[2], o)
  end)
end
function load.products()
  local Q = require("hhgym-cartesian-calc-products")
  local function product(what, name, known, f)
    way(what, name, "layout,variables,gap," .. known, function(q, o, m)
      o.figure = m.figure
      local gap = bool(m.gap, false)
      o.check = bool(m.check, false) and not gap
      local r = f(list(q.expr), o)
      if gap then r.note = nil end           -- der Zusatz wuerde das Ergebnis verraten
      return r
    end)
  end
  product("dot", "Dot", "", Q.dot)
  product("project", "Project", "name", Q.project)
  product("cross", "Cross", "name,check", Q.cross)
  product("triple", "Triple", "", Q.triple)
  product("area", "Area", "name,figure", Q.area)
  product("volume", "Volume", "name,figure", Q.volume)
  product("hesse", "Hesse", "", function(N, o) return Q.hesse(N[1] or "", o) end)
end
function load.families()
  local F = require("hhgym-cartesian-calc-families")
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
end

function M.steps(q)
  local m = C.options(q.opts, stepknown[q.what],  "\\cart" .. (stepnames[q.what] or q.what:gsub("^%l", string.upper)))
  local o = { lang = q.lang, digits = tonumber(m.digits) or 2, names = m.names, name = m.name }
  o.variables = m.variables
  q.expr, q.second = C.clock(q.expr), C.clock(q.second)
  local r, err = O.guarded(ways[q.what], q, o, m)
  if not r then C.warn(err) return "\\textbf{??}" end
  local extra = (r.note or r.why) and 1 or 0
  C.stepcount(#r.rows + extra)
  if C.scenedim() then C.names() end
  local layout = m.layout or "lines"
  if not ({ lines = 1, display = 1, result = 1 })[layout] then C.warn("layout: erwartet wird lines, display oder result") layout = "lines" end
  local gap = bool(m.gap, false)
  local function box(s) return gap and "\\cartgap{$" .. s .. "$}" or s end
  if layout == "result" then
    if not r.tex then return "\\text{" .. (r.note or r.message or St.word(o, "unendlich viele Lösungen", "infinitely many solutions")) .. "}" end
    return "\\ensuremath{" .. box(r.tex) .. "}"
  end
  if gap and r.tex then
    local e = r.rows[#r.rows]
    if r.whole then e.s = r.whole .. box(e.s:sub(#r.whole + 1)) goto done end
    local a, b = St.split(e.s)
    local rel, rest = b:match("^(\\approx )(.*)$")
    if not rel then rel, rest = b:sub(1, 1), b:sub(2) end
    e.s = a .. rel .. box(rest)
    ::done::
  end
  local limit = tonumber(m.step)
  if limit then                              -- Bildfolge: spaetere Zeilen halten nur den Platz frei
    for i, e in ipairs(r.rows) do
      if i > limit then e.hidden = true elseif i == limit and bool(m.highlight, false) then e.color = "cartnew" end
    end
    for _, k in ipairs { "why", "note" } do
      if r[k] and limit <= #r.rows then r[k] = "\\phantom{" .. r[k] .. "}"
      elseif r[k] and bool(m.highlight, false) and limit == #r.rows + 1 then r[k] = "\\textcolor{cartnew}{" .. r[k] .. "}" end
    end
  end
  if layout == "display" then return St.tex(r.rows) .. (r.note and "\\noindent " .. (r.why and r.why .. " " or "") .. r.note .. " " or "") end
  local s = St.tex(r.rows, true)
  if r.note then s = "\\begin{array}{@{}l@{}}" .. s .. "\\\\\\noalign{\\vskip1ex}" .. (r.why and "\\text{" .. r.why .. "}\\\\" or "") .. "\\text{" .. r.note .. "}\\end{array}" end
  return "\\ensuremath{" .. s .. "}"
end
return M
