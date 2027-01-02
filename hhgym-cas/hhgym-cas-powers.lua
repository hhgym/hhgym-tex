-- hhgym-cas-powers.lua -- Potenz-, Wurzel- und Logarithmenterme schrittweise umformen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local P = require('hhgym-cas-powers')
--   L = P.powers("(a^2 b)^3/a^4", o)          Potenzgesetze; nil, Fehlertext. o.exponents = "any": negative Hochzahlen und
--                                             Brueche als Hochzahl bleiben stehen
--   L = P.roots("sqrt(72)+5/sqrt(2)", o)      teilweise Wurzel ziehen, Nenner rational machen, gleiche Wurzeln zusammenfassen
--   L = P.logarithms("lg(100x^2/y)", o)       Logarithmen zerlegen; o.collect: zu einem Logarithmus zusammenfassen
--       Zeilen wie in hhgym-cas-rewrite, L.positive: Liste der Variablen, die positiv sein muessen
--   P.scientific("3.2e5*4e-3", o)             Rechnen mit Zehnerpotenzen
local P = {}
local E = require("hhgym-cas-expression")
local Q = require("hhgym-cas-rational")
local W = require("hhgym-cas-rewrite")
local I = require("hhgym-cas-integer")
local leaf = W.leaf
local function fail(s) error({ s }, 0) end
for k, v in pairs {
  exponents = { "Hochzahlen berechnen", "evaluate the exponents" },
  powerpower = { "$(a^m)^n=a^{m\\cdot n}$", "$(a^m)^n=a^{m\\cdot n}$" },
  productpower = { "$(a\\cdot b)^n=a^n\\cdot b^n$", "$(a\\cdot b)^n=a^n\\cdot b^n$" },
  quotientpower = { "$\\left(\\frac ab\\right)^n=\\frac{a^n}{b^n}$", "$\\left(\\frac ab\\right)^n=\\frac{a^n}{b^n}$" },
  samebase = { "$a^m\\cdot a^n=a^{m+n}$", "$a^m\\cdot a^n=a^{m+n}$" },
  quotientbase = { "$\\frac{a^m}{a^n}=a^{m-n}$", "$\\frac{a^m}{a^n}=a^{m-n}$" },
  sameexponent = { "$a^n\\cdot b^n=(a\\cdot b)^n$", "$a^n\\cdot b^n=(a\\cdot b)^n$" },
  rootpower = { "$\\sqrt[n]{a}=a^{\\frac1n}$", "$\\sqrt[n]{a}=a^{\\frac1n}$" },
  signfront = { "Vorzeichen nach vorn", "sign in front" },
  powerroot = { "$a^{\\frac mn}=\\sqrt[n]{a^m}$", "$a^{\\frac mn}=\\sqrt[n]{a^m}$" },
  negativeexponent = { "$a^{-n}=\\frac1{a^n}$", "$a^{-n}=\\frac1{a^n}$" },
  zeroexponent = { "$a^0=1$", "$a^0=1$" },
  numberpower = { "Zahl als Potenz schreiben", "write the number as a power" },
  onequotient = { "auf einen Bruchstrich schreiben", "write as one fraction" },
  splitsquare = { "Quadratzahl abspalten", "split off a square" },
  partialroot = { "$\\sqrt{a^2\\cdot b}=|a|\\cdot\\sqrt b$", "$\\sqrt{a^2\\cdot b}=|a|\\cdot\\sqrt b$" },
  rootproduct = { "$\\sqrt a\\cdot\\sqrt b=\\sqrt{a\\cdot b}$", "$\\sqrt a\\cdot\\sqrt b=\\sqrt{a\\cdot b}$" },
  rootquotient = { "$\\frac{\\sqrt a}{\\sqrt b}=\\sqrt{\\frac ab}$", "$\\frac{\\sqrt a}{\\sqrt b}=\\sqrt{\\frac ab}$" },
  rationalize = { "Nenner rational machen", "rationalize the denominator" },
  conjugate = { "mit der 3. binomischen Formel erweitern", "expand with the conjugate" },
  squareroot = { "$(\\sqrt a)^2=a$", "$(\\sqrt a)^2=a$" },
  takeroot = { "Wurzel ziehen", "take the root" },
  logproduct = { "$\\log(u\\cdot v)=\\log u+\\log v$", "$\\log(u\\cdot v)=\\log u+\\log v$" },
  logquotient = { "$\\log\\frac uv=\\log u-\\log v$", "$\\log\\frac uv=\\log u-\\log v$" },
  logpower = { "$\\log u^r=r\\cdot\\log u$", "$\\log u^r=r\\cdot\\log u$" },
  logbase = { "$\\log_b b^r=r$", "$\\log_b b^r=r$" },
} do W.laws[k] = v end

local one = E.new(1)
local function name(n) return W.tex(n, {}) end
local function rational(n) return n.k == "leaf" and n.t:rational() or nil end
local function whole(n) local r = rational(n) return r and r.d == 1 and type(r.n) == "number" and r.n or nil end
local function positive(s, o)
  local t, err = E.parse(s, o)
  if not t then
    local R = require("hhgym-cas-reader").read(s, E.readoptions(o))
    if not R then fail(err) end
  end
  local V, seen = {}, {}
  local tree = require("hhgym-cas-reader").read(s, E.readoptions(o))
  local function go(n)
    if n.op == "name" and n.name ~= "e" and n.name ~= "pi" and not seen[n.name] then seen[n.name] = true V[#V + 1] = n.name end
    if n.a then go(n.a) end if n.b then go(n.b) end
    for _, a in ipairs(n.args or {}) do go(a) end
  end
  go(tree)
  table.sort(V)
  return V
end
local function under(s, o, f)                 -- alle Variablen positiv
  return W.protect(function()
    local V = positive(s, o)
    local c = setmetatable({ positive = V }, { __index = o })
    local r
    local ok, err = E.run(c, function() r = f(c) end)
    if not ok then fail(err) end
    r.positive = V
    return r
  end)
end
local function product(L) if #L == 0 then return leaf(1) end return #L == 1 and L[1] or { k = "prod", table.unpack(L) } end

------------------------------------------------------------------------
-- Potenzen
------------------------------------------------------------------------
local function split(n)                       -- Basis und Hochzahl (Knoten)
  if n.k == "pow" then return n.a, n.e end
  return n, leaf(1)
end
local function exponent(a, e)                 -- a^e mit noch nicht berechneter Hochzahl
  e.hold = true
  return { k = "pow", a = a, e = e, calc = true }
end
local function plus(E_, sign)                 -- m+n oder m-n als Knoten
  local L = { k = "sum" }
  for i, e in ipairs(E_) do
    local s = i == #E_ and sign or 1
    if e.k == "leaf" and i == 1 and W.negative(e.t) then L[i] = { s = -1, n = leaf(-e.t) } else L[i] = { s = s, n = e } end
  end
  return L
end
local function powerrules(n, top, o, numbers)
  if n.k == "pow" then
    if n.calc then
      local v = W.value(n.e)
      if v:iszero() then return "zeroexponent", leaf(1) end
      return "exponents", v == one and n.a or { k = "pow", a = n.a, e = leaf(v) }
    end
    if n.e.k ~= "leaf" then return "exponents", { k = "pow", a = n.a, e = leaf(W.value(n.e)) } end
    if n.e.t:iszero() then return "zeroexponent", leaf(1) end
    if n.a.k == "pow" then return "powerpower", exponent(n.a.a, { k = "prod", dots = true, n.a.e, n.e }) end
    if n.a.k == "prod" then
      local L = { k = "prod" }
      for i, x in ipairs(n.a) do L[i] = { k = "pow", a = x, e = n.e } end
      return "productpower", L
    end
    if n.a.k == "quot" then return "quotientpower", { k = "quot", a = { k = "pow", a = n.a.a, e = n.e }, b = { k = "pow", a = n.a.b, e = n.e } } end
    if n.a.k == "sum" and #n.a == 1 and n.a[1].s < 0 and whole(n.e) then
      local r = { k = "pow", a = n.a[1].n, e = n.e }
      return "productpower", whole(n.e) % 2 == 0 and r or { k = "sum", { s = -1, n = r } }
    end
    if rational(n.a) and numbers then
      local v = n.a.t ^ n.e.t
      if v:rational() and Q.precise(v:rational()) and not (top and o.exponents == "any") then return "powers", leaf(v) end
    end
  elseif n.k == "call" and (n.name == "sqrt" or n.name == "cbrt" or n.name == "root") and not n.final then
    local m = n.name == "sqrt" and 2 or n.name == "cbrt" and 3 or whole(n[2]) or fail("der Wurzelexponent muss eine natürliche Zahl sein")
    return "rootpower", { k = "pow", a = n[1], e = leaf(E.new(Q.new(1, m))) }
  elseif n.k == "prod" then
    for i, x in ipairs(n) do
      if x.k == "quot" then
        local A, B = {}, {}
        for _, y in ipairs(n) do
          local a, b = y, nil
          if y.k == "quot" then a, b = y.a, y.b end
          for _, z in ipairs(a.k == "prod" and a or { a }) do if not (z.k == "leaf" and z.t == one) then A[#A + 1] = z end end
          if b then for _, z in ipairs(b.k == "prod" and b or { b }) do B[#B + 1] = z end end
        end
        return "onequotient", { k = "quot", a = product(A), b = product(B) }
      end
    end
    local c, count, rest = one, 0, {}
    for _, x in ipairs(n) do
      if x.k == "sum" and #x == 1 and x[1].s < 0 then           -- Vorzeichen nach vorn
        local L = { k = "prod" }
        for _, y in ipairs(n) do for _, z in ipairs(y ~= x and { y } or x[1].n.k == "prod" and x[1].n or { x[1].n }) do L[#L + 1] = z end end
        return "signfront", { k = "sum", open = true, { s = -1, n = L } }
      end
      if rational(x) then c, count = c * x.t, count + 1 else rest[#rest + 1] = x end
    end
    -- gleiche Basis
    local groups, order = {}, {}
    for _, x in ipairs(n) do
      local a, e = split(x)
      local id = name(a)
      if not groups[id] then groups[id] = { a = a } order[#order + 1] = groups[id] end
      table.insert(groups[id], e)
      groups[id].power = groups[id].power or x.k == "pow"
      groups[id].first = groups[id].first or x
    end
    local L, hit = {}, false
    for _, g in ipairs(order) do
      if #g > 1 and (not rational(g.a) or g.power) then hit = true L[#L + 1] = exponent(g.a, plus(g)) else for i = 1, #g do L[#L + 1] = g[i] == g[1] and g.first or g.first end end
    end
    if hit then return "samebase", product(L) end
    if count > 1 or count == 1 and (c == one or not rational(n[1])) then
      if not (c == one) then table.insert(rest, 1, leaf(c)) end
      return count > 1 and "multiply" or "order", product(rest)
    end
    -- gleiche Hochzahl, Basen sind Zahlen
    for i, x in ipairs(n) do for j = i + 1, #n do
      local y = n[j]
      if x.k == "pow" and y.k == "pow" and rational(x.a) and rational(y.a) and name(x.e) == name(y.e) then
        local M_ = {}
        for k, z in ipairs(n) do if k == i then M_[#M_ + 1] = { k = "pow", a = leaf(x.a.t * y.a.t), e = x.e } elseif k ~= j then M_[#M_ + 1] = z end end
        return "sameexponent", product(M_)
      end
    end end
  elseif n.k == "quot" then
    local A, B = n.a.k == "prod" and { table.unpack(n.a) } or { n.a }, n.b.k == "prod" and { table.unpack(n.b) } or { n.b }
    if n.a.k == "quot" or n.b.k == "quot" then
      local a1, b1 = n.a, leaf(1) if a1.k == "quot" then a1, b1 = a1.a, a1.b end
      local a2, b2 = n.b, leaf(1) if a2.k == "quot" then a2, b2 = a2.a, a2.b end
      return "onequotient", { k = "quot", a = { k = "prod", a1, b2 }, b = { k = "prod", b1, a2 } }
    end
    local hit = false
    for i, x in ipairs(A) do
      local a, e = split(x)
      if not (rational(a) and x.k ~= "pow") then
        for j, y in ipairs(B) do
          local b, f = split(y)
          if name(a) == name(b) then
            hit = true
            local d = W.negative(f.t or W.value(f)) and plus({ e, { k = "leaf", t = f.t or W.value(f) } }, -1) or plus({ e, f }, -1)
            A[i] = exponent(a, d)
            table.remove(B, j)
            break
          end
        end
      end
    end
    if hit then return "quotientbase", #B == 0 and product(A) or { k = "quot", a = product(A), b = product(B) } end
    local x, y = rational(A[1]), rational(B[1])
    if x and y then
      local q = (A[1].t / B[1].t):rational()
      local u, v = E.new(Q.new((Q.parts(q)), 1)), E.new(Q.new((select(2, Q.parts(q))), 1))
      if not (u == A[1].t and v == B[1].t) then
        if u == one and #A > 1 then table.remove(A, 1) else A[1] = leaf(u) end
        if v == one then table.remove(B, 1) else B[1] = leaf(v) end
        return "cancel", #B == 0 and product(A) or { k = "quot", a = product(A), b = product(B) }
      end
    elseif y and B[1].t == one and #B == 1 then return "cancel", product(A) end
  end
end
local function finishing(roots)
  return function(n, top, o)
    if n.k == "pow" and n.e.k == "leaf" then
      local r = rational(n.e)
      if r and r.d ~= 1 and roots then
        local inner = r.n == 1 and n.a or { k = "pow", a = n.a, e = leaf(E.new(Q.new(r.n, 1))) }
        return "powerroot", r.d == 2 and { k = "call", name = "sqrt", final = true, inner } or { k = "call", name = "root", final = true, inner, leaf(E.new(Q.new(r.d, 1))) }
      end
    end
    if n.k == "prod" or n.k == "quot" then
      local law, new = powerrules(n, top, o)
      if law == "onequotient" or law == "multiply" or law == "cancel" then return law, new end
    end
  end
end
-- negative Hochzahlen auf die andere Seite des Bruchstrichs
local function turn(n)
  if n.k == "sum" then
    local L = { k = "sum" }
    for i, x in ipairs(n) do L[i] = { s = x.s, n = turn(x.n) } end
    return L
  end
  local a, b = n, leaf(1)
  if n.k == "quot" then a, b = n.a, n.b end
  local A, B, hit = {}, {}, false
  local function add(list, same, other)
    for _, x in ipairs(list.k == "prod" and list or { list }) do
      local e = x.k == "pow" and x.e.k == "leaf" and x.e.t
      if e and W.single(e) and W.negative(e) then
        hit = true
        other[#other + 1] = e == E.new(-1) and x.a or { k = "pow", a = x.a, e = leaf(-e) }
      elseif not (x.k == "leaf" and x.t == one) then same[#same + 1] = x end
    end
  end
  add(a, A, B) add(b, B, A)
  if not hit then return n end
  for _, L in ipairs { A, B } do for i, x in ipairs(L) do if rational(x) then table.insert(L, 1, table.remove(L, i)) break end end end
  return #B == 0 and product(A) or { k = "quot", a = product(A), b = product(B) }
end
local function numbers(n, top, o) return powerrules(n, top, o, true) end
function P.powers(s, o)
  o = o or {}
  return under(s, o, function(c)
    local n = W.read(s, "power", c)
    local roots = s:find("sqrt") or s:find("root") or s:find("cbrt")
    local L = W.run(n, powerrules, c)
    L = W.run(L.n, numbers, c, L)
    if o.exponents ~= "any" then
      local m = turn(L.n)
      local w = W.tex(m, c)
      if w ~= L[#L].s then L[#L + 1] = { s = w, law = "negativeexponent" } L.n = m end
      L = W.run(L.n, finishing(roots), c, L)
      L = W.run(L.n, function(n, top, k) local l, r = powerrules(n, top, k, true) if l ~= "rootpower" and l ~= "powerpower" then return l, r end end, c, L)
    end
    return L
  end)
end

------------------------------------------------------------------------
-- Quadratwurzeln
------------------------------------------------------------------------
local function squarepart(k)                  -- groesstes q mit q^2 | k
  local q = 1
  for p = 2, math.floor(math.sqrt(k)) do while k % (p * p) == 0 do k = k // (p * p) q = q * p end if p * p > k then break end end
  return q, k
end
local function root(n) return n.k == "call" and n.name == "sqrt" and n[1] or nil end
local function sqrt(n) return { k = "call", name = "sqrt", n } end
local function factorsof(n) return n.k == "prod" and n or { n } end
local function surd(n)                        -- c * sqrt(r) oder Zahl
  if n.k == "leaf" or root(n) and root(n).k == "leaf" then return true end
  if n.k == "prod" then for _, x in ipairs(n) do if not surd(x) then return false end end return true end
end
local function rootrules(n, top, o)
  local r = root(n)
  if r then
    local v = W.value(r)
    if r.k == "prod" and r.square then
      local q = E.apply("sqrt", r[1].k == "pow" and r[1].a.t ^ 2 or r[1].t)
      local b = #r == 2 and r[2] or nil
      return "partialroot", b and { k = "prod", leaf(q), sqrt(b) } or leaf(q)
    end
    if v:rational() then
      local q = E.apply("sqrt", v)
      if q:rational() then return "takeroot", leaf(q) end
      local a = v:rational()
      if a.d ~= 1 then return "rootquotient", { k = "quot", a = a.n == 1 and leaf(1) or sqrt(leaf(E.new(Q.new(a.n, 1)))), b = sqrt(leaf(E.new(Q.new(a.d, 1)))) } end
      if type(a.n) == "number" and a.n > 0 then
        local p, rest = squarepart(a.n)
        if p > 1 then return "splitsquare", sqrt { k = "prod", dots = true, square = true, hold = true, leaf(p * p), leaf(rest) } end
      end
    elseif W.single(v) and v.den:const() then
      local m = v.num:terms()[1]
      local a, b = E.new(1), E.new(1)
      if m.c.d == 1 and type(m.c.n) == "number" and m.c.n > 0 then local p, rest = squarepart(m.c.n) a, b = a * p, b * rest else b = b * E.new(m.c) end
      for x, k in pairs(m.e) do a, b = a * E.var(x) ^ (k // 2), b * E.var(x) ^ (k % 2) end
      if not (a == one) then
        if b == one then return "takeroot", leaf(E.apply("sqrt", a * a)) end
        return "splitsquare", sqrt { k = "prod", dots = true, square = true, hold = true, leaf(a * a), leaf(b) }
      end
    end
    if r.k ~= "leaf" and #E.symbols(v) == 0 and not hasroot then return "combine", sqrt(leaf(v)) end
  elseif n.k == "pow" and root(n.a) and whole(n.e) == 2 then return "squareroot", root(n.a)
  elseif n.k == "pow" and whole(n.e) and whole(n.e) > 1 then
    if rational(n.a) then return "powers", leaf(n.a.t ^ n.e.t) end
    if n.a.k == "sum" and #n.a == 2 and whole(n.e) == 2 then
      local x, y = n.a[1], n.a[2]
      return x.s * y.s > 0 and "binom1" or "binom2", { k = "sum", open = true, { s = 1, n = { k = "pow", a = x.n, e = leaf(2) } }, { s = x.s * y.s, n = { k = "prod", dots = true, leaf(2), x.n, y.n } }, { s = 1, n = { k = "pow", a = y.n, e = leaf(2) } } }
    end
    if n.a.k == "prod" then local L = { k = "prod" } for i, x in ipairs(n.a) do L[i] = { k = "pow", a = x, e = n.e } end return "productpower", L end
  elseif n.k == "prod" then
    local R_, num, rest, sums = {}, {}, {}, {}
    for _, x in ipairs(n) do
      if root(x) then R_[#R_ + 1] = root(x) elseif x.k == "leaf" then num[#num + 1] = x
      elseif x.k == "sum" then sums[#sums + 1] = x else rest[#rest + 1] = x end
    end
    if #rest > 0 then return nil end
    if #sums == 0 then
      if #R_ > 1 then
        if #R_ == 2 and name(R_[1]) == name(R_[2]) then num[#num + 1] = R_[1] return "squareroot", product(num) end
        local L = { k = "prod", dots = true }
        for _, x in ipairs(R_) do for _, y in ipairs(factorsof(x)) do L[#L + 1] = y end end
        num[#num + 1] = sqrt(leaf(W.value(L)))
        return "rootproduct", product(num)
      end
      if #num > 1 or #num == 1 and num[1] ~= n[1] then
        local c = one for _, x in ipairs(num) do c = c * x.t end
        if #R_ == 1 then return "multiply", c == one and sqrt(R_[1]) or { k = "prod", leaf(c), sqrt(R_[1]) } end
        return "multiply", leaf(c)
      end
      return nil
    end
    -- ausmultiplizieren
    local a, b = n[1], product { table.unpack(n, 2) }
    if b.k == "prod" then return nil end
    local function parts(x) return x.k == "sum" and x or { { s = 1, n = x } } end
    if a.k == "sum" and b.k == "sum" and #a == 2 and #b == 2 and name(a[1].n) == name(b[1].n) and name(a[2].n) == name(b[2].n) and a[1].s == b[1].s and a[2].s == -b[2].s then
      return "binom3", { k = "sum", open = true, { s = 1, n = { k = "pow", a = a[1].n, e = leaf(2) } }, { s = -1, n = { k = "pow", a = a[2].n, e = leaf(2) } } }
    end
    local L = { k = "sum", open = true }
    for _, x in ipairs(parts(a)) do for _, y in ipairs(parts(b)) do 
      L[#L + 1] = { s = x.s * y.s, n = rational(y.n) and y.n.t == one and x.n or rational(x.n) and x.n.t == one and y.n or { k = "prod", dots = true, x.n, y.n } }
    end end
    return (#parts(a) > 1 and #parts(b) > 1) and "each" or "distributive", L
  elseif n.k == "quot" then
    local b = n.b
    local B = factorsof(b)
    local ra, rb = root(n.a), root(b)
    if ra and rb then
      local q = (W.value(ra) / W.value(rb))
      if q.den:const() and (not q:rational() or q:rational().d == 1) then return "rootquotient", sqrt(leaf(q)) end
    end
    if b.k == "leaf" then
      if b.t == one then return "cancel", n.a end
      local v = W.value(n.a) / b.t
      -- Zahlen kuerzen
      if n.a.k == "leaf" then local w = leaf(v) if v:rational() and not (E.tex(v) == name(n)) then return "cancel", w end return nil end
      if n.a.k == "prod" and rational(n.a[1]) then
        local q = (n.a[1].t / b.t):rational()
        if q then
          local u, d = E.new(Q.new((Q.parts(q)), 1)), E.new(Q.new((select(2, Q.parts(q))), 1))
          if not (d == b.t) then
            local L = { table.unpack(n.a) } if u == one then table.remove(L, 1) else L[1] = leaf(u) end
            return "cancel", d == one and product(L) or { k = "quot", a = product(L), b = leaf(d) }
          end
        end
      end
      if n.a.k == "sum" and b.t:rational() then
        local good, L = true, { k = "sum" }
        for i, x in ipairs(n.a) do
          local q = surd(x.n) and W.value(x.n) / b.t
          local c = q and #q.num:terms() == 1 and q.num:terms()[1].c
          if not c or c.d ~= 1 then good = false break end
          L[i] = { s = x.s, n = x.n.k == "leaf" and leaf(q) or E.new(c) == one and x.n[#x.n] or E.new(c) == one and x.n or { k = "prod", leaf(E.new(c)), x.n.k == "prod" and x.n[#x.n] or x.n } }
        end
        if good then return "cancel", L end
      end
      return nil
    end
    for _, x in ipairs(B) do
      if root(x) and surd(b) then
        local a = n.a.k == "prod" and { table.unpack(n.a) } or { n.a }
        if #a == 1 and a[1].k == "leaf" and a[1].t == one then a = {} end
        a[#a + 1] = x
        local L = { table.unpack(B) } L[#L + 1] = x
        L.k, L.dots = "prod", true
        return "rationalize", { k = "quot", a = #a == 1 and a[1] or { k = "prod", dots = true, table.unpack(a) }, b = L }
      end
    end
    if b.k == "sum" and #b == 2 and surd(b[1].n) and surd(b[2].n) then
      local c = { k = "sum", b[1], { s = -b[2].s, n = b[2].n } }
      return "conjugate", { k = "quot", a = n.a.k == "leaf" and n.a.t == one and c or { k = "prod", n.a, c }, b = { k = "prod", b, c } }
    end
  elseif n.k == "sum" then
    local seen, hit = {}, false
    for _, x in ipairs(n) do
      if x.n.k == "sum" then
        local L = { k = "sum" }
        for _, y in ipairs(n) do if y.n.k == "sum" then for _, z in ipairs(y.n) do L[#L + 1] = { s = y.s * z.s, n = z.n } end else L[#L + 1] = y end end
        return x.s < 0 and "minus" or "plus", L
      end
      if not surd(x.n) then return nil end
      local t = W.value(x.n)
      local m = t.num:terms()[1]
      local id = ""
      local N = {} for v, k in pairs(m and m.e or {}) do N[#N + 1] = v .. "^" .. k end
      table.sort(N) id = table.concat(N, "*")
      if seen[id] or not m then hit = true end
      seen[id] = seen[id] or { c = E.new(0), i = #seen + 1, n = x.n }
      local g = seen[id]
      if g.i > #seen then seen[g.i] = id end
      g.c = g.c + (m and E.new(m.c) * x.s or 0)
    end
    if hit then
      local L = { k = "sum" }
      for _, id in ipairs(seen) do
        local g = seen[id]
        if not g.c:iszero() then
          local neg = W.negative(g.c)
          local c = neg and -g.c or g.c
          local base = g.n.k == "prod" and (function() local K = {} for _, x in ipairs(g.n) do if not rational(x) then K[#K + 1] = x end end return product(K) end)() or g.n
          local y = id == "" and leaf(c) or c == one and base or { k = "prod", leaf(c), base }
          if g.n.k == "leaf" and id ~= "" then y = leaf(W.value(g.n) / E.new(W.value(g.n).num:terms()[1].c) * c) end
          L[#L + 1] = { s = neg and -1 or 1, n = y }
        end
      end
      if #L == 0 then return "combine", leaf(0) end
      return "combine", #L == 1 and L[1].s > 0 and L[1].n or L
    end
    if #n == 1 and n[1].s > 0 then return "plus", n[1].n end
  end
end
function P.roots(s, o)
  o = o or {}
  return under(s, o, function(c)
    return W.run(W.read(s, "fraction", c), rootrules, c)
  end)
end

------------------------------------------------------------------------
-- Logarithmen
------------------------------------------------------------------------
local isbase = { ln = true, lg = true, lb = true, log = true }
local function basis(n) return n.name == "ln" and leaf(E.apply("exp", 1)) or n.name == "lg" and leaf(10) or n.name == "lb" and leaf(2) or n[1] end
local function argument(n) return n.name == "log" and n[2] or n[1] end
local function logof(n, a) if n.name == "log" then return { k = "call", name = "log", n[1], a } end return { k = "call", name = n.name, a } end
local function exactlog(n)                    -- r mit basis^r = Argument, falls rational
  local a, b = W.value(argument(n)), W.value(basis(n))
  local r = E.apply("log", b, a)
  return r:rational() and r or nil
end
local function expandlog(n, top, o)
  if n.k == "call" and isbase[n.name] then
    local a = argument(n)
    if a.k == "pow" and name(a.a) == name(basis(n)) then return "logbase", a.e end
    if name(a) == name(basis(n)) then return "logbase", leaf(1) end
    if a.k == "call" and (a.name == "sqrt" or a.name == "root" or a.name == "cbrt") then
      local m = a.name == "sqrt" and 2 or a.name == "cbrt" and 3 or whole(a[2])
      return "rootpower", logof(n, { k = "pow", a = a[1], e = leaf(E.new(Q.new(1, m))) })
    end
    if a.k == "prod" then
      local L = { k = "sum", open = true }
      for i, x in ipairs(a) do L[i] = { s = 1, n = logof(n, x) } end
      return "logproduct", L
    elseif a.k == "quot" then
      if a.a.k == "leaf" and a.a.t == one then return "logquotient", { k = "sum", { s = -1, n = logof(n, a.b) } } end
      return "logquotient", { k = "sum", { s = 1, n = logof(n, a.a) }, { s = -1, n = logof(n, a.b) } }
    elseif a.k == "pow" then return "logpower", { k = "prod", dots = true, a.e, logof(n, a.a) } end
    local v = a.k == "leaf" and a.t:rational() and exactlog(n)
    if v then
      if a.t == one then return "logbase", leaf(0) end
      if o.detail ~= "less" then return "numberpower", logof(n, { k = "pow", a = basis(n), e = leaf(v) }) end
      return "logbase", leaf(v)
    end
  elseif n.k == "prod" then
    local c, rest, count = one, {}, 0
    for _, x in ipairs(n) do if rational(x) then c, count = c * x.t, count + 1 else rest[#rest + 1] = x end end
    if count > 1 then if not (c == one) then table.insert(rest, 1, leaf(c)) end return "multiply", product(rest) end
    for i, x in ipairs(n) do if x.k == "sum" and #n == 2 and #x > 1 then
      local L = { k = "sum" }
      for j, y in ipairs(x) do L[j] = { s = y.s, n = { k = "prod", dots = true, n[3 - i], y.n } } end
      return "distributive", L
    end end
  elseif n.k == "sum" then
    for _, x in ipairs(n) do
      if x.n.k == "sum" then
        local L = { k = "sum" }
        for _, y in ipairs(n) do if y.n.k == "sum" then for _, z in ipairs(y.n) do L[#L + 1] = { s = y.s * z.s, n = z.n } end else L[#L + 1] = y end end
        return x.s < 0 and "minus" or "plus", L
      end
    end
    if #n == 1 and n[1].s > 0 then return "plus", n[1].n end
    local c, count, rest = E.new(0), 0, {}
    for _, x in ipairs(n) do if rational(x.n) then c, count = c + x.n.t * x.s, count + 1 else rest[#rest + 1] = x end end
    if count > 1 then
      if not c:iszero() then table.insert(rest, 1, W.signedleaf(c)) end
      rest.k = "sum"
      return "combine", #rest == 0 and leaf(0) or rest
    end
  end
end
local function collectlog(n, top, o)
  if n.k == "prod" then
    for i, x in ipairs(n) do
      if x.k == "call" and isbase[x.name] then
        local r = {}
        for j, y in ipairs(n) do if j ~= i then r[#r + 1] = y end end
        local c = W.value(product(r))
        local a = argument(x)
        return "logpower", logof(x, { k = "pow", a = a, e = leaf(c) })
      end
    end
  elseif n.k == "sum" then
    local A, B, first, rest = {}, {}, nil, {}
    for _, x in ipairs(n) do
      if x.n.k == "call" and isbase[x.n.name] and (not first or name(basis(first)) == name(basis(x.n))) then
        first = first or x.n
        local a = argument(x.n)
        for _, y in ipairs(a.k == "prod" and a or { a }) do table.insert(x.s > 0 and A or B, y) end
      else rest[#rest + 1] = x end
    end
    if not first then return nil end
    if #rest > 0 then                          -- Zahl als Logarithmus
      for i, x in ipairs(n) do
        if rational(x.n) then
          local L = { k = "sum", table.unpack(n) }
          L[i] = { s = x.s, n = logof(first, { k = "pow", a = basis(first), e = x.n }) }
          return "logbase", L
        end
      end
      if #A + #B < 2 then return nil end
    end
    if #A + #B < 2 and n[1].s > 0 then return nil end
    local a = product(A)
    if #B > 0 then a = { k = "quot", a = a, b = product(B) } end
    local r = logof(first, a)
    if #rest > 0 then table.insert(rest, 1, { s = 1, n = r }) rest.k = "sum" r = rest end
    return #B == 0 and "logproduct" or "logquotient", r
  end
end
function P.logarithms(s, o)
  o = o or {}
  return under(s, o, function(c)
    local n = W.read(s, "power", c)
    local L = W.run(n, o.collect and collectlog or expandlog, c)
    if o.collect and L.n.k == "call" then
      local a = argument(L.n)
      local K = P.powers(a.k == "leaf" and E.text(a.t) or W.text(a), setmetatable({ exponents = nil }, { __index = o }))
      if K then for i = 2, #K do L[#L + 1] = { s = W.tex(logof(L.n, W.raw(K[i].s, 3)), c), law = K[i].law } end end
    end
    return L
  end)
end

------------------------------------------------------------------------
-- Wissenschaftliche Schreibweise
------------------------------------------------------------------------
W.laws.comma = { "Komma verschieben", "move the decimal point" }
W.laws.sortpowers = { "Zahlen und Zehnerpotenzen ordnen", "sort numbers and powers of ten" }
W.laws.computepowers = { "ausrechnen", "evaluate" }
-- Zahl als Ziffern und Lage des Kommas: 0.00045 -> "45", -4
local function decimal(s)
  local sg, a, e = s:match("^%s*(%-?)([%d%.]+)[eE]?([%+%-]?%d*)%s*$")
  if not a or a:find("%..*%.") then fail("'" .. s .. "' ist keine Zahl") end
  local i, f = a:match("^(%d*)%.?(%d*)$")
  return sg == "-", i, f, tonumber(e) or 0
end
local function shown(neg, i, f, o)            -- Ziffern als Zahl
  i = i:gsub("^0+", "") if i == "" then i = "0" end
  f = f:gsub("0+$", "")
  return (neg and "-" or "") .. i .. (f ~= "" and (o.lang == "en" and "." or "{,}") .. f or "")
end
local function normal(neg, i, f, e)           -- eine Ziffer ungleich 0 vor dem Komma
  local d = i .. f
  local first = d:find("[1-9]")
  if not first then return neg, "0", "", 0 end
  return neg, d:sub(first, first), d:sub(first + 1), e + #i - first
end
local function ten(e) return "10^{" .. e .. "}" end
function P.scientific(s, o)
  o = o or {}
  return W.protect(function()
    s = s:gsub("%s+", ""):gsub("\\cdot", "*"):gsub("%*10%^{?(%-?%d+)}?", "e%1")
    local parts, ops = {}, {}
    for op, x in ("*" .. s):gmatch("([%*/])([^%*/]+)") do parts[#parts + 1] = x ops[#ops + 1] = op end
    if #parts == 0 then fail("keine Zahl angegeben") end
    local L, N = {}, {}
    for k, x in ipairs(parts) do N[k] = { decimal(x) } N[k].m = { normal(table.unpack(N[k])) } end
    local function raw(n) return shown(n[1], n[2], n[3], o) .. (n[4] ~= 0 and "\\cdot " .. ten(n[4]) or "") end
    local function sci(n) return shown(n[1], n[2], n[3], o) .. "\\cdot " .. ten(n[4]) end
    if #parts == 1 then
      L[1] = { s = raw(N[1]) }
      if sci(N[1].m) ~= L[1].s then
        local k = N[1].m[4] - N[1][4]
        L[2] = { s = sci(N[1].m), law = "comma", info = k ~= 0 and math.abs(k) .. (o.lang == "en" and (math.abs(k) == 1 and "\\text{ place}" or "\\text{ places}") or (math.abs(k) == 1 and "\\text{ Stelle}" or "\\text{ Stellen}")) or nil }
      end
      L.exponent, L.mantissa = N[1].m[4], tonumber((N[1].m[1] and "-" or "") .. N[1].m[2] .. "." .. N[1].m[3] .. "0")
      return L
    end
    local function chain(f)
      local top, low = {}, {}
      for k in ipairs(N) do table.insert(ops[k] == "*" and top or low, f(N[k])) end
      local a = #top == 0 and "1" or table.concat(top, "\\cdot ")
      return #low == 0 and a or "\\frac{" .. a .. "}{" .. table.concat(low, "\\cdot ") .. "}"
    end
    L[1] = { s = chain(raw) }
    local first = chain(function(n) return sci(n.m) end)
    if first ~= L[1].s then L[2] = { s = first, law = "comma" } end
    L[#L + 1] = { s = chain(function(n) return shown(n.m[1], n.m[2], n.m[3], o) end) .. "\\cdot " .. chain(function(n) return ten(n.m[4]) end), law = "sortpowers" }
    local q, e = Q.new(1), 0
    for k, n in ipairs(N) do
      local m = Q.parse((n.m[1] and "-" or "") .. n.m[2] .. "." .. n.m[3] .. "0")
      if ops[k] == "*" then q, e = q * m, e + n.m[4] else q, e = q / m, e - n.m[4] end
    end
    local x = Q.value(q)
    local w = ("%.10g"):format(x)
    local exact = Q.parse(w) == q
    if not exact then w = ("%." .. (o.digits or 4) .. "g"):format(x) end
    local neg, i, f = decimal(w)
    L[#L + 1] = { s = shown(neg, i, f, o) .. "\\cdot " .. ten(e), law = "computepowers", rel = not exact and "\\approx" or nil }
    local m = { normal(neg, i, f, e) }
    if m[4] ~= e then L[#L + 1] = { s = sci(m), law = "comma" } end
    L.exponent, L.mantissa = m[4], tonumber((m[1] and "-" or "") .. m[2] .. "." .. m[3] .. "0")
    return L
  end)
end
return P
