local T = ...
local C = T.load("combinatorics")
T.eq(C.factorial(0), "1") T.eq(C.factorial(5), "120") T.eq(C.factorial(30), "265252859812191058636308480000000")
T.eq(C.binomial(49, 6), "13983816") T.eq(C.binomial(100, 50), "100891344545564193334812497256") T.eq(C.binomial(3, 5), "0")
T.eq(C.power(2, 100), "1267650600228229401496703205376") T.eq(C.falling(10, 3), "720")
T.eq(C.arrangements { 3, 2, 1 }, "60") T.eq(C.product { 6, 6, 2 }, "72")
T.eq(C.count(4, 2, true, true), "16") T.eq(C.count(4, 2, true, false), "12")
T.eq(C.count(4, 2, false, true), "10") T.eq(C.count(4, 2, false, false), "6")
T.near(C.factorial(20):number(), 2432902008176640000)
for _, o in ipairs { true, false } do for _, r in ipairs { true, false } do
  T.eq(#C.list({ "a", "b", "c", "d" }, 3, o, r), C.count(4, 3, o, r), "Zahl der Listen")
end end
T.eq(select(2, C.list({ 1, 2, 3 }, 3, true, true, 5)), "true", "abgeschnitten")
for n = 1, 12 do -- Pascal
  T.near(C.binomial(n, 4):number(), C.binomial(n - 1, 4):number() + C.binomial(n - 1, 3):number())
end
T.fails(function() return C.factorial(-1) end)

-- Vergleich mit vollstaendiger Aufzaehlung
local function all(n, k)                       -- alle k-Tupel aus 1..n
  local I = {} for i = 1, n do I[i] = i end
  return (C.list(I, k, true, true, 1e6))
end
T.eq(#C.words({ 3, 2, 1 }), 60) T.eq(C.letters("KAFFEE")[3][2], 2)
-- Stellen: gerade dreistellige Zahlen mit verschiedenen Ziffern, auch mit beliebigen Mengen
do
  local d, d0, e = {}, { 0 }, { 0, 2, 4, 6, 8 }
  for i = 1, 9 do d[i] = i d0[i + 1] = i end
  local v, L = C.positions({ d, d0, e }, false, 3)
  T.eq(v, 328) T.eq(#L, 2, "zwei Faelle")
  T.eq(C.positions({ d, d0, e }, true), 450)
  for _, S in ipairs { { { 1, 2, 3 }, { 2, 3, 4 }, { 3, 4, 5 } }, { { 1, 2 }, { 1, 2, 3, 4 }, { 4, 5 } }, { { 1, 2, 3 }, { 1, 2, 3 }, { 1, 2, 3, 4 }, { 1, 4 } } } do
    for first = 1, 3 do
      local n = 0
      for _, a in ipairs(S[1]) do for _, b in ipairs(S[2]) do for _, c in ipairs(S[3]) do for _, f in ipairs(S[4] or { 99 }) do
        if a ~= b and a ~= c and b ~= c and a ~= f and b ~= f and c ~= f then n = n + 1 end
      end end end end
      local v1, L1 = C.positions(S, false, first)
      local sum = 0
      for _, c in ipairs(L1) do local p = 1 for _, k in ipairs(c.counts) do p = p * k end sum = sum + p end
      T.eq(v1, n, "Stellen") T.eq(sum, n, "Summe der Faelle")
    end
  end
end
-- Wege
T.eq((C.paths { to = { 4, 3 } }), 35) T.eq((C.paths { to = { 4, 3 }, through = { { 2, 1 } } }), 18) T.eq((C.paths { to = { 4, 3 }, blocked = { { 2, 1 } } }), 17)
T.eq((C.paths { to = { 4, 3 }, through = { { 1, 1 }, { 3, 2 } } }), 2 * 3 * 2) T.eq((C.paths { to = { 4, 3 }, through = { { 1, 2 }, { 3, 1 } } }), 0)
for n = 0, 6 do
  local D, F = 0, 0
  for _, p in ipairs(all(n, n)) do
    local seen, perm, fix = {}, true, false
    for i, x in ipairs(p) do if seen[x] then perm = false end seen[x] = true if x == i then fix = true end end
    if perm then F = F + 1 if not fix then D = D + 1 end end
  end
  T.eq(C.derangements(n), D, "fixpunktfrei") T.eq(C.factorial(n), F)
  T.eq(C.bell(n), #C.blocks(n), "Bell") T.eq(C.catalan(n), #C.dyck(n), "Catalan") T.eq(C.partitions(n), #C.parts(n), "Partitionen")
  local cyc = 0
  for k = 0, n do
    T.eq(C.stirling(n, k), #C.blocks(n, k), "Stirling") T.eq(C.partitions(n, k), #C.parts(n, k), "Partitionen")
    cyc = cyc + C.cycles(n, k):number()
  end
  T.eq(C.factorial(n), cyc, "Zyklen")
end
T.eq(C.cycles(4, 2), 11) T.eq(C.fibonacci(10), 55) T.eq(C.bell(25), "4638590332229999353") T.eq(C.partitions(100), "190569292")
-- zwoelf Verteilungen: k Kugeln auf n Faecher, gleichwertige Verteilungen zusammengefasst
for k = 1, 4 do for n = 1, 4 do
  for _, balls in ipairs { true, false } do for _, bins in ipairs { true, false } do for _, rule in ipairs { "any", "most", "least" } do
    local seen, c = {}, 0
    for _, f in ipairs(all(n, k)) do
      local B = {}
      for i = 1, n do B[i] = "" end
      for b, i in ipairs(f) do B[i] = B[i] .. (balls and b or "x") end
      local ok = true
      for i = 1, n do if rule == "most" and #B[i] > 1 or rule == "least" and #B[i] == 0 then ok = false end end
      if not bins then table.sort(B) end
      local id = table.concat(B, "|")
      if ok and not seen[id] then seen[id] = true c = c + 1 end
    end
    T.eq(C.distribute(k, n, balls, bins, rule), c, "Verteilung " .. k .. " auf " .. n .. " " .. rule)
  end end end
end end
T.eq(#C.compositions(3, 3), C.count(3, 3, false, true))
-- Sitzordnungen
for n = 3, 6 do for g = 2, 3 do for _, round in ipairs { true, false } do
  local I = {} for i = 1, n do I[i] = i end
  local A, Z, tog, apart = 0, 0, 0, 0
  for _, p in ipairs((C.list(I, n, true, false, 1e6))) do
    if not round or p[1] == n then                -- gedreht gleich: die letzte Person sitzt fest
      A = A + 1
      local S = {}
      for i, x in ipairs(p) do if x <= g then S[#S + 1] = i end end
      local touch = 0
      for i, a in ipairs(S) do local b = S[i % #S + 1] if (b - a) % n == 1 and (round or b > a) then touch = touch + 1 end end
      if touch >= g - 1 then tog = tog + 1 end
      if touch == 0 and not (g == 2 and (S[1] - S[2]) % n == 1 and (round or S[1] > S[2])) then apart = apart + 1 end
    end
  end
  T.eq(C.seatings(n, { round = round }), A, "Sitzordnung")
  T.eq(C.seatings(n, { round = round, together = g }), tog, "nebeneinander " .. n .. g .. tostring(round))
  T.eq(C.seatings(n, { round = round, apart = g }), apart, "getrennt " .. n .. g .. tostring(round))
end end end
T.eq(C.seatings(5, { round = true, mirror = true }), 12)
-- Klammern und Dreieckszerlegungen: n - 1 Diagonalen, alle Zerlegungen verschieden
do
  local seen = {}
  for _, w in ipairs((C.dyck(5))) do
    local d, t = C.triangulation(w)
    T.eq(#d, 4) T.eq(#t, 5)
    local s = {} for i, e in ipairs(d) do s[i] = e[1] .. "-" .. e[2] end
    table.sort(s)
    s = table.concat(s, " ")
    T.eq(seen[s] or "neu", "neu") seen[s] = "doppelt"
  end
end
-- Ausdruecke
T.eq(C.read("4*binom(13,5)-40"), 5108) T.eq(C.read("6!/(2!*3!)"), 60) T.eq(C.read("2*(3+4)^2"), 98) T.eq(C.read("bell(5)+stirling(4,2)"), 59)
T.eq((select(2, C.read("4*binom(13,5)"))), "4\\cdot \\binom{13}{5}") T.eq((select(2, C.read("(2+3)*4!"))), "(2+3)\\cdot 4!")
T.fails(function() return C.read("7/2") end) T.fails(function() return C.read("foo(2)") end) T.fails(function() return C.read("2+") end)
