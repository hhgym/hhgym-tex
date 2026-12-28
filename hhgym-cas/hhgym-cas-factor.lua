-- hhgym-cas-factor.lua -- Polynome aus hhgym-cas-multipoly ueber den rationalen Zahlen faktorisieren
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Eine Variable: nach luacas-berlekampfactoring.lua und luacas-zassenhausfactoring.lua aus dem Paket luacas 1.0.2 von
-- Evan Cochrane und Timothy All (LPPL 1.3c), https://ctan.org/pkg/luacas . Uebernommen: Aufbau (Berlekamp modulo p,
-- Hensel-Anhebung, Zusammensetzen der Faktoren). Geaendert: ohne globale Namen, Rechnen modulo p mit ganzen Lua-Zahlen,
-- Primzahl mit den wenigsten Faktoren, Schranke nach Mignotte, mehrere Variablen.
--
--   local F = require('hhgym-cas-factor')
--   c, L, complete = F.factor(p)    p = c * Produkt L[i].p ^ L[i].m; c Bruch, L[i].p ganzzahlig, teilerfremd, unzerlegbar,
--                                   kleinster Grad zuerst; complete = false: ein Faktor war zu gross zum Zerlegen
--   F.squarefree(p)                 c, L wie oben, L[i].p quadratfrei und paarweise teilerfremd
--   F.sqrt(p)                       Polynom q mit q^2 = p oder nil
--   F.modular(A, n)                 Koeffizientenliste A (ganze Lua-Zahlen, ab Absolutglied) modulo einer Primzahl n < 2^31:
--                                   Leitkoeffizient, { {A=, m=}, .. } unzerlegbar und normiert
--   F.decompose(p, v)               { f, g, .. } mit p = f(g(..)), alle vom Grad > 1; nil, wenn es das nicht gibt
local F = {}
local M = require("hhgym-cas-multipoly")
local Q = require("hhgym-cas-rational")
local I = require("hhgym-cas-integer")

------------------------------------------------------------------------
-- Koeffizientenlisten modulo p (p < 2^31), a[1] = Absolutglied; das Nullpolynom ist {}
------------------------------------------------------------------------
local function trim(a) while a[#a] == 0 do a[#a] = nil end return a end
local function inverse(a, p)
  local r, s, x, y = p, a % p, 0, 1
  while s ~= 0 do local q = r // s r, s, x, y = s, r - q * s, y, x - q * y end
  return x % p
end
local function madd(a, b, f, p)            -- a + f b
  local r = {}
  for i = 1, math.max(#a, #b) do r[i] = ((a[i] or 0) + f * (b[i] or 0)) % p end
  return trim(r)
end
local function mmul(a, b, p)
  local r = {}
  if #a == 0 or #b == 0 then return r end
  for i = 1, #a + #b - 1 do r[i] = 0 end
  for i, x in ipairs(a) do if x ~= 0 then for j, y in ipairs(b) do r[i + j - 1] = (r[i + j - 1] + x * y) % p end end end
  return trim(r)
end
local function mdiv(a, b, p)
  local r, q, f = { table.unpack(a) }, {}, inverse(b[#b], p)
  for i = #a - #b + 1, 1, -1 do
    local c = (r[i + #b - 1] or 0) * f % p
    q[i] = c
    if c ~= 0 then for j, y in ipairs(b) do r[i + j - 1] = (r[i + j - 1] - c * y) % p end end
  end
  for i = #r, #b, -1 do r[i] = nil end
  return trim(q), trim(r)
end
local function monic(a, p) return mmul(a, { inverse(a[#a], p) }, p) end
local function mgcd(a, b, p)
  while #b > 0 do local _, r = mdiv(a, b, p) a, b = b, r end
  return #a > 0 and monic(a, p) or a
end
local function mdiff(a, p) local r = {} for i = 2, #a do r[i - 1] = a[i] * ((i - 1) % p) % p end return trim(r) end
-- s, t mit s a + t b = 1 (a, b teilerfremd)
local function bezout(a, b, p)
  local s0, s1, t0, t1 = { 1 }, {}, {}, { 1 }
  while #b > 0 do
    local q, r = mdiv(a, b, p)
    a, b = b, r
    s0, s1 = s1, madd(s0, mmul(q, s1, p), p - 1, p)
    t0, t1 = t1, madd(t0, mmul(q, t1, p), p - 1, p)
  end
  local f = { inverse(a[1], p) }
  return mmul(s0, f, p), mmul(t0, f, p)
end
local function mpow(a, k, f, p)            -- a^k modulo f
  local r = { 1 }
  while k > 0 do
    if k % 2 == 1 then r = select(2, mdiv(mmul(r, a, p), f, p)) end
    k = k // 2
    if k > 0 then a = select(2, mdiv(mmul(a, a, p), f, p)) end
  end
  return r
end
-- quadratfreies normiertes f nach Berlekamp zerlegen
local function berlekamp(f, p)
  local n = #f - 1
  if n <= 1 then return { f } end
  -- Kern von g -> g^p - g
  local step, row, R = mpow({ 0, 1 }, p, f, p), { 1 }, {}
  for i = 1, n do
    R[i] = {}
    for j = 1, n do R[i][j] = ((row[j] or 0) - (i == j and 1 or 0)) % p R[i][n + j] = i == j and 1 or 0 end
    row = select(2, mdiv(mmul(row, step, p), f, p))
  end
  local r = 1
  for c = 1, n do
    local s = r
    while s <= n and R[s][c] == 0 do s = s + 1 end
    if s <= n then
      R[r], R[s] = R[s], R[r]
      local g = inverse(R[r][c], p)
      for i = r + 1, n do
        local h = R[i][c] * g % p
        if h ~= 0 then for j = c, 2 * n do R[i][j] = (R[i][j] - h * R[r][j]) % p end end
      end
      r = r + 1
    end
  end
  local basis = {}
  for i = r, n do
    local b = trim { table.unpack(R[i], n + 1, 2 * n) }
    if #b > 1 then basis[#basis + 1] = b end
  end
  local want, L = #basis + 1, { f }
  -- Startwert fest, damit jeder Lauf dasselbe ergibt
  local seed = 12345
  local function random() seed = (seed * 1103515245 + 12345) % 2147483648 return seed // 8 end
  local function split(g)
    for i, w in ipairs(L) do
      if #w > 2 then
        local d = mgcd(w, g, p)
        if #d > 1 and #d < #w then
          L[i] = d
          L[#L + 1] = monic((mdiv(w, d, p)), p)
        end
      end
    end
  end
  while #L < want do
    if p < 100 then
      for _, b in ipairs(basis) do
        for j = 0, p - 1 do if #L < want then split(madd(b, { 1 }, j, p)) end end
      end
    else                                   -- grosses p: zufaellige Elemente des Kerns hoch (p - 1)/2
      local g = { random() % p }
      for _, b in ipairs(basis) do g = madd(g, b, random() % p, p) end
      if #g > 0 then split(madd(mpow(select(2, mdiv(g, f, p)), (p - 1) // 2, f, p), { 1 }, p - 1, p)) end
    end
  end
  return L
end
local function longer(a, b)
  if #a ~= #b then return #a < #b end
  for i = #a, 1, -1 do if a[i] ~= b[i] then return a[i] < b[i] end end
  return false
end
function F.modular(A, p)
  if p < 2 or p >= 2 ^ 31 or not I.isprime(I.new(p)) then return nil end
  local a, L = {}, {}
  for i, c in ipairs(A) do a[i] = c % p end
  trim(a)
  if #a == 0 then return 0, L end
  local lead = a[#a]
  local function run(f, m)                 -- quadratfreie Zerlegung, dann Berlekamp
    if #f <= 1 then return end
    local d = mdiff(f, p)
    if #d == 0 then                        -- f = g(x^p) = g(x)^p
      local g = {}
      for i = 1, #f, p do g[#g + 1] = f[i] end
      return run(g, m * p)
    end
    local g = mgcd(f, d, p)
    local w, k = mdiv(f, g, p), 1
    while #w > 1 do
      local y = mgcd(w, g, p)
      local z = mdiv(w, y, p)
      if #z > 1 then for _, u in ipairs(berlekamp(monic(z, p), p)) do L[#L + 1] = { A = u, m = m * k } end end
      w, g, k = y, mdiv(g, y, p), k + 1
    end
    if #g > 1 then run(monic(g, p), m) end
  end
  run(monic(a, p), 1)
  table.sort(L, function(u, v) return longer(u.A, v.A) end)
  return lead, L
end

------------------------------------------------------------------------
-- Eine Variable ueber den ganzen Zahlen; Listen aus grossen ganzen Zahlen
------------------------------------------------------------------------
local function big(a) local r = {} for i, c in ipairs(a) do r[i] = I.new(c) end return r end
local function bmul(a, b)
  local r = {}
  for i = 1, #a + #b - 1 do r[i] = I.new(0) end
  for i, x in ipairs(a) do for j, y in ipairs(b) do r[i + j - 1] = r[i + j - 1] + x * y end end
  return r
end
-- Division durch ein normiertes b; nil, wenn sie nicht aufgeht
local function bdiv(a, b)
  local r, q = { table.unpack(a) }, {}
  for i = #a - #b + 1, 1, -1 do
    local c = r[i + #b - 1]
    q[i] = c
    if not c:iszero() then for j, y in ipairs(b) do r[i + j - 1] = r[i + j - 1] - c * y end end
  end
  for i = 1, #b - 1 do if not r[i]:iszero() then return nil end end
  return q
end
local function reduced(a, p) local r = {} for i, c in ipairs(a) do r[i] = (c % p):small() end return trim(r) end
local primes = { 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37, 41, 43, 47, 53, 59, 61, 67, 71, 73, 79, 83, 89, 97 }
-- normiertes quadratfreies f
local function zassenhaus(f)
  local n = #f - 1
  if n <= 1 then return { f } end
  local p, S
  local tried = 0
  local function try(c)
    local g = reduced(f, c)
    if #mgcd(g, mdiff(g, c), c) ~= 1 then return end
    local L = berlekamp(g, c)
    if not S or #L < #S then p, S = c, L end
    tried = tried + 1
  end
  for _, c in ipairs(primes) do if tried < 4 then try(c) end end
  local c = 101
  while not S do if I.isprime(I.new(c)) then try(c) end c = c + 2 end
  if #S == 1 then return { f } end
  -- Schranke fuer die Koeffizienten der Faktoren (Mignotte): 2^n |f|
  local s = I.new(0)
  for _, x in ipairs(f) do s = s + x * x end
  local bound = (I.sqrt(s) + 1) * I.new(2) ^ (n + 1)
  -- Hensel: sigma[i] mit Summe sigma[i] * (Produkt der anderen) = 1 modulo p
  local sigma = {}
  for i, u in ipairs(S) do
    local rest = { 1 }
    for j, w in ipairs(S) do if j ~= i then rest = mmul(rest, w, p) end end
    sigma[i] = select(2, mdiv((bezout(rest, u, p)), u, p))
  end
  local V, m = {}, I.new(p)
  for i, u in ipairs(S) do V[i] = big(u) end
  while m <= bound do
    local prod = { I.new(1) }
    for _, u in ipairs(V) do prod = bmul(prod, u) end
    local e, exact = {}, true
    for i, x in ipairs(f) do
      local d = x - prod[i]
      exact = exact and d:iszero()
      e[i] = d // m
    end
    if exact then break end
    e = reduced(e, p)
    for i, u in ipairs(V) do
      local r = select(2, mdiv(mmul(e, sigma[i], p), S[i], p))
      for j, x in ipairs(r) do u[j] = u[j] + m * x end
    end
    m = m * p
  end
  -- Faktoren zusammensetzen: erst einzelne, dann Paare, ..
  local L, U, k = {}, f, 1
  local half = m // 2
  while 2 * k <= #V do
    local found
    local function choose(first, set, prod)
      if found then return end
      if #set == k then
        local T = {}
        for i, x in ipairs(prod) do x = x % m T[i] = x > half and x - m or x end
        local q = bdiv(U, T)
        if q then found = true U = q L[#L + 1] = T for i = #set, 1, -1 do table.remove(V, set[i]) end end
        return
      end
      for i = first, #V - (k - #set) + 1 do
        if found then return end
        local r = bmul(prod, V[i])
        for j, x in ipairs(r) do r[j] = x % m end
        set[#set + 1] = i
        choose(i + 1, set, r)
        if found then return end
        set[#set] = nil
      end
    end
    choose(1, {}, { I.new(1) })
    if not found then k = k + 1 end
  end
  if #U > 1 then L[#L + 1] = U end
  return L
end
local function frombig(a, v) local C = {} for i, c in ipairs(a) do C[i - 1] = M.new(Q.new(c, 1)) end return M.fromcoeffs(C, v) end
local function normal(p) local _, r = p:primitive() return r end
-- quadratfreies ganzzahliges Polynom in v
local function univariate(p, v)
  local C, n = p:coeffs(v)
  if n <= 1 then return { p } end
  local f = {}
  for k = 0, n do f[k + 1] = (Q.parts(C[k]:const())) end
  -- l^(n-1) p(y / l) ist normiert
  local l, L = f[n + 1], {}
  local g = { [n + 1] = I.new(1) }
  for k = 0, n - 1 do g[k + 1] = f[k + 1] * l ^ (n - 1 - k) end
  for i, u in ipairs(zassenhaus(g)) do
    for k = 0, #u - 1 do u[k + 1] = u[k + 1] * l ^ k end
    L[i] = normal(frombig(u, v))
  end
  return L
end

------------------------------------------------------------------------
-- Mehrere Variablen
------------------------------------------------------------------------
-- quadratfreie Zerlegung nach Yun, Variable fuer Variable
function F.squarefree(p)
  local c, r = M.new(p):primitive()
  local L = {}
  local function run(a)
    local V = a:vars()
    if #V == 0 then return end
    local v = V[1]
    local inner = M.content(a, v)
    if not inner:const() then run(inner) a = normal(M.divide(a, inner)) end
    local d = a:diff(v)
    local g = M.gcd(a, d)
    local b, k = M.divide(a, g), 1
    local e = M.divide(d, g) - b:diff(v)
    while not b:const() do
      local y = M.gcd(b, e)
      if not y:const() then
        local same
        for _, q in ipairs(L) do if q.m == k then q.p, same = normal(q.p * y), true end end
        if not same then L[#L + 1] = { p = normal(y), m = k } end
      end
      b = M.divide(b, y)
      e = M.divide(e, y) - b:diff(v)
      k = k + 1
    end
  end
  if not r:iszero() then run(r) end
  table.sort(L, function(x, y) return x.m < y.m end)
  return c, L
end
local function rootof(q)                   -- Wurzel aus einem Bruch >= 0 oder nil
  local n, d = Q.parts(q)
  if n.sign < 0 then return nil end
  local a, b = I.sqrt(n), I.sqrt(d)
  return a * a == n and b * b == d and Q.new(a, b) or nil
end
F.rootof = rootof
function F.sqrt(p)
  p = M.new(p)
  if p:iszero() then return p end
  local c, L = F.squarefree(p)
  local r = rootof(c)
  if not r then return nil end
  r = M.new(r)
  for _, q in ipairs(L) do
    if q.m % 2 == 1 then return nil end
    r = r * q.p ^ (q.m // 2)
  end
  return r
end
local complete
local split
-- Hensel-Anhebung: Zahlen fuer alle Variablen bis auf v einsetzen, dort zerlegen und die Faktoren nach dem Gesamtgrad in den
-- anderen Variablen Schritt fuer Schritt ergaenzen. Gerechnet wird modulo PRIME mit Teilen A[d][Monom] = Koeffizientenliste
-- in v; das Monom ist als ganze Zahl verschluesselt. Ob ein Faktor stimmt, entscheidet am Ende die genaue Division.
local PRIME = 2147483629
local function partmul(a, b, r)            -- r + a b
  r = r or {}
  for i, x in pairs(a or {}) do for j, y in pairs(b or {}) do
    local c = mmul(x, y, PRIME)
    r[i + j] = r[i + j] and madd(r[i + j], c, 1, PRIME) or c
  end end
  return r
end
local function small(q) local n = Q.parts(q) return (n % PRIME):small() end
local function lifting(p, V)
  local v, l                               -- Hauptvariable: einfachster Leitkoeffizient, kleiner Grad
  for _, w in ipairs(V) do
    local C, n = p:coeffs(w)
    local cost = C[n]:total() * 100 + n
    if not l or cost < l.cost then v, l = w, { cost = cost, c = C[n], n = n } end
  end
  local n, lead = l.n, l.c
  -- normiert: lead^(n-1) p(v / lead)
  local C, G = p:coeffs(v), { [n] = M.new(1) }
  for k = 0, n - 1 do G[k] = C[k] * lead ^ (n - 1 - k) end
  local g = M.fromcoeffs(G, v)
  local best
  for try = 0, 40 do
    if best and try > 5 then break end
    local at, u = {}, g
    for i, w in ipairs(V) do
      if w ~= v then
        local a = (try * (i + 1) + (try // 3) * i) % (3 + try) * ((try + i) % 2 == 0 and 1 or -1)
        at[w], u = a, u:subst(w, M.new(a))
      end
    end
    local S = select(2, F.squarefree(u))
    if #S == 1 and S[1].m == 1 and u:degree(v) == n then
      local U = univariate(S[1].p, v)
      if #U == 1 then return { p } end
      if not best or #U < #best.U then best = { at = at, U = U } end
    end
  end
  if not best or #best.U > 14 then complete = false return { p } end
  local h, D, O, size = g, 0, {}, 1
  for _, w in ipairs(V) do if w ~= v then h = h:subst(w, M.var(w) + best.at[w]) end end
  for _, w in ipairs(V) do if w ~= v then O[#O + 1] = { w = w, size = size, n = h:degree(w) + 1 } size = size * O[#O].n end end
  local H, large = {}, I.new(0)
  for _, s in pairs(h.t) do
    local d, k = 0, 0
    for _, o in ipairs(O) do d = d + (s.e[o.w] or 0) k = k + (s.e[o.w] or 0) * o.size end
    H[d] = H[d] or {}
    H[d][k] = H[d][k] or {}
    local z = H[d][k]
    for e = 1, s.e[v] or 0 do z[e] = z[e] or 0 end
    z[(s.e[v] or 0) + 1] = small(s.c)
    local c = Q.parts(s.c):abs()
    if c > large then large = c end
    D = math.max(D, d)
  end
  local U, base, sigma = {}, {}, {}
  for i, q in ipairs(best.U) do
    local A, m = q:coeffs(v)
    local a = {}
    for k = 0, m do a[k + 1] = small(A[k]:const()) end
    base[i] = monic(trim(a), PRIME)
    U[i] = { [0] = { [0] = base[i] } }
  end
  for i in ipairs(U) do
    local o = { 1 }
    for j, q in ipairs(base) do if j ~= i then o = select(2, mdiv(mmul(o, q, PRIME), base[i], PRIME)) end end
    if #mgcd(o, base[i], PRIME) ~= 1 then complete = false return { p } end
    sigma[i] = select(2, mdiv((bezout(o, base[i], PRIME)), base[i], PRIME))
  end
  -- Ein Faktor oder sein Gegenstueck hat hoechstens den halben Grad.
  local W = { U[1] }                       -- W[j]: Produkt der ersten j Faktoren
  for j = 2, #U do W[j] = { [0] = { [0] = mmul(W[j - 1][0][0], base[j], PRIME) } } end
  local function products(d)
    for j = 2, #U do
      local r = {}
      for a = 0, d do partmul(W[j - 1][a], U[j][d - a], r) end
      W[j][d] = r
    end
  end
  for d = 1, D // 2 do
    for _, u in ipairs(U) do u[d] = {} end
    products(d)
    local E = {}
    for k, z in pairs(H[d] or {}) do E[k] = z end
    for k, z in pairs(W[#U][d]) do E[k] = madd(E[k] or {}, z, PRIME - 1, PRIME) end
    for k, z in pairs(E) do
      if #trim(z) > 0 then for i, u in ipairs(U) do u[d][k] = select(2, mdiv(mmul(z, sigma[i], PRIME), base[i], PRIME)) end end
    end
    products(d)
  end
  local function decode(A)
    local r = M.new(0)
    for d = 0, D // 2 do
      for k, z in pairs(A[d] or {}) do
        local m, C = M.new(1), {}
        for _, o in ipairs(O) do m = m * M.var(o.w, k // o.size % o.n) end
        for i, c in ipairs(z) do C[i - 1] = M.new(c > PRIME // 2 and c - PRIME or c) end
        r = r + M.fromcoeffs(C, v) * m
      end
    end
    for w, a in pairs(best.at) do r = r:subst(w, M.var(w) - a) end
    -- Probe: Die Werte an ganzzahligen Stellen muessen g teilen.
    for t = 2, 4 do
      local x, y = r, g
      for i, w in ipairs(V) do local c = M.new(t * i + 1) x, y = x:subst(w, c), y:subst(w, c) end
      x, y = Q.parts(x:const()), Q.parts(y:const())
      if not x:iszero() and not (y % x):iszero() then return nil end
    end
    return r:subst(v, M.var(v) * lead)
  end
  local L, k = {}, 1
  while k < #U do
    local found
    local function choose(first, set, prod)
      if #set == k then
        local w = decode(prod)
        if not w then return end
        w = normal(w)
        w = normal(M.divide(w, M.content(w, v)))
        local q = M.divide(p, w)
        if q then found = true p = normal(q) L[#L + 1] = w for i = #set, 1, -1 do table.remove(U, set[i]) end end
        return
      end
      for i = first, #U - (k - #set) + 1 do
        set[#set + 1] = i
        local r = {}
        if #set == 1 then r = U[i] else
          for d = 0, D // 2 do r[d] = {} for a = 0, d do partmul(prod[a], U[i][d - a], r[d]) end end
        end
        choose(i + 1, set, r)
        if found then return end
        set[#set] = nil
      end
    end
    choose(1, {})
    if not found then k = k + 1 end
  end
  -- Reicht PRIME fuer die Koeffizienten moeglicher Faktoren nicht, bleibt offen, ob der Rest zerfaellt.
  if #U > 1 and large * I.new(2) ^ (n + D) > I.new(PRIME // 2) then complete = false end
  if not p:const() then L[#L + 1] = p end
  return L
end
-- quadratfreies p mit mindestens zwei Variablen, in jeder Variablen ohne Inhalt
local function several(p, V)
  -- alle Glieder vom gleichen Grad: letzte Variable = 1 setzen
  local T, same = p:terms(), true
  local function weight(e) local d = 0 for _, k in pairs(e) do d = d + k end return d end
  local total = weight(T[1].e)
  for _, s in ipairs(T) do same = same and weight(s.e) == total end
  if same then
    local L = {}
    local v = V[#V]
    for i, q in ipairs(split(normal(p:subst(v, M.new(1))))) do
      local d, r = q:total(), M.new(0)
      for _, s in ipairs(q:terms()) do
        local t = M.new(s.c)
        for w, k in pairs(s.e) do t = t * M.var(w, k) end
        r = r + t * M.var(v, d - weight(s.e))
      end
      L[i] = normal(r)
    end
    return L
  end
  return lifting(p, V)
end
function split(p)
  local V = p:vars()
  if #V == 0 then return {} end
  if #V == 1 then return univariate(p, V[1]) end
  for _, v in ipairs(V) do                 -- Inhalt in jeder Variablen
    local c = M.content(p, v)
    if not c:const() then
      local L = split(normal(c))
      for _, q in ipairs(split(normal(M.divide(p, c)))) do L[#L + 1] = q end
      return L
    end
  end
  for _, v in ipairs(V) do if p:degree(v) == 1 then return { p } end end
  for _, v in ipairs(V) do                 -- a v^2 + b v + c zerfaellt genau dann, wenn b^2 - 4ac ein Quadrat ist
    if p:degree(v) == 2 then
      local C = p:coeffs(v)
      local d = F.sqrt(C[1] * C[1] - C[2] * C[0] * 4)
      if not d then return { p } end
      local a = normal(C[2] * M.var(v) * 2 + C[1] - d)
      a = normal(M.divide(a, M.content(a, v)))
      return { a, normal(M.divide(p, a)) }
    end
  end
  return several(p, V)
end
function F.factor(p)
  p = M.new(p)
  if p:const() then return p:const(), {}, true end
  complete = true
  local c, S = F.squarefree(p)
  local L = {}
  for _, q in ipairs(S) do for _, w in ipairs(split(q.p)) do L[#L + 1] = { p = w, m = q.m } end end
  local all = M.new(1)
  for _, q in ipairs(L) do all = all * q.p ^ q.m end
  c = M.divide(p, all):const()
  -- Reihenfolge: Grad, Zahl der Glieder, dann nach den Koeffizienten
  local function code(q) local s = {} for i, t in ipairs(q:terms()) do local e = {} for v, k in pairs(t.e) do e[#e + 1] = v .. k end table.sort(e) s[i] = table.concat(e, "*") end return table.concat(s, "+") end
  for _, q in ipairs(L) do q.d, q.k, q.T = q.p:total(), code(q.p), q.p:terms() end
  table.sort(L, function(a, b)
    if a.d ~= b.d then return a.d < b.d end
    if #a.T ~= #b.T then return #a.T < #b.T end
    if a.k ~= b.k then return a.k < b.k end
    for i, s in ipairs(a.T) do local x = Q.cmp(s.c, b.T[i].c) if x ~= 0 then return x < 0 end end
    return false
  end)
  for _, q in ipairs(L) do q.d, q.k, q.T = nil, nil, nil end
  return c, L, complete
end

------------------------------------------------------------------------
-- Verkettung: p = f(g), g normiert mit g(0) = 0, nach Kozen und Landau
------------------------------------------------------------------------
function F.decompose(p, v)
  local C, n = p:coeffs(v)
  for r = 2, n - 1 do                      -- Grad von g
    if n % r == 0 then
      local s, lead = n // r, C[n]
      if not lead:const() then return nil end
      local g = M.var(v, r)
      for k = 1, r - 1 do                  -- g^s stimmt mit p in den oberen Potenzen ueberein
        local G = (g ^ s):coeffs(v)
        local d = M.divide(C[n - k], lead) - G[n - k]
        g = g + d * M.var(v, r - k) * Q.new(1, s)
      end
      local f, rest = {}, p
      for k = s, 0, -1 do
        local R, m = rest:coeffs(v)
        if m > k * r then f = nil break end
        local c = m == k * r and R[m] or M.new(0)
        if not c:const() then f = nil break end
        f[k] = c
        rest = rest - c * g ^ k
      end
      if f and rest:iszero() then
        local L = F.decompose(g, v) or { g }
        local o = M.fromcoeffs(f, v)
        for i, w in ipairs(F.decompose(o, v) or { o }) do table.insert(L, i, w) end
        return L
      end
    end
  end
end
return F
