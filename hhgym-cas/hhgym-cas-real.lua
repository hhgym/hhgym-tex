-- hhgym-cas-real.lua -- kleine Funktionen reeller und ganzer Zahlen, die in Lua fehlen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local R = require('hhgym-cas-real')
--   R.finite(x)             true, wenn x eine Zahl und weder nan noch unendlich ist
--   R.sign(x)               1, 0 oder -1
--   R.clamp(x, lo, hi)      auf [lo, hi] begrenzt, Vorgabe [-1, 1]
--   R.sinh, R.cosh, R.tanh, R.asinh
--   R.acosh(x)              0 fuer x < 1 (Rundungsfehler)
--   R.atanh(x)              +-inf fuer |x| >= 1
--   R.gcd(a, b), R.lcm(a, b)  nie negativ; ganze Zahlen bleiben ganze Zahlen
--   R.factorial(n)          Gleitkommazahl; genau mit beliebig vielen Stellen: hhgym-cas-combinatorics
--   R.ones(n)               Zahl der Einsen in der Dualdarstellung von n >= 0
local R = {}
local abs, exp, log, sqrt, huge = math.abs, math.exp, math.log, math.sqrt, math.huge

function R.finite(x) return type(x) == "number" and abs(x) < huge end        -- nan < huge ist falsch
function R.sign(x) return x > 0 and 1 or (x < 0 and -1 or 0) end
function R.clamp(x, lo, hi)
  lo, hi = lo or -1, hi or 1
  if x < lo then return lo elseif x > hi then return hi end
  return x
end

function R.sinh(x) return (exp(x) - exp(-x)) / 2 end
function R.cosh(x) return (exp(x) + exp(-x)) / 2 end
function R.tanh(x)
  if x > 20 then return 1 elseif x < -20 then return -1 end
  local a, b = exp(x), exp(-x)
  return (a - b) / (a + b)
end
function R.asinh(x)
  if x < 0 then return -log(-x + sqrt(x * x + 1)) end
  return log(x + sqrt(x * x + 1))
end
function R.acosh(x)
  if x < 1 then return 0 end
  return log(x + sqrt(x * x - 1))
end
function R.atanh(x)
  if x >= 1 then return huge elseif x <= -1 then return -huge end
  return log((1 + x) / (1 - x)) / 2
end

function R.gcd(a, b)
  a, b = abs(a), abs(b)
  while b ~= 0 do a, b = b, a % b end
  return a
end
function R.lcm(a, b)
  if a == 0 or b == 0 then return 0 end
  return abs(a) // R.gcd(a, b) * abs(b)
end
function R.factorial(n)
  local r = 1.0
  for i = 2, n do r = r * i end
  return r
end
function R.ones(n)
  local k = 0
  while n > 0 do k, n = k + (n & 1), n >> 1 end
  return k
end

return R
