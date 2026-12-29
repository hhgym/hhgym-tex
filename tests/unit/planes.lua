local T = ...
local O = T.load("hhgym-cartesian-calc-objects")
local P = T.load("hhgym-cartesian-calc-planes")
local St = T.load("hhgym-cas-steps")
local E = T.load("hhgym-cas-expression")
local B = T.load("hhgym-cas-latex")
local L = T.load("hhgym-cas-linalg")
local function flat(s) return (s:gsub("%[%d+pt%]", ""):gsub("\\left%(\\begin{array}{@{\\,}r@{\\,}}(.-)\\end{array}\\right%)", function(c) return "<" .. c:gsub("\\\\", ",") .. ">" end):gsub("\\colon\\,", ":"):gsub("\\vec{x}", "x"):gsub("\\cdot ", "*")) end
local function form(n, k, o) return flat(P.show(n, k, o or {})) end
local function bad(f, ...) T.eq((O.guarded(f, ...)), nil) end
O.define("A=(3,0,0), B=(0,4,0), C=(0,0,2), u=(1,1,2)")
P.define("plane", "E", "A,B,C") T.eq(form("E", "coordinate"), "E:4x_{1}+3x_{2}+6x_{3}=12") T.eq(form("E"), "E:x=<3,0,0>+r*<-3,4,0>+s*<-3,0,2>")
T.eq(form("E", "intercept", { variables = "xyz" }), "E:\\frac{x}{3}+\\frac{y}{4}+\\frac{z}{2}=1") T.eq(form("E", "normal"), "E:\\left[x-<3,0,0>\\right]*<4,3,6>=0")
P.define("line", "g", "(1,1,0)+t*u") T.eq(form("g"), "g:x=<1,1,0>+t*<1,1,2>")
P.define("line", "h", "2x+3y=6") T.eq(form("h", "slope"), "h:x_{2}=-\\frac{2}{3}x_{1}+2")
P.define("line", "k", "y=-3") T.eq(form("k", "slope"), "k:x_{2}=-3")
P.define("plane", "F", "normal=(1,2,2), point=(1,1,1)") T.eq(form("F", "coordinate"), "F:x_{1}+2x_{2}+2x_{3}=5")
P.define("plane", "K", "x_1+a*x_3=2") T.eq(form("K", "coordinate"), "K:x_{1}+ax_{3}=2")
P.define("plane", "W", "x2x3") T.eq(form("W", "coordinate"), "W:x_{1}=0")
P.define("plane", "Z", "g,A") T.ok(P.test("A", "Z").value) T.ok(P.test("(2,2,2)", "Z").value)
P.define("line", "m", "(1,1,0)+r*(0,0,1)") P.define("plane", "Y", "g,m") T.eq(form("Y", "coordinate"), "Y:x_{1}-x_{2}=0")
-- Fehler
P.define("line", "w", "(0,0,1)+r*(1,0,0)")
for _, q in ipairs { { "plane", "A,B,A" }, { "plane", "A,B" }, { "plane", "g,w" }, { "plane", "g,(2,2,2)" }, { "plane", "xy+z=1" }, { "plane", "1=2" }, { "plane", "A+r*u" }, { "line", "A,A" }, { "line", "A+r*(0,0,0)" }, { "line", "x+z=1" }, { "plane", "A+r*u+s*(2,2,4)" }, { "plane", "x1x1" } } do bad(P.define, q[1], "q", q[2]) end
bad(P.convert, "g", "normal") bad(P.convert, "W", "intercept") bad(P.convert, "E", "slope") bad(P.get, "q")
-- ein Name gehoert nur zu einem Objekt
O.define("k=2") bad(P.get, "k") P.define("line", "u1", "A,B") T.eq(O.kind("u1"), nil)
-- Punktprobe, Spuren
T.ok(P.test("B", "E").value) T.ok(not P.test("O+u", "E").value) T.ok(P.test("(2,2,2)", "g").value) T.ok(not P.test("A", "g").value) T.ok(P.test("(3,0)", "h").value)
T.eq(flat(P.traces("E").tex), "S_{1}(3\\,|\\,0\\,|\\,0),\\;S_{2}(0\\,|\\,4\\,|\\,0),\\;S_{3}(0\\,|\\,0\\,|\\,2)") T.eq(O.kind("S2"), "point")
T.eq(#P.traces("g").points, 3) T.eq(#P.traces("W").points, 1) T.eq(#P.tracelines("E").lines, 3) T.eq(#P.tracelines("W").lines, 2)
for _, n in ipairs { "s12", "s13", "s23" } do T.ok(P.get(n)) end
-- Gleichungssysteme
local s = P.system({ "E", "F" }) T.eq(P.solution("s", s.matrix).kind, "line") T.eq(P.solution("Q", P.system({ "E", "F", "W" }).matrix).kind, "point")
T.ok(P.test("Q", "E").value and P.test("Q", "F").value and P.test("Q", "W").value)
P.define("plane", "E2", "4x+3y+6z=1") T.eq(P.solution("x", P.system({ "E", "E2" }).matrix).kind, "none")
T.eq(P.solution("X", P.system({ "E" }).matrix).kind, "plane") T.eq(form("X", "coordinate"), "X:4x_{1}+3x_{2}+6x_{3}=12")
T.eq(#P.system({ "g", "m" }).matrix, 3) T.eq(#P.system({ "g", "E" }).matrix, 1) T.eq(St.text(P.system({ "E", "g" }).rows), St.text(P.system({ "g", "E" }).rows))
bad(P.system, { "g", "E", "F" }) bad(P.system, { "h", "E" })
-- zufaellig: alle Umrechnungen beschreiben dieselbe Ebene
math.randomseed(5)
local function r() return math.random(-4, 4) end
local n = 0
for _ = 1, 80 do
  if O.guarded(P.define, "plane", "R", ("(%d,%d,%d)+r*(%d,%d,%d)+s*(%d,%d,%d)"):format(r(), r(), r(), r(), r(), r(), r(), r(), r())) then
    n = n + 1
    local f = P.get("R")
    for _, D in ipairs(f.D) do T.ok(E.new(L.dot(D, f.n)):iszero()) end
    local e = form("R", "coordinate"):gsub("R:", ""):gsub("x_{(%d)}", "x%1")
    P.define("plane", "R2", e)
    local h = P.get("R2")
    T.eq(form("R2", "coordinate"):gsub("R2:", "R:"):gsub("R_{2}:", "R:"), (form("R", "coordinate")))
    T.eq(E.text(E.new(L.dot(f.n, h.p))), E.text(f.d))
    for _, D in ipairs(h.D) do T.ok(E.new(L.dot(D, f.n)):iszero()) end
    for _, k in ipairs { "normal", "coordinate" } do for _, m in ipairs { "system", "cross" } do T.ok(#P.convert("R", k, { method = m }).rows > 2) end end
    local c = P.convert("R2")
    P.define("plane", "R3", (flat(c.tex):gsub("^.-x=", ""):gsub("<", "("):gsub(">", ")")))
    T.eq((form("R3", "coordinate"):gsub("^.-:", "")), (form("R", "coordinate"):gsub("^.-:", "")))
  end
end
T.ok(n > 60)
for k in pairs(B.names) do B.names[k] = nil end
