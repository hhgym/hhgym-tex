-- Tests fuer hhgym-analysis: Funktionen, Kurvendiskussion, Rechenwege und Werte aller Bibliotheken (ohne TeX)
local T = ...
local out
tex = { sprint = function(_, s) out = s end, print = function() end, jobname = "test" }
token = { set_macro = function() end }
local E = T.load("expression")
local A = T.load("hhgym-analysis-calc-function")
local S = T.load("hhgym-analysis-calc-study")
local ana = T.load("hhgym-analysis")
ana.load("functions,derivative,discussion,integral,limits,theorems,families,solids,applications,series,multivariable")
local log = {}
ana.R.warn = function(s) log[#log + 1] = s end

-- Funktionen und ihre Untersuchung -----------------------------------------
local f = A.read("f(x)=x^3-3x", {})
T.near(f(2), 2, "f(2)")
T.near(f:diff()(2), 9, "f'(2)")
T.eq(f:label(), "f(x)")
local X = S.extrema(f, {})
T.eq(#X, 2, "Extremstellen")
T.ok(X[1].kind == "max" and X[2].kind == "min", "Art der Extremstellen")
T.eq(E.text(X[1].yt), "2")
T.eq(#S.zeros(f, {}), 3, "Nullstellen")
T.eq(#S.inflections(f), 1, "Wendestellen")
T.eq(#S.domain(A.read("f(x)=1/(x^2-1)", {})), 3, "Definitionsbereich")
T.eq(#S.extrema(A.read("f(x)=abs(x-1)", {})), 1, "Knick")
T.near(A.read("f(x)=sqrt(x^2)", {})(-3), 3, "Wurzel aus x^2 ist der Betrag")
T.near(A.read("f_a(x)=x^2-a", { values = { a = 4 } })(3), 5, "Parameter")
local p = A.read("f(x)={x^2 for x<1; 2-x for x>=1}", {})
if p then T.near(p(2), 0, "stueckweise") end

-- Werte --------------------------------------------------------------------
local function value(fn, what, x, tol)
  out = nil
  local ok, err = pcall(function() return ana.raw { lang = "en", opts = "", args = { fn, what } } end)
  T.ok(ok, fn .. " " .. what .. ": " .. tostring(err))
  if ok then T.near(tonumber(err), x, tol or 1e-7, fn .. " " .. what) end
end
value("f(x)=x^2", "integral 0 3", 9)
value("f(x)=x^3-x", "area", 0.5)
value("f(x)=x^2", "mean 0 3", 3)
value("f(x)=sin(x)/x", "limit 0", 1)
value("f(x)=sqrt(x)", "volume 0 4", 8 * math.pi)
value("f(x)=4-x^2", "volume y 0 2", 8 * math.pi)
value("f(x)=cosh(x)", "arc length 0 1", math.sinh and math.sinh(1) or (math.exp(1) - math.exp(-1)) / 2)
value("f(x)=x^3", "surface 0 1", math.pi / 27 * (10 * math.sqrt(10) - 1))

-- Rechenwege: laufen ohne Meldung und enthalten das Ergebnis ------------------
local function steps(fn, what, ...)
  out, log = nil, {}
  for _, lang in ipairs { "de", "en" } do
    local ok, err = pcall(ana.text, { cmd = "Steps", lang = lang, defaults = "", opts = (fn:find("r^2", 1, true) and "positive=r" or ""), args = { fn, what } })
    T.ok(ok and out and not out:find("??", 1, true), fn .. " " .. what .. " (" .. lang .. "): " .. tostring(err))
  end
  for _, s in ipairs { ... } do T.ok(out and out:find(s, 1, true), fn .. " " .. what .. ": " .. s .. " fehlt in " .. tostring(out):sub(-260)) end
end
steps("f(x)=x^2-4", "zeros", "x&=-2", "x=2")
steps("f(x)=x^3-3x", "extrema", "H", "(-1,2)", "(1,-2)")
steps("f(x)=x^3-3x", "inflections")
steps("f(x)=x^3-3x", "monotonicity")
steps("f(x)=(x^2-1)/(x-2)", "asymptotes", "x+2")
steps("f(x)=x^2", "derivative")
steps("f(x)=x^2", "quotient 3", "6")
steps("f(x)=x^2", "tangent 1", "2x-1")
steps("f(x)=x^2", "integral 0 3", "=9")
steps("f(x)=x*e^x", "parts")
steps("f(x)=1/(x^2-1)", "partial fractions")
steps("f(x)=1/x^2", "improper 1 inf")
steps("f(x)=sin(x)/x", "limit 0", "1")
steps("f_a(x)=x^3-3a*x^2", "locus minima", "-\\frac{1}{2}x^{3}")
steps("f_a(x)=x^2-2a*x", "locus extrema", "-x^{2}")
steps("f_a(x)=x^2-2a*x", "common points", "(0,0)")
steps("cubic", "conditions maximum (0,2); inflection (1,0)", "x^{3}-3x^{2}+2", "maximum")
steps("quadratic", "conditions f(0)=1; f(0)=2; f(1)=0", "no solution")
steps("f(x)=sqrt(r^2-x^2)", "volume -r r", "\\frac{4}{3}\\pi r^{3}")
steps("f(x)=1/x", "volume 1 inf", "\\pi")
steps("f(x)=x^2", "volume y 0 2", "8\\pi")
steps("f(x)=x^2", "shells 0 2", "8\\pi")
steps("f(x)=x^3/6+1/(2x)", "arc length 1 2", "\\frac{17}{12}")
steps("A(x,y)=x*y", "optimize max 2x+2y=20 for y from 0 10", "x=5", "=25")
steps("O(r,h)=2*pi*r^2+2*pi*r*h", "optimize min pi*r^2*h=1000 from 0 inf", "\\sqrt[3]{\\frac{500}{\\pi}}")
steps("exponential", "growth start=100, point={5,180}, until=1000", "19.59")
steps("limited", "growth start=20, rate=0.3, limit=100, at=5", "82.15")
steps("logistic", "growth start=50, rate=0.5, limit=800, until=600", "7.61")
steps("s(t)=t^3-6t^2+9t", "motion 0 4", "=12")
steps("F(s)=5*s", "work 0 0.2")
steps("y'=-2*y+4", "ode y(0)=0", "2-2\\mathrm{e}^{-2x}")
steps("y'=x/y", "ode y(0)=2", "\\sqrt{x^{2}+4}")
steps("y'=y/x+x", "ode", "x^{2}")
steps("y''+2y'+5y=0", "ode y(0)=1, y'(0)=0", "\\mathrm{i}", "C_2=\\frac{1}{2}")
steps("3*(1/2)^n", "series", "=6")
steps("2^n/n!", "series", "converges")
steps("1/n", "series", "diverges")
steps("(n+1)/(n^3+2)", "series", "converges")
steps("(-1)^(n+1)/n", "series", "converges")
steps("1/(n*(n+1))", "series telescoping", "=1")
steps("x^n/n", "convergence radius", "[-1,\\,1)")
steps("(x-1)^n/(n*3^n)", "convergence radius", "R=3")
steps("x^n/n!", "convergence radius", "\\infty")
steps("f(x)=e^x", "taylor 3 at 0 for 0.5", "\\frac{1}{6}x^{3}")
steps("f(x,y)=x^3-3x+y^2", "critical points", "saddle point", "local minimum")
steps("f(x,y)=x*y", "lagrange x+y=10", "25")
steps("f(x,y)=x*y^2", "double integral 0 1, 0 2", "\\frac{4}{3}")
steps("f(x,y)=4-x^2-y^2", "tangent plane 1 1", "-2x-2y+6")
-- Stellen, die nur gerundet bekannt sind
steps("f(x)=x^3/2-2x+1", "area", "\\approx")
steps("s(t)=t^4/4-2t^2+t", "motion 0 3", "\\approx")
steps("f(x)=x^5+x", "inverse derivative 3", "0.1082")
