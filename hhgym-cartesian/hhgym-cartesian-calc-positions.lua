-- hhgym-cartesian-calc-positions.lua -- Lagebeziehungen von Geraden und Ebenen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local R = require('hhgym-cartesian-calc-positions')
--   R.classify({ "g", "h" })       Lage ohne Rechenweg: { kind =, point = | line =, path = Weg im Schema }
--     Punkt und Gerade    on | off;  Punkt und Ebene ebenso (Punkt als Name oder (1,2,3))
--     zwei Geraden        identical | parallel | intersecting | skew
--     Gerade und Ebene    contained | parallel | intersecting
--     zwei Ebenen         identical | parallel | intersecting
--     drei Ebenen         identical | parallel (keine gemeinsamen Punkte, alle Normalenvektoren paarweise linear abhaengig) | two (genau zwei
--                         Normalenvektoren linear abhaengig, kein gemeinsamer Punkt) | prism | point | line
--   R.steps({ "g", "h" }, o)       dasselbe mit Rechenweg; o.name = Name des Schnittgebildes (S oder s, wird festgelegt)
--                                  .text = Aussage zur Lage
--   R.schemekeys                   Schluessel der Texte im Entscheidungsbaum; o.texts = { skew = ".." } ersetzt sie
--   R.scheme(art, o)               Entscheidungsbaum: art = point line | point plane | lines | plane lines | line plane | planes | three planes
-- o wie in hhgym-cartesian-calc-planes.  Parameter in Geraden und Ebenen gehen nicht: die Lage haengt dann von ihnen ab
local R = {}
local O = require("hhgym-cartesian-calc-objects")
local P = require("hhgym-cartesian-calc-planes")
local E = require("hhgym-cas-expression")
local L = require("hhgym-cas-linalg")
local St = require("hhgym-cas-steps")
local S = require("hhgym-cas-text")
local fail, word, trim = O.fail, St.word, S.trim

local function terms(v) local r = {} for i, x in ipairs(v) do r[i] = E.new(x) end return r end
local function checked(f, free)
  if free then return f end
  local function test(v)
    for _, x in ipairs(v) do
      local y = E.symbols(E.new(x))
      if #y > 0 then fail("die Lage von " .. f.name .. " hängt vom Parameter " .. y[1] .. " ab: zuerst einen Wert festlegen oder die Bibliothek families laden") end
    end
  end
  test(f.p)
  for _, u in ipairs(f.D) do test(u) end
  if f.n then test(f.n) test { f.d } end
  return f
end
local function objects(N, free)
  local G, F, A = {}, {}, {}
  for _, n in ipairs(N) do
    if P.flats[n] then
      local f = checked(P.flats[n], free)
      if f.kind == "line" then G[#G + 1] = f else F[#F + 1] = f end
    else
      local v = O.vector(n)
      for _, x in ipairs(free and {} or v) do if #E.symbols(x) > 0 then fail("die Lage von " .. n .. " hängt vom Parameter " .. E.symbols(x)[1] .. " ab: zuerst einen Wert festlegen oder die Bibliothek families laden") end end
      A[#A + 1] = { name = n, v = v }
    end
  end
  if #A == 1 and #G + #F == 1 then
    local f = G[1] or F[1]
    if #A[1].v ~= f.dim then fail("die Objekte haben verschieden viele Koordinaten") end
    return G[1] and "point line" or "point plane", G, F, A
  end
  if #A > 0 then fail("ein Punkt braucht genau eine Gerade oder Ebene dazu") end
  local art = ({ ["2,0"] = "lines", ["1,1"] = "line plane", ["0,2"] = "planes", ["0,3"] = "three planes" })[#G .. "," .. #F]
  if not art then fail("die Lage gibt es für einen Punkt und eine Gerade oder Ebene, zwei Geraden, eine Gerade und eine Ebene, zwei oder drei Ebenen") end
  if #G == 2 and G[1].dim ~= G[2].dim or #G == 1 and G[1].dim ~= 3 then fail("die Objekte haben verschieden viele Koordinaten") end
  if art == "lines" and G[1].dim == 2 then art = "plane lines" end
  return art, G, F
end
R.objects = objects
-- Faktor k mit u = k v, sonst nil
local function factor(u, v)
  if not P.parallel(u, v) then return end
  for i, x in ipairs(v) do if not E.new(x):iszero() then return E.new(u[i]) / E.new(x) end end
end
local function online(p, g)
  local w = terms(L.sub(p, g.p))
  for _, x in ipairs(w) do if not x:iszero() then return P.parallel(w, g.D[1]) end end
  return true
end
local function multiple(e, f) local k = factor(e.n, f.n) return k, k and e.d == k * f.d end
local function rows(F)
  local A = {}
  for i, f in ipairs(F) do
    A[i] = {}
    for j, c in ipairs(f.n) do A[i][j] = c:rational() or c end
    A[i][4] = f.d:rational() or f.d
  end
  return A
end
-- gemeinsame Punkte von Ebenen als Gerade
local function meet(F)
  local f = P.fromsystem(rows(F))
  if f then f.kind = #f.D == 0 and "point" or #f.D == 1 and "line" or "plane" end
  return f
end
local function letters(g, h)
  local a, b = g.letters[1], h.letters[1]
  if a == b then for _, x in ipairs { "s", "t", "r" } do if x ~= a then b = x break end end end
  return a, b
end
function R.classify(N, free)               -- free: Parameter erlaubt, dann gilt das Ergebnis im Allgemeinen
  if R.ball and R.ball.has(N) then return R.ball.classify(N) end                      -- Bibliothek spheres
  local art, G, F, A = objects(N, free)
  local r = { art = art }
  if A then
    local yes = P.test(A[1].name, (G[1] or F[1]).name).value
    r.kind, r.path = yes and "on" or "off", { yes and 1 or 2 }
  elseif art == "lines" or art == "plane lines" then
    local g, h = G[1], G[2]
    if P.parallel(g.D[1], h.D[1]) then
      local yes = online(g.p, h)
      r.kind, r.path = yes and "identical" or "parallel", { 1, yes and 1 or 2 }
    else
      local X = L.system(O.system(terms(L.sub(h.p, g.p)), { g.D[1], terms(L.scale(-1, h.D[1])) }))
      if X.kind == "none" then r.kind, r.path = "skew", { 2, 2 }
      else
        r.kind, r.path = "intersecting", art == "lines" and { 2, 1 } or { 2 }
        r.x = terms(X.x)
        r.point = terms(L.add(g.p, L.scale(r.x[1], g.D[1])))
      end
    end
  elseif art == "line plane" then
    local g, f = G[1], F[1]
    local a, b = P.dot(f.n, g.D[1]), f.d - P.dot(f.n, g.p)
    r.a, r.b = a, b
    if a:iszero() then r.kind, r.path = b:iszero() and "contained" or "parallel", { 1, b:iszero() and 1 or 2 }
    else r.kind, r.path, r.x = "intersecting", { 2 }, b / a r.point = terms(L.add(g.p, L.scale(r.x, g.D[1]))) end
  elseif art == "planes" then
    local k, same = multiple(F[1], F[2])
    if k then r.kind, r.path = same and "identical" or "parallel", { 1, same and 1 or 2 }
    else r.kind, r.path, r.line = "intersecting", { 2 }, meet(F) end
  else
    local m = meet(F)
    local n = 0
    for _, q in ipairs { { 1, 2 }, { 1, 3 }, { 2, 3 } } do if multiple(F[q[1]], F[q[2]]) then n = n + 1 end end
    if m then
      if m.kind == "point" then r.kind, r.path, r.point = "point", { 1 }, m.p
      elseif m.kind == "line" then r.kind, r.path, r.line = "line", { 2 }, m
      else r.kind, r.path = "identical", { 2 } end
    else r.kind = n == 3 and "parallel" or n == 1 and "two" or "prism" r.path = { 3, n == 3 and 1 or n == 1 and 2 or 3 } end
  end
  return r, G, F, A
end

------------------------------------------------------------------------
-- Rechenwege
------------------------------------------------------------------------
local function m(s) return "$" .. s .. "$" end
local function name(f) return P.nametex(f.name) end
local function truth(yes, o) return yes and word(o, "\\text{wahr}", "\\text{true}") or word(o, "\\text{falsch}", "\\text{false}") end
local function store(r, o)
  if r.point then
    local n = o.name or "S"
    O.set(n, r.point, "point")
    return O.pointtex(n, r.point, o)
  elseif r.line then
    local n = o.name or "s"
    local f = r.line
    f.kind = "line"
    P.finish(f)
    P.store(n, f)
    return P.head(f) .. P.forms.parameter(f, o)
  end
end
local function both(a, b, o) return m(a) .. word(o, " und ", " and ") .. m(b) end
-- Vielfache? Zeile und Bemerkung
local function compare(w, u, v, nu, nv, o)
  local k = factor(u, v)
  if k then
    w.open()
    w.put(O.columntex(u, o) .. "=" .. O.linear({ { k, O.columntex(v, o) } }, o))
  else
    w.open()
    w.put(O.columntex(u, o) .. "\\neq k\\cdot " .. O.columntex(v, o))
    w.remark("\\text{" .. word(o, "für jede Zahl", "for every number") .. " } k")
  end
  return k
end
local function lines(w, r, G, o)
  local g, h = G[1], G[2]
  local a, b = name(g), name(h)
  w.comment(word(o, "Sind die Richtungsvektoren linear abhängig?", "Are the direction vectors linearly dependent?"))
  local k = compare(w, g.D[1], h.D[1], nil, nil, o)
  if k then
    w.comment(word(o, "Ja. Liegt der Stützpunkt von $" .. a .. "$ auf $" .. b .. "$?", "Yes. Does the given point of $" .. a .. "$ lie on $" .. b .. "$?"))
    w.open()
    w.put(P.sum(h.p, h.D, h.letters, o) .. "=" .. O.columntex(g.p, o))
    for i = 1, g.dim do
      local u, x = h.D[1][i], g.p[i] - h.p[i]
      w.put(O.numtex(h.p[i] + u * E.var(h.letters[1]), o) .. "=" .. O.numtex(g.p[i], o), nil, P.roman(i))
      if u:iszero() then w.remark(truth(x:iszero(), o))
      elseif not (u == E.new(1) and h.p[i]:iszero()) then w.remark(h.letters[1] .. "=" .. O.numtex(x / u, o)) end
    end
    if r.kind == "identical" then return both(a, b, o), word(o, "sind identisch", "are identical"), word(o, "Alle Gleichungen passen zusammen.", "All equations agree.") end
    return both(a, b, o), word(o, "sind echt parallel", "are parallel and distinct"), word(o, "Die Gleichungen widersprechen sich.", "The equations contradict each other.")
  end
  w.comment(word(o, "Nein. Gleichsetzen:", "No. Equate the two forms:"))
  local x, y = letters(g, h)
  w.open()
  w.put(P.sum(g.p, g.D, { x }, o) .. "=" .. P.sum(h.p, h.D, { y }, o))
  local A = O.system(terms(L.sub(h.p, g.p)), { g.D[1], terms(L.scale(-1, h.D[1])) })
  for i, q in ipairs(A) do
    w.put(O.linear({ { q[1], x }, { q[2], y } }, o) .. "=" .. O.numtex(q[3], o), nil, P.roman(i))
  end
  -- zwei unabhaengige Gleichungen loesen, die dritte pruefen
  local I, X
  for _, q in ipairs { { 1, 2 }, { 1, 3 }, { 2, 3 } } do
    if not X and A[q[2]] then
      local z = L.system({ A[q[1]], A[q[2]] })
      if z.kind == "unique" then I, X = q, terms(z.x) end
    end
  end
  local roman = { "I", "II", "III" }
  local function sol() return x .. "=" .. O.numtex(X[1], o) .. ",\\;" .. y .. "=" .. O.numtex(X[2], o) end
  w.comment(word(o, "Aus ", "From ") .. roman[I[1]] .. word(o, " und ", " and ") .. roman[I[2]] .. word(o, " folgt:", " follows:"))
  w.open()
  w.put(sol())
  if A[3] then
    local j = 6 - I[1] - I[2]
    local q = A[j]
    local v = E.new(q[1]) * X[1] + E.new(q[2]) * X[2]
    w.comment(word(o, "Probe in ", "Check in ") .. roman[j] .. ":")
    w.open()
    w.put(O.numtex(v, o) .. "=" .. O.numtex(q[3], o))
    w.remark(truth(v == E.new(q[3]), o))
  end
  if r.kind == "skew" then return both(a, b, o), word(o, "sind windschief", "are skew"), word(o, "Das System hat keine Lösung.", "The system has no solution.") end
  w.comment(m(x .. "=" .. O.numtex(X[1], o)) .. word(o, " in $" .. a .. "$ einsetzen:", " inserted into $" .. a .. "$:"))
  w.open()
  w.put("\\vec{x}=" .. (P.sum(g.p, g.D, { O.guard(O.numtex(X[1], o)) }, o)) .. "=" .. O.columntex(r.point, o))
  return both(a, b, o), word(o, "schneiden sich in ", "intersect in ") .. m(store(r, o))
end
local function lineplane(w, r, G, F, o)
  local s = P.system({ G[1].name, F[1].name }, o)
  w.append(s.rows)
  local a, e = name(G[1]), name(F[1])
  local x = G[1].letters[1]
  if r.kind == "contained" then
    w.remark(truth(true, o))
    return m(a), word(o, "liegt in ", "lies in ") .. m(e), word(o, "Die Gleichung gilt für jedes $" .. x .. "$.", "The equation holds for every $" .. x .. "$.")
  elseif r.kind == "parallel" then
    w.remark(truth(false, o))
    return both(a, e, o), word(o, "sind parallel, ohne gemeinsamen Punkt", "are parallel without a common point"), word(o, "Die Gleichung gilt für kein $" .. x .. "$.", "The equation holds for no $" .. x .. "$.")
  end
  w.put(x .. "=" .. O.numtex(r.x, o))
  w.comment(word(o, "In $" .. a .. "$ einsetzen:", "Insert into $" .. a .. "$:"))
  w.open()
  w.put("\\vec{x}=" .. P.sum(G[1].p, G[1].D, { O.guard(O.numtex(r.x, o)) }, o) .. "=" .. O.columntex(r.point, o))
  return both(a, e, o), word(o, "schneiden sich in ", "intersect in ") .. m(store(r, o))
end
-- allgemeine Loesung x_i = p_i + r u_i
local function general(w, f, o)
  local T = {}
  for i = 1, 3 do
    local t = f.p[i]
    if f.D[1] then t = t + f.D[1][i] * E.var("t") end
    T[i] = P.var(i, o) .. "=" .. O.numtex(t, o)
  end
  w.comment(word(o, "Lösung des Systems:", "Solution of the system:"))
  w.open()
  w.put(table.concat(T, ",\\;"))
end
local function planes(w, r, F, o)
  local e, f = F[1], F[2]
  local a, b = name(e), name(f)
  for i, x in ipairs(F) do w.open() w.put(P.head(x) .. P.forms.coordinate(x, o)) end
  w.comment(word(o, "Sind die Normalenvektoren linear abhängig?", "Are the normal vectors linearly dependent?"))
  local k = compare(w, e.n, f.n, nil, nil, o)
  if k then
    w.comment(word(o, "Ja. Passt derselbe Faktor auch auf der rechten Seite?", "Yes. Does the same factor fit on the right-hand side?"))
    w.open()
    w.put(O.numtex(e.d, o) .. "=" .. O.numtex(k, o) .. "\\cdot " .. O.guard(O.numtex(f.d, o)))
    w.remark(truth(r.kind == "identical", o))
    if r.kind == "identical" then return both(a, b, o), word(o, "sind identisch", "are identical") end
    return both(a, b, o), word(o, "sind echt parallel", "are parallel and distinct")
  end
  w.comment(word(o, "Nein. Die Ebenen schneiden sich, die Gleichungen bilden ein System.", "No. The planes intersect, the equations form a system."))
  general(w, r.line, o)
  return both(a, b, o), word(o, "schneiden sich in ", "intersect in ") .. m(store(r, o))
end
local function three(w, r, F, o)
  local N = {}
  for i, f in ipairs(F) do N[i] = m(name(f)) end
  local all = N[1] .. ", " .. N[2] .. word(o, " und ", " and ") .. N[3]
  for i, f in ipairs(F) do w.put(P.forms.coordinate(f, o), nil, P.roman(i)) end
  local A = rows(F)
  if r.kind ~= "point" and r.kind ~= "line" then
    if r.kind == "identical" then return all, word(o, "sind identisch", "are identical"), word(o, "Alle Gleichungen sind Vielfache voneinander.", "All equations are multiples of each other.") end
    w.comment(word(o, "Das System hat keine Lösung, die Ebenen haben keinen gemeinsamen Punkt.", "The system has no solution, the planes have no common point."))
    w.comment(word(o, "Vergleich der Normalenvektoren:", "Compare the normal vectors:"))
    for _, q in ipairs { { 1, 2 }, { 1, 3 }, { 2, 3 } } do compare(w, F[q[1]].n, F[q[2]].n, nil, nil, o) end
    if r.kind == "parallel" then
      for _, q in ipairs { { 1, 2 }, { 1, 3 }, { 2, 3 } } do
        local _, same = multiple(F[q[1]], F[q[2]])
        if same then
          return all, word(o, "sind parallel, dabei sind " .. N[q[1]] .. " und " .. N[q[2]] .. " identisch", "are parallel, and " .. N[q[1]] .. " and " .. N[q[2]] .. " are identical")
        end
      end
      return all, word(o, "sind echt parallel", "are parallel and distinct")
    end
    if r.kind == "two" then
      for _, q in ipairs { { 1, 2, 3 }, { 1, 3, 2 }, { 2, 3, 1 } } do
        if multiple(F[q[1]], F[q[2]]) then
          return N[q[1]] .. word(o, " und ", " and ") .. N[q[2]], word(o, "sind parallel, " .. N[q[3]] .. " schneidet beide in parallelen Geraden", "are parallel, " .. N[q[3]] .. " meets both in parallel lines")
        end
      end
    end
    return all, word(o, "schneiden sich paarweise in drei parallelen Geraden", "meet in pairs in three parallel lines")
  end
  general(w, r.point and { p = r.point, D = {} } or r.line, o)
  return all, word(o, r.point and "schneiden sich in genau einem Punkt " or "schneiden sich in einer gemeinsamen Geraden ",
    r.point and "intersect in exactly one point " or "intersect in a common line ") .. m(store(r, o))
end
function R.steps(N, o)
  o = o or {}
  if R.ball and R.ball.has(N) then return R.ball.position(N, o) end
  if R.family and R.family.parameter(N) then return R.family.position(N, o) end      -- Bibliothek families
  local r, G, F, A = R.classify(N)
  if A then
    local q = P.test(A[1].name, (G[1] or F[1]).name, o)
    local a = m(O.kind(A[1].name) and O.nametex(A[1].name) or O.pointtex(nil, A[1].v, o))
    local t = (r.kind == "on" and word(o, "liegt", "lies") or word(o, "liegt nicht", "does not lie")) .. (G[1] and word(o, " auf ", " on ") or word(o, " in ", " in "))
    local b = m(name(G[1] or F[1]))
    return { rows = q.rows, kind = r.kind, text = a .. " " .. t .. b .. ".", gap = a .. " \\cartgap{" .. trim(t) .. "} " .. b .. ".", why = q.why }
  end
  local w = St.lines()
  local who, what, why
  if r.art == "lines" or r.art == "plane lines" then who, what, why = lines(w, r, G, o)
  elseif r.art == "line plane" then who, what, why = lineplane(w, r, G, F, o)
  elseif r.art == "planes" then who, what, why = planes(w, r, F, o)
  else who, what, why = three(w, r, F, o) end
  local z = w.rows()
  z.pending = nil
  local function text(s) return who .. " " .. s .. "." end
  return { rows = z, kind = r.kind, point = r.point, line = r.line, text = text(what), gap = text("\\cartgap{" .. what .. "}"), why = why }
end

------------------------------------------------------------------------
-- Entscheidungsbaum: { Frage, { Kante, Teilbaum oder Text }, .. }
------------------------------------------------------------------------
local texts = {                            -- Schluessel = { deutsch, englisch }
  yes = { "ja", "yes" }, no = { "nein", "no" }, one = { "eine", "one" }, infinite = { "unendlich", "infinite" }, none = { "keine", "none" }, all = { "alle", "all" }, pair = { "zwei", "two" },
  coordinates = { "Erfüllen die Koordinaten die Gleichung?", "Do the coordinates satisfy the equation?" },
  direction = { "Sind die Richtungs\\-vektoren linear abhängig?", "Are the direction vectors linearly dependent?" },
  common = { "Liegt ein Punkt der einen auf der anderen?", "Does a point of one lie on the other?" },
  system = { "Hat das Gleichungs\\-system eine Lösung?", "Does the system have a solution?" },
  product = { "Gilt $\\vec{u}\\cdot\\vec{n}=0$?", "Is $\\vec{u}\\cdot\\vec{n}=0$?" },
  inside = { "Liegt ein Punkt der Geraden in der Ebene?", "Does a point of the line lie in the plane?" },
  normal = { "Sind die Normalen\\-vektoren linear abhängig?", "Are the normal vectors linearly dependent?" },
  equations = { "Sind auch die Gleichungen Vielfache voneinander?", "Are the equations multiples of each other as well?" },
  solutions = { "Wie viele Lösungen hat das Gleichungs\\-system?", "How many solutions does the system have?" },
  pairs = { "Wie viele Normalen\\-vektoren sind paarweise linear abhängig?", "How many normal vectors are pairwise linearly dependent?" },
  ["on line"] = { "Punkt liegt auf der Geraden", "point lies on the line" }, ["off line"] = { "Punkt liegt nicht auf der Geraden", "point does not lie on the line" },
  ["on plane"] = { "Punkt liegt in der Ebene", "point lies in the plane" }, ["off plane"] = { "Punkt liegt nicht in der Ebene", "point does not lie in the plane" },
  identical = { "identisch", "identical" }, parallel = { "echt parallel", "parallel" }, intersecting = { "Schnittpunkt", "one common point" }, skew = { "windschief", "skew" },
  contained = { "Gerade liegt in der Ebene", "line lies in the plane" }, line = { "Schnittgerade", "line of intersection" },
  point = { "ein gemeinsamer Punkt", "one common point" }, ["common line"] = { "gemeinsame Gerade oder identisch", "common line or identical" },
  two = { "zwei parallel, die dritte schneidet beide", "two parallel, the third meets both" }, prism = { "drei parallele Schnitt\\-geraden", "three parallel lines of intersection" },
}
R.schemekeys = texts
R.trees = {}                               -- weitere Baeume: R.trees[art](w), w(Schluessel) liefert den Text
-- Kurze Rechnungen zum Weg im Schema: { [Tiefe der Frage] = { Text, Hoehe in cm }, result = { .. } }
function R.brief(r, G, F, A, o)
  if r.brief then return r.brief(o) end
  local function col(v) return O.columntex(v, o) end
  local function num(x) return O.numtex(x, o) end
  local function times(k, s) return O.linear({ { k, s } }, o) end
  local function truth(yes) return "\\;(" .. (yes and word(o, "wahr", "true") or word(o, "falsch", "false")) .. ")" end
  local function t(s, h) return { s, h or 0.45 } end
  local function mm(s) return "$" .. s .. "$" end
  local function compare(u, v)
    local k = factor(u, v)
    return t(mm(col(u) .. (k and "=" .. times(k, col(v)) or "\\neq k\\cdot" .. col(v))), 1.05), k
  end
  local B = {}
  if r.point then B.result = t(mm((r.art == "three planes" and "S" or "S") .. O.pointtex(nil, r.point, o)))
  elseif r.line then B.result = t(mm("\\vec{x}=" .. P.sum(r.line.p, r.line.D, { "t" }, o)), 1.05) end
  if A then
    local f, v = G[1] or F[1], A[1].v
    if G[1] then
      local w, u, s = terms(L.sub(v, f.p)), f.D[1], nil
      local T = {}
      for i, c in ipairs(u) do
        if c:iszero() then if not w[i]:iszero() then s = false end else T[#T + 1] = w[i] / c end
      end
      for _, x in ipairs(T) do if s ~= false then s = s == nil and x or s == x and s end end
      B[0] = t(mm(col(v) .. "=" .. P.sum(f.p, f.D, f.letters, o)) .. "\\\\" .. (s and mm(f.letters[1] .. "=" .. num(s)) or word(o, "für kein ", "for no ") .. mm(f.letters[1])), 1.5)
    else
      local x = P.dot(f.n, v)
      B[0] = t(mm(num(x) .. (x == f.d and "=" or "\\neq ") .. num(f.d)))
    end
  elseif r.art == "lines" or r.art == "plane lines" then
    local g, h = G[1], G[2]
    local k
    B[0], k = compare(g.D[1], h.D[1])
    if k then
      B[1] = t(mm(col(g.p) .. (r.kind == "identical" and "=" or "\\neq ") .. P.sum(h.p, h.D, h.letters, o)), 1.05)
    elseif r.art == "lines" then
      local x, y = letters(g, h)
      if r.x then B[1] = t(mm(x .. "=" .. num(r.x[1]) .. ",\\;" .. y .. "=" .. num(r.x[2])))
      else
        local M = O.system(terms(L.sub(h.p, g.p)), { g.D[1], terms(L.scale(-1, h.D[1])) })
        for _, q in ipairs { { 1, 2 }, { 1, 3 }, { 2, 3 } } do
          local z = L.system({ M[q[1]], M[q[2]] })
          if not B[1] and z.kind == "unique" then
            local X, j = terms(z.x), 6 - q[1] - q[2]
            local R_ = { "I", "II", "III" }
            B[1] = t(R_[q[1]] .. ", " .. R_[q[2]] .. ": " .. mm(x .. "=" .. num(X[1]) .. ",\\;" .. y .. "=" .. num(X[2])) .. "\\\\" .. R_[j] .. ": "
              .. mm(num(E.new(M[j][1]) * X[1] + E.new(M[j][2]) * X[2]) .. "\\neq " .. num(M[j][3])), 0.9)
          end
        end
      end
    end
  elseif r.art == "line plane" then
    B[0] = t(mm(col(G[1].D[1]) .. "\\cdot" .. col(F[1].n) .. "=" .. num(r.a)), 1.05)
    if r.a:iszero() then local x = P.dot(F[1].n, G[1].p) B[1] = t(mm(num(x) .. (r.b:iszero() and "=" or "\\neq ") .. num(F[1].d))) end
  elseif r.art == "planes" then
    local k
    B[0], k = compare(F[1].n, F[2].n)
    if k then B[1] = t(mm(num(F[1].d) .. (r.kind == "identical" and "=" or "\\neq ") .. num(k) .. "\\cdot " .. O.guard(num(F[2].d)))) end
  else
    B[0] = t(mm("(\\vec{n}_1\\times\\vec{n}_2)\\cdot\\vec{n}_3=" .. num(L.triple(F[1].n, F[2].n, F[3].n))))
    if r.path[1] == 3 then
      local T = {}
      for _, q in ipairs { { 1, 2 }, { 1, 3 }, { 2, 3 } } do
        local k = factor(F[q[1]].n, F[q[2]].n)
        if k then T[#T + 1] = mm("\\vec{n}_" .. q[1] .. "=" .. times(k, "\\vec{n}_" .. q[2])) end
      end
      B[1] = #T > 0 and t(table.concat(T, "\\\\"), 0.45 * #T) or nil
    end
  end
  return B
end
function R.scheme(art, o)
  for k in pairs(o.texts or {}) do if not texts[k] then fail("texts: den Schlüssel '" .. k .. "' gibt es nicht") end end
  local function w(k) return o.texts and o.texts[k] or word(o, texts[k][1], texts[k][2]) end
  local yes, no = w "yes", w "no"
  local onq = { w "common", { yes, w "identical" }, { no, w "parallel" } }
  if R.trees[art] then return R.trees[art](w) end
  local T = {
    ["point line"] = { w "coordinates", { yes, w "on line" }, { no, w "off line" } },
    ["point plane"] = { w "coordinates", { yes, w "on plane" }, { no, w "off plane" } },
    lines = { w "direction", { yes, onq }, { no, { w "system", { yes, w "intersecting" }, { no, w "skew" } } } },
    ["plane lines"] = { w "direction", { yes, onq }, { no, w "intersecting" } },
    ["line plane"] = { w "product", { yes, { w "inside", { yes, w "contained" }, { no, w "parallel" } } }, { no, w "intersecting" } },
    planes = { w "normal", { yes, { w "equations", { yes, w "identical" }, { no, w "parallel" } } }, { no, w "line" } },
    ["three planes"] = { w "solutions", { w "one", w "point" }, { w "infinite", w "common line" },
      { w "none", { w "pairs", { w "all", w "parallel" }, { w "pair", w "two" }, { w "none", w "prism" } } } },
  }
  return T[art] or fail("erwartet wird point line, point plane, lines, plane lines, line plane, planes, three planes oder eine Liste von Namen")
end
return R
