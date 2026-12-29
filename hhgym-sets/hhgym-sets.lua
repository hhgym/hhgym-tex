-- hhgym-sets.lua -- Rechenkern von hhgym-sets (Mengendiagramme)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Ausdruecke: hhgym-cas-expr.lua; Anzahlen und Elemente: hhgym-sets-calc-sets.lua; Zerlegung der Ebene in
-- Bereiche: hhgym-base-regions.lua. Hier: Anordnung der Kreise und Ausgabe.
local T = {}
local K = require("hhgym-base")
local S = require("hhgym-sets-calc-sets")
local R = require("hhgym-base-regions")
local D = require("hhgym-base-draw")
local Pl = require("hhgym-base-place")
local warn = K.warner("hhgym-sets")
local read = D.reader("hhgym-sets")
local trim, fmt = K.trim, K.fmt
local min, max, abs, sin, cos = math.min, math.max, math.abs, math.sin, math.cos
local out

------------------------------------------------------------------------
-- 1. Szene
------------------------------------------------------------------------
local function items(v)
  local L = {}
  if v and v ~= true then
    for _, e in ipairs(K.splittop(v)) do e = K.stripbraces(e); if e ~= "" then L[#L + 1] = e end end
  end
  return L
end
-- einzelne Buchstaben (auch mit Index) und Zahlen im Mathematikmodus
local function mathy(s)
  if s:match("^%a$") or s:match("^%a_%w$") or s:match("^%a_{[^{}]*}$") or
    s:match("^[%-+]?%d[%d%.,/%s]*$") then return "$" .. s:gsub(",", "{,}") .. "$" end
  return s
end
local function set_names(m)
  local sets = items(m.sets)
  if #sets == 0 then sets = { "A", "B" } end
  local shown = items(m.names)
  local names, tex = {}, {}
  for i, s in ipairs(sets) do
    names[i] = shown[i] or mathy(s)
    tex[i] = names[i]:match("^%$([^%$]*)%$$") or "\\text{" .. names[i] .. "}"
  end
  local u = m.universe
  if u and u ~= true and u ~= "true" and u ~= "false" then tex.all = u:match("^%$([^%$]*)%$$") or "\\text{" .. u .. "}" end
  return sets, names, tex
end

local function num(v, default, what)
  if v == nil then return default end
  local x, err = K.eval(v)
  if not x then warn(what .. "=" .. tostring(v) .. ": " .. (err or "keine Zahl")) end
  return x or default
end

-- Euler-Diagramme (Bibliothek euler): eigene Formen statt der Kreise
local function euler() return require("hhgym-sets-euler") end
local function many() return require("hhgym-sets-many") end
-- Bibliotheken logic, relations, spheres, worksheet, plane, divisors, counting, infinite, upset: T.logic.<funktion> usw.
setmetatable(T, { __index = function(_, k)
  if k == "logic" or k == "relations" or k == "spheres" or k == "worksheet" or k == "plane" or k == "divisors" or k == "counting" or k == "infinite" or k == "upset" then return require("hhgym-sets-" .. k) end
end })
local function scene(str)
  local parsed = K.parse(str)
  local m = parsed.map
  local C = { m = m }
  if m.plane then return T.plane.scene(C, m, set_names) end
  if m.euler then euler().prepare(C, m, parsed.order) end
  C.sets, C.names, C.tex = set_names(m)
  local n = #C.sets
  C.n = n
  if n > 7 and not C.level then warn(n .. " Mengen sind zu viele, gezeichnet werden 7"); n = 7; C.n = 7; for i = 8, #C.sets do C.sets[i] = nil end end
  if m.section then T.spheres.section(C, m, n) end
  if m.many then many().prepare(C, m, n) end
  -- Radien und Mittelpunkte
  local r0 = num(m.radius, 1.5, "radius")
  local radii = items(m.radii)
  local r = {}
  for i = 1, n do r[i] = num(radii[i], r0, "radii") end
  local d = num(m.distance, 1.1 * r0, "distance")
  local P = {}
  if n == 1 then P[1] = { 0, 0 }
  elseif n == 2 then P = { { -d / 2, 0 }, { d / 2, 0 } }
  elseif n == 3 then
    local h = d / math.sqrt(3)
    P = { { -d / 2, h / 2 }, { d / 2, h / 2 }, { 0, -h } }
  else
    local q = d / 2 / sin(math.pi / n)
    for i = 1, n do local a = math.pi * (0.5 + 1 / n - 2 * (i - 1) / n) P[i] = { q * cos(a + math.pi / n * (n % 2 == 0 and 1 or 0)), q * sin(a + math.pi / n * (n % 2 == 0 and 1 or 0)) } end
  end
  local given = items(m.positions)
  for i = 1, n do
    if given[i] then
      local p = K.splittop(given[i]:match("^%((.*)%)$") or given[i])
      local x, y = K.eval(p[1]), K.eval(p[2])
      if x and y then P[i] = { x, y } else warn("positions: '" .. given[i] .. "' ist kein Punkt (x,y)") end
    end
  end
  C.P, C.r = P, r
  -- Namen: Winkel am Kreis
  local std = ({ { 135 }, { 135, 45 }, { 135, 45, -45 } })[n]
  local at = items(m["names at"])
  C.angle, C.avoid = {}, {}
  C.curves = {}
  local mx, my = 0, 0
  for i = 1, n do mx, my = mx + P[i][1] / n, my + P[i][2] / n end
  for i = 1, n do
    local a = std and std[i] or math.deg(math.atan(P[i][2] - my, P[i][1] - mx))
    C.angle[i] = num(at[i], a, "names at")
    C.curves[i] = C.missing and C.missing[i] and R.join({}) or R.ellipse(P[i][1], P[i][2], r[i])
  end
  C.colors = items(m.colors)
  -- Grundmenge
  local bb = { math.huge, math.huge, -math.huge, -math.huge }
  if C.many then many().place(C, bb) elseif C.shape then euler().place(C, bb) end
  for i = 1, C.tip and 0 or n do
    bb[1], bb[2] = min(bb[1], P[i][1] - r[i]), min(bb[2], P[i][2] - r[i])
    bb[3], bb[4] = max(bb[3], P[i][1] + r[i]), max(bb[4], P[i][2] + r[i])
  end
  local shown = K.bool(m["show names"], true)
  if shown and not m.margin and not C.tip then       -- lange Namen brauchen mehr Platz
    for i = 1, n do
      if not C.names[i]:match("^%$") then
        local a = math.rad(C.angle[i])
        local w = 0.19 * (utf8.len(C.names[i]) or #C.names[i]) + 0.1
        local x = P[i][1] + r[i] * cos(a) + w / 2 * cos(a)
        bb[1], bb[3] = min(bb[1], x - w / 2 + 0.1), max(bb[3], x + w / 2 - 0.1)
      end
    end
  end
  local mg = items(m.margin)
  -- Platz fuer Beschriftungen mit Linie im Rahmen
  local wide = C.many and m.room and m.leaders ~= "false"
  local gx = num(mg[1], wide and 1.6 or 0.5, "margin")
  local gy = num(mg[2], mg[1] and gx or wide and 0.8 or 0.5, "margin")
  C.inner = { bb[1], bb[2], bb[3], bb[4] }
  C.box = { bb[1] - gx, bb[2] - gy, bb[3] + gx, bb[4] + gy }
  -- frame={(x1,y1),(x2,y2)}: Rechteck der Grundmenge selbst festlegen
  if m.frame then
    local f = {}
    for _, e in ipairs(items(m.frame)) do
      for _, v in ipairs(K.splittop(e:match("^%((.*)%)$") or e)) do f[#f + 1] = K.eval(v) end
    end
    if #f == 4 then C.box = { min(f[1], f[3]), min(f[2], f[4]), max(f[1], f[3]), max(f[2], f[4]) }
    else warn("frame: zwei Ecken {(x,y),(x,y)} erwartet") end
  end
  if C.fixbox then C.box, C.inner = C.fixbox, C.fixbox end
  C.frame = K.bool(m.universe, true)
  if C.frame and m.universe and m.universe ~= true and m.universe ~= "true" then C.label = m.universe end
  C.curves[n + 1] = R.rect(table.unpack(C.box))
  -- Plaetze der Namen freihalten
  if shown then
    for i = 1, C.tip and 0 or n do
      local a = math.rad(C.angle[i])
      local w = (C.names[i]:match("^%$") and 0.25 or 0.1 + 0.09 * #C.names[i])
      C.avoid[i] = { P[i][1] + (r[i] + 0.05 + w) * cos(a), P[i][2] + (r[i] + 0.25) * sin(a), w }
    end
    if C.label then C.avoid[#C.avoid + 1] = { C.box[1] + 0.25, C.box[4] - 0.25, 0.3 } end
  end
  C.all = 1 << n
  if m.subsets then euler().subsets(C, items(m.subsets), T.codes, T.region, mathy) end
  return C
end

local function arranged(C)
  C.A = C.A or R.arrange(C.curves)
  return C.A
end
-- Schreibweisen wie Q^{+} oder \mathbb{Q} auf die Kurznamen der Mengen bringen
local function parse(C, expr)
  if C.level then expr = euler().plain(expr) end
  return S.parse(expr, C.sets)
end
local function codes(C, expr)
  local a, err, hint = parse(C, expr)
  if not a then warn("Ausdruck '" .. expr .. "': " .. err) return end
  if hint then
    warn("Ausdruck '" .. expr .. "' mischt Verknuepfungen ohne Klammern; gelesen als " .. S.tex(a, C.sets))
  end
  return S.codes(a, C.n), a
end
-- Bereich zu einer Tabelle t[code]; Punkte ausserhalb der Grundmenge zaehlen nie
local function region(C, t)
  if C.plane then return C.plane:region(t) end
  local all = C.all
  return arranged(C):region(function(c) return c >= all and t[c - all] end)
end
T.codes, T.region, T.sceneof = codes, region, scene
local function single(c) return { [c] = true } end
-- Kurzname eines Grundbereichs fuer Warnungen
local function cellname(C, c)
  local L, M = {}, {}
  for i = 1, C.n do
    if (c >> (i - 1)) & 1 == 1 then L[#L + 1] = C.sets[i] else M[#M + 1] = C.sets[i] end
  end
  if #L == 0 then return "ausserhalb aller Mengen" end
  return "in " .. table.concat(L, ", ") .. (#M > 0 and ", nicht in " .. table.concat(M, ", ") or "")
end
T.cellname = cellname
local function place(C, piece, t0)
  if piece.spot then return piece.spot[1], piece.spot[2], 1 end
  local outer = false
  for _, l in ipairs(piece.loops) do
    for _, b in ipairs(l) do if abs(b[1] - C.box[1]) < 1e-9 or abs(b[1] - C.box[3]) < 1e-9 then outer = true end end
  end
  if outer or C.tip then piece.avoid = C.avoid return R.pole(piece, outer and 1 or 0.2, outer and -1 or 0.3) end
  return R.pole(piece, 0.2, 0.3)
end

------------------------------------------------------------------------
-- 2. Anzahlen und Elemente
------------------------------------------------------------------------
local function system(C, str, quiet)
  local Y = S.system(C.n)
  local w = quiet and function() end or warn
  for _, it in ipairs(K.parse(str).order) do
    if it.v == nil then w("Anzahl zu '" .. it.k .. "' fehlt (Ausdruck=Zahl)")
    else
      local v = K.eval(it.v)
      local a, err = parse(C, it.k)
      if not a then w("Ausdruck '" .. it.k .. "': " .. err)
      elseif not v then w("Anzahl '" .. it.v .. "' ist keine Zahl")
      else
        local t = S.codes(a, C.n)
        local known = Y:value(t)
        if t[0] then C.outside = true end
        if not Y:add(t, v) then
          w("Angabe '" .. it.k .. "=" .. it.v .. "' widerspricht den vorigen Angaben, aus ihnen folgt " .. fmt(known, 4))
        end
      end
    end
  end
  Y:close()
  for c = 0, (1 << C.n) - 1 do
    local v = Y:value(single(c))
    if v and v < 0 then w("Die Angaben passen nicht zusammen: Bereich " .. cellname(C, c) .. " haette die Anzahl " .. fmt(v, 4)) end
  end
  return Y
end
-- 1,...,20 und 2,4,...,20 ausschreiben
local function filled(L)
  local M = {}
  for i, e in ipairs(L) do
    local a, b = tonumber(M[#M]), tonumber(L[i + 1])
    if (e == "..." or e == "\\dots" or e == "\\ldots" or e == "…") and a and b then
      local z = tonumber(M[#M - 1])
      local h = z and i > 2 and a - z or 1
      if h ~= 0 and (b - a) / h < 500 then
        local x = a + h
        while (h > 0 and x < b - 1e-9) or (h < 0 and x > b + 1e-9) do M[#M + 1] = fmt(x, 6); x = x + h end
      end
    else M[#M + 1] = e end
  end
  return M
end
T.tools = { items = items, mathy = mathy, filled = filled, names = set_names }   -- fuer die Bibliotheken
local function cells(C, str, quiet)
  local lists = {}
  for _, it in ipairs(K.parse(str).order) do
    if it.k == "numbers" and C.level then
      euler().numbers(C, items(it.v), lists, quiet)
      goto continue
    end
    local i = (it.k == "all" or it.k == "universe") and 0 or nil
    for k, s in ipairs(C.sets) do if s == it.k then i = k end end
    if i then lists[#lists + 1] = { i = i, items = filled(items(it.v)) }
    elseif not quiet then warn("elements: Menge '" .. it.k .. "' unbekannt") end
    ::continue::
  end
  return S.sort(lists)
end

------------------------------------------------------------------------
-- 3. Zeichnen
------------------------------------------------------------------------
local cmd = {}
local function style(base, rest) if base == "" then return rest end return rest ~= "" and base .. "," .. rest or base end
-- zu kleine Bereiche mit einer Linie von aussen beschriften (Bibliothek many)
local function tight(C, d, text)
  local v = C.m.leaders
  if not C.m.many or v == "false" or not (C.many or v) then return false end
  local w = 0.085 * #text:gsub("\\setsnum", ""):gsub("\\%a+", "x"):gsub("[%${}]", "")
  return d < (tonumber(v) or 0.09 + 0.6 * w), w
end
local function leaders(C, L, st)
  if #L == 0 then return end
  many().around(C, L)
  for _, e in ipairs(L) do
    out:emit("\\draw[sets leader] " .. out:co({ e.px, e.py }) .. " -- " .. out:co(e) .. ";")
  end
  for _, e in ipairs(L) do out:node(style(st .. ",sets leader label,fill=white", e.style or ""), { e.px, e.py }, e.text) end
end
local function loops(style, L)
  local s = {}
  for _, l in ipairs(L) do
    local run = { { l[1][1], l[1][2] } }
    for i, b in ipairs(l) do
      if b.line then if i < #l then run[#run + 1] = { b[7], b[8] } end
      else run[#run + 1] = { b[3], b[4], b[5], b[6], b[7], b[8] } end
    end
    s[#s + 1] = out:runstr(run) .. "\\setsZ"
  end
  if #s > 0 then out:path(style, table.concat(s, "%\n")) end
end

-- Beginn der Szene: Koordinaten, Hintergrund, eingefaerbte Mengen
function cmd.open(q, C)
  if C.plane then return T.plane.open(C, out, region, loops) end
  for i = 1, C.n do
    if C.sets[i]:match("^%w+$") then out:coordinate(C.sets[i], C.P[i]) end
  end
  if C.circles then many().check(C, region, cellname) end
  if C.frame then out:rect("sets background", table.unpack(C.box)) end
  for i = 1, C.n do
    if C.colors[i] then loops("sets shade,fill=" .. C.colors[i], C.curves[i].parts or { C.curves[i] }) end
  end
end
-- Ende der Szene: Linien und Namen
local anchors = { "west", "south west", "south", "south east", "east", "north east", "north", "north west" }
function cmd.close(q, C)
  if C.plane then return T.plane.close(C, out, q) end
  if C.frame then
    out:rect("sets universe", table.unpack(C.box))
    if C.label then out:node("sets universe name", { C.box[1], C.box[4] }, C.label) end
  end
  for i = 1, C.n do
    loops("sets set,sets set " .. i .. (C.colors[i] and ",draw=" .. C.colors[i] or "")
      .. (C.styles and C.styles[i] and "," .. C.styles[i] or ""), C.curves[i].parts or { C.curves[i] })
  end
  for _, s in ipairs(C.sub or {}) do out:node("sets subset", s, s.text) end
  if not K.bool(C.m["show names"], true) then return end
  for i, t in ipairs(C.tip or {}) do
    if t.to then out:emit("\\draw[sets pointer" .. (t.style and "," .. t.style:gsub(" name", "") or "") .. "] " .. out:co(t) .. " -- " .. out:co(t.to) .. ";") end
    out:node(("sets name,sets name %d,%sanchor=%s"):format(i, t.style and t.style .. "," or "", t.anchor), t, C.names[i])
  end
  for i = 1, C.tip and 0 or C.n do
    local a = math.rad(C.angle[i])
    if not (C.missing and C.missing[i]) then out:node(("sets name,sets name %d,anchor=%s"):format(i, anchors[math.floor(C.angle[i] / 45 + 0.5) % 8 + 1]),
      { C.P[i][1] + C.r[i] * cos(a), C.P[i][2] + C.r[i] * sin(a) }, C.names[i]) end
  end
end

local kfill = D.set("solution;corners")
function cmd.fill(q, C)
  local t = codes(C, q.args[1])
  if not t then return end
  local _, rest = D.split(q.opts, kfill)
  if C.plane and not T.plane.thin(C, t, out, rest) then return end
  local G = region(C, t)
  if #G.pieces == 0 then warn("Bereich '" .. q.args[1] .. "' ist leer") return end
  local st = style("sets fill", rest)
  if q.bw and not rest:find("pattern") then st = st .. ",sets hatch " .. (q.count - 1) % 6 + 1 end
  loops(st, G.loops)
end
function cmd.outline(q, C)
  local t = codes(C, q.args[1])
  if not t then return end
  local m, rest = D.split(q.opts, kfill)
  if C.plane then return T.plane.outline(C, t, out, style("sets outline", rest), m, q.args[1]) end
  local G = region(C, t)
  if #G.pieces == 0 then warn("Bereich '" .. q.args[1] .. "' ist leer") return end
  loops(style("sets outline", rest), G.loops)
end

local klabel = D.set("solution;place;every piece")
function cmd.label(q, C)
  local t = codes(C, q.args[1])
  if not t then return end
  local m, rest = D.split(q.opts, klabel)
  local G = C.plane and T.plane.pieces(C, t) or region(C, t)
  if #G.pieces == 0 then warn("Bereich '" .. q.args[1] .. "' ist leer") return end
  local far
  if m.place then
    local p = K.splittop(m.place:match("^%((.*)%)$") or m.place)
    far = { K.eval(p[1]), K.eval(p[2]) }
    if not (far[1] and far[2]) then warn("place=" .. m.place .. " ist kein Punkt (x,y)"); far = nil end
  end
  for i = 1, K.bool(m["every piece"], false) and #G.pieces or 1 do
    local x, y, d = place(C, G.pieces[i])
    local small, w = tight(C, d, q.args[2])
    if not far and small then leaders(C, { { x, y, w = w, text = q.args[2], style = rest } }, "sets label")
    elseif far then
      out:track(far[1], far[2])
      out:emit(("\\path (%s,%s) node[%s] (sets@far) {%s};"):format(fmt(far[1]), fmt(far[2]), style("sets label", rest), q.args[2]))
      out:emit("\\draw[sets pointer] (sets@far) -- " .. out:co({ x, y }) .. ";")
    else out:node(style("sets label", rest), { x, y }, q.args[2]) end
  end
end
function cmd.coordinate(q, C)
  local t = codes(C, q.args[1])
  if not t then return end
  local G = C.plane and T.plane.pieces(C, t) or region(C, t)
  if #G.pieces == 0 then warn("Bereich '" .. q.args[1] .. "' ist leer") return end
  local x, y = place(C, G.pieces[1])
  out:coordinate(q.args[2], { x, y })
end

local kcount = D.set("solution;unknown;zero;only")
-- only={A \cap B, C}: nur diese Ausdruecke beschriften
local function wanted(C, m)
  if not m.only or m.only == true then return end
  local L = {}
  for _, e in ipairs(items(m.only)) do
    local t = codes(C, e)
    if t then L[#L + 1] = t end
  end
  return function(c) for _, t in ipairs(L) do if t[c] then return true end end return false end
end
function cmd.counts(q, C)
  local m, rest = D.split(q.opts, kcount)
  local Y = system(C, q.args[1])
  local want = wanted(C, m)
  local open, far = {}, {}
  for c = 0, C.all - 1 do
    local v = Y:value(single(c))
    local G = region(C, single(c))
    if #G.pieces == 0 then
      if v and v ~= 0 then warn("Das Bild hat keinen Bereich " .. cellname(C, c) .. ", dort fehlt die Anzahl " .. fmt(v, 4)) end
    elseif (v or c > 0 or C.outside) and (not want or want(c)) and (v ~= 0 or K.bool(m.zero, true)) then
      local x, y, d = place(C, G.pieces[1])
      if not v then open[#open + 1] = cellname(C, c) end
      local text = v and "$\\setsnum{" .. fmt(v, 6) .. "}$" or m.unknown or "?"
      local small, w = tight(C, d, text)
      if small then far[#far + 1] = { x, y, w = w, text = text, style = style(v and "" or "sets unknown", rest) }
      else out:node(style("sets count" .. (v and "" or ",sets unknown"), rest), { x, y }, text) end
    end
  end
  leaders(C, far, "sets count")
  if #open > 0 then warn("Durch die Angaben nicht bestimmte Anzahlen: " .. table.concat(open, "; ")) end
end

function cmd.points(q, C) T.plane.points(q, C, out, codes) end
function cmd.factors(q, C) T.divisors.draw(q, C, out, cmd.elements) end
function cmd.tally(q, C) T.counting.draw(q, C, out, { region = region, place = place, loops = loops, codes = codes, leaders = leaders, tight = tight }) end
function cmd.premises(q, C) T.logic.premises(q, C, out, { region = region, place = place, loops = loops }) end

local kelem = D.set("solution;dots;only;spacing")
function cmd.elements(q, C)
  local m, rest = D.split(q.opts, kelem)
  local cell = q.cell or cells(C, q.args[1])
  local want = wanted(C, m)
  local dots = K.bool(m.dots, false)
  local far = {}
  for c = 0, C.all - 1 do
    local E = cell[c]
    if E and (not want or want(c)) then
      local G = region(C, single(c))
      if #G.pieces == 0 then
        warn("Das Bild hat keinen Bereich " .. cellname(C, c) .. " fuer: " .. table.concat(E, ", "))
      else
        local p = G.pieces[1]
        if c == 0 or C.tip then p.avoid = C.avoid end
        local wide = 1
        for _, e in ipairs(E) do wide = max(wide, min(6, #e:gsub("[%$\\{}]", ""))) end
        local P, room = {}, nil
        if #E == 1 then local x, y, d = place(C, p) P[1] = { x, y }; room = d
        else P, room = R.spread(p, #E, 1 + 0.15 * wide) end
        local joined = {}
        for i, e in ipairs(E) do joined[i] = mathy(e) end
        joined = table.concat(joined, ", ")
        local small = room and tight(C, room, "x")
        if small or (#E == 1 and tight(C, room, joined)) then
          local x, y = place(C, p)
          far[#far + 1] = { x, y, w = select(2, tight(C, 0, joined)), text = joined, style = rest }
          goto continue
        end
        if #E > 1 and room and room < 0.07 + 0.05 * wide then
          warn("Bereich " .. cellname(C, c) .. ": wenig Platz fuer " .. #E .. " Elemente; " .. (C.tip and "scale" or "radius") .. " vergroessern")
        end
        for i, e in ipairs(E) do
          if dots then
            out:node("sets dot", P[i])
            out:node(style("sets element,sets dot label", rest), P[i], mathy(e))
          else
            out:node(style("sets element" .. (q.mark and q.mark(c, e) and ",sets highlight" or ""), rest), P[i], mathy(e))
          end
        end
      end
    end
    ::continue::
  end
  leaders(C, far, "sets element")
end

function T.run(q)
  out = D.output("sets")
  q.args = q.args or {}
  if q.scene then q.scene, q.pos, q.dist = Pl.split(q.scene) end       -- Angaben der Szene gelten fuer alle Befehle
  D.movable(q, warn)
  local lib = ({ rel = "relations", sph = "spheres", ws = "worksheet", inc = "counting", inf = "infinite", ups = "upset" })[q.cmd:match("^(%a+)%.")]
  if lib then return T[lib].run(q) end                              -- Bilder ohne Szene
  local ok, err = xpcall(function()
    if q.cmd == "open" and K.parse(q.scene).map.fit then
      local add, dev = euler().fit(scene, system, q.scene)
      out:emit("\\setsFitted{" .. add .. "}{" .. dev .. "}")
      q.scene = q.scene .. add
    end
    cmd[q.cmd](q, scene(q.scene))
  end, debug.traceback)
  if not ok then warn("interner Fehler bei " .. q.cmd .. ": " .. tostring(err)); out = D.output("sets") end
  local sol = K.parse(q.opts).map.solution
  out:write(q, sol and K.bool(sol, true))
end

------------------------------------------------------------------------
-- 4. Werte und Texte
------------------------------------------------------------------------
-- Anzahl der Elemente eines Ausdrucks aus Anzahlen, sonst aus Elementen
function T.value(sc, counts, elements, expr)
  local C = scene(sc)
  local t = codes(C, expr)
  if not t then return "\\setstext{??}" end
  if counts ~= "" then
    local v = system(C, counts, true):value(t)
    if v then return "\\setsnum{" .. fmt(v, 6) .. "}" end
    warn("Anzahl von '" .. expr .. "' ist durch die Angaben nicht bestimmt")
    return "\\setstext{?}"
  elseif elements ~= "" then
    local _, order, code = cells(C, elements, true)
    local k = 0
    for _, e in ipairs(order) do if t[code[e]] then k = k + 1 end end
    return "\\setsnum{" .. k .. "}"
  end
  warn("Fuer '" .. expr .. "' gibt es weder Anzahlen noch Elemente")
  return "\\setstext{??}"
end
-- Flaeche eines Bereichs in Quadrateinheiten
function T.area(sc, expr)
  local C = scene(sc)
  local t = codes(C, expr)
  return t and fmt(region(C, t).area, 5) or "0"
end
-- Elemente eines Ausdrucks als Aufzaehlung
function T.members(sc, elements, expr, sep)
  local C = scene(sc)
  local t = codes(C, expr)
  if not t then return "\\text{??}" end
  local _, order, code = cells(C, elements, true)
  local L, numeric = {}, true
  local function val(e) return tonumber((e:gsub(",", "."))) end   -- auch 1,5
  for _, e in ipairs(order) do
    if t[code[e]] then
      L[#L + 1] = e
      if not val(e) then numeric = false end
    end
  end
  if #L == 0 then return "\\emptyset" end
  if numeric then table.sort(L, function(a, b) return val(a) < val(b) end) end
  for i, e in ipairs(L) do L[i] = "\\text{" .. mathy(e) .. "}" end
  return "\\{" .. table.concat(L, sep) .. "\\}"
end
-- Ausdruck gesetzt
function T.expr(sc, expr, notation)
  local C = scene(sc)
  local a, err = parse(C, expr)
  if not a then warn("Ausdruck '" .. expr .. "': " .. err) return "\\text{??}" end
  return S.tex(a, C.tex, notation)
end

return T
