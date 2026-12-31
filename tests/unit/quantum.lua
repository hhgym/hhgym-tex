-- Quantenobjekte, Potentiale, Versuche (Literaturwerte und exakte Ergebnisse)
local T = ...
local Q = T.load("hhgym-quantum")
local function v(a, b) return tonumber(Q.raw(a, b)) end
T.near(v("electron, voltage=54 V", "wavelength"), 0.16690, 1e-3, "Davisson und Germer")
T.near(v("photon, wavelength=500 nm", "energy"), 2.47968, 1e-5)
T.near(v("electron", "rest energy"), 510998.95, 1e-6)
T.near(v("electron, speed=0.6c", "gamma"), 1.25, 1e-9)
T.near(v("electron, voltage=100 kV", "wavelength"), 0.0037014, 1e-4, "relativistisch")
T.near(v("well, width=1", "energy 1"), 0.376030, 1e-5) T.near(v("well", "energy 3") / v("well", "energy 1"), 9, 1e-9)
T.near(v("harmonic, quantum=0.5", "energy 2"), 1.25, 1e-6)
T.near(v("term, potential=20*x^2, range=-1.5:1.5", "energy 2>1"), 1.74583, 1e-4, "Parabel numerisch")
T.eq(v("dye, chain=5", "electrons"), 8)
for _, p in ipairs { 1, 5, 9, 21 } do T.ok(v("dye, chain=" .. p, "absorption") > 100, "Farbstoff " .. p) end
Q.load("photons,interferometer,qubits,entanglement,precision,statistics,bands")
T.near(Q.dirac(2, 3) - Q.dirac(2, 1), 10943, 2e-3, "Feinstruktur 2p, Dirac")
T.near(Q.comptonlength, 2.42631, 1e-5)
local a, b = Q.machzehnder(60, {}) T.near(a, 0.75, 1e-9) T.near(b, 0.25, 1e-9)
T.near((Q.machzehnder(60, { marker = "true" })), 0.5, 1e-9, "Weginformation")
T.eq(#Q.microstates("distinguishable", 2, 3), 9) T.eq(#Q.microstates("bosons", 2, 3), 6) T.eq(#Q.microstates("fermions", 2, 3), 3)
local E = function(x, y) return Q.bell("phi+", x, y) end
T.near(math.abs(E(0, 22.5) - E(0, 67.5)) + math.abs(E(45, 22.5) + E(45, 67.5)), 2 * math.sqrt(2), 1e-9, "CHSH")
