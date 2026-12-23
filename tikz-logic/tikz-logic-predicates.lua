-- tikz-logic-predicates.lua -- Aussagen mit Quantoren: Texte (Bibliothek predicates)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- negation(q), formula(q): Mathematik ohne $; holds(q): "1" | "0" | "-1"
-- P.describe(f, sprache): Aussehen einer Matrix in Worten; f(rel, n) wertet die Aussage aus
local P = {}
local K = require("hhgym-base")
local Q = require("hhgym-predicates")
local W = require("hhgym-laws")
local M = require("tikz-logic")
local warn = M.warn

local laws = {
  de = { forall = "Allaussage verneinen", exists = "Existenzaussage verneinen", cmp = "Vergleich umkehren" },
  en = { forall = "negate the universal quantifier", exists = "negate the existential quantifier", cmp = "reverse the comparison" },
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
  return D
end
-- "(a,b), (c,c)" oder "a, b" -> Menge der Tupel als Text; nil nach einer Meldung
local function tuples(v, D)
  local T, index = {}, {}
  for i, x in ipairs(D) do index[x] = i end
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

return P
