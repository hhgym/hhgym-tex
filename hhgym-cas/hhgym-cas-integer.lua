-- hhgym-cas-integer.lua -- ganze Zahlen beliebiger Groesse
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Nach luacas-integer.lua aus dem Paket luacas 1.0.2 von Evan Cochrane und Timothy All (LPPL 1.3c),
-- https://ctan.org/pkg/luacas . Uebernommen: Aufbau (Vorzeichen, Ziffernbloecke zur Basis 10^k), Addition und
-- Subtraktion ohne Vorzeichen, Potenzieren, powmod, Primzahltest. Geaendert: ohne globale Namen, Bloecke als
-- ganze Lua-Zahlen, Division und ggT blockweise (Knuth, Algorithmus D; Lehmer), Rest wie in Lua, Wurzel.
--
--   local I = require('hhgym-cas-integer')
--   I.new(5), I.new("-123456789012345678901234567890")     nil, wenn keine ganze Zahl
--   + - * ^ // %  == < <=     mit ganzen Lua-Zahlen mischbar (== nur unter grossen Zahlen);
--                             // und % runden wie in Lua nach unten
--   tostring(a), a:number()   Dezimalziffern, Lua-Zahl (gerundet, wenn noetig)
--   a:small()                 ganze Lua-Zahl oder nil, wenn a nicht in 64 Bit passt
--   a:abs(), a:digits(), a:iszero(), a.sign (-1, 0, 1)
--   I.divmod(a, b)            Quotient und Rest
--   I.gcd(a, b), I.lcm(a, b), I.sqrt(a) (abgerundet), I.powmod(a, k, m), I.isprime(a)
--   I.ratio(a, b)             a/b als Gleitkommazahl, auch wenn a und b dafuer zu gross sind
local I = {}
I.__index = I
local BASE, WIDTH = 10000000, 7
local max = math.max

-- Bloecke mit fuehrenden Nullen -> Zahl; 0 hat das Vorzeichen 0 und einen Block
local function make(t, sign)
  local n = #t
  while n > 1 and t[n] == 0 do t[n] = nil n = n - 1 end
  if n == 0 then t[1] = 0 end
  t.sign = (n <= 1 and t[1] == 0) and 0 or sign
  return setmetatable(t, I)
end

function I.new(v)
  if getmetatable(v) == I then return v end
  local t = {}
  if type(v) == "string" then
    local sg, s = v:match("^%s*([%+%-]?)(%d+)%s*$")
    if not s then return nil end
    for e = #s, 1, -WIDTH do t[#t + 1] = math.tointeger(tonumber(s:sub(max(1, e - WIDTH + 1), e))) end
    return make(t, sg == "-" and -1 or 1)
  end
  local n = math.tointeger(v)
  if not n then
    if type(v) == "number" and v == math.floor(v) and v - v == 0 then return I.new(("%.0f"):format(v)) end
    return nil
  end
  if n == math.mininteger then return I.new(tostring(n)) end
  local sign = n < 0 and -1 or 1
  n = n * sign
  repeat t[#t + 1] = n % BASE n = n // BASE until n == 0
  return make(t, sign)
end
local function lift(v)
  return getmetatable(v) == I and v or I.new(v) or error("hhgym-cas-integer: " .. tostring(v) .. " ist keine ganze Zahl", 0)
end

------------------------------------------------------------------------
-- Rechnen ohne Vorzeichen
------------------------------------------------------------------------
local function ucmp(a, b)
  if #a ~= #b then return #a < #b and -1 or 1 end
  for i = #a, 1, -1 do if a[i] ~= b[i] then return a[i] < b[i] and -1 or 1 end end
  return 0
end
local function uadd(a, b, sign)
  local r, c = {}, 0
  for i = 1, max(#a, #b) do
    local s = (a[i] or 0) + (b[i] or 0) + c
    if s >= BASE then r[i], c = s - BASE, 1 else r[i], c = s, 0 end
  end
  if c > 0 then r[#r + 1] = c end
  return make(r, sign)
end
local function usub(a, b, sign)         -- a >= b
  local r, c = {}, 0
  for i = 1, #a do
    local s = a[i] - (b[i] or 0) - c
    if s < 0 then r[i], c = s + BASE, 1 else r[i], c = s, 0 end
  end
  return make(r, sign)
end
local function add(a, b, sb)            -- a + b mit dem Vorzeichen sb fuer b
  if sb == 0 then return a end
  if a.sign == 0 then return sb == b.sign and b or -b end
  if a.sign == sb then return uadd(a, b, sb) end
  if ucmp(a, b) >= 0 then return usub(a, b, a.sign) end
  return usub(b, a, sb)
end
-- durch eine Zahl unter BASE
local function short(a, m)
  local q, c = {}, 0
  for i = #a, 1, -1 do
    local v = c * BASE + a[i]
    q[i], c = v // m, v % m
  end
  return q, c
end
-- Quotient und Rest der Betraege
local function udivmod(a, b)
  if ucmp(a, b) < 0 then return make({ 0 }, 1), make({ table.unpack(a) }, 1) end
  local n = #b
  if n == 1 then
    local q, r = short(a, b[1])
    return make(q, 1), make({ r }, 1)
  end
  local f = BASE // (b[n] + 1)          -- danach ist der hoechste Block von v mindestens BASE/2
  local u, v, c = {}, {}, 0
  for i = 1, #a do local x = a[i] * f + c u[i], c = x % BASE, x // BASE end
  u[#a + 1], c = c, 0
  for i = 1, n do local x = b[i] * f + c v[i], c = x % BASE, x // BASE end
  local v1, v2, q = v[n], v[n - 1], {}
  for j = #a - n, 0, -1 do
    local top = u[j + n + 1] * BASE + u[j + n]
    local g, r = top // v1, top % v1
    while g >= BASE or g * v2 > r * BASE + u[j + n - 1] do
      g, r = g - 1, r + v1
      if r >= BASE then break end
    end
    c = 0
    for i = 1, n do
      local x = u[j + i] - g * v[i] + c
      u[j + i], c = x % BASE, x // BASE   -- abgerundet, c <= 0
    end
    local x = u[j + n + 1] + c
    if x < 0 then                       -- g war um 1 zu gross
      g, c = g - 1, 0
      for i = 1, n do
        local y = u[j + i] + v[i] + c
        if y >= BASE then u[j + i], c = y - BASE, 1 else u[j + i], c = y, 0 end
      end
      x = x + c
    end
    u[j + n + 1], q[j + 1] = x, g
  end
  for i = #u, n + 1, -1 do u[i] = nil end
  return make(q, 1), make((short(u, f)), 1)
end

------------------------------------------------------------------------
-- Rechenzeichen
------------------------------------------------------------------------
function I.__unm(a) return make({ table.unpack(a) }, -a.sign) end
function I.__add(a, b) a, b = lift(a), lift(b) return add(a, b, b.sign) end
function I.__sub(a, b) a, b = lift(a), lift(b) return add(a, b, -b.sign) end
function I.__mul(a, b)
  a, b = lift(a), lift(b)
  if a.sign == 0 or b.sign == 0 then return make({ 0 }, 0) end
  local n, r = #a, {}
  for i = 1, n + #b do r[i] = 0 end
  for j = 1, #b do
    local y, c = b[j], 0
    if y ~= 0 then
      for i = 1, n do
        local x = r[i + j - 1] + a[i] * y + c
        r[i + j - 1], c = x % BASE, x // BASE
      end
      r[n + j] = c
    end
  end
  return make(r, a.sign * b.sign)
end
function I.divmod(a, b)
  a, b = lift(a), lift(b)
  if b.sign == 0 then error("hhgym-cas-integer: Division durch 0", 0) end
  local q, r = udivmod(a, b)
  if a.sign * b.sign < 0 then
    if r.sign ~= 0 then q, r = q + 1, usub(b, r, 1) end
    q = -q
  end
  return q, b.sign < 0 and -r or r
end
function I.__idiv(a, b) return (I.divmod(a, b)) end
function I.__mod(a, b) return (select(2, I.divmod(a, b))) end
function I.__pow(a, k)
  a = lift(a)
  k = getmetatable(k) == I and k:small() or math.tointeger(k)
  if not k or k < 0 then error("hhgym-cas-integer: Der Exponent muss eine natuerliche Zahl sein", 0) end
  local r = make({ 1 }, 1)
  while k > 0 do
    if k % 2 == 1 then r = r * a end
    k = k // 2
    if k > 0 then a = a * a end
  end
  return r
end
local function cmp(a, b)
  a, b = lift(a), lift(b)
  if a.sign ~= b.sign then return a.sign < b.sign and -1 or 1 end
  return ucmp(a, b) * (a.sign < 0 and -1 or 1)
end
I.cmp = cmp
function I.__eq(a, b) return cmp(a, b) == 0 end
function I.__lt(a, b) return cmp(a, b) < 0 end
function I.__le(a, b) return cmp(a, b) <= 0 end
function I.__tostring(a)
  local s = { (a.sign < 0 and "-" or "") .. a[#a] }
  for i = #a - 1, 1, -1 do s[#s + 1] = ("%07d"):format(a[i]) end
  return table.concat(s)
end
function I.__concat(a, b) return tostring(a) .. tostring(b) end

------------------------------------------------------------------------
-- Auskunft und Umwandlung
------------------------------------------------------------------------
function I:iszero() return self.sign == 0 end
function I:abs() return self.sign < 0 and -self or self end
function I:digits() return (#self - 1) * WIDTH + #tostring(self[#self]) end
function I:small()
  if #self > 3 or #self == 3 and self[3] >= 92233 then return nil end      -- unter 9,2233*10^18
  return self.sign * (((self[3] or 0) * BASE + (self[2] or 0)) * BASE + self[1])
end
function I:number() return tonumber(tostring(self)) end
-- fuehrende Ziffern und Zehnerexponent
local function lead(a)
  local n = #a
  if n <= 4 then return a:abs():number() * 1.0, 0 end
  return tonumber(("%d%07d%07d%07d"):format(a[n], a[n - 1], a[n - 2], a[n - 3])) * 1.0, (n - 4) * WIDTH
end
function I.ratio(a, b)
  a, b = lift(a), lift(b)
  if b.sign == 0 then error("hhgym-cas-integer: Division durch 0", 0) end
  local x, e = lead(a)
  local y, f = lead(b)
  local q, k = x / y * a.sign * b.sign, e - f
  if k == 0 then return q end
  if k < -300 then return q * 1e-300 * 10.0 ^ (k + 300) end
  return k > 0 and q * 10.0 ^ k or q / 10.0 ^ -k
end

------------------------------------------------------------------------
-- Teiler, Wurzel, Primzahlen
------------------------------------------------------------------------
-- A*a + B*b >= 0 mit |A|, |B| < 10^11
local function combine(A, a, B, b)
  local r, c = {}, 0
  for i = 1, #a do
    local x = A * a[i] + B * (b[i] or 0) + c
    r[i], c = x % BASE, x // BASE
  end
  if c > 0 then r[#r + 1] = c end
  return make(r, 1)
end
-- Euklid; viele Schritte rechnet er nur mit den fuehrenden Bloecken (Lehmer, Knuth 4.5.2, Algorithmus L)
function I.gcd(a, b)
  a, b = lift(a):abs(), lift(b):abs()
  if ucmp(a, b) < 0 then a, b = b, a end
  while b.sign ~= 0 do
    local n, A, B, C, D = #a, 1, 0, 0, 1
    if n <= 3 then
      local x, y = a:small(), b:small()
      if x and y then
        while y ~= 0 do x, y = y, x % y end
        return I.new(x)
      end
    end
    if n >= 3 and #b >= n - 1 then
      local f = BASE // (a[n] + 1)
      local x = (a[n] * BASE + a[n - 1]) * f + a[n - 2] * f // BASE
      local y = ((b[n] or 0) * BASE + b[n - 1]) * f + b[n - 2] * f // BASE
      while y + C ~= 0 and y + D ~= 0 do
        local q = (x + A) // (y + C)
        if q ~= (x + B) // (y + D) then break end
        A, C, B, D, x, y = C, A - q * C, D, B - q * D, y, x - q * y
      end
    end
    if B == 0 then a, b = b, select(2, udivmod(a, b))
    else a, b = combine(A, a, B, b), combine(C, a, D, b) end
  end
  return a
end
function I.lcm(a, b)
  a, b = lift(a):abs(), lift(b):abs()
  if a.sign == 0 or b.sign == 0 then return make({ 0 }, 0) end
  return a // I.gcd(a, b) * b
end
function I.sqrt(a)                      -- groesste ganze Zahl r mit r*r <= a (Heron, von oben)
  a = lift(a)
  if a.sign < 0 then return nil end
  if a.sign == 0 then return a end
  local r = I.new(10) ^ ((a:digits() + 1) // 2)
  while true do
    local s = (r + a // r) // 2
    if s >= r then return r end
    r = s
  end
end
function I.powmod(a, k, m)
  k, m = lift(k), lift(m)
  if k.sign < 0 then error("hhgym-cas-integer: Der Exponent muss eine natuerliche Zahl sein", 0) end
  a = lift(a) % m
  local r = I.new(1) % m
  while k.sign ~= 0 do
    local q, bit = short(k, 2)
    if bit == 1 then r = r * a % m end
    k = make(q, 1)
    if k.sign ~= 0 then a = a * a % m end
  end
  return r
end
-- Miller-Rabin mit den Primzahlen bis 41: sicher unter 3,3*10^24, darueber hinaus so gut wie sicher
local bases = { 2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37, 41 }
function I.isprime(a)
  a = lift(a)
  if a < 2 then return false end
  for _, p in ipairs(bases) do
    if select(2, short(a, p)) == 0 then return a:small() == p end
  end
  local n1 = a - 1
  local d, s = n1, 0
  while d[1] % 2 == 0 do d, s = d // 2, s + 1 end
  for _, p in ipairs(bases) do
    local x = I.powmod(p, d, a)
    local ok = x == n1 or x:small() == 1
    for _ = 1, s - 1 do
      if ok then break end
      x = x * x % a
      ok = x == n1
    end
    if not ok then return false end
  end
  return true
end
return I
