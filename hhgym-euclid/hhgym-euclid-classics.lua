-- hhgym-euclid-classics.lua -- beruehmte Saetze und Figuren (Bibliothek classics)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
local E = require("hhgym-euclid")
local K = require("hhgym-base")
local D = require("hhgym-base-draw")
local key, number, short, opt = E.key, E.number, E.short, E.opt
local dist, dir, cross, angle = E.dist, E.dir, E.cross, E.angle
local num = D.reader("hhgym-euclid").num
local rad, deg, abs, min, max, sqrt, pi = math.rad, math.deg, math.abs, math.min, math.max, math.sqrt, math.pi
local eq, set, quantity, fill, outline = E.eq, E.findset, E.quantity, E.fill, E.outline
local list, present, polar, low, base, gap = E.list, E.present, E.polar, E.low, E.trianglebase, E.gap
local C = E.commands
local function fail(s) error(s, 0) end
local function z(n) return "z." .. key(n) end
local function yes(v) return K.bool(v, false) end
local function on(v) return K.bool(v, true) end
local function given(v) return v ~= nil and v ~= true and tostring(v) or nil end
local function de(f) return f.q.lang == "de" end
local function m(...) local t = { ... } for i, n in ipairs(t) do t[i] = E.mathname(n) end return table.concat(t) end
local function over(a, b) return "\\overline{" .. m(a, b) .. "}" end
local function ratio(a, b, c, d) return "\\dfrac{" .. over(a, b) .. "}{" .. over(c, d) .. "}" end
local function away(n, M) return E.side(dir(M, n)) end
local function ticks(f, k, ...)
  local t = {}
  for _, s in ipairs({ ... }) do t[#t + 1] = s[1] .. "," .. s[2] end
  f:tex("\\tkzMarkSegments[euclid mark, mark=" .. k .. ", size=3pt](" .. table.concat(t, " ") .. ")")
end
local function circle(f, M, A, style, rest) f:tex("\\tkzDrawCircle" .. opt(style, rest) .. "(" .. M .. "," .. A .. ")") end
local function longline(f, style, A, B, u, v)
  local d = dist(A, B)
  f:tex(("\\tkzDrawLine%s(%s,%s)"):format(opt(style, ("add=%s and %s"):format(short(u / d, 3), short((v or u) / d, 3))), A, B))
end
local function on3(P, names) -- Punkte einer geraden Linie: die beiden aeussersten
  local best, a, b = -1
  for i = 1, #names do for j = i + 1, #names do local d = dist(names[i], names[j]) if d > best then best, a, b = d, names[i], names[j] end end end
  return a, b
end
local fills = { "euclid first angle", "euclid second angle", "euclid third angle" }
local sides = E.trianglekeys
local function known(s) return D.set(sides .. ";" .. s .. ";statement") end

--------------------------------------------------------------------------------
-- Ceva, Menelaos
--------------------------------------------------------------------------------
-- Teilstrecken: Text ist der Zahlenwert (values), gesucht (find) oder nichts
local function parts(f, O, text, find, L)
  for i, s in ipairs(L) do
    f:segment(i % 2 == 1 and "euclid first part" or "euclid second part", s[1], s[2])
    local k = s[1] .. s[2]
    if text(k) or find[k] or f.q.values then
      f:segmentlabel(s[1], s[2], find[k] and quantity(f, text, find, k, over(s[1], s[2]), E.length(f.q, dist(s[1], s[2]))) or text(k, "$" .. E.length(f.q, dist(s[1], s[2])) .. "$"), s[3])
    end
  end
end
local function product(L)
  return "$" .. ratio(L[1][1], L[1][2], L[2][1], L[2][2]) .. "\\cdot" .. ratio(L[3][1], L[3][2], L[4][1], L[4][2]) .. "\\cdot" .. ratio(L[5][1], L[5][2], L[6][1], L[6][2]) .. "=1$"
end
C.ceva = { args = 3, free = true, known = known("weights;point"), run = function(f, P, O)
  local A, B, X = P[1], P[2], P[3]
  local T, _, text, find = base(f, P, O, { a = "4.6", b = "4.1", c = "5.2" })
  local S = given(O.point) or "P"
  if not E.point(S) then
    local w = O.weights and list(O.weights, "weights") or { 3, 2, 2.4 }
    if #w ~= 3 or min(w[1], w[2], w[3]) <= 0 then fail("weights: drei positive Zahlen erwartet, zum Beispiel {3,2,2}") end
    f:lua(("%s = (%s * %s + %s * %s + %s * %s) / %s"):format(z(S), number(w[1]), z(A), number(w[2]), z(B), number(w[3]), z(X), number(w[1] + w[2] + w[3]))) f:new(S)
  end
  local sg = cross(A, B, X)
  if cross(A, B, S) * sg <= 0 or cross(B, X, S) * sg <= 0 or cross(X, A, S) * sg <= 0 then fail("Der Punkt " .. S .. " muss im Dreieck liegen") end
  f:next()
  for i, n in ipairs({ "D", "E", "F" }) do
    f:lua(("%s = intersection(%s, %s)"):format(z(n), f:line(P[i], S), f:line(P[i % 3 + 1], P[(i + 1) % 3 + 1]))) f:new(n)
    f:segment("euclid cevian", P[i], n, O.rest)
  end
  f:next()
  local L = { { A, "F", X }, { "F", B, X }, { B, "D", A }, { "D", X, A }, { X, "E", B }, { "E", A, B } }
  parts(f, O, text, find, L)
  f:points(nil, "D", "E", "F", S)
  f:pointname("D", text, away("D", A)) f:pointname("E", text, away("E", B)) f:pointname("F", text, away("F", X))
  f:pointname(S, text, gap(S, { A, B, X, "D", "E", "F" }))
  f.step = 1 f:points(nil, A, B, X) f:vertices(P, text)
  f.step = f.steps
  low(f, P)(O, { product(L) }, 1)
end }
C.menelaus = { args = 3, free = true, known = known("cut"), run = function(f, P, O)
  local A, B, X = P[1], P[2], P[3]
  local T, _, text, find = base(f, P, O, { a = "3.6", b = "3.9", c = "4.4" })
  local t = O.cut and list(O.cut, "cut") or { 0.7, 0.65 }
  if #t ~= 2 or min(t[1], t[2]) <= 0 or max(t[1], t[2]) >= 1 then fail("cut: zwei Zahlen zwischen 0 und 1 erwartet, zum Beispiel {0.7,0.65}") end
  f:lua(("z.F = %s + %s * (%s - %s)"):format(z(A), number(t[1]), z(B), z(A)))
  f:lua(("z.D = %s + %s * (%s - %s)"):format(z(B), number(t[2]), z(X), z(B))) f:new("F", "D")
  local d = t[1] * t[2] / (1 - t[1]) / (1 - t[2]) -- EA : CE
  if abs(d - 1) < 1e-3 then fail("cut: Die Gerade ist parallel zur Seite " .. A .. X) end
  f:lua(("z.E = intersection(%s, %s)"):format(f:line("F", "D"), f:line(X, A))) f:new("E")
  f:next()
  local near = dist("E", A) < dist("E", X) and A or X
  f:segment("euclid helper", near, "E")
  local a, b = on3(P, { "D", "E", "F" })
  longline(f, opt("euclid transversal", O.rest):sub(2, -2), a, b, 0.5)
  f:next()
  local L = { { A, "F", X }, { "F", B, X }, { B, "D", A }, { "D", X, A } }
  parts(f, O, text, find, L)
  -- CE und EA liegen uebereinander: als Masslinien neben der Seite
  local w = cross(X, "E", B) > 0 and 1 or -1
  local function measure(U, V, o, style)
    local k = U .. V
    local s = text(k, f.q.values and "$" .. E.length(f.q, dist(U, V)) .. "$" or nil)
    if find[k] then s = quantity(f, text, find, k, over(U, V), E.length(f.q, dist(U, V))) end
    f:measure(U, V, o, s, style)
  end
  measure(X, "E", w * (near == X and 0.35 or 0.75), "euclid first part, line width=0.8pt")
  measure("E", A, -w * (near == X and 0.75 or 0.35), "euclid second part, line width=0.8pt")
  L[5], L[6] = { X, "E" }, { "E", A }
  f:points(nil, "D", "E", "F")
  f:pointname("D", text, gap("D", { "E", "F", B, X })) f:pointname("E", text, gap("E", { a == "E" and b or a, A, X })) f:pointname("F", text, gap("F", { A, B, "D" }, { "D" }))
  f.step = 1 f:points(nil, A, B, X) f:vertices(P, text)
  f.step = f.steps
  low(f, { A, B, X, "E" })(O, { product(L) }, 1)
end }

--------------------------------------------------------------------------------
-- Napoleon, Morley, Simson
--------------------------------------------------------------------------------
C.napoleon = { args = 3, free = true, known = known("inner;circles;centers"), run = function(f, P, O)
  local T, _, text = base(f, P, O, { a = "2.9", b = "2.2", c = "3.3" })
  local inner = yes(O.inner)
  local s = (cross(P[1], P[2], P[3]) > 0 and -1 or 1) * (inner and -1 or 1)
  local names, N = { "A_1", "B_1", "C_1" }, { "N_1", "N_2", "N_3" }
  local new = #f.lines + 1
  f:next()
  for i = 1, 3 do
    local u, v = P[i % 3 + 1], P[(i + 1) % 3 + 1]
    f:lua(("%s = %s:rotation(math.rad(%s), %s)"):format(z(names[i]), z(u), number(60 * s), z(v))) f:new(names[i])
    f:lua(("%s = (%s + %s + %s) / 3"):format(z(N[i]), z(u), z(v), z(names[i]))) f:new(N[i])
    f:tex("\\tkzDrawPolygon" .. opt(inner and "euclid helper" or "euclid outer triangle") .. "(" .. u .. "," .. v .. "," .. names[i] .. ")")
  end
  if yes(O.circles) then
    f:next()
    for i = 1, 3 do circle(f, N[i], P[i % 3 + 1], "euclid circle") end
  end
  if yes(O.centers) then
    for i = 1, 3 do for _, v in ipairs({ P[i % 3 + 1], P[(i + 1) % 3 + 1], names[i] }) do f:segment("euclid helper", N[i], v) end end
  end
  f:next()
  fill(f, "euclid result area", N[1], N[2], N[3])
  outline(f, opt("euclid result", O.rest):sub(2, -2), N[1], N[2], N[3])
  ticks(f, "|", { N[1], N[2] }, { N[2], N[3] }, { N[3], N[1] })
  outline(f, "euclid side", P[1], P[2], P[3])
  f:points(nil, N[1], N[2], N[3])
  for i = 1, 3 do f:pointname(N[i], text, gap(N[i], { N[i % 3 + 1], N[(i + 1) % 3 + 1] })) end
  f.step = 2
  f:points(nil, names[1], names[2], names[3])
  for i = 1, 3 do f:pointname(names[i], text, gap(names[i], { P[i % 3 + 1], P[(i + 1) % 3 + 1] })) end
  f.step = 1 f:points(nil, table.unpack(P))
  for i = 1, 3 do f:pointname(P[i], text, gap(P[i], { P[i % 3 + 1], P[(i + 1) % 3 + 1], names[i % 3 + 1], names[(i + 1) % 3 + 1] })) end
  f.step = f.steps
  low(f, { P[1], P[2], P[3], names[1], names[2], names[3] })(O, { "$" .. over(N[1], N[2]) .. "=" .. over(N[2], N[3]) .. "=" .. over(N[3], N[1]) .. eq(f.q, dist(N[1], N[2])) .. (f.q.unit ~= "" and "\\,\\mathrm{" .. f.q.unit .. "}" or "") .. "$" }, 0.7)
end }

C.morley = { args = 3, free = true, known = known("marks;lines"), run = function(f, P, O)
  local T, _, text = base(f, P, O, { a = "5.2", b = "4.6", c = "5.6" })
  local s = cross(P[1], P[2], P[3]) > 0 and 1 or -1
  local w = {}
  for i = 1, 3 do w[i] = angle(P[i % 3 + 1], P[i], P[(i + 1) % 3 + 1]) end
  local M = { "M_1", "M_2", "M_3" }
  for i = 1, 3 do -- M_i liegt an der Seite gegenueber P[i]
    local j, k = i % 3 + 1, (i + 1) % 3 + 1
    f:lua(("z.U = %s:rotation(math.rad(%s), %s)"):format(z(P[j]), number(s * w[j] / 3), z(P[k])))
    f:lua(("z.V = %s:rotation(math.rad(%s), %s)"):format(z(P[k]), number(-s * w[k] / 3), z(P[j])))
    f:lua(("%s = intersection(line:new(%s, z.U), line:new(%s, z.V))"):format(z(M[i]), z(P[j]), z(P[k]))) f:new(M[i])
  end
  f:next()
  for i = 1, 3 do
    local j, k = i % 3 + 1, (i + 1) % 3 + 1
    if on(O.marks) then
      local seq = { P[j], M[k], M[j], P[k] }
      for n = 1, 3 do f:angle(seq[n], P[i], seq[n + 1], { size = 0.55 + 0.06 * n, fill = fills[i], right = false }) end
    end
    if on(O.lines) then f:segment("euclid cevian", P[i], M[j]) f:segment("euclid cevian", P[i], M[k]) end
  end
  f:next()
  fill(f, "euclid result area", M[1], M[2], M[3])
  outline(f, opt("euclid result", O.rest):sub(2, -2), M[1], M[2], M[3])
  ticks(f, "|", { M[1], M[2] }, { M[2], M[3] }, { M[3], M[1] })
  f:points(nil, M[1], M[2], M[3])
  for i = 1, 3 do f:pointname(M[i], text, gap(M[i], { M[i % 3 + 1], M[(i + 1) % 3 + 1], P[i % 3 + 1], P[(i + 1) % 3 + 1] })) end
  f.step = 1
  outline(f, "euclid side", P[1], P[2], P[3])
  f:points(nil, table.unpack(P)) f:vertices(P, text)
  f.step = f.steps
  low(f, P)(O, { "$" .. over(M[1], M[2]) .. "=" .. over(M[2], M[3]) .. "=" .. over(M[3], M[1]) .. eq(f.q, dist(M[1], M[2])) .. (f.q.unit ~= "" and "\\,\\mathrm{" .. f.q.unit .. "}" or "") .. "$" }, 0.7)
end }

C.simson = { args = 3, free = true, known = known("position;point"), run = function(f, P, O)
  local T, _, text = base(f, P, O, { a = "3.6", b = "3.2", c = "4.1" })
  f:lua("z.U = " .. T .. ".circumcenter") f:new("U")
  local r = dist("U", P[1])
  local S = given(O.point) or "P"
  if E.point(S) then
    if abs(dist("U", S) - r) > 1e-3 * r then fail("Der Punkt " .. S .. " liegt nicht auf dem Umkreis") end
  else polar(f, S, "U", r, num(O.position, deg(dir("U", P[2]) + (dir("U", P[3]) - dir("U", P[2]) + pi) % (2 * pi) / 2 - pi / 2) + 12)) end
  for i = 1, 3 do if dist(S, P[i]) < 0.02 * r then fail("position: " .. S .. " darf nicht auf einer Ecke liegen") end end
  circle(f, "U", P[1], "euclid circle")
  f:next()
  local F = { "F_1", "F_2", "F_3" }
  for i = 1, 3 do
    local u, v = P[i % 3 + 1], P[(i + 1) % 3 + 1]
    f:lua(("%s = %s:projection(%s)"):format(z(F[i]), f:line(u, v), z(S))) f:new(F[i])
    local a, b, d = dist(F[i], u), dist(F[i], v), dist(u, v)
    if a + b > d + 1e-6 then f:segment("euclid helper", a < b and u or v, F[i]) end
    f:segment("euclid cevian", S, F[i])
    if dist(S, F[i]) > 0.3 then E.square(f, S, F[i], a > b and u or v, 0.22) end
  end
  f:next()
  local a, b = on3(P, F)
  longline(f, opt("euclid result", O.rest):sub(2, -2), a, b, 0.6)
  f:points(nil, S, F[1], F[2], F[3])
  f:pointname(S, text, away(S, "U"))
  for i = 1, 3 do local o = F[i] == a and b or a f:pointname(F[i], text, gap(F[i], { S, o, P[i % 3 + 1], P[(i + 1) % 3 + 1] }, { o })) end
  f.step = 1 f:points(nil, P[1], P[2], P[3], "U") f:vertices(P, text) f:pointname("U", text, "below")
  f.step = f.steps
  low(f, { "U", F[1], F[2], F[3] }, "U", r)(O, { de(f) and "$F_1$, $F_2$, $F_3$ liegen auf einer Geraden" or "$F_1$, $F_2$, $F_3$ lie on one line" }, 0.5)
end }

--------------------------------------------------------------------------------
-- Varignon, Schmetterling, Apollonios
--------------------------------------------------------------------------------
C.varignon = { args = 4, free = true, known = D.set("diagonals;at;statement"), run = function(f, P, O)
  local text = E.labeller(O)
  if not present(P) then
    f:lua(z(P[1]) .. " = " .. E.origin(O)) f:new(P[1])
    for i, p in ipairs({ { 4.6, 0.5 }, { 3.5, 3.1 }, { 0.8, 2.5 } }) do f:lua(("%s = %s + point:new(%s, %s)"):format(z(P[i + 1]), z(P[1]), number(p[1]), number(p[2]))) f:new(P[i + 1]) end
  end
  outline(f, "euclid side", table.unpack(P))
  f:next()
  local M = {}
  for i = 1, 4 do
    M[i] = "M_" .. i
    f:lua(z(M[i]) .. " = " .. f:line(P[i], P[i % 4 + 1]) .. ":midpoint()") f:new(M[i])
    ticks(f, ({ "|", "||", "|||", "x" })[i], { P[i], M[i] }, { M[i], P[i % 4 + 1] })
  end
  f:points(nil, table.unpack(M))
  if on(O.diagonals) then f:next() f:segment("euclid helper", P[1], P[3]) f:segment("euclid helper", P[2], P[4]) end
  f:next()
  fill(f, "euclid result area", table.unpack(M))
  outline(f, opt("euclid result", O.rest):sub(2, -2), table.unpack(M))
  f.step = 2 f:vertices(M, text)
  f.step = 1 f:points(nil, table.unpack(P)) f:vertices(P, text)
  f.step = f.steps
  low(f, P)(O, { "$" .. over(M[1], M[2]) .. "\\parallel" .. over(M[3], M[4]) .. ",\\quad" .. over(M[2], M[3]) .. "\\parallel" .. over(M[4], M[1]) .. "$" }, 0.7)
end }

C.butterfly = { raw = true, known = D.set("radius;height;angles;at;fill;statement"), run = function(f, _, O)
  local text, find = E.labeller(O), set(O.find)
  local r, h = num(O.radius, 2.2), num(O.height, 0.7)
  if r <= 0 or abs(h) >= r then fail("height muss kleiner als radius sein") end
  local w = O.angles and list(O.angles, "angles") or { 35, 115 }
  if #w ~= 2 or min(w[1], w[2]) <= 0 or max(w[1], w[2]) >= 180 or w[1] == w[2] then fail("angles: zwei verschiedene Winkel zwischen 0 und 180 Grad erwartet") end
  table.sort(w)
  f:lua("z.O = " .. E.origin(O))
  f:lua(("z.M = z.O + point:new(0, %s)"):format(number(h)))
  local c = sqrt(r * r - h * h)
  f:lua(("z.P = z.M - point:new(%s, 0)"):format(number(c))) f:lua(("z.Q = z.M + point:new(%s, 0)"):format(number(c))) f:new("O", "M", "P", "Q")
  circle(f, "O", "P", "euclid circle")
  f:segment("euclid side", "P", "Q", O.rest)
  f:tex("\\tkzMarkSegment[euclid mark, mark=||, size=3pt, pos=0.2](P,M)") f:tex("\\tkzMarkSegment[euclid mark, mark=||, size=3pt, pos=0.8](M,Q)")
  f:next()
  for i, n in ipairs({ { "A", "B" }, { "C", "D" } }) do -- Sehne durch M in Richtung w
    local s, k = -h * math.sin(rad(w[i])), 0
    k = sqrt(s * s + c * c)
    polar(f, n[1], "M", s + k, w[i]) polar(f, n[2], "M", s - k, w[i])
    f:segment("euclid cevian", n[1], n[2])
  end
  f:next()
  if on(O.fill) then fill(f, "euclid butterfly area", "A", "M", "D") fill(f, "euclid butterfly area", "C", "M", "B") end
  f:segment("euclid cevian", "A", "D") f:segment("euclid cevian", "B", "C")
  f:lua("z.X = intersection(" .. f:line("B", "C") .. ", " .. f:line("P", "Q") .. ")") f:lua("z.Y = intersection(" .. f:line("A", "D") .. ", " .. f:line("P", "Q") .. ")") f:new("X", "Y")
  f:next()
  f:segment("euclid first part", "X", "M") f:segment("euclid second part", "M", "Y")
  for _, s in ipairs({ { "X", "M" }, { "M", "Y" } }) do
    local k = s[1] .. s[2]
    if f.q.values or find[k] or text(k) then f:segmentlabel(s[1], s[2], find[k] and quantity(f, text, find, k, over(s[1], s[2]), E.length(f.q, dist(s[1], s[2]))) or text(k, "$" .. E.length(f.q, dist(s[1], s[2])) .. "$"), "A") end
  end
  f:points(nil, "X", "Y") f:pointname("X", text, "below left") f:pointname("Y", text, "below right")
  f.step = 2 f:points(nil, "A", "B", "C", "D") for _, n in ipairs({ "A", "B", "C", "D" }) do f:pointname(n, text, away(n, "O")) end
  f.step = 1 f:points(nil, "P", "Q", "M") f:pointname("P", text, away("P", "O")) f:pointname("Q", text, away("Q", "O"))
  f:pointname("M", text, gap("M", { "A", "B", "C", "D", "P", "Q" }))
  f.step = f.steps
  low(f, { "O" }, "O", r)(O, { "$" .. over("X", "M") .. "=" .. over("M", "Y") .. "$" }, 0.6)
end }

C.apolloniuscircle = { args = 2, free = true, known = D.set("ratio;length;position;at;bisectors;statement"), run = function(f, P, O)
  local text, find = E.labeller(O), set(O.find)
  local A, B = P[1], P[2]
  local k
  local m_, n_ = tostring(O.ratio or "2"):match("^%s*([%d%.]+)%s*:%s*([%d%.]+)%s*$")
  if m_ then k = num(m_) / num(n_) else k = num(O.ratio, 2) end
  if not (k > 0) or k == math.huge or abs(k - 1) < 0.02 then fail("ratio: positive Zahl ungleich 1 oder Verhaeltnis wie 3:2 erwartet") end
  if not present(P) then f:lua(z(A) .. " = " .. E.origin(O)) f:lua(("%s = %s + point:new(%s, 0)"):format(z(B), z(A), number(num(O.length, 3.4)))) f:new(A, B) end
  f:segment("euclid side", A, B)
  f:next()
  f:lua(("z.S = %s + %s * (%s - %s)"):format(z(A), number(k / (k + 1)), z(B), z(A)))
  f:lua(("z.T = %s + %s * (%s - %s)"):format(z(A), number(k / (k - 1)), z(B), z(A))) f:new("S", "T")
  f:segment("euclid helper", k > 1 and B or A, "T")
  f:next()
  f:lua("z.M = " .. f:line("S", "T") .. ":midpoint()") f:new("M")
  circle(f, "M", "S", "euclid result", O.rest)
  f:next()
  local r = dist("M", "S")
  local s = k > 1 and 1 or -1
  polar(f, "P", "M", r, deg(dir("M", "S")) - s * num(O.position, 65))
  f:segment("euclid first part", "P", A) f:segment("euclid second part", "P", B)
  local q = f.q
  for _, e in ipairs({ { A, "P", B }, { B, "P", A } }) do
    local n = e[1] .. "P"
    if q.values or find[n] or text(n) then f:segmentlabel(e[1], "P", find[n] and quantity(f, text, find, n, over(e[1], "P"), E.length(q, dist(e[1], "P"))) or text(n, "$" .. E.length(q, dist(e[1], "P")) .. "$"), e[3]) end
  end
  if yes(O.bisectors) then
    f:next()
    f:segment("euclid cevian", "P", "S") f:segment("euclid cevian", "P", "T") E.square(f, "S", "P", "T", 0.28)
    f:angle(A, "P", "S", { fill = fills[1], right = false }) f:angle("S", "P", B, { fill = fills[1], right = false })
  end
  f:points(nil, "P") f:pointname("P", text, away("P", "M"))
  f.step = 3 f:points(nil, "M") f:pointname("M", text, "below")
  f.step = 2 f:points(nil, "S", "T") f:pointname("S", text, s > 0 and "below left" or "below right") f:pointname("T", text, s > 0 and "below right" or "below left")
  f.step = 1 f:points(nil, A, B) f:pointname(A, text, s > 0 and "left" or "below") f:pointname(B, text, s > 0 and "below" or "right")
  f.step = f.steps
  low(f, { A, B }, "M", r)(O, { "$" .. ratio(A, "P", B, "P") .. "=" .. ratio(A, "S", B, "S") .. "=" .. ratio(A, "T", B, "T") .. "=" .. (m_ and "\\dfrac{" .. E.show(q, num(m_)) .. "}{" .. E.show(q, num(n_)) .. "}" or E.show(q, k)) .. "$" }, 1)
end }

--------------------------------------------------------------------------------
-- Dreiteilung des Winkels, Tangram
--------------------------------------------------------------------------------
C.trisection = { raw = true, known = D.set("angle;radius;at;statement"), run = function(f, _, O)
  local q = f.q
  local text, find = E.labeller(O), set(O.find)
  local a, r = num(O.angle, 66), num(O.radius, 1.9)
  if a <= 0 or a >= 135 then fail("angle muss zwischen 0 und 135 Grad liegen") end
  if r <= 0 then fail("radius muss positiv sein") end
  f:lua("z.M = " .. E.origin(O)) f:new("M")
  polar(f, "B", "M", r, 0) polar(f, "A", "M", r, a)
  f:lua(("z.G = z.M - point:new(%s, 0)"):format(number(r)))
  f:new("G")
  f:angle("B", "M", "A", { fill = fills[1], right = false, text = quantity(f, text, find, "alpha", "\\alpha", E.degrees(q, a)) })
  circle(f, "M", "B", "euclid circle")
  f:segment("euclid side", "M", "A") f:segment("euclid side", "M", "B")
  f:next()
  local c = 2 * r * math.cos(rad(a / 3))
  f:lua(("z.C = z.M - point:new(%s, 0)"):format(number(c))) f:new("C")
  f:segment("euclid helper", "M", "C")
  f:next()
  polar(f, "D", "M", r, 180 - a / 3)
  f:angle("M", "C", "D", { fill = fills[2], right = false, size = 0.75, text = quantity(f, text, find, "third", "\\alpha/3", E.degrees(q, a / 3)) })
  f:segment("euclid result", "C", "A", O.rest)
  f:next()
  f:segment("euclid cevian", "M", "D")
  ticks(f, "|", { "C", "D" }, { "D", "M" }, { "M", "A" })
  f:points(nil, "D") f:pointname("D", text, away("D", "M"))
  f.step = 2 f:points(nil, "C") f:pointname("C", text, "below")
  f.step = 1 f:points(nil, "M", "A", "B") f:pointname("M", text, "below") f:pointname("A", text, away("A", "M")) f:pointname("B", text, "right")
  f.step = f.steps
  low(f, { "C", "B" }, "M", r)(O, { "$" .. over("C", "D") .. "=" .. over("D", "M") .. "=" .. over("M", "A") .. "\\;\\Rightarrow\\;\\sphericalangle " .. m("A", "C", "B") .. "=\\tfrac13\\,\\alpha" .. (next(find) == nil and eq(q, a / 3) .. "^\\circ" or "") .. "$" }, 0.6)
end }

-- Teile im Quadrat mit Seite 4; die beiden grossen Dreiecke bilden die obere Haelfte
local pieces = {
  { { 0, 0 }, { 2, 2 }, { 0, 4 } }, { { 0, 4 }, { 2, 2 }, { 4, 4 } }, { { 2, 0 }, { 4, 0 }, { 4, 2 } }, { { 0, 0 }, { 2, 0 }, { 1, 1 } },
  { { 2, 0 }, { 3, 1 }, { 2, 2 }, { 1, 1 } }, { { 2, 2 }, { 3, 1 }, { 3, 3 } }, { { 3, 1 }, { 4, 2 }, { 4, 4 }, { 3, 3 } },
}
local shapes = { -- wohin die obere Haelfte kommt, Mitte der Figur
  square = { function(x, y) return x, y end, 2, 2 },
  triangle = { function(x, y) return 8 - y, x end, 4, 1.4 },
  parallelogram = { function(x, y) return x + 4, y end, 4, 2 },
}
C.tangram = { raw = true, known = D.set("side;shape;gap;numbers;colors;at"), run = function(f, _, O)
  local text = E.labeller(O)
  local a, g = num(O.side, 4), num(O.gap, 0)
  if a <= 0 or g < 0 then fail("side muss positiv sein, gap nicht negativ") end
  local s = shapes[given(O.shape) or "square"] or fail("shape: square, triangle oder parallelogram, nicht " .. tostring(O.shape))
  f:lua("z.O = " .. E.origin(O)) f:new("O")
  local o = E.point("O")
  for i, p in ipairs(pieces) do
    local t, cx, cy = {}, 0, 0
    for j, v in ipairs(p) do
      local x, y = v[1], v[2]
      if i <= 2 then x, y = s[1](x, y) end
      t[j] = { x, y } cx, cy = cx + x / #p, cy + y / #p
    end
    local dx, dy = g * (cx - s[2]), g * (cy - s[3])
    for j, v in ipairs(t) do t[j] = ("(%s,%s)"):format(short(o.re + a * (v[1] + dx) / 4, 4), short(o.im + a * (v[2] + dy) / 4, 4)) end
    f:lua(("z.T_%d = z.O + point:new(%s, %s)"):format(i, number(a * (cx + dx) / 4), number(a * (cy + dy) / 4))) f:new("T_" .. i)
    if i > 1 then f:next() end
    f:tex("\\draw" .. opt("euclid tangram piece", on(O.colors) and "euclid tangram " .. i or nil, O.rest) .. " " .. table.concat(t, " -- ") .. " -- cycle;")
    local n = text(tostring(i), yes(O.numbers) and "$" .. i .. "$" or nil)
    if n then f:tex("\\node at (T_" .. i .. ") {" .. n .. "};") end
  end
end }

--------------------------------------------------------------------------------
-- Inversion am Kreis
--------------------------------------------------------------------------------
local function put(f, n, from, x, y) f:lua(("%s = %s + point:new(%s, %s)"):format(z(n), from, number(x), number(y))) f:new(n) end
local function node(f, n, text, where) if text then f:tex("\\tkzLabelPoint[euclid label, " .. where .. "](" .. n .. "){" .. text .. "}") end end
local function dot(f, n, text, where, style) f:points(style, n) f:pointname(n, text, where) end
local function positive(O, k, default)
  local x = num(O[k], default)
  if x <= 0 then fail(k .. " muss positiv sein") end
  return x
end
-- Punkte auf dem Urbild und ihre Bilder auf demselben Strahl
local function pairs_(f, O, C0, make, r)
  local n = num(O.samples, 2)
  if n < 0 or n > 30 or n % 1 ~= 0 then fail("samples: ganze Zahl von 0 bis 30 erwartet") end
  local text = f.text
  if n == 0 then return end
  f:next()
  for i = 1, n do
    local P = n == 1 and "P" or "P_" .. i
    local Q = P .. "'"
    make(P, i, n)
    f:lua(("%s = %s:inversion(%s)"):format(z(Q), C0, z(P))) f:new(Q)
    f:segment("euclid helper", "O", dist("O", P) > dist("O", Q) and P or Q)
    f:points("euclid point", P, Q)
    local w = dir("O", P)
    local s = E.side(w + (cross("O", "F", P) >= 0 and pi / 2 or -pi / 2))
    if n <= 3 then f:pointname(P, text, s) f:pointname(Q, text, s) end
  end
end
local inversions = {}
function inversions.point(f, O, r, w)
  local d = positive(O, "distance", 1.8 * r)
  if abs(d - r) < 0.02 * r then fail("distance: Der Punkt liegt auf dem Kreis und wird auf sich selbst abgebildet") end
  local text, q = f.text, f.q
  polar(f, "P", "O", d, w)
  f:lua("z.Pp = C.k:inversion(z.P)") f:new("P'")
  local outer, inner = "P", "P'"
  if d < r then outer, inner = inner, outer end
  local up = E.side(rad(w) + pi / 2)
  dot(f, "P", text, d > r and E.side(rad(w)) or E.side(rad(w) - pi / 2))
  f:next()
  if d > r then f:segment("euclid helper", "O", "P") else f:segment("euclid helper", "O", "P'") end
  -- Beruehrpunkt der Tangente ueber dem inneren Punkt
  f:lua(("z.T = %s + %s * point:new(0, 1) * (%s - z.O)"):format(z(inner), number(sqrt(r * r - dist("O", inner) ^ 2) / dist("O", inner)), z(inner))) f:new("T")
  if d > r then
    f:segment("euclid cevian", "P", "T") f:segment("euclid cevian", "O", "T") E.square(f, "O", "T", "P", 0.28)
    f:next() f:segment("euclid cevian", "T", "P'") E.square(f, "T", "P'", "P", 0.28)
  else
    f:segment("euclid cevian", "P", "T") f:segment("euclid cevian", "O", "T") E.square(f, "T", "P", "P'", 0.28)
    f:next() f:segment("euclid cevian", "T", "P'") E.square(f, "O", "T", "P'", 0.28)
  end
  f:segmentlabel("O", "T", quantity(f, text, f.find, "r", "r", E.length(q, r)), inner)
  f.step = 2 dot(f, "T", text, away("T", "O")) f.step = f.steps
  dot(f, "P'", text, d < r and E.side(rad(w)) or E.side(rad(w) - pi / 2))
  local a, b = dist("O", "P"), dist("O", "P'")
  return "$" .. over("O", "P") .. "\\cdot" .. over("O", "P'") .. "=r^2" .. (q.values and eq(q, a * b) .. (q.unit ~= "" and "\\,\\mathrm{" .. q.unit .. "}^2" or "") or "") .. "$", { "P", "P'" }
end
function inversions.line(f, O, r, w)
  local d = positive(O, "distance", 0.65 * r)
  local l = positive(O, "length", 2.4 * r)
  polar(f, "F", "O", d, w)
  f:lua(("z.U = z.F + %s * point:new(0, 1) * (z.F - z.O)"):format(number(l / 2 / d))) f:lua(("z.V = z.F - %s * point:new(0, 1) * (z.F - z.O)"):format(number(l / 2 / d))) f:new("U", "V")
  f:segment("euclid first part", "U", "V") node(f, "U", f.text("g", "$g$"), E.side(rad(w)))
  dot(f, "F", f.text, E.side(rad(w) - 3 * pi / 4), "euclid helper point")
  pairs_(f, O, "C.k", function(P, i, n)
    local t = n == 1 and 0.6 or n == 2 and ({ 0.92, -0.45 })[i] or 0.9 - 1.8 * (i - 1) / (n - 1)
    f:lua(("%s = z.F + %s * (z.U - z.F)"):format(z(P), number(t))) f:new(P)
  end)
  f:next()
  f:lua("z.Fp = C.k:inversion(z.F)") f:lua("z.M = (z.O + z.Fp) / 2") f:new("F'", "M")
  circle(f, "M", "O", "euclid second part", O.rest)
  dot(f, "F'", f.text, E.side(rad(w)), "euclid helper point")
  local R = dist("M", "O")
  f:lua(("z.W = z.M + point:polar_deg(%s, %s)"):format(number(R), number(w - 60))) f:new("W")
  node(f, "W", f.text("g'", "$g'$"), E.side(rad(w - 60)))
  return de(f) and "Das Bild der Geraden $g$ ist ein Kreis durch $O$." or "The image of the line $g$ is a circle through $O$.", { "U", "V" }, "M", R
end
function inversions.through(f, O, r, w)
  local R = positive(O, "circle", 0.45 * r)
  local l = positive(O, "length", 2.4 * r)
  polar(f, "M", "O", R, w)
  circle(f, "M", "O", "euclid first part")
  f:lua(("z.W = z.M + point:polar_deg(%s, %s)"):format(number(R), number(w + 135))) f:new("W")
  node(f, "W", f.text("k", "$k$"), E.side(rad(w + 135)))
  polar(f, "F", "O", 2 * R, w) dot(f, "F", f.text, E.side(rad(w) + pi / 4), "euclid helper point")
  f:lua("z.Fp = C.k:inversion(z.F)") f:new("F'")
  pairs_(f, O, "C.k", function(P, i, n)
    local top = min(75, deg(math.atan(0.8 * l / 2, dist("O", "F'"))))
    local t = n == 1 and 0.8 or n == 2 and ({ 0.9, -0.75 })[i] or 0.9 - 1.8 * (i - 1) / (n - 1)
    f:lua(("%s = z.M + point:polar_deg(%s, %s)"):format(z(P), number(R), number(w + 2 * t * top))) f:new(P)
  end)
  f:next()
  local d = dist("O", "F'")
  f:lua(("z.U = z.Fp + %s * point:new(0, 1) * (z.Fp - z.O)"):format(number(l / 2 / d))) f:lua(("z.V = z.Fp - %s * point:new(0, 1) * (z.Fp - z.O)"):format(number(l / 2 / d))) f:new("U", "V")
  f:segment("euclid second part", "U", "V", O.rest) node(f, "U", f.text("k'", "$k'$"), E.side(rad(w)))
  dot(f, "F'", f.text, E.side(rad(w) - pi / 4), "euclid helper point")
  return de(f) and "Das Bild des Kreises $k$ durch $O$ ist eine Gerade." or "The image of the circle $k$ through $O$ is a line.", { "U", "V" }, "M", R
end
function inversions.circle(f, O, r, w)
  local R, d = positive(O, "circle", 0.42 * r), positive(O, "distance", 1.55 * r)
  if abs(d - R) < 0.02 * r then fail("Der Kreis geht durch O, dafuer ist \\euclidInversion{through} da") end
  polar(f, "M", "O", d, w) polar(f, "F", "O", d + R, w)
  circle(f, "M", "F", "euclid first part") dot(f, "M", f.text, "below right", "euclid helper point")
  f:lua(("z.W = z.M + point:polar_deg(%s, %s)"):format(number(R), number(w - 45))) f:new("W")
  node(f, "W", f.text("k", "$k$"), E.side(rad(w - 45)))
  pairs_(f, O, "C.k", function(P, i, n)
    local a = n == 1 and 110 or n == 2 and ({ 110, -110 })[i] or 360 * (i - 0.5) / n
    f:lua(("%s = z.M + point:polar_deg(%s, %s)"):format(z(P), number(R), number(w + a))) f:new(P)
  end)
  f:next()
  polar(f, "G", "O", d - R, w)
  f:lua("z.Fp = C.k:inversion(z.F)") f:lua("z.Gp = C.k:inversion(z.G)") f:lua("z.N = (z.Fp + z.Gp) / 2") f:new("F'", "G'", "N")
  circle(f, "N", "F'", "euclid second part", O.rest)
  local S = dist("N", "F'")
  f:lua(("z.X = z.N + point:polar_deg(%s, %s)"):format(number(S), number(w))) f:new("X")
  node(f, "X", f.text("k'", "$k'$"), E.side(rad(w)))
  return de(f) and "Das Bild des Kreises $k$ ist ein Kreis, aber $M$ wird nicht auf seinen Mittelpunkt abgebildet." or "The image of the circle $k$ is a circle, but $M$ is not mapped to its centre.", { "F", "N" }, "M", R
end
C.inversion = { raw = true, known = D.set("radius;distance;circle;length;direction;samples;at;statement"), run = function(f, arg, O)
  local kind = K.trim(arg)
  local make = inversions[kind] or fail("Inversion " .. kind .. " unbekannt (point, line, circle, through)")
  f.text, f.find = E.labeller(O), set(O.find)
  local r, w = positive(O, "radius", 1.8), num(O.direction, 0)
  f:lua("z.O = " .. E.origin(O)) f:new("O") polar(f, "R", "O", r, w + 125)
  f:object("C", "k", "circle:new(z.O, z.R)")
  circle(f, "O", "R", "euclid circle")
  dot(f, "O", f.text, E.side(rad(w) + pi + 0.01))
  local text, all, M, R = make(f, O, r, w)
  -- Text unter alles, auch unter den Kreis der Inversion
  put(f, "B", "z.O", 0, -r)
  all[#all + 1] = "B" all[#all + 1] = "O"
  low(f, all, M, R)(O, { text }, 0.45)
end }

--------------------------------------------------------------------------------
-- Problem des Apollonios
--------------------------------------------------------------------------------
-- Gegeben drei Objekte: Kreis { x, y, r }, Punkt { x, y } (Kreis mit Radius 0), Gerade { x1, y1, x2, y2 }.
-- Gesucht (x, y, r) mit |M_i M| = r + s_i r_i, bei Geraden n_i * M - c_i = s_i r. Zwei Kreise voneinander
-- abgezogen ergeben eine lineare Gleichung, es bleiben zwei Ebenen und hoechstens eine Kugelgleichung.
local contact = {
  ccc = { { 0, 0, 0.9 }, { 3.6, 0.3, 0.65 }, { 1.5, 2.9, 0.75 } },
  ccp = { { 0, 0, 0.9 }, { 3.4, 0.2, 0.6 }, { 1.6, 2.4 } },
  ccl = { { 0.6, 1.3, 0.7 }, { 3.2, 1.6, 0.5 }, { -1.2, 0, 5.2, 0 } },
  cpp = { { 0, 0, 0.9 }, { 2.6, 0.2 }, { 1.4, 2.1 } },
  cpl = { { 0.8, 1.6, 0.6 }, { 2.9, 1.3 }, { -1, 0, 5, 0 } },
  cll = { { 2.6, 1.15, 0.45 }, { 0, 0, 5, 0 }, { 0, 0, 4, 2.9 } },
  ppp = { { 0, 0 }, { 3, 0.2 }, { 1.2, 2 } },
  ppl = { { 1.2, 0.6 }, { 2, 2.2 }, { -1.6, 0, 5, 0 } },
  pll = { { 2.6, 1 }, { 0, 0, 5, 0 }, { 0, 0, 4, 2.9 } },
  lll = { { -0.8, 0, 4.4, 0 }, { -0.3, -0.5, 1.6, 2.6 }, { 3.9, -0.5, 0.6, 2.4 } },
}
local function touching(obj)
  local rounds, out = {}, {}
  for i, o in ipairs(obj) do if #o < 4 then rounds[#rounds + 1] = i end end
  for m = 0, 7 do
    local s, skip = {}, false
    for i = 1, 3 do s[i] = (m >> (i - 1)) & 1 == 1 and -1 or 1 if #obj[i] == 2 and s[i] < 0 then skip = true end end
    if not skip then
      local eqs, base = {}, obj[rounds[1]]
      local b = rounds[1]
      for i, o in ipairs(obj) do
        if #o == 4 then
          local l = sqrt((o[3] - o[1]) ^ 2 + (o[4] - o[2]) ^ 2)
          local nx, ny = -(o[4] - o[2]) / l, (o[3] - o[1]) / l
          eqs[#eqs + 1] = { nx, ny, -s[i], nx * o[1] + ny * o[2] }
        elseif i ~= b then
          local p, q = s[i] * (o[3] or 0), s[b] * (base[3] or 0)
          eqs[#eqs + 1] = { 2 * (o[1] - base[1]), 2 * (o[2] - base[2]), 2 * (p - q), o[1] ^ 2 + o[2] ^ 2 - p * p - base[1] ^ 2 - base[2] ^ 2 + q * q }
        end
      end
      local function keep(x, y, r)
        if not (r == r) or r < 1e-6 or r > 1e4 then return end
        for i, o in ipairs(obj) do -- beruehrt er wirklich?
          local e
          if #o == 4 then e = abs(((o[3] - o[1]) * (y - o[2]) - (o[4] - o[2]) * (x - o[1])) / sqrt((o[3] - o[1]) ^ 2 + (o[4] - o[2]) ^ 2)) - r
          else local d, t = sqrt((x - o[1]) ^ 2 + (y - o[2]) ^ 2), o[3] or 0 e = min(abs(d - r - t), abs(d - abs(r - t))) end
          if abs(e) > 1e-6 * (1 + r) then return end
        end
        for _, c in ipairs(out) do if abs(c[1] - x) + abs(c[2] - y) + abs(c[3] - r) < 1e-5 then return end end
        out[#out + 1] = { x, y, r }
      end
      local u, v = eqs[1], eqs[2]
      local nx, ny, nr = u[2] * v[3] - u[3] * v[2], u[3] * v[1] - u[1] * v[3], u[1] * v[2] - u[2] * v[1]
      local n2 = nx * nx + ny * ny + nr * nr
      if n2 > 1e-14 then
        -- Punkt der Schnittgeraden beider Ebenen, der dem Ursprung am naechsten liegt
        local px = (u[4] * (v[2] * nr - v[3] * ny) + v[4] * (ny * u[3] - nr * u[2])) / n2
        local py = (u[4] * (v[3] * nx - v[1] * nr) + v[4] * (nr * u[1] - nx * u[3])) / n2
        local pr = (u[4] * (v[1] * ny - v[2] * nx) + v[4] * (nx * u[2] - ny * u[1])) / n2
        if base then
          local dx, dy, dr = px - base[1], py - base[2], pr + s[b] * (base[3] or 0)
          local a, h, c = nx * nx + ny * ny - nr * nr, dx * nx + dy * ny - dr * nr, dx * dx + dy * dy - dr * dr
          local function at(t) keep(px + t * nx, py + t * ny, pr + t * nr) end
          if abs(a) < 1e-9 * n2 then if abs(h) > 1e-12 then at(-c / (2 * h)) end
          else
            local disc = h * h - a * c
            if disc >= -1e-10 * h * h then disc = sqrt(max(0, disc)) at((-h + disc) / a) at((-h - disc) / a) end
          end
        else
          local e = eqs[3]
          local k = e[1] * nx + e[2] * ny + e[3] * nr
          if abs(k) > 1e-12 then
            local t = (e[4] - e[1] * px - e[2] * py - e[3] * pr) / k
            keep(px + t * nx, py + t * ny, pr + t * nr)
          end
        end
      end
    end
  end
  return out
end
C.apolloniusproblem = { raw = true, known = D.set("objects;only;limit;centers;contacts;numbers;at"), run = function(f, arg, O)
  local text = E.labeller(O)
  local kind = K.trim(arg):lower()
  local obj
  if given(O.objects) then
    obj = {}
    for _, s in ipairs(K.splittop(K.stripbraces(tostring(O.objects)))) do
      local t = list(K.trim(s):match("^%((.*)%)$") or fail("objects: Kreis (x,y,r), Punkt (x,y) oder Gerade (x1,y1,x2,y2) erwartet, nicht " .. s), "objects")
      if #t < 2 or #t > 4 then fail("objects: zwei bis vier Zahlen je Klammer erwartet") end
      if #t == 3 and t[3] <= 0 then fail("objects: Der Radius muss positiv sein") end
      if #t == 4 and t[1] == t[3] and t[2] == t[4] then fail("objects: Eine Gerade braucht zwei verschiedene Punkte") end
      obj[#obj + 1] = t
    end
    if #obj ~= 3 then fail("objects: genau drei Objekte erwartet") end
  else
    local t = {} for ch in kind:gmatch("%a") do t[#t + 1] = ch end table.sort(t) kind = table.concat(t)
    kind = ({ ccp = "ccp", clp = "cpl", llp = "pll", lpp = "ppl" })[kind] or kind
    obj = contact[kind] or fail("Fall " .. arg .. " unbekannt; drei Buchstaben aus C (Kreis), P (Punkt), L (Gerade), zum Beispiel CCC oder CPL")
  end
  local all = touching(obj)
  if #all == 0 then fail("Es gibt keinen Kreis, der alle drei beruehrt") end
  -- kleine Kreise zuerst, damit die Nummern von der Zeichnung ablesbar sind
  table.sort(all, function(a, b) return a[3] < b[3] - 1e-9 end)
  local limit = positive(O, "limit", 6)
  local pick
  if given(O.only) then pick = {} for _, i in ipairs(list(O.only, "only")) do if not all[i] then fail("only: Es gibt nur " .. #all .. " Loesungen") end pick[i] = true end end
  f:lua("z.O = " .. E.origin(O)) f:new("O")
  local names = {}
  for i, o in ipairs(obj) do
    if #o == 4 then
      local U, V = "U_" .. i, "V_" .. i
      put(f, U, "z.O", o[1], o[2]) put(f, V, "z.O", o[3], o[4]) names[i] = U
      f:segment("euclid contact given", U, V) node(f, V, text("g_" .. i, "$g_" .. i .. "$"), E.side(dir(U, V)))
    else
      local M = (o[3] and "M_" or "P_") .. i
      put(f, M, "z.O", o[1], o[2]) names[i] = M
      if o[3] then put(f, "R_" .. i, z(M), o[3], 0) f:tex("\\tkzFillCircle[euclid contact area](" .. M .. ",R_" .. i .. ")") circle(f, M, "R_" .. i, "euclid contact given") end
      f:points(nil, M) f:pointname(M, text, o[3] and "below" or "above right")
    end
  end
  local far = {}
  for i, c in ipairs(all) do
    if pick and pick[i] or not pick and c[3] <= limit then
      f:next()
      local N, S = "N_" .. i, "S_" .. i
      put(f, N, "z.O", c[1], c[2]) polar(f, S, N, c[3], 90 - 40 * (i - 1))
      local style = "euclid contact " .. (i - 1) % 4 + 1
      circle(f, N, S, style, O.rest)
      if yes(O.contacts) then
        local t = {}
        for j, o in ipairs(obj) do
          local T = "T_" .. i .. j
          if #o == 4 then f:lua(("%s = line:new(%s, %s):projection(%s)"):format(z(T), z("U_" .. j), z("V_" .. j), z(N)))
          else
            local M = names[j]
            local d = dist(N, M)
            local inside = o[3] and abs(d - abs(c[3] - o[3])) < 1e-5 * (1 + c[3]) and c[3] < o[3]
            if d < 1e-6 then fail("contacts: Kreise mit demselben Mittelpunkt") end
            f:lua(("%s = %s + %s * (%s - %s)"):format(z(T), z(N), number((inside and -1 or 1) * c[3] / d), z(M), z(N)))
          end
          f:new(T) t[j] = T
        end
        f:points("euclid helper point", table.unpack(t))
      end
      if yes(O.centers) then f:points(nil, N) f:pointname(N, text, "above right") end
      local n = text(tostring(i), yes(O.numbers) and "$" .. i .. "$" or nil)
      if n then f:tex("\\node[" .. style .. " label, euclid contact label] at (" .. S .. ") {" .. n .. "};") end
    elseif not pick then far[#far + 1] = i end
  end
  if #far > 0 then E.warn("\\euclidApolloniusProblem: Loesung " .. table.concat(far, ", ") .. " ist groesser als limit=" .. short(limit) .. " und fehlt im Bild") end
end }

--------------------------------------------------------------------------------
-- Satz von Pappos
--------------------------------------------------------------------------------
C.pappus = { args = 6, free = true, known = D.set("at;statement"), run = function(f, P, O)
  local text = E.labeller(O)
  if not present(P) then
    f:lua(z(P[1]) .. " = " .. E.origin(O)) f:new(P[1])
    for i, p in ipairs({ { 2, 0.3 }, { 4.8, 0.72 }, { 0.2, 3 }, { 2.6, 2.7 }, { 4.6, 2.45 } }) do put(f, P[i + 1], z(P[1]), p[1], p[2]) end
  end
  for i = 1, 4, 3 do
    local d = max(dist(P[i], P[i + 1]), dist(P[i], P[i + 2]), dist(P[i + 1], P[i + 2]))
    if abs(cross(P[i], P[i + 1], P[i + 2])) > 1e-3 * d * d then fail("Die Punkte " .. P[i] .. ", " .. P[i + 1] .. ", " .. P[i + 2] .. " liegen nicht auf einer Geraden") end
    local a, b = on3(P, { P[i], P[i + 1], P[i + 2] })
    longline(f, "euclid side", a, b, 0.5)
  end
  local X = { "X", "Y", "Z" }
  local ends = {}
  for i, s in ipairs({ { 1, 2 }, { 1, 3 }, { 2, 3 } }) do
    f:next()
    local a, b, c, d = P[s[1]], P[s[2] + 3], P[s[2]], P[s[1] + 3]
    local l, m_ = f:line(a, b), f:line(c, d)
    if abs(math.sin(dir(a, b) - dir(c, d))) < 1e-4 then fail("Die Geraden " .. a .. b .. " und " .. c .. d .. " sind parallel, " .. X[i] .. " liegt im Unendlichen") end
    f:lua(("%s = intersection(%s, %s)"):format(z(X[i]), l, m_)) f:new(X[i])
    for _, g in ipairs({ { a, b }, { c, d } }) do
      local u, v = on3(P, { g[1], g[2], X[i] })
      f:segment("euclid pappus " .. i, u, v)
    end
  end
  f:next()
  local a, b = on3(P, X)
  longline(f, opt("euclid result", O.rest):sub(2, -2), a, b, 0.8)
  for i = 1, 3 do f.step = i + 1 dot(f, X[i], text, "above") end
  f.step = 1
  f:points(nil, table.unpack(P))
  for i = 1, 6 do
    local j = i <= 3 and 1 or 4
    local u, v = on3(P, { P[j], P[j + 1], P[j + 2] })
    local w = dir(u, v) + pi / 2
    if cross(u, v, P[i <= 3 and 5 or 2]) > 0 then w = w + pi end
    f:pointname(P[i], text, E.side(w))
  end
  f.step = f.steps
  local all = { "X", "Y", "Z" }
  for _, p in ipairs(P) do all[#all + 1] = p end
  low(f, all)(O, { de(f) and "$X$, $Y$, $Z$ liegen auf einer Geraden" or "$X$, $Y$, $Z$ lie on one line" }, 0.7)
end }

--------------------------------------------------------------------------------
-- Heronformel
--------------------------------------------------------------------------------
C.heron = { args = 3, free = true, known = known("proof"), run = function(f, P, O)
  local proof = given(O.proof) or "altitude"
  if proof ~= "altitude" and proof ~= "circles" then fail("proof: altitude oder circles, nicht " .. proof) end
  local q = f.q
  E.build(f, P, O, proof == "circles" and { a = "3.1", b = "3.9", c = "4" } or { a = "3.4", b = "2.9", c = "4.5" })
  local T = f:triangle(P[1], P[2], P[3])
  local text, find = E.labeller(O), set(O.find)
  local A, B, X = P[1], P[2], P[3]
  local l = { dist(B, X), dist(X, A), dist(A, B) }
  local s = (l[1] + l[2] + l[3]) / 2
  local abc = { "a", "b", "c" }
  local function sidenames()
    for i = 1, 3 do
      f:segmentlabel(P[i % 3 + 1], P[(i + 1) % 3 + 1], quantity(f, text, find, abc[i], abc[i], E.length(q, l[i])), P[i])
    end
  end
  outline(f, "euclid side", A, B, X)
  if proof == "altitude" then
    if angle(X, A, B) >= 90 - 1e-6 or angle(A, B, X) >= 90 - 1e-6 then fail("Der Fusspunkt der Hoehe muss zwischen " .. A .. " und " .. B .. " liegen; c als laengste Seite waehlen oder proof=circles") end
    sidenames()
    f:next()
    f:lua(("z.H = %s:projection(%s)"):format(f:line(A, B), z(X))) f:new("H")
    f:segment("euclid second part", X, "H", O.rest) E.square(f, B, "H", X, 0.3)
    f:segmentlabel("H", X, quantity(f, text, find, "h", "h", E.length(q, dist("H", X))), A)
    f:points(nil, "H") f:pointname("H", text, dist(A, "H") > 0 and (cross(A, B, X) > 0 and "above left" or "below left"))
    f:next()
    local w = cross(A, B, X) > 0 and 1 or -1
    f:measure(A, "H", w * 0.75, quantity(f, text, find, "x", "x", E.length(q, dist(A, "H")))) f:measure("H", B, w * 0.75, quantity(f, text, find, "y", "c-x", E.length(q, dist("H", B))))
  else
    f:next()
    f:lua("z.I = " .. T .. ".incenter") f:lua(("z.D = %s:projection(z.I)"):format(f:line(A, B))) f:new("I", "D")
    -- Ankreis an der Seite BC: Streckung des Inkreises von A aus mit dem Faktor s/(s-a)
    f:lua(("z.J = %s + %s * (z.I - %s)"):format(z(A), number(s / (s - l[1])), z(A))) f:lua(("z.E = %s + %s * (z.D - %s)"):format(z(A), number(s / (s - l[1])), z(A))) f:new("J", "E")
    f:segment("euclid helper", B, "E")
    f:lua(("z.G = %s + %s * (%s - %s)"):format(z(A), number(1.06 * s / l[2]), z(X), z(A))) f:new("G") f:segment("euclid helper", X, "G")
    circle(f, "I", "D", "euclid circle") circle(f, "J", "E", "euclid circle")
    f:segment("euclid helper", A, "J")
    f:next()
    fill(f, "euclid result area", "D", B, "I") fill(f, "euclid butterfly area", "E", "J", B)
    f:segment("euclid second part", "I", "D", O.rest) f:segment("euclid first part", "J", "E", O.rest)
    f:segment("euclid cevian", B, "I") f:segment("euclid cevian", B, "J")
    E.square(f, "I", "D", B, 0.25) E.square(f, "J", "E", B, 0.25)
    f:segmentlabel("I", "D", quantity(f, text, find, "r", "r", E.length(q, dist("I", "D"))), B)
    f:segmentlabel("J", "E", quantity(f, text, find, "R", "r_a", E.length(q, dist("J", "E"))), B)
    outline(f, "euclid side", A, B, X)
    f:points(nil, "I", "J", "D", "E") f:pointname("I", text, "above") f:pointname("J", text, "right")
    f:next()
    local w = cross(A, B, X) > 0 and 1 or -1
    f:measure(A, "D", w * 0.7, quantity(f, text, find, "s-a", "s-a", E.length(q, s - l[1])))
    f:measure("D", B, w * 0.7, quantity(f, text, find, "s-b", "s-b", E.length(q, s - l[2])))
    f:measure(B, "E", w * 0.7, quantity(f, text, find, "s-c", "s-c", E.length(q, s - l[3])))
    f:measure(A, "E", w * 1.4, quantity(f, text, find, "s", "s", E.length(q, s)))
    f:pointname("D", text, E.side(dir("I", "D"))) f:pointname("E", text, E.side(dir("J", "E")))
  end
  f.step = 1 f:points(nil, A, B, X) f:vertices(P, text)
  f.step = f.steps
  local rows
  if proof == "altitude" then
    rows = { "$h^2=b^2-x^2=a^2-(c-x)^2\\;\\Rightarrow\\;x=\\dfrac{b^2+c^2-a^2}{2c}$", "[4pt]$h^2=(b+x)(b-x)=\\dfrac{4s(s-a)(s-b)(s-c)}{c^2}$", "[4pt]$A=\\tfrac12\\,c\\,h=\\sqrt{s(s-a)(s-b)(s-c)}$" }
  else
    rows = { "$A=r\\,s$ " .. (de(f) and "und" or "and") .. " $A=r_a\\,(s-a)$", "[4pt]$\\dfrac{r}{s-b}=\\dfrac{s-c}{r_a}\\;\\Rightarrow\\;r\\,r_a=(s-b)(s-c)$", "[4pt]$A^2=r\\,s\\cdot r_a\\,(s-a)=s(s-a)(s-b)(s-c)$" }
  end
  rows[#rows + 1] = "$s=\\tfrac12(a+b+c)$"
  local below = { A, B, X }
  if proof == "circles" then below[4] = "E" below[5] = "D" end
  low(f, below)(O, { rows[4] .. ",\\quad " .. rows[1], rows[2], rows[3] }, proof == "circles" and 1.9 or 1.3)
end }
E.texts.solveheron = { known = D.set("a;b;c;altitudes"), run = function(q, O)
  local v = {}
  for i, k in ipairs({ "a", "b", "c" }) do v[i] = num(O[k]) or fail("Drei Seiten erwartet, zum Beispiel a=5, b=6, c=7") if v[i] <= 0 then fail("Die Seite " .. k .. " muss positiv sein") end end
  local s = (v[1] + v[2] + v[3]) / 2
  local x = { s - v[1], s - v[2], s - v[3] }
  if min(x[1], x[2], x[3]) <= 1e-9 then fail("Keine Loesung: zwei Seiten sind zusammen nicht laenger als die dritte") end
  local function u(n) return q.unit ~= "" and "\\,\\mathrm{" .. q.unit .. "}" .. (n or "") or "" end
  local A = sqrt(s * x[1] * x[2] * x[3])
  local d = E.show
  local rows = {
    "s &= \\tfrac12(a+b+c) " .. eq(q, s) .. u(),
    "s-a &" .. eq(q, x[1]) .. u() .. ",\\quad s-b " .. eq(q, x[2]) .. u() .. ",\\quad s-c " .. eq(q, x[3]) .. u(),
    "A &= \\sqrt{s(s-a)(s-b)(s-c)} = \\sqrt{" .. d(q, s) .. "\\cdot" .. d(q, x[1]) .. "\\cdot" .. d(q, x[2]) .. "\\cdot" .. d(q, x[3]) .. "}\\," .. u() .. (u() ~= "" and "^2" or "") .. " " .. eq(q, A) .. u("^2"),
  }
  if yes(O.altitudes) then for i, k in ipairs({ "a", "b", "c" }) do rows[#rows + 1] = "h_" .. k .. " &= \\dfrac{2A}{" .. k .. "} " .. eq(q, 2 * A / v[i]) .. u() end end
  return "\\ensuremath{\\displaystyle \\begin{aligned}[t]" .. table.concat(rows, "\\\\[2pt]") .. "\\end{aligned}}"
end }

--------------------------------------------------------------------------------
-- Kuerzester Weg
--------------------------------------------------------------------------------
local ways = {}
local function total(f, A, B, name)
  return f.q.values and eq(f.q, dist(A, B)) .. (f.q.unit ~= "" and "\\,\\mathrm{" .. f.q.unit .. "}" or "") or ""
end
local function mirror(f, P, L, n, foot) -- Bildpunkt mit Lot und gleichen Strecken
  f:lua(("%s = %s:reflection(%s)"):format(z(n), L, z(P))) f:lua(("%s = %s:projection(%s)"):format(z(foot), L, z(P))) f:new(n, foot)
  f:segment("euclid helper", P, n) ticks(f, "||", { P, foot }, { foot, n })
end
function ways.line(f, P, O)
  local A, B, text = P[1], P[2], f.text
  local G = given(O.line) and E.names(tostring(O.line)) or { "U", "V" }
  local own = E.point(G[1]) ~= nil
  if #G ~= 2 then fail("line: zwei Punkte erwartet, zum Beispiel {U,V}") end
  if not present(P) then
    if present(G) then fail("Zur Geraden " .. G[1] .. G[2] .. " fehlen die Punkte " .. A .. " und " .. B) end
    f:lua(z(G[1]) .. " = " .. E.origin(O)) f:new(G[1]) put(f, G[2], z(G[1]), 5.6, 0)
    put(f, A, z(G[1]), 0.8, 1.5) put(f, B, z(G[1]), 4.7, 2.3)
  elseif not present(G) then
    local a, b = E.point(A), E.point(B)
    local y = min(a.im, b.im) - 1.2
    f:lua(("%s = point:new(%s, %s)"):format(z(G[1]), number(min(a.re, b.re) - 0.8), number(y))) f:lua(("%s = point:new(%s, %s)"):format(z(G[2]), number(max(a.re, b.re) + 0.8), number(y))) f:new(G[1], G[2])
  end
  if cross(G[1], G[2], A) * cross(G[1], G[2], B) <= 0 then fail(A .. " und " .. B .. " muessen auf derselben Seite der Geraden liegen") end
  local U, V = G[1], G[2]
  if math.cos(dir(U, V) - dir(A, B)) < 0 then U, V = V, U end
  local L = f:line(U, V)
  f:segment("euclid way line", U, V) node(f, V, text("g", not own and "$g$" or nil), E.side(dir(U, V)))
  local out = E.side(dir(U, V) + (cross(U, V, A) > 0 and pi / 2 or -pi / 2))
  local under = E.side(dir(U, V) + (cross(U, V, A) > 0 and -pi / 2 or pi / 2))
  dot(f, A, text, out) dot(f, B, text, out)
  f:next()
  local A1 = A .. "'"
  mirror(f, A, L, A1, "F") E.square(f, A, "F", V, 0.25) dot(f, A1, text, under)
  f:next()
  f:lua(("z.P = intersection(%s, line:new(%s, %s))"):format(L, z(A1), z(B))) f:new("P")
  f:segment("euclid helper", A1, "P") f:segment("euclid way", A, "P", O.rest) f:segment("euclid way", "P", B, O.rest)
  if on(O.marks) then
    f:angle(A, "P", U, { fill = fills[1], right = false, size = 0.55 }) f:angle(B, "P", V, { fill = fills[1], right = false, size = 0.55 }) f:angle(A1, "P", U, { fill = fills[1], right = false, size = 0.55 })
  end
  dot(f, "P", text, under)
  local t = { "$" .. over(A, "P") .. "+" .. over("P", B) .. "=" .. over(A1, B) .. total(f, A1, B) .. "$" }
  if O.compare ~= nil and O.compare ~= false and O.compare ~= "false" then
    f:next()
    local x = num(O.compare, 1.2)
    f:lua(("z.Q = z.P + %s * (%s - %s)"):format(number(x / dist(U, V)), z(V), z(U))) f:new("Q")
    for _, p in ipairs({ A, B, A1 }) do f:segment("euclid other way", p, "Q") end
    dot(f, "Q", text, under)
    t[#t + 1] = "$" .. over(A, "Q") .. "+" .. over("Q", B) .. "=" .. over(A1, "Q") .. "+" .. over("Q", B) .. (f.q.values and eq(f.q, dist(A1, "Q") + dist("Q", B)) .. (f.q.unit ~= "" and "\\,\\mathrm{" .. f.q.unit .. "}" or "") or "") .. ">" .. over(A1, B) .. "$"
  end
  return t, { A, B, A1, U, V }
end
function ways.angle(f, P, O)
  local A, B, text = P[1], P[2], f.text
  local w, r = num(O.angle, 55), 5
  if w <= 0 or w >= 90 then fail("angle muss zwischen 0 und 90 Grad liegen") end
  f:lua("z.S = " .. E.origin(O)) f:new("S")
  if not present(P) then polar(f, A, "S", 2.3, 0.62 * w) polar(f, B, "S", 3.7, 0.36 * w) end
  r = max(r, 1.25 * dist("S", A), 1.25 * dist("S", B))
  polar(f, "U", "S", r, 0) polar(f, "V", "S", r, w)
  for _, p in ipairs(P) do if cross("S", "U", p) <= 0 or cross("S", "V", p) >= 0 then fail("Der Punkt " .. p .. " muss im Winkelfeld liegen") end end
  local g, h = f:line("S", "U"), f:line("S", "V")
  f:segment("euclid way line", "S", "U") f:segment("euclid way line", "S", "V") node(f, "U", text("g", "$g$"), "right") node(f, "V", text("h", "$h$"), E.side(rad(w)))
  f:points(nil, A, B) dot(f, "S", text, "left")
  f:next()
  mirror(f, A, h, A .. "'", "F") mirror(f, B, g, B .. "'", "G") dot(f, A .. "'", text, "above") dot(f, B .. "'", text, "below")
  f:next()
  f:lua(("z.P = intersection(%s, line:new(%s, %s))"):format(h, z(A .. "'"), z(B .. "'"))) f:lua(("z.Q = intersection(%s, line:new(%s, %s))"):format(g, z(A .. "'"), z(B .. "'"))) f:new("P", "Q")
  local s = E.point("S")
  local function along(n, v) return (E.point(n).re - s.re) * math.cos(v) + (E.point(n).im - s.im) * math.sin(v) end
  if along("P", rad(w)) <= 0 or along("Q", 0) <= 0 then fail("Der Weg ueber beide Geraden trifft die Schenkel nicht; angle kleiner waehlen") end
  f:segment("euclid helper", A .. "'", "P") f:segment("euclid helper", "Q", B .. "'")
  for _, e in ipairs({ { A, "P" }, { "P", "Q" }, { "Q", B } }) do f:segment("euclid way", e[1], e[2], O.rest) end
  dot(f, "P", text, "above left") dot(f, "Q", text, "below")
  f.step = 1 f:pointname(A, text, gap(A, { "P", A .. "'" }, { "P" })) f:pointname(B, text, gap(B, { "Q", B .. "'" }, { "Q" })) f.step = f.steps
  return { "$" .. over(A, "P") .. "+" .. over("P", "Q") .. "+" .. over("Q", B) .. "=" .. over(A .. "'", B .. "'") .. total(f, A .. "'", B .. "'") .. "$" }, { "S", "U", "V", A .. "'", B .. "'" }
end
function ways.bridge(f, P, O)
  local A, B, text = P[1], P[2], f.text
  local b = positive(O, "width", 0.9)
  if not present(P) then f:lua(z(A) .. " = " .. E.origin(O)) f:new(A) put(f, B, z(A), 4.2, -(b + 2.4)) end
  local a, c = E.point(A), E.point(B)
  if a.im - c.im <= b + 0.2 then fail(A .. " muss ueber dem Fluss liegen und " .. B .. " darunter") end
  local y = num(O.bank, 0.45 * (a.im - c.im - b)) -- Abstand von A zum Ufer
  if y <= 0 or y >= a.im - c.im - b then fail("bank: Der Fluss muss zwischen " .. A .. " und " .. B .. " liegen") end
  local x1, x2 = min(a.re, c.re) - 0.8, max(a.re, c.re) + 0.8
  f:lua(("z.U = point:new(%s, %s)"):format(number(x1), number(a.im - y))) f:lua(("z.V = point:new(%s, %s)"):format(number(x2), number(a.im - y))) f:new("U", "V")
  put(f, "W", "z.U", 0, -b) put(f, "X", "z.V", 0, -b)
  fill(f, "euclid way river", "U", "V", "X", "W") f:segment("euclid way line", "U", "V") f:segment("euclid way line", "W", "X")
  dot(f, A, text, "above") dot(f, B, text, "below")
  f:next()
  put(f, A .. "'", z(A), 0, -b)
  f:tex("\\draw[euclid cevian, ->] (" .. A .. ") -- (" .. A .. "');") dot(f, A .. "'", text, "left")
  f:next()
  f:lua(("z.Q = intersection(%s, line:new(%s, %s))"):format(f:line("W", "X"), z(A .. "'"), z(B))) f:new("Q") put(f, "P", "z.Q", 0, b)
  f:segment("euclid helper", A .. "'", "Q")
  for _, e in ipairs({ { A, "P" }, { "Q", B } }) do f:segment("euclid way", e[1], e[2], O.rest) end f:segment("euclid way", "P", "Q", "line width=2.2pt")
  dot(f, "P", text, "above right") dot(f, "Q", text, "below left")
  return { "$" .. over(A, "P") .. "+" .. over("P", "Q") .. "+" .. over("Q", B) .. "=" .. over(A, A .. "'") .. "+" .. over(A .. "'", B) .. (f.q.values and eq(f.q, b + dist(A .. "'", B)) .. (f.q.unit ~= "" and "\\,\\mathrm{" .. f.q.unit .. "}" or "") or "") .. "$" }, { A, B, "W", "X" }
end
C.shortestpath = { args = 2, free = true, known = D.set("kind;line;angle;width;bank;compare;marks;at;statement"), run = function(f, P, O)
  local kind = given(O.kind) or "line"
  local make = ways[kind] or fail("kind: line, angle oder bridge, nicht " .. kind)
  f.text = E.labeller(O)
  local t, all = make(f, P, O)
  low(f, all)(O, t, 0.6)
end }

--------------------------------------------------------------------------------
-- Satz von Pick
--------------------------------------------------------------------------------
local lattice = { { 0, 0 }, { 4, 0 }, { 6, 2 }, { 5, 5 }, { 2, 4 }, { -1, 2 } }
local function gcd(a, b) while b ~= 0 do a, b = b, a % b end return a end
local function crossing(P) -- schneiden sich zwei Seiten, die keine Ecke teilen?
  local n = #P
  for i = 1, n do for j = i + 1, n do
    local a, b, c, d = P[i], P[i % n + 1], P[j], P[j % n + 1]
    if b ~= c and d ~= a and cross(a, b, c) * cross(a, b, d) <= 0 and cross(c, d, a) * cross(c, d, b) <= 0 then return a .. b, c .. d end
  end end
end
C.pick = { free = true, known = D.set("at;statement"), run = function(f, P, O)
  local n, q = #P, f.q
  if n < 3 then fail("Mindestens drei Ecken erwartet") end
  if not present(P) then
    if n > #lattice then fail("Das Beispiel kennt hoechstens " .. #lattice .. " Ecken, weitere mit \\euclidPoints anlegen") end
    f:lua(z(P[1]) .. " = " .. E.origin(O)) f:new(P[1])
    for i = 2, n do put(f, P[i], z(P[1]), lattice[i][1], lattice[i][2]) end
  end
  local xy = {}
  for i, p in ipairs(P) do
    local w = E.point(p)
    local x, y = math.floor(w.re + 0.5), math.floor(w.im + 0.5)
    if abs(w.re - x) + abs(w.im - y) > 1e-4 then fail("Die Ecke " .. p .. " liegt nicht auf einem Gitterpunkt (ganze Zahlen)") end
    xy[i] = { x, y }
  end
  local u, v = crossing(P)
  if u then fail("Die Seiten " .. u .. " und " .. v .. " schneiden sich") end
  local double, rim, x1, y1, x2, y2 = 0, 0, xy[1][1], xy[1][2], xy[1][1], xy[1][2]
  local border = {}
  for i, a in ipairs(xy) do
    local b = xy[i % n + 1]
    double = double + a[1] * b[2] - a[2] * b[1]
    x1, y1, x2, y2 = min(x1, a[1]), min(y1, a[2]), max(x2, a[1]), max(y2, a[2])
    local g = gcd(abs(b[1] - a[1]), abs(b[2] - a[2]))
    for k = 0, g - 1 do rim = rim + 1 border[#border + 1] = ("(%d,%d)"):format(a[1] + (b[1] - a[1]) // g * k, a[2] + (b[2] - a[2]) // g * k) end
  end
  if double == 0 then fail("Die Ecken liegen auf einer Geraden") end
  if (x2 - x1) * (y2 - y1) > 2500 then fail("Das Vieleck ist zu gross zum Zaehlen") end
  local onrim, inner = set(table.concat(border, ",")), {}
  for x = x1 + 1, x2 - 1 do for y = y1 + 1, y2 - 1 do
    if not onrim[("(%d,%d)"):format(x, y)] then
      local inside = false                         -- Strahl nach rechts
      for i, a in ipairs(xy) do
        local b = xy[i % n + 1]
        if (a[2] > y) ~= (b[2] > y) and x < a[1] + (y - a[2]) * (b[1] - a[1]) / (b[2] - a[2]) then inside = not inside end
      end
      if inside then inner[#inner + 1] = ("(%d,%d)"):format(x, y) end
    end
  end end
  local text, find = E.labeller(O), set(O.find)
  E.lattice()
  fill(f, "euclid result area", table.unpack(P)) outline(f, "euclid side", table.unpack(P))
  f:next()
  if #inner > 0 then f:tex("\\foreach \\p in {" .. table.concat(inner, ",") .. "} \\fill[euclid inner lattice] \\p circle[radius=2pt];") end
  f:next()
  f:tex("\\foreach \\p in {" .. table.concat(border, ",") .. "} \\fill[euclid border lattice] \\p circle[radius=2pt];")
  f.step = 1
  for i, p in ipairs(P) do f:pointname(p, text, gap(p, { P[(i - 2) % n + 1], P[i % n + 1] })) end
  f.step = f.steps
  local function amount(k, s, val)
    if find[k] then return s .. "=" .. (q.solutions and "\\textcolor{red!75!black}{" .. val .. "}" or "{?}") end
    return s .. (q.values and "=" .. val or "")
  end
  local area = E.show(q, abs(double) / 2, 1)
  local I, R = tostring(#inner), tostring(rim)
  local rows = { "$" .. amount("I", "I", I) .. "$ " .. (de(f) and "innere Punkte" or "inner points") .. ", $" .. amount("R", "R", R) .. "$ " .. (de(f) and "Randpunkte" or "border points") }
  local result = "F=I+\\tfrac12R-1"
  if find.F then result = result .. "=" .. (q.solutions and "\\textcolor{red!75!black}{" .. area .. "}" or "{?}") elseif q.values then result = result .. "=" .. area end
  rows[2] = "$" .. result .. "$"
  low(f, P)(O, rows, 0.6)
end }
return E
