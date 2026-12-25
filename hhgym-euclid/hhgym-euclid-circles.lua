-- hhgym-euclid-circles.lua -- Thaleskreis und Saetze am Kreis (Bibliothek circles)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
local E = require("hhgym-euclid")
local K = require("hhgym-base")
local D = require("hhgym-base-draw")
local key, number, short, opt = E.key, E.number, E.short, E.opt
local dist, dir, cross, angle = E.dist, E.dir, E.cross, E.angle
local num, trim = D.reader("hhgym-euclid").num, K.trim
local rad, deg, abs, min, max, sqrt = math.rad, math.deg, math.abs, math.min, math.max, math.sqrt
local fill, outline, eq = E.fill, E.outline, E.eq
local set, quantity, halfarc, inside = E.findset, E.quantity, E.halfarc, E.inside
local C = E.commands
local function fail(s) error(s, 0) end
local function z(n) return "z." .. key(n) end
local function yes(v) return K.bool(v, false) end
local function given(v) return v ~= nil and v ~= true and tostring(v) or nil end
local function positive(v, name) if v <= 0 then fail(name .. " muss positiv sein") end return v end

--------------------------------------------------------------------------------
-- gemeinsame Teile
--------------------------------------------------------------------------------
local function list(v, name) -- "{20,50}" -> Zahlen
  local t = {}
  for _, s in ipairs(K.splittop(K.stripbraces(tostring(v)))) do t[#t + 1] = num(s) or fail(name .. ": Zahlen erwartet, nicht " .. trim(s)) end
  return t
end
-- alle Punkte da, keiner da (dann entsteht das Beispiel), sonst Fehler
local function present(P)
  local n = 0
  for _, p in ipairs(P) do if E.point(p) then n = n + 1 end end
  if n > 0 and n < #P then fail("Von den Punkten " .. table.concat(P, ", ") .. " gibt es nur " .. n) end
  return n > 0
end
local function polar(f, name, from, r, w) -- Punkt in Abstand r und Richtung w (Grad)
  f:lua(("%s = %s + point:polar_deg(%s, %s)"):format(z(name), z(from), number(r), number(w)))
  f:new(name)
end
local function circle(f, M, A, rest, style) f:tex("\\tkzDrawCircle" .. opt(style or "euclid circle", rest) .. "(" .. M .. "," .. A .. ")") end
local function line(f, style, A, B, u, v) -- Gerade AB, um u und v cm verlaengert
  local d = dist(A, B)
  f:tex(("\\tkzDrawLine%s(%s,%s)"):format(opt(style, ("add=%s and %s"):format(short(u / d, 3), short((v or u) / d, 3))), A, B))
end
-- Bogen um M von A mit dem Winkel w (Grad, positiv gegen den Uhrzeigersinn)
local function arc(f, style, M, A, w)
  local s = deg(dir(M, A))
  f:tex(("\\draw%s (%s) arc[start angle=%s, end angle=%s, radius=%s];"):format(opt(style), A, short(s, 3), short(s + w, 3), short(dist(M, A), 4)))
end
local function name(n) return "$" .. E.mathname(n) .. "$" end
-- Name eines Punktes nach aussen, vom Punkt M weg
local function outward(f, M, text, ...)
  for _, n in ipairs({ ... }) do f:pointname(n, text, E.side(dir(M, n))) end
end
-- Winkel BAC mit Text k; w = Groesse fuer values und find
local function mark(f, text, find, B, A, X, k, base, o)
  o = o or {}
  local w = angle(B, A, X)
  if o.reflex then w = deg(dir(A, X) - dir(A, B)) % 360 end
  o.text = quantity(f, text, find, k, base, E.degrees(f.q, w))
  f:angle(B, A, X, o)
end
local first, second, third = "euclid first angle", "euclid second angle", "euclid third angle"
local function over(A, B) return "\\overline{" .. E.mathname(A) .. E.mathname(B) .. "}" end
local function unit(q, n) return q.unit ~= "" and "\\,\\mathrm{" .. q.unit .. "}" .. (n or "") or "" end
local function de(f) return f.q.lang == "de" end
local function below(f, O, y, x, lines) -- Aussage unter der Hoehe y, Mitte x
  if yes(O.statement) then
    f.step = f.steps
    f:tex(("\\node[euclid statement] at (%s,%s) {%s};"):format(short(x, 3), short(y - 0.35, 3), table.concat(lines, "\\\\")))
  end
end
local function under(f, O, M, r, lines) local p = E.point(M) below(f, O, p.im - r + 0.2, p.re, lines) end
local function equalmarks(f, m, ...)
  local t = {}
  for _, s in ipairs({ ... }) do t[#t + 1] = s[1] .. "," .. s[2] end
  f:tex("\\tkzMarkSegments[euclid mark, mark=" .. m .. ", size=3pt](" .. table.concat(t, " ") .. ")")
end

--------------------------------------------------------------------------------
-- Satz des Thales
--------------------------------------------------------------------------------
C.thales = { args = 2, free = true, known = D.set("figure;angle;angles;length;at;circle;center;statement"), run = function(f, P, O)
  local q = f.q
  local A, B = P[1], P[2]
  local figure = given(O.figure) or "theorem"
  if figure ~= "theorem" and figure ~= "proof" and figure ~= "converse" then fail("figure: theorem, proof oder converse, nicht " .. figure) end
  if not present(P) then
    f:lua(z(A) .. " = " .. E.origin(O))
    f:lua(("%s = %s + point:new(%s, 0)"):format(z(B), z(A), number(positive(num(O.length, 4.4), "length"))))
    f:new(A, B)
  end
  f:lua("z.M = " .. f:line(A, B) .. ":midpoint()") f:new("M")
  local r = dist(A, B) / 2
  local w = given(O.angles) and list(O.angles, "angles") or { num(O.angle, 65) }
  for _, x in ipairs(w) do if x <= 0 or x >= 180 then fail("Die Lage der Punkte muss zwischen 0 und 180 Grad liegen") end end
  if figure ~= "theorem" and #w > 1 then fail("Mehrere Punkte gibt es nur bei figure=theorem") end
  local base = given(O.name) or "C"
  local X = {}
  for i, x in ipairs(w) do
    X[i] = #w > 1 and base .. "_" .. i or base
    f:lua(("%s = z.M + (%s - z.M) * point:polar_deg(1, %s)"):format(z(X[i]), z(B), number(x)))
    f:new(X[i])
  end
  local text, find = E.labeller(O), set(O.find)
  local function ends()
    f:points(nil, A, B)
    f:pointname(A, text, E.side(dir(B, A))) f:pointname(B, text, E.side(dir(A, B)))
  end
  -- Halbkreis oder ganzer Kreis
  local whole = O.circle == "full"
  if O.circle ~= nil and not whole and O.circle ~= "half" then fail("circle: half oder full") end
  if whole then circle(f, "M", A, O.rest) else f:tex(("\\draw%s (%s) %s;"):format(opt("euclid circle", O.rest), B, halfarc(B, A, -1))) end
  f:segment("euclid side", A, B)
  local low, mid = E.point("M").im - (whole and r or 0) - 0.25, E.point("M").re
  local lines
  if figure == "converse" then
    -- C_1 innen, C auf dem Kreis, C_2 aussen
    local U, V = base .. "_1", base .. "_2"
    f:lua(("%s = z.M + 0.55 * (%s - z.M)"):format(z(U), z(X[1]))) f:lua(("%s = z.M + 1.65 * (%s - z.M)"):format(z(V), z(X[1])))
    f:new(U, V)
    local k = { "gamma1", "gamma", "gamma2" }
    local value = q.values or next(find) ~= nil      -- Winkelgroessen stehen rechts neben der Figur
    local list_ = {}
    for i, d in ipairs({ { U, second, "euclid chord 2" }, { X[1], first, "euclid side" }, { V, third, "euclid tangent" } }) do
      if i > 1 then f:next() end
      f:segment(d[3], A, d[1]) f:segment(d[3], d[1], B)
      local base_ = ({ "\\gamma_1", "\\gamma", "\\gamma_2" })[i]
      f:angle(A, d[1], B, { fill = d[2], size = i == 3 and 0.9 or nil, right = i == 2 and f.q.right, text = i ~= 2 and text(k[i], "$" .. base_ .. "$") or nil })
      if value then list_[#list_ + 1] = quantity(f, text, find, k[i], base_, E.degrees(q, angle(A, d[1], B))) end
      f:points(nil, d[1])
      f:pointname(d[1], text, E.side(dir("M", d[1])))
    end
    if #list_ > 0 then
      local b = E.point(B)
      f:tex(("\\node[euclid label, right, align=left] at (%s,%s) {%s};"):format(short(max(b.re, E.point("M").re + r) + 0.4, 3), short(E.point("M").im + 0.5 * r, 3), table.concat(list_, "\\\\")))
    end
    f.step = 1 ends()
    lines = { "$\\gamma_1>90^\\circ,\\quad \\gamma=90^\\circ,\\quad \\gamma_2<90^\\circ$" }
  elseif figure == "proof" then
    local Q = X[1]
    f:segment("euclid side", A, Q) f:segment("euclid side", Q, B)
    f:next()
    f:segment("euclid radius", "M", Q)
    equalmarks(f, "|", { A, "M" }, { "M", B }, { "M", Q })
    f:segmentlabel("M", Q, text("r", "$r$"), A)
    f:next()
    mark(f, text, find, B, A, Q, "alpha", "\\alpha", { fill = first })
    mark(f, text, find, A, Q, "M", "alpha", "\\alpha", { fill = first })
    mark(f, text, find, A, B, Q, "beta", "\\beta", { fill = second })
    mark(f, text, find, B, Q, "M", "beta", "\\beta", { fill = second })
    f.step = 1
    ends()
    f:points(nil, "M", Q)
    f:pointname("M", text, E.side(dir(A, B) - math.pi / 2)) outward(f, "M", text, Q)
    lines = { "$\\alpha+\\beta+(\\alpha+\\beta)=180^\\circ\\quad\\Rightarrow\\quad \\alpha+\\beta=90^\\circ$" }
  else
    for i, Q in ipairs(X) do
      if i > 1 then f:next() end
      local s = #X > 1 and "euclid chord " .. (i - 1) % 2 + 1 or "euclid side"
      f:segment(s, A, Q) f:segment(s, Q, B)
      f:angle(A, Q, B, {})
      f:points(nil, Q) outward(f, "M", text, Q)
    end
    f.step = 1
    ends()
    if K.bool(O.center, true) then f:points("euclid helper point", "M") f:pointname("M", text, E.side(dir(A, B) - math.pi / 2)) end
    lines = { "$" .. "\\angle " .. E.mathname(A) .. (#X > 1 and base .. "_i" or E.mathname(X[1])) .. E.mathname(B) .. "=90^\\circ$" }
  end
  below(f, O, low, mid, lines)
end }

--------------------------------------------------------------------------------
-- Umfangswinkel, Mittelpunktswinkel, Sehnentangentenwinkel
--------------------------------------------------------------------------------
-- Kreis, auf dem AB unter dem Winkel g erscheint. Vorhandene Punkte bleiben, sonst
-- liegt M in at und AB unten. Ergibt den Radius.
local function chordcircle(f, P, O, g, r)
  local A, B = P[1], P[2]
  if present(P) then
    f:lua(("z.M = %s:midpoint() + (%s - %s) * point:new(0, %s)"):format(f:line(A, B), z(B), z(A), number(0.5 / math.tan(rad(g)))))
    f:new("M")
    return dist("M", A)
  end
  f:lua("z.M = " .. E.origin(O)) f:new("M")
  polar(f, A, "M", r, -90 - g) polar(f, B, "M", r, -90 + g)
  return r
end
C.inscribedangle = { args = 2, free = true, known = D.set("theorem;angle;angles;radius;at;proof;center;statement"), run = function(f, P, O)
  local q = f.q
  local A, B = P[1], P[2]
  local theorem = given(O.theorem) or "inscribed"
  if theorem ~= "inscribed" and theorem ~= "central" and theorem ~= "tangent" and theorem ~= "opposite" then
    fail("theorem: inscribed, central, tangent oder opposite, nicht " .. theorem) end
  local g = num(O.angle, 50)
  if g < 10 or g > 150 then fail("angle muss zwischen 10 und 150 Grad liegen") end
  local r = chordcircle(f, P, O, g, positive(num(O.radius, yes(O.proof) and 2.6 or 2), "radius"))
  -- Lage der Punkte: 0 = Mitte des Bogens ueber AB, positiv gegen den Uhrzeigersinn
  local w = given(O.angles) and list(O.angles, "angles") or theorem == "inscribed" and { 0.45 * (180 - g), -0.05 * (180 - g), -0.55 * (180 - g) } or { yes(O.proof) and 0.04 * (180 - g) or 0.2 * (180 - g) }
  if theorem ~= "inscribed" and #w > 1 then fail("Mehrere Punkte gibt es nur bei theorem=inscribed") end
  local base = given(O.name) or "C"
  local up = deg(dir(A, B)) + 90
  local X = {}
  for i, x in ipairs(w) do
    if abs(x) >= 180 - g - 1 then fail("angles: die Punkte muessen auf dem Bogen liegen, zwischen " .. short(g - 180) .. " und " .. short(180 - g)) end
    X[i] = #w > 1 and base .. "_" .. i or base
    polar(f, X[i], "M", r, up + x)
  end
  local text, find = E.labeller(O), set(O.find)
  local lines
  circle(f, "M", A, O.rest)
  f:segment("euclid side", A, B)
  local proof = yes(O.proof)
  if proof and theorem ~= "central" then fail("proof gibt es nur bei theorem=central") end
  for i, Q in ipairs(X) do
    if i > 1 then f:next() end
    f:segment("euclid side", A, Q) f:segment("euclid side", Q, B)
    if not proof then mark(f, text, find, A, Q, B, "gamma", "\\gamma", { fill = first, right = false }) end
  end
  if theorem == "inscribed" then lines = { de(f) and "Alle Umfangswinkel über $" .. over(A, B) .. "$ sind gleich groß." or "All inscribed angles on $" .. over(A, B) .. "$ are equal." }
  elseif theorem == "central" then
    f:next()
    f:segment("euclid chord 2", A, "M") f:segment("euclid chord 2", "M", B)
    if proof then
      local Q = X[1]
      f:lua(("z.D = 2 * z.M - %s"):format(z(Q))) f:new("D")
      -- D muss zwischen A und B liegen, sonst sind es Differenzen statt Summen
      if abs(w[1]) >= g - 3 then fail("proof braucht einen Punkt mit einem Winkel zwischen " .. short(3 - g) .. " und " .. short(g - 3)) end
      f:segment("euclid helper", Q, "D")
      equalmarks(f, "|", { "M", A }, { "M", B }, { "M", Q })
      f:next()
      mark(f, text, find, A, Q, "M", "gamma1", "\\gamma_1", { fill = first, size = 0.75 })
      mark(f, text, find, Q, A, "M", "gamma1", "\\gamma_1", { fill = first, size = 0.75 })
      mark(f, text, find, B, Q, "M", "gamma2", "\\gamma_2", { fill = second, size = 0.75 })
      mark(f, text, find, Q, B, "M", "gamma2", "\\gamma_2", { fill = second, size = 0.75 })
      f:next()
      mark(f, text, find, A, "M", "D", "mu1", "2\\gamma_1", { fill = first, right = false })
      mark(f, text, find, B, "M", "D", "mu2", "2\\gamma_2", { fill = second, right = false })
      f:points("euclid helper point", "D")
      f:pointname("D", text, E.side(dir("M", "D")))
      lines = { "$\\gamma=\\gamma_1+\\gamma_2,\\quad \\mu=2\\gamma_1+2\\gamma_2=2\\gamma$" }
    else
      mark(f, text, find, A, "M", B, "mu", "\\mu", { fill = second, reflex = g > 90, right = false })
      lines = { "$\\mu=2\\gamma" .. (q.values and next(find) == nil and "=" .. E.degrees(q, 2 * g) or "") .. "$" }
    end
  elseif theorem == "tangent" then
    f:next()
    -- Tangente in A; T_1 auf der Seite des Bogens unter AB
    f:lua(("z.T_1 = %s + (%s - z.M) * point:new(0, 0.8)"):format(z(A), z(A)))
    f:lua(("z.T_2 = %s - (%s - z.M) * point:new(0, 0.8)"):format(z(A), z(A)))
    f:new("T_1", "T_2")
    f:segment("euclid tangent", "T_1", "T_2")
    f:segment("euclid radius", "M", A)
    E.square(f, "T_1", A, "M", 0.28)
    mark(f, text, find, "T_1", A, B, "tau", "\\tau", { fill = second, right = false })
    f:segmentlabel(A, "T_2", text("t", "$t$"), "M", nil, "0.9")
    lines = { "$\\tau=\\gamma" .. (q.values and next(find) == nil and "=" .. E.degrees(q, g) or "") .. "$" }
  else
    f:next()
    polar(f, "D", "M", r, up + 180 + 0.2 * g)
    f:segment("euclid chord 2", A, "D") f:segment("euclid chord 2", "D", B)
    mark(f, text, find, A, "D", B, "delta", "\\delta", { fill = second, right = false })
    f:points(nil, "D") outward(f, "M", text, "D")
    lines = { "$\\gamma+\\delta=180^\\circ$" }
  end
  f.step = 1
  f:points(nil, A, B, table.unpack(X))
  outward(f, "M", text, A, B, table.unpack(X))
  if K.bool(O.center, theorem ~= "inscribed" and theorem ~= "opposite") then
    f:points(nil, "M")
    f:pointname("M", text, E.side(proof and dir("M", X[1]) - math.pi / 2 or theorem == "tangent" and rad(up - 45) or rad(up - 90)))
  end
  under(f, O, "M", r + 0.25, lines)
end }

C.locusarc = { args = 2, free = true, known = D.set("angle;length;at;both;position;statement"), run = function(f, P, O)
  local q = f.q
  local A, B = P[1], P[2]
  local g = num(O.angle, 55)
  if g < 10 or g > 150 then fail("angle muss zwischen 10 und 150 Grad liegen") end
  if not present(P) then
    f:lua(z(A) .. " = " .. E.origin(O))
    f:lua(("%s = %s + point:new(%s, 0)"):format(z(B), z(A), number(positive(num(O.length, 3.4), "length"))))
    f:new(A, B)
  end
  local r = chordcircle(f, P, O, g)
  local text, find = E.labeller(O), set(O.find)
  local build = K.bool(O.construct, true)
  local up = deg(dir(A, B)) + 90
  f:segment("euclid given", A, B)
  f:segmentlabel(B, A, quantity(f, text, find, "c", "c", E.length(q, dist(A, B)), q.values), nil, nil, "0.25")
  f:points(nil, A, B)
  f:pointname(A, text, E.side(rad(up + 90))) f:pointname(B, text, E.side(rad(up - 90)))
  if build then
    f:next()
    -- Winkel g in A nach unten antragen, darauf senkrecht steht die Gerade AM
    f:lua(("z.W = %s + (%s - %s) * point:polar_deg(0.5, %s)"):format(z(A), z(B), z(A), number(-g))) f:new("W")
    line(f, "euclid helper", A, "W", 0, 0.3)
    mark(f, text, find, B, A, "W", "gamma'", "\\gamma", { fill = second, right = false, size = 0.85 })
    f:next()
    f:lua(("z.V = %s + (%s - %s) * point:polar_deg(0.5, %s)"):format(z(A), z(B), z(A), number(90 - g))) f:new("V")
    if g ~= 90 then line(f, "euclid helper", A, g < 90 and "M" or "M", 0, 0.5) end
    f:angle("W", A, "V", { size = 0.4 })
    f:next()
    f:lua("z.H = " .. f:line(A, B) .. ":midpoint()") f:new("H")
    f:lua(("z.K = z.H + (%s - %s) * point:new(0, 0.5)"):format(z(B), z(A))) f:new("K")
    if dist("M", "H") > 0.05 then line(f, "euclid helper", "H", "M", 0.4, 0.5) else line(f, "euclid helper", "H", "K", 0.4, 0) end
    E.square(f, B, "H", "K", 0.28)
    f:points(nil, "M")
    f:pointname("M", text, E.side(rad(up - 90)))
  end
  f:next()
  arc(f, "euclid locus", "M", B, 360 - 2 * g)
  local x = num(O.position, 0.3 * (180 - g))
  if abs(x) >= 180 - g - 1 then fail("position muss auf dem Bogen liegen, zwischen " .. short(g - 180) .. " und " .. short(180 - g)) end
  local Q = given(O.name) or "C"
  polar(f, Q, "M", r, up + x)
  f:segment("euclid side", A, Q) f:segment("euclid side", Q, B)
  mark(f, text, find, A, Q, B, "gamma", "\\gamma", { fill = first, right = false })
  f:points(nil, A, B, Q) outward(f, "M", text, Q)
  local low = E.point("H") and E.point("A") and min(E.point(A).im, E.point(B).im) or min(E.point(A).im, E.point(B).im)
  if g > 90 then low = min(low, E.point("M").im) end
  if build then low = min(low, E.point("W").im - 0.3) end
  if yes(O.both) then
    f:next()
    f:lua(("z.N = %s:reflection(z.M)"):format(f:line(A, B))) f:new("N")
    arc(f, "euclid locus", "N", A, 360 - 2 * g)
    low = min(low, E.point("N").im - r)
  end
  below(f, O, low, (E.point(A).re + E.point(B).re) / 2, { "$\\angle " .. E.mathname(A) .. E.mathname(Q) .. E.mathname(B) .. "=\\gamma" .. (q.values and "=" .. E.degrees(q, g) or "") .. "$" .. (de(f) and " für jeden Punkt " or " for every point ") .. name(Q) .. (de(f) and " des Bogens" or " of the arc") })
end }

--------------------------------------------------------------------------------
-- Sehnensatz, Sekantensatz, Sekanten-Tangenten-Satz
--------------------------------------------------------------------------------
C.powerofpoint = { free = true, known = D.set("theorem;radius;distance;angles;at;proof;center;statement"), run = function(f, P, O)
  local q = f.q
  local theorem = given(O.theorem) or "chords"
  if theorem ~= "chords" and theorem ~= "secants" and theorem ~= "tangent" then fail("theorem: chords, secants oder tangent, nicht " .. theorem) end
  local tangent = theorem == "tangent"
  if #P ~= (tangent and 4 or 5) then fail(tangent and "4 Punkte erwartet, zum Beispiel {P,A,B,T}" or "5 Punkte erwartet, zum Beispiel {P,A,B,C,D}") end
  for _, n in ipairs(P) do if E.scene().names[n] and not E.point(n) then fail("Punkt " .. n) end end
  local r = positive(num(O.radius, theorem == "chords" and 2 or 1.7), "radius")
  local d = positive(num(O.distance, theorem == "chords" and 0.45 * r or 2.35 * r), "distance")
  if theorem == "chords" and d >= r then fail("distance muss beim Sehnensatz kleiner als radius sein") end
  if theorem ~= "chords" and d <= r then fail("distance muss groesser als radius sein, P liegt ausserhalb") end
  local w = given(O.angles) and list(O.angles, "angles") or theorem == "chords" and { 28, -62 } or tangent and { -13 } or { 13, -15 }
  if #w ~= (tangent and 1 or 2) then fail(tangent and "angles: eine Richtung erwartet" or "angles: zwei Richtungen erwartet") end
  -- M rechts von P; Schnittpunkte auf der Geraden durch P in Richtung w
  f:lua("z.M = " .. E.origin(O)) f:new("M")
  local X = P[1]
  f:lua(("%s = z.M - point:new(%s, 0)"):format(z(X), number(d))) f:new(X)
  local function cut(u, v, a)
    local h = r * r - (d * math.sin(rad(a))) ^ 2
    if h <= 1e-6 then fail("angles: die Gerade in Richtung " .. short(a) .. " trifft den Kreis nicht in zwei Punkten") end
    local m = d * math.cos(rad(a))
    polar(f, u, X, m - sqrt(h), a) polar(f, v, X, m + sqrt(h), a)
  end
  local A, B, U, V = P[2], P[3], P[4], P[5]
  cut(A, B, w[1])
  if tangent then polar(f, U, X, sqrt(d * d - r * r), deg(math.asin(r / d))) else cut(U, V, w[2]) end
  local text, find = E.labeller(O), set(O.find)
  local function length(k, S) return quantity(f, text, find, k, over(X, S), E.length(q, dist(X, S)), q.values) end
  -- ohne values und find bleiben die Strecken ohne Text, wenn man keinen angibt
  local function part(k, S)
    if q.values or find[k] or text(k) then
      if find[k] or not q.values then return length(k, S) end
      return text(k, "$" .. E.length(q, dist(X, S)) .. "$")
    end
  end
  circle(f, "M", A, O.rest)
  local list_ = { X, A, B, U, V }
  local proof = yes(O.proof)
  local function draw()
    if theorem == "chords" then
      f:segment("euclid chord 1", A, B) f:segment("euclid chord 2", U, V)
    else
      line(f, "euclid chord 1", X, B, 0, 0.4)
      if tangent then line(f, "euclid chord 2", X, U, 0, 1) else line(f, "euclid chord 2", X, V, 0, 0.4) end
    end
  end
  draw()
  if theorem == "chords" then
    -- jeder Text in einem anderen der vier Felder um P
    inside(f, X, A, part("PA", A), V, true) inside(f, X, B, part("PB", B), U, true)
    inside(f, X, U, part("PC", U), A, true) inside(f, X, V, part("PD", V), B, true)
  else
    if tangent then
      f:segmentlabel(X, A, part("PA", A), U)
      local t = part("PB", B)
      if t then f:measure(X, B, 0.75, t) end
      f:segmentlabel(X, U, part("PT", U), "M")
      f:segment("euclid radius", "M", U) E.square(f, X, U, "M", 0.28)
    else
      f:segmentlabel(X, A, part("PA", A), V) f:segmentlabel(X, U, part("PC", U), B)
      local t1, t2 = part("PB", B), part("PD", V)
      if t1 then f:measure(X, B, -0.95, t1) end
      if t2 then f:measure(X, V, 0.95, t2) end
    end
  end
  if proof then
    f:next()
    if theorem == "chords" then
      fill(f, "euclid area 1", X, A, U) fill(f, "euclid area 2", X, V, B)
      f:segment("euclid side", A, U) f:segment("euclid side", V, B)
      mark(f, text, find, X, A, U, "alpha", "\\alpha", { fill = first })
      mark(f, text, find, X, V, B, "alpha", "\\alpha", { fill = first })
      mark(f, text, find, A, X, U, "phi", "\\varphi", { fill = third, right = false })
      mark(f, text, find, B, X, V, "phi", "\\varphi", { fill = third, right = false })
    elseif tangent then
      fill(f, "euclid area 2", X, U, B) fill(f, "euclid area 1", X, U, A)
      f:segment("euclid side", A, U) f:segment("euclid side", B, U)
      mark(f, text, find, X, U, A, "tau", "\\tau", { fill = first })
      mark(f, text, find, X, B, U, "tau", "\\tau", { fill = first })
    else
      fill(f, "euclid area 1", X, A, V) fill(f, "euclid area 2", X, U, B)
      f:segment("euclid side", A, V) f:segment("euclid side", U, B)
      mark(f, text, find, X, B, U, "beta", "\\beta", { fill = first })
      mark(f, text, find, X, V, A, "beta", "\\beta", { fill = first })
    end
    draw()
  end
  f.step = proof and f.steps or 1
  f:points(nil, table.unpack(list_, 1, tangent and 4 or 5))
  if theorem == "chords" then outward(f, "M", text, A, B, U, V) f:pointname(X, text, E.side(rad((w[1] + w[2]) / 2 + 90)))
  else
    f:pointname(X, text, "left")
    if not tangent then f:pointname(A, text, E.side(rad(w[1] + 115))) f:pointname(B, text, E.side(rad(w[1] + 55))) end
    if tangent then f:pointname(U, text, "above") f:pointname(A, text, E.side(rad(w[1] - 115))) f:pointname(B, text, E.side(rad(w[1] - 55)))
    else f:pointname(U, text, E.side(rad(w[2] - 115))) f:pointname(V, text, E.side(rad(w[2] - 55))) end
  end
  if K.bool(O.center, tangent) then f:points(nil, "M") f:pointname("M", text, "right") end
  local s = over(X, A) .. "\\cdot " .. over(X, B) .. "=" .. (tangent and over(X, U) .. "^2" or over(X, U) .. "\\cdot " .. over(X, V))
  if q.values and next(find) == nil then s = s .. eq(q, abs(d * d - r * r)) .. unit(q, "^2") end
  local lines = { "$" .. s .. "$" }
  if proof then
    table.insert(lines, 1, "$" .. (tangent and over(X, A) .. ":" .. over(X, U) .. "=" .. over(X, U) .. ":" .. over(X, B)
      or over(X, A) .. ":" .. over(X, V) .. "=" .. over(X, U) .. ":" .. over(X, B)) .. "$")
  end
  local p, m = E.point(X), E.point("M")
  below(f, O, m.im - r - (q.values and theorem == "secants" and 0.4 or 0), theorem == "chords" and m.re or (p.re + m.re + r) / 2, lines)
end }

--------------------------------------------------------------------------------
-- Vierecke am Kreis
--------------------------------------------------------------------------------
local letters = { "a", "b", "c", "d" }
local greek = { "alpha", "beta", "gamma", "delta" }
C.cyclicquadrilateral = { args = 4, free = true, known = D.set("theorem;angles;radius;at;proof;center;statement"), run = function(f, P, O)
  local q = f.q
  local theorem = given(O.theorem) or "angles"
  if theorem ~= "angles" and theorem ~= "ptolemy" then fail("theorem: angles oder ptolemy, nicht " .. theorem) end
  if present(P) then
    f:lua(("z.M = %s.circumcenter"):format(f:triangle(P[1], P[2], P[3]))) f:new("M")
    if abs(dist("M", P[4]) - dist("M", P[1])) > 0.02 then fail("Die vier Punkte liegen nicht auf einem Kreis") end
  else
    local w = given(O.angles) and list(O.angles, "angles") or { 200, 325, 38, 130 }
    if #w ~= 4 then fail("angles: vier Winkel erwartet") end
    f:lua("z.M = " .. E.origin(O)) f:new("M")
    for i = 1, 4 do polar(f, P[i], "M", positive(num(O.radius, 2), "radius"), w[i]) end
  end
  for i = 1, 4 do
    if cross(P[i], P[i % 4 + 1], P[(i + 1) % 4 + 1]) * cross(P[1], P[2], P[3]) <= 1e-6 then fail("Die Ecken muessen der Reihe nach auf dem Kreis liegen") end
  end
  local r = dist("M", P[1])
  local text, find = E.labeller(O), set(O.find)
  local A, B, X, Y = table.unpack(P)
  local proof = yes(O.proof)
  local lines
  circle(f, "M", A, O.rest)
  local function side(i, style)
    local U, V = P[i], P[i % 4 + 1]
    if style then f:segment(style, U, V) end
    f:segmentlabel(U, V, quantity(f, text, find, letters[i], letters[i], E.length(q, dist(U, V))), "M")
  end
  if theorem == "angles" then
    for i = 1, 4 do
      mark(f, text, find, P[(i + 2) % 4 + 1], P[i], P[i % 4 + 1], greek[i], "\\" .. greek[i], { fill = i % 2 == 1 and first or second, right = false })
    end
    outline(f, "euclid side", A, B, X, Y)
    for i = 1, 4 do if text(letters[i]) or find[letters[i]] then side(i) end end
    lines = { "$\\alpha+\\gamma=180^\\circ,\\quad \\beta+\\delta=180^\\circ$" }
    if proof then
      f:next()
      f:segment("euclid radius", "M", B) f:segment("euclid radius", "M", Y)
      -- Mittelpunktswinkel ueber BD: gegenueber von A und gegenueber von C
      local ccw = cross(A, B, X) > 0
      local U, V = ccw and B or Y, ccw and Y or B
      mark(f, text, find, U, "M", V, "2alpha", "2\\alpha", { fill = first, reflex = true, right = false, size = 0.55 })
      mark(f, text, find, V, "M", U, "2gamma", "2\\gamma", { fill = third, reflex = true, right = false, size = 0.75 })
      lines = { "$2\\alpha+2\\gamma=360^\\circ\\quad\\Rightarrow\\quad \\alpha+\\gamma=180^\\circ$" }
    end
  else
    side(1, "euclid chord 1") side(3, "euclid chord 1") side(2, "euclid chord 2") side(4, "euclid chord 2")
    f:next()
    f:segment("euclid tangent", A, X) f:segment("euclid tangent", B, Y)
    f:segmentlabel(A, X, quantity(f, text, find, "e", "e", E.length(q, dist(A, X))), B, nil, "0.3")
    f:segmentlabel(B, Y, quantity(f, text, find, "f", "f", E.length(q, dist(B, Y))), A, nil, "0.3")
    lines = { "$e\\cdot f=a\\cdot c+b\\cdot d" .. (q.values and next(find) == nil and eq(q, dist(A, X) * dist(B, Y)) .. unit(q, "^2") or "") .. "$" }
    if proof then
      f:next()
      -- K auf AC mit gleichem Winkel ABK = DBC
      local t = dist(A, B) * dist(X, Y) / dist(B, Y) / dist(A, X)
      f:lua(("z.K = %s + %s * (%s - %s)"):format(z(A), number(t), z(X), z(A))) f:new("K")
      f:segment("euclid helper", B, "K")
      mark(f, text, find, A, B, "K", "phi", "\\varphi", { fill = first })
      mark(f, text, find, Y, B, X, "phi", "\\varphi", { fill = first })
      mark(f, text, find, B, A, X, "psi", "\\psi", { fill = second })
      mark(f, text, find, B, Y, X, "psi", "\\psi", { fill = second })
      f:points(nil, "K") f:pointname("K", text, "above")
      lines = { "$" .. over(A, "K") .. "\\cdot f=a\\cdot c,\\quad " .. over("K", X) .. "\\cdot f=b\\cdot d$", lines[1] }
    end
  end
  f.step = 1
  f:points(nil, A, B, X, Y)
  outward(f, "M", text, A, B, X, Y)
  if K.bool(O.center, proof and theorem == "angles") then f:points(nil, "M") f:pointname("M", text, proof and E.side(dir("M", X)) or "below") end
  under(f, O, "M", r + 0.25, lines)
end }

C.tangentialquadrilateral = { args = 4, free = true, known = D.set("angles;radius;at;center;statement"), run = function(f, P, O)
  local q = f.q
  local w = given(O.angles) and list(O.angles, "angles") or { 268, 352, 75, 158 }
  if #w ~= 4 then fail("angles: Richtung der vier Beruehrpunkte auf AB, BC, CD, DA erwartet") end
  local r = positive(num(O.radius, f.q.values and 2.1 or 1.4), "radius")
  local total = 0
  local gap = {}
  for i = 1, 4 do
    gap[i] = (w[i] - w[(i + 2) % 4 + 1]) % 360          -- vor der Ecke i, von Seite i-1 zu Seite i
    if gap[i] < 1 or gap[i] > 175 then fail("angles: je zwei Beruehrpunkte muessen weniger als 175 Grad auseinander liegen") end
    total = total + gap[i]
  end
  if abs(total - 360) > 1e-6 then fail("angles: Beruehrpunkte gegen den Uhrzeigersinn angeben") end
  f:lua("z.M = " .. E.origin(O)) f:new("M")
  local T = { "T_1", "T_2", "T_3", "T_4" }
  for i = 1, 4 do polar(f, T[i], "M", r, w[i]) end
  for i = 1, 4 do polar(f, P[i], "M", r / math.cos(rad(gap[i] / 2)), w[i] - gap[i] / 2) end
  local text, find = E.labeller(O), set(O.find)
  outline(f, "euclid side", table.unpack(P))
  circle(f, "M", T[1], O.rest)
  f:next()
  local n = { "w", "x", "y", "z" }
  for i = 1, 4 do
    for _, t in ipairs({ T[i], T[(i + 2) % 4 + 1] }) do
      f:segment("euclid tangent part " .. i, P[i], t)
      inside(f, P[i], t, quantity(f, text, find, n[i], n[i], E.length(q, dist(P[i], t))), "M", q.values, { out = true })
    end
  end
  f:points("euclid helper point", table.unpack(T))
  if K.bool(O.center, true) then
    for i = 1, 4 do f:segment("euclid radius", "M", T[i]) E.square(f, P[i], T[i], "M", 0.22) end
    f:points(nil, "M") f:pointname("M", text, E.side(rad(w[1] - gap[1] / 2 + 180)))
  end
  f.step = 1
  f:points(nil, table.unpack(P))
  outward(f, "M", text, table.unpack(P))
  local low, x1, x2 = math.huge, math.huge, -math.huge
  for i = 1, 4 do local p = E.point(P[i]) low, x1, x2 = min(low, p.im), min(x1, p.re), max(x2, p.re) end
  below(f, O, low - 0.35, (x1 + x2) / 2, { "$a+c=(w+x)+(y+z)=(x+y)+(z+w)=b+d$" })
end }

--------------------------------------------------------------------------------
-- Tangenten, Potenzgerade
--------------------------------------------------------------------------------
C.tangents = { args = 2, free = true, known = D.set("radius;distance;at;statement"), run = function(f, P, O)
  local q = f.q
  local X, M = P[1], P[2]
  local r = positive(num(O.radius, q.values and 1.8 or 1.5), "radius")
  if not present(P) then
    f:lua(z(M) .. " = " .. E.origin(O))
    f:lua(("%s = %s - point:new(%s, 0)"):format(z(X), z(M), number(num(O.distance, q.values and 4.9 or 4.4))))
    f:new(X, M)
  end
  local d = dist(X, M)
  if d <= r + 1e-6 then fail("Der Punkt " .. X .. " muss ausserhalb des Kreises liegen") end
  local w, a = deg(dir(M, X)), deg(math.acos(r / d))
  polar(f, "T_1", M, r, w - a) polar(f, "T_2", M, r, w + a)
  local text, find = E.labeller(O), set(O.find)
  circle(f, M, "T_1", O.rest)
  f:points(nil, X, M)
  local low = E.point(M).im - r
  if K.bool(O.construct, true) then
    f:next()
    f:segment("euclid helper", X, M)
    f:lua("z.H = " .. f:line(X, M) .. ":midpoint()") f:new("H")
    f:points("euclid helper point", "H") f:pointname("H", text, "below")
    f:next()
    circle(f, "H", X, nil, "euclid compass")
    low = min(low, E.point("H").im - d / 2)
  end
  f:next()
  line(f, "euclid tangent", X, "T_1", 0, 0.8) line(f, "euclid tangent", X, "T_2", 0, 0.8)
  f:segment("euclid radius", M, "T_1") f:segment("euclid radius", M, "T_2")
  f:angle(X, "T_1", M, {}) f:angle(X, "T_2", M, {})
  local s = sqrt(d * d - r * r)
  if q.values or text("s") or find.s then f:segmentlabel(X, "T_1", quantity(f, text, find, "s", "s", E.length(q, s)), M) f:segmentlabel(X, "T_2", quantity(f, text, find, "s", "s", E.length(q, s)), M) end
  inside(f, M, "T_1", quantity(f, text, find, "r", "r", E.length(q, r)), X, q.values, { out = true })
  if q.values or text("d") or find.d then
    f:segment("euclid helper", X, M)
    f:segmentlabel(X, M, quantity(f, text, find, "d", "d", E.length(q, d)), "T_1", nil, "0.6")
  end
  f:points(nil, "T_1", "T_2") outward(f, M, text, "T_1", "T_2")
  f.step = 1
  f:pointname(X, text, E.side(rad(w))) f:pointname(M, text, E.side(rad(w + 180)))
  below(f, O, low, (E.point(X).re + E.point(M).re) / 2, { "$" .. over(X, "T_1") .. "=" .. over(X, "T_2") .. "=\\sqrt{d^2-r^2}" .. (q.values and next(find) == nil and eq(q, s) .. unit(q) or "") .. "$" })
end }

-- zwei Kreise: vorhandene Mittelpunkte oder M in at und N rechts daneben
local function twocircles(f, P, O, r1, r2, d)
  local r = given(O.radii) and list(O.radii, "radii") or { r1, r2 }
  if #r < 2 then fail("radii: zwei Werte erwartet") end
  for _, x in ipairs(r) do positive(x, "radii") end
  if not present({ P[1], P[2] }) then
    f:lua(z(P[1]) .. " = " .. E.origin(O))
    f:lua(("%s = %s + point:new(%s, 0)"):format(z(P[2]), z(P[1]), number(positive(num(O.distance, d), "distance"))))
    f:new(P[1], P[2])
  end
  return r, dist(P[1], P[2]), deg(dir(P[1], P[2]))
end
C.commontangents = { args = 2, free = true, known = D.set("kind;radii;distance;at;statement"), run = function(f, P, O)
  local q = f.q
  local M, N = P[1], P[2]
  local kind = given(O.kind) or "outer"
  if kind ~= "outer" and kind ~= "inner" and kind ~= "both" then fail("kind: outer, inner oder both, nicht " .. kind) end
  local r, d, w = twocircles(f, P, O, 1.4, kind == "both" and 1 or 0.7, kind == "both" and 5 or 4.2)
  local r1, r2 = r[1], r[2]
  if kind ~= "inner" and d <= abs(r1 - r2) + 1e-6 then fail("Ein Kreis liegt im anderen: keine aeusseren Tangenten") end
  if kind ~= "outer" and d <= r1 + r2 + 1e-6 then fail("Die Kreise schneiden sich: keine inneren Tangenten") end
  local text, find = E.labeller(O), set(O.find)
  local a = {}
  if kind ~= "inner" then
    a.outer = deg(math.acos((r1 - r2) / d))
    polar(f, "S_1", M, r1, w + a.outer) polar(f, "S_2", M, r1, w - a.outer) polar(f, "T_1", N, r2, w + a.outer) polar(f, "T_2", N, r2, w - a.outer)
  end
  if kind ~= "outer" then
    a.inner = deg(math.acos((r1 + r2) / d))
    polar(f, "U_1", M, r1, w + a.inner) polar(f, "U_2", M, r1, w - a.inner) polar(f, "V_1", N, r2, w + a.inner + 180) polar(f, "V_2", N, r2, w - a.inner + 180)
  end
  circle(f, M, kind == "inner" and "U_1" or "S_1", O.rest) circle(f, N, kind == "inner" and "V_1" or "T_1", O.rest)
  f:points(nil, M, N)
  f:pointname(M, text, E.side(rad(w + 180))) f:pointname(N, text, E.side(rad(w)))
  local low = min(E.point(M).im - r1, E.point(N).im - r2)
  if yes(O.construct) then
    if kind == "both" then fail("construct geht nur bei kind=outer oder kind=inner") end
    if r1 <= r2 and kind == "outer" then fail("construct braucht bei kind=outer einen groesseren ersten Kreis") end
    -- Hilfskreis mit r1 - r2 oder r1 + r2 um M, Tangente von N aus
    f:next()
    f:segment("euclid helper", M, N)
    local h = kind == "outer" and r1 - r2 or r1 + r2
    polar(f, "H_1", M, h, w + a[kind]) polar(f, "H_2", M, h, w - a[kind])
    circle(f, M, "H_1", nil, "euclid compass")
    f:next()
    f:lua("z.H = " .. f:line(M, N) .. ":midpoint()") f:new("H")
    circle(f, "H", M, nil, "euclid compass")
    f:points("euclid helper point", "H", "H_1", "H_2")
    f:segment("euclid helper", N, "H_1") f:segment("euclid helper", N, "H_2")
    low = min(low, E.point("H").im - d / 2, E.point(M).im - h)
  end
  f:next()
  local lines = {}
  local function pair(s, t, style, k, x, formula)
    for i = 1, 2 do
      local U, V = s .. "_" .. i, t .. "_" .. i
      line(f, style, U, V, 0.5)
      f:segment("euclid radius", M, U) f:segment("euclid radius", N, V)
      E.square(f, V, U, M, 0.22) E.square(f, U, V, N, 0.22)
      f:points(nil, U, V)
      outward(f, M, text, U) outward(f, N, text, V)
    end
    local U, V = s .. "_1", t .. "_1"
    if q.values or text(k) or find[k] then inside(f, U, V, quantity(f, text, find, k, k == "outer" and "s" or "t", E.length(q, x)), M, true, { out = true, pos = k == "outer" and 0.5 or 0.36 }) end
    lines[#lines + 1] = "$" .. over(U, V) .. "=" .. formula .. (q.values and next(find) == nil and eq(q, x) .. unit(q) or "") .. "$"
  end
  if a.outer then pair("S", "T", "euclid tangent", "outer", sqrt(d * d - (r1 - r2) ^ 2), "\\sqrt{d^2-(r_1-r_2)^2}") end
  if a.inner then pair("U", "V", "euclid chord 1", "inner", sqrt(d * d - (r1 + r2) ^ 2), "\\sqrt{d^2-(r_1+r_2)^2}") end
  below(f, O, low - 0.15, (E.point(M).re + E.point(N).re) / 2, lines)
end }

C.radicalaxis = { free = true, known = D.set("radii;distance;third;offset;tangents;at;statement"), run = function(f, P, O)
  local q = f.q
  if #P ~= 2 and #P ~= 3 then fail("Zwei oder drei Mittelpunkte erwartet, zum Beispiel {M,N}") end
  local M, N, X = P[1], P[2], P[3]
  local r, d, w = twocircles(f, P, O, 1.5, 1.1, X and 3.4 or 3.6)
  if X then
    if not E.point(X) then
      local t = K.splittop((given(O.third) or "(1.5,-2.7)"):match("^%((.*)%)$") or "")
      if #t ~= 2 then fail("third: Ort des dritten Mittelpunkts wie {(1.5,-2.7)} erwartet") end
      f:lua(("%s = %s + point:new(%s, %s)"):format(z(X), z(M), number(num(t[1], 0)), number(num(t[2], 0)))) f:new(X)
    end
    r[3] = r[3] or 0.9
    if abs(cross(M, N, X)) < 1e-6 then fail("Die drei Mittelpunkte duerfen nicht auf einer Geraden liegen") end
  end
  local text, find = E.labeller(O), set(O.find)
  local low = math.huge
  for i, m in ipairs(P) do
    f:lua(("%s = %s + point:new(%s, 0)"):format("z.R_" .. i, z(m), number(r[i]))) f:new("R_" .. i)
    circle(f, m, "R_" .. i, O.rest)
    f:points(nil, m)
    f:pointname(m, text, i == 1 and E.side(rad(w + 180)) or i == 2 and E.side(rad(w)) or "below")
    low = min(low, E.point(m).im - r[i])
  end
  -- Potenzgerade der Kreise i und j: F auf der Zentralen, G in Richtung des Lots
  local function axis(i, j, t)
    local U, V = P[i], P[j]
    local s = dist(U, V)
    local x = (s * s + r[i] ^ 2 - r[j] ^ 2) / (2 * s)
    local F, G = "F" .. t, "G" .. t
    f:lua(("%s = %s + %s * (%s - %s)"):format(z(F), z(U), number(x / s), z(V), z(U)))
    f:lua(("%s = %s + (%s - %s) * point:new(0, %s)"):format(z(G), z(F), z(V), z(U), number(1 / s)))
    f:new(F, G)
    return F, G
  end
  local lines
  if X then
    local ax = {}
    for i, p in ipairs({ { 1, 2, "_1" }, { 2, 3, "_2" }, { 1, 3, "_3" } }) do ax[i] = { axis(table.unpack(p)) } end
    f:lua(("z.Q = intersection(%s, %s)"):format(f:line(ax[1][1], ax[1][2]), f:line(ax[2][1], ax[2][2]))) f:new("Q")
    for i = 1, 3 do
      f:next()
      local F = ax[i][1]
      if dist(F, "Q") > 0.05 then line(f, "euclid locus", "Q", F, 1.4, 1.2) else line(f, "euclid locus", F, ax[i][2], 1.4, 0.4) end
    end
    f:points(nil, "Q") f:pointname("Q", text, "above right")
    lines = { (de(f) and "Die drei Potenzgeraden schneiden sich in $" or "The three radical axes meet in $") .. "Q$." }
  else
    f:segment("euclid helper", M, N)
    f:next()
    local F, G = axis(1, 2, "")
    local h = num(O.offset, max(r[1], r[2]) + 0.9)
    f:lua(("z.Q = z.F + %s * (z.G - z.F)"):format(number(h))) f:new("Q")
    local reach = max(r[1], r[2]) + 0.4
    local top = max(reach, h + 0.4)
    line(f, "euclid locus", "F", "G", reach, top - 1)
    E.square(f, N, "F", "G", 0.25)
    f:segmentlabel("F", "G", text("p", "$p$"), M, nil, short(-0.7 * reach))
    low = min(low, E.point("F").im - reach)
    local t2 = dist("Q", M) ^ 2 - r[1] ^ 2
    if K.bool(O.tangents, true) then
      if t2 <= 1e-6 then fail("offset: Q liegt in den Kreisen, dort gibt es keine Tangenten") end
      f:next()
      local s = sqrt(t2)
      for i, m in ipairs({ M, N }) do
        local a = deg(math.acos(r[i] / dist(m, "Q")))
        polar(f, "T_" .. i, m, r[i], deg(dir(m, "Q")) + (i == 1 and a or -a))
        f:segment("euclid tangent", "Q", "T_" .. i)
        f:segment("euclid radius", m, "T_" .. i)
        E.square(f, "Q", "T_" .. i, m, 0.22)
        f:segmentlabel("Q", "T_" .. i, quantity(f, text, find, "s", "s", E.length(q, s)), m)
        f:points(nil, "T_" .. i)
        outward(f, m, text, "T_" .. i)
      end
      f:points(nil, "Q") f:pointname("Q", text, "above right")
    end
    lines = { "$" .. over("Q", "T_1") .. "=" .. over("Q", "T_2") .. (q.values and next(find) == nil and eq(q, sqrt(max(0, t2))) .. unit(q) or "") .. "$" }
    if not K.bool(O.tangents, true) then lines = { "$" .. over(M, "F") .. "^2-r_1^2=" .. over(N, "F") .. "^2-r_2^2$" } end
  end
  below(f, O, low, (E.point(M).re + E.point(N).re) / 2, lines)
end }

--------------------------------------------------------------------------------
-- Bezeichnungen am Kreis
--------------------------------------------------------------------------------
local words = {
  chord = { "Sehne", "chord" }, secant = { "Sekante", "secant" }, tangent = { "Tangente", "tangent" }, external = { "Passante", "external line" },
  radius = { "Radius", "radius" }, diameter = { "Durchmesser", "diameter" }, sector = { "Kreissektor", "sector" }, segment = { "Kreissegment", "segment" },
  arc = { "Kreisbogen", "arc" }, circumference = { "Kreislinie", "circle" }, center = { "Mittelpunkt", "centre" },
}
C.circleparts = { raw = true, known = D.set("radius;at"), run = function(f, arg, O)
  local r = positive(num(O.radius, 2), "radius")
  local text = E.labeller(O)
  local want = {}
  local t = trim(arg)
  if t == "lines" then t = "external,tangent,secant,chord" elseif t == "areas" then t = "radius,diameter,sector,segment,arc" end
  for _, k in ipairs(K.splittop(t)) do
    k = trim(k)
    if k ~= "" then if not words[k] then fail(k .. " unbekannt (chord, secant, tangent, external, radius, diameter, sector, segment, arc, circumference, center)") end want[k] = true end
  end
  if next(want) == nil then fail("Liste erwartet, zum Beispiel {chord,secant,tangent}") end
  f:lua("z.M = " .. E.origin(O)) f:lua(("z.R = z.M + point:new(%s, 0)"):format(number(r)))
  f:new("M", "R")
  local function word(k) return text(k, words[k][de(f) and 1 or 2]) end
  local function at(n, x, y) f:lua(("%s = z.M + point:new(%s, %s)"):format(z(n), number(x), number(y))) f:new(n) end
  local function area(style, A, B, sector) -- Sektor oder Segment von A bis B gegen den Uhrzeigersinn
    local s = deg(dir("M", A))
    local e = s + (deg(dir("M", B)) - s) % 360
    f:tex(("\\filldraw%s %s(%s) arc[start angle=%s, end angle=%s, radius=%s] -- cycle;"):format(opt("euclid side", style), sector and "(M) -- " or "", A, short(s, 3), short(e, 3), short(r, 4)))
  end
  local function node(k, x, y, o) local s = word(k) local p = E.point("M") if s then f:tex(("\\node%s at (%s,%s) {%s};"):format(opt("euclid label", o), short(p.re + x, 3), short(p.im + y, 3), s)) end end
  local function pol(n, w) polar(f, n, "M", r, w) end
  local dots = {}
  if want.sector then pol("S_1", 195) pol("S_2", 245) area("euclid area 1", "S_1", "S_2", true) end
  if want.segment then pol("S_3", 285) pol("S_4", 350) area("euclid area 2", "S_3", "S_4") end
  circle(f, "M", "R", O.rest)
  if want.arc then
    pol("S_5", 100) pol("S_6", 150)
    arc(f, "euclid locus", "M", "S_5", 50)
    node("arc", r * math.cos(rad(125)), r * math.sin(rad(125)), "above left")
  end
  -- waagerechte Geraden; der Text steht rechts neben der Geraden
  local right = r + 0.6
  local function long(k, style, y)
    at(k:sub(1, 1):upper() .. "_1", -right, y) at(k:sub(1, 1):upper() .. "_2", right, y)
    f:segment(style, k:sub(1, 1):upper() .. "_1", k:sub(1, 1):upper() .. "_2")
    node(k, right, y, "right")
  end
  if want.external then long("external", "euclid parallel", 1.35 * r) end
  if want.tangent then long("tangent", "euclid tangent", r) at("B", 0, r) dots[#dots + 1] = "B" end
  if want.secant then
    long("secant", "euclid chord 1", 0.55 * r)
    local x = r * sqrt(1 - 0.55 ^ 2)
    at("P", -x, 0.55 * r) at("Q", x, 0.55 * r) dots[#dots + 1] = "P" dots[#dots + 1] = "Q"
  end
  if want.chord then
    local x = r * sqrt(1 - 0.45 ^ 2)
    at("C_1", -x, -0.45 * r) at("C_2", x, -0.45 * r) dots[#dots + 1] = "C_1" dots[#dots + 1] = "C_2"
    f:segment("euclid chord 2", "C_1", "C_2")
    f:segmentlabel("C_2", "C_1", word("chord"))
  end
  if want.diameter then
    pol("D_1", 170) pol("D_2", 350)
    f:segment("euclid chord 1", "D_1", "D_2")
    dots[#dots + 1] = "D_1" dots[#dots + 1] = "D_2"
    local s = word("diameter")
    if s then f:tex("\\path (D_1) -- node[euclid label, sloped, above, pos=0.27] {" .. s .. "} (D_2);") end
  end
  if want.radius then
    pol("A", 55)
    f:segment("euclid chord 2", "M", "A") dots[#dots + 1] = "A"
    local s = word("radius")
    if s then f:tex("\\path (M) -- node[euclid label, sloped, above] {" .. s .. "} (A);") end
  end
  if want.sector then node("sector", r * 1.02 * math.cos(rad(220)), r * 1.02 * math.sin(rad(220)), "below left") end
  if want.segment then node("segment", r * 1.02 * math.cos(rad(317)), r * 1.02 * math.sin(rad(317)), "below right") end
  if want.circumference then node("circumference", r * math.cos(rad(5)), r * math.sin(rad(5)), "right") end
  dots[#dots + 1] = "M"
  f:points(nil, table.unpack(dots))
  f:pointname("M", text, want.diameter and "below right" or "below")
  if want.center then
    local p = E.point("M")
    local s = word("center")
    if s then f:tex(("\\draw[euclid extension] (M) -- (%s,%s) node[euclid label, left, text=black] {%s};"):format(short(p.re - r - 0.3, 3), short(p.im + 0.25 * r, 3), s)) end
  end
end }
return E
