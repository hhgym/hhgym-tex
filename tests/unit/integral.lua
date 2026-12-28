local T = ...
local I, C, E = T.load("integral"), T.load("calculus"), T.load("expression")
-- Stammfunktionen: Ableitung mit Zahlen gegen den Integranden
for s in ([[x^2;1/x;1/x^2;cos(3x+1);x e^x;x^2 sin(x);e^x cos(x);ln(x);x ln(x);ln(x)^2;ln(x)/x;1/(x ln(x));1/(x^2+1);1/(x^2-1);(x+1)/(x^2+x+1);1/(x^2+1)^2;1/(x^3+1);1/(x^4+1);x^3/(x^4+1);sqrt(x);x sqrt(x+1);
  sqrt(1-x^2);sqrt(x^2+1);1/sqrt(1-x^2);x/sqrt(1-x^2);1/(x sqrt(x^2+1));1/(x sqrt(1-x^2));tan(x);cot(x);1/sin(x);1/cos(x);1/cos(x)^2;sin(x)^2;sin(x)^3;sin(x)^2cos(x)^3;1/(2+cos(x));1/(1+sin(x)^2);x e^(x^2);1/(e^x+1);
  atan(x);x atan(x);asin(x);acos(x);2^x;x 2^x;x^a;1/x^a;e^(a x)sin(b x);1/(x-a);1/(x^2-a^2);1/(x^2+a^2);|x|;x|x-1|;sinh(x);cosh(x)^2;tanh(x);sin(ln(x));e^sqrt(x);root(x,3);lg(x);x cos(x^2);cos(x)e^sin(x);(x^3+1)/(x^2-1);
  sin(2x)cos(3x);x^2 sqrt(1-x^2);1/(1+sqrt(x));ln(x^2+1);x^3 e^(-x^2);1/(x^2+2x+5);sqrt(e^x+1);1/(x(x+1)^2);x/cos(x)^2;1/sqrt(2x-x^2);sin(sqrt(x));asin(x)^2]]):gmatch("[^;]+") do
  s = s:match("^%s*(.-)%s*$")
  local F, err = I.antiderivative(s, "x")
  T.ok(F, s .. ": " .. tostring(err))
  if F then
    local d = C.diff(F, "x")
    for _, x in ipairs { 0.21, 0.83 } do local env = { x = x, a = 1.3, b = 0.7 } T.near(E.value(d, env), E.value(E.new(s), env), 1e-8, s) end
  end
end
for _, s in ipairs { "e^(-x^2)", "sin(x)/x", "x^x", "1/ln(x)" } do T.eq(I.antiderivative(s, "x"), nil, s) end          -- keine elementare Stammfunktion
-- bestimmte Integrale
local function int(s, a, b, soll, o)
  local r = I.definite(s, "x", a, b, o)
  if r.kind == "finite" then T.ok(E.equal(r.t, soll) ~= false, s .. " ist " .. E.text(r.t)) elseif r.kind == "approx" then T.near(r.x, soll, 1e-7, s) else T.eq(r.kind .. (r.sign and (r.sign > 0 and "+" or "-") or ""), soll, s .. " " .. tostring(r.why)) end
end
int("x^2", 0, 3, "9") int("x^2", 3, 0, "-9") int("1/x", -2, -1, "-ln(2)") int("sin(x)", 0, "pi", "2") int("|x-1|", 0, 3, "5/2") int("|x^2-1|", -2, 2, "4") int("|sin(x)|", 0, "2pi", "4") int("sqrt(1-x^2)", -1, 1, "pi/2") int("ln(x)/x", 1, "e", "1/2")
int("1/(2+cos(x))", 0, "2pi", "2pi/sqrt(3)") int("1/(1+sin(x)^2)", 0, "pi", "pi/sqrt(2)")                                        -- Stammfunktion mit Sprung
int("1/x^2", -1, 1, "divergent+") int("1/x", -1, 1, "divergent") int("1/x", 1, "inf", "divergent+") int("-1/x", 0, 1, "divergent-") int("sin(x)", 0, "inf", "divergent") int("x/(x^2+1)", "-inf", "inf", "divergent") int("tan(x)", 0, "pi", "divergent")
int("1/x^2", 1, "inf", "1") int("1/sqrt(x)", 0, 1, "2") int("ln(x)", 0, 1, "-1") int("x e^(-x)", 0, "inf", "1") int("1/(1+x^2)", "-inf", "inf", "pi") int("1/(x-1)^(2/3)", 1, 2, "3") int("1/(1+x^3)", 0, "inf", "2pi/(3sqrt(3))")
int("e^(-x^2)", "-inf", "inf", math.sqrt(math.pi)) int("sin(x)/x", 0, "pi", 1.8519370519824662) int("sqrt(x)", -1, 1, "undefined") int("a x^2", 0, "b", "a b^3/3") int("e^(-k x)", 0, "inf", "1/k", { positive = { "k" } }) int("e^(-k x)", 0, "inf", "open") int("x^2", 1, 1, "0")
T.eq(I.definite("1/x", "x", 1, "b").assumed, true) T.eq(I.definite("|x-1|", "x", 0, 3).cuts[1], E.new(1)) T.eq(I.definite("1/x^2", "x", 1, "inf").improper, true) T.eq(I.definite("(x", "x", 0, 1).kind, "open")
-- Formeln und Rechenwege
T.eq(I.antiderivativetex("tan(x)", "x"), "\\int \\tan(x)\\,\\mathrm{d}x=-\\ln(\\left|\\cos(x)\\right|)+C")
local L = I.steps("x e^(x^2)", "x") T.eq(#L, 2) T.eq(L[1], "u=x^{2},\\; \\mathrm{d}u=2x\\,\\mathrm{d}x:\\; \\int \\frac{1}{2}\\mathrm{e}^{u}\\,\\mathrm{d}u")
T.eq(#I.steps("x^2 sin(x)", "x"), 3, "zweimal partiell") T.eq(table.concat(I.definitesteps("x^2", "x", 0, 3)), "\\int_{0}^{3}x^{2}\\,\\mathrm{d}x=\\left[\\frac{1}{3}x^{3}\\right]_{0}^{3}=9-0=9") T.eq(I.steps("x^x", "x"), nil)
