-- hhgym-euclid-core.lua -- Befehle des Kerns: Dreiecke, Konstruktionen, Linien, Winkel
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
local E = require("hhgym-euclid")
local K = require("hhgym-base")
local D = require("hhgym-base-draw")
local F, key, suffix, number, short, opt = E.F, E.key, E.suffix, E.number, E.short, E.opt
local dist, dir, cross, angle = E.dist, E.dir, E.cross, E.angle
local num, trim = D.reader("hhgym-euclid").num, K.trim
local rad, deg, abs, min, max = math.rad, math.deg, math.abs, math.min, math.max
local C = E.commands
local function z(n) return "z." .. key(n) end
local function fail(s) error(s, 0) end

--------------------------------------------------------------------------------
-- Teile, die auch die Bibliotheken benutzen
--------------------------------------------------------------------------------
-- Text unter die Figur; list = Punkte, die ihre Groesse bestimmen
function E.below(f, O, list, lines, room)
  if not K.bool(O.statement, false) then return end      -- nur auf Wunsch
  local x1, x2, y = math.huge, -math.huge, math.huge
  for _, n in ipairs(list) do
    local p = E.point(n)
    x1, x2, y = min(x1, p.re), max(x2, p.re), min(y, p.im)
  end
  f:tex(("\\node[euclid statement] at (%s,%s) {%s};"):format(short((x1 + x2) / 2, 3), short(y - (room or 0.5), 3), table.concat(lines, "\\\\")))
end
-- rechter Winkel XSY; tkz-euclide braucht die Schenkel gegen den Uhrzeigersinn
function E.square(f, X, S, Y, size)
  if E.cross(S, X, Y) < 0 then X, Y = Y, X end
  f:tex("\\tkzMarkRightAngle[german, euclid angle, size=" .. (size or 0.35) .. "](" .. X .. "," .. S .. "," .. Y .. ")")
end
function E.origin(O)
  local p = type(O.at) == "string" and K.splittop(O.at:match("^%((.*)%)$") or O.at) or { 0, 0 }
  return "point:new(" .. number(num(p[1], 0)) .. ", " .. number(num(p[2], 0)) .. ")"
end
-- "=0{,}5" oder "\approx 0{,}77"
function E.eq(q, x, d)
  d = d or q.digits
  return (abs(tonumber(short(x, d)) - x) < 1e-7 and "=" or "\\approx ") .. E.show(q, x, d)
end
function E.inner(s) return s:match("^%$(.*)%$$") or s end   -- $a$ -> a
function E.fill(f, style, ...) f:tex("\\tkzFillPolygon" .. opt(style) .. "(" .. table.concat({ ... }, ",") .. ")") end
function E.outline(f, style, ...) f:tex("\\tkzDrawPolygon" .. opt(style) .. "(" .. table.concat({ ... }, ",") .. ")") end
-- Kreis um M durch A
function E.circle(f, M, A, style, rest) f:tex("\\tkzDrawCircle" .. opt(style, rest) .. "(" .. M .. "," .. A .. ")") end
-- Gerade AB, um u und v cm verlaengert
function E.longline(f, style, A, B, u, v)
  local d = dist(A, B)
  f:tex(("\\tkzDrawLine%s(%s,%s)"):format(opt(style, ("add=%s and %s"):format(short(u / d, 3), short((v or u) / d, 3))), A, B))
end
-- gleich lange Strecken {A, B} mit dem Zeichen k markieren
function E.ticks(f, k, ...)
  local t = {}
  for _, s in ipairs({ ... }) do t[#t + 1] = s[1] .. "," .. s[2] end
  f:tex("\\tkzMarkSegments[euclid mark, mark=" .. k .. ", size=3pt](" .. table.concat(t, " ") .. ")")
end
function E.unit(q, n) return q.unit ~= "" and "\\,\\mathrm{" .. q.unit .. "}" .. (n or "") or "" end
function E.over(A, B) return "\\overline{" .. E.mathname(A) .. E.mathname(B) .. "}" end   -- Strecke in Formeln
-- Punkt n = from + (x,y) in tkz-Schreibweise
function E.offset(f, n, from, x, y) f:lua(("%s = %s + point:new(%s, %s)"):format(z(n), from, number(x), number(y))) f:new(n) end
function E.positive(O, k, default)
  local x = num(O[k], default)
  if x <= 0 then fail(k .. " muss positiv sein") end
  return x
end
-- find={c,h} -> Menge
function E.findset(v)
  local s = {}
  if type(v) == "string" and K.bool(v, true) then for _, n in ipairs(K.splittop(K.stripbraces(v))) do s[trim(n)] = true end end
  return s
end
-- Text einer Groesse k: eigener Text oder $base$, dazu Zahlenwert, Fragezeichen oder Loesung
function E.quantity(f, text, find, k, base, val, show)
  local own = text(k, "$" .. base .. "$")
  if not own then return nil end
  if find[k] then return E.equals(own, f.q.solutions and "\\textcolor{red!75!black}{" .. val .. "}" or "{?}") end
  if show == nil then show = f.q.values end
  return show and E.equals(own, val) or own
end
-- Text an UV auf der Seite des Punktes X; Text mit Zahl laeuft an der Strecke entlang
-- o.out: auf der anderen Seite, o.pos: Stelle zwischen U und V
function E.inside(f, U, V, t, X, long, o)
  if not t then return end
  o = o or {}
  local plain, place = E.take(t)
  local up = cross(U, V, X) > 0
  if o.out then up = not up end
  if not long then
    local p = o.pos
    if not up then U, V, p = V, U, p and 1 - p end
    f:segmentlabel(U, V, t, nil, nil, p and short(p))
    return
  end
  local p = o.pos
  if E.point(U).re > E.point(V).re + 1e-6 then U, V, up, p = V, U, not up, p and 1 - p end
  local gap = ""
  if place and (place.pos or place.dist) and (place.at or not place.side) then
    if place.pos then p = E.fraction(place, U, V) end
    if place.side then up = place.side:find("above") ~= nil or place.side == "left" end   -- der Text laeuft von links nach rechts
    if place.dist then
      if place.dist < 0 then up = not up end
      gap = "=" .. short(abs(place.dist), 3) .. "cm"
    end
    t = plain
  end
  f:tex(("\\path (%s) -- node%s {%s} (%s);"):format(U, opt("euclid label", "sloped", (up and "above" or "below") .. gap, p and "pos=" .. short(p)), t, V))
end
-- Bogen von J nach L ueber der Strecke JL, side = 1 links, -1 rechts; ohne Anfangspunkt
function E.halfarc(J, L, side)
  local w = deg(dir(J, L)) + 180
  return ("arc[start angle=%s, end angle=%s, radius=%s]"):format(short(w, 3), short(w - side * 180, 3), short(dist(J, L) / 2, 4))
end
-- Masspfeil im Abstand d neben AB (negativ: andere Seite)
function F:measure(A, B, d, text, style)
  local a = ("($(%s)!%scm!-90:(%s)$)"):format(A, short(d), B)
  local b = ("($(%s)!%scm!90:(%s)$)"):format(B, short(d), A)
  self:tex(("\\draw[euclid extension] (%s) -- %s (%s) -- %s;"):format(A, a, B, b))
  local where = ""
  local place
  text, place = E.take(text)
  if place and not place.all then
    local w = deg(dir(A, B)) + (d > 0 and -90 or 90)    -- vom Pfeil nach aussen
    if place.side and not place.at then where = (", shift={(%s:%scm)}"):format(E.bearings[place.side], short(place.dist or 0.3, 3))
    else
      if place.side then w = E.bearings[place.side] end
      if place.pos then where = ", pos=" .. short(E.fraction(place, A, B), 3) end
      if place.dist or place.side then where = where .. (", shift={(%s:%scm)}"):format(short(w, 3), short(place.dist or 0.3, 3)) end
    end
  end
  self:tex("\\draw" .. opt("euclid measure", style) .. " " .. a .. " -- " .. (text and "node[euclid measure label" .. where .. "] {" .. text .. "} " or "") .. b .. ";")
end

--------------------------------------------------------------------------------
-- Dreiecke aus Angaben
--------------------------------------------------------------------------------
local sides, angles = { "a", "b", "c" }, { "alpha", "beta", "gamma" }
local function acosd(x) return deg(math.acos(max(-1, min(1, x)))) end
local function fromsides(s)
  local a, b, c = s[1], s[2], s[3]
  if a + b <= c + 1e-9 or b + c <= a + 1e-9 or c + a <= b + 1e-9 then return nil end
  return { a, b, c, acosd((b * b + c * c - a * a) / (2 * b * c)), acosd((c * c + a * a - b * b) / (2 * c * a)),
    acosd((a * a + b * b - c * c) / (2 * a * b)) }
end
-- { a, b, c, alpha, beta, gamma } je Loesung, dazu Art und Rollen fuer die Konstruktion
local function solve(O)
  local s, w, given, ns, nw = {}, {}, {}, 0, 0
  for i = 1, 3 do
    s[i], w[i] = num(O[sides[i]]), num(O[angles[i]])
    if s[i] then
      ns = ns + 1 given[sides[i]] = true
      if s[i] <= 0 then fail("Die Seite " .. sides[i] .. " muss positiv sein") end
    end
    if w[i] then
      nw = nw + 1 given[angles[i]] = true
      if w[i] <= 0 or w[i] >= 180 then fail("Der Winkel " .. angles[i] .. " muss zwischen 0 und 180 Grad liegen") end
    end
  end
  if ns + nw == 0 then return nil end
  if ns + nw ~= 3 then fail("Ein Dreieck braucht genau drei Angaben, hier sind es " .. ns + nw) end
  if ns == 0 then fail("Drei Winkel legen nur die Form fest, eine Seite fehlt") end
  local function nxt(i) return i % 3 + 1 end
  if ns == 3 then
    local t = fromsides(s)
    if not t then fail("Keine Loesung: zwei Seiten sind zusammen nicht laenger als die dritte") end
    return { t }, "sss", given, {}
  end
  if nw == 2 then
    local sum = 0
    for i = 1, 3 do sum = sum + (w[i] or 0) end
    if sum >= 180 - 1e-9 then fail("Keine Loesung: die beiden Winkel haben zusammen mindestens 180 Grad") end
    local k
    for i = 1, 3 do if not w[i] then w[i] = 180 - sum end if s[i] then k = i end end
    local q = s[k] / math.sin(rad(w[k]))
    local t = {}
    for i = 1, 3 do t[i] = s[i] or q * math.sin(rad(w[i])) t[i + 3] = w[i] end
    return { t }, given[angles[k]] and "saa" or "asa", given, { side = k }
  end
  local v for i = 1, 3 do if w[i] then v = i end end
  local p, q = nxt(v), nxt(nxt(v))
  if not s[v] then -- SWS
    s[v] = math.sqrt(s[p] ^ 2 + s[q] ^ 2 - 2 * s[p] * s[q] * math.cos(rad(w[v])))
    return { fromsides(s) }, "sas", given, { angle = v }
  end
  -- SSW: Seite s[v] liegt dem Winkel gegenueber, s[m] liegt an, die dritte s[n] ist gesucht
  local m = s[p] and p or q
  local n = 6 - v - m
  local h, g = s[m] * math.sin(rad(w[v])), s[m] * math.cos(rad(w[v]))
  if s[v] < h - 1e-9 then
    fail("Keine Loesung: die Seite " .. sides[v] .. " ist zu kurz (mindestens " .. short(h, 3) .. ")")
  end
  local r = math.sqrt(max(0, s[v] ^ 2 - h * h))
  local list = {}
  for _, x in ipairs(r < 1e-6 and { g } or { g + r, g - r }) do
    if x > 1e-9 then
      s[n] = x
      local t = fromsides(s)
      if t then t[v + 3] = w[v] list[#list + 1] = t end
    end
  end
  if #list == 0 then fail("Keine Loesung zu diesen Angaben") end
  return list, "ssa", given, { angle = v, opposite = v, adjacent = m, free = n }
end
E.solve = solve

-- Lua-Zeilen fuer die Ecken; i = Nummer der Loesung
local function place(f, P, O, sol, kind, given, i)
  local t = sol[i]
  local A, B, X = P[1], P[2], P[3]
  local at = O.at
  local q = type(at) == "string" and K.splittop(at:match("^%((.*)%)$") or at) or { 0, 0 }
  f:lua(("%s = point:new(%s, %s)"):format(z(A), number(num(q[1], 0)), number(num(q[2], 0))))
  local w = num(O.rotate, 0)
  if w == 0 then f:lua(("%s = %s + point:new(%s, 0)"):format(z(B), z(A), number(t[3])))
  else f:lua(("%s = %s + point:polar_deg(%s, %s)"):format(z(B), z(A), number(t[3]), number(w))) end
  local L = f:line(A, B)
  local call
  if kind == "sas" and given.alpha then call = ("sa_(%s, math.rad(%s))"):format(number(t[2]), number(t[4]))
  elseif kind == "sas" and given.beta then call = ("_as(%s, math.rad(%s))"):format(number(t[1]), number(t[5]))
  elseif kind == "asa" or kind == "saa" then
    call = ("two_angles(math.rad(%s), math.rad(%s))"):format(number(t[4]), number(t[5]))
  else call = ("s_s(%s, %s)"):format(number(t[2]), number(t[1])) end
  local T = f:object("T", key(suffix(A, B, X)), L .. ":" .. call)
  if K.bool(O.mirror, false) then f:lua(z(X) .. " = " .. L .. ":reflection(" .. T .. ".pc)")
    f:lua(T .. " = triangle:new(" .. z(A) .. ", " .. z(B) .. ", " .. z(X) .. ")")
  else f:lua(z(X) .. " = " .. T .. ".pc") end
  f:new(A, B, X)
end

-- Namen von Seiten und Winkeln
local function sidename(P, i)
  local v = P[i]
  if v:match("^%u[_%d']*$") then return "$" .. E.mathname((v:gsub("^%u", string.lower))) .. "$" end
  return "$" .. sides[i] .. "$"
end
local function anglename(P, i)
  local tail = P[i]:match("^[ABC]([_%d']*)$")
  local g = "\\" .. angles[i]
  if tail and tail ~= "" then return "$" .. g .. E.mathname("x" .. tail):sub(2) .. "$" end
  return "$" .. g .. "$"
end
local function equals(text, value) -- $c$ und 6 cm -> $c=6 cm$
  return E.within(text, function(s)
    local inner = s:match("^%$(.*)%$$")
    return inner and "$" .. inner .. "=" .. value .. "$" or s .. " $=" .. value .. "$"
  end)
end
-- given={c,alpha} oder given (alles Angegebene) -> Menge
local function pick(v, all)
  if v == nil or (v ~= true and not K.bool(v)) then return {} end
  if v == true or v == "true" then return all or {} end
  local s = {}
  for _, n in ipairs(K.splittop(v)) do
    n = trim(n):gsub("^\\", "")
    local ok
    for i = 1, 3 do ok = ok or n == sides[i] or n == angles[i] end
    if not ok then E.warn("given/find: " .. n .. " unbekannt (a, b, c, alpha, beta, gamma)") end
    s[n] = true
  end
  return s
end

local function other(i) return i % 3 + 1, (i + 1) % 3 + 1 end

-- Seiten, Winkel, Punkte und Beschriftung eines Dreiecks
-- P Ecken, o: outline = Stil, given = Angaben, only = nur bestimmte Teile zeigen
local function dressed(f, P, O, given, o)
  o = o or {}
  local q = f.q
  local text, none = E.labeller(O)
  local G, X = pick(O.given, given), pick(O.find)
  local len, ang = {}, {}
  for i = 1, 3 do local j, k = other(i) len[i], ang[i] = dist(P[j], P[k]), angle(P[j], P[i], P[k]) end
  -- Winkel, die einen Bogen bekommen
  local marked = {}
  for i = 1, 3 do marked[i] = G[angles[i]] or X[angles[i]] end
  if O.angles == true or O.angles == "all" then marked = { true, true, true }
  elseif O.angles == "none" then marked = {}
  elseif type(O.angles) == "string" then
    for _, n in ipairs(K.splittop(O.angles)) do
      n = trim(n):gsub("^\\", "")
      for i = 1, 3 do if n == angles[i] or n == P[i] then marked[i] = true end end
    end
  elseif q.values then for i = 1, 3 do marked[i] = marked[i] or (given and given[angles[i]]) end end
  if K.bool(O["mark right angle"], true) then
    for i = 1, 3 do if abs(ang[i] - 90) < 1e-3 then marked[i] = marked[i] or "sign" end end
  end
  local function value(name, i, base, val, isgiven)
    if X[name] then
      return equals(base, q.solutions and "\\textcolor{red!75!black}{" .. val .. "}" or "{?}")
    end
    if q.values and (isgiven or not given) then return equals(base, val) end
    return base
  end
  for i = 1, 3 do
    if marked[i] then
      local j, k = other(i)
      local n = angles[i]
      local t = marked[i] ~= "sign" and not none
        and text(n, value(n, i, anglename(P, i), E.degrees(q, ang[i]), not given or given[n])) or nil
      if marked[i] ~= "sign" and none and (G[n] or X[n]) then t = nil end
      f:angle(P[j], P[i], P[k], { text = t, fill = X[n] and "euclid find angle" or G[n] and "euclid given angle" or nil,
        style = X[n] and "euclid angle, euclid find" or G[n] and "euclid angle, euclid given" or nil })
    end
  end
  f:tex("\\tkzDrawPolygon" .. opt("euclid side", o.outline, O.rest) .. "(" .. table.concat(P, ",") .. ")")
  for i = 1, 3 do
    local j, k = other(i)
    local n = sides[i]
    local style = X[n] and "euclid find" or G[n] and "euclid given"
    if style then f:segment(style, P[j], P[k]) end
    if not none then
      f:segmentlabel(P[j], P[k], text(n, value(n, i, sidename(P, i), E.length(q, len[i]), not given or given[n])), P[i],
        nil, i == o.free and (P[j] == P[o.moving] and 0.2 or 0.8) or nil)
    end
  end
  if K.bool(O.points, true) then f:points(nil, P[1], P[2], P[3]) end
  if not none then f:vertices(P, text) end
end
E.dressed = dressed

-- Name an einem Punkt; schon beschriftete Punkte nur bei eigenem Text (labels={A=...})
function F:pointname(p, text, where)
  if text(p) or not E.scene().marked[p] then self:pointlabel(p, text(p, "$" .. E.mathname(p) .. "$"), where) end
end
-- Ecken nach aussen beschriften
function F:vertices(P, text)
  local n = #P
  for i, p in ipairs(P) do
    local a, b = P[(i - 2) % n + 1], P[i % n + 1]
    local u, v = dir(p, a), dir(p, b)
    local x, y = math.cos(u) + math.cos(v), math.sin(u) + math.sin(v)
    local w = (abs(x) + abs(y) < 1e-6) and u + math.pi / 2 or math.atan(-y, -x)
    self:pointname(p, text, E.side(w))
  end
end

local parts = "a;b;c;alpha;beta;gamma;at;rotate;mirror;solution;angles;mark right angle;points;second"
-- zweite Loesung bei SSW: Spiegelbild der freien Ecke am Lot vom Zirkelpunkt P[n]
local function twin(O, P, m) return type(O.second) == "string" and E.names(O.second)[1] or (P[m]:gsub("'$", "")) .. "'" end
local function twinpoint(f, P, O, role)
  local v, m, n = role.angle, role.adjacent, role.free
  local X = twin(O, P, m)
  f:lua(("%s = 2 * %s:projection(%s) - %s"):format(z(X), f:line(P[v], P[m]), z(P[n]), z(P[m])))
  f:new(X)
  return X
end
-- Ecken aus Angaben oder aus vorhandenen Punkten; default = Angaben, wenn beides fehlt.
-- Ergibt die Menge des Angegebenen oder nil (fuer dressed).
function E.build(f, P, O, default)
  local sol, kind, given = solve(O)
  if not sol then
    local there = 0
    for _, n in ipairs(P) do if E.point(n) then there = there + 1 end end
    if there > 0 and there < #P then fail("Von den Punkten " .. table.concat(P, ", ") .. " gibt es nur " .. there) end
    if there == 0 then
      for k, v in pairs(default) do O[k] = v end
      sol, kind, given = solve(O)
    end
  end
  if sol then
    local i = num(O.solution, 1)
    if not sol[i] then fail("Es gibt nur " .. #sol .. " Loesung") end
    place(f, P, O, sol, kind, given, i)
    return given
  end
  if abs(cross(P[1], P[2], P[3])) < 1e-6 then fail("Die drei Punkte liegen auf einer Geraden") end
  f:triangle(P[1], P[2], P[3])
end
E.trianglekeys = parts
E.sidename, E.anglename, E.equals = sidename, anglename, equals
--------------------------------------------------------------------------------
-- Teile fuer Figuren der Bibliotheken
--------------------------------------------------------------------------------
function E.list(v, name) -- "{20,50}" -> Zahlen
  local t = {}
  for _, s in ipairs(K.splittop(K.stripbraces(tostring(v)))) do t[#t + 1] = num(s) or fail(name .. ": Zahlen erwartet, nicht " .. trim(s)) end
  return t
end
-- alle Punkte da, keiner da (dann entsteht das Beispiel), sonst Fehler
function E.present(P)
  local n = 0
  for _, p in ipairs(P) do if E.point(p) then n = n + 1 end end
  if n > 0 and n < #P then fail("Von den Punkten " .. table.concat(P, ", ") .. " gibt es nur " .. n) end
  return n > 0
end
function E.polar(f, name, from, r, w) -- Punkt in Abstand r und Richtung w (Grad)
  f:lua(("%s = %s + point:polar_deg(%s, %s)"):format(z(name), z(from), number(r), number(w)))
  f:new(name)
end
local example = { a = "4.3", b = "3.4", c = "4.8" }
-- Dreieck zeichnen. Ergibt Name der tkz-Tabelle, Laengen, Text und Gesuchtes
function E.trianglebase(f, P, O, ex)
  E.build(f, P, O, ex or example)
  local T = f:triangle(P[1], P[2], P[3])
  local text, find = E.labeller(O), E.findset(O.find)
  local l = { dist(P[2], P[3]), dist(P[3], P[1]), dist(P[1], P[2]) }
  E.outline(f, "euclid side", P[1], P[2], P[3])
  for i = 1, 3 do -- Seitennamen nur mit eigenem Text oder als gesuchte Groesse
    local n = sides[i]
    if text(n) or find[n] then
      f:segmentlabel(P[i % 3 + 1], P[(i + 1) % 3 + 1], E.quantity(f, text, find, n, n, E.length(f.q, l[i])), P[i])
    end
  end
  return T, l, text, find
end
-- Richtung vom Punkt n weg von allen Ecken: Mitte der groessten Luecke
function E.gap(n, list, both)            -- both: Punkte, deren Linien ueber n hinausgehen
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
function E.low(f, list, M, r) -- Aussage unter die Punkte und den Kreis um M mit Radius r
  return function(O, lines, room)
    if not K.bool(O.statement, false) then return end
    local t = { table.unpack(list) }
    local y, x1, x2 = math.huge, math.huge, -math.huge
    for _, n in ipairs(t) do local p = E.point(n) y, x1, x2 = min(y, p.im), min(x1, p.re), max(x2, p.re) end
    if M then local p = E.point(M) y, x1, x2 = min(y, p.im - r), min(x1, p.re - r), max(x2, p.re + r) end
    f:tex(("\\node[euclid statement] at (%s,%s) {%s};"):format(short((x1 + x2) / 2, 3), short(y - (room or 0.5), 3), table.concat(lines, "\\\\")))
  end
end

--------------------------------------------------------------------------------
-- zwei Dreiecke nebeneinander: Aehnlichkeit und Kongruenz
--------------------------------------------------------------------------------
-- angles, sides: Stuecke, die uebereinstimmen; dann Name des Satzes deutsch und englisch
local cases = {
  aa = { angles = { 1, 2 }, sides = {}, "WW", "AA" },
  aaa = { angles = { 1, 2, 3 }, sides = {}, "WWW", "AAA" },
  sas = { angles = { 3 }, sides = { 1, 2 }, "SWS", "SAS" },
  sss = { angles = {}, sides = { 1, 2, 3 }, "SSS", "SSS" },
  asa = { angles = { 1, 2 }, sides = { 3 }, "WSW", "ASA" },
  saa = { angles = { 1, 3 }, sides = { 3 }, "SWW", "SAA" },
  ssa = { angles = { 1 }, sides = { 1, 3 }, "SsW", "SsA" },
}
-- o: case = Satz oder nil, factor, congruent = true|nil
function E.twotriangles(f, P, O, o)
  local q, k, case, same = f.q, o.factor, o.case, o.congruent
  local counter = K.bool(O.counterexample, false) or case == "aaa"
  if counter and case ~= "ssa" and case ~= "aaa" then fail("counterexample gibt es bei theorem=ssa" .. (same and " und theorem=aaa" or "")) end
  E.build(f, P, O, counter and case == "ssa" and { a = "2.1", c = "3", alpha = "38" } or same and q.values and { a = "3", b = "2.6", c = "3.9" } or { a = "2", b = "1.7", c = "2.5" })
  if case == "ssa" then
    local a, c = dist(P[2], P[3]), dist(P[1], P[2])
    if not counter and a < c - 1e-6 then fail("ssa: die Seite a muss mindestens so lang sein wie c; sonst hilft counterexample") end
    if counter and (a > c - 1e-6 or abs(cross(P[1], P[2], P[3])) < 1e-6 or abs(angle(P[1], P[3], P[2]) - 90) < 1e-3) then
      fail("counterexample braucht eine Seite a, die kuerzer ist als c, und keinen rechten Winkel bei " .. P[3])
    end
  end
  local own = type(O.image) == "string" and E.names(O.image) or {}
  local Q = {}
  for i = 1, 3 do Q[i] = own[i] or P[i] .. "'" end
  -- Bild rechts daneben auf gleicher Hoehe: erst in Zahlen rechnen, dann A' setzen
  local t, flip = num(O.turn, 0), K.bool(O.flip, false)
  -- zweite Loesung bei SSW: C am Lot von B auf AC gespiegelt
  local S = { P[1], P[2], P[3] }
  if counter and case == "ssa" then
    S[3] = suffix(P[3]) .. "_2"
    f:lua(("%s = 2 * %s:projection(%s) - %s"):format(z(S[3]), f:line(P[1], P[3]), z(P[2]), z(P[3])))
  end
  local x1, y1, u, v = -math.huge, math.huge, math.huge, math.huge
  local along = dir(P[1], P[2])
  for i = 1, 3 do
    local p = E.point(P[i])
    x1, y1 = max(x1, p.re), min(y1, p.im)
    local r, w = i == 1 and 0 or k * dist(P[1], S[i]), i == 1 and 0 or dir(P[1], S[i])
    if flip then w = 2 * along - w end
    w = w + rad(t)
    u, v = min(u, r * math.cos(w)), min(v, r * math.sin(w))
  end
  f:lua(("%s = point:new(%s, %s)"):format(z(Q[1]), number(tonumber(short(x1 + num(O.gap, q.values and (same and 3 or 2.2) or 1.2) - u, 4))), number(tonumber(short(y1 - v, 4)))))
  for i = 2, 3 do
    f:lua(("%s = %s + (%s - %s) * point:polar_deg(%s, %s)"):format(z(Q[i]), z(Q[1]), z(S[i]), z(P[1]), number(k), number(t)))
  end
  if flip then f:lua(z(Q[3]) .. " = " .. f:line(Q[1], Q[2]) .. ":reflection(" .. z(Q[3]) .. ")") end
  f:new(table.unpack(Q))

  -- Texte des zweiten Dreiecks: labels={a'=$x$, alpha'=, A'=$S$}
  local mode, m = E.labelmode(O)
  local text = E.labeller(O)
  local O2 = setmetatable({}, { __index = O })
  if mode ~= "none" then
    local t2 = { mode == "points" and "points" or nil }
    for n, s in pairs(m) do
      local b = n:match("^(%l+)'$")
      if b then t2[#t2 + 1] = b .. "={" .. (s == true and "" or s) .. "}"
      elseif n:match("^%u") then t2[#t2 + 1] = n .. "={" .. (s == true and "" or s) .. "}" end
    end
    O2.labels = #t2 > 0 and table.concat(t2, ",") .. (mode and "" or ",x=") or true
  end
  local find = {}
  if type(O.find) == "string" and K.bool(O.find, true) then for _, n in ipairs(K.splittop(K.stripbraces(O.find))) do find[trim(n)] = true end end
  local used = case and cases[case] or { angles = { 1, 2, 3 }, sides = {} }
  local fill = { "euclid first angle", "euclid second angle", "euclid third angle" }
  local function triangle(T, o, second)
    local tx = E.labeller(o)
    local pick = {}
    for n in pairs(find) do local b = second and n:match("^(%l+)'$") or not second and n:match("^%l+$") if b then pick[#pick + 1] = b end end
    for _, i in ipairs(used.angles) do
      local a, b = T[i % 3 + 1], T[(i + 1) % 3 + 1]
      if not pick[angles[i]] then
        local w = angle(a, T[i], b)
        f:angle(a, T[i], b, { text = tx(angles[i], q.values and "$" .. E.degrees(q, w) .. "$" or E.anglename(P, i)), fill = fill[i], right = false })
      end
    end
    local o2 = setmetatable({ angles = "none", ["mark right angle"] = "false", find = #pick > 0 and table.concat(pick, ",") or "none", given = "none" }, { __index = o })
    if #used.sides > 0 then
      local s = {}
      for _, i in ipairs(used.sides) do s[#s + 1] = sides[i] end
      o2.given = table.concat(s, ",")
    end
    dressed(f, T, o2, nil)
    if same then
      for m_, i in ipairs(used.sides) do
        local a, b = other(i)
        f:tex("\\tkzMarkSegment[euclid mark, mark=" .. ("|"):rep(m_) .. ", size=3pt, pos=.35](" .. T[a] .. "," .. T[b] .. ")")
      end
    end
  end
  triangle(P, O)
  f:next()
  triangle(Q, O2, true)
  f:next()
  local function inner(s) return trim((s:gsub("%$", ""))) end
  local function tri(T) return "\\triangle " .. E.mathname(T[1]) .. E.mathname(T[2]) .. E.mathname(T[3]) end
  local relation = tri(P) .. (counter and "\\not" or "") .. (same and "\\cong " or "\\sim ") .. tri(Q)
  local list = {}
  for _, i in ipairs(case and #used.sides > 0 and used.sides or { 1, 2, 3 }) do
    local a, b = inner(sidename(Q, i)), inner(sidename(P, i))
    list[#list + 1] = same and b .. "=" .. a or "\\dfrac{" .. a .. "}{" .. b .. "}"
  end
  local ratio = same and table.concat(list, ",\\ ") or table.concat(list, "=") .. (next(find) and not q.solutions and "" or E.eq(q, k))
  local lines
  if not case then lines = { "$" .. relation .. ":\\quad " .. ratio .. "$" }
  else
    local reason = {}
    for _, i in ipairs(used.angles) do local g = inner(anglename(P, i)) reason[#reason + 1] = g .. "=" .. inner(anglename(Q, i)) end
    if #used.sides > 0 then table.insert(reason, 1, ratio) end
    local de = q.lang == "de"
    local title = counter and case == "ssa" and (de and "SSW" or "SSA") or used[de and 1 or 2]
    lines = { title .. ": $" .. table.concat(reason, ",\\ ") .. (counter and "\\quad$" .. (de and "aber" or "but") .. "$\\quad " or "\\quad\\Rightarrow\\quad ") .. relation .. "$" }
  end
  E.below(f, O, { P[1], P[2], P[3], Q[1], Q[2], Q[3] }, lines, 0.75)
end

C.triangle = { args = 3, free = true, known = D.set(parts), run = function(f, P, O)
  local sol, kind, given, role = solve(O)
  if not sol then
    for _, n in ipairs(P) do if not E.point(n) then fail("Punkt " .. n .. " gibt es nicht; es fehlen drei Angaben wie a, b, gamma") end end
    if abs(cross(P[1], P[2], P[3])) < 1e-6 then fail("Die drei Punkte liegen auf einer Geraden") end
    f:triangle(P[1], P[2], P[3])
    return dressed(f, P, O, nil)
  end
  local which = O.solution or "1"
  if which ~= "both" and num(which, 1) > #sol then fail("Es gibt nur " .. #sol .. " Loesung") end
  if which == "both" and #sol == 2 then
    place(f, P, O, sol, kind, given, 1)
    local v, m, n = role.angle, role.adjacent, role.free
    local X = twinpoint(f, P, O, role)
    f:segment("euclid side, euclid second", P[n], X)
    dressed(f, P, O, given, { free = n, moving = m })
    f:points("euclid point, euclid second", X)
    local text, none = E.labeller(O)
    if not none then f:pointlabel(X, text(X, "$" .. E.mathname(X) .. "$"), E.side(dir(P[n], X))) end
    return
  end
  place(f, P, O, sol, kind, given, which == "both" and 1 or num(which, 1))
  dressed(f, P, O, given)
end }
C.points = { raw = true, run = function(f, arg, O)
  if O.place then O.place.sole = true end                   -- pos=below gilt fuer alle Punkte
  local text, none = E.labeller(O)
  for _, it in ipairs(K.parse(arg).order) do
    local n = E.names(it.k)[1]
    local p = type(it.v) == "string" and K.splittop(it.v:match("^%((.*)%)$") or it.v) or {}
    local x, y = num(p[1]), num(p[2])
    if not (x and y) then fail("Koordinaten von " .. n .. " fehlen, zum Beispiel " .. n .. "=(1,2)") end
    f:lua(("%s = point:new(%s, %s)"):format(z(n), number(x), number(y)))
    f:new(n)
    f:points(O.rest ~= "" and "euclid point, " .. O.rest or nil, n)
    if not none then f:pointlabel(n, text(n, "$" .. E.mathname(n) .. "$"), "above") end
  end
end }

--------------------------------------------------------------------------------
-- Konstruktion mit Zirkel und Lineal
--------------------------------------------------------------------------------
-- Schritte als Liste { text = {de, en}, draw = function(f) }; die Zeichnung und
-- die Beschreibung in Worten benutzen dieselbe Liste.
local function steps(q, P, O)
  local sol, kind, given, role = solve(O)
  if not sol then fail("Es fehlen drei Angaben wie a=5, b=4, c=6") end
  local t = sol[1]
  local function N(i) return "$" .. E.mathname(P[i]) .. "$" end
  local function S(i) return sidename(P, i) end
  local function W(i) return anglename(P, i) end
  local function len(i) return equals(S(i), E.length(q, t[i])) end
  local function deg_(i) return equals(W(i), E.degrees(q, t[i + 3])) end
  local function seg(i) local j, k = other(i) if P[k] < P[j] then j, k = k, j end return "$\\overline{" .. E.mathname(P[j]) .. E.mathname(P[k]) .. "}$" end
  local list = {}
  local function add(de, en, draw) list[#list + 1] = { de = de, en = en, draw = draw } end
  local function side(i, first)
    local j, k = other(i)
    return function(f)
      f:segment("euclid given", P[j], P[k])
      f:segmentlabel(P[j], P[k], f.text(sides[i], f.q.values and len(i) or S(i)), P[i])
      if first then
        f:points(nil, P[j], P[k])
        f:pointlabel(P[j], f.text(P[j], N(j)), f.where[j]) f:pointlabel(P[k], f.text(P[k], N(k)), f.where[k])
      end
    end
  end
  -- Winkel an der Ecke i, freier Schenkel nach P[k]
  local function ray(i, k)
    local j = 6 - i - k
    return function(f)
      f:angle(P[j], P[i], P[k], { text = f.text(angles[i], f.q.values and deg_(i) or W(i)), style = "euclid angle, euclid given", fill = "euclid given angle", right = false })
      f:tex("\\tkzDrawLine[euclid helper, add=0 and .25](" .. P[i] .. "," .. P[k] .. ")")
    end
  end
  local function arc(i, k, wide) -- Zirkel in P[i], Bogen durch P[k]
    return function(f) f:tex("\\tkzCompass[euclid compass, delta=" .. (wide or 14) .. "](" .. P[i] .. "," .. P[k] .. ")") end
  end
  -- letzter Schritt: neue Ecke P[i], Seiten nachziehen
  local function finish(i, x, y)
    return function(f)
      for _, s in ipairs({ x, y }) do
        local j, k = other(s)
        f:segment("euclid side", P[j], P[k])
        f:segmentlabel(P[j], P[k], f.text(sides[s], S(s)), P[s], nil, f.two and s == role.free and (j == i and 0.2 or 0.8) or nil)
      end
      f:points(nil, P[1], P[2], P[3])
      f:pointlabel(P[i], f.text(P[i], N(i)), f.where[i])
    end
  end
  if kind == "sss" then
    add("Zeichne die Strecke " .. seg(3) .. " mit der Länge " .. len(3) .. ".", "Draw the segment " .. seg(3) .. " of length " .. len(3) .. ".", side(3, true))
    add("Zeichne um " .. N(1) .. " einen Kreisbogen mit dem Radius " .. len(2) .. ".", "Draw an arc around " .. N(1) .. " with radius " .. len(2) .. ".", arc(1, 3))
    add("Zeichne um " .. N(2) .. " einen Kreisbogen mit dem Radius " .. len(1) .. ".", "Draw an arc around " .. N(2) .. " with radius " .. len(1) .. ".", arc(2, 3))
    add("Der Schnittpunkt der Bögen ist " .. N(3) .. ". Verbinde ihn mit " .. N(1) .. " und " .. N(2) .. ".",
      "The arcs meet in " .. N(3) .. ". Join it to " .. N(1) .. " and " .. N(2) .. ".", finish(3, 1, 2))
  elseif kind == "sas" then
    local v = role.angle
    local j, k = other(v)
    if j ~= 2 and k == 2 or v == 3 then j, k = k, j end      -- moeglichst mit der Seite c anfangen
    if v == 1 then j, k = 2, 3 elseif v == 2 then j, k = 1, 3 end
    -- Strecke von P[v] nach P[j] ist die Seite k, der freie Schenkel geht nach P[k] (Seite j)
    add("Zeichne die Strecke " .. seg(k) .. " mit der Länge " .. len(k) .. ".", "Draw the segment " .. seg(k) .. " of length " .. len(k) .. ".", side(k, true))
    add("Trage in " .. N(v) .. " den Winkel " .. deg_(v) .. " an.", "Construct the angle " .. deg_(v) .. " at " .. N(v) .. ".", ray(v, k))
    add("Zeichne um " .. N(v) .. " einen Kreisbogen mit dem Radius " .. len(j) .. ".", "Draw an arc around " .. N(v) .. " with radius " .. len(j) .. ".", arc(v, k))
    add("Der Bogen schneidet den freien Schenkel in " .. N(k) .. ". Verbinde " .. N(k) .. " mit " .. N(j) .. ".",
      "The arc meets the free side in " .. N(k) .. ". Join " .. N(k) .. " to " .. N(j) .. ".", finish(k, v, j))
  elseif kind == "asa" or kind == "saa" then
    local s = role.side
    local j, k = other(s)
    if kind == "saa" then
      local m = given[angles[j]] and k or j           -- fehlender Winkel an der Seite
      local g = 6 - s - m
      add("Berechne den dritten Winkel: " .. W(m):gsub("%$$", "") .. "=180^\\circ-" .. E.degrees(q, t[s + 3]) .. "-" .. E.degrees(q, t[g + 3]) .. "=" .. E.degrees(q, t[m + 3]) .. "$.",
        "Compute the third angle: " .. W(m):gsub("%$$", "") .. "=180^\\circ-" .. E.degrees(q, t[s + 3]) .. "-" .. E.degrees(q, t[g + 3]) .. "=" .. E.degrees(q, t[m + 3]) .. "$.",
        function() end)
    end
    if s == 3 then j, k = 1, 2 end
    add("Zeichne die Strecke " .. seg(s) .. " mit der Länge " .. len(s) .. ".", "Draw the segment " .. seg(s) .. " of length " .. len(s) .. ".", side(s, true))
    add("Trage in " .. N(j) .. " den Winkel " .. deg_(j) .. " an.", "Construct the angle " .. deg_(j) .. " at " .. N(j) .. ".", ray(j, s))
    add("Trage in " .. N(k) .. " den Winkel " .. deg_(k) .. " an.", "Construct the angle " .. deg_(k) .. " at " .. N(k) .. ".", ray(k, s))
    add("Die freien Schenkel schneiden sich in " .. N(s) .. ". Ziehe die Seiten nach.",
      "The free sides meet in " .. N(s) .. ". Draw the sides.", finish(s, j, k))
  else -- ssa: Winkel in P[v], anliegende Seite m, gegenueberliegende Seite v, gesucht P[m]
    local v, m, n = role.angle, role.adjacent, role.free
    local hub = n   -- die anliegende Seite m verbindet P[v] mit P[n]
    add("Zeichne die Strecke " .. seg(m) .. " mit der Länge " .. len(m) .. ".", "Draw the segment " .. seg(m) .. " of length " .. len(m) .. ".", side(m, true))
    add("Trage in " .. N(v) .. " den Winkel " .. deg_(v) .. " an.", "Construct the angle " .. deg_(v) .. " at " .. N(v) .. ".", ray(v, m))
    add("Zeichne um " .. N(hub) .. " einen Kreisbogen mit dem Radius " .. len(v) .. ".", "Draw an arc around " .. N(hub) .. " with radius " .. len(v) .. ".",
      function(f)
        arc(hub, m)(f)
        if f.two then f:tex("\\tkzCompass[euclid compass, delta=14](" .. P[hub] .. "," .. f.two .. ")") end
      end)
    local de = "Der Bogen schneidet den freien Schenkel in " .. N(m) .. ". Verbinde " .. N(m) .. " mit " .. N(hub) .. "."
    local en = "The arc meets the free side in " .. N(m) .. ". Join " .. N(m) .. " to " .. N(hub) .. "."
    if #sol == 2 then
      de = "Der Bogen schneidet den freien Schenkel zweimal, in " .. N(m) .. " und in $" .. E.mathname(twin(O, P, m)) .. "$. Es gibt also zwei Lösungen."
      en = "The arc meets the free side twice, in " .. N(m) .. " and in $" .. E.mathname(twin(O, P, m)) .. "$. So there are two solutions."
    end
    add(de, en, function(f)
      if f.two then
        f:segment("euclid side, euclid second", P[hub], f.two)
        f:points("euclid point, euclid second", f.two)
        f:pointlabel(f.two, f.text(f.two, "$" .. E.mathname(f.two) .. "$"), E.side(dir(P[hub], f.two)))
      end
      finish(m, n, v)(f)
    end)
  end
  return list, sol, kind, given, role
end

C.construct = { args = 3, free = true, known = D.set(parts), run = function(f, P, O)
  local list, sol, kind, given, role = steps(f.q, P, O)
  place(f, P, O, sol, kind, given, 1)
  f.where = {}
  f.text = E.labeller(O)
  for i = 1, 3 do
    local j, k = other(i)
    local u, v = dir(P[i], P[j]), dir(P[i], P[k])
    f.where[i] = E.side(math.atan(-math.sin(u) - math.sin(v), -math.cos(u) - math.cos(v)))
  end
  if #sol == 2 then f.two = twinpoint(f, P, O, role) end
  for i, s in ipairs(list) do
    if i > 1 then f:next() end
    s.draw(f)
  end
end }

-- Beschreibung in Worten: \euclidDescription
-- E.describers[4] (Vierecke) und E.describers.kind (Grundkonstruktionen) kommen aus der Bibliothek constructions
E.describers = { [3] = { keys = parts, run = function(q, P, O) return (steps(q, P, O)) end } }
function E.describe(q)
  local ok, err = pcall(function()
    local arg = trim(K.stripbraces(q.arg))
    local n = select(2, arg:gsub(",", "")) + 1
    local d = E.describers[n == 1 and "kind" or n]
    if not d then fail("Fuer " .. q.arg .. " braucht es die Bibliothek constructions und 3 oder 4 Punkte oder eine Grundkonstruktion") end
    local O = D.split(q.opts .. "", D.set(d.keys .. ";digits;unit;step"))
    q.digits, q.unit = num(O.digits, 2), O.unit == nil and "cm" or O.unit == true and "" or O.unit
    if q.unit == "none" then q.unit = "" end
    local upto = type(O.step) == "string" and num(O.step) or math.huge
    local t = {}
    for i, s in ipairs(d.run(q, n == 1 and arg or E.names(arg), O)) do
      if i <= upto then t[#t + 1] = "\\item " .. (q.lang == "de" and s.de or s.en) end
    end
    tex.sprint("\\begin{enumerate}" .. table.concat(t, " ") .. "\\end{enumerate}")
  end)
  if not ok then E.warn("\\euclidDescription: " .. tostring(err)) tex.sprint("\\textbf{??}") end
end
function E.solutions(opts)
  local ok, sol = pcall(function() return (solve(D.split(opts, D.set(parts)))) end)
  tex.sprint(ok and sol and #sol or 0)
end

--------------------------------------------------------------------------------
-- Linien
--------------------------------------------------------------------------------
local function yes(v) return K.bool(v, false) end
local function linelabel(f, O, A, B, default, pos, P)
  local t = O.label
  if t == nil or t == true then t = default elseif not K.bool(t) or t == "" then t = nil end
  if E.labelmode(O) then t = O.label ~= nil and O.label ~= true and t or nil end
  f:segmentlabel(A, B, E.sole(O.place, t), P, "euclid label, euclid line label", pos)
end
local function foot(f, O, name, where)
  if not yes(O.foot) then f:points("euclid point, euclid line", name) return end
  f:points("euclid point, euclid line", name)
  f:pointlabel(name, O.foot == true and "$" .. E.mathname(name) .. "$" or O.foot, where, "euclid label, euclid line label")
end
-- Fusspunkt H auf BC, Linie von A: Text schraeg nach aussen, weg vom Text der Seitenmitte
local function outside(A, H, B, X)
  local w, q = dir(A, H), math.pi / 4
  local far = dist(B, H) < dist(X, H) and dir(X, B) or dir(B, X)
  return E.side(math.cos(w + q - far) > math.cos(w - q - far) and w + q or w - q)
end
local function named(O, default) return type(O.name) == "string" and E.names(O.name)[1] or default end
-- Name einer Linie im Dreieck, z. B. h_a zur Ecke A
local function lower(v) return v:match("^%u$") and v:lower() end

-- Zirkelboegen um A und B, die sich in X und Y schneiden
local function crossarcs(f, A, B, ...)
  for i, p in ipairs({ A, B }) do
    for _, x in ipairs({ ... }) do f:tex("\\tkzCompass[euclid compass, delta=12](" .. p .. "," .. x .. ")") end
    f:next()
  end
end

C.mediator = { args = 2, known = D.set("marks"), run = function(f, P, O)
  local A, B = P[1], P[2]
  local s = suffix(A, B)
  local M, X, Y = named(O, "M_" .. s), "P_" .. s, "Q_" .. s
  local L = f:line(A, B)
  f:lua(z(M) .. " = " .. L .. ":midpoint()")
  local m = f:object("L", "m_" .. key(s), L .. ":mediator()")
  f:lua(("%s, %s = %s:get()"):format(z(X), z(Y), m))
  f:new(M, X, Y)
  if yes(O.construct) then crossarcs(f, A, B, X, Y) end
  f:tex("\\tkzDrawLine" .. opt("euclid line", "add=.25 and .25", O.rest) .. "(" .. X .. "," .. Y .. ")")
  linelabel(f, O, X, Y, nil, "1.15", A)
  f:next()
  f:angle(Y, M, B)
  if K.bool(O.marks, true) then f:tex("\\tkzMarkSegments[euclid mark, mark=|, size=3pt](" .. A .. "," .. M .. " " .. M .. "," .. B .. ")") end
  foot(f, O, M, E.side(dir(M, B) - math.pi / 4))
end }

C.median = { args = 3, known = D.set("marks"), run = function(f, P, O)
  local A, B, X = P[1], P[2], P[3]
  local M = named(O, "M_" .. suffix(B, X))
  local L = f:line(B, X)
  f:lua(z(M) .. " = " .. L .. ":midpoint()")
  f:new(M)
  if yes(O.construct) then
    local s = suffix(B, X)
    f:lua(("z.P_%s, z.Q_%s = %s:mediator():get()"):format(key(s), key(s), L))
    f:new("P_" .. s, "Q_" .. s)
    crossarcs(f, B, X, "P_" .. s, "Q_" .. s)
    f:tex("\\tkzDrawLine[euclid helper, add=.1 and .1](P_" .. s .. ",Q_" .. s .. ")")
    f:next()
  end
  f:segment("euclid line", A, M, O.rest)
  linelabel(f, O, A, M, lower(A) and "$s_" .. lower(A) .. "$", "0.4", B)
  if K.bool(O.marks, true) then f:tex("\\tkzMarkSegments[euclid mark, mark=|, size=3pt](" .. B .. "," .. M .. " " .. M .. "," .. X .. ")") end
  foot(f, O, M, E.side(dir(M, A) + (cross(A, B, X) > 0 and -1 or 1) * math.pi / 4))
end }

C.bisector = { args = 3, known = D.set("marks"), run = function(f, P, O)
  local A, B, X = P[1], P[2], P[3]
  local W = named(O, "W_" .. suffix(A))
  local T = f:triangle(A, B, X)
  f:lua(z(W) .. " = " .. T .. ":bisector().pb")
  f:new(W)
  if yes(O.construct) then
    local s = suffix(A)
    local U, V, Y = "U_" .. s, "V_" .. s, "X_" .. s
    local r = 0.4 * min(dist(A, B), dist(A, X))
    f:lua(("%s = %s:point(%s)"):format(z(U), f:line(A, B), number(r / dist(A, B))))
    f:lua(("%s = %s:point(%s)"):format(z(V), f:line(A, X), number(r / dist(A, X))))
    f:lua(("%s = %s + %s - %s"):format(z(Y), z(U), z(V), z(A)))
    f:new(U, V, Y)
    f:tex("\\tkzCompasss[euclid compass, delta=10](" .. A .. "," .. U .. " " .. A .. "," .. V .. ")")
    f:points("euclid helper point", U, V)
    f:next()
    f:tex("\\tkzCompass[euclid compass, delta=12](" .. U .. "," .. Y .. ")")
    f:next()
    f:tex("\\tkzCompass[euclid compass, delta=12](" .. V .. "," .. Y .. ")")
    f:next()
  end
  if K.bool(O.marks, true) then
    local a, b = B, X
    if cross(A, B, X) < 0 then a, b = X, B end
    local r = short(min(0.75, 0.35 * min(dist(A, B), dist(A, X), dist(A, W))))
    f:tex("\\tkzMarkAngles[euclid angle, mark=|, mksize=2.5pt, size=" .. r .. "](" .. a .. "," .. A .. "," .. W .. " " .. W .. "," .. A .. "," .. b .. ")")
  end
  f:segment("euclid line", A, W, O.rest)
  local i = ({ A = 1, B = 2, C = 3 })[A]
  linelabel(f, O, A, W, i and "$w_{\\" .. angles[i] .. "}$" or nil, "0.6", B)
  foot(f, O, W, outside(A, W, B, X))
end }

-- Lot von P auf AB; H Name des Fusspunkts, zugleich Hoehe
local function drop(f, O, P, A, B, H, code, full)
  f:lua(z(H) .. " = " .. code)
  f:new(H)
  local s = suffix(P)
  local on = dist(P, H) < 1e-6
  if yes(O.construct) or on then
    -- Zirkelpunkte U, V auf AB und Schnitt der Boegen
    local U, V, Y = "D_" .. s, "E_" .. s, "Y_" .. s
    local L = f:line(A, B)
    local r = on and 0.3 * dist(A, B) or max(0.45 * dist(P, H), 0.7)
    f:lua(("%s = %s - %s * (%s - %s)"):format(z(U), z(H), number(r / dist(A, B)), z(B), z(A)))
    f:lua(("%s = %s + %s * (%s - %s)"):format(z(V), z(H), number(r / dist(A, B)), z(B), z(A)))
    if on then f:lua(("%s = %s:orthogonal_at(%s, %s)"):format(z(Y), L, z(P), number(1.6 * r / dist(A, B))))
    else f:lua(("%s = %s + %s * (%s - %s)"):format(z(Y), z(H), number(max(0.5, 0.45 * dist(P, H)) / dist(P, H)), z(H), z(P))) end
    f:new(U, V, Y)
    if yes(O.construct) then
      f:tex("\\tkzCompasss[euclid compass, delta=8](" .. P .. "," .. U .. " " .. P .. "," .. V .. ")")
      f:points("euclid helper point", U, V)
      f:next()
      f:tex("\\tkzCompass[euclid compass, delta=12](" .. U .. "," .. Y .. ")")
      f:next()
      f:tex("\\tkzCompass[euclid compass, delta=12](" .. V .. "," .. Y .. ")")
      f:next()
    end
    if on then
      f:tex("\\tkzDrawLine" .. opt("euclid line", "add=.3 and .2", O.rest) .. "(" .. P .. "," .. Y .. ")")
      f:angle(B, P, Y)
      return Y
    end
  end
  -- Fusspunkt ausserhalb der Strecke: Verlaengerung zeichnen
  local a, b, h = dist(A, H), dist(B, H), dist(A, B)
  if a > h + 1e-6 then f:segment("euclid helper", B, H) elseif b > h + 1e-6 then f:segment("euclid helper", A, H) end
  if full then f:tex("\\tkzDrawLine" .. opt("euclid line", "add=.2 and .3", O.rest) .. "(" .. P .. "," .. H .. ")")
  else f:segment("euclid line", P, H, O.rest) end
  if max(a, b) > 1e-6 then f:angle(a > b and A or B, H, P) end
  return nil
end
C.altitude = { args = 3, run = function(f, P, O)
  local A, B, X = P[1], P[2], P[3]
  local H = named(O, "H_" .. suffix(A))
  local T = f:triangle(A, B, X)
  drop(f, O, A, B, X, H, T .. ":altitude().pb")
  linelabel(f, O, A, H, lower(A) and "$h_" .. lower(A) .. "$", nil, dist(B, H) < dist(X, H) and X or B)
  foot(f, O, H, outside(A, H, B, X))
end }
C.perpendicular = { args = 3, run = function(f, P, O)
  local Q, A, B = P[1], P[2], P[3]
  local H = named(O, "F_" .. suffix(Q))
  local Y = drop(f, O, Q, A, B, H, f:line(A, B) .. ":projection(" .. z(Q) .. ")", true)
  if Y then linelabel(f, O, Q, Y, nil, "0.8", B) else
    linelabel(f, O, Q, H, nil, "0.4", B)
    foot(f, O, H, E.side(dir(Q, H) + math.pi / 4))
  end
end }
C.parallel = { args = 3, run = function(f, P, O)
  local Q, A, B = P[1], P[2], P[3]
  local S = named(O, "R_" .. suffix(Q))
  f:lua(z(S) .. " = " .. f:line(A, B) .. ":ll_from(" .. z(Q) .. ").pb")
  f:new(S)
  if yes(O.construct) then
    f:tex("\\tkzCompass[euclid compass, delta=12](" .. Q .. "," .. S .. ")")
    f:next()
    f:tex("\\tkzCompass[euclid compass, delta=12](" .. B .. "," .. S .. ")")
    f:next()
    f:points("euclid helper point", S)
  end
  f:tex("\\tkzDrawLine" .. opt("euclid line", "add=.25 and .25", O.rest) .. "(" .. Q .. "," .. S .. ")")
  linelabel(f, O, Q, S, nil, "1.15", A)
end }

--------------------------------------------------------------------------------
-- Winkel
--------------------------------------------------------------------------------
C.angle = { args = 3, known = D.set("size;fill;arcs;reflex"), run = function(f, P, O)
  local B, A, X = P[1], P[2], P[3]
  local w = angle(B, A, X)
  if yes(O.reflex) then
    if cross(A, B, X) > 0 then B, X = X, B end
    w = 360 - w
  end
  local t = O.label
  if t == true then t = nil end
  if f.q.values and not (t == nil and E.labelmode(O)) then t = t and equals(t, E.degrees(f.q, w)) or "$" .. E.degrees(f.q, w) .. "$" end
  if yes(O.find) then
    local v = f.q.solutions and "\\textcolor{red!75!black}{" .. E.degrees(f.q, w) .. "}" or "{?}"
    t = O.label and O.label ~= true and equals(O.label, v) or "$" .. v .. "$"
  end
  local fill = O.fill == true and "euclid angle fill" or O.fill and K.bool(O.fill) and "fill=" .. O.fill or nil
  if yes(O.find) then fill = fill or "euclid find angle" end
  f:angle(B, A, X, { text = E.sole(O.place, t), size = num(O.size), fill = fill, reflex = yes(O.reflex),
    style = "euclid angle" .. (yes(O.find) and ", euclid find" or "") .. (O.rest ~= "" and ", " .. O.rest or ""),
    arc = O.arcs and ({ "l", "ll", "lll" })[num(O.arcs, 1)] })
end }

local statement = {
  vertical = { "Scheitelwinkel sind gleich groß", "Vertical angles are equal", "$%s=%s$" },
  adjacent = { "Nebenwinkel ergeben zusammen $180^\\circ$", "Adjacent angles add up to $180^\\circ$", "$%s+%s=180^\\circ$" },
  corresponding = { "Stufenwinkel an Parallelen sind gleich groß", "Corresponding angles at parallels are equal", "$%s=%s$" },
  alternate = { "Wechselwinkel an Parallelen sind gleich groß", "Alternate angles at parallels are equal", "$%s=%s$" },
  cointerior = { "Nachbarwinkel an Parallelen ergeben zusammen $180^\\circ$", "Co-interior angles at parallels add up to $180^\\circ$", "$%s+%s=180^\\circ$" },
}
C.anglepair = { raw = true, known = D.set("angle;size;distance;length;statement;at;rotate"), run = function(f, arg, O)
  local kind = trim(arg)
  if not statement[kind] then fail("Art " .. kind .. " unbekannt (vertical, adjacent, corresponding, alternate, cointerior)") end
  local w = num(O.angle, 55)
  if w < 10 or w > 170 then fail("angle muss zwischen 10 und 170 Grad liegen") end
  local l, turn = num(O.length, 2.2), num(O.rotate, 0)
  local q = type(O.at) == "string" and K.splittop(O.at:match("^%((.*)%)$") or O.at) or { 0, 0 }
  local text, none = E.labeller(O)
  local size = num(O.size, 0.8)
  local function polar(P, S, r, phi) f:lua(("%s = %s + point:polar_deg(%s, %s)"):format(z(P), z(S), number(r), number(phi + turn))) end
  f:lua(("z.S = point:new(%s, %s)"):format(number(num(q[1], 0)), number(num(q[2], 0))))
  local same = kind ~= "adjacent" and kind ~= "cointerior"
  local function mark(B, A, X, n, val, i)
    local name = n == 1 and "alpha" or "beta"
    local t = not none and text(name, f.q.values and "$" .. E.degrees(f.q, val) .. "$" or "$\\" .. name .. "$") or nil
    local s = (i == 1 or same) and "euclid first angle" or "euclid second angle"
    f:angle(B, A, X, { text = t, fill = s, size = size, right = false })
  end
  if kind == "vertical" or kind == "adjacent" then
    polar("A", "S", l, 0) polar("B", "S", l, w) polar("C", "S", l, 180) polar("D", "S", l, 180 + w)
    f:new("S", "A", "B", "C", "D")
    mark("A", "S", "B", 1, w, 1)
    if kind == "vertical" then mark("C", "S", "D", 2, w, 2) else mark("B", "S", "C", 2, 180 - w, 2) end
    f:segment("euclid side", "A", "C", O.rest)
    f:segment("euclid side", kind == "vertical" and "D" or "S", "B", O.rest)
    f:points(nil, "S")
  else
    local d = num(O.distance, 1.8)
    polar("T", "S", d / math.sin(rad(w)), w)
    polar("A", "S", l, 180) polar("B", "S", l, 0) polar("C", "T", l, 180) polar("D", "T", l, 0)
    polar("E", "S", 1.3, 180 + w) polar("F", "T", 1.3, w)
    f:new("S", "T", "A", "B", "C", "D", "E", "F")
    if kind == "corresponding" then mark("B", "S", "T", 1, w, 1) mark("D", "T", "F", 2, w, 2)
    elseif kind == "alternate" then mark("B", "S", "T", 1, w, 1) mark("C", "T", "S", 2, w, 2)
    else mark("B", "S", "T", 1, w, 1) mark("S", "T", "D", 2, 180 - w, 2) end
    f:segment("euclid side", "A", "B", O.rest)
    f:segment("euclid side", "C", "D", O.rest)
    f:segment("euclid side", "E", "F", O.rest)
    f:points(nil, "S", "T")
    if not none then
      f:pointlabel("B", text("h", "$h$"), "right") f:pointlabel("D", text("g", "$g$"), "right")
    end
  end
  if yes(O.statement) then
    local s = statement[kind]
    local low = kind == "vertical" and "D" or kind == "adjacent" and "S" or "E"
    f:tex(("\\node[euclid statement] at ($(%s |- %s)+(0,-0.25)$) {%s: %s};"):format("S", low, f.q.lang == "de" and s[1] or s[2],
      s[3]:format(trim((text("alpha", "\\alpha") or "\\alpha"):gsub("%$", "")), trim((text("beta", "\\beta") or "\\beta"):gsub("%$", "")))))
  end
end }

C.anglesum = { args = 3, known = D.set("exterior;statement"), run = function(f, P, O)
  if cross(P[1], P[2], P[3]) < 0 then P[1], P[2] = P[2], P[1] end
  local A, B, X = P[1], P[2], P[3]
  local text, none = E.labeller(O)
  local w = { angle(B, A, X), angle(A, B, X), angle(A, X, B) }
  local function name(i)
    if none then return nil end
    if f.q.values then return text(angles[i], "$" .. E.degrees(f.q, w[i]) .. "$") end
    return text(angles[i], anglename(P, i))
  end
  local fill = { "euclid first angle", "euclid second angle", "euclid third angle" }
  local function mark(p, v, r, i) f:angle(p, v, r, { text = name(i), fill = fill[i], right = false }) end
  local s = suffix(X)
  mark(B, A, X, 1)
  if yes(O.exterior) then
    -- Aussenwinkel bei B, Parallele zu AC durch B
    local N, S = "N_" .. suffix(B), "R_" .. suffix(B)
    f:lua(("%s = %s:point(1.6)"):format(z(N), f:line(A, B)))
    f:lua(("%s = %s:ll_from(%s).pb"):format(z(S), f:line(A, X), z(B)))
    f:new(N, S)
    mark(X, B, A, 2) mark(A, X, B, 3)
    f:next()
    f:tex("\\tkzDrawLine[euclid helper, add=0 and 0](" .. B .. "," .. S .. ")")
    f:segment("euclid side", B, N)
    f:next()
    mark(N, B, S, 1) mark(S, B, X, 3)
  else
    local V, U = "K_" .. s, "L_" .. s
    f:lua(("%s = %s + 0.6 * (%s - %s)"):format(z(V), z(X), z(A), z(B)))
    f:lua(("%s = %s + 0.6 * (%s - %s)"):format(z(U), z(X), z(B), z(A)))
    f:new(V, U)
    mark(X, B, A, 2) mark(A, X, B, 3)
    f:next()
    f:tex("\\tkzDrawLine[euclid helper, add=0 and 0](" .. V .. "," .. U .. ")")
    f:next()
    mark(V, X, A, 1) mark(B, X, U, 2)
  end
  f.step = 1
  f:tex("\\tkzDrawPolygon" .. opt("euclid side", O.rest) .. "(" .. table.concat(P, ",") .. ")")
  f:points(nil, A, B, X)
  if not none then
    if yes(O.exterior) then
      f:pointname(A, text, "below left")
      f:pointname(B, text, "below")
      f:pointname(X, text, "above")
    else f:vertices(P, text) end
  end
  if yes(O.statement) then
    f.step = f.steps
    local v = {}
    for i = 1, 3 do v[i] = trim((anglename(P, i):gsub("%$", ""))) end
    local t = yes(O.exterior) and "$" .. v[2] .. "'=" .. v[1] .. "+" .. v[3] .. "$" or "$" .. table.concat(v, "+") .. "=180^\\circ$"
    f:tex("\\node[euclid statement] at ($(" .. A .. ")!0.5!(" .. B .. ")+(0,-0.55)$) {" .. t .. "};")
  end
end }

--------------------------------------------------------------------------------
-- Masspfeil
--------------------------------------------------------------------------------
C.measure = { args = 2, known = D.set("offset"), run = function(f, P, O)
  local A, B = P[1], P[2]
  local d = num(O.offset, 0.6)
  local t = O.label
  if t == nil and E.labelmode(O) then t = nil
  elseif t == nil or t == true then t = "$" .. E.length(f.q, dist(A, B)) .. "$"
  elseif f.q.values then t = equals(t, E.length(f.q, dist(A, B))) end
  f:measure(A, B, d, E.sole(O.place, t), O.rest)
end }
