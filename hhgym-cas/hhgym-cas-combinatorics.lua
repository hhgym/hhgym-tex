-- hhgym-cas-combinatorics.lua -- Abzaehlverfahren mit beliebig grossen Zahlen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local C = require('hhgym-cas-combinatorics')
--   C.count(n, k, order, repetition)   Anzahl der Auswahlen (grosse Zahl)
--   C.factorial(n), C.binomial(n, k), C.power(n, k), C.falling(n, k)
--   C.arrangements{3,2,1}              Anordnungen mit gleichen Elementen: 6!/(3! 2! 1!)
--   C.product{6,6,2}                   Produkt natuerlicher Zahlen
--   C.list(items, k, order, repetition, limit)   Auswahlen als Listen, dazu "abgeschnitten?"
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
return C
