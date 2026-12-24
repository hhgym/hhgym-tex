-- hhgym-base-infinite.lua -- Unendliche Mengen: Abzaehlen, Hilberts Hotel, Diagonalverfahren
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local I = require('hhgym-base-infinite')
--   I.step(r, c, order)      naechstes Feld im Gitter; order = zigzag, diagonal, square
--   I.cell(n, order), I.rank(r, c, order)   n-tes Feld und Platz eines Feldes
--   I.nth(menge, n, o)       n-tes Element von N, Z, NxN, Q+, Q oder eines Terms in n
--   I.index(menge, wert, o)  Platz eines Elements; o = {order=, zero=, start=}
--   I.list(menge, n, o)      die ersten n Elemente
--   I.term("2n+1")           Funktion n -> ganze Zahl oder nil
--   I.hotel(neu, regel)      Belegung: alt(n), neu(j [, bus]) -> Zimmer
--   I.digits(zahl, n, basis) Nachkommastellen eines Bruchs oder einer Ziffernfolge
-- Elemente sind Tabellen {p=, q=} (q = 1 bei ganzen Zahlen) oder {a=, b=} bei Paaren.
local I = {}
local K = require("hhgym-base")
local floor, max, abs = math.floor, math.max, math.abs

local function gcd(a, b) a, b = abs(a), abs(b) while b ~= 0 do a, b = b, a % b end return a end
I.gcd = gcd

------------------------------------------------------------------------
-- Wege durch das Gitter, Zeile r und Spalte c ab 1
------------------------------------------------------------------------
function I.step(r, c, order)
  if order == "diagonal" then
    if c == 1 then return 1, r + 1 end
    return r + 1, c - 1
  elseif order == "square" then     -- Quadrat m: gerade nach unten und links, ungerade umgekehrt
    local m = max(r, c)
    if m % 2 == 0 then
      if r < m then return r + 1, c elseif c > 1 then return r, c - 1 else return m + 1, 1 end
    end
    if c < m then return r, c + 1 elseif r > 1 then return r - 1, c else return 1, m + 1 end
  end
  if (r + c) % 2 == 1 then          -- zigzag: ungerade Summe nach unten
    if c == 1 then return r + 1, 1 end
    return r + 1, c - 1
  end
  if r == 1 then return 1, c + 1 end
  return r - 1, c + 1
end
function I.rank(r, c, order)
  if order == "square" then
    local m = max(r, c)
    local down = c == m and r or m + (m - c)            -- Platz im Quadrat, von (1,m) aus
    return (m - 1) ^ 2 // 1 | 0, (m % 2 == 0) and down or 2 * m - down
  end
  local s = r + c
  local before = (s - 2) * (s - 1) // 2
  if order == "diagonal" or s % 2 == 1 then return before, r end
  return before, c
end
do
  local parts = I.rank
  function I.rank(r, c, order) local a, b = parts(r, c, order) return math.tointeger(a + b) end
end
function I.cell(n, order)
  if order == "square" then
    local m = floor(math.sqrt(n - 1)) + 1
    while (m - 1) * (m - 1) >= n do m = m - 1 end
    while m * m < n do m = m + 1 end
    local k = n - (m - 1) * (m - 1)
    if m % 2 == 1 then k = 2 * m - k end
    if k <= m then return k, m end
    return m, 2 * m - k
  end
  local s = floor((math.sqrt(8 * n - 7) - 1) / 2)       -- volle Diagonalen davor
  while s * (s + 1) // 2 >= n do s = s - 1 end
  while (s + 1) * (s + 2) // 2 < n do s = s + 1 end
  local k = n - s * (s + 1) // 2
  local sum = s + 2
  if order == "diagonal" or sum % 2 == 1 then return k, sum - k end
  return sum - k, k
end

------------------------------------------------------------------------
-- Mengen
------------------------------------------------------------------------
local function int(n) return n % 2 == 0 and n // 2 or -(n // 2) end       -- 0, 1, -1, 2, -2, ..
local function intrank(z) return z > 0 and 2 * z or -2 * z + 1 end
I.int, I.intrank = int, intrank
local alias = { ["N"] = "N", ["Z"] = "Z", ["Q"] = "Q", ["Q^+"] = "Q+", ["Q+"] = "Q+", ["NxN"] = "NN", ["N^2"] = "NN", ["N\\timesN"] = "NN", ["N*N"] = "NN" }
function I.set(s)      -- Name der Menge oder nil (Term)
  s = K.stripbraces(tostring(s)):gsub("\\mathbb%s*{?(%a)}?", "%1"):gsub("[%s{}]", "")
  return alias[s]
end
-- Bruch in Zeile r, Spalte c des Gitters; dritter Wert: gekuerzt?
function I.fraction(set, r, c)
  local p = set == "Q" and int(c) or c
  return p, r, gcd(p, r) == 1
end
function I.term(s)
  s = K.stripbraces(tostring(s)):gsub("\\cdot", "*"):gsub("%s+", "")
  s = s:gsub("{", "("):gsub("}", ")"):gsub("(%d)([n%(])", "%1*%2"):gsub("n%(", "n*("):gsub("%)([%dn%(])", ")*%1")
  local env = K.mathenv("deg")
  local f = load("local n = ... return " .. s, "Term", "t", env)
  if not f then return nil end
  local ok, v = pcall(f, 1)
  if not ok or type(v) ~= "number" then return nil end
  return function(n)
    local ok2, y = pcall(f, n)
    if not ok2 or type(y) ~= "number" or y ~= y or abs(y) > 2 ^ 53 then return nil end
    local z = floor(y + 0.5)
    return abs(y - z) < 1e-9 and z or nil
  end
end
local LIMIT = 3000000        -- Felder, die beim Abzaehlen der Brueche durchlaufen werden
-- ruft f(n, r, c, p, q) fuer jeden gekuerzten Bruch auf, bis f true liefert
local function walk(set, o, f)
  local r, c, n = 1, 1, 0
  for _ = 1, LIMIT do
    local p, q, ok = I.fraction(set, r, c)
    if ok then n = n + 1 if f(n, r, c, p, q) then return true end end
    r, c = I.step(r, c, o.order)
  end
end
function I.nth(s, n, o)
  o = o or {}
  local set = I.set(s)
  n = n - (o.start or 1) + 1
  if n < 1 or n ~= floor(n) then return nil end
  n = math.tointeger(n)
  if set == "N" then return { p = n - 1 + (o.start or 1), q = 1 }
  elseif set == "Z" then return { p = int(n), q = 1 }
  elseif set == "NN" then local r, c = I.cell(n, o.order) return { a = c, b = r }
  elseif set then
    if set == "Q+" and o.zero then n = n - 1 if n == 0 then return { p = 0, q = 1 } end end
    local e
    walk(set, o, function(k, _, _, p, q) if k == n then e = { p = p, q = q } return true end end)
    return e
  end
  local f = I.term(s)
  local v = f and f(n - 1 + (o.start or 1))
  return v and { p = v, q = 1 }
end
function I.list(s, n, o)
  o = o or {}
  local set, L = I.set(s), {}
  if set == "Q" or set == "Q+" then
    if set == "Q+" and o.zero and n > 0 then L[1] = { p = 0, q = 1 } end
    local d = #L
    if n > d then walk(set, o, function(k, _, _, p, q) L[k + d] = { p = p, q = q } return k + d >= n end) end
    return L
  end
  for i = 1, n do
    L[i] = I.nth(s, i - 1 + (o.start or 1), o)
    if not L[i] then break end
  end
  return L
end
-- "3/4", "-2", "(2,3)" -> Element
function I.read(s)
  s = K.stripbraces(tostring(s)):gsub("%s+", "")
  local a, b = s:match("^%((%d+)[,;|](%d+)%)$")
  if a then return { a = math.tointeger(a), b = math.tointeger(b) } end
  a, b = s:match("^([%+%-]?%d+)/(%d+)$")
  if not a then a, b = s:match("^([%+%-]?%d+)$"), "1" end
  a, b = math.tointeger(tonumber(a)), math.tointeger(tonumber(b))
  if not a or not b or b == 0 then return nil end
  local g = gcd(a, b)
  return { p = a // g, q = b // g }
end
function I.index(s, value, o)
  o = o or {}
  local set, e, n = I.set(s), type(value) == "table" and value or I.read(value), nil
  if not e then return nil end
  if set == "NN" then
    if not e.a or e.a < 1 or e.b < 1 then return nil end
    n = I.rank(e.b, e.a, o.order)
  elseif not e.p then return nil
  elseif set == "N" then if e.q == 1 and e.p >= (o.start or 1) then return e.p end return nil
  elseif set == "Z" then if e.q ~= 1 then return nil end n = intrank(e.p)
  elseif set then
    local zero = set == "Q+" and o.zero
    if e.p == 0 and zero then n = 1
    elseif set == "Q+" and e.p <= 0 then return nil
    else
      local c = set == "Q" and intrank(e.p) or e.p
      walk(set, o, function(k, r2, c2) if r2 == e.q and c2 == c then n = k + (zero and 1 or 0) return true end end)
      if not n then return nil end
    end
  else
    local f = I.term(s)
    if not f or e.q ~= 1 then return nil end
    for i = o.start or 1, 100000 do if f(i) == e.p then return i end end
    return nil
  end
  return n + (o.start or 1) - 1
end

------------------------------------------------------------------------
-- Hilberts Hotel
------------------------------------------------------------------------
local primes = { 2 }
local function prime(k)
  while #primes < k do
    local x, ok = primes[#primes], nil
    repeat
      x, ok = x + 1, true
      for _, p in ipairs(primes) do if x % p == 0 then ok = false break end end
    until ok
    primes[#primes + 1] = x
  end
  return primes[k]
end
I.prime = prime
-- neu = {count=k} | {infinite=true} | {buses=k} | {buses=math.huge}
-- regel = nil oder Term fuer die alten Gaeste; bei unendlich vielen Bussen primes oder pairs.
-- Ergebnis h: h.old(n), h.new(j, bus) -> Zimmer; h.kind, h.formula
function I.hotel(new, rule)
  local h = {}
  if new.buses then
    local k = new.buses
    h.kind = "buses"
    if k == math.huge then
      h.rule = rule or "primes"
      if h.rule == "pairs" then
        h.new = function(j, b) return I.rank(b + 1, j, new.order) end
      elseif h.rule == "primes" then
        h.new = function(j, b)
          local p, v = prime(b + 1), 1
          for _ = 1, j do v = v * p if v > 1 << 52 then return nil end end
          return v
        end
      else return nil, "rule=" .. h.rule .. ": primes oder pairs" end
    else
      h.rule = "blocks"
      h.new = function(j, b) return (k + 1) * (j - 1) + b + 1 end
    end
    h.old = function(n) return h.new(n, 0) end
    return h
  end
  local k = new.count
  h.kind = new.infinite and "infinite" or "finite"
  h.formula = rule or (new.infinite and "2n" or k == 0 and "n" or "n+" .. k)
  local f = I.term(h.formula)
  if not f then return nil, "Regel '" .. tostring(rule) .. "' nicht lesbar" end
  h.old = f
  -- neue Gaeste beziehen der Reihe nach die freien Zimmer; geprueft werden die Zimmer
  -- der ersten FAR alten Gaeste
  local FAR, taken = 2000, {}
  for n = 1, FAR do
    local z = f(n)
    if not z and n > 30 then break end                    -- zu gross zum Rechnen, etwa 2^n
    if not z or z < 1 then return nil, "Regel '" .. h.formula .. "': Gast " .. n .. " bekommt kein Zimmer" end
    if taken[z] then return nil, "Regel '" .. h.formula .. "': zwei Gaeste in Zimmer " .. z end
    taken[z] = n
  end
  h.taken = taken
  local free = {}
  for z = 1, FAR do if not taken[z] then free[#free + 1] = z end end
  h.free = free
  if k and #free < k then return nil, "Regel '" .. h.formula .. "' macht nur " .. #free .. " Zimmer frei" end
  if new.infinite and (free[#free] or 0) < FAR / 2 then return nil, "Regel '" .. h.formula .. "' macht nicht unendlich viele Zimmer frei" end
  h.new = function(j) if not k or j <= k then return free[j] end end
  return h
end

------------------------------------------------------------------------
-- Diagonalverfahren
------------------------------------------------------------------------
-- n Nachkommastellen: "0.142", "1/7" (exakt), "01101" bei Basis 2
function I.digits(s, n, base)
  s = K.stripbraces(tostring(s)):gsub("%s+", "")
  local L = {}
  local p, q = s:match("^(%d+)/(%d+)$")
  if p then
    p, q = math.tointeger(tonumber(p)), math.tointeger(tonumber(q))
    if not p or not q or q == 0 or q > 1 << 48 then return nil end
    p = p % q
    for i = 1, n do p = p * base; L[i] = p // q; p = p % q end
    return L
  end
  local d = s:match("^%d*[%.,](%d*)$") or s:match("^(%d+)$")
  if not d then return nil end
  for i = 1, n do
    L[i] = math.tointeger(tonumber(d:sub(i, i))) or 0
    if L[i] >= base then return nil end
  end
  return L
end
-- neue Ziffer: a, ausser auf der Diagonale steht a, dann b
function I.other(d, a, b) return d == a and b or a end
return I
