local T = ...
local R = T.load("reader")
local env = setmetatable({ pi = math.pi, sin = math.sin, cos = math.cos, sqrt = math.sqrt, abs = math.abs, exp = math.exp, ln = math.log, e = math.exp(1), a = 5 }, nil)
local function val(s, soll, x, y) local f, err = R.compile(s, "x, y", env) if not f then T.ok(false, s .. ": " .. tostring(err)) return end T.near(f(x or 0, y or 0), soll, s) end
val("1+2*3", 7) val("2^3^2", 512) val("-2^2", -4) val("(-2)^2", 4) val("2^-1", 0.5) val("8/4/2", 1) val("7-3-2", 2)
val("2x", 6, 3) val("2x^2", 18, 3) val("3(x+1)", 12, 3) val("(x+1)(x-1)", 8, 3) val("x y", 6, 2, 3) val("x(x+1)", 12, 3) val("a x", 10, 2) val("2pi", 2 * math.pi)
val("x sin(x)", 2 * math.sin(2), 2) val("sin(x)^2+cos(x)^2", 1, 0.7) val("|x|", 3, -3) val("|x-1|+|y|", 5, -2, 2) val("2|x|", 6, -3) val("sin(30°)", 0.5)
val("\\frac{1}{2}", 0.5) val("\\sqrt{x}", 3, 9) val("\\frac{x}{2}\\cdot 4", 6, 3) val("\\left(x+1\\right)^{2}", 16, 3) val("x^{2}", 9, 3) val("7//2", 3) val("7%4", 3)
local f = R.compile("x+1, x*y", "x, y", env)
local u, v = f(2, 5) T.eq(u, 3) T.eq(v, 10)
f = R.compile("x>1 and y<=2", "x, y", env) T.eq(f(2, 2), true) T.eq(f(0, 2), false)
f = R.compile("x \\neq y", "x, y", env) T.eq(f(1, 1), false) T.eq(f(1, 2), true)
for _, s in ipairs { "2+", "(x", "x)", "*3", "", "2..3", "sin(" } do T.eq(R.compile(s, "x", env), nil, "'" .. s .. "'") end
local t = R.parse("2x^2-1", { letters = true })
T.eq(t.op, "sub") T.eq(t.a.op, "mul") T.eq(t.a.implicit, true) T.eq(t.a.b.op, "pow")
T.eq(R.read("(x", { letters = true }), nil)
