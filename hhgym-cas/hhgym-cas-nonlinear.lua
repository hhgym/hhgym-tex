-- hhgym-cas-nonlinear.lua -- zwei Gleichungen mit zwei Unbekannten: nichtlineare Systeme, lineare mit Parametern
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local N = require('hhgym-cas-nonlinear')
--   R = N.solve({ "x^2+y^2=25", "x+y=7" }, { "x", "y" }, o)     nil, Fehlertext  oder
--       R.solutions = { { Term, Term }, .. } (ohne genaue Werte { a, b } als Lua-Zahlen mit approx = true)
--       R.rows = Rechenweg fuer hhgym-cas-steps; nil, wenn es keinen gibt;  R.method "substitution" | "squares" | "resultant"
--   N.tex(R, names, o)                       Loesungen als Formel, mit dem logischen Oder
--   R = N.parameter({ "x+k y=1", "k x+y=1" }, { "x", "y" }, o)  lineares System mit Parametern: R.rows, R.cases (S.system)
--   N.linear(eqs, names, o)                  true, wenn beide Gleichungen linear sind
local N = {}
local E = require("hhgym-cas-expression")
local S = require("hhgym-cas-equation")
local M = require("hhgym-cas-multipoly")
local Q = require("hhgym-cas-rational")
local U = require("hhgym-cas-inequality")
local C = require("hhgym-cas-calculus")
local St = require("hhgym-cas-steps")
local W = require("hhgym-cas-rewrite")
local So = require("hhgym-cas-solution")
local word = St.word
local function fail(s) error({ s }, 0) end
local AND, OR = "\\;\\land\\;", "\\;\\lor\\;"
local function main(x, o) return setmetatable({ main = x }, { __index = o }) end

local function read(eqs, names, o)
  local T = {}
  for i, s in ipairs(eqs) do
    local _, _, t, K = S.read(s, o)
    T[i] = { t = t, l = select(1, S.read(s, o)), conditions = K, s = s }
  end
  return T
end
function N.linear(eqs, names, o)
  return W.protect(function()
    for _, q in ipairs(read(eqs, names, o or {})) do
      for j, v in ipairs(names) do
        local P, n = E.poly(q.t, v)
        if not P or n > 1 then return false end
        for _, u in ipairs(names) do if n == 1 and E.has(P[1], u) then return false end end
      end
    end
    return true
  end)
end
local function inputrow(w, s, i, o)
  local sides = U.relations(s)
  w.put(C.inputtex(sides[1], o) .. "=" .. C.inputtex(sides[2] or "0", o), nil, i == 1 and "\\mathrm{I}\\colon" or "\\mathrm{II}\\colon")
end
local function pair(names, a, b, o) return E.tex(E.var(names[1]), o) .. "=" .. E.tex(a, o) .. AND .. E.tex(E.var(names[2]), o) .. "=" .. E.tex(b, o) end
local function finite(t, v, o)
  local L, err = S.solve(t, v, o)
  if not L then fail(err) end
  if #L > 1 or L[1].kind == "open" or L[1].kind == "all" then return nil end
  return L[1].solutions, L
end
local function good(T, names, a, b)            -- Probe in beiden Gleichungen
  for _, q in ipairs(T) do
    local ok, v = pcall(E.subst, q.t, { [names[1]] = a, [names[2]] = b })
    if not ok then return false end
    if not v:iszero() and (#E.symbols(v) > 0 or math.abs(E.value(v)) > 1e-9) then return false end
  end
  return true
end
local function order(R)
  local plain = true
  for _, p in ipairs(R.solutions) do plain = plain and (type(p[1]) == "number" or #E.symbols(p[1]) + #E.symbols(p[2]) == 0) end
  local function v(t) return type(t) == "number" and t or E.value(t) end
  if plain then table.sort(R.solutions, function(a, b) local x, y = v(a[1]), v(b[1]) if math.abs(x - y) > 1e-12 then return x < y end return v(a[2]) < v(b[2]) end) end
  return R
end
local function bracketed(t, o) return "\\left(" .. E.tex(t, o) .. "\\right)" end
-- Term mit v durch e ersetzt, als Formel ohne Ausrechnen
local function inserted(src, v, e, o)
  local function side(s)
    local n = W.read(s, "poly", o)
    local function go(n)
      if n.k == "leaf" then
        if not E.has(n.t, v) then return n end
        local m = W.single(n.t) and n.t.den:const() and n.t.num:terms()[1]
        if not m or not m.e[v] then return W.raw(E.tex(E.subst(n.t, { [v] = e }), o), 1, E.subst(n.t, { [v] = e })) end
        local L = { k = "prod" }
        local rest = n.t / E.var(v) ^ m.e[v]
        if not (rest == E.new(1)) then L[1] = W.leaf(rest) end
        local b = W.sumof(e)
        if b.k == "sum" and #b == 2 and b[1].s < 0 and b[2].s > 0 then b[1], b[2] = b[2], b[1] end
        L[#L + 1] = m.e[v] == 1 and b or { k = "pow", a = b, e = W.leaf(m.e[v]) }
        return #L == 1 and L[1] or L
      elseif n.k == "sum" then
        local L = { k = "sum" }
        for i, x in ipairs(n) do
          local y = go(x.n)
          L[i] = { s = x.s, n = y }
        end
        return L
      elseif n.k == "prod" then local L = { k = "prod", dots = n.dots } for i, x in ipairs(n) do L[i] = go(x) end return L
      elseif n.k == "pow" then return { k = "pow", a = go(n.a), e = n.e } end
      return n
    end
    return W.tex(go(n), o)
  end
  local sides = U.relations(src)
  return side(sides[1]) .. "=" .. side(sides[2] or "0")
end

local function bysubstitution(T, eqs, names, o)
  local best
  for i = 1, 2 do for j = 1, 2 do
    local P, n = E.poly(T[i].t, names[j])
    if P and n == 1 and #E.symbols(P[1]) == 0 then
      local c = P[1]:rational()
      local cost = (c and c.d == 1 and math.abs(c.n) == 1 and 0 or 3) + #(P[0].num:terms()) + (E.poly(P[0], names[3 - j]) and select(2, E.poly(P[0], names[3 - j])) > 1 and 2 or 0) + (j == 1 and 0.5 or 0)
      if not best or cost < best.cost then best = { i = i, j = j, cost = cost, e = -P[0] / P[1] } end
    end
  end end
  if not best then                             -- x y = 12: nach y aufloesen, wenn x nicht 0 sein kann
    for i = 1, 2 do for j = 1, 2 do
      local P, n = E.poly(T[i].t, names[3 - j])
      if not best and P and n == 1 and P[1] == E.var(names[j]) and not P[0]:iszero() and not E.has(P[0], names[j]) then best = { i = i, j = 3 - j, e = -P[0] / P[1], nonzero = names[j] } end
    end end
  end
  if not best then return nil end
  local w = St.lines()
  for i = 1, 2 do inputrow(w, eqs[i], i, o) end
  local v, u = names[best.j], names[3 - best.j]
  local number = { "$\\mathrm{I}$", "$\\mathrm{II}$" }
  w.comment(number[best.i] .. word(o, " nach ", " solved for ") .. "$" .. E.tex(E.var(v), o) .. "$" .. word(o, " auflösen", "")
    .. (best.nonzero and " ($" .. E.tex(E.var(best.nonzero), o) .. "\\neq 0$)" or "") .. ":")
  w.open()
  w.put(E.tex(E.var(v), o) .. "=" .. E.tex(best.e, main(u, o)))
  w.comment(word(o, "In ", "Insert into ") .. number[3 - best.i] .. word(o, " einsetzen:", ":"))
  w.open()
  local src = eqs[3 - best.i]
  local first = W.protect(inserted, src, v, best.e, o)
  if first then w.put(first) end
  local l, r = S.read(src, o)
  local a, b = E.subst(l, { [v] = best.e }), E.subst(r, { [v] = best.e })
  local L, all = finite(a - b, u, o)
  if not L then return nil end
  local R = So.equation(E.text(a) .. "=" .. E.text(b), u, o)
  if R then
    if R[1] then R[1].arrow = R[1].arrow or "\\Leftrightarrow" end
    w.append(R)
    w.put(S.solutiontex(all, u, setmetatable({ logic = true }, { __index = o })))
  end
  local out = { solutions = {}, method = "substitution" }
  if #L > 0 then w.comment(word(o, "Zugehörige Werte von $", "Corresponding values of $") .. E.tex(E.var(v), o) .. "$:") end
  for _, s in ipairs(L) do
    if not s.t then return nil end
    local y = E.subst(best.e, { [u] = s.t })
    local p = best.j == 2 and { s.t, y } or { y, s.t }
    if good(T, names, p[1], p[2]) then
      out.solutions[#out.solutions + 1] = p
      w.open()
      w.put(E.tex(E.var(v), o) .. "=" .. E.tex(y, o), nil, E.tex(E.var(u), o) .. "=" .. E.tex(s.t, o) .. "\\colon")
    end
  end
  out.rows = w.rows()
  return order(out)
end
-- x^2 und y^2 kommen nur so vor: lineares System fuer die Quadrate
local function bysquares(T, eqs, names, o)
  local A = {}
  for i = 1, 2 do
    local P, n = E.poly(T[i].t, names[1])
    if not P or n ~= 2 or not P[1]:iszero() then return nil end
    local R, m = E.poly(P[0], names[2])
    if not R or m ~= 2 or not R[1]:iszero() or E.has(P[2], names[2]) then return nil end
    A[i] = { P[2], R[2], -R[0] }
  end
  local d = A[1][1] * A[2][2] - A[2][1] * A[1][2]
  if d:iszero() then return nil end
  local u = (A[1][3] * A[2][2] - A[2][3] * A[1][2]) / d
  local v = (A[1][1] * A[2][3] - A[2][1] * A[1][3]) / d
  local w = St.lines()
  for i = 1, 2 do inputrow(w, eqs[i], i, o) end
  local X, Y = E.var(names[1]) ^ 2, E.var(names[2]) ^ 2
  local p, q = A[2][2], -A[1][2]
  w.comment(word(o, "Das System ist linear in $", "The system is linear in $") .. E.tex(X, o) .. word(o, "$ und $", "$ and $") .. E.tex(Y, o) .. "$:")
  w.open()
  w.put(E.tex(X, o) .. "=" .. E.tex(u, o) .. AND .. E.tex(Y, o) .. "=" .. E.tex(v, o))
  local out = { solutions = {}, method = "squares" }
  local L, L2 = finite(X - u, names[1], o), finite(Y - v, names[2], o)
  if not L or not L2 then return nil end
  for _, a in ipairs(L) do for _, b in ipairs(L2) do if good(T, names, a.t, b.t) then out.solutions[#out.solutions + 1] = { a.t, b.t } end end end
  out.rows = w.rows()
  return order(out)
end
-- Resultante: eine Unbekannte faellt weg; ohne Rechenweg
local function byresultant(T, names, o)
  local p, q = T[1].t, T[2].t
  for i = 1, 2 do if not p.den:const() or not q.den:const() then return nil end end
  local r = E.new(M.resultant(p.num, q.num, names[2]))
  if r:iszero() then return nil end
  local L = finite(r, names[1], o)
  if not L then return nil end
  local out = { solutions = {}, method = "resultant" }
  for _, s in ipairs(L) do
    if s.t then
      local K = finite(E.subst(p, { [names[1]] = s.t }), names[2], o) or finite(E.subst(q, { [names[1]] = s.t }), names[2], o)
      if not K then return nil end
      for _, z in ipairs(K) do if z.t and good(T, names, s.t, z.t) then out.solutions[#out.solutions + 1] = { s.t, z.t } end end
    else
      local a = s.x
      local K = finite(E.subst(p, { [names[1]] = E.new(Q.parse(("%.12f"):format(a))) }), names[2], o) or {}
      for _, z in ipairs(K) do
        local b = z.x or E.value(z.t)
        if math.abs(E.value(q, { [names[1]] = a, [names[2]] = b })) < 1e-6 * (1 + a * a + b * b) then out.solutions[#out.solutions + 1] = { a, b, approx = true } end
      end
    end
  end
  return order(out)
end
function N.solve(eqs, names, o)
  o = o or {}
  return W.protect(function()
    if #eqs ~= 2 or #names ~= 2 then fail("nichtlineare Systeme gehen nur mit zwei Gleichungen und zwei Unbekannten") end
    local T = read(eqs, names, o)
    return bysquares(T, eqs, names, o) or bysubstitution(T, eqs, names, o) or byresultant(T, names, o) or fail("dieses System lässt sich hier nicht lösen")
  end)
end
function N.tex(R, names, o)
  o = o or {}
  if #R.solutions == 0 then return o.lang == "en" and "\\text{no real solution}" or "\\text{keine reelle Lösung}" end
  local L = {}
  for i, p in ipairs(R.solutions) do
    local w
    if p.approx then
      local function f(x) return (("%.4g"):format(x):gsub("%.", o.lang == "en" and "." or "{,}")) end
      w = E.tex(E.var(names[1]), o) .. "\\approx " .. f(p[1]) .. AND .. E.tex(E.var(names[2]), o) .. "\\approx " .. f(p[2])
    else w = pair(names, p[1], p[2], o) end
    L[i] = #R.solutions > 1 and "(" .. w .. ")" or w
  end
  return table.concat(L, OR)
end

------------------------------------------------------------------------
-- Lineare Systeme mit Parametern
------------------------------------------------------------------------
function N.parameter(eqs, names, o)
  o = o or {}
  return W.protect(function()
    local T = read(eqs, names, o)
    local A = {}
    for i = 1, 2 do
      local P = E.poly(T[i].t, names[1])
      local R = E.poly(P[0], names[2])
      A[i] = { P[1] or E.new(0), R[1] or E.new(0), -R[0] }
    end
    local w = St.lines()
    for i = 1, 2 do inputrow(w, eqs[i], i, o) end
    local function mult(t, name, first)
      local s = E.tex(t, o)
      if t == E.new(1) then return (first and "" or "+") .. name end
      if t == E.new(-1) then return "-" .. name end
      local sum = #t.num:terms() > 1
      if sum then return (first and "" or "+") .. bracketed(t, o) .. "\\cdot " .. name end
      return (s:sub(1, 1) == "-" and "" or first and "" or "+") .. s .. "\\cdot " .. name
    end
    local x, y = E.var(names[1]), E.var(names[2])
    local D = A[1][1] * A[2][2] - A[2][1] * A[1][2]
    local rows = {}
    for j = 1, 2 do                            -- Unbekannte 3 - j faellt weg
      local a, b = A[2][3 - j], -A[1][3 - j]
      if a:iszero() and b:iszero() then return fail("die Unbekannte " .. names[3 - j] .. " fehlt") end
      if W.negative(a) then a, b = -a, -b end
      local k = a * A[1][j] + b * A[2][j]
      local c = a * A[1][3] + b * A[2][3]
      w.put("\\left(" .. E.tex(k, o) .. "\\right)\\," .. E.tex(E.var(names[j]), o) .. "=" .. E.tex(c, o), nil, mult(a, "\\mathrm{I}", true) .. mult(b, "\\mathrm{II}") .. "\\colon")
    end
    local L, err = S.system(eqs, names, o)
    if not L then fail(err) end
    local f = E.factortex(D, o)
    w.comment(word(o, "Eindeutig lösbar ist das System nur für $", "The system has exactly one solution only if $") .. f .. "\\neq 0$.")
    return { rows = w.rows(), cases = L, determinant = D }
  end)
end
return N
