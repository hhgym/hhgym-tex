-- hhgym-cartesian-calc-construct.lua -- Punkte, Vektoren, Geraden, Ebenen, Kreise und Kugeln konstruieren
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local T = require('hhgym-cartesian-calc-construct')
-- Jede Konstruktion heisst  T.<ziel>(art, wert, objekte, o)  und liefert Koordinaten bzw. Objekte ohne Namen;
--   T.define(ziel, namen, optionen, objekte)  liest die Optionen "art=wert, .." und legt das Ergebnis unter den Namen fest.
--   ziel: "point" | "vector" | "line" | "plane" | "sphere" | "circle"
-- Objekte: Namen, Koordinaten (1,2,3), die Achsen x1 x2 x3, die Koordinatenebenen x1x2 x2x3 x1x3,
--   (A,B) die Gerade AB, (A,B,C) die Ebene ABC, eine Gleichung 2x+y-z=3.
--   T.names(L, f)       setzt fuer namenlose Objekte voruebergehend Namen ein und ruft f(N) auf
--   T.map(art, wert, ziel, o)   Abbildung v -> v' (translation, reflection, rotation, scale, projection, foot)
--   T.moved(name, f)    Objekt unter der Abbildung f: { p, D, .. } Gerade, Ebene, Kugel oder Koordinaten eines Punkts
--   T.circles           Kreise im Raum { name, c, r2, n }
-- Alles ist genau; bei Winkeln gilt das fuer Vielfache von 30 und 45 Grad, andere werden auf 12 Stellen gerundet.
local T = { circles = {} }
local O = require("hhgym-cartesian-calc-objects")
local P = require("hhgym-cartesian-calc-planes")
local R = require("hhgym-cartesian-calc-positions")
local M = require("hhgym-cartesian-calc-metric")
local B = require("hhgym-cartesian-calc-spheres")
local E = require("hhgym-cas-expression")
local L = require("hhgym-cas-linalg")
local S = require("hhgym-cas-text")
local K = require("hhgym-base")
local fail, trim, dot = O.fail, S.trim, P.dot

local forget = O.forget
function O.forget(n) forget(n) T.circles[n] = nil end
local function terms(v) local r = {} for i, x in ipairs(v) do r[i] = E.new(x) end return r end
local function add(a, b) return terms(L.add(a, b)) end
local function sub(a, b) return terms(L.sub(a, b)) end
local function scale(t, v) return terms(L.scale(t, v)) end
local function along(p, u, t) return add(p, scale(t, u)) end
local function cross(a, b) return terms(L.cross(a, b)) end
local function root(x) return E.apply("sqrt", E.new(x)) end
local function square(v) return dot(v, v) end
local function num(x) return E.value(E.new(x)) end
local function sign(x) local v = num(x) return math.abs(v) < 1e-9 and 0 or v > 0 and 1 or -1 end
local function zero(v) for _, x in ipairs(v) do if sign(x) ~= 0 then return false end end return true end
local function list(s) local r = {} for _, x in ipairs(S.splittop(s, ",")) do x = trim(x) if x ~= "" then r[#r + 1] = x end end return r end
T.terms, T.add, T.sub, T.scale, T.along, T.cross, T.root, T.square, T.sign, T.zero, T.list, T.num = terms, add, sub, scale, along, cross, root, square, sign, zero, list, num
local function solve(A)                    -- eindeutige Loesung eines Systems, sonst nil
  for _, z in ipairs(A) do for i, x in ipairs(z) do x = E.new(x) z[i] = x:rational() or x end end
  local X = L.system(A)
  return X.kind == "unique" and terms(X.x) or nil
end
T.solve = solve
local function read(s)                     -- Zahl
  local t, err = E.parse(trim(K.stripbraces(tostring(s))), { names = O.scalars() })
  if not t then fail(err or "nicht lesbar: " .. s) end
  local y = E.symbols(t)
  if #y > 0 then fail("hier muss eine Zahl stehen: " .. s) end
  return t
end
T.read = read
-- Kosinus und Sinus eines Winkels in Grad
local function trig(w)
  local g = num(w)
  local function exact(d)
    d = (d % 360 + 360) % 360
    local s = 1
    if d > 180 then d = 360 - d end
    if d > 90 then s, d = -s, 180 - d end
    local v = ({ [0] = E.new(1), [30] = root(3) / 2, [45] = root(2) / 2, [60] = E.new(1) / 2, [90] = E.new(0) })[d]
    return v and v * s
  end
  local d = math.floor(g + 0.5)
  if math.abs(g - d) < 1e-9 then
    local c, s = exact(d), exact(d - 90)
    if c and s then return c, s end
  end
  local a = math.rad(g)
  return E.parse(("%.12f"):format(math.cos(a))), E.parse(("%.12f"):format(math.sin(a)))
end
T.trig = trig

------------------------------------------------------------------------
-- Objekte
------------------------------------------------------------------------
local function ispoint(x) return x == "O" or O.kind(x) == "point" and not P.flats[x] and not B.balls[x] end
-- Punkte (A,B,C) in Klammern, sonst nil
function T.group(w)
  local s = w:match("^(%b())$")
  if not s then return end
  local N = list(s:sub(2, -2))
  if #N < 2 then return end
  for _, x in ipairs(N) do if not ispoint(x) and not x:find("^%b()$") then return end end
  return N
end
local function nameless(w)
  local axis = w:match("^x_?([123])$")
  if axis then
    local e = { "0", "0", "0" } e[tonumber(axis)] = "1"
    return P.make("line", "(0,0,0)+r*(" .. table.concat(e, ",") .. ")")
  end
  if w:find("^x_?[123]x_?[123]$") then return P.make("plane", w) end
  local N = T.group(w)
  if N then
    if #N == 2 then return P.make("line", table.concat(N, ",")) end
    if #N == 3 then return P.make("plane", table.concat(N, ",")) end
    return
  end
  if w:find("=") and not w:find("%^") then return P.make("plane", w) end
end
-- (A,B), (A,B,C), x1, x1x2 auch dort, wo gezeichnet und gerechnet wird
local get = P.get
function P.get(n, kind, ...)
  local w = type(n) == "string" and trim(n)
  if w and not P.flats[w] and not B.balls[w] and not O.kind(w) then
    local ok, g = pcall(nameless, w)
    if ok and g and (not kind or g.kind == kind) then
      local N = T.group(w)
      g.name = N and table.concat(N):find("^%a[%w_]*$") and table.concat(N) or w:gsub("[^%w]", "")
      if N then O.shown[g.name] = g.name end
      if w:find("^x_?%d") then O.shown[g.name] = g.name:gsub("x(%d)", "x_{%1}") end
      return g
    end
  end
  return get(n, kind, ...)
end
local count = 0
function T.names(Q, f)
  local N, new = {}, {}
  for i, w in ipairs(Q) do
    w = type(w) == "table" and w or trim(w)
    N[i] = w
    if type(w) == "string" and not P.flats[w] and not B.balls[w] and not O.kind(w) then
      local ok, g = pcall(nameless, w)
      if not ok then error(g, 0) end
      if g then
        count = count + 1
        local n = "cartq" .. count
        g.name, P.flats[n] = n, g
        N[i], new[n] = n, w
      end
    end
  end
  local r = table.pack(pcall(f, N))
  for n in pairs(new) do P.flats[n] = nil end
  if r[1] then return table.unpack(r, 2, r.n) end
  local e = r[2]
  if type(e) == "table" then for n, w in pairs(new) do e[1] = tostring(e[1]):gsub(n .. "%f[%D]", (w:gsub("%%", "%%%%"))) end end
  error(e, 0)
end
local function closed(v) for _, x in ipairs(v) do local y = E.symbols(E.new(x)) if #y > 0 then fail("hier steht der Parameter " .. y[1] .. ": zuerst einen Wert festlegen") end end return v end
local function point(w)
  if type(w) == "table" then return w end
  if P.flats[w] or B.balls[w] or T.circles[w] then fail(w .. " ist kein Punkt") end
  return closed(O.vector(w))
end
local function flat(w, kind)
  local f = P.flats[w]
  if not f or kind and f.kind ~= kind then fail(w .. " ist keine " .. (kind == "line" and "Gerade" or kind == "plane" and "Ebene" or "Gerade oder Ebene")) end
  closed(f.p) for _, u in ipairs(f.D) do closed(u) end
  return f
end
T.point, T.flat, T.ispoint, T.closed = point, flat, ispoint, closed
local function points(N, from, to, what)
  if #N < from or to and #N > to then fail(what) end
  local V = {}
  for i, w in ipairs(N) do V[i] = point(w) if #V[i] ~= #V[1] then fail("die Punkte haben verschieden viele Koordinaten") end end
  return V
end
T.points = points
local function lift(u) return #u == 3 and u or { u[1], u[2], E.new(0) } end
local function normal(A, B_, C_) return cross(lift(sub(B_, A)), lift(sub(C_, A))) end
T.normal = normal
-- Normale nach oben (oder nach rechts, nach vorn)
local function upward(n) for _, i in ipairs { 3, 2, 1 } do local s = sign(n[i]) if s ~= 0 then return s > 0 and n or scale(-1, n) end end return n end
T.upward = upward

------------------------------------------------------------------------
-- Abbildungen
------------------------------------------------------------------------
local maps = {}
T.maps = maps
function maps.translation(_, w)
  local u = closed(O.vector(w))
  return function(v) return add(v, u) end
end
function maps.reflection(_, w)
  if P.flats[w] then local f = flat(w) return function(v) return sub(scale(2, (M.onto(v, f))), v) end end
  local z = point(w)
  return function(v) return sub(scale(2, z), v) end
end
function maps.scale(k, w)
  local z = point(w)
  k = read(k)
  if sign(k) == 0 then fail("scale: der Faktor darf nicht 0 sein") end
  return function(v) return along(z, sub(v, z), k) end, k
end
function maps.rotation(a, w)
  if a == true or not a then fail("rotation braucht einen Winkel in Grad: rotation=60") end
  local c, s = trig(read(a))
  if not P.flats[w] then
    local z = point(w)
    if #z == 3 then fail("im Raum wird um eine Gerade gedreht: " .. w .. " ist ein Punkt") end
    return function(v) local d = sub(v, z) return add(z, { c * d[1] - s * d[2], s * d[1] + c * d[2] }) end
  end
  local g = flat(w, "line")
  if g.dim ~= 3 then fail("in der Ebene wird um einen Punkt gedreht") end
  local u = g.D[1]
  local l = root(square(u))
  return function(v)
    local f = M.onto(v, g)
    local d = sub(v, f)
    return add(f, add(scale(c, d), scale(s / l, cross(u, d))))
  end
end
function maps.foot(_, w) local f = flat(w) return function(v) return (M.onto(v, f)) end end
-- parallel in Richtung direction oder vom Punkt center aus, sonst senkrecht
function maps.projection(_, w, o)
  local f = flat(w)
  if not (o and (o.direction or o.center)) then return maps.foot(_, w) end
  if not f.n then fail("schräg und zentral wird auf eine Ebene projiziert") end
  if o.direction then
    local u
    local d = trim(K.stripbraces(o.direction))
    if P.flats[d] then u = flat(d, "line").D[1] else u = closed(O.vector(d)) end
    local q = dot(f.n, u)
    if sign(q) == 0 then fail("die Projektionsrichtung ist parallel zur Bildebene") end
    return function(v) return along(v, u, (f.d - dot(f.n, v)) / q) end
  end
  local z = point(trim(K.stripbraces(o.center)))
  local a = f.d - dot(f.n, z)
  if sign(a) == 0 then fail("das Zentrum liegt in der Bildebene") end
  return function(v)
    local q = dot(f.n, sub(v, z))
    if sign(q) == 0 then fail("ein Projektionsstrahl ist parallel zur Bildebene") end
    return along(z, sub(v, z), a / q)
  end
end
function T.map(kind, value, w, o) return maps[kind](value, w, o) end
function T.movedflat(f, F)
  local p = F(f.p)
  local D = {}
  for i, u in ipairs(f.D) do D[i] = sub(F(add(f.p, u)), p) if zero(D[i]) then fail("das Bild ist ein Punkt, keine Gerade") end end
  if #D == 2 and P.parallel(D[1], D[2]) then fail("das Bild ist eine Gerade, keine Ebene") end
  return P.finish { kind = f.kind, p = p, D = D, letters = f.letters }
end
-- alle Objekte bis auf das letzte werden abgebildet
local function mapped(kind, value, N, o)
  if #N < 2 then fail(kind .. ": erwartet werden die Objekte und dahinter Spiegel, Achse, Zentrum oder Vektor") end
  local F, k = T.map(kind, value, N[#N], o)
  local Q = {}
  for i = 1, #N - 1 do Q[i] = N[i] end
  return F, Q, k
end
T.mapped = mapped

------------------------------------------------------------------------
-- Punkte
------------------------------------------------------------------------
local pt = {}
local function mean(V) local s = V[1] for i = 2, #V do s = add(s, V[i]) end return scale(E.new(1) / #V, s) end
local function weighted(V, W)
  local s, q
  for i, v in ipairs(V) do s = s and add(s, scale(W[i], v)) or scale(W[i], v) q = q and q + W[i] or E.new(W[i]) end
  return scale(E.new(1) / q, s)
end
T.mean, T.weighted = mean, weighted
local function apart(A, B_, C_) local n = normal(A, B_, C_) if zero(n) then fail("die Punkte liegen auf einer Geraden") end return n end
local function flatpoints(V)               -- liegen alle Punkte in einer Ebene?
  if #V[1] == 2 then return true end
  local n
  for i = 3, #V do
    n = normal(V[1], V[2], V[i])
    if not zero(n) then break end
  end
  for _, v in ipairs(V) do if sign(dot(n, sub(v, V[1]))) ~= 0 then return false end end
  return true
end
T.flatpoints = flatpoints
function T.areacentroid(V)                 -- Schwerpunkt der Flaeche eines ebenen Vielecks
  local n
  for i = 3, #V do local x = normal(V[1], V[i - 1], V[i]) n = n and add(n, x) or x end
  if zero(n) then fail("das Vieleck hat keine Fläche") end
  local Q, W = {}, {}
  for i = 3, #V do Q[#Q + 1], W[#W + 1] = mean { V[1], V[i - 1], V[i] }, dot(normal(V[1], V[i - 1], V[i]), n) end
  return weighted(Q, W)
end
function pt.midpoint(_, N) local V = points(N, 2, 2, "midpoint: zwei Punkte erwartet") return { mean(V) } end
function pt.ratio(k, N)
  local V = points(N, 2, 2, "ratio: zwei Punkte erwartet")
  if not k or k == true then fail("ratio braucht einen Wert: ratio=1/3 oder ratio=1:2") end
  local a, b = tostring(k):match("^{?%s*(.-)%s*:%s*(.-)%s*}?$")
  local t
  if a then a, b = read(a), read(b) if sign(a + b) == 0 then fail("ratio: diesen Teilpunkt gibt es nicht") end t = a / (a + b) else t = read(k) end
  return { along(V[1], sub(V[2], V[1]), t) }
end
function pt.centroid(_, N)
  local V = points(N, 2, nil, "centroid: mindestens zwei Punkte erwartet")
  if #V > 3 and flatpoints(V) then return { T.areacentroid(V) } end
  return { mean(V) }
end
local function circum(V)
  local a, b = sub(V[2], V[1]), sub(V[3], V[1])
  apart(V[1], V[2], V[3])
  local x = solve { { square(a), dot(a, b), square(a) / 2 }, { dot(a, b), square(b), square(b) / 2 } }
  return add(V[1], add(scale(x[1], a), scale(x[2], b)))
end
function pt.circumcenter(_, N)
  local V = points(N, 3, 4, "circumcenter: drei oder vier Punkte erwartet")
  return { #V == 3 and circum(V) or B.around(V).c }
end
function pt.orthocenter(_, N)
  local V = points(N, 3, 3, "orthocenter: drei Punkte erwartet")
  return { sub(add(add(V[1], V[2]), V[3]), scale(2, circum(V))) }
end
local function dist(a, b) return root(square(sub(a, b))) end
function pt.incenter(_, N)
  local V = points(N, 3, 4, "incenter: drei oder vier Punkte erwartet")
  local W = {}
  if #V == 3 then
    apart(V[1], V[2], V[3])
    W = { dist(V[2], V[3]), dist(V[1], V[3]), dist(V[1], V[2]) }
  else
    if flatpoints(V) then fail("die vier Punkte liegen in einer Ebene") end
    for i = 1, 4 do                        -- Gewicht: Flaeche gegenueber der Ecke
      local Q = {}
      for j = 1, 4 do if j ~= i then Q[#Q + 1] = V[j] end end
      W[i] = root(square(normal(Q[1], Q[2], Q[3])))
    end
  end
  return { weighted(V, W) }
end
function pt.parallelogram(_, N)
  local V = points(N, 3, 3, "parallelogram: drei Ecken A,B,C erwartet, gesucht ist D")
  return { add(sub(V[1], V[2]), V[3]) }
end
function pt.apex(h, N)
  local V = points(N, 3, nil, "apex: mindestens drei Ecken der Grundfläche erwartet")
  if #V[1] ~= 3 then fail("apex gehört in den Raum") end
  if not flatpoints(V) then fail("die Ecken der Grundfläche liegen nicht in einer Ebene") end
  if not h or h == true then fail("apex braucht die Höhe: apex=4") end
  local n = upward(apart(V[1], V[2], V[3]))
  return { along(pt.centroid(_, N)[1], n, read(h) / root(square(n))) }
end
function pt.intersection(_, N)
  local r = R.classify(N)
  if r.point then return { r.point } end
  if r.points and #r.points > 0 then return r.points end
  fail(table.concat(N, ", ") .. ": kein einzelner Schnittpunkt (" .. tostring(r.kind) .. ")")
end
function pt.nearest(_, N)
  local z = M.nearest(N)
  return { z.a, z.b }
end
function pt.on(t, N)
  if not t or t == true then fail("on braucht einen Wert: on=2, bei Ebenen on={1,2}") end
  local X = {}
  for i, x in ipairs(list(K.stripbraces(t))) do X[i] = read(x) end
  local w = N[1]
  if P.flats[w] then
    local f = flat(w)
    if #X ~= #f.D then fail("on: " .. (#f.D == 1 and "ein Wert" or "zwei Werte") .. " erwartet") end
    local v = f.p
    for i, u in ipairs(f.D) do v = along(v, u, X[i]) end
    return { v }
  end
  local c = T.circles[w]
  if c then
    local u, v = T.frame(c.n)
    local a, b = trig(X[1])
    local r = root(c.r2)
    return { add(c.c, add(scale(r * a, u), scale(r * b, v))) }
  end
  local k = B.get(w)
  local r = root(k.r2)
  local a, b = trig(X[1])
  if k.dim == 2 then return { add(k.c, { r * a, r * b }) } end
  local c2, s2 = trig(X[2] or E.new(0))
  return { add(k.c, { r * a * c2, r * b * c2, r * s2 }) }
end
for _, k in ipairs { "translation", "reflection", "rotation", "scale", "projection", "foot" } do
  pt[k] = function(v, N, o)
    local F, Q = mapped(k, v, N, o)
    local r = {}
    for i, w in ipairs(Q) do r[i] = F(point(w)) end
    return r
  end
end
-- zwei Einheitsvektoren quer zu n, der erste waagerecht
function T.frame(n)
  local h = E.new(n[1]) * n[1] + E.new(n[2]) * n[2]
  if sign(h) == 0 then return terms { 1, 0, 0 }, terms { 0, sign(n[3]), 0 } end
  local u = scale(E.new(1) / root(h), { -E.new(n[2]), n[1], 0 })
  return u, scale(E.new(1) / root(square(n)), cross(n, u))
end

------------------------------------------------------------------------
-- Vektoren
------------------------------------------------------------------------
local vk = {}
local function vector(w) return closed(O.vector(w)) end
local function two(N, what) if #N ~= 2 then fail(what .. ": zwei Vektoren erwartet") end return vector(N[1]), vector(N[2]) end
function vk.normal(_, N)
  if #N == 3 then return { T.tidy(apart(point(N[1]), point(N[2]), point(N[3]))) } end
  local f = flat(N[1])
  if not f.n then fail(N[1] .. " hat im Raum keinen eindeutigen Normalenvektor") end
  return { f.n }
end
function vk.direction(_, N) return { flat(N[1], "line").D[1] } end
function vk.cross(_, N) local a, b = two(N, "cross") return { cross(a, b) } end
function vk.unit(_, N) local a = vector(N[1]) if zero(a) then fail("der Nullvektor hat keine Richtung") end return { scale(E.new(1) / root(square(a)), a) } end
function vk.projection(_, N) local a, b = two(N, "projection") if zero(b) then fail("auf den Nullvektor kann man nicht projizieren") end return { scale(dot(a, b) / square(b), b) } end

------------------------------------------------------------------------
-- Geraden
------------------------------------------------------------------------
local lk = {}
local function tidy(u) for _, x in ipairs(u) do if not E.new(x):rational() then return u end end return P.clear(u) end   -- kleinste ganze Zahlen
T.tidy = tidy
local function line(p, u) return P.finish { kind = "line", p = p, D = { tidy(u) } } end
local function through(a, b) if zero(sub(b, a)) then fail("die beiden Punkte fallen zusammen") end return line(a, sub(b, a)) end
local function pointandflat(N, what)
  if #N ~= 2 then fail(what .. ": ein Punkt und eine Gerade oder Ebene erwartet") end
  if P.flats[N[1]] then return point(N[2]), flat(N[1]) end
  return point(N[1]), flat(N[2])
end
function lk.parallel(_, N)
  local a, f = pointandflat(N, "parallel")
  if f.kind ~= "line" then fail("parallel: " .. f.name .. " ist keine Gerade") end
  return { line(a, f.D[1]) }
end
function lk.perpendicular(_, N)
  local a, f = pointandflat(N, "perpendicular")
  if f.kind == "plane" or f.dim == 2 then return { line(a, f.n) } end
  local q = M.onto(a, f)
  if zero(sub(q, a)) then fail("der Punkt liegt auf der Geraden, die Senkrechte ist im Raum nicht eindeutig") end
  return { through(a, q) }
end
function lk.intersection(_, N)
  local r = R.classify(N)
  if not r.line then fail(table.concat(N, ", ") .. ": keine Schnittgerade (" .. tostring(r.kind) .. ")") end
  r.line.kind = "line"
  return { P.finish(r.line) }
end
lk["common perpendicular"] = function(_, N)
  local g, h = flat(N[1], "line"), flat(N[2] or "", "line")
  if g.dim ~= 3 then fail("ein gemeinsames Lot gibt es nur im Raum") end
  if P.parallel(g.D[1], h.D[1]) then fail("bei parallelen Geraden ist das gemeinsame Lot nicht eindeutig") end
  return { line(M.nearest(N).a, cross(g.D[1], h.D[1])) }
end
local function three(N, what) local V = points(N, 3, 3, what .. ": drei Punkte erwartet, die Gerade geht durch den mittleren") apart(V[1], V[2], V[3]) return V[1], V[2], V[3] end
function lk.median(_, N) local a, b, c = three(N, "median") return { through(b, mean { a, c }) } end
function lk.altitude(_, N)
  local a, b, c = three(N, "altitude")
  local u = sub(c, a)
  local q = along(a, u, dot(sub(b, a), u) / square(u))
  if zero(sub(q, b)) then fail("die Höhe durch " .. N[2] .. " fehlt") end
  return { through(b, q) }
end
function lk.bisector(_, N)
  local a, b, c = three(N, "bisector")
  local u, v = sub(a, b), sub(c, b)
  return { line(b, add(scale(E.new(1) / root(square(u)), u), scale(E.new(1) / root(square(v)), v))) }
end
function lk.mediator(_, N)
  local E_ = N[3] and flat(N[3], "plane")
  local a, b = point(N[1]), point(N[2] or fail("mediator: zwei Punkte erwartet"))
  local u = sub(b, a)
  if zero(u) then fail("die beiden Punkte fallen zusammen") end
  if #a == 2 then return { line(mean { a, b }, { -u[2], u[1] }) } end
  if not E_ then fail("im Raum braucht die Mittelsenkrechte eine Ebene: A,B,E") end
  if sign(dot(E_.n, u)) ~= 0 or sign(dot(E_.n, a) - E_.d) ~= 0 then fail("die Punkte liegen nicht in der Ebene") end
  return { line(mean { a, b }, cross(E_.n, u)) }
end
function lk.euler(_, N)
  local V = points(N, 3, 3, "euler: drei Punkte erwartet")
  local u, s = circum(V), mean(V)
  if zero(sub(u, s)) then fail("im gleichseitigen Dreieck gibt es keine Eulersche Gerade") end
  return { through(u, s) }
end

------------------------------------------------------------------------
-- Ebenen
------------------------------------------------------------------------
local ek = {}
local function plane(p, n)                 -- aus Punkt und Normalenvektor
  local f = P.make("plane", ("normal={(%s)},point={(0,0,0)}"):format("0,0,1"))
  local k = 1
  for i = 1, 3 do if sign(n[i]) ~= 0 then k = i end end
  local D = {}
  for i = 1, 3 do
    if i ~= k then
      local u = terms { 0, 0, 0 }
      u[i], u[k] = E.new(1), -E.new(n[i]) / n[k]
      D[#D + 1] = u[k]:rational() and P.clear(u) or u
    end
  end
  f.p, f.D, f.n, f.d, f.form = p, D, tidy(terms(n)), dot(tidy(terms(n)), p), "normal"
  return f
end
T.planeof = plane
function ek.parallel(_, N)
  local a, f = pointandflat(N, "parallel")
  if f.kind ~= "plane" then fail("parallel: " .. f.name .. " ist keine Ebene") end
  return { plane(a, f.n) }
end
function ek.perpendicular(_, N)
  local a, f = pointandflat(N, "perpendicular")
  if f.kind ~= "line" then fail("perpendicular: " .. f.name .. " ist keine Gerade; für eine Gerade und eine Ebene gibt es orthogonal") end
  return { plane(a, f.D[1]) }
end
function ek.orthogonal(_, N)               -- enthaelt die Gerade und ist orthogonal zur Ebene
  if #N ~= 2 then fail("orthogonal: eine Gerade und eine Ebene erwartet") end
  local g, f = flat(N[1]), flat(N[2])
  if g.kind == "plane" then g, f = f, g end
  if g.kind ~= "line" or f.kind ~= "plane" then fail("orthogonal: eine Gerade und eine Ebene erwartet") end
  local n = cross(g.D[1], f.n)
  if zero(n) then fail("die Gerade ist schon orthogonal zur Ebene, die gesuchte Ebene ist nicht eindeutig") end
  return { plane(g.p, n) }
end
function ek.mediator(_, N)
  local V = points(N, 2, 2, "mediator: zwei Punkte erwartet")
  if zero(sub(V[2], V[1])) then fail("die beiden Punkte fallen zusammen") end
  return { plane(mean(V), sub(V[2], V[1])) }
end
function ek.bisector(_, N)
  local e, f = flat(N[1], "plane"), flat(N[2] or "", "plane")
  local a, b = root(square(e.n)), root(square(f.n))
  local r = {}
  if P.parallel(e.n, f.n) then
    local q = plane(mean { e.p, M.onto(e.p, f) }, e.n)
    return { q }
  end
  local g = R.classify(N).line
  for i, s in ipairs { 1, -1 } do r[i] = plane(g.p, add(scale(b, e.n), scale(a * s, f.n))) end
  return r
end
for _, k in ipairs { "translation", "reflection", "rotation", "scale", "projection" } do
  local function f(kind)
    return function(v, N, o)
      local F, Q = mapped(k, v, N, o)
      local r = {}
      for i, w in ipairs(Q) do r[i] = T.movedflat(flat(w, kind), F) end
      return r
    end
  end
  lk[k] = f("line")
  if k ~= "projection" then ek[k] = f("plane") end
end

------------------------------------------------------------------------
-- Kugeln und Kreise
------------------------------------------------------------------------
local bk, ck = {}, {}
function bk.circumscribed(_, N)
  local V = points(N, 4, nil, "circumscribed: vier Punkte erwartet")
  local k
  for i = 2, #V - 2 do                     -- vier Punkte, die nicht in einer Ebene liegen
    for j = i + 1, #V - 1 do for l = j + 1, #V do
      if not k and not flatpoints { V[1], V[i], V[j], V[l] } then k = B.around { V[1], V[i], V[j], V[l] } end
    end end
  end
  if not k then fail("die Punkte liegen in einer Ebene") end
  for i, v in ipairs(V) do if sign(square(sub(v, k.c)) - k.r2) ~= 0 then fail("die Ecken liegen nicht auf einer Kugel") end end
  return { k }
end
function bk.inscribed(_, N)
  local V = points(N, 4, 4, "inscribed: vier Punkte erwartet")
  local c = pt.incenter(_, N)[1]
  local n = normal(V[1], V[2], V[3])
  local a = dot(n, sub(c, V[1]))
  return { { c = c, r2 = a * a / square(n) } }
end
function ck.circumscribed(_, N)
  local V = points(N, 3, 3, "circumscribed: drei Punkte erwartet")
  local c = circum(V)
  return { { c = c, r2 = square(sub(V[1], c)), n = #c == 3 and normal(V[1], V[2], V[3]) or nil } }
end
function ck.inscribed(_, N)
  local V = points(N, 3, 3, "inscribed: drei Punkte erwartet")
  local c = pt.incenter(_, N)[1]
  local u, w = sub(V[2], V[1]), sub(c, V[1])
  return { { c = c, r2 = square(w) - dot(w, u) * dot(w, u) / square(u), n = #c == 3 and normal(V[1], V[2], V[3]) or nil } }
end
local function inplane(N, what)
  if #N ~= 2 or not P.flats[N[2]] then fail(what) end
  local m, f = point(N[1]), flat(N[2])
  if #m ~= 3 then fail("in der Ebene genügt \\cartDefineCircle{k}{M,r=3}") end
  return m, f.kind == "plane" and f.n or f.D[1]
end
function ck.radius(r, N)
  local m, n = inplane(N, "radius: Mittelpunkt und Ebene (oder Achse) erwartet, zum Beispiel M,E")
  r = read(r)
  if sign(r) <= 0 then fail("der Radius muss positiv sein") end
  return { { c = m, r2 = r * r, n = n } }
end
function ck.around(_, N)                   -- Kreis, auf dem A sich um die Gerade g dreht
  local a, f = pointandflat(N, "around")
  if f.kind ~= "line" then fail("around: ein Punkt und eine Achse erwartet") end
  local q = M.onto(a, f)
  return { { c = q, r2 = square(sub(a, q)), n = f.D[1] } }
end
function ck.intersection(_, N)
  local r = R.classify(N)
  if not r.circle then fail(table.concat(N, ", ") .. ": kein Schnittkreis (" .. tostring(r.kind) .. ")") end
  return { { c = r.circle.c, r2 = r.circle.r2, n = r.circle.n } }
end
for _, k in ipairs { "translation", "reflection", "rotation", "scale" } do
  local function f(get)
    return function(v, N, o)
      local F, Q, z = mapped(k, v, N, o)
      local r = {}
      for i, w in ipairs(Q) do
        local q = get(w)
        r[i] = { c = F(q.c), r2 = z and q.r2 * z * z or q.r2, n = q.n and sub(F(add(q.c, q.n)), F(q.c)) }
      end
      return r
    end
  end
  bk[k] = f(B.get)
  ck[k] = f(function(w) return T.circles[w] or B.get(w) end)
end

------------------------------------------------------------------------
-- Vielecke { name, V, names }
------------------------------------------------------------------------
T.polygons = {}
local pk = {}
T.gons = pk
local function gon(V, what)
  if #V < 3 then fail(what .. ": mindestens drei Ecken erwartet") end
  if not flatpoints(V) then fail(what .. ": die Ecken liegen nicht in einer Ebene") end
  return { V = V }
end
T.gon = gon
function pk.vertices(_, N) return { gon(points(N, 3, nil, "Vieleck: mindestens drei Punkte erwartet"), "Vieleck") } end
function pk.regular(k, N)                  -- Mittelpunkt, eine Ecke und die Ebene
  k = tonumber(k)
  if not k or k < 3 or k ~= math.floor(k) then fail("regular braucht die Zahl der Ecken: regular=6") end
  local m, a = point(N[1] or ""), point(N[2] or fail("regular: Mittelpunkt, eine Ecke und im Raum eine Ebene erwartet"))
  local d = sub(a, m)
  if zero(d) then fail("Mittelpunkt und Ecke fallen zusammen") end
  local e
  if #m == 2 then e = terms { -d[2], d[1] }
  else
    local f = flat(N[3] or fail("im Raum braucht das regelmäßige Vieleck eine Ebene: M,A,E"), "plane")
    if sign(dot(f.n, d)) ~= 0 then fail("Mittelpunkt und Ecke liegen nicht parallel zur Ebene") end
    e = scale(E.new(1) / root(square(f.n)), cross(f.n, d))
  end
  local V = {}
  for i = 0, k - 1 do
    local c, s = trig(E.new(360 * i) / k)
    V[i + 1] = i == 0 and a or add(m, add(scale(c, d), scale(s, e)))
  end
  return { { V = V } }
end
for _, k in ipairs { "translation", "reflection", "rotation", "scale", "projection" } do
  pk[k] = function(v, N, o)
    local F, Q = mapped(k, v, N, o)
    local r = {}
    for i, w in ipairs(Q) do
      local g = T.polygons[w] or fail(w .. " ist kein Vieleck")
      local V = {}
      for j, x in ipairs(g.V) do V[j] = F(x) end
      r[i] = { V = V }
    end
    return r
  end
end
local forget2 = O.forget
function O.forget(n) forget2(n) T.polygons[n] = nil end
-- Eckpunkte benennen: names={K,L,M}
function T.label(V, names, name)
  local N = names and names ~= true and list(K.stripbraces(names)) or {}
  if #N > #V then fail(#N .. " Namen, aber nur " .. #V .. " Ecken") end
  for i, n in ipairs(N) do O.set(n, V[i], "point") end
  return N
end

------------------------------------------------------------------------
-- Festlegen
------------------------------------------------------------------------
T.kinds = { point = pt, vector = vk, line = lk, plane = ek, sphere = bk, circle = ck, polygon = pk }
T.more = { point = { direction = 1, center = 1 }, line = { direction = 1, center = 1 } }
T.more.polygon = { direction = 1, center = 1, names = 1 }
-- Vielecke durch ihre Ecken ersetzen (die Bibliothek bodies ergaenzt die Koerper)
T.shapes = { T.polygons }
function T.expand(N, target)
  if target == "polygon" or target == "solid" then return N end
  local r = {}
  for _, w in ipairs(N) do
    local g
    for _, t in ipairs(T.shapes) do g = g or t[w] end
    if g and not g.round then for _, v in ipairs(g.V) do r[#r + 1] = v end else r[#r + 1] = w end
  end
  return r
end
local store = {
  point = function(n, v) O.set(n, v, "point") end,
  vector = function(n, v) O.set(n, v, "vector") end,
  line = P.store, plane = P.store, sphere = B.store,
  polygon = function(n, g)
    if not n:find("^%a[%w_]*$") or n == "O" then fail("'" .. n .. "' ist kein Name") end
    O.clear(n)
    g.name = n
    T.polygons[n] = g
  end,
  circle = function(n, k)
    if #k.c == 2 then return B.store(n, k) end
    if not n:find("^%a[%w_]*$") or n == "O" then fail("'" .. n .. "' ist kein Name") end
    if sign(k.r2) <= 0 then fail("der Radius ist nicht positiv") end
    O.clear(n)
    k.name, k.dim = n, 3
    T.circles[n] = k
  end,
}
T.store = store
-- Art und Wert aus "rotation=60, .."
function T.kind(target, opts)
  local kind, value
  local kinds, more, m = T.kinds[target], T.more[target] or {}, K.parse(opts)
  for _, e in ipairs(m.order) do
    if kinds[e.k] then
      if kind then fail("nur eine Konstruktion auf einmal: " .. kind .. " oder " .. e.k) end
      kind, value = e.k, type(e.v) == "string" and K.stripbraces(e.v) or e.v
    elseif not more[e.k] then fail("unbekannte Konstruktion " .. e.k) end
  end
  if not kind and target == "polygon" then kind = "vertices" end
  if not kind then fail("welche Konstruktion? erwartet wird zum Beispiel " .. (next(kinds))) end
  return kind, value, m.map
end
function T.define(target, names, opts, s)
  local N = list(K.stripbraces(names))
  if #N == 0 then fail("der Name fehlt") end
  if (target == "point" or target == "vector") and trim(opts) == "" then   -- ohne Konstruktion: Koordinaten
    if #N > 1 then fail("ohne Option wird genau ein Name erwartet") end
    local v = closed(O.vector(trim(s)))
    store[target](N[1], v)
    return N, { v }
  end
  local kind, value, o = T.kind(target, opts)
  local r = T.names(T.expand(list(s), target, kind), function(Q) return T.kinds[target][kind](value, Q, o) end)
  if #N > #r then fail(kind .. ": " .. #N .. " Namen, aber nur " .. #r .. (#r == 1 and " Ergebnis" or " Ergebnisse")) end
  for i, n in ipairs(N) do store[target](n, r[i]) end
  if o.names then
    if #N > 1 then fail("names gilt für ein einzelnes Objekt") end
    r[1].names = T.label(r[1].V, o.names)
  end
  return N, r
end
return T
