-- hhgym-complex-plane.lua -- Gausssche Zahlenebene, Punkte und Zeiger
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   T.plane(C, m, zahlen)      Ebene bereitstellen: die der Umgebung (C.q.scene) oder eine eigene, die
--                              zu den Zahlen { {x, y}, .. } passt; setzt C.V und zeichnet die Achsen
--   C.V: x1, x2, y1, y2, u (cm je Einheit), C.V:p(x, y) -> Punkt in cm
--   T.clip(C, function() .. end)   Zeichnung auf den Ausschnitt beschraenken
--   T.places(m)                Lage der Beschriftungen: place(text, name, ..) fuer T.placed
--   T.placed(C, stil, p, a, side, gap, text), T.along(C, stil, p, q, a, side, gap, text)
--   T.item(C, m, z, i, zeiger) eine Zahl als Punkt oder Zeiger mit allen Zusaetzen
return function(T)
local K, D, B, R, G, Pl, warn = T.K, T.D, T.B, T.R, T.G, T.Pl, T.warn
local fmt, max, min, abs, floor, ceil, cos, sin, rad = K.fmt, math.max, math.min, math.abs, math.floor, math.ceil, math.cos, math.sin, math.rad

local planekeys = "domain;range;width;unit;ticks;im ticks;grid;grid step;angles;angle labels;axes;axis names;unit circle"
T.planekeys = planekeys

local V = {}
V.__index = V
function V:p(x, y) return { x * self.u, y * self.u } end
local function view(x1, x2, y1, y2, u)
  local v = setmetatable({ x1 = x1, x2 = x2, y1 = y1, y2 = y2, u = u }, V)
  v.vectors = ("x=%scm,y=%scm"):format(fmt(u, 6), fmt(u, 6))
  v.code = ("%s,%s,%s,%s,%s"):format(fmt(x1, 6), fmt(x2, 6), fmt(y1, 6), fmt(y2, 6), fmt(u, 6))
  return v
end
-- Ausgabe in Einheiten der Ebene
local function scaled(o, u)
  local co, xy = o.co, o.xy
  function o:co(p) return co(self, { p[1] / u, p[2] / u }) end
  function o:xy(x, y) return xy(self, x / u, y / u) end
end

function T.clip(C, body)
  local o, v = C.o, C.V
  local bb, at = o.bb, o.at
  o.bb = { math.huge, math.huge, -math.huge, -math.huge }
  o:stage(1)
  o:emit("\\begin{scope}")
  o:emit(("\\clip (%s,%s) rectangle (%s,%s);"):format(fmt(v.x1), fmt(v.y1), fmt(v.x2), fmt(v.y2)))
  o:stage(at)
  body()
  o:emit("\\end{scope}")
  o.bb = bb
end

------------------------------------------------------------------------
-- Ausschnitt, Achsen, Gitter
------------------------------------------------------------------------
local function window(pts)                       -- Ausschnitt um den Nullpunkt und die Punkte
  local x1, x2, y1, y2 = 0, 0, 0, 0
  for _, p in ipairs(pts) do x1, x2, y1, y2 = min(x1, p[1]), max(x2, p[1]), min(y1, p[2]), max(y2, p[2]) end
  local s = max(x2 - x1, y2 - y1)
  if s < 1e-12 then return -1, 1, -1, 1 end
  local st = B.nice(s, 5)
  return st * floor(x1 / st - 0.4), st * ceil(x2 / st + 0.4), st * floor(y1 / st - 0.4), st * ceil(y2 / st + 0.4)
end
local function multiples(a, b, st)
  local L = {}
  if st and st > 0 and (b - a) / st < 400 then
    for i = ceil(a / st - 1e-9), floor(b / st + 1e-9) do L[#L + 1] = i * st end
  end
  return L
end
local function ticktext(x, st, lang)
  local d = 0
  while d < 9 and abs(st * 10 ^ d - floor(st * 10 ^ d + 0.5)) > 1e-6 do d = d + 1 end
  local s = string.format("%." .. d .. "f", x)
  if d > 0 then s = s:gsub("0+$", ""):gsub("%.$", "") end
  return lang == "en" and s or (s:gsub("%.", function() return "{,}" end))
end
-- Strahl vom Nullpunkt: wo er den Ausschnitt verlaesst
local function rim(v, w)
  local c, s = cos(rad(w)), sin(rad(w))
  local t = math.huge
  if c > 1e-9 then t = min(t, v.x2 / c) elseif c < -1e-9 then t = min(t, v.x1 / c) end
  if s > 1e-9 then t = min(t, v.y2 / s) elseif s < -1e-9 then t = min(t, v.y1 / s) end
  return t * c, t * s, t
end
local function axisnames(m, names)
  if type(m["axis names"]) ~= "string" then return names end
  if m["axis names"] == "none" then return {} end
  names = {}
  for i, s in ipairs(K.splittop(K.stripbraces(m["axis names"]))) do names[i] = K.stripbraces(s) end
  return names
end
local function imtick(y, st, lang)
  if abs(y - 1) < 1e-9 then return "\\cplxi" elseif abs(y + 1) < 1e-9 then return "-\\cplxi" elseif abs(y) < 1e-9 then return "0" end
  return ticktext(y, st, lang) .. "\\cplxi"
end
-- Achsen als Rahmen mit Zahlen aussen (fuer Farbbilder)
function T.frame(C, m, st)
  local o, v = C.o, C.V
  local a, b = v:p(v.x1, v.y1), v:p(v.x2, v.y2)
  o:rect("cplx axis", a[1], a[2], b[1], b[2])
  for _, x in ipairs(multiples(v.x1, v.x2, st)) do
    local p = v:p(x, v.y1)
    o:line("cplx tick", p, { p[1], p[2] - 0.1 })
    o:node("cplx tick label, anchor=north", { p[1], p[2] - 0.13 }, "$" .. ticktext(x, st, C.lang) .. "$")
  end
  for _, y in ipairs(multiples(v.y1, v.y2, st)) do
    local p = v:p(v.x1, y)
    o:line("cplx tick", p, { p[1] - 0.1, p[2] })
    o:node("cplx tick label, anchor=east", { p[1] - 0.13, p[2] }, "$" .. (m["im ticks"] == "number" and ticktext(y, st, C.lang) or imtick(y, st, C.lang)) .. "$")
  end
  local names = axisnames(m, { "$\\operatorname{Re}$", "$\\operatorname{Im}$" })
  if names[1] then o:node("cplx axis label, anchor=north", { (a[1] + b[1]) / 2, a[2] - 0.45 }, names[1]) end
  if names[2] then o:node("cplx axis label, anchor=south", { a[1], b[2] + 0.05 }, names[2]) end
end
local function axes(C, m)
  local o, v = C.o, C.V
  local function step(value, default)
    if value == nil or value == true or value == "auto" then return default end
    if value == "none" then return nil end
    local s = R.num(value, default)
    if s and s <= 0 then warn("Schrittweite muss positiv sein") return default end
    return s
  end
  local auto = B.nice(0.9 / v.u, 1)                      -- Zahlen mindestens 0.6 cm auseinander
  local st = step(m.ticks, auto)
  local grid = m.grid
  if grid == true or grid == "true" then grid = "cartesian" elseif grid == "none" or grid == "false" then grid = nil end
  local gs = step(m["grid step"], st or auto)
  local inside0 = v.x1 <= 0 and v.x2 >= 0 and v.y1 <= 0 and v.y2 >= 0
  if grid == "cartesian" then
    for _, x in ipairs(multiples(v.x1, v.x2, gs)) do o:line("cplx grid", v:p(x, v.y1), v:p(x, v.y2)) end
    for _, y in ipairs(multiples(v.y1, v.y2, gs)) do o:line("cplx grid", v:p(v.x1, y), v:p(v.x2, y)) end
  elseif grid == "polar" then
    local da = step(m.angles, 30)
    local far = 0
    for _, x in ipairs { v.x1, v.x2 } do for _, y in ipairs { v.y1, v.y2 } do far = max(far, math.sqrt(x * x + y * y)) end end
    T.clip(C, function()
      for _, r in ipairs(multiples(gs, far, gs)) do o:param("cplx grid", function(t) return r * v.u * cos(t), r * v.u * sin(t) end,
        function(t) return -r * v.u * sin(t), r * v.u * cos(t) end, 0, 2 * math.pi, 12) end
      for _, w in ipairs(da and multiples(0, 360 - 1e-6, da) or {}) do o:line("cplx grid", { 0, 0 }, v:p(far * cos(rad(w)), far * sin(rad(w)))) end
    end)
    if K.bool(m["angle labels"], false) and da and inside0 then
      for _, w in ipairs(multiples(0, 360 - 1e-6, da)) do
        local x, y, t = rim(v, w)
        if w % 90 > 1e-6 and t > 0 then
          -- Anker auf der Seite, an der der Strahl hinausgeht
          local side = abs(x - v.x2) < 1e-9 and 0 or abs(x - v.x1) < 1e-9 and 180 or y > 0 and 90 or 270
          local p, anchor = Pl.node(nil, v:p(x, y), side, 0.08)
          o:node("cplx tick label, anchor=" .. anchor, p, "$" .. G.angletex(G.real(math.tointeger(w) or w), C.st) .. "$")
        end
      end
    end
  elseif grid then warn("grid: cartesian, polar oder none, nicht " .. tostring(grid)) end
  if m.axes == "frame" then return T.frame(C, m, st) end
  if m.axes and not K.bool(m.axes, true) then return end
  local ox, oy = max(v.x1, min(v.x2, 0)), max(v.y1, min(v.y2, 0))
  local e = 0.35
  local a, b, c, d = v:p(v.x1, oy), v:p(v.x2, oy), v:p(ox, v.y1), v:p(ox, v.y2)
  o:line("cplx axis,cplx axis arrow", a, { b[1] + e, b[2] })
  o:line("cplx axis,cplx axis arrow", c, { d[1], d[2] + e })
  local names = axisnames(m, { "$\\operatorname{Re}$", "$\\operatorname{Im}$" })
  if names[1] then o:node("cplx axis label, anchor=west", { b[1] + e, b[2] }, names[1]) end
  if names[2] then o:node("cplx axis label, anchor=south", { d[1], d[2] + e }, names[2]) end
  local plain = m["im ticks"] == "number"
  for _, x in ipairs(multiples(v.x1, v.x2, st)) do
    if abs(x - ox) > 1e-9 then
      local p = v:p(x, oy)
      o:line("cplx tick", { p[1], p[2] - 0.07 }, { p[1], p[2] + 0.07 })
      o:node("cplx tick label, anchor=north", { p[1], p[2] - 0.1 }, "$" .. ticktext(x, st, C.lang) .. "$")
    end
  end
  for _, y in ipairs(multiples(v.y1, v.y2, st)) do
    if abs(y - oy) > 1e-9 then
      local p = v:p(ox, y)
      local s = plain and ticktext(y, st, C.lang) or imtick(y, st, C.lang)
      o:line("cplx tick", { p[1] - 0.07, p[2] }, { p[1] + 0.07, p[2] })
      o:node("cplx tick label, anchor=east", { p[1] - 0.1, p[2] }, "$" .. s .. "$")
    end
  end
end
local function unitcircle(C)
  local u = C.V.u
  T.clip(C, function()
    C.o:param("cplx unit circle", function(t) return u * cos(t), u * sin(t) end, function(t) return -u * sin(t), u * cos(t) end, 0, 2 * math.pi, 12)
  end)
end

T.unitcircle, T.multiples, T.ticktext, T.imtick = unitcircle, multiples, ticktext, imtick

function T.plane(C, m, pts)
  local scene = C.q.scene
  if scene then
    local w = {}
    for s in scene:gmatch("[^,]+") do w[#w + 1] = tonumber(s) end
    C.V = view(w[1], w[2], w[3], w[4], w[5])
    scaled(C.o, C.V.u)
    for k in planekeys:gmatch("[^;]+") do
      if m[k] then warn("Option " .. k .. " gehoert zur Umgebung complexplane und wirkt hier nicht") end
    end
    return
  end
  local x1, x2, y1, y2
  if pts then
    if m["unit circle"] then pts[#pts + 1] = { 1, 1 }; pts[#pts + 1] = { -1, -1 } end
    x1, x2, y1, y2 = window(pts)
  else x1, x2, y1, y2 = -4, 4, -4, 4 end
  local function span(v, a, b, key)
    if v == nil then return a, b end
    local c, d = R.range(v)
    if not c or c >= d then warn(key .. ": Bereich wie -2:5 erwartet, nicht " .. tostring(v)) return a, b end
    return c, d
  end
  x1, x2 = span(m.domain, x1, x2, "domain")
  y1, y2 = span(m.range, y1, y2, "range")
  local u
  if m.unit then u = Pl.length(m.unit) or R.num(m.unit)
  elseif m.width then u = (Pl.length(m.width) or 6) / (x2 - x1)
  else u = min(6 / (x2 - x1), 6 / (y2 - y1)) end
  if not u or u <= 0 then warn("unit und width muessen positive Laengen sein") u = 1 end
  C.V = view(x1, x2, y1, y2, u)
  scaled(C.o, u)
  axes(C, m)
  if m["unit circle"] and K.bool(m["unit circle"], true) then unitcircle(C) end
end

------------------------------------------------------------------------
-- Beschriftungen
------------------------------------------------------------------------
function T.places(m)
  local P = Pl.read(m.pos, m.dist, warn)
  m.places = P
  return function(...) return P and P:label(...) end
end
function T.placed(C, style, p, a, side, gap, s)
  local q, anchor = Pl.node(a, p, side, gap)
  C.o:node(style .. ", anchor=" .. anchor, q, s)
end
function T.along(C, style, p, q, a, side, gap, s)
  local n, anchor = Pl.curve(a, { p, q }, 0.5, side, gap)
  C.o:node(style .. ", anchor=" .. anchor, n, s)
end

------------------------------------------------------------------------
-- Punkte und Zeiger
------------------------------------------------------------------------
local itemkeys = "label;form;from;components;modulus;angle;angle radius;color;series;pos;dist"
function T.item(C, m, z, i, pointer, place, single, from)
  local o, v, st = C.o, C.V, C.st
  local x, y = G.xy(z)
  local fx, fy = 0, 0
  if from then fx, fy = G.xy(from) end
  local A, E = v:p(fx, fy), v:p(fx + x, fy + y)
  local k = (floor(R.num(m.series, 1)) + i - 2) % 6 + 1
  local color = type(m.color) == "string" and "color=" .. m.color or "cplx series " .. k
  local zero = G.iszero(z)
  local r, deg = G.polar(z)
  local w = deg and G.rvalue(G.angle(deg, st.positive)) or 0
  local name = z.name and T.nametex(z.name)
  local key = z.name or tostring(i)
  local at = 4 * (i - 1)
  local function at_(what, text, ...) return place(text, what, key .. "-" .. what, ...) end
  -- Real- und Imaginaerteil
  o:stage(at + 2)
  if m.components and m.components ~= "false" and not zero then
    local foot, head = { E[1], A[2] }, { A[1], E[2] }
    if abs(y) > 1e-12 then o:line("cplx component", foot, E) end
    if abs(x) > 1e-12 then o:line("cplx component", from and A or head, from and foot or E) end
    local both = abs(x) > 1e-12 and abs(y) > 1e-12
    local s1, e1 = G.rtex(z.re, st, z.dec)
    local s2, e2 = G.rtex(z.im, st, z.dec)
    local a = T.caption(m.components, name and "\\operatorname{Re}" .. (z.name:match("^%a$") and " " or "(") .. name .. (z.name:match("^%a$") and "" or ")"), s1, e1)
    local b = T.caption(m.components, name and "\\operatorname{Im}" .. (z.name:match("^%a$") and " " or "(") .. name .. (z.name:match("^%a$") and "" or ")"), s2, e2)
    if m.components ~= true and not ({ name = 1, value = 1, both = 1, none = 1, ["true"] = 1 })[m.components] then   -- eigene Texte {a,b}
      local L = K.splittop(K.stripbraces(m.components))
      a, b = L[1] and K.stripbraces(L[1]), L[2] and K.stripbraces(L[2])
    end
    if both then
      if a then
        if from then T.along(C, "cplx label", A, foot, at_("re", a), y > 0 and "below" or "above", 0.08, a)
        else T.along(C, "cplx label", head, E, at_("re", a), y > 0 and "above" or "below", 0.08, a) end
      end
      if b then T.along(C, "cplx label", foot, E, at_("im", b), x > 0 and "right" or "left", 0.08, b) end
    end
  end
  -- Betrag
  o:stage(at + 3)
  if m.modulus and m.modulus ~= "false" and not zero then
    if not pointer then o:line("cplx modulus," .. color, A, E) end
    local s, e = G.rtex(r, st, z.dec)
    s = T.caption(m.modulus, name and "|" .. name .. "|", s, e)
    -- auf der Seite, auf der der Winkelbogen nicht liegt
    if s then T.along(C, "cplx label," .. color, A, E, at_("r", s), Pl.side(w + (w >= 0 and 90 or -90)), 0.1, s) end
  end
  -- Winkel
  o:stage(at + 4)
  if m.angle and m.angle ~= "false" and not zero then
    local len = R.num(r.x or G.rvalue(r)) * v.u
    local q = m["angle radius"] and (Pl.length(m["angle radius"]) or 0.7) or min(0.7, 0.45 * len) + 0.22 * (i - 1)
    if from then o:line("cplx component", A, { A[1] + q + 0.3, A[2] }) end
    if abs(w) > 0.01 then
      o:param("cplx angle," .. color, function(t) return A[1] + q * cos(t), A[2] + q * sin(t) end,
        function(t) return -q * sin(t), q * cos(t) end, 0, rad(w), max(2, ceil(abs(w) / 45)))
    end
    local s, e = G.angletex(deg, st)
    s = T.caption(m.angle, single and "\\varphi" or name and "\\varphi_{" .. name .. "}", s, e)
    if s then
      local h = w / 2
      -- knapp unter der Achse stehen deren Zahlen, dort weicht der Winkel nach oben aus
      if w < 0 and w >= -90 then h = 0 end
      T.placed(C, "cplx label," .. color, { A[1] + q * cos(rad(h)), A[2] + q * sin(rad(h)) }, at_("phi", s), w < 0 and h == 0 and 45 or h, 0.08, s)
    end
  end
  -- Zeiger oder Punkt
  o:stage(at + 1)
  if pointer and not zero then o:line("cplx pointer,cplx pointer " .. k .. "," .. color, A, E)
  else o:node("cplx point," .. color, E, "") end
  local value, exact = T.form(z, st, m.form)
  local s = m.label
  if s == nil then s = true end
  s = T.caption(s, name, value, exact)
  if s then T.placed(C, "cplx label," .. color, E, place(s, z.src, tostring(i)), zero and "below left" or w, 0.12, s) end
  o:coordinate(C.name .. "-" .. (z.name or i), E)
end

local function draw(pointer)
  return function(_, m, C, a)
    local L = T.numbers(a[1], C.names)
    local from = m.from and T.number(m.from, C.names)
    local fx, fy = 0, 0
    if from then fx, fy = G.xy(from) end
    local pts = { { fx, fy } }
    for i, z in ipairs(L) do local x, y = G.xy(z) pts[i + 1] = { fx + x, fy + y } end
    T.plane(C, m, pts)
    local place = T.places(m)
    for i, z in ipairs(L) do T.item(C, m, z, i, pointer, place, #L == 1, from) end
  end
end
T.known.complexplane = planekeys
T.cmd.complexplane = function(_, m, C) T.plane(C, m) end
T.known.cplxPoint = planekeys .. ";" .. itemkeys:gsub("from;", "")
T.known.cplxPointer = planekeys .. ";" .. itemkeys
T.cmd.cplxPoint, T.cmd.cplxPointer = draw(false), draw(true)
end
