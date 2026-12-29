-- hhgym-cartesian-calc-spheres.lua -- Kreise in der Ebene, Kugeln im Raum: Gleichung, Lage, Tangenten
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local B = require('hhgym-cartesian-calc-spheres')
-- Kreise und Kugeln liegen unter ihrem Namen in B.balls, daneben gilt der Name nicht fuer Punkte, Geraden und Ebenen.
--   B.define("K", s, dim)      s: "M, r=3"   "M, through=A"   "diameter={A,B}"   "points={A,B,C,D}"   "M, tangent=E"
--                              "x^2+y^2+z^2-2x=8"   "(x-1)^2+y^2+z^2=9";  dim = 2 | 3 oder nil (nach den Punkten)
--     Objekt: { name, dim, c = Mittelpunkt, r2 = Radius zum Quadrat, center = Name des Mittelpunkts oder nil }
--   B.radius(k)                Radius als Term
--   B.formtex(k, form, o)      form = center | general | vector
--   B.classify(N)              wie R.classify: { ball = true, art, kind, path, d2 = Abstand zum Quadrat, points | circle }
--     art: "point sphere", "line sphere", "plane sphere", "spheres", in der Ebene "point circle", "line circle", "circles"
--     kind: inside on outside | secant tangent passant | circle tangent none | outside external intersecting internal within identical
--     circle = { c, r2, n } Schnittkreis;  points = Liste von Koordinaten
-- Rechenwege wie in O:
--   B.convert(name, o)         Mittelpunkt und Radius durch quadratische Ergaenzung; o.to = "general": ausmultiplizieren
--   B.position(N, o)           Lage; o.name = Namen der Punkte oder des Mittelpunkts des Schnittkreises
--   B.tangent({ "K", "A" }, o) Tangente oder Tangentialebene im Punkt A, von A aus oder parallel zu einer Geraden oder Ebene
--                              .flats = Namen, .touch = Beruehrpunkte, .circle = Beruehrkreis
-- Alles ist genau; Parameter brauchen vorher einen Wert.
local B = { balls = {} }
local O = require("hhgym-cartesian-calc-objects")
local P = require("hhgym-cartesian-calc-planes")
local R = require("hhgym-cartesian-calc-positions")
local F = require("hhgym-cartesian-calc-families")
local E = require("hhgym-cas-expression")
local L = require("hhgym-cas-linalg")
local St = require("hhgym-cas-steps")
local S = require("hhgym-cas-text")
local K = require("hhgym-base")
local fail, word, trim, dot = O.fail, St.word, S.trim, P.dot

local forget = O.forget
function O.forget(n) forget(n) B.balls[n] = nil end
local function terms(v) local r = {} for i, x in ipairs(v) do r[i] = E.new(x) end return r end
local function sub(a, b) return terms(L.sub(a, b)) end
local function along(p, u, t) return terms(L.add(p, L.scale(t, u))) end
local function root(x) return E.apply("sqrt", E.new(x)) end
local function square(v) return dot(v, v) end
local function m(s) return "$" .. s .. "$" end
local function sign(x) x = E.new(x) if x:iszero() then return 0 end local v = E.value(x) return math.abs(v) < 1e-11 and 0 or v > 0 and 1 or -1 end
local function number(s)
  local t, err = E.parse(s, { names = O.scalars() })
  if not t then fail(err or "nicht lesbar: " .. s) end
  if #E.symbols(t) > 0 then fail("hier muss eine Zahl stehen: " .. s) end
  return t
end
local function closed(v) for _, x in ipairs(v) do local y = E.symbols(E.new(x)) if #y > 0 then fail("hier steht der Parameter " .. y[1] .. ": zuerst einen Wert festlegen") end end return v end
local function point(s) return closed(O.vector(trim(K.stripbraces(s)))) end
local function item(n) return closed(P.get(n).p) and P.get(n) end

------------------------------------------------------------------------
-- Festlegen
------------------------------------------------------------------------
local letters = { "x", "y", "z" }
local function equation(s, dim)
  local a, b = s:match("^(.-)=(.*)$")
  local N = O.scalars()
  for _, c in ipairs(letters) do N[c] = nil end
  local function read(w)
    w = w:gsub("x_?([123])%f[%D]", function(i) return " " .. letters[tonumber(i)] .. " " end)
    local t, err = E.parse(trim(w), { names = N })
    return t or fail(err or "nicht lesbar: " .. s)
  end
  local t = read(a) - read(b)
  if dim == 2 and E.has(t, "z") then fail("ein Kreis in der Ebene hat nur zwei Koordinaten: " .. s) end
  local zero = { x = E.new(0), y = E.new(0), z = E.new(0) }
  local k = E.subst(t, zero)
  local q, l, sum = nil, {}, k
  for i = 1, dim do
    local function at(v) local e = { x = zero.x, y = zero.y, z = zero.z } e[letters[i]] = E.new(v) return E.subst(t, e) end
    local p, n = at(1), at(-1)
    local A = (p + n) / 2 - k
    l[i] = (p - n) / 2
    if q and not (A == q) or A:iszero() then fail("keine Gleichung eines Kreises oder einer Kugel, die Quadrate brauchen denselben Vorfaktor: " .. s) end
    q = A
    local v = E.var(letters[i])
    sum = sum + A * v * v + l[i] * v
  end
  if not E.equal(sum, t) then fail("keine Gleichung eines Kreises oder einer Kugel: " .. s) end
  local c = {}
  for i = 1, dim do c[i] = -l[i] / (q * 2) end
  return { c = closed(c), r2 = closed({ square(c) - k / q })[1], given = s, linear = l, q = q, constant = k }
end
local function around(T)                   -- Kreis oder Kugel durch die Punkte T
  local dim = #T[1]
  if #T ~= dim + 1 then fail(dim == 2 and "ein Kreis geht durch drei Punkte" or "eine Kugel geht durch vier Punkte") end
  local A = {}
  for i = 2, #T do
    if #T[i] ~= dim then fail("die Punkte haben verschieden viele Koordinaten") end
    A[i - 1] = {}
    for j, x in ipairs(sub(T[i], T[1])) do A[i - 1][j] = x:rational() or x end
    local b = (square(T[i]) - square(T[1])) / 2
    A[i - 1][dim + 1] = b:rational() or b
  end
  local X = L.system(A)
  if X.kind ~= "unique" then fail(dim == 2 and "die drei Punkte liegen auf einer Geraden" or "die vier Punkte liegen in einer Ebene") end
  local c = terms(X.x)
  return { c = c, r2 = square(sub(T[1], c)) }
end
local function gapsquare(p, f)             -- Quadrat des Abstands von p zu einer Geraden oder Ebene, Fusspunkt
  if f.n then
    local t = (f.d - dot(f.n, p)) / square(f.n)
    return t * t * square(f.n), along(p, f.n, t)
  end
  local u = f.D[1]
  local q = along(f.p, u, dot(sub(p, f.p), u) / square(u))
  return square(sub(q, p)), q
end
function B.define(name, s, dim)
  name, s = trim(name), trim(S.stripbraces(s))
  if not name:find("^%a[%w_]*$") then fail("'" .. name .. "' ist kein Name") end
  if name == "O" then fail("O ist der Ursprung") end
  local k
  if s:find("=") and s:find("%^") and not s:find("^%s*r%s*=") and not s:find(",%s*%a+%s*=") then k = equation(s, dim or 3)
  else
    local o, own = {}, {}
    for _, x in ipairs(S.splittop(s, ",")) do
      local a, b = trim(x):match("^(%a+)%s*=%s*(.+)$")
      if a then o[a == "radius" and "r" or a] = trim(S.stripbraces(b)) elseif trim(x) ~= "" then own[#own + 1] = trim(x) end
    end
    o.center = o.center or own[1]
    if own[2] and not o.r then o.r = own[2] end
    for a in pairs(o) do if not ({ center = 1, r = 1, through = 1, diameter = 1, points = 1, tangent = 1 })[a] then fail("unbekannte Angabe " .. a .. " (r, through, tangent, diameter, points, center)") end end
    local function points(w) local T = {} for _, x in ipairs(S.splittop(w, ",")) do T[#T + 1] = point(x) end return T end
    if o.diameter then
      local T = points(o.diameter)
      if #T ~= 2 then fail("diameter braucht zwei Punkte") end
      k = { c = along(T[1], sub(T[2], T[1]), E.new(1) / 2), r2 = square(sub(T[2], T[1])) / 4 }
    elseif o.points then k = around(points(o.points))
    elseif o.center then
      k = { c = point(o.center), center = O.kind(o.center) == "point" and o.center or nil }
      if o.r then
        local r = number(o.r)
        if sign(r) <= 0 then fail("der Radius muss positiv sein") end
        k.r2 = r * r
      elseif o.through then
        local a = point(o.through)
        if #a ~= #k.c then fail("die Punkte haben verschieden viele Koordinaten") end
        k.r2 = square(sub(a, k.c))
      elseif o.tangent then
        local f = item(o.tangent)
        if f.dim ~= #k.c then fail("die Objekte haben verschieden viele Koordinaten") end
        k.r2 = (gapsquare(k.c, f))
      end
    end
    if not k or not k.r2 then fail("ein Kreis oder eine Kugel braucht Mittelpunkt und Radius (M, r=3), M, through=A, diameter={A,B}, points={..}, M, tangent=E oder eine Gleichung") end
  end
  if sign(k.r2) <= 0 then fail("die Gleichung hat " .. (sign(k.r2) == 0 and "nur einen Punkt" or "keine Punkte") .. " als Lösung, der Radius ist nicht positiv") end
  k.dim, k.name = #k.c, name
  if dim and k.dim ~= dim then fail(dim == 2 and "ein Kreis braucht zwei Koordinaten" or "eine Kugel braucht drei Koordinaten") end
  O.clear(name)
  B.balls[name] = k
  return k
end
B.around = around                          -- Kreis oder Kugel durch Punkte (Koordinaten)
function B.store(name, k)
  name = trim(name)
  if not name:find("^%a[%w_]*$") then fail("'" .. name .. "' ist kein Name") end
  if name == "O" then fail("O ist der Ursprung") end
  if sign(k.r2) <= 0 then fail("der Radius ist nicht positiv") end
  k.name, k.dim = name, #k.c
  O.clear(name)
  B.balls[name] = k
  return k
end
function B.get(n) n = trim(n) return B.balls[n] or fail("den Kreis oder die Kugel " .. n .. " gibt es nicht") end
function B.radius(k) return root(k.r2) end
function B.has(N) for _, n in ipairs(N) do if B.balls[trim(n)] then return true end end return false end

------------------------------------------------------------------------
-- Gleichungen
------------------------------------------------------------------------
local function centername(k) return k.center and O.nametex(k.center) or "M" end
local function centervector(k) return k.center and "\\vec{" .. k.center:sub(1, 1):lower() .. "}" .. (#k.center > 1 and "_{" .. k.center:sub(2):gsub("^_", "") .. "}" or "") or "\\vec{m}" end
local function head(k) return P.nametex(k.name) .. "\\colon\\," end
local function signed(x, o) local s = O.numtex(x, o) return s:find("^%-") and s or "+" .. s end
local function brackets(c, o)              -- (x_1-1)^2+x_2^2+..
  local T = {}
  for i, x in ipairs(c) do T[i] = x:iszero() and P.var(i, o) .. "^{2}" or "\\left(" .. P.var(i, o) .. signed(-x, o) .. "\\right)^{2}" end
  return table.concat(T, "+")
end
local function general(c, r2, o)           -- linke Seite ohne Zahl, rechte Seite
  local T = {}
  for i in ipairs(c) do T[i] = P.var(i, o) .. "^{2}" end
  local s = table.concat(T, "+")
  for i, x in ipairs(c) do
    if not x:iszero() then
      local t = O.linear({ { x * -2, P.var(i, o) } }, o)
      s = s .. (t:find("^%-") and "" or "+") .. t
    end
  end
  return s, r2 - square(c)
end
function B.formtex(k, form, o)
  o = o or {}
  form = form or "center"
  if form == "center" then return brackets(k.c, o) .. "=" .. O.numtex(k.r2, o)
  elseif form == "general" then
    local l, r = general(k.c, k.r2, o)
    return l .. "=" .. O.numtex(r, o)
  elseif form == "vector" then return (P.zero(k.c) and "\\vec{x}^{\\,2}" or "\\left(\\vec{x}-" .. O.columntex(k.c, o) .. "\\right)^{2}") .. "=" .. O.numtex(k.r2, o) end
  fail("form: erwartet wird center, general oder vector")
end
function B.show(n, form, o)
  local k = B.get(n)
  return (o and o.named == false and "" or head(k)) .. B.formtex(k, form, o)
end
local function facts(k, o) return centername(k) .. O.pointtex(nil, k.c, o) .. ",\\; r=" .. O.numtex(B.radius(k), o) end
function B.convert(n, o)
  o = o or {}
  local k = B.get(n)
  local w = F.lines()
  local l, r = general(k.c, k.r2, o)
  local to = o.to or "center"
  if to == "general" then
    w.put(head(k) .. B.formtex(k, "center", o))
    w.comment(word(o, "Binomische Formeln anwenden:", "Expand the squares:"))
    local T, s = {}, E.new(0)
    for i, x in ipairs(k.c) do
      s = s + x * x
      local t = O.linear({ { x * -2, P.var(i, o) } }, o)
      T[i] = P.var(i, o) .. "^{2}" .. (x:iszero() and "" or (t:find("^%-") and "" or "+") .. t .. "+" .. O.numtex(x * x, o))
    end
    w.put(table.concat(T, "+") .. "=" .. O.numtex(k.r2, o), not s:iszero() and signed(-s, o) or nil)
    w.put(l .. "=" .. O.numtex(r, o))
    return { rows = F.closed(w), tex = B.formtex(k, "general", o) }
  elseif to ~= "center" then fail("to: erwartet wird center oder general") end
  if k.given and not (k.q == E.new(1)) then
    local T = {}
    for i in ipairs(k.c) do T[#T + 1] = { k.q, P.var(i, o) .. "^{2}" } end
    for i, x in ipairs(k.linear) do T[#T + 1] = { x, P.var(i, o) } end
    w.put(O.linear(T, o) .. "=" .. O.numtex(-k.constant, o), "{:}\\," .. O.guard(O.numtex(k.q, o)))
  end
  w.put(l .. "=" .. O.numtex(r, o))
  if not P.zero(k.c) then
    w.comment(word(o, "Quadratisch ergänzen:", "Complete the squares:"))
    local T, U = {}, {}
    for i, x in ipairs(k.c) do
      local t = O.linear({ { x * -2, P.var(i, o) } }, o)
      T[i] = x:iszero() and P.var(i, o) .. "^{2}" or "\\left(" .. P.var(i, o) .. "^{2}" .. (t:find("^%-") and "" or "+") .. t .. "+" .. O.numtex(x * x, o) .. "\\right)"
      if not x:iszero() then U[#U + 1] = "+" .. O.numtex(x * x, o) end
    end
    w.put(table.concat(T, "+") .. "=" .. (r:iszero() and (table.concat(U):gsub("^%+", "")) or O.numtex(r, o) .. table.concat(U)))
    w.put(brackets(k.c, o) .. "=" .. O.numtex(k.r2, o))
  end
  return { rows = F.closed(w), tex = B.formtex(k, "center", o), note = word(o, "Mittelpunkt und Radius: ", "Centre and radius: ") .. m(facts(k, o)) }
end

------------------------------------------------------------------------
-- Lage
------------------------------------------------------------------------
local function cut(p, u, k)                -- Gerade p + t u mit k: a t^2 + 2 b t + c = 0
  local w = sub(p, k.c)
  local a, b, c = square(u), dot(u, w), square(w) - k.r2
  local D = b * b - a * c
  local s = sign(D)
  if s < 0 then return {}, a, b, c end
  if s == 0 then return { -b / a }, a, b, c end
  local q = root(D)
  return { (-b - q) / a, (-b + q) / a }, a, b, c
end
local function at(p, u, T) local r = {} for i, t in ipairs(T) do r[i] = along(p, u, t) end return r end
-- Punkte zweier Kreise bzw. Ebene des Schnittkreises: n x = e
local function radical(a, b)
  local n = sub(b.c, a.c)
  return terms(L.scale(2, n)), a.r2 - b.r2 - square(a.c) + square(b.c)
end
local function split(N)
  local Q, X = {}, {}
  for _, n in ipairs(N) do n = trim(n) if B.balls[n] then Q[#Q + 1] = B.balls[n] else X[#X + 1] = n end end
  if #Q + #X ~= 2 then fail("ein Kreis oder eine Kugel und ein weiteres Objekt erwartet, zum Beispiel K,g") end
  return Q, X[1]
end
local function lineof(n, d, dim)           -- Gerade n x = d in der Ebene
  return P.finish(P.solve({ kind = "line", n = n, d = d, form = "coordinate" }))
end
function B.classify(N)
  local Q, x = split(N)
  local k = Q[1]
  local flat = k.dim == 2
  local r = { ball = true, k = k }
  local me = flat and "circle" or "sphere"
  if Q[2] then
    local a, b = Q[1], Q[2]
    if a.dim ~= b.dim then fail("die Objekte haben verschieden viele Koordinaten") end
    r.art, r.other = me .. "s", b
    r.d2 = square(sub(b.c, a.c))
    local q, s = root(a.r2) + root(b.r2), root(a.r2) - root(b.r2)
    r.sum, r.difference = q, sign(s) < 0 and -s or s
    local i, j = sign(r.d2 - q * q), sign(r.d2 - s * s)
    if r.d2:iszero() and sign(s) == 0 then r.kind, r.path = "identical", { 3, 4 }
    elseif i > 0 then r.kind, r.path = "outside", { 1 }
    elseif i == 0 then r.kind, r.path = "external", { 2 }
    elseif j > 0 then r.kind, r.path = "intersecting", { 3, 1 }
    elseif j == 0 then r.kind, r.path = "internal", { 3, 2 }
    else r.kind, r.path = "within", { 3, 3 } end
    if r.kind == "external" or r.kind == "internal" or r.kind == "intersecting" then
      local n, e = radical(a, b)
      local t = (e - dot(n, a.c)) / square(n)
      local f = along(a.c, n, t)
      if r.kind ~= "intersecting" then r.points = { f }
      elseif flat then local g = lineof(n, e) r.points = at(g.p, g.D[1], (cut(g.p, g.D[1], a)))
      else r.circle = { c = f, r2 = a.r2 - square(sub(f, a.c)), n = n } end
    end
    return r
  end
  local f = P.flats[x]
  if not f then
    local v = point(x)
    if #v ~= k.dim then fail("die Objekte haben verschieden viele Koordinaten") end
    r.art, r.v, r.x, r.d2 = "point " .. me, v, x, square(sub(v, k.c))
    local s = sign(r.d2 - k.r2)
    r.kind, r.path = s < 0 and "inside" or s == 0 and "on" or "outside", { s + 2 }
    return r
  end
  item(x)
  if f.dim ~= k.dim then fail("die Objekte haben verschieden viele Koordinaten") end
  for _, u in ipairs(f.D) do closed(u) end
  r.f = f
  r.d2, r.foot = gapsquare(k.c, f)
  local s = sign(r.d2 - k.r2)
  r.path = { s + 2 }
  if f.kind == "line" then
    r.art = "line " .. me
    r.kind = s < 0 and "secant" or s == 0 and "tangent" or "passant"
    if s <= 0 then r.t = cut(f.p, f.D[1], k) r.points = at(f.p, f.D[1], r.t) end
  else
    r.art = "plane sphere"
    r.kind = s < 0 and "circle" or s == 0 and "tangent" or "none"
    if s == 0 then r.points = { r.foot } elseif s < 0 then r.circle = { c = r.foot, r2 = k.r2 - r.d2, n = f.n } end
  end
  return r
end

------------------------------------------------------------------------
-- Schema
------------------------------------------------------------------------
local add = {
  ["distance point"] = { "Wie groß ist der Abstand $d$ des Punktes vom Mittelpunkt?", "What is the distance $d$ of the point from the centre?" },
  ["distance line"] = { "Wie groß ist der Abstand $d$ der Geraden vom Mittelpunkt?", "What is the distance $d$ of the line from the centre?" },
  ["distance plane"] = { "Wie groß ist der Abstand $d$ der Ebene vom Mittelpunkt?", "What is the distance $d$ of the plane from the centre?" },
  sum = { "Abstand $d$ der Mittelpunkte und $r_1+r_2$?", "Distance $d$ of the centres and $r_1+r_2$?" }, difference = { "Abstand $d$ und $|r_1-r_2|$?", "Distance $d$ and $|r_1-r_2|$?" },
  less = { "$d<r$", "$d<r$" }, equal = { "$d=r$", "$d=r$" }, greater = { "$d>r$", "$d>r$" },
  larger = { "größer", "greater" }, same = { "gleich", "equal" }, smaller = { "kleiner", "smaller" }, zero = { "beide $0$", "both $0$" },
  ["point inside"] = { "Punkt liegt innen", "point lies inside" }, ["point on"] = { "Punkt liegt auf dem Rand", "point lies on it" }, ["point outside"] = { "Punkt liegt außen", "point lies outside" },
  secant = { "Sekante, zwei Schnittpunkte", "secant, two common points" }, tangent = { "Tangente, ein Berührpunkt", "tangent, one common point" }, passant = { "Passante, kein gemeinsamer Punkt", "no common point" },
  circle = { "Schnittkreis", "circle of inter\\-section" }, ["tangent plane"] = { "Tangential\\-ebene", "tangent plane" }, ["no point"] = { "kein gemeinsamer Punkt", "no common point" },
  separate = { "getrennt", "separate" }, external = { "berühren sich außen", "touch from outside" }, ["two points"] = { "zwei Schnitt\\-punkte", "two common points" }, internal = { "berühren sich innen", "touch from inside" }, within = { "eine liegt in der anderen", "one lies in the other" },
}
for k, v in pairs(add) do R.schemekeys[k] = v end
local function three(q, a, b, c) return function(w) return { w(q), { w "less", w(a) }, { w "equal", w(b) }, { w "greater", w(c) } } end end
local function two(middle)
  return function(w)
    return { w "sum", { w "larger", w "separate" }, { w "same", w "external" }, { w "smaller", { w "difference", { w "larger", w(middle) }, { w "same", w "internal" }, { w "smaller", w "within" }, { w "zero", w "identical" } } } }
  end
end
R.trees["point sphere"] = three("distance point", "point inside", "point on", "point outside")
R.trees["point circle"] = R.trees["point sphere"]
R.trees["line sphere"] = three("distance line", "secant", "tangent", "passant")
R.trees["line circle"] = R.trees["line sphere"]
R.trees["plane sphere"] = three("distance plane", "circle", "tangent plane", "no point")
R.trees.spheres, R.trees.circles = two "circle", two "two points"
local function names(r, n, o)              -- Namen der Punkte
  local own = {}
  if o.name then for _, x in ipairs(S.splittop(o.name, ",")) do own[#own + 1] = trim(x) end end
  local T = {}
  for i = 1, n do T[i] = own[i] or n == 1 and "T" or "S" .. i end
  return T
end
B.pointnames = names
local function brief(r, o)
  local T
  if r.other then
    T = { [0] = { m("d=" .. O.numtex(root(r.d2), o)) .. ", " .. m("r_1+r_2=" .. O.numtex(r.sum, o)), 0.5 } }
    if r.path[1] == 3 then T[1] = { m("|r_1-r_2|=" .. O.numtex(r.difference, o)), 0.5 } end
  else T = { [0] = { m("d=" .. O.numtex(root(r.d2), o)) .. ", " .. m("r=" .. O.numtex(root(r.k.r2), o)), 0.5 } } end
  if r.points then
    local Z, N = {}, names(r, #r.points, o)
    for i, p in ipairs(r.points) do Z[i] = m(O.pointtex(N[i], p, o)) end
    T.result = { table.concat(Z, "\\\\"), 0.45 * #Z }
  elseif r.circle then T.result = { m("M'" .. O.pointtex(nil, r.circle.c, o)) .. "\\\\" .. m("r'=" .. O.numtex(root(r.circle.r2), o)), 0.9 } end
  return T
end
local classify = B.classify
function B.classify(N) local r = classify(N) r.brief = function(o) return brief(r, o) end return r end

------------------------------------------------------------------------
-- Rechenwege
------------------------------------------------------------------------
local relation = { [-1] = "<", [0] = "=", [1] = ">" }
local function both(a, b, o) return m(a) .. word(o, " und ", " and ") .. m(b) end
local function listed(r, o)                -- Punkte festlegen und schreiben
  local Z, N = {}, names(r, #r.points, o)
  for i, p in ipairs(r.points) do O.set(N[i], p, "point") Z[i] = m(O.pointtex(N[i], p, o)) end
  return table.concat(Z, word(o, " und ", " and "))
end
local function smallcircle(w, r, o)        -- Radius des Schnittkreises oder Beruehrkreises
  local c, k = r.circle, r.k
  local d2 = k.r2 - c.r2
  w.comment(r.cone and word(o, "Radius des Berührkreises nach Pythagoras:", "Radius of the circle of contact by Pythagoras:") or word(o, "Radius des Schnittkreises nach Pythagoras:", "Radius of the circle of intersection by Pythagoras:"))
  w.open()
  w.put("r'=\\sqrt{r^{2}-d^{2}}=\\sqrt{" .. O.numtex(k.r2, o) .. "-" .. O.numtex(d2, o) .. "}=" .. O.numtex(root(c.r2), o))
  local n = o.name and trim(o.name)
  if n then O.set(n, c.c, "point") end
  return m((n and O.nametex(n) or "M'") .. O.pointtex(nil, c.c, o)) .. word(o, " und Radius ", " and radius ") .. m("r'=" .. O.numtex(root(c.r2), o))
end
local function inserted(w, k, g, o)        -- Gerade in die Gleichung einsetzen, nach dem Parameter aufloesen
  local t = E.var(g.letters[1])
  local T = {}
  for i, c in ipairs(k.c) do
    local x = O.numtex(g.p[i] + g.D[1][i] * t - c, o)
    T[i] = x:find("^%w+$") and x .. "^{2}" or "\\left(" .. x .. "\\right)^{2}"
  end
  w.open()
  w.put(table.concat(T, "+") .. "=" .. O.numtex(k.r2, o))
  local X, a, b, c = cut(g.p, g.D[1], k)
  local l = a * t * t + b * 2 * t + c + k.r2
  if k.r2:rational() and a:rational() and b:rational() and c:rational() then
    F.solve(w, l, k.r2, g.letters[1], o)
  else
    w.put(O.numtex(l, o) .. "=" .. O.numtex(k.r2, o))
    local Z = {}
    for i, x in ipairs(X) do Z[i] = g.letters[1] .. "=" .. O.numtex(x, o) end
    if #Z > 0 then w.put(table.concat(Z, "\\;\\lor\\;")) end
  end
  return X
end
local function insertback(w, g, X, r, o)
  local N = names(r, #X, o)
  w.comment(word(o, "In die Gleichung der Geraden einsetzen:", "Insert into the equation of the line:"))
  for i, x in ipairs(X) do
    w.open()
    w.put("\\overrightarrow{O" .. O.nametex(N[i]) .. "}=" .. P.sum(g.p, g.D, { O.guard(O.numtex(x, o)) }, o) .. "=" .. O.columntex(along(g.p, g.D[1], x), o))
  end
end
function B.position(N, o)
  o = o or {}
  local r = B.classify(N)
  local k = r.k
  local kn = P.nametex(k.name)
  local flat = k.dim == 2
  local w = F.lines()
  local who, what
  if r.v then
    local pn = O.kind(r.x) and O.nametex(r.x) or O.pointtex(nil, r.v, o)
    w.put("d^{2}=\\left|" .. O.columntex(r.v, o) .. "-" .. O.columntex(k.c, o) .. "\\right|^{2}=" .. O.numtex(r.d2, o))
    w.open()
    w.put(O.numtex(r.d2, o) .. relation[r.path[1] - 2] .. O.numtex(k.r2, o) .. "=r^{2}")
    who = m(pn)
    what = ({ inside = word(o, "liegt innerhalb von ", "lies inside "), on = word(o, "liegt auf ", "lies on "), outside = word(o, "liegt außerhalb von ", "lies outside ") })[r.kind] .. m(kn)
  elseif r.other then
    local a, b = k, r.other
    who = both(kn, P.nametex(b.name), o)
    w.put("d=\\left|" .. O.columntex(b.c, o) .. "-" .. O.columntex(a.c, o) .. "\\right|=" .. O.numtex(root(r.d2), o))
    w.open() w.put("r_{1}+r_{2}=" .. O.numtex(r.sum, o))
    w.open() w.put("\\left|r_{1}-r_{2}\\right|=" .. O.numtex(r.difference, o))
    local T = { outside = { "haben keinen gemeinsamen Punkt, denn $d>r_{1}+r_{2}$", "have no common point, since $d>r_{1}+r_{2}$" }, within = { "haben keinen gemeinsamen Punkt, denn $d<|r_{1}-r_{2}|$", "have no common point, since $d<|r_{1}-r_{2}|$" }, identical = { "sind identisch", "are identical" },
      external = { "berühren sich von außen in ", "touch from outside in " }, internal = { "berühren sich von innen in ", "touch from inside in " }, intersecting = { "schneiden sich in ", "intersect in " } }
    what = word(o, table.unpack(T[r.kind]))
    if r.points or r.circle then
      local n, e = radical(a, b)
      local z = P.primitive(n)
      for i, x in ipairs(n) do if not x:iszero() then e = e * z[i] / x break end end
      w.comment(word(o, "Die Differenz beider Gleichungen ist linear:", "The difference of both equations is linear:"))
      w.open()
      w.put(P.left(z, o) .. "=" .. O.numtex(e, o))
      if r.circle then
        w.comment(word(o, "Der Schnittkreis liegt in dieser Ebene. Abstand vom ersten Mittelpunkt:", "The circle lies in this plane. Distance from the first centre:"))
        w.open()
        w.put("d_{1}=" .. O.numtex(root(a.r2 - r.circle.r2), o))
        what = word(o, "schneiden sich in einem Kreis mit Mittelpunkt ", "intersect in a circle with centre ") .. smallcircle(w, r, o)
      elseif flat then
        local g = lineof(z, e)
        g.letters = { "t" }
        w.comment(word(o, "Diese Gerade in die erste Gleichung einsetzen:", "Insert this line into the first equation:"))
        w.open()
        w.put(P.forms.parameter(g, o))
        local X = inserted(w, a, g, o)
        r.points = at(g.p, g.D[1], X)
        insertback(w, g, X, r, o)
        what = what .. listed(r, o)
      else
        w.comment(word(o, "Der Berührpunkt liegt auf der Geraden durch die Mittelpunkte.", "The common point lies on the line through the centres."))
        what = what .. listed(r, o)
      end
    end
  elseif r.f.kind == "line" then
    local g = r.f
    if g.letters[1] == "x" or g.letters[1] == "y" or g.letters[1] == "z" then g = setmetatable({ letters = { "t" } }, { __index = g }) end
    who = m(P.nametex(r.f.name))
    w.put(head(k) .. B.formtex(k, "center", o))
    w.comment(word(o, "Koordinaten von ", "Insert the coordinates of ") .. who .. word(o, " einsetzen:", ":"))
    local X = inserted(w, k, g, o)
    if #X > 0 then insertback(w, g, X, r, o) end
    if r.kind == "passant" then what = word(o, "ist eine Passante von " .. m(kn) .. ", es gibt keinen gemeinsamen Punkt", "has no common point with " .. m(kn))
    elseif r.kind == "tangent" then what = word(o, "ist eine Tangente und berührt ", "is a tangent and touches ") .. m(kn) .. " in " .. listed(r, o)
    else what = word(o, "ist eine Sekante und schneidet ", "is a secant and meets ") .. m(kn) .. " in " .. listed(r, o) end
  else
    local f = r.f
    who = both(P.nametex(f.name), kn, o)
    local x = dot(f.n, k.c)
    w.put(P.head(f) .. P.forms.coordinate(f, o))
    w.comment(word(o, "Abstand des Mittelpunkts ", "Distance of the centre ") .. m(centername(k) .. O.pointtex(nil, k.c, o)) .. word(o, " von der Ebene:", " from the plane:"))
    w.open()
    w.put("d=\\frac{\\left|" .. O.numtex(x, o) .. signed(-f.d, o) .. "\\right|}{" .. O.numtex(root(square(f.n)), o) .. "}=" .. O.numtex(root(r.d2), o))
    w.open()
    w.put("d" .. relation[r.path[1] - 2] .. "r=" .. O.numtex(root(k.r2), o))
    if r.kind == "none" then what = word(o, "haben keinen gemeinsamen Punkt", "have no common point")
    else
      w.comment(word(o, "Lot vom Mittelpunkt auf die Ebene, Schnitt für ", "Perpendicular from the centre to the plane, it meets for ") .. m("t=" .. O.numtex((f.d - x) / square(f.n), o)) .. ":")
      w.open()
      w.put("\\vec{x}=" .. P.sum(k.c, { f.n }, { O.guard(O.numtex((f.d - x) / square(f.n), o)) }, o) .. "=" .. O.columntex(r.foot, o))
      if r.kind == "tangent" then
        who = m(P.nametex(f.name))
        what = word(o, "ist eine Tangentialebene und berührt ", "is a tangent plane and touches ") .. m(kn) .. " in " .. listed(r, o)
      else what = word(o, "schneiden sich in einem Kreis mit Mittelpunkt ", "intersect in a circle with centre ") .. smallcircle(w, r, o) end
    end
  end
  local T, why = F.closed(w)
  return { rows = T, why = why, kind = r.kind, points = r.points, circle = r.circle, text = who .. " " .. what .. ".", gap = who .. " \\cartgap{" .. what .. "}." }
end

------------------------------------------------------------------------
-- Tangenten und Tangentialebenen
------------------------------------------------------------------------
local function smooth(n)                   -- Normalenvektor ohne Brueche, auch mit Wurzeln
  local function whole(f)
    for _, x in ipairs(n) do if O.numtex(x * f):find("frac", 1, true) then return false end end
    return true
  end
  for i = 1, 200 do
    if whole(E.new(i)) then
      for j = 200, 2, -1 do if whole(E.new(i) / j) then return terms(L.scale(E.new(i) / j, n)) end end
      return terms(L.scale(E.new(i), n))
    end
  end
  return n
end
local function store(n, d, name, flat)
  if flat then return P.store(name, lineof(n, d)) end
  return P.store(name, P.finish(P.solve({ kind = "plane", n = n, d = d, form = "coordinate" })))
end
function B.tangent(N, o)
  o = o or {}
  local Q, x = split(N)
  if Q[2] then fail("ein Kreis oder eine Kugel und ein Punkt, eine Gerade oder eine Ebene erwartet, zum Beispiel K,A") end
  local k = Q[1]
  local flat = k.dim == 2
  local base = flat and "t" or "E_T"
  local own = {}
  if o.name then for _, y in ipairs(S.splittop(o.name, ",")) do own[#own + 1] = trim(y) end end
  local w = F.lines()
  local r = { flats = {}, touch = {}, k = k }
  local cv = centervector(k)
  local kind = flat and word(o, "Tangente", "Tangent") or word(o, "Tangentialebene", "Tangent plane")
  local function flatat(p, name)           -- im Punkt p der Kugel
    local n = smooth(P.primitive(sub(p, k.c)))
    local f = store(n, dot(n, p), name, flat)
    r.flats[#r.flats + 1], r.touch[#r.touch + 1] = name, p
    return f
  end
  local f = P.flats[x]
  if f then
    if f.dim ~= k.dim or not f.n then fail(flat and "in der Ebene braucht man eine Gerade" or "Tangentialebenen gehen parallel zu einer Ebene") end
    item(x) closed(f.n)
    local s, c = root(square(f.n)), dot(f.n, k.c)
    w.comment(word(o, "Parallel zu ", "Parallel to ") .. m(P.nametex(x)) .. word(o, ": derselbe Normalenvektor, gesucht ist die rechte Seite ", ": the same normal vector, we look for the right-hand side ") .. m("c") .. ":")
    w.put("\\frac{\\left|" .. O.numtex(c, o) .. "-c\\right|}{" .. O.numtex(s, o) .. "}=" .. O.numtex(root(k.r2), o))
    local d = root(k.r2) * s
    w.put("c=" .. O.numtex(c - d, o) .. "\\;\\lor\\;c=" .. O.numtex(c + d, o))
    local Z = {}
    for i, e in ipairs { c - d, c + d } do
      local g = store(f.n, e, own[i] or base .. i, flat)
      r.flats[i], r.touch[i] = g.name, along(k.c, f.n, (e - c) / square(f.n))
      Z[i] = m(P.head(g) .. P.forms.coordinate(g, o))
    end
    r.note = table.concat(Z, word(o, " und ", " and ")) .. "."
    r.rows, r.why = F.closed(w)
    return r
  end
  local a = point(x)
  if #a ~= k.dim then fail("die Objekte haben verschieden viele Koordinaten") end
  local q = sub(a, k.c)
  local s = sign(square(q) - k.r2)
  local an = O.kind(x) and O.nametex(x) or O.pointtex(nil, a, o)
  if s < 0 then fail(x .. " liegt innerhalb, dort gibt es keine Tangente") end
  w.put("\\left|" .. O.columntex(a, o) .. "-" .. O.columntex(k.c, o) .. "\\right|^{2}=" .. O.numtex(square(q), o) .. (s == 0 and "=r^{2}" or ">" .. O.numtex(k.r2, o) .. "=r^{2}"))
  if s == 0 then
    w.comment(m(an) .. word(o, " liegt auf ", " lies on ") .. m(P.nametex(k.name)) .. word(o, ". Der Radius dorthin ist ein Normalenvektor:", ". The radius to this point is a normal vector:"))
    w.open()
    w.put("\\vec{n}=" .. O.columntex(q, o))
    local g = flatat(a, own[1] or base)
    w.comment(word(o, "Koordinatenform mit ", "Coordinate form with ") .. m("\\vec{n}\\cdot\\vec{x}=\\vec{n}\\cdot\\vec{a}") .. ":")
    w.open()
    w.put(P.left(q, o) .. "=" .. O.numtex(dot(q, a), o))
    r.tex = P.head(g) .. P.forms.coordinate(g, o)
    r.note = kind .. " in " .. m(an) .. ": " .. m(r.tex)
    r.tex = nil
    r.rows, r.why = F.closed(w)
    return r
  end
  -- von aussen: Polare (a - m)(x - m) = r^2
  local n = P.primitive(q)
  local c = dot(q, k.c) + k.r2
  for i, y in ipairs(q) do if not y:iszero() then c = c * n[i] / y break end end
  w.comment(m(an) .. word(o, " liegt außerhalb. Für jeden Berührpunkt $B$ gilt ", " lies outside. Every point of contact $B$ satisfies ") .. m("(\\vec{a}-" .. cv .. ")\\cdot(\\vec{b}-" .. cv .. ")=r^{2}") .. ":")
  w.open()
  w.put(P.left(n, o) .. "=" .. O.numtex(c, o))
  if flat then
    local g = lineof(n, c)
    g.letters = { "t" }
    w.comment(word(o, "Diese Gerade (Polare) mit dem Kreis schneiden:", "Intersect this line (polar) with the circle:"))
    w.open()
    w.put(P.forms.parameter(g, o))
    local X = inserted(w, k, g, o)
    local Z, Y = {}, {}
    for i, t in ipairs(X) do
      local b = along(g.p, g.D[1], t)
      local z = flatat(b, own[i] or base .. i)
      Y[i] = m(O.pointtex("B" .. i, b, o))
      Z[i] = m(P.head(z) .. P.forms.coordinate(z, o))
    end
    w.comment(word(o, "Berührpunkte: ", "Points of contact: ") .. table.concat(Y, ", "))
    r.note = word(o, "Tangenten: ", "Tangents: ") .. table.concat(Z, word(o, " und ", " and ")) .. "."
  else
    local d = sub(a, k.c)
    r.circle = { c = along(k.c, d, k.r2 / square(d)), n = n }
    r.circle.r2 = k.r2 - square(sub(r.circle.c, k.c))
    r.cone = a
    if own[1] then r.polar = store(n, c, own[1], false) end
    r.k = k
    local z = smallcircle(w, r, { lang = o.lang })
    r.note = word(o, "Die Berührpunkte bilden einen Kreis mit Mittelpunkt ", "The points of contact form a circle with centre ") .. z .. "."
  end
  r.rows, r.why = F.closed(w)
  return r
end
R.ball = B
return B
