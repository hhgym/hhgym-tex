-- hhgym-base-laws.lua -- Aussagen Schritt fuer Schritt in eine Normalform umwandeln
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local W = require('hhgym-base-laws')          Ausdruecke (ast) aus hhgym-base-expr
--   schritte, fehler = W.normalform(ast, n, cnf, vollstaendig)
--        { {ast=, law=}, .. }: jeder Schritt ist gleichwertig zu ast (wird geprueft); law:
--        iff xor imp minus nand nor double demorgan constant complement idempotent
--        absorption distributive expand commutative
--        vollstaendig: bis jede Variable in jedem Term vorkommt (Reihenfolge wie L.canonical)
--   schritte, fehler = W.simplify(ast, n, cnf, P)   bis zur kuerzesten Form P (L.minimize);
--        weitere Gesetze: combine consensus redundant
--   law = W.law(a, b, n)      Gesetz, das a in einem Schritt in b umformt (oder umgekehrt),
--        auch contraposition; nil: keines gefunden. Prueft nicht, ob a und b gleichwertig sind
--   T = W.terms(a, cnf)       { {mask=, value=}, .. } einer Normalform; bei cnf zeigt ein Bit
--        in value eine verneinte Variable an
--   W.names.de[law], W.names.en[law]         Name des Gesetzes
local W = {}
local S = require("hhgym-base-expr")
local L = require("hhgym-base-logic")

W.names = {
  de = { iff = "Äquivalenz", xor = "Exklusives Oder", imp = "Implikation", minus = "Differenz", nand = "NAND", nor = "NOR",
    double = "Doppelte Negation", demorgan = "De Morgan", constant = "Null und Eins", complement = "Komplement",
    idempotent = "Idempotenz", absorption = "Absorption", distributive = "Distributivgesetz", expand = "Ergänzen",
    commutative = "Kommutativgesetz", associative = "Assoziativgesetz", combine = "Zusammenfassen", consensus = "Konsens",
    redundant = "Überflüssiger Term", contraposition = "Kontraposition" },
  en = { iff = "equivalence", xor = "exclusive or", imp = "implication", minus = "difference", nand = "NAND", nor = "NOR",
    double = "double negation", demorgan = "De Morgan", constant = "zero and one", complement = "complement",
    idempotent = "idempotence", absorption = "absorption", distributive = "distributivity", expand = "expansion",
    commutative = "commutativity", associative = "associativity", combine = "combining", consensus = "consensus",
    redundant = "redundant term", contraposition = "contraposition" },
}
local limit = 128            -- Terme beim Ausmultiplizieren und Ergaenzen

-- Rechenform: and, or mit beliebig vielen Teilen, nie ineinander geschachtelt
local function node(op, T)
  local R = {}
  for _, x in ipairs(T) do
    if x.op == op then for _, y in ipairs(x) do R[#R + 1] = y end else R[#R + 1] = x end
  end
  if #R == 1 then return R[1] end
  if #R == 0 then return { op = op == "and" and "all" or "empty" } end
  R.op = op
  return R
end
local function flat(a)
  if a.op == "set" then return { op = "set", i = a.i } end
  local T = {}
  for i, x in ipairs(a) do T[i] = flat(x) end
  if a.op == "and" or a.op == "or" then return node(a.op, T) end
  T.op = a.op
  return T
end
local function binary(a)
  if a.op == "set" or not a[1] then return a end
  if a.op ~= "and" and a.op ~= "or" then return { op = a.op, binary(a[1]), a[2] and binary(a[2]) } end
  local r = binary(a[1])
  for i = 2, #a do r = { op = a.op, r, binary(a[i]) } end
  return r
end
-- gleich bis auf die Reihenfolge?
local function key(a)
  if a.op == "set" then return tostring(a.i) end
  local T = {}
  for i, x in ipairs(a) do T[i] = key(x) end
  if a.op ~= "imp" and a.op ~= "rep" and a.op ~= "minus" then table.sort(T) end
  return a.op .. "(" .. table.concat(T, ",") .. ")"
end
local function neg(x) return { op = "not", x } end
local function dual(op) return op == "and" and "or" or "and" end

-- eine Regel auf jeden passenden Teil anwenden; ein geaenderter Teil bleibt in diesem
-- Schritt danach unberuehrt. inner: von innen nach aussen
local function apply(a, rule, inner)
  local hit = false
  local function go(x)
    if x.op == "set" or not x[1] then return x end
    if not inner then
      local r = rule(x)
      if r then hit = true return r end
    end
    local T, changed = {}, false
    for i, y in ipairs(x) do T[i] = go(y); changed = changed or T[i] ~= y end
    if not changed then
      local r = inner and rule(x)
      if r then hit = true end
      return r or x
    end
    if x.op == "and" or x.op == "or" then return node(x.op, T) end
    T.op = x.op
    return T
  end
  local r = go(a)
  return hit and r
end
-- Definitionen: alle Vorkommen auf einmal, auch ineinander geschachtelte
local function define(a, names, f)
  local hit = false
  local function go(x)
    if x.op == "set" or not x[1] then return x end
    local T = { op = x.op }
    for i, y in ipairs(x) do T[i] = go(y) end
    if names[x.op] then hit = true return f(T) end
    return (x.op == "and" or x.op == "or") and node(x.op, T) or T
  end
  local r = go(a)
  return hit and r
end

local function rules(cnf)
  local R = {}
  local function add(law, f) R[#R + 1] = { law = law, f = f } end
  -- x <-> y und x xor y = x <-> nicht y, passend zum Ziel
  local function equal(x, y, no)
    local p, q = no and neg(y) or y, no and y or neg(y)
    if cnf then return node("and", { node("or", { neg(x), p }), node("or", { x, q }) }) end
    return node("or", { node("and", { x, p }), node("and", { neg(x), q }) })
  end
  add("iff", function(a) return define(a, { iff = true, xnor = true }, function(x) return equal(x[1], x[2]) end) end)
  add("xor", function(a) return define(a, { xor = true }, function(x) return equal(x[1], x[2], true) end) end)
  add("imp", function(a)
    return define(a, { imp = true, rep = true }, function(x)
      if x.op == "imp" then return node("or", { neg(x[1]), x[2] }) end
      return node("or", { x[1], neg(x[2]) })
    end)
  end)
  add("minus", function(a) return define(a, { minus = true }, function(x) return node("and", { x[1], neg(x[2]) }) end) end)
  add("nand", function(a) return define(a, { nand = true }, function(x) return neg(node("and", { x[1], x[2] })) end) end)
  add("nor", function(a) return define(a, { nor = true }, function(x) return neg(node("or", { x[1], x[2] })) end) end)
  add("double", function(a)
    return apply(a, function(x) if x.op == "not" and x[1].op == "not" then return x[1][1] end end)
  end)
  add("constant", function(a)      -- 0 und 1 ganz auswerten
    local function rule(x)
      if x.op == "not" then
        if x[1].op == "all" then return { op = "empty" } elseif x[1].op == "empty" then return { op = "all" } end
        return nil
      end
      local kill, drop = "empty", "all"
      if x.op == "or" then kill, drop = drop, kill end
      local T = {}
      for _, y in ipairs(x) do
        if y.op == kill then return { op = kill } end
        if y.op ~= drop then T[#T + 1] = y end
      end
      if #T < #x then return node(x.op, T) end
    end
    local r = apply(a, rule, true)
    local b = r
    while b do r, b = b, apply(b, rule, true) end
    return r
  end)
  add("demorgan", function(a)
    return apply(a, function(x)
      if x.op ~= "not" or x[1].op ~= "and" and x[1].op ~= "or" then return nil end
      local T = {}
      for i, y in ipairs(x[1]) do T[i] = neg(y) end
      return node(dual(x[1].op), T)
    end)
  end)
  add("complement", function(a)
    return apply(a, function(x)
      if x.op == "not" then return nil end
      local seen, gone, T, new = {}, {}, {}, { op = x.op == "and" and "empty" or "all" }
      for i, y in ipairs(x) do
        local k = y.op == "not" and key(y[1]) or "not(" .. key(y) .. ")"
        if seen[k] and not gone[seen[k]] then gone[seen[k]], gone[i] = new, true
        else seen[key(y)] = i end
      end
      if not next(gone) then return nil end
      for i, y in ipairs(x) do
        if not gone[i] then T[#T + 1] = y elseif gone[i] ~= true then T[#T + 1] = new end
      end
      return node(x.op, T)
    end, true)
  end)
  add("idempotent", function(a)
    return apply(a, function(x)
      if x.op == "not" then return nil end
      local seen, T = {}, {}
      for _, y in ipairs(x) do
        local k = key(y)
        if not seen[k] then seen[k] = true; T[#T + 1] = y end
      end
      if #T < #x then return node(x.op, T) end
    end, true)
  end)
  add("absorption", function(a)
    return apply(a, function(x)
      if x.op == "not" then return nil end
      local F = {}
      for i, y in ipairs(x) do
        F[i] = { n = 0, set = {} }
        for _, z in ipairs(y.op == dual(x.op) and y or { y }) do F[i].set[key(z)] = true; F[i].n = F[i].n + 1 end
      end
      local T = {}
      for i, y in ipairs(x) do
        local out
        for j in ipairs(x) do
          if F[j].n < F[i].n then
            local sub = true
            for k in pairs(F[j].set) do if not F[i].set[k] then sub = false end end
            out = out or sub
          end
        end
        if not out then T[#T + 1] = y end
      end
      if #T < #x then return node(x.op, T) end
    end, true)
  end)
  local top = cnf and "and" or "or"
  add("distributive", function(a)
    return apply(a, function(x)
      if x.op ~= dual(top) then return nil end
      local T, more = { {} }, false
      for _, y in ipairs(x) do
        local U = {}
        more = more or y.op == top
        for _, t in ipairs(T) do
          for _, z in ipairs(y.op == top and y or { y }) do
            local u = { table.unpack(t) }
            u[#u + 1] = z
            U[#U + 1] = u
          end
        end
        if #U > limit then error("lang", 0) end
        T = U
      end
      if not more then return nil end
      for i, t in ipairs(T) do T[i] = node(x.op, t) end
      return node(top, T)
    end, true)
  end)
  return R
end

local function terms(a, cnf)
  local top = cnf and "and" or "or"
  local T = {}
  if a.op == (cnf and "all" or "empty") then return T end
  local unit = a.op == (cnf and "empty" or "all")
  for _, t in ipairs(a.op == top and a or { a }) do
    local mask, value = 0, 0
    if not unit then
      for _, l in ipairs(t.op == dual(top) and t or { t }) do
        local b = 1 << ((l.op == "not" and l[1].i or l.i) - 1)
        mask = mask | b
        if (l.op ~= "not") ~= cnf then value = value | b end
      end
    end
    T[#T + 1] = { mask = mask, value = value }
  end
  return T
end
W.terms, W.flat = terms, flat

-- jede Variable in jeden Term: Stufen expand, idempotent, commutative
local function complete(a, n, cnf, push)
  local full = (1 << n) - 1
  local P, open = {}, false
  local T = terms(a, cnf)
  if #T == 0 then return end
  for _, p in ipairs(T) do
    local mask, value = p.mask, p.value
    if mask ~= full then open = true end
    for i = full, 0, -1 do
      local c = L.code(i, n)
      if c & mask == value then P[#P + 1] = { mask = full, value = c } end
    end
    if #P > limit then error("lang", 0) end
  end
  local build = cnf and L.cnf or L.dnf
  if open then push(flat(build(P, n)), "expand") end
  local seen, Q, t = {}, {}, {}
  for c = 0, full do t[c] = false end
  for _, p in ipairs(P) do
    if not seen[p.value] then seen[p.value] = true; Q[#Q + 1] = p; t[p.value] = true end
  end
  if #Q < #P then push(flat(build(Q, n)), "idempotent") end
  push(flat(build(L.canonical(t, n), n)), "commutative")
end

local function plain(a)       -- mit Reihenfolge
  if a.op == "set" then return tostring(a.i) end
  local T = {}
  for i, x in ipairs(a) do T[i] = plain(x) end
  return a.op .. "(" .. table.concat(T, ",") .. ")"
end

local function bits(x) local k = 0 while x > 0 do k = k + (x & 1); x = x >> 1 end return k end
-- von einer Normalform zur kuerzesten Form P
local function shorten(a, n, cnf, P, push)
  local build = cnf and L.cnf or L.dnf
  local function id(p) return p.mask << n | p.value end
  local target = {}
  for _, p in ipairs(P) do target[id(p)] = true end
  local T = terms(a, cnf)
  local function step(law) push(flat(build(T, n)), law) end
  local function inside(p, q) return q.mask & p.mask == q.mask and p.value & q.mask == q.value end   -- p in q
  local function tidy()
    for pass = 1, 2 do
      local R = {}
      for i, p in ipairs(T) do
        local out
        for j, q in ipairs(T) do
          if pass == 1 then out = out or j < i and id(p) == id(q)
          else out = out or i ~= j and id(p) ~= id(q) and inside(p, q) end
        end
        if not out then R[#R + 1] = p end
      end
      if #R < #T then T = R; step(pass == 1 and "idempotent" or "absorption") end
    end
  end
  for _ = 1, 100 do
    local have, all = {}, true
    for _, p in ipairs(T) do have[id(p)] = true end
    for k in pairs(target) do all = all and have[k] end
    if all then
      local R = {}
      for _, p in ipairs(T) do if target[id(p)] then R[#R + 1] = p end end
      if #R < #T then T = R; step("redundant") end
      T = P; step("commutative")
      return
    end
    local done
    for i, p in ipairs(T) do
      for j = i + 1, #T do
        local q = T[j]
        local d = p.value ~ q.value
        if p.mask == q.mask and bits(d) == 1 then
          T[i] = { mask = p.mask & ~d, value = p.value & ~d }
          table.remove(T, j)
          done = true
          step("combine")
          break
        end
      end
      if done then break end
    end
    if not done then
      local best, score
      for i, p in ipairs(T) do
        for j = i + 1, #T do
          local q = T[j]
          local d = (p.value ~ q.value) & p.mask & q.mask
          if bits(d) == 1 then
            local c = { mask = (p.mask | q.mask) & ~d, value = (p.value | q.value) & ~d }
            local new, eat = true, 0
            for _, r in ipairs(T) do
              if inside(c, r) then new = false elseif inside(r, c) then eat = eat + 1 end
            end
            local s = (target[id(c)] and 100 or 0) + 10 * eat - bits(c.mask)
            if new and (not best or s > score) then best, score = c, s end
          end
        end
      end
      if not best then error("kein Weg zur kuerzesten Form gefunden", 0) end
      T[#T + 1] = best
      step("consensus")
    end
    tidy()
  end
  error("zu viele Schritte", 0)
end

local function run(ast, n, cnf, finish)
  cnf = cnf or false
  local want = S.codes(ast, n)
  local out, now = {}, flat(ast)
  local last = plain(now)
  local function push(a, law)
    local k = plain(a)
    if k == last then return end
    local b = binary(a)
    for c = 0, (1 << n) - 1 do
      if S.holds(b, c) ~= want[c] then error("Schritt " .. law .. " ist falsch", 0) end
    end
    out[#out + 1] = { ast = b, law = law }
    now, last = a, k
  end
  local ok, err = pcall(function()
    local R = rules(cnf)
    local again = true
    while again do
      again = false
      for _, r in ipairs(R) do
        local a = r.f(now)
        if a then push(a, r.law); again = true break end
      end
      if #out > 200 then error("zu viele Schritte", 0) end
    end
    if finish then finish(now, push) end
  end)
  if not ok then return nil, err == "lang" and "die Umwandlung wird zu lang (mehr als " .. limit .. " Terme)" or err end
  return out
end
function W.normalform(ast, n, cnf, full)
  return run(ast, n, cnf, full and function(a, push) complete(a, n, cnf or false, push) end)
end
function W.simplify(ast, n, cnf, P)
  return run(ast, n, cnf, function(a, push) shorten(a, n, cnf or false, P, push) end)
end

-- alle Ausdruecke, die aus a entstehen, wenn f auf einen Teilbaum wirkt
local function everywhere(a, f, use)
  local function go(x, put)
    local r = f(x)
    if r and use(put(r)) then return true end
    if x.op == "set" then return end
    if #x > 2 and (x.op == "and" or x.op == "or") then   -- nur zwei Teile einer Kette
      for i = 1, #x do
        for j = i + 1, #x do
          local z = f({ op = x.op, x[i], x[j] })
          if z then
            local T = { z }
            for k, y in ipairs(x) do if k ~= i and k ~= j then T[#T + 1] = y end end
            if use(put(node(x.op, T))) then return true end
          end
        end
      end
    end
    for i, y in ipairs(x) do
      if go(y, function(z)
        local T = { op = x.op, table.unpack(x) }
        T[i] = z
        return put(T)
      end) then return true end
    end
  end
  return go(a, function(z) return z end)
end
function W.law(a, b)
  a, b = flat(a), flat(b)
  local ka, kb = key(a), key(b)
  if ka == kb then return plain(a) == plain(b) and "associative" or "commutative" end
  local double
  for _, r in ipairs(rules(false)) do if r.law == "double" then double = r.f end end
  local function undone(x) x = flat(x); local y = double(x) while y do x = flat(y); y = double(x) end return key(x) end
  local ua, ub = undone(a), undone(b)
  if ua == ub then return "double" end
  local function contra(x)
    if x.op ~= "imp" then return nil end
    return { op = "imp", neg(x[2]), neg(x[1]) }
  end
  local function shared(x)      -- (A und B) oder (A und nicht B) = A
    if x.op ~= "and" and x.op ~= "or" then return nil end
    for i = 1, #x do
      for j = i + 1, #x do
        local function parts(y) return y.op == dual(x.op) and y or { y } end
        local p, q = parts(x[i]), parts(x[j])
        if #p == #q then
          local inq, rest, odd = {}, {}, nil
          for _, z in ipairs(q) do inq[key(z)] = true end
          for _, z in ipairs(p) do if inq[key(z)] then rest[#rest + 1] = z else odd = odd == nil and z or false end end
          if odd and #rest == #p - 1 and #rest > 0 and (inq[key(neg(odd))] or odd.op == "not" and inq[key(odd[1])]) then
            local T = { node(dual(x.op), rest) }
            for k, z in ipairs(x) do if k ~= i and k ~= j then T[#T + 1] = z end end
            return node(x.op, T)
          end
        end
      end
    end
  end
  local function both(x)        -- beide Richtungen
    if x.op ~= "iff" and x.op ~= "xnor" then return nil end
    return node("and", { { op = "imp", x[1], x[2] }, { op = "imp", x[2], x[1] } })
  end
  local function differ(x) return x.op == "xor" and neg({ op = "iff", x[1], x[2] }) or nil end
  local function turn(x) return x.op == "rep" and { op = "imp", x[2], x[1] } or nil end
  local list = { { law = "contraposition", f = contra }, { law = "combine", f = shared }, { law = "iff", f = both },
    { law = "xor", f = differ }, { law = "imp", f = turn } }
  for _, cnf in ipairs({ false, true }) do
    for _, r in ipairs(rules(cnf)) do if r.law ~= "double" then list[#list + 1] = r end end
  end
  for loose = 0, 1 do           -- 1: doppelte Negationen gleich mit aufgeloest
    for _, r in ipairs(list) do
      local function f(x) local ok, y = pcall(r.f, x) return ok and y end
      local function hits(goal) return function(x) return (loose == 0 and key(flat(x)) or undone(x)) == goal end end
      if everywhere(a, f, hits(loose == 0 and kb or ub)) or everywhere(b, f, hits(loose == 0 and ka or ua)) then return r.law end
    end
  end
end

return W
