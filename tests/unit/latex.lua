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
-- Verteilungen und Statistik
local bin = "binomial, n=50, p=0.4"
run("Prob", "P\\left(X=2\\right)=\\frac{3}{8}", eq, "binomial, n=3, p=1/2", "X=2") run("Prob", "\\frac{1}{2}", {}, "uniform, 1..6", "X<=2 or X=6") run("Prob", "0{,}9545", {}, "normal, mu=3, sigma=2", "|X-mu|<=2sigma")
run("Prob", "0{,}4335", { store = "w" }, "poisson, lambda=4", "X \\le 3") run("Value", "0{,}4335", {}, "w") B.let("w", "")
run("Quantile", "x_{0.975}\\approx 1.96", en, "normal, mu=0, sigma=1", "0.975") run("Characteristic", "\\operatorname{E}(X)=np=20", { steps = true }, bin, "mean") run("Characteristic", "\\frac{10}{9}", {}, "binomial, n=5, p=1/3", "var")
run("Characteristic", "\\text{existiert nicht}", {}, "cauchy, t=0, s=1", "mean")
local d = "2,4,4,4,5,5,7,9"
run("Statistic", "s=2", eq, d, "sd") run("Statistic", "4{,}5714", { sample = true }, d, "var") run("Statistic", "\\bar{x}=\\frac{3\\cdot 1+5\\cdot 2}{8}=1{,}625", { steps = true }, "1:3, 2:5", "mean") run("Statistic", "\\left\\{1;\\,2\\right\\}", {}, "1,1,2,2,3", "mode")
run("Regression", "y=2x+1", eq, "1,2,3", "3,5,7") run("Regression", "x^{2}", { model = "quadratic", store = "g" }, "0,1,2,3", "0,1,4,9") run("Correlation", "1", { method = "spearman" }, "1,2,3", "1,8,27") run("Fit", "p=0{,}3", {}, "binomial, n=10", "1,2,3,6") B.let("g", "")
run("Confidence", "p\\in \\left[0{,}2366;\\,0{,}7634\\right]", eq, "n=10, k=5") run("Test", "\\left\\{59;\\,\\dots;\\,100\\right\\}", {}, "n=100, p0=1/2, side=right") run("Test", "\\text{P-Wert}\\approx 0{,}0443,\\;\\text{$H_0$ wird verworfen}", {}, "n=100, p0=1/2, side=right, observed=59")
run("Test", "\\text{p-value}=0.1,\\;\\text{$H_0$ is not rejected}", { lang = "en" }, "kind=mannwhitney, groups={1,2,3;4,5,6}")
-- Markow-Ketten
run("MarkovAfter", "v_{2}=\\left(\\frac{43}{50};\\;\\frac{7}{50}\\right)", eq, "0.9,0.1;0.5,0.5", "1", "2") run("MarkovAfter", "\\left(\\frac{5}{6};\\;\\frac{1}{6}\\right)", {}, "0.9,0.1;0.5,0.5", "0,1", "inf") run("MarkovStationary", "\\left(\\frac{5}{6};\\;\\frac{1}{6}\\right)", {}, "0.9,0.1;0.5,0.5")
local ruin = "1,0,0,0;1/2,0,1/2,0;0,1/2,0,1/2;0,0,0,1"
run("MarkovHit", "\\left(0;\\;\\frac{1}{3};\\;\\frac{2}{3};\\;1\\right)", {}, ruin, "4") run("MarkovTime", "\\left(0;\\;2;\\;2;\\;0\\right)", {}, ruin, "1,4") T.ok(not B.run("MarkovStationary", { "1,2;3,4" }))
-- Logik
run("Logic", "\\neg A\\lor C", {}, "(A and B) or (A and not B) => C") run("Logic", "(\\neg A\\lor \\neg B)\\land (A\\lor B)", { form = "cnf" }, "A xor B") run("Logic", "A\\cap \\overline{B}", { notation = "sets" }, "A \\setminus B")
run("Equivalent", "\\text{äquivalent}", {}, "A => B", "not B => not A") run("Equivalent", "\\text{nicht äquivalent}\\;\\left(A=0,\\,B=1\\right)", { steps = true }, "A => B", "B => A")
run("TruthTable", "\\begin{array}{cc|c}A&B&A\\land B\\\\\\hline 0&0&0\\\\0&1&0\\\\1&0&0\\\\1&1&1\\end{array}", {}, "A and B")
-- euklidischer Algorithmus, Kettenbrueche, geltende Stellen
run("Bezout", "2=-9\\cdot 240+47\\cdot 46", {}, "240", "46") T.ok(B.run("Euclid", { "240", "46" }):find("ggT}(240;\\,46)=2", 1, true)) run("ContFrac", "\\left[2;\\,3,\\,1,\\,4\\right]", {}, "43/19") run("ContFrac", "\\left[2;\\,\\overline{1,\\,1,\\,1,\\,4}\\right]", {}, "sqrt(7)")
run("Convergents", "3,\\;\\frac{22}{7},\\;\\frac{333}{106}", { order = 3 }, "pi") run("Round", "\\pi\\approx 3{,}14", eq, "pi", "3") run("Round", "0{,}100", {}, "0.09996", "3")
-- jeder Befehl meldet unlesbare Angaben als Text, ohne Lua-Fehler
for name in pairs(B.commands) do
  local ok, r, err = pcall(B.run, name, { "(x+", "x", "0", "1", "2" }, {})
  T.ok(ok and r == nil and type(err) == "string" and not err:find("attempt") and not err:find("%.lua"), name .. ": " .. tostring(r) .. " " .. tostring(err))
end
local o = B.options("digits=3\nequation=true\npositive=a,k\norder=\nlang=de") T.eq(o.digits, 3) T.eq(o.equation, true) T.eq(#o.positive, 2) T.eq(o.order, nil)
run("Solve", "x<2\\;\\text{oder}\\;x>3", {}, "x^2-5x+6>0", "x") run("Solve", "x\\geq 0", {}, "|x|=x", "x") run("Solve", "\\begin{alignat*}{3}&\\quad&2x&=6&\\qquad&\\mid {:}\\,2\\\\&\\Leftrightarrow&\\quad x&=3\\end{alignat*}", { steps = true }, "2x=6", "x")
run("Solve", "x=3", { steps = true }, "x=3", "x") run("System", "\\begin{cases}x=2,\\; y=\\frac{1}{k} & \\text{für }k\\neq 0\\\\\\text{keine Lösung} & \\text{für }k=0\\end{cases}", { steps = true }, "x=2; k y=1", "x,y")
