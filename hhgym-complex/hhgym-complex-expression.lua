-- hhgym-complex-expression.lua -- Terme mit mehreren Rechnungen (Bibliothek operations) und Terme mit z (geometry)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   T.tree(text, namen, variable) -> Baum oder nil, Meldung
--     { op="num", z= }, { op="var" }, { op="sum", {vorzeichen, k}, .. }, { op="prod", {geteilt, k}, .. },
--     { op="pow", k, n }, { op="fun", name, k } mit conj, re, im, arg, abs
--       von z auch exp, log, sqrt, sin, cos, tan, sinh, cosh, tanh (Bogenmass) und "power" mit n=, text= (gebrochene Hochzahl)
--     Klammern, in denen nur eine Zahl wie 3+4i steht, sind eine Zahl
--   T.treetex(baum, st, werte) -> Formel, Rang, genau   (werte: gespeicherte Zahlen als Wert)
--   T.expression(cmd, baum, m, C)      Bild mit allen Zwischenergebnissen
--   T.expressiontext(baum, m, C)       Rechenweg
-- Bild: cplxExpression; cplxSubtract, cplxMultiply, cplxDivide mit mehreren Zahlen
return function(T)
local K, R, G, Pl, warn = T.K, T.R, T.G, T.Pl, T.warn
local E = T.parts
local pt, angle, length, at, arrow, arc, helper = E.pt, E.angle, E.length, E.at, E.arrow, E.arc, E.helper
local abs, min, max, floor = math.abs, math.min, math.max, math.floor

------------------------------------------------------------------------
-- Lesen
------------------------------------------------------------------------
local plain = { i = 1, j = 1, pi = 1, sqrt = 1, cis = 1, e = 1, exp = 1, cos = 1, sin = 1 }
local funs = { "overline", "conj", "bar", "abs", "arg", "Arg", "Re", "Im", "re", "im" }
local alias = { overline = "conj", bar = "conj", Arg = "arg", Re = "re", Im = "im" }
local cfuns = { "sinh", "cosh", "tanh", "sqrt", "exp", "log", "sin", "cos", "tan", "ln" }   -- Funktionen von z
local calias = { ln = "log" }
local function hasvar(t)
  if t.op == "var" then return true end
  for _, e in ipairs(t) do
    local k = type(e) == "table" and (e.op and e or type(e[2]) == "table" and e[2])
    if k and k.op and hasvar(k) then return true end
  end
  return false
end
T.hasvar = hasvar
local function literal(t)                -- steht in der Klammer nur eine Zahl?
  local s = t:gsub("e%s*%^%s*%b()", "1"):gsub("%a+%s*%b()", function(c) return plain[c:match("^%a+")] and "1" or nil end)
  if s:find("[%(%*%^|]") then return false end
  for w in s:gmatch("%a[%w_']*") do if not plain[w] then return false end end
  return true
end
-- doppelte Vorzeichen, wie sie bei eingesetzten Werten entstehen: z^2+-3 -> z^2-3
function T.signs(s) return (s:gsub("%+%s*%-", "-"):gsub("%-%s*%-", "+")) end
function T.tree(src, names, var)
  local s = tostring(src or ""):gsub("\\[lr]vert%f[%A]", "|"):gsub("\\operatorname%s*{(%a+)}", "%1")
  s = T.signs(G.prepare(s))
  local order = {}
  for n in pairs(names or {}) do if n ~= var then order[#order + 1] = n end end
  if var then order[#order + 1] = var end
  table.sort(order, function(a, b) if #a ~= #b then return #a > #b end return a < b end)
  local p, bars = 1, false
  local function fail(m) error({ m }, 0) end
  local function peek() p = s:find("%S", p) or #s + 1 return s:sub(p, p) end
  local sum, unary
  local function number(t)
    local z, err = G.parse(t, names)
    if not z then fail(err) end
    z.src = t
    return { op = "num", z = z }
  end
  local atom
  -- ab Stelle q ein Argument lesen, das die Variable enthaelt; sonst nil und zurueck
  local function argument(q)
    local p0, b0 = p, bars
    p, bars = q, false
    local ok, k = pcall(atom)
    bars = b0
    if ok and hasvar(k) then return k end
    if not ok and type(k) ~= "table" then error(k, 0) end
    p = p0
  end
  function atom()
    local c = peek()
    if c == "" then fail("Term endet zu frueh") end
    if c == "(" then
      local t = s:match("^%b()", p)
      if not t then fail("schliessende Klammer fehlt") end
      if literal(t:sub(2, -2)) then p = p + #t return number(t) end
      p = p + 1
      local b = bars
      bars = false
      local v = sum()
      bars = b
      if peek() ~= ")" then fail("'" .. s:sub(p, p + 7) .. "' ist hier unerwartet") end
      p = p + 1
      return v
    end
    if c == "|" then
      p = p + 1
      local b = bars
      bars = true
      local v = sum()
      bars = b
      if peek() ~= "|" then fail("schliessender Betragsstrich fehlt") end
      p = p + 1
      return { op = "fun", "abs", v }
    end
    local d = s:match("^%d+%.?%d*", p) or s:match("^%.%d+", p)
    if d then
      local q = p + #d
      local more = s:match("^%s*cis%s*%b()", q) or s:match("^%s*cis%s*%-?[%d%.]+", q) or s:match("^%s*e%s*%^%s*%b()", q)
      if not more then
        local w = s:match("^[ij][%w_']*", q)
        if w and (#w == 1 or w:sub(2) == var or names[w:sub(2)]) and not names[w] then more = w:sub(1, 1) end
      end
      p = q + #(more or "")
      return number(d .. (more or ""))
    end
    if var then
      for _, f in ipairs(cfuns) do
        if s:sub(p, p + #f - 1) == f and not s:sub(p + #f, p + #f):find("%a") then
          local k = argument(p + #f)
          if k then return { op = "fun", calias[f] or f, k } end
        end
      end
      local e = s:match("^e%s*%^", p)
      if e then
        local k = argument(p + #e)
        if k then return { op = "fun", "exp", k } end
      end
    end
    for _, f in ipairs(funs) do
      if s:sub(p, p + #f - 1) == f and not s:sub(p + #f, p + #f):find("%a") then
        p = p + #f
        return { op = "fun", alias[f] or f, atom() }
      end
    end
    for _, n in ipairs(order) do
      if s:sub(p, p + #n - 1) == n then
        p = p + #n
        if n == var then return { op = "var" } end
        local z = T.number(n, names)
        return { op = "num", z = z }
      end
    end
    local t = s:match("^e%s*%^%s*%b()", p) or s:match("^cis%s*%b()", p) or s:match("^sqrt%s*%b()", p) or s:match("^sqrt%s*%d+", p)
      or s:match("^exp%s*%b()", p) or s:match("^cos%s*%b()", p) or s:match("^sin%s*%b()", p) or s:match("^pi", p) or s:match("^[ij]%f[^%a]", p)
      or s:match("^[ij]", p)
    if t then p = p + #t return number(t) end
    fail("'" .. s:sub(p, p + 7) .. "' ist unbekannt")
  end
  local function power()
    local a = atom()
    if peek() == "^" then
      p = p + 1
      peek()
      local t = s:match("^%b()", p) or s:match("^[%+%-]?%d+", p)
      local n = t and math.tointeger(tonumber((t:gsub("[%(%)%s]", ""))))
      if not n and hasvar(a) then                               -- gebrochene Hochzahl: Hauptwert
        t = s:match("^%b()", p) or s:match("^[%+%-]?%d*%.?%d+", p)
        local x, y = (t or ""):gsub("[%(%)%s]", ""):match("^([%+%-]?[%d%.]+)/?([%d%.]*)$")
        x, y = tonumber(x), tonumber(y ~= "" and y or 1)
        if x and y and y ~= 0 then
          p = p + #t
          return { op = "fun", "power", a, n = x / y, num = x, den = y }
        end
      end
      if not n or abs(n) > 200 then fail("Hochzahl muss eine ganze Zahl bis 200 sein") end
      p = p + #t
      return { op = "pow", a, n }
    end
    return a
  end
  function unary()
    if peek() == "-" then p = p + 1 return { op = "sum", { -1, unary() } } end
    if peek() == "+" then p = p + 1 return unary() end
    return power()
  end
  local function product()
    local L = { op = "prod", { false, power() } }
    while true do
      local c = peek()
      if c == "*" or c == "/" then p = p + 1 L[#L + 1] = { c == "/", unary() }
      elseif c == "(" or c:find("[%w%.]") or c == "|" and not bars then L[#L + 1] = { false, power() }
      else return #L > 1 and L or L[1][2] end
    end
  end
  function sum()
    local L = { op = "sum" }
    local sign = 1
    local c = peek()
    if c == "+" or c == "-" then p = p + 1 sign = c == "-" and -1 or 1 end
    while true do
      L[#L + 1] = { sign, product() }
      c = peek()
      if c ~= "+" and c ~= "-" then break end
      sign, p = c == "-" and -1 or 1, p + 1
    end
    return (#L > 1 or L[1][1] < 0) and L or L[1][2]
  end
  local ok, v = pcall(function()
    local v = sum()
    if peek() ~= "" then fail("'" .. s:sub(p, p + 7) .. "' ist hier unerwartet") end
    return v
  end)
  if ok then return v end
  if type(v) ~= "table" then error(v, 0) end
  return nil, "Term '" .. tostring(src) .. "': " .. v[1]
end

------------------------------------------------------------------------
-- Formel. Rang: 1 Summe oder Negatives, 2 Produkt, 3 Bruch, 5 Rest
------------------------------------------------------------------------
local function bracket(s) return s:find("\\frac") and "\\left(" .. s .. "\\right)" or "(" .. s .. ")" end
function T.numbertex(z, st)
  local s, ok = G.tex(z, st)
  local rank = (s:sub(1, 1) == "-" or s:gsub("%b{}", ""):find("[%+%-]")) and 1 or s:find("^\\frac%b{}%b{}$") and 3 or s:find("\\,") and 2 or 5
  return s, rank, ok
end
function T.treetex(t, st, values)
  local good = true
  local tex
  local function wrap(s, r, least) return r < least and bracket(s) or s end
  function tex(k)
    if k.op == "num" then
      if k.z.name and not values then return T.nametex(k.z.name), 5 end
      local s, r, ok = T.numbertex(k.z, st)
      good = good and ok
      if k.new then                                             -- gerade berechnet: Luecke
        if r < 2 then return "\1" .. s .. "\2", r end
        return "\1" .. s .. "\2", r
      end
      return s, r
    elseif k.op == "var" then return st.var or "z", 5
    elseif k.op == "sum" then
      local s = ""
      for i, e in ipairs(k) do
        local u, r = tex(e[2])
        s = s .. (e[1] < 0 and "-" or i > 1 and "+" or "") .. ((i > 1 or e[1] < 0) and wrap(u, r, 2) or u)
      end
      return s, 1
    elseif k.op == "pow" then
      local s, r = tex(k[1])
      return wrap(s, r, 5) .. "^{" .. k[2] .. "}", 4
    elseif k.op == "fun" then
      local s = tex(k[2])
      if k[1] == "conj" then return "\\overline{" .. s .. "}", 5 end
      if k[1] == "abs" then return "\\left|" .. s .. "\\right|", 5 end
      if k[1] == "exp" then return "\\mathrm{e}^{" .. s .. "}", 4 end
      if k[1] == "sqrt" then return "\\sqrt{" .. s .. "}", 5 end
      if k[1] == "power" then
        local u, r = tex(k[2])
        local x = ("%g"):format(k.num)
        if st.lang ~= "en" then x = x:gsub("%.", "{,}") end
        return wrap(u, r, 5) .. "^{" .. (k.den == 1 and x or (x:sub(1, 1) == "-" and "-" or "") .. "\\frac{" .. x:gsub("^%-", "") .. "}{" .. ("%g"):format(k.den) .. "}") .. "}", 4
      end
      if not alias[k[1]] and k[1] ~= "arg" and k[1] ~= "re" and k[1] ~= "im" then return "\\" .. (k[1] == "log" and "ln" or k[1]) .. bracket(s), 4 end
      local f = k[1] == "arg" and "\\arg" or "\\operatorname{" .. (k[1] == "re" and "Re" or "Im") .. "}"
      return f .. bracket(s), 4
    end
    -- Produkt: aufeinanderfolgende Divisionen stehen in einem Nenner
    local cur, rank, last
    local i = 1
    while i <= #k do
      if k[i][1] then
        local den, r, first = tex(k[i][2])
        while k[i + 1] and k[i + 1][1] do
          if not first then den, first = wrap(den, r, 2), true end
          local u, q = tex(k[i + 1][2])
          den, i = den .. "\\cdot " .. wrap(u, q, 2), i + 1
        end
        cur, rank, last = "\\frac{" .. cur .. "}{" .. den .. "}", 3, nil
      else
        local u, r = tex(k[i][2])
        if not cur then cur, rank = u, r
        else
          local close = last and last.op == "num" and (not last.z.name or values) and (k[i][2].op ~= "num" or k[i][2].z.name and not values)
          cur, rank = wrap(cur, rank, 2) .. (close and (cur:find("%d$") and "" or "\\,") or "\\cdot ") .. wrap(u, r, 2), 2
        end
        last = k[i][2]
      end
      i = i + 1
    end
    return cur, rank
  end
  local s, r = tex(t)
  return s, r, good
end
local function named(t)
  if t.op == "num" then return t.z.name ~= nil end
  for _, e in ipairs(t) do
    local k = type(e) == "table" and (e.op and e or e[2])
    if k and named(k) then return true end
  end
  return false
end

------------------------------------------------------------------------
-- Rechnen
------------------------------------------------------------------------
-- Funktionen komplexer Zahlen als Gleitkommazahlen: (x, y, n) -> u, v
do
  local exp, sin, cos, log, atan, sqrt = math.exp, math.sin, math.cos, math.log, math.atan, math.sqrt
  local function ch(x) return (exp(x) + exp(-x)) / 2 end
  local function sh(x) return (exp(x) - exp(-x)) / 2 end
  local F = {}
  T.cfun = F
  function F.exp(x, y) local r = exp(x) return r * cos(y), r * sin(y) end
  function F.log(x, y) return 0.5 * log(x * x + y * y), atan(y, x) end
  function F.sqrt(x, y)
    local r = sqrt(x * x + y * y)
    local u, v = sqrt(max(0, (r + x) / 2)), sqrt(max(0, (r - x) / 2))
    return u, y < 0 and -v or v
  end
  function F.power(x, y, n)
    if x == 0 and y == 0 then return n > 0 and 0 or 1 / 0, 0 end
    local r, w = (x * x + y * y) ^ (n / 2), n * atan(y, x)
    return r * cos(w), r * sin(w)
  end
  function F.sin(x, y) return sin(x) * ch(y), cos(x) * sh(y) end
  function F.cos(x, y) return cos(x) * ch(y), -sin(x) * sh(y) end
  function F.sinh(x, y) return sh(x) * cos(y), ch(x) * sin(y) end
  function F.cosh(x, y) return ch(x) * cos(y), sh(x) * sin(y) end
  local function over(f, g)
    return function(x, y)
      local a, b = f(x, y)
      local c, d = g(x, y)
      local q = c * c + d * d
      return (a * c + b * d) / q, (b * c - a * d) / q
    end
  end
  F.tan, F.tanh = over(F.sin, F.cos), over(F.sinh, F.cosh)
end
local zero = "Division durch 0"
local function apply(f, z)
  if f == "conj" then return G.conj(z) end
  local r, w = G.polar(z)
  return G.new(f == "abs" and r or f == "re" and z.re or f == "im" and z.im or w or 0)
end
local function dec(z, a, b) z.dec = a.dec or b and b.dec or nil return z end
function T.treevalue(t)
  if t.op == "num" then return t.z end
  if t.op == "pow" then
    local z = T.treevalue(t[1])
    local w = G.pow(z, t[2])
    if not w then error({ zero }, 0) end
    return dec(w, z)
  end
  if t.op == "fun" then
    local z = T.treevalue(t[2])
    if not T.cfun[t[1]] then return dec(apply(t[1], z), z) end
    if t[1] == "sqrt" then return dec(G.pow(z, G.half), z) end
    if G.iszero(z) and t[1] ~= "log" and t[1] ~= "power" then return dec(G.new(({ exp = 1, cos = 1, cosh = 1 })[t[1]] or 0), z) end
    if t[1] == "log" and G.iszero(z) then error({ "ln 0 gibt es nicht" }, 0) end
    local a, b = T.cfun[t[1]](G.xy(z), select(2, G.xy(z)), t.n)
    return dec(G.new(a + 0.0, b + 0.0), z)
  end
  local v
  for i, e in ipairs(t) do
    local z = T.treevalue(e[2])
    if t.op == "sum" then
      z = e[1] < 0 and G.neg(z) or z
      v = v and dec(G.add(v, z), v, z) or z
    else
      local w = not v and z or e[1] and G.div(v, z) or not e[1] and G.mul(v, z)
      if not w then error({ zero }, 0) end
      v = v and dec(w, v, z) or w
    end
  end
  return v
end
local function guarded(cmd, f)
  local ok, v = pcall(f)
  if ok then return v end
  if type(v) ~= "table" then error(v, 0) end
  warn("\\" .. cmd .. ": " .. v[1])
end

------------------------------------------------------------------------
-- Bild
------------------------------------------------------------------------
local palette = { 1, 2, 4, 5 }                                  -- 3 gehoert dem Ergebnis, 6 den Zwischenergebnissen
function T.expression(cmd, tree, m, C)
  local st = C.st
  local method = T.parts.choice(m, cmd, "rotation", "rotation", "triangles")
  local withnames = named(tree)
  local pts, jobs, seen, given, count, parts, turns, arcs = { { 0, 0 } }, {}, {}, {}, 0, 0, 0, 0
  local stage = 0
  local function job(f) local k = stage jobs[#jobs + 1] = function(S) f(S, k) end end
  local function add(p) pts[#pts + 1] = p return p end
  local build
  local function leaf(z)
    local id = z.name or z.src
    local e = seen[id]
    if not e then
      count = count + 1
      e = { z = z, k = palette[(count - 1) % 4 + 1], leaf = true, i = count, name = z.name and T.nametex(z.name) }
      seen[id] = e
      given[#given + 1] = e
    end
    return e
  end
  -- Zeiger vom Nullpunkt, jeder nur einmal
  local function show(e)
    if e.shown then return end
    e.shown = true
    stage = stage + 1
    add(pt(e.z))
    job(function(S, k) arrow(S, e.z, { stage = k, k = e.k, name = e.name, keys = { e.z.name or tostring(e.i), e.z.src, tostring(e.i) }, coord = e.z.name or e.i }) end)
  end
  local function result(z, t, top)
    stage = stage + 1
    add(pt(z))
    if not top then parts = parts + 1 end
    local n = parts
    local tip = angle(z, st)                                    -- nicht auf eine Achse
    if abs((tip + 45) % 90 - 45) < 8 then
      local s = floor(tip / 90 + 0.5) % 4
      tip = s == 0 and 45 or s == 2 and 135 or (s == 1 and 90 or 270) + (((s == 1) == not top) and 45 or -45)
    end
    local e = { z = z, k = top and 3 or 6, shown = true, name = withnames and T.treetex(t, st) or nil }
    job(function(S, k)
      arrow(S, z, { stage = k, k = e.k, style = not top and "cplx partial" or nil, name = e.name, tip = tip, keys = { top and "result" or "partial" .. n }, coord = top and "result" or "partial" .. n })
    end)
    return e
  end
  -- eine Drehstreckung von p um z (inv: zurueck)
  local function turn(p, e, inv)
    if G.iszero(p) or G.iszero(e.z) then return end
    local real = G.riszero(e.z.im)
    if e.leaf and not real then show(e) end
    stage = stage + 1
    turns = turns + 1
    local n = turns
    local q = inv and G.div(p, e.z) or G.mul(p, e.z)
    if method == "triangles" and not real then
      add { 1, 0 }
      job(function(S, k)
        S.C.o:stage(k)
        local O = at(S, { 0, 0 })
        S.C.o:poly("cplx triangle,cplx series " .. e.k, { O, at(S, { 1, 0 }), at(S, pt(e.z)) }, true)
        S.C.o:poly("cplx triangle,cplx series " .. e.k, { O, at(S, pt(inv and q or p)), at(S, pt(inv and p or q)) }, true)
        S.C.o:coordinate(C.name .. "-one", at(S, { 1, 0 }))
      end)
    else
      local _, w = G.polar(e.z)
      w = G.angle(w, st.positive)
      local b = G.rvalue(w)
      if abs(b) < 1e-9 then return end
      arcs = arcs + 1
      local j = arcs
      job(function(S, k)
        S.C.o:stage(k)
        local reach = max(length(p), length(q)) * S.u
        local r = max(0.35, min(0.45 + 0.35 * j, 0.88 * reach))
        local v = m.angle
        if v == nil then v = true end
        local s, ok = G.angletex(w, st)
        local name = e.name and "\\varphi_{" .. e.name .. "}"
        local a = angle(p, st)
        arc(S, a, a + (inv and -b or b), r, e.leaf and e.k or 6, "turn" .. n, T.caption(v, name and (inv and "-" or "") .. name, (inv and "-" or "") .. s, ok))
      end)
    end
  end
  function build(t, top)
    if t.op == "num" then return leaf(t.z) end
    local z = T.treevalue(t)
    if t.op == "fun" then
      if t[1] ~= "conj" then                                    -- reelle Werte: nur das Ergebnis
        local e = build(t[2])
        show(e)
        return result(z, t, top)
      end
      local e = build(t[2])
      show(e)
      stage = stage + 1
      job(function(S, k) S.C.o:stage(k) helper(S, pt(e.z), pt(z)) end)
      return result(z, t, top)
    elseif t.op == "pow" then
      local e = build(t[1])
      show(e)
      if t[2] >= 2 and t[2] <= 8 then
        local p = e.z
        for i = 2, t[2] do
          turn(p, e)
          p = G.mul(p, e.z)
          if i < t[2] then result(p, { op = "pow", t[1], i }) end
        end
      end
      return result(z, t, top)
    elseif t.op == "prod" then
      local F = {}
      for i, f in ipairs(t) do F[i] = f end
      -- reelle Zahl zuerst: gedreht und gestreckt wird die andere
      local a = F[1][2]
      if a.op == "num" and G.riszero(a.z.im) and not a.z.name and F[2] and not F[2][1] then F[1], F[2] = F[2], F[1] end
      local e = build(F[1][2])
      show(e)
      local p = e.z
      for i = 2, #F do
        local f = build(F[i][2])
        turn(p, f, F[i][1])
        p = F[i][1] and G.div(p, f.z) or G.mul(p, f.z)
        if i < #F then
          local s = { op = "prod" }
          for j = 1, i do s[j] = t[j] end
          result(p, s)
        end
      end
      return result(z, t, top)
    end
    -- Summe: Zeiger aneinander
    local P, E1 = { 0, 0 }, {}
    for i, f in ipairs(t) do E1[i] = build(f[2]) end
    for i, f in ipairs(t) do
      local e = E1[i]
      if i == 1 and f[1] > 0 then
        show(e)
        P = pt(e.z)
      elseif not G.iszero(e.z) then
        stage = stage + 1
        local d = f[1] < 0 and G.neg(e.z) or e.z
        local from, w = P, pt(d)
        P = add { from[1] + w[1], from[2] + w[2] }
        local to = P
        job(function(S, k)
          arrow(S, d, { stage = k, k = e.k, from = from, nolabel = true, style = not e.leaf and "cplx intermediate" or nil })
          local v = m.label
          if v == nil then v = true end
          local value, ok = T.form(d, st, m.form)
          local n = e.name
          if n and f[1] < 0 then n = "-" .. (n:find("[%+%-]") and f[2].op == "sum" and bracket(n) or n) end
          local s = T.caption(v, n, value, ok)
          if s then T.along(C, "cplx label,cplx series " .. e.k, at(S, from), at(S, to), S.place(s, e.leaf and (e.z.name or tostring(e.i)) or "shift" .. i), E.outside(from, to, pt(z)), 0.1, s) end
          if e.leaf and not e.shown then S.C.o:coordinate(C.name .. "-" .. (e.z.name or e.i), at(S, to)) end
        end)
      end
    end
    return result(z, t, top)
  end
  local top = guarded(cmd, function() return build(tree, true) end)
  if not top then T.plane(C, m) return end
  if top.leaf then show(top) end
  for _, e in ipairs(given) do if K.bool(m.blank, false) then add(pt(e.z)) end end
  T.plane(C, m, pts)
  local S = { C = C, m = m, place = T.places(m), u = C.V.u }
  if K.bool(m.blank, false) and not C.sol then                  -- nur die gegebenen Zahlen
    for i, e in ipairs(given) do
      arrow(S, e.z, { stage = i, k = e.k, name = e.name, keys = { e.z.name or tostring(e.i), e.z.src, tostring(e.i) }, coord = e.z.name or e.i })
    end
    return
  end
  for _, f in ipairs(jobs) do f(S) end
end

T.known.cplxExpression = T.planekeys .. ";label;form;modulus;pos;dist;blank;method;angle"
T.cmd.cplxExpression = function(_, m, C, a)
  local t, err = T.tree(a[1], C.names)
  if not t then warn("\\cplxExpression: " .. err) T.plane(C, m) return end
  T.expression("cplxExpression", t, m, C)
end
-- mehrere Zahlen im zweiten Argument von cplxSubtract, cplxMultiply, cplxDivide
for cmd, op in pairs { cplxSubtract = "-", cplxMultiply = "*", cplxDivide = "/" } do
  local two = T.cmd[cmd]
  T.cmd[cmd] = function(q, m, C, a)
    if #K.splittop(K.stripbraces(a[2])) < 2 then return two(q, m, C, a) end
    local z = T.number(a[1], C.names)
    local L = T.numbers(a[2], C.names)
    if not z or #L < 1 then T.plane(C, m) return end
    local t = { op = op == "-" and "sum" or "prod", { op == "-" and 1 or false, { op = "num", z = z } } }
    for i, w in ipairs(L) do
      local f = op == "/"
      if op == "-" then f = -1 end
      t[i + 1] = { f, { op = "num", z = w } }
    end
    if op == "-" then
      if m.method and m.method ~= "opposite" then warn("\\cplxSubtract: mehrere Zahlen werden als Kette der Gegenzahlen gezeichnet") end
      m.method = nil
    elseif m.method == "components" then
      warn("\\cplxMultiply: method=components gibt es nur fuer zwei Zahlen")
      m.method = nil
    end
    T.expression(cmd, t, m, C)
  end
end

------------------------------------------------------------------------
-- Rechenweg
------------------------------------------------------------------------
local function isnum(t) return t.op == "num" end
local function done(z) z.name, z.src = nil, nil return { op = "num", z = z, new = true } end
-- alles ausrechnen, was bereitsteht; Produkte von links nach rechts
local function reduce(t)
  if isnum(t) then return { op = "num", z = t.z } end
  if t.op == "pow" then
    if isnum(t[1]) then return done(T.treevalue(t)) end
    return { op = "pow", reduce(t[1]), t[2] }
  elseif t.op == "fun" then
    if isnum(t[2]) then return done(T.treevalue(t)) end
    return { op = "fun", t[1], reduce(t[2]) }
  end
  local all = true
  for _, e in ipairs(t) do all = all and isnum(e[2]) end
  if t.op == "sum" then
    if all then return done(T.treevalue(t)) end
  elseif isnum(t[1][2]) and isnum(t[2][2]) then
    local v = done(T.treevalue { op = "prod", t[1], t[2] })
    if #t == 2 then return v end
    local L = { op = "prod", { false, v } }
    for i = 3, #t do L[#L + 1] = { t[i][1], reduce(t[i][2]) } end
    return L
  end
  local L = { op = t.op }
  for i, e in ipairs(t) do L[i] = { e[1], reduce(e[2]) } end
  return L
end
-- Produkt aus Zahlen und Potenzen: { {z, hochzahl}, .. } oder nil
local function factors(t, n, L)
  if isnum(t) then L[#L + 1] = { t.z, n }
  elseif t.op == "pow" then return factors(t[1], n * t[2], L)
  elseif t.op == "prod" then
    for _, e in ipairs(t) do if not factors(e[2], e[1] and -n or n, L) then return nil end end
  else return nil end
  return L
end
local function polar(tree, F, m, C, form)
  local st = C.st
  local L, count = {}, 0
  local function gap(s) count = count + 1 return { count, s } end
  local raw = {}
  for k, v in pairs(st) do raw[k] = v end
  raw.raw = true
  local dz
  local res = T.treevalue(tree)
  local up, down, full, rr, good = {}, {}, G.real(0), G.real(1), true
  local angles, E1, E2, seen = "", {}, {}, {}
  local names = {}
  for _, f in ipairs(F) do
    local z, n = f[1], f[2]
    local r, w = G.polar(z)
    w = G.angle(w, st.positive)
    full = G.radd(full, G.rmul(G.real(n), w))
    for _ = 1, abs(n) do rr = n > 0 and G.rmul(rr, r) or G.rdiv(rr, r) end
    local k = abs(n)
    local rs, e1 = G.rtex(r, st, z.dec)
    local ws, e2 = G.angletex(w, raw)
    good = good and e1 and e2
    local power = k > 1 and "^{" .. k .. "}" or ""
    local loose = rs:find("[%+%-]") or k > 1 and rs:find("\\")
    local list = n > 0 and up or down
    list[#list + 1] = (loose and bracket(rs) or rs) .. power
    if n ~= 0 then
      if ws:sub(1, 1) == "-" then ws = "(" .. ws .. ")" end
      angles = angles .. (n < 0 and "-" or angles ~= "" and "+" or "") .. (k > 1 and k .. "\\cdot " or "") .. ws
    end
    local x = G.exptex(z, st)
    list = n > 0 and E1 or E2
    list[#list + 1] = (k > 1 or x:find("^%-")) and bracket(x) .. power or x
    if z.name and not seen[z.name] then
      seen[z.name] = true
      local s, e = G.polartex(z, st)
      names[#names + 1] = { T.nametex(z.name), T.eq(e) .. s }
    end
  end
  local function quotient(a, b)
    local s = #a > 0 and table.concat(a, "\\cdot ") or "1"
    return #b > 0 and "\\frac{" .. s .. "}{" .. table.concat(b, "\\cdot ") .. "}" or s
  end
  local final = G.angle(full, st.positive)
  local shown = G.cis(rr, full)
  shown.dec = res.dec
  local value, ok = T.form(shown, st, form)
  local moduli = quotient(up, down)
  local name = T.treetex(tree, st, not named(tree))
  if form == "exponential" then
    local s = quotient(E1, E2)
    L[1] = named(tree) and { name, T.eq(good) .. s } or { "", "\\hphantom{{}={}}" .. s }
    L[2] = { "", T.eq(good) .. moduli .. "\\cdot\\mathrm{e}^{\\cplxi\\left(" .. angles .. "\\right)}" }
    L[3] = { "", T.eq(ok), gap(value) }
    return T.lines(m, L, count)
  end
  for _, l in ipairs(names) do L[#L + 1] = l end
  local rs, e1 = G.rtex(rr, st, res.dec)
  local fs, e2 = G.angletex(full, raw)
  L[#L + 1] = { "\\left|" .. name .. "\\right|", T.eq(good) .. moduli, T.eq(e1), gap(rs) }
  L[#L + 1] = { "\\arg" .. bracket(name), T.eq(good) .. angles, T.eq(e2), gap(fs) }
  local k = floor(G.rvalue(G.rsub(full, final)) / 360 + 0.5)
  if k ~= 0 then
    local f, ef = G.angletex(final, st)
    L[#L + 1] = { "", "\\mathrel{\\widehat{=}}" .. fs .. (k > 0 and "-" or "+") .. (abs(k) > 1 and abs(k) .. "\\cdot " or "") .. (st.unit == "rad" and "2\\pi" or "360^\\circ"), T.eq(ef), gap(f) }
  end
  L[#L + 1] = { name, T.eq(ok), gap(value) }
  return T.lines(m, L, count)
end

function T.expressiontext(tree, m, C)
  local st = C.st
  local form = m.form or "cartesian"
  if not ({ cartesian = 1, polar = 1, exponential = 1 })[form] then
    warn("\\cplxCalculate: form=" .. tostring(form) .. " gibt es nicht: cartesian, polar oder exponential") form = "cartesian"
  end
  if isnum(tree) then warn("\\cplxCalculate: Rechnung erwartet, wie z*w oder (3+4i)/(1-2i)") return "?" end
  local value = guarded("cplxCalculate", function() return T.treevalue(tree) end)
  if not value then return "?" end
  if form ~= "cartesian" then
    local F = factors(tree, 1, {})
    for _, f in ipairs(F or {}) do if G.iszero(f[1]) then F = nil break end end
    if F then return polar(tree, F, m, C, form) end
    warn("\\cplxCalculate: form=" .. form .. " gibt es nur fuer Produkte, Quotienten und Potenzen")
  end
  if K.bool(m.rule, false) then warn("\\cplxCalculate: rule gibt es nur fuer eine Rechnung mit zwei Zahlen") end
  local L, count = {}, 0
  local function parts(s)                                       -- \1..\2 -> Luecke
    local out, p = {}, 1
    while true do
      local a, b, t = s:find("\1(.-)\2", p)
      if not a then break end
      count = count + 1
      out[#out + 1] = s:sub(p, a - 1)
      out[#out + 1] = { count, t }
      p = b + 1
    end
    out[#out + 1] = s:sub(p)
    return out
  end
  local s, _, ok = T.treetex(tree, st, true)
  if named(tree) then L[1] = { (T.treetex(tree, st)), T.eq(ok) .. s } else L[1] = { "", "\\hphantom{{}={}}" .. s } end
  local t = tree
  while not isnum(t) do
    local all = t.op == "sum" and #t > 1
    for _, e in ipairs(all and t or {}) do all = all and isnum(e[2]) end
    if all then                                                 -- Real- und Imaginaerteile sammeln
      local x, y, nx, ny, good = "", "", 0, 0, true
      for _, e in ipairs(t) do
        for i, v in ipairs { e[2].z.re, e[2].z.im } do
          if not G.riszero(v) then
            if e[1] < 0 then v = G.rneg(v) end
            local u, ok1 = G.rtex(v, st, e[2].z.dec)
            good = good and ok1
            if i == 1 then x, nx = x .. (x ~= "" and u:sub(1, 1) ~= "-" and "+" or "") .. u, nx + 1
            else y, ny = y .. (y ~= "" and u:sub(1, 1) ~= "-" and "+" or "") .. u, ny + 1 end
          end
        end
      end
      if nx > 1 and ny > 1 then L[#L + 1] = { "", T.eq(good) .. bracket(x) .. "+" .. bracket(y) .. "\\,\\cplxi" } end
    end
    t = reduce(t)
    s, _, ok = T.treetex(t, st, true)
    L[#L + 1] = { "", T.eq(ok), table.unpack(parts(s)) }
  end
  return T.lines(m, L, count)
end
end
