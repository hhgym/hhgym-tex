-- hhgym-base-modes.lua -- Eigenschwingungen von Staeben, Membranen und Platten
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local M = require('hhgym-base-modes')
--   M.bar(left, right, n)       Biegestab der Laenge 1, Enden "free", "clamped", "supported":
--                               {beta=, X=f(x), slope=f(x)}, max|X| = 1, Frequenz ~ beta^2
--   M.membrane(m, n)            runde Membran, Radius 1: {alpha=j_mn, R=f(r), circles={...}}
--                               m Knotendurchmesser, n = 1, 2, ... (Rand mitgezaehlt), Frequenz ~ alpha
--   M.disc(m, n, edge, nu)      runde Platte, Radius 1, Rand "free", "clamped", "supported":
--                               {lambda=, R=f(r), circles={...}}, n Knotenkreise im Innern,
--                               Frequenz lambda^2/(2 pi R^2) sqrt(D/(rho h))
--   M.plate(a, b, nu, terms)    freie Rechteckplatte a x b (Ritz-Verfahren mit Legendre-Polynomen):
--                               Liste {lambda = w a^2 sqrt(rho h/D), w=f(x,y)}, x, y ab der Mitte,
--                               nach Frequenz geordnet, ohne Starrkoerperbewegungen
-- Die Saite und die Luftsaeule stehen in hhgym-base-waves.lua (W.resonance). Nur Zahlen, keine Einheiten.
local M = {}
local N = require("hhgym-base-num")
local sin, cos, exp, sqrt, abs, pi = math.sin, math.cos, math.exp, math.sqrt, math.abs, math.pi
local max, floor = math.max, math.floor

------------------------------------------------------------------------
-- 1. Biegestab
------------------------------------------------------------------------
function M.bar(left, right, n)
  local flip = false
  if left == "free" and right ~= "free" or left == "supported" and right == "clamped" then
    left, right, flip = right, left, true
  end
  local pair = left .. right
  local f, b0
  -- Gleichungen durch cosh geteilt, damit sie auch fuer grosse beta genau bleiben
  local function sech(b) return 2 / (exp(b) + exp(-b)) end
  local function tanh(b) local e = exp(-2 * b) return (1 - e) / (1 + e) end
  if pair == "freefree" or pair == "clampedclamped" then
    f, b0 = function(b) return cos(b) - sech(b) end, (n + 0.5) * pi
  elseif pair == "clampedfree" then f, b0 = function(b) return cos(b) + sech(b) end, (n - 0.5) * pi
  elseif pair == "supportedsupported" then b0 = n * pi
  else f, b0 = function(b) return sin(b) - cos(b) * tanh(b) end, (n + 0.25) * pi end   -- clamped/supported, supported/free
  local b = f and N.brent(f, b0 - 0.5, b0 + 0.5, 1e-13) or b0
  -- X = p cos + q sin + u e^(b x) + v e^(-b x); u ist klein und wird ohne Ausloeschung berechnet
  local p, q, u, v
  local E, s, c = exp(-b), sin(b), cos(b)
  if pair == "supportedsupported" then p, q, u, v = 0, 1, 0, 0
  elseif left == "supported" then     -- supported/free: sin + g sinh
    local g = s / ((1 / E - E) / 2)
    p, q, u, v = 0, 1, g / 2, -g / 2
  else
    -- cosh + e cos - g (sinh + e sin), e = 1 (frei) oder -1 (eingespannt links)
    local e = left == "free" and 1 or -1
    local d                            -- 1 - g
    local sh = (1 / E - E) / 2
    if pair == "clampedfree" then d = (s - c - E) / (sh + s)
    else d = (c - s - E) / (sh - s) end        -- X(1) = 0 oder X''(1) = 0
    local g = 1 - d
    p, q, u, v = e, -g * e, d / 2, (1 + g) / 2
  end
  local function X(x) return p * cos(b * x) + q * sin(b * x) + u * exp(b * x) + v * exp(-b * x) end
  local function dX(x) return b * (-p * sin(b * x) + q * cos(b * x) + u * exp(b * x) - v * exp(-b * x)) end
  local top = 0
  for i = 0, 200 * n do local y = X(i / (200 * n)) if abs(y) > abs(top) then top = y end end
  top = abs(top)
  if flip then
    return { beta = b, X = function(x) return X(1 - x) / top end, slope = function(x) return -dX(1 - x) / top end }
  end
  return { beta = b, X = function(x) return X(x) / top end, slope = function(x) return dX(x) / top end }
end

------------------------------------------------------------------------
-- 2. Kreis: Membran und Platte
------------------------------------------------------------------------
local J = N.besselJ
-- modifizierte Bessel-Funktion I_n (Potenzreihe, nur positive Glieder)
function M.besselI(n, x)
  local t = 1
  for i = 1, n do t = t * x / 2 / i end
  local s, k, h = t, 1, x * x / 4
  repeat
    t = t * h / (k * (k + n))
    s, k = s + t, k + 1
  until t < 1e-17 * s or k > 500
  return s
end
local I = M.besselI
local function dJ(n, x) return n == 0 and -J(1, x) or (J(n - 1, x) - J(n + 1, x)) / 2 end
local function dI(n, x) return n == 0 and I(1, x) or (I(n - 1, x) + I(n + 1, x)) / 2 end

local function normal(R)
  local top = 0
  for i = 0, 400 do top = max(top, abs(R(i / 400))) end
  return function(r) return R(r) / top end
end

function M.membrane(m, n)
  local a = N.besselJzero(m, n)
  local q = { alpha = a, R = normal(function(r) return J(m, a * r) end), circles = {} }
  for i = 1, n - 1 do q.circles[i] = N.besselJzero(m, i) / a end
  return q
end

function M.disc(m, n, edge, nu)
  nu = nu or 0.3
  -- Randbedingungen A(J) + C A(I) = 0, B(J) + C B(I) = 0; s = -1 fuer J, 1 fuer I
  local function conditions(x, f, df, s)
    local y, d = f(m, x), x * df(m, x)                  -- w und w' am Rand r = 1
    if edge == "clamped" then return y, d end
    -- w'' = -w' + m^2 w + s x^2 w
    local mr = -d + (m * m + s * x * x) * y + nu * (d - m * m * y)
    if edge == "supported" then return y, mr end
    return mr, s * x * x * d - (1 - nu) * m * m * (d - y)
  end
  local function det(x)
    local a, b = conditions(x, J, dJ, -1)
    local c, d = conditions(x, I, dI, 1)
    local l = sqrt(c * c + d * d)
    return (a * d - b * c) / l
  end
  -- frei: ohne Starrkoerperbewegung fehlt bei m = 0, 1 die Schwingung ohne Knotenkreis
  local k = n + 1
  if edge ~= "clamped" and edge ~= "supported" and m < 2 then k = n end
  if k < 1 then return nil end
  local x, y, i = 0.5, det(0.5), 0
  local lam
  while not lam do
    local z = det(x + 0.1)
    if y * z <= 0 then
      i = i + 1
      if i == k then lam = N.brent(det, x, x + 0.1, 1e-12) end
    end
    x, y = x + 0.1, z
    if x > 200 then return nil end
  end
  local a, b = conditions(lam, J, dJ, -1)
  local c, d = conditions(lam, I, dI, 1)
  local C = abs(c) > abs(d) and -a / c or -b / d
  local R = normal(function(r) return J(m, lam * r) + C * I(m, lam * r) end)
  local q = { lambda = lam, R = R, circles = {} }
  local r0, f0 = 0.02, R(0.02)
  for j = 1, 390 do
    local r = 0.02 + j * 0.975 / 390
    local f = R(r)
    if f0 * f < 0 then q.circles[#q.circles + 1] = N.brent(R, r0, r, 1e-12) end
    r0, f0 = r, f
  end
  return q
end

------------------------------------------------------------------------
-- 3. Freie Rechteckplatte (Ritz)
------------------------------------------------------------------------
-- normierte Legendre-Polynome auf [-1,1] mit Ableitungen: Listen ab Grad 0
local function legendre(x, n)
  local p, d, e = { [0] = 1, x }, { [0] = 0, 1 }, { [0] = 0, 0 }
  for k = 2, n do
    p[k] = ((2 * k - 1) * x * p[k - 1] - (k - 1) * p[k - 2]) / k
    d[k] = d[k - 2] + (2 * k - 1) * p[k - 1]
    e[k] = e[k - 2] + (2 * k - 1) * d[k - 1]
  end
  for k = 0, n do
    local s = sqrt(k + 0.5)
    p[k], d[k], e[k] = s * p[k], s * d[k], s * e[k]
  end
  return p, d, e
end
local function gauss(n)
  local X, G = {}, {}
  for i = 1, n do
    local x = cos(pi * (i - 0.25) / (n + 0.5))
    local dp
    for _ = 1, 50 do
      local a, b = 1, x
      for k = 2, n do a, b = b, ((2 * k - 1) * x * b - (k - 1) * a) / k end
      dp = n * (x * b - a) / (x * x - 1)
      local h = b / dp
      x = x - h
      if abs(h) < 1e-15 then break end
    end
    X[i], G[i] = x, 2 / ((1 - x * x) * dp * dp)
  end
  return X, G
end

function M.plate(a, b, nu, terms)
  nu = nu or 0.3
  local n = (terms or 6) * 2 - 1
  local A, B, C = {}, {}, {}           -- Integrale P''P'', P'P', P''P
  for i = 0, n do A[i], B[i], C[i] = {}, {}, {} for j = 0, n do A[i][j], B[i][j], C[i][j] = 0, 0, 0 end end
  local X, G = gauss(n + 2)
  for g = 1, #X do
    local p, d, e = legendre(X[g], n)
    for i = 0, n do for j = 0, n do
      A[i][j] = A[i][j] + G[g] * e[i] * e[j]
      B[i][j] = B[i][j] + G[g] * d[i] * d[j]
      C[i][j] = C[i][j] + G[g] * e[i] * p[j]
    end end
  end
  -- Koeffizienten der normierten Legendre-Polynome: poly[k][Potenz]
  local poly = { [0] = { [0] = 1 }, { [1] = 1 } }
  for k = 2, n do
    poly[k] = {}
    for i, c in pairs(poly[k - 1]) do poly[k][i + 1] = (2 * k - 1) / k * c end
    for i, c in pairs(poly[k - 2]) do poly[k][i] = (poly[k][i] or 0) - (k - 1) / k * c end
  end
  for k = 0, n do for i, c in pairs(poly[k]) do poly[k][i] = c * sqrt(k + 0.5) end end
  local u, v = 4 / (a * a), 4 / (b * b)
  local out = {}
  for px = 0, 1 do
    for py = 0, 1 do                   -- Bloecke gleicher Symmetrie
      local L, K = {}, {}
      for i = px, n, 2 do for j = py, n, 2 do L[#L + 1] = { i, j } end end
      for r, s in ipairs(L) do
        K[r] = {}
        for c, t in ipairs(L) do
          local i, j, k, l = s[1], s[2], t[1], t[2]
          K[r][c] = u * v * (nu * (C[i][k] * C[l][j] + C[k][i] * C[j][l]) + 2 * (1 - nu) * B[i][k] * B[j][l]) +
            (j == l and u * u * A[i][k] or 0) + (i == k and v * v * A[j][l] or 0)
        end
      end
      local ev = require("hhgym-base-oscillation").eigen(K)
      for _, z in ipairs(ev) do
        local w2, vec = z.value, z.vec
        local lam = sqrt(max(0, w2)) * a * a
        if lam > 1e-3 then
          local q = { lambda = lam, px = px, py = py }
          local top
          -- Summe als Polynom in (2x/a)^2 und (2y/b)^2 (Horner-Schema)
          local C2 = {}
          for i = 0, n // 2 do C2[i] = {} for j = 0, n // 2 do C2[i][j] = 0 end end
          for r, t in ipairs(L) do
            for i, f in pairs(poly[t[1]]) do for j, g in pairs(poly[t[2]]) do
              C2[i // 2][j // 2] = C2[i // 2][j // 2] + vec[r] * f * g
            end end
          end
          local function raw(x, y)
            x, y = 2 * x / a, 2 * y / b
            local u, v, s = x * x, y * y, 0
            for i = n // 2, 0, -1 do
              local c, z = C2[i], 0
              for j = n // 2, 0, -1 do z = z * v + c[j] end
              s = s * u + z
            end
            return s * (px == 1 and x or 1) * (py == 1 and y or 1)
          end
          function q.w(x, y)
            if not top then
              top = 1e-12
              for i = 0, 20 do for j = 0, 20 do top = max(top, abs(raw(a * (i / 40), b * (j / 40)))) end end
            end
            return raw(x, y) / top
          end
          out[#out + 1] = q
        end
      end
    end
  end
  table.sort(out, function(x, y)
    if abs(x.lambda - y.lambda) > 1e-6 * x.lambda then return x.lambda < y.lambda end
    return x.px > y.px end)
  return out
end

return M
