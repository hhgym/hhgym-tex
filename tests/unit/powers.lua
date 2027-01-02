-- Potenzen, Wurzeln, Logarithmen, Zehnerpotenzen
local T = ...
local P = T.load("powers")
local function last(L, e) return L and L[#L].s:gsub("%s", "") or e end
T.eq(last(P.roots("sqrt(72)+sqrt(8)")), "8\\sqrt{2}")
T.eq(last(P.powers("(a^3 b^-2)^2/(a b)")), "\\frac{a^{5}}{b^{5}}")
T.eq(last(P.powers("2^3*2^-5")), "\\frac{1}{4}")
T.ok(last(P.logarithms("lg(100x)")):find("lg", 1, true))
local L = P.scientific("3.2e5*2.5e-3") T.eq(L.exponent, 2)
L = P.scientific("0.00042") T.eq(L.exponent, -4)
