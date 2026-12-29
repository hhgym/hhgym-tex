-- hhgym-logic-predicates.lua -- Aussagen mit Quantoren: Texte (Bibliothek predicates)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- negation(q), formula(q): Mathematik ohne $; holds(q): "1" | "0" | "-1"
-- valid(q): Schluss "A, B \vdash C": "1" gilt | "0" Gegenbeispiel | "-2" offen | "-1" Fehler
-- countermodel(q): Gegenbeispiel als Mathematik ohne $
-- P.describe(f, sprache): Aussehen einer Matrix in Worten; f(rel, n) wertet die Aussage aus
local P = {}
local K = require("hhgym-base")
local Q = require("hhgym-logic-calc-predicates")
local W = require("hhgym-logic-calc-laws")
local M = require("hhgym-logic")
local warn = M.warn

local laws = {
  de = { forall = "Allaussage verneinen", exists = "Existenzaussage verneinen", cmp = "Vergleich umkehren", unique = "genau ein ausschreiben" },
  en = { forall = "negate the universal quantifier", exists = "negate the existential quantifier", cmp = "reverse the comparison", unique = "write out exactly one" },
}
function P.parse(s)
  local a, err = Q.parse(s)
  if not a then warn("Aussage '" .. s .. "': " .. err) end
  return a
end
function P.formula(q)
  M.options(q, true)
  local a = P.parse(q.expr)
  return a and Q.tex(a) or "\\text{??}"
end
function P.negation(q)
  local m = M.options(q, true)
  local a = P.parse(q.expr)
  if not a then return "\\text{??}" end
  local T = Q.negation(a)
  local start = Q.tex({ op = "not", a })
  if not K.bool(m.steps, false) then return #T > 0 and Q.tex(T[#T].ast) or start end
  local own, all = laws[q.language] or laws.en, W.names[q.language] or W.names.en
  local R = {}
  for i, s in ipairs(T) do R[i] = { tex = Q.tex(s.ast), text = own[s.law] or all[s.law] or "" } end
  return M.chain(q, m, start, R, nil, nil, "logic")
end

-- Bereich: Namen der Elemente
function P.domain(m)
  local D = M.list(m.domain)
  if #D == 0 then D = { "a", "b", "c", "d", "e" } end
  if type(m.domains) == "string" then      -- eigene Bereiche: domains={g={Buch,Ball}, t={Mo,Di}}
    D.of = {}
    for k, v in pairs(K.parse(m.domains).map) do
      D.of[k] = M.list(v == true and "" or v)
      if #D.of[k] == 0 then warn("domains: " .. k .. " braucht Elemente"); D.of[k] = nil end
    end
  end
  return D
end
-- "(a,b), (c,c)" oder "a, b" -> Menge der Tupel als Text; nil nach einer Meldung
local function tuples(v, D)
  local T = {}
  local _, index = Q.universe(D)
  for _, e in ipairs(M.list(v)) do
    local N = {}
    for _, x in ipairs(K.splittop(e:match("^%((.*)%)$") or e)) do
      x = K.trim(x)
      if not index[x] then warn("'" .. x .. "' ist kein Element des Bereichs") return end
      N[#N + 1] = index[x]
    end
    T[table.concat(N, ",")] = N
  end
  return T
end
P.tuples = tuples
function P.holds(q)
  local m = M.options(q, true)
  local a = P.parse(q.expr)
  if not a then return "-1" end
  local D, rel = P.domain(m), {}
  local given = type(m.relations) == "string" and K.parse(m.relations).map or {}
  if type(m.fill) == "string" then
    for _, x in ipairs(Q.atoms(a)) do if not given[x.name] then given[x.name] = m.fill end end
  end
  for name, v in pairs(given) do
    local T = tuples(v == true and "" or v, D)
    if not T then return "-1" end
    rel[name] = function(...) return T[table.concat({ ... }, ",")] ~= nil end
  end
  local r, err = Q.holds(a, D, rel)
  if r == nil then warn("Aussage '" .. q.expr .. "': " .. err) return "-1" end
  return r and "1" or "0"
end

-- Schluss "A, B \vdash C"; ohne \vdash: gilt die Aussage immer?
function P.search(s, most)
  local i, j = s:find("\\vdash%f[%A]")
  if not i then i, j = s:find("⊢", 1, true) end
  if not i then i, j = s:find("|-", 1, true) end
  local left, right = {}, P.parse(K.trim(i and s:sub(j + 1) or s))
  if not right then return nil, "" end
  -- Kommas nach einem Quantor (\forall x, x \neq y: ..) trennen keine Aussagen
  local part
  for _, e in ipairs(i and K.splittop(s:sub(1, i - 1)) or {}) do
    part = part and part .. "," .. e or e
    if Q.parse(part) then left[#left + 1] = Q.parse(part); part = nil end
  end
  if part and K.trim(part) ~= "" then P.parse(part) return nil, "" end
  return Q.countermodel(left, right, most)
end
local function limit(m)
  local n = tonumber(m.max)
  if m.max and (not n or n < 1 or n > 8) then warn("max: 1 bis 8 Elemente") return end
  return n and math.floor(n)
end
function P.valid(q)
  local M, sure, n = P.search(q.expr, limit(M.options(q, true)))
  if M then return "0" end
  if type(sure) == "string" then if sure ~= "" then warn("Schluss '" .. q.expr .. "': " .. sure) end return "-1" end
  if sure then return "1" end
  warn("Schluss '" .. q.expr .. "': kein Gegenbeispiel mit hoechstens " .. n .. " Elementen, aber kein Beweis")
  return "-2"
end
function P.countermodel(q)
  local m = M.options(q, true)
  local C, sure, n = P.search(q.expr, limit(m))
  if not C then
    if type(sure) == "string" then if sure ~= "" then warn("Schluss '" .. q.expr .. "': " .. sure) end return "\\text{??}" end
    return sure and "\\text{\\logicnone}" or "\\text{\\logicnonewithin{" .. n .. "}}"
  end
  local E, T = M.list(m.domain), {}
  for i = 1, C.n do T[i] = E[i] or tostring(i); E[i] = T[i] end
  local R = { "D=\\{" .. table.concat(T, ",") .. "\\}" }
  for _, c in ipairs(C.constants) do R[#R + 1] = c .. "=" .. E[C.at[c]] end
  for _, s in ipairs(C.sets) do
    local X = {}
    for i, t in ipairs(s) do
      local Y = {}
      for k, x in ipairs(t) do Y[k] = E[x] end
      X[i] = s.arity == 1 and Y[1] or "(" .. table.concat(Y, ",") .. ")"
    end
    if s.arity == 0 then R[#R + 1] = s.name .. "=" .. (#s > 0 and 1 or 0)
    else R[#R + 1] = s.name .. "=" .. (#X > 0 and "\\{" .. table.concat(X, ",") .. "\\}" or "\\emptyset") end
  end
  return table.concat(R, ",\\;")
end

------------------------------------------------------------------------
-- Beschreibung: Vergleich mit bekannten Aussagen auf kleinen Bereichen
------------------------------------------------------------------------
-- c = Spalte, r = Zeile
local catalog = {
  { "\\forall c \\exists r: H(c,r)", "keine Spalte leer", "no column empty" },
  { "\\forall r \\exists c: H(c,r)", "keine Zeile leer", "no row empty" },
  { "\\exists c \\forall r: H(c,r)", "eine Spalte voll", "one column full" },
  { "\\exists r \\forall c: H(c,r)", "eine Zeile voll", "one row full" },
  { "\\forall c \\forall r: H(c,r)", "alle Felder voll", "all cells full" },
  { "\\exists c \\exists r: H(c,r)", "ein Feld voll", "one cell full" },
  { "\\exists c: H(c,c)", "ein Feld der Diagonale voll", "one diagonal cell full" },
  { "\\forall c: H(c,c)", "Diagonale voll", "diagonal full" },
  { "\\exists c \\exists r \\neq c: H(c,r)", "ein Feld neben der Diagonale voll", "one cell off the diagonal full" },
  { "\\forall c \\forall r \\neq c: H(c,r)", "alles neben der Diagonale voll", "everything off the diagonal full" },
  { "\\forall c \\exists r \\neq c: H(c,r)", "jede Spalte neben der Diagonale besetzt", "an off-diagonal cell in every column" },
  { "\\forall r \\exists c \\neq r: H(c,r)", "jede Zeile neben der Diagonale besetzt", "an off-diagonal cell in every row" },
  { "\\exists c \\forall r \\neq c: H(c,r)", "eine Spalte neben der Diagonale voll", "one column full off the diagonal" },
  { "\\exists r \\forall c \\neq r: H(c,r)", "eine Zeile neben der Diagonale voll", "one row full off the diagonal" },
  { "\\forall c \\exists r: \\neg H(c,r)", "keine Spalte voll", "no column full" },
  { "\\forall r \\exists c: \\neg H(c,r)", "keine Zeile voll", "no row full" },
  { "\\exists c \\forall r: \\neg H(c,r)", "eine Spalte leer", "one column empty" },
  { "\\exists r \\forall c: \\neg H(c,r)", "eine Zeile leer", "one row empty" },
  { "\\forall c \\forall r: \\neg H(c,r)", "alle Felder leer", "all cells empty" },
  { "\\exists c \\exists r: \\neg H(c,r)", "ein Feld leer", "one cell empty" },
  { "\\exists c: \\neg H(c,c)", "ein Feld der Diagonale leer", "one diagonal cell empty" },
  { "\\forall c: \\neg H(c,c)", "Diagonale leer", "diagonal empty" },
  { "\\forall c \\forall r \\neq c: \\neg H(c,r)", "alles neben der Diagonale leer", "everything off the diagonal empty" },
  { "\\exists c \\exists r \\neq c: \\neg H(c,r)", "ein Feld neben der Diagonale leer", "one cell off the diagonal empty" },
  { "\\forall c \\forall r: (H(c,r) \\to H(r,c))", "symmetrisch zur Diagonale", "symmetric about the diagonal" },
  { "(\\forall c \\exists r: H(c,r)) \\land (\\forall r \\exists c: H(c,r))", "keine Spalte und keine Zeile leer", "no column and no row empty" },
  { "\\forall c \\exists r \\exists q \\neq r: (H(c,r) \\land H(c,q))", "jede Spalte mindestens zweimal besetzt", "at least two cells in every column" },
  { "\\forall r \\exists c \\exists d \\neq c: (H(c,r) \\land H(d,r))", "jede Zeile mindestens zweimal besetzt", "at least two cells in every row" },
  { "\\exists c \\exists r \\exists q \\neq r: (H(c,r) \\land H(c,q))", "eine Spalte mindestens zweimal besetzt", "at least two cells in one column" },
  { "\\exists r \\exists c \\exists d \\neq c: (H(c,r) \\land H(d,r))", "eine Zeile mindestens zweimal besetzt", "at least two cells in one row" },
  { "\\forall c \\forall r \\forall q \\neq r: \\neg (H(c,r) \\land H(c,q))", "jede Spalte höchstens einmal besetzt", "at most one cell in every column" },
  { "\\forall r \\forall c \\forall d \\neq c: \\neg (H(c,r) \\land H(d,r))", "jede Zeile höchstens einmal besetzt", "at most one cell in every row" },
  { "\\forall c \\exists r: (H(c,r) \\land \\forall q \\neq r: \\neg H(c,q))", "jede Spalte genau einmal besetzt", "exactly one cell in every column" },
  { "\\forall r \\exists c: (H(c,r) \\land \\forall d \\neq c: \\neg H(d,r))", "jede Zeile genau einmal besetzt", "exactly one cell in every row" },
  { "\\forall c \\exists r: (H(c,r) \\land \\forall d \\neq c: \\neg H(d,r))", "in jeder Spalte ein Feld, das in seiner Zeile allein ist", "in every column a cell that is alone in its row" },
  { "\\forall r \\exists c: (H(c,r) \\land \\forall q \\neq r: \\neg H(c,q))", "in jeder Zeile ein Feld, das in seiner Spalte allein ist", "in every row a cell that is alone in its column" },
  { "\\forall c \\forall d \\exists r: (H(c,r) \\land H(d,r))", "je zwei Spalten in einer gemeinsamen Zeile besetzt", "any two columns filled in a common row" },
  { "\\forall r \\forall q \\exists c: (H(c,r) \\land H(c,q))", "je zwei Zeilen in einer gemeinsamen Spalte besetzt", "any two rows filled in a common column" },
  { "\\forall c \\forall r \\forall q: ((H(c,r) \\land H(r,q)) \\to H(c,q))", "transitive Beziehung", "transitive relation" },
  { "\\top", "beliebig", "arbitrary" },
}
P.catalog = catalog
-- Pruefmatrizen: alle mit n = 2 und 3, dazu zufaellige mit n = 5
local samples
local function models()
  if samples then return samples end
  samples = {}
  for n = 2, 3 do
    for c = 0, (1 << (n * n)) - 1 do samples[#samples + 1] = { n = n, function(i, j) return (c >> ((i - 1) * n + j - 1)) & 1 == 1 end } end
  end
  local rnd = Q.random(5)
  for k = 1, 150 do
    local t = {}
    for i = 1, 25 do t[i] = rnd(10) <= 1 + k % 9 end
    samples[#samples + 1] = { n = 5, function(i, j) return t[(i - 1) * 5 + j] end }
  end
  return samples
end
local range = { {}, { "1", "2" }, { "1", "2", "3" }, {}, { "1", "2", "3", "4", "5" } }
function P.describe(f, language)
  local S, V = models(), {}
  for i, s in ipairs(S) do V[i] = f(s[1], range[s.n]); if V[i] == nil then return nil end end
  for _, e in ipairs(catalog) do
    e.ast = e.ast or Q.parse(e[1])
    local same = true
    for i, s in ipairs(S) do
      if Q.holds(e.ast, range[s.n], { H = s[1] }) ~= V[i] then same = false break end
    end
    if same then return language == "de" and e[2] or e[3] end
  end
end

-- Drei und vier Stellen: c Spalte, r Zeile, l Matrix (Blockspalte), b Blockzeile.
-- outer/inner: Quantor ueber eine Achse; union/meet: Matrizen uebereinandergelegt/gemeinsame Felder
local layered = { [3] = {
  { "\\forall c \\exists l \\forall r: H(c,r,l)", "jede Spalte ist in einer Matrix voll", "every column is full in one matrix" },
  { "\\forall r \\exists l \\forall c: H(c,r,l)", "jede Zeile ist in einer Matrix voll", "every row is full in one matrix" },
  { "\\exists c \\forall l \\exists r: H(c,r,l)", "eine Spalte ist in keiner Matrix leer", "one column is empty in no matrix" },
  { "\\exists r \\forall l \\exists c: H(c,r,l)", "eine Zeile ist in keiner Matrix leer", "one row is empty in no matrix" },
}, [4] = {
  { "\\exists c \\forall b \\forall r \\exists l: H(c,r,l,b)", "eine Spalte, in jeder Blockzeile übereinandergelegt voll", "one column, full in every block row when laid on top" },
  { "\\exists r \\forall b \\forall c \\exists l: H(c,r,l,b)", "eine Zeile, in jeder Blockzeile übereinandergelegt voll", "one row, full in every block row when laid on top" },
  { "\\exists c \\forall b \\exists r \\exists l: H(c,r,l,b)", "eine Spalte, in keiner Blockzeile ganz leer", "one column, completely empty in no block row" },
  { "\\exists r \\forall b \\exists c \\exists l: H(c,r,l,b)", "eine Zeile, in keiner Blockzeile ganz leer", "one row, completely empty in no block row" },
} }
local ways = {
  { "all", nil, "in jeder Matrix: ", "in every matrix: " },
  { "any", nil, "in einer Matrix: ", "in one matrix: " },
  { "union", nil, "übereinandergelegt: ", "laid on top of each other: " },
  { "meet", nil, "gemeinsame Felder aller Matrizen: ", "common cells of all matrices: " },
}
for _, x in ipairs({ { "b", "Blockzeile", "block row" }, { "l", "Blockspalte", "block column" } }) do
  for _, w in ipairs({ { "any", "all", "in jeder %s eine Matrix: ", "in every %s one matrix: " },
    { "all", "any", "in einer %s jede Matrix: ", "every matrix in one %s: " },
    { "union", "all", "jede %s übereinandergelegt: ", "every %s laid on top: " }, { "union", "any", "eine %s übereinandergelegt: ", "one %s laid on top: " },
    { "meet", "all", "gemeinsame Felder jeder %s: ", "common cells of every %s: " }, { "meet", "any", "gemeinsame Felder einer %s: ", "common cells of one %s: " } }) do
    ways[#ways + 1] = { w[1], w[2], w[3]:format(x[2]), w[4]:format(x[3]), axis = x[1] }
  end
end
-- a: Aussage, order[k] = Stelle des Praedikats auf Achse k (Spalte, Zeile, Matrix, Blockzeile)
function P.describemany(a, order, language)
  local n = #order
  local kind = {}                    -- Variable -> 1 (Spalte oder Zeile), 3, 4
  for _, x in ipairs(Q.atoms(a)) do
    for k = 1, n do
      local v, w = x.args[order[k]], k < 3 and 1 or k
      if kind[v] and kind[v] ~= w then return end
      kind[v] = w
    end
  end
  local free
  local function check(x, bound)     -- nur Vergleiche innerhalb einer Achse, keine festen Elemente
    if x.op == "cmp" then if not kind[x[1]] or kind[x[1]] ~= kind[x[2]] or not bound[x[1]] or not bound[x[2]] then free = true end return end
    if x.op == "atom" then for _, v in ipairs(x.args) do if not bound[v] then free = true end end return end
    local b = bound
    if x.v then b = setmetatable({ [x.v] = true }, { __index = bound }); if x.cond then check(x.cond, b) end end
    for i = 1, 2 do if x[i] then check(x[i], b) end end
  end
  check(a, {})
  if free then return end
  -- Pruefbelegungen: s.f(c, r, l, b)
  local names = { { "1", "2", "3" }, nil, { "l1", "l2", "l3" }, { "b1", "b2", "b3" } }
  local rnd, T = Q.random(3), {}
  for i = 1, n == 3 and 330 or 260 do
    local s = i % 5 == 0 and 3 or 2
    local L, B = i % 7 == 0 and 3 or 2, n == 4 and 2 or 1
    if n == 3 and i <= 70 then s, L = 2, 2 end
    local t, dense = {}, 1 + i % 9
    for j = 1, s * s * L * B do t[j] = rnd(10) <= dense end
    local D = { of = {} }
    for j = 1, s do D[j] = names[1][j] end
    local U3, U4 = {}, {}
    for j = 1, L do U3[j] = names[3][j] end
    for j = 1, B do U4[j] = names[4][j] end
    for v, w in pairs(kind) do if w == 3 then D.of[v] = U3 elseif w == 4 then D.of[v] = U4 end end
    local _, index = Q.universe(D)
    local at = {}
    for j = 1, L do if index[U3[j]] then at[index[U3[j]]] = j end end
    for j = 1, B do if index[U4[j]] then at[index[U4[j]]] = j end end
    local S = { s = s, L = L, B = B, D = D, cache = {} }
    function S.f(c, r, l, b) return t[(((c - 1) * s + r - 1) * L + l - 1) * B + (b or 1)] end
    S.v = Q.holds(a, D, setmetatable({}, { __index = function() return function(...)
      local x = { ... }
      return S.f(x[order[1]], x[order[2]], at[x[order[3]]], n == 4 and at[x[order[4]]] or 1)
    end end }))
    if S.v == nil then return end
    T[i] = S
  end
  local function agree(f) for _, S in ipairs(T) do if f(S) ~= S.v then return false end end return true end
  local de = language == "de"
  for _, e in ipairs(layered[n]) do
    e.ast = e.ast or Q.parse(e[1])
    if agree(function(S)      -- Bereich: Zeilen, dann Blockzeilen b, dann Matrizen l
      local D = { of = { l = { table.unpack(names[3], 1, S.L) }, b = { table.unpack(names[4], 1, S.B) } }, table.unpack(names[1], 1, S.s) }
      return Q.holds(e.ast, D, { H = function(c, r, l, b) return S.f(c, r, l - S.s - S.B, b and b - S.s) end })
    end) then return de and e[2] or e[3] end
  end
  -- Bekannte Aussage e ueber die Matrizen l1..l2, b1..b2: einzeln, vereinigt oder geschnitten
  local function slice(S, i, e, how, l1, l2, b1, b2)
    local id = i .. how .. l1 .. l2 .. b1 .. b2
    if S.cache[id] == nil then
      S.cache[id] = Q.holds(e.ast, range[S.s], { H = function(c, r)
        for l = l1, l2 do for b = b1, b2 do
          if S.f(c, r, l, b) ~= (how == "meet") then return how ~= "meet" end
        end end
        return how == "meet"
      end })
    end
    return S.cache[id]
  end
  local function part(S, i, e, how, l1, l2, b1, b2)
    if how == "union" or how == "meet" then return slice(S, i, e, how, l1, l2, b1, b2) end
    for l = l1, l2 do for b = b1, b2 do
      if slice(S, i, e, "union", l, l, b, b) ~= (how == "all") then return how ~= "all" end
    end end
    return how == "all"
  end
  for _, w in ipairs(ways) do
    if n == 4 or not w.axis then
      for i, e in ipairs(catalog) do
        e.ast = e.ast or Q.parse(e[1])
        if agree(function(S)
          if not w.axis then return part(S, i, e, w[1], 1, S.L, 1, S.B) end
          for j = 1, w.axis == "b" and S.B or S.L do
            local x
            if w.axis == "b" then x = part(S, i, e, w[1], 1, S.L, j, j) else x = part(S, i, e, w[1], j, j, 1, S.B) end
            if x ~= (w[2] == "all") then return w[2] ~= "all" end
          end
          return w[2] == "all"
        end) then
          local s = de and e[2] or e[3]
          local whole = e[3] == "one cell full" or e[3] == "all cells full" or e[3] == "one cell empty" or e[3] == "all cells empty" or e[3] == "arbitrary"
          return whole and not w.axis and (e[3] == "arbitrary" or w[1] == (e[3]:sub(1, 3) == "all" and "all" or "any")) and s or (de and w[3] or w[4]) .. s
        end
      end
    end
  end
end

return P
