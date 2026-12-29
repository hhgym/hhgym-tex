-- hhgym-cartesian-calc-bodies.lua -- Koerper aus eigenen Punkten, Schnitte mit Ebenen, wahre Gestalt
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local D = require('hhgym-cartesian-calc-bodies')
-- Koerper { name, V, names, F, round }: V Ecken (genau; bei round Naeherung), F Flaechen als Listen von Eckennummern
--   D.solids            die festgelegten Koerper; Arten in T.kinds.solid (pyramid, prism, cube, cuboid, ..)
--   D.section(k, f)     Schnitt mit der Ebene f: Liste von Vielecken (Ecken der Reihe nach)
--   D.outline(V)        ebenes Vieleck in wahrer Groesse: Koordinaten in seiner Ebene
--   D.volume(k), D.centroid(k), D.convex(k)
local D = { solids = {} }
local O = require("hhgym-cartesian-calc-objects")
local P = require("hhgym-cartesian-calc-planes")
local T = require("hhgym-cartesian-calc-construct")
local E = require("hhgym-cas-expression")
local S = require("hhgym-cas-text")
local K = require("hhgym-base")
local fail, trim, dot = O.fail, S.trim, P.dot
local add, sub, scale, along, cross, square, sign, zero, list = T.add, T.sub, T.scale, T.along, T.cross, T.square, T.sign, T.zero, T.list

local forget = O.forget
function O.forget(n) forget(n) D.solids[n] = nil end
T.shapes[#T.shapes + 1] = D.solids

local function space(V) if #V[1] ~= 3 then fail("Körper brauchen Punkte im Raum") end return V end
local function solid(V, F) return { V = V, F = F } end
local function base(N, from, what)
  local V = space(T.points(N, from, nil, what))
  if not T.flatpoints(V) then fail("die Ecken der Grundfläche liegen nicht in einer Ebene") end
  return V
end
local function upnormal(V)
  for i = 3, #V do local n = T.normal(V[1], V[i - 1], V[i]) if not zero(n) then return T.upward(n) end end
  fail("die Grundfläche hat keinen Flächeninhalt")
end
local sk = {}
function sk.pyramid(_, N)
  local V = space(T.points(N, 4, nil, "pyramid: die Ecken der Grundfläche und dahinter die Spitze erwartet"))
  local n = #V - 1
  local G = { table.unpack(V, 1, n) }
  if not T.flatpoints(G) then fail("die Ecken der Grundfläche liegen nicht in einer Ebene") end
  if sign(dot(upnormal(G), sub(V[#V], V[1]))) == 0 then fail("die Spitze liegt in der Ebene der Grundfläche") end
  local F, B = {}, {}
  for i = 1, n do B[i] = i F[i] = { i, i % n + 1, n + 1 } end
  F[#F + 1] = B
  return { solid(V, F) }
end
local function prism(V, u)
  local n, F, A, B = #V, {}, {}, {}
  for i = 1, n do
    V[n + i] = add(V[i], u)
    local j = i % n + 1
    A[i], B[i], F[i] = i, n + i, { i, j, n + j, n + i }
  end
  F[#F + 1], F[#F + 2] = A, B
  return solid(V, F)
end
-- prism=4 Hoehe nach oben, prism=u Vektor
function sk.prism(h, N)
  if not h or h == true then fail("prism braucht die Höhe oder einen Vektor: prism=4 oder prism=u") end
  local V = base(N, 3, "prism: mindestens drei Ecken der Grundfläche erwartet")
  local n = upnormal(V)
  local ok, u = pcall(function() return T.closed(O.vector(h)) end)
  if not ok or #u ~= 3 then u = scale(T.read(h) / T.root(square(n)), n) end
  if sign(dot(n, u)) == 0 then fail("das Prisma hat die Höhe 0") end
  return { prism(V, u) }
end
local function box(p, u, v, w) return prism({ p, add(p, u), add(add(p, u), v), add(p, v) }, w) end
local function e(i, x) local r = T.terms { 0, 0, 0 } r[i] = E.new(x) return r end
function sk.cube(a, N)
  if not a or a == true then fail("cube braucht die Kantenlänge: cube=4") end
  local V = space(T.points(N, 1, 1, "cube: eine Ecke erwartet"))
  a = T.read(a)
  if sign(a) == 0 then fail("die Kantenlänge ist 0") end
  return { box(V[1], e(1, a), e(2, a), e(3, a)) }
end
function sk.cuboid(_, N)
  local V = space(T.points(N, 2, 2, "cuboid: zwei gegenüberliegende Ecken erwartet"))
  local d = sub(V[2], V[1])
  for _, x in ipairs(d) do if sign(x) == 0 then fail("cuboid: die Ecken müssen sich in allen Koordinaten unterscheiden") end end
  return { box(V[1], e(1, d[1]), e(2, d[2]), e(3, d[3])) }
end
function sk.parallelepiped(_, N)
  local V = space(T.points(N, 4, 4, "parallelepiped: eine Ecke und ihre drei Nachbarn erwartet"))
  local u, v, w = sub(V[2], V[1]), sub(V[3], V[1]), sub(V[4], V[1])
  if sign(dot(cross(u, v), w)) == 0 then fail("die vier Punkte liegen in einer Ebene") end
  return { box(V[1], u, v, w) }
end
-- konvexe Huelle: jede Ebene durch drei Ecken, auf deren einer Seite alle anderen liegen
local function order(V, I, n)              -- Ecken einer Flaeche der Reihe nach, ohne Punkte im Inneren und auf den Kanten
  local m = O.floats(n)
  local l = math.sqrt(m[1] ^ 2 + m[2] ^ 2 + m[3] ^ 2)
  local c = O.floats(V[I[1]])
  local a = O.floats(V[I[2]])
  local u = { a[1] - c[1], a[2] - c[2], a[3] - c[3] }
  local w = { m[2] * u[3] - m[3] * u[2], m[3] * u[1] - m[1] * u[3], m[1] * u[2] - m[2] * u[1] }
  local Q = {}
  for k, i in ipairs(I) do
    local p, x, y = O.floats(V[i]), 0, 0
    for j = 1, 3 do local d = p[j] - c[j] x, y = x + d * u[j], y + d * w[j] / l end
    Q[k] = { x, y, i }
  end
  table.sort(Q, function(p, q) if math.abs(p[1] - q[1]) > 1e-9 then return p[1] < q[1] end return p[2] < q[2] end)
  local R = {}
  for _, z in ipairs { { 1, #Q, 1 }, { #Q, 1, -1 } } do
    local H = {}
    for k = z[1], z[2], z[3] do
      local p = Q[k]
      while #H > 1 do
        local s, t = H[#H - 1], H[#H]
        if (t[1] - s[1]) * (p[2] - s[2]) - (t[2] - s[2]) * (p[1] - s[1]) <= 1e-8 then H[#H] = nil else break end
      end
      H[#H + 1] = p
    end
    for k = 1, #H - 1 do R[#R + 1] = H[k][3] end
  end
  return R
end
function D.hull(V)
  local F, seen, used = {}, {}, {}
  local fl = {}
  for i, v in ipairs(V) do fl[i] = O.floats(v) end
  for i = 1, #V - 2 do for j = i + 1, #V - 1 do for k = j + 1, #V do
    local a, b, c = fl[i], fl[j], fl[k]
    local u, w = { b[1] - a[1], b[2] - a[2], b[3] - a[3] }, { c[1] - a[1], c[2] - a[2], c[3] - a[3] }
    local n = { u[2] * w[3] - u[3] * w[2], u[3] * w[1] - u[1] * w[3], u[1] * w[2] - u[2] * w[1] }
    local l = math.sqrt(n[1] ^ 2 + n[2] ^ 2 + n[3] ^ 2)
    if l > 1e-9 then
      local I, lo, hi = {}, 0, 0
      for m, p in ipairs(fl) do
        local d = (n[1] * (p[1] - a[1]) + n[2] * (p[2] - a[2]) + n[3] * (p[3] - a[3])) / l
        if math.abs(d) < 1e-8 then I[#I + 1] = m end
        lo, hi = math.min(lo, d), math.max(hi, d)
      end
      if (lo > -1e-8 or hi < 1e-8) and hi - lo > 1e-8 then
        local key = table.concat(I, ",")
        if not seen[key] then
          seen[key] = true
          local R = order(V, I, T.normal(V[i], V[j], V[k]))
          for _, p in ipairs(R) do used[p] = true end
          F[#F + 1] = R
        end
      end
    end
  end end end
  if #F < 4 then fail("die Punkte liegen in einer Ebene") end
  local W, new = {}, {}
  for i, v in ipairs(V) do if used[i] then W[#W + 1] = v new[i] = #W end end
  for _, f in ipairs(F) do for i, x in ipairs(f) do f[i] = new[x] end end
  return solid(W, F), new
end
function sk.hull(_, N) return { (D.hull(space(T.points(N, 4, nil, "hull: mindestens vier Punkte erwartet")))) } end
sk.tetrahedron = function(_, N) if #N ~= 4 then fail("tetrahedron: vier Punkte erwartet") end return sk.pyramid(_, N) end
-- Zylinder und Kegel: gleichmaessige Vielflaechner mit 72 Seiten zum Zeichnen
local function round(N, what)
  local V = space(T.points(N, 2, 2, what))
  local u = sub(V[2], V[1])
  if zero(u) then fail("die beiden Punkte fallen zusammen") end
  local a, b = T.frame(u)
  return V, O.floats(V[1]), O.floats(V[2]), O.floats(a), O.floats(b)
end
local function circle(c, r, a, b, W)
  local k = #W
  for i = 0, 71 do
    local t = math.rad(5 * i)
    local x, y = r * math.cos(t), r * math.sin(t)
    W[#W + 1] = { c[1] + x * a[1] + y * b[1], c[2] + x * a[2] + y * b[2], c[3] + x * a[3] + y * b[3] }
  end
  return k
end
local function radius(r, what) if not r or r == true then fail(what .. " braucht den Radius: " .. what .. "=2") end r = T.read(r) if sign(r) <= 0 then fail("der Radius muss positiv sein") end return r end
function sk.cylinder(r, N)
  r = radius(r, "cylinder")
  local V, p, q, a, b = round(N, "cylinder: die Mittelpunkte der beiden Kreise erwartet")
  local W, F, A, B = {}, {}, {}, {}
  circle(p, E.value(r), a, b, W) circle(q, E.value(r), a, b, W)
  for i = 1, 72 do local j = i % 72 + 1 F[i], A[i], B[i] = { i, j, 72 + j, 72 + i }, i, 72 + i end
  F[73], F[74] = A, B
  return { { V = W, F = F, round = "cylinder", p = V[1], q = V[2], r = r } }
end
function sk.cone(r, N)
  r = radius(r, "cone")
  local V, p, q, a, b = round(N, "cone: der Mittelpunkt des Grundkreises und die Spitze erwartet")
  local W, F, A = {}, {}, {}
  circle(p, E.value(r), a, b, W)
  W[73] = q
  for i = 1, 72 do F[i], A[i] = { i, i % 72 + 1, 73 }, i end
  F[73] = A
  return { { V = W, F = F, round = "cone", p = V[1], q = V[2], r = r } }
end
local function get(n) return D.solids[trim(n)] or fail(n .. " ist kein Körper") end
D.get = get
for _, k in ipairs { "translation", "reflection", "rotation", "scale" } do
  sk[k] = function(v, N, o)
    local F, Q = T.mapped(k, v, N, o)
    local r = {}
    for i, w in ipairs(Q) do
      local z = get(w)
      local V = {}
      for j, x in ipairs(z.V) do V[j] = z.round and O.floats(F(T.terms(x))) or F(x) end
      r[i] = { V = V, F = z.F, round = z.round, p = z.p and F(z.p), q = z.q and F(z.q), r = z.r }
    end
    return r
  end
end

------------------------------------------------------------------------
-- Schnitte
------------------------------------------------------------------------
local function heights(k, f)
  local n, d = O.floats(f.n), O.floats({ f.d })[1]
  local l = math.sqrt(n[1] ^ 2 + n[2] ^ 2 + n[3] ^ 2)
  local H = {}
  for i, v in ipairs(k.V) do
    local p = k.round and v or O.floats(v)
    H[i] = (n[1] * p[1] + n[2] * p[2] + n[3] * p[3] - d) / l
    if math.abs(H[i]) < 1e-8 then H[i] = 0 end
  end
  return H
end
local function crossing(k, f, H, i, j)     -- Schnittpunkt der Kante i j
  if i > j then i, j = j, i end
  local a, b = k.V[i], k.V[j]
  if H[i] == 0 then return a, i end
  if H[j] == 0 then return b, j end
  if k.round then
    local t = H[i] / (H[i] - H[j])
    return { a[1] + t * (b[1] - a[1]), a[2] + t * (b[2] - a[2]), a[3] + t * (b[3] - a[3]) }, i .. "-" .. j
  end
  local u = sub(b, a)
  return along(a, u, (f.d - dot(f.n, a)) / dot(f.n, u)), i .. "-" .. j
end
local function loops(k, f, H, up)          -- up: Ecken in der Ebene zaehlen zur oberen Seite
  local function above(i) return H[i] > 0 or H[i] == 0 and up end
  local next, points = {}, {}
  local function link(a, b) next[a] = next[a] or {} next[a][#next[a] + 1] = b end
  for _, g in ipairs(k.F) do
    local X = {}
    for m, i in ipairs(g) do
      local j = g[m % #g + 1]
      if above(i) ~= above(j) then
        local key = math.min(i, j) .. "-" .. math.max(i, j)
        local p, id = crossing(k, f, H, i, j)
        points[key] = { p = p, id = id }
        X[#X + 1] = key
      end
    end
    if #X > 2 then                         -- nicht konvexe Flaeche: entlang der Schnittgeraden ordnen
      local Q = {}
      for _, x in ipairs(X) do Q[x] = k.round and points[x].p or O.floats(points[x].p) end
      local a, far = Q[X[1]], 0
      local u
      for _, x in ipairs(X) do
        local v = { Q[x][1] - a[1], Q[x][2] - a[2], Q[x][3] - a[3] }
        local l = v[1] ^ 2 + v[2] ^ 2 + v[3] ^ 2
        if l > far then far, u = l, v end
      end
      if u then table.sort(X, function(x, y) return (Q[x][1] - Q[y][1]) * u[1] + (Q[x][2] - Q[y][2]) * u[2] + (Q[x][3] - Q[y][3]) * u[3] < 0 end) end
    end
    for m = 1, #X - 1, 2 do link(X[m], X[m + 1]) link(X[m + 1], X[m]) end
  end
  local R, done = {}, {}
  local keys = {}
  for x in pairs(next) do keys[#keys + 1] = x end
  table.sort(keys)
  for _, x in ipairs(keys) do
    if not done[x] then
      local V, last = {}, nil
      local y, from = x, nil
      while y and not done[y] do
        done[y] = true
        if points[y].id ~= last then V[#V + 1] = points[y].p last = points[y].id if #V == 1 then V.first = last end end
        local z
        for _, w in ipairs(next[y]) do if w ~= from and not done[w] then z = w end end
        from, y = y, z
      end
      if #V > 1 and V.first == last then V[#V] = nil end
      V.first = nil
      if #V > 2 then R[#R + 1] = V end
    end
  end
  return R
end
-- Ecken, die auf einer Seite liegen, weglassen
local function clean(V, k)
  if k.round then return V end
  local R = {}
  for i, v in ipairs(V) do
    local a, b = V[(i - 2) % #V + 1], V[i % #V + 1]
    if not zero(cross(sub(v, a), sub(b, v))) then R[#R + 1] = v end
  end
  return R
end
-- Ebene f: { n, d }
function D.section(k, f)
  local H = heights(k, f)
  local R = loops(k, f, H, true)
  if #R == 0 then R = loops(k, f, H, false) end
  local Q = {}
  for _, V in ipairs(R) do V = clean(V, k) if #V > 2 then Q[#Q + 1] = V end end
  return Q, H
end
function D.convex(k)
  if k.round then return true end
  for _, g in ipairs(k.F) do
    local n = T.normal(k.V[g[1]], k.V[g[2]], k.V[g[3]])
    local pos, neg
    for _, v in ipairs(k.V) do local s = sign(dot(n, sub(v, k.V[g[1]]))) pos, neg = pos or s > 0, neg or s < 0 end
    if pos and neg then return false end
  end
  return true
end
-- Teil des Koerpers ober- oder unterhalb der Ebene (Richtung des Normalenvektors)
local function part(up)
  return function(w, N)
    if #N ~= 1 then fail("ein Körper erwartet") end
    local k = get(N[1])
    if not D.convex(k) then fail("abschneiden geht nur bei konvexen Körpern") end
    return T.names({ w == true and fail("eine Ebene erwartet: above=E") or w }, function(Q)
      local f = T.flat(Q[1], "plane")
      local n = T.upward(f.n)
      local s = sign(dot(n, f.n)) * (up and 1 or -1)
      local H = heights(k, f)
      local V, new = {}, {}
      for i, v in ipairs(k.V) do if H[i] * s >= 0 then V[#V + 1] = v new[i] = #V end end
      if #V == 0 or #V == #k.V then fail("die Ebene schneidet den Körper nicht") end
      if k.round then                      -- Naeherung: Flaechen einzeln abschneiden
        local F, cut, ids = {}, {}, {}
        local function at(i, j)
          local p, id = crossing(k, f, H, i, j)
          if type(id) == "number" and new[id] then return new[id] end
          if not ids[id] then V[#V + 1] = p ids[id] = #V end
          return ids[id]
        end
        for _, g in ipairs(k.F) do
          local G = {}
          for m, i in ipairs(g) do
            local j = g[m % #g + 1]
            if H[i] * s >= 0 then G[#G + 1] = new[i] end
            if H[i] * H[j] < 0 then G[#G + 1] = at(i, j) end
          end
          if #G > 2 then F[#F + 1] = G end
        end
        for _, L in ipairs((D.section(k, f))) do
          local G = {}
          for _, p in ipairs(L) do
            for i, q in ipairs(V) do if math.abs(p[1] - q[1]) + math.abs(p[2] - q[2]) + math.abs(p[3] - q[3]) < 1e-7 then G[#G + 1] = i break end end
          end
          F[#F + 1] = G
        end
        return { { V = V, F = F, round = "part" } }
      end
      for _, L in ipairs((D.section(k, f))) do
        for _, p in ipairs(L) do
          local found
          for _, q in ipairs(V) do found = found or zero(sub(p, q)) end
          if not found then V[#V + 1] = p end
        end
      end
      return { (D.hull(V)) }
    end)
  end
end
sk.above, sk.below = part(true), part(false)

------------------------------------------------------------------------
-- Inhalt, Schwerpunkt
------------------------------------------------------------------------
local function pieces(k)                   -- Tetraeder { Volumen mal 6 mit Vorzeichen, Schwerpunkt }
  if k.round then fail("nur für Körper mit ebenen Flächen") end
  if not D.convex(k) then fail("nur für konvexe Körper") end
  local m = T.mean(k.V)
  local r, all = {}, E.new(0)
  for _, g in ipairs(k.F) do
    for i = 3, #g do
      local a, b, c = k.V[g[1]], k.V[g[i - 1]], k.V[g[i]]
      local x = dot(cross(sub(a, m), sub(b, m)), sub(c, m))
      if sign(x) < 0 then x = -x end
      r[#r + 1] = { x, T.mean { a, b, c, m } }
      all = all + x
    end
  end
  return r, all
end
local pi = E.parse("pi")
function D.volume(k)
  if k.round == "cylinder" or k.round == "cone" then
    local v = pi * k.r * k.r * T.root(square(sub(k.q, k.p)))
    return k.round == "cone" and v / 3 or v
  end
  local _, all = pieces(k)
  return all / 6
end
function D.centroid(k)
  if k.round == "cylinder" then return T.mean { k.p, k.q } end
  if k.round == "cone" then return along(k.p, sub(k.q, k.p), E.new(1) / 4) end
  local r = pieces(k)
  local V, W = {}, {}
  for i, x in ipairs(r) do W[i], V[i] = x[1], x[2] end
  return T.weighted(V, W)
end
local pt = T.kinds.point
local centroid, expand = pt.centroid, T.expand
function pt.centroid(v, N) if #N == 1 and D.solids[N[1]] then return { D.centroid(D.solids[N[1]]) } end return centroid(v, N) end
function T.expand(N, target, kind)
  for i, w in ipairs(N) do N[i] = trim(w) end
  if kind == "centroid" and #N == 1 and D.solids[N[1]] then return N end
  for _, w in ipairs(N) do if D.solids[w] and D.solids[w].round and target ~= "solid" and target ~= "polygon" then fail(w .. " hat keine Ecken") end end
  return expand(N, target)
end
-- Umkugel und Inkugel von Koerpern
local inscribed = T.kinds.sphere.inscribed
function T.kinds.sphere.inscribed(v, N)
  if #N == 4 then return inscribed(v, N) end
  local V = space(T.points(N, 4, nil, "inscribed: mindestens vier Ecken erwartet"))
  local k = D.hull(V)
  -- vier Flaechen bestimmen Mittelpunkt und Radius, die uebrigen muessen passen
  local m = T.mean(k.V)
  local A = {}
  for i, g in ipairs(k.F) do
    local n = T.normal(k.V[g[1]], k.V[g[2]], k.V[g[3]])
    if sign(dot(n, sub(m, k.V[g[1]]))) < 0 then n = scale(-1, n) end
    local l = T.root(square(n))
    A[i] = { n[1] / l, n[2] / l, n[3] / l, E.new(-1), dot(n, k.V[g[1]]) / l }
  end
  local x
  for a = 1, #A - 3 do for b = a + 1, #A - 2 do for c = b + 1, #A - 1 do for d = c + 1, #A do
    if not x then
      local Q = {}
      for i, j in ipairs { a, b, c, d } do Q[i] = { table.unpack(A[j]) } end
      local ok, y = pcall(T.solve, Q)
      x = ok and y or nil
    end
  end end end end
  if not x then fail("eine Inkugel gibt es nicht") end
  for _, z in ipairs(A) do
    if sign(z[1] * x[1] + z[2] * x[2] + z[3] * x[3] - x[4] - z[5]) ~= 0 then fail("dieser Körper hat keine Inkugel, die alle Flächen berührt") end
  end
  return { { c = { x[1], x[2], x[3] }, r2 = x[4] * x[4] } }
end

------------------------------------------------------------------------
-- Vieleck als Schnitt; wahre Gestalt
------------------------------------------------------------------------
function T.gons.section(_, N)
  if #N ~= 2 then fail("section: ein Körper und eine Ebene erwartet") end
  if not D.solids[N[1]] then N[1], N[2] = N[2], N[1] end
  local k, f = get(N[1]), T.flat(N[2], "plane")
  local R = D.section(k, f)
  if #R == 0 then fail(N[1] .. " und " .. N[2] .. " haben keine Schnittfläche") end
  for i, V in ipairs(R) do R[i] = { V = V, round = k.round } end
  return R
end
-- erste Seite waagerecht; liefert Punkte { x, y } und die Seitenlaengen (genau) 
function D.outline(g)
  local V, F = g.V, {}
  for i, v in ipairs(V) do F[i] = g.round and v or O.floats(v) if #F[i] == 2 then F[i][3] = 0 end end
  local function minus(a, b) return { a[1] - b[1], a[2] - b[2], a[3] - b[3] } end
  local function crs(a, b) return { a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1] } end
  local function sp(a, b) return a[1] * b[1] + a[2] * b[2] + a[3] * b[3] end
  local n = { 0, 0, 0 }
  for i = 2, #F - 1 do local c = crs(minus(F[i], F[1]), minus(F[i + 1], F[1])) for j = 1, 3 do n[j] = n[j] + c[j] end end
  local l = math.sqrt(sp(n, n))
  if l < 1e-9 then fail("das Vieleck hat keine Fläche") end
  local u = minus(F[2], F[1])
  local w = math.sqrt(sp(u, u))
  for j = 1, 3 do u[j], n[j] = u[j] / w, n[j] / l end
  local v = crs(n, u)
  local R, len = {}, {}
  for i, p in ipairs(F) do
    local d = minus(p, F[1])
    R[i] = { sp(d, u), sp(d, v) }
    if not g.round then len[i] = T.root(square(sub(V[i % #V + 1], V[i]))) end
  end
  return R, len
end
function D.area(g)                         -- genauer Flaecheninhalt
  local V, n = g.V, nil
  for i = 3, #V do local x = T.normal(V[1], V[i - 1], V[i]) n = n and add(n, x) or x end
  return T.root(square(n)) / 2
end

T.kinds.solid = sk
T.more.solid = { names = 1 }
T.store.solid = function(n, k)
  if not n:find("^%a[%w_]*$") or n == "O" then fail("'" .. n .. "' ist kein Name") end
  O.clear(n)
  k.name = n
  D.solids[n] = k
end
-- Koerper merken sich, welche Ecke wie heisst
local define = T.define
function T.define(target, names, opts, s)
  local N, r = define(target, names, opts, s)
  if (target == "solid" or target == "polygon") and #N == 1 and not r[1].names then
    local G = {}
    for i, w in ipairs(list(s)) do if T.ispoint(w) then G[i] = w end end
    local kept = {}
    if not r[1].round then
      for i, v in ipairs(r[1].V) do
        for _, w in pairs(G) do if zero(sub(T.point(w), v)) then kept[i] = w end end
      end
    end
    r[1].names = kept
  elseif target == "solid" and r[1].names then
    for i, w in ipairs(list(s)) do
      if T.ispoint(w) then for j, v in ipairs(r[1].V) do if not r[1].names[j] and zero(sub(T.point(w), v)) then r[1].names[j] = w end end end
    end
  end
  return N, r
end
return D
