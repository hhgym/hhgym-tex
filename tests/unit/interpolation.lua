local T = ...
local I, Q = T.load("interpolation"), T.load("rational")
local function q(L) local r = {} for i, v in ipairs(L) do r[i] = Q.new(v) end return r end
local function v(a) return type(a) == "number" and a or Q.value(a) end
local xs, ys = q { 0, 1, 2, 4 }, q { 1, 2, 9, 65 }                     -- x^3 + 1
local c = I.expand(xs, ys) for k, w in ipairs { 1, 0, 0, 1 } do T.near(v(c[k - 1]), w, "x^3+1") end
local D = I.divided(xs, ys) T.near(v(D[4][3]), 1) T.near(v(D[2][1]), 1)
local W = I.neville(xs, ys, Q.new(3)) T.near(v(W[4][3]), 28)
local p = I.polynomial({ 0, 1, 2, 4 }, { 1, 2, 9, 65 }) T.near(p(3), 28) T.near(p(1), 2)
local b, den = I.basis(xs, 1) local s = 0 for k = 0, 3 do s = s + v(b[k]) * 0 ^ k end T.near(s / v(den), 1, "Lagrange")
local x, y = { 0, 1, 2, 3, 4 }, { 0, 1, 0, -1, 0 }
for _, e in ipairs { "natural", "clamped", "not-a-knot", "periodic" } do
  local g = I.piecewise(I.spline(x, y, e, 1, 1)) for i = 1, 5 do T.near(g(x[i]), y[i], e) end
  local h = 1e-5 T.near((g(2 + h) - g(2)) / h, (g(2) - g(2 - h)) / h, 1e-3, e .. " glatt")
end
for _, k in ipairs { "akima", "monotone", "linear" } do local g = I.piecewise(I[k](x, y)) for i = 1, 5 do T.near(g(x[i]), y[i], k) end T.eq(g(9), nil) end
local cub = I.piecewise(I.spline({ 0, 1, 2, 3 }, { 0, 1, 8, 27 }, "not-a-knot")) T.near(cub(1.5), 3.375, "x^3 genau")
local z = T.load("matrix").solve(({ { Q.new(2), Q.new(1) }, { Q.new(1), Q.new(3) } }), q { 5, 10 }) T.near(v(z[1]), 1) T.near(v(z[2]), 3)
local t = I.chebyshev(-1, 1, 5) T.eq(#t, 5) T.near(t[3], 0) T.near(t[5], math.cos(math.pi / 10))
T.near(I.bilinear(1, 2, 3, 4, 0.5, 0.5), 2.5)
