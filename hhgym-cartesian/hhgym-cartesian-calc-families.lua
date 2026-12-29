-- hhgym-cartesian-calc-families.lua -- Geraden- und Ebenenscharen: Objekte, die von einem Parameter abhaengen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local F = require('hhgym-cartesian-calc-families')
-- Scharen sind gewoehnliche Objekte aus O und P, deren Koordinaten einen Buchstaben enthalten, etwa E_a: x+a*z=2.
--   F.parameter(N)                 Buchstabe, von dem die Objekte N abhaengen, oder nil; Fehler bei mehreren
--   F.member(name, "a=2", id)      legt das Element der Schar fest, liefert seinen Namen (E_2, E_m1, E_1d2)
--   F.cases(N)                     { parameter, art, generic = Ergebnis wie R.classify, special = { { value = Term, r = Ergebnis
--                                  oder nil, wenn es das Objekt nicht gibt }, .. } }, nach dem Wert geordnet
-- Rechenwege wie in O:
--   F.position(N, o)               Lage mit Fallunterscheidung, .cases
--   F.find(N, bedingung, o)        Werte des Parameters; bedingung = Lage (parallel, identical, ..), "orthogonal",
--                                  "distance=3", "length=3", "angle=60"; .values = { Term, .. } oder "all"
--   F.common(name, o)              gemeinsame Punkte aller Elemente, .kind = "none" | "point" | "line" | "all", o.name
--   F.carrier(name, o)             Ebene, in der alle Geraden der Schar liegen, .kind = "plane" | "line" | "space", o.name
-- Gerechnet wird genau; die kritischen Werte sind Nullstellen von Polynomen im Parameter.
local F = {}
local O = require("hhgym-cartesian-calc-objects")
local P = require("hhgym-cartesian-calc-planes")
local R = require("hhgym-cartesian-calc-positions")
local E = require("hhgym-cas-expression")
local L = require("hhgym-cas-linalg")
local Eq = require("hhgym-cas-equation")
local W = require("hhgym-cas-solution")
local St = require("hhgym-cas-steps")
local S = require("hhgym-cas-text")
local fail, word, trim = O.fail, St.word, S.trim

local function terms(v) local r = {} for i, x in ipairs(v) do r[i] = E.new(x) end return r end
local function m(s) return "$" .. s .. "$" end
local function sub(a, b) return terms(L.sub(a, b)) end
local function cross(a, b)
  if #a == 2 then return { E.new(a[1]) * b[2] - E.new(a[2]) * b[1] } end
  return terms(L.cross(a, b))
end
local function var(a) return E.var(a) end
local function truth(yes, o) return "\\text{" .. (yes and word(o, "wahr", "true") or word(o, "falsch", "false")) .. "}" end

------------------------------------------------------------------------
-- Parameter und Elemente
------------------------------------------------------------------------
local function parts(n)                    -- alle Terme eines Objekts
  n = trim(n)
  local f = P.flats[n]
  if not f then return O.vector(n) end
  local r = { table.unpack(f.p) }
  for _, u in ipairs(f.D) do for _, x in ipairs(u) do r[#r + 1] = x end end
  if f.n then for _, x in ipairs(f.n) do r[#r + 1] = x end r[#r + 1] = f.d end
  return r
end
function F.parameter(N)
  local seen, V = {}, {}
  for _, n in ipairs(N) do for _, x in ipairs(parts(n)) do for _, v in ipairs(E.symbols(E.new(x))) do
    if not seen[v] then seen[v] = true V[#V + 1] = v end
  end end end
  if #V > 1 then table.sort(V) fail("mehrere Parameter (" .. table.concat(V, ", ") .. "): bis auf einen zuerst einen Wert festlegen") end
  return V[1]
end
local function needed(N) return F.parameter(N) or fail(table.concat(N, ", ") .. ": hier kommt kein Parameter vor") end
local function put(v, a, x) local r = {} for i, t in ipairs(v) do r[i] = E.subst(t, { [a] = x }) end return r end
-- Element zum Wert x als Gerade, Ebene oder Koordinaten; Fehler, wenn es das nicht gibt
local function at(n, a, x)
  local f = P.flats[n]
  if not f then return put(O.vector(n), a, x) end
  local g = { kind = f.kind, name = f.name, form = f.form, letters = f.letters }
  if f.n and (f.form == "coordinate" or f.form == "normal") then
    g.n, g.d = put(f.n, a, x), E.subst(f.d, { [a] = x })
    if P.zero(g.n) then fail("der Normalenvektor wird zum Nullvektor") end
    P.solve(g)
    if f.form == "normal" then g.p = put(f.p, a, x) end
  else
    g.p, g.D = put(f.p, a, x), {}
    for i, u in ipairs(f.D) do g.D[i] = put(u, a, x) end
  end
  return P.finish(g)
end
local function value(s, a)
  local l, r = s:match("^%s*(%a)%s*=%s*(.+)$")
  if l and l ~= a then fail("der Parameter heißt " .. a .. ", nicht " .. l) end
  local t, err = E.parse(r or s, { names = O.scalars() })
  if not t then fail(err or "nicht lesbar: " .. s) end
  if #E.symbols(t) > 0 then fail("der Wert für " .. a .. " muss eine Zahl sein") end
  return t
end
local count = 0
local function memberid(n, a, x)
  local base = n:match("^(.+)_" .. a .. "$") or n
  local q = x:rational()
  local id
  if q then id = (E.text(x):gsub("%-", "m"):gsub("/", "d")) else count = count + 1 id = "v" .. count end
  return base .. "_" .. id, P.nametex(base):gsub("_{(.-)}$", "_{%1,") .. (P.nametex(base):find("_{") and "" or "_{") .. (q and E.text(x) or E.tex(x)) .. "}"
end
function F.member(n, s, id)
  n = trim(n)
  if not P.flats[n] and not O.kind(n) then fail("das Objekt " .. n .. " gibt es nicht") end
  local a = needed { n }
  local x = type(s) == "string" and value(s, a) or s
  local ok, f = pcall(at, n, a, x)
  if not ok then
    if type(f) ~= "table" then error(f, 0) end
    fail(n .. " gibt es für " .. a .. "=" .. E.text(x) .. " nicht: " .. tostring(f[1]))
  end
  local name, tex = memberid(n, a, x)
  if id then name, tex = trim(id), nil end
  if P.flats[n] then P.store(name, f) else O.set(name, f, O.kind(n)) end
  O.shown[name] = tex
  return name
end

------------------------------------------------------------------------
-- Kritische Werte
------------------------------------------------------------------------
-- reelle Nullstellen des Zaehlers von t; "all", wenn t immer 0 ist
local function roots(t, a, soft)
  t = E.new(t)
  if t:iszero() then return "all" end
  if not E.has(t, a) then return {} end
  local T = Eq.solve(E.text(t) .. "=0", a, {})
  local r = {}
  for _, c in ipairs(T or {}) do
    if #c.conditions > 0 or c.kind == "open" then T = nil break end
    for _, s in ipairs(c.solutions) do if s.t then r[#r + 1] = s.t else T = nil end end
    if not T then break end
  end
  if not T then if soft then return {} end fail("die Gleichung für " .. a .. " lässt sich nicht genau lösen: " .. E.text(t) .. "=0") end
  return r
end
local function poles(v, a, V)
  for _, x in ipairs(v) do
    x = E.new(x)
    if not x.den:const() then for _, z in ipairs(roots(E.new(x.den), a, true)) do V[#V + 1] = z end end
  end
end
local function sorted(V)
  local r = {}
  for _, x in ipairs(V) do
    local new = true
    for _, y in ipairs(r) do new = new and math.abs(E.value(x) - E.value(y)) > 1e-10 end
    if new then r[#r + 1] = x end
  end
  table.sort(r, function(x, y) return E.value(x) < E.value(y) end)
  return r
end
-- gemeinsame Nullstellen mehrerer Terme; "all", wenn alle immer 0 sind
local function together(T, a)
  local C
  for _, t in ipairs(T) do
    local z = roots(t, a, C ~= nil)
    if z ~= "all" then
      if not C then C = z else
        local keep = {}
        for _, x in ipairs(C) do if E.subst(t, { [a] = x }):iszero() then keep[#keep + 1] = x end end
        C = keep
      end
    end
  end
  return C and sorted(C) or "all"
end
F.together = together
local function minors(M)                   -- alle 2x2-Determinanten zweier Zeilen
  local r = {}
  for i = 1, #M[1] do for j = i + 1, #M[1] do r[#r + 1] = E.new(M[1][i]) * M[2][j] - E.new(M[1][j]) * M[2][i] end end
  return r
end
local function row(f) return { f.n[1], f.n[2], f.n[3], f.d } end
local function triple(u, v, w) return E.new(L.triple(u, v, w)) end
-- Terme, an deren Nullstellen sich die Lage aendern kann
local function critical(art, G, H, A)
  local T = {}
  local function more(L_) for _, t in ipairs(L_) do T[#T + 1] = t end end
  if art == "point line" then more(cross(sub(A[1].v, G[1].p), G[1].D[1]))
  elseif art == "point plane" then more { P.dot(H[1].n, A[1].v) - H[1].d }
  elseif art == "lines" or art == "plane lines" then
    local g, h = G[1], G[2]
    local w = sub(h.p, g.p)
    more(cross(g.D[1], h.D[1])) more(cross(w, h.D[1])) more(cross(w, g.D[1]))
    if art == "lines" then more { triple(g.D[1], h.D[1], w) } end
  elseif art == "line plane" then more { P.dot(H[1].n, G[1].D[1]), H[1].d - P.dot(H[1].n, G[1].p) }
  else
    for i = 1, #H do for j = i + 1, #H do more(minors { row(H[i]), row(H[j]) }) end end
    if #H == 3 then
      for k = 1, 4 do
        local M = {}
        for i, f in ipairs(H) do M[i] = {} for j, x in ipairs(row(f)) do if j ~= k then M[i][#M[i] + 1] = x end end end
        more { triple(M[1], M[2], M[3]) }
      end
    end
  end
  return T
end
local function classifyat(N, a, x)
  local names = {}
  local ok, r = pcall(function()
    for i, n in ipairs(N) do
      local f = at(trim(n), a, x)
      names[i] = "cartQ" .. ({ "a", "b", "c" })[i]
      if P.flats[trim(n)] then P.store(names[i], f) else O.set(names[i], f, "point") end
    end
    return (R.classify(names))
  end)
  O.clear(table.concat(names, ","))
  if ok then return r end
  if type(r) ~= "table" then error(r, 0) end
  return nil
end
function F.cases(N)
  local a = needed(N)
  local g, G, H, A = R.classify(N, true)
  local V = {}
  local function add(z) if z ~= "all" then for _, x in ipairs(z) do V[#V + 1] = x end end end
  for _, t in ipairs(critical(g.art, G, H, A)) do add(roots(t, a)) end
  for _, n in ipairs(N) do poles(parts(n), a, V) end
  for _, f in ipairs { G, H } do for _, q in ipairs(f) do     -- hier koennte es das Objekt nicht geben
    if q.kind == "plane" then add(together(q.n, a)) else add(together(q.D[1], a)) end
  end end
  if g.x then poles(E.is(g.x) and { g.x } or g.x, a, V) end
  if g.point then poles(g.point, a, V) end
  if g.line then
    local u = terms(L.cross(H[1].n, H[2].n))                    -- Richtung, die nie zum Nullvektor wird
    if g.art == "planes" and not P.zero(u) then
      local q
      for _, x in ipairs(u) do if not x:iszero() and not q then q = x end end
      if E.has(q, a) or #E.symbols(E.new(g.line.D[1][1])) + #E.symbols(E.new(g.line.D[1][2])) + #E.symbols(E.new(g.line.D[1][3])) > 0 then g.line.D[1] = u end
    end
    poles(g.line.p, a, V) poles(g.line.D[1], a, V)
  end
  V = sorted(V)
  -- die Lage im Allgemeinen an einem unkritischen Wert bestaetigen
  local r = { parameter = a, art = g.art, generic = g, special = {}, objects = { G, H, A } }
  local function pole(x)
    local list = { E.is(g.x) and g.x or nil }
    for _, t in ipairs(type(g.x) == "table" and not E.is(g.x) and g.x or {}) do list[#list + 1] = t end
    for _, t in ipairs(g.point or {}) do list[#list + 1] = t end
    if g.line then for _, v in ipairs { g.line.p, g.line.D[1] } do for _, t in ipairs(v) do list[#list + 1] = t end end end
    for _, t in ipairs(list) do if E.subst(E.new(E.new(t).den), { [a] = x }):iszero() then return true end end
  end
  for _, x in ipairs(V) do
    local q = classifyat(N, a, x)
    if not q or q.kind ~= g.kind or pole(x) then r.special[#r.special + 1] = { value = x, r = q } end
  end
  return r
end

------------------------------------------------------------------------
-- Texte
------------------------------------------------------------------------
local function objecttex(n, o)
  n = trim(n)
  if P.flats[n] then return P.nametex(n) end
  return O.kind(n) and O.nametex(n) or O.pointtex(nil, O.vector(n), o)
end
local function names(N, o)
  local T = {}
  for i, n in ipairs(N) do T[i] = m(objecttex(n, o)) end
  if #T == 1 then return T[1] end
  return table.concat(T, ", ", 1, #T - 1) .. word(o, " und ", " and ") .. T[#T]
end
local phrases = {
  on = { "liegt", "lies" }, off = { "liegt nicht", "does not lie" },
  identical = { "sind identisch", "are identical" }, parallel = { "sind echt parallel", "are parallel and distinct" }, skew = { "sind windschief", "are skew" },
  contained = { "liegt in ", "lies in " }, intersecting = { "schneiden sich in ", "intersect in " }, point = { "schneiden sich in ", "intersect in " }, line = { "schneiden sich in ", "intersect in " },
  two = { "haben keinen gemeinsamen Punkt, zwei Ebenen sind parallel", "have no common point, two planes are parallel" },
  prism = { "schneiden sich paarweise in drei parallelen Geraden", "meet in pairs in three parallel lines" },
}
local function indexed(n, i) return n .. (i and "_{" .. i .. "}" or "") end
-- Satz zur Lage r; i = Index am Schnittgebilde
local function sentence(r, N, o, i, gap)
  local w = word(o, table.unpack(phrases[r.kind]))
  local function box(s) return gap and "\\cartgap{" .. s .. "}" or s end
  if r.art == "point line" or r.art == "point plane" then
    return names({ N[1] }, o) .. " " .. box(w) .. (r.art == "point line" and word(o, " auf ", " on ") or word(o, " in ", " in ")) .. names({ N[2] }, o)
  end
  if r.kind == "contained" then
    local g, e = N[1], N[2]
    if P.flats[trim(g)].kind == "plane" then g, e = e, g end
    return names({ g }, o) .. " " .. box(w .. names({ e }, o))
  end
  if r.point then w = w .. m(indexed(o.name or "S", i) .. O.pointtex(nil, r.point, o))
  elseif r.line then w = w .. m(indexed(o.name or "s", i) .. "\\colon\\," .. P.forms.parameter({ p = r.line.p, D = r.line.D, letters = { "t" } }, o)) end
  return names(N, o) .. " " .. box(w)
end
local function values(V, a, o, rel, by)
  local T = {}
  for i, x in ipairs(V) do T[i] = m(a .. (rel or "=") .. E.tex(x, o)) end
  if #T < 2 then return T[1] or "" end
  return table.concat(T, ", ", 1, #T - 1) .. (by or word(o, " oder ", " or ")) .. T[#T]
end
local function indextex(x) return x:rational() and E.text(x) or E.tex(x) end
-- Fallunterscheidung als Tabelle
local function summary(c, N, o, gap)
  local a, T = c.parameter, {}
  local function line(k, s) T[#T + 1] = "\\text{" .. k .. "}&\\text{" .. s .. ".}" end
  local used = {}
  for i, s in ipairs(c.special) do
    if not used[i] then
      local V = { s.value }
      if not (s.r and (s.r.point or s.r.line)) then          -- gleiche Lage zusammenfassen
        for j = i + 1, #c.special do
          local q = c.special[j]
          if (q.r and q.r.kind) == (s.r and s.r.kind) then used[j] = true V[#V + 1] = q.value end
        end
      end
      line(word(o, "für ", "for ") .. values(V, a, o) .. ":", s.r and sentence(s.r, N, o, indextex(s.value), gap)
        or word(o, "Das Objekt gibt es nicht", "The object does not exist"))
    end
  end
  local V = {}
  for i, s in ipairs(c.special) do V[i] = E.tex(s.value, o) end
  local k = #V == 0 and word(o, "für jedes ", "for every ") .. m(a) or word(o, "für ", "for ") .. m(a .. (#V == 1 and "\\neq " .. V[1] or "\\notin\\{" .. table.concat(V, o.lang == "en" and ",\\," or ";\\,") .. "\\}"))
  table.insert(T, 1, "\\text{" .. k .. ":}&\\text{" .. sentence(c.generic, N, o, a, gap) .. ".}")
  return "$\\begin{array}{@{}l@{\\quad}l@{}}" .. table.concat(T, "\\\\\\noalign{\\vskip0.8ex}") .. "\\end{array}$"
end

------------------------------------------------------------------------
-- Rechenwege
------------------------------------------------------------------------
-- Gleichung l = r nach a aufloesen
local function solve(w, l, r, a, o)
  l, r = E.new(l), E.new(r)
  if not E.has(l - r, a) then
    w.open()
    w.put(O.numtex(l, o) .. "=" .. O.numtex(r, o))
    w.remark(truth(l == r, o))
    return
  end
  local T, err = W.equation(E.text(l) .. "=" .. E.text(r), a, { lang = o.lang })
  if not T then fail(err) end
  T.pending = nil
  T[1].s = E.tex(l, o) .. "=" .. E.tex(r, o)
  if T[2] and T[2].s == T[1].s and #(T[2].before or {}) == 0 then T[1].note = T[2].note table.remove(T, 2) end
  T[1].before = { table.unpack(w.rows().pending) }
  w.pendingclear()
  w.append(T)
  -- Loesungen als letzte Zeile
  local V = roots(l - r, a)
  local Z = {}
  for i, x in ipairs(sorted(V)) do Z[i] = a .. "=" .. E.tex(x, o) end
  if #Z > 0 then w.put(table.concat(Z, "\\;\\lor\\;")) end
end
local function lines()
  local w = St.lines()
  local comment, rows = w.comment, w.rows
  function w.pendingclear() local b = rows().pending for i = #b, 1, -1 do b[i] = nil end end
  function w.finish(s) local T = rows() if T.pending and #T.pending == 0 then T.pending = nil end return T end
  return w
end
local function known(V, a, o, none, any)
  if V == "all" then return any end
  if #V == 0 then return none end
  return word(o, "Das gilt nur für ", "This holds only for ") .. values(V, a, o) .. "."
end
local ways = {}
ways["point plane"] = function(w, c, N, o)
  local f, v, a = c.objects[2][1], c.objects[3][1].v, c.parameter
  w.put(P.head(f) .. P.forms.coordinate(f, o))
  w.comment(names({ N[1] }, o) .. word(o, " einsetzen:", " inserted:"))
  solve(w, P.dot(f.n, v), f.d, a, o)
end
ways["point line"] = function(w, c, N, o)
  local g, v, a = c.objects[1][1], c.objects[3][1].v, c.parameter
  local t = g.letters[1]
  w.put(P.sum(g.p, g.D, { t }, o) .. "=" .. O.columntex(v, o))
  for i = 1, g.dim do w.open() w.put(O.numtex(g.p[i] + g.D[1][i] * var(t), o) .. "=" .. O.numtex(v[i], o), nil, P.roman(i)) end
  local V = together(cross(sub(v, g.p), g.D[1]), a)
  w.comment(known(V, a, o, word(o, "Für keinen Wert von $" .. a .. "$ sind alle Gleichungen erfüllt.", "For no value of $" .. a .. "$ all equations hold."),
    word(o, "Für jedes $" .. a .. "$ gibt es eine Lösung.", "There is a solution for every $" .. a .. "$.")))
end
-- u = k v als Zeilen mit den gemeinsamen Nullstellen
local function dependent(w, u, v, a, o)
  w.open()
  w.put(O.columntex(u, o) .. "=k\\cdot " .. O.columntex(v, o))
  for i = 1, #u do w.open() w.put(O.numtex(u[i], o) .. "=" .. O.linear({ { v[i], "k" } }, o), nil, P.roman(i)) end
  local V = together(cross(u, v), a)
  if type(V) == "table" then                -- Nullvektoren nicht mitzaehlen
    local keep = {}
    for _, x in ipairs(V) do if not P.zero(put(u, a, x)) and not P.zero(put(v, a, x)) then keep[#keep + 1] = x end end
    V = keep
  end
  w.comment(known(V, a, o, word(o, "Für keinen Wert von $" .. a .. "$ gibt es ein solches $k$.", "For no value of $" .. a .. "$ there is such a $k$."),
    word(o, "Sie sind für jedes $" .. a .. "$ linear abhängig.", "They are linearly dependent for every $" .. a .. "$.")))
  return V
end
local function linepair(w, c, N, o)
  local g, h, a = c.objects[1][1], c.objects[1][2], c.parameter
  w.comment(word(o, "Für welche $" .. a .. "$ sind die Richtungsvektoren linear abhängig?", "For which $" .. a .. "$ are the direction vectors linearly dependent?"))
  local V = dependent(w, g.D[1], h.D[1], a, o)
  if V == "all" then
    w.comment(word(o, "Wann liegt der Stützpunkt von ", "When does the given point of ") .. m(P.nametex(g.name)) .. word(o, " auf ", " lie on ") .. m(P.nametex(h.name)) .. "?")
    dependent(w, sub(g.p, h.p), h.D[1], a, o)
    return
  end
  for _, x in ipairs(V) do
    w.comment(word(o, "Für ", "For ") .. m(a .. "=" .. E.tex(x, o)) .. word(o, " bleibt zu prüfen, ob ein Punkt der einen Geraden auf der anderen liegt:", " check whether a point of one line lies on the other:"))
    local q, p, u = put(g.p, a, x), put(h.p, a, x), put(h.D[1], a, x)
    w.open()
    w.put(O.columntex(q, o) .. "=" .. P.sum(p, { u }, h.letters, o))
    w.remark(truth(P.zero(cross(sub(q, p), u)), o))
  end
  if g.dim == 2 then return end
  local s = P.system({ g.name, h.name }, o)
  w.comment(#V > 0 and word(o, "Sonst gemeinsame Punkte durch Gleichsetzen suchen:", "Otherwise look for common points by equating:") or word(o, "Gemeinsame Punkte durch Gleichsetzen suchen:", "Look for common points by equating:"))
  w.append((function() local r = s.rows r[1].before = w.rows().pending and { table.unpack(w.rows().pending) } or {} w.pendingclear() r[1].arrow = nil return r end)())
  local t = triple(g.D[1], h.D[1], sub(h.p, g.p))
  w.comment(word(o, "Lösbar ist es genau dann, wenn beide Geraden in einer Ebene liegen.", "It has a solution exactly if both lines lie in one plane."))
  w.comment(word(o, "Mit dem Vektor $\\vec{w}$ zwischen den Stützpunkten heißt das $(\\vec{u}\\times\\vec{v})\\cdot\\vec{w}=0$:",
    "With the vector $\\vec{w}$ between the given points this means $(\\vec{u}\\times\\vec{v})\\cdot\\vec{w}=0$:"))
  solve(w, t, 0, a, o)
end
ways.lines, ways["plane lines"] = linepair, linepair
ways["line plane"] = function(w, c, N, o)
  local g, f, a = c.objects[1][1], c.objects[2][1], c.parameter
  local s = P.system({ g.name, f.name }, o)
  local x, k, b = g.letters[1], P.dot(f.n, g.D[1]), f.d - P.dot(f.n, g.p)
  s.rows[#s.rows].s = (k:iszero() and "0" or (O.numtex(k, o) == "1" and "" or O.guard(O.numtex(k, o)) .. "\\cdot ") .. x) .. "=" .. O.numtex(b, o)
  w.append(s.rows)
  if k:iszero() then
    w.comment(word(o, "Die Gerade schneidet die Ebene für kein $" .. a .. "$ in nur einem Punkt. Sie liegt in der Ebene, wenn die rechte Seite 0 ist:", "The line never meets the plane in just one point. It lies in the plane if the right-hand side is 0:"))
    solve(w, b, 0, a, o)
    return
  end
  if E.has(k, a) then
    w.comment(word(o, "Der Faktor vor $" .. x .. "$ ist 0 für:", "The factor of $" .. x .. "$ is 0 for:"))
    solve(w, k, 0, a, o)
    for _, z in ipairs(sorted(roots(k, a))) do
      local d = E.subst(b, { [a] = z })
      w.comment(word(o, "Einsetzen von ", "Insert ") .. m(a .. "=" .. E.tex(z, o)) .. ":")
      w.open()
      w.put("0\\cdot " .. x .. "=" .. O.numtex(d, o))
      w.remark(truth(d:iszero(), o))
    end
    if #roots(k, a) > 0 then w.comment(word(o, "Sonst darf man durch den Faktor teilen:", "Otherwise divide by the factor:")) end
  end
  w.open()
  w.put(x .. "=" .. O.numtex(b / k, o))
end
ways.planes = function(w, c, N, o)
  local e, f, a = c.objects[2][1], c.objects[2][2], c.parameter
  for _, x in ipairs { e, f } do w.open() w.put(P.head(x) .. P.forms.coordinate(x, o)) end
  w.comment(word(o, "Für welche $" .. a .. "$ sind die Normalenvektoren linear abhängig?", "For which $" .. a .. "$ are the normal vectors linearly dependent?"))
  local V = dependent(w, e.n, f.n, a, o)
  if V == "all" then
    w.comment(word(o, "Identisch sind die Ebenen, wenn derselbe Faktor auch auf der rechten Seite passt:", "The planes are identical if the same factor fits on the right-hand side:"))
    for i, x in ipairs(f.n) do if not x:iszero() then solve(w, e.d, e.n[i] / x * f.d, a, o) break end end
    return
  end
  for _, x in ipairs(V) do
    local n1, n2, d1, d2 = put(e.n, a, x), put(f.n, a, x), E.subst(e.d, { [a] = x }), E.subst(f.d, { [a] = x })
    local k
    for i, y in ipairs(n2) do if not y:iszero() then k = n1[i] / y break end end
    w.comment(word(o, "Rechte Seiten für ", "Right-hand sides for ") .. m(a .. "=" .. E.tex(x, o)) .. word(o, " mit ", " with ") .. m("k=" .. O.numtex(k, o)) .. ":")
    w.open()
    w.put(O.numtex(d1, o) .. "=" .. O.numtex(k, o) .. "\\cdot " .. O.guard(O.numtex(d2, o)))
    w.remark(truth(d1 == k * d2, o))
  end
end
ways["three planes"] = function(w, c, N, o)
  local H, a = c.objects[2], c.parameter
  local T = {}
  for i, f in ipairs(H) do w.open() w.put(P.forms.coordinate(f, o), nil, P.roman(i)) T[i] = "\\vec{n}_{" .. i .. "}" end
  w.comment(word(o, "Genau einen gemeinsamen Punkt gibt es bei linear unabhängigen Normalenvektoren.", "There is exactly one common point if the normal vectors are linearly independent."))
  w.comment(word(o, "Linear abhängig sind sie, wenn $(\\vec{n}_{1}\\times\\vec{n}_{2})\\cdot\\vec{n}_{3}=0$ gilt:",
    "They are linearly dependent if $(\\vec{n}_{1}\\times\\vec{n}_{2})\\cdot\\vec{n}_{3}=0$:"))
  solve(w, triple(H[1].n, H[2].n, H[3].n), 0, a, o)
  for _, s in ipairs(c.special) do
    if s.r and s.r.kind ~= "point" then
      local M = {}
      for i, f in ipairs(H) do M[i] = put(row(f), a, s.value) end
      w.comment(word(o, "System für ", "System for ") .. m(a .. "=" .. E.tex(s.value, o)) .. ":")
      for i, r in ipairs(M) do w.open() w.put(P.left({ r[1], r[2], r[3] }, o) .. "=" .. O.numtex(r[4], o), nil, P.roman(i)) end
      w.comment(s.r.line and word(o, "Es hat unendlich viele Lösungen.", "It has infinitely many solutions.") or s.r.kind == "identical" and word(o, "Alle Gleichungen beschreiben dieselbe Ebene.", "All equations describe the same plane.")
        or word(o, "Es hat keine Lösung.", "It has no solution."))
    end
  end
end
local function closed(w)                   -- Text am Ende in die Tabelle uebernehmen
  local T = w.rows()
  local why = T.pending and #T.pending > 0 and table.concat(T.pending, " ") .. "\\rule[-1.4ex]{0pt}{0pt}" or nil
  T.pending = nil
  return T, why
end
function F.position(N, o)
  o = o or {}
  for i, n in ipairs(N) do N[i] = trim(n) end
  local c = F.cases(N)
  local w = lines()
  if #N == 2 and c.art:find("^point") and P.flats[N[1]] then N = { N[2], N[1] } end
  ways[c.art](w, c, N, o)
  local T, why = closed(w)
  return { rows = T, why = why, cases = c, text = summary(c, N, o), gap = summary(c, N, o, true) }
end

------------------------------------------------------------------------
-- Parameter aus einer Bedingung
------------------------------------------------------------------------
local function object(n)
  local f = P.flats[n]
  if f then return f.kind, f end
  local v = O.vector(n)
  return O.kind(n) == "point" and "point" or n:find("^%(") and "point" or "vector", v
end
local function square(v) return P.dot(v, v) end
local function columns(u, v, o) return O.columntex(u, o) .. "\\cdot " .. O.columntex(v, o) end
local alias = { lies = "on", contains = "on", touching = "intersecting", equal = "identical" }
local possible = { on = 1, off = 1, parallel = 1, identical = 1, intersecting = 1, skew = 1, contained = 1, point = 1, line = 1, prism = 1, two = 1 }
local function finish(w, V, a, o)
  local T, why = closed(w)
  local text
  if V == "all" then text = word(o, "Die Bedingung gilt für jedes $" .. a .. "$.", "The condition holds for every $" .. a .. "$.")
  elseif #V == 0 then text = word(o, "Die Bedingung gilt für keinen Wert von $" .. a .. "$.", "The condition holds for no value of $" .. a .. "$.")
  else text = word(o, "Die Bedingung gilt für ", "The condition holds for ") .. values(V, a, o) .. "." end
  local Z = {}
  if type(V) == "table" then for i, x in ipairs(V) do Z[i] = a .. "=" .. E.tex(x, o) end end
  return { rows = T, why = why, values = V, note = text, tex = #Z > 0 and table.concat(Z, "\\;\\lor\\;") or nil }
end
function F.find(N, s, o)
  o = o or {}
  for i, n in ipairs(N) do N[i] = trim(n) end
  local a = needed(N)
  local key, arg = trim(s):match("^(%a+)%s*=%s*(.+)$")
  key = key or trim(s)
  key = alias[key] or key
  local w = lines()
  if possible[key] and not arg then
    local r = F.position(N, o)
    local V = {}
    for _, q in ipairs(r.cases.special) do if q.r and q.r.kind == key then V[#V + 1] = q.value end end
    local z = finish(w, V, a, o)
    if r.cases.generic.kind == key then
      local X = {}
      for i, q in ipairs(r.cases.special) do if not q.r or q.r.kind ~= key then X[#X + 1] = q.value end end
      z.values, z.excluded, z.tex = "all", X, nil
      z.note = #X == 0 and word(o, "Die Bedingung gilt für jedes $" .. a .. "$.", "The condition holds for every $" .. a .. "$.")
        or word(o, "Die Bedingung gilt für jedes $" .. a .. "$ außer ", "The condition holds for every $" .. a .. "$ except ") .. values(X, a, o, "=", word(o, " und ", " and ")) .. "."
    end
    z.rows, z.why = r.rows, r.why
    return z
  end
  local K, X = {}, {}
  for i, n in ipairs(N) do K[i], X[i] = object(n) end
  local art = table.concat(K, " ")
  if art == "plane line" or art == "line point" or art == "plane point" then
    N, K, X = { N[2], N[1] }, { K[2], K[1] }, { X[2], X[1] }
    art = table.concat(K, " ")
  end
  local function direction(i) return K[i] == "vector" and X[i] or K[i] == "line" and X[i].D[1] or K[i] == "plane" and X[i].n or fail("Punkte haben keine Richtung") end
  local letter = function(i) return K[i] == "plane" and "\\vec{n}" or K[i] == "vector" and O.nametex(N[i]) or "\\vec{u}" end
  local function good(V, ...)               -- Nullvektoren ausnehmen
    if V == "all" then return V end
    local r = {}
    for _, x in ipairs(V) do
      local ok = true
      for _, v in ipairs { ... } do ok = ok and not P.zero(put(v, a, x)) end
      if ok then r[#r + 1] = x end
    end
    return r
  end
  if key == "orthogonal" and not arg then
    if #N ~= 2 then fail("orthogonal braucht zwei Objekte") end
    local u, v = direction(1), direction(2)
    if art == "line plane" or art == "vector plane" then
      w.comment(word(o, "Der Richtungsvektor muss ein Vielfaches des Normalenvektors sein:", "The direction vector has to be a multiple of the normal vector:"))
      return finish(w, dependent(w, u, v, a, o), a, o)
    end
    w.comment(word(o, "Das Skalarprodukt muss 0 sein:", "The scalar product has to be 0:"))
    w.open()
    w.put(columns(u, v, o) .. "=0")
    solve(w, P.dot(u, v), 0, a, o)
    return finish(w, good(together({ P.dot(u, v) }, a), u, v), a, o)
  elseif key == "parallel" or possible[key] then fail(key .. ": diese Bedingung passt nicht zu den Objekten")
  end
  if not arg then fail("erwartet wird on, contained, parallel, identical, intersecting, skew, orthogonal, distance=.., length=.. oder angle=.., nicht " .. key) end
  local d = E.parse(arg, { names = O.scalars() }) or fail("nicht lesbar: " .. arg)
  if #E.symbols(d) > 0 then fail(key .. ": hier muss eine Zahl stehen") end
  local function check(x, y) solve(w, x, y, a, o) return together({ x - y }, a) end
  local squared = word(o, "Beide Seiten sind nicht negativ, darum darf man quadrieren:", "Both sides are not negative, so squaring is allowed:")
  local dt = O.numtex(d, o)
  if key == "length" or key == "distance" then
    if E.value(d) < 0 then fail(key .. ": die Zahl darf nicht negativ sein") end
    if key == "length" and art == "vector" or art == "point point" then
      local v = key == "length" and art == "vector" and X[1] or sub(X[2], X[1])
      w.put("\\left|" .. O.columntex(v, o) .. "\\right|=" .. dt)
      w.comment(squared)
      return finish(w, check(square(v), d * d), a, o)
    elseif art == "point plane" then
      local f, v = X[2], X[1]
      local l, n = P.dot(f.n, v) - f.d, square(f.n)
      w.comment(word(o, "Abstandsformel mit den Koordinaten von ", "Distance formula with the coordinates of ") .. names({ N[1] }, o) .. ":")
      w.open()
      w.put("\\frac{\\left|" .. O.numtex(l, o) .. "\\right|}{\\sqrt{" .. O.numtex(n, o) .. "}}=" .. dt)
      w.comment(word(o, "Mit der Wurzel multiplizieren und quadrieren, beide Seiten sind nicht negativ:", "Multiply by the root and square, both sides are not negative:"))
      return finish(w, good(check(l * l, d * d * n), f.n), a, o)
    elseif art == "point line" then
      local g, v = X[2], X[1]
      local q, u = sub(v, g.p), g.D[1]
      local c = cross(q, u)
      w.comment(word(o, "Abstand über die Fläche des Parallelogramms aus $\\vec{w}$ (Stützpunkt nach ", "Distance by the area of the parallelogram of $\\vec{w}$ (given point to ") .. names({ N[1] }, o) .. word(o, ") und $\\vec{u}$:", ") and $\\vec{u}$:"))
      w.open()
      w.put("\\frac{\\left|\\vec{w}\\times\\vec{u}\\right|}{\\left|\\vec{u}\\right|}=" .. dt)
      w.comment(squared)
      return finish(w, good(check(square(c), d * d * square(u)), u), a, o)
    end
    fail(key == "length" and "length braucht einen Vektor oder zwei Punkte" or "distance geht für zwei Punkte, Punkt und Gerade, Punkt und Ebene")
  elseif key == "angle" then
    if #N ~= 2 then fail("angle braucht zwei Objekte") end
    local deg = d:rational() and E.value(d)
    local cos2 = ({ [0] = "1", [30] = "3/4", [45] = "1/2", [60] = "1/4", [90] = "0" })[deg] or art == "vector vector" and ({ [120] = "1/4", [135] = "1/2", [150] = "3/4", [180] = "1" })[deg]
    if not cos2 then fail("angle: genau geht es für 0, 30, 45, 60 und 90 Grad, bei Vektoren auch für 120, 135, 150 und 180") end
    local u, v = direction(1), direction(2)
    local c = E.parse(cos2)
    local sine = art == "line plane" or art == "vector plane"
    if sine then c = 1 - c end
    local l, n = P.dot(u, v), square(u) * square(v)
    local abs = art ~= "vector vector"
    w.put("\\frac{" .. (abs and "\\left|" or "") .. letter(1) .. "\\cdot " .. (letter(1) == letter(2) and letter(2):gsub("\\vec{(%a)}", "\\vec{%1}'") or letter(2)) .. (abs and "\\right|" or "") .. "}{\\left|" .. letter(1) .. "\\right|\\cdot\\left|"
      .. (letter(1) == letter(2) and letter(2):gsub("\\vec{(%a)}", "\\vec{%1}'") or letter(2)) .. "\\right|}=" .. (sine and "\\sin " or "\\cos ") .. O.numtex(d, o) .. "^\\circ")
    if abs then w.comment(squared)
    else
      w.comment(word(o, "Quadrieren; danach bleibt das Vorzeichen des Skalarprodukts zu prüfen:", "Square; afterwards the sign of the scalar product has to be checked:"))
    end
    local V = good(check(l * l, c * n), u, v)
    if not abs and V ~= "all" then
      local r = {}
      for _, x in ipairs(V) do
        local y = E.value(E.subst(l, { [a] = x }))
        local ok = deg == 90 or (deg < 90) == (y > 0)
        w.comment(m(a .. "=" .. E.tex(x, o)) .. ": " .. m(columns({ var("p") }, { var("q") }, o):gsub("^.*$", letter(1) .. "\\cdot " .. letter(2)) .. "=" .. O.numtex(E.subst(l, { [a] = x }), o)) .. (ok and word(o, ", passt.", ", fits.") or word(o, ", passt nicht.", ", does not fit.")))
        if ok then r[#r + 1] = x end
      end
      V = r
    end
    return finish(w, V, a, o)
  end
  fail("die Bedingung " .. key .. " gibt es nicht")
end

------------------------------------------------------------------------
-- Gemeinsame Punkte und Traegerebene
------------------------------------------------------------------------
-- Koeffizienten von a^0, a^1, .. eines Vektors, der hoechstens gemeinsame Nenner hat
local function powers(v, a)
  local r, top = {}, 0
  for i, x in ipairs(v) do
    local C, n = E.poly(E.new(x), a)
    if not C then fail("hier dürfen nur Polynome in " .. a .. " stehen") end
    for k = 0, n do r[k] = r[k] or {} r[k][i] = C[k] end
    top = math.max(top, n)
  end
  for k = 0, top do r[k] = r[k] or {} for i = 1, #v do r[k][i] = r[k][i] or E.new(0) end end
  return r, top
end
local function withoutfractions(v, a)
  local d = E.new(1)
  for _, x in ipairs(v) do x = E.new(x) if not (x * d).den:const() then d = d * E.new((x * d).den) end end
  local r = {}
  for i, x in ipairs(v) do r[i] = E.new(x) * d end
  return r
end
local function result(f, name, o)          -- Punkt oder Gerade speichern und schreiben
  if #f.D == 0 then
    O.set(name, f.p, "point")
    return O.pointtex(name, f.p, o)
  end
  f.kind = "line"
  P.finish(f)
  P.store(name, f)
  return P.head(f) .. P.forms.parameter(f, o)
end
local function power(a, k) return k == 0 and "" or k == 1 and a or a .. "^{" .. k .. "}" end
function F.common(n, o)
  o = o or {}
  n = trim(n)
  local a = needed { n }
  local f = P.get(n)
  local w, A = lines(), {}
  local t = m(P.nametex(n))
  if f.kind == "plane" then
    local C, top = powers(withoutfractions(row(f), a), a)
    w.put(P.head(f) .. P.forms.coordinate(f, o))
    w.comment(word(o, "Nach Potenzen von $" .. a .. "$ ordnen:", "Sort by powers of $" .. a .. "$:"))
    local T = {}
    for k = 0, top do
      local c = C[k]
      if not P.zero(c) then
        local s = P.zero({ c[1], c[2], c[3] }) and O.numtex(-c[4], o) or P.left({ c[1], c[2], c[3] }, o) .. (c[4]:iszero() and "" or (function() local z = O.numtex(-c[4], o) return z:find("^%-") and z or "+" .. z end)())
        T[#T + 1] = (k == 0 and "" or power(a, k) .. "\\cdot ") .. "\\left(" .. s .. "\\right)"
        A[#A + 1] = c
      end
    end
    w.open()
    w.put(table.concat(T, "+") .. "=0")
    w.comment(word(o, "Das gilt genau dann für jedes $" .. a .. "$, wenn alle Klammern 0 sind:", "This holds for every $" .. a .. "$ exactly if all brackets are 0:"))
    for i, c in ipairs(A) do w.open() w.put(P.left({ c[1], c[2], c[3] }, o) .. "=" .. O.numtex(c[4], o), nil, P.roman(i)) end
    local M = {}
    for i, c in ipairs(A) do M[i] = {} for j, x in ipairs(c) do M[i][j] = x:rational() or x end end
    local s = P.fromsystem(M)
    local T_ = closed(w)
    if s and #s.D == 2 then return { rows = T_, kind = "all", note = word(o, "Alle Ebenen der Schar sind identisch.", "All planes of the family are identical.") } end
    if not s then
      local b = "cartz"
      local par = P.zero(cross(f.n, put(f.n, a, var("z"))))
      return { rows = T_, kind = "none", parallel = par, note = par and word(o, "Das System hat keine Lösung. Die Ebenen der Schar sind parallel zueinander.", "The system has no solution. The planes of the family are parallel to each other.")
        or word(o, "Das System hat keine Lösung: Kein Punkt liegt in allen Ebenen der Schar.", "The system has no solution: no point lies in all planes of the family.") }
    end
    local kind = #s.D == 0 and "point" or "line"
    local z = result(s, o.name or kind == "point" and "S" or "s", o)
    return { rows = T_, kind = kind, value = s, note = kind == "point" and word(o, "Alle Ebenen der Schar gehen durch genau einen gemeinsamen Punkt ", "All planes of the family pass through exactly one common point ") .. m(z) .. "."
      or word(o, "Alle Ebenen der Schar enthalten die Trägergerade ", "All planes of the family contain the line ") .. m(z) .. "." }
  end
  -- Geraden: X liegt auf jeder Geraden, wenn (X - p) x u = 0 fuer jedes a gilt
  local p, u = f.p, f.D[1]
  local Z = f.dim == 2 and { { u[2], -u[1], p[1] * u[2] - p[2] * u[1] } } or {}
  if f.dim == 3 then
    local c = cross(p, u)
    local z = E.new(0)
    Z = { { z, u[3], -u[2], c[1] }, { -u[3], z, u[1], c[2] }, { u[2], -u[1], z, c[3] } }
  end
  for _, r in ipairs(Z) do
    local C, top = powers(withoutfractions(r, a), a)
    for k = 0, top do if not P.zero(C[k]) then A[#A + 1] = {} for j, x in ipairs(C[k]) do A[#A][j] = x:rational() or x end end end
  end
  local s = P.fromsystem(A)
  if s and #s.D == 1 then
    w.put(P.head(f) .. P.forms.parameter(f, o))
    return { rows = closed(w), kind = "all", note = word(o, "Alle Geraden der Schar sind identisch.", "All lines of the family are identical.") }
  end
  if P.zero(cross(u, put(u, a, var("z")))) then
    w.comment(word(o, "Die Richtungsvektoren sind für alle Werte von $" .. a .. "$ linear abhängig:", "The direction vectors are linearly dependent for all values of $" .. a .. "$:"))
    w.put(P.head(f) .. P.forms.parameter(f, o))
    return { rows = closed(w), kind = "none", parallel = true, note = word(o, "Die Geraden der Schar sind parallel zueinander.", "The lines of the family are parallel to each other.") }
  end
  -- zwei Elemente schneiden
  local V, G = {}, {}
  for _, x in ipairs { 0, 1, -1, 2, -2, 3 } do
    if #V < 2 then
      local ok, g = pcall(at, n, a, E.new(x))
      if ok and (#V == 0 or not P.parallel(g.D[1], G[1].D[1])) then V[#V + 1], G[#G + 1] = x, g end
    end
  end
  local base = {}
  for i, x in ipairs(V) do
    local _, tex = memberid(n, a, E.new(x))
    base[i] = tex
  end
  w.comment(word(o, "Zwei Geraden der Schar schneiden, ", "Intersect two lines of the family, ") .. m(base[1]) .. word(o, " und ", " and ") .. m(base[2]) .. ":")
  local x, y = "r", "s"
  if a == "r" or a == "s" then x, y = "t", "k" end
  w.put(P.sum(G[1].p, G[1].D, { x }, o) .. "=" .. P.sum(G[2].p, G[2].D, { y }, o))
  local X = L.system(O.system(sub(G[2].p, G[1].p), { G[1].D[1], terms(L.scale(-1, G[2].D[1])) }))
  if X.kind == "none" then
    w.comment(word(o, "Das System hat keine Lösung.", "The system has no solution."))
    local T, why = closed(w)
    return { rows = T, why = why, kind = "none", note = word(o, "Die Geraden der Schar haben keinen gemeinsamen Punkt.", "The lines of the family have no common point.") }
  end
  local q = terms(X.x)
  local pt = terms(L.add(G[1].p, L.scale(q[1], G[1].D[1])))
  w.put(x .. "=" .. O.numtex(q[1], o) .. "\\;\\land\\;" .. y .. "=" .. O.numtex(q[2], o))
  local name = o.name or "S"
  w.comment(word(o, "Das ergibt ", "This gives ") .. m(O.pointtex(name, pt, o)) .. word(o, ". Punktprobe für jedes $" .. a .. "$:", ". Check for every $" .. a .. "$:"))
  w.open()
  w.put(P.sum(p, { u }, { x }, o) .. "=" .. O.columntex(pt, o))
  if s then
    local k
    for i, c in ipairs(u) do if not c:iszero() and not k then k = (pt[i] - p[i]) / c end end
    w.remark(word(o, "\\text{Lösung }", "\\text{solution }") .. x .. "=" .. O.numtex(k, o))
    O.set(name, pt, "point")
    return { rows = closed(w), kind = "point", value = s, note = word(o, "Alle Geraden der Schar gehen durch ", "All lines of the family pass through ") .. m(O.pointtex(name, pt, o)) .. "." }
  end
  w.remark("\\text{" .. word(o, "nicht für jedes ", "not for every ") .. "}" .. a)
  return { rows = closed(w), kind = "none", note = word(o, "Die Geraden der Schar haben keinen gemeinsamen Punkt.", "The lines of the family have no common point.") }
end
function F.carrier(n, o)
  o = o or {}
  n = trim(n)
  local a = needed { n }
  local f = P.get(n, "line")
  if f.dim ~= 3 then fail("eine Trägerebene gibt es nur im Raum") end
  local C, i = powers(f.p, a)
  local D, j = powers(f.D[1], a)
  local w = lines()
  local V, T, r = {}, {}, f.letters[1]
  for k = 1, i do if not P.zero(C[k]) then V[#V + 1] = C[k] T[#T + 1] = power(a, k) .. "\\cdot " .. O.columntex(C[k], o) end end
  for k = 0, j do if not P.zero(D[k]) then V[#V + 1] = D[k] T[#T + 1] = r .. (k > 0 and "\\," .. power(a, k) or "") .. "\\cdot " .. O.columntex(D[k], o) end end
  w.put(P.head(f) .. P.forms.parameter(f, o))
  w.comment(word(o, "Nach dem Parameter $" .. a .. "$ aufteilen:", "Split by the parameter $" .. a .. "$:"))
  w.open()
  w.put("\\vec{x}=" .. (P.zero(C[0]) and "" or O.columntex(C[0], o) .. "+") .. table.concat(T, "+"))
  local B = {}
  for _, v in ipairs(V) do
    local K = { table.unpack(B) }
    K[#K + 1] = v
    local Q = {}
    for x, z in ipairs(K) do Q[x] = {} for y, t in ipairs(z) do Q[x][y] = t:rational() or t end end
    if L.independent(Q) then B = K end
  end
  local head = word(o, "Von diesen Vektoren sind ", "Of these vectors ")
  if #B == 1 then return { rows = closed(w), kind = "line", note = word(o, "Alle Vektoren sind linear abhängig, alle Geraden der Schar sind identisch.", "All vectors are linearly dependent, all lines of the family are identical.") } end
  if #B == 3 then return { rows = closed(w), kind = "space", note = head .. word(o, "drei linear unabhängig: Die Geraden der Schar liegen nicht in einer gemeinsamen Ebene.", "three are linearly independent: the lines of the family do not lie in one plane.") } end
  local e = P.finish { kind = "plane", p = C[0], D = B, form = "parameter" }
  P.store(o.name or "E", e)
  w.comment(head .. word(o, "nur zwei linear unabhängig. Sie spannen eine Ebene auf:", "only two are linearly independent. They span a plane:"))
  w.open()
  w.put("\\vec{x}=" .. P.sum(e.p, e.D, e.letters, o))
  return { rows = closed(w), kind = "plane", value = e, note = word(o, "Alle Geraden der Schar liegen in ", "All lines of the family lie in ") .. m(P.head(e) .. P.forms.coordinate(e, o)) .. "." }
end
F.solve, F.lines, F.closed = solve, lines, closed
R.family = F
return F
