local T = ...
local O = T.load("hhgym-cartesian-calc-objects")
local P = T.load("hhgym-cartesian-calc-planes")
local M = T.load("hhgym-cartesian-calc-metric")
local Q = T.load("hhgym-cartesian-calc-products")
local E = T.load("hhgym-cas-expression")
local B = T.load("hhgym-cas-latex")
local function txt(v) local r = {} for i, t in ipairs(v) do r[i] = E.text(E.new(t)) end return table.concat(r, ";") end
local function near(x, y, s) T.ok(math.abs(x - y) < 1e-7, s) end
O.define("A=(1,0,1), B=(3,1,1), C=(1,3,2), D=(2,1,4), a=(2,1,0), b=(1,3,1), c=(0,1,3), R=(0,0), S=(4,1), T=(5,4), U=(1,3), u=(1,2)")
T.eq(E.text(Q.dot({ "a", "b" }).value), "5") T.ok(Q.dot({ "(1,-2,5)", "b" }).orthogonal) T.ok(Q.dot({ "(1,-2,5)", "b" }).note)
T.eq(txt(Q.project({ "b", "a" }, { name = "q" }).value), "2;1;0") T.eq(txt(O.vector("q")), "2;1;0") T.eq(txt(Q.project({ "c", "b" }).value), "6/11;18/11;6/11")
T.eq(txt(Q.cross({ "a", "b" }, { name = "n", check = true }).value), "1;-2;5") T.eq(txt(O.vector("n")), "1;-2;5") T.eq(txt(Q.cross({ "b", "a" }).value), "-1;2;-5") T.ok(Q.cross({ "a", "2a" }).note)
T.eq(E.text(Q.triple({ "a", "b", "c" }).value), "13") T.ok(Q.triple({ "a", "b", "a+b" }).dependent)
near(E.value(Q.area({ "A", "B", "C" }).value), math.sqrt(41) / 2) near(E.value(Q.area({ "a", "b" }).value), math.sqrt(30)) near(E.value(Q.area({ "a", "b" }, { figure = "triangle" }).value), math.sqrt(30) / 2)
near(E.value(Q.area({ "R", "S", "T", "U" }, { figure = "quadrilateral" }).value), 11) near(E.value(Q.area({ "R", "S", "T" }).value), 5.5)
for f, k in pairs { parallelepiped = 1, prism = 1 / 2, pyramid = 1 / 3, tetrahedron = 1 / 6 } do
  near(E.value(Q.volume({ "a", "b", "c" }, { figure = f }).value), 13 * k, f) near(E.value(Q.volume({ "A", "B", "C", "D" }, { figure = f }).value), 17 * k, f)
end
T.eq(Q.volume({ "A", "B", "C", "D" }).figure, "tetrahedron") T.eq(Q.shape({ "O", "A", "B" }).figure, "triangle")
P.define("plane", "E", "2x-y+2z=-6") P.define("line", "g", "3x+4y=10")
near(E.value(Q.hesse("E").distance), 2) T.ok(Q.hesse("E").tex:find("-2x_{1}+x_{2}-2x_{3}-6", 1, true)) near(E.value(Q.hesse("g").distance), 2)
local function bad(f, ...) T.eq((O.guarded(f, ...)), nil) end
P.define("line", "h", "(0,0,0)+r*(1,1,1)")
bad(Q.dot, { "a" }) bad(Q.dot, { "a", "u" }) bad(Q.cross, { "u", "(1,0)" }) bad(Q.area, { "A", "B" }) bad(Q.area, { "A", "B", "C", "D" }, { figure = "quadrilateral" }) bad(Q.volume, { "a", "b" }) bad(Q.volume, { "a", "b", "c" }, { figure = "x" }) bad(Q.project, { "a", "(0,0,0)" }) bad(Q.hesse, "h") bad(Q.hesse, "X9")
-- zufaellig: Volumen = Grundflaeche mal Abstand der Spitze, Vektorprodukt orthogonal
math.randomseed(3)
local function z() return math.random(-5, 5) end
local n = 0
for _ = 1, 60 do
  for _, k in ipairs { "K", "L", "M", "N" } do O.set(k, { z(), z(), z() }, "point") end
  if O.guarded(P.define, "plane", "X", "K,L,M") then
    near(E.value(Q.volume({ "K", "L", "M", "N" }).value), E.value(Q.area({ "K", "L", "M" }).value) * E.value(M.distance({ "N", "X" }).value) / 3)
    T.ok(P.dot(Q.cross({ "KL", "KM" }).value, O.vector("KL")):iszero())
    n = n + 1
  end
end
T.ok(n > 40)
for k in pairs(B.names) do B.names[k] = nil end
