local T = ...
local N = T.load("divisors")
local function l(t) return table.concat(t, " ") end
T.eq(l(N.primes(60)), "2 2 3 5") T.eq(l(N.primes(60, true)), "2 3 5") T.eq(l(N.primes(97)), "97") T.eq(l(N.primes(1)), "")
T.eq(l(N.divisors(12)), "1 2 3 4 6 12") T.eq(l(N.divisors(1)), "1")
T.eq(N.gcd { 12, 18 }, 6) T.eq(N.gcd { 12, 18, 27 }, 3) T.eq(N.lcm { 12, 18 }, 36) T.eq(N.lcm { 4, 6, 15 }, 60)
T.eq(N.lcm { 2 ^ 40 | 0, 3 ^ 25 | 0 }, nil, "ueber 2^53")
T.eq(N.power(N.factors(12)), "2^{2}\\cdot 3") T.eq(N.power(N.factors(1)), "1") T.eq(N.product { 2, 2, 3 }, "2\\cdot 2\\cdot 3")
local sum = 0
for _, d in ipairs(N.divisors(8128)) do sum = sum + d end
T.eq(sum, 2 * 8128, "vollkommene Zahl")
for n = 1, 200 do
  local p = 1
  for _, f in ipairs(N.factors(n)) do p = p * math.tointeger(f.p ^ f.e) end
  T.eq(p, n)
end
local c = N.cells { 12, 18 }
T.eq(l(c[1]), "2") T.eq(l(c[2]), "3") T.eq(l(c[3]), "2 3")
