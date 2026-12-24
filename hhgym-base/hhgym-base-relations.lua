-- hhgym-base-relations.lua -- Relationen, Abbildungen, Ordnungen, Intervalle
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local M = require('hhgym-base-relations')
--   Eine Relation zwischen den Listen A und B ist r[i][j] = true, wenn A[i] zu B[j]
--   in Relation steht (immer alle Zeilen vorhanden).
--   r, err = M.read(str, A, B)   Paare "1->a, 2->{b,c}, (3,a)" oder Regel "x < y",
--                                "x teilt y", "x^2 = y", "f(x) = x^2" bzw. "y = x^2"
--   M.properties(r, n)           {reflexive=, irreflexive=, symmetric=, antisymmetric=,
--                                asymmetric=, transitive=, total=, equivalence=, order=}
--   M.closure(r, n, art)         reflexive|symmetric|transitive|equivalence|order -> neue Relation
--   M.classes(r, n)              Aequivalenzklassen { {i, ..}, .. }
--   M.mapping(r, n, m)           {lefttotal=, unique=, mapping=, injective=, surjective=,
--                                bijective=}; Eigenschaften injective.. nur bei Abbildungen
--   M.compose(r, s, n, m, k), M.inverse(r, n, m)
--   M.hasse(r, n)                Nachbarpaare einer Ordnung (transitive Reduktion), Stufen
--   Intervalle: I, err = M.interval("[-2,3) \\cup {5}") -> {cells}; L = M.line({I1, I2, ..})
--               M.combine(L, f) -> Stuecke { {a=, b=, ca=, cb=}, .. } (ca, cb: Rand gehoert dazu)
local M = {}
local K = require("hhgym-base")
local trim, abs, huge = K.trim, math.abs, math.huge

------------------------------------------------------------------------
-- 1. Lesen
------------------------------------------------------------------------
local function index(L, e)
  for i, x in ipairs(L) do if x == e then return i end end
  local v = K.eval(e)
  if v then for i, x in ipairs(L) do local w = K.eval(x) if w and abs(w - v) < 1e-9 then return i end end end
end
local function empty(n) local r = {} for i = 1, n do r[i] = {} end return r end
M.empty = empty

local function divides(a, b) return a ~= 0 and b % a == 0 or a == 0 and b == 0 end
local env = K.mathenv("deg", { teilt = divides, divides = divides,
  gcd = function(a, b) a, b = abs(a), abs(b) while b > 0 do a, b = b, a % b end return a end,
  mod = function(a, b) return a % b end })
env.ggT = env.gcd
-- Regel in Lua uebersetzen: Zeichen der Mathematik, einfaches =, "teilt", "mod"
function M.rule(s)
  s = " " .. s .. " "
  for k, v in pairs({ ["\\le"] = "<=", ["\\leq"] = "<=", ["\\ge"] = ">=", ["\\geq"] = ">=", ["\\neq"] = "~=", ["\\ne"] = "~=",
    ["\\cdot"] = "*", ["\\mid"] = " divides ", ["\\land"] = " and ", ["\\lor"] = " or ", ["\\neg"] = " not " }) do
    s = s:gsub(k:gsub("%p", "%%%0") .. "(%A)", function(c) return v .. c end)
  end
  for k, v in pairs({ ["≤"] = "<=", ["≥"] = ">=", ["≠"] = "~=", ["∣"] = " divides ", ["·"] = "*", ["!="] = "~=" }) do s = s:gsub(k, v) end
  s = s:gsub("%f[%a]und%f[%A]", "and"):gsub("%f[%a]oder%f[%A]", "or"):gsub("%f[%a]nicht%f[%A]", "not")
  -- a = b mod 3
  s = s:gsub("([^=~<>]+)=+([^=]-)%f[%a]mod%f[%A]%s*(%d+)", function(a, b, m) return "((" .. a .. ")-(" .. b .. "))%" .. m .. "==0 " end)
  s = s:gsub("([^=~<>])=([^=])", "%1==%2")
  s = s:gsub("(%b())%s*%f[%a]divides%f[%A]%s*(%b())", "divides(%1,%2)"):gsub("(%b())%s*%f[%a]teilt%f[%A]%s*(%b())", "divides(%1,%2)")
  s = s:gsub("([%w%.]+)%s+divides%s+([%w%.]+)", "divides(%1,%2)"):gsub("([%w%.]+)%s+teilt%s+([%w%.]+)", "divides(%1,%2)")
  return s
end

local function pairlist(str)
  local L = {}
  for _, it in ipairs(K.splittop(str)) do
    it = trim(it)
    if it ~= "" then
      local a, b = it:match("^(.-)%s*%->%s*(.*)$")
      if not a then a, b = it:match("^(.-)%s*\\to%s*(.*)$") end
      if not a then a, b = it:match("^(.-)%s*\\mapsto%s*(.*)$") end
      if not a and it:match("^%b()$") then
        local p = K.splittop(it:sub(2, -2))
        if #p == 2 then a, b = p[1], p[2] end
      end
      if not a then return nil end
      a = K.stripbraces(trim(a))
      for _, y in ipairs(b:match("^%b{}$") and K.splittop(b:sub(2, -2)) or { b }) do L[#L + 1] = { a, K.stripbraces(trim(y)) } end
    end
  end
  return L
end
M.pairlist = pairlist

-- rechte Seite einer Abbildungsvorschrift: "x^2", "f(x)=x^2", "y=x^2", "x -> x^2"
function M.formula(str)
  local s = trim(str)
  s = s:match("^%a%s*%(%s*x%s*%)%s*=(.*)$") or s:match("^y%s*=(.*)$") or s:match("^x%s*%->(.*)$") or s:match("^x%s*\\mapsto(.*)$") or s
  if s:find("%f[%a]y%f[%A]") or s:find("[<>=~]") or not s:find("%f[%a]x%f[%A]") and not K.eval(s) then return nil end
  local f = load("local x = ... return " .. M.rule(s), "Regel", "t", env)
  return f, s
end

function M.read(str, A, B)
  local r = empty(#A)
  str = trim(str)
  if str == "" then return r end
  local f = M.formula(str)
  if f then
    for i, a in ipairs(A) do
      local x = K.eval(a)
      if not x then return nil, "'" .. a .. "' ist keine Zahl" end
      local ok, y = pcall(f, x)
      if ok and type(y) == "number" and y == y then
        for j, b in ipairs(B) do local w = K.eval(b) if w and abs(w - y) < 1e-9 then r[i][j] = true end end
      end
    end
    return r
  end
  local P = pairlist(str)
  if P then
    for _, p in ipairs(P) do
      local i, j = index(A, p[1]), index(B, p[2])
      if not i then return nil, "Element '" .. p[1] .. "' unbekannt" end
      if not j then return nil, "Element '" .. p[2] .. "' unbekannt" end
      r[i][j] = true
    end
    return r
  end
  local g = load("local x, y = ... return " .. M.rule(str), "Regel", "t", env)
  if not g then return nil, "Regel '" .. str .. "' nicht lesbar" end
  for i, a in ipairs(A) do
    for j, b in ipairs(B) do
      local ok, v = pcall(g, K.eval(a) or a, K.eval(b) or b)
      if not ok then return nil, "Regel '" .. str .. "' gilt nicht fuer " .. a .. " und " .. b end
      if type(v) ~= "boolean" then return nil, "Regel '" .. str .. "' ergibt nicht wahr oder falsch" end
      if v then r[i][j] = true end
    end
  end
  return r
end

------------------------------------------------------------------------
-- 2. Eigenschaften
------------------------------------------------------------------------
function M.properties(r, n)
  local p = { reflexive = true, irreflexive = true, symmetric = true, antisymmetric = true, transitive = true, total = true }
  for i = 1, n do
    if r[i][i] then p.irreflexive = false else p.reflexive = false end
    for j = 1, n do
      if r[i][j] and not r[j][i] then p.symmetric = false end
      if i ~= j and r[i][j] and r[j][i] then p.antisymmetric = false end
      if not r[i][j] and not r[j][i] then p.total = false end
      if r[i][j] then for k = 1, n do if r[j][k] and not r[i][k] then p.transitive = false end end end
    end
  end
  p.asymmetric = p.antisymmetric and p.irreflexive
  p.equivalence = p.reflexive and p.symmetric and p.transitive
  p.order = p.reflexive and p.antisymmetric and p.transitive
  p.strictorder = p.irreflexive and p.transitive      -- dann auch asymmetrisch
  p.linear = p.order and p.total
  return p
end
function M.closure(r, n, kind)
  local s = empty(n)
  for i = 1, n do for j = 1, n do s[i][j] = r[i][j] end end
  if kind == "reflexive" or kind == "equivalence" or kind == "order" then for i = 1, n do s[i][i] = true end end
  if kind == "symmetric" or kind == "equivalence" then
    for i = 1, n do for j = 1, n do if s[i][j] then s[j][i] = true end end end
  end
  if kind == "transitive" or kind == "equivalence" or kind == "order" then
    for k = 1, n do for i = 1, n do if s[i][k] then for j = 1, n do if s[k][j] then s[i][j] = true end end end end end
  end
  return s
end
function M.classes(r, n)
  local C, seen = {}, {}
  for i = 1, n do
    if not seen[i] then
      local c = {}
      for j = i, n do if r[i][j] then c[#c + 1] = j; seen[j] = true end end
      C[#C + 1] = c
    end
  end
  return C
end
function M.mapping(r, n, m)
  local p = { lefttotal = true, unique = true, injective = true, surjective = true }
  local hits = {}
  for j = 1, m do hits[j] = 0 end
  for i = 1, n do
    local k = 0
    for j = 1, m do if r[i][j] then k = k + 1; hits[j] = hits[j] + 1 end end
    if k == 0 then p.lefttotal = false end
    if k > 1 then p.unique = false end
  end
  for j = 1, m do
    if hits[j] == 0 then p.surjective = false end
    if hits[j] > 1 then p.injective = false end
  end
  p.mapping = p.lefttotal and p.unique
  if not p.mapping then p.injective, p.surjective = false, false end
  p.bijective = p.injective and p.surjective
  p.hits = hits
  return p
end
function M.compose(r, s, n, m, k)
  local t = empty(n)
  for i = 1, n do for j = 1, m do if r[i][j] then for l = 1, k do if s[j][l] then t[i][l] = true end end end end end
  return t
end
function M.inverse(r, n, m)
  local t = empty(m)
  for i = 1, n do for j = 1, m do if r[i][j] then t[j][i] = true end end end
  return t
end
-- transitive Reduktion einer Ordnung und Stufe (laengste Kette von unten)
function M.hasse(r, n)
  local e, level = {}, {}
  local function below(i, j) return i ~= j and r[i][j] end
  for i = 1, n do
    for j = 1, n do
      if below(i, j) then
        local direct = true
        for k = 1, n do if below(i, k) and below(k, j) then direct = false break end end
        if direct then e[#e + 1] = { i, j } end
      end
    end
  end
  local function height(j)
    if level[j] then return level[j] end
    local h = 0
    for i = 1, n do if below(i, j) then h = math.max(h, height(i) + 1) end end
    level[j] = h
    return h
  end
  for j = 1, n do height(j) end
  return e, level
end

------------------------------------------------------------------------
-- 3. Intervalle
------------------------------------------------------------------------
local function bound(s)
  s = trim(s)
  local sign = s:match("^%-") and -1 or 1
  local t = s:gsub("^[%+%-]%s*", "")
  if t == "inf" or t == "\\infty" or t == "oo" or t == "∞" then return sign * huge end
  local x = s:gsub("\\frac%s*(%b{})%s*(%b{})", function(a, b) return "((" .. a:sub(2, -2) .. ")/(" .. b:sub(2, -2) .. "))" end)
    :gsub("\\sqrt%s*(%b{})", function(a) return "sqrt(" .. a:sub(2, -2) .. ")" end):gsub("\\pi", "pi")
  return K.eval(x)
end
-- Vereinigung von Intervallen und Punktmengen lesen; Trenner , ; |
function M.interval(str)
  local parts, i = {}, 1
  str = str:gsub("\\cup", " "):gsub("∪", " "):gsub("\\left", ""):gsub("\\right", ""):gsub("\\{", "{"):gsub("\\}", "}")
  if trim(str) == "R" or str:match("^%s*\\mathbb%s*{?R}?%s*$") then return { { a = -huge, b = huge, ca = false, cb = false } } end
  if str:match("^%s*\\emptyset%s*$") then return {} end
  while true do
    i = str:find("%S", i)
    if not i then break end
    local o = str:sub(i, i)
    if o == "{" then
      local j = select(2, str:find("%b{}", i))
      if not j then return nil, "Klammer fehlt in '" .. str .. "'" end
      for _, e in ipairs(K.splittop(str:sub(i + 1, j - 1))) do
        local x = bound(e)
        if not x then return nil, "'" .. e .. "' ist keine Zahl" end
        parts[#parts + 1] = { a = x, b = x, ca = true, cb = true, ta = trim(e), tb = trim(e) }
      end
      i = j + 1
    elseif o == "[" or o == "(" or o == "]" then
      -- bis zur schliessenden Klammer; innere runde Klammern paarweise
      local depth, j = 0, i + 1
      while j <= #str do
        local c = str:sub(j, j)
        if c == "(" or c == "{" then depth = depth + 1
        elseif depth > 0 and (c == ")" or c == "}") then depth = depth - 1
        elseif depth == 0 and (c == "]" or c == "[" or c == ")") then break end
        j = j + 1
      end
      local c = str:sub(j, j)
      if c == "" then return nil, "Klammer fehlt in '" .. str .. "'" end
      local body = str:sub(i + 1, j - 1)
      local p = K.splittop(body, body:find(";") and ";" or body:find("|") and "|" or ",")
      if #p ~= 2 then return nil, "'" .. str:sub(i, j) .. "' braucht zwei Grenzen" end
      local a, b = bound(p[1]), bound(p[2])
      if not a or not b then return nil, "'" .. trim(a and p[2] or p[1]) .. "' ist keine Zahl" end
      local ca, cb = o == "[" and a > -huge, c == "]" and b < huge
      if a < b or (a == b and ca and cb) then parts[#parts + 1] = { a = a, b = b, ca = ca, cb = cb, ta = trim(p[1]), tb = trim(p[2]) } end
      i = j + 1
    else return nil, "Intervall erwartet statt '" .. str:sub(i) .. "'" end
  end
  return parts
end
-- gemeinsame Stellen aller Intervalle
function M.line(list)
  local L = { list = list, P = {}, text = {} }
  for _, I in ipairs(list) do
    for _, p in ipairs(I) do
      for _, e in ipairs({ { p.a, p.ta }, { p.b, p.tb } }) do
        if abs(e[1]) < huge then
          local known
          for _, x in ipairs(L.P) do if abs(x - e[1]) < 1e-9 then known = x end end
          if not known then L.P[#L.P + 1] = e[1]; L.text[e[1]] = e[2] end
        end
      end
    end
  end
  table.sort(L.P)
  return L
end
local function has(I, x)
  for _, p in ipairs(I) do
    if (x > p.a + 1e-9 or p.ca and abs(x - p.a) <= 1e-9) and (x < p.b - 1e-9 or p.cb and abs(x - p.b) <= 1e-9) then return true end
  end
  return false
end
-- f(code): Bit i-1 gibt an, ob die Stelle in Menge i liegt
function M.combine(L, f)
  local P, n = L.P, #L.P
  local function val(x)
    local c = 0
    for i, I in ipairs(L.list) do if has(I, x) then c = c | (1 << (i - 1)) end end
    return f(c)
  end
  local out, cur = {}, nil
  -- abwechselnd Luecke, Punkt, Luecke, ..
  for k = 0, 2 * n do
    local point = k % 2 == 1
    local q = (k + 1) // 2
    local a = point and P[q] or (q == 0 and -huge or P[q])
    local b = point and P[q] or (P[q + 1] or huge)
    if not point then a = k == 0 and -huge or P[k // 2]; b = P[k // 2 + 1] or huge end
    local x = point and P[q] or n == 0 and 0 or a == -huge and b - 1 or b == huge and a + 1 or (a + b) / 2
    if val(x) then
      if not cur then cur = { a = a, ca = point } end
      cur.b, cur.cb = b, point
    elseif cur then out[#out + 1] = cur; cur = nil end
  end
  if cur then out[#out + 1] = cur end
  return out
end

return M
