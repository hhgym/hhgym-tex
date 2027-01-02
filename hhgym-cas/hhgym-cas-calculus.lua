-- hhgym-cas-calculus.lua -- Ableitungen, Grenzwerte und Reihen von Termen (Integrale: hhgym-cas-integral)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local C = require('hhgym-cas-calculus')
--   d, B = C.diff(t, "x", n)           n-te Ableitung (n = 1) eines Terms aus hhgym-cas-expression oder eines Textes; B: Liste von
--                                      Bedingungen a ~= 0, wenn |a| abgeleitet wurde; nil, Fehlertext
--   C.gradient(t, {"x","y"}), C.hessian(t, {"x","y"})         Liste und Matrix der partiellen Ableitungen
--   C.diffsteps("x^2 sin(x)", "x", o)  Rechenweg: { { rule = "product" | "quotient" | "chain", tex = Formel }, .. , Ergebnis }
--   r = C.limit(t, "x", a, side, o)    a: Term, Zahl, "inf" oder "-inf"; side "+" (von rechts), "-" (von links) oder nil
--       r.kind = "finite" (r.t), "inf", "-inf", "none" (kein Grenzwert; r.left, r.right, falls es einseitige gibt),
--                "undefined" (dort ist der Term nicht definiert) oder "open" (nicht bestimmt, r.why)
--       o.positive = { "k" }: diese Parameter sind positiv
--       r.side: der Term ist nur auf dieser Seite definiert, r.t gilt dort
--   C.limittex(s, "x", a, side, o)     \lim ... = Ergebnis
--   C.shorttex(t, o)                   kuerzeste von mehreren Schreibweisen eines Ergebnisses
--   L = C.series(t, "x", a, n)         Reihe um a bis (x-a)^n: Liste { k = Hochzahl (Bruch), c = Koeffizient }, bei a = "inf"
--                                      Potenzen von 1/x; nil, Fehlertext;  C.seriestex(L, "x", a, o)
-- Grenzwerte entstehen aus Entwicklungen an der Stelle nach Potenzen, Logarithmen und e-Funktionen und werden zur
-- Kontrolle mit Zahlen nahe der Stelle verglichen.
local C = {}
local E = require("hhgym-cas-expression")
local Q = require("hhgym-cas-rational")
local R = require("hhgym-cas-reader")
local kernel = E.kernel
local new, apply = E.new, E.apply
local function fail(s) error({ s }, 0) end
local function protect(f, ...)
  local r = table.pack(pcall(f, ...))
  if r[1] then return table.unpack(r, 2, r.n) end
  if type(r[2]) ~= "table" then error(r[2], 0) end
  return nil, r[2][1]
end
local has = E.has
C.has = has

------------------------------------------------------------------------
-- Ableitungen
------------------------------------------------------------------------
local function poly(p) return new(p) end
local derive
local rules = {
  sqrt = function(a, v) return 1 / (2 * v) end,
  root = function(a, v, k) return v / (a * k.n) end,
  sin = function(a) return apply("cos", a) end, cos = function(a) return -apply("sin", a) end,
  exp = function(a, v) return v end, ln = function(a) return 1 / a end,
  lg = function(a) return 1 / (a * apply("ln", 10)) end, lb = function(a) return 1 / (a * apply("ln", 2)) end,
  asin = function(a) return 1 / apply("sqrt", 1 - a * a) end, acos = function(a) return -1 / apply("sqrt", 1 - a * a) end,
  atan = function(a) return 1 / (1 + a * a) end, acot = function(a) return -1 / (1 + a * a) end,
  sinh = function(a) return apply("cosh", a) end, cosh = function(a) return apply("sinh", a) end, tanh = function(a, v) return 1 - v * v end,
}
local function kernelderivative(v, x, B)
  local k = kernel[v]
  local a = k.a
  local da = derive(a, x, B)
  if k.fn == "pow" then                    -- a^b
    local db = derive(k.b, x, B)
    local s = db:iszero() and new(0) or db * apply("ln", a)
    return E.var(v) * (da:iszero() and s or s + k.b * da / a)
  elseif k.fn == "log" then                -- Logarithmus von b zur Basis a
    local s = derive(k.b, x, B) / (k.b * apply("ln", a))
    return da:iszero() and s or s - E.var(v) * da / (a * apply("ln", a))
  end
  if da:iszero() then return da end
  if k.fn == "abs" then
    if B then B[#B + 1] = { t = a, rel = "~=" } end
    return da * E.var(v) / a
  end
  if not rules[k.fn] then fail("diese Funktion laesst sich nicht ableiten: " .. k.fn) end
  return da * rules[k.fn](a, E.var(v), k)
end
function derive(t, x, B)
  local function d(p)
    local r = new(0)
    for _, v in ipairs(p:vars()) do
      if v == x then r = r + poly(p:diff(v))
      elseif kernel[v] and has(E.var(v), x) then r = r + poly(p:diff(v)) * kernelderivative(v, x, B) end
    end
    return r
  end
  local dn = d(t.num)
  if t.den:const() then return dn / poly(t.den) end
  local dd = d(t.den)
  if dd:iszero() then return dn / poly(t.den) end
  return (dn * poly(t.den) - poly(t.num) * dd) / (poly(t.den) ^ 2)
end
function C.diff(t, x, n)
  return protect(function()
    t = new(t)
    local B = {}
    for _ = 1, n or 1 do t = derive(t, x, B) end
    return t, B
  end)
end
function C.gradient(t, names) local L = {} for i, v in ipairs(names) do L[i] = derive(new(t), v) end return L end
function C.hessian(t, names)
  local H = {}
  for i, v in ipairs(names) do H[i] = C.gradient(derive(new(t), v), names) end
  return H
end

-- kuerzeste Form eines Ergebnisses: ausmultipliziert, faktorisiert oder nur der Nenner faktorisiert
function C.shorttex(t, o)
  t = new(t)
  local best = E.tex(t, o)
  local L = { E.factortex(t, o) }
  if #t.den:terms() > 1 then
    local a, sg = poly(t.num), ""
    if #t.num:terms() == 1 and E.tex(a, o):sub(1, 1) == "-" then a, sg = -a, "-" end
    L[2] = sg .. "\\frac{" .. E.tex(a, o) .. "}{" .. E.factortex(poly(t.den), o) .. "}"
  end
  local limit = #best * 0.85
  if L[2] and #L[2] <= #best then best, limit = L[2], #L[2] * 0.85 end
  for i = #L, 1, -1 do if #L[i] < limit then best, limit = L[i], #L[i] end end
  return best
end
-- Baum als Formel, ohne ihn auszumultiplizieren; zweites Ergebnis: Rang wie bei E.tex
local functions = { sin = "\\sin", cos = "\\cos", tan = "\\tan", ln = "\\ln" }
local function treetex(n, val, o)
  local function go(n)
    local k = n.op
    local function wrap(m, least) local s, r = go(m) return r < least and "\\left(" .. s .. "\\right)" or s, r end
    if k == "add" or k == "sub" then
      local a, b = go(n.a), wrap(n.b, k == "sub" and 1.5 or 1)
      return a .. (k == "add" and (b:sub(1, 1) == "-" and "" or "+") or "-") .. b, 1
    elseif k == "neg" then return "-" .. wrap(n.a, 1.5), 1
    elseif k == "mul" then
      local a, ra = go(n.a)                      -- ein Minus ganz vorn braucht keine Klammer: -2x
      if ra < 1.5 and not (n.a.op == "neg" and (n.a.a.op == "num" or n.a.a.op == "name")) then a, ra = "\\left(" .. a .. "\\right)", 2 end
      local b = wrap(n.b, 1.5)
      if ra < 1.5 then return a .. (b:find("^[%d-]") and "\\cdot " or "") .. b, 1 end
      return a .. (b:find("^[%d-]") and "\\cdot " or "") .. b, 2
    elseif k == "div" then return "\\frac{" .. go(n.a) .. "}{" .. go(n.b) .. "}", 2.5
    elseif k == "mod" then return wrap(n.a, 2) .. "\\bmod " .. (n.b.op == "num" and n.b.s or wrap(n.b, 2.5)), 2
    elseif k == "idiv" then return "\\left\\lfloor\\frac{" .. go(n.a) .. "}{" .. go(n.b) .. "}\\right\\rfloor ", 3
    elseif k == "call" and functions[n.name] and #n.args == 1 then
      local a = go(n.args[1])
      return functions[n.name] .. (a:find("[\\^]") and "\\left(" .. a .. "\\right)" or "(" .. a .. ")"), 3
    elseif k == "pow" and n.a.op ~= "name" and n.a.op ~= "num" and n.a.op ~= "call" then return wrap(n.a, 4) .. "^{" .. go(n.b) .. "}", 3 end
    local s, r = E.tex(val(n), o)
    return s, r or 3
  end
  return go(n)
end
-- Eingabe als Formel, wie sie dasteht
function C.inputtex(s, o)
  if type(s) ~= "string" then return E.tex(s, o) end
  return protect(function()
    local n, err = R.read(s, E.readoptions(o))
    if not n then fail(err) end
    local w, r
    local ok, bad = E.run(o, function() w, r = treetex(n, function(m) return E.build(m, o) end, o) end)
    if not ok then fail(bad) end
    return w, r
  end)
end
-- f mit den Vorgaben o wie bei E.parse (o.positive)
local function under(o, f)
  if not o or not o.positive then return f() end
  local ok, r = E.run(o, f)
  if not ok then fail(r) end
  return r
end
C.under = under
-- Rechenweg: jede Produkt-, Quotienten- und Kettenregel eine Zeile, innere Terme zuerst
function C.diffsteps(s, x, o)
  o = setmetatable({ main = x }, { __index = o or {} })
  return protect(function()
    local whole, err = E.parse(s, o)
    if not whole then fail(err) end
    local L, seen = {}, {}
    local ok, bad = E.run(o, function()
      local function val(n) return E.build(n, o) end
      local function tex(t) return (E.tex(t, o)) end
      local function wrap(t) local w, r = E.tex(t, o) return (r or 3) < 2 and "\\left(" .. w .. "\\right)" or w end
      local function put(rule, t, w, n)
        local line = "\\left(" .. treetex(n, val, o) .. "\\right)'=" .. w
        local d = C.shorttex(derive(t, x), o)
        if d ~= w then line = line .. "=" .. d end
        if not seen[line] then seen[line] = true L[#L + 1] = { rule = rule, tex = line } end
      end
      local go
      local function chain(n, t, inner, outer)              -- outer: aeussere Ableitung, inner: innere Funktion
        put("chain", t, wrap(outer) .. "\\cdot " .. wrap(derive(inner, x)), n)
      end
      function go(n)
        local t = val(n)
        if not has(t, x) then return end
        local k = n.op
        if k == "add" or k == "sub" then go(n.a) go(n.b)
        elseif k == "neg" then go(n.a)
        elseif k == "mul" then
          local u, v = val(n.a), val(n.b)
          go(n.a) go(n.b)
          if has(u, x) and has(v, x) then put("product", t, wrap(derive(u, x)) .. "\\cdot " .. wrap(v) .. "+" .. wrap(u) .. "\\cdot " .. wrap(derive(v, x)), n) end
        elseif k == "div" then
          local u, v = val(n.a), val(n.b)
          go(n.a) go(n.b)
          if has(v, x) then
            put("quotient", t, "\\frac{" .. wrap(derive(u, x)) .. "\\cdot " .. wrap(v) .. "-" .. wrap(u) .. "\\cdot " .. wrap(derive(v, x)) .. "}{\\left(" .. tex(v) .. "\\right)^{2}}", n)
          end
        elseif k == "pow" then
          local u, v = val(n.a), val(n.b)
          go(n.a) go(n.b)
          if not has(v, x) then
            if u ~= E.var(x) then
              local m = v - 1
              local outer = tex(v) .. (m == new(1) and wrap(u) or "\\left(" .. tex(u) .. "\\right)^{" .. tex(m) .. "}")
              put("chain", t, outer .. "\\cdot " .. wrap(derive(u, x)), n)
            end
          elseif not has(u, x) then
            if v ~= E.var(x) then chain(n, t, v, t * apply("ln", u)) end
          end
        elseif k == "call" then
          local a = val(n.args[#n.args])
          for _, q in ipairs(n.args) do go(q) end
          if a ~= E.var(x) and has(a, x) and #n.args == 1 then
            local f = apply(n.name, E.var("?z"))
            chain(n, t, a, E.subst(derive(f, "?z"), { ["?z"] = a }))
          end
        end
      end
      local tree, e = R.read(s, E.readoptions(o))
      if not tree then fail(e) end
      go(tree)
      return whole
    end)
    if not ok then fail(bad) end
    L[#L + 1] = { rule = "result", tex = (o.name or "f") .. "'(" .. tostring(E.tex(E.var(x), o)) .. ")=" .. C.shorttex(derive(whole, x), o) }
    return L
  end)
end

------------------------------------------------------------------------
-- Entwicklung fuer t -> 0+. Eine Reihe ist eine Summe von Klassen e^P * S; P: Glieder, die gegen unendlich gehen,
-- S = Summe c t^p l^m mit l = ln(t), bekannt bis auf ein Glied der Groesse t^prec.p l^prec.l (nil: genau).
------------------------------------------------------------------------
local zeroq = Q.new(0)
local function dominates(a, b)             -- t^a.p l^a.l waechst schneller als b
  local k = Q.cmp(a.p, b.p)
  if k ~= 0 then return k < 0 end
  return a.l > b.l
end
local function same(a, b) return a.l == b.l and Q.cmp(a.p, b.p) == 0 end
local function isnull(c)
  if c:iszero() then return true end
  if #E.symbols(c) > 0 then return false end
  local x = E.value(c)
  if x ~= x then fail("nicht definiert") end
  if math.abs(x) > 1e-9 then return false end
  local e = E.equal(c, 0)
  if e == nil then fail("nicht entschieden, ob ein Koeffizient 0 ist") end
  return e
end
local function signof(c)
  if #E.symbols(c) == 0 then local x = E.value(c) return x > 0 and 1 or x < 0 and -1 or 0 end
  local s = E.nonnegative(c.num) == 1 and 1 or E.nonnegative(-c.num) == 1 and -1
  local d = E.nonnegative(c.den) == 1 and 1 or E.nonnegative(-c.den) == 1 and -1
  if not s or not d then fail("haengt vom Vorzeichen von " .. E.text(c) .. " ab") end
  return s * d
end
local function keyof(P) local L = {} for i, s in ipairs(P) do L[i] = tostring(s.p) .. "," .. s.l .. "," .. E.text(s.c) end return table.concat(L, ";") end
-- Liste von Gliedern ordnen, gleiche zusammenfassen, ab prec abschneiden
local function tidy(T, prec)
  table.sort(T, function(a, b) return dominates(a, b) end)
  local out = {}
  for _, s in ipairs(T) do
    if prec and not dominates(s, prec) then break end
    local w = out[#out]
    if w and same(w, s) then w.c = w.c + s.c else
      if w and isnull(w.c) then out[#out] = nil end
      out[#out + 1] = { p = s.p, l = s.l, c = s.c }
    end
  end
  if #out > 0 and isnull(out[#out].c) then out[#out] = nil end
  return out
end
local function make(L)                     -- Klassen gleicher Exponenten zusammenfassen
  local by, out = {}, {}
  for _, k in ipairs(L) do
    local key = keyof(k.P)
    local w = by[key]
    if not w then w = { P = k.P, T = {}, prec = k.prec, key = key } by[key] = w out[#out + 1] = w
    elseif k.prec and (not w.prec or dominates(k.prec, w.prec)) then w.prec = k.prec end
    for _, s in ipairs(k.T) do w.T[#w.T + 1] = s end
  end
  local r = {}
  for _, w in ipairs(out) do
    w.T = tidy(w.T, w.prec)
    if #w.T > 0 or w.prec then r[#r + 1] = w end
  end
  return r
end
-- wohin geht die fuehrende Groesse in P: 1 (+unendlich), -1
local function tendency(P)
  if #P == 0 then return 0 end
  return signof(P[1].c) * (P[1].l % 2 == 0 and 1 or -1)
end
local function join(a, b, k)
  local T = {}
  for _, s in ipairs(a) do T[#T + 1] = s end
  for _, s in ipairs(b) do T[#T + 1] = { p = s.p, l = s.l, c = s.c * (k or 1) } end
  return tidy(T)
end
local function bigger(a, b) return tendency(join(a.P, b.P, -1)) > 0 end
local function sorted(S) table.sort(S, bigger) return S end
local function const(c, p, l) c = new(c) if c:iszero() then return {} end return { { P = {}, T = { { p = p or zeroq, l = l or 0, c = c } }, key = "" } } end
local function plus(a, b) local L = {} for _, k in ipairs(a) do L[#L + 1] = k end for _, k in ipairs(b) do L[#L + 1] = k end return make(L) end
local order                                 -- so viele Potenzen ab dem fuehrenden Glied
local many = 1000
local function shift(a, b) return { p = a.p + b.p, l = a.l + b.l } end
local function times(a, b)
  local L = {}
  for _, u in ipairs(a) do for _, v in ipairs(b) do
    local lu, lv = u.T[1] or u.prec, v.T[1] or v.prec
    local prec
    if u.prec then prec = shift(u.prec, lv) end
    if v.prec then local w = shift(v.prec, lu) if not prec or dominates(w, prec) then prec = w end end
    local cap = { p = lu.p + lv.p + order, l = many }
    local T, cut = {}, false
    for _, s in ipairs(u.T) do for _, w in ipairs(v.T) do
      local m = shift(s, w)
      if dominates(m, cap) then m.c = s.c * w.c T[#T + 1] = m else cut = true end
    end end
    if cut and (not prec or dominates(cap, prec)) then prec = cap end
    L[#L + 1] = { P = join(u.P, v.P), T = T, prec = prec }
  end end
  return make(L)
end
local function scale(a, c) return times(a, const(c)) end
-- fuehrendes Glied: Klasse, Glied; nil bei der Nullreihe
local function lead(S)
  sorted(S)
  if #S == 0 then return nil end
  if #S[1].T == 0 then fail("?") end        -- Genauigkeit reicht nicht
  return S[1], S[1].T[1]
end
-- S = c t^p l^m e^P (1 + r)
local function split(S)
  local k, s = lead(S)
  if not k then return nil end
  local inv = { { P = join({}, k.P, -1), T = { { p = -s.p, l = -s.l, c = 1 / s.c } } } }
  local r = times(S, inv)
  return k.P, s, plus(r, const(-1))
end
-- Summe c(k) r^k; r geht gegen 0
local function compose(c, r)
  local out, p = const(c(0)), const(1)
  if #r == 0 then return out end
  local small                               -- kleinste Potenz von t in r
  for _, k in ipairs(r) do if #k.P == 0 then small = k.T[1] or k.prec end end
  local n = small and Q.cmp(small.p, 0) > 0 and math.min(40, math.ceil((order / small.p).n / (order / small.p).d)) or 5
  for k = 1, n do
    p = times(p, r)
    local ck = new(c(k))
    if not ck:iszero() then out = plus(out, scale(p, ck)) end
  end
  p = times(p, r)                           -- Rest
  local rest = {}
  for _, k in ipairs(p) do rest[#rest + 1] = { P = k.P, T = {}, prec = k.T[1] or k.prec } end
  return plus(out, rest)
end
local function binomial(a) return function(k) local r = Q.new(1) for j = 0, k - 1 do r = r * (a - j) / (j + 1) end return r end end
local function power(S, a)                 -- a Bruch
  local P, s, r = split(S)
  if not P then if Q.cmp(a, 0) <= 0 then fail("Division durch 0") end return S end
  local l = a * s.l
  if l.d ~= 1 then fail("Wurzel aus einem Logarithmus") end
  local c = s.c
  if a.d ~= 1 then
    -- l = ln(t) ist negativ: das Vorzeichen von l^m gehoert zum Koeffizienten
    local sg = signof(c) * (s.l % 2 == 0 and 1 or -1)
    if sg < 0 and a.d % 2 == 0 then fail("undefined") end
    if s.l ~= 0 then fail("Wurzel aus einem Logarithmus") end
    c = sg < 0 and (a.n % 2 == 0 and 1 or -1) * apply("root", -c, a.d) ^ a.n or apply("root", c, a.d) ^ a.n
  else c = c ^ a.n end
  local E1 = {}
  for i, q in ipairs(P) do E1[i] = { p = q.p, l = q.l, c = q.c * a } end
  return times({ { P = E1, T = { { p = s.p * a, l = l.n, c = c } } } }, compose(binomial(a), r))
end
local function logarithm(S)
  local P, s, r = split(S)
  if not P then fail("undefined") end
  if signof(s.c) * (s.l % 2 == 0 and 1 or -1) < 0 then fail("undefined") end
  if s.l ~= 0 then fail("Logarithmus eines Logarithmus") end
  local T = {}
  for _, q in ipairs(P) do T[#T + 1] = q end
  if not Q.iszero(s.p) then T[#T + 1] = { p = zeroq, l = 1, c = new(s.p) } end
  T[#T + 1] = { p = zeroq, l = 0, c = apply("ln", s.c) }
  return plus({ { P = {}, T = tidy(T) } }, compose(function(k) return k == 0 and 0 or Q.new(k % 2 == 1 and 1 or -1, k) end, r))
end
local function diverges(s) local k = Q.cmp(s.p, 0) return k < 0 or k == 0 and s.l > 0 end
-- S = unbeschraenkter Teil + Konstante + r; r geht gegen 0
local function parts(S)
  local big, c, rest = {}, new(0), {}
  sorted(S)
  for _, k in ipairs(S) do
    if #k.P > 0 then
      if tendency(k.P) > 0 then fail("zu schnelles Wachstum") end
      rest[#rest + 1] = k
    else
      if k.prec and (diverges(k.prec) or Q.iszero(k.prec.p) and k.prec.l == 0) then fail("?") end
      local T = {}
      for _, s in ipairs(k.T) do
        if diverges(s) then big[#big + 1] = s elseif Q.iszero(s.p) and s.l == 0 then c = s.c else T[#T + 1] = s end
      end
      if #T > 0 or k.prec then rest[#rest + 1] = { P = {}, T = T, prec = k.prec } end
    end
  end
  return big, c, make(rest)
end
local function inverse(k) local r = Q.new(1) for j = 2, k do r = r / j end return r end
local function exponential(S)
  local big, c, r = parts(S)
  local P, p = {}, zeroq
  for _, s in ipairs(big) do
    if Q.iszero(s.p) and s.l == 1 then
      p = s.c:rational()
      if not p or not Q.exact(p) then fail("Potenz mit nicht rationaler Hochzahl") end
    else P[#P + 1] = s end
  end
  return times({ { P = P, T = { { p = p, l = 0, c = apply("exp", c) } } } }, compose(inverse, r))
end
local function bounded(S, name)
  local big, c, r = parts(S)
  if #big > 0 then fail(name) end
  return c, r
end
-- f(c + r) mit den Ableitungen von f an der Stelle c
local function taylor(name, c, r)
  local d = apply(name, E.var("?z"))
  local n = 0
  return compose(function(k)
    while n < k do d, n = derive(d, "?z"), n + 1 end
    return E.subst(d, { ["?z"] = c }) * inverse(k)
  end, r)
end
local expand
local function constantlimit(S)            -- 1, -1: unendlich; sonst Term
  local ok, k, s = pcall(lead, S)
  if not ok then error(k, 0) end
  if not k then return 0, new(0) end
  local w = tendency(k.P)
  if w < 0 or w == 0 and not diverges(s) and not (Q.iszero(s.p) and s.l == 0) then return 0, new(0) end
  if w == 0 and Q.iszero(s.p) and s.l == 0 then return 0, s.c end
  return signof(s.c) * (s.l % 2 == 0 and 1 or -1)
end
local function func(k, x, at)
  local fn = k.fn
  local A = expand(k.a, x, at)
  if fn == "sqrt" then return power(A, Q.new(1, 2)) elseif fn == "root" then return power(A, Q.new(1, k.n)) end
  if fn == "exp" then return exponential(A) elseif fn == "ln" then return logarithm(A) end
  if fn == "lg" then return scale(logarithm(A), 1 / apply("ln", 10)) elseif fn == "lb" then return scale(logarithm(A), 1 / apply("ln", 2)) end
  if fn == "log" then return times(logarithm(expand(k.b, x, at)), power(logarithm(A), Q.new(-1))) end
  if fn == "pow" then return exponential(times(expand(k.b, x, at), logarithm(A))) end
  if fn == "abs" then
    local _, s = lead(A)
    if not s then return A end
    return signof(s.c) * (s.l % 2 == 0 and 1 or -1) < 0 and scale(A, -1) or A
  end
  if fn == "sinh" or fn == "cosh" or fn == "tanh" then
    local e = exponential(A)
    local f = power(e, Q.new(-1))
    local s, c = scale(plus(e, scale(f, -1)), Q.new(1, 2)), scale(plus(e, f), Q.new(1, 2))
    if fn == "sinh" then return s elseif fn == "cosh" then return c end
    return times(s, power(c, Q.new(-1)))
  end
  if fn == "atan" or fn == "acot" then
    local far, c = constantlimit(A)
    local S
    if far ~= 0 then                       -- atan(a) = +-pi/2 - atan(1/a)
      local _, r = bounded(power(A, Q.new(-1)), "?")
      S = plus(const(E.var("pi") * Q.new(far, 2)), scale(taylor("atan", new(0), r), -1))
    else local c, r = bounded(A, "?") S = taylor("atan", c, r) end
    if fn == "acot" then S = plus(const(E.var("pi") / 2), scale(S, -1)) end
    return S
  end
  if fn == "asin" or fn == "acos" then
    local far, c = constantlimit(A)
    if far ~= 0 then fail("undefined") end
    local S
    if c == new(1) or c == new(-1) then    -- acos(u) = 2 asin(sqrt((1-u)/2))
      local one = c == new(1)
      local w = power(scale(plus(const(1), scale(A, one and -1 or 1)), Q.new(1, 2)), Q.new(1, 2))
      local _, r = bounded(w, "?")
      S = scale(taylor("asin", new(0), r), 2)
      if not one then S = plus(const(E.var("pi")), scale(S, -1)) end
      if fn == "asin" then S = plus(const(E.var("pi") / 2), scale(S, -1)) end
      return S
    end
    if #E.symbols(c) == 0 and math.abs(E.value(c)) > 1 then fail("undefined") end
    local _, r = bounded(A, "?")
    return taylor(fn, c, r)
  end
  if fn == "sin" or fn == "cos" then
    local c, r = bounded(A, "Schwingung")
    return taylor(fn, c, r)
  end
  fail("Grenzwerte mit " .. fn .. " sind nicht vorgesehen")
end
function expand(t, x, at)
  local memo = at.memo
  local function var(v)
    if memo[v] then return memo[v] end
    local S
    if v == x then S = at.x
    elseif kernel[v] and has(E.var(v), x) then S = func(kernel[v], x, at)
    else S = const(E.var(v)) end
    memo[v] = S
    return S
  end
  local function series(p)
    local r = {}
    for _, s in ipairs(p:terms()) do
      local m = const(new(s.c))
      for v, e in pairs(s.e) do for _ = 1, e do m = times(m, var(v)) end end
      r = plus(r, m)
    end
    return r
  end
  local n = series(t.num)
  if t.den:const() then return scale(n, 1 / new(t.den:const())) end
  if #n == 0 then return n end
  return times(n, power(series(t.den), Q.new(-1)))
end
local function place(a, side)              -- Reihe von x: a + t, a - t, 1/t oder -1/t
  if a == "inf" or a == "-inf" then return const(a == "inf" and 1 or -1, Q.new(-1)) end
  return plus(const(a), const(side == "-" and -1 or 1, Q.new(1)))
end
-- f(Reihe) mit wachsender Genauigkeit
local function expanded(t, x, a, side, f)
  local why
  for _, n in ipairs { 4, 9, 16 } do
    order = Q.new(n)
    local ok, r, more = pcall(function() return f(expand(t, x, { x = place(a, side), memo = {} })) end)
    if ok then return r, more end
    if type(r) ~= "table" then error(r, 0) end
    why = r[1]
    if why ~= "?" then break end
  end
  return nil, why
end

------------------------------------------------------------------------
-- Grenzwerte
------------------------------------------------------------------------
-- Vergleich mit Zahlen nahe der Stelle: false bei Widerspruch
local function plausible(t, x, a, side, r)
  if #E.symbols(t) > 1 or E.is(a) and #E.symbols(a) > 0 then return true end
  local c = E.is(a) and E.value(a)
  local best, last = math.huge, nil
  local seen
  for k = 1, 12 do
    local h = 10 ^ -(k / 2)
    local u = c and c + (side == "-" and -h or h) * math.max(1, math.abs(c)) or (a == "inf" and 1 or -1) / h
    local v = E.value(t, { [x] = u })
    if v == v and math.abs(v) < math.huge then
      seen = true
      if r.kind == "finite" then best = math.min(best, math.abs(v - E.value(r.t))) end
      last = v
    end
  end
  if not seen then return r.kind ~= "finite" and nil or true end
  if r.kind == "finite" then return best < 0.35 * math.max(1, math.abs(E.value(r.t))) end
  return true
end
local onesided
-- sin und cos mit unbeschraenktem Argument: a + b sin(u) mit b -> 0 hat den Grenzwert von a
local function oscillating(t, x, a, side)
  local W = {}
  local function far(v)
    local k = kernel[v]
    if not k or k.fn ~= "sin" and k.fn ~= "cos" or not has(k.a, x) then return false end
    local r = onesided(k.a, x, a, side)
    return r.kind == "inf" or r.kind == "-inf"
  end
  for _, v in ipairs(t.num:vars()) do if far(v) then W[#W + 1] = v end end
  for _, v in ipairs(t.den:vars()) do if far(v) then return { kind = "open", why = "Schwingung im Nenner" } end end
  if #W == 0 then return nil end
  local rest, groups, wild = new(0), {}, 0
  for _, s in ipairs(t.num:terms()) do
    local c, key = new(s.c) / poly(t.den), ""
    for v, e in pairs(s.e) do
      local hit = false
      for _, w in ipairs(W) do hit = hit or w == v end
      if hit then key = key .. v .. "^" .. e .. "*" else c = c * E.var(v) ^ e end
    end
    if key == "" then rest = rest + c else groups[key] = (groups[key] or new(0)) + c end
  end
  local n, unbound = 0, false
  for _, c in pairs(groups) do
    n = n + 1
    local r = onesided(c, x, a, side)
    if r.kind == "open" or r.kind == "undefined" then return r end
    if not (r.kind == "finite" and r.t:iszero()) then wild = wild + 1 unbound = unbound or r.kind ~= "finite" end
  end
  local r = onesided(rest, x, a, side)
  if wild == 0 then return r end
  if n == 1 and #W == 1 and next(groups):find("%^1%*$") and r.kind == "finite" then return { kind = "none" } end
  if (r.kind == "inf" or r.kind == "-inf") and not unbound then return r end
  return { kind = "open", why = "Schwingung" }
end
function onesided(t, x, a, side)
  if not has(t, x) then return { kind = "finite", t = t } end
  local r, why = expanded(t, x, a, side, function(S)
    local far, c = constantlimit(S)
    return far == 0 and { kind = "finite", t = c } or { kind = far > 0 and "inf" or "-inf" }
  end)
  if not r and why == "Schwingung" then r = oscillating(t, x, a, side) end
  if not r then return why == "undefined" and { kind = "undefined" } or { kind = "open", why = why == "?" and "zu viele Glieder heben sich auf" or why } end
  local ok = plausible(t, x, a, side, r)
  if ok == nil then return { kind = "undefined" } end
  if not ok then return { kind = "open", why = "die Probe mit Zahlen stimmt nicht" } end
  return r
end
local function point(a)
  if type(a) == "string" then
    local s = a:gsub("%s", "")
    s = s:gsub("^%+", ""):gsub("\\infty", "inf"):gsub("infty$", "inf"):gsub("oo$", "inf")
    if s == "inf" or s == "-inf" then return s end
  elseif type(a) == "number" and math.abs(a) == math.huge then return a > 0 and "inf" or "-inf" end
  return new(a)
end
C.point = point
function C.limit(t, x, a, side, o)
  local r, err = protect(under, o, function()
    t, a = new(t), point(a)
    if not E.is(a) then return onesided(t, x, a) end
    if side then return onesided(t, x, a, side) end
    local l, r = onesided(t, x, a, "-"), onesided(t, x, a, "+")
    if l.kind == "undefined" or r.kind == "undefined" then
      local one = l.kind == "undefined" and r or l
      if one.kind ~= "undefined" then one.side = one == r and "+" or "-" end
      return one
    end
    if l.kind == "open" then return l elseif r.kind == "open" then return r end
    if l.kind == r.kind and (l.kind ~= "finite" or E.equal(l.t, r.t) ~= false) then return r end
    return { kind = "none", left = l, right = r }
  end)
  return r or { kind = "open", why = err }
end
local function texpoint(a, o) return E.is(a) and E.tex(a, o) or a == "inf" and "\\infty" or "-\\infty" end
C.pointtex = texpoint
local function resulttex(r, o)
  local en = o.lang == "en"
  if r.kind == "finite" then return "=" .. E.tex(r.t, o) elseif r.kind == "inf" then return "=\\infty" elseif r.kind == "-inf" then return "=-\\infty" end
  local s = r.kind == "none" and (en and "does not exist" or "existiert nicht") or r.kind == "undefined" and (en and "is not defined" or "ist nicht definiert")
    or (en and "not determined" or "nicht bestimmt")
  return "\\;\\text{" .. s .. "}"
end
function C.limittex(s, x, a, side, o)
  o = setmetatable({ main = x }, { __index = o or {} })
  local ok, r = pcall(function()
    local t, p = new(s), point(a)
    local r = C.limit(t, x, p, side, o)
    local shown = side or r.side
    local w, rank = C.inputtex(s, o)
    if rank and rank < 2 then w = "\\left(" .. w .. "\\right)" end
    return "\\lim_{" .. E.tex(E.var(x), o) .. "\\to " .. texpoint(p, o) .. (shown and "^{" .. shown .. "}" or "") .. "}" .. w .. resulttex(r, o)
  end)
  if ok then return r end
  if type(r) ~= "table" then error(r, 0) end
  return nil, r[1]
end

------------------------------------------------------------------------
-- Reihen
------------------------------------------------------------------------
function C.series(t, x, a, n)
  return protect(function()
    t, a = new(t), point(a or 0)
    if not has(t, x) then return t:iszero() and {} or { { k = zeroq, c = t } } end
    local why
    for _, m in ipairs { n + 1, n + 5, n + 12, n + 30 } do
      order = Q.new(m)
      local ok, S = pcall(function() return sorted(expand(t, x, { x = place(a, "+"), memo = {} })) end)
      if not ok then
        if type(S) ~= "table" then error(S, 0) end
        why = S[1]
        if why ~= "?" then break end
      else
        if #S == 0 then return {} end
        local k = S[1]
        if #S > 1 or #k.P > 0 then fail("hier gibt es keine Potenzreihe") end
        if not k.prec or Q.cmp(k.prec.p, n) > 0 then
          local L = {}
          for _, s in ipairs(k.T) do
            if s.l ~= 0 then fail("hier gibt es keine Potenzreihe (Logarithmus)") end
            if Q.cmp(s.p, n) <= 0 then L[#L + 1] = { k = s.p, c = s.c } end
          end
          if E.is(a) then                  -- links muss dieselbe Reihe gelten, falls es dort Werte gibt
            local fine, W = pcall(function() return sorted(expand(t, x, { x = place(a, "-"), memo = {} })) end)
            if fine and W[1] and #W[1].P == 0 then
              for i, s in ipairs(k.T) do
                local w = W[1].T[i]
                if s.p.d == 1 and w and (not same(s, w) or E.equal(w.c, s.p.n % 2 == 0 and s.c or -s.c) == false) then fail("links und rechts der Stelle gelten verschiedene Reihen") end
              end
            end
          end
          return L
        end
        why = "?"
      end
    end
    fail(why == "undefined" and "der Term ist dort nicht definiert" or why == "?" and "die Reihe wird zu lang" or why)
  end)
end
function C.seriestex(L, x, a, o)
  o = setmetatable({ main = x }, { __index = o or {} })
  a = point(a or 0)
  local base = E.is(a) and (a:iszero() and E.tex(E.var(x), o) or "\\left(" .. E.tex(E.var(x) - a, o) .. "\\right)") or E.tex(E.var(x), o)
  local out = ""
  for i, s in ipairs(L) do
    local k = E.is(a) and s.k or -s.k
    local c, rank = E.tex(s.c, o)
    local w
    if Q.iszero(k) then w = c
    else
      local up = Q.cmp(k, 0) > 0 and k or -k
      local p = base .. (up == Q.new(1) and "" or "^{" .. E.tex(new(up), o) .. "}")
      local many_ = #s.c.num:terms() > 1 and s.c.den:const()
      local sg = ""
      if c:sub(1, 1) == "-" and not many_ then sg, c = "-", E.tex(-s.c, o) end
      if Q.cmp(k, 0) < 0 then
        local z = many_ and "\\left(" .. c .. "\\right)" or c
        w = sg .. (c:find("\\frac", 1, true) and z .. "\\cdot \\frac{1}{" .. p .. "}" or "\\frac{" .. c .. "}{" .. p .. "}")
      else w = sg .. (c == "1" and "" or many_ and "\\left(" .. c .. "\\right)" or c) .. p end
    end
    out = out .. (i > 1 and w:sub(1, 1) ~= "-" and "+" or "") .. w
  end
  return out == "" and "0" or out
end
return C
