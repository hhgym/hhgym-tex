local T = ...
local F, M, Q = T.load("factor"), T.load("multipoly"), T.load("rational")
local x, y, k = M.var("x"), M.var("y"), M.var("k")
local function product(c, L) local p = M.new(c) for _, f in ipairs(L) do p = p * f.p ^ f.m end return p end
local function check(p, factors, text)      -- factors: Zahl der verschiedenen Faktoren
  local c, L, complete = F.factor(p)
  T.ok(product(c, L) == p, (text or "") .. " Produkt") T.ok(complete ~= false, "vollstaendig") T.eq(#L, factors, text)
  return L
end
check(x ^ 2 - 1, 2) check(x ^ 2 + 1, 1) check(x ^ 2 - 2, 1) check(x ^ 4 + 4, 2, "Sophie Germain") check(x ^ 4 + 1, 1) check(6 * x ^ 2 + 5 * x + 1, 2) check(x ^ 4 - 10 * x ^ 2 + 1, 1, "Swinnerton-Dyer")
check(x ^ 12 - 1, 6, "Teiler von 12") check(x ^ 15 - 1, 4) check(x ^ 105 - 1, 8) check(Q.new(1, 2) * x ^ 2 - Q.new(1, 8), 2) check(M.new(12), 0)
local L = check((x - 1) ^ 3 * (x + 2) ^ 2 * (x ^ 2 + x + 1), 3)
for _, f in ipairs(L) do if f.p == x - 1 then T.eq(f.m, 3) elseif f.p == x + 2 then T.eq(f.m, 2) else T.eq(f.m, 1) end end
L = check(k ^ 3 - 3 * k + 2, 2, "Beispiel mit k") for _, f in ipairs(L) do T.eq(f.m, f.p == k - 1 and 2 or 1) end
check(x ^ 2 - y ^ 2, 2) check(x ^ 3 + y ^ 3, 2) check(x ^ 2 + y ^ 2, 1) check(x * y + x + y + 1, 2) check(x ^ 2 * y - y, 3) check((x ^ 2 + x * y + 1) * (y ^ 2 + x + 2), 2) check((x + y + k) ^ 2 * (x - k), 2)
local c, Z = F.squarefree((x + 1) ^ 2 * (x - 1) ^ 2 * x)
T.ok(product(c, Z) == (x + 1) ^ 2 * (x - 1) ^ 2 * x) T.eq(#Z, 2)
T.ok(F.sqrt((x + 2 * y) ^ 2) ^ 2 == (x + 2 * y) ^ 2) T.eq(F.sqrt(x ^ 2 + 1), nil) T.eq(F.sqrt(-x ^ 2), nil)
-- modulo p: x^p - x zerfaellt in lauter verschiedene Linearfaktoren, x^2+1 modulo 5 zerfaellt, modulo 7 nicht
local function count(A, p) local _, R = F.modular(A, p) return #R end
T.eq(count({ 0, -1, 0, 0, 0, 1 }, 5), 5) T.eq(count({ 1, 0, 1 }, 5), 2) T.eq(count({ 1, 0, 1 }, 7), 1) T.eq(count({ 1, 0, 0, 0, 1 }, 3), 2)
-- Verkettung
local D = F.decompose((x ^ 2 + x) ^ 3 + 2 * (x ^ 2 + x) + 1, "x")
T.ok(D and #D == 2) local g = D[#D] for i = #D - 1, 1, -1 do g = D[i]:subst("x", g) end T.ok(g == (x ^ 2 + x) ^ 3 + 2 * (x ^ 2 + x) + 1) T.eq(F.decompose(x ^ 5 + x + 1, "x"), nil)
-- zufaellige Produkte
local seed = 3
local function rnd(lo, hi) seed = (seed * 1103515245 + 12345) % 2147483648 return lo + seed // 65536 % (hi - lo + 1) end
for _ = 1, 12 do
  local a, b = x ^ 2 + rnd(-9, 9) * x + rnd(-9, 9), rnd(1, 5) * x ^ 3 + rnd(-9, 9) * x + rnd(1, 9)
  local c, L = F.factor(a * b)
  T.ok(product(c, L) == a * b and #L >= 2)
end
