-- hhgym-quantum-calc-potential.lua -- Potentiale und ihre stationaeren Zustaende (Laengen in nm, Energien in eV)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local P = require('hhgym-quantum-calc-potential')
--   P.hbar2m                        hbar^2/(2 m_e) in eV nm^2;  P.inner(E, V, m) Wellenzahl in 1/nm
--   P.box(n, L, m), P.well(n, L, x) Energie und Wellenfunktion im unendlich tiefen Topf 0..L
--   P.finite(U0, L, m)              alle Zustaende im Topf der Tiefe U0: Liste {E, k, q, even, psi(x)}
--   P.dye(p)                        Farbstoff nach Kuhn mit p C-Atomen in der Kette: L, N Elektronen, lambda in nm
--   P.solve(t, count)               t.kind = well, harmonic, double, chain, step, triangle, morse, term; Felder width, depth, quantum, gap,
--                                   count, step, field, a, f, x1, x2, mass
--       -> { V(x), x1, x2, S = Zustaende {E, psi(x)}, top (Energie, ueber der keine gebundenen Zustaende liegen), walls = {l, r}, segments }
local P = {}
local S = require("hhgym-cas-schroedinger")
local pi, sqrt, sin, cos, exp, abs, max, min, floor, huge = math.pi, math.sqrt, math.sin, math.cos, math.exp, math.abs, math.max, math.min, math.floor, math.huge
local HB = 0.0380998212
P.hbar2m = HB
function P.well(n, L, x) return (x < 0 or x > L) and 0 or sqrt(2 / L) * sin(n * pi * x / L) end
function P.box(n, L, m) return HB / (m or 1) * (n * pi / L) ^ 2 end
function P.finite(U0, L, m)
  m = m or 1
  local r = {}
  local z0 = sqrt(U0 * m / HB) * L / 2
  for i = 0, floor(z0 / (pi / 2)) do
    local even = i % 2 == 0
    local a, b = i * pi / 2 + 1e-12, min((i + 1) * pi / 2, z0) - 1e-12
    local function g(z) local w = sqrt(max(0, z0 * z0 - z * z)) return even and z * sin(z) - w * cos(z) or z * cos(z) + w * sin(z) end
    local ga = g(a)
    if ga * g(b) <= 0 then
      for _ = 1, 80 do local c = (a + b) / 2 if g(c) * ga > 0 then a = c else b = c end end
      local z = (a + b) / 2
      local k, w = 2 * z / L, sqrt(max(0, z0 * z0 - z * z)) * 2 / L
      local edge = even and cos(z) or sin(z)
      local A = 1 / sqrt(L / 2 * (1 + (even and 1 or -1) * sin(2 * z) / (2 * z)) + edge * edge / max(w, 1e-9))
      r[#r + 1] = { E = HB / m * k * k, k = k, q = w, even = even, psi = function(x)
        x = x - L / 2
        if abs(x) <= L / 2 then return A * (even and cos(k * x) or sin(k * x)) end
        return A * edge * exp(-w * (abs(x) - L / 2)) * ((even or x > 0) and 1 or -1)
      end }
    end
  end
  return r
end
function P.inner(E, V, m) return sqrt(max(0, E - V) * (m or 1) / HB) end
-- Elektronengas-Modell: p C-Atome zwischen den Stickstoffatomen, L = (p+3) * 0,139 nm, N = p + 3 Elektronen
function P.dye(p)
  local L, N = (p + 3) * 0.139, p + 3
  return L, N, 1239.841984 / (HB * (pi / L) ^ 2 * (N + 1))
end

local function bound(V, x1, x2, m, count, top, n)
  local r = {}
  for _, s in ipairs(S.states(V, x1, x2, HB / m, count, n or 1000)) do if s.E < top then r[#r + 1] = s end end
  return r
end
-- Topfkette: Stuecke {links, rechts}
local function chain(n, w, g)
  local r = {}
  for i = 1, n do r[i] = { (i - 1) * (w + g), (i - 1) * (w + g) + w } end
  return r
end
function P.solve(t, count)
  local m, k = t.mass or 1, t.kind
  local L = t.width or 1
  local R = { mass = m }
  if k == "well" then
    R.x1, R.x2, R.top = 0, L, t.depth or huge
    if t.depth then
      R.S = P.finite(t.depth, L, m)
      R.V = function(x) return (x < 0 or x > L) and t.depth or 0 end
      R.segments, R.margin = { { 0, L } }, 0.3 * L
    else
      R.S, R.walls = {}, true
      for n = 1, count do R.S[n] = { E = P.box(n, L, m), psi = function(x) return P.well(n, L, x) end } end
      R.V = function() return 0 end
    end
  elseif k == "double" or k == "chain" then
    local g, U0 = t.gap or 0.2, t.depth or 10
    R.segments = chain(k == "double" and 2 or t.count or 3, L, g)
    R.x1, R.x2, R.top, R.margin = 0, R.segments[#R.segments][2], U0, 0.4 * L
    local seg, x0 = R.segments, nil
    R.V = function(x) for _, s in ipairs(seg) do if x >= s[1] and x <= s[2] then return 0 end end return U0 end
    local far = 6 / max(1, sqrt(U0 * m / HB)) + 0.2 * L
    local n = floor(max(1000, min(4000, (R.x2 + 2 * far) / L * 180)))
    -- Kanten der Toepfe gemittelt, sonst haengt die Energie vom Raster ab
    local h = (R.x2 + 2 * far) / n
    local function smooth(x)
      local s = 0
      for _, q in ipairs(seg) do s = s + max(0, min(x + h / 2, q[2]) - max(x - h / 2, q[1])) end
      return U0 * (1 - s / h)
    end
    R.S = bound(smooth, -far, R.x2 + far, m, count, U0, n)
  elseif k == "harmonic" then
    local w = t.quantum or 1
    local a = sqrt(2 * HB / (m * w))                              -- sqrt(hbar/(m omega))
    local f = w / 2 / a ^ 2
    R.V = function(x) return f * x * x end
    local e = (count + 0.5) * w
    R.x2 = sqrt(e / f) R.x1, R.top, R.margin, R.unit = -R.x2, huge, 0, a
    R.S = {}
    for n = 0, count - 1 do                                       -- Hermite-Funktionen, Rekursion ohne Ueberlauf
      R.S[n + 1] = { E = (n + 0.5) * w, psi = function(x)
        local y = x / a
        local p, q = 0, (1 / pi) ^ 0.25 / sqrt(a) * exp(-y * y / 2)
        for i = 1, n do p, q = q, sqrt(2 / i) * y * q - sqrt((i - 1) / i) * p end
        return q
      end }
    end
  elseif k == "step" then
    local U1 = t.step or 2
    R.x1, R.x2, R.walls, R.top = 0, L, true, huge
    R.V = function(x) return x > L / 2 and U1 or 0 end
    R.S = bound(function(x) return abs(x - L / 2) < 1e-9 and U1 / 2 or R.V(x) end, 0, L, m, count, huge)
  elseif k == "triangle" then
    local F = t.field or 1
    R.V = function(x) return x < 0 and huge or F * x end
    local e = 1.2 * (HB / m * F * F) ^ (1 / 3) * (1.5 * pi * (count + 0.5)) ^ (2 / 3)
    R.x1, R.x2, R.leftwall, R.top = 0, e / F, true, huge
    R.S = bound(R.V, 0, 1.6 * R.x2, m, count, huge, 1500)
    R.x2 = 1.25 * R.S[#R.S].E / F
  elseif k == "morse" then
    local D, a = t.depth or 5, t.a or 5
    R.V = function(x) return D * (1 - exp(-a * x)) ^ 2 end
    R.x1, R.x2, R.top = -math.log(1 + sqrt(1.4)) / a, 5 / a, D
    R.S = bound(R.V, R.x1 * 2.5, 14 / a, m, count, D * 0.999, 2000)
  else
    R.V, R.x1, R.x2, R.top = t.f, t.x1 or -1, t.x2 or 1, t.depth or huge
    R.S = bound(function(x) local v = t.f(x) return v ~= v and 1e6 or max(-1e6, min(1e6, v)) end, R.x1, R.x2, m, count, R.top, 1500)
  end
  if k ~= "harmonic" then for i = #R.S, count + 1, -1 do R.S[i] = nil end end
  return R
end
return P
