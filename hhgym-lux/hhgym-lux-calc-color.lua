-- hhgym-lux-calc-color.lua -- Farben aus Wellenlaengen, Spektren und Temperaturen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter. Tabelle der Normspektralwerte: siehe unten.
--
--   local C = require('hhgym-lux-calc-color')
--   C.wl_rgb(nm)            -> r, g, b in [0,1]: kraeftige Bildschirmfarbe (Bruton)
--   C.spectral_rgb(nm)      -> r, g, b: farbtreu nach CIE 1931, an sRGB angepasst
--   C.spectrum_rgb(f)       -> Farbe des Spektrums f(nm) (relative Strahlungsleistung)
--   C.blackbody_rgb(T)      -> Farbe eines Schwarzkoerpers (K)
--   C.cie(nm)               -> x, y, z (analytische Naeherung, schnell)
--   C.cmf(nm)               -> x, y, z (Tabelle, 5 nm, kubisch interpoliert)
--   C.spectrum_xyz(f), C.xy(X,Y,Z), C.wl_xy(nm), C.planck_xy(T)
--   C.xyz_to_rgb(X,Y,Z), C.rgb_to_xyz(r,g,b)     lineares sRGB, Weisspunkt D65
--   C.gamma(v), C.fit(r,g,b)                     sRGB-Kennlinie, Anpassung an [0,1]
--   C.rgbspec(r,g,b)        -> Farbangabe fuer xcolor/TikZ
-- Wellenlaengen in Nanometern.
local C = {}
local exp, floor, max, min = math.exp, math.floor, math.max, math.min

-- Wellenlaenge (nm) -> r, g, b in [0,1] (Verfahren nach Bruton, Gamma 0.8,
-- Helligkeitsabfall an den Raendern des sichtbaren Bereichs)
function C.wl_rgb(l, gamma)
  gamma = gamma or 0.8
  local r, g, b = 0, 0, 0
  if l >= 380 and l < 440 then r, g, b = -(l - 440) / 60, 0, 1
  elseif l >= 440 and l < 490 then r, g, b = 0, (l - 440) / 50, 1
  elseif l >= 490 and l < 510 then r, g, b = 0, 1, -(l - 510) / 20
  elseif l >= 510 and l < 580 then r, g, b = (l - 510) / 70, 1, 0
  elseif l >= 580 and l < 645 then r, g, b = 1, -(l - 645) / 65, 0
  elseif l >= 645 and l <= 780 then r, g, b = 1, 0, 0 end
  local f = 0
  if l >= 380 and l < 420 then f = 0.3 + 0.7 * (l - 380) / 40
  elseif l >= 420 and l <= 700 then f = 1
  elseif l > 700 and l <= 780 then f = 0.3 + 0.7 * (780 - l) / 80 end
  local function a(v) return v > 0 and (v * f) ^ gamma or 0 end
  return a(r), a(g), a(b)
end

-- CIE-1931-Normspektralwerte, analytische Naeherung (Wyman, Sloan, Shirley 2013)
local function g3(l, mu, s1, s2)
  local s = l < mu and s1 or s2
  return exp(-0.5 * ((l - mu) / s) ^ 2)
end
function C.cie(l)
  local x = 1.056 * g3(l, 599.8, 37.9, 31.0) + 0.362 * g3(l, 442.0, 16.0, 26.7)
          - 0.065 * g3(l, 501.1, 20.4, 26.2)
  local y = 0.821 * g3(l, 568.8, 46.9, 40.5) + 0.286 * g3(l, 530.9, 16.3, 31.1)
  local z = 1.217 * g3(l, 437.0, 11.8, 36.0) + 0.681 * g3(l, 459.0, 26.0, 13.8)
  return x, y, z
end
-- relative Strahldichte eines Schwarzkoerpers (l in m), nur fuer Farben
function C.planck(l, T) return l ^ -5 / (exp(0.014387768775039337 / (l * T)) - 1) end
local function srgb_gamma(v)
  if v <= 0.0031308 then return 12.92 * v end
  return 1.055 * v ^ (1 / 2.4) - 0.055
end
-- Farbe eines Schwarzkoerpers der Temperatur T (sRGB, hellste Komponente = 1)
function C.blackbody_rgb(T, planck)
  planck = planck or C.planck
  local X, Y, Z = 0, 0, 0
  for l = 380, 780, 2 do
    local B = planck(l * 1e-9, T)
    local x, y, z = C.cie(l)
    X, Y, Z = X + B * x, Y + B * y, Z + B * z
  end
  local r = 3.2406 * X - 1.5372 * Y - 0.4986 * Z
  local g = -0.9689 * X + 1.8758 * Y + 0.0415 * Z
  local b = 0.0557 * X - 0.2040 * Y + 1.0570 * Z
  r, g, b = math.max(r, 0), math.max(g, 0), math.max(b, 0)
  local m = math.max(r, g, b)
  if m <= 0 then return 0, 0, 0 end
  return srgb_gamma(r / m), srgb_gamma(g / m), srgb_gamma(b / m)
end
function C.rgbspec(r, g, b)
  return string.format("{rgb,1:red,%.4f;green,%.4f;blue,%.4f}", r, g, b)
end
C.gamma = srgb_gamma

-----------------------------------------------------------------------------
-- Normspektralwerte CIE 1931 (2 Grad), 380 bis 780 nm in Schritten von 5 nm.
-- Die Zahlen stammen aus dem Python-Paket colour-science 0.4.7:
--   Copyright 2013 Colour Developers, BSD-3-Clause.
--   Redistribution and use in source and binary forms, with or without
--   modification, are permitted provided that the following conditions are met:
--   1. Redistributions of source code must retain the above copyright notice,
--      this list of conditions and the following disclaimer.
--   2. Redistributions in binary form must reproduce the above copyright notice,
--      this list of conditions and the following disclaimer in the documentation
--      and/or other materials provided with the distribution.
--   3. Neither the name of the copyright holder nor the names of its contributors
--      may be used to endorse or promote products derived from this software
--      without specific prior written permission.
--   THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
--   AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
--   IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
--   DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE
--   FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
--   DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR
--   SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER
--   CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY,
--   OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
--   OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
-----------------------------------------------------------------------------
local cie5 = {
  0.001368, 0.000039, 0.006450, 0.002236, 0.000064, 0.010550,
  0.004243, 0.000120, 0.020050, 0.007650, 0.000217, 0.036210,
  0.014310, 0.000396, 0.067850, 0.023190, 0.000640, 0.110200,
  0.043510, 0.001210, 0.207400, 0.077630, 0.002180, 0.371300,
  0.134380, 0.004000, 0.645600, 0.214770, 0.007300, 1.039050,
  0.283900, 0.011600, 1.385600, 0.328500, 0.016840, 1.622960,
  0.348280, 0.023000, 1.747060, 0.348060, 0.029800, 1.782600,
  0.336200, 0.038000, 1.772110, 0.318700, 0.048000, 1.744100,
  0.290800, 0.060000, 1.669200, 0.251100, 0.073900, 1.528100,
  0.195360, 0.090980, 1.287640, 0.142100, 0.112600, 1.041900,
  0.095640, 0.139020, 0.812950, 0.057950, 0.169300, 0.616200,
  0.032010, 0.208020, 0.465180, 0.014700, 0.258600, 0.353300,
  0.004900, 0.323000, 0.272000, 0.002400, 0.407300, 0.212300,
  0.009300, 0.503000, 0.158200, 0.029100, 0.608200, 0.111700,
  0.063270, 0.710000, 0.078250, 0.109600, 0.793200, 0.057250,
  0.165500, 0.862000, 0.042160, 0.225750, 0.914850, 0.029840,
  0.290400, 0.954000, 0.020300, 0.359700, 0.980300, 0.013400,
  0.433450, 0.994950, 0.008750, 0.512050, 1.000000, 0.005750,
  0.594500, 0.995000, 0.003900, 0.678400, 0.978600, 0.002750,
  0.762100, 0.952000, 0.002100, 0.842500, 0.915400, 0.001800,
  0.916300, 0.870000, 0.001650, 0.978600, 0.816300, 0.001400,
  1.026300, 0.757000, 0.001100, 1.056700, 0.694900, 0.001000,
  1.062200, 0.631000, 0.000800, 1.045600, 0.566800, 0.000600,
  1.002600, 0.503000, 0.000340, 0.938400, 0.441200, 0.000240,
  0.854450, 0.381000, 0.000190, 0.751400, 0.321000, 0.000100,
  0.642400, 0.265000, 0.000050, 0.541900, 0.217000, 0.000030,
  0.447900, 0.175000, 0.000020, 0.360800, 0.138200, 0.000010,
  0.283500, 0.107000, 0.000000, 0.218700, 0.081600, 0.000000,
  0.164900, 0.061000, 0.000000, 0.121200, 0.044580, 0.000000,
  0.087400, 0.032000, 0.000000, 0.063600, 0.023200, 0.000000,
  0.046770, 0.017000, 0.000000, 0.032900, 0.011920, 0.000000,
  0.022700, 0.008210, 0.000000, 0.015840, 0.005723, 0.000000,
  0.011359, 0.004102, 0.000000, 0.008111, 0.002929, 0.000000,
  0.005790, 0.002091, 0.000000, 0.004109, 0.001484, 0.000000,
  0.002899, 0.001047, 0.000000, 0.002049, 0.000740, 0.000000,
  0.001440, 0.000520, 0.000000, 0.001000, 0.000361, 0.000000,
  0.000690, 0.000249, 0.000000, 0.000476, 0.000172, 0.000000,
  0.000332, 0.000120, 0.000000, 0.000235, 0.000085, 0.000000,
  0.000166, 0.000060, 0.000000, 0.000117, 0.000042, 0.000000,
  0.000083, 0.000030, 0.000000, 0.000059, 0.000021, 0.000000,
  0.000042, 0.000015, 0.000000,
}
C.lmin, C.lmax, C.lstep = 380, 780, 5
local ncie = #cie5 / 3
local function tab(i, k) return cie5[3 * max(0, min(ncie - 1, i)) + k] end
-- Tabellenwert, dazwischen Catmull-Rom; ausserhalb 0
function C.cmf(l)
  if l < 380 or l > 780 then return 0, 0, 0 end
  local u = (l - 380) / 5
  local i = min(floor(u), ncie - 2)
  local t = u - i
  local r = {}
  for k = 1, 3 do
    local a, b, c, d = tab(i - 1, k), tab(i, k), tab(i + 1, k), tab(i + 2, k)
    r[k] = max(0, b + 0.5 * t * (c - a + t * (2 * a - 5 * b + 4 * c - d + t * (3 * (b - c) + d - a))))
  end
  return r[1], r[2], r[3]
end
function C.spectrum_xyz(f)
  local X, Y, Z = 0, 0, 0
  for i = 0, ncie - 1 do
    local v = f(380 + 5 * i) or 0
    X, Y, Z = X + v * cie5[3*i+1], Y + v * cie5[3*i+2], Z + v * cie5[3*i+3]
  end
  return X, Y, Z
end
function C.xy(X, Y, Z)
  local s = X + Y + Z
  if s == 0 then return 0, 0 end
  return X / s, Y / s
end
function C.wl_xy(l) return C.xy(C.cmf(max(380, min(780, l)))) end
function C.planck_xy(T) return C.xy(C.spectrum_xyz(function(l) return C.planck(l * 1e-9, T) end)) end

-- lineares sRGB (IEC 61966-2-1) <-> XYZ
function C.xyz_to_rgb(X, Y, Z)
  return 3.2404542 * X - 1.5371385 * Y - 0.4985314 * Z,
    -0.9692660 * X + 1.8760108 * Y + 0.0415560 * Z,
    0.0556434 * X - 0.2040259 * Y + 1.0572252 * Z
end
function C.rgb_to_xyz(r, g, b)
  return 0.4124564 * r + 0.3575761 * g + 0.1804375 * b,
    0.2126729 * r + 0.7151522 * g + 0.0721750 * b,
    0.0193339 * r + 0.1191920 * g + 0.9503041 * b
end
-- Farben ausserhalb von sRGB: negative Anteile werden 0 (bleibt kraeftig);
-- hellste Komponente = scale (Vorgabe 1), dann Kennlinie
function C.fit(r, g, b, scale)
  r, g, b = max(r, 0), max(g, 0), max(b, 0)
  local m = max(r, g, b)
  if m <= 0 then return 0, 0, 0 end
  scale = scale or 1
  return srgb_gamma(r / m * scale), srgb_gamma(g / m * scale), srgb_gamma(b / m * scale)
end
function C.spectrum_rgb(f) return C.fit(C.xyz_to_rgb(C.spectrum_xyz(f))) end
-- einfarbiges Licht: Farbton nach CIE, zu den Raendern des Sichtbaren dunkler
function C.spectral_rgb(l)
  if l < 380 or l > 780 then return 0, 0, 0 end
  local f = 1
  if l < 420 then f = 0.12 + 0.88 * (l - 380) / 40 elseif l > 680 then f = 0.12 + 0.88 * (780 - l) / 100 end
  local r, g, b = C.xyz_to_rgb(C.cmf(l))
  return C.fit(r, g, b, f)
end

return C
