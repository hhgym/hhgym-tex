local T = ...
local R = T.load("real")
T.ok(R.finite(0) and R.finite(-1e308), "endlich")
T.ok(not R.finite(1 / 0) and not R.finite(-1 / 0) and not R.finite(0 / 0) and not R.finite("1") and not R.finite(nil), "nicht endlich")
T.eq(R.sign(-3), -1) T.eq(R.sign(0), 0) T.eq(R.sign(0.1), 1)
T.eq(R.clamp(1.5), 1) T.eq(R.clamp(-7), -1) T.eq(R.clamp(0.3), 0.3) T.eq(R.clamp(7, 2, 5), 5) T.eq(R.clamp(1, 2, 5), 2)
for _, x in ipairs { -30, -2.5, -0.1, 0, 0.3, 1, 4 } do
  T.near(R.cosh(x) ^ 2 - R.sinh(x) ^ 2, 1, math.abs(x) > 10 and 1e13 or 1e-11, "cosh^2-sinh^2 bei " .. x)
  T.near(R.tanh(x), R.sinh(x) / R.cosh(x), "tanh bei " .. x)
  T.near(R.asinh(R.sinh(x)), x, 1e-12, "asinh bei " .. x)
end
for _, x in ipairs { 0.3, 1, 4 } do T.near(R.acosh(R.cosh(x)), x, 1e-12, "acosh") T.near(R.atanh(R.tanh(x)), x, 1e-12, "atanh") end
T.eq(R.tanh(1000), 1) T.eq(R.tanh(-1000), -1) T.eq(R.acosh(1 - 1e-16), 0) T.eq(R.atanh(1), math.huge) T.eq(R.atanh(-1), -math.huge)
for a = -12, 12 do for b = -12, 12 do
  local g = R.gcd(a, b)
  if a ~= 0 or b ~= 0 then T.ok(g > 0 and a % g == 0 and b % g == 0, "ggT teilt " .. a .. ", " .. b) end
  T.eq(g * R.lcm(a, b), math.abs(a * b), "ggT mal kgV " .. a .. ", " .. b)
end end
T.eq(R.gcd(48, 18), 6) T.eq(R.lcm(4, 6), 12) T.eq(math.type(R.gcd(48, 18)), "integer")
T.eq(R.factorial(0), 1.0) T.eq(R.factorial(5), 120.0) T.near(R.factorial(25), 1.5511210043330986e25)
T.eq(R.ones(0), 0) T.eq(R.ones(255), 8) T.eq(R.ones(2 ^ 40 | 5), 3)
