local T = ...
local I = T.load("quadrature")
local function sq(x) return x * x end
local function sum(rule, n, f, o) o = o or {} o.f, o.a, o.b, o.rule, o.n = f or sq, o.a or 0, o.b or 1, rule, n return I.run(o).sum end
T.near(sum("left", 4), 14 / 64) T.near(sum("right", 4), 30 / 64) T.near(sum("midpoint", 4), 21 / 64) T.near(sum("trapezoid", 4), 22 / 64)
T.near(sum("lower", 4), 14 / 64, 1e-9) T.near(sum("upper", 4), 30 / 64, 1e-9)
T.near(sum("simpson", 1, function(x) return x ^ 3 end), 0.25) T.near(sum("simpson 3/8", 1, function(x) return x ^ 3 end), 0.25)
T.near(sum("boole", 1, function(x) return x ^ 5 end), 1 / 6)
T.near(sum("gauss", 1, function(x) return x ^ 5 end, { order = 3 }), 1 / 6)
T.near(sum("adaptive", 1, math.sqrt, { tol = 1e-8 }), 2 / 3, 1e-5)
for rule, c in pairs(I.cotes) do local s = 0 for _, w in ipairs(c) do s = s + w end T.near(s, c.den, "Gewichte " .. rule) end
for k = 1, 6 do local X, W = I.legendre(k) local s, m = 0, 0 for i = 1, k do s, m = s + W[i], m + W[i] * X[i] ^ (2 * k - 2) end T.near(s, 2, "Gauss-Gewichte") T.near(m, 2 / (2 * k - 1), "Gauss genau bis Grad 2k-1") end
local R = I.romberg(math.exp, 0, 1, 5) T.near(R[5][5], math.exp(1) - 1, 1e-12)
T.near(I.exact(sq, 0, 3), 9, 1e-9) T.near(I.exact(function(x) return 1 / sq(x) end, 1, math.huge), 1, 1e-7)
T.near(I.exact(function(x) return 1 / math.sqrt(x) end, 0, 1), 2, 1e-5) T.near(I.exact(function(x) return math.exp(-x * x) end, -math.huge, math.huge), math.sqrt(math.pi), 1e-8)
T.eq(I.exact(function(x) return 1 / x end, 0, 1), nil, "divergent")
