-- hhgym-cas-linalg.lua -- lineare Algebra: Gleichungssysteme, Kern, Bild, Eigenwerte, Vektoren, Terme mit Matrizen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Eintraege wie in hhgym-cas-matrix, auch Terme aus hhgym-cas-expression (Fallunterscheidung nach Parametern: S.cases in
-- hhgym-cas-equation); ganze Lua-Zahlen werden zu Bruechen. Solange alle Eintraege genau sind,
-- ist es auch das Ergebnis; L.exact(v) prueft Zahl, Vektor oder Matrix. tol: Betraege bis tol gelten als 0.
--   local L = require('hhgym-cas-linalg')
-- Gleichungssysteme und Unterraeume
--   L.system(A, k, tol)        erweiterte Matrix, Spalten 1..k gehoeren zu den Unbekannten (Vorgabe: alle bis auf die letzte)
--        -> { kind = "none"|"unique"|"infinite", x = eine Loesung, basis = { Richtungsvektoren }, free = { freie Spalten },
--             pivots, rank, reduced = Zeilenstufenform }
--   L.kernel(A, tol), L.image(A, tol), L.rowspace(A, tol)     Basis als Liste von Vektoren ({} beim Nullraum)
--   L.leastsquares(A, b)       kleinste Quadrate; nil, wenn die Spalten abhaengig sind
-- Eigenwerte
--   L.charpoly(A)              Koeffizienten von det(xE - A) fuer hhgym-cas-polynomial, beginnend mit dem Absolutglied
--   L.eigen(A, {complex=})     { { value=, m=algebraische Vielfachheit, vectors={..}, exact= }, .. }, reelle Werte steigend;
--                              zweites Ergebnis: Anzahl weggelassener nicht reeller Werte (mit complex: 0)
--   L.diagonalize(A, {complex=}) -> P, D mit A = P D P^-1, sonst nil und "complex" oder "defective"
-- Vektoren (Listen beliebiger Laenge); complex: das Skalarprodukt konjugiert den zweiten Vektor
--   L.add, L.sub(a, b), L.scale(f, a), L.dot(a, b), L.cross(a, b), L.triple(a, b, c), L.norm(a) (genau, wenn moeglich)
--   L.angle(a, b)              Bogenmass als Lua-Zahl;  L.cosangle(a, b) (genau, wenn moeglich); nil beim Nullvektor
--   L.project(a, b)            Projektion von a auf b;  L.primitive(a): kleinstes ganzzahliges Vielfaches, erster Eintrag > 0
--   L.independent(V, tol)      linear unabhaengig?;  L.gramschmidt(V, normiert): Orthogonal-/Orthonormalbasis der Huelle
-- Terme
--   L.evaluate("2A*B^T - C^-1", { A=, B=, C= })   Matrix oder Zahl; auch det, tr, rank, inv, Zahlen wie 1/2;  nil, Fehlertext
-- Formeln
--   L.number(v, o), L.tex(A, o), L.vectortex(a, o)            o wie G.tex, dazu bar = k: Strich nach Spalte k, kind = "det"
--   L.gausstex(A, o)           Rechenweg { Formel, .. } vom Anfang bis zum Ende; o auch: columns=, reduced=, pivot=
local L = {}
local X = require("hhgym-cas-matrix")
local Q = require("hhgym-cas-rational")
local G = require("hhgym-cas-gaussian")
local P = require("hhgym-cas-polynomial")
local I = require("hhgym-cas-integer")
local O = require("hhgym-cas-orthogonal")
local iszero, size = X.iszero, X.size
local function isterm(v) local m = getmetatable(v) return type(m) == "table" and m.expression ~= nil end
local function term() return require("hhgym-cas-expression") end

local function fail(s) error("hhgym-cas-linalg: " .. s, 0) end
local function lift(v) return math.type(v) == "integer" and Q.new(v) or v end
local function vector(a) local r = {} for i, v in ipairs(a) do r[i] = lift(v) end return r end
-- komplexe Zahl zurueck zum Bruch, wenn sie einer ist
local function simple(z)
  if not G.is(z) or not G.riszero(z.im) then return z end
  return G.rational(z.re) or z
end
local function exact(v)
  if type(v) == "number" then return math.type(v) == "integer" end
  if isterm(v) then return true end
  if G.is(v) then return G.precise(v) end
  if Q.is(v) then return Q.precise(v) end
  for _, w in ipairs(v) do if not exact(w) then return false end end
  return true
end
L.exact = exact

------------------------------------------------------------------------
-- Vektoren
------------------------------------------------------------------------
local function same(a, b) if #a ~= #b then fail("die Vektoren sind verschieden lang") end end
local function conj(v) return type(v) == "number" and v or v:conj() end
function L.add(a, b) same(a, b) local r = {} for i, v in ipairs(a) do r[i] = lift(v) + b[i] end return r end
function L.sub(a, b) same(a, b) local r = {} for i, v in ipairs(a) do r[i] = lift(v) - b[i] end return r end
function L.scale(f, a) local r = {} f = lift(f) for i, v in ipairs(a) do r[i] = f * v end return r end
function L.dot(a, b)
  same(a, b)
  local s = Q.new(0)
  for i, v in ipairs(a) do s = s + lift(v) * conj(lift(b[i])) end
  return simple(s)
end
function L.cross(a, b)
  if #a ~= 3 or #b ~= 3 then fail("das Vektorprodukt braucht Vektoren mit drei Eintraegen") end
  a, b = vector(a), vector(b)
  return { a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1] }
end
function L.triple(a, b, c)                 -- ohne Konjugation: gleich der Determinante
  local n, s = L.cross(a, b), Q.new(0)
  if #c ~= 3 then fail("das Spatprodukt braucht Vektoren mit drei Eintraegen") end
  for i = 1, 3 do s = s + n[i] * lift(c[i]) end
  return simple(s)
end
-- Wurzel einer reellen Zahl >= 0
local function root(v)
  if type(v) == "number" then return math.sqrt(v) end
  if isterm(v) then return term().apply("sqrt", v) end
  return simple(G.new(G.rsqrt(G.is(v) and v.re or G.real(v))))
end
function L.norm(a) return root(L.dot(a, a)) end
function L.cosangle(a, b)
  local n = L.dot(a, a) * L.dot(b, b)
  if iszero(n) then return nil end
  return simple(L.dot(a, b) / root(n))
end
function L.angle(a, b)
  local c = L.cosangle(a, b)
  if not c then return nil end
  a, b = X.floats { a }[1], X.floats { b }[1]
  local p, q, s, t = X.value(L.norm(a)), X.value(L.norm(b)), 0, 0
  for i = 1, #a do                         -- 2 atan(|a/p - b/q| / |a/p + b/q|): genau auch bei kleinen Winkeln
    s, t = s + (a[i] / p - b[i] / q) ^ 2, t + (a[i] / p + b[i] / q) ^ 2
  end
  return 2 * math.atan(math.sqrt(s), math.sqrt(t))
end
function L.project(a, b)
  local n = L.dot(b, b)
  if iszero(n) then return nil end
  return L.scale(L.dot(a, b) / n, b)
end
function L.primitive(a)
  a = vector(a)
  local m, g = I.new(1), I.new(0)
  for i, v in ipairs(a) do
    v = simple(v)
    if not (Q.is(v) and Q.precise(v)) then return a end
    a[i] = v
    local _, d = Q.parts(v)
    m = m // I.gcd(m, d) * d
  end
  local sign
  for i, v in ipairs(a) do
    a[i] = v * Q.new(m, 1)
    g = I.gcd(g, (Q.parts(a[i])))
    sign = sign or not iszero(v) and (Q.cmp(v, 0) < 0 and -1 or 1) or nil
  end
  if not sign then return a end
  return L.scale(Q.new(sign, g), a)
end
function L.independent(V, tol) return #V == 0 or #L.rowspace(V, tol) == #V end
function L.gramschmidt(V, normalized)
  local W, B = {}, {}
  for i, v in ipairs(V) do W[i] = vector(v) end
  for _, r in ipairs(O.gramschmidt(W, L.dot)) do
    if size(r.n) > (exact(r.n) and 0 or 1e-20 * size(L.dot(r.v, r.v))) then
      B[#B + 1] = normalized and L.scale(1 / root(r.n), r.u) or r.u
      for i, v in ipairs(B[#B]) do B[#B][i] = simple(v) end
    end
  end
  return B
end

------------------------------------------------------------------------
-- Gleichungssysteme und Unterraeume
------------------------------------------------------------------------
local function reduce(A, k, tol) return X.eliminate(X.exact(A), { reduced = true, columns = k, pivot = "partial", tol = tol, quiet = true }) end
-- Richtungsvektoren aus der reduzierten Zeilenstufenform
local function directions(S, k)
  local pivot, free, basis = {}, {}, {}
  for i, c in ipairs(S.pivots) do pivot[c] = i end
  for j = 1, k do if not pivot[j] then free[#free + 1] = j end end
  for n, f in ipairs(free) do
    local v = {}
    for j = 1, k do v[j] = pivot[j] and simple(-S.last[pivot[j]][f]) or Q.new(j == f and 1 or 0) end
    basis[n] = v
  end
  return basis, free, pivot
end
function L.system(A, k, tol)
  k = k or #A[1] - 1
  if k ~= #A[1] - 1 then fail("die erweiterte Matrix hat genau eine Spalte mehr als Unbekannte") end
  local S = reduce(A, k, tol)
  local R = { pivots = S.pivots, rank = S.rank, reduced = S.last }
  local basis, free, pivot = directions(S, k)
  R.free = free
  for i = S.rank + 1, #A do
    local v = S.last[i][k + 1]
    if tol and size(v) > tol or not tol and not iszero(v) then R.kind = "none" return R end
  end
  R.kind, R.basis, R.x = #free > 0 and "infinite" or "unique", basis, {}
  for j = 1, k do R.x[j] = pivot[j] and simple(S.last[pivot[j]][k + 1]) or Q.new(0) end
  return R
end
function L.kernel(A, tol) return (directions(reduce(A, nil, tol), #A[1])) end
function L.image(A, tol)
  local T, B = X.transpose(X.exact(A)), {}
  for i, c in ipairs(reduce(A, nil, tol).pivots) do B[i] = T[c] end
  return B
end
function L.rowspace(A, tol)
  local S, B = reduce(A, nil, tol), {}
  for i = 1, S.rank do B[i] = S.last[i] end
  return B
end
function L.leastsquares(A, b)
  A = X.exact(A)
  local H, c = X.adjoint(A), {}
  for i, r in ipairs(H) do c[i] = Q.new(0) for j, v in ipairs(r) do c[i] = c[i] + v * lift(b[j]) end end
  return X.solve(X.mul(H, A), c, exact(A) and 0 or nil)
end

------------------------------------------------------------------------
-- Eigenwerte
------------------------------------------------------------------------
-- nach Faddejew und Leverrier: nur Divisionen durch 1..n
function L.charpoly(A)
  local n = #A
  if n ~= #A[1] then fail("Eigenwerte gibt es nur bei quadratischen Matrizen") end
  A = X.exact(A)
  local E, C = X.exact(X.identity(n)), { [n + 1] = Q.new(1) }
  local M = E
  for k = 1, n do
    local B = X.mul(A, M)
    C[n + 1 - k] = X.trace(B) / Q.new(-k)
    M = X.add(B, X.scale(C[n + 1 - k], E))
  end
  for _, c in ipairs(C) do if isterm(c) then return C end end                  -- Terme als Koeffizienten
  return P.new(C)
end
-- symmetrische reelle Matrix mit Dezimalzahlen: Drehungen nach Jacobi, stabil auch bei eng benachbarten Eigenwerten
local function symmetric(A)
  for i, r in ipairs(A) do
    for j, v in ipairs(r) do
      if #A ~= #r or G.is(v) and not G.riszero(v.im) or X.value(v) ~= X.value(A[j][i]) then return nil end
    end
  end
  local R, scale = {}, X.norm(A)
  for _, e in ipairs(X.eigen(X.floats(A))) do
    local l = R[#R]
    if l and e.value - l.re <= 1e-13 * scale then l.m = l.m + 1 l.vectors[l.m] = e.vec
    else R[#R + 1] = { value = e.value, m = 1, vectors = { e.vec }, exact = false, re = e.value, im = 0 } end
  end
  return R
end
function L.eigen(A, o)
  o = o or {}
  A = X.exact(A)
  local S = #A == #A[1] and not exact(A) and symmetric(A)
  if S then return S, 0 end
  local unit = not exact(A) and X.norm(A) or 0            -- Dezimalzahlen auf Groessenordnung 1 bringen
  if unit > 0 then A = X.scale(1 / unit, A) end
  local n, scale = #A, math.max(X.norm(A), 1e-300)
  local E, R, left = X.exact(X.identity(n)), {}, 0
  local C = L.charpoly(A)
  if isterm(C[1]) or isterm(C[n]) then fail("Eigenwerte mit Parameter: Nullstellen von L.charpoly mit hhgym-cas-equation suchen") end
  for _, q in ipairs(P.solve(C)) do
    local z, re, im = simple(q.z), G.xy(q.z)
    if G.is(z) and not G.precise(z) and math.abs(im) <= 1e-9 * scale then z, im = re, 0 end
    if im ~= 0 and not o.complex then left = left + q.m
    else
      local good = exact(z) and exact(A)
      local B, V = X.sub(A, X.scale(z, E)), {}
      local tol = not good and 1e-11 * scale or nil
      repeat                               -- zu jedem Eigenwert gehoert mindestens ein Eigenvektor
        V = L.kernel(B, tol)
        tol = (tol or 1e-12 * scale) * 10
      until #V > 0 or tol > scale
      for i, v in ipairs(V) do V[i] = L.primitive(v) end
      R[#R + 1] = { value = z, m = q.m, vectors = V, exact = good, re = re, im = im }
    end
  end
  table.sort(R, function(a, b)
    if (a.im == 0) ~= (b.im == 0) then return a.im == 0 end
    if math.abs(a.re - b.re) > 1e-12 * scale then return a.re < b.re end
    return a.im < b.im
  end)
  if unit > 0 then for _, e in ipairs(R) do e.value, e.re, e.im = e.value * unit, e.re * unit, e.im * unit end end
  return R, left
end
function L.diagonalize(A, o)
  local R, left = L.eigen(A, o)
  if left > 0 then return nil, "complex" end
  local T, D = {}, {}
  for _, e in ipairs(R) do
    if #e.vectors < e.m then return nil, "defective" end
    for k = 1, e.m do T[#T + 1] = e.vectors[k] D[#D + 1] = e.value end
  end
  local M = {}
  for i = 1, #D do M[i] = {} for j = 1, #D do M[i][j] = i == j and D[i] or Q.new(0) end end
  return X.transpose(T), M
end

------------------------------------------------------------------------
-- Terme mit benannten Matrizen
------------------------------------------------------------------------
local function ismatrix(v) return type(v) == "table" and type(v[1]) == "table" end
local functions = {
  det = function(A) if #A ~= #A[1] then fail("die Matrix muss quadratisch sein") end return simple(X.det(A)) end,
  tr = X.trace,
  rank = function(A) return Q.new(X.rank(A)) end,
  inv = function(A) return X.inverse(A) or fail("die Matrix hat keine Inverse") end,
}
local function plus(a, b, sign)
  if ismatrix(a) ~= ismatrix(b) then fail("Matrix und Zahl lassen sich nicht addieren") end
  if ismatrix(a) then return sign > 0 and X.add(a, b) or X.sub(a, b) end
  return sign > 0 and a + b or a - b
end
local function times(a, b)
  if ismatrix(a) and ismatrix(b) then
    if #a[1] ~= #b then fail("die Matrizen passen beim Multiplizieren nicht zusammen") end
    return X.mul(a, b)
  elseif ismatrix(a) then return X.scale(b, a)
  elseif ismatrix(b) then return X.scale(a, b) end
  return a * b
end
function L.evaluate(src, names)
  local s, at = src, 1
  local sum
  local function skip() at = s:match("^%s*()", at) end
  local function take(p) skip() local a, b = s:match("^(" .. p .. ")()", at) if a then at = b end return a end
  local function name()
    local w = take("%a[%w_]*")
    if not w then return nil end
    if functions[w] and names[w] == nil then
      if not take("%(") then fail("nach " .. w .. " fehlt eine Klammer") end
      local A = sum()
      if not take("%)") then fail("eine Klammer ist nicht geschlossen") end
      if not ismatrix(A) then fail(w .. " braucht eine Matrix") end
      return functions[w](A)
    end
    local v = names[w]
    if v == nil then                       -- AB als A mal B
      local first = w:match("^%a%d*")
      if first == w or names[first] == nil then fail("unbekannter Name " .. w) end
      at = at - #w + #first
      v = names[first]
    end
    return ismatrix(v) and X.exact(v) or lift(v)
  end
  local function atom()
    if take("%(") then
      local v = sum()
      if not take("%)") then fail("eine Klammer ist nicht geschlossen") end
      return v
    end
    local d = take("%d+%.?%d*")
    if d then return Q.parse(d) end
    return name()
  end
  local function power()
    local v = atom()
    while v do
      if take("'") then v = ismatrix(v) and X.transpose(v) or v
      elseif take("%^") then
        local open = take("[{(]")
        local e = take("T") or take("H") or take("[+-]?%s*%d+")
        if not e or open and not take("[})]") then fail("nach ^ steht T, H oder eine ganze Zahl") end
        if e == "T" or e == "H" then
          if not ismatrix(v) then fail("^" .. e .. " braucht eine Matrix") end
          v = e == "T" and X.transpose(v) or X.adjoint(v)
        else
          e = math.tointeger(tonumber((e:gsub("%s", ""))))
          if ismatrix(v) then v = X.pow(v, e) or fail("die Matrix hat keine Inverse")
          elseif e < 0 and iszero(v) then fail("Division durch 0")
          else v = v ^ e end
        end
      else break end
    end
    return v
  end
  local function product()
    local v = power() or fail("hier fehlt eine Matrix oder Zahl: " .. (at <= #s and s:sub(at) or "am Ende"))
    while true do
      if take("%*") or take("\\cdot") then v = times(v, power() or fail("nach dem Malzeichen fehlt etwas"))
      elseif take("/") then
        local w = power()
        if w == nil or ismatrix(w) then fail("geteilt wird nur durch Zahlen, sonst ^-1") end
        if iszero(w) then fail("Division durch 0") end
        v = times(1 / w, v)
      else
        local w = power()
        if not w then return v end
        v = times(v, w)
      end
    end
  end
  function sum()
    local negative = take("%-") or take("%+") and nil
    local v = product()
    if negative then v = times(Q.new(-1), v) end
    while true do
      if take("%+") then v = plus(v, product(), 1)
      elseif take("%-") then v = plus(v, product(), -1)
      else return v end
    end
  end
  local ok, v = pcall(function()
    local v = sum()
    skip()
    if at <= #s then fail("nicht lesbar: " .. s:sub(at)) end
    return v
  end)
  if not ok then return nil, (tostring(v):gsub("^hhgym%-cas%-%a+: ", "")) end
  return v
end

------------------------------------------------------------------------
-- Formeln
------------------------------------------------------------------------
function L.number(v, o)
  o = o or {}
  if isterm(v) then return (term().tex(v, o)) end
  if not o.i then o = setmetatable({ i = "\\mathrm{i}" }, { __index = o }) end
  return (G.tex(G.lift(lift(v)), o))
end
function L.tex(A, o)
  o = o or {}
  local rows, n = {}, #A[1]
  for i, r in ipairs(A) do
    local z = {}
    for j, v in ipairs(r) do z[j] = L.number(v, o) end
    rows[i] = table.concat(z, "&")
  end
  local cols = o.bar and ("r"):rep(o.bar) .. "|" .. ("r"):rep(n - o.bar) or ("r"):rep(n)
  local l, r = "(", ")"
  if o.kind == "det" then l, r = "|", "|" end
  local stretch = table.concat(rows):find("\\frac", 1, true) and "[2pt]" or ""
  return "\\left" .. l .. "\\begin{array}{@{\\,}" .. cols .. "@{\\,}}" .. table.concat(rows, "\\\\" .. stretch) .. "\\end{array}\\right" .. r
end
function L.vectortex(a, o) return L.tex(X.transpose { a }, o) end
local roman = { "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X" }
local function row(i) return "\\mathrm{" .. (roman[i] or "Z_{" .. i .. "}") .. "}" end
function L.gausstex(A, o)
  o = o or {}
  A = X.exact(A)
  local form = setmetatable({ bar = o.bar or o.columns }, { __index = o })
  local out = { L.tex(A, form) }
  for _, s in ipairs(X.eliminate(A, o)) do
    local t
    if s.op == "swap" then t = row(s.i) .. "\\leftrightarrow" .. row(s.j)
    else
      local f = L.number(s.f, o)
      local negative = f:sub(1, 1) == "-"
      if isterm(s.f) and select(2, term().tex(s.f, o)) == 1 then f = f:gsub("^%-", " -") end
      if f:find(".[+-]") then f, negative = "\\left(" .. f .. "\\right)", false end      -- Summe
      if s.op == "scale" then t = row(s.i) .. "\\cdot " .. (negative and "\\left(" .. f .. "\\right)" or f)
      else
        f = f:gsub("^%-", "")
        t = row(s.i) .. (negative and "-" or "+") .. (f == "1" and "" or f .. "\\cdot ") .. row(s.j)
      end
    end
    out[#out + 1] = "\\xrightarrow{" .. t .. "}" .. L.tex(s.M, form)
  end
  return out
end
return L
