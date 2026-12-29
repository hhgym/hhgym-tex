local T = ...
local O = T.load("hhgym-cartesian-calc-objects")
local P = T.load("hhgym-cartesian-calc-planes")
local M = T.load("hhgym-cartesian-calc-metric")
local E = T.load("hhgym-cas-expression")
local B = T.load("hhgym-cas-latex")
local function txt(v) local r = {} for i, t in ipairs(v) do r[i] = E.text(E.new(t)) end return table.concat(r, ";") end
local function near(x, y, s) T.ok(math.abs(x - y) < 1e-7, s) end
O.define("A=(3,4,4), B=(1,2,3), u=(1,0,1), v=(0,1,1), w=(-1,0,-1)")
P.define("plane", "E", "2x+y+2z=9") P.define("plane", "G", "2x+y+2z=0") P.define("plane", "F", "z=1")
P.define("line", "g", "(1,0,1)+r*(1,1,0)") P.define("line", "h", "(0,1,3)+s*(1,0,0)") P.define("line", "k", "(0,0,3)+t*(-2,-2,0)") P.define("line", "l", "(0,0,0)+t*(1,0,-1)")
local function dist(a, b, want)
  for _, m in ipairs { "foot", "formula" } do
    local r = M.distance({ a, b }, { method = m })
    near(E.value(r.value), want, a .. b) T.ok(#r.rows > 0)
  end
end
dist("A", "E", 3) dist("E", "A", 3) dist("B", "g", math.sqrt(6)) dist("g", "h", 2) dist("E", "G", 3) dist("A", "B", 3) dist("l", "E", 3) dist("g", "E", 0) dist("E", "F", 0) dist("g", "k", 1.5 * math.sqrt(2)) dist("(1,2,3)", "(1,2,3)", 0)
T.eq(P.get("F").kind, "plane")             -- Lotfusspunkt F verdraengt die Ebene nicht
T.eq(txt(M.foot({ "A", "E" }, { name = "L" }).q), "1;3;2") T.eq(txt(O.vector("L")), "1;3;2")
M.foot({ "g", "h" }, { name = "P,Q" }) T.eq(txt(O.vector("P")), "2;1;1") T.eq(txt(O.vector("Q")), "2;1;3")
T.eq(M.angle({ "u", "v" }).value, 60) T.eq(M.angle({ "u", "w" }).value, 180) T.eq(M.angle({ "g", "E" }).value, 45) T.eq(M.angle({ "g", "k" }).value, 0)
near(M.angle({ "E", "F" }).value, math.deg(math.acos(2 / 3))) T.eq(M.angle({ "g", "h" }).value, 45)
T.eq(txt(M.reflect("A", "E").value), "-1;2;0") T.eq(txt(O.vector("A1")), "-1;2;0") T.eq(txt(M.reflect("A", "B").value), "-1;0;2")
T.eq(txt(M.reflect("(-1,2,0)", "E", { name = "A2" }).value), "3;4;4")
M.reflect("g", "E") T.ok(P.test("(1,0,1)", "g").value) near(M.angle({ "g1", "E" }).value, 45)
M.reflect("E", "F") near(M.angle({ "E1", "F" }).value, math.deg(math.acos(2 / 3)))
M.reflect("E1", "F", { name = "E2" }) T.eq(M.distance({ "E", "E2" }).value:iszero(), true) M.reflect("E", "A", { name = "E3" }) near(E.value(M.distance({ "E", "E3" }).value), 6)
P.define("line", "a", "3x+4y=12") dist("(4,3)", "a", 12 / 5)
local function bad(f, ...) T.eq((O.guarded(f, ...)), nil) end
P.define("plane", "Q1", "x+a*z=2") bad(M.distance, { "A", "Q1" }) bad(M.distance, { "A" }) bad(M.distance, { "a", "E" }) bad(M.angle, { "u", "g" }) bad(M.reflect, "E", "u") bad(M.foot, { "g", "E" }) bad(M.distance, { "A", "E" }, { method = "x" }) bad(M.angle, { "u", "(0,0,0)" })
-- zufaellig: beide Wege gleich, Spiegeln zweimal ist die Identitaet
math.randomseed(5)
local function z() return math.random(-4, 4) end
local n = 0
for _ = 1, 60 do
  local a, b, c, d = z(), z(), z(), z()
  if a ~= 0 and (b ~= 0 or c ~= 0) then
    P.define("plane", "X", ("%d*x+%d*y+%d*z=%d"):format(a, b, c, d)) P.define("line", "y1", ("(%d,%d,%d)+r*(%d,%d,%d)"):format(z(), z(), z(), a, b, c)) P.define("line", "y2", ("(%d,%d,%d)+r*(%d,%d,%d)"):format(z(), z(), z(), b, c, a))
    O.set("C", { z(), z(), z() }, "point")
    local p = txt(O.vector("C"))
    for _, q in ipairs { { "C", "X" }, { "C", "y1" }, { "y1", "y2" } } do near(E.value(M.distance(q, {}).value), E.value(M.distance(q, { method = "formula" }).value)) end
    for _, s in ipairs { "X", "y1" } do M.reflect("C", s, { name = "D" }) T.eq(txt(M.reflect("D", s, { name = "H" }).value), p) end
    n = n + 1
  end
end
T.ok(n > 30)
for k in pairs(B.names) do B.names[k] = nil end
