-- hhgym-euclid-loci.lua -- Ortslinien und Gebiete (Bibliothek loci)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
local E = require("hhgym-euclid")
local K = require("hhgym-base")
local D = require("hhgym-base-draw")
local key, number, short, opt = E.key, E.number, E.short, E.opt
local dist, dir, cross = E.dist, E.dir, E.cross
local num, trim = D.reader("hhgym-euclid").num, K.trim
local rad, deg, abs, min, max, sqrt, pi = math.rad, math.deg, math.abs, math.min, math.max, math.sqrt, math.pi
local set, quantity, list, present, polar, low, gap = E.findset, E.quantity, E.list, E.present, E.polar, E.low, E.gap
local C = E.commands
local function fail(s) error(s, 0) end
local function z(n) return "z." .. key(n) end
local function yes(v) return K.bool(v, false) end
local function given(v) return v ~= nil and v ~= true and tostring(v) or nil end
local function say(f, de, en) return f.q.lang == "de" and de or en end
local function over(a, b) return "\\overline{" .. E.mathname(a) .. E.mathname(b) .. "}" end
local function put(f, n, from, x, y) f:lua(("%s = %s + point:new(%s, %s)"):format(z(n), from, number(x), number(y))) f:new(n) end
local function circle(f, M, A, style, rest) f:tex("\\tkzDrawCircle" .. opt(style, rest) .. "(" .. M .. "," .. A .. ")") end
local function ticks(f, k, ...)
  local t = {}
  for _, s in ipairs({ ... }) do t[#t + 1] = s[1] .. "," .. s[2] end
  f:tex("\\tkzMarkSegments[euclid mark, mark=" .. k .. ", size=3pt](" .. table.concat(t, " ") .. ")")
end
local function positive(O, k, default)
  local x = num(O[k], default)
  if x <= 0 then fail(k .. " muss positiv sein") end
  return x
end

--------------------------------------------------------------------------------
-- einfache Ortslinien
--------------------------------------------------------------------------------
-- Jede Funktion zeichnet Schritt 1 (Gegebenes) und ergibt samples(i, n), draw() und die Aussage.
local loci = {}
-- Beispielpunkte liegen bei t = 1/(n+1) ... n/(n+1) auf der Laenge
local function spread(i, n) return i / (n + 1) end
local function dot(f, p, where, style) f:points(style, p) f:pointname(p, f.text, where) end
-- Gerade mit Namen am rechten Ende
local function givenline(f, A, B, name)
  f:segment("euclid side", A, B)
  local t = f.text(name, "$" .. name .. "$")
  if t then f:tex("\\tkzLabelPoint[euclid label, right](" .. B .. "){" .. t .. "}") end
end
local function dlabel(f, O, d) return quantity(f, f.text, f.find, "d", "d", E.length(f.q, d)) end
local function sample(f, X) f:points("euclid sample point", X) end
-- Strecke zum Beispielpunkt; nur die erste traegt den Text d
local function ray(f, A, X, i, t, side) f:segment("euclid sample", A, X) if i == 1 and t then f:segmentlabel(A, X, t, side) end end

function loci.point(f, O, o, n)
  local d = positive(O, "distance", 1.8)
  f:lua("z.P = " .. o) f:new("P")
  dot(f, "P", "below left")
  return function(i) local X = "X_" .. i polar(f, X, "P", d, 360 * (i - 1) / n + 25) ray(f, "P", X, i, dlabel(f, O, d)) sample(f, X) end,
    function()
      f:lua(("z.R = z.P + point:new(%s, 0)"):format(number(d))) f:new("R")
      circle(f, "P", "R", "euclid locus line", O.rest)
    end,
    say(f, "Kreis um $P$ mit dem Radius $d$", "circle around $P$ with radius $d$"), { "P" }, "P", d
end
function loci.circle(f, O, o, n)
  local d, r = positive(O, "distance", 0.7), positive(O, "radius", 1.6)
  f:lua("z.M = " .. o) f:lua(("z.R = z.M + point:new(%s, 0)"):format(number(r))) f:new("M", "R")
  circle(f, "M", "R", "euclid side") dot(f, "M", "below left")
  local two = r - d > 1e-6
  return function(i)
      local w = 360 * (i - 1) / n + 25
      polar(f, "Y_" .. i, "M", r, w) polar(f, "X_" .. i, "M", r + d, w) ray(f, "Y_" .. i, "X_" .. i, i, dlabel(f, O, d)) sample(f, "X_" .. i)
      if two then polar(f, "Z_" .. i, "M", r - d, w) f:segment("euclid sample", "Y_" .. i, "Z_" .. i) sample(f, "Z_" .. i) end
    end,
    function()
      polar(f, "S", "M", r + d, 0) circle(f, "M", "S", "euclid locus line", O.rest)
      if two then polar(f, "T", "M", r - d, 0) circle(f, "M", "T", "euclid locus line", O.rest) end
    end,
    two and say(f, "zwei Kreise um $M$ mit den Radien $r+d$ und $r-d$", "two circles around $M$ with radii $r+d$ and $r-d$")
      or say(f, "Kreis um $M$ mit dem Radius $r+d$", "circle around $M$ with radius $r+d$"), { "M" }, "M", r + d
end
local function strip(f, O, o, n, closed)
  local d, a = positive(O, "distance", closed and 1.1 or 1), positive(O, "length", closed and 3.4 or 5)
  f:lua("z.A = " .. o) f:new("A") put(f, "B", "z.A", a, 0)
  if closed then f:segment("euclid side", "A", "B") dot(f, "A", "left") dot(f, "B", "right") else givenline(f, "A", "B", "g") end
  return function(i)
      local x = a * spread(i, n)
      put(f, "Y_" .. i, "z.A", x, 0) put(f, "X_" .. i, "z.A", x, d) put(f, "Z_" .. i, "z.A", x, -d)
      ray(f, "Y_" .. i, "X_" .. i, i, dlabel(f, O, d), "A") f:segment("euclid sample", "Y_" .. i, "Z_" .. i)
      sample(f, "X_" .. i) sample(f, "Z_" .. i)
      E.square(f, "X_" .. i, "Y_" .. i, "B", min(0.25, 0.4 * d))
    end,
    function()
      put(f, "P", "z.A", 0, d) put(f, "Q", "z.B", 0, d) put(f, "R", "z.A", 0, -d) put(f, "S", "z.B", 0, -d)
      f:segment("euclid locus line", "P", "Q", O.rest) f:segment("euclid locus line", "R", "S", O.rest)
      if closed then
        f:tex("\\tkzDrawArc" .. opt("euclid locus line", O.rest) .. "(A,P)(R)") f:tex("\\tkzDrawArc" .. opt("euclid locus line", O.rest) .. "(B,S)(Q)")
      end
    end,
    closed and say(f, "zwei parallele Strecken und zwei Halbkreise", "two parallel segments and two semicircles")
      or say(f, "zwei Parallelen zu $g$ im Abstand $d$", "two parallels to $g$ at distance $d$"), closed and { "P", "Q", "R", "S", "A", "B" } or { "R", "S" }
end
function loci.line(f, O, o, n) return strip(f, O, o, n, false) end
function loci.segment(f, O, o, n) return strip(f, O, o, n, true) end
function loci.points(f, O, o, n)
  local a = positive(O, "length", 3.6)
  local h = 2.2
  f:lua("z.A = " .. o) f:new("A") put(f, "B", "z.A", a, 0)
  dot(f, "A", "left") dot(f, "B", "right")
  return function(i)
      local X = "X_" .. i
      put(f, X, "z.A", a / 2, 2 * h * spread(i, n) - h)
      f:segment("euclid sample", "A", X) f:segment("euclid sample", "B", X) sample(f, X)
      if dist("A", X) > a / 2 + 0.02 or n == 1 then ticks(f, ({ "|", "||", "|||" })[(i - 1) % 3 + 1], { "A", X }, { "B", X }) end
    end,
    function()
      put(f, "M", "z.A", a / 2, 0) put(f, "P", "z.M", 0, h) put(f, "Q", "z.M", 0, -h)
      f:segment("euclid helper", "A", "B") f:segment("euclid locus line", "P", "Q", O.rest) E.square(f, "B", "M", "P", 0.3)
    end,
    say(f, "Mittelsenkrechte von $" .. over("A", "B") .. "$", "perpendicular bisector of $" .. over("A", "B") .. "$"), { "A", "B", "Q" }
end
function loci.parallels(f, O, o, n)
  local a, d = positive(O, "length", 5), positive(O, "distance", 1.8)
  f:lua("z.A = " .. o) f:new("A") put(f, "B", "z.A", a, 0) put(f, "C", "z.A", 0, d) put(f, "D", "z.B", 0, d)
  givenline(f, "A", "B", "g") givenline(f, "C", "D", "h")
  return function(i)
      local x = a * spread(i, n)
      put(f, "Y_" .. i, "z.A", x, 0) put(f, "Z_" .. i, "z.C", x, 0) put(f, "X_" .. i, "z.A", x, d / 2)
      f:segment("euclid sample", "Y_" .. i, "Z_" .. i) sample(f, "X_" .. i) ticks(f, "|", { "Y_" .. i, "X_" .. i }, { "X_" .. i, "Z_" .. i })
    end,
    function() put(f, "P", "z.A", 0, d / 2) put(f, "Q", "z.B", 0, d / 2) f:segment("euclid locus line", "P", "Q", O.rest) end,
    say(f, "Mittelparallele von $g$ und $h$", "line halfway between $g$ and $h$"), { "A", "B" }
end
function loci.lines(f, O, o, n)
  local w, r = num(O.angle, 50), positive(O, "length", 5) / 2
  if w <= 0 or w >= 180 then fail("angle muss zwischen 0 und 180 Grad liegen") end
  f:lua("z.S = " .. o) f:new("S")
  polar(f, "A", "S", r, 180) polar(f, "B", "S", r, 0) polar(f, "C", "S", r, 180 + w) polar(f, "D", "S", r, w)
  givenline(f, "A", "B", "g") givenline(f, "C", "D", "h") dot(f, "S", E.side(rad(w / 2 - 90)))
  local function one(i, t, v) -- Beispielpunkt auf der Winkelhalbierenden, Lote auf g und h
    polar(f, "X_" .. i, "S", t, v)
    f:lua(("%s = %s:projection(%s)"):format(z("Y_" .. i), f:line("S", "B"), z("X_" .. i))) f:lua(("%s = %s:projection(%s)"):format(z("Z_" .. i), f:line("S", "D"), z("X_" .. i))) f:new("Y_" .. i, "Z_" .. i)
    for _, F in ipairs({ "Y_" .. i, "Z_" .. i }) do
      f:segment("euclid sample", "X_" .. i, F)
      if dist("X_" .. i, F) > 0.35 then E.square(f, "X_" .. i, F, "S", 0.2) end
    end
    ticks(f, ({ "|", "||", "|||" })[(i - 1) % 3 + 1], { "X_" .. i, "Y_" .. i }, { "X_" .. i, "Z_" .. i }) sample(f, "X_" .. i)
  end
  return function(i) -- abwechselnd auf beiden Winkelhalbierenden, Fusspunkte bleiben auf den Geraden
      local v = i % 2 == 1 and w / 2 or 90 + w / 2
      one(i, (0.92 - 0.3 * math.floor((i - 1) / 2)) * r, v)
    end,
    function()
      polar(f, "P", "S", r, w / 2) polar(f, "Q", "S", r, w / 2 + 180) polar(f, "R", "S", r, w / 2 + 90) polar(f, "T", "S", r, w / 2 - 90)
      f:segment("euclid locus line", "P", "Q", O.rest) f:segment("euclid locus line", "R", "T", O.rest) E.square(f, "P", "S", "R", 0.28)
    end,
    say(f, "die beiden Winkelhalbierenden, sie sind senkrecht zueinander", "the two angle bisectors, they are perpendicular"), { "S" }, "S", r
end
function loci.circles(f, O, o, n)
  local r = positive(O, "radius", 2)
  local s = r - positive(O, "distance", 1.2)
  if s <= 0 then fail("distance muss kleiner als radius sein") end
  f:lua("z.M = " .. o) f:new("M") polar(f, "R", "M", r, 0) polar(f, "S", "M", s, 0)
  circle(f, "M", "R", "euclid side") circle(f, "M", "S", "euclid side") dot(f, "M", "below left")
  return function(i)
      local w = 360 * (i - 1) / n + 25
      polar(f, "Y_" .. i, "M", s, w) polar(f, "Z_" .. i, "M", r, w) polar(f, "X_" .. i, "M", (r + s) / 2, w)
      f:segment("euclid sample", "Y_" .. i, "Z_" .. i) sample(f, "X_" .. i) ticks(f, "|", { "Y_" .. i, "X_" .. i }, { "X_" .. i, "Z_" .. i })
    end,
    function() polar(f, "T", "M", (r + s) / 2, 0) circle(f, "M", "T", "euclid locus line", O.rest) end,
    say(f, "Kreis um $M$, sein Radius ist das Mittel der beiden Radien", "circle around $M$, its radius is the mean of the two radii"), { "M" }, "M", r
end
function loci.parabola(f, O, o, n)
  local d, a = positive(O, "distance", 1.2), positive(O, "length", 5)
  f:lua("z.A = " .. o) f:new("A") put(f, "B", "z.A", a, 0) put(f, "F", "z.A", a / 2, d)
  givenline(f, "A", "B", "g") dot(f, "F", "above")
  local function y(x) return (x * x + d * d) / (2 * d) end
  return function(i)
      local x = 0.92 * a * (spread(i, n) - 0.5)
      if n % 2 == 1 and abs(x) < 1e-9 then x = 0 end
      put(f, "Y_" .. i, "z.A", a / 2 + x, 0) put(f, "X_" .. i, "z.A", a / 2 + x, y(x))
      f:segment("euclid sample", "F", "X_" .. i) f:segment("euclid sample", "X_" .. i, "Y_" .. i)
      if x ~= 0 then ticks(f, ({ "|", "||", "|||" })[(i - 1) % 3 + 1], { "F", "X_" .. i }, { "X_" .. i, "Y_" .. i }) end
      E.square(f, "X_" .. i, "Y_" .. i, x < 0 and "A" or "B", 0.2) sample(f, "X_" .. i)
    end,
    function() -- eine Parabel ist genau eine Bezierkurve
      local h = a / 2
      local c = y(h) - h * h / d * 2 / 3
      put(f, "P", "z.A", 0, y(h)) put(f, "Q", "z.B", 0, y(h)) put(f, "U", "z.A", h - h / 3, c) put(f, "V", "z.A", h + h / 3, c)
      f:tex("\\draw" .. opt("euclid locus line", O.rest) .. " (P) .. controls (U) and (V) .. (Q);")
    end,
    say(f, "Parabel mit dem Brennpunkt $F$ und der Leitlinie $g$", "parabola with focus $F$ and directrix $g$"), { "A", "B" }
end

C.locus = { raw = true, known = D.set("distance;radius;length;angle;samples;at;statement"), run = function(f, arg, O)
  local kind = trim(arg)
  local make = loci[kind] or fail("Ortslinie " .. kind .. " unbekannt (point, line, segment, circle, points, parallels, lines, circles, parabola)")
  f.text, f.find = E.labeller(O), set(O.find)
  if O.find == true then f.find = { d = true } end
  local n = num(O.samples, kind == "points" and 3 or kind == "parabola" and 4 or kind == "lines" and 2 or 3)
  if n < 0 or n > 40 or n % 1 ~= 0 then fail("samples: ganze Zahl von 0 bis 40 erwartet") end
  local example, draw, text, all, M, r = make(f, O, E.origin(O), n)
  if n > 0 then
    f:next()
    for i = 1, n do example(i) end
  end
  f:next()
  draw()
  low(f, all, M, r)(O, { text }, 0.4)
end }

--------------------------------------------------------------------------------
-- Gebiete aus Bedingungen
--------------------------------------------------------------------------------
-- Eine Bedingung: links Punkt oder Strecke, rechts Zahl oder dasselbe mit anderen Punkten.
-- A<3   Abstand zu A kleiner als 3        A<B   naeher an A als an B
-- AB<1  Abstand zur Strecke AB            AB<AC naeher an der Geraden AB als an AC
local function object(s, P)
  s = trim(s)
  for _, p in ipairs(P) do if s == p then return { p } end end
  for _, p in ipairs(P) do for _, r in ipairs(P) do if p ~= r and (s == p .. r or s == p .. "-" .. r) then return { p, r } end end end
end
local function conditions(v, P)
  local t = {}
  for _, s in ipairs(K.splittop(K.stripbraces(v))) do
    s = trim(s)
    if s ~= "" then
      local a, op, b = s:match("^(.-)%s*([<>=]=?)%s*(.+)$")
      local left = a and object(a, P)
      if not left then fail("conditions: " .. s .. " nicht lesbar, erwartet wird zum Beispiel A<3, A<B, AB<1.5 oder AB<AC") end
      local x, right = tonumber(b), object(b, P)
      if not x and not right then fail("conditions: " .. b .. " ist weder Zahl noch Punkt oder Strecke dieser Figur") end
      if x and x <= 0 then fail("conditions: Der Abstand in " .. s .. " muss positiv sein") end
      if right and #right ~= #left then fail("conditions: " .. s .. " vergleicht einen Punkt mit einer Strecke, das geht nicht") end
      t[#t + 1] = { text = s, op = op:sub(1, 1), left = left, right = right, r = x }
    end
  end
  if #t == 0 then fail("conditions fehlt, zum Beispiel conditions={A<3, A<B}") end
  return t
end
local function xy(n) local p = E.point(n) return p.re, p.im end
local function toline(A, B, x, y) -- Abstand zur Geraden mit Vorzeichen
  local ax, ay = xy(A) local bx, by = xy(B)
  return ((bx - ax) * (y - ay) - (by - ay) * (x - ax)) / dist(A, B)
end
local function value(o, x, y, whole) -- Abstand des Ortes (x,y) zu Punkt, Strecke oder Gerade
  local ax, ay = xy(o[1])
  if not o[2] then return sqrt((x - ax) ^ 2 + (y - ay) ^ 2) end
  if whole then return abs(toline(o[1], o[2], x, y)) end
  local bx, by = xy(o[2])
  local t = ((x - ax) * (bx - ax) + (y - ay) * (by - ay)) / dist(o[1], o[2]) ^ 2
  t = max(0, min(1, t))
  return sqrt((x - ax - t * (bx - ax)) ^ 2 + (y - ay - t * (by - ay)) ^ 2)
end
local function holds(c, x, y, eps)
  local d = value(c.left, x, y, c.right) - (c.r or value(c.right, x, y, true))
  if c.op == "=" then return abs(d) < eps end
  if c.op == "<" then return d < eps end
  return d > -eps
end
local function P_(x, y) return "(" .. short(x, 4) .. "," .. short(y, 4) .. ")" end
-- Halbebene links von U -> V als grosses Rechteck
local function half(U, V, big)
  local x1, y1 = xy(U) local x2, y2 = xy(V)
  local d = dist(U, V)
  local ux, uy = (x2 - x1) / d * big, (y2 - y1) / d * big
  return P_(x1 - ux, y1 - uy) .. " -- " .. P_(x1 + ux, y1 + uy) .. " -- " .. P_(x1 + ux - uy, y1 + uy + ux) .. " -- " .. P_(x1 - ux - uy, y1 - uy + ux) .. " -- cycle"
end
local function wedge(S, w1, w2, big) -- Winkelfeld mit Scheitel S
  local x, y = xy(S)
  return P_(x, y) .. " -- " .. P_(x + big * math.cos(w1), y + big * math.sin(w1)) .. " -- " .. P_(x + big * math.cos(w2), y + big * math.sin(w2)) .. " -- cycle"
end

-- Grenze einer Bedingung berechnen: c.parts = Linien und Kreise, c.path = Flaeche fuer \clip
local function border(f, c, i, big, frame)
  local a, b = c.left, c.right
  local parts = {}
  c.parts = parts
  local function line(U, V, open) parts[#parts + 1] = { U, V, open = open } end
  if not b and not a[2] then                       -- Kreis
    local R = "R_" .. i
    f:lua(("%s = %s + point:new(%s, 0)"):format(z(R), z(a[1]), number(c.r))) f:new(R)
    parts[1] = { center = a[1], through = R }
    c.path = "(" .. a[1] .. ") circle[radius=" .. short(c.r, 4) .. "]"
    c.outside = c.op == ">"
  elseif not b then                                -- Rand im Abstand r um die Strecke
    local A, B = a[1], a[2]
    local n = { "U_" .. i, "V_" .. i, "W_" .. i, "X_" .. i }
    local k = c.r / dist(A, B)
    for j, e in ipairs({ { A, "+" }, { B, "+" }, { B, "-" }, { A, "-" } }) do f:lua(("%s = %s %s %s * point:new(0, 1) * (%s - %s)"):format(z(n[j]), z(e[1]), e[2], number(k), z(B), z(A))) f:new(n[j]) end
    parts[1], parts[2] = { n[1], n[2] }, { n[4], n[3] }
    parts[3], parts[4] = { center = A, through = n[1], to = n[4] }, { center = B, through = n[3], to = n[2] }
    local w = deg(dir(A, B))
    c.path = ("(%s) -- (%s) arc[start angle=%s, delta angle=180, radius=%s] -- (%s) arc[start angle=%s, delta angle=180, radius=%s] -- cycle"):format(
      n[4], n[3], short(w - 90, 3), short(c.r, 4), n[1], short(w + 90, 3), short(c.r, 4))
    c.outside = c.op == ">"
  elseif not a[2] then                             -- Mittelsenkrechte
    local A, B = a[1], b[1]
    if A == B then fail("conditions: " .. c.text .. " vergleicht einen Punkt mit sich selbst") end
    local M, U, V = "M_" .. i, "U_" .. i, "V_" .. i
    f:lua(("%s = %s:midpoint()"):format(z(M), f:line(A, B)))
    f:lua(("%s = %s + point:new(0, 1) * (%s - %s)"):format(z(U), z(M), z(B), z(A))) f:lua(("%s = 2 * %s - %s"):format(z(V), z(M), z(U))) f:new(M, U, V)
    line(U, V, true)
    -- links von V -> U liegt A
    if c.op == ">" then c.path = half(U, V, big) else c.path = half(V, U, big) end
  else                                             -- Winkelhalbierende zweier Geraden
    local la, lb = f:line(a[1], a[2]), f:line(b[1], b[2])
    local wa, wb = dir(a[1], a[2]), dir(b[1], b[2])
    local s = math.sin(wa - wb)
    if abs(s) < 1e-6 then
      if abs(toline(a[1], a[2], xy(b[1]))) < 1e-6 then fail("conditions: " .. c.text .. " vergleicht eine Gerade mit sich selbst") end
      local U, V = "U_" .. i, "V_" .. i
      f:lua(("%s = (%s + %s:projection(%s)) / 2"):format(z(U), z(a[1]), lb, z(a[1]))) f:lua(("%s = %s + %s - %s"):format(z(V), z(U), z(a[2]), z(a[1]))) f:new(U, V)
      line(U, V, true)
      local left = cross(U, V, a[1]) > 0
      if (c.op == ">") == left then c.path = half(V, U, big) else c.path = half(U, V, big) end
    else
      local S
      for _, p in ipairs(a) do for _, q in ipairs(b) do if p == q then S = p end end end
      if not S then S = "S_" .. i .. "0" f:lua(("%s = intersection(%s, %s)"):format(z(S), la, lb)) f:new(S) end
      local w = (wa + wb) / 2
      local U, V = "U_" .. i, "V_" .. i
      polar(f, U, S, 1, deg(w)) polar(f, V, S, 1, deg(w) + 90)
      line(S, U, true) line(S, V, true)
      -- Winkelfelder zwischen den Halbierenden, die die Gerade a enthalten
      local x, y = xy(S)
      local paths = {}
      for j = 0, 3 do
        local v = w + pi / 4 + j * pi / 2
        local px, py = x + math.cos(v), y + math.sin(v)
        local d = abs(toline(a[1], a[2], px, py)) - abs(toline(b[1], b[2], px, py))
        if (d < 0) == (c.op ~= ">") then paths[#paths + 1] = wedge(S, v - pi / 4, v + pi / 4, big) end
      end
      c.path = table.concat(paths, " ")
    end
  end
  if c.outside then c.path = frame .. " " .. c.path end
end

-- Schnittpunkte zweier Grenzen: erst rechnen, dann nur die brauchbaren in den Code
local function meet(f, p, q, good, name)
  local function obj(o)
    if o.center then return "circle:new(" .. z(o.center) .. ", " .. z(o.through) .. ")" end
    return "line:new(" .. z(o[1]) .. ", " .. z(o[2]) .. ")"
  end
  if p.center and not q.center then p, q = q, p end
  local call = "intersection(" .. obj(p) .. ", " .. obj(q) .. ")"
  local ok, u, v = pcall(load("return " .. call, "hhgym-euclid", "t", E.scene().env))
  if not ok then return end
  local function fine(w) return type(w) == "table" and w.re and w.re == w.re and good(w.re, w.im) end
  local a, b = fine(u), fine(v)
  if a and b and abs(u.re - v.re) + abs(u.im - v.im) < 1e-6 then b = false end
  if a and b then
    local n, m = name(), name()
    f:lua(z(n) .. ", " .. z(m) .. " = " .. call) f:new(n, m)
  elseif a then local n = name() f:lua(z(n) .. " = " .. call) f:new(n)
  elseif b then local n = name() f:lua("_, " .. z(n) .. " = " .. call) f:new(n) end
end

local places = { { 0, 0 }, { 4.6, 0 }, { 1.4, 3.2 }, { 5.2, 3.4 }, { 2.8, -1.8 }, { -1.2, 1.9 } }
C.region = { free = true, known = D.set("conditions;window;inside;borders;join;at;point;statement"), run = function(f, P, O)
  local text = E.labeller(O)
  if #P == 0 then fail("Mindestens ein Punkt erwartet") end
  if not present(P) then
    if #P > #places then fail("Das Beispiel kennt hoechstens " .. #places .. " Punkte, weitere mit \\euclidPoints anlegen") end
    f:lua(z(P[1]) .. " = " .. E.origin(O)) f:new(P[1])
    for i = 2, #P do put(f, P[i], z(P[1]), places[i][1], places[i][2]) end
  end
  local cs = conditions(given(O.conditions) or #P > 1 and P[1] .. "<3," .. P[1] .. "<" .. P[2] or P[1] .. "<2", P)
  -- Ausschnitt: alle Punkte und alle Kreise, die das Gebiet begrenzen
  local x1, y1, x2, y2 = math.huge, math.huge, -math.huge, -math.huge
  local function add(n, r) local x, y = xy(n) x1, y1, x2, y2 = min(x1, x - r), min(y1, y - r), max(x2, x + r), max(y2, y + r) end
  if given(O.window) then
    local w = list(O.window, "window")
    if #w ~= 4 or w[3] <= w[1] or w[4] <= w[2] then fail("window: vier Zahlen {x1,y1,x2,y2} erwartet") end
    x1, y1, x2, y2 = w[1], w[2], w[3], w[4]
  else
    for _, p in ipairs(P) do add(p, 0.8) end
    for _, c in ipairs(cs) do if c.r then for _, p in ipairs(c.left) do add(p, c.r + 0.15) end end end
  end
  local big = 4 * (x2 - x1 + y2 - y1) + 10
  local frame = P_(x1, y1) .. " rectangle " .. P_(x2, y2)
  -- Strecken, von denen die Bedingungen sprechen
  local drawn = {}
  local function side(o)
    if o and o[2] and not drawn[o[1] .. "," .. o[2]] and not drawn[o[2] .. "," .. o[1]] then
      drawn[o[1] .. "," .. o[2]] = true f:segment("euclid side", o[1], o[2])
    end
  end
  for _, c in ipairs(cs) do side(c.left) side(c.right) end
  if O.inside ~= nil and yes(O.inside) or yes(O.join) then
    if #P < 3 then fail("inside und join brauchen mindestens drei Punkte") end
    for i = 1, #P do side({ P[i], P[i % #P + 1] }) end
  end
  for i, c in ipairs(cs) do border(f, c, i, big, "(" .. short(x1 - big, 3) .. "," .. short(y1 - big, 3) .. ") rectangle (" .. short(x2 + big, 3) .. "," .. short(y2 + big, 3) .. ")") end
  local rule = ""                          -- "groesser als": Rahmen mit Loch
  for _, c in ipairs(cs) do if c.outside then rule = "[even odd rule]" end end
  local first = f.step
  -- Grenzen: jede ein Schritt
  local show = K.bool(O.borders, true)
  local alone = 0                          -- eine einzige Ortslinie: nur der Teil, der auch den Rest erfuellt
  for _, c in ipairs(cs) do if c.op == "=" then alone = alone + 1 end end
  for _, c in ipairs(cs) do
    if show or c.op == "=" then
      f:next()
      local style = c.op == "=" and "euclid locus line" or "euclid border"
      f:tex("\\begin{scope}" .. rule) f:tex("\\clip " .. frame .. ";")
      if c.op == "=" and alone == 1 then
        for _, d in ipairs(cs) do if d ~= c then f:tex("\\clip " .. d.path .. ";") end end
      end
      for _, p in ipairs(c.parts) do
        if p.to then f:tex("\\tkzDrawArc" .. opt(style) .. "(" .. p.center .. "," .. p.through .. ")(" .. p.to .. ")")
        elseif p.center then circle(f, p.center, p.through, style)
        elseif p.open then local k = short(big / 2 / dist(p[1], p[2]), 2) f:tex("\\tkzDrawLine" .. opt(style, "add=" .. k .. " and " .. k) .. "(" .. p[1] .. "," .. p[2] .. ")")
        else f:segment(style, p[1], p[2]) end
      end
      f:tex("\\end{scope}")
    end
  end
  -- Schnittpunkte der Ortslinien (Bedingungen mit =), die alles erfuellen
  local equal, count = {}, 0
  for _, c in ipairs(cs) do if c.op == "=" then equal[#equal + 1] = c end end
  local found = {}
  if #equal >= 2 then
    local base = given(O.point) or "S"
    local inside = function(x, y)
      for _, c in ipairs(cs) do if not holds(c, x, y, 1e-5) then return false end end
      for _, s in ipairs(found) do local u, v = xy(s) if abs(u - x) + abs(v - y) < 1e-5 then return false end end
      return true
    end
    local name = function() count = count + 1 found[#found + 1] = base .. "_" .. count return found[#found] end
    for i, p in ipairs(equal[1].parts) do for _, q in ipairs(equal[2].parts) do
      meet(f, p, q, inside, function() return name() end)
    end end
    f:next()
    if #found == 0 then E.warn("\\euclidRegion: kein Punkt erfuellt alle Bedingungen") end
    for _, s in ipairs(found) do f:points("euclid solution point", s) f:pointname(s, text, "above right") end
  elseif #equal == 0 then
    f:next()
    -- Flaeche hinter die Linien legen: an den Anfang der Zeilen
    local lines = {}
    local function tex(s) lines[#lines + 1] = { f.step, s } end
    tex("\\begin{scope}" .. rule)
    tex("\\clip " .. frame .. ";")
    if yes(O.inside) then
      local t = {}
      for _, p in ipairs(P) do t[#t + 1] = "(" .. p .. ")" end
      tex("\\clip " .. table.concat(t, " -- ") .. " -- cycle;")
    end
    for _, c in ipairs(cs) do tex("\\clip " .. c.path .. ";") end
    tex("\\fill" .. opt("euclid region", O.rest) .. " " .. frame .. ";")
    tex("\\end{scope}")
    table.move(f.lines, 1, #f.lines, #lines + 1) table.move(lines, 1, #lines, 1, f.lines)
  end
  local last = f.step
  f.step = first
  f:points(nil, table.unpack(P))
  for _, p in ipairs(P) do f:pointname(p, text, #P > 1 and gap(p, P) or "below left") end
  f.step = last
  if yes(O.statement) then
    local t = {}
    for _, c in ipairs(cs) do
      local function m(o) return o[2] and over("P", E.mathname(o[1]) .. E.mathname(o[2])) or over("P", o[1]) end
      local function d(o) return o[2] and "d(P," .. E.mathname(o[1]) .. E.mathname(o[2]) .. ")" or over("P", o[1]) end
      t[#t + 1] = d(c.left) .. c.op .. (c.r and E.length(f.q, c.r) or d(c.right))
    end
    f:tex(("\\node[euclid statement] at (%s,%s) {$%s$};"):format(short((x1 + x2) / 2, 3), short(y1 - 0.15, 3), table.concat(t, ",\\quad ")))
  end
end }
return E
