-- hhgym-cas-cluster.lua -- Haeufungswerte, lim sup und lim inf von Folgen und Funktionen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local H = require('hhgym-cas-cluster')
--   r = H.sequence("(-1)^n (1+1/n)", "n", o)      n durchlaeuft die natuerlichen Zahlen; auch sin(n pi/3), n mod 3, n // 2
--   r = H.func("sin(1/x)", "x", a, side, o)       a, side und o wie bei C.limit in hhgym-cas-calculus
--       r.kind = "set": r.parts = { { lo =, hi = }, .. } Haeufungswerte, aufsteigend; ein einzelner Wert hat lo == hi;
--                       ein Ende ist { t = Term, x = Lua-Zahl }, ohne t gerundet, oder "inf", "-inf"
--                       r.sup, r.inf: lim sup und lim inf in derselben Form
--                       (nil, wenn die Reihenfolge der Werte von Parametern abhaengt)
--                       r.unknown = true: lim sup und lim inf stehen fest, die Haeufungswerte nicht
--              "undefined" (dort ist der Term nicht definiert) oder "open" (nicht bestimmt, r.why)
--       r.period: Zahl der Teilfolgen, in die eine Folge zerlegt wurde
--   H.limit(r)                                     Grenzwert als { kind = "finite"|"inf"|"-inf"|"none"|.., t = } wie bei C.limit
--   H.settex(r, o), H.endtex(r.sup, o)             Formeln
--   H.tex(kind, s, x, a, side, o)                  ganze Zeile; kind = "sup", "inf" oder "lim"; a = nil: Folge
-- Folgen werden in Teilfolgen n = mk + j zerlegt, auf denen (-1)^n, sin(pi q n), n mod q feste Werte haben. Bleibt eine
-- Schwingung wie sin(n) uebrig, liegen ihre Werte dicht, weil pi irrational ist (Satz von Weyl).
local H = {}
local E = require("hhgym-cas-expression")
local C = require("hhgym-cas-calculus")
local Q = require("hhgym-cas-rational")
local R = require("hhgym-cas-reader")
local G = require("hhgym-cas-gaussian")
local N = require("hhgym-cas-divisors")
local kernel, new = E.kernel, E.new
local has = C.has
local function fail(s) error({ s }, 0) end

------------------------------------------------------------------------
-- Enden und Mengen
------------------------------------------------------------------------
local function number(t) if #E.symbols(t) > 0 then return nil end local v = E.value(t) return v == v and v or nil end
local function exact(t) t = new(t) return { t = t, x = number(t) } end
local function size(a) if a == "inf" then return math.huge elseif a == "-inf" then return -math.huge end return a.x end
local function same(a, b)
  if a == b then return true end
  if type(a) ~= "table" or type(b) ~= "table" then return false end
  if a.t and b.t then return E.equal(a.t, b.t) == true end
  return a.x and b.x and math.abs(a.x - b.x) < 1e-9 * math.max(1, math.abs(a.x)) or false
end
local function ordered(a, b)
  local x, y = size(a), size(b)
  if not x or not y then fail("die Lage der Häufungswerte hängt von Parametern ab") end
  if x > y then a, b = b, a end
  return { lo = a, hi = b }
end
local function pointpart(a) return { lo = a, hi = a } end
-- Vereinigung; out.up, out.down: es gibt auch unbeschraenkte Teilfolgen
local function union(L)
  local out, all = { kind = "set", parts = {} }, {}
  for _, r in ipairs(L) do
    if r.kind ~= "set" then return r end
    out.up, out.down, out.unknown = out.up or r.up, out.down or r.down, out.unknown or r.unknown
    for _, p in ipairs(r.parts) do
      local double = false
      for _, q in ipairs(all) do double = double or same(p.lo, q.lo) and same(p.hi, q.hi) end
      if not double then all[#all + 1] = p end
    end
  end
  if #all > 1 then
    local points, loose = true, false
    for _, p in ipairs(all) do points = points and same(p.lo, p.hi) loose = loose or not size(p.lo) or not size(p.hi) end
    if loose then                               -- Punkte mit Parametern: Reihenfolge offen
      if not points then fail("die Lage der Häufungswerte hängt von Parametern ab") end
      out.parts, out.unsorted = all, true
      out.sup, out.inf = out.up and "inf" or nil, out.down and "-inf" or nil
      return out
    end
    table.sort(all, function(a, b) return size(a.lo) < size(b.lo) end)
  end
  for _, p in ipairs(all) do
    local last = out.parts[#out.parts]
    if last and size(p.lo) <= size(last.hi) + 1e-12 then
      if size(p.hi) > size(last.hi) then out.parts[#out.parts] = { lo = last.lo, hi = p.hi } end
    else out.parts[#out.parts + 1] = p end
  end
  local n = #out.parts
  if n > 0 and out.parts[1].lo == "-inf" then out.down = true end
  if n > 0 and out.parts[n].hi == "inf" then out.up = true end
  out.sup = out.up and "inf" or n > 0 and out.parts[n].hi or "-inf"
  out.inf = out.down and "-inf" or n > 0 and out.parts[1].lo or "inf"
  return out
end

------------------------------------------------------------------------
-- Schwingungen: Wertebereich von F(sin u, cos u, ..) mit u -> unendlich
------------------------------------------------------------------------
local cluster
local function finite(t, w) local r = C.limit(t, w.x, w.a, w.side, w.o) return r.kind == "finite" and r.t or nil, r end
-- Werte einer Folge u(n) modulo 2 pi dicht? (Funktionen: immer, wenn u -> unendlich)
local function dense(u, w)
  if not w.discrete then return true end
  local P, n = E.poly(u, w.x)
  if P then
    for k = 1, n do                             -- Koeffizient / pi irrational?
      local A, m = E.poly(P[k] or new(0), "pi")
      local good = A and not (m == 1 and (A[0] or new(0)):iszero())
      for i = 0, m or -1 do good = good and (not A[i] or A[i]:rational()) end
      if good and not P[k]:iszero() then return true end
    end
    return false
  end
  local d = C.diff(u, w.x)
  local r = d and finite(d, w)
  return r and r:iszero() or false
end
local function split(p, far)                    -- Polynom in den schwingenden Bausteinen: { { c =, e = {} }, .. }
  local L = {}
  for _, s in ipairs(p:terms()) do
    local c, e, key = new(s.c), {}, {}
    for v, k in pairs(s.e) do if far[v] then e[v] = k key[#key + 1] = v .. "^" .. k else c = c * E.var(v) ^ k end end
    table.sort(key)
    key = table.concat(key, "*")
    if not L[key] then L[key] = { c = new(0), e = e } L[#L + 1] = L[key] end
    L[key].c = L[key].c + c
  end
  return L
end
local function polynomial(L, v)                 -- Koeffizienten, wenn nur v vorkommt
  local P, n = {}, 0
  for _, s in ipairs(L) do
    local k = 0
    for u, e in pairs(s.e) do if u ~= v then return nil end k = e end
    P[k] = (P[k] or new(0)) + s.c n = math.max(n, k)
  end
  while n > 0 and (not P[n] or P[n]:iszero()) do n = n - 1 end
  for k = 0, n do P[k] = P[k] or new(0) end
  return P, n
end
local function sample(A, B, waves, turns)       -- gerundeter Wertebereich ueber eine volle Periode
  local function eval(L, z)
    local s = 0
    for _, m in ipairs(L) do
      local p = m.x
      for v, k in pairs(m.e) do local q = waves[v] p = p * (q.sine and math.sin or math.cos)(q.r * z + q.c) ^ k end
      s = s + p
    end
    return s
  end
  for _, L in ipairs { A, B } do for _, m in ipairs(L) do m.x = number(m.c) or fail("Schwingung mit Parametern") end end
  local n, period = 1440 * turns, 2 * math.pi * turns
  local sign, lo, hi, at, bt
  local function f(z) return eval(A, z) / eval(B, z) end
  for i = 0, n do
    local z = period * i / n
    local d = eval(B, z)
    local s = d > 1e-9 and 1 or d < -1e-9 and -1 or 0
    if s == 0 or sign and s ~= sign then fail("Schwingung im Nenner") end
    sign = s
    local v = eval(A, z) / d
    if not lo or v < lo then lo, at = v, z end
    if not hi or v > hi then hi, bt = v, z end
  end
  local function refine(z, s)
    local a, b, g = z - period / n, z + period / n, (math.sqrt(5) - 1) / 2
    for _ = 1, 60 do
      local p, q = b - g * (b - a), a + g * (b - a)
      if s * f(p) > s * f(q) then b = q else a = p end
    end
    return f((a + b) / 2)
  end
  return { x = refine(at, -1) }, { x = refine(bt, 1) }
end
local function vanishes(B, waves, turns)
  return next(waves) ~= nil and not pcall(sample, { { c = new(1), e = {} } }, B, waves, turns)
end
local function set(L) return union { { kind = "set", parts = L } } end
-- cos^2 = 1 - sin^2, wenn dann nur noch ein Baustein vorkommt
local function onewave(L, v, w)
  local out = {}
  for _, s in ipairs(L) do
    local k = s.e[w] or 0
    if k % 2 == 1 then return nil end
    for j = 0, k // 2 do
      local b = 1
      for i = 1, j do b = b * (k // 2 - i + 1) // i end
      out[#out + 1] = { c = s.c * (j % 2 == 0 and b or -b), e = { [v] = (s.e[v] or 0) + 2 * j } }
    end
  end
  return out
end
local function range(A, B, waves, turns)
  local names = {}
  for v in pairs(waves) do names[#names + 1] = v end
  table.sort(names)
  if #names == 2 and waves[names[1]].u == waves[names[2]].u and waves[names[1]].sine ~= waves[names[2]].sine then
    if #A == 1 and #B == 1 and next(B[1].e) then -- a tan(u), a cot(u)
      local p, i = next(A[1].e)
      local q, j = next(B[1].e)
      if i == 1 and j == 1 and p ~= q and not next(A[1].e, p) and not next(B[1].e, q) then return set { { lo = "-inf", hi = "inf" } } end
    end
    for i = 1, 2 do
      local a, b = onewave(A, names[i], names[3 - i]), onewave(B, names[i], names[3 - i])
      if a and b then A, B, waves, names = a, b, { [names[i]] = waves[names[i]] }, { names[i] } break end
    end
  end
  if #names == 1 then
    local v = names[1]
    local P, n = polynomial(A, v)
    local D, m = polynomial(B, v)
    if m == 0 then for k = 0, n do P[k] = P[k] / D[0] end end
    if m == 0 and n == 1 then
      local c = P[1]
      if #E.symbols(c) > 0 or #E.symbols(P[0]) > 0 then
        c = E.apply("abs", c)
        return { kind = "set", parts = { { lo = exact(P[0] - c), hi = exact(P[0] + c) } } }
      end
      return set { ordered(exact(P[0] - c), exact(P[0] + c)) }
    end
    if m == 0 and n == 2 then
      local function at(s) return exact(P[0] + P[1] * s + P[2] * s * s) end
      local L, top = { at(new(-1)), at(new(1)) }, -P[1] / (2 * P[2])
      local x = number(top) or fail("Schwingung mit Parametern")
      if math.abs(x) <= 1 then L[3] = at(top) end
      table.sort(L, function(a, b) return size(a) < size(b) end)
      return set { { lo = L[1], hi = L[#L] } }
    end
    if m == 1 and n <= 1 then
      P[1] = P[1] or new(0)
      local pole = -D[0] / D[1]
      local x = number(pole) or fail("Schwingung mit Parametern")
      local function at(s) local d = D[0] + D[1] * s return not d:iszero() and exact((P[0] + P[1] * s) / d) or nil end
      local l, r = at(-1), at(1)
      if math.abs(x) > 1 then return set { ordered(l, r) } end
      -- f = P1/D1 + z/(D1 (s - pole)) mit z = P(pole)
      local z = number((P[0] + P[1] * pole) / D[1]) or fail("Schwingung mit Parametern")
      if math.abs(z) < 1e-14 then fail("Schwingung im Nenner") end
      local L = {}
      if l then L[#L + 1] = z > 0 and { lo = "-inf", hi = l } or { lo = l, hi = "inf" } end
      if r then L[#L + 1] = z > 0 and { lo = r, hi = "inf" } or { lo = "-inf", hi = r } end
      return set(L)
    end
  elseif #names == 2 and #B == 1 and not next(B[1].e) then     -- a + b sin u + c cos u
    local p, q = waves[names[1]], waves[names[2]]
    local a, c, linear = new(0), {}, p.u == q.u and p.sine ~= q.sine
    for _, s in ipairs(A) do
      local v, k = next(s.e)
      if not v then a = s.c elseif k ~= 1 or next(s.e, v) then linear = false else c[v] = s.c end
    end
    if linear then
      local d = B[1].c
      local r = E.apply("sqrt", (c[names[1]] ^ 2 + c[names[2]] ^ 2) / d ^ 2)
      return { kind = "set", parts = { { lo = exact(a / d - r), hi = exact(a / d + r) } } }
    end
  end
  local lo, hi = sample(A, B, waves, turns)
  return set { { lo = lo, hi = hi } }
end
-- streng monotone Funktion oder Betrag einer beschraenkten Schwingung: t = a + b f(w)
local monotone = { exp = true, atan = true, sqrt = true, ln = true, tanh = true, sinh = true, asin = true }
local function outer(t, w)
  local v
  for _, u in ipairs(t.num:vars()) do
    local k = kernel[u]
    if k and k.a and E.is(k.a) and has(k.a, w.x) and (monotone[k.fn] or k.fn == "abs") and C.limit(k.a, w.x, w.a, w.side, w.o).kind ~= "finite" then
      if v then return nil end
      v = u
    end
  end
  if not v then return nil end
  local k, P = kernel[v], polynomial(split(t.num, { [v] = true }), v)
  if #P ~= 1 then return nil end
  local den = new(0)
  for _, m in ipairs(split(t.den, {})) do den = den + m.c end
  for _, u in ipairs(t.den:vars()) do if u == v then return nil end end
  local a, b = finite(P[0] / den, w), finite(P[1] / den, w)
  if not a or not b or b:iszero() then return nil end
  local r = cluster(k.a, w)
  if r.kind ~= "set" or r.up or r.down then return nil end
  local L = {}
  for i, p in ipairs(r.parts) do
    local function map(e)
      if e.t then return exact(a + b * E.apply(k.fn, e.t)) end
      local f = E.apply(k.fn, E.var(w.x))
      return { x = number(a) + number(b) * E.value(f, { [w.x] = e.x }) }
    end
    if k.fn == "abs" and size(p.lo) < 0 and size(p.hi) > 0 then
      local top = -size(p.lo) > size(p.hi) and p.lo or p.hi
      L[i] = ordered(exact(a), map(top))
    else L[i] = ordered(map(p.lo), map(p.hi)) end
  end
  return set(L)
end
local function oscillation(t, w)
  local far, waves, list = {}, {}, {}
  for _, p in ipairs { t.num, t.den } do
    for _, v in ipairs(p:vars()) do
      local k = kernel[v]
      if k and not far[v] and (k.fn == "sin" or k.fn == "cos") and has(k.a, w.x) then
        local r = C.limit(k.a, w.x, w.a, w.side, w.o)
        if r.kind == "inf" or r.kind == "-inf" then far[v] = true list[#list + 1] = v end
      end
    end
  end
  if #list == 0 then return outer(t, w) or { kind = "open", why = "Schwingung" } end
  table.sort(list)
  local u, turns = kernel[list[1]].a, 1
  if not dense(u, w) then return { kind = "open", why = "Verteilung der Winkel nicht bekannt" } end
  for _, v in ipairs(list) do                   -- alle Winkel als r u + c
    local k = kernel[v]
    local r = finite(k.a / u, w)
    local q = r and r:rational()
    local c = q and finite(k.a - r * u, w)
    if not c then return { kind = "open", why = "mehrere unabhängige Schwingungen" } end
    waves[v] = { sine = k.fn == "sin", r = q.n / q.d, c = #list > 1 and (number(c) or fail("Schwingung mit Parametern")) or 0, u = E.text(k.a) }
    turns = N.lcm { turns, q.d }
  end
  local A, B = split(t.num, far), split(t.den, far)
  for _, g in ipairs(B) do                      -- mit dem groessten Glied des Nenners kuerzen
    local a, b, ok, fixed = {}, {}, true, true
    for i, L in ipairs { B, A } do
      for _, s in ipairs(L) do
        if ok then
          fixed = fixed and not has(s.c / g.c, w.x)
          local c, r = finite(s.c / g.c, w)
          if c then if not c:iszero() then local M = i == 1 and b or a M[#M + 1] = { c = c, e = s.e } end
          elseif i == 1 then ok = false else a.unbounded = r end
        end
      end
    end
    if ok and not fixed then                     -- Nullstellen des Nenners: kleine Aenderungen haben grosse Folgen
      local used = {}
      for _, s in ipairs(b) do for v in pairs(s.e) do used[v] = waves[v] end end
      if vanishes(b, used, turns) then return { kind = "open", why = "Schwingung im Nenner" } end
    end
    if ok and not a.unbounded then
      if #a == 0 then return set { pointpart(exact(0)) } end
      local used = {}
      for _, L in ipairs { a, b } do for _, s in ipairs(L) do for v in pairs(s.e) do used[v] = waves[v] end end end
      if not next(used) then return set { pointpart(exact(a[1].c / b[1].c)) } end
      return range(a, b, used, turns)
    end
    if ok and #b == 1 and not next(b[1].e) then  -- a(x) + b(x) sin u mit unbeschraenktem b
      local rest, wave
      for _, s in ipairs(A) do
        local v, k = next(s.e)
        if not v then rest = s.c elseif wave or k ~= 1 or next(s.e, v) then return { kind = "open", why = "Schwingung" } else wave = s.c end
      end
      if not wave then return { kind = "open", why = "Schwingung" } end
      local r = C.limit(wave / g.c, w.x, w.a, w.side, w.o)
      if r.kind == "finite" then                 -- der Rest waechst allein
        r = C.limit(rest / g.c, w.x, w.a, w.side, w.o)
        return union { { kind = "set", parts = {}, up = r.kind == "inf", down = r.kind == "-inf" } }
      end
      local q = rest and C.limit(rest / wave, w.x, w.a, w.side, w.o) or { kind = "finite", t = new(0) }
      local x = q.kind == "finite" and number(q.t)
      if x and math.abs(x) < 1 then
        if w.discrete then return union { { kind = "set", parts = {}, up = true, down = true, unknown = true } } end
        return set { { lo = "-inf", hi = "inf" } }
      elseif x and math.abs(x) > 1 or q.kind == "inf" or q.kind == "-inf" then
        r = C.limit(rest / g.c, w.x, w.a, w.side, w.o)
        return union { { kind = "set", parts = {}, up = r.kind == "inf", down = r.kind == "-inf" } }
      end
    end
  end
  return { kind = "open", why = "Schwingung" }
end
function cluster(t, w)
  local r = C.limit(t, w.x, w.a, w.side, w.o)
  if r.kind == "finite" then return { kind = "set", parts = { pointpart(exact(r.t)) } } end
  if r.kind == "inf" or r.kind == "-inf" then return { kind = "set", parts = {}, up = r.kind == "inf", down = r.kind == "-inf" } end
  if r.kind == "undefined" then return r end
  return oscillation(t, w)
end

------------------------------------------------------------------------
-- Folgen
------------------------------------------------------------------------
local trig = { sin = true, cos = true, tan = true, cot = true, sec = true, csc = true }
local function multiple(p) error({ period = p }, 0) end
-- Rest eines Polynoms in n (mit ganzzahligem n) modulo q; wirft die noetige Verfeinerung der Teilfolge
local function residue(A, n, q, unit)
  local P, deg = E.poly(A, n)
  if not P then return nil end
  local c, rest = P[0] or new(0), new(0)
  for k = 1, deg do
    local r = P[k] and not P[k]:iszero() and (P[k] / unit):rational()
    if r then
      local s = r / q
      if not Q.precise(s) or not s.d then return nil end
      if s.d ~= 1 then multiple(s.d) end
    elseif P[k] then rest = rest + P[k] * E.var(n) ^ k end
  end
  return c, rest
end
local function rewrite(tree, n, o)
  local count = 0
  local function build(t) return E.build(t, o) end
  local function keep(t) count = count + 1 local name = "#" .. count o.names[name] = t return { op = "name", name = name } end
  local function integer(t, q)                  -- Wert von t modulo q als Bruch, wenn n die Teilfolge durchlaeuft
    local c, rest = residue(t, n, q, new(1))
    if c and rest:iszero() then return c:rational() end
  end
  local function go(t)
    if type(t) ~= "table" then return t end
    local r = {}
    for k, v in pairs(t) do r[k] = v end
    if t.a then r.a = go(t.a) end
    if t.b then r.b = go(t.b) end
    if t.args then r.args = {} for i, v in ipairs(t.args) do r.args[i] = go(v) end end
    if r.op == "call" and trig[r.name] and #r.args == 1 then
      local c, rest = residue(build(r.args[1]), n, Q.new(2), E.var("pi"))
      if c then r.args[1] = keep(c + rest) end
    elseif r.op == "pow" then
      local ok, b = pcall(build, r.a)
      local q = ok and b:rational()
      if q and Q.cmp(q, 0) < 0 then
        local e = build(r.b)
        if has(e, n) then
          local s = integer(e, Q.new(2)) or fail("Potenz einer negativen Zahl mit dieser Hochzahl")
          if s.d ~= 1 then fail("Potenz einer negativen Zahl mit gebrochener Hochzahl") end
          local v = Q.cmp(q, -1) == 0 and new(1) or build { op = "pow", a = keep(-b), b = r.b }
          return keep(s.n % 2 == 0 and v or -v)
        end
      end
    elseif r.op == "mod" or r.op == "idiv" then
      local a, b = build(r.a), build(r.b):rational()
      if not b or Q.cmp(b, 0) <= 0 then fail("mod und // brauchen rechts eine positive Zahl") end
      local s = integer(a, b) or fail("mod und // nur mit Polynomen in " .. n)
      s = s - b * Q.floor(s / b)
      return keep(r.op == "mod" and new(s) or (a - s) / b)
    end
    return r
  end
  return build(go(tree))
end
local function options(o, x)
  local p, names = { x }, {}
  for _, v in ipairs(o and o.positive or {}) do p[#p + 1] = v end
  for k, v in pairs(o and o.names or {}) do names[k] = v end
  return setmetatable({ positive = p, names = names }, { __index = o })
end
local function protected(f)
  local ok, r = pcall(f)
  if ok then return r end
  if type(r) ~= "table" then error(r, 0) end
  return { kind = "open", why = r[1] }
end
local function prepare(s) return (s:gsub("\\[bp]mod%f[%A]", "%%"):gsub("%f[%a]mod%f[%A]", "%%")) end
H.prepare = prepare
function H.sequence(s, n, o)
  return protected(function()
    local tree, err = R.read(prepare(s), E.readoptions(o or {}))
    if not tree then fail("Term '" .. s .. "': " .. err) end
    local m, L = 1, nil
    while not L do
      L = {}
      for j = 0, m - 1 do
        local p = options(o, n)
        p.names[n] = E.var(n) * m + j
        local ok, t = E.run(p, function()
          local ok, t = pcall(rewrite, tree, n, p)
          if ok then return { t = t } end
          if type(t) == "table" and t.period then return t end
          error(t, 0)
        end)
        if not ok then fail(t) end
        if t.period then
          m, L = m * t.period, nil
          if m > 1000 then fail("mehr als 1000 Teilfolgen") end
          break
        end
        local double = false
        for _, u in ipairs(L) do double = double or u == t.t end
        if not double then L[#L + 1] = t.t end
      end
    end
    local w = { x = n, a = "inf", discrete = true, o = options(o, n) }
    for i, t in ipairs(L) do L[i] = cluster(t, w) end
    local r = union(L)
    r.period = m
    return r
  end)
end
function H.func(t, x, a, side, o)
  return protected(function()
    t, a = new(t), C.point(a)
    if not E.is(a) then return union { cluster(t, { x = x, a = a, o = o }) } end
    local L = {}
    for _, d in ipairs(side and { side } or { "-", "+" }) do
      local r = cluster(t, { x = x, a = a, side = d, o = o })
      if r.kind ~= "undefined" then L[#L + 1] = r end
    end
    return #L == 0 and { kind = "undefined" } or union(L)
  end)
end
function H.limit(r)
  if r.kind ~= "set" then return r end
  if r.unknown or r.unsorted or not same(r.sup, r.inf) then return { kind = "none" } end
  if type(r.sup) == "string" then return { kind = r.sup } end
  return { kind = "finite", t = r.sup.t, x = r.sup.x }
end

------------------------------------------------------------------------
-- Formeln
------------------------------------------------------------------------
local function say(o, de, en) return "\\text{" .. (o.lang == "en" and en or de) .. "}" end
local function reason(r, o)
  return r.kind == "undefined" and say(o, "ist nicht definiert", "is not defined") or say(o, "nicht bestimmt", "not determined")
end
function H.endtex(e, o)
  if e == "inf" then return "\\infty", true elseif e == "-inf" then return "-\\infty", true end
  if e.t then return C.shorttex(e.t, o), true end
  return G.tex(G.new(e.x), { digits = o and o.digits or 4, lang = o and o.lang }), false
end
function H.settex(r, o)
  o = o or {}
  if r.kind ~= "set" or r.unknown then return reason(r, o), true end
  local points, out, good = {}, {}, true
  local sep = o.lang == "en" and ",\\," or ";\\,"
  local function show(e) local s, ok = H.endtex(e, o) good = good and ok return s end
  local function flush() if #points > 0 then out[#out + 1] = "\\left\\{" .. table.concat(points, sep) .. "\\right\\}" points = {} end end
  for _, p in ipairs(r.parts) do
    if p.lo == "-inf" and p.hi == "inf" then return "\\mathbb{R}", true end
    if same(p.lo, p.hi) then points[#points + 1] = show(p.lo)
    else
      flush()
      out[#out + 1] = "\\left" .. (p.lo == "-inf" and "(" or "[") .. show(p.lo) .. sep .. show(p.hi) .. "\\right" .. (p.hi == "inf" and ")" or "]")
    end
  end
  flush()
  return #out == 0 and "\\emptyset" or table.concat(out, "\\cup "), good
end
-- Folge, wie sie getippt wurde
function H.inputtex(s, o)
  return C.inputtex(prepare(s), o)
end
function H.tex(kind, s, x, a, side, o)
  o = setmetatable({ main = x }, { __index = o or {} })
  local w, rank = H.inputtex(s, o)
  if not w then return nil, rank end
  local r = a == nil and H.sequence(s, x, o) or a ~= nil and H.func(s, x, a, side, o)
  if rank and rank < 2 then w = "\\left(" .. w .. "\\right)" end
  local p = a == nil and "inf" or C.point(a)
  local head = "\\lim" .. (kind == "lim" and "" or kind) .. "_{" .. E.tex(E.var(x), o) .. "\\to " .. C.pointtex(p, o) .. (side and "^{" .. side .. "}" or "") .. "}" .. w
  if r.kind ~= "set" then return head .. "\\;" .. reason(r, o), r end
  local e = r[kind]
  if kind == "lim" then
    e = H.limit(r)
    if e.kind == "none" then return head .. "\\;" .. say(o, "existiert nicht", "does not exist"), r end
    e = e.kind == "finite" and e or e.kind
  end
  if not e then return head .. "\\;" .. say(o, "hängt von Parametern ab", "depends on parameters"), r end
  local v, ok = H.endtex(e, o)
  return head .. (ok and "=" or "\\approx ") .. v, r
end
return H
