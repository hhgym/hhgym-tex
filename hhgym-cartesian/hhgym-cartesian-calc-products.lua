-- hhgym-cartesian-calc-products.lua -- Skalar-, Vektor- und Spatprodukt, Flaechen, Volumen, Hessesche Normalenform
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local Q = require('hhgym-cartesian-calc-products')
-- Eingabe: Liste aus Vektoren ("a", "AB", "(1,2,3)") oder Punkten
--   Q.dot(N, o)       a.b mit Rechenweg; .orthogonal
--   Q.project(N, o)   Projektion von N[1] auf N[2]; o.name legt sie fest
--   Q.cross(N, o)     a x b; o.name legt fest, o.check: Probe mit Skalarprodukten
--   Q.triple(N, o)    (a x b).c; .dependent
--   Q.shape(N, figure) Figur ohne Rechenweg: { p = Ecke, V = Vektoren, figure =, factor =, points = }
--                     zwei Vektoren oder drei Punkte: parallelogram, triangle; vier Punkte: quadrilateral;
--                     drei Vektoren oder vier Punkte: parallelepiped, prism, pyramid, tetrahedron
--   Q.area(N, o), Q.volume(N, o)   mit o.figure
--   Q.hesse(name, o)  Hessesche Normalenform einer Ebene (oder Geraden in der Ebene)
-- Rechenwege wie in hhgym-cartesian-calc-objects; Fehler: error({ Text })
local Q = {}
local O = require("hhgym-cartesian-calc-objects")
local P = require("hhgym-cartesian-calc-planes")
local E = require("hhgym-cas-expression")
local L = require("hhgym-cas-linalg")
local St = require("hhgym-cas-steps")
local S = require("hhgym-cas-text")
local fail, word, trim, dot = O.fail, St.word, S.trim, P.dot

local function terms(v) local r = {} for i, x in ipairs(v) do r[i] = E.new(x) end return r end
local function sub(a, b) return terms(L.sub(a, b)) end
local function cross(a, b) return terms(L.cross(a, b)) end
local function root(x) return E.apply("sqrt", E.new(x)) end
local function norm(v) return root(dot(v, v)) end
local function zero(v) for _, x in ipairs(v) do if not E.new(x):iszero() then return false end end return true end
local function n2(x, o) return O.numtex(x, o) end
local function g2(x, o) return O.guard(O.numtex(x, o)) end
-- Vektor mit Name im Rechenweg
local function vector(s, o)
  local T = O.terms(s, o)
  local v = O.vector(s, o)
  local one = #T == 1 and T[1].f == E.new(1)
  local tex = one and T[1].tex or O.columntex(v, o)
  if not one and T[1].tex then tex = "\\left(" .. O.sumtex(T, o) .. "\\right)" end
  return { v = v, tex = tex, named = tex ~= O.columntex(v, o) }
end
local function vectors(N, k, what, o)
  if #N ~= k then fail(what .. ": " .. ({ "", "zwei", "drei" })[k] .. " Vektoren erwartet") end
  local R = {}
  for i, s in ipairs(N) do
    R[i] = vector(s, o)
    if #R[i].v ~= #R[1].v then fail("die Vektoren haben verschieden viele Koordinaten") end
  end
  return R
end
local function chain(w, left, T)
  local last
  for _, s in ipairs(T) do
    if s ~= last then w.open() w.put((last and "" or left) .. "=" .. s) end
    last = s
  end
end
local function done(w) local r = w.rows() r.pending = nil return r end
local function products(a, b, o)           -- a1.b1 + a2.b2 + ..
  local T = {}
  for i = 1, #a do T[i] = g2(a[i], o) .. "\\cdot " .. g2(b[i], o) end
  return table.concat(T, "+")
end

------------------------------------------------------------------------
-- Produkte
------------------------------------------------------------------------
function Q.dot(N, o)
  o = o or {}
  local a, b = table.unpack(vectors(N, 2, "Skalarprodukt", o))
  local w = St.lines()
  local s = dot(a.v, b.v)
  local cols = O.columntex(a.v, o) .. "\\cdot " .. O.columntex(b.v, o)
  local left = a.tex .. "\\cdot " .. b.tex
  local T = { cols, products(a.v, b.v, o), n2(s, o) }
  if left == cols then table.remove(T, 1) end
  chain(w, left, T)
  local r = { rows = done(w), value = s, tex = left .. "=" .. n2(s, o), orthogonal = s:iszero() }
  if r.orthogonal and not zero(a.v) and not zero(b.v) then r.note = word(o, "Die Vektoren sind orthogonal.", "The vectors are orthogonal.") end
  return r
end
function Q.project(N, o)
  o = o or {}
  local a, b = table.unpack(vectors(N, 2, "Projektion", o))
  if zero(b.v) then fail("auf den Nullvektor kann man nicht projizieren") end
  local w = St.lines()
  local s, t = dot(a.v, b.v), dot(b.v, b.v)
  local k = s / t
  local v = terms(L.scale(k, b.v))
  w.comment(word(o, "Anteil von $", "Part of $") .. a.tex .. word(o, "$ in Richtung von $", "$ in the direction of $") .. b.tex .. "$:")
  local left = o.name and O.nametex(o.name) or a.named and b.named and a.tex .. "_{" .. b.tex .. "}" or "\\vec{p}"
  chain(w, left, { "\\frac{" .. a.tex .. "\\cdot " .. b.tex .. "}{" .. b.tex .. "\\cdot " .. b.tex .. "}\\cdot " .. b.tex,
    "\\frac{" .. n2(s, o) .. "}{" .. n2(t, o) .. "}\\cdot " .. O.columntex(b.v, o), O.columntex(v, o) })
  if o.name then O.set(o.name, v, O.kind(o.name) or "vector") end
  return { rows = done(w), value = v, factor = k, tex = left .. "=" .. O.columntex(v, o) }
end
local function crossrows(w, a, b, o, left)
  if #a.v ~= 3 then fail("das Vektorprodukt gibt es nur im Raum") end
  local c = cross(a.v, b.v)
  local C = {}
  for i = 1, 3 do
    local j, k = i % 3 + 1, (i + 1) % 3 + 1
    C[i] = g2(a.v[j], o) .. "\\cdot " .. g2(b.v[k], o) .. "-" .. g2(a.v[k], o) .. "\\cdot " .. g2(b.v[j], o)
  end
  local cols = O.columntex(a.v, o) .. "\\times " .. O.columntex(b.v, o)
  local head = a.tex .. "\\times " .. b.tex
  local T = { cols, O.plaincolumn(C), O.columntex(c, o) }
  if left then head = left .. "=" .. head end
  if a.tex .. "\\times " .. b.tex == cols then table.remove(T, 1) end
  chain(w, head, T)
  return c, a.tex .. "\\times " .. b.tex
end
function Q.cross(N, o)
  o = o or {}
  local a, b = table.unpack(vectors(N, 2, "Vektorprodukt", o))
  local w = St.lines()
  local name = o.name and trim(o.name)
  local c, left = crossrows(w, a, b, o, name and O.nametex(name))
  local r = { value = c, tex = (name and O.nametex(name) or left) .. "=" .. O.columntex(c, o) }
  if o.check then
    r.whole = nil
    w.comment(word(o, "Probe mit dem Skalarprodukt:", "Check with the scalar product:"))
    for _, x in ipairs { a, b } do
      w.open()
      w.put(O.columntex(c, o) .. "\\cdot " .. O.columntex(x.v, o) .. "=" .. products(c, x.v, o) .. "=0")
    end
  end
  r.rows = done(w)
  if name then O.set(name, c, "vector") end
  if zero(c) then r.note = word(o, "Die Vektoren sind parallel.", "The vectors are parallel.") end
  return r
end
local function triplerows(w, V, o)
  local c = crossrows(w, V[1], V[2], o)
  local s = dot(c, V[3].v)
  local left = "\\left(" .. V[1].tex .. "\\times " .. V[2].tex .. "\\right)\\cdot " .. V[3].tex
  chain(w, left, { O.columntex(c, o) .. "\\cdot " .. O.columntex(V[3].v, o), products(c, V[3].v, o), n2(s, o) })
  return s, left
end
function Q.triple(N, o)
  o = o or {}
  local V = vectors(N, 3, "Spatprodukt", o)
  local w = St.lines()
  local s, left = triplerows(w, V, o)
  local r = { rows = done(w), value = s, tex = left .. "=" .. n2(s, o), dependent = s:iszero() }
  if r.dependent then r.note = word(o, "Die drei Vektoren liegen in einer Ebene, sie sind linear abhängig.", "The three vectors lie in a plane, they are linearly dependent.") end
  return r
end

------------------------------------------------------------------------
-- Figuren
------------------------------------------------------------------------
local flat = { parallelogram = E.new(1), triangle = E.new(1) / E.new(2), quadrilateral = E.new(1) / E.new(2) }
local solid = { parallelepiped = E.new(1), prism = E.new(1) / E.new(2), pyramid = E.new(1) / E.new(3), tetrahedron = E.new(1) / E.new(6) }
function Q.shape(N, figure, o)
  o = o or {}
  local points = true
  for _, s in ipairs(N) do if O.kind(trim(s)) ~= "point" and trim(s) ~= "O" then points = false end end
  if figure == true then figure = nil end
  if figure and not flat[figure] and not solid[figure] then fail("figure: erwartet wird parallelogram, triangle, quadrilateral, parallelepiped, prism, pyramid oder tetrahedron") end
  local r = { points = points, V = {} }
  local n = #N
  if points then
    if n < 3 or n > 4 then fail("drei oder vier Punkte erwartet") end
    local pt = {}
    for i, s in ipairs(N) do pt[i] = trim(s) end
    r.names = pt
    local function get(i) return pt[i] == "O" and nil or O.vector(pt[i]) end
    local d
    for i = 1, n do local v = get(i) if v then d = d or #v if #v ~= d then fail("die Punkte haben verschieden viele Koordinaten") end end end
    local function at(i) local v = get(i) if v then return v end v = {} for j = 1, d do v[j] = E.new(0) end return v end
    local function between(i, j) return { v = sub(at(j), at(i)), tex = O.nametex(pt[i] .. pt[j]), named = true } end
    r.p = at(1)
    if n == 3 then r.figure = figure or "triangle" r.V = { between(1, 2), between(1, 3) }
    elseif figure == "quadrilateral" then
      r.figure = figure
      r.V = { between(1, 3), between(2, 4) }   -- die Diagonalen
      r.corners = { at(1), at(2), at(3), at(4) }
      if d == 3 and not dot(cross(r.V[1].v, r.V[2].v), sub(at(2), at(1))):iszero() then fail("die vier Punkte liegen nicht in einer Ebene") end
    else r.figure = figure or "tetrahedron" r.V = { between(1, 2), between(1, 3), between(1, 4) } end
  else
    if n < 2 or n > 3 then fail("zwei oder drei Vektoren erwartet") end
    r.V = vectors(N, n, "Figur", o)
    r.figure = figure or n == 2 and "parallelogram" or "parallelepiped"
    r.p = {} for i = 1, #r.V[1].v do r.p[i] = E.new(0) end
  end
  if solid[r.figure] and #r.V ~= 3 then fail(r.figure .. ": drei Vektoren oder vier Punkte erwartet") end
  if flat[r.figure] and #r.V ~= 2 then fail(r.figure .. ": zwei Vektoren oder drei Punkte erwartet") end
  if r.figure == "quadrilateral" and not r.corners then fail("quadrilateral: vier Punkte erwartet") end
  r.factor = flat[r.figure] or solid[r.figure]
  return r
end
local function connecting(w, r, o)         -- Verbindungsvektoren
  if not r.points then return end
  w.comment(r.figure == "quadrilateral" and word(o, "Diagonalen:", "Diagonals:") or word(o, "Verbindungsvektoren:", "Connecting vectors:"))
  local T = {}
  for i, v in ipairs(r.V) do T[i] = v.tex .. "=" .. O.columntex(v.v, o) end
  w.open()
  w.put(table.concat(T, ",\\quad "))
end
local function measure(w, letter, f, inside, value, o)
  local k = f == E.new(1) and "" or n2(f, o) .. "\\cdot "
  local T = {}
  for i, s in ipairs(inside) do T[i] = k .. s end
  T[#T + 1] = n2(value, o)
  chain(w, letter, T)
  local a = O.approximate(value, o)
  if a then w.open() w.put("\\approx " .. a) end
  return letter .. "=" .. n2(value, o) .. (a and "\\approx " .. a or "")
end
local titles = {
  parallelogram = { "Fläche des Parallelogramms:", "Area of the parallelogram:" }, triangle = { "Das Dreieck ist das halbe Parallelogramm:", "The triangle is half the parallelogram:" },
  quadrilateral = { "Fläche aus den Diagonalen:", "Area from the diagonals:" }, parallelepiped = { "Volumen des Spats:", "Volume of the parallelepiped:" },
  prism = { "Das dreiseitige Prisma ist der halbe Spat:", "The triangular prism is half the parallelepiped:" }, pyramid = { "Die Pyramide über dem Parallelogramm ist ein Drittel des Spats:", "The pyramid over the parallelogram is a third of the parallelepiped:" },
  tetrahedron = { "Die dreiseitige Pyramide ist ein Sechstel des Spats:", "The triangular pyramid is a sixth of the parallelepiped:" },
}
local function abs(x) return E.value(x) < 0 and -x or x end
function Q.area(N, o)
  o = o or {}
  local r = Q.shape(N, o.figure, o)
  if not flat[r.figure] then fail("den Flächeninhalt gibt es für parallelogram, triangle und quadrilateral") end
  local w = St.lines()
  connecting(w, r, o)
  local a, b = r.V[1], r.V[2]
  local letter, title = o.name or "A", word(o, titles[r.figure][1], titles[r.figure][2])
  local value, tex
  if #a.v == 2 then
    local s = a.v[1] * b.v[2] - a.v[2] * b.v[1]
    value = r.factor * abs(s)
    w.comment(title)
    tex = measure(w, letter, r.factor, { "\\left|" .. g2(a.v[1], o) .. "\\cdot " .. g2(b.v[2], o) .. "-" .. g2(a.v[2], o) .. "\\cdot " .. g2(b.v[1], o) .. "\\right|", "\\left|" .. n2(s, o) .. "\\right|" }, value, o)
  else
    w.comment(word(o, "Vektorprodukt:", "Cross product:"))
    local c, left = crossrows(w, a, b, o)
    value = r.factor * norm(c)
    w.comment(title)
    tex = measure(w, letter, r.factor, { "\\left|" .. left .. "\\right|", "\\sqrt{" .. n2(dot(c, c), o) .. "}" }, value, o)
  end
  return { rows = done(w), value = value, tex = tex, figure = r.figure }
end
function Q.volume(N, o)
  o = o or {}
  local r = Q.shape(N, o.figure, o)
  if not solid[r.figure] then fail("das Volumen gibt es für parallelepiped, prism, pyramid und tetrahedron") end
  local w = St.lines()
  connecting(w, r, o)
  w.comment(word(o, "Spatprodukt:", "Triple product:"))
  local s, left = triplerows(w, r.V, o)
  local value = r.factor * abs(s)
  w.comment(word(o, titles[r.figure][1], titles[r.figure][2]))
  local tex = measure(w, o.name or "V", r.factor, { "\\left|" .. left .. "\\right|", "\\left|" .. n2(s, o) .. "\\right|" }, value, o)
  local q = { rows = done(w), value = value, tex = tex, figure = r.figure }
  if s:iszero() then q.note = word(o, "Alle Punkte liegen in einer Ebene.", "All points lie in one plane.") end
  return q
end

------------------------------------------------------------------------
-- Hessesche Normalenform
------------------------------------------------------------------------
function Q.hesse(s, o)
  o = o or {}
  local f = P.get(trim(s))
  if not f.n then fail("die Hessesche Normalenform gibt es für Ebenen und für Geraden in der Ebene") end
  local n, d = f.n, f.d
  if E.value(d) < 0 then n, d = terms(L.scale(-1, n)), -d end
  local g = { kind = f.kind, name = f.name, dim = f.dim, p = f.p, D = f.D, letters = f.letters, n = n, d = d }
  local w = St.lines()
  local len = norm(n)
  w.comment(word(o, "Betrag des Normalenvektors:", "Length of the normal vector:"))
  chain(w, "\\left|\\vec{n}\\right|", { "\\left|" .. O.columntex(n, o) .. "\\right|", n2(len, o) })
  w.comment(word(o, "Normaleneinheitsvektor:", "Unit normal vector:"))
  w.open()
  w.put("\\vec{n}_{0}=\\frac{1}{" .. n2(len, o) .. "}\\cdot " .. O.columntex(n, o))
  w.comment(word(o, "Hessesche Normalenform:", "Hesse normal form:"))
  local l = P.left(n, o)
  local c = n2(-d, o)
  if not d:iszero() then l = l .. (c:sub(1, 1) == "-" and "" or "+") .. c end
  local t = P.head(g) .. "\\frac{" .. l .. "}{" .. n2(len, o) .. "}=0"
  w.open()
  w.put(t)
  local dist = d / len
  local a = O.approximate(dist, o)
  return { rows = done(w), value = len, distance = dist, tex = t, whole = P.head(g),
    note = word(o, "Abstand vom Ursprung: ", "Distance from the origin: ") .. "$" .. n2(dist, o) .. (a and "\\approx " .. a or "") .. "$" }
end
return Q
