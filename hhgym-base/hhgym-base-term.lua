-- hhgym-base-term.lua -- Funktionsterme lesen, auswerten, ableiten und als Formel setzen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local M = require('hhgym-base-term')
--   t, err = M.parse("2x^2-sin(x)/3")   Term mit der Variablen x; M.parse(s, "t") mit t
--   f = M.compile(t)                    f(x) -> Zahl (auch inf oder nan), Winkel im Bogenmass
--   M.diff(t)                           Ableitung, vereinfacht
--   Zwei Variablen: M.parse(s, "x", "y"), M.compile(t)(x, y), M.partial(t, "x") oder "y"
--   M.tex(t, {lang="de", var="x_n"})    Formel; var ersetzt die Variable (var2 die zweite);
--                                       dot = true setzt jedes Malzeichen (zum Einsetzen von Zahlen)
--   M.sub(t, u)                         Differenz zweier Terme
--   M.poly(t)                           Koeffizienten {a0, a1, ...} als Brueche aus
--                                       hhgym-base-rational, nil bei anderen Funktionen
--   M.frompoly({a0, a1, ...})           Term zu Koeffizienten
-- Schreibweise: + - * / ^ und Klammern, das Malzeichen darf fehlen (2x, 3(x+1), x sin(x));
-- Funktionen: sin cos tan asin acos atan sinh cosh tanh exp ln log (= ln) lg sqrt cbrt abs;
-- Zahlen pi und e.
local M = {}
local K = require("hhgym-base")
local Q = require("hhgym-base-rational")
local floor, abs = math.floor, math.abs

local funs = { "asin", "acos", "atan", "arcsin", "arccos", "arctan", "sinh", "cosh", "tanh", "sin", "cos", "tan", "exp", "sqrt", "cbrt", "abs",
  "log", "ln", "lg" }
table.sort(funs, function(a, b) return #a > #b end)
local alias = { arcsin = "asin", arccos = "acos", arctan = "atan", log = "ln" }

------------------------------------------------------------------------
-- Knoten mit Vereinfachung
------------------------------------------------------------------------
local function num(v)
  if v == floor(v) and abs(v) < 2 ^ 53 then v = math.tointeger(v) or v end
  return { op = "num", v = v }
end
local X, Y = { op = "var", name = "x" }, { op = "var", name = "y" }
M.num, M.var = num, X
local function is(a, v) return a.op == "num" and a.v == v end
local function isnum(a) return a.op == "num" end
local add, sub, mul, div, pow, neg
local function named(t)           -- sin(x), ln(x)^2
  if t.op == "pow" then return named(t.a) end
  return t.op == "fun" and t.name ~= "sqrt" and t.name ~= "cbrt"
end
local function clean(x) return tonumber(string.format("%.14g", x)) end       -- 0.1*3 = 0.3
function neg(a)
  if isnum(a) then return num(-a.v) end
  if a.op == "neg" then return a.a end
  if a.op == "mul" and isnum(a.a) then return mul(num(-a.a.v), a.b) end
  return { op = "neg", a = a }
end
function add(a, b)
  if is(a, 0) then return b end
  if is(b, 0) then return a end
  if isnum(a) and isnum(b) then return num(clean(a.v + b.v)) end
  if b.op == "neg" then return sub(a, b.a) end
  if isnum(b) and b.v < 0 then return sub(a, num(-b.v)) end
  if b.op == "mul" and isnum(b.a) and b.a.v < 0 then return sub(a, mul(num(-b.a.v), b.b)) end
  return { op = "add", a = a, b = b }
end
function sub(a, b)
  if is(b, 0) then return a end
  if is(a, 0) then return neg(b) end
  if isnum(a) and isnum(b) then return num(clean(a.v - b.v)) end
  if b.op == "neg" then return add(a, b.a) end
  if isnum(b) and b.v < 0 then return add(a, num(-b.v)) end
  if b.op == "mul" and isnum(b.a) and b.a.v < 0 then return add(a, mul(num(-b.a.v), b.b)) end
  return { op = "sub", a = a, b = b }
end
function mul(a, b)
  if is(a, 0) or is(b, 0) then return num(0) end
  if is(a, 1) then return b end
  if is(b, 1) then return a end
  if isnum(a) and isnum(b) then return num(clean(a.v * b.v)) end
  if isnum(b) then return mul(b, a) end
  if a.op == "neg" then return neg(mul(a.a, b)) end
  if b.op == "neg" then return neg(mul(a, b.a)) end
  if is(a, -1) then return neg(b) end
  if isnum(a) then
    if b.op == "mul" and isnum(b.a) then return mul(num(clean(a.v * b.a.v)), b.b) end
    if b.op == "div" and isnum(b.a) then return div(num(clean(a.v * b.a.v)), b.b) end
    if b.op == "div" and isnum(b.b) then return div(mul(a, b.a), b.b) end
  else
    if b.op == "mul" and isnum(b.a) then return mul(b.a, mul(a, b.b)) end
    if a.op == "mul" and isnum(a.a) then return mul(a.a, mul(a.b, b)) end
    if a.op == "div" and is(a.a, 1) then return div(b, a.b) end
    if b.op == "div" and is(b.a, 1) then return div(a, b.b) end
    if named(a) and (b.op == "var" or b.op == "pow" and b.a.op == "var") then a, b = b, a end     -- x cos(x)
  end
  return { op = "mul", a = a, b = b }
end
function div(a, b)
  if is(a, 0) and not is(b, 0) then return num(0) end
  if is(b, 1) then return a end
  if a.op == "var" and a == b then return num(1) end
  if a.op == "neg" then return neg(div(a.a, b)) end
  if isnum(b) and b.v < 0 then return neg(div(a, num(-b.v))) end
  if isnum(a) and a.v < 0 then return neg(div(num(-a.v), b)) end
  if isnum(b) and math.type(b.v) == "integer" and b.v ~= 0 then
    if isnum(a) and math.type(a.v) == "integer" then
      local g = Q.gcd(a.v, b.v)
      if g > 1 then return div(num(a.v // g), num(b.v // g)) end
    elseif a.op == "mul" and isnum(a.a) and math.type(a.a.v) == "integer" then
      local g = Q.gcd(a.a.v, b.v)
      if g > 1 then return div(mul(num(a.a.v // g), a.b), num(b.v // g)) end
    end
  end
  return { op = "div", a = a, b = b }
end
function pow(a, b)
  if is(b, 0) then return num(1) end
  if is(b, 1) then return a end
  if is(a, 1) then return a end
  return { op = "pow", a = a, b = b }
end
local function fun(name, a) return { op = "fun", name = name, a = a } end

------------------------------------------------------------------------
-- Lesen
------------------------------------------------------------------------
function M.parse(src, var, var2)
  var = var or "x"
  local s = K.stripbraces(tostring(src or ""))
  local p = 1
  local function fail(msg) error({ msg }, 0) end
  local function skip() p = s:find("%S", p) or #s + 1 end
  local function peek() skip() return s:sub(p, p) end
  local expr
  local function word()                      -- Funktion, Zahl pi/e oder Variable ab p
    skip()
    for _, f in ipairs(funs) do if s:sub(p, p + #f - 1) == f then return "fun", f end end
    if s:sub(p, p + #var - 1) == var then return "var", var end
    if var2 and s:sub(p, p + #var2 - 1) == var2 then return "var2", var2 end
    if s:sub(p, p + 1) == "pi" then return "const", "pi" end
    if s:sub(p, p) == "e" then return "const", "e" end
  end
  local power, unary
  local function atom()
    local c = peek()
    if c == "" then fail("Term endet zu frueh") end
    if c == "(" or c == "[" or c == "{" then
      p = p + 1
      local t = expr()
      local d = peek()
      if d ~= ")" and d ~= "]" and d ~= "}" then fail("schliessende Klammer fehlt") end
      p = p + 1
      return t
    end
    local d = s:match("^%d+%.?%d*", p) or s:match("^%.%d+", p)
    if d then p = p + #d return num(tonumber(d)) end
    local kind, w = word()
    if not kind then fail("'" .. s:sub(p, p + 7) .. "' ist unbekannt") end
    p = p + #w
    if kind == "var" then return X end
    if kind == "var2" then return Y end
    if kind == "const" then return { op = "const", name = w } end
    local k
    if peek() == "^" then                    -- sin^2(x)
      p = p + 1
      k = peek() == "-" and fail("Hochzahl nach '" .. w .. "' muss positiv sein") or atom()
    end
    local a = peek() == "(" and atom() or power()
    local f = fun(alias[w] or w, a)
    return k and pow(f, k) or f
  end
  function power()
    local a = atom()
    if peek() == "^" then
      p = p + 1
      return pow(a, unary())
    end
    return a
  end
  function unary()
    local c = peek()
    if c == "-" then p = p + 1 return neg(unary()) end
    if c == "+" then p = p + 1 return unary() end
    return power()
  end
  local function product()
    local a = unary()
    while true do
      local c = peek()
      if c == "*" then p = p + 1; a = { "mul", a, unary() }
      elseif c == "/" then p = p + 1; a = { "div", a, unary() }
      elseif c == "(" or c:find("[%d%.%a]") then a = { "mul", a, power() }
      else return a end
      -- die Schreibweise bleibt erhalten: nur Zahlen vorn werden zusammengefasst
      local l, r = a[2], a[3]
      if a[1] == "mul" then
        if is(l, 1) or is(r, 1) or isnum(l) and isnum(r) or l.op == "neg" then a = mul(l, r) else a = { op = "mul", a = l, b = r } end
      else
        if is(r, 0) then fail("Division durch 0") end
        a = l.op == "neg" and neg({ op = "div", a = l.a, b = r }) or { op = "div", a = l, b = r }
      end
    end
  end
  function expr()
    local a = product()
    while true do
      local c = peek()
      if c == "+" then p = p + 1; a = add(a, product())
      elseif c == "-" then p = p + 1; a = sub(a, product())
      else return a end
    end
  end
  local ok, t = pcall(function()
    local t = expr()
    if peek() ~= "" then fail("'" .. s:sub(p, p + 7) .. "' ist hier unerwartet") end
    return t
  end)
  if ok then return t end
  return nil, "Term '" .. s .. "': " .. (type(t) == "table" and t[1] or tostring(t))
end

------------------------------------------------------------------------
-- Auswerten
------------------------------------------------------------------------
local E = {
  sin = math.sin, cos = math.cos, tan = math.tan, asin = math.asin, acos = math.acos, atan = math.atan,
  sinh = function(x) return (math.exp(x) - math.exp(-x)) / 2 end, cosh = function(x) return (math.exp(x) + math.exp(-x)) / 2 end,
  tanh = function(x) if abs(x) > 20 then return x > 0 and 1 or -1 end local a, b = math.exp(x), math.exp(-x) return (a - b) / (a + b) end,
  exp = math.exp, sqrt = math.sqrt, abs = abs, ln = math.log, lg = function(x) return math.log(x, 10) end,
  cbrt = function(x) return x < 0 and -(-x) ^ (1 / 3) or x ^ (1 / 3) end }
local const = { pi = math.pi, e = math.exp(1) }
function M.compile(t)
  local o = t.op
  if o == "num" then local v = t.v + 0.0 return function() return v end end
  if o == "var" then
    if t == Y then return function(_, y) return y end end
    return function(x) return x end
  end
  if o == "const" then local v = const[t.name] return function() return v end end
  if o == "neg" then local a = M.compile(t.a) return function(x, y) return -a(x, y) end end
  if o == "fun" then local f, a = E[t.name], M.compile(t.a) return function(x, y) return f(a(x, y)) end end
  local a, b = M.compile(t.a), M.compile(t.b)
  if o == "add" then return function(x, y) return a(x, y) + b(x, y) end end
  if o == "sub" then return function(x, y) return a(x, y) - b(x, y) end end
  if o == "mul" then return function(x, y) return a(x, y) * b(x, y) end end
  if o == "div" then return function(x, y) return a(x, y) / b(x, y) end end
  return function(x, y) return a(x, y) ^ b(x, y) end
end

------------------------------------------------------------------------
-- Ableiten
------------------------------------------------------------------------
local wrt = nil                            -- partielle Ableitung: nur diese Variable zaehlt
local function constant(t)
  if t.op == "var" then return wrt ~= nil and t ~= wrt end
  return (not t.a or constant(t.a)) and (not t.b or constant(t.b))
end
M.constant = constant
local two, one = num(2), num(1)
local D = {
  sin = function(a) return fun("cos", a) end, cos = function(a) return neg(fun("sin", a)) end,
  tan = function(a) return div(one, pow(fun("cos", a), two)) end,
  asin = function(a) return div(one, fun("sqrt", sub(one, pow(a, two)))) end,
  acos = function(a) return neg(div(one, fun("sqrt", sub(one, pow(a, two))))) end,
  atan = function(a) return div(one, add(pow(a, two), one)) end,
  sinh = function(a) return fun("cosh", a) end, cosh = function(a) return fun("sinh", a) end,
  tanh = function(a) return div(one, pow(fun("cosh", a), two)) end,
  exp = function(a) return fun("exp", a) end, ln = function(a) return div(one, a) end,
  lg = function(a) return div(one, mul(a, fun("ln", num(10)))) end,
  sqrt = function(a) return div(one, mul(two, fun("sqrt", a))) end,
  cbrt = function(a) return div(one, mul(num(3), pow(fun("cbrt", a), two))) end,
  abs = function(a) return div(a, fun("abs", a)) end }
local diff
function diff(t)
  local o = t.op
  if constant(t) then return num(0) end
  if o == "var" then return one end
  if o == "neg" then return neg(diff(t.a)) end
  if o == "add" then return add(diff(t.a), diff(t.b)) end
  if o == "sub" then return sub(diff(t.a), diff(t.b)) end
  if o == "mul" then return add(mul(diff(t.a), t.b), mul(t.a, diff(t.b))) end
  if o == "div" then
    if constant(t.b) then return div(diff(t.a), t.b) end
    if constant(t.a) then return neg(div(mul(t.a, diff(t.b)), pow(t.b, two))) end
    return div(sub(mul(diff(t.a), t.b), mul(t.a, diff(t.b))), pow(t.b, two))
  end
  if o == "fun" then return mul(diff(t.a), D[t.name](t.a)) end
  if constant(t.b) then return mul(mul(t.b, pow(t.a, sub(t.b, one))), diff(t.a)) end
  if t.a.op == "const" and t.a.name == "e" then return mul(diff(t.b), t) end
  if constant(t.a) then return mul(mul(fun("ln", t.a), t), diff(t.b)) end
  return mul(t, add(mul(diff(t.b), fun("ln", t.a)), div(mul(t.b, diff(t.a)), t.a)))
end
function M.partial(t, v)
  wrt = v == "y" and Y or X
  local d = diff(t)
  wrt = nil
  return d
end
M.sub = sub
-- bei Polynomen auch ausmultipliziert, wenn das kuerzer ist
function M.diff(t)
  local d = diff(t)
  local p = M.poly(t)
  if not p then return d end
  local c = { Q.new(0) }
  for i = 2, #p do c[i - 1] = p[i] * (i - 1) end
  local e = M.frompoly(c)
  return #M.tex(e) < #M.tex(d) and e or d
end

------------------------------------------------------------------------
-- Formel
------------------------------------------------------------------------
local names = { asin = "\\arcsin", acos = "\\arccos", atan = "\\arctan", sin = "\\sin", cos = "\\cos", tan = "\\tan", sinh = "\\sinh",
  cosh = "\\cosh", tanh = "\\tanh", ln = "\\ln", lg = "\\lg" }
local function paren(s) return s:find("\\frac", 1, true) and "\\left(" .. s .. "\\right)" or "(" .. s .. ")" end
-- Rang: 1 Summe, 2 Produkt, 3 Potenz, 4 Klammer unnoetig
function M.tex(t, o)
  o = o or {}
  local var = o.var or "x"
  local comma = o.lang == "en" and "." or "{,}"
  local function number(v) return (string.format("%.12g", v):gsub("%.", function() return comma end)) end
  local go
  local function wrap(a, rank)
    local s, r = go(a)
    return r < rank and paren(s) or s
  end
  function go(a)
    local op = a.op
    if op == "num" then return number(a.v), a.v < 0 and 1 or 4 end
    if op == "var" then return a == Y and (o.var2 or "y") or var, 4 end
    if op == "const" then return a.name == "pi" and "\\pi" or "\\mathrm{e}", 4 end
    if op == "neg" then return "-" .. wrap(a.a, 2), 1 end
    if op == "add" then return wrap(a.a, 1) .. "+" .. wrap(a.b, a.b.op == "neg" and 2 or 1), 1 end
    if op == "sub" then return wrap(a.a, 1) .. "-" .. wrap(a.b, 2), 1 end
    if op == "div" then return "\\frac{" .. go(a.a) .. "}{" .. go(a.b) .. "}", 2.5 end
    if op == "mul" then
      local minus = isnum(a.a) and a.a.v < 0
      local l, r = minus and "-" .. number(-a.a.v) or wrap(a.a, 2), wrap(a.b, 2)
      local first = a.b
      while first.op == "mul" or first.op == "pow" and first.a.op ~= "fun" do first = first.a end
      local sep = o.dot and "\\cdot " or ""
      if first.op == "num" or first.op == "div" or a.a.op == "div" and a.b.op == "div" then sep = "\\cdot " end
      return l .. sep .. r, minus and 1 or 2
    end
    if op == "pow" then
      local e = go(a.b)
      if a.a.op == "fun" and names[a.a.name] then return names[a.a.name] .. "^{" .. e .. "}" .. paren((go(a.a.a))), 3 end
      local b = a.a.op == "num" and a.a.v >= 0 and number(a.a.v) or wrap(a.a, 4)
      return b .. "^{" .. e .. "}", 3
    end
    if a.name == "exp" then return "\\mathrm{e}^{" .. go(a.a) .. "}", 3 end
    if a.name == "sqrt" then return "\\sqrt{" .. go(a.a) .. "}", 4 end
    if a.name == "cbrt" then return "\\sqrt[3]{" .. go(a.a) .. "}", 4 end
    if a.name == "abs" then return "\\left|" .. go(a.a) .. "\\right|", 4 end
    return names[a.name] .. paren((go(a.a))), 3
  end
  return (go(t))
end

------------------------------------------------------------------------
-- Polynome
------------------------------------------------------------------------
local function trimmed(c)
  while #c > 1 and Q.iszero(c[#c]) do c[#c] = nil end
  return c
end
function M.poly(t)
  local o = t.op
  if o == "num" then
    local v = Q.parse(string.format("%.15g", t.v))
    return { v or Q.float(t.v) }
  end
  if o == "var" then
    if t == Y then return nil end
    return { Q.new(0), Q.new(1) }
  end
  if o == "const" then return { Q.float(const[t.name]) } end
  if o == "fun" then return constant(t) and { Q.float(M.compile(t)(0)) } or nil end
  local a = M.poly(t.a)
  if not a then return nil end
  if o == "neg" then for i, c in ipairs(a) do a[i] = -c end return a end
  local b = M.poly(t.b)
  if not b then return nil end
  local r = {}
  if o == "add" or o == "sub" then
    for i = 1, math.max(#a, #b) do
      local u, v = a[i] or Q.new(0), b[i] or Q.new(0)
      r[i] = o == "add" and u + v or u - v
    end
    return trimmed(r)
  end
  local function times(p, q)
    local s = {}
    for i = 1, #p + #q - 1 do s[i] = Q.new(0) end
    for i, u in ipairs(p) do for j, v in ipairs(q) do s[i + j - 1] = s[i + j - 1] + u * v end end
    return trimmed(s)
  end
  if o == "mul" then return times(a, b) end
  if #b > 1 then return nil end
  if o == "div" then
    if Q.iszero(b[1]) then return nil end
    for i, c in ipairs(a) do a[i] = c / b[1] end
    return a
  end
  local n = Q.exact(b[1]) and b[1].d == 1 and b[1].n
  if not n or n < 0 or n * (#a - 1) > 60 then return #a == 1 and { Q.float(M.compile(t)(0)) } or nil end
  r = { Q.new(1) }
  for _ = 1, n do r = times(r, a) end
  return r
end
function M.frompoly(c)
  local t = num(0)
  for i = #c, 1, -1 do
    local q = c[i]
    if not Q.iszero(q) then
      local x = pow(X, num(i - 1))
      local u
      if Q.exact(q) and q.d ~= 1 and (function()        -- kein endlicher Dezimalbruch
          local d = q.d
          while d % 2 == 0 do d = d // 2 end
          while d % 5 == 0 do d = d // 5 end
          return d ~= 1 end)() then
        local f = div(num(abs(q.n)), num(q.d))
        u = i == 1 and f or { op = "mul", a = f, b = x }
        t = q.n < 0 and (is(t, 0) and neg(u) or sub(t, u)) or add(t, u)
      else t = add(t, mul(num(clean(Q.value(q))), x)) end
    end
  end
  return t
end
return M
