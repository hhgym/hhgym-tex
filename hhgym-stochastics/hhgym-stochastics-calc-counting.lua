-- hhgym-stochastics-calc-counting.lua -- Abzaehlen: Formeln, Zahlen und Rechenwege als Text (Bibliothek combinatorics)
-- Copyright (C) 2026, 2027. LPPL 1.3c oder spaeter.
--
--   Y.counting(q), Y.value(q), Y.steps(q), Y.laplace(q)   Textbefehle, q wie in hhgym-stochastics.lua
--   Y.bignum(x, lim, de)           grosse Zahl mit Zwischenraeumen; ab lim Ziffern gerundet (dann zwei Ergebnisse)
--   Y.equals(x, lim, de)           "=720" oder "\approx 1,2\cdot 10^{45}"
--   Y.formula(n, k, order, rep)    allgemeine Formel, mit eingesetzten Zahlen
--   Y.names(order, rep, de)        "mit Reihenfolge", "ohne Wiederholung"
--   Y.need(m)                      n und k aus den Optionen
--   Y.sets(text)                   "{1,...,9},{0,2,4}" zu Listen;  Y.setname(liste, de) kurze Schreibweise
--   Y.seats(m)                     Anzahl der Personen, Angaben fuer C.seatings, Formel
--   Y.grid(m)                      Angaben fuer C.paths, Anzahl, Tabelle, Formel (nil, wenn es keine gibt)
--   Y.expression(text)             Wert, TeX und ob es nur eine Zahl ist; auch Pokerblaetter (Y.poker)
--   Y.gaps(m)                      Luecken: gap(tex, gegeben) merkt vor, fill(text) setzt ein
local Y = {}
local X = require("hhgym-stochastics-experiments")
local M = require("hhgym-stochastics")
local K = require("hhgym-base")
local P = require("hhgym-stochastics-calc-probability")
local C = require("hhgym-cas-combinatorics")
local St = require("hhgym-cas-steps")
local T = X.tools
local warn, decimal, strip, trim, list, bool = M.warn, M.decimal, K.stripbraces, K.trim, P.list, K.bool
local num, whole, items, read = T.num, T.whole, T.items, T.read
local min = math.min

Y.counts = "n;k;order;repetition;word;sets;first;seats;shape;together;apart;mirror;to;blocked;through"
T.keys("counting", Y.counts .. ";items;terms")
T.keys("value", "")
T.keys("steps", Y.counts .. ";inline;reasons;reveal;gaps")
T.keys("laplace", "event;reasons;inline;reveal;gaps")

------------------------------------------------------------------------
-- 1. Zahlen und Formeln
------------------------------------------------------------------------
function Y.bignum(x, lim, de)
  local s = tostring(x)
  if #s <= 4 then return s end
  if #s > (lim or 40) then return "\\approx", (decimal(tonumber(s:sub(1, 5)) / 1e4, 3, de)) .. "\\cdot 10^{" .. #s - 1 .. "}" end
  return (s:reverse():gsub("(%d%d%d)", "%1,\\"):reverse():gsub("^\\,", ""))
end
local bignum = Y.bignum
function Y.equals(x, lim, de) local a, b = bignum(x, lim, de) if b then return a .. " " .. b end return "=" .. a end
local equals = Y.equals
local function plain(x, lim, de) local a, b = bignum(x, lim, de) return b or a end
Y.plain = plain
function Y.formula(n, k, order, rep)
  if order and rep then return "n^k", n .. "^{" .. k .. "}" end
  if order then
    if n == k then return "n!", n .. "!" end
    if k > n then return "0", "0" end
    return "\\frac{n!}{(n-k)!}", "\\frac{" .. n .. "!}{" .. n - k .. "!}"
  end
  if rep then return "\\binom{n+k-1}{k}", "\\binom{" .. n + k - 1 .. "}{" .. k .. "}" end
  return "\\binom{n}{k}", "\\binom{" .. n .. "}{" .. k .. "}"
end
function Y.names(order, rep, de)
  if de then return order and "mit Reihenfolge" or "ohne Reihenfolge", rep and "mit Wiederholung" or "ohne Wiederholung" end
  return order and "ordered" or "unordered", rep and "with repetition" or "without repetition"
end
function Y.need(m)
  local n, k = whole(m, "n", nil, 0, 100000), whole(m, "k", nil, 0, 100000)
  if not n then error("n fehlt", 0) end
  return n, k or n
end
local function falling(n, k)          -- 10\cdot 9\cdot 8
  local L = {}
  for i = 0, k - 1 do L[#L + 1] = n - i end
  return table.concat(L, "\\cdot ")
end
-- Anordnungen der Buchstaben eines Wortes
function Y.word(m)
  local L = C.letters(strip(m.word))
  local n, d, counts = 0, {}, {}
  for i, l in ipairs(L) do n, counts[i] = n + l[2], l[2] if l[2] > 1 then d[#d + 1] = l[2] .. "!" end end
  if n == 0 then error("word ist leer", 0) end
  return n, L, C.arrangements(counts), #d > 0 and "\\frac{" .. n .. "!}{" .. table.concat(d, "\\cdot ") .. "}" or n .. "!", counts
end
-- Mengen fuer die einzelnen Stellen
function Y.sets(s)
  local L = {}
  for i, e in ipairs(K.splittop(s or "")) do L[i] = items(strip(trim(e))) end
  if #L == 0 or #L > 12 then error("1 bis 12 Mengen erwartet: {1,...,9},{0,...,9}", 0) end
  return L
end
function Y.setname(L, de)
  local run = #L > 3
  for i = 2, #L do if not tonumber(L[i]) or tonumber(L[i]) ~= (tonumber(L[i - 1]) or 1e9) + 1 then run = false end end
  if run then return L[1] .. ",\\dots," .. L[#L] end
  if #L > 6 then return L[1] .. "," .. L[2] .. ",\\dots," .. L[#L] end
  return table.concat(L, ",")
end
function Y.positions(m, s)
  local S = Y.sets(s)
  local f = type(m.first) == "string" and list(m.first) or nil
  if f then for i, x in ipairs(f) do f[i] = math.tointeger(tonumber(x)) or error("first=" .. m.first .. " nicht lesbar", 0) end end
  local v, L, order = C.positions(S, bool(m.repetition, false), f)
  if not f and #L > 1 then               -- mit der Stelle anfangen, die die wenigsten Faelle ergibt
    for i = #S, 2, -1 do
      local v1, L1, o1 = C.positions(S, false, i)
      if #L1 < #L then v, L, order = v1, L1, o1 end
    end
  end
  if #L > 40 then error("zu viele Faelle (" .. #L .. "); eine andere Stelle mit first= zuerst besetzen", 0) end
  return v, L, order, S
end
-- Sitzordnungen
function Y.seats(m)
  local shape = m.shape or "round"
  if shape ~= "row" and shape ~= "round" then error("shape=" .. tostring(shape) .. " unbekannt (row, round)", 0) end
  local names = type(m.names) == "string" and items(m.names) or {}
  local n = whole(m, "seats", #names > 0 and #names or 5, 1, 1000)
  for i = #names + 1, n do names[i] = n <= 26 and string.char(64 + i) or tostring(i) end
  local function group(s)                -- {A,B} oder eine Anzahl
    if type(s) ~= "string" then return nil end
    local L = items(strip(s))
    local g = #L == 1 and math.tointeger(tonumber(L[1]))
    if g then L = {} for i = 1, min(g, n) do L[i] = names[i] end return g, L end
    return #L, L
  end
  local o = { round = shape == "round", mirror = bool(m.mirror, false) }
  local G
  o.together, G = group(m.together)
  if not G then o.apart, G = group(m.apart) end
  local v, g, f = C.seatings(n, o), o.together or o.apart
  local function fac(x) return x .. "!" end
  if not g or g < 2 then f = fac(o.round and n - 1 or n)
  elseif g == n then f = o.together and fac(o.round and n - 1 or n) or "0"
  elseif o.together then f = fac(g) .. "\\cdot " .. fac(o.round and n - g or n - g + 1)
  else
    f = fac(o.round and n - g - 1 or n - g)
    local a = o.round and n - g or n - g + 1
    f = a < g and "0" or f .. "\\cdot " .. falling(a, g)
  end
  if o.round and o.mirror and n > 2 and f ~= "0" then f = "\\frac{" .. f .. "}{2}" end
  return n, o, v, f, names, G
end
-- Wege im Gitter
local function points(s)
  local L = {}
  for _, e in ipairs(type(s) == "string" and K.splittop(strip(s)) or {}) do
    local a, b = e:match("^%s*[{%(]?%s*(%d+)%s*[,:;]%s*(%d+)%s*[}%)]?%s*$")
    if not a then error("Punkt '" .. e .. "' nicht lesbar: {2,1} oder 2:1", 0) end
    L[#L + 1] = { math.tointeger(tonumber(a)), math.tointeger(tonumber(b)) }
  end
  return L
end
function Y.grid(m)
  local to = type(m.to) == "string" and strip(m.to) or "4,3"
  local a, b = to:match("^%s*%(?%s*(%d+)%s*[,:;x]%s*(%d+)%s*%)?%s*$")
  if not a then error("to=" .. to .. " nicht lesbar: to={4,3}", 0) end
  a, b = math.tointeger(tonumber(a)), math.tointeger(tonumber(b))
  if a > 500 or b > 500 then error("das Gitter ist zu gross", 0) end
  -- ein einzelner Punkt darf ohne zweite Klammer stehen: through={2,1}
  local function some(s)
    local x, y = tostring(type(s) == "string" and strip(s)):match("^%s*(%d+)%s*,%s*(%d+)%s*$")
    if x then return points(x .. ":" .. y) end
    return points(s)
  end
  local t = { to = { a, b }, blocked = some(m.blocked), through = some(m.through) }
  local v, N = C.paths(t)
  local function part(p, q) return "\\binom{" .. q[1] - p[1] + q[2] - p[2] .. "}{" .. q[1] - p[1] .. "}" end
  local f
  if #t.blocked == 0 then
    local S = { table.unpack(t.through) }
    table.sort(S, function(p, q) return p[1] + p[2] < q[1] + q[2] end)
    S[#S + 1] = t.to
    local F, p = {}, { 0, 0 }
    for _, q in ipairs(S) do
      if q[1] < p[1] or q[2] < p[2] then F = { "0" } break end
      F[#F + 1] = part(p, q) p = q
    end
    f = table.concat(F, "\\cdot ")
  elseif #t.blocked == 1 and #t.through == 0 then
    local p = t.blocked[1]
    if p[1] <= a and p[2] <= b then f = part({ 0, 0 }, t.to) .. "-" .. part({ 0, 0 }, p) .. "\\cdot " .. part(p, t.to) end
  end
  return t, v, N, f
end
-- Pokerblaetter: Ausdruck und Begruendungen
Y.poker = {
  royalflush = { "4", "In jeder der 4 Farben gibt es genau ein solches Blatt.", "There is exactly one such hand in each of the 4 suits." },
  straightflush = { "4*9", "4 Farben, 9 mögliche höchste Karten (5 bis König, ohne Royal Flush)", "4 suits, 9 possible highest cards (5 to king, without the royal flush)" },
  fourofakind = { "13*48", "13 Werte für den Vierling, 48 Karten bleiben für die fünfte", "13 ranks for the four cards, 48 cards remain for the fifth" },
  fullhouse = { "13*binom(4,3)*12*binom(4,2)", "Drilling: Wert und 3 von 4 Farben, dann Paar: anderer Wert und 2 von 4 Farben", "three of a kind: rank and 3 of 4 suits, then the pair: another rank and 2 of 4 suits" },
  flush = { "4*binom(13,5)-40", "eine Farbe und 5 ihrer 13 Karten, ohne die 40 Straßen in einer Farbe", "one suit and 5 of its 13 cards, without the 40 straights of one suit" },
  straight = { "10*4^5-40", "10 mögliche höchste Karten, für jede Karte 4 Farben, ohne die 40 in einer Farbe", "10 possible highest cards, 4 suits for every card, without the 40 of one suit" },
  threeofakind = { "13*binom(4,3)*binom(12,2)*4^2", "Drilling, dann zwei verschiedene andere Werte mit je 4 Farben", "three of a kind, then two different other ranks with 4 suits each" },
  twopair = { "binom(13,2)*binom(4,2)^2*44", "zwei Werte mit je 2 von 4 Farben, 44 Karten bleiben für die fünfte", "two ranks with 2 of 4 suits each, 44 cards remain for the fifth" },
  pair = { "13*binom(4,2)*binom(12,3)*4^3", "Paar, dann drei verschiedene andere Werte mit je 4 Farben", "pair, then three different other ranks with 4 suits each" },
  hands = { "binom(52,5)", "5 von 52 Karten, die Reihenfolge ist gleichgültig", "5 of 52 cards, the order does not matter" },
}
function Y.expression(s)
  s = trim(strip(s or ""))
  local p = Y.poker[s]
  local v, t, one = C.read(p and p[1] or s)
  return v, t, one, p
end
-- Luecken wie in den uebrigen Bildern (gaps=true, Anzahl, all)
function Y.gaps(m)
  local G, F = M.gapper(m), {}
  local function gap(t, given)
    if not m.gaps then return t end
    F[#F + 1] = G.slot(t, given)
    return "\1" .. #F .. "\2"
  end
  local ready
  local function fill(s)
    if not m.gaps then return s end
    if not ready then G.choose() ready = true end
    return (s:gsub("\1(%d+)\2", function(i) return F[tonumber(i)]() end))
  end
  return gap, fill
end

------------------------------------------------------------------------
-- 2. Textbefehle
------------------------------------------------------------------------
local function guard(q, cmd, f)
  q.cmd = cmd
  local ok, s = pcall(function()
    local m = read(q)
    if m.rest ~= "" then warn("unbekannte Option: " .. m.rest) end
    return f(m)
  end)
  if not ok then warn(tostring(s)) return q.raw and "0" or "\\ensuremath{\\text{??}}" end
  return s
end
function Y.counting(q)
  return guard(q, "counting", function(m)
    local w = trim(strip(q.expr))
    local de = m.de
    local function result(v, f, name)
      if w == "number" then return q.raw and tostring(v) or plain(v, nil, de) end
      if w == "formula" then return f and f ~= "0" and f .. equals(v, nil, de) or plain(v, nil, de) end
      error("\\stochCounting mit " .. name .. ": number oder formula", 0)
    end
    if type(m.word) == "string" then
      local _, _, v, f = Y.word(m)
      return result(v, f, "word")
    elseif type(m.sets) == "string" then
      local v, L = Y.positions(m, m.sets)
      local F = {}
      for i, c in ipairs(L) do F[i] = table.concat(c.counts, "\\cdot ") end
      return result(v, #F > 0 and table.concat(F, "+"), "sets")
    elseif m.seats then
      local _, _, v, f = Y.seats(m)
      return result(v, f, "seats")
    elseif m.to then
      local _, v, _, f = Y.grid(m)
      return result(v, f, "to")
    end
    local order, rep = bool(m.order, m.k == nil), bool(m.repetition, false)
    local I = type(m.items) == "string" and items(m.items)
    if I and not m.n then m.n = tostring(#I) end
    local n, k = Y.need(m)
    if w == "name" then local a, b = Y.names(order, rep, de) return "\\text{" .. a .. ", " .. b .. "}" end
    if w == "list" then
      if not I then I = {} for i = 1, min(n, 26) do I[i] = string.char(64 + i) end end
      local L, cut = C.list(I, k, order, rep, whole(m, "terms", 60, 1, 5000))
      for i, l in ipairs(L) do L[i] = Y.selection(l, order, rep, m) end
      return table.concat(L, ",\\allowbreak\\ ") .. (cut and ",\\ \\dots" or "")
    end
    local v = C.count(n, k, order, rep)
    if w == "number" then return result(v) end
    if w == "formula" then
      local g, f = Y.formula(n, k, order, rep)
      local mid = order and not rep and k >= 2 and k <= 6 and k <= n and "=" .. falling(n, k) or ""
      return g == "0" and "0" or g .. "=" .. f .. mid .. equals(v, nil, de)
    end
    error("\\stochCounting: '" .. w .. "' unbekannt (number, formula, name, list)", 0)
  end)
end
-- eine Auswahl als Formel: AB, (1;2), {A;B}
function Y.selection(l, order, rep, m)
  local s = T.outcome(l, m)
  if not order and #l > 0 and not rep then s = s:match("^%a+$") and s or "\\{" .. table.concat(l, m.de and ";" or ",") .. "\\}" end
  return s
end
function Y.value(q)
  return guard(q, "value", function(m)
    local v, t, one = Y.expression(q.expr)
    if q.formula then return one and t or t .. equals(v, nil, m.de) end
    return q.raw and tostring(v) or plain(v, nil, m.de)
  end)
end

------------------------------------------------------------------------
-- 3. Rechenwege
------------------------------------------------------------------------
-- Zeilen mit eigenem Kommentar; inline: aligned fuer den Text; reveal=k: nur die ersten k Zeilen sichtbar
local function setting(m, w, fill)
  local rows = w.rows()
  local last = type(m.reveal) == "string" and num(m, "reveal", 1)
  for i, r in ipairs(rows) do r.arrow = nil if last and i > last then r.hidden = true end end
  local s = fill(St.tex(rows, bool(m.inline, false)))
  return bool(m.inline, false) and "\\ensuremath{" .. s .. "}" or s
end
local function speaker(m, w)
  local on = bool(m.reasons, true)
  return function(de, en, ...) if on then w.comment((m.de and de or en):format(...)) end end
end
function Y.steps(q)
  return guard(q, "steps", function(m)
    local de, w = m.de, St.lines()
    local say, gap, fill = speaker(m, w), Y.gaps(m)
    local function eq(v) local a, b = bignum(v, nil, de) return b and "\\approx " .. gap(b) or "=" .. gap(a) end
    if type(m.word) == "string" then
      local n, L, v, f = Y.word(m)
      say("Wären alle %d Buchstaben verschieden, so gäbe es $%d!$ Anordnungen.", "If all %d letters were different, there would be $%d!$ arrangements.", n, n)
      w.put(n .. "!" .. eq(C.factorial(n)))
      local D = {}
      for _, l in ipairs(L) do if l[2] > 1 then D[#D + 1] = de and l[2] .. " gleiche " .. l[1] .. ": $" .. l[2] .. "!$" or l[2] .. " equal letters " .. l[1] .. ": $" .. l[2] .. "!$" end end
      if #D > 0 then
        say("Gleiche Buchstaben lassen sich vertauschen, ohne dass sich das Wort ändert (%s).", "Equal letters can be swapped without changing the word (%s).", table.concat(D, ", "))
        w.put("N=" .. f .. eq(v))
      end
    elseif type(m.sets) == "string" then
      local v, L, order, S = Y.positions(m, m.sets)
      local rep = bool(m.repetition, false)
      if #S > 1 then
        local A = {}
        for i, j in ipairs(order) do A[i] = j .. (de and "." or "") end
        say("Die Stellen werden in der Reihenfolge %s besetzt, %s.", "The positions are filled in the order %s, %s.", table.concat(A, ", "),
          rep and (de and "jedes Zeichen darf mehrfach vorkommen" or "every symbol may occur several times") or (de and "jedes Zeichen nur einmal" or "every symbol only once"))
      end
      if #L == 0 then w.put("N=0")
      elseif #L == 1 then w.put("N=" .. table.concat(L[1].counts, "\\cdot ") .. eq(v))
      else
        local A = {}
        for i, c in ipairs(L) do
          local D = {}                 -- was diesen Fall von den anderen unterscheidet
          for j in ipairs(S) do
            local same = true
            for _, d in ipairs(L) do if table.concat(d.parts[j], "|") ~= table.concat(c.parts[j], "|") then same = false end end
            if not same then D[#D + 1] = de and ("Stelle %d aus $\\{%s\\}$"):format(j, Y.setname(c.parts[j])) or ("position %d from $\\{%s\\}$"):format(j, Y.setname(c.parts[j])) end
          end
          say("Fall %d: %s", "Case %d: %s", i, table.concat(D, ", "))
          w.put("N_{" .. i .. "}=" .. table.concat(c.counts, "\\cdot ") .. eq(c.product))
          A[i] = tostring(c.product)
        end
        say("Die Fälle schließen sich aus, die Anzahlen werden addiert.", "The cases exclude each other, the numbers are added.")
        w.put("N=" .. table.concat(A, "+") .. eq(v))
      end
    elseif m.seats then
      local n, o, v, f, _, G = Y.seats(m)
      local g = o.together or o.apart
      if o.round then
        say("Am runden Tisch zählt nur, wer neben wem sitzt: Eine Person setzt sich fest, die übrigen %d verteilen sich auf die anderen Plätze.",
          "At a round table only the neighbours matter: one person sits down first, the other %d take the remaining seats.", n - 1)
      else say("Für den ersten Platz gibt es %d Möglichkeiten, für jeden weiteren eine weniger.", "There are %d possibilities for the first seat and one less for every further seat.", n) end
      if g and g >= 2 and g < n then
        local who = table.concat(G, ", ")
        if o.together then say("%s sitzen nebeneinander: Sie bilden einen Block, der innen auf $%d!$ Arten geordnet ist.", "%s sit next to each other: they form a block that has $%d!$ inner orders.", who, g)
        else say("%s sitzen getrennt: Zuerst nehmen die übrigen %d Platz, dann kommt in jede Lücke höchstens eine der Personen.", "%s sit apart: first the other %d sit down, then every gap gets at most one of them.", who, n - g) end
      end
      if o.round and o.mirror and n > 2 then say("Spiegelbilder zählen als gleich, also wird halbiert.", "Mirror images count as equal, so the number is halved.") end
      w.put("N=" .. (f == "0" and "0" or f .. eq(v)))
    elseif m.to then
      local t, v, _, f = Y.grid(m)
      local a, b = t.to[1], t.to[2]
      say("Jeder Weg besteht aus %d Schritten, davon %d nach rechts.", "Every path has %d steps, %d of them to the right.", a + b, a)
      if #t.through > 0 and #t.blocked == 0 then say("Für die Teilstücke über die vorgeschriebenen Punkte werden die Anzahlen multipliziert.", "The numbers for the parts between the required points are multiplied.") end
      if #t.blocked == 1 and f then say("Die Wege durch den gesperrten Punkt werden abgezogen.", "The paths through the blocked point are subtracted.") end
      if not f then say("Die Anzahl an jedem Punkt ist die Summe der Anzahlen links und darunter.", "The number at every point is the sum of the numbers to its left and below.") end
      w.put("N=" .. (f and f ~= "0" and f .. eq(v) or gap(plain(v, nil, de))))
    else
      local order, rep = bool(m.order, m.k == nil), bool(m.repetition, false)
      local n, k = Y.need(m)
      local v = C.count(n, k, order, rep)
      local function short(a, kk) return kk <= 8 and kk > 1 and falling(a, kk) or nil end
      if not order and not rep and k > n or order and not rep and k > n then
        say("Ohne Wiederholung lassen sich aus %d Elementen nicht %d auswählen.", "Of %d elements, %d cannot be chosen without repetition.", n, k)
        w.put("N=0")
      elseif order and rep then
        say("Für jede der %d Stellen gibt es wieder %d Möglichkeiten.", "For each of the %d positions there are again %d possibilities.", k, n)
        local L = {} for i = 1, min(k, 8) do L[i] = n end
        w.put("N=" .. (k > 1 and k <= 8 and table.concat(L, "\\cdot ") .. "=" or "") .. n .. "^{" .. k .. "}" .. eq(v))
      elseif order then
        say("Für die erste Stelle gibt es %d Möglichkeiten, für jede weitere eine weniger.", "There are %d possibilities for the first position and one less for every further position.", n)
        local _, f = Y.formula(n, k, true, false)
        w.put("N=" .. (short(n, k) and short(n, k) .. "=" or "") .. f .. eq(v))
      elseif not rep then
        local A = C.count(n, k, true, false)
        local _, f = Y.formula(n, k, true, false)
        say("Zuerst mit Reihenfolge gezählt:", "First counted with order:")
        w.put("N_{\\text{" .. (de and "geordnet" or "ordered") .. "}}=" .. (short(n, k) or f) .. eq(A))
        say("Je $%d!=%s$ Reihenfolgen gehören zur selben Auswahl.", "Each selection occurs in $%d!=%s$ orders.", k, plain(C.factorial(k), nil, de))
        w.put("N=\\frac{" .. (short(n, k) or f) .. "}{" .. k .. "!}=\\binom{" .. n .. "}{" .. k .. "}" .. eq(v))
      else
        say("Eine Auswahl wird als Folge aus %d Sternen (gewählte Elemente) und %d Strichen (Grenzen zwischen den %d Sorten) geschrieben.",
          "A selection is written as a sequence of %d stars (chosen elements) and %d bars (borders between the %d kinds).", k, n - 1, n)
        say("Von den %d Plätzen werden die %d für die Sterne ausgewählt.", "Of the %d places, %d are chosen for the stars.", n + k - 1, k)
        w.put("N=\\binom{" .. n .. "+" .. k .. "-1}{" .. k .. "}=\\binom{" .. n + k - 1 .. "}{" .. k .. "}" .. eq(v))
      end
    end
    return setting(m, w, fill)
  end)
end
-- Laplace: guenstige durch moegliche
function Y.laplace(q)
  return guard(q, "laplace", function(m)
    local de, w = m.de, St.lines()
    local say, gap, fill = speaker(m, w), Y.gaps(m)
    local a, ta, one, pa = Y.expression(q.expr)
    local b, tb, two, pb = Y.expression(q.total)
    if b.sign <= 0 or a.sign < 0 or a > b then error("LaplaceSteps: die Zahl der guenstigen Ergebnisse muss zwischen 0 und der aller Ergebnisse liegen", 0) end
    local R = type(m.reasons) == "string" and m.reasons ~= "true" and m.reasons ~= "false" and K.splittop(strip(m.reasons)) or {}
    if #R > 0 then m.reasons = nil say = speaker(m, w) end
    local E = type(m.event) == "string" and strip(m.event) or "E"
    local function why(i, p, dt, et)
      local r = R[i] and strip(trim(R[i])) or p and (de and p[2] or p[3])
      if r and r ~= "" then say("%s", "%s", dt .. " " .. r) say = say end
    end
    why(1, pb, de and "Mögliche Ergebnisse:" or "Possible outcomes:")
    w.put("|\\Omega|=" .. (two and gap(plain(b, nil, de)) or tb .. "=" .. gap(plain(b, nil, de))))
    why(2, pa, de and "Günstige Ergebnisse:" or "Favourable outcomes:")
    w.put("|" .. E .. "|=" .. (one and gap(plain(a, nil, de)) or ta .. "=" .. gap(plain(a, nil, de))))
    local g = a.sign > 0 and require("hhgym-cas-integer").gcd(a, b) or b
    local c, d = a // g, b // g
    local s = "P(" .. E .. ")=\\stochfrac{|" .. E .. "|}{|\\Omega|}=\\stochfrac{" .. plain(a, nil, de) .. "}{" .. plain(b, nil, de) .. "}"
    if tostring(d) == "1" then s = s .. "=" .. gap(tostring(c))
    else
      if #tostring(d) <= 4 and tostring(g) ~= "1" then s = s .. "=\\stochfrac{" .. gap(tostring(c)) .. "}{" .. gap(tostring(d)) .. "}" end
      local x, cut = decimal(a:number() / b:number(), m.digits or 4, de)
      s = s .. (cut and "\\approx " or "=") .. gap(x)
    end
    w.put(s)
    return setting(m, w, fill)
  end)
end
return Y
