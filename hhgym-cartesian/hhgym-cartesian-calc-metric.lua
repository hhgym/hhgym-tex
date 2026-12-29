-- hhgym-cartesian-calc-metric.lua -- Lotfusspunkte, Abstaende, Winkel, Spiegelungen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local M = require('hhgym-cartesian-calc-metric')
-- Eingabe: Liste aus Punkten ("A", "(1,2,3)"), Geraden und Ebenen; bei Winkeln auch Vektoren ("u", "AB")
--   M.nearest(N)            ohne Rechenweg: { a =, b = Punkte mit kleinstem Abstand (Koordinaten), d = Abstand, zero = Abstand 0 }
--   M.foot(N, o)            Lotfusspunkt(e) mit Rechenweg; o.name = "F" oder "F,G" (windschief); legt sie fest
--   M.distance(N, o)        Abstand; o.method = "foot" (Vorgabe) | "formula"
--   M.angle(N, o)           Winkel; .value in Grad; Vektoren 0 bis 180, sonst 0 bis 90
--   M.reflect(p, s, o)      Punkt, Gerade oder Ebene p an Punkt, Gerade oder Ebene s spiegeln; o.name (Vorgabe p1); legt ihn fest
-- Rechenwege wie in hhgym-cartesian-calc-objects; Fehler: error({ Text })
local M = {}
local O = require("hhgym-cartesian-calc-objects")
local P = require("hhgym-cartesian-calc-planes")
local E = require("hhgym-cas-expression")
local L = require("hhgym-cas-linalg")
local St = require("hhgym-cas-steps")
local S = require("hhgym-cas-text")
local fail, word, trim = O.fail, St.word, S.trim

local function terms(v) local r = {} for i, x in ipairs(v) do r[i] = E.new(x) end return r end
local function sub(a, b) return terms(L.sub(a, b)) end
local function along(p, u, r) return terms(L.add(p, L.scale(r, u))) end
local dot = P.dot
local function root(x) return E.apply("sqrt", E.new(x)) end
local function norm(v) return root(dot(v, v)) end
local function m(s) return "$" .. s .. "$" end
local function zero(v) for _, x in ipairs(v) do if not E.new(x):iszero() then return false end end return true end
local function closed(v, n)
  for _, x in ipairs(v) do
    local y = E.symbols(E.new(x))
    if #y > 0 then fail("in " .. n .. " steht der Parameter " .. y[1] .. ": zuerst einen Wert festlegen") end
  end
end
-- Objekt: { kind = point | vector | line | plane, v =, f =, tex = }
local function object(n, vectors, o)
  n = trim(n)
  local f = P.flats[n]
  if f then
    closed(f.p, n) for _, u in ipairs(f.D) do closed(u, n) end
    if f.n then closed(f.n, n) closed({ f.d }, n) end
    return { kind = f.kind, f = f, tex = P.nametex(n), name = n, dim = f.dim }
  end
  local v = O.vector(n, o)
  closed(v, n)
  if vectors then
    local T = O.terms(n, o)
    local t = #T == 1 and T[1].tex and T[1].f == E.new(1) and T[1].tex or O.columntex(v, o)
    return { kind = "vector", v = v, tex = t, name = n, dim = #v }
  end
  if O.kind(n) == "vector" then fail(n .. " ist ein Vektor, erwartet wird ein Punkt, eine Gerade oder eine Ebene") end
  return { kind = "point", v = v, tex = O.kind(n) and O.nametex(n) or nil, name = n, dim = #v }
end
-- Name, den keine Gerade oder Ebene und keines der Objekte schon hat
local function free(n, a, b)
  local taken = { [a.name or ""] = 1, [b and b.name or ""] = 1, [a.tex or ""] = 1, [b and b.tex or ""] = 1 }
  if not P.flats[n] and not taken[n] then return n end
  for _, x in ipairs { "L", "K", "M", "N", "Q", "R", "T", "U", "V", "W" } do if not P.flats[x] and not taken[x] then return x end end
  return n .. "0"
end
local order = { point = 1, vector = 1, line = 2, plane = 3 }
local function objects(N, vectors, o)
  if #N ~= 2 then fail("zwei Objekte erwartet, zum Beispiel A,E") end
  local a, b = object(N[1], vectors, o), object(N[2], vectors, o)
  if a.dim ~= b.dim then fail("die Objekte haben verschieden viele Koordinaten") end
  if order[a.kind] > order[b.kind] then a, b = b, a end
  -- Punkte ohne Namen heissen A und B
  if a.kind == "point" and not a.tex then a.tex, a.given = free("A", b), true end
  if b.kind == "point" and not b.tex then b.tex, b.given = free("B", a), true end
  return a, b, a.kind .. " " .. b.kind
end

------------------------------------------------------------------------
-- Naechste Punkte
------------------------------------------------------------------------
local function onto(p, f)                  -- Lotfusspunkt von p auf Gerade oder Ebene, Parameterwert
  if f.kind == "line" then
    local u = f.D[1]
    local r = dot(sub(p, f.p), u) / dot(u, u)
    return along(f.p, u, r), r
  end
  local r = (f.d - dot(f.n, p)) / dot(f.n, f.n)
  return along(p, f.n, r), r
end
M.onto = onto
-- windschief oder sich schneidend: beide Fusspunkte
local function between(g, h)
  local u, v, w = g.D[1], h.D[1], sub(h.p, g.p)
  local A = { { dot(u, u), -dot(u, v), dot(w, u) }, { dot(u, v), -dot(v, v), dot(w, v) } }
  for _, q in ipairs(A) do for i, x in ipairs(q) do q[i] = x:rational() or x end end
  local X = terms(L.system(A).x)
  return along(g.p, u, X[1]), along(h.p, v, X[2]), X, A
end
-- Lage, die ueber den Rechenweg entscheidet: cross = es gibt gemeinsame Punkte
local function relation(a, b, k)
  if k == "line line" then return P.parallel(a.f.D[1], b.f.D[1]) and "parallel" or "general" end
  if k == "line plane" then return dot(a.f.D[1], b.f.n):iszero() and "parallel" or "general" end
  if k == "plane plane" then return P.parallel(a.f.n, b.f.n) and "parallel" or "general" end
end
local function nearest(a, b, k)
  if k == "point point" then return a.v, b.v end
  if a.kind == "point" then return a.v, (onto(a.v, b.f)) end
  local rel = relation(a, b, k)
  if rel == "parallel" then return a.f.p, (onto(a.f.p, b.f)) end
  if k == "line line" then return between(a.f, b.f) end
  if k == "line plane" then
    local r = (b.f.d - dot(b.f.n, a.f.p)) / dot(b.f.n, a.f.D[1])
    local p = along(a.f.p, a.f.D[1], r)
    return p, p
  end
  local A = {}
  for i, f in ipairs { a.f, b.f } do
    A[i] = {}
    for j, c in ipairs(f.n) do A[i][j] = c:rational() or c end
    A[i][4] = f.d:rational() or f.d
  end
  return P.fromsystem(A).p
end
function M.nearest(N)
  local a, b, k = objects(N)
  local p, q = nearest(a, b, k)
  q = q or p
  local d = norm(sub(q, p))
  return { a = p, b = q, d = d, zero = d:iszero(), kind = k, first = a, second = b, relation = relation(a, b, k) }
end

------------------------------------------------------------------------
-- Rechenwege: Lotfusspunkt
------------------------------------------------------------------------
local function own(o, i, d)
  local T = o.name and S.splittop(S.stripbraces(o.name), ",") or {}
  local n = T[i] and trim(T[i]) or d
  if not n:find("^%u[%w_]*$") then fail("name: großer Anfangsbuchstabe erwartet, nicht " .. n) end
  return n
end
local function arrow(a, b) return "\\overrightarrow{" .. a .. b .. "}" end
local function column(p, u, x, o)          -- Spalte p + x u
  local r = {}
  for i = 1, #p do r[i] = p[i] + u[i] * E.var(x) end
  return r
end
local function insert(w, p, u, r, n, x, o)
  local q = along(p, u, r)
  w.comment(m(x .. "=" .. O.numtex(r, o)) .. word(o, " einsetzen:", " inserted:"))
  w.open()
  local left = "\\overrightarrow{O" .. O.nametex(n) .. "}=" .. P.sum(p, { u }, { O.guard(O.numtex(r, o)) }, o) .. "="
  w.put(left .. O.columntex(q, o))
  if not o.gap then w.comment(word(o, "Lotfußpunkt: ", "Foot: ") .. m(O.pointtex(n, q, o))) end
  return q, left
end
local function pointline(w, a, g, n, o)
  local u, x = g.D[1], g.letters[1]
  local f = O.nametex(n)
  local d = sub(g.p, a.v)
  local c = column(d, u, x, o)
  w.comment(word(o, "Der Lotfußpunkt $" .. f .. "$ liegt auf $", "The foot $" .. f .. "$ lies on $") .. P.nametex(g.name) .. word(o, "$, und $", "$, and $") .. arrow(a.tex, f) .. word(o, "$ ist orthogonal zu $", "$ is orthogonal to $") .. P.nametex(g.name) .. "$:")
  w.open()
  w.put(arrow(a.tex, f) .. "=" .. P.sum(g.p, g.D, g.letters, o) .. "-" .. O.columntex(a.v, o) .. "=" .. O.columntex(c, o))
  w.open()
  w.put(O.columntex(c, o) .. "\\cdot " .. O.columntex(u, o) .. "=0")
  local k, b = dot(u, u), dot(d, u)
  w.put(O.numtex(k * E.var(x) + b, o) .. "=0")
  local _, r = onto(a.v, g)
  w.put(x .. "=" .. O.numtex(r, o))
  return insert(w, g.p, u, r, n, x, o)
end
local function pointplane(w, a, e, n, o)
  local x = "r"
  w.comment(word(o, "Lotgerade durch $", "Perpendicular line through $") .. a.tex .. word(o, "$ in Richtung des Normalenvektors:", "$ in the direction of the normal vector:"))
  w.open()
  w.put("\\ell\\colon\\,\\vec{x}=" .. P.sum(a.v, { e.n }, { x }, o))
  w.comment(word(o, "Schnitt mit $", "Intersection with $") .. P.head(e) .. P.forms.coordinate(e, o) .. "$:")
  local T = {}
  for i, c in ipairs(e.n) do T[i] = { c, "\\left(" .. O.numtex(a.v[i] + c * E.var(x), o) .. "\\right)" } end
  w.open()
  w.put(O.linear(T, o) .. "=" .. O.numtex(e.d, o))
  local k, b = dot(e.n, e.n), dot(e.n, a.v)
  w.put(O.numtex(k * E.var(x) + b, o) .. "=" .. O.numtex(e.d, o))
  local _, r = onto(a.v, e)
  w.put(x .. "=" .. O.numtex(r, o))
  return insert(w, a.v, e.n, r, n, x, o)
end
local function skew(w, g, h, n1, n2, o)
  local a, b = g.letters[1], h.letters[1]
  if a == b then for _, x in ipairs { "s", "t", "r" } do if x ~= a then b = x break end end end
  local F, G = O.nametex(n1), O.nametex(n2)
  local u, v, d = g.D[1], h.D[1], sub(h.p, g.p)
  local c = {}
  for i = 1, #d do c[i] = d[i] + v[i] * E.var(b) - u[i] * E.var(a) end
  w.comment(word(o, "Gesucht sind $" .. F .. "$ auf $" .. P.nametex(g.name) .. "$ und $" .. G .. "$ auf $" .. P.nametex(h.name) .. "$ mit $" .. arrow(F, G) .. "$ orthogonal zu beiden Geraden:",
    "We want $" .. F .. "$ on $" .. P.nametex(g.name) .. "$ and $" .. G .. "$ on $" .. P.nametex(h.name) .. "$ with $" .. arrow(F, G) .. "$ orthogonal to both lines:"))
  w.open()
  w.put(arrow(F, G) .. "=" .. O.columntex(c, o))
  local p, q, X = between(g, h)
  for i, z in ipairs { u, v } do
    if i == 1 then w.comment(word(o, "Skalarprodukte mit den Richtungsvektoren:", "Scalar products with the direction vectors:")) end
    w.put(O.numtex(dot(c, z), o) .. "=0", nil, P.roman(i))
  end
  w.comment(word(o, "Lösung des Systems:", "Solution of the system:"))
  w.open()
  w.put(a .. "=" .. O.numtex(X[1], o) .. ",\\;" .. b .. "=" .. O.numtex(X[2], o))
  w.comment(word(o, "Einsetzen:", "Insert:"))
  w.open()
  w.put("\\overrightarrow{O" .. F .. "}=" .. O.columntex(p, o)) w.remark(O.pointtex(n1, p, o))
  w.open()
  w.put("\\overrightarrow{O" .. G .. "}=" .. O.columntex(q, o)) if not o.gap then w.remark(O.pointtex(n2, q, o)) end
  return p, q, "\\overrightarrow{O" .. G .. "}="
end
-- Fusspunkt(e) mit Rechenweg; liefert Punkte p, q und ihre Namen
local function feet(w, a, b, k, o)
  if a.given then w.comment(m(O.pointtex(nil, a.v, o):gsub("^", a.tex, 1))) end
  if k == "line line" and relation(a, b, k) == "general" then
    if a.dim == 2 then fail("die Geraden schneiden sich, ein Lot gibt es nicht") end
    local n1 = own(o, 1, free("F", a, b))
    local n2 = own(o, 2, free("G", { name = n1 }, a))
    local p, q, left = skew(w, a.f, b.f, n1, n2, o)
    if o.store or o.name then O.set(n1, p, "point") O.set(n2, q, "point") end
    return p, q, n1, n2, left
  end
  if a.kind ~= "point" then                -- parallel: Stuetzpunkt statt des ersten Objekts
    if relation(a, b, k) ~= "parallel" then fail(a.name .. " und " .. b.name .. " schneiden sich, der Abstand ist 0") end
    local help = free("P", a, b)
    w.comment(word(o, "$" .. a.tex .. "$ und $" .. b.tex .. "$ sind parallel. Jeder Punkt von $" .. a.tex .. "$ hat denselben Abstand, zum Beispiel der Stützpunkt $",
      "$" .. a.tex .. "$ and $" .. b.tex .. "$ are parallel. Every point of $" .. a.tex .. "$ has the same distance, for example $") .. O.pointtex(nil, a.f.p, o):gsub("^", help, 1) .. "$.")
    a = { kind = "point", v = a.f.p, tex = help, dim = a.dim }
  end
  local n = own(o, 1, free("F", a, b))
  local q, left
  if b.kind == "line" then q, left = pointline(w, a, b.f, n, o) elseif b.kind == "plane" then q, left = pointplane(w, a, b.f, n, o) end
  if not q then fail("ein Lot gibt es auf eine Gerade oder Ebene") end
  if o.store or o.name then O.set(n, q, "point") end
  return a.v, q, a.tex, n, left
end
local function done(w) local r = w.rows() r.pending = nil return r end
function M.foot(N, o)
  o = o or {}
  local a, b, k = objects(N, false, o)
  local w = St.lines()
  o.store = true
  local p, q, n1, n2, left = feet(w, a, b, k, o)
  local two = k == "line line" and relation(a, b, k) == "general"
  return { rows = done(w), p = p, q = q, n1 = n1, n2 = n2, whole = left, tex = (two and O.pointtex(n1, p, o) .. ",\\;" or "") .. O.pointtex(n2, q, o) }
end

------------------------------------------------------------------------
-- Abstand
------------------------------------------------------------------------
local function squares(v, o)
  local C = {}
  for i, t in ipairs(v) do
    local s = O.guard(O.numtex(t, o))
    if s:find("^\\frac") then s = "\\left(" .. s .. "\\right)" end
    C[i] = s .. "^{2}"
  end
  return table.concat(C, "+")
end
-- d = .. = .. , gleiche Formeln nur einmal
local function chain(w, left, T)
  local last
  for i, s in ipairs(T) do
    if s ~= last then
      if last or left == "" then w.open() end
      w.put((last and "" or left) .. "=" .. s)
      last = s
    end
  end
end
local function result(w, d, o)
  local a = O.approximate(d, o)
  if a then w.open() w.put("\\approx " .. a) end
  return a
end
local function answer(r, a, b, d, near, o)
  r.value, r.approx = d, near
  r.tex = "d(" .. a.tex .. "," .. b.tex .. ")=" .. O.numtex(d, o) .. (near and "\\approx " .. near or "")
  return r
end
local function absfraction(top, bottom) return "\\frac{" .. top .. "}{" .. bottom .. "}" end
function M.distance(N, o)
  o = o or {}
  if o.method and o.method ~= "foot" and o.method ~= "formula" then fail("method: erwartet wird foot oder formula") end
  local a, b, k = objects(N, false, o)
  local z = M.nearest(N)
  local w = St.lines()
  local name = "d(" .. a.tex .. "," .. b.tex .. ")"
  local rel = z.relation
  -- gemeinsame Punkte
  if z.zero and k ~= "point point" and not (k == "point line" or k == "point plane") then
    local s = rel == "parallel" and word(o, "haben gemeinsame Punkte", "have common points") or word(o, "schneiden sich", "intersect")
    w.comment("$" .. a.tex .. "$" .. word(o, " und ", " and ") .. "$" .. b.tex .. "$ " .. s .. ".")
    w.put(name .. "=0")
    return answer({ rows = done(w) }, a, b, z.d, nil, o)
  end
  if k == "point point" then
    local v = sub(b.v, a.v)
    w.put(name .. "=\\left|" .. arrow(a.tex, b.tex) .. "\\right|=\\left|" .. O.columntex(v, o) .. "\\right|")
    chain(w, "", { "\\sqrt{" .. squares(v, o) .. "}", "\\sqrt{" .. O.numtex(dot(v, v), o) .. "}", O.numtex(z.d, o) })
    local near = result(w, z.d, o)
    return answer({ rows = done(w) }, a, b, z.d, near, o)
  end
  if o.method == "formula" then
    local p, given = a.v, a.tex
    if a.kind ~= "point" and not (k == "line line" and rel == "general") then
      p, given = a.f.p, free("P", a, b)
      w.comment(word(o, "Parallel, also genügt ein Punkt von $", "Parallel, so one point of $") .. a.tex .. word(o, "$: $", "$ is enough: $") .. O.pointtex(nil, p, o):gsub("^", given, 1) .. "$")
    end
    if b.f.n then
      local e = b.f
      w.comment(word(o, "Abstandsformel zu $", "Distance formula for $") .. P.head(e) .. P.forms.coordinate(e, o) .. "$:")
      local T = {}
      for i, c in ipairs(e.n) do
        if not c:iszero() then
          local n = O.numtex(c, o)
          local x = O.guard(O.numtex(p[i], o))
          local t = n == "1" and x or n == "-1" and "-" .. x or n .. "\\cdot " .. x
          T[#T + 1] = (#T > 0 and t:sub(1, 1) ~= "-" and "+" or "") .. t
        end
      end
      local s, l = dot(e.n, p) - e.d, dot(e.n, e.n)
      local minus = O.numtex(-e.d, o)
      w.open()
      chain(w, name, { absfraction("\\left|" .. table.concat(T) .. (e.d:iszero() and "" or (minus:sub(1, 1) == "-" and "" or "+") .. minus) .. "\\right|", "\\sqrt{" .. squares(e.n, o) .. "}"),
        absfraction("\\left|" .. O.numtex(s, o) .. "\\right|", "\\sqrt{" .. O.numtex(l, o) .. "}"), O.numtex(z.d, o) })
    elseif k == "line line" and rel == "general" then
      local g, h = a.f, b.f
      if a.dim == 2 then fail("die Geraden schneiden sich") end
      local n, d = terms(L.cross(g.D[1], h.D[1])), sub(h.p, g.p)
      w.comment(word(o, "Vektor $\\vec{n}$ orthogonal zu beiden Geraden und Verbindungsvektor der Stützpunkte:", "Vector $\\vec{n}$ orthogonal to both lines and vector between the given points:"))
      w.open()
      w.put("\\vec{n}=" .. O.columntex(g.D[1], o) .. "\\times " .. O.columntex(h.D[1], o) .. "=" .. O.columntex(n, o))
      w.open()
      w.put("\\vec{w}=" .. O.columntex(d, o))
      w.comment(word(o, "Abstandsformel:", "Distance formula:"))
      w.open()
      chain(w, name, { absfraction("\\left|\\vec{w}\\cdot\\vec{n}\\right|", "\\left|\\vec{n}\\right|"),
        absfraction("\\left|" .. O.numtex(dot(d, n), o) .. "\\right|", "\\sqrt{" .. O.numtex(dot(n, n), o) .. "}"), O.numtex(z.d, o) })
    else
      local g = b.f
        local u, d = g.D[1], sub(p, g.p)
        local c = terms(L.cross(d, u))
        w.comment(word(o, "Verbindungsvektor vom Stützpunkt zu $", "Vector from the given point to $") .. given .. "$:")
        w.open()
        w.put("\\vec{w}=" .. O.columntex(d, o))
        w.comment(word(o, "Höhe des Parallelogramms aus $\\vec{w}$ und $\\vec{u}$:", "Height of the parallelogram of $\\vec{w}$ and $\\vec{u}$:"))
        w.open()
        w.put("\\vec{w}\\times\\vec{u}=" .. O.columntex(c, o))
        w.open()
        chain(w, name, { absfraction("\\left|\\vec{w}\\times\\vec{u}\\right|", "\\left|\\vec{u}\\right|"),
          absfraction("\\sqrt{" .. O.numtex(dot(c, c), o) .. "}", "\\sqrt{" .. O.numtex(dot(u, u), o) .. "}"), O.numtex(z.d, o) })
    end
  else
    local p, q, n1, n2 = feet(w, a, b, k, o)
    local v = sub(q, p)
    w.comment(word(o, "Abstand:", "Distance:"))
    w.open()
    w.put(name .. "=\\left|" .. arrow(O.kind(n1) and O.nametex(n1) or n1, O.nametex(n2)) .. "\\right|=\\left|" .. O.columntex(v, o) .. "\\right|")
    chain(w, "", { "\\sqrt{" .. squares(v, o) .. "}", O.numtex(z.d, o) })
  end
  local near = result(w, z.d, o)
  return answer({ rows = done(w) }, a, b, z.d, near, o)
end

------------------------------------------------------------------------
-- Winkel
------------------------------------------------------------------------
local exactangles = { 0, 30, 45, 60, 90, 120, 135, 150, 180 }
function M.measure(N)                      -- Grad, Art; ohne Rechenweg
  local a, b, k = objects(N, true)
  local function direction(x) return x.kind == "vector" and x.v or x.kind == "line" and x.f.D[1] or x.f.n end
  if (a.kind == "vector") ~= (b.kind == "vector") then fail("Winkel gibt es zwischen zwei Vektoren oder zwischen Geraden und Ebenen") end
  local u, v = direction(a), direction(b)
  if zero(u) or zero(v) then fail("mit dem Nullvektor gibt es keinen Winkel") end
  local s = dot(u, v)
  local x = E.value(s) / math.sqrt(E.value(dot(u, u)) * E.value(dot(v, v)))
  x = math.max(-1, math.min(1, x))
  if k ~= "vector vector" then x = math.abs(x) end
  local w = math.deg(k == "line plane" and math.asin(x) or math.acos(x))
  return w, { a = a, b = b, k = k, u = u, v = v, s = s }
end
function M.angle(N, o)
  o = o or {}
  local x, q = M.measure(N)
  local w = St.lines()
  local fn = q.k == "line plane" and "sin" or "cos"
  local letter = o.name or "\\alpha"
  local names = q.k == "vector vector" and { q.a.tex, q.b.tex } or q.k == "line line" and { "\\vec{u}", "\\vec{v}" } or q.k == "line plane" and { "\\vec{u}", "\\vec{n}" } or { "\\vec{n}_{1}", "\\vec{n}_{2}" }
  local plain = q.k == "vector vector"
  if q.k == "line line" then w.comment(word(o, "Winkel zwischen den Richtungsvektoren, höchstens $90^{\\circ}$:", "Angle between the direction vectors, at most $90^{\\circ}$:"))
  elseif q.k == "line plane" then w.comment(word(o, "Mit dem Normalenvektor entsteht der Ergänzungswinkel, darum Sinus:", "The normal vector gives the complementary angle, hence the sine:"))
  elseif q.k == "plane plane" then w.comment(word(o, "Winkel zwischen den Normalenvektoren, höchstens $90^{\\circ}$:", "Angle between the normal vectors, at most $90^{\\circ}$:")) end
  local function abs(s) return plain and s or "\\left|" .. s .. "\\right|" end
  local a2, b2 = dot(q.u, q.u), dot(q.v, q.v)
  local s = plain and q.s or E.new(q.s)
  if not plain and E.value(s) < 0 then s = -s end
  local value = s / (norm(q.u) * norm(q.v))
  w.open()
  local T = { "\\frac{" .. abs(names[1] .. "\\cdot " .. names[2]) .. "}{\\left|" .. names[1] .. "\\right|\\cdot\\left|" .. names[2] .. "\\right|}",
    "\\frac{" .. abs(O.columntex(q.u, o) .. "\\cdot " .. O.columntex(q.v, o)) .. "}{\\sqrt{" .. O.numtex(a2, o) .. "}\\cdot\\sqrt{" .. O.numtex(b2, o) .. "}}" }
  if plain and names[1]:find("array") then table.remove(T, 1) end
  T[#T + 1] = "\\frac{" .. abs(O.numtex(q.s, o)) .. "}{\\sqrt{" .. O.numtex(a2, o) .. "}\\cdot\\sqrt{" .. O.numtex(b2, o) .. "}}"
  T[#T + 1] = O.numtex(value, o)
  chain(w, "\\" .. fn .. " " .. letter, T)
  local exact
  for _, e in ipairs(exactangles) do if math.abs(x - e) < 1e-9 then exact = e end end
  local d = exact and tostring(exact) or O.comma(S.fmt(x, o.digits or 1), o)
  local t = letter .. (exact and "=" or "\\approx ") .. d .. "^{\\circ}"
  local whole = letter .. "=\\" .. fn .. "^{-1}\\left(" .. O.numtex(value, o) .. "\\right)\\approx "
  w.put(exact and t or whole .. d .. "^{\\circ}")
  return { rows = done(w), value = exact or x, tex = t, whole = not exact and whole or nil, orthogonal = q.s:iszero() }
end

------------------------------------------------------------------------
-- Spiegelung
------------------------------------------------------------------------
function M.image(p, s)                     -- Bildpunkt und Mitte, ohne Rechenweg
  local a, b, k = objects({ p, s })
  if k ~= "point point" and k ~= "point line" and k ~= "point plane" then fail("gespiegelt wird ein Punkt an einem Punkt, einer Geraden oder einer Ebene") end
  if trim(p) ~= a.name then fail("zuerst der Punkt, dann der Spiegel: " .. a.name .. "," .. b.name) end
  local f = k == "point point" and b.v or (onto(a.v, b.f))
  return terms(L.sub(L.scale(2, f), a.v)), f, a, b, k
end
function M.reflect(p, s, o)
  o = o or {}
  if P.flats[trim(p)] then return M.reflectflat(trim(p), s, o) end
  local v, f, a, b, k = M.image(p, s)
  local n = o.name and trim(o.name) or O.kind(trim(p)) and trim(p) .. "1" or "A1"
  if not n:find("^%u[%w_]*$") then fail("name: großer Anfangsbuchstabe erwartet, nicht " .. n) end
  local w = St.lines()
  local mid = b.tex
  if k ~= "point point" then
    local _, _, _, q = feet(w, a, b, k, { name = o.foot, lang = o.lang, variables = o.variables })
    mid = O.nametex(q)
    w.comment(word(o, "$" .. mid .. "$ ist die Mitte zwischen Punkt und Bildpunkt:", "$" .. mid .. "$ is the midpoint between the point and its image:"))
  else
    if a.given then w.comment(m(O.pointtex(nil, a.v, o):gsub("^", a.tex, 1))) end
    w.comment(word(o, "$" .. mid .. "$ ist die Mitte zwischen Punkt und Bildpunkt:", "$" .. mid .. "$ is the midpoint between the point and its image:"))
  end
  w.open()
  local left = "\\overrightarrow{O" .. O.nametex(n) .. "}"
  w.put(left .. "=\\overrightarrow{O" .. a.tex .. "}+2\\cdot " .. arrow(a.tex, mid))
  chain(w, "", { O.columntex(a.v, o) .. "+2\\cdot " .. O.columntex(sub(f, a.v), o), O.columntex(v, o) })
  O.set(n, v, "point")
  return { rows = done(w), value = v, tex = O.pointtex(n, v, o) }
end
-- Gerade: zwei Punkte spiegeln; Ebene: drei Punkte
function M.reflectflat(g, s, o)
  local f = P.get(g)
  local line = f.kind == "line"
  local n = o.name and trim(o.name) or g .. "1"
  local b = object(s, false, o)
  closed(f.p, g) for _, u in ipairs(f.D) do closed(u, g) end
  if b.dim ~= f.dim then fail("die Objekte haben verschieden viele Koordinaten") end
  local function image(x) return terms(L.sub(L.scale(2, b.kind == "point" and b.v or (onto(x, b.f))), x)) end
  local function pt(l, x) return "$" .. (O.pointtex(nil, x, o):gsub("^", l, 1)) .. "$" end
  local X, Y, A, B = { f.p }, {}, {}, {}
  for i, u in ipairs(f.D) do X[i + 1] = along(f.p, u, 1) end
  for i, x in ipairs(X) do
    local l = ({ "P", "Q", "R" })[i]
    Y[i] = image(x)
    A[i], B[i] = pt(l, x), pt(l .. "'", Y[i])
  end
  local w = St.lines()
  w.comment((line and word(o, "Zwei Punkte von $", "Two points of $") or word(o, "Drei Punkte von $", "Three points of $")) .. P.nametex(g) .. "$: " .. table.concat(A, ", "))
  w.comment(word(o, "Bildpunkte bei Spiegelung an ", "Images under reflection in ") .. (b.tex and m(b.tex) or pt("Z", b.v)) .. ":")
  w.comment(table.concat(B, ", "))
  local D = { sub(Y[2], Y[1]) }
  if not line then D[2] = sub(Y[3], Y[1]) end
  local h = P.finish { kind = f.kind, name = n, dim = f.dim, p = Y[1], D = D, letters = f.letters }
  P.store(n, h)
  w.comment(line and word(o, "Gerade durch die Bildpunkte:", "Line through the images:") or word(o, "Ebene durch die Bildpunkte:", "Plane through the images:"))
  w.open()
  local t = P.head(h) .. P.forms.parameter(h, o)
  w.put(t)
  if not line then
    t = P.head(h) .. P.forms.coordinate(h, o)
    w.comment(word(o, "In Koordinatenform:", "In coordinate form:"))
    w.open()
    w.put(t)
  end
  return { rows = done(w), value = h, tex = t, whole = P.head(h) }
end
return M
