-- hhgym-base-geodesy.lua -- Koordinaten der Landesvermessung und Erdmagnetfeld
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Winkel in Grad, Laengen in m, Ellipsoid WGS 84.
--   local GD = require('hhgym-base-geodesy')
--   GD.utmzone(lon, lat)           Zone (1..60, mit den Ausnahmen in Norwegen und Spitzbergen), Band
--   GD.utm(lon, lat[, zone])       { zone, band, e, n, conv (Meridiankonvergenz), k (Massstab), cm }
--   GD.fromutm(zone, e, n, south)  Laenge, Breite
--   GD.mgrs(u, digits)             UTMREF/MGRS aus GD.utm: "33U UU 91234 21234"
--   GD.antipode(lon, lat)
--   GD.magnetic(lon, lat, h, jahr) { D = Missweisung (Ost +), I = Neigung, F, H, X, Y, Z in nT }
--                                  h in km ueber dem Ellipsoid, jahr als Dezimalzahl
-- Quellen: C. F. F. Karney, Transverse Mercator with an accuracy of a few nanometers
-- (Krueger-Reihen); World Magnetic Model WMM2025 (NOAA NCEI und British Geological
-- Survey, gemeinfrei), gueltig von 2025,0 bis 2030,0.
local GD = {}
local sin, cos, tan, atan, sqrt, floor, abs = math.sin, math.cos, math.tan, math.atan, math.sqrt, math.floor, math.abs
local rad, deg = math.rad, math.deg
local exp, log = math.exp, math.log
local function sinh(x) return (exp(x) - exp(-x)) / 2 end
local function cosh(x) return (exp(x) + exp(-x)) / 2 end
local function asinh(x) return x < 0 and -log(-x + sqrt(x * x + 1)) or log(x + sqrt(x * x + 1)) end
local function atanh(x) return log((1 + x) / (1 - x)) / 2 end
local function wrap(x) return (x + 180) % 360 - 180 end

local a, f = 6378137, 1 / 298.257223563
local n = f / (2 - f)
local e2 = f * (2 - f)
local e = sqrt(e2)
local A1 = a / (1 + n) * (1 + n ^ 2 / 4 + n ^ 4 / 64)
local al = { n / 2 - 2 * n ^ 2 / 3 + 5 * n ^ 3 / 16 + 41 * n ^ 4 / 180, 13 * n ^ 2 / 48 - 3 * n ^ 3 / 5 + 557 * n ^ 4 / 1440,
  61 * n ^ 3 / 240 - 103 * n ^ 4 / 140, 49561 * n ^ 4 / 161280 }
local be = { n / 2 - 2 * n ^ 2 / 3 + 37 * n ^ 3 / 96 - n ^ 4 / 360, n ^ 2 / 48 + n ^ 3 / 15 - 437 * n ^ 4 / 1440,
  17 * n ^ 3 / 480 - 37 * n ^ 4 / 840, 4397 * n ^ 4 / 161280 }
local K0 = 0.9996
local BANDS = "CDEFGHJKLMNPQRSTUVWX"

function GD.utmzone(lon, lat)
  lon = wrap(lon)
  local z = floor((lon + 180) / 6) % 60 + 1
  if lat >= 56 and lat < 64 and lon >= 3 and lon < 12 then z = 32 end
  if lat >= 72 and lat < 84 then
    if lon >= 0 and lon < 9 then z = 31 elseif lon >= 9 and lon < 21 then z = 33
    elseif lon >= 21 and lon < 33 then z = 35 elseif lon >= 33 and lon < 42 then z = 37 end
  end
  local i = floor((lat + 80) / 8) + 1
  if lat >= 80 and lat <= 84 then i = 20 end
  local b = (lat >= -80 and lat <= 84) and BANDS:sub(i, i) or nil
  return z, b
end
function GD.utm(lon, lat, zone)
  local z, b = GD.utmzone(lon, lat)
  z = zone or z
  local cm = 6 * z - 183
  local p, l = rad(lat), rad(wrap(lon - cm))
  local t = sinh(atanh(sin(p)) - e * atanh(e * sin(p)))
  local xi, eta = atan(t, cos(l)), atanh(sin(l) / sqrt(1 + t * t))
  local x, y, pp, qq = eta, xi, 1, 0
  for j = 1, 4 do
    local s, c = sin(2 * j * xi), cos(2 * j * xi)
    local sh, ch = sinh(2 * j * eta), cosh(2 * j * eta)
    y = y + al[j] * s * ch
    x = x + al[j] * c * sh
    pp = pp + 2 * j * al[j] * c * ch
    qq = qq + 2 * j * al[j] * s * sh
  end
  local conv = atan(t * tan(l), sqrt(1 + t * t)) + atan(qq, pp)
  local k = K0 * A1 / a * sqrt(1 - e2 * sin(p) ^ 2) * sqrt(1 + tan(p) ^ 2) * sqrt(pp * pp + qq * qq) / sqrt(t * t + cos(l) ^ 2)
  return { zone = z, band = b, cm = cm, lon = lon, lat = lat, e = 500000 + K0 * A1 * x,
    n = K0 * A1 * y + (lat < 0 and 1e7 or 0), conv = deg(conv), k = k }
end
function GD.fromutm(zone, E, N, south)
  local xi, eta = (N - (south and 1e7 or 0)) / (K0 * A1), (E - 5e5) / (K0 * A1)
  local x, y = xi, eta
  for j = 1, 4 do
    x = x - be[j] * sin(2 * j * xi) * cosh(2 * j * eta)
    y = y - be[j] * cos(2 * j * xi) * sinh(2 * j * eta)
  end
  local t = sin(x) / sqrt(sinh(y) ^ 2 + cos(x) ^ 2)
  -- konforme Breite -> geographische Breite
  local tp = t
  for _ = 1, 8 do
    local s = sinh(e * atanh(e * tp / sqrt(1 + tp * tp)))
    local ti = tp * sqrt(1 + s * s) - s * sqrt(1 + tp * tp)
    tp = tp + (t - ti) / sqrt(1 + ti * ti) * (1 + (1 - e2) * tp * tp) / ((1 - e2) * sqrt(1 + tp * tp))
  end
  return wrap(6 * zone - 183 + deg(atan(sinh(y), cos(x)))), deg(atan(tp))
end
function GD.mgrs(u, digits)
  if not u.band then return nil end
  digits = digits or 5
  local set = { "ABCDEFGH", "JKLMNPQR", "STUVWXYZ" }
  local rows = "ABCDEFGHJKLMNPQRSTUV"
  local c = floor(u.e / 1e5)
  local col = set[(u.zone - 1) % 3 + 1]:sub(c, c)
  local r = (floor(u.n / 1e5) + (u.zone % 2 == 0 and 5 or 0)) % 20
  local s = 10 ^ (5 - digits)
  local fm = "%0" .. digits .. "d"
  local t = u.zone .. u.band .. " " .. col .. rows:sub(r + 1, r + 1)
  if digits == 0 then return t end
  return t .. " " .. string.format(fm, floor(u.e % 1e5 / s)) .. " " .. string.format(fm, floor(u.n % 1e5 / s))
end
function GD.antipode(lon, lat) return wrap(lon + 180), -lat end

-- --------------------------------------------------------------- Erdmagnetfeld
-- WMM2025: n, m, g, h (nT), jaehrliche Aenderung g', h'
local W = {
{1,0,-29351.8,0.0,12.0,0.0},{1,1,-1410.8,4545.4,9.7,-21.5},{2,0,-2556.6,0.0,-11.6,0.0},{2,1,2951.1,-3133.6,-5.2,-27.7},{2,2,1649.3,-815.1,-8.0,-12.1},
{3,0,1361.0,0.0,-1.3,0.0},{3,1,-2404.1,-56.6,-4.2,4.0},{3,2,1243.8,237.5,0.4,-0.3},{3,3,453.6,-549.5,-15.6,-4.1},{4,0,895.0,0.0,-1.6,0.0},
{4,1,799.5,278.6,-2.4,-1.1},{4,2,55.7,-133.9,-6.0,4.1},{4,3,-281.1,212.0,5.6,1.6},{4,4,12.1,-375.6,-7.0,-4.4},{5,0,-233.2,0.0,0.6,0.0},
{5,1,368.9,45.4,1.4,-0.5},{5,2,187.2,220.2,0.0,2.2},{5,3,-138.7,-122.9,0.6,0.4},{5,4,-142.0,43.0,2.2,1.7},{5,5,20.9,106.1,0.9,1.9},
{6,0,64.4,0.0,-0.2,0.0},{6,1,63.8,-18.4,-0.4,0.3},{6,2,76.9,16.8,0.9,-1.6},{6,3,-115.7,48.8,1.2,-0.4},{6,4,-40.9,-59.8,-0.9,0.9},
{6,5,14.9,10.9,0.3,0.7},{6,6,-60.7,72.7,0.9,0.9},{7,0,79.5,0.0,-0.0,0.0},{7,1,-77.0,-48.9,-0.1,0.6},{7,2,-8.8,-14.4,-0.1,0.5},
{7,3,59.3,-1.0,0.5,-0.8},{7,4,15.8,23.4,-0.1,0.0},{7,5,2.5,-7.4,-0.8,-1.0},{7,6,-11.1,-25.1,-0.8,0.6},{7,7,14.2,-2.3,0.8,-0.2},
{8,0,23.2,0.0,-0.1,0.0},{8,1,10.8,7.1,0.2,-0.2},{8,2,-17.5,-12.6,0.0,0.5},{8,3,2.0,11.4,0.5,-0.4},{8,4,-21.7,-9.7,-0.1,0.4},
{8,5,16.9,12.7,0.3,-0.5},{8,6,15.0,0.7,0.2,-0.6},{8,7,-16.8,-5.2,-0.0,0.3},{8,8,0.9,3.9,0.2,0.2},{9,0,4.6,0.0,-0.0,0.0},
{9,1,7.8,-24.8,-0.1,-0.3},{9,2,3.0,12.2,0.1,0.3},{9,3,-0.2,8.3,0.3,-0.3},{9,4,-2.5,-3.3,-0.3,0.3},{9,5,-13.1,-5.2,0.0,0.2},
{9,6,2.4,7.2,0.3,-0.1},{9,7,8.6,-0.6,-0.1,-0.2},{9,8,-8.7,0.8,0.1,0.4},{9,9,-12.9,10.0,-0.1,0.1},{10,0,-1.3,0.0,0.1,0.0},
{10,1,-6.4,3.3,0.0,0.0},{10,2,0.2,0.0,0.1,-0.0},{10,3,2.0,2.4,0.1,-0.2},{10,4,-1.0,5.3,-0.0,0.1},{10,5,-0.6,-9.1,-0.3,-0.1},
{10,6,-0.9,0.4,0.0,0.1},{10,7,1.5,-4.2,-0.1,0.0},{10,8,0.9,-3.8,-0.1,-0.1},{10,9,-2.7,0.9,-0.0,0.2},{10,10,-3.9,-9.1,-0.0,-0.0},
{11,0,2.9,0.0,0.0,0.0},{11,1,-1.5,0.0,-0.0,-0.0},{11,2,-2.5,2.9,0.0,0.1},{11,3,2.4,-0.6,0.0,-0.0},{11,4,-0.6,0.2,0.0,0.1},
{11,5,-0.1,0.5,-0.1,-0.0},{11,6,-0.6,-0.3,0.0,-0.0},{11,7,-0.1,-1.2,-0.0,0.1},{11,8,1.1,-1.7,-0.1,-0.0},{11,9,-1.0,-2.9,-0.1,0.0},
{11,10,-0.2,-1.8,-0.1,0.0},{11,11,2.6,-2.3,-0.1,0.0},{12,0,-2.0,0.0,0.0,0.0},{12,1,-0.2,-1.3,0.0,-0.0},{12,2,0.3,0.7,-0.0,0.0},
{12,3,1.2,1.0,-0.0,-0.1},{12,4,-1.3,-1.4,-0.0,0.1},{12,5,0.6,-0.0,-0.0,-0.0},{12,6,0.6,0.6,0.1,-0.0},{12,7,0.5,-0.1,-0.0,-0.0},
{12,8,-0.1,0.8,0.0,0.0},{12,9,-0.4,0.1,0.0,-0.0},{12,10,-0.2,-1.0,-0.1,-0.0},{12,11,-1.3,0.1,-0.0,0.0},{12,12,-0.7,0.2,-0.1,-0.1},

}
function GD.magnetic(lon, lat, h, year)
  h, year = h or 0, year or 2027
  local dt = year - 2025
  local l, p = rad(lon), rad(math.max(-89.999, math.min(89.999, lat)))
  -- geodaetisch -> geozentrisch
  local A, B = 6378.137, 6356.7523142
  local N = A * A / sqrt((A * cos(p)) ^ 2 + (B * sin(p)) ^ 2)
  local x, z = (N + h) * cos(p), (N * (B / A) ^ 2 + h) * sin(p)
  local r = sqrt(x * x + z * z)
  local pc = atan(z, x)                       -- geozentrische Breite
  local ct, st = sin(pc), cos(pc)             -- Kosinus und Sinus der Poldistanz
  -- Schmidt-normierte Legendre-Funktionen P[n][m] und ihre Ableitung nach der Poldistanz
  local P, Q = { [0] = { [0] = 1 } }, { [0] = { [0] = 0 } }
  for i = 1, 12 do
    P[i], Q[i] = {}, {}
    for m = 0, i do
      if m == i then
        local c = i == 1 and 1 or sqrt((2 * i - 1) / (2 * i))
        P[i][m] = c * st * P[i - 1][i - 1]
        Q[i][m] = c * (st * Q[i - 1][i - 1] + ct * P[i - 1][i - 1])
      else
        local k = sqrt(i * i - m * m)
        local u, v = (2 * i - 1) / k, i > 1 and sqrt((i - 1) ^ 2 - m * m) / k or 0
        local P2, Q2 = (i > 1 and P[i - 2][m]) or 0, (i > 1 and Q[i - 2][m]) or 0
        P[i][m] = u * ct * P[i - 1][m] - v * P2
        Q[i][m] = u * (ct * Q[i - 1][m] - st * P[i - 1][m]) - v * Q2
      end
    end
  end
  local X, Y, Z = 0, 0, 0
  for _, w in ipairs(W) do
    local i, m = w[1], w[2]
    local g, hh = w[3] + dt * w[5], w[4] + dt * w[6]
    local q = (6371.2 / r) ^ (i + 2)
    local cm, sm = cos(m * l), sin(m * l)
    X = X + q * (g * cm + hh * sm) * Q[i][m]
    Y = Y + q * m * (g * sm - hh * cm) * P[i][m] / st
    Z = Z - q * (i + 1) * (g * cm + hh * sm) * P[i][m]
  end
  local d = pc - p
  local Xg, Zg = X * cos(d) - Z * sin(d), X * sin(d) + Z * cos(d)
  local H = sqrt(Xg * Xg + Y * Y)
  return { X = Xg, Y = Y, Z = Zg, H = H, F = sqrt(H * H + Zg * Zg), D = deg(atan(Y, Xg)), I = deg(atan(Zg, H)) }
end

return GD
