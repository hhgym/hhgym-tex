-- hhgym-waves-signals.lua -- Bibliothek signals: Signale ueber der Zeit
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Beschreibungen: signal = sine|square|triangle|sawtooth|am|fm, fourier = Form oder Signal,
--   product, rectify, demodulate, lowpass, sample.
-- Ein Signal ist ein Schwinger (timeonly) mit o.s(t) und, wo bekannt,
--   o.T Periode, o.L() Linienspektrum (siehe hhgym-waves-calc-signals.lua), o.env(t), o.rate, o.points.
return function(T)
local K, D, W, R = T.K, T.D, T.W, T.R
local S = require("hhgym-waves-calc-signals")
local warn, num, fmt, quantity = R.warn, R.num, K.fmt, T.quantity
local pi, sin, cos, sqrt, abs = math.pi, math.sin, math.cos, math.sqrt, math.abs
local max, min, floor, ceil, huge = math.max, math.min, math.floor, math.ceil, math.huge
local sty, timeof, cmd = T.sty, T.timeof, T.cmd

for key in pairs(D.set("signal;duty;offset;carrier;message;message frequency;depth;suppressed;deviation;fourier;terms;" ..
  "product;rectify;demodulate;lowpass;time constant;cutoff;sample;rate;reconstruct;bits;range")) do T.known[key] = true end

------------------------------------------------------------------------
-- 1. Signale
------------------------------------------------------------------------
local function none() return {} end
-- s(t) mit Schrittweite ht zum Zeichnen; q: w, A, T, L, env, breaks(a, b), members
local function signal(s, ht, q)
  local o = { kind = "signal", timeonly = true, s = s, ht = ht, hx = 1, breaksx = none }
  for k, v in pairs(q or {}) do o[k] = v end
  o.breakst = o.breaks and function(_, a, b) return o.breaks(a, b) end or none
  function o.f(_, t) return s(t) end
  -- Extremwerte und Mittelwerte ueber eine Periode (sonst ueber 4 Zeiteinheiten der Grundschwingung)
  local st
  local function stat()
    if not st then
      local T0 = o.T or 8 * pi / (o.w or 2 * pi)
      -- Einschwingen von Filtern abwarten
      local t0, n = (o.settle or 0), 8000
      local lo, hi, m, r = huge, -huge, 0, 0
      for i = 1, n do
        local y = s(t0 + (i - 0.5) * T0 / n)
        lo, hi, m, r = min(lo, y), max(hi, y), m + y / n, r + y * y / n
      end
      st = { min = lo, max = hi, mean = m, rms = sqrt(r), ["peak to peak"] = hi - lo }
    end
    return st
  end
  function o.values(key)
    if q and q.values then local v = q.values(key) if v then return v end end
    if stat()[key] then return stat()[key] end
    local n = key:match("^harmonic (%d+)$")
    if n then
      local L, f = T.lines(o), (o.w or 2 * pi) / (2 * pi)
      for _, l in ipairs(L) do if abs(l.f - tonumber(n) * f) < 1e-6 * f then return l.a end end
      return 0
    end
  end
  return o
end
T.signal = signal

-- jedes andere Objekt (Welle, Schwinger, Summe) als Signal am Ort x = 0
local function tosignal(o)
  if not o or o.kind == "signal" then return o end
  local ms = {}
  for i, p in ipairs(o.members or {}) do ms[i] = tosignal(p) end
  local TT
  if #ms > 0 then
    TT = ms[1].T
    for i = 2, #ms do TT = TT and ms[i].T and S.common(TT, ms[i].T) end
  elseif o.kind == "harmonic" and (o.tdamp or 0) == 0 then TT = 2 * pi / o.w end
  local z = signal(function(t) return o.f(0, t) end, o.ht, { w = T.base(o, "w"), A = o.A, T = TT,
    breaks = function(a, b) return o.breakst(0, a, b) end, members = #ms > 0 and ms or nil })
  if #ms > 0 then
    z.A = 0
    for _, p in ipairs(ms) do z.A = z.A + (p.A or 1) end
  end
  if o.kind == "harmonic" and TT and o.shape == "sine" then
    z.L = function() return S.merge({ { f = -o.dir * o.w / (2 * pi), a = o.A, p = o.phi } }) end
  end
  return z
end
T.tosignal = tosignal

-- Linienspektrum: geschlossen, als Summe der Teile oder aus der Fourier-Transformation
function T.lines(o, window, points)
  o = tosignal(o)
  if o.L and not window then return o.L() end
  if o.members and not window then
    local L = { mean = 0 }
    for _, p in ipairs(o.members) do
      local M = T.lines(p)
      L.mean = L.mean + (M.mean or 0)
      for _, l in ipairs(M) do L[#L + 1] = l end
    end
    return S.merge(L)
  end
  local P = window or o.T
  if not P then
    P = 8 * pi / (o.w or 2 * pi)
    warn("Spektrum: Signal ohne Periode; ausgewertet werden " .. fmt(P, 6) .. " Zeiteinheiten (window=...)")
  end
  local n = 4096
  while P / n > o.ht / 3 and n < 65536 do n = 2 * n end
  local t0 = o.settle or 0
  local L = S.lines(function(t) return o.s(t0 + t) end, P, points or n)
  for _, l in ipairs(L) do l.p = l.p - 2 * pi * l.f * t0 end
  return L
end

local function source(defs, name, upto)
  name = K.stripbraces(tostring(name))
  return tosignal(T.lookup(defs, name, upto))
end
local function freq(m, default)
  local f = quantity(m.frequency)
  if not f and m.period then f = 1 / quantity(m.period, 1) end
  return f or default or 1
end

local function periodic(shape, m, f, A)
  local phi, d, off = math.rad(num(m.phase, 0)), max(0.001, min(0.999, num(m.duty, 0.5))), quantity(m.offset, 0)
  local w = 2 * pi * f
  local g = W.shapes[shape]
  if not g then warn("signal=" .. tostring(shape) .. " unbekannt"); shape, g = "sine", W.shapes.sine end
  local G, B = g[1], g[2]
  if shape == "square" then
    G, B = function(q) return q % (2 * pi) < 2 * pi * d and 1 or -1 end, { 0, 2 * pi * d }
  end
  local q = { w = w, A = A, T = 1 / f, shape = shape }
  function q.breaks(a, b)
    local r = {}
    for _, z in ipairs(B) do
      for n = ceil((w * a + phi - z) / (2 * pi)), floor((w * b + phi - z) / (2 * pi)) do
        r[#r + 1] = (z + 2 * pi * n - phi) / w
      end
    end
    return r
  end
  function q.L(n)
    -- bis zur 200. Harmonischen, hoehere tragen im Bild nichts bei
    local L = S.series(shape, { f = f, A = A, phi = phi, duty = d }, n or (shape == "sine" and 1 or 200))
    L.mean = L.mean + off
    return L
  end
  if shape == "sine" then
    q.psi = function(_, t) return -A * cos(w * t + phi), A * sin(w * t + phi) end
  end
  return signal(function(t) return off + A * G(w * t + phi) end, 1 / f / 12, q)
end

-- Botschaft einer Modulation: normiert auf Hoechstwert 1
local function message(m, defs, upto)
  if m.message then
    local o = source(defs, m.message, upto)
    if o then return o, o.A and o.A > 0 and o.A or 1 end
  end
  return periodic("sine", {}, quantity(m["message frequency"], 1), 1), 1
end

local function am(m, defs, upto, A)
  local g, G = message(m, defs, upto)
  local fc, k, phi = quantity(m.carrier, 10), num(m.depth, 0.5), math.rad(num(m.phase, 0))
  local dsb = m.suppressed and K.bool(m.suppressed, true)
  local w = 2 * pi * fc
  local function a(t) return A * ((dsb and 0 or 1) + k * g.s(t) / G) end
  local q = { w = g.w, A = A * (dsb and k or 1 + k), T = g.T and S.common(g.T, 1 / fc), breaks = g.breaks }
  function q.env(t) return abs(a(t)) end
  if g.L or g.members then
    function q.L()
      local L, M = T.lines(g), {}
      for i, l in ipairs(L) do M[i] = { f = l.f, a = l.a / G, p = l.p } end
      M.mean = (L.mean or 0) / G
      return S.am(M, { f = fc, A = A, phi = phi, depth = k, suppressed = dsb })
    end
  end
  function q.values(key)
    if key == "carrier" then return fc end
    if key == "modulation index" or key == "depth" then return k end
    if key == "bandwidth" then
      local top = 0
      for _, l in ipairs(T.lines(g)) do if l.a > 0.01 * G then top = max(top, l.f) end end
      return 2 * top
    end
  end
  local h = 1 / fc / 12
  return signal(function(t) return a(t) * sin(w * t + phi) end, min(h, g.ht), q)
end

local function fm(m, defs, upto, A)
  local g, G = message(m, defs, upto)
  local fc, dev, phi = quantity(m.carrier, 10), quantity(m.deviation, 5), math.rad(num(m.phase, 0))
  local F                      -- Integral der Botschaft
  local plain = g.shape == "sine" and g.L().mean == 0
  local fm0, pm = g.w and g.w / (2 * pi) or 1, 0
  if plain then
    pm = g.L()[1].p
    F = function(t) return (cos(pm) - cos(g.w * t + pm)) / g.w end
  else
    -- Trapezregel mit Tabelle, fuer t < 0 rueckwaerts
    local h = g.ht / 12
    local tab = { [0] = 0 }
    local function at(i)
      if tab[i] then return tab[i] end
      local s = i > 0 and 1 or -1
      local j = i
      while not tab[j] do j = j - s end
      while j ~= i do
        tab[j + s] = tab[j] + s * h * g.s((j + s / 2) * h) / G
        j = j + s
      end
      return tab[i]
    end
    F = function(t)
      local i = floor(t / h)
      local u, v = at(i), at(i + 1)
      return u + (t / h - i) * (v - u)
    end
  end
  local w = 2 * pi * fc
  local q = { w = g.w, A = A, T = g.T and S.common(g.T, 1 / fc), breaks = g.breaks }
  if g.T and abs(F(g.T)) > 1e-6 * g.T then q.T = nil end       -- Gleichanteil verschiebt die Mittenfrequenz
  function q.env() return A end
  if plain then
    function q.L() return S.fm({ f = fc, A = A, phi = phi, fm = fm0, phim = pm, dev = dev }) end
  end
  function q.values(key)
    if key == "carrier" then return fc end
    if key == "modulation index" then return dev / fm0 end
    if key == "bandwidth" then return 2 * (dev + fm0) end      -- Carson-Regel
  end
  return signal(function(t) return A * sin(w * t + phi + 2 * pi * dev * F(t)) end, 1 / (fc + abs(dev)) / 12, q)
end

function T.kinds.signal(m, defs, upto)
  local A = quantity(m.amplitude, 1)
  if m.signal == "am" then return am(m, defs, upto, A) end
  if m.signal == "fm" then return fm(m, defs, upto, A) end
  return periodic(m.signal == true and "sine" or m.signal, m, freq(m), A)
end

function T.kinds.fourier(m, defs, upto)
  local n = max(1, floor(num(m.terms, 5) + 0.5))
  local L, w, P
  if W.shapes[m.fourier] then
    local o = periodic(m.fourier, m, freq(m), quantity(m.amplitude, 1))
    L, w, P = o.L(4 * n + 20), o.w, o.T
    L.full = o
  else
    local o = source(defs, m.fourier, upto)
    if not o then return nil end
    L, w, P = T.lines(o), o.w, o.T
  end
  local top, ms = 0, {}
  for _, l in ipairs(L) do top = max(top, l.a) end
  for _, l in ipairs(L) do
    if #ms < n and l.a > 1e-6 * top then
      ms[#ms + 1] = periodic("sine", { phase = fmt(math.deg(l.p), 12) }, l.f, l.a)
    end
  end
  local mean = L.mean or 0
  local ht = ms[#ms] and ms[#ms].ht or 1
  local q = { w = w, T = P, members = ms, A = 0 }
  for _, p in ipairs(ms) do q.A = q.A + p.A end
  function q.L()
    local M = { mean = mean }
    for i, p in ipairs(ms) do M[i] = p.L()[1] end
    return M
  end
  function q.psi(_, t)
    local a, b = 0, mean
    for _, p in ipairs(ms) do local u, v = p.psi(0, t) a, b = a + u, b + v end
    return a, b
  end
  return signal(function(t)
    local s = mean
    for _, p in ipairs(ms) do s = s + p.s(t) end
    return s
  end, ht, q)
end

function T.kinds.product(m, defs, upto)
  local L = {}
  for _, n in ipairs(K.splittop(K.stripbraces(m.product))) do L[#L + 1] = source(defs, n, upto) end
  if #L == 0 then return nil end
  local P, ht, A, w = L[1].T, huge, quantity(m.amplitude, 1), huge
  for i, p in ipairs(L) do
    if i > 1 then P = P and p.T and S.common(P, p.T) end
    ht, w = min(ht, p.ht), min(w, p.w or huge)
  end
  local q = { T = P, w = w < huge and w or nil, A = A }
  for _, p in ipairs(L) do q.A = q.A * (p.A or 1) end
  function q.breaks(a, b)
    local r = {}
    for _, p in ipairs(L) do for _, t in ipairs(p.breakst(0, a, b)) do r[#r + 1] = t end end
    return r
  end
  return signal(function(t)
    local s = A
    for _, p in ipairs(L) do s = s * p.s(t) end
    return s
  end, ht, q)
end

-- Gleichrichtung: rectify=<Signal> (Brueckengleichrichter), mit half nur obere Haelfte
function T.kinds.rectify(m, defs, upto)
  local o = source(defs, m.rectify, upto)
  if not o then return nil end
  local half = m.shape == "half"
  local q = { w = o.w, T = o.T, A = o.A }
  function q.breaks(a, b)
    local r = o.breakst(0, a, b)
    for _, t in ipairs(require("hhgym-cas-num").roots(o.s, a, b, ceil((b - a) / o.ht * 2))) do r[#r + 1] = t end
    return r
  end
  return signal(half and function(t) return max(0, o.s(t)) end or function(t) return abs(o.s(t)) end, o.ht, q)
end

local function timeconstant(m, o)
  if m["time constant"] then return quantity(m["time constant"], 1) end
  if m.cutoff then return 1 / (2 * pi * quantity(m.cutoff, 1)) end
  return 0.1 * 2 * pi / (o.w or 2 * pi)
end
local function filtered(name, make)
  T.kinds[name] = function(m, defs, upto)
    local o = source(defs, m[name], upto)
    if not o then return nil end
    local tau = timeconstant(m, o)
    local h = min(o.ht, tau) / 8
    -- eingeschwungen nach 6 Zeitkonstanten, aufgerundet auf ganze Perioden
    local set = o.T and ceil(6 * tau / o.T) * o.T or 6 * tau
    return signal(make(o.s, tau, h), o.ht / 2, { w = o.w, T = o.T, A = o.A, settle = set,
      values = function(key)
        if key == "time constant" then return tau end
        if key == "cutoff" then return 1 / (2 * pi * tau) end
      end })
  end
end
filtered("demodulate", S.detector)
filtered("lowpass", S.lowpass)

function T.kinds.sample(m, defs, upto)
  local o = source(defs, m.sample, upto)
  if not o then return nil end
  local fs = quantity(m.rate, 8 * (o.w or 2 * pi) / (2 * pi))
  local bits, range = m.bits and max(1, min(16, floor(num(m.bits, 3)))), quantity(m.range, o.A or 1)
  local function point(t)
    -- auf Sprungstellen zaehlt der Wert dahinter
    local y = o.s(t + 1e-9 / fs)
    local c
    if bits then y, c = S.quantize(y, range, bits) end
    return y, c
  end
  local how = m.reconstruct or "hold"
  local q = { w = o.w, A = o.A, T = o.T and S.common(o.T, 1 / fs), rate = fs, points = point, bits = bits, range = range,
    original = o }
  local s
  if how == "sinc" then s = S.sinc(point, fs)
  elseif how == "linear" then
    s = function(t)
      local i = floor(t * fs + 1e-9)
      local a, b = point(i / fs), point((i + 1) / fs)
      return a + (t * fs - i) * (b - a)
    end
  else
    if how ~= "hold" then warn("reconstruct=" .. tostring(how) .. " unbekannt (hold, linear, sinc)") end
    s = function(t) return (point(floor(t * fs + 1e-9) / fs)) end
  end
  if how ~= "sinc" then
    function q.breaks(a, b)
      local r = {}
      for i = ceil(a * fs), floor(b * fs) do r[#r + 1] = i / fs end
      return r
    end
  end
  function q.values(key)
    if key == "rate" then return fs end
    if key == "nyquist frequency" then return fs / 2 end
    if key == "alias frequency" then return S.alias((o.w or 0) / (2 * pi), fs) end
    if key == "step" and bits then return 2 * range / 2 ^ bits end
    if key == "levels" and bits then return 2 ^ bits end
    if key == "bit rate" and bits then return bits * fs end
  end
  return signal(s, how == "sinc" and min(o.ht, 1 / fs / 4) or 1 / fs, q)
end

------------------------------------------------------------------------
-- 2. Spektrum und Abtastwerte
------------------------------------------------------------------------
local function get(q, i) return tosignal(T.lookup(q.defs, q.args[i or 1], #q.defs)) end

local K_spec = D.set("domain;threshold;window;labels;dots;mean;scale;shift;unit;relative;solution;power")
function cmd.spectrum(q)
  local o = get(q)
  if not o then return end
  local m, rest = D.split(q.opts, K_spec)
  local a, b = R.range(m.domain, quantity)
  a, b = a or q.a or 0, b or q.b
  local L = T.lines(o, m.window and quantity(m.window))
  local top = 1e-12
  for _, l in ipairs(L) do top = max(top, l.a) end
  if not b then
    b = 0
    for _, l in ipairs(L) do if l.a > 0.02 * top then b = max(b, 1.1 * l.f) end end
  end
  local lim, dx = num(m.threshold, 0.005) * top, quantity(m.shift, 0)
  local sc = quantity(m.scale, 1) / (m.relative and top or 1)
  local unit = m.unit and require("hhgym-base-units").parse(m.unit)
  local function line(f, y)
    if f < a - 1e-9 * b or f > b * (1 + 1e-9) then return end
    T.out:line(sty("wave spectral line", rest), { f + dx, 0 }, { f + dx, y })
    if m.dots then T.out:node("wave dot,wave spectral dot", { f + dx, y }) end
    if m.labels then
      T.out:node("wave spectral label", { f + dx, y }, "$\\wvnum{" .. fmt(f / (unit and unit.f or 1), 6) .. "}$")
    end
  end
  if m.mean and abs(L.mean or 0) > lim then line(0, sc * abs(L.mean)) end
  for _, l in ipairs(L) do
    if l.a > lim then line(l.f, sc * (m.power and l.a * l.a or l.a)) end
  end
end

local K_samp = D.set("domain;rate;bits;range;stems;levels;codes;time;solution")
function cmd.samples(q)
  local o = get(q)
  if not o then return end
  local m, rest = D.split(q.opts, K_samp)
  local a, b = R.range(m.domain, function(v, d) return timeof(o, v, d) end)
  if not a then a, b = q.a or 0, q.b or 4 * pi / (o.w or 2 * pi) end
  if m.rate or m.bits or not o.points then
    -- T.kinds.sample liest eine Beschreibung; das Signal selbst steht unter einem freien Namen
    local z = T.kinds.sample({ sample = q.args[1], rate = m.rate or o.rate and fmt(o.rate, 12), bits = m.bits or o.bits and
      fmt(o.bits), range = m.range }, q.defs, #q.defs)
    if o.points and not m.bits then z.points = o.points end
    o = z
  end
  local R0, n = o.range, o.bits and floor(2 ^ o.bits)
  if m.levels then
    if n and n <= 64 then
      for i = 0, n - 1 do
        local y = -R0 + (i + 0.5) * 2 * R0 / n
        T.out:line("wave level line", { a, y }, { b, y })
      end
    else warn("levels braucht bits (hoechstens 6)") end
  end
  for i = ceil(a * o.rate - 1e-9), floor(b * o.rate + 1e-9) do
    local t = i / o.rate
    local y, c = o.points(t)
    if K.bool(m.stems, true) and abs(y) > 1e-9 then T.out:line("wave sample stem", { t, 0 }, { t, y }) end
    T.out:node(sty("wave dot,wave sample", rest), { t, y })
    if m.codes then
      if c then
        local s = ""
        for k = o.bits - 1, 0, -1 do s = s .. (c >> k & 1) end
        T.out:node("wave sample code," .. (y >= 0 and "above" or "below"), { t, y }, s)
      else warn("codes braucht bits") m.codes = nil end
    end
  end
end

------------------------------------------------------------------------
-- 3. Oszilloskop
------------------------------------------------------------------------
-- "0.2 ms" -> Wert je Teilung, Einheitentext, Faktor
local function setting(v, default)
  if v == nil or v == true then return default, "", 1, fmt(default, 6) end
  v = K.trim(K.stripbraces(tostring(v)))
  local x = K.eval(v)
  if x then return x, "", 1, fmt(x, 6) end
  local n, u = v:match("^([%d%.]+)%s*(.+)$")
  local U = u and require("hhgym-base-units").parse(u)
  if not U then warn("Angabe '" .. v .. "' nicht lesbar") return default, "", 1, fmt(default, 6) end
  return tonumber(n) * U.f, u, U.f, n
end
local K_scope = D.set("time/div;volts/div;position;time;trigger;trigger level;center;division;xy;duration;cursors;" ..
  "level cursors;readout;light;solution;sum;labels;channels")
function cmd.scope(q)
  local m, rest = D.split(q.opts, K_scope)
  local C = {}
  -- Liste von Signalen; eine Beschreibung ohne Klammern (a=b, ...) ist ein einzelnes
  local list = K.splittop(q.args[1])
  if list[1] and list[1]:match("^%s*[%a ]+=") then list = { q.args[1] } end
  for _, n in ipairs(list) do
    local o = tosignal(T.lookup(q.defs, K.stripbraces(K.trim(n)), #q.defs))
    if o then C[#C + 1] = o end
  end
  if #C == 0 then return end
  local out, d = T.out, quantity(m.division, 0.6)
  local c = R.point(m.center) or { 0, 0 }
  local xy = m.xy and #C >= 2
  if m.xy and not xy then warn("xy braucht zwei Signale") end
  -- Einstellungen je Kanal, die letzte gilt weiter
  local vs = K.splittop(m["volts/div"] and K.stripbraces(tostring(m["volts/div"])) or "")
  local pos = R.list(m.position)
  local V = {}
  for i, o in ipairs(C) do
    local v = vs[i] or vs[#vs]
    if v == "" then v = nil end
    local a = 0
    if not v then       -- 1-2-5-Stufe, bei der das Signal in 6 Teilungen passt
      a = max(1e-12, (o.A or 1)) / 3
      local e = 10 ^ floor(math.log(a, 10) + 1e-9)
      for _, k in ipairs({ 1, 2, 5, 10 }) do if k * e >= a * (1 - 1e-9) then a = k * e break end end
    end
    local x, u, f, text = setting(v, a)
    V[i] = { v = x, unit = u, f = f, text = text, y = pos[i] or 0 }
  end
  local P0 = 2 * pi / (C[1].w or 2 * pi)
  local td, tu, tf, ttext = setting(m["time/div"], P0 / 4)
  -- Trigger: steigender Durchgang des ersten Kanals liegt in der Bildmitte
  local t0 = timeof(C[1], m.time) + (m.trigger and 0 or 5 * td)
  if m.trigger and not xy then
    local lv, s = quantity(m["trigger level"], 0), C[1].s
    local h, found = min(C[1].ht, td) / 4, nil
    local t = timeof(C[1], m.time) + 5 * td
    local fall = m.trigger == "falling" and -1 or 1
    local y = fall * (s(t) - lv)
    for _ = 1, 40000 do
      local z = fall * (s(t + h) - lv)
      if y < 0 and z >= 0 then found = t + h * (z > y and -y / (z - y) or 0) break end
      t, y = t + h, z
    end
    if found then t0 = found else warn("Oszilloskop: kein Triggerzeitpunkt gefunden"); t0 = t0 + 5 * td end
  end
  out:open("shift={" .. out:co(c) .. "},scale=" .. fmt(d) .. ",wave square units" .. (m.light and ",wave scope light" or ""))
  out:rect("wave scope case", -5.35, -4.35 - (m.readout and 0.8 or 0), 5.35, 4.35)
  out:rect(sty("wave scope screen", rest), -5, -4, 5, 4)
  for i = -4, 4 do out:line("wave scope grid", { i, -4 }, { i, 4 }) end
  for i = -3, 3 do out:line("wave scope grid", { -5, i }, { 5, i }) end
  out:line("wave scope axis", { -5, 0 }, { 5, 0 })
  out:line("wave scope axis", { 0, -4 }, { 0, 4 })
  -- kleine Striche auf den Mittelachsen, alle 0,2 Teilungen
  local tk = {}
  for i = -24, 24 do tk[#tk + 1] = { { i / 5, -0.08 }, { i / 5, 0.08 } } end
  for i = -19, 19 do tk[#tk + 1] = { { -0.08, i / 5 }, { 0.08, i / 5 } } end
  local s = {}
  for i, l in ipairs(tk) do s[i] = out:runstr(l) .. (i % 4 == 0 and "%\n" or "") end
  out:path("wave scope tick", table.concat(s))
  out:open("")
  out:emit("\\clip (-5,-4) rectangle (5,4);")
  local lim = 40
  local function cap(y) return max(-lim, min(lim, y)) end
  if xy then
    local a, b = C[1], C[2]
    local P = quantity(m.duration) or a.T and b.T and S.common(a.T, b.T) or 8 * pi / min(a.w or 2 * pi, b.w or 2 * pi)
    local n = min(20000, ceil(P / min(a.ht, b.ht) * 4))
    local t1 = timeof(a, m.time)
    local pts = {}
    for i = 0, n do
      local t = t1 + P * i / n
      pts[i + 1] = { cap(a.s(t) / V[1].v + V[1].y), cap(b.s(t) / V[2].v + V[2].y) }
    end
    out:poly("wave scope trace,wave scope 1", pts)
  else
    local function trace(o, v, i)
      local br = {}
      for _, t in ipairs(o.breakst(0, t0 - 5 * td, t0 + 5 * td)) do br[#br + 1] = (t - t0) / td end
      out:run("wave scope trace,wave scope " .. ((i - 1) % 4 + 1),
        D.graph(function(u) return cap(o.s(t0 + u * td) / v.v + v.y) end, -5, 5, max(0.002, min(0.25, o.ht / td)), br))
    end
    if K.bool(m.channels, true) then for i, o in ipairs(C) do trace(o, V[i], i) end end
    if m.sum and #C >= 2 then
      local z = tosignal(W.sum({ C[1], C[2] }))
      trace(z, { v = V[1].v, y = num(m.sum, 0) }, #C + 1)
    end
  end
  -- Cursor
  local texts = {}
  if m.cursors and not xy then
    local L = R.list(m.cursors, function(v, e) return timeof(C[1], v, e) end)
    -- Zeiten zaehlen vom linken Bildrand
    for _, t in ipairs(L) do out:line("wave scope cursor", { t / td - 5, -4 }, { t / td - 5, 4 }) end
    if L[2] then
      local dt = abs(L[2] - L[1])
      texts[#texts + 1] = "$\\Delta t=\\wvnum{" .. fmt(dt / tf, 6) .. "}$" .. (tu ~= "" and "\\," .. tu or "")
    end
  end
  if m["level cursors"] then
    local L = R.list(m["level cursors"], quantity)
    for _, y in ipairs(L) do out:line("wave scope cursor", { -5, y / V[1].v + V[1].y }, { 5, y / V[1].v + V[1].y }) end
    if L[2] then
      texts[#texts + 1] = "$\\Delta U=\\wvnum{" .. fmt(abs(L[2] - L[1]) / V[1].f, 6) .. "}$" ..
        (V[1].unit ~= "" and "\\," .. V[1].unit or "")
    end
  end
  out.bb = { -5, -4, 5, 4 }
  out:close()
  if not xy then
    -- Nulllinien der Kanaele am linken Rand, bei gleicher Lage untereinander
    local seen = {}
    for i in ipairs(C) do
      if K.bool(m.labels, true) and #C > 1 and abs(V[i].y) <= 4 then
        out:node("wave scope mark,wave scope text " .. ((i - 1) % 4 + 1), { -5, V[i].y - 0.4 * (seen[V[i].y] or 0) }, tostring(i))
        seen[V[i].y] = (seen[V[i].y] or 0) + 1
      end
    end
  end
  for i, t in ipairs(texts) do out:node("wave scope value", { 4.9, 3.9 - (i - 1) * 0.62 }, t) end
  if m.readout then
    local r = {}
    for i, v in ipairs(V) do
      r[i] = "\\textcolor{wavescope" .. ((i - 1) % 4 + 1) .. "}{" .. (xy and (i == 1 and "X" or "Y") or "CH" .. i) .. " $\\wvnum{" .. v.text ..
        "}$" .. (v.unit ~= "" and "\\," .. v.unit or "") .. "}"
    end
    if not xy then r[#r + 1] = "M $\\wvnum{" .. ttext .. "}$" .. (tu ~= "" and "\\," .. tu or "") end
    out:node("wave scope readout", { 0, -4.72 }, table.concat(r, "\\quad "))
  end
  out:close()
end
end
