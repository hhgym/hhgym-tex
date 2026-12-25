-- hhgym-euclid-addition.lua -- Additionstheoreme und Dreiecksberechnung (Bibliothek trig)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
local E = require("hhgym-euclid")
local K = require("hhgym-base")
local D = require("hhgym-base-draw")
local F, key, suffix, number, short, opt = E.F, E.key, E.suffix, E.number, E.short, E.opt
local num, trim = D.reader("hhgym-euclid").num, K.trim
local abs, min, max = math.abs, math.min, math.max
local U = E.trig
local sind, cosd, draw, setup = U.sind, U.cosd, U.draw, U.setup
local C, T = E.commands, E.texts
local function fail(s) error(s, 0) end
local function z(n) return "z." .. key(n) end
local function yes(v) return K.bool(v, false) end

--------------------------------------------------------------------------------
-- gemeinsame Teile
--------------------------------------------------------------------------------
-- Namen der beiden Winkel: angle names={\varphi,\psi}
local function greek(O)
  local t = type(O["angle names"]) == "string" and K.splittop(K.stripbraces(O["angle names"])) or {}
  local function name(i, d) return t[i] and trim((t[i]:gsub("%$", ""))) or d end
  return name(1, "\\alpha"), name(2, "\\beta")
end
-- "=0{,}5" oder "\approx 0{,}77"
local function eq(q, x, d)
  d = d or q.digits
  return (abs(tonumber(short(x, d)) - x) < 1e-7 and "=" or "\\approx ") .. E.show(q, x, d)
end
-- Text unter die Figur; list = Punkte, die ihre Groesse bestimmen
local function below(f, O, list, lines, room)
  if O.statement ~= nil and not K.bool(O.statement, true) then return end
  local x1, x2, y = math.huge, -math.huge, math.huge
  for _, n in ipairs(list) do
    local p = E.point(n)
    x1, x2, y = min(x1, p.re), max(x2, p.re), min(y, p.im)
  end
  U.node(f, "euclid statement", (x1 + x2) / 2, y - (room or 0.5), table.concat(lines, "\\\\"))
end
local function fill(f, style, ...) f:tex("\\tkzFillPolygon" .. opt(style) .. "(" .. table.concat({ ... }, ",") .. ")") end
local function outline(f, style, ...) f:tex("\\tkzDrawPolygon" .. opt(style) .. "(" .. table.concat({ ... }, ",") .. ")") end
-- Strecke mit Text; fn = sin, cos, ... bestimmt die Farbe, P liegt auf der anderen Seite
local function part(f, fn, A, B, t, P, pos)
  if E.dist(A, B) < 0.02 then return end
  f:segment("euclid " .. fn, A, B)
  f:segmentlabel(A, B, t, P, "euclid label, euclid " .. fn .. " label", pos)
end
-- nur Text
local function name(f, fn, A, B, t, P)
  if E.dist(A, B) > 0.02 then f:segmentlabel(A, B, t, P, fn and "euclid label, euclid " .. fn .. " label" or nil) end
end
-- rechter Winkel XSY; tkz-euclide braucht die Schenkel gegen den Uhrzeigersinn
local function square(f, X, S, Y, size)
  if E.cross(S, X, Y) < 0 then X, Y = Y, X end
  f:tex("\\tkzMarkRightAngle[german, euclid angle, size=" .. (size or 0.35) .. "](" .. X .. "," .. S .. "," .. Y .. ")")
end
local function origin(O)
  local p = type(O.at) == "string" and K.splittop(O.at:match("^%((.*)%)$") or O.at) or { 0, 0 }
  return "point:new(" .. number(num(p[1], 0)) .. ", " .. number(num(p[2], 0)) .. ")"
end
local function angletext(f, text, k, s, w)
  return text(k, "$" .. s .. (f.q.values and "=" .. E.degrees(f.q, w) or "") .. "$")
end

--------------------------------------------------------------------------------
-- Additionstheoreme im Rechteck
--------------------------------------------------------------------------------
-- A Scheitel, Q Ende der Strecke 1, P Lotfusspunkt von Q auf den Schenkel von alpha,
-- B, C, D die uebrigen Ecken des Rechtecks
C.addition = { raw = true, known = D.set("alpha;beta;radius;at;statement;angle names"), run = function(f, arg, O)
  local kind = trim(arg)
  local tan, minus = kind:match("^tan ") ~= nil, kind:match("difference$") ~= nil
  if not ({ sum = 1, difference = 1, ["tan sum"] = 1, ["tan difference"] = 1 })[kind] then
    fail("Art " .. kind .. " unbekannt (sum, difference, tan sum, tan difference)")
  end
  local q = f.q
  local a, b = num(O.alpha, minus and 55 or 35), num(O.beta, 25)
  if a <= 0 or b <= 0 or a >= 90 or b >= 90 then fail("alpha und beta muessen zwischen 0 und 90 Grad liegen") end
  if minus and a <= b then fail("alpha muss groesser sein als beta; sonst hilft \\euclidAdditionCircle") end
  if not minus and a + b >= 90 then fail("alpha und beta zusammen muessen kleiner als 90 Grad sein; sonst hilft \\euclidAdditionCircle") end
  local r = num(O.radius, tan and (minus and 3 or 4.5) or 5)
  if r <= 0 then fail("radius muss positiv sein") end
  local text, none = E.labeller(O)
  local A, B = greek(O)
  local w = minus and a - b or a + b
  local long = tan and r / (cosd(a) * cosd(b)) or r
  f:lua("z.A = " .. origin(O))
  f:lua(("z.Q = z.A + point:polar_deg(%s, %s)"):format(number(long), number(w)))
  f:lua(("z.P = line:new(z.A, z.A + point:polar_deg(1, %s)):projection(z.Q)"):format(number(a)))
  local x, y = minus and "Q" or "P", minus and "P" or "Q"      -- rechter und oberer Rand
  f:lua("z.B = point:new(z." .. x .. ".re, z.A.im)")
  f:lua("z.C = point:new(z." .. x .. ".re, z." .. y .. ".im)")
  f:lua("z.D = point:new(z.A.re, z." .. y .. ".im)")
  f:new("A", "B", "C", "D", "P", "Q")
  local sa, ca, sb, cb = "\\sin " .. A, "\\cos " .. A, "\\sin " .. B, "\\cos " .. B
  local ta, tb = "\\tan " .. A, "\\tan " .. B
  local sg = minus and "-" or "+"
  local both = "(" .. A .. sg .. B .. ")"
  local function t(k, s) if none then return nil end return text(k, "$" .. s .. "$") end
  local function angle(k, s, v, X, S, Y, st)
    f:angle(X, S, Y, { text = k:match("image") and t(k, s) or not none and angletext(f, text, k, s, v) or nil, right = false, fill = st })
  end
  -- 1: Dreieck mit der Strecke 1 und dem Winkel beta
  fill(f, "euclid area 3", "A", "P", "Q")
  square(f, "A", "P", "Q", 0.4)
  angle("beta", B, b, "P", "A", "Q", "euclid second angle")
  outline(f, "euclid side", "A", "P", "Q")
  if tan then
    if not none then f:segmentlabel("P", "Q", t("PQ", "\\frac{" .. tb .. "}{" .. ca .. "}"), "C") end
  else
    name(f, nil, "A", "Q", t("AQ", "1"), "P")
    name(f, nil, "A", "P", t("AP", cb), minus and "Q" or "B")
    name(f, nil, "P", "Q", t("PQ", sb), minus and "A" or "C")
  end
  f:next()
  -- 2: Dreieck unter (sum) oder ueber (difference) dem Schenkel von alpha
  local M = minus and "D" or "B"
  fill(f, "euclid area 1", "A", M, "P")
  if minus then angle("alpha", A, a, "A", "P", "D", "euclid first angle")
  else angle("alpha", A, a, "B", "A", "P", "euclid first angle") end
  outline(f, "euclid side", "A", M, "P")
  if minus then
    part(f, tan and "tan" or "sin", "A", "D", t("AD", tan and ta or sa .. "\\," .. cb), "P")
    part(f, "cos", "D", "P", t("DP", tan and "1" or ca .. "\\," .. cb), "A")
  else
    part(f, "cos", "A", "B", t("AB", tan and "1" or ca .. "\\," .. cb), "P")
    part(f, tan and "tan" or "sin", "B", "P", t("BP", tan and ta or sa .. "\\," .. cb), "A")
  end
  f:next()
  -- 3: aehnliches Dreieck an der Ecke C
  fill(f, "euclid area 2", "P", "C", "Q")
  if minus then angle("alpha image", A, a, "C", "Q", "P", "euclid first angle")
  else angle("alpha image", A, a, "C", "P", "Q", "euclid first angle") end
  outline(f, "euclid side", "P", "C", "Q")
  local corner = tan and ta .. "\\," .. tb or sa .. "\\," .. sb
  if minus then
    part(f, "cos", "P", "C", t("PC", corner), "Q")
    part(f, tan and "tan" or "sin", "C", "Q", t("CQ", tan and tb or ca .. "\\," .. sb), "P")
  else
    part(f, "cos", "Q", "C", t("QC", corner), "P")
    part(f, tan and "tan" or "sin", "P", "C", t("PC", tan and tb or ca .. "\\," .. sb), "Q")
  end
  f:next()
  -- 4: gegenueberliegende Seiten des Rechtecks sind gleich lang
  if minus then
    angle("angle", A .. sg .. B, w, "B", "A", "Q")
    part(f, "cos", "A", "B", t("AB", tan and "1+" .. corner or "\\cos" .. both), "Q")
    part(f, tan and "tan" or "sin", "B", "Q", t("BQ", tan and ta .. "-" .. tb or "\\sin" .. both), "A")
  else
    angle("angle", A .. sg .. B, w, "D", "Q", "A")
    part(f, "cos", "D", "Q", t("DQ", tan and "1-" .. corner or "\\cos" .. both), "A")
    part(f, tan and "tan" or "sin", "A", "D", t("AD", tan and ta .. "+" .. tb or "\\sin" .. both), "Q")
  end
  if tan then f:segment("euclid radius", "A", "Q") end
  f:points(nil, "A", "P", "Q")
  if not none then
    f:pointlabel("A", t("A", "A"), "below left")
    f:pointlabel("P", t("P", "P"), minus and "above=9pt" or "right")
    f:pointlabel("Q", t("Q", "Q"), minus and "right" or "above=9pt")
    local l
    if tan then
      l = { "$\\tan" .. both .. "=\\dfrac{" .. ta .. sg .. tb .. "}{1" .. (minus and "+" or "-") .. corner .. "}"
        .. (q.values and eq(q, sind(w) / cosd(w)) or "") .. "$" }
    else
      l = { "$\\sin" .. both .. "=" .. sa .. "\\," .. cb .. sg .. ca .. "\\," .. sb .. (q.values and eq(q, sind(w)) or "") .. "$",
        "$\\cos" .. both .. "=" .. ca .. "\\," .. cb .. (minus and "+" or "-") .. corner .. (q.values and eq(q, cosd(w)) or "") .. "$" }
    end
    below(f, O, { "A", "B", "D" }, l, 0.65)
  end
end }

--------------------------------------------------------------------------------
-- Additionstheoreme im Einheitskreis, beliebige Winkel
--------------------------------------------------------------------------------
local function pair(q, x, y) return "\\left(" .. x .. (q.lang == "de" and "\\,\\middle|\\," or ",\\,") .. y .. "\\right)" end
C.additioncircle = { raw = true, known = D.set("alpha;beta;radius;at;statement;angle names;axis"), run = function(f, arg, O)
  local kind = trim(arg)
  if kind ~= "sum" and kind ~= "difference" and kind ~= "chord" then fail("Art " .. kind .. " unbekannt (sum, difference, chord)") end
  setup(f, O)
  local q = f.q
  local a, b = num(O.alpha, kind == "chord" and 110 or kind == "sum" and 40 or 75), num(O.beta, kind == "sum" and 65 or 35)
  local text, none = E.labeller(O)
  local A, B = greek(O)
  local sa, ca, sb, cb = "\\sin " .. A, "\\cos " .. A, "\\sin " .. B, "\\cos " .. B
  local S = U.frame(f, O, 0, 2.5)
  local r = S.r
  local function t(k, s) if none then return nil end return text(k, "$" .. s .. "$") end
  U.axes(f, S)
  f:tex("\\tkzDrawCircle" .. opt("euclid circle", O.rest) .. "(O,I)")
  local low = { "O" }
  f:lua("z.S_ = z.O - point:new(0, " .. number(r) .. ")")
  if kind == "chord" then
    U.oncircle(f, S, "P", a) U.oncircle(f, S, "Q", b) U.oncircle(f, S, "R", a - b)
    U.wedge(f, S, a, 0.36 * r, nil, { fill = "euclid second angle" })
    U.wedge(f, S, b, 0.24 * r, nil, { fill = "euclid first angle" })
    for _, n in ipairs({ "P", "Q", "R" }) do f:segment("euclid radius", "O", n) end
    f:next()
    f:segment("euclid arc", "Q", "P") f:segment("euclid arc", "I", "R")
    f:points(nil, "O", "I", "P", "Q", "R")
    if not none then
      U.outer(f, S, "P", a, t("P", "P")) U.outer(f, S, "Q", b, t("Q", "Q")) U.outer(f, S, "R", a - b, t("R", "R"))
      f:pointlabel("I", t("I", "I"), "below right")
      local function at(k, w, d, s) local v = t(k, s) if v then f:tex(("\\node[euclid label] at ($(O)+(%s:%s)$) {%s};"):format(U.n3(w), U.n3(d * r), v)) end end
      at("beta", b / 2, 0.33, B) at("alpha", (a + max(b, 0)) / 2, 0.46, A)
      below(f, O, { "O", "S_" }, {
        "$P" .. pair(q, ca, sa) .. ",\\ Q" .. pair(q, cb, sb) .. ",\\ R" .. pair(q, "\\cos(" .. A .. "-" .. B .. ")", "\\sin(" .. A .. "-" .. B .. ")") .. "$",
        "$\\overline{PQ}^2=2-2\\,(" .. ca .. "\\," .. cb .. "+" .. sa .. "\\," .. sb .. "),\\quad \\overline{RI}^2=2-2\\cos(" .. A .. "-" .. B .. ")$",
        "$\\cos(" .. A .. "-" .. B .. ")=" .. ca .. "\\," .. cb .. "+" .. sa .. "\\," .. sb .. (q.values and eq(q, cosd(a - b)) or "") .. "$" }, 0.55)
    end
    return
  end
  -- gedrehtes Achsenkreuz OP, OR; Q hat darin die Koordinaten (cos beta | +-sin beta)
  local minus = kind == "difference"
  local w = minus and a - b or a + b
  local turned = { x = S.x, y = S.y, r = r, turn = a }
  U.oncircle(f, S, "P", a) U.oncircle(f, S, "R", a + 90) U.oncircle(f, S, "Q", w)
  f:lua("z.F = line:new(z.O, z.P):projection(z.Q)")
  f:lua("z.F_x = L.OI:projection(z.F)")
  f:lua("z.H = point:new(z.F.re, z.Q.im)")
  f:new("F", "F_x", "H")
  f:tex("\\tkzDrawLine[euclid helper, add=1.15 and 0.15](O,P)")
  f:tex("\\tkzDrawLine[euclid helper, add=1.15 and 0.15](O,R)")
  -- bei der Differenz liegt beta im Winkel alpha, deshalb ist dort der Bogen von alpha groesser
  U.wedge(f, S, a, (minus and 0.46 or 0.3) * r, not minus and t("alpha", A) or nil, { fill = "euclid first angle" })
  local mark = minus and t("alpha", A)
  if mark then f:tex(("\\node[euclid label] at ($(O)+(%s:%s)$) {%s};"):format(U.n3(a / 2), U.n3(0.38 * r), mark)) end
  f:points(nil, "P", "R")
  if not none then U.outer(f, S, "P", a, t("P", "P")) U.outer(f, S, "R", a + 90, t("R", "R")) end
  f:next()
  U.wedge(f, turned, minus and -b or b, (minus and 0.3 or 0.44) * r, t("beta", B), { fill = "euclid second angle" })
  f:segment("euclid radius", "O", "Q")
  if abs(E.dist("F", "Q")) > 0.3 and abs(E.dist("O", "F")) > 0.3 then square(f, "O", "F", "Q", 0.3) end
  part(f, "cos", "O", "F", t("OF", cb), "Q", "0.75")
  part(f, "sin", "F", "Q", t("FQ", sb), "O")
  f:next()
  f:segment("euclid guide", "F", "F_x")
  f:segment("euclid guide", "F", "H")
  f:segment("euclid guide", "H", "Q")
  f:points(nil, "O", "F", "Q")
  if not none then
    U.outer(f, S, "Q", w, t("Q", "Q"))
    f:pointlabel("F", t("F", "F"), E.side(math.rad(minus and a + 90 or a - 90)))
    local s, u = minus and "-" or "+", minus and "+" or "-"
    local both = "(" .. A .. s .. B .. ")"
    below(f, O, { "O", "S_" }, {
      "$P" .. pair(q, ca, sa) .. ",\\quad R" .. pair(q, "-" .. sa, ca) .. ",\\quad \\vec{q}=" .. cb .. "\\cdot\\vec{p}" .. s .. sb .. "\\cdot\\vec{r}$",
      "$\\cos" .. both .. "=" .. ca .. "\\," .. cb .. u .. sa .. "\\," .. sb .. (q.values and eq(q, cosd(w)) or "") .. "$",
      "$\\sin" .. both .. "=" .. sa .. "\\," .. cb .. s .. ca .. "\\," .. sb .. (q.values and eq(q, sind(w)) or "") .. "$" }, 0.55)
  end
end }

--------------------------------------------------------------------------------
-- doppelter und halber Winkel: Halbkreis mit Radius 1
--------------------------------------------------------------------------------
C.doubleangle = { raw = true, known = D.set("angle;radius;at;statement;angle name;half;axis"), run = function(f, _, O)
  setup(f, O)
  local q = f.q
  local half = yes(O.half)
  local w = num(O.angle, half and 64 or 32)       -- half: angle ist der Winkel am Mittelpunkt
  if half then w = w / 2 end
  if w <= 0 or w >= 90 then fail(half and "angle muss zwischen 0 und 180 Grad liegen" or "angle muss zwischen 0 und 90 Grad liegen") end
  local text, none = E.labeller(O)
  local r = num(O.radius, 3)
  if r <= 0 then fail("radius muss positiv sein") end
  local small, big = q.alpha, "2" .. q.alpha
  if half then small, big = "\\tfrac{" .. q.alpha .. "}{2}", q.alpha end
  local function t(k, s) if none then return nil end return text(k, "$" .. s .. "$") end
  f:lua("z.M = " .. origin(O))
  f:lua("z.A = z.M - point:new(" .. number(r) .. ", 0)")
  f:lua("z.B = z.M + point:new(" .. number(r) .. ", 0)")
  f:lua(("z.P = z.M + point:polar_deg(%s, %s)"):format(number(r), number(2 * w)))
  f:lua("z.F = " .. f:line("A", "B") .. ":projection(z.P)")
  f:new("M", "A", "B", "P", "F")
  fill(f, "euclid area 3", "A", "F", "P")
  fill(f, "euclid area 1", "F", "B", "P")
  draw(f, "euclid circle", ("(B) arc[start angle=0, end angle=180, radius=%s]"):format(U.n3(r)), O.rest)
  square(f, "A", "P", "B", 0.35)
  square(f, "P", "F", w < 45 and "A" or "B")
  local function angle(k, s, v, X, S_, Y, st)
    f:angle(X, S_, Y, { text = k:match("image") and t(k, s) or not none and angletext(f, text, k, s, v) or nil, right = false, fill = st })
  end
  angle("angle", small, w, "B", "A", "P", "euclid first angle")
  angle("center", big, 2 * w, "B", "M", "P", "euclid second angle")
  angle("angle image", small, w, "F", "P", "B", "euclid first angle")
  outline(f, "euclid side", "A", "B", "P")
  f:segment("euclid radius", "M", "P")
  part(f, "sin", "F", "P", nil)
  name(f, nil, "A", "P", t("AP", "2\\cos " .. small), "B")
  name(f, nil, "B", "P", t("BP", "2\\sin " .. small), "A")
  name(f, nil, "M", "P", t("MP", "1"), w < 45 and "B" or "A")
  f:segmentlabel("F", "P", t("FP", "\\sin " .. big), w < 45 and "A" or "B", "euclid label, euclid sin label", "0.3")
  -- Masse unter dem Durchmesser: AM = 1, MF = cos 2 alpha
  if not none then
    local a, b, y = E.point("A").re, E.point("F").re, E.point("A").im - 0.55
    f:tex(("\\draw[euclid extension] (A) -- (%s,%s) (F) -- (%s,%s);"):format(U.n3(a), U.n3(y), U.n3(b), U.n3(y)))
    local s = t("AF", "1+\\cos " .. big)
    f:tex(("\\draw[euclid measure] (%s,%s) -- %s(%s,%s);"):format(U.n3(a), U.n3(y), s and "node[euclid measure label] {" .. s .. "} " or "", U.n3(b), U.n3(y)))
  end
  f:points(nil, "A", "B", "M", "P", "F")
  if not none then
    f:pointlabel("A", t("A", "A"), "left") f:pointlabel("B", t("B", "B"), "right")
    f:pointlabel("P", t("P", "P"), E.side(math.rad(2 * w)))
    f:pointlabel("M", t("M", "M"), "below") f:pointlabel("F", t("F", "F"), "below right")
    local l
    if half then
      l = { "$\\sin " .. small .. "=\\sqrt{\\dfrac{1-\\cos " .. big .. "}{2}}" .. (q.values and eq(q, sind(w)) or "") .. ",\\quad \\cos " .. small
          .. "=\\sqrt{\\dfrac{1+\\cos " .. big .. "}{2}}" .. (q.values and eq(q, cosd(w)) or "") .. "$",
        "$\\tan " .. small .. "=\\dfrac{\\sin " .. big .. "}{1+\\cos " .. big .. "}" .. (q.values and eq(q, sind(w) / cosd(w)) or "") .. "$" }
    else
      l = { "$\\sin " .. big .. "=2\\sin " .. small .. "\\cos " .. small .. (q.values and eq(q, sind(2 * w)) or "") .. "$",
        "$\\cos " .. big .. "=2\\cos^2 " .. small .. "-1=\\cos^2 " .. small .. "-\\sin^2 " .. small .. (q.values and eq(q, cosd(2 * w)) or "") .. "$" }
    end
    below(f, O, { "A", "B" }, l, 0.95)
  end
end }

--------------------------------------------------------------------------------
-- Summe in Produkt: Mittelpunkt der Sehne
--------------------------------------------------------------------------------
C.sumtoproduct = { raw = true, known = D.set("alpha;beta;radius;at;statement;angle names;axis"), run = function(f, arg, O)
  local kind = trim(arg)
  if kind ~= "sum" and kind ~= "difference" then fail("Art " .. kind .. " unbekannt (sum, difference)") end
  setup(f, O)
  local q = f.q
  local a, b = num(O.alpha, 80), num(O.beta, 20)
  if a <= b or a - b >= 180 then fail("alpha muss groesser sein als beta, um weniger als 180 Grad") end
  local text, none = E.labeller(O)
  local A, B = greek(O)
  local function t(k, s) if none then return nil end return text(k, "$" .. s .. "$") end
  local m, d = "\\tfrac{" .. A .. "+" .. B .. "}{2}", "\\tfrac{" .. A .. "-" .. B .. "}{2}"
  local S = U.frame(f, O, 0, 3)
  local r = S.r
  f:lua("z.S_ = z.O - point:new(0, " .. number(r) .. ")")
  U.oncircle(f, S, "P", a) U.oncircle(f, S, "Q", b)
  f:lua("z.M = " .. f:line("P", "Q") .. ":midpoint()")
  f:new("M")
  U.axes(f, S)
  f:tex("\\tkzDrawCircle" .. opt("euclid circle", O.rest) .. "(O,I)")
  f:segment("euclid radius", "O", "P") f:segment("euclid radius", "O", "Q")
  local values = q.values
  if kind == "sum" then
    f:lua("z.M_x = L.OI:projection(z.M)")
    f:lua("z.P_x = L.OI:projection(z.P)")
    f:lua("z.Q_x = L.OI:projection(z.Q)")
    f:new("M_x", "P_x", "Q_x")
    f:angle("Q", "O", "M", { text = t("half", d), right = false, fill = "euclid second angle", force = true, size = 0.4 * r })
    f:angle("M", "O", "P", { right = false, fill = "euclid second angle", force = true, size = 0.4 * r })
    f:segment("euclid side", "P", "Q")
    f:next()
    f:segment("euclid sin", "P_x", "P") f:segment("euclid sin", "Q_x", "Q")
    f:segment("euclid sin", "M_x", "M")
    f:segment("euclid cos", "O", "M")
    if not none then
      local s = t("OM", "\\cos" .. d)
      if s then f:tex("\\tkzLabelSegment[euclid label, euclid cos label, pos=0.7, sloped, above](O,M){" .. s .. "}") end
      f:pointlabel("M_x", t("MM", "\\tfrac{\\sin " .. A .. "+\\sin " .. B .. "}{2}"), "below", "euclid label, euclid sin label")
    end
    square(f, "O", "M", "P", 0.35)
  else
    f:lua("z.R = point:new(z.P.re, z.Q.im)")
    f:new("R")
    f:segment("euclid helper", "O", "M")
    f:next()
    fill(f, "euclid area 1", "P", "R", "Q")
    if abs(E.cross("P", "R", "Q")) > 0.02 then
      square(f, "P", "R", "Q", 0.3)
      f:angle("R", "P", "Q", { text = t("mean", m), right = false, fill = "euclid first angle", force = true })
    end
    outline(f, "euclid side", "P", "R", "Q")
    -- die Texte liegen ueber den Radien
    local clear = "fill=white, inner sep=1pt, outer sep=2pt"
    f:segment("euclid sin", "P", "R") f:segment("euclid cos", "R", "Q")
    f:segmentlabel("P", "R", t("PR", "\\sin " .. A .. "-\\sin " .. B), "Q", "euclid label, euclid sin label, " .. clear)
    f:segmentlabel("R", "Q", t("RQ", "\\cos " .. B .. "-\\cos " .. A), "P", "euclid label, euclid cos label, " .. clear)
    name(f, nil, "P", "Q", t("PQ", "2\\sin " .. d), "O")
  end
  f:points(nil, "O", "P", "Q", "M")
  if not none then
    U.outer(f, S, "P", a, t("P", "P")) U.outer(f, S, "Q", b, t("Q", "Q"))
    local l
    local sm, dm = (a + b) / 2, (a - b) / 2
    if kind == "sum" then
      f:pointlabel("M", t("M", "M"), E.side(math.rad(sm)))
      l = { "$\\sin " .. A .. "+\\sin " .. B .. "=2\\sin" .. m .. "\\cos" .. d .. (values and eq(q, 2 * sind(sm) * cosd(dm)) or "") .. "$",
        "$\\cos " .. A .. "+\\cos " .. B .. "=2\\cos" .. m .. "\\cos" .. d .. (values and eq(q, 2 * cosd(sm) * cosd(dm)) or "") .. "$" }
    else
      l = { "$\\sin " .. A .. "-\\sin " .. B .. "=2\\cos" .. m .. "\\sin" .. d .. (values and eq(q, 2 * cosd(sm) * sind(dm)) or "") .. "$",
        "$\\cos " .. A .. "-\\cos " .. B .. "=-2\\sin" .. m .. "\\sin" .. d .. (values and eq(q, -2 * sind(sm) * sind(dm)) or "") .. "$" }
    end
    below(f, O, { "O", "S_" }, l, 0.55)
  end
end }

--------------------------------------------------------------------------------
-- rechtwinkliges Dreieck
--------------------------------------------------------------------------------
local words = {
  opposite = { "Gegenkathete", "opposite" }, adjacent = { "Ankathete", "adjacent" }, hypotenuse = { "Hypotenuse", "hypotenuse" },
}
local function inner(s) return s:match("^%$(.*)%$$") or s end
C.righttriangle = { args = 3, free = true, known = D.set("a;b;c;alpha;beta;at;angle;sides;functions;statement"), run = function(f, P, O)
  local q = f.q
  O.gamma = "90"
  local n = 0
  for _, k in ipairs({ "a", "b", "c", "alpha", "beta" }) do if O[k] then n = n + 1 end end
  if n == 0 then O.a, O.b = "3", "4" elseif n ~= 2 then fail("Zwei Angaben erwartet, zum Beispiel a=3, b=4 oder c=5, alpha=35") end
  local s = E.solve(O)[1]
  local X, Y, Z = P[1], P[2], P[3]
  f:lua(z(X) .. " = " .. origin(O))
  f:lua(("%s = %s + point:new(%s, 0)"):format(z(Z), z(X), number(s[2])))
  f:lua(("%s = %s + point:new(0, %s)"):format(z(Y), z(Z), number(s[1])))
  f:new(X, Y, Z)
  local which = O.angle or "alpha"
  if which ~= "alpha" and which ~= "beta" then fail("angle: alpha oder beta") end
  local i = which == "alpha" and 1 or 2
  local V, W = P[i], P[3 - i]
  local text, none = E.labeller(O)
  local style = O.sides or "both"
  if style ~= "both" and style ~= "words" and style ~= "letters" then fail("sides: both, words oder letters") end
  local function word(k) return words[k][q.lang == "de" and 1 or 2] end
  local function label(k, j)
    if none then return nil end
    local l = E.sidename(P, j)
    if q.values then l = "$" .. inner(l) .. "=" .. E.length(q, s[j]) .. "$" end
    return text(({ "a", "b", "c" })[j], style == "words" and word(k) or style == "letters" and l or word(k) .. " " .. l)
  end
  local w = s[3 + i]
  square(f, X, Z, Y, 0.4)
  f:angle(W, V, Z, { text = not none and text(which, "$" .. inner(E.anglename(P, i)) .. (q.values and "=" .. E.degrees(q, w) or "") .. "$") or nil,
    fill = "euclid first angle", right = false })
  part(f, "hypotenuse", X, Y, label("hypotenuse", 3), Z)
  part(f, "cos", V, Z, label("adjacent", 3 - i), W)
  part(f, "sin", Z, W, label("opposite", i), V)
  f:points(nil, X, Y, Z)
  if none then return end
  f:vertices(P, text)
  if O.statement ~= nil and not K.bool(O.statement, true) then return end
  local lines, side = {}, { opposite = i, adjacent = 3 - i, hypotenuse = 3 }
  local def = { sin = { "opposite", "hypotenuse" }, cos = { "adjacent", "hypotenuse" }, tan = { "opposite", "adjacent" } }
  for _, fn in ipairs(K.splittop(K.stripbraces(O.functions or "sin,cos,tan"))) do
    fn = trim(fn)
    local d = def[fn] or fail("functions: sin, cos oder tan")
    local u, v = side[d[1]], side[d[2]]
    local l = "$\\" .. fn .. " " .. inner(E.anglename(P, i)) .. "="
    if style ~= "letters" then l = l .. "\\dfrac{\\text{" .. word(d[1]) .. "}}{\\text{" .. word(d[2]) .. "}}" end
    if style ~= "words" then l = l .. (style == "both" and "=" or "") .. "\\dfrac{" .. inner(E.sidename(P, u)) .. "}{" .. inner(E.sidename(P, v)) .. "}" end
    lines[#lines + 1] = l .. (q.values and eq(q, s[u] / s[v]) or "") .. "$"
  end
  below(f, O, { X, Z }, { table.concat(lines, "\\quad ") }, 0.75)
end }

--------------------------------------------------------------------------------
-- Saetze im allgemeinen Dreieck
--------------------------------------------------------------------------------
local tri = E.trianglekeys .. ";statement;figure;"
-- Seiten, Winkel und Namen des Dreiecks P
local function data(P)
  local s, w, n, g = {}, {}, {}, {}
  for i = 1, 3 do
    local j, k = i % 3 + 1, (i + 1) % 3 + 1
    s[i], w[i] = E.dist(P[j], P[k]), E.angle(P[j], P[i], P[k])
    n[i], g[i] = inner(E.sidename(P, i)), inner(E.anglename(P, i))
  end
  return s, w, n, g
end
local function figurekind(O, a, b)
  local k = O.figure or a
  if k ~= a and k ~= b then fail("figure: " .. a .. " oder " .. b) end
  return k
end

C.lawofsines = { args = 3, free = true, known = D.set(tri), run = function(f, P, O)
  local q = f.q
  local kind = figurekind(O, "circumcircle", "altitude")
  local given = E.build(f, P, O, { a = "4", b = "3.4", c = "4.4" })
  local s, w, n, g = data(P)
  local X, Y, Z = P[1], P[2], P[3]
  local text, none = E.labeller(O)
  local function t(k, v) if none then return nil end return text(k, "$" .. v .. "$") end
  local law, low = nil, { X, Y, Z }
  if kind == "circumcircle" then
    -- Durchmesser durch B: am Kreis entsteht ein rechter Winkel bei C, der Winkel alpha wandert
    local U_, S_ = "U_" .. suffix(X, Y, Z), "S_" .. suffix(X, Y, Z)
    f:lua(z(U_) .. " = " .. f:triangle(X, Y, Z) .. ".circumcenter")
    f:lua(("%s = 2 * %s - %s"):format(z(S_), z(U_), z(Y)))
    f:new(U_, S_)
    f:tex("\\tkzDrawCircle[euclid circle](" .. U_ .. "," .. Y .. ")")
    O.angles = O.angles or "all"
    E.dressed(f, P, O, given)
    f:next()
    local flat = abs(w[1] - 90) < 1e-3
    if not flat then
      f:segment("euclid second", Z, S_)
      square(f, Y, Z, S_, 0.35)
      f:angle(Y, S_, Z, { text = t("alpha image", w[1] < 90 and g[1] or "180^\\circ-" .. g[1]), fill = "euclid first angle", right = false })
    end
    f:segment("euclid arc", Y, S_)
    f:segmentlabel(Y, S_, t("2R", "2R"), Z, nil, "0.3")
    f:points(nil, U_, S_)
    if not none then
      f:pointlabel(U_, t("U", "U"), E.side(E.dir(Y, U_) + math.pi / 2))
      if not flat then f:pointlabel(S_, t("S", "S"), E.side(E.dir(U_, S_))) end
    end
    local R = s[3] / (2 * sind(w[3]))
    f:lua(("z.Low_%s = %s - point:new(0, %s)"):format(key(suffix(X, Y, Z)), z(U_), number(R)))
    low[4] = "Low_" .. key(suffix(X, Y, Z))
    law = "\\dfrac{" .. n[1] .. "}{\\sin " .. g[1] .. "}=\\dfrac{" .. n[2] .. "}{\\sin " .. g[2] .. "}=\\dfrac{" .. n[3] .. "}{\\sin " .. g[3] .. "}=2R"
      .. (q.values and eq(q, 2 * R) .. (q.unit ~= "" and "\\,\\mathrm{" .. q.unit .. "}" or "") or "")
  else
    local H = "H_" .. suffix(Z)
    f:lua(z(H) .. " = " .. f:line(X, Y) .. ":projection(" .. z(Z) .. ")")
    f:new(H)
    O.angles = O.angles or "alpha,beta"
    E.dressed(f, P, O, given)
    f:next()
    if w[1] > 90 or w[2] > 90 then f:segment("euclid helper", w[1] > 90 and X or Y, H) end
    if E.dist(H, X) > 0.05 and E.dist(H, Y) > 0.05 then square(f, (w[2] > 90 and X or Y), H, Z, 0.35) end
    part(f, "tan", H, Z, t("h", "h_" .. n[3]), w[1] < 90 and Y or X)
    law = "h_" .. n[3] .. "=" .. n[2] .. "\\cdot\\sin " .. g[1] .. "=" .. n[1] .. "\\cdot\\sin " .. g[2]
      .. "\\quad\\Rightarrow\\quad \\dfrac{" .. n[1] .. "}{\\sin " .. g[1] .. "}=\\dfrac{" .. n[2] .. "}{\\sin " .. g[2] .. "}"
  end
  if not none then below(f, O, low, { "$" .. law .. "$" }, kind == "circumcircle" and 0.4 or 0.75) end
end }

C.lawofcosines = { args = 3, free = true, known = D.set(tri), run = function(f, P, O)
  local q = f.q
  local kind = figurekind(O, "areas", "altitude")
  local given = E.build(f, P, O, kind == "areas" and { a = "2.7", b = "2.5", c = "2.7" } or { a = "3.6", b = "3.2", c = "4.4" })
  local s, w, n, g = data(P)
  local X, Y, Z = P[1], P[2], P[3]
  local text, none = E.labeller(O)
  local function t(k, v) if none then return nil end return text(k, "$" .. v .. "$") end
  local a, b, c = n[1], n[2], n[3]
  local law = "$" .. c .. "^2=" .. a .. "^2+" .. b .. "^2-2" .. a .. b .. "\\cos " .. g[3] .. (q.values and eq(q, s[3] ^ 2) or "") .. "$"
  if kind == "altitude" then
    -- Hoehe von B auf AC
    local H = "H_" .. suffix(Y)
    f:lua(z(H) .. " = " .. f:line(X, Z) .. ":projection(" .. z(Y) .. ")")
    f:new(H)
    O.angles = O.angles or "gamma"
    E.dressed(f, P, O, given)
    f:next()
    if w[1] > 90 or w[3] > 90 then f:segment("euclid helper", w[1] > 90 and X or Z, H) end
    if E.dist(H, X) > 0.05 and E.dist(H, Z) > 0.05 then square(f, (w[1] > 90 and Z or X), H, Y, 0.35) end
    f:segment("euclid sin", H, Y) f:segment("euclid cos", H, Z)
    f:points(nil, H)
    if not none then
      f:pointlabel(H, t("H", "H"), E.side(E.dir(Y, H)))
      below(f, O, { X, Y, Z }, {
        "$\\overline{H" .. inner(E.mathname(Y)) .. "}=" .. a .. "\\sin " .. g[3] .. ",\\quad \\overline{H" .. inner(E.mathname(Z)) .. "}="
          .. (w[3] > 90 and "-" or "") .. a .. "\\cos " .. g[3] .. "$",
        "$" .. c .. "^2=(" .. a .. "\\sin " .. g[3] .. ")^2+(" .. b .. "-" .. a .. "\\cos " .. g[3] .. ")^2$", law }, 0.75)
    end
    return
  end
  for i = 1, 3 do if w[i] > 90 - 1e-6 then fail("Der Flaechenbeweis braucht ein spitzwinkliges Dreieck; sonst hilft figure=altitude") end end
  -- Quadrate nach aussen, durch die verlaengerten Hoehen in Rechtecke geteilt
  local turn = E.cross(X, Y, Z) > 0 and "-1" or "1"
  local corner, foot, wall, all = {}, {}, {}, { X, Y, Z }
  for i = 1, 3 do
    local J, L = P[i % 3 + 1], P[(i + 1) % 3 + 1]
    local e = suffix(P[i])
    corner[i] = { "S_" .. suffix(J, e), "S_" .. suffix(L, e) }
    foot[i], wall[i] = "H_" .. e, "K_" .. e
    local side = ("(%s - %s) * point:new(0, %s)"):format(z(L), z(J), turn)
    f:lua(z(corner[i][1]) .. " = " .. z(J) .. " + " .. side)
    f:lua(z(corner[i][2]) .. " = " .. z(L) .. " + " .. side)
    f:lua(z(foot[i]) .. " = " .. f:line(J, L) .. ":projection(" .. z(P[i]) .. ")")
    f:lua(z(wall[i]) .. " = " .. z(foot[i]) .. " + " .. side)
    f:new(corner[i][1], corner[i][2], foot[i], wall[i])
    all[#all + 1] = corner[i][1] all[#all + 1] = corner[i][2]
  end
  -- zu jeder Ecke zwei gleich grosse Rechtecke
  for k = 1, 3 do
    if k > 1 then f:next() end
    for i = 1, 3 do if i ~= k then
      local e = corner[i][P[i % 3 + 1] == P[k] and 1 or 2]
      fill(f, "euclid area " .. k, P[k], foot[i], wall[i], e)
      local u, v = E.point(P[k]), E.point(wall[i])
      local x, y = i % 3 + 1, (i + 1) % 3 + 1
      local o = 6 - i - k                      -- Rechteck: Seite i mal Projektion der Seite o
      local m, l = min(i, o), max(i, o)
      local s_ = t("rect", n[m] .. n[l] .. "\\cos " .. g[k])
      if s_ then f:tex(("\\node[euclid tick label] at ($(%s)!0.5!(%s)$) {%s};"):format(P[k], wall[i], s_)) end
    end end
  end
  f:next()
  for i = 1, 3 do
    outline(f, "euclid side", P[i % 3 + 1], P[(i + 1) % 3 + 1], corner[i][2], corner[i][1])
    f:segment("euclid helper", P[i], wall[i])
  end
  O.labels = O.labels or "none"
  E.dressed(f, P, O, given)
  if not none then
    local ab, ac, bc = a .. b .. "\\cos " .. g[3], a .. c .. "\\cos " .. g[2], b .. c .. "\\cos " .. g[1]
    f:vertices(P, function(k, d) return d end)
    below(f, O, all, { "$" .. c .. "^2=" .. ac .. "+" .. bc .. "=(" .. a .. "^2-" .. ab .. ")+(" .. b .. "^2-" .. ab .. ")$", law }, 0.4)
  end
end }

C.trianglearea = { args = 3, free = true, known = D.set(tri), run = function(f, P, O)
  local q = f.q
  local given = E.build(f, P, O, { a = "4.4", b = "4", gamma = "62" })
  local s, w, n, g = data(P)
  local X, Y, Z = P[1], P[2], P[3]
  local text, none = E.labeller(O)
  local function t(k, v) if none then return nil end return text(k, "$" .. v .. "$") end
  -- Hoehe von A auf BC
  local H = "H_" .. suffix(X)
  f:lua(z(H) .. " = " .. f:line(Y, Z) .. ":projection(" .. z(X) .. ")")
  f:new(H)
  fill(f, "euclid area 2", X, Y, Z)
  O.angles = O.angles or "gamma"
  E.dressed(f, P, O, given)
  f:next()
  if w[2] > 90 or w[3] > 90 then f:segment("euclid helper", w[2] > 90 and Y or Z, H) end
  if E.dist(H, Y) > 0.05 and E.dist(H, Z) > 0.05 then square(f, (w[2] > 90 and Z or Y), H, X, 0.35) end
  part(f, "sin", X, H, t("h", "h_" .. n[1]), Z)
  if not none then
    local unit = q.unit ~= "" and "\\,\\mathrm{" .. q.unit .. "}^2" or ""
    below(f, O, { X, Y, Z }, { "$h_" .. n[1] .. "=" .. n[2] .. "\\sin " .. g[3] .. "$",
      "$A=\\tfrac12\\," .. n[1] .. "\\,h_" .. n[1] .. "=\\tfrac12\\," .. n[1] .. n[2] .. "\\sin " .. g[3]
      .. (q.values and eq(q, 0.5 * s[1] * s[2] * sind(w[3])) .. unit or "") .. "$" }, 0.75)
  end
end }

--------------------------------------------------------------------------------
-- Werte fuer 45, 30 und 60 Grad
--------------------------------------------------------------------------------
C.exactfigure = { raw = true, known = D.set("size;at;statement"), run = function(f, arg, O)
  local kind = trim(arg)
  local l = num(O.size, 3)
  if l <= 0 then fail("size muss positiv sein") end
  local text, none = E.labeller(O)
  local function t(k, v) if none then return nil end return text(k, "$" .. v .. "$") end
  f:lua("z.A = " .. origin(O))
  f:lua(("z.B = z.A + point:new(%s, 0)"):format(number(l)))
  local list, lines
  if kind == "square" then
    f:lua("z.C = z.B + point:new(0, " .. number(l) .. ")")
    f:lua("z.D = z.A + point:new(0, " .. number(l) .. ")")
    f:new("A", "B", "C", "D")
    fill(f, "euclid area 2", "A", "B", "C")
    square(f, "A", "B", "C", 0.4)
    f:angle("B", "A", "C", { text = t("alpha", "45^\\circ"), fill = "euclid first angle" })
    outline(f, opt("euclid side", O.rest):sub(2, -2), "A", "B", "C", "D")
    f:next()
    part(f, "hypotenuse", "A", "C", t("d", "\\sqrt{2}\\,a"), "B")
    f:segmentlabel("A", "B", t("a", "a"), "C") f:segmentlabel("B", "C", t("a", "a"), "A")
    list = { "A", "B", "C", "D" }
    lines = { "$\\sin 45^\\circ=\\cos 45^\\circ=\\dfrac{a}{\\sqrt{2}\\,a}=\\dfrac{\\sqrt{2}}{2},\\quad \\tan 45^\\circ=\\dfrac{a}{a}=1$" }
  elseif kind == "equilateral" then
    f:lua("T.ABC = " .. f:line("A", "B") .. ":equilateral()")
    f:lua("z.C = T.ABC.pc")
    f:lua("z.M = L.AB:midpoint()")
    f:new("A", "B", "C", "M")
    fill(f, "euclid area 2", "A", "M", "C")
    square(f, "C", "M", "A", 0.35)
    f:angle("B", "A", "C", { text = t("alpha", "60^\\circ"), fill = "euclid first angle" })
    f:angle("A", "C", "M", { text = t("gamma", "30^\\circ"), fill = "euclid second angle" })
    outline(f, opt("euclid side", O.rest):sub(2, -2), "A", "B", "C")
    f:next()
    f:segment("euclid sin", "M", "C") f:segment("euclid cos", "A", "M")
    f:segmentlabel("M", "C", t("h", "\\frac{\\sqrt{3}}{2}\\,a"), "A", "euclid label, euclid sin label", "0.3")
    f:segmentlabel("A", "M", t("half", "\\frac{a}{2}"), "C", "euclid label, euclid cos label")
    f:segmentlabel("A", "C", t("a", "a"), "B") f:segmentlabel("B", "C", t("a", "a"), "A")
    list = { "A", "B", "C" }
    lines = { "$\\sin 60^\\circ=\\cos 30^\\circ=\\dfrac{\\sqrt{3}}{2},\\quad \\cos 60^\\circ=\\sin 30^\\circ=\\dfrac{1}{2}$",
      "$\\tan 60^\\circ=\\sqrt{3},\\quad \\tan 30^\\circ=\\dfrac{\\sqrt{3}}{3}$" }
  else fail("Art " .. kind .. " unbekannt (square, equilateral)") end
  if K.bool(O.points, true) then f:points(nil, table.unpack(list)) end
  if not none then
    f:vertices(list, text)
    below(f, O, { "A", "B" }, lines, 0.9)
  end
end }

--------------------------------------------------------------------------------
-- Dreieck schrittweise berechnen (Text)
--------------------------------------------------------------------------------
local S, W = { "a", "b", "c" }, { "\\alpha", "\\beta", "\\gamma" }
T.solvetriangle = { known = D.set("a;b;c;alpha;beta;gamma;area;solution"), run = function(q, O)
  local sol, kind, given, role = E.solve(O)
  if not sol then fail("Es fehlen drei Angaben wie a=5, b=4, c=6") end
  local ad = min(q.digits, 1)
  local unit = q.unit ~= "" and "\\,\\mathrm{" .. q.unit .. "}" or ""
  local function rel(x, d) return abs(tonumber(short(x, d)) - x) < 1e-7 and "&=" or "&\\approx " end
  local only = O.solution and num(O.solution) or nil
  if only and not sol[only] then fail("Es gibt nur " .. #sol .. " Loesung") end
  local blocks = {}
  for no, t in ipairs(sol) do if not only or only == no then
    local l = {}
    -- Ergebnis x einer Rechnung: name &= formel \\ &\approx zahl
    local function step(n, formula, x, d, u) l[#l + 1] = n .. " &= " .. formula l[#l + 1] = rel(x, d) .. E.show(q, x, d) .. u end
    local function side(n, formula, i) step(n, formula, t[i], q.digits, unit) end
    local function angle(formula, i) step(W[i], formula, t[i + 3], ad, "^\\circ") end
    local function bycos(i)
      local j, k = i % 3 + 1, (i + 1) % 3 + 1
      if j > k then j, k = k, j end
      angle(("\\arccos\\frac{%s^2+%s^2-%s^2}{2%s%s}"):format(S[j], S[k], S[i], S[j], S[k]), i)
    end
    local function bysum(i)
      local j, k = i % 3 + 1, (i + 1) % 3 + 1
      if j > k then j, k = k, j end
      angle("180^\\circ-" .. W[j] .. "-" .. W[k], i)
    end
    local function bysin(i, k) side(S[i], ("\\frac{%s\\cdot\\sin%s}{\\sin%s}"):format(S[k], W[i], W[k]), i) end
    if kind == "sss" then bycos(1) bycos(2) bysum(3)
    elseif kind == "sas" then
      local v = role.angle
      local j, k = v % 3 + 1, (v + 1) % 3 + 1
      if j > k then j, k = k, j end
      side(S[v], ("\\sqrt{%s^2+%s^2-2%s%s\\cos%s}"):format(S[j], S[k], S[j], S[k], W[v]), v)
      bycos(j) bysum(k)
    elseif kind == "asa" or kind == "saa" then
      local k = role.side
      for i = 1, 3 do if not given[({ "alpha", "beta", "gamma" })[i]] then bysum(i) end end
      for i = 1, 3 do if i ~= k then bysin(i, k) end end
    else -- ssa
      local v, m, n = role.angle, role.adjacent, role.free
      local arc = ("\\arcsin\\frac{%s\\cdot\\sin%s}{%s}"):format(S[m], W[v], S[v])
      angle((t[m + 3] > 90 + 1e-9 and "180^\\circ-" or "") .. arc, m)
      bysum(n) bysin(n, v)
    end
    if yes(O.area) then step("A", "\\tfrac12\\,ab\\sin\\gamma", 0.5 * t[1] * t[2] * sind(t[6]), q.digits, unit ~= "" and unit .. "^2" or "") end
    local rows = {}
    for i = 1, #l, 2 do rows[#rows + 1] = l[i] .. " " .. l[i + 1]:gsub("^&", "") end
    local head = #sol > 1 and not only and "&\\text{" .. (q.lang == "de" and "Lösung " or "Solution ") .. no .. ":}\\\\" or ""
    blocks[#blocks + 1] = "\\begin{aligned}[t]" .. head .. table.concat(rows, "\\\\[2pt]") .. "\\end{aligned}"
  end end
  return "\\ensuremath{\\displaystyle " .. table.concat(blocks, "\\qquad ") .. "}"
end }
return E
