-- hhgym-base-interpolation.lua -- Kurven durch gegebene Punkte
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local I = require('hhgym-base-interpolation')
-- Die mit (Q) markierten Funktionen rechnen auch mit Bruechen aus hhgym-base-rational.
--   I.divided(xs, ys)          (Q) Schema der dividierten Differenzen: D[i][k], i ab 1, k = 0..i-1;
--                              die Koeffizienten der Newton-Form stehen in D[i][i-1]
--   I.neville(xs, ys, x)       (Q) Neville-Schema, gleicher Aufbau; Ergebnis D[n][n-1]
--   I.basis(xs, i)             (Q) Lagrange-Grundpolynom: Koeffizienten c[0..], Nenner
--   I.expand(xs, ys)           (Q) Koeffizienten c[0..n-1] des Polynoms
--   I.polynomial(xs, ys)       Funktion (baryzentrische Formel, auch bei vielen Stellen stabil)
--   I.linear(xs, ys)           (Q) Streckenzug
--   I.spline(xs, ys, ends, s0, s1)  (Q) kubischer Spline; ends = "natural" | "clamped" (Steigungen
--                              s0, s1) | "not-a-knot" | "periodic";  S.M zweite Ableitungen, S.A, S.B System
--   I.hermite(xs, ys, m)       (Q) kubische Stuecke mit den Steigungen m
--   I.akima(xs, ys), I.monotone(xs, ys)  Splines ohne starkes / ohne Ueberschwingen
--     Alle Splines: S.x, S.a, S.b, S.c, S.d mit S_i(x) = a + b(x-x_i) + c(x-x_i)^2 + d(x-x_i)^3
--   I.piecewise(S)             Funktion; ausserhalb der Stellen nil
--   I.trigonometric(ys)        a[0..m], b[1..m] fuer gleich verteilte Stellen einer Periode
--   I.trigfun(a, b, x0, w)     Funktion a0/2 + Summe a_k cos(k w (x-x0)) + b_k sin(..)
--   I.chebyshev(a, b, n)       Tschebyscheff-Stellen, aufsteigend
--   I.bilinear(q11, q21, q12, q22, u, v)  (Q) Wert im Quadrat [0,1]^2
--   I.solve(A, B)              (Q) lineares Gleichungssystem; nil, wenn nicht eindeutig loesbar
local I = {}
local Q = require("hhgym-base-rational")
local abs, floor, pi, cos, sin, max, min = math.abs, math.floor, math.pi, math.cos, math.sin, math.max, math.min
local val = Q.value

function I.divided(xs, ys)
  local D = {}
  for i = 1, #xs do
    D[i] = { [0] = ys[i] }
    for k = 1, i - 1 do D[i][k] = (D[i][k - 1] - D[i - 1][k - 1]) / (xs[i] - xs[i - k]) end
  end
  return D
end
function I.neville(xs, ys, x)
  local D = {}
  for i = 1, #xs do
    D[i] = { [0] = ys[i] }
    for k = 1, i - 1 do
      D[i][k] = ((x - xs[i - k]) * D[i][k - 1] - (x - xs[i]) * D[i - 1][k - 1]) / (xs[i] - xs[i - k])
    end
  end
  return D
end
-- (c0 + c1 x + ..) * (x - r)
local function times(c, r)
  local n, p = #c, {}
  for i = 0, n + 1 do
    local s = 0
    if i > 0 then s = c[i - 1] + s end
    if i <= n then s = s - c[i] * r end
    p[i] = s
  end
  return p
end
function I.basis(xs, i)
  local c, den = { [0] = 1 }, 1
  for j = 1, #xs do
    if j ~= i then c, den = times(c, xs[j]), den * (xs[i] - xs[j]) end
  end
  return c, den
end
function I.expand(xs, ys)
  local D, n = I.divided(xs, ys), #xs
  local c = { [0] = D[n][n - 1] }
  for i = n - 1, 1, -1 do c = times(c, xs[i]) c[0] = c[0] + D[i][i - 1] end
  return c
end
function I.polynomial(xs, ys)
  local n, w, lo, hi = #xs, {}, xs[1], xs[1]
  for _, x in ipairs(xs) do lo, hi = min(lo, x), max(hi, x) end
  local s = hi > lo and 4 / (hi - lo) or 1                    -- gegen Ueberlauf bei vielen Stellen
  for i = 1, n do
    local p = 1
    for j = 1, n do if j ~= i then p = p * (xs[i] - xs[j]) * s end end
    w[i] = 1 / p
  end
  return function(x)
    local a, b = 0, 0
    for i = 1, n do
      local d = x - xs[i]
      if d == 0 then return ys[i] end
      a, b = a + w[i] * ys[i] / d, b + w[i] / d
    end
    return a / b
  end
end

function I.solve(A, B)
  local n, M = #B, {}
  for i = 1, n do M[i] = {} for j = 1, n do M[i][j] = A[i][j] or 0 end M[i][n + 1] = B[i] end
  for k = 1, n do
    local p = k
    for i = k + 1, n do if abs(val(M[i][k])) > abs(val(M[p][k])) then p = i end end
    if abs(val(M[p][k])) < 1e-13 then return nil end
    M[k], M[p] = M[p], M[k]
    for i = k + 1, n do
      if val(M[i][k]) ~= 0 then
        local f = M[i][k] / M[k][k]
        for j = k, n + 1 do M[i][j] = M[i][j] - f * M[k][j] end
      end
    end
  end
  local x = {}
  for i = n, 1, -1 do
    local s = M[i][n + 1]
    for j = i + 1, n do s = s - M[i][j] * x[j] end
    x[i] = s / M[i][i]
  end
  return x
end

function I.linear(xs, ys)
  local S = { x = xs, a = {}, b = {}, c = {}, d = {} }
  for i = 1, #xs - 1 do S.a[i], S.b[i], S.c[i], S.d[i] = ys[i], (ys[i + 1] - ys[i]) / (xs[i + 1] - xs[i]), 0, 0 end
  return S
end
function I.hermite(xs, ys, m)
  local S = { x = xs, a = {}, b = {}, c = {}, d = {}, m = m }
  for i = 1, #xs - 1 do
    local h = xs[i + 1] - xs[i]
    local s = (ys[i + 1] - ys[i]) / h
    S.a[i], S.b[i] = ys[i], m[i]
    S.c[i], S.d[i] = (3 * s - 2 * m[i] - m[i + 1]) / h, (m[i] + m[i + 1] - 2 * s) / (h * h)
  end
  return S
end
function I.spline(xs, ys, ends, s0, s1)
  local n = #xs
  if n == 2 and ends ~= "clamped" then
    local S = I.linear(xs, ys)
    S.M = { 0, 0 }
    return S
  end
  local h, s, A, B = {}, {}, {}, {}
  for i = 1, n - 1 do h[i] = xs[i + 1] - xs[i] s[i] = (ys[i + 1] - ys[i]) / h[i] end
  for i = 1, n do A[i] = {} for j = 1, n do A[i][j] = 0 end end
  for i = 2, n - 1 do
    A[i][i - 1], A[i][i], A[i][i + 1] = h[i - 1], 2 * (h[i - 1] + h[i]), h[i]
    B[i] = 6 * (s[i] - s[i - 1])
  end
  if ends == "clamped" then
    A[1][1], A[1][2], B[1] = 2 * h[1], h[1], 6 * (s[1] - s0)
    A[n][n - 1], A[n][n], B[n] = h[n - 1], 2 * h[n - 1], 6 * (s1 - s[n - 1])
  elseif ends == "periodic" then
    A[1][1], A[1][n], B[1] = 1, -1, 0
    A[n][1], A[n][2], A[n][n - 1], A[n][n] = 2 * h[1], h[1], h[n - 1], 2 * h[n - 1]
    if n == 3 then A[n][2] = h[1] + h[2] end
    B[n] = 6 * (s[1] - s[n - 1])
  elseif ends == "not-a-knot" and n > 3 then
    A[1][1], A[1][2], A[1][3], B[1] = h[2], -(h[1] + h[2]), h[1], 0
    A[n][n - 2], A[n][n - 1], A[n][n], B[n] = h[n - 1], -(h[n - 2] + h[n - 1]), h[n - 2], 0
  elseif ends == "not-a-knot" then                          -- drei Punkte: eine Parabel
    A[1][1], A[1][2], B[1], A[n][n - 1], A[n][n], B[n] = 1, -1, 0, -1, 1, 0
  else A[1][1], B[1], A[n][n], B[n] = 1, 0, 1, 0 end
  local M = I.solve(A, B)
  if not M then return nil end
  local S = { x = xs, a = {}, b = {}, c = {}, d = {}, M = M, A = A, B = B, h = h, s = s }
  for i = 1, n - 1 do
    S.a[i], S.c[i], S.d[i] = ys[i], M[i] / 2, (M[i + 1] - M[i]) / (6 * h[i])
    S.b[i] = s[i] - h[i] * (2 * M[i] + M[i + 1]) / 6
  end
  return S
end
local function slopes(xs, ys)
  local h, s = {}, {}
  for i = 1, #xs - 1 do h[i] = xs[i + 1] - xs[i] s[i] = (ys[i + 1] - ys[i]) / h[i] end
  return h, s
end
function I.akima(xs, ys)
  local n = #xs
  local _, s = slopes(xs, ys)
  if n == 2 then return I.hermite(xs, ys, { s[1], s[1] }) end
  s[0] = 2 * s[1] - s[2]
  s[-1] = 2 * s[0] - s[1]
  s[n] = 2 * s[n - 1] - s[n - 2]
  s[n + 1] = 2 * s[n] - s[n - 1]
  local m = {}
  for i = 1, n do
    local u, v = abs(s[i + 1] - s[i]), abs(s[i - 1] - s[i - 2])
    m[i] = u + v < 1e-12 and (s[i - 1] + s[i]) / 2 or (u * s[i - 1] + v * s[i]) / (u + v)
  end
  return I.hermite(xs, ys, m)
end
-- Fritsch und Butland: gewichtetes harmonisches Mittel, an Extremstellen Steigung 0
function I.monotone(xs, ys)
  local n = #xs
  local h, s = slopes(xs, ys)
  if n == 2 then return I.hermite(xs, ys, { s[1], s[1] }) end
  local m = {}
  for i = 2, n - 1 do
    if s[i - 1] * s[i] <= 0 then m[i] = 0
    else
      local u, v = 2 * h[i] + h[i - 1], h[i] + 2 * h[i - 1]
      m[i] = (u + v) / (u / s[i - 1] + v / s[i])
    end
  end
  local function edge(h1, h2, s1, s2)
    local e = ((2 * h1 + h2) * s1 - h1 * s2) / (h1 + h2)
    if e * s1 <= 0 then return 0 end
    if s1 * s2 <= 0 and abs(e) > 3 * abs(s1) then return 3 * s1 end
    return e
  end
  m[1], m[n] = edge(h[1], h[2], s[1], s[2]), edge(h[n - 1], h[n - 2], s[n - 1], s[n - 2])
  return I.hermite(xs, ys, m)
end
function I.piecewise(S)
  local x, n = {}, #S.x
  for i = 1, n do x[i] = val(S.x[i]) end
  local a, b, c, d = {}, {}, {}, {}
  for i = 1, n - 1 do a[i], b[i], c[i], d[i] = val(S.a[i]), val(S.b[i]), val(S.c[i]), val(S.d[i]) end
  local e = 1e-9 * (x[n] - x[1])
  return function(t)
    if t < x[1] - e or t > x[n] + e then return nil end
    local lo, hi = 1, n
    while hi - lo > 1 do local k = (lo + hi) // 2 if t >= x[k] then lo = k else hi = k end end
    local u = t - x[lo]
    return a[lo] + u * (b[lo] + u * (c[lo] + u * d[lo]))
  end
end

function I.trigonometric(ys)
  local n, a, b = #ys, {}, {}
  local m = n // 2
  for k = 0, m do
    local u, v = 0, 0
    for j = 0, n - 1 do u = u + ys[j + 1] * cos(2 * pi * k * j / n) v = v + ys[j + 1] * sin(2 * pi * k * j / n) end
    a[k], b[k] = 2 * u / n, 2 * v / n
  end
  if n % 2 == 0 then a[m], b[m] = a[m] / 2, 0 end
  b[0] = nil
  return a, b
end
function I.trigfun(a, b, x0, w)
  return function(x)
    local s, t = a[0] / 2, w * (x - x0)
    for k = 1, #a do s = s + a[k] * cos(k * t) + b[k] * sin(k * t) end
    return s
  end
end
function I.chebyshev(a, b, n)
  local L = {}
  for i = 1, n do L[i] = (a + b) / 2 - (b - a) / 2 * cos(pi * (2 * i - 1) / (2 * n)) end
  return L
end
function I.bilinear(q11, q21, q12, q22, u, v)
  local lo, hi = q11 + u * (q21 - q11), q12 + u * (q22 - q12)
  return lo + v * (hi - lo), lo, hi
end
return I
