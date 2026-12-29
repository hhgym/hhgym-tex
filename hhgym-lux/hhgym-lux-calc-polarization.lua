-- hhgym-lux-calc-polarization.lua -- Polarisation mit Stokes-Vektoren und Mueller-Matrizen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local PL = require('hhgym-lux-calc-polarization')
-- Zustand S = { I, Q, U, V }; x waagerecht, y senkrecht, Winkel ab x gegen den
-- Uhrzeiger, Blick der Lichtquelle entgegen. V > 0: rechtszirkular (im Uhrzeigersinn).
--   PL.linear(w), PL.ellipse(psi, chi, I), PL.fields(Ax, Ay, delta), PL.unpolarized()
--   PL.polarizer(S, w, eps), PL.retarder(S, w, delta), PL.rotator(S, w)   (Winkel in Grad)
--   PL.describe(S) -> { I, p = Polarisationsgrad, psi, chi, a, b }   (Halbachsen, sqrt(I p))
--   PL.crystals[name] = { no, ne } bei 589 nm
--   PL.extraordinary(no, ne, c, kx) -> Strahlrichtung { x, z }, Brechzahl
local PL = {}
local sin, cos, rad, deg, sqrt, atan, asin = math.sin, math.cos, math.rad, math.deg, math.sqrt, math.atan, math.asin
local max, min, abs = math.max, math.min, math.abs

function PL.unpolarized(I) return { I or 1, 0, 0, 0 } end
function PL.ellipse(psi, chi, I)
  I = I or 1
  local a, b = rad(2 * psi), rad(2 * (chi or 0))
  return { I, I * cos(b) * cos(a), I * cos(b) * sin(a), I * sin(b) }
end
function PL.linear(w, I) return PL.ellipse(w, 0, I) end
-- Ex = Ax cos(wt), Ey = Ay cos(wt - delta); delta = 90 Grad dreht gegen den Uhrzeiger
function PL.fields(ax, ay, d)
  d = rad(d or 0)
  return { ax * ax + ay * ay, ax * ax - ay * ay, 2 * ax * ay * cos(d), -2 * ax * ay * sin(d) }
end
local function rot(S, w)                           -- Achsen um w drehen
  local c, s = cos(rad(2 * w)), sin(rad(2 * w))
  return { S[1], c * S[2] + s * S[3], -s * S[2] + c * S[3], S[4] }
end
-- eps: durchgelassener Anteil quer zur Durchlassrichtung (ideal 0)
function PL.polarizer(S, w, eps)
  local t = rot(S, w)
  local a, b = (t[1] + t[2]) / 2, (eps or 0) * (t[1] - t[2]) / 2
  local g = sqrt(eps or 0)
  return rot({ a + b, a - b, g * t[3], g * t[4] }, -w)
end
-- schnelle Achse unter w, die langsame bleibt um delta zurueck
function PL.retarder(S, w, d)
  local t = rot(S, w)
  local c, s = cos(rad(d)), sin(rad(d))
  return rot({ t[1], t[2], c * t[3] + s * t[4], -s * t[3] + c * t[4] }, -w)
end
function PL.rotator(S, w) return rot(S, -w) end
function PL.describe(S)
  local I = S[1]
  local P = sqrt(S[2] ^ 2 + S[3] ^ 2 + S[4] ^ 2)
  local r = { I = I, p = I > 1e-12 and min(1, P / I) or 0, psi = 0, chi = 0, a = 0, b = 0 }
  if P > 1e-9 then
    if abs(S[2]) + abs(S[3]) > 1e-9 * P then r.psi = deg(atan(S[3], S[2])) / 2 end
    if r.psi < 0 then r.psi = r.psi + 180 end
    if r.psi > 180 - 1e-7 then r.psi = 0 end
    r.chi = deg(asin(max(-1, min(1, S[4] / P)))) / 2
    r.a, r.b = sqrt(P) * cos(rad(r.chi)), sqrt(P) * sin(rad(r.chi))
  end
  return r
end

PL.crystals = {
  calcite = { 1.6584, 1.4864 }, quartz = { 1.5443, 1.5534 }, ice = { 1.3090, 1.3104 },
  ["magnesium fluoride"] = { 1.3777, 1.3895 }, rutile = { 2.616, 2.903 }, tourmaline = { 1.669, 1.638 },
}
-- Ausserordentlicher Strahl: optische Achse c = {x, z} (Einheitsvektor) in der
-- Einfallsebene, Lot laengs z, kx = n0 sin(a) bleibt an der Flaeche erhalten.
function PL.extraordinary(no, ne, c, kx)
  local A, B = 1 / no ^ 2, 1 / ne ^ 2
  -- (k.c)^2 A' + (k.p)^2 B' = 1 mit laengs der Achse no, quer dazu ne
  local px, pz = -c[2], c[1]
  local qa = A * c[2] ^ 2 + B * pz ^ 2
  local qb = 2 * kx * (A * c[1] * c[2] + B * px * pz)
  local qc = kx ^ 2 * (A * c[1] ^ 2 + B * px ^ 2) - 1
  local D = qb * qb - 4 * qa * qc
  if D < 0 then return nil end
  local kz = (-qb + sqrt(D)) / (2 * qa)
  local u, v = (kx * c[1] + kz * c[2]) * A, (kx * px + kz * pz) * B
  local x, z = u * c[1] + v * px, u * c[2] + v * pz
  local l = sqrt(x * x + z * z)
  return { x / l, z / l }, sqrt(kx * kx + kz * kz)
end
return PL
