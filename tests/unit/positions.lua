local T = ...
local O = T.load("hhgym-cartesian-calc-objects")
local P = T.load("hhgym-cartesian-calc-planes")
local R = T.load("hhgym-cartesian-calc-positions")
local E = T.load("hhgym-cas-expression")
local B = T.load("hhgym-cas-latex")
local St = T.load("hhgym-cas-steps")
local function txt(v) local r = {} for i, t in ipairs(v) do r[i] = E.text(E.new(t)) end return table.concat(r, ";") end
local function split(s) local r = {} for x in s:gmatch("%w+") do r[#r + 1] = x end return r end
-- Ergebnis des Schemas zum Weg
local function leaf(r) local t = R.scheme(r.art, {}) for _, i in ipairs(r.path) do t = t[i + 1][2] end return t end
local function kind(s, want, text, end_)
  local r = R.classify(split(s))
  T.eq(r.kind, want, s)
  if text then T.eq((leaf(r):gsub("\\%-", "")), text, s) end
  local q = R.steps(split(s), {})
  T.eq(q.kind, want) T.ok(#q.rows > 0) T.ok(#R.steps(split(s), { lang = "en" }).text > 0)
  if os.getenv("SHOW") then print(s, St.text(q.rows), q.why, q.text) end
  return q
end
P.define("line", "g", "(1,0,1)+r*(1,1,0)") P.define("line", "h", "(0,1,1)+r*(1,0,0)") P.define("line", "k", "(0,1,2)+t*(1,0,1)")
P.define("line", "l", "(0,0,3)+t*(-2,-2,0)") P.define("line", "m", "(3,2,1)+t*(2,2,0)")
kind("g,h", "intersecting", "Schnittpunkt") T.eq(txt(O.vector("S")), "2;1;1")
kind("g,k", "skew", "windschief") kind("g,l", "parallel", "echt parallel") kind("g,m", "identical", "identisch")
P.define("line", "a", "y=2x-1") P.define("line", "b", "(0,2)+r*(1,1)") P.define("line", "c", "4x-2y=2") P.define("line", "d", "4x-2y=3")
kind("a,b", "intersecting", "Schnittpunkt") T.eq(txt(O.vector("S")), "3;5") kind("a,c", "identical", "identisch") kind("a,d", "parallel", "echt parallel")
P.define("plane", "E", "x+y+2z=6") P.define("plane", "F", "x-y=1") P.define("plane", "G", "2x+2y+4z=5") P.define("plane", "H", "x-y+z=5") P.define("plane", "K", "3x+3y+6z=18")
kind("g,E", "intersecting", "Schnittpunkt") T.ok(P.test("S", "g").value and P.test("S", "E").value)
kind("g,F", "contained", "Gerade liegt in der Ebene") P.define("plane", "F2", "x-y=2") kind("F2,g", "parallel", "echt parallel")
kind("E,G", "parallel", "echt parallel") kind("E,K", "identical", "identisch") kind("E,F", "intersecting", "Schnittgerade")
T.ok(P.test("(7/2,5/2,0)", "s").value) T.eq(kind("E,F", "intersecting").text:find("s\\colon", 1, true) ~= nil, true)
P.define("plane", "A", "y=0") P.define("plane", "B", "y+z=2") P.define("plane", "C", "z=0") P.define("plane", "D", "y+2z=4") P.define("plane", "E3", "x+y+2z=0")
kind("E,F,H", "point", "ein gemeinsamer Punkt") T.ok(P.test("S", "E").value and P.test("S", "F").value and P.test("S", "H").value)
kind("A,B,C", "prism", "drei parallele Schnittgeraden") kind("A,B,D", "line", "gemeinsame Gerade oder identisch") kind("E,F,G", "two", "zwei parallel, die dritte schneidet beide")
kind("E,G,E3", "parallel", "echt parallel") T.ok(kind("E,K,G", "parallel").text:find("identisch", 1, true)) kind("E,K,F", "line") kind("E,K,K", "identical")
O.define("U=(2,1,1), V=(2,1,0)")
kind("U,g", "on") kind("V,g", "off") kind("V,A", "off") kind("U,F", "on")
T.eq(R.scheme("lines", { texts = { skew = "schief" } })[3][2][3][2], "schief") T.ok(R.scheme("lines", {})[1]:find("linear abhängig", 1, true))
local function bad(f, ...) T.eq((O.guarded(f, ...)), nil) end
P.define("plane", "Q", "x+a*z=2") bad(R.classify, { "E", "Q" }) bad(R.classify, { "E" }) bad(R.classify, { "g", "a" }) bad(R.classify, { "a", "E" }) bad(R.scheme, "x", {}) bad(R.scheme, "lines", { texts = { schief = "x" } }) bad(R.classify, { "g", "h", "k" })
-- zufaellig: Punkt vorgeben, zwei Geraden dadurch
math.randomseed(7)
local function z() return math.random(-4, 4) end
local seen = 0
for _ = 1, 80 do
  local p, u, v = { z(), z(), z() }, { z(), z(), z() }, { z(), z(), z() }
  local a, b = z(), z()
  local function line(n, w, k) return O.guarded(P.define, "line", n, ("(%d,%d,%d)+r*(%d,%d,%d)"):format(p[1] + k * w[1], p[2] + k * w[2], p[3] + k * w[3], w[1], w[2], w[3])) end
  if line("g1", u, a) and line("g2", v, b) then
    local r = R.steps({ "g1", "g2" }, {})
    T.ok(r.kind == "intersecting" and txt(r.point) == table.concat(p, ";") or r.kind == "identical")
    if r.kind == "intersecting" then
      seen = seen + 1
      P.define("plane", "E1", "g1,g2") T.eq(R.classify({ "g1", "E1" }).kind, "contained")
      -- eine Gerade quer dazu ist windschief oder trifft
      local n = P.get("E1").n
      O.set("n1", n, "vector")
      P.define("line", "g3", "(" .. p[1] .. "," .. p[2] .. "," .. p[3] .. ")+n1+r*(" .. table.concat(v, ",") .. ")") T.eq(R.classify({ "g1", "g3" }).kind, "skew") T.eq(R.classify({ "g3", "E1" }).kind, "parallel") T.eq(R.classify({ "g2", "g3" }).kind, "parallel")
    end
  end
end
T.ok(seen > 40)
for k in pairs(B.names) do B.names[k] = nil end
