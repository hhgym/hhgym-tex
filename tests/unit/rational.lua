local T = ...
local Q = T.load("rational")
local function s(a) return a.x and "~" .. a.x or a.n .. "/" .. a.d end
T.eq(s(Q.new(3, 6)), "1/2")
T.eq(s(Q.new(3, -6)), "-1/2", "Nenner positiv")
T.eq(s(Q.new(0, 5)), "0/1")
T.eq(s(Q.new(1, 2) + Q.new(1, 3)), "5/6")
T.eq(s(Q.new(1, 2) - Q.new(1, 3)), "1/6")
T.eq(s(Q.new(2, 3) * Q.new(9, 4)), "3/2")
T.eq(s(Q.new(2, 3) / Q.new(-4, 9)), "-3/2")
T.eq(s(Q.new(1, 2) + 1), "3/2", "mit Zahl mischbar")
T.eq(s(1 - Q.new(1, 4)), "3/4")
T.eq(s(-Q.new(1, 4)), "-1/4")
T.eq(s(Q.new(2, 3) ^ 3), "8/27")
T.ok(Q.new(1, 3) < Q.new(1, 2))
T.ok(Q.new(2, 4) == Q.new(1, 2))
T.ok(Q.new(-1, 2) <= Q.new(-1, 2))
T.eq(Q.cmp(Q.new(1, 3), Q.new(1, 4)), 1)
T.eq(Q.gcd(84, 36), 12)
T.near(Q.value(Q.new(1, 8)), 0.125)
T.ok(Q.exact(Q.new(1, 3)))
T.ok(Q.iszero(Q.new(1, 3) - Q.new(2, 6)))
-- 1/1 - 1/2 + 1/3 ... exakt
local h = Q.new(0)
for k = 1, 20 do h = h + Q.new(1, k) end
T.eq(s(h), "55835135/15519504", "H_20")
for text, want in pairs { ["2/4"] = "1/2", ["12.5\\%"] = "1/8", ["0.125"] = "1/8", ["7"] = "7/1", ["\\frac{1}{2}"] = "1/2",
  ["1-0.2"] = "4/5", ["2/3*0.5"] = "1/3", ["-3/9"] = "-1/3" } do
  local q = Q.parse(text)
  T.eq(q and s(q), want, "parse " .. text)
end
T.eq(select(2, Q.parse("2/4")), "fraction")
T.eq(select(2, Q.parse("0.125")), "decimal")
T.eq(select(2, Q.parse("12.5\\%")), "percent")
T.eq(Q.parse("abc"), nil)
-- groesser als 64 Bit: genau weiter, und wieder klein, sobald es passt
local big = Q.new(1)
for k = 1, 25 do big = big * Q.new(k) end
T.near(Q.value(big) / 15511210043330985984000000, 1, "25!")
T.eq(tostring(big), "15511210043330985984000000") T.ok(not Q.exact(big) and Q.precise(big))
for k = 25, 4, -1 do big = big / k end
T.eq(s(big), "6/1", "25!/25!*3!")
h = Q.new(0)
for k = 1, 60 do h = h + Q.new(1, k) end
T.eq(tostring(h), "15117092380124150817026911/3230237388259077233637600", "H_60 (Python)")
for k = 60, 2, -1 do h = h - Q.new(1, k) end
T.eq(s(h), "1/1", "H_60 zurueck")
T.ok(Q.new(1, 3) ^ 60 > 0 and Q.new(1, 3) ^ 60 < Q.new(1, 3) ^ 59 and not Q.iszero(Q.new(1, 10) ^ 40), "kleine Brueche sind nicht 0")
T.ok(Q.new(10) ^ 30 + 1 ~= Q.new(10) ^ 30 and Q.new(10) ^ 30 == Q.new(10) ^ 30)
T.eq(s(Q.new(2, 3) ^ -2), "9/4") T.eq(Q.new(0) ^ -1, nil) T.eq(Q.new(1) / 0, nil)
T.eq(s(Q.floor(Q.new(-7, 2))), "-4/1") T.eq(tostring(Q.floor(Q.new(10) ^ 30 / 7)), "142857142857142857142857142857")
T.eq(tostring(Q.parse("12345678901234567890.5")), "24691357802469135781/2") T.eq(tostring(Q.parse("100000000000000000000/3")), "100000000000000000000/3")
T.eq(tostring(-(Q.new(10) ^ 20)), "-100000000000000000000")
T.ok(not Q.precise(Q.new(10) ^ 1000), "ueber Q.maxdigits gerundet") T.ok(not Q.precise(Q.float(0.5) + 1))
-- Rechengesetze mit grossen Bruechen, Ergebnisse gekuerzt
local I = T.load("integer")
local good = 0
for k = 1, 60 do
  local a, b, c = Q.new(I.new(7) ^ k * 30 + k, I.new(6) ^ (k + 9)), Q.new(-(I.new(10) ^ k) - 7, I.new(15) ^ k + 3), Q.new(k - 30, I.new(3) ^ (2 * k))
  local function cut(q) local n, d = Q.parts(q) return d > 0 and I.gcd(n, d):small() == 1 end
  local p, q, r = a + b, a * b, a * c
  if p - b == a and q / b == a and (a + b) * c == r + b * c and cut(p) and cut(q) and cut(r) and cut(a / b) and cut(p * c) then good = good + 1 end
end
T.eq(good, 60, "Rechengesetze")
