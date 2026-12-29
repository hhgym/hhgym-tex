local T = ...
local O = T.load("hhgym-cartesian-calc-objects")
local P = T.load("hhgym-cartesian-calc-planes")
local B = T.load("hhgym-cartesian-calc-spheres")
local M = T.load("hhgym-cartesian-calc-metric")
local C = T.load("hhgym-cartesian-calc-construct")
local D = T.load("hhgym-cartesian-calc-bodies")
local E = T.load("hhgym-cas-expression")
local function txt(v) local r = {} for i, t in ipairs(v) do r[i] = E.text(E.new(t)) end return table.concat(r, ";") end
local function near(x, y, s) T.ok(math.abs(x - y) < 1e-7, s) end
local function pt(o, s, want) C.define("point", "X", o, s) T.eq(txt(O.vector("X")), want, o .. " " .. s) end
local function bad(...) T.eq((O.guarded(C.define, ...)), nil) end
O.define("A=(4,0,0),B=(0,4,0),C=(0,0,4),D=(4,4,4),a=(1,2,2)")
P.define("line", "g", "(1,0,1)+r*(1,1,0)") P.define("line", "h", "(0,1,3)+r*(1,0,0)") P.define("plane", "E", "2x+y+2z=6") P.define("plane", "F", "x-y=1") B.define("K", "(0,0,0),r=3")
-- Punkte
pt("midpoint", "A,B", "2;2;0") pt("ratio=1:3", "A,B", "3;1;0") pt("ratio=-1", "A,B", "8;-4;0") pt("centroid", "A,B,C,D", "2;2;2") pt("centroid", "O,(6,0,0),(6,6,0),(0,3,0)", "10/3;7/3;0")
pt("circumcenter", "A,B,C,D", "2;2;2") pt("orthocenter", "A,B,C", "4/3;4/3;4/3") pt("parallelogram", "A,B,C", "4;-4;4") pt("apex=3", "A,B,O", "4/3;4/3;3")
pt("intersection", "E,x1", "3;0;0") pt("intersection", "(A,D),x1x2", "4;0;0") pt("on=2", "g", "3;2;1") pt("on={1,1}", "E", "4;-4;1") pt("foot", "A,g", "5/2;3/2;1") pt("foot", "D,(A,B,C)", "4/3;4/3;4/3")
pt("rotation=90", "A,x3", "0;4;0") pt("rotation=-90", "A,x3", "0;-4;0") pt("rotation=180", "D,x3", "-4;-4;4") pt("translation", "A,a", "5;2;2") pt("scale=2", "A,B", "8;-4;0")
pt("projection,direction=a", "D,x1x2", "2;0;0") pt("projection,center={(0,0,9)}", "D,x1x2", "36/5;36/5;0") pt("reflection", "A,E", "28/9;-4/9;-8/9") bad("point", "X", "", "(1,2,3)") bad("vector", "n", "", "(1,2,3)")
C.define("point", "X,Y", "nearest", "g,h") T.eq(txt(O.vector("X")) .. "|" .. txt(O.vector("Y")), "2;1;1|2;1;3")
C.define("point", "X,Y", "intersection", "(O,D),K") near(O.floats(O.vector("Y"))[1], math.sqrt(3))
C.define("point", "X", "incenter", "O,A,B,C") near(O.floats(O.vector("X"))[1], 4 / (3 + math.sqrt(3)))
-- Drehung: Abstand zur Achse und Winkel bleiben, sechsmal 60 Grad ist die Ausgangslage
do
  O.define("Q=(3,1,-2)")
  local n = "Q"
  for i = 1, 6 do C.define("point", "Q" .. i, "rotation=60", n .. ",g") n = "Q" .. i end
  local p, q = O.floats(O.vector("Q6")), { 3, 1, -2 }
  for i = 1, 3 do near(p[i], q[i], "Drehung") end
  C.define("point", "R", "rotation=37", "Q,g")
  near(E.value(M.nearest({ "R", "g" }).d), E.value(M.nearest({ "Q", "g" }).d))
end
-- Vektoren, Geraden, Ebenen
C.define("vector", "n", "normal", "A,B,C") T.eq(txt(O.vector("n")), "1;1;1") C.define("vector", "n", "unit", "a") T.eq(txt(O.vector("n")), "1/3;2/3;2/3") C.define("vector", "n", "cross", "a,AB") T.eq(txt(O.vector("n")), "-8;-8;12")
local function line(o, s, p, u) C.define("line", "l", o, s) T.ok(P.test(p, "l").value, o) if u then T.eq(txt(P.get("l").D[1]), u, o) end end
line("parallel", "A,g", "(4,0,0)", "1;1;0") line("perpendicular", "A,E", "(4,0,0)", "2;1;2") line("perpendicular", "A,(B,C)", "(0,2,2)", "-2;1;1") line("intersection", "E,F", "(7/3,4/3,0)", "-2;-2;3")
line("common perpendicular", "g,h", "(2,1,3)", "0;0;-1") line("median", "A,B,C", "(2,0,2)") line("altitude", "A,B,C", "(2,0,2)") line("bisector", "A,O,B", "(1,1,0)") line("mediator", "A,B,x1x2", "(1,1,0)") line("euler", "O,A,D", "(8/3,4/3,4/3)")
line("rotation=90", "g,x3", "(0,1,1)", "-1;1;0") line("projection", "g,x1x2", "(1,0,0)", "1;1;0")
local function plane(o, s, n, d) C.define("plane", "G", o, s) local f = P.get("G") T.eq(txt(f.n) .. "=" .. E.text(E.new(f.d)), n .. "=" .. d, o) for _, u in ipairs(f.D) do near(E.value(P.dot(f.n, u)), 0) end near(E.value(P.dot(f.n, f.p)), E.value(E.new(f.d))) end
plane("parallel", "A,E", "2;1;2", "8") plane("perpendicular", "A,g", "1;1;0", "4") plane("orthogonal", "g,E", "2;-2;-1", "1") plane("mediator", "A,B", "-1;1;0", "0")
C.define("plane", "G,H", "bisector", "E,F") near(M.angle({ "G", "H" }).value, 90) near(M.angle({ "G", "E" }).value, M.angle({ "G", "F" }).value)
-- Kugeln und Kreise
C.define("sphere", "S", "circumscribed", "A,B,C,D") T.eq(E.text(B.balls.S.r2), "12") C.define("sphere", "S", "scale=2", "K,A") T.eq(txt(B.balls.S.c), "-4;0;0") T.eq(E.text(B.balls.S.r2), "36")
C.define("circle", "k", "circumscribed", "A,B,C") T.eq(E.text(C.circles.k.r2), "32/3") C.define("circle", "k", "inscribed", "A,B,C") T.eq(E.text(C.circles.k.r2), "8/3") C.define("circle", "k", "around", "A,x3") T.eq(E.text(C.circles.k.r2), "16")
C.define("circle", "k", "intersection", "K,z=1") T.eq(E.text(C.circles.k.r2), "8")
-- Vielecke
C.define("polygon", "h", "regular=6,names={U,V,W}", "O,A,x1x2") for i = 1, 6 do near(E.value(C.square(C.sub(C.polygons.h.V[i], C.polygons.h.V[i % 6 + 1]))), 16) end near(O.floats(O.vector("V"))[2], 2 * math.sqrt(3)) near(E.value(D.area(C.polygons.h)), 24 * math.sqrt(3))
-- in der Ebene
O.define("U=(0,0),V=(5,0),W=(1,4)") pt("orthocenter", "U,V,W", "1;1") pt("circumcenter", "U,V,W", "5/2;3/2") pt("rotation=90", "V,U", "0;5") C.define("line", "m", "mediator", "U,V") T.ok(P.test("(5/2,7)", "m").value)
O.define("A=(4,0,0),B=(0,4,0),C=(0,0,4)")
bad("point", "X", "foo", "A") bad("point", "X", "midpoint", "A") bad("point", "X", "intersection", "g,h") bad("point", "X", "foot", "A,(A,A)") bad("point", "X", "rotation=60", "A,B") bad("point", "X,Y,Z", "nearest", "g,h") bad("sphere", "S", "circumscribed", "O,A,B,(4,4,0)")
bad("line", "l", "median", "A,A,B") bad("plane", "G", "parallel", "A,g") bad("polygon", "h", "", "O,A,B,C") bad("point", "O", "midpoint", "A,B")
