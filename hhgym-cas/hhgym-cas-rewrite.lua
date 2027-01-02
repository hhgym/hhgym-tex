-- hhgym-cas-rewrite.lua -- Terme schrittweise umformen: jede Zeile wendet ein benanntes Gesetz an
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local W = require('hhgym-cas-rewrite')
--   L = W.expand("3(x+2)-(x-1)^2", o)       Klammern aufloesen und zusammenfassen; nil, Fehlertext
--   L = W.factor("2x^2-8", o)               faktorisieren: ausklammern, binomische Formeln, Vieta, gruppieren
--   L = W.substitute("3x^2-2x", { x = "-2" }, o)   einsetzen und ausrechnen: Klammer, Potenz, Punkt, Strich
--       L = { { s = Formel, law = Schluessel, info = Formel }, .. }; die erste Zeile ist die Eingabe; L.t = Ergebnis (Term)
--       law nennt das Gesetz, das zu dieser Zeile fuehrt; W.law(schluessel, o) ist sein Name als Text
--       info: Zusatz zum Gesetz, etwa der ausgeklammerte Faktor
--       o.detail = "more": ein Gesetz je Zeile und Stelle, Zwischenprodukte ausgeschrieben; "less": nur Ergebnis jeder Art
--   n = W.read(s, mode, o)                  Termbaum, der nichts ausrechnet; mode: "poly" (Glieder wie 3x^2 sind Blaetter),
--                                           "plain" (alles bleibt stehen)
--   W.text(n)                               Baum als Text, den W.read wieder liest
--   W.tex(n, o), W.value(n)                 Formel und Wert (Term aus hhgym-cas-expression) eines Baums
--   W.run(n, rules, o, L)                   Regeln anwenden, bis keine mehr passt; rules(n, top) -> Gesetz, neuer Knoten, info
-- Knoten: { k = "leaf", t = Term }, { k = "sum", { s = 1 | -1, n = Knoten }, .. }, { k = "prod", Knoten, .. },
--   { k = "quot", a =, b = }, { k = "pow", a =, e = Knoten }, { k = "call", name =, Knoten, .. }, { k = "raw", tex =, rank =, t = }
-- Jede Zeile wird mit dem Term verglichen, aus dem sie entstanden ist.
local W = {}
local E = require("hhgym-cas-expression")
local M = require("hhgym-cas-multipoly")
local Q = require("hhgym-cas-rational")
local R = require("hhgym-cas-reader")
local B = require("hhgym-cas-combinatorics")
local kernel = E.kernel
local function fail(s) error({ s }, 0) end
function W.protect(f, ...)
  local r = table.pack(xpcall(f, function(e) if type(e)=="string" then e = debug.traceback(e) end return e end, ...))
  if r[1] then return table.unpack(r, 2, r.n) end
  if type(r[2]) ~= "table" then error(r[2], 0) end
  return nil, r[2][1]
end

------------------------------------------------------------------------
-- Namen der Gesetze
------------------------------------------------------------------------
W.laws = {
  distributive = { "Distributivgesetz", "distributive law" },
  each = { "jeden mit jedem multiplizieren", "multiply each by each" },
  binom1 = { "1. binomische Formel", "square of a sum" },
  binom2 = { "2. binomische Formel", "square of a difference" },
  binom3 = { "3. binomische Formel", "difference of squares" },
  binomial = { "binomischer Lehrsatz", "binomial theorem" },
  powerproduct = { "Potenz als Produkt schreiben", "write the power as a product" },
  minus = { "Minusklammer auflösen", "remove the brackets after minus" },
  plus = { "Klammer auflösen", "remove the brackets" },
  combine = { "zusammenfassen", "combine like terms" },
  order = { "ordnen", "rearrange" },
  multiply = { "Faktoren multiplizieren", "multiply the factors" },
  compute = { "ausrechnen", "multiply out" },
  calls = { "Funktionswert berechnen", "evaluate the function" },
  completing = { "quadratische Ergänzung", "complete the square" },
  root = { "Wurzel ziehen", "take the root" },
  powerof = { "Potenz eines Produkts", "power of a product" },
  common = { "ausklammern", "take out the common factor" },
  sign = { "Minuszeichen ausklammern", "take out the minus sign" },
  cubes = { "Summe oder Differenz zweier Kuben", "sum or difference of cubes" },
  vieta = { "Satz von Vieta", "Vieta's formulas" },
  splitmiddle = { "Mittelglied zerlegen", "split the middle term" },
  group = { "paarweise ausklammern", "factor in pairs" },
  bracket = { "Klammer ausklammern", "take out the bracket" },
  zero = { "Nullstelle abspalten", "split off a zero" },
  factorize = { "zerlegen", "factorize" },
  collect = { "gleiche Faktoren als Potenz", "write equal factors as a power" },
  cancel = { "kürzen", "cancel" },
  insert = { "einsetzen", "substitute" },
  brackets = { "Klammern zuerst", "brackets first" },
  powers = { "Potenzen berechnen", "evaluate powers" },
  points = { "Punktrechnung", "multiply and divide" },
  dashes = { "Strichrechnung", "add and subtract" },
}
function W.law(key, o)
  local l = W.laws[key]
  return l and (o and o.lang == "en" and l[2] or l[1]) or key
end

------------------------------------------------------------------------
-- Baum
------------------------------------------------------------------------
local function leaf(t) return { k = "leaf", t = E.new(t) } end
local one = Q.new(1)
W.leaf = leaf
function W.raw(tex, rank, t) return { k = "raw", tex = tex, rank = rank, t = t } end
local function single(t) return #t.num:terms() == 1 and #t.den:terms() == 1 end      -- ein Glied
local function negative(t) return #t.num:terms() > 0 and #t.num:terms() == 1 and Q.cmp(t.num:terms()[1].c, 0) < 0 end
W.single, W.negative = single, negative
-- Summand mit Vorzeichen: ein negatives Blatt wird zu -|Blatt|
local function signedleaf(t, s)
  if single(t) and negative(t) then return { s = -(s or 1), n = leaf(-t) } end
  return { s = s or 1, n = leaf(t) }
end
W.signedleaf = signedleaf
local function summands(t, s)                -- Term als Liste von Summanden in der Reihenfolge der Ausgabe
  local L = {}
  local p = t.num
  if p:iszero() then return { { s = 1, n = leaf(0) } } end
  local d = E.new(t.den)
  for _, m in ipairs(p:terms()) do
    local u = M.new(m.c)
    for v, k in pairs(m.e) do u = u * M.var(v, k) end
    L[#L + 1] = signedleaf(E.new(u) / d, s)
  end
  return L
end
-- wie E.tex ordnet: nach dem Grad in den Buchstaben, dann nach dem Alphabet
local function degree(t)
  local d, V = 0, {}
  for v, k in pairs(t.num:terms()[1] and t.num:terms()[1].e or {}) do if not kernel[v] and v ~= "pi" then d = d + k V[v] = k end end
  return d, V
end
local function sorted(L)
  for i, x in ipairs(L) do x.i = i x.d, x.V = degree(x.n.t) end
  table.sort(L, function(a, b)
    if a.d ~= b.d then return a.d > b.d end
    local N = {}
    for v in pairs(a.V) do N[#N + 1] = v end for v in pairs(b.V) do N[#N + 1] = v end
    table.sort(N)
    for _, v in ipairs(N) do local x, y = a.V[v] or 0, b.V[v] or 0 if x ~= y then return x > y end end
    return a.i < b.i
  end)
  return L
end
function W.sumof(t) local L = sorted(summands(t)) L.k = "sum" return #L == 1 and L[1].s == 1 and L[1].n or L end

local function value(n)
  if n.k == "leaf" or n.k == "raw" then return n.t end
  if n.k == "sum" then local r = E.new(0) for _, x in ipairs(n) do local v = value(x.n) r = x.s > 0 and r + v or r - v end return r end
  if n.k == "prod" then local r = E.new(1) for _, x in ipairs(n) do r = r * value(x) end return r end
  if n.k == "quot" then return value(n.a) / value(n.b) end
  if n.k == "pow" then return value(n.a) ^ value(n.e) end
  local L = {} for i, x in ipairs(n) do L[i] = value(x) end
  return E.apply(n.name, table.unpack(L))
end
W.value = value

-- Baum aus hhgym-cas-reader in Knoten; poly: Glieder zusammenziehen
local greekorname = { pi = true, e = true }
local function convert(t, mode, o)
  local poly = mode == "poly"
  local conv
  local function atom(t) return leaf(E.build(t, o)) end
  local function constant(n) return n.k == "leaf" and n.t:rational() end
  function conv(t)
    local k = t.op
    if k == "num" or k == "name" then return atom(t) end
    if k == "deg" then return atom(t) end
    if k == "neg" then
      local a = conv(t.a)
      if a.k == "leaf" and a.t:rational() and not negative(a.t) then return leaf(-a.t) end
      if a.k == "prod" and constant(a[1]) and not negative(a[1].t) or a.k == "leaf" then return { k = "sum", { s = -1, n = a } } end
      return { k = "sum", { s = -1, n = a } }
    elseif k == "add" or k == "sub" then
      local L = { k = "sum" }
      local a = conv(t.a)
      if a.k == "sum" then for i, x in ipairs(a) do L[i] = x end
      elseif a.k == "leaf" and a.t:rational() and negative(a.t) then L[1] = { s = -1, n = leaf(-a.t) }
      else L[1] = { s = 1, n = a } end
      L[#L + 1] = { s = k == "add" and 1 or -1, n = conv(t.b) }
      return L
    elseif k == "mul" then
      local F, sign, seen = {}, 1, {}         -- 2x*3x: ohne Malzeichen gehoert zusammen
      local function collect(t, first, near)
        if t.op == "mul" and not (t.implicit == nil and not first and not near) then
          collect(t.a, first, near) collect(t.b, false, t.implicit)
          return
        end
        if t.op == "mul" then collect(t.a) collect(t.b) return end
        if first and t.op == "neg" then sign = -1 collect(t.a, true) return end
        local n = conv(t)
        local u, last = n.k == "leaf" and n.t, F[#F]
        local good = u and single(u) and (u.den:const() or poly) and not (u:rational() and negative(u))
        if good and near and mode ~= "power" and last and last.part and not u:rational() and u.num:terms()[1].c == one then
          local free = true
          for v in pairs(u.num:terms()[1].e) do free = free and not seen[v] end
          if free then
            for v in pairs(u.num:terms()[1].e) do seen[v] = true end
            F[#F] = { k = "leaf", t = last.t * u, part = true }
            return
          end
        end
        seen = {}
        if good then for v in pairs(u.num:terms()[1].e) do seen[v] = true end n.part = true end
        F[#F + 1] = n
      end
      collect(t, true)
      local r = #F == 1 and F[1] or { k = "prod", table.unpack(F) }
      return sign < 0 and { k = "sum", { s = -1, n = r } } or r
    elseif k == "pow" then
      local a, e = conv(t.a), conv(t.b)
      local r = e.k == "leaf" and e.t:rational()
      local whole = r and Q.precise(r) and r.d == 1
      if poly and not (whole and r.n >= 0) then return atom(t) end
      if a.k == "leaf" and not a.t:rational() and single(a.t) and a.t.den:const() and whole and r.n >= 0 then
        local m = a.t.num:terms()[1]
        local v, p = next(m.e)
        if not next(m.e, v) and p == 1 and m.c == one and mode ~= "numeric" and mode ~= "power" then return leaf(a.t ^ e.t) end
      end
      return { k = "pow", a = a, e = e }
    elseif k == "div" then
      local a, b = conv(t.a), conv(t.b)
      if a.k == "leaf" and constant(b) and not negative(a.t) and single(a.t) and mode ~= "numeric" and mode ~= "power" then
        if not a.t:rational() or E.tex(a.t / b.t, o) == "\\frac{" .. E.tex(a.t, o) .. "}{" .. E.tex(b.t, o) .. "}" then return leaf(a.t / b.t) end
      end
      if poly then
        if constant(b) then return { k = "prod", leaf(1 / b.t), a } end
        return atom(t)
      end
      if (mode == "fraction" or mode == "power") and a.k == "prod" and a[#a].k ~= "quot" then          -- a/b*c/d: zwei Brueche
        for i = 1, #a - 1 do
          if a[i].k == "quot" then a[#a] = { k = "quot", a = a[#a], b = b } return a end
        end
      end
      return { k = "quot", a = a, b = b }
    elseif k == "call" then
      if poly then return atom(t) end
      local L = { k = "call", name = t.name }
      for i, a in ipairs(t.args) do L[i] = conv(a) end
      return L
    end
    fail("hier ist ein Term gemeint, keine Gleichung oder Bedingung")
  end
  return conv(t)
end
function W.read(s, mode, o)
  if type(s) ~= "string" then return W.sumof(E.new(s)) end
  o = o or {}
  local t, err = R.read(s, E.readoptions(o))
  if not t then fail("Term '" .. s .. "': " .. err) end
  local n
  local ok, bad = E.run(o, function() n = convert(t, mode, o) end)
  if not ok then fail("Term '" .. s .. "': " .. tostring(bad)) end
  return n
end

------------------------------------------------------------------------
-- Formel
------------------------------------------------------------------------
local function paren(s) return (s:find("\\frac", 1, true) or s:find("\\sqrt", 1, true) or s:find("\\left", 1, true)) and "\\left(" .. s .. "\\right)" or "(" .. s .. ")" end
W.paren = paren
local names = { sin = "\\sin", cos = "\\cos", tan = "\\tan", ln = "\\ln", lg = "\\lg", lb = "\\operatorname{lb}", asin = "\\arcsin", acos = "\\arccos", atan = "\\arctan" }
-- zweites Ergebnis: 1 Summe oder negativ, 2 Produkt, 2.5 Bruch, 3 Potenz, 4 einzelnes Zeichen
local function tex(n, o)
  if n.k == "raw" then return n.tex, n.rank or 4 end
  if n.k == "leaf" then
    local s, r = E.tex(n.t, o)
    if s:find("^%-") then return s, 1 end
    if s:find("^%d+$") or s:find("^%d+{,}%d+$") or s:find("^\\?%a+$") or s:find("^\\?%a+_{%w+}$") or s:find("^\\left|") or s == "\\mathrm{e}" then return s, 4 end
    if r == 2 and s:find("^\\?%a+%^{%d+}$") then return s, 3 end
    return s, r or 3
  end
  if n.k == "sum" then
    local out = ""
    for i, x in ipairs(n) do
      local s, r = tex(x.n, o)
      if r < 1.5 and (i > 1 or x.s < 0) then s = paren(s) end
      out = out .. (x.s < 0 and "-" or i > 1 and "+" or "") .. s
    end
    return out, (#n == 1 and n[1].s > 0) and select(2, tex(n[1].n, o)) or 1
  elseif n.k == "prod" then
    local out = ""
    for i, x in ipairs(n) do
      local s, r = tex(x, o)
      if r < 1.5 then s = paren(s) end
      local last = n[i - 1]
      local function base(y) return y.k == "pow" and y.a or y end
      local near = last and last.k == "leaf" and x.k == "leaf" and s:find("^\\?%a+$") and (last.t:rational() or tex(last, o):find("^\\?%a+$")) and not (last.t == x.t) and not (last.t == E.new(1))
      local dot = i > 1 and not (near and not n.dots) and (i > 1 and base(last).k == "leaf" and base(x).k == "leaf" and base(last).t == base(x).t or last.k == "call" and (x.k ~= "call" or x.name == "sqrt") or n.dots or s:find("^%d") or s:find("^\\frac") or n[i - 1].k == "pow" and n[i - 1].a.k == "leaf" and n[i - 1].a.t:rational()
        or x.k == "leaf" and n[i - 1].k == "leaf" or (s:find("^\\left%(%-") or s:find("^%(%-")) and n[i - 1].k ~= "sum" and (x.k ~= "sum" or #x == 1))
      out = out .. (dot and "\\cdot " or out:find("\\%a+$") and s:find("^%a") and " " or "") .. s
    end
    return out, 2
  elseif n.k == "quot" then return "\\frac{" .. tex(n.a, o) .. "}{" .. tex(n.b, o) .. "}", 2.5
  elseif n.k == "pow" then
    local s, r = tex(n.a, o)
    if r < 4 then s = paren(s) end
    return s .. "^{" .. tex(n.e, o) .. "}", 3
  end
  local a = tex(n[1], o)
  if n.name == "sqrt" then return "\\sqrt{" .. a .. "}", 3.5
  elseif n.name == "root" then return "\\sqrt[" .. tex(n[2], o) .. "]{" .. a .. "}", 3.5
  elseif n.name == "cbrt" then return "\\sqrt[3]{" .. a .. "}", 3.5
  elseif n.name == "abs" then return "\\left|" .. a .. "\\right|", 4
  elseif n.name == "exp" then return "\\mathrm{e}^{" .. a .. "}", 3
  elseif n.name == "log" then return "\\log_{" .. a .. "}" .. paren((tex(n[2], o))), 3.5
  elseif n.name == "factorial" then return (select(2, tex(n[1], o)) < 4 and paren(a) or a) .. "!", 3.5 end
  return (names[n.name] or "\\operatorname{" .. n.name .. "}") .. paren(a), 3.5
end
function W.tex(n, o) return tex(n, o or {}) end
-- Baum als Eingabe fuer hhgym-cas-reader
function W.text(n)
  if n.k == "leaf" or n.k == "raw" then return "(" .. E.text(n.t) .. ")" end
  if n.k == "sum" then local s = "" for _, x in ipairs(n) do s = s .. (x.s < 0 and "-" or "+") .. W.text(x.n) end return "(" .. s:gsub("^%+", "") .. ")" end
  if n.k == "prod" then local L = {} for i, x in ipairs(n) do L[i] = W.text(x) end return "(" .. table.concat(L, "*") .. ")" end
  if n.k == "quot" then return "(" .. W.text(n.a) .. "/" .. W.text(n.b) .. ")" end
  if n.k == "pow" then return "(" .. W.text(n.a) .. "^" .. W.text(n.e) .. ")" end
  local L = {} for i, x in ipairs(n) do L[i] = W.text(x) end
  return n.name .. "(" .. table.concat(L, ",") .. ")"
end

------------------------------------------------------------------------
-- Regeln anwenden
------------------------------------------------------------------------
-- die naechste Stelle von innen nach aussen und von links nach rechts
local function children(n, f)                -- Kopie mit f(Kind), falls sich etwas aendert
  local r, changed = { }, false
  for k, v in pairs(n) do r[k] = v end
  local function one_(v) local w = f(v) if w ~= v then changed = true end return w end
  if n.k == "sum" then for i, x in ipairs(n) do local w = one_(x.n) if w ~= x.n then r[i] = { s = x.s, n = w } end end
  elseif n.k == "prod" or n.k == "call" then for i, x in ipairs(n) do r[i] = one_(x) end
  elseif n.k == "quot" then r.a, r.b = one_(n.a), one_(n.b)
  elseif n.k == "pow" then r.a, r.e = one_(n.a), one_(n.e) end
  return changed and r or n
end
local function flat(n)                        -- Summe in der Summe ohne Klammer, wenn eine Regel sie dort erzeugt hat
  if n.k == "sum" then
    local L, hit = { k = "sum" }, false
    for _, x in ipairs(n) do
      if x.n.k == "sum" and x.n.open and (x.s > 0 or #x.n == 1) then hit = true for _, y in ipairs(x.n) do L[#L + 1] = { s = x.s * y.s, n = y.n } end
      else L[#L + 1] = x end
    end
    if hit then L.open = n.open n = L end
  elseif n.k == "prod" then
    local L, hit = { k = "prod", dots = n.dots }, false
    for _, x in ipairs(n) do if x.k == "prod" then hit = true for _, y in ipairs(x) do L[#L + 1] = y end else L[#L + 1] = x end end
    if hit then n = L end
  end
  return n
end
function W.step(n, rules, o)
  local law, info
  local more = o.detail == "more"            -- hold: bleibt stehen, bis der Knoten darueber an der Reihe ist
  local function search(n, top)               -- erstes Gesetz
    if law or n.hold then return end
    children(n, function(c) search(c) return c end)
    if not law then local l, r, i = rules(n, top, o) if l and r then law, info = l, i end end
  end
  search(n, true)
  if not law then return nil end
  local done = false
  local function go(n, top)
    if n.hold then return n end
    local r = children(n, function(c) return go(c) end)
    if r ~= n then return flat(r) end
    if more and done and law ~= "compute" then return n end
    local l, new = rules(n, top, o)
    if l == law and new then done = true return new end
    return n
  end
  return go(n, true), law, info
end
function W.run(n, rules, o, L)
  L = L or { { s = tex(n, o) } }
  local t = value(n)
  local seen = { [L[#L].s] = true }
  for _ = 1, 200 do
    local r, law, info = W.step(n, rules, o)
    if not r then break end
    if E.equal(value(r), t) == false then error("hhgym-cas-rewrite: " .. law .. " aendert den Wert von " .. tex(n, o)) end
    local s = tex(r, o)
    if s ~= L[#L].s then
      if seen[s] then error("hhgym-cas-rewrite: im Kreis bei " .. s) end
      seen[s] = true
      L[#L + 1] = { s = s, law = law, info = info, n = r }
    end
    n = r
  end
  L.t, L.n = t, n
  return L
end

------------------------------------------------------------------------
-- Ausmultiplizieren
------------------------------------------------------------------------
local function leaves(n) for _, x in ipairs(n) do if x.n.k ~= "leaf" then return false end end return true end
local function id(t)                          -- gleichartige Glieder
  local L = {}
  if not single(t) then return E.text(t) end
  for v, k in pairs(t.num:terms()[1].e) do L[#L + 1] = v .. "^" .. k end
  for v, k in pairs(t.den:terms()[1].e) do L[#L + 1] = v .. "^-" .. k end
  table.sort(L)
  return table.concat(L, "*")
end
local function repeated(n)
  local seen = {}
  for _, x in ipairs(n) do local i = id(x.n.t) if seen[i] or x.n.t:iszero() and #n > 1 then return true end seen[i] = true end
  return false
end
local function opened(L) L.k, L.open = "sum", true return L end
local function times(x, y, o)                 -- Produkt zweier Glieder {s, n}
  if o.detail == "more" and not (x.n.t == E.new(1)) and not (y.n.t == E.new(1)) then return { s = x.s * y.s, n = { k = "prod", dots = true, x.n, y.n } } end
  return signedleaf(x.n.t * y.n.t, x.s * y.s)
end
local function power(n, e) return e == 1 and n or { k = "pow", a = n, e = leaf(e) } end
-- a^n b^m mit Zahl davor als Blatt oder ausgeschrieben
local function term(x, ex, y, ey, c, s, o)
  if o.detail == "more" then
    local L = { k = "prod", dots = true }
    if c ~= 1 then L[1] = leaf(c) end
    if ex > 0 then L[#L + 1] = power(x, ex) end
    if ey > 0 then L[#L + 1] = power(y, ey) end
    return { s = s, n = #L == 1 and L[1] or L }
  end
  return signedleaf(x.t ^ ex * y.t ^ ey * c, s)
end
local function plainsum(n) return n.k == "sum" and leaves(n) and #n > 1 end
local function expand1(n, top, o)
  if n.k == "pow" then
    local e = n.e.k == "leaf" and n.e.t:rational()
    if not e or e.d ~= 1 or e.n < 0 then return nil end
    e = e.n
    if n.a.k == "leaf" then return "powerof", signedleaf(n.a.t ^ e).s < 0 and { k = "sum", open = true, signedleaf(n.a.t ^ e) } or leaf(n.a.t ^ e) end
    if n.a.k == "sum" and #n.a == 1 and n.a[1].n.k == "leaf" then
      local x = signedleaf((n.a[1].n.t * n.a[1].s) ^ e)
      return "powerof", x.s < 0 and opened { x } or x.n
    end
    if not plainsum(n.a) or e < 2 then return nil end
    if #n.a == 2 then
      local x, y = n.a[1], n.a[2]
      local L = {}
      for i = 0, e do
        local s = (x.s ^ (e - i) * y.s ^ i) > 0 and 1 or -1
        L[i + 1] = term(x.n, e - i, y.n, i, math.tointeger(tonumber(tostring(B.binomial(e, i)))), s, o)
      end
      return e > 2 and "binomial" or x.s * y.s > 0 and "binom1" or "binom2", opened(L)
    end
    local L = { k = "prod" } for i = 1, e do L[i] = n.a end
    return "powerproduct", L
  elseif n.k == "prod" then
    -- Glieder zuerst miteinander
    local single_, sums = {}, {}
    for i, x in ipairs(n) do
      if x.k == "leaf" or x.k == "sum" and #x == 1 and x[1].n.k == "leaf" then single_[#single_ + 1] = i
      elseif plainsum(x) then sums[#sums + 1] = i else return nil end
    end
    if #single_ + #sums < 2 then return "plus", n[1] end
    if #single_ > 1 or #single_ == 1 and n[single_[1]].k == "sum" then
      local p = E.new(1)
      for _, i in ipairs(single_) do p = p * value(n[i]) end
      local x = signedleaf(p)
      local L = { k = "prod", x.n }
      if #sums > 0 and x.n.t == E.new(1) then L = { k = "prod" } end
      for _, i in ipairs(sums) do L[#L + 1] = n[i] end
      local r = #L == 1 and L[1] or L
      return "multiply", x.s < 0 and { k = "sum", open = true, { s = -1, n = r } } or r
    end
    local a, b, rest, place = n[1], n[2], { k = "prod" }, 1
    if #sums > 1 then
      a, b = n[sums[1]], n[sums[2]]
      for i, x in ipairs(n) do if i == sums[1] then place = #rest + 1 elseif i ~= sums[2] then rest[#rest + 1] = x end end
    end
    local law, L = nil, {}
    if #sums == 1 then
      law = "distributive"
      if a.k == "sum" then for i, x in ipairs(a) do L[i] = times(x, { s = 1, n = b }, o) end
      else for i, x in ipairs(b) do L[i] = times({ s = 1, n = a }, x, o) end end
    else
      if #a == 2 and #b == 2 then                                   -- (u+v)(u-v)
        for i = 1, 2 do for j = 1, 2 do
          local p, q, r, s = a[i], a[3 - i], b[j], b[3 - j]
          if not law and p.n.t == r.n.t and p.s == r.s and q.n.t == s.n.t and q.s == -s.s and not p.n.t:iszero() then
            law = "binom3"
            L = { term(p.n, 2, q.n, 0, 1, 1, o), term(q.n, 2, p.n, 0, 1, -1, o) }
          end
        end end
        if not law and a[1].n.t == b[1].n.t and a[2].n.t == b[2].n.t and a[1].s == b[1].s and a[2].s == b[2].s then
          law, L = "powerproduct", nil                              -- (u+v)(u+v)
        end
      end
      if L == nil then
        local r = { k = "pow", a = a, e = leaf(2) }
        if #rest > 0 then table.insert(rest, place, r) r = rest end
        return "collect", r
      end
      if not law then
        law = "each"
        for _, x in ipairs(a) do for _, y in ipairs(b) do L[#L + 1] = times(x, y, o) end end
      end
    end
    local r = opened(L)
    if #rest > 0 then r.open = nil table.insert(rest, place, r) return law, rest end
    return law, r
  elseif n.k == "sum" then
    if #n == 1 and n[1].s > 0 then return "plus", n[1].n end
    for _, x in ipairs(n) do if x.n.k ~= "leaf" and x.n.k ~= "sum" then return nil end end
    for _, x in ipairs(n) do
      if x.n.k == "sum" then
        local l = x.s < 0 and #x.n > 1 and "minus" or "plus"
        for _, y in ipairs(n) do if y.n.k == "sum" and y.s < 0 and #y.n > 1 then l = "minus" end end
        local L = {}
        for _, y in ipairs(n) do
          if y.n.k == "sum" then for _, z in ipairs(y.n) do L[#L + 1] = { s = y.s * z.s, n = z.n } end else L[#L + 1] = y end
        end
        return l, opened(L)
      end
    end
    if repeated(n) then
      if o.detail == "more" and top and not n.grouped then          -- gleichartige Glieder nebeneinander
        local L = sorted { table.unpack(n) }
        local moved = false
        for i, x in ipairs(L) do moved = moved or x ~= n[i] end
        if moved then L.grouped = true return "order", (function() opened(L) return L end)() end
      end
      local r = W.sumof(value(n))
      if r.k == "sum" then r.open = true end
      return "combine", r
    end
    if top and tex(W.sumof(value(n)), o) ~= tex(n, o) then local r = W.sumof(value(n)) if r.k == "sum" then r.open = true end return "order", r end
  end
end
function W.expandrules(n, top, o)
  local law, r, info = expand1(n, top, o)
  if o.detail == "more" and (law == "multiply" or law == "powerof") then law = "compute" end
  return law, r, info
end
local function shorten(L)                     -- detail=less: aufeinanderfolgende Klammer- und Ordnungsschritte zusammen
  local r = { L[1] }
  for i = 2, #L do
    local a = L[i]
    local brackets = a.law == "minus" or a.law == "plus" or a.law == "order" or a.law == "multiply" or a.law == "combine"
    if brackets and #r > 1 and (r[#r].bundle or i == #L) and r[#r].bundle then r[#r] = { s = a.s, law = a.law == "combine" and "combine" or r[#r].law, bundle = true, n = a.n }
    else a.bundle = brackets r[#r + 1] = a end
  end
  r.t, r.n = L.t, L.n
  return r
end
function W.expand(s, o)
  o = o or {}
  return W.protect(function()
    local n = W.read(s, "poly", o)
    local L = W.run(n, W.expandrules, o)
    if L.t.den:const() == nil and #L.t.den:terms() > 1 then
      local r = E.tex(L.t, o)
      if r ~= L[#L].s then L[#L + 1] = { s = r, law = "combine" } end
    end
    return o.detail == "less" and shorten(L) or L
  end)
end

------------------------------------------------------------------------
-- Faktorisieren
------------------------------------------------------------------------
local function rootof(t)                      -- u mit u^2 = t fuer ein Glied mit Quadratzahl, sonst nil
  local m = t.num:terms()[1]
  for _, k in pairs(m.e) do if k % 2 == 1 then return nil end end
  if Q.cmp(m.c, 0) < 0 then return nil end
  local u = E.apply("sqrt", E.new(m.c))
  if not u:rational() then return nil end
  for v, k in pairs(m.e) do u = u * E.var(v) ^ (k // 2) end
  return u
end
local function cuberoot(t)
  local m = t.num:terms()[1]
  for _, k in pairs(m.e) do if k % 3 ~= 0 then return nil end end
  local c = m.c
  if c.d ~= 1 or type(c.n) ~= "number" then return nil end
  local r = math.floor(math.abs(c.n) ^ (1 / 3) + 0.5)
  if r ^ 3 ~= math.abs(c.n) then return nil end
  local u = E.new(c.n < 0 and -r or r)
  for v, k in pairs(m.e) do u = u * E.var(v) ^ (k // 3) end
  return u
end
local function monomials(t) local L = {} for i, x in ipairs(sorted(summands(t))) do L[i] = x.n.t * x.s end return L end
-- groesster gemeinsamer Faktor der Glieder
local function content(T)
  local p = M.new(0)
  for _, t in ipairs(T) do p = p + t.num end
  local k = p:primitive()
  local g = E.new(k):rational()
  local neg = Q.cmp(g, 0) < 0
  local c, low = E.new(neg and -g or g), nil
  for _, t in ipairs(T) do
    local e = t.num:terms()[1].e
    if not low then low = {} for v, n in pairs(e) do low[v] = n end
    else for v, n in pairs(low) do low[v] = math.min(n, e[v] or 0) end end
  end
  for v, n in pairs(low) do if n > 0 and not (kernel[v] and kernel[v].fn == "pow") then c = c * E.var(v) ^ n end end
  return c
end
W.content = content
-- Produkt aus c und Faktoren {t, m} als Knoten und als Formel
function W.productof(c, L, special)
  local n = { k = "prod" }
  local sign = negative(c)
  local a = sign and -c or c
  if not (a == E.new(1)) then n[1] = leaf(a) end
  for i, f in ipairs(L) do
    local b = special and special[i] and W.raw(special[i], 1) or W.sumof(f.t)
    n[#n + 1] = f.m > 1 and { k = "pow", a = b, e = leaf(f.m) } or b
  end
  if #n == 0 then return leaf(c) end
  local r = #n == 1 and n[1] or n
  return sign and { k = "sum", { s = -1, n = r } } or r
end
function W.factored(t)                       -- Term ohne Variablen im Nenner als Produkt
  local t = E.new(t)
  if t:rational() or single(t) then return negative(t) and { k = "sum", { s = -1, n = leaf(-t) } } or leaf(t) end
  local c, L = nil, {}
  local Z = E.factor(t)
  c = E.new(Z.c)
  for _, f in ipairs(Z) do
    if single(f.t) then c = c * f.t ^ f.m
    else
      local p = f.t
      local T = W.sumof(p)
      if T.k == "sum" and T[1].s < 0 then p = -p if f.m % 2 == 1 then c = -c end end
      L[#L + 1] = { t = p, m = f.m }
    end
  end
  return W.productof(c, L)
end
local function producttex(c, L, o, special) return (tex(W.productof(c, L, special), o)) end
local function factorstep(f, o)               -- Gesetz, Zwischenzeile, info, c, { Faktoren }
  local t = f.t
  local T = monomials(t)
  if #T < 2 then return nil end
  local function a_plus(a, b) return a + b end
  local c = content(T)
  if negative(T[1]) then
    if not (c == E.new(1)) then return "common", nil, (E.tex(-c, o)), -c, { -t / c } end
    return "sign", nil, nil, E.new(-1), { -t }
  end
  if not (c == E.new(1)) then
    local mid = {}
    for i, u in ipairs(T) do local x = signedleaf(u / c) mid[i] = { s = x.s, n = x.n.t == E.new(1) and { k = "prod", dots = true, leaf(c), leaf(1) } or { k = "prod", dots = true, leaf(c), x.n } } end
    mid.k = "sum"
    return "common", tex(mid, o), (E.tex(c, o)), c, { t / c }
  end
  if #T == 2 then
    local a, b = rootof(T[1]), rootof(-T[2])
    if a and b then
      return "binom3", tex({ k = "sum", { s = 1, n = power(leaf(a), 2) }, { s = -1, n = power(leaf(b), 2) } }, o), nil, E.new(1), { a + b, a - b }
    end
    a, b = cuberoot(T[1]), cuberoot(T[2])
    if a and b then return "cubes", nil, nil, E.new(1), { a + b, a * a - a * b + b * b } end
  elseif #T == 3 then
    local a, b = rootof(T[1]), rootof(T[3])
    if a and b then
      for s = 1, -1, -2 do
        if T[2] == a * b * (2 * s) then
          local mid = { k = "sum", { s = 1, n = power(leaf(a), 2) }, { s = s, n = { k = "prod", dots = true, leaf(2), leaf(a), leaf(b) } }, { s = 1, n = power(leaf(b), 2) } }
          return s > 0 and "binom1" or "binom2", tex(mid, o), nil, E.new(1), { a + b * s, a + b * s }
        end
      end
    end
  end
  local V = E.symbols(t)
  local P, n
  if #V == 1 then P, n = E.poly(t, V[1]) end
  if #V == 1 and #t.num:vars() == 1 and n then
    local x = E.var(V[1])
    if n > 2 and n % 2 == 0 and not P[n // 2]:iszero() then      -- a x^(2k) + b x^k + c
      local plain = true
      for k = 1, n - 1 do if k ~= n // 2 then plain = plain and P[k]:iszero() end end
      if plain then P = { [0] = P[0], P[n // 2], P[n] } x, n = x ^ (n // 2), 2 end
    end
    if n == 2 and not P[1]:iszero() then
      local a, b, d = P[2]:rational(), P[1]:rational(), P[0]:rational()
      local whole = a and b and d and a.d == 1 and b.d == 1 and d.d == 1 and type(a.n) == "number" and type(d.n) == "number"
      if whole then
        local D = b.n * b.n - 4 * a.n * d.n
        local r = D >= 0 and math.floor(math.sqrt(D) + 0.5)
        if r and r * r == D then
          local u, v = (b.n + r) // 2, (b.n - r) // 2         -- u + v = b, u v = a c
          local function br(k) return k < 0 and "(" .. k .. ")" or tostring(k) end
          if a.n == 1 then
            return "vieta", nil, br(u) .. "+" .. br(v) .. "=" .. b.n .. ",\\;" .. br(u) .. "\\cdot " .. br(v) .. "=" .. d.n, E.new(1), { x + u, x + v }
          end
          -- Mittelglied so zerlegen, dass sich paarweise ausklammern laesst
          local m1, m2 = u, v
          local S1 = { k = "sum", signedleaf(x ^ 2 * a.n), signedleaf(x * m1), signedleaf(x * m2), signedleaf(E.new(d.n)) }
          local g1 = content { x ^ 2 * a.n, x * m1 }
          local q = (x ^ 2 * a.n + x * m1) / g1
          local g2 = (x * m2 + d.n) / q
          return "splitmiddle", tex(S1, o), br(u) .. "+" .. br(v) .. "=" .. b.n .. ",\\;" .. br(u) .. "\\cdot " .. br(v) .. "=" .. a.n * d.n, E.new(1), { q, g1 + g2 },
            { law = "group", s = tex({ k = "sum", { s = 1, n = { k = "prod", leaf(g1), W.sumof(q) } }, { s = negative(g2) and -1 or 1, n = { k = "prod", leaf(negative(g2) and -g2 or g2), W.sumof(q) } } }, o) }
        end
      end
    end
  end
  if #T == 4 then
    for _, p in ipairs { { 1, 2, 3, 4 }, { 1, 3, 2, 4 }, { 1, 4, 2, 3 } } do
      local a, b = { T[p[1]], T[p[2]] }, { T[p[3]], T[p[4]] }
      local c1, c2 = content(a), content(b)
      local g, h = (a[1] + a[2]) / c1, (b[1] + b[2]) / c2
      if h == -g then h, c2 = g, -c2 end
      if g == h and #g.num:terms() == 2 then
        local function part(c, s) local r = c == E.new(1) and W.sumof(g) or { k = "prod", leaf(c), W.sumof(g) } return { s = s, n = r } end
        return "group", tex({ k = "sum", part(c1, 1), part(negative(c2) and -c2 or c2, negative(c2) and -1 or 1) }, o), nil, E.new(1), { g, c1 + c2 }, { law = "bracket" }
      end
    end
  end
  local Z = E.factor(t)
  local count = 0
  for _, z in ipairs(Z) do count = count + z.m end
  if count < 2 then return nil end
  for _, z in ipairs(Z) do                     -- quadratisch in x^2 und aehnliches: E.factor; sonst Nullstelle abspalten
    local A, d
    if #V == 1 then A, d = E.poly(z.t, V[1]) end
    if d == 1 and #V == 1 then
      local u = -A[0] / A[1]
      return "zero", nil, E.tex(E.var(V[1]), o) .. "=" .. E.tex(u, o), E.new(1), { z.t, t / z.t }
    end
  end
  local z = Z[1].t
  return "factorize", nil, nil, E.new(1), { z, t / z }
end
function W.factor(s, o)
  o = o or {}
  return W.protect(function()
    local L = {}
    local t
    if type(s) == "string" then
      local n = W.read(s, "poly", o)
      if n.k == "sum" and leaves(n) and not repeated(n) then L[1], t = { s = tex(n, o) }, value(n)
      else
        L = W.run(n, W.expandrules, o)
        t = L.t
      end
    else t = E.new(s) L[1] = { s = E.tex(t, o) } end
    if t.den:const() == nil then fail("der Term hat Variablen im Nenner") end
    local c, F = E.new(1), { { t = t, m = 1 } }
    if single(t) then L.t = t return L end
    local function put(law, info, special) 
      local w = producttex(c, F, o, special)
      if w ~= L[#L].s then L[#L + 1] = { s = w, law = law, info = info } end
    end
    for _ = 1, 50 do
      local hit
      for i, f in ipairs(F) do
        if not f.done then
          local law, mid, info, k, N, extra = factorstep(f, o)
          if not law then f.done = true
          else
            hit = true
            local wanted = o.detail == "more" and law ~= "group" or law == "splitmiddle" or law == "group"
            if mid and wanted then
              if extra then put(law, info, { [i] = mid }) law, info = extra.law, nil else put(nil, nil, { [i] = mid }) end
            end
            if extra and extra.s then put(extra.law, nil, { [i] = extra.s }) law = "bracket" end
            c = c * k ^ f.m
            table.remove(F, i)
            if #N == 2 and N[1] == N[2] then table.insert(F, i, { t = N[1], m = 2 * f.m })
            else for j = #N, 1, -1 do table.insert(F, i, { t = N[j], m = f.m }) end end
            put(law, info)
            break
          end
        end
      end
      if not hit then break end
    end
    -- gleiche Faktoren zusammen, konstante nach vorn
    local G = {}
    for _, f in ipairs(F) do
      local found
      for _, g in ipairs(G) do if g.t == f.t then g.m = g.m + f.m found = true elseif g.t == -f.t then g.m = g.m + f.m if f.m % 2 == 1 then c = -c end found = true end end
      if not found then G[#G + 1] = { t = f.t, m = f.m } end
    end
    F = G
    put("collect")
    L.t, L.factors, L.c = t, F, c
    local p = c
    for _, f in ipairs(F) do p = p * f.t ^ f.m end
    if E.equal(p, t) == false then error("hhgym-cas-rewrite: falsche Zerlegung") end
    L.prime = #F == 1 and F[1].m == 1 and c == E.new(1)
    return L
  end)
end

------------------------------------------------------------------------
-- Einsetzen und ausrechnen
------------------------------------------------------------------------
local function literal(n) return n.k == "leaf" or n.k == "raw" end
local function evaluate(law)
  return function(n, top, o)
    local function good(list) for _, x in ipairs(list) do if not literal(x) then return false end end return true end
    local r
    if n.k == "pow" then if law == "powers" and literal(n.a) and literal(n.e) then r = value(n) end
    elseif n.k == "call" then if law == ((n.name:find("^sqrt$") or n.name:find("root$") or n.name == "cbrt") and "root" or "calls") and good(n) then r = value(n) end
    elseif n.k == "quot" then if law == "points" and literal(n.a) and literal(n.b) then r = value(n) end
    elseif n.k == "prod" then if law == "points" and good(n) then r = value(n) end
    elseif n.k == "sum" then
      local list = {} for i, x in ipairs(n) do list[i] = x.n end
      if (top and law == "dashes" or not top and law == "brackets") and good(list) then r = value(n) end
    end
    if not r then return nil end
    return law, leaf(r)
  end
end
function W.evaluate(n, o, L)                  -- Zahlenterm: Klammer, Potenz, Punkt, Strich
  L = L or { { s = tex(n, o) } }
  local t = value(n)
  for _ = 1, 100 do
    local r, law
    for _, l in ipairs { "brackets", "root", "calls", "powers", "points", "dashes" } do
      r, law = W.step(n, evaluate(l), o)
      if r then break end
    end
    if not r then break end
    local s = tex(r, o)
    if s ~= L[#L].s then L[#L + 1] = { s = s, law = law } end
    n = r
  end
  L.t = t
  return L
end
local function replace(n, env)
  if n.k == "leaf" then
    local t = n.t
    if t:rational() then return n end
    if single(t) and t.den:const() then        -- 3x^2y mit Zahlen als Produkt stehen lassen
      local m, hit = t.num:terms()[1], false
      for v in pairs(m.e) do hit = hit or env[v] ~= nil end
      local N = {}
      for v in pairs(m.e) do N[#N + 1] = v end
      table.sort(N)
      if hit then
        local L = { k = "prod" }
        if m.c ~= one then L[1] = leaf(E.new(m.c)) end
        for _, v in ipairs(N) do L[#L + 1] = power(env[v] and (env[v].k == "sum" and env[v] or env[v]) or leaf(E.var(v)), m.e[v]) end
        return #L == 1 and L[1] or L
      end
    end
    return n
  end
  return children(n, function(c) return replace(c, env) end)
end
W.replace = replace                      -- W.replace(Baum, { x = Knoten })
function W.substitute(s, env, o)
  o = o or {}
  return W.protect(function()
    local n = W.read(s, "numeric", o)
    local N, free = {}, false
    for v, w in pairs(env) do
      N[v] = type(w) == "string" and W.read(w, "numeric", o) or E.is(w) and leaf(w) or leaf(E.new(w))
      if N[v].k ~= "leaf" and #E.symbols(value(N[v])) == 0 then N[v] = leaf(value(N[v])) end
      if #E.symbols(value(N[v])) > 0 then free = true end
    end
    local L = { { s = tex(n, o) } }
    local r = replace(n, N)
    L[2] = { s = tex(r, o), law = "insert" }
    if #E.symbols(value(r)) > 0 or free then    -- Terme eingesetzt: weiter wie beim Ausmultiplizieren
      local M_ = W.run(W.read(s, "poly", o), function() end, o)
      local p = {}
      for v, w in pairs(env) do p[v] = type(w) == "string" and W.read(w, "poly", o) or leaf(E.new(w)) end
      W.run(replace(M_.n, p), W.expandrules, o, L)
      L.t = value(r)
      return L
    end
    return W.evaluate(r, o, L)
  end)
end
return W
