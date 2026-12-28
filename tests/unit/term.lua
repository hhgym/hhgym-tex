local T = ...
local M = T.load("term")
local e, pi = math.exp(1), math.pi
local values = { ["2x^2-sin(x)/3"] = function(x) return 2 * x ^ 2 - math.sin(x) / 3 end, ["3(x+1)"] = function(x) return 3 * (x + 1) end,
  ["x sin(x)"] = function(x) return x * math.sin(x) end, ["-x^2"] = function(x) return -x ^ 2 end, ["2^x"] = function(x) return 2 ^ x end,
  ["exp(-x)"] = function(x) return math.exp(-x) end, ["ln(x)"] = math.log, ["lg(x)"] = function(x) return math.log(x, 10) end,
  ["sqrt(x)"] = math.sqrt, ["cbrt(x)"] = function(x) return x ^ (1 / 3) end, ["abs(x-3)"] = function(x) return math.abs(x - 3) end,
  ["pi x"] = function(x) return pi * x end, ["e^x"] = math.exp, ["arctan(x)"] = math.atan, ["tan(x)/x"] = function(x) return math.tan(x) / x end,
  ["(x^2-1)/(x+2)"] = function(x) return (x ^ 2 - 1) / (x + 2) end, ["cosh(x)-sinh(x)"] = function(x) return math.exp(-x) end,
  ["2^-x"] = function(x) return 2 ^ -x end, ["x^2^0.5"] = function(x) return x ^ (2 ^ 0.5) end }
for src, f in pairs(values) do
  local t, err = M.parse(src)
  if T.ok(t, src .. " " .. tostring(err)) then
    local g = M.compile(t)
    for _, x in ipairs { 0.3, 1.1, 2.5 } do T.near(g(x), f(x), src .. " bei " .. x) end
    -- Ableitung gegen den Differenzenquotienten
    local d, h = M.compile(M.diff(t)), 1e-5
    for _, x in ipairs { 0.4, 1.3 } do T.near(d(x), (f(x + h) - f(x - h)) / 2 / h, 1e-8, "Ableitung von " .. src) end
  end
end
T.eq(M.parse("2x+"), nil) T.eq(M.parse("(x"), nil)
T.near(M.compile(M.parse("t^2", "t"))(3), 9)
local t = M.parse("x^2 y+y^3", "x", "y")
T.near(M.compile(t)(2, 3), 39)
T.near(M.compile(M.partial(t, "x"))(2, 3), 12) T.near(M.compile(M.partial(t, "y"))(2, 3), 31)
local p = M.poly(M.parse("(x-1)(x+2)^2/2"))
local want = { "-2", "0", "3/2", "1/2" }
for i, c in ipairs(want) do local q = p[i] T.eq(q.d == 1 and q.n or q.n .. "/" .. q.d, c, "Koeffizient " .. i - 1) end
T.eq(M.poly(M.parse("sin(x)")), nil)
T.near(M.compile(M.frompoly(p))(3), 25)
T.near(M.compile(M.sub(M.parse("x^2"), M.parse("x")))(4), 12)
T.eq(M.compile(M.parse("1/x"))(0), math.huge)
