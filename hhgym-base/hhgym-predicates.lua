-- hhgym-predicates.lua -- Aussagen mit Quantoren lesen, verneinen, auswerten
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local Q = require('hhgym-predicates')
--   ast, fehler = Q.parse("\\forall s \\exists k, k \\neq s: H(s,k)")
--        Quantor: { op = "forall"|"exists", v = Name, set = Text|nil, cond = ast|nil, Aussage }
--        { op = "atom", name =, args = {Name..} }, { op = "cmp", rel = "\\neq", Text, Text };
--        Verknuepfungen wie in hhgym-expr. Ohne Doppelpunkt reicht ein Quantor nur bis zur
--        naechsten Verknuepfung, mit Doppelpunkt so weit wie moeglich
--   Q.tex(ast)                       LaTeX
--   schritte = Q.negation(ast)       { {ast=, law=}, .. }; law: forall exists demorgan imp iff ..
--   wert, fehler = Q.holds(ast, domain, rel)   rel[name](i, j, ..) -> true/false
--   Q.atoms(ast) -> { {ast..}, .. }  alle Praedikate
--   loesungen, k, sicher = Q.minimal(ast, name, domain, anzahl, zufall)
--        Belegungen { [Q.key(n, {i,j,..})] = true } des Praedikats name mit moeglichst wenigen
--        Tupeln, n = #Q.universe(domain), zweistellig also (i-1)*n+j; nil: nicht erfuellbar
--   domain: Liste von Namen. domain.of[Variable oder Menge] = Liste gibt einer Variablen einen
--        eigenen Bereich. Indizes zaehlen in U, index = Q.universe(domain): erst domain, dann der Rest
local Q = {}
local S = require("hhgym-expr")
local K = require("hhgym-base")
local trim = K.trim

------------------------------------------------------------------------
-- 1. Lesen
------------------------------------------------------------------------
local quant = { { "\\forall", "forall" }, { "∀", "forall" }, { "forall", "forall" }, { "\\exists", "exists" }, { "∃", "exists" },
  { "exists", "exists" }, { "\\nexists", "nexists" }, { "∄", "nexists" } }
local comparisons = { { "\\neq", "\\neq" }, { "\\ne", "\\neq" }, { "\\not=", "\\neq" }, { "≠", "\\neq" }, { "!=", "\\neq" },
  { "\\leq", "\\leq" }, { "\\le", "\\leq" }, { "<=", "\\leq" }, { "≤", "\\leq" }, { "\\geq", "\\geq" }, { "\\ge", "\\geq" }, { ">=", "\\geq" }, { "≥", "\\geq" },
  { "\\notin", "\\notin" }, { "\\in", "\\in" }, { "∈", "\\in" }, { "\\mid", "\\mid" }, { "\\nmid", "\\nmid" }, { "=", "=" }, { "<", "<" }, { ">", ">" } }
local flipped = { ["="] = "\\neq", ["<"] = "\\geq", [">"] = "\\leq", ["\\in"] = "\\notin", ["\\mid"] = "\\nmid" }
do local back = {} for k, v in pairs(flipped) do back[v] = k end for k, v in pairs(back) do flipped[k] = v end end
-- in Termen sind diese Zeichen Rechenzeichen oder Vergleiche
local arithmetic = { ["-"] = true, ["+"] = true, ["*"] = true, ["\\cdot"] = true, ["·"] = true, ["="] = true, ["=="] = true, ["<="] = true, ["|"] = true, ["'"] = true }
local binary = { ["and"] = 1, nand = 1, ["or"] = 2, xor = 2, nor = 2, xnor = 2, imp = 3, rep = 3, iff = 4 }

local function find(list, s, i) for _, p in ipairs(list) do if S.at(s, i, p[1]) then return p[2], i + #p[1] end end end
local function connective(s, i)
  for _, o in ipairs(S.opnames) do
    if not arithmetic[o] and binary[S.ops[o]] and S.at(s, i, o) then return S.ops[o], i + #o end
  end
end
local function name(s, i)
  local w = s:match("^%a_{%w+}", i) or s:match("^%a_%w", i) or s:match("^%a%w*'*", i) or s:match("^\\%a+", i)
  if w then return w, i + #w end
end
Q.name = name

function Q.parse(s)
  s = s:gsub("\\nobreakspace%s*{}", " "):gsub("[~$]", " ")
  for _, m in ipairs({ "left", "right", "bigl", "bigr", "big", "quad" }) do s = s:gsub("\\" .. m .. "%f[%A]", " ") end
  s = s:gsub("\\math%a+%s*(%b{})", function(t) if S.ops[t:sub(2, -2)] then return " " .. t:sub(2, -2) .. " " end end)
  s = s:gsub("\\colon%f[%A]", ":"):gsub("\\[,;:! ]", " ")
  local p = 1
  local expr, atom
  local function skip() p = s:find("%S", p) or #s + 1 end
  local function fail(t) error(t, 0) end
  -- Text bis zur naechsten Verknuepfung, zum Komma, Doppelpunkt oder zur schliessenden Klammer
  local function raw()
    local from, depth = p, 0
    while p <= #s do
      local c = s:sub(p, p)
      if c:match("[({%[]") then depth = depth + 1
      elseif c:match("[)}%]]") then if depth == 0 then break end depth = depth - 1
      elseif depth == 0 and (c == ":" or c == "," or connective(s, p) or find(quant, s, p)) then break end
      p = p + (c == "\\" and #s:match("^\\%a*", p) or 1)
      if c == "\\" and s:sub(p - 1, p - 1) == "\\" then p = p + 1 end
    end
    return trim(s:sub(from, p - 1))
  end
  local function compare()
    local from = p
    local t = raw()
    local i, depth = 1, 0
    while i <= #t do
      local c = t:sub(i, i)
      if c:match("[({%[]") then depth = depth + 1 elseif c:match("[)}%]]") then depth = depth - 1 end
      if depth == 0 then
        local rel, j = find(comparisons, t, i)
        if rel then
          local a, b = trim(t:sub(1, i - 1)), trim(t:sub(j))
          if a == "" or b == "" then fail("Vergleich unvollstaendig: '" .. t .. "'") end
          return { op = "cmp", rel = rel, a, b }
        end
      end
      i = i + (c == "\\" and math.max(1, #t:match("^\\%a*", i)) or 1)
    end
    p = from
  end
  local function quantifier(kind)
    skip()
    local v
    v, p = name(s, p)
    if not v then p = #s + 1; fail("Variable nach dem Quantor fehlt") end
    local a = { op = kind == "nexists" and "exists" or kind, v = v }
    skip()
    local rel, j = find(comparisons, s, p)
    if rel == "\\in" then p = j; a.set = raw()
    elseif rel then p = j; a.cond = { op = "cmp", rel = rel, v, raw() } end
    skip()
    if s:sub(p, p) == "," then
      p = p + 1
      skip()
      if not find(quant, s, p) then
        if a.cond then fail("zwei Bedingungen an " .. v) end
        a.cond = expr()
        skip()
        if s:sub(p, p) ~= ":" then fail("Doppelpunkt nach der Bedingung fehlt") end
      end
    end
    local q, k = find(quant, s, p)
    if s:sub(p, p) == ":" then p = p + 1; a[1] = expr()
    elseif q then p = k; a[1] = quantifier(q)
    else a[1] = atom() end
    return kind == "nexists" and { op = "not", a } or a
  end
  function atom()
    skip()
    if p > #s then fail("Aussage endet zu frueh") end
    local q, j = find(quant, s, p)
    if q then p = j; return quantifier(q) end
    for _, o in ipairs(S.opnames) do
      local k = S.ops[o]
      if (k == "not" or o == "\\top" or o == "\\bot") and S.at(s, p, o) and s:sub(p, p + 1) ~= "!=" then
        p = p + #o
        if k == "not" then return { op = "not", atom() } end
        return { op = k }
      end
    end
    local w, i = name(s, p)
    if w and s:sub(i, i) == "(" then
      local from, l = p, s:match("^%b()", i)
      if not l then fail("Klammer nicht geschlossen") end
      p = i + #l
      skip()
      if not find(comparisons, s, p) and not s:match("^[%+%-%*%^/_]", p) then
        local T = {}
        for _, x in ipairs(K.splittop(l:sub(2, -2))) do T[#T + 1] = trim(x) end
        return { op = "atom", name = w, args = T }
      end
      p = from
    end
    if s:sub(p, p) == "(" then
      local from = p
      p = p + 1
      local ok, a = pcall(expr)
      if ok then
        skip()
        if s:sub(p, p) == ")" then
          p = p + 1
          skip()
          if p > #s or s:match("^[):,]", p) or connective(s, p) then return a end
          a = "Verknuepfung fehlt"
        else a = "Klammer nicht geschlossen" end
      end
      p = from
      local c = compare()
      if c then return c end
      fail(a)
    end
    local c = compare()
    if c then return c end
    if w then p = i; return { op = "atom", name = w, args = {} } end
    fail("'" .. s:sub(p, p + 9) .. "' unbekannt")
  end
  -- Bindung: und, oder, Folgerung (rechts zuerst), Aequivalenz
  local function level(k)
    if k == 0 then return atom() end
    local a = level(k - 1)
    while true do
      skip()
      local o, j = connective(s, p)
      if not o or binary[o] ~= k then return a end
      p = j
      if o == "imp" then return { op = o, a, level(k) } end
      a = { op = o, a, level(k - 1) }
    end
  end
  function expr() return level(4) end
  local ok, r = pcall(expr)
  if not ok then return nil, tostring(r) end
  skip()
  if p <= #s then return nil, s:sub(p, p) == ")" and "Klammer zu viel" or "'" .. s:sub(p, p + 9) .. "' passt hier nicht" end
  return r
end

------------------------------------------------------------------------
-- 2. Setzen und verneinen
------------------------------------------------------------------------
local function isquant(a) return a.op == "forall" or a.op == "exists" end
local function compound(a) return a[2] ~= nil and a.op ~= "cmp" end
local signs = S.symbols.logic
function Q.tex(a)
  local o = a.op
  if isquant(a) then
    local t = "\\" .. o .. " " .. a.v .. (a.set and " \\in " .. a.set or "")
    if a.cond then
      local c = a.cond
      if c.op == "cmp" and c[1] == a.v then t = t .. " " .. c.rel .. " " .. c[2] else t = t .. ",\\," .. Q.tex(c) end
    end
    if isquant(a[1]) and (not a.cond or a.cond.op == "cmp") then return t .. "\\," .. Q.tex(a[1]) end
    return t .. "\\colon " .. Q.tex(a[1])
  elseif o == "atom" then return a.name .. (#a.args > 0 and "(" .. table.concat(a.args, ",") .. ")" or "")
  elseif o == "cmp" then return a[1] .. " " .. a.rel .. " " .. a[2]
  elseif o == "all" then return "\\top" elseif o == "empty" then return "\\bot"
  elseif o == "not" then
    local x = a[1]
    if compound(x) or x.op == "cmp" then return "\\neg (" .. Q.tex(x) .. ")" end
    return "\\neg " .. Q.tex(x)
  end
  local function side(x)
    local y = x
    while y.op == "not" do y = y[1] end          -- ein Quantor reicht bis zum Ende
    if isquant(y) or compound(x) and (x.op ~= o or o == "imp" or o == "rep" or o == "nand" or o == "nor") then return "(" .. Q.tex(x) .. ")" end
    return Q.tex(x)
  end
  return side(a[1]) .. signs[o] .. side(a[2])
end
local function neg(x) return { op = "not", x } end
local function copy(a, T) local r = {} for k, v in pairs(a) do r[k] = v end for k, v in pairs(T) do r[k] = v end return r end
-- eine Verneinung einen Schritt nach innen; nil: nicht moeglich
local function inward(x)
  local o = x.op
  if o == "forall" then return copy(x, { op = "exists", neg(x[1]) }), "forall"
  elseif o == "exists" then return copy(x, { op = "forall", neg(x[1]) }), "exists"
  elseif o == "not" then return x[1], "double"
  elseif o == "and" then return { op = "or", neg(x[1]), neg(x[2]) }, "demorgan"
  elseif o == "or" then return { op = "and", neg(x[1]), neg(x[2]) }, "demorgan"
  elseif o == "imp" then return { op = "and", x[1], neg(x[2]) }, "imp"
  elseif o == "rep" then return { op = "and", neg(x[1]), x[2] }, "imp"
  elseif o == "iff" or o == "xnor" then return { op = "xor", x[1], x[2] }, "iff"
  elseif o == "xor" then return { op = "iff", x[1], x[2] }, "xor"
  elseif o == "nand" then return { op = "and", x[1], x[2] }, "nand"
  elseif o == "nor" then return { op = "or", x[1], x[2] }, "nor"
  elseif o == "all" then return { op = "empty" }, "constant"
  elseif o == "empty" then return { op = "all" }, "constant"
  elseif o == "cmp" and flipped[x.rel] then return { op = "cmp", rel = flipped[x.rel], x[1], x[2] }, "cmp" end
end
local function push(a)
  if a.op == "not" then
    local r, law = inward(a[1])
    if r then return r, law end
    return nil
  end
  if a.op == "cmp" or a.op == "atom" then return nil end
  for i = 1, 2 do
    if a[i] then
      local r, law = push(a[i])
      if r then return copy(a, { [i] = r }), law end
    end
  end
end
function Q.negation(a)
  local T, now = {}, neg(a)
  for _ = 1, 200 do
    local r, law = push(now)
    if not r then break end
    now = r
    T[#T + 1] = { ast = r, law = law }
  end
  return T
end

------------------------------------------------------------------------
-- 3. Auswerten ueber einem endlichen Bereich
------------------------------------------------------------------------
function Q.atoms(a, T)
  T = T or {}
  if a.op == "atom" then T[#T + 1] = a
  elseif a.op ~= "cmp" then
    if a.cond then Q.atoms(a.cond, T) end
    for i = 1, 2 do if a[i] then Q.atoms(a[i], T) end end
  end
  return T
end
function Q.universe(domain)
  local U, index = {}, {}
  local function add(L) for _, x in ipairs(L) do if not index[x] then U[#U + 1] = x; index[x] = #U end end end
  add(domain)
  if domain.of then
    local K = {}
    for k in pairs(domain.of) do K[#K + 1] = k end
    table.sort(K)
    for _, k in ipairs(K) do add(domain.of[k]) end
  end
  return U, index
end
-- Bereich der Variablen eines Quantors; nil: unbekannte Grundmenge
function Q.range(domain, a)
  local of = domain.of or {}
  return of[a.v] or a.set and of[a.set] or not a.set and domain or nil
end
function Q.key(n, T)
  local k = 0
  for _, i in ipairs(T) do k = k * n + i - 1 end
  return k + 1
end
-- Grundaussage: true | false | { op = "and"|"or", .. } | { op = "lit", key =, neg = }
local function ground(a, domain, rel)
  local _, index = Q.universe(domain)
  local function value(x, env)
    local i = env[x] or index[x]
    if not i then error("'" .. x .. "' ist weder gebunden noch ein Element des Bereichs", 0) end
    return i
  end
  local function join(op, T)
    local stop = op == "or"
    local R = { op = op }
    for _, x in ipairs(T) do
      if x == stop then return stop end
      if type(x) == "table" then
        if x.op == op then for _, y in ipairs(x) do R[#R + 1] = y end else R[#R + 1] = x end
      end
    end
    if #R == 0 then return not stop end
    return #R == 1 and R[1] or R
  end
  local go
  local function pair(op, x, y) return join(op, { x, y }) end
  function go(x, env, yes)
    local o = x.op
    if o == "forall" or o == "exists" then
      local range = Q.range(domain, x)
      if not range then error("Grundmenge '" .. x.set .. "' laesst sich nicht auswerten; domains={" .. x.v .. "={..}} angeben", 0) end
      local all = (o == "forall") == yes
      local T = {}
      for i, y in ipairs(range) do
        local e = setmetatable({ [x.v] = index[y] }, { __index = env })
        local b = go(x[1], e, yes)
        if x.cond then b = pair(all and "or" or "and", go(x.cond, e, not all), b) end
        T[i] = b
      end
      return join(all and "and" or "or", T)
    elseif o == "atom" then
      local T = {}
      for i, y in ipairs(x.args) do T[i] = value(y, env) end
      return rel(x, T, not yes)
    elseif o == "cmp" then
      if x.rel ~= "=" and x.rel ~= "\\neq" then error("Vergleich '" .. Q.tex(x) .. "' laesst sich nicht auswerten", 0) end
      return ((value(x[1], env) == value(x[2], env)) == (x.rel == "=")) == yes
    elseif o == "all" then return yes elseif o == "empty" then return not yes
    elseif o == "not" then return go(x[1], env, not yes)
    elseif o == "and" or o == "nand" then
      local p = (o == "and") == yes
      return pair(p and "and" or "or", go(x[1], env, p), go(x[2], env, p))
    elseif o == "or" or o == "nor" then
      local p = (o == "or") == yes
      return pair(p and "or" or "and", go(x[1], env, p), go(x[2], env, p))
    elseif o == "imp" or o == "rep" then
      local u, v = x[1], x[2]
      if o == "rep" then u, v = v, u end
      return pair(yes and "or" or "and", go(u, env, not yes), go(v, env, yes))
    end
    local same = (o == "iff" or o == "xnor") == yes
    return pair("or", pair("and", go(x[1], env, true), go(x[2], env, same)), pair("and", go(x[1], env, false), go(x[2], env, not same)))
  end
  return go(a, {}, true)
end
function Q.holds(a, domain, rel)
  local ok, r = pcall(ground, a, domain, function(x, T, no)
    local f = rel[x.name]
    if not f then error("Praedikat " .. x.name .. " ist nicht festgelegt", 0) end
    return (f(table.unpack(T)) and true or false) ~= no
  end)
  if ok then return r end
  return nil, r
end
-- kleiner Zufallsgenerator, ueberall gleich
local function random(seed)
  local x = (seed * 48271 + 11) % 2147483647
  return function(n) x = x * 48271 % 2147483647; return x % n + 1 end
end
Q.random = random

-- so viele Felder braucht x mindestens; zweites Ergebnis: Felder, die in x vorkommen
local function bound(x)
  if x.op == "lit" then return x.neg and 0 or 1, { [x.key] = true } end
  local keys, T = {}, {}
  for i, y in ipairs(x) do
    local k, s = bound(y)
    T[i] = { k = k, s = s, i = i }
    for c in pairs(s) do keys[c] = true end
  end
  if x.op == "or" then
    local k = math.huge
    for _, t in ipairs(T) do k = math.min(k, t.k) end
    return k, keys
  end
  -- Teile ohne gemeinsame Felder zaehlen zusammen
  table.sort(T, function(p, q) if p.k ~= q.k then return p.k > q.k end return p.i < q.i end)
  local used, sum = {}, 0
  for _, t in ipairs(T) do
    if t.k == 0 then break end
    local free = true
    for c in pairs(t.s) do if used[c] then free = false break end end
    if free then sum = sum + t.k; for c in pairs(t.s) do used[c] = true end end
  end
  return sum, keys
end

function Q.minimal(a, pred, domain, count, seed)
  local n, arity, most = #(Q.universe(domain)), nil, 0
  local seenkeys = {}
  local ok, g = pcall(ground, a, domain, function(x, T, no)
    arity = arity or #T
    if x.name ~= pred or #T ~= arity then error("nur ein Praedikat " .. pred .. " mit fester Stellenzahl ist moeglich", 0) end
    local key = Q.key(n, T)
    if not seenkeys[key] then seenkeys[key] = true; most = most + 1 end
    return { op = "lit", key = key, neg = no }
  end)
  if not ok then return nil, g end
  if g == false then return nil end
  if g == true then return { {} }, 0, true end
  local rnd = random(seed or 1)
  local state, used, steps, limit
  local found, seen
  -- true: erfuellt, false: unmoeglich, nil: offen
  local function test(x)
    if x.op == "lit" then
      local v = state[x.key]
      if v ~= nil then return v ~= x.neg end
      if not x.neg and used >= limit then return false end
      return nil
    end
    local stop, open = x.op == "or", false
    for _, y in ipairs(x) do
      local r = test(y)
      if r == stop then return stop end
      if r == nil then open = true end
    end
    if open then return nil end
    return not stop
  end
  local function solve(T)
    steps = steps + 1
    if steps > 60000 then error("lang", 0) end
    -- Bedingung mit den wenigsten Moeglichkeiten zuerst
    local best, choices, at
    local open = {}
    for _, x in ipairs(T) do
      local r = test(x)
      if r == false then return end
      if r == nil then
        open[#open + 1] = x
        local C = {}
        if x.op == "or" then for _, y in ipairs(x) do if test(y) ~= false then C[#C + 1] = y end end else C[1] = x end
        if not best or #C < #choices then best, choices, at = x, C, #open end
      end
    end
    if not best then
      local M, k = {}, {}
      for i, v in pairs(state) do if v then M[i] = true; k[#k + 1] = i end end
      table.sort(k)
      local id = table.concat(k, ",")
      if not seen[id] then seen[id] = true; found[#found + 1] = M end
      return #found >= count
    end
    table.remove(open, at)
    for i = #choices, 2, -1 do local j = rnd(i); choices[i], choices[j] = choices[j], choices[i] end
    for _, y in ipairs(choices) do
      if y.op == "lit" then
        state[y.key] = not y.neg
        if not y.neg then used = used + 1 end
        local done = solve(open)
        state[y.key] = nil
        if not y.neg then used = used - 1 end
        if done then return true end
      else
        local U = { table.unpack(open) }
        if y.op == "and" then for _, z in ipairs(y) do U[#U + 1] = z end else U[#U + 1] = y end
        if solve(U) then return true end
      end
    end
  end
  local start = g.op == "and" and g or { g }
  local function run(k, want)
    state, used, steps, limit, found, seen, count = {}, 0, 0, k, {}, {}, want
    local fine, e = pcall(solve, start)
    if not fine and e ~= "lang" then error(e, 0) end
    return fine
  end
  local want = count or 1
  local fine = run(most, 1)
  if #found == 0 then return nil, not fine and "Suche abgebrochen" or nil end
  local first = found
  for k = (bound(g)), most do
    fine = run(k, want)
    if #found > 0 then return found, k, true end
    if not fine then break end
  end
  local k = 0
  for _ in pairs(first[1]) do k = k + 1 end
  return first, k, false
end

return Q
