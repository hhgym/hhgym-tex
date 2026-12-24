-- hhgym-base-signals.lua -- Signale: Fourier-Reihen, Spektrum, Modulation, Abtastung
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local S = require('hhgym-base-signals')
-- Ein Linienspektrum ist {mean = Mittelwert, {f=, a=, p=}, ...}:
--   s(t) = mean + Summe a sin(2 pi f t + p),  a >= 0, nach f geordnet
--   S.series(shape, {f=, A=, phi=, duty=}, n)   erste n Harmonische von "sine", "square",
--                                "triangle", "sawtooth" (auch solche mit Amplitude 0)
--   S.merge(L)                   gleiche Frequenzen zusammenfassen, f < 0 umklappen
--   S.synth(L) -> s(t)           Summe eines Linienspektrums
--   S.fft(re, im)                diskrete Fourier-Transformation am Ort, Laenge 2^k
--   S.lines(s, T, n)             Linienspektrum einer Funktion mit Periode T aus n = 2^k Werten
--   S.am(L, {f=, A=, phi=, depth=, suppressed=})   Spektrum der Amplitudenmodulation mit L
--   S.fm{f=, A=, phi=, fm=, phim=, dev=}           desgl. Frequenzmodulation mit einem Sinuston
--   S.common(T1, T2)             gemeinsame Periode (nil, wenn keine kurze existiert)
--   S.detector(s, tau, h), S.lowpass(s, tau, h)    Diode mit RC-Glied, RC-Tiefpass ab t = 0
--   S.quantize(y, R, bits)       -> Wert, Nummer der Stufe (0 ... 2^bits - 1), Bereich -R ... R
--   S.alias(f, fs)               scheinbare Frequenz nach Abtastung mit fs
--   S.sinc(s, fs)                Rekonstruktion aus Abtastwerten (sinc mit weichem Rand)
-- Nur Zahlen, keine Einheiten und Farben.
local S = {}
local N = require("hhgym-base-num")
local sin, cos, sqrt, abs, exp, pi, floor = math.sin, math.cos, math.sqrt, math.abs, math.exp, math.pi, math.floor
local atan, max, min = math.atan, math.max, math.min

function S.series(shape, q, n)
  local f, A, phi, d = q.f or 1, q.A or 1, q.phi or 0, q.duty or 0.5
  local L = { mean = 0 }
  local function add(i, a, p)
    if a < 0 then a, p = -a, p + pi end
    L[i] = { f = i * f, a = a, p = p }
  end
  if shape == "square" then L.mean = A * (2 * d - 1) end
  for i = 1, n do
    if shape == "square" then add(i, 4 * A / (i * pi) * sin(i * pi * d), i * phi - i * pi * d + pi / 2)
    elseif shape == "triangle" then
      add(i, i % 2 == 0 and 0 or 8 * A / (pi * pi * i * i) * (i % 4 == 1 and 1 or -1), i * phi)
    elseif shape == "sawtooth" then add(i, 2 * A / (i * pi) * (i % 2 == 1 and 1 or -1), i * phi)
    else add(i, i == 1 and A or 0, i * phi) end
    if L[i].a < 1e-12 * A then L[i].a = 0 end
  end
  return L
end

function S.merge(L)
  local M, out = {}, { mean = L.mean or 0 }
  for _, l in ipairs(L) do
    local f, a, p = l.f, l.a, l.p
    if f < 0 then f, p = -f, pi - p end
    M[#M + 1] = { f = f, x = a * cos(p), y = a * sin(p) }
  end
  table.sort(M, function(a, b) return a.f < b.f end)
  local top = #M > 0 and M[#M].f or 1
  local i = 1
  while i <= #M do
    local x, y, j = M[i].x, M[i].y, i + 1
    while M[j] and M[j].f - M[i].f < 1e-9 * top do x, y, j = x + M[j].x, y + M[j].y, j + 1 end
    if M[i].f < 1e-9 * top then out.mean = out.mean + y
    else out[#out + 1] = { f = M[i].f, a = sqrt(x * x + y * y), p = atan(y, x) } end
    i = j
  end
  return out
end

function S.synth(L)
  return function(t)
    local s = L.mean or 0
    for _, l in ipairs(L) do if l.a ~= 0 then s = s + l.a * sin(2 * pi * l.f * t + l.p) end end
    return s
  end
end

function S.fft(re, im)
  local n = #re
  local j = 1
  for i = 1, n - 1 do
    if i < j then re[i], re[j], im[i], im[j] = re[j], re[i], im[j], im[i] end
    local m = n // 2
    while m >= 1 and j > m do j, m = j - m, m // 2 end
    j = j + m
  end
  local len = 2
  while len <= n do
    local h, w = len // 2, -2 * pi / len
    for k = 0, h - 1 do
      local c, s = cos(w * k), sin(w * k)
      for a = k + 1, n, len do
        local b = a + h
        local x, y = c * re[b] - s * im[b], c * im[b] + s * re[b]
        re[b], im[b], re[a], im[a] = re[a] - x, im[a] - y, re[a] + x, im[a] + y
      end
    end
    len = 2 * len
  end
end

function S.lines(s, T, n)
  n = n or 4096
  local re, im = {}, {}
  -- Mitte der Teilstuecke: Sprungstellen bei Vielfachen von T/n liegen dazwischen
  for i = 1, n do re[i], im[i] = s((i - 0.5) * T / n), 0 end
  S.fft(re, im)
  local L = { mean = re[1] / n }
  for k = 1, n // 2 - 1 do
    local x, y = 2 * re[k + 1] / n, 2 * im[k + 1] / n       -- x cos - y sin, um eine halbe Stufe verschoben
    L[k] = { f = k / T, a = sqrt(x * x + y * y), p = atan(x, -y) - pi * k / n }
  end
  return L
end

function S.am(L, q)
  local A, m, phi = q.A or 1, q.depth or 1, q.phi or 0
  local out = { mean = 0 }
  local c = A * ((q.suppressed and 0 or 1) + m * (L.mean or 0))
  if c ~= 0 then out[1] = { f = q.f, a = abs(c), p = c < 0 and phi + pi or phi } end
  for _, l in ipairs(L) do
    if l.a ~= 0 then
      local a = A * m * l.a / 2
      out[#out + 1] = { f = q.f - l.f, a = a, p = phi - l.p + pi / 2 }
      out[#out + 1] = { f = q.f + l.f, a = a, p = phi + l.p - pi / 2 }
    end
  end
  return S.merge(out)
end

-- sin(2 pi f t + phi - b (cos(2 pi fm t + phim) - cos phim)), b = dev/fm
function S.fm(q)
  local b, pm = q.dev / q.fm, q.phim or 0
  local out, p0 = { mean = 0 }, (q.phi or 0) + b * cos(pm)
  for n = -(floor(abs(b)) + 12), floor(abs(b)) + 12 do
    local a = (q.A or 1) * N.besselJ(n, b)
    local p = p0 + n * (pm - pi / 2)
    if a < 0 then a, p = -a, p + pi end
    if a > 1e-9 then out[#out + 1] = { f = q.f + n * q.fm, a = a, p = p } end
  end
  return S.merge(out)
end

function S.common(a, b)
  if not a or not b then return a or b end
  if a < b then a, b = b, a end
  for k = 1, 60 do
    local z = k * a / b
    if abs(z - floor(z + 0.5)) < 1e-6 * k then return k * a end
  end
end

-- schrittweise Rechnung ab t = 0 mit Tabelle; step(y, x0, x1) -> neuer Wert
local function march(s, h, y0, step)
  local tab, x, n = { [0] = y0 }, s(0), 0
  return function(t)
    if t <= 0 then return tab[0] end
    local i = floor(t / h)
    while n <= i do
      local z = s((n + 1) * h)
      tab[n + 1] = step(tab[n], x, z)
      n, x = n + 1, z
    end
    return tab[i] + (t / h - i) * (tab[i + 1] - tab[i])
  end
end
function S.detector(s, tau, h)
  local e = exp(-h / tau)
  return march(s, h, max(0, s(0)), function(y, _, z) return max(y * e, z) end)
end
function S.lowpass(s, tau, h)
  local r = h / tau
  local e = exp(-r)
  -- Eingang je Schritt linear: exakte Loesung
  return march(s, h, 0, function(y, a, b)
    local m = (b - a) / r
    return b - m + (y - a + m) * e
  end)
end

function S.quantize(y, R, bits)
  local n = 2 ^ bits
  local d = 2 * R / n
  local c = max(0, min(n - 1, floor((y + R) / d + 1e-9)))
  return -R + (c + 0.5) * d, floor(c)
end
function S.alias(f, fs) return abs(f - fs * floor(f / fs + 0.5)) end
function S.sinc(s, fs)
  local M, val = 40, {}
  return function(t)
    local u = t * fs
    local c = floor(u + 0.5)
    if abs(u - c) < 1e-9 then return s(c / fs) end
    local y = 0
    for n = c - M, c + M do
      local z = val[n]
      if not z then z = s(n / fs); val[n] = z end
      local d = u - n
      if abs(d) < M then y = y + z * sin(pi * d) / (pi * d) * cos(pi * d / (2 * M)) ^ 2 end
    end
    return y
  end
end

return S
