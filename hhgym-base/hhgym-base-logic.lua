-- hhgym-base-logic.lua -- Aussagenlogik: Vereinfachen, Normalformen, Syllogismen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local L = require('hhgym-base-logic')       Ausdruecke (ast) und Tabellen t[code] aus hhgym-base-sets
--   P = L.minimize(t, frei, n)   kuerzeste Oder-Verknuepfung: { {mask=, value=}, .. };
--                                Bit i-1 von mask: Variable i kommt vor, value: unverneint.
--                                frei[code] = true: Wert beliebig (don't care);
--                                zweites Ergebnis false: Suche abgebrochen
--   L.primes(t, frei, n)         alle groessten Bloecke, L.stages(..) der Weg dorthin
--   p, genau = L.hull(t, n)      kleinster Block um die Zeilen mit t[code]
--   P = L.canonical(t, n)        ein Term je Zeile mit Wert 1
--   ast = L.dnf(P, n), L.cnf(P, n)   Term; fuer cnf gehoert P zur verneinten Aussage
--   L.covers(p, code)            gilt Term p in dieser Zeile?
--   L.steps(ast)                 Teilausdruecke von innen nach aussen, ohne Variablen
--   L.index(code, n), L.code(index, n)   Zeilennummer, erste Variable = hoechste Stelle
--   Syllogismen: A = L.statement("all M P") -> {q = all|no|some|somenot, "M", "P"} | nil, Grund
--   ok, gegen = L.follows(aussagen, schluss, namen, nichtleer)
--                                gegen = Gegenbeispiel {[code] = true, wenn bewohnt}
local L = {}
local K = require("hhgym-base")

local function bits(x) local k = 0 while x > 0 do k = k + (x & 1); x = x >> 1 end return k end
function L.covers(p, c) return c & p.mask == p.value end
function L.index(c, n)
  local r = 0
  for i = 0, n - 1 do if (c >> i) & 1 == 1 then r = r | (1 << (n - 1 - i)) end end
  return r
end
L.code = L.index          -- Umkehrung ist dieselbe Spiegelung

local function ordered(P, n)
  local function key(p)
    local s = {}
    for i = 0, n - 1 do s[#s + 1] = (p.mask >> i) & 1 == 0 and "2" or (p.value >> i) & 1 == 1 and "0" or "1" end
    return bits(p.mask) .. table.concat(s)
  end
  table.sort(P, function(a, b) return key(a) < key(b) end)
  return P
end

function L.canonical(t, n)
  local P = {}
  for c = 0, (1 << n) - 1 do if t[c] then P[#P + 1] = { mask = (1 << n) - 1, value = c } end end
  return ordered(P, n)
end

-- groesste Bloecke (Primterme)
function L.primes(t, free, n)
  free = free or {}
  local full = (1 << n) - 1
  local all = {}
  for mask = 0, full do
    for value = 0, full do
      if value & mask == value then
        local ok = true
        for c = 0, full do
          if c & mask == value and not (t[c] or free[c]) then ok = false break end
        end
        if ok then all[#all + 1] = { mask = mask, value = value } end
      end
    end
  end
  local big = {}
  for _, p in ipairs(all) do
    local inside
    for _, q in ipairs(all) do
      if q ~= p and q.mask & p.mask == q.mask and q.mask ~= p.mask and p.value & q.mask == q.value then inside = true break end
    end
    if not inside then big[#big + 1] = p end
  end
  return ordered(big, n)
end

-- Zusammenfassen nach Quine und McCluskey: Stufen { {mask=, value=, used=}, .. } nach
-- der Zahl der Einsen; used: in einem Term der naechsten Stufe enthalten
function L.stages(t, free, n)
  free = free or {}
  local full = (1 << n) - 1
  local S, now = {}, {}
  for c = 0, full do if t[c] or free[c] then now[#now + 1] = { mask = full, value = c } end end
  while #now > 0 do
    table.sort(now, function(p, q)
      local x, y = bits(p.value), bits(q.value)
      if x ~= y then return x < y end
      x, y = L.index(p.value, n), L.index(q.value, n)
      if x ~= y then return x < y end
      return L.index(p.mask, n) > L.index(q.mask, n)
    end)
    S[#S + 1] = now
    local new, seen = {}, {}
    for i, p in ipairs(now) do
      for j = i + 1, #now do
        local q = now[j]
        local d = p.value ~ q.value
        if p.mask == q.mask and bits(d) == 1 then
          p.used, q.used = true, true
          local r = { mask = p.mask & ~d, value = p.value & ~d }
          local k = r.mask << n | r.value
          if not seen[k] then seen[k] = true; new[#new + 1] = r end
        end
      end
    end
    now = new
  end
  return S
end

-- kleinste Ueberdeckung mit Schranke; zweites Ergebnis: sicher die kuerzeste?
function L.minimize(t, free, n)
  free = free or {}
  local need = {}
  for c = 0, (1 << n) - 1 do if t[c] and not free[c] then need[#need + 1] = c end end
  if #need == 0 then return {}, true end
  local big = L.primes(t, free, n)
  local by, price = {}, {}
  for i, p in ipairs(big) do price[i] = 100 + bits(p.mask) end
  for _, c in ipairs(need) do
    by[c] = {}
    for i, p in ipairs(big) do if L.covers(p, c) then by[c][#by[c] + 1] = i end end
  end
  local count, pick = {}, {}
  for _, c in ipairs(need) do count[c] = 0 end
  -- offene Zeilen ohne gemeinsamen Block brauchen je einen eigenen
  local function bound()
    local taken, sum = {}, 0
    for _, c in ipairs(need) do
      if count[c] == 0 then
        local low = math.huge
        for _, i in ipairs(by[c]) do if taken[i] then low = nil break end low = math.min(low, price[i]) end
        if low then sum = sum + low; for _, i in ipairs(by[c]) do taken[i] = true end end
      end
    end
    return sum
  end
  local best, cost, steps = nil, math.huge, 0
  local function search(now)
    steps = steps + 1
    if best and (steps > 200000 or now + bound() >= cost) then return end
    local open, few
    for _, c in ipairs(need) do
      if count[c] == 0 and (not open or #by[c] < few) then open, few = c, #by[c] end
    end
    if not open then best, cost = { table.unpack(pick) }, now return end
    for _, i in ipairs(by[open]) do
      pick[#pick + 1] = i
      for _, c in ipairs(need) do if L.covers(big[i], c) then count[c] = count[c] + 1 end end
      search(now + price[i])
      for _, c in ipairs(need) do if L.covers(big[i], c) then count[c] = count[c] - 1 end end
      pick[#pick] = nil
    end
  end
  search(0)
  local P = {}
  for _, i in ipairs(best) do P[#P + 1] = big[i] end
  return ordered(P, n), steps <= 200000
end

-- kleinster Block um die Zeilen mit t[c]; zweites Ergebnis: genau diese Zeilen?
function L.hull(t, n)
  local full = (1 << n) - 1
  local one, zero, k = full, full, 0
  for c = 0, full do if t[c] then one, zero, k = one & c, zero & ~c, k + 1 end end
  if k == 0 then return nil end
  local mask = (one | zero) & full
  return { mask = mask, value = one & mask }, k == 1 << (n - bits(mask))
end

local function chain(op, T, none)
  if #T == 0 then return { op = none } end
  local a = T[1]
  for i = 2, #T do a = { op = op, a, T[i] } end
  return a
end
local function literals(p, n, flip)
  local T = {}
  for i = 1, n do
    if (p.mask >> (i - 1)) & 1 == 1 then
      local v = { op = "set", i = i }
      T[#T + 1] = ((p.value >> (i - 1)) & 1 == 1) ~= (flip or false) and v or { op = "not", v }
    end
  end
  return T
end
function L.term(p, n) return chain("and", literals(p, n), "all") end
function L.dnf(P, n)
  local T = {}
  for i, p in ipairs(P) do T[i] = L.term(p, n) end
  return chain("or", T, "empty")
end
function L.cnf(P, n)
  local T = {}
  for i, p in ipairs(P) do T[i] = chain("or", literals(p, n, true), "empty") end
  return chain("and", T, "all")
end

function L.steps(ast)
  local out, seen = {}, {}
  local function id(a)
    if a.op == "set" then return tostring(a.i) end
    return a.op .. "(" .. (a[1] and id(a[1]) or "") .. "," .. (a[2] and id(a[2]) or "") .. ")"
  end
  local function go(a)
    if a.op == "set" or a.op == "all" or a.op == "empty" then return end
    go(a[1])
    if a[2] then go(a[2]) end
    local k = id(a)
    if not seen[k] then seen[k] = true; out[#out + 1] = a end
  end
  go(ast)
  if #out == 0 then out[1] = ast end
  return out
end

------------------------------------------------------------------------
-- Syllogismen
------------------------------------------------------------------------
local quant = { all = "all", alle = "all", no = "no", keine = "no", kein = "no", some = "some", einige = "some" }
function L.statement(s)
  s = K.trim(s):gsub("%s+", " ")
  local q, a, b = s:match("^(%a+) (%S+) (%S+)$")
  q = q and quant[q:lower()]
  if not q then
    local neg
    q, a, neg, b = s:match("^(%a+) (%S+) (%a+) (%S+)$")
    q = q and (neg == "not" or neg == "nicht") and quant[q:lower()] == "some" and "somenot"
  end
  if not q then return nil, "erwartet: all M P, no M P, some M P oder some M not P" end
  return { q = q, a, b }
end
-- betroffene Bereiche: bei all und no muessen sie leer sein, sonst einer bewohnt
function L.cells(A, names)
  local i, j
  for k, s in ipairs(names) do
    if s == A[1] then i = k - 1 end
    if s == A[2] then j = k - 1 end
  end
  if not (i and j) then return nil, "'" .. (i and A[2] or A[1]) .. "' unbekannt" end
  local t = {}
  local inside = A.q == "no" or A.q == "some"
  for c = 0, (1 << #names) - 1 do
    t[c] = (c >> i) & 1 == 1 and ((c >> j) & 1 == 1) == inside
  end
  return t, A.q == "all" or A.q == "no"
end
-- Ohne Schluss: Gibt es ueberhaupt eine Belegung? Es genuegt, von allen nicht
-- ausdruecklich leeren Bereichen auszugehen: mehr Bewohner schaden nur leeren.
function L.follows(list, concl, names, nonempty)
  local m = (1 << #names) - 1
  local empty, some = {}, {}
  for _, A in ipairs(list) do
    local t, e = L.cells(A, names)
    if e then for c = 0, m do if t[c] then empty[c] = true end end else some[#some + 1] = t end
  end
  if nonempty then
    for i = 0, #names - 1 do
      local t = {}
      for c = 0, m do t[c] = (c >> i) & 1 == 1 end
      some[#some + 1] = t
    end
  end
  -- groesstes Modell, in dem zusaetzlich die Bereiche x leer sind
  local function model(x)
    local M = {}
    for c = 0, m do M[c] = not empty[c] and not (x and x[c]) end
    for _, t in ipairs(some) do
      local hit
      for c = 0, m do if t[c] and M[c] then hit = true end end
      if not hit then return nil end
    end
    return M
  end
  if not model() then return nil, "widerspruch" end
  if not concl then return true end
  local t, e = L.cells(concl, names)
  if e then       -- folgt genau dann, wenn alle Bereiche schon leer sind
    for c = 0, m do if t[c] and not empty[c] then return false, model() end end
    return true
  end
  local M = model(t)      -- Schluss falsch: alle Bereiche von t leer
  if M then return false, M end
  return true
end

return L
