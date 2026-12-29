-- hhgym-lux-calc-atmosphere.lua -- Atmosphaerische Optik: Halos, Mie-Streuung, Himmelslicht
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local AT = require('hhgym-lux-calc-atmosphere')
--   AT.nice(nm), AT.nwater(nm)    Brechzahlen von Eis und Wasser
--   AT.mindev(A, n)               kleinste Ablenkung im Prisma mit dem Winkel A (Grad)
--   AT.parhelion(h, n)            Azimutabstand der Nebensonne bei der Sonnenhoehe h (Grad)
--   AT.zenitharc(h, n), AT.horizonarc(h, n)   Hoehe und groesster Azimutabstand oder nil
--   AT.tangentarc(h, n)           Beruehrungsbogen: zwei Listen von Richtungen {x, y, z}
--   AT.airmass(h)                 relative Luftmasse (Kasten, Young 1989)
--   AT.tau(nm)                    optische Dicke der Rayleigh-Streuung im Zenit
--   AT.mie(x, n)                  Streuung an der Kugel: f(cos) -> |S1|^2, |S2|^2; Qsca
--   AT.skypol(sun, p)             Himmelslicht: Polarisationsgrad, Richtung der Schwingung
-- Richtungen: x nach vorn (Azimut der Sonne), y nach rechts, z nach oben. Winkel in Grad.
local AT = {}
local sin, cos, tan, asin, acos = math.sin, math.cos, math.tan, math.asin, math.acos
local sqrt, pi, abs, floor, max, min, exp = math.sqrt, math.pi, math.abs, math.floor, math.max, math.min, math.exp
local rad, deg = math.rad, math.deg

-- Eis (ordentlicher Strahl) nach Warren und Brandt 2008, linear interpoliert
local ice = { { 380, 1.3219 }, { 400, 1.3194 }, { 450, 1.3157 }, { 500, 1.3130 }, { 550, 1.3110 }, { 600, 1.3094 },
  { 650, 1.3080 }, { 700, 1.3069 }, { 780, 1.3054 } }
function AT.nice(l)
  l = max(ice[1][1], min(ice[#ice][1], l))
  for i = 2, #ice do
    local a, b = ice[i-1], ice[i]
    if l <= b[1] then return a[2] + (b[2] - a[2]) * (l - a[1]) / (b[1] - a[1]) end
  end
end
function AT.nwater(l) return 1.3199 + 6878 / l ^ 2 - 1.132e9 / l ^ 4 + 1.11e14 / l ^ 6 end  -- Cauchy

function AT.mindev(A, n)
  local s = n * sin(rad(A / 2))
  return s < 1 and 2 * deg(asin(s)) - A or nil
end
-- Brechzahl fuer die Projektion auf den Hauptschnitt bei schiefem Einfall
local function effective(n, sa) return sqrt(n * n - sa * sa) / sqrt(max(1e-12, 1 - sa * sa)) end
function AT.parhelion(h, n) return AT.mindev(60, effective(n, sin(rad(h)))) end
function AT.zenitharc(h, n)
  local s = n * n - cos(rad(h)) ^ 2
  if s >= 1 then return nil end
  local e = asin(sqrt(s))
  local k = cos(e) / cos(rad(h))
  return deg(e), 90 - deg(asin(min(1, k)))
end
function AT.horizonarc(h, n)
  local s = n * n - sin(rad(h)) ^ 2
  if s >= 1 then return nil end
  local e = acos(sqrt(s))
  -- Eintritt durch die Seitenflaeche: waagrechte Richtung aendert sich nur dort
  local k = cos(rad(h)) / sqrt(s)
  return deg(e), 90 - deg(asin(min(1, k)))
end
function AT.dir(az, h) az, h = rad(az), rad(h); return { cos(h) * cos(az), cos(h) * sin(az), sin(h) } end
local function rotate(v, a, w)
  local c, s = cos(w), sin(w)
  local d = (a[1] * v[1] + a[2] * v[2] + a[3] * v[3]) * (1 - c)
  return { v[1] * c + (a[2] * v[3] - a[3] * v[2]) * s + a[1] * d, v[2] * c + (a[3] * v[1] - a[1] * v[3]) * s + a[2] * d,
    v[3] * c + (a[1] * v[2] - a[2] * v[1]) * s + a[3] * d }
end
-- waagrechte Saeulen: Drehung um die Kristallachse um die kleinste Ablenkung
function AT.tangentarc(h, n)
  local v = AT.dir(0, h)
  local U, L = {}, {}
  for i = -88, 88 do
    local a = { sin(rad(i)), cos(rad(i)), 0 }
    local sa = a[1] * v[1] + a[2] * v[2]
    local D = AT.mindev(60, effective(n, sa))
    if D then
      U[#U+1], L[#L+1] = rotate(v, a, -rad(D)), rotate(v, a, rad(D))
    else U[#U+1], L[#L+1] = false, false end
  end
  return U, L
end

function AT.airmass(h) h = max(-0.5, h) return 1 / (sin(rad(h)) + 0.50572 * (h + 6.07995) ^ -1.6364) end
function AT.tau(l) l = l / 1000 return 0.008569 * l ^ -4 * (1 + 0.0113 * l ^ -2 + 0.00013 * l ^ -4) end

-- Mie-Streuung nach Bohren und Huffman, n reell
function AT.mie(x, n)
  local N = floor(x + 4 * x ^ (1 / 3) + 2.5)
  local y = n * x
  local M = floor(max(N, y)) + 16
  local D = { [M] = 0 }
  for k = M, 1, -1 do D[k-1] = k / y - 1 / (D[k] + k / y) end
  local p0, p1, c0, c1 = cos(x), sin(x), -sin(x), cos(x)
  local ar, ai, br, bi = {}, {}, {}, {}
  local Q = 0
  for k = 1, N do
    local p, c = (2 * k - 1) / x * p1 - p0, (2 * k - 1) / x * c1 - c0
    local function co(f)                            -- (f p - p1) / (f xi - xi1), xi = p - i c
      local r, i = f * p - p1, -(f * c - c1)
      local q = r / (r * r + i * i)
      return r * q, -i * q
    end
    ar[k], ai[k] = co(D[k] / n + k / x)
    br[k], bi[k] = co(D[k] * n + k / x)
    Q = Q + (2 * k + 1) * (ar[k] ^ 2 + ai[k] ^ 2 + br[k] ^ 2 + bi[k] ^ 2)
    p0, p1, c0, c1 = p1, p, c1, c
  end
  return function(mu)
    local q0, q1 = 0, 1
    local s1r, s1i, s2r, s2i = 0, 0, 0, 0
    for k = 1, N do
      local t = k * mu * q1 - (k + 1) * q0
      local f = (2 * k + 1) / (k * (k + 1))
      s1r, s1i = s1r + f * (ar[k] * q1 + br[k] * t), s1i + f * (ai[k] * q1 + bi[k] * t)
      s2r, s2i = s2r + f * (ar[k] * t + br[k] * q1), s2i + f * (ai[k] * t + bi[k] * q1)
      q0, q1 = q1, ((2 * k + 1) * mu * q1 - (k + 1) * q0) / k
    end
    return s1r * s1r + s1i * s1i, s2r * s2r + s2i * s2i
  end, 2 / (x * x) * Q
end

function AT.skypol(s, p)
  local c = s[1] * p[1] + s[2] * p[2] + s[3] * p[3]
  local e = { s[2] * p[3] - s[3] * p[2], s[3] * p[1] - s[1] * p[3], s[1] * p[2] - s[2] * p[1] }
  local l = sqrt(e[1] ^ 2 + e[2] ^ 2 + e[3] ^ 2)
  if l > 1e-9 then e = { e[1] / l, e[2] / l, e[3] / l } end
  return (1 - c * c) / (1 + c * c), e, c
end
return AT
