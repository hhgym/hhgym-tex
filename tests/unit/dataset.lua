local T = ...
local W = T.load("hhgym-base-dataset")
local D = { names = { "name", "mass", "radius", "type" }, n = 5, cols = {
  name = { "a", "b", "c", "d", "e" }, mass = { "1", "8", "27", "", "2,5" }, radius = { "1", "2", "3", "4", "0" }, type = { "G", "K", "G", "", "M" } } }
for i, n in ipairs(D.names) do D.cols[i] = D.cols[n] end
local function sel(o) local r = {} for i, k in ipairs(W.select(D, o)) do r[i] = D.cols.name[k] end return table.concat(r) end
T.eq(sel { where = "mass<8" }, "ae", "kleiner")
T.eq(sel { where = "1<mass<=27" }, "bce", "Kette")
T.eq(sel { where = "type=G|M" }, "ace", "Auswahl")
T.eq(sel { where = "type!=G, type" }, "be", "ungleich und vorhanden")
T.eq(sel { where = "type=" }, "d", "leer")
T.eq(sel { where = "mass/radius^3>=1" }, "abc", "Term")
T.eq(sel { sort = "-mass", first = "2" }, "cb", "Sortieren")
T.eq(#W.select(D, { sample = "3" }), 3, "Stichprobe")
T.eq(sel { sample = "3", seed = "7" }, sel { sample = "3", seed = "7" }, "Startzahl")
local f = W.column(D, "log10(mass)*2")
T.ok(math.abs(f(2) - 2 * math.log(8, 10)) < 1e-12, "log10")
T.eq(f(4), nil, "fehlender Wert")
T.eq(W.column(D, "mass/radius")(5), nil, "Teilen durch null")
T.ok(not pcall(W.column, D, "size"), "unbekannte Spalte")
T.ok(not pcall(W.column, D, "os.exit()"), "kein fremder Code")
