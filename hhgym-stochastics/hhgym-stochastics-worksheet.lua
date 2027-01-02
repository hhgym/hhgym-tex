-- hhgym-stochastics-worksheet.lua -- Bibliothek worksheet: Zufallsaufgaben, Zuordnen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- X.run(q) schreibt LaTeX-Text: cmd = task, solution, sheet oder match.
-- Neuer Aufgabentyp: tasks.<name>(r, en, m, q) -> Text, Bild (LaTeX) oder nil, Liste der Ergebnisse
-- (siehe hhgym-base-worksheet.lua). Die Ergebnisse rechnen die Textbefehle des Pakets beim Setzen aus.
local X = {}
local K = require("hhgym-base")
local D = require("hhgym-base-draw")
local W = require("hhgym-base-worksheet")
local M = require("hhgym-stochastics")
local warn = M.warn
local fmt = K.fmt

------------------------------------------------------------------------
-- 1. Bausteine
------------------------------------------------------------------------
-- Dezimalzahl fuer den Mathematikmodus, Prozentangabe fuer Text und Optionen
local function dec(x, en) return (fmt(x):gsub("%.", en and "." or "{,}")) end
local function pct(x, en) return "$" .. dec(x, en) .. "\\stochpercent$" end
local function join(L, s) return table.concat(L, s or ",") end
-- Fragen a), b), c)
local function parts(L)
  if #L == 1 then return " " .. L[1] end
  local t = {}
  for i, s in ipairs(L) do t[i] = "\\mbox{" .. string.char(96 + i) .. ")}~" .. s end
  return " " .. join(t, " ")
end
-- Ergebnis aus einem Textbefehl: \stoch<cmd>Value und \stoch<cmd>Formula mit gleichen Angaben
local function res(part, sym, cmd, opts, expr, extra)
  return { part = part, sym = sym, value = "\\stoch" .. cmd .. "Value[" .. opts .. "]{" .. expr .. "}",
    full = "$\\displaystyle\\stoch" .. cmd .. "Formula[" .. opts .. (extra and "," .. extra or "") .. "]{" .. expr .. "}$" }
end
-- Ergebnis aus einem fertigen Ausdruck im Mathematikmodus
local function lit(part, sym, value, full)
  return { part = part, sym = sym, value = value, full = "$\\displaystyle " .. (full or sym .. "=" .. value) .. "$" }
end
-- P(A|B) in der Schreibweise des Dokuments
local function cond(a, b, q, en)
  local bar = q.notation == "bar" or q.notation ~= "index" and en
  return bar and "P(" .. a .. "\\mid " .. b .. ")" or "P_{" .. b .. "}(" .. a .. ")"
end

local gcd = require("hhgym-cas-real").gcd

local tasks = {}

------------------------------------------------------------------------
-- 2. Baeume und Tafeln
------------------------------------------------------------------------
-- Urne mit zwei Farben, zweimal ziehen; case = replace oder keep
function tasks.urn(r, en)
  local a, b = r.int(2, 7), r.int(2, 7)
  if a == b then b = b == 7 and 5 or b + 1 end
  local back = r.case and r.case == "replace" or not r.case and r.pick{ true, false }
  local model = "urn={r=" .. a .. ",b=" .. b .. "},draws=2" .. (back and "" or ",replace=false")
  local text = en and ("An urn contains " .. a .. " red ($r$) and " .. b .. " blue ($b$) balls. Two balls are drawn " ..
      (back and "with" or "without") .. " replacement. Complete the tree diagram and calculate the probability of these events:")
    or ("In einer Urne liegen " .. a .. " rote ($r$) und " .. b .. " blaue ($b$) Kugeln. Es wird zweimal " ..
      (back and "mit" or "ohne") .. " Zurücklegen gezogen. Ergänze das Baumdiagramm und berechne die Wahrscheinlichkeiten:")
  local L = en and { "$A$: both balls have the same colour,", "$B$: exactly one ball is red,", "$C$: at least one ball is blue." }
    or { "$A$: beide Kugeln haben dieselbe Farbe,", "$B$: genau eine Kugel ist rot,", "$C$: mindestens eine Kugel ist blau." }
  return text .. parts(L), "\\stochTree[" .. model .. ",gaps=all]", {
    res("a)", "P(A)", "", model .. ",format=fraction,name=A", "same"),
    res("b)", "P(B)", "", model .. ",format=fraction,name=B", "r=1"),
    res("c)", "P(C)", "", model .. ",format=fraction,name=C", "b>=1") }
end

-- Baum umkehren
function tasks.reverse(r, en, m, q)
  local a, b, c = r.int(2, 8), r.int(1, 9), r.int(1, 9)
  if b == c then c = 10 - b if c == b then c = 2 end end
  local model = "P(A)=" .. fmt(a / 10) .. ",P(B|A)=" .. fmt(b / 10) .. ",P(B|\\overline{A})=" .. fmt(c / 10)
  local text = en and ("The tree diagram with $P(A)=" .. dec(a / 10, en) .. "$, $" .. cond("B", "A", q, en) .. "=" .. dec(b / 10, en) ..
      "$ and $" .. cond("B", "\\overline{A}", q, en) .. "=" .. dec(c / 10, en) .. "$ is given. Complete the inverted tree diagram, in which $B$ comes first.")
    or ("Gegeben ist das Baumdiagramm mit $P(A)=" .. dec(a / 10, en) .. "$, $" .. cond("B", "A", q, en) .. "=" .. dec(b / 10, en) ..
      "$ und $" .. cond("B", "\\overline{A}", q, en) .. "=" .. dec(c / 10, en) .. "$. Ergänze das umgekehrte Baumdiagramm, das mit $B$ beginnt.")
  return text, "\\stochTree[" .. model .. ",format=decimal]\\qquad\\stochTree[" .. model .. ",reversed,gaps=all,format=decimal,digits=3]", {
    res(nil, "P(B)", "", model .. ",format=decimal", "P(B)"),
    res(nil, cond("A", "B", q, en), "", model .. ",format=decimal,digits=3", "P(A|B)"),
    res(nil, cond("A", "\\overline{B}", q, en), "", model .. ",format=decimal,digits=3", "P(A|\\overline{B})") }
end

-- Satz von Bayes in Sachzusammenhaengen; case = test, spam oder alarm
function tasks.bayes(r, en, m, q)
  local C = {
    test = { K = "K", T = "T", p = { 0.5, 1, 2, 3, 4, 5 }, s = { 90, 99 }, f = { 1, 9 },
      de = "%s der Bevölkerung haben eine Krankheit ($K$). Ein Test ist bei %s der Kranken positiv ($T$), aber auch bei %s der Gesunden.",
      en = "%s of the population have a disease ($K$). A test is positive ($T$) for %s of the sick, but also for %s of the healthy.",
      qde = { "ein zufällig gewählter Test positiv ist,", "eine Person mit positivem Test krank ist." },
      qen = { "a randomly chosen test is positive,", "a person with a positive test is sick." } },
    spam = { K = "S", T = "G", p = { 20, 30, 40, 50, 60 }, s = { 60, 90 }, f = { 1, 8 },
      de = "%s aller E-Mails sind Spam ($S$). Das Wort \\glqq Gewinn\\grqq{} steht ($G$) in %s der Spam-Mails und in %s der übrigen Mails.",
      en = "%s of all e-mails are spam ($S$). The word ``winner'' occurs ($G$) in %s of the spam mails and in %s of the other mails.",
      qde = { "eine Mail das Wort enthält,", "eine Mail mit diesem Wort Spam ist." },
      qen = { "a mail contains the word,", "a mail with this word is spam." } },
    alarm = { K = "E", T = "A", p = { 0.1, 0.2, 0.5, 1 }, s = { 92, 99 }, f = { 1, 4 },
      de = "In einer Nacht wird mit %s Wahrscheinlichkeit eingebrochen ($E$). Die Alarmanlage schlägt dann mit %s Wahrscheinlichkeit an ($A$), in ruhigen Nächten mit %s.",
      en = "A burglary ($E$) happens in a night with a probability of %s. In this case the alarm goes off ($A$) with a probability of %s, in quiet nights with %s.",
      qde = { "die Anlage in einer Nacht anschlägt,", "bei einem Alarm eingebrochen wird." },
      qen = { "the alarm goes off in a night,", "there is a burglary if the alarm goes off." } } }
  local c = C[r.case or r.pick{ "test", "spam", "alarm" }]
  if not c then warn("bayes: case = test, spam oder alarm") c = C.test end
  local p, s, f = r.pick(c.p), r.int(c.s[1], c.s[2]), r.int(c.f[1], c.f[2])
  local model = ("P(%s)=%s\\%%,P(%s|%s)=%d\\%%,P(%s|\\overline{%s})=%d\\%%"):format(c.K, fmt(p), c.T, c.K, s, c.T, c.K, f)
  local text = (en and c.en or c.de):format(pct(p, en), pct(s, en), pct(f, en)) ..
    (en and " Calculate the probability that" or " Berechne die Wahrscheinlichkeit, dass") .. parts(en and c.qen or c.qde)
  local o = model .. ",format=percent"
  return text, "\\stochTree[" .. o .. ",gaps=all]", {
    res("a)", "P(" .. c.T .. ")", "", o, "P(" .. c.T .. ")"),
    res("b)", cond(c.K, c.T, q, en), "", o, "P(" .. c.K .. "|" .. c.T .. ")") }
end

-- Vierfeldertafel mit Anzahlen
function tasks.table(r, en, m, q)
  local c = r.pick{
    { "S", "B", "Schülerinnen und Schülern", "treiben Sport im Verein ($S$)", "fahren mit dem Bus ($B$)", "beides trifft auf %d zu",
      "students", "do sports in a club ($S$)", "come by bus ($B$)", "both applies to %d" },
    { "H", "K", "Haushalten", "haben einen Hund ($H$)", "haben eine Katze ($K$)", "beide Tiere haben %d",
      "households", "have a dog ($H$)", "have a cat ($K$)", "%d have both" },
    { "M", "F", "Gästen", "bestellen das Menü ($M$)", "trinken einen Kaffee ($F$)", "beides bestellen %d",
      "guests", "order the menu ($M$)", "drink a coffee ($F$)", "%d order both" } }
  local n = r.pick{ 100, 120, 150, 200, 250 }
  local a = r.int(math.floor(n * 0.3 / 5) * 5, math.floor(n * 0.7 / 5) * 5, 5)
  local b = r.int(math.floor(n * 0.3 / 5) * 5, math.floor(n * 0.6 / 5) * 5, 5)
  local ab = r.int(math.max(5, a + b - n + 5), math.min(a, b) - 5)
  local A, B = c[1], c[2]
  local model = ("n(%s)=%d,n(%s)=%d,n(%s \\cap %s)=%d,total=%d"):format(A, a, B, b, A, B, ab, n)
  local text = en and ("Of " .. n .. " " .. c[7] .. ", " .. a .. " " .. c[8] .. " and " .. b .. " " .. c[9] .. "; " .. c[10]:format(ab) .. ". Complete the table and calculate:")
    or ("Von " .. n .. " " .. c[3] .. " gilt: " .. a .. " " .. c[4] .. ", " .. b .. " " .. c[5] .. ", " .. c[6]:format(ab) .. ". Ergänze die Vierfeldertafel und berechne:")
  local s1, s2, s3 = "P(\\overline{" .. A .. "} \\cap " .. B .. ")", cond(B, A, q, en), cond(A, B, q, en)
  local o = model .. ",format=percent,digits=1"
  return text .. parts{ "$" .. s1 .. "$,", "$" .. s2 .. "$,", "$" .. s3 .. "$." }, "\\stochTable[" .. model .. ",gaps=computed]", {
    res("a)", s1, "", o, s1), res("b)", s2, "", o, "P(" .. B .. "|" .. A .. ")"), res("c)", s3, "", o, "P(" .. A .. "|" .. B .. ")") }
end

-- Unabhaengigkeit; case = yes oder no
function tasks.independence(r, en)
  local a, b = 10 * r.int(2, 8), 10 * r.int(2, 8)
  local n, ab = 100, a * b / 100
  local yes = r.case and r.case == "yes" or not r.case and r.pick{ true, false }
  if not yes then
    local low, high = math.max(1, a + b - 99), math.min(a, b) - 1
    local s = r.pick{ -1, 1 } * r.int(2, 6)
    if ab + s < low or ab + s > high then s = -s end
    ab = math.floor(math.max(low, math.min(high, ab + s)))
    if ab == a * b / 100 then ab = ab + (ab < high and 1 or -1) end
  end
  local k = r.pick{ 1, 2, 5 }
  local model = ("n(A)=%d,n(B)=%d,n(A \\cap B)=%d,total=%d"):format(a * k, b * k, math.floor(ab) * k, n * k)
  local text = en and "Complete the table and check whether the events $A$ and $B$ are independent."
    or "Ergänze die Vierfeldertafel und prüfe, ob die Ereignisse $A$ und $B$ unabhängig sind."
  local yn = yes and (en and "independent" or "unabhängig") or (en and "dependent" or "abhängig")
  return text, "\\stochTable[" .. model .. ",gaps=computed]", { { label = en and "The events are" or "Die Ereignisse sind", text = yn, width = "6em",
    full = "$\\stochIndependence[" .. model .. ",format=decimal]{A}{B}$, " .. (en and "so the events are " or "die Ereignisse sind also ") .. yn .. "." } }
end

-- zwei Wuerfel; case = sum, max oder min
function tasks.dice(r, en)
  local case = r.case or r.pick{ "sum", "sum", "max", "min" }
  local k = case == "sum" and r.int(4, 11) or r.int(2, 5)
  local rel = r.pick(case == "sum" and { "=", "<=", ">=" } or { "=", "<=" })
  local model = "outcomes={1,...,6},draws=2,format=fraction"
  local names = en and { sum = "the sum of the numbers", max = "the larger of the two numbers", min = "the smaller of the two numbers" }
    or { sum = "die Augensumme", max = "die größere der beiden Zahlen", min = "die kleinere der beiden Zahlen" }
  if not names[case] then warn("dice: case = sum, max oder min") case = "sum" end
  local how = en and { ["="] = "exactly", ["<="] = "at most", [">="] = "at least" } or { ["="] = "genau", ["<="] = "höchstens", [">="] = "mindestens" }
  local text = en and ("Two dice are thrown. Mark the outcomes of the event $E$ in the table: " .. names[case] .. " is " .. how[rel] .. " " .. k .. ". Then calculate $P(E)$.")
    or ("Zwei Würfel werden geworfen. Markiere in der Tabelle die Ergebnisse zum Ereignis $E$: " .. names[case] .. " beträgt " .. how[rel] .. " " .. k .. ". Berechne dann $P(E)$.")
  local ev = case .. rel .. k
  local count = 0
  for i = 1, 6 do for j = 1, 6 do
    local x = case == "sum" and i + j or math[case == "sum" and "max" or case](i, j)
    if rel == "=" and x == k or rel == "<=" and x <= k or rel == ">=" and x >= k then count = count + 1 end
  end end
  return text, "\\hhgymIfSolutions{\\stochOutcomes[outcomes={1,...,6},draws=2,highlight={" .. ev .. "}]}{\\stochOutcomes[outcomes={1,...,6},draws=2]}", (function()
    local L = { { sym = "P(E)", value = "\\stochValue[" .. model .. "]{" .. ev .. "}", full = "$\\displaystyle P(E)=" .. (gcd(count, 36) > 1 and "\\frac{" .. count .. "}{36}=" or "") .. "\\stochValue[" .. model .. "]{" .. ev .. "}$" } }
    L.picture = true
    return L
  end)()
end

------------------------------------------------------------------------
-- 3. Abzaehlen
------------------------------------------------------------------------
-- case = code, podium, team, shelf, word oder flags
function tasks.counting(r, en)
  local case = r.case or r.pick{ "code", "podium", "team", "shelf", "word", "flags" }
  local text, o
  if case == "code" then
    local n, k = r.pick{ 6, 8, 10 }, r.int(3, 5)
    text = en and ("A code consists of " .. k .. " digits. There are " .. n .. " digits on the keypad, and a digit may occur several times. How many codes are there?")
      or ("Ein Code besteht aus " .. k .. " Ziffern. Auf dem Tastenfeld gibt es " .. n .. " Ziffern, jede darf mehrfach vorkommen. Wie viele Codes gibt es?")
    o = "n=" .. n .. ",k=" .. k .. ",order,repetition"
  elseif case == "podium" then
    local n, k = r.int(8, 20), r.int(3, 4)
    text = en and ("In a race with " .. n .. " runners, the first " .. k .. " places receive different prizes. In how many ways can the prizes be awarded?")
      or ("Bei einem Lauf mit " .. n .. " Teilnehmenden gibt es für die ersten " .. k .. " Plätze verschiedene Preise. Wie viele Verteilungen der Preise sind möglich?")
    o = "n=" .. n .. ",k=" .. k .. ",order"
  elseif case == "team" then
    local n, k = r.int(12, 28), r.int(3, 6)
    text = en and ("A class of " .. n .. " students chooses a team of " .. k .. ". How many different teams are possible?")
      or ("Aus einer Klasse mit " .. n .. " Personen wird ein Team aus " .. k .. " Personen gewählt. Wie viele verschiedene Teams sind möglich?")
    o = "n=" .. n .. ",k=" .. k
  elseif case == "shelf" then
    local n = r.int(4, 9)
    text = en and ("In how many ways can " .. n .. " different books be arranged on a shelf?")
      or ("Auf wie viele Arten lassen sich " .. n .. " verschiedene Bücher nebeneinander ins Regal stellen?")
    o = "n=" .. n
  elseif case == "word" then
    local w = r.pick(en and { "BANANA", "PEPPER", "LETTER", "COFFEE", "SUMMER" } or { "ANANAS", "KAFFEE", "TENNIS", "PAPPEL", "SOMMER" })
    text = en and ("How many different arrangements do the letters of the word " .. w .. " have?")
      or ("Wie viele verschiedene Anordnungen haben die Buchstaben des Wortes " .. w .. "?")
    o = "word=" .. w
  else
    if case ~= "flags" then warn("counting: case = code, podium, team, shelf, word oder flags") end
    local n, k = r.int(4, 8), r.int(3, 6)
    text = en and ("An ice cream parlour offers " .. n .. " flavours. A cup contains " .. k .. " scoops, a flavour may be chosen several times. How many different cups are possible, if the order does not matter?")
      or ("Eine Eisdiele bietet " .. n .. " Sorten an. Ein Becher enthält " .. k .. " Kugeln, eine Sorte darf mehrfach gewählt werden. Wie viele verschiedene Becher gibt es, wenn die Reihenfolge keine Rolle spielt?")
    o = "n=" .. n .. ",k=" .. k .. ",repetition"
  end
  return text, nil, { { text = "$\\stochCounting[" .. o .. "]{number}$", label = en and "Number" or "Anzahl", width = "5em",
    full = "$\\displaystyle\\stochCounting[" .. o .. "]{formula}$" } }
end

-- Ziehen ohne Zuruecklegen
function tasks.sampling(r, en)
  local N = r.pick{ 20, 25, 30, 40, 50 }
  local K1, n = r.int(3, 6), r.int(3, 6)
  local k = r.int(1, 2)
  local v = "hypergeometric={N=" .. N .. ",M=" .. K1 .. ",n=" .. n .. "},digits=4,format=decimal"
  local text = en and ("A delivery of " .. N .. " light bulbs contains " .. K1 .. " defective ones. " .. n .. " bulbs are tested at random without replacement. $X$ is the number of defective bulbs among them. Calculate the probability that")
    or ("In einer Lieferung von " .. N .. " Lampen sind " .. K1 .. " defekt. Es werden " .. n .. " Lampen zufällig ohne Zurücklegen geprüft. $X$ ist die Anzahl der defekten Lampen darunter. Berechne die Wahrscheinlichkeit, dass")
  local L = en and { "exactly " .. k .. (k == 1 and " tested bulb is" or " tested bulbs are") .. " defective,", "at least one tested bulb is defective." }
    or { "genau " .. k .. (k == 1 and " geprüfte Lampe defekt ist," or " geprüfte Lampen defekt sind,"), "mindestens eine geprüfte Lampe defekt ist." }
  return text .. parts(L), nil, { res("a)", "P(X=" .. k .. ")", "", v, "P(X=" .. k .. ")"), res("b)", "P(X\\ge 1)", "", v, "P(X>=1)") }
end

------------------------------------------------------------------------
-- 4. Zufallsgroessen
------------------------------------------------------------------------
local contexts = {
  { "Eine Basketballspielerin trifft beim Freiwurf mit der Wahrscheinlichkeit %s. Sie wirft %d-mal.", "Treffer",
    "A basketball player hits a free throw with probability %s and throws %d times.", "hits", { 0.6, 0.7, 0.75, 0.8 } },
  { "Ein Anteil von %s einer Blumensorte blüht rot. Es werden %d Samen gesät.", "rote Blumen",
    "A share of %s of a kind of flower blossoms red. %d seeds are sown.", "red flowers", { 0.2, 0.25, 0.3, 0.4 } },
  { "Ein Glücksrad zeigt mit der Wahrscheinlichkeit %s einen Gewinn. Es wird %d-mal gedreht.", "Gewinne",
    "A wheel of fortune shows a win with probability %s and is spun %d times.", "wins", { 0.1, 0.2, 0.3, 0.4 } },
}
local function context(r, en, n)
  local c = r.pick(contexts)
  local p = r.pick(c[5])
  return (en and c[3] or c[1]):format("$" .. dec(p, en) .. "$", n) .. (en and " $X$ is the number of " .. c[4] .. "." or " $X$ ist die Anzahl der " .. ({ Treffer = "Treffer", ["rote Blumen"] = "roten Blumen", Gewinne = "Gewinne" })[c[2]] .. "."), p
end

-- Binomialverteilung
function tasks.binomial(r, en)
  local n = r.pick{ 10, 12, 15, 20 }
  local text, p = context(r, en, n)
  local mu = n * p
  local k = math.floor(mu + 0.5) + r.int(-1, 1)
  local a = math.max(1, math.floor(mu) - r.int(1, 2))
  local b = math.min(n - 1, math.ceil(mu) + r.int(1, 2))
  local v = "binomial={n=" .. n .. ",p=" .. fmt(p) .. "},format=decimal,digits=4"
  text = text .. (en and " Calculate" or " Berechne") .. parts{ "$P(X=" .. k .. ")$,", "$P(X\\le " .. a .. ")$,", "$P(" .. a .. "\\le X\\le " .. b .. ")$." }
  return text, nil, { res("a)", "P(X=" .. k .. ")", "", v, "P(X=" .. k .. ")"),
    res("b)", "P(X\\le " .. a .. ")", "", v, "P(X<=" .. a .. ")"),
    res("c)", "P(" .. a .. "\\le X\\le " .. b .. ")", "", v, "P(" .. a .. "<=X<=" .. b .. ")") }
end

-- Erwartungswert, Standardabweichung und Sigma-Umgebung
function tasks.sigma(r, en)
  local n = r.pick{ 50, 100, 150, 200, 400 }
  local text, p = context(r, en, n)
  local v = "binomial={n=" .. n .. ",p=" .. fmt(p) .. "},format=decimal"
  local mu, s = n * p, math.sqrt(n * p * (1 - p))
  local a, b = math.ceil(mu - 2 * s - 1e-9), math.floor(mu + 2 * s + 1e-9)
  text = text .. (en and " Calculate" or " Berechne") .. parts(en and { "the expected value and the standard deviation,", "the probability that $X$ differs from the expected value by at most $2\\sigma$." }
    or { "Erwartungswert und Standardabweichung,", "die Wahrscheinlichkeit, dass $X$ höchstens um $2\\sigma$ vom Erwartungswert abweicht." })
  local sol = { res("a)", "\\mu", "", v, "E(X)"), res(nil, "\\sigma", "", v .. ",digits=2", "sigma(X)"),
    res("b)", "P(" .. a .. "\\le X\\le " .. b .. ")", "", v .. ",digits=4", "P(" .. a .. "<=X<=" .. b .. ")") }
  sol[3].full = "$P(" .. a .. "\\le X\\le " .. b .. ")\\approx " .. sol[3].value .. "$"
  sol.picture = true
  return text, "\\hhgymIfSolutions{\\stochPlot[binomial={n=" .. n .. ",p=" .. fmt(p) .. "},mark={" .. a .. ".." .. b .. "},width=8cm,height=4.2cm]}{}", sol
end

-- dreimal mindestens
function tasks.trials(r, en)
  local p, name = table.unpack(r.pick{ { "1/6", "sechs" }, { "0.1" }, { "0.05" }, { "0.2" }, { "0.02" }, { "0.25" }, { "0.3" } })
  local s = r.pick{ 0.9, 0.95, 0.99 }
  local text
  if name then
    text = en and ("How many times must a die be thrown at least, so that a six occurs at least once with a probability of at least " .. pct(100 * s, en) .. "?")
      or ("Wie oft muss man einen Würfel mindestens werfen, um mit einer Wahrscheinlichkeit von mindestens " .. pct(100 * s, en) .. " mindestens eine Sechs zu werfen?")
  else
    text = en and ("Every ticket wins with probability $" .. dec(tonumber(p), en) .. "$. How many tickets must be bought at least, so that there is at least one winning ticket with a probability of at least " .. pct(100 * s, en) .. "?")
      or ("Jedes Los gewinnt mit der Wahrscheinlichkeit $" .. dec(tonumber(p), en) .. "$. Wie viele Lose muss man mindestens kaufen, um mit einer Wahrscheinlichkeit von mindestens " .. pct(100 * s, en) .. " mindestens einen Gewinn zu haben?")
  end
  return text, nil, { { sym = "n", value = "\\stochTrials[p=" .. p .. "]{" .. fmt(s) .. "}", full = "$\\displaystyle\\stochTrials[p=" .. p .. ",formula]{" .. fmt(s) .. "}$" } }
end

-- Gluecksspiel: Verteilung und Erwartungswert
function tasks.game(r, en)
  local n = r.pick{ 6, 8, 10, 12 }
  local a = r.int(1, 2)
  local b = r.int(2, 3)
  local win, small = r.int(4, 10), r.int(1, 3)
  local stake = r.int(1, 3)
  local function money(x) return "$" .. x .. "$~" .. (en and "euros" or "Euro") end
  local text = en and ("A wheel of fortune has " .. n .. " equal sectors. " .. a .. (a == 1 and " sector pays " or " sectors pay ") .. money(win) .. ", " .. b .. " sectors pay " .. money(small) .. ", the others pay nothing. One game costs " .. money(stake) .. ". $X$ is the gain after subtracting the stake. Complete the table. Calculate the expected value and decide whether the game is fair.")
    or ("Ein Glücksrad hat " .. n .. " gleich große Felder. " .. (a == 1 and "Ein Feld zahlt " or a .. " Felder zahlen ") .. money(win) .. " aus, " .. b .. " Felder zahlen " .. money(small) .. " aus, die übrigen nichts. Ein Spiel kostet " .. money(stake) .. ". $X$ ist der Gewinn nach Abzug des Einsatzes. Ergänze die Tabelle. Berechne den Erwartungswert und entscheide, ob das Spiel fair ist.")
  local v = ("values={%d=%d/%d,%d=%d/%d,%d=%d/%d}"):format(-stake, n - a - b, n, small - stake, b, n, win - stake, a, n)
  local E = a * win + b * small - stake * n
  local word = E == 0 and (en and "fair" or "fair") or (en and (E > 0 and "not fair, the player is favoured" or "not fair, the player is at a disadvantage") or (E > 0 and "nicht fair, sondern günstig für die spielende Person" or "nicht fair, sondern ungünstig für die spielende Person"))
  return text, "\\stochDistributionTable[" .. v .. ",format=fraction,gaps=all]", { res(nil, "E(X)", "", v .. ",format=fraction", "E(X)"),
    { label = en and "The game is" or "Das Spiel ist", text = word, width = "9em", full = (en and "The game is " or "Das Spiel ist ") .. word .. "." } }
end

-- Normalverteilung
function tasks.normal(r, en)
  local c = r.pick{ { "Die Körpergröße (in cm) einer Personengruppe", "The height (in cm) of a group of people", 170, 180, 1, { 6, 7, 8 } },
    { "Die Füllmenge (in ml) einer Abfüllanlage", "The filling quantity (in ml) of a bottling plant", 498, 505, 1, { 2, 3, 4 } },
    { "Die Brenndauer (in Stunden) einer Lampensorte", "The burning time (in hours) of a kind of lamp", 900, 1200, 50, { 50, 80, 100 } } }
  local mu, s = r.int(c[3], c[4], c[5]), r.pick(c[6])
  local a, b = mu - r.pick{ 0.5, 1, 1.5 } * s, mu + r.pick{ 0.5, 1, 1.5, 2 } * s
  local q = r.pick{ 0.9, 0.95, 0.99 }
  local v = "normal={mu=" .. mu .. ",sigma=" .. s .. "},format=decimal,digits=4"
  local text = (en and c[2] or c[1]) .. (en and " is normally distributed" or " ist normalverteilt") .. " (" .. "$\\mu=" .. mu .. "$, $\\sigma=" .. s .. "$)." ..
    (en and " Calculate" or " Berechne") .. parts{ "$P(X\\le " .. dec(b, en) .. ")$,", "$P(" .. dec(a, en) .. "\\le X\\le " .. dec(b, en) .. ")$,",
      en and "the value $x$ with $P(X\\le x)=" .. dec(q, en) .. "$." or "den Wert $x$ mit $P(X\\le x)=" .. dec(q, en) .. "$." }
  local sol = { res("a)", "P(X\\le " .. dec(b, en) .. ")", "", v, "P(X<=" .. fmt(b) .. ")"),
    res("b)", "P(" .. dec(a, en) .. "\\le X\\le " .. dec(b, en) .. ")", "", v, "P(" .. fmt(a) .. "<=X<=" .. fmt(b) .. ")"),
    lit("c)", "x", "\\stochValue[normal={mu=" .. mu .. ",sigma=" .. s .. "},digits=2]{quantile(X," .. fmt(q) .. ")}") }
  sol[3].full = sol[3].full:gsub("x=", "x\\approx ", 1)
  sol.picture = true
  return text, "\\hhgymIfSolutions{\\stochPlot[normal={mu=" .. mu .. ",sigma=" .. s .. "},mark={" .. fmt(a) .. ".." .. fmt(b) .. "},width=7cm,height=4cm]}{}", sol
end

------------------------------------------------------------------------
-- 5. Beurteilende Statistik
------------------------------------------------------------------------
-- einseitiger Binomialtest; case = left oder right
function tasks.test(r, en)
  local n = r.pick{ 50, 100, 200 }
  local p0 = r.pick{ 0.1, 0.2, 0.25, 0.3, 0.4, 0.5 }
  local side = r.case or r.pick{ "left", "right" }
  local d = r.pick{ 0.05, 0.1 }
  if side == "left" and p0 <= 0.1 then d = 0.05 end
  local p1 = side == "left" and p0 - d or p0 + d
  local alpha = r.pick{ 0.05, 0.01 }
  local t = "n=" .. n .. ",p0=" .. fmt(p0) .. ",p1=" .. fmt(p1) .. ",alpha=" .. fmt(alpha) .. ",side=" .. side
  local text = en and ("The hypothesis $H_0$: $p" .. (side == "left" and "\\ge " or "\\le ") .. dec(p0, en) .. "$ is tested with a sample of size $n=" .. n .. "$ at the significance level " .. pct(100 * alpha, en) .. ". $X$ is the number of successes. Determine")
    or ("Die Hypothese $H_0$: $p" .. (side == "left" and "\\ge " or "\\le ") .. dec(p0, en) .. "$ wird mit einer Stichprobe vom Umfang $n=" .. n .. "$ auf dem Signifikanzniveau " .. pct(100 * alpha, en) .. " getestet. $X$ ist die Anzahl der Treffer. Bestimme")
  text = text .. parts(en and { "the rejection region $K$,", "the actual probability $\\alpha$ of a type~I error,", "the probability $\\beta$ of a type~II error, if in fact $p=" .. dec(p1, en) .. "$." }
    or { "den Ablehnungsbereich $K$,", "die tatsächliche Wahrscheinlichkeit $\\alpha$ für den Fehler 1.~Art,", "die Wahrscheinlichkeit $\\beta$ für den Fehler 2.~Art, wenn in Wirklichkeit $p=" .. dec(p1, en) .. "$ ist." })
  local function T(x) return "\\stochTestText[" .. t .. "]{" .. x .. "}" end
  local function FF(x) return "$\\displaystyle\\stochTestFormula[" .. t .. "]{" .. x .. "}$" end
  local sol = { { part = "a)", sym = "K", value = T("region"), full = "$K=" .. T("region") .. "$", width = "7em" },
    { part = "b)", sym = "\\alpha", value = T("alpha"), full = FF("alpha") }, { part = "c)", sym = "\\beta", value = T("beta"), full = FF("beta") } }
  return text, nil, sol
end

local zs = { [90] = 1.64, [95] = 1.96, [99] = 2.58 }      -- wie in der Schule ueblich gerundet
-- Prognoseintervall
function tasks.prognosis(r, en)
  local n = r.pick{ 100, 200, 300, 400, 500, 1000 }
  local p = r.pick{ 0.1, 0.2, 0.25, 0.3, 0.4, 0.5, 0.6 }
  local level = r.pick{ 90, 95, 99 }
  local o = "n=" .. n .. ",p=" .. fmt(p) .. ",z=" .. fmt(zs[level])
  local text = en and ("The probability of a success is $p=" .. dec(p, en) .. "$. Which numbers of successes are to be expected in a sample of size $n=" .. n .. "$ with a probability of about " .. pct(level, en) .. "? Use the radius $" .. dec(zs[level], en) .. "\\,\\sigma$.")
    or ("Die Trefferwahrscheinlichkeit ist $p=" .. dec(p, en) .. "$. Welche Trefferzahlen sind in einer Stichprobe vom Umfang $n=" .. n .. "$ mit einer Wahrscheinlichkeit von etwa " .. pct(level, en) .. " zu erwarten? Benutze den Radius $" .. dec(zs[level], en) .. "\\,\\sigma$.")
  return text, nil, { { text = "$\\stochInterval[" .. o .. "]{integers}$", label = en and "Expected numbers" or "Erwartete Trefferzahlen", width = "8em",
    full = "$\\displaystyle\\stochInterval[" .. o .. "]{formula}$, " .. (en and "so the numbers " or "also die Trefferzahlen ") .. "$\\stochInterval[" .. o .. "]{integers}$" } }
end

-- Konfidenzintervall und Umfang
function tasks.confidence(r, en)
  local n = r.pick{ 200, 400, 500, 800, 1000 }
  local k = math.floor(n * r.int(15, 60) / 100)
  local level = r.pick{ 90, 95, 99 }
  local len = r.pick{ 0.02, 0.04, 0.05 }
  local o = "n=" .. n .. ",k=" .. k .. ",z=" .. fmt(zs[level]) .. ",method=wald"
  local text = en and ("In a survey, " .. k .. " of " .. n .. " people answered \\emph{yes}.")
    or ("Bei einer Umfrage antworteten " .. k .. " von " .. n .. " Personen mit \\emph{Ja}.")
  text = text .. parts(en and { "Calculate an approximate " .. pct(level, en) .. " confidence interval for the true proportion $p$ (factor $" .. dec(zs[level], en) .. "$, with $h$ instead of $p$ under the root).",
      "How many people must be asked, so that the interval is not longer than $" .. dec(len, en) .. "$ in any case?" }
    or { "Berechne näherungsweise ein " .. pct(level, en) .. "-Konfidenzintervall für den wahren Anteil $p$ (Faktor $" .. dec(zs[level], en) .. "$, mit $h$ statt $p$ unter der Wurzel).",
      "Wie viele Personen muss man befragen, damit das Intervall in jedem Fall höchstens die Länge $" .. dec(len, en) .. "$ hat?" })
  local s = "length=" .. fmt(len) .. ",z=" .. fmt(zs[level])
  return text, nil, { { part = "a)", text = "$\\stochInterval[" .. o .. "]{interval}$", label = en and "interval" or "Intervall", width = "8em", full = "$\\displaystyle\\stochInterval[" .. o .. "]{formula}$" },
    { part = "b)", sym = "n", value = "\\stochSampleSize[" .. s .. "]{n}", full = "$\\displaystyle\\stochSampleSize[" .. s .. "]{formula}$" } }
end

------------------------------------------------------------------------
-- 6. Daten
------------------------------------------------------------------------
local function values(r, n, a, b)
  local L = {}
  for i = 1, n do L[i] = math.floor((r.int(a, b) + r.int(a, b)) / 2 + 0.5) end
  return L
end
-- Haeufigkeitstabelle und Kennzahlen
function tasks.data(r, en)
  local n = r.pick{ 20, 25 }
  local L = values(r, n, 0, 6)
  local d = "values={" .. join(L) .. "}"
  local text = en and ("The number of books read in one year in a group: " .. join(L, ", ") .. ". Complete the frequency table and calculate the mean, the median and the standard deviation.")
    or ("Anzahl der gelesenen Bücher in einem Jahr in einer Gruppe: " .. join(L, ", ") .. ". Ergänze die Häufigkeitstabelle und berechne Mittelwert, Median und Standardabweichung.")
  local o = d .. ",digits=2"
  local sol = { res(nil, "\\overline{x}", "Data", o, "mean"), res(nil, en and "\\text{median}" or "\\text{Median}", "Data", o, "median"), res(nil, "s", "Data", o, "sd") }
  sol[3].full = "$s\\approx " .. sol[3].value .. "$"
  sol[1].full = "$\\overline{x}=\\frac{" .. (function() local s = 0 for _, v in ipairs(L) do s = s + v end return s end)() .. "}{" .. n .. "}=" .. sol[1].value .. "$"
  sol[2].full = "$" .. sol[2].sym .. "=" .. sol[2].value .. "$"
  return text, "\\stochFrequencyTable[" .. d .. ",show={absolute,percent},gaps=all]", sol
end

-- Boxplot zeichnen
function tasks.boxplot(r, en)
  local n = r.pick{ 11, 13, 15, 16 }
  local L = values(r, n, 1, 20)
  local d = "values={" .. join(L) .. "}"
  local text = en and ("The points of a test are given: " .. join(L, ", ") .. ". Determine minimum, lower quartile, median, upper quartile and maximum and draw a box plot.")
    or ("Gegeben sind die Punkte einer Klassenarbeit: " .. join(L, ", ") .. ". Bestimme Minimum, unteres Quartil, Median, oberes Quartil und Maximum und zeichne einen Boxplot.")
  local sol = {}
  for i, k in ipairs{ { "\\text{Min}", "min" }, { "Q_1", "q1" }, { en and "\\text{Median}" or "\\text{Median}", "median" }, { "Q_3", "q3" }, { "\\text{Max}", "max" } } do
    sol[i] = lit(nil, k[1], "\\stochDataValue[" .. d .. "]{" .. k[2] .. "}")
  end
  sol.picture = true
  return text, "\\hhgymIfSolutions{\\stochBoxplot[" .. d .. ",range={0..20},width=8cm]}{}", sol
end

-- Regressionsgerade
function tasks.regression(r, en)
  local n = r.int(5, 6)
  local a, b = r.pick{ 0.5, 1, 1.5, 2, -0.5, -1 }, 0
  local x, y = {}, {}
  b = a < 0 and r.int(8, 12) or r.int(1, 4)
  for i = 1, n do x[i] = i; y[i] = math.max(0, math.floor((a * i + b + r.int(-6, 6) / 10) * 10 + 0.5) / 10) end
  local X1, Y1 = {}, {}
  for i = 1, n do X1[i] = fmt(x[i]) Y1[i] = fmt(y[i]) end
  local d = "x={" .. join(X1) .. "},y={" .. join(Y1) .. "}"
  local head, row1, row2 = "", "$x$", "$y$"
  for i = 1, n do head = head .. "c" row1 = row1 .. "&$" .. x[i] .. "$" row2 = row2 .. "&$" .. dec(y[i], en) .. "$" end
  local x0 = n + r.int(1, 3)
  local text = (en and "Measurements are given: " or "Gegeben sind Messwerte: ") .. "\\begin{tabular}{c|" .. head .. "}" .. row1 .. "\\\\\\hline " .. row2 .. "\\end{tabular}. " ..
    (en and "Calculate the regression line $y=mx+b$ and the correlation coefficient. Which value does the line predict for $x=" .. x0 .. "$?"
      or "Berechne die Ausgleichsgerade $y=mx+b$ und den Korrelationskoeffizienten. Welchen Wert sagt die Gerade für $x=" .. x0 .. "$ voraus?")
  local function v(k, dig) return "\\stochDataValue[" .. d .. ",digits=" .. dig .. "]{" .. k .. "}" end
  local function ap(sym, val) return { sym = sym, value = val, full = "$" .. sym .. "\\approx " .. val .. "$" } end
  local sol = { ap("m", v("slope", 3)), ap("b", v("intercept", 3)), ap("r", v("correlation", 3)), ap("y(" .. x0 .. ")", v("predict " .. x0, 2)) }
  sol.picture = true
  return text, "\\hhgymIfSolutions{\\stochScatter[" .. d .. ",fit,equation=false,width=7cm,height=4.5cm]}{\\stochScatter[" .. d .. ",width=7cm,height=4.5cm]}", sol
end

------------------------------------------------------------------------
-- 7. Markow-Ketten
------------------------------------------------------------------------
-- Matrix wie im Dokument ueblich: deutsch spaltenweise, englisch zeilenweise
local function twostate(a, b, en)
  if not en then return ("states={A,B},matrix={{%s,%s},{%s,%s}},convention=columns"):format(fmt(a), fmt(1 - b), fmt(1 - a), fmt(b)) end
  return ("states={A,B},matrix={{%s,%s},{%s,%s}},convention=rows"):format(fmt(a), fmt(1 - a), fmt(1 - b), fmt(b))
end
function tasks.chain(r, en)
  local a, b = r.int(5, 9), r.int(2, 8)
  if a + b == 10 then b = b + 1 end
  a, b = a / 10, b / 10
  local c = twostate(a, b, en) .. ",start=A"
  local text = en and ("Customers choose shop $A$ or $B$ every week. " .. pct(100 * a, en) .. " of the customers of $A$ and " .. pct(100 * b, en) .. " of the customers of $B$ stay with their shop, the others change. Complete the transition graph. At the beginning all customers are in $A$. Calculate")
    or ("Die Kundschaft wählt jede Woche Laden $A$ oder $B$. Von der Kundschaft von $A$ bleiben " .. pct(100 * a, en) .. ", von der Kundschaft von $B$ bleiben " .. pct(100 * b, en) .. " bei ihrem Laden, die übrigen wechseln. Ergänze den Übergangsgraphen. Am Anfang sind alle bei $A$. Berechne")
  text = text .. parts(en and { "the distribution after two weeks,", "the stationary distribution." } or { "die Verteilung nach zwei Wochen,", "die stationäre Verteilung." })
  local d = c .. ",format=decimal"
  return text, "\\stochChainGraph[" .. d .. ",gaps=all]", {
    { part = "a)", sym = "P(X_2=A)", value = "\\stochChainValue[" .. d .. "]{P(X_2=A)}", full = "$\\displaystyle\\stochChainFormula[" .. d .. "]{distribution 2}$" },
    { part = "b)", sym = "P(A)", value = "\\stochChainValue[" .. c .. ",format=fraction]{stationary A}", full = "$\\displaystyle\\stochChainFormula[" .. c .. ",format=fraction]{stationary}$" } }
end

-- Irrfahrt mit absorbierenden Raendern
function tasks.absorbing(r, en)
  local n = r.int(3, 4)
  local s = r.int(1, n - 1)
  local p = r.pick{ "1/2", "1/3", "2/3", "1/4", "2/5" }
  local c = "walk=0.." .. n .. ",p=" .. p .. ",start=" .. s .. ",format=fraction"
  local P = "$\\stochfrac{" .. p:gsub("/", "}{") .. "}$"
  local text = en and ("A player starts with " .. s .. " " .. (s == 1 and "euro" or "euros") .. ". In every round one euro is won with probability " .. P .. ", otherwise one euro is lost. The game ends with 0 or " .. n .. " euros. Calculate")
    or ("Ein Spiel beginnt mit " .. s .. " Euro. In jeder Runde gewinnt man mit der Wahrscheinlichkeit " .. P .. " einen Euro, sonst verliert man einen Euro. Das Spiel endet bei 0 oder " .. n .. " Euro. Berechne")
  text = text .. parts(en and { "the probability of reaching " .. n .. " euros,", "the mean number of rounds." } or { "die Wahrscheinlichkeit, " .. n .. " Euro zu erreichen,", "die mittlere Zahl der Runden." })
  return text, "\\stochChainGraph[" .. c .. ",gaps=all]", {
    res("a)", "h_{" .. s .. "}", "Chain", c, "reach " .. n .. " from " .. s), res("b)", "m_{" .. s .. "}", "Chain", c, "steps from " .. s) }
end

------------------------------------------------------------------------
-- 8. Zwei Zufallsgroessen, Vermutungen, weitere Verteilungen (nur mit type)
------------------------------------------------------------------------
local special = {}
-- gemeinsame Verteilung, Kovarianz, Unabhaengigkeit; case = yes oder no
function special.joint(r, en)
  local yes = r.case and r.case == "yes" or not r.case and r.pick{ true, false }
  local a = r.pick{ 2, 3, 4, 5, 6, 7, 8 }
  local b = r.pick{ { 2, 3, 5 }, { 5, 3, 2 }, { 3, 4, 3 }, { 2, 6, 2 }, { 4, 2, 4 }, { 1, 5, 4 } }
  local R = { {}, {} }                       -- in Hundertsteln
  for k = 1, 3 do R[1][k], R[2][k] = a * b[k], (10 - a) * b[k] end
  if not yes then
    local i, k = r.pick{ { 1, 2 }, { 1, 3 }, { 2, 3 } }, nil
    i, k = i[1], i[2]
    local d = r.int(1, math.max(1, math.min(R[1][i], R[2][k], 8) - 1))
    R[1][i], R[2][i], R[1][k], R[2][k] = R[1][i] - d, R[2][i] + d, R[1][k] + d, R[2][k] - d
  end
  local X1, Y1 = r.pick{ { 0, 1 }, { 1, 2 }, { -1, 1 } }, r.pick{ { 0, 1, 2 }, { 1, 2, 3 }, { -1, 0, 1 }, { 0, 2, 4 } }
  local rows = {}
  for i = 1, 2 do local z = {} for k = 1, 3 do z[k] = fmt(R[i][k] / 100) end rows[i] = "{" .. join(z) .. "}" end
  local j = "joint={X={" .. join(X1) .. "},Y={" .. join(Y1) .. "},table={" .. join(rows) .. "}}"
  local text = (en and "The table shows the joint distribution of $X$ and $Y$. Add the marginal distributions."
    or "Die Tabelle zeigt die gemeinsame Verteilung von $X$ und $Y$. Ergänze die Randverteilungen.") ..
    parts(en and { "Calculate $E(X)$ and $E(Y)$.", "Calculate the covariance.", "Are $X$ and $Y$ independent?" }
      or { "Berechne $E(X)$ und $E(Y)$.", "Berechne die Kovarianz.", "Sind $X$ und $Y$ unabhängig?" })
  local o = j .. ",digits=4"
  local yn = yes and (en and "independent" or "unabhängig") or (en and "dependent" or "abhängig")
  return text, "\\stochJointTable[" .. j .. ",gaps=computed]", {
    res("a)", "E(X)", "Joint", o, "E(X)"), res(nil, "E(Y)", "Joint", o, "E(Y)"), res("b)", "\\operatorname{Cov}(X,Y)", "Joint", o, "Cov(X,Y)"),
    { part = "c)", label = "$X$, $Y$", text = yn, width = "6em", full = "$\\stochJointFormula[" .. o .. "]{independent}$, " .. (en and "so they are " or "also ") .. yn .. "." } }
end

-- Verteilung der Summe zweier Gluecksraeder
function special.sum(r, en)
  local function wheel()
    local n = r.pick{ 2, 3, 4 }
    local a = r.int(1, n - 1)
    return r.int(0, 2), a, n
  end
  local x, a, n = wheel()
  local y, b, k = wheel()
  local dx, dy = r.int(1, 2), r.int(1, 2)
  local j = ("joint={X={values={%d=%d/%d,%d=%d/%d}},Y={values={%d=%d/%d,%d=%d/%d}}}"):format(x, a, n, x + dx, n - a, n, y, b, k, y + dy, k - b, k)
  local v = "function=X+Y," .. j .. ",variable=S,format=fraction"
  local function w(name, u, p, q, d) return "$P(" .. name .. "=" .. u .. ")=\\stochfrac{" .. p // gcd(p, q) .. "}{" .. q // gcd(p, q) .. "}$" .. (en and " and " or " und ") .. "$P(" .. name .. "=" .. u + d .. ")=\\stochfrac{" .. (q - p) // gcd(q - p, q) .. "}{" .. q // gcd(q - p, q) .. "}$" end
  local c = x + y + math.min(dx, dy)
  local text = (en and "Two wheels of fortune are spun independently of each other. The first one shows $X$ with " .. w("X", x, a, n, dx) .. ", the second one shows $Y$ with " .. w("Y", y, b, k, dy) .. ". Let $S=X+Y$. Complete the table."
    or "Zwei Glücksräder werden unabhängig voneinander gedreht. Das erste zeigt $X$ mit " .. w("X", x, a, n, dx) .. ", das zweite zeigt $Y$ mit " .. w("Y", y, b, k, dy) .. ". Es ist $S=X+Y$. Ergänze die Tabelle.") ..
    parts(en and { "Calculate $P(S\\ge " .. c .. ")$.", "Calculate $E(S)$ and $V(S)$." } or { "Berechne $P(S\\ge " .. c .. ")$.", "Berechne $E(S)$ und $V(S)$." })
  return text, "\\stochDistributionTable[" .. v .. ",gaps=all]", { res("a)", "P(S\\ge " .. c .. ")", "", v, "P(S>=" .. c .. ")"),
    res("b)", "E(S)", "", v, "E(S)"), res(nil, "V(S)", "", v, "V(S)") }
end

-- Vermutung mit jeder Beobachtung aendern; case = coin, test oder urn
function special.update(r, en, m, q)
  local case = r.case or r.pick{ "coin", "test", "urn" }
  if case ~= "coin" and case ~= "test" and case ~= "urn" then warn("update: case = coin, test oder urn") case = "coin" end
  local b, text, h, seen
  local n = 2
  if case == "test" then
    local p, s, f = r.pick{ 0.5, 1, 2, 5 }, r.int(90, 98), r.int(2, 9)
    b = ("test={prevalence=%s\\%%,sensitivity=%d\\%%,false=%d\\%%},data={+,+},format=percent"):format(fmt(p), s, f)
    h, seen = "K", "+,+"
    text = en and ("$" .. "%s of the population have a disease ($K$). A test is positive for %s of the sick and for %s of the healthy. A person is tested twice, and the results are independent of each other for a given state of health. Both tests are positive.")
      or "%s der Bevölkerung haben eine Krankheit ($K$). Ein Test ist bei %s der Kranken und bei %s der Gesunden positiv. Eine Person wird zweimal getestet, die Ergebnisse sind bei gleichem Gesundheitszustand unabhängig voneinander. Beide Tests sind positiv."
    text = text:gsub("^%$", ""):format(pct(p, en), pct(s, en), pct(f, en))
  elseif case == "coin" then
    n = 3
    local g, p = r.pick{ 0.6, 0.7, 0.75, 0.8, 0.9 }, r.pick{ 0.1, 0.2, 0.25, 0.5 }
    local H, Z = en and "H" or "K", en and "T" or "Z"
    local L = r.pick{ { H, H, H }, { H, H, Z }, { H, Z, H } }
    h, seen = "G", join(L)
    b = "hypotheses={G,\\overline{G}},prior={" .. fmt(p) .. "," .. fmt(1 - p) .. "},p={" .. fmt(g) .. ",0.5},outcomes={" .. H .. "," .. Z .. "},data={" .. seen .. "},format=decimal"
    text = en and ("A coin is loaded ($G$) with probability $" .. dec(p, en) .. "$ and then shows heads ($H$) with probability $" .. dec(g, en) .. "$. Otherwise it is fair. It is tossed three times and shows $" .. seen .. "$.")
      or ("Eine Münze ist mit der Wahrscheinlichkeit $" .. dec(p, en) .. "$ gezinkt ($G$) und zeigt dann mit der Wahrscheinlichkeit $" .. dec(g, en) .. "$ Kopf ($K$). Sonst ist sie fair. Sie wird dreimal geworfen und zeigt $" .. seen .. "$.")
  else
    local a, c = r.int(5, 8), r.int(2, 4)
    local L = r.pick{ { "r", "r" }, { "r", "b" }, { "b", "b" } }
    h, seen = "A", join(L)
    b = "hypotheses={A,B},p={" .. a .. "/10," .. c .. "/10},outcomes={r,b},data={" .. seen .. "},format=fraction"
    text = en and ("Urn $A$ contains " .. a .. " red ($r$) and " .. 10 - a .. " blue ($b$) balls, urn $B$ contains " .. c .. " red and " .. 10 - c .. " blue ones. An urn is chosen at random. Two balls are drawn from it with replacement, with the result $" .. seen .. "$.")
      or ("Urne $A$ enthält " .. a .. " rote ($r$) und " .. 10 - a .. " blaue ($b$) Kugeln, Urne $B$ enthält " .. c .. " rote und " .. 10 - c .. " blaue. Eine Urne wird zufällig gewählt. Daraus werden zwei Kugeln mit Zurücklegen gezogen, das Ergebnis ist $" .. seen .. "$.")
  end
  text = text .. (en and " Complete the table: how does the probability of $" .. h .. "$ change with every observation?" or " Ergänze die Tabelle: Wie ändert sich die Wahrscheinlichkeit für $" .. h .. "$ mit jeder Beobachtung?")
  local L = {}
  for k = 1, n do
    local o = b .. ",step=" .. k
    local short = {}
    for s in seen:gmatch("[^,]+") do if #short < k then short[#short + 1] = s end end
    L[k] = res(nil, cond(h, join(short), q, en), "Belief", o, "posterior " .. h)
  end
  return text, "\\stochBeliefTable[" .. b .. ",gaps=all]", L
end

-- Poisson-Verteilung
function special.poisson(r, en)
  local c = r.pick{ { "In einer Telefonzentrale gehen im Mittel %s Anrufe pro Stunde ein.", "A call centre receives %s calls per hour on average.", "Anrufe", "calls" },
    { "An einer Kreuzung kommen im Mittel %s Autos pro Minute an.", "%s cars per minute arrive at a crossroads on average.", "Autos", "cars", "Minute" },
    { "Ein Zählrohr registriert im Mittel %s Zerfälle pro Sekunde.", "A Geiger counter registers %s decays per second on average.", "Zerfälle", "decays", "Sekunde" } }
  local unit = c[5] or "Stunde"
  local uen = ({ Stunde = "hour", Minute = "minute", Sekunde = "second" })[unit]
  local l = r.pick{ 1.5, 2, 2.5, 3, 4, 5 }
  local k, a, t = r.int(1, 4), math.floor(l) + r.int(0, 2), r.int(2, 3)
  local v = "poisson=" .. fmt(l) .. ",format=decimal,digits=4"
  local v2 = "poisson=" .. fmt(l * t) .. ",variable=Y,format=decimal,digits=4"
  local text = (en and c[2] or c[1]):format("$" .. dec(l, en) .. "$") .. (en and " The number $X$ is Poisson distributed. Calculate the probability that" or " Die Anzahl $X$ ist Poisson-verteilt. Berechne die Wahrscheinlichkeit für") ..
    parts(en and { "there are exactly " .. k .. " in one " .. uen .. ",", "there are more than " .. a .. " in one " .. uen .. ",", "there are at most " .. t .. " in " .. t .. " " .. uen .. "s ($Y$)." }
      or { "genau " .. k .. " in einer " .. unit .. ",", "mehr als " .. a .. " in einer " .. unit .. ",", "höchstens " .. t .. " in " .. t .. " " .. unit .. "n ($Y$)." })
  return text, nil, { res("a)", "P(X=" .. k .. ")", "", v, "P(X=" .. k .. ")"), res("b)", "P(X>" .. a .. ")", "", v, "P(X>" .. a .. ")"), res("c)", "P(Y\\le " .. t .. ")", "", v2, "P(Y<=" .. t .. ")") }
end

-- Warten auf den ersten Treffer
function special.geometric(r, en)
  local p = r.pick{ "1/6", "0.1", "0.2", "0.25", "0.3", "0.05" }
  local k = r.int(2, 6)
  local v = "geometric={p=" .. p .. "},format=decimal,digits=4"
  local pt = p == "1/6" and "$\\stochfrac{1}{6}$" or "$" .. dec(tonumber(p), en) .. "$"
  local text = (en and "Every packet contains a prize with probability " .. pt .. ". Packets are opened one after the other until the first prize appears. $X$ is the number of the packet with the first prize. Calculate"
    or "Jede Packung enthält mit der Wahrscheinlichkeit " .. pt .. " einen Gewinn. Es wird nacheinander geöffnet, bis der erste Gewinn kommt. $X$ ist die Nummer der Packung mit dem ersten Gewinn. Berechne") ..
    parts{ "$P(X=" .. k .. ")$,", "$P(X\\le " .. k .. ")$,", "$E(X)$." }
  local sol = { res("a)", "P(X=" .. k .. ")", "", v, "P(X=" .. k .. ")"), res("b)", "P(X\\le " .. k .. ")", "", v, "P(X<=" .. k .. ")"), res("c)", "E(X)", "", v, "E(X)") }
  sol[2].full = "$\\displaystyle P(X\\le " .. k .. ")=1-\\left(1-" .. pt:gsub("%$", "") .. "\\right)^{" .. k .. "}\\approx " .. sol[2].value .. "$"
  return text, nil, sol
end

-- Lebensdauer mit Exponentialverteilung
function special.exponential(r, en)
  local mean = r.pick{ 2, 4, 5, 8, 10 }
  local s, t = r.int(1, 4), r.int(2, 6)
  local v = "exponential=1/" .. mean .. ",format=decimal,digits=4"
  local text = (en and "The lifetime $X$ of a component (in years) is exponentially distributed with mean $" .. mean .. "$. Calculate the probability that"
    or "Die Lebensdauer $X$ eines Bauteils (in Jahren) ist exponentialverteilt mit dem Mittelwert $" .. mean .. "$. Berechne") ..
    parts(en and { "it fails within " .. t .. " years,", "a component that has already worked for " .. s .. (s == 1 and " year" or " years") .. " works for at least " .. t .. " more years.", "After what time have half of the components failed?" }
      or { "die Wahrscheinlichkeit, dass es in den ersten " .. t .. " Jahren ausfällt,", "die Wahrscheinlichkeit, dass es nach " .. s .. (s == 1 and " Jahr" or " Jahren") .. " Betrieb noch mindestens " .. t .. " Jahre hält,", "die Zeit, nach der die Hälfte der Bauteile ausgefallen ist." })
  local sol = { res("a)", "P(X\\le " .. t .. ")", "", v, "P(X<=" .. t .. ")"), res("b)", en and "P(X\\ge " .. s + t .. "\\mid X\\ge " .. s .. ")" or "P_{X\\ge " .. s .. "}(X\\ge " .. s + t .. ")", "", v, "P(X>=" .. s + t .. "|X>=" .. s .. ")"),
    { part = "c)", sym = "t", value = "\\stochValue[" .. v .. ",digits=2]{median(X)}", full = "$t=" .. mean .. "\\ln 2\\approx\\stochValue[" .. v .. ",digits=2]{median(X)}$" } }
  sol.picture = true
  return text, "\\hhgymIfSolutions{\\stochPlot[" .. v .. ",mark={X<=" .. t .. "},width=7cm,height=4cm]}{}", sol
end

-- Dichte mit Parameter; case = linear oder quadratic
function special.density(r, en)
  local case = r.case or r.pick{ "linear", "quadratic" }
  local a = r.pick{ 2, 3, 4, 5, 6 }
  local b = r.int(1, a - 1)
  local function fr(p, q)
    p, q = math.floor(p), math.floor(q)
    local g = gcd(p, q)
    return q == g and tostring(p // g) or "\\stochfrac{" .. p // g .. "}{" .. q // g .. "}"
  end
  local lin = case == "linear"
  if not lin and case ~= "quadratic" then warn("density: case = linear oder quadratic") end
  local f = lin and "c\\cdot x" or "c\\cdot x\\cdot(" .. a .. "-x)"
  local cq = lin and { 2, a * a } or { 6, a ^ 3 }
  local prim = lin and "\\stochfrac{x^2}{2}" or (a == 2 and "" or a % 2 == 0 and a // 2 or "\\stochfrac{" .. a .. "}{2}") .. "x^2-\\stochfrac{x^3}{3}"
  local all = lin and fr(a * a, 2) or fr(a ^ 3, 6)
  local pb = lin and { b * b, a * a } or { 3 * a * b * b - 2 * b ^ 3, a ^ 3 }
  local e = lin and { 2 * a, 3 } or { a, 2 }
  local text = (en and "The function $f(x)=" .. f .. "$ for $0\\le x\\le " .. a .. "$ and $f(x)=0$ otherwise is to be a probability density function." or
    "Die Funktion $f(x)=" .. f .. "$ für $0\\le x\\le " .. a .. "$ und $f(x)=0$ sonst soll eine Dichte sein.") ..
    parts(en and { "Determine $c$.", "Calculate $P(X\\le " .. b .. ")$.", "Calculate $E(X)$." } or { "Bestimme $c$.", "Berechne $P(X\\le " .. b .. ")$.", "Berechne $E(X)$." })
  local c = fr(cq[1], cq[2])
  local sol = { lit("a)", "c", c, "\\int_0^{" .. a .. "}f(x)\\,dx=c\\cdot\\left[" .. prim .. "\\right]_0^{" .. a .. "}=c\\cdot " .. all .. "=1\\iff c=" .. c),
    lit("b)", "P(X\\le " .. b .. ")", fr(pb[1], pb[2]), "P(X\\le " .. b .. ")=\\int_0^{" .. b .. "}f(x)\\,dx=" .. fr(pb[1], pb[2])),
    lit("c)", "E(X)", fr(e[1], e[2]), "E(X)=\\int_0^{" .. a .. "}x\\cdot f(x)\\,dx=" .. fr(e[1], e[2])) }
  sol.picture = true
  local d = "density={" .. (lin and "2*x/" .. a * a or "6*x*(" .. a .. "-x)/" .. a * a * a) .. "},domain={0.." .. a .. "}"
  return text, "\\hhgymIfSolutions{\\stochPlot[" .. d .. ",mark={X<=" .. b .. "},width=7cm,height=4cm]}{}", sol
end

-- Kenngroessen mit Schiefe
function special.skewness(r, en)
  local x = r.some({ 0, 1, 2, 3, 4, 6 }, 3)
  table.sort(x)
  local p = r.pick{ { 0.5, 0.3, 0.2 }, { 0.2, 0.3, 0.5 }, { 0.6, 0.3, 0.1 }, { 0.1, 0.4, 0.5 }, { 0.25, 0.5, 0.25 }, { 0.7, 0.2, 0.1 } }
  local v = ("values={%d=%s,%d=%s,%d=%s},format=decimal"):format(x[1], fmt(p[1]), x[2], fmt(p[2]), x[3], fmt(p[3]))
  local text = (en and "The table shows the distribution of $X$. Calculate the expected value, the standard deviation and the skewness. Is the distribution skewed to the left or to the right?"
    or "Die Tabelle zeigt die Verteilung von $X$. Berechne Erwartungswert, Standardabweichung und Schiefe. Ist die Verteilung linksschief oder rechtsschief?")
  local mu, s3 = 0, 0
  for i = 1, 3 do mu = mu + x[i] * p[i] end
  for i = 1, 3 do s3 = s3 + (x[i] - mu) ^ 3 * p[i] end
  local w = math.abs(s3) < 1e-9 and (en and "symmetric" or "symmetrisch") or s3 > 0 and (en and "skewed to the right" or "rechtsschief") or (en and "skewed to the left" or "linksschief")
  local sk = res(nil, en and "\\text{skewness}" or "\\text{Schiefe}", "", v, "skewness(X)")
  return text, "\\stochDistributionTable[" .. v .. "]", { res(nil, "E(X)", "", v, "E(X)"), res(nil, "\\sigma(X)", "", v, "sigma(X)"), sk,
    { label = en and "The distribution is" or "Die Verteilung ist", text = w, width = "8em", full = (en and "The distribution is " or "Die Verteilung ist ") .. w .. "." } }
end

------------------------------------------------------------------------
-- 9. Pruefungsaufgaben: ein Sachverhalt, mehrere Teile (nur mit type)
------------------------------------------------------------------------
local exams = {}
local function testtext(t, w) return "\\stochTestText[" .. t .. "]{" .. w .. "}" end
-- Produktion mit zwei Maschinen
function exams.factory(r, en, q)
  local c = r.pick{ { 60, 2, 7, 4 }, { 70, 2, 12, 5 }, { 80, 1, 6, 2 }, { 75, 2, 6, 3 }, { 50, 1, 5, 3 }, { 90, 1, 11, 2 } }
  local p = c[4] / 100
  local n = r.pick{ 50, 100 }
  local k = math.max(1, math.floor(n * p + 0.5))
  local N = r.pick{ 200, 300 }
  local tree = ("P(A)=%d\\%%,P(D|A)=%d\\%%,P(D|\\overline{A})=%d\\%%,format=percent"):format(c[1], c[2], c[3])
  local v = "binomial={n=" .. n .. ",p=" .. fmt(p) .. "},format=decimal,digits=4"
  local t = "n=" .. N .. ",p0=" .. fmt(p) .. ",alpha=0.05,side=right"
  local text = en and ("A company produces screws. Machine $A$ makes " .. pct(c[1], en) .. " of them, the rest comes from machine $B$. " .. pct(c[2], en) .. " of the screws from $A$ and " .. pct(c[3], en) .. " of those from $B$ are defective ($D$).")
    or ("Ein Betrieb stellt Schrauben her. " .. pct(c[1], en) .. " kommen von Maschine $A$, der Rest von Maschine $B$. Von $A$ sind " .. pct(c[2], en) .. " der Schrauben defekt ($D$), von $B$ sind es " .. pct(c[3], en) .. ".")
  text = text .. parts(en and { "Show that " .. pct(c[4], en) .. " of all screws are defective.", "A screw is defective. Calculate the probability that it comes from $A$.",
      n .. " screws are packed in a box. Calculate the probability that at most " .. k .. " of them are defective ($X$).", "How many screws must be taken at least, so that there is at least one defective one with a probability of at least " .. pct(95, en) .. "?",
      "After some time the company suspects that the share of defective screws has risen. It tests $H_0$: $p\\le " .. dec(p, en) .. "$ with " .. N .. " screws at the " .. pct(5, en) .. " level. Determine the decision rule." }
    or { "Zeige, dass insgesamt " .. pct(c[4], en) .. " der Schrauben defekt sind.", "Eine Schraube ist defekt. Berechne die Wahrscheinlichkeit, dass sie von $A$ kommt.",
      "In einer Schachtel sind " .. n .. " Schrauben. Berechne die Wahrscheinlichkeit, dass höchstens " .. k .. " davon defekt sind ($X$).", "Wie viele Schrauben muss man mindestens entnehmen, um mit einer Wahrscheinlichkeit von mindestens " .. pct(95, en) .. " mindestens eine defekte zu finden?",
      "Später vermutet der Betrieb, dass der Anteil defekter Schrauben gestiegen ist. Er testet $H_0$: $p\\le " .. dec(p, en) .. "$ mit " .. N .. " Schrauben auf dem Niveau " .. pct(5, en) .. ". Bestimme den Ablehnungsbereich." })
  return text, "\\stochTree[" .. tree .. ",gaps=all]", { res("a)", "P(D)", "", tree, "P(D)"), res("b)", cond("A", "D", q, en), "", tree, "P(A|D)"), res("c)", "P(X\\le " .. k .. ")", "", v, "P(X<=" .. k .. ")"),
    { part = "d)", sym = "n", value = "\\stochTrials[p=" .. fmt(p) .. "]{0.95}", full = "$\\displaystyle\\stochTrials[p=" .. fmt(p) .. ",formula]{0.95}$" },
    { part = "e)", sym = "K", value = testtext(t, "region"), width = "7em", full = "$K=" .. testtext(t, "region") .. "$" } }
end
-- Umfrage vor einer Wahl
function exams.election(r, en)
  local p = r.pick{ 0.3, 0.35, 0.4, 0.45 }
  local n = r.pick{ 25, 50 }
  local k = math.floor(n * p) + r.int(1, 3)
  local N = r.pick{ 500, 800, 1000 }
  local h = math.floor(N * (p + r.pick{ -0.03, 0.02, 0.04 }) + 0.5)
  local len = r.pick{ 0.02, 0.04 }
  local v = "binomial={n=" .. n .. ",p=" .. fmt(p) .. "},format=decimal,digits=4"
  local I = "n=" .. N .. ",p=" .. fmt(p) .. ",z=1.96"
  local c = "n=" .. N .. ",k=" .. h .. ",z=1.96,method=wald"
  local s = "length=" .. fmt(len) .. ",z=1.96"
  local text = en and ("At the last election a party received " .. pct(100 * p, en) .. " of the votes.") or ("Eine Partei erhielt bei der letzten Wahl " .. pct(100 * p, en) .. " der Stimmen.")
  text = text .. parts(en and { n .. " voters are chosen at random. Calculate the probability that at least " .. k .. " of them voted for the party ($X$).",
      "Assume that nothing has changed. Which numbers of supporters are to be expected with a probability of about " .. pct(95, en) .. " in a survey of " .. N .. " people (radius $1.96\\,\\sigma$)?",
      "In the survey, " .. h .. " of " .. N .. " people name the party. Calculate an approximate " .. pct(95, en) .. " confidence interval (with $h$ instead of $p$ under the root).",
      "How many people must be asked, so that such an interval is not longer than $" .. dec(len, en) .. "$ in any case?" }
    or { n .. " Personen, die gewählt haben, werden zufällig ausgewählt. Berechne die Wahrscheinlichkeit, dass mindestens " .. k .. " davon für die Partei gestimmt haben ($X$).",
      "Angenommen, die Stimmung ist unverändert. Mit welchen Anzahlen ist bei einer Umfrage unter " .. N .. " Personen mit einer Wahrscheinlichkeit von etwa " .. pct(95, en) .. " zu rechnen (Radius $1{,}96\\,\\sigma$)?",
      "Bei der Umfrage nennen " .. h .. " von " .. N .. " Personen die Partei. Berechne näherungsweise ein " .. pct(95, en) .. "-Konfidenzintervall (mit $h$ statt $p$ unter der Wurzel).",
      "Wie viele Personen muss man befragen, damit ein solches Intervall in jedem Fall höchstens die Länge $" .. dec(len, en) .. "$ hat?" })
  return text, nil, { res("a)", "P(X\\ge " .. k .. ")", "", v, "P(X>=" .. k .. ")"),
    { part = "b)", text = "$\\stochInterval[" .. I .. "]{integers}$", label = en and "Expected numbers" or "Erwartete Anzahlen", width = "8em", full = "$\\displaystyle\\stochInterval[" .. I .. "]{formula}$, " .. (en and "so the numbers " or "also die Anzahlen ") .. "$\\stochInterval[" .. I .. "]{integers}$" },
    { part = "c)", text = "$\\stochInterval[" .. c .. "]{interval}$", label = en and "interval" or "Intervall", width = "8em", full = "$\\displaystyle\\stochInterval[" .. c .. "]{formula}$" },
    { part = "d)", sym = "n", value = "\\stochSampleSize[" .. s .. "]{n}", full = "$\\displaystyle\\stochSampleSize[" .. s .. "]{formula}$" } }
end
-- Gluecksrad auf dem Schulfest
function exams.fair(r, en)
  local a = r.pick{ 36, 45, 60, 72, 90 }                 -- Winkel des Hauptgewinns
  local b = r.pick{ 90, 120, 135 }
  local win, small, stake = r.pick{ 5, 6, 8, 10 }, r.pick{ 1, 2 }, r.pick{ 2, 3 }
  local g = 360 - a - b
  local v = ("values={%d=%d/360,%d=%d/360,%d=%d/360},format=fraction"):format(-stake, g, small - stake, b, win - stake, a)
  local n = r.pick{ 10, 20 }
  local p = gcd(a, 360)
  local ps = a // p .. "/" .. 360 // p
  local k = math.max(1, math.floor(n * a / 360 + 0.5))
  local B = "binomial={n=" .. n .. ",p=" .. ps .. "},variable=Y,format=decimal,digits=4"
  local E = (win * a + small * b) / 360
  local function money(x) return "$" .. x .. "$~" .. (en and "euros" or "Euro") end
  local text = en and ("At a school party there is a wheel of fortune. A sector of $" .. a .. "^\\circ$ pays " .. money(win) .. ", a sector of $" .. b .. "^\\circ$ pays $" .. small .. "$~" .. (small == 1 and "euro" or "euros") .. ", the rest pays nothing. A game costs " .. money(stake) .. ". $X$ is the gain of the player after subtracting the stake.")
    or ("Auf einem Schulfest steht ein Glücksrad. Ein Feld mit $" .. a .. "^\\circ$ zahlt " .. money(win) .. " aus, ein Feld mit $" .. b .. "^\\circ$ zahlt " .. money(small) .. ", der Rest nichts. Ein Spiel kostet " .. money(stake) .. ". $X$ ist der Gewinn nach Abzug des Einsatzes.")
  text = text .. parts(en and { "Complete the table and calculate $E(X)$.", "For which stake would the game be fair?", "Calculate the probability that " .. n .. " games yield the main prize at least " .. (k == 1 and "once" or k .. " times") .. " ($Y$).", "How many games are needed at least, to win the main prize at least once with a probability of at least " .. pct(90, en) .. "?" }
    or { "Ergänze die Tabelle und berechne $E(X)$.", "Bei welchem Einsatz wäre das Spiel fair?", "Berechne die Wahrscheinlichkeit, bei " .. n .. " Spielen mindestens " .. k .. "-mal den Hauptgewinn zu erhalten ($Y$).", "Wie viele Spiele sind mindestens nötig, um mit einer Wahrscheinlichkeit von mindestens " .. pct(90, en) .. " mindestens einmal den Hauptgewinn zu erhalten?" })
  local s, cut = fmt(E, 2), math.abs(E * 100 - math.floor(E * 100 + 0.5)) > 1e-9
  local z = dec(tonumber(s), en)
  return text, "\\stochDistributionTable[" .. v .. ",gaps=all]", { res("a)", "E(X)", "", v, "E(X)"),
    { part = "b)", label = en and "stake" or "Einsatz", text = "$" .. z .. "$~" .. (en and "euros" or "Euro"), full = "$\\stochfrac{" .. a .. "}{360}\\cdot " .. win .. "+\\stochfrac{" .. b .. "}{360}\\cdot " .. small .. (cut and "\\approx " or "=") .. z .. "$, " .. (en and "so a stake of " or "also ein Einsatz von ") .. (cut and (en and "about " or "etwa ") or "") .. "$" .. z .. "$~" .. (en and "euros" or "Euro") },
    res("c)", "P(Y\\ge " .. k .. ")", "", B, "P(Y>=" .. k .. ")"),
    { part = "d)", sym = "n", value = "\\stochTrials[p=" .. ps .. "]{0.9}", full = "$\\displaystyle\\stochTrials[p=" .. ps .. ",formula]{0.9}$" } }
end
-- Diagnosetest
function exams.clinic(r, en, q)
  local p, s, f = r.pick{ 1, 2, 4, 5 }, r.int(90, 98), r.int(2, 8)
  local n = r.pick{ 100, 200 }
  local k = math.floor(n * s / 100) - r.int(1, 3)
  local tree = ("P(K)=%d\\%%,P(T|K)=%d\\%%,P(T|\\overline{K})=%d\\%%,format=percent"):format(p, s, f)
  local b = ("test={prevalence=%d\\%%,sensitivity=%d\\%%,false=%d\\%%},data={+,+},format=percent"):format(p, s, f)
  local v = "binomial={n=" .. n .. ",p=" .. fmt(s / 100) .. "},format=decimal"
  local text = en and (pct(p, en) .. " of the population have a disease ($K$). A test is positive ($T$) for " .. pct(s, en) .. " of the sick, but also for " .. pct(f, en) .. " of the healthy.")
    or (pct(p, en) .. " der Bevölkerung haben eine Krankheit ($K$). Ein Test ist bei " .. pct(s, en) .. " der Kranken positiv ($T$), aber auch bei " .. pct(f, en) .. " der Gesunden.")
  text = text .. parts(en and { "Complete the tree diagram and calculate $P(T)$.", "A test is positive. Calculate the probability that the person is sick.",
      "The test is repeated for this person, independently of the first result, and is positive again. Calculate the new probability.", n .. " sick persons are tested. Calculate the expected value and the standard deviation of the number $X$ of positive tests.", "Calculate the probability that at least " .. k .. " of these tests are positive." }
    or { "Ergänze das Baumdiagramm und berechne $P(T)$.", "Ein Test ist positiv. Berechne die Wahrscheinlichkeit, dass die Person krank ist.",
      "Der Test wird bei dieser Person unabhängig vom ersten Ergebnis wiederholt und ist wieder positiv. Berechne die neue Wahrscheinlichkeit.", "Es werden " .. n .. " Kranke getestet. Berechne Erwartungswert und Standardabweichung der Anzahl $X$ der positiven Tests.", "Berechne die Wahrscheinlichkeit, dass mindestens " .. k .. " dieser Tests positiv sind." })
  return text, "\\stochTree[" .. tree .. ",gaps=all]", { res("a)", "P(T)", "", tree, "P(T)"), res("b)", cond("K", "T", q, en), "", tree, "P(K|T)"),
    res("c)", cond("K", "+,+", q, en), "Belief", b, "posterior K"), res("d)", "E(X)", "", v, "E(X)"), res(nil, "\\sigma(X)", "", v .. ",digits=2", "sigma(X)"),
    res("e)", "P(X\\ge " .. k .. ")", "", v .. ",digits=4", "P(X>=" .. k .. ")") }
end
function special.exam(r, en, m, q)
  local case = r.case or r.pick{ "factory", "election", "fair", "clinic" }
  if not exams[case] then warn("exam: case = factory, election, fair oder clinic") case = "factory" end
  local text, pic, sol = exams[case](r, en, q)
  return (text:gsub(" \\mbox{(%a%))}", "\\par\\noindent\\mbox{%1}")), pic, sol
end
-- Abzaehlen (Bibliothek combinatorics)
-- Zahl und Rechnung aus \stochCounting (Angaben) oder \stochCountingValue (Ausdruck)
local function number(en, o, part, expr)
  local c = expr and { "\\stochCountingValue{" .. expr .. "}", "\\stochCountingFormula{" .. expr .. "}" } or { "\\stochCounting[" .. o .. "]{number}", "\\stochCounting[" .. o .. "]{formula}" }
  return { part = part, text = "$" .. c[1] .. "$", label = en and "Number" or "Anzahl", width = "5em", full = "$\\displaystyle " .. c[2] .. "$" }
end
local function word(en, label, text, width) return { label = label, text = text, width = width or "10em", full = text } end
-- Situationen zum Erkennen des Zaehlverfahrens: deutsch, englisch, Reihenfolge, Wiederholung, n, k
local situations = {
  { "Ein Zahlenschloss hat %2$d Ringe mit je %1$d Ziffern.", "A combination lock has %2$d rings with %1$d digits each.", true, true, { 6, 8, 10 }, { 3, 4, 5 } },
  { "Ein Test hat %2$d Fragen mit je %1$d Antworten, zu jeder Frage wird eine Antwort angekreuzt.", "A test has %2$d questions with %1$d answers each, one answer is ticked for every question.", true, true, { 3, 4, 5 }, { 5, 6, 8 } },
  { "Bei einem Wettlauf mit %1$d Kindern werden die ersten %2$d Plätze vergeben.", "In a race with %1$d children the first %2$d places are awarded.", true, false, { 8, 9, 10, 12 }, { 3, 4 } },
  { "Ein Verein mit %1$d Mitgliedern wählt für %2$d verschiedene Ämter je eine Person.", "A club with %1$d members elects one person for each of %2$d different offices.", true, false, { 12, 15, 20 }, { 2, 3 } },
  { "Aus %1$d Büchern werden %2$d für die Ferien eingepackt.", "%2$d of %1$d books are packed for the holidays.", false, false, { 8, 10, 12 }, { 3, 4, 5 } },
  { "Aus einer Gruppe von %1$d Personen werden %2$d für ein Team ausgelost.", "%2$d of %1$d people are drawn for a team.", false, false, { 12, 15, 20, 24 }, { 4, 5, 6 } },
  { "Ein Becher enthält %2$d Kugeln Eis aus %1$d Sorten, auch mehrere von einer Sorte.", "A cup contains %2$d scoops of ice cream out of %1$d flavours, also several of one flavour.", false, true, { 5, 6, 8 }, { 3, 4 } },
  { "In einer Bäckerei mit %1$d Sorten Brötchen wird eine Tüte mit %2$d Brötchen gefüllt.", "A bakery offers %1$d kinds of rolls, a bag is filled with %2$d rolls.", false, true, { 4, 5, 6 }, { 6, 8, 10 } },
}
local function situation(s, r, en)
  local n, k = r.pick(s[5]), r.pick(s[6])
  return ((en and s[2] or s[1]):gsub("%%1%$d", n):gsub("%%2%$d", k)), "n=" .. n .. ",k=" .. k .. ",order=" .. tostring(s[3]) .. ",repetition=" .. tostring(s[4])
end
-- Zaehlverfahren erkennen
function special.recognise(r, en)
  local t, o = situation(r.pick(situations), r, en)
  return t .. (en and " Does the order matter, and may an element occur several times? Calculate the number of possibilities."
      or " Kommt es auf die Reihenfolge an, und darf sich etwas wiederholen? Berechne die Anzahl der Möglichkeiten."), nil, {
    { label = en and "Case" or "Fall", text = "$\\stochCounting[" .. o .. "]{name}$", width = "13em", full = "$\\stochCounting[" .. o .. "]{name}$" }, number(en, o) }
end
-- Zahlen mit Bedingungen; case = even, odd, five oder big
function special.digits(r, en)
  local case = r.case or r.pick{ "even", "odd", "five", "big" }
  local C = { even = { "gerade", "even", "{0,2,4,6,8}" }, odd = { "ungerade", "odd", "{1,3,5,7,9}" }, five = { "durch 5 teilbare", "divisible by 5", "{0,5}" }, big = {} }
  if not C[case] then warn("digits: case = even, odd, five oder big") case = "even" end
  local k, rep = r.int(3, 4), r.pick{ true, false, false }
  local first, S, text = "{1,...,9}", {}, nil
  local lim = r.int(4, 7)
  if case == "big" then first = "{" .. lim .. ",...,9}" end
  S[1] = first
  for i = 2, k do S[i] = "{0,...,9}" end
  if case ~= "big" then S[k] = C[case][3] end
  local digits = en and ({ "three", "four" })[k - 2] or ({ "drei", "vier" })[k - 2]
  if case == "big" then
    text = en and ("How many " .. digits .. "-digit numbers are not less than " .. lim .. ("0"):rep(k - 1)) or ("Wie viele " .. digits .. "stellige Zahlen sind mindestens " .. lim .. ("0"):rep(k - 1) .. " groß")
  else text = en and ("How many " .. digits .. "-digit numbers are " .. C[case][2]) or ("Wie viele " .. C[case][1] .. " " .. digits .. "stellige Zahlen gibt es") end
  text = text .. (rep and (en and ", if digits may occur several times?" or ", wenn Ziffern mehrfach vorkommen dürfen?") or (en and " and have only different digits?" or ", deren Ziffern alle verschieden sind?"))
  local o = "repetition=" .. tostring(rep)
  local sets = join(S)
  local L = { number(en, "sets={" .. sets .. "}," .. o) }
  L.picture = true
  return text, "\\hhgymIfSolutions{\\stochBoxCases[" .. o .. ",numbers=false]{" .. sets .. "}}{}", L
end
-- Wege im Gitter; case = plain, through oder blocked
function special.paths(r, en)
  local case = r.case or r.pick{ "plain", "through", "blocked" }
  if case ~= "plain" and case ~= "through" and case ~= "blocked" then warn("paths: case = plain, through oder blocked") case = "plain" end
  local a, b = r.int(3, 5), r.int(3, 4)
  local o, p = "to={" .. a .. "," .. b .. "}", nil
  if case ~= "plain" then p = { r.int(1, a - 1), r.int(1, b - 1) } o = o .. "," .. case .. "={" .. p[1] .. ":" .. p[2] .. "}" end
  local text = en and "In this street grid you may only walk to the right and up." or "In diesem Straßennetz darf man nur nach rechts und nach oben gehen."
  if case == "plain" then text = text .. (en and " How many paths lead from the start to the finish?" or " Wie viele Wege führen vom Start zum Ziel?")
  elseif case == "through" then text = text .. (en and " How many paths from the start to the finish pass the marked point?" or " Wie viele Wege vom Start zum Ziel gehen durch den markierten Punkt?")
  else text = text .. (en and " The crossed point is blocked. How many paths lead from the start to the finish?" or " Der durchgestrichene Punkt ist gesperrt. Wie viele Wege führen vom Start zum Ziel?") end
  local L = { number(en, o) }
  L.picture = true
  return text, "\\hhgymIfSolutions{\\stochGridPaths[" .. o .. ",cell=0.8,result=false]}{\\stochGridPaths[" .. o .. ",cell=0.8,show=none]}", L
end
-- mindestens eine: Gegenereignis
function special.atleast(r, en)
  local c = r.pick{ { 6, { 2, 3, 4 }, "Ein Würfel wird %d-mal geworfen. Bei wie vielen der möglichen Ergebnisse kommt mindestens eine Sechs vor?", "A die is thrown %d times. How many of the possible outcomes contain at least one six?" },
    { 10, { 3, 4, 5 }, "Eine Geheimzahl hat %d Ziffern. Wie viele Geheimzahlen enthalten mindestens eine Null?", "A PIN has %d digits. How many PINs contain at least one zero?" },
    { 2, { 5, 6, 8 }, "Eine Münze wird %d-mal geworfen. Bei wie vielen der möglichen Ergebnisse fällt mindestens einmal Kopf?", "A coin is thrown %d times. How many of the possible outcomes contain heads at least once?" } }
  local n, k = c[1], r.pick(c[2])
  local L = { number(en, nil, nil, n .. "^" .. k .. "-" .. n - 1 .. "^" .. k) }
  L.picture = true
  return (en and c[4] or c[3]):format(k), "\\hhgymIfSolutions{\\stochComplement{" .. n .. "^" .. k .. "}{" .. n - 1 .. "^" .. k .. "}}{}", L
end
-- Ausschuss aus zwei Gruppen
function special.committee(r, en)
  local a, b = r.int(4, 7), r.int(4, 7)
  local k = r.int(3, 4)
  local j = r.int(1, k - 1)
  local text = en and ("A committee of " .. k .. " people is chosen from " .. a .. " teachers and " .. b .. " parents. In how many ways can this be done, if the committee")
    or ("Aus " .. a .. " Lehrkräften und " .. b .. " Eltern wird ein Ausschuss mit " .. k .. " Personen gewählt. Wie viele Möglichkeiten gibt es, wenn der Ausschuss")
  return text .. parts(en and { "may be composed in any way,", "contains exactly " .. j .. (j == 1 and " teacher," or " teachers,"), "contains at least one teacher?" }
    or { "beliebig zusammengesetzt sein darf,", "genau " .. j .. (j == 1 and " Lehrkraft" or " Lehrkräfte") .. " enthält,", "mindestens eine Lehrkraft enthält?" }), nil, {
    number(en, nil, "a)", "binom(" .. a + b .. "," .. k .. ")"), number(en, nil, "b)", "binom(" .. a .. "," .. j .. ")*binom(" .. b .. "," .. k - j .. ")"),
    number(en, nil, "c)", "binom(" .. a + b .. "," .. k .. ")-binom(" .. b .. "," .. k .. ")") }
end
-- Sitzordnungen; case = row, round, together oder apart
function special.seating(r, en)
  local case = r.case or r.pick{ "row", "round", "together", "apart" }
  local n = r.int(5, 8)
  local round = case == "round" or case ~= "row" and r.pick{ true, false }
  local o = "seats=" .. n .. ",shape=" .. (round and "round" or "row") .. ((case == "together" or case == "apart") and "," .. case .. "={A,B}" or "")
  local text = round and (en and n .. " people sit down at a round table. Only the neighbours matter, not the place in the room." or n .. " Personen setzen sich an einen runden Tisch. Es zählt nur, wer neben wem sitzt, nicht der Platz im Raum.")
    or (en and n .. " people sit down in a row of " .. n .. " chairs." or n .. " Personen setzen sich in eine Reihe mit " .. n .. " Stühlen.")
  if case == "together" then text = text .. (en and " A and B want to sit next to each other." or " A und B wollen nebeneinander sitzen.")
  elseif case == "apart" then text = text .. (en and " A and B do not want to sit next to each other." or " A und B wollen nicht nebeneinander sitzen.")
  elseif case ~= "row" and case ~= "round" then warn("seating: case = row, round, together oder apart") end
  local L = { number(en, o) }
  L.picture = true
  return text .. (en and " How many seating orders are there?" or " Wie viele Sitzordnungen gibt es?"), "\\hhgymIfSolutions{\\stochSeating[" .. o .. ",result=false]}{}", L
end
-- Poker: Anzahl und Wahrscheinlichkeit
function special.poker(r, en)
  local c = r.pick{ { "fourofakind", "einen Vierling (vier Karten mit gleichem Wert)", "four of a kind (four cards of the same rank)" },
    { "fullhouse", "ein Full House (ein Drilling und ein Paar)", "a full house (three of a kind and a pair)" }, { "pair", "genau ein Paar (und sonst nichts)", "exactly one pair (and nothing else)" },
    { "threeofakind", "genau einen Drilling (und kein Paar)", "exactly three of a kind (and no pair)" }, { "twopair", "genau zwei verschiedene Paare", "exactly two different pairs" } }
  local x = "\\stochLaplaceSteps[inline,reasons=false]{" .. c[1] .. "}{hands}"
  return en and ("A poker hand consists of 5 of 52 cards (13 ranks in 4 suits). Calculate the number of hands with " .. c[3] .. " and the probability of such a hand.")
      or ("Ein Pokerblatt besteht aus 5 von 52 Karten (13 Werte in 4 Farben). Berechne die Anzahl der Blätter, die " .. c[2] .. " enthalten, und die Wahrscheinlichkeit dafür."), nil, {
    { text = "$\\stochCountingValue{" .. c[1] .. "}$", label = en and "Number" or "Anzahl", width = "5em", full = x } }
end
-- falsche Rechnung berichtigen; case = order, zero, round oder letters
function special.mistake(r, en)
  local case = r.case or r.pick{ "order", "zero", "round", "letters" }
  local text, wrong, why, sol
  if case == "zero" then
    text = en and "How many three-digit numbers have only different digits?" or "Wie viele dreistellige Zahlen haben lauter verschiedene Ziffern?"
    wrong, sol = "10*9*8", number(en, "sets={{1,...,9},{0,...,9},{0,...,9}},first=1")
    why = en and "The first digit must not be 0" or "Die erste Ziffer darf keine 0 sein"
  elseif case == "round" then
    local n = r.int(5, 8)
    text = en and n .. " people sit down at a round table. How many seating orders are there, if only the neighbours matter?" or n .. " Personen setzen sich an einen runden Tisch. Wie viele Sitzordnungen gibt es, wenn nur zählt, wer neben wem sitzt?"
    wrong, sol = n .. "!", number(en, "seats=" .. n)
    why = en and "Orders that differ by a rotation are the same" or "Gedrehte Sitzordnungen sind gleich"
  elseif case == "letters" then
    local w = r.pick(en and { "LETTER", "COFFEE", "BALLOON" } or { "KAFFEE", "TENNIS", "ANANAS" })
    text = en and "How many arrangements do the letters of the word " .. w .. " have?" or "Wie viele Anordnungen haben die Buchstaben des Wortes " .. w .. "?"
    wrong, sol = #w .. "!", number(en, "word=" .. w)
    why = en and "Swapping equal letters gives no new word" or "Vertauschte gleiche Buchstaben ergeben kein neues Wort"
  else
    if case ~= "order" then warn("mistake: case = order, zero, round oder letters") end
    local n = r.int(8, 15)
    text = en and "3 of " .. n .. " people are chosen for a team. How many teams are there?" or "Aus " .. n .. " Personen werden 3 für ein Team gewählt. Wie viele Teams gibt es?"
    wrong, sol = n .. "*" .. n - 1 .. "*" .. n - 2, number(en, "n=" .. n .. ",k=3")
    why = en and "The order of the chosen people does not matter" or "Die Reihenfolge der gewählten Personen ist gleichgültig"
  end
  text = text .. (en and " Someone calculates: " or " Jemand rechnet: ") .. "$\\stochCountingFormula{" .. wrong .. "}$. " .. (en and "Find the mistake and correct it." or "Finde den Fehler und berichtige ihn.")
  return text, nil, { word(en, en and "Mistake" or "Fehler", why, "14em"), sol }
end
-- Verteilen auf Faecher; case = any oder least
function special.bins(r, en)
  local n, k = r.int(3, 4), r.int(6, 9)
  local case = r.case or r.pick{ "any", "least" }
  if case ~= "any" and case ~= "least" then warn("bins: case = any oder least") case = "any" end
  local text = en and (k .. " equal sweets are distributed to " .. n .. " children") or (k .. " gleiche Bonbons werden auf " .. n .. " Kinder verteilt")
  text = text .. (case == "least" and (en and ", every child gets at least one." or ", jedes Kind bekommt mindestens eines.") or (en and ", a child may also get nothing." or ", ein Kind darf auch leer ausgehen.")) .. (en and " How many distributions are there?" or " Wie viele Verteilungen gibt es?")
  local e = case == "least" and "binom(" .. k - 1 .. "," .. n - 1 .. ")" or "binom(" .. n + k - 1 .. "," .. k .. ")"
  local L, left = {}, k
  for i = 1, n - 1 do L[i] = r.int(1, math.max(1, left // 2)) left = left - L[i] end
  L[n] = left
  local S = { number(en, nil, nil, e) }
  S.picture = true
  return text, "\\hhgymIfSolutions{\\stochStarsBars[result=false]{" .. join(L) .. "}}{}", S
end
-- Wichteln: niemand zieht den eigenen Namen
function special.derangements(r, en)
  local n = r.int(4, 7)
  local text = en and (n .. " friends draw lots with their names to give each other presents. In how many ways can the lots be drawn such that nobody gets the own name? How likely is this?")
    or (n .. " Freunde ziehen Lose mit ihren Namen, um sich zu beschenken. Auf wie viele Arten können die Lose so gezogen werden, dass niemand den eigenen Namen erhält? Wie wahrscheinlich ist das?")
  return text, nil, { { text = "$\\stochCountingValue{derangements(" .. n .. ")}$", label = en and "Number" or "Anzahl", width = "4em",
      full = "$D_{" .. n .. "}=\\stochCountingValue{derangements(" .. n .. ")}$ " .. (en and "by" or "mit") .. " $D_n=(n-1)(D_{n-1}+D_{n-2})$; \\enspace \\stochLaplaceSteps[inline,reasons=false]{derangements(" .. n .. ")}{" .. n .. "!}" } }
end
-- Schubfachprinzip
function special.pigeonhole(r, en)
  local m = r.int(2, 4)
  local k = 12 * (m - 1) + 1
  local text = en and ("How many people must be in a room at least, so that in any case " .. m .. " of them have their birthday in the same month?")
    or ("Wie viele Personen müssen mindestens in einem Raum sein, damit in jedem Fall " .. m .. " von ihnen im selben Monat Geburtstag haben?")
  return text, nil, { { text = "$" .. k .. "$", label = en and "Number" or "Anzahl", width = "4em", full = (en and "With $12\\cdot " .. m - 1 .. "=" .. 12 * (m - 1) .. "$ people every month can occur exactly $" .. m - 1 .. "$ times. One more person is needed: $" .. k .. "$."
    or "Mit $12\\cdot " .. m - 1 .. "=" .. 12 * (m - 1) .. "$ Personen kann jeder Monat genau $" .. m - 1 .. "$-mal vorkommen. Eine Person mehr genügt: $" .. k .. "$.") } }
end
for k, f in pairs(special) do tasks[k] = f end

-- eine Rechnung moeglichst nicht umbrechen
for name, f in pairs(tasks) do
  tasks[name] = function(...)
    local text, pic, sol = f(...)
    for _, e in ipairs(sol) do if e.full and e.full:find("$", 1, true) then e.full = "\\stochsolutionpart{" .. e.full .. "}" end end
    return text, pic, sol
  end
end
local B = W.new{ special = special, stem = "stoch", package = "hhgym-stochastics", tasks = tasks, warn = warn,
  color = "stochsolutioncolor", blank = "\\stochGap", separator = "; \\enspace ", before = "\\smallskip", style = "\\raggedright\\lineskiplimit2pt\\lineskip4pt " }
X.tasks, X.make = tasks, B.make

------------------------------------------------------------------------
-- 10. Zuordnen: Bilder A, B, ... zu Beschreibungen 1, 2, ...
------------------------------------------------------------------------
local kinds = {}      -- <art>(r, en, n, items) -> { {Bild, Beschreibung}, .. }
local function take(L, r, n) return r.some(L, math.min(n, #L)) end
function kinds.binomial(r, en, n, items)
  local L = items or take({ "10/0.1", "10/0.3", "10/0.5", "10/0.7", "10/0.9", "20/0.25", "20/0.5", "20/0.4" }, r, n)
  local T, top = {}, 0
  for i, s in ipairs(L) do
    local a, p = s:match("^%s*(%d+)%s*/%s*(.-)%s*$")
    if not a then warn("stochMatch: items={10/0.3,..} (n/p) erwartet") a, p = 10, 0.5 end
    T[i] = { a, p } top = math.max(top, tonumber(a))
  end
  for i, t in ipairs(T) do
    T[i] = { "\\stochPlot[binomial={n=" .. t[1] .. ",p=" .. t[2] .. "},range={0.." .. top .. "},labels=false,width=4.4cm,height=3.2cm]",
      "$n=" .. t[1] .. "$, $p=" .. (tonumber(t[2]) and dec(tonumber(t[2]), en) or t[2]) .. "$" }
  end
  return T
end
function kinds.normal(r, en, n, items)
  local L = items or take({ "0/1", "0/2", "2/1", "2/0.5", "-2/1", "-1/2", "0/0.5" }, r, n)
  local T, a, b = {}, 1e9, -1e9
  for i, s in ipairs(L) do
    local mu, sg = s:match("^%s*(%-?[%d%.]+)%s*/%s*([%d%.]+)%s*$")
    if not mu then warn("stochMatch: items={0/1,..} (mu/sigma) erwartet") mu, sg = 0, 1 end
    mu, sg = tonumber(mu), tonumber(sg)
    T[i] = { mu, sg } a, b = math.min(a, mu - 3 * sg), math.max(b, mu + 3 * sg)
  end
  for i, t in ipairs(T) do
    T[i] = { "\\stochPlot[normal={mu=" .. fmt(t[1]) .. ",sigma=" .. fmt(t[2]) .. "},range={" .. fmt(a) .. ".." .. fmt(b) .. "},labels=false,width=4.4cm,height=3.2cm]",
      "$\\mu=" .. dec(t[1], en) .. "$, $\\sigma=" .. dec(t[2], en) .. "$" }
  end
  return T
end
function kinds.boxplot(r, en, n, items)
  local T, seen = {}, {}
  local function quart(L)
    local S = { table.unpack(L) } table.sort(S)
    local k = #S
    local function q(p) local h = k * p if h == math.floor(h) then return (S[h] + S[h + 1]) / 2 end return S[math.ceil(h)] end
    return join({ S[1], q(0.25), q(0.5), q(0.75), S[k] }, "/")
  end
  local L = items
  if not L then
    L = {}
    while #L < n do
      local a = r.int(1, 8)
      local v = {}
      for i = 1, 9 do v[i] = r.int(a, r.pick{ a + 4, 12, 15 }) end
      local id = quart(v)
      if not seen[id] then seen[id] = true L[#L + 1] = join(v) end
    end
  end
  local top = 0
  for _, s in ipairs(L) do for v in s:gmatch("[%d%.]+") do top = math.max(top, tonumber(v)) end end
  for i, s in ipairs(L) do
    T[i] = { "\\stochBoxplot[values={" .. s .. "},range={0.." .. fmt(math.ceil(top)) .. "},width=5.5cm]", (s:gsub("%s*,%s*", ", ")) }
  end
  return T
end
function kinds.tree(r, en, n)
  local a, b = r.int(2, 5), r.int(1, 4)
  if a == b then a = a + 1 end
  local k = a + b
  local L = {
    { "urn={r=" .. a .. ",b=" .. b .. "},draws=2", en and a .. " red, " .. b .. " blue balls, with replacement" or a .. " rote, " .. b .. " blaue Kugeln, mit Zurücklegen" },
    { "urn={r=" .. a .. ",b=" .. b .. "},draws=2,replace=false", en and a .. " red, " .. b .. " blue balls, without replacement" or a .. " rote, " .. b .. " blaue Kugeln, ohne Zurücklegen" },
    { "urn={r=" .. b .. ",b=" .. a .. "},draws=2", en and b .. " red, " .. a .. " blue balls, with replacement" or b .. " rote, " .. a .. " blaue Kugeln, mit Zurücklegen" },
    { "urn={r=" .. b .. ",b=" .. a .. "},draws=2,replace=false", en and b .. " red, " .. a .. " blue balls, without replacement" or b .. " rote, " .. a .. " blaue Kugeln, ohne Zurücklegen" },
    { "urn={r=" .. k .. ",b=" .. a .. "},draws=2", en and k .. " red, " .. a .. " blue balls, with replacement" or k .. " rote, " .. a .. " blaue Kugeln, mit Zurücklegen" } }
  local T = take(L, r, n)
  for i, t in ipairs(T) do T[i] = { "\\stochTree[" .. t[1] .. ",sibling distance=0.75,level distance=1.5]", t[2] } end
  return T
end
function kinds.chain(r, en, n)
  local T, seen = {}, {}
  while #T < n do
    local a, b = r.int(1, 9) / 10, r.int(1, 9) / 10
    if a + b ~= 1 and not seen[a .. "/" .. b] then
      seen[a .. "/" .. b] = true
      local c = twostate(a, b, en) .. ",format=decimal"
      T[#T + 1] = { "\\stochChainGraph[" .. c .. "]", "$\\stochChainMatrix[" .. twostate(a, b, en) .. "]$" }
    end
  end
  return T
end

function kinds.counting(r, en, n)
  local T, seen = {}, {}
  for _ = 1, 60 do
    if #T >= n then break end
    local t, o = situation(r.pick(situations), r, en)
    if not seen[o] then seen[o] = true T[#T + 1] = { "$\\displaystyle\\stochCounting[" .. o .. "]{formula}$", (t:gsub("%.$", "")) } end
  end
  return T
end

local cmd = { task = B.task, solution = B.solution, sheet = B.sheet }
local K_match = D.set("type;n;seed;columns;items")
function cmd.match(q, out)
  local m, rest = D.split(q.opts, K_match)
  if rest ~= "" then warn("stochMatch: unbekannte Option " .. rest) end
  local en = q.lang == "en"
  local kind = m.type and m.type ~= true and K.trim(m.type) or "binomial"
  if not kinds[kind] then warn("stochMatch: type=" .. kind .. " unbekannt (binomial, normal, boxplot, tree, chain, counting)") return end
  local items
  if type(m.items) == "string" then
    items = {}
    for _, s in ipairs(K.splittop(K.stripbraces(m.items))) do items[#items + 1] = K.stripbraces(K.trim(s)) end
    if kind == "tree" or kind == "chain" or kind == "counting" then warn("stochMatch: items gibt es nur mit binomial, normal und boxplot") items = nil end
  end
  local n = math.max(2, math.min(26, math.floor(K.eval(m.n or "4") or 4)))
  local r = W.dice(math.floor(K.eval(m.seed or "1") or 1), "match" .. kind)
  local T = kinds[kind](r, en, n, items)
  n = #T
  local P, same = {}, true
  for i = 1, n do P[i] = i end
  while same and n > 1 do      -- nicht in der Reihenfolge der Beschreibungen
    r.shuffle(P)
    for i = 1, n do same = same and P[i] == i end
  end
  local per = math.max(1, math.floor(K.eval(m.columns or (kind == "boxplot" and "2" or "3")) or 3))
  local where = {}
  out:emit("\\par{\\centering")
  for i = 1, n do
    where[P[i]] = string.char(64 + i)
    out:emit("\\begin{tabular}{@{}c@{}}" .. T[P[i]][1] .. "\\\\" .. string.char(64 + i) .. "\\end{tabular}" .. (i % per == 0 and i < n and "\\par\\medskip" or i < n and "\\quad" or ""))
  end
  out:emit("\\par}\\smallskip{\\raggedright\\noindent")
  for i = 1, n do
    out:emit("\\mbox{(" .. i .. ") " .. T[i][2] .. ": \\stochGap[1.2em]{" .. where[i] .. "}}" .. (i < n and "\\qquad\\allowbreak" or "\\par}"))
  end
end

function X.run(q)
  D.movable(q, warn)
  local out = D.output("stoch")
  local ok, err = xpcall(function() cmd[q.cmd](q, out) end, debug.traceback)
  if not ok then warn("interner Fehler bei " .. q.cmd .. ": " .. tostring(err)); out = D.output("stoch") end
  out:write(q)
end

return X
