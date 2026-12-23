-- hhgym-laws.lua -- Aussagen Schritt fuer Schritt in eine Normalform umwandeln
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local W = require('hhgym-laws')          Ausdruecke (ast) aus hhgym-expr
--   schritte, fehler = W.normalform(ast, n, cnf, vollstaendig)
--        { {ast=, law=}, .. }: jeder Schritt ist gleichwertig zu ast (wird geprueft); law:
--        iff xor imp minus nand nor double demorgan constant complement idempotent
--        absorption distributive expand commutative
--        vollstaendig: bis jede Variable in jedem Term vorkommt (Reihenfolge wie L.canonical)
--   W.names.de[law], W.names.en[law]         Name des Gesetzes
local W = {}
local S = require("hhgym-expr")
local L = require("hhgym-logic")

W.names = {
  de = { iff = "Äquivalenz", xor = "Exklusives Oder", imp = "Implikation", minus = "Differenz", nand = "NAND", nor = "NOR",
    double = "Doppelte Negation", demorgan = "De Morgan", constant = "Null und Eins", complement = "Komplement",
    idempotent = "Idempotenz", absorption = "Absorption", distributive = "Distributivgesetz", expand = "Ergänzen",
    commutative = "Kommutativgesetz" },
  en = { iff = "equivalence", xor = "exclusive or", imp = "implication", minus = "difference", nand = "NAND", nor = "NOR",
    double = "double negation", demorgan = "De Morgan", constant = "zero and one", complement = "complement",
    idempotent = "idempotence", absorption = "absorption", distributive = "distributivity", expand = "expansion",
    commutative = "commutativity" },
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

-- jede Variable in jeden Term: Stufen expand, idempotent, commutative
local function complete(a, n, cnf, push)
  local top = cnf and "and" or "or"
  local full = (1 << n) - 1
  if a.op == (cnf and "all" or "empty") then return end
  local P, open = {}, false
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

function W.normalform(ast, n, cnf, full)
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
    if full then complete(now, n, cnf, push) end
  end)
  if not ok then return nil, err == "lang" and "die Umwandlung wird zu lang (mehr als " .. limit .. " Terme)" or err end
  return out
end

return W
