local T = ...
local X, Q = T.load("matrix"), T.load("rational")
local function v(q) return type(q) == "number" and q or Q.value(q) end
local function str(A) local r = {} for i, z in ipairs(A) do local t = {} for j, q in ipairs(z) do t[j] = type(q) == "number" and q or q.d == 1 and q.n or q.n .. "/" .. q.d end r[i] = table.concat(t, " ") end return table.concat(r, " | ") end
local function same(A, B, tol, text) T.eq(#A, #B) for i = 1, #A do for j = 1, #A[1] do T.near(v(A[i][j]), v(B[i][j]), tol or 1e-10, text) end end end
local A, k = X.parse("2,1|5; 1,3|10")
T.eq(k, 2) T.eq(str(A), "2 1 5 | 1 3 10")
T.eq(X.parse("1,2;3"), nil, "ungleiche Zeilen")
local S = X.eliminate(A, { reduced = true, columns = 2 })
T.eq(str(S.last), "1 0 1 | 0 1 3") T.eq(S.rank, 2)
T.eq(X.det(X.parse("1,2;3,4")), Q.new(-2)) T.eq(str { { X.det(X.parse("0,1,2;1,0,3;4,-3,8")) } }, "-2")
T.ok(Q.iszero(X.det(X.parse("0.1,0.2,0.3;0.4,0.5,0.6;0.7,0.8,0.9"))), "Rang 2 mit Dezimalzahlen")
T.eq(X.eliminate(X.parse("0.1,0.2,0.3;0.4,0.5,0.6;0.7,0.8,0.9")).rank, 2)
local H = {} for i = 1, 4 do H[i] = {} for j = 1, 4 do H[i][j] = Q.new(1, i + j - 1) end end
T.eq(str { { X.det(H) } }, "1/6048000", "Hilbertmatrix")
local B, C = X.parse("1,2;3,4;5,6"), X.parse("1,0,2;0,1,-1")
T.eq(str(X.mul(B, C)), "1 2 0 | 3 4 2 | 5 6 4") T.eq(str(X.transpose(B)), "1 3 5 | 2 4 6")
T.eq(str(X.minor(X.parse("1,2,3;4,5,6;7,8,9"), 2, 1)), "2 3 | 8 9")
local M = X.parse("0,2,1;1,1,0;2,1,3")
local L, U, P = X.lu(M, "partial")
local PM = {} for i, p in ipairs(P) do PM[i] = M[p] end
same(X.mul(L, U), PM, nil, "PA = LU")
T.eq((X.lu(M)), nil, "Tausch noetig")
local spd = X.floats(X.parse("4,2,2;2,5,3;2,3,6"))
local K = X.cholesky(spd) same(X.mul(K, X.transpose(K)), spd, nil, "Cholesky")
T.eq((X.cholesky(X.floats(X.parse("1,2;2,1")))), nil)
for _, kind in ipairs { "rotations", "reflections" } do
  local O, R = X.qr(spd, kind)
  same(X.mul(O, R), spd, nil, "QR") same(X.mul(X.transpose(O), O), X.identity(3), nil, "Q orthogonal")
end
local sym = X.floats(X.parse("2,1;1,2"))
local it = X.qriteration(sym, 40)
T.near(it[40][1][1], 3, 1e-9, "Eigenwert") T.near(it[40][2][2], 1, 1e-9)
local pw = X.power(sym, { 1, 0 }, 40) T.near(pw[#pw].lambda, 3, 1e-9)
local x = X.solve(spd, { 8, 10, 11 }) T.near(x[1], 1) T.near(x[2], 1) T.near(x[3], 1)
T.eq(X.solve({ { 1, 2 }, { 2, 4 } }, { 1, 2 }), nil)
for _, m in ipairs { "jacobi", "gauss seidel", "sor", "gradient", "cg" } do
  local r = X.iterate(m == "jacobi" and { { 6, 2, 2 }, { 2, 6, 3 }, { 2, 3, 6 } } or spd, m == "jacobi" and { 10, 11, 11 } or { 8, 10, 11 }, { 0, 0, 0 }, { method = m, steps = 200, omega = 1.1 })
  for i = 1, 3 do T.near(r[#r].x[i], 1, 1e-6, m) end
end
T.near(X.condition(sym), 3, 1e-8)
local per = X.permutations(4) local s = 0 for _, p in ipairs(per) do s = s + (p.sign or p[2]) end T.eq(#per, 24) T.near(s, 0)
