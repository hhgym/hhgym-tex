-- hhgym-base-sundial.lua -- Sonnenuhren: Geometrie ebener Zifferblaetter
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Ortssystem (Osten, Norden, oben), Winkel in Grad. Das Zifferblatt ist eine Ebene mit
-- der Normalen n; Koordinaten darin: x nach rechts, y nach oben, von vorn gesehen.
--   local SD = require('hhgym-base-sundial')
--   d = SD.dial(lat, art, richtung, neigung)
--         art: horizontal, vertical, equatorial, polar, plane
--         richtung: Azimut, in das das Blatt schaut (vertical, plane), Vorgabe Sueden bzw. Norden
--         neigung: Winkel der Normalen gegen den Zenit (plane)
--     d.n, d.e, d.u         Normale, Richtung x, Richtung y
--     d.style               Winkel des Schattenwerfers (Polstab) gegen das Blatt
--     d.centre              Fusspunkt des Polstabs in Einheiten der Hoehe g des Nodus,
--                           bezogen auf den Lotfusspunkt des Nodus; nil beim Polarblatt
--   SD.sun(lat, H, dec)     Richtung zur Sonne (Stundenwinkel H nachmittags positiv)
--   d:shadow(s)             Schatten des Nodus (g = 1) oder nil (Blatt unbeleuchtet, Sonne unten)
--   d:hourline(H)           Einheitsrichtung der Stundenlinie ab d.centre oder nil
--   SD.analemmatic(lat, H)  Stundenpunkt der analemmatischen Uhr (grosse Halbachse 1)
--   SD.zodiac               Deklinationen beim Eintritt in die Tierkreiszeichen
-- Quelle: R. R. J. Rohr, Die Sonnenuhr; J. Meeus, Astronomical Algorithms, Kap. 58.
local SD = {}
local sin, cos, asin, sqrt, abs, rad, deg = math.sin, math.cos, math.asin, math.sqrt, math.abs, math.rad, math.deg
local EPS = 23.4365

local function dot(a, b) return a[1] * b[1] + a[2] * b[2] + a[3] * b[3] end
local function cross(a, b)
  return { a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1] }
end
local M = {}
M.__index = M

function SD.sun(lat, H, dec)
  local h, d, p = rad(H), rad(dec), rad(lat)
  return { -cos(d) * sin(h), sin(d) * cos(p) - cos(d) * cos(h) * sin(p), sin(d) * sin(p) + cos(d) * cos(h) * cos(p) }
end
function SD.dial(lat, kind, facing, tilt)
  local north = lat >= 0
  local az = facing or (north and 180 or 0)
  local z
  if kind == "horizontal" then az, z = north and 180 or 0, 0
  elseif kind == "vertical" then z = 90
  elseif kind == "equatorial" then az, z = north and 0 or 180, 90 - abs(lat)
  elseif kind == "polar" then az, z = north and 180 or 0, abs(lat)
  else z = tilt or 45 end
  local a, t = rad(az), rad(z)
  local d = setmetatable({ lat = lat, kind = kind, facing = az, tilt = z }, M)
  d.n = { sin(t) * sin(a), sin(t) * cos(a), cos(t) }
  d.u = { -cos(t) * sin(a), -cos(t) * cos(a), sin(t) }
  d.e = cross(d.u, d.n)
  local s = north and 1 or -1
  local p = { 0, cos(rad(lat)) * s, sin(rad(lat)) * s }   -- zum sichtbaren Himmelspol
  d.pole = p
  local pn = dot(p, d.n)
  d.style = deg(asin(math.min(1, abs(pn))))
  if abs(pn) > 0.03 then d.centre = { -dot(p, d.e) / pn, -dot(p, d.u) / pn } end
  -- Winkel der Substilare gegen die Richtung y (rechts positiv)
  if d.centre then d.substyle = deg(math.atan(-d.centre[1], -d.centre[2])) end
  if d.style > 89.9 then d.substyle = 0 end
  return d
end
function M:shadow(s, alt)
  if s[3] < sin(rad(alt or 0)) then return nil end
  local sn = dot(s, self.n)
  if sn < 0.02 then return nil end
  return { -dot(s, self.e) / sn, -dot(s, self.u) / sn }
end
function M:at(H, dec, alt) return self:shadow(SD.sun(self.lat, H, dec), alt) end
function M:hourline(H)
  if not self.centre then return nil end
  for k = 0, 10 do
    for _, sg in ipairs(k == 0 and { 1 } or { 1, -1 }) do
      local q = self:at(H, sg * k * EPS / 10)
      if q then
        local x, y = q[1] - self.centre[1], q[2] - self.centre[2]
        local r = sqrt(x * x + y * y)
        if r > 1e-9 then return { x / r, y / r } end
      end
    end
  end
end
-- groesster Abstand Schatten - Mitte bei den Sonnenwenden, kleinster Wert ueber die Stunden
function M:extent()
  local c = self.centre or { 0, 0 }
  local best
  for H = -90, 90, 15 do
    local m
    for _, dec in ipairs({ -EPS, EPS }) do
      local q = self:at(H, dec, 3)
      if q then m = math.max(m or 0, sqrt((q[1] - c[1]) ^ 2 + (q[2] - c[2]) ^ 2)) end
    end
    if m and m > 0.05 and (not best or m < best) then best = m end
  end
  return best or 1
end
function SD.analemmatic(lat, H)
  local s = lat >= 0 and 1 or -1
  return { s * sin(rad(H)), abs(sin(rad(lat))) * cos(rad(H)) }
end
function SD.analemmaticdate(lat, dec)
  return math.tan(rad(dec)) * cos(rad(lat)) * (lat >= 0 and 1 or -1)
end
SD.EPS = EPS
SD.zodiac = {}
for i = 0, 11 do SD.zodiac[i + 1] = deg(asin(sin(rad(EPS)) * sin(rad(30 * i)))) end
return SD
