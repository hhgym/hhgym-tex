local T = ...
local O = T.load("hhgym-cartesian-calc-objects")
local P = T.load("hhgym-cartesian-calc-planes")
local B = T.load("hhgym-cartesian-calc-spheres")
local C = T.load("hhgym-cartesian-calc-construct")
local D = T.load("hhgym-cartesian-calc-bodies")
local E = T.load("hhgym-cas-expression")
local function txt(v) local r = {} for i, t in ipairs(v) do r[i] = E.text(E.new(t)) end return table.concat(r, ";") end
local function near(x, y, s) T.ok(math.abs(x - y) < 1e-7, s) end
local function solid(n, o, s, e, f, v)
  C.define("solid", n, o, s)
  local k = D.solids[n]
  T.eq(#k.V, e, n) T.eq(#k.F, f, n)
  if v then T.eq(E.text(E.new(D.volume(k))), v, n) end
  local seen, edges = {}, 0                -- Eulerscher Polyedersatz
  for _, g in ipairs(k.F) do for i, a in ipairs(g) do local b = g[i % #g + 1] local x = math.min(a, b) .. "-" .. math.max(a, b) if not seen[x] then seen[x] = 1 edges = edges + 1 else seen[x] = seen[x] + 1 end end end
  T.eq(#k.V - edges + #k.F, 2, n)
  for _, z in pairs(seen) do T.eq(z, 2, n) end
  return k
end
local function cut(k, f, n, area)
  C.define("polygon", "s", "section", k .. "," .. f)
  T.eq(#C.polygons.s.V, n, k .. " " .. f) if area then near(E.value(D.area(C.polygons.s)), area, k .. " " .. f) end
  local V, len = D.outline(C.polygons.s)
  for i, p in ipairs(V) do local q = V[i % #V + 1] near(math.sqrt((p[1] - q[1]) ^ 2 + (p[2] - q[2]) ^ 2), E.value(len[i])) end
end
O.define("A=(4,0,0),B=(4,4,0),C=(0,4,0),S=(2,2,6),u=(1,1,3)") P.define("plane", "E", "x+y+z=6")
local p = solid("P", "pyramid", "A,B,C,O,S", 5, 5, "32") T.eq(table.concat(p.names, ""), "ABCOS")
cut("P", "E", 5, 34 * math.sqrt(3) / 5) cut("P", "z=3", 4, 4) cut("P", "x1x2", 4, 16) cut("P", "x=2", 3, 12)
solid("W", "cube=4,names={P1,P2,P3}", "O", 8, 6, "64") T.eq(txt(O.vector("P3")), "4;4;0")
cut("W", "E", 6, 12 * math.sqrt(3)) cut("W", "x+y+z=4", 3, 8 * math.sqrt(3)) cut("W", "x=4", 4, 16) cut("W", "x+y=4", 4, 16 * math.sqrt(2)) cut("W", "x+y+z=8", 3, 8 * math.sqrt(3))
solid("Q", "cuboid", "O,(1,2,3)", 8, 6, "6") solid("Q", "parallelepiped", "O,A,C,u", 8, 6, "48") solid("Q", "prism=u", "O,A,B", 6, 5, "24") solid("Q", "prism=3", "O,A,B", 6, 5, "24")
solid("H", "hull", "O,A,B,C,S,(2,2,1),(2,2,0)", 5, 5, "32") solid("H", "hull", "(2,2,0),(2,2,4),(2,0,2),(2,4,2),(0,2,2),(4,2,2)", 6, 8, "32/3")
-- Teile ergaenzen sich zum Ganzen
for _, w in ipairs { "E", "x+y+z=4", "z=1", "x-2y+z=1" } do
  C.define("solid", "U", "above={" .. w .. "}", "W") C.define("solid", "V", "below={" .. w .. "}", "W")
  near(E.value(D.volume(D.solids.U)) + E.value(D.volume(D.solids.V)), 64, w)
end
solid("Q", "scale=2", "P,O", 5, 5, "256") solid("Q", "rotation=60", "P,x3", 5, 5, "32") solid("Q", "reflection", "P,E", 5, 5, "32") solid("Q", "translation", "P,u", 5, 5, "32")
-- nicht konvex: zwei Teile
C.define("solid", "L", "prism=3", "O,A,(4,1,0),(1,1,0),(1,4,0),C") T.eq(D.convex(D.solids.L), false) T.eq(#D.section(D.solids.L, P.make("plane", "x+y=3")), 2) T.eq(#D.section(D.solids.L, P.make("plane", "x+y=1")), 1)
-- rund
solid("Z", "cylinder=2", "O,(0,0,5)", 144, 74) T.eq(E.text(D.volume(D.solids.Z)), "20*pi") solid("K", "cone=2", "O,(0,0,6)", 73, 73) T.eq(txt(D.centroid(D.solids.K)), "0;0;3/2")
solid("K1", "below={z=3}", "K", 144, 74)
-- Schwerpunkt, Umkugel, Inkugel
C.define("point", "M", "centroid", "P") T.eq(txt(O.vector("M")), "2;2;3/2")
C.define("sphere", "R", "circumscribed", "W") T.eq(E.text(B.balls.R.r2), "12") C.define("sphere", "R", "inscribed", "W") T.eq(E.text(B.balls.R.r2), "4")
C.define("sphere", "R", "inscribed", "P") near(E.value(B.balls.R.r2), ((2 * math.sqrt(10) - 2) / 3) ^ 2)
local function bad(...) T.eq((O.guarded(C.define, ...)), nil) end
bad("solid", "X", "pyramid", "A,B,C,O") bad("solid", "X", "cuboid", "O,A") bad("solid", "X", "prism=0", "O,A,B") bad("polygon", "s", "section", "P,z=9") bad("solid", "X", "above=E", "L") bad("sphere", "R", "circumscribed", "L") bad("solid", "X", "hull", "O,A,B,C") bad("point", "M", "centroid", "L") bad("sphere", "R", "circumscribed", "Z")
