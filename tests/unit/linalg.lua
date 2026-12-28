local T = ...
local L, X, Q, G, P = T.load("linalg"), T.load("matrix"), T.load("rational"), T.load("gaussian"), T.load("polynomial")
local s2, i = G.parse("sqrt(2)"), G.new(0, 1)
local function same(A, B, text) T.ok(A and X.equal(X.exact(A), X.exact(B)), text) end
local function vec(a, b, text) same({ a }, { b }, text) end
local function number(v, w, text) T.ok(X.iszero(v - w), (text or "") .. " " .. L.number(v)) end
local function rnd(seed) return function(lo, hi) seed = (seed * 1103515245 + 12345) % 2147483648 return lo + seed // 65536 % (hi - lo + 1) end end
local E3 = X.exact(X.identity(3))

-- Rechnen mit Matrizen
local A, B = { { 1, 2 }, { 3, 4 } }, { { 0, 1 }, { 1, 0 } }
same(X.add(A, B), { { 1, 3 }, { 4, 4 } }) same(X.sub(A, B), { { 1, 1 }, { 2, 4 } }) same(X.scale(2, A), { { 2, 4 }, { 6, 8 } })
same(X.pow(A, 3), { { 37, 54 }, { 81, 118 } }, "A^3") same(X.pow(A, 0), X.identity(2)) same(X.pow({ { 1, 1 }, { 1, 0 } }, 90), { { 4660046610375530309, 2880067194370816120 }, { 2880067194370816120, 1779979416004714189 } }, "Fibonacci")
same(X.inverse(A), { { -2, 1 }, { Q.new(3, 2), Q.new(-1, 2) } }, "Inverse") T.eq(X.inverse { { 1, 2 }, { 2, 4 } }, nil) same(X.mul(X.pow(A, -2), X.pow(X.exact(A), 2)), X.identity(2))
T.eq(X.trace(A), 5) T.fails(function() X.trace { { 1, 2 } } end) T.fails(function() X.add(A, { { 1 } }) end)
T.near(X.norm(A), math.sqrt(30)) T.near(X.norm({ { 1, -7 }, { 2, 3 } }, "one"), 10) T.near(X.norm({ { 1, -7 }, { 2, 3 } }, "infinity"), 8) T.near(X.norm({ { 1, -7 }, { 2, 3 } }, "max"), 7)
same(X.block({ { 1, 2, 3 }, { 4, 5, 6 }, { 7, 8, 9 } }, 2, 3, 1, 2), { { 4, 5 }, { 7, 8 } }) same(X.beside(A, B), { { 1, 2, 0, 1 }, { 3, 4, 1, 0 } }) same(X.below(A, { { 5, 6 } }), { { 1, 2 }, { 3, 4 }, { 5, 6 } })
same(X.swaprows(A, 1, 2), { { 3, 4 }, { 1, 2 } }) same(X.scalerow(A, 2, 5), { { 1, 2 }, { 15, 20 } }) same(X.addrow(A, 2, -3, 1), { { 1, 2 }, { 0, -2 } })
same(X.swapcolumns(A, 1, 2), { { 2, 1 }, { 4, 3 } }) same(X.scalecolumn(A, 2, 5), { { 1, 10 }, { 3, 20 } }) same(X.addcolumn(A, 2, -2, 1), { { 1, 0 }, { 3, -2 } }) same(A, { { 1, 2 }, { 3, 4 } }, "Vorlage bleibt")
-- hier scheitert lualinalg: Determinante einer 4x4-Matrix aus Bruechen (Hilbert: 1/6048000), Rang 2
local H = {} for r = 1, 4 do H[r] = {} for c = 1, 4 do H[r][c] = Q.new(1, r + c - 1) end end
T.eq(X.det(H), Q.new(1, 6048000)) T.eq(X.rank(X.parse("0.1,0.2,0.3;0.4,0.5,0.6;0.7,0.8,0.9")), 2, "Rang")
T.eq(X.rank { { 0.1, 0.2, 0.3 }, { 0.4, 0.5, 0.6 }, { 0.7, 0.8, 0.9 } }, 2, "Rang mit Dezimalzahlen")
-- komplexe Zahlen und Wurzeln
local Z = X.parse("1, i; -i, 2", true) number(X.det(Z), 1, "det") same(X.adjoint(Z), Z, "hermitesch") same(X.mul(Z, X.inverse(Z)), X.identity(2)) T.ok(L.exact(X.inverse(Z)), "genau")
local W = X.parse("sqrt(2), 1; 1, sqrt(2)", true) number(X.det(W), 1, "det") same(X.inverse(W), { { s2, -1 }, { -1, s2 } }) T.eq(X.parse("i"), nil)

-- Gleichungssysteme
local R = L.system { { 1, 1, 3 }, { 1, -1, 1 } } T.eq(R.kind, "unique") vec(R.x, { 2, 1 }) T.eq(#R.basis, 0)
R = L.system { { 1, 2, 3, 4 }, { 2, 4, 6, 8 } } T.eq(R.kind, "infinite") T.eq(#R.basis, 2) T.eq(R.rank, 1) for _, b in ipairs(R.basis) do number(L.dot({ 1, 2, 3 }, b), 0) end number(L.dot({ 1, 2, 3 }, R.x), 4)
T.eq(L.system({ { 1, 1, 1 }, { 1, 1, 2 } }).kind, "none") T.eq(L.system({ { 0, 0 } }).kind, "infinite") T.eq(L.system({ { 0, 1 } }).kind, "none")
R = L.system { { s2, 1, 1 }, { 1, s2, 0 } } vec(R.x, { s2, -1 }, "Wurzeln")
vec(L.leastsquares({ { 1, 0 }, { 1, 1 }, { 1, 2 } }, { 6, 0, 0 }), { 5, -3 }, "Ausgleichsgerade") T.eq(L.leastsquares({ { 1, 1 }, { 1, 1 } }, { 1, 2 }), nil)
-- Kern, Bild: Dimensionssatz, A v = 0, Zeilen- und Spaltenrang gleich
for seed = 1, 25 do
  local M = X.mul(X.random(4, 1 + seed % 3, -5, 5, rnd(seed)), X.random(1 + seed % 3, 5, -5, 5, rnd(seed + 99)))
  local K, r = L.kernel(M), X.rank(M)
  T.eq(#K + r, 5, "Dimensionssatz") T.eq(#L.image(M), r) T.eq(#L.rowspace(M), r) T.eq(X.rank(X.transpose(M)), r)
  local null = true for _, v in ipairs(K) do for _, z in ipairs(M) do null = null and X.iszero(L.dot(z, v)) end end T.ok(null, "Kern") T.ok(L.independent(K))
end

-- Eigenwerte: bekannte Beispiele
local function values(A, want, o)
  local R = L.eigen(A, o) T.eq(#R, #want, "Anzahl")
  for k, w in ipairs(want) do number(R[k].value, w[1], "Eigenwert") T.eq(R[k].m, w[2], "algebraisch") T.eq(#R[k].vectors, w[3], "geometrisch") end
  return R
end
values({ { 2, 1 }, { 1, 2 } }, { { 1, 1, 1 }, { 3, 1, 1 } }) values({ { 1, 1 }, { 0, 1 } }, { { 1, 2, 1 } }) values({ { 5, 0 }, { 0, 5 } }, { { 5, 2, 2 } }) values({ { 0, 0 }, { 0, 0 } }, { { 0, 2, 2 } })
local phi = G.parse("(1+sqrt(5))/2") R = values({ { 1, 1 }, { 1, 0 } }, { { 1 - phi, 1, 1 }, { phi, 1, 1 } }) T.ok(R[1].exact and R[2].exact, "genau")
local _, left = L.eigen { { 0, -1 }, { 1, 0 } } T.eq(left, 2, "reell: keine") values({ { 0, -1 }, { 1, 0 } }, {}) values({ { 0, -1 }, { 1, 0 } }, { { -i, 1, 1 }, { i, 1, 1 } }, { complex = true })
values({ { 1, i }, { -i, 1 } }, { { 0, 1, 1 }, { 2, 1, 1 } }) -- hermitesch: reell
values({ { 4, 1, 0 }, { 0, 4, 0 }, { 0, 0, 2 } }, { { 2, 1, 1 }, { 4, 2, 1 } })
local D, why = L.diagonalize { { 1, 1 }, { 0, 1 } } T.eq(D, nil) T.eq(why, "defective") D, why = L.diagonalize { { 0, -1 }, { 1, 0 } } T.eq(why, "complex")
-- Eigenschaften: A v = w v, Satz von Cayley-Hamilton, Summe = Spur, Produkt = Determinante
for seed = 1, 20 do
  local n = 2 + seed % 3
  local M = X.random(n, n, -4, 4, rnd(seed))
  local C, S = L.charpoly(M), nil
  for k = #C, 1, -1 do S = S and X.add(X.mul(S, M), X.scale(C[k], X.exact(X.identity(n)))) or X.scale(C[k], X.exact(X.identity(n))) end
  same(S, X.sub(M, M), "Cayley-Hamilton")
  local sum, prod, worst = G.new(0), G.new(1), 0
  for _, e in ipairs((L.eigen(M, { complex = true }))) do
    for _ = 1, e.m do sum, prod = sum + e.value, prod * e.value end
    for _, v in ipairs(e.vectors) do worst = math.max(worst, X.norm(X.sub(X.mul(M, X.transpose { v }), X.scale(e.value, X.transpose { v }))) / X.norm { v }) end
  end
  T.near(worst, 0, 1e-10, "A v = w v") T.near(X.size(sum - X.trace(M)), 0, 1e-10, "Spur") T.near(X.size(prod - X.det(M)), 0, 1e-9, "Determinante")
end
local U, V = L.diagonalize { { 2, 0, 1 }, { 0, 3, 0 }, { 1, 0, 2 } } same(X.mul(X.mul(U, V), X.inverse(U)), { { 2, 0, 1 }, { 0, 3, 0 }, { 1, 0, 2 } }, "P D P^-1")
local F = { { 0.3, 0.7, 0.1 }, { 0.2, 0.5, 0.4 }, { 0.5, 0.2, 0.5 } } U, V = L.diagonalize(F, { complex = true }) T.near(X.norm(X.sub(X.mul(F, U), X.mul(U, V))), 0, 1e-10, "Dezimalzahlen")

for _, f in ipairs { 1e-9, 1.0, 1e9 } do -- jede Groessenordnung
  local R = L.eigen { { 2 * f, f }, { f, 2 * f } }
  T.eq(#R, 2) for k, w in ipairs { 1, 3 } do T.near(X.value(R[k].value) / f, w) T.eq(#R[k].vectors, 1) end
end
local R = L.eigen { { 1e8, 1.0 }, { 1.0, 1e8 } } T.eq(#R, 2, "eng benachbart") T.near(X.value(R[1].value) - 1e8, -1, 1e-6) T.near(X.value(R[2].value) - 1e8, 1, 1e-6)
R = L.eigen { { 0.5, 0.0 }, { 0.0, 0.5 } } T.eq(#R, 1) T.eq(R[1].m, 2) T.eq(#R[1].vectors, 2)
R = L.eigen { { 2e-9, 1e-9 }, { 0.0, 3e-9 } } T.eq(#R, 2, "nicht symmetrisch, klein") T.near(X.value(R[1].value) * 1e9, 2) T.near(X.value(R[2].value) * 1e9, 3)

-- Vektoren
number(L.dot({ 1, 2, 3 }, { 4, -5, 6 }), 12) vec(L.cross({ 1, 2, 3 }, { 4, 5, 6 }), { -3, 6, -3 }) number(L.triple({ 1, 2, 3 }, { 4, 5, 6 }, { 7, 8, 10 }), -3, "Spatprodukt") vec(L.add({ 1, 2 }, { 3, 4 }), { 4, 6 }) vec(L.sub({ 1, 2 }, { 3, 4 }), { -2, -2 })
number(L.norm { 1, 1 }, s2) number(L.norm { 3, 4 }, 5) number(L.norm { 1, i }, s2, "komplex") number(L.triple({ i, 0, 0 }, { 0, 1, 0 }, { 0, 0, i }), -1, "ohne Konjugation")
number(L.cosangle({ 1, 0 }, { 1, 1 }), G.parse("sqrt(2)/2")) T.near(L.angle({ 1, 0 }, { 1, 1 }), math.pi / 4) T.near(L.angle({ 1, 2 }, { -2, -4 }), math.pi) T.near(L.angle({ 1, 1 }, { 2, 2 }), 0) T.eq(L.angle({ 0, 0 }, { 1, 1 }), nil)
T.near(L.angle({ 1, 0 }, { 1, 1e-9 }) * 1e9, 1, 1e-6, "kleiner Winkel")
vec(L.project({ 3, 4 }, { 1, 0 }), { 3, 0 }) vec(L.primitive { Q.new(-1, 2), Q.new(1, 3), 0 }, { 3, -2, 0 }) vec(L.primitive { 4, 6 }, { 2, 3 }) vec(L.primitive { 0, 0 }, { 0, 0 })
T.ok(L.independent { { 1, 0 }, { 1, 1 } }) T.ok(not L.independent { { 1, 2 }, { 2, 4 } }) T.ok(not L.independent { { 1, 0 }, { 0, 1 }, { 1, 1 } }) T.fails(function() L.dot({ 1 }, { 1, 2 }) end) T.fails(function() L.cross({ 1, 2 }, { 1, 2 }) end)
local N = L.gramschmidt({ { 1, 1, 0 }, { 2, 2, 0 }, { 1, 0, 1 }, { 0, 1, 1 } }, true) T.eq(#N, 3, "abhaengige fallen weg") same(X.mul(N, X.transpose(N)), E3, "orthonormal") T.ok(L.exact(N), "genau")

-- Terme
local names = { A = { { 1, 2 }, { 3, 4 } }, B = { { 0, 1 }, { 1, 0 } }, C = { { 1, 1 }, { 1, 1 } }, k = 2, A1 = { { 7 } } }
local function term(s, want) local v, e = L.evaluate(s, names) if type(want) == "table" and type(want[1]) == "table" then same(v or { {} }, want, s) else T.ok(v and X.iszero(v - want), s .. " " .. tostring(e)) end end
term("A*B+C", { { 3, 2 }, { 5, 4 } }) term("AB", { { 2, 1 }, { 4, 3 } }) term("2A - B^T", { { 2, 3 }, { 5, 8 } }) term("A^-1*A", { { 1, 0 }, { 0, 1 } }) term("A^{-1}A", { { 1, 0 }, { 0, 1 } }) term("(A+B)^2", { { 13, 15 }, { 20, 28 } })
term("det(A)", -2) term("tr(A)*rank(C)", 5) term("inv(B)", { { 0, 1 }, { 1, 0 } }) term("-A'/2", { { Q.new(-1, 2), Q.new(-3, 2) }, { -1, -2 } }) term("k*A1", { { 14 } }) term("1/2+0.25", Q.new(3, 4)) term("-2^2", -4) term("A - B - C", { { 0, 0 }, { 1, 3 } })
for _, s in ipairs { "A+1", "A*", "(A", "Z", "1/0", "C^-1", "A*A1", "det(k)", "A)", "", "A^x" } do local v, e = L.evaluate(s, names) T.ok(v == nil and type(e) == "string", "Fehler: " .. s) end

-- Formeln
T.eq(L.number(Q.new(-1, 2)), "-\\frac{1}{2}") T.eq(L.vectortex { 1, 2 }, "\\left(\\begin{array}{@{\\,}r@{\\,}}1\\\\2\\end{array}\\right)")
local S = L.gausstex({ { 0, 2, 1 }, { 3, 1, 2 } }, { columns = 2, reduced = true }) T.eq(#S, 5) T.ok(S[1]:find("rr|r", 1, true) and S[2]:find("\\mathrm{I}\\leftrightarrow\\mathrm{II}", 1, true), "Rechenweg")
