-- hhgym-cartesian-calc-planes.lua -- Geraden und Ebenen: festlegen, Formen, Umrechnung, Gleichungssysteme, Spuren
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local P = require('hhgym-cartesian-calc-planes')
-- Geraden und Ebenen liegen unter ihrem Namen in P.flats, Punkte und Vektoren in hhgym-cartesian-calc-objects (O).
--   P.define("line" | "plane", name, s, o)
--     Gerade:  "A,B"   "A+r*u"   "(1,2,3)+r*(2,0,1)"   in der Ebene auch "2x+y=4", "normal=n, point=A"
--     Ebene:   "A,B,C"   "g,A"   "g,h"   "A+r*u+s*v"   "2x-y+2z=6"   "normal=n, point=A"   "x1x2"
--   Objekt: { kind, name, dim, p = Stuetzvektor, D = Richtungsvektoren, letters = Parameter, form = angegebene Form,
--             n = Normalenvektor, d = rechte Seite n x = d (nicht bei Geraden im Raum) }
--   P.get(name, kind)              Objekt; Fehler, wenn es das nicht gibt;  P.floats(f) dasselbe mit Lua-Zahlen
-- Formeln:  P.formtex(f, form, o)  form = parameter | normal | coordinate | intercept | slope
-- Rechenwege wie in O: { rows =, tex =, note = Text nach der letzten Zeile }
--   P.convert(name, to, o)         o.from = Ausgangsform, o.method = "system" | "cross" fuer den Normalenvektor
--   P.test("A", name, o)           Punktprobe, .value = true | false
--   P.traces(name, o)              Spurpunkte, .points = { { name, Koordinaten }, .. }
--   P.tracelines(name, o)          Spurgeraden einer Ebene, .lines = { Namen }
--   P.system({ "E", "F" }, o)      Gleichungssystem, .matrix = erweiterte Matrix
--   P.solution(name, A, o)         Loesungsmenge eines Systems in den Koordinaten als Punkt, Gerade oder Ebene
-- o: wie in O, dazu variables = "xyz" fuer x, y, z statt x_1, x_2, x_3
local P = {}
local O = require("hhgym-cartesian-calc-objects")
local K = require("hhgym-base")
local B = require("hhgym-cas-latex")
local E = require("hhgym-cas-expression")
local L = require("hhgym-cas-linalg")
local St = require("hhgym-cas-steps")
local S = require("hhgym-cas-text")
local fail, trim, word = O.fail, S.trim, St.word
P.flats = {}
function O.forget(n) P.flats[n] = nil end

local function list(s) local r = {} for _, x in ipairs(S.splittop(s, ",")) do x = trim(x) if x ~= "" then r[#r + 1] = x end end return r end
local function zero(v) for _, x in ipairs(v) do if not E.new(x):iszero() then return false end end return true end
local function terms(v) local r = {} for i, x in ipairs(v) do r[i] = E.new(x) end return r end
local function values(v) local r = {} for i, x in ipairs(v) do x = E.new(x) r[i] = x:rational() or x end return r end
local function exact(v) for _, x in ipairs(v) do if not E.new(x):rational() then return false end end return true end
local function primitive(v) return exact(v) and terms(L.primitive(values(v))) or v end
local function parallel(u, v) return not L.independent({ values(u), values(v) }) end
local function dot(a, b) return E.new(L.dot(a, b)) end
local function unitvector(n, i) local r = {} for j = 1, n do r[j] = E.new(j == i and 1 or 0) end return r end
local coordinate = { "x", "y", "z" }

------------------------------------------------------------------------
-- Festlegen
------------------------------------------------------------------------
-- Normalenvektor zu den Richtungen D
local function normalof(D)
  local n
  if #D[1] == 2 then n = { E.new(D[1][2]), -E.new(D[1][1]) }
  else n = terms(L.cross(D[1], D[2])) end
  return primitive(n)
end
local function finish(f)
  f.dim = #f.p
  local want = f.kind == "line" and 1 or 2
  for _, u in ipairs(f.D) do
    if #u ~= f.dim then fail("Stützvektor und Richtungsvektor haben verschieden viele Koordinaten") end
    if zero(u) then fail("der Nullvektor kann kein Richtungsvektor sein") end
  end
  if want == 2 and parallel(f.D[1], f.D[2]) then fail("die Richtungsvektoren sind linear abhängig, das ist keine Ebene") end
  if #f.D == f.dim - 1 and not f.n then
    f.n = normalof(f.D)
    f.d = dot(f.n, f.p)
  end
  f.letters = f.letters or (want == 1 and { "r" } or { "r", "s" })
  return f
end
-- Punkt und Richtungen zu n x = d; Punkt auf einer Achse, wenn moeglich ganzzahlig
local function solve(f)
  local dim, best = #f.n, nil
  for i = 1, dim do
    if not f.n[i]:iszero() then
      local x = (f.d / f.n[i])
      local r = x:rational()
      local whole = r and r.d == 1
      if not best or whole and not best[3] then best = { i, x, whole } end
    end
  end
  f.p = unitvector(dim, 0)
  f.p[best[1]] = best[2]
  -- nach einer Koordinate aufloesen, am besten nach einer mit Vorfaktor 1 oder -1
  local k = P.solvefor(f)
  f.D = {}
  for i = 1, dim do
    if i ~= k then
      local u = unitvector(dim, i)
      u[k] = -f.n[i] / f.n[k]
      f.D[#f.D + 1] = exact(u) and P.clear(u) or u
    end
  end
  return f
end
function P.solvefor(f)
  local last
  for i = #f.n, 1, -1 do
    if f.n[i] == E.new(1) or f.n[i] == E.new(-1) then return i end
    if not last and not f.n[i]:iszero() then last = i end
  end
  return last
end
-- Nenner beseitigen, ohne die Richtung umzukehren
function P.clear(u)
  local w = primitive(u)
  for i, x in ipairs(u) do
    if not x:iszero() then
      local q = (w[i] / x):rational()
      if q and q.n < 0 then w = terms(L.scale(-1, w)) end
      break
    end
  end
  return w
end
local function names()                     -- x, y, z sind hier immer Koordinaten
  local N = O.scalars()
  for _, c in ipairs(coordinate) do N[c] = nil end
  return N
end
local function equation(s, dim)
  local a, b = s:match("^(.-)=(.*)$")
  local function read(w)
    w = w:gsub("x_?([123])%f[%D]", function(i) return " " .. coordinate[tonumber(i)] .. " " end)
    local t, err = E.parse(trim(w), { names = names() })
    return t or fail(err or "nicht lesbar: " .. s)
  end
  local t = read(a) - read(b)
  local null = { x = E.new(0), y = E.new(0), z = E.new(0) }
  if dim == 2 and E.has(t, "z") then fail("in der Ebene gibt es nur zwei Koordinaten: " .. s) end
  local c = E.subst(t, null)
  local n, sum = {}, c
  for i = 1, dim do
    local e = { x = null.x, y = null.y, z = null.z }
    e[coordinate[i]] = E.new(1)
    n[i] = E.subst(t, e) - c
    sum = sum + n[i] * E.var(coordinate[i])
  end
  if not E.equal(sum, t) then fail("keine lineare Gleichung: " .. s) end
  if zero(n) then fail("in der Gleichung fehlen die Koordinaten: " .. s) end
  return n, -c
end
-- Parameterform: Summanden, deren Faktor nur ein Buchstabe ist, sind Richtungen
local function parametric(s, o)
  s = s:gsub("^%s*x%s*=", "")
  local rest, D, X = {}, {}, {}
  for _, t in ipairs(O.terms(s, o)) do
    local y = E.symbols(t.f)
    if #y == 1 and (t.f == E.var(y[1]) or t.f == -E.var(y[1])) then
      D[#D + 1], X[#X + 1] = t.f == E.var(y[1]) and t.v or terms(L.scale(-1, t.v)), y[1]
    else rest[#rest + 1] = t end
  end
  if #D == 0 then return end
  if X[1] == X[2] then fail("zwei verschiedene Parameter erwartet") end
  local p = {}
  for i = 1, #D[1] do
    p[i] = E.new(0)
    for _, t in ipairs(rest) do p[i] = p[i] + t.f * t.v[i] end
  end
  return p, D, X
end
local function difference(a, b) return terms(L.sub(b, a)) end
local function build(kind, s, o)
  s = trim(S.stripbraces(s))
  local dim = kind == "plane" and 3 or 2
  local a, b = s:match("^x_?([123])x_?([123])$")
  if a and kind == "plane" then
    if a == b then fail("zwei verschiedene Achsen erwartet: " .. s) end
    local k = 6 - tonumber(a) - tonumber(b)
    return { p = unitvector(3, 0), D = { unitvector(3, tonumber(a)), unitvector(3, tonumber(b)) }, n = unitvector(3, k), d = E.new(0), form = "coordinate" }
  end
  if s:find("normal%s*=") then
    local m = K.parse(s).map
    if not m.normal or not m.point then fail("erwartet wird normal=.., point=..") end
    local f = { n = O.vector(K.stripbraces(m.normal), o), form = "normal" }
    local p = O.vector(K.stripbraces(m.point), o)
    if #p ~= #f.n or #p ~= dim then fail("Punkt und Normalenvektor brauchen " .. dim .. " Koordinaten") end
    if zero(f.n) then fail("der Nullvektor kann kein Normalenvektor sein") end
    f.d = dot(f.n, p)
    solve(f)
    f.p = p
    return f
  end
  local W = list(s)
  if #W == 1 and s:find("=") and not s:find("^%s*x%s*=%s*[%(%u]") then
    local f = { form = "coordinate" }
    f.n, f.d = equation(s, dim)
    return solve(f)
  end
  if #W == 1 then
    local p, D, X = parametric(s, o)
    if not p then fail("nicht lesbar: " .. s) end
    if #D ~= (kind == "line" and 1 or 2) then fail(kind == "line" and "eine Gerade hat genau einen Parameter" or "eine Ebene hat genau zwei Parameter") end
    return { p = p, D = D, letters = X, form = "parameter" }
  end
  local G, A = {}, {}
  for _, w in ipairs(W) do
    local f = P.flats[w]
    if f and f.kind == "line" then G[#G + 1] = f elseif f then fail(w .. " ist eine Ebene") else A[#A + 1] = O.vector(w, o) A.names = A.names or {} A.names[#A] = w end
  end
  for i = 2, #A do if #A[i] ~= #A[1] then fail("die Punkte haben verschieden viele Koordinaten") end end
  if kind == "line" then
    if #A ~= 2 or #G > 0 then fail("eine Gerade geht durch zwei Punkte: A,B") end
    if zero(difference(A[1], A[2])) then fail("die beiden Punkte fallen zusammen") end
    return { p = A[1], D = { difference(A[1], A[2]) }, form = "points", points = A }
  end
  if #A == 3 and #G == 0 then
    local u, v = difference(A[1], A[2]), difference(A[1], A[3])
    if zero(u) or zero(v) or parallel(u, v) then fail("die drei Punkte liegen auf einer Geraden") end
    return { p = A[1], D = { u, v }, form = "points", points = A }
  elseif #A == 1 and #G == 1 then
    local v = difference(G[1].p, A[1])
    if zero(v) or parallel(v, G[1].D[1]) then fail("der Punkt liegt auf der Geraden") end
    return { p = G[1].p, D = { G[1].D[1], v }, form = "parameter" }
  elseif #G == 2 and #A == 0 then
    local g, h = G[1], G[2]
    local w = difference(g.p, h.p)
    if parallel(g.D[1], h.D[1]) then
      if zero(w) or parallel(g.D[1], w) then fail("die beiden Geraden sind gleich") end
      return { p = g.p, D = { g.D[1], w }, form = "parameter" }
    end
    if not E.new(L.triple(g.D[1], h.D[1], w)):iszero() then fail("die Geraden sind windschief, sie liegen in keiner Ebene") end
    return { p = g.p, D = { g.D[1], h.D[1] }, form = "parameter" }
  end
  fail("eine Ebene wird festgelegt durch A,B,C oder g,A oder g,h, eine Parameterform oder eine Gleichung")
end
function P.store(name, f)
  if not name:find("^%a[%w_]*$") then fail("'" .. name .. "' ist kein Name") end
  if name == "O" then fail("O ist der Ursprung") end
  O.clear(name)
  f.name = name
  P.flats[name] = f
  return f
end
function P.make(kind, s, o)                -- wie P.define, aber ohne Namen und ohne es zu speichern
  local f = build(kind, s, o)
  f.kind = kind
  finish(f)
  if kind == "plane" and f.dim ~= 3 then fail("eine Ebene braucht drei Koordinaten") end
  return f
end
function P.define(kind, name, s, o) return P.store(trim(name), P.make(kind, s, o)) end
function P.get(name, kind)
  name = trim(name)
  local f = P.flats[name]
  if not f or kind and f.kind ~= kind then
    fail(kind == "plane" and "die Ebene " .. name .. " gibt es nicht" or kind and "die Gerade " .. name .. " gibt es nicht" or name .. " ist keine Gerade oder Ebene")
  end
  return f
end
function P.floats(f)
  local r = { p = O.floats(f.p), D = {} }
  for i, u in ipairs(f.D) do r.D[i] = O.floats(u) end
  if f.n then r.n, r.d = O.floats(f.n), O.floats({ f.d })[1] end
  return r
end

------------------------------------------------------------------------
-- Formeln
------------------------------------------------------------------------
local function var(i, o) return o and o.variables == "xyz" and coordinate[i] or "x_{" .. i .. "}" end
P.var = var
local function nametex(n) return O.shown[n] or (n:gsub("^(%a)_?(%w+)$", "%1_{%2}")) end
P.nametex = nametex
local function head(f) return nametex(f.name) .. "\\colon\\," end
local function left(n, o)
  local T = {}
  for i, a in ipairs(n) do T[i] = { a, var(i, o) } end
  return O.linear(T, o)
end
local function sum(p, D, X, o)
  local r = zero(p) and "" or O.columntex(p, o) .. "+"
  for i, u in ipairs(D) do r = r .. (i > 1 and "+" or "") .. X[i] .. "\\cdot " .. O.columntex(u, o) end
  return r
end
local function normaltex(p, n, o)
  return (zero(p) and "\\vec{x}" or "\\left[\\vec{x}-" .. O.columntex(p, o) .. "\\right]") .. "\\cdot " .. O.columntex(n, o) .. "=0"
end
local forms = {}
function forms.parameter(f, o) return "\\vec{x}=" .. sum(f.p, f.D, f.letters, o) end
function forms.normal(f, o) return normaltex(f.p, f.n, o) end
function forms.coordinate(f, o) return left(f.n, o) .. "=" .. O.numtex(f.d, o) end
function forms.intercept(f, o)
  if f.d:iszero() then fail("durch den Ursprung: Es gibt keine Achsenabschnittsform") end
  local T = {}
  for i, a in ipairs(f.n) do
    if not a:iszero() then
      local c = f.d / a
      local s = O.numtex(c, o)
      local minus = s:sub(1, 1) == "-"
      if minus then s = s:sub(2) end
      T[#T + 1] = (minus and "-" or #T > 0 and "+" or "") .. (s == "1" and var(i, o) or "\\frac{" .. var(i, o) .. "}{" .. s .. "}")
    end
  end
  return table.concat(T) .. "=1"
end
function forms.slope(f, o)
  if f.dim ~= 2 then fail("form=slope gibt es nur für Geraden in der Ebene") end
  if f.n[2]:iszero() then fail("die Gerade ist senkrecht, sie hat keine Steigung") end
  local m, b = -f.n[1] / f.n[2], f.d / f.n[2]
  local a = O.linear({ { m, var(1, o) } }, o)
  local c = O.numtex(b, o)
  local s
  if b:iszero() then s = a elseif m:iszero() then s = c else s = a .. (c:sub(1, 1) == "-" and "" or "+") .. c end
  return var(2, o) .. "=" .. s
end
local function given(f) return f.form == "points" and "parameter" or f.form end
local function hyper(f, form)
  if form ~= "parameter" and not f.n then fail("eine Gerade im Raum hat nur eine Parameterform") end
end
function P.formtex(f, form, o)
  if form == nil or form == "given" then form = given(f) end
  if not forms[form] then fail("form: erwartet wird parameter, normal, coordinate, intercept oder slope, nicht " .. form) end
  hyper(f, form)
  return forms[form](f, o)
end
function P.show(name, form, o)
  local f = P.get(name)
  if form == "all" then
    local T = {}
    for _, k in ipairs(f.n and { "parameter", "normal", "coordinate" } or { "parameter" }) do T[#T + 1] = (#T == 0 and head(f) or "") .. "&" .. forms[k](f, o) end
    return "\\begin{aligned}" .. table.concat(T, "\\\\") .. "\\end{aligned}"
  end
  return (o.named == false and "" or head(f)) .. P.formtex(f, form, o)
end

------------------------------------------------------------------------
-- Umrechnen
------------------------------------------------------------------------
local roman = { "I", "II", "III", "IV", "V", "VI" }
local function rom(i) return "\\mathrm{" .. (roman[i] or fail("höchstens sechs Gleichungen")) .. "}\\colon" end
P.roman = rom
local ncomp = function(i) return "n_{" .. i .. "}" end
local step = {}
-- drei (zwei) Punkte -> Parameterform
function step.points(f, w, o)
  local N = f.points.names
  local function ok(n) return O.kind(n) end
  local a = ok(N[1]) and O.nametex(N[1]) or "A"
  w.comment(word(o, "Stützvektor und Richtungsvektoren aus den Punkten:", "Position vector and direction vectors from the points:"))
  for i, u in ipairs(f.D) do
    local b = ok(N[i + 1]) and O.nametex(N[i + 1]) or ({ "B", "C" })[i]
    w.open()
    w.put("\\overrightarrow{" .. a .. b .. "}=" .. O.columntex(u, o))
  end
  w.open()
  w.put(head(f) .. forms.parameter(f, o))
end
function step.normal(f, w, o)             -- Parameterform -> Normalenform
  local n = f.n
  if f.dim == 3 and o.method == "cross" then
    local u, v = f.D[1], f.D[2]
    w.comment(word(o, "Normalenvektor mit dem Vektorprodukt:", "Normal vector with the cross product:"))
    w.open()
    local c = terms(L.cross(u, v))
    w.put("\\vec{n}=" .. O.columntex(u, o) .. "\\times " .. O.columntex(v, o) .. "=" .. O.columntex(c, o))
    local same = true
    for i = 1, 3 do same = same and c[i] == n[i] end
    if not same then
      w.comment(word(o, "Einfacher rechnet man mit einem Vielfachen:", "A multiple is easier to work with:"))
      w.open()
      w.put("\\vec{n}=" .. O.columntex(n, o))
    end
  else
    w.comment(f.dim == 2 and word(o, "Der Normalenvektor ist orthogonal zum Richtungsvektor:", "The normal vector is orthogonal to the direction vector:")
      or word(o, "Der Normalenvektor ist orthogonal zu beiden Richtungsvektoren:", "The normal vector is orthogonal to both direction vectors:"))
    for i, u in ipairs(f.D) do
      local T = {}
      for j, x in ipairs(u) do T[j] = { x, ncomp(j) } end
      if i == 1 then w.open() end
      w.put(O.linear(T, o) .. "=0", nil, #f.D > 1 and rom(i) or nil)
    end
    local k
    for i = #n, 1, -1 do if not n[i]:iszero() then k = i break end end
    w.comment(word(o, "Eine Lösung genügt, zum Beispiel mit $", "One solution is enough, for example with $") .. ncomp(k) .. "=" .. O.numtex(n[k], o) .. "$:")
    w.open()
    w.put("\\vec{n}=" .. O.columntex(n, o))
  end
  w.comment(word(o, "Normalenform mit dem Stützvektor:", "Normal form with the position vector:"))
  w.open()
  w.put(head(f) .. forms.normal(f, o))
end
function step.coordinate(f, w, o)         -- Normalenform -> Koordinatenform
  w.comment(word(o, "Ausmultiplizieren:", "Expand:"))
  local T = {}
  for i, a in ipairs(f.n) do T[i] = O.guard(O.numtex(f.p[i], o)) .. "\\cdot " .. O.guard(O.numtex(a, o)) end
  w.open()
  w.put(O.columntex({ E.var("x"), E.var("y"), f.dim == 3 and E.var("z") or nil }, o):gsub("%f[%a][xyz]%f[%A]", function(c) return var(c == "x" and 1 or c == "y" and 2 or 3, o) end)
    .. "\\cdot " .. O.columntex(f.n, o) .. "=" .. table.concat(T, "+"))
  w.put(head(f) .. forms.coordinate(f, o))
end
function step.read(f, w, o)               -- Koordinatenform -> Normalenform
  w.comment(word(o, "Die Vorfaktoren sind die Koordinaten des Normalenvektors:", "The coefficients are the coordinates of the normal vector:"))
  w.open()
  w.put("\\vec{n}=" .. O.columntex(f.n, o))
  w.comment(word(o, "Ein Punkt, der die Gleichung erfüllt:", "A point that satisfies the equation:"))
  w.open()
  w.put("\\vec{p}=" .. O.columntex(f.p, o))
  w.open()
  w.put(head(f) .. forms.normal(f, o))
end
-- Koordinatenform -> Parameterform; liefert die Gerade oder Ebene mit dem neuen Stuetzvektor
function step.parameter(f, w, o)
  local k = P.solvefor(f)
  local X, T, j = {}, {}, 0
  for i = 1, f.dim do
    if i ~= k then
      j = j + 1
      X[i] = f.letters[j]
      T[#T + 1] = var(i, o) .. "=" .. X[i]
    end
  end
  w.comment(word(o, "Parameter wählen und nach $", "Choose parameters and solve for $") .. var(k, o) .. word(o, "$ auflösen: $", "$: $") .. table.concat(T, ",\\;") .. "$")
  local p, D, R = unitvector(f.dim, 0), {}, E.new(0)
  p[k] = f.d / f.n[k]
  R = p[k]
  local V, N = {}, {}
  for i = 1, f.dim do
    if i ~= k then
      local u = unitvector(f.dim, i)
      u[k] = -f.n[i] / f.n[k]
      D[#D + 1], N[#N + 1] = u, X[i]
      R = R + u[k] * E.var(X[i])
      V[i] = E.var(X[i])
    end
  end
  V[k] = R
  w.open()
  w.put(var(k, o) .. "=" .. O.numtex(R, o))
  w.comment(word(o, "Als Vektoren geschrieben:", "Written with vectors:"))
  w.open()
  w.put(head(f) .. "\\vec{x}=" .. O.columntex(V, o) .. "=" .. sum(p, D, N, o))
  local better, U = false, {}
  for i, u in ipairs(D) do
    U[i] = exact(u) and P.clear(u) or u
    for m = 1, #u do if not (U[i][m] == u[m]) then better = true end end
  end
  if better then
    w.comment(word(o, "Richtungsvektoren darf man vervielfachen:", "Direction vectors may be multiplied:"))
    w.open()
    w.put(head(f) .. "\\vec{x}=" .. sum(p, U, N, o))
  end
  return "\\vec{x}=" .. sum(p, U, N, o)
end
function step.intercept(f, w, o)
  forms.intercept(f, o)
  if f.d == E.new(1) then return end
  local last = w.L[#w.L]
  if last then last.note = "{:}\\," .. O.guard(O.numtex(f.d, o)) end
  w.put(head(f) .. forms.intercept(f, o))
end
function step.slope(f, w, o)
  local s = forms.slope(f, o)
  w.put(head(f) .. s)
end
local routes = {
  parameter = { normal = { "normal" }, coordinate = { "normal", "coordinate" }, intercept = { "normal", "coordinate", "intercept" }, slope = { "normal", "coordinate", "slope" }, parameter = {} },
  normal = { normal = {}, coordinate = { "coordinate" }, intercept = { "coordinate", "intercept" }, slope = { "coordinate", "slope" }, parameter = { "coordinate", "parameter" } },
  coordinate = { normal = { "read" }, coordinate = {}, intercept = { "intercept" }, slope = { "slope" }, parameter = { "parameter" } },
}
function P.convert(name, to, o)
  o = o or {}
  local f = P.get(name)
  local from = o.from or given(f)
  to = to or (from == "coordinate" and "parameter" or "coordinate")
  if o.method and o.method ~= "cross" and o.method ~= "system" then fail("method: erwartet wird system oder cross") end
  if not routes[from] then fail("from: erwartet wird parameter, normal oder coordinate, nicht " .. from) end
  if not forms[to] then fail("to: erwartet wird parameter, normal, coordinate, intercept oder slope, nicht " .. to) end
  hyper(f, to)
  hyper(f, from)
  P.formtex(f, to, o)
  local w = St.lines()
  local tex
  if f.form == "points" and from == "parameter" then step.points(f, w, o)
  else w.put(head(f) .. forms[from](f, o)) end
  for _, s in ipairs(routes[from][to]) do tex = step[s](f, w, o) end
  local rows = w.rows()
  rows.pending = nil
  return { rows = rows, whole = head(f), tex = head(f) .. (type(tex) == "string" and tex or forms[to](f, o)), name = nametex(f.name) }
end

------------------------------------------------------------------------
-- Punktprobe
------------------------------------------------------------------------
local function eqtext(o, a, yes, b) return "$" .. a .. (yes and "\\in " or "\\notin ") .. b .. "$" end
function P.test(point, name, o)
  o = o or {}
  local f = P.get(name)
  local a = O.vector(point, o)
  if #a ~= f.dim then fail("Punkt und Gerade oder Ebene haben verschieden viele Koordinaten") end
  local pt = O.kind(trim(point)) and O.nametex(trim(point)) or O.pointtex(nil, a, o)
  local w = St.lines()
  local yes, note
  if f.n and not (f.kind == "line" and given(f) == "parameter") then
    w.put(head(f) .. forms.coordinate(f, o))
    w.comment(word(o, "Koordinaten von $", "Insert the coordinates of $") .. pt .. word(o, "$ einsetzen:", "$:"))
    local T, s = {}, dot(f.n, a)
    for i, c in ipairs(f.n) do
      if not c:iszero() then
        local n = O.numtex(c, o)
        local x = O.guard(O.numtex(a[i], o))
        local t = n == "1" and x or n == "-1" and "-" .. x or (n:find(".[+-]") and O.guard(n) or n) .. "\\cdot " .. x
        T[#T + 1] = (#T > 0 and t:sub(1, 1) ~= "-" and "+" or "") .. t
      end
    end
    w.open()
    w.put(table.concat(T) .. "=" .. O.numtex(s, o))
    yes = s == f.d
    note = word(o, "Rechts steht $", "The right-hand side is $") .. O.numtex(f.d, o) .. "$, " .. word(o, "also gilt ", "hence ") .. eqtext(o, pt, yes, nametex(f.name)) .. "."
  else
    local D = {}
    for i, u in ipairs(f.D) do D[i] = values(u) end
    local A = O.system(terms(L.sub(a, f.p)), f.D)
    local R = L.system(A, #f.D)
    yes = R.kind ~= "none"
    w.put(sum(f.p, f.D, f.letters, o) .. "=" .. O.columntex(a, o))
    if #f.D == 1 then
      w.comment(word(o, "Jede Koordinate ergibt eine Gleichung für $", "Every coordinate gives an equation for $") .. f.letters[1] .. "$:")
      for i = 1, f.dim do
        local u, x = f.D[1][i], a[i] - f.p[i]
        w.put(O.numtex(f.p[i] + u * E.var(f.letters[1]), o) .. "=" .. O.numtex(a[i], o), nil, rom(i))
        if u:iszero() then w.remark(x:iszero() and word(o, "\\text{wahr}", "\\text{true}") or word(o, "\\text{falsch}", "\\text{false}"))
        elseif not (u == E.new(1) and f.p[i]:iszero()) then w.remark(f.letters[1] .. "=" .. O.numtex(x / u, o)) end
      end
      note = yes and word(o, "Alle Gleichungen passen zusammen, also gilt ", "All equations agree, hence ") or word(o, "Die Gleichungen widersprechen sich, also gilt ", "The equations contradict each other, hence ")
      note = note .. eqtext(o, pt, yes, nametex(f.name)) .. "."
    end
  end
  local rows = w.rows()
  rows.pending = nil
  local why
  if f.n and not (f.kind == "line" and given(f) == "parameter") then why = word(o, "Rechts steht $", "The right-hand side is $") .. O.numtex(f.d, o) .. "$."
  else why = yes and word(o, "Alle Gleichungen passen zusammen.", "All equations agree.") or word(o, "Die Gleichungen widersprechen sich.", "The equations contradict each other.") end
  return { rows = rows, why = why, value = yes, tex = pt .. (yes and "\\in " or "\\notin ") .. nametex(f.name), note = note }
end

------------------------------------------------------------------------
-- Spurpunkte und Spurgeraden
------------------------------------------------------------------------
local function store(n, v) O.set(n, v, "point") end
function P.tracepoints(f)                 -- { { Name, Koordinaten, Achse oder fehlende Koordinate }, .. }
  local R = {}
  if f.n then
    for i, c in ipairs(f.n) do
      if not c:iszero() then
        local p = unitvector(f.dim, i)
        p[i] = f.d / c
        R[#R + 1] = { "S" .. i, p, i }
      end
    end
  else
    for k = 3, 1, -1 do
      local u = f.D[1][k]
      if not u:iszero() then
        local r = -f.p[k] / u
        local n = ({ "23", "13", "12" })[k]
        R[#R + 1] = { "S" .. n, terms(L.add(f.p, L.scale(r, f.D[1]))), k, r }
      end
    end
  end
  return R
end
function P.traces(name, o)
  o = o or {}
  local f = P.get(name)
  local R = P.tracepoints(f)
  local own = o.names and S.splittop(S.stripbraces(o.names), ",") or {}
  local w = St.lines()
  local T, by = {}, {}
  for i, t in ipairs(R) do t[1] = own[i] and trim(own[i]) or t[1] by[t[3]] = t end
  if f.n then
    w.put(head(f) .. forms.coordinate(f, o))
    if f.d:iszero() then w.comment(word(o, "Alle Achsen werden im Ursprung geschnitten oder liegen in $", "All axes are met at the origin or lie in $") .. nametex(f.name) .. "$.") end
    for i, c in ipairs(f.n) do
      local Z = {}
      for j = 1, f.dim do if j ~= i then Z[#Z + 1] = var(j, o) end end
      local ax = "$" .. var(i, o) .. word(o, "$-Achse, ", "$ axis, ") .. "$" .. table.concat(Z, "=") .. "=0$: "
      if c:iszero() then
        w.comment(ax .. (f.d:iszero() and word(o, "Die Achse liegt ganz in $", "the axis lies in $") or word(o, "kein Schnittpunkt, die Achse ist parallel zu $", "no intersection, the axis is parallel to $")) .. nametex(f.name) .. "$.")
      else
        w.comment(ax)
        w.open()
        w.put(O.linear({ { c, var(i, o) } }, o) .. "=" .. O.numtex(f.d, o))
        w.put(var(i, o) .. "=" .. O.numtex(by[i][2][i], o))
        w.remark(O.pointtex(by[i][1], by[i][2], o))
      end
    end
  else
    w.put(head(f) .. forms.parameter(f, o))
    for k = 3, 1, -1 do
      local Z = {}
      for j = 1, 3 do if j ~= k then Z[#Z + 1] = var(j, o) end end
      local pl = "$" .. table.concat(Z) .. word(o, "$-Ebene, $", "$ plane, $") .. var(k, o) .. "=0$: "
      if not by[k] then
        w.comment(pl .. (f.p[k]:iszero() and word(o, "Die Gerade liegt in dieser Ebene.", "the line lies in this plane.") or word(o, "kein Spurpunkt, die Gerade ist parallel zur Ebene.", "no trace point, the line is parallel to the plane.")))
      else
        w.comment(pl)
        w.open()
        w.put(O.numtex(f.p[k] + f.D[1][k] * E.var(f.letters[1]), o) .. "=0")
        w.put(f.letters[1] .. "=" .. O.numtex(by[k][4], o))
        w.remark(O.pointtex(by[k][1], by[k][2], o))
      end
    end
  end
  for i, t in ipairs(R) do store(t[1], t[2]) T[i] = O.pointtex(t[1], t[2], o) end
  local rows = w.rows()
  local note = rows.pending and rows.pending[1]
  rows.pending = nil
  return { rows = rows, points = R, note = note, tex = #T > 0 and table.concat(T, ",\\;") or nil, message = word(o, "keine Spurpunkte", "no trace points") }
end
function P.tracelines(name, o)
  o = o or {}
  local f = P.get(name, "plane")
  local w = St.lines()
  w.put(head(f) .. forms.coordinate(f, o))
  local T, N = {}, {}
  for k = 3, 1, -1 do
    local I = {}
    for j = 1, 3 do if j ~= k then I[#I + 1] = j end end
    local id = "s" .. I[1] .. I[2]
    local n = { f.n[1], f.n[2], f.n[3] }
    n[k] = E.new(0)
    local pl = "$" .. var(I[1], o) .. var(I[2], o) .. word(o, "$-Ebene, $", "$ plane, $") .. var(k, o) .. "=0$: "
    if zero(n) then
      w.comment(pl .. (f.d:iszero() and word(o, "Das ist die Ebene selbst.", "this is the plane itself.") or word(o, "keine Spurgerade, die Ebenen sind parallel.", "no trace line, the planes are parallel.")))
    else
      local e = unitvector(3, k)
      e[4] = E.new(0)
      local g = P.fromsystem({ values({ f.n[1], f.n[2], f.n[3], f.d }), values(e) })
      g.kind = "line"
      P.store(id, finish(g))
      N[#N + 1] = id
      w.comment(pl)
      w.open()
      w.put(nametex(id) .. "\\colon\\," .. left(n, o) .. "=" .. O.numtex(f.d, o))
      T[#T + 1] = head(g) .. forms.parameter(g, o)
      w.open()
      w.put(T[#T])
    end
  end
  local rows = w.rows()
  local note = rows.pending and rows.pending[1]
  rows.pending = nil
  return { rows = rows, lines = N, note = note, tex = table.concat(T, ",\\quad ") }
end

------------------------------------------------------------------------
-- Gleichungssysteme
------------------------------------------------------------------------
function P.system(N, o)
  o = o or {}
  local F, line = {}, 0
  for i, n in ipairs(N) do F[i] = P.get(n) if not F[i].n or F[i].kind == "line" and given(F[i]) == "parameter" then line = line + 1 end end
  if #F == 0 then fail("hier fehlen Geraden oder Ebenen") end
  for i = 2, #F do if F[i].dim ~= F[1].dim then fail("die Objekte haben verschieden viele Koordinaten") end end
  local w, A = St.lines(), {}
  if line == 0 then
    for i, f in ipairs(F) do
      w.put(forms.coordinate(f, o), nil, rom(i))
      A[i] = {}
      for j, c in ipairs(f.n) do A[i][j] = c end
      A[i][f.dim + 1] = f.d
      A[i] = values(A[i])
    end
  elseif line == 2 and #F == 2 then
    local g, h = F[1], F[2]
    local a, b = g.letters[1], h.letters[1]
    if a == b then for _, x in ipairs { "s", "t", "r" } do if x ~= a then b = x break end end end
    w.put(sum(g.p, g.D, { a }, o) .. "=" .. sum(h.p, h.D, { b }, o))
    A = O.system(terms(L.sub(h.p, g.p)), { g.D[1], terms(L.scale(-1, h.D[1])) })
    for i, r in ipairs(A) do
      if i == 1 then w.comment(word(o, "Gleichungssystem:", "System of equations:")) end
      w.put(O.linear({ { r[1], a }, { r[2], b } }, o) .. "=" .. O.numtex(r[3], o), nil, rom(i))
    end
  elseif line == 1 and #F == 2 then
    local g, f = F[1], F[2]
    if f.kind == "line" and not (f.n and given(f) ~= "parameter") or g.kind == "plane" or g.n and given(g) ~= "parameter" then g, f = f, g end
    w.put(head(f) .. forms.coordinate(f, o))
    w.comment(word(o, "Koordinaten von $", "Insert the coordinates of $") .. nametex(g.name) .. word(o, "$ einsetzen:", "$:"))
    local T, x = {}, E.new(0)
    for i, c in ipairs(f.n) do
      local t = g.p[i] + g.D[1][i] * E.var(g.letters[1])
      x = x + c * t
      T[i] = { c, "\\left(" .. O.numtex(t, o) .. "\\right)" }
    end
    w.open()
    w.put(O.linear(T, o) .. "=" .. O.numtex(f.d, o))
    local a, b = dot(f.n, g.D[1]), f.d - dot(f.n, g.p)
    w.put(O.linear({ { a, g.letters[1] } }, o) .. "=" .. O.numtex(b, o))
    A = { values { a, b } }
  else fail("ein Gleichungssystem gibt es aus Ebenen, aus zwei Geraden oder aus einer Geraden und einer Ebene") end
  local rows = w.rows()
  rows.pending = nil
  return { rows = rows, matrix = A, tex = St.tex(rows, true) }
end
-- Loesungsmenge eines Systems in den Koordinaten: { p =, D = } oder nil
function P.fromsystem(A)
  local R = L.system(A)
  if R.kind == "none" then return nil end
  local D = {}
  for i, u in ipairs(R.basis or {}) do D[i] = P.clear(terms(u)) end
  return { p = terms(R.x), D = D, form = "parameter" }
end
function P.solution(name, A, o)
  o = o or {}
  name = trim(name)
  local dim = #A[1] - 1
  if dim ~= 2 and dim ~= 3 then fail("das System braucht zwei oder drei Unbekannte, die Koordinaten") end
  local f = P.fromsystem(A)
  if not f then return { kind = "none", tex = "\\varnothing", message = word(o, "keine Lösung", "no solution") } end
  if #f.D == 0 then
    O.set(name, f.p, "point")
    return { kind = "point", tex = O.pointtex(name, f.p, o) }
  end
  if #f.D == dim then return { kind = "all", tex = "\\mathbb{R}^{" .. dim .. "}" } end
  f.kind = #f.D == 1 and "line" or "plane"
  finish(f)
  P.store(name, f)
  return { kind = f.kind, tex = head(f) .. forms.parameter(f, o) }
end
-- fuer die weiteren Bibliotheken
P.solve, P.zero, P.left, P.sum, P.head, P.forms, P.finish, P.given, P.parallel, P.dot, P.primitive = solve, zero, left, sum, head, forms, finish, given, parallel, dot, primitive
return P
