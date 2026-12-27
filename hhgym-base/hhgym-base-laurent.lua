-- hhgym-base-laurent.lua -- Potenz- und Laurentreihen von Termen mit komplexen Zahlen, genau solange es geht
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local L = require("hhgym-base-laurent")        Zahlen aus hhgym-base-gaussian
--   s = L.of(baum, a, n, wert)    Reihe des Terms um die Stelle a mit etwa n Gliedern; baum wie bei hhgym-complex
--                                 (op = num | var | sum | prod | pow | fun); wert(name, z, t) berechnet fun-Werte.
--                                 Fehler als error({ text, art }): art = "branch" | "essential" | "zero" | "other"
--   s.v                           kleinster Exponent mit Koeffizient ungleich 0 (nil: Nullreihe)
--   s:at(k)                       Koeffizient von (z-a)^k; nil, wenn er nicht mehr berechnet ist
--   s.p                           ab diesem Exponenten sind keine Koeffizienten bekannt
local L = {}
L.__index = L
local G = require("hhgym-base-gaussian")
local abs, max, min, huge = math.abs, math.max, math.min, math.huge
local new, add, mul, div, neg, xy, zero = G.new, G.add, G.mul, G.div, G.neg, G.xy, G.iszero
local function fail(s, k) error({ s, k or "other" }, 0) end
local function size(z) local x, y = xy(z) return max(abs(x), abs(y)) end
local function O() return new(0) end

-- c[k] fuer v <= k < p; fuehrende Nullen weg
local function make(v, p, c)
  while v < p and zero(c[v] or O()) do c[v] = nil v = v + 1 end
  return setmetatable({ v = v < p and v or nil, lo = v, p = p, c = c }, L)
end
function L:at(k)
  if k >= self.p then return nil end
  return self.c[k] or O()
end
-- Summe, bei der Ausloeschung von Gleitkommazahlen als 0 gilt
local function collect(T)
  local s, big = O(), 0
  for _, z in ipairs(T) do s = add(s, z) big = max(big, size(z)) end
  if not G.exact(s) then
    local x, y = xy(s)
    local e = 1e-11 * big
    if abs(x) < e or abs(y) < e then s = new(abs(x) < e and 0 or s.re, abs(y) < e and 0 or s.im) end
  end
  return s
end
local function const(z, p) return make(0, p, { [0] = z }) end
local function sum(a, b)
  local v, p, c = min(a.lo, b.lo), min(a.p, b.p), {}
  for k = v, p - 1 do c[k] = collect { a.c[k] or O(), b.c[k] or O() } end
  return make(v, p, c)
end
local function scale(a, z)
  local c = {}
  for k, x in pairs(a.c) do c[k] = mul(x, z) end
  return make(a.lo, a.p, c)
end
local function product(a, b)
  local v, p, c = a.lo + b.lo, min(a.lo + b.p, b.lo + a.p), {}
  for k = v, p - 1 do
    local T = {}
    for i = a.lo, min(a.p - 1, k - b.lo) do
      local x, y = a.c[i], b.c[k - i]
      if x and y then T[#T + 1] = mul(x, y) end
    end
    c[k] = collect(T)
  end
  return make(v, p, c)
end
local function inverse(a)
  if not a.v then fail("Division durch 0", "zero") end
  local n, c = a.p - a.v, {}
  local q = div(new(1), a.c[a.v])
  c[-a.v] = q
  for k = 1, n - 1 do
    local T = {}
    for j = 1, k do
      local x = a.c[a.v + j]
      if x then T[#T + 1] = mul(x, c[-a.v + k - j]) end
    end
    c[-a.v + k] = neg(mul(q, collect(T)))
  end
  return make(-a.v, -a.v + n, c)
end
local function power(a, n)
  if n < 0 then return power(inverse(a), -n) end
  local r
  local b = a
  if n == 0 then return const(new(1), a.p - a.lo) end
  while n > 0 do
    if n % 2 == 1 then r = r and product(r, b) or b end
    n = n // 2
    if n > 0 then b = product(b, b) end
  end
  return r
end
local function real(n, d) return new(G.rdiv(G.real(n), G.real(d)), 0) end
-- exp(a) mit exp(a0) = z
local function exp(a, z)
  local c = { [0] = z }
  for k = 1, a.p - 1 do
    local T = {}
    for j = 1, k do if a.c[j] then T[#T + 1] = mul(real(j, k), mul(a.c[j], c[k - j])) end end
    c[k] = collect(T)
  end
  return make(0, a.p, c)
end
local i, half = new(0, 1), nil
local function trig(a, value, f)                                -- sin, cos, sinh, cosh aus exp
  half = half or real(1, 2)
  local turn = f == "sin" or f == "cos"
  local b = turn and scale(a, i) or a
  local z = b.c[0] or O()
  local e, g = exp(b, value("exp", z)), exp(scale(b, new(-1)), value("exp", neg(z)))
  if f == "cos" or f == "cosh" then return scale(sum(e, g), half) end
  local s = scale(sum(e, scale(g, new(-1))), half)
  return turn and scale(s, neg(i)) or s
end

function L.of(t, a, n, value)
  local function shift(w, name)                                 -- Argument einer Funktion: kein Pol erlaubt
    if w.lo < 0 and w.v then fail("wesentliche Singularitaet", "essential") end
    if w.p < 1 then fail("zu wenige Glieder") end
    return w
  end
  local function of(t)
    if t.op == "num" then return const(new(t.z.re, t.z.im), n) end
    if t.op == "var" then return make(0, n, { [0] = new(a.re, a.im), [1] = new(1) }) end
    if t.op == "pow" then return power(of(t[1]), t[2]) end
    if t.op == "sum" then
      local s
      for _, e in ipairs(t) do
        local w = of(e[2])
        if e[1] < 0 then w = scale(w, new(-1)) end
        s = s and sum(s, w) or w
      end
      return s
    end
    if t.op == "prod" then
      local s
      for _, e in ipairs(t) do
        local w = of(e[2])
        if e[1] then w = inverse(w) end
        s = s and product(s, w) or w
      end
      return s
    end
    local f = t[1]
    local w = of(t[2])
    if f == "exp" then shift(w) return exp(w, value("exp", w.c[0] or O())) end
    if f == "sin" or f == "cos" or f == "sinh" or f == "cosh" then return trig(shift(w), value, f) end
    if f == "tan" or f == "tanh" then
      shift(w)
      return product(trig(w, value, f == "tan" and "sin" or "sinh"), inverse(trig(w, value, f == "tan" and "cos" or "cosh")))
    end
    if f == "log" or f == "sqrt" or f == "power" then
      if w.v ~= 0 then fail("Verzweigungspunkt", "branch") end
      local c = { [0] = value(f, w.c[0], t) }
      local q = div(new(1), w.c[0])
      local r = f == "sqrt" and real(1, 2) or f == "power" and (t.num and t.num % 1 == 0 and t.den % 1 == 0 and real(math.tointeger(t.num), math.tointeger(t.den)) or new(t.n + 0.0)) or nil
      for k = 1, w.p - 1 do
        -- log: k w0 c_k = k w_k - Summe j c_j w_(k-j);  w^r: k w0 c_k = Summe (r j - (k - j)) w_j c_(k-j)
        local T = {}
        if not r then
          if w.c[k] then T[1] = mul(new(k), w.c[k]) end
          for j = 1, k - 1 do if w.c[k - j] then T[#T + 1] = neg(mul(new(j), mul(c[j], w.c[k - j]))) end end
        else
          for j = 1, k do if w.c[j] then T[#T + 1] = mul(add(mul(r, new(j)), new(j - k)), mul(w.c[j], c[k - j])) end end
        end
        c[k] = mul(mul(q, real(1, k)), collect(T))
      end
      return make(0, w.p, c)
    end
    fail(tostring(f) .. " hat keine Potenzreihe")
  end
  return of(t)
end
return L
