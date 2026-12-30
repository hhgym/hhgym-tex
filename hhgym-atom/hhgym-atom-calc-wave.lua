-- hhgym-atom-calc-wave.lua -- Wellenfunktionen des Wasserstoffatoms und des Potentialtopfs
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local W = require('hhgym-atom-calc-wave')
--   W.radial(n, l, Z)         Funktion R(r), r in Bohrschen Radien, normiert: Integral r^2 R^2 dr = 1
--   W.rmax(n, l, Z, p)        Radius, der den Anteil p der Wahrscheinlichkeit enthaelt
--   W.orbital(name, Z)        { n=, l=, name=, tex=, R=, Y= (x, y, z mit Betrag 1), psi = f(x, y, z), bound= } oder nil
--                             Namen: 1s, 2px, 2py, 2pz, 3dxy, 3dxz, 3dyz, 3dz2, 3dx2-y2, 4fz3, 4fxz2, 4fyz2, 4fxyz,
--                             4fz(x2-y2), 4fx(x2-3y2), 4fy(3x2-y2); 2p allein meint 2pz, 3d 3dz2, 4f 4fz3
--   W.hybrid(kind, Z)         Liste der Hybridorbitale sp, sp2, sp3 aus 2s und 2p
--   W.level(orbs, p)          Dichte, deren Flaeche den Anteil p der Wahrscheinlichkeit umschliesst
--   W.zeros(f, a, b, n)       Nullstellen einer Funktion
--   W.well(n, L, x)           Potentialtopf mit unendlich hohen Waenden
--   W.finite(U0, L, m)        endlicher Topf: { {E=, k=, q=, even=, A=}, .. }; E und U0 in eV, L in nm
local W = {}
local sqrt, exp, pi, max, min, abs, floor, cos, sin = math.sqrt, math.exp, math.pi, math.max, math.min, math.abs, math.floor, math.cos, math.sin

local function fact(n) local r = 1.0 for i = 2, n do r = r * i end return r end
function W.radial(n, l, Z)
  Z = Z or 1
  local k, a = n - l - 1, 2 * l + 1
  local N = sqrt((2 * Z / n) ^ 3 * fact(k) / (2 * n * fact(n + l)))
  local c = {}                                            -- zugeordnetes Laguerre-Polynom L_k^a
  for i = 0, k do c[i] = (i % 2 == 0 and 1 or -1) * fact(k + a) / (fact(k - i) * fact(a + i) * fact(i)) end
  local s = 2 * Z / n
  return function(r)
    local x = s * r
    local y = c[k]
    for i = k - 1, 0, -1 do y = y * x + c[i] end
    return N * exp(-x / 2) * x ^ l * y
  end
end
function W.rmax(n, l, Z, p)
  local f, s, h = W.radial(n, l, Z), 0, n * n / Z / 200
  for i = 1, 4000 do
    local r = (i - 0.5) * h
    s = s + (r * f(r)) ^ 2 * h
    if s >= (p or 0.95) then return i * h end
  end
  return 4000 * h
end
function W.zeros(f, a, b, n)
  local r, x0, y0 = {}, a, f(a)
  for i = 1, n or 400 do
    local x = a + (b - a) * i / (n or 400)
    local y = f(x)
    if y0 * y < 0 then
      local u, v, fu = x0, x, y0
      for _ = 1, 50 do local m = (u + v) / 2 local fm = f(m) if fm * fu > 0 then u, fu = m, fm else v = m end end
      r[#r + 1] = (u + v) / 2
    end
    x0, y0 = x, y
  end
  return r
end

local q = 1 / (4 * pi)
local Y = {
  s = { [""] = function() return sqrt(q) end },
  p = { x = function(x) return sqrt(3 * q) * x end, y = function(_, y) return sqrt(3 * q) * y end, z = function(_, _, z) return sqrt(3 * q) * z end },
  d = { xy = function(x, y) return sqrt(15 * q) * x * y end, xz = function(x, _, z) return sqrt(15 * q) * x * z end, yz = function(_, y, z) return sqrt(15 * q) * y * z end,
    z2 = function(_, _, z) return sqrt(5 * q / 4) * (3 * z * z - 1) end, ["x2-y2"] = function(x, y) return sqrt(15 * q / 4) * (x * x - y * y) end },
  f = { z3 = function(_, _, z) return sqrt(7 * q / 4) * z * (5 * z * z - 3) end, xz2 = function(x, _, z) return sqrt(21 * q / 8) * x * (5 * z * z - 1) end,
    yz2 = function(_, y, z) return sqrt(21 * q / 8) * y * (5 * z * z - 1) end, xyz = function(x, y, z) return sqrt(105 * q) * x * y * z end,
    ["z(x2-y2)"] = function(x, y, z) return sqrt(105 * q / 4) * z * (x * x - y * y) end, ["x(x2-3y2)"] = function(x, y) return sqrt(35 * q / 8) * x * (x * x - 3 * y * y) end,
    ["y(3x2-y2)"] = function(x, y) return sqrt(35 * q / 8) * y * (3 * x * x - y * y) end },
}
W.angular = Y
local default = { s = "", p = "z", d = "z2", f = "z3" }
local num = { s = 0, p = 1, d = 2, f = 3 }
function W.orbital(name, Z)
  Z = Z or 1
  name = name:gsub("[%s_{}%^$]", "")
  local n, l, m = name:match("^(%d)([spdf])(.*)$")
  n = tonumber(n)
  if not n or n <= num[l] or n > 7 then return nil end
  if m == "" then m = default[l] end
  local A = Y[l][m]
  if not A then return nil end
  local R = W.radial(n, num[l], Z)
  local tex = n .. "\\mathrm " .. l
  if m ~= "" then tex = tex .. "_{" .. m:gsub("(%a)(%d)", "%1^%2"):gsub("3y", "3y") .. "}" end
  return { n = n, l = num[l], name = n .. l .. m, tex = tex, R = R, Y = A, bound = W.rmax(n, num[l], Z, 0.985),
    psi = function(x, y, z)
      local r = sqrt(x * x + y * y + z * z)
      if r < 1e-9 then return l == "s" and R(1e-9) * sqrt(q) or 0 end
      return R(r) * A(x / r, y / r, z / r)
    end }
end
function W.hybrid(kind, Z)
  Z = Z or 1
  local dirs, a
  if kind == "sp" then dirs = { { 0, 0, 1 }, { 0, 0, -1 } } a = 1 / 2
  elseif kind == "sp2" then dirs = { { 1, 0, 0 }, { -0.5, sqrt(3) / 2, 0 }, { -0.5, -sqrt(3) / 2, 0 } } a = 1 / 3
  elseif kind == "sp3" then local t = 1 / sqrt(3) dirs = { { t, t, t }, { -t, -t, t }, { t, -t, -t }, { -t, t, -t } } a = 1 / 4
  else return nil end
  local S, P = W.radial(2, 0, Z), W.radial(2, 1, Z)
  local r = {}
  for i, d in ipairs(dirs) do
    r[i] = { n = 2, dir = d, name = kind .. "-" .. i, bound = W.rmax(2, 0, Z, 0.985), psi = function(x, y, z)
      local s = sqrt(x * x + y * y + z * z)
      if s < 1e-9 then s = 1e-9 end
      return -sqrt(a * q) * S(s) + sqrt((1 - a) * 3 * q) * P(s) * (x * d[1] + y * d[2] + z * d[3]) / s
    end }
  end
  return r
end
-- Haeufigkeit der Dichtewerte auf einem Kugelgitter (Mittelpunkte in r, cos theta, phi)
function W.level(orb, p)
  local nr, nt, nf = 160, 40, 48
  local R = orb.bound * 1.25
  local bins, total = {}, 0
  for i = 1, nr do
    local r = R * (i - 0.5) / nr
    for j = 1, nt do
      local c = -1 + 2 * (j - 0.5) / nt
      local s = sqrt(1 - c * c)
      for k = 1, nf do
        local f = 2 * pi * (k - 0.5) / nf
        local d = orb.psi(r * s * cos(f), r * s * sin(f), r * c) ^ 2
        if d > 1e-30 then
          local b = floor(math.log(d) * 40)
          local w = d * r * r
          bins[b] = (bins[b] or 0) + w
          total = total + w
        end
      end
    end
  end
  local keys = {}
  for b in pairs(bins) do keys[#keys + 1] = b end
  table.sort(keys, function(a, b) return a > b end)
  local s = 0
  for _, b in ipairs(keys) do
    s = s + bins[b]
    if s >= p * total then return exp(b / 40) end
  end
  return exp(keys[#keys] / 40)
end

function W.well(n, L, x) return (x < 0 or x > L) and 0 or sqrt(2 / L) * sin(n * pi * x / L) end
local HB = 0.0380998212                                    -- hbar^2 / (2 m_e) in eV nm^2
W.hbar2m = HB
function W.box(n, L, m) return HB / (m or 1) * (n * pi / L) ^ 2 end
function W.finite(U0, L, m)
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
return W
