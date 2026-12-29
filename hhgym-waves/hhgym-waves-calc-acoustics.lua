-- hhgym-waves-calc-acoustics.lua -- Schallpegel, Hoeren, Tondateien
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- SI-Einheiten; Pegel in dB re 20 uPa bzw. 1 pW/m^2 (in Luft bei 20 Grad gleichwertig).
--   A.level(I), A.intensity(L), A.pressure(L)     Pegel, Intensitaet, Schalldruck (Effektivwert)
--   A.total{L1, L2, ...}                          Summenpegel unabhaengiger Quellen
--   A.contour(phon, f)                            Kurve gleicher Lautstaerke (ISO 226:2003),
--                                                 20..90 phon, 20 Hz .. 12,5 kHz (dazwischen Spline)
--   A.threshold(f)                                Hoerschwelle (ebenda, mit steigendem Ast bis 18 kHz)
--   A.criticalband(f)                             Frequenzgruppe in Hz (Zwicker 1980)
--   A.gases[name]                                 Schallgeschwindigkeit bei 20 Grad in m/s
--   A.wav(datei, f, dauer, rate, o)               f(t) als WAV-Datei (16 Bit, mono); o.volume, o.fade
local A = {}
local log, exp, floor, max, min, abs = math.log, math.exp, math.floor, math.max, math.min, math.abs
local function lg(x) return log(x, 10) end
local N = require("hhgym-cas-num")

A.I0, A.p0 = 1e-12, 2e-5
function A.level(I) return 10 * lg(I / A.I0) end
function A.intensity(L) return A.I0 * 10 ^ (L / 10) end
function A.pressure(L) return A.p0 * 10 ^ (L / 20) end
function A.total(L)
  local s = 0
  for _, l in ipairs(L) do s = s + 10 ^ (l / 10) end
  return 10 * lg(s)
end

-- Tabelle 1 der ISO 226:2003: Exponent, Uebertragungsmass, Hoerschwelle
local fr = { 20, 25, 31.5, 40, 50, 63, 80, 100, 125, 160, 200, 250, 315, 400, 500, 630, 800, 1000, 1250, 1600, 2000,
  2500, 3150, 4000, 5000, 6300, 8000, 10000, 12500 }
local af = { .532, .506, .480, .455, .432, .409, .387, .367, .349, .330, .315, .301, .288, .276, .267, .259, .253, .250,
  .246, .244, .243, .243, .243, .242, .242, .245, .254, .271, .301 }
local Lu = { -31.6, -27.2, -23.0, -19.1, -15.9, -13.0, -10.3, -8.1, -6.2, -4.5, -3.1, -2.0, -1.1, -0.4, 0.0, 0.3, 0.5, 0.0,
  -2.7, -4.1, -1.0, 1.7, 2.5, 1.2, -2.1, -7.1, -11.2, -10.7, -3.1 }
local Tf = { 78.5, 68.7, 59.5, 51.1, 44.0, 37.5, 31.5, 26.5, 22.1, 17.9, 14.4, 11.4, 8.6, 6.2, 4.4, 3.0, 2.2, 2.4, 3.5, 1.7,
  -1.3, -4.2, -6.0, -5.4, -1.5, 6.0, 12.6, 13.9, 12.3 }
A.fmin, A.fmax = 20, 12500
local lf = {}
for i, f in ipairs(fr) do lf[i] = lg(f) end
local cache = {}
function A.contour(phon, f)
  local s = cache[phon]
  if not s then
    local y = {}
    for i = 1, #fr do
      local a = 4.47e-3 * (10 ^ (0.025 * phon) - 1.15) + (0.4 * 10 ^ ((Tf[i] + Lu[i]) / 10 - 9)) ^ af[i]
      y[i] = 10 / af[i] * lg(a) - Lu[i] + 94
    end
    s = N.spline(lf, y)
    cache[phon] = s
  end
  return s(lg(f))
end
local thr
function A.threshold(f)
  if not thr then
    local x, y = { table.unpack(lf) }, { table.unpack(Tf) }
    x[#x + 1], y[#y + 1] = lg(16000), 40        -- oberhalb der Norm: gerundet, stark altersabhaengig
    x[#x + 1], y[#y + 1] = lg(18000), 75
    thr = N.spline(x, y)
  end
  return thr(lg(f))
end
function A.criticalband(f) return 25 + 75 * (1 + 1.4 * (f / 1000) ^ 2) ^ 0.69 end

A.gases = { air = 343, helium = 1007, hydrogen = 1310, ["carbon dioxide"] = 268, oxygen = 326, nitrogen = 349, argon = 319 }

function A.wav(file, f, T, rate, o)
  o = o or {}
  local n = floor(T * rate + 0.5)
  local y, top = {}, 1e-12
  for i = 1, n do
    y[i] = f((i - 1) / rate)
    top = max(top, abs(y[i]))
  end
  local fade, vol = max(1, floor((o.fade or 0.01) * rate)), 32767 * min(1, o.volume or 0.8) / top
  local fh = io.open(file, "wb")
  if not fh then return nil end
  fh:write(string.pack("<c4I4c4c4I4I2I2I4I4I2I2c4I4", "RIFF", 36 + 2 * n, "WAVE", "fmt ", 16, 1, 1, rate, 2 * rate, 2, 16, "data", 2 * n))
  local buf = {}
  for i = 1, n do
    local g = min(1, i / fade, (n - i) / fade)
    buf[#buf + 1] = string.pack("<i2", floor(vol * g * y[i] + 0.5))
    if #buf == 4096 then fh:write(table.concat(buf)) buf = {} end
  end
  fh:write(table.concat(buf))
  fh:close()
  return true
end

return A
