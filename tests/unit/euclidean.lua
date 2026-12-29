-- euklidischer Algorithmus und Kettenbrueche
local T = ...
local E = T.load("euclidean")
local gcd = T.load("real").gcd
for a = 1, 40 do for b = 1, 40 do
  local g, s, t = E.bezout(a, b)
  T.eq(g, gcd(a, b)) T.eq(s * a + t * b, g, "Bezout")
  local area = 0 for _, q in ipairs(E.squares(a, b)) do area = area + q.size ^ 2 end
  T.near(area, a * b, "Quadrate fuellen das Rechteck")
  local C = E.convergents(E.fraction(a, b)) local c = C[#C]
  T.eq(c.p * b, c.q * a, "Kettenbruch")
end end
local L, g = E.steps(48, 18) T.eq(#L, 3) T.eq(g, 6) T.eq(L[1].q, 2) T.eq(L[2].r, 6)
local tab, last = E.table(240, 46) T.eq(last.r, 2) T.eq(last.s * 240 + last.t * 46, 2)
local n1, n2, n3 = E.count(48, 18) T.eq(n1, 6) T.eq(n2, 3) T.eq(n3, 5) T.eq(#E.subtractions(48, 18), 6)
T.eq(table.concat(E.root(7, 9), " "), "2 1 1 1 4 1 1 1 4") T.eq(select(2, E.root(7, 5)), 4) T.eq(select(2, E.root(9, 5)), 0)
T.eq(table.concat(E.real(math.pi, 5), " "), "3 7 15 1 292")
local C = E.convergents({ 3, 7, 15, 1 }) T.eq(C[2].p .. "/" .. C[2].q, "22/7") T.eq(C[4].p .. "/" .. C[4].q, "355/113")
