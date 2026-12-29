-- hhgym-complex-calc-iteration.lua -- Iteration z -> f(z) in der Zahlenebene: Bahn, Verhalten, Julia- und Mandelbrot-Menge
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local It = require("hhgym-complex-calc-iteration")
--   f: Funktion x, y -> u, v
--   It.quadratic(a, b)                     f(z) = z^2 + a+bi
--   It.orbit(f, x, y, n) -> { {x,y}, .. }  z_0 .. z_n, endet, wenn |z| > 1e6
--   art, p, ziel = It.fate(f, x, y)        "escape" (p: Schritte bis |z| > 1000), "cycle" (p: Laenge, ziel: Punkte),
--                                          "bounded" (kein Zyklus bis Laenge 64 gefunden)
--   It.escape(f, x, y, n) -> k             Schritte, bis |z| > 20 (gebrochen, damit Farben glatt sind); nil: bleibt
--   It.julia(a, b, n) -> g(x, y)           dasselbe fuer z^2+c, schneller
--   It.mandelbrot(n) -> g(a, b)            Schritte fuer den Start 0; nil: c gehoert zur Menge
local M = {}
local sqrt, log = math.sqrt, math.log
function M.quadratic(a, b) return function(x, y) return x * x - y * y + a, 2 * x * y + b end end
function M.orbit(f, x, y, n)
  local L = { { x, y } }
  for _ = 1, n do
    x, y = f(x, y)
    if x ~= x or y ~= y then break end
    L[#L + 1] = { x, y }
    if x * x + y * y > 1e12 then break end
  end
  return L
end
function M.fate(f, x, y)
  for k = 1, 4000 do
    x, y = f(x, y)
    if x ~= x or x * x + y * y > 1e6 then return "escape", k end
  end
  local a, b, P = x, y, { { x, y } }
  for p = 1, 64 do
    x, y = f(x, y)
    if x ~= x or x * x + y * y > 1e6 then return "escape", 4000 + p end
    if (x - a) ^ 2 + (y - b) ^ 2 < 1e-10 * (1 + a * a + b * b) then return "cycle", p, P end
    P[#P + 1] = { x, y }
  end
  return "bounded"
end
function M.escape(f, x, y, n)
  for k = 0, n do
    local q = x * x + y * y
    if q > 400 or q ~= q then
      if q ~= q or q > 1e300 then return k end
      return math.max(0, k - log(0.5 * log(q) / log(20)) / log(2))
    end
    x, y = f(x, y)
  end
  return nil
end
local function run(x, y, a, b, n)
  for k = 0, n do
    local u, v = x * x, y * y
    if u + v > 400 then return math.max(0, k - log(0.5 * log(u + v) / log(20)) / log(2)) end
    x, y = u - v + a, 2 * x * y + b
  end
  return nil
end
function M.julia(a, b, n) return function(x, y) return run(x, y, a, b, n) end end
function M.mandelbrot(n)
  return function(a, b)
    local p = (a - 0.25) ^ 2 + b * b
    local q = p * (p + a - 0.25)
    if q <= 0.25 * b * b or (a + 1) ^ 2 + b * b <= 0.0625 then return nil end   -- Kardioide und groesster Kreis
    return run(0, 0, a, b, n)
  end
end
return M
