-- hhgym-analysis-calc-function.lua -- Funktionen einer Veraenderlichen: lesen, ableiten, Werte, Formeln
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local A = require('hhgym-analysis-calc-function')
--   f = A.read("f(x)=x^3-3x", o)        Funktion; auch ohne f(x)=, mit y=.., stueckweise "x^2 if x<1; 2x-1 if x>=1; 0 else";
--                                       nil, Fehlertext
--       o.store = { g = Funktion }      Namen: g, g', g'', 2g(x+1)+f(x)
--       o.values = { a = 2 }            Werte fuer Parameter;  o.var  Veraenderliche (Vorgabe x, sonst der einzige Buchstabe)
--       o.positive = { "a" }            wie bei E.parse;  o.sample: Werte nur zum Probieren, der Term behaelt den Buchstaben
--   f.name, f.var, f.order              Name ohne Striche oder nil, Ordnung der Ableitung
--   f.pieces = { { src =, t = Term, lua = Text in x, set = Intervalle oder nil }, .. }   Intervalle wie in hhgym-cas-inequality
--   f.params                            Buchstaben ohne Wert
--   f.lua, f(1.5)                       Lua-Text in x, auch fuer tkz-fn; Wert (nan ausserhalb des Definitionsbereichs)
--   f.t, f.src                          Term und Text, wenn es nur ein Stueck gibt
--   f:diff(n)                           n-te Ableitung als Funktion
--   f:label(x)                          "f'(x)" mit dem Argument x (Vorgabe: die Veraenderliche)
--   f:tex(o), f:equation(o)             rechte Seite; "f(x)=.."
--   f:at(t)                             genauer Wert an der Stelle t (Term) oder nil
--   f:breaks()                          Zahlen, an denen ein Stueck endet
--   A.num(s, o)                         Zahl aus einem Text wie "sqrt(2)", "2pi", "inf"; nil, Fehlertext
--   A.term(s, o)                        Term dazu;  A.env: Umgebung der Lua-Texte
--   A.lua(baum, o)                      Baum aus hhgym-cas-reader als Lua-Text mit moeglichst wenig Klammern
--   A.short(t, o)                       kuerzeste Formel, (1-x)e^{-x} statt -e^{-x}(x-1)
--   A.cleantex(s)                       unnoetige Klammern um Zahlen entfernen
local A = {}
local R = require("hhgym-cas-reader")
local E = require("hhgym-cas-expression")
local C = require("hhgym-cas-calculus")
local U = require("hhgym-cas-inequality")
local S = require("hhgym-cas-text")
local trim = S.trim
local huge, nan = math.huge, 0 / 0

-- Umgebung der Lua-Texte; tkz-fn kennt dieselben Namen
local env = { e = math.exp(1), pi = math.pi }
for _, n in ipairs { "sin", "cos", "tan", "asin", "acos", "atan", "exp", "sqrt", "abs", "floor", "max", "min" } do env[n] = math[n] end
env.ln = function(x) return x > 0 and math.log(x) or nan end
env.log10 = function(x) return x > 0 and math.log(x, 10) or nan end
env.sinh = function(x) return (math.exp(x) - math.exp(-x)) / 2 end
env.cosh = function(x) return (math.exp(x) + math.exp(-x)) / 2 end
env.tanh = function(x) local r = (math.exp(2 * x) - 1) / (math.exp(2 * x) + 1) return r == r and r or x > 0 and 1 or -1 end
env.cbrt = function(x) return x >= 0 and x ^ (1 / 3) or -((-x) ^ (1 / 3)) end
env.root = function(x, n) if x < 0 and n % 2 == 1 then return -((-x) ^ (1 / n)) end return x ^ (1 / n) end
env.factorial = function(n) local r = 1 for i = 2, n do r = r * i end return r end
A.env = env

------------------------------------------------------------------------
-- Lua-Text
------------------------------------------------------------------------
local names = { arcsin = "asin", arccos = "acos", arctan = "atan" }
local calls = {
  pow = function(a) return (a[1]:find("^[%w%.]+$") and a[1] or "(" .. a[1] .. ")") .. "^(" .. a[2] .. ")", 4 end,
  lg = function(a) return "log10(" .. a[1] .. ")" end, lb = function(a) return "ln(" .. a[1] .. ")/ln(2)", 2 end,
  log = function(a) if #a == 1 then return "log10(" .. a[1] .. ")" end return "ln(" .. a[2] .. ")/ln(" .. a[1] .. ")", 2 end,
  cot = function(a) return "1/tan(" .. a[1] .. ")", 2 end, sec = function(a) return "1/cos(" .. a[1] .. ")", 2 end,
  csc = function(a) return "1/sin(" .. a[1] .. ")", 2 end,
  acot = function(a) return "pi/2-atan(" .. a[1] .. ")", 1 end, arccot = function(a) return "pi/2-atan(" .. a[1] .. ")", 1 end,
}
-- o.var: Name der Veraenderlichen, wird x; o.values: Zahlen fuer Parameter
function A.lua(tree, o)
  o = o or {}
  local go
  local function wrap(n, least) local s, r = go(n) return r < least and "(" .. s .. ")" or s end
  function go(n)
    local k = n.op
    if k == "num" then return n.s, 5
    elseif k == "name" then
      if n.name == o.var then return "x", 5 end
      local v = (o.values or {})[n.name]
      if v then local s = ("%.14g"):format(v) return s, v < 0 and 1 or 5 end
      return n.name, 5
    elseif k == "neg" then return "-" .. wrap(n.a, 2), 1.5
    elseif k == "deg" then return wrap(n.a, 2) .. "*pi/180", 2
    elseif k == "add" then return wrap(n.a, 1) .. "+" .. wrap(n.b, 1.6), 1
    elseif k == "sub" then return wrap(n.a, 1) .. "-" .. wrap(n.b, 1.6), 1
    elseif k == "mul" then return wrap(n.a, 1.5) .. "*" .. wrap(n.b, 2.1), 2
    elseif k == "div" then return wrap(n.a, 1.5) .. "/" .. wrap(n.b, 2.1), 2
    elseif k == "idiv" then return "floor(" .. go(n.a) .. "/" .. wrap(n.b, 2.1) .. ")", 5
    elseif k == "mod" then return wrap(n.a, 2) .. "%" .. wrap(n.b, 2.1), 2
    elseif k == "pow" then
      if n.a.op == "name" and n.a.name == "e" then return "exp(" .. go(n.b) .. ")", 5 end
      if n.b.op == "div" and n.b.a.op == "num" and n.b.b.op == "num" and tonumber(n.b.b.s) % 2 == 1 and tonumber(n.b.b.s) > 1 then
        local s = (n.b.b.s == "3" and "cbrt(" .. go(n.a) or "root(" .. go(n.a) .. "," .. n.b.b.s) .. ")"
        return n.b.a.s == "1" and s or s .. "^" .. n.b.a.s, n.b.a.s == "1" and 5 or 4
      end
      return wrap(n.a, 4.5) .. "^" .. wrap(n.b, 3), 4
    elseif k == "call" then
      local L = {}
      for i, a in ipairs(n.args) do L[i] = (go(a)) end
      if calls[n.name] then
        local s, r = calls[n.name](L)
        return s, r or 5
      end
      return (names[n.name] or n.name) .. "(" .. table.concat(L, ",") .. ")", 5
    elseif k == "cmp" then return wrap(n.a, 1) .. (n.rel == "=" and "==" or n.rel) .. wrap(n.b, 1), 0.5
    elseif k == "and" or k == "or" then return wrap(n.a, 0.4) .. " " .. k .. " " .. wrap(n.b, 0.4), 0.3
    elseif k == "not" then return "not (" .. go(n.a) .. ")", 0.5 end
    error({ "'" .. tostring(k) .. "' geht in einem Funktionsterm nicht" }, 0)
  end
  return (go(tree))
end
local function numeric(lua)
  local f, err = load("local x = ... return " .. lua, "Funktion", "t", setmetatable({}, { __index = env }))
  if not f then return nil, err end
  return function(x)
    local ok, y = pcall(f, x)
    if ok and type(y) == "number" and y == y and y ~= huge and y ~= -huge then return y == 0 and 0.0 or y end
    return nan
  end
end

------------------------------------------------------------------------
-- Zahlen
------------------------------------------------------------------------
local symbols = { inf = huge, infty = huge, ["+inf"] = huge, ["+infty"] = huge, ["-inf"] = -huge, ["-infty"] = -huge, ["oo"] = huge, ["-oo"] = -huge }
local function bare(s) return (trim(S.stripbraces(tostring(s))):gsub("\\infty", "inf"):gsub("∞", "inf")) end
local function fill(t, o)
  if o and o.values then
    local V = {}
    for k, v in pairs(o.values) do V[k] = type(v) == "number" and (o.terms and o.terms[k] or E.new(v)) or v end
    t = E.subst(t, V)
  end
  return t
end
function A.term(s, o)
  if E.is(s) then return fill(s, o) end
  local b = bare(s)
  if symbols[b] then return b:sub(1, 1) == "-" and "-inf" or "inf" end
  local t, err = E.parse(b:gsub("^%((.*),%s*$", "%1"), o)
  if not t then return nil, err end
  return fill(t, o)
end
function A.num(s, o)
  if type(s) == "number" then return s end
  if type(s) == "string" then
    local b = bare(s)
    if symbols[b] then return symbols[b] end
    if tonumber(b) then return tonumber(b) end
  end
  local t, err = A.term(s, o)
  if not t then return nil, err end
  if t == "inf" then return huge elseif t == "-inf" then return -huge end
  local v = E.value(t, o and o.sample or {})
  if type(v) ~= "number" or v ~= v then return nil, "'" .. tostring(s) .. "' ist keine Zahl" end
  return v
end

------------------------------------------------------------------------
-- Funktionen
------------------------------------------------------------------------
local F = {}
F.__index = F
A.meta = F
local function fail(s) error({ s }, 0) end
local function protect(f, ...)
  local r = table.pack(pcall(f, ...))
  if r[1] then return table.unpack(r, 2, r.n) end
  if type(r[2]) ~= "table" then error(r[2], 0) end
  return nil, r[2][1]
end
local function replace(n, var, by)           -- Baum: Name var durch den Baum by ersetzen
  if type(n) ~= "table" then return n end
  if n.op == "name" and n.name == var then return by end
  local m = {}
  for k, v in pairs(n) do m[k] = type(v) == "table" and replace(v, var, by) or v end
  return m
end
-- f'(..) und f''(..) lesbar machen: Striche werden zu _p
local function primes(s, store)
  return (s:gsub("(%a[%w_]*)('+)", function(n, q) return store and store[n] and n .. "_p" .. #q or nil end))
end
local function lookup(store, w)
  local n, k = w:match("^(.-)_p(%d+)$")
  if n and store[n] then return store[n]:diff(tonumber(k)) end
  return store[w]
end
-- Namen gespeicherter Funktionen in einem Baum einsetzen
local function expand(n, store, var)
  if type(n) ~= "table" then return n end
  if (n.op == "call" or n.op == "name") and store then
    local g = lookup(store, n.name)
    if g then
      if #g.pieces > 1 then fail(g.name .. " ist stueckweise erklaert und geht in einem Term nicht") end
      local arg = n.op == "call" and expand(n.args[1], store, var) or { op = "name", name = var or "x" }
      return replace(g.pieces[1].tree, g.var, arg)
    end
  end
  local m = {}
  for k, v in pairs(n) do m[k] = type(v) == "table" and expand(v, store, var) or v end
  return m
end
local function reader(o, src)
  local base = E.readoptions(o)
  local known = base.known
  if o.store then
    base.known = function(w, full)
      if w == full and lookup(o.store, w) then
        return src:find(w:gsub("%p", "%%%0") .. "%s*%(") and "fun" or "value"
      end
      return known(w, full)
    end
  end
  return base
end
local function letters(t, L) for _, v in ipairs(E.symbols(t)) do L[v] = true end end
local function endpoint(p, e) if not p then return e end return p.x or E.value(p.t, {}) end
A.endpoint = endpoint
-- Ergaenzung der Intervalle { { a =, b =, ca =, cb = }, .. } in R
function A.complement(set)
  local L, last, closed = {}, nil, nil
  local start = true
  for _, v in ipairs(set) do
    if v.a then
      if start or endpoint(v.a) > endpoint(last) or not closed and not v.ca then
        L[#L + 1] = { a = not start and last or nil, ca = not start and not closed or nil, b = v.a, cb = not v.ca }
      end
    end
    start = false
    last, closed = v.b, v.cb
    if not v.b then return L end
  end
  L[#L + 1] = { a = last, ca = last and not closed or nil }
  return L
end
function A.inset(x, set)
  if not set then return true end
  for _, v in ipairs(set) do
    local a, b = endpoint(v.a, -huge), endpoint(v.b, huge)
    if (x > a or x == a and v.ca) and (x < b or x == b and v.cb) then return true end
  end
  return false
end
-- Bedingung als Lua-Text
local function condition(set)
  local L = {}
  for i, v in ipairs(set) do
    local function num(p) local s = p.t and E.text(p.t) or ("%.14g"):format(p.x) return s:find("^%-?[%d%.]+$") and s or ("%.14g"):format(endpoint(p)) end
    if v.a and v.b and endpoint(v.a) == endpoint(v.b) then L[i] = "x==" .. num(v.a)
    else
      local a, b = v.a and "x>" .. (v.ca and "=" or "") .. num(v.a), v.b and "x<" .. (v.cb and "=" or "") .. num(v.b)
      L[i] = a and b and a .. " and " .. b or a or b or "true"
    end
  end
  return "(" .. (#L > 0 and table.concat(L, " or ") or "false") .. ")"
end
local function union(list)
  local all = {}
  for _, s in ipairs(list) do for _, v in ipairs(s) do all[#all + 1] = v end end
  table.sort(all, function(p, q) return endpoint(p.a, -huge) < endpoint(q.a, -huge) end)
  local L = {}
  for _, v in ipairs(all) do
    local w = L[#L]
    local b = w and endpoint(w.b, huge)
    local a = endpoint(v.a, -huge)
    if w and (a < b or a == b and (w.cb or v.ca)) then
      local e = endpoint(v.b, huge)
      if e > b or e == b and v.cb then L[#L] = { a = w.a, ca = w.ca, b = v.b, cb = v.cb } end
    else L[#L + 1] = v end
  end
  return L
end
A.union = union

local function finish(f, o)
  f.params = {}
  local P, parts, rest = {}, {}, nil
  for i, p in ipairs(f.pieces) do
    letters(p.t, P)
    if p.set then parts[#parts + 1] = condition(p.set) .. " and (" .. p.lua .. ")" else rest = p.lua end
  end
  for v in pairs(P) do if v ~= f.var and v ~= "pi" and v ~= "e" then f.params[#f.params + 1] = v end end
  table.sort(f.params)
  f.lua = #f.pieces == 1 and rest and rest or table.concat(parts, " or ") .. " or " .. (rest or "0/0")
  local lua = f.lua
  if #f.params > 0 then                     -- Werte nur zum Probieren
    local V = {}
    for _, v in ipairs(f.params) do V[v] = o.sample and o.sample[v] end
    f.sample = V
    lua = lua:gsub("%f[%w_]([%a_][%w_]*)", function(w) return V[w] and ("(%.17g)"):format(V[w]) or nil end)
  end
  f.eval = numeric(lua) or function() return nan end
  if #f.pieces == 1 and not f.pieces[1].set then f.t, f.src = f.pieces[1].t, f.pieces[1].src else f.piecewise = true end
  return setmetatable(f, F)
end
F.__call = function(f, x) return f.eval(x) end

function A.read(s, o)
  o = o or {}
  return protect(function()
    if type(s) == "table" then return s end
    s = trim(S.stripbraces(trim(s)))
    local f = { order = 0, o = o, pieces = {} }
    -- gespeicherter Name, auch mit Strichen
    local n, q = s:match("^(%a[%w_]*)('*)$")
    if n and o.store and o.store[n] then
      local g = o.store[n]
      if o.values or o.sample then g = g:with(o) end
      return #q > 0 and g:diff(#q) or g
    end
    local name, strokes, var, rest = s:match("^(%a[%w_{}]*)('*)%s*%(%s*([%a]+)%s*%)%s*=([^=].*)$")
    if name then f.name, f.var, s, f.strokes = name:gsub("[{}]", ""), var, rest, strokes
    else
      local y, r = s:match("^(%a[%w_]*)%s*=([^=].*)$")
      if y and not (o.values and o.values[y]) then f.name, s, f.plain = nil, r, y end
    end
    f.var = f.var or o.var
    local pieces = {}
    for _, p in ipairs(S.splittop(s, ";")) do if trim(p) ~= "" then pieces[#pieces + 1] = trim(p) end end
    if #pieces == 0 then fail("Funktionsterm fehlt") end
    local trees = {}
    for i, p in ipairs(pieces) do
      local term, cond = p:match("^(.-)%s+if%s+(.+)$")
      if not term then
        term = p:match("^(.-)%s+else%s*$")
        if term then cond = "else" elseif #pieces > 1 then term, cond = p, "else" else term = p end
      end
      term = primes(term, o.store)
      local tree, err = R.read(term, reader(o, term))
      if not tree then fail("'" .. term .. "': " .. err) end
      trees[i] = { src = term, tree = tree, cond = cond }
    end
    if not f.var then                         -- x, sonst der einzige Buchstabe
      local L = {}
      for _, p in ipairs(trees) do
        local function walk(n)
          if type(n) ~= "table" then return end
          if n.op == "name" and not R.constants[n.name] and not (o.values and o.values[n.name]) and not (o.store and lookup(o.store, n.name)) then L[n.name] = true end
          for _, v in pairs(n) do walk(v) end
        end
        walk(p.tree)
      end
      local one = next(L)
      f.var = (L.x or not one or next(L, one)) and "x" or one
    end
    local sets = {}
    for i, p in ipairs(trees) do
      local plain = p.tree
      p.tree = expand(p.tree, o.store, f.var)
      p.expanded = o.store and A.lua(plain) ~= A.lua(p.tree)
      local ok, t, c = E.run(o, function() return E.build(p.tree, o) end)
      if not ok then fail("'" .. p.src .. "': " .. t) end
      p.t, p.conditions = fill(t, o), c
      p.lua = A.lua(p.tree, { var = f.var, values = o.values })
      if o.values then                        -- Zahlen in den Baum, damit die Formel sie zeigt
        for k, v in pairs(o.values) do
          local num = { op = "num", s = ("%.14g"):format(math.abs(v)) }
          p.tree = replace(p.tree, k, v < 0 and { op = "neg", a = num } or num)
        end
      end
      if p.cond == "else" then
        p.set = A.complement(union(sets))
      elseif p.cond then
        local src = p.cond
        local L, err = U.solve(src, f.var, o)
        if not L or #L ~= 1 then fail("Bedingung '" .. src .. "': " .. (err or "nicht loesbar")) end
        p.set = L[1].set
        sets[#sets + 1] = p.set
      end
      f.pieces[i] = p
    end
    return finish(f, o)
  end)
end
-- dieselbe Funktion mit Werten fuer Parameter
function F:with(o)
  if #self.params == 0 then return self end
  local g = { order = self.order, name = self.name, var = self.var, base = self.base, o = o, pieces = {} }
  for i, p in ipairs(self.pieces) do
    local q = {}
    for k, v in pairs(p) do q[k] = v end
    q.t = fill(p.t, o)
    for k, v in pairs(o.values or {}) do
      local num = { op = "num", s = ("%.14g"):format(math.abs(v)) }
      q.tree = replace(q.tree, k, v < 0 and { op = "neg", a = num } or num)
    end
    q.lua = A.lua(q.tree, { var = self.var })
    g.pieces[i] = q
  end
  return finish(g, o)
end
local function treeof(t, o) return R.parse(E.text(t), E.readoptions(o)) end
function F:diff(n)
  n = n or 1
  if n == 0 then return self end
  self.cache = self.cache or {}
  if self.cache[n] then return self.cache[n] end
  if n > 1 then local d = self:diff(1) self.cache[n] = d and d:diff(n - 1) return self.cache[n] end
  local g = { order = self.order + 1, name = self.name, var = self.var, o = self.o, pieces = {}, base = self.base or self }
  for _, p in ipairs(self.pieces) do
    local d = C.under(self.o, function() return C.diff(p.t, self.var, 1) end)
    if not d then return nil end
    local q = { t = d, set = p.set, src = E.text(d) }
    q.tree = treeof(d, self.o)
    q.lua = A.lua(q.tree, { var = self.var })
    local keep = true
    if p.set then
      q.set = {}
      for _, v in ipairs(p.set) do
        if not (v.a and v.b and endpoint(v.a) == endpoint(v.b)) then q.set[#q.set + 1] = { a = v.a, b = v.b, ca = false, cb = false } end
      end
      keep = #q.set > 0
    end
    if keep then g.pieces[#g.pieces + 1] = q end
  end
  -- an einer Nahtstelle ist f nur ableitbar, wenn Werte und Steigungen beider Seiten passen
  for _, q in ipairs(g.pieces) do
    for _, v in ipairs(q.set or {}) do
      if v.b then
        local x0 = endpoint(v.b)
        for _, r in ipairs(g.pieces) do
          for _, w in ipairs(r.set or {}) do
            if w.a and endpoint(w.a) == x0 then
              local function side(pieces, h) for _, p in ipairs(pieces) do if A.inset(x0 + h, p.set) then return E.value(p.t, setmetatable({ [self.var] = x0 }, { __index = self.sample })) end end return nan end
              local l, m, k, n0 = side(self.pieces, -1e-9), side(self.pieces, 1e-9), side(g.pieces, -1e-9), side(g.pieces, 1e-9)
              if math.abs(l - m) < 1e-9 and math.abs(self(x0) - l) < 1e-9 and math.abs(k - n0) < 1e-9 then w.ca = true end
            end
          end
        end
      end
    end
  end
  self.cache[1] = finish(g, self.o)
  return self.cache[1]
end
-- neue Funktion aus einem Term
function A.fromterm(t, name, var, o)
  local p = { t = E.new(t), src = E.text(t):gsub("^%(%-([%d/]+)%)%*", "-%1*") }
  p.tree = treeof(t, o or {})
  p.lua = A.lua(p.tree, { var = var or "x" })
  return finish({ order = 0, name = name, var = var or "x", o = o or {}, pieces = { p } }, o or {})
end

------------------------------------------------------------------------
-- Formeln
------------------------------------------------------------------------
local greek = { alpha = 1, beta = 1, gamma = 1, delta = 1, lambda = 1, mu = 1, varphi = 1, phi = 1, psi = 1, omega = 1, sigma = 1, Phi = 1, Psi = 1 }
local function nametex(n)
  local a, b = n:match("^(%a+)_(%w+)$")
  a = a or n
  a = greek[a] and "\\" .. a or a
  return b and a .. "_{" .. b .. "}" or a
end
A.nametex = nametex
function F:symbol() return nametex(self.name or "f") .. (self.order > 3 and "^{(" .. self.order .. ")}" or ("'"):rep(self.order)) end
function F:label(x) return self:symbol() .. "(" .. (x or nametex(self.var)) .. ")" end
-- kuerzeste Schreibweise, die e-Funktion als letzter Faktor: (1-x)e^{-x} statt -e^{-x}(x-1)
function A.short(t, o)
  local s = C.shorttex(t, o)
  local sign, head, power, sum = s:match("^(%-?)([^%(%)]-)\\mathrm{e}%^(%b{})(%b())$")
  if not sum or head:find("[%+%-]") then return s end
  local a, b = sum:match("^%(([^%+%-%(%)]+)%-([^%+%-%(%)]+)%)$")
  if sign == "-" and a then sign, sum = "", "(" .. b .. "-" .. a .. ")" end
  return sign .. head .. sum .. "\\mathrm{e}^" .. power
end
function A.cleantex(s) return (s:gsub("\\left%((%d+)\\right%)", "%1")) end
local function intervaltex(set, var, o)
  return U.solutiontex({ { conditions = {}, set = set } }, var, o)
end
A.intervaltex = intervaltex
function F:tex(o)
  o = setmetatable({ main = self.var }, { __index = o or {} })
  local function one(p)
    if self.order > 0 then return A.short(p.t, o) end
    local lua = p.src
    if self.o and self.o.values then
      for _, v in pairs(self.o.values) do if v <= 0 or v == 1 then return A.short(p.t, o) end end
      lua = R.lua(p.tree)
    elseif p.expanded then lua = R.lua(p.tree) end
    local ok, s = pcall(C.inputtex, lua, o)
    return ok and s or A.short(p.t, o)
  end
  if not self.piecewise then return one(self.pieces[1]) end
  local L = {}
  for i, p in ipairs(self.pieces) do L[i] = one(p) .. " & " .. (o.lang == "en" and "\\text{for } " or "\\text{für } ") .. intervaltex(p.set, self.var, o) end
  return "\\begin{cases}" .. table.concat(L, "\\\\") .. "\\end{cases}"
end
function F:equation(o) return (self.plain and nametex(self.plain) or self:label()) .. "=" .. self:tex(o) end

function F:piece(x)
  for _, p in ipairs(self.pieces) do if not p.set or A.inset(x, p.set) then return p end end
end
function F:at(t)
  t = E.is(t) and t or A.term(t)
  if not t or type(t) == "string" then return nil end
  local x = E.value(t, self.sample or {})
  local p = self:piece(x)
  if not p then return nil end
  local ok, v = pcall(E.subst, p.t, { [self.var] = t })
  return ok and v or nil
end
function F:breaks()
  local L, seen = {}, {}
  for _, p in ipairs(self.pieces) do
    for _, v in ipairs(p.set or {}) do
      for _, e in ipairs { v.a or false, v.b or false } do
        if e then local x = endpoint(e) if not seen[x] then seen[x] = true L[#L + 1] = x end end
      end
    end
  end
  table.sort(L)
  return L
end
return A
