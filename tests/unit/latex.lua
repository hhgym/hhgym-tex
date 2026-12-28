local T = ...
local B, E = T.load("latex"), T.load("expression")
local function run(name, soll, o, ...) local r, err = B.run(name, { ... }, o) T.eq(r or err, soll, name .. " " .. table.concat({ ... }, " | ")) end
local eq, en = { equation = true }, { equation = true, lang = "en" }
for n, v in pairs { A = "1,2;3,4", B = "0,1;1,k", a = "1,2,2", b = "0,3,4", f = "x^2+1" } do T.ok(B.let(n, v), "speichern " .. n) end
for _, n in ipairs { "e", "pi", "sin", "2a", "" } do T.fails(function() return B.let(n, "1") end, "kein Name: " .. n) end
-- Terme und Zahlen
run("Simplify", "x+1", {}, "(x^2-1)/(x-1)") run("Simplify", "\\frac{x^{2}-1}{x-1}=x+1\\quad\\left(x\\neq 1\\right)", { equation = true, conditions = true }, "\\frac{x^2-1}{x-1}")
run("Expand", "x^{4}+2x^{2}+1", {}, "f^2") run("Factor", "(x-1)(x+1)", {}, "x^2-1") run("Subst", "\\frac{19}{2}", {}, "x^2+y", "x=3, y=1/2")
run("Value", "\\sqrt{2}\\approx 1{,}4142", eq, "sqrt(2)") run("Value", "\\frac{1}{4}=0.25", en, "1/4") run("Value", "0{,}67", { digits = 2 }, "2/3")
run("PrimeFactors", "360=2^{3}\\cdot 3^{2}\\cdot 5", eq, "360") run("Gcd", "\\operatorname{ggT}(12;\\,18)=6", eq, "12,18") run("Lcm", "12", {}, "4,6")
run("Mod", "7^{100}\\equiv 9\\pmod{13}", eq, "7^100", "13") run("Mod", "5", {}, "1/2", "9") run("Mod", "kein Kehrwert modulo 9", {}, "1/3", "9") run("Binomial", "13983816", {}, "49", "6")
T.eq(B.raw("sqrt(2)/2"), "0.7071067812") T.eq(B.raw("6/2"), "3") T.eq(B.raw("x"), nil)
local n = tonumber((B.run("Random", { "1", "6" }, { seed = 3 }))) T.ok(n >= 1 and n <= 6)
-- Gleichungen
run("Solve", "x_{1}=2,\\; x_{2}=3", {}, "x^2-5x+6=0", "x") run("System", "x=1,\\; y=3", {}, "2,1|5;1,3|10", "x,y") run("System", "x=1,\\; y=3", {}, "2x+y=5; x+3y=10", "x,y")
-- Matrizen: gleiche Ergebnisse auf verschiedenen Wegen
run("Det", "\\det\\left(A\\right)=-2", eq, "A") run("Det", "k-6", {}, "1,2;3,k") run("Trace", "5", {}, "A") run("Rank", "1", {}, "1,2;2,4") run("Rank", "\\operatorname{rank}\\left(A\\right)=2", en, "A")
T.eq(B.run("Matrix", { "A*A^-1" }), B.run("Matrix", { "1,0;0,1" })) T.eq(B.run("Inverse", { "A" }), B.run("Matrix", { "A^-1" })) T.eq(B.run("Transpose", { "A" }), B.run("Matrix", { "1,3;2,4" }))
run("CharPoly", "\\lambda^{2}-5\\lambda-2", {}, "A") run("Eigen", "\\text{keine reellen Eigenwerte}", {}, "0,-1;1,0") run("Inverse", "die Matrix hat keine Inverse", {}, "1,2;2,4") run("Det", "die Matrix ist nicht quadratisch", {}, "1,2")
run("Dot", "14", {}, "a", "b") run("Norm", "3", {}, "a") run("Norm", "\\left|\\vec{b}\\right|=5", eq, "b") run("Angle", "90^{\\circ}", {}, "1,0", "0,1") T.eq(B.run("Cross", { "a", "b" }), B.run("Vector", { "2,-4,3" }))
-- Analysis
run("Diff", "12x^{2}", { order = 2, store = "g" }, "x^4", "x") run("Simplify", "12x^{2}+1", {}, "g+1") run("Limit", "\\lim_{x\\to 0^{+}}\\frac{1}{x}=\\infty", eq, "1/x", "x", "0+") run("Limit", "0", {}, "(-1)^n/n", "n", "\\infty")
run("Limit", "\\text{existiert nicht}", {}, "cos(pi n)", "n", "inf") run("LimSup", "1", {}, "cos(pi n)", "n", "inf") run("LimInf", "-1", {}, "cos(pi n)", "n", "inf") run("Cluster", "\\left\\{-1;\\,1\\right\\}", {}, "cos(pi n)", "n", "inf")
run("Cluster", "\\left[-1;\\,1\\right]", { sequence = false }, "cos(pi n)", "n", "inf") run("Integral", "\\frac{1}{3}", { from = "0", to = "1" }, "x^2", "x") run("Integral", "ein bestimmtes Integral braucht from und to", { from = "0" }, "x", "x")
run("Quadrature", "0{,}3438", {}, "x^2", "x", "0", "1", "4") run("Quadrature", "0{,}3333", { rule = "simpson" }, "x^2", "x", "0", "1", "1") run("Quadrature", "0{,}25", { rule = "midpoint" }, "x^2", "x", "0", "1", "1") run("Quadrature", "0{,}3333", { rule = "simpson38" }, "x^2", "x", "0", "1", "2")
-- jeder Befehl meldet unlesbare Angaben als Text, ohne Lua-Fehler
for name in pairs(B.commands) do
  local ok, r, err = pcall(B.run, name, { "(x+", "x", "0", "1", "2" }, {})
  T.ok(ok and r == nil and type(err) == "string" and not err:find("attempt") and not err:find("%.lua"), name .. ": " .. tostring(r) .. " " .. tostring(err))
end
local o = B.options("digits=3\nequation=true\npositive=a,k\norder=\nlang=de") T.eq(o.digits, 3) T.eq(o.equation, true) T.eq(#o.positive, 2) T.eq(o.order, nil)
