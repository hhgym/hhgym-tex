-- hhgym-logic-calc-induction.lua -- Behauptungen fuer die vollstaendige Induktion lesen und nachrechnen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local I = require("hhgym-logic-calc-induction")
--   c = I.read(s, o)      s: "sum(k^2, k=1..n) = n(n+1)(2n+1)/6", "prod(..) = ..", "2^n > n^2", "6 | n^3-n",
--                         mit o.recursion auch "a(n) = 2^n-1" (o.recursion = "2a+1", o.value = "1")
--                         o.variable = "n", o.start, o.condition = "x>=-1"; bei Fehlern nil, Text
--       c.kind = "equation" | "inequality" | "divides", c.start, c.x (Variable)
--   I.tex(c, side, at)    Seite "left" oder "right" als TeX; at = nil: n, "next": n+1, Zahl
--   I.recursion(c)        rechte Seite von a_{n+1} = ..
--   I.base(c)             left, right, ok: Werte am Anfang (E-Terme)
--   I.step(c)             Zeilen { rel =, tex =, ia =, wrong = } und Begruendung; siehe unten. ok = false: nicht bewiesen
--   I.wrong(c, k)         erste Zahl n ab dem Anfang, unter k Zahlen, fuer die die Behauptung falsch ist
-- Bewiesen wird exakt: Gleichungen mit Termen, Ungleichungen, indem man n = start + m setzt und nur Faktoren ohne
-- negative Koeffizienten uebrig bleiben, Teilbarkeit ueber die Koeffizienten oder alle Reste.
local I = {}
local E = require("hhgym-cas-expression")
local R = require("hhgym-cas-reader")
local S = require("hhgym-cas-text")
local Q = require("hhgym-cas-rational")
local trim = S.trim
local function fail(s) error({ s }, 0) end
local function whole(q) return tostring(q.d) == "1" end
local function paren(s)                    -- grosse Klammern nur um Brueche und Summenzeichen
  if s:find("\\frac") or s:find("\\limits") then return "\\left(" .. s .. "\\right)" end
  return "(" .. s .. ")"
end

------------------------------------------------------------------------
-- Terme so setzen, wie sie dastehen; lineare Teile mit eingesetztem n werden ausgerechnet
------------------------------------------------------------------------
local function parse(s) return R.parse(s, E.readoptions {}) end
local function name(s)
  local a, b = s:match("^(%a+)_(%w+)$")
  a = a or s
  if #a > 1 then a = "\\" .. a end
  return b and a .. "_{" .. b .. "}" or a
end
local function uses(t, x)
  if type(t) ~= "table" then return false end
  if t.op == "name" then return t.name == x end
  if t.op == "call" then for _, a in ipairs(t.args) do if uses(a, x) then return true end end end
  return uses(t.a, x) or uses(t.b, x)
end
-- env[x] = Term, der fuer x eingesetzt wird; ergibt TeX und Rang (1 Summe, 2 Produkt, 3 Vorzeichen, 4 Potenz, 5 einzeln)
local function build(t) return E.build(t, {}) end
local function render(t, env, o)
  local tex
  local function wrap(t, least) local s, r = tex(t) return r < least and paren(s) or s end
  local function linear(t)                 -- a n + b mit eingesetztem Wert zusammenfassen
    local hit
    for x in pairs(env) do hit = hit or uses(t, x) end
    if not hit or t.op ~= "add" and t.op ~= "sub" and t.op ~= "name" and not (t.op == "mul" and not uses(t.b, "") and (t.a.op == "num")) then return end
    if t.op == "mul" then return end
    local ok, v = pcall(build, t)
    if not ok then return end
    local vars = E.symbols(v)
    local x = next(env)
    local C, n = E.poly(v, x)
    if not C or n > 1 or #vars > 1 then return end
    v = E.subst(v, env)
    local s = E.tex(v, o)
    return s, s:find("[+-]", 2) and 1 or s:sub(1, 1) == "-" and 1 or 5
  end
  function tex(t)
    local s, r = linear(t)
    if s then return s, r end
    local op = t.op
    if op == "num" then return (o.lang == "en" and t.s or t.s:gsub("%.", "{,}")), 5
    elseif op == "name" then return o.names and o.names[t.name] or name(t.name), 5
    elseif op == "call" then
      local A = {}
      for i, a in ipairs(t.args) do A[i] = tex(a) end
      if t.name == "sqrt" then return "\\sqrt{" .. A[1] .. "}", 5
      elseif t.name == "root" then return "\\sqrt[" .. A[2] .. "]{" .. A[1] .. "}", 5
      elseif t.name == "abs" then return "\\left|" .. A[1] .. "\\right|", 5
      elseif t.name == "factorial" then return wrap(t.args[1], 5) .. "!", 4.5 end
      return "\\" .. t.name .. paren(table.concat(A, ",")), 5
    elseif op == "neg" then return "-" .. wrap(t.a, 2), 1
    elseif op == "add" or op == "sub" then return wrap(t.a, 1) .. (op == "add" and "+" or "-") .. wrap(t.b, op == "add" and 1.5 or 2), 1
    elseif op == "div" then return "\\frac{" .. tex(t.a) .. "}{" .. tex(t.b) .. "}", 4
    elseif op == "pow" then
      local s = wrap(t.a, 5)
      return s .. "^{" .. tex(t.b) .. "}", 4.5
    elseif op == "mul" then
      local a, b = wrap(t.a, 2), wrap(t.b, 2)
      local dot = b:find("^%d") or a:find("%d$") and (b:find("^\\frac") or t.a.op ~= "num") or not t.implicit and b:find("!")
      return a .. (dot and "\\cdot " or "") .. b, 2
    end
    fail("in Behauptungen geht '" .. op .. "' nicht")
  end
  return tex(t)
end

------------------------------------------------------------------------
-- Lesen
------------------------------------------------------------------------
local opposite = { ["<"] = ">", [">"] = "<", ["<="] = ">=", [">="] = "<=" }
local function relation(s)
  local depth, i = 0, 1
  while i <= #s do
    local c = s:sub(i, i)
    if c:find("[%(%[{]") then depth = depth + 1 elseif c:find("[%)%]}]") then depth = depth - 1
    elseif depth == 0 and c:find("[<>=]") then
      local w = s:sub(i, i + 1)
      if w == "<=" or w == ">=" or w == "==" then return s:sub(1, i - 1), w == "==" and "=" or w, s:sub(i + 2) end
      return s:sub(1, i - 1), c, s:sub(i + 1)
    end
    i = i + 1
  end
end
-- Seite: { tree =, term = } oder Summe { sum =, f =, k =, from =, shift = } oder Folge { seq = "a" }
local function side(s, c, o)
  s = trim(s)
  local n = c.x
  local a = o.recursion and (s:match("^(%a)%s*%(%s*" .. n .. "%s*%)$") or s:match("^(%a)_" .. n .. "$"))
  if a then
    return { seq = a, tree = parse(o.recursion) }
  end
  local kind, inner = s:match("^(%a+)%s*(%b())$")
  if kind == "sum" or kind == "prod" then
    local P = S.splittop(inner:sub(2, -2))
    local k, from, to = (P[2] or ""):match("^%s*(%a)%s*=%s*(%-?%d+)%s*%.%.%.?%s*(.-)%s*$")
    if not k then fail("erwartet wird " .. kind .. "(Term, k=1.." .. n .. ")") end
    local t = parse(P[1])
    local shift = (E.new(to) - E.var(n)):rational()
    if not shift then fail("die obere Grenze muss " .. n .. " sein oder sich davon nur um eine Zahl unterscheiden") end
    return { sum = kind, f = t, fterm = build(t), k = k, from = math.tointeger(tonumber(from)), shift = math.tointeger(Q.value(shift)), to = parse(to) }
  end
  if s:find("sum%s*%(") or s:find("prod%s*%(") then fail("eine Summe oder ein Produkt steht allein auf einer Seite") end
  local t = parse(s)
  return { tree = t, term = build(t) }
end
local function read(s, o)
  local c = { x = o.variable or "n", o = { lang = o.lang }, shift = {} }
  s = s:gsub("\\mid%f[%A]", "|"):gsub("\\geq?%f[%A]", ">="):gsub("\\leq?%f[%A]", "<="):gsub("≥", ">="):gsub("≤", "<=")
  for x in tostring(o.condition or ""):gmatch("[^,]+") do
    local v, r, a = x:match("^%s*(%a)%s*([<>]=?)%s*(%-?[%d%./]+)%s*$")
    if not v or r:sub(1, 1) == "<" then fail("condition: erwartet wird etwa x>=-1") end
    c.shift[v] = E.new(a)
  end
  local d, rest = s:match("^%s*(%d+)%s*|%s*(.+)$")
  if d then
    c.kind, c.d, c.left = "divides", math.tointeger(tonumber(d)), side(rest, c, o)
    if c.d == 0 then fail("durch 0 kann man nicht teilen") end
    if c.left.sum then fail("Teilbarkeit von Summen geht nicht") end
    if c.left.seq then fail("Teilbarkeit von Folgen geht nicht") end
    c.start = o.start or 1
    return c
  end
  local l, r, e = relation(s)
  if not l then fail("die Behauptung braucht ein Vergleichszeichen oder einen Teiler, etwa 6 | n^3-n") end
  c.rel, c.kind = r, r == "=" and "equation" or "inequality"
  c.left, c.right = side(l, c, o), side(e, c, o)
  if not c.right.term then
    if not c.left.term then fail("rechts muss ein Term stehen") end
    c.left, c.right, c.rel = c.right, c.left, opposite[c.rel] or c.rel
  end
  if c.kind == "equation" and c.left.term then fail("links muss eine Summe, ein Produkt oder eine Folge mit recursion stehen") end
  c.start = o.start or c.left.sum and c.left.from - c.left.shift or 1
  if c.left.sum and c.start + c.left.shift < c.left.from - 1 then fail("start liegt vor dem ersten Summanden") end
  if c.left.seq then
    if not o.value then fail("zu recursion fehlt value, der erste Wert") end
    c.left.value = E.new(o.value)
  end
  return c
end
local function guard(f, ...)
  local T = table.pack(pcall(f, ...))
  if T[1] then return table.unpack(T, 2, T.n) end
  return nil, type(T[2]) == "table" and T[2][1] or tostring(T[2])
end
function I.read(s, o) return guard(read, s, o) end

------------------------------------------------------------------------
-- Setzen und Werte
------------------------------------------------------------------------
local function where(c, at) return at == "next" and E.var(c.x) + E.new(1) or E.new(at) end
local function sidetex(c, s, at)
  local env = at and { [c.x] = where(c, at) } or {}
  if s.seq then return s.seq .. "_{" .. (at and E.tex(env[c.x], c.o) or c.x) .. "}" end
  if s.sum then
    local f, r = render(s.f, {}, c.o)
    return "\\" .. s.sum .. "\\limits_{" .. s.k .. "=" .. s.from .. "}^{" .. render(s.to, env, c.o) .. "}" .. (r < (s.sum == "sum" and 2 or 4) and paren(f) or f)
  end
  return (render(s.tree, env, c.o))
end
function I.tex(c, which, at) return sidetex(c, c[which], at) end
function I.recursion(c)                     -- rechte Seite von a_{n+1} = ..
  local a = c.left.seq
  return (render(c.left.tree, {}, { lang = c.o.lang, names = { [a] = a .. "_{" .. c.x .. "}" } }))
end
-- f(k) mit einem Wert fuer k
local function summand(c, s, at)
  local v = (at == "next" and E.var(c.x) + E.new(1) or E.new(at)) + E.new(s.shift)
  local tex, r = render(s.f, { [s.k] = v }, c.o)
  return E.subst(s.fterm, { [s.k] = v }), r < 2 and paren(tex) or tex
end
local function valueat(c, s, n)
  if s.term then return E.subst(s.term, { [c.x] = E.new(n) }) end
  local v
  if s.sum then
    v = E.new(s.sum == "sum" and 0 or 1)
    for k = s.from, n + s.shift do
      local f = E.subst(s.fterm, { [s.k] = E.new(k) })
      v = s.sum == "sum" and v + f or v * f
    end
  else
    v = s.value
    for k = c.start, n - 1 do v = E.subst(build(s.tree), { [s.seq] = v, [c.x] = E.new(k) }) end
  end
  return v
end
local function nonnegative(t, c)          -- fuer alle n >= start (und die Bedingungen)
  local env = { [c.x] = E.var(c.x) + E.new(c.start) }
  for v, a in pairs(c.shift) do env[v] = E.var(v) + a end
  local F = E.factor(t)
  if Q.value(F.c) < 0 then return false end
  for _, f in ipairs(F) do
    if f.m % 2 ~= 0 then
      local u = E.subst(f.t, env)
      for _, p in ipairs({ u.num, u.den }) do
        for _, m in pairs(p.t) do
          if Q.value(m.c) < 0 then return false end
          for v, k in pairs(m.e) do
            local K = E.kernel[v]
            if v ~= c.x and not c.shift[v] and k % 2 ~= 0 and not (K and (K.fn == "factorial" or K.fn == "pow")) then return false end
          end
        end
      end
    end
  end
  return true
end
local function holds(c, l, r)
  if c.kind == "divides" then
    local q = l:rational()
    q = q and q / Q.new(c.d)
    return q ~= nil and whole(q), q
  end
  if c.rel == "=" then return E.equal(l, r) == true end
  local d = l - r
  local q = d:rational()
  local v = q and Q.value(q)
  if not v then                            -- mit Parametern
    if d:iszero() then return #c.rel == 2 end
    return #c.rel == 2 and nonnegative(c.rel:sub(1, 1) == ">" and d or -d, c)
  end
  if c.rel == "<" then return v < 0 elseif c.rel == ">" then return v > 0 elseif c.rel == "<=" then return v <= 0 end
  return v >= 0
end
function I.base(c)
  return guard(function()
    local l, r = valueat(c, c.left, c.start), c.right and valueat(c, c.right, c.start)
    local ok, q = holds(c, l, r)
    return { left = l, right = r, ok = ok, quotient = q }
  end)
end
function I.wrong(c, k)
  for n = c.start, c.start + (k or 8) - 1 do
    local ok, yes = pcall(function() return (holds(c, valueat(c, c.left, n), c.right and valueat(c, c.right, n))) end)
    if ok and not yes then return n end
  end
end

------------------------------------------------------------------------
-- Induktionsschluss
------------------------------------------------------------------------
-- (n+2)! = (n+2)(n+1) n!
local function factorials(c, t)
  local n, env = E.var(c.x), {}
  for _, p in ipairs({ t.num, t.den }) do
    for _, m in pairs(p.t) do for v in pairs(m.e) do
      local k = E.kernel[v]
      local j = k and k.fn == "factorial" and (k.a - n):rational()
      j = j and Q.value(j)
      if j and j > 0 and j < 20 then
        env[v] = E.apply("factorial", n)
        for i = 1, j do env[v] = env[v] * (n + E.new(math.tointeger(i))) end
      end
    end end
  end
  return next(env) and E.subst(t, env) or t
end
-- t(n+1)
local function next1(c, t) return factorials(c, E.subst(t, { [c.x] = E.var(c.x) + E.new(1) })) end
local function common(t, o)                -- Polynom mit Bruechen als ein Bruch
  local d = 1
  if t.den:const() then
    for _, m in pairs(t.num.t) do
      local k = 1
      while not whole(m.c * Q.new(d * k)) do k = k + 1 if k > 10000 then return E.tex(t, o) end end
      d = d * k
    end
  end
  return d == 1 and E.tex(t, o) or "\\frac{" .. E.tex(t * E.new(d), o) .. "}{" .. d .. "}"
end
local function add(L, rel, tex, more)
  if L[#L] and L[#L].tex == tex and not more then return end
  local r = { rel = rel, tex = tex }
  for k, v in pairs(more or {}) do r[k] = v end
  L[#L + 1] = r
end
local function plus(a, b) return a .. (b:find("^%-") and b or "+" .. b) end
local function atleast(s)                  -- Klammern um eine Summe
  local depth = 0
  local flat = s:gsub("%b{}", "")
  for i = 1, #flat do
    local ch = flat:sub(i, i)
    if ch == "(" then depth = depth + 1 elseif ch == ")" then depth = depth - 1
    elseif depth == 0 and (ch == "+" or ch == "-") then return paren(s) end
  end
  return s
end
-- D >= 0 begruenden: als Produkt, mit Hilfe von n - start, wo negative Zahlen stehen
local function evidence(c, D)
  local s = E.factortex(D, c.o)
  local C, deg = E.poly(D, c.x)
  if C and deg >= 2 and #E.symbols(D) == 1 then
    local bad
    for _, f in ipairs(E.factor(D)) do
      local P, k = E.poly(f.t, c.x)
      if k >= 2 and f.m % 2 == 1 then for i = 0, k do bad = bad or Q.value(P[i]:rational() or Q.new(-1)) < 0 end end
    end
    if bad then
      local m = "m"
      while m == c.x do m = "k" end
      local u = E.subst(D, { [c.x] = E.var(m) + E.new(c.start) })
      local P, k = E.poly(u, m)
      local T, base = {}, "(" .. c.x .. "-" .. c.start .. ")"
      for i = k, 0, -1 do
        local a = P[i]
        if not a:iszero() then
          local f = E.tex(a, c.o)
          T[#T + 1] = i == 0 and f or (f == "1" and "" or f) .. base .. (i > 1 and "^{" .. i .. "}" or "")
        end
      end
      return s .. "=" .. table.concat(T, "+")
    end
  end
  return s
end

local step = {}
function step.accumulate(c)                -- Summe, Produkt oder Folge links
  local L, l, r = {}, c.left, c.right
  local rn, rtex = r.term, I.tex(c, "right")
  local target, ttex = next1(c, rn), I.tex(c, "right", "next")
  local value
  if l.seq then
    local rec = build(l.tree)
    local names = { [l.seq] = l.seq .. "_{" .. c.x .. "}" }
    add(L, "=", (render(l.tree, {}, { lang = c.o.lang, names = names })))
    value = E.subst(rec, { [l.seq] = rn })
    local _, rank = render(r.tree, {}, c.o)
    names[l.seq] = rank < 5 and paren(rtex) or rtex
    add(L, c.rel, (render(l.tree, {}, { lang = c.o.lang, names = names })), { ia = true })
  else
    local f, ftex = summand(c, l, "next")
    if l.sum == "sum" then
      add(L, "=", plus(I.tex(c, "left"), ftex))
      value = factorials(c, rn) + factorials(c, f)
      add(L, c.rel, plus(rtex, ftex), { ia = true })
    else
      add(L, "=", I.tex(c, "left") .. "\\cdot " .. ftex)
      value = factorials(c, rn) * factorials(c, f)
      add(L, c.rel, atleast(rtex) .. "\\cdot " .. ftex, { ia = true })
    end
  end
  if c.rel == "=" then
    local ok = E.equal(value, target)
    if ok ~= false then
      local mid = common(value, c.o)
      if mid ~= ttex and not mid:find("!") then add(L, "=", mid) end
    end
    add(L, "=", ttex, { wrong = ok ~= true or nil })
    if ok == nil then return L, nil, false, "das Ergebnis laesst sich nicht pruefen" end
    return L, nil, ok, "der Schluss von " .. c.x .. " auf " .. c.x .. "+1 gilt nicht"
  end
  local down = c.rel:sub(1, 1) == "<"
  local D = down and target - value or value - target
  local ok = nonnegative(D, c)
  add(L, D:iszero() and "=" or down and "<=" or ">=", ttex)
  local a, b = common(value, c.o), nil
  return L, { left = down and ttex .. "-" .. paren(L[2].tex) or L[2].tex .. "-" .. atleast(ttex), right = evidence(c, D), zero = D:iszero() }, ok, "die Abschaetzung wurde nicht gefunden"
end
local function times(a, b)                 -- der Malpunkt entfaellt vor Buchstaben und Klammern
  return a .. ((b:find("^%d") or b:find("^\\frac")) and "\\cdot " or "") .. b
end
-- L(n+1) = q L(n) > q R(n) >= R(n+1), auch mit vertauschten Seiten
function step.compare(c)
  local best
  for _, w in ipairs({ { "left", "right", c.rel }, { "right", "left", opposite[c.rel] } }) do
    local a, b, rel = c[w[1]].term, c[w[2]].term, w[3]
    local q = next1(c, a) / a
    local down = rel:sub(1, 1) == "<"
    local target = next1(c, b)
    local D = down and target - q * b or q * b - target
    if q.den:const() and nonnegative(q, c) and nonnegative(D, c) then
      best = { a = w[1], b = w[2], rel = rel, q = q, D = D, down = down }
      break
    end
  end
  if not best then return nil, nil, false, "das Paket findet keine Abschaetzung" end
  local L = {}
  local at, bt, qt = I.tex(c, best.a), I.tex(c, best.b), atleast(E.tex(best.q, c.o))
  add(L, "=", times(qt, atleast(at)))
  add(L, best.rel, times(qt, atleast(bt)), { ia = true })
  local ttex = I.tex(c, best.b, "next")
  add(L, best.D:iszero() and "=" or best.down and "<=" or ">=", ttex)
  local reason = { left = best.down and ttex .. "-" .. times(qt, atleast(bt)) or times(qt, atleast(bt)) .. "-" .. atleast(ttex), right = evidence(c, best.D), zero = best.D:iszero() }
  L.first = I.tex(c, best.a, "next")
  return L, reason, true
end
local function content(t, d)               -- alle Koeffizienten durch d teilbar?
  if not t.den:const() then return false end
  for _, m in pairs(t.num.t) do if not whole(m.c / Q.new(d)) then return false end end
  return true
end
function step.divides(c)
  local t, n = c.left.term, E.var(c.x)
  local u = next1(c, t)
  local bases, seen = { 1 }, { [1] = true }
  for _, m in pairs(t.num.t) do            -- Faktor, um den die Potenzen beim Schritt wachsen
    local g = E.new(1)
    for v, k in pairs(m.e) do if v ~= c.x then g = g * E.var(v) ^ E.new(k) end end
    local ok, q = pcall(function() return (next1(c, g) / g):rational() end)
    local a = ok and q and math.tointeger(Q.value(q))
    if a and a > 1 and not seen[a] then seen[a] = true bases[#bases + 1] = a end
  end
  table.sort(bases)
  local a, r
  for _, b in ipairs(bases) do
    local s = u - E.new(b) * t
    if content(s, c.d) then a, r = b, s break end
  end
  local why
  if not a then
    a, r = 1, u - t
    local P, deg = E.poly(r, c.x)
    if not P or not content(r, 1) then return nil, nil, false, "das Paket findet keine Zerlegung" end
    local bad
    for k = 0, c.d - 1 do bad = bad or not whole(E.subst(r, { [c.x] = E.new(k) }):rational() / Q.new(c.d)) end
    if bad then return nil, nil, false, "der Zuwachs ist nicht durch " .. c.d .. " teilbar" end
    local F = E.factor(r)
    local roots = {}
    for _, f in ipairs(F) do
      local C, k = E.poly(f.t, c.x)
      if k == 1 and C[1] == E.new(1) then roots[#roots + 1] = Q.value(C[0]:rational()) end
    end
    table.sort(roots)
    if content(r / E.new(F.c), 1) and whole(F.c * Q.new(2) / Q.new(c.d)) then
      for i = 2, #roots do
        if not why and roots[i] == roots[i - 1] + 1 then why = { even = E.tex(n + E.new(roots[i - 1]), c.o), odd = E.tex(n + E.new(roots[i]), c.o) } end
      end
    end
    why = why or { rest = E.factortex(r, c.o) }
  end
  local L, tt = {}, I.tex(c, "left")
  if E.poly(t, c.x) or E.tex(u, c.o) ~= I.tex(c, "left", "next") then add(L, "=", (E.tex(u, c.o))) end
  local extra
  if why then extra = E.factortex(r, c.o)
  elseif r:iszero() then extra = nil
  else
    local k = r / E.new(c.d)
    local minus = true
    for _, m in pairs(k.num.t) do minus = minus and Q.value(m.c) < 0 end
    if minus then k = -k end
    extra = (minus and "-" or "") .. times(c.d, atleast(E.tex(k, c.o)))
  end
  local head = a == 1 and paren(tt) or times(a, atleast(tt))
  add(L, "=", extra and plus(head, extra) or head)
  return L, why or { plain = extra ~= nil, none = extra == nil }, true
end
function I.step(c)
  local f = c.kind == "divides" and step.divides or c.left.term and step.compare or step.accumulate
  local T = table.pack(pcall(f, c))
  if not T[1] then return nil, nil, false, type(T[2]) == "table" and T[2][1] or tostring(T[2]) end
  return table.unpack(T, 2, T.n)
end
return I
