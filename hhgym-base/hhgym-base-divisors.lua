-- hhgym-base-divisors.lua -- Teiler, Vielfache, Primfaktoren, ggT und kgV
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local N = require('hhgym-base-divisors')
--   N.factors(60)              {{p=2,e=2}, {p=3,e=1}, {p=5,e=1}}
--   N.primes(60 [, once])      {2,2,3,5} bzw. {2,3,5}
--   N.divisors(12)             {1,2,3,4,6,12}
--   N.gcd({12,18}), N.lcm({12,18})      N.lcm liefert nil ueber 2^53
--   N.cells({12,18})           cell[code] = Primfaktoren im Venn-Diagramm; Bit i-1: gehoert zu Zahl i
--   N.power(liste von Faktoren) -> "2^{2}\\cdot 3", N.product({2,2,3}) -> "2\\cdot 2\\cdot 3"
local N = {}
local limit = 2 ^ 53

function N.factors(n)
  local L, p = {}, 2
  while p * p <= n do
    local e = 0
    while n % p == 0 do n = n // p; e = e + 1 end
    if e > 0 then L[#L + 1] = { p = p, e = e } end
    p = p == 2 and 3 or p + 2
  end
  if n > 1 then L[#L + 1] = { p = n, e = 1 } end
  return L
end
function N.primes(n, once)
  local L = {}
  for _, f in ipairs(N.factors(n)) do for _ = 1, once and 1 or f.e do L[#L + 1] = f.p end end
  return L
end
function N.divisors(n)
  local L = { 1 }
  for _, f in ipairs(N.factors(n)) do
    local m, q = #L, 1
    for _ = 1, f.e do
      q = q * f.p
      for i = 1, m do L[#L + 1] = L[i] * q end
    end
  end
  table.sort(L)
  return L
end
local function gcd(a, b) while b ~= 0 do a, b = b, a % b end return a end
function N.gcd(L) local g = 0 for _, n in ipairs(L) do g = gcd(n, g) end return g end
function N.lcm(L)
  local v = 1
  for _, n in ipairs(L) do
    local q = n // gcd(v, n)
    if v > limit / q then return end
    v = v * q
  end
  return v
end
-- Der k-te Faktor p liegt in allen Zahlen, die p mindestens k-mal enthalten
function N.cells(L)
  local e, P = {}, {}
  for i, n in ipairs(L) do
    for _, f in ipairs(N.factors(n)) do
      if not e[f.p] then e[f.p] = {}; P[#P + 1] = f.p end
      e[f.p][i] = f.e
    end
  end
  table.sort(P)
  local cell = {}
  for _, p in ipairs(P) do
    local k = 1
    while true do
      local c = 0
      for i = 1, #L do if (e[p][i] or 0) >= k then c = c | 1 << (i - 1) end end
      if c == 0 then break end
      cell[c] = cell[c] or {}
      table.insert(cell[c], p)
      k = k + 1
    end
  end
  return cell
end
function N.power(F)
  local t = {}
  for i, f in ipairs(F) do t[i] = f.p .. (f.e > 1 and "^{" .. f.e .. "}" or "") end
  return #t > 0 and table.concat(t, "\\cdot ") or "1"
end
function N.product(L) return #L > 0 and table.concat(L, "\\cdot ") or "1" end
return N
