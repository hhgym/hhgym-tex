-- hhgym-cas-absolute.lua -- Gleichungssysteme mit Betraegen, auch mit Parametern
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local B = require('hhgym-cas-absolute')
--   B.applies({ "|x|+y=3", "x-y=1" }, { "x", "y" }, o)      steht eine Unbekannte in einem Betrag?
--   L = B.solve(eqs, names, o)              nil, Fehlertext  oder  Tabelle mit
--       L.cases = { { set =, solutions = {..} }, .. }        set: Bereich des Parameters L.parameter wie bei
--                                           hhgym-cas-inequality; nil ohne Parameter
--       L.list = { Loesung mit conditions, .. }              bei mehreren Parametern: jede Loesung mit ihren Bedingungen
--       Loesung: { x = { Term, .. }, basis = { Vektoren }, lo =, hi =, clo =, chi = }
--                eine Richtung: x + t basis[1] mit lo <= t <= hi (nil: unbegrenzt; clo, chi: Grenze gehoert dazu)
--                mehrere Richtungen: conditions = Ungleichungen { row =, rel = } fuer t, s, ..
--   B.tex(L, names, o)                      Formel
--   B.steps(eqs, names, o)                  Rechenweg: jeder Fall mit System und Loesung
-- Eine Gleichung mit einer Unbekannten geht genauso: B.solve({ "|x-1|=k" }, { "x" }).
-- Verfahren: Jeder Betrag wird durch a (fuer a >= 0) und -a (fuer a < 0) ersetzt. In jedem Fall bleibt ein lineares
-- System; seine Loesung zaehlt nur, wenn sie die Bedingungen des Falls erfuellt. Mit einem Parameter teilen alle Stellen,
-- an denen sich dabei etwas aendern kann, die Zahlengerade; dazwischen gilt eine feste Formel, an den Stellen selbst wird
-- neu gerechnet.
local B = {}
local E = require("hhgym-cas-expression")
local S = require("hhgym-cas-equation")
local U = require("hhgym-cas-inequality")
local say = require("hhgym-cas-text").word
local St = require("hhgym-cas-steps")
local kernel, has, truth = E.kernel, E.has, U.truth
local function fail(s) error({ s }, 0) end
local function protect(f)
  local ok, r = pcall(f)
  if ok then return r end
  if type(r) ~= "table" then error(r, 0) end
  return nil, r[1]
end
local function sign(t, env)
  if t:iszero() then return 0 end
  local v = E.value(t, env)
  if v ~= v or math.abs(v) == math.huge then fail("eine Bedingung lässt sich nicht auswerten") end
  if not env and math.abs(v) < 1e-11 then return 0 end
  return v > 0 and 1 or -1
end
local function same(a, b) return a == b or a and b and (a - b):iszero() end

------------------------------------------------------------------------
-- Betraege aufloesen
------------------------------------------------------------------------
local function absolute(t)                 -- ein Betrag, der nicht in einem anderen Baustein steckt
  local best
  for _, p in ipairs { t.num, t.den } do
    for _, v in ipairs(p:vars()) do if kernel[v] and kernel[v].fn == "abs" and (not best or v < best) then best = v end end
  end
  return best
end
local function replaced(t, v, by)
  local function poly(p) return E.subst(E.new(p:subst(v, E.var("?abs").num)), { ["?abs"] = by }) end
  return poly(t.num) / poly(t.den)
end
local function row(t, names, what)         -- Koeffizienten der Unbekannten und Rest
  local r = {}
  for _, v in ipairs(names) do if has(E.new(t.den), v) then fail(what .. " ist nicht linear") end end
  for j, v in ipairs(names) do
    local C, n = E.poly(t, v)
    if not C or n > 1 then fail(what .. " ist nicht linear in " .. v) end
    r[j], t = n == 1 and C[1] or E.new(0), C[0]
  end
  r[#names + 1] = t
  for _, c in ipairs(r) do for _, v in ipairs(names) do if has(c, v) then fail(what .. " ist nicht linear") end end end
  return r
end
-- Ungleichungen r[1] t1 + .. + r[n+1] > 0 (strict) oder >= 0 ohne Parameter: gemeinsam erfuellbar? (Fourier-Motzkin)
local function feasible(L, n)
  for j = n, 1, -1 do
    local low, up, rest = {}, {}, {}
    for _, q in ipairs(L) do
      local s = sign(q.row[j])
      local T = s > 0 and low or s < 0 and up or rest
      T[#T + 1] = q
    end
    for _, a in ipairs(low) do for _, b in ipairs(up) do
      local r = {}
      for i = 1, n + 1 do r[i] = a.row[i] * -b.row[j] + b.row[i] * a.row[j] end
      rest[#rest + 1] = { row = r, strict = a.strict or b.strict }
    end end
    if #rest > 3000 then fail("zu viele Bedingungen") end
    L = rest
  end
  for _, q in ipairs(L) do local s = sign(q.row[n + 1]) if s < 0 or s == 0 and q.strict then return false end end
  return true
end
local function numeric(r) for _, c in ipairs(r) do if #E.symbols(c) > 0 then return false end end return true end

-- Liste von Faellen { shown = Bedingungen, eqs = Zeilen, cons = { { row =, strict =, other = }, .. } }
local function branches(eqs, names, o)
  local T, C = {}, {}
  for i, s in ipairs(eqs) do
    local _, _, t, D = S.read(s, o)
    T[i] = t
    for _, d in ipairs(D) do C[#C + 1] = { t = d.t, rel = d.rel, given = true } end
  end
  local out = {}
  local function run(T, C, depth)
    if #out > 300 or depth > 10 then fail("zu viele Beträge") end
    local v
    for _, t in ipairs(T) do v = v or absolute(t) end
    for _, c in ipairs(C) do v = v or absolute(c.t) end
    if v then
      local a = kernel[v].a
      for _, s in ipairs { 1, -1 } do
        local by, T_, C_ = s > 0 and a or -a, {}, {}
        for i, t in ipairs(T) do T_[i] = replaced(t, v, by) end
        for i, c in ipairs(C) do C_[i] = { t = replaced(c.t, v, by), rel = c.rel, given = c.given } end
        C_[#C_ + 1] = { t = a, rel = s > 0 and ">=" or "<" }
        run(T_, C_, depth + 1)
      end
      return
    end
    local b = { shown = {}, eqs = {}, cons = {} }
    for i, t in ipairs(T) do b.eqs[i] = row(t, names, "Gleichung " .. i) end
    local known = {}
    for _, c in ipairs(C) do
      if not c.given then b.shown[#b.shown + 1] = c end
      local r = row(c.t, names, "ein Betrag")
      if c.rel:sub(1, 1) == "<" then for j, q in ipairs(r) do r[j] = -q end end
      local q = { row = r, strict = c.rel == "<" or c.rel == ">", other = c.rel == "~=" or nil }
      b.cons[#b.cons + 1] = q
      if numeric(r) and not q.other then known[#known + 1] = q end
    end
    if feasible(known, #names) then out[#out + 1] = b end
  end
  run(T, C, 0)
  return out
end

------------------------------------------------------------------------
-- Loesung eines Falls
------------------------------------------------------------------------
local function cases(b, n)
  local A = {}
  for i, r in ipairs(b.eqs) do A[i] = { table.unpack(r) } A[i][n + 1] = -r[n + 1] end
  local L = S.cases(A, n)
  for _, c in ipairs(L) do if c.kind == "open" then fail("mit diesen Parametern ist das System nicht vollständig lösbar") end end
  return L
end
local function along(q, c, n)              -- Bedingung q auf der Loesungsmenge c: Koeffizienten von t, s, .. und Rest
  local r = {}
  for b, d in ipairs(c.basis) do
    r[b] = E.new(0)
    for j = 1, n do r[b] = r[b] + q.row[j] * d[j] end
  end
  local z = q.row[n + 1]
  for j = 1, n do z = z + q.row[j] * c.x[j] end
  r[#r + 1] = z
  return { row = r, strict = q.strict, other = q.other }
end
local function met(q, s) if q.other then return s ~= 0 end return s > 0 or s == 0 and not q.strict end
-- env: Zahl fuer den Parameter; ohne Parameter nil
local function solution(b, c, n, env)
  if c.kind == "none" then return nil end
  local d, cons = #c.basis, {}
  for i, q in ipairs(b.cons) do cons[i] = along(q, c, n) end
  local R = { x = c.x, basis = c.basis }
  if d > 1 then
    if env then fail("mit Parameter darf die Lösungsmenge höchstens eine Gerade sein") end
    local L = {}
    for _, q in ipairs(cons) do if q.other then if not met(q, sign(q.row[d + 1])) then return nil end else L[#L + 1] = q end end
    if not feasible(L, d) then return nil end
    for i = #L, 1, -1 do                   -- was aus den anderen folgt, faellt weg
      local M, neg = { table.unpack(L) }, {}
      for j, v in ipairs(L[i].row) do neg[j] = -v end
      M[i] = { row = neg, strict = not L[i].strict }
      if not feasible(M, d) then table.remove(L, i) end
    end
    R.conditions = L
    return R
  end
  for _, q in ipairs(cons) do
    local s = d == 1 and sign(q.row[1], env) or 0
    if s == 0 then if not met(q, sign(q.row[d + 1], env)) then return nil end
    else
      local z, closed = -q.row[2] / q.row[1], not q.strict
      if s > 0 then
        local e = R.lo and sign(z - R.lo, env)
        if not e or e > 0 then R.lo, R.clo = z, closed elseif e == 0 then R.clo = R.clo and closed end
      else
        local e = R.hi and sign(z - R.hi, env)
        if not e or e < 0 then R.hi, R.chi = z, closed elseif e == 0 then R.chi = R.chi and closed end
      end
    end
  end
  if R.lo and R.hi then
    local e = sign(R.hi - R.lo, env)
    if e < 0 or e == 0 and not (R.clo and R.chi) then return nil end
    if e == 0 then
      local x = {}
      for j = 1, n do x[j] = R.x[j] + R.lo * R.basis[1][j] end
      return { x = x, basis = {} }
    end
  end
  return R
end
local function at(R, t, n) local x = {} for j = 1, n do x[j] = R.x[j] + t * R.basis[1][j] end return x end
local function equalvec(a, b) for j, v in ipairs(a) do if not same(v, b[j]) then return false end end return true end
-- Strecken auf derselben Geraden, die aneinanderstossen, und Punkte an ihren Enden zusammenfassen
local function joined(L, n)
  local again = true
  while again do
    again = false
    for i, a in ipairs(L) do
      if #a.basis == 1 then
        for k, b in ipairs(L) do
          if k ~= i then
            local new
            if #b.basis == 1 and equalvec(a.x, b.x) and equalvec(a.basis[1], b.basis[1]) and a.hi and b.lo and same(a.hi, b.lo) and (a.chi or b.clo) then
              new = { x = a.x, basis = a.basis, lo = a.lo, clo = a.clo, hi = b.hi, chi = b.chi }
            elseif #b.basis == 0 then
              for _, e in ipairs { "lo", "hi" } do
                if not new and a[e] and equalvec(at(a, a[e], n), b.x) then
                  new = {}
                  for q, v in pairs(a) do new[q] = v end
                  new["c" .. e] = true
                end
              end
            end
            if new then
              L[i] = new
              table.remove(L, k)
              again = true
              break
            end
          end
        end
      end
      if again then break end
    end
  end
  return L
end
local function key(R)
  local T = {}
  for _, t in ipairs(R.x) do T[#T + 1] = E.text(t) end
  for _, d in ipairs(R.basis) do for _, t in ipairs(d) do T[#T + 1] = E.text(t) end end
  T[#T + 1] = (R.clo and "[" or "(") .. (R.lo and E.text(R.lo) or "") .. ";" .. (R.hi and E.text(R.hi) or "") .. (R.chi and "]" or ")")
  for _, q in ipairs(R.conditions or {}) do for _, t in ipairs(q.row) do T[#T + 1] = E.text(t) end T[#T + 1] = q.strict and ">" or ">=" end
  return table.concat(T, "|")
end
local function keys(L) local T = {} for i, R in ipairs(L) do T[i] = key(R) end table.sort(T) return table.concat(T, " & ") end
local function collect(L, n, env)          -- gleiche Loesungen einmal, sortiert
  local out, seen = {}, {}
  for _, R in ipairs(L) do local k = key(R) if not seen[k] then seen[k] = true out[#out + 1] = R end end
  joined(out, n)
  local order = {}
  for i, R in ipairs(out) do
    order[R] = { i = i }
    for j, t in ipairs(#R.basis == 1 and at(R, R.lo or R.hi or E.new(0), n) or R.x) do order[R][j] = E.value(t, env) end
  end
  table.sort(out, function(a, b)
    a, b = order[a], order[b]
    for j = 1, n do if math.abs(a[j] - b[j]) > 1e-9 then return a[j] < b[j] end end
    return a.i < b.i
  end)
  return out
end

------------------------------------------------------------------------
-- Ein Parameter
------------------------------------------------------------------------
local function generic(L) for _, c in ipairs(L) do
  local ok = true
  for _, d in ipairs(c.conditions) do ok = ok and d.rel ~= "==" end
  if ok then return c end
end fail("mit diesem Parameter ist das System nicht vollständig lösbar") end
local function critical(T, b, c, n, k)     -- Terme, deren Nullstellen etwas aendern koennen
  local function add(t) if has(t, k) then T[#T + 1] = t end end
  for _, r in ipairs(b.eqs) do for _, t in ipairs(r) do add(E.new(t.den)) end end
  for _, d in ipairs(c.conditions) do add(d.t) end
  if c.kind == "none" then return end
  local roots = {}
  for _, q in ipairs(b.cons) do
    local r = along(q, c, n).row
    if #c.basis == 1 and not r[1]:iszero() then
      add(r[1])
      roots[#roots + 1] = -r[2] / r[1]
    else add(r[#r]) end
  end
  for i = 1, #roots do for j = 1, i - 1 do add(roots[i] - roots[j]) end end
end
local function substituted(b, k, t)        -- nil: fuer diesen Wert nicht definiert
  local ok, r = pcall(function()
    local N = { eqs = {}, cons = {} }
    local function sub(r) local s = {} for j, v in ipairs(r) do s[j] = E.subst(v, { [k] = t }) end return s end
    for i, r in ipairs(b.eqs) do N.eqs[i] = sub(r) end
    for i, q in ipairs(b.cons) do N.cons[i] = { row = sub(q.row), strict = q.strict, other = q.other } end
    return N
  end)
  if ok then return r end
  if type(r) ~= "table" then error(r, 0) end
end
local function specialized(L, k, t, n)     -- Formeln an der Stelle k = t; nil, wenn sie dort zerfallen
  local ok, r = pcall(function()
    local out = {}
    for i, R in ipairs(L) do
      local function sub(v) return v and E.subst(v, { [k] = t }) end
      local N = { x = {}, basis = {}, lo = sub(R.lo), hi = sub(R.hi), clo = R.clo, chi = R.chi }
      for j, v in ipairs(R.x) do N.x[j] = sub(v) end
      for b, d in ipairs(R.basis) do N.basis[b] = {} for j, v in ipairs(d) do N.basis[b][j] = sub(v) end end
      if N.lo and N.hi and sign(N.hi - N.lo) <= 0 then return nil end
      out[i] = N
    end
    return collect(out, n)
  end)
  if ok and r and #r == #L then return r end
  if not ok and type(r) ~= "table" then error(r, 0) end
end
local function plain(Bs, n)                -- ohne Parameter
  local L = {}
  for _, b in ipairs(Bs) do for _, c in ipairs(cases(b, n)) do L[#L + 1] = solution(b, c, n) end end
  return collect(L, n)
end
local function oneparameter(Bs, n, k, o)
  local G, T = {}, {}
  for i, b in ipairs(Bs) do
    G[i] = generic(cases(b, n))
    critical(T, b, G[i], n, k)
  end
  local positive = false
  for _, v in ipairs(o.positive or {}) do positive = positive or v == k end
  if positive then T[#T + 1] = E.var(k) end
  local P = U.points(T, k, {})
  for _, p in ipairs(P) do if not p.t then fail("die Fälle für " .. k .. " sind nicht genau lösbar") end end
  local cells = {}
  for i = 0, #P do
    if i > 0 and not (positive and P[i].v <= 1e-12) then
      local L = {}
      for _, b in ipairs(Bs) do L[#L + 1] = substituted(b, k, P[i].t) end
      cells[#cells + 1] = { point = P[i], solutions = plain(L, n) }
    end
    if not (positive and (not P[i] or P[i].v < -1e-12)) then
      local m = U.between(P[i] and P[i].v, P[i + 1] and P[i + 1].v)
      local env, L = { [k] = m.x or E.value(m.t) }, {}
      for j, b in ipairs(Bs) do L[#L + 1] = solution(b, G[j], n, env) end
      cells[#cells + 1] = { a = P[i], b = P[i + 1], solutions = collect(L, n, env) }
    end
  end
  for _, c in ipairs(cells) do c.key = keys(c.solutions) end
  for i, c in ipairs(cells) do             -- gilt eine Nachbarformel auch an der Stelle selbst?
    if c.point then
      for _, d in ipairs { cells[i - 1] or false, cells[i + 1] or false } do
        local L = d and specialized(d.solutions, k, c.point.t, n)
        if L and keys(L) == c.key then c.key, c.solutions = d.key, d.solutions break end
      end
    end
  end
  local out, index = {}, {}
  local i = 1
  while i <= #cells do
    local j = i
    while cells[j + 1] and cells[j + 1].key == cells[i].key do j = j + 1 end
    local a, b = cells[i], cells[j]
    local s = { a = a.point or a.a, ca = a.point ~= nil, b = b.point or b.b, cb = b.point ~= nil }
    local c = index[a.key]
    if not c then
      c = { set = {}, solutions = a.solutions }
      index[a.key] = c
      out[#out + 1] = c
    end
    c.set[#c.set + 1] = s
    i = j + 1
  end
  for j, c in ipairs(out) do if #c.solutions == 0 and j < #out then table.remove(out, j) out[#out + 1] = c break end end
  return out
end

------------------------------------------------------------------------
-- Mehrere Parameter: jede Loesung mit ihren Bedingungen
------------------------------------------------------------------------
local function letters(names, P)
  local used, L = {}, {}
  for _, T in ipairs { names, P } do for _, v in ipairs(T) do used[v] = true end end
  for _, v in ipairs { "t", "s", "r", "u", "v", "w", "p", "q" } do if not used[v] then L[#L + 1] = v end end
  return L
end
local function severalparameters(Bs, n, free)
  local out = {}
  for _, b in ipairs(Bs) do for _, c in ipairs(cases(b, n)) do
    if c.kind ~= "none" then
      local C, seen, good = {}, {}, true
      local env = {}
      for _, d in ipairs(c.conditions) do C[#C + 1] = d if d.rel == "==" then env[E.text(d.left)] = d.right end end
      for _, q in ipairs(b.cons) do
        local r = along(q, c, n).row
        local t = r[#r]
        for i = 1, #r - 1 do t = t + r[i] * E.var(free[i]) end
        if next(env) then t = E.subst(t, env) end
        if #E.symbols(t) == 0 then good = good and met(q, sign(t))
        else
          local s = E.text(t)
          local old = seen[s]
          if not old then
            old = { t = t, rel = q.other and "~=" or q.strict and ">" or ">=" }
            seen[s] = old
            C[#C + 1] = old
          elseif q.strict then old.rel = ">" end
        end
      end
      if good then out[#out + 1] = { x = c.x, basis = c.basis, conditions = C } end
    end
  end end
  return out
end

------------------------------------------------------------------------
-- Schnittstelle
------------------------------------------------------------------------
function B.applies(eqs, names, o)
  local function inside(t)
    for _, p in ipairs { t.num, t.den } do for _, v in ipairs(p:vars()) do
      local k = kernel[v]
      if k and k.fn == "abs" then for _, x in ipairs(names) do if has(k.a, x) then return true end end end
    end end
    return false
  end
  return protect(function() for _, s in ipairs(eqs) do if inside((select(3, S.read(s, o)))) then return true end end return false end) or false
end
local parameters
function B.hasparameters(eqs, names, o) return protect(function() return #parameters(branches(eqs, names, o)) > 0 end) or false end
function parameters(Bs)
  local seen, P = {}, {}
  local function scan(r) for _, t in ipairs(r) do for _, v in ipairs(E.symbols(t)) do if not seen[v] then seen[v] = true P[#P + 1] = v end end end end
  for _, b in ipairs(Bs) do
    for _, r in ipairs(b.eqs) do scan(r) end
    for _, q in ipairs(b.cons) do scan(q.row) end
  end
  table.sort(P)
  return P
end
local function solve(Bs, names, o, P)
  local n = #names
  local L = { letters = letters(names, P) }
  if #P == 0 then L.cases = { { solutions = plain(Bs, n) } }
  elseif #P == 1 then L.parameter, L.cases = P[1], oneparameter(Bs, n, P[1], o)
  else L.list = severalparameters(Bs, n, L.letters) end
  return L
end
function B.solve(eqs, names, o)
  o = o or {}
  return protect(function()
    local Bs = branches(eqs, names, o)
    return solve(Bs, names, o, parameters(Bs))
  end)
end

------------------------------------------------------------------------
-- Formeln
------------------------------------------------------------------------
local function vectortex(R, names, free, o)
  local T = {}
  for j, v in ipairs(names) do
    local t = R.x[j]
    for b, d in ipairs(R.basis) do t = t + d[j] * E.var(free[b]) end
    T[j] = E.tex(E.var(v), o) .. "=" .. E.tex(t, o)
  end
  return table.concat(T, o.logic and "\\;\\land\\;" or ",\\; ")
end
local function solutiontex(R, names, free, o)
  if #names == 1 and #R.basis == 1 then    -- eine Unbekannte: gleich als Bereich
    return U.settex({ { a = R.lo and { t = R.lo }, ca = R.clo, b = R.hi and { t = R.hi }, cb = R.chi } }, E.tex(E.var(names[1]), o), setmetatable({ form = "" }, { __index = o }))
  end
  local s = vectortex(R, names, free, o)
  local with
  if R.lo or R.hi then
    with = U.settex({ { a = R.lo and { t = R.lo }, ca = R.clo, b = R.hi and { t = R.hi }, cb = R.chi } }, E.tex(E.var(free[1]), o), setmetatable({ form = "" }, { __index = o }))
  elseif R.conditions and #R.conditions > 0 then
    local C = {}
    for i, q in ipairs(R.conditions) do
      local t = q.row[#q.row]
      for b = 1, #q.row - 1 do t = t + q.row[b] * E.var(free[b]) end
      C[i] = { t = t, rel = q.strict and ">" or ">=" }
    end
    with = E.conditiontex(C, o)
  end
  return s .. (with and "\\;" .. say(o, "mit", "with") .. "\\; " .. with or "")
end
local function listtex(L, names, free, o)
  if #L == 0 then return say(o, "keine Lösung", "no solution") end
  local T = {}
  for i, R in ipairs(L) do T[i] = solutiontex(R, names, free, o) if o.logic and #L > 1 and #names > 1 then T[i] = "\\left(" .. T[i] .. "\\right)" end end
  local long = #T > 2
  for _, R in ipairs(L) do long = long or #T > 1 and #R.basis > 0 end
  local word = o.logic and "\\lor" or say(o, "oder", "or")
  if long then return "\\begin{array}{@{}l@{}}" .. table.concat(T, "\\;" .. word .. "\\\\") .. "\\end{array}" end
  return table.concat(T, "\\;" .. word .. "\\;")
end
function B.tex(L, names, o)
  o = o or {}
  if L.list then
    if #L.list == 0 then return say(o, "keine Lösung", "no solution") end
    local T = {}
    for i, R in ipairs(L.list) do
      local s = E.conditiontex(R.conditions, o)
      T[i] = vectortex(R, names, L.letters, o) .. " & " .. (s == "" and say(o, "immer", "always") or say(o, "falls ", "if ") .. s)
    end
    return "\\left\\{\\begin{array}{@{}l@{\\quad}l@{}}" .. table.concat(T, "\\\\[2pt]") .. "\\end{array}\\right."
  end
  local C = L.cases
  local function whole(c) return not c.set or #c.set == 1 and not c.set[1].a and not c.set[1].b end
  if #C == 1 and whole(C[1]) then return listtex(C[1].solutions, names, L.letters, o) end
  local T = {}
  for i, c in ipairs(C) do
    T[i] = listtex(c.solutions, names, L.letters, o) .. " & " .. say(o, "für ", "for ") .. U.settex(c.set, E.tex(E.var(L.parameter), o), setmetatable({ form = "" }, { __index = o }))
  end
  return "\\left\\{\\begin{array}{@{}l@{\\quad}l@{}}" .. table.concat(T, "\\\\[2pt]") .. "\\end{array}\\right."
end
local function shown(C, o)
  local T = {}
  for i, c in ipairs(C) do T[i] = E.conditiontex({ c }, o) end
  return table.concat(T, "\\;\\land\\;")
end
function B.steps(eqs, names, o)            -- Zeilen fuer hhgym-cas-steps, ohne das Ergebnis
  o = setmetatable({ logic = true }, { __index = o or {} })
  return protect(function()
    local Bs = branches(eqs, names, o)
    local P = parameters(Bs)
    local w = St.lines()
    local roman = { "I", "II", "III", "IV", "V", "VI" }
    local function label(i) return #eqs > 1 and "\\mathrm{" .. (roman[i] or i) .. "}\\colon" or nil end
    local C = require("hhgym-cas-calculus")
    for i, s in ipairs(eqs) do
      local sides = U.relations(s)
      w.put(C.inputtex(sides[1], o) .. "=" .. C.inputtex(sides[2] or "0", o), nil, label(i))
    end
    for i, b in ipairs(Bs) do
      w.comment(St.word(o, i .. ". Fall: $", "Case " .. i .. ": $") .. shown(b.shown, o) .. "$")
      for j, r in ipairs(b.eqs) do
        local t = E.new(0)
        for m, v in ipairs(names) do t = t + r[m] * E.var(v) end
        w.open()
        w.put(E.tex(t, o) .. "=" .. E.tex(-r[#r], o), nil, label(j))
      end
      -- Loesung des Systems ohne die Bedingungen, dann mit ihnen
      if #P == 0 then
        local free = plain({ { eqs = b.eqs, cons = {} } }, #names)
        local good = plain({ b }, #names)
        w.put(listtex(#good > 0 and good or free, names, letters(names, P), o))
        if #free > 0 and #good == 0 then w.remark(say(o, "passt nicht zum Fall", "does not fit this case")) end
      else w.put(B.tex(solve({ b }, names, o, P), names, o)) end
    end
    return w.rows()
  end)
end
return B
