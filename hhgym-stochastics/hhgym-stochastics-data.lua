-- hhgym-stochastics-data.lua -- Bibliothek data: beschreibende Statistik
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Kennzahlen, Klassen und Regression in hhgym-cas-statistics.lua, CSV in hhgym-base-plot.lua.
-- q wie in hhgym-stochastics.lua, dazu
--   datasets = { {name=, text=, file=md5}, ... }   mit \stochData angegebene Datensaetze
--   dataset                                        Name des zuletzt angegebenen
-- Datensatz d: d.kind = "numbers" | "text" | "classes" | "pairs"
--   numbers: d.X (Reihenfolge der Eingabe), d.s (hhgym-cas-statistics)
--   text:    d.cats = { {t=, h=}, ... }, d.n       classes: d.classes, d.n
--   pairs:   d.PX, d.PY, d.labels
local X = {}
local M = require("hhgym-stochastics")
local L = require("hhgym-stochastics-distributions")
local F = require("hhgym-stochastics-inference")
local K = require("hhgym-base")
local P = require("hhgym-stochastics-calc-probability")
local Q = require("hhgym-cas-rational")
local S = require("hhgym-cas-statistics")
local D = require("hhgym-base-draw")
local G = require("hhgym-base-plot")
local W = require("hhgym-base-dataset")
local U, T = L.tools, F.tools
local warn, hue = M.warn, M.hue
local max, min, abs, floor, ceil, sqrt, inf = math.max, math.min, math.abs, math.floor, math.ceil, math.sqrt, math.huge
local sin, cos, pi = math.sin, math.cos, math.pi
local strip, trim, list, bool, fmt, decimal, num = K.stripbraces, K.trim, P.list, K.bool, K.fmt, M.decimal, G.num
local axis, ticks, plotter, color, percent = T.axis, T.ticks, T.plotter, T.color, T.percent
local function stop(s) error(s, 0) end

------------------------------------------------------------------------
-- 1. Datensaetze lesen
------------------------------------------------------------------------
local datakeys = D.set("values;counts;classdata;pairs;x;y;file;column;where;sep;decimal;header;skip;comment;pointlabels;dataset;sort;first;sample")
local known = D.set("data;show;classes;width of classes;start;quartiles;divisor;colors;legend;labels;format;digits;name;names;"
  .. "style;orientation;sums;hide;normal;mark;whiskers;mean;points;five;numbers;fit;residuals;center;equation;"
  .. "split;unit;sorted;terms;measures;radius;seed;columns;cell width;cell height;head width;gaps;at;range;explode;brackets;domain;order;polygon;box;log")
local function plain(s)            -- Zahl oder nil
  s = trim(strip(tostring(s)))
  local v = tonumber(s)
  if v and v == v and abs(v) < inf then return v end
  if s:match("^[%d%.%s%+%-%*/%(%)]+$") and s:find("%d") then v = K.eval(s) if v and v == v and abs(v) < inf then return v end end
end
local language = "de"                     -- Sprache des laufenden Aufrufs, gesetzt in read
local function table_of(map)
  if map.dataset then                    -- mitgelieferte Daten von hhgym-astro
    local ok, A = pcall(require, "hhgym-astro-calc-data")
    if not ok then stop("dataset= braucht das Paket hhgym-astro") end
    local C, info = A.open(trim(strip(map.dataset)), map.file and strip(map.file), language)
    return C, function(n) return A.label(info, n, language) end
  end
  local head = map.header
  if head ~= nil then head = bool(head, true) end
  local C, err = G.readcsv(strip(map.file), { sep = map.sep and strip(map.sep), comment = map.comment and strip(map.comment),
    header = head, skip = map.skip and tonumber(map.skip) or 0 })
  if not C then stop(err) end
  local first = C.names[1]
  if type(first) == "string" and first:find("^\239\187\191") then
    local new = first:gsub("^\239\187\191", ""):gsub('^"(.*)"$', "%1")
    C.cols[new], C.names[1] = C.cols[first], new
  end
  return C
end
local function setvalues(d, V)         -- Liste aus Zahlen oder Texten
  local all = true
  for _, v in ipairs(V) do if type(v) ~= "number" then all = false end end
  if #V == 0 then stop("der Datensatz ist leer") end
  if all then d.kind, d.X, d.s, d.n = "numbers", V, S.new(V), #V return d end
  d.kind, d.cats, d.n, d.X = "text", {}, #V, V
  local I = {}
  for _, v in ipairs(V) do
    v = tostring(v)
    if not I[v] then d.cats[#d.cats + 1] = { t = v, h = 0 } I[v] = d.cats[#d.cats] end
    I[v].h = I[v].h + 1
  end
  return d
end
local function setpairs(d, A, B, lab)
  d.kind, d.PX, d.PY, d.n, d.labels = "pairs", A, B, #A, lab
  if #A == 0 then stop("der Datensatz ist leer") end
  return d
end
local function numbers(s, what)
  local V = {}
  for i, e in ipairs(list(s)) do V[i] = plain(e) or stop(what .. ": '" .. e .. "' ist keine Zahl") end
  return V
end
local function parse(name, text)
  local d = { name = name }
  local map = K.parse(text).map
  local has
  for k, v in pairs(map) do if datakeys[k] and type(v) == "string" then has = true end end
  if not has then map = { values = "{" .. text .. "}" } end
  if map.file or map.dataset then
    local C, label = table_of(map)
    d.labelled = label ~= nil
    label = label or function(n) return n end
    local I = W.select(C, map)
    if map.x or map.y then
      if not (map.x and map.y) then stop("x und y gehoeren zusammen") end
      local a, u = W.column(C, map.x)
      local b, v = W.column(C, map.y)
      local A, B, lab = {}, {}, map.pointlabels and {}
      local e = lab and W.column(C, map.pointlabels)
      for _, i in ipairs(I) do
        local p, q = a(i), b(i)
        if type(p) == "number" and type(q) == "number" then A[#A + 1], B[#B + 1] = p, q if lab then lab[#A] = tostring(e(i) or "") end end
      end
      d.xname, d.yname = label(u), label(v)
      return setpairs(d, A, B, lab)
    end
    local c, u = W.column(C, map.column or "1")
    local V = {}
    for _, i in ipairs(I) do V[#V + 1] = c(i) end
    d.xname = label(u)
    return setvalues(d, V)
  elseif map.classdata then
    d.kind, d.classes, d.n = "classes", {}, 0
    for _, it in ipairs(K.parse(strip(map.classdata)).order) do
      local a, b = strip(it.k):match("^%s*(.-)%s*%.%.%s*(.-)%s*$")
      a, b = a and plain(a), b and plain(b)
      local h = it.v and plain(it.v)
      if not a or not b or not h or a >= b or h < 0 then stop("classdata braucht Eintraege wie 0..10=4") end
      d.classes[#d.classes + 1] = { lo = a, hi = b, h = h }
      d.n = d.n + h
    end
    table.sort(d.classes, function(a, b) return a.lo < b.lo end)
    if d.n == 0 then stop("die Klassen sind leer") end
    d.g = S.grouped(d.classes)
    return d
  elseif map.counts then
    local V, H, all = {}, {}, true
    for i, it in ipairs(K.parse(strip(map.counts)).order) do
      local h = it.v and plain(it.v)
      if not h or h < 0 then stop("counts braucht Eintraege wie 3=12") end
      V[i], H[i] = plain(it.k) or trim(strip(it.k)), h
      if type(V[i]) ~= "number" then all = false end
    end
    if #V == 0 then stop("der Datensatz ist leer") end
    if all then
      d.kind, d.s = "numbers", S.new(V, H)
      d.n, d.counted = d.s.n, true
      return d
    end
    d.kind, d.cats, d.n = "text", {}, 0
    for i, v in ipairs(V) do d.cats[i] = { t = tostring(v), h = H[i] } d.n = d.n + H[i] end
    if d.n == 0 then stop("alle Anzahlen sind 0") end
    return d
  elseif map.pairs then
    local A, B = {}, {}
    for i, e in ipairs(list((strip(map.pairs):gsub("%(", "{"):gsub("%)", "}")))) do
      local v = numbers(e, "pairs")
      if #v ~= 2 then stop("pairs braucht Punkte wie (1,2)") end
      A[i], B[i] = v[1], v[2]
    end
    return setpairs(d, A, B, map.pointlabels and list(map.pointlabels))
  elseif map.x or map.y then
    if not (map.x and map.y) then stop("x und y gehoeren zusammen") end
    local A, B = numbers(map.x, "x"), numbers(map.y, "y")
    if #A ~= #B then stop("x und y haben verschieden viele Werte (" .. #A .. " und " .. #B .. ")") end
    return setpairs(d, A, B, map.pointlabels and list(map.pointlabels))
  end
  local V, all = list(map.values), true
  for i, e in ipairs(V) do if not plain(e) then all = false end end
  for i, e in ipairs(V) do V[i] = all and plain(e) or trim(strip(e)) end
  return setvalues(d, V)
end
local function read(q, extra)            -- extra: weitere Optionen einer anderen Bibliothek
  for _, k in ipairs { "opts", "expr" } do q[k] = M.clean(q[k]) end
  local m, set, rest = {}, {}, {}
  for _, it in ipairs(K.parse(q.opts or "").order) do
    if datakeys[it.k] then set[#set + 1] = it.raw
    elseif known[it.k] or extra and extra[it.k] then m[it.k] = it.v == nil and true or it.v
    else rest[#rest + 1] = it.raw end
  end
  m.rest = table.concat(rest, ",")
  m.de = q.language ~= "en"
  language = m.de and "de" or "en"
  m.digits = math.tointeger(tonumber(m.digits or q.digits))
  m.auto = not m.format and (q.format or "auto") == "auto"
  m.format = m.format or q.format ~= "auto" and q.format or "decimal"
  m.solutions = q.solutions
  m.fills = {}
  for i, c in ipairs(list(type(m.colors) == "string" and m.colors or nil)) do m.fills[i] = strip(c) end
  m.div = ({ n = 0, ["n-1"] = 1 })[trim(strip(m.divisor or "n"))] or stop("divisor ist n oder n-1")
  m.q = m.quartiles and trim(m.quartiles) or "rank"
  local E = {}
  if #set > 0 then E[1] = parse("", table.concat(set, ","))
  elseif not m.five and not (extra and extra.free and extra.free(m)) then
    local names = type(m.data) == "string" and list(m.data) or { q.dataset }
    for _, n in ipairs(names) do
      local hit
      for _, x in ipairs(q.datasets or {}) do if x.name == n then hit = x end end
      if not hit then stop(n and n ~= "" and "Datensatz '" .. n .. "' ist nicht angegeben (\\stochData)" or "keine Daten: \\stochData oder values={..}") end
      E[#E + 1] = parse(n, M.clean(hit.text))
    end
  end
  return E, m
end

------------------------------------------------------------------------
-- 2. Zahlen und Texte
------------------------------------------------------------------------
-- Kennzahl: zwei Nachkommastellen, bei kleinen Werten mehr; zweites Ergebnis: gerundet?
local function nr(x, m, d)
  if x == nil or x ~= x then return "\\text{--}" end
  local n = m.digits or d or (abs(x) >= 1 or x == 0) and 2 or 4
  return decimal(x, n, m.de)
end
local function N(x, m, d) return (nr(x, m, d)) end
local function raw(x, m) return (decimal(x, 6, m.de)) end           -- Datenwert unveraendert
local function word(s)                                               -- Merkmal im Mathematikmodus
  if s:find("%$") then return (s:gsub("%$", "")) end
  return "\\text{" .. (s:gsub("([%%&#_])", "\\%1"):gsub("\\\\", "\\")) .. "}"
end
local function outside(s) return s:find("%$") and s or (s:gsub("([%%&#_])", "\\%1"):gsub("\\\\", "\\")) end
local function share(x, m, pc)                                       -- Anteil
  if pc or percent(m) then return (decimal(100 * x, m.digits or 1, m.de)) .. "\\stochpercent " end
  return (decimal(x, m.digits or 3, m.de))
end
local function sep(m) return m.de and "; " or ", " end
local function title(d, m, i)
  local n = type(m.names) == "string" and list(m.names)[i]
  return n and strip(n) or d.name ~= "" and d.name or d.xname or ""
end
-- Klassen nach den Optionen classes=6 | {0,5,10} | {0..5,5..10} und "width of classes"
local function classes(d, m)
  if d.kind == "classes" then return d.classes end
  if d.kind ~= "numbers" then stop("Klassen brauchen Zahlen") end
  local c, E = type(m.classes) == "string" and strip(m.classes) or nil, nil
  if c and c:find("%.%.") then
    E = {}
    for i, e in ipairs(list("{" .. c .. "}")) do
      local a, b = e:match("^(.-)%.%.(.-)$")
      a, b = a and plain(a), b and plain(b)
      if not a or not b or i > 1 and abs(E[#E] - a) > 1e-9 * max(1, abs(a)) then stop("classes: anschliessende Klassen wie {0..5,5..10}") end
      if i == 1 then E[1] = a end
      E[#E + 1] = b
    end
  elseif c and c:find(",") then E = numbers("{" .. c .. "}", "classes")
  else
    local k = c and plain(c)
    if c and (not k or k < 1 or k > 500 or k ~= floor(k)) then stop("classes=" .. c .. " nicht lesbar") end
    E = S.edges(d.s, { count = k, width = m["width of classes"] and plain(m["width of classes"]), start = m.start and plain(m.start) })
  end
  local C, lost = S.classify(d.s, E)
  if lost > 0 then warn(fmt(lost, 0) .. " Werte liegen ausserhalb der Klassen") end
  return C
end
-- Merkmale mit Anzahlen: { {t=Formel, o=Text ausserhalb, x=Zahl, h=}, ... }
local function categories(d, m, force)
  local C = {}
  if d.kind == "text" then
    for i, c in ipairs(d.cats) do C[i] = { t = word(c.t), o = outside(c.t), h = c.h, key = c.t } end
    if m.order == "size" then table.sort(C, function(a, b) return a.h > b.h or a.h == b.h and a.key < b.key end)
    elseif m.order == "name" then table.sort(C, function(a, b) return a.key < b.key end)
    elseif type(m.order) == "string" then
      local I = {}
      for i, n in ipairs(list(m.order)) do I[n] = i end
      table.sort(C, function(a, b) local u, v = I[a.key] or 1e6, I[b.key] or 1e6 return u < v or u == v and a.key < b.key end)
      for _, n in ipairs(list(m.order)) do
        local hit
        for _, c in ipairs(C) do if c.key == n then hit = true end end
        if not hit then table.insert(C, min(I[n], #C + 1), { t = word(n), o = outside(n), h = 0, key = n }) end
      end
    end
  elseif d.kind == "classes" or m.classes or m["width of classes"] or force then
    local K1 = classes(d, m)
    for i, c in ipairs(K1) do
      local out = m.brackets == "outward"
      local t = "[" .. raw(c.lo, m) .. (m.de and ";\\," or ",\\,") .. raw(c.hi, m) .. (i == #K1 and d.kind ~= "classes" and "]" or out and "[" or ")")
      C[i] = { t = t, o = "$" .. t .. "$", h = c.h, class = c, key = fmt(c.lo, 6) .. ".." .. fmt(c.hi, 6) }
    end
  elseif d.kind == "numbers" then
    for i, x in ipairs(d.s.x) do C[i] = { t = raw(x, m), o = "$" .. raw(x, m) .. "$", h = d.s.h[i], x = x, key = fmt(x, 6) } end
  else stop("dazu gehoert ein Datensatz mit einem Merkmal") end
  return C
end
local function one(E, what)
  if #E ~= 1 then stop(what .. " braucht genau einen Datensatz") end
  return E[1]
end
local function sample(d, what)
  if d.kind == "numbers" then return d.s end
  stop(what .. " braucht eine Reihe von Zahlen")
end

------------------------------------------------------------------------
-- 3. Tabellen
------------------------------------------------------------------------
local function tally(n)
  if n ~= floor(n) or n > 60 then stop("Strichliste nur fuer ganze Anzahlen bis 60") end
  return "\\stochTally{" .. floor(n // 5) .. "}{" .. floor(n % 5) .. "}"
end
function X.draw_frequency(E, m, o)
  local d = one(E, "\\stochFrequencyTable")
  local C = categories(d, m)
  local show = type(m.show) == "string" and list(m.show) or { "absolute", "relative" }
  local w = m.de and { x = d.kind ~= "text" and "x" or "\\text{Merkmal}", class = "\\text{Klasse}", absolute = "H", relative = "h", percent = "h",
      cumulative = "H_{\\le}", ["relative cumulative"] = "h_{\\le}", tally = "\\text{Strichliste}", angle = "\\text{Winkel}", density = "\\text{Dichte}", decreasing = "H_{\\ge}", center = "\\text{Mitte}", sum = "\\text{Summe}" }
    or { x = d.kind ~= "text" and "x" or "\\text{value}", class = "\\text{class}", absolute = "H", relative = "h", percent = "h",
      cumulative = "H_{\\le}", ["relative cumulative"] = "h_{\\le}", tally = "\\text{tally}", angle = "\\text{angle}", density = "\\text{density}", decreasing = "H_{\\ge}", center = "\\text{centre}", sum = "\\text{sum}" }
  local names = type(m.names) == "string" and list(m.names) or {}
  local function label(i, s) return names[i] and word(names[i]) or s end
  local R = { { label(1, C[1] and C[1].class and w.class or w.x) } }
  local sums = bool(m.sums, true)
  for i, c in ipairs(C) do R[1][i + 1] = c.t end
  if sums then R[1][#C + 2] = w.sum end
  for j, s in ipairs(show) do
    local r, cum = { label(j + 1, w[s] or stop("show=" .. s .. " unbekannt (absolute, relative, percent, cumulative, relative cumulative, decreasing, tally, angle, density, center)")) }, 0
    for i, c in ipairs(C) do
      local v
      if s == "decreasing" then v = raw(d.n - cum, m) end
      cum = cum + c.h
      if s == "absolute" then v = raw(c.h, m)
      elseif s == "relative" then v = m.format == "fraction" and "\\stochfrac{" .. raw(c.h, m) .. "}{" .. raw(d.n, m) .. "}" or share(c.h / d.n, m)
      elseif s == "percent" then v = share(c.h / d.n, m, true)
      elseif s == "cumulative" then v = raw(cum, m)
      elseif s == "relative cumulative" then v = share(cum / d.n, m)
      elseif s == "tally" then v = tally(c.h)
      elseif s == "angle" then v = N(360 * c.h / d.n, m, 1) .. "^\\circ"
      elseif s == "density" then v = c.class and N(c.h / d.n / (c.class.hi - c.class.lo), m, 4) or stop("density braucht Klassen")
      elseif s == "center" then v = c.class and raw((c.class.lo + c.class.hi) / 2, m) or stop("center braucht Klassen") end
      r[i + 1] = v
    end
    if sums then
      r[#C + 2] = (s == "absolute" or s == "tally") and raw(d.n, m) or s == "relative" and share(1, m) or s == "percent" and share(1, m, true) or s == "angle" and "360^\\circ" or ""
    end
    R[#R + 1] = r
  end
  -- Zellen ausblenden: hide={2:1} (Spalte des Merkmals : Zeile der Angabe) oder gaps=n
  local function gap(r, c)
    if R[r] and R[r][c] and R[r][c] ~= "" then R[r][c] = m.solutions and "\\stochgapvalue{" .. R[r][c] .. "}" or "\\stochgap{" .. R[r][c] .. "}" end
  end
  for _, e in ipairs(list(type(m.hide) == "string" and m.hide or nil)) do
    local a, b = e:match("^%s*(%d+)%s*:%s*(%d+)%s*$")
    if not a then stop("hide braucht Eintraege wie 2:1 (Merkmal:Angabe)") end
    gap(tonumber(b) + 1, tonumber(a) + 1)
  end
  if m.gaps then
    local rng, all = require("hhgym-cas-num").rng(plain(m.seed or 1) or 1), {}
    for r = 2, #R do for c = 2, #R[r] do if R[r][c] ~= "" then all[#all + 1] = { r, c } end end end
    local k = plain(m.gaps == true and "" or m.gaps) or m.gaps == "all" and #all or ceil(#all / 3)
    for _ = 1, min(k, #all) do local e = table.remove(all, rng.int(1, #all)) gap(e[1], e[2]) end
  end
  if m.orientation ~= "vertical" and m.orientation ~= nil and m.orientation ~= "horizontal" then stop("orientation ist horizontal oder vertical") end
  local vertical = m.orientation == "vertical" or not m.orientation and (#C > 9 or C[1] and C[1].class and #C > 5)
  local cols = plain(m.columns or "")
  if vertical then
    local Z = {}
    for j = 1, #R[1] do Z[j] = {} for i = 1, #R do Z[j][i] = R[i][j] end end
    U.gridtable(Z, m, o, { even = false, breaks = sums and { [#Z] = true } or nil })
  elseif cols and cols >= 1 and #R[1] - 1 > cols then
    -- breite Tabelle umbrechen
    local y, first = 0, true
    for a = 2, #R[1], floor(cols) do
      local Z = {}
      for i, r in ipairs(R) do Z[i] = { r[1] } for j = a, min(#r, a + floor(cols) - 1) do Z[i][#Z[i] + 1] = r[j] end end
      o:emit("\\begin{scope}[yshift=" .. fmt(y, 3) .. "cm]")
      U.gridtable(Z, m, o, {})
      o:emit("\\end{scope}")
      local tall = false
      for _, r in ipairs(Z) do y = y - 0.6 for _, s in ipairs(r) do if s:find("\\stochfrac") then tall = true end end end
      if tall then y = y - 0.25 * (#Z - 1) end
      y = y - 0.3
    end
  else U.gridtable(R, m, o, {}) end
end

-- Uebersicht der Kennzahlen mehrerer Datensaetze
local measure = {}
local titles
function X.draw_summary(E, m, o)
  local which = type(m.measures) == "string" and list(m.measures) or { "n", "min", "q1", "median", "q3", "max", "mean", "sd" }
  local R = { { "" } }
  for j, w in ipairs(which) do R[1][j + 1] = titles(w, m) or stop("measures: '" .. w .. "' unbekannt") end
  for i, d in ipairs(E) do
    local r = { word(title(d, m, i)) }
    for j, w in ipairs(which) do
      local ok, v = pcall(X.measure, d, w, m)       -- nicht bestimmte Kennzahl: Strich
      if not ok then warn(tostring(v)) end
      r[j + 1] = ok and v or "\\text{--}"
    end
    R[i + 1] = r
  end
  if m.orientation == "vertical" then
    local Z = {}
    for j = 1, #R[1] do Z[j] = {} for i = 1, #R do Z[j][i] = R[i][j] end end
    R = Z
  end
  U.gridtable(R, m, o, { even = false })
end

-- Staengel-Blatt-Diagramm
function X.draw_stemleaf(E, m, o)
  if #E > 2 then stop("\\stochStemLeaf zeichnet hoechstens zwei Datensaetze") end
  local lo, hi = inf, -inf
  for _, d in ipairs(E) do local s = sample(d, "\\stochStemLeaf") lo, hi = min(lo, s.min), max(hi, s.max) if not s.whole then stop("\\stochStemLeaf braucht ganze Anzahlen") end end
  local unit = plain(m.unit or "")
  if not unit then
    unit = 10 ^ floor(math.log(max(hi - lo, 1e-9) / 10 + 1e-12, 10) + 0.3)
    local ok, int = true, true
    for _, d in ipairs(E) do for _, x in ipairs(d.s.x) do if x ~= floor(x) then int = false end end end
    if int then unit = max(unit, 1) end
    for _, d in ipairs(E) do for _, x in ipairs(d.s.x) do if abs(x / unit - floor(x / unit + 0.5)) > 1e-6 then ok = false end end end
    if not ok then
      local fine = unit / 10
      if (hi - lo) / fine / 10 <= 15 then unit = fine end
    end
  end
  if unit <= 0 then stop("unit muss positiv sein") end
  local split = bool(m.split, false)
  local function row(x)                 -- Zeile, Staengel, Blatt; negative Zahlen spiegeln sich an 0
    local v = floor(abs(x) / unit + 1e-7)
    local st, leaf = v // 10, floor(v % 10)
    local neg = x < 0 and v > 0
    if split then local k = 2 * st + (leaf >= 5 and 1 or 0) return neg and -k - 1 or k, st, leaf, neg end
    return neg and -st - 1 or st, st, leaf, neg
  end
  local Z, a, b, cut = {}, inf, -inf, false
  for i, d in ipairs(E) do
    Z[i] = {}
    for j, x in ipairs(d.s.x) do
      local r, _, leaf = row(x)
      r = floor(r)
      a, b = min(a, r), max(b, r)
      Z[i][r] = Z[i][r] or {}
      for _ = 1, d.s.h[j] do table.insert(Z[i][r], leaf) end
      if abs(x / unit - floor(x / unit + 0.5)) > 1e-6 then cut = true end
    end
  end
  if b - a > 60 then stop("zu viele Zeilen; unit= vergroessern") end
  if cut then warn("Staengel-Blatt: Stellen nach der Blatteinheit sind abgeschnitten") end
  local back, h, w = #E == 2, 0.45, 0.24
  local y, L1, L2 = 0, 0, 0
  for r = a, b do
    local st = r < 0 and -r - 1 or r
    if split then st = st // 2 end
    y = y - h
    o:node("stoch stem", { 0, y }, "$" .. (r < 0 and "-" or "") .. floor(st) .. "$")
    local right, left = Z[back and 2 or 1][r] or {}, back and Z[1][r] or {}
    table.sort(right) table.sort(left)
    if r < 0 then table.sort(right, function(u, v) return u > v end) table.sort(left, function(u, v) return u > v end) end
    for k, leaf in ipairs(right) do o:node("stoch leaf", { 0.35 + k * w, y }, tostring(leaf)) end
    for k, leaf in ipairs(left) do o:node("stoch leaf", { -0.35 - k * w, y }, tostring(leaf)) end
    L1, L2 = max(L1, #right), max(L2, #left)
  end
  o:line("stoch table rule", { 0.35, -h / 2 }, { 0.35, y - h / 2 })
  if back then
    o:line("stoch table rule", { -0.35, -h / 2 }, { -0.35, y - h / 2 })
    o:node("stoch caption, anchor=south west", { 0.35, -h / 2 }, outside(title(E[2], m, 2)))
    o:node("stoch caption, anchor=south east", { -0.35, -h / 2 }, outside(title(E[1], m, 1)))
  end
  if bool(m.legend, true) then
    local d = E[back and 2 or 1]
    local x = d.s.x[max(1, ceil(#d.s.x / 2))]
    local _, st, leaf, neg = row(x)
    local v = (neg and -1 or 1) * floor(abs(x) / unit + 1e-7) * unit
    o:node("stoch caption, anchor=north west", { -0.3, y - h / 2 - 0.1 }, "$" .. (neg and "-" or "") .. floor(st) .. "\\mid " .. leaf .. "$ " .. (m.de and "bedeutet" or "means") .. " $" .. raw(v, m) .. "$")
  end
end

------------------------------------------------------------------------
-- 4. Diagramme fuer ein Merkmal
------------------------------------------------------------------------
local function value(c, d, total) return total and c.h or c.h / d.n end
local function ylabel(total) return total and "H" or "h" end
local function absolute(m)
  if m.show and m.show ~= "absolute" and m.show ~= "relative" then stop("show=" .. m.show .. " unbekannt (absolute, relative)") end
  return m.show ~= "relative"
end
function X.draw_dataplot(E, m, o)
  local total = absolute(m)
  local style = m.style or "bars"
  if not ({ bars = 1, horizontal = 1, stacked = 1, sticks = 1, polygon = 1 })[style] then stop("style=" .. style .. " unbekannt (bars, horizontal, stacked, sticks, polygon)") end
  -- gemeinsame Merkmale aller Datensaetze
  local C, I, V = {}, {}, {}
  local metric = true
  for i, d in ipairs(E) do
    V[i] = {}
    for _, c in ipairs(categories(d, m)) do
      if not I[c.key] then I[c.key] = c C[#C + 1] = c end
      if not c.x then metric = false end
      V[i][c.key] = value(c, d, total)
    end
  end
  if metric then
    table.sort(C, function(a, b) return a.x < b.x end)
    for i, c in ipairs(C) do c.pos = c.x end
    local gap = inf
    for i = 2, #C do gap = min(gap, C[i].x - C[i - 1].x) end
    if (C[#C].x - C[1].x) / gap > 60 or style == "horizontal" then metric = false else for _, c in ipairs(C) do c.gap = gap < inf and gap or 1 end end
  end
  if not metric then for i, c in ipairs(C) do c.pos, c.gap = i, 1 end end
  local gap, k = C[1].gap, #E
  local flat = style == "horizontal"
  local A, add = plotter(m)
  local top, bw = 0, gap * 0.8 / (style == "stacked" and 1 or k)
  local low = {}
  local names = k > 1
  for i, d in ipairs(E) do
    local Y = {}
    local c1 = color(m, i)
    if style == "polygon" or style == "sticks" then
      for _, c in ipairs(C) do local v = V[i][c.key] or 0 Y[#Y + 1] = { c.pos, v } top = max(top, v) end
      if style == "polygon" then add("stoch polygon, " .. c1, "coordinates {" .. U.coords(Y) .. "}", names and outside(title(d, m, i)) or nil)
      else
        for _, e in ipairs(Y) do e[1] = e[1] + (i - (k + 1) / 2) * gap * 0.12 end
        add("ycomb, stoch stick, mark=*, " .. c1, "coordinates {" .. U.coords(Y) .. "}", names and outside(title(d, m, i)) or nil)
      end
      if bool(m.numbers, false) then for _, e in ipairs(Y) do A[#A + 1] = "\\node[stoch number] at (axis cs:" .. num(e[1]) .. "," .. num(e[2]) .. ") {$" .. (total and raw(e[2], m) or share(e[2], m)) .. "$};" end end
    else
      for j, c in ipairs(C) do
        local v = V[i][c.key] or 0
        local fill = k == 1 and #m.fills > 1 and m.fills[(j - 1) % #m.fills + 1] or c1
        local x1 = style == "stacked" and c.pos - bw / 2 or c.pos - gap * 0.4 + (i - 1) * bw
        local y0 = style == "stacked" and (low[c.key] or 0) or 0
        if flat then x1 = c.pos - gap * 0.4 + (i - 1) * bw end
        low[c.key] = y0 + v
        top = max(top, y0 + v)
        local function at(x, y) return "(axis cs:" .. (flat and num(y) .. "," .. num(x) or num(x) .. "," .. num(y)) .. ")" end
        if v > 0 then A[#A + 1] = "\\path[stoch bar, fill=" .. fill .. "] " .. at(x1, y0) .. " rectangle " .. at(x1 + bw, y0 + v) .. ";" end
        if bool(m.numbers, false) and (v > 0 or style ~= "stacked") then
          local t = "{$" .. (total and raw(v, m) or share(v, m)) .. "$}"
          if style == "stacked" then A[#A + 1] = "\\node[stoch number inside] at " .. at(c.pos, y0 + v / 2) .. " " .. t .. ";"
          else A[#A + 1] = "\\node[stoch number" .. (flat and ", right" or "") .. "] at " .. at(x1 + bw / 2, v) .. " " .. t .. ";" end
        end
      end
      if names then add("stoch bar, area legend, fill=" .. c1, "coordinates {(0,-1)}", outside(title(d, m, i))) end
    end
  end
  if m.overlay then top = m.overlay(add, C[1].pos, C[#C].pos, top, total and E[1].n or 1) end
  local a, b = C[1].pos - 0.65 * gap, C[#C].pos + 0.65 * gap
  local u, v = flat and "y" or "x", flat and "x" or "y"
  local opt = { "stoch axis", u .. "min=" .. num(a), u .. "max=" .. num(b), v .. "min=0", v .. "max=" .. num(1.13 * top) }
  local xt, xl = {}, {}
  local every = max(1, ceil(#C / 24))
  for i, c in ipairs(C) do if (i - 1) % every == 0 then xt[#xt + 1] = num(c.pos) xl[#xl + 1] = "{" .. c.o .. "}" end end
  opt[#opt + 1] = u .. "tick={" .. table.concat(xt, ",") .. "}, " .. u .. "ticklabels={" .. table.concat(xl, ",") .. "}"
  if flat then
    opt[#opt + 1] = "y dir=reverse, axis x line=bottom, height=" .. fmt(1.9 + #C * (0.35 + 0.25 * k), 2) .. "cm"
  end
  ticks(opt, m, v, 0, top * 1.05, total and min(6, max(1, ceil(top))) or 5, percent(m) and not total)
  opt[#opt + 1] = v .. "label={$" .. ylabel(total) .. "$}"
  axis(o, opt, A, m)
end

function X.draw_pie(E, m, o)
  local d = one(E, "\\stochPie")
  local C = categories(d, m)
  local r, style = plain(m.radius or "") or 1.8, m.style or "circle"
  local show = type(m.show) == "string" and D.set(table.concat(list(m.show), ";")) or { names = true, percent = true }
  local function text(c, j)
    local t = {}
    if show.names then t[#t + 1] = c.o end
    if show.absolute then t[#t + 1] = "$" .. raw(c.h, m) .. "$" end
    if show.percent then t[#t + 1] = "$" .. share(c.h / d.n, m, true) .. "$" end
    if show.relative then t[#t + 1] = "$" .. share(c.h / d.n, m) .. "$" end
    if show.angle then t[#t + 1] = "$" .. N(360 * c.h / d.n, m, 1) .. "^\\circ$" end
    return table.concat(t, "\\\\")
  end
  local out = {}
  for _, e in ipairs(type(m.explode) == "string" and list(m.explode) or {}) do out[e] = true end
  local function fill(j) return "stoch slice, fill=" .. (m.fills[(j - 1) % max(1, #m.fills) + 1] or hue(j)) end
  if style == "strip" then
    local w, x = 5 * r, 0
    for j, c in ipairs(C) do
      local b = c.h / d.n * w
      if c.h > 0 then
        o:rect(fill(j), x, 0, x + b, 0.8)
        local t = text(c)
        if t ~= "" then
          if b >= 0.75 then o:node("stoch slice label, name=" .. o.name .. "-" .. j, { x + b / 2, 0.4 }, t)
          else o:node("stoch slice label, anchor=" .. "north, name=" .. o.name .. "-" .. j, { x + b / 2, -0.08 }, t) end
        end
      end
      x = x + b
    end
    return
  elseif style ~= "circle" and style ~= "donut" then stop("style=" .. style .. " unbekannt (circle, donut, strip)") end
  local ri = style == "donut" and 0.55 * r or 0
  local a = 90
  for j, c in ipairs(C) do
    local p = c.h / d.n
    local b = a - 360 * p
    if p > 0 then
      local mid = (a + b) / 2 * pi / 180
      local dx, dy = 0, 0
      if out[c.key] then dx, dy = 0.12 * r * cos(mid), 0.12 * r * sin(mid) end
      local s = "\\begin{scope}[shift={" .. o:co { dx, dy } .. "}]"
      o:emit(s)
      if p > 0.999999 then
        o:emit("\\path[" .. fill(j) .. ", even odd rule] (0,0) circle[radius=" .. fmt(r, 4) .. "]" .. (ri > 0 and " (0,0) circle[radius=" .. fmt(ri, 4) .. "]" or "") .. ";")
      elseif ri > 0 then
        o:emit(string.format("\\path[%s] (%s:%s) arc[start angle=%s, end angle=%s, radius=%s] -- (%s:%s) arc[start angle=%s, end angle=%s, radius=%s] -- cycle;",
          fill(j), fmt(a, 4), fmt(r, 4), fmt(a, 4), fmt(b, 4), fmt(r, 4), fmt(b, 4), fmt(ri, 4), fmt(b, 4), fmt(a, 4), fmt(ri, 4)))
      else
        o:emit(string.format("\\path[%s] (0,0) -- (%s:%s) arc[start angle=%s, end angle=%s, radius=%s] -- cycle;", fill(j), fmt(a, 4), fmt(r, 4), fmt(a, 4), fmt(b, 4), fmt(r, 4)))
      end
      local t = text(c)
      if t ~= "" then
        local inside = p >= 0.12 and style == "circle" and M.width(c.t) < 0.95 * r
        local rr = inside and 0.62 * r or r + 0.12
        local g = (a + b) / 2 % 360
        local anchor = inside and "center" or g < 20 and "west" or g < 70 and "south west" or g < 110 and "south" or g < 160 and "south east" or g < 200 and "east" or g < 250 and "north east" or g < 290 and "north" or g < 340 and "north west" or "west"
        o:emit("\\node[stoch slice label, anchor=" .. anchor .. ", name=" .. o.name .. "-" .. j .. "] at (" .. fmt(g, 3) .. ":" .. fmt(rr, 4) .. ") {" .. t .. "};")
      end
      o:emit("\\end{scope}")
      o:co { (r + 0.2) * cos(mid), (r + 0.2) * sin(mid) }
    end
    a = b
  end
end

local function measuresof(d, m)       -- Mittelwert, Standardabweichung, Quantil: auch fuer Klassen
  local s = d.kind == "classes" and d.g or sample(d, "die Kennzahl")
  return s.mean, sqrt(s:variance(m.div)), function(p) return s:quantile(p, m.q) end
end
function X.draw_histogram(E, m, o)
  local show = m.show or "density"
  if show ~= "density" and show ~= "absolute" and show ~= "relative" then stop("show=" .. show .. " unbekannt (density, absolute, relative)") end
  local A, add = plotter(m)
  local a, b, top = inf, -inf, 0
  if #E > 1 and not (m.classes and strip(m.classes):find("[,.]")) then
    -- gemeinsame Klassen fuer alle Reihen
    local V, H = {}, {}
    for _, d in ipairs(E) do local s = sample(d, "\\stochHistogram") for i, x in ipairs(s.x) do V[#V + 1], H[#H + 1] = x, s.h[i] end end
    local e = S.edges(S.new(V, H), { count = m.classes and plain(m.classes), width = m["width of classes"] and plain(m["width of classes"]), start = m.start and plain(m.start) })
    local t = {}
    for i, x in ipairs(e) do t[i] = string.format("%.15g", x) end
    m.classes = table.concat(t, ",")
  end
  for i, d in ipairs(E) do
    local C = classes(d, m)
    local w0 = C[1].hi - C[1].lo
    for _, c in ipairs(C) do if show ~= "density" and abs(c.hi - c.lo - w0) > 1e-6 * w0 then warn("Histogramm: bei ungleichen Klassen nur show=density flaechentreu") break end end
    local function y(c) return show == "absolute" and c.h or show == "relative" and c.h / d.n or c.h / d.n / (c.hi - c.lo) end
    local cl = color(m, i)
    for j, c in ipairs(C) do
      a, b, top = min(a, c.lo), max(b, c.hi), max(top, y(c))
      if c.h > 0 then
        A[#A + 1] = "\\path[stoch bar, stoch class bar" .. (#E > 1 and ", fill opacity=0.45" or "") .. ", fill=" .. cl .. "] (axis cs:" .. num(c.lo) .. ",0) rectangle (axis cs:" .. num(c.hi) .. "," .. num(y(c)) .. ");"
        if bool(m.numbers, false) then A[#A + 1] = "\\node[stoch number] at (axis cs:" .. num((c.lo + c.hi) / 2) .. "," .. num(y(c)) .. ") {$" .. raw(c.h, m) .. "$};" end
      end
    end
    if #E > 1 then add("stoch bar, area legend, fill opacity=0.45, fill=" .. cl, "coordinates {(0,-1)}", outside(title(d, m, i))) end
    if bool(m.polygon, false) then
      local Y = { { C[1].lo - w0 / 2, 0 } }
      for _, c in ipairs(C) do Y[#Y + 1] = { (c.lo + c.hi) / 2, y(c) } end
      Y[#Y + 1] = { C[#C].hi + (C[#C].hi - C[#C].lo) / 2, 0 }
      a, b = min(a, Y[1][1]), max(b, Y[#Y][1])
      add("stoch polygon, " .. (#E > 1 and cl or "black"), "coordinates {" .. U.coords(Y) .. "}")
    end
    if bool(m.normal, false) then
      local mu, sd = measuresof(d, m)
      local f = show == "density" and 1 or show == "relative" and w0 or w0 * d.n
      local Y = {}
      if sd > 0 then
        for j = 0, 160 do
          local x = mu - 3.5 * sd + 7 * sd * j / 160
          if x >= a - w0 and x <= b + w0 then Y[#Y + 1] = { x, f / (sd * sqrt(2 * pi)) * math.exp(-((x - mu) / sd) ^ 2 / 2) } top = max(top, Y[#Y][2]) end
        end
        add("stoch curve, " .. (#E > 1 and cl or color(m, i + 1)), "coordinates {" .. U.coords(Y) .. "}")
      end
    end
  end
  if m.overlay then
    local C = classes(E[1], m)
    local w = C[1].hi - C[1].lo
    top = m.overlay(add, a, b, top, show == "density" and 1 or show == "relative" and w or w * E[1].n)
  end
  local pad = 0.04 * (b - a)
  local opt = { "stoch axis", "xmin=" .. num(a - pad), "xmax=" .. num(b + pad), "ymin=0", "ymax=" .. num(1.13 * top) }
  local C = classes(E[1], m)
  if #C <= 12 and #E == 1 and not K.parse(m.rest).map.xtick then
    local x, t = { num(C[1].lo) }, { "{$" .. raw(C[1].lo, m) .. "$}" }
    for _, c in ipairs(C) do x[#x + 1] = num(c.hi) t[#t + 1] = "{$" .. raw(c.hi, m) .. "$}" end
    opt[#opt + 1] = "xtick={" .. table.concat(x, ",") .. "}, xticklabels={" .. table.concat(t, ",") .. "}"
  else ticks(opt, m, "x", a, b, 10) end
  ticks(opt, m, "y", 0, top * 1.05, 5, percent(m) and show == "relative")
  opt[#opt + 1] = "xlabel={" .. (E[1].labelled and outside(E[1].xname) or "$x$") .. "}, ylabel={$" .. (show == "density" and "h/\\Delta x" or show == "absolute" and "H" or "h") .. "$}"
  axis(o, opt, A, m)
end

-- empirische Verteilungsfunktion als Treppe, bei Klassen als Streckenzug
function X.draw_cumulative(E, m, o)
  local total = absolute(m) and m.show ~= nil
  local A, add = plotter(m)
  local a, b, top = inf, -inf, 0
  for i, d in ipairs(E) do
    local cl = color(m, i)
    local f = total and 1 or 1 / d.n
    top = max(top, d.n * f)
    local name = #E > 1 and outside(title(d, m, i)) or nil
    if d.kind == "classes" or m.classes then
      local C, c0 = classes(d, m), 0
      local Y = { { C[1].lo, 0 } }
      for _, c in ipairs(C) do
        if c.lo > Y[#Y][1] then Y[#Y + 1] = { c.lo, c0 * f } end
        c0 = c0 + c.h Y[#Y + 1] = { c.hi, c0 * f }
      end
      a, b = min(a, C[1].lo), max(b, C[#C].hi)
      add("stoch curve, mark=*, mark size=1.4pt, " .. cl, "coordinates {" .. U.coords(Y) .. "}", name)
    else
      local s = sample(d, "\\stochCumulative")
      local w = max(s.max - s.min, 1e-9)
      a, b = min(a, s.min - 0.08 * w), max(b, s.max + 0.08 * w)
      local Y = { { s.min - 0.08 * w, 0 } }
      for j, x in ipairs(s.x) do Y[#Y + 1] = { x, Y[#Y][2] } Y[#Y + 1] = { x, s.cum[j] * f } end
      Y[#Y + 1] = { s.max + 0.08 * w, d.n * f }
      add("stoch curve, line join=miter, " .. cl, "coordinates {" .. U.coords(Y) .. "}", name)
    end
  end
  for _, e in ipairs(list(type(m.mark) == "string" and m.mark or nil)) do
    local p = plain(({ q1 = "0.25", median = "0.5", q3 = "0.75" })[e] or e)
    if not p or p <= 0 or p >= 1 then stop("mark braucht Anteile zwischen 0 und 1 oder q1, median, q3") end
    for i, d in ipairs(E) do
      local g = (d.kind == "classes" and d.g) or m.classes and S.grouped(classes(d, m))
      local x
      if g then x = g:quantile(p) else x = d.s:quantile(p, m.q) end
      local y = p * (total and d.n or 1)
      A[#A + 1] = "\\draw[stoch guide, -{Stealth[length=4pt]}] (axis cs:" .. num(a) .. "," .. num(y) .. ") -| (axis cs:" .. num(x) .. ",0);"
      A[#A + 1] = "\\node[stoch value, " .. (#list(m.mark) * #E > 1 and "rotate=90, " or "") .. "anchor=south west] at (axis cs:" .. num(x) .. ",0) {$" .. N(x, m) .. "$};"
    end
  end
  if m.overlay then m.overlay(add, a, b, top, total and E[1].n or 1) end
  local opt = { "stoch axis", "xmin=" .. num(a), "xmax=" .. num(b), "ymin=0", "ymax=" .. num(1.08 * top) }
  ticks(opt, m, "x", a, b, 8)
  ticks(opt, m, "y", 0, top, total and 5 or 4, percent(m) and not total)
  opt[#opt + 1] = "xlabel={$x$}, ylabel={$" .. (total and "H_{\\le}" or "h_{\\le}") .. "$}"
  axis(o, opt, A, m)
end

-- Boxplot: gezeichnet auf einer Achse, waagerecht (Vorgabe) oder senkrecht
function X.draw_boxplot(E, m, o)
  local B = {}
  if m.five then
    local F1 = list(m.five)
    if F1[1] and not list(F1[1])[2] then F1 = { m.five } end
    for i, e in ipairs(F1) do
      local v = numbers(e, "five")
      if #v ~= 5 then stop("five braucht fuenf Zahlen: Minimum, q1, Median, q3, Maximum") end
      for j = 2, 5 do if v[j] < v[j - 1] then stop("five: die Zahlen muessen aufsteigen") end end
      B[i] = { lo = v[1], q1 = v[2], med = v[3], q3 = v[4], hi = v[5], min = v[1], max = v[5], out = {}, t = type(m.names) == "string" and list(m.names)[i] or "" }
    end
  end
  for i, d in ipairs(E) do
    local s = sample(d, "\\stochBoxplot")
    local q1, med, q3 = s:quartiles(m.q)
    local e = { q1 = q1, med = med, q3 = q3, lo = s.min, hi = s.max, min = s.min, max = s.max, out = {}, mean = s.mean, s = s, t = title(d, m, i) }
    if m.whiskers and m.whiskers ~= "range" then
      local k = m.whiskers == "tukey" and 1.5 or plain(m.whiskers) or stop("whiskers=" .. tostring(m.whiskers) .. " unbekannt (range, tukey oder ein Faktor)")
      e.out, e.lo, e.hi = s:outliers(k, m.q)
    end
    B[#B + 1] = e
  end
  local flat = m.orientation ~= "vertical"
  local a, b = inf, -inf
  for _, e in ipairs(B) do a, b = min(a, e.min), max(b, e.max) end
  local w = b > a and b - a or 1
  a, b = a - 0.06 * w, b + 0.06 * w
  if type(m.range) == "string" then
    local u, v = strip(m.range):match("^(.-)%.%.(.-)$")
    a, b = u and plain(u) or stop("range={a..b}"), plain(v) or stop("range={a..b}")
  end
  local A, n = {}, #B
  local function at(x, y) return "(axis cs:" .. (flat and num(x) .. "," .. num(y) or num(y) .. "," .. num(x)) .. ")" end
  local yt, yl, names = {}, {}, false
  for i, e in ipairs(B) do
    local y, cl, h = flat and n + 1 - i or i, color(m, i), 0.3
    local function line(st, x1, y1, x2, y2) A[#A + 1] = "\\draw[" .. st .. "] " .. at(x1, y1) .. " -- " .. at(x2, y2) .. ";" end
    line("stoch whisker", e.lo, y, e.q1, y) line("stoch whisker", e.q3, y, e.hi, y)
    line("stoch whisker", e.lo, y - h / 2, e.lo, y + h / 2) line("stoch whisker", e.hi, y - h / 2, e.hi, y + h / 2)
    A[#A + 1] = "\\path[stoch box plot, fill=" .. cl .. "!45] " .. at(e.q1, y - h) .. " rectangle " .. at(e.q3, y + h) .. ";"
    line("stoch median", e.med, y - h, e.med, y + h)
    if e.s and bool(m.points, false) then
      for j, x in ipairs(e.s.x) do
        for k = 1, min(e.s.h[j], 30) do A[#A + 1] = "\\fill[stoch data point] " .. at(x, y - h * 0.8 + 1.6 * h * (k - 0.5) / min(e.s.h[j], 30)) .. " circle[radius=1pt];" end
      end
    end
    for _, x in ipairs(e.out) do A[#A + 1] = "\\draw[stoch outlier] " .. at(x, y) .. " circle[radius=1.6pt];" end
    if e.mean and bool(m.mean, false) then A[#A + 1] = "\\node[stoch mean mark] at " .. at(e.mean, y) .. " {};" end
    if bool(m.numbers, false) then
      local last
      for _, x in ipairs { e.lo, e.q1, e.med, e.q3, e.hi } do
        if x ~= last then
          A[#A + 1] = "\\node[stoch number" .. (x == e.med and (flat and ", below" or ", left") or flat and "" or ", right") .. "] at " .. at(x, x == e.med and y - h or y + h) .. " {$" .. N(x, m) .. "$};"
        end
        last = x
      end
    end
    yt[i], yl[i] = num(y), "{" .. outside(e.t) .. "}"
    if e.t ~= "" and (n > 1 or m.names or m.labels) then names = true end
  end
  local u, v = flat and "x" or "y", flat and "y" or "x"
  local opt = { "stoch axis", u .. "min=" .. num(a), u .. "max=" .. num(b), v .. "min=0.4", v .. "max=" .. num(n + (bool(m.numbers, false) and flat and 0.75 or 0.6)),
    "axis " .. v .. " line=none", flat and "height=" .. fmt(1.6 + (bool(m.numbers, false) and 1.55 or 0.95) * n, 2) .. "cm" or "width=" .. fmt(2 + 1.5 * n, 2) .. "cm" }
  if names then
    opt[7] = nil
    table.insert(opt, 7, flat and "height=" .. fmt(1.6 + (bool(m.numbers, false) and 1.55 or 0.95) * n, 2) .. "cm" or "width=" .. fmt(2 + 1.5 * n, 2) .. "cm")
    opt[6] = v .. " axis line style={draw=none}, " .. v .. "tick style={draw=none}"
    opt[#opt + 1] = v .. "tick={" .. table.concat(yt, ",") .. "}, " .. v .. "ticklabels={" .. table.concat(yl, ",") .. "}"
  end
  ticks(opt, m, u, a, b, 9)
  axis(o, opt, A, m)
end

function X.draw_dotplot(E, m, o)
  local a, b, top = inf, -inf, 0
  local A = {}
  local n = #E
  local yt, yl = {}, {}
  local y = 0
  for i = n, 1, -1 do
    local s = sample(E[i], "\\stochDotPlot")
    if not s.whole then stop("\\stochDotPlot braucht ganze Anzahlen") end
    a, b = min(a, s.min), max(b, s.max)
    local h = 0
    for j, x in ipairs(s.x) do
      h = max(h, s.h[j])
      for k = 1, s.h[j] do A[#A + 1] = "\\fill[stoch data dot, " .. color(m, i) .. "] (axis cs:" .. num(x) .. "," .. num(y + k + 0.4) .. ") circle[radius=2pt];" end
    end
    if bool(m.mean, false) then A[#A + 1] = "\\node[stoch mean mark] at (axis cs:" .. num(s.mean) .. "," .. num(y + 0.2) .. ") {};" end
    yt[#yt + 1], yl[#yl + 1] = num(y + 1.4), "{" .. outside(title(E[i], m, i)) .. "}"
    if i < n then A[#A + 1] = "\\draw[stoch level line] (axis cs:" .. num(s.min) .. "," .. num(y + 0.25) .. ") -- (axis cs:" .. num(s.max) .. "," .. num(y + 0.25) .. ");" end
    y = y + h + 1.6
  end
  local w = b > a and b - a or 1
  local opt = { "stoch axis", "xmin=" .. num(a - 0.06 * w), "xmax=" .. num(b + 0.06 * w), "ymin=0", "ymax=" .. num(y), "height=" .. fmt(min(14, 1.6 + 0.22 * y), 2) .. "cm" }
  if n > 1 then opt[#opt + 1] = "y axis line style={draw=none}, ytick style={draw=none}, ytick={" .. table.concat(yt, ",") .. "}, yticklabels={" .. table.concat(yl, ",") .. "}"
  else opt[#opt + 1] = "axis y line=none" end
  ticks(opt, m, "x", a, b, 9)
  axis(o, opt, A, m)
end

------------------------------------------------------------------------
-- 5. Zwei Merkmale
------------------------------------------------------------------------
local function coefficient(c, m) return nr(c, m, abs(c) >= 100 and 2 or abs(c) >= 1 and 3 or 4) end
local function equation(R, m)           -- Funktionsterm
  local c, k = R.c, R.kind
  local function sg(x, first) return x < 0 and "-" or first and "" or "+" end
  if R.degree or k == "proportional" then
    local s = ""
    for i = #c, 1, -1 do
      if c[i] ~= 0 and not (k == "proportional" and i == 1) then
        s = s .. sg(c[i], s == "") .. (coefficient(abs(c[i]), m)) .. (i == 1 and "" or i == 2 and "\\,x" or "\\,x^{" .. i - 1 .. "}")
      end
    end
    return s == "" and "0" or s
  end
  local a, b = (coefficient(c[1], m)), (coefficient(c[2], m))
  if k == "exponential" then return a .. "\\cdot " .. b .. "^{x}"
  elseif k == "power" then return a .. "\\cdot x^{" .. b .. "}" end
  return a .. sg(c[2]) .. (coefficient(abs(c[2]), m)) .. "\\cdot\\ln x"
end
local function twin(d, what)
  if d.kind ~= "pairs" then stop(what .. " braucht Wertepaare (x und y oder pairs)") end
  return d
end
-- logarithmische Achsen: log=x, log=y oder log=xy
local function lg(v) return math.log(v, 10) end
local function logs(m)
  if not m.log then return false, false end
  local s = trim(strip(tostring(m.log)))
  if s ~= "x" and s ~= "y" and s ~= "xy" then stop("log=" .. s .. " unbekannt (x, y, xy)") end
  return s:find("x") ~= nil, s:find("y") ~= nil
end
local function positive(d, lx, ly)
  local A, B, l = {}, {}, d.labels and {}
  for i, x in ipairs(d.PX) do
    if (not lx or x > 0) and (not ly or d.PY[i] > 0) then A[#A + 1], B[#B + 1] = x, d.PY[i] if l then l[#A] = d.labels[i] end end
  end
  if #A < #d.PX then warn(fmt(#d.PX - #A, 0) .. " Punkte ohne positive Werte fehlen auf der logarithmischen Achse") end
  if #A == 0 then stop("keine positiven Werte fuer die logarithmische Achse") end
  d.PX, d.PY, d.labels, d.n = A, B, l, #A
end
local function logticks(opt, key, a, b, m)
  local rest = K.parse(m.rest).map
  opt[#opt + 1] = key .. "mode=log"
  if rest[key .. "tick"] then return end
  local step = max(1, ceil((b - a) / 7))
  local X, T = {}, {}
  local function put(v, t) X[#X + 1], T[#T + 1] = num(v), "{$" .. t .. "$}" end
  for e = floor(a), ceil(b) do
    for _, f in ipairs(b - a < 1 and { 1, 2, 3, 5 } or b - a < 2 and { 1, 3 } or { 1 }) do
      local v = lg(f) + e
      if v >= a - 1e-9 and v <= b + 1e-9 and e % step == 0 then
        put(10 ^ v, (e >= -2 and e <= 3) and (decimal(f * 10.0 ^ e, 3, m.de)) or (f == 1 and "" or f .. "\\cdot ") .. "10^{" .. e .. "}")
      end
    end
  end
  opt[#opt + 1] = key .. "tick={" .. table.concat(X, ",") .. "}, " .. key .. "ticklabels={" .. table.concat(T, ",") .. "}"
end
-- Residuen statt der Werte; bei logarithmischer y-Achse Residuen der Zehnerlogarithmen
local function remainders(E, m, lx, ly)
  local R = {}
  local kind = type(m.fit) == "string" and list(m.fit)[1] or lx and ly and "power" or "linear"
  for k, d in ipairs(E) do
    twin(d, "\\stochScatter")
    if lx or ly then positive(d, lx, ly) end
    local r = S.regression(d.PX, d.PY, kind)
    local e = { name = d.name, xname = d.xname, labels = d.labels, kind = "pairs", n = d.n, PX = d.PX, PY = {},
      yname = (m.de and "Residuum" or "residual") .. (ly and " ($\\lg y$)" or "") }
    for i, x in ipairs(d.PX) do e.PY[i] = ly and lg(d.PY[i]) - lg(r.f(x)) or d.PY[i] - r.f(x) end
    R[k] = e
  end
  return R
end
function X.draw_scatter(E, m, o)
  local A, add = plotter(m)
  local x1, x2, y1, y2 = inf, -inf, inf, -inf
  local lx, ly = logs(m)
  if m.show == "residuals" then E = remainders(E, m, lx, ly) m.fit, m.residuals = nil, nil ly = false
  elseif m.show then stop("show=" .. tostring(m.show) .. " unbekannt (residuals)") end
  for _, d in ipairs(E) do
    twin(d, "\\stochScatter")
    if lx or ly then positive(d, lx, ly) end
    for i, x in ipairs(d.PX) do x1, x2, y1, y2 = min(x1, x), max(x2, x), min(y1, d.PY[i]), max(y2, d.PY[i]) end
  end
  if lx then x1, x2 = lg(x1), lg(x2) end
  if ly then y1, y2 = lg(y1), lg(y2) end
  local w, h = x2 > x1 and x2 - x1 or 1, y2 > y1 and y2 - y1 or 1
  x1, x2, y1, y2 = x1 - 0.07 * w, x2 + 0.07 * w, y1 - 0.09 * h, y2 + 0.09 * h
  if E[1].labels and bool(m.labels, true) then x2 = x2 + 0.12 * w end
  local function zero(a, b) if a > 0 and a < 0.25 * (b - a) then return 0 end return a end
  if not lx then x1 = zero(x1, x2) end
  if not ly then y1 = zero(y1, y2) end
  if type(m.domain) == "string" then
    local u, v = strip(m.domain):match("^(.-)%.%.(.-)$")
    x1, x2 = u and plain(u) or stop("domain={a..b}"), plain(v) or stop("domain={a..b}")
    if lx then x1, x2 = lg(x1), lg(x2) end
  end
  local fits = type(m.fit) == "string" and list(m.fit) or m.fit and { "linear" } or {}
  local n = 0
  for i, d in ipairs(E) do
    local cl = color(m, i)
    local Z = {}
    for j, x in ipairs(d.PX) do Z[j] = { x, d.PY[j] } end
    for f, k in ipairs(fits) do
      local R = S.regression(d.PX, d.PY, k)
      local Y = {}
      local steps = R.degree == 1 and not lx and not ly and 1 or 150
      for j = 0, steps do
        local x = x1 + (x2 - x1) * j / steps
        if lx then x = 10 ^ x end
        local y = R.f(x)
        if not (ly and y <= 0) and y == y and abs(y) < inf then Y[#Y + 1] = { x, y } end
      end
      n = n + 1
      local t
      if bool(m.equation, true) then t = "$y=" .. equation(R, m) .. "$" end
      if f == 1 and bool(m.residuals, false) then
        for j, x in ipairs(d.PX) do A[#A + 1] = "\\draw[stoch residual] (axis cs:" .. num(x) .. "," .. num(d.PY[j]) .. ") -- (axis cs:" .. num(x) .. "," .. num(R.f(x)) .. ");" end
      end
      if m.residuals == "squares" and f == 1 then
        for j, x in ipairs(d.PX) do
          local e = d.PY[j] - R.f(x)
          -- Quadrat in cm: Breite gleich Hoehe auf dem Papier
          A[#A + 1] = "\\path let \\p1=($(axis cs:" .. num(x) .. "," .. num(d.PY[j]) .. ")-(axis cs:" .. num(x) .. "," .. num(R.f(x)) .. ")$) in [stoch residual square, fill=" .. cl .. "] (axis cs:" .. num(x) .. "," .. num(R.f(x)) .. ") rectangle +(\\y1,\\y1);"
        end
      end
      add("stoch curve, " .. color(m, #E + n), "coordinates {" .. U.coords(Y) .. "}", t)
    end
    add("stoch scatter, " .. (#Z > 300 and "mark size=" .. (#Z > 2000 and "0.4pt, " or "0.7pt, ") or "") .. cl, "coordinates {" .. U.coords(Z) .. "}", #E > 1 and outside(title(d, m, i)) or nil)
    if d.labels and bool(m.labels, true) then for j, e in ipairs(Z) do if d.labels[j] then A[#A + 1] = "\\node[stoch point label] at (axis cs:" .. num(e[1]) .. "," .. num(e[2]) .. ") {" .. outside(d.labels[j]) .. "};" end end end
    if bool(m.center, false) then
      local p = S.pair(d.PX, d.PY)
      A[#A + 1] = "\\draw[stoch guide] (axis cs:" .. num(p.mx) .. "," .. num(y1) .. ") -- (axis cs:" .. num(p.mx) .. "," .. num(y2) .. ") (axis cs:" .. num(x1) .. "," .. num(p.my) .. ") -- (axis cs:" .. num(x2) .. "," .. num(p.my) .. ");"
      A[#A + 1] = "\\node[stoch mean mark] at (axis cs:" .. num(p.mx) .. "," .. num(p.my) .. ") {};"
    end
  end
  local d = E[1]
  local real = lx and function(v) return 10 ^ v end or function(v) return v end
  local reay = ly and function(v) return 10 ^ v end or function(v) return v end
  if m.show == "residuals" then A[#A + 1] = "\\draw[stoch guide] (axis cs:" .. num(real(x1)) .. ",0) -- (axis cs:" .. num(real(x2)) .. ",0);" end
  local lx1, lx2, ly1, ly2 = x1, x2, y1, y2
  x1, x2, y1, y2 = real(x1), real(x2), reay(y1), reay(y2)
  local opt = { "stoch axis", "clip mode=global", "xmin=" .. num(x1), "xmax=" .. num(x2), "ymin=" .. num(y1), "ymax=" .. num(y2),
    "legend style={at={(0.5,-0.17)}, anchor=north}" }
  if lx then logticks(opt, "x", lx1, lx2, m) else ticks(opt, m, "x", x1, x2, 7) end
  if ly then logticks(opt, "y", ly1, ly2, m) else ticks(opt, m, "y", y1, y2, 6) end
  opt[#opt + 1] = "xlabel={" .. (d.xname and outside(d.xname) or "$x$") .. "}, ylabel={" .. (d.yname and outside(d.yname) or "$y$") .. "}"
  axis(o, opt, A, m)
end

------------------------------------------------------------------------
-- 6. Kennzahlen und Rechnungen im Text
------------------------------------------------------------------------
local function G1(d) return d.kind == "classes" and d.g or d.s or stop("die Kennzahl braucht Zahlen") end
local function only(d) return d.kind == "numbers" and d.s or stop("die Kennzahl braucht eine Reihe von Zahlen") end
local function quart(d, m, i)
  if d.kind == "classes" then return d.g:quantile(i / 4) end
  return (select(i, only(d):quartiles(m.q)))
end
measure = {
  n = function(d) return d.n end,
  sum = function(d) return only(d).sum end,
  min = function(d) return d.kind == "classes" and d.classes[1].lo or only(d).min end,
  max = function(d) return d.kind == "classes" and d.classes[#d.classes].hi or only(d).max end,
  range = function(d) return only(d).max - only(d).min end,
  mean = function(d) return G1(d).mean end,
  median = function(d, m) return quart(d, m, 2) end,
  q1 = function(d, m) return quart(d, m, 1) end,
  q3 = function(d, m) return quart(d, m, 3) end,
  iqr = function(d, m) return quart(d, m, 3) - quart(d, m, 1) end,
  variance = function(d, m) return G1(d):variance(m.div) end,
  sd = function(d, m) return sqrt(G1(d):variance(m.div)) end,
  deviation = function(d) return only(d):deviation() end,
  mad = function(d) return only(d):mad() end,
  cv = function(d, m) return sqrt(G1(d):variance(m.div)) / G1(d).mean end,
  skewness = function(d) return only(d):skewness() end,
  kurtosis = function(d) return only(d):kurtosis() end,
  geometric = function(d) return only(d):geometric() end,
  harmonic = function(d) return only(d):harmonic() end,
}
local pairmeasure = {
  ["mean x"] = function(p) return p.mx end, ["mean y"] = function(p) return p.my end,
  ["sd x"] = function(p, m) return sqrt(p.sxx * p.n / (p.n - m.div)) end, ["sd y"] = function(p, m) return sqrt(p.syy * p.n / (p.n - m.div)) end,
  covariance = function(p, m) return p.sxy * p.n / (p.n - m.div) end,
  correlation = function(p) return p.r or stop("die Korrelation ist nicht bestimmt (gleiche Werte)") end,
}
-- Kennzahl als Zahl; w auch "quantile 0.9", "z 12", "count 3", "share rot", "outliers", "mode"
local function compute(d, w, m)
  if measure[w] then
    if d.kind == "pairs" and w ~= "n" then stop(w .. ": bei Wertepaaren '" .. w .. " x' und '" .. w .. " y' oder correlation") end
    return measure[w](d, m)
  end
  if pairmeasure[w] then return pairmeasure[w](S.pair(twin(d, w).PX, d.PY), m) end
  if w == "spearman" then return S.spearman(twin(d, w).PX, d.PY) or stop("die Rangkorrelation ist nicht bestimmt") end
  if w == "determination" then return S.regression(twin(d, w).PX, d.PY, type(m.fit) == "string" and list(m.fit)[1] or "linear").r2 end
  if w == "slope" or w == "intercept" then
    local R = S.regression(twin(d, w).PX, d.PY, "linear")
    return R.c[w == "slope" and 2 or 1]
  end
  local k, a = w:match("^(%a+)%s+(.+)$")
  if k == "quantile" then
    local p = plain(a)
    if not p or p < 0 or p > 1 then stop("quantile braucht einen Anteil zwischen 0 und 1") end
    return G1(d):quantile(p, m.q)
  elseif k == "z" then return ((plain(a) or stop("z braucht eine Zahl")) - G1(d).mean) / sqrt(G1(d):variance(m.div))
  elseif k == "predict" then return S.regression(twin(d, w).PX, d.PY, type(m.fit) == "string" and list(m.fit)[1] or "linear").f(plain(a) or stop("predict braucht eine Zahl"))
  elseif k == "count" or k == "share" then
    local h = 0
    if d.kind == "text" then for _, c in ipairs(d.cats) do if c.t == strip(a) then h = c.h end end
    else
      local s, op, x = only(d), a:match("^([<>=]*)%s*(.+)$")
      x = plain(x) or stop(k .. ": '" .. a .. "' nicht lesbar")
      local t = ({ [""] = function(u) return abs(u - x) < 1e-9 end, ["="] = function(u) return abs(u - x) < 1e-9 end, ["<"] = function(u) return u < x end,
        [">"] = function(u) return u > x end, ["<="] = function(u) return u <= x end, [">="] = function(u) return u >= x end })[op] or stop(k .. ": '" .. a .. "' nicht lesbar")
      for i, u in ipairs(s.x) do if t(u) then h = h + s.h[i] end end
    end
    return k == "count" and h or h / d.n
  end
end
local fine = D.set("correlation;spearman;determination;slope;intercept;skewness;kurtosis;cv")
function X.measure(d, w, m)
  if w == "mode" then
    if d.kind == "text" then
      local top, Y = 0, {}
      for _, c in ipairs(d.cats) do top = max(top, c.h) end
      for _, c in ipairs(d.cats) do if c.h == top then Y[#Y + 1] = word(c.t) end end
      return table.concat(Y, sep(m)), false
    end
    local Y = only(d):modes()
    if #Y > 1 and #Y == #d.s.x then return "\\text{" .. (m.de and "keiner" or "none") .. "}", false end
    for i, x in ipairs(Y) do Y[i] = raw(x, m) end
    return table.concat(Y, sep(m)), false
  elseif w == "outliers" then
    local Y = only(d):outliers(m.whiskers and plain(m.whiskers) or 1.5, m.q)
    if #Y == 0 then return "\\text{" .. (m.de and "keine" or "none") .. "}", false end
    for i, x in ipairs(Y) do Y[i] = raw(x, m) end
    return table.concat(Y, sep(m)), false
  end
  local x = compute(d, w, m) or stop("Kennzahl '" .. w .. "' unbekannt")
  if w:match("^share") then return share(x, m), false end
  return nr(x, m, (fine[w] or w:match("^z ")) and 4 or nil)
end
titles = function(w, m)
  local de = m.de
  local s = m.div == 1 and "s" or "s"
  local t = { n = "n", sum = "\\sum x", min = de and "\\text{Min}" or "\\text{min}", max = de and "\\text{Max}" or "\\text{max}", range = "R", mean = "\\overline{x}", median = "\\tilde{x}", q1 = "Q_1", q3 = "Q_3",
    iqr = de and "Q_3-Q_1" or "\\text{IQR}", variance = s .. "^2", sd = s, deviation = "d", mad = "\\text{MAD}", cv = "s/\\overline{x}", mode = de and "\\text{Modus}" or "\\text{mode}",
    skewness = de and "\\text{Schiefe}" or "\\text{skewness}", kurtosis = de and "\\text{Exzess}" or "\\text{excess}", geometric = "\\overline{x}_g", harmonic = "\\overline{x}_h",
    ["mean x"] = "\\overline{x}", ["mean y"] = "\\overline{y}", ["sd x"] = "s_x", ["sd y"] = "s_y", covariance = "s_{xy}", correlation = "r", spearman = "r_s", determination = "R^2", slope = "m", intercept = "b",
    outliers = de and "\\text{Ausreißer}" or "\\text{outliers}" }
  return t[w]
end
local function answer(q, f)
  local ok, s = pcall(function()
    local E, m = read(q)
    if m.rest ~= "" then warn("unbekannte Option: " .. m.rest) end
    return f(one(E, "der Befehl"), m, trim(strip(q.expr or "")))
  end)
  if not ok then warn(tostring(s)) return q.raw and "0" or "\\text{??}" end
  return s
end
function X.value(q)
  return answer(q, function(d, m, w)
    if q.raw then return string.format("%.15g", compute(d, w, m) or stop("Kennzahl '" .. w .. "' hat keinen Zahlenwert")) end
    if w == "regression" then return equation(S.regression(twin(d, w).PX, d.PY, type(m.fit) == "string" and list(m.fit)[1] or "linear"), m) end
    return (X.measure(d, w, m))
  end)
end
local function neg(s) return s:match("^%-") and "(" .. s .. ")" or s end
local function dotted(Y, glue, n)          -- lange Summen abkuerzen
  if #Y <= n then return table.concat(Y, glue) end
  local t = {}
  for i = 1, n - 2 do t[i] = Y[i] end
  t[#t + 1] = "\\dots"
  t[#t + 1] = Y[#Y]
  return table.concat(t, glue)
end
local function rel(cut) return cut and "\\approx " or "=" end
function X.list(q)
  return answer(q, function(d, m)
    local Y, lim = {}, m.terms and plain(m.terms) or 60
    if d.kind == "pairs" then for i, x in ipairs(d.PX) do Y[i] = "(" .. raw(x, m) .. (m.de and ";" or ",") .. raw(d.PY[i], m) .. ")" end
    elseif d.X and not bool(m.sorted, false) then for i, x in ipairs(d.X) do Y[i] = type(x) == "number" and raw(x, m) or word(tostring(x)) end
    elseif d.kind == "numbers" and d.s.whole then for i, x in ipairs(d.s.x) do for _ = 1, d.s.h[i] do Y[#Y + 1] = raw(x, m) end end
    elseif d.kind == "text" and d.X then for i, x in ipairs(d.X) do Y[i] = tostring(x) end table.sort(Y) for i, x in ipairs(Y) do Y[i] = word(x) end
    else for i, c in ipairs(categories(d, m)) do Y[i] = c.t .. "\\colon " .. raw(c.h, m) end end
    if #Y > lim then local last = Y[#Y] while #Y > lim - 1 do Y[#Y] = nil end Y[#Y + 1] = "\\dots" Y[#Y + 1] = last end
    return table.concat(Y, m.de and ";\\allowbreak\\ " or ",\\allowbreak\\ ")
  end)
end
function X.formula(q)
  return answer(q, function(d, m, w)
    local terms = m.terms and plain(m.terms) or 8
    local symbol = titles(w, m)
    local function weights()               -- {Wert, Anzahl}; einzeln, wenn alle verschieden sind
      local W, single = {}, true
      if d.kind == "classes" then for i, c in ipairs(d.classes) do W[i] = { (c.lo + c.hi) / 2, c.h } end return W, false end
      local s = only(d)
      if d.X and #d.X <= terms then for i, x in ipairs(d.X) do W[i] = { x, 1 } end return W, true end
      for i, x in ipairs(s.x) do W[i] = { x, s.h[i] } if s.h[i] ~= 1 then single = false end end
      return W, single
    end
    if w == "mean" then
      local W, single = weights()
      local Y = {}
      for i, e in ipairs(W) do Y[i] = single and neg(raw(e[1], m)) or raw(e[2], m) .. "\\cdot " .. neg(raw(e[1], m)) end
      if Y[1] and single then Y[1] = Y[1]:gsub("^%((.*)%)$", "%1") end
      local v, cut = nr(compute(d, w, m), m)
      return symbol .. "=\\frac{" .. dotted(Y, "+", terms) .. "}{" .. raw(d.n, m) .. "}" .. rel(cut) .. v
    elseif w == "variance" or w == "sd" then
      local W, single = weights()
      local mu, cut0 = nr(G1(d).mean, m)
      local Y = {}
      for i, e in ipairs(W) do Y[i] = (single and "" or raw(e[2], m) .. "\\cdot ") .. "(" .. raw(e[1], m) .. "-" .. neg(mu) .. ")^2" end
      local f = "\\frac{" .. dotted(Y, "+", max(3, ceil(terms / 2))) .. "}{" .. raw(d.n, m) .. (m.div == 1 and "-1" or "") .. "}"
      local v, cut = nr(compute(d, "variance", m), m)
      if w == "variance" then return symbol .. rel(cut0) .. f .. rel(cut) .. v end
      local u, cut1 = nr(compute(d, "sd", m), m)
      return symbol .. rel(cut0) .. "\\sqrt{" .. f .. "}" .. rel(cut1) .. u
    elseif w == "median" or w == "q1" or w == "q3" then
      local s = only(d)
      if not s.whole then stop("die Rechnung braucht ganze Anzahlen") end
      if w ~= "median" and m.q ~= "rank" then stop("die Rechnung fuer Quartile gibt es fuer quartiles=rank") end
      local p = ({ q1 = 0.25, median = 0.5, q3 = 0.75 })[w]
      local t = d.n * p
      local v, cut = nr(s:quantile(p), m)
      if t == floor(t) then
        return symbol .. "=\\frac{x_{(" .. fmt(t, 0) .. ")}+x_{(" .. fmt(t + 1, 0) .. ")}}{2}=\\frac{" .. raw(s:rank(t), m) .. "+" .. neg(raw(s:rank(t + 1), m)) .. "}{2}" .. rel(cut) .. v
      end
      return symbol .. "=x_{(" .. fmt(ceil(t), 0) .. ")}" .. rel(cut) .. v
    elseif w == "range" then
      local s = only(d)
      return symbol .. "=" .. raw(s.max, m) .. "-" .. neg(raw(s.min, m)) .. "=" .. raw(s.max - s.min, m)
    elseif w == "iqr" then
      local v, cut = nr(compute(d, w, m), m)
      return (m.de and "" or "\\text{IQR}=") .. "Q_3-Q_1=" .. N(quart(d, m, 3), m) .. "-" .. neg(N(quart(d, m, 1), m)) .. rel(cut) .. v
    elseif w == "correlation" then
      local p = S.pair(twin(d, w).PX, d.PY)
      local v, cut = nr(compute(d, w, m), m, 4)
      return "r=\\frac{s_{xy}}{s_x\\cdot s_y}\\approx \\frac{" .. N(p.sxy, m, 4) .. "}{" .. N(sqrt(p.sxx), m, 4) .. "\\cdot " .. N(sqrt(p.syy), m, 4) .. "}" .. rel(cut) .. v
    elseif w == "slope" then
      local p = S.pair(twin(d, w).PX, d.PY)
      local v, cut = nr(compute(d, w, m), m, 4)
      return "m=\\frac{s_{xy}}{s_x^2}\\approx \\frac{" .. N(p.sxy, m, 4) .. "}{" .. N(p.sxx, m, 4) .. "}" .. rel(cut) .. v
    elseif w == "intercept" then
      local p = S.pair(twin(d, w).PX, d.PY)
      local v, cut = nr(compute(d, w, m), m, 4)
      return "b=\\overline{y}-m\\cdot\\overline{x}\\approx " .. N(p.my, m, 4) .. "-" .. neg(N(p.sxy / p.sxx, m, 4)) .. "\\cdot " .. neg(N(p.mx, m, 4)) .. rel(cut) .. v
    elseif w == "regression" then
      return "y=" .. equation(S.regression(twin(d, w).PX, d.PY, type(m.fit) == "string" and list(m.fit)[1] or "linear"), m)
    end
    local z = w:match("^z%s+(.+)$")
    if z then
      local v, cut = nr(compute(d, w, m), m, 4)
      return "z=\\frac{x-\\overline{x}}{s}\\approx \\frac{" .. raw(plain(z), m) .. "-" .. neg(N(G1(d).mean, m)) .. "}{" .. N(compute(d, "sd", m), m) .. "}" .. rel(cut) .. v
    end
    if not symbol then stop("\\stochDataFormula: '" .. w .. "' unbekannt") end
    local v, cut = X.measure(d, w, m)
    return symbol .. rel(cut) .. v
  end)
end

------------------------------------------------------------------------
X.tools = { read = read, nr = nr, N = N, raw = raw, word = word, outside = outside, title = title, sep = sep, sample = sample,
  classes = classes, plain = plain, one = one, neg = neg, dotted = dotted, rel = rel }
local free = { frequency = true, summary = true, stemleaf = true, pie = true }
function X.run(q)
  D.movable(q, warn)
  local o = D.output("stoch")
  local ok, why = pcall(function()
    local E, m = read(q)
    o.name = type(m.name) == "string" and m.name or "stoch"
    if free[q.cmd] then o:emit("\\begin{scope}[" .. m.rest .. "]") end
    X["draw_" .. q.cmd](E, m, o)
    if free[q.cmd] then o:emit("\\end{scope}") end
  end)
  if not ok then
    warn(tostring(why))
    o = D.output("stoch")
    o:emit("\\node[red] at (0,0) {??};")
  end
  o:write(q)
end
return X
