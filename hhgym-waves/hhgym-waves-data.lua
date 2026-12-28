-- hhgym-waves-data.lua -- Bibliothek data: Messwerte aus Dateien
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Beschreibungen: file = Datei (gestreckt und verschoben), fit = Messreihe mit shape =
--   sine|damped|exponential|line|slit|double slit.
-- Beide sind Signale (siehe hhgym-waves-signals.lua); die erste Spalte kann auch ein Ort sein.
return function(T)
if not T.signal then require("hhgym-waves-signals")(T) end
local K, D, R = T.K, T.D, T.R
local P, N = require("hhgym-base-plot"), require("hhgym-cas-num")
local warn, num, fmt, quantity, sty, cmd = R.warn, R.num, K.fmt, T.quantity, T.sty, T.cmd
local pi, sin, cos, sqrt, abs, exp = math.pi, math.sin, math.cos, math.sqrt, math.abs, math.exp
local max, min, floor, ceil = math.max, math.min, math.floor, math.ceil

for k in pairs(D.set("file;filehash;column;x scale;scale;x shift;shift;interpolate;fit;domain;guess")) do T.known[k] = true end

------------------------------------------------------------------------
-- 1. Datei
------------------------------------------------------------------------
local cache = {}
function T.kinds.file(m)
  local key = m.file .. "|" .. tostring(m.column)
  if not cache[key] then
    local x, y = P.readxy(m.file, { column = tonumber(m.column) or m.column })
    if not x then warn(y) return end
    cache[key] = { x, y }
  end
  local X, Y = cache[key][1], cache[key][2]
  local sx, sy = quantity(m["x scale"], 1), quantity(m.scale, 1)
  local dx, dy = quantity(m["x shift"], 0), quantity(m.shift, 0)
  local da, db
  if m.domain then da, db = R.range(m.domain) end
  local L = {}
  for i = 1, #X do
    local x = sx * X[i] + dx
    if not da or (x >= da - 1e-12 and x <= db + 1e-12) then L[#L + 1] = { x, sy * Y[i] + dy } end
  end
  if #L < 2 then warn("Messreihe: im Bereich domain liegen keine zwei Werte") return end
  if sx < 0 then table.sort(L, function(a, b) return a[1] < b[1] end) end
  local xs, ys = {}, {}
  for i, p in ipairs(L) do xs[i], ys[i] = p[1], p[2] end
  local a, b, n = xs[1], xs[#xs], #xs
  local g = (m.interpolate == "smooth" and N.spline or N.linterp)(xs, ys)
  local mean, lo, hi, ilo, ihi = 0, math.huge, -math.huge, 1, 1
  for i, y in ipairs(ys) do
    mean = mean + y / n
    if y < lo then lo, ilo = y, i end
    if y > hi then hi, ihi = y, i end
  end
  local V = { start = a, ["end"] = b, count = n, mean = mean, min = lo, max = hi, duration = b - a,
    ["position of max"] = xs[ihi], ["position of min"] = xs[ilo], rate = (n - 1) / (b - a), ["peak to peak"] = hi - lo }
  -- ausserhalb der Messreihe 0
  local o = T.signal(function(t) if t < a or t > b then return 0 end return g(t) end, (b - a) / (n - 1), {
    A = max(abs(lo), abs(hi)), T = b - a, settle = a, w = 2 * pi / (b - a), xs = xs, ys = ys,
    values = function(k) return V[k] end,
    breaks = function(u, v)
      local B = {}
      for _, x in ipairs({ a, b }) do if x > u and x < v then B[#B + 1] = x end end
      return B
    end })
  -- Grundfrequenz: staerkste Linie
  local best
  for _, l in ipairs(T.lines(o, b - a, 4096)) do
    if l.f > 0.5 / (b - a) and (not best or l.a > best.a) then best = l end
  end
  if best then o.w = 2 * pi * best.f end
  return o
end

------------------------------------------------------------------------
-- 2. Ausgleichskurve
------------------------------------------------------------------------
local function sinc2(u) if abs(u) < 1e-6 then return 1 end return (sin(u) / u) ^ 2 end
-- kleinste Quadrate fuer A sin(wt) + B cos(wt) + C mit Gewicht e^(-dt)
local function linear(xs, ys, w, d, step)
  local M, r = { { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 } }, { 0, 0, 0 }
  local yy = 0
  for i = 1, #xs, step do
    local e = exp(-d * (xs[i] - xs[1]))
    local b = { e * sin(w * xs[i]), e * cos(w * xs[i]), 1 }
    for p = 1, 3 do
      r[p] = r[p] + b[p] * ys[i]
      for q = 1, 3 do M[p][q] = M[p][q] + b[p] * b[q] end
    end
    yy = yy + ys[i] ^ 2
  end
  local rr = { r[1], r[2], r[3] }
  local s = require("hhgym-cas-matrix").solve(M, r, 0)
  if not s then return math.huge end
  return yy - s[1] * rr[1] - s[2] * rr[2] - s[3] * rr[3], s
end
local M = {}
-- names: Parameter; f(x, p); guess(o) -> Startwerte; out(p, sp, V, S): abgeleitete Werte
local function oscillation(damped)
  return {
    names = damped and { "a", "b", "offset", "frequency", "damping" } or { "a", "b", "offset", "frequency" },
    guess = function(o)
      local xs, ys, D0 = o.xs, o.ys, o.xs[#o.xs] - o.xs[1]
      local step = max(1, floor(#xs / 600))
      local f0, best, bp = o.w / (2 * pi), math.huge, nil
      for _, d in ipairs(damped and { 0, 0.3, 1, 2, 4, 8 } or { 0 }) do
        for i = -24, 24 do
          local f = f0 + i * 0.05 / D0
          if f > 0.1 / D0 then
            local r, s = linear(xs, ys, 2 * pi * f, d / D0, step)
            if r < best then best, bp = r, { s[1], s[2], s[3], f, d / D0 } end
          end
        end
      end
      if not damped then bp[5] = nil end
      return bp
    end,
    f = function(x, p, x0)
      local e = p[5] and exp(-p[5] * (x - x0)) or 1
      return e * (p[1] * sin(2 * pi * p[4] * x) + p[2] * cos(2 * pi * p[4] * x)) + p[3]
    end,
    out = function(p, sp, x0)
      local A = sqrt(p[1] ^ 2 + p[2] ^ 2)
      local V = { amplitude = A, frequency = p[4], period = 1 / p[4], offset = p[3], damping = p[5] or 0,
        phase = math.deg(math.atan(p[2], p[1])) }
      -- Amplitude zur Zeit 0
      if p[5] then V.amplitude = A * exp(p[5] * x0) end
      local S = { frequency = sp[4], period = sp[4] / p[4] ^ 2, offset = sp[3], damping = sp[5] }
      return V, S, 2 * pi * p[4], A
    end }
end
M.sine, M.damped = oscillation(false), oscillation(true)
M.line = { names = { "offset", "slope" },
  guess = function(o)
    local a, b = N.linfit(o.xs, o.ys)
    if type(a) == "table" then a, b = a.a, a.b end
    return { a, b }
  end,
  f = function(x, p) return p[1] + p[2] * x end }
M.exponential = { names = { "amplitude", "damping", "offset" },
  guess = function(o)
    local xs, ys, n = o.xs, o.ys, #o.xs
    local c = ys[n]
    local a = ys[1] - c
    local x2 = xs[n]
    for i = 1, n do if abs(ys[i] - c) < abs(a) / exp(1) then x2 = xs[i] break end end
    local d = 1 / max(x2 - xs[1], 1e-12)
    return { a * exp(d * xs[1]), d, c }
  end,
  f = function(x, p) return p[1] * exp(-p[2] * x) + p[3] end }
-- Beugungsbilder ueber dem Ort: Breite der Huelle = Abstand der ersten Nullstelle von der Mitte
local function centre(o)
  local n, lo = #o.ys, math.huge
  for _, y in ipairs(o.ys) do lo = min(lo, y) end
  local s, sx, hi = 0, 0, 0
  for i, y in ipairs(o.ys) do s = s + (y - lo) ^ 2 sx = sx + (y - lo) ^ 2 * o.xs[i] hi = max(hi, y - lo) end
  return sx / s, hi, lo, n
end
local function search(o, f, cands)
  local best, bp = math.huge, nil
  local step = max(1, floor(#o.xs / 400))
  for _, p in ipairs(cands) do
    local r = 0
    for i = 1, #o.xs, step do r = r + (o.ys[i] - f(o.xs[i], p)) ^ 2 end
    if r < best then best, bp = r, p end
  end
  return bp
end
M.slit = { names = { "amplitude", "center", "width", "offset" },
  f = function(x, p) return p[1] * sinc2(pi * (x - p[2]) / p[3]) + p[4] end,
  guess = function(o)
    local c, h, lo = centre(o)
    local C, D0 = {}, o.xs[#o.xs] - o.xs[1]
    for i = 1, 60 do C[i] = { h, c, D0 * 0.02 * 1.08 ^ i, lo } end
    return search(o, M.slit.f, C)
  end }
M["double slit"] = { names = { "amplitude", "center", "width", "offset", "fringe spacing" },
  f = function(x, p) return p[1] * sinc2(pi * (x - p[2]) / p[3]) * cos(pi * (x - p[2]) / p[5]) ^ 2 + p[4] end,
  guess = function(o)
    local c, h, lo = centre(o)
    local D0 = o.xs[#o.xs] - o.xs[1]
    local imax = 1
    for i, y in ipairs(o.ys) do if y > o.ys[imax] then imax = i end end
    local C = {}
    -- Streifenabstand: Linien des Spektrums nahe der staerksten ausser den tiefsten
    local L = {}
    for _, l in ipairs(T.lines(o, D0, 4096)) do if l.f > 2.5 / D0 then L[#L + 1] = l end end
    table.sort(L, function(a, b) return a.a > b.a end)
    for k = 1, min(6, #L) do
      for j = -4, 4 do
        for i = 1, 40 do
          for _, x0 in ipairs({ c, o.xs[imax] }) do
            C[#C + 1] = { h, x0, D0 * 0.03 * 1.1 ^ i, lo, 1 / (L[k].f + j * 0.12 / D0) }
          end
        end
      end
    end
    return search(o, M["double slit"].f, C)
  end }

function T.kinds.fit(m, defs, upto)
  local src = T.lookup(defs, K.stripbraces(m.fit), upto)
  if not src then return end
  if not src.xs then warn("fit= braucht eine mit \\waveLoad geladene Messreihe") return end
  local shape = m.shape or "sine"
  local q = M[shape]
  if not q then warn("Ausgleichskurve '" .. tostring(shape) .. "' unbekannt (sine, damped, line, exponential, slit, double slit)") return end
  local o = src
  if m.domain then
    local a, b = R.range(m.domain)
    o = { xs = {}, ys = {}, w = src.w, s = src.s, ht = src.ht, kind = "signal" }
    for i, x in ipairs(src.xs) do if x >= a and x <= b then o.xs[#o.xs + 1], o.ys[#o.ys + 1] = x, src.ys[i] end end
    if #o.xs < 2 then warn("fit: im Bereich domain liegen zu wenige Werte") return end
    o.settle = o.xs[1]
  end
  local n, np = #o.xs, #q.names
  if n <= np then warn("fit: " .. n .. " Werte reichen fuer " .. np .. " Parameter nicht aus") return end
  local p0 = q.guess(o)
  if m.guess then      -- eigene Startwerte, z. B. guess={frequency=2}
    local G = K.parse(m.guess).map
    for i, k in ipairs(q.names) do if G[k] then p0[i] = quantity(G[k], p0[i]) end end
  end
  if not p0 then warn("fit: keine Startwerte gefunden") return end
  local x0 = o.xs[1]
  local function f(x, p) return q.f(x, p, x0) end
  local r = N.lmfit(f, o.xs, o.ys, nil, p0)
  if not r or not r.p then warn("fit: Ausgleichsrechnung ohne Ergebnis") return end
  local p = r.p
  local ss, st, mean = 0, 0, 0
  for _, y in ipairs(o.ys) do mean = mean + y / n end
  for i, x in ipairs(o.xs) do ss = ss + (o.ys[i] - f(x, p)) ^ 2 st = st + (o.ys[i] - mean) ^ 2 end
  -- Unsicherheiten aus der Streuung der Messpunkte um die Kurve
  local sig = sqrt(ss / (n - np))
  local C = r.cov
  local sp = r.sp
  local V, S, w, A
  if q.out then V, S, w, A = q.out(p, sp, x0)
    -- Amplitude: Fehler laengs des Zeigers
    if C then
      local h = sqrt(p[1] ^ 2 + p[2] ^ 2)
      local v = (p[1] ^ 2 * C[1][1] + p[2] ^ 2 * C[2][2] + 2 * p[1] * p[2] * C[1][2]) / h ^ 2
      S.amplitude = sqrt(max(0, v)) * sig
    end
  else V, S = {}, {} for i, k in ipairs(q.names) do V[k], S[k] = p[i], sp[i] end end
  if V.width then V.width = abs(V.width) end
  if V["fringe spacing"] then V["fringe spacing"] = abs(V["fringe spacing"]) end
  V["residual"], V["r squared"] = sqrt(ss / n), st > 0 and 1 - ss / st or 1
  local scale = V["fringe spacing"] or V.width or 2 * pi / (w or 2 * pi / (o.xs[n] - x0))
  return T.signal(function(x) return f(x, p) end, scale / 24, { w = w or 2 * pi / scale, A = A or src.A,
    T = shape == "sine" and 1 / V.frequency or nil, fitted = src, range = { x0, o.xs[n] },
    values = function(k)
      local u = k:match("^uncertainty (.+)$")
      if u then return S[u] end
      return V[k]
    end })
end

------------------------------------------------------------------------
-- 3. Messpunkte und Abweichungen
------------------------------------------------------------------------
local K_dat = D.set(T.common .. "marks;line;every;mark;domain;size")
local function draw(q, m, rest, xs, ys)
  local out = T.out
  local a, b = -math.huge, math.huge
  if m.domain then a, b = R.range(m.domain) elseif q.a then a, b = q.a, q.b end
  local L = {}
  for i, x in ipairs(xs) do if x >= a - 1e-9 and x <= b + 1e-9 then L[#L + 1] = { x, ys[i] } end end
  if #L == 0 then warn("keine Messwerte im gezeichneten Bereich (" .. fmt(xs[1], 6) .. " bis " .. fmt(xs[#xs], 6) .. ")") return end
  local line = K.bool(m.line, false)
  if line then out:poly(sty("wave data line", rest), L) end
  if K.bool(m.marks, not line) then
    local n = max(1, floor(num(m.every, 1)))
    if #L / n > 3000 then n = ceil(#L / 3000) end
    for i = 1, #L, n do
      out:node(sty("wave data mark", m.mark and "wave data " .. m.mark, rest), L[i])
    end
  end
end
function cmd.data(q)
  local o = T.get(q)
  if not o then return end
  if not o.xs then warn("\\waveData braucht eine mit \\waveLoad geladene Messreihe") return end
  local m, rest = D.split(q.opts, K_dat)
  draw(q, m, rest, o.xs, o.ys)
end
local K_res = D.set(T.common .. "marks;line;every;mark;domain;size;scale;sticks")
function cmd.residuals(q)
  local o = T.get(q)
  if not o then return end
  if not o.fitted then warn("\\waveResiduals braucht eine Ausgleichskurve (fit=...)") return end
  local m, rest = D.split(q.opts, K_res)
  local s, xs, ys = quantity(m.scale, 1), {}, {}
  for i, x in ipairs(o.fitted.xs) do
    if x >= o.range[1] - 1e-9 and x <= o.range[2] + 1e-9 then
      xs[#xs + 1], ys[#ys + 1] = x, s * (o.fitted.ys[i] - o.s(x))
      if K.bool(m.sticks, true) and (not q.a or x >= q.a and x <= q.b) then T.out:line("wave data stick", { x, 0 }, { x, ys[#ys] }) end
    end
  end
  draw(q, m, rest, xs, ys)
end
end
