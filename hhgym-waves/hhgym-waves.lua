-- hhgym-waves.lua -- Rechenkern von hhgym-waves (Wellen entlang einer Linie)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Aufrufe aus TeX:
--   T.run{cmd=, defs={{name, spec}, ...}, opts=, args={...}, versus=, a=, b=, hash=, outfile=}
--        schreibt eine TeX-Datei mit PGF-Code (gelesen von hhgym-waves.sty)
--   T.value(defs, name, key)   Wert als Text fuer \waveValue
-- Die Wellenrechnung steht in hhgym-base-waves.lua, Lesen und Ausgabe in hhgym-base-draw.lua.
local T = {}
local K = require("hhgym-base")
local D = require("hhgym-base-draw")
local Pl = require("hhgym-base-place")
local W = require("hhgym-base-waves")
local N = require("hhgym-base-num")
local R = D.reader("hhgym-waves")
local warn, num, fmt, trim = R.warn, R.num, K.fmt, K.trim
local pi, abs, sqrt, floor, ceil, min, max = math.pi, math.abs, math.sqrt, math.floor, math.ceil, math.min, math.max
T.K, T.D, T.W, T.R = K, D, W, R
-- Bibliotheken: Datei hhgym-waves-<name>.lua, sie ergaenzt T.known, T.kinds und T.cmd

------------------------------------------------------------------------
-- 1. Wellen aus einer Beschreibung
------------------------------------------------------------------------
-- Zahl oder Groesse mit Einheit (dann in SI-Einheiten)
local function quantity(v, default)
  if v == nil or v == true then return default end
  local x = K.eval(v)
  if x then return x end
  local q, err = require("hhgym-base-units").quantity(v)
  if q then return q end
  warn("Angabe '" .. tostring(v) .. "' nicht lesbar" .. (err and " (" .. tostring(err) .. ")" or ""))
  return default
end
T.quantity = quantity

local build
local function lookup(defs, name, upto)
  name = trim(name)
  for i = upto, 1, -1 do
    if trim(defs[i][1]) == name then return build(defs, defs[i][2], i - 1) end
  end
  return build(defs, name, upto)
end
local ends = { fixed = -1, free = 1 }
local function factor(v)
  if v == nil or v == true then return -1 end
  return ends[v] or num(v, -1)
end
local known = D.set("wavelength;frequency;period;speed;amplitude;phase;damping;time damping;direction;start;shape;" ..
  "pulse;width;center;packet;spread;medium;depth;tension;sum;reflect;standing;end;at;u;step;reference")
T.known, T.kinds = known, {}      -- T.kinds.<schluessel>(m, defs, upto) -> Objekt
local kindlibs = { oscillator = "oscillations", member = "oscillations",
  sources = "tank", plane = "tank", slits = "tank", openings = "tank", incidence = "tank", moving = "tank",
  resonator = "modes", signal = "signals", fourier = "signals", sample = "signals", demodulate = "signals",
  rectify = "signals", lowpass = "signals", product = "signals",
  grid = "moire", moire = "moire", file = "data", fit = "data",
  sound = "acoustics", water = "space", seismic = "space" }

function build(defs, spec, upto)
  local O = K.parse(spec)
  local m = O.map
  if #O.order == 1 and m[O.order[1].k] == true and not known[O.order[1].k] and not kindlibs[O.order[1].k] then
    warn("Welle '" .. spec .. "' unbekannt")
    return nil
  end
  local kind
  local function usekind(key, lib)
    if not T.kinds[key] then require("hhgym-waves-" .. lib)(T) end
    kind = T.kinds[key]
  end
  for key, lib in pairs(kindlibs) do if m[key] then usekind(key, lib) end end
  if m.basin then usekind("basin", "tank") end       -- enthaelt auch sources, plane oder slits
  if type(m.oscillator) == "string" and not T.oscillators[m.oscillator] then require("hhgym-waves-chaos")(T) end
  for _, it in ipairs(O.order) do
    if not known[it.k] then warn("Schluessel '" .. it.k .. "' in einer Wellenbeschreibung unbekannt") end
  end
  if kind then return kind(m, defs, upto) end
  local A = quantity(m.amplitude, 1)
  local dir = m.direction == "left" and -1 or 1
  if m.sum then
    local L = {}
    for _, n in ipairs(K.splittop(m.sum)) do
      local o = lookup(defs, K.stripbraces(trim(n)), upto)
      if o then L[#L + 1] = o end
    end
    if #L == 0 then return nil end
    local o = W.sum(L)
    o.timeonly = true          -- nur Zeitsignale: auch die Summe ist eines
    for _, p in ipairs(L) do if not p.timeonly then o.timeonly = nil end end
    return o
  elseif m.reflect or m.standing then
    local o = lookup(defs, m.reflect or m.standing, upto)
    if not o then return nil end
    local r = W.reflect(o, quantity(m.at, 0), factor(m["end"]))
    return m.reflect and r or W.sum({ o, r })
  elseif m.u then
    local h = quantity(m.step, 0.05)
    return W.custom(R.fun(m.u, "x,t"), h, h)
  elseif m.pulse then
    local c = quantity(m.speed, 1)
    if m.pulse ~= true and not W.pulses[m.pulse] then warn("Wellenberg '" .. m.pulse .. "' unbekannt") end
    return W.pulse({ A = A, c = c, width = quantity(m.width, 1), x0 = quantity(m.center, 0), dir = dir,
      shape = m.pulse ~= true and m.pulse or "gauss" })
  end
  -- Wellenlaenge, Frequenz, Geschwindigkeit: aus zweien folgt die dritte
  local lam, f, c = quantity(m.wavelength), quantity(m.frequency), quantity(m.speed)
  if not f and m.period then f = 1 / quantity(m.period, 1) end
  if m.packet then
    lam = lam or 1
    local k0 = 2 * pi / lam
    c = c or 1
    local om = W.dispersion(m.medium, { c = c, depth = quantity(m.depth), tension = quantity(m.tension) })
    return W.packet({ A = A, k0 = k0, dk = k0 * num(m.spread, 0.1), omega = om, x0 = quantity(m.center, 0),
      phi = math.rad(num(m.phase, 0)) })
  end
  if lam and f and c and abs(lam * f - c) > 1e-6 * abs(c) then
    warn("wavelength, frequency und speed passen nicht zusammen; speed wird neu berechnet")
  end
  if not (lam and f) then
    c = c or 1
    if not lam and not f then lam = 2 end
    lam, f = lam or c / f, f or c / lam
  end
  if m.shape and not W.shapes[m.shape] then warn("Wellenform '" .. tostring(m.shape) .. "' unbekannt") end
  -- reference=space: A sin(kx - wt + phi); reference=time: A sin(wt - kx + phi)
  local phi, tref = math.rad(num(m.phase, 0)), m.reference == "time"
  if tref then phi = pi - phi end
  local o = W.harmonic({ A = A, k = 2 * pi / lam, w = 2 * pi * f, phi = phi, dir = dir,
    damp = quantity(m.damping, 0), tdamp = quantity(m["time damping"], 0), shape = m.shape,
    start = m.start and quantity(m.start, 0) or nil })
  o.tref = tref
  return o
end
T.lookup = lookup

-- kennzeichnende Schwingung (fuer Angaben wie 0.25T und 0.5lambda)
local function base(o, key)
  if o[key] then return o[key] end
  for _, m in ipairs(o.members or {}) do
    local v = base(m, key)
    if v then return v end
  end
end
-- "0.25T" -> Zeit, "1.5lambda" -> Ort
local function scaled(o, v, default, suffix, key)
  if type(v) == "string" then
    local s = trim(K.stripbraces(v)):match("^(.-)%s*%*?%s*" .. suffix .. "$")
    if s and (s == "" or s == "-" or K.eval(s)) then
      local q = base(o, key)
      if not q then warn("Welle ohne Periode: '" .. v .. "' nicht moeglich") return default end
      return (s == "" and 1 or s == "-" and -1 or K.eval(s)) * 2 * pi / q
    end
  end
  return quantity(v, default)
end
local function timeof(o, v, d) return scaled(o, v, d or 0, "T", "w") end
local function placeof(o, v, d) return scaled(o, v, d or 0, "lambda", "k") end

------------------------------------------------------------------------
-- 2. Zeichenbefehle
------------------------------------------------------------------------
local cmd = {}
T.cmd = cmd
local out
T.scaled, T.timeof, T.placeof, T.base = scaled, timeof, placeof, base
local function sty(base_, rest) return (rest and rest ~= "") and (base_ .. "," .. rest) or base_ end
local function get(q, i) return lookup(q.defs, q.args[i or 1], #q.defs) end
local function member(i) return "wave component " .. ((i - 1) % 6 + 1) end

-- Ansicht: y ueber x (Momentbild) oder y ueber t (Schwingung an einem Ort)
--   V.g(o)(s) Auslenkung, V.a, V.b Bereich, V.h Schrittweite, V.breaks(o), V.env(o)(s)
local common = "time;at;versus;domain;solution;"
local function viewof(q, m, o)
  local V = { time = (m.versus or q.versus) == "time" or o.timeonly }
  local conv = function(v, d) return (V.time and timeof or placeof)(o, v, d) end
  V.conv = conv
  if m.domain then V.a, V.b = R.range(m.domain, conv) end
  if not V.a then
    if q.a then V.a, V.b = q.a, q.b
    else V.a, V.b = 0, 2 * 2 * pi / (base(o, V.time and "w" or "k") or pi) end
    if not V.time then
      V.a, V.b = max(V.a, o.xmin or V.a), min(V.b, o.xmax or V.b)
    end
  end
  V.t, V.x = timeof(o, m.time), placeof(o, m.at)
  function V.g(p) if V.time then return function(s) return p.f(V.x, s) end end
    return function(s) return p.f(s, V.t) end end
  function V.env(p)
    if p.env then return function(s) return p.env(V.time and s or V.t) end end
    if V.time then return function(s) return W.envelope(p, V.x, s) end end
    return function(s) return W.envelope(p, s, V.t) end end
  function V.breaks(p) if V.time then return p.breakst(V.x, V.a, V.b) end return p.breaksx(V.t, V.a, V.b) end
  function V.h(p) return V.time and p.ht or p.hx end
  function V.graph(p, shift)
    local g = V.g(p)
    local f = shift and shift ~= 0 and function(s) return g(s) + shift end or g
    return D.graph(f, V.a, V.b, V.h(p), V.breaks(p))
  end
  return V
end
local function amplitude(o, V)
  local g, y = V.g(o), 0
  for i = 0, 400 do y = max(y, abs(g(V.a + (V.b - V.a) * i / 400))) end
  return y
end

local function envelope(o, V, style, shift)
  if not (o.psi or o.env) then warn("Einhuellende gibt es nur fuer sinusfoermige Wellen") return end
  local e = V.env(o)
  shift = shift or 0
  -- Knicke an Nullstellen der Einhuellenden und an der Wellenfront
  local h, br = V.h(o) / 2, V.breaks(o)
  for _, z in ipairs(N.extrema(e, V.a, V.b, max(20, ceil((V.b - V.a) / h)))) do
    if z.kind == "min" and z.y < 1e-3 * (o.A or 1) then br[#br + 1] = z.x end
  end
  for _, s in ipairs({ 1, -1 }) do
    out:run(style, D.graph(function(x) return shift + s * e(x) end, V.a, V.b, h, br))
  end
end

T.sty, T.get, T.member, T.viewof, T.envelope, T.common = sty, get, member, viewof, envelope, common

local K_draw = D.set(common .. "envelope;members;direction;direction at;label;label at;shift")
function cmd.draw(q)
  local o = get(q)
  if not o then return end
  local m, rest = D.split(q.opts, K_draw)
  local V = viewof(q, m, o)
  local sh = quantity(m.shift, 0)
  if m.members then
    for i, p in ipairs(o.members or {}) do out:run(member(i), V.graph(p, sh)) end
  end
  if m.envelope then envelope(o, V, "wave envelope", sh) end
  out:run(sty("wave line", rest), V.graph(o, sh))
  if m.direction then
    local d = m.direction == "left" and -1 or m.direction == "right" and 1 or o.dir or 1
    local x = V.conv(m["direction at"], (V.a + V.b) / 2)
    out:emit("\\draw[wave direction] " .. out:co({ x, sh + 1.25 * (o.A or amplitude(o, V)) }) ..
      " ++(" .. (d > 0 and "-" or "") .. "0.5cm,0) -- ++(" .. (d < 0 and "-" or "") .. "1cm,0);")
  end
  if m.label then
    -- eine Zahl in pos ist die Stelle zwischen Anfang (0) und Ende (1) der Kurve, x=2.5 der Wert auf der Achse
    local x, a = V.conv(m["label at"], V.b), q.places and q.places:label(Pl.visible(m.label))
    local at = a and (a.x or a.at and V.a + (V.b - V.a) * a.at)
    local style = sty("wave label", at and "above" or "right")
    if at then x, style = at, Pl.restyle(setmetatable({ at = false }, { __index = a }), style) .. ",hhgym fixed" end
    out:node(style, { x, sh + V.g(o)(x) }, m.label)
  end
end

function cmd.envelope(q)
  local o = get(q)
  if not o then return end
  local m, rest = D.split(q.opts, D.set(common .. "shift"))
  envelope(o, viewof(q, m, o), sty("wave envelope", rest), quantity(m.shift, 0))
end

local K_nodes = D.set(common .. "antinodes;nodes;labels;lines;height")
function cmd.nodes(q)
  local o = get(q)
  if not o then return end
  if not o.psi then warn("Knoten gibt es nur fuer sinusfoermige Wellen") return end
  local m, rest = D.split(q.opts, K_nodes)
  m.versus = "space"
  local V = viewof(q, m, o)
  local kn, ba = W.nodes(o, V.a, V.b, V.t)
  local function put(L, style, name, sign)
    for i, p in ipairs(L) do
      if m.lines then
        local h = m.height and quantity(m.height) or 1.1 * (o.A or amplitude(o, V))
        out:line(style .. " line", { p.x, -h }, { p.x, h })
      end
      out:node(sty("wave dot," .. style, rest), { p.x, 0 })
      if m.labels then
        out:node("wave label,below", { p.x, 0 }, "$" .. sign .. "_{" .. i .. "}$")
      end
      out:coordinate(name .. i, { p.x, 0 })
    end
  end
  if K.bool(m.nodes, true) then put(kn, "wave node", "node-", "K") end
  if m.antinodes then put(ba, "wave antinode", "antinode-", "B") end
end

local K_point = D.set(common .. "name;label;velocity;displacement;scale")
function cmd.point(q)
  local o = get(q)
  if not o then return end
  local m, rest = D.split(q.opts, K_point)
  local V = viewof(q, m, o)
  local L = R.list(q.args[2], V.conv)
  for i, s in ipairs(L) do
    local y = V.g(o)(s)
    if m.displacement then out:line("wave displacement", { s, 0 }, { s, y }) end
    if m.velocity then
      local x, t = V.time and V.x or s, V.time and s or V.t
      local v = N.deriv(function(z) return o.f(x, z) end, t, 1e-4 * o.ht)
      local d = v / (base(o, "w") or 1) * num(m.scale, 1)
      if abs(d) > 1e-3 then out:line("wave velocity", { s, y }, { s, y + d }) end
    end
    out:node(sty("wave dot,wave point", rest), { s, y })
    if m.label then
      out:node(sty("wave label", "above right"), { s, y }, m.label)
    end
    if m.name then out:coordinate(m.name .. (#L > 1 and "-" .. i or ""), { s, y }) end
  end
end

-- Schwingende Teilchen des Traegers
local K_part = D.set(common .. "longitudinal;spacing;rows;row sep;scale;rest;arrows;shift;random;seed;mark")
function cmd.particles(q)
  local o = get(q)
  if not o then return end
  local m, rest = D.split(q.opts, K_part)
  m.versus = "space"
  local V = viewof(q, m, o)
  local g = V.g(o)
  local d, sh, sc = quantity(m.spacing, (V.b - V.a) / 40), quantity(m.shift, 0), num(m.scale, 1)
  local rows, rs = max(1, floor(num(m.rows, 1))), quantity(m["row sep"], 0.25)
  local rnd = m.random and N.rng(floor(num(m.seed, 1))).uniform
  local jit = m.random and num(m.random, 0.9) or 0
  local mark = {}
  for _, i in ipairs(R.list(m.mark)) do mark[floor(i + 0.5)] = true end
  local n = floor((V.b - V.a) / d + 1e-6)
  for r = 1, rows do
    for i = 0, n do
      local x, y = V.a + i * d, sh + (r - (rows + 1) / 2) * rs
      if rnd then
        x = x + (rnd() - 0.5) * jit * d
        y = y + (rnd() - 0.5) * jit * rs
      end
      local u = sc * g(x)
      local p = m.longitudinal and { x + u, y } or { x, y + u }
      if m.rest then out:node("wave dot,wave rest", { x, y }) end
      if m.arrows then
        local e = p
        local z = { x, y }
        if m.arrows == "velocity" then
          local v = sc * N.deriv(function(t) return o.f(x, t) end, V.t, 1e-4 * o.ht) / (base(o, "w") or 1)
          z, e = p, m.longitudinal and { p[1] + v, p[2] } or { p[1], p[2] + v }
        end
        if abs(e[1] - z[1]) + abs(e[2] - z[2]) > 0.02 then
          out:line(m.arrows == "velocity" and "wave velocity" or "wave displacement", z, e)
        end
      end
      out:node(sty("wave dot,wave particle" .. (mark[i + 1] and ",wave marked" or ""), rest), p)
    end
  end
end

-- Verdichtungen und Verduennungen einer Laengswelle: Dichteaenderung -du/dx
local K_dens = D.set(common .. "height;shift;samples;frame")
function cmd.density(q)
  local o = get(q)
  if not o then return end
  local m, rest = D.split(q.opts, K_dens)
  m.versus = "space"
  local V = viewof(q, m, o)
  local g = V.g(o)
  local n, h, sh = floor(num(m.samples, 160)), quantity(m.height, 0.6), quantity(m.shift, 0)
  local st = (V.b - V.a) / n
  local v, vm = {}, 1e-12
  for i = 1, n do
    local x = V.a + (i - 0.5) * st
    v[i] = -(g(x + st / 2) - g(x - st / 2)) / st
    vm = max(vm, abs(v[i]))
  end
  local i = 1
  while i <= n do
    local p, j = floor((v[i] / vm + 1) * 25 + 0.5) * 2, i
    while j < n and floor((v[j + 1] / vm + 1) * 25 + 0.5) * 2 == p do j = j + 1 end
    -- kleine Ueberlappung gegen helle Fugen
    local x2 = min(V.b, V.a + j * st + (j < n and 0.5 * st or 0))
    out:rect(sty("fill=wavedense!" .. p .. "!wavethin", rest), V.a + (i - 1) * st, sh - h / 2, x2, sh + h / 2)
    i = j + 1
  end
  if m.frame then out:rect("wave frame", V.a, sh - h / 2, V.b, sh + h / 2) end
end

-- Auslenkungen aneinandersetzen
local K_add = D.set(common .. "separation")
function cmd.addition(q)
  local L, all = {}, nil
  for _, n in ipairs(K.splittop(K.stripbraces(q.args[1]))) do
    local o = lookup(q.defs, n, #q.defs)
    if o then L[#L + 1] = o end
  end
  if #L == 0 then return end
  all = W.sum(L)
  if #L == 1 and L[1].members then L = L[1].members end
  local m, rest = D.split(q.opts, K_add)
  local x0 = m.at
  m.at = nil
  if (m.versus or q.versus) == "time" then warn("\\waveAddition zeigt Momentbilder (versus=space)") end
  m.versus = "space"
  local V = viewof(q, m, all)
  local sep = num(m.separation, 2)
  for _, x in ipairs(R.list(x0 or "1", V.conv)) do
    local y = 0
    for i, o in ipairs(L) do
      local u = V.g(o)(x)
      if abs(u) > 1e-3 then
        out:track(x, y); out:track(x, y + u)
        out:emit(("\\draw[%s,wave addition,xshift=%spt] (%s,%s) -- (%s,%s);"):format(sty(member(i), rest),
          fmt((i - (#L + 1) / 2) * sep, 3), fmt(x, 5), fmt(y, 5), fmt(x, 5), fmt(y + u, 5)))
      end
      y = y + u
    end
    out:node("wave dot,wave point", { x, y })
  end
end

-- Zeigerdiagramm; die Hoehe der Zeigerspitze ist die Auslenkung. psi ~ exp(-iwt) dreht
-- im Uhrzeigersinn, gezeichnet wird an der Hochachse gespiegelt: Drehung gegen den Uhrzeigersinn
local K_ph = D.set(common .. "center;components;project;circle;circles;angle;labels;label")
function cmd.phasor(q)
  local o = get(q)
  if not o then return end
  if not o.psi then warn("Zeiger gibt es nur fuer sinusfoermige Wellen") return end
  local m, rest = D.split(q.opts, K_ph)
  local V = viewof(q, m, o)
  local c = R.point(m.center) or { -2, 0 }
  local function psi(p) local a, b = p.psi(V.x, V.t) return -a, b end
  local re, im = psi(o)
  local parts = {}
  if K.bool(m.components, true) then
    for i, p in ipairs(o.members or {}) do parts[i] = { psi(p) } end
  end
  local r = sqrt(re * re + im * im)
  local ro = 0
  for _, p in ipairs(parts) do ro = ro + sqrt(p[1] ^ 2 + p[2] ^ 2) end
  if #parts == 0 then ro = r end
  -- x-Einheit im Diagramm = y-Einheit, damit Kreise rund bleiben
  out:open("shift={" .. out:co(c) .. "},wave square units")
  out:track(-1.15 * ro, -1.15 * ro)
  out:track(1.15 * ro, 1.15 * ro)
  if K.bool(m.circle, not m.circles) then
    out:emit("\\draw[wave circle] (0,0) circle[radius=" .. fmt(#parts == 0 and r or ro) .. "];")
    out:emit(("\\draw[wave circle axes] (-%s,0) -- (%s,0) (0,-%s) -- (0,%s);"):format(fmt(1.15 * ro), fmt(1.15 * ro),
      fmt(1.15 * ro), fmt(1.15 * ro)))
  end
  local lb = m.labels and K.splittop(m.labels) or {}
  local x, y = 0, 0
  if m.circles then
    for _, p in ipairs(parts) do
      out:emit("\\draw[wave circle] " .. out:co({ x, y }) .. " circle[radius=" .. fmt(sqrt(p[1] ^ 2 + p[2] ^ 2)) .. "];")
      x, y = x + p[1], y + p[2]
    end
    x, y = 0, 0
  end
  for i, p in ipairs(parts) do
    out:emit(("\\draw[%s,wave phasor part] (%s,%s) -- (%s,%s)%s;"):format(member(i), fmt(x), fmt(y), fmt(x + p[1]),
      fmt(y + p[2]), lb[i] and " node[midway,wave label,auto,swap] {" .. K.stripbraces(lb[i]) .. "}" or ""))
    x, y = x + p[1], y + p[2]
  end
  out:emit(("\\draw[%s] (0,0) -- (%s,%s)%s;"):format(sty("wave phasor", rest), fmt(re), fmt(im),
    m.label and " node[midway,wave label,auto] {" .. m.label .. "}" or ""))
  if m.angle then
    local w = math.deg(math.atan(im, re)) % 360
    out:emit(("\\draw[wave angle] (0:%s) arc[start angle=0,end angle=%s,radius=%s];"):format(fmt(0.35 * r), fmt(w), fmt(0.35 * r)))
  end
  out:emit("\\coordinate (phasor) at (" .. fmt(re) .. "," .. fmt(im) .. ");")
  out:close()
  if m.project then
    out:emit("\\draw[wave projection] (phasor) -- " .. out:co({ V.time and V.t or V.x, o.f(V.x, V.t) }) .. ";")
  end
end

-- Mass fuer Wellenlaenge, Periode, Amplitude
local K_meas = D.set(common .. "from;shift;label")
function cmd.measure(q)
  local o = get(q)
  if not o then return end
  local m, rest = D.split(q.opts, K_meas)
  local what = trim(q.args[2])
  if what == "period" then m.versus = "time" elseif what == "wavelength" then m.versus = "space" end
  local V = viewof(q, m, o)
  local key = V.time and "w" or "k"
  local P = base(o, key)
  if not P then warn("Welle ohne Periode: nichts zu messen") return end
  P = 2 * pi / P
  local g = V.g(o)
  -- erster Berg ab from
  local a = V.conv(m.from, V.a)
  local x, y = N.argmax(g, a, a + P * 0.9999, 60)
  local lab = m.label ~= nil and m.label ~= true and m.label
  if what == "amplitude" then
    local d = quantity(m.shift, 0)
    out:line(sty("wave measure", rest), { x + d, 0 }, { x + d, y })
    out:node("wave measure label,right", { x + d, y / 2 }, lab or "$A$")
  else
    local z = y + quantity(m.shift, 0.3 * y)
    out:line("wave measure line", { x, y }, { x, z })
    out:line("wave measure line", { x + P, y }, { x + P, z })
    out:line(sty("wave measure", rest), { x, z }, { x + P, z })
    out:node("wave measure label,above", { x + P / 2, z }, lab or (V.time and "$T$" or "$\\lambda$"))
  end
end

-- "1/8 T" fuer die Beschriftung einer Bildfolge
local function timelabel(o, t)
  local w = base(o, "w")
  if w then
    local u = t * w / (2 * pi)
    for n = 1, 24 do
      local z = floor(u * n + 0.5)
      if abs(u * n - z) < 1e-6 then
        if z == 0 then return "$t=0$" end
        local s = n == 1 and (abs(z) == 1 and (z < 0 and "-" or "") or tostring(z)) or
          (z < 0 and "-" or "") .. "\\tfrac{" .. abs(z) .. "}{" .. n .. "}"
        return "$t=" .. s .. "T$"
      end
    end
  end
  return "$t=\\wvnum{" .. fmt(t, 6) .. "}$"
end
T.timelabel = timelabel

local K_snap = D.set(common .. "times;sep;overlay;labels;members;envelope;axis;colors")
function cmd.snapshots(q)
  local o = get(q)
  if not o then return end
  local m, rest = D.split(q.opts, K_snap)
  m.versus = "space"
  local conv = function(v, d) return timeof(o, v, d) end
  local L = R.list(m.times or (base(o, "w") and "0:1T:0.125T" or "0:4:1"), conv)
  local V0 = viewof(q, m, o)
  local sep = quantity(m.sep, 2.4 * (o.A or o.members and o.members[1] and o.members[1].A or 1))
  for i, t in ipairs(L) do
    m.time = t
    local V = viewof(q, m, o)
    V.t = t
    local sh = m.overlay and 0 or -(i - 1) * sep
    if not m.overlay and K.bool(m.axis, true) then out:line("wave zero", { V0.a, sh }, { V0.b, sh }) end
    if m.members then for j, p in ipairs(o.members or {}) do out:run(member(j), V.graph(p, sh)) end end
    if m.envelope and not m.overlay then envelope(o, V, "wave envelope", sh) end
    local c = m.overlay and "wave line,draw=wavecolor!" .. floor(25 + 75 * i / #L) or "wave line"
    out:run(sty(c, rest), V.graph(o, sh))
    if not m.overlay and K.bool(m.labels, true) then
      out:node("wave label,right", { V0.b, sh }, timelabel(o, t))
    end
  end
  if m.envelope and m.overlay then envelope(o, V0, "wave envelope") end
end

-- Seilende: Wand (fixed) oder Ring auf einer Stange (free)
function cmd.support(q)
  local m, rest = D.split(q.opts, D.set("end;height;side;y;wave;time;solution"))
  local x, h = quantity(q.args[1], 0), quantity(m.height, 1)
  local s = m.side == "left" and "-" or ""
  if m["end"] == "free" then
    out:line(sty("wave rod", rest), { x, -h }, { x, h })
    local y, o = quantity(m.y, 0), m.wave and lookup(q.defs, m.wave, #q.defs)
    if o then y = o.f(x, timeof(o, m.time)) end
    out:node("wave ring", { x, y })
  else
    out:track(x, -h); out:track(x, h)
    out:emit(("\\path[wave wall] (%s,%s) rectangle ([xshift=%s2.5mm]%s,%s);"):format(fmt(x, 5), fmt(-h, 5), s, fmt(x, 5), fmt(h, 5)))
    out:line(sty("wave wall line", rest), { x, -h }, { x, h })
  end
end

-- Achsen der Umgebung wavescene
local K_ax = D.set("axes;a;b;height;y domain;x label;y label;x ticks;y ticks;grid;tick wave;tick labels")
function cmd.axes(q)
  local m = D.split(q.opts, K_ax)
  if m.axes == "none" then return end
  local a, b, h = q.a, q.b, quantity(m.height, 1.5)
  local lo, hi = -h, h
  if m["y domain"] then
    lo, hi = R.range(m["y domain"], quantity)
    h = max(abs(lo), abs(hi))
  end
  local time = q.versus == "time"
  local xt, frac = {}, nil
  if m["tick wave"] then
    local o = lookup(q.defs, m["tick wave"], #q.defs)
    local P = o and base(o, time and "w" or "k")
    if P then
      P = 2 * pi / P
      local st = num(m["x ticks"], 0.5)
      frac = function(j)
        local z, n = j * st, 1
        while abs(z * n - floor(z * n + 0.5)) > 1e-6 and n < 24 do n = n + 1 end
        z = floor(z * n + 0.5)
        local u = time and "T" or "\\lambda"
        local s = (z < 0 and "-" or "") .. (n == 1 and (abs(z) == 1 and "" or abs(z)) or "\\tfrac{" .. abs(z) .. "}{" .. n .. "}")
        return "$" .. s .. u .. "$"
      end
      for j = ceil(a / (st * P) - 1e-9), floor(b / (st * P) + 1e-9) do
        if j ~= 0 then xt[#xt + 1] = { j * st * P, frac(j) } end
      end
    end
  elseif K.bool(m["x ticks"], true) then
    local st = quantity(m["x ticks"] ~= true and m["x ticks"] or nil, 1)
    for j = ceil(a / st - 1e-9), floor(b / st + 1e-9) do
      if j ~= 0 then xt[#xt + 1] = { j * st, "$\\wvnum{" .. fmt(j * st, 6) .. "}$" } end
    end
  end
  local yt = {}
  if K.bool(m["y ticks"], true) then
    local st = quantity(m["y ticks"] ~= true and m["y ticks"] or nil, 1)
    for j = ceil(lo / st - 1e-9), floor(hi / st + 1e-9) do if j ~= 0 then yt[#yt + 1] = j * st end end
  end
  if m.grid then
    local L = {}
    for _, t in ipairs(xt) do L[#L + 1] = { t[1], lo, t[1], hi } end
    for _, y in ipairs(yt) do L[#L + 1] = { a, y, b, y } end
    for _, l in ipairs(L) do out:line("wave grid", { l[1], l[2] }, { l[3], l[4] }) end
  end
  -- oberste und unterste Zahl weglassen, wenn sie die Achsenbeschriftung trifft
  for i = #yt, 1, -1 do if q.versus ~= "plane" and (yt[i] > hi - 0.15 * min(h, 2) or yt[i] < lo + 0.15 * min(h, 2)) then table.remove(yt, i) end end
  out:emit(("\\draw[wave axis] (%s,0) -- ([xshift=4mm]%s,0) node[wave axis label,anchor=north west,xshift=-5pt] {%s};"):format(fmt(a, 5), fmt(b, 5),
    m["x label"] or (time and "$t$" or "$x$")))
  out:emit(("\\draw[wave axis] (%s,%s) -- (%s,%s) node[wave axis label,%s] {%s};"):format(fmt(max(a, min(0, b)), 5),
    fmt(lo, 5), fmt(max(a, min(0, b)), 5), fmt(hi, 5), q.versus == "plane" and "above" or "left", m["y label"] or "$y$"))
  if K.bool(m["tick labels"], true) or m["tick wave"] then
    for _, t in ipairs(xt) do
      out:emit(("\\draw[wave tick] ([yshift=2pt]%s,0) -- ([yshift=-2pt]%s,0) node[wave tick label,below] {%s};"):format(
        fmt(t[1], 5), fmt(t[1], 5), t[2]))
    end
    local x = fmt(max(a, min(0, b)), 5)
    for _, y in ipairs(yt) do
      out:emit(("\\draw[wave tick] ([xshift=2pt]%s,%s) -- ([xshift=-2pt]%s,%s) node[wave tick label,left] {$\\wvnum{%s}$};"):format(
        x, fmt(y, 5), x, fmt(y, 5), fmt(y, 6)))
    end
  end
end

local cmdlibs = { oscillator = "oscillations", spring = "oscillations", phasespace = "oscillations",
  energy = "oscillations", resonance = "oscillations",
  tank = "tank", section = "tank", paths = "tank", huygens = "tank", surface = "tank",
  resonator = "modes", mode = "modes", overtones = "modes",
  spectrum = "signals", samples = "signals", scope = "signals", moire = "moire",
  task = "worksheet", solution = "worksheet", sheet = "worksheet", paper = "worksheet", table = "worksheet", match = "worksheet",
  poincare = "chaos", bifurcation = "chaos", separation = "chaos", bent = "chaos",
  hearing = "acoustics", levels = "acoustics", kundt = "acoustics", beatzones = "acoustics", sound = "acoustics",
  sphere = "space", inverse = "space", water = "space", block = "space", earth = "space", traveltimes = "space",
  seismogram = "space", data = "data", residuals = "data" }
function T.run(q)
  out = D.output("wv")
  q.args, q.defs = q.args or {}, q.defs or {}
  D.movable(q, warn)
  q.a, q.b = quantity(q.a), quantity(q.b)
  if not (q.a and q.b) then q.a, q.b = nil, nil end
  T.out = out
  if not cmd[q.cmd] then require("hhgym-waves-" .. cmdlibs[q.cmd])(T) end
  local ok, err = xpcall(cmd[q.cmd], debug.traceback, q)
  if not ok then warn("interner Fehler bei " .. q.cmd .. ": " .. tostring(err)); out = D.output("wv") end
  local sol = K.parse(q.opts).map.solution
  out:write(q, sol and K.bool(sol, true))
end

------------------------------------------------------------------------
-- 3. Werte
------------------------------------------------------------------------
local function freqs(o)
  local L = {}
  for _, m in ipairs(o.members or {}) do if m.w then L[#L + 1] = m.w / (2 * pi) end end
  return L[1], L[2]
end
local values = {
  wavelength = function(o) return o.k and 2 * pi / o.k end,
  frequency = function(o) return o.w and o.w / (2 * pi) end,
  period = function(o) return o.w and 2 * pi / o.w end,
  speed = function(o) return o.c end,
  wavenumber = function(o) return o.k end,
  ["angular frequency"] = function(o) return o.w end,
  amplitude = function(o) return o.A end,
  phase = function(o)
    if not o.phi then return end
    local p = math.deg(o.tref and pi - o.phi or o.phi) % 360
    return p > 180 + 1e-9 and p - 360 or p end,
  ["group speed"] = function(o)
    if o.cg then return o.cg end
    local a, b = o.members and o.members[1], o.members and o.members[2]
    if a and b and a.k and b.k and a.k ~= b.k then
      return (a.dir * a.w - b.dir * b.w) / (a.k - b.k) end
    return o.kind == "harmonic" and o.c or nil end,
  ["node distance"] = function(o) return o.members and o.k and pi / o.k end,
  ["mean frequency"] = function(o) local a, b = freqs(o) return b and W.beat(a, b).mean end,
  ["beat frequency"] = function(o) local a, b = freqs(o) return b and W.beat(a, b).beat end,
  ["beat period"] = function(o) local a, b = freqs(o) return b and W.beat(a, b).period end,
}
local pointwise = {
  displacement = function(o, x, t) return o.f(x, t) end,
  velocity = function(o, x, t) return N.deriv(function(z) return o.f(x, z) end, t, 1e-3 * o.ht) end,
  slope = function(o, x, t) return N.deriv(function(z) return o.f(z, t) end, x, 1e-3 * o.hx) end,
  ["amplitude at"] = function(o, x, t) return o.psi and W.envelope(o, x, t) end,
  phase = function(o, x, t) if o.psi then local a, b = o.psi(x, t) return math.deg(math.atan(b, -a)) % 360 end end,
}
-- key: "wavelength", "speed in km/h", "displacement at (1.5, 0.25T)", "node 2"
function T.value(defs, name, key)
  local o = lookup(defs, name, #defs)
  if not o then return "\\wvtext{??}" end
  key = trim(key)
  local unit
  local k2, u2 = key:match("^(.-)%s+in%s+(.+)$")
  if k2 then key, unit = k2, u2 end
  local v
  if o.values then v = o.values(key) end
  local q, at = key:match("^(%a+)%s+at%s+(.+)$")
  local n = key:match("^node%s+(%d+)$")
  if v then
  elseif q and (pointwise[q] or pointwise[q .. " at"]) then
    local p = K.splittop(at:match("^%((.*)%)$") or at)
    if o.timeonly and #p == 1 then p = { "0", p[1] } end
    v = (pointwise[q .. " at"] or pointwise[q])(o, placeof(o, p[1]), timeof(o, p[2]))
  elseif n and o.psi then
    local lam = 2 * pi / (base(o, "k") or 1)
    -- von der Reflexionsstelle aus gezaehlt, sonst ab x = 0
    local a, b = 0, lam * (tonumber(n) + 1)
    if o.xmax then a, b = o.xmax - b, o.xmax elseif o.xmin then a, b = o.xmin, o.xmin + b end
    local L = W.nodes(o, a, b, 0)
    local p = L[o.xmax and #L + 1 - tonumber(n) or tonumber(n)]
    v = p and p.x
  elseif values[key] then v = values[key](o)
  else warn("Wert '" .. key .. "' unbekannt") return "\\wvtext{??}" end
  if not v or v ~= v or abs(v) == math.huge then return "\\wvtext{??}" end
  if unit then
    local U = require("hhgym-base-units").parse(unit)
    if U then v = v / U.f else warn("Einheit '" .. unit .. "' unbekannt") end
  end
  local d = 6
  if v ~= 0 then d = max(6, min(18, 6 - floor(math.log(abs(v), 10)))) end
  return "\\wvnum{" .. fmt(v, d) .. "}"
end

return T
