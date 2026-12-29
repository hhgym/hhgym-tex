-- hhgym-waves-modes.lua -- Bibliothek modes: Eigenschwingungen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Beschreibung: resonator = string | pipe | bar (entlang der x-Achse von 0 bis length)
--               resonator = membrane | plate (in der Ebene, Mitte im Ursprung)
-- o.nth(n) liefert dieselbe Anordnung in der n-ten Eigenschwingung, o.ratio(n) = f_n/f_1.
-- Flaechen sind Wellenfelder wie in der Bibliothek tank (o.field, o.U) mit
-- o.inside(x,y), o.shape(x,y), o.radius oder o.size.
return function(T)
if not T.tank then require("hhgym-waves-tank")(T) end
local K, D, W, R, N = T.K, T.D, T.W, T.R, require("hhgym-cas-num")
local M = require("hhgym-waves-calc-modes")
local X = T.tank
local warn, num, fmt, quantity = R.warn, R.num, K.fmt, T.quantity
local pi, sin, cos, sqrt, abs, atan = math.pi, math.sin, math.cos, math.sqrt, math.abs, math.atan
local max, min, floor, ceil = math.max, math.min, math.floor, math.ceil
local sty, timeof, cmd = T.sty, T.timeof, T.cmd

for key in pairs(D.set("resonator;mode;length;ends;quantity;amplitudes;pluck;count;line density;temperature;" ..
  "radius;size;edge;poisson;thickness;modulus;density;fundamental;mix;rotation")) do T.known[key] = true end

------------------------------------------------------------------------
-- 1. Saite, Luftsaeule, Stab
------------------------------------------------------------------------
-- Enden als Paar; geschlossen = festgehalten, offen = frei (Auslenkung der Teilchen)
local endnames = { fixed = "fixed", closed = "fixed", clamped = "fixed", free = "free", open = "free",
  supported = "supported" }
local function endsof(v, kind)
  local def = { string = "fixed", pipe = "open", bar = "free" }
  v = v and v ~= true and K.stripbraces(tostring(v)) or def[kind]
  if v == "stopped" or v == "mixed" then v = "closed,open" elseif v == "cantilever" then v = "clamped,free" end
  local L = K.splittop(v)
  local a, b = endnames[K.trim(L[1])], endnames[K.trim(L[2] or L[1])]
  if not a or not b then warn("ends=" .. v .. " unbekannt") return "fixed", "fixed" end
  if kind ~= "bar" and (a == "supported" or b == "supported") then
    warn("ends=supported gibt es nur beim Stab") return "fixed", "fixed" end
  return a, b
end

-- stehende Welle A X(x) cos(wt) aus zwei laufenden Wellen; Enden bei a und b
local function standing(A, a, b, le, re, n, c)
  local q = le == re and 2 * n or 2 * n - 1          -- Viertelwellen
  local k = q * pi / 2 / (b - a)
  -- u = 2 (A/2) sin(k(x-b)) cos(wt) bzw. cos(k(x-b)) cos(wt); Vorzeichen: links steigend oder positiv
  local phi, sg = -k * b + (re == "fixed" and 0 or pi / 2), 1
  local x = re == "fixed" and (le == "fixed" and cos(k * (a - b)) or sin(k * (a - b))) or
    (le == "fixed" and -sin(k * (a - b)) or cos(k * (a - b)))
  if x < 0 then sg = -1 end
  local o = W.harmonic({ A = sg * A / 2, k = k, w = k * c, phi = phi })
  return W.sum({ o, W.reflect(o, b, re == "fixed" and -1 or 1) }), k
end

local function linear(m, kind)
  local A, L = quantity(m.amplitude, 1), quantity(m.length, 6)
  local le, re = endsof(m.ends, kind)
  local list = R.list(m.mode or "1")
  local n = max(1, floor((list[1] or 1) + 0.5))
  local o, freq
  if kind == "bar" then
    local nm = { fixed = "clamped", free = "free", supported = "supported" }
    local h, E, rho = quantity(m.thickness), quantity(m.modulus), quantity(m.density)
    local one = M.bar(nm[le], nm[re], 1).beta
    local f1 = quantity(m.fundamental) or quantity(m.frequency)
    if not f1 and h and E and rho then f1 = one ^ 2 / (2 * pi * L * L) * h * sqrt(E / (12 * rho)) end
    f1 = f1 or 1
    local cache = {}
    local function mode(i) cache[i] = cache[i] or M.bar(nm[le], nm[re], i) return cache[i] end
    freq = function(i) return f1 * (mode(i).beta / one) ^ 2 end
    local B, w = mode(n), 2 * pi * freq(n)
    o = { kind = "mode", A = A, w = w, dir = 1, hx = L / 24 / n, ht = 1 / freq(n) / 12,
      breaksx = function() return {} end, breakst = function() return {} end }
    function o.f(x, t) return A * B.X(x / L) * cos(w * t) end
    function o.psi(x, t) local z = A * B.X(x / L) return z * sin(w * t), z * cos(w * t) end
  else
    -- Schallgeschwindigkeit aus der Temperatur, auf der Saite aus Spannkraft und Massenbelag
    local c = quantity(m.speed)
    if kind == "pipe" then
      c = c or m.temperature and 331.3 * sqrt(1 + num(m.temperature, 20) / 273.15) or 343.2
    elseif m.tension and m["line density"] then c = sqrt(quantity(m.tension, 1) / quantity(m["line density"], 1)) end
    -- Muendungskorrektur 0,61 r an offenen Enden
    local a, b, e = 0, L, kind == "pipe" and 0.61 * quantity(m.radius, 0) or 0
    if le == "free" then a = -e end
    if re == "free" then b = L + e end
    local q1 = le == re and 2 or 1
    local f1 = quantity(m.fundamental) or quantity(m.frequency)
    if f1 then c = f1 * 4 * (b - a) / q1 end
    c = c or 1
    freq = function(i) return (le == re and 2 * i or 2 * i - 1) * c / (4 * (b - a)) end
    local pressure = kind == "pipe" and m.quantity == "pressure"
    local function one(i, amp)
      if not pressure then return (standing(amp, a, b, le, re, i, c)) end
      -- Druck: Knoten und Baeuche vertauscht (ohne Vorzeichen von -du/dx)
      return (standing(amp, a, b, le == "fixed" and "free" or "fixed", re == "fixed" and "free" or "fixed", i, c))
    end
    local am = R.list(m.amplitudes, quantity)
    if m.pluck then
      -- an der Stelle p gezupft: Dreieck der Hoehe A als Fourier-Reihe
      if le ~= "fixed" or re ~= "fixed" then warn("pluck braucht zwei feste Enden") end
      local p = max(0.01, min(0.99, num(m.pluck, 0.5)))
      list, am = {}, {}
      for i = 1, max(1, floor(num(m.count, 40))) do
        local z = 2 * A * sin(i * pi * p) / (i * i * pi * pi * p * (1 - p))
        if abs(z) > 1e-9 then list[#list + 1], am[#am + 1] = i, z end
      end
    end
    if #list > 1 then
      local P = {}
      for i, j in ipairs(list) do P[i] = one(max(1, floor(j + 0.5)), am[i] or A) end
      o = W.sum(P)
      o.w = 2 * pi * freq(1)
      o.A = A
    else
      o = one(n, am[1] or A)
      o.A = abs(am[1] or A)
    end
    o.pressure = pressure
  end
  o.linear, o.resonator, o.length, o.left, o.right, o.n = true, kind, L, le, re, n
  o.xmin, o.xmax, o.several = 0, L, #list > 1
  function o.freq(i) return freq(i) end
  function o.ratio(i) return freq(i) / freq(1) end
  function o.nth(i)
    local z = {}
    for k, v in pairs(m) do z[k] = v end
    z.mode, z.pluck = tostring(i), nil
    return linear(z, kind)
  end
  function o.values(key)
    local k, i = key:match("^(%a+)%s+(%d+)$")
    i = tonumber(i)
    if k == "frequency" and i and i > 0 then return freq(i) end
    if k == "ratio" and i and i > 0 then return freq(i) / freq(1) end
    if key == "frequency" then return freq(o.several and 1 or n) end
    if key == "period" then return 1 / freq(o.several and 1 or n) end
    if key == "ratio" then return freq(n) / freq(1) end
    if key == "fundamental" then return freq(1) end
    if key == "length" then return L end
    if key == "wavelength" and kind ~= "bar" and not o.several then return 2 * pi / o.members[1].k end
    if k == "node" and i and kind == "bar" then       -- von links gezaehlt
      local kn = W.nodes(o, 0, L, 0)
      return kn[i] and kn[i].x
    end
  end
  return o
end

------------------------------------------------------------------------
-- 2. Membran und Platte
------------------------------------------------------------------------
local function planar(m, kind)
  local A = quantity(m.amplitude, 1)
  local size = m.size and R.list(m.size, quantity)
  local a, b, rad
  if size and #size > 0 then a, b = size[1], size[2] or size[1] else rad = quantity(m.radius, 2) end
  local nu, edge = num(m.poisson, 0.3), m.edge or (kind == "plate" and "free" or "fixed")
  local mode = R.list(m.mode)
  local rot = math.rad(num(m.rotation, 0))
  local o = { kind = "field", fieldkind = "mode", resonator = kind, A = A, dir = 1, radius = rad, size = not rad and { a, b },
    nu = nu, edge = edge, breaksx = function() return {} end, breakst = function() return {} end }
  local shape, ratio, lam1, lam
  local info = {}
  if rad then
    o.box = { -rad, rad, -rad, rad }
    function o.inside(x, y) return x * x + y * y <= rad * rad end
    local p, n = floor((mode[1] or (kind == "plate" and 2 or 0)) + 0.5), floor((mode[2] or (kind == "plate" and 0 or 1)) + 0.5)
    local Q
    if kind == "membrane" then
      n = max(1, n)
      Q = M.membrane(p, n)
      lam, lam1 = Q.alpha, M.membrane(0, 1).alpha
    else
      Q = M.disc(p, n, edge, nu)
      if not Q then
        warn("Platte: mode={" .. p .. "," .. n .. "} ist keine Schwingung (freier Rand braucht hier einen Knotenkreis)")
        n = 1
        Q = M.disc(p, n, edge, nu)
      end
      lam = Q.lambda ^ 2
      lam1 = (edge == "clamped" or edge == "supported") and M.disc(0, 0, edge, nu).lambda ^ 2 or M.disc(2, 0, edge, nu).lambda ^ 2
    end
    local tab = {}                    -- Radialteil als Tabelle, dazwischen linear
    for i = 0, 1001 do tab[i] = Q.R(min(1, i / 1000)) end
    shape = function(x, y)
      local r = min(1, sqrt(x * x + y * y) / rad) * 1000
      local i = floor(r)
      return (tab[i] + (r - i) * (tab[i + 1] - tab[i])) * (p == 0 and 1 or cos(p * (atan(y, x) - rot)))
    end
    info.diameters, info.circles, o.rot = p, {}, rot
    for i, r in ipairs(Q.circles) do info.circles[i] = r * rad end
  else
    o.box = { -a / 2, a / 2, -b / 2, b / 2 }
    function o.inside(x, y) return abs(x) <= a / 2 and abs(y) <= b / 2 end
    local th = math.rad(num(m.mix, 0))
    if kind == "membrane" or edge == "supported" then
      local p, n = max(1, floor((mode[1] or 1) + 0.5)), max(1, floor((mode[2] or 1) + 0.5))
      local function g(i, j) return (i / a) ^ 2 + (j / b) ^ 2 end
      local e = kind == "membrane" and 0.5 or 1
      lam, lam1 = g(p, n) ^ e * pi, g(1, 1) ^ e * pi
      if kind == "plate" then lam, lam1 = lam * pi * a * a, lam1 * pi * a * a end
      local function s(i, j, x, y) return sin(i * pi * (x / a + 0.5)) * sin(j * pi * (y / b + 0.5)) end
      if th ~= 0 and abs(g(p, n) - g(n, p)) > 1e-9 * g(p, n) then warn("mix braucht gleiche Frequenzen (Quadrat)"); th = 0 end
      shape = function(x, y) return cos(th) * s(p, n, x, y) + (th ~= 0 and sin(th) * s(n, p, x, y) or 0) end
      if kind == "membrane" then lam, lam1 = lam * a, lam1 * a end
    else
      if edge ~= "free" then warn("Rechteckplatte: edge=" .. tostring(edge) .. " nicht verfuegbar, es gilt free") end
      T.plates = T.plates or {}
      local key = fmt(b / a, 9) .. ":" .. fmt(nu, 9)
      local P = T.plates[key] or M.plate(1, b / a, nu)
      T.plates[key] = P
      local i = max(1, floor((mode[1] or 1) + 0.5))
      if i > 40 then warn("Rechteckplatte: hoechstens mode=40"); i = 40 end
      lam, lam1 = P[i].lambda, P[1].lambda
      local j = i
      if th ~= 0 then       -- Partner gleicher Frequenz
        for _, z in ipairs({ i + 1, i - 1 }) do
          if P[z] and abs(P[z].lambda / lam - 1) < 1e-5 then j = z break end
        end
        if j == i then warn("mix: keine zweite Schwingung mit gleicher Frequenz"); th = 0 end
      end
      shape = function(x, y) return cos(th) * P[i].w(x / a, y / a) + (th ~= 0 and sin(th) * P[j].w(x / a, y / a) or 0) end
      info.list = P
    end
  end
  -- Hoechstwert 1, auch bei Mischungen
  local top = 1e-12
  if rad then top = 1 else
    for i = 0, 40 do for j = 0, 40 do top = max(top, abs(shape(a * (i / 40 - 0.5), b * (j / 40 - 0.5)))) end end
  end
  o.shape = function(x, y) return shape(x, y) / top end
  -- Frequenz: Membran aus speed, Platte aus thickness, modulus, density; sonst Grundton 1
  local f1 = quantity(m.fundamental) or quantity(m.frequency)
  local len = rad or a
  if not f1 then
    if kind == "membrane" then f1 = lam1 * quantity(m.speed, 1) / (2 * pi * len)
    elseif m.thickness and m.modulus and m.density then
      local h = quantity(m.thickness, 1)
      f1 = lam1 / (2 * pi * len * len) * h * sqrt(quantity(m.modulus, 1) / (12 * (1 - nu * nu) * quantity(m.density, 1)))
    else f1 = 1 end
  end
  local f = f1 * lam / lam1
  o.w, o.lam, o.frequency = 2 * pi * f, len, f
  o.hx, o.ht, o.xmin, o.xmax = len / 40, 1 / f / 12, o.box[1], o.box[2]
  o.surfaceheight, o.info = 0.25 * len, info
  function o.U(x, y) return 0, A * o.shape(x, y) end
  function o.field(x, y, t) return A * o.shape(x, y) * cos(o.w * t) end
  function o.f(x, t) return o.field(x, 0, t) end
  function o.psi(x, t) local z = A * o.shape(x, 0) return z * sin(o.w * t), z * cos(o.w * t) end
  X.setvalues(o, function(key)
    if key == "ratio" then return lam / lam1 end
    if key == "fundamental" then return f1 end
    if key == "frequency parameter" then return lam end
    local i = tonumber(key:match("^ratio (%d+)$"))
    if i and info.list and info.list[i] then return info.list[i].lambda / lam1 end
    i = tonumber(key:match("^nodal circle (%d+)$"))
    if i then return info.circles and info.circles[i] end
    if key == "nodal circles" then return info.circles and #info.circles end
    if key == "nodal diameters" then return info.diameters end
  end)
  return o
end

function T.kinds.resonator(m)
  local k = m.resonator
  if k == "string" or k == "pipe" or k == "bar" then return linear(m, k) end
  if k == "membrane" or k == "plate" then return planar(m, k) end
  warn("resonator=" .. tostring(k) .. " unbekannt (string, pipe, bar, membrane, plate)")
  return linear(m, "string")
end

------------------------------------------------------------------------
-- 3. Zeichnen entlang einer Linie
------------------------------------------------------------------------
local function ordinal(o, i)
  local r = o.ratio(i)
  if i == 1 then return "$f_1$" end
  return "$f_{" .. i .. "}=\\wvnum{" .. fmt(r, abs(r - floor(r + 0.5)) < 1e-9 and 0 or 2) .. "}\\,f_1$"
end

local K_res = D.set("modes;sep;time;times;envelope;nodes;antinodes;node labels;labels;label;height;snapshot;particles;" ..
  "scale;supports;solution;seed;axis;members")
local function drawres(o, m, rest, y0, label)
  local out, L = T.out, o.length
  local sc = num(m.scale, 1)
  local pipe = o.resonator == "pipe"
  local h = quantity(m.height, pipe and 2.4 * o.A * sc or 2 * o.A * sc) / 2
  local w = 0.015 * L
  if pipe then
    -- Auslenkung passt immer ins Rohr
    if sc * o.A > 0.92 * h then sc = 0.85 * h / o.A end
    out:rect("wave pipe fill", 0, y0 - h, L, y0 + h)
  end
  if K.bool(m.axis, true) and (o.resonator ~= "bar") then out:line("wave zero", { 0, y0 }, { L, y0 }) end
  if o.resonator == "bar" then out:line("wave bar rest", { 0, y0 }, { L, y0 }) end
  local function curve(style, f, br)
    out:run(style, D.graph(function(x) return y0 + sc * f(x) end, 0, L, o.hx, br))
  end
  if m.particles then
    local n = m.particles == true and 400 or floor(num(m.particles, 400))
    local rnd = N.rng(floor(num(m.seed, 1))).uniform
    local z = o
    if o.pressure then warn("particles zeigt die Auslenkung; quantity=pressure weglassen") return end
    local t = timeof(o, m.time)
    local amp = sc * 0.6 * L / (o.n * pi)
    -- an offenen Enden stroemt Luft ein und aus: Ruhelagen auch etwas ausserhalb
    local u, v = o.left == "free" and -amp or 0, o.right == "free" and L + amp or L
    for _ = 1, floor(n * (v - u) / L) do
      local x, y = u + (v - u) * rnd(), y0 + (2 * rnd() - 1) * 0.94 * h
      x = x + amp * z.f(max(0, min(L, x)), t) / o.A
      if x > 0.004 * L and x < 0.996 * L then out:node("wave dot,wave air", { x, y }) end
    end
  else
    local env = K.bool(m.envelope, not o.several)
    if m.members and o.several then
      for i, p in ipairs(o.members) do
        if i <= 6 then curve(T.member(i), function(x) return p.f(x, timeof(o, m.time)) end) end
      end
    end
    if env and o.several then
      warn("envelope gibt es nur bei einer einzelnen Eigenschwingung")
    elseif env then
      local g = function(x) local a, b = o.psi(x, 0) return b end
      curve("wave resonator envelope", function(x) return -g(x) end)
      if m.time or m.times then curve("wave resonator envelope", g) end
    end
    local ts = m.times and R.list(m.times, function(v, d) return timeof(o, v, d) end) or { timeof(o, m.time) }
    for i, t in ipairs(ts) do
      local st = #ts > 1 and ",draw=wavecolor!" .. floor(25 + 75 * i / #ts) or ""
      curve(sty((o.resonator == "bar" and "wave line,wave bar" or "wave line") .. st, rest),
        function(x) return o.f(x, t) end)
    end
  end
  -- Raender
  local t = timeof(o, m.time)
  for i, e in ipairs({ o.left, o.right }) do
    local x, s = i == 1 and 0 or L, i == 1 and "-" or ""
    if pipe then
      if e == "fixed" then out:line("wave pipe end", { x, y0 - h }, { x, y0 + h }) end
    elseif e == "fixed" then
      local q = max(0.3 * h, 0.05 * L)
      out:track(x, y0 - q); out:track(x, y0 + q)
      out:emit(("\\path[wave wall] (%s,%s) rectangle ([xshift=%s2.5mm]%s,%s);"):format(fmt(x, 5), fmt(y0 - q, 5), s, fmt(x, 5), fmt(y0 + q, 5)))
      out:line("wave wall line", { x, y0 - q }, { x, y0 + q })
    elseif e == "free" and o.resonator == "string" then
      out:line("wave rod", { x, y0 - 1.1 * h }, { x, y0 + 1.1 * h })
      out:node("wave ring", { x, y0 + sc * o.f(x, t) })
    elseif e == "supported" then out:node("wave bar support", { x, y0 }) end
  end
  if pipe then
    out:line("wave pipe", { 0, y0 - h }, { L, y0 - h })
    out:line("wave pipe", { 0, y0 + h }, { L, y0 + h })
  end
  local kn, ba = {}, {}
  if not o.several and (m.nodes or m.antinodes or m.supports) then kn, ba = W.nodes(o, 0, L, 0) end
  if m.supports then for _, p in ipairs(kn) do out:node("wave bar support", { p.x, y0 }) end end
  local function marks(list, style, sign)
    for i, p in ipairs(list) do
      out:node("wave dot," .. style, { p.x, y0 })
      if m["node labels"] then out:node("wave label,below", { p.x, y0 }, "$" .. sign .. "_{" .. i .. "}$") end
    end
  end
  if m.nodes then marks(kn, "wave node", "K") end
  if m.antinodes then marks(ba, "wave antinode", "B") end
  if label then out:node("wave label,right,xshift=3mm", { L, y0 }, label) end
end
function cmd.resonator(q)
  local o = T.get(q)
  if not o then return end
  if not o.linear then warn("\\waveResonator zeichnet string, pipe und bar; fuer Flaechen \\waveMode") return end
  local m, rest = D.split(q.opts, K_res)
  local text = m.label ~= nil and m.label ~= true and m.label or nil
  if m.modes then
    local h = m.height and quantity(m.height) or 2 * o.A * num(m.scale, 1)
    local sep = quantity(m.sep, 1.35 * h)
    for j, i in ipairs(R.list(m.modes == true and "1:4:1" or tostring(m.modes):gsub("^(%s*[%d]+%s*:%s*[%d]+%s*)$", "%1:1"))) do
      i = max(1, floor(i + 0.5))
      drawres(o.nth(i), m, rest, -(j - 1) * sep, K.bool(m.labels, true) and ordinal(o, i))
    end
  else drawres(o, m, rest, 0, text or m.labels and ordinal(o, o.n)) end
end

------------------------------------------------------------------------
-- 4. Zeichnen in der Ebene
------------------------------------------------------------------------
local K_mode = D.set("display;time;samples;contrast;grains;seed;width;signs;label;frame;solution;tank colors;bw;center mark")
local function outline(o, style)
  if o.radius then T.out:track(-o.radius, -o.radius); T.out:track(o.radius, o.radius)
    T.out:emit("\\draw[" .. style .. "] (0,0) circle[radius=" .. fmt(o.radius, 5) .. "];")
  else local B = o.box T.out:rect(style, B[1], B[3], B[2], B[4]) end
end
local function nodelines(o)
  local style = "wave nodal curve"
  if o.radius then
    local p = o.info.diameters
    for i = 0, p - 1 do
      local a = o.rot + (i + 0.5) * pi / p
      T.out:line(style, { -o.radius * cos(a), -o.radius * sin(a) }, { o.radius * cos(a), o.radius * sin(a) })
    end
    for _, r in ipairs(o.info.circles) do
      T.out:emit("\\draw[" .. style .. "] (0,0) circle[radius=" .. fmt(r, 5) .. "];")
    end
    return
  end
  -- Rand gestuetzter Flaechen ist selbst Knotenlinie: knapp innerhalb suchen
  local B = o.box
  local e = 1e-4 * (B[2] - B[1])
  local n = 120
  local ny = max(20, floor(n * (B[4] - B[3]) / (B[2] - B[1]) + 0.5))
  for _, l in ipairs(D.contour(function(x, y) return o.shape(x, y) end, B[1] + e, B[2] - e, B[3] + e, B[4] - e, n + 1, ny + 1)) do
    if #l > 2 then T.out:poly(style, l, l.closed) end
  end
end
-- Sand sammelt sich an den Knotenlinien: Dichte ~ exp(-(Abstand/Breite)^2)
local function sand(o, m)
  local n = max(10, floor(num(m.grains, 3000)))
  local rnd = N.rng(floor(num(m.seed, 1))).uniform
  local B, len = o.box, o.radius and 2 * o.radius or min(o.size[1], o.size[2])
  local s, h = quantity(m.width, 0.012 * len), 1e-3 * len
  local pts, tries = {}, 0
  while #pts < n and tries < 400 * n do
    tries = tries + 1
    local x, y = B[1] + (B[2] - B[1]) * rnd(), B[3] + (B[4] - B[3]) * rnd()
    if o.inside(x, y) then
      local w = o.shape(x, y)
      if abs(w) < 0.5 then
        local a, b = (o.shape(x + h, y) - w) / h, (o.shape(x, y + h) - w) / h
        -- wo sich Linien kreuzen, ist die Neigung klein; dort begrenzen
        local d = abs(w) / max(sqrt(a * a + b * b), 1 / len)
        if rnd() < math.exp(-(d / s) ^ 2) then pts[#pts + 1] = { x, y } end
      end
    end
  end
  local L = {}
  for i, p in ipairs(pts) do
    L[#L + 1] = T.out.p .. "M" .. T.out:xy(p[1], p[2]) .. T.out.p .. "L" .. T.out:xy(p[1], p[2]) .. (i % 4 == 0 and "%\n" or "")
  end
  T.out:path("wave sand", table.concat(L))
end
-- Vorzeichen in den Feldern: groesste Auslenkung jedes zusammenhaengenden Gebiets
local function signs(o)
  local B, n = o.box, 60
  local hx, hy = (B[2] - B[1]) / n, (B[4] - B[3]) / n
  local V, seen = {}, {}
  for i = 0, n - 1 do for j = 0, n - 1 do
    local x, y = B[1] + (i + 0.5) * hx, B[3] + (j + 0.5) * hy
    local w = o.inside(x, y) and o.shape(x, y) or 0
    V[i * n + j] = abs(w) > 0.02 and w or 0
  end end
  for i = 0, n * n - 1 do
    if V[i] ~= 0 and not seen[i] then
      local stack, sx, sy, sw = { i }, 0, 0, 0
      local best = i
      seen[i] = true
      while #stack > 0 do
        local c = table.remove(stack)
        local a, b = c // n, c % n
        local g = V[c] ^ 2
        sx, sy, sw = sx + g * (a + 0.5), sy + g * (b + 0.5), sw + g
        if abs(V[c]) > abs(V[best]) then best = c end
        for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
          local p, q = a + d[1], b + d[2]
          local z = p * n + q
          if p >= 0 and p < n and q >= 0 and q < n and not seen[z] and V[z] * V[i] > 0 then
            seen[z] = true
            stack[#stack + 1] = z
          end
        end
      end
      -- Schwerpunkt, wenn er im Gebiet liegt, sonst die Stelle der groessten Auslenkung
      local a, b = sx / sw, sy / sw
      local c = floor(a) * n + floor(b)
      if not (V[c] and V[c] * V[i] > 0) then a, b = best // n + 0.5, best % n + 0.5 end
      T.out:node("wave sign", { B[1] + a * hx, B[3] + b * hy }, V[i] > 0 and "$+$" or "$-$")
    end
  end
end
function cmd.mode(q)
  local o = T.get(q)
  if not o then return end
  if o.fieldkind ~= "mode" then warn("\\waveMode zeichnet membrane und plate; sonst \\waveResonator") return end
  local m, rest = D.split(q.opts, K_mode)
  local d = {}
  for _, s in ipairs(K.splittop(K.stripbraces(m.display and tostring(m.display) or "snapshot,nodes"))) do d[K.trim(s)] = true end
  for s in pairs(d) do
    if not (s == "snapshot" or s == "nodes" or s == "sand" or s == "none") then
      warn("display=" .. s .. " unbekannt (snapshot, nodes, sand)") end
  end
  if d.snapshot then
    -- Farbskala fest auf die Amplitude bezogen, damit Bildfolgen vergleichbar sind
    X.image(q, o, m, o.box, "displacement", timeof(o, m.time))
  elseif d.sand then outline(o, "wave plate fill") end
  if d.nodes then nodelines(o) end
  if d.sand then sand(o, m) end
  if m.signs then signs(o) end
  if K.bool(m.frame, true) then
    outline(o, sty(o.resonator == "membrane" and "wave membrane edge" or "wave plate edge", rest))
  end
  if m.label then T.out:node("wave label,below", { 0, o.box[3] }, m.label) end
end

------------------------------------------------------------------------
-- 5. Obertoene im Vergleich
------------------------------------------------------------------------
local K_over = D.set("count;max;sep;length;height;labels;axis;solution;values")
-- Frequenzverhaeltnisse aller Eigenschwingungen bis zur Grenze
local function ratios(o, top)
  local r = {}
  if o.linear then
    local i = 1
    while o.ratio(i) <= top + 1e-9 and i < 60 do r[#r + 1] = o.ratio(i); i = i + 1 end
  elseif o.info.list then
    for _, p in ipairs(o.info.list) do r[#r + 1] = p.lambda / o.info.list[1].lambda end
  elseif o.radius then
    local f1
    if o.resonator == "membrane" then
      f1 = M.membrane(0, 1).alpha
      for p = 0, 30 do for n = 1, 20 do
        local z = N.besselJzero(p, n) / f1
        if z > top then break end
        r[#r + 1] = z
      end end
    else
      local e = o.edge
      f1 = M.disc(e == "free" and 2 or 0, 0, e, o.nu).lambda ^ 2
      for p = 0, 30 do for n = (e == "free" and p < 2) and 1 or 0, 20 do
        local z = M.disc(p, n, e, o.nu)
        z = z and z.lambda ^ 2 / f1 or top + 1
        if z > top then break end
        r[#r + 1] = z
      end end
    end
  else
    local a, b = o.size[1], o.size[2]
    local e = o.resonator == "membrane" and 0.5 or 1
    for i = 1, 60 do for j = 1, 60 do
      r[#r + 1] = (((i / a) ^ 2 + (j / b) ^ 2) / (1 / a ^ 2 + 1 / b ^ 2)) ^ e end end
  end
  table.sort(r)
  local s = {}
  for _, z in ipairs(r) do if z <= top + 1e-9 and (#s == 0 or z - s[#s] > 1e-6) then s[#s + 1] = z end end
  return s
end
function cmd.overtones(q)
  local m, rest = D.split(q.opts, K_over)
  local names = K.splittop(K.stripbraces(q.args[1]))
  local top, len, h = num(m.max, 8), quantity(m.length, 10), quantity(m.height, 0.5)
  local sep = quantity(m.sep, 0.9)
  local lb = m.labels and K.splittop(K.stripbraces(tostring(m.labels))) or {}
  local s, out = len / top, T.out
  local rows = 0
  for i, name in ipairs(names) do
    local o = T.lookup(q.defs, K.stripbraces(K.trim(name)), #q.defs)
    if o and (o.linear or o.fieldkind == "mode") then
      rows = rows + 1
      local y = -(rows - 1) * sep
      out:line("wave zero", { 0, y }, { len, y })
      for _, r in ipairs(ratios(o, top)) do
        out:line(sty("wave overtone", rest), { r * s, y }, { r * s, y + h })
        if m.values then out:node("wave tick label,above", { r * s, y + h }, "$\\wvnum{" .. fmt(r, 2) .. "}$") end
      end
      out:node("wave label,left", { 0, y + h / 2 }, lb[i] and K.stripbraces(lb[i]) or K.trim(name))
    elseif o then warn("\\waveOvertones: '" .. name .. "' ist kein Resonator") end
  end
  if rows > 0 and K.bool(m.axis, true) then
    local y = -(rows - 1) * sep - 0.35 * sep
    out:emit("\\draw[wave axis] " .. out:co({ 0, y }) .. " -- ([xshift=4mm]" .. fmt(len, 5) .. "," .. fmt(y, 5) .. ") node[wave axis label,right] {$f/f_1$};")
    for i = 1, floor(top) do
      out:emit(("\\draw[wave tick] ([yshift=2pt]%s,%s) -- ([yshift=-2pt]%s,%s) node[wave tick label,below] {$%d$};"):format(
        fmt(i * s, 5), fmt(y, 5), fmt(i * s, 5), fmt(y, 5), i))
    end
  end
end
end
