-- hhgym-relativity-calc-schwarzschild.lua -- Schwarzschild-Metrik: Koordinaten, Licht, Fall, Bahnen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Einheiten: r in Schwarzschild-Radien r_s, Zeiten in r_s/c.
-- Koordinaten (kind): "schwarzschild" t, "eddington" t + ln|r-1|, "painleve" Zeit frei
-- fallender Uhren (Fall aus der Ruhe im Unendlichen).
--
--   local S = require('hhgym-relativity-calc-schwarzschild')
--   S.tortoise(r)           r + ln|r-1|
--   S.ray(kind, r, out)     Zeit eines radialen Lichtstrahls bei r (bis auf eine Konstante),
--                           out = true nach aussen, sonst nach innen
--   S.cone(kind, r)         zwei Richtungen {dr, dt} in die Zukunft: nach innen, nach aussen
--   S.fall(kind, r)         Zeit beim freien Fall aus dem Unendlichen (bis auf eine Konstante);
--                           kind = "proper": Eigenzeit
--   S.kruskal(r, t)         X, T im Aussenraum (r > 1) oder im Schwarzen Loch (r < 1)
--   S.penrose(X, T)         Bildpunkt x, y des Penrose-Diagramms, i0 bei x = pi
--   S.penroserad(r, t)      dasselbe aus r und t, auch fuer sehr grosse Werte
--   S.penroseflat(r, t)     Penrose-Diagramm der flachen Raumzeit
--   S.flamm(r, R)           Hoehe der Trichterflaeche; R: Radius eines Sterns statt des Lochs
--   S.light(b, x0, stop)    Lichtweg {x, y}-Liste mit Stossparameter b von x = x0 < 0 aus;
--                           stop(x, y) beendet ihn; zweiter Wert: verschluckt?
--   S.orbit(rp, ra, n)      Bahn zwischen rp und ra, n Umlaeufe: {x, y}-Liste, Drehung des
--                           naechsten Punkts je Umlauf (Bogenmass); nil, wenn es keine gibt
--   S.restclock(r), S.orbitclock(r)   Gang ruhender und kreisender Uhren
--   S.orbitgain(R, r)       relativer Gangunterschied einer Uhr auf der Kreisbahn r gegen eine
--                           bei R ruhende, schwaches Feld: Schwerkraft, Geschwindigkeit
local S = {}
local sqrt, abs, log, exp, atan, cos, sin, pi = math.sqrt, math.abs, math.log, math.exp, math.atan,
  math.cos, math.sin, math.pi

function S.tortoise(r) return r + log(abs(r - 1)) end
function S.ray(kind, r, out)
  if kind == "eddington" then return out and r + 2 * log(abs(r - 1)) or -r end
  if kind == "painleve" then
    local q = sqrt(r)
    return out and r + 2 * q + 2 * log(abs(q - 1)) or -(r - 2 * q + 2 * log(q + 1)) end
  return out and S.tortoise(r) or -S.tortoise(r)
end
function S.cone(kind, r)
  if kind == "eddington" then
    if abs(r - 1) < 1e-9 then return { -1, 1 }, { 0, 1 } end
    return { -1, 1 }, { r > 1 and 1 or -1, (r + 1) / abs(r - 1) } end
  if kind == "painleve" then local q = 1 / sqrt(r) return { -q - 1, 1 }, { 1 - q, 1 } end
  if abs(r - 1) < 1e-9 then return { 0, 1 }, { 0, 1 } end
  local s = 1 / abs(1 - 1 / r)
  if r > 1 then return { -1, s }, { 1, s } end
  return { -1, -s }, { -1, s }                -- innen ist die Zukunft bei kleinerem r
end
function S.fall(kind, r)
  local q = sqrt(r)
  local T = -2 / 3 * r * q
  if kind == "proper" or kind == "painleve" then return T end
  if kind == "eddington" then return T - 2 * q + 2 * log(q + 1) end
  return T - 2 * q - log(abs((q - 1) / (q + 1)))
end

function S.kruskal(r, t)
  local e = exp(r / 2) * sqrt(abs(r - 1))
  local c, s = (exp(t / 2) + exp(-t / 2)) / 2 * e, (exp(t / 2) - exp(-t / 2)) / 2 * e
  if r >= 1 then return c, s end
  return s, c
end
function S.penrose(X, T)
  local p, q = atan(T + X), atan(T - X)
  return p - q, p + q
end
function S.penroserad(r, t)
  local z = S.tortoise(r)
  local p, q = atan(exp((t + z) / 2)), atan(exp((z - t) / 2))
  if r > 1 then q = -q end
  return p - q, p + q
end
function S.penroseflat(r, t)
  local p, q = atan(t + r), atan(t - r)
  return p - q, p + q
end

function S.flamm(r, R)
  if R and r < R then                         -- innere Loesung: Kugelkappe
    return 2 * sqrt(R - 1) + sqrt(R ^ 3) * (sqrt(1 - 1 / R) - sqrt(1 - r * r / R ^ 3)) end
  return 2 * sqrt(math.max(0, r - 1))
end

-- u = 1/r: u'' = -u + 3/2 u^2 + k, k = 0 fuer Licht
local function rk(u, w, k, h)
  local function a(x) return k - x + 1.5 * x * x end
  local k1, l1 = w, a(u)
  local k2, l2 = w + h / 2 * l1, a(u + h / 2 * k1)
  local k3, l3 = w + h / 2 * l2, a(u + h / 2 * k2)
  local k4, l4 = w + h * l3, a(u + h * k3)
  return u + h / 6 * (k1 + 2 * k2 + 2 * k3 + k4), w + h / 6 * (l1 + 2 * l2 + 2 * l3 + l4)
end
function S.light(b, x0, stop)
  if abs(b) < 1e-6 then return { { x0, 0 }, { -1, 0 } }, true end
  local s = b < 0 and -1 or 1
  b = abs(b)
  local r = sqrt(x0 * x0 + b * b)
  local phi, u = math.atan(b, x0), 1 / r
  local w = sqrt(math.max(0, 1 / (b * b) - u * u + u ^ 3))
  local out, h = { { x0, s * b } }, 0.02
  for i = 1, 2500 do
    u, w = rk(u, w, 0, h)
    phi = phi - h
    if u <= 1e-4 then break end
    local x, y = cos(phi) / u, s * sin(phi) / u
    if u >= 1 then out[#out + 1] = { cos(phi), s * sin(phi) }; return out, true end
    if i % 2 == 0 or stop(x, y) then out[#out + 1] = { x, y } end
    if stop(x, y) then break end
  end
  return out, false
end
function S.orbit(rp, ra, n)
  local function A(r) return 1 - 1 / r end
  local L2 = (A(ra) - A(rp)) / (A(rp) / rp ^ 2 - A(ra) / ra ^ 2)
  local k = 1 / (2 * L2)
  local up = 1 / rp
  if L2 <= 0 or k - up + 1.5 * up * up >= 0 then return nil end
  local h, u, w, phi, out, adv, turns = 0.01, up, 0, 0, { { rp, 0 } }, nil, 0
  for i = 1, 400000 do
    local w0 = w
    u, w = rk(u, w, k, h); phi = phi + h
    if i % 4 == 0 then out[#out + 1] = { cos(phi) / u, sin(phi) / u } end
    if w0 > 0 and w <= 0 then                 -- wieder am naechsten Punkt
      turns = turns + 1
      adv = adv or phi - h * w / (w - w0) - 2 * pi
      if turns >= n then break end
    end
  end
  return out, adv
end

function S.restclock(r) return sqrt(math.max(0, 1 - 1 / r)) end
function S.orbitclock(r) return sqrt(math.max(0, 1 - 1.5 / r)) end
function S.orbitgain(R, r) return 0.5 * (1 / R - 1 / r), -0.25 / r end

return S
