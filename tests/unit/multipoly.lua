local T = ...
local M, Q = T.load("multipoly"), T.load("rational")
local x, y, z = M.var("x"), M.var("y"), M.var("z")
local function same(a, b, text) T.ok(a and b and a == b, text) end
local seed = 7
local function rnd(lo, hi) seed = (seed * 1103515245 + 12345) % 2147483648 return lo + seed // 65536 % (hi - lo + 1) end
local function random(d) local p = M.new(0) for i = 0, d do for j = 0, d - i do p = p + rnd(-4, 4) * x ^ i * y ^ j end end return p end

same((x + y) ^ 2, x ^ 2 + 2 * x * y + y ^ 2) same((x + y) * (x - y), x ^ 2 - y ^ 2) T.ok((x - x):iszero()) T.eq((M.new(3) + 2):const(), Q.new(5)) T.eq(x:const(), nil)
T.eq((x ^ 2 * y + 1):degree("x"), 2) T.eq((x ^ 2 * y + 1):total(), 3) T.eq(table.concat((z * x + y):vars(), ","), "x,y,z")
local C, n = (x ^ 2 * y + 3 * x + y):coeffs("x")
T.eq(n, 2) same(C[2], y) same(C[1], M.new(3)) same(C[0], y) same(M.fromcoeffs(C, "x"), x ^ 2 * y + 3 * x + y)
same((x ^ 3 * y):diff("x"), 3 * x ^ 2 * y) same((x ^ 2 + y):subst("x", y + 1), y ^ 2 + 3 * y + 1) T.near((x ^ 2 * y):eval { x = 3, y = 0.5 }, 4.5)
same(M.divide(x ^ 3 - y ^ 3, x - y), x ^ 2 + x * y + y ^ 2) T.eq(M.divide(x ^ 2 + 1, x + 1), nil)
same(M.gcd(x ^ 2 - 1, x ^ 2 - 2 * x + 1), x - 1) same(M.gcd(x + 1, y + 1), M.new(1)) same(M.gcd(x ^ 2 * y, x * y ^ 2), x * y)
local c, r = (Q.new(2, 3) * x - Q.new(4, 9)):primitive()
same(r, 3 * x - 2) T.eq(c, Q.new(2, 9))
-- Resultante: 0 genau bei gemeinsamer Nullstelle; res(x-a, g) = g(a)
T.ok(M.resultant(x ^ 2 - 1, x - 1, "x"):iszero()) same(M.resultant(x - y, x ^ 2 + x + 1, "x"), y ^ 2 + y + 1)
same(M.resultant(x ^ 2 + z * x + y, 2 * x + z, "x"), 4 * y - z ^ 2, "Diskriminante")
-- Rechengesetze an zufaelligen Polynomen
for _ = 1, 25 do
  local a, b, g = random(2), random(2), random(1)
  same((a + b) * g, a * g + b * g) same(a * b, b * a)
  same((a * b):diff("x"), a:diff("x") * b + a * b:diff("x"), "Produktregel")
  if not g:iszero() and not a:iszero() and not b:iszero() then
    same(M.divide(a * g, g), a)
    local d = M.gcd(a * g, b * g)
    T.ok(M.divide(d, (select(2, g:primitive()))) and M.divide(a * g, d) and M.divide(b * g, d), "ggT")
  end
end
