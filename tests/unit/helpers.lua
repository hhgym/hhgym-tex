-- Gemeinsame Hilfen der Pakete: hhgym-base, hhgym-base-table, -place, -units, dazu S.edge und S.word
local T = ...
local K, B, Pl, U = T.load("hhgym-base"), T.load("hhgym-base-table"), T.load("hhgym-base-place"), T.load("hhgym-base-units")
local function list(L, soll, text) T.eq(table.concat(K.strings(L), "|"), soll, text) end

-- Texte und Listen
T.eq(K.text(" {a b} "), "a b") T.eq(K.text(nil, "x"), "x") T.eq(K.text(true, "x"), "x") T.eq(K.text(3), "3") T.eq(K.text(nil), nil)
list(K.items("a; b ;; c,d"), "a|b|c,d") list(K.items("a; b, c", ";,"), "a|b|c") list(K.items(nil), "") list(K.items(" ; "), "")
list(K.groups("{a}{ b {c}} x"), "a|b {c}") list(K.groups(true), "") list(K.groups(nil), "")
T.eq(K.join("a", nil, "", false, "b"), "a,b") T.eq(K.join(), "") T.eq(K.join("a", ""), "a")
list(K.concat({ 1, 2 }, {}, { 3 }), "1|2|3")
list(K.multiples(-1, 1, 0.5), "-1.0|-0.5|0.0|0.5|1.0") list(K.multiples(0, 1, 0), "") list(K.multiples(0, 1000, 1), "", "zu viele")

-- runde Teilung: Schritt aus {1, 2, 5} * 10^k, nicht kleiner als top/n
for _, c in ipairs { { 10, 5, 2 }, { 7, 1, 10 }, { 1000, 1, 1000 }, { 0.3, 3, 0.1 }, { 21, 10, 5 } } do T.near(B.nice(c[1], c[2]), c[3]) end
T.near(B.nice(2.001, 1), 5) T.near(B.nice(2.001, 1, 0.001), 2, "mit Spielraum")
for _, z in ipairs { 0.013, 0.7, 3, 48, 999 } do
  local s = B.nice(z, 1) T.ok(s >= z * (1 - 1e-9) and s <= 2.5 * z * (1 + 1e-9), "nice " .. z)
end
local function count(S) local n = 0 for _ in pairs(S) do n = n + 1 end return n end
T.eq(count(B.gapset({ blank = "true" }, 4, 1)), 4) T.eq(count(B.gapset({ gaps = "2" }, 5, 1)), 2) T.eq(count(B.gapset({}, 5, 1)), 0)

-- Groessen
T.near(U.need("2 km", "m"), 2000) T.near(U.need(3, "km"), 3000)
T.fails(function() return U.need("abc", "m") end) T.fails(function() return U.need("2 kg", "m", "m") end, "falsche Dimension")

-- Beschriftung: Ausgabe von Pl.put, Hinweis auf unbekannte Schluessel bei Pl.placing
local got
Pl.put({ node = function(_, st, p, s) got = { st, p, s } end }, "label", { 1, 2 }, nil, "right", 0.5, "A")
T.ok(got[1]:find("^label, anchor=") ~= nil) T.eq(got[3], "A") T.ok(got[2][1] > 1) T.near(got[2][2], 2)
local msg = {}
Pl.placing(nil, function(s) msg[#msg + 1] = s end)({ key = "A" }, "A") T.eq(#msg, 0)

T.near(T.load("rootfinding").edge(function(x) return x * x < 2 end, 0, 5), math.sqrt(2), 1e-9)
T.near(T.load("rootfinding").edge(function(x) return x > 1 end, 3, 0), 1, 1e-9, "nach links")
T.eq(T.load("text").word({ lang = "en" }, "ja", "yes"), "\\text{yes}") T.eq(T.load("text").word({}, "ja", "yes"), "\\text{ja}")
