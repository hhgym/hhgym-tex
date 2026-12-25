-- hhgym-euclid-constructions.lua -- Grundkonstruktionen, Vierecke konstruieren, Kongruenz (Bibliothek constructions)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Eine Konstruktion ist eine Liste von Schritten { de =, en =, draw = function() }.
-- Zeichnung und \euclidDescription benutzen dieselbe Liste.
local E = require("hhgym-euclid")
local K = require("hhgym-base")
local D = require("hhgym-base-draw")
local key, number, short, opt = E.key, E.number, E.short, E.opt
local dist, dir, cross = E.dist, E.dir, E.cross
local num, trim = D.reader("hhgym-euclid").num, K.trim
local rad, deg, abs, min, max, sqrt, pi = math.rad, math.deg, math.abs, math.min, math.max, math.sqrt, math.pi
local C = E.commands
local function fail(s) error(s, 0) end
local function z(n) return "z." .. key(n) end
local function given(v) return v ~= nil and v ~= true and tostring(v) or nil end
local function N(p) return "$" .. E.mathname(p) .. "$" end
local function bar(A, B) return "$\\overline{" .. E.mathname(A) .. E.mathname(B) .. "}$" end
local function compass(f, M, A, w) f:tex("\\tkzCompass[euclid compass, delta=" .. (w or 12) .. "](" .. M .. "," .. A .. ")") end
local function line(f, style, A, B, a, b) f:tex("\\tkzDrawLine" .. opt(style, ("add=%s and %s"):format(short(a, 3), short(b, 3))) .. "(" .. A .. "," .. B .. ")") end
local function run(f, list)
  for i, s in ipairs(list) do
    if i > 1 then f:next() end
    s.draw()
  end
end

--------------------------------------------------------------------------------
-- Grundkonstruktionen
--------------------------------------------------------------------------------
-- points: Punkte mit Koordinaten des Beispiels; steps(P, H, f, O, q) ergibt die Schritte.
-- H(name) = freier Name eines Hilfspunkts. Ohne Figur (f = nil) wird nur der Text gebraucht.
local basic = {}
local function stepper()
  local list = {}
  return list, function(de, en, draw) list[#list + 1] = { de = de, en = en, draw = draw } end
end
-- Punkt zeichnen und benennen
local function dot(f, p, where, style)
  f:points(style, p)
  f:pointname(p, f.text, where)
end
local function helper(f, p, where) dot(f, p, where, "euclid helper point") end
local function radius(O, default) local r = num(O.radius, default) if r <= 0 then fail("radius muss positiv sein") end return r end
-- Punkt auf dem Strahl von S nach A im Abstand r
local function along(f, U, S, A, r) f:lua(("%s = %s:point(%s)"):format(z(U), f:line(S, A), number(r / dist(S, A)))) f:new(U) end
local function below(a, b) return E.side(dir(a, b) - pi / 2) end

basic.midpoint = { points = { { "A", 0, 0 }, { "B", 4, 0 } }, steps = function(P, H, f, O)
  local A, B = P[1], P[2]
  local X, Y, M = H("P"), H("Q"), H("M")
  local list, add = stepper()
  add("Zeichne die Strecke " .. bar(A, B) .. ".", "Draw the segment " .. bar(A, B) .. ".", function()
    local a = dist(A, B)
    local r = radius(O, 0.65 * a)
    if r <= a / 2 then fail("radius muss groesser sein als die halbe Strecke, also groesser als " .. short(a / 2)) end
    local L = f:line(A, B)
    f:lua(z(M) .. " = " .. L .. ":midpoint()")
    local h = sqrt(r * r - a * a / 4)
    f:lua(("%s = %s + %s * point:new(0, 1) * (%s - %s)"):format(z(X), z(M), number(h / a), z(B), z(A)))
    f:lua(("%s = 2 * %s - %s"):format(z(Y), z(M), z(X)))
    f:new(M, X, Y)
    f:segment("euclid side", A, B) dot(f, A, E.side(dir(B, A))) dot(f, B, E.side(dir(A, B)))
  end)
  for _, c in ipairs({ A, B }) do
    local same = c == B
    add("Zeichne um " .. N(c) .. (same and " Kreisbögen mit demselben Radius." or " Kreisbögen mit einem Radius, der größer ist als die halbe Strecke."),
      "Draw arcs around " .. N(c) .. (same and " with the same radius." or " with a radius of more than half the segment."),
      function() compass(f, c, X, 14) compass(f, c, Y, 14) end)
  end
  add("Die Bögen schneiden sich in " .. N(X) .. " und " .. N(Y) .. ". Die Gerade durch diese Punkte ist die Mittelsenkrechte, sie halbiert " .. bar(A, B) .. " in " .. N(M) .. ".",
    "The arcs meet in " .. N(X) .. " and " .. N(Y) .. ". The line through these points is the perpendicular bisector. It halves " .. bar(A, B) .. " in " .. N(M) .. ".",
    function()
      line(f, "euclid line", X, Y, 0.15, 0.15)
      helper(f, X, E.side(dir(A, B))) helper(f, Y, E.side(dir(A, B)))
      f:angle(B, M, X)
      f:tex("\\tkzMarkSegments[euclid mark, mark=|, size=3pt](" .. A .. "," .. M .. " " .. M .. "," .. B .. ")")
      dot(f, M, E.side(dir(A, B) - 3 * pi / 4))
    end)
  return list
end }

basic.bisector = { points = { { "A", 4, 0 }, { "S", 0, 0 }, { "B", 2.6, 2.8 } }, steps = function(P, H, f, O)
  local A, S, B = P[1], P[2], P[3]
  local U, V, W = H("U"), H("V"), H("W")
  local list, add = stepper()
  add("Zeichne den Winkel mit dem Scheitel " .. N(S) .. ".", "Draw the angle with vertex " .. N(S) .. ".", function()
    if abs(cross(S, A, B)) < 1e-6 then fail("Die Schenkel liegen auf einer Geraden") end
    local r = radius(O, 0.42 * min(dist(S, A), dist(S, B)))
    along(f, U, S, A, r) along(f, V, S, B, r)
    f:lua(("%s = %s + %s - %s"):format(z(W), z(U), z(V), z(S))) f:new(W)
    f:segment("euclid side", S, A) f:segment("euclid side", S, B)
    dot(f, S, E.side(dir(W, S)))
  end)
  add("Zeichne um " .. N(S) .. " einen Kreisbogen. Er schneidet die Schenkel in " .. N(U) .. " und " .. N(V) .. ".",
    "Draw an arc around " .. N(S) .. ". It cuts the sides of the angle in " .. N(U) .. " and " .. N(V) .. ".",
    function()
      local ccw = cross(S, A, B) > 0
      f:tex("\\tkzDrawArc[euclid compass, delta=8](" .. S .. "," .. (ccw and U or V) .. ")(" .. (ccw and V or U) .. ")")
      helper(f, U, E.side(dir(S, U) + (ccw and -pi / 2 or pi / 2))) helper(f, V, E.side(dir(S, V) + (ccw and pi / 2 or -pi / 2)))
    end)
  add("Zeichne um " .. N(U) .. " und um " .. N(V) .. " Kreisbögen mit demselben Radius.", "Draw arcs with the same radius around " .. N(U) .. " and " .. N(V) .. ".",
    function() compass(f, U, W, 14) compass(f, V, W, 14) end)
  add("Die Bögen schneiden sich in " .. N(W) .. ". Der Strahl von " .. N(S) .. " durch " .. N(W) .. " halbiert den Winkel.",
    "The arcs meet in " .. N(W) .. ". The ray from " .. N(S) .. " through " .. N(W) .. " bisects the angle.",
    function()
      line(f, "euclid line", S, W, 0, max(0.15, 0.8 * min(dist(S, A), dist(S, B)) / dist(S, W) - 0.8))
      helper(f, W, E.side(dir(S, W) - pi / 2))
      local a, b = A, B
      if cross(S, A, B) < 0 then a, b = B, A end
      f:tex("\\tkzMarkAngles[euclid angle, mark=|, mksize=2.5pt, size=" .. short(0.6 * dist(S, U)) .. "](" .. a .. "," .. S .. "," .. W .. " " .. W .. "," .. S .. "," .. b .. ")")
    end)
  return list
end }

-- Lot: von einem Punkt neben der Geraden (drop) oder auf ihr (erect)
local function perpendicular(on)
  return function(P, H, f, O)
    local Q, A, B = P[1], P[2], P[3]
    local U, V, X, F = H("U"), H("V"), H("Q"), H("F")
    local list, add = stepper()
    local g = "$g$"
    add("Gegeben sind die Gerade " .. g .. " durch " .. N(A) .. " und " .. N(B) .. " und der Punkt " .. N(Q) .. (on and " auf " .. g or "") .. ".",
      "Given are the line " .. g .. " through " .. N(A) .. " and " .. N(B) .. " and the point " .. N(Q) .. (on and " on " .. g or "") .. ".", function()
        local L = f:line(A, B)
        local foot = z(F)
        f:lua(foot .. " = " .. L .. ":projection(" .. z(Q) .. ")")
        local h = dist(Q, F)
        if on and h > 1e-3 then fail(Q .. " liegt nicht auf der Geraden") elseif not on and h < 1e-3 then fail(Q .. " liegt auf der Geraden, dafuer gibt es erect") end
        local w = radius(O, on and 1.1 or 1.25 * h)
        if w <= h then fail("radius muss groesser sein als der Abstand " .. short(h)) end
        local s = sqrt(w * w - h * h) / dist(A, B)
        f:lua(("%s = %s - %s * (%s - %s)"):format(z(U), foot, number(s), z(B), z(A)))
        f:lua(("%s = %s + %s * (%s - %s)"):format(z(V), foot, number(s), z(B), z(A)))
        if on then f:lua(("%s = %s + %s * point:new(0, 1) * (%s - %s)"):format(z(X), foot, number(1.6 * s), z(B), z(A)))
        else f:lua(("%s = 2 * %s - %s"):format(z(X), foot, z(Q))) f:new(F) end
        f:new(U, V, X)
        line(f, "euclid side", A, B, 0.15, 0.15)
        f:segmentlabel(A, B, f.text("g", g), on and X or Q, nil, "1.1")
        f:points(nil, A, B) f:pointname(A, f.text, below(A, B)) f:pointname(B, f.text, below(A, B))
        dot(f, Q, on and E.side(dir(A, B) - pi / 4) or E.side(dir(F, Q) + pi / 4))
      end)
    add("Zeichne um " .. N(Q) .. " einen Kreisbogen, der " .. g .. " in " .. N(U) .. " und " .. N(V) .. " schneidet.",
      "Draw an arc around " .. N(Q) .. " which cuts " .. g .. " in " .. N(U) .. " and " .. N(V) .. ".", function()
        if on then compass(f, Q, U, 14) compass(f, Q, V, 14)
        else
          local ccw = cross(Q, U, V) > 0
          f:tex("\\tkzDrawArc[euclid compass, delta=8](" .. Q .. "," .. (ccw and U or V) .. ")(" .. (ccw and V or U) .. ")")
        end
        helper(f, U, E.side(dir(A, B) + (on and -pi / 2 or 3 * pi / 4) * (on and 1 or cross(A, B, Q) > 0 and 1 or -1)))
        helper(f, V, E.side(dir(A, B) + (on and -pi / 2 or pi / 4) * (on and 1 or cross(A, B, Q) > 0 and 1 or -1)))
      end)
    add("Zeichne um " .. N(U) .. " und um " .. N(V) .. " Kreisbögen mit demselben Radius" .. (on and ", der größer ist als vorher." or "."),
      "Draw arcs with the same radius around " .. N(U) .. " and " .. N(V) .. (on and ", larger than before." or "."),
      function() compass(f, U, X, 14) compass(f, V, X, 14) end)
    add("Die Bögen schneiden sich in " .. N(X) .. ". Die Gerade durch " .. N(Q) .. " und " .. N(X) .. " steht senkrecht auf " .. g .. (on and "." or ", der Lotfußpunkt ist " .. N(F) .. "."),
      "The arcs meet in " .. N(X) .. ". The line through " .. N(Q) .. " and " .. N(X) .. " is perpendicular to " .. g .. (on and "." or ", its foot is " .. N(F) .. "."),
      function()
        line(f, "euclid line", Q, X, on and 0.3 or 0.1, on and 0.2 or 0.1)
        helper(f, X, E.side(dir(A, B)))
        f:angle(B, on and Q or F, X)
        if not on then dot(f, F, E.side(dir(A, B) + (cross(A, B, Q) > 0 and -1 or 1) * 3 * pi / 4)) end
      end)
    return list
  end
end
basic.perpendicular = { points = { { "P", 1.8, 1.9 }, { "A", 0, 0 }, { "B", 4.2, 0 } }, steps = perpendicular(false) }
basic.erect = { points = { { "P", 2, 0 }, { "A", 0, 0 }, { "B", 4.2, 0 } }, steps = perpendicular(true) }

basic.parallel = { points = { { "P", 0.9, 1.8 }, { "A", 0, 0 }, { "B", 4.2, 0 } }, steps = function(P, H, f, O)
  local Q, A, B = P[1], P[2], P[3]
  local U, X = H("U"), H("Q")
  local list, add = stepper()
  add("Gegeben sind die Gerade $g$ durch " .. N(A) .. " und " .. N(B) .. " und der Punkt " .. N(Q) .. ".",
    "Given are the line $g$ through " .. N(A) .. " and " .. N(B) .. " and the point " .. N(Q) .. ".", function()
      if abs(cross(A, B, Q)) < 1e-3 then fail(Q .. " liegt auf der Geraden") end
      local r = dist(A, Q)
      along(f, U, A, B, r)
      f:lua(("%s = %s + %s - %s"):format(z(X), z(Q), z(U), z(A))) f:new(X)
      line(f, "euclid side", A, B, 0.15, max(0.15, r / dist(A, B) - 0.85))
      f:segmentlabel(A, B, f.text("g", "$g$"), Q, nil, "-0.1")
      f:points(nil, A, B) f:pointname(A, f.text, below(A, B)) f:pointname(B, f.text, below(A, B))
      dot(f, Q, E.side(dir(A, Q) + pi / 4))
    end)
  add("Zeichne um " .. N(A) .. " den Kreisbogen durch " .. N(Q) .. ". Er schneidet $g$ in " .. N(U) .. ".",
    "Draw the arc around " .. N(A) .. " through " .. N(Q) .. ". It cuts $g$ in " .. N(U) .. ".", function()
      local ccw = cross(A, U, Q) > 0
      f:tex("\\tkzDrawArc[euclid compass, delta=8](" .. A .. "," .. (ccw and U or Q) .. ")(" .. (ccw and Q or U) .. ")")
      helper(f, U, below(A, B))
    end)
  add("Zeichne um " .. N(Q) .. " und um " .. N(U) .. " Kreisbögen mit demselben Radius.", "Draw arcs with the same radius around " .. N(Q) .. " and " .. N(U) .. ".",
    function() compass(f, Q, X, 14) compass(f, U, X, 14) end)
  add("Die Bögen schneiden sich in " .. N(X) .. ". " .. N(A) .. ", " .. N(U) .. ", " .. N(X) .. " und " .. N(Q) .. " bilden eine Raute, also ist die Gerade durch " .. N(Q) .. " und " .. N(X) .. " parallel zu $g$.",
    "The arcs meet in " .. N(X) .. ". " .. N(A) .. ", " .. N(U) .. ", " .. N(X) .. " and " .. N(Q) .. " form a rhombus, so the line through " .. N(Q) .. " and " .. N(X) .. " is parallel to $g$.", function()
      f:segment("euclid helper", A, Q) f:segment("euclid helper", U, X)
      line(f, "euclid line", Q, X, 0.4, 0.5)
      f:segmentlabel(Q, X, f.text("h", "$h$"), A, "euclid label, euclid line label", "1.4")
      helper(f, X, E.side(dir(Q, X) + (cross(A, B, Q) > 0 and 1 or -1) * pi / 4))
    end)
  return list
end }

basic.distance = { points = { { "A", 0, 0 }, { "B", 3.6, 0 } }, steps = function(P, H, f, O, q)
  local A, B = P[1], P[2]
  local X, Y = H("P"), H("Q")
  local d = num(O.distance, 1.5)
  if d <= 0 then fail("distance muss positiv sein") end
  local dd = "$d=" .. E.length(q, d) .. "$"
  local list, add = stepper()
  add("Gegeben ist die Gerade $g$ durch " .. N(A) .. " und " .. N(B) .. ".", "Given is the line $g$ through " .. N(A) .. " and " .. N(B) .. ".", function()
    for i, n in ipairs({ X, Y }) do f:lua(("%s = %s + %s * point:new(0, 1) * (%s - %s)"):format(z(n), z(P[i]), number(d / dist(A, B)), z(B), z(A))) end
    f:new(X, Y)
    line(f, "euclid side", A, B, 0.2, 0.2)
    f:segmentlabel(A, B, f.text("g", "$g$"), X, nil, "1.15")
    f:points(nil, A, B) f:pointname(A, f.text, below(A, B)) f:pointname(B, f.text, below(A, B))
  end)
  add("Errichte in " .. N(A) .. " und in " .. N(B) .. " die Senkrechten zu $g$.", "Erect the perpendiculars to $g$ in " .. N(A) .. " and " .. N(B) .. ".", function()
    for i, n in ipairs({ X, Y }) do line(f, "euclid helper", P[i], n, 0, 0.3) f:angle(P[3 - i], P[i], n) end
  end)
  add("Trage auf beiden den Abstand " .. dd .. " mit dem Zirkel ab.", "Mark the distance " .. dd .. " on both with the compass.", function()
    compass(f, A, X, 14) compass(f, B, Y, 14)
    f:segmentlabel(A, X, f.text("d", q.values and dd or "$d$"), Y)
  end)
  add("Die Gerade durch " .. N(X) .. " und " .. N(Y) .. " ist die Parallele zu $g$ im Abstand $d$.", "The line through " .. N(X) .. " and " .. N(Y) .. " is the parallel to $g$ at distance $d$.", function()
    line(f, "euclid line", X, Y, 0.2, 0.2)
    f:segmentlabel(X, Y, f.text("h", "$h$"), A, "euclid label, euclid line label", "1.15")
    helper(f, X, E.side(dir(A, B) + 3 * pi / 4)) helper(f, Y, E.side(dir(A, B) + pi / 4))
  end)
  return list
end }

basic.segment = { points = { { "A", 0, 1.4 }, { "B", 2.6, 1.9 }, { "C", 0, 0 }, { "D", 3.8, 0 } }, steps = function(P, H, f, O)
  local A, B, S, T = P[1], P[2], P[3], P[4]
  local X = H("E")
  local list, add = stepper()
  add("Gegeben sind die Strecke " .. bar(A, B) .. " und ein Strahl von " .. N(S) .. " durch " .. N(T) .. ".", "Given are the segment " .. bar(A, B) .. " and a ray from " .. N(S) .. " through " .. N(T) .. ".", function()
    along(f, X, S, T, dist(A, B))
    f:segment("euclid given", A, B) dot(f, A, E.side(dir(B, A))) dot(f, B, E.side(dir(A, B)))
    line(f, "euclid side", S, T, 0, max(0.1, dist(A, B) / dist(S, T) - 0.8))
    f:points(nil, S, T) f:pointname(S, f.text, below(S, T)) f:pointname(T, f.text, below(S, T))
  end)
  add("Nimm die Länge von " .. bar(A, B) .. " in den Zirkel.", "Take the length of " .. bar(A, B) .. " with the compass.", function() compass(f, A, B, 14) end)
  add("Zeichne mit diesem Radius einen Kreisbogen um " .. N(S) .. ". Er schneidet den Strahl in " .. N(X) .. ", und " .. bar(S, X) .. " ist so lang wie " .. bar(A, B) .. ".",
    "Draw an arc with this radius around " .. N(S) .. ". It cuts the ray in " .. N(X) .. ", and " .. bar(S, X) .. " is as long as " .. bar(A, B) .. ".", function()
      compass(f, S, X, 14)
      f:segment("euclid given", S, X) dot(f, X, below(S, T))
    end)
  return list
end }

basic.angle = { points = { { "A", 2.8, 0 }, { "S", 0, 0 }, { "B", 2, 1.9 }, { "T", 3.9, 0 }, { "R", 6.9, 0 } }, steps = function(P, H, f, O)
  local A, S, B, T, R = P[1], P[2], P[3], P[4], P[5]
  local U, V, X, Y = H("U"), H("V"), H("X"), H("Y")
  local list, add = stepper()
  add("Gegeben sind der Winkel mit dem Scheitel " .. N(S) .. " und ein Strahl von " .. N(T) .. " aus.", "Given are the angle with vertex " .. N(S) .. " and a ray from " .. N(T) .. ".", function()
    if abs(cross(S, A, B)) < 1e-6 then fail("Die Schenkel liegen auf einer Geraden") end
    local r = radius(O, 0.55 * min(dist(S, A), dist(S, B)))
    along(f, U, S, A, r) along(f, V, S, B, r) along(f, X, T, R, r)
    f:lua(("%s = %s + (%s - %s) / (%s - %s) * (%s - %s)"):format(z(Y), z(T), z(V), z(S), z(U), z(S), z(X), z(T))) f:new(Y)
    f:segment("euclid side", S, A) f:segment("euclid side", S, B) f:segment("euclid side", T, R)
    dot(f, S, E.side(dir(A, S))) dot(f, T, E.side(dir(R, T)))
  end)
  local function arc(M, a, b)
    local ccw = cross(M, a, b) > 0
    f:tex("\\tkzDrawArc[euclid compass, delta=8](" .. M .. "," .. (ccw and a or b) .. ")(" .. (ccw and b or a) .. ")")
  end
  local function out(M, a, b) return E.side(dir(M, a) + (cross(M, a, b) > 0 and -1 or 1) * pi / 3) end
  add("Zeichne um " .. N(S) .. " einen Kreisbogen. Er schneidet die Schenkel in " .. N(U) .. " und " .. N(V) .. ".", "Draw an arc around " .. N(S) .. ". It cuts the sides of the angle in " .. N(U) .. " and " .. N(V) .. ".", function()
    arc(S, U, V) helper(f, U, out(S, U, V)) helper(f, V, out(S, V, U))
  end)
  add("Zeichne um " .. N(T) .. " einen Kreisbogen mit demselben Radius. Er schneidet den Strahl in " .. N(X) .. ".", "Draw an arc with the same radius around " .. N(T) .. ". It cuts the ray in " .. N(X) .. ".", function()
    arc(T, X, Y) helper(f, X, out(T, X, Y))
  end)
  add("Nimm den Abstand von " .. N(U) .. " und " .. N(V) .. " in den Zirkel und zeichne damit um " .. N(X) .. " einen Kreisbogen.", "Take the distance of " .. N(U) .. " and " .. N(V) .. " with the compass and draw an arc with it around " .. N(X) .. ".", function()
    compass(f, U, V, 16) compass(f, X, Y, 16)
  end)
  add("Die Bögen schneiden sich in " .. N(Y) .. ". Der Strahl von " .. N(T) .. " durch " .. N(Y) .. " ist der zweite Schenkel.", "The arcs meet in " .. N(Y) .. ". The ray from " .. N(T) .. " through " .. N(Y) .. " is the second side.", function()
    line(f, "euclid line", T, Y, 0, max(0.3, dist(S, B) / dist(S, V) - 1)) helper(f, Y, out(T, Y, X))
    for _, t in ipairs({ { U, S, V }, { X, T, Y } }) do
      f:angle(t[1], t[2], t[3], { fill = "euclid given angle", right = false, size = 0.55 * dist(S, U), text = f.text("alpha", "$\\alpha$") })
    end
  end)
  return list
end }

basic.sixty = { points = { { "A", 0, 0 }, { "B", 3, 0 } }, steps = function(P, H, f)
  local A, B = P[1], P[2]
  local X = H("C")
  local list, add = stepper()
  add("Zeichne die Strecke " .. bar(A, B) .. ".", "Draw the segment " .. bar(A, B) .. ".", function()
    f:lua(("%s = %s + point:polar_deg(1, 60) * (%s - %s)"):format(z(X), z(A), z(B), z(A))) f:new(X)
    f:segment("euclid side", A, B) dot(f, A, E.side(dir(X, A))) dot(f, B, E.side(dir(X, B)))
  end)
  add("Zeichne um " .. N(A) .. " den Kreisbogen durch " .. N(B) .. ".", "Draw the arc around " .. N(A) .. " through " .. N(B) .. ".", function()
    f:tex("\\tkzDrawArc[euclid compass, delta=10](" .. A .. "," .. B .. ")(" .. X .. ")") end)
  add("Zeichne um " .. N(B) .. " den Kreisbogen durch " .. N(A) .. ".", "Draw the arc around " .. N(B) .. " through " .. N(A) .. ".", function()
    f:tex("\\tkzDrawArc[euclid compass, delta=10](" .. B .. "," .. X .. ")(" .. A .. ")") end)
  add("Die Bögen schneiden sich in " .. N(X) .. ". Das Dreieck ist gleichseitig, jeder Winkel misst $60^\\circ$.", "The arcs meet in " .. N(X) .. ". The triangle is equilateral, each angle measures $60^\\circ$.", function()
    f:segment("euclid line", A, X) f:segment("euclid line", B, X) dot(f, X, E.side(dir(A, B) + pi / 2))
    f:angle(B, A, X, { fill = "euclid given angle", text = f.text("alpha", "$60^\\circ$") })
  end)
  return list
end }

basic.center = { points = { { "A", -1.7, 1 }, { "B", -0.6, -1.8 }, { "C", 1.8, 0.4 } }, steps = function(P, H, f)
  local M = H("M")
  local list, add = stepper()
  add("Gegeben ist ein Kreis, dessen Mittelpunkt unbekannt ist.", "Given is a circle with unknown centre.", function()
    if abs(cross(P[1], P[2], P[3])) < 1e-6 then fail("Die drei Punkte liegen auf einer Geraden") end
    f:lua(z(M) .. " = " .. f:triangle(P[1], P[2], P[3]) .. ".circumcenter") f:new(M)
    f:tex("\\tkzDrawCircle[euclid circle](" .. M .. "," .. P[1] .. ")")
  end)
  add("Zeichne zwei Sehnen " .. bar(P[1], P[2]) .. " und " .. bar(P[2], P[3]) .. ".", "Draw two chords " .. bar(P[1], P[2]) .. " and " .. bar(P[2], P[3]) .. ".", function()
    f:segment("euclid side", P[1], P[2]) f:segment("euclid side", P[2], P[3])
    for i = 1, 3 do dot(f, P[i], E.side(dir(M, P[i]))) end
  end)
  for i = 1, 2 do
    local A, B = P[i], P[i + 1]
    add("Konstruiere die Mittelsenkrechte von " .. bar(A, B) .. ".", "Construct the perpendicular bisector of " .. bar(A, B) .. ".", function()
      local X, Y, F = H("U_" .. i), H("V_" .. i), H("F_" .. i)
      f:lua(z(F) .. " = " .. f:line(A, B) .. ":midpoint()")
      for s, n in pairs({ [1] = X, [-1] = Y }) do f:lua(("%s = %s + %s * point:new(0, 1) * (%s - %s)"):format(z(n), z(F), number(0.42 * s), z(B), z(A))) end
      f:new(F, X, Y)
      for _, c in ipairs({ A, B }) do compass(f, c, X) compass(f, c, Y) end
      -- Linie durch beide Schnittpunkte bis hinter den Mittelpunkt
      local far = dist(X, M) < dist(Y, M) and X or Y
      local near = far == X and Y or X
      local t = dist(near, M) / dist(near, far)
      line(f, "euclid line", near, far, 0.1, max(0.1, t - 0.8))
      f:angle(B, F, M)
    end)
  end
  add("Die beiden Geraden schneiden sich im Mittelpunkt " .. N(M) .. ".", "The two lines meet in the centre " .. N(M) .. ".", function() dot(f, M, "right") end)
  return list
end }

local function kinds() local t = {} for k in pairs(basic) do t[#t + 1] = k end table.sort(t) return table.concat(t, ", ") end
local function basicsteps(kind, O, q, f)
  local b = basic[kind] or fail("Konstruktion " .. kind .. " unbekannt; moeglich sind " .. kinds())
  local P = given(O.points) and E.names(O.points) or {}
  if #P == 0 then for i, p in ipairs(b.points) do P[i] = p[1] end end
  if #P ~= #b.points then fail("points: " .. #b.points .. " Namen erwartet, zum Beispiel {" .. b.points[1][1] .. "," .. b.points[2][1] .. "}") end
  local used = {}
  for _, p in ipairs(P) do used[p] = true end
  local function H(n) return used[n] and n .. (n:find("_") and "1" or "_1") or n end
  return b.steps(P, H, f, O, q), P, b
end
local basickeys = "points;radius;distance;at"
C.basicconstruction = { raw = true, known = D.set(basickeys), run = function(f, arg, O)
  local list, P, b = basicsteps(trim(arg), O, f.q, f)
  if not E.present(P) then
    for i, p in ipairs(b.points) do f:lua(("%s = %s + point:new(%s, %s)"):format(z(P[i]), E.origin(O), number(p[2]), number(p[3]))) end
  end
  f:new(table.unpack(P))
  f.text = E.labeller(O)
  run(f, list)
end }

--------------------------------------------------------------------------------
-- Vierecke aus Angaben
--------------------------------------------------------------------------------
local sides, greek = { "a", "b", "c", "d" }, { "alpha", "beta", "gamma", "delta" }
local ends = { a = { 1, 2 }, b = { 2, 3 }, c = { 3, 4 }, d = { 4, 1 }, e = { 1, 3 }, f = { 2, 4 } }
local lengths = { "a", "b", "c", "d", "e", "f" }
local function edge(i, j) if i > j then i, j = j, i end return ({ [12] = "a", [23] = "b", [34] = "c", [14] = "d", [13] = "e", [24] = "f" })[10 * i + j] end
local function nxt(i) return i % 4 + 1 end
local function prv(i) return (i + 2) % 4 + 1 end
local quadkeys = "kind;a;b;c;d;e;f;alpha;beta;gamma;delta;at;rotate;solution"

-- Groessen, die gleich sind oder sich ergaenzen, je Art
local laws = {
  general = {},
  square = { same = { { "a", "b", "c", "d" }, { "e", "f" } }, right = true },
  rectangle = { same = { { "a", "c" }, { "b", "d" }, { "e", "f" } }, right = true },
  rhombus = { same = { { "a", "b", "c", "d" }, { "alpha", "gamma" }, { "beta", "delta" } }, supp = { { "alpha", "beta" } } },
  parallelogram = { same = { { "a", "c" }, { "b", "d" }, { "alpha", "gamma" }, { "beta", "delta" } }, supp = { { "alpha", "beta" } } },
  kite = { same = { { "a", "d" }, { "b", "c" }, { "beta", "delta" } } },
  trapezoid = { supp = { { "alpha", "delta" }, { "beta", "gamma" } }, par = true },
  isosceles = { same = { { "b", "d" }, { "alpha", "beta" }, { "gamma", "delta" }, { "e", "f" } }, supp = { { "alpha", "delta" }, { "beta", "gamma" } }, par = true },
}
-- Angaben lesen: v = Werte, w = Umweg (0 gegeben, 1 abgeleitet), own = selbst angegeben
local function read(O)
  local kind = given(O.kind) or "general"
  local law = laws[kind] or fail("kind: square, rectangle, rhombus, parallelogram, kite, trapezoid, isosceles oder general, nicht " .. kind)
  local v, w, own, n = {}, {}, {}, 0
  for _, k in ipairs(lengths) do
    if O[k] ~= nil then v[k] = num(O[k]) or fail(k .. ": Zahl erwartet") if v[k] <= 0 then fail(k .. " muss positiv sein") end end
  end
  for _, k in ipairs(greek) do
    if O[k] ~= nil then v[k] = num(O[k]) or fail(k .. ": Zahl erwartet") if v[k] <= 0 or v[k] >= 360 then fail(k .. " muss zwischen 0 und 360 Grad liegen") end end
  end
  for k in pairs(v) do w[k], own[k], n = 0, true, n + 1 end
  if n == 0 then return nil end
  local function put(k, x, c)
    if v[k] then if abs(v[k] - x) > 1e-6 then fail("Die Angaben widersprechen sich bei " .. k) end
    else v[k], w[k] = x, c return true end
  end
  if law.right then for _, k in ipairs(greek) do put(k, 90, 0) end end
  local again = true
  while again do
    again = false
    for _, g in ipairs(law.same or {}) do
      local x for _, k in ipairs(g) do x = x or v[k] end
      if x then for _, k in ipairs(g) do again = put(k, x, ends[k] and 0 or 1) or again end end
    end
    for _, g in ipairs(law.supp or {}) do
      for i = 1, 2 do if v[g[i]] then again = put(g[3 - i], 180 - v[g[i]], 2) or again end end
    end
  end
  local sum, miss = 0, nil
  local c = 0
  for _, k in ipairs(greek) do if v[k] then sum, c = sum + v[k], c + 1 else miss = k end end
  if c == 3 then if sum >= 360 then fail("Keine Loesung: die Winkel sind zusammen zu gross") end put(miss, 360 - sum, 1) end
  if c == 4 and abs(sum - 360) > 1e-6 then fail("Keine Loesung: die Winkelsumme im Viereck ist 360 Grad") end
  if kind == "general" and n ~= 5 then fail("Ein allgemeines Viereck braucht genau fuenf Angaben, hier sind es " .. n) end
  return { kind = kind, law = law, v = v, w = w, own = own, n = n }
end

local function polar(p, r, t) return { p[1] + r * math.cos(rad(t)), p[2] + r * math.sin(rad(t)) } end
local function away(p, q) return sqrt((p[1] - q[1]) ^ 2 + (p[2] - q[2]) ^ 2) end
local function heading(p, q) return deg(math.atan(q[2] - p[2], q[1] - p[1])) end
-- Schnitt zweier Ortslinien { c = Mittelpunkt/Anfang, r = Radius } oder { c =, t = Richtung, both = Gerade }
local function meet(l, m)
  local out = {}
  if l.t and not m.t then l, m = m, l end
  if not l.t and not m.t then
    local d = away(l.c, m.c)
    if d < 1e-9 then return out end
    local x = (d * d + l.r ^ 2 - m.r ^ 2) / (2 * d)
    local h = l.r ^ 2 - x * x
    if h < -1e-9 then return out end
    h = sqrt(max(0, h))
    local t = heading(l.c, m.c)
    local p = polar(l.c, x, t)
    out[1] = polar(p, h, t + 90)
    if h > 1e-7 then out[2] = polar(p, h, t - 90) end
  elseif not l.t then
    -- Kreis l und Strahl m
    local t = rad(m.t)
    local ux, uy = m.c[1] - l.c[1], m.c[2] - l.c[2]
    local b = ux * math.cos(t) + uy * math.sin(t)
    local q = b * b - (ux * ux + uy * uy - l.r ^ 2)
    if q < -1e-9 then return out end
    q = sqrt(max(0, q))
    for _, s in ipairs(q > 1e-7 and { -b + q, -b - q } or { -b }) do if m.both or s > 1e-7 then out[#out + 1] = polar(m.c, s, m.t) end end
  else
    local a, b = rad(l.t), rad(m.t)
    local det = math.cos(a) * math.sin(b) - math.sin(a) * math.cos(b)
    if abs(det) < 1e-9 then return out end
    local dx, dy = m.c[1] - l.c[1], m.c[2] - l.c[2]
    local s = (dx * math.sin(b) - dy * math.cos(b)) / det
    local u = (dx * math.sin(a) - dy * math.cos(a)) / det
    if (l.both or s > 1e-7) and (m.both or u > 1e-7) then out[1] = polar(l.c, s, l.t) end
  end
  return out
end
-- Ortslinien der Ecke X bei bekannten Ecken p: { at = Ecke, r | t, what = Groesse, w = Umweg }
local function loci(G, p, X)
  local L = {}
  for U = 1, 4 do if U ~= X and p[U] then
    local k = edge(U, X)
    if G.v[k] then L[#L + 1] = { at = U, c = p[U], r = G.v[k], what = k, w = G.w[k] } end
    local a = G.v[greek[U]]
    local Y = X == prv(U) and nxt(U) or X == nxt(U) and prv(U)
    if a and Y and p[Y] and not (G.law.par and G.w[greek[U]] > 0 and not (G.kind == "isosceles" and U < 3)) then
      L[#L + 1] = { at = U, c = p[U], t = heading(p[U], p[Y]) + (X == prv(U) and a or -a), what = greek[U], other = Y, w = G.w[greek[U]] }
    end
    if G.law.par and p[1] and p[2] and U > 2 and X > 2 then
      L[#L + 1] = { at = U, c = p[U], t = heading(p[1], p[2]) + (X == 3 and 0 or 180), what = "par", w = 0.5 }
    end
  end end
  table.sort(L, function(x, y) if x.w ~= y.w then return x.w < y.w end if x.at ~= y.at then return x.at < y.at end return (x.t and 0 or 1) < (y.t and 0 or 1) end)
  return L
end
-- alle Vierecke zu den Angaben; plan = Reihenfolge der Ecken mit den benutzten Ortslinien
local function area(p) local s = 0 for i = 1, 4 do local a, b = p[i], p[nxt(i)] s = s + a[1] * b[2] - a[2] * b[1] end return s / 2 end
local function turn(p, i) local a, b, c = p[prv(i)], p[i], p[nxt(i)] return (b[1] - a[1]) * (c[2] - b[2]) - (b[2] - a[2]) * (c[1] - b[1]) end
local function fits(G, p)
  if area(p) < 1e-6 then return false end
  local concave = 0
  for i = 1, 4 do local t = turn(p, i) if abs(t) < 1e-6 then return false end if t < 0 then concave = concave + 1 end end
  if concave > 1 then return false end
  for k, x in pairs(G.v) do
    if ends[k] then if abs(away(p[ends[k][1]], p[ends[k][2]]) - x) > 1e-5 then return false end end
    for i = 1, 4 do if k == greek[i] and abs((heading(p[i], p[prv(i)]) - heading(p[i], p[nxt(i)]) - x + 180) % 360 - 180) > 1e-4 then return false end end
  end
  if G.law.par and abs((heading(p[1], p[2]) - heading(p[4], p[3]) + 180) % 360 - 180) > 1e-4 then return false end
  return true, concave == 0
end
local function solve(G)
  local tried = false
  for _, k in ipairs(lengths) do if G.v[k] then
    local i, j = ends[k][1], ends[k][2]
    if k == "d" then i, j = 1, 4 end
    local good, bent = {}, {}
    local function grow(p, plan)
      local best
      for _, X in ipairs({ 4, 3, 2, 1 }) do if not p[X] then
        local L = loci(G, p, X)
        if #L >= 2 then
          local w = L[1].w + L[2].w
          if not best or w < best.w - 1e-9 then best = { w = w, X = X, l = L[1], m = L[2] } end
        end
      end end
      if not best then
        for X = 1, 4 do if not p[X] then return end end
        tried = true
        local ok, convex = fits(G, p)
        if ok then table.insert(convex and good or bent, { p = p, plan = plan }) end
        return
      end
      local list = meet(best.l, best.m)
      if #list == 0 then tried = true end
      for _, x in ipairs(list) do
        local p2, plan2 = {}, {}
        for n = 1, 4 do p2[n] = p[n] end
        p2[best.X] = x
        for n, s in ipairs(plan) do plan2[n] = s end
        plan2[#plan2 + 1] = best
        grow(p2, plan2)
      end
    end
    local p = {}
    p[i], p[j] = { 0, 0 }, { G.v[k], 0 }
    grow(p, {})
    if #good + #bent > 0 then
      for _, s in ipairs(#good > 0 and good or bent) do s.start = { k, i, j } end
      return #good > 0 and good or bent
    end
  end end
  return nil, tried
end
-- besondere Wege: Diagonalen, die sich halbieren, und die verschobene Seite im Trapez
local function special(G)
  local v = G.v
  if G.kind == "square" or G.kind == "rhombus" then
    if v.e and v.f then
      local e, h = v.e / 2, v.f / 2
      return { { p = { { -e, 0 }, { 0, -h }, { e, 0 }, { 0, h } }, way = "cross", flat = true } }
    end
  elseif (G.kind == "parallelogram" or G.kind == "rectangle") and v.e and v.f and (v.a or v.b) then
    local k = v.a and "a" or "b"
    local s, e, h = v[k], v.e / 2, v.f / 2
    local x = meet({ c = { 0, 0 }, r = k == "a" and e or h }, { c = { s, 0 }, r = k == "a" and h or e })
    if #x < 2 then fail("Keine Loesung zu diesen Angaben") end
    local M = x[1]
    local function back(p) return { 2 * M[1] - p[1], 2 * M[2] - p[2] } end
    local A, B = { 0, 0 }, { s, 0 }
    return { { p = k == "a" and { A, B, back(A), back(B) } or { back(B), A, B, back(A) }, way = "half", k = k, M = M } }
  elseif G.law.par and v.a and v.c and abs(v.a - v.c) > 1e-6 then
    -- E auf AB mit AE = a - c; das Dreieck AED hat die Seiten d und b
    local g = v.a - v.c
    local X = { g, 0 }
    local L = {}
    if v.d then L[#L + 1] = { c = { 0, 0 }, r = v.d, what = "d", at = 1 } end
    if v.b then L[#L + 1] = { c = X, r = v.b, what = "b", at = 5 } end
    if v.alpha then L[#L + 1] = { c = { 0, 0 }, t = v.alpha, what = "alpha", at = 1, other = 2 } end
    if v.beta then L[#L + 1] = { c = X, t = 180 - v.beta, what = "beta", at = 5, other = 1 } end
    if #L < 2 then return nil end
    if g < 0 then fail("Die Grundseite a muss laenger sein als c") end
    local out = {}
    for _, d in ipairs(meet(L[1], L[2])) do
      local p = { { 0, 0 }, { v.a, 0 }, { d[1] + v.c, d[2] }, d }
      if fits(G, p) then out[#out + 1] = { p = p, way = "shift", E = X, l = L[1], m = L[2] } end
    end
    if #out == 0 then fail("Keine Loesung zu diesen Angaben") end
    return out
  end
end

-- Schritte; f = nil: nur Text
local function quadsteps(P, O, q, f)
  local G = read(O)
  if not G then
    O.a, O.b, O.d, O.alpha, O.beta = "4.5", "3", "2.6", "75", "65"
    if given(O.kind) and O.kind ~= "general" then
      for _, k in ipairs({ "a", "b", "d", "alpha", "beta" }) do O[k] = nil end
      for k, x in pairs(({ square = { a = "3" }, rectangle = { a = "4", b = "2.4" }, rhombus = { a = "3", alpha = "65" },
        parallelogram = { a = "4", b = "2.5", alpha = "60" }, kite = { a = "2.2", b = "3.4", e = "4.4" },
        trapezoid = { a = "4.6", c = "2.4", b = "2.2", d = "2.6" }, isosceles = { a = "4.6", c = "2.4", b = "2.4" } })[O.kind] or {}) do O[k] = x end
    end
    G = read(O)
  end
  local list_, tried = solve(G)
  local sol = list_ or special(G)
  if not sol then fail(tried and "Keine Loesung zu diesen Angaben" or "Aus diesen Angaben laesst sich das Viereck nicht Schritt fuer Schritt konstruieren") end
  local s = sol[num(O.solution, 1)] or fail("Es gibt nur " .. #sol .. " Loesung" .. (#sol > 1 and "en" or ""))
  -- in Lage bringen: AB waagerecht (oder AC, wenn mit den Diagonalen begonnen wird)
  local p = s.p
  local at = given(O.at) and K.splittop(O.at:match("^%((.*)%)$") or O.at) or {}
  local x0, y0, w = num(at[1], 0), num(at[2], 0), num(O.rotate, 0) - (s.flat and 0 or heading(p[1], p[2]))
  local function move(a) local r, t = away(p[1], a), heading(p[1], a) return polar({ x0, y0 }, r, t + w) end
  local Z = { move(p[1]), move(p[2]), move(p[3]), move(p[4]), s.E and move(s.E), s.M and move(s.M) }
  local text = f and E.labeller(O)
  local X, M = "E", "M"
  for _, n in ipairs(P) do if n == X then X = "E_1" end if n == M then M = "M_1" end end
  local V = { P[1], P[2], P[3], P[4], X, M }
  local function len(k) return E.equals("$" .. k .. "$", E.length(q, G.v[k])) end
  local function ang(k) return E.equals("$\\" .. k .. "$", E.degrees(q, G.v[k])) end
  local function shown(k) -- Text im Bild
    local base = ends[k] and "$" .. k .. "$" or "$\\" .. k .. "$"
    if q.values and G.own[k] then base = ends[k] and len(k) or ang(k) end
    return text(k, base)
  end
  local list, add = stepper()
  local done = {}
  -- Ecken berechnen: Dreieck ueber zwei Kreisen, sonst Abstand und Richtung
  local function set(n, from) f:lua(("%s = %s + point:polar_deg(%s, %s)"):format(z(V[n]), z(V[from]), number(away(Z[from], Z[n])), number(heading(Z[from], Z[n])))) f:new(V[n]) end
  local function first(n) f:lua(("%s = point:new(%s, %s)"):format(z(V[n]), number(Z[n][1]), number(Z[n][2]))) f:new(V[n]) end
  local function apex(n, l, m)
    if l.r and m.r then
      -- s_s waehlt die Seite nicht verlaesslich: erst probieren, notfalls "swap"
      local L = f:line(V[l.at], V[m.at])
      local code = ("%s:s_s(%s, %s%%s).pc"):format(L, number(l.r), number(m.r))
      local x = load("return " .. code:format(""), "s_s", "t", E.scene().env)()
      f:lua(z(V[n]) .. " = " .. code:format(away({ x.re, x.im }, Z[n]) > 1e-4 and ', "swap"' or "")) f:new(V[n])
    else set(n, l.at) end
  end
  local mid = { (Z[1][1] + Z[2][1] + Z[3][1] + Z[4][1]) / 4, (Z[1][2] + Z[2][2] + Z[3][2] + Z[4][2]) / 4 }
  local function where(n) return E.side(rad(heading(mid, Z[n]))) end
  local function name(n, w_) f:pointname(V[n], text, w_ or where(n)) end
  local function label(k)
    if done[k] then return end
    done[k] = true
    local i, j = ends[k][1], ends[k][2]
    local far = nxt(j) == i and nxt(i) or prv(i)
    if k == "e" then far = 2 elseif k == "f" then far = 1 end
    f:segmentlabel(V[i], V[j], shown(k), V[far], nil, (k == "e" or k == "f") and "0.65" or s.way == "shift" and k == "a" and "0.8" or nil)
  end
  local function base(k, i, j)
    local de = i > j and { V[j], V[i] } or { V[i], V[j] }
    add("Zeichne die Strecke " .. bar(de[1], de[2]) .. " mit der Länge " .. len(k) .. ".", "Draw the segment " .. bar(de[1], de[2]) .. " of length " .. len(k) .. ".", function()
      f:segment("euclid given", V[i], V[j]) f:points(nil, V[i], V[j]) name(i) name(j)
      label(k)
    end)
  end
  local function locus(l, n, why)
    local U = V[l.at]
    if l.r then
      add("Zeichne um " .. N(U) .. " einen Kreisbogen mit dem Radius " .. len(l.what) .. (why and why[1] or "") .. ".", "Draw an arc around " .. N(U) .. " with radius " .. len(l.what) .. (why and why[2] or "") .. ".",
        function() compass(f, U, V[n], 14) end)
    elseif l.what == "par" then
      add("Zeichne durch " .. N(U) .. " die Parallele zu " .. bar(V[1], V[2]) .. ".", "Draw the parallel to " .. bar(V[1], V[2]) .. " through " .. N(U) .. ".",
        function() line(f, "euclid helper", U, V[n], 0.2, 0.25) end)
    else
      add("Trage in " .. N(U) .. " den Winkel " .. ang(l.what) .. (why and why[1] or "") .. " an.", "Construct the angle " .. ang(l.what) .. (why and why[2] or "") .. " at " .. N(U) .. ".", function()
        line(f, "euclid helper", U, V[n], 0, 0.25)
        f:angle(V[l.other], U, V[n], { text = (G.own[l.what] or G.v[l.what] ~= 90) and shown(l.what) or nil, style = "euclid angle, euclid given", fill = "euclid given angle" })
      end)
    end
  end
  local function corner(n, l, m)
    local de = l.r and m.r and "Die Bögen schneiden sich in " or not l.r and not m.r and "Die Linien schneiden sich in " or l.at == m.at and "Der Bogen schneidet den Schenkel in " or "Bogen und Linie schneiden sich in "
    local en = l.r and m.r and "The arcs meet in " or not l.r and not m.r and "The lines meet in " or l.at == m.at and "The arc cuts the side of the angle in " or "Arc and line meet in "
    return de .. N(V[n]) .. ".", en .. N(V[n]) .. ".", function() f:points(nil, V[n]) name(n) end
  end
  local function close(de, en, draw)
    add((de and de .. " " or "") .. "Verbinde die Ecken zum Viereck.", (en and en .. " " or "") .. "Join the vertices.", function()
      if draw then draw() end
      for _, k in ipairs({ "e", "f" }) do if G.own[k] and not s.way then f:segment("euclid given", V[ends[k][1]], V[ends[k][2]]) label(k) end end
      f:tex("\\tkzDrawPolygon" .. opt("euclid side", O.rest) .. "(" .. table.concat(P, ",") .. ")")
      for _, k in ipairs(sides) do label(k) end
      f:points(nil, table.unpack(P))
    end)
  end

  if not s.way then
    local k, i, j = table.unpack(s.start)
    base(k, i, j)
    local draw1 = list[1].draw
    list[1].draw = function()
      if i == 1 then first(1) set(j, 1) else first(i) set(j, i) end
      for _, b in ipairs(s.plan) do apex(b.X, b.l, b.m) end
      draw1()
    end
    for n, b in ipairs(s.plan) do
      locus(b.l, b.X) locus(b.m, b.X)
      local de, en, draw = corner(b.X, b.l, b.m)
      if n < #s.plan then add(de, en, draw) else close(de, en, draw) end
    end
  elseif s.way == "cross" then
    add("Zeichne die Diagonale " .. bar(V[1], V[3]) .. " mit der Länge " .. len("e") .. ".", "Draw the diagonal " .. bar(V[1], V[3]) .. " of length " .. len("e") .. ".", function()
      first(1) set(3, 1)
      f:lua(z(M) .. " = " .. f:line(V[1], V[3]) .. ":midpoint()") f:new(M)
      for t, n in pairs({ [1] = 4, [-1] = 2 }) do
        f:lua(("%s = %s + %s * point:new(0, 1) * (%s - %s)"):format(z(V[n]), z(M), number(t * G.v.f / 2 / G.v.e), z(V[3]), z(V[1]))) f:new(V[n])
      end
      f:segment("euclid given", V[1], V[3]) f:points(nil, V[1], V[3]) name(1) name(3) label("e")
    end)
    add("Konstruiere ihre Mittelsenkrechte. Sie schneidet die Diagonale in " .. N(M) .. ".", "Construct its perpendicular bisector. It cuts the diagonal in " .. N(M) .. ".", function()
      line(f, "euclid helper", V[2], V[4], 0.15, 0.15) f:angle(V[3], M, V[4]) f:points(nil, M) f:pointname(M, text, "below right")
    end)
    add("Zeichne um " .. N(M) .. " einen Kreis mit dem Radius $\\frac12 f=" .. E.length(q, G.v.f / 2) .. "$. Er schneidet die Mittelsenkrechte in " .. N(V[2]) .. " und " .. N(V[4]) .. ".",
      "Draw a circle around " .. N(M) .. " with radius $\\frac12 f=" .. E.length(q, G.v.f / 2) .. "$. It cuts the perpendicular bisector in " .. N(V[2]) .. " and " .. N(V[4]) .. ".", function()
        compass(f, M, V[2], 14) compass(f, M, V[4], 14) f:points(nil, V[2], V[4]) name(2) name(4)
      end)
    close()
  elseif s.way == "half" then
    local i, j = ends[s.k][1], ends[s.k][2]
    base(s.k, i, j)
    local draw1 = list[1].draw
    list[1].draw = function()
      first(i) set(j, i) set(6, i)
      for _, n in ipairs({ i, j }) do local o = (n + 1) % 4 + 1 f:lua(("%s = 2 * %s - %s"):format(z(V[o]), z(M), z(V[n]))) f:new(V[o]) end
      draw1()
    end
    for _, n in ipairs({ i, j }) do
      local d = n % 2 == 1 and "e" or "f"
      add("Zeichne um " .. N(V[n]) .. " einen Kreisbogen mit dem Radius $\\frac12 " .. d .. "=" .. E.length(q, G.v[d] / 2) .. "$.", "Draw an arc around " .. N(V[n]) .. " with radius $\\frac12 " .. d .. "=" .. E.length(q, G.v[d] / 2) .. "$.",
        function() compass(f, V[n], M, 16) end)
    end
    add("Die Bögen schneiden sich in " .. N(M) .. ", dort halbieren sich die Diagonalen.", "The arcs meet in " .. N(M) .. ", where the diagonals bisect each other.", function() f:points(nil, M) f:pointname(M, text, "above") end)
    local o1, o2 = (i + 1) % 4 + 1, (j + 1) % 4 + 1
    close("Verlängere die Strecken über " .. N(M) .. " hinaus auf das Doppelte bis " .. N(V[o1]) .. " und " .. N(V[o2]) .. ".", "Double the segments beyond " .. N(M) .. " to " .. N(V[o1]) .. " and " .. N(V[o2]) .. ".", function()
      f:segment("euclid helper", V[i], V[o1]) f:segment("euclid helper", V[j], V[o2])
      f:points(nil, V[o1], V[o2]) name(o1) name(o2)
      label("e") label("f")
    end)
  else -- shift
    base("a", 1, 2)
    local draw1 = list[1].draw
    list[1].draw = function()
      first(1) set(2, 1)
      set(5, 1) apex(4, s.l, s.m)
      f:lua(("%s = %s + %s - %s"):format(z(V[3]), z(V[4]), z(V[2]), z(X))) f:new(V[3])
      draw1()
    end
    add("Trage auf " .. bar(V[1], V[2]) .. " von " .. N(V[1]) .. " aus die Länge $a-c=" .. E.length(q, G.v.a - G.v.c) .. "$ ab. So entsteht " .. N(X) .. ".", "Mark the length $a-c=" .. E.length(q, G.v.a - G.v.c) .. "$ on " .. bar(V[1], V[2]) .. " from " .. N(V[1]) .. ". This gives " .. N(X) .. ".", function()
      compass(f, V[1], X, 14) f:points("euclid helper point", X) f:pointname(X, text, "below")
    end)
    -- der verschobene Schenkel ED ist parallel zu BC
    for _, l in ipairs({ s.l, s.m }) do
      locus(l, 4, l.at == 5 and { l.r and ", denn " .. bar(X, V[4]) .. " ist die verschobene Seite " .. bar(V[2], V[3]) or "", l.r and ", as " .. bar(X, V[4]) .. " is the side " .. bar(V[2], V[3]) .. " moved" or "" } or nil)
    end
    local de, en, draw = corner(4, s.l, s.m)
    add(de, en, function() draw() f:segment("euclid helper", X, V[4]) end)
    locus({ at = 4, what = "par", t = 0 }, 3)
    locus({ at = 4, what = "c", r = G.v.c }, 3)
    close(corner(3, { r = 1, at = 4 }, { t = 0, at = 5 }))
  end
  return list
end
C.constructquadrilateral = { args = 4, free = true, known = D.set(quadkeys), run = function(f, P, O) run(f, quadsteps(P, O, f.q, f)) end }

-- \euclidDescription: Text zu Grundkonstruktionen und Vierecken
E.describers[4] = { keys = quadkeys, run = function(q, P, O) return quadsteps(P, O, q) end }
E.describers.kind = { keys = basickeys, run = function(q, kind, O) return (basicsteps(kind, O, q)) end }

--------------------------------------------------------------------------------
-- Kongruenz
--------------------------------------------------------------------------------
C.congruent = { args = 3, free = true, known = D.set(E.trianglekeys .. ";factor;turn;flip;gap;theorem;image;statement;counterexample"), run = function(f, P, O)
  local case = given(O.theorem) or "sss"
  if not ({ sss = 1, sas = 1, asa = 1, saa = 1, ssa = 1, aaa = 1 })[case] then fail("theorem: sss, sas, asa, saa, ssa oder aaa, nicht " .. case) end
  E.twotriangles(f, P, O, { congruent = true, case = case, factor = case == "aaa" and num(O.factor, 1.4) or 1 })
end }

-- Namen aus points={...} fuer die Suche nach vorhandenen Punkten
function E.pointsof(opts)
  local v = given(K.parse(opts).map.points)
  if v then tex.sprint(-2, (K.stripbraces(v))) end
end
