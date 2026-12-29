-- hhgym-logic-worksheet.lua -- Bibliothek worksheet: Aufgaben mit Loesungen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Die Befehle schreiben LaTeX-Text; die Bilder darin sind gewoehnliche Befehle des Pakets.
-- Neue Aufgabentypen: tasks.<name>(r, en, m, q) -> Text, Bild oder nil, Liste der Ergebnisse
-- (siehe hhgym-base-worksheet.lua). Alle Loesungen rechnet das Paket aus.
local K = require("hhgym-base")
local D = require("hhgym-base-draw")
local S = require("hhgym-cas-expr")
local W = require("hhgym-base-worksheet")
local laws = require("hhgym-logic-calc-laws").names
local M = require("hhgym-logic")
local P = require("hhgym-logic-predicates")
local N = require("hhgym-logic-sentences")
local warn = M.warn
local X = {}

------------------------------------------------------------------------
-- 1. Hilfen
------------------------------------------------------------------------
local function word(label, text, width) return { label = label, text = text, width = width } end
local function inline(s) return "$" .. s .. "$" end
local function letters(n) local T = {} for i = 1, n do T[i] = string.char(64 + i) end return T end
-- Anfrage an den Kern mit denselben Einstellungen wie im Dokument
local function ask(q, T)
  T.prefix, T.symbols, T.notation, T.setnotation, T.implicit = "logic", q.symbols, q.notation, q.setnotation, q.implicit
  T.opts = T.opts or ""
  T.language = q.lang
  return T
end
local function tex(q, e) return M.formula(ask(q, { what = "plain", expr = e })) end
local function simple(q, e, opts) return M.formula(ask(q, { what = "simple", expr = e, opts = opts })) end
local function codes(e, names)
  local a, err = S.parse(e, names, false)
  if not a then warn("Ausdruck '" .. e .. "': " .. err) return end
  return S.codes(a, #names)
end
-- haengt der Term wirklich von allen Variablen ab?
local function essential(t, n)
  for i = 0, n - 1 do
    local found
    for c = 0, (1 << n) - 1 do if t[c] ~= t[c ~ (1 << i)] then found = true break end end
    if not found then return false end
  end
  return true
end

-- zufaelliger Term: jede Variable mindestens einmal, size Verknuepfungen
local signs = { ["and"] = "\\land", ["or"] = "\\lor", imp = "\\to", iff = "\\leftrightarrow", xor = "\\oplus",
  nand = "\\uparrow", nor = "\\downarrow" }
local function term(r, names, size, ops, negations, any)
  local n = #names
  for _ = 1, 400 do
    local leaves = {}
    for i, x in ipairs(names) do leaves[i] = x end
    for i = n + 1, size + 1 do leaves[i] = r.pick(names) end
    r.shuffle(leaves)
    for i, x in ipairs(leaves) do if r.int(1, 100) <= negations then leaves[i] = "\\neg " .. x end end
    local T = {}
    for i, x in ipairs(leaves) do T[i] = { x, true } end
    local dull = false                      -- A und A, A oder nicht A
    while #T > 1 do
      local i = r.int(1, #T - 1)
      local function side(t) return t[2] and t[1] or "(" .. t[1] .. ")" end
      local s = side(T[i]) .. " " .. signs[r.pick(ops)] .. " " .. side(T[i + 1])
      dull = dull or T[i][1]:gsub("^\\neg ", "") == T[i + 1][1]:gsub("^\\neg ", "")
      local more = #T > 2 and r.int(1, 100) <= negations // 3
      T[i] = more and { "\\neg (" .. s .. ")", true } or { s, false }
      table.remove(T, i + 1)
    end
    local e = T[1][1]
    if any or not dull and essential(codes(e, names), n) then return e end
  end
  return table.concat(names, " \\land ")
end
X.term = term
local basic = { "and", "or", "and", "or", "imp" }
-- eigener Ausdruck (expr) oder ein zufaelliger mit case Variablen
local function expression(r, m, low, high, size, ops, any)
  if m.expr and m.expr ~= true then
    local e = K.stripbraces(m.expr)
    return e, M.variables({}, { e })
  end
  local n = tonumber(r.case) or r.int(low, high)
  if n < 1 or n > 6 then warn("case=" .. tostring(r.case) .. ": 1 bis 6 Variablen"); n = high end
  local names = letters(n)
  return term(r, names, math.max(n - 1, size or n), ops or basic, 30, any), names
end
local function rows(r, n, low, high)      -- zufaellige Zeilennummern
  local all = {}
  for i = 0, (1 << n) - 1 do all[#all + 1] = i end
  local L = r.some(all, r.int(low, high))
  table.sort(L)
  return "m(" .. table.concat(L, ",") .. ")"
end
local function vars(names) return "variables={" .. table.concat(names, ",") .. "}" end

local tasks = {}
------------------------------------------------------------------------
-- 2. Aussagenlogik
------------------------------------------------------------------------
function tasks.table(r, en, m, q)
  local e = expression(r, m, 2, 3)
  return (en and "Complete the truth table of $%s$." or "Fülle die Wahrheitstabelle zu $%s$ aus."):format(tex(q, e)),
    "\\logicTruthTable[steps,solution]{" .. e .. "}", {}
end
function tasks.gaps(r, en, m, q)
  local e = expression(r, m, 2, 3)
  return en and "Fill the gaps in the truth table." or "Ergänze die Lücken in der Wahrheitstabelle.",
    "\\logicTruthTable[steps,gaps,seed=" .. r.int(1, 9999) .. "]{" .. e .. "}", {}
end
function tasks.classify(r, en, m, q)
  local e
  if m.expr and m.expr ~= true then e = K.stripbraces(m.expr)
  else      -- alle drei Faelle gleich oft
    local want = ({ contradiction = "0", satisfiable = "1", tautology = "2" })[r.case] or tostring(r.int(0, 2))
    for _ = 1, 500 do
      e = term(r, letters(r.int(1, 2)), r.int(2, 3), { "and", "or", "imp", "iff" }, 35, true)
      if M.class(ask(q, { expr = e })) == want then break end
    end
  end
  local k = tonumber(M.class(ask(q, { expr = e }))) + 1
  local answer = (en and { "contradiction", "satisfiable, but not a tautology", "tautology" }
    or { "Widerspruch", "erfüllbar, aber keine Tautologie", "Tautologie" })[k] or "??"
  return (en and "Is $%s$ a tautology, a contradiction or neither?" or "Ist $%s$ eine Tautologie, ein Widerspruch oder keins von beiden?"):format(tex(q, e)),
    nil, { word(en and "Answer" or "Antwort", answer, "14em") }
end
-- gleichwertig oder nicht: bekannte Umformungen und typische Fehler
local pairs2 = {
  { "\\neg (A \\land B)", "\\neg A \\lor \\neg B" }, { "\\neg (A \\land B)", "\\neg A \\land \\neg B" },
  { "\\neg (A \\lor B)", "\\neg A \\land \\neg B" }, { "\\neg (A \\lor B)", "\\neg A \\lor \\neg B" },
  { "A \\to B", "\\neg A \\lor B" }, { "A \\to B", "B \\to A" }, { "A \\to B", "\\neg B \\to \\neg A" },
  { "A \\to B", "\\neg A \\to \\neg B" }, { "\\neg (A \\to B)", "A \\land \\neg B" }, { "\\neg (A \\to B)", "\\neg A \\to \\neg B" },
  { "A \\land (B \\lor C)", "(A \\land B) \\lor (A \\land C)" }, { "A \\land (B \\lor C)", "(A \\land B) \\lor C" },
  { "A \\lor (B \\land C)", "(A \\lor B) \\land (A \\lor C)" }, { "A \\to (B \\to C)", "(A \\land B) \\to C" },
  { "A \\to (B \\to C)", "(A \\to B) \\to C" }, { "A \\lor (A \\land B)", "A" }, { "A \\oplus B", "(A \\land \\neg B) \\lor (\\neg A \\land B)" },
  { "A \\leftrightarrow B", "(A \\to B) \\land (B \\to A)" }, { "A \\leftrightarrow B", "(A \\land B) \\lor \\neg (A \\lor B)" },
}
function tasks.equivalent(r, en, m, q)
  local e
  for _ = 1, 100 do
    e = r.pick(pairs2)
    local yes = M.same(ask(q, { left = e[1], right = e[2] })) == "1"
    if r.case == nil or (r.case == "true") == yes then break end
  end
  local yes = M.same(ask(q, { left = e[1], right = e[2] })) == "1"
  local answer = yes and (en and "yes" or "ja")
    or (en and "no, for example " or "nein, etwa bei ") .. M.counterexample(ask(q, { left = e[1], right = e[2] }))
  return (en and "Are $%s$ and $%s$ equivalent? If not, give a counterexample."
    or "Sind $%s$ und $%s$ gleichwertig? Gib sonst ein Gegenbeispiel an."):format(tex(q, e[1]), tex(q, e[2])),
    nil, { word(en and "Answer" or "Antwort", answer, "16em") }
end
function tasks.simplify(r, en, m, q)
  local e, s
  for _ = 1, 60 do
    e = expression(r, m, 2, 3, 4, { "and", "or" })
    s = simple(q, e)
    if (m.expr and m.expr ~= true) or #s < #tex(q, e) then break end
  end
  return (en and "Simplify $%s$ as far as possible." or "Vereinfache $%s$ so weit wie möglich."):format(tex(q, e)),
    nil, { word(en and "shortest form" or "kürzeste Form", inline(s), "10em") }
end
function tasks.normalform(r, en, m, q)
  local n = r.int(2, 3)
  local e, cnf = rows(r, n, 2, n == 2 and 3 or 4), r.case == "cnf" or r.case ~= "dnf" and r.int(1, 2) == 1
  local names = letters(n)
  local kind = en and (cnf and "conjunctive" or "disjunctive") or (cnf and "konjunktive" or "disjunktive")
  return (en and "Read the %s normal form of $f$ off the truth table." or "Lies aus der Wahrheitstabelle die %s Normalform von $f$ ab."):format(kind),
    "\\logicTruthTable[" .. vars(names) .. "]{" .. e .. "}",
    { word("$f$", inline(M.formula(ask(q, { what = "canonical", expr = e, opts = vars(names) .. (cnf and ",form=cnf" or "") }))), "20em") }
end
function tasks.karnaugh(r, en, m, q)
  local n = tonumber(r.case) or r.int(3, 4)
  if n < 2 or n > 6 then warn("case=" .. n .. ": 2 bis 6 Variablen"); n = 4 end
  local names = letters(n)
  local e = m.expr and m.expr ~= true and K.stripbraces(m.expr) or rows(r, n, (1 << n) // 3, (1 << n) * 5 // 8)
  local own = m.expr and m.expr ~= true
  local opts = own and "" or vars(names)
  local sol = { picture = true, word(en and "shortest form" or "kürzeste Form", inline(simple(q, e, opts)), "14em") }
  local f = own and tex(q, e) or "f"
  local list = e:match("^m%((.*)%)$")
  return own and (en and "Enter $%s$ in the Karnaugh map, mark the blocks and give the shortest form."
      or "Trage $%s$ in die Karnaugh-Tafel ein, markiere die Blöcke und gib die kürzeste Form an."):format(f)
    or (en and "The function $f$ has the value 1 in the rows %s of its truth table (counted from 0). Fill in the Karnaugh map, mark the blocks and give the shortest form."
      or "Die Funktion $f$ hat in den Zeilen %s ihrer Wahrheitstabelle den Wert 1 (gezählt ab 0). Fülle die Karnaugh-Tafel aus, markiere die Blöcke und gib die kürzeste Form an."):format((list or ""):gsub(",", ", ")),
    "\\logicKarnaugh[solution" .. (opts ~= "" and "," .. opts or "") .. "]{" .. e .. "}", sol
end
function tasks.circuit(r, en, m, q)
  local e = expression(r, m, 2, 3, 3, { "and", "or", "and", "or", "xor" })
  return (en and "Label the gates of the circuit for $%s$." or "Beschrifte die Gatter des Schaltnetzes zu $%s$."):format(tex(q, e)),
    "\\logicCircuit[solution]{" .. e .. "}", {}
end
function tasks.signals(r, en, m, q)
  local e, names = expression(r, m, 2, 3, 3, { "and", "or", "and", "or", "xor", "nand" })
  local L = {}
  for i, x in ipairs(names) do L[i] = x .. "=" .. r.int(0, 1) end
  local at = table.concat(L, ",")
  return (en and "Which value does the output have for $%s$? Also give the term of the circuit."
    or "Welchen Wert hat der Ausgang bei $%s$? Gib auch den Term zum Schaltnetz an."):format(at:gsub(",", ",\\ ")),
    "\\logicCircuit{" .. e .. "}",
    { word(en and "value" or "Wert", inline(M.value(ask(q, { left = at, expr = e, raw = true }))), "2em"), word("Term", inline(tex(q, e)), "12em") }
end
function tasks.tree(r, en, m, q)
  local e = expression(r, m, 2, 3, 3)
  return (en and "Complete the syntax tree of $%s$." or "Vervollständige den Syntaxbaum zu $%s$."):format(tex(q, e)),
    "\\logicSyntaxTree[solution]{" .. e .. "}", {}
end
-- Name des Gesetzes; 1, 2, 3 stehen fuer Variablen
local examples = {
  { "\\neg (1 \\land 2)", "\\neg 1 \\lor \\neg 2", "demorgan" }, { "\\neg (1 \\lor 2)", "\\neg 1 \\land \\neg 2", "demorgan" },
  { "1 \\land (2 \\lor 3)", "(1 \\land 2) \\lor (1 \\land 3)", "distributive" }, { "1 \\lor (2 \\land 3)", "(1 \\lor 2) \\land (1 \\lor 3)", "distributive" },
  { "1 \\lor (1 \\land 2)", "1", "absorption" }, { "1 \\land (1 \\lor 2)", "1", "absorption" },
  { "1 \\land 1", "1", "idempotent" }, { "1 \\lor 1", "1", "idempotent" }, { "\\neg \\neg 1", "1", "double" },
  { "1 \\land 2", "2 \\land 1", "commutative" }, { "(1 \\lor 2) \\lor 3", "1 \\lor (2 \\lor 3)", "associative" },
  { "1 \\to 2", "\\neg 2 \\to \\neg 1", "contraposition" }, { "1 \\to 2", "\\neg 1 \\lor 2", "imp" },
  { "1 \\lor \\neg 1", "\\top", "complement" }, { "1 \\land \\neg 1", "\\bot", "complement" },
}
X.examples = examples
function tasks.law(r, en, m, q)
  local e, V = r.pick(examples), r.some({ "A", "B", "C" }, 3)
  local function fill(s) return tex(q, (s:gsub("%d", function(i) return V[tonumber(i)] end))) end
  return (en and "Which law has been used? $%s \\equiv %s$" or "Welches Gesetz wurde benutzt? $%s \\equiv %s$"):format(fill(e[1]), fill(e[2])),
    nil, { word(en and "law" or "Gesetz", laws[en and "en" or "de"][e[3]], "10em") }
end
-- Schluesse: gueltige und typische Fehlschluesse
local arguments = {
  { "A \\to B, A", "B" }, { "A \\to B, B", "A" }, { "A \\to B, \\neg B", "\\neg A" }, { "A \\to B, \\neg A", "\\neg B" },
  { "A \\to B, B \\to C", "A \\to C" }, { "A \\to B, A \\to C", "B \\to C" }, { "A \\lor B, \\neg A", "B" }, { "A \\lor B, A", "\\neg B" },
  { "A \\lor B, A \\to C, B \\to C", "C" }, { "\\neg (A \\land B), A", "\\neg B" }, { "\\neg (A \\land B), \\neg A", "B" },
  { "A \\to B, \\neg A \\to C", "B \\lor C" }, { "A \\to B, C \\to B", "A \\to C" },
}
X.arguments = arguments
function tasks.inference(r, en, m, q)
  local e = r.pick(arguments)
  local L = {}
  for i, x in ipairs(K.splittop(e[1])) do L[i] = inline(tex(q, K.trim(x))) end
  local yes = M.follows(ask(q, { left = e[1], right = e[2] })) == "1"
  local answer = yes and (en and "yes" or "ja")
    or (en and "no, for example " or "nein, etwa bei ") .. M.counterexample(ask(q, { left = e[1], right = e[2], follows = true }))
  return (en and "Does $%s$ follow from %s? If not, give a counterexample." or "Folgt $%s$ aus %s? Gib sonst ein Gegenbeispiel an.")
    :format(tex(q, e[2]), table.concat(L, ", "):gsub(", ([^,]*)$", (en and " and " or " und ") .. "%1")),
    nil, { word(en and "Answer" or "Antwort", answer, "16em") }
end

------------------------------------------------------------------------
-- 3. Quantoren: Geschenke mit zwei, drei und vier Variablen
------------------------------------------------------------------------
local gifts = {
  [2] = { de = "$H(s,k)$ bedeutet: „$s$ schenkt $k$ ein Geschenk“.", en = "$H(s,k)$ means: “$s$ gives a present to $k$”.",
    { "\\forall s \\exists k: H(s,k)", "Jeder schenkt jemandem ein Geschenk.", "Everybody gives a present to somebody." },
    { "\\forall k \\exists s: H(s,k)", "Jeder bekommt von jemandem ein Geschenk.", "Everybody gets a present from somebody." },
    { "\\exists s \\forall k: H(s,k)", "Jemand beschenkt alle.", "Somebody gives a present to everybody." },
    { "\\exists k \\forall s: H(s,k)", "Jemand bekommt von jedem ein Geschenk.", "Somebody gets a present from everybody." },
    { "\\exists s: H(s,s)", "Jemand beschenkt sich selbst.", "Somebody gives a present to themselves." },
    { "\\forall s: H(s,s)", "Alle beschenken sich selbst.", "All people give a present to themselves." },
    { "\\exists s \\exists k \\neq s: H(s,k)", "Jemand beschenkt eine andere Person.", "Somebody gives a present to another person." },
    { "\\forall s \\exists k \\neq s: H(s,k)", "Jeder beschenkt eine andere Person.", "Everybody gives a present to another person." },
    { "\\forall s \\forall k: H(s,k)", "Alle beschenken alle.", "Everybody gives a present to everybody." },
    { "\\forall s \\exists k \\exists m \\neq k: (H(s,k) \\land H(s,m))", "Jeder beschenkt mindestens zwei Personen.", "Everybody gives presents to at least two people." } },
  [3] = { de = "$G(s,k,g)$ bedeutet: „$s$ schenkt $k$ das Geschenk $g$“.", en = "$G(s,k,g)$ means: “$s$ gives the present $g$ to $k$”.",
    { "\\forall s \\exists k \\exists g: G(s,k,g)", "Jeder schenkt jemandem etwas.", "Everybody gives something to somebody." },
    { "\\forall k \\exists s \\exists g: G(s,k,g)", "Jeder bekommt von jemandem etwas.", "Everybody gets something from somebody." },
    { "\\forall g \\exists s \\exists k: G(s,k,g)", "Jedes Geschenk wird verschenkt.", "Every present is given to somebody." },
    { "\\exists g \\forall s \\exists k: G(s,k,g)", "Es gibt ein Geschenk, das jeder jemandem schenkt.", "There is a present that everybody gives to somebody." },
    { "\\exists g \\forall k \\exists s: G(s,k,g)", "Es gibt ein Geschenk, das jeder bekommt.", "There is a present that everybody gets." },
    { "\\exists s \\forall k \\exists g: G(s,k,g)", "Jemand schenkt jedem etwas.", "Somebody gives something to everybody." },
    { "\\exists s \\exists g \\forall k: G(s,k,g)", "Jemand schenkt allen das gleiche Geschenk.", "Somebody gives the same present to everybody." },
    { "\\exists k \\forall g \\exists s: G(s,k,g)", "Jemand bekommt jedes Geschenk.", "Somebody gets every present." },
    { "\\forall s \\exists k \\neq s \\exists g: G(s,k,g)", "Jeder schenkt einer anderen Person etwas.", "Everybody gives something to another person." } },
  [4] = { de = "$S(s,k,g,t)$ bedeutet: „$s$ schenkt $k$ am Tag $t$ das Geschenk $g$“.", en = "$S(s,k,g,t)$ means: “$s$ gives the present $g$ to $k$ on day $t$”.",
    { "\\forall s \\forall t \\exists k \\exists g: S(s,k,g,t)", "Jeder schenkt an jedem Tag jemandem etwas.", "Everybody gives something to somebody on every day." },
    { "\\forall s \\exists t \\exists k \\exists g: S(s,k,g,t)", "Jeder schenkt an mindestens einem Tag jemandem etwas.", "Everybody gives something to somebody on at least one day." },
    { "\\forall k \\forall t \\exists s \\exists g: S(s,k,g,t)", "Jeder bekommt an jedem Tag etwas.", "Everybody gets something on every day." },
    { "\\exists t \\forall s \\exists k \\exists g: S(s,k,g,t)", "An einem der Tage schenkt jeder jemandem etwas.", "On one of the days everybody gives something to somebody." },
    { "\\exists s \\forall t \\forall k \\exists g: S(s,k,g,t)", "Jemand schenkt an jedem Tag allen etwas.", "Somebody gives something to everybody on every day." },
    { "\\exists k \\forall t \\exists s \\exists g: S(s,k,g,t)", "Jemand bekommt an jedem Tag etwas.", "Somebody gets something on every day." },
    { "\\forall t \\forall g \\exists s \\exists k: S(s,k,g,t)", "An jedem Tag wird jedes Geschenk verschenkt.", "Every present is given to somebody on every day." },
    { "\\exists g \\forall t \\exists s \\exists k: S(s,k,g,t)", "Es gibt ein Geschenk, das an jedem Tag verschenkt wird.", "There is a present that is given to somebody on every day." } },
}
X.gifts = gifts
local function scene(r)
  local n = tonumber(r.case) or r.int(2, 4)
  if not gifts[n] then warn("case=" .. tostring(r.case) .. ": 2, 3 oder 4 Variablen"); n = 2 end
  return n, r.pick(gifts[n]), gifts[n]
end
local function options(n, en)
  local T = { "domain={" .. (n == 2 and "a,b,c,d,e" or n == 3 and "a,b,c,d" or "a,b,c") .. "}",
    en and "column label=giver" or "column label=Schenkender", en and "row label=receiver" or "row label=Beschenkter" }
  if n > 2 then
    T[4] = "domains={g={" .. (en and "book,ball" or "Buch,Ball") .. (n == 3 and (en and ",game" or ",Spiel") or "") .. "}"
      .. (n == 4 and (en and ",t={Mon,Tue}" or ",t={Mo,Di}") or "") .. "}"
  end
  return table.concat(T, ",")
end
function tasks.statement(r, en, m, q)
  local n, e, G = scene(r)
  return G[en and "en" or "de"] .. (en and " Write as a formula: “" or " Schreibe als Formel: „") .. e[en and 3 or 2] .. "“",
    nil, { word(en and "formula" or "Formel", inline(P.formula(ask(q, { expr = e[1] }))), "14em") }
end
function tasks.matrix(r, en, m, q)
  local n, e, G = scene(r)
  local text = n == 2 and (en and "Fill the matrix with as few cells as possible" or "Fülle die Matrix mit möglichst wenigen Feldern aus")
    or (en and "Fill the matrices with as few cells as possible" or "Fülle die Matrizen mit möglichst wenigen Feldern aus")
  return G[en and "en" or "de"] .. (en and " Write “" or " Schreibe „") .. e[en and 3 or 2]:gsub("%.$", "") .. "“"
    .. (en and " as a formula. " or " als Formel. ") .. text .. (en and " and describe the pattern." or " und beschreibe das Aussehen."),
    "\\logicMatrix[solution," .. options(n, en) .. "]{" .. e[1] .. "}", {}
end
function tasks.formula(r, en, m, q)
  local n, e, G = scene(r)
  return G[en and "en" or "de"] .. (en and " Which statement with quantifiers fits the picture? Also write it as a sentence."
      or " Welche Aussage mit Quantoren passt zum Bild? Schreibe sie auch als Satz."),
    "\\logicMatrix[show=none," .. options(n, en) .. ",variant=" .. r.int(1, 3) .. "]{" .. e[1] .. "}",
    { word(en and "for example" or "zum Beispiel", inline(P.formula(ask(q, { expr = e[1] }))) .. ", " .. (en and "“" or "„") .. e[en and 3 or 2] .. "“", "20em") }
end
local negations = { "\\forall x \\exists y: P(x,y)", "\\exists x \\forall y: P(x,y)", "\\forall x \\forall y: P(x,y)", "\\exists x \\exists y: P(x,y)",
  "\\forall x \\in \\mathbb{Q} \\exists n \\in \\mathbb{N}: n > x", "\\forall q \\in \\mathbb{Q}: q^2 > 0", "\\exists n \\in \\mathbb{N}: n^2 = 2",
  "\\forall x: (P(x) \\to Q(x))", "\\exists x: (P(x) \\land Q(x))", "\\forall x \\exists y \\forall z: P(x,y,z)", "\\exists x \\forall y \\exists z: P(x,y,z)" }
X.negations = negations
function tasks.negate(r, en, m, q)
  local e = m.expr and m.expr ~= true and K.stripbraces(m.expr) or r.pick(negations)
  return (en and "Negate $%s$ and move the negation inwards." or "Verneine $%s$ und ziehe die Verneinung nach innen."):format(P.formula(ask(q, { expr = e }))),
    nil, { word(en and "negation" or "Verneinung", inline(P.negation(ask(q, { expr = e }))), "14em") }
end

-- Schluesse mit Quantoren, gueltige und Fehlschluesse
local quantified = {
  { "\\forall x: (P(x) \\to Q(x)), P(s)", "Q(s)" }, { "\\forall x: (P(x) \\to Q(x)), Q(s)", "P(s)" },
  { "\\forall x: (P(x) \\to Q(x)), \\neg Q(s)", "\\neg P(s)" }, { "\\forall x: (P(x) \\to Q(x)), \\exists x: P(x)", "\\exists x: Q(x)" },
  { "\\forall x: (P(x) \\to Q(x)), \\exists x: Q(x)", "\\exists x: P(x)" }, { "\\forall x: P(x)", "\\neg \\exists x: \\neg P(x)" },
  { "\\exists x: P(x), \\exists x: Q(x)", "\\exists x: (P(x) \\land Q(x))" }, { "\\exists x: (P(x) \\land Q(x))", "(\\exists x: P(x)) \\land (\\exists x: Q(x))" },
  { "\\forall x: (P(x) \\lor Q(x))", "(\\forall x: P(x)) \\lor (\\forall x: Q(x))" }, { "\\forall x: (P(x) \\land Q(x))", "(\\forall x: P(x)) \\land (\\forall x: Q(x))" },
  { "\\exists y \\forall x: R(x,y)", "\\forall x \\exists y: R(x,y)" }, { "\\forall x \\exists y: R(x,y)", "\\exists y \\forall x: R(x,y)" },
  { "\\exists! x: P(x)", "\\exists x: P(x)" }, { "\\exists x: P(x)", "\\exists! x: P(x)" },
}
X.quantified = quantified
function tasks.argument(r, en, m, q)
  local e, yes
  for _ = 1, 60 do
    e = r.pick(quantified)
    yes = P.valid(ask(q, { expr = e[1] .. " \\vdash " .. e[2] })) == "1"
    if r.case == nil or (r.case == "true") == yes then break end
  end
  local L = {}
  for i, x in ipairs(K.splittop(e[1])) do L[i] = inline(P.formula(ask(q, { expr = K.trim(x) }))) end
  local answer = yes and (en and "yes" or "ja")
    or (en and "no, for example " or "nein, etwa bei ") .. inline(P.countermodel(ask(q, { expr = e[1] .. " \\vdash " .. e[2] })))
  return (en and "Does $%s$ follow from %s? If not, give a counterexample with a domain $D$."
    or "Folgt $%s$ aus %s? Gib sonst ein Gegenbeispiel mit einer Grundmenge $D$ an."):format(P.formula(ask(q, { expr = e[2] })), table.concat(L, en and " and " or " und ")),
    nil, { word(en and "Answer" or "Antwort", answer, "20em") }
end

------------------------------------------------------------------------
-- 4. Saetze und Raetsel
------------------------------------------------------------------------
local scenes = {
  de = { "A=es *regnet*, B=die Straße *ist* nass, C=Anna *hat* einen Schirm",
    "A=die Sonne *scheint*, B=Ben *ist* im Freibad, C=das Eis *ist* ausverkauft",
    "A=der Akku *ist* leer, B=das Handy *klingelt*, C=Mia *kommt* zu spät",
    "A=die Ampel *ist* rot, B=das Auto *hält*, C=die Straße *ist* frei" },
  en = { "A=it *is* raining, B=the street *is* wet, C=Anna *has* an umbrella / Anna *has* no umbrella",
    "A=the sun *is* shining, B=Ben *is* at the pool, C=the ice cream *is* sold out",
    "A=the battery *is* empty, B=the phone *is* ringing, C=Mia *is* late",
    "A=the traffic light *is* red, B=the car *is* waiting, C=the road *is* clear" },
}
X.scenes = scenes
local forms = { "A \\to B", "A \\to \\neg B", "\\neg A \\to B", "\\neg A \\to \\neg B", "A \\leftrightarrow B", "A \\land \\neg B", "A \\lor B", "\\neg (A \\lor B)",
  "\\neg (A \\land B)", "(A \\land B) \\to C", "(A \\lor B) \\to C", "A \\to (B \\lor C)", "A \\to (B \\land \\neg C)", "(A \\land \\neg B) \\to C", "A \\oplus B" }
X.forms = forms
-- Aussage, Saetze und die Liste der Bedeutungen
local function wording(r, en, m, q, list)
  local own = m.expr and m.expr ~= true
  local e = own and K.stripbraces(m.expr) or r.pick(list or forms)
  local given = type(m.sentences) == "string" and K.stripbraces(m.sentences) or r.pick(scenes[en and "en" or "de"])
  local names = M.variables({}, { e })
  local opts = "sentences={" .. given .. "}"
  local function say(x, variant)
    return N.sentence(ask(q, { expr = x, inline = true, opts = opts .. ",variables={" .. table.concat(names, ",") .. "}" .. (variant and ",variant=" .. variant or ""), quiet = true }))
  end
  local L = {}
  for i, x in ipairs(names) do L[i] = "$" .. x .. "$: " .. N.capital(say(x)) end
  return e, say, table.concat(L, ", ") .. ".", names
end
local function quoted(en, s)
  s = en and s:gsub("“", "‘"):gsub("”", "’") or not en and s:gsub("“", "‘"):gsub("„", "‚") or s      -- Zitat im Zitat
  return (en and "“" or "„") .. N.capital(s) .. "." .. (en and "”" or "“")
end
function tasks.translate(r, en, m, q)
  local e, say, meaning = wording(r, en, m, q)
  local variant = e:find("\\to") and r.int(1, 6) or r.int(1, 2)
  return meaning .. (en and " Write as a formula: " or " Schreibe als Formel: ") .. quoted(en, say(e, variant)),
    nil, { word(en and "formula" or "Formel", inline(tex(q, e)), "12em") }
end
function tasks.verbalize(r, en, m, q)
  local e, say, meaning = wording(r, en, m, q)
  return meaning .. (en and " Write $%s$ as a sentence." or " Schreibe $%s$ als Satz."):format(tex(q, e)),
    nil, { word(en and "for example" or "zum Beispiel", quoted(en, say(e)), "24em") }
end
function tasks.contraposition(r, en, m, q)
  local e, say = wording(r, en, m, q, { "A \\to B", "A \\to \\neg B", "\\neg A \\to B", "\\neg A \\to \\neg B" })
  local x, y = e:match("^(.-)%s*\\to%s*(.-)$")
  if not x then warn("contraposition braucht eine Aussage A \\to B") return end
  local function no(s) s = K.trim(s) return s:match("^\\neg%s+(%a)$") or (s:match("^%a$") and "\\neg " .. s or "\\neg (" .. s .. ")") end
  return (en and "Give the converse, the contrapositive and the negation of the sentence " or "Gib die Umkehrung, die Kontraposition und die Verneinung an: ") .. quoted(en, say(e))
    .. (en and " Which of them is equivalent to it?" or " Was davon ist gleichwertig?"),
    nil, { word(en and "converse" or "Umkehrung", quoted(en, say("(" .. y .. ") \\to (" .. x .. ")")), "24em"),
      word(en and "contrapositive (equivalent)" or "Kontraposition (gleichwertig)", quoted(en, say("(" .. no(y) .. ") \\to (" .. no(x) .. ")")), "24em"),
      word(en and "negation" or "Verneinung", quoted(en, say("(" .. x .. ") \\land (" .. no(y) .. ")")), "24em") }
end

-- Ritter und Schurken: genau eine Loesung; case = Zahl der Personen
function X.island(r, n)
  local names = letters(n)
  local function claims(i)
    local T, o = {}, {}
    for j, x in ipairs(names) do if j ~= i then o[#o + 1] = x end end
    local function add(e, de, en) T[#T + 1] = { e, de, en } end
    for _, x in ipairs(o) do
      add(x, x .. " ist ein Ritter.", x .. " is a knight.")
      add("\\neg " .. x, x .. " ist ein Schurke.", x .. " is a knave.")
      add("\\neg (" .. names[i] .. " \\oplus " .. x .. ")", x .. " und ich sind von der gleichen Art.", x .. " and I are of the same kind.")
      add(names[i] .. " \\oplus " .. x, x .. " und ich sind von verschiedener Art.", x .. " and I are of different kinds.")
      add("\\neg " .. names[i] .. " \\land \\neg " .. x, x .. " und ich sind beide Schurken.", x .. " and I are both knaves.")
      add("\\neg " .. names[i] .. " \\lor \\neg " .. x, "Mindestens einer von uns beiden, " .. x .. " oder ich, ist ein Schurke.", "At least one of the two of us, " .. x .. " or I, is a knave.")
    end
    if n == 3 then
      local x, y = o[1], o[2]
      add(x .. " \\land " .. y, x .. " und " .. y .. " sind beide Ritter.", x .. " and " .. y .. " are both knights.")
      add("\\neg " .. x .. " \\land \\neg " .. y, x .. " und " .. y .. " sind beide Schurken.", x .. " and " .. y .. " are both knaves.")
      add(x .. " \\oplus " .. y, "Genau einer von " .. x .. " und " .. y .. " ist ein Ritter.", "Exactly one of " .. x .. " and " .. y .. " is a knight.")
      add(x .. " \\to \\neg " .. y, "Wenn " .. x .. " ein Ritter ist, dann ist " .. y .. " ein Schurke.", "If " .. x .. " is a knight, then " .. y .. " is a knave.")
    end
    return T
  end
  for _ = 1, 500 do
    local C, F, seen = {}, {}, {}
    local dull = false
    for i, x in ipairs(names) do
      C[i] = r.pick(claims(i))
      dull = dull or seen[C[i][2]]
      seen[C[i][2]] = true
      F[i] = x .. " \\leftrightarrow (" .. C[i][1] .. ")"
    end
    local all = "(" .. table.concat(F, ") \\land (") .. ")"
    local t, hit = codes(all, names), nil
    for c = 0, (1 << n) - 1 do if t[c] then hit = hit and -1 or c end end
    if hit and hit >= 0 and not dull then return { names = names, claims = C, formulas = F, all = all, answer = hit } end
  end
end
function tasks.knights(r, en, m, q)
  local n = tonumber(r.case) or r.int(2, 3)
  if n ~= 2 and n ~= 3 then warn("case=" .. tostring(r.case) .. ": 2 oder 3 Personen"); n = 3 end
  local I = X.island(r, n)
  local T, A = {}, {}
  for i, x in ipairs(I.names) do
    T[i] = x .. (en and " says: “" or " sagt: „") .. I.claims[i][en and 3 or 2] .. (en and "”" or "“")
    A[i] = x .. ((I.answer >> (i - 1)) & 1 == 1 and (en and " is a knight" or " ist ein Ritter") or (en and " is a knave" or " ist ein Schurke"))
  end
  return (en and "Knights always tell the truth, knaves always lie. " or "Ritter sagen immer die Wahrheit, Schurken lügen immer. ") .. table.concat(T, " ")
    .. (en and " Who is what?" or " Wer ist was?"),
    "\\hhgymIfSolutions{\\logicTruthTable[highlight={" .. I.all .. "}]{" .. table.concat(I.formulas, ", ") .. "}}{}",
    { picture = true, word(en and "Answer" or "Antwort", table.concat(A, ", "), "18em") }
end

-- Wer war es? Genau eine Person war es, genau k Aussagen sind wahr; case = Zahl der Personen
local people = { "Anna", "Ben", "Clara", "David", "Emma" }
function X.suspects(r, n)
  local names = {}
  for i = 1, n do names[i] = people[i] end
  for _ = 1, 500 do
    local C, seen, dull = {}, {}, false
    local k = r.int(0, 1) == 1 and 1 or n - 1
    for i = 1, n do
      local o = {}
      for j = 1, n do if j ~= i then o[#o + 1] = j end end
      r.shuffle(o)
      local a, b = o[1], o[2]
      local x, y = names[a], names[b]
      local kind = r.int(1, 4)
      local id
      if kind == 1 then C[i] = { function(c) return c ~= i end, "Ich war es nicht.", "It wasn't me." }; id = "n" .. i
      elseif kind == 2 then C[i] = { function(c) return c == a end, x .. " war es.", "It was " .. x .. "." }; id = "y" .. a
      elseif kind == 3 then C[i] = { function(c) return c ~= a end, x .. " war es nicht.", "It wasn't " .. x .. "." }; id = "n" .. a
      else C[i] = { function(c) return c == a or c == b end, x .. " oder " .. y .. " war es.", "It was " .. x .. " or " .. y .. "." }; id = "o" .. math.min(a, b) .. math.max(a, b) end
      dull = dull or seen[id]
      seen[id] = true
    end
    local hit
    local V = {}
    for c = 1, n do
      V[c] = { sum = 0 }
      for i = 1, n do V[c][i] = C[i][1](c); if V[c][i] then V[c].sum = V[c].sum + 1 end end
      if V[c].sum == k then hit = hit and -1 or c end
    end
    if hit and hit > 0 and not dull then return { names = names, claims = C, values = V, count = k, answer = hit } end
  end
end
function tasks.culprit(r, en, m, q)
  local n = tonumber(r.case) or r.int(3, 4)
  if n < 3 or n > 5 then warn("case=" .. tostring(r.case) .. ": 3 bis 5 Personen"); n = 4 end
  local I = X.suspects(r, n)
  local T, H, R = {}, {}, {}
  for i, x in ipairs(I.names) do
    T[i] = x .. (en and " says: “" or " sagt: „") .. I.claims[i][en and 3 or 2] .. (en and "”" or "“")
    H[i] = "\\text{" .. x .. "}"
  end
  local function value(s, c) return "\\hhgymIfSolutions{\\logicgapvalue{" .. (c == I.answer and "\\mathbf{" .. s .. "}" or s) .. "}}{\\phantom{" .. s .. "}}" end
  for c = 1, n do
    local L = { H[c] }
    for i = 1, n do L[i + 1] = value(I.values[c][i] and "1" or "0", c) end
    L[n + 2] = value(tostring(I.values[c].sum), c)
    R[c] = table.concat(L, " & ")
  end
  local list = table.concat(I.names, ", "):gsub(", ([^,]*)$", (en and " or " or " oder ") .. "%1")
  local count = I.count == 1 and (en and "Exactly one statement is true." or "Genau eine Aussage ist wahr.") or (en and "Exactly one statement is false." or "Genau eine Aussage ist falsch.")
  return (en and "Exactly one person broke the window: " or "Genau eine Person hat die Scheibe zerbrochen: ") .. list .. ". " .. table.concat(T, " ") .. " " .. count
    .. (en and " Who was it? For every culprit, enter which statements would be true." or " Wer war es? Trage für jeden möglichen Täter ein, welche Aussagen wahr wären."),
    "$\\begin{array}{l|" .. ("c"):rep(n) .. "|c} \\text{" .. (en and "culprit" or "Täter") .. "} & " .. table.concat(H, " & ") .. " & \\text{" .. (en and "true" or "wahr") .. "} \\\\ \\hline "
      .. table.concat(R, " \\\\ ") .. "\\end{array}$",
    { picture = true, word(en and "Answer" or "Antwort", I.names[I.answer] .. (en and "" or " war es"), "8em") }
end

local B = W.new{ stem = "logic", package = "hhgym-logic", tasks = tasks, warn = warn, keys = "expr;sentences",
  color = "logicsolutioncolor", blank = "\\logicgap", separator = ";\\enspace " }
X.tasks, X.make = tasks, B.make

------------------------------------------------------------------------
-- 5. Befehle
------------------------------------------------------------------------
-- \logicRandom: Term als LaTeX
local K_random = D.set("variables;size;ops;negations;seed;any")
function X.random(q)
  local m, rest = D.split(q.opts, K_random)
  if rest ~= "" then warn("logicRandom: unbekannte Option: " .. rest) end
  local names = M.list(m.variables)
  if #names == 0 then names = letters(3) end
  if #names > 6 then warn("logicRandom: hoechstens 6 Variablen") for i = #names, 7, -1 do names[i] = nil end end
  local ops = {}
  for _, o in ipairs(M.list(m.ops)) do
    if signs[o] then ops[#ops + 1] = o else warn("ops: '" .. o .. "' unbekannt; moeglich: and, or, imp, iff, xor, nand, nor") end
  end
  local size = tonumber(m.size) or #names
  if size < #names - 1 then warn("size: mindestens " .. #names - 1 .. " Verknuepfungen fuer " .. #names .. " Variablen"); size = #names - 1 end
  return term(W.dice(tonumber(m.seed) or 1, "random"), names, math.min(size, 20), #ops > 0 and ops or basic, tonumber(m.negations) or 30, K.bool(m.any, false))
end

local cmd = { task = B.task, solution = B.solution, sheet = B.sheet }
-- Zuordnen: Bilder A, B, .. zu Ausdruecken 1, 2, ..
local K_match = D.set("seed;per row;picture")
local pictures = { table = "\\logicTruthTable", karnaugh = "\\logicKarnaugh", circuit = "\\logicCircuit", tree = "\\logicSyntaxTree",
  diagram = "\\logicDecisionDiagram", matrix = "\\logicMatrix" }
function cmd.match(q, out)
  local m, rest = D.split(q.opts, K_match)
  local E = M.list(q.args[1])
  local n = #E
  if n > 26 then warn("logicMatch: hoechstens 26 Bilder") return end
  local quantified = q.args[1]:find("\\forall") or q.args[1]:find("\\exists") or q.args[1]:find("∀") or q.args[1]:find("∃")
  local kind = m.picture or quantified and "matrix" or "table"
  if not pictures[kind] then warn("picture=" .. tostring(kind) .. " unbekannt; moeglich: table, karnaugh, circuit, tree, diagram, matrix"); kind = "table" end
  local opts = rest
  if kind == "matrix" then opts = "show=none," .. rest
  elseif kind == "table" or kind == "karnaugh" then      -- der Kopf der Tabelle verriete den Term
    opts = "variables={" .. table.concat(M.variables({}, E), ",") .. "}," .. rest
  end
  local Z = {}
  for i = 1, n do Z[i] = i end
  local r, same = W.dice(tonumber(m.seed) or 1, "match"), true
  while same and n > 1 do      -- nicht in der Reihenfolge der Ausdruecke
    r.shuffle(Z)
    for i = 1, n do same = same and Z[i] == i end
  end
  local per = math.max(1, math.floor(tonumber(m["per row"]) or 4))
  local where = {}
  out:emit("\\par{\\centering")
  for i = 1, n do
    local e = E[Z[i]]
    where[Z[i]] = string.char(64 + i)
    if kind == "table" then      -- Zeilennummern statt Term
      local names = M.variables({}, E)
      local t, L = codes(e, names) or {}, {}
      for k = 0, (1 << #names) - 1 do if t[require("hhgym-cas-logic").code(k, #names)] then L[#L + 1] = k end end
      e = "m(" .. table.concat(L, ",") .. ")"
    end
    out:emit("\\begin{tabular}{@{}c@{}}" .. pictures[kind] .. "[" .. opts .. "]{" .. e .. "}\\\\[2pt]" .. string.char(64 + i) .. "\\end{tabular}"
      .. (i % per == 0 and "\\par\\medskip" or i < n and "\\quad" or ""))
  end
  out:emit("\\par}\\noindent")
  for i = 1, n do
    local s = kind == "matrix" and P.formula(ask(q, { expr = E[i] })) or tex(q, E[i])
    out:emit("\\mbox{(" .. i .. ") $" .. s .. "$: \\logicgap[1.2em]{" .. where[i] .. "}}" .. (i < n and "\\qquad " or "\\par"))
  end
end

return setmetatable(X, { __call = function(_, q, out) cmd[q.what](q, out) end })
