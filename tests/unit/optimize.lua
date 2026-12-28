local T = ...
local O, Q = T.load("optimize"), T.load("rational")
local function q(L) local r = {} for i, v in ipairs(L) do r[i] = Q.new(v) end return r end
local function v(a) return type(a) == "number" and a or Q.value(a) end
local c = O.fit(q { 0, 1, 2, 3 }, q { 1, 3, 5, 7 }, 1) T.near(v(c[1]), 1) T.near(v(c[2]), 2)
c = O.fit(q { 0, 1, 2 }, q { 0, 0, 3 }, 1) T.near(v(c[1]), -0.5) T.near(v(c[2]), 1.5)
c = O.fit(q { -1, 0, 1, 2 }, q { 1, 0, 1, 4 }, 2) T.near(v(c[3]), 1)
local g = O.golden(function(x) return (x - 1) ^ 2 end, 0, 3, 40) T.near((g[#g].a + g[#g].b) / 2, 1, 1e-6)
g = O.golden(function(x) return -(x - 1) ^ 2 end, 0, 3, 40, true) T.near((g[#g].a + g[#g].b) / 2, 1, 1e-6)
local P = { f = function(x, y) return (x - 1) ^ 2 + 2 * (y + 2) ^ 2 end, fx = function(x) return 2 * (x - 1) end, fy = function(_, y) return 4 * (y + 2) end,
  fxx = function() return 2 end, fxy = function() return 0 end, fyy = function() return 4 end }
for _, m in ipairs { "gradient", "momentum", "newton" } do local D = O.descent(P, m, { 4, 4 }, { rate = 0.1, momentum = 0.5, steps = 200 }) local e = D[#D] T.near(e[1], 1, 1e-5, m) T.near(e[2], -2, 1e-5, m) end
local N = O.neldermead(P.f, { 4, 4 }, { size = 1, steps = 200 }) T.near(N[#N][1][1], 1, 1e-3) T.near(N[#N][1][2], -2, 1e-3)
-- max 3x + 5y; x <= 4, 2y <= 12, 3x + 2y <= 18: Wert 36 bei (2, 6)
local S, st = O.simplex(q { 3, 5 }, { q { 1, 0 }, q { 0, 2 }, q { 3, 2 } }, q { 4, 12, 18 })
T.eq(st, "optimal")
local M, found = S[#S].M, false for _, r in ipairs(M) do for _, e in ipairs(r) do if math.abs(math.abs(v(e)) - 36) < 1e-12 then found = true end end end T.ok(found, "Optimalwert 36")
T.eq(select(2, O.simplex(q { 1, 1 }, { q { 1, -1 } }, q { 1 })), "unbounded")
local function f(x, p) return p[1] * math.exp(p[2] * x) end
local xs, ys = {}, {} for i = 0, 5 do xs[i + 1] = i ys[i + 1] = 2 * math.exp(-0.5 * i) end
local G = O.gaussnewton(f, xs, ys, { 1.5, -0.4 }, 15) T.near(G[#G].p[1], 2, 1e-6) T.near(G[#G].p[2], -0.5, 1e-6)
