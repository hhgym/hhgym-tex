-- hhgym-base-optimize.lua -- Ausgleichsrechnung, Extremstellen, lineare Optimierung Schritt fuer Schritt
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local O = require('hhgym-base-optimize')
--   O.normal(xs, ys, g)            Normalgleichungen fuer ein Polynom vom Grad g (Brueche): Matrix mit rechter Seite
--   O.fit(xs, ys, g)               dazu die Koeffizienten {c0, c1, ..} oder nil
--   O.gaussnewton(f, xs, ys, p, n) f(x, p); Schritte {p=, S=Quadratsumme}
--   O.golden(f, a, b, n, top)      goldener Schnitt; Schritte {a=, b=, x1=, x2=, f1=, f2=}; top: Maximum
--   O.descent(P, method, x, o)     P: f, fx, fy, fxx, fxy, fyy; method gradient, momentum, newton
--                                  o: rate, momentum, steps; Punkte {x, y, wert}
--   O.neldermead(f, x, o)          o: size, steps; Dreiecke {{x, y, wert}, ..} mit kind=
--   O.anneal(f, x, o)              o: steps, seed, temperature, cooling, size; Punkte {x, y, wert, T=, best=}
--   O.simplex(c, A, b)             max c x mit A x <= b, x >= 0 (Brueche, b >= 0); Tableaus {M=, basis=, row=, col=}
--                                  und "optimal" oder "unbounded"
--   O.region(H, X, Y)              Vieleck aller Punkte in [0,X] x [0,Y] mit a x + b y <= c fuer {a, b, c} aus H
local O = {}
local Q = require("hhgym-base-rational")
local X = require("hhgym-base-matrix")
local N = require("hhgym-base-num")
local abs, max, sqrt = math.abs, math.max, math.sqrt
local finite = N.finite

function O.normal(xs, ys, g)
  local A = {}
  for i = 0, g do
    A[i + 1] = {}
    for j = 0, g + 1 do
      local s = Q.new(0)
      for k, x in ipairs(xs) do
        local t = j <= g and Q.new(1) or ys[k]
        for _ = 1, j <= g and i + j or i do t = t * x end
        s = s + t
      end
      A[i + 1][j + 1] = s
    end
  end
  return A
end
function O.fit(xs, ys, g)
  local A = O.normal(xs, ys, g)
  local S = X.eliminate(A, { pivot = "partial", reduced = true, columns = g + 1 })
  if S.rank and S.rank < g + 1 then return nil, A end
  local c = {}
  for i = 1, g + 1 do c[i] = S.last[i][g + 2] end
  return c, A
end
function O.gaussnewton(f, xs, ys, p, n)
  local function sum(q) local s = 0 for i, x in ipairs(xs) do s = s + (ys[i] - f(x, q)) ^ 2 end return s end
  local L = { { p = p, S = sum(p) } }
  for k = 1, n do
    local m, A, b = #p, {}, {}
    local J = {}
    for i, x in ipairs(xs) do
      J[i] = {}
      for j = 1, m do
        local h = 1e-6 * max(1, abs(p[j]))
        local u, v = { table.unpack(p) }, { table.unpack(p) }
        u[j], v[j] = p[j] + h, p[j] - h
        J[i][j] = (f(x, u) - f(x, v)) / (2 * h)
      end
    end
    for i = 1, m do
      A[i], b[i] = {}, 0
      for j = 1, m do A[i][j] = 0 for l = 1, #xs do A[i][j] = A[i][j] + J[l][i] * J[l][j] end end
      for l, x in ipairs(xs) do b[i] = b[i] + J[l][i] * (ys[l] - f(x, p)) end
    end
    local d = X.solve(A, b)
    if not d then return L, "singular" end
    local t, q, s = 1, nil, nil
    for _ = 1, 20 do                                         -- halbieren, solange es schlechter wird
      q = {}
      for j = 1, m do q[j] = p[j] + t * d[j] end
      s = sum(q)
      if finite(s) and s <= L[k].S * (1 + 1e-12) then break end
      t = t / 2
    end
    if not finite(s) then return L, "diverged" end
    p = q
    L[k + 1] = { p = p, S = s }
  end
  return L
end

function O.golden(f, a, b, n, top)
  local g = (sqrt(5) - 1) / 2
  local s = top and -1 or 1
  local x1, x2 = b - g * (b - a), a + g * (b - a)
  local f1, f2 = f(x1), f(x2)
  local L = {}
  for k = 1, n + 1 do
    L[k] = { a = a, b = b, x1 = x1, x2 = x2, f1 = f1, f2 = f2 }
    if s * f1 < s * f2 then b, x2, f2 = x2, x1, f1 x1 = b - g * (b - a) f1 = f(x1)
    else a, x1, f1 = x1, x2, f2 x2 = a + g * (b - a) f2 = f(x2) end
  end
  return L
end
function O.descent(P, method, x, o)
  local a, b = x[1], x[2]
  local L, u, v = { { a, b, P.f(a, b) } }, 0, 0
  for k = 1, o.steps do
    local p, q = P.fx(a, b), P.fy(a, b)
    if method == "newton" then
      local r, s, t = P.fxx(a, b), P.fxy(a, b), P.fyy(a, b)
      local d = r * t - s * s
      if abs(d) < 1e-14 then return L, "singular" end
      a, b = a - (t * p - s * q) / d, b - (r * q - s * p) / d
    else
      local m = method == "momentum" and o.momentum or 0
      u, v = m * u - o.rate * p, m * v - o.rate * q
      a, b = a + u, b + v
    end
    if not finite(a) or not finite(b) or abs(a) > 1e8 or abs(b) > 1e8 then return L, "diverged" end
    L[k + 1] = { a, b, P.f(a, b) }
  end
  return L
end
function O.neldermead(f, x, o)
  local h = o.size
  local function pt(a, b) local v = f(a, b) return { a, b, finite(v) and v or 1e300 } end
  local S = { pt(x[1], x[2]), pt(x[1] + h, x[2]), pt(x[1], x[2] + h) }
  local L = { { S[1], S[2], S[3], kind = "start" } }
  for k = 1, o.steps do
    table.sort(S, function(p, q) return p[3] < q[3] end)
    local mx, my, w = (S[1][1] + S[2][1]) / 2, (S[1][2] + S[2][2]) / 2, S[3]
    local function at(t) return pt(mx + t * (w[1] - mx), my + t * (w[2] - my)) end
    local r, kind = at(-1), "reflect"
    if r[3] < S[1][3] then
      local e = at(-2)
      if e[3] < r[3] then r, kind = e, "expand" end
    elseif r[3] >= S[2][3] then
      r, kind = at(r[3] < w[3] and -0.5 or 0.5), "contract"
      if r[3] >= w[3] then
        kind = "shrink"
        S[2] = pt((S[1][1] + S[2][1]) / 2, (S[1][2] + S[2][2]) / 2)
        r = pt((S[1][1] + w[1]) / 2, (S[1][2] + w[2]) / 2)
      end
    end
    S[3] = r
    L[k + 1] = { S[1], S[2], S[3], kind = kind }
  end
  return L
end
function O.anneal(f, x, o)
  local r = N.rng(o.seed or 1)
  local a, b, v = x[1], x[2], f(x[1], x[2])
  local best, T = { a, b, v }, o.temperature
  local L = { { a, b, v, T = T, best = best } }
  for k = 1, o.steps do
    local s = o.size * sqrt(max(0.05, T / o.temperature))
    local p, q = a + s * (2 * r.uniform() - 1), b + s * (2 * r.uniform() - 1)
    local w = f(p, q)
    local z = r.uniform()
    if finite(w) and (w <= v or z < math.exp(-(w - v) / T)) then a, b, v = p, q, w end
    if v < best[3] then best = { a, b, v } end
    T = T * o.cooling
    L[k + 1] = { a, b, v, T = T, best = best }
  end
  return L
end

function O.simplex(c, A, b)
  local n, m = #c, #A
  local M, basis = {}, {}
  for i = 1, m do
    M[i] = {}
    for j = 1, n do M[i][j] = A[i][j] end
    for j = 1, m do M[i][n + j] = Q.new(i == j and 1 or 0) end
    M[i][n + m + 1] = b[i]
    basis[i] = n + i
  end
  M[m + 1] = {}
  for j = 1, n + m + 1 do M[m + 1][j] = j <= n and -Q.lift(c[j]) or Q.new(0) end
  local L = {}
  for k = 1, 40 do
    local col, row
    for j = 1, n + m do                                      -- groesster Nutzen; nach 20 Schritten Regel von Bland
      local v = Q.value(M[m + 1][j])
      if v < -1e-12 and (not col or k <= 20 and v < Q.value(M[m + 1][col]) - 1e-12) then col = j end
    end
    local e = { M = X.copy(M), basis = { table.unpack(basis) }, col = col }
    L[k] = e
    if not col then return L, "optimal" end
    local best
    for i = 1, m do
      if Q.value(M[i][col]) > 1e-12 then
        local q = Q.value(M[i][n + m + 1]) / Q.value(M[i][col])
        if not best or q < best - 1e-12 or q < best + 1e-12 and basis[i] < basis[row] then best, row = q, i end
      end
    end
    if not row then return L, "unbounded" end
    e.row = row
    local p = M[row][col]
    for j = 1, n + m + 1 do M[row][j] = M[row][j] / p end
    for i = 1, m + 1 do
      local f = M[i][col]
      if i ~= row and not X.iszero(f) then for j = 1, n + m + 1 do M[i][j] = M[i][j] - f * M[row][j] end end
    end
    basis[row] = col
  end
  return L, "optimal"
end
function O.region(H, x, y)
  local P = { { 0, 0 }, { x, 0 }, { x, y }, { 0, y } }
  for _, h in ipairs(H) do
    local R = {}
    for i, p in ipairs(P) do
      local q = P[i % #P + 1]
      local u, v = h[1] * p[1] + h[2] * p[2] - h[3], h[1] * q[1] + h[2] * q[2] - h[3]
      if u <= 1e-9 then R[#R + 1] = p end
      if u < -1e-9 and v > 1e-9 or u > 1e-9 and v < -1e-9 then local t = u / (u - v) R[#R + 1] = { p[1] + t * (q[1] - p[1]), p[2] + t * (q[2] - p[2]) } end
    end
    P = R
    if #P == 0 then break end
  end
  return P
end
return O
