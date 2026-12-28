local T = ...
local C, E, N = T.load("calculus"), T.load("expression"), T.load("num")
local function same(a, b, text) T.ok(a and E.equal(a, b) ~= false and (a - E.new(b)):iszero(), text .. ": " .. tostring(a)) end
-- Ableitungen
for f, d in pairs { ["x^3-2x"] = "3x^2-2", ["x^2 sin(x)"] = "2x sin(x)+x^2cos(x)", ["e^(-x^2)"] = "-2x e^(-x^2)", ["ln(x^2+1)"] = "2x/(x^2+1)", ["sqrt(x^2+1)"] = "x/sqrt(x^2+1)", ["x^x"] = "x^x(ln(x)+1)",
  ["|x|"] = "|x|/x", ["tan(x)"] = "1/cos(x)^2", ["2^x"] = "ln(2)2^x", ["atan(x)"] = "1/(1+x^2)", ["a"] = "0", ["a x^n"] = "a n x^n/x", ["(2x+1)^5"] = "10(2x+1)^4" } do same(C.diff(f, "x"), d, f) end
same(C.diff("sin(x)", "x", 3), "-cos(x)", "dritte Ableitung") same(C.gradient("x^2y+y^3", { "x", "y" })[2], "x^2+3y^2", "partiell") T.eq(C.hessian("x^2y", { "x", "y" })[1][2], E.new("2x"))
T.eq(E.conditiontex(select(2, C.diff("|x-1|", "x"))), "x\\neq 1") T.eq(C.diff("x!", "x"), nil)
for _, f in ipairs { "asin(x)", "acos(x)", "log(3,x)", "log(x,3)", "lg(x)", "lb(x)", "tanh(x)", "sinh(x)", "cosh(2x)", "cot(x)", "acot(x)", "root(x,3)", "sec(x)", "csc(x)", "asin(x)^2/x", "x^(2/3)", "sin(cos(x))" } do
  local g, d = E.new(f), C.diff(f, "x")
  for _, x in ipairs { 0.3, 0.62 } do T.near(E.value(d, { x = x }), N.deriv(function(z) return E.value(g, { x = z }) end, x, 1e-4), 1e-7, f) end
end
local L = C.diffsteps("x e^(2x)", "x")
T.eq(#L, 3) T.eq(L[1].rule, "chain") T.eq(L[2].rule, "product") T.eq(L[3].tex, "f'(x)=\\mathrm{e}^{2x}(2x+1)") T.eq(C.diffsteps("x/(x+1)", "x")[1].rule, "quotient") T.eq(C.diffsteps("(x", "x"), nil)
-- Grenzwerte
local function lim(t, a, soll, side, o)
  local r = C.limit(t, "x", a, side, o)
  local text = t .. " -> " .. tostring(a) .. (side or "")
  if r.kind == "finite" then T.ok(r.t == E.new(soll), text .. " ist " .. E.text(r.t)) else T.eq(r.kind, soll, text .. " " .. tostring(r.why)) end
end
lim("sin(x)/x", 0, "1") lim("(1-cos(x))/x^2", 0, "1/2") lim("(x^2-1)/(x-1)", 1, "2") lim("1/x", 0, "none") lim("1/x", 0, "inf", "+") lim("1/x", 0, "-inf", "-") lim("1/x^2", 0, "inf")
lim("(1+1/x)^x", "inf", "e") lim("(1+a/x)^x", "inf", "e^a") lim("x ln(x)", 0, "0") lim("x^x", 0, "1") lim("e^x/x^10", "inf", "inf") lim("x^10 e^(-x)", "inf", "0") lim("ln(x)/x", "inf", "0") lim("ln(x)/(ln(x)+1)", "inf", "1")
lim("sqrt(x^2+x)-x", "inf", "1/2") lim("sqrt(x^2+x)+x", "-inf", "-1/2") lim("|x|/x", 0, "none") lim("|x|/x", 0, "-1", "-") lim("atan(x)", "-inf", "-pi/2") lim("(tan(x)-x)/x^3", 0, "1/3") lim("(x-sin(x))/(x-tan(x))", 0, "-1/2")
lim("sin(1/x)", 0, "none") lim("x sin(1/x)", 0, "0") lim("sin(x)/x", "inf", "0") lim("sin(x)", "inf", "none") lim("x+sin(x)", "inf", "inf") lim("e^(1/x)", 0, "none") lim("e^(1/x)", 0, "0", "-") lim("1/(1+e^(1/x))", 0, "1", "-")
lim("cos(x)^(1/x^2)", 0, "e^(-1/2)") lim("1/ln(x)-1/(x-1)", 1, "1/2") lim("(sqrt(x)-2)/(x-4)", 4, "1/4") lim("(x^2-a^2)/(x-a)", "a", "2a") lim("2^x/3^x", "inf", "0") lim("tan(x)", "pi/2", "none") lim("acos(x)", 1, "0")
lim("sqrt(x-1)", 0, "undefined") lim("k x", "inf", "open") lim("k x", "inf", "inf", nil, { positive = { "k" } }) lim("(3x^2+1)/(2x^2-x)", "-inf", "3/2")
T.eq(C.limit("sqrt(x)", "x", 0).side, "+") T.eq(C.limittex("(x^2-1)/(x-1)", "x", 1), "\\lim_{x\\to 1}\\frac{x^{2}-1}{x-1}=2")
-- Reihen: gegen bekannte Koeffizienten und den Funktionswert
local function coefficients(t, a, n) local S, err = C.series(t, "x", a, n) if not S then return err end local r = {} for i, s in ipairs(S) do r[i] = tostring(s.k) .. ":" .. E.text(s.c) end return table.concat(r, " ") end
T.eq(coefficients("tan(x)", 0, 7), "1:1 3:1/3 5:2/15 7:17/315") T.eq(coefficients("1/sin(x)", 0, 3), "-1:1 1:1/6 3:7/360") T.eq(coefficients("1/(1-x)", 0, 3), "0:1 1:1 2:1 3:1") T.eq(coefficients("x^3-x", 2, 5), "0:6 1:11 2:6 3:1")
for _, q in ipairs { { "e^x", 1 }, { "ln(x)", 2 }, { "sqrt(1+x)", 0 }, { "atan(x)", 0 }, { "sin(x)cos(x)", 0.5 }, { "x/(x^2+1)", 1 } } do
  local s, S = 0, C.series(q[1], "x", q[2], 8)
  for _, w in ipairs(S) do s = s + E.value(w.c) * 0.1 ^ (w.k.n / w.k.d) end
  T.near(s, E.value(E.new(q[1]), { x = q[2] + 0.1 }), 1e-7, "Reihe " .. q[1])
end
T.eq(C.series("ln(x)", "x", 0, 3), nil) T.eq(C.series("|x|", "x", 0, 3), nil) T.eq(C.series("e^(1/x)", "x", 0, 3), nil) T.eq(C.seriestex(C.series("cos(x)", "x", 0, 4), "x", 0), "1-\\frac{1}{2}x^{2}+\\frac{1}{24}x^{4}")
