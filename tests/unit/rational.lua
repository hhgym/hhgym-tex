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
-- Ueberlauf: heute Gleitkommazahl, der Wert muss trotzdem stimmen
local big = Q.new(1)
for k = 1, 25 do big = big * Q.new(k) end
T.near(Q.value(big) / 15511210043330985984000000, 1, "25!")
