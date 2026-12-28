local T = ...
local H, E = T.load("cluster"), T.load("expression")
local function seq(s, set, sup, inf, o)
  local r = H.sequence(s, "n", o)
  T.eq(H.settex(r), set, s) T.eq(r.sup and H.endtex(r.sup), sup, "lim sup " .. s) T.eq(r.inf and H.endtex(r.inf), inf, "lim inf " .. s)
end
local none = "\\text{nicht bestimmt}"
seq("(-1)^n", "\\left\\{-1;\\,1\\right\\}", "1", "-1") seq("(-1)^n/n", "\\left\\{0\\right\\}", "0", "0") seq("(-1)^n n", "\\emptyset", "\\infty", "-\\infty")
seq("n mod 3", "\\left\\{0;\\,1;\\,2\\right\\}", "2", "0") seq("(1+(-1)^n/n)^n", "\\left\\{\\mathrm{e}^{-1};\\,\\mathrm{e}\\right\\}", "\\mathrm{e}", "\\mathrm{e}^{-1}")
seq("3+2sin(n)+1/n", "\\left[1;\\,5\\right]", "5", "1") seq("n sin(n)", none, "\\infty", "-\\infty") seq("sin(2^n)", none) seq("a(-1)^n", "\\left\\{a;\\,-a\\right\\}")
seq("n+(-1)^n", "\\emptyset", "\\infty", "\\infty") seq("cos(pi n)", "\\left\\{-1;\\,1\\right\\}", "1", "-1") seq("1/(n sin(n))", none)
T.eq(H.sequence("n^(-1)^(n", "n").kind, "open") T.eq(H.sequence("(-1)^(n/2)", "n").kind, "open")
T.eq(H.limit(H.sequence("(-1)^n/n", "n")).kind, "finite") T.eq(H.limit(H.sequence("sin(n pi)", "n")).t, E.new(0)) T.eq(H.limit(H.sequence("(-1)^n", "n")).kind, "none") T.eq(H.limit(H.sequence("n^2", "n")).kind, "inf")
-- gegen die Folgenglieder selbst: jeder Haeufungswert kommt vor, kein spaetes Glied liegt daneben
local pi = math.pi
local function size(e) return e == "inf" and math.huge or e == "-inf" and -math.huge or e.x end
local function check(s, f, r, lo, hi)
  local parts, hit = r.parts, {}
  T.eq(r.kind, "set", s)
  for i = lo, hi do
    local v, near = f(i), false
    for k, p in ipairs(parts) do
      local a, b = size(p.lo), size(p.hi)
      if v > a - 2e-3 and v < b + 2e-3 then near = true
        if v < a + 2e-3 then hit[2 * k] = true end
        if v > b - 2e-3 then hit[2 * k + 1] = true end
      end
    end
    if not near then T.ok(false, s .. " Glied " .. i .. " = " .. v) return end
  end
  for k = 1, #parts do T.ok(hit[2 * k] and hit[2 * k + 1], s .. " Haeufungswert " .. k) end
end
for s, f in pairs {
  ["sin(n pi/3)"] = function(n) return math.sin(n * pi / 3) end, ["cos(n pi/2)+(-1)^n"] = function(n) return math.cos(n * pi / 2) + (-1) ^ (n % 2) end,
  ["(-1)^(n(n+1)/2)(1+1/n)"] = function(n) return (-1) ^ ((n * (n + 1) // 2) % 2) * (1 + 1 / n) end, ["n//2-n/2"] = function(n) return n // 2 - n / 2 end,
  ["sin(n)+3(-1)^n"] = function(n) return math.sin(n) + 3 * (-1) ^ (n % 2) end, ["sin(n)^2+sin(n)"] = function(n) return math.sin(n) ^ 2 + math.sin(n) end,
  ["3sin(n)+4cos(n)"] = function(n) return 3 * math.sin(n) + 4 * math.cos(n) end, ["sin(n)+sin(2n)"] = function(n) return math.sin(n) + math.sin(2 * n) end,
  ["1/(2+cos(n))"] = function(n) return 1 / (2 + math.cos(n)) end, ["|sin(n)|"] = function(n) return math.abs(math.sin(n)) end,
  ["e^(sin(n))"] = function(n) return math.exp(math.sin(n)) end, ["cos(n^2 pi/5)"] = function(n) return math.cos(n * n * pi / 5) end,
  ["sin(n pi/3+n)"] = function(n) return math.sin(n * pi / 3 + n) end, ["sin(n)/(2+cos(n))"] = function(n) return math.sin(n) / (2 + math.cos(n)) end } do
  check(s, f, H.sequence(s, "n"), 20000, 24000)
end
local function fun(s, a, side, set, sup, inf) local r = H.func(s, "x", a, side) T.eq(H.settex(r), set, s) T.eq(r.sup and H.endtex(r.sup), sup, s) T.eq(r.inf and H.endtex(r.inf), inf, s) end
fun("sin(1/x)", 0, nil, "\\left[-1;\\,1\\right]", "1", "-1") fun("|x|/x", 0, nil, "\\left\\{-1;\\,1\\right\\}", "1", "-1") fun("|x|/x", 0, "+", "\\left\\{1\\right\\}", "1", "1") fun("1/x", 0, nil, "\\emptyset", "\\infty", "-\\infty")
fun("x sin(x)", "inf", nil, "\\mathbb{R}", "\\infty", "-\\infty") fun("2x+x sin(x)", "inf", nil, "\\emptyset", "\\infty", "\\infty") fun("e^(1/x)", 0, nil, "\\left\\{0\\right\\}", "\\infty", "0") fun("tan(x)", "inf", nil, "\\mathbb{R}", "\\infty", "-\\infty")
fun("1/sin(x)", "inf", nil, "\\left(-\\infty;\\,-1\\right]\\cup \\left[1;\\,\\infty\\right)", "\\infty", "-\\infty") fun("a+b sin(x)", "inf", nil, "\\left[a-\\left|b\\right|;\\,a+\\left|b\\right|\\right]", "a+\\left|b\\right|", "a-\\left|b\\right|")
fun("1/(x sin(x))", "inf", nil, none) fun("sin(x)+sin(sqrt(2)x)", "inf", nil, none) T.eq(H.func("sqrt(x)", "x", -1).kind, "undefined")
T.eq(H.tex("sup", "(-1)^n", "n"), "\\limsup_{n\\to \\infty}\\left(-1\\right)^{n}=1") T.eq(H.tex("lim", "(-1)^n", "n", nil, nil, { lang = "en" }), "\\lim_{n\\to \\infty}\\left(-1\\right)^{n}\\;\\text{does not exist}")
