-- hhgym-lux-setup.lua -- Bibliothek setup: schematische Versuchsaufbauten
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Die Umgebung luxsetup sammelt alle Geraete, Verbindungen und Gruppen und
-- uebergibt sie als einen Befehl "setup":
--   args = { Art, Name/Typ, Optionen, Stelle, Art, ... }   Art = device | link | group | define
-- Ablauf: 1. Stellen aufloesen   2. Wege der Strahlen je Geraet sammeln
--         3. Geraete ausrichten  4. Verbindungen legen   5. zeichnen
-- Lokales System eines Geraets: x in Strahlrichtung, y quer dazu.
--   source: Koerper bei x < 0     sink: Koerper bei x > 0
--   mirror: Vorderseite x = 0, Koerper dahinter (x > 0)
--   through, splitter, cube: Mitte in 0
return function(T)
local K, O = T.K, T.O
local Pl = require("hhgym-base-place")
local cmd, set, num, on, list, warn = T.cmd, T.set, T.num, T.on, T.list, T.warn
local V, out_ = T.vec, T.out
local add, sub, dot, len, unit, dir, perp = V.add, V.sub, V.dot, V.len, V.unit, V.dir, V.perp
local path, opts, coord, node, P = out_.path, out_.opts, out_.coord, out_.node, out_.P
local abs, max, min, huge, rad, deg = math.abs, math.max, math.min, math.huge, math.rad, math.deg
local cos, sin, pi, floor = math.cos, math.sin, math.pi, math.floor
local trim, f4 = K.trim, out_.f4

local function angle(d) return deg(math.atan(d[2], d[1])) end
local function text(v) return v ~= nil and v ~= true and K.stripbraces(tostring(v)) or nil end

------------------------------------------------------------------------
-- Zeichenhilfen: D.F.p(x, y) rechnet lokale Koordinaten um
------------------------------------------------------------------------
local Pen = {}
Pen.__index = Pen
function Pen:pts(t)
  local r = {}
  for i = 1, #t - 1, 2 do r[#r+1] = self.p(t[i], t[i+1]) end
  return r
end
function Pen:poly(style, t) path(self.out, opts(style, self.rest), self:pts(t), true) end
function Pen:line(style, t) path(self.out, opts(style), self:pts(t)) end
function Pen:rect(style, x1, y1, x2, y2) self:poly(style, { x1, y1, x2, y1, x2, y2, x1, y2 }) end
function Pen:circle(style, x, y, r)
  self.out[#self.out+1] = "\\path" .. opts(style, self.rest) .. " " .. P(self.p(x, y)) .. " circle[radius=" .. f4(r * self.s) .. "];"
end
function Pen:arc(x, y, r, a, b, n)       -- Punktliste eines lokalen Bogens
  local t = {}
  n = n or 16
  for i = 0, n do local w = rad(a + (b - a) * i / n); t[#t+1] = x + r * cos(w); t[#t+1] = y + r * sin(w) end
  return t
end
function Pen:sine(x1, x2, amp, y)
  local t = {}
  for i = 0, 24 do t[#t+1] = x1 + (x2 - x1) * i / 24; t[#t+1] = (y or 0) + amp * sin(2 * pi * i / 24) end
  return t
end
function Pen:text(x, y, s, turn, style)
  if not s then return end
  local w = 0
  if turn ~= false then
    w = self.w + (turn or 0)
    w = (w + 90) % 180 - 90
    if w < -89.9 then w = 90 end
  end
  node(self.out, opts("lux device text", style, abs(w) > 0.05 and "rotate=" .. f4(w)), self.p(x, y), s)
end
-- Pfeil laengs einer lokalen Strecke
function Pen:arrow(style, x1, y1, x2, y2) self:line(opts(style, "lux device arrow"):sub(2, -2), { x1, y1, x2, y2 }) end

local function cat(...)
  local r = {}
  for _, t in ipairs{ ... } do for _, x in ipairs(t) do r[#r+1] = x end end
  return r
end
-- Linsenumriss: Woelbung a (Eintritt) und b (Austritt), Randdicke e
local function lensshape(D, a, b, e)
  local h, t = D.h, {}
  for i = 0, 12 do local y = -h + 2 * h * i / 12; t[#t+1] = -e / 2 - a * (1 - (y / h) ^ 2); t[#t+1] = y end
  for i = 0, 12 do local y = h - 2 * h * i / 12; t[#t+1] = e / 2 + b * (1 - (y / h) ^ 2); t[#t+1] = y end
  return t
end

------------------------------------------------------------------------
-- Geraete: S[Name] = { class, Laenge, Hoehe, draw = f(D), ... }
------------------------------------------------------------------------
local S = {}
local function dev(names_, class, L, H, draw, extra)
  local d = { class = class, L = L, H = H, draw = draw }
  for k, v in pairs(extra or {}) do d[k] = v end
  for n in names_:gmatch("[^,]+") do S[n] = d end
end
local function box(D) D:rect("lux device", D.x1, -D.h, D.x2, D.h) end
local function textbox(D, default)
  box(D)
  D:text((D.x1 + D.x2) / 2, 0, text(D.m.text) or default)
end
local function glassbox(D) D:rect("lux glass", D.x1, -D.h, D.x2, D.h) end

-- Quellen
dev("laser", "source", 1.7, 0.7, function(D)
  D:rect("lux device, lux laser body", D.x1, -D.h, D.x2 - 0.08, D.h)
  D:rect("lux device dark", D.x2 - 0.08, -0.35 * D.h, D.x2, 0.35 * D.h)
  D:text((D.x1 + D.x2) / 2 - 0.04, 0, text(D.m.text) or "Laser")
end)
local function diode(D, a)
  D:poly("lux device", { a, -0.62 * D.h, a, 0.62 * D.h, a + 0.42, 0 })
  D:line("lux device line", { a + 0.42, -0.62 * D.h, a + 0.42, 0.62 * D.h })
end
dev("laserdiode,led", "source", 0.7, 0.6, function(D)
  D:line("lux device line", { D.x1, 0, D.x1 + 0.14, 0 })
  diode(D, D.x1 + 0.14)
  D:line("lux device line", { D.x1 + 0.56, 0, D.x2, 0 })
  for _, x in ipairs{ 0.24, 0.42 } do D:arrow("", D.x1 + x, 0.62 * D.h, D.x1 + x + 0.16, 1.25 * D.h) end
end)
dev("lamp", "source", 0.7, 0.7, function(D)
  local r = min(D.h, (D.x2 - D.x1) / 2)
  local c, q = (D.x1 + D.x2) / 2, r * math.sqrt(0.5)
  D:circle("lux device, lux lamp body", c, 0, r)
  D:line("lux device line", { c - q, -q, c + q, q }); D:line("lux device line", { c - q, q, c + q, -q })
end)
dev("source", "source", 0.24, 0.24, function(D) D:circle("lux point source", 0, 0, 0.12) end, { x1 = -0.12, x2 = 0.12 })

-- Spiegel
local function mirrorbody(D, c)                    -- c: Pfeilhoehe der Vorderseite (hohl: c > 0)
  local h, t = D.h, {}
  for i = 0, 12 do local y = -h + 2 * h * i / 12; t[#t+1] = -c * (y / h) ^ 2; t[#t+1] = y end
  local b = max(D.x2, D.x2 - c)
  D:poly("lux mirror body", cat(t, { b, h, b, -h }))
  D:line("lux mirror front", t)
end
dev("mirror", "mirror", 0.16, 1, function(D) mirrorbody(D, 0) end)
dev("curvedmirror,concavemirror", "mirror", 0.16, 1, function(D) mirrorbody(D, num(D.m.curvature, 0.13)) end, { sag = 0.13 })
dev("convexmirror", "mirror", 0.3, 1, function(D) mirrorbody(D, -num(D.m.curvature, 0.13)) end)
dev("flipmirror", "mirror", 0.16, 1, function(D)
  mirrorbody(D, 0)
  D:line("lux motion", D:arc(D.x2, -D.h, 2 * D.h, 90, 45))
end)
dev("dichroic", "splitter", 0.14, 1.1, function(D) D:rect("lux glass, lux dichroic", D.x1, -D.h, D.x2, D.h) end)
dev("parabolic", "mirror", 0.55, 1, function(D)    -- Ausschnitt eines Paraboloids
  local h, t = D.h, {}
  for i = 0, 12 do local y = -h + 2 * h * i / 12; t[#t+1] = -0.12 * (y / h) ^ 2; t[#t+1] = y end
  D:poly("lux mirror body", cat(t, { D.x2, h, D.x2, 0.1 * h, 0.12, -h }))
  D:line("lux mirror front", t)
end)
dev("retroreflector", "retro", 0.6, 1.2, function(D)
  D:poly("lux mirror body", { 0, D.h, 0, D.h + 0.12, D.x2 + 0.14, 0, 0, -D.h - 0.12, 0, -D.h, D.x2, 0 })
  D:line("lux mirror front", { 0, D.h, D.x2, 0, 0, -D.h })
end)

-- Teiler
dev("splitter", "splitter", 0.12, 1.1, glassbox)
dev("tfp", "splitter", 0.14, 1.1, function(D)
  glassbox(D); D:line("lux coating", { D.x1, -D.h, D.x1, D.h })
end, { tilt = 56 })
local function cube(D, pol)
  glassbox(D)
  local s = D.flip and -1 or 1
  D:line("lux coating", { D.x1, -D.h * s, D.x2, D.h * s })
  if pol then D:circle("lux device dot", 0, 0, 0.06) end
end
dev("cube", "cube", 0.7, 0.7, function(D) cube(D) end)
dev("pbs", "cube", 0.7, 0.7, function(D) cube(D, true) end)

-- Linsen
dev("lens,convexlens", "through", 0.3, 1.1, function(D) D:poly("lux glass", lensshape(D, 0.13, 0.13, 0.04)) end)
dev("concavelens", "through", 0.34, 1.1, function(D) D:poly("lux glass", lensshape(D, -0.13, -0.13, 0.34)) end)
dev("planoconvex", "through", 0.3, 1.1, function(D) D:poly("lux glass", lensshape(D, 0, 0.2, 0.08)) end)
dev("planoconcave", "through", 0.3, 1.1, function(D) D:poly("lux glass", lensshape(D, 0, -0.16, 0.24)) end)
dev("axicon", "through", 0.4, 1, function(D)
  D:poly("lux glass", { D.x1, -D.h, D.x1 + 0.1, -D.h, D.x2, 0, D.x1 + 0.1, D.h, D.x1, D.h })
end)
dev("objective", "through", 0.8, 0.8, function(D)
  local q = D.x2 - 0.3
  D:poly("lux device", { D.x1, -D.h, q, -D.h, D.x2, -0.4 * D.h, D.x2, 0.4 * D.h, q, D.h, D.x1, D.h })
  D:line("lux device line", { q, -D.h, q, D.h })
end)

-- Platten und Filter
dev("plate,window", "through", 0.14, 0.9, glassbox)
dev("wedge", "through", 0.3, 0.9, function(D)
  D:poly("lux glass", { D.x1, -D.h, D.x2, -D.h, D.x1 + 0.12, D.h, D.x1, D.h })
end)
dev("etalon", "through", 0.4, 0.9, function(D)
  D:rect("lux glass", D.x1, -D.h, D.x1 + 0.1, D.h); D:rect("lux glass", D.x2 - 0.1, -D.h, D.x2, D.h)
end)
dev("filter", "through", 0.14, 0.9, function(D) D:rect("lux filter", D.x1, -D.h, D.x2, D.h) end)
dev("waveplate", "through", 0.12, 0.9, function(D) D:rect("lux glass, lux waveplate", D.x1, -D.h, D.x2, D.h) end)
S.halfwave = setmetatable({ label = "$\\lambda/2$" }, { __index = S.waveplate })
S.quarterwave = setmetatable({ label = "$\\lambda/4$" }, { __index = S.waveplate })
dev("polarizer", "through", 0.16, 0.9, function(D)
  D:rect("lux glass, lux polarizer", D.x1, -D.h, D.x2, D.h)
  D:line("lux device line", { D.x1, -D.h, D.x2, D.h })
end)
local function blades(D, gap)
  D:rect("lux device dark", D.x1, gap, D.x2, D.h); D:rect("lux device dark", D.x1, -D.h, D.x2, -gap)
end
dev("aperture,iris", "through", 0.1, 1, function(D) blades(D, num(D.m.opening, 0.3) / 2) end)
dev("slit", "through", 0.1, 1, function(D) blades(D, num(D.m.opening, 0.1) / 2) end)
dev("pinhole", "through", 0.06, 1, function(D) blades(D, num(D.m.opening, 0.06) / 2) end)
dev("chopper", "through", 0.1, 1.2, function(D)
  D:rect("lux device dark", D.x1, -0.08, D.x2, 2 * D.h - 0.2)
  D:rect("lux device", D.x1 - 0.12, D.h - 0.16, D.x2 + 0.12, D.h + 0.0)
end, { y1 = -0.1, y2 = 1 })
dev("shutter", "through", 0.1, 1, function(D)
  D:rect("lux device dark", D.x1, 0.12, D.x2, D.h); D:arrow("lux motion", D.x2 + 0.14, 0.75 * D.h, D.x2 + 0.14, 0)
end)
dev("beamdump,beamblock", "sink", 0.35, 0.6, function(D)
  D:poly("lux device dark", { 0, -D.h, D.x2, -D.h, D.x2, D.h, 0, D.h, 0.7 * D.x2, 0 })
end)

-- Kristalle, Modulatoren, Rotatoren
dev("crystal", "through", 0.7, 0.5, glassbox)
dev("gaincrystal", "through", 0.6, 0.5, function(D) D:rect("lux glass, lux gain", D.x1, -D.h, D.x2, D.h) end)
dev("cell", "through", 1.2, 0.6, function(D)
  D:rect("lux glass, lux cell", D.x1, -D.h, D.x2, D.h); D:text(0, 0, text(D.m.text))
end)
dev("pockelscell", "through", 1.1, 0.7, function(D)
  D:rect("lux device dark", D.x1, -0.4 * D.h, D.x2, 0.4 * D.h)
  D:rect("lux device", D.x1 + 0.08, -D.h, D.x2 - 0.08, D.h)
  D:text(0, 0, text(D.m.text) or "PC")
end)
dev("eom", "through", 0.9, 0.6, function(D)
  D:rect("lux glass", D.x1, -0.55 * D.h, D.x2, 0.55 * D.h)
  D:rect("lux device dark", D.x1 + 0.08, 0.55 * D.h, D.x2 - 0.08, D.h)
  D:rect("lux device dark", D.x1 + 0.08, -D.h, D.x2 - 0.08, -0.55 * D.h)
  D:text(0, 0, text(D.m.text))
end)
dev("aom", "through", 0.6, 0.9, function(D)
  D:rect("lux glass", D.x1, -0.6 * D.h, D.x2, D.h)
  D:rect("lux device dark", D.x1 + 0.05, -D.h, D.x2 - 0.05, -0.6 * D.h)
  for i = 0, 3 do local y = (-0.35 + 0.38 * i) * D.h; D:line("lux acoustic", { D.x1 + 0.1, y, D.x2 - 0.1, y }) end
end)
dev("faraday", "through", 0.7, 0.7, function(D)
  box(D)
  D:line("lux motion", D:arc(0, 0, 0.6 * D.h, 220, -40))
end)
dev("isolator", "through", 0.9, 0.6, function(D)
  box(D); D:arrow("", D.x1 + 0.18, 0, D.x2 - 0.18, 0)
end)

-- Dispersive Bauteile
dev("grating", "mirror", 0.24, 1.1, function(D)
  local n = max(3, floor(2 * D.h / 0.11 + 0.5))
  local t = {}
  for i = 0, n - 1 do
    local y, q = -D.h + 2 * D.h * i / n, 2 * D.h / n
    t[#t+1] = 0.09; t[#t+1] = y; t[#t+1] = 0; t[#t+1] = y + 0.75 * q
  end
  D:poly("lux mirror body, lux grating body", cat(t, { 0.09, D.h, D.x2, D.h, D.x2, -D.h }))
end)
dev("transmissiongrating", "through", 0.14, 1.1, function(D)
  glassbox(D)
  D:line("lux grating lines", { D.x2, -D.h, D.x2, D.h })
end)
dev("prism", "prism", 1, 0.9, function(D)          -- Spitze bei +y, Basis bei -y
  local a, h = (D.x2 - D.x1) / 2, D.h
  D:poly("lux glass", { -a, -h, a, -h, 0, h })
end)

-- Empfaenger
dev("photodiode,detector", "sink", 0.42, 0.6, function(D)
  local t = { 0, -D.h }
  for i = 0, 16 do local w = rad(-90 + 180 * i / 16); t[#t+1] = 0.1 + (D.x2 - 0.1) * cos(w); t[#t+1] = D.h * sin(w) end
  t[#t+1] = 0; t[#t+1] = D.h
  D:poly("lux device, lux detector", t)
end)
dev("camera", "sink", 1.1, 0.7, function(D)
  D:rect("lux device dark", 0, -0.55 * D.h, 0.2, 0.55 * D.h)
  D:rect("lux device, lux camera body", 0.2, -D.h, D.x2, D.h)
  D:text((0.2 + D.x2) / 2, 0, text(D.m.text))
end)
dev("powermeter", "sink", 0.9, 0.9, function(D)
  box(D)
  local c, r = D.x2 / 2, 0.62 * D.h
  D:line("lux device line", D:arc(c, -0.1, r, 25, 155)); D:line("lux device line", { c, -0.25, c + 0.6 * r, 0.6 * r - 0.1 })
end)
dev("spectrometer", "sink", 1.3, 0.8, function(D)
  box(D)
  local t = text(D.m.text)
  if t then D:text(D.x2 / 2, 0, t) return end
  local q = { "blue", "green!70!black", "orange", "red" }
  for i, c in ipairs(q) do
    D:line("lux device line, draw=" .. c, { 0.3, 0, D.x2 - 0.2, D.h * (-0.7 + 1.4 * (i - 1) / 3) })
  end
end)
dev("screen", "sink", 0.08, 1.4, function(D) D:rect("lux device dark", 0, -D.h, D.x2, D.h) end)
dev("eye", "sink", 0.7, 0.7, function(D)
  local r = D.x2 / 2
  D:circle("lux eyeball symbol", r, 0, r)
  D:poly("lux glass", { 0.02, -0.45 * r, 0.12, 0, 0.02, 0.45 * r, -0.05, 0 })
end)

-- Fasern: ports = { in = { {x, y, Richtung} , ... }, out = ... } in Anteilen von L/2 und H/2
local function fib(names_, L, H, draw, extra)
  extra = extra or {}; extra.fiber = true
  dev(names_, "through", L, H, draw, extra)
end
dev("collimator", "either", 0.6, 0.5, function(D)
  local s = D.x1 < 0 and -1 or 1
  local a, b = 0.12 * s, (abs(D.x1 + D.x2)) * s
  D:poly("lux device", { a, -D.h, 0.7 * b, -D.h, b, -0.25 * D.h, b, 0.25 * D.h, 0.7 * b, D.h, a, D.h })
  local t = {}
  for i = 0, 10 do local y = -D.h + 2 * D.h * i / 10; t[#t+1] = -0.02 * s; t[#t+1] = y end
  for i = 0, 10 do local y = D.h - 2 * D.h * i / 10; t[#t+1] = a * (1 + 0.8 * (1 - (y / D.h) ^ 2)); t[#t+1] = y end
  D:poly("lux glass", t)
end)
local two = { { -1, 0.6 }, { -1, -0.6 } }
local twoo = { { 1, 0.6 }, { 1, -0.6 } }
local function strands(D, ya, yb)                  -- Fasern, die in der Mitte zusammenlaufen
  for _, a in ipairs(ya) do
    local t = {}
    for i = 0, 12 do local u = i / 12; local w = u * u * (3 - 2 * u)
      t[#t+1] = D.x1 + (D.x1 * -0.7) * u; t[#t+1] = D.h * (a + (0.12 * (a >= 0 and 1 or -1) - a) * w) end
    D:line("lux fiber", t)
  end
  for _, a in ipairs(yb) do
    local t = {}
    for i = 0, 12 do local u = i / 12; local w = u * u * (3 - 2 * u)
      t[#t+1] = D.x2 - D.x2 * 0.7 * u; t[#t+1] = D.h * (a + (0.12 * (a >= 0 and 1 or -1) - a) * w) end
    D:line("lux fiber", t)
  end
  D:rect("lux device, lux coupler body", 0.45 * D.x1, -0.35 * D.h, 0.45 * D.x2, 0.35 * D.h)
end
fib("coupler", 1.2, 0.7, function(D) strands(D, { 0.6, -0.6 }, { 0.6, -0.6 }) end, { ins = two, outs = twoo })
fib("fibersplitter", 1.2, 0.7, function(D) strands(D, { 0 }, { 0.6, -0.6 }) end, { outs = twoo })
fib("fibercombiner,wdm", 1.2, 0.7, function(D) strands(D, { 0.6, -0.6 }, { 0 }) end, { ins = two })
fib("circulator", 0.8, 0.8, function(D)
  D:circle("lux device", 0, 0, min(D.h, D.x2)); D:line("lux motion", D:arc(0, 0, 0.55 * D.h, 200, -60))
end, { ins = { { -1, 0 } }, outs = { { 1, 0 }, { 0, -1 } } })
fib("fiberamplifier,amplifier", 0.8, 0.8, function(D)
  D:poly("lux device", { D.x1, -D.h, D.x2, 0, D.x1, D.h }); D:text(D.x1 + 0.27, 0, text(D.m.text), false)
end)
fib("fiberisolator", 0.8, 0.5, function(D) box(D); D:arrow("", D.x1 + 0.15, 0, D.x2 - 0.15, 0) end)
fib("coil", 1, 1, function(D)
  local r = 0.36 * D.h / 0.5
  for i = -1, 1 do
    D.out[#D.out+1] = "\\path" .. opts("lux fiber", D.rest) .. " " .. P(D.p(i * 0.12, -D.h + 2 * r - r)) .. " circle[radius=" .. f4(r * D.s) .. "];"
  end
  D:line("lux fiber", { D.x1, -D.h, D.x2, -D.h })
end, { ins = { { -1, -1 } }, outs = { { 1, -1 } } })
fib("polcontroller", 1.5, 0.7, function(D)
  D:line("lux fiber", { D.x1, -D.h, D.x2, -D.h })
  for i = -1, 1 do D:circle("lux device", i * 0.46, -D.h + 0.24, 0.2); D:circle("lux fiber, fill=none", i * 0.46, -D.h + 0.24, 0.14) end
end, { ins = { { -1, -1 } }, outs = { { 1, -1 } } })
fib("fbg", 1, 0.4, function(D)
  D:line("lux fiber", { D.x1, 0, D.x2, 0 })
  for i = -4, 4 do D:line("lux device line", { i * 0.085, -D.h, i * 0.085, D.h }) end
end)
fib("fiberfilter", 0.7, 0.7, function(D)
  box(D)
  for i = -1, 1 do D:line("lux device line", D:sine(D.x1 + 0.12, D.x2 - 0.12, 0.06, i * 0.18 * D.h / 0.35)) end
  D:line("lux device line", { -0.08, 0.12 * D.h / 0.35, 0.08, 0.24 * D.h / 0.35 })
  D:line("lux device line", { -0.08, -0.24 * D.h / 0.35, 0.08, -0.12 * D.h / 0.35 })
end)
fib("attenuator", 0.6, 0.6, function(D)
  box(D); D:arrow("", D.x1 + 0.08, -0.75 * D.h, D.x2 - 0.08, 0.75 * D.h)
end)
fib("phasemodulator", 0.8, 0.6, function(D) textbox(D, "$\\varphi$") end)
fib("mzm", 1.3, 0.7, function(D)                   -- Mach-Zehnder-Modulator
  box(D)
  for _, s in ipairs{ 1, -1 } do
    D:line("lux fiber", { D.x1, 0, D.x1 + 0.2, 0, D.x1 + 0.4, 0.5 * s * D.h, D.x2 - 0.4, 0.5 * s * D.h, D.x2 - 0.2, 0, D.x2, 0 })
  end
end)
fib("connector", 0.24, 0.36, function(D) D:rect("lux device dark", D.x1, -D.h, D.x2, D.h) end)

-- Elektronik und Kaesten
local function elec(names_, L, H, draw) dev(names_, "through", L, H, draw, { electric = true }) end
elec("generator", 0.8, 0.8, function(D)
  D:circle("lux device", 0, 0, D.h); D:line("lux device line", D:sine(-0.6 * D.h, 0.6 * D.h, 0.4 * D.h))
end)
elec("mixer", 0.6, 0.6, function(D)
  D:circle("lux device", 0, 0, D.h); local q = D.h * math.sqrt(0.5)
  D:line("lux device line", { -q, -q, q, q }); D:line("lux device line", { -q, q, q, -q })
end)
elec("oscilloscope", 1.2, 0.9, function(D)
  box(D)
  D:rect("lux display", D.x1 + 0.1, -D.h + 0.12, D.x2 - 0.35, D.h - 0.12)
  D:line("lux trace", D:sine(D.x1 + 0.16, D.x2 - 0.41, 0.4 * D.h))
  for i = -1, 1 do D:circle("lux device dot", D.x2 - 0.17, i * 0.5 * D.h, 0.045) end
end)
elec("computer", 1.1, 1, function(D)
  D:rect("lux device", D.x1, -0.45 * D.h, D.x2, D.h)
  D:rect("lux display", D.x1 + 0.08, -0.45 * D.h + 0.08, D.x2 - 0.08, D.h - 0.08)
  D:poly("lux device", { D.x1 - 0.08, -D.h, D.x2 + 0.08, -D.h, D.x2, -0.6 * D.h, D.x1, -0.6 * D.h })
end)
dev("box", "through", 1.4, 0.8, function(D) textbox(D) end)

------------------------------------------------------------------------
-- Aufbau
------------------------------------------------------------------------
local devopts = set("length,height,size,angle,rotate,text,opening,curvature,f,flip,between")
local linkopts = set("type,arrows,width,white,wavelength,flip,bend,route,samples,range,fill")
local groupopts = set("pad")

cmd.setup = { opts = set("size,arrows,trace") }
function cmd.setup.build(W, m, args)
  local e = { kind = "setup", name = "lux-setup", m = m, names = {} }
  W.count = (W.count or 0)
  local devs, byname, links, grps, custom = {}, {}, {}, {}, {}
  local size0 = num(m.size, 1)
  local function newname(o, kind)
    if o.name and o.name ~= true then return trim(K.stripbraces(tostring(o.name))) end
    W.count = W.count + 1
    return "lux-" .. kind .. "-" .. W.count
  end
  for i = 1, #args, 4 do
    local kind, what, str, where = args[i], trim(args[i+1] or ""), args[i+2] or "", args[i+3] or ""
    if kind == "define" then
      local o = T.split(str, set("class,length,height,label"))
      local known = { source = 1, sink = 1, mirror = 1, through = 1, splitter = 1, cube = 1 }
      local c = trim(tostring(o.class or "through"))
      if not known[c] then warn("\\luxNewDevice: class=" .. c .. " unbekannt"); c = "through" end
      custom[what] = { class = c, L = num(o.length, 1), H = num(o.height, 0.8), label = text(o.label), macro = what }
    elseif kind == "device" then
      local o, rest = T.split(str, devopts)
      local d = custom[what] or S[what]
      if not d then warn("\\luxDevice: '" .. what .. "' unbekannt"); d = S.box; o.text = o.text or what end
      local s = num(o.size, 1) * size0
      local D = setmetatable({ kind = "device", type = what, d = d, m = o, rest = rest, s = s, where = where,
        name = newname(o, "device"), passes = {}, fibers = {}, values = {} }, Pen)
      D.h = num(o.height, d.H) / 2
      D.L = num(o.length, d.L)
      devs[#devs+1] = D; byname[D.name] = D
    elseif kind == "link" then
      local o, rest = T.split(str, linkopts)
      links[#links+1] = { kind = "link", m = o, rest = rest, where = where, name = newname(o, "link"), values = {} }
    elseif kind == "group" then
      local o, rest = T.split(str, groupopts)
      grps[#grps+1] = { m = o, rest = rest, where = where }
    end
  end

  -- 1. Stellen: Zahl, (x,y), Name, Name+(x,y), Name+(a:r), A!t!B, A|-B, A-|B
  local resolve
  local busy = {}
  local function place(D)
    if D.o then return D.o end
    if busy[D] then warn("Stelle von '" .. D.name .. "' haengt von sich selbst ab"); return { 0, 0 } end
    busy[D] = true
    D.o, D.seg = resolve(D.where)
    busy[D] = nil
    return D.o
  end
  local function offset(s)
    local a, r = s:match("^%((.-):(.*)%)$")
    if a then return add({ 0, 0 }, dir(num(a, 0)), num(r, 1)) end
    return T.point(W, s, { 0, 0 })
  end
  function resolve(s)                              -- Punkt, Richtung der Strecke, Geraet
    s = trim(K.stripbraces(trim(s)))
    local a, t, b = s:match("^(.-)!(.-)!(.*)$")
    if a then
      local p, q = resolve(a), resolve(b)
      return add(p, sub(q, p), num(t, 0.5)), unit(sub(q, p))
    end
    a, t, b = s:match("^(.-)(|%-)(.*)$")
    if not a then a, t, b = s:match("^(.-)(%-|)(.*)$") end
    if a and a ~= "" then
      local p, q = resolve(a), resolve(b)
      if t == "|-" then return { p[1], q[2] } end
      return { q[1], p[2] }
    end
    if s:sub(1, 1) ~= "(" then
      a, b = s:match("^(.-)%s*%+%s*(%(.*%))$")
      if a then
        local p, _, D = resolve(a)
        return add(p, offset(b)), nil, D
      end
    else
      local inner = trim(s:sub(2, -2))
      if byname[inner] then s = inner end
    end
    if byname[s] then return place(byname[s]), nil, byname[s] end
    local n, port = s:match("^(.+)%-([%a%d]+)$")
    if n and byname[n] then return place(byname[n]), nil, byname[n], port end
    return T.point(W, s, { 0, 0 })
  end
  for _, D in ipairs(devs) do place(D) end

  -- 2. Wege
  for _, l in ipairs(links) do
    l.type = trim(tostring(l.m.type or "beam"))
    if l.type ~= "beam" and l.type ~= "fiber" and l.type ~= "wire" then
      warn("\\luxLink: type=" .. l.type .. " unbekannt"); l.type = "beam" end
    l.stops = {}
    for s in (l.where .. "--"):gmatch("(.-)%-%-") do
      if trim(s) ~= "" then
        local p, _, D, port = resolve(s)
        l.stops[#l.stops+1] = { p = p, D = D, port = port }
      end
    end
    if #l.stops < 2 then warn("\\luxLink: mindestens zwei Stellen, getrennt durch --") end
    for i, q in ipairs(l.stops) do
      local a, b = l.stops[i-1], l.stops[i+1]
      q.din = a and len(sub(q.p, a.p)) > 1e-9 and unit(sub(q.p, a.p)) or nil
      q.dout = b and len(sub(b.p, q.p)) > 1e-9 and unit(sub(b.p, q.p)) or nil
      if q.D then
        local t = l.type == "beam" and q.D.passes or l.type == "fiber" and q.D.fibers
        if t then t[#t+1] = q; q.prev, q.next = a and a.p, b and b.p end
      end
    end
  end

  -- 3. Ausrichten
  local function turning(q) return q.din and q.dout and dot(q.din, q.dout) < 0.9998 end
  local function orient(D)
    local c, ps, d = D.d.class, D.passes, D.d
    local first = ps[1]
    local u
    if first then
      local din, dout = first.din, first.dout
      if c == "source" then u = dout or { -din[1], -din[2] }
      elseif c == "sink" then u = din or { -dout[1], -dout[2] }
      elseif c == "either" then
        D.sourcelike = not din
        u = din or dout
      elseif c == "retro" then
        local q
        for _, p in ipairs(ps) do if p.prev and p.next then q = p; break end end
        if q then u = unit(sub(add(D.o, D.o), add(q.prev, q.next))) else u = din or { -dout[1], -dout[2] } end
      elseif c == "mirror" or c == "splitter" or c == "cube" or c == "prism" then
        local n, ref = { 0, 0 }, nil
        for _, p in ipairs(ps) do
          if turning(p) then
            local q = unit(sub(p.dout, p.din))
            if ref and dot(q, ref) < 0 and c ~= "mirror" then q = { -q[1], -q[2] } end
            ref = ref or q
            n = add(n, q)
            D.pass = D.pass or p
          end
        end
        if ref and len(n) > 1e-6 then u = unit({ -n[1], -n[2] }) end
        if c == "cube" then
          local d0 = D.pass and D.pass.din or din or dout
          if u then D.flip = dot(perp(d0), D.pass.dout) < 0 end
          u = d0
        elseif not u then
          local d0 = din or dout
          if c == "mirror" then u = (din and dout) and dir(angle(d0) + 45) or din or { -dout[1], -dout[2] }
          else u = dir(angle(d0) + (d.tilt or 45)) end
        end
        if c == "prism" then                       -- Spitze weg von der Ablenkung
          u = D.pass and { u[2], -u[1] } or din or dout
        end
      else
        u = first.din and first.dout and add(first.din, first.dout) or first.din or first.dout
        u = len(u) < 1e-6 and first.din or unit(u)
      end
    elseif D.fibers[1] then
      local q = D.fibers[1]
      local a = c == "source" and (q.dout or q.din) or c == "sink" and (q.din or q.dout)
        or add(q.din or { 0, 0 }, q.dout or { 0, 0 })
      if len(a) < 1e-6 then a = q.din or q.dout end
      u = dir(90 * floor(angle(a) / 90 + 0.5))
      if c == "source" then u = q.dout and u or { -u[1], -u[2] } end
      if c == "sink" and not q.din then u = { -u[1], -u[2] } end
      if c == "either" then D.sourcelike = q.din ~= nil end
    elseif D.seg then
      u = D.seg
      if c == "splitter" then u = dir(angle(u) + (d.tilt or 45)) end
    end
    local w = u and angle(u) or 0
    if D.m.between then
      local g = T.groups(D.m.between)
      local A, B = resolve(g[1] or "0"), resolve(g[2] or "0")
      local n = add(unit(sub(A, D.o)), unit(sub(B, D.o)))
      if len(n) > 1e-9 then w = angle({ -n[1], -n[2] }) end
    end
    if D.m.angle then w = num(D.m.angle, 0) end
    w = w + num(D.m.rotate, 0)
    if D.m.flip ~= nil then D.flip = on(D.m.flip, true) end
    w = (w + 180) % 360 - 180
    D.w, D.u, D.v = w, dir(w), perp(dir(w))
    D.values.angle = w
    local o, s = D.o, D.s
    function D.p(x, y) return { o[1] + s * (x * D.u[1] + y * D.v[1]), o[2] + s * (x * D.u[2] + y * D.v[2]) } end
    -- Ausdehnung
    local L = D.L
    if c == "source" or (c == "either" and D.sourcelike) then D.x1, D.x2 = -L, 0
    elseif c == "sink" or c == "mirror" or c == "either" or c == "retro" then D.x1, D.x2 = 0, L
    else D.x1, D.x2 = -L / 2, L / 2 end
    if d.x1 then D.x1, D.x2 = d.x1, d.x2 end
    D.y1, D.y2 = d.y1 or -D.h, d.y2 or D.h
    if D.pass and c ~= "prism" then
      D.values.incidence = deg(math.acos(min(1, abs(dot(D.pass.din, D.pass.dout) >= 1 and 1
        or math.sqrt(max(0, (1 - dot(D.pass.din, D.pass.dout)) / 2))))))
    end
    if D.pass then D.values.deflection = deg(math.acos(max(-1, min(1, dot(D.pass.din, D.pass.dout))))) end
  end
  for _, D in ipairs(devs) do
    orient(D)
    W.ent[D.name] = D
    D.names = {}
    T.setpt(W, D, "", D.o)
    local xm = (D.x1 + D.x2) / 2
    T.setpt(W, D, "center", D.p(xm, 0))
    T.setpt(W, D, "in", D.p(D.x1, 0)); T.setpt(W, D, "out", D.p(D.x2, 0))
    T.setpt(W, D, "left", D.p(xm, D.y2)); T.setpt(W, D, "right", D.p(xm, D.y1))
    local d = D.d
    for _, q in ipairs{ { "in", d.ins }, { "out", d.outs } } do
      if q[2] and #q[2] > 0 then
        for i, p in ipairs(q[2]) do T.setpt(W, D, q[1] .. i, D.p(p[1] * D.L / 2, p[2] * D.h)) end
      end
    end
    for _, n in ipairs(D.names) do e.names[#e.names+1] = n end
  end

  -- 4. Verbindungen
  local function port(D, inward, q)                -- Anschluss einer Faser: Punkt, Richtung nach aussen
    local t = inward and D.d.ins or not inward and D.d.outs
    local back = inward and -1 or 1
    if D.d.class == "either" then back = D.sourcelike and -1 or 1; t = nil end
    if D.d.class == "source" then back = 1 elseif D.d.class == "sink" then back = -1; t = nil end
    if q.port and W.pts[D.name .. "-" .. q.port] then
      local p = W.pts[D.name .. "-" .. q.port]
      local i, k = q.port:match("^(%a+)(%d*)$")
      local a = (i == "in" and D.d.ins or i == "out" and D.d.outs or {})[tonumber(k) or 1]
      local dd = a and abs(a[1]) < 0.5 and { a[2] * D.v[1], a[2] * D.v[2] }
        or i == "left" and D.v or i == "right" and { -D.v[1], -D.v[2] }
        or i == "in" and { -D.u[1], -D.u[2] } or D.u
      return p, unit(dd)
    end
    if t and #t > 0 then
      local key = inward and "nin" or "nout"
      D[key] = (D[key] or 0) % #t + 1
      local a = t[D[key]]
      local dd = abs(a[1]) < 0.5 and { a[2] * D.v[1], a[2] * D.v[2] } or { a[1] * D.u[1], a[1] * D.u[2] }
      return D.p(a[1] * D.L / 2, a[2] * D.h), unit(dd)
    end
    return D.p(back < 0 and D.x1 or D.x2, 0), { back * D.u[1], back * D.u[2] }
  end
  local function side(D, target, q)                -- Draht: naechste Seite des Gehaeuses
    if q.port and W.pts[D.name .. "-" .. q.port] then
      local p = W.pts[D.name .. "-" .. q.port]
      return p, unit(sub(p, D.p((D.x1 + D.x2) / 2, 0)))
    end
    local xm, best = (D.x1 + D.x2) / 2, nil
    local c = D.d.class
    for _, s in ipairs{ { D.x2, 0, D.u, 1 }, { D.x1, 0, { -D.u[1], -D.u[2] }, -1 },
        { xm, D.y2, D.v, 0 }, { xm, D.y1, { -D.v[1], -D.v[2] }, 0 } } do
      local used = #D.passes > 0 and s[4] ~= 0
        and not (c == "sink" and s[4] == 1 or c == "source" and s[4] == -1 or c == "mirror" and s[4] == 1)
      if not used then
        local p = D.p(s[1], s[2])
        local to = sub(target, p)
        local cost = len(to) - 0.6 * dot(to, s[3])
        if not best or cost < best[3] then best = { p, s[3], cost } end
      end
    end
    D.wires = D.wires or {}; D.wires[#D.wires+1] = angle(best[2])
    return best[1], best[2]
  end
  for _, l in ipairs(links) do
    local st = l.stops
    l.segs = {}
    if #st >= 2 and l.type == "beam" then
      local pts, tan = {}, {}
      for i, q in ipairs(st) do
        local D = q.D
        local c = D and D.d.class
        local din, dout = q.din or q.dout, q.dout or q.din
        if not din then din = { 1, 0 }; dout = din end
        if c == "prism" and q.din and q.dout and turning(q) then
          local a, h = D.L / 4, 0
          pts[#pts+1] = D.p(-a, h); pts[#pts+1] = D.p(a, h)
          tan[#tan+1] = perp(din); tan[#tan+1] = perp(dout)
        elseif c == "retro" and q.din and q.dout then
          local ya = dot(sub(q.prev, D.o), D.v) / D.s
          local yb = dot(sub(q.next, D.o), D.v) / D.s
          for _, y in ipairs{ ya, yb } do
            pts[#pts+1] = D.p(D.x2 * (1 - min(1, abs(y) / D.h)), y)
            tan[#tan+1] = unit({ D.x2 * D.u[1] * (y > 0 and -1 or 1) + D.h * D.v[1], D.x2 * D.u[2] * (y > 0 and -1 or 1) + D.h * D.v[2] })
          end
        else
          pts[#pts+1] = q.p
          local t
          if D and (c == "mirror" or c == "splitter" or c == "cube") and q.din and q.dout and dot(q.din, q.dout) < 0.9998 then
            t = add(q.din, q.dout)
            t = len(t) < 1e-6 and perp(q.din) or unit(t)
          else
            t = add(perp(din), perp(dout))
            t = len(t) < 1e-6 and perp(din) or unit(t)
          end
          tan[#tan+1] = t
        end
      end
      l.pts, l.tan = pts, tan
      local s = 0
      for i = 2, #pts do s = s + len(sub(pts[i], pts[i-1])) end
      l.values.length = s
    elseif #st >= 2 then
      local s = 0
      for i = 1, #st - 1 do
        local A, B = st[i], st[i+1]
        local p, d1, q, d2
        if l.type == "fiber" then
          if A.D then p, d1 = port(A.D, false, A) else p = A.p end
          if B.D then q, d2 = port(B.D, true, B) else q = B.p end
        else
          if A.D then p, d1 = side(A.D, B.p, A) else p = A.p end
          if B.D then q, d2 = side(B.D, A.p, B) else q = B.p end
        end
        local function mid(X, Y)                   -- glatte Richtung an freien Punkten
          local g = add(X.din or { 0, 0 }, X.dout or { 0, 0 })
          return len(g) > 1e-6 and unit(g) or X.din or X.dout
        end
        if not d1 then d1 = mid(A) end
        if not d2 then local g = mid(B); d2 = { -g[1], -g[2] } end
        l.segs[i] = { p = p, d1 = d1, q = q, d2 = d2, freeA = not A.D, freeB = not B.D }
        s = s + len(sub(q, p))
      end
    end
    W.ent[l.name] = l
  end
  e.devs, e.links, e.groups, e.byname = devs, links, grps, byname

  -- Spiegel, Linsen (mit f) und Empfaenger auch fuer \luxRay
  if on(m.trace, false) then
    for _, D in ipairs(devs) do
      local a, b = D.p(0, D.y1), D.p(0, D.y2)
      local c, act = D.d.class, nil
      if c == "mirror" and D.type ~= "grating" then act = "mirror"
      elseif c == "sink" then act = "absorb"
      elseif D.m.f and c == "through" then act = "thinlens" end
      if act == "mirror" and D.m.f then act = "thinmirror" end
      if act then
        W.world:add({ name = D.name, surfaces = { { t = "seg", a = a, b = b, act = act, f = num(D.m.f, nil),
          front = (act == "mirror" or act == "thinmirror") and { -D.u[1], -D.u[2] } or nil } } })
      end
    end
  end
  return e
end

------------------------------------------------------------------------
-- Zeichnen
------------------------------------------------------------------------
-- Halbe Breiten je Wegpunkt aus width=0.4 oder width={0.2}{0.6}...
local function widths(l)
  local g = T.groups(l.m.width)
  local n = #l.pts
  local w = {}
  if #g == 0 then
    local x = num(l.m.width, 0)
    for i = 1, n do w[i] = x / 2 end
    return w
  end
  for i = 1, n do
    local u = n == 1 and 0 or (i - 1) / (n - 1) * (#g - 1)
    if #g == n then w[i] = num(g[i], 0) / 2
    else
      local j = min(#g - 1, floor(u)); if #g == 1 then w[i] = num(g[1], 0) / 2
      else w[i] = (num(g[j+1], 0) + (num(g[j+2], 0) - num(g[j+1], 0)) * (u - j)) / 2 end
    end
  end
  return w
end
local function drawbeam(W, e, l, out)
  local m, pts, tan = l.m, l.pts, l.tan
  if not pts then return end
  local arrows = m.arrows
  if arrows == nil then arrows = e.m.arrows end
  arrows = trim(tostring(arrows)) ~= "false" and arrows
  if arrows and not tonumber(arrows) then arrows = 0.42 end   -- Hin- und Rueckweg nicht aufeinander
  local wl = m.wavelength and T.wlstyle(W, T.nm(m.wavelength, W.nm))
  local style = opts("lux link", m.white and "lux white ray" or wl, l.rest)
  if not m.width then
    path(out, style, pts)
    T.arrows(out, pts, style, arrows, 0.6)
    return
  end
  -- breites Buendel: Querschnitt je Wegpunkt laengs tan, Seite bleibt laengs jeder Strecke erhalten
  local w = widths(l)
  local n = #pts
  local half = {}
  local sg = 1
  local function across(i, d) return dot(tan[i], perp(d)) end
  for i = 1, n do
    local d = unit(sub(pts[i < n and i + 1 or i], pts[i < n and i or i - 1]))
    if i > 1 then
      local a = unit(sub(pts[i], pts[i-1]))
      local before = across(i - 1, a) * sg
      sg = (before >= 0) == (across(i, a) >= 0) and 1 or -1
      d = a
    end
    half[i] = V.add({ 0, 0 }, tan[i], sg * w[i] / max(0.2, abs(across(i, d))))
  end
  local function at(i, q) return add(pts[i], half[i], q) end
  if m.white then
    local a, b = T.pair(m.range, 400, 690)
    local k = floor(num(m.samples, 24))
    local fl = on(m.flip, false) and -1 or 1
    for j = 0, k - 1 do
      local q1, q2 = fl * (2 * j / k - 1), fl * (2 * (j + 1) / k - 1)
      local c = T.wlcolor(W, a + (b - a) * (j + 0.5) / k)
      for i = 1, n - 1 do
        path(out, opts("lux spectrum", "fill=" .. c, "draw=" .. c), { at(i, q1), at(i + 1, q1), at(i + 1, q2), at(i, q2) }, true)
      end
    end
  else
    local fill = m.wavelength and "fill=" .. T.wlcolor(W, T.nm(m.wavelength, W.nm)) or nil
    for i = 1, n - 1 do path(out, opts("lux wide link", fill, l.rest), { at(i, -1), at(i + 1, -1), at(i + 1, 1), at(i, 1) }, true) end
    for _, q in ipairs{ -1, 1 } do
      local t = {}
      for i = 1, n do t[i] = at(i, q) end
      path(out, opts("lux link", "lux link edge", wl, l.rest), t)
    end
    T.arrows(out, pts, style, arrows, 0.6)
  end
end
local function drawfiber(l, out)
  local st = opts("lux fiber", l.rest)
  local b = num(l.m.bend, 1)
  for _, s in ipairs(l.segs) do
    local d = len(sub(s.q, s.p))
    local k = 0.42 * d * b
    if dot(s.d1, s.d2) > 0.5 then k = max(k, 0.75 * b) end        -- beide Enden zeigen gleich: Schleife
    out[#out+1] = "\\path" .. st .. " " .. P(s.p) .. " .. controls " .. P(add(s.p, s.d1, k)) .. " and "
      .. P(add(s.q, s.d2, k)) .. " .. " .. P(s.q) .. ";"
  end
end
local function drawwire(l, out)
  local st = opts("lux wire", l.rest)
  local route = trim(tostring(l.m.route or "auto"))
  for _, s in ipairs(l.segs) do
    local p, q = s.p, s.q
    local t = { p }
    local h1, h2 = abs(s.d1[1]) > 0.7, abs(s.d2[1]) > 0.7
    local dx, dy = q[1] - p[1], q[2] - p[2]
    local r = route
    if r == "auto" then
      if abs(dx) < 1e-3 or abs(dy) < 1e-3 then r = "straight"
      elseif s.freeA and not s.freeB then r = h2 and "vh" or "hv"
      elseif h1 and h2 and not s.freeB then r = "hvh" elseif not h1 and not h2 and not s.freeB then r = "vhv"
      elseif h1 then r = "hv" else r = "vh" end
    end
    if r == "hv" then t[2] = { q[1], p[2] } elseif r == "vh" then t[2] = { p[1], q[2] }
    elseif r == "hvh" then local x = p[1] + dx / 2; t[2] = { x, p[2] }; t[3] = { x, q[2] }
    elseif r == "vhv" then local y = p[2] + dy / 2; t[2] = { p[1], y }; t[3] = { q[1], y } end
    t[#t+1] = q
    path(out, st, t)
  end
end
-- Beschriftung: dort, wo keine Verbindung verlaeuft
local places = { 90, -90, 0, 180, 45, 135, -45, -135 }
local function reachof(D, a)                       -- Abstand vom Punkt o zum Rand in Richtung a
  local d = dir(a)
  local cx, cy = D.p((D.x1 + D.x2) / 2, (D.y1 + D.y2) / 2), nil
  local hx, hy = (D.x2 - D.x1) / 2 * D.s, (D.y2 - D.y1) / 2 * D.s
  local x, y = abs(dot(d, D.u)), abs(dot(d, D.v))
  return cx, hx * x + hy * y
end
local function placed(W, m, t, name) return Pl.pick(W.places, Pl.read(m.pos, m.dist, warn), Pl.visible(t), name) end
local function drawlabel(W, D, out)
  local t = text(D.m.label) or (D.m.label == nil and D.d.label) or nil
  if not t then return end
  local b = placed(W, D.m, t, D.name)
  if b and b.center then return node(out, opts("lux label", "anchor=center"), (reachof(D, 0)), t) end
  local a = b and (b.side and Pl.angles[b.side] or b.at)
  if not a then
    local rays = {}
    for _, q in ipairs(D.passes) do
      if q.din then rays[#rays+1] = angle({ -q.din[1], -q.din[2] }) end
      if q.dout then rays[#rays+1] = angle(q.dout) end
    end
    for _, q in ipairs(D.fibers) do
      if q.din then rays[#rays+1] = angle({ -q.din[1], -q.din[2] }) end
      if q.dout then rays[#rays+1] = angle(q.dout) end
    end
    for _, w in ipairs(D.wires or {}) do rays[#rays+1] = w end
    if #rays == 0 and D.seg then rays = { D.w, D.w + 180 } end
    local best = -1
    for i, c in ipairs(places) do
      local free = 180
      for _, r in ipairs(rays) do free = min(free, abs((c - r + 540) % 360 - 180)) end
      if D.d.class == "mirror" then free = free + 25 * dot(dir(c), D.u) end
      local _, far = reachof(D, c)
      local score = min(free, 90) - (i > 4 and 12 or 0) - 0.5 * i - 15 * far
      if score > best then best, a = score, c end
    end
  end
  local d = b and b.dist
  if d and d < 0 then a, d = a + 180, -d end
  local c, r = reachof(D, a)
  local anchor = (a + 180) % 360
  node(out, opts("lux label", "anchor=" .. f4(anchor), d and "inner sep=0pt"), add(c, dir(a), r + (d or 0)), t)
end
local function drawdevice(D, out)
  D.out = out
  if D.d.macro then
    out[#out+1] = "\\begin{scope}" .. opts("shift={" .. P(D.o) .. "}", "rotate=" .. f4(D.w), "scale=" .. f4(D.s), D.rest)
      .. "\\luxUseDevice{" .. D.d.macro .. "}\\end{scope}"
  else D.d.draw(D) end
end
cmd.setup.placed = true
function cmd.setup.draw(W, e, out)
  for _, g in ipairs(e.groups) do
    local x1, y1, x2, y2 = huge, huge, -huge, -huge
    for _, n in ipairs(list(g.where)) do
      local D = e.byname[n]
      local ps = D and { D.p(D.x1, D.y1), D.p(D.x2, D.y1), D.p(D.x2, D.y2), D.p(D.x1, D.y2) } or { T.point(W, n, { 0, 0 }) }
      for _, p in ipairs(ps) do x1, y1, x2, y2 = min(x1, p[1]), min(y1, p[2]), max(x2, p[1]), max(y2, p[2]) end
    end
    if x1 < huge then
      local d = num(g.m.pad, 0.25)
      path(out, opts("lux group", g.rest), { { x1 - d, y1 - d }, { x2 + d, y1 - d }, { x2 + d, y2 + d }, { x1 - d, y2 + d } }, true)
      local t = text(g.m.label)
      if t then
        -- links und rechts mittig, oben und unten buendig mit dem linken oder rechten Rand des Kastens
        local b = placed(W, g.m, t)
        local pos = b and (b.side or b.at and Pl.side(b.at)) or "above"
        local e = b and b.dist
        if e and e < 0 then pos, e = Pl.opposite(pos), -e end
        local sep, r = e and "inner sep=0pt", d + (e or 0)
        if b and b.center then node(out, opts("lux label", "anchor=center"), { (x1 + x2) / 2, (y1 + y2) / 2 }, t)
        elseif pos == "left" then node(out, opts("lux label", "anchor=east", sep), { x1 - r, (y1 + y2) / 2 }, t)
        elseif pos == "right" then node(out, opts("lux label", "anchor=west", sep), { x2 + r, (y1 + y2) / 2 }, t)
        else
          local up, right = pos:find("above"), pos:find("right")
          node(out, opts("lux label", "anchor=" .. (up and "south " or "north ") .. (right and "east" or "west"), sep),
            { right and x2 + d or x1 - d, up and y2 + r or y1 - r }, t)
        end
      end
    end
  end
  for _, l in ipairs(e.links) do
    if l.type == "wire" then drawwire(l, out) elseif l.type == "fiber" then drawfiber(l, out) end
  end
  for _, l in ipairs(e.links) do if l.type == "beam" then drawbeam(W, e, l, out) end end
  for _, D in ipairs(e.devs) do if on(D.m.draw, true) then drawdevice(D, out) end end
  for _, D in ipairs(e.devs) do if on(D.m.draw, true) then drawlabel(W, D, out) end end
  for _, l in ipairs(e.links) do                   -- Name an der laengsten Strecke
    local t, ps = text(l.m.label), l.pts
    if t and not ps and l.segs[1] then ps = { l.segs[1].p, l.segs[1].q } end
    if t and ps then
      local b, k = -1, 1
      for i = 1, #ps - 1 do local d = len(sub(ps[i+1], ps[i])); if d > b then b, k = d, i end end
      local d = unit(sub(ps[k+1], ps[k]))
      local a, p = placed(W, l.m, t), add(ps[k], sub(ps[k+1], ps[k]), 0.5)
      if a and a.at then p, d = Pl.along(ps, a.at); d = dir(d) end      -- Zahl: Stelle auf der ganzen Verbindung
      node(out, opts("lux label", Pl.tikz(a, abs(d[1]) > 0.7 and "above" or "right", true)), p, t)
    end
  end
end

T.devices = S
end
