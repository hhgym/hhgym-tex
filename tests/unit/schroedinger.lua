local T = ...
local S = T.load("schroedinger")
local pi, exp = math.pi, math.exp
-- Kasten: E = a (n pi / L)^2; Oszillator -u'' + x^2 u: E = 2n - 1
for i, s in ipairs(S.states(function() return 0 end, 0, 2, 0.5, 4, 1500)) do
  T.near(s.E, 0.5 * (i * pi / 2) ^ 2, 1e-5, "Kasten " .. i)
  T.near(math.abs(s.psi(0.3)), math.abs(math.sin(i * pi * 0.15)), 1e-5, "Zustand " .. i)
end
for i, s in ipairs(S.states(function(x) return x * x end, -8, 8, 1, 5, 2000)) do T.near(s.E, 2 * i - 1, 1e-4, "Oszillator " .. i) end
-- Doppeltopf: enges Paar, orthogonal
local D = S.states(function(x) return math.abs(math.abs(x) - 1.5) < 1 and 0 or 40 end, -4, 4, 1, 2, 800)
local z = 0
for i = 1, 799 do z = z + D[1].u[i] * D[2].u[i] * 0.01 end
T.near(z, 0, 1e-8, "orthogonal") T.ok(D[2].E > D[1].E and D[2].E - D[1].E < 0.01, "Aufspaltung")
-- Barriere: T = 1/(1 + V^2 sinh^2(kd) / (4E(V-E))), Stufe: R = ((k1-k2)/(k1+k2))^2, T + R = 1
local s1 = (exp(1) - exp(-1)) / 2
local t, r, u = S.transfer({ { V = 0 }, { x = 0, V = 2 }, { x = 1, V = 0 } }, 1, 1)
T.near(t, 1 / (1 + s1 ^ 2), 1e-12, "Tunneln") T.near(t + r, 1, 1e-12, "T + R")
for _, x in ipairs { 0, 1 } do
  local a, b = u(x - 1e-9) local c, d = u(x + 1e-9)
  T.near(a, c, 1e-7, "stetig") T.near(b, d, 1e-7, "stetig")
end
t, r = S.transfer({ { V = 0 }, { x = 0, V = 3 } }, 4, 1)
T.near(r, 1 / 9, 1e-12, "Stufe") T.near(t, 8 / 9, 1e-12, "Stufe")
t, r = S.transfer({ { V = 0 }, { x = 0, V = 5 } }, 4, 1)
T.near(r, 1, 1e-12, "Totalreflexion") T.eq(t, 0)
-- freies Paket exp(-x^2/4 + 3ix), b = 1: Mitte 2 b k t = 6, Varianz 1 + t^2
local re, im, V, h = {}, {}, {}, 0.05
for i = 1, 800 do local x = (i - 400) * h local g = exp(-x * x / 4) re[i], im[i], V[i] = g * math.cos(3 * x), g * math.sin(3 * x), 0 end
S.evolve(re, im, V, h, 0.002, 1, 500)
local n, m, v = 0, 0, 0
for i = 1, 800 do local p, x = (re[i] ^ 2 + im[i] ^ 2) * h, (i - 400) * h n, m, v = n + p, m + p * x, v + p * x * x end
T.near(n, math.sqrt(2 * pi), 1e-9, "Norm") T.near(m / n, 6, 2e-2, "Mitte") T.near(v / n - (m / n) ^ 2, 2, 2e-2, "Breite")
