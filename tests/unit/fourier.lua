local T = ...
local FT = T.load("fourier")
local n = 16
local re, im, a, b = {}, {}, {}, {}
for i = 1, n do a[i], b[i] = math.sin(i * i), math.cos(3 * i) re[i], im[i] = a[i], b[i] end
FT.fft(re, im)
local s, t = 0, 0
for i = 1, n do s = s + a[i] ^ 2 + b[i] ^ 2 t = t + re[i] ^ 2 + im[i] ^ 2 end
T.near(t / s, n, "Parseval")
for u = 0, n - 1 do
  local x, y = 0, 0
  for j = 0, n - 1 do local w = -2 * math.pi * u * j / n x = x + a[j + 1] * math.cos(w) - b[j + 1] * math.sin(w) y = y + a[j + 1] * math.sin(w) + b[j + 1] * math.cos(w) end
  T.near(re[u + 1], x, 1e-11) T.near(im[u + 1], y, 1e-11)
end
FT.fft(re, im, true) for i = 1, n do T.near(re[i], a[i], 1e-11) T.near(im[i], b[i], 1e-11) end
T.fails(function() return FT.fft({ 1, 2, 3 }, { 0, 0, 0 }) end)
local R, J, A = {}, {}, {} for i = 1, 64 do R[i], J[i] = math.sin(i), 0 A[i] = R[i] end
FT.fft2(R, J, 8) FT.fft2(R, J, 8, true) for i = 1, 64 do T.near(R[i], A[i], 1e-11) end
T.eq(FT.freq(1, 8), 0)
local g = FT.grating(3, 0.5) T.ok(math.abs(g[0]) > math.abs(g[1]) and math.abs(g[2]) < 1e-12, "Steg = Luecke: 2. Ordnung fehlt")
