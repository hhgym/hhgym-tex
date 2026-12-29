-- Markow-Ketten und Gitterverfahren
local T = ...
local Mk, Q, W = T.load("markov"), T.load("rational"), T.load("pde")
local q = Q.new
local C = Mk.new { { q(9, 10), q(1, 10) }, { q(1, 2), q(1, 2) } }
local s = C:stationary()[1] T.eq(s[1], q(5, 6)) T.eq(s[2], q(1, 6)) local l = C:limit { q(0), q(1) } T.eq(l[1], q(5, 6))
T.eq(C:power(2)[1][1], q(86, 100)) T.eq(C:after({ q(1), q(0) }, 2)[2], q(14, 100))
-- Ruin des Spielers: Start 1 von 3, faire Muenze
local h, o, z = q(1, 2), q(1), q(0)
local R = Mk.new { { o, z, z, z }, { h, z, h, z }, { z, h, z, h }, { z, z, z, o } }
local hit = R:hit { [4] = true } T.eq(hit[2], q(1, 3)) T.eq(hit[3], q(2, 3)) T.eq(R:steps({ [1] = true, [4] = true })[2], q(2))
T.fails(function() return Mk.new { { h, z }, { z, o } } end, "Zeilensumme")
T.eq(Mk.new({ { z, o }, { o, z } }):limit { o, z }, nil, "Periode 2")
-- Waermeleitung: sin(pi x) klingt mit exp(-pi^2 t) ab
local n, r, u = 40, 0.4, {} for i = 0, n do u[i + 1] = math.sin(math.pi * i / n) end
for _, m in ipairs { "explicit", "implicit", "crank nicolson" } do
  local U = W.heat(u, r, 400, { method = m, left = 0, right = 0 })
  T.near(U[400][n // 2 + 1], math.exp(-math.pi ^ 2 * r * 400 / n ^ 2), 2e-3, m)
end
local x = W.tridiagonal({ 0, 1, 1 }, { 2, 2, 2 }, { 1, 1, 0 }, { 4, 8, 8 }) T.near(x[1], 1) T.near(x[2], 2) T.near(x[3], 3)
-- x y ist harmonisch und auf dem Gitter genau
for _, m in ipairs { "jacobi", "gauss seidel", "sor" } do
  local P = W.plate { nx = 8, ny = 8, left = function() return 0 end, bottom = function() return 0 end, right = function(t) return t end, top = function(t) return t end,
    method = m, omega = 1.5, tolerance = 1e-12, steps = 5000 }
  local u4 = P.u or P T.near(u4[4][2], u4[2][4], 1e-9, m .. " Symmetrie") T.near(u4[4][4] * 2, u4[4][8] , 1e-8, m)
end
local v = W.fem({ 0, 0.2, 0.5, 1 }, function() return 2 end, 0, 0) T.near(v[2], 0.16) T.near(v[3], 0.25)
