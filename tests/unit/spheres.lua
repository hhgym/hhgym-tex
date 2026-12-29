local T = ...
local O = T.load("hhgym-cartesian-calc-objects")
local P = T.load("hhgym-cartesian-calc-planes")
local R = T.load("hhgym-cartesian-calc-positions")
local S = T.load("hhgym-cartesian-calc-spheres")
local E = T.load("hhgym-cas-expression")
local function f(v) return O.floats(v) end
local function one(x) return O.floats({ x })[1] end
local function dist(a, b) local s = 0 for i = 1, #a do s = s + (a[i] - b[i]) ^ 2 end return math.sqrt(s) end
local function near(a, b) T.ok(math.abs(a - b) < 1e-7) end
local function show(n, s, dim) S.define(n, s, dim) return S.show(n, nil, { variables = "xyz", named = false }) end
O.define("M=(1,2,3), A=(3,3,5), D=(5,2,3), C=(1,1), U=(8,1)")
P.define("plane", "E", "2x+y+2z=19") P.define("plane", "G", "x+2y+2z=8") P.define("line", "g", "(1,2,0)+r*(0,0,1)")
-- Festlegen: verschiedene Angaben, dieselbe Kugel
local k = show("K", "M,r=3", 3)
for _, s in ipairs { "center=M,r=3", "M,3", "M,through=A", "M,tangent=E", "diameter={(-2,2,3),(4,2,3)}", "points={(4,2,3),(-2,2,3),(1,5,3),(1,2,6)}", "(x-1)^2+(y-2)^2+(z-3)^2=9", "2x^2+2y^2+2z^2-4x-8y-12z=-10" } do T.eq(show("L", s, 3), k) end
T.eq(show("c", "points={(0,0),(4,0),(0,2)}", 2), "\\left(x-2\\right)^{2}+\\left(y-1\\right)^{2}=5")
local function bad(q, ...) T.eq((O.guarded(q, ...)), nil) end
for _, s in ipairs { "M,r=-1", "M", "M,q=2", "points={A,D}", "x^2+y^2=4", "x^2+2y^2+z^2=4", "x^2+y^2+z^2+x*y=4", "x^2+y^2+z^2=-4", "x^2+y^2+z^2=0", "C,r=2" } do bad(S.define, "Z", s, 3) end
bad(S.define, "Z", "points={(0,0),(1,1),(2,2)}", 2) bad(S.define, "O", "M,r=2", 3) bad(S.define, "Z", "M,r=a", 3)
-- Namen gelten nur einmal
P.define("plane", "L", "x=1") T.eq(S.balls.L, nil) S.define("L", "M,r=1", 3) T.eq(P.flats.L, nil)
-- Lage
local function kind(...) return R.classify({ ... }).kind end
T.eq(kind("K", "A"), "on") T.eq(kind("D", "K"), "outside") T.eq(kind("M", "K"), "inside") T.eq(kind("K", "E"), "tangent") T.eq(kind("K", "G"), "circle") T.eq(kind("g", "K"), "secant")
for s, x in pairs { ["(1,2,3),r=3"] = "identical", ["(1,2,3),r=2"] = "within", ["(1,2,4),r=2"] = "internal", ["(1,2,7),r=2"] = "intersecting", ["(1,2,8),r=2"] = "external", ["(1,2,9),r=2"] = "outside" } do S.define("Q", s, 3) T.eq(kind("K", "Q"), x) end
bad(R.classify, { "K", "C" }) bad(R.classify, { "K", "A", "D" }) P.define("plane", "P_a", "a*x+y=1") bad(R.classify, { "K", "P_a" }) bad(S.tangent, { "K", "M" }, {})
-- Tangenten: Abstand vom Mittelpunkt = Radius
local function touches(n, q) local a = P.flats[n] local z = f(a.n) local s, l = -one(a.d), 0 for i, x in ipairs(f(q.c)) do s, l = s + x * z[i], l + z[i] ^ 2 end near(math.abs(s) / math.sqrt(l), math.sqrt(one(q.r2))) end
S.define("c", "C,r=5", 2)
for _, x in ipairs { { "K", "A" }, { "K", "G" }, { "c", "U" }, { "c", "(4,5)" } } do local r = S.tangent(x, {}) for _, n in ipairs(r.flats) do touches(n, S.balls[x[1]]) end end
T.eq(#S.tangent({ "c", "U" }, {}).flats, 2) T.eq(O.kind("D"), "point") T.eq(P.show("E_T1", nil, { variables = "xyz" }), "E_{T1}\\colon\\,x+2y+2z=2")
-- zufaellig: Punkte liegen auf beiden Objekten, Rechenwege und Schemata laufen
math.randomseed(7)
local function z(n) return math.random(-(n or 3), n or 3) end
local function vec(d) return "(" .. z() .. "," .. z() .. (d == 3 and "," .. z() or "") .. ")" end
local seen = {}
for i = 1, 90 do
  local d = i % 2 + 2
  S.define("K", vec(d) .. ",r=" .. math.random(1, 5), d) S.define("Q", vec(d) .. ",r=" .. math.random(1, 4), d)
  repeat until O.guarded(P.define, "line", "h", vec(d) .. "+r*" .. vec(d))
  if d == 3 then repeat until O.guarded(P.define, "plane", "F", z() .. "*x+" .. z() .. "*y+" .. z() .. "*z=" .. z(6)) end
  local q = S.balls.K
  local c, rad = f(q.c), math.sqrt(one(q.r2))
  for _, x in ipairs(d == 3 and { "h", "Q", "F" } or { "h", "Q" }) do
    local r = R.classify { "K", x }
    seen[r.art .. r.kind] = true
    for _, p in ipairs(r.points or {}) do
      near(dist(f(p), c), rad)
      if x == "Q" then near(dist(f(p), f(S.balls.Q.c)), math.sqrt(one(S.balls.Q.r2))) else near(one((S.classify { "K", x }).d2), one(r.d2)) end
    end
    if r.circle then near(dist(f(r.circle.c), c) ^ 2 + one(r.circle.r2), rad ^ 2) end
    local s, err = O.guarded(R.steps, { "K", x }, {})
    T.ok(s and #s.rows > 0 and s.text)
    T.ok(R.scheme(r.art, {})) T.ok(r.brief {}[0])
  end
  for _, to in ipairs { "center", "general" } do T.ok(#S.convert("K", { to = to }).rows > 0) end
end
local n = 0 for _ in pairs(seen) do n = n + 1 end T.ok(n >= 12)
-- Ergebnisse im Schema
P.define("line", "h", "(0,0,0)+r*(1,1,0)") P.define("line", "m", "(0,0,1)+r*(1,-1,0)") P.define("plane", "F", "x+y+z=3") P.define("plane", "H", "x-y=1") P.define("plane", "I", "z=0")
for _, N in ipairs { { "h", "m" }, { "h", "F" }, { "F", "H" }, { "F", "H", "I" }, { "A", "F" }, { "A", "h" } } do
  local r, a, b, c = R.classify(N)
  T.ok(next(R.brief(r, a, b, c, {})))
end
