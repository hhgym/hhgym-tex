-- hhgym-cas-modular.lua -- Rechnen mit Restklassen modulo n
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local N = require('hhgym-cas-modular')
--   a = N.new(5, 7)            Restklasse 5 modulo 7; a.v Vertreter von 0 bis n-1, a.m Modul (ganze Lua-Zahlen, n < 2^31)
--   + - * / ^ ==, unaeres Minus, auch mit ganzen Lua-Zahlen und Bruechen gemischt (== nur unter Restklassen); / und negative
--                              Hochzahlen brechen ab, wenn es keinen Kehrwert gibt
--   N.inverse(a)               Kehrwert oder nil;  N.order(a): kleinstes k > 0 mit a^k = 1 oder nil
--   N.matrix({{1,2},{3,4}}, 7) Matrix aus Restklassen fuer hhgym-cas-matrix und hhgym-cas-linalg
--   N.phi(n), N.units(n), N.primitiveroot(n)      Eulersche Funktion, Einheiten, kleinste Primitivwurzel oder nil
--   x, m = N.congruences({ {2, 3}, {3, 5} })      x = 2 mod 3 und x = 3 mod 5: x = 8 mod 15; nil, wenn unloesbar
local N = {}
N.__index = N
local H = require("hhgym-cas-real")
local function fail(s) error("hhgym-cas-modular: " .. s, 0) end

function N.new(v, m)
  if m < 1 or m >= 2 ^ 31 then fail("der Modul muss zwischen 1 und 2^31 liegen") end
  return setmetatable({ v = v % m, m = m }, N)
end
local function lift(v, m)                  -- ganze Zahl oder Bruch aus hhgym-cas-rational
  if type(v) == "number" then return N.new(math.tointeger(v) or fail("nur ganze Zahlen"), m) end
  if getmetatable(v) == N then return v end
  if not v.n then fail("nur ganze Zahlen und Brueche") end
  return N.new(v.n, m) / N.new(v.d, m)
end
local function pair(a, b)
  local m = getmetatable(a) == N and a.m or b.m
  a, b = lift(a, m), lift(b, m)
  if a.m ~= b.m then fail("verschiedene Moduln " .. a.m .. " und " .. b.m) end
  return a, b, m
end
function N.__add(a, b)
  local m
  a, b, m = pair(a, b)
  return N.new(a.v + b.v, m)
end
function N.__sub(a, b)
  local m
  a, b, m = pair(a, b)
  return N.new(a.v - b.v, m)
end
function N.__mul(a, b)
  local m
  a, b, m = pair(a, b)
  return N.new(a.v * b.v, m)
end
function N.__unm(a) return N.new(-a.v, a.m) end
function N.__eq(a, b) return a.m == b.m and a.v == b.v end
function N.__tostring(a) return tostring(a.v) end
-- d = u a + w b
local function euclid(a, b)
  local u, w, x, y = 1, 0, 0, 1
  while b ~= 0 do local q = a // b a, b, u, w, x, y = b, a - q * b, x, y, u - q * x, w - q * y end
  return a, u, w
end
function N.inverse(a)
  local d, u = euclid(a.v, a.m)
  return d == 1 and N.new(u, a.m) or nil
end
function N.__div(a, b)
  a, b = pair(a, b)
  return a * (N.inverse(b) or fail(b.v .. " hat modulo " .. b.m .. " keinen Kehrwert"))
end
function N.__pow(a, k)
  if k < 0 then a, k = 1 / a, -k end
  local r = N.new(1, a.m)
  while k > 0 do
    if k % 2 == 1 then r = r * a end
    a, k = a * a, k // 2
  end
  return r
end
function N:iszero() return self.v == 0 end
function N:size() return self.v == 0 and 0 or N.inverse(self) and 1 or 1e-6 end       -- fuer die Wahl des Pivots
function N:conj() return self end
function N.matrix(A, m)
  local B = {}
  for i, r in ipairs(A) do B[i] = {} for j, v in ipairs(r) do B[i][j] = N.new(v, m) end end
  return B
end
function N.phi(n)
  local r, p, k = n, 2, n
  while p * p <= k do
    if k % p == 0 then r = r // p * (p - 1) while k % p == 0 do k = k // p end end
    p = p + 1
  end
  return k > 1 and r // k * (k - 1) or r
end
function N.order(a)
  if not N.inverse(a) then return nil end
  local r, one = N.phi(a.m), N.new(1, a.m)
  local k, p = r, 2                        -- Primfaktoren von phi so weit wie moeglich herausnehmen
  while p <= k do
    if p * p > k then p = k end
    if k % p == 0 then
      while k % p == 0 do k = k // p end
      while r % p == 0 and a ^ (r // p) == one do r = r // p end
    end
    p = p + 1
  end
  return r
end
function N.units(n) local L = {} for v = 0, n - 1 do if H.gcd(v, n) == 1 then L[#L + 1] = N.new(v, n) end end return L end
function N.primitiveroot(n)
  local phi = N.phi(n)
  -- es gibt sie genau fuer 1, 2, 4, p^k und 2 p^k mit ungeradem p
  local k = n % 2 == 0 and n // 2 or n
  if n > 4 then
    if k % 2 == 0 then return nil end
    local p = 3
    while p * p <= k and k % p ~= 0 do p = p + 2 end
    if k % p == 0 then while k % p == 0 do k = k // p end if k > 1 then return nil end end
  end
  for v = 0, n - 1 do local a = N.new(v, n) if N.order(a) == phi then return a end end
end
function N.congruences(L)
  local x, m = 0, 1
  for _, c in ipairs(L) do
    local r, n = c[1], c[2]
    local d, u = euclid(m, n)
    if (r - x) % d ~= 0 then return nil end
    local l = m // d * n
    if l >= 2 ^ 31 then fail("das Produkt der Moduln ist zu gross") end
    x = (x + m * ((r - x) // d * u % (n // d))) % l
    m = l
  end
  return x, m
end
return N
