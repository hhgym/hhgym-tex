local T = ...
local F, E = T.load("hhgym-solids-calc-formulas"), T.load("expression")
local pi, sqrt, tan = math.pi, math.sqrt, math.tan
local function value(s, what) local C, err = F[what](F.read(s), {}) T.ok(C, s .. ": " .. tostring(err)) return C and E.value(C.value) or 0 end
-- gegen unabhaengig aufgeschriebene Formeln: Volumen, Oberflaeche
local function ngon(n, a) return n * a * a / 4 / tan(pi / n) end
for _, g in ipairs {
  { "cube, a=3", 27, 54 }, { "cuboid, a=2.5, b=3, c=4", 30, 59 }, { "cylinder, r=3, h=5", 45 * pi, 48 * pi }, { "cylinder, d=6, h=5", 45 * pi, 48 * pi },
  { "cone, r=3, h=4", 12 * pi, 24 * pi }, { "cone, r=3, s=5", 12 * pi, 24 * pi }, { "cone, d=6, s=5", 12 * pi, 24 * pi }, { "sphere, r=2", 32 / 3 * pi, 16 * pi }, { "hemisphere, r=2", 16 / 3 * pi, 12 * pi },
  { "frustum, R=3, r=1, h=2", 26 / 3 * pi, pi * (10 + 4 * sqrt(8)) }, { "tube, R=3, r=2, h=5", 25 * pi, 60 * pi }, { "torus, R=3, r=1", 6 * pi ^ 2, 12 * pi ^ 2 },
  { "tetrahedron, a=3", 27 / 6 / sqrt(2), 9 * sqrt(3) }, { "octahedron, a=3", 27 * sqrt(2) / 3, 18 * sqrt(3) }, { "pyramid frustum, a=4, b=2, h=3", 28, 20 + 12 * sqrt(10) },
  { "prism, G=12, u=14, h=5", 60, 94 }, { "pyramid, a=6, h=4", 48, 96 }, { "pyramid, a=6, k=5", 48, 96 } } do
  T.near(value(g[1], "volume"), g[2], 1e-9) T.near(value(g[1], "surface"), g[3], 1e-9)
end
for _, n in ipairs { 3, 4, 5, 6, 8 } do
  T.near(value("prism, n=" .. n .. ", a=2, h=5", "volume"), ngon(n, 2) * 5, 1e-9) T.near(value("prism, n=" .. n .. ", a=2, h=5", "surface"), 2 * ngon(n, 2) + 10 * n, 1e-9)
  T.near(value("pyramid, n=" .. n .. ", a=2, h=5", "volume"), ngon(n, 2) * 5 / 3, 1e-9) T.near(value("pyramid, n=" .. n .. ", a=2, h=5", "surface"), ngon(n, 2) + n * sqrt(25 + 1 / tan(pi / n) ^ 2), 1e-9)
end
-- die Teile von faces ergeben zusammen die Oberflaeche
for k, K in pairs(F.kinds) do
  local given = { a = 4, b = 2, c = 3, h = 5, r = 2, R = 3 }
  local s, names, seen = k, {}, {}
  local f = K.V[2] .. K.O[2] .. (K.aux and "@a@h" or "")
  if k == "prism" or k == "pyramid" then f = "@a@h" elseif k ~= "pyramid frustum" and k ~= "tetrahedron" then f = K.V[2] .. K.O[2]:gsub("@s", "") end
  for x in f:gmatch("@(%a)") do if given[x] and not seen[x] then seen[x] = true s = s .. ", " .. x .. "=" .. given[x] end end
  for _, x in ipairs(K.faces) do names[#names + 1] = x[1] end
  T.near(value(s .. ", faces={" .. table.concat(names, ",") .. "}", "surface"), value(s, "surface"), 1e-9)
end
-- fehlende Masse kommen wieder heraus
for _, g in ipairs { { "cylinder, r=3, V=45pi", "volume", 5 }, { "cylinder, h=5, V=45pi", "volume", 3 }, { "sphere, V=36pi", "volume", 3 }, { "cone, r=3, V=12pi", "volume", 4 }, { "cube, V=10", "volume", 10 ^ (1 / 3) },
  { "cuboid, a=2, b=3, V=30", "volume", 5 }, { "pyramid, a=6, V=48", "volume", 4 }, { "cylinder, r=2, O=40pi", "surface", 8 }, { "cube, O=54", "surface", 3 }, { "cuboid, a=2, b=3, O=62", "surface", 5 }, { "cone, r=3, O=24pi", "surface", 5 } } do
  T.near(value(g[1], g[2]), g[3], 1e-9)
end
-- zusammengesetzt
T.near(value("cylinder, r=3, h=5 + cone, r=3, h=4", "volume"), 57 * pi, 1e-9) T.near(value("cuboid, a=4, b=4, c=2 - 2 cylinder, r=1, h=2", "volume"), 32 - 4 * pi, 1e-9)
T.near(value("cuboid, a=4, b=4, c=2 - 2 cylinder, r=1, h=2", "surface"), 64 + 4 * pi, 1e-9) T.near(value("cylinder, r=3, h=5, faces={bottom,side} + cone, r=3, h=4, faces=side", "surface"), 54 * pi, 1e-9)
T.near(value("cylinder, r=3, h=5 - cone, r=3, h=4", "surface"), 48 * pi - 9 * pi + 15 * pi, 1e-9)
for _, s in ipairs { "blob, a=2", "cylinder, x=3, h=1" } do T.eq(F.read(s), nil) end
for _, s in ipairs { "cylinder, r=3", "cone, r=5, s=3", "cylinder, r=-1, h=2", "cylinder, r=2, h=1, c=3", "prism, n=2, a=1, h=1" } do T.eq(F.volume(F.read(s), {}), nil) end
T.eq(F.surface(F.read("cylinder, r=3, O=pi"), {}), nil)
local C = F.volume(F.read("cylinder, r=3, h=5"), { unit = "cm" })
T.eq(C.exact, "45\\pi") T.eq(C.approx, "141{,}37")
