-- Rechnerzahlen und Kurven zum Gestalten
local T = ...
local F, M, Z = T.load("floating"), T.load("term"), T.load("freeform")
T.near(F.round(0.0123456, 3), 0.0123) T.near(F.round(2.345, 3), 2.35) T.near(F.round(-1234, 2), -1200)
local e = F.encode(1, 8, 23) T.eq(e.exponent, 127) T.eq(e.bits, ("0"):rep(23)) T.eq(F.encode(0.1, 8, 23).bits, "10011001100110011001101")
T.eq(F.encode(1e9, 5, 10).kind, "infinite") T.eq(F.encode(0, 5, 10).kind, "zero") T.near(F.encode(1 / 3, 8, 23).value, string.unpack("f", string.pack("f", 1 / 3)))
T.eq(#F.list(2, 3, -1, 2), 16) T.near(F.nearest(F.list(2, 3, -1, 2), 1.1).v, 1)
local function near(p, x, y, text) T.near(p[1], x, 1e-9, text) T.near(p[2], y, 1e-9, text) end
local d = 1e-3 for k, o in pairs(F.order) do
  if k ~= "second" then T.near(F.quotient[k](math.exp, 1, d), math.exp(1), 3 * d ^ math.min(o, 3), k) end
end
T.near(F.quotient.second(math.sin, 1, 1e-3), -math.sin(1), 1e-5) T.near(F.richardson(math.exp, 0, 0.5, "central", 4)[4][4], 1, 1e-10)
local s = F.sum({ 1000, 0.4, 0.4, 0.4 }, 4, false) T.near(s, 1000) T.ok(math.abs(F.sum({ 1000, 0.4, 0.4, 0.4 }, 4, true) - 1001.2) <= 0.3, "Kahan")
-- Hobby: Punkte liegen auf der Kurve, Quadrat ergibt fast einen Kreis
local H = Z.hobby({ { 1, 0 }, { 0, 1 }, { -1, 0 }, { 0, -1 } }, true) T.eq(#H, 4)
local m = Z.at(H[1], 0.5) T.near(math.sqrt(m[1] ^ 2 + m[2] ^ 2), 1, 1e-3) near(H[1][1], 1, 0) near(H[1][4], 0, 1)
local line = Z.smooth({ 1, 2, 3, 4 }, { 3, 5, 7, 9 }, 10) for i = 1, 4 do T.near(line[i], 2 * i + 1, 1e-9, "Geraden bleiben") end
local f = Z.smooth({ 1, 2, 3, 4 }, { 1, 5, 2, 8 }, 0) T.near(f[2], 5, 1e-9)
local c = Z.chaikin({ { 0, 0 }, { 4, 0 }, { 4, 4 } }, true) T.eq(#c, 6) near(c[1], 1, 0) near(c[2], 3, 0)
near(Z.surface({ { { 0, 0, 0 }, { 0, 1, 0 } }, { { 1, 0, 0 }, { 1, 1, 4 } } })(0.5, 0.5), 0.5, 0.5)
