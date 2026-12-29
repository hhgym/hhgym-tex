-- hhgym-logic-calc-predicates.lua -- Aussagen mit Quantoren lesen, verneinen, auswerten
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local Q = require('hhgym-logic-calc-predicates')
--   ast, fehler = Q.parse("\\forall s \\exists k, k \\neq s: H(s,k)")
--        Quantor: { op = "forall"|"exists"|"unique", v = Name, set = Text|nil, cond = ast|nil, Aussage }
--        { op = "atom", name =, args = {Name..} }, { op = "cmp", rel = "\\neq", Text, Text };
--        Verknuepfungen wie in hhgym-cas-expr. Ohne Doppelpunkt reicht ein Quantor nur bis zur
--        naechsten Verknuepfung, mit Doppelpunkt so weit wie moeglich
--   Q.tex(ast)                       LaTeX
--   schritte = Q.negation(ast)       { {ast=, law=}, .. }; law: forall exists demorgan imp iff ..
--   wert, fehler = Q.holds(ast, domain, rel)   rel[name](i, j, ..) -> true/false
--   Q.atoms(ast) -> { {ast..}, .. }  alle Praedikate
--   loesungen, k, sicher = Q.minimal(ast, name, domain, anzahl, zufall)
--        Belegungen { [Q.key(n, {i,j,..})] = true } des Praedikats name mit moeglichst wenigen
--        Tupeln, n = #Q.universe(domain), zweistellig also (i-1)*n+j; nil: nicht erfuellbar
--        name = nil: alle Praedikate, Belegungen { ["P(1,2)"] = true } mit den Indizes
--   Q.expand(ast)     \exists! x: P(x) als \exists x: (P(x) \land \forall y \neq x: \neg P(y))
--   Q.bare(ast)       Quantor ohne Grundmenge und Bedingung, diese stehen dann in der Aussage
--   Q.subst(ast, v, term), Q.free(ast) -> { [Name] = true }, Q.names(ast) alle Namen
--   Q.code(ast)       Schluessel, gleich fuer Aussagen, die bis auf gebundene Namen uebereinstimmen
--   domain.at[Name] = Index: Bedeutung freier Namen (Konstanten)
--   domain: Liste von Namen. domain.of[Variable oder Menge] = Liste gibt einer Variablen einen
--        eigenen Bereich. Indizes zaehlen in U, index = Q.universe(domain): erst domain, dann der Rest
local Q = {}
local S = require("hhgym-cas-expr")
local K = require("hhgym-base")
local trim = K.trim

------------------------------------------------------------------------
-- 1. Lesen
------------------------------------------------------------------------
local quant = { { "\\exists!", "unique" }, { "∃!", "unique" }, { "exists!", "unique" }, { "\\forall", "forall" }, { "∀", "forall" }, { "forall", "forall" }, { "\\exists", "exists" }, { "∃", "exists" },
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
    if kind == "exists" and s:sub(p, p) == "!" then kind = "unique"; p = p + 1; skip() end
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
local function isquant(a) return a.op == "forall" or a.op == "exists" or a.op == "unique" end
Q.isquant = isquant
local function compound(a) return a[2] ~= nil and a.op ~= "cmp" end
local signs = S.symbols.logic
function Q.tex(a)
  local o = a.op
  if isquant(a) then
    local t = (o == "unique" and "\\exists! " or "\\" .. o .. " ") .. a.v .. (a.set and " \\in " .. a.set or "")
    if a.cond then
      local c = a.cond
      if c.op == "cmp" and c[1] == a.v and not a.set then t = t .. " " .. c.rel .. " " .. c[2] else t = t .. ",\\," .. Q.tex(c) end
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
Q.copy = copy

-- Namen in einem Term: f(name) ersetzt; Befehle wie \mathbb{N} und Funktionen f(..) bleiben
local function rename(t, f)
  local out, i = {}, 1
  while i <= #t do
    local w = t:match("^\\math%a+%s*%b{}", i) or t:match("^\\text%a*%s*%b{}", i)
    if w then out[#out + 1] = w; i = i + #w
    else
      local n, j = name(t, i)
      if n then
        out[#out + 1] = t:match("^%s*%(", j) and n or f(n) or n
        i = j
      else out[#out + 1] = t:sub(i, i); i = i + 1 end
    end
  end
  return table.concat(out)
end
-- alle Terme einer Aussage umformen (Kopie); Bindungen beachtet der Aufrufer
local function terms(a, f)
  if a.op == "atom" then
    local T = {}
    for i, x in ipairs(a.args) do T[i] = f(x) end
    return copy(a, { args = T })
  elseif a.op == "cmp" then return copy(a, { f(a[1]), f(a[2]) }) end
end
local function collect(a, bound, T, all)
  terms(a, function(t) rename(t, function(n) if all or not bound[n] then T[n] = true end end) return t end)
  if a.op == "atom" or a.op == "cmp" then return T end
  if a.v then
    if all then T[a.v] = true end
    bound = setmetatable({ [a.v] = true }, { __index = bound })
    if a.cond then collect(a.cond, bound, T, all) end
  end
  for i = 1, 2 do if a[i] then collect(a[i], bound, T, all) end end
  return T
end
function Q.free(a) return collect(a, {}, {}) end
function Q.names(a) return collect(a, {}, {}, true) end
local function fresh(used, v)
  for _, w in ipairs({ "y", "z", "u", "w", "x", "t" }) do if w ~= v and not used[w] then return w end end
  local i = 1
  while used[v .. "_" .. i] do i = i + 1 end
  return v .. "_" .. i
end
function Q.subst(a, v, t)
  local r = terms(a, function(x)
    if x == v then return t end
    return rename(x, function(n) if n == v then return t:find("[%+%-%*/]") and "(" .. t .. ")" or t end end)
  end)
  if r then return r end
  if a.v then
    if a.v == v then return a end
    local inside = {}
    rename(t, function(n) inside[n] = true end)
    if inside[a.v] and Q.free(a)[v] then      -- gebundenen Namen aendern
      local used = Q.names(a)
      for n in pairs(inside) do used[n] = true end
      local w = fresh(used, a.v)
      a = copy(a, { v = w, cond = a.cond and Q.subst(a.cond, a.v, w), Q.subst(a[1], a.v, w) })
    end
    return copy(a, { cond = a.cond and Q.subst(a.cond, v, t), Q.subst(a[1], v, t) })
  end
  return copy(a, { a[1] and Q.subst(a[1], v, t), a[2] and Q.subst(a[2], v, t) })
end
-- Bedingung eines Quantors; nil: keine
local function guard(a)
  local c = a.set and { op = "cmp", rel = "\\in", a.v, a.set }
  if c and a.cond then return { op = "and", c, a.cond } end
  return c or a.cond
end
Q.guard = guard
function Q.bare(a)
  local c = isquant(a) and guard(a)
  if not c then return a end
  return { op = a.op, v = a.v, { op = a.op == "forall" and "imp" or "and", c, a[1] } }
end
function Q.expand(a)
  if a.op ~= "unique" then return a end
  local w = fresh(Q.names(a), a.v)
  local differ = { op = "cmp", rel = "\\neq", w, a.v }
  local c = a.cond and Q.subst(a.cond, a.v, w)
  return { op = "exists", v = a.v, set = a.set, cond = a.cond,
    { op = "and", a[1], { op = "forall", v = w, set = a.set, cond = c and { op = "and", c, differ } or differ, neg(Q.subst(a[1], a.v, w)) } } }
end
function Q.code(a, env, depth)
  env, depth = env or {}, depth or 0
  local o = a.op
  if o == "set" then return tostring(a.i) end
  local function term(t) return (rename(t, function(n) return env[n] end):gsub("%s", "")) end
  if o == "atom" then
    local T = {}
    for i, x in ipairs(a.args) do T[i] = term(x) end
    return a.name .. "(" .. table.concat(T, ",") .. ")"
  elseif o == "cmp" then
    local r, x, y = a.rel, term(a[1]), term(a[2])
    if r == "\\neq" or r == "\\notin" or r == "\\nmid" then
      return "not(" .. Q.code({ op = "cmp", rel = flipped[r], a[1], a[2] }, env, depth) .. ")"
    end
    if r == ">" or r == "\\geq" then r = r == ">" and "<" or "\\leq"; x, y = y, x end
    if r == "=" and y < x then x, y = y, x end
    return "[" .. x .. r .. y .. "]"
  elseif isquant(a) then
    a = Q.bare(a)
    return o .. "[" .. Q.code(a[1], setmetatable({ [a.v] = "#" .. depth }, { __index = env }), depth + 1) .. "]"
  end
  if not a[1] then return o end
  local x, y = Q.code(a[1], env, depth), a[2] and Q.code(a[2], env, depth)
  if o == "rep" then o = "imp"; x, y = y, x elseif o == "xnor" then o = "iff" end
  return o .. "(" .. x .. (y and "," .. y or "") .. ")"
end

-- eine Verneinung einen Schritt nach innen; nil: nicht moeglich
local function inward(x)
  local o = x.op
  if o == "forall" then return copy(x, { op = "exists", neg(x[1]) }), "forall"
  elseif o == "exists" then return copy(x, { op = "forall", neg(x[1]) }), "exists"
  elseif o == "unique" then return neg(Q.expand(x)), "unique"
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
Q.inward = inward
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
    local i = env[x] or domain.at and domain.at[x] or index[x]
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
    if o == "unique" then return go(Q.expand(x), env, yes)
    elseif o == "forall" or o == "exists" then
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
    if pred and (x.name ~= pred or #T ~= arity) then error("nur ein Praedikat " .. pred .. " mit fester Stellenzahl ist moeglich", 0) end
    local key = pred and Q.key(n, T) or x.name .. "(" .. table.concat(T, ",") .. ")"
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

------------------------------------------------------------------------
-- 4. Schluesse: endliche Gegenbeispiele
------------------------------------------------------------------------
-- Grundmengen und x \in M als einstellige Praedikate schreiben
local function relational(a)
  if a.op == "atom" then return a end
  if a.op == "cmp" then
    if a.rel == "\\in" then return { op = "atom", name = a[2], args = { a[1] } }
    elseif a.rel == "\\notin" then return neg({ op = "atom", name = a[2], args = { a[1] } }) end
    return a
  end
  if a.op == "unique" then a = Q.expand(a) end
  a = Q.bare(a)
  return copy(a, { a[1] and relational(a[1]), a[2] and relational(a[2]) })
end
-- So viele Elemente genuegen, falls es ueberhaupt ein Modell gibt; nil: keine Schranke bekannt.
-- Einstellige Praedikate ohne Gleichheit: 2^k. Kein \exists hinter einem \forall: Zahl der \exists
-- und Konstanten
local function enough(a, constants)
  local preds, k, monadic = {}, 0, true
  for _, x in ipairs(Q.atoms(a)) do
    if #x.args > 1 then monadic = false end
    if #x.args == 1 and not preds[x.name] then preds[x.name] = true; k = k + 1 end
  end
  local count, prefix = constants, true
  local function walk(x, yes, inside)
    local o = x.op
    if o == "cmp" then monadic = false
    elseif o == "forall" or o == "exists" then
      local ex = (o == "exists") == yes
      if ex then count = count + 1; if inside then prefix = false end end
      walk(x[1], yes, inside or not ex)
    elseif o == "not" then walk(x[1], not yes, inside)
    elseif o == "imp" or o == "rep" then
      walk(x[1], (o == "rep") == yes, inside); walk(x[2], (o == "imp") == yes, inside)
    elseif o == "nand" or o == "nor" then walk(x[1], not yes, inside); walk(x[2], not yes, inside)
    elseif x[2] then
      if o ~= "and" and o ~= "or" then walk(x[1], not yes, inside); walk(x[2], not yes, inside) end
      walk(x[1], yes, inside); walk(x[2], yes, inside)
    end
  end
  walk(a, true, false)
  local n = monadic and k <= 6 and 1 << k or nil
  if prefix then n = math.min(n or math.huge, math.max(1, count)) end
  return n
end
-- Folgt right aus den Aussagen left? Ergebnis: modell | nil, sicher, n; Modell = { n =, at = Konstanten,
-- sets = { {name=, arity=, {i,..}, ..}, .. } }; nil und sicher = false: bis n Elemente nichts gefunden
function Q.countermodel(left, right, most)
  local a = neg(right)
  for i = #left, 1, -1 do a = { op = "and", left[i], a } end
  a = relational(a)
  local C, arity, order = {}, {}, {}
  for c in pairs(Q.free(a)) do C[#C + 1] = c end
  table.sort(C)
  for _, x in ipairs(Q.atoms(a)) do
    if arity[x.name] and arity[x.name] ~= #x.args then return nil, "Praedikat " .. x.name .. " hat verschieden viele Stellen" end
    if not arity[x.name] then arity[x.name] = #x.args; order[#order + 1] = x.name end
  end
  table.sort(order)
  local need = enough(a, #C)
  local limit = most or need and need <= 8 and need or 4
  local sure = true
  for n = 1, limit do
    local D = { at = {} }
    for i = 1, n do D[i] = "#" .. i end
    local found, err
    -- Konstanten: nur bis auf Umbenennen verschiedene Belegungen
    local function assign(k, top)
      if found or err then return end
      if k > #C then
        local L, e = Q.minimal(a, nil, D, 1, 1)
        if L then found = { L[1], D.at }
        elseif e == "Suche abgebrochen" then sure = false
        elseif e then err = e end
        return
      end
      for i = 1, math.min(n, top + 1) do
        D.at[C[k]] = i
        assign(k + 1, math.max(top, i))
        if found then return end
      end
    end
    assign(1, 0)
    if err then return nil, err end
    if found then
      local M = { n = n, at = found[2], constants = C, sets = {} }
      for i, p in ipairs(order) do
        local T = { name = p, arity = arity[p] }
        for key in pairs(found[1]) do
          local w, l = key:match("^(.*)(%b())$")
          if w == p then
            local t = {}
            for d in l:gmatch("%d+") do t[#t + 1] = tonumber(d) end
            T[#T + 1] = t
          end
        end
        table.sort(T, function(x, y) for j = 1, #x do if x[j] ~= y[j] then return x[j] < y[j] end end return false end)
        M.sets[i] = T
      end
      return M, true, n
    end
  end
  return nil, sure and need ~= nil and need <= limit, limit
end

return Q
