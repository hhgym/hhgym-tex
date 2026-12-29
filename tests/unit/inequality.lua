local T = ...
local U, E = T.load("inequality"), T.load("expression")
local function sol(s, soll, o)
  local L, err = U.solve(s, "x", o)
  T.eq(L and U.solutiontex(L, "x", o) or err, soll, s)
end
sol("3x-2<7", "x<3") sol("-2x>=6", "x\\leq -3") sol("x^2-5x+6<=0", "2\\leq x\\leq 3") sol("x^2>0", "x\\neq 0") sol("x^2<=0", "x=0") sol("x^2+1<0", "\\text{keine Lösung}")
sol("1<=2x-3<7", "2\\leq x<5") sol("0<x^2<4", "-2<x<2,\\; x\\neq 0") sol("|x|=x", "x\\geq 0") sol("ln(x) \\le 0", "0<x\\leq 1") sol("2^x>8", "x>3") sol("x<x+1", "x\\in\\mathbb{R}")
sol("x^2-5x+6>0", "x\\in \\left(-\\infty;\\,2\\right)\\cup \\left(3;\\,\\infty\\right)", { form = "interval" }) sol("a x>3", "x>\\frac{3}{a}", { positive = { "a" } })
sol("sin(x)>=1/2", "\\frac{\\pi}{6}\\leq x\\leq \\frac{5\\pi}{6}", { from = "0", to = "2pi" })
T.eq(U.solve("sin(x)>1/2", "x"), nil) T.eq(U.solve("x^x>1", "x"), nil) T.eq(U.solve("x+1", "x"), nil) T.eq(U.solve("a/x>1", "x"), nil)
-- Stichproben: liegt die Zahl genau dann in der Loesung, wenn die Ungleichung dort stimmt?
local compare = { ["<"] = function(a, b) return a < b end, ["<="] = function(a, b) return a <= b end, [">"] = function(a, b) return a > b end, [">="] = function(a, b) return a >= b end }
local function value(p, env) return p.x or E.value(p.t, env) end
local function inside(set, x, env)
  for _, s in ipairs(set) do
    local a, b = s.a and value(s.a, env) or -math.huge, s.b and value(s.b, env) or math.huge
    if x > a and x < b then return true end
    if math.abs(x - a) < 1e-9 and s.ca or math.abs(x - b) < 1e-9 and s.cb then return true end
  end
  return false
end
local function probe(s, o, env)
  local L, err = U.solve(s, "x", o)
  if not L then T.ok(false, s .. ": " .. err) return end
  env = env or {}
  local hit
  for _, c in ipairs(L) do
    local good = true
    for _, d in ipairs(c.conditions) do
      local v = d.t and E.value(d.t, env) or E.value(d.left, env) - E.value(d.right, env)
      good = good and (d.rel == ">" and v > 0 or d.rel == "<" and v < 0 or d.rel == "==" and math.abs(v) < 1e-12 or d.rel == "~=" and math.abs(v) > 1e-12)
    end
    if good then T.ok(not hit, s .. " nur ein Fall") hit = c end
  end
  if not hit then T.ok(false, s .. " Fall fehlt") return end
  local l, rel, r = s:match("^(.-)([<>]=?)(.*)$")
  l, r = E.new(l), E.new(r)
  local bad
  for i = -400, 400 do                      -- krumme Schrittweite: Raender werden nicht getroffen
    local x = i * 0.0193
    env.x = x
    local a, b = E.value(l, env), E.value(r, env)
    local truth = math.abs(a) < math.huge and math.abs(b) < math.huge and compare[rel](a, b)
    if truth ~= inside(hit.set, x, env) and not (math.abs(a - b) < 1e-9) then bad = bad or x end
  end
  T.eq(bad, nil, s)
end
for _, s in ipairs { "1/(x-1)<2", "(x-1)/(x+2)>=0", "|x-1|+|x+2|<=5", "||x|-2|<1", "sqrt(x+3)<x-3", "sqrt(x)>=-1", "e^(2x)-3e^x+2>0", "x^3-3x+1>0", "(x-1)^2(x+2)>=0", "sqrt(4-x^2)>=x", "asin(x)>0", "|x|>=x",
  "x^5-x-1<0", "ln((x-1)/(x+1))<1", "x/(x^2-1)<=1/x", "|x^2-4|>|x|", "sqrt(x^2-1)<=2", "1/|x|>2", "2^x<3^x", "x^4-5x^2+4<0", "e^(1/x)>2", "x|x|<4", "lg(x)>=-1", "(x^2-1)/(x-1)>0" } do probe(s) end
for _, k in ipairs { -2, 0, 0.5, 1, 3 } do
  for _, s in ipairs { "k x>3", "k x^2+2x+1>0", "k x^2+2x+1<=0", "x^2>=k", "(k-1)x<k^2-1", "x^2-2k x+1<0", "x^2<k^2" } do probe(s, nil, { k = k }) end
end
for _, b in ipairs { -1, 0, 2 } do for _, a in ipairs { -2, 0, 1 } do probe("a x<b", nil, { a = a, b = b }) probe("(x-a)(x-b)>0", nil, { a = a, b = b }) end end
