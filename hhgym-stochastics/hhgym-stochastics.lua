-- hhgym-stochastics.lua -- Rechenkern von hhgym-stochastics (Baeume, Tafeln, Einheitsquadrat)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Modelle und Wahrscheinlichkeiten: hhgym-stochastics-calc-probability.lua, Brueche: hhgym-cas-rational.lua.
-- Die Funktionen bekommen eine Tabelle q: spec (Modell als Text), opts (Optionen als Text),
-- language, notation, complement, format, digits, solutions, bei Textbefehlen expr.
-- M.run zeichnet und schreibt eine Ergebnisdatei, die uebrigen geben LaTeX-Text zurueck.
local M = {}
local K = require("hhgym-base")
local Q = require("hhgym-cas-rational")
local P = require("hhgym-stochastics-calc-probability")
local S = require("hhgym-cas-expr")
local D = require("hhgym-base-draw")
local warn = K.warner("hhgym-stochastics")
M.warn = warn
local R = D.reader("hhgym-stochastics")
local max, min, fmt = math.max, math.min, K.fmt
local list, strip = P.list, K.stripbraces

------------------------------------------------------------------------
-- 1. Eingabe
------------------------------------------------------------------------
local known = D.set(P.keys .. ";model;format;digits;notation;complement;reduce;labels;colors;name;"
  .. "reversed;order;reveal;grow;level distance;sibling distance;edges;show;highlight;probabilities;"
  .. "stage index;frequencies;prune;lattice;nodes;root;gaps;seed;"
  .. "cell width;cell height;head width;transpose;sums;sum label;size;areas;"
  .. "bayes;symbols;terms;equation;parts;prefix")
M.known = known
local modelkeys = D.set("events;urn;outcomes;stages;bernoulli;tree")

-- Leerzeichen hinter Makronamen (von \detokenize) entfernen, wo sie nichts trennen
local function clean(s) return type(s) == "string" and (s:gsub("(\\%a+)%s+(%A)", "%1%2")) or s end
function M.read(q)
  for _, k in ipairs { "spec", "opts", "expr", "left", "right" } do q[k] = clean(q[k]) end
  local own, set = false, {}
  for _, it in ipairs(K.parse(q.opts or "").order) do
    if P.split(it.k) and it.v then own = true; set[#set + 1] = it.raw
    elseif modelkeys[it.k] then own = true end
  end
  local m, rest = {}, {}
  for _, it in ipairs(K.parse(q.opts or "").order) do
    if P.split(it.k) and it.v then -- Angabe des Modells
    elseif known[it.k] then m[it.k] = it.v == nil and true or it.v
      if D.set(P.keys)[it.k] then set[#set + 1] = it.raw end
    else rest[#rest + 1] = it.raw end
  end
  m.rest = table.concat(rest, ",")
  local text = table.concat(set, ",")
  if not own then text = (q.spec or "") .. "," .. text end
  local model = P.model(text, { warn = warn, language = q.language })
  if not model then warn("kein Modell: Angaben fehlen (\\stochModel oder Optionen wie urn=..)") return nil, m end
  m.de = q.language ~= "en"
  m.format = m.format or q.format or "auto"
  if m.format == "auto" then m.format = model.style or "fraction" end
  m.digits = math.tointeger(tonumber(m.digits or q.digits))
  m.notation = m.notation or q.notation or "auto"
  if m.notation == "auto" then m.notation = m.de and "index" or "bar" end
  m.complement = m.complement or q.complement or "overline"
  m.reduce = K.bool(m.reduce, false)
  m.solutions = q.solutions
  m.names = {}
  for _, it in ipairs(K.parse(type(m.labels) == "string" and m.labels or "").order) do
    if it.v then m.names[it.k:gsub("%s", "")] = it.v end
  end
  m.fills = {}
  for _, it in ipairs(K.parse(type(m.colors) == "string" and m.colors or "").order) do
    if it.v then m.fills[it.k:gsub("%s", "")] = it.v end
  end
  return model, m
end

------------------------------------------------------------------------
-- 2. Zahlen, Namen, Ereignisse setzen
------------------------------------------------------------------------
local function decimal(x, digits, de, small)      -- small: kleinster Betrag, der nicht als 0 gilt
  local ax = math.abs(x)
  -- kaufmaennisch runden: 0.03125 wird 0.0313
  local s = fmt(digits < 10 and ax < 1e6 and x + (x < 0 and -1e-13 or 1e-13) * max(1, ax) or x, digits)
  local cut = math.abs(tonumber(s) - x) > 1e-13 * max(1, ax)
  if tonumber(s) == 0 and ax > (small or 1e-14) then
    if ax >= 1e-6 then return decimal(x, digits + 2, de, small) end
    local a, e = string.format("%.2e", x):match("^(.-)e(.*)$")
    a = a:gsub("0+$", ""):gsub("%.$", "")
    return a:gsub("%.", de and "{,}" or ".") .. "\\cdot 10^{" .. math.tointeger(tonumber(e)) .. "}", true
  end
  local i, f = s:match("^(%-?%d+)%.?(%d*)$")
  local n = i:gsub("^%-", "")
  if #n > 4 then n = n:reverse():gsub("(%d%d%d)", "%1,\\"):reverse():gsub("^\\,", "") end
  i = (i:sub(1, 1) == "-" and "-" or "") .. n
  return f == "" and i or i .. (de and "{,}" or ".") .. f, cut
end
M.decimal, M.clean = decimal, clean
-- Wahrscheinlichkeit; zweites Ergebnis: gerundet?
function M.number(v, m, raw)
  if not v then return "?" end
  local f = m.format
  if f == "fraction" and Q.exact(v) then
    local n, d = v.n, v.d
    if raw and not m.reduce then n, d = raw[1], raw[2] end
    if d == 1 or n == 0 or n == d then return tostring(n // d) end
    return "\\stochfrac{" .. n .. "}{" .. d .. "}"
  elseif f == "percent" then
    local s, cut = decimal(Q.value(v) * 100, m.digits or 2, m.de, m.small)
    return s .. "\\stochpercent ", cut
  end
  return decimal(Q.value(v), m.digits or 4, m.de, m.small)
end
function M.amount(v, m)
  if not v then return "?" end
  return decimal(Q.value(v), 2, m.de)
end
local number, amount = M.number, M.amount

local function isword(s) return s:match("^[%a\128-\255][%a\128-\255%-% ]+$") end
-- Name fuer den Mathematikmodus
local function name(s, m)
  local t = m.names[s:gsub("%s", "")]
  if t then return t:match("^%$(.*)%$$") or "\\text{" .. t .. "}" end
  return isword(s) and "\\text{" .. s .. "}" or s
end
local function eventtex(model, E, m)
  if model.kind == "cells" then
    local L = {}
    for i, s in ipairs(model.names) do L[i] = name(s, m) end
    L.all = "\\Omega"
    -- eigene Namen fuer Gegenereignisse
    local function own(a)
      if a.op == "not" and a[1].op == "set" then
        local s = S.tex(a, model.names, "overline"):gsub("%s", "")
        if m.names[s] then L[#L + 1] = name(s, m) return { op = "set", i = #L } end
      end
      if a[1] then return { op = a.op, own(a[1]), a[2] and own(a[2]) } end
      return a
    end
    return (S.tex(own(E.ast), L, m.complement))
  end
  local s = E.raw or "E"
  s = s:gsub("(%d+)%s*:%s*", "%1{:}\\,")
  for _, l in ipairs(model.labels) do
    if isword(l) then
      local at = s:find(l, 1, true)
      while at do
        local a, b = s:sub(at - 1, at - 1), s:sub(at + #l, at + #l)
        local t = l
        if not a:match("[%a\\{]") and not b:match("%a") then t = "\\text{" .. l .. "}" s = s:sub(1, at - 1) .. t .. s:sub(at + #l) end
        at = s:find(l, at + #t, true)
      end
    end
  end
  s = s:gsub(">=", "\\ge "):gsub("<=", "\\le "):gsub("~=", "\\ne "):gsub("%.%.", "\\text{..}")
  for w, t in pairs(m.de and { same = "alle gleich", distinct = "alle verschieden", ["and"] = " und ", ["or"] = " oder ", ["not"] = "nicht " }
    or { same = "all equal", distinct = "all different", ["and"] = " and ", ["or"] = " or ", ["not"] = "not " }) do
    s = s:gsub("%f[%a\\]" .. w .. "%f[%A]", "\\text{" .. t .. "}")
  end
  return (s:gsub("%f[%a\\]sum%f[%A]", m.de and "\\text{Summe}" or "\\text{sum}"):gsub("%f[%a\\]max%f[%A]", "\\max"):gsub("%f[%a\\]min%f[%A]", "\\min"):gsub("%*", "{*}"))
end
M.eventtex = eventtex
function M.Ptex(a, b, m)
  if not b then return "P(" .. a .. ")" end
  if m.notation == "bar" then return "P(" .. a .. " \\mid " .. b .. ")" end
  return "P_{" .. b .. "}(" .. a .. ")"
end
local Ptex = M.Ptex
-- Textbefehl q: f(R, m, Ausdruck) mit dem Modell R und den Optionen m aus read(q); Fehler ergeben ??
function M.answer(read, q, f)
  local ok, s = pcall(function()
    local R_, m = read(q)
    if m.rest ~= "" then warn("unbekannte Option: " .. m.rest) end
    return f(R_, m, K.trim(strip(q.expr or "")))
  end)
  if not ok then warn(tostring(s)) return q.raw and "0" or "\\text{??}" end
  return s
end
local function nodetex(model, node, m)      -- Name eines Knotens, Mathematikmodus
  if model.kind == "cells" then return eventtex(model, node.literal, m) end
  return name(node.label, m)
end
local function nodekey(model, node, m)
  return (model.kind == "cells" and S.tex(node.literal.ast, model.names, "overline") or node.label):gsub("%s", "")
end

-- geschaetzte Breite in cm bei \small
local function width(s)
  if not s then return 0 end
  s = s:gsub("%$", "")
  local w = 0
  s = s:gsub("\\stochfrac(%b{})(%b{})", function(a, b) w = w + max(width(a), width(b)) * 0.75 + 0.08 return "" end)
  s = s:gsub("\\stochgap%a*(%b{})", function(a) w = w + max(0.6, width(a:sub(2, -2))) return "" end)
  s = s:gsub("\\stochpercent ?", function() w = w + 0.35 return "" end)
  s = s:gsub("\\text ?", ""):gsub("\\overline", ""):gsub("\\[%,%;]", ""):gsub("\\mid", "|")
  s = s:gsub("\\cdot ?", function() w = w + 0.25 return "" end):gsub("\\%a+ ?", function() w = w + 0.36 return "" end)
  s = s:gsub("_", ""):gsub("[{}]", "")
  for c in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
    w = w + (c:match("[,%.%(%)|]") and 0.09 or c:match("%u") and 0.26 or c:match("=") and 0.45 or c == " " and 0.1 or c:match("%d") and 0.175 or 0.17)
  end
  return w
end
M.width = width

-- Luecken: gaps=true (ein Drittel) | Anzahl | all | computed; liefert eine Funktion slot(text, gegeben)
-- in zwei Durchgaengen: slot sammelt, choose waehlt aus.
local function gapper(m)
  local G = { list = {} }
  local v = m.gaps
  function G.slot(text, given)
    if not v or v == "false" or text == "" then return function() return text end end
    local s = { given = given }
    G.list[#G.list + 1] = s
    return function()
      if not s.open then return text end
      return (m.solutions and "\\stochgapvalue{" or "\\stochgap{") .. text .. "}"
    end
  end
  function G.choose()
    if not v or v == "false" then return end
    local L = G.list
    if v == "all" or v == "computed" then
      for _, s in ipairs(L) do s.open = v == "all" or not s.given end
      return
    end
    local n = v == true and math.ceil(#L / 3) or math.tointeger(tonumber(v)) or 0
    local r = require("hhgym-base-worksheet").dice(math.floor(R.num(m.seed, 1)), "gaps")
    local I = {}
    for i = 1, #L do I[i] = i end
    r.shuffle(I)
    for i = 1, min(n, #L) do L[I[i]].open = true end
  end
  return G
end

-- Ereignisse aus highlight
local function events(model, m)
  local T = {}
  if type(m.highlight) == "string" then
    for _, e in ipairs(list("{" .. m.highlight .. "}")) do
      local E = model:event(strip(e))
      if E then T[#T + 1] = E end
    end
  end
  return T
end
local function hue(i) return "stoch" .. ((i - 1) % 6 + 1) end

M.gapper, M.hue = gapper, hue

-- Schritte: reveal=2 zeichnet alles nach Schritt 2 unsichtbar (die Groesse bleibt),
-- reveal=beamer legt Schritt k auf Folie k. step(k, f) fuehrt f mit den Ausgaben von Schritt k aus.
local function stepper(m, o)
  local v = m.reveal
  if v == nil or v == true or v == "all" or v == "false" then return function(_, f) f() end end
  local first = type(v) == "string" and v:match("^%s*beamer%s*%+?%s*(%d*)%s*$")
  if first then
    first = tonumber(first) or 0
    return function(k, f)
      if k + first <= 1 then return f() end
      o:emit("\\uncover<" .. k + first .. "->{") f() o:emit("}")
    end
  end
  local n = R.num(v, 1)
  return function(k, f)
    if k <= n + 1e-6 then return f() end
    o:emit("\\begin{stochinvisible}") f() o:emit("\\end{stochinvisible}")
  end
end

local function ordering(model, m, only)
  local o = model:order(list(m.order), only)
  if K.bool(m.reversed, false) then
    local r = {}
    for i = #o, 1, -1 do r[#r + 1] = o[i] end
    return r
  end
  return o
end
-- steht die Wahrscheinlichkeit unmittelbar in den Angaben?
local function isgiven(model, node, joint)
  if model.kind ~= "cells" then return false end
  local function same(a, b)
    for _, c in ipairs(model.cells) do if S.holds(a.ast, c) ~= S.holds(b.ast, c) then return false end end
    return true
  end
  for _, g in ipairs(model.givens) do
    if g.E then
      if joint or node.depth == 1 then
        if not g.F and same(g.E, joint and node.event or node.literal) then return true end
      elseif g.F and same(g.E, node.literal) and same(g.F, node.parent.event) then return true end
    end
  end
  return false
end

------------------------------------------------------------------------
-- 3. Baumdiagramm
------------------------------------------------------------------------
local dirs = {
  right = { at = function(d, c) return { d, -c } end, out = "east", into = "west", a1 = 0, a2 = 180 },
  left = { at = function(d, c) return { -d, -c } end, out = "west", into = "east", a1 = 180, a2 = 0 },
  down = { at = function(d, c) return { c, -d } end, out = "south", into = "north", a1 = -90, a2 = 90 },
  up = { at = function(d, c) return { c, d } end, out = "north", into = "south", a1 = 90, a2 = -90 },
}
local function direction(m, default)
  local g = m.grow or default
  if not dirs[g] then warn("grow=" .. tostring(g) .. " unbekannt (right, left, down, up)") g = default end
  return dirs[g], g == "right" or g == "left"
end
local function edge(o, m, dir, a, b, style, label)
  local kind = m.edges or "straight"
  local from, to = "(" .. a .. "." .. dir.out .. ")", "(" .. b .. "." .. dir.into .. ")"
  local tail = label and " node[stoch probability, pos=" .. label.pos .. "] {" .. label.text .. "}" or ""
  local path
  if kind == "curved" then path = from .. " to[out=" .. dir.a1 .. ", in=" .. dir.a2 .. "]" .. tail .. " " .. to
  elseif kind == "elbow" then
    local flat = dir.a1 == 0 or dir.a1 == 180
    local s = (dir.a1 == 180 or dir.a1 == -90) and "-0.35" or "0.35"
    path = from .. " -- ++(" .. (flat and s .. ",0) |- " or "0," .. s .. ") -| ") ..
      (label and "node[stoch probability, pos=0.8] {" .. label.text .. "} " or "") .. to
  else path = from .. " --" .. tail .. " " .. to end
  o:emit("\\path[" .. style .. "] " .. path .. ";")
end

local function pathtex(model, node, m)
  local L, n = {}, node
  while n.parent do table.insert(L, 1, nodetex(model, n, m)) n = n.parent end
  if model.kind == "cells" then return table.concat(L, " \\cap ") end
  local digits
  for _, s in ipairs(L) do if s:match("%d") or s:match("\\text") then digits = true end end
  return digits and "(" .. table.concat(L, ",") .. ")" or table.concat(L)
end
local function producttex(node, m)
  local F, n = {}, node
  while n.parent do
    table.insert(F, 1, n.p and (number(n.p, m, n.raw)) or strip(n.text or "?"):gsub("%$", ""))
    n = n.parent
  end
  for i, s in ipairs(F) do if s:match("^[^%(]*%-") and #F > 1 then F[i] = "(" .. s .. ")" end end
  return table.concat(F, " \\cdot ")
end
M.producttex = producttex
local shows = {
  paths = function(model, n, m) return pathtex(model, n, m) .. "\\vphantom{(b}" end,
  probabilities = function(_, n, m) return n.P and (number(n.P, m)) or producttex(n, m) end,
  products = function(_, n, m)
    if not n.P then return producttex(n, m) end
    local s, cut = number(n.P, m)
    return producttex(n, m) .. (cut and " \\approx " or " = ") .. s
  end,
  equations = function(model, n, m)
    local s, cut = number(n.P, m)
    return "P(" .. pathtex(model, n, m) .. ")" .. (cut and " \\approx " or " = ") .. s
  end,
  frequencies = function(_, n, m) return amount(n.n, m) end,
  count = function(model, n, m) return "X=" .. tostring(n.leaf and n.leaf.x or "?") end,
}

local function lattice(model, m, o)
  if model.kind ~= "tree" or not model.stagecount or #model.labels ~= 2 or not model.merging then
    warn("lattice braucht ein Experiment mit genau zwei Ausgaengen (bernoulli, urn oder outcomes)") return
  end
  local dir, flat = direction(m, "right")
  local win = model.success or model.labels[1]
  local N, layers = model.stagecount, {}
  -- Zustand: Stufe und Anzahl der Treffer; ein Vertreter genuegt
  for d = 0, N do layers[d] = {} end
  local function walk(node, d, k, p, ways)
    local s = layers[d][k]
    if not s then s = { d = d, k = k, node = node, ways = 0, P = Q.new(0) }; layers[d][k] = s end
    s.ways = s.ways + 1
    s.P = s.P and p and s.P + p
    for _, c in ipairs(node.kids or {}) do walk(c, d + 1, k + (c.label == win and 1 or 0), p and c.p and p * c.p) end
  end
  walk(model.root, 0, 0, Q.new(1))
  local ld, sd = R.num(m["level distance"], flat and 2 or 1.5), R.num(m["sibling distance"], flat and 1.3 or 1.9)
  if not flat and not m["sibling distance"] and type(m.show) == "string" and m.show:find("equations") then
    for k = 0, N do
      local e = layers[N][k]
      if e then sd = max(sd, width("P(" .. (model.success and "X" or name(win, m)) .. "=" .. k .. ")=" .. number(e.P, m)) + 0.3) end
    end
  end
  local kind = m.nodes or "count"
  local E = events(model, m)
  local L = {}
  for d = 0, N do
    for k = d, 0, -1 do
      local s = layers[d][k]
      if s then
        s.id = o.name .. "-" .. d .. "-" .. k
        local t = kind == "paths" and tostring(s.ways) or kind == "probability" and (s.P and (number(s.P, m)) or "?") or tostring(k)
        L[#L + 1] = s
        s.text, s.pos = t, dir.at(d * ld, (d / 2 - k) * sd)
      end
    end
  end
  for _, s in ipairs(L) do o:node("stoch lattice node, name=" .. s.id, s.pos, "$" .. s.text .. "$") end
  for _, s in ipairs(L) do
    for _, c in ipairs(s.node.kids or {}) do
      local t = layers[s.d + 1][s.k + (c.label == win and 1 or 0)]
      local tx = c.p and (number(c.p, m, c.raw)) or strip(c.text or ""):gsub("%$", "")
      o:emit("\\path[stoch edge] (" .. s.id .. ") -- " ..
        (K.bool(m.probabilities, true) and "node[stoch probability, pos=0.5] {$" .. tx .. "$} " or "") .. "(" .. t.id .. ");")
    end
  end
  for i, e in ipairs(E) do      -- Zustaende am Ende, die ganz im Ereignis liegen
    local hit = {}
    for _, l in ipairs(model.leaves) do
      local k = 0
      for _, x in ipairs(l.path) do if x == win then k = k + 1 end end
      if hit[k] ~= false then hit[k] = model:holds(e, l) and true or false end
    end
    for k, v in pairs(hit) do
      if v then o:emit("\\begin{pgfonlayer}{background}\\fill[stoch highlight node, fill=" .. hue(i) .. "] (" .. o.name .. "-" .. N .. "-" .. k .. ") circle[radius=0.48];\\end{pgfonlayer}") end
    end
  end
  for _, w in ipairs(list(m.show)) do
    if w == "count" or w == "probabilities" or w == "equations" then
      for k = 0, N do
        local s = layers[N][k]
        if s then
          local v, cut = number(s.P, m)
          local X = model.success and "X" or name(win, m)
          local t = w == "count" and X .. "=" .. k or w == "equations" and "P(" .. X .. "=" .. k .. ")" .. (cut and " \\approx " or " = ") .. v or v
          o:emit("\\node[stoch leaf, anchor=" .. dir.into .. "] at ([" .. (flat and "xshift" or "yshift") .. "=" ..
            ((dir.a1 == 180 or dir.a1 == -90) and "-" or "") .. "6pt]" .. s.id .. "." .. dir.out .. ") {$" .. t .. "$};")
        end
      end
      break
    end
  end
end

local function drawtree(model, m, o)
  if K.bool(m.lattice, false) then return lattice(model, m, o) end
  local dir, flat = direction(m, "right")
  local root = model:tree((m.order or m.reversed) and ordering(model, m) or model.kind == "cells" and model:order() or nil)
  local E = events(model, m)
  local freq = K.bool(m.frequencies, false)
  if freq and not root.n then warn("frequencies braucht total=..") freq = false end
  -- Zweige ohne hervorgehobene Pfade weglassen
  local function wanted(n)
    if not K.bool(m.prune, false) or #E == 0 then return true end
    for _, e in ipairs(E) do if model:covers(e, n) then return true end end
    return false
  end
  local leaves, nodes, levels, widest, edgewidth = {}, {}, {}, 0, 0
  local G = gapper(m)
  local frac = m.format == "fraction"
  local function walk(n, id)
    n.id = id
    nodes[#nodes + 1] = n
    if n.parent then
      n.tex = "$" .. nodetex(model, n, m) .. (K.bool(m["stage index"], false) and "_{" .. n.depth .. "}" or "") .. "$"
      levels[n.depth] = max(levels[n.depth] or 0, width(n.tex))
      local t = n.p and (number(n.p, m, n.raw)) or strip(n.text or (n.p == nil and not n.text and "?") or ""):gsub("%$", "")
      if model.kind == "cells" and not n.p then t = "" end
      n.slot = G.slot(t, isgiven(model, n))
      edgewidth = max(edgewidth, width(t))
    end
    n.shown = {}
    for _, k in ipairs(n.kids or {}) do if wanted(k) then n.shown[#n.shown + 1] = k end end
    if #n.shown == 0 then
      leaves[#leaves + 1] = n
      n.c = #leaves
      widest = max(widest, width(n.tex))
    end
    for i, k in ipairs(n.shown) do walk(k, id .. "-" .. k.index) end
    if #n.shown > 0 then n.c = (n.shown[1].c + n.shown[#n.shown].c) / 2 end
  end
  walk(root, o.name)
  if #leaves > 300 then warn("Baum mit " .. #leaves .. " Pfaden ist zu gross; events, merge, prune oder lattice benutzen") return end
  G.choose()
  local boxed = freq or next(m.fills) ~= nil
  local sd = flat and (freq and 1.2 or frac and 1.05 or 0.9)
    or max(1.1, widest + (boxed and 0.6 or 0.35), 1.65 * edgewidth + 0.25, freq and 1.4 or 0)
  sd = R.num(m["sibling distance"], sd)
  local base, x = {}, { [0] = 0 }
  local want = {}
  if type(m["level distance"]) == "string" then for _, v in ipairs(list(m["level distance"])) do want[#want + 1] = R.num(v, 2) end end
  for d = 1, 40 do
    if not levels[d] then break end
    local auto = flat and max(2, edgewidth + 1.35) + (levels[d] + (levels[d - 1] or 0)) / 2 - 0.25 or (freq and 1.9 or 1.6)
    x[d] = x[d - 1] + (want[d] or want[#want] or auto)
  end
  local rl = m.root
  if rl == nil and freq then rl = amount(root.n, m) end
  rl = rl and rl ~= "false" and rl ~= true and rl or ""
  local step = stepper(m, o)
  for _, n in ipairs(nodes) do step(n.depth or 0, function()
    local p = dir.at(x[n.depth], (n.c - 1) * sd)
    if not n.parent then o:node((rl == "" and "stoch root" or freq and "stoch frequency" or "stoch node") .. ", name=" .. n.id, p, rl)
    else
      local style, t = "stoch node", n.tex:gsub("%$$", "\\vphantom{b}$")
      if freq then style = "stoch frequency"; t = n.tex .. "\\\\$" .. amount(n.n, m) .. "$" end
      local f = m.fills[nodekey(model, n, m)]
      if f then style = (freq and "stoch frequency" or "stoch ball") .. ", fill=" .. f end
      if model.success then style = style .. (n.label == model.success and ", stoch success" or ", stoch failure") end
      o:node(style .. ", name=" .. n.id, p, t)
    end
  end) end
  local deepest = 0
  for _, n in ipairs(leaves) do deepest = max(deepest, n.depth) end
  -- Hervorhebung unter den Aesten
  if #E > 0 then
    o:emit("\\begin{pgfonlayer}{background}")
    for i, e in ipairs(E) do
      for _, n in ipairs(nodes) do
        if n.parent and model:covers(e, n) then step(n.depth, function()
          edge(o, m, dir, n.parent.id, n.id, "stoch highlight, draw=" .. hue(i) .. ", line width=" .. fmt(max(2, 6 - 2 * (i - 1))) .. "pt")
        end) end
      end
    end
    o:emit("\\end{pgfonlayer}")
  end
  local labelled = K.bool(m.probabilities, true)
  local pos = 0.6
  for _, n in ipairs(nodes) do
    if n.parent then step(n.depth, function()
      local t = n.slot()
      edge(o, m, dir, n.parent.id, n.id, "stoch edge", labelled and t ~= "" and { pos = pos, text = "$" .. t .. "$" } or nil)
    end) end
  end
  -- Spalten hinter den Pfadenden; jede beginnt hinter der breitesten Zelle davor
  local minus = (dir.a1 == 180 or dir.a1 == -90) and "-" or ""
  local column = 0
  for _, w in ipairs(list(m.show)) do
    local f = shows[w]
    if not f then warn("show=" .. w .. " unbekannt (paths, probabilities, products, equations, frequencies, count)")
    elseif w == "count" and not model.success then warn("show=count gibt es nur mit bernoulli")
    else
      column = column + 1
      step(deepest + column, function()
      o:emit("\\begin{scope}[local bounding box=" .. o.name .. "-column" .. column .. "]")
      for _, n in ipairs(leaves) do
        local at
        if column == 1 then
          at = "([" .. (flat and "xshift" or "yshift") .. "=" .. minus .. (flat and "8" or "4") .. "pt]" .. n.id .. "." .. dir.out .. ")"
          if n.depth < deepest then
            local q = dir.at(x[deepest] + levels[deepest] / 2 + 0.3, 0)
            at = flat and "(" .. fmt(q[1]) .. ",0 |- " .. n.id .. ")" or "(0," .. fmt(q[2]) .. " -| " .. n.id .. ")"
          end
        else
          at = flat and "([xshift=" .. minus .. "10pt]" .. o.name .. "-column" .. (column - 1) .. "." .. dir.out .. " |- " .. n.id .. ")"
            or "([yshift=" .. minus .. "4pt]" .. o.name .. "-column" .. (column - 1) .. "." .. dir.out .. " -| " .. n.id .. ")"
        end
        o:emit("\\node[stoch leaf, anchor=" .. dir.into .. "] at " .. at .. " {$" .. f(model, n, m) .. "$};")
      end
      o:emit("\\end{scope}")
      end)
    end
  end
end

------------------------------------------------------------------------
-- 4. Tafel
------------------------------------------------------------------------
-- Schritt, in dem ein Feld erscheint: Angaben zuerst, dann jeweils ein Feld, das sich in seiner
-- Zeile oder Spalte aus den anderen ergibt, zuletzt der Rest der Reihe nach
local function fillorder(nr, nc, given)
  local S, k, open = {}, 1, 0
  for i = 1, nr do S[i] = {} for j = 1, nc do
    if given(i, j) then S[i][j] = 1 else open = open + 1 end
  end end
  if open == nr * nc then      -- ohne Angaben: erst das Innere, dann die Summen
    for i = 1, nr do for j = 1, nc do S[i][j] = (i < nr and j < nc) and 1 or (j == nc and i < nr) and 2 or i < nr and 1 or j < nc and 3 or 4 end end
    return S
  end
  local function alone(i, j)
    local a, b = true, true
    for q = 1, nc do if q ~= j and not S[i][q] then a = false end end
    for q = 1, nr do if q ~= i and not S[q][j] then b = false end end
    return a or b
  end
  while open > 0 do
    local x, y
    for i = 1, nr do for j = 1, nc do if not x and not S[i][j] and alone(i, j) then x, y = i, j end end end
    if not x then for i = 1, nr do for j = 1, nc do if not x and not S[i][j] then x, y = i, j end end end end
    k = k + 1
    S[x][y] = k
    open = open - 1
  end
  return S
end

-- Zeilen- und Spaltenmerkmal: Raster mit Knoten cell[i][j], rows[i], cols[j]
local function grid(model, m)
  local o = ordering(model, m, m.order ~= nil)
  if #o < 2 then
    warn("fuer eine Tafel braucht das Modell zwei Merkmale oder Stufen") return nil
  end
  if K.bool(m.transpose, false) then o[1], o[2] = o[2], o[1] end
  local G = { rows = {}, cols = {}, cell = {} }
  if model.kind == "cells" then
    local a, b = model:tree({ o[1], o[2] }), model:tree({ o[2], o[1] })
    G.rows, G.cols, G.root = a.kids, b.kids, a
    for i, r in ipairs(a.kids) do
      G.cell[i] = {}
      for j, c in ipairs(r.kids) do G.cell[i][j] = c end
    end
  else
    if model.stagecount ~= 2 then
      if #list(m.order) ~= 2 then warn("eine Tafel gibt es fuer Baeume mit zwei Stufen") end
      if model.stagecount ~= 2 then return nil end
    end
    local a, b = model:tree({ o[1], o[2] }), model:tree({ o[2], o[1] })
    if a.find == nil then      -- gegebener Baum: Knoten mit gleichem Namen koennen fehlen
      for _, r in ipairs(a.kids) do r.find = {} for _, c in ipairs(r.kids) do r.find[c.label] = c end end
    end
    if b.find == nil then for _, r in ipairs(b.kids) do r.find = {} end end
    G.rows, G.cols, G.root = a.kids, b.kids, a
    for i, r in ipairs(a.kids) do
      G.cell[i] = {}
      for j, c in ipairs(b.kids) do
        G.cell[i][j] = r.find[c.label] or { P = Q.new(0), n = model.total and Q.new(0), p = Q.new(0), parent = r, depth = 2, label = c.label, none = true }
      end
    end
  end
  return G
end

local function drawtable(model, m, o)
  local G = grid(model, m)
  if not G then return end
  local kinds = list(m.show)
  if #kinds == 0 then
    kinds = { G.root.n and "frequencies" or "probabilities" }
  end
  local nr, nc = #G.rows, #G.cols
  local sums = K.bool(m.sums, true)
  local gaps = gapper(m)
  local E = events(model, m)
  -- Eintraege: r oder c gleich nil heisst Summe
  local function entry(i, j)
    local n = i and j and G.cell[i][j] or i and G.rows[i] or j and G.cols[j] or G.root
    local L = {}
    for _, k in ipairs(kinds) do
      local t
      if k == "frequencies" then t = amount(n.n, m)
        if not G.root.n then t = "?" end
      elseif k == "probabilities" then t = number(n.P, m)
      elseif k == "symbols" then
        if i and j then
          t = model.kind == "cells" and Ptex(eventtex(model, n.event, m), nil, m) or Ptex("(" .. nodetex(model, G.rows[i], m) .. "," .. nodetex(model, G.cols[j], m) .. ")", nil, m):gsub("P%(%((.*)%)%)", "P(%1)")
        elseif i or j then t = Ptex(nodetex(model, n, m), nil, m)
        else t = "1" end
      elseif k == "rows" then      -- Anteile an der Zeile
        local a, b = n.P, i and G.rows[i].P or Q.new(1)
        t = a and b and not Q.iszero(b) and number(a / b, m) or "?"
      elseif k == "columns" then
        local a, b = n.P, j and G.cols[j].P or Q.new(1)
        t = a and b and not Q.iszero(b) and number(a / b, m) or "?"
      else warn("show=" .. k .. " unbekannt (probabilities, frequencies, symbols, rows, columns)") t = "" end
      if t == "?" then t = "" end
      L[#L + 1] = gaps.slot(t, not i and not j or (i and j and isgiven(model, n, true)) or ((i or j) and not (i and j) and isgiven(model, n)))
    end
    return L
  end
  local step = stepper(m, o)
  local when
  if m.reveal then
    when = fillorder(nr + (sums and 1 or 0), nc + (sums and 1 or 0), function(i, j)
      if model.kind ~= "cells" then return false end
      if i > nr and j > nc then return true end
      if i <= nr and j <= nc then return isgiven(model, G.cell[i][j], true) end
      return isgiven(model, i <= nr and G.rows[i] or G.cols[j])
    end)
  end
  local T = {}
  for i = 1, nr + (sums and 1 or 0) do
    T[i] = {}
    for j = 1, nc + (sums and 1 or 0) do T[i][j] = entry(i <= nr and i or nil, j <= nc and j or nil) end
  end
  gaps.choose()
  local cw, hw = 0, 0
  for i, r in ipairs(T) do for j, L in ipairs(r) do for _, f in ipairs(L) do cw = max(cw, width(f())) end end end
  local st = m["sum label"]
  if type(st) ~= "string" then st = m.de and "Summe" or "Total" end
  local heads, sides = {}, {}
  for j, c in ipairs(G.cols) do heads[j] = "$" .. nodetex(model, c, m) .. "$" end
  for i, r in ipairs(G.rows) do sides[i] = "$" .. nodetex(model, r, m) .. "$" end
  if sums then heads[nc + 1], sides[nr + 1] = st, st end
  for _, s in ipairs(heads) do cw = max(cw, width(s)) end
  for _, s in ipairs(sides) do hw = max(hw, width(s)) end
  cw = R.num(m["cell width"], max(1, cw + 0.35))
  local plain = m.format ~= "fraction" or not table.concat(kinds, ","):match("[pr]o[bw]") and not table.concat(kinds, ","):match("columns")
  local ch = R.num(m["cell height"], (plain and 0.62 or 0.85) * (#kinds > 1 and (#kinds * 0.75) or 1))
  hw = R.num(m["head width"], max(0.9, hw + 0.4))
  local hh = 0.62
  local W, H = hw + #heads * cw, hh + #sides * ch
  local function box(i, j) return hw + (j - 1) * cw, -hh - (i - 1) * ch, hw + j * cw, -hh - i * ch end
  -- Hervorhebung
  for k, e in ipairs(E) do
    for i = 1, nr do
      for j = 1, nc do
        local n = G.cell[i][j]
        if not n.none and model:covers(e, n) == true then
          local a, b, c, d = box(i, j)
          local s = 0.05 + 0.07 * (k - 1)
          o:emit("\\path[stoch highlight cell, fill=" .. hue(k) .. "] " .. o:co({ a + s, b - s }) .. " rectangle " .. o:co({ c - s, d + s }) .. ";")
        end
      end
    end
  end
  for j, s in ipairs(heads) do
    o:node("stoch head, name=" .. o.name .. "-0-" .. (j > nc and "s" or j), { hw + (j - 0.5) * cw, -hh / 2 }, s)
  end
  for i, s in ipairs(sides) do
    o:node("stoch head, name=" .. o.name .. "-" .. (i > nr and "s" or i) .. "-0", { hw / 2, -hh - (i - 0.5) * ch }, s)
  end
  for i, r in ipairs(T) do
    for j, L in ipairs(r) do
      local t = {}
      for k, f in ipairs(L) do local s = f() t[k] = s == "" and "" or "$" .. s .. "$" end
      step(when and when[i][j] or 0, function()
        o:node("stoch cell" .. ((i > nr or j > nc) and ", stoch sum" or "") .. ", name=" .. o.name .. "-" .. (i > nr and "s" or i) .. "-" .. (j > nc and "s" or j),
          { hw + (j - 0.5) * cw, -hh - (i - 0.5) * ch }, table.concat(t, "\\\\"))
      end)
    end
  end
  for j = 2, #heads do
    local x = hw + (j - 1) * cw
    if j <= nc then o:line("stoch table line", { x, 0 }, { x, -H }) end
  end
  for i = 2, #sides do
    local y = -hh - (i - 1) * ch
    if i <= nr then o:line("stoch table line", { 0, y }, { W, y }) end
  end
  o:line("stoch table rule", { hw, 0 }, { hw, -H })
  o:line("stoch table rule", { 0, -hh }, { W, -hh })
  if sums then
    o:line("stoch table rule", { W - cw, 0 }, { W - cw, -H })
    o:line("stoch table rule", { 0, -H + ch }, { W, -H + ch })
  end
  o:rect("stoch table frame", 0, 0, W, -H)
end

------------------------------------------------------------------------
-- 5. Einheitsquadrat
------------------------------------------------------------------------
-- Mitten so verschieben, dass Beschriftungen der Breite w nicht aufeinander liegen
local function spread(c, w)
  local p = { table.unpack(c) }
  for _ = 1, 200 do
    local moved
    for i = 2, #p do
      local need = (w[i] + w[i - 1]) / 2 + 0.12
      local d = need - (p[i] - p[i - 1])
      if d > 1e-4 then p[i - 1], p[i] = p[i - 1] - d / 2, p[i] + d / 2; moved = true end
    end
    if not moved then break end
  end
  return p
end
local function drawsquare(model, m, o)
  local G = grid(model, m)
  if not G then return end
  local s = R.num(m.size, 4.5)
  local E = events(model, m)
  local kinds = list(m.areas)
  if m.areas == nil then kinds = { "probabilities" } elseif m.areas == "none" or m.areas == "false" then kinds = {} end
  local x = 0
  local top, topw, mid = {}, {}, {}
  local nr = #G.rows
  local gaps = gapper(m)
  local cells = {}
  for i, r in ipairs(G.rows) do
    if not r.P then warn("Einheitsquadrat: P(" .. nodetex(model, r, m) .. ") ist nicht bestimmt") return end
    r.x1, r.x2 = x, x + s * Q.value(r.P)
    x = r.x2
    top[i] = gaps.slot((number(r.P, m, r.raw)), isgiven(model, r))
    mid[i] = (r.x1 + r.x2) / 2
    local y = 0
    for j, c in ipairs(G.cell[i]) do
      local p = c.p or Q.iszero(r.P) and Q.new(0)
      if not p then warn("Einheitsquadrat: eine bedingte Wahrscheinlichkeit ist nicht bestimmt") return end
      c.y1, c.y2 = y, y + s * Q.value(p)
      y = c.y2
      cells[#cells + 1] = { c = c, r = r, i = i, j = j, slot = gaps.slot((number(p, m, c.raw)), isgiven(model, c)),
        area = {} }
      for k, w in ipairs(kinds) do
        local t
        if w == "probabilities" then t = number(c.P, m)
        elseif w == "paths" then t = model.kind == "cells" and eventtex(model, c.event, m) or pathtex(model, c, m)
        elseif w == "frequencies" then t = amount(c.n, m)
        else warn("areas=" .. w .. " unbekannt (probabilities, paths, frequencies, none)") t = "" end
        cells[#cells].area[k] = w == "paths" and function() return t end or gaps.slot(t, isgiven(model, c, true))
      end
    end
  end
  gaps.choose()
  for _, u in ipairs(cells) do
    local c, r = u.c, u.r
    local style = "stoch area, fill=" .. hue(u.j) .. "!" .. (u.i % 2 == 1 and 45 or 22)
    if #E > 0 then
      style = "stoch area, fill=" .. hue(u.j) .. "!12"
      for _, e in ipairs(E) do if not c.none and model:covers(e, c) == true then style = "stoch area, fill=" .. hue(u.j) .. "!60" end end
    end
    if c.y2 - c.y1 > 1e-6 and r.x2 - r.x1 > 1e-6 then
      o:rect(style, r.x1, c.y1, r.x2, c.y2)
      local t, w = {}, 0
      for k, f in ipairs(u.area) do local z = f() t[k] = "$" .. z .. "$" w = max(w, width(z)) end
      if #t > 0 and w + 0.1 < r.x2 - r.x1 and 0.42 * #t * (m.format == "fraction" and 1.35 or 1) < c.y2 - c.y1 then
        o:node("stoch cell, name=" .. o.name .. "-" .. u.i .. "-" .. u.j, { (r.x1 + r.x2) / 2, (c.y1 + c.y2) / 2 }, table.concat(t, "\\\\"))
      end
    end
  end
  o:rect("stoch square frame", 0, 0, s, s)
  local label = {}
  for i, r in ipairs(G.rows) do
    label[i] = "$" .. nodetex(model, r, m) .. "$\\\\$" .. top[i]() .. "$"
    topw[i] = max(width(nodetex(model, r, m)), width(top[i]()))
  end
  local at = spread(mid, topw)
  for i = 1, nr do
    local off = math.abs(at[i] - mid[i]) > 0.05
    if off then o:line("stoch leader", { mid[i], s }, { at[i], s + 0.22 }) end
    o:node("stoch side, anchor=south", { at[i], s + (off and 0.2 or 0.03) }, label[i])
  end
  -- bedingte Wahrscheinlichkeiten links neben der ersten und rechts neben der letzten Spalte
  for _, u in ipairs { 1, nr } do
    local side = u == 1 and -1 or 1
    local L, c0, h = {}, {}, {}
    for _, z in ipairs(cells) do
      if z.i == u then
        L[#L + 1] = z; c0[#c0 + 1] = (z.c.y1 + z.c.y2) / 2
        h[#h + 1] = m.format == "fraction" and 0.55 or 0.4
      end
    end
    local y = spread(c0, h)
    for k, z in ipairs(L) do
      local X = side < 0 and 0 or s
      local off = math.abs(y[k] - c0[k]) > 0.05
      local gap = off and 0.25 or 0.05
      if off then o:line("stoch leader", { X, c0[k] }, { X + side * 0.25, y[k] }) end
      local ev = model.kind == "cells" and Ptex(nodetex(model, z.c, m), nodetex(model, z.r, m), m) or nodetex(model, z.c, m)
      o:node("stoch side, anchor=" .. (side < 0 and "east" or "west"), { X + side * gap, y[k] }, "$" .. ev .. " = " .. z.slot() .. "$")
    end
    if nr == 1 then break end
  end
end

------------------------------------------------------------------------
-- 6. Doppelbaum: oben nach dem ersten, unten nach dem zweiten Merkmal
------------------------------------------------------------------------
local function drawdouble(model, m, o)
  local G = grid(model, m)
  if not G then return end
  local dir, flat = direction(m, "down")
  if dir == dirs.up or dir == dirs.left then warn("Doppelbaum: grow=down oder right") end
  local freq = G.root.n ~= nil
  local function value(n) return freq and amount(n.n, m) or number(n.P, m) end
  local gaps = gapper(m)
  local nr, nc = #G.rows, #G.cols
  local w = 0
  for i, r in ipairs(G.rows) do for j, c in ipairs(G.cell[i]) do
    w = max(w, width(value(c)), model.kind == "cells" and width(eventtex(model, c.event, m)) or 0)
  end end
  local ew = 0
  for _, r in ipairs(G.rows) do for _, c in ipairs(r.kids or {}) do ew = max(ew, c.p and width((number(c.p, m, c.raw))) or 0) end end
  for _, r in ipairs(G.cols) do for _, c in ipairs(r.kids or {}) do ew = max(ew, c.p and width((number(c.p, m, c.raw))) or 0) end end
  local sd = R.num(m["sibling distance"], flat and 1.35 or max(1.5, w + 0.7, (ew + 0.2) * 1.67))
  local ld = R.num(m["level distance"], flat and max(2.4, w + 1.7, 1.7 * ew + w) or 1.9)
  local id = o.name
  local mids = {}
  local function put(tag, n, d, c, tex, solid)
    local v = gaps.slot(value(n), solid)
    n.tag = id .. "-" .. tag
    mids[#mids + 1] = function()
      o:node("stoch frequency, name=" .. n.tag, dir.at(d * ld, c * sd), (tex ~= "" and "$" .. tex .. "$\\\\" or "") .. "$" .. v() .. "$")
    end
  end
  local N = nr * nc
  local mid = (N - 1) / 2
  put("top", G.root, 0, mid, "", true)
  for i, r in ipairs(G.rows) do
    put("a" .. i, r, 1, (i - 1) * nc + (nc - 1) / 2, nodetex(model, r, m), isgiven(model, r))
    for j, c in ipairs(G.cell[i]) do
      put(i .. "-" .. j, c, 2, (i - 1) * nc + j - 1, model.kind == "cells" and eventtex(model, c.event, m) or nodetex(model, r, m) .. nodetex(model, G.cols[j], m), isgiven(model, c, true))
    end
  end
  for j, c in ipairs(G.cols) do put("b" .. j, c, 3, nc == 1 and mid or (j - 0.5) * N / nc - 0.5, nodetex(model, c, m), isgiven(model, c)) end
  local bottom = { P = Q.new(1), n = G.root.n }
  put("bottom", bottom, 4, mid, "", true)
  local E = events(model, m)
  local links = {}
  local function link(a, b, p, given, raw, pos, n)
    links[#links + 1] = { a = a, b = b, pos = pos, n = n, slot = gaps.slot(p and (number(p, m, raw)) or "", given) }
  end
  for i, r in ipairs(G.rows) do
    link(G.root.tag, r.tag, r.P, isgiven(model, r), r.raw, 0.55, r)
    for j, c in ipairs(G.cell[i]) do
      link(r.tag, c.tag, c.p, isgiven(model, c), c.raw, 0.55, c)
      local b = G.cols[j]
      local p = c.P and b.P and not Q.iszero(b.P) and c.P / b.P
      -- unmittelbar gegeben: P_B(A)
      local rev = { depth = 2, literal = r.literal, parent = { event = b.literal } }
      link(c.tag, b.tag, p, model.kind == "cells" and isgiven(model, rev), nil, 0.7, c)
    end
  end
  for j, b in ipairs(G.cols) do link(b.tag, bottom.tag, b.P, isgiven(model, b), nil, 0.45, b) end
  gaps.choose()
  for _, f in ipairs(mids) do f() end
  if #E > 0 then
    o:emit("\\begin{pgfonlayer}{background}")
    for k, e in ipairs(E) do
      for _, l in ipairs(links) do
        if not l.n.none and model:covers(e, l.n) == true then
          edge(o, m, dir, l.a, l.b, "stoch highlight, draw=" .. hue(k) .. ", line width=" .. fmt(max(2, 6 - 2 * (k - 1))) .. "pt")
        end
      end
    end
    o:emit("\\end{pgfonlayer}")
  end
  local labelled = K.bool(m.probabilities, true)
  for _, l in ipairs(links) do edge(o, m, dir, l.a, l.b, "stoch edge") end
  if labelled then
    for _, l in ipairs(links) do
      local t = l.slot()
      if t ~= "" then edge(o, m, dir, l.a, l.b, "", { pos = l.pos, text = "$" .. t .. "$" }) end
    end
  end
end

------------------------------------------------------------------------
-- 7. Zeichnen
------------------------------------------------------------------------
local draw = { tree = drawtree, table = drawtable, square = drawsquare, double = drawdouble }
function M.run(q)
  D.movable(q, warn)
  if q.places then q.places.pathsonly = q.cmd == "tree" end       -- pos=0.4 meint nur die Wahrscheinlichkeiten an den Aesten
  local o = D.output("stoch")
  local model, m = M.read(q)
  if model then
    o.name = type(m.name) == "string" and m.name or "stoch"
    o:emit("\\begin{scope}[" .. m.rest .. "]")
    draw[q.cmd](model, m, o)
    o:emit("\\end{scope}")
  else o:emit("\\node[red] at (0,0) {??};") end
  o:write(q)
end

------------------------------------------------------------------------
-- 8. Text: Werte und Rechnungen
------------------------------------------------------------------------
local function rel(cut) return cut and " \\approx " or " = " end
local function ask(q)
  local model, m = M.read(q)
  if not model then return nil end
  if m.rest ~= "" then warn("unbekannte Option: " .. m.rest) end
  local v, kind, E, F = model:query(q.expr)
  return model, m, v, kind, E, F
end
function M.value(q)
  local model, m, v, kind, E = ask(q)
  if not v then
    if E then warn("'" .. q.expr .. "' ist durch die Angaben nicht bestimmt") end
    return q.raw and "0" or "\\text{??}"
  end
  if q.raw then return fmt(Q.value(v), 12) end
  if kind == "n" then return (amount(v, m)) end
  return (number(v, m))
end

local function sumtex(L, m)
  local n = math.tointeger(tonumber(m.terms or 6)) or 6
  if #L <= n then return table.concat(L, " + ") end
  local T = { table.unpack(L, 1, max(1, n - 2)) }
  T[#T + 1] = "\\dots"
  T[#T + 1] = L[#L]
  return table.concat(T, " + ")
end
-- Zerlegung von P(E): Formel, Zahlen; nil, wenn es nichts zu zerlegen gibt
local function resolve(model, m, E)
  if model.kind == "tree" then
    local L, bare = {}, true
    for _, l in ipairs(model.leaves) do
      if model:holds(E, l) and not (l.P and Q.iszero(l.P)) then L[#L + 1] = producttex(l.node, m) end
      if #l.path > 1 then bare = false end
    end
    if #L == 0 or bare and #L == 1 then return nil end
    return nil, sumtex(L, m)
  end
  -- Ereignis = Wert eines Merkmals: totale Wahrscheinlichkeit
  local order = m.order and model:order(list(m.order), true) or model:order()
  local target
  for k, i in ipairs(model:order()) do
    local a = model.attributes[i]
    for j = 1, a.binary and 2 or #a do
      local F = model:literal(i, j)
      local same = true
      for _, c in ipairs(model.cells) do if model:holds(E, c) ~= model:holds(F, c) then same = false break end end
      if same then target = i end
    end
  end
  if target then
    local first
    for _, i in ipairs(order) do if i ~= target and not first then first = i end end
    if not first then return nil end
    local a, L, N = model.attributes[first], {}, {}
    for j = 1, a.binary and 2 or #a do
      local F = model:literal(first, j)
      local p, c = model:prob(F), model:cond(E, F)
      if not p or not c then return nil end
      local f, e = eventtex(model, F, m), eventtex(model, E, m)
      L[#L + 1] = Ptex(f, nil, m) .. " \\cdot " .. Ptex(e, f, m)
      N[#N + 1] = number(p, m) .. " \\cdot " .. number(c, m)
    end
    return sumtex(L, m), sumtex(N, m)
  end
  -- Schnitt zweier Ereignisse: Pfadregel
  local a = E.ast
  if a.op == "and" then
    local A, B = { ast = a[1] }, { ast = a[2] }
    local p, c = model:prob(A), model:cond(B, A)
    if p and c then
      return Ptex(eventtex(model, A, m), nil, m) .. " \\cdot " .. Ptex(eventtex(model, B, m), eventtex(model, A, m), m),
        number(p, m) .. " \\cdot " .. number(c, m)
    end
  elseif a.op == "or" then
    local A, B = { ast = a[1] }, { ast = a[2] }
    local C = model:meet(A, B)
    local x, y, z = model:prob(A), model:prob(B), model:prob(C)
    if x and y and z then
      return Ptex(eventtex(model, A, m), nil, m) .. " + " .. Ptex(eventtex(model, B, m), nil, m) .. " - " .. Ptex(eventtex(model, C, m), nil, m),
        number(x, m) .. " + " .. number(y, m) .. " - " .. number(z, m)
    end
  end
end
function M.formula(q)
  local model, m, v, kind, E, F = ask(q)
  if not model or not E then return "\\text{??}" end
  if not v and model.kind == "cells" then
    warn("'" .. q.expr .. "' ist durch die Angaben nicht bestimmt") return "\\text{??}"
  end
  local given = type(m.name) == "string" and m.name
  local e = given or eventtex(model, E, m)
  local f = F and eventtex(model, F, m)
  if kind == "n" then return "n(" .. e .. (f and " \\cap " .. f or "") .. ") = " .. amount(v, m) end
  local out = { Ptex(e, f, m) }
  local symbols = K.bool(m.symbols, true)
  if F then
    local J = model:meet(E, F)
    local x, y = model:prob(J), model:prob(F)
    local j = e .. " \\cap " .. f
    if model.kind == "cells" and symbols then out[#out + 1] = " = \\frac{" .. Ptex(j, nil, m) .. "}{" .. Ptex(f, nil, m) .. "}" end
    local open = K.bool(m.bayes, false)
    if x and y then
      if open then
        local a, an
        if model.kind == "cells" then
          a = Ptex(e, nil, m) .. " \\cdot " .. Ptex(f, e, m)
          local pe, pf = model:prob(E), model:cond(F, E)
          an = pe and pf and number(pe, m) .. " \\cdot " .. number(pf, m)
        else local _, z = resolve(model, m, J) an = z end
        local bs, bn = resolve(model, m, F)
        if symbols and a and bs then out[#out + 1] = " = \\frac{" .. a .. "}{" .. bs .. "}" end
        if an and bn then out[#out + 1] = " = \\frac{" .. an .. "}{" .. bn .. "}" end
      end
      if m.format ~= "fraction" then
        local nx, c1 = number(x, m)
        local ny, c2 = number(y, m)
        out[#out + 1] = rel(c1 or c2) .. "\\frac{" .. nx .. "}{" .. ny .. "}"
      else out[#out + 1] = " = \\dfrac{" .. number(x, m) .. "}{" .. number(y, m) .. "}" end
    end
  else
    local a, n = resolve(model, m, E)
    if a and symbols then out[#out + 1] = " = " .. a end
    if n then out[#out + 1] = " = " .. n end
  end
  if v then
    local s, cut = number(v, m)
    out[#out + 1] = rel(cut) .. s
  end
  return table.concat(out)
end
-- Unabhaengigkeit: "1", "0" oder "-1" (nicht bestimmt); mit text die Rechnung
function M.independence(q)
  local model, m = M.read(q)
  if not model then return q.text and "\\text{??}" or "-1" end
  local r, x, y, z = model:independent(q.left, q.right)
  if r == nil then
    warn("Unabhaengigkeit von '" .. q.left .. "' und '" .. q.right .. "' ist nicht bestimmt")
    return q.text and "\\text{??}" or "-1"
  end
  if not q.text then return r and "1" or "0" end
  local A, B = model:event(q.left), model:event(q.right)
  local a, b = eventtex(model, A, m), eventtex(model, B, m)
  local J = model.kind == "cells" and eventtex(model, model:meet(A, B), m) or "(" .. a .. ") \\cap (" .. b .. ")"
  local xy = x * y
  local s, c = number(xy, m)
  local t, d = number(z, m)
  return Ptex(a, nil, m) .. " \\cdot " .. Ptex(b, nil, m) .. " = " .. number(x, m) .. " \\cdot " .. number(y, m) .. rel(c) .. s ..
    (r and " = " or " \\ne ") .. (r and "" or t .. (d and " \\approx " or " = ")) .. Ptex(J, nil, m)
end

return M
