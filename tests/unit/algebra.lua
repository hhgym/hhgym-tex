-- hhgym-algebra: Ergebnisse der Befehle ueber T.text, in beiden Sprachen und mit allen Schaltern
local T = ...
local A = T.load("hhgym-algebra")
A.load("equations,fractions,systems,quadratic,polynomials,powers,transcendental,words,tiles,classics")
local function text(cmd, opts, ...) return A.text("alg" .. cmd, opts or "", { ... }, "de", false, nil, nil, "") end
local function has(cmd, opts, args, part) local s = text(cmd, opts, table.unpack(args)) return T.ok(s:find(part, 1, true) and not s:find("textcolor{red}", 1, true), cmd .. " " .. args[1] .. " -> " .. (s:find(part, 1, true) and "" or part)) end
has("EquationSteps", "", { "3(x-2)=x+4" }, "\\mathbb{L}=\\{5\\}")
has("EquationSteps", "", { "2(x+1)=2x+2" }, "allgemeingültig") has("EquationSteps", "", { "2x+1=2x" }, "unerfüllbar")
has("EquationSteps", "universe=N", { "x^2=9" }, "\\mathbb{L}=\\{3\\}")
has("InequalitySteps", "universe=N", { "3-2x>=-5" }, "\\{0;\\,1;\\,2;\\,3;\\,4\\}")
has("EquationSteps", "blank=last", { "2x=6" }, "\\algGap")
has("CheckSteps", "", { "3x-1=x+5", "x=3" }, "stimmt.") has("CheckSteps", "", { "3x-1=x+5", "x=2" }, "stimmt nicht")
has("FormulaSteps", "values={s=100,t=9.58},unit=m/s", { "s=v t", "v" }, "10{,}44\\,\\mathrm{m/s}")
has("DomainSteps", "", { "x/(x^2-4)+sqrt(x+1)" }, "[-1;\\,2)\\cup (2;\\,\\infty)")
has("SystemSteps", "", { "2x+y=5;x-y=1" }, "\\{(2\\mid 1)\\}") has("SystemSteps", "method=gauss", { "2x+y=5;x-y=1" }, "array")
has("SystemSteps", "", { "x^2+y^2=25;x+y=7" }, "(3\\mid 4)") has("SystemCases", "", { "x+k y=1;k x+y=1" }, "unendlich viele")
has("QuadraticSteps", "method={pq,abc,square,factor}", { "x^2-5x+6=0" }, "Mitternachtsformel")
has("SquareSteps", "", { "x^2+6x+5" }, "-4") has("DiscriminantSteps", "", { "x^2+k x+4=0" }, "genau eine")
has("Vieta", "", { "x^2-x-12=0" }, "(x+3)(x-4)")
has("RootsSteps", "", { "x^4-x^3-7x^2+x+6" }, "x_{4}=3") has("RootCandidates", "", { "2x^3-x^2-2x+1" }, "\\frac{1}{2}")
has("BinomialSteps", "", { "(2a-b)^4" }, "16a^{4}") has("LawTable", "blank", { "powers,roots" }, "\\algGap")
has("SimplifySteps", "", { "1/(x-1)+2/(x+1)" }, "Dabei gilt") has("SimplifySteps", "", { "sqrt(72)+sqrt(8)" }, "8\\sqrt")
has("ValueTable", "compare", { "x^2-1;(x-1)(x+1)", "x=-2:2" }, "sind äquivalent")
has("CardanoSteps", "", { "x^3+6x=20" }, "&=2") has("CardanoSteps", "", { "x^3-15x-4=0" }, "x_3=4") has("CardanoSteps", "", { "x^3-3x+2=0" }, "x_1&=-2")
has("Setup", "values,answer={*(x+3)}", { "A: x; B: x+3", "x+(x+3)=27" }, "$15$")
-- Division: p = q d + r
local E = A.E
for _, c in ipairs { { "x^3-6x^2+11x-6", "x-1" }, { "2x^4-3x+1", "x^2+1" }, { "x^3-8", "x-2" }, { "x^2", "x^3+1" }, { "6x^3+x", "2x-1" } } do
  local p, d = E.parse(c[1]), E.parse(c[2])
  local D = A.divide(p, d, "x")
  T.ok(E.equal(p, D.quotient * d + D.rest), c[1])
end
-- Faelle stimmen mit der direkten Loesung ueberein
local C = { lang = "de", m = {} }
T.eq(A.cases(C, "|2x-1|<x+4", "x").result, "\\mathbb{L}=(-1;\\,5)") T.eq(A.cases(C, "2/(x-1)>1", "x").result, "\\mathbb{L}=(1;\\,3)")
T.eq(#A.cases(C, "a x=3", "x"), 2) T.eq(#A.cases(C, "|x|+|x-2|=4", "x"), 3)
-- Worte und zurueck
for _, s in ipairs { "3(x+2)", "x^2-5", "(a+b)^2", "x/2-1", "1/(x+1)", "sqrt(x+y)", "2(x-3)^2", "a+b-c", "-(x+1)", "a b c", "(x+1)/(x-1)" } do
  for _, l in ipairs { "de", "en" } do local w = A.words(s, l) local r, err = A.fromwords(w) T.ok(r and E.equal(E.parse(r), E.parse(s)), s .. ": " .. w .. " -> " .. tostring(r or err)) end
end
T.eq(A.fromwords("das Doppelte einer Zahl vermindert um 5 ergibt 7"), "2*x-5=7") T.eq(A.fromwords("half of a number decreased by 5 equals 7"), "x/2-5=7") T.eq(A.fromwords("the sum of a and b"), "a+b") T.eq(A.fromwords("a plus 3"), "a+3") T.fails(function() return A.fromwords("Blumen und x") end)
T.eq(A.raw("x^2=9", "count"), "2") T.eq(A.raw("x^2+1", "x=3"), "10") T.eq(A.raw("x^2=9", "solution 2"), "3") T.eq(A.raw("x^2-4,", "degree"), "2")
-- englisch, Schritte

T.ok(A.text("algExpandSteps", "", { "2(x+1)" }, "en", false, nil, nil, ""):find("distributive law", 1, true))
T.ok(A.text("algEquationSteps", "", { "x+" }, "de", false, nil, nil, ""):find("textcolor{red}", 1, true), "Fehlertext")
