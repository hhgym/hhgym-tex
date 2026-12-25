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
return E
