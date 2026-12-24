-- hhgym-base-fourier.lua -- schnelle Fouriertransformation und Fourier-Optik
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local FT = require('hhgym-base-fourier')
--   FT.fft(re, im, inverse)      Felder 1..n, n = Zweierpotenz, am Ort
--   FT.fft2(re, im, n, inverse)  n x n Werte zeilenweise in einem Feld (Index (j-1) n + i)
--   FT.freq(i, n)                Frequenz des Index i in Perioden je Bild (-n/2 .. n/2 - 1)
--   FT.object(name, n, o)        Transmission des Objekts, 0..1 (o.periods, o.size, o.duty)
--   FT.filter(re, im, n, f)      f(u, v) -> Faktor (Betrag [, Phase]) in der Fourierebene;
--                                Rueckgabe: Bild re, im und Spektrum |F|^2
--   FT.propagate(re, im, n, dx, z, lam)  freie Ausbreitung (Winkelspektrum), neue Felder
--   FT.grating(M, duty)          Amplituden der Ordnungen 0..M eines Strichgitters
local FT = {}
local sin, cos, pi, floor, sqrt, abs = math.sin, math.cos, math.pi, math.floor, math.sqrt, math.abs

local plans = {}
local function plan(n)
  if plans[n] then return plans[n] end
  local p = { rev = {}, c = {}, s = {} }
  local bits = 0
  while 1 << bits < n do bits = bits + 1 end
  assert(1 << bits == n, "FFT: Laenge muss eine Zweierpotenz sein")
  for i = 0, n - 1 do
    local r, x = 0, i
    for _ = 1, bits do r = r << 1 | x & 1; x = x >> 1 end
    p.rev[i] = r
  end
  for k = 0, n // 2 - 1 do p.c[k], p.s[k] = cos(2 * pi * k / n), -sin(2 * pi * k / n) end
  plans[n] = p
  return p
end
function FT.fft(re, im, inverse)
  local n = #re
  local p = plan(n)
  local rev, C, S = p.rev, p.c, p.s
  for i = 0, n - 1 do
    local j = rev[i]
    if j > i then re[i+1], re[j+1], im[i+1], im[j+1] = re[j+1], re[i+1], im[j+1], im[i+1] end
  end
  local sg = inverse and -1 or 1
  local m = 2
  while m <= n do
    local h, st = m // 2, n // m
    for k = 0, h - 1 do
      local c, s = C[k * st], sg * S[k * st]
      for i = k + 1, n, m do
        local j = i + h
        local a, b = re[j] * c - im[j] * s, re[j] * s + im[j] * c
        re[j], im[j] = re[i] - a, im[i] - b
        re[i], im[i] = re[i] + a, im[i] + b
      end
    end
    m = m * 2
  end
  if inverse then for i = 1, n do re[i], im[i] = re[i] / n, im[i] / n end end
end
function FT.fft2(re, im, n, inverse)
  local a, b = {}, {}
  for j = 0, n - 1 do
    local o = j * n
    for i = 1, n do a[i], b[i] = re[o + i], im[o + i] end
    FT.fft(a, b, inverse)
    for i = 1, n do re[o + i], im[o + i] = a[i], b[i] end
  end
  for i = 1, n do
    for j = 1, n do local q = (j - 1) * n + i; a[j], b[j] = re[q], im[q] end
    FT.fft(a, b, inverse)
    for j = 1, n do local q = (j - 1) * n + i; re[q], im[q] = a[j], b[j] end
  end
end
function FT.freq(i, n) return i <= n // 2 and i - 1 or i - 1 - n end

------------------------------------------------------------------------
-- Objekte; x, y laufen von -1 bis 1 (y nach oben)
------------------------------------------------------------------------
local shapes = {}
local function stripes(x, p, duty) return (x * p / 2 + duty / 2) % 1 < duty end
function shapes.lines(x, _, o) return stripes(x, o.periods, o.duty) end
function shapes.grid(x, y, o) return stripes(x, o.periods, o.duty) and stripes(y, o.periods, o.duty) end
function shapes.mesh(x, y, o) return stripes(x, o.periods, o.duty) or stripes(y, o.periods, o.duty) end
function shapes.circle(x, y, o) return x * x + y * y < o.size ^ 2 end
function shapes.square(x, y, o) return abs(x) < o.size and abs(y) < o.size end
function shapes.ring(x, y, o) local r = sqrt(x * x + y * y) return r < o.size and r > 0.6 * o.size end
function shapes.slits(x, y, o) return abs(y) < o.size and abs(abs(x) - 0.5 * o.size) < 0.18 * o.size end
function shapes.triangle(x, y, o) local s = o.size return y > -0.6 * s and y < s - 1.6 * abs(x) end
function shapes.letter(x, y, o)                    -- F, weil es keine Symmetrie hat
  x, y = x / o.size, y / o.size
  return x > -0.6 and x < -0.25 and abs(y) < 1 or x >= -0.25 and x < 0.65 and y > 0.68 and y < 1
    or x >= -0.25 and x < 0.4 and y > -0.05 and y < 0.27
end
shapes["screened letter"] = function(x, y, o)      -- Buchstabe im Rasterdruck
  return shapes.letter(x, y, o) and stripes(x, o.periods, o.duty)
end
FT.shapes = shapes
function FT.object(name, n, o)
  local f = shapes[name]
  if not f then return nil end
  o = { periods = o and o.periods or 12, duty = o and o.duty or 0.5, size = o and o.size or 0.5 }
  local t = {}
  for j = 1, n do
    local y = 1 - 2 * (j - 0.5) / n
    for i = 1, n do
      local x, s = 2 * (i - 0.5) / n - 1, 0
      for a = -1, 1, 2 do for b = -1, 1, 2 do     -- vier Punkte je Bildpunkt
        if f(x + a / (2 * n), y + b / (2 * n), o) then s = s + 0.25 end
      end end
      t[(j - 1) * n + i] = s
    end
  end
  return t
end

function FT.filter(re, im, n, f)
  local a, b, P = {}, {}, {}
  for i = 1, n * n do a[i], b[i] = re[i], im[i] end
  FT.fft2(a, b, n)
  for j = 1, n do
    local v = -FT.freq(j, n)
    for i = 1, n do
      local q = (j - 1) * n + i
      local x, y = a[q], b[q]
      P[q] = x * x + y * y
      local m, w = f(FT.freq(i, n), v)
      if w then local c, s = m * cos(w), m * sin(w); a[q], b[q] = x * c - y * s, x * s + y * c
      else a[q], b[q] = x * m, y * m end
    end
  end
  FT.fft2(a, b, n, true)
  return a, b, P
end

function FT.propagate(re, im, n, dx, z, lam)
  local L = n * dx
  local a, b = FT.filter(re, im, n, function(u, v)
    local q = 1 - (lam / L) ^ 2 * (u * u + v * v)
    if q <= 0 then return 0 end
    -- ohne die gemeinsame Phase k z
    return 1, 2 * pi / lam * z * (sqrt(q) - 1)
  end)
  return a, b
end

function FT.grating(M, duty)
  local t = {}
  for m = 0, M do t[m] = m == 0 and duty or sin(pi * m * duty) / (pi * m) end
  return t
end
return FT
