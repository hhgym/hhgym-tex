-- hhgym-stochastics-experiments.lua -- Bibliothek experiments: Zufallsgeraete und Zaehlen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Alle Geraete zeichnen um eigene Koordinaten in cm; size= vergroessert samt Schrift.
-- q wie in hhgym-stochastics.lua, dazu arg = Inhalt des Pflichtarguments.
local X = {}
local M = require("hhgym-stochastics")
local K = require("hhgym-base")
local Q = require("hhgym-base-rational")
local P = require("hhgym-base-probability")
local C = require("hhgym-base-combinatorics")
local D = require("hhgym-base-draw")
local N = require("hhgym-base-num")
local warn, hue = M.warn, M.hue
local max, min, abs, floor, ceil, sqrt = math.max, math.min, math.abs, math.floor, math.ceil, math.sqrt
local sin, cos, pi = math.sin, math.cos, math.pi
local strip, trim, list, bool, fmt, decimal = K.stripbraces, K.trim, P.list, K.bool, K.fmt, M.decimal
local function f4(x) return fmt(x, 4) end

------------------------------------------------------------------------
-- 1. Optionen, Farben, Zufall
------------------------------------------------------------------------
local known = {}
local function keys(cmd, s) known[cmd] = D.set("size;seed;random;colors;labels;name;format;digits;" .. s) end
keys("coins", "names;gap;columns")
keys("dice", "style;sides;gap;columns;net;faces")
keys("urn", "drawn;replace;sorted;columns;draw;caption")
keys("wheel", "show;result;radius;pointer;start")
keys("cards", "arrangement;deck;back;fourcolor;overlap;angle;gap;columns")
keys("minicard", "fourcolor")
keys("lotto", "n;k;columns;drawn;matches")
keys("galton", "rows;p;path;show;fill;balls")
keys("pascal", "rows;show;mark;add;sums;modulo;frame")
keys("outcomes", "show;heads;highlight;cell;axis labels")
keys("boxes", "names;result;contents")
keys("countingtable", "n;k;order;repetition")
keys("counting", "n;k;order;repetition;word;items;terms")
keys("space", "terms")
local function num(m, k, default)
  if m[k] == nil or m[k] == true then return default end
  local x = K.eval(m[k])
  if not x then error(k .. "=" .. tostring(m[k]) .. " ist keine Zahl", 0) end
  return x
end
local function whole(m, k, default, lo, hi)
  local x = num(m, k, default)
  if x == nil then return nil end
  if x ~= floor(x) or x < (lo or 0) or x > (hi or 1e5) then
    error(k .. "=" .. tostring(m[k]) .. " muss eine ganze Zahl von " .. (lo or 0) .. " bis " .. fmt(hi or 1e5, 0) .. " sein", 0)
  end
  return floor(x)
end
local function read(q)
  for _, k in ipairs { "opts", "spec", "arg", "expr" } do q[k] = M.clean(q[k]) end
  local m, rest = D.split(q.opts or "", known[q.cmd])
  m.rest = rest
  m.de = q.language ~= "en"
  m.solutions = q.solutions
  m.digits = math.tointeger(tonumber(m.digits or q.digits))
  m.fill = m.fill
  m.map = {}
  for _, it in ipairs(K.parse(type(m.colors) == "string" and m.colors or "").order) do
    if it.v then m.map[trim(it.k)] = it.v else m.map[#m.map + 1] = it.k end
  end
  m.rng = N.rng(num(m, "seed", 1))
  return m
end
-- {1,...,6} und {1..6} auffuellen
local function items(s)
  local T = {}
  local L = list(s)
  for i, e in ipairs(L) do
    local a, b = e:match("^(%-?%d+)%.%.(%-?%d+)$")
    if a then for j = math.tointeger(tonumber(a)), min(math.tointeger(tonumber(b)), tonumber(a) + 999) do T[#T + 1] = tostring(j) end
    elseif (e == "..." or e == "\\dots" or e == "\\ldots") and tonumber(T[#T]) and tonumber(L[i + 1]) then
      for j = math.tointeger(tonumber(T[#T])) + 1, min(math.tointeger(tonumber(L[i + 1])) - 1, tonumber(T[#T]) + 999) do T[#T + 1] = tostring(j) end
    else T[#T + 1] = strip(e) end
  end
  return T
end
local colors = {}
for c, s in pairs {
  stochred = "r red rot Rot R", stochblue = "b blue blau Blau B", stochgreen = "g green grün gruen Grün G",
  stochyellow = "y ge yellow gelb Gelb Y", stochwhite = "w white weiß weiss Weiß W", stochblack = "s k black schwarz Schwarz S",
  stochorange = "o orange", stochviolet = "v violet violett lila", stochgray = "gray grey grau",
} do for w in s:gmatch("%S+") do colors[w] = c end end
local dark = D.set("stochred;stochblue;stochgreen;stochblack;stochviolet;stoch1;stoch3;stoch4;stoch6")
local function color(m, name, i, plain)
  local c = m.map[name] or m.map[i] or colors[name]
  if c then return strip(c), true end
  if plain and tonumber(name) then return "stochwhite", true end
  return hue(i), false
end
local function text(s)      -- Zahlen und Buchstaben als Formel, Woerter als Text
  if s:find("%$") then return s end
  if s:match("^[%a\128-\255][%a\128-\255%-%. ]+$") then return s end
  return "$" .. s .. "$"
end
local function scope(o, m)
  o:emit("\\begin{scope}[scale=" .. f4(num(m, "size", 1)) .. ", transform shape" .. (m.rest ~= "" and ", " .. m.rest or "") .. "]")
end
-- Raster: Mittelpunkte fuer n Geraete der Breite w und Hoehe h
local function places(m, n, w, h, gap)
  gap = num(m, "gap", gap)
  local c = whole(m, "columns", n, 1)
  return function(i) return ((i - 1) % c) * (w + gap), -((i - 1) // c) * (h + gap) end
end

------------------------------------------------------------------------
-- 2. Muenzen und Wuerfel
------------------------------------------------------------------------
local coinnames = { K = "heads", Kopf = "heads", H = "heads", heads = "heads", W = "heads", Wappen = "heads",
  Z = "tails", Zahl = "tails", T = "tails", tails = "tails" }
local function coin(o, m, x, y, s, i)
  local side = coinnames[s]
  if not side then warn("Muenze: '" .. s .. "' unbekannt (K, W, Z oder H, T)") end
  local names = m.names and list(m.names) or {}
  local t = names[side == "heads" and 1 or 2] or s
  t = #t > 2 and t:match("^[%z\1-\127\194-\244][\128-\191]*") or t
  o:emit("\\path[stoch coin, stoch " .. (side or "heads") .. "] " .. o:co { x, y } .. " circle[radius=0.42];")
  o:emit("\\path[stoch coin rim] " .. o:co { x, y } .. " circle[radius=0.35];")
  o:node("stoch coin label, name=" .. o.name .. "-" .. i, { x, y }, t)
end
function X.draw_coins(q, m, o)
  local L = items(q.arg)
  if m.random then
    L = {}
    local a, b = "K", "Z"
    if not m.de then a, b = "H", "T" end
    for i = 1, whole(m, "random", 1, 1, 400) do L[i] = m.rng.uniform() < 0.5 and a or b end
  end
  local at = places(m, #L, 0.84, 0.84, 0.2)
  for i, s in ipairs(L) do local x, y = at(i) coin(o, m, x, y, s, i) end
end

-- Augen im Einheitsquadrat [-1,1]
local pips = { {}, {}, {}, {}, {}, {} }
do
  local a = 0.55
  local c, ul, lr, ur, ll, l, r = { 0, 0 }, { -a, a }, { a, -a }, { a, a }, { -a, -a }, { -a, 0 }, { a, 0 }
  pips[1] = { c } pips[2] = { ul, lr } pips[3] = { ul, c, lr } pips[4] = { ul, ur, ll, lr }
  pips[5] = { ul, ur, ll, lr, c } pips[6] = { ul, ur, ll, lr, l, r }
end
-- eine Wuerfelflaeche; Koordinaten [-1,1]^2 im laufenden Bereich
local function face(o, s, style)
  o:emit("\\path[" .. style .. "] (-1,-1) rectangle (1,1);")
  local k = math.tointeger(tonumber(s))
  if k and pips[k] then
    for _, p in ipairs(pips[k]) do o:emit("\\fill[stoch pip] (" .. f4(p[1]) .. "," .. f4(p[2]) .. ") circle[radius=0.19];") end
  elseif s ~= "" then o:emit("\\node[stoch die label, transform shape] at (0,0) {" .. text(s) .. "};") end
end
-- Wuerfel mit rechtshaendiger Augenfolge: 1, 2, 3 gegen den Uhrzeigersinn um eine Ecke
local function vec(v) local s = v <= 3 and 1 or -1 return v <= 3 and v or 7 - v, s end
local function cross(a, b)
  local i, s = vec(a)
  local j, t = vec(b)
  local k = 6 - i - j
  local sign = s * t * ((j - i) % 3 == 1 and 1 or -1)
  return sign > 0 and k or 7 - k
end
X.cross = cross
local function cube(o, m, x, y, s, i)
  local v = math.tointeger(tonumber(s))
  local f, r = "", ""
  local a1, a2, a3 = s:match("^([^/]+)/([^/]*)/([^/]*)$")   -- oben/vorn/rechts
  if a1 then
    s, f, r, v = a1, a2, a3, nil
  end
  if v and v >= 1 and v <= 6 then
    local choice = {}
    for k = 1, 6 do if k ~= v and k ~= 7 - v then choice[#choice + 1] = k end end
    f = choice[m.rng.int(1, 4)]
    r = tostring(cross(v, f))
    f = tostring(f)
  end
  local a, dx, dy = 0.36, 0.17, 0.13
  local function side(cm, t, st)
    o:emit("\\begin{scope}[cm={" .. cm .. "}]")
    face(o, t, "stoch die, " .. st)
    o:emit("\\end{scope}")
  end
  local cx, cy = x - dx, y - dy
  side(f4(a) .. ",0,0," .. f4(a) .. ",(" .. f4(cx) .. "," .. f4(cy) .. ")", f, "stoch die front")
  side(f4(a) .. ",0," .. f4(dx) .. "," .. f4(dy) .. ",(" .. f4(cx + dx) .. "," .. f4(cy + a + dy) .. ")", s, "stoch die top")
  side(f4(dx) .. "," .. f4(dy) .. ",0," .. f4(a) .. ",(" .. f4(cx + a + dx) .. "," .. f4(cy + dy) .. ")", r, "stoch die right")
  o:coordinate(o.name .. "-" .. i, { x, y })
end
local function ring(n, r, a0) local T = {} for i = 0, n - 1 do local a = (a0 + 360 * i / n) * pi / 180 T[i + 1] = { r * cos(a), r * sin(a) } end return T end
local function poly(T) local s = {} for i, p in ipairs(T) do s[i] = "(" .. f4(p[1]) .. "," .. f4(p[2]) .. ")" end return table.concat(s, " -- ") end
local function polyhedron(o, x, y, s, n, i)
  o:emit("\\begin{scope}[shift={" .. o:co { x, y } .. "}]")
  local function shape(T) o:emit("\\path[stoch die] " .. poly(T) .. " -- cycle;") end
  local function edges(L) for _, e in ipairs(L) do o:emit("\\draw[stoch die edge] " .. poly(e) .. ";") end end
  local ty = 0
  if n == 4 then local T = ring(3, 0.56, 90) shape(T) ty = -0.03
  elseif n == 8 then
    local H, T = ring(6, 0.5, 90), ring(3, 0.5, 90)
    shape(H) edges { { T[1], T[2], T[3], T[1] } } ty = -0.02
  elseif n == 10 then
    local top, bot, l, r, c = { 0, 0.52 }, { 0, -0.52 }, { -0.5, 0.08 }, { 0.5, 0.08 }, { 0, -0.24 }
    shape { top, { -0.5, 0.08 }, { -0.5, -0.1 }, bot, { 0.5, -0.1 }, { 0.5, 0.08 } }
    local a, b = { -0.27, -0.08 }, { 0.27, -0.08 }
    edges { { top, a, c, b, top }, { a, { -0.5, -0.02 } }, { b, { 0.5, -0.02 } }, { c, bot } } ty = 0.03
  elseif n == 12 then
    local O, I = ring(10, 0.5, 90), ring(5, 0.31, 90)
    shape(O) edges { { I[1], I[2], I[3], I[4], I[5], I[1] } }
    for k = 1, 5 do edges { { I[k], O[2 * k - 1] } } end
  elseif n == 20 then
    local O, I = ring(6, 0.5, 90), ring(3, 0.31, 90)
    shape(O) edges { { I[1], I[2], I[3], I[1] } }
    for k = 1, 3 do
      local a = 2 * k - 1
      edges { { I[k], O[a] }, { I[k], O[a % 6 + 1] }, { I[k], O[(a - 2) % 6 + 1] } }
    end
    ty = -0.02
  else error("sides=" .. n .. " unbekannt (4, 6, 8, 10, 12, 20)", 0) end
  o:emit("\\node[stoch polyhedron label] at (0," .. f4(ty) .. ") {" .. text(s) .. "};")
  o:emit("\\end{scope}")
  o:coordinate(o.name .. "-" .. i, { x, y })
end
local function die(o, m, x, y, s, i, small)
  local n = whole(m, "sides", 6, 4, 20)
  if n ~= 6 then return polyhedron(o, x, y, s, n, i) end
  if m.style == "3d" and not small then return cube(o, m, x, y, s, i) end
  local a = small or 0.4
  o:co { x, y }
  o:emit("\\begin{scope}[shift={(" .. f4(x) .. "," .. f4(y) .. ")}, scale=" .. a .. "]")
  face(o, s, "stoch die, rounded corners=" .. f4(a * 6) .. "pt")
  o:emit("\\end{scope}")
  if not small then o:coordinate(o.name .. "-" .. i, { x, y }) end
end
function X.draw_dice(q, m, o)
  if m.style and m.style ~= "flat" and m.style ~= "3d" then warn("style=" .. tostring(m.style) .. " unbekannt (flat, 3d)") end
  local L = items(q.arg)
  if m.net then
    if #L == 0 then L = { "2", "1", "5", "6", "3", "4" } end
    if #L ~= 6 then error("das Netz braucht sechs Flaechen: oben, Mitte, unten, ganz unten, links, rechts", 0) end
    for i, p in ipairs { { 0, 2 }, { 0, 1 }, { 0, 0 }, { 0, -1 }, { -1, 1 }, { 1, 1 } } do
      o:emit("\\begin{scope}[shift={" .. o:co { p[1] * 0.8, p[2] * 0.8 } .. "}, scale=0.4]")
      face(o, L[i], "stoch die")
      o:emit("\\end{scope}")
    end
    return
  end
  if m.random then
    L = {}
    local F = m.faces and items(m.faces)
    local n = F and #F or whole(m, "sides", 6, 4, 20)
    for i = 1, whole(m, "random", 1, 1, 400) do local k = m.rng.int(1, n) L[i] = F and F[k] or tostring(k) end
  end
  local w = m.style == "3d" and 1.06 or whole(m, "sides", 6, 4, 20) ~= 6 and 1 or 0.8
  local at = places(m, #L, w, w, 0.2)
  for i, s in ipairs(L) do local x, y = at(i) die(o, m, x, y, s, i) end
end

------------------------------------------------------------------------
-- 3. Urne und Gluecksrad
------------------------------------------------------------------------
local function ball(o, m, x, y, s, i, style, name)
  local c = color(m, s, i, true)
  o:emit("\\path[stoch urn ball, fill=" .. c .. (style and ", " .. style or "") .. "] " .. o:co { x, y } .. " circle[radius=0.25];")
  if bool(m.labels, true) and not (style and style:find("taken")) then
    o:node("stoch ball label, text=" .. (dark[c] and "white" or "black") .. (name and ", name=" .. name or ""), { x, y }, text(s))
  elseif name then o:coordinate(name, { x, y }) end
end
local function shuffle(m, L) for i = #L, 2, -1 do local j = m.rng.int(1, i) L[i], L[j] = L[j], L[i] end end
function X.draw_urn(q, m, o)
  local s = trim(q.arg or "")
  if s == "" then
    s = K.parse(q.spec or "").map.urn or error("die Urne ist leer: \\stochUrn{r=3,b=2} oder ein Modell mit urn=..", 0)
    s = strip(s)
  end
  local L, index, k = {}, {}, 0
  local function put(e, n)
    if not index[e] then k = k + 1 index[e] = k end
    for _ = 1, n do L[#L + 1] = e end
  end
  for _, it in ipairs(K.parse(s).order) do
    if it.v then
      local n = K.eval(it.v)
      if not n or n < 0 or n ~= floor(n) or n > 500 then error("Urne: Anzahl '" .. it.v .. "' nicht lesbar", 0) end
      put(trim(it.k), floor(n))
    end
  end
  if #L == 0 then for _, e in ipairs(items(s)) do put(e, 1) end end
  if #L == 0 or #L > 500 then error("die Urne braucht 1 bis 500 Kugeln", 0) end
  if not bool(m.sorted, false) then shuffle(m, L) end
  -- gezogene Kugeln: angegeben oder zufaellig
  local drawn, back = items(type(m.drawn) == "string" and m.drawn or ""), bool(m.replace, true)
  if m.draw then
    local n = whole(m, "draw", 1, 1, 100)
    if not back and n > #L then error("draw ist groesser als die Zahl der Kugeln", 0) end
    local pool = { table.unpack(L) }
    drawn = {}
    for i = 1, n do
      local j = m.rng.int(1, #pool)
      drawn[i] = pool[j]
      if not back then table.remove(pool, j) end
    end
  end
  local gone = {}
  if not back then
    for _, e in ipairs(drawn) do
      local hit
      for i = #L, 1, -1 do if not hit and L[i] == e and not gone[i] then hit = i end end
      if hit then gone[hit] = true else warn("Urne: mehr Kugeln '" .. e .. "' gezogen als vorhanden") end
    end
  end
  -- Kugeln versetzt stapeln
  local c = whole(m, "columns", max(2, ceil(sqrt(#L * 1.5))), 2)
  local r, W = 0.25, c * 0.5 + 0.1
  local x, row, cnt, y = 0, 0, 0, r
  local top = 0
  for i, e in ipairs(L) do
    local width = row % 2 == 0 and c or c - 1
    x = (cnt - (width - 1) / 2) * 0.5
    y = r + row * 0.44
    ball(o, m, x, y, e, index[e], gone[i] and "stoch taken" or nil, o.name .. "-" .. i)
    top = max(top, y + r)
    cnt = cnt + 1
    if cnt == width then cnt, row = 0, row + 1 end
  end
  local H, w = top + 0.35, W / 2 + 0.03
  o:emit("\\draw[stoch urn] " .. o:co { -w - 0.12, H } .. " -- " .. o:co { -w, H - 0.12 } .. " [rounded corners=5pt] -- " .. o:co { -w, -0.05 }
    .. " -- " .. o:co { w, -0.05 } .. " [sharp corners] -- " .. o:co { w, H - 0.12 } .. " -- " .. o:co { w + 0.12, H } .. ";")
  for i, e in ipairs(drawn) do
    if not index[e] then k = k + 1 index[e] = k end
    ball(o, m, w + 0.75 + (i - 1) * 0.62, H - 0.3, e, index[e], nil, o.name .. "-drawn-" .. i)
  end
  if #drawn > 0 then
    o:emit("\\draw[stoch urn arrow] " .. o:co { 0, H - 0.12 } .. " .. controls " .. o:co { 0.05, H + 0.45 } .. " and " .. o:co { w + 0.6, H + 0.55 } .. " .. " .. o:co { w + 0.75, H + 0.03 } .. ";")
  end
end

function X.draw_wheel(q, m, o)
  local S, sum, open, exact = {}, Q.new(0), {}, true
  local L = K.parse(q.arg).order
  local names = {}
  local k = 0
  local function sector(name, w)
    if not names[name] then k = k + 1 names[name] = k end
    S[#S + 1] = { name = name, w = w, i = names[name] }
    if w then sum = sum + w else open[#open + 1] = S[#S] end
  end
  local any
  for _, it in ipairs(L) do if it.v then any = true end end
  if any then
    for _, it in ipairs(L) do
      local w = it.v and (Q.parse(strip(it.v)))
      if it.v and not w then error("Gluecksrad: Anteil '" .. it.v .. "' nicht lesbar", 0) end
      sector(trim(it.k), w)
    end
  else for _, e in ipairs(items(q.arg)) do sector(e, Q.new(1)) end end
  if #S == 0 then error("das Gluecksrad braucht Sektoren wie r=1/2,b=1/3,g", 0) end
  if #open > 0 then
    local rest = Q.new(1) - sum
    if Q.cmp(rest, 0) <= 0 then error("Gluecksrad: fuer die Sektoren ohne Anteil bleibt nichts uebrig", 0) end
    for _, s in ipairs(open) do s.w = rest / #open end
    sum = Q.new(1)
  end
  for _, s in ipairs(S) do s.p = s.w / sum if Q.cmp(s.p, 0) <= 0 then error("Gluecksrad: Anteile muessen positiv sein", 0) end end
  local r = num(m, "radius", 1.5)
  local pos, total = {}, 0
  for i, s in ipairs(S) do pos[i] = total total = total + Q.value(s.p) end
  local start = num(m, "start", 0) / 360          -- Drehung im Uhrzeigersinn
  local hit
  if m.random then
    local u = m.rng.uniform()
    start = -u
    for i, s in ipairs(S) do if u >= pos[i] and u < pos[i] + Q.value(s.p) then hit = i end end
  elseif type(m.result) == "string" then
    for i, s in ipairs(S) do if not hit and s.name == trim(strip(m.result)) then hit = i end end
    if not hit then warn("Gluecksrad: result=" .. m.result .. " gibt es nicht")
    else start = -(pos[hit] + Q.value(S[hit].p) * (0.3 + 0.4 * m.rng.uniform())) end
  end
  local show = D.set((list(type(m.show) == "string" and m.show or "names")[1] or "names"))
  for _, w in ipairs(list(m.show)) do show[w] = true end
  local mm = { format = m.format or "fraction", digits = m.digits, de = m.de }
  for i, s in ipairs(S) do
    local p = Q.value(s.p)
    local a, b = 90 - 360 * (pos[i] + start), 90 - 360 * (pos[i] + start + p)
    local c, own = color(m, s.name, s.i)
    local st = "stoch sector" .. (own and "" or ", fill opacity=0.45") .. ", fill=" .. c
    if #S == 1 then o:emit("\\path[" .. st .. "] (0,0) circle[radius=" .. f4(r) .. "];")
    else o:emit("\\path[" .. st .. "] (0,0) -- (" .. f4(a) .. ":" .. f4(r) .. ") arc[start angle=" .. f4(a) .. ", end angle=" .. f4(b) .. ", radius=" .. f4(r) .. "] -- cycle;") end
    local mid = (a + b) / 2
    local T = {}
    if show.names then T[#T + 1] = text(s.name) end
    if show.probabilities then T[#T + 1] = "$" .. (M.number(s.p, mm)) .. "$" end
    if #T > 0 and bool(m.labels, true) then
      o:emit("\\node[stoch sector label, text=" .. (own and dark[c] and "white" or "black") .. ", name=" .. o.name .. "-" .. i .. "] at (" .. f4(mid) .. ":" .. f4(r * (p < 0.07 and 0.8 or 0.64)) .. ") {" .. table.concat(T, "\\\\") .. "};")
    end
  end
  o:emit("\\draw[stoch wheel] (0,0) circle[radius=" .. f4(r) .. "];")
  o:emit("\\fill[stoch wheel hub] (0,0) circle[radius=0.09];")
  if bool(m.pointer, true) then
    o:emit("\\path[stoch wheel pointer] (0," .. f4(r - 0.14) .. ") -- (-0.13," .. f4(r + 0.22) .. ") -- (0.13," .. f4(r + 0.22) .. ") -- cycle;")
  end
end

------------------------------------------------------------------------
-- 4. Spielkarten
------------------------------------------------------------------------
local suits = {}
for s, w in pairs { heart = "H herz heart hearts ♥", diamond = "D karo diamond diamonds ♦", spade = "S pik spade spades ♠", club = "C kreuz club clubs ♣" } do
  for x in w:gmatch("%S+") do suits[x] = s end
end
local ranks = { A = 1, As = 1, ass = 1, ace = 1, ["1"] = 1, ["2"] = 2, ["3"] = 3, ["4"] = 4, ["5"] = 5, ["6"] = 6, ["7"] = 7, ["8"] = 8, ["9"] = 9, ["10"] = 10, T = 10,
  J = 11, B = 11, bube = 11, jack = 11, Q = 12, D = 12, dame = 12, queen = 12, K = 13, ["könig"] = 13, king = 13 }
local function lower(s) return (s:lower():gsub("Ö", "ö")) end
local function readcard(s)
  s = trim(s)
  if s == "back" or s == "?" then return { back = true } end
  if lower(s) == "joker" then return { joker = true } end
  local a, b = s:match("^([%a\128-\255]+)[%s%-]+(%S+)$")
  if not a then
    a, b = s:match("^([HDSC])(%w+)$")
    if not a then a, b = s:match("^([\128-\255]+)(%w+)$") end
  end
  local suit = a and (suits[a] or suits[lower(a)])
  local rank = b and (ranks[b] or ranks[lower(b)])
  if not suit or not rank then error("Karte '" .. s .. "' nicht lesbar (H7, SA, Herz Dame, heart queen, back)", 0) end
  return { suit = suit, rank = rank }
end
local function rankname(k, de)
  return k == 1 and "A" or k <= 10 and tostring(k) or (de and { "B", "D", "K" } or { "J", "Q", "K" })[k - 10]
end
local function suitcolor(m, s)
  if m.map[s] then return strip(m.map[s]) end
  if bool(m.fourcolor, false) then return ({ heart = "stochred", diamond = "stochorange", spade = "black", club = "stochgreen" })[s] end
  return (s == "heart" or s == "diamond") and "stochred" or "black"
end
local function symbol(o, s, x, y, size, c, flip)
  o:emit("\\stochSuitPath{" .. s .. "}{" .. f4(x) .. "}{" .. f4(y) .. "}{" .. f4(size) .. "}{" .. (flip and "-" or "") .. f4(size) .. "}{" .. c .. "}")
end
local CW, CH = 1.8, 2.7
local layout = {}
do
  local L, R, T, B = -0.36, 0.36, 0.88, -0.88
  local a = 0.29333
  local function mix(...) local t = {} for _, l in ipairs { ... } do for _, p in ipairs(l) do t[#t + 1] = p end end return t end
  local four = { { L, T }, { R, T }, { L, B }, { R, B } }
  local six = mix(four, { { L, 0 }, { R, 0 } })
  local eight = mix(four, { { L, a }, { R, a }, { L, -a }, { R, -a } })
  layout[2] = { { 0, T }, { 0, B } }
  layout[3] = mix(layout[2], { { 0, 0 } })
  layout[4], layout[5], layout[6] = four, mix(four, { { 0, 0 } }), six
  layout[7], layout[8] = mix(six, { { 0, 0.44 } }), mix(six, { { 0, 0.44 }, { 0, -0.44 } })
  layout[9], layout[10] = mix(eight, { { 0, 0 } }), mix(eight, { { 0, 0.58667 }, { 0, -0.58667 } })
end
local function card(o, m, e)
  local w, h = CW / 2, CH / 2
  local box = "(" .. f4(-w) .. "," .. f4(-h) .. ") rectangle (" .. f4(w) .. "," .. f4(h) .. ")"
  o:emit("\\path[stoch card] " .. box .. ";")
  if e.back then
    o:emit("\\path[stoch card back] (" .. f4(-w + 0.1) .. "," .. f4(-h + 0.1) .. ") rectangle (" .. f4(w - 0.1) .. "," .. f4(h - 0.1) .. ");")
    return
  end
  local t = e.joker and "J" or rankname(e.rank, m.de)
  local c = e.joker and "stochviolet" or suitcolor(m, e.suit)
  for _, s in ipairs { 1, -1 } do
    o:emit("\\node[stoch card index, text=" .. c .. (s < 0 and ", rotate=180" or "") .. (e.rank == 10 and ", font=\\footnotesize\\bfseries" or "") .. "] at (" .. f4(-s * (w - 0.2)) .. "," .. f4(s * (h - 0.22)) .. ") {" .. t .. "};")
    if not e.joker then symbol(o, e.suit, -s * (w - 0.2), s * (h - 0.52), 0.2, c, s < 0) end
  end
  if e.joker then
    o:emit("\\node[stoch card letter, rotate=60, text=" .. c .. "] at (0,0) {\\normalsize JOKER};")
  elseif e.rank == 1 then symbol(o, e.suit, 0, 0, 0.75, c)
  elseif e.rank <= 10 then
    for _, p in ipairs(layout[e.rank]) do symbol(o, e.suit, p[1], p[2], 0.34, c, p[2] < -0.01) end
  else
    o:emit("\\path[stoch card frame, draw=" .. c .. ", fill=" .. c .. "!7] (-0.5,-1) rectangle (0.5,1);")
    symbol(o, e.suit, -0.35, 0.85, 0.2, c)
    symbol(o, e.suit, 0.35, -0.85, 0.2, c, true)
    o:emit("\\stochCrown{" .. ({ "jack", "queen", "king" })[e.rank - 10] .. "}{" .. c .. "}")
    o:emit("\\node[stoch card letter, text=" .. c .. "] at (0,-0.12) {" .. t .. "};")
  end
end
local function hand(q, m)
  local L = {}
  if m.random then
    local from = tostring(m.deck or "52")
    if from == "skat" then from = "32" end
    local low = ({ ["32"] = 7, ["36"] = 6, ["52"] = 2 })[from] or error("deck=" .. from .. " unbekannt (32, 36, 52)", 0)
    local deck = {}
    for _, s in ipairs { "club", "spade", "heart", "diamond" } do
      deck[#deck + 1] = { suit = s, rank = 1 }
      for r = low, 13 do deck[#deck + 1] = { suit = s, rank = r } end
    end
    shuffle(m, deck)
    for i = 1, whole(m, "random", 5, 1, #deck) do L[i] = deck[i] end
  else for i, s in ipairs(list(q.arg)) do L[i] = readcard(s) end end
  if #L == 0 then error("keine Karten angegeben", 0) end
  return L
end
function X.draw_cards(q, m, o)
  local L = hand(q, m)
  if m.back then for i = 1, #L do if m.back == true or tonumber(m.back) and i > #L - tonumber(m.back) then L[i] = { back = true } end end end
  local n = #L
  local kind = m.arrangement or "row"
  if kind == "fan" then
    local a = num(m, "angle", min(70, 12 * (n - 1)))
    for i, e in ipairs(L) do
      local r = n > 1 and a / 2 - a * (i - 1) / (n - 1) or 0
      o:emit("\\begin{scope}[rotate around={" .. f4(r) .. ":(0," .. f4(-CH * 1.35) .. ")}]")
      card(o, m, e)
      o:emit("\\end{scope}")
    end
    return
  elseif kind ~= "row" then error("arrangement=" .. kind .. " unbekannt (row, fan)", 0) end
  local ov = num(m, "overlap", 0)
  local at = places(m, n, CW * (1 - ov), CH, ov > 0 and 0 or 0.15)
  for i, e in ipairs(L) do
    local x, y = at(i)
    o:emit("\\begin{scope}[shift={" .. o:co { x, y } .. "}]")
    card(o, m, e)
    o:emit("\\end{scope}")
    o:coordinate(o.name .. "-" .. i, { x, y })
  end
end
function X.draw_minicard(q, m, o)
  for i, s in ipairs(list(q.arg)) do
    local e = readcard(s)
    local x = (i - 1) * 0.72
    if e.back or e.joker then error("\\stochCard: nur Karten mit Farbe und Wert", 0) end
    local c = suitcolor(m, e.suit)
    o:emit("\\path[stoch mini card] " .. o:co { x - 0.33, -0.17 } .. " rectangle " .. o:co { x + 0.33, 0.17 } .. ";")
    symbol(o, e.suit, x - 0.16, 0, 0.2, c)
    o:node("stoch mini card label, text=" .. c, { x + 0.12, 0 }, rankname(e.rank, m.de))
  end
end

------------------------------------------------------------------------
-- 5. Lottoschein, Galtonbrett, Pascalsches Dreieck
------------------------------------------------------------------------
local function pick(m, n, k)
  local L = {}
  for i = 1, n do L[i] = i end
  shuffle(m, L)
  local T = {}
  for i = 1, k do T[i] = tostring(L[i]) end
  return T
end
function X.draw_lotto(q, m, o)
  local n, k = whole(m, "n", 49, 1, 400), whole(m, "k", 6, 1, 400)
  local c = whole(m, "columns", n == 49 and 7 or ceil(sqrt(n)), 1)
  local function set(L)
    local S, z = {}, 0
    for _, s in ipairs(L) do
      local v = math.tointeger(tonumber(s))
      if not v or v < 1 or v > n then warn("Lottoschein: '" .. s .. "' liegt nicht zwischen 1 und " .. n) elseif not S[v] then S[v] = true z = z + 1 end
    end
    return S, z
  end
  if k > n then error("k ist groesser als n", 0) end
  local tick = set(m.random and pick(m, n, k) or items(q.arg))
  local drawn, nd = set(m.drawn == "random" and pick(m, n, k) or items(type(m.drawn) == "string" and m.drawn or ""))
  local a, hits = 0.5, 0
  for v = 1, n do
    local x, y = ((v - 1) % c) * a, -((v - 1) // c) * a
    if drawn[v] then o:emit("\\path[stoch lotto drawn" .. (tick[v] and ", stoch lotto hit" or "") .. "] " .. o:co { x - 0.21, y - 0.21 } .. " rectangle " .. o:co { x + 0.21, y + 0.21 } .. ";") end
    o:emit("\\draw[stoch lotto cell] " .. o:co { x - 0.21, y - 0.21 } .. " rectangle " .. o:co { x + 0.21, y + 0.21 } .. ";")
    o:node("stoch lotto number, name=" .. o.name .. "-" .. v, { x, y }, tostring(v))
    if tick[v] then
      if drawn[v] then hits = hits + 1 end
      o:emit("\\draw[stoch lotto cross] " .. o:co { x - 0.17, y - 0.17 } .. " -- " .. o:co { x + 0.17, y + 0.17 } .. " " .. o:co { x - 0.17, y + 0.17 } .. " -- " .. o:co { x + 0.17, y - 0.17 } .. ";")
    end
  end
  local rows = (n - 1) // c
  o:rect("stoch lotto frame", -0.33, 0.33, (c - 1) * a + 0.33, -rows * a - 0.33)
  if nd > 0 and bool(m.matches, true) then
    local t = m.de and (hits == 1 and "1 Richtiger" or hits .. " Richtige") or hits == 1 and "1 match" or hits .. " matches"
    o:node("stoch caption, below", { (c - 1) * a / 2, -rows * a - 0.38 }, t)
  end
end

function X.draw_galton(q, m, o)
  local n = whole(m, "rows", 6, 1, 20)
  local p = m.p and (Q.parse(strip(m.p)) or error("p=" .. m.p .. " nicht lesbar", 0)) or Q.new(1, 2)
  local pv = Q.value(p)
  if pv <= 0 or pv >= 1 then error("p muss zwischen 0 und 1 liegen", 0) end
  local balls = m.balls and whole(m, "balls", 100, 1, 100000)
  local dx, dy, H = 0.7, 0.6, balls and 2.4 or 1.5
  local L, w = {}, {}
  local path = type(m.path) == "string" and m.path:upper():gsub("[^LR]", "") or nil
  if m.path == "random" then
    path = ""
    for _ = 1, n do path = path .. (m.rng.uniform() < pv and "R" or "L") end
  end
  if path and #path ~= n then error("path braucht genau " .. n .. " Buchstaben L oder R", 0) end
  for k = 0, n do w[k] = C.binomial(n, k):number() * pv ^ k * (1 - pv) ^ (n - k) end
  local top = 0
  for k = 0, n do top = max(top, w[k]) end
  local yb = -(n - 1) * dy - 0.35
  local function bx(k) return (k - n / 2) * dx end
  local count = {}
  for k = 0, n do count[k] = 0 end
  if balls then
    -- Kugeln fallen lassen und in den Faechern stapeln; bei sehr vielen Kugeln Balken
    for _ = 1, balls do
      local k = 0
      for _ = 1, n do if m.rng.uniform() < pv then k = k + 1 end end
      count[k] = count[k] + 1
    end
    local most = 0
    for k = 0, n do most = max(most, count[k]) end
    local c = 1
    while c <= 7 and ceil(most / c) * (dx - 0.06) / c > H - 0.05 do c = c + 1 end
    local s = (dx - 0.06) / c
    local scale = balls * top / (0.92 * H)          -- Hoehe zu Anzahl, falls Balken
    if c <= 7 then scale = c / s else scale = max(scale, most / (0.97 * H)) end
    for k = 0, n do
      local left = bx(k) - dx / 2 + 0.03
      if c <= 7 then
        for i = 0, count[k] - 1 do
          o:emit("\\path[stoch galton ball] " .. o:co { left + (i % c + 0.5) * s, yb - H + (i // c + 0.5) * s } .. " circle[radius=" .. f4(0.47 * s) .. "];")
        end
      elseif count[k] > 0 then
        o:emit("\\path[stoch galton bar] " .. o:co { left, yb - H } .. " rectangle " .. o:co { left + dx - 0.06, yb - H + count[k] / scale } .. ";")
      end
      if bool(m.fill, false) then
        local y = yb - H + balls * w[k] / scale
        if y < yb + 0.1 then o:emit("\\draw[stoch galton expected] " .. o:co { left, y } .. " -- " .. o:co { left + dx - 0.06, y } .. ";") end
      end
    end
  elseif bool(m.fill, true) then
    for k = 0, n do
      if w[k] / top > 0.004 then
        o:emit("\\path[stoch galton fill] " .. o:co { bx(k) - dx / 2 + 0.03, yb - H } .. " rectangle " .. o:co { bx(k) + dx / 2 - 0.03, yb - H + 0.88 * H * w[k] / top } .. ";")
      end
    end
  end
  for k = 0, n + 1 do o:line("stoch galton wall", { bx(k) - dx / 2, yb }, { bx(k) - dx / 2, yb - H }) end
  o:line("stoch galton wall", { bx(0) - dx / 2, yb - H }, { bx(n) + dx / 2, yb - H })
  if path then
    local s, x, y = { o:co { 0, 0.62 }, o:co { 0, 0.17 } }, 0, 0
    for i = 1, n do
      x = x + (path:sub(i, i) == "R" and dx / 2 or -dx / 2)
      y = -i * dy
      s[#s + 1] = i < n and o:co { x, y + 0.17 } or o:co { x, y + 0.05 }
    end
    s[#s + 1] = o:co { x, yb - H + 0.17 }
    o:emit("\\draw[stoch galton path] " .. table.concat(s, " -- ") .. ";")
    o:emit("\\path[stoch galton ball] " .. o:co { x, yb - H + 0.14 } .. " circle[radius=0.13];")
  end
  for i = 0, n - 1 do
    for j = 0, i do o:emit("\\path[stoch peg] " .. o:co { (j - i / 2) * dx, -i * dy } .. " circle[radius=0.075] coordinate (" .. o.name .. "-" .. i .. "-" .. j .. ");") end
  end
  if not path then o:emit("\\path[stoch galton ball] " .. o:co { 0, 0.42 } .. " circle[radius=0.13];") end
  local mm = { format = m.format or "fraction", digits = m.digits or (m.format and 3 or nil), de = m.de }
  local y = yb - H - 0.18
  for _, what in ipairs(list(type(m.show) == "string" and m.show or balls and "counts" or "numbers")) do
    for k = 0, n do
      local t
      if what == "numbers" then t = "$" .. k .. "$"
      elseif what == "counts" then t = "$" .. count[k] .. "$"
      elseif what == "paths" then t = "$" .. tostring(C.binomial(n, k)) .. "$"
      elseif what == "probabilities" then t = "$" .. (M.number(Q.new(C.binomial(n, k):number()) * p ^ k * (Q.new(1) - p) ^ (n - k), mm)) .. "$"
      elseif what ~= "none" then error("show=" .. what .. " unbekannt (numbers, paths, counts, probabilities, none)", 0) end
      if t then o:node("stoch galton label", { bx(k), y }, t) end
    end
    y = y - (what == "probabilities" and mm.format == "fraction" and 0.52 or 0.36)
  end
end

local function pairsof(s)          -- {4:2,5:1}
  local T = {}
  for _, e in ipairs(list(type(s) == "string" and s or nil)) do
    local a, b = e:match("^%s*(%d+)%s*:%s*(%d+)%s*$")
    if a then T[#T + 1] = { math.tointeger(tonumber(a)), math.tointeger(tonumber(b)) }
    else
      a = e:match("^%s*(%d+)%s*$")
      if a then for j = 0, tonumber(a) do T[#T + 1] = { math.tointeger(tonumber(a)), j } end
      else warn("Pascalsches Dreieck: '" .. e .. "' nicht lesbar (Zeile:Stelle)") end
    end
  end
  return T
end
function X.draw_pascal(q, m, o)
  local n = whole(m, "rows", 5, 0, 60)
  local show = m.show or "numbers"
  if show ~= "numbers" and show ~= "binomials" and show ~= "none" then error("show=" .. show .. " unbekannt (numbers, binomials, none)", 0) end
  local mod = m.modulo and whole(m, "modulo", 2, 2, 100)
  local big = #tostring(C.binomial(n, n // 2))
  local dx = show == "none" and 0.3 or show == "binomials" and 1 or max(0.8, 0.19 * big + 0.35)
  local dy = show == "none" and 0.27 or show == "binomials" and 0.85 or m.add and 0.95 or 0.62
  local function at(i, j) return { (j - i / 2) * dx, -i * dy } end
  local marks = {}
  for _, e in ipairs(pairsof(m.mark)) do marks[e[1] .. ":" .. e[2]] = m.map[1] and strip(m.map[1]) or "stoch2" end
  for i = 0, n do
    for j = 0, i do
      local p = at(i, j)
      local v = C.binomial(i, j)
      local c = marks[i .. ":" .. j]
      if mod then
        local r = 0
        for d in tostring(v):gmatch("%d") do r = (r * 10 + tonumber(d)) % mod end
        if r ~= 0 then c = m.map[floor(r)] and strip(m.map[floor(r)]) or hue(floor(r)) end
      end
      if show == "none" then
        if c then
          local w = dx / 2
          o:rect("stoch pascal tile, fill=" .. c, p[1] - w, p[2] - dy / 2, p[1] + w, p[2] + dy / 2)
        else o:co(p) end
      else
        o:node("stoch pascal" .. (bool(m.frame, false) and ", stoch pascal frame" or "") .. (c and ", stoch pascal mark, fill=" .. c .. "!35" or "") .. ", name=" .. o.name .. "-" .. i .. "-" .. j, p,
          show == "binomials" and "$\\binom{" .. i .. "}{" .. j .. "}$" or "$" .. (decimal(v:number(), 0, m.de)) .. "$")
      end
    end
    if bool(m.sums, false) and show ~= "none" then
      o:node("stoch pascal sum, anchor=west", { n * dx / 2 + 0.6, -i * dy }, "$" .. (i == 0 and "1" or "2^{" .. i .. "}=" .. (decimal(2 ^ i, 0, m.de))) .. "$")
    end
  end
  if show ~= "none" then
    for _, e in ipairs(pairsof(m.add)) do
      local i, j = e[1], e[2]
      if i >= 1 and i <= n and j >= 1 and j <= i - 1 then
        o:emit("\\draw[stoch pascal arrow] (" .. o.name .. "-" .. i - 1 .. "-" .. j - 1 .. ") -- (" .. o.name .. "-" .. i .. "-" .. j .. ");")
        o:emit("\\draw[stoch pascal arrow] (" .. o.name .. "-" .. i - 1 .. "-" .. j .. ") -- (" .. o.name .. "-" .. i .. "-" .. j .. ");")
        local a, b = at(i - 1, j - 1), at(i - 1, j)
        o:node("stoch pascal plus", { (a[1] + b[1]) / 2, a[2] }, "$+$")
      else warn("add={" .. i .. ":" .. j .. "}: hier wird nichts addiert") end
    end
  end
end

------------------------------------------------------------------------
-- 6. Ergebnismengen
------------------------------------------------------------------------
local function outcome(l, m)       -- Ergebnis als Text (Formel)
  local short = true
  for _, s in ipairs(l) do if not s:match("^%a$") then short = false end end
  if short then return table.concat(l) end
  if #l == 1 then return l[1] end
  local T = {}
  for i, s in ipairs(l) do T[i] = s:match("^[%a\128-\255][%a\128-\255]+$") and "\\text{" .. s .. "}" or s end
  return "(" .. table.concat(T, m.de and ";" or ",") .. ")"
end
local function model(q, m)
  local mo, mm = M.read { opts = m.rest, spec = q.spec, language = q.language, format = "auto", expr = q.expr }
  if not mo then error("kein Experiment angegeben", 0) end
  if mo.kind ~= "tree" then error("dazu gehoert ein mehrstufiges Experiment (outcomes, urn, bernoulli, stages)", 0) end
  m.rest = mm.rest
  return mo
end
function X.draw_outcomes(q, m, o)
  local mo = model(q, m)
  local R, Co, ri, ci, at = {}, {}, {}, {}, {}
  for _, l in ipairs(mo.leaves) do
    if #l.path ~= 2 then error("die Tabelle braucht ein Experiment mit genau zwei Stufen", 0) end
    local a, b = l.path[1], l.path[2]
    if not ri[a] then R[#R + 1] = a ri[a] = #R end
    if not ci[b] then Co[#Co + 1] = b ci[b] = #Co end
    at[ri[a] .. ":" .. ci[b]] = l
  end
  -- Reihenfolge der Spalten wie die der Zeilen
  local order = {}
  for _, a in ipairs(R) do if ci[a] then order[#order + 1] = a end end
  if #order == #Co then
    local new = {}
    for l, v in pairs(at) do local i, j = l:match("(%d+):(%d+)") new[i .. ":" .. l] = { i, Co[tonumber(j)], v } end
    at, ci = {}, {}
    for j, b in ipairs(order) do ci[b] = j end
    for _, v in pairs(new) do at[v[1] .. ":" .. ci[v[2]]] = v[3] end
    Co = order
  end
  if #R > 30 or #Co > 30 then error("die Tabelle waere zu gross", 0) end
  local show = m.show or "pairs"
  local ops = {
    pairs = function(l) return outcome(l.path, m) end,
    probabilities = function(l) return l.P and (M.number(l.P, { format = m.format or "fraction", digits = m.digits, de = m.de })) or "" end,
    none = function() return "" end,
  }
  local calc = { sum = function(a, b) return a + b end, product = function(a, b) return a * b end, difference = function(a, b) return abs(a - b) end, max = max, min = min }
  local f = ops[show]
  if not f then
    local g = calc[show] or error("show=" .. show .. " unbekannt (pairs, sum, product, difference, max, min, probabilities, none)", 0)
    f = function(l)
      local a, b = K.eval(l.path[1]), K.eval(l.path[2])
      if not a or not b then error("show=" .. show .. " braucht Zahlen als Ergebnisse", 0) end
      return (decimal(g(a, b), 4, m.de))
    end
  end
  local wide = 0
  local T = {}
  for k, l in pairs(at) do T[k] = f(l) wide = max(wide, M.width(T[k])) end
  local a = num(m, "cell", max(0.72, wide + 0.25))
  local h = min(a, 0.78)
  if m.cell then h = a end
  local E = {}
  for _, e in ipairs(list(type(m.highlight) == "string" and "{" .. m.highlight .. "}" or nil)) do
    local ev = mo:event(strip(e))
    if ev then E[#E + 1] = ev end
  end
  local heads = m.heads or "text"
  local function head(x, y, s, i)
    if heads == "dice" then die(o, { rng = m.rng }, x, y, s, 0, 0.26)
    elseif heads == "balls" then ball(o, m, x, y, s, i)
    elseif heads == "coins" then
      o:emit("\\begin{scope}[shift={" .. o:co { x, y } .. "}, scale=0.7, transform shape]") coin(o, m, 0, 0, s, "h") o:emit("\\end{scope}")
    elseif heads == "text" then o:node("stoch head", { x, y }, text(s))
    else error("heads=" .. heads .. " unbekannt (text, dice, coins, balls)", 0) end
  end
  for i, r in ipairs(R) do
    head(-a / 2, -(i - 0.5) * h, r, i)
    for j in ipairs(Co) do
      local l = at[i .. ":" .. j]
      local x, y = (j - 1) * a, -(i - 1) * h
      if l then
        for k, e in ipairs(E) do
          if mo:holds(e, l) then o:emit("\\path[stoch highlight cell, fill=" .. (m.map[k] and strip(m.map[k]) or hue(k)) .. "] " .. o:co { x + 0.04, y - 0.04 } .. " rectangle " .. o:co { x + a - 0.04, y - h + 0.04 } .. ";") end
        end
      else o:emit("\\path[stoch impossible] " .. o:co { x, y } .. " rectangle " .. o:co { x + a, y - h } .. ";") end
      if l and T[i .. ":" .. j] ~= "" then o:node("stoch cell, name=" .. o.name .. "-" .. i .. "-" .. j, { x + a / 2, y - h / 2 }, "$" .. T[i .. ":" .. j] .. "$") end
    end
  end
  for j, c in ipairs(Co) do head((j - 0.5) * a, h / 2, c, ri[c] or j) end
  local W, H = #Co * a, -#R * h
  for i = 1, #R - 1 do o:line("stoch table line", { -a, -i * h }, { W, -i * h }) end
  for j = 1, #Co - 1 do o:line("stoch table line", { j * a, h }, { j * a, H }) end
  o:line("stoch table rule", { 0, h }, { 0, H })
  o:line("stoch table rule", { -a, 0 }, { W, 0 })
  o:rect("stoch table frame", -a, h, W, H)
  if type(m["axis labels"]) == "string" then
    local L = list(m["axis labels"])
    if L[1] then o:node("stoch caption, rotate=90, above", { -a, H / 2 }, L[1]) end
    if L[2] then o:node("stoch caption, above", { W / 2, h }, L[2]) end
  end
end

------------------------------------------------------------------------
-- 7. Zaehlen
------------------------------------------------------------------------
local function bignum(x, lim)          -- grosse Zahl mit Zwischenraeumen
  local s = tostring(x)
  if #s <= 4 then return s end
  if #s > (lim or 40) then
    local d = s:sub(1, 5)
    local v = tonumber(d) / 1e4
    return "\\approx", (decimal(v, 3, X.de)) .. "\\cdot 10^{" .. #s - 1 .. "}"
  end
  return (s:reverse():gsub("(%d%d%d)", "%1,\\"):reverse():gsub("^\\,", ""))
end
local function equals(x, lim) local a, b = bignum(x, lim) if b then return a .. " " .. b end return "=" .. a end
local function formula(n, k, order, rep)
  if order and rep then return "n^k", n .. "^{" .. k .. "}" end
  if order then
    if n == k then return "n!", n .. "!" end
    if k > n then return "0", "0" end
    return "\\frac{n!}{(n-k)!}", "\\frac{" .. n .. "!}{" .. n - k .. "!}"
  end
  if rep then return "\\binom{n+k-1}{k}", "\\binom{" .. n + k - 1 .. "}{" .. k .. "}" end
  return "\\binom{n}{k}", "\\binom{" .. n .. "}{" .. k .. "}"
end
local function names(order, rep, de)
  if de then return order and "mit Reihenfolge" or "ohne Reihenfolge", rep and "mit Wiederholung" or "ohne Wiederholung" end
  return order and "ordered" or "unordered", rep and "with repetition" or "without repetition"
end
local function need(m)
  local n, k = whole(m, "n", nil, 0, 100000), whole(m, "k", nil, 0, 100000)
  if not n then error("n fehlt", 0) end
  return n, k or n
end
function X.counting(q)
  q.cmd = "counting"
  local ok, s = pcall(function()
    local m = read(q)
    X.de = m.de
    if m.rest ~= "" then warn("unbekannte Option: " .. m.rest) end
    local w = trim(strip(q.expr))
    if type(m.word) == "string" then
      -- Anordnungen der Buchstaben eines Wortes
      local I, L = {}, {}
      for c in strip(m.word):gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        if c ~= " " then if not I[c] then L[#L + 1] = 0 I[c] = #L end L[I[c]] = L[I[c]] + 1 end
      end
      local n, d = 0, {}
      for _, k in ipairs(L) do n = n + k if k > 1 then d[#d + 1] = k .. "!" end end
      if n == 0 then error("word ist leer", 0) end
      local v = C.arrangements(L)
      if w == "number" then return q.raw and tostring(v) or (function(a, b) return b or a end)(bignum(v)) end
      if w == "formula" then return (#d > 0 and "\\frac{" .. n .. "!}{" .. table.concat(d, "\\cdot ") .. "}" or n .. "!") .. equals(v) end
      error("\\stochCounting mit word: number oder formula", 0)
    end
    local order, rep = bool(m.order, m.k == nil), bool(m.repetition, false)
    local I = type(m.items) == "string" and items(m.items)
    if I and not m.n then m.n = tostring(#I) end
    local n, k = need(m)
    if w == "name" then local a, b = names(order, rep, m.de) return "\\text{" .. a .. ", " .. b .. "}" end
    if w == "list" then
      if not I then I = {} for i = 1, min(n, 26) do I[i] = string.char(64 + i) end end
      local lim = whole(m, "terms", 60, 1, 5000)
      local L, cut = C.list(I, k, order, rep, lim)
      for i, l in ipairs(L) do
        local s = outcome(l, m)
        if not order and #l > 0 then s = rep and s or s:match("^%a+$") and s or "\\{" .. table.concat(l, m.de and ";" or ",") .. "\\}" end
        L[i] = s
      end
      return table.concat(L, ",\\allowbreak\\ ") .. (cut and ",\\ \\dots" or "")
    end
    local v = C.count(n, k, order, rep)
    if w == "number" then return q.raw and tostring(v) or (function(a, b) return b or a end)(bignum(v)) end
    if w == "formula" then
      local g, f = formula(n, k, order, rep)
      local mid = ""
      if order and not rep and k >= 2 and k <= 6 and k <= n then
        local T = {}
        for i = 0, k - 1 do T[#T + 1] = n - i end
        mid = "=" .. table.concat(T, "\\cdot ")
      end
      return g == "0" and "0" or g .. "=" .. f .. mid .. equals(v)
    end
    error("\\stochCounting: '" .. w .. "' unbekannt (number, formula, name, list)", 0)
  end)
  if not ok then warn(tostring(s)) return q.raw and "0" or "\\text{??}" end
  return s
end
function X.space(q)
  q.cmd = "space"
  local ok, s = pcall(function()
    local m = read(q)
    local mo = model(q, m)
    local w = trim(q.expr or "")
    local E
    if w ~= "" then E = mo:event(w) or error("Ereignis '" .. w .. "' nicht lesbar", 0) end
    local T, n, seen = {}, 0, {}
    local lim = whole(m, "terms", 40, 1, 5000)
    for _, l in ipairs(mo.leaves) do
      if not E or mo:holds(E, l) then
        local t = outcome(l.path, m)
        if not seen[t] then seen[t] = true n = n + 1 T[n] = t end
      end
    end
    if q.count then return tostring(n) end
    if n == 0 then return "\\emptyset" end
    if n > lim then T = { table.concat(T, m.de and ";\\allowbreak\\," or ",\\allowbreak\\,", 1, max(1, lim - 1)), "\\dots", T[n] } end
    return "\\{" .. table.concat(T, m.de and ";\\allowbreak\\," or ",\\allowbreak\\,") .. "\\}"
  end)
  if not ok then warn(tostring(s)) return q.count and "0" or "\\text{??}" end
  return s
end
function X.draw_countingtable(q, m, o)
  X.de = m.de
  local n, k = need(m)
  local W, H, w0, h0 = 4.7, 1.35, 3, 0.75
  local digits = 0
  for _, a in ipairs { true, false } do for _, b in ipairs { true, false } do digits = max(digits, #tostring(C.count(n, k, a, b))) end end
  W = max(W, 3.1 + 0.2 * #tostring(n) + 0.1 * #tostring(k) + 0.225 * min(digits, 12))
  local de = m.de
  local order, rep = m.order ~= nil and bool(m.order, true), m.repetition ~= nil and bool(m.repetition, true)
  for i, a in ipairs { true, false } do
    local y = -h0 - (i - 0.5) * H
    o:node("stoch head", { w0 / 2, y }, (names(a, true, de)))
    for j, b in ipairs { true, false } do
      local x = w0 + (j - 0.5) * W
      if i == 1 then o:node("stoch head", { x, -h0 / 2 }, (select(2, names(true, b, de)))) end
      if (m.order ~= nil or m.repetition ~= nil) and (m.order == nil or order == a) and (m.repetition == nil or rep == b) then
        o:emit("\\path[stoch highlight cell, fill=" .. (m.map[1] and strip(m.map[1]) or hue(2)) .. "] " .. o:co { x - W / 2 + 0.05, y + H / 2 - 0.05 } .. " rectangle " .. o:co { x + W / 2 - 0.05, y - H / 2 + 0.05 } .. ";")
      end
      local g, f = formula(n, k, a, b)
      o:node("stoch cell, name=" .. o.name .. "-" .. i .. "-" .. j, { x, y }, "$\\displaystyle " .. (g == "0" and "0" or g .. "=" .. f .. equals(C.count(n, k, a, b), 12)) .. "$")
    end
  end
  o:line("stoch table line", { w0 + W, 0 }, { w0 + W, -h0 - 2 * H })
  o:line("stoch table line", { 0, -h0 - H }, { w0 + 2 * W, -h0 - H })
  o:line("stoch table rule", { w0, 0 }, { w0, -h0 - 2 * H })
  o:line("stoch table rule", { 0, -h0 }, { w0 + 2 * W, -h0 })
  o:rect("stoch table frame", 0, 0, w0 + 2 * W, -h0 - 2 * H)
end
-- Kaestchenmodell: ein Kasten je Stelle mit der Zahl der Moeglichkeiten
function X.draw_boxes(q, m, o)
  X.de = m.de
  local L = items(q.arg)
  if #L == 0 then error("\\stochBoxes{5,4,3} braucht Zahlen", 0) end
  local cap = m.names and list(m.names) or {}
  local con = m.contents and list(m.contents) or {}
  local w = 0.8
  for i, s in ipairs(L) do w = max(w, M.width(s) + 0.4, M.width(cap[i] or "") * 0.85 + 0.05, M.width(con[i] or "") + 0.4) end
  local gap, all = 0.45, true
  for i, s in ipairs(L) do
    local x = (i - 1) * (w + gap)
    o:emit("\\path[stoch box] " .. o:co { x - w / 2, -0.4 } .. " rectangle " .. o:co { x + w / 2, 0.4 } .. ";")
    o:node("stoch box label, name=" .. o.name .. "-" .. i, { x, 0 }, text(strip(con[i] or s)))
    if con[i] then o:node("stoch box count, below", { x, -0.45 }, text(s)) end
    if cap[i] then o:node("stoch caption, above", { x, 0.42 }, strip(cap[i])) end
    if i > 1 then o:node("stoch box label", { x - (w + gap) / 2, con[i] and -0.67 or 0 }, "$\\cdot$") end
    if not s:match("^%d+$") then all = false end
  end
  if bool(m.result, all) then
    if not all then error("result braucht natuerliche Zahlen", 0) end
    o:node("stoch box label, anchor=west", { (#L - 1) * (w + gap) + w / 2 + 0.05, con[1] and -0.67 or 0 }, "$" .. equals(C.product((function() local T = {} for i, s in ipairs(L) do T[i] = tonumber(s) end return T end)())) .. "$")
  end
end

function X.run(q)
  local o = D.output("stoch")
  local ok, why = pcall(function()
    local m = read(q)
    o.name = type(m.name) == "string" and m.name or "stoch"
    local mark = #o.L + 1
    if q.cmd == "outcomes" then       -- dort gehoeren die uebrigen Optionen erst zum Modell
      o:emit("")
      X.draw_outcomes(q, m, o)
      local body = o.L
      o.L = {}
      scope(o, m)
      for _, s in ipairs(body) do if s ~= "" then o:emit(s) end end
    else
      scope(o, m)
      X["draw_" .. q.cmd](q, m, o)
    end
    o:emit("\\end{scope}")
  end)
  if not ok then
    warn(tostring(why))
    o = D.output("stoch")
    o:emit("\\node[red] at (0,0) {??};")
  end
  o:write(q)
end
return X
