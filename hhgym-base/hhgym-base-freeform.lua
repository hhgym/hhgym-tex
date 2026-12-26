-- hhgym-base-freeform.lua -- Kurven und Flaechen zum Gestalten
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local F = require('hhgym-base-freeform')
--   Kurven sind Listen von Bezierstuecken { p0, p1, p2, p3 }; Punkte { x, y }
--   F.hermite(P, A, B)                  Punkte, Tangenten beim Verlassen A[i] und beim Ankommen B[i] (sonst A[i])
--   F.cardinal(P, closed, t, exponent)  Tangenten der Kardinalsplines, t = Spannung; exponent 0 (gleichmaessig), 0.5, 1
--   F.kochanek(P, closed, t, c, b)      Tangenten A, B nach Kochanek und Bartels
--   F.hobby(P, closed, tension)         Bezierstuecke nach Hobby (Metafont, tikz "hobby")
--   F.chaikin(P, closed), F.fourpoint(P, closed)      ein Schritt der Unterteilung
--   F.smooth(xs, ys, lambda)            Werte des Ausgleichssplines an den Stellen xs
--   F.at(s, t)                          Punkt, 1. und 2. Ableitung, Kruemmung
--   F.join(a, b, order)                 b so verschoben, dass Tangente (1) oder auch Kruemmung (2) passen
--   F.surface(N, degree)                Flaeche (u, v in 0..1) -> Punkt; degree nil: Bezier, sonst B-Spline
local I = require("hhgym-base-interpolation")
local F = {}
local sin, cos, sqrt, atan, pi = math.sin, math.cos, math.sqrt, math.atan, math.pi
local function mix(...)                                      -- Linearkombination a, P, b, Q, ...
  local x, y, a = 0, 0, { ... }
  for i = 1, #a, 2 do x, y = x + a[i] * a[i + 1][1], y + a[i] * a[i + 1][2] end
  return { x, y }
end
local function len(p, q) return sqrt((q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2) end
-- Nachbarn mit Nummern ausserhalb: geschlossen zyklisch, sonst nil
local function at(P, i, closed) if closed then return P[(i - 1) % #P + 1] end return P[i] end

function F.hermite(P, A, B, closed)
  local L, n = {}, #P
  B = B or A
  for i = 1, closed and n or n - 1 do
    local j = i % n + 1
    L[i] = { P[i], mix(1, P[i], 1 / 3, A[i]), mix(1, P[j], -1 / 3, B[j]), P[j] }
  end
  return L
end
function F.cardinal(P, closed, t, e)
  local A, B, k = {}, {}, 1 - (t or 0)
  for i = 1, #P do
    local a, b = at(P, i - 1, closed), at(P, i + 1, closed)
    if not a then A[i] = mix(k, b, -k, P[i])
    elseif not b then A[i] = mix(k, P[i], -k, a)
    elseif not e or e == 0 then A[i] = mix(k / 2, b, -k / 2, a)
    else                                                     -- Ableitung nach t, dann mal Laenge des Stuecks
      local h1, h2 = len(a, P[i]) ^ e, len(P[i], b) ^ e
      local d = mix(1 / h1 - 1 / (h1 + h2), P[i], -1 / h1 + 1 / (h1 + h2), a)
      local g = mix(1 / h2 - 1 / (h1 + h2), b, 1 / (h1 + h2) - 1 / h2, P[i])
      local m = mix(1, d, 1, g)
      A[i], B[i] = mix(k * h2, m), mix(k * h1, m)
    end
    B[i] = B[i] or A[i]
  end
  return A, B
end
function F.kochanek(P, closed, t, c, b)
  local A, B = {}, {}
  for i = 1, #P do
    local p, q = at(P, i - 1, closed), at(P, i + 1, closed)
    if p and q then
      local d, g = mix(1, P[i], -1, p), mix(1, q, -1, P[i])
      A[i] = mix((1 - t) * (1 + b) * (1 + c) / 2, d, (1 - t) * (1 - b) * (1 - c) / 2, g)
      B[i] = mix((1 - t) * (1 + b) * (1 - c) / 2, d, (1 - t) * (1 - b) * (1 + c) / 2, g)
    else
      A[i] = p and mix(1 - t, P[i], t - 1, p) or mix(1 - t, q, t - 1, P[i])
      B[i] = A[i]
    end
  end
  return A, B
end
local function turn(v, a) return { v[1] * cos(a) - v[2] * sin(a), v[1] * sin(a) + v[2] * cos(a) } end
local function velocity(a, b)
  return (2 + sqrt(2) * (sin(a) - sin(b) / 16) * (sin(b) - sin(a) / 16) * (cos(a) - cos(b)))
    / (1 + (sqrt(5) - 1) / 2 * cos(a) + (3 - sqrt(5)) / 2 * cos(b))
end
function F.hobby(P, closed, tension)
  local n, a = #P, 1 / (tension or 1)
  local m = closed and n or n - 1                            -- Zahl der Stuecke
  local D, d, psi, M, R = {}, {}, {}, {}, {}
  for i = 1, m do D[i] = mix(1, P[i % n + 1], -1, P[i]) d[i] = len(P[i], P[i % n + 1]) end
  for i = 1, n do
    M[i], psi[i] = {}, 0
    for j = 1, n do M[i][j] = 0 end
    local u, v = D[(i - 2) % n + 1], D[i]
    if closed or i > 1 and i < n then psi[i] = atan(u[1] * v[2] - u[2] * v[1], u[1] * v[1] + u[2] * v[2]) end
  end
  for i = 1, n do
    if not closed and i == 1 then M[1][1], M[1][2], R[1] = 1, 1, -psi[2]
    elseif not closed and i == n then M[n][n], M[n][n - 1], R[n] = 1, 1, 0
    else
      local p, q = (i - 2) % n + 1, i % n + 1
      M[i][p] = M[i][p] + a / d[p]
      M[i][i] = M[i][i] + (3 - a) / d[p] + (3 - a) / d[i]
      M[i][q] = M[i][q] + a / d[i]
      R[i] = -(3 - a) / d[p] * psi[i] - a / d[i] * psi[q]
    end
  end
  local th = n == 2 and not closed and { 0, 0 } or I.solve(M, R)
  local L = {}
  for i = 1, m do
    local j = i % n + 1
    local s, f = th[i], -psi[j] - th[j]
    L[i] = { P[i], mix(1, P[i], a / 3 * velocity(s, f), turn(D[i], s)), mix(1, P[j], -a / 3 * velocity(f, s), turn(D[i], -f)), P[j] }
  end
  return L
end
function F.chaikin(P, closed)
  local Q, n = {}, #P
  if not closed then Q[1] = P[1] end
  for i = 1, closed and n or n - 1 do
    local p, q = P[i], P[i % n + 1]
    if closed or i > 1 then Q[#Q + 1] = mix(0.75, p, 0.25, q) end
    if closed or i < n - 1 then Q[#Q + 1] = mix(0.25, p, 0.75, q) end
  end
  if not closed then Q[#Q + 1] = P[n] end
  return Q
end
function F.fourpoint(P, closed)
  local Q, n = {}, #P
  for i = 1, closed and n or n - 1 do
    local p, q = P[i], at(P, i + 1, closed)
    local a = at(P, i - 1, closed) or mix(2, p, -1, q)       -- am Rand gespiegelter Nachbar
    local b = at(P, i + 2, closed) or mix(2, q, -1, p)
    Q[#Q + 1] = p
    Q[#Q + 1] = mix(9 / 16, p, 9 / 16, q, -1 / 16, a, -1 / 16, b)
  end
  if not closed then Q[#Q + 1] = P[n] end
  return Q
end
-- Reinsch: (R + lambda Q'Q) g = Q'y, Werte y - lambda Q g
function F.smooth(xs, ys, lambda)
  local n, h, q = #xs, {}, {}
  for i = 1, n - 1 do h[i] = xs[i + 1] - xs[i] end
  local M, r = {}, {}
  for j = 1, n - 2 do
    q[j] = { [j] = 1 / h[j], [j + 1] = -1 / h[j] - 1 / h[j + 1], [j + 2] = 1 / h[j + 1] }
    r[j] = 0
    for i, v in pairs(q[j]) do r[j] = r[j] + v * ys[i] end
  end
  for i = 1, n - 2 do
    M[i] = {}
    for j = 1, n - 2 do
      local s = i == j and (h[i] + h[i + 1]) / 3 or math.abs(i - j) == 1 and h[math.max(i, j)] / 6 or 0
      for k, v in pairs(q[i]) do s = s + lambda * v * (q[j][k] or 0) end
      M[i][j] = s
    end
  end
  local g, z = I.solve(M, r), {}
  for i = 1, n do z[i] = ys[i] end
  for j = 1, n - 2 do for i, v in pairs(q[j]) do z[i] = z[i] - lambda * v * g[j] end end
  return z
end
function F.at(s, t)
  local u = 1 - t
  local p = mix(u ^ 3, s[1], 3 * u * u * t, s[2], 3 * u * t * t, s[3], t ^ 3, s[4])
  local a, b, c = mix(3, s[2], -3, s[1]), mix(3, s[3], -3, s[2]), mix(3, s[4], -3, s[3])
  local v = mix(u * u, a, 2 * u * t, b, t * t, c)
  local w = mix(2 * u, mix(1, b, -1, a), 2 * t, mix(1, c, -1, b))
  local l = sqrt(v[1] ^ 2 + v[2] ^ 2)
  return p, v, w, l > 1e-12 and (v[1] * w[2] - v[2] * w[1]) / l ^ 3 or 0
end
function F.join(a, b, order)
  b = { a[4], b[2], b[3], b[4] }
  if order < 1 then return b end
  local _, v, _, k = F.at(a, 1)
  local l, r = sqrt(v[1] ^ 2 + v[2] ^ 2), len(b[1], b[2])
  local e = { v[1] / l, v[2] / l }
  local nrm = { -e[2], e[1] }
  b[2] = mix(1, b[1], r, e)
  if order >= 2 then                                         -- kappa = 2/3 * Hoehe / r^2
    local h = (b[3][1] - b[1][1]) * nrm[1] + (b[3][2] - b[1][2]) * nrm[2]
    b[3] = mix(1, b[3], 1.5 * k * r * r - h, nrm)
  end
  return b
end
-- Gewichte aller Kontrollpunkte: Bernstein oder B-Spline mit Randknoten
local function weights(n, k, t)
  if not k or k >= n - 1 then
    local w, b = {}, 1
    for i = 0, n - 1 do w[i + 1] = b * t ^ i * (1 - t) ^ (n - 1 - i) b = b * (n - 1 - i) / (i + 1) end
    return w
  end
  local function U(i) return math.max(0, math.min(n - k, i - k - 1)) end
  t = math.min(t, 1 - 1e-12) * (n - k)
  local w = {}
  for i = 1, n + k do w[i] = t >= U(i) and t < U(i + 1) and 1 or 0 end
  for r = 1, k do
    for i = 1, n + k - r do
      local d, e, s = U(i + r) - U(i), U(i + r + 1) - U(i + 1), 0
      if d > 0 then s = s + (t - U(i)) / d * w[i] end
      if e > 0 then s = s + (U(i + r + 1) - t) / e * w[i + 1] end
      w[i] = s
    end
  end
  return w
end
F.weights = weights
function F.surface(N, k)
  return function(u, v)
    local a, b, p = weights(#N, k, v), weights(#N[1], k, u), { 0, 0, 0 }
    for j, row in ipairs(N) do for i, q in ipairs(row) do for c = 1, 3 do p[c] = p[c] + a[j] * b[i] * q[c] end end end
    return p
  end
end
return F
