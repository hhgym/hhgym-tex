-- hhgym-cas-combinatorics.lua -- Abzaehlverfahren mit beliebig grossen Zahlen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local C = require('hhgym-cas-combinatorics')
--   C.count(n, k, order, repetition)   Anzahl der Auswahlen (grosse Zahl)
--   C.factorial(n), C.binomial(n, k), C.power(n, k), C.falling(n, k)
--   C.arrangements{3,2,1}              Anordnungen mit gleichen Elementen: 6!/(3! 2! 1!)
--   C.product{6,6,2}                   Produkt natuerlicher Zahlen
--   C.list(items, k, order, repetition, limit)   Auswahlen als Listen, dazu "abgeschnitten?"
--   C.letters("ANANAS")                Buchstaben und Anzahlen in der Reihenfolge ihres Auftretens
--   C.words(counts, limit)             Anordnungen mit gleichen Elementen als Listen der Nummern
--   C.positions(sets, repetition, first)   Tupel, deren i-te Stelle aus der Menge sets[i] kommt: Gesamtzahl und
--                                      Faelle { parts = {{elemente}, ..}, counts = {..}, product = .. }; die Stelle first zuerst
--   C.paths{to={4,3}, blocked={{1,2}}, through={{2,2}}}   Wege nach rechts und oben: Anzahl, Tabelle N[x][y]
--   C.stirling(n, k), C.cycles(n, k)   Zerlegungen in k Bloecke, Permutationen mit k Zyklen
--   C.bell(n), C.catalan(n), C.derangements(n), C.fibonacci(n), C.partitions(n, k)   (ohne k: alle Partitionen)
--   C.distribute(k, n, balls, bins, rule)   k Kugeln auf n Faecher, balls und bins: unterscheidbar? rule: any|most|least
--                                      (beliebig, hoechstens eine, mindestens eine je Fach)
--   C.seatings(n, {round=, mirror=, together=g, apart=g})   Sitzordnungen
--   C.blocks(n, k, limit)              Zerlegungen von 1..n als Listen von Bloecken
--   C.parts(n, k, limit), C.compositions(n, k, limit)   Partitionen, geordnete Zerlegungen mit Summanden ab 0
--   C.dyck(n, limit)                   Klammerausdruecke als Listen aus 1 (auf) und -1 (zu)
--   C.triangulation(word)              Diagonalen und Dreiecke im (n+2)-Eck zu einem solchen Ausdruck
--   C.read("4*binom(13,5)")            Ausdruck mit + - * / ^ ! und den Zaehlfunktionen: Wert, TeX, nur eine Zahl?
--   Die Ergebnisse sind ganze Zahlen beliebiger Groesse (hhgym-cas-integer): tostring(x), x:number(), + - * // %
local C = {}
local floor = math.floor
local big = require("hhgym-cas-integer").new
local function check(n, what)
  local i = math.tointeger(n) or n and n == floor(n) and math.tointeger(floor(n))
  if not i or i < 0 then error(what .. " muss eine natuerliche Zahl sein", 0) end
  if i > 100000 then error(what .. " ist zu gross", 0) end
  return i
end
function C.falling(n, k)       -- n (n-1) ... (n-k+1)
  n, k = check(n, "n"), check(k, "k")
  if k > n then return big(0) end
  local r = big(1)
  for i = 0, k - 1 do r = r * (n - i) end
  return r
end
function C.factorial(n) return C.falling(n, n) end
function C.power(n, k)
  n, k = check(n, "n"), check(k, "k")
  return big(n) ^ k
end
function C.binomial(n, k)
  n, k = check(n, "n"), check(k, "k")
  if k > n then return big(0) end
  k = math.min(k, n - k)
  local r = big(1)
  for i = 1, k do r = r * (n - k + i) // i end
  return r
end
function C.arrangements(L)
  local r, n = big(1), 0
  for _, k in ipairs(L) do
    for i = 1, check(k, "Anzahl") do n = n + 1 r = r * n // i end
  end
  return r
end
function C.product(L)
  local r = big(1)
  for _, k in ipairs(L) do r = r * check(k, "Faktor") end
  return r
end
function C.count(n, k, order, repetition)
  n, k = check(n, "n"), check(k, "k")
  if order then return repetition and C.power(n, k) or C.falling(n, k) end
  if not repetition then return C.binomial(n, k) end
  if n == 0 then return big(k == 0 and 1 or 0) end
  return C.binomial(n + k - 1, k)
end
function C.list(items, k, order, repetition, limit)
  local out, cur, used, cut = {}, {}, {}, false
  limit = limit or 1000
  local function go(from)
    if cut then return end
    if #cur == k then
      if #out >= limit then cut = true return end
      out[#out + 1] = { table.unpack(cur) }
      return
    end
    for i = order and 1 or from, #items do
      if repetition or not used[i] then
        used[i] = true
        cur[#cur + 1] = items[i]
        go(repetition and i or i + 1)
        cur[#cur] = nil
        used[i] = nil
      end
    end
  end
  go(1)
  return out, cut
end
local function cutlist(limit)
  local out = {}
  limit = limit or 1000
  return out, function(l)                  -- true: genug
    if #out >= limit then out.cut = true return true end
    out[#out + 1] = l
  end
end
------------------------------------------------------------------------
-- Woerter und Stellen mit Bedingungen
------------------------------------------------------------------------
function C.letters(s)
  local L, I = {}, {}
  for c in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
    if not c:match("^%s$") then
      if not I[c] then L[#L + 1] = { c, 0 } I[c] = #L end
      L[I[c]][2] = L[I[c]][2] + 1
    end
  end
  return L
end
function C.words(counts, limit)
  local out, add = cutlist(limit)
  local left, n, cur = { table.unpack(counts) }, 0, {}
  for _, k in ipairs(counts) do n = n + k end
  local function go()
    if #cur == n then return add { table.unpack(cur) } end
    for i = 1, #left do
      if left[i] > 0 then
        left[i], cur[#cur + 1] = left[i] - 1, i
        local stop = go()
        left[i], cur[#cur] = left[i] + 1, nil
        if stop then return true end
      end
    end
  end
  go()
  return out, out.cut or false
end
-- Stellen mit eigenen Mengen. Ohne Wiederholung haengt die Zahl der Moeglichkeiten davon ab, aus welchen anderen
-- Mengen das schon gewaehlte Element stammt: gleichartige Elemente werden zusammengefasst, der Rest sind Faelle.
function C.positions(sets, repetition, first)
  local n, order, has = #sets, {}, {}
  for i, s in ipairs(sets) do has[i] = {} for _, e in ipairs(s) do has[i][e] = true end end
  for _, i in ipairs(type(first) == "table" and first or first and { first } or {}) do
    if not sets[i] then error("Stelle " .. tostring(i) .. " gibt es nicht", 0) end
    order[#order + 1] = i
  end
  local seen = {}
  for _, i in ipairs(order) do seen[i] = true end
  for i = 1, n do if not seen[i] then order[#order + 1] = i end end
  local total, cases = big(0), {}
  local function go(d, used, parts, counts, prod)
    if d > n then
      total = total + prod
      cases[#cases + 1] = { parts = parts, counts = counts, product = prod }
      return
    end
    local i = order[d]
    local G, at = {}, {}
    for _, e in ipairs(sets[i]) do
      local sig = ""
      if not repetition then
        for j = d + 1, n do sig = sig .. (has[order[j]][e] and "1" or "0") end
      end
      if not at[sig] then G[#G + 1] = { sig = sig } at[sig] = G[#G] end
      local g = at[sig]
      g[#g + 1] = e
    end
    for _, g in ipairs(G) do
      -- schon verbrauchte Elemente derselben Art: sie gehoeren zu allen Mengen ab hier
      local taken = 0
      if not repetition then
        for _, u in ipairs(used) do
          if u.at:sub(d, d) == "1" and u.at:sub(d + 1) == g.sig then taken = taken + 1 end
        end
      end
      local c = #g - taken
      if c > 0 then
        local p, q = { table.unpack(parts, 1, n) }, { table.unpack(counts, 1, n) }
        p[i], q[i] = { table.unpack(g) }, c
        local u = { table.unpack(used) }
        u[#u + 1] = { at = ("0"):rep(d) .. g.sig }
        go(d + 1, u, p, q, prod * c)
      end
    end
  end
  go(1, {}, {}, {}, big(1))
  -- Faelle, die sich nur an einer Stelle unterscheiden, gehoeren zusammen, wenn die uebrigen Zahlen gleich sind
  local merged = true
  while merged do
    merged = false
    for a = 1, #cases do
      for b = #cases, a + 1, -1 do
        local diff, more
        for i = 1, n do
          if table.concat(cases[a].parts[i], "\0") ~= table.concat(cases[b].parts[i], "\0") then
            if diff then more = true end
            diff = i
          elseif cases[a].counts[i] ~= cases[b].counts[i] then more = true end
        end
        if diff and not more then
          local A, B = cases[a], cases[b]
          for _, e in ipairs(B.parts[diff]) do A.parts[diff][#A.parts[diff] + 1] = e end
          A.counts[diff] = A.counts[diff] + B.counts[diff]
          A.product = C.product(A.counts)
          table.remove(cases, b)
          merged = true
        end
      end
    end
  end
  return total, cases, order
end
------------------------------------------------------------------------
-- Wege im Gitter
------------------------------------------------------------------------
function C.paths(t)
  local a, b = check(t.to[1], "Breite"), check(t.to[2], "Hoehe")
  local no = {}
  for _, p in ipairs(t.blocked or {}) do no[p[1] .. ":" .. p[2]] = true end
  local function free(x, y)
    if no[x .. ":" .. y] then return false end
    for _, p in ipairs(t.through or {}) do         -- jeder Weg durch (x,y) und p braucht beide in einer Richtung
      if not (x <= p[1] and y <= p[2] or x >= p[1] and y >= p[2]) then return false end
    end
    return true
  end
  local N = {}
  for x = 0, a do
    N[x] = {}
    for y = 0, b do
      if not free(x, y) then N[x][y] = big(0)
      elseif x == 0 and y == 0 then N[x][y] = big(1)
      else N[x][y] = (x > 0 and N[x - 1][y] or big(0)) + (y > 0 and N[x][y - 1] or big(0)) end
    end
  end
  return N[a][b], N
end
------------------------------------------------------------------------
-- Besondere Zahlen
------------------------------------------------------------------------
local function triangle(f)           -- f(z, i, k): Eintrag aus der vorigen Zeile z
  local rows = { [0] = { [0] = big(1) } }
  return function(n, k)
    n, k = check(n, "n"), check(k, "k")
    if n > 2000 then error("n ist zu gross", 0) end
    for i = #rows + 1, n do
      rows[i] = {}
      local z = setmetatable({}, { __index = function(_, j) return rows[i - 1][j] or big(0) end })
      for j = 0, i do rows[i][j] = f(z, i, j) end
    end
    return rows[n][k] or big(0)
  end
end
C.stirling = triangle(function(z, _, k) return z[k - 1] + z[k] * k end)
C.cycles = triangle(function(z, i, k) return z[k - 1] + z[k] * (i - 1) end)
function C.bell(n) local r = big(0) for k = 0, check(n, "n") do r = r + C.stirling(n, k) end return r end
function C.catalan(n) n = check(n, "n") return C.binomial(2 * n, n) // (n + 1) end
function C.derangements(n)
  n = check(n, "n")
  local a, b = big(1), big(0)
  if n == 0 then return a end
  for i = 2, n do a, b = b, (a + b) * (i - 1) end
  return b
end
function C.fibonacci(n)
  local a, b = big(0), big(1)
  for _ = 1, check(n, "n") do a, b = b, a + b end
  return a
end
local P = { [0] = { [0] = big(1) } }
function C.partitions(n, k)
  n = check(n, "n")
  if n > 1000 then error("n ist zu gross", 0) end
  for i = #P + 1, n do
    P[i] = { [0] = big(0) }
    for j = 1, i do P[i][j] = (P[i - 1][j - 1] or big(0)) + (i - j >= j and P[i - j][j] or big(0)) end
  end
  if k then return P[n][check(k, "k")] or big(0) end
  local r = big(0)
  for j = 0, n do r = r + P[n][j] end
  return r
end
function C.distribute(k, n, balls, bins, rule)
  k, n = check(k, "k"), check(n, "n")
  if rule == "most" then
    if balls and bins then return C.falling(n, k) end
    if bins then return C.binomial(n, k) end
    return big(k <= n and 1 or 0)
  elseif rule == "least" then
    if balls then return bins and C.factorial(n) * C.stirling(k, n) or C.stirling(k, n) end
    if bins then return n == 0 and big(k == 0 and 1 or 0) or k == 0 and big(0) or C.binomial(k - 1, n - 1) end
    return C.partitions(k, n)
  end
  if balls and bins then return C.power(n, k) end
  if bins then return C.count(n, k, false, true) end
  local r = big(0)
  for j = 0, math.min(k, n) do r = r + (balls and C.stirling or C.partitions)(k, j) end
  return r
end
function C.seatings(n, o)
  n, o = check(n, "n"), o or {}
  local m = o.round and math.max(n, 1) - 1 or n          -- so viele Plaetze zaehlen: am runden Tisch ist einer fest
  local g, r = o.together or o.apart
  if g and g > n then error("so viele Personen gibt es nicht", 0) end
  if not g or g < 2 then r = C.factorial(m)
  elseif g == n then r = o.together and C.factorial(m) or big(n == 1 and 1 or 0)
  elseif o.together then r = C.factorial(g) * C.factorial(o.round and n - g or n - g + 1)
  elseif o.round then r = C.factorial(n - g - 1) * C.falling(n - g, g)
  else r = C.factorial(n - g) * C.falling(n - g + 1, g) end
  return o.round and o.mirror and n > 2 and r // 2 or r
end
------------------------------------------------------------------------
-- Listen
------------------------------------------------------------------------
function C.blocks(n, k, limit)
  local out, add = cutlist(limit)
  local B = {}
  local function go(i)
    if k and #B + (n - i + 1) < k then return end
    if i > n then
      if k and #B ~= k then return end
      local c = {}
      for j, b in ipairs(B) do c[j] = { table.unpack(b) } end
      return add(c)
    end
    for j = 1, #B do
      B[j][#B[j] + 1] = i
      local stop = go(i + 1)
      B[j][#B[j]] = nil
      if stop then return true end
    end
    if not k or #B < k then
      B[#B + 1] = { i }
      local stop = go(i + 1)
      B[#B] = nil
      if stop then return true end
    end
  end
  go(1)
  return out, out.cut or false
end
function C.parts(n, k, limit)
  local out, add = cutlist(limit)
  local cur = {}
  local function go(rest, top)
    if rest == 0 then if not k or #cur == k then return add { table.unpack(cur) } end return end
    if k and #cur >= k then return end
    for p = math.min(rest, top), 1, -1 do
      cur[#cur + 1] = p
      local stop = go(rest - p, p)
      cur[#cur] = nil
      if stop then return true end
    end
  end
  go(n, n)
  return out, out.cut or false
end
function C.compositions(n, k, limit)
  local out, add = cutlist(limit)
  local cur = {}
  local function go(rest)
    if #cur == k - 1 then
      cur[k] = rest
      local stop = add { table.unpack(cur) }
      cur[k] = nil
      return stop
    end
    for p = rest, 0, -1 do
      cur[#cur + 1] = p
      local stop = go(rest - p)
      cur[#cur] = nil
      if stop then return true end
    end
  end
  if k > 0 then go(n) end
  return out, out.cut or false
end
function C.dyck(n, limit)
  local out, add = cutlist(limit)
  local cur = {}
  local function go(up, h)
    if #cur == 2 * n then return add { table.unpack(cur) } end
    if up < n then
      cur[#cur + 1] = 1
      local stop = go(up + 1, h + 1)
      cur[#cur] = nil
      if stop then return true end
    end
    if h > 0 then
      cur[#cur + 1] = -1
      local stop = go(up, h - 1)
      cur[#cur] = nil
      if stop then return true end
    end
  end
  go(0, 0)
  return out, out.cut or false
end
-- w = ( A ) B: das Dreieck ueber der Seite von i bis j hat seine Spitze hinter A
function C.triangulation(w)
  local diag, tri, n = {}, {}, #w // 2
  local function go(a, b, i, j)
    if a > b then return end
    local h, c = 0, a
    repeat h = h + w[c] c = c + 1 until h == 0           -- c - 1: die schliessende Klammer
    local m = i + (c - 2 - a) // 2 + 1
    tri[#tri + 1] = { i, m, j }
    if m - i > 1 then diag[#diag + 1] = { i, m } end
    if j - m > 1 then diag[#diag + 1] = { m, j } end
    go(a + 1, c - 2, i, m)
    go(c, b, m, j)
  end
  go(1, 2 * n, 0, n + 1)
  return diag, tri
end
------------------------------------------------------------------------
-- Ausdruecke
------------------------------------------------------------------------
local function braces(f) return function(a, b) return f .. "{" .. a .. "}{" .. b .. "}" end end
local function index(f) return function(a, b) return f .. "_{" .. a .. (b and "," .. b or "") .. "}" end end
C.functions = {
  binom = { C.binomial, braces("\\binom") }, stirling = { C.stirling, braces("\\genfrac\\{\\}{0pt}{}") },
  cycles = { C.cycles, braces("\\genfrac[]{0pt}{}") }, bell = { C.bell, index("B") }, catalan = { C.catalan, index("C") },
  derangements = { C.derangements, index("D") }, partitions = { C.partitions, index("p") }, fibonacci = { C.fibonacci, index("F") },
  multiset = { function(n, k) return C.count(n, k, false, true) end, function(n, k) return "\\binom{" .. n .. "+" .. k .. "-1}{" .. k .. "}" end },
  falling = { C.falling, function(n, k) return n .. "^{\\underline{" .. k .. "}}" end },
}
-- Ergebnis: Wert, TeX, einfach? (einfach: eine Zahl)
function C.read(s)
  local i, text = 1, s
  s = s:gsub("%s+", "")
  local function bad(why) error("Ausdruck '" .. text .. "' nicht lesbar" .. (why and ": " .. why or ""), 0) end
  local sum
  local function atom()
    local d = s:match("^%d+", i)
    local v, t, p = nil, nil, 4
    if d then i = i + #d v, t = big(d), d
    elseif s:sub(i, i) == "(" then
      i = i + 1
      v, t, p = sum()
      if s:sub(i, i) ~= ")" then bad("Klammer fehlt") end
      i = i + 1
    else
      local f = s:match("^%a+", i)
      local F = f and C.functions[f]
      if not F then bad(f and "'" .. f .. "' unbekannt") end
      i = i + #f
      if s:sub(i, i) ~= "(" then bad("nach " .. f .. " fehlt die Klammer") end
      local A, T = {}, {}
      repeat
        i = i + 1
        A[#A + 1], T[#T + 1] = sum()
        A[#A] = A[#A]:number()
      until s:sub(i, i) ~= ","
      if s:sub(i, i) ~= ")" then bad("Klammer fehlt") end
      i = i + 1
      v, t = F[1](table.unpack(A)), F[2](table.unpack(T))
      if f == "falling" then p = 3 end
    end
    while true do
      local c = s:sub(i, i)
      if c == "!" then
        v, t, p = C.factorial(v:number()), (p < 4 and "(" .. t .. ")" or t) .. "!", 3.5 i = i + 1
      elseif c == "^" then
        i = i + 1
        local e, et = atom()
        v, t, p = v ^ e:number(), (p < 4 and "(" .. t .. ")" or t) .. "^{" .. et .. "}", 3
      else return v, t, p end
    end
  end
  local function product()
    local v, t, p = atom()
    while true do
      local c = s:sub(i, i)
      if c == "*" then
        i = i + 1
        local w, u, q = atom()
        v, t, p = v * w, (p < 2 and "(" .. t .. ")" or t) .. "\\cdot " .. (q < 2 and "(" .. u .. ")" or u), 2
      elseif c == "/" then
        i = i + 1
        local w, u = atom()
        if tostring(w) == "0" or tostring(v % w) ~= "0" then bad("die Division geht nicht auf") end
        v, t, p = v // w, "\\frac{" .. t .. "}{" .. u .. "}", 2
      else return v, t, p end
    end
  end
  function sum()
    local v, t, p = product()
    while true do
      local c = s:sub(i, i)
      if c ~= "+" and c ~= "-" then return v, t, p end
      i = i + 1
      local w, u, q = product()
      if c == "+" then v = v + w else v = v - w end
      t, p = t .. c .. (q < 2 and "(" .. u .. ")" or u), 1
    end
  end
  if s == "" then bad() end
  local v, t = sum()
  if i <= #s then bad() end
  return v, t, s:match("^%d+$") ~= nil
end
return C
