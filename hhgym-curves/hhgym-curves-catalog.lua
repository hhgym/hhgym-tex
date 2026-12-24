-- hhgym-curves-catalog.lua -- Kurvenkatalog von hhgym-curves
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Jeder Eintrag: name -> {
--   de, en        Name
--   par           Parameter mit Vorgaben, geordnet: { {"a", 2}, ... }
--   formula       Parameter- oder Polardarstellung (LaTeX, Mathematikmodus)
--   equation      Gleichung in x und y (LaTeX), falls ueblich
--   make(p)       -> f, a, b, closed   oder Liste { {f, a, b, closed}, ... }
--   box(p)        Ausschnitt {x1, y1, x2, y2} bei unbeschraenkten Kurven
--   space = true  Raumkurve
-- }
-- Winkelparameter sind Grad.
local M = {}
local r = math.rad(1)
local function s(t) return math.sin(t * r) end
local function c(t) return math.cos(t * r) end
local sqrt, abs, exp, pi = math.sqrt, math.abs, math.exp, math.pi
local function polar(f) return function(t) local q = f(t) return { q * c(t), q * s(t) } end end
local function gcd(a, b) while b > 1e-9 do a, b = b, a % b end return a end
-- Umlaeufe, bis sich R/r schliesst (hoechstens 50)
local function turns(R, q)
  for n = 1, 50 do
    local x = n * R / q
    if abs(x - math.floor(x + 0.5)) < 1e-6 then return n, true end
  end
  return 50, false
end
local L = {}
M.list = L
M.order = {}
local function def(name, e) L[name] = e; e.key = name; M.order[#M.order+1] = name end

-- Geraden und Kegelschnitte --------------------------------------------
def("circle", { de = "Kreis", en = "circle", par = { {"r", 2} },
  formula = "(r\\cos t,\\;r\\sin t)", equation = "x^2+y^2=r^2",
  make = function(p) return function(t) return { p.r*c(t), p.r*s(t) } end, 0, 360, true end })
def("ellipse", { de = "Ellipse", en = "ellipse", par = { {"a", 2}, {"b", 1.2} },
  formula = "(a\\cos t,\\;b\\sin t)", equation = "\\frac{x^2}{a^2}+\\frac{y^2}{b^2}=1",
  make = function(p) return function(t) return { p.a*c(t), p.b*s(t) } end, 0, 360, true end })
def("parabola", { de = "Parabel", en = "parabola", par = { {"p", 1} },
  formula = "\\bigl(t,\\;\\tfrac{t^2}{2p}\\bigr)", equation = "x^2=2py",
  make = function(p) return function(t) return { t, t*t/(2*p.p) } end, -2.4, 2.4 end })
def("hyperbola", { de = "Hyperbel", en = "hyperbola", par = { {"a", 1}, {"b", 0.8} },
  formula = "(\\pm a\\cosh t,\\;b\\sinh t)", equation = "\\frac{x^2}{a^2}-\\frac{y^2}{b^2}=1",
  make = function(p)
    local function f(g) return function(t)
      return { g*p.a*(exp(t)+exp(-t))/2, g*p.b*(exp(t)-exp(-t))/2 } end end
    return { { f(1), -1.6, 1.6 }, { f(-1), -1.6, 1.6 } }
  end })
-- Rollkurven ------------------------------------------------------------
def("cycloid", { de = "Zykloide", en = "cycloid", par = { {"r", 0.6}, {"d", "r"} },
  formula = "(rt-d\\sin t,\\;r-d\\cos t)",
  make = function(p) return function(t) return { p.r*t*r - p.d*s(t), p.r - p.d*c(t) } end, 0, 720 end })
def("epitrochoid", { de = "Epitrochoide", en = "epitrochoid", par = { {"R", 1.2}, {"r", 0.4}, {"d", "r"} },
  formula = "\\bigl((R+r)\\cos t-d\\cos\\tfrac{R+r}{r}t,\\;(R+r)\\sin t-d\\sin\\tfrac{R+r}{r}t\\bigr)",
  make = function(p)
    local k = (p.R+p.r)/p.r
    local n, cl = turns(p.R, p.r)
    return function(t) return { (p.R+p.r)*c(t) - p.d*c(k*t), (p.R+p.r)*s(t) - p.d*s(k*t) } end, 0, 360*n, cl
  end })
def("hypotrochoid", { de = "Hypotrochoide", en = "hypotrochoid", par = { {"R", 2}, {"r", 0.4}, {"d", "r"} },
  formula = "\\bigl((R-r)\\cos t+d\\cos\\tfrac{R-r}{r}t,\\;(R-r)\\sin t-d\\sin\\tfrac{R-r}{r}t\\bigr)",
  make = function(p)
    local k = (p.R-p.r)/p.r
    local n, cl = turns(p.R, p.r)
    return function(t) return { (p.R-p.r)*c(t) + p.d*c(k*t), (p.R-p.r)*s(t) - p.d*s(k*t) } end, 0, 360*n, cl
  end })
def("astroid", { de = "Astroide", en = "astroid", par = { {"a", 2} },
  formula = "(a\\cos^3t,\\;a\\sin^3t)", equation = "x^{2/3}+y^{2/3}=a^{2/3}",
  make = function(p) return function(t) return { p.a*c(t)^3, p.a*s(t)^3 } end, 0, 360, true end })
def("deltoid", { de = "Deltoide (Steiner-Kurve)", en = "deltoid (Steiner curve)", par = { {"a", 0.7} },
  formula = "(2a\\cos t+a\\cos2t,\\;2a\\sin t-a\\sin2t)",
  make = function(p) return function(t) return { p.a*(2*c(t)+c(2*t)), p.a*(2*s(t)-s(2*t)) } end, 0, 360, true end })
def("cardioid", { de = "Kardioide", en = "cardioid", par = { {"a", 1} },
  formula = "\\varrho=a(1+\\cos\\varphi)", equation = "(x^2+y^2-ax)^2=a^2(x^2+y^2)",
  make = function(p) return polar(function(t) return p.a*(1+c(t)) end), 0, 360, true end })
def("nephroid", { de = "Nephroide", en = "nephroid", par = { {"a", 0.5} },
  formula = "(3a\\cos t-a\\cos3t,\\;3a\\sin t-a\\sin3t)", equation = "(x^2+y^2-4a^2)^3=108\\,a^4y^2",
  make = function(p) return function(t) return { p.a*(3*c(t)-c(3*t)), p.a*(3*s(t)-s(3*t)) } end, 0, 360, true end })
-- algebraische Kurven ---------------------------------------------------
def("limacon", { de = "Pascalsche Schnecke", en = "limaçon of Pascal", par = { {"a", 1.4}, {"b", 0.8} },
  formula = "\\varrho=b+a\\cos\\varphi", equation = "(x^2+y^2-ax)^2=b^2(x^2+y^2)",
  make = function(p) return polar(function(t) return p.b+p.a*c(t) end), 0, 360, true end })
def("rose", { de = "Rosenkurve", en = "rose", par = { {"a", 2}, {"k", 3} },
  formula = "\\varrho=a\\cos k\\varphi",
  make = function(p)
    -- k = n/m gekuerzt: Umlauf m*180 (n, m ungerade) bzw. m*360 Grad
    local m = 1
    while m < 30 and abs(p.k*m - math.floor(p.k*m + 0.5)) > 1e-6 do m = m + 1 end
    local n = math.floor(p.k*m + 0.5)
    return polar(function(t) return p.a*c(p.k*t) end), 0, (n*m % 2 == 1) and 180*m or 360*m, true
  end })
def("lemniscate", { de = "Lemniskate von Bernoulli", en = "lemniscate of Bernoulli", par = { {"a", 2} },
  formula = "\\Bigl(\\tfrac{a\\cos t}{1+\\sin^2t},\\;\\tfrac{a\\sin t\\cos t}{1+\\sin^2t}\\Bigr)",
  equation = "(x^2+y^2)^2=a^2(x^2-y^2)",
  make = function(p) return function(t)
    local q = p.a*c(t)/(1+s(t)^2) return { q, q*s(t) } end, 0, 360, true end })
def("gerono", { de = "Lemniskate von Gerono", en = "lemniscate of Gerono", par = { {"a", 2} },
  formula = "(a\\cos t,\\;a\\sin t\\cos t)", equation = "x^4=a^2(x^2-y^2)",
  make = function(p) return function(t) return { p.a*c(t), p.a*s(t)*c(t) } end, 0, 360, true end })
def("cassini", { de = "Cassinische Kurve", en = "Cassini oval", par = { {"a", 1.5}, {"b", 1.6} },
  formula = "|PF_1|\\cdot|PF_2|=b^2,\\quad F_{1,2}=(\\mp a,0)",
  equation = "(x^2+y^2)^2-2a^2(x^2-y^2)=b^4-a^4",
  make = function(p)
    local a, b = p.a, p.b
    if b > a then
      return polar(function(t)
        local w = a*a*c(2*t)
        return sqrt(w + sqrt(math.max(0, b^4 - a^4 + w*w)))
      end), 0, 360, true
    end
    -- zwei Ovale: Umlauf um den Brennpunkt (Bisektion auf dem Strahl)
    local function oval(g)
      return function(t)
        local lo, hi = 0, b*1.0001 + 1e-9
        for _ = 1, 60 do
          local m = (lo+hi)/2
          local x, y = g*a + m*c(t), m*s(t)
          if m * sqrt((x+g*a)^2 + y*y) < b*b then lo = m else hi = m end
        end
        return { g*a + lo*c(t), lo*s(t) }
      end
    end
    return { { oval(1), 0, 360, true }, { oval(-1), 0, 360, true } }
  end })
def("cissoid", { de = "Zissoide des Diokles", en = "cissoid of Diocles", par = { {"a", 1.6} },
  formula = "\\Bigl(\\tfrac{at^2}{1+t^2},\\;\\tfrac{at^3}{1+t^2}\\Bigr)", equation = "x^3=(a-x)\\,y^2",
  make = function(p) return function(t) return { p.a*t*t/(1+t*t), p.a*t^3/(1+t*t) } end, -1.8, 1.8 end })
def("conchoid", { de = "Konchoide des Nikomedes", en = "conchoid of Nicomedes", par = { {"a", 0.6}, {"b", 1.4} },
  formula = "\\varrho=\\tfrac{a}{\\cos\\varphi}\\pm b", equation = "(x-a)^2(x^2+y^2)=b^2x^2",
  make = function(p) return {
    { polar(function(t) return p.a/c(t)+p.b end), -89, 89 },
    { polar(function(t) return p.a/c(t)-p.b end), -89, 89 } } end,
  box = function(p) return { -p.b, -2.4, p.a+p.b, 2.4 } end })
def("strophoid", { de = "Strophoide", en = "strophoid", par = { {"a", 1.6} },
  formula = "\\Bigl(\\tfrac{a(1-t^2)}{1+t^2},\\;\\tfrac{at(1-t^2)}{1+t^2}\\Bigr)", equation = "y^2(a+x)=x^2(a-x)",
  make = function(p) return function(t)
    local q = p.a*(1-t*t)/(1+t*t) return { q, q*t } end, -1.9, 1.9 end })
def("trisectrix", { de = "Trisektrix von Maclaurin", en = "trisectrix of Maclaurin", par = { {"a", 0.7} },
  formula = "\\Bigl(\\tfrac{a(t^2-3)}{1+t^2},\\;\\tfrac{at(t^2-3)}{1+t^2}\\Bigr)", equation = "y^2(a-x)=x^2(x+3a)",
  make = function(p) return function(t)
    local q = p.a*(t*t-3)/(1+t*t) return { q, q*t } end, -4, 4 end,
  box = function(p) return { -3*p.a, -2.6*p.a, p.a, 2.6*p.a } end })
def("folium", { de = "Kartesisches Blatt", en = "folium of Descartes", par = { {"a", 1.2} },
  formula = "\\varrho=\\tfrac{3a\\sin\\varphi\\cos\\varphi}{\\cos^3\\varphi+\\sin^3\\varphi}", equation = "x^3+y^3=3axy",
  make = function(p)
    return polar(function(t) return 3*p.a*s(t)*c(t)/(c(t)^3+s(t)^3) end), -44.5, 134.5
  end,
  box = function(p) return { -2*p.a, -2*p.a, 2*p.a, 2*p.a } end })
def("witch", { de = "Versiera der Agnesi", en = "witch of Agnesi", par = { {"a", 0.8} },
  formula = "\\Bigl(t,\\;\\tfrac{8a^3}{t^2+4a^2}\\Bigr)", equation = "y\\,(x^2+4a^2)=8a^3",
  make = function(p) return function(t) return { t, 8*p.a^3/(t*t+4*p.a^2) } end, -3, 3 end })
def("serpentine", { de = "Serpentine", en = "serpentine", par = { {"a", 1}, {"b", 1.6} },
  formula = "\\Bigl(t,\\;\\tfrac{abt}{t^2+a^2}\\Bigr)", equation = "y\\,(x^2+a^2)=abx",
  make = function(p) return function(t) return { t, p.a*p.b*t/(t*t+p.a^2) } end, -3, 3 end })
def("kappa", { de = "Kappa-Kurve", en = "kappa curve", par = { {"a", 1} },
  formula = "\\varrho=a\\cot\\varphi", equation = "y^2(x^2+y^2)=a^2x^2",
  make = function(p)
    local f = polar(function(t) return p.a*c(t)/s(t) end)
    return { { f, 1, 179 }, { f, 181, 359 } }
  end,
  box = function(p) return { -2.4*p.a, -p.a, 2.4*p.a, p.a } end })
def("tschirnhausen", { de = "Tschirnhaus-Kubik", en = "Tschirnhausen cubic", par = { {"a", 0.25} },
  formula = "\\bigl(3a(t^2-3),\\;at(t^2-3)\\bigr)", equation = "27a\\,y^2=(x+9a)\\,x^2",
  make = function(p) return function(t) return { 3*p.a*(t*t-3), p.a*t*(t*t-3) } end, -2.5, 2.5 end })
def("semicubical", { de = "Neilsche Parabel", en = "semicubical parabola", par = { {"a", 1} },
  formula = "(at^2,\\;at^3)", equation = "a\\,y^2=x^3",
  make = function(p) return function(t) return { p.a*t*t, p.a*t^3 } end, -1.25, 1.25 end })
def("cruciform", { de = "Kreuzkurve", en = "cruciform curve", par = { {"a", 0.7} },
  formula = "\\Bigl(\\tfrac{a}{\\cos t},\\;\\tfrac{a}{\\sin t}\\Bigr)", equation = "x^2y^2=a^2(x^2+y^2)",
  make = function(p)
    local f, l = function(t) return { p.a/c(t), p.a/s(t) } end, {}
    for i = 0, 3 do l[#l+1] = { f, 90*i+1, 90*i+89 } end
    return l
  end,
  box = function(p) return { -3*p.a, -3*p.a, 3*p.a, 3*p.a } end })
def("kampyle", { de = "Kampyle des Eudoxos", en = "kampyle of Eudoxus", par = { {"a", 0.6} },
  formula = "\\varrho=\\tfrac{a}{\\cos^2\\varphi}", equation = "x^4=a^2(x^2+y^2)",
  make = function(p) return {
    { function(t) return { p.a/c(t), p.a*s(t)/c(t)^2 } end, -65, 65 },
    { function(t) return { -p.a/c(t), p.a*s(t)/c(t)^2 } end, -65, 65 } } end,
  box = function(p) return { -4*p.a, -3.5*p.a, 4*p.a, 3.5*p.a } end })
def("bicorn", { de = "Bikorn", en = "bicorn", par = { {"a", 1.8} },
  formula = "\\Bigl(a\\sin t,\\;\\tfrac{a\\cos^2t\\,(2+\\cos t)}{3+\\sin^2t}\\Bigr)",
  equation = "y^2(a^2-x^2)=(x^2+2ay-a^2)^2",
  make = function(p) return function(t)
    return { p.a*s(t), p.a*c(t)^2*(2+c(t))/(3+s(t)^2) } end, 0, 360, true end })
def("superellipse", { de = "Superellipse (Lamé-Kurve)", en = "superellipse (Lamé curve)",
  par = { {"a", 2}, {"b", 1.4}, {"n", 2.5} },
  formula = "q\\,(a\\cos t,\\;b\\sin t),\\quad q=\\bigl(|\\cos t|^n+|\\sin t|^n\\bigr)^{-1/n}",
  equation = "\\bigl|\\tfrac{x}{a}\\bigr|^n+\\bigl|\\tfrac{y}{b}\\bigr|^n=1",
  -- als Polarkurve im skalierten System (glatt in den Scheiteln)
  make = function(p) return function(t)
    local q = (abs(c(t))^p.n + abs(s(t))^p.n)^(-1/p.n)
    return { p.a*q*c(t), p.b*q*s(t) } end, 0, 360, true end })
def("heart", { de = "Herzkurve", en = "heart curve", par = { {"a", 0.12} },
  formula = "\\bigl(16a\\sin^3t,\\;a(13\\cos t-5\\cos2t-2\\cos3t-\\cos4t)\\bigr)",
  make = function(p) return function(t)
    return { 16*p.a*s(t)^3, p.a*(13*c(t)-5*c(2*t)-2*c(3*t)-c(4*t)) } end, 0, 360, true end })
def("butterfly", { de = "Schmetterlingskurve", en = "butterfly curve", par = { {"a", 0.6} },
  formula = "a\\bigl(e^{\\cos t}-2\\cos4t-\\sin^5\\tfrac{t}{12}\\bigr)(\\sin t,\\;\\cos t)",
  make = function(p) return function(t)
    local q = p.a*(exp(c(t)) - 2*c(4*t) - s(t/12)^5) return { q*s(t), q*c(t) } end, 0, 4320, true end })
def("lissajous", { de = "Lissajous-Figur", en = "Lissajous curve",
  par = { {"a", 2}, {"b", 1.5}, {"m", 3}, {"n", 2}, {"phase", 90} },
  formula = "\\bigl(a\\sin(mt+\\delta),\\;b\\sin nt\\bigr)",
  make = function(p)
    local g = gcd(math.max(p.m, p.n), math.min(p.m, p.n))
    return function(t) return { p.a*s(p.m*t+p.phase), p.b*s(p.n*t) } end, 0, 360/g, true
  end })
-- Spiralen --------------------------------------------------------------
def("archimedean", { de = "Archimedische Spirale", en = "Archimedean spiral", par = { {"a", 0.1}, {"b", 0} },
  formula = "\\varrho=b+a\\varphi",
  make = function(p) return polar(function(t) return p.b+p.a*t*r end), 0, 1080 end })
def("logarithmic", { de = "Logarithmische Spirale", en = "logarithmic spiral", par = { {"a", 0.1}, {"k", 0.16} },
  formula = "\\varrho=a\\,e^{k\\varphi}",
  make = function(p) return polar(function(t) return p.a*exp(p.k*t*r) end), 0, 1080 end })
def("hyperbolic", { de = "Hyperbolische Spirale", en = "hyperbolic spiral", par = { {"a", 1.8} },
  formula = "\\varrho=\\tfrac{a}{\\varphi}",
  make = function(p) return polar(function(t) return p.a/(t*r) end), 25, 1800 end })
def("fermat", { de = "Fermatsche Spirale", en = "Fermat's spiral", par = { {"a", 0.55} },
  formula = "(at\\cos t^2,\\;at\\sin t^2),\\quad \\varrho^2=a^2\\varphi",
  make = function(p) return function(t)   -- beide Aeste in einem Zug, Parameter = sqrt(phi)
    local f = t*t*180/pi
    return { p.a*t*c(f), p.a*t*s(f) } end, -3.6, 3.6 end })
def("lituus", { de = "Lituus", en = "lituus", par = { {"a", 1.2} },
  formula = "\\varrho^2=\\tfrac{a^2}{\\varphi}",
  make = function(p) return polar(function(t) return p.a/sqrt(t*r) end), 10, 1800 end })
def("euler", { de = "Klothoide (Euler-Spirale)", en = "clothoid (Euler spiral)", par = { {"a", 2} },
  formula = "\\Bigl(a\\!\\int_0^t\\!\\cos\\tfrac{\\pi u^2}{2}\\,du,\\;a\\!\\int_0^t\\!\\sin\\tfrac{\\pi u^2}{2}\\,du\\Bigr)",
  make = function(p)
    local Cu = require("hhgym-base-curves")
    local w, tab = 0.05, { [0] = { 0, 0 } }
    local function cs(u) return math.cos(pi*u*u/2) end
    local function sn(u) return math.sin(pi*u*u/2) end
    return function(t)
      local g, u = t < 0 and -1 or 1, abs(t)
      local i = math.floor(u / w)
      for k = #tab + 1, i do
        tab[k] = { tab[k-1][1] + Cu.gauss(cs, (k-1)*w, k*w), tab[k-1][2] + Cu.gauss(sn, (k-1)*w, k*w) }
      end
      return { g*p.a*(tab[i][1] + Cu.gauss(cs, i*w, u)), g*p.a*(tab[i][2] + Cu.gauss(sn, i*w, u)) }
    end, -3.5, 3.5
  end })
def("cochleoid", { de = "Kochleoide", en = "cochleoid", par = { {"a", 2.4} },
  formula = "\\varrho=\\tfrac{a\\sin\\varphi}{\\varphi}",
  make = function(p) return polar(function(t) return abs(t) < 1e-7 and p.a or p.a*s(t)/(t*r) end), -1080, 1080 end })
-- transzendente Kurven --------------------------------------------------
def("catenary", { de = "Kettenlinie", en = "catenary", par = { {"a", 1} },
  formula = "\\bigl(t,\\;a\\cosh\\tfrac{t}{a}\\bigr)", equation = "y=a\\cosh\\tfrac{x}{a}",
  make = function(p) return function(t) return { t, p.a*(exp(t/p.a)+exp(-t/p.a))/2 } end, -1.6*p.a, 1.6*p.a end })
def("tractrix", { de = "Traktrix (Schleppkurve)", en = "tractrix", par = { {"a", 1.5} },
  formula = "\\Bigl(a(t-\\tanh t),\\;\\tfrac{a}{\\cosh t}\\Bigr)",
  make = function(p) return function(t)
    local h = (exp(t)+exp(-t))/2
    return { p.a*(t - (exp(t)-exp(-t))/2/h), p.a/h } end, -3, 3 end })
def("quadratrix", { de = "Quadratrix des Hippias", en = "quadratrix of Hippias", par = { {"a", 2} },
  formula = "\\Bigl(t\\cot\\tfrac{\\pi t}{2a},\\;t\\Bigr)", equation = "x=y\\cot\\tfrac{\\pi y}{2a}",
  make = function(p) return function(t)
    if abs(t) < 1e-9 then return { 2*p.a/pi, 0 } end
    return { t/math.tan(pi*t/(2*p.a)), t } end, 0, p.a end })
def("sinusoid", { de = "Sinuskurve", en = "sine curve", par = { {"a", 1}, {"k", 90} },
  formula = "(t,\\;a\\sin kt)", equation = "y=a\\sin kx",
  make = function(p) return function(t) return { t, p.a*s(p.k*t) } end, -3, 3 end })
def("gauss", { de = "Glockenkurve", en = "bell curve", par = { {"a", 1.6}, {"w", 0.8} },
  formula = "\\bigl(t,\\;a\\,e^{-t^2/(2w^2)}\\bigr)", equation = "y=a\\,e^{-x^2/(2w^2)}",
  make = function(p) return function(t) return { t, p.a*exp(-t*t/(2*p.w^2)) } end, -3, 3 end })
-- Raumkurven ------------------------------------------------------------
local function sp(name, e) e.space = true; def(name, e) end
sp("helix", { de = "Schraubenlinie", en = "helix", par = { {"r", 1}, {"h", 1}, {"turns", 3} },
  formula = "\\bigl(r\\cos t,\\;r\\sin t,\\;\\tfrac{h}{2\\pi}t\\bigr)",
  make = function(p) return function(t) return { p.r*c(t), p.r*s(t), p.h*t/360 } end, 0, 360*p.turns end })
sp("conical helix", { de = "konische Spirale", en = "conical helix", par = { {"r", 1.5}, {"h", 3}, {"turns", 5} },
  formula = "\\bigl(r u\\cos t,\\;r u\\sin t,\\;h(1-u)\\bigr),\\;u=\\tfrac{t}{2\\pi n}",
  make = function(p) return function(t)
    local u = t/(360*p.turns)
    return { p.r*u*c(t), p.r*u*s(t), p.h*(1-u) } end, 0, 360*p.turns end })
sp("loxodrome", { de = "Loxodrome", en = "loxodrome", par = { {"r", 2}, {"k", 0.12} },
  formula = "\\tfrac{r}{\\cosh kt}\\bigl(\\cos t,\\;\\sin t,\\;\\sinh kt\\bigr)",
  make = function(p) return function(t)
    local x = p.k*t*r
    local h = (exp(x)+exp(-x))/2
    return { p.r*c(t)/h, p.r*s(t)/h, p.r*(exp(x)-exp(-x))/2/h } end, -1440, 1440 end })
sp("viviani", { de = "Vivianische Kurve", en = "Viviani's curve", par = { {"r", 2} },
  formula = "\\bigl(r\\cos^2t,\\;r\\cos t\\sin t,\\;r\\sin t\\bigr)",
  equation = "x^2+y^2+z^2=r^2,\\;x^2+y^2=rx",
  make = function(p) return function(t) return { p.r*c(t)^2, p.r*c(t)*s(t), p.r*s(t) } end, 0, 360, true end })
sp("twisted cubic", { de = "kubische Parabel im Raum", en = "twisted cubic", par = { {"a", 1} },
  formula = "a\\,(t,\\;t^2,\\;t^3)", equation = "a\\,y=x^2,\\;a^2z=x^3",
  make = function(p) return function(t) return { p.a*t, p.a*t*t, p.a*t^3 } end, -1.3, 1.3 end })
sp("torus knot", { de = "Torusknoten", en = "torus knot", par = { {"p", 2}, {"q", 3}, {"R", 1.6}, {"r", 0.7} },
  formula = "\\bigl((R+r\\cos qt)\\cos pt,\\;(R+r\\cos qt)\\sin pt,\\;r\\sin qt\\bigr)",
  make = function(p) return function(t)
    local w = p.R + p.r*c(p.q*t)
    return { w*c(p.p*t), w*s(p.p*t), p.r*s(p.q*t) } end, 0, 360, true end })
sp("figure eight knot", { de = "Achterknoten", en = "figure-eight knot", par = { {"a", 0.6} },
  formula = "a\\bigl((2+\\cos2t)\\cos3t,\\;(2+\\cos2t)\\sin3t,\\;\\sin4t\\bigr)",
  make = function(p) return function(t)
    local w = p.a*(2 + c(2*t))
    return { w*c(3*t), w*s(3*t), p.a*s(4*t) } end, 0, 360, true end })
sp("wave ring", { de = "Wellenring", en = "wave ring", par = { {"r", 1.8}, {"a", 0.4}, {"n", 6} },
  formula = "(r\\cos t,\\;r\\sin t,\\;a\\sin nt)",
  make = function(p) return function(t) return { p.r*c(t), p.r*s(t), p.a*s(p.n*t) } end, 0, 360, true end })

return M
