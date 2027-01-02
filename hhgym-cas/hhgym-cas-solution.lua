-- hhgym-cas-solution.lua -- Rechenwege fuer den Unterricht: Gleichungen, Ungleichungen, Gleichungssysteme
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local W = require('hhgym-cas-solution')
--   T = W.equation("x^2-5x+6=0", "x", o, method)      Zeilen ohne das Ergebnis; nil, Fehlertext
--       method: nil (passender Weg) | "pq" | "abc" (Mitternachtsformel) | "square" (quadratische Ergaenzung)
--               | "factor" (Nullprodukt) | "substitution"
--   T = W.inequality("3-2x<7", "x", o, L)             L = Loesung aus hhgym-cas-inequality
--   T = W.system({ "2x+y=5", "x-y=1" }, { "x", "y" }, o, method)
--       method: nil | "addition" | "substitution" (Einsetzen) | "equating" (Gleichsetzen) | "gauss"
-- Die Zeilen sind Eintraege aus hhgym-cas-steps: St.tex(T) setzt sie als alignat* mit Pfeilen und \intertext.
-- T.oneway: ein Schritt war nur eine Folgerung (Quadrieren), das Ergebnis steht deshalb erst nach der Probe fest.
-- Ohne eigenen Weg liefert W.equation die Schritte aus S.steps.
local W = {}
local E = require("hhgym-cas-expression")
local S = require("hhgym-cas-equation")
local C = require("hhgym-cas-calculus")
local F = require("hhgym-cas-factor")
local M = require("hhgym-cas-multipoly")
local Q = require("hhgym-cas-rational")
local say = require("hhgym-cas-text").word
local kernel, has = E.kernel, E.has
local function lazy(n) return function() return require("hhgym-cas-" .. n) end end
local inequality, linalg = lazy("inequality"), lazy("linalg")
local function fail(s) error({ s }, 0) end
local function term(p) return E.new(p) end
local function var(x) return E.var(x) end
local function protect(f)
  local ok, r = pcall(f)
  if ok then return r end
  if type(r) ~= "table" then error(r, 0) end
  return nil, r[1]
end

------------------------------------------------------------------------
-- Zeilen
------------------------------------------------------------------------
local St = require("hhgym-cas-steps")
local lines, words = St.lines, St.word
-- Loesungen im Rechenweg: durch das logische Oder verbunden
local function either(o) return setmetatable({ logic = true }, { __index = o }) end
local function solutions(L, x, o) return S.solutiontex(L, x, either(o)) end
local OR = "\\;\\lor\\;"
local function sum(s) return s:find("[^{(^]%s*[+-]") ~= nil end
local function rational(t) local r = t:rational() return r and Q.precise(r) and r or nil end
local function negative(t) local r = t:rational() if r then return Q.cmp(r, 0) < 0 end return false end
local function bracket(t, o)                 -- als Faktor: negative Zahlen und Summen in Klammern
  local s, r = E.tex(t, o)
  if s:sub(1, 1) == "-" or (r or 3) < 2 then return "\\left(" .. s .. "\\right)" end
  return s
end
local function signed(t, o)                  -- mit Vorzeichen: +3, -2x
  local s = E.tex(t, o)
  return s:sub(1, 1) == "-" and s or "+" .. s
end
local function plustex(t, o) if t:iszero() then return "" end return signed(t, o) end
-- Umformung "durch k": k = 1/n als Malnehmen
local function divide(k, o)
  local r = k:rational()
  if r and r.d ~= 1 and (r.n == 1 or r.n == -1) then return "\\cdot " .. bracket(1 / k, o) end
  local s = "{:}\\," .. bracket(k, o)
  if #E.symbols(k) > 0 then s = s .. "\\quad(" .. E.conditiontex({ { t = k, rel = "~=" } }, o) .. ")" end
  return s
end
local relation = { ["=="] = "=", ["<"] = "<", ["<="] = "\\leq ", [">"] = ">", [">="] = "\\geq ", ["~="] = "\\neq " }
local function options(x, o) return setmetatable({ main = x }, { __index = o or {} }) end
local function letter(...)                   -- unbenutzter Buchstabe
  for _, z in ipairs { "z", "u", "v", "w", "s" } do
    local used = false
    for _, t in ipairs { ... } do used = used or t == z or E.is(t) and has(t, z) end
    if not used then return z end
  end
end

------------------------------------------------------------------------
-- Lineare Seiten: links und rechts Grad <= 1; Vorzeichenwechsel bei Ungleichungen
------------------------------------------------------------------------
-- bis k x = d; die letzte Umformung steht als Notiz, das Ergebnis selbst setzt der Aufrufer
local function linear(w, a, b, x, o, rel)
  rel = rel or "=="
  local function show(note) w.put(E.tex(a, o) .. relation[rel] .. E.tex(b, o), note) end
  if not has(a, x) then a, b, rel = b, a, inequality().flip[rel] end
  show()
  local B = E.poly(b, x)
  if B and B[1] and not B[1]:iszero() then
    local t = B[1] * var(x)
    w.note(signed(-t, o))
    a, b = a - t, b - t
    show()
  end
  local A = E.poly(a, x)
  if not has(a, x) then return end
  if not A[0]:iszero() then
    w.note(signed(-A[0], o))
    a, b = a - A[0], b - A[0]
    show()
  end
  if not (A[1] == E.new(1)) then
    local turned = negative(A[1]) and rel ~= "==" and rel ~= "~="
    w.note(divide(A[1], o) .. (turned and "\\quad" .. say(o, "(Zeichen dreht sich um)", "(sign is reversed)") or ""))
  end
end

------------------------------------------------------------------------
-- Quadratische und hoehere Gleichungen: t = 0
------------------------------------------------------------------------
local function products(w, p, x, o)          -- Produkt = 0, jeder Faktor = 0
  local Z = (select(2, F.factor(p)))
  local n, L, factors = 0, {}, {}
  for _, f in ipairs(Z) do
    if has(term(f.p), x) then
      n = n + f.m
      L[#L + 1] = E.tex(term(f.p), o) .. "=0"
    end
    factors[#factors + 1] = f
  end
  if n < 2 then return false end
  w.put(E.factortex(term(p), o) .. "=0")
  if #L > 1 then
    w.comment(words(o, "Satz vom Nullprodukt:", "Zero product property:"))
    w.put(table.concat(L, OR))
  end
  return true
end
local function split(p, x)                   -- zerfaellt in Faktoren vom Grad 1 in x?
  local good = true
  for _, f in ipairs((select(2, F.factor(p)))) do
    if has(term(f.p), x) then local _, n = E.poly(term(f.p), x) good = good and n == 1 end
  end
  return good
end
local quadratic = {}
local function discriminant(w, D, o) if rational(D) and negative(D) and not o.complex then w.remark(E.tex(D, o) .. "<0") end end
-- Wurzel aus der Diskriminante: gerundet nie, D < 0 bleibt stehen
local function root(D) if negative(D) then return nil end return E.apply("sqrt", D) end
local function base(t, o)                    -- vor einem Exponenten
  local r = t:rational()
  if r and r.d == 1 and not negative(t) then return E.tex(t, o) end
  return "\\left(" .. E.tex(t, o) .. "\\right)"
end
local function sameroot(r, D, o) return (E.tex(r, o)) == "\\sqrt{" .. E.tex(D, o) .. "}" end
function quadratic.normal(w, A, x, o)        -- durch den Leitkoeffizienten teilen
  local a = A[2]
  if not (a == E.new(1)) then
    w.note(divide(a, o))
    w.put(E.tex(var(x) ^ 2 + A[1] / a * var(x) + A[0] / a, o) .. "=0")
  end
  return A[1] / a, A[0] / a
end
-- x = first + r oder x = first - r
local function both(w, x, first, r, o, wrap)
  local a, b = first .. "+" .. bracket(r, o), first .. "-" .. bracket(r, o)
  a = a:gsub("^%+", "")
  local n = E.tex(var(x), o) .. "="
  w.put(n .. wrap(a) .. OR .. n .. wrap(b))
end
function quadratic.pq(w, A, x, o)
  local p, q = quadratic.normal(w, A, x, o)
  local name, h = E.tex(var(x), o) .. "=", -p / 2
  w.comment(words(o, "$p$-$q$-Formel $", "Quadratic formula $") .. name .. "-\\frac{p}{2}\\pm\\sqrt{\\left(\\frac{p}{2}\\right)^{2}-q}$" .. words(o, " mit $p=", " with $p=") .. E.tex(p, o) .. "$, $q=" .. E.tex(q, o) .. "$:")
  local first = h:iszero() and "" or E.tex(h, o)
  w.put(name .. first .. "\\pm\\sqrt{" .. (h:iszero() and "" or base(p / 2, o) .. "^{2}") .. signed(-q, o):gsub("^%+", h:iszero() and "" or "+") .. "}")
  local D = h * h - q
  if D:iszero() then return end
  w.put(name .. first .. "\\pm\\sqrt{" .. E.tex(D, o) .. "}")
  discriminant(w, D, o)
  local r = root(D)
  if r and not h:iszero() and rational(r) then both(w, x, first, r, o, function(s) return s end) end
end
function quadratic.abc(w, A, x, o)
  local a, b, c = A[2], A[1], A[0]
  local name = E.tex(var(x), o) .. "="
  w.comment(words(o, "Mitternachtsformel $", "Quadratic formula $") .. name .. "\\frac{-b\\pm\\sqrt{b^{2}-4ac}}{2a}$" .. words(o, " mit $a=", " with $a=") .. E.tex(a, o) .. "$, $b=" .. E.tex(b, o) .. "$, $c=" .. E.tex(c, o) .. "$:")
  local first = b:iszero() and "" or E.tex(-b, o)
  w.put(name .. "\\frac{" .. first .. "\\pm\\sqrt{" .. base(b, o) .. "^{2}-4\\cdot " .. bracket(a, o) .. "\\cdot " .. bracket(c, o) .. "}}{2\\cdot " .. bracket(a, o) .. "}")
  local D = b * b - 4 * a * c
  local low = E.tex(2 * a, o)
  if D:iszero() then return end
  w.put(name .. "\\frac{" .. first .. "\\pm\\sqrt{" .. E.tex(D, o) .. "}}{" .. low .. "}")
  discriminant(w, D, o)
  local r = root(D)
  if r and rational(r) then both(w, x, first, r, o, function(s) return "\\frac{" .. s .. "}{" .. low .. "}" end) end
end
function quadratic.square(w, A, x, o)
  local p, q = quadratic.normal(w, A, x, o)
  local X, h = var(x), p / 2
  if not q:iszero() then w.note(signed(-q, o)) w.put(E.tex(X ^ 2 + p * X, o) .. "=" .. E.tex(-q, o)) end
  local D = h * h - q
  local s = E.tex(X + h, o)
  if not h:iszero() then
    local g = negative(h) and -h or h
    w.note("+" .. base(g, o) .. "^{2}")
    w.comment(words(o, "Quadratische Ergänzung:", "Completing the square:"))
    w.put(E.tex(X ^ 2 + p * X, o) .. "+" .. base(g, o) .. "^{2}=" .. E.tex(-q, o) .. "+" .. E.tex(h * h, o))
    w.comment(words(o, "Binomische Formel:", "Perfect square:"))
    s = "\\left(" .. s .. "\\right)"
  end
  w.put(s .. "^{2}=" .. E.tex(D, o))
  discriminant(w, D, o)
  local r = root(D)
  if not r then return end
  w.note("\\sqrt{\\phantom{x}}")
  local l = E.tex(X + h, o) .. "="
  w.put(D:iszero() and l .. "0" or l .. E.tex(r, o) .. OR .. l .. E.tex(-r, o), not h:iszero() and signed(-h, o) or nil)
end
function quadratic.factor(w, A, x, o)
  local t = A[2] * var(x) ^ 2 + A[1] * var(x) + A[0]
  if not split(t.num, x) or not products(w, t.num, x, o) then fail("der Term zerfällt nicht in lineare Faktoren mit Brüchen") end
end

------------------------------------------------------------------------
-- Ersetzen: x^4-5x^2+4 mit z = x^2, 4^x-3*2^x+2 mit z = 2^x
------------------------------------------------------------------------
local function replaceable(p, x)             -- z als Term, Koeffizienten in z
  local inner = {}
  for _, v in ipairs(p:vars()) do if v == x or kernel[v] and has(var(v), x) then inner[#inner + 1] = v end end
  if #inner ~= 1 then return nil end
  local v, B, n = inner[1], p:coeffs(inner[1])
  for k = 0, n do if B[k] and has(term(B[k]), x) then return nil end end
  local g = 0
  for k = 1, n do if B[k] and not B[k]:iszero() then local a, b = g, k while b ~= 0 do a, b = b, a % b end g = a end end
  if g == 0 or v == x and g == 1 then return nil end
  local A, m = {}, n // g
  for k = 0, m do A[k] = B[g * k] and term(B[g * k]) or E.new(0) end
  return var(v) ^ g, A, m, v
end
local polynomial
-- a x^n + c = d mit n > 1: nach x^n aufloesen
local function purepower(w, l, r, x, o)
  if has(r, x) then return false end
  local A, n = E.poly(l, x)
  if not A or n < 2 or not rational(A[n]) or not rational(A[0]) or not rational(r) then return false end
  for k = 1, n - 1 do if not A[k]:iszero() then return false end end
  local v = (r - A[0]) / A[n]
  if v:iszero() then return false end
  if not A[0]:iszero() then w.note(signed(-A[0], o)) w.put(E.tex(A[n] * var(x) ^ n, o) .. "=" .. E.tex(r - A[0], o)) end
  if not (A[n] == E.new(1)) then w.note(divide(A[n], o)) w.put(E.tex(var(x) ^ n, o) .. "=" .. E.tex(v, o)) end
  if n % 2 == 0 and negative(v) then if not o.complex then w.remark(E.tex(v, o) .. "<0") end
  else w.note(n == 2 and "\\sqrt{\\phantom{x}}" or "\\sqrt[" .. n .. "]{\\phantom{x}}") end
  return true
end
local function substitute(w, p, x, o, inner, A, m)
  local z = letter(term(p), x)
  w.comment(words(o, "Substitution $", "Substitution $") .. z .. "=" .. E.tex(inner, o) .. "$:")
  local t = E.new(0)
  for k = 0, m do t = t + A[k] * var(z) ^ k end
  local oz = options(z, o)
  w.put(E.tex(t, oz) .. "=0")
  polynomial(w, t, z, oz)
  local L = S.solve(t, z, o)
  if not L or L[1].kind == "open" then fail("die Gleichung für " .. z .. " ist nicht genau lösbar") end
  w.put(solutions(L, z, oz))
  local back = {}
  for _, c in ipairs(L) do for _, s in ipairs(c.solutions or {}) do if s.t then back[#back + 1] = E.tex(inner, o) .. "=" .. E.tex(s.t, o) end end end
  if #back > 0 then
    w.comment(words(o, "Rücksubstitution:", "Substituting back:"))
    w.put(table.concat(back, OR))
  end
end
-- t = 0, t Polynom in x; die Zeile t = 0 steht schon da
function polynomial(w, t, x, o, method)
  local A, n = E.poly(t, x)
  if not A then return false end
  if not method and purepower(w, t, E.new(0), x, o) then return true end
  if method == "factor" and n ~= 2 then
    if not products(w, t.num, x, o) then fail("der Term lässt sich nicht zerlegen") end
    return true
  end
  if quadratic[method] then
    if n ~= 2 then fail("der Lösungsweg " .. method .. " passt nur zu quadratischen Gleichungen") end
    quadratic[method](w, A, x, o)
    return true
  end
  if method == "substitution" then
    local inner, B, m = replaceable(t.num, x)
    if not inner or m < 2 then fail("hier gibt es nichts zu ersetzen") end
    substitute(w, t.num, x, o, inner, B, m)
    return true
  end
  if n == 2 then
    if split(t.num, x) then return products(w, t.num, x, o) end
    if #E.symbols(t) == 1 then quadratic.pq(w, A, x, o) return true end
    return false
  end
  local inner, B, m = replaceable(t.num, x)
  if inner and m == 2 and rational(B[0]) and rational(B[1]) and rational(B[2]) then substitute(w, t.num, x, o, inner, B, m) return true end
  return products(w, t.num, x, o)
end

------------------------------------------------------------------------
-- Gleichungen
------------------------------------------------------------------------
local origin                                 -- Ausgangsgleichung, wenn mehrmals quadriert wird
local function check(w, l, r, x, o, candidates)          -- Probe in der Ausgangsgleichung
  if origin then l, r = origin[1], origin[2] end
  if #candidates > 0 then w.comment(words(o, "Probe:", "Check:")) end
  for _, s in ipairs(candidates) do
    if s.t then
      local env = { [x] = s.t }
      local ok, u = pcall(E.subst, l, env)
      local ok2, v = pcall(E.subst, r, env)
      local real = ok and ok2 and E.value(u) == E.value(u) and E.value(v) == E.value(v)
      local head = E.tex(var(x), o) .. "=" .. E.tex(s.t, o) .. "\\colon"
      if not real then w.put(say(o, "nicht definiert", "undefined"), nil, head)
      else
        local same = u == v or math.abs(E.value(u) - E.value(v)) < 1e-9
        w.put(E.tex(u, o) .. (same and "=" or "\\neq ") .. E.tex(v, o), nil, head)
        if not same then w.remark(say(o, "Scheinlösung", "extraneous")) end
      end
    end
  end
end
local function realsolutions(t, x, o)
  local L = S.solve(t, x, o)
  if not L or #L > 1 or L[1].kind == "open" then return nil end
  return L[1].solutions, L
end
local function side(l, r, x, o) return E.tex(l, o) .. "=" .. E.tex(r, o) end
local solveline
-- l = r mit Polynomen in x
local function polynomials(w, l, r, x, o, method)
  local t = l - r
  local _, n = E.poly(t, x)
  local _, a = E.poly(l, x)
  local _, b = E.poly(r, x)
  if (n or 0) <= 1 and (a or 0) <= 1 and (b or 0) <= 1 then
    if method then fail("der Lösungsweg " .. method .. " passt nicht zu einer linearen Gleichung") end
    linear(w, l, r, x, o)
    return true
  end
  w.put(side(l, r, x, o))
  if (n or 0) <= 1 then
    -- hohe Potenzen fallen weg
    local top = E.new(0)
    local B = E.poly(r, x)
    for k = 2, b do top = top + B[k] * var(x) ^ k end
    w.note(signed(-top, o))
    linear(w, l - top, r - top, x, o)
    return true
  end
  if not method and purepower(w, l, r, x, o) then return true end
  if not r:iszero() then
    local A = E.poly(t, x)
    if negative(A[n]) then      -- 0 = r - l, damit x^n ein positives Vorzeichen hat
      t = -t
      if not l:iszero() then w.note(signed(-l, o)) end
      w.put("0=" .. E.tex(t, o))
    else w.note(signed(-r, o)) w.put(E.tex(t, o) .. "=0") end
  end
  return polynomial(w, t, x, o, method)
end
-- ln u + ln v = c, ebenso lg, lb und log zu einer festen Basis
local function logarithms(w, l, r, x, o, t)
  if #E.symbols(t) > 1 then return false end
  local prod, rest, first = E.new(1), t, nil
  for _, s in ipairs(t.num:terms()) do
    local v = next(s.e)
    if v and has(var(v), x) then
      if next(s.e, v) or s.e[v] > 1 or not ({ ln = 1, lg = 1, lb = 1, log = 1 })[kernel[v].fn] or kernel[v].fn == "log" and has(kernel[v].a, x) or s.c.d ~= 1 or math.abs(s.c.n) > 5 then return false end
      first = first or kernel[v]
      if first.fn ~= kernel[v].fn or first.fn == "log" and not (first.a == kernel[v].a) then return false end
      prod, rest = prod * (first.fn == "log" and kernel[v].b or kernel[v].a) ^ s.c.n, rest - var(v) * E.new(s.c)
    end
  end
  local b = first.fn == "lg" and E.new(10) or first.fn == "lb" and E.new(2) or first.a
  local value = first.fn == "ln" and E.apply("exp", -rest) or b ^ -rest
  if not E.poly(prod, x) and not E.poly(term(prod.num), x) then return false end
  w.comment(words(o, "Logarithmengesetze:", "Laws of logarithms:"))
  w.imply()
  local sign = ({ ln = "\\ln", lg = "\\lg", lb = "\\operatorname{lb}" })[first.fn] or "\\log_{" .. E.tex(b, o) .. "}"
  w.put(sign .. "\\left(" .. E.factortex(prod, o) .. "\\right)=" .. E.tex(-rest, o), (first.fn == "ln" and "\\mathrm{e}" or E.tex(b, o)) .. "^{\\ldots}")
  if prod.den:const() then if not solveline(w, prod, value, x, o) then return false end
  else
    w.put(E.tex(prod, o) .. "=" .. E.tex(value, o), "\\cdot " .. bracket(term(prod.den), o))
    if not solveline(w, term(prod.num), value * term(prod.den), x, o) then return false end
  end
  local L, all = realsolutions(prod - value, x, o)
  if not L then return false end
  w.put(solutions(all, x, o))
  check(w, l, r, x, o, L)
  return true
end
-- zwei Wurzeln: eine allein auf eine Seite, zweimal quadrieren
local function tworoots(w, l, r, x, o, t, K)
  if #K ~= 2 or kernel[K[1]].fn ~= "sqrt" or kernel[K[2]].fn ~= "sqrt" or #E.symbols(t) > 1 then return false end
  local u = K[1]
  local A, n = t.num:coeffs(u)
  if n ~= 1 or t.num:degree(K[2]) ~= 1 or not A[1]:const() then return false end
  if E.value(term(A[1])) < 0 then u = K[2] A, n = t.num:coeffs(u) if not A[1]:const() then return false end end
  local v = -term(A[0] or M.new(0)) / term(A[1])
  w.put(side(var(u), v, x, o), "(\\ldots)^{2}")
  w.imply()
  w.put(side(kernel[u].a, v ^ 2, x, o))
  origin = { l, r }
  local done = solveline(w, kernel[u].a, v ^ 2, x, o)
  origin = nil
  return done
end
-- a b^(..) = c d^(..): beide Seiten logarithmieren
local function powers(w, l, r, x, o, t)
  local D = t.num:terms()
  if #D ~= 2 or not t.den:const() or has(term(t.den), x) then return false end
  local S_ = {}
  for i, s in ipairs(D) do
    local lin, c = E.new(0), E.new(s.c)
    for v, m in pairs(s.e) do
      local k = kernel[v]
      if k and k.fn == "exp" then lin = lin + k.a * m
      elseif k and k.fn == "pow" and not has(k.a, x) then lin = lin + k.b * m * E.apply("ln", k.a)
      elseif has(var(v), x) then return false
      else c = c * var(v) ^ m end
    end
    if not has(lin, x) or not E.poly(lin, x) then return false end
    S_[i] = { lin = lin, c = c }
  end
  local a, b = S_[1], S_[2]
  if #E.symbols(a.c) + #E.symbols(b.c) > 0 then return false end
  if E.value(a.c) * E.value(b.c) > 0 then return true end
  if E.value(a.c) < 0 then a, b = b, a end
  local lt, rt = E.new(0), E.new(0)
  for i, s in ipairs(D) do local y = term(M.new(s.c)) for v, m in pairs(s.e) do y = y * var(v) ^ m end if Q.cmp(s.c, 0) > 0 then lt = y else rt = -y end end
  w.put(side(lt, rt, x, o), "\\ln")
  local function log(s, c) local v = E.apply("ln", c) return v + s.lin end
  local L, R_ = log(a, a.c), log(b, -b.c)
  w.put(side(L, R_, x, o))
  local A, B = E.poly(L, x), E.poly(R_, x)
  if #A > 1 or #B > 1 then return false end
  local k = (A[1] or E.new(0)) - (B[1] or E.new(0))
  local c = (B[0] or E.new(0)) - (A[0] or E.new(0))
  w.put(E.tex(var(x), o) .. "\\cdot \\left(" .. E.tex(k, o) .. "\\right)=" .. E.tex(c, o), "{:}\\,\\left(" .. E.tex(k, o) .. "\\right)")
  return true
end
-- Winkelfunktionen: alles durch eine ausdruecken, a sin u + b cos u als eine Sinusfunktion, Zerlegen nach dem Additionssatz
local function trigonometric(w, l, r, x, o, t, K)
  if not t.den:const() or #E.symbols(t) > 1 then return false end
  local same = true
  for _, v in ipairs(K) do
    if kernel[v].fn ~= "sin" and kernel[v].fn ~= "cos" then return false end
    same = same and kernel[v].a == kernel[K[1]].a
  end
  local function factored(t)
    w.put(E.tex(t, o) .. "=0")
    return products(w, t.num, x, o)
  end
  if not same then
    local u = E.spread(t)
    if E.text(u) == E.text(t) then return false end
    w.comment(words(o, "Additionssätze:", "Addition formulas:"))
    return factored(u)
  end
  if #K ~= 2 then return false end
  local c, s = K[1], K[2]
  if kernel[c].fn ~= "cos" then c, s = s, c end
  local p, arg = t.num, E.tex(kernel[c].a, o)
  local wrap = #arg > 3 and "\\left(" .. arg .. "\\right)" or "(" .. arg .. ")"
  for _, q in ipairs { { c, s, "\\cos^{2}", "\\sin^{2}" }, { s, c, "\\sin^{2}", "\\cos^{2}" } } do
    local B, n = p:coeffs(q[1])
    local even = n > 0
    for k = 1, n, 2 do even = even and (not B[k] or B[k]:iszero()) end
    if even then
      local z = letter(t, x)
      local f = M.new(0)
      for k = 0, n, 2 do if B[k] then f = f + B[k]:subst(q[2], M.var(z)) * (1 - M.var(z, 2)) ^ (k // 2) end end
      local u = term(f)
      local A, d = E.poly(u, z)
      if negative(A[d]) then u = -u end
      if E.tex(l, o):find(q[3], 1, true) or E.tex(r, o):find(q[3], 1, true) then w.comment("$" .. q[3] .. wrap .. "=1-" .. q[4] .. wrap .. "$:") end
      w.comment(words(o, "Substitution $", "Substitution $") .. z .. "=" .. E.tex(var(q[2]), o) .. "$:")
      local oz = options(z, o)
      w.put(E.tex(u, oz) .. "=0")
      if d == 1 then return false end
      polynomial(w, u, z, oz)
      local L = S.solve(u, z, o)
      if not L or L[1].kind == "open" then return false end
      w.put(solutions(L, z, oz))
      local back = {}
      for _, y in ipairs(L[1].solutions or {}) do
        if not y.t then return false end
        back[#back + 1] = { s = E.tex(var(q[2]), o) .. "=" .. E.tex(y.t, o), none = math.abs(E.value(y.t)) > 1 + 1e-12 }
      end
      if #back > 0 then
        w.comment(words(o, "Rücksubstitution:", "Substituting back:"))
        local T, no = {}, {}
        for i, y in ipairs(back) do T[i] = y.s if y.none then no[#no + 1] = "$" .. y.s .. "$" end end
        w.put(table.concat(T, OR))
        if #no > 0 then w.comment(table.concat(no, ", ") .. words(o, " hat keine Lösung.", " has no solution.")) end
      end
      return true
    end
  end
  local B, n = p:coeffs(c)
  if n ~= 1 or p:degree(s) ~= 1 or not B[1]:const() then return products(w, p, x, o) end
  local A = B[0]:coeffs(s)
  local a, b, d = term(A[1]), term(B[1]), term(A[0] or M.new(0))
  if #E.symbols(a) > 0 then return false end
  if d:iszero() then
    w.comment(words(o, "Wo $\\cos", "Where $\\cos") .. wrap .. words(o, "=0$ ist, gilt die Gleichung nicht. Division durch $\\cos", "=0$ the equation does not hold. Division by $\\cos") .. wrap .. "$:")
    w.put("\\tan" .. wrap .. "=" .. E.tex(-b / a, o))
    return true
  end
  local R_ = E.apply("sqrt", a * a + b * b)
  if E.value(a) < 0 then R_ = -R_ end
  local f = E.apply("atan", b / a)
  local inner = "\\sin\\left(" .. E.tex(kernel[s].a + f, o) .. "\\right)"
  w.comment("$a\\sin u+b\\cos u=\\sqrt{a^{2}+b^{2}}\\,\\sin(u+\\varphi)$" .. words(o, " mit ", " with ") .. "$\\tan\\varphi=\\frac{b}{a}$:")
  w.put((R_ == E.new(1) and "" or E.tex(R_, o) .. "\\,") .. inner .. "=" .. E.tex(-d, o), not (R_ == E.new(1)) and divide(R_, o) or nil)
  w.put(inner .. "=" .. E.tex(-d / R_, o))
  return true
end
-- ein Baustein mit x, vorn Grad 1: a K + b = 0
local isolate
function isolate(w, l, r, x, o, method)
  local t = l - r
  if not t.den:const() then
    local d = term(t.den)
    -- tan u = c
    for _, v in ipairs(t.den:vars()) do
      local k = kernel[v]
      if k and k.fn == "cos" and d == var(v) and t.num:degree(v) <= 1 and not method then
        local si = "sin" .. v:sub(4)
        local A, n = t.num:coeffs(si)
        if kernel[si] and n == 1 and A[1]:const() then
          local c = term(A[0] or M.new(0)) / var(v)
          if not has(c, x) then local arg = E.tex(k.a, o) w.put("\\tan" .. (#arg > 3 and "\\left(" .. arg .. "\\right)" or "(" .. arg .. ")") .. "=" .. E.tex(-c / term(A[1]), o)) return true end
        end
      end
    end
    if E.above(d, o) and not method then         -- der Nenner ist immer positiv
      w.note("\\cdot " .. bracket(d, o))
      w.put(side(l * d, r * d, x, o))
      return isolate(w, l * d, r * d, x, o)
    end
    return false
  end
  local K, plain = {}, false
  for _, v in ipairs(t.num:vars()) do if v == x then plain = true elseif has(var(v), x) then K[#K + 1] = v end end
  if #K > 1 and not method and not plain then
    if powers(w, l, r, x, o, t) then return true end
    if kernel[K[1]].fn == "sqrt" then return tworoots(w, l, r, x, o, t, K) end
    if kernel[K[1]].fn == "sin" or kernel[K[1]].fn == "cos" then return trigonometric(w, l, r, x, o, t, K) end
    return logarithms(w, l, r, x, o, t)
  end
  if #K == 2 and not method and kernel[K[1]].fn == "sqrt" then return tworoots(w, l, r, x, o, t, K) end
  if #K ~= 1 then return false end
  local name, k = K[1], kernel[K[1]]
  if k.fn == "exp" and not method and l.den:const() and #l.num:terms() == 1 and not has(r, x) and #E.symbols(t) == 1 and E.poly(k.a, x) then
    local c = E.new(l.num:terms()[1].c)       -- c e^(..) = r
    if E.value(r / c) <= 0 then return true end
    if not (c == E.new(1)) then w.note(divide(c, o)) l, r = l / c, r / c w.put(side(l, r, x, o)) end
    w.note("\\ln")
    return solveline(w, E.apply("ln", l), E.apply("ln", r), x, o)
  end
  local B, n = t.num:coeffs(name)
  if n ~= 1 then
    local inner, A, m = replaceable(t.num, x)
    if not inner or m < 2 or method and method ~= "substitution" then return false end
    if not r:iszero() then w.put(E.tex(t, o) .. "=0") end
    substitute(w, t.num, x, o, inner, A, m)
    return true
  end
  if method then return false end
  if has(term(B[1]), x) or #E.symbols(t) > 1 then return false end
  local value = -term(B[0] or M.new(0)) / term(B[1])
  local function deeper(a, v)
    if a == var(x) then return true end
    if E.poly(a, x) and E.poly(v, x) or not has(v, x) then return solveline(w, a, v, x, o) end
    return true
  end
  w.put(side(var(name), value, x, o))
  if k.fn == "sqrt" or k.fn == "root" then
    local m = k.fn == "sqrt" and 2 or k.n
    if not has(value, x) and negative(value) and m % 2 == 0 then return true end
    w.note("(\\ldots)^{" .. m .. "}")
    if not E.poly(k.a, x) or not E.poly(value, x) then return false end
    local oneway = m % 2 == 0 and has(value, x)
    if oneway then w.imply() end           -- Quadrieren ist nur eine Folgerung
    if not solveline(w, k.a, value ^ m, x, o) then return false end
    local L, all = realsolutions(k.a - value ^ m, x, o)
    if not L then return false end
    if oneway then
      w.put(solutions(all, x, o))
      check(w, l, r, x, o, L)
    end
    return true
  end
  if plain then return false end
  if k.fn == "abs" then
    if negative(value) then return true end
    if value:iszero() then return deeper(k.a, value) end
    w.put(side(k.a, value, x, o) .. OR .. side(k.a, -value, x, o))
    return true
  end
  local v = E.value(value)
  if k.fn == "exp" then if v <= 0 then return true end w.note("\\ln") return deeper(k.a, E.apply("ln", value)) end
  if k.fn == "pow" and not has(k.a, x) then
    if v <= 0 then return true end
    w.note("\\log_{" .. E.tex(k.a, o) .. "}")
    local e = E.apply("log", k.a, value)
    if k.b == var(x) and not rational(e) then w.put(E.tex(var(x), o) .. "=\\log_{" .. E.tex(k.a, o) .. "}\\left(" .. E.tex(value, o) .. "\\right)") end
    return deeper(k.b, e)
  end
  local base = ({ ln = var("e"), lg = E.new(10), lb = E.new(2) })[k.fn]
  if base then
    local u = k.fn == "ln" and E.apply("exp", value) or base ^ value
    w.note((k.fn == "ln" and "\\mathrm{e}" or E.tex(base, o)) .. "^{\\ldots}")
    return deeper(k.a, u)
  end
  if k.fn == "log" and not has(k.a, x) then w.note(E.tex(k.a, o) .. "^{\\ldots}") return deeper(k.b, k.a ^ value) end
  return k.fn == "sin" or k.fn == "cos"
end
function solveline(w, l, r, x, o, method)
  if E.poly(l, x) and E.poly(r, x) then return polynomials(w, l, r, x, o, method) end
  return isolate(w, l, r, x, o, method)
end
-- Bruchgleichung: Definitionsmenge, mit dem Hauptnenner malnehmen
local function fractions(w, l, r, x, o, method, Cond)
  local bad, seen = {}, {}
  for _, c in ipairs(Cond) do
    if c.rel ~= "~=" then return false end
    if has(c.t, x) then
      local Z = realsolutions(c.t, x, o)
      if not Z then return false end
      for _, s in ipairs(Z) do
        if not s.t then return false end
        local k = E.text(s.t)
        if not seen[k] then seen[k] = true bad[#bad + 1] = s.t end
      end
    end
  end
  table.sort(bad, function(a, b) return E.value(a) < E.value(b) end)
  local D = {}
  for i, t in ipairs(bad) do D[i] = E.tex(t, o) end
  if #bad > 0 then
    w.comment(words(o, "Definitionsmenge $", "Domain $") .. "D=\\mathbb{R}\\setminus\\left\\{" .. table.concat(D, o.lang == "en" and ",\\," or ";\\,") .. "\\right\\}$" .. words(o, "; für $x\\in D$ gilt:", "; for $x\\in D$:"):gsub("x", (E.tex(var(x), o):gsub("%%", "%%%%")), 1))
  end
  local d = l.den * M.divide(r.den, M.gcd(l.den, r.den))
  if d:const() then return false end
  local h = E.factortex(term(d), o)
  if #(select(2, F.factor(d))) == 1 and select(2, F.factor(d))[1].m == 1 and #d:terms() > 1 then h = "\\left(" .. h .. "\\right)" end
  w.note("\\cdot " .. h)
  local a, b = l * term(d), r * term(d)
  if not polynomials(w, a, b, x, o, method) then return false end
  local L = realsolutions(a - b, x, o)
  if L then
    w.put(solutions({ { kind = #L > 0 and "finite" or "none", conditions = {}, solutions = L } }, x, o))
    for _, s in ipairs(L) do if s.t and seen[E.text(s.t)] then w.comment("$" .. E.tex(s.t, o) .. "\\notin D$") end end
  end
  return true
end
function W.equation(src, x, o, method)
  o = options(x, o)
  if method and not quadratic[method] and method ~= "substitution" or method == "normal" then
    return nil, "unbekannter Lösungsweg '" .. method .. "' (pq, abc, square, factor, substitution)"
  end
  local T, err = protect(function()
    local l, r, t, Cond = S.read(src, o)
    local w = lines()
    local sides = inequality().relations(src)
    w.put(C.inputtex(sides[1], o) .. "=" .. C.inputtex(sides[2] or "0", o))
    if not has(t, x) and not has(term(l.den), x) and not has(term(r.den), x) then return w.rows() end
    if #E.symbols(t) > 1 and not method then
      local _, n = E.poly(t, x)
      if n ~= 1 or not E.poly(l, x) or not E.poly(r, x) then return false end
    end
    local good
    if E.poly(l, x) and E.poly(r, x) and t.den:const() and l.den:const() and r.den:const() then good = polynomials(w, l, r, x, o, method)
    elseif #E.symbols(t) <= 1 and #E.symbols(l) <= 1 and #E.symbols(r) <= 1 and E.poly(term(t.num), x) and E.poly(term(l.num), x) and E.poly(term(r.num), x) then good = fractions(w, l, r, x, o, method, Cond)
    elseif #E.symbols(t) == 1 then good = isolate(w, l, r, x, o, method) end
    if not good then if method then fail("der Lösungsweg " .. method .. " passt nicht zu dieser Gleichung") end return false end
    return w.rows()
  end)
  if T == false then
    local L
    L, err = S.steps(src, x, o)
    if not L then return nil, err end
    local _, _, t = S.read(src, o)
    local w = lines()
    for i, s in ipairs(L) do
      if i > 1 and not E.above(term(t.den), o) then w.imply() end
      w.put(s)
    end
    return w.rows()
  end
  return T, err
end

------------------------------------------------------------------------
-- Ungleichungen
------------------------------------------------------------------------
function W.inequality(src, x, o, L)
  o = options(x, o)
  return protect(function()
    local sides, rels = inequality().relations(src)
    local V = {}
    for i, s in ipairs(sides) do local t, err = E.parse(s, o) V[i] = t or fail(err) end
    local w = lines()
    local first = C.inputtex(sides[1], o)
    for i, r in ipairs(rels) do first = first .. relation[r] .. C.inputtex(sides[i + 1], o) end
    w.put(first)
    local low = true
    for i, t in ipairs(V) do local A, n = E.poly(t, x) low = low and A ~= nil and n <= 1 end
    if #rels == 1 and low and has(V[1] - V[2], x) then
      local A = E.poly(V[1] - V[2], x)
      if #E.symbols(A[1]) == 0 then linear(w, V[1], V[2], x, o, rels[1]) end
      return w.rows()
    end
    if #rels == 2 and low and not has(V[1], x) and not has(V[3], x) and has(V[2], x) then
      local A = E.poly(V[2], x)
      if #E.symbols(A[1]) > 0 then return w.rows() end
      local function show(t) w.put(E.tex(V[1], o) .. relation[rels[1]] .. E.tex(t, o) .. relation[rels[2]] .. E.tex(V[3], o)) end
      show(V[2])
      if not A[0]:iszero() then
        w.note(signed(-A[0], o))
        for i = 1, 3 do V[i] = V[i] - A[0] end
        show(V[2])
      end
      if not (A[1] == E.new(1)) then w.note(divide(A[1], o) .. (negative(A[1]) and "\\quad" .. say(o, "(Zeichen drehen sich um)", "(signs are reversed)") or "")) end
      return w.rows()
    end
    if #rels > 1 then return w.rows() end
    local t = V[1] - V[2]
    local rel = relation[rels[1]]
    if not V[2]:iszero() then
      if V[1].den:const() and V[2].den:const() then w.note(signed(-V[2], o)) end
      w.put(E.tex(t, o) .. rel .. "0")
    end
    local function count(p) local n = 0 for _, f in ipairs((select(2, F.factor(p)))) do n = n + f.m end return n end
    if count(t.num) > 1 or count(t.den) > 1 then w.put(E.factortex(t, o) .. rel .. "0") end
    local T = L and #L == 1 and L[1].table
    if T and #T.points > 0 and #T.points <= 6 then w.comment(words(o, "Vorzeichentabelle:", "Sign table:")) w.show(inequality().tabletex(T, x, o)) end
    return w.rows()
  end)
end

------------------------------------------------------------------------
-- Systeme mit zwei Gleichungen und zwei Unbekannten
------------------------------------------------------------------------
local function whole(r) return r.d == 1 end
-- a*(ersatz) + b*v = c als Formel; first: der Ersatz steht vorn
local function inserted(a, s, b, v, c, o, first)
  local function part(k, tex, lead)
    if k:iszero() then return "" end
    local t = E.tex(k, o)
    if t == "1" then t = "" elseif t == "-1" then t = "-" else t = t .. (tex:sub(1, 5) == "\\left" and "\\cdot " or "") end
    return (lead or t:sub(1, 1) == "-") and t .. tex or "+" .. t .. tex
  end
  local p = function(lead) return part(a, "\\left(" .. s .. "\\right)", lead) end
  local q = function(lead) return part(b, E.tex(var(v), o), lead) end
  local out = first and p(true) .. q(false) or q(true)
  if not first then out = out .. p(out == "") end
  return out .. "=" .. E.tex(c, o)
end
function W.system(eqs, names, o, method)
  o = o or {}
  if method and not ({ addition = 1, substitution = 1, equating = 1, gauss = 1 })[method] then
    return nil, "unbekannter Lösungsweg '" .. method .. "' (addition, substitution, equating, gauss)"
  end
  return protect(function()
    local A = {}
    for i, s in ipairs(eqs) do
      local _, _, t = S.read(s, o)
      A[i] = {}
      for j, v in ipairs(names) do
        local K, n = E.poly(t, v)
        if not K or n > 1 then fail("Gleichung " .. i .. " ist nicht linear in " .. v) end
        A[i][j], t = n == 1 and K[1] or E.new(0), K[0]
      end
      A[i][#names + 1] = -t
      for _, k in ipairs(A[i]) do for _, v in ipairs(names) do if has(k, v) then fail("Gleichung " .. i .. " ist nicht linear") end end end
    end
    local small = #eqs == 2 and #names == 2
    if small then for i = 1, 2 do for j = 1, 3 do small = small and rational(A[i][j]) ~= nil end end end
    if method and method ~= "gauss" and not small then fail("der Lösungsweg " .. method .. " geht nur bei zwei Gleichungen mit zwei Unbekannten ohne Parameter") end
    if method == "gauss" or not small then
      for _, r in ipairs(A) do for _, v in ipairs(r) do if #E.symbols(v) > 0 then fail("mit Parametern gibt es keinen Rechenweg") end end end
      for i, r in ipairs(A) do for j, v in ipairs(r) do A[i][j] = v:rational() or v end end
      return linalg().gausstex(A, setmetatable({ columns = #names, reduced = true }, { __index = o }))
    end
    local w = lines()
    local roman = { "\\mathrm{I}\\colon", "\\mathrm{II}\\colon" }
    local number = { "\\mathrm{I}", "\\mathrm{II}" }
    local function row(r) return E.tex(r[1] * var(names[1]) + r[2] * var(names[2]), o) .. "=" .. E.tex(r[3], o) end
    for i = 1, 2 do
      w.put(C.inputtex(inequality().relations(eqs[i])[1], o) .. "=" .. C.inputtex(inequality().relations(eqs[i])[2] or "0", o), nil, roman[i])
    end
    local function zero(i, j) return A[i][j]:iszero() end
    local function name(j) return E.tex(var(names[j]), o) end
    -- eine Gleichung nur mit names[j]: k v = d; liefert den Wert, nil ohne eindeutige Loesung
    local function single(l, r, j)
      w.put(side(l, r, names[j], o))
      linear(w, l, r, names[j], o)
      local K = E.poly(l - r, names[j])
      if not K[1] or K[1]:iszero() then return nil end
      local v = -K[0] / K[1]
      w.put(name(j) .. "=" .. E.tex(v, o))
      return v
    end
    local function express(i, j)            -- names[j] aus Gleichung i
      return (A[i][3] - A[i][3 - j] * var(names[3 - j])) / A[i][j]
    end
    local function rowline(i) return A[i][1] * var(names[1]) + A[i][2] * var(names[2]) end
    -- names[j] ist bekannt: in Gleichung i einsetzen
    local function insert(v, j, i)
      local s = E.tex(v, o)
      local k, b = A[i][j], A[i][3 - j]
      local function num(k, lead)
        local t = E.tex(k, o)
        if t == "1" then t = "" elseif t == "-1" then t = "-" else t = t .. "\\cdot " end
        local f = bracket(v, o)
        if t == "" and lead then f = s end
        return (lead or t:sub(1, 1) == "-") and t .. f or "+" .. t .. f
      end
      local rest = E.tex(b * var(names[3 - j]), o)
      local text
      if k:iszero() then text = rest
      elseif j == 1 then text = num(k, true) .. (rest:sub(1, 1) == "-" and rest or "+" .. rest)
      else text = rest .. num(k, false) end
      w.comment("$" .. name(j) .. "=" .. s .. words(o, "$ in $", "$ into $") .. number[i] .. words(o, "$ einsetzen:", "$:"))
      w.put(text .. "=" .. E.tex(A[i][3], o), nil, roman[i])
      single(b * var(names[3 - j]) + k * v, A[i][3], 3 - j)
    end
    method = method or "addition"
    if method == "addition" then
      for i = 1, 2 do                        -- eine Gleichung enthaelt nur eine Unbekannte
        for j = 1, 2 do
          if not zero(i, j) and zero(i, 3 - j) and not zero(3 - i, 3 - j) then
            local v = single(rowline(i), A[i][3], j)
            insert(v, j, 3 - i)
            return w.rows()
          end
        end
      end
      local inputs = {}
      for i = 1, 2 do inputs[i] = row(A[i]) end
      if inputs[1] ~= w.L[1].s or inputs[2] ~= w.L[2].s then
        w.comment(words(o, "Geordnet:", "Rearranged:"))
        for i = 1, 2 do w.put(inputs[i], nil, roman[i]) end
      end
      -- die Unbekannte mit dem kleineren Aufwand faellt weg
      local best
      for j = 1, 2 do
        if not zero(1, j) and not zero(2, j) then
          local q = rational(A[2][j] / A[1][j])          -- m1 * I + m2 * II mit m1 / m2 = -q
          if math.type(q.n) ~= "integer" or math.type(q.d) ~= "integer" then fail("die Koeffizienten sind zu groß") end
          local cost = math.abs(q.n) + q.d
          if not best or cost < best.cost then best = { j = j, m1 = -q.n, m2 = q.d, cost = cost } end
        end
      end
      if not best then return w.rows() end
      local m1, m2 = best.m1, best.m2
      if m1 < 0 and m2 > 0 and m2 == 1 and m1 == -1 then m1, m2 = 1, -1 end      -- I - II
      local function mult(m, r, lead)
        local a = math.abs(m)
        return (m < 0 and "-" or lead and "" or "+") .. (a == 1 and "" or a .. "\\cdot ") .. r
      end
      local head = m1 > 0 and mult(m1, number[1], true) .. mult(m2, number[2]) or mult(m2, number[2], true) .. mult(m1, number[1])
      local N = {}
      for k = 1, 3 do N[k] = A[1][k] * m1 + A[2][k] * m2 end
      local j = 3 - best.j
      w.put(row(N), nil, head .. "\\colon")
      if N[j]:iszero() then return w.rows() end
      local v = N[3] / N[j]
      if not (N[j] == E.new(1)) then w.note(divide(N[j], o)) w.put(name(j) .. "=" .. E.tex(v, o)) end
      insert(v, j, zero(1, best.j) and 2 or 1)
      return w.rows()
    end
    -- bequemste Unbekannte zum Aufloesen: Koeffizient 1 oder -1
    local function cost(i, j)
      if zero(i, j) then return 1000 end
      local r = rational(A[i][j])
      return (r.n == 1 and 0 or r.n == -1 and 1 or 5) + (whole(r) and 0 or 3) + (zero(i, 3 - j) and -0.5 or 0)
    end
    local function solved(i, j)            -- steht schon als y = .. da?
      local l, r = S.read(eqs[i], o)
      return l == var(names[j]) and not has(r, names[j])
    end
    if method == "equating" then
      local j = cost(1, 2) + cost(2, 2) <= cost(1, 1) + cost(2, 1) and 2 or 1
      if zero(1, j) or zero(2, j) then j = 3 - j end
      if zero(1, j) or zero(2, j) then fail("beim Gleichsetzen müssen beide Gleichungen dieselbe Unbekannte enthalten") end
      local a, b = express(1, j), express(2, j)
      if not solved(1, j) or not solved(2, j) then
        w.comment(words(o, "Nach $", "Solved for $") .. name(j) .. words(o, "$ aufgelöst:", "$:"))
        w.put(name(j) .. "=" .. E.tex(a, o), nil, roman[1])
        w.put(name(j) .. "=" .. E.tex(b, o), nil, roman[2])
      end
      w.comment(words(o, "Gleichsetzen:", "Equating:"))
      w.open()
      w.put(E.tex(a, o) .. "=" .. E.tex(b, o))
      if a == b or not has(a - b, names[3 - j]) then return w.rows() end
      local v = single(a, b, 3 - j)
      w.comment("$" .. name(3 - j) .. "=" .. E.tex(v, o) .. words(o, "$ in $", "$ into $") .. number[1] .. words(o, "$ einsetzen:", "$:"))
      w.open()
      w.put(name(j) .. "=" .. E.tex(E.subst(a, { [names[3 - j]] = v }), o))
      return w.rows()
    end
    local bi, bj
    for i = 1, 2 do for _, j in ipairs { 2, 1 } do if not bi or cost(i, j) < cost(bi, bj) then bi, bj = i, j end end end
    if zero(bi, bj) then return w.rows() end
    local a, k = express(bi, bj), 3 - bi
    if not solved(bi, bj) then w.comment("$" .. number[bi] .. words(o, "$ nach $", "$ solved for $") .. name(bj) .. words(o, "$ aufgelöst:", "$:")) w.put(name(bj) .. "=" .. E.tex(a, o), nil, roman[bi]) end
    if not zero(k, bj) then
      w.comment("$" .. number[bi] .. words(o, "$ in $", "$ into $") .. number[k] .. words(o, "$ einsetzen:", "$:"))
      w.put(inserted(A[k][bj], E.tex(a, o), A[k][3 - bj], names[3 - bj], A[k][3], o, bj == 1), nil, roman[k])
    end
    local l = A[k][bj] * a + A[k][3 - bj] * var(names[3 - bj])
    if not has(l, names[3 - bj]) then w.put(side(l, A[k][3], nil, o)) return w.rows() end
    local v = single(l, A[k][3], 3 - bj)
    w.comment("$" .. name(3 - bj) .. "=" .. E.tex(v, o) .. words(o, "$ in $", "$ into $") .. number[bi] .. words(o, "$ einsetzen:", "$:"))
    w.open()
    w.put(name(bj) .. "=" .. E.tex(E.subst(a, { [names[3 - bj]] = v }), o))
    return w.rows()
  end)
end
return W
