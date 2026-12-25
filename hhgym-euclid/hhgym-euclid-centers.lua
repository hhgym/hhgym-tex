-- hhgym-euclid-centers.lua -- besondere Punkte im Dreieck (Bibliothek centers)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
local E = require("hhgym-euclid")
local K = require("hhgym-base")
local D = require("hhgym-base-draw")
local key, number, short, opt, suffix = E.key, E.number, E.short, E.opt, E.suffix
local dist, dir, cross, angle = E.dist, E.dir, E.cross, E.angle
local num, trim = D.reader("hhgym-euclid").num, K.trim
local rad, deg, abs, min, max = math.rad, math.deg, math.abs, math.min, math.max
local eq, set, quantity, inside = E.eq, E.findset, E.quantity, E.inside
local C = E.commands
local function fail(s) error(s, 0) end
local function z(n) return "z." .. key(n) end
local function yes(v) return K.bool(v, false) end
local function on(v) return K.bool(v, true) end
local function given(v) return v ~= nil and v ~= true and tostring(v) or nil end
local function de(f) return f.q.lang == "de" end
local function unit(q, n) return q.unit ~= "" and "\\,\\mathrm{" .. q.unit .. "}" .. (n or "") or "" end
local function over(A, B) return "\\overline{" .. A .. B .. "}" end

--------------------------------------------------------------------------------
-- gemeinsame Teile
--------------------------------------------------------------------------------
local example = { a = "4.3", b = "3.4", c = "4.8" }
local sides = { "a", "b", "c" }
local marks = { "|", "||", "|||" }
-- Dreieck zeichnen; o.sides: Seitentexte zeigen. Ergibt Name der tkz-Tabelle, Laengen, Text und Gesuchtes
local function base(f, P, O, ex)
  E.build(f, P, O, ex or example)
  local T = f:triangle(P[1], P[2], P[3])
  local text, find = E.labeller(O), set(O.find)
  local l = { dist(P[2], P[3]), dist(P[3], P[1]), dist(P[1], P[2]) }
  E.outline(f, "euclid side", P[1], P[2], P[3])
  for i = 1, 3 do -- Seitennamen nur mit eigenem Text oder als gesuchte Groesse
    local n = sides[i]
    if text(n) or find[n] then
      f:segmentlabel(P[i % 3 + 1], P[(i + 1) % 3 + 1], quantity(f, text, find, n, n, E.length(f.q, l[i])), P[i])
    end
  end
  return T, l, text, find
end
-- zuletzt: Ecken mit Namen; O.tag kennzeichnet die Dreiecke bei CompareTriangles
local function corners(f, P, O, text)
  f:points(nil, P[1], P[2], P[3])
  if not O.tag then f:vertices(P, text) return end
  local m = f:triangle(P[1], P[2], P[3])
  for i, n in ipairs(P) do
    local a, b = P[i % 3 + 1], P[(i + 1) % 3 + 1]
    local p, u, v = E.point(n), E.point(a), E.point(b)
    f:pointlabel(n, text(O.plain[i], "$" .. O.plain[i] .. "$"), E.side(math.atan(2 * p.im - u.im - v.im, 2 * p.re - u.re - v.re)))
  end
end
local function id(O, n) return n .. (O.tag or "") end
local function corner(P, O, i) return E.mathname(O.tag and O.plain[i] or P[i]) end   -- Name in Formeln
local function center(f, O, n, code) -- besonderen Punkt anlegen
  f:lua(z(id(O, n)) .. " = " .. code) f:new(id(O, n))
  return id(O, n)
end
local function mark(f, O, text, n, where) -- Punkt mit Namen zeichnen
  f:points(nil, id(O, n))
  if O.tag then f:pointlabel(id(O, n), text(n, "$" .. E.mathname(n) .. "$"), where) else f:pointname(n, text, where) end
end
local function circle(f, M, A, style, rest) f:tex("\\tkzDrawCircle" .. opt(style, rest) .. "(" .. M .. "," .. A .. ")") end
-- Richtung vom Punkt n weg von allen Ecken: Mitte der groessten Luecke
local function gap(n, list, both)            -- both: Punkte, deren Linien ueber n hinausgehen
  local t = {}
  for _, p in ipairs(both or {}) do if dist(n, p) > 1e-6 then t[#t + 1] = (dir(n, p) + math.pi) % (2 * math.pi) end end
  for _, p in ipairs(list) do if dist(n, p) > 1e-6 then t[#t + 1] = dir(n, p) % (2 * math.pi) end end
  table.sort(t)
  local best, w = -1, 0
  for i, a in ipairs(t) do
    local b = t[i + 1] or t[1] + 2 * math.pi
    if b - a > best then best, w = b - a, (a + b) / 2 end
  end
  return E.side(w)
end
local function mids(f, P)
  local M = {}
  for i = 1, 3 do
    local a, b = P[i % 3 + 1], P[(i + 1) % 3 + 1]
    M[i] = "M_" .. suffix(a, b)
    f:lua(z(M[i]) .. " = " .. f:line(a, b) .. ":midpoint()") f:new(M[i])
  end
  return M
end
local function feet(f, P)
  local H = {}
  for i = 1, 3 do
    H[i] = "H_" .. suffix(P[i])
    f:lua(z(H[i]) .. " = " .. f:line(P[i % 3 + 1], P[(i + 1) % 3 + 1]) .. ":projection(" .. z(P[i]) .. ")") f:new(H[i])
  end
  return H
end
local function projections(f, P, M, letter)      -- Fusspunkte von M auf den Seiten
  local T = {}
  for i = 1, 3 do
    T[i] = letter .. "_" .. suffix(P[i])
    f:lua(z(T[i]) .. " = " .. f:line(P[i % 3 + 1], P[(i + 1) % 3 + 1]) .. ":projection(" .. z(M) .. ")") f:new(T[i])
  end
  return T
end
-- Linien des Kerns im eigenen Stil; label=true schreibt h_a, s_a, w_alpha dazu
local function coreline(f, O, cmd, args, style)
  C[cmd].run(f, args, { construct = O.construct, label = O.label or "false", labels = O.labels, marks = "false", foot = O.foot, rest = style })
end
local function around(P, i) return { P[i], P[i % 3 + 1], P[(i + 1) % 3 + 1] } end
local function halves(f, P, M)
  for i = 1, 3 do
    f:tex("\\tkzMarkSegments[euclid mark, mark=" .. marks[i] .. ", size=3pt](" .. P[i % 3 + 1] .. "," .. M[i] .. " " .. M[i] .. "," .. P[(i + 1) % 3 + 1] .. ")")
  end
end
local function mediators(f, P, O, U, M, stepwise)
  for i = 1, 3 do
    local a, b = P[i % 3 + 1], P[(i + 1) % 3 + 1]
    if stepwise then f:next() end
    if yes(O.construct) then coreline(f, { construct = true, foot = O.foot, labels = O.labels }, "mediator", { a, b }, "euclid mediator")
    else
      local d = dist(M[i], U)
      if d > 0.05 then
        f:tex(("\\tkzDrawLine%s(%s,%s)"):format(opt("euclid mediator", ("add=%s and %s"):format(short(0.4 / d, 3), short(0.5 / d, 3))), M[i], U))
        E.square(f, a, M[i], U, 0.28)
      else                                           -- U liegt auf der Seite (rechter Winkel)
        local X = "K_" .. suffix(a, b)
        f:lua(("%s = %s + (%s - %s) * point:new(0, 0.2)"):format(z(X), z(M[i]), z(b), z(a))) f:new(X)
        f:tex("\\tkzDrawLine[euclid mediator, add=.4 and .4](" .. M[i] .. "," .. X .. ")")
        E.square(f, a, M[i], X, 0.28)
      end
    end
  end
end
local function altitudes(f, P, O, H, stepwise)
  for i = 1, 3 do
    if stepwise then f:next() end
    local a, h = P[i], "H_" .. suffix(P[i])
    if dist(a, H) > 1e-6 or i == 3 or angle(P[i % 3 + 1], a, P[(i + 1) % 3 + 1]) > 89.999 then coreline(f, O, "altitude", around(P, i), "euclid altitude") end
    -- bis zum Hoehenschnittpunkt verlaengern
    local l = dist(a, h)
    if dist(a, H) > 1e-6 and l > 1e-6 then
      local p, q, r = E.point(a), E.point(h), E.point(H)
      local t = ((r.re - p.re) * (q.re - p.re) + (r.im - p.im) * (q.im - p.im)) / (l * l)
      if t > 1 + 1e-6 then f:segment("euclid helper", h, H) elseif t < -1e-6 then f:segment("euclid helper", a, H) end
    end
  end
end
local function medians(f, P, O, M, stepwise)
  for i = 1, 3 do
    if stepwise then f:next() end
    coreline(f, O, "median", around(P, i), "euclid median")
  end
end
local function area(l) local s = (l[1] + l[2] + l[3]) / 2 return math.sqrt(s * (s - l[1]) * (s - l[2]) * (s - l[3])) end
local function low(f, list, M, r) -- Hilfspunkt fuer die Aussage: tiefste Stelle eines Kreises
  return function(O, lines, room)
    if not yes(O.statement) then return end
    local t = { table.unpack(list) }
    local y, x1, x2 = math.huge, math.huge, -math.huge
    for _, n in ipairs(t) do local p = E.point(n) y, x1, x2 = min(y, p.im), min(x1, p.re), max(x2, p.re) end
    if M then local p = E.point(M) y, x1, x2 = min(y, p.im - r), min(x1, p.re - r), max(x2, p.re + r) end
    f:tex(("\\node[euclid statement] at (%s,%s) {%s};"):format(short((x1 + x2) / 2, 3), short(y - (room or 0.5), 3), table.concat(lines, "\\\\")))
  end
end
local parts = E.trianglekeys
local function known(s) return D.set(parts .. ";statement;" .. s) end

--------------------------------------------------------------------------------
-- Umkreis, Inkreis, Ankreise
--------------------------------------------------------------------------------
C.circumcircle = { args = 3, free = true, known = known("lines;circle;radius;marks"), run = function(f, P, O)
  local q = f.q
  local T, l, text, find = base(f, P, O)
  local U = center(f, O, "U", T .. ".circumcenter")
  local M = mids(f, P)
  local r = dist(U, P[1])
  if on(O.lines) then
    mediators(f, P, O, U, M, true)
    if on(O.marks) and not yes(O.construct) then halves(f, P, M) end
  end
  f:next()
  if on(O.radius) then
    f:segment("euclid center radius", U, P[1])
    inside(f, U, P[1], quantity(f, text, find, "R", "R", E.length(q, r)), P[2], q.values, { out = true })
  end
  if on(O.circle) then f:next() circle(f, U, P[1], "euclid circumcircle", O.rest) end
  f.step = 1 corners(f, P, O, text)
  f.step = f.steps > 1 and f.steps - (on(O.circle) and 1 or 0) or 1
  mark(f, O, text, "U", gap(U, { P[1], M[1], M[2], M[3] }, M))
  f.step = f.steps
  low(f, P, on(O.circle) and U or nil, r)(O, { "$" .. over("U", corner(P, O, 1)) .. "=" .. over("U", corner(P, O, 2)) .. "=" .. over("U", corner(P, O, 3)) .. "=R" .. (q.values and next(find) == nil and eq(q, r) .. unit(q) or "") .. "$" }, 0.2)
end }

C.incircle = { args = 3, free = true, known = known("lines;circle;radius;contacts;marks"), run = function(f, P, O)
  local q = f.q
  local T, l, text, find = base(f, P, O)
  local I = center(f, O, "I", T .. ".incenter")
  local arcs = { "l", "ll", "lll" }
  if on(O.lines) then
    for i = 1, 3 do
      f:next()
      coreline(f, O, "bisector", around(P, i), "euclid bisector")
      if on(O.marks) then
        local size = min(0.6, 0.35 * dist(P[i], I))
        f:angle(P[i % 3 + 1], P[i], I, { arc = arcs[i], size = size, right = false }) f:angle(I, P[i], P[(i + 1) % 3 + 1], { arc = arcs[i], size = size, right = false })
      end
    end
  end
  f:next()
  local X = projections(f, P, I, id(O, "T"))
  local r = dist(I, X[3])
  for i = 1, 3 do
    if on(O.contacts) or i == 3 and on(O.radius) then
      f:segment("euclid center radius", I, X[i]) E.square(f, P[i % 3 + 1], X[i], I, 0.22)
    end
  end
  if on(O.radius) then inside(f, I, X[3], quantity(f, text, find, "r", "r", E.length(q, r)), P[1], false) end
  if on(O.circle) then f:next() circle(f, I, X[3], "euclid incircle", O.rest) end
  if on(O.contacts) then
    f:points("euclid helper point", X[1], X[2], X[3])
    for i = 1, 3 do
      local n = "T_" .. (O.tag and O.plain[i] or P[i])
      if yes(O.contacts) or text(n) then f:pointlabel(X[i], text(n, "$" .. E.mathname(n) .. "$"), E.side(dir(I, X[i]))) end
    end
  end
  f.step = 1 corners(f, P, O, text)
  f.step = f.steps
  mark(f, O, text, "I", gap(I, { P[1], P[2], P[3], X[1], X[2], X[3] }))
  low(f, P)(O, { "$r=\\dfrac{2F}{a+b+c}" .. (q.values and next(find) == nil and eq(q, r) .. unit(q) or "") .. "$" })
end }

C.excircles = { args = 3, free = true, known = known("side;lines;radius;incircle"), run = function(f, P, O)
  local q = f.q
  local T, l, text, find = base(f, P, O, { a = "2.1", b = "1.9", c = "2.5" })
  local want = {}
  local s = given(O.side) or "all"
  if s == "all" then want = { true, true, true } else
    for _, n in ipairs(K.splittop(K.stripbraces(s))) do
      local i = ({ a = 1, b = 2, c = 3 })[trim(n)] or fail("side: a, b, c oder all, nicht " .. trim(n))
      want[i] = true
    end
  end
  local X, J = {}, {}
  local ext = {}
  for i = 1, 3 do if want[i] then
    f:lua(("%s = %s:excenter(%s)"):format(z("I_" .. suffix(P[i])), T, z(P[i])))
    J[i] = "I_" .. suffix(P[i]) f:new(J[i])
    local t = {}
    for j = 1, 3 do
      t[j] = "T_" .. suffix(P[i], P[j])
      f:lua(z(t[j]) .. " = " .. f:line(P[j % 3 + 1], P[(j + 1) % 3 + 1]) .. ":projection(" .. z(J[i]) .. ")") f:new(t[j])
    end
    X[i] = t
  end end
  -- Seiten bis hinter die Beruehrpunkte verlaengern
  for j = 1, 3 do
    local a, b = P[j % 3 + 1], P[(j + 1) % 3 + 1]
    local u, v = 0, 0
    for i = 1, 3 do if want[i] and i ~= j then
      local t = X[i][j]
      if dist(b, t) < dist(a, t) then v = max(v, dist(b, t) + 0.5) else u = max(u, dist(a, t) + 0.5) end
    end end
    local d = dist(a, b)
    if u + v > 0 then f:tex(("\\tkzDrawLine%s(%s,%s)"):format(opt("euclid helper", ("add=%s and %s"):format(short(u / d, 3), short(v / d, 3))), a, b)) end
  end
  if yes(O.incircle) then
    f:next()
    center(f, O, "I", T .. ".incenter")
    local t = projections(f, P, "I", "T")
    circle(f, "I", t[3], "euclid incircle")
    mark(f, O, text, "I", "right")
  end
  local y, low_, lowr = math.huge, nil, 0
  for i = 1, 3 do if want[i] then
    f:next()
    local a, b, c = P[i], P[i % 3 + 1], P[(i + 1) % 3 + 1]
    if on(O.lines) then for _, p in ipairs({ a, b, c }) do f:segment("euclid bisector", p, J[i]) end end
    local r = dist(J[i], X[i][i])
    circle(f, J[i], X[i][i], "euclid excircle", O.rest)
    if on(O.radius) then
      f:segment("euclid center radius", J[i], X[i][i])
      E.square(f, b, X[i][i], J[i], 0.18)
      local k = "r" .. sides[i]
      inside(f, J[i], X[i][i], quantity(f, text, find, k, "r_" .. sides[i], E.length(q, r)), b, q.values, { out = true })
    end
    f:points(nil, J[i])
    f:points("euclid helper point", table.unpack(X[i]))
    f:pointname(J[i], text, E.side(dir(a, J[i])))
    if E.point(J[i]).im - r < y then y, low_, lowr = E.point(J[i]).im - r, J[i], r end
  end end
  f.step = 1 corners(f, P, O, text)
  f.step = f.steps
  local names = {}
  for i = 1, 3 do if want[i] then
    local n = sides[i]
    names[#names + 1] = "$r_" .. n .. "=\\dfrac{F}{s-" .. n .. "}" .. (q.values and next(find) == nil and eq(q, dist(J[i], X[i][i])) .. unit(q) or "") .. "$"
  end end
  low(f, P, low_, lowr)(O, { table.concat(names, "\\quad ") }, 0.2)
end }

--------------------------------------------------------------------------------
-- Schwerpunkt, Hoehenschnittpunkt
--------------------------------------------------------------------------------
C.centroid = { args = 3, free = true, known = known("lines;parts;marks"), run = function(f, P, O)
  local q = f.q
  local T, l, text, find = base(f, P, O)
  local S = center(f, O, "S", T .. ".centroid")
  local M = mids(f, P)
  if on(O.lines) then
    medians(f, P, O, M, true)
    if on(O.marks) then halves(f, P, M) end
  end
  f:next()
  if yes(O.parts) or q.values or next(find) then
    f:segment("euclid long part", P[1], S) f:segment("euclid short part", S, M[1])
    inside(f, P[1], S, quantity(f, text, find, "long", "2x", E.length(q, dist(P[1], S))), P[2], q.values)
    inside(f, S, M[1], quantity(f, text, find, "short", "x", E.length(q, dist(S, M[1]))), P[2], q.values)
  end
  f.step = 1 corners(f, P, O, text)
  f.step = f.steps
  mark(f, O, text, "S", gap(S, { P[1], P[2], P[3], M[1], M[2], M[3] }))
  low(f, P)(O, { "$" .. over(corner(P, O, 1), "S") .. ":" .. over("S", E.mathname(O.tag and "M_BC" or M[1])) .. "=2:1$" })
end }

C.orthocenter = { args = 3, free = true, known = known("lines"), run = function(f, P, O)
  local T, l, text, find = base(f, P, O)
  local H = center(f, O, "H", T .. ".orthocenter")
  local F = feet(f, P)
  if on(O.lines) then altitudes(f, P, O, H, true) end
  f:next()
  f.step = 1 corners(f, P, O, text)
  f.step = f.steps
  local at
  for i, p in ipairs(P) do -- rechter Winkel: H ist die Ecke
    if dist(p, H) < 1e-6 then
      local c, a, b = E.point(p), E.point(P[i % 3 + 1]), E.point(P[(i + 1) % 3 + 1])
      at = E.side(math.atan(2 * c.im - a.im - b.im, 2 * c.re - a.re - b.re) - math.pi / 4)
    end
  end
  mark(f, O, text, "H", at or gap(H, { P[1], P[2], P[3], F[1], F[2], F[3] }))
  local list = { P[1], P[2], P[3], H }
  low(f, list)(O, { de(f) and "Die drei Höhen schneiden sich in $H$." or "The three altitudes meet in $H$." })
end }

--------------------------------------------------------------------------------
-- Euler-Gerade, Feuerbachkreis
--------------------------------------------------------------------------------
local function wide(l) return max(l[1], l[2], l[3]) - min(l[1], l[2], l[3]) > 1e-3 end
C.eulerline = { args = 3, free = true, known = known("guides;parts;incenter;circles;center"), run = function(f, P, O)
  local q = f.q
  local T, l, text, find = base(f, P, O, { a = "5.2", b = "3.5", c = "5" })
  if not wide(l) then fail("Im gleichseitigen Dreieck fallen H, S und U zusammen: es gibt keine Euler-Gerade") end
  local U, S, H = center(f, O, "U", T .. ".circumcenter"), center(f, O, "S", T .. ".centroid"), center(f, O, "H", T .. ".orthocenter")
  local N = center(f, O, "N", T .. ".eulercenter")
  local want = set(O.guides == true and "all" or O.guides)
  for k in pairs(want) do if not ({ all = 1, altitudes = 1, medians = 1, mediators = 1 })[k] then fail("guides: altitudes, medians, mediators oder all, nicht " .. k) end end
  local M = mids(f, P)
  if want.all or want.altitudes then f:next() altitudes(f, P, { labels = O.labels, label = O.label }, H) end
  if want.all or want.medians then f:next() medians(f, P, { labels = O.labels, label = O.label }, M) end
  if want.all or want.mediators then f:next() mediators(f, P, { labels = O.labels, label = O.label }, U, M) end
  if yes(O.circles) then
    f:next()
    circle(f, U, P[1], "euclid circumcircle") circle(f, N, M[1], "euclid nine point circle")
  end
  f:next()
  local d = dist(H, U)
  local e = short(max(1.1, 0.25 * d) / d, 3)
  f:tex(("\\tkzDrawLine%s(%s,%s)"):format(opt("euclid euler line", "add=" .. e .. " and " .. e, O.rest), H, U))
  if yes(O.parts) or q.values or next(find) then
    f:next()
    f:segment("euclid long part", H, S) f:segment("euclid short part", S, U)
    local long = q.values or next(find) ~= nil
    local t1 = quantity(f, text, find, "HS", long and over("H", "S") or "2x", E.length(q, dist(H, S)))
    local t2 = quantity(f, text, find, "SU", long and over("S", "U") or "x", E.length(q, dist(S, U)))
    if long then
      if t1 then f:measure(H, S, 0.75, t1) end
      if t2 then f:measure(S, U, -0.75, t2) end
    else f:segmentlabel(U, S, t2) f:segmentlabel(S, H, t1) end
  end
  f.step = 1 corners(f, P, O, text)
  f.step = f.steps
  -- Namen quer zur Geraden
  local w = dir(H, U) + math.pi / 2
  mark(f, O, text, "H", E.side(w)) mark(f, O, text, "S", E.side(w)) mark(f, O, text, "U", E.side(w))
  if K.bool(O.center, yes(O.circles)) then mark(f, O, text, "N", E.side(w + math.pi)) end
  if yes(O.incenter) then
    center(f, O, "I", T .. ".incenter")
    mark(f, O, text, "I", E.side(cross(H, U, "I") > 0 and w or w + math.pi))
  end
  local list = { P[1], P[2], P[3], H, U }
  low(f, list, yes(O.circles) and U or nil, dist(U, P[1]))(O, { "$" .. over("H", "S") .. ":" .. over("S", "U") .. "=2:1$" }, yes(O.circles) and 0.2 or 0.5)
end }

C.ninepointcircle = { args = 3, free = true, known = known("lines;tangent;center;radius;marks"), run = function(f, P, O)
  local q = f.q
  local touch = given(O.tangent) or (O.tangent == true and "incircle") or "none"
  if touch ~= "none" and touch ~= "incircle" and touch ~= "all" and touch ~= "false" then fail("tangent: none, incircle oder all, nicht " .. touch) end
  local all = touch == "all"
  local T, l, text, find = base(f, P, O, all and { a = "2.3", b = "1.9", c = "2.6" } or { a = "5.1", b = "4", c = "5.6" })
  local H, N = center(f, O, "H", T .. ".orthocenter"), center(f, O, "N", T .. ".eulercenter")
  local M = mids(f, P)
  local r = dist(N, M[1])
  local function put(list)
    f:points("euclid point, euclid nine point circle", table.unpack(list))
    if all then return end
    for _, n in ipairs(list) do f:pointname(n, text, E.side(dir(N, n))) end
  end
  if on(O.marks) and not all then halves(f, P, M) end
  put(M)
  f:next()
  local F = feet(f, P)
  if K.bool(O.lines, not all) then altitudes(f, P, { labels = O.labels, label = O.label }, H) end
  put(F)
  f:next()
  local V = {}
  for i = 1, 3 do
    V[i] = "E_" .. suffix(P[i])
    f:lua(("%s = 0.5 * (%s + %s)"):format(z(V[i]), z(P[i]), z(H))) f:new(V[i])
  end
  put(V)
  if not all then mark(f, O, text, "H", gap(H, { P[1], P[2], P[3], F[1], F[2], F[3] })) end
  f:next()
  circle(f, N, M[1], "euclid nine point circle", O.rest)
  if yes(O.radius) then
    f:segment("euclid center radius", N, M[3])
    f:segmentlabel(N, M[3], quantity(f, text, find, "rho", "\\varrho", E.length(q, r)), P[1])
  end
  if K.bool(O.center, not all) then mark(f, O, text, "N", wide(l) and E.side(dir(H, N) - math.pi / 2) or "below") end
  local list, lowr = N, r
  if touch == "incircle" or all then
    f:next()
    if not wide(l) then fail("Im gleichseitigen Dreieck ist der Inkreis der Feuerbachkreis") end
    center(f, O, "I", T .. ".incenter")
    local X = projections(f, P, "I", "T")
    circle(f, "I", X[3], "euclid incircle")
    -- Beruehrpunkt auf der Geraden durch die Mittelpunkte
    local function contact(n, I)
      f:lua(("%s = %s + %s * (%s - %s)"):format(z(n), z(N), number(r / dist(N, I)), z(I), z(N))) f:new(n)
      f:points("euclid point", n)
      f:pointname(n, text, E.side(dir(N, n) + (n == "F_I" and all and math.pi or 0)))
    end
    contact("F_I", "I")
    if not all then mark(f, O, text, "I", E.side(dir("F_I", "I"))) end
    if all then
      for i = 1, 3 do
        local J = "I_" .. suffix(P[i])
        f:lua(("%s = %s:excenter(%s)"):format(z(J), T, z(P[i]))) f:new(J)
        local t = "T_" .. suffix(P[i], P[i])
        f:lua(z(t) .. " = " .. f:line(P[i % 3 + 1], P[(i + 1) % 3 + 1]) .. ":projection(" .. z(J) .. ")") f:new(t)
        circle(f, J, t, "euclid excircle")
        f:points(nil, J) f:pointname(J, text, E.side(dir(P[i], J)))
        contact("F_" .. suffix(P[i]), J)
        if E.point(J).im - dist(J, t) < E.point(list).im - lowr then list, lowr = J, dist(J, t) end
      end
    end
  end
  f.step = 1 corners(f, P, O, text)
  f.step = f.steps
  local R = dist(P[1], N) and l[1] * l[2] * l[3] / (4 * area(l))
  low(f, P, list, lowr)(O, { "$\\varrho=\\tfrac12R" .. (q.values and next(find) == nil and eq(q, R / 2) .. unit(q) or "") .. "$" }, 0.35)
end }

--------------------------------------------------------------------------------
-- drei Dreiecke nebeneinander
--------------------------------------------------------------------------------
local compare = { circumcircle = "circumcircle", incircle = "incircle", centroid = "centroid", orthocenter = "orthocenter", eulerline = "eulerline" }
C.comparetriangles = { args = 3, free = true, known = D.set("kind;angles;a;b;gap;at;caption;lines"), run = function(f, P, O)
  local kind = compare[given(O.kind) or "orthocenter"] or fail("kind: circumcircle, incircle, centroid, orthocenter oder eulerline, nicht " .. tostring(O.kind))
  local w = {}
  for _, s in ipairs(K.splittop(K.stripbraces(given(O.angles) or "65,90,120"))) do
    local x = num(s)
    if not x or x <= 0 or x >= 180 then fail("angles: Winkel zwischen 0 und 180 Grad erwartet") end
    w[#w + 1] = x
  end
  local a, b = num(O.a, 2), num(O.b, kind == "eulerline" and 3 or 2.5)
  local t = given(O.at) and K.splittop(O.at:match("^%((.*)%)$") or O.at) or { 0, 0 }
  local x, y0 = num(t[1], 0), num(t[2], 0)
  local bottom = y0
  local info = {}
  local total = 1
  for i, g in ipairs(w) do
    -- Ausdehnung links und rechts der Ecke A
    local c = math.sqrt(a * a + b * b - 2 * a * b * math.cos(rad(g)))
    local al = math.acos((b * b + c * c - a * a) / (2 * b * c))
    local cx, cy = b * math.cos(al), b * math.sin(al)
    local hy = cx * (c - cx) / cy                      -- H liegt ueber dem Fusspunkt von C
    local uy, R = (cy - hy) / 2, c / (2 * math.sin(rad(g)))
    local x1, x2, y1 = 0, c, 0
    if kind == "circumcircle" then x1, x2, y1 = min(0, c / 2 - R), max(c, c / 2 + R), min(0, uy - R)
    elseif kind == "eulerline" then
      x1, x2 = min(x1, cx - 0.9, c / 2 - 0.9), max(x2, cx + 0.9, c / 2 + 0.9)
      y1 = min(0, uy - 1.1)
    end
    info[i] = { x = x - x1, g = g, mid = x + (x2 - x1) / 2 }
    x = x + x2 - x1 + num(O.gap, 0.9)
    bottom = min(bottom, y0 + y1)
  end
  for i, e in ipairs(info) do
    local tag = "_" .. i
    local Q = {}
    for j = 1, 3 do Q[j] = P[j] .. (P[j]:find("_") and "" or "_") .. i end
    local o = { a = number(a), b = number(b), gamma = number(e.g), at = "(" .. number(e.x) .. "," .. number(y0) .. ")",
      tag = tag, plain = P, labels = O.labels, lines = O.lines, marks = "false", radius = "false", contacts = "false", rest = O.rest, label = "false" }
    C[kind].run(f, Q, o)
    f.step = i > 1 and i or 1
  end
  f.step = f.steps
  local text = E.labeller(O)
  if on(O.caption) then
    for i, e in ipairs(info) do
      local k = abs(e.g - 90) < 1e-6 and 2 or 0
      if k == 0 then
        local c = math.sqrt(a * a + b * b - 2 * a * b * math.cos(rad(e.g)))
        k = max(e.g, deg(math.acos((b * b + c * c - a * a) / (2 * b * c))), deg(math.acos((a * a + c * c - b * b) / (2 * a * c))))
        k = abs(k - 90) < 1e-6 and 2 or k > 90 and 3 or 1
      end
      local word = text(({ "acute", "right", "obtuse" })[k], (de(f) and { "spitzwinklig", "rechtwinklig", "stumpfwinklig" } or { "acute", "right-angled", "obtuse" })[k])
      if word then f:tex(("\\node[euclid statement] at (%s,%s) {%s};"):format(short(e.mid, 3), short(bottom - 0.45, 3), word)) end
    end
  end
end }

--------------------------------------------------------------------------------
-- einbeschriebene Dreiecke
--------------------------------------------------------------------------------
C.inscribedtriangle = { args = 3, free = true, known = known("kind;lines;angles;marks"), run = function(f, P, O)
  local q = f.q
  local kind = given(O.kind) or "medial"
  if not ({ medial = 1, orthic = 1, contact = 1, incentral = 1 })[kind] then fail("kind: medial, orthic, contact oder incentral, nicht " .. kind) end
  local T, l, text, find = base(f, P, O)
  local X, lines
  local pick = function(a, b) return { de(f) and a or b } end
  f:next()
  local plain = { labels = O.labels, label = O.label }
  local show = on(O.lines)
  if kind == "medial" then
    X = mids(f, P)
    if on(O.marks) then halves(f, P, X) end
    lines = { de(f) and "vier deckungsgleiche Dreiecke" or "four congruent triangles" }
  elseif kind == "orthic" then
    for i = 1, 3 do if angle(P[i % 3 + 1], P[i], P[(i + 1) % 3 + 1]) > 89.999 then fail("Das Hoehenfusspunktdreieck liegt nur im spitzwinkligen Dreieck innen") end end
    X = feet(f, P)
    center(f, O, "H", T .. ".orthocenter")
    if show then altitudes(f, P, plain, "H") end
    lines = { de(f) and "Die Höhen halbieren die Winkel des Dreiecks." or "The altitudes bisect the angles of the triangle." }
  else
    center(f, O, "I", T .. ".incenter")
    if kind == "contact" then
      X = projections(f, P, "I", "T")
      lines = pick("Die Ecken sind die Berührpunkte des Inkreises.", "The vertices are the points of contact of the incircle.")
      if show then
        circle(f, "I", X[1], "euclid incircle")
        for i = 1, 3 do f:segment("euclid center radius", "I", X[i]) E.square(f, P[i % 3 + 1], X[i], "I", 0.2) end
      end
    else
      X = {}
      lines = pick("Die Ecken liegen auf den Winkelhalbierenden.", "The vertices lie on the angle bisectors.")
      for i = 1, 3 do
        X[i] = "W_" .. suffix(P[i])
        local t = around(P, i)
        f:lua(z(X[i]) .. " = " .. f:triangle(t[1], t[2], t[3]) .. ":bisector().pb") f:new(X[i])
      end
      if show then for i = 1, 3 do coreline(f, plain, "bisector", around(P, i), "euclid bisector") end end
    end
  end
  f:next()
  local at = #f.lines + 1
  E.fill(f, "euclid inscribed area", X[1], X[2], X[3])
  -- die Flaeche liegt unter allen Linien
  table.insert(f.lines, 1, table.remove(f.lines, at))
  E.outline(f, opt("euclid inscribed side", O.rest):sub(2, -2), X[1], X[2], X[3])
  if yes(O.angles) and kind == "orthic" then
    local arcs = { "l", "ll", "lll" }
    for i = 1, 3 do
      local a, b = X[i % 3 + 1], X[(i + 1) % 3 + 1]
      f:angle(a, X[i], P[i], { arc = arcs[i], right = false, size = 0.45 }) f:angle(P[i], X[i], b, { arc = arcs[i], right = false, size = 0.45 })
    end
  end
  f:points(nil, X[1], X[2], X[3])
  f.step = 1 corners(f, P, O, text)
  f.step = f.steps
  for i = 1, 3 do f:pointname(X[i], text, E.side(dir(P[i % 3 + 1], P[(i + 1) % 3 + 1]) + (cross(P[1], P[2], P[3]) > 0 and -1 or 1) * math.pi / 2)) end
  if kind ~= "medial" and show then
    local n = kind == "orthic" and "H" or "I"
    mark(f, O, text, n, gap(n, { P[1], P[2], P[3], X[1], X[2], X[3] }))
  end
  if q.values or find.ratio then
    local k = abs(cross(X[1], X[2], X[3]) / cross(P[1], P[2], P[3]))
    lines[#lines + 1] = "$F':F" .. (find.ratio and "=" .. (q.solutions and "\\textcolor{red!75!black}{" .. E.show(q, k) .. "}" or "{?}") or eq(q, k)) .. "$"
  end
  low(f, P)(O, lines, 0.6)
end }

--------------------------------------------------------------------------------
-- Fermat, Gergonne, Nagel, Lemoine
--------------------------------------------------------------------------------
local pointnames = { fermat = "F", gergonne = "G", nagel = "N_a", lemoine = "L" }
C.trianglepoint = { args = 3, free = true, known = known("kind;lines;circles;angles"), run = function(f, P, O)
  local q = f.q
  local kind = given(O.kind) or "fermat"
  local n = pointnames[kind] or fail("kind: fermat, gergonne, nagel oder lemoine, nicht " .. kind)
  local T, l, text, find = base(f, P, O, (kind == "fermat" or kind == "nagel" and yes(O.circles)) and { a = "2.9", b = "2.5", c = "3.3" } or nil)
  local ccw = cross(P[1], P[2], P[3]) > 0
  local lines, X = nil, {}
  local extra = {}
  if kind == "fermat" then
    for i = 1, 3 do if angle(P[i % 3 + 1], P[i], P[(i + 1) % 3 + 1]) >= 119.99 then fail("Ab einem Winkel von 120 Grad ist diese Ecke selbst der Fermat-Punkt") end end
    -- gleichseitige Dreiecke nach aussen
    for i = 1, 3 do
      local a, b = P[i % 3 + 1], P[(i + 1) % 3 + 1]
      X[i] = "D_" .. suffix(P[i])
      f:lua(("%s = %s + (%s - %s) * point:polar_deg(1, %s)"):format(z(X[i]), z(a), z(b), z(a), ccw and "-60" or "60")) f:new(X[i])
      f:next()
      f:tex("\\tkzDrawPolySeg[euclid helper](" .. a .. "," .. X[i] .. "," .. b .. ")")
      f:points("euclid helper point", X[i])
      f:pointname(X[i], text, E.side(dir(P[i], X[i])))
      extra[#extra + 1] = X[i]
    end
    f:lua(("%s = intersection(%s, %s)"):format(z(n), f:line(P[1], X[1]), f:line(P[2], X[2]))) f:new(n)
    f:next()
    if on(O.lines) then for i = 1, 3 do f:segment("euclid line", P[i], X[i], O.rest) end end
    if on(O.angles) then
      for i = 1, 3 do f:angle(P[i], n, P[i % 3 + 1], { text = text("angle" .. i, nil), fill = ({ "euclid first angle", "euclid second angle", "euclid third angle" })[i], size = 0.38 }) end
    end
    lines = { "$" .. over(E.mathname(P[1]), "F") .. "+" .. over(E.mathname(P[2]), "F") .. "+" .. over(E.mathname(P[3]), "F") .. (de(f) and "$ ist am kleinsten" or "$ is smallest"), de(f) and "Bei $F$ sind alle drei Winkel $120^\\circ$ groß." or "All three angles at $F$ are $120^\\circ$." }
    if q.values then lines[1] = lines[1]:gsub("%$ i", function() return eq(q, dist(P[1], X[1])) .. unit(q) .. "$ i" end) end
  elseif kind == "gergonne" or kind == "nagel" then
    f:next()
    if kind == "gergonne" then
      center(f, O, "I", T .. ".incenter")
      X = projections(f, P, "I", "T")
      if on(O.circles) then circle(f, "I", X[1], "euclid incircle") end
      f:lua(z(n) .. " = " .. T .. ":gergonne_point()")
      lines = { de(f) and "Ecktransversalen zu den Berührpunkten des Inkreises" or "cevians to the points of contact of the incircle" }
    else
      for i = 1, 3 do
        local J, t = "I_" .. suffix(P[i]), "T_" .. suffix(P[i], P[i])
        f:lua(("%s = %s:excenter(%s)"):format(z(J), T, z(P[i])))
        f:lua(z(t) .. " = " .. f:line(P[i % 3 + 1], P[(i + 1) % 3 + 1]) .. ":projection(" .. z(J) .. ")") f:new(J, t)
        X[i] = t
        if yes(O.circles) then circle(f, J, t, "euclid excircle") f:points(nil, J) f:pointname(J, text, E.side(dir(P[i], J))) end
      end
      f:lua(z(n) .. " = " .. T .. ":nagel_point()")
      lines = { de(f) and "Ecktransversalen zu den Berührpunkten der Ankreise" or "cevians to the points of contact of the excircles" }
    end
    f:new(n)
    f:points("euclid helper point", X[1], X[2], X[3])
    if not (kind == "nagel" and yes(O.circles)) then
      for i = 1, 3 do f:pointname(X[i], text, E.side(dir(P[i % 3 + 1], P[(i + 1) % 3 + 1]) + (ccw and -1 or 1) * math.pi / 2)) end
    end
    f:next()
    if on(O.lines) then for i = 1, 3 do f:segment("euclid line", P[i], X[i], O.rest) end end
  else
    local M = mids(f, P)
    center(f, O, "I", T .. ".incenter")
    f:lua(z(n) .. " = " .. T .. ":symmedian_point()") f:new(n)
    f:next()
    for i = 1, 3 do f:segment("euclid median", P[i], M[i]) end
    f:next()
    for i = 1, 3 do
      X[i] = "L_" .. suffix(P[i])
      f:lua(("%s = intersection(%s, %s)"):format(z(X[i]), f:line(P[i], n), f:line(P[i % 3 + 1], P[(i + 1) % 3 + 1]))) f:new(X[i])
      if on(O.lines) then f:segment("euclid line", P[i], X[i], O.rest) end
      if on(O.angles) then
        -- gleiche Winkel zwischen Seite und Seitenhalbierender sowie Symmediane und anderer Seite
        local a, b = P[i % 3 + 1], P[(i + 1) % 3 + 1]
        local arc = ({ "l", "ll", "lll" })[i]
        local u, v = a, b
        if angle(a, P[i], M[i]) > angle(a, P[i], X[i]) then u, v = b, a end
        if angle(u, P[i], M[i]) > 1 then
          f:angle(u, P[i], M[i], { arc = arc, right = false, size = 0.8 }) f:angle(v, P[i], X[i], { arc = arc, right = false, size = 0.8 })
        end
      end
    end
    f:points("euclid helper point", X[1], X[2], X[3])
    lines = { de(f) and "Seitenhalbierende, an den Winkelhalbierenden gespiegelt" or "medians reflected in the angle bisectors" }
  end
  f.step = 1 corners(f, P, O, text)
  f.step = f.steps
  mark(f, O, text, n, gap(n, { P[1], P[2], P[3], X[1], X[2], X[3] }))
  local M, r
  if kind == "nagel" and yes(O.circles) then
    local y = math.huge
    for i = 1, 3 do
      local J = "I_" .. suffix(P[i])
      if E.point(J).im - dist(J, X[i]) < y then M, r = J, dist(J, X[i]) y = E.point(J).im - r end
    end
  end
  low(f, { P[1], P[2], P[3], table.unpack(extra) }, M, r)(O, lines, M and 0.2 or 0.6)
end }
return E
