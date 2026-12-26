-- hhgym-numerics-plot.lua -- Koordinatensysteme mit Ausschnitt fuer hhgym-numerics
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   V = T.view(x1, x2, y1, y2, X, Y, w, h)   Fenster [x1,x2] x [y1,y2] auf das Rechteck mit der
--                                            linken unteren Ecke (X, Y), Breite w, Hoehe h in cm
--   V:p(x, y)                                Punkt in cm (weit ausserhalb: begrenzt)
--   T.axes(C, V, opts)                       Achsen, Teilstriche, Zahlen, Gitter
--   T.graph(C, V, f, stil)                   Graph, mit Luecken bei Polen und Definitionsluecken
--   T.graphlabel(C, V, f, text, angaben)     Name des Graphen, angaben aus T.places
--   T.errorplot(C, m, L, a)                  Fehler mehrerer Verfahren, senkrecht Zehnerpotenzen
--   T.frame(C, m, x1, x2, ys, o)             Fenster aus den Optionen T.look, sonst passend zu den Werten
--                                            ys, mit Achsen; o: w, h, zero, xname, yname, tight, square,
--                                            defer (Achsen erst mit V.axes())
--   T.curve(C, V, stil, punkte)              Linienzug durch {x, y}, Luecken bei nicht endlichen Werten
--   T.legends(C, V, m, texte, marken)        Legende rechts neben dem Bild, wenn verlangt oder mehrzeilig
--   T.clip(C, V, function() .. end)          Zeichnung auf das Fenster beschraenken
return function(T)
local K, D, B, R, warn = T.K, T.D, T.B, T.R, T.warn
local Pl = require("hhgym-base-place")
local fmt, max, min, abs, floor, ceil = K.fmt, math.max, math.min, math.abs, math.floor, math.ceil

local V = {}
V.__index = V
function T.view(x1, x2, y1, y2, X, Y, w, h)
  return setmetatable({ x1 = x1, x2 = x2, y1 = y1, y2 = y2, X = X, Y = Y, w = w, h = h, sx = w / (x2 - x1), sy = h / (y2 - y1) }, V)
end
local function lim(v, a, b) return v ~= v and a or max(a, min(b, v)) end
function V:p(x, y)
  return { lim(self.X + (x - self.x1) * self.sx, self.X - 30, self.X + self.w + 30), lim(self.Y + (y - self.y1) * self.sy, self.Y - 30, self.Y + self.h + 30) }
end
function V:inside(x, y, e)
  e = e or 1e-9
  local dx, dy = e * (self.x2 - self.x1), e * (self.y2 - self.y1)
  return x >= self.x1 - dx and x <= self.x2 + dx and (not y or y >= self.y1 - dy and y <= self.y2 + dy)
end
function T.clip(C, v, body)
  local o = C.o
  local bb = o.bb
  o.bb = { math.huge, math.huge, -math.huge, -math.huge }
  local at = o.at
  o:stage(1)
  o:emit("\\begin{scope}")
  o:emit(("\\clip (%s,%s) rectangle (%s,%s);"):format(fmt(v.X), fmt(v.Y), fmt(v.X + v.w), fmt(v.Y + v.h)))
  o:stage(at)
  body()
  o:emit("\\end{scope}")
  o.bb = bb
end

local function ticks(a, b, st)
  local L = {}
  if st and st > 0 and (b - a) / st < 400 then
    for i = ceil(a / st - 1e-9), floor(b / st + 1e-9) do L[#L + 1] = i * st end
  end
  return L
end
local function ticklabel(x, st, lang)
  local d = max(0, -floor(math.log(st, 10) + 1e-9))
  while d < 9 and abs(st * 10 ^ d - floor(st * 10 ^ d + 0.5)) > 1e-6 do d = d + 1 end
  local s = string.format("%." .. min(d, 9) .. "f", x)
  return lang == "en" and s or (s:gsub("%.", function() return "{,}" end))
end
T.ticklabel = ticklabel
-- a: xticks, yticks (auto|none|Zahl), grid, labels, free(X, unten) -> darf dort eine Zahl stehen?
function T.axes(C, v, a)
  local o = C.o
  local function step(value, span, len, dist)
    if value == "none" then return nil end
    return value and value ~= true and value ~= "auto" and T.number(value) or B.nice(span, max(2, floor(len / dist)))
  end
  local tx, ty = step(a.xticks, v.x2 - v.x1, v.w, 1), step(a.yticks, v.y2 - v.y1, v.h, 0.9)
  local ox = v:inside(0) and 0 or v.x1                         -- Lage der y-Achse
  local oy = (v.y1 <= 0 and v.y2 >= 0) and 0 or v.y1
  if a.grid then
    for _, x in ipairs(ticks(v.x1, v.x2, tx)) do o:line("num grid", v:p(x, v.y1), v:p(x, v.y2)) end
    for _, y in ipairs(ticks(v.y1, v.y2, ty)) do o:line("num grid", v:p(v.x1, y), v:p(v.x2, y)) end
  end
  local e = a.arrows == false and 0 or 0.35
  local A, O2 = v:p(v.x1, oy), v:p(v.x2, oy)
  o:line("num axis" .. (e > 0 and ",num axis arrow" or ""), A, { O2[1] + e, O2[2] })
  local U, W = v:p(ox, v.y1), v:p(ox, v.y2)
  if a.yaxis ~= false then o:line("num axis" .. (e > 0 and ",num axis arrow" or ""), U, { W[1], W[2] + e }) end
  if e > 0 then
    o:node("num axis label, anchor=west", { O2[1] + e, O2[2] }, a.xname or "$x$")
    if a.yaxis ~= false then o:node("num axis label, anchor=south", { W[1], W[2] + e }, a.yname or "$y$") end
  end
  for _, x in ipairs(ticks(v.x1, v.x2, tx)) do
    local p = v:p(x, oy)
    if abs(x - ox) > 1e-9 * (v.x2 - v.x1) or a.yaxis == false then
      o:line("num tick", { p[1], p[2] - 0.07 }, { p[1], p[2] + 0.07 })
      if not a.free or a.free(p[1]) then
        o:node("num tick label, anchor=north", { p[1], p[2] - 0.1 }, "$" .. ticklabel(x, tx, C.lang) .. "$")
      end
    end
  end
  if a.yaxis ~= false then
    for _, y in ipairs(ticks(v.y1, v.y2, ty)) do
      local p = v:p(ox, y)
      if abs(y - oy) > 1e-9 * (v.y2 - v.y1) then
        o:line("num tick", { p[1] - 0.07, p[2] }, { p[1] + 0.07, p[2] })
        o:node("num tick label, anchor=east", { p[1] - 0.1, p[2] }, "$" .. ticklabel(y, ty, C.lang) .. "$")
      end
    end
  end
  return ox, oy
end

-- Graph: Stuecke, auf denen f definiert ist; Pole trennen
function T.graph(C, v, f, style)
  local lo, hi = v.y1 - 1.5 * (v.y2 - v.y1), v.y2 + 1.5 * (v.y2 - v.y1)
  local function g(x)
    local y = f(x)
    if type(y) ~= "number" or y ~= y then return nil end
    return max(lo, min(hi, y))
  end
  local n = 480
  local st = (v.x2 - v.x1) / n
  local function edge(a, b)                     -- g(a) definiert, g(b) nicht: Rand suchen
    for _ = 1, 40 do
      local m = (a + b) / 2
      if g(m) then a = m else b = m end
    end
    return a
  end
  local pieces, run, prev = {}, nil, nil
  local function put(x, y) run = run or {} run[#run + 1] = { x, y } end
  local function stop() if run and #run > 1 then pieces[#pieces + 1] = run end run = nil end
  for i = 0, n do
    local x = v.x1 + i * st
    local y = g(x)
    if y then
      if prev == nil and i > 0 then local e = edge(x, x - st) put(e, g(e))
      elseif prev and (prev == lo and y == hi or prev == hi and y == lo) then stop() end
      put(x, y)
    elseif prev then
      local e = edge(x - st, x)
      put(e, g(e))
      stop()
    end
    prev = y
  end
  stop()
  -- jeden dritten Punkt verwenden, Tangenten aus den Nachbarn (Hermite); Knicke bleiben fast genau
  for _, r in ipairs(pieces) do
    local L, k = {}, #r
    local function slope(i)
      local a, b = r[max(1, i - 1)], r[min(k, i + 1)]
      return (b[2] - a[2]) / (b[1] - a[1])
    end
    local i = 1
    L[1] = v:p(r[1][1], r[1][2])
    while i < k do
      local j = min(k, i + 3)
      local s = (r[j][2] - r[i][2]) / (r[j][1] - r[i][1])
      local u, w = slope(i), slope(j)
      local mid = r[min(k, i + 1)]
      local bent = abs(mid[2] - (r[i][2] + s * (mid[1] - r[i][1]))) * v.sy > 0.05 or r[i][1] == r[1][1] or j == k
      if bent then                                             -- Raender, Knicke, enge Boegen: Strecken
        for l = i + 1, j do L[#L + 1] = v:p(r[l][1], r[l][2]) end
      else
        local h = (r[j][1] - r[i][1]) / 3
        local p, q, e = v:p(r[i][1] + h, r[i][2] + h * u), v:p(r[j][1] - h, r[j][2] - h * w), v:p(r[j][1], r[j][2])
        L[#L + 1] = { p[1], p[2], q[1], q[2], e[1], e[2] }
      end
      i = j
    end
    C.o:run(style, L)
  end
  return pieces
end

-- Name eines Graphen; a: Angaben aus T.places. Eine Zahl ist die Stelle auf dem gezeichneten
-- Graphen (0 bis 1 der Laenge), x=2.5 die Stelle auf der x-Achse
function T.graphlabel(C, V, f, s, a)
  local finite = function(x) return type(x) == "number" and x == x and abs(x) < math.huge end
  local n, w = 400, V.x2 - V.x1
  if a and a.at then
    local L, open = {}, false
    for i = 0, n do
      local x = V.x1 + w * i / n
      local y = f(x)
      if finite(y) and y >= V.y1 and y <= V.y2 then
        L[#L + 1] = V:p(x, y)
        L[#L].gap = not open
        open = true
      else open = false end
    end
    if #L > 0 then
      local p, anchor = Pl.curve(a, L, 0.5, nil, 0.12)
      C.o:node("num graph label, anchor=" .. anchor, p, s)
    end
    return
  end
  local x = a and a.x
  if not x then                                            -- letzte Stelle des Graphen im Fenster
    for i = 200, 0, -1 do
      local t = V.x1 + w * i / 200
      local y = f(t)
      if finite(y) and y > V.y1 and y < V.y2 then x = t break end
    end
    x = x or V.x2
  end
  local y = f(x)
  if not finite(y) then return end
  if a and a.x then
    local l, r = f(x - w / 1000), f(x + w / 1000)
    if finite(l) and finite(r) then
      local p, anchor = Pl.curve({ at = 0.5, side = a.side, dist = a.dist }, { V:p(x - w / 1000, l), V:p(x + w / 1000, r) }, 0.5, nil, 0.12)
      C.o:node("num graph label, anchor=" .. anchor, p, s)
      return
    end
  end
  T.placed(C, "num graph label", V:p(x, y), a, y > (V.y1 + V.y2) / 2 and x > V.x1 + 0.6 * w and "above" or "right", 0.12, s)
end

-- Zeile einer Legende: Strich im Stil, darauf eine Marke, daneben der Text
function T.legend(C, p, style, text, mark)
  C.o:line(style, p, { p[1] + 0.7, p[2] })
  if mark then C.o:node(mark, { p[1] + 0.35, p[2] }) end
  C.o:node("num compare label, anchor=west", { p[1] + 0.8, p[2] }, text)
end

-- Fehlerdiagramm mit Zehnerpotenzen; L: { {name=, pts={ {x, lg Fehler}, .. }}, .. }
-- a: hi, lo, least (Bereich, kleinster Exponent), x1, x2, ticks { {x, text}, .. }, xname, yname
function T.errorplot(C, m, L, a)
  local o = C.o
  local w, h = R.num(m.width, 7), R.num(m.height, 5)
  local hi, lo = a.hi, a.lo
  hi, lo = ceil(max(hi, 0) + 1e-9), floor(lo - 1e-9)
  if m.smallest then lo = a.least end
  for _, l in ipairs(L) do for _, p in ipairs(l.pts) do if p[2] < lo then lo = max(a.least, floor(max(p[2], a.least))) end end end
  local V = T.view(a.x1, a.x2, lo, hi, 0, 0, w, h)
  local st = max(1, ceil((hi - lo) / 8))
  local grid = K.bool(m.grid, true)
  for y = lo, hi, st do
    local p = V:p(a.x1, y)
    if grid then o:line("num grid", p, V:p(a.x2, y)) end
    o:line("num tick", { p[1] - 0.07, p[2] }, { p[1] + 0.07, p[2] })
    o:node("num tick label, anchor=east", { p[1] - 0.1, p[2] }, y == 0 and "$1$" or "$10^{" .. y .. "}$")
  end
  local X = a.ticks
  if not X then
    X = {}
    for x = a.x1, a.x2, max(1, ceil((a.x2 - a.x1) / 12)) do X[#X + 1] = { x, x } end
  end
  for _, t in ipairs(X) do
    local x = t[1]
    local p = V:p(x, lo)
    if grid then o:line("num grid", p, V:p(x, hi)) end
    o:line("num tick", { p[1], p[2] - 0.07 }, { p[1], p[2] + 0.07 })
    o:node("num tick label, anchor=north", { p[1], p[2] - 0.1 }, "$" .. t[2] .. "$")
  end
  o:line("num axis,num axis arrow", { 0, 0 }, { w + 0.4, 0 })
  o:line("num axis,num axis arrow", { 0, 0 }, { 0, h + 0.4 })
  o:node("num axis label, anchor=west", { w + 0.4, 0 }, a.xname)
  o:node("num axis label, anchor=south", { 0, h + 0.4 }, a.yname)
  for i, l in ipairs(L) do
    local c = (i - 1) % 6 + 1
    o:stage(i)
    local Q = {}
    for _, p in ipairs(l.pts) do
      if p[2] >= lo then Q[#Q + 1] = V:p(p[1], p[2])
      else                                                  -- Fehler unter dem Rand: Linie bis zum Rand
        Q[#Q + 1] = V:p(p[1], lo) Q.cut = true
        break
      end
    end
    if #Q > 1 then o:poly("num compare,num compare " .. c, Q) end
    for k, p in ipairs(Q) do if not (Q.cut and k == #Q) then o:node("num compare mark,num compare mark " .. c, p) end end
    if K.bool(m.labels, true) then                          -- Legende rechts
      T.legend(C, { w + 1, h - 0.2 - (i - 1) * 0.55 }, "num compare,num compare " .. c, l.name, "num compare mark,num compare mark " .. c)
    end
  end
end

T.look = "domain;range;width;height;ticks;y ticks;grid"
function T.frame(C, m, x1, x2, ys, a)
  a = a or {}
  local u, v = R.range(m.domain, T.number)
  if u and u ~= v then x1, x2 = min(u, v), max(u, v) end
  local y1, y2 = R.range(m.range, T.number)
  if y1 and y1 ~= y2 then y1, y2 = min(y1, y2), max(y1, y2)
  else
    y1, y2 = math.huge, -math.huge
    for _, y in ipairs(ys) do if T.finite(y) then y1, y2 = min(y1, y), max(y2, y) end end
    if y1 > y2 then y1, y2 = 0, 1 end
    if a.zero then y1, y2 = min(y1, 0), max(y2, 0) end
    if y2 - y1 < 1e-9 * max(1, abs(y1)) then y1, y2 = y1 - 0.5, y2 + 0.5 end
    local d = y2 - y1
    if y1 > 0 and y1 < 0.6 * d then y1 = 0 elseif y1 ~= 0 then y1 = y1 - (a.tight and 0 or 0.08 * d) end
    if y2 < 0 and -y2 < 0.6 * d then y2 = 0 elseif y2 ~= 0 then y2 = y2 + (a.tight and 0 or 0.08 * d) end
  end
  local w = max(1, R.num(m.width, a.w or 8))
  local h = max(1, R.num(m.height, a.square and min(12, w * (y2 - y1) / (x2 - x1)) or a.h or 5))
  local W = T.view(x1, x2, y1, y2, a.X or 0, a.Y or 0, w, h)
  function W.axes()                                         -- mit a.defer erst nach den Flaechen aufrufen
    C.o:stage(1)
    T.axes(C, W, { xticks = m.ticks, yticks = m["y ticks"], grid = K.bool(m.grid, a.grid or false), xname = a.xname, yname = a.yname, free = a.free })
  end
  W.ox, W.oy = W:inside(0) and 0 or x1, (y1 <= 0 and y2 >= 0) and 0 or y1
  if not a.defer then W.axes() end
  W.low = min(W.Y, W:p(W.x1, W.oy)[2] - 0.45)                -- darunter ist Platz fuer Text
  return W
end
function T.curve(C, v, style, pts, close)
  local Q = {}
  local function put() if #Q > 1 then C.o:poly(style, Q, close) end Q = {} end
  for _, p in ipairs(pts) do
    if T.finite(p[1]) and T.finite(p[2]) then
      local q = v:p(p[1], p[2])
      local l = Q[#Q]
      if not l or abs(l[1] - q[1]) + abs(l[2] - q[2]) > 1e-4 then Q[#Q + 1] = q end
    else put() end
  end
  put()
end
-- L: { {stil, text, marke}, .. }; m.legend: true, false oder automatisch, m.names: eigene Texte
function T.legends(C, v, m, L, auto)
  if auto == nil then auto = #L > 1 end
  if not K.bool(m.legend, auto) then return end
  local names = T.list(m.names)
  for i, l in ipairs(L) do
    C.o:stage(l.stage or 1)
    T.legend(C, { v.X + v.w + 0.9, v.Y + v.h - 0.1 - (i - 1) * 0.55 }, l[1], names[i] or l[2], l[3])
  end
end
function T.comparestyle(i) local c = (i - 1) % 6 + 1 return "num compare,num compare " .. c, "num compare mark,num compare mark " .. c end

-- Platz fuer Beschriftungen auf einer Achse: belegte Abschnitte merken
function T.slots()
  local S = {}
  return function(x, w, dry)
    for _, s in ipairs(S) do if abs(s[1] - x) < (s[2] + w) / 2 then return false end end
    if not dry then S[#S + 1] = { x, w } end
    return true
  end
end
end
