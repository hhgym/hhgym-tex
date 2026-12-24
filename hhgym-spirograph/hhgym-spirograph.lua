-- hhgym-spirograph.lua -- Rechenkern von hhgym-spirograph
-- Copyright (C) 2026. LaTeX Project Public License 1.3c oder spaeter.
--
-- Wird von hhgym-spirograph.sty ueber \hhgym@luacompute (hhgym-base) aufgerufen:
-- M.run{cmd=..., o={<Optionen als Text>}, args={...}, lang=..., solutions=...}
-- schreibt eine TeX-Datei mit fertigen Pfaden (ein Aufruf je Bild).
--
-- Geometrie: Beide Koerper (Kranz/Rad/Stange) sind durch die Bogenlaenge
-- beschriebene Teilkurven ("Formen").  Form F: F.L Umfang, F.r mittlerer Radius,
-- F.rin Inkreisradius, F.at(s) -> x, y, th, k (Punkt, Tangentenwinkel stetig in s,
-- Kruemmung; Durchlauf gegen den Uhrzeigersinn, F.at(0) auf der positiven
-- x-Achse), F.breaks = Stellen mit Kruemmungssprung.  Gleitfreies Rollen heisst:
-- gleiche Bogenlaengen, gemeinsame Tangente.
--
-- Die Bibliotheken hhgym-spirograph-<name>.lua liefern je eine Funktion(H), die
-- in H.commands Befehle und in H.shapes Formen eintraegt.
local M = {}
local K = require("hhgym-base")
local cos, sin, tan, acos, pi, abs, max, min, ceil, floor, sqrt =
  math.cos, math.sin, math.tan, math.acos, math.pi, math.abs, math.max, math.min,
  math.ceil, math.floor, math.sqrt
local concat = table.concat
local rad = pi / 180
local warn = K.warner("hhgym-spirograph")

local H = { commands = {}, shapes = {}, warn = warn }
-- Befehl -> Bibliothek
local LIB = { nested = "nested", rubberband = "rubberband", harmonograph = "harmonograph",
  lissajous = "harmonograph", spherical = "sphere", gcdtable = "worksheet",
  euclid = "worksheet", predict = "worksheet", match = "worksheet" }

-- ------------------------------------------------------------------ Ausgabe
local function num(x) return K.fmt(x, 4) end
H.fmt = num
-- Pfad: Liste von Pfadbefehlen, mehrere je Zeile (kurze Zeilen fuer pdfLaTeX)
local Path = {}
Path.__index = Path
local function newpath() return setmetatable({}, Path) end
function Path:M(x, y) self[#self + 1] = "\\spM{" .. num(x) .. "}{" .. num(y) .. "}" return self end
function Path:L(x, y) self[#self + 1] = "\\spL{" .. num(x) .. "}{" .. num(y) .. "}" return self end
function Path:C(a, b, c, d, e, f)
  self[#self + 1] = "\\spC{" .. num(a) .. "}{" .. num(b) .. "}{" .. num(c) .. "}{" .. num(d)
    .. "}{" .. num(e) .. "}{" .. num(f) .. "}"
  return self
end
function Path:Z() self[#self + 1] = "\\spZ" return self end
function Path:O(x, y, r)
  self[#self + 1] = "\\spO{" .. num(x) .. "}{" .. num(y) .. "}{" .. num(r) .. "}"
  return self
end
function Path:poly(pts, closed)
  for i, p in ipairs(pts) do if i == 1 then self:M(p[1], p[2]) else self:L(p[1], p[2]) end end
  if closed then self:Z() end
  return self
end
-- glatte Kurve f: t -> x, y, x', y' als kubische Boegen (Hermite).
-- cuts = Unterteilung {t0, t1, ...}; an ihren Stellen darf die Ableitung springen
function Path:smooth(f, cuts, n)
  for i = 1, #cuts - 1 do
    local a, b = cuts[i], cuts[i + 1]
    local e = (b - a) * 1e-7
    local m = max(1, type(n) == "function" and n(a, b) or n)
    local h = (b - a) / m
    local x0, y0, u0, v0 = f(a + e)
    if i == 1 then self:M(x0, y0) end
    for j = 1, m do
      local x1, y1, u1, v1 = f(j == m and b - e or a + j * h)
      self:C(x0 + u0 * h / 3, y0 + v0 * h / 3, x1 - u1 * h / 3, y1 - v1 * h / 3, x1, y1)
      x0, y0, u0, v0 = x1, y1, u1, v1
    end
  end
  return self
end
function Path:str()
  local out, line = {}, {}
  for i, s in ipairs(self) do
    line[#line + 1] = s
    if #line == 6 or i == #self then out[#out + 1] = concat(line); line = {} end
  end
  return concat(out, "%\n")
end
H.newpath = newpath

-- Ergebnisdatei: Zeilen sammeln
local Out = {}
Out.__index = Out
local function newout() return setmetatable({}, Out) end
function Out:raw(s) self[#self + 1] = s end
-- Teil zeichnen: role = ring, wheel, ... (Stile "every <role>" und "<role>")
function Out:draw(role, path, extra)
  if #path == 0 then return end
  self:raw("\\spiro@draw{" .. role .. "}{" .. (extra or "") .. "}{%\n" .. path:str() .. "}%")
end
function Out:value(name, v)
  if type(v) == "number" then v = num(v) end
  self:raw("\\spiro@val{" .. name .. "}{" .. v .. "}%")
end
function Out:box(x1, y1, x2, y2)
  self:raw("\\spiro@box{" .. num(x1) .. "}{" .. num(y1) .. "}{" .. num(x2) .. "}{" .. num(y2) .. "}%")
end

-- ------------------------------------------------------------------ Optionen
-- Optionen als Text; Ausdruecke mit Winkeln in Grad
local function options(o)
  local O = {}
  function O.str(k) return K.trim(o[k] or "") end
  function O.num(k, default)
    local s = O.str(k)
    if s == "" or s == "auto" then return default end
    local v, err = K.eval(s)
    if v == nil then warn(k .. ": " .. (err or "keine Zahl")); return default end
    return v
  end
  function O.int(k, default)
    local v = O.num(k, default)
    return v and floor(v + 0.5)
  end
  function O.bool(k) return K.bool(o[k], false) and O.str(k) ~= "" end
  function O.list(k)
    local r = {}
    for _, s in ipairs(K.splittop(K.stripbraces(o[k] or ""))) do
      s = K.trim(s)
      if s ~= "" then r[#r + 1] = K.stripbraces(s) end
    end
    return r
  end
  return O
end
H.options = options
local function evalnum(s, default)
  local v, err = K.eval(s)
  if v == nil then warn(err or "Zahl erwartet: " .. tostring(s)); return default or 0 end
  return v
end
H.evalnum = evalnum

local function gcd(a, b) while b ~= 0 do a, b = b, a % b end return a end
H.gcd = gcd
-- x ~ p/q (Kettenbruch, q <= 1000)
local function fraction(x, qmax)
  qmax = qmax or 1000
  local s = x < 0 and -1 or 1
  x = abs(x)
  local p0, q0, p1, q1, y = 0, 1, 1, 0, x
  for _ = 1, 40 do
    local a = floor(y + 1e-9)
    local p2, q2 = a * p1 + p0, a * q1 + q0
    if q2 > qmax then break end
    p0, q0, p1, q1 = p1, q1, p2, q2
    if abs(x - p1 / q1) < 1e-9 * max(1, x) or y - a < 1e-9 then break end
    y = 1 / (y - a)
  end
  return s * p1, q1
end
H.fraction = fraction

-- ------------------------------------------------------------------ Formen
local function circle(r)
  return { L = 2 * pi * r, r = r, rin = r, circle = true, breaks = {},
    at = function(s)
      local t = s / r
      return r * cos(t), r * sin(t), t + pi / 2, 1 / r
    end }
end
local function line()
  return { L = math.huge, r = math.huge, rin = math.huge, breaks = {},
    at = function(s) return s, 0, 0, 0 end }
end
H.circle = circle
-- Form aus dem Text einer Option, z. B. "stadium, ratio=2"; Umfang 2 pi r
local function shape(text, r)
  text = K.stripbraces(text or "")
  if text == "" then return circle(r) end
  local P = K.parse(text)
  local name = P.order[1] and P.order[1].k or "circle"
  if name == "circle" then return circle(r) end
  if not next(H.shapes) then require("hhgym-spirograph-shapes")(H) end
  local make = H.shapes[name]
  if not make then warn("Form '" .. name .. "' unbekannt"); return circle(r) end
  local first = P.order[1].v
  return make(2 * pi * r, function(k, default)
    local v = P.map[k]
    if v == nil and k == "ratio" then v = first end
    if v == nil or v == true then return default end
    return evalnum(v, default)
  end)
end
H.shape = shape

-- ------------------------------------------------------------------ Rollen
-- F fester, G rollender Koerper; mode inside|outside|rack|around.
-- pose(s) -> cx, cy, phi, px, py, dphi/ds  (s = Bogenlaenge auf F,
-- u0 = Verschiebung der Startstelle auf G)
local function rolling(mode, F, G, u0)
  local side = mode == "outside" and -1 or 1
  u0 = u0 or 0
  return function(s)
    local px, py, th, kf = F.at(s)
    local qx, qy, tg, kg = G.at(side * s + u0)
    local phi = th - tg + (side < 0 and pi or 0)
    local c, sn = cos(phi), sin(phi)
    return px - c * qx + sn * qy, py - sn * qx - c * qy, phi, px, py, kf - side * kg
  end
end
H.rolling = rolling
-- Stellen in [a, b], an denen die Kruemmung von F oder G springt
local function cuts(F, G, side, u0, a, b)
  local t = { a, b }
  local function add(S, f)
    for _, w in ipairs(S.breaks) do
      -- f(k): Stelle s zum Parameter w + k L
      local k1, k2 = f(a), f(b)
      if k1 > k2 then k1, k2 = k2, k1 end
      for k = ceil((k1 - w) / S.L), floor((k2 - w) / S.L) do
        local u = w + k * S.L
        local s = S == F and u or side * (u - u0)
        if s > a + 1e-9 and s < b - 1e-9 then t[#t + 1] = s end
      end
    end
  end
  add(F, function(s) return s end)
  if G ~= F then add(G, function(s) return side * s + u0 end) end
  table.sort(t)
  local r = { t[1] }
  for i = 2, #t do if t[i] - r[#r] > 1e-9 or i == #t then r[#r + 1] = t[i] end end
  return r
end

-- ------------------------------------------------------------------ Zahnraeder
-- G: { shape, Z, m, alpha (Bogenmass), teeth, profile, internal, phase }
--   phase = 0: Zahn bei s = 0, 1/2: Luecke bei s = 0
-- -> Punktliste im Koerpersystem
local function inv(a) return tan(a) - a end
local function gearpoints(g)
  local F, m, al = g.shape, g.m, g.alpha
  local p = pi * m
  local n = g.internal and -1 or 1          -- Zahn zeigt nach aussen / innen
  local function place(s, h, w)             -- Punkt in Hoehe h, Breite w (Laenge)
    local x, y, th, k = F.at(s)
    local nx, ny, tx, ty = n * sin(th), -n * cos(th), cos(th), sin(th)
    local kk = n * k                        -- Kruemmung, positiv = Mitte hinter dem Zahn
    if abs(kk) < 1e-9 then return { x + h * nx + w * tx, y + h * ny + w * ty } end
    local rho = 1 / kk
    local r1 = rho + h
    local a = w / r1
    local mx, my = x - rho * nx, y - rho * ny
    local c, sn = r1 * cos(a), r1 * sin(a)
    return { mx + c * nx + sn * tx, my + c * ny + sn * ty }
  end
  local ta = tan(al)
  local hs, ws = {}, {}                     -- Flanke vom Fuss zum Kopf
  local pts = {}
  for j = 0, g.Z - 1 do
    local s = (j + (g.phase or 0)) * p
    if g.profile == "involute" then
      local _, _, _, k = F.at(s)
      local kk = n * k
      hs, ws = {}, {}
      local flat = abs(kk) * m < 1e-6
      local rho = flat and 0 or 1 / kk
      local rb = abs(rho) * cos(al)
      local steps = flat and 1 or 6
      for i = 0, steps do
        local h = -1.25 * m + 2.25 * m * i / steps
        local w
        if flat then w = p / 4 - h * ta
        else
          local r1 = max(abs(rho + h), rb)
          local d = inv(al) - inv(acos(min(1, rb / r1)))
          w = (p / 4 / abs(rho) + (rho > 0 and d or -d)) * abs(rho + h)
        end
        if w < 0 then                       -- Zahn wird spitz: hier endet er
          hs[#hs + 1], ws[#ws + 1] = h, 0
          break
        end
        hs[#hs + 1], ws[#ws + 1] = h, min(w, 0.49 * p)
      end
    else
      hs = { -1.25 * m, m }
      ws = { min(0.49 * p, p / 4 + 1.25 * m * ta), max(0.08 * m, p / 4 - m * ta) }
    end
    for i = 1, #hs do pts[#pts + 1] = place(s, hs[i], -ws[i]) end
    for i = #hs, 1, -1 do pts[#pts + 1] = place(s, hs[i], ws[i]) end
  end
  return pts
end
H.gearpoints = gearpoints

-- Koerperpunkte bewegen
local function moved(pts, cx, cy, phi)
  if not cx then return pts end
  local c, s, r = cos(phi), sin(phi), {}
  for i, q in ipairs(pts) do r[i] = { cx + c * q[1] - s * q[2], cy + s * q[1] + c * q[2] } end
  return r
end
H.moved = moved
-- glatte Parallelkurve der Form im Abstand h (nach aussen), bewegt
local function outline(path, F, h, cx, cy, phi)
  cx, cy, phi = cx or 0, cy or 0, phi or 0
  if F.circle then return path:O(cx, cy, F.r + h) end
  local c, s = cos(phi), sin(phi)
  local t = { 0 }
  for _, b in ipairs(F.breaks) do if b > 1e-9 and b < F.L - 1e-9 then t[#t + 1] = b end end
  t[#t + 1] = F.L
  path:smooth(function(u)
    local x, y, th, k = F.at(u)
    local ct, st = cos(th), sin(th)
    x, y = x + h * st, y - h * ct
    local v = 1 + h * k
    local dx, dy = v * ct, v * st
    return cx + c * x - s * y, cy + s * x + c * y, c * dx - s * dy, s * dx + c * dy
  end, t, function(a, b) return ceil((b - a) / F.L * (F.fine or 24)) end)
  return path:Z()
end
H.outline = outline
-- Zahnrad (Zaehne oder Teilkurve) an einen Pfad haengen
local function gear(path, g, cx, cy, phi)
  if g.teeth then return path:poly(moved(gearpoints(g), cx, cy, phi), true) end
  return outline(path, g.shape, 0, cx, cy, phi)
end
H.gear = gear
-- aeusserer Rand eines Zahnkranzes: Breite ueber dem Teilkreis
local function rim(m, r) return max(4 * m, 0.12 * r) end
H.rim = rim

-- Stiftloch k: Abstand und Winkel im Rad.  spiral: eigene Anordnung;
-- original: d = r(1 - k/n), Winkel 60 Grad je Loch wie in pst-spirograph
local function hole(L, k)
  if L.layout == "original" then
    return L.r * (1 - k / L.n), k * 60 * rad
  end
  return 0.85 * (L.r - 1.25 * L.m) * (1 - k / (L.n + 0.5)), -k * 40 * rad
end
local function holeradius(L)
  local d = L.layout == "original" and L.r or 0.85 * (L.r - 1.25 * L.m)
  return min(0.05 * L.r, 0.4 * d / L.n + 0.02)
end
H.hole, H.holeradius = hole, holeradius
local function holes(path, L, cx, cy, phi)
  local hr = holeradius(L)
  for k = 0, L.n - 1 do
    local d, a = hole(L, k)
    -- Loecher, die in die Verzahnung reichen, nicht ausstanzen
    if d + hr < L.r - 1.25 * L.m then
      path:O(cx + d * cos(phi + a), cy + d * sin(phi + a), hr)
    end
  end
  return path
end
H.holes = holes

-- ------------------------------------------------------------------ Farben
local function hsb(h, s, b)
  h = (h % 1) * 6
  local i, f = floor(h), h - floor(h)
  local p, q, t = b * (1 - s), b * (1 - s * f), b * (1 - s * (1 - f))
  local c = ({ [0] = { b, t, p }, { q, b, p }, { p, b, t }, { p, q, b }, { t, p, b }, { b, p, q } })[i]
  return num(c[1]) .. "," .. num(c[2]) .. "," .. num(c[3])
end
H.hsb = hsb
-- Kurve f auf [a, b] zeichnen; index = laufende Nummer (Farbliste);
-- cutf(a, b) -> Unterteilung; n = Boegen je Abschnitt.
-- rainbow/fade teilen die Kurve in gleich lange Parameterabschnitte.
function H.curve(out, O, f, a, b, cutf, n, index)
  local nseg = O.int("rainbow", 0)
  local fade = O.num("fade")
  local rb = nseg > 0
  if fade and not rb then nseg = 60 end
  nseg = max(1, nseg)
  local colors = O.list("colors")
  local color = #colors > 0 and "color=" .. colors[(index or 0) % #colors + 1] or ""
  local sat, bri = O.num("rainbow saturation", 0.85), O.num("rainbow brightness", 0.8)
  for i = 1, nseg do
    local t0, t1 = a + (b - a) * (i - 1) / nseg, a + (b - a) * i / nseg
    if t1 > t0 then
      local w = (i - 0.5) / nseg
      local extra = ""
      if rb then
        out:raw("\\definecolor{spiro@hue}{rgb}{" .. hsb(w, sat, bri) .. "}%")
        extra = "color=spiro@hue"
      end
      if fade then extra = extra .. ",draw opacity=" .. num(1 - (1 - fade) * w) end
      out:raw("\\spiro@curve{" .. color .. "}{" .. extra .. "}{%\n"
        .. newpath():smooth(f, cutf and cutf(t0, t1) or { t0, t1 }, n):str() .. "}%")
    end
  end
end
-- Laenge der Kurve (Simpson)
function H.length(f, t)
  local sum = 0
  for i = 1, #t - 1 do
    local a, b = t[i], t[i + 1]
    local e = (b - a) * 1e-7
    local n = 2 * max(4, ceil(400 / (#t - 1)))
    for j = 0, n do
      local _, _, u, v = f(j == 0 and a + e or j == n and b - e or a + (b - a) * j / n)
      sum = sum + (b - a) / n / 3 * ((j == 0 or j == n) and 1 or j % 2 == 1 and 4 or 2) * sqrt(u * u + v * v)
    end
  end
  return sum
end

-- ------------------------------------------------------------------ Aufbau
-- Beschreibung eines Spirographen aus den Optionen.
--   Z1, Z2 Zaehnezahlen (fester, rollender Koerper), rf, rg mittlere Radien
local function setup(O, spec)
  local S = spec
  S.F = S.mode == "rack" and line() or shape(S.fshape, S.rf)
  S.G = shape(S.gshape, S.rg)
  S.side = S.mode == "outside" and -1 or 1
  S.L1 = S.mode == "rack" and 2 * pi * S.rg or S.F.L
  S.g = gcd(S.Z1, S.Z2)
  S.rounds = S.Z2 // S.g
  S.lobes = S.Z1 // S.g
  -- Weg
  local start = O.num("start", 0)
  local auto = S.mode == "rack" and 3 or S.rounds
  S.fullturns = O.num("turns", auto)
  local turns = S.fullturns * O.num("progress", 1)
  local len = O.num("rack length")
  if S.mode == "rack" then
    S.a = start
    S.full = len or 2 * pi * S.rg * S.fullturns
    S.b = S.a + S.full * O.num("progress", 1)
  else
    S.a = start / 360 * S.F.L
    S.full = S.F.L * S.fullturns
    S.b = S.a + S.F.L * turns
  end
  S.shift = O.num("start tooth", 0) * S.G.L / S.Z2
  S.holes = { r = S.G.rin, m = S.m, n = max(1, O.int("hole count", 9)), layout = O.str("hole layout") }
  if S.G.circle then S.holes.r = S.rg end
  return S
end
-- Stift: Abstand und Winkel
local function pen(O, S, k)
  local pa = O.num("pen angle", 0) * rad
  if S.pen then return S.pen, pa end
  local p = O.num("pen")
  if p == nil and S.mode == "around" then p = 1.35 end
  if p then return p * S.rg, pa end
  local d, a = hole(S.holes, evalnum(k))
  return d, a + pa
end
-- Kurve des Stifts (d, al): f(s), Unterteilung, Bogenzahl
local function pencurve(O, S, d, al, shift, rot)
  local pose = rolling(S.mode, S.F, S.G, shift)
  local cr, sr = cos(rot or 0), sin(rot or 0)
  local function f(s)
    local cx, cy, phi, px, py, w = pose(s)
    local x, y = cx + d * cos(phi + al), cy + d * sin(phi + al)
    local u, v = -w * (y - py), w * (x - px)
    return cr * x - sr * y, sr * x + cr * y, cr * u - sr * v, sr * u + cr * v
  end
  local N = O.num("samples", 24)
  local fine = (S.F.circle or S.mode == "rack") and S.G.circle and 1 or 1.6
  -- |Drehung| + Umlauf je Laenge
  local rate = (1 / S.rg + (S.mode == "rack" and 0 or 1 / S.rf)) / (2 * pi) * N * fine
  return f, function(a, b)
    if b < a then
      local t = cuts(S.F, S.G, S.side, shift, b, a)
      local r = {}
      for i = #t, 1, -1 do r[#r + 1] = t[i] end
      return r
    end
    return cuts(S.F, S.G, S.side, shift, a, b)
  end, function(a, b) return ceil(abs(b - a) * rate - 1e-6) end
end
-- Passt das Rad ueberall?  (Kruemmung des Rads >= Kruemmung des Kranzes)
local function collision(S)
  if (S.F.circle or S.mode == "rack") and S.G.circle then return false end
  local L = min(S.F.L * S.rounds, S.F.L * 12)
  if S.mode == "rack" then L = S.G.L end
  local n = 1440
  for i = 0, n do
    local s = S.a + L * (i + 0.37) / n
    local _, _, _, kf = S.F.at(s)
    local _, _, _, kg = S.G.at(S.side * s + S.shift)
    local d = kg - S.side * kf             -- innen: kg - kf, aussen: kg + kf
    if S.mode == "around" then d = -d end
    if d < -1e-6 then return true end
  end
  return false
end

-- Arm (Kapsel) vom Abstand d0 bis ueber den Stift hinaus
local function capsule(path, x0, y0, x1, y1, w)
  local a = math.atan(y1 - y0, x1 - x0)
  local pts = {}
  for i = 0, 12 do
    local t = a - pi / 2 + pi * i / 12
    pts[#pts + 1] = { x1 + w * cos(t), y1 + w * sin(t) }
  end
  for i = 0, 12 do
    local t = a + pi / 2 + pi * i / 12
    pts[#pts + 1] = { x0 + w * cos(t), y0 + w * sin(t) }
  end
  return path:poly(pts, true)
end
H.capsule = capsule

local function gears(O, S)
  local al, prof = O.num("pressure angle", 20) * rad, O.str("tooth profile")
  local function g(shp, Z, internal, phase)
    return { shape = shp, Z = Z, m = S.m, alpha = al, teeth = S.teeth and O.bool("show teeth"),
      profile = prof, internal = internal, phase = phase }
  end
  return g
end

-- fester Koerper
local function drawfixed(out, O, S)
  local g, p = gears(O, S), newpath()
  if S.mode == "rack" then
    local xa, xb = min(S.a, S.b) - 1.3 * S.rg, max(S.a, S.b) + 1.3 * S.rg
    if O.bool("fixed box") then xa, xb = min(S.a, S.a + S.full) - 1.3 * S.rg, max(S.a, S.a + S.full) + 1.3 * S.rg end
    local th = max(4 * S.m, 0.4 * S.rg)
    local P = pi * S.m
    local ja, jb = floor(xa / P), ceil(xb / P)
    local pts = { { (ja - 0.5) * P, -1.25 * S.m - th } }
    if g(S.F).teeth then
      local F = { at = function(s) return s + ja * P, 0, 0, 0 end }
      pts[#pts + 1] = { (ja - 0.5) * P, -1.25 * S.m }
      for _, q in ipairs(gearpoints{ shape = F, Z = jb - ja + 1, m = S.m, internal = true,
          alpha = O.num("pressure angle", 20) * rad, profile = O.str("tooth profile") }) do
        pts[#pts + 1] = q
      end
      pts[#pts + 1] = { (jb + 0.5) * P, -1.25 * S.m }
    else
      pts[#pts + 1] = { (ja - 0.5) * P, 0 }
      pts[#pts + 1] = { (jb + 0.5) * P, 0 }
    end
    pts[#pts + 1] = { (jb + 0.5) * P, -1.25 * S.m - th }
    out:draw("ring", p:poly(pts, true))
  elseif S.mode == "inside" then
    gear(p, g(S.F, S.Z1, true, 0))
    out:draw("ring", outline(p, S.F, rim(S.m, S.rf)))
  elseif S.mode == "outside" then
    gear(p, g(S.F, S.Z1, false, 0))
    out:draw("ring", p:O(0, 0, 0.12 * S.F.rin))
  else   -- around: Rad fest, mit Schraube
    out:draw("wheel", gear(p, g(S.F, S.Z1, false, 0.5)))
    local r = 0.14 * S.F.rin
    out:draw("screw", newpath():O(0, 0, r):M(-r, 0):L(r, 0):M(0, -r):L(0, r))
  end
end
-- rollender Koerper an der Stelle s
local function drawrolling(out, O, S, s)
  local cx, cy, phi = rolling(S.mode, S.F, S.G, S.shift)(s)
  local g, p = gears(O, S), newpath()
  if S.mode == "around" then
    gear(p, g(S.G, S.Z2, true, 0), cx, cy, phi)
    out:draw("ring", outline(p, S.G, rim(S.m, S.rg), cx, cy, phi))
  else
    gear(p, g(S.G, S.Z2, false, 0.5), cx, cy, phi)
    if S.showholes then holes(p, S.holes, cx, cy, phi) end
    out:draw("wheel", p)
  end
end
-- Reichweite des rollenden Koerpers in Richtung w (Koerpersystem)
local function reach(S, w)
  if S.G.circle then return S.rg end
  local best, br = 10, S.rg
  for i = 0, 719 do
    local x, y = S.G.at(S.G.L * i / 720)
    local d = abs((math.atan(y, x) - w + pi) % (2 * pi) - pi)
    if d < best then best, br = d, sqrt(x * x + y * y) end
  end
  return br
end
local function drawpen(out, O, S, s, d, al)
  local cx, cy, phi = rolling(S.mode, S.F, S.G, S.shift)(s)
  local x, y = cx + d * cos(phi + al), cy + d * sin(phi + al)
  local ux, uy = cos(phi + al), sin(phi + al)
  local edge = reach(S, al) + (S.mode == "around" and rim(S.m, S.rg) or 0)
  local arm = O.str("arm")
  local hr = holeradius(S.holes) * 1.15
  local w = O.num("arm width", 0.2) * min(S.rg, S.mode == "around" and 2 * S.rf or S.rg)
  local from = S.mode == "around" and edge - rim(S.m, S.rg) * 0.4 or 0
  local solid = d > from and (arm == "true" or (arm == "auto" and d > 1.02 * edge))
  if solid then
    out:draw("arm", capsule(newpath(), cx + from * ux, cy + from * uy, x, y, w / 2))
  end
  if S.mode ~= "around" or not solid then
    out:draw("pen arm", newpath():M(cx, cy):L(x, y))
  end
  out:draw("pen hole", newpath():O(x, y, hr))
end
local function drawcircles(out, O, S, s)
  local pose = rolling(S.mode, S.F, S.G, S.shift)
  local cx, cy, phi = pose(s)
  local p = newpath()
  if S.mode == "rack" then
    local xa, xb = min(S.a, S.b) - 1.3 * S.rg, max(S.a, S.b) + 1.3 * S.rg
    p:M(xa, 0):L(xb, 0)
    if S.G.circle then p:M(xa, S.rg):L(xb, S.rg) end
  else
    outline(p, S.F, 0)
    if S.F.circle and S.G.circle then
      local x, y = pose(0)
      p:O(0, 0, sqrt(x * x + y * y))
    end
  end
  if not (S.F.circle or S.mode == "rack") or not S.G.circle then   -- Bahn des Mittelpunkts
    local f, cf, n = pencurve(O, S, 0, 0, S.shift)
    p:smooth(f, cf(S.a, S.b), n)
  end
  outline(p, S.G, 0, cx, cy, phi)
  out:draw("circles", p)
end
-- fester Rahmen: Bild des ganzen Ablaufs, unabhaengig von progress
local function fixedbox(out, O, S, d)
  local pose = rolling(S.mode, S.F, S.G, S.shift)
  local x1, y1, x2, y2 = 1e9, 1e9, -1e9, -1e9
  local function add(x, y, r)
    x1, y1, x2, y2 = min(x1, x - r), min(y1, y - r), max(x2, x + r), max(y2, y + r)
  end
  local ro = 0
  for i = 0, 59 do local x, y = S.G.at(S.G.L * i / 60); ro = max(ro, sqrt(x * x + y * y)) end
  local wheel = O.bool("show wheel") and ro + (S.mode == "around" and rim(S.m, S.rg) or S.m) or 0
  local hr = O.bool("show pen") and max(wheel, d + O.num("arm width", 0.2) * S.rg) or max(wheel, d)
  for i = 0, 720 do
    local x, y = pose(S.a + S.full * i / 720)
    add(x, y, hr)
  end
  if S.mode ~= "rack" and O.bool("show ring") then
    local r = S.mode == "inside" and rim(S.m, S.rf) or S.m
    for i = 0, 240 do local x, y = S.F.at(S.F.L * i / 240); add(x, y, r) end
  elseif O.bool("show ring") then
    add((x1 + x2) / 2, 0, 0); y1 = min(y1, -1.25 * S.m - max(4 * S.m, 0.4 * S.rg))
  end
  out:box(x1 - 0.05, y1 - 0.05, x2 + 0.05, y2 + 0.05)
end

-- alles zeichnen
local function drawall(out, O, S)
  S.showholes = S.teeth and O.bool("show holes")
  if collision(S) then
    warn("Das Rad passt nicht ueberall in die Bahn (Kruemmung zu klein); "
      .. "Rad verkleinern oder Form runder machen")
  end
  local hs = O.list("holes")
  if #hs == 0 then hs = { "0" } end
  local lastd, lastal = pen(O, S, hs[#hs])
  if O.bool("fixed box") then
    local dm = 0
    for _, k in ipairs(hs) do dm = max(dm, (pen(O, S, k))) end
    fixedbox(out, O, S, dm)
  end
  local f0, cf0 = pencurve(O, S, lastd, lastal, S.shift)
  local round = S.F.circle or S.mode == "rack"
  out:value("lobes", S.lobes)
  out:value("turns", S.rounds)
  out:value("gcd", S.g)
  local spins
  if S.mode == "outside" then spins = (S.Z1 + S.Z2) // S.g
  elseif S.mode == "rack" then spins = (S.b - S.a) / S.G.L
  else spins = abs(S.Z1 - S.Z2) // S.g end
  out:value("spins", spins)
  out:value("R", S.mode == "around" and S.rg or S.rf)
  out:value("r", S.mode == "around" and S.rf or S.rg)
  out:value("ratio", S.mode == "around" and S.rg / S.rf or S.rf / S.rg)
  out:value("d", lastd)
  out:value("length", S.b ~= S.a and H.length(f0, cf0(S.a, S.b)) or 0)
  if S.mode ~= "around" then
    if O.bool("show ring") then drawfixed(out, O, S) end
    if O.bool("show circles") then drawcircles(out, O, S, S.b) end
    if O.bool("show wheel") then drawrolling(out, O, S, S.b) end
  else
    if O.bool("show wheel") then drawfixed(out, O, S) end
    if O.bool("show ring") then drawrolling(out, O, S, S.b) end
    if O.bool("show circles") then drawcircles(out, O, S, S.b) end
  end
  if O.bool("show curve") and S.b ~= S.a then
    local nc, idx = max(1, O.int("copies", 1)), 0
    local ct = O.num("copy teeth")
    if not ct and not (round and S.G.circle) then ct = 1 end
    local ca = O.num("copy angle")
    ca = ca and ca * rad or 2 * pi / (max(1, S.lobes) * nc)
    for _, k in ipairs(hs) do
      local d, al = pen(O, S, k)
      for i = 0, nc - 1 do
        local f, cf, n
        if ct then f, cf, n = pencurve(O, S, d, al, S.shift + i * ct * S.G.L / S.Z2)
        else f, cf, n = pencurve(O, S, d, al, S.shift, i * ca) end
        H.curve(out, O, f, S.a, S.b, cf, n, idx)
        idx = idx + 1
      end
    end
  end
  if O.bool("show pen") then drawpen(out, O, S, S.b, lastd, lastal) end
end
H.drawall = drawall

-- ------------------------------------------------------------------ Befehle
local function teethnumber(O, key, default)
  local z = max(1, O.int(key, default))
  if O.bool("even teeth") and z % 2 == 1 and z > 1 then z = z - 1 end
  return z
end
H.teethnumber = teethnumber
-- Beschreibung S aus Zaehnezahlen
function H.spiroscene(out, O)
  local Zr, Zw, m = teethnumber(O, "ring teeth", 96), teethnumber(O, "wheel teeth", 36), O.num("module", 0.1)
  local mode = O.str("mode")
  if (mode == "inside" or mode == "around") and Zw >= Zr then
    out:raw("\\spiro@toobig{" .. Zw .. "}{" .. Zr .. "}%")
    return nil
  end
  local s = { mode = mode, m = m, teeth = true }
  if mode == "around" then
    s.Z1, s.Z2, s.fshape, s.gshape = Zw, Zr, O.str("wheel shape"), O.str("ring shape")
  else
    s.Z1, s.Z2, s.fshape, s.gshape = Zr, Zw, O.str("ring shape"), O.str("wheel shape")
  end
  s.rf, s.rg = m * s.Z1 / 2, m * s.Z2 / 2
  return setup(O, s)
end
function H.commands.spirograph(out, O)
  local S = H.spiroscene(out, O)
  if S then drawall(out, O, S) end
end
function H.commands.trochoid(out, O, args)
  local R, r, d = evalnum(args[1]), evalnum(args[2], 1), evalnum(args[3])
  local mode = O.str("mode")
  local p, q = fraction(R / r)
  if mode == "rack" or p == 0 then p, q = 1, 1 end
  drawall(out, O, setup(O, { mode = mode, m = 0.05 * r, teeth = false, Z1 = p, Z2 = q,
    rf = R, rg = r, pen = d, fshape = "", gshape = "" }))
end
function H.commands.gear(out, O)
  local z, m = teethnumber(O, "teeth", 24), O.num("module", 0.1)
  local r = m * z / 2
  local F = shape(O.str("shape"), r)
  local internal = O.bool("internal")
  local rot = O.num("gear angle", 0) * rad
  local p = newpath()
  gear(p, { shape = F, Z = z, m = m, alpha = O.num("pressure angle", 20) * rad, teeth = O.bool("show teeth"),
    profile = O.str("tooth profile"), internal = internal, phase = 0 }, 0, 0, rot)
  if internal then outline(p, F, rim(m, r), 0, 0, rot)
  elseif O.bool("show holes") then
    holes(p, { r = F.rin, m = m, n = O.int("hole count", 9), layout = O.str("hole layout") }, 0, 0, rot)
  end
  out:draw("gear", p, "\\spiro@extra")
  if O.bool("show circles") then out:draw("circles", outline(newpath(), F, 0, 0, 0, rot)) end
end

function M.run(P)
  local out = newout()
  if not H.commands[P.cmd] and LIB[P.cmd] then require("hhgym-spirograph-" .. LIB[P.cmd])(H) end
  H.lang, H.solutions = P.lang or "de", P.solutions
  H.commands[P.cmd](out, options(P.o), P.args or {})
  local f = assert(io.open(P.outfile, "w"))
  f:write(K.cachehead(P.hash), "\n", concat(out, "\n"), "\n")
  f:close()
end
M.H = H
return M
