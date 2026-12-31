-- Atome: Konfigurationen, Bohrsches Modell, Wellenlaengen beruehmter Linien (Literaturwerte in Luft)
local T = ...
local E, V = T.load("hhgym-atom-calc-elements"), T.load("hhgym-atom-calc-levels")
for z = 1, 118 do
  local n, m = 0, 0
  for _, x in ipairs(E.configuration(z)) do n = n + x.count end
  for _, c in ipairs(E.shells(E.configuration(z))) do m = m + c end
  T.eq(n, z, "Elektronen von Z=" .. z) T.eq(m, z, "Schalen von Z=" .. z)
end
local function shells(s) local x = E.species(s) return table.concat(E.shells(E.configuration(x.z, x.electrons)), ",") end
T.eq(shells("Na"), "2,8,1") T.eq(shells("Cl-"), "2,8,8") T.eq(shells("Cu"), "2,8,18,1") T.eq(shells("Fe3+"), "2,8,13")
T.eq(E.species("C-14").n, 8) T.eq(E.species("Ca-40 2+").electrons, 18)
T.near(V.bohr(1, 1, 1), -13.598, 1e-4, "Ionisierungsenergie von H")
T.near(V.air(V.wavelength(V.bohr(1, 3, 1) - V.bohr(1, 2, 1))), 656.28, 2e-5, "H-alpha")
for _, l in ipairs { { "sodium D", 1, 589.59 }, { "sodium D", 2, 589.00 }, { "HeNe laser", 1, 632.82 }, { "mercury green", 1, 546.07 }, { "aurora green", 1, 557.73 },
  { "aurora red", 1, 630.03 }, { "helium D3", 1, 587.56 }, { "coronium", 1, 530.29 } } do
  local F = V.line(l[1])
  T.near(V.air(V.wavelength(V.resolve(V.scheme(F.scheme), F.parts)[l[2]].dE)), l[3], 3e-5, l[1])
end
for _, n in ipairs(V.lines) do local F = V.line(n) T.ok(#V.resolve(V.scheme(F.scheme), F.parts) > 0, "Linie " .. n) end
local A = T.load("hhgym-atom")
A.load("molecules")
for s, z in pairs { H2 = 1, ["He2+"] = 0.5, N2 = 3, O2 = 2, ["O2+"] = 2.5, F2 = 1, NO = 2.5, CO = 3, HF = 1 } do T.near((A.bondorder(s)), z, 1e-9, "Bindungsordnung " .. s) end
T.near(A.diatomic("HCl").re, 127.46, 1e-3) T.near(A.diatomic("HCl").k, 516, 3e-3)
T.near(E.species("H-2").mass, 2.014102, 1e-6) T.near(E.species("C-14").mass, 14.003242, 1e-7) T.near(E.species("C").mass, 12, 1e-9)
