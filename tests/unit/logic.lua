-- Aussagen und Mengenterme
local T = ...
local S, L = T.load("expr"), T.load("logic")
local N = { "A", "B", "C" }
local function codes(s, n) return S.codes(assert(S.parse(s, N)), n or 3) end
local function same(a, b, text) local x, y = codes(a), codes(b) for c = 0, 7 do T.eq(x[c] and true or false, y[c] and true or false, text) end end
same("A and (B or C)", "(A and B) or (A and C)", "distributiv") same("\\overline{A \\cup B}", "A^c \\cap B^c", "de Morgan")
same("A => B", "not A or B") same("A <=> B", "(A => B) and (B => A)") same("A \\setminus B", "A and not B") same("A xor B", "(A or B) and not (A and B)")
same("A nand B", "not (A and B)") same("A => B => C", "A => (B => C)")
T.eq(table.concat(S.variables("A and (C or B)"), ""), "ABC") T.fails(function() return (S.parse("A and", N)) end)
-- alle 256 Wahrheitstafeln mit drei Variablen: kuerzeste Formen haben dieselbe Tafel
for k = 0, 255 do
  local t, neg = {}, {} for c = 0, 7 do t[c] = k >> c & 1 == 1 neg[c] = not t[c] end
  local d, e = S.codes(L.dnf(L.minimize(t, {}, 3), 3), 3), S.codes(L.cnf(L.minimize(neg, {}, 3), 3), 3)
  local good = true for c = 0, 7 do good = good and (d[c] and true or false) == t[c] and (e[c] and true or false) == t[c] end
  T.ok(good, "Tafel " .. k)
end
T.eq(#L.minimize(codes("(A and B) or (A and not B)"), {}, 3), 1) T.eq(#L.canonical(codes("A and B"), 3), 2)
local names = { "S", "M", "P" }
local function st(s) return L.statement(s) end
T.ok(L.follows({ st "all M P", st "all S M" }, st "all S P", names), "Barbara")
T.ok(not L.follows({ st "all P M", st "all S M" }, st "all S P", names), "kein Schluss")
T.ok(not L.follows({ st "all M P", st "all M S" }, st "some S P", names, false), "Darapti ohne Existenz")
