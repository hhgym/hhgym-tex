local T = ...
local L, G = T.load("laurent"), T.load("gaussian")
local function value(name, z)
  local x, y = G.xy(z)
  assert(x == 0 and y == 0, "nur um 0")
  return G.new((name == "exp" or name == "cos" or name == "cosh") and 1 or 0)
end
local z, one = { op = "var" }, { op = "num", z = G.new(1) }
local function fun(n, a) return { op = "fun", n, a } end
local function series(t, n) return L.of(t, G.new(0), n or 10, value) end
local function is(s, k, x, text) local a, b = G.xy(s:at(k)) T.near(a, x, (text or "") .. " z^" .. k) T.near(b, 0) T.ok(G.exact(s:at(k))) end
local f = 1
local ex, si = series(fun("exp", z)), series(fun("sin", z))
for k = 0, 8 do f = k > 0 and f * k or 1 is(ex, k, 1 / f, "exp") is(si, k, k % 2 == 0 and 0 or (k % 4 == 1 and 1 or -1) / f, "sin") end
T.eq(ex:at(10), nil, "nicht berechnet") T.eq(si.v, 1)
-- 1/sin z = 1/z + z/6 + 7z^3/360
local c = series { op = "prod", { false, one }, { true, fun("sin", z) } }
T.eq(c.v, -1) is(c, -1, 1) is(c, 0, 0) is(c, 1, 1 / 6) is(c, 3, 7 / 360)
-- tan z = z + z^3/3 + 2z^5/15
local t = series(fun("tan", z)) is(t, 1, 1) is(t, 3, 1 / 3) is(t, 5, 2 / 15)
-- 1/(1-z)
local g = series { op = "prod", { false, one }, { true, { op = "sum", { 1, one }, { -1, z } } } }
for k = 0, 9 do is(g, k, 1, "geometrisch") end
local ok, err = pcall(series, fun("exp", { op = "prod", { false, one }, { true, z } }))
T.ok(not ok) T.eq(type(err) == "table" and err[2], "essential")
ok, err = pcall(series, fun("log", z)) T.eq(type(err) == "table" and err[2], "branch")
