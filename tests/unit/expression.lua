local T = ...
local E, X, L = T.load("expression"), T.load("matrix"), T.load("linalg")
local function tex(s, soll, o) local t, C = E.parse(s, o) T.eq(t and E.tex(t, o) or "Fehler: " .. tostring(C), soll, s) end
local function same(a, b, o) local s, t = E.parse(a, o), E.parse(b, o) T.ok(s and t and s == t, a .. " = " .. b) end
local function cond(s, soll) local t, C = E.parse(s) T.eq(E.conditiontex(C), soll, s) end
-- vereinfachen
same("(a+b)^3", "a^3+3a^2b+3a b^2+b^3") same("(x^2-1)/(x-1)", "x+1") same("1/x+1/y", "(x+y)/(x y)") same("sqrt(x^2)", "|x|") same("sqrt(8)", "2sqrt(2)") same("sqrt(12)/2", "sqrt(3)") same("1/(1+sqrt(2))", "sqrt(2)-1")
same("sin(x)^2+cos(x)^2", "1") same("sin(pi/6)", "1/2") same("sin(30°)", "1/2") same("cos(x+pi)", "-cos(x)") same("e^x*e^-x", "1") same("ln(e^x)", "x") same("ln(8)", "3ln(2)") same("lg(1000)", "3") same("log(2,8)", "3")
same("2^(x+1)", "2*2^x") same("cbrt(-8)", "-2") same("sqrt(5+2sqrt(6))", "sqrt(2)+sqrt(3)") same("|x|^2", "x^2") same("atan(1)", "pi/4") same("asin(1/2)", "pi/6") same("5!", "120") same("sqrt(x^4)", "x^2") same("sqrt(x^2+2x+1)", "|x+1|")
same("sin(2x)-2sin(x)cos(x)", "sin(2x)-2sin(x)cos(x)") T.eq(E.parse("sqrt(x^2)", { positive = { "x" } }), E.var("x")) T.ok(E.new("x") ~= E.new("|x|"), "sqrt(x^2) ist nicht x")
tex("(x^2-2)/(x-sqrt(2))", "x+\\sqrt{2}") tex("-x^2+3x-1", "-x^{2}+3x-1") tex("1-x", "1-x") tex("0.5x", "\\frac{1}{2}x") tex("2pi r", "2\\pi r") tex("(x+1)/(2x-4)", "\\frac{x+1}{2x-4}")
-- Bedingungen gehen beim Kuerzen nicht verloren
cond("(x^2-1)/(x-1)", "x\\neq 1") cond("x/x", "x\\neq 0") cond("sqrt(x)*sqrt(x)", "x\\geq 0") cond("x+1", "") cond("(a^2-b^2)/(a-b)", "a\\neq b")
for _, s in ipairs { "1/0", "sqrt(-4)", "ln(-1)", "1/(x-x)", "2+", "asin(2)" } do T.eq(E.parse(s), nil, s) end
-- komplex
local c = { complex = true }
same("(1+i)^2", "2i", c) same("1/(1+i)", "(1-i)/2", c) same("e^(i*pi)", "-1", c) same("sqrt(-4)", "2i", c) same("|3+4i|", "5", c)
-- vergleichen, einsetzen, auswerten
T.eq(E.equal("sin(2x)", "2sin(x)cos(x)"), true) T.eq(E.equal("ln(6)", "ln(2)+ln(3)"), true) T.eq(E.equal("sin(x)", "cos(x)"), false) T.eq(E.equal("(a+b)^2", "a^2+b^2"), false)
T.eq(E.subst(E.new("x^2+a"), { x = E.new("a-1") }), E.new("a^2-a+1")) T.near(E.value(E.new("sqrt(x)+e^x"), { x = 2 }), math.sqrt(2) + math.exp(2))
-- jede Vereinfachung aendert den Wert nicht
for _, s in ipairs { "(x^2-4)/(x+2)", "sqrt(x^2+2x+1)", "sin(x+pi/3)", "cos(2x)", "tan(x)", "e^(2x+1)/e^x", "ln(4x)", "(x+1)^3/(x+1)", "1/(sqrt(x)+1)", "sqrt(4x)", "x^(3/2)", "4^x/2^x", "|x-3|", "sinh(x)", "1/(1/x+1)", "atan(x)", "log(3,x)", "root(x,3)" } do
  local g = T.load("reader").parse(s, { letters = true })
  for _, v in ipairs { 0.3, 1.7, 4.2 } do
    local env = setmetatable({ x = v, pi = math.pi, e = math.exp(1), sqrt = math.sqrt, sin = math.sin, cos = math.cos, tan = math.tan, ln = math.log, atan = math.atan, abs = math.abs,
      sinh = function(x) return (math.exp(x) - math.exp(-x)) / 2 end, log = function(b, x) return math.log(x) / math.log(b) end, root = function(x, n) return x ^ (1 / n) end }, nil)
    T.near(E.value(E.new(s), { x = v }), load("return " .. T.load("reader").lua(g), "t", "t", env)(), 1e-9, s)
  end
end
-- Faktorisieren und Partialbrueche: Produkt und Summe ergeben den Ausgangsterm
T.eq(E.factortex(E.new("k^3-3k+2")), "(k-1)^{2}(k+2)") T.eq(E.factortex(E.new("(x^2-1)/(x^2-4)")), "\\frac{(x-1)(x+1)}{(x-2)(x+2)}")
for _, s in ipairs { "1/(x^2-1)", "(x^3+1)/(x^2-1)", "1/(x^2(x+1))", "(3x+5)/(x-1)^3", "1/(x^3+x)", "1/((x-a)(x-b))" } do
  local sum = E.new(0)
  local parts = E.apart(E.new(s), "x")
  for _, t in ipairs(parts) do sum = sum + t end
  T.ok(sum == E.new(s) and #parts > 1, "Partialbrueche " .. s)
end
-- Matrizen mit Termen
local A = X.parse("k,1,1;1,k,1;1,1,k", E.parse)
T.eq(E.new(X.det(A)), E.new("k^3-3k+2")) T.ok(X.equal(X.mul(A, X.inverse(A)), X.exact(X.identity(3))), "Inverse mit k") T.eq(L.norm { E.new("3"), E.new("4") }, E.new(5))
T.eq(L.charpoly(X.parse("a,b;b,a", E.parse))[1], E.new("a^2-b^2")) T.fails(function() L.eigen(A) end)
