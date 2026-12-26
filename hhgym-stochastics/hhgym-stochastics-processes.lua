-- hhgym-stochastics-processes.lua -- Bibliothek processes: Markow-Ketten
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Rechnung in hhgym-base-markov.lua. q wie in hhgym-stochastics.lua, dazu
--   chains = { {name=, text=}, ... }   mit \stochChain angegebene Ketten
--   chain                              Name der zuletzt angegebenen
-- Kette c: c.C (hhgym-base-markov), c.S Namen der Zustaende, c.I Nummern, c.v Startverteilung (oder nil)
local X = {}
local M = require("hhgym-stochastics")
local L = require("hhgym-stochastics-distributions")
local F = require("hhgym-stochastics-inference")
local K = require("hhgym-base")
local P = require("hhgym-base-probability")
local Q = require("hhgym-base-rational")
local Mk = require("hhgym-base-markov")
local D = require("hhgym-base-draw")
local N = require("hhgym-base-num")
local G = require("hhgym-base-plot")
local U, T = L.tools, F.tools
local warn, hue = M.warn, M.hue
local max, min, abs, floor, ceil = math.max, math.min, math.abs, math.floor, math.ceil
local strip, trim, list, bool, fmt, num, val = K.stripbraces, K.trim, P.list, K.bool, K.fmt, G.num, Q.value
local axis, ticks, plotter, color, percent = T.axis, T.ticks, T.plotter, T.color, T.percent
local function stop(s) error(s, 0) end

------------------------------------------------------------------------
-- 1. Kette lesen
------------------------------------------------------------------------
local chainkeys = D.set("states;matrix;convention;start;walk;p;ends")
local known = D.set("chain;format;digits;colors;legend;labels;name;layout;at;distance;highlight;path;distribution;classes;weights;loops;"
  .. "probabilities;gaps;seed;power;order;steps;style;limit;runs;symbol;vector;cell width;cell height;head width;orientation;numbers;radius;bend;angle")
local function rational(s, what)
  local v, kind = Q.parse(s)
  if not v then stop(what .. ": '" .. tostring(s) .. "' ist keine Wahrscheinlichkeit") end
  return v, kind
end
local function natural(v, what, default, hi)
  if v == nil or v == true then return default end
  local n = tonumber((trim(strip(tostring(v)))))
  if not n or n < 0 or n ~= floor(n) or n > (hi or 1e6) then stop(what .. "=" .. tostring(v) .. " braucht eine ganze Zahl von 0 bis " .. fmt(hi or 1e6, 0)) end
  return floor(n)
end
local function key(s) return trim(strip(s)):gsub("%s+", " ") .. "" end
local function vector(c, s)            -- Startverteilung: A | {A=1/2,B=1/2} | {0.2,0.8}
  s = strip(s)
  local v, n = {}, c.C.n
  for i = 1, n do v[i] = Q.new(0) end
  if c.I[key(s)] then v[c.I[key(s)]] = Q.new(1) return v end
  local o = K.parse(s).order
  local sum = Q.new(0)
  if o[1] and o[1].v then
    for _, it in ipairs(o) do
      local i = c.I[key(it.k)] or stop("start: Zustand '" .. it.k .. "' gibt es nicht")
      v[i] = rational(it.v or "", "start")
      sum = sum + v[i]
    end
  else
    if #o ~= n then stop("start: '" .. s .. "' ist kein Zustand und keine Verteilung auf " .. n .. " Zustaende") end
    for i, it in ipairs(o) do v[i] = rational(it.k, "start") sum = sum + v[i] end
  end
  if Q.cmp(sum, 1) ~= 0 and abs(val(sum) - 1) > 1e-9 then stop("start: die Summe ist " .. fmt(val(sum), 6) .. " statt 1") end
  return v
end
local function build(name, text, de)
  local c = { name = name, S = {}, I = {}, styles = {} }
  local map, edges = {}, {}
  local function state(s)
    s = key(s)
    if s == "" then stop("leerer Name eines Zustands") end
    if not c.I[s] then c.S[#c.S + 1] = s c.I[s] = #c.S end
    return c.I[s]
  end
  local function prob(s)
    local v, kind = rational(s, "Uebergang")
    if val(v) < 0 or val(v) > 1 then stop("Uebergang: " .. s .. " liegt nicht zwischen 0 und 1") end
    if kind ~= "integer" then c.styles[kind] = true end
    return v
  end
  local order = K.parse(text).order
  for _, it in ipairs(order) do
    if chainkeys[it.k] then map[it.k] = it.v or "true" end
  end
  if map.states then for _, s in ipairs(list(map.states)) do state(s) end end
  if map.walk then
    local a, b = strip(map.walk):match("^%s*(%-?%d+)%s*%.%.%s*(%-?%d+)%s*$")
    a, b = math.tointeger(tonumber(a)), math.tointeger(tonumber(b))
    if not a or b - a < 2 or b - a > 60 then stop("walk braucht einen Bereich wie 0..5") end
    local p = map.p and prob(map.p) or Q.new(1, 2)
    if not map.p then c.styles.fraction = true end
    local ends = map.ends or "absorbing"
    if ends ~= "absorbing" and ends ~= "reflecting" then stop("ends ist absorbing oder reflecting") end
    for i = a, b do state(tostring(i)) end
    for i = 1, b - a + 1 do
      if i > 1 and i <= b - a then edges[#edges + 1] = { i, i + 1, p } edges[#edges + 1] = { i, i - 1, 1 - p }
      elseif ends == "reflecting" then edges[#edges + 1] = { i, i == 1 and 2 or i - 1, Q.new(1) } end
    end
    c.walk = true
  end
  for _, it in ipairs(order) do
    if not chainkeys[it.k] then
      local a, b = it.k:match("^(.-)%s*%->%s*(.+)$")
      if a and it.v then
        local i, j = state(a), state(b)
        edges[#edges + 1] = { i, j, prob(it.v) }
      elseif not a and it.v and it.v:find("=") then
        local i = state(it.k)
        for _, e in ipairs(K.parse(it.v).order) do
          if not e.v then stop("'" .. it.raw .. "': Angaben wie A={B=0.3,C=0.7}") end
          edges[#edges + 1] = { i, state(e.k), prob(e.v) }
        end
      else stop("'" .. it.raw .. "' nicht lesbar; Angaben wie A->B=0.3 oder A={B=0.3,C=0.7}") end
    end
  end
  c.columns = ({ columns = true, rows = false })[map.convention or (de and "columns" or "rows")]
  if c.columns == nil then stop("convention ist columns oder rows") end
  local H, sum, loop = {}, {}, {}
  if map.matrix then
    local R = list(map.matrix)
    local n = #R
    if #c.S == 0 then for i = 1, n do state(n <= 26 and string.char(64 + i) or tostring(i)) end end
    if #c.S ~= n then stop("matrix hat " .. n .. " Zeilen, es gibt " .. #c.S .. " Zustaende") end
    -- ohne convention= entscheiden die Summen, wie die Matrix gemeint ist
    local columns = c.columns
    if not map.convention then
      local row, col, su = true, true, {}
      for _, r in ipairs(R) do
        local t = 0
        for j, x in ipairs(list(strip(r))) do local v = Q.parse(x) v = v and val(v) or 0 t = t + v su[j] = (su[j] or 0) + v end
        if abs(t - 1) > 1e-9 then row = false end
      end
      for _, t in pairs(su) do if abs(t - 1) > 1e-9 then col = false end end
      if row ~= col then columns = col end
    end
    c.input = columns
    for i, r in ipairs(R) do
      local e = list(strip(r))
      if #e ~= n then stop("matrix: Zeile " .. i .. " hat " .. #e .. " statt " .. n .. " Eintraege") end
      for j, x in ipairs(e) do
        local v = prob(x)
        if columns then edges[#edges + 1] = { j, i, v } else edges[#edges + 1] = { i, j, v } end
      end
    end
  end
  local n = #c.S
  if n == 0 then stop("keine Zustaende angegeben") end
  if n > 80 then stop("hoechstens 80 Zustaende") end
  for i = 1, n do H[i], sum[i] = {}, Q.new(0) for j = 1, n do H[i][j] = Q.new(0) end end
  for _, e in ipairs(edges) do
    H[e[1]][e[2]] = H[e[1]][e[2]] + e[3]
    sum[e[1]] = sum[e[1]] + e[3]
    if e[1] == e[2] then loop[e[1]] = true end
  end
  for i = 1, n do
    -- Rest auf 1: der Zustand bleibt
    if not map.matrix and not loop[i] and Q.cmp(sum[i], 1) < 0 then H[i][i] = 1 - sum[i] end
  end
  local C, bad, what = Mk.new(H)
  if not C then
    stop(what == "range" and "eine Wahrscheinlichkeit liegt nicht zwischen 0 und 1"
      or (map.matrix and (c.input and "die Spalte" or "die Zeile") or "alles") .. " von '" .. c.S[bad] .. "' aus hat die Summe " .. fmt(what, 6) .. " statt 1"
        .. (map.matrix and " (convention=rows: Zeilen, convention=columns: Spalten)" or ""))
  end
  c.C = C
  if map.start then c.v = vector(c, map.start) end
  return c
end
local function read(q)
  for _, k in ipairs { "opts", "expr" } do q[k] = M.clean(q[k]) end
  local m, set, rest = {}, {}, {}
  local own, start, conv
  for _, it in ipairs(K.parse(q.opts or "").order) do
    if chainkeys[it.k] then
      if it.k == "start" then start = it.v elseif it.k == "convention" then conv = it.v
      else own = true end
      set[#set + 1] = it.raw
    elseif known[it.k] then m[it.k] = it.v == nil and true or it.v
    elseif it.k:find("%->") and it.v then own = true set[#set + 1] = it.raw
    else rest[#rest + 1] = it.raw end
  end
  m.rest = table.concat(rest, ",")
  m.de = q.language ~= "en"
  local text = table.concat(set, ",")
  if not own then
    local want = type(m.chain) == "string" and trim(strip(m.chain)) or q.chain
    local hit
    for _, x in ipairs(q.chains or {}) do if x.name == want then hit = x end end
    if not hit then stop(want and want ~= "" and "Kette '" .. want .. "' ist nicht angegeben (\\stochChain)" or "keine Kette: \\stochChain oder A->B=.. angeben") end
    text = M.clean(hit.text)
  end
  local c = build(m.chain, text, m.de)
  if not own then
    if start then c.v = vector(c, start) end
    if conv then
      if conv ~= "rows" and conv ~= "columns" then stop("convention ist columns oder rows") end
      c.columns = conv == "columns"
    end
  end
  m.format = m.format or q.format or "auto"
  if m.format == "auto" then m.format = c.styles.fraction and "fraction" or c.styles.percent and "percent" or "decimal" end
  m.digits = math.tointeger(tonumber(m.digits or q.digits))
  m.solutions = q.solutions
  m.fills = {}
  for i, s in ipairs(list(type(m.colors) == "string" and m.colors or nil)) do m.fills[i] = strip(s) end
  m.names = {}
  for _, it in ipairs(K.parse(type(m.labels) == "string" and m.labels or "").order) do if it.v then m.names[key(it.k)] = it.v end end
  m.symbol = m.symbol or m.de and "M" or "P"
  m.vector = m.vector or "v"
  return c, m
end
local function start(c)
  return c.v or stop("die Startverteilung fehlt (start=" .. c.S[1] .. " oder start={" .. c.S[1] .. "=1/2,..})")
end
local function find(c, s)
  s = key(s)
  return c.I[s] or stop("Zustand '" .. s .. "' gibt es nicht (vorhanden: " .. table.concat(c.S, ", ") .. ")")
end

------------------------------------------------------------------------
-- 2. Zahlen, Namen, Matrizen setzen
------------------------------------------------------------------------
local number = M.number
local function word(c, i, m)            -- Zustand im Mathematikmodus
  local s = m.names[c.S[i]] or c.S[i]
  if s:find("%$") then return (s:gsub("%$", "")) end
  if s:find("\\") or not s:find("[%a\128-\255][%a\128-\255]") then return s end
  return "\\text{" .. s:gsub("([%%&#_])", "\\%1") .. "}"
end
local function count(x, m)              -- Schrittzahlen: Bruch oder Dezimalzahl, nie Prozent
  if not x then return "\\infty", false end
  if m.format == "fraction" then return number(x, m) end
  return M.decimal(val(x), m.digits or 2, m.de)
end
local function rel(cut) return cut and "\\approx " or "=" end
local function matrix(T1, c, m)         -- T1[i][j] von i nach j, in der Schreibweise der Kette
  local n, R, cut = #T1, {}, false
  for a = 1, n do
    local r = {}
    for b = 1, n do
      local s, k = number(c.columns and T1[b][a] or T1[a][b], m)
      r[b] = s cut = cut or k
    end
    R[a] = table.concat(r, "&")
  end
  return "\\begin{pmatrix}" .. table.concat(R, "\\\\") .. "\\end{pmatrix}", cut
end
local function vec(v, c, m)
  local r, cut = {}, false
  for i, x in ipairs(v) do local s, k = number(x, m) r[i] = s cut = cut or k end
  return "\\begin{pmatrix}" .. table.concat(r, c.columns and "\\\\" or "&") .. "\\end{pmatrix}", cut
end
local function sequence(c, m)           -- Reihenfolge der Zustaende: order={..} | canonical
  local O = {}
  if m.order == "canonical" then
    local H = c.C:closed()
    for i = 1, c.C.n do if not H[i] then O[#O + 1] = i end end
    for i = 1, c.C.n do if H[i] then O[#O + 1] = i end end
  elseif type(m.order) == "string" then
    local seen = {}
    for _, s in ipairs(list(m.order)) do local i = find(c, s) if seen[i] then stop("order: '" .. s .. "' doppelt") end seen[i] = true O[#O + 1] = i end
    if #O ~= c.C.n then stop("order muss alle Zustaende nennen") end
  else for i = 1, c.C.n do O[i] = i end end
  return O
end
local function reorder(P1, O)
  local R = {}
  for a, i in ipairs(O) do R[a] = {} for b, j in ipairs(O) do R[a][b] = P1[i][j] end end
  return R
end

------------------------------------------------------------------------
-- 3. Uebergangsgraph
------------------------------------------------------------------------
function X.draw_graph(c, m, o)
  local C, n = c.C, c.C.n
  if n > 30 then stop("\\stochChainGraph zeichnet hoechstens 30 Zustaende") end
  local pos = {}
  local text, r = {}, m.radius and tonumber(m.radius) or 0.42
  local dist
  if m.distribution then dist = m.distribution == "limit" and (C:limit(start(c)) or stop("es gibt keine Grenzverteilung")) or m.distribution == "stationary" and C:stationary()[1] or C:after(start(c), natural(m.distribution, "distribution", 0)) end
  for i = 1, n do
    text[i] = "$" .. word(c, i, m) .. "$"
    local w = M.width(word(c, i, m))
    if dist then
      local s = number(dist[i], m)
      text[i] = text[i] .. "\\\\[-1pt]{\\scriptsize$" .. s .. "$}"
      w = max(w, 0.8 * M.width(s)) + 0.12
    end
    if not m.radius then r = max(r, w / 2 + 0.14) end
  end
  -- Lage
  local banded = true
  for i = 1, n do for j = 1, n do if abs(i - j) > 1 and val(C.T[i][j]) > 0 then banded = false end end end
  local layout = m.layout or (n <= 2 or banded and (n > 3 or c.walk)) and "line" or "circle"
  local d = tonumber(m.distance) or 2 * r + (layout == "line" and 1.35 or n >= 4 and 2.5 or 1.9)
  if layout == "line" then for i = 1, n do pos[i] = { (i - 1) * d, 0 } end
  elseif layout == "circle" then
    local R = n == 1 and 0 or d / 2 / math.sin(math.pi / n)
    local a0 = tonumber(m.angle) or n == 4 and 135 or 90
    for i = 1, n do local a = math.rad(a0 - 360 * (i - 1) / n) pos[i] = { R * math.cos(a), R * math.sin(a) } end
  else stop("layout=" .. layout .. " unbekannt (circle, line)") end
  if type(m.at) == "string" then
    for _, it in ipairs(K.parse(m.at).order) do
      local x, y = strip(it.v or ""):gsub("[%(%)]", ""):match("^(.-),(.-)$")
      x, y = x and K.eval(x), y and K.eval(y)
      if not x or not y then stop("at braucht Eintraege wie A={0,2}") end
      pos[find(c, it.k)] = { x, y }
    end
    layout = "free"
  end
  local cx, cy = 0, 0
  for i = 1, n do cx, cy = cx + pos[i][1] / n, cy + pos[i][2] / n end
  -- Hervorhebungen
  local mark, onpath = {}, {}
  for _, s in ipairs(list(type(m.highlight) == "string" and m.highlight or nil)) do mark[find(c, s)] = true end
  if type(m.path) == "string" then
    local last
    for _, s in ipairs(list(m.path)) do
      local i = find(c, s)
      if last then
        if val(C.T[last][i]) == 0 then stop("path: von '" .. c.S[last] .. "' nach '" .. c.S[i] .. "' gibt es keinen Pfeil") end
        onpath[last * 1000 + i] = true
      end
      mark[i], last = true, i
    end
  end
  for i = 1, n do
    local st = { "stoch state", "minimum size=" .. fmt(2 * r, 3) .. "cm" }
    if val(C.T[i][i]) == 1 then st[#st + 1] = "stoch absorbing state" end
    if bool(m.classes, false) then st[#st + 1] = "fill=" .. color(m, C.class[i]) .. "!30"
    elseif dist then st[#st + 1] = "fill=" .. color(m, 1) .. "!" .. fmt(min(70, 75 * val(dist[i])), 1)
    elseif #m.fills > 0 then st[#st + 1] = "fill=" .. m.fills[(i - 1) % #m.fills + 1] end
    if mark[i] then st[#st + 1] = "stoch marked state" end
    o:node(table.concat(st, ", ") .. ", name=" .. o.name .. "-" .. i, pos[i], text[i])
  end
  local gap = M.gapper(m)
  local E = {}
  for i = 1, n do for j = 1, n do
    if val(C.T[i][j]) > 0 and not (i == j and (not bool(m.loops, true) or val(C.T[i][i]) == 1 and m.loops ~= "all")) then
      E[#E + 1] = { i, j, gap.slot((number(C.T[i][j], m))) }
    end
  end end
  gap.choose()
  local free = tonumber(m.bend) or 18
  for _, e in ipairs(E) do
    local i, j, t = e[1], e[2], bool(m.probabilities, true) and "$" .. e[3]() .. "$" or nil
    local st = "stoch transition" .. (onpath[i * 1000 + j] and ", stoch marked transition" or "")
    if bool(m.weights, false) then st = st .. ", line width=" .. fmt(0.4 + 2.2 * val(C.T[i][j]), 2) .. "pt" end
    local a, b = "(" .. o.name .. "-" .. i .. ")", "(" .. o.name .. "-" .. j .. ")"
    if i == j then
      local dx, dy = pos[i][1] - cx, pos[i][2] - cy
      local w = 90
      if layout ~= "line" and (abs(dx) > 1e-6 or abs(dy) > 1e-6) then w = math.deg(math.atan(dy, dx))
      elseif n == 2 then w = i == 1 and 180 or 0 end
      w = floor(w + 0.5)
      o:emit("\\draw[" .. st .. "] " .. a .. " to[out=" .. w + 25 .. ", in=" .. w - 25 .. ", loop, min distance=" .. fmt(0.55 + 0.9 * r, 2) .. "cm]"
        .. (t and " node[stoch loop label, anchor=" .. (w + 180) % 360 .. "] {" .. t .. "}" or "") .. " " .. a .. ";")
      o:co { pos[i][1] + (r + 0.9) * math.cos(math.rad(w)), pos[i][2] + (r + 0.9) * math.sin(math.rad(w)) }
    else
      local both = val(C.T[j][i]) > 0
      local far = layout == "line" and abs(i - j) > 1
      local bow = far and 32 or both and free or 0
      local cross = layout == "circle" and n >= 4 and abs(i - j) ~= 1 and abs(i - j) ~= n - 1
      o:emit("\\draw[" .. st .. "] " .. a .. " to[bend left=" .. bow .. "]" .. (t and " node[stoch transition label" .. (cross and ", pos=0.3" or "") .. "] {" .. t .. "}" or "") .. " " .. b .. ";")
    end
  end
end

------------------------------------------------------------------------
-- 4. Tabellen
------------------------------------------------------------------------
function X.draw_table(c, m, o)
  local O = sequence(c, m)
  local Z = reorder(c.C:power(natural(m.power, "power", 1)), O)
  local mark = {}
  for _, s in ipairs(list(type(m.highlight) == "string" and m.highlight or nil)) do mark[find(c, s)] = true end
  local a, b = m.de and "nach" or "to", m.de and "von" or "from"
  if not c.columns then a, b = b, a end
  local gap = M.gapper(m)
  local R, marks = { { "\\text{" .. a .. "}\\,\\backslash\\,\\text{" .. b .. "}" } }, {}
  local slot = {}
  for k, i in ipairs(O) do
    R[1][k + 1], slot[k] = word(c, i, m), {}
    for l = 1, #O do slot[k][l] = gap.slot((number(c.columns and Z[l][k] or Z[k][l], m))) end
  end
  gap.choose()
  for k, i in ipairs(O) do
    R[k + 1], marks[k + 1] = { word(c, i, m) }, {}
    for l, j in ipairs(O) do
      R[k + 1][l + 1] = slot[k][l]()
      if mark[c.columns and j or i] then marks[k + 1][l + 1] = color(m, 1) .. "!20" end
    end
  end
  U.gridtable(R, m, o, { marks = marks })
end

local function moments(c, m, default)   -- steps=10 -> 0..10, steps={0,1,5}
  local s = m.steps
  local Y = {}
  if type(s) == "string" and strip(s):find("[,%.]") then
    for _, e in ipairs(list(s)) do
      local a, b = e:match("^%s*(%d+)%s*%.%.%s*(%d+)%s*$")
      if a then for i = tonumber(a), min(tonumber(b), tonumber(a) + 200) do Y[#Y + 1] = floor(i) end
      else Y[#Y + 1] = natural(e, "steps", 0) end
    end
  else for i = 0, natural(s, "steps", default, 200) do Y[#Y + 1] = i end end
  return Y
end
function X.draw_steps(c, m, o)
  local v = start(c)
  local R = { { "n" } }
  for i = 1, c.C.n do R[1][i + 1] = "P(X_n=" .. word(c, i, m) .. ")" end
  local gap = M.gapper(m)
  local Y, S = moments(c, m, 5), {}
  for k, n in ipairs(Y) do
    local w = c.C:after(v, n)
    S[k] = { h = tostring(n) }
    for i = 1, c.C.n do S[k][i] = gap.slot((number(w[i], m)), n == 0) end
  end
  if bool(m.limit, false) then
    local w = c.C:limit(v)
    if not w then warn("es gibt keine Grenzverteilung (periodische Kette)")
    else S[#S + 1] = { h = "\\infty" } for i = 1, c.C.n do S[#S][i] = gap.slot((number(w[i], m))) end end
  end
  gap.choose()
  for k, r in ipairs(S) do R[k + 1] = { r.h } for i = 1, c.C.n do R[k + 1][i + 1] = r[i]() end end
  if m.orientation == "horizontal" then
    local Z = {}
    for j = 1, #R[1] do Z[j] = {} for i = 1, #R do Z[j][i] = R[i][j] end end
    R = Z
  end
  U.gridtable(R, m, o, {})
end

------------------------------------------------------------------------
-- 5. Diagramme
------------------------------------------------------------------------
local function outside(c, i, m) return "$" .. word(c, i, m) .. "$" end
function X.draw_plot(c, m, o)
  local v, n = start(c), natural(m.steps, "steps", 10, 1000)
  if n < 1 then stop("steps muss mindestens 1 sein") end
  local style = m.style or "lines"
  if style ~= "lines" and style ~= "bars" then stop("style=" .. style .. " unbekannt (lines, bars)") end
  local A, add = plotter(m)
  local W = { [0] = v }
  for k = 1, n do W[k] = c.C:step(W[k - 1]) end
  local top = 0
  if style == "bars" then
    if n > 100 then stop("style=bars zeichnet hoechstens 100 Schritte") end
    top = 1
    for i = 1, c.C.n do
      for k = 0, n do
        local y = 0
        for j = 1, i - 1 do y = y + val(W[k][j]) end
        local h = val(W[k][i])
        if h > 1e-9 then A[#A + 1] = "\\path[stoch bar, fill=" .. color(m, i) .. "] (axis cs:" .. num(k - 0.4) .. "," .. num(y) .. ") rectangle (axis cs:" .. num(k + 0.4) .. "," .. num(y + h) .. ");" end
      end
      add("stoch bar, area legend, fill=" .. color(m, i), "coordinates {(0,-1)}", outside(c, i, m))
    end
  else
    local lim = bool(m.limit, false) and (c.C:limit(v) or warn("es gibt keine Grenzverteilung (periodische Kette)"))
    for i = 1, c.C.n do
      local Y = {}
      for k = 0, n do Y[k + 1] = { k, val(W[k][i]) } top = max(top, Y[k + 1][2]) end
      if type(lim) == "table" then A[#A + 1] = "\\draw[stoch level line, " .. color(m, i) .. "] (axis cs:0," .. num(val(lim[i])) .. ") -- (axis cs:" .. num(1.02 * n) .. "," .. num(val(lim[i])) .. ");" end
      add("stoch chain line, " .. (n <= 40 and "mark=*, " or "") .. color(m, i), "coordinates {" .. U.coords(Y) .. "}", outside(c, i, m))
    end
  end
  local opt = { "stoch axis", style == "bars" and "xmin=-0.7, xmax=" .. num(n + 0.9) or "xmin=0, xmax=" .. num(1.05 * n), "ymin=0", "ymax=" .. num(1.07 * top) }
  ticks(opt, m, "x", 0, n, min(10, n)) ticks(opt, m, "y", 0, top, 5, percent(m))
  opt[#opt + 1] = "xlabel={$n$}, ylabel={$P(X_n=\\cdot)$}"
  axis(o, opt, A, m)
end
local function simulate(c, n, rng, i)
  local W, T1 = { i }, c.C.T
  for k = 1, n do
    local u, s, j = rng.uniform(), 0, nil
    for l = 1, c.C.n do
      local p = val(T1[i][l])
      if p > 0 then s, j = s + p, l if u < s then break end end
    end
    i = j
    W[k + 1] = i
  end
  return W
end
local function first(c, rng)
  local v = start(c)
  local u, s, j = rng.uniform(), 0, nil
  for l = 1, c.C.n do if val(v[l]) > 0 then s, j = s + val(v[l]), l if u < s then break end end end
  return j
end
function X.draw_run(c, m, o)
  local n, runs = natural(m.steps, "steps", 30, 2000), natural(m.runs, "runs", 1, 12)
  if n < 1 or runs < 1 then stop("steps und runs muessen mindestens 1 sein") end
  local rng = N.rng(m.seed or 1)
  local A, add = plotter(m)
  for r = 1, runs do
    local W, Y = simulate(c, n, rng, first(c, rng)), {}
    local shift = (r - (runs + 1) / 2) * min(0.12, 0.5 / runs)
    for k, i in ipairs(W) do Y[k] = { k - 1, i + shift } end
    add("stoch chain run, " .. (n <= 60 and "mark=*, " or "") .. color(m, r), "coordinates {" .. U.coords(Y) .. "}")
  end
  local yt, yl = {}, {}
  for i = 1, c.C.n do yt[i], yl[i] = tostring(i), "{" .. outside(c, i, m) .. "}" end
  local opt = { "stoch axis", "xmin=0", "xmax=" .. num(1.04 * n), "ymin=0.5", "ymax=" .. num(c.C.n + 0.6), "height=" .. fmt(min(9, 2 + 0.75 * c.C.n), 2) .. "cm",
    "ytick={" .. table.concat(yt, ",") .. "}, yticklabels={" .. table.concat(yl, ",") .. "}" }
  ticks(opt, m, "x", 0, n, min(10, n))
  opt[#opt + 1] = "xlabel={$n$}, ylabel={$X_n$}"
  axis(o, opt, A, m)
end

-- Baum der ersten Schritte: Angabe fuer den Rechenkern
local function treespec(c, m)
  local n = natural(m.steps, "steps", 2, 8)
  if n < 1 then stop("steps muss mindestens 1 sein") end
  local leaves = 0
  local function prob(p)
    if Q.exact(p) and m.format == "fraction" then return p.n .. "/" .. p.d end
    return string.format("%.15g", val(p))
  end
  local function branches(row, k)
    local t = {}
    for j = 1, c.C.n do
      if val(row[j]) > 0 then
        if k == n then leaves = leaves + 1 if leaves > 128 then stop("der Baum haette mehr als 128 Pfade; steps verkleinern") end end
        t[#t + 1] = c.S[j] .. ":" .. prob(row[j]) .. (k < n and "[" .. branches(c.C.T[j], k + 1) .. "]" or "")
      end
    end
    return table.concat(t, ",")
  end
  local v, only = start(c), nil
  for i = 1, c.C.n do if Q.cmp(v[i], 1) == 0 then only = i end end
  if only then return branches(c.C.T[only], 1), only end
  return branches(v, 0)
end

------------------------------------------------------------------------
-- 6. Werte und Rechnungen im Text
------------------------------------------------------------------------
-- "P(X_1=A, X_3=B | X_0=C)" -> {{zeit, zustand}, ..}, Bedingungen; sonst nil
local function event(c, s)
  local body = s:match("^P%s*%((.*)%)$")
  if not body then return nil end
  body = body:gsub("\\mid%s*", "|"):gsub("\\cap%s*", ","):gsub("\\given%s*", "|")
  local function conditions(t)
    local E = {}
    for _, e in ipairs(K.splittop(t)) do
      local n, z = e:match("^%s*X_?%s*{?%s*(%d+)%s*}?%s*=%s*(.-)%s*$")
      if not n then stop("'" .. trim(e) .. "' nicht lesbar; Ereignisse wie P(X_3=A) oder P(X_3=A|X_1=B)") end
      E[#E + 1] = { floor(tonumber(n)), find(c, z) }
    end
    table.sort(E, function(a, b) return a[1] < b[1] end)
    return E
  end
  local a, b = body:match("^(.-)|(.*)$")
  return conditions(a or body), b and conditions(b) or {}
end
local function single(v) for i, x in ipairs(v) do if Q.cmp(x, 1) == 0 then return i end end end
local function joint(c, E)              -- gemeinsame Wahrscheinlichkeit; Zeiten aufsteigend
  if #E == 0 then return Q.new(1) end
  local v, t, p
  if c.v then v, t, p = c.v, 0, Q.new(1) end
  for k, e in ipairs(E) do
    if not v then
      -- ohne Start: nur unter der ersten Bedingung bestimmt
      p = Q.new(1)
    else p = p * c.C:after(v, e[1] - t)[e[2]] end
    v, t = {}, e[1]
    for i = 1, c.C.n do v[i] = Q.new(i == e[2] and 1 or 0) end
  end
  return p
end
local function probability(c, E, B)
  if not c.v and (#B == 0 or B[1][1] > E[1][1]) then start(c) end
  local all = {}
  for _, e in ipairs(E) do all[#all + 1] = e end
  for _, e in ipairs(B) do all[#all + 1] = e end
  table.sort(all, function(a, b) return a[1] < b[1] end)
  for i = 2, #all do
    if all[i][1] == all[i - 1][1] and all[i][2] ~= all[i - 1][2] then return Q.new(0) end
  end
  local b = joint(c, B)
  if val(b) == 0 then stop("die Bedingung hat die Wahrscheinlichkeit 0") end
  return joint(c, all) / b
end
local function average(c, h)            -- Mittel ueber den Start; false = unendlich
  local s = Q.new(0)
  for i, p in ipairs(start(c)) do
    if val(p) > 0 then if not h[i] then return false end s = s + p * h[i] end
  end
  return s
end
local function setof(c, s)              -- Zustand oder {A,B} als Menge
  local H, t = {}, trim(s)
  if c.I[key(t)] then H[c.I[key(t)]] = true return H end
  for _, e in ipairs(list(t)) do H[find(c, e)] = true end
  if not next(H) then stop("Zustand fehlt") end
  return H
end
-- "<was> [to] A [from B] [in n]"
local function clause(c, w)
  local what, rest = w:match("^(%a+)%s*(.*)$")
  local r = { what = what }
  rest = " " .. (rest or "")
  local a, n = rest:match("^(.*) in (%d+)$")
  if n then rest, r.n = a, floor(tonumber(n)) end
  local a1, b = rest:match("^(.*) from (.+)$")
  if b then rest, r.from = a1, find(c, b) end
  rest = trim((" " .. trim(rest)):gsub("^ to ", " ", 1))
  r.to = rest ~= "" and rest or nil
  return r
end
local function goal(c, r)               -- Ziel oder die absorbierenden Zustaende
  if r.to then return setof(c, r.to) end
  local H = {}
  for i = 1, c.C.n do if val(c.C.T[i][i]) == 1 then H[i] = true end end
  if not next(H) then stop("die Kette hat keine absorbierenden Zustaende; Ziel mit 'to A' angeben") end
  return H
end
local function unique(c)
  local S = c.C:stationary()
  if #S > 1 then stop("die stationaere Verteilung ist nicht eindeutig (" .. #S .. " abgeschlossene Klassen); 'limit' haengt vom Start ab") end
  return S[1]
end
local function states(c, H, m)
  local t = {}
  for i = 1, c.C.n do if H[i] then t[#t + 1] = word(c, i, m) end end
  return #t == 0 and "\\emptyset" or "\\{" .. table.concat(t, m.de and ";\\," or ",\\,") .. "\\}"
end
-- liefert Wert (Bruch | false), Art ("p" | "steps" | "vector" | "matrix" | "text"), ggf. Text
local function evaluate(c, m, w)
  local E, B = event(c, w)
  if E then return probability(c, E, B), "p" end
  local r = clause(c, w)
  local C = c.C
  local function pick(v, kind) if r.to then return v[find(c, r.to)], kind or "p" end return v, "vector" end
  if r.what == "distribution" then
    local n = r.n or natural(r.to, "distribution", 0)
    return C:after(start(c), n), "vector"
  elseif r.what == "matrix" then return C:power(natural(r.to or "1", "matrix", 1)), "matrix"
  elseif r.what == "stationary" then return pick(unique(c))
  elseif r.what == "limit" then return pick(C:limit(start(c)) or stop("es gibt keine Grenzverteilung (periodische Kette)"))
  elseif r.what == "reach" then
    local H = goal(c, r)
    local h = r.n and C:within(H, r.n) or C:hit(H)
    if r.from then return h[r.from], "p" end
    return average(c, h), "p"
  elseif r.what == "steps" then
    local k = C:steps(goal(c, r))
    if r.from then return k[r.from], "steps" end
    return average(c, k), "steps"
  elseif r.what == "return" then
    local i = find(c, r.to or stop("return braucht einen Zustand"))
    local S = C.classes[C.class[i]]
    if not S.closed then return false, "steps" end
    for _, v in ipairs(C:stationary()) do if val(v[i]) > 0 then return 1 / v[i], "steps" end end
  elseif r.what == "visits" then
    -- mittlere Zahl der Besuche von A (mit dem Start), bevor die Kette in einer Klasse bleibt
    local i = find(c, r.to or stop("visits braucht einen Zustand"))
    local H = C:closed()
    if H[i] then return false, "steps" end
    local V, I = C:visits(H)
    local h = {}
    for k = 1, C.n do h[k] = Q.new(0) end
    local col
    for s, j in ipairs(I) do if j == i then col = s end end
    for a, j in ipairs(I) do h[j] = V[a][col] end
    if r.from then return h[r.from], "steps" end
    return average(c, h), "steps"
  elseif r.what == "path" then
    local p, last = Q.new(1), nil
    for _, s in ipairs(list(r.to or "")) do
      local i = find(c, s)
      if last then p = p * C.T[last][i] elseif c.v and not single(c.v) then p = c.v[i] end
      last = i
    end
    return p, "p"
  elseif r.what == "period" then
    local i = r.to and find(c, r.to) or C.classes[1][1]
    return Q.new(C.classes[C.class[i]].period), "steps"
  elseif r.what == "absorbing" or r.what == "recurrent" or r.what == "transient" then
    local R, H = C:closed(), {}
    for i = 1, C.n do
      if r.what == "absorbing" then H[i] = val(C.T[i][i]) == 1 elseif r.what == "recurrent" then H[i] = R[i] else H[i] = not R[i] end
    end
    return nil, "text", states(c, H, m)
  elseif r.what == "classes" then
    local t = {}
    for k, S in ipairs(C.classes) do local H = {} for _, i in ipairs(S) do H[i] = true end t[k] = states(c, H, m) end
    return nil, "text", table.concat(t, m.de and ";\\ " or ",\\ ")
  elseif r.what == "start" then return start(c), "vector"
  end
  stop("'" .. w .. "' unbekannt")
end
local function answer(q, f)
  local ok, s = pcall(function()
    local c, m = read(q)
    if m.rest ~= "" then warn("unbekannte Option: " .. m.rest) end
    return f(c, m, trim(strip(q.expr or "")))
  end)
  if not ok then warn(tostring(s)) return q.raw and "0" or "\\text{??}" end
  return s
end
local function show(x, kind, text, c, m)
  if kind == "text" then return text, false end
  if kind == "matrix" then return matrix(reorder(x, sequence(c, m)), c, m) end
  if kind == "vector" then return vec(x, c, m) end
  if kind == "steps" then return count(x, m) end
  return number(x, m)
end
function X.value(q)
  return answer(q, function(c, m, w)
    local x, kind, text = evaluate(c, m, w)
    if q.raw then
      if kind ~= "p" and kind ~= "steps" then stop("'" .. w .. "' hat keinen einzelnen Zahlenwert") end
      return x and string.format("%.15g", val(x)) or "inf"
    end
    return (show(x, kind, text, c, m))
  end)
end
function X.matrixtext(q)
  return answer(q, function(c, m)
    return (matrix(reorder(c.C:power(natural(m.power, "power", 1)), sequence(c, m)), c, m))
  end)
end
function X.sample(q)
  return answer(q, function(c, m, w)
    local n = natural(w ~= "" and w or nil, "Schritte", 20, 500)
    local rng = N.rng(m.seed or 1)
    local W = simulate(c, n, rng, first(c, rng))
    for k, i in ipairs(W) do W[k] = word(c, i, m) end
    return table.concat(W, m.de and ";\\allowbreak\\ " or ",\\allowbreak\\ ")
  end)
end

-- Gleichung  linke Seite = Konstante + Summe p*x_j;  p=1 ohne Faktor
local function linear(row, var, m, const)
  local t = const and { const } or {}
  for _, e in ipairs(row) do
    if val(e[1]) ~= 0 then t[#t + 1] = (Q.cmp(e[1], 1) == 0 and "" or number(e[1], m) .. "\\cdot ") .. var .. "_{" .. e[2] .. "}" end
  end
  return #t == 0 and "0" or table.concat(t, "+")
end
local function system(L1) return "\\begin{aligned}" .. table.concat(L1, "\\\\") .. "\\end{aligned}" end
function X.formula(q)
  return answer(q, function(c, m, w)
    local C = c.C
    local E, B = event(c, w)
    if E then
      local x = probability(c, E, B)
      local v, cut = number(x, m)
      local function tx(e) return "X_{" .. e[1] .. "}=" .. word(c, e[2], m) end
      local function all(L1) local t = {} for i, e in ipairs(L1) do t[i] = tx(e) end return table.concat(t, ",\\,") end
      local head = "P(" .. all(E) .. (#B > 0 and "\\mid " .. all(B) or "") .. ")"
      if #B <= 1 and (#B == 0 or B[1][1] < E[1][1]) then
        local from = #B == 1 and B[1] or nil
        if #E == 1 and E[1][1] > (from and from[1] or 0) + (from and 1 or 0) or #E == 1 and not from and E[1][1] >= 1 then
          -- letzter Schritt: Summe ueber den Zustand davor
          local n, u, i0 = E[1][1], nil, nil
          if from then u = {} for i = 1, C.n do u[i] = Q.new(i == from[2] and 1 or 0) end u = C:after(u, n - 1 - from[1])
          else u = C:after(start(c), n - 1) end
          local t, k0 = {}, false
          for i = 1, C.n do
            if val(u[i]) > 0 and val(C.T[i][E[1][2]]) > 0 then
              local a, k1 = number(u[i], m)
              k0 = k0 or k1
              t[#t + 1] = (Q.cmp(u[i], 1) == 0 and "" or a .. "\\cdot ") .. number(C.T[i][E[1][2]], m)
            end
          end
          if #t == 0 then return head .. "=0" end
          local sum = table.concat(t, "+")
          return sum == v and head .. rel(cut) .. v or head .. rel(k0) .. sum .. rel(cut) .. v
        elseif #E > 1 then
          local t, k0 = {}, false
          local last = from
          for _, e in ipairs(E) do
            local u
            if last then u = {} for i = 1, C.n do u[i] = Q.new(i == last[2] and 1 or 0) end u = C:after(u, e[1] - last[1]) else u = C:after(start(c), e[1]) end
            local a, k1 = number(u[e[2]], m)
            t[#t + 1], k0, last = a, k0 or k1, e
          end
          return head .. rel(k0) .. table.concat(t, "\\cdot ") .. rel(cut) .. v
        end
      elseif #B > 0 then
        local a, k1 = number(x * joint(c, B), m)
        local b, k2 = number(joint(c, B), m)
        return head .. rel(k1 or k2) .. "\\frac{" .. a .. "}{" .. b .. "}" .. rel(cut) .. v
      end
      return head .. rel(cut) .. v
    end
    local r = clause(c, w)
    local x, kind, text = evaluate(c, m, w)
    local v, cut = show(x, kind, text, c, m)
    local function times(a, b) return c.columns and a .. "\\cdot " .. b or b .. "\\cdot " .. a end
    if r.what == "distribution" then
      local n = r.n or natural(r.to, "distribution", 0)
      local h = m.vector .. "_{" .. n .. "}"
      if n == 0 then return h .. rel(cut) .. v end
      if n > 1 and bool(m.power, false) then
        local a, k1 = matrix(C:power(n), c, m)
        local b, k2 = vec(start(c), c, m)
        return h .. "=" .. times(m.symbol .. "^{" .. n .. "}", m.vector .. "_{0}") .. rel(k1 or k2) .. times(a, b) .. rel(cut) .. v
      end
      local a, k1 = matrix(C.T, c, m)
      local b, k2 = vec(C:after(start(c), n - 1), c, m)
      return h .. "=" .. times(m.symbol, m.vector .. "_{" .. n - 1 .. "}") .. rel(k1 or k2) .. times(a, b) .. rel(cut) .. v
    elseif r.what == "matrix" then
      local n = natural(r.to or "1", "matrix", 1)
      if n == 1 then return m.symbol .. rel(cut) .. v end
      local a, k1 = matrix(reorder(C.T, sequence(c, m)), c, m)
      return m.symbol .. "^{" .. n .. "}" .. rel(k1) .. a .. "^{" .. n .. "}" .. rel(cut) .. v
    elseif r.what == "stationary" then
      local x1 = unique(c)
      local R, sum, sol = {}, {}, {}
      for j = 1, C.n do
        local row = {}
        for i = 1, C.n do row[i] = { C.T[i][j], word(c, i, m) } end
        local s = m.vector .. "_{" .. word(c, j, m) .. "}"
        R[j] = s .. "&=" .. linear(row, m.vector, m)
        sum[j] = s
        local a, k = number(x1[j], m)
        sol[j] = s .. rel(k) .. a
      end
      R[#R + 1] = "1&=" .. table.concat(sum, "+")
      return system(R) .. "\\quad\\Rightarrow\\quad " .. table.concat(sol, ",\\; ")
    elseif (r.what == "reach" and not r.n) or r.what == "steps" then
      local H = goal(c, r)
      local steps = r.what == "steps"
      local z = steps and C:steps(H) or C:hit(H)
      local var = steps and "m" or "h"
      local need, stack = {}, {}
      if r.from then stack = { r.from } else for i, p in ipairs(start(c)) do if val(p) > 0 then stack[#stack + 1] = i end end end
      if steps then for _, i in ipairs(stack) do if not z[i] then return var .. "_{" .. word(c, i, m) .. "}=\\infty" end end end
      while #stack > 0 do
        local i = table.remove(stack)
        if not need[i] then
          need[i] = true
          if not H[i] then for j = 1, C.n do if val(C.T[i][j]) > 0 then stack[#stack + 1] = j end end end
        end
      end
      local R, sol = {}, {}
      local direct = {}
      for i = 1, C.n do
        if need[i] then
          local s = var .. "_{" .. word(c, i, m) .. "}"
          if H[i] then R[#R + 1] = s .. "&=" .. (steps and "0" or "1")
          elseif val(C.T[i][i]) == 1 then R[#R + 1] = s .. "&=0"
          else
            local row = {}
            for j = 1, C.n do row[j] = { C.T[i][j], word(c, j, m) } end
            R[#R + 1] = s .. "&=" .. linear(row, var, m, steps and "1" or nil)
            local a, k
            if steps then a, k = count(z[i], m) else a, k = number(z[i], m) end
            sol[#sol + 1] = s .. rel(k) .. a
          end
        end
      end
      if #sol == 0 then return v end
      return system(R) .. "\\quad\\Rightarrow\\quad " .. table.concat(sol, ",\\; ")
    elseif r.what == "return" and x then
      local a, k = number(1 / x, m)
      return "\\frac{1}{" .. m.vector .. "_{" .. word(c, find(c, r.to), m) .. "}}" .. rel(k) .. "\\frac{1}{" .. a .. "}" .. rel(cut) .. v
    elseif r.what == "path" then
      local t, last = {}, nil
      for _, s in ipairs(list(r.to or "")) do
        local i = find(c, s)
        if last then t[#t + 1] = (number(C.T[last][i], m)) elseif c.v and not single(c.v) then t[#t + 1] = (number(c.v[i], m)) end
        last = i
      end
      if #t < 2 then return v end
      return table.concat(t, "\\cdot ") .. rel(cut) .. v
    end
    if kind == "text" then return v end
    if r.what == "limit" and not r.to then return "\\lim_{n\\to\\infty}" .. m.vector .. "_{n}" .. rel(cut) .. v end
    return v
  end)
end

------------------------------------------------------------------------
local free = { graph = true, table = true, steps = true }
function X.run(q)
  D.movable(q, warn)
  local o = D.output("stoch")
  local ok, why = pcall(function()
    local c, m = read(q)
    if q.cmd == "tree" then
      local spec, from = treespec(c, m)
      local opts = { "tree={" .. spec .. "}", "format=" .. m.format }
      for _, k in ipairs { "digits", "labels", "colors", "gaps", "seed", "highlight", "name" } do
        if m[k] then opts[#opts + 1] = m[k] == true and k or k .. "={" .. tostring(m[k]) .. "}" end
      end
      if m.rest ~= "" then opts[#opts + 1] = m.rest end
      q.spec, q.opts, q.cmd = "", table.concat(opts, ","), "tree"
      return M.run(q)
    end
    o.name = type(m.name) == "string" and m.name or "stoch"
    if free[q.cmd] then o:emit("\\begin{scope}[" .. m.rest .. "]") end
    X["draw_" .. q.cmd](c, m, o)
    if free[q.cmd] then o:emit("\\end{scope}") end
    o:write(q)
  end)
  if not ok then
    warn(tostring(why))
    o = D.output("stoch")
    o:emit("\\node[red] at (0,0) {??};")
    o:write(q)
  end
end
return X
