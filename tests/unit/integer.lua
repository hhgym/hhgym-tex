-- Vergleichswerte mit Python berechnet; dazu Rechengesetze mit festen Zufallszahlen
local T = ...
local I = T.load("integer")
local function s(a) return tostring(a) end
T.eq(s(I.new("-000123456789012345678901234567890")), "-123456789012345678901234567890")
T.eq(s(I.new("-0")), "0") T.eq(I.new("12a"), nil) T.eq(I.new(1.5), nil) T.eq(s(I.new(1e22)), "10000000000000000000000")
T.eq(s(I.new(math.mininteger)), "-9223372036854775808") T.eq(s(I.new(math.maxinteger)), "9223372036854775807")
T.eq(I.new("9223299999999999999"):small(), 9223299999999999999) T.eq(I.new("10000000000000000000"):small(), nil)
T.eq(s(I.new(2) ^ 200), "1606938044258990275541962092341162602522202993782792835301376")
T.eq(s(I.new(-7) // 2), "-4") T.eq(s(I.new(-7) % 2), "1") T.eq(s(I.new(7) // -2), "-4") T.eq(s(I.new(7) % -2), "-1")
T.eq(s(I.new(10) ^ 40 // (I.new(10) ^ 20 + 1)), "99999999999999999999")
T.eq(s(I.gcd(I.new(2) ^ 100 * 81, I.new(6) ^ 50)), s(I.new(2) ^ 50 * 81))
T.eq(s(I.lcm(I.new(10) ^ 20, I.new(15) ^ 20)), s(I.new(30) ^ 20))
T.eq(s(I.sqrt(I.new(2) * I.new(10) ^ 60)), "1414213562373095048801688724209")
T.eq(s(I.powmod(3, I.new(10) ^ 20, 1000007)), s(I.powmod(I.powmod(3, 10 ^ 10, 1000007), 10 ^ 10, 1000007)))
T.ok(I.isprime(I.new(2) ^ 127 - 1) and not I.isprime(I.new(2) ^ 129 - 1) and I.isprime(2) and not I.isprime(1) and not I.isprime(561))
T.ok(not I.isprime(I.new("3215031751")) and I.isprime(I.new("1000000000000000003")), "Pseudoprimzahl")
T.near(I.ratio(I.new(10) ^ 400, 3 * I.new(10) ^ 400), 1 / 3) T.near(I.ratio(-(I.new(10) ^ 30), 7) / 1e29, -10 / 7)
T.near(I.ratio(1, I.new(10) ^ 305) * 1e305, 1, 1e-12)
T.ok(I.new(3) < 4 and 2 < I.new(3) and I.new(-5) < I.new(-4) and I.new(5) == I.new("5") and I.new(-1) <= 0)
-- Rechengesetze, auch mit Bloecken nahe 0 und nahe der Basis (Korrekturschritt der Division)
local seed = 12345
local function rnd(n) seed = (seed * 1103515245 + 12345) % 2147483648 return seed // 65536 % n end
local function any(n)
  local L = {}
  for i = 1, n do local k = rnd(5) L[i] = k == 0 and "0000000" or k == 1 and "9999999" or k == 2 and "5000000" or ("%07d"):format(rnd(10000) * 1000 + rnd(1000)) end
  return I.new((rnd(2) == 0 and "-" or "") .. "1" .. table.concat(L))
end
local good, runs = 0, 3000
for _ = 1, runs do
  local a, b, c = any(rnd(9)), any(rnd(6)), any(rnd(4))
  local q, r = I.divmod(a, b)
  if q * b + r == a and r:abs() < b:abs() and r.sign * b.sign >= 0 and (a + b) - b == a and (a + b) * c == a * c + b * c
    and a * b // b == a and (a * b % b):iszero() and I.new(s(a)) == a and I.gcd(a * c, b * c) == I.gcd(a, b) * c:abs() then good = good + 1 end
end
T.eq(good, runs, "Rechengesetze")
for _ = 1, 500 do
  local a, b = rnd(32768) * 65536 - rnd(65536) * 9000, rnd(32768) - 16384
  if b ~= 0 and ((I.new(a) // b):small() ~= a // b or (I.new(a) % b):small() ~= a % b or (I.new(a) - b):small() ~= a - b) then T.ok(false, a .. " und " .. b) end
end
