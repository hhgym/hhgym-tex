-- hhgym-cas-expression.lua -- mit Termen rechnen: vereinfachen, ausmultiplizieren, faktorisieren, kuerzen, setzen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local E = require('hhgym-cas-expression')
--   t, C = E.parse("(x^2-1)/(x-1)", o)     vereinfachter Term x+1 und die Bedingungen, die ihm nicht mehr anzusehen sind:
--                                          Liste { t = Term, rel = "~=" | ">=" | ">" }, hier x-1 ~= 0; nil, Fehlertext
--       o.complex = true                   i ist die imaginaere Einheit, sonst rechnet das Modul mit reellen Zahlen
--       o.positive = { "x", .. }           diese Variablen sind positiv: sqrt(x^2) = x statt |x|
--       o.names = { a = Term }             Werte fuer Namen
--   E.new(v)                               Term aus Zahl, Bruch, Zahl aus hhgym-cas-gaussian oder Text;  E.var("x"), E.is(t)
--   + - * / ^ == und unaeres Minus         Division durch 0 ergibt einen Fehler
--   E.apply("sin", t)                      Funktion anwenden (Namen siehe unten)
--   t:iszero(), t:rational()               Bruch oder nil;  E.symbols(t): Liste der Variablen
--   E.value(t, { x = 2 })                  Lua-Zahl (nan ausserhalb des Definitionsbereichs)
--   E.subst(t, { x = Term })               einsetzen;  E.poly(t, "x"): { [0]=, .. } Koeffizienten und Grad oder nil
--   E.equal(a, b)                          true, false oder nil (nicht entschieden)
--   E.factor(t), E.apart(t, "x")           Produkt { c =, { t =, m = }, .. } und Partialbrueche { Term, .. }
--                                          Bedingungen auch { left =, right =, rel = } mit "==" "<" "<="
--   E.tex(t, o), E.factortex(t, o), E.aparttex(t, "x", o), E.conditiontex(C, o), E.text(t)     o.lang = "en": Punkt statt Komma
-- Ein Term ist ein gekuerzter Bruch num/den aus Polynomen (hhgym-cas-multipoly). Deren Variablen sind Buchstaben oder
-- Bausteine wie sqrt(x), |x|, sin(x), e^x, ln(x), pi. Alle Umformungen sind aequivalent: sqrt(x^2) = |x|.
-- Winkel im Bogenmass, 30° fuer Grad. Funktionen: sin cos tan cot sec csc, asin .. acsc, sinh cosh tanh, exp ln lg lb
-- log(b, x), sqrt cbrt root(x, n), abs, factorial.
local E = {}
E.__index = E
local M = require("hhgym-cas-multipoly")
local F = require("hhgym-cas-factor")
local Q = require("hhgym-cas-rational")
local I = require("hhgym-cas-integer")
local G = require("hhgym-cas-gaussian")
local R = require("hhgym-cas-reader")
local H = require("hhgym-cas-real")

local function fail(s) error({ s }, 0) end
local kernel = {}                          -- Name des Bausteins -> { fn =, a = Term, n = Zahl oder b = Term }
E.kernel = kernel
local state = {}                           -- waehrend des Lesens: positive, complex, conditions
local apply, reduce, power, new

------------------------------------------------------------------------
-- Terme
------------------------------------------------------------------------
local function raw(n, d) return setmetatable({ num = n, den = d }, E) end
local function cancel(n, d)
  if n:iszero() then return raw(n, M.new(1)) end
  local k = d:const()
  if k then return raw(n * (1 / k), M.new(1)) end
  local g = M.gcd(n, d)
  if not g:const() then n, d = M.divide(n, g), M.divide(d, g) end
  local c, r = d:primitive()
  return raw(n * (1 / c), r)
end
function E.is(t) return getmetatable(t) == E end
function E.var(v) return raw(M.var(v), M.new(1)) end
local function constant(q) return raw(M.new(q), M.new(1)) end
local function root(n) return apply("sqrt", constant(Q.new(n))) end
local function fromreal(a)
  if not a.t then fail("gerundete Zahlen gehen hier nicht") end
  local s = constant(0)
  for n, q in pairs(a.t) do s = s + (n == 1 and constant(q) or root(n) * constant(q)) end
  return s
end
function new(v)
  if E.is(v) then return v end
  if type(v) == "string" then
    local t, err = E.parse(v)
    return t or fail(err)
  end
  if M.is(v) then return reduce(v) end
  if G.is(v) then
    local x, y = fromreal(v.re), fromreal(v.im)
    return y:iszero() and x or x + y * E.var("i")
  end
  if type(v) == "number" and not math.tointeger(v) then
    local q = Q.parse(("%.15g"):format(v))
    if not q then fail("keine Zahl") end
    return constant(q)
  end
  if Q.is(v) and not Q.precise(v) then fail("gerundete Zahlen gehen hier nicht") end
  return constant(v)
end
E.new = new
-- Quadrate und hoehere Potenzen von Bausteinen aufloesen
local function rule(v)
  local k = kernel[v]
  if v == "i" then return 2, constant(-1) end
  if not k then return end
  if k.fn == "sqrt" then return 2, k.a end
  if k.fn == "root" then return k.n, k.a end
  if k.fn == "abs" then return 2, k.a * k.a end
  if k.fn == "sin" then return 2, 1 - apply("cos", k.a) ^ 2 end
end
function reduce(p)
  for _, v in ipairs(p:vars()) do
    local d = p:degree(v)
    if d > 1 then
      local n, u = rule(v)
      if n and d >= n then
        local C = p:coeffs(v)
        local r = constant(0)
        local P = { [0] = constant(1) }
        for k = 1, d // n do P[k] = P[k - 1] * u end
        for k = 0, d do if not C[k]:iszero() then r = r + reduce(C[k]) * P[k // n] * raw(M.var(v, k % n), M.new(1)) end end
        return r
      end
    end
  end
  return raw(p, M.new(1))
end
-- Nenner ohne Wurzeln aus Zahlen und ohne i
local function numeric(v)
  if v == "i" then return true end
  local k = kernel[v]
  return k and (k.fn == "sqrt" or k.fn == "root") and k.a:rational() ~= nil
end
local function quotient(n, d)              -- Polynome, in denen keine Regel mehr greift
  if d:iszero() then fail("Division durch 0") end
  for _, v in ipairs(d:vars()) do
    if numeric(v) then
      local C, m = d:coeffs(v)
      local f
      if m == 1 and C[0]:iszero() then f = M.var(v, rule(v) - 1)
      elseif rule(v) == 2 then f = C[0] - C[1] * M.var(v) end
      if f then return reduce(n * f) / reduce(d * f) end
    end
  end
  return cancel(n, d)
end
local function simple(p) for _, v in ipairs(p:vars()) do if kernel[v] or v == "i" then return false end end return true end
function E.__add(a, b)
  a, b = new(a), new(b)
  if a.den == b.den then
    local s = a.num + b.num
    return a.den:const() and raw(s, a.den) or cancel(s, a.den)
  end
  local n, d = a.num * b.den + b.num * a.den, a.den * b.den
  if simple(n) and simple(d) then return cancel(n, d) end
  n, d = reduce(n), reduce(d)
  return quotient(n.num * d.den, n.den * d.num)
end
function E.__unm(a) return raw(-a.num, a.den) end
function E.__sub(a, b) return new(a) + (-new(b)) end
function E.__mul(a, b)
  a, b = new(a), new(b)
  local n, d = a.num * b.num, a.den * b.den
  if simple(n) and simple(d) then return d:const() and raw(n, d) or cancel(n, d) end
  n, d = reduce(n), reduce(d)
  if n.den:const() and d.den:const() and d.num:const() then return n * constant(1 / d.num:const()) end
  return quotient(n.num * d.den, n.den * d.num)
end
-- reduce ruft * mit schon einfachen Teilen auf; ein Produkt ohne neue Quadrate endet hier
do
  local general = E.__mul
  function E.__mul(a, b)
    a, b = new(a), new(b)
    if a.den:const() and b.den:const() then
      local p, open = a.num * b.num, false
      for _, v in ipairs(p:vars()) do
        local d = p:degree(v)
        if d > 1 then local n = rule(v) if n and d >= n then open = true end end
      end
      if not open then return raw(p, M.new(1)) end
      return reduce(p)
    end
    return general(a, b)
  end
end
function E.__div(a, b)
  a, b = new(a), new(b)
  if b.num:iszero() then fail("Division durch 0") end
  local c = b.den:const() and b.num:const()
  if c then return raw(a.num * (1 / c), a.den) end
  local n, d = a.num * b.den, a.den * b.num
  if simple(n) and simple(d) then return cancel(n, d) end
  n, d = reduce(n), reduce(d)
  return quotient(n.num * d.den, n.den * d.num)
end
function E.__eq(a, b) return a.num == b.num and a.den == b.den end
function E:iszero() return self.num:iszero() end
function E:rational() return self.den:const() and self.num:const() or nil end
E.expression = true                        -- Zeichen fuer hhgym-cas-gaussian und -rational
local function symbols(t, seen)
  for _, p in ipairs { t.num, t.den } do
    for _, v in ipairs(p:vars()) do
      local k = kernel[v]
      if k then symbols(k.a, seen) if k.b then symbols(k.b, seen) end elseif v ~= "pi" and v ~= "i" then seen[v] = true end
    end
  end
  return seen
end
function E.symbols(t)
  local L = {}
  for v in pairs(symbols(new(t), {})) do L[#L + 1] = v end
  table.sort(L)
  return L
end
function E.has(t, x) return symbols(new(t), {})[x] ~= nil end   -- kommt x in t vor?
local function hassymbols(t) return next(symbols(t, {})) ~= nil end
local function hasi(t)
  for _, p in ipairs { t.num, t.den } do for _, v in ipairs(p:vars()) do if v == "i" or kernel[v] and hasi(kernel[v].a) then return true end end end
  return false
end

------------------------------------------------------------------------
-- Zahlenwert
------------------------------------------------------------------------
local tofloat = {
  sqrt = math.sqrt, abs = math.abs, sin = math.sin, cos = math.cos, exp = math.exp,
  ln = function(x) return x > 0 and math.log(x) or 0 / 0 end, lg = function(x) return x > 0 and math.log(x, 10) or 0 / 0 end,
  lb = function(x) return x > 0 and math.log(x, 2) or 0 / 0 end, asin = math.asin, acos = math.acos, atan = math.atan,
  acot = function(x) return math.pi / 2 - math.atan(x) end, asec = function(x) return math.acos(1 / x) end, acsc = function(x) return math.asin(1 / x) end,
  sinh = H.sinh, cosh = H.cosh, tanh = H.tanh,
  factorial = function(x) return x >= 0 and x == math.floor(x) and x < 171 and H.factorial(math.tointeger(x)) + 0.0 or 0 / 0 end }
function E.value(t, env)
  t, env = new(t), env or {}
  local V = setmetatable({ pi = math.pi }, { __index = function(_, v)
    local k = kernel[v]
    if not k then return env[v] end
    local a = E.value(k.a, env)
    if k.fn == "root" then return a < 0 and k.n % 2 == 1 and -(-a) ^ (1 / k.n) or a ^ (1 / k.n) end
    if k.fn == "pow" then return a ^ E.value(k.b, env) end
    if k.fn == "log" then return math.log(E.value(k.b, env)) / math.log(a) end
    return tofloat[k.fn](a)
  end })
  return t.num:eval(V) / t.den:eval(V)
end
-- fuer hhgym-cas-matrix: Zahlen sind als Pivot besser als Terme mit Variablen
function E:size()
  if self.num:iszero() then return 0 end
  if hassymbols(self) then return 1e-6 end
  if hasi(self) then
    local a, b = E.value(E.subst(self, { i = 0 })), E.value((self - E.subst(self, { i = 0 })) / E.var("i"))
    return math.sqrt(a * a + b * b)
  end
  return math.abs(E.value(self))
end
function E:conj() return hasi(self) and E.subst(self, { i = -E.var("i") }) or self end

------------------------------------------------------------------------
-- Funktionen
------------------------------------------------------------------------
local function base(fn, a, extra)
  local name = fn .. "(" .. E.text(a) .. (extra and "," .. (E.is(extra) and E.text(extra) or extra) or "") .. ")"
  if not kernel[name] then kernel[name] = { fn = fn, a = a, n = not E.is(extra) and extra or nil, b = E.is(extra) and extra or nil } end
  return E.var(name)
end
local function condition(t, rel)
  if state.conditions then table.insert(state.conditions, { t = t, rel = rel }) end
end
-- Vorzeichen eines Polynoms, soweit man es ihm ansieht: 1 (> 0), 0 (>= 0) oder nil
local function nonnegative(p)
  local strict = false
  for _, s in pairs(p.t) do
    if Q.cmp(s.c, 0) < 0 then return nil end
    local all = true
    for v, k in pairs(s.e) do
      local b = kernel[v]
      local above = v == "pi" or state.positive and state.positive[v] or b and (b.fn == "exp" or b.fn == "pow" or b.fn == "cosh")
      local atleast = b and (b.fn == "sqrt" or b.fn == "abs")
      local fixed = b and b.fn == "sqrt" and b.a:rational()
      if k % 2 == 1 and not above and not atleast then return nil end
      if not above and not fixed then all = false end
    end
    strict = strict or all
  end
  return strict and 1 or 0
end
-- Ist t sicher positiv? Parameter aus o.positive gelten als positiv
function E.above(t, o)
  local old = state.positive
  state.positive = setmetatable({}, { __index = old })
  for _, v in ipairs(o and o.positive or {}) do state.positive[v] = true end
  local a, b = nonnegative(t.num), nonnegative(t.den)
  state.positive = old
  return a == 1 and b == 1
end
-- ganze Zahl > 0 als { [Primzahl] = Hochzahl }; ein grosser Rest bleibt am Stueck
local function primes(n)
  local L, k = {}, n:small()
  if not k then return { [n] = 1 } end
  local p = 2
  while p * p <= k and p < 100000 do
    while k % p == 0 do L[p] = (L[p] or 0) + 1 k = k // p end
    p = p + (p == 2 and 1 or 2)
  end
  if k > 1 then L[k] = (L[k] or 0) + 1 end
  return L
end
-- n-te Wurzel aus einem Bruch > 0
local function numberroot(q, n)
  local a, b = Q.parts(q)
  local out, r = Q.new(1), constant(1)
  local whole = {}
  for p, k in pairs(primes(a * b ^ (n - 1))) do whole[#whole + 1] = { p, k } end
  table.sort(whole, function(u, v) return I.new(u[1]) < I.new(v[1]) end)
  for _, w in ipairs(whole) do
    local p = Q.new(w[1], 1)
    out = out * p ^ (w[2] // n)
    if w[2] % n > 0 then
      if n == 2 then r = r * base("sqrt", constant(p))
      else
        local g = H.gcd(w[2] % n, n)       -- 4^(1/4) = 2^(1/2)
        r = r * (g > 1 and power(numberroot(p, n // g), w[2] % n // g) or power(base("root", constant(p), n), w[2] % n))
      end
    end
  end
  return r * constant(out / Q.new(b, 1))
end
local function sign(t)                     -- Vorzeichen eines Terms ohne Variablen
  local x = E.value(t)
  if x ~= x then return nil end
  return x > 0 and 1 or x < 0 and -1 or 0
end
local fun = {}
function fun.abs(a)
  local q = a:rational()
  if q then return Q.cmp(q, 0) < 0 and -a or a end
  if hasi(a) then return fun.sqrt(a * a:conj()) end
  if not hassymbols(a) then return sign(a) < 0 and -a or a end
  local r = constant(1)
  for i, p in ipairs { a.num, a.den } do
    local c, L = F.squarefree(p)
    local s = constant(Q.cmp(c, 0) < 0 and -c or c)
    local rest = M.new(1)
    for _, f in ipairs(L) do
      if nonnegative(f.p) or f.m % 2 == 0 then s = s * reduce(f.p ^ f.m)
      else
        s = s * reduce(f.p ^ (f.m - 1))
        rest = rest * f.p
      end
    end
    for _, v in ipairs(rest:vars()) do     -- |x (x-1)| = |x| |x-1|
      local x = M.divide(rest, M.var(v))
      if x then rest = x s = s * base("abs", E.var(v)) end
    end
    if not rest:const() then s = s * base("abs", raw(rest, M.new(1))) end
    r = i == 1 and r * s or r / s
  end
  return r
end
function fun.sqrt(a) return fun.root(a, constant(2)) end
function fun.cbrt(a) return fun.root(a, constant(3)) end
-- sqrt(a + b sqrt(c)) = sqrt(x) + sqrt(y), wenn a^2 - b^2 c ein Quadrat ist
local function denest(a)
  local T = a.num:terms()
  if #T ~= 2 then return nil end
  local p, q = T[1], T[2]
  if next(p.e) ~= nil then p, q = q, p end
  if next(p.e) ~= nil or Q.cmp(p.c, 0) <= 0 then return nil end
  local x, y = p.c, q.c * q.c              -- y = (b sqrt(c))^2
  for v in pairs(q.e) do
    if not numeric(v) or kernel[v].fn ~= "sqrt" then return nil end
    y = y * kernel[v].a:rational()
  end
  local w = Q.cmp(x * x, y) >= 0 and F.rootof(x * x - y)
  if not w then return nil end
  local u, v = fun.sqrt(constant((x + w) / 2)), fun.sqrt(constant((x - w) / 2))
  return Q.cmp(q.c, 0) < 0 and u - v or u + v
end
function fun.root(a, k)
  local n = k:rational()
  n = n and Q.exact(n) and n.d == 1 and n.n
  if not n or n < 1 then fail("Wurzelexponent muss eine natuerliche Zahl sein") end
  if n == 1 or a:iszero() then return a end
  local even = n % 2 == 0
  local q = a:rational()
  if q and Q.cmp(q, 0) < 0 then
    if not even then return -fun.root(-a, k) end
    if n == 2 and state.complex then return E.var("i") * fun.root(-a, k) end
    fail("Wurzel aus einer negativen Zahl")
  end
  if q then return numberroot(q, n) end
  if not hassymbols(a) and not hasi(a) then
    local s = sign(a)
    if s < 0 and even then if n == 2 and state.complex then return E.var("i") * fun.root(-a, k) end fail("Wurzel aus einer negativen Zahl") end
    local r = n == 2 and a.den:const() and denest(a)
    if r then return r end
  end
  if even then condition(a, ">=") end
  -- sqrt(num/den) = sqrt(num den) / |den|
  local c, L = F.squarefree(a.num * a.den ^ (n - 1))
  local out, inner = constant(1), M.new(1)
  for _, f in ipairs(L) do
    local p = reduce(f.p ^ (f.m // n))
    if f.m >= n then out = out * ((even and (f.m // n) % 2 == 1) and fun.abs(p) or p) end
    inner = inner * f.p ^ (f.m % n)
  end
  if Q.cmp(c, 0) < 0 then
    c = -c
    if even then inner = -inner else out = -out end
  end
  out = out * numberroot(c, n)
  if not inner:const() then
    local e = {}                           -- e^(2x): Exponent teilen, Rest unter der Wurzel
    for _, v in ipairs(inner:vars()) do
      local b = kernel[v]
      if b and (b.fn == "exp" or b.fn == "pow") then
        local m = 0
        while M.divide(inner, M.var(v)) do inner, m = M.divide(inner, M.var(v)), m + 1 end
        if m > 0 then e[#e + 1] = b.fn == "exp" and fun.exp(b.a * Q.new(m, n)) or fun.pow(b.a, b.b * Q.new(m, n)) end
      end
    end
    for _, x in ipairs(e) do out = out * x end
  end
  local w = inner:const()
  if w then out = out * fun.root(constant(w), k)
  else out = out * base(n == 2 and "sqrt" or "root", reduce(inner), n > 2 and n or nil) end
  if a.den:const() then return out / constant(a.den:const()) end
  return out / (even and fun.abs(raw(a.den, M.new(1))) or raw(a.den, M.new(1)))
end
-- Summanden eines Terms mit konstantem Nenner: Bruch und Term mit Koeffizient 1
local function summands(t)
  local L = {}
  for _, s in ipairs(t.num:terms()) do L[#L + 1] = { c = s.c, e = s.e, t = raw(M.new(1), M.new(1)) } local m = M.new(1) for v, k in pairs(s.e) do m = m * M.var(v, k) end L[#L].t = raw(m, M.new(1)) end
  return L
end
local function unit(c) return Q.exact(c) and c.n and math.abs(c.n) < 1000 and c.n or nil end
function fun.exp(a)
  if a:iszero() then return constant(1) end
  if not a.den:const() then
    if Q.cmp(a.num:lead().c, 0) < 0 then return 1 / base("exp", -a) end
    return base("exp", a)
  end
  local r = constant(1)
  for _, s in ipairs(summands(a)) do
    local l
    for v, k in pairs(s.e) do if kernel[v] and kernel[v].fn == "ln" and k == 1 then l = v end end
    if s.e.i then                          -- e^(iw) = cos w + i sin w
      local w = a.num and s.t * constant(s.c) / E.var("i")
      r = r * (fun.cos(w) + E.var("i") * fun.sin(w))
    elseif l and s.t == E.var(l) then r = r * fun.pow(kernel[l].a, constant(s.c))
    else
      local n = unit(s.c)
      if n then r = r * power(base("exp", s.t * constant(Q.new(1, s.c.d))), n)
      else r = r * base("exp", s.t * constant(s.c)) end
    end
  end
  return r
end
-- groesstes k mit q = r^k fuer einen Bruch q > 0, q ~= 1
local function perfect(q)
  local a, b = Q.parts(q)
  local k = 0
  for _, n in ipairs { a, b } do for p, e in pairs(primes(n)) do if n ~= I.new(1) then k = H.gcd(k, e) end end end
  if k <= 1 then return q, 1 end
  local r = numberroot(q, k):rational()
  return r or q, r and k or 1
end
function power(a, n)
  if n < 0 then
    if a:iszero() then fail("Division durch 0") end
    return constant(1) / power(a, -n)
  end
  local r = constant(1)
  while n > 0 do
    if n % 2 == 1 then r = r * a end
    n = n // 2
    if n > 0 then a = a * a end
  end
  return r
end
function fun.pow(a, b)
  local q, k = a:rational(), b:rational()
  if k then
    if not Q.exact(k) or math.abs(k.n) > 1000 then fail("Hochzahl zu gross") end
    if k.d == 1 then
      if k.n < 0 then condition(a, "~=") end
      return power(a, k.n)
    end
    condition(a, k.n < 0 and ">" or ">=")
    if q and Q.cmp(q, 0) < 0 and not state.complex then fail("Potenz einer negativen Zahl mit gebrochener Hochzahl") end
    return power(fun.root(a, constant(Q.new(k.d))), k.n)
  end
  if q and Q.cmp(q, 0) == 0 then fail("0 mit variabler Hochzahl") end
  if q and Q.cmp(q, 0) < 0 then fail("Potenz einer negativen Zahl mit variabler Hochzahl") end
  if q == Q.new(1) then return a end
  if a == E.var("exp(1)") then return fun.exp(b) end
  if q then
    local r, m = perfect(q)
    if Q.cmp(r, 1) < 0 then r, m = 1 / r, -m end
    a, b = constant(r), b * m
  else condition(a, ">") end
  if not b.den:const() then return base("pow", a, b) end
  local r = constant(1)
  for _, s in ipairs(summands(b)) do
    if next(s.e) == nil then r = r * fun.pow(a, constant(s.c))
    else
      local n = unit(s.c)
      if n then r = r * power(base("pow", a, s.t * constant(Q.new(1, s.c.d))), n) else r = r * base("pow", a, s.t * constant(s.c)) end
    end
  end
  return r
end
-- Logarithmus: Zahlen als Potenz der Basis, e^x und Wurzeln herausziehen
local function logarithm(fn, a, b)
  local q = a:rational()
  if q and Q.cmp(q, 0) <= 0 or not q and not hassymbols(a) and not hasi(a) and sign(a) <= 0 then fail("Logarithmus nur von positiven Zahlen") end
  if q == Q.new(1) then return constant(0) end
  local function atom(x) return base(fn, x, b) end
  if fn == "log" then atom = function(x) return base("log", b, x) end end
  local number = fn == "lg" and Q.new(10) or fn == "lb" and Q.new(2) or b and b:rational()
  if q then
    local r, k = perfect(q)
    if number then
      local s, m = perfect(number)
      if r == s then return constant(Q.new(k, m)) elseif r == 1 / s then return constant(Q.new(-k, m)) end
    end
    if Q.cmp(r, 1) < 0 and Q.parts(r) == I.new(1) then r, k = 1 / r, -k end
    return atom(constant(r)) * k
  end
  condition(a, ">")
  local T = a.num:terms()
  if fn == "ln" and #T == 1 and a.den:const() or fn == "ln" and a.num:const() and #a.den:terms() == 1 then
    local up = a.den:const() and a.num or a.den
    local t, ok = up:terms()[1], true
    for v in pairs(t.e) do local k = kernel[v] ok = ok and k and (k.fn == "exp" or k.fn == "sqrt" or k.fn == "pow") end
    if ok then
      local s = constant(0)
      for v, m in pairs(t.e) do
        local k = kernel[v]
        s = s + (k.fn == "exp" and k.a or k.fn == "sqrt" and logarithm("ln", k.a) / 2 or k.b * logarithm("ln", k.a)) * m
      end
      if not a.den:const() then s = -s end
      local c = constant(up == a.num and t.c or a.num:const() / t.c)
      return c:rational() == Q.new(1) and s or s + logarithm("ln", c)
    end
  end
  return atom(a)
end
function fun.ln(a) return logarithm("ln", a) end
function fun.lg(a) return logarithm("lg", a) end
function fun.lb(a) return logarithm("lb", a) end
function fun.log(b, a)
  if not a then return logarithm("ln", b) end
  local q = b:rational()
  if q and (Q.cmp(q, 0) <= 0 or q == Q.new(1)) then fail("Basis des Logarithmus muss positiv und ungleich 1 sein") end
  if q == Q.new(10) then return logarithm("lg", a) elseif b == E.var("exp(1)") then return logarithm("ln", a) end
  if not q then condition(b, ">") condition(b - 1, "~=") end
  return logarithm("log", a, b)
end
-- Winkel als Vielfaches von pi und Rest
local function angle(a)
  if not a.den:const() then return Q.new(0), a end
  local r = Q.new(0)
  for _, s in ipairs(a.num:terms()) do if s.e.pi == 1 and next(s.e, next(s.e)) == nil then r = s.c end end
  return r, a - constant(r) * E.var("pi")
end
local function exactangle(r) return Q.exact(r) and 12 % r.d == 0 end
local function negative(a) return Q.cmp(a.num:lead().c, 0) < 0 end
function fun.sin(a)
  local r, w = angle(a)
  if w:iszero() and exactangle(r) then return fromreal(G.sind(G.real(r * 180))) end
  if r.d == 2 or r.d == 1 and r.n ~= 0 then
    local k = r.n * (2 // r.d) % 4         -- Viertelumdrehungen
    local f = k % 2 == 1 and fun.cos(w) or fun.sin(w)
    return k >= 2 and -f or f
  end
  if negative(a) then return -base("sin", -a) end
  return base("sin", a)
end
function fun.cos(a)
  local r, w = angle(a)
  if w:iszero() and exactangle(r) then return fromreal(G.cosd(G.real(r * 180))) end
  if r.d == 2 or r.d == 1 and r.n ~= 0 then
    local k = r.n * (2 // r.d) % 4
    local f = k % 2 == 1 and fun.sin(w) or fun.cos(w)
    return (k == 1 or k == 2) and -f or f
  end
  return base("cos", negative(a) and -a or a)
end
local function over(a, b)
  if b:iszero() then fail("hier nicht definiert") end
  condition(b, "~=")
  return a / b
end
function fun.tan(a) return over(fun.sin(a), fun.cos(a)) end
function fun.cot(a) return over(fun.cos(a), fun.sin(a)) end
function fun.sec(a) return over(constant(1), fun.cos(a)) end
function fun.csc(a) return over(constant(1), fun.sin(a)) end
-- Umkehrfunktionen: bekannte Winkel sind Vielfache von pi/12
local inverse = { asin = { "sin", -6, 6 }, acos = { "cos", 0, 12 }, atan = { "tan", -5, 5 }, acot = { "cot", 1, 11 } }
for name, d in pairs(inverse) do
  fun[name] = function(a)
    if not hassymbols(a) then
      if d[1] == "sin" or d[1] == "cos" then if math.abs(E.value(a)) > 1 + 1e-12 then fail(name .. " nur fuer Zahlen von -1 bis 1") end end
      for k = d[2], d[3] do
        local w = E.var("pi") * Q.new(k, 12)
        if fun[d[1]](w) == a then return w end
      end
    elseif d[1] == "sin" or d[1] == "cos" then condition(1 - a * a, ">=") end
    if (name == "asin" or name == "atan") and negative(a) then return -base(name, -a) end
    return base(name, a)
  end
end
function fun.asec(a) return fun.acos(over(constant(1), a)) end
function fun.acsc(a) return fun.asin(over(constant(1), a)) end
for _, name in ipairs { "sinh", "cosh", "tanh" } do
  fun[name] = function(a)
    if a:iszero() then return constant(name == "cosh" and 1 or 0) end
    if negative(a) then return name == "cosh" and base(name, -a) or -base(name, -a) end
    return base(name, a)
  end
end
function fun.factorial(a)
  local q = a:rational()
  if not q then return base("factorial", a) end
  if q.d ~= 1 or q.n < 0 or q.n > 400 then fail("Fakultaet nur von natuerlichen Zahlen bis 400") end
  local r = I.new(1)
  for k = 2, q.n do r = r * k end
  return constant(Q.new(r, 1))
end
for long, short in pairs { arcsin = "asin", arccos = "acos", arctan = "atan", arccot = "acot", arcsec = "asec", arccsc = "acsc" } do fun[long] = fun[short] end
function apply(name, ...)
  local f = fun[name]
  if not f then fail("die Funktion " .. name .. " ist unbekannt") end
  return f(...)
end
function E.apply(name, ...)
  local A = { ... }
  for i, a in ipairs(A) do A[i] = new(a) end
  return apply(name, table.unpack(A))
end
function E.__pow(a, b) return fun.pow(new(a), new(b)) end

------------------------------------------------------------------------
-- Lesen, Einsetzen, Vergleichen
------------------------------------------------------------------------
local function known(o)
  return function(w)
    if o.names and o.names[w] then return "value" end
    if w == "i" and o.complex then return "value" end
    return fun[w] and "fun" or (w == "pi" or w == "e") and "value" or nil
  end
end
local function build(t, o)
  local function go(t)
    local k = t.op
    if k == "num" then return constant((Q.parse(t.s))) end
    if k == "name" then
      if o.names and o.names[t.name] then return new(o.names[t.name]) end
      if t.name == "e" then return base("exp", constant(1)) end
      return E.var(t.name)
    end
    if k == "neg" then return -go(t.a) end
    if k == "deg" then return go(t.a) * E.var("pi") / 180 end
    if k == "call" then
      local A = {}
      for i, a in ipairs(t.args) do A[i] = go(a) end
      local two = t.name == "root"
      if #A ~= (two and 2 or 1) and not (t.name == "log" and #A == 2) then fail(t.name .. " hat hier die falsche Zahl von Angaben") end
      return apply(t.name, table.unpack(A))
    end
    if k == "cmp" or k == "and" or k == "or" or k == "not" then fail("Hier ist ein Term gemeint, keine Bedingung") end
    local a, b = go(t.a), go(t.b)
    if k == "add" then return a + b elseif k == "sub" then return a - b elseif k == "mul" then return a * b end
    if k == "pow" then return fun.pow(a, b) end
    if k == "div" then
      if b:iszero() then fail("Division durch 0") end
      condition(b, "~=")
      return a / b
    end
    fail("// und % gibt es bei Termen nicht")
  end
  return go(t)
end
-- Bedingungen, die der fertige Term schon zeigt oder die immer gelten, fallen weg
local function visible(t, C)
  local out, seen = {}, {}
  local shown = {}
  local function collect(t)
    for _, p in ipairs { t.num, t.den } do for _, v in ipairs(p:vars()) do
      local k = kernel[v]
      if k then shown[v] = true if k.fn == "pow" then shown["pow:" .. E.text(k.a)] = true end collect(k.a) if k.b then collect(k.b) end end
    end end
    if not t.den:const() then shown[#shown + 1] = t.den end
  end
  collect(t)
  local function add(p, rel)
    if p:const() or nonnegative(p) == 1 or rel == ">=" and nonnegative(p) then return end
    if rel == ">=" then                    -- Quadrate
      local c, L = F.squarefree(p)
      local even = Q.cmp(c, 0) > 0
      for _, f in ipairs(L) do even = even and (f.m % 2 == 0 or nonnegative(f.p) ~= nil) end
      if even then return end
    end
    local x = raw(p, M.new(1))
    if not hassymbols(x) then return end
    if rel == "~=" then for _, d in ipairs(shown) do if M.divide(d, p) then return end end end
    local e = E.text(x)
    if rel == ">=" and shown["sqrt(" .. e .. ")"] or rel == ">" and (shown["ln(" .. e .. ")"] or shown["lg(" .. e .. ")"] or shown["pow:" .. e]) then return end
    if not seen[e .. rel] then seen[e .. rel] = true out[#out + 1] = { t = x, rel = rel } end
  end
  for _, c in ipairs(C) do
    if c.rel == "~=" then
      for _, p in ipairs { c.t.num, c.t.den } do for _, f in ipairs((select(2, F.factor(p)))) do add(f.p, "~=") end end
    elseif c.t.den:const() then
      local k, p = c.t.num:primitive()
      add(Q.cmp(k, 0) < 0 and -p or p, c.rel)
    else add((c.t.num * c.t.den), c.rel) for _, f in ipairs((select(2, F.factor(c.t.den)))) do add(f.p, "~=") end end
  end
  return out
end
local function run(o, f)                   -- f mit den Vorgaben o ausfuehren; true, Ergebnis, Bedingungen oder false, Fehlertext
  local old = state
  state = { positive = {}, complex = o.complex, conditions = {} }
  for _, v in ipairs(o.positive or {}) do state.positive[v] = true end
  local ok, t = pcall(f)
  local C = state.conditions
  if ok and E.is(t) then ok, C = pcall(visible, t, C) if not ok then t = C end end
  state = old
  if ok then return true, t, C end
  if type(t) ~= "table" then error(t, 0) end
  return false, t[1]
end
E.run = run
function E.build(tree, o) return build(tree, o or {}) end
function E.readoptions(o) return { known = known(o or {}), letters = true } end
function E.parse(s, o)
  o = o or {}
  local tree, err = R.read(s, E.readoptions(o))
  if not tree then return nil, "Term '" .. tostring(s) .. "': " .. err end
  local ok, t, C = run(o, function() return build(tree, o) end)
  if not ok then return nil, "Term '" .. tostring(s) .. "': " .. t end
  return t, C
end
function E.subst(t, env)
  t = new(t)
  local cache = {}
  local function var(v)
    if not cache[v] then
      local k = kernel[v]
      if env[v] ~= nil then cache[v] = new(env[v])
      elseif not k then cache[v] = E.var(v)
      else
        local a, b = E.subst(k.a, env), k.b and E.subst(k.b, env) or k.n and constant(k.n)
        if a == k.a and (not k.b or b == k.b) then cache[v] = E.var(v) else cache[v] = apply(k.fn, a, b) end
      end
    end
    return cache[v]
  end
  local function poly(p)
    local r = constant(0)
    for _, s in pairs(p.t) do
      local m = constant(s.c)
      for v, k in pairs(s.e) do m = m * power(var(v), k) end
      r = r + m
    end
    return r
  end
  return poly(t.num) / poly(t.den)
end
-- Koeffizienten nach x; nil, wenn x im Nenner oder in einem Baustein vorkommt
function E.poly(t, x)
  t = new(t)
  for _, v in ipairs(t.den:vars()) do if v == x or kernel[v] and symbols(E.var(v), {})[x] then return nil end end
  for _, v in ipairs(t.num:vars()) do if kernel[v] and symbols(E.var(v), {})[x] then return nil end end
  local C, n = t.num:coeffs(x)
  for k = 0, n do C[k] = cancel(C[k], t.den) end
  return C, n
end
-- sin(2x), cos(x+y), .. durch Winkelfunktionen der einzelnen Summanden ausdruecken
local function spread(t)
  local env = {}
  for _, p in ipairs { t.num, t.den } do
    for _, v in ipairs(p:vars()) do
      local k = kernel[v]
      if k and (k.fn == "sin" or k.fn == "cos") and k.a.den:const() then
        local s, c = constant(0), constant(1)
        for _, u in ipairs(summands(k.a)) do
          local n = unit(u.c)
          if not n then return t end
          local w = u.t * constant(Q.new(1, u.c.d))
          local a, b = fun.sin(w), fun.cos(w)
          for _ = 1, math.min(math.abs(n), 30) do s, c = n > 0 and s * b + c * a or s * b - c * a, n > 0 and c * b - s * a or c * b + s * a end
        end
        env[v] = k.fn == "sin" and s or c
      elseif k and (k.fn == "ln" or k.fn == "lg" or k.fn == "lb") and k.a:rational() then      -- ln 6 = ln 2 + ln 3
        local s = constant(0)
        for i, n in ipairs { Q.parts(k.a:rational()) } do
          for p, m in pairs(primes(n)) do s = s + (n == I.new(1) and 0 or base(k.fn, constant(Q.new(p, 1))) * (i == 1 and m or -m)) end
        end
        env[v] = s
      end
    end
  end
  if next(env) == nil then return t end
  local function poly(p)
    local r = constant(0)
    for _, s in pairs(p.t) do
      local m = constant(s.c)
      for v, k in pairs(s.e) do m = m * power(env[v] or E.var(v), k) end
      r = r + m
    end
    return r
  end
  return poly(t.num) / poly(t.den)
end
E.spread = spread
E.nonnegative = nonnegative
function E.equal(a, b)
  local d = new(a) - new(b)
  if d:iszero() then return true end
  local L, plain = E.symbols(d), true
  for _, p in ipairs { d.num, d.den } do for _, v in ipairs(p:vars()) do if kernel[v] then plain = false end end end
  if plain then return false end
  local close, seen = true, 0
  if not hasi(d) then
    for k = 1, 12 do
      local env, scale = {}, 1
      for i, v in ipairs(L) do env[v] = ((k * 0.7548776662 + i * 0.5698402910) % 1) * (k % 3 == 0 and -4 or 4) + 0.1 end
      local x = E.value(d, env)
      if x == x and math.abs(x) < math.huge then
        for _, y in ipairs { E.value(a, env), E.value(b, env) } do scale = math.max(scale, math.abs(y)) end
        seen = seen + 1
        if math.abs(x) > 1e-7 * scale then close = false end
      end
      if #L == 0 then break end
    end
    if seen > 0 and not close then return false end
  end
  local ok, t = pcall(spread, d)
  if ok and t:iszero() then return true end
  return nil
end

------------------------------------------------------------------------
-- Faktorisieren und Partialbrueche
------------------------------------------------------------------------
function E.factor(t)
  t = new(t)
  local c, L, whole = F.factor(t.num)
  local k, D, rest = F.factor(t.den)
  local out = { c = c / k, complete = whole and rest }
  for _, f in ipairs(L) do out[#out + 1] = { t = raw(f.p, M.new(1)), m = f.m } end
  for _, f in ipairs(D) do out[#out + 1] = { t = raw(f.p, M.new(1)), m = -f.m } end
  return out
end
-- ganzer Teil und Brueche z/q^k mit Grad z < Grad q, q unzerlegbar ueber den rationalen Zahlen
function E.apart(t, x)
  t = new(t)
  local _, D = F.factor(t.den)
  local parts, whole = {}, t
  local A = E.poly(raw(t.num, M.new(1)), x)
  if not A then return nil end
  for _, f in ipairs(D) do
    local C = E.poly(raw(f.p, M.new(1)), x)
    if not C then return nil end
    if f.p:degree(x) > 0 then
      local K, d = f.p:coeffs(x)
      parts[#parts + 1] = { p = Q.cmp(K[d]:lead().c, 0) < 0 and -f.p or f.p, m = f.m }
    end
  end
  if #parts == 0 then return { t } end
  local X = require("hhgym-cas-matrix")
  -- Ansatz mit unbestimmten Koeffizienten nach Abspalten des ganzen Teils
  local num, n = E.poly(raw(t.num, M.new(1)), x)
  local den, m = E.poly(raw(t.den, M.new(1)), x)
  local poly = constant(0)
  for k = n - m, 0, -1 do
    local c = num[k + m] / den[m]
    poly = poly + c * raw(M.var(x, k), M.new(1))
    for j = 0, m do num[k + j] = num[k + j] - c * den[j] end
  end
  local columns, terms = {}, {}
  for _, f in ipairs(parts) do
    for k = 1, f.m do
      local other = E.poly(raw(M.divide(t.den, f.p ^ k), M.new(1)), x)
      for e = 0, f.p:degree(x) - 1 do
        local col = {}
        for j = 0, m - 1 do col[j + 1] = j >= e and other[j - e] or constant(0) end
        columns[#columns + 1] = col
        terms[#terms + 1] = { f = f, k = k, e = e }
      end
    end
  end
  local B = {}
  for j = 0, m - 1 do B[j + 1] = num[j] or constant(0) end
  local S = X.solve(X.transpose(columns), B, 0)
  if not S then return nil end
  local out = {}
  if not poly:iszero() then out[1] = poly end
  local last, sum
  for i, w in ipairs(terms) do
    if w.e == 0 then sum = constant(0) end
    sum = sum + S[i] * raw(M.var(x, w.e), M.new(1))
    last = terms[i + 1]
    if (not last or last.e == 0) and not sum:iszero() then
      local q = sum / raw(w.f.p ^ w.k, M.new(1))
      q.base, q.power = w.f.p, w.k
      out[#out + 1] = q
    end
  end
  if #out == 0 then out[1] = constant(0) end
  return out
end

------------------------------------------------------------------------
-- Formel
------------------------------------------------------------------------
local greek = {}
for w in ([[alpha beta gamma delta epsilon varepsilon zeta eta theta vartheta iota kappa lambda mu nu xi rho sigma tau phi varphi chi psi
  omega Gamma Delta Theta Lambda Xi Sigma Phi Psi Omega pi]]):gmatch("%S+") do greek[w] = "\\" .. w end
local function letter(v)
  local a, s = v:match("^(%a+)_(%w+)$")
  a = a or v
  a = greek[a] or a
  if s then return a .. "_{" .. s .. "}" end
  return a
end
local functionnames = { asin = "\\arcsin", acos = "\\arccos", atan = "\\arctan", acot = "\\operatorname{arccot}", sin = "\\sin", cos = "\\cos", tan = "\\tan",
  sinh = "\\sinh", cosh = "\\cosh", tanh = "\\tanh", ln = "\\ln", lg = "\\lg", lb = "\\operatorname{lb}" }
local function paren(s) return (s:find("\\frac", 1, true) or s:find("^{", 1, true) and s:find("\\left", 1, true)) and "\\left(" .. s .. "\\right)" or "(" .. s .. ")" end
local texpoly, texterm
local function whole(q) local a = Q.parts(q) return tostring(a:abs()) end
local function denominator(q) local _, b = Q.parts(q) return tostring(b) end
-- Rang eines Bausteins in der Reihenfolge der Faktoren und ob er eine Zahl ist
local function isnumber(v)
  if v == "pi" or v == "i" then return true end
  return kernel[v] ~= nil and not hassymbols(E.var(v))
end
-- Faktoren eines Monoms: numerische Bausteine, Buchstaben, Funktionen; Wurzeln und e-Potenzen zusammengefasst
local function factors(e, o)
  local L = {}
  local roots, exps, pows = {}, constant(0), {}
  local hasexp = false
  for v in pairs(e) do local b = kernel[v] if b and b.fn == "pow" then pows[E.text(b.a)] = { a = b.a, b = constant(0) } end end
  for v, k in pairs(e) do
    local b = kernel[v]
    if not b and pows[v] then pows[v].b = pows[v].b + k                    -- a a^n = a^(n+1)
    elseif not b then L[#L + 1] = { r = v == "pi" and 2 or v == "i" and 3 or 4, v = v, s = v == "i" and "\\mathrm{i}" or letter(v), k = k }
    elseif b.fn == "sqrt" then roots[#roots + 1] = v
    elseif b.fn == "exp" then exps = exps + b.a * k hasexp = true
    elseif b.fn == "pow" then
      local id = E.text(b.a)
      pows[id].b = pows[id].b + b.b * k
    else
      local s, arg
      arg = E.tex(b.a, o)
      local r = isnumber(v) and 1.5 or 6
      if b.fn == "root" then L[#L + 1] = { r = r - 0.2, v = v, s = "\\sqrt[" .. b.n .. "]{" .. E.tex(power(b.a, k), o) .. "}", k = 1 }
      elseif b.fn == "abs" then L[#L + 1] = { r = 5, v = v, s = "\\left|" .. arg .. "\\right|", k = k }
      elseif b.fn == "factorial" then L[#L + 1] = { r = 5, v = v, s = (b.a.num:total() == 1 and #b.a.num:terms() == 1 and arg:find("^\\?%a+$") and arg or paren(arg)) .. "!", k = k, wrap = true }
      else
        s = b.fn == "log" and "\\log_{" .. arg .. "}" or functionnames[b.fn]
        if b.fn == "log" then arg = E.tex(b.b, o) end
        L[#L + 1] = { r = r, v = v, s = s .. (k > 1 and "^{" .. k .. "}" or "") .. paren(arg), k = 1 }
      end
    end
  end
  -- Wurzeln aus Zahlen zusammen, auch mit einer Wurzel aus einem Term
  if #roots > 0 then
    local n, others = Q.new(1), {}
    for _, v in ipairs(roots) do local q = kernel[v].a:rational() if q then n = n * q else others[#others + 1] = v end end
    table.sort(others)
    if #others == 0 then L[#L + 1] = { r = 1, v = "", s = "\\sqrt{" .. E.tex(constant(n), o) .. "}", k = 1 } end
    for i, v in ipairs(others) do
      local a = kernel[v].a
      if i == 1 then a = a * constant(n) end
      L[#L + 1] = { r = 5.5, v = v, s = "\\sqrt{" .. E.tex(a, o) .. "}", k = 1 }
    end
  end
  for id, p in pairs(pows) do
    local S = summands(p.b)
    local n = p.a:rational() and p.b.den:const() and #S == 1 and next(S[1].e) and unit(S[1].c)
    if n and n > 1 and n < 10 then p.a, p.b = power(p.a, n), p.b / n end   -- 2^(2x) = 4^x
    local s = E.tex(p.a, o)
    if not s:find("^%d+$") and not s:find("^\\?%a+$") then s = paren(s) end
    L[#L + 1] = { r = 5.6, v = id, s = s .. "^{" .. E.tex(p.b, o) .. "}", k = 1 }
  end
  if hasexp then
    local s = E.tex(exps, o)
    L[#L + 1] = { r = hassymbols(exps) and 5.8 or 1.8, v = "", s = s == "1" and "\\mathrm{e}" or "\\mathrm{e}^{" .. s .. "}", k = 1 }
  end
  table.sort(L, function(a, b) if a.r ~= b.r then return a.r < b.r end return a.v < b.v end)
  local out = ""
  for _, f in ipairs(L) do
    local s = f.s
    if f.k > 1 then s = s .. "^{" .. f.k .. "}" end
    if out ~= "" and s:find("^%d") then out = out .. "\\cdot " end
    if out:find("\\%a+$") and s:find("^%a") then out = out .. " " end
    out = out .. s
  end
  return out
end
-- Vorzeichen und Betrag eines Glieds c * Monom
function texterm(c, e, o)
  local s = factors(e, o)
  local negative = Q.cmp(c, 0) < 0
  local a, b = whole(c), denominator(c)
  if b ~= "1" then a = "\\frac{" .. a .. "}{" .. b .. "}" end
  if s == "" then return negative, a end
  if a == "1" then return negative, s end
  if b ~= "1" then                         -- pi/4, aber 1/2 x
    local all = true
    for v in pairs(e) do all = all and isnumber(v) end
    if all then a = whole(c) return negative, "\\frac{" .. (a == "1" and "" or a .. (s:find("^%d") and "\\cdot " or "")) .. s .. "}{" .. b .. "}" end
  end
  if s:find("^%d") then s = "\\cdot " .. s end
  return negative, a .. s
end
local function join(L)
  if #L == 2 and L[1][1] and not L[2][1] and not L[2][2]:find("\\mathrm{i}", 1, true) then L[1], L[2] = L[2], L[1] end      -- 1-x statt -x+1
  local out = ""
  for i, s in ipairs(L) do out = out .. (s[1] and "-" or i > 1 and "+" or "") .. s[2] end
  return out == "" and "0" or out
end
-- Polynom: nach dem Grad in den Buchstaben geordnet, gleiche Buchstaben mit Koeffizient in Klammern
function texpoly(p, o)
  if p:iszero() then return "0", 0 end
  local groups, order, V = {}, {}, {}
  for _, s in ipairs(p:terms()) do
    local inner, outer, id = {}, {}, {}
    for v, k in pairs(s.e) do
      if isnumber(v) then inner[v] = k else outer[v] = k id[#id + 1] = v .. "^" .. k V[v] = true end
    end
    table.sort(id)
    id = table.concat(id, "*")
    if not groups[id] then groups[id] = { e = outer, d = 0, f = 0 } order[#order + 1] = groups[id] for v, k in pairs(outer) do local w = kernel[v] and "f" or "d" groups[id][w] = groups[id][w] + k end end
    table.insert(groups[id], { c = s.c, e = inner })
  end
  local names = {}
  for v in pairs(V) do names[#names + 1] = v end
  table.sort(names, function(a, b) if (kernel[a] == nil) ~= (kernel[b] == nil) then return kernel[a] == nil end return a < b end)
  local main = o.main
  table.sort(order, function(a, b)
    if main and (a.e[main] or 0) ~= (b.e[main] or 0) then return (a.e[main] or 0) > (b.e[main] or 0) end
    if a.d ~= b.d then return a.d > b.d end
    if a.f ~= b.f then return a.f > b.f end
    for _, v in ipairs(names) do local x, y = a.e[v] or 0, b.e[v] or 0 if x ~= y then return x > y end end
    return false
  end)
  local L = {}
  local function numbers(g)                -- Bruch zuerst, dann Wurzeln usw., i am Ende
    table.sort(g, function(a, b)
      local x, y = (a.e.i and 100 or 0) + (next(a.e) and 1 or 0), (b.e.i and 100 or 0) + (next(b.e) and 1 or 0)
      if x ~= y then return x < y end
      local u, v = factors(a.e, o), factors(b.e, o)
      if #u ~= #v then return #u < #v end
      return u < v
    end)
    local M_ = {}
    for i, s in ipairs(g) do M_[i] = { texterm(s.c, s.e, o) } end
    return M_
  end
  for _, g in ipairs(order) do
    if next(g.e) == nil then for _, s in ipairs(numbers(g)) do L[#L + 1] = s end
    elseif #g == 1 then
      local e = {}
      for v, k in pairs(g.e) do e[v] = k end
      for v, k in pairs(g[1].e) do e[v] = k end
      L[#L + 1] = { texterm(g[1].c, e, o) }
    else L[#L + 1] = { false, paren(join(numbers(g))) .. factors(g.e, o) } end
  end
  return join(L), #L
end
-- Darstellung waehlen: tan statt sin/cos, sin^2 statt 1 - cos^2, e^-x statt 1/e^x
local function swapcos(p, v)               -- cos^2 durch 1 - sin^2 ersetzen
  local C, d = p:coeffs(v)
  local r = M.new(0)
  local s = "sin" .. v:sub(4)
  if not kernel[s] then kernel[s] = { fn = "sin", a = kernel[v].a } end
  for k = 0, d do r = r + C[k] * (1 - M.var(s, 2)) ^ (k // 2) * M.var(v, k % 2) end
  return r
end
local function fraction(n, d, o)
  -- Potenzen mit variabler Hochzahl aus dem Nenner nach oben
  local e = {}
  if #d:terms() == 1 then
    for v, k in pairs(d:terms()[1].e) do
      local b = kernel[v]
      if b and (b.fn == "exp" or b.fn == "pow") then e[v] = k end
    end
  end
  if next(e) ~= nil and #n:terms() == 1 then
    local s = n:terms()[1]
    local m = {}
    for v, k in pairs(s.e) do m[v] = k end
    for v, k in pairs(e) do m[v] = (m[v] or 0) - k d = M.divide(d, M.var(v, k)) end
    local c = d:const()
    if c then
      local neg, t = texterm(s.c / c, m, o)
      return (neg and "-" or "") .. t, neg and 1 or 2
    end
    n = setmetatable({ t = { x = { c = s.c, e = m } } }, M)
  end
  for _, v in ipairs(d:vars()) do          -- sin(u)/cos(u) = tan(u)
    local b = kernel[v]
    if b and b.fn == "cos" then
      local s = "sin" .. v:sub(4)
      while M.divide(d, M.var(v)) and M.divide(n, M.var(s)) do
        local t = "tan" .. v:sub(4)
        kernel[t] = kernel[t] or { fn = "tan", a = b.a }
        n, d = M.divide(n, M.var(s)) * M.var(t), M.divide(d, M.var(v))
      end
    end
  end
  local c = d:const()
  if c then
    n = n * (1 / c)
    local all = true
    for _, v in ipairs(n:vars()) do all = all and isnumber(v) end
    if all and #n:terms() > 1 then         -- (1+sqrt(5))/2
      local k, p = n:primitive()
      local a = denominator(k)
      if a ~= "1" then
        p = p * (k * Q.new(select(2, Q.parts(k)), 1))
        return "\\frac{" .. texpoly(p, o) .. "}{" .. a .. "}", 2.5
      end
    end
    local s, count = texpoly(n, o)
    return s, (count > 1 or s:sub(1, 1) == "-") and 1 or 2
  end
  local k, p = n:primitive()
  local a, b = Q.parts(k)
  local sg = ""
  if a.sign < 0 and #p:terms() == 1 then sg, a = "-", -a end
  return sg .. "\\frac{" .. texpoly(p * Q.new(a, 1), o) .. "}{" .. texpoly(d * Q.new(b, 1), o) .. "}", sg == "" and 2.5 or 1
end
-- zweites Ergebnis: Rang 1 Summe oder negativ, 2 Produkt, 2.5 Bruch
-- mehrere Wurzeln gleichen Grades in einer Zahl: 5*root(4,3)*root(pi^2,3)/pi wird zu root(500/pi,3)
local function oneroot(t, o)
  if #t.num:terms() ~= 1 or #t.den:terms() ~= 1 or hassymbols(t) then return nil end
  local n, count
  for _, v in ipairs((t.num * t.den):vars()) do
    local b = kernel[v]
    if b then
      local m = b.fn == "root" and b.n
      if not m or n and m ~= n then return nil end
      n, count = m, (count or 0) + 1 + (t.den:degree(v) > 0 and 1 or 0)
    end
  end
  if not n or count < 2 then return nil end
  local u = t ^ n
  for _, v in ipairs((u.num * u.den):vars()) do if kernel[v] then return nil end end
  local x = E.value(u)
  if not x or x <= 0 then return nil end
  return "\\sqrt[" .. ("%d"):format(n) .. "]{" .. E.tex(u, o) .. "}"
end
function E.tex(t, o)
  t, o = new(t), o or {}
  local r = oneroot(t, o)
  if r then return r, 2 end
  local best, rank = fraction(t.num, t.den, o)
  local n, d = t.num, t.den
  for _, v in ipairs((n + d * M.var("?")):vars()) do
    local b = kernel[v]
    if b and b.fn == "cos" and math.max(n:degree(v), d:degree(v)) > 1 then
      for _, w in ipairs { { swapcos(n, v), swapcos(d, v) }, { swapcos(n, v), d }, { n, swapcos(d, v) } } do
        local s, r = fraction(w[1], w[2], o)
        if #s < #best then best, rank, n, d = s, r, w[1], w[2] end
      end
    end
  end
  return best, rank
end
function E.factortex(t, o)
  t, o = new(t), o or {}
  if not hassymbols(t) then return (E.tex(t, o)) end
  local L = E.factor(t)
  if Q.iszero(L.c) then return "0" end
  local c, single, brackets = L.c, { {}, {} }, { {}, {} }
  for _, f in ipairs(L) do                 -- Bausteine zu einem Glied zusammen, Summen in Klammern
    local side, k, p = f.m > 0 and 1 or 2, math.abs(f.m), f.t.num
    local T = p:terms()
    if #T == 1 then for v, n in pairs(T[1].e) do single[side][v] = n * k end
    else
      local s = texpoly(p, o)
      if s:sub(1, 1) == "-" then s = texpoly(-p, o) if k % 2 == 1 then c = -c end end
      table.insert(brackets[side], { s, k })
    end
  end
  local function product(side, a, sg)      -- a: Zahl davor
    local m = ""
    if next(single[side]) ~= nil or a ~= Q.new(1) then m = select(2, texterm(a, single[side], o)) end
    local B = brackets[side]
    if m == "" and #B == 1 and B[1][2] == 1 and not sg then return B[1][1] end
    for _, b in ipairs(B) do m = m .. paren(b[1]) .. (b[2] > 1 and "^{" .. b[2] .. "}" or "") end
    return m == "" and "1" or m
  end
  local sg = Q.cmp(c, 0) < 0
  if sg then c = -c end
  if #brackets[2] == 0 then                -- nur ein Glied im Nenner: e^-x u. ae.
    local e = {}
    for v, k in pairs(single[1]) do e[v] = k end
    local ok = true
    for v, k in pairs(single[2]) do
      if kernel[v] and (kernel[v].fn == "exp" or kernel[v].fn == "pow") then e[v] = (e[v] or 0) - k else ok = false end
    end
    if ok then single[1] = e return (sg and "-" or "") .. product(1, c, sg) end
  end
  local a, b = Q.parts(c)
  return (sg and "-" or "") .. "\\frac{" .. product(1, Q.new(a, 1)) .. "}{" .. product(2, Q.new(b, 1)) .. "}"
end
function E.aparttex(t, x, o)
  local L = E.apart(t, x)
  if not L then return nil end
  o = setmetatable({ main = x }, { __index = o })
  local out = ""
  for i, q in ipairs(L) do
    local s
    if q.base then
      -- Nenner als Potenz stehen lassen
      local z = q * raw(q.base ^ q.power, M.new(1))
      local c, p = z.num:primitive()
      local a, b = Q.parts(c)
      local sg = ""
      if a.sign < 0 and (#p:terms() == 1 or Q.cmp(p:lead().c, 0) > 0) then sg, a = "-", -a end
      local d = texpoly(q.base, o)
      if q.power > 1 then d = (#q.base:terms() > 1 and paren(d) or d) .. "^{" .. q.power .. "}" end
      if not z.den:const() then d = (#z.den:terms() > 1 and paren(E.tex(raw(z.den, M.new(1)), o)) or E.tex(raw(z.den, M.new(1)), o)) .. paren(d) end
      if b ~= I.new(1) then d = tostring(b) .. ((#q.base:terms() > 1 and q.power == 1) and paren(d) or d) end
      s = sg .. "\\frac{" .. texpoly(p * Q.new(a, 1), o) .. "}{" .. d .. "}"
    else s = E.tex(q, o) end
    out = out .. (i > 1 and s:sub(1, 1) ~= "-" and "+" or "") .. s
  end
  return out
end
local relation = { ["~="] = "\\neq ", [">="] = "\\geq ", [">"] = ">", ["=="] = "=", ["<"] = "<", ["<="] = "\\leq " }
-- linear in einer Variablen: x ~= 1 statt x - 1 ~= 0
function E.conditiontex(C, o)
  local L = {}
  for i, c in ipairs(C) do
    local left, right, rel = c.t or c.left, constant(0), c.rel
    local V = c.t and E.symbols(c.t) or {}
    local P, n = nil, 0
    if #V == 1 or c.t and rel == "~=" and c.t.num:total() == 1 then P, n = E.poly(c.t, V[1]) end
    if P and n == 1 and P[1]:rational() then
      left, right = E.var(V[1]), -P[0] / P[1]
      if Q.cmp(P[1]:rational(), 0) < 0 then rel = ({ [">="] = "<=", [">"] = "<", ["<="] = ">=", ["<"] = ">" })[rel] or rel end
    end
    if c.left then left, right = c.left, c.right end
    L[i] = E.tex(left, o) .. relation[rel] .. E.tex(right, o)
  end
  return table.concat(L, ",\\; ")
end
-- eindeutiger Text eines Terms, auch als Name von Bausteinen; E.parse liest ihn wieder
function E.text(t)
  t = new(t)
  if t.name then return t.name end
  local function poly(p)
    local L = {}
    for i, s in ipairs(p:terms()) do
      local f, V = {}, {}
      for v in pairs(s.e) do V[#V + 1] = v end
      table.sort(V)
      for _, v in ipairs(V) do f[#f + 1] = v .. (s.e[v] > 1 and "^" .. s.e[v] or "") end
      local c = whole(s.c) .. (denominator(s.c) ~= "1" and "/" .. denominator(s.c) or "")
      if c ~= "1" or #f == 0 then table.insert(f, 1, c) end
      L[i] = (Q.cmp(s.c, 0) < 0 and "-" or i > 1 and "+" or "") .. table.concat(f, "*")
    end
    return #L > 0 and table.concat(L) or "0", #L
  end
  local n, a = poly(t.num)
  if not t.den:const() then n = (a > 1 and "(" .. n .. ")" or n) .. "/(" .. poly(t.den) .. ")" end
  t.name = n
  return n
end
E.__tostring = E.text
return E
