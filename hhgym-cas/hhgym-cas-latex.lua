-- hhgym-cas-latex.lua -- Bruecke zwischen den Befehlen aus hhgym-cas.sty und den Rechenmodulen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local B = require('hhgym-cas-latex')
--   s, err = B.run("Diff", { "x^2", "x" }, o)     Formel zum Befehl \casDiff{x^2}{x};  bei Fehlern nil, Text
--   B.raw("sqrt(2)")                              Lua-Zahl als Text fuer \casRawValue
--   B.let("A", "1,2;3,4", o), B.names             gespeicherte Terme (hhgym-cas-expression) und Matrizen, im ganzen Dokument
--   B.commands[name](Angaben, o)                  je Befehl eine Funktion: Formel oder Liste von Formeln (Rechenweg), Ergebnis
-- o: lang, digits, complex, positive = {..} wie in den Rechenmodulen, dazu equation, steps, conditions, store, order, from, to,
-- angle, rule, columns, reduced, normalize, sequence, seed, sample, model, method, form, notation (siehe Dokumentation).
local B = { names = {}, commands = {} }
local E = require("hhgym-cas-expression")
local C = require("hhgym-cas-calculus")
local X = require("hhgym-cas-matrix")
local L = require("hhgym-cas-linalg")
local Q = require("hhgym-cas-rational")
local G = require("hhgym-cas-gaussian")
local S = require("hhgym-cas-text")
local R = require("hhgym-cas-reader")
local St = require("hhgym-cas-steps")
local def = B.commands
local function lazy(name) return function() return require("hhgym-cas-" .. name) end end
local equation, integral, cluster = lazy("equation"), lazy("integral"), lazy("cluster")
local inequality, solution = lazy("inequality"), lazy("solution")
local divisors, modular, combinatorics = lazy("divisors"), lazy("modular"), lazy("combinatorics")

local function fail(s) error({ s }, 0) end
local function check(v, err) if v == nil then fail(err or "kein Ergebnis") end return v, err end
local function trim(s) return S.trim(s) end
local say = require("hhgym-cas-text").word
local function ismatrix(v) return type(v) == "table" and not E.is(v) and type(v[1]) == "table" end

------------------------------------------------------------------------
-- Angaben lesen
------------------------------------------------------------------------
-- o mit den gespeicherten Termen; free: diese Buchstaben bleiben Variablen
local function scope(o, free)
  local names = {}
  for k, v in pairs(B.names) do if E.is(v) then names[k] = v end end
  for _, x in ipairs(free or {}) do names[x] = nil end
  return setmetatable({ names = names }, { __index = o })
end
local function term(s, o) return check(E.parse(s, o)) end
local function variable(s)
  s = trim(s):gsub("^\\", "")
  if not s:find("^%a[%w_]*$") then fail("'" .. s .. "' ist kein Name einer Variablen") end
  return s
end
local function variables(s) local V = {} for i, v in ipairs(S.splittop(s, ",")) do V[i] = variable(v) end return V end
local function whole(s, what)
  local n = E.parse(s, scope({}))
  n = n and n:rational()
  if not n or n.d ~= 1 then fail((what or "Hier") .. " muss eine ganze Zahl stehen, nicht '" .. trim(s) .. "'") end
  return n.n
end
-- "1,2;3,4" oder Rechnung mit Namen wie "2A*B^T"
local function entry(o)
  return function(s)
    local t, err = E.parse(s, o)
    if not t then return nil, err end
    return t:rational() or t
  end
end
local function literal(s, o)
  s = S.stripbraces(R.prepare(s))
  local inner = s:match("^%s*%((.*)%)%s*$")
  if inner and ("(" .. inner .. ")"):match("^%b()$") then s = inner end
  if not s:find("[a-hj-zA-Z]") or s:find("sqrt") then       -- Zahlen mit Wurzeln und i: genaue Eigenwerte
    if o.complex or not s:find("i") then
      local ok, A, k = pcall(X.parse, s, true)
      if ok and A then return A, k end
    end
  end
  local A, k = X.parse(s, entry(o))
  if not A then fail("Matrix '" .. s .. "': " .. tostring(k)) end
  return A, k
end
local function value(s, o)                      -- Matrix oder Zahl
  s = trim(s)
  if B.names[s] then return B.names[s] end
  if s:find("[;,]") then return literal(s, o) end
  for k, v in pairs(B.names) do
    if ismatrix(v) and s:find(k, 1, true) then
      return check(L.evaluate(R.prepare(s), B.names))
    end
  end
  return term(s, o)
end
local function matrix(s, o)
  local A, k = value(s, o)
  if not ismatrix(A) then A = { { A:rational() or A } } end
  return A, k
end
local function square(A) if #A ~= #A[1] then fail("die Matrix ist nicht quadratisch") end return A end
local function vector(s, o)
  local A = matrix(s, o)
  if #A == 1 then return A[1] end
  if #A[1] == 1 then return X.transpose(A)[1] end
  fail("'" .. trim(s) .. "' ist kein Vektor")
end
local function vectors(s, o)
  local V = {}
  local A = matrix(s, o)
  for i, r in ipairs(A) do V[i] = r end
  return V
end
local function numbers(s)
  local r = {}
  for i, v in ipairs(S.splittop(s, ",")) do r[i] = whole(v) if r[i] <= 0 then fail("hier stehen natürliche Zahlen größer als 0") end end
  return r
end

------------------------------------------------------------------------
-- Ergebnisse setzen
------------------------------------------------------------------------
local function number(x, o)                     -- gerundete Lua-Zahl
  return (G.tex(G.new(x), { digits = o.digits or 4, lang = o.lang }))
end
local function valuetex(v, o)
  if ismatrix(v) then return L.tex(v, o) end
  return E.is(v) and C.shorttex(v, o) or L.number(v, o)
end
local function inputtex(s, o)
  local w, r = C.inputtex(s, o)
  return check(w, r), r
end
local function wrapped(s, o)
  local w, r = inputtex(s, o)
  return (r or 3) < 2 and "\\left(" .. w .. "\\right)" or w
end
-- Text der Eingabe fuer Matrixbefehle: gespeicherte Namen bleiben stehen
local function matrixinput(s, o)
  s = trim(s)
  if s:find("[;,]") then return L.tex(literal(s, o), o) end
  return (R.prepare(s):gsub("%^%s*%(%s*(%-?%w+)%s*%)", "^{%1}"):gsub("%^%s*(%-?%w+)", "^{%1}"):gsub("{T}", "{\\mathsf{T}}"):gsub("{H}", "{\\mathsf{H}}")
    :gsub("%s*%*%s*", "\\cdot "):gsub("%f[%a](%a)_(%w+)", "%1_{%2}"))
end
local function bracketed(s, o)
  local w = matrixinput(s, o)
  return trim(s):find("[;,]") and w or "\\left(" .. w .. "\\right)"
end
local function equal(left, right, o, sign) return o.equation and left .. (sign or "=") .. right or right end
local function vectorset(V, o)
  if #V == 0 then return "\\left\\{\\vec{0}\\right\\}" end
  local T = {}
  for i, v in ipairs(V) do T[i] = L.vectortex(v, o) end
  return "\\left\\langle " .. table.concat(T, ",\\,") .. "\\right\\rangle "
end

------------------------------------------------------------------------
-- Terme und Zahlen
------------------------------------------------------------------------
local function formed(show, relation)
  return function(a, o)
    local p = scope(o)
    local t, cond = term(a[1], p)
    local r = equal(inputtex(a[1], o), show(t, p), o)
    if o.conditions and #cond > 0 then r = r .. "\\quad\\left(" .. E.conditiontex(cond, p) .. "\\right)" end
    return r, t
  end
end
def.Simplify = formed(C.shorttex)
def.Expand = formed(function(t, o) return (E.tex(t, o)) end)
def.Factor = formed(function(t, o) return (E.factortex(t, o)) end)
def.Apart = function(a, o)
  local x = variable(a[2])
  local p = scope(o, { x })
  local t = term(a[1], p)
  return equal(inputtex(a[1], o), check(E.aparttex(t, x, p)), o), t
end
local function bindings(s, o)
  local env = {}
  for _, b in ipairs(S.splittop(s, ",")) do
    if trim(b) ~= "" then
      local n, v = b:match("^([^=]+)=(.+)$")
      if not n then fail("'" .. trim(b) .. "' hat nicht die Form x=3") end
      env[variable(n)] = term(v, scope(o))
    end
  end
  return env
end
def.Subst = function(a, o)
  local env = bindings(a[2], o)
  local free = {}
  for k in pairs(env) do free[#free + 1] = k end
  local t = term(a[1], scope(o, free))
  local ok, r = pcall(E.subst, t, env)
  if not ok then if type(r) == "table" then fail(r[1]) end error(r, 0) end
  return C.shorttex(r, o), r
end
local function numeric(s, o)
  local t = term(s, scope(o or {}))
  local V = E.symbols(t)
  if #V > 0 then fail("der Wert hängt von " .. table.concat(V, ", ") .. " ab") end
  local x = E.value(t)
  if x ~= x or math.abs(x) == math.huge then fail("der Term ist hier nicht definiert") end
  return x, t
end
def.Value = function(a, o)
  local x, t = numeric(a[1], o)
  local r = number(x, o)
  local q = t:rational()
  local exact = q and math.abs(x * 10 ^ (o.digits or 4) - math.floor(x * 10 ^ (o.digits or 4) + 0.5)) < 1e-9 * math.max(1, math.abs(x))
  return equal(inputtex(a[1], o), r, o, exact and "=" or "\\approx "), t
end
function B.raw(s)
  local ok, x = pcall(numeric, s)
  if not ok then return nil, type(x) == "table" and x[1] or x end
  if x == math.floor(x) and math.abs(x) < 1e15 then return ("%d"):format(x) end
  return (("%.10f"):format(x):gsub("0+$", ""))
end
def.PrimeFactors = function(a, o)
  local n = whole(a[1])
  if n < 2 then fail("Primfaktoren gibt es ab 2") end
  return equal(tostring(n), divisors().power(divisors().factors(n)), o)
end
local function list(T, o) return "\\left\\{" .. table.concat(T, o.lang == "en" and ",\\," or ";\\,") .. "\\right\\}" end
def.Divisors = function(a, o)
  local n = whole(a[1])
  if n < 1 then fail("Teiler gibt es hier nur von natürlichen Zahlen größer als 0") end
  return equal("T_{" .. n .. "}", list(divisors().divisors(n), o), o)
end
local function common(f, de, en)
  return function(a, o)
    local n = numbers(a[1])
    local r = check(divisors()[f](n), "das Ergebnis ist zu groß")
    r = math.tointeger(r) or r
    return equal("\\operatorname{" .. (o.lang == "en" and en or de) .. "}(" .. table.concat(n, o.lang == "en" and ",\\," or ";\\,") .. ")", tostring(r), o), Q.new(r)
  end
end
def.Gcd = common("gcd", "ggT", "gcd")
def.Lcm = common("lcm", "kgV", "lcm")
def.Mod = function(a, o)
  local m = whole(a[2], "Als Modul")
  if m < 1 then fail("der Modul muss positiv sein") end
  local M = modular()
  local tree, err = R.read(a[1], E.readoptions(scope(o)))
  if not tree then fail(err) end
  local function go(t)
    if t.op == "num" then
      local q = Q.parse(t.s)
      return M.new(math.tointeger(q.n % m), m) / M.new(q.d, m)
    end
    if t.op == "name" then
      local q = B.names[t.name] and E.is(B.names[t.name]) and B.names[t.name]:rational()
      if not q then fail("modulo wird nur mit Zahlen gerechnet, nicht mit " .. t.name) end
      return M.new(math.tointeger(q.n % m), m) / M.new(q.d, m)
    end
    if t.op == "neg" then return -go(t.a) end
    if t.op == "pow" then
      local e = E.build(t.b, scope(o)):rational()
      if not e or e.d ~= 1 then fail("die Hochzahl muss eine ganze Zahl sein") end
      return go(t.a) ^ e.n
    end
    local x, y
    if t.op == "add" or t.op == "sub" or t.op == "mul" or t.op == "div" then x, y = go(t.a), go(t.b) end
    if t.op == "add" then return x + y elseif t.op == "sub" then return x - y elseif t.op == "mul" then return x * y elseif t.op == "div" then return x / y end
    fail("modulo gehen nur + - * / und Potenzen")
  end
  local ok, r = pcall(go, tree)
  if not ok then fail(type(r) == "table" and r[1] or "kein Kehrwert modulo " .. m) end
  local signs = { add = "+", sub = "-", mul = "\\cdot " }
  local function show(t, least)                  -- wie getippt: 7^100 nicht ausrechnen
    local s, k
    if t.op == "num" or t.op == "name" then return t.s or t.name
    elseif t.op == "neg" then s, k = "-" .. show(t.a, 2), 1
    elseif t.op == "pow" then s, k = show(t.a, 4) .. "^{" .. show(t.b, 0) .. "}", 3
    elseif t.op == "div" then s, k = "\\frac{" .. show(t.a, 0) .. "}{" .. show(t.b, 0) .. "}", 3
    else k = t.op == "mul" and 2 or 1 s = show(t.a, k) .. signs[t.op] .. show(t.b, t.op == "sub" and 2 or k) end
    return k < least and "\\left(" .. s .. "\\right)" or s
  end
  return equal(o.equation and show(tree, 0) or "", tostring(r.v) .. (o.equation and "\\pmod{" .. m .. "}" or ""), o, "\\equiv "), Q.new(r.v)
end
def.Binomial = function(a, o)
  local n, k = whole(a[1]), whole(a[2])
  if n < 0 or k < 0 then fail("n und k müssen natürliche Zahlen sein") end
  local r = combinatorics().binomial(n, k)
  return equal("\\binom{" .. n .. "}{" .. k .. "}", tostring(r), o), E.new(Q.parse(tostring(r)))
end
local rng
def.Random = function(a, o)
  local lo, hi = whole(a[1]), whole(a[2])
  if hi < lo then lo, hi = hi, lo end
  if o.seed then
    if B.seed ~= o.seed then rng, B.seed = require("hhgym-cas-num").rng(o.seed), o.seed end
  elseif not rng then rng = require("hhgym-cas-num").rng(os.time()) end
  local n = math.tointeger(rng.int(lo, hi))
  return tostring(n), Q.new(n)
end

------------------------------------------------------------------------
-- Gleichungen
------------------------------------------------------------------------
-- Rechenweg und Ergebnis untereinander; das Ergebnis nicht zweimal
-- Rechenweg T (Zeilen aus hhgym-cas-steps) und Ergebnis r; done: Text vor dem Ergebnis
local function worked(T, r, o, done) return { rows = St.finish(T, r, o, done) } end
local function logic(p) return setmetatable({ logic = true, form = "" }, { __index = p }) end
def.Solve = function(a, o)                       -- auch Ungleichungen
  local x = variable(a[2])
  local p = scope(o, { x })
  local _, rels = inequality().relations(a[1])
  local compare = false
  for _, r in ipairs(rels) do compare = compare or r ~= "==" end
  local steps, method = o.steps or o.method ~= nil, o.method
  if compare then
    local L = check(inequality().solve(a[1], x, p))
    local r = inequality().solutiontex(L, x, p)
    return o.steps and worked(check(solution().inequality(a[1], x, p, L)), inequality().solutiontex(L, x, o.form and p or logic(p)), p) or r
  end
  local A = require("hhgym-cas-absolute")
  if #rels == 1 and A.applies({ a[1] }, { x }, p) and A.hasparameters({ a[1] }, { x }, p) then      -- Betrag und Parameter
    local M = A.solve({ a[1] }, { x }, p)
    if M then
      if method then fail("mit Beträgen gibt es nur den Weg über Fälle: steps statt method") end
      local r = A.tex(M, { x }, p)
      return steps and worked(check(A.steps({ a[1] }, { x }, p)), A.tex(M, { x }, logic(p)), p, St.word(p, "Zusammen:", "Together:")) or r
    end
  end
  local L = check(equation().solve(a[1], x, p))
  local r = equation().solutiontex(L, x, steps and logic(p) or p)
  for _, c in ipairs(L) do
    if c.kind == "open" and #rels == 1 then      -- ganze Bereiche als Loesung: |x| = x
      local U = inequality().solve(a[1], x, p)
      if U then r = inequality().solutiontex(U, x, steps and logic(p) or p) end
      break
    end
  end
  if steps then return worked(check(solution().equation(a[1], x, p, method)), r, p) end
  return r
end
def.System = function(a, o)
  local V = variables(a[2])
  local p = scope(o, V)
  if not a[1]:find("=", 1, true) then           -- erweiterte Matrix
    local A, k = matrix(a[1], p)
    if #A[1] ~= #V + 1 or k and k ~= #V then fail("zu " .. #V .. " Unbekannten gehört eine Matrix mit " .. #V + 1 .. " Spalten") end
    local plain = true
    for _, r in ipairs(A) do for _, v in ipairs(r) do plain = plain and not (E.is(v) and #E.symbols(v) > 0) end end
    if o.method and o.method ~= "gauss" then fail("eine Matrix wird mit method=gauss gelöst") end
    if o.method and not plain then fail("mit Parametern gibt es keinen Rechenweg") end
    local T = plain and (o.steps or o.method) and L.gausstex(A, setmetatable({ columns = #V, reduced = true }, { __index = p }))
    local B_ = {}
    for i, r in ipairs(A) do B_[i] = {} for j, v in ipairs(r) do B_[i][j] = E.new(v) end end
    local r = equation().systemtex(equation().cases(B_, #V), V, p)
    if T then T[#T + 1] = r return T end
    return r
  end
  local T = {}
  for _, e in ipairs(S.splittop(a[1], a[1]:find(";", 1, true) and ";" or ",")) do if trim(e) ~= "" then T[#T + 1] = e end end
  local A = require("hhgym-cas-absolute")
  if A.applies(T, V, p) then                    -- Betraege: Fallunterscheidung
    if o.method then fail("mit Beträgen gibt es nur den Weg über Fälle: steps statt method") end
    local r = A.tex(check(A.solve(T, V, p)), V, p)
    return o.steps and worked(check(A.steps(T, V, p)), A.tex(A.solve(T, V, p), V, logic(p)), p, St.word(p, "Zusammen:", "Together:")) or r
  end
  local r = equation().systemtex(check(equation().system(T, V, p)), V, p)
  if o.steps or o.method then
    local W, err = solution().system(T, V, p, o.method)
    if W and type(W[1]) == "string" then W[#W + 1] = r return W      -- Matrizen
    elseif W then return worked(W, equation().systemtex(equation().system(T, V, p), V, logic(p)), p, St.word(p, "Lösung des Systems:", "Solution of the system:")) elseif o.method then fail(err) end
  end
  return r
end

------------------------------------------------------------------------
-- Matrizen und Vektoren
------------------------------------------------------------------------
def.Matrix = function(a, o)
  local v, k = value(a[1], scope(o))
  return equal(matrixinput(a[1], scope(o)), ismatrix(v) and L.tex(v, setmetatable({ bar = k }, { __index = o })) or valuetex(v, o), o), v
end
local function single(name, f)                  -- Zahl zu einer Matrix
  return function(a, o)
    local p = scope(o)
    local v = f(matrix(a[1], p), o)
    return equal("\\operatorname{" .. (type(name) == "table" and (o.lang == "en" and name[2] or name[1]) or name) .. "}" .. bracketed(a[1], p), valuetex(v, o), o), v
  end
end
def.Trace = single({ "Spur", "tr" }, function(A) return X.trace(square(A)) end)
def.Rank = single({ "Rang", "rank" }, function(A) return Q.new(X.rank(A)) end)
def.Det = function(a, o)
  local p = scope(o)
  local A = square(matrix(a[1], p))
  local v = X.det(X.exact(A))
  local left = a[1]:find("[;,]") and L.tex(A, setmetatable({ kind = "det" }, { __index = o })) or "\\det\\left(" .. matrixinput(a[1], p) .. "\\right)"
  return equal(left, valuetex(v, o), o), v
end
local function derived(mark, f)                 -- Matrix zu einer Matrix
  return function(a, o)
    local p = scope(o)
    local v = check(f(matrix(a[1], p)), "die Matrix hat keine Inverse")
    local w = matrixinput(a[1], p)
    if not trim(a[1]):find("^%a$") and not a[1]:find("[;,]") then w = "\\left(" .. w .. "\\right)" end
    return equal(w .. mark, L.tex(v, o), o), v
  end
end
def.Inverse = derived("^{-1}", function(A) return X.inverse(X.exact(square(A))) end)
def.Transpose = derived("^{\\mathsf{T}}", X.transpose)
def.Kernel = function(a, o)
  local p = scope(o)
  return equal("\\operatorname{" .. (o.lang == "en" and "ker" or "Kern") .. "}" .. bracketed(a[1], p), vectorset(L.kernel(matrix(a[1], p)), o), o)
end
def.Image = function(a, o)
  local p = scope(o)
  return equal("\\operatorname{" .. (o.lang == "en" and "im" or "Bild") .. "}" .. bracketed(a[1], p), vectorset(L.image(matrix(a[1], p)), o), o)
end
def.CharPoly = function(a, o)
  local x = "\\lambda "
  local P = L.charpoly(square(matrix(a[1], scope(o))))
  local t = E.new(0)
  for k, c in ipairs(P) do t = t + E.new(c) * E.var("lambda") ^ (k - 1) end
  return equal("\\chi(" .. trim(x) .. ")", (E.tex(t, setmetatable({ main = "lambda" }, { __index = o }))), o), t
end
def.Eigen = function(a, o)
  local T, dropped = L.eigen(square(matrix(a[1], scope(o))), { complex = o.complex })
  check(T, dropped)
  local out = {}
  for i, e in ipairs(T) do
    local V = {}
    for j, v in ipairs(e.vectors) do V[j] = L.vectortex(v, o) end
    out[i] = "\\lambda_{" .. i .. "}" .. (e.exact and "=" or "\\approx ") .. L.number(e.value, o) .. (e.m > 1 and "\\;(" .. e.m .. "\\times)" or "")
      .. ":\\;\\; " .. table.concat(V, ",\\,")
  end
  if dropped and dropped > 0 then out[#out + 1] = say(o, "dazu ", "and ") .. dropped .. say(o, " nicht reelle Eigenwerte", " non-real eigenvalues") end
  if #T == 0 then return say(o, "keine reellen Eigenwerte", "no real eigenvalues") end
  return "\\begin{array}{@{}l@{}}" .. table.concat(out, "\\\\[4pt]") .. "\\end{array}"
end
def.Diagonalize = function(a, o)
  local p = scope(o)
  local P, D = L.diagonalize(square(matrix(a[1], p)), { complex = o.complex })
  if not P then
    return D == "complex" and say(o, "nur mit komplexen Zahlen diagonalisierbar", "diagonalizable only over the complex numbers") or say(o, "nicht diagonalisierbar", "not diagonalizable")
  end
  local w = L.tex(P, o)
  return equal(matrixinput(a[1], p), w .. "\\cdot " .. L.tex(D, o) .. "\\cdot " .. w .. "^{-1}", o)
end
def.Gauss = function(a, o)
  local A, k = matrix(a[1], scope(o))
  local p = setmetatable({ columns = o.columns or k, reduced = o.reduced }, { __index = o })
  local T = L.gausstex(A, p)
  local M = X.eliminate(X.exact(A), p).last
  if o.steps then return T, M end
  return (T[#T]:gsub("^\\xrightarrow%b{}", "")), M
end
def.Vector = function(a, o)
  local v = matrix(a[1], scope(o))
  if #v == 1 then v = X.transpose(v) end
  local w = matrixinput(a[1], scope(o))
  if not a[1]:find("[;,]") then w = w:gsub("%f[%a\\]%l%f[%A]", function(x) return B.names[x] and ismatrix(B.names[x]) and "\\vec{" .. x .. "}" or nil end) end
  return equal(w, L.tex(v, o), o), v
end
-- Vektoren in einer Rechnung: gespeicherte einbuchstabige Namen mit Pfeil, sonst ausgeschrieben
local function vecname(s, o)
  s = trim(s)
  if s:find("^%a$") then return "\\vec{" .. s .. "}" end
  return L.vectortex(vector(s, o), o)
end
local function pair(sign, f, tex)
  return function(a, o)
    local p = scope(o)
    local u, v = vector(a[1], p), vector(a[2], p)
    if #u ~= #v then fail("die Vektoren haben verschiedene Längen") end
    local r = f(u, v)
    return equal(vecname(a[1], p) .. sign .. vecname(a[2], p), tex(r, o), o), type(r[1]) == "table" and { r } or r
  end
end
def.Dot = pair("\\cdot ", L.dot, valuetex)
def.Cross = pair("\\times ", function(u, v) if #u ~= 3 then fail("das Vektorprodukt braucht drei Koordinaten") end return L.cross(u, v) end, L.vectortex)
def.Project = function(a, o)
  local p = scope(o)
  local r = check(L.project(vector(a[1], p), vector(a[2], p)), "der Nullvektor hat keine Richtung")
  return L.vectortex(r, o), { r }
end
def.Norm = function(a, o)
  local p = scope(o)
  local r = L.norm(vector(a[1], p))
  return equal("\\left|" .. vecname(a[1], p) .. "\\right|", valuetex(r, o), o, L.exact(r) and "=" or "\\approx "), r
end
def.Angle = function(a, o)
  local p = scope(o)
  local x = check(L.angle(vector(a[1], p), vector(a[2], p)), "der Nullvektor hat keine Richtung")
  local deg = o.angle ~= "rad"
  if deg then x = math.deg(x) end
  local good = deg and math.abs(x - math.floor(x + 0.5)) < 1e-10
  if good then x = math.floor(x + 0.5) end
  return equal("\\sphericalangle\\left(" .. vecname(a[1], p) .. ",\\," .. vecname(a[2], p) .. "\\right)", number(x, o) .. (deg and "^{\\circ}" or ""), o, good and "=" or "\\approx ")
end
def.GramSchmidt = function(a, o)
  local V = L.gramschmidt(vectors(a[1], scope(o)), o.normalize)
  local T = {}
  for i, v in ipairs(V) do T[i] = L.vectortex(v, o) end
  return table.concat(T, ",\\;"), V
end

------------------------------------------------------------------------
-- Analysis
------------------------------------------------------------------------
def.Diff = function(a, o)
  local x = variable(a[2])
  local p = scope(o, { x })
  if o.steps and (o.order or 1) == 1 then
    local T = check(C.diffsteps(a[1], x, p))
    local out = {}
    for i, s in ipairs(T) do out[i] = s.tex end
    return out, C.diff(term(a[1], p), x)
  end
  local n = o.order or 1
  local d = check(C.diff(term(a[1], p), x, n))
  local e = n > 1 and "^{" .. n .. "}" or ""
  return equal("\\frac{\\mathrm{d}" .. e .. "}{\\mathrm{d}" .. E.tex(E.var(x), o) .. e .. "}" .. wrapped(a[1], p), C.shorttex(d, p), o), d
end
def.Gradient = function(a, o)
  local V = variables(a[2])
  local p = scope(o, V)
  local g = C.gradient(term(a[1], p), V)
  return L.vectortex(g, o), { g }
end
def.Hessian = function(a, o)
  local V = variables(a[2])
  local H = C.hessian(term(a[1], scope(o, V)), V)
  return L.tex(H, o), H
end
local function place(s, o)                      -- "0", "0+", "0^-", "inf", "-\\infty"
  s = trim(s)
  local a, side = s:match("^(.-)%s*%^?%s*{?%s*([+-])%s*}?$")
  if side and a ~= "" then s = a else side = nil end
  if s:gsub("[%s+-]", ""):find("^\\?infty$") or s:gsub("[%s+-]", "") == "inf" then return (s:find("-", 1, true) and "-" or "") .. "inf" end
  return term(s, o), side
end
-- Folge oder Funktion? n -> unendlich ist eine Folge, wenn die Variable i, j, k, l, m oder n heisst
local function approach(a, o)
  local x = variable(a[2])
  local p = scope(o, { x })
  local at, side = place(a[3], p)
  local seq = o.sequence
  if seq == nil then seq = at == "inf" and x:find("^[i-n]$") ~= nil end
  if seq and at ~= "inf" then fail("eine Folge hat nur für " .. x .. " gegen unendlich einen Grenzwert") end
  return x, p, at, side, seq
end
def.Limit = function(a, o)
  local x, p, at, side, seq = approach(a, o)
  local t, r
  if seq then
    local w
    w, r = cluster().tex("lim", a[1], x, nil, nil, p)
    t = check(w, r)
    r = cluster().limit(r)
  else t, r = check(C.limittex(a[1], x, at, side, p)), C.limit(term(a[1], p), x, at, side, p) end
  if not o.equation then
    if r.kind == "finite" then t = r.t and C.shorttex(r.t, o) or number(r.x, o)
    elseif r.kind == "inf" or r.kind == "-inf" then t = C.pointtex(r.kind)
    else t = t:match("\\;(\\text%b{})$") or t end
  end
  return t, r.t
end
local function superior(kind)
  return function(a, o)
    local x, p, at, side, seq = approach(a, o)
    local t, r = cluster().tex(kind, a[1], x, not seq and at or nil, side, p)
    check(t, r)
    local e = r.kind == "set" and r[kind]
    if not o.equation then t = e and cluster().endtex(e, o) or t:match("\\;(\\text%b{})$") end
    return t, type(e) == "table" and e.t or nil
  end
end
def.LimSup, def.LimInf = superior("sup"), superior("inf")
def.Cluster = function(a, o)
  local x, p, at, side, seq = approach(a, o)
  check(cluster().inputtex(a[1], p))
  return (cluster().settex(seq and cluster().sequence(a[1], x, p) or cluster().func(term(a[1], p), x, at, side, p), p))
end
def.Series = function(a, o)
  local x = variable(a[2])
  local p = setmetatable({ main = x }, { __index = scope(o, { x }) })
  local at = place(a[3], p)
  local T = check(C.series(term(a[1], p), x, at, whole(a[4])))
  return equal(inputtex(a[1], p), C.seriestex(T, x, at, p), o)
end
def.Integral = function(a, o)
  local x = variable(a[2])
  local p = scope(o, { x })
  local I = integral()
  if o.from or o.to then
    if not (o.from and o.to) then fail("ein bestimmtes Integral braucht from und to") end
    local u, v = place(o.from, p), place(o.to, p)
    if o.steps then return check(I.definitesteps(a[1], x, u, v, p)) end
    local r = I.definite(term(a[1], p), x, u, v, p)
    local t = check(I.definitetex(a[1], x, u, v, p))
    if not o.equation then t = r.kind == "finite" and C.shorttex(r.t, p) or r.kind == "approx" and number(r.x, o) or t:match("\\;(\\text%b{})$") or t end
    return t, r.t
  end
  if o.steps then return check(I.steps(a[1], x, p)) end
  local F, err = I.antiderivative(a[1], x, p)
  if not F then return check(I.antiderivativetex(a[1], x, p)) end
  if o.equation then return check(I.antiderivativetex(a[1], x, p)), F end
  return C.shorttex(F, p), F
end
-- Naeherung mit Rechenweg: h, Formel mit den Stuetzstellen, Werte, Ergebnis
def.Quadrature = function(a, o)
  local I = require("hhgym-cas-quadrature")
  local x = variable(a[2])
  local p = scope(o, { x })
  local t = term(a[1], p)
  for _, v in ipairs(E.symbols(t)) do if v ~= x then fail("genähert wird nur ohne Parameter, hier kommt " .. v .. " vor") end end
  local u, v, n = numeric(a[3], o), numeric(a[4], o), whole(a[5])
  local rule = ({ simpson38 = "simpson 3/8" })[o.rule or "trapezoid"] or o.rule or "trapezoid"
  if n < 1 or n > 1000 then fail("die Zahl der Streifen liegt zwischen 1 und 1000") end
  local weights = I.cotes[rule] or ({ left = { 1, 0, den = 1 }, right = { 0, 1, den = 1 }, midpoint = { 0, 1, 0, den = 1 } })[rule]
  if not weights then fail("unbekannte Regel " .. rule) end
  local h, m, W = (v - u) / n, #weights - 1, {}
  for i = 0, n - 1 do for j = 0, m do W[i * m + j] = (W[i * m + j] or 0) + weights[j + 1] end end
  local sum, nodes, values = 0, {}, {}
  for k = 0, n * m do
    if W[k] ~= 0 then
      local z = u + k * h / m
      local y = E.value(t, { [x] = z })
      if y ~= y or math.abs(y) == math.huge then fail("der Term ist an der Stelle " .. S.fmt(z) .. " nicht definiert") end
      sum = sum + W[k] * y
      local c = W[k] == 1 and "" or W[k]
      nodes[#nodes + 1] = c .. "f(" .. number(z, o) .. ")"
      values[#values + 1] = (c == "" and "" or c .. "\\cdot ") .. (y < 0 and "(" .. number(y, o) .. ")" or number(y, o))
    end
  end
  sum = sum * h / weights.den
  local r = number(sum, o)
  local int = "\\int_{" .. number(u, o) .. "}^{" .. number(v, o) .. "}" .. wrapped(a[1], p) .. "\\,\\mathrm{d}" .. E.tex(E.var(x), o)
  if o.steps then
    local function short(T) return #T <= 7 and table.concat(T, "+") or table.concat(T, "+", 1, 4) .. "+\\dots+" .. T[#T] end
    local f = weights.den == 1 and "h" or "\\frac{h}{" .. weights.den .. "}"
    local hs = number(h, o)
    return { "h=\\frac{" .. number(v, o) .. "-" .. (u < 0 and "(" .. number(u, o) .. ")" or number(u, o)) .. "}{" .. n .. "}"
      .. (math.abs(h - S.fmt(h, o.digits or 4)) < 1e-12 and "=" or "\\approx ") .. hs,
      int .. "\\approx " .. f .. "\\cdot\\left(" .. short(nodes) .. "\\right)",
      "\\hphantom{" .. int .. "}\\approx " .. (weights.den == 1 and hs or "\\frac{" .. hs .. "}{" .. weights.den .. "}") .. "\\cdot\\left(" .. short(values) .. "\\right)",
      "\\hphantom{" .. int .. "}\\approx " .. r }
  end
  return equal(int, r, o, "\\approx ")
end

-- Verteilungen, Statistik, Markow-Ketten, Logik, Kettenbrueche
require("hhgym-cas-latex-data")(def, { fail = fail, check = check, scope = scope, whole = whole, matrix = matrix, vector = vector,
  number = number, equal = equal, numeric = numeric, inputtex = function(s, o) return (inputtex(s, scope(o))) end })

------------------------------------------------------------------------
-- Aufruf
------------------------------------------------------------------------
local reserved = { e = true, pi = true, T = true, H = true, inf = true }
local function store(name, v)
  name = trim(name)
  if not name:find("^%a[%w_]*$") or reserved[name] or R.functions[name] then fail("'" .. name .. "' ist als Name nicht möglich") end
  if v == nil then fail("dieses Ergebnis lässt sich nicht speichern") end
  if ismatrix(v) then B.names[name] = v
  else B.names[name] = E.is(v) and v or E.new(v) end
end
local function guarded(f)
  local r = table.pack(pcall(f))
  if r[1] then return table.unpack(r, 2, r.n) end
  local e = type(r[2]) == "table" and r[2][1] or tostring(r[2])
  return nil, (tostring(e):gsub("^[^%s:]*hhgym%-cas[^:]*:%d*:?%s*", ""))
end
function B.let(name, s, o)
  return guarded(function()
    if trim(s) == "" then B.names[trim(name)] = nil return true end
    store(name, (value(s, scope(o or {}, { trim(name) }))))
    return true
  end)
end
function B.run(name, a, o)
  o = o or {}
  return guarded(function()
    local r, v = def[name](a, o)
    if o.store then store(o.store, v) end
    if type(r) == "table" then             -- zweites Ergebnis true: abgesetzte Formel, gehoert nicht in $..$
      if not r.rows then
        if #r == 1 then return r[1] end
        local c = St.chain(r)                -- Rechnung ohne Umformungen: bleibt im Text
        if c then return St.tex(c, o.layout ~= "display"), o.layout == "display" end
      end
      if r.rows then
        if #r.rows == 1 then return r.rows[1].s end
        return St.tex(r.rows, o.inner), not o.inner
      end
      for i, s in ipairs(r) do r[i] = "&" .. s:gsub("^%-", "{-}") end   -- Vorzeichen, kein Rechenzeichen
      r = "\\begin{aligned}" .. table.concat(r, "\\\\") .. "\\end{aligned}"
    end
    return r
  end)
end

------------------------------------------------------------------------
-- TeX
------------------------------------------------------------------------
local switches = { equation = true, steps = true, conditions = true, inner = true, complex = true, reduced = true, normalize = true, sequence = true, sample = true }
local counts = { digits = true, order = true, columns = true, seed = true }
-- Optionen als "name=wert" je Zeile
function B.options(s)
  local o = {}
  for k, v in s:gmatch("([%w]+)=([^\n]*)") do
    v = trim(v)
    if v ~= "" then
      if switches[k] then o[k] = v == "true"
      elseif counts[k] then o[k] = math.tointeger(tonumber(v))
      elseif k == "positive" then o[k] = {} for x in v:gmatch("[%a][%w_]*") do table.insert(o[k], x) end
      else o[k] = v end
    end
  end
  return o
end
local function warn(cmd, err) texio.write_nl("term and log", "Package hhgym-cas Warning: \\cas" .. cmd .. ": " .. err .. " (Zeile " .. tostring(tex.inputlineno) .. ")") texio.write_nl("") end
function B.tex(name, o, ...)
  local s, err = B.run(name, { ... }, B.options(o))
  if not s then warn(name, err) s = "\\casError " end
  token.set_macro("l__hhgymcas_result_tl", (s:gsub("[\r\n]", " ")))
  token.set_macro("l__hhgymcas_shape_tl", s and err == true and "display" or "inline")
end
function B.texlet(name, s, o) local ok, err = B.let(name, s, B.options(o)) if not ok then warn("Let", err) end end
function B.texraw(s)
  local r, err = B.raw(s)
  if not r then warn("RawValue", err) end
  tex.sprint(-2, r or "0")
end
return B
