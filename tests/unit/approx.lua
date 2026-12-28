local T = ...
local A, M = T.load("approx"), T.load("term")
local f = 1
local c = A.series(M.parse("exp(x)"), 0, 8) for k = 0, 8 do f = k > 0 and f * k or 1 T.near(c[k + 1], 1 / f, "exp") end
c = A.series(M.parse("1/(1-x)"), 0, 6) for k = 1, 7 do T.near(c[k], 1) end
c = A.series(M.parse("ln(x)"), 1, 4) for k, w in ipairs { 0, 1, -1 / 2, 1 / 3, -1 / 4 } do T.near(c[k], w, "ln um 1") end
T.near(A.poly({ 1, 2, 3 }, 2), 17)
local p, q = A.pade(A.series(M.parse("exp(x)"), 0, 4), 2, 2) T.near(p[2], 0.5) T.near(p[3], 1 / 12) T.near(q[2], -0.5) T.near(q[3], 1 / 12)
local h = A.chebyshev(math.exp, -1, 1, 12) T.near(A.clenshaw(h, -1, 1, 0.3), math.exp(0.3), 1e-11)
local S, K = A.cordic(0.6, 40) local e = S[#S] local k = K if not k then k = 1 for i = 0, 39 do k = k / math.sqrt(1 + 4.0 ^ -i) end end
T.near(math.atan(e.y, e.x), 0.6, 1e-9)
for name, m in pairs(A.constant) do T.near(m.f(20), m.of == "pi" and math.pi or math.exp(1), 0.1, name) end
local P = A.power(3, 13) T.near(P[#P].result, 1594323) P = A.power(3, 200, 50) T.near(P[#P].result, 1)
local x = {} for i = 1, 8 do x[i] = { math.sin(i), math.cos(2 * i) } end
local F = A.fft(x) local top = F[3]
for u = 0, 7 do local re, im = 0, 0 for j = 0, 7 do local w = -2 * math.pi * u * j / 8 local co, si = math.cos(w), math.sin(w) re = re + x[j + 1][1] * co - x[j + 1][2] * si im = im + x[j + 1][1] * si + x[j + 1][2] * co end
  T.near(top[u + 1][1], re, "FFT") T.near(top[u + 1][2], im) end
