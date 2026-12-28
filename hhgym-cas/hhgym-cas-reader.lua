-- hhgym-cas-reader.lua -- gemeinsamer Leser fuer Terme, Gleichungen und Bedingungen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local R = require('hhgym-cas-reader')
--   t = R.parse("2x^2 - sin(x)/3", o)    Baum; bei Fehlern error({ Text }), R.read liefert dann nil, Text
--   f, err = R.compile("2x^2, y+1", "x, y", env)   Lua-Funktion mit den Werten aus env; mehrere Terme mit Komma
--   R.lua(t)                             Baum als Lua-Text;  R.prepare(s): TeX-Schreibweise in Rechenzeichen umsetzen
-- Schreibweise: + - * / ^ und Klammern () [] {}, das Malzeichen darf fehlen: 2x, 3(x+1), x sin(x), (a+b)(a-b); |x|, 30°, 5!;
-- sin x, sin^2(x); TeX: \frac{1}{2}, \sqrt{2}, \sqrt[3]{x}, \cdot, \left( \right), \pi; wie in Lua: // %, Vergleiche
-- (= == ~= != < <= > >= und \neq \le \leq \ge \geq), and or not.
-- o.known(name)      "fun", "value" oder nil. Von einem Wort zaehlt der laengste bekannte Anfang: xsin(x) = x*sin(x).
--                    Ohne known gelten R.functions und R.constants.
-- o.letters = true   unbekannte Buchstaben sind Variablen (auch x_1, x_{12}, griechische Namen)
-- o.exponent = true  2e5 ist eine Zahl
-- Knoten: { op = "num", s = Text }, { op = "name", name = }, { op = "call", name =, args = {..} },
--   { op = "neg" | "not" | "deg", a = }, { op = "add" | "sub" | "mul" | "div" | "pow" | "idiv" | "mod" | "and" | "or", a =, b = },
--   { op = "cmp", rel = "==" | "~=" | "<" | "<=" | ">" | ">=", a =, b = }; mul hat implicit = true ohne Malzeichen
local R = {}
local S = require("hhgym-cas-text")

local function set(s) local t = {} for w in s:gmatch("%S+") do t[w] = true end return t end
R.functions = set [[sin cos tan cot sec csc asin acos atan acot asec acsc arcsin arccos arctan arccot arcsec arccsc sinh cosh tanh
  exp sqrt cbrt root abs log ln lg lb factorial max min]]
R.constants = set "pi e"
local greek = set [[alpha beta gamma delta epsilon varepsilon zeta eta theta vartheta iota kappa lambda mu nu xi rho sigma tau phi varphi
  chi psi omega Gamma Delta Theta Lambda Xi Sigma Phi Psi Omega]]

function R.prepare(s)
  s = S.stripbraces(s):gsub("%$", ""):gsub("\\cplxi%s*", "i "):gsub("\\mathrm%s*{([^{}]*)}", " %1 "):gsub("\\left%f[%A]", ""):gsub("\\right%f[%A]", "")
  s = s:gsub("%^%s*{%s*\\circ%s*}", "°"):gsub("%^%s*\\circ", "°"):gsub("\\degree%f[%A]", "°")
  s = s:gsub("\\cdot%f[%A]", "*"):gsub("\\times%f[%A]", "*"):gsub("\\[,;:! ]", " "):gsub("−", "-"):gsub("·", "*")
  if s:find("\\", 1, true) then
    for _ = 1, 6 do
      s = s:gsub("\\[dt]?frac%s*(%b{})%s*(%b{})", function(a, b) return "((" .. a:sub(2, -2) .. ")/(" .. b:sub(2, -2) .. "))" end)
      s = s:gsub("\\sqrt%s*(%b[])%s*(%b{})", function(n, a) return " root((" .. a:sub(2, -2) .. ")," .. n:sub(2, -2) .. ")" end)
    end
    s = s:gsub("\\neq?%f[%A]", "~="):gsub("\\leq?%f[%A]", "<="):gsub("\\geq?%f[%A]", ">=")
  end
  s = s:gsub("≤", "<="):gsub("≥", ">="):gsub("≠", "~="):gsub("π", " pi ")
  s = s:gsub("_%s*{(%w+)}", "_%1")
  return (s:gsub("\\(%a+)", " %1"):gsub("{", "("):gsub("}", ")"))
end

local relations = { "==", "~=", "!=", "<=", ">=", "<", ">", "=" }
local keywords = { ["and"] = true, ["or"] = true, ["not"] = true }
local function standard(w) return R.functions[w] and "fun" or R.constants[w] and "value" or nil end

function R.parse(src, o)
  o = o or {}
  local known = o.known or standard
  local s = R.prepare(tostring(src or ""))
  local p, bars = 1, 0
  local function fail(m) error({ m }, 0) end
  local function peek() p = s:find("%S", p) or #s + 1 return s:sub(p, p) end
  local function unexpected() fail("'" .. s:sub(p, p + 7) .. "' ist hier unerwartet") end
  local condition, sum, unary, power
  local function keyword(w)
    peek()
    if s:match("^%a+", p) == w and not s:find("^[%w_]", p + #w) then p = p + #w return true end
  end
  local function close(c)
    local d = peek()
    if d ~= ")" and d ~= "]" then fail("schliessende Klammer fehlt") end
    p = p + 1
    return c
  end
  -- laengster bekannter Anfang des Wortes ab p
  local function word()
    local w = s:match("^[%a_][%w_%.]*", p)
    if not w or keywords[w:match("^%a*")] then return nil end
    local full = w
    while #w > 0 do
      local k = known(w, full)
      if k then return w, k end
      if o.letters and #w > 1 and greek[w:match("^%a+")] and w:find("^%a+$") or w:find("^%a_%w+$") and o.letters then return w, "variable" end
      w = w:sub(1, -2)
    end
    if o.letters and full:find("^%a") then return full:sub(1, 1), "variable" end
  end
  local function arguments()               -- nach der oeffnenden Klammer
    local L = {}
    if peek() == ")" then p = p + 1 return L end
    repeat
      L[#L + 1] = condition()
      local c = peek()
      if c == "," then p = p + 1 end
    until c ~= ","
    return close(L)
  end
  local function atom()
    local c = peek()
    if c == "" then fail("Angabe endet zu frueh") end
    if c == "(" or c == "[" then p = p + 1 return close(condition()) end
    if c == "|" then
      p, bars = p + 1, bars + 1
      local a = sum()
      if peek() ~= "|" then fail("schliessender Betragsstrich fehlt") end
      p, bars = p + 1, bars - 1
      return { op = "call", name = "abs", args = { a } }
    end
    local d = s:match("^%d+%.?%d*", p) or s:match("^%.%d+", p)
    if d then
      if d:sub(-1) == "." and s:sub(p + #d, p + #d) == "." then d = d:sub(1, -2) end
      p = p + #d
      local e = o.exponent and s:match("^[eE][%+%-]?%d+", p)
      if e then p = p + #e d = d .. e end
      return { op = "num", s = d }
    end
    local w, kind = word()
    if not w then
      if c:find("[%a_]") then fail("'" .. s:sub(p, p + 7) .. "' ist unbekannt") end
      unexpected()
    end
    p = p + #w
    if kind ~= "fun" then return { op = "name", name = w } end
    local k
    if peek() == "^" then                  -- sin^2(x)
      p = p + 1
      if peek() == "-" then fail("Hochzahl nach '" .. w .. "' muss positiv sein") end
      k = atom()
    end
    c = peek()
    local L
    if c == "(" then p = p + 1 L = arguments() elseif c == "-" or c == "+" then L = { unary() } else L = { power() } end
    local t = { op = "call", name = w, args = L }
    return k and { op = "pow", a = t, b = k } or t
  end
  function power()
    local a = atom()
    while true do
      local c = peek()
      if c == "!" and s:sub(p + 1, p + 1) ~= "=" then p = p + 1 a = { op = "call", name = "factorial", args = { a } }
      elseif s:sub(p, p + 1) == "°" then p = p + 2 a = { op = "deg", a = a }
      elseif c == "^" then
        p = p + 1
        a = { op = "pow", a = a, b = unary() }
      else return a end
    end
  end
  function unary()
    local c = peek()
    if c == "-" then p = p + 1 return { op = "neg", a = unary() } end
    if c == "+" then p = p + 1 return unary() end
    return power()
  end
  local function product()
    local a = unary()
    while true do
      local c = peek()
      if c == "*" then p = p + 1 a = { op = "mul", a = a, b = unary() }
      elseif c == "/" then
        local whole = s:sub(p + 1, p + 1) == "/"
        p = p + (whole and 2 or 1)
        a = { op = whole and "idiv" or "div", a = a, b = unary() }
      elseif c == "%" then p = p + 1 a = { op = "mod", a = a, b = unary() }
      elseif c == "(" or c == "[" or c == "|" and bars == 0 or c:find("[%d%.%a_]") and not keywords[s:match("^%a*", p)] then
        a = { op = "mul", a = a, b = power(), implicit = true }
      else return a end
    end
  end
  function sum()
    local a = product()
    while true do
      local c = peek()
      if c ~= "+" and c ~= "-" then return a end
      p = p + 1
      a = { op = c == "+" and "add" or "sub", a = a, b = product() }
    end
  end
  local function comparison()
    if keyword("not") then return { op = "not", a = comparison() } end
    local a, r = sum(), nil
    while true do
      peek()
      local rel
      for _, x in ipairs(relations) do if s:sub(p, p + #x - 1) == x then rel = x break end end
      if not rel then return r or a end
      p = p + #rel
      local b = sum()
      local t = { op = "cmp", rel = rel == "=" and "==" or rel == "!=" and "~=" or rel, a = a, b = b }
      r = r and { op = "and", a = r, b = t } or t           -- 0 < x < 1
      a = b
    end
  end
  local function conjunction()
    local a = comparison()
    while keyword("and") do a = { op = "and", a = a, b = comparison() } end
    return a
  end
  function condition()
    local a = conjunction()
    while keyword("or") do a = { op = "or", a = a, b = conjunction() } end
    return a
  end
  local L = {}
  repeat
    L[#L + 1] = condition()
    local c = peek()
    if c == "," and o.list then p = p + 1 end
  until not (c == "," and o.list)
  if peek() ~= "" then unexpected() end
  return o.list and L or L[1]
end
function R.read(src, o)
  local ok, t = pcall(R.parse, src, o)
  if ok then return t end
  if type(t) ~= "table" then error(t, 0) end
  return nil, t[1]
end

------------------------------------------------------------------------
-- Uebersetzen nach Lua
------------------------------------------------------------------------
local signs = { add = "+", sub = "-", mul = "*", div = "/", pow = "^", idiv = "//", mod = "%", ["and"] = " and ", ["or"] = " or " }
function R.lua(t, degree)
  local function go(t)
    local o = t.op
    if o == "num" then return t.s end
    if o == "name" then return t.name end
    if o == "neg" then return "(-" .. go(t.a) .. ")" end
    if o == "not" then return "(not " .. go(t.a) .. ")" end
    if o == "deg" then return degree and go(t.a) or "(" .. go(t.a) .. "*" .. ("%.17g"):format(math.pi / 180) .. ")" end
    if o == "call" then
      local L = {}
      for i, a in ipairs(t.args) do L[i] = go(a) end
      return t.name .. "(" .. table.concat(L, ",") .. ")"
    end
    return "(" .. go(t.a) .. (signs[o] or t.rel) .. go(t.b) .. ")"
  end
  return go(t)
end
local literals = { ["true"] = "value", ["false"] = "value", ["nil"] = "value" }
-- args: "x, y" oder "" ; env: Tabelle mit Zahlen und Funktionen, sin(90) = 1 dort heisst: Winkel in Grad
function R.compile(src, args, env)
  local own = {}
  for w in (args or ""):gmatch("[%w_]+") do own[w] = "value" end
  -- zusammengeschriebene Namen wie at = a*t nur, wenn es Veraenderliche gibt; Funktionsnamen nur ganz
  local function known(w, full)
    if w ~= full and next(own) == nil then return nil end
    if own[w] or literals[w] then return "value" end
    local v = env
    for part in w:gmatch("[^%.]+") do
      if type(v) ~= "table" then return nil end
      v = v[part]
    end
    if v == nil or w:find("%.$") or w:find("..", 1, true) then return nil end
    if type(v) ~= "function" and not (type(v) == "table" and (getmetatable(v) or {}).__call) then return "value" end
    return (w == full or full:find("^[%d_]", #w + 1)) and "fun" or nil
  end
  local L, err = R.read(src, { known = known, exponent = true, list = true })
  if not L then return nil, err end
  local sine = type(env.sin) == "function" and env.sin(90)
  local degree = type(sine) == "number" and math.abs(sine - 1) < 1e-9
  for i, t in ipairs(L) do L[i] = R.lua(t, degree) end
  local head = args and args ~= "" and "local " .. args .. " = ... " or ""
  local f, bad = load(head .. "return " .. table.concat(L, ","), "Ausdruck", "t", env)
  return f, bad
end
return R
