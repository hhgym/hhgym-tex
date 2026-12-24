-- hhgym-sets-worksheet.lua -- Bibliothek worksheet: Aufgaben mit Loesungen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Die Befehle schreiben LaTeX-Text; die Bilder darin sind gewoehnliche Szenen und Befehle
-- des Pakets. Neue Aufgabentypen: tasks.<name>(r, en, m, q) -> Text, Bild oder nil, Liste
-- der Ergebnisse (siehe hhgym-base-worksheet.lua). Alle Loesungen rechnet das Paket aus.
local T = require("hhgym-sets")
local K = require("hhgym-base")
local D = require("hhgym-base-draw")
local S = require("hhgym-base-sets")
local L = require("hhgym-base-logic")
local M = require("hhgym-base-relations")
local W = require("hhgym-base-worksheet")
local warn = K.warner("hhgym-sets")
local eq = W.eq
local X = {}

------------------------------------------------------------------------
-- 1. Hilfen
------------------------------------------------------------------------
local function join(L, sep) return table.concat(L, sep or ",") end
local function set(L) return "\\{" .. join(L, ",\\allowbreak ") .. "\\}" end
local function long(e, width) e.long, e.width = true, width return e end
local function word(label, text, width) return { label = label, text = text, width = width } end
local function enum(L, en)      -- a, b und c
  if #L < 2 then return L[1] or "" end
  return join(L, ", ", 1, #L - 1):gsub(", ([^,]*)$", (en and " and " or " und ") .. "%1")
end
local function letters(n) return n == 2 and { "A", "B" } or { "A", "B", "C" } end
-- Vorlage mit 1, 2, 3 fuer die Mengen
local function fill(s, names) return (s:gsub("%d", function(i) return names[tonumber(i)] end)) end
-- Mengennamen eines Ausdrucks
local function used(expr)
  local N, seen = {}, {}
  for w in expr:gsub("\\%a+", " "):gmatch("%a%w*") do if not seen[w] then seen[w] = true; N[#N + 1] = w end end
  table.sort(N)
  return N
end
local function tex(names, expr, q) return T.expr("sets={" .. join(names) .. "}", expr, q.notation) end
local function scene(names, content, opts)
  return "\\begin{setsscene}[sets={" .. join(names) .. "}" .. (opts and "," .. opts or "") .. "]" .. content .. "\\end{setsscene}"
end
local function many(names) return #names > 3 and "size=2.2" or nil end

local two = { "1 \\cap 2", "1 \\cup 2", "1 \\setminus 2", "\\overline{1 \\cup 2}", "\\overline{1 \\cap 2}",
  "\\overline{1} \\cup 2", "(1 \\cup 2) \\setminus (1 \\cap 2)" }
local three = { "(1 \\cup 2) \\setminus 3", "(1 \\cap 2) \\setminus 3", "1 \\cup (2 \\cap 3)", "1 \\cap (2 \\cup 3)",
  "1 \\setminus (2 \\cup 3)", "(1 \\setminus 2) \\cup 3", "(1 \\setminus 2) \\cup (3 \\setminus 2)", "\\overline{1 \\cup 2} \\cap 3",
  "(1 \\cap 2) \\cup (2 \\cap 3)", "1 \\setminus (2 \\cap 3)" }
local function expression(r, m)
  if m.expr and m.expr ~= true then local e = K.stripbraces(m.expr) return e, used(e) end
  local n = tonumber(r.case) or r.int(2, 3)
  if n ~= 2 and n ~= 3 then warn("case=" .. tostring(r.case) .. ": 2 oder 3 Mengen"); n = 3 end
  local names = letters(n)
  return fill(r.pick(n == 2 and two or three), r.some(names, n)), names
end

local tasks = {}
------------------------------------------------------------------------
-- 2. Venn-Diagramme
------------------------------------------------------------------------
-- Bereich einfaerben
function tasks.shade(r, en, m, q)
  local e, N = expression(r, m)
  local t = tex(N, e, q)
  return en and "Shade the set $" .. t .. "$ in the Venn diagram." or "Färbe die Menge $" .. t .. "$ im Venn-Diagramm ein.",
    scene(N, "\\setsFill[solution,sets solution fill]{" .. e .. "}", many(N)), {}
end
-- Ausdruck zum eingefaerbten Bereich
function tasks.term(r, en, m, q)
  local e, N = expression(r, m)
  return en and "Which set is shaded? Describe it with set operations." or "Welche Menge ist eingefärbt? Beschreibe sie mit Mengenoperationen.",
    scene(N, "\\setsFill{" .. e .. "}", many(N)),
    { word(en and "for example" or "zum Beispiel", "$" .. tex(N, e, q) .. "$", "9em") }
end
-- Umfrage: Anzahlen
local surveys = {
  { de = { "haben", "alle drei Tiere", { "H", "einen Hund" }, { "K", "eine Katze" }, { "V", "einen Vogel" } },
    en = { "have", "all three animals", { "D", "a dog" }, { "C", "a cat" }, { "B", "a bird" } } },
  { de = { "spielen", "alle drei Sportarten", { "F", "Fußball" }, { "H", "Handball" }, { "T", "Tennis" } },
    en = { "play", "all three sports", { "F", "football" }, { "H", "hockey" }, { "T", "tennis" } } },
  { de = { "lernen", "alle drei Sprachen", { "F", "Französisch" }, { "S", "Spanisch" }, { "L", "Latein" } },
    en = { "learn", "all three languages", { "F", "French" }, { "S", "Spanish" }, { "L", "Latin" } } },
}
function tasks.survey(r, en, m, q)
  local C = r.pick(surveys)[en and "en" or "de"]
  local n = tonumber(r.case) == 3 and 3 or tonumber(r.case) == 2 and 2 or r.int(2, 3)
  local N, w, c = {}, {}, {}
  for i = 1, n do N[i], w[i] = C[2 + i][1], C[2 + i][2] end
  local top = n == 2 and { 3, 9, 6, 7 } or { 2, 7, 5, 4 }   -- ausserhalb, einzeln, zu zweit, alle
  for k = 0, (1 << n) - 1 do
    local b = 0
    for i = 0, n - 1 do b = b + (k >> i & 1) end
    c[k] = b == 0 and r.int(top[1], 8) or b == 1 and r.int(3, top[2]) or b == 2 and r.int(2, top[3]) or r.int(2, top[4])
  end
  local function count(mask) local s = 0 for k = 0, (1 << n) - 1 do if k & mask == mask then s = s + c[k] end end return s end
  local given = { "all=" .. count(0) }
  for i = 1, n do given[#given + 1] = N[i] .. "=" .. count(1 << i - 1) end
  local single, pair = {}, {}
  for i = 1, n do single[i] = count(1 << i - 1) .. " " .. w[i] .. " ($" .. N[i] .. "$)" end
  for i = 1, n do for j = i + 1, n do
    local k = count(1 << i - 1 | 1 << j - 1)
    given[#given + 1] = N[i] .. " \\cap " .. N[j] .. "=" .. k
    pair[#pair + 1] = k .. " " .. (#pair == 0 and n == 3 and C[1] .. " " or "") .. w[i] .. (en and " and " or " und ") .. w[j]
  end end
  if n == 3 then given[#given + 1] = join(N, " \\cap ") .. "=" .. count(7); pair[#pair + 1] = count(7) .. " " .. C[2] end
  local text
  if n == 2 then
    text = ("Von %d Jugendlichen %s %s, %d %s beides. Vervollständige das Venn-Diagramm. Wie viele %s nur %s? Wie viele %s nichts davon? Wie viele %s mindestens eins von beiden?")
        :format(count(0), C[1], enum(single, en), count(3), C[1], C[1], w[1], C[1], C[1])
    if en then
      text = ("Of %d teenagers, %d %s %s ($%s$) and %d %s %s ($%s$); %d %s both. Complete the Venn diagram. How many %s only %s? How many %s neither? How many %s at least one of the two?")
        :format(count(0), count(1), C[1], w[1], N[1], count(2), C[1], w[2], N[2], count(3), C[1], C[1], w[1], C[1], C[1])
    end
  else
    if en then for i = 1, n do single[i] = count(1 << i - 1) .. " " .. C[1] .. " " .. w[i] .. " ($" .. N[i] .. "$)" end end
    text = en and ("Of %d teenagers, %s. Among them, %s. Complete the Venn diagram. How many %s only %s? How many %s none of the three?")
        :format(count(0), enum(single, en), join(pair, "; "), C[1], w[1], C[1])
      or ("Von %d Jugendlichen %s %s. Von ihnen %s %s. Vervollständige das Venn-Diagramm. Wie viele %s nur %s? Wie viele %s nichts davon?")
        :format(count(0), C[1], enum(single, en), C[1], join(pair, "; "):gsub(" " .. C[1] .. " ", " ", 1), C[1], w[1], C[1])
  end
  local sc, g = "sets={" .. join(N) .. "}", join(given)
  local only = N[1] .. " \\setminus " .. (n == 2 and N[2] or "(" .. N[2] .. " \\cup " .. N[3] .. ")")
  local union = join(N, " \\cup ")
  local none = "\\overline{" .. union .. "}"
  local sol = {}
  for _, e in ipairs(n == 2 and { only, none, union } or { only, none }) do
    sol[#sol + 1] = eq("|" .. tex(N, e, q) .. "|", T.value(sc, g, "", e))
  end
  sol.picture = true
  return text, scene(N, "\\setsCounts[solution,text=setssolutioncolor]{" .. g .. "}"), sol
end
-- Zahlen einsortieren
local kinds = {
  { "die geraden Zahlen", "the even numbers", function(x) return x % 2 == 0 end },
  { "die ungeraden Zahlen", "the odd numbers", function(x) return x % 2 == 1 end },
  { "die Vielfachen von 3", "the multiples of 3", function(x) return x % 3 == 0 end },
  { "die Vielfachen von 4", "the multiples of 4", function(x) return x % 4 == 0 end },
  { "die Primzahlen", "the prime numbers", function(x) if x < 2 then return false end for i = 2, x - 1 do if x % i == 0 then return false end end return true end },
  { "die Teiler von 12", "the divisors of 12", function(x) return 12 % x == 0 end },
  { "die Quadratzahlen", "the square numbers", function(x) return math.sqrt(x) % 1 == 0 end },
  { "die Zahlen größer als 7", "the numbers greater than 7", function(x) return x > 7 end },
}
function tasks.elements(r, en, m, q)
  local n = tonumber(r.case) == 3 and 3 or tonumber(r.case) == 2 and 2 or r.int(2, 3)
  local N, max = letters(n), 12
  local P, E
  for _ = 1, 100 do       -- keine Menge ohne gemeinsame Elemente mit der naechsten, keine Teilmenge
    P, E = r.some(kinds, n), {}
    local ok = true
    for i = 1, n do E[i] = {} for x = 1, max do if P[i][3](x) then E[i][#E[i] + 1] = tostring(x) end end end
    for i = 1, n do for j = i + 1, n do
      local both, a, b = 0, 0, 0
      for x = 1, max do
        local u, v = P[i][3](x), P[j][3](x)
        if u and v then both = both + 1 elseif u then a = a + 1 elseif v then b = b + 1 end
      end
      if both == 0 or a == 0 or b == 0 then ok = false end
    end end
    if ok then break end
  end
  local all, given, say = {}, {}, {}
  for x = 1, max do all[x] = tostring(x) end
  given[1] = "all={" .. join(all) .. "}"
  for i = 1, n do given[i + 1] = N[i] .. "={" .. join(E[i]) .. "}"; say[i] = "$" .. N[i] .. "$ " .. P[i][en and 2 or 1] end
  local sc, g = "sets={" .. join(N) .. "}", join(given)
  local ask = n == 2 and r.some({ "A \\cap B", "A \\cup B", "A \\setminus B", "B \\setminus A", "\\overline{A \\cup B}" }, 3)
    or r.some({ "A \\cap B \\cap C", "(A \\cup B) \\setminus C", "A \\setminus (B \\cup C)", "(A \\cap B) \\setminus C", "\\overline{A \\cup B \\cup C}", "B \\cap C" }, 3)
  local sol, terms = { picture = true }, {}
  for i, e in ipairs(ask) do
    terms[i] = "$" .. tex(N, e, q) .. "$"
    sol[i] = long(eq(tex(N, e, q), T.members(sc, g, e, ",\\allowbreak ")), "8em")
  end
  return en and ("The universe contains the numbers from 1 to %d. The set %s. Sort the numbers into the Venn diagram and list the elements of %s."):format(max, enum(say, en):gsub("%$ the", "$ contains the"), enum(terms, en))
      or ("Die Grundmenge enthält die Zahlen von 1 bis %d. Die Menge %s. Sortiere die Zahlen in das Venn-Diagramm ein und gib die Elemente von %s an."):format(max, enum(say, en):gsub("%$ die", "$ enthält die"), enum(terms, en)),
    scene(N, "\\setsElements[solution,text=setssolutioncolor]{" .. g .. "}", "radius=1.8"), sol
end
-- Mengenoperationen mit aufgezaehlten Mengen
function tasks.operations(r, en, m, q)
  local pool = r.pick({ { "1", "2", "3", "4", "5", "6", "7", "8", "9" }, { "a", "b", "c", "d", "e", "f", "g", "h" } })
  local U = r.some(pool, 7)
  local common, a, b = r.int(1, 3), r.int(1, 2), r.int(1, 2)
  local A, B = {}, {}
  for i = 1, common + a do A[i] = U[i] end
  for i = 1, common do B[i] = U[i] end
  for i = 1, b do B[#B + 1] = U[common + a + i] end
  table.sort(A) table.sort(B)
  local g = "A={" .. join(A) .. "},B={" .. join(B) .. "}"
  local sol, terms = {}, {}
  for i, e in ipairs({ "A \\cap B", "A \\cup B", "A \\setminus B", "B \\setminus A" }) do
    terms[i] = "$" .. e .. "$"
    sol[i] = long(eq(e, T.members("sets={A,B}", g, e, ",")), "6em")
  end
  local both = "$A=" .. set(A) .. "$" .. (en and " and " or " und ") .. "$B=" .. set(B) .. "$"
  return en and "Let " .. both .. ". Find " .. enum(terms, en) .. "." or "Gegeben sind " .. both .. ". Bestimme " .. enum(terms, en) .. ".", nil, sol
end
-- Zahlenbereiche
function tasks.domains(r, en, m, q)
  local Z = require("hhgym-base-numbersets")
  local pool = { { "1", "2", "4", "7", "12", "sqrt(9)", "sqrt(16)", "6/3" }, { "-1", "-3", "-8", "-sqrt(4)" },
    { "1/2", "3/4", "0.7", "5/3", "-2/5", "-1.5" }, { "sqrt(2)", "sqrt(5)", "pi", "-sqrt(3)" }, { "i", "2i", "1+i", "3-2i" } }
  local signed, k = r.case == "signed", r.case == "complex" and 5 or 4
  local D0 = signed and { "N", "Z", "Q^+", "Q" } or { "N", "Z", "Q", "R", "C" }
  while #D0 > (signed and 4 or k) do D0[#D0] = nil end
  local list = {}
  for i = 1, signed and 3 or k do for _, x in ipairs(r.some(pool[i], signed and i == 3 and 3 or 2)) do list[#list + 1] = x end end
  r.shuffle(list)
  local shown, sol, by = {}, {}, {}
  for i, s in ipairs(list) do
    local c, t = Z.classify(s)
    shown[i] = "$" .. t .. "$"
    by[c] = by[c] or {}
    table.insert(by[c], t)
  end
  local names = {}
  for i, d in ipairs(D0) do names[i] = "$" .. d:gsub("^%a", "\\setsdomain{%0}") .. "$" end
  if not signed then
    for i = 1, #D0 do
      sol[i] = word("in $\\setsdomain{" .. D0[i] .. (i > 1 and "}\\setminus\\setsdomain{" .. D0[i - 1] or "") .. "}$", "$" .. join(by[i] or {}, "$; $") .. "$", "5em")
    end
    sol.picture = true
  end
  local numbers = join(shown, "; ")
  return en and "Write the numbers " .. numbers .. " into the smallest suitable number domain of the diagram with " .. enum(names, en) .. "."
      or "Trage die Zahlen " .. numbers .. " im Diagramm mit " .. enum(names, en) .. " in den kleinsten passenden Zahlenbereich ein.",
    "\\begin{setsscene}[domains={" .. join(D0) .. "}]\\setsNumbers[solution,text=setssolutioncolor]{" .. join(list) .. "}\\end{setsscene}", sol
end

------------------------------------------------------------------------
-- 3. Logik
------------------------------------------------------------------------
local laws = {
  "1 \\setminus 2=1 \\cap \\overline{2}", "\\overline{1 \\cup 2}=\\overline{1} \\cap \\overline{2}", "\\overline{1 \\cap 2}=\\overline{1} \\cup \\overline{2}",
  "1 \\cap (2 \\cup 3)=(1 \\cap 2) \\cup (1 \\cap 3)", "1 \\cup (2 \\cap 3)=(1 \\cup 2) \\cap (1 \\cup 3)",
  "1 \\setminus (2 \\cup 3)=(1 \\setminus 2) \\cap (1 \\setminus 3)", "(1 \\cup 2) \\setminus 2=1 \\setminus 2",
  "1 \\setminus 2=2 \\setminus 1", "\\overline{1 \\cup 2}=\\overline{1} \\cup \\overline{2}", "(1 \\cup 2) \\setminus 2=1",
  "1 \\setminus (2 \\setminus 3)=(1 \\setminus 2) \\setminus 3", "1 \\cup (2 \\cap 3)=(1 \\cup 2) \\cap 3",
  "1 \\setminus (2 \\cap 3)=(1 \\setminus 2) \\cap (1 \\setminus 3)",
}
function tasks.law(r, en, m, q)
  local e = m.expr and m.expr ~= true and K.stripbraces(m.expr)
  if not e then
    e = r.pick(laws)
    local n = e:find("3") and 3 or 2
    e = fill(e, r.some(letters(n), n))
  end
  local a, b = e:match("^(.-)=(.*)$")
  if not a then warn("law: expr={links=rechts} erwartet") a, b = e, e end
  local N = used(e)
  local ea, eb = S.parse(a, N), S.parse(b, N)
  if not (ea and eb) then warn("law: '" .. e .. "' nicht lesbar") return end
  local s, t, d, equal = S.codes(ea, #N), S.codes(eb, #N), {}, true
  for c = 0, (1 << #N) - 1 do d[c] = (s[c] or false) ~= (t[c] or false); if d[c] then equal = false end end
  local verdict
  if equal then verdict = en and "true" or "wahr"
  else
    local names = {}
    for i, x in ipairs(N) do names[i] = x end
    local u = "$" .. S.tex(L.dnf(L.minimize(d, nil, #N), #N), names, q.notation) .. "$"
    verdict = en and "false, the two sides differ in " .. u or "falsch, die beiden Seiten unterscheiden sich in " .. u
  end
  return (en and "Is this true for all sets? Shade both sides in the diagrams and decide: " or "Gilt das für alle Mengen? Färbe beide Seiten in den Diagrammen ein und entscheide: ")
      .. "$" .. tex(N, a, q) .. "=" .. tex(N, b, q) .. "$",
    "\\setsLaw[solution]{" .. a .. "}{" .. b .. "}", { picture = true, word(en and "Statement" or "Aussage", verdict, "12em") }
end
local people = { { "Wusel", "Zorks", "Flirze" }, { "Taki", "Ploms", "Riffel" }, { "Mopsis", "Krumpel", "Blumse" } }
local forms = { "all M P,all S M|all S P", "no M P,all S M|no S P", "all M P,some S M|some S P", "no M P,some S M|some S not P",
  "all P M,no S M|no S P", "all P M,some S not M|some S not P", "all M P,some M S|some S P",
  "all P M,all S M|all S P", "all M P,no S M|no S P", "some M P,all S M|some S P", "all P M,some S M|some S P", "no M P,no S M|no S P" }
function tasks.syllogism(r, en, m, q)
  local prem, concl = r.pick(forms):match("^(.-)|(.*)$")
  local w = r.pick(people)
  local by = { S = w[1], M = w[2], P = w[3] }
  local A = K.splittop(prem)
  local function say(s) return T.logic.sentence(s, by, en and "en" or "de") end
  local ok = T.logic.verdict(prem, concl, "false") == "1"
  local key = { word(en and "The conclusion is" or "Der Schluss ist", ok and (en and "valid" or "gültig") or (en and "not valid" or "nicht gültig"), "6em"), picture = true }
  return (en and "Two statements are known: “%s.” “%s.” Does it follow that “%s”? Enter the statements in the diagram ($S$: %s, $M$: %s, $P$: %s)."
      or "Bekannt sind zwei Aussagen: „%s.“ „%s.“ Folgt daraus „%s“? Trage die Aussagen in das Diagramm ein ($S$: %s, $M$: %s, $P$: %s).")
      :format(say(A[1]), say(A[2]), say(concl), by.S, by.M, by.P),
    scene({ "S", "P", "M" }, "\\setsPremises[solution]{" .. prem .. "}"), key
end

------------------------------------------------------------------------
-- 4. Relationen und Abbildungen
------------------------------------------------------------------------
local rules = { "x teilt y", "x <= y", "x < y", "x = y mod 2", "x = y", "x + y = 5", "abs(x-y) <= 1", "abs(x-y) = 1", "x = y mod 3" }
local function pairtext(i, j) return "$(" .. i .. "," .. j .. ")$" end
function tasks.relation(r, en, m, q)
  local A = { "1", "2", "3", "4" }
  local R = M.read(r.pick(rules), A, A)
  if r.int(1, 2) == 1 then local i, j = r.int(1, 4), r.int(1, 4) R[i][j] = not R[i][j] or nil end
  local P = {}
  for i = 1, 4 do for j = 1, 4 do if R[i][j] then P[#P + 1] = "(" .. i .. "," .. j .. ")" end end end
  local p = M.properties(R, 4)
  local yes, no = en and "yes" or "ja", en and "no, " or "nein, "
  local miss, but, belong = en and " is missing" or " fehlt", en and " but not " or ", aber nicht ", en and " and " or " und "
  local why = {}
  for i = 4, 1, -1 do
    if not R[i][i] then why.reflexive = pairtext(i, i) .. miss end
    for j = 4, 1, -1 do
      if R[i][j] and not R[j][i] then why.symmetric = pairtext(i, j) .. but .. pairtext(j, i) end
      if i ~= j and R[i][j] and R[j][i] then why.antisymmetric = pairtext(math.min(i, j), math.max(i, j)) .. belong .. pairtext(math.max(i, j), math.min(i, j)) end
      for k = 4, 1, -1 do if R[i][j] and R[j][k] and not R[i][k] then why.transitive = pairtext(i, j) .. belong .. pairtext(j, k) .. but .. pairtext(i, k) end end
    end
  end
  local sol = {}
  for i, k in ipairs({ "reflexive", "symmetric", "antisymmetric", "transitive" }) do
    sol[i] = word(en and k or ({ "reflexiv", "symmetrisch", "antisymmetrisch", "transitiv" })[i], p[k] and yes or no .. why[k], "3em")
  end
  sol[5] = word(en and "kind" or "Art", p.equivalence and p.order and (en and "equivalence relation and order" or "Äquivalenzrelation und Ordnung")
    or p.equivalence and (en and "equivalence relation" or "Äquivalenzrelation") or p.order and (en and "order" or "Ordnung") or (en and "neither" or "keins von beiden"), "8em")
  local display = r.case == "matrix" and "matrix" or r.case == "arrows" and "arrows" or r.case == "grid" and "grid" or "graph"
  return en and "The picture shows a relation $R$ on the set $\\{1,2,3,4\\}$. Is it reflexive, symmetric, antisymmetric, transitive? Give a reason for each “no”. Is $R$ an equivalence relation or an order?"
      or "Das Bild zeigt eine Relation $R$ auf der Menge $\\{1,2,3,4\\}$. Ist sie reflexiv, symmetrisch, antisymmetrisch, transitiv? Begründe jedes Nein. Ist $R$ eine Äquivalenzrelation oder eine Ordnung?",
    "\\setsRelation[display=" .. display .. "]{A={1,2,3,4}}{" .. join(P) .. "}", sol
end
local shapes = { { 3, 3, "bijective" }, { 4, 4, "bijective" }, { 3, 4, "injective" }, { 4, 3, "surjective" }, { 4, 4, "none" }, { 4, 3, "missing" }, { 3, 3, "double" } }
function tasks.mapping(r, en, m, q)
  local s = r.pick(shapes)
  if r.case then for _, x in ipairs(shapes) do if x[3] == r.case then s = x end end end
  local n, k, kind = s[1], s[2], s[3]
  local A, B, to = {}, {}, {}
  for i = 1, n do A[i] = tostring(i) end
  for i = 1, k do B[i] = string.char(96 + i) end
  local perm = r.some(B, k)
  for i = 1, n do to[i] = { perm[(i - 1) % k + 1] } end
  if kind == "none" then to[r.int(3, n)] = { to[1][1] } end
  if kind == "missing" then to[r.int(1, n)] = {} end
  if kind == "double" then local i = r.int(1, n) to[i] = { to[i][1], to[i % n + 1][1] } end
  local P = {}
  for i = 1, n do for _, y in ipairs(to[i]) do P[#P + 1] = i .. "->" .. y end end
  local R = M.read(join(P), A, B)
  local p = M.mapping(R, n, k)
  local yes, no = en and "yes" or "ja", en and "no, " or "nein, "
  local sol = {}
  if not p.mapping then
    for i = 1, n do
      if #to[i] ~= 1 then
        local why = #to[i] == 0 and (en and "%d has no image" or "%d hat kein Bild") or (en and "%d has two images" or "%d hat zwei Bilder")
        sol[1] = word(en and "mapping" or "Abbildung", no .. why:format(i), "3em")
      end
    end
  else
    local why = {}
    for j = k, 1, -1 do
      local from = {}
      for i = 1, n do if R[i][j] then from[#from + 1] = tostring(i) end end
      if #from == 0 then why.surjective = "$" .. B[j] .. (en and "$ is not hit" or "$ wird nicht getroffen") end
      if #from > 1 then why.injective = enum(from, en) .. (en and " have the same image $" or " haben dasselbe Bild $") .. B[j] .. "$" end
    end
    sol[1] = word(en and "mapping" or "Abbildung", yes, "3em")
    sol[2] = word(en and "injective" or "injektiv", p.injective and yes or no .. why.injective, "3em")
    sol[3] = word(en and "surjective" or "surjektiv", p.surjective and yes or no .. why.surjective, "3em")
    sol[4] = word(en and "bijective" or "bijektiv", p.bijective and yes or (en and "no" or "nein"), "3em")
  end
  return en and "Is $f$ a mapping from $A$ to $B$? If so, is it injective, surjective, bijective? Give reasons."
      or "Ist $f$ eine Abbildung von $A$ nach $B$? Wenn ja: Ist sie injektiv, surjektiv, bijektiv? Begründe.",
    "\\setsMapping[maps=f]{A={" .. join(A) .. "},B={" .. join(B) .. "}}{" .. join(P) .. "}", sol
end
-- Aequivalenzklassen
function tasks.classes(r, en, m, q)
  local k, n = r.int(2, 4), r.int(7, 10)
  local A = {}
  for i = 1, n do A[i] = tostring(i) end
  return en and ("On the set $A=\\{1,2,\\dots,%d\\}$ let $x\\sim y$ if $x-y$ is divisible by %d. List the equivalence classes."):format(n, k)
      or ("Auf der Menge $A=\\{1,2,\\dots,%d\\}$ sei $x\\sim y$, wenn $x-y$ durch %d teilbar ist. Gib die Äquivalenzklassen an."):format(n, k),
    nil, { long(eq("A/{\\sim}", T.relations.classes("A={" .. join(A) .. "}", "x = y mod " .. k)), "16em") }
end
-- Hasse-Diagramm der Teiler
function tasks.hasse(r, en, m, q)
  local n = tonumber(r.case) or r.pick({ 12, 18, 20, 24, 28, 30, 36, 42 })
  local A = {}
  for i = 1, n do if n % i == 0 then A[#A + 1] = tostring(i) end end
  return en and ("Enter the divisors $" .. set(A) .. "$ of %d in the Hasse diagram of divisibility."):format(n)
      or ("Trage die Teiler $" .. set(A) .. "$ von %d in das Hasse-Diagramm der Teilbarkeit ein."):format(n),
    "\\setsHasse[solution]{A={" .. join(A) .. "}}{x teilt y}", {}
end

------------------------------------------------------------------------
-- 5. Mengen bilden
------------------------------------------------------------------------
function tasks.powerset(r, en, m, q)
  local k = tonumber(r.case) or r.int(2, 3)
  local E = r.some(r.pick({ { "1", "2", "3", "4", "5" }, { "a", "b", "c", "x", "y" } }), math.min(k, 4))
  table.sort(E)
  local n = r.int(5, 10)
  return en and ("Write down the power set of $M=" .. set(E) .. "$. How many subsets does a set with %d elements have?"):format(n)
      or ("Gib die Potenzmenge von $M=" .. set(E) .. "$ an. Wie viele Teilmengen hat eine Menge mit %d Elementen?"):format(n),
    nil, { long(eq("\\mathcal{P}(M)", T.relations.powerset("{" .. join(E) .. "}")), "20em"), eq("2^{" .. n .. "}", tostring(1 << n)) }
end
function tasks.product(r, en, m, q)
  local a, b = r.int(2, 4), r.int(2, 3)
  local A, B = {}, {}
  for i = 1, a do A[i] = tostring(i) end
  for i = 1, b do B[i] = string.char(96 + i) end
  local s = "A={" .. join(A) .. "},B={" .. join(B) .. "}"
  return en and "Let $A=" .. set(A) .. "$ and $B=" .. set(B) .. "$. Draw the product $A\\times B$ and list its elements. How many are there?"
      or "Gegeben sind $A=" .. set(A) .. "$ und $B=" .. set(B) .. "$. Zeichne das Produkt $A\\times B$ und zähle seine Elemente auf. Wie viele sind es?",
    "\\setsProduct[solution]{" .. s .. "}", { picture = true, long(eq("A\\times B", T.relations.pairs(s, "")), "20em"), eq("|A\\times B|", T.relations.count(s, "")) }
end
function tasks.intervals(r, en, m, q)
  local x = { r.int(-5, -1) }
  for i = 2, 4 do x[i] = x[i - 1] + r.int(1, 3) end
  local nested = r.case == "nested" or not r.case and r.int(1, 4) == 1
  local function I(a, b) return r.pick({ "[", "(" }) .. a .. "," .. b .. r.pick({ "]", ")" }) end
  local A, B = nested and I(x[1], x[4]) or I(x[1], x[3]), nested and I(x[2], x[3]) or I(x[2], x[4])
  if r.int(1, 2) == 1 then A, B = B, A end
  local s, lg = "A=" .. A .. ",B=" .. B, en and "en" or "de"
  local function show(e) return T.relations.interval(s, e, q.intervals or "", lg) end
  local sol, ask, terms = { picture = true }, { "A \\cap B", "A \\cup B", "A \\setminus B" }, {}
  for i, e in ipairs(ask) do terms[i], sol[i] = "$" .. e .. "$", long(eq(e, show(e)), "6em") end
  local both = "$A=" .. show("A") .. "$" .. (en and " and " or " und ") .. "$B=" .. show("B") .. "$"
  return en and "Let " .. both .. ". Draw " .. enum(terms, en) .. " on the number line and write them as intervals."
      or "Gegeben sind " .. both .. ". Zeichne " .. enum(terms, en) .. " auf der Zahlengeraden ein und schreibe sie als Intervalle.",
    "\\setsInterval[solution,show={" .. join(ask) .. "}]{" .. s .. "}", sol
end

------------------------------------------------------------------------
-- 6. Teiler und Primfaktoren
------------------------------------------------------------------------
local function numbers(r, n, pool, max)      -- n Zahlen mit gemeinsamem Teiler, keine teilt eine andere
  local N = require("hhgym-base-divisors")
  for _ = 1, 200 do
    local L = {}
    for i = 1, n do L[i] = 1 end
    local g = r.pick({ 2, 3, 4, 5, 6, 6, 10, 12 })
    for i = 1, n do L[i] = g * r.pick(pool) end
    table.sort(L)
    local ok = L[n] <= max
    for i = 1, n do for j = i + 1, n do if L[j] % L[i] == 0 then ok = false end end end
    if ok then return L, N end
  end
  return n == 2 and { 12, 18 } or { 12, 18, 20 }, N
end
local function strings(L) local t = {} for i, x in ipairs(L) do t[i] = tostring(x) end return t end
function tasks.factors(r, en, m, q)
  local n = tonumber(r.case) == 3 and 3 or 2
  local L, N = numbers(r, n, { 2, 3, 4, 5, 6, 7, 9, 10, 14, 15 }, n == 2 and 180 or 100)
  local s, lg = join(L), en and "en" or "de"
  local sol = {}
  for i, x in ipairs(L) do sol[i] = long(eq(tostring(x), N.power(N.factors(x))), "7em") end
  local sep = en and "," or ";"
  sol[n + 1] = eq((en and "\\gcd" or "\\operatorname{ggT}") .. "(" .. join(L, sep) .. ")", tostring(N.gcd(L)))
  sol[n + 2] = eq((en and "\\operatorname{lcm}" or "\\operatorname{kgV}") .. "(" .. join(L, sep) .. ")", tostring(N.lcm(L)))
  sol.picture = true
  return en and "Write " .. enum(strings(L), en) .. " as products of primes and enter the prime factors in the Venn diagram. Find the greatest common divisor and the least common multiple."
      or "Zerlege " .. enum(strings(L), en) .. " in Primfaktoren und trage sie in das Venn-Diagramm ein. Bestimme den größten gemeinsamen Teiler und das kleinste gemeinsame Vielfache.",
    "\\setsFactors[solution,text=setssolutioncolor,radius=1.6]{" .. s .. "}", sol
end
function tasks.divisors(r, en, m, q)
  local mult = r.case == "multiples" or r.case ~= "divisors" and r.int(1, 2) == 2
  local L, N
  if mult then L, N = r.pick({ { 4, 6 }, { 6, 8 }, { 6, 9 }, { 8, 12 }, { 3, 5 }, { 10, 15 }, { 9, 12 }, { 4, 10 } }), require("hhgym-base-divisors")
  else L, N = numbers(r, 2, { 2, 3, 4, 5 }, 60) end
  local v = mult and N.lcm(L) or N.gcd(L)
  local max = mult and v * (v <= 24 and 2 or 1) + r.int(1, 3)
  local letter = mult and (en and "M" or "V") or (en and "D" or "T")
  local names = letter .. "_{" .. L[1] .. "}\\cap " .. letter .. "_{" .. L[2] .. "}"
  local both = {}
  for x = 1, mult and max or L[1] do
    if (mult and x % v == 0) or (not mult and v % x == 0) then both[#both + 1] = tostring(x) end
  end
  local a, b = L[1], L[2]
  local text
  if mult then
    text = en and ("Enter the multiples of %d and of %d up to %d in the Venn diagram. List the common multiples up to %d and find the least common multiple."):format(a, b, max, max)
      or ("Trage die Vielfachen von %d und von %d bis %d in das Venn-Diagramm ein. Gib die gemeinsamen Vielfachen bis %d und das kleinste gemeinsame Vielfache an."):format(a, b, max, max)
  else
    text = en and ("Enter the divisors of %d and of %d in the Venn diagram. List the common divisors and find the greatest common divisor."):format(a, b)
      or ("Trage die Teiler von %d und von %d in das Venn-Diagramm ein. Gib die gemeinsamen Teiler und den größten gemeinsamen Teiler an."):format(a, b)
  end
  local name = mult and (en and "\\operatorname{lcm}" or "\\operatorname{kgV}") or (en and "\\gcd" or "\\operatorname{ggT}")
  return text, "\\setsFactors[solution,text=setssolutioncolor,radius=1.8,show=" .. (mult and "multiples,max=" .. max or "divisors") .. "]{" .. join(L) .. "}",
    { picture = true, long(eq(names, set(both)), "8em"), eq(name .. "(" .. a .. (en and "," or ";") .. b .. ")", tostring(v)) }
end

------------------------------------------------------------------------
-- 7. Punktmengen der Ebene
------------------------------------------------------------------------
local function condition(r, kind)
  local rel = r.pick({ "<", "<=", ">", ">=" })
  local function plus(c) return c == 0 and "" or (c > 0 and "+" or "-") .. math.abs(c) end
  if kind == "line" then
    local k = r.pick({ 1, -1, 2, -2, 1, -1 })
    return "y" .. rel .. (k == 1 and "" or k == -1 and "-" or k) .. "x" .. plus(r.int(-2, 2))
  elseif kind == "side" then return r.pick({ "x", "y" }) .. rel .. r.int(-2, 2)
  elseif kind == "circle" then return "x^2+y^2" .. rel .. r.pick({ 4, 9, 9 })
  else return "y" .. rel .. "x^2" .. plus(r.int(-3, 0)) end
end
local pairings = { { "circle", "line" }, { "circle", "side" }, { "line", "line" }, { "parabola", "line" }, { "line", "side" }, { "parabola", "side" }, { "circle", "parabola" } }
local function planar(r, exprs)
  local I = require("hhgym-base-inequalities")
  for _ = 1, 60 do
    local p, e = r.pick(pairings), r.pick(exprs)
    local a, b = condition(r, p[1]), condition(r, p[2])
    local P = I.new({ a, b }, { -4, -4, 4, 4 }, nil, 60)
    local t = S.codes(S.parse(e, { "A", "B" }), 2)
    local s, cross = P:region(t).area, true
    for c = 0, 3 do if P:region({ [c] = true }).area < 1.5 then cross = false end end
    if cross and s > 3 and s < 45 then return a, b, e, P, t end
  end
end
function tasks.region(r, en, m, q)
  local a, b, e, P, t = planar(r, { "A \\cap B", "A \\cap B", "A \\setminus B", "A \\cup B" })
  local I = require("hhgym-base-inequalities")
  local names, inside, pts = { "P", "Q", "R" }, {}, {}
  local yes, no = {}, {}
  for x = -3, 3 do for y = -3, 3 do table.insert(t[P:code(x, y)] and yes or no, { x, y }) end end
  local pick = {}
  local k = math.min(#yes, #no > 1 and r.int(1, 2) or 3)
  for _, p in ipairs(r.some(yes, k)) do pick[#pick + 1] = { p, true } end
  for _, p in ipairs(r.some(no, 3 - #pick)) do pick[#pick + 1] = { p, false } end
  r.shuffle(pick)
  for i, p in ipairs(pick) do
    pts[i] = "$" .. names[i] .. (en and "=(" or "(") .. p[1][1] .. (en and "," or "\\mid ") .. p[1][2] .. ")$"
    if p[2] then inside[#inside + 1] = "$" .. names[i] .. "$" end
  end
  local what = "$" .. tex({ "A", "B" }, e, q) .. "$"
  local def = "$A=\\{(x,y)\\mid " .. I.tex(a) .. "\\}$" .. (en and " and " or " und ") .. "$B=\\{(x,y)\\mid " .. I.tex(b) .. "\\}$"
  return en and "Let " .. def .. ". Draw the set " .. what .. " in the coordinate system; dashed lines do not belong to it. Which of the points " .. enum(pts, en) .. " are in " .. what .. "?"
      or "Gegeben sind " .. def .. ". Zeichne die Menge " .. what .. " in das Koordinatensystem ein; Ränder, die nicht dazugehören, werden gestrichelt. Welche der Punkte " .. enum(pts, en) .. " liegen in " .. what .. "?",
    "\\begin{setsscene}[plane={A={" .. a .. "},B={" .. b .. "}},unit=0.6,grid,show sets=solution]\\setsFill[solution,sets solution fill]{" .. e .. "}\\setsDraw[solution]{" .. e .. "}\\end{setsscene}",
    { picture = true, word("in " .. what, #inside > 0 and join(inside, ", ") or (en and "none" or "keiner"), "5em") }
end
function tasks.describe(r, en, m, q)
  local a, b, e = planar(r, { "A \\cap B" })
  local I = require("hhgym-base-inequalities")
  return en and "Describe the coloured set of points with inequalities. Solid lines belong to it, dashed lines do not."
      or "Beschreibe die gefärbte Punktmenge mit Ungleichungen. Durchgezogene Ränder gehören dazu, gestrichelte nicht.",
    "\\begin{setsscene}[plane={A={" .. a .. "},B={" .. b .. "}},unit=0.6,grid,show sets=false]\\setsFill{" .. e .. "}\\setsDraw{" .. e .. "}\\end{setsscene}",
    { word(en and "Condition" or "Bedingung", "$" .. I.tex(a) .. "$" .. (en and " and " or " und ") .. "$" .. I.tex(b) .. "$", "12em") }
end

------------------------------------------------------------------------
-- 8. Zaehlen
------------------------------------------------------------------------
function tasks.counting(r, en, m, q)
  local n = tonumber(r.case) == 3 and 3 or tonumber(r.case) == 2 and 2 or r.int(2, 3)
  local N, c = letters(n), {}
  for k = 1, (1 << n) - 1 do c[k] = r.int(2, 12) end
  local function count(f) local s = 0 for k = 1, (1 << n) - 1 do if f(k) then s = s + c[k] end end return s end
  local L = {}
  local function add(e, mask) L[#L + 1] = { "\\lvert " .. tex(N, e, q) .. "\\rvert ", count(function(k) return k & mask == mask end) } end
  for i = 1, n do add(N[i], 1 << i - 1) end
  for i = 1, n do for j = i + 1, n do add(N[i] .. " \\cap " .. N[j], 1 << i - 1 | 1 << j - 1) end end
  if n == 3 then add(join(N, " \\cap "), 7) end
  L[#L + 1] = { "\\lvert " .. tex(N, join(N, " \\cup "), q) .. "\\rvert ", count(function() return true end) }
  local ask = r.pick(n == 2 and { 4, 3, 4 } or { 8, 7, 8 })      -- Vereinigung oder letzter Schnitt
  local given, sum = {}, {}
  for i, x in ipairs(L) do
    if i ~= ask then given[#given + 1] = "$" .. x[1] .. "=" .. x[2] .. "$" end
  end
  local function sgn(i) return i <= n and 1 or (i <= n + (n == 2 and 1 or 3)) and -1 or 1 end
  for i = 1, #L - 1 do if i ~= ask then sum[#sum + 1] = (sgn(i) > 0 and (#sum > 0 and "+" or "") or "-") .. L[i][2] end end
  local f = join(sum, "")
  if ask ~= #L then        -- der Schnitt ist gesucht
    f = n == 2 and f .. "-" .. L[#L][2] or L[#L][2] .. "-(" .. f .. ")"
  end
  local e = eq(L[ask][1], tostring(L[ask][2]))
  e.formula = f
  return en and "Let " .. enum(given, en) .. ". Find $" .. L[ask][1] .. "$." or "Gegeben sind " .. enum(given, en) .. ". Bestimme $" .. L[ask][1] .. "$.", nil, { e }
end

------------------------------------------------------------------------
-- 9. Unendliche Mengen (nur mit type, damit alte Blaetter ihre Aufgaben behalten)
------------------------------------------------------------------------
local I = require("hhgym-base-infinite")
function tasks.hotel(r, en, m, q)
  local kind = m.case and tostring(m.case) or r.pick({ "finite", "infinite", "rule" })
  local new, arg, rule, who, f
  if kind == "infinite" then
    new, arg, f = { infinite = true }, "infinite", "2n"
    who = en and "a bus with infinitely many guests arrives" or "kommt ein Bus mit unendlich vielen Gästen"
  elseif kind == "rule" then
    rule = r.pick({ "3n", "2n+1", "3n-1", "2n+2" })
    new, arg, f = { infinite = true }, "infinite", rule
    who = en and "a bus with infinitely many guests arrives" or "kommt ein Bus mit unendlich vielen Gästen"
  else
    local k = tonumber(m.case) or r.int(2, 5)
    new, arg, f = { count = k }, tostring(k), "n+" .. k
    who = k == 1 and (en and "one new guest arrives" or "kommt ein neuer Gast") or en and k .. " new guests arrive" or "kommen " .. k .. " neue Gäste"
  end
  local h = assert(I.hotel(new, rule))
  local g = r.int(11, 40)
  local function lives(z)
    if h.taken[z] then return (en and "hotel guest " or "Hotelgast ") .. h.taken[z] end
    for j, y in ipairs(h.free) do if y == z then return (en and "new guest " or "neuer Gast ") .. j end end
  end
  -- ein alter und bei unendlich vielen ein neuer Gast
  local z1 = h.old(r.int(6, 20))
  local z2 = new.infinite and h.new(r.int(5, 12)) or h.new(r.int(1, new.count))
  if z2 < z1 then z1, z2 = z2, z1 end
  return (en and "Hilbert's hotel has infinitely many rooms, all of them occupied. Now %s. Hotel guest $n$ moves to room $%s$, the new guests take the free rooms in order. Enter the guests in the lower row. Which room does hotel guest %d get? Who lives in room %d and who in room %d?"
      or "Hilberts Hotel hat unendlich viele Zimmer, alle sind belegt. Nun %s. Hotelgast $n$ zieht in Zimmer $%s$, die neuen Gäste beziehen der Reihe nach die freien Zimmer. Trage die Gäste in die untere Reihe ein. In welches Zimmer kommt Hotelgast %d? Wer wohnt in Zimmer %d und wer in Zimmer %d?"):format(who, f, g, z1, z2),
    "\\setsHotel[solution" .. (rule and ",rule={" .. rule .. "}" or "") .. "]{" .. arg .. "}",
    { picture = true, word((en and "hotel guest " or "Hotelgast ") .. g, (en and "room " or "Zimmer ") .. h.old(g), "5em"),
      word((en and "room " or "Zimmer ") .. z1, lives(z1), "7em"), word((en and "room " or "Zimmer ") .. z2, lives(z2), "7em") }
end
function tasks.enumerate(r, en, m, q)
  local kind = m.case and tostring(m.case) or r.pick({ "Z", "Q" })
  local function show(e) return e.q == 1 and tostring(e.p) or "\\tfrac{" .. e.p .. "}{" .. e.q .. "}" end
  if kind == "Z" then
    local n, z = r.int(20, 60), r.int(11, 40) * r.pick({ 1, -1 })
    return (en and "The integers are listed in the order $0, 1, -1, 2, -2, \\dots$ Complete the table. Which number is in place %d? In which place is $%d$?"
        or "Die ganzen Zahlen werden in der Reihenfolge $0;\\, 1;\\, -1;\\, 2;\\, -2;\\, \\dots$ aufgezählt. Ergänze die Tabelle. Welche Zahl steht auf Platz %d? Auf welchem Platz steht $%d$?"):format(n, z),
      "\\setsEnumerate[solution]{Z}",
      { picture = true, word((en and "place " or "Platz ") .. n, "$" .. I.nth("Z", n).p .. "$"), word("$" .. z .. "$", (en and "place " or "Platz ") .. I.index("Z", { p = z, q = 1 }), "5em") }
  end
  local L = I.list("Q+", 11, {})        -- alle im Gitter mit fuenf Zeilen sichtbar
  local a = r.int(5, 10)
  local b = r.int(5, 10)
  if b == a then b = 11 end
  return (en and "Cantor's path visits all positive fractions: from $\\tfrac{1}{1}$ to the right to $\\tfrac{2}{1}$, then along the diagonals, alternately downwards and upwards. Fractions that can be reduced are skipped. Draw the path. Which fraction is in place %d? In which place is $%s$?"
      or "Cantors Weg läuft durch alle positiven Brüche: von $\\tfrac{1}{1}$ nach rechts zu $\\tfrac{2}{1}$, dann entlang der Diagonalen, abwechselnd abwärts und aufwärts. Kürzbare Brüche werden übersprungen. Zeichne den Weg ein. Welcher Bruch steht auf Platz %d? Auf welchem Platz steht $%s$?"):format(a, "\\tfrac{" .. L[b].p .. "}{" .. L[b].q .. "}"),
    "\\setsEnumerate[solution]{Q^+}",
    { picture = true, word((en and "place " or "Platz ") .. a, "$" .. show(L[a]) .. "$"), word("$\\tfrac{" .. L[b].p .. "}{" .. L[b].q .. "}$", (en and "place " or "Platz ") .. b, "5em") }
end
function tasks.diagonal(r, en, m, q)
  local kind = m.case and tostring(m.case) or r.pick({ "numbers", "numbers", "sets" })
  if kind == "sets" then
    local t, D, sep = {}, {}, en and ", " or "; "
    for i = 1, 4 do
      local S, has = {}, false
      for x = 1, 4 do if r.int(0, 1) == 1 then S[#S + 1] = x; has = has or x == i end end
      t[i] = i .. "={" .. join(S) .. "}"
      if not has then D[#D + 1] = i end
    end
    return en and "The map $f$ assigns a subset to every element of $A=\\{1, 2, 3, 4\\}$. Find the set $D=\\{x\\in A\\mid x\\notin f(x)\\}$. Why does it not occur among the values of $f$?"
        or "Die Abbildung $f$ ordnet jedem Element von $A=\\{1; 2; 3; 4\\}$ eine Teilmenge zu. Bestimme die Menge $D=\\{x\\in A\\mid x\\notin f(x)\\}$. Warum kommt sie unter den Werten von $f$ nicht vor?",
      "\\setsCantor[solution]{" .. join(t) .. "}",
      { picture = true, long(eq("D", #D == 0 and "\\emptyset" or "\\{" .. join(D, sep) .. "\\}"), "7em") }
  end
  local seed, n = r.int(1, 9999), 6
  local L, x, on = T.infinite.rows("", n, n + 1, 10, seed), {}, {}
  -- a soll auf der Diagonale vorkommen; 0 und 9 fehlen, damit x nur eine Darstellung hat
  for i, d in ipairs(L) do if d[i] > 0 and d[i] < 9 then on[#on + 1] = d[i] end end
  local a = #on > 0 and r.pick(on) or 1
  local b = a < 8 and a + 1 or 1
  for i, d in ipairs(L) do x[i] = I.other(d[i], a, b) end
  return (en and "The list is supposed to contain all real numbers between 0 and 1. Use Cantor's diagonal argument to find a number $x$ that is missing: a $%d$ on the diagonal becomes $%d$, every other digit becomes $%d$."
      or "Die Liste soll alle reellen Zahlen zwischen 0 und 1 enthalten. Finde mit Cantors Diagonalverfahren eine Zahl $x$, die fehlt: Aus $%d$ auf der Diagonale wird $%d$, aus jeder anderen Ziffer $%d$."):format(a, b, a),
    ("\\setsDiagonal[solution,rows=%d,seed=%d,rule=%d/%d]{}"):format(n, seed, a, b),
    { picture = true, long(eq("x", "0" .. (en and "." or "{,}") .. join(x, "") .. "\\dots"), "7em") }
end

-- UpSet-Diagramme lesen oder aus Elementen zeichnen
local topics = {
  { de = { "Haustieren", "haben", "Hund", "Katze", "Vogel", "Fisch" }, en = { "pets", "have", "Dog", "Cat", "Bird", "Fish" } },
  { de = { "Sportarten", "nennen", "Fußball", "Tennis", "Turnen", "Judo" }, en = { "sports", "name", "Football", "Tennis", "Hockey", "Judo" } },
  { de = { "Instrumenten", "nennen", "Klavier", "Gitarre", "Geige", "Flöte" }, en = { "instruments", "name", "Piano", "Guitar", "Violin", "Flute" } },
}
function tasks.upset(r, en, m, q)
  local kind = m.case and tostring(m.case) or r.pick({ "read", "draw" })
  local function deg(k) local n = 0 while k > 0 do n = n + (k & 1); k = k >> 1 end return n end
  if kind == "draw" then
    local L = { {}, {}, {} }
    for i, x in ipairs(r.some({ 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12 }, 12)) do
      local k = i <= 7 and i or r.int(1, 7)              -- jeder Bereich mindestens einmal
      for j = 1, 3 do if k >> (j - 1) & 1 == 1 then table.insert(L[j], x) end end
    end
    local text, src, sol = {}, {}, {}
    for j = 1, 3 do
      table.sort(L[j])
      local N = string.char(64 + j)
      text[j] = "$" .. N .. "=\\{" .. join(L[j], (en and "," or ";") .. "\\,\\allowbreak ") .. "\\}$"
      src[j] = N .. "={" .. join(L[j]) .. "}"
      sol[j] = eq("\\lvert " .. N .. "\\rvert ", tostring(#L[j]))
    end
    sol.picture = true
    return (en and "Given are %s. Draw the bars of the UpSet diagram and write down the sizes of the sets. Each bar counts exactly the elements that are in the sets with dark dots and in no other set."
        or "Gegeben sind %s. Zeichne die Säulen des UpSet-Diagramms und schreibe die Größen der Mengen auf. Jede Säule zählt genau die Elemente, die in den Mengen mit dunklem Punkt und in keiner anderen liegen."):format(enum(text, en)),
      "\\setsUpset[solution,hide=bars,sort=degree]{" .. join(src) .. "}", sol
  end
  local C = r.pick(topics)[en and "en" or "de"]
  local n = tonumber(m.case) == 3 and 3 or 4
  local cell, pool = {}, {}
  for i = 0, n - 1 do cell[1 << i] = r.int(3, 9) end
  for k = 1, (1 << n) - 1 do if deg(k) == 2 then pool[#pool + 1] = k end end
  for _, k in ipairs(r.some(pool, n == 3 and 3 or 4)) do cell[k] = r.int(2, 6) end
  pool = {}
  for k = 1, (1 << n) - 1 do if deg(k) == 3 then pool[#pool + 1] = k end end
  for _, k in ipairs(r.some(pool, n == 3 and 1 or 2)) do cell[k] = r.int(1, 3) end
  local src, sum, one = {}, 0, 0
  for k = 1, (1 << n) - 1 do
    if cell[k] then
      local w = {}
      for i = 1, n do if k >> (i - 1) & 1 == 1 then w[#w + 1] = C[2 + i] end end
      src[#src + 1] = join(w, "&") .. "=" .. cell[k]
      sum = sum + cell[k]
      if deg(k) == 1 then one = one + cell[k] end
    end
  end
  -- Paar, das in mindestens zwei Saeulen vorkommt, falls es eines gibt
  local function count(mask) local s, c = 0, 0 for k, v in pairs(cell) do if k & mask == mask then s, c = s + v, c + 1 end end return s, c end
  local pairs2 = {}
  for i = 1, n do for j = i + 1, n do
    local _, c = count(1 << (i - 1) | 1 << (j - 1))
    if c >= 2 then pairs2[#pairs2 + 1] = { i, j } end
  end end
  if #pairs2 == 0 then pairs2[1] = { 1, 2 } end
  local p, a = r.pick(pairs2), r.int(1, n)
  local A, P1, P2 = C[2 + a], C[2 + p[1]], C[2 + p[2]]
  return (en and "Pupils were asked about their %s; several answers were allowed, and everybody gave at least one. How many pupils were asked? How many %s %s? How many %s both %s and %s? How many gave exactly one answer?"
      or "Jugendliche wurden nach ihren %s gefragt, mehrere Antworten waren erlaubt, mindestens eine hat jeder gegeben. Wie viele wurden befragt? Wie viele %s %s? Wie viele %s sowohl %s als auch %s? Wie viele haben genau eine Antwort gegeben?"):format(C[1], C[2], A, C[2], P1, P2),
    "\\setsUpset[sizes=false,sort=degree]{" .. join(src) .. "}",
    { word(en and "asked" or "befragt", tostring(sum)), word(A, tostring((count(1 << (a - 1))))),
      word(P1 .. (en and " and " or " und ") .. P2, tostring((count(1 << (p[1] - 1) | 1 << (p[2] - 1))))), word(en and "exactly one" or "genau eine", tostring(one)) }
end

local B = W.new{ stem = "sets", package = "hhgym-sets", tasks = tasks, warn = warn, special = D.set("hotel;enumerate;diagonal;upset"), keys = "expr",
  color = "setssolutioncolor", blank = "\\setsgap", separator = ";\\enspace " }
X.tasks, X.make = tasks, B.make

------------------------------------------------------------------------
-- 10. Zuordnen: Bilder A, B, ... zu Ausdruecken 1, 2, ...
------------------------------------------------------------------------
local cmd = { task = B.task, solution = B.solution, sheet = B.sheet }
local K_match = D.set("seed;columns;scene;solution")
function cmd.match(q, out)
  local m, rest = D.split(q.opts, K_match)
  local E = {}
  for _, e in ipairs(K.splittop(q.args[1])) do e = K.stripbraces(K.trim(e)) if e ~= "" then E[#E + 1] = e end end
  local n = #E
  if n > 26 then warn("setsMatch: hoechstens 26 Bilder") return end
  local N = used(join(E, " "))
  local P = {}
  for i = 1, n do P[i] = i end
  local r, same = W.dice(K.eval(m.seed or "1") or 1, "match"), true
  while same and n > 1 do      -- nicht in der Reihenfolge der Ausdruecke
    r.shuffle(P)
    for i = 1, n do same = same and P[i] == i end
  end
  local per = math.max(1, math.floor(K.eval(m.columns or "4") or 4))
  local look = m.scene and m.scene ~= true and K.stripbraces(m.scene) or (#N > 3 and "size=1.6,margin=0.45" or "radius=0.8,margin=0.25")
  local where = {}
  out:emit("\\par{\\centering")
  for i = 1, n do
    where[P[i]] = string.char(64 + i)
    out:emit("\\begin{tabular}{@{}c@{}}" .. scene(N, "\\setsFill" .. (rest ~= "" and "[" .. rest .. "]" or "") .. "{" .. E[P[i]] .. "}", look) ..
      "\\\\" .. string.char(64 + i) .. "\\end{tabular}" .. (i % per == 0 and "\\par\\medskip" or i < n and "\\quad" or ""))
  end
  out:emit("\\par}\\noindent")
  for i = 1, n do
    out:emit("\\mbox{(" .. i .. ") $" .. tex(N, E[i], q) .. "$: \\setsgap[1.2em]{" .. where[i] .. "}}" .. (i < n and "\\qquad " or "\\par"))
  end
end

function X.run(q)
  local out = D.output("sets")
  local ok, err = xpcall(function() cmd[q.cmd:sub(4)](q, out) end, debug.traceback)
  if not ok then warn("interner Fehler bei " .. q.cmd .. ": " .. tostring(err)); out = D.output("sets") end
  out:write(q)
end

return X
