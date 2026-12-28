local T = ...
local N, X, L = T.load("modular"), T.load("matrix"), T.load("linalg")
local a, b = N.new(5, 7), N.new(4, 7)
T.eq(a + b, 2) T.eq(a - b, 1) T.eq(a * b, 6) T.eq(a / b, 3) T.eq(-a, 2) T.eq(a ^ -1, 3) T.eq(a ^ 6, 1) T.eq(a + 10, 1) T.eq(3 * a, 1) T.eq(N.new(-1, 7), 6)
T.eq(N.inverse(N.new(4, 6)), nil) T.fails(function() return N.new(1, 6) / N.new(3, 6) end) T.fails(function() return a + N.new(1, 5) end) T.eq(N.new(2 ^ 30 | 0, 2147483647) * N.new(2, 2147483647), 1)
for m = 2, 40 do
  local U = N.units(m)
  T.eq(#U, N.phi(m), "phi " .. m)
  for _, u in ipairs(U) do T.eq((u * N.inverse(u)).v, 1 % m) end
  local best = nil
  for _, u in ipairs(U) do local k, w = 1, u while w.v ~= 1 % m do k, w = k + 1, w * u end T.eq(N.order(u), k, "Ordnung") if k == #U then best = best or u.v end end
  local r = N.primitiveroot(m) T.eq(r and r.v, best, "Primitivwurzel " .. m)
end
local x, m = N.congruences { { 2, 3 }, { 3, 5 }, { 2, 7 } } T.eq(x, 23) T.eq(m, 105) T.eq(N.congruences { { 1, 2 }, { 0, 4 } }, nil) x, m = N.congruences { { 1, 4 }, { 3, 6 } } T.eq(x, 9) T.eq(m, 12)
local A = N.matrix({ { 1, 2 }, { 3, 4 } }, 7)
T.eq(X.det(A), 5) local I = X.mul(A, X.inverse(A)) T.eq(I[1][1], 1) T.eq(I[1][2], 0) T.eq(I[2][2], 1) T.eq(X.rank(N.matrix({ { 1, 2 }, { 3, 6 } }, 7)), 1) T.eq(X.rank(N.matrix({ { 1, 2 }, { 3, 4 } }, 2)), 1)
