-- hhgym-lux-calc-laser.lua -- Gaussstrahl, Resonator, Lasermoden
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local LA = require('hhgym-lux-calc-laser')     (Laengen in m)
--   LA.beam{ lam=, w0=, z0=, M2=, lenses = {{z, f}, ...} } -> Strahl B
--      B.seg[i] = { a, b, w0, z0, zR }    Abschnitte zwischen den Linsen
--      B.w(z), B.R(z)                     Strahlradius, Kruemmungsradius der Wellenfront
--   LA.resonator(L, R1, R2, lam) -> { g1, g2, stable, w0, w1, w2, z0, zR }
--      Hohlspiegel R > 0, eben R = math.huge; z0 = Ort der Taille ab Spiegel 1
--   LA.hermite(m, n), LA.laguerre(p, l [, cosine]) -> I(x, y) mit x, y in Strahlradien,
--      dazu der Betrachtungsradius; das Maximum ist nicht normiert
local LA = {}
local sqrt, abs, huge, pi, exp = math.sqrt, math.abs, math.huge, math.pi, math.exp

function LA.beam(o)
  local lam, M2 = o.lam, o.M2 or 1
  local t = {}
  for i, l in ipairs(o.lenses or {}) do t[i] = l end
  table.sort(t, function(a, b) return a[1] < b[1] end)
  local s = { a = -huge, w0 = o.w0, z0 = o.z0 or 0, zR = pi * o.w0 ^ 2 / (M2 * lam) }
  local B = { seg = { s }, lam = lam, M2 = M2 }
  for _, l in ipairs(t) do
    s.b = l[1]
    -- q = x + i zR kurz vor der Linse, danach 1/q' = 1/q - 1/f
    local x, y = l[1] - s.z0, s.zR
    local n = x * x + y * y
    local re, im = x / n - 1 / l[2], -y / n
    local d = re * re + im * im
    local x2, zR = re / d, -im / d
    s = { a = l[1], z0 = l[1] - x2, zR = zR, w0 = sqrt(M2 * lam * zR / pi), f = l[2] }
    B.seg[#B.seg+1] = s
  end
  s.b = huge
  local function at(z) for _, q in ipairs(B.seg) do if z <= q.b then return q end end end
  function B.w(z) local q = at(z) return q.w0 * sqrt(1 + ((z - q.z0) / q.zR) ^ 2) end
  function B.R(z)
    local q = at(z)
    local x = z - q.z0
    return x == 0 and huge or x * (1 + (q.zR / x) ^ 2)
  end
  return B
end

function LA.resonator(L, R1, R2, lam)
  local g1, g2 = 1 - L / R1, 1 - L / R2
  local r = { g1 = g1, g2 = g2, L = L, R1 = R1, R2 = R2 }
  local p = g1 * g2
  r.stable = p > 0 and p < 1 or (g1 == 0 and g2 == 0)
  if g1 == 0 and g2 == 0 then                      -- konfokal: Grenzwert der Formeln
    r.zR, r.z0 = L / 2, L / 2
  elseif r.stable then
    local d = g1 + g2 - 2 * p
    r.zR, r.z0 = L * sqrt(p * (1 - p)) / abs(d), L * g2 * (1 - g1) / d
  end
  if r.zR then
    r.w0 = sqrt(lam * r.zR / pi)
    r.w1 = r.w0 * sqrt(1 + (r.z0 / r.zR) ^ 2)
    r.w2 = r.w0 * sqrt(1 + ((L - r.z0) / r.zR) ^ 2)
  end
  return r
end

local function hermite(n, x)
  local a, b = 1, 2 * x
  if n == 0 then return a end
  for k = 1, n - 1 do a, b = b, 2 * x * b - 2 * k * a end
  return b
end
local function laguerre(p, l, x)
  local a, b = 1, 1 + l - x
  if p == 0 then return a end
  for k = 1, p - 1 do a, b = b, ((2 * k + 1 + l - x) * b - (k + l) * a) / (k + 1) end
  return b
end
function LA.hermite(m, n)
  local s = sqrt(2)
  return function(x, y)
    return (hermite(m, s * x) * hermite(n, s * y) * exp(-x * x - y * y)) ^ 2
  end, sqrt(math.max(m, n) + 0.5) + 1.2
end
function LA.laguerre(p, l, cosine)
  return function(x, y)
    local r2 = x * x + y * y
    local v = ((2 * r2) ^ (l / 2) * laguerre(p, l, 2 * r2) * exp(-r2)) ^ 2
    if cosine and l > 0 then v = v * math.cos(l * math.atan(y, x)) ^ 2 end
    return v
  end, sqrt((2 * p + l + 1) / 2) + 1.2
end
return LA
