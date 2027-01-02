-- Umformungsketten mit benannten Gesetzen; jede Zeile ist gleichwertig zur ersten
local T = ...
local W, F, E = T.load("rewrite"), T.load("fractions"), T.load("expression")
local function laws(L) local r = {} for i = 2, #L do r[#r + 1] = L[i].law end return table.concat(r, " ") end
local L = W.expand("3(x+2)-(x-1)^2")
T.eq(L[#L].s, "-x^{2}+5x+5") T.eq(laws(L), "distributive binom2 minus combine") T.eq(#L, 5)
T.eq(laws(W.expand("(2a+b)(2a-b)")), "binom3")
T.eq(laws(W.factor("2x^2-8")), "common binom3")
T.eq(laws(W.factor("x^2+5x+6")), "vieta")
for _, s in ipairs { "x^3-x", "6x^2+x-2", "a^2+2a b+b^2", "x^3+3x^2-4", "4x^2-9y^2", "a x+a y+b x+b y", "x^4-1" } do
  local K = W.factor(s) T.ok(K and K.t and E.equal(K.t, E.parse(s)), s)
end
L = W.substitute("3x^2-2x+1", { x = "-2" }) T.eq(L[#L].s, "17") T.eq(L[2].s:gsub(" ", "") ~= "", true)
T.eq(W.law("vieta", { lang = "en" }), "Vieta's formulas")
T.fails(function() return W.expand("3*(x+") end)
-- Bruchterme
L = F.simplify("(x^2-4)/(x^2+2x)") T.ok(E.equal(L.t, E.parse("(x-2)/x"))) T.eq(#L.conditions, 2)
L = F.simplify("1/(x-1)+2/(x+1)") T.ok(E.equal(L.t, E.parse("(3x-1)/(x^2-1)")))
T.eq(F.domain("x/(x^2-4)", "x").tex, "\\mathbb{R}\\setminus\\{-2;\\,2\\}")
T.eq(F.domain("x^2+1", "x").tex, "\\mathbb{R}")
T.ok(E.equal(F.denominators({ "1/(x^2-1)", "2/(x+1)", "x/(2x-2)" }).lcd, E.parse("2x^2-2")))
