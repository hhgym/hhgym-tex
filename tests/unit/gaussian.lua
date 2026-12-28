local T = ...
local G = T.load("gaussian")
local function is(text, x, y, exact)
  local z, err = G.parse(text)
  if not T.ok(z, "parse " .. text .. " " .. tostring(err)) then return end
  local a, b = G.xy(z)
  T.near(a, x, text .. " re") T.near(b, y, text .. " im")
  if exact ~= nil then T.eq(G.exact(z), exact, text .. " genau") end
end
local r2, r3 = math.sqrt(2), math.sqrt(3)
is("3+4i", 3, 4, true)
is("1/(1+i)", 0.5, -0.5, true)
is("(1-i)^3", -2, -2, true)
is("5 cis 30", 5 * r3 / 2, 2.5, true)
is("2e^(i*pi/3)", 1, r3, true)
is("sqrt(2)(1+i)", r2, r2, true)
is("conj(2-3i)", 2, 3, true)
is("abs(3+4i)", 5, 0, true)
is("i^2", -1, 0, true)
local R = G.real
T.near(G.rvalue(G.rsqrt(R(8))), 2 * r2)
T.eq(G.rtex(G.rsqrt(R(8)), {}), "2\\sqrt{2}")
T.ok(G.rexact(G.rmul(G.rsqrt(R(2)), G.rsqrt(R(8)))))
T.near(G.rvalue(G.rmul(G.rsqrt(R(2)), G.rsqrt(R(8)))), 4)
for w = 0, 360, 15 do
  T.near(G.rvalue(G.cosd(R(w))), math.cos(math.rad(w)), "cos " .. w)
  T.near(G.rvalue(G.sind(R(w))), math.sin(math.rad(w)), "sin " .. w)
  T.ok(G.rexact(G.cosd(R(w))), "cos genau " .. w)
end
-- 1/(1+sqrt 2) = sqrt 2 - 1
local q = G.rdiv(R(1), G.radd(R(1), G.rsqrt(R(2))))
T.near(G.rvalue(q), r2 - 1) T.ok(G.rexact(q), "Nenner rational gemacht")
T.eq(G.rdiv(R(1), R(0)), nil)
local z, w = G.new(R(2), R(-1)), G.new(R(-3), R(5))
local x, y = G.xy(G.mul(G.div(z, w), w))
T.near(x, 2) T.near(y, -1)
T.eq(G.div(z, G.new(0, 0)), nil)
local r, deg = G.polar(G.new(-1, 1))
T.near(G.rvalue(r), r2) T.near(G.rvalue(deg), 135)
T.eq((select(2, G.polar(G.new(0, 0)))), nil)
-- Zwischenergebnisse ueber 64 Bit bleiben genau
local Q = T.load("rational")
local z, w = G.new(Q.new(3, 7), Q.new(5, 11)), G.new(1)
for _ = 1, 25 do w = G.mul(w, z) end
T.ok(not G.exact(w), "zu gross fuer die Anzeige")
for _ = 1, 24 do w = G.div(w, z) end
T.ok(G.exact(w) and G.rational(w.re) == Q.new(3, 7) and G.rational(w.im) == Q.new(5, 11), "z^25 / z^24")
