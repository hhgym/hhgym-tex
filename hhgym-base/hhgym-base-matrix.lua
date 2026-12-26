-- hhgym-base-matrix.lua -- Matrizen: Umformungen mit exakten Bruechen, Zerlegungen, Iterationen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local X = require('hhgym-base-matrix')
--   A, k = X.parse("2,1|5; 1,3|10")   Matrix aus Bruechen (hhgym-base-rational); k: Zahl der Spalten vor
--                                     dem Strich, nil ohne Strich; bei Fehlern nil und eine Meldung
--   X.floats(A)                       dieselbe Matrix aus Lua-Zahlen
--   X.copy, X.identity(n), X.mul(A, B), X.transpose(A), X.minor(A, i, j), X.det(A)   (Brueche oder Zahlen)
--   S = X.eliminate(A, {pivot=, reduced=, columns=})  Gauss-Verfahren; Schritte {op="swap"|"add"|"scale",
--                                     i=, j=, f=, M=Matrix danach}: Zeile i plus f mal Zeile j, Zeile i mal f;
--                                     S.last, S.swaps, S.rank, S.pivots (Spalten)
--   L, U, P, S = X.lu(A, pivot)       P A = L U; P: Reihenfolge der Zeilen; nil, wenn ein Tausch noetig waere
--   X.cholesky(A)                     L mit A = L L^T oder nil (nicht positiv definit)
--   Q, R, H = X.qr(A, "rotations"|"reflections")   H: einzelne Schritte {matrix, winkel oder vektor}
--   X.qriteration(A, n)               A_0, A_1, .. mit A_(k+1) = R_k Q_k
--   X.power(A, x, n)                  Potenzmethode: {x=, y=Ax, lambda=}, ..
--   X.iterate(A, b, x, {method=, steps=, omega=})  Naeherungen; method: jacobi, gauss seidel, sor,
--                                     gradient, cg; Eintraege {x=, r=Rest, a=Schrittweite, path=Zwischenpunkte}
--   X.solve(A, b)                     Loesung in Lua-Zahlen oder nil
--   X.condition(A)                    Konditionszahl (Spektralnorm) einer 2x2- oder groesseren Matrix
--   X.permutations(n)                 { {perm, vorzeichen}, .. } in lexikographischer Reihenfolge
local X = {}
local K = require("hhgym-base")
local Q = require("hhgym-base-rational")
local abs, sqrt, max = math.abs, math.sqrt, math.max
local function zero(v) if type(v) == "number" then return abs(v) < 1e-13 end return v.x and abs(v.x) < 1e-13 or Q.iszero(v) end
X.iszero = zero

function X.parse(s)
  local A, k = {}, nil
  s = K.stripbraces(K.trim(tostring(s)))
  for _, z in ipairs(K.splittop(s, ";")) do
    if K.trim(z) ~= "" then
      local r = {}
      local halves = K.splittop(K.stripbraces(K.trim(z)), "|")
      for h, part in ipairs(halves) do
        if h == 2 then
          if k and k ~= #r then return nil, "der Strich steht nicht in jeder Zeile an derselben Stelle" end
          k = #r
        end
        for _, c in ipairs(K.splittop(part)) do
          local v = Q.parse(K.trim(c))
          if not v then return nil, "'" .. K.trim(c) .. "' ist keine Zahl" end
          r[#r + 1] = v
        end
      end
      A[#A + 1] = r
      if #r ~= #A[1] then return nil, "die Zeilen der Matrix sind verschieden lang" end
    end
  end
  if #A == 0 then return nil, "die Matrix ist leer" end
  return A, k
end
function X.floats(A) local B = {} for i, r in ipairs(A) do B[i] = {} for j, v in ipairs(r) do B[i][j] = Q.value(v) end end return B end
function X.copy(A) local B = {} for i, r in ipairs(A) do B[i] = {} for j, v in ipairs(r) do B[i][j] = v end end return B end
function X.identity(n) local B = {} for i = 1, n do B[i] = {} for j = 1, n do B[i][j] = i == j and 1 or 0 end end return B end
function X.mul(A, B)
  local C = {}
  for i = 1, #A do
    C[i] = {}
    for j = 1, #B[1] do
      local s = A[i][1] * B[1][j]
      for k = 2, #B do s = s + A[i][k] * B[k][j] end
      C[i][j] = s
    end
  end
  return C
end
function X.transpose(A) local B = {} for j = 1, #A[1] do B[j] = {} for i = 1, #A do B[j][i] = A[i][j] end end return B end
function X.minor(A, i, j)
  local B = {}
  for a, r in ipairs(A) do
    if a ~= i then local z = {} for b, v in ipairs(r) do if b ~= j then z[#z + 1] = v end end B[#B + 1] = z end
  end
  return B
end
local function size(v) return abs(Q.value(v)) end
function X.eliminate(A, o)
  o = o or {}
  local M, S = X.copy(A), { swaps = 0, pivots = {} }
  local m, n = #M, o.columns or #M[1]
  local function note(op, i, j, f) S[#S + 1] = { op = op, i = i, j = j, f = f, M = X.copy(M) } end
  local function add(i, j, f) for c = 1, #M[1] do M[i][c] = M[i][c] + f * M[j][c] end note("add", i, j, f) end
  local r = 1
  for c = 1, n do
    if r > m then break end
    local p = r
    if o.pivot == "partial" then for i = r + 1, m do if size(M[i][c]) > size(M[p][c]) + 1e-14 then p = i end end
    else while p <= m and zero(M[p][c]) do p = p + 1 end end
    if p <= m and not zero(M[p][c]) then
      if p ~= r then
        if o.pivot == "never" then return nil end
        M[p], M[r] = M[r], M[p]
        S.swaps = S.swaps + 1
        note("swap", r, p)
      end
      for i = r + 1, m do
        if not zero(M[i][c]) then add(i, r, -(M[i][c] / M[r][c])) end
      end
      S.pivots[r] = c
      r = r + 1
    end
  end
  S.rank = r - 1
  if o.reduced then
    for k = S.rank, 1, -1 do
      local c = S.pivots[k]
      if not zero(M[k][c] - 1) then
        local f = 1 / M[k][c]
        for j = 1, #M[1] do M[k][j] = M[k][j] * f end
        note("scale", k, nil, f)
      end
      for i = k - 1, 1, -1 do if not zero(M[i][c]) then add(i, k, -M[i][c]) end end
    end
  end
  S.last = M
  return S
end
function X.det(A)
  local S = X.eliminate(A)
  local d = S.swaps % 2 == 0 and 1 or -1
  for i = 1, #A do d = S.last[i][i] * d end
  return d
end
function X.lu(A, pivot)
  local S = X.eliminate(A, { pivot = pivot or "never" })
  if not S then return nil end
  local n = #A
  local L, P = X.identity(n), {}
  for i = 1, n do P[i] = i end
  for _, s in ipairs(S) do
    if s.op == "swap" then
      P[s.i], P[s.j] = P[s.j], P[s.i]
      for c = 1, s.i - 1 do L[s.i][c], L[s.j][c] = L[s.j][c], L[s.i][c] end
    else L[s.i][s.j] = -s.f end
  end
  return L, S.last, P, S
end
function X.cholesky(A)
  A = X.floats(A)
  local n, L = #A, {}
  for i = 1, n do
    L[i] = {}
    for j = 1, n do L[i][j] = 0 end
    for j = 1, i do
      local s = A[i][j]
      for k = 1, j - 1 do s = s - L[i][k] * L[j][k] end
      if i == j then if s <= 1e-14 then return nil end L[i][i] = sqrt(s) else L[i][j] = s / L[j][j] end
    end
  end
  return L
end
function X.qr(A, kind)
  local R, n = X.floats(A), #A
  local m = #R[1]
  local G, H = X.identity(n), {}
  local function apply(P, more) R, G = X.mul(P, R), X.mul(P, G) H[#H + 1] = { matrix = P, angle = more.angle, vector = more.vector, i = more.i, j = more.j, R = R } end
  for c = 1, math.min(m, n - 1) do
    if kind == "reflections" then
      local s = 0
      for i = c, n do s = s + R[i][c] ^ 2 end
      s = sqrt(s)
      local rest = 0
      for i = c + 1, n do rest = rest + abs(R[i][c]) end
      if rest > 1e-14 then
        local v, l = {}, 0
        for i = 1, n do v[i] = i < c and 0 or R[i][c] end
        v[c] = v[c] + (R[c][c] >= 0 and s or -s)
        for i = 1, n do l = l + v[i] ^ 2 end
        local P = X.identity(n)
        for i = 1, n do for j = 1, n do P[i][j] = P[i][j] - 2 * v[i] * v[j] / l end end
        apply(P, { vector = v })
      end
    else
      for i = c + 1, n do
        if abs(R[i][c]) > 1e-14 then
          local a, b = R[c][c], R[i][c]
          local l = sqrt(a * a + b * b)
          local P = X.identity(n)
          P[c][c], P[c][i], P[i][c], P[i][i] = a / l, b / l, -b / l, a / l
          apply(P, { angle = -math.atan(b, a), i = c, j = i })
        end
      end
    end
  end
  for i = 1, n do for j = 1, m do if abs(R[i][j]) < 1e-14 then R[i][j] = 0 end end end
  return X.transpose(G), R, H
end
function X.qriteration(A, n)
  local L = { X.floats(A) }
  for k = 1, n do
    local q, r = X.qr(L[k], "rotations")
    L[k + 1] = X.mul(r, q)
  end
  return L
end
local function apply(A, x)
  local y = {}
  for i, r in ipairs(A) do y[i] = 0 for j, v in ipairs(r) do y[i] = y[i] + v * x[j] end end
  return y
end
local function dot(a, b) local s = 0 for i = 1, #a do s = s + a[i] * b[i] end return s end
X.apply, X.dot = apply, dot
function X.power(A, x, n)
  A = X.floats(A)
  local L = {}
  local l = sqrt(dot(x, x))
  local u = {}
  for i = 1, #x do u[i] = x[i] / l end
  for k = 0, n do
    local y = apply(A, u)
    L[k + 1] = { x = u, y = y, lambda = dot(u, y) }
    l = sqrt(dot(y, y))
    if l < 1e-300 then break end
    local v = {}
    for i = 1, #y do v[i] = y[i] / l end
    u = v
  end
  return L
end
function X.iterate(A, b, x, o)
  A = X.floats(A)
  local n, L, w = #b, {}, o.method
  local function rest(z) local y = apply(A, z) for i = 1, n do y[i] = b[i] - y[i] end return y end
  local function norm(v) return sqrt(dot(v, v)) end
  local r = rest(x)
  L[1] = { x = x, r = r, size = norm(r) }
  local p, om = r, w == "sor" and (o.omega or 1.2) or 1
  for k = 1, o.steps do
    local y, e = {}, {}
    for i = 1, n do y[i] = x[i] end
    if w == "jacobi" or w == "gauss seidel" or w == "sor" then
      e.path = {}
      for i = 1, n do
        if A[i][i] == 0 then return L, "zero" end
        local s = b[i]
        for j = 1, n do if j ~= i then s = s - A[i][j] * (w == "jacobi" and x or y)[j] end end
        y[i] = (1 - om) * x[i] + om * s / A[i][i]
        local z = {}
        for j = 1, n do z[j] = y[j] end
        e.path[i] = z
      end
    else
      if e.done or dot(r, r) < 1e-26 then break end
      local d = w == "cg" and p or r
      local q = apply(A, d)
      e.a = dot(r, r) / dot(d, q)
      if w == "cg" then e.a = dot(r, r) / dot(d, q) end
      e.d = d
      for i = 1, n do y[i] = x[i] + e.a * d[i] end
    end
    local new = rest(y)
    if w == "cg" then
      local beta = dot(new, new) / dot(r, r)
      local z = {}
      for i = 1, n do z[i] = new[i] + beta * p[i] end
      p, e.b = z, beta
    end
    x, r = y, new
    e.x, e.r, e.size = y, new, norm(new)
    if e.size ~= e.size or e.size > 1e12 then return L, "diverges" end
    L[#L + 1] = e
  end
  return L
end
function X.solve(A, b)
  local M = X.floats(A)
  for i = 1, #M do M[i][#M + 1] = b[i] end
  local n = #M
  local S = X.eliminate(M, { pivot = "partial", reduced = true, columns = n })
  if S.rank < n then return nil end
  local x = {}
  for i = 1, n do x[i] = S.last[i][n + 1] end
  return x
end
-- groesster und kleinster Eigenwert von A^T A mit dem QR-Verfahren
function X.condition(A)
  A = X.floats(A)
  local L = X.qriteration(X.mul(X.transpose(A), A), 200)
  local E, lo, hi = L[#L], math.huge, 0
  for i = 1, #E do lo, hi = math.min(lo, abs(E[i][i])), max(hi, abs(E[i][i])) end
  return sqrt(hi / lo)
end
function X.permutations(n)
  local L, p, used = {}, {}, {}
  local function go(k, s)
    if k > n then
      local q = {}
      for i = 1, n do q[i] = p[i] end
      L[#L + 1] = { q, s }
      return
    end
    local c = 0                                              -- Zahl der Fehlstaende durch die Wahl
    for v = 1, n do
      if not used[v] then
        used[v], p[k] = true, v
        go(k + 1, c % 2 == 0 and s or -s)
        used[v] = nil
        c = c + 1
      end
    end
  end
  go(1, 1)
  return L
end
return X
