local T = ...
local O = T.load("hhgym-cartesian-calc-objects")
local P = T.load("hhgym-cartesian-calc-planes")
local R = T.load("hhgym-cartesian-calc-positions")
local F = T.load("hhgym-cartesian-calc-families")
local E = T.load("hhgym-cas-expression")
local B = T.load("hhgym-cas-latex")
local function vals(V) if type(V) == "string" then return V end local r = {} for i, x in ipairs(V) do r[i] = E.text(x) end return table.concat(r, ";") end
local function cases(N) local c, r = F.cases(N), {} for i, s in ipairs(c.special) do r[i] = E.text(s.value) .. ":" .. (s.r and s.r.kind or "nil") end return c.generic.kind .. " " .. table.concat(r, " ") end
local function find(N, s) return vals(F.find(N, s, {}).values) end
P.define("line", "g_a", "(1,0,1)+r*(1,a,0)") P.define("plane", "E_a", "a*x+2y-a*z=3a+4") P.define("plane", "F", "x+y+z=3") P.define("plane", "H", "x-y=1")
P.define("line", "h", "(0,1,2)+s*(2,4,1)") P.define("line", "k", "(0,1,2)+s*(2,4,0)") P.define("plane", "G_a", "2x+2y+a*z=a+4")
O.define("A=(1,2,2), B_a=(a,2,1), u_a=(1,a,2), v_a=(a,1,1), w=(1,1,0)")
T.eq(cases { "g_a", "F" }, "intersecting -1:parallel") T.eq(cases { "g_a", "h" }, "skew 1:intersecting") T.eq(cases { "g_a", "k" }, "skew 2:parallel")
T.eq(cases { "g_a", "H" }, "intersecting 1:contained") T.eq(cases { "G_a", "F" }, "intersecting 2:identical") T.eq(cases { "G_a", "F", "H" }, "point 2:line") T.eq(cases { "B_a", "F" }, "off 0:on")
P.define("plane", "Z_a", "a*x+a^2*y=a") T.eq(cases { "Z_a", "H" }, "intersecting -1:identical 0:nil")
T.eq(find({ "g_a", "h" }, "orthogonal"), "-1/2") T.eq(find({ "u_a" }, "length=3"), "-2;2") T.eq(find({ "g_a", "F" }, "parallel"), "-1") T.eq(find({ "g_a", "F" }, "skew"), "") T.eq(find({ "g_a", "F" }, "intersecting"), "all")
T.eq(find({ "u_a", "w" }, "angle=90"), "-1") T.eq(find({ "u_a", "w" }, "angle=135"), "") T.eq(find({ "A", "B_a" }, "distance=1"), "1")
for _, x in ipairs(F.find({ "A", "E_a" }, "distance=1", {}).values) do T.ok(math.abs(E.value(E.subst(E.parse("(-4*a)^2-(2*a^2+4)"), { a = x }))) < 1e-9) end
-- gemeinsame Punkte
P.define("plane", "M_a", "x+y+z=a") P.define("plane", "N_a", "x+a*y+a^2*z=1") P.define("line", "k_a", "(a,1,0)+r*(1,1,1)") P.define("line", "m_a", "(0,0,a)+r*(1,a,0)") P.define("line", "e_a", "(1,2)+r*(2,a)")
for n, k in pairs { E_a = "line", M_a = "none", N_a = "point", g_a = "point", k_a = "none", m_a = "none", e_a = "point" } do T.eq(F.common(n, { name = "Q" }).kind, k) end
T.ok(F.common("M_a", {}).parallel) T.ok(F.common("k_a", {}).parallel) T.ok(not F.common("m_a", {}).parallel)
T.eq(F.carrier("g_a", { name = "Q" }).kind, "plane") T.eq(R.classify({ "g_a", "Q" }, true).kind, "contained") T.eq(F.carrier("m_a", {}).kind, "space")
-- Elemente
T.eq(F.member("E_a", "2"), "E_2") T.eq(F.member("E_a", "a=-1"), "E_m1") T.eq(F.member("E_a", "1/2"), "E_1d2") T.eq(P.nametex("E_m1"), "E_{-1}") T.eq(F.member("B_a", "3"), "B_3") T.eq(O.kind("B_3"), "point")
T.eq(P.show("E_2", nil, {}), "E_{2}\\colon\\,2x_{1}+2x_{2}-2x_{3}=10")
local function bad(f, ...) T.eq((O.guarded(f, ...)), nil) end
bad(F.member, "F", "2") bad(F.member, "Z_a", "0") bad(F.member, "E_a", "b=2") bad(F.member, "X9", "1") bad(F.find, { "g_a", "F" }, "quer", {}) bad(F.find, { "g_a", "F" }, "distance=1", {}) bad(F.find, { "u_a", "w" }, "angle=20", {})
P.define("plane", "Y", "a*x+b*y=1") bad(F.position, { "Y", "F" }, {}) bad(F.carrier, "e_a", {})
-- zufaellig: die Fallunterscheidung stimmt mit der Lage nach dem Einsetzen ueberein, die Rechenwege laufen
math.randomseed(6)
local function z() return tostring(math.random(-2, 2)) end
local function p() return math.random() < 0.4 and "(" .. z() .. "+" .. z() .. "*a)" or z() end
local function v() return "(" .. p() .. "," .. p() .. "," .. p() .. ")" end
local function make(k, n)
  repeat until O.guarded(P.define, k, n, k == "line" and v() .. "+r*" .. v() or p() .. "*x+" .. p() .. "*y+" .. p() .. "*z=" .. p())
end
local count = 0
for i = 1, 160 do
  local art = ({ { "line", "line" }, { "line", "plane" }, { "plane", "plane" }, { "plane", "plane", "plane" } })[i % 4 + 1]
  local N = {}
  for j, k in ipairs(art) do N[j] = "q" .. j .. "_a" make(k, N[j]) end
  if F.parameter(N) then
    local c, err = O.guarded(F.cases, N)
    if c then
      count = count + 1
      T.ok(F.position(N, {}).text)
      local special = {}
      for _, s in ipairs(c.special) do special[E.text(s.value)] = s.r and s.r.kind or "nil" end
      for _, x in ipairs { "-3", "-2", "-1", "0", "1", "2", "3", "1/2", "-1/2" } do
        local ok, M = true, {}
        for j, n in ipairs(N) do
          if F.parameter { n } then M[j] = O.guarded(F.member, n, x, "t" .. j) else M[j] = n end
          ok = ok and M[j] ~= nil
        end
        local kind = ok and R.classify(M).kind or "nil"
        T.eq(kind, special[E.text(E.parse(x))] or c.generic.kind, table.concat(N, ",") .. " a=" .. x)
      end
    else T.ok(err:find("nicht genau"), err) end
  end
end
T.ok(count > 100, "nur " .. count)
O.clear("E_2,E_m1,E_1d2")
for k in pairs(B.names) do B.names[k] = nil end
for k in pairs(P.flats) do P.flats[k] = nil end
