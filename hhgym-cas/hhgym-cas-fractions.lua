-- hhgym-cas-fractions.lua -- Bruchterme schrittweise vereinfachen, Definitionsmenge, Hauptnenner
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local F = require('hhgym-cas-fractions')
--   L = F.simplify("1/(x-1)+2/(x+1)", o)      Zeilen wie in hhgym-cas-rewrite: Nenner zerlegen, Hauptnenner, kuerzen;
--                                             nil, Fehlertext. L.t Ergebnis, L.conditions Bedingungen der Eingabe
--   D = F.domain("sqrt(x+1)/(x-2)", "x", o)   Definitionsmenge: D.rows Zeilen fuer hhgym-cas-steps, D.tex Menge,
--                                             D.set Intervalle wie in hhgym-cas-inequality, D.holes ausgenommene Zahlen
--   N = F.denominators({ "1/(x-1)", .. }, o)  { lcd = Term, { t = Nenner, factor = Erweiterungsfaktor }, .. }
--   F.hasquotient(n)                          steht ein Bruch mit Variablen im Nenner im Baum aus hhgym-cas-rewrite?
--   F.intersect(A, B)                         Schnitt zweier Intervalllisten
local F = {}
local E = require("hhgym-cas-expression")
local M = require("hhgym-cas-multipoly")
local Q = require("hhgym-cas-rational")
local R = require("hhgym-cas-reader")
local W = require("hhgym-cas-rewrite")
local U = require("hhgym-cas-inequality")
local S = require("hhgym-cas-equation")
local St = require("hhgym-cas-steps")
local leaf = W.leaf
local function fail(s) error({ s }, 0) end
local laws = {
  reciprocal = { "mit dem Kehrwert multiplizieren", "multiply by the reciprocal" },
  onefraction = { "Zähler mal Zähler, Nenner mal Nenner", "numerator times numerator, denominator times denominator" },
  factordenominators = { "Nenner faktorisieren", "factor the denominators" },
  factorboth = { "Zähler und Nenner faktorisieren", "factor numerator and denominator" },
  expandfraction = { "auf den Hauptnenner erweitern", "expand to the common denominator" },
  addfractions = { "auf einen Bruchstrich schreiben", "write as one fraction" },
  cancel = { "kürzen", "cancel" },
  powerfraction = { "Zähler und Nenner potenzieren", "raise numerator and denominator to the power" },
}
for k, v in pairs(laws) do W.laws[k] = v end

function F.hasquotient(n)
  if n.k == "quot" then return true end
  if n.k == "sum" then for _, x in ipairs(n) do if F.hasquotient(x.n) then return true end end
  elseif n.k == "prod" or n.k == "call" then for _, x in ipairs(n) do if F.hasquotient(x) then return true end end
  elseif n.k == "pow" then return F.hasquotient(n.a) end
  if n.k == "pow" and n.e.k == "leaf" and W.negative(n.e.t) then return true end
  return n.k == "leaf" and not n.t.den:const()
end
local one = E.new(1)
local function isone(t) return t == one end
local function poly(p) return E.new(p) end
local function lcm(a, b) return a * poly(M.divide(b.num, M.gcd(a.num, b.num))) end
-- kleinster gemeinsamer Nenner auch der Zahlen: 2 und 3 -> 6
local function common(a, b)
  local p, q = a.num:primitive(), b.num:primitive()
  local function whole(k) local n = Q.parts(k) return E.new(Q.new(n, 1)):rational() end
  local u, v = whole(p), whole(q)
  local g = Q.gcd(math.abs(u.n), math.abs(v.n))
  local A, B = a / E.new(p), b / E.new(q)
  return lcm(A, B) * E.new(math.abs(u.n * v.n) // g)
end
-- Zaehler und Nenner mit ganzen Zahlen
local function split(t)
  if t:iszero() then return E.new(0), one end
  local k = t.num:primitive()
  local d = E.new(Q.new((select(2, Q.parts(k))), 1))
  return poly(t.num) * d, poly(t.den) * d
end
local function hasq(n)                       -- auch Brueche aus Zahlen
  if n.k == "leaf" then return not isone((select(2, split(n.t)))) end
  if n.k == "quot" then return true end
  if n.k == "sum" then for _, x in ipairs(n) do if hasq(x.n) then return true end end
  elseif n.k == "prod" or n.k == "call" then for _, x in ipairs(n) do if hasq(x) then return true end end
  elseif n.k == "pow" then return hasq(n.a) or n.e.k == "leaf" and W.negative(n.e.t) end
  return false
end
local function numbers(a, b) return W.raw("\\frac{" .. E.tex(a) .. "}{" .. E.tex(b) .. "}", 2.5, a / b) end
local function quotnode(a, b) if isone(E.new(W.value(b))) then return a end return { k = "quot", a = a, b = b } end

function F.simplify(s, o)
  o = o or {}
  return W.protect(function()
    local root = W.read(s, "fraction", o)
    local start = W.value(root)
    local L = { { s = W.tex(root, o) } }
    local function put(n, new, law, info)        -- Knoten n an Ort und Stelle ersetzen
      if new ~= n then
        local c = {}
        for k, v in pairs(new) do c[k] = v end
        for k in pairs(n) do n[k] = nil end
        for k, v in pairs(c) do n[k] = v end
      end
      local w = W.tex(root, o)
      if w ~= L[#L].s then L[#L + 1] = { s = w, law = law, info = info }
      elseif law == nil then return end
    end
    local function numerator(n, a)               -- Zaehler a (Knoten in n.a) ausmultiplizieren und zusammenfassen
      local function rules(x, top, c) local l, y, i = W.expandrules(x, top, c) if l ~= "order" then return l, y, i end end
      local K = W.run(a, rules, { detail = o.detail == "more" and "more" or nil, lang = o.lang })
      for i = 2, #K do if o.detail ~= "less" or i == #K then put(n, { k = "quot", a = K[i].n, b = n.b }, K[i].law) end end
      return K.t
    end
    -- a/b kuerzen; n zeigt den Bruch schon
    local function cancel(n, a, b, factored)
      local q = a / b
      if a:iszero() then put(n, leaf(0), "combine") return E.new(0), one end
      local function final(t) local k = #t.num:terms() > 1 and W.factored(t) or nil return k or W.signedleaf(t).s < 0 and { k = "sum", { s = -1, n = leaf(-t) } } or leaf(t) end
      local num, den = split(q)
      if a == num and b == den then return num, den end
      local shared = a / num
      if shared:rational() and (shared == E.new(-1) or isone(shared)) and not isone(den) then return a, b end
      if not factored and (#a.num:terms() > 1 or #b.num:terms() > 1) then put(n, { k = "quot", a = W.factored(a), b = W.factored(b) }, "factorboth") end
      local pre = W.factored(num)
      local sign = pre.k == "sum" and #pre == 1 and pre[1].s < 0 and not isone(den)
      local top = sign and final(-num) or final(num)
      if isone(den) then top = W.sumof(num) end
      local r = quotnode(top, final(den))
      if sign then r = { k = "sum", { s = -1, n = r } } end
      put(n, r, "cancel", #shared.num:terms() > 0 and E.factortex(W.negative(shared) and -shared or shared, o) or nil)
      return num, den
    end
    local reduce
    local fraction = split
    function reduce(n, raw)                      -- liefert Zaehler und Nenner; n zeigt danach einen Bruch; raw: nicht kuerzen
      if not hasq(n) then return fraction(W.value(n)) end
      if n.k == "leaf" then return fraction(n.t) end
      if n.k == "quot" then
        local a1, b1 = reduce(n.a, true)
        local a2, b2 = reduce(n.b, true)
        if isone(b1) and isone(b2) then
          if raw then return a1, a2 end
          return cancel(n, a1, a2, false)
        end
        local A = { k = "quot", a = W.sumof(a1), b = W.sumof(b1) }
        if isone(b1) then A = W.sumof(a1) end
        put(n, { k = "prod", A, isone(a2) and W.sumof(b2) or { k = "quot", a = W.sumof(b2), b = W.sumof(a2) } }, "reciprocal")
        return reduce(n)
      elseif n.k == "pow" then
        local a, b = reduce(n.a)
        local e = n.e.t:rational()
        if not e or e.d ~= 1 then fail("die Hochzahl muss eine ganze Zahl sein") end
        if e.n < 0 then a, b, e = b, a, -e end
        local function pw(t) local k = W.factored(t) if e.n == 1 then return k end return { k = "pow", a = k, e = leaf(e.n) } end
        put(n, { k = "quot", a = pw(a), b = pw(b) }, "powerfraction")
        return cancel(n, a ^ e.n, b ^ e.n, true)
      elseif n.k == "prod" then
        local A, B = { k = "prod" }, { k = "prod" }
        local a, b = one, one
        local function add(P, t) 
          local k = W.factored(t)
          if k.k == "sum" and #k == 1 and k[1].s < 0 then k = #P == 0 and k or leaf(t) if k.k ~= "leaf" then P.sign = true k = k[1].n end end
          if isone(t) then return end
          if k.k == "prod" then for _, x in ipairs(k) do P[#P + 1] = x end else P[#P + 1] = k end
        end
        local raw, rawb = { k = "prod" }, { k = "prod" }
        for _, x in ipairs(n) do
          local p, q = reduce(x, true)
          a, b = a * p, b * q
          add(A, p) add(B, q)
          if not isone(p) then raw[#raw + 1] = W.sumof(p) end
          if not isone(q) then rawb[#rawb + 1] = W.sumof(q) end
        end
        local function one_(P) if #P == 0 then return leaf(P.sign and -1 or 1) end local r = #P == 1 and P[1] or P if P.sign then P.sign = nil r = { k = "sum", { s = -1, n = r } } end return r end
        put(n, { k = "quot", a = one_(raw), b = one_(rawb) }, "onefraction")
        put(n, { k = "quot", a = one_(A), b = one_(B) }, "factorboth")
        return cancel(n, a, b, true)
      elseif n.k == "sum" then
        local P, new = {}, { k = "sum" }
        for i, x in ipairs(n) do
          local a, b = reduce(x.n)
          P[i] = { s = x.s, a = a, b = b }
        end
        for i = #P, 1, -1 do if P[i].a:iszero() and #P > 1 then table.remove(P, i) end end
        local hn = one
        for i, p in ipairs(P) do
          if not isone(p.b) then hn = common(hn, p.b) end
          new[i] = { s = p.s, n = quotnode(W.sumof(p.a), W.factored(p.b)) }
        end
        put(n, new, "factordenominators")
        local H = W.factored(hn)
        local top, differ = { k = "sum" }, false
        local wide = { k = "sum" }
        for i, p in ipairs(P) do
          local f = hn / p.b
          local k = W.sumof(p.a)
          if not isone(f) then
            differ = true
            k = isone(p.a) and W.factored(f) or { k = "prod", k, W.factored(f) }
            if k.k == "prod" and k[2] and k[2].k == "leaf" and (k[1].k ~= "leaf" or k[2].t:rational()) then k[1], k[2] = k[2], k[1] end
          end
          top[i] = { s = p.s, n = k }
          wide[i] = { s = p.s, n = { k = "quot", a = k, b = H } }
        end
        if differ and #P > 1 then put(n, wide, "expandfraction", (W.tex(H, o))) end
        put(n, { k = "quot", a = top, b = H }, "addfractions")
        local a = numerator(n, top)
        return cancel(n, a, hn, false)
      end
      return fraction(W.value(n))
    end
    local plain = not hasq(root)
    local a, b = reduce(root)
    if plain then
      local K = W.run(root, W.expandrules, o)
      for i = 2, #K do L[#L + 1] = { s = K[i].s, law = K[i].law } end
    end
    if E.equal(a / b, start) == false then error("hhgym-cas-fractions: der Wert hat sich geaendert") end
    L.t = a / b
    if type(s) == "string" then 
      L.conditions = {}                          -- Nenner in Faktoren
      local seen = {}
      for _, c in ipairs(F.conditions(s, o)) do
        for _, f in ipairs(c.rel == "~=" and #c.t.num:terms() > 1 and E.factor(c.t) or { c }) do
          local k = E.text(f.t) .. c.rel
          if not seen[k] and not (c.rel == "~=" and E.nonnegative(f.t.num) == 1) then seen[k] = true table.insert(L.conditions, { t = f.t, rel = c.rel }) end
        end
      end
    end
    return L
  end)
end

------------------------------------------------------------------------
-- Definitionsmenge
------------------------------------------------------------------------
-- Bedingungen in der Reihenfolge, in der sie im Text stehen
function F.conditions(s, o)
  local C, seen = {}, {}
  local function add(t, rel)
    if #E.symbols(t) == 0 then return end
    local k = E.text(t) .. rel
    if not seen[k] then seen[k] = true C[#C + 1] = { t = t, rel = rel } end
  end
  local sides = U.relations(s)
  for _, side in ipairs(sides) do
    local tree, err = R.read(side, E.readoptions(o))
    if not tree then fail("Term '" .. side .. "': " .. err) end
    local function build(n) local t local ok, bad = E.run(o or {}, function() t = E.build(n, o) end) if not ok then fail(bad) end return t end
    local function go(n)
      if n.a then go(n.a) end
      if n.b then go(n.b) end
      if n.op == "div" then
        local t = build(n.b)
        add(poly(t.num), "~=")
      elseif n.op == "pow" and n.b.op == "neg" then local t = build(n.a) add(poly(t.num), "~=")
      elseif n.op == "call" then
        for _, a in ipairs(n.args) do go(a) end
        if n.name == "sqrt" or n.name == "root" and (tonumber(n.args[2] and n.args[2].s) or 2) % 2 == 0 then add(build(n.args[1]), ">=")
        elseif n.name == "ln" or n.name == "lg" or n.name == "lb" then add(build(n.args[1]), ">")
        elseif n.name == "log" then add(build(n.args[2]), ">")
        elseif n.name == "tan" then add(E.apply("cos", build(n.args[1])), "~=") end
      end
    end
    go(tree)
  end
  return C
end
local function num(p) if not p then return nil end return p.x or E.value(p.t) end
function F.intersect(A, B)
  local out = {}
  for _, p in ipairs(A) do for _, q in ipairs(B) do
    local a, ca = p.a, p.ca
    if q.a and (not a or num(q.a) > num(a)) then a, ca = q.a, q.ca elseif q.a and num(q.a) == num(a) then ca = ca and q.ca end
    local b, cb = p.b, p.cb
    if q.b and (not b or num(q.b) < num(b)) then b, cb = q.b, q.cb elseif q.b and num(q.b) == num(b) then cb = cb and q.cb end
    if not a or not b or num(a) < num(b) or num(a) == num(b) and ca and cb then out[#out + 1] = { a = a, b = b, ca = ca, cb = cb } end
  end end
  return out
end
local AND = "\\;\\land\\;"
local relation = { ["~="] = "\\neq ", [">="] = "\\geq ", [">"] = ">" }
function F.domain(s, x, o)
  o = setmetatable({ main = x }, { __index = o or {} })
  return W.protect(function()
    local C = F.conditions(s, o)
    local D = { rows = {}, holes = {}, conditions = C, groups = {} }
    local set = { {} }
    for _, c in ipairs(C) do
      if E.has(c.t, x) then
        local w = St.lines()
        local zero = relation[c.rel] .. "0"
        w.put(E.tex(c.t, o) .. zero)
        if c.rel == "~=" then
          local f = E.factortex(c.t, o)
          local K = W.factor(c.t, o)
          if K and K.factors and #K.factors > 1 then w.put(K[#K].s .. zero) end
          local Z, err = S.solve(c.t, x, o)
          if not Z then fail(err) end
          if #Z > 1 or Z[1].kind == "open" then fail("die Nullstellen von " .. E.text(c.t) .. " lassen sich nicht bestimmen") end
          local parts = {}
          for _, z in ipairs(Z[1].solutions) do
            if z.integer then fail("unendlich viele Ausnahmen") end
            local p = z.t and { t = z.t } or { x = z.x }
            parts[#parts + 1] = E.tex(E.var(x), o) .. (z.t and "\\neq " .. E.tex(z.t, o) or "\\not\\approx " .. ("%.4g"):format(z.x))
            D.holes[#D.holes + 1] = p
            set = F.intersect(set, { { b = p, cb = false }, { a = p, ca = false } })
          end
          if #parts == 0 then w.remark(St.word(o, "\\text{immer erfüllt}", "\\text{always true}")) else w.put(table.concat(parts, AND)) end
        else
          local V, err = U.solve(E.text(c.t) .. c.rel .. "0", x, o)
          if not V then fail(err) end
          if #V > 1 then fail("mit Parametern geht das nur bei Brüchen") end
          w.put(U.solutiontex(V, x, o))
          set = F.intersect(set, V[1].set)
          D.proper = true
        end
        D.groups[#D.groups + 1] = w.rows()
      end
    end
    table.sort(D.holes, function(a, b) return num(a) < num(b) end)
    local H, seen = {}, {}
    for _, p in ipairs(D.holes) do local k = p.t and E.tex(p.t, o) or ("%.4g"):format(p.x) if not seen[k] then seen[k] = true H[#H + 1] = k end end
    if not D.proper then D.tex = "\\mathbb{R}" .. (#H > 0 and "\\setminus\\{" .. table.concat(H, o.lang == "en" and ",\\," or ";\\,") .. "\\}" or "")
    else D.tex = F.settex(set, o) end
    D.set = set
    return D
  end)
end
-- Intervalle als Menge: [-1; 2) cup (2; inf)
function F.settex(set, o)
  if #set == 0 then return "\\emptyset " end
  local function pt(p) return p.t and E.tex(p.t, o) or (("%.4g"):format(p.x):gsub("%.", o.lang == "en" and "." or "{,}")) end
  local L, points = {}, {}
  for _, p in ipairs(set) do
    if p.a and p.b and num(p.a) == num(p.b) then points[#points + 1] = pt(p.a)
    elseif not p.a and not p.b then return "\\mathbb{R}"
    else
      L[#L + 1] = (p.a and (p.ca and "[" or "(") .. pt(p.a) or "(-\\infty") .. (o.lang == "en" and ",\\," or ";\\,") .. (p.b and pt(p.b) .. (p.cb and "]" or ")") or "\\infty)")
    end
  end
  -- R ohne einzelne Zahlen
  local holes, whole = {}, #points == 0 and not set[1].a and not set[#set].b
  for i = 1, #set - 1 do if whole and num(set[i].b) == num(set[i + 1].a) and not set[i].cb then holes[i] = pt(set[i].b) else whole = false end end
  if whole then return "\\mathbb{R}\\setminus\\{" .. table.concat(holes, o.lang == "en" and ",\\," or ";\\,") .. "\\}" end
  if #points > 0 then L[#L + 1] = "\\{" .. table.concat(points, o.lang == "en" and ",\\," or ";\\,") .. "\\}" end
  return table.concat(L, "\\cup ")
end

------------------------------------------------------------------------
-- Hauptnenner
------------------------------------------------------------------------
function F.denominators(list, o)
  return W.protect(function()
    local N = { lcd = one }
    for i, s in ipairs(list) do
      local n = W.read(s, "fraction", o)
      local t = n.k == "quot" and poly(W.value(n.b).num) or poly(W.value(n).den)
      if n.k == "leaf" and n.t.den:const() and not n.t:rational() then
        local k = n.t.num:primitive() t = E.new(Q.new((select(2, Q.parts(k))), 1))
      elseif n.k == "leaf" and n.t:rational() then t = E.new(Q.new((select(2, Q.parts(n.t:rational()))), 1)) end
      N[i] = { t = t, s = W.tex(n, o) }
      if not isone(t) then N.lcd = common(N.lcd, t) end
    end
    for _, d in ipairs(N) do d.factor = N.lcd / d.t end
    return N
  end)
end
return F
