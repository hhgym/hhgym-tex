-- hhgym-euclid-pythagoras.lua -- Satzgruppe des Pythagoras (Bibliothek pythagoras)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Bezeichnungen: rechter Winkel in C, Katheten a = BC und b = AC, Hypotenuse c = AB,
-- Hoehe h = CH, Hypotenusenabschnitte p = HB (an a) und q = AH (an b).
local E = require("hhgym-euclid")
local K = require("hhgym-base")
local D = require("hhgym-base-draw")
local key, suffix, number, short, opt = E.key, E.suffix, E.number, E.short, E.opt
local dist, dir, cross, angle = E.dist, E.dir, E.cross, E.angle
local num, trim = D.reader("hhgym-euclid").num, K.trim
local rad, deg, abs, min, max, sqrt = math.rad, math.deg, math.abs, math.min, math.max, math.sqrt
local fill, outline, eq, inner, equals = E.fill, E.outline, E.eq, E.inner, E.equals
local C, T = E.commands, E.texts
local function fail(s) error(s, 0) end
local function z(n) return "z." .. key(n) end
local function given(v) return v ~= nil and v ~= true and tostring(v) or nil end

--------------------------------------------------------------------------------
-- Rechnen im rechtwinkligen Dreieck
--------------------------------------------------------------------------------
-- Regel: Ziel, gebrauchte Groessen, Formel, Rechnung. Die erste passende Regel gilt.
local rules = {
  { "c", "ab", "\\sqrt{a^2+b^2}", function(v) return sqrt(v.a ^ 2 + v.b ^ 2) end },
  { "a", "bc", "\\sqrt{c^2-b^2}", function(v) return sqrt(v.c ^ 2 - v.b ^ 2) end },
  { "b", "ac", "\\sqrt{c^2-a^2}", function(v) return sqrt(v.c ^ 2 - v.a ^ 2) end },
  { "c", "pq", "p+q", function(v) return v.p + v.q end },
  { "q", "cp", "c-p", function(v) return v.c - v.p end },
  { "p", "cq", "c-q", function(v) return v.c - v.q end },
  { "p", "ac", "\\frac{a^2}{c}", function(v) return v.a ^ 2 / v.c end },
  { "q", "bc", "\\frac{b^2}{c}", function(v) return v.b ^ 2 / v.c end },
  { "a", "cp", "\\sqrt{c\\cdot p}", function(v) return sqrt(v.c * v.p) end },
  { "b", "cq", "\\sqrt{c\\cdot q}", function(v) return sqrt(v.c * v.q) end },
  { "h", "pq", "\\sqrt{p\\cdot q}", function(v) return sqrt(v.p * v.q) end },
  { "p", "hq", "\\frac{h^2}{q}", function(v) return v.h ^ 2 / v.q end },
  { "q", "hp", "\\frac{h^2}{p}", function(v) return v.h ^ 2 / v.p end },
  { "c", "ap", "\\frac{a^2}{p}", function(v) return v.a ^ 2 / v.p end },
  { "c", "bq", "\\frac{b^2}{q}", function(v) return v.b ^ 2 / v.q end },
  { "p", "ah", "\\sqrt{a^2-h^2}", function(v) return sqrt(v.a ^ 2 - v.h ^ 2) end },
  { "q", "bh", "\\sqrt{b^2-h^2}", function(v) return sqrt(v.b ^ 2 - v.h ^ 2) end },
  { "p", "aq", "-\\frac{q}{2}+\\sqrt{\\frac{q^2}{4}+a^2}", function(v) return -v.q / 2 + sqrt(v.q ^ 2 / 4 + v.a ^ 2) end },
  { "q", "bp", "-\\frac{p}{2}+\\sqrt{\\frac{p^2}{4}+b^2}", function(v) return -v.p / 2 + sqrt(v.p ^ 2 / 4 + v.b ^ 2) end },
  { "q", "ch", "\\frac{c}{2}+\\sqrt{\\frac{c^2}{4}-h^2}", function(v) return v.c / 2 + sqrt(v.c ^ 2 / 4 - v.h ^ 2) end },
}
local quantities = { "a", "b", "c", "h", "p", "q" }
-- zwei Angaben -> alle Groessen und die benutzten Regeln; nil ohne Angaben
local function solve(O)
  local v, n, how = {}, 0, {}
  for _, k in ipairs(quantities) do
    if O[k] ~= nil then
      v[k], n = num(O[k]) or fail(k .. ": Zahl erwartet"), n + 1
      if v[k] <= 0 then fail(k .. " muss positiv sein") end
    end
  end
  if n == 0 then return nil end
  if n ~= 2 then fail("Genau zwei Angaben erwartet, zum Beispiel a=3, b=4 oder c=5, h=2") end
  local found = true
  while found do
    found = false
    for _, r in ipairs(rules) do
      local x, y = r[2]:sub(1, 1), r[2]:sub(2, 2)
      if not v[r[1]] and v[x] and v[y] then
        local w = r[4](v)
        if w ~= w or w <= 1e-9 then fail("Mit diesen Angaben gibt es kein rechtwinkliges Dreieck") end
        v[r[1]], found = w, true
        how[#how + 1] = r
        break
      end
    end
  end
  return v, how
end

--------------------------------------------------------------------------------
-- gemeinsame Teile
--------------------------------------------------------------------------------
-- find={c,h} -> Menge
local function set(v)
  local s = {}
  if type(v) == "string" and K.bool(v, true) then for _, n in ipairs(K.splittop(K.stripbraces(v))) do s[trim(n)] = true end end
  return s
end
local function square2(q, x) return E.show(q, x) .. (q.unit ~= "" and "\\,\\mathrm{" .. q.unit .. "}^2" or "") end
-- Text einer Groesse k: eigener Text oder $base$, dazu Zahlenwert, Fragezeichen oder Loesung
local function quantity(f, text, find, k, base, val, show)
  local own = text(k, "$" .. base .. "$")
  if not own then return nil end
  if find[k] then return equals(own, f.q.solutions and "\\textcolor{red!75!black}{" .. val .. "}" or "{?}") end
  if show == nil then show = f.q.values end
  return show and equals(own, val) or own
end
-- Dreieck mit rechtem Winkel in P[3], Hypotenuse waagerecht (rotate dreht)
local keys = "a;b;c;h;p;q;at;rotate;angles;points;mark right angle;statement"
local function build(f, P, O, a, b)
  local v = solve(O)
  local there = 0
  for _, n in ipairs(P) do if E.point(n) then there = there + 1 end end
  if not v and there == 3 then
    if abs(angle(P[1], P[3], P[2]) - 90) > 0.05 then fail("Der rechte Winkel muss bei " .. P[3] .. " liegen") end
    return
  end
  if not v and there > 0 then fail("Von den Punkten " .. table.concat(P, ", ") .. " gibt es nur " .. there) end
  v = v or solve({ a = a, b = b })
  local w = num(O.rotate, 0)
  f:lua(z(P[1]) .. " = " .. E.origin(O))
  if w == 0 then
    f:lua(("%s = %s + point:new(%s, 0)"):format(z(P[2]), z(P[1]), number(v.c)))
    f:lua(("%s = %s + point:new(%s, %s)"):format(z(P[3]), z(P[1]), number(v.q), number(v.h)))
  else
    f:lua(("%s = %s + point:polar_deg(%s, %s)"):format(z(P[2]), z(P[1]), number(v.c), number(w)))
    f:lua(("%s = %s + point:polar_deg(%s, %s)"):format(z(P[3]), z(P[1]), number(v.b), number(w + deg(math.atan(v.a, v.b)))))
  end
  f:new(P[1], P[2], P[3])
end
local function foot(f, P)
  local H = "H_" .. suffix(P[3])
  f:lua(z(H) .. " = " .. f:line(P[1], P[2]) .. ":projection(" .. z(P[3]) .. ")")
  f:new(H)
  return H
end
-- Optionen fuer E.dressed: nur Seiten in given/find, Texte in hide weglassen
local function plain(O, find, hide)
  local pick = {}
  for _, k in ipairs({ "a", "b", "c" }) do if find[k] then pick[#pick + 1] = k end end
  local o = { find = #pick > 0 and table.concat(pick, ",") or false, statement = "false" }
  if O.given == true or O.given == "true" then
    local t = {}
    for _, k in ipairs({ "a", "b", "c" }) do if O[k] ~= nil then t[#t + 1] = k end end
    o.given = #t > 0 and table.concat(t, ",") or false
  end
  if hide then
    local mode = E.labelmode(O)
    if not mode then
      local t = {}
      for _, k in ipairs(hide) do t[#t + 1] = k .. "=" end
      o.labels = table.concat(t, ",") .. (type(O.labels) == "string" and O.labels:find("=") and "," .. O.labels or "")
    end
  end
  return setmetatable(o, { __index = O })
end
local function sidenames(P)
  return inner(E.sidename(P, 1)), inner(E.sidename(P, 2)), inner(E.sidename(P, 3))
end
local function ends(P, i) return P[i % 3 + 1], P[(i + 1) % 3 + 1] end
-- Quadrat ueber der Seite i nach aussen: Ecken S_BA (an B) und S_CA (an C) ueber BC
local function squareon(f, P, i)
  local J, L = ends(P, i)
  local s = ("(%s - %s) * point:new(0, %s)"):format(z(L), z(J), cross(P[1], P[2], P[3]) > 0 and "-1" or "1")
  local U, V = "S_" .. suffix(J, P[i]), "S_" .. suffix(L, P[i])
  f:lua(z(U) .. " = " .. z(J) .. " + " .. s)
  f:lua(z(V) .. " = " .. z(L) .. " + " .. s)
  f:new(U, V)
  return U, V
end
local function node(f, x, y, t, style) if t then f:tex(("\\node%s at (%s,%s) {%s};"):format(opt(style or "euclid label"), short(x, 3), short(y, 3), t)) end end
local function middle(f, list, t, style)
  local x, y = 0, 0
  for _, n in ipairs(list) do local p = E.point(n) x, y = x + p.re / #list, y + p.im / #list end
  node(f, x, y, t, style)
end
-- Text an UV auf der Seite des Punktes X; Text mit Zahl laeuft an der Strecke entlang
local function inside(f, U, V, t, X, long)
  if not t then return end
  if not long then
    if cross(U, V, X) < 0 then U, V = V, U end
    f:segmentlabel(U, V, t)
    return
  end
  if E.point(U).re > E.point(V).re + 1e-6 then U, V = V, U end
  f:tex(("\\path (%s) -- node%s {%s} (%s);"):format(U, opt("euclid label", "sloped", cross(U, V, X) > 0 and "above" or "below"), t, V))
end
-- Seitentexte im Dreieck, weil aussen Flaechen liegen; only = Menge der Seiten
local function sidetexts(f, P, text, find, only)
  for i, k in ipairs({ "a", "b", "c" }) do
    if not only or only[k] then
      local J, L = ends(P, i)
      inside(f, J, L, quantity(f, text, find, k, inner(E.sidename(P, i)), E.length(f.q, dist(J, L))), P[i], f.q.values or find[k])
    end
  end
end
-- Text einer Flaeche: mit values nur der Wert
local function areatext(f, text, find, k, base, x, side)
  if f.q.values and not find[side or k] and not find[k] then return text(k, "$" .. square2(f.q, x) .. "$") end
  return quantity(f, text, find, k, base, square2(f.q, x), false)
end
-- Bogen von J nach L ueber der Strecke JL, side = 1 links, -1 rechts; ohne Anfangspunkt
local function halfarc(J, L, side)
  local w = deg(dir(J, L)) + 180
  return ("arc[start angle=%s, end angle=%s, radius=%s]"):format(short(w, 3), short(w - side * 180, 3), short(dist(J, L) / 2, 4))
end
local function sum(q, x, y, s) -- "9+16=25" in der Schreibweise der Sprache
  local function r(u) return tonumber(short(u, q.digits)) end
  local exact = abs(r(x) - x) + abs(r(y) - y) + abs(r(s) - s) < 1e-7
  return E.show(q, x) .. "+" .. E.show(q, y) .. (exact and "=" or "\\approx ") .. E.show(q, s)
end

--------------------------------------------------------------------------------
-- Satz des Pythagoras, Kathetensatz, Hoehensatz
--------------------------------------------------------------------------------
-- Figur ueber der Seite i: Quadrat, Halbkreis oder regelmaessiges n-Eck. Ergibt die Liste
-- der Ecken, die Flaeche und den Ort des Textes.
local function shapeon(f, P, i, shape, style)
  local J, L = ends(P, i)
  local s = dist(J, L)
  local right = cross(P[1], P[2], P[3]) > 0 and -1 or 1
  if shape == 4 then
    local U, V = squareon(f, P, i)
    fill(f, style, J, L, V, U)
    outline(f, "euclid side", J, L, V, U)
    return { J, L, V, U }, s * s
  elseif shape == "semicircle" then
    local arc = halfarc(J, L, right)
    f:tex(("\\filldraw%s (%s) %s -- cycle;"):format(opt("euclid side", style), J, arc))
    local w = dir(J, L) + right * math.pi / 2
    local A, B = E.point(J), E.point(L)
    return { J, L }, math.pi * s * s / 8, (A.re + B.re) / 2 + 0.25 * s * math.cos(w), (A.im + B.im) / 2 + 0.25 * s * math.sin(w), s / 2, w
  end
  local list = { J, L }
  for k = 1, shape - 2 do
    local U, V = list[#list - 1], list[#list]
    local X = "S_" .. suffix(P[i]) .. k
    f:lua(("%s = %s + (%s - %s) * point:polar_deg(1, %s)"):format(z(X), z(V), z(V), z(U), number(right * 360 / shape)))
    f:new(X)
    list[#list + 1] = X
  end
  fill(f, style, table.unpack(list))
  outline(f, "euclid side", table.unpack(list))
  return list, shape * s * s / (4 * math.tan(math.pi / shape))
end
local shapes = { square = 4, triangle = 3, pentagon = 5, hexagon = 6, semicircle = "semicircle" }

C.pythagoras = { args = 3, free = true, known = D.set(keys .. ";theorem;leg;shape;grid"), run = function(f, P, O)
  local q = f.q
  local theorem = given(O.theorem) or "pythagoras"
  if theorem ~= "pythagoras" and theorem ~= "leg" and theorem ~= "altitude" then fail("theorem: pythagoras, leg oder altitude, nicht " .. theorem) end
  local shape = shapes[given(O.shape) or "square"] or num(O.shape)
  if not shape or shape ~= "semicircle" and (shape < 3 or shape > 12 or shape ~= math.floor(shape)) then
    fail("shape: square, semicircle, triangle, pentagon, hexagon oder eine Eckenzahl von 3 bis 12") end
  if theorem ~= "pythagoras" and shape ~= 4 then fail("shape gibt es nur bei theorem=pythagoras") end
  local big = q.values or O.find ~= nil               -- Platz fuer die Zahlen
  local wide = big and theorem == "altitude"
  build(f, P, O, wide and "2.7" or big and "2.4" or "1.8", wide and "3.6" or big and "3.2" or "2.4")
  local A, B, X = P[1], P[2], P[3]
  local a, b, c = sidenames(P)
  local text = E.labeller(O)
  local find = set(O.find)
  local s = { dist(B, X), dist(X, A), dist(A, B) }
  local all = { A, B, X }

  if theorem == "pythagoras" then
    E.dressed(f, P, plain(O, find, { "a", "b", "c" }))
    sidetexts(f, P, text, find)
    local area = {}
    local n, k = { a, b, c }, { "a", "b", "c" }
    for _, i in ipairs({ 1, 2, 3 }) do
      if i ~= 2 then f:next() end
      local list, F, x, y, r, w = shapeon(f, P, i, shape, "euclid area " .. i)
      area[i] = F
      if K.bool(O.grid, false) then
        if shape ~= 4 then fail("grid gibt es nur bei Quadraten") end
        local m = math.floor(s[i] + 0.5)
        if abs(m - s[i]) > 1e-6 then fail("grid braucht ganzzahlige Seitenlaengen, zum Beispiel a=3, b=4") end
        if m > 1 then
          f:tex(("\\foreach \\i in {1,...,%d} \\draw[euclid grid] ($(%s)!\\i/%d!(%s)$) -- ($(%s)!\\i/%d!(%s)$) ($(%s)!\\i/%d!(%s)$) -- ($(%s)!\\i/%d!(%s)$);")
            :format(m - 1, list[1], m, list[2], list[4], m, list[3], list[1], m, list[4], list[2], m, list[3]))
        end
      end
      local base = shape == 4 and n[i] .. "^2" or "F_" .. (#n[i] > 1 and "{" .. n[i] .. "}" or n[i])
      local t = areatext(f, text, find, k[i] .. "2", base, F, k[i])
      if x then node(f, x, y, t) else middle(f, list, t, K.bool(O.grid, false) and "euclid measure label" or nil) end
      for _, p in ipairs(list) do all[#all + 1] = p end
      if find[k[i]] then f:segment("euclid find", ends(P, i)) end
      if r then
        local id = "top" .. i
        all[id] = { (E.point(list[1]).im + E.point(list[2]).im) / 2 + r * min(0, math.sin(w)) }
      end
    end
    f:points(nil, A, B, X)
    local low = math.huge
    for i = 1, 3 do if all["top" .. i] then low = min(low, all["top" .. i][1]) end end
    local pts = math.huge
    for _, p in ipairs(all) do pts = min(pts, E.point(p).im) end
    local lines = { shape == 4 and "$" .. a .. "^2+" .. b .. "^2=" .. c .. "^2$" or
      "$F_{" .. a .. "}+F_{" .. b .. "}=F_{" .. c .. "}$" }
    if q.values and next(find) == nil then lines[2] = "$" .. sum(q, area[1], area[2], area[3]) .. "$" end
    E.below(f, O, all, lines, 0.4 + max(0, pts - low))
    return
  end

  local H = foot(f, P)
  local p, r, h = dist(H, B), dist(A, H), dist(X, H)
  E.dressed(f, P, plain(O, find, { "a", "b", "c" }))
  E.square(f, A, H, X, 0.3)
  f:segment("euclid line", X, H)
  local lines
  if theorem == "leg" then
    local leg = given(O.leg) or "a"
    if leg ~= "a" and leg ~= "b" and leg ~= "both" then fail("leg: a, b oder both") end
    local U, V = squareon(f, P, 3)                    -- S_AC, S_BC
    local W = "K_" .. suffix(X)
    f:lua(z(W) .. " = " .. z(H) .. " + " .. z(U) .. " - " .. z(A))
    f:new(W)
    all[#all + 1] = U all[#all + 1] = V
    -- die Hoehe braucht der Satz nicht: Text nur auf Wunsch
    if text("h") or find.h then f:segmentlabel(X, H, quantity(f, text, find, "h", "h", E.length(q, h)), B) end
    sidetexts(f, P, text, find, { a = leg ~= "b" or find.a, b = leg ~= "a" or find.b })
    lines = {}
    for _, d in ipairs({ { "a", 1, B, V, p, "p", a, A }, { "b", 2, A, U, r, "q", b, B } }) do
      if leg == d[1] or leg == "both" then
        f:next()
        local i = d[2]
        local list = shapeon(f, P, i, 4, "euclid area " .. i)
        for _, n in ipairs(list) do all[#all + 1] = n end
        middle(f, list, areatext(f, text, find, d[1] .. "2", d[7] .. "^2", s[i] ^ 2, d[1]))
        f:next()
        fill(f, "euclid area " .. i, H, d[3], d[4], W)
        outline(f, "euclid side", H, d[3], d[4], W)
        middle(f, { H, d[3], d[4], W }, areatext(f, text, find, "c" .. d[6], c .. "\\cdot " .. d[6], s[3] * d[5], d[1]))
        if leg ~= "both" or d[1] == "a" then f:segmentlabel(d[3], d[4], quantity(f, text, find, "c", c, E.length(q, s[3])), H) end
        lines[#lines + 1] = d[7] .. "^2=" .. c .. "\\cdot " .. d[6]
      end
    end
    f.step = 1
    outline(f, "euclid helper", A, B, V, U)
    f.step = f.steps
    local at = big and U or X                         -- Zahlen stehen unter der Hypotenuse
    if leg ~= "b" or text("p") or find.p then inside(f, H, B, quantity(f, text, find, "p", "p", E.length(q, p)), at, big) end
    if leg ~= "a" or text("q") or find.q then inside(f, A, H, quantity(f, text, find, "q", "q", E.length(q, r)), at, big) end
    f.step = f.steps
    f:points(nil, A, B, X, H)
    lines = { "$" .. table.concat(lines, ",\\quad ") .. "$" }
  else
    -- Quadrat ueber h zur Seite von B, Rechteck q mal p unter AH
    local U, V, M, N = "S_H", "S_" .. suffix(X), "K_" .. suffix(A), "K_H"
    local t = cross(A, B, X) > 0 and 1 or -1
    f:lua(("%s = %s + (%s - %s) * point:new(0, %d)"):format(z(U), z(H), z(X), z(H), -t))
    f:lua(("%s = %s + (%s - %s) * point:new(0, %d)"):format(z(V), z(X), z(X), z(H), -t))
    f:lua(("%s = %s + (%s - %s) * point:new(0, %d)"):format(z(M), z(A), z(B), z(H), -t))
    f:lua(("%s = %s + (%s - %s) * point:new(0, %d)"):format(z(N), z(H), z(B), z(H), -t))
    f:new(U, V, M, N)
    for _, n in ipairs({ U, V, M, N }) do all[#all + 1] = n end
    local wish = {}
    for _, k in ipairs({ "a", "b", "c" }) do wish[k] = text(k) or find[k] end
    f:segmentlabel(X, H, quantity(f, text, find, "h", "h", E.length(q, h)), B, nil, big and "0.65" or nil)
    local tp = quantity(f, text, find, "p", "p", E.length(q, p))
    if tp and (q.values or find.p) then f:measure(H, B, 0.55 * t, tp) else f:segmentlabel(H, B, tp, X, nil, "0.65") end
    f:segmentlabel(A, H, quantity(f, text, find, "q", "q", E.length(q, r)), X)
    f:next()
    fill(f, "euclid area 1", H, U, V, X)
    outline(f, "euclid side", H, U, V, X)
    f:segment("euclid side", X, B) f:segment("euclid side", A, B)
    sidetexts(f, P, text, find, wish)
    middle(f, { X, U, V, V }, areatext(f, text, find, "h2", "h^2", h * h, "h"))
    f:next()
    fill(f, "euclid area 1", A, H, N, M)
    outline(f, "euclid side", A, H, N, M)
    middle(f, { A, H, N, M }, areatext(f, text, find, "pq", "p\\cdot q", p * r, "h"))
    f:segmentlabel(A, M, text("p'", "$p$"), H)
    f:points(nil, A, B, X, H)
    lines = { "$h^2=p\\cdot q$" }
  end
  f:pointname(H, function(k, d) if k == H then return text("H", d and "$H$") end return text(k, d) end, E.side(dir(X, H) + rad(theorem ~= "leg" and 45 or big and 135 or O.leg ~= "b" and -45 or 45)))
  E.below(f, O, all, lines, 0.4)
end }

--------------------------------------------------------------------------------
-- Beweise
--------------------------------------------------------------------------------
-- Punkte aus einer Liste { name, x, y } relativ zu o
local function points(f, o, list)
  for _, p in ipairs(list) do
    f:lua(("%s = %s + point:new(%s, %s)"):format(z(p[1]), z(o), number(p[2]), number(p[3])))
    f:new(p[1])
  end
end
local proofs = {}
-- Ergaenzungsbeweis: zwei Quadrate mit der Seite a+b
function proofs.rearrangement(f, O, a, b, text)
  local s = a + b
  local d = s + num(O.gap, 1)
  f:lua("z.P_1 = " .. E.origin(O)) f:new("P_1")
  points(f, "P_1", { { "P_2", s, 0 }, { "P_3", s, s }, { "P_4", 0, s }, { "Q_1", a, 0 }, { "Q_2", s, a }, { "Q_3", b, s }, { "Q_4", 0, b } })
  points(f, "P_1", { { "R_1", d, 0 }, { "R_2", d + s, 0 }, { "R_3", d + s, s }, { "R_4", d, s }, { "T_1", d + a, 0 }, { "T_2", d + s, a },
    { "T_3", d + a, s }, { "T_4", d, a }, { "T_5", d + a, a } })
  local function t(k, v) return text(k, "$" .. v .. "$") end
  for _, l in ipairs({ { "Q_4", "P_1", "Q_1" }, { "Q_1", "P_2", "Q_2" }, { "Q_2", "P_3", "Q_3" }, { "Q_3", "P_4", "Q_4" } }) do
    fill(f, "euclid proof triangle", table.unpack(l)) end
  outline(f, "euclid side", "P_1", "P_2", "P_3", "P_4")
  f:segmentlabel("P_1", "Q_1", t("a", "a"), "P_4") f:segmentlabel("Q_1", "P_2", t("b", "b"), "P_4")
  f:segmentlabel("P_2", "Q_2", t("a", "a"), "P_1") f:segmentlabel("Q_2", "P_3", t("b", "b"), "P_1")
  f:next()
  fill(f, "euclid area 3", "Q_1", "Q_2", "Q_3", "Q_4")
  outline(f, "euclid side", "Q_1", "Q_2", "Q_3", "Q_4")
  middle(f, { "Q_1", "Q_3" }, t("c2", "c^2"))
  f:segmentlabel("Q_4", "Q_1", t("c", "c"), "P_1") f:segmentlabel("Q_3", "Q_4", t("c", "c"), "P_4")
  f:next()
  for _, l in ipairs({ { "T_1", "R_2", "T_2" }, { "T_2", "T_5", "T_1" }, { "T_4", "T_5", "T_3" }, { "T_3", "R_4", "T_4" } }) do
    fill(f, "euclid proof triangle", table.unpack(l)) end
  f:segment("euclid side", "T_1", "T_2") f:segment("euclid side", "T_4", "T_3")
  fill(f, "euclid area 1", "R_1", "T_1", "T_5", "T_4") fill(f, "euclid area 2", "T_5", "T_2", "R_3", "T_3")
  outline(f, "euclid side", "R_1", "T_1", "T_5", "T_4") outline(f, "euclid side", "T_5", "T_2", "R_3", "T_3")
  outline(f, "euclid side", "R_1", "R_2", "R_3", "R_4")
  middle(f, { "R_1", "T_5" }, t("a2", "a^2")) middle(f, { "T_5", "R_3" }, t("b2", "b^2"))
  f:segmentlabel("R_1", "T_1", t("a", "a"), "R_4") f:segmentlabel("T_1", "R_2", t("b", "b"), "R_4")
  f:segmentlabel("R_2", "T_2", t("a", "a"), "R_1") f:segmentlabel("T_2", "R_3", t("b", "b"), "R_1")
  return { "P_1", "R_2" }, { "$(a+b)^2=4\\cdot\\tfrac12\\,ab+c^2=4\\cdot\\tfrac12\\,ab+a^2+b^2$", "$\\Rightarrow\\quad a^2+b^2=c^2$" }, 0.7
end
-- vier Dreiecke im Quadrat ueber c
function proofs.difference(f, O, a, b, text)
  if b < a then fail("difference braucht a <= b") end
  local c = sqrt(a * a + b * b)
  f:lua("z.A = " .. E.origin(O)) f:new("A")
  points(f, "A", { { "B", c, 0 }, { "C", c, c }, { "D", 0, c } })
  -- rechte Winkel: b von A aus entlang der schraegen Seite, dann jeweils um 90 Grad gedreht
  f:lua(("z.E = z.A + point:new(%s, %s)"):format(number(b * b / c), number(a * b / c)))
  f:lua("z.F = z.B + (z.E - z.A) * point:new(0, 1)")
  f:lua("z.G = z.C - (z.E - z.A)")
  f:lua("z.K = z.D - (z.E - z.A) * point:new(0, 1)")
  f:new("E", "F", "G", "K")
  local function t(k, v) return text(k, "$" .. v .. "$") end
  fill(f, "euclid area 3", "A", "B", "C", "D")
  outline(f, "euclid side", "A", "B", "C", "D")
  f:segmentlabel("A", "B", t("c", "c"), "D") f:segmentlabel("B", "C", t("c", "c"), "A")
  f:next()
  for _, l in ipairs({ { "A", "B", "E" }, { "B", "C", "F" }, { "C", "D", "G" }, { "D", "A", "K" } }) do
    fill(f, "euclid proof triangle", table.unpack(l)) outline(f, "euclid side", table.unpack(l)) end
  E.square(f, "A", "E", "B", min(0.3, 0.35 * a))
  f:segmentlabel("A", "E", t("b", "b"), "K") f:segmentlabel("E", "B", t("a", "a"), "F")
  if b - a > 0.05 then
    f:next()
    fill(f, "euclid area 1", "E", "F", "G", "K") outline(f, "euclid side", "E", "F", "G", "K")
    middle(f, { "E", "G" }, b - a > 0.8 and t("d2", "(b-a)^2") or text("d2"), "euclid tick label")
  end
  return { "A", "B" }, { "$c^2=4\\cdot\\tfrac12\\,ab+(b-a)^2=a^2+b^2$" }, 0.7
end
-- Garfield: Trapez aus zwei gleichen und einem gleichschenkligen Dreieck
function proofs.garfield(f, O, a, b, text)
  f:lua("z.A = " .. E.origin(O)) f:new("A")
  points(f, "A", { { "B", a + b, 0 }, { "C", a + b, b }, { "D", 0, a }, { "M", b, 0 } })
  local function t(k, v) return text(k, "$" .. v .. "$") end
  fill(f, "euclid proof triangle", "A", "M", "D") outline(f, "euclid side", "A", "M", "D")
  E.square(f, "M", "A", "D", 0.3)
  f:segmentlabel("A", "M", t("b", "b"), "D") f:segmentlabel("A", "D", t("a", "a"), "M") f:segmentlabel("M", "D", t("c", "c"), "A")
  f:next()
  fill(f, "euclid proof triangle", "M", "B", "C") outline(f, "euclid side", "M", "B", "C")
  E.square(f, "C", "B", "M", 0.3)
  f:segmentlabel("M", "B", t("a", "a"), "C") f:segmentlabel("B", "C", t("b", "b"), "M") f:segmentlabel("M", "C", t("c", "c"), "B")
  f:next()
  fill(f, "euclid area 3", "D", "M", "C") outline(f, "euclid side", "D", "M", "C")
  E.square(f, "C", "M", "D", 0.3)
  middle(f, { "D", "M", "C" }, t("c2", "\\tfrac12\\,c^2"))
  return { "A", "B" }, { "$\\tfrac12\\,(a+b)\\,(a+b)=2\\cdot\\tfrac12\\,ab+\\tfrac12\\,c^2$", "$\\Rightarrow\\quad a^2+b^2=c^2$" }, 0.75
end
local function base(f, O, a, b) -- Dreieck ABC, Hypotenuse unten
  build(f, { "A", "B", "C" }, setmetatable({ a = tostring(a), b = tostring(b) }, { __index = O }))
end
local bare = { "A", "B", "C" }
-- Euklid: gleich grosse Dreiecke ueber Quadrat und Rechteck
function proofs.euclid(f, O, a, b, text)
  base(f, O, a, b)
  local function t(k, v) return text(k, "$" .. v .. "$") end
  local BA, CA = squareon(f, bare, 1)
  local CB, AB = squareon(f, bare, 2)
  local AC, BC = squareon(f, bare, 3)
  local H = foot(f, bare)
  f:lua("z.K_C = z.H_C + z.S_AC - z.A") f:new("K_C")
  local function frame()
    outline(f, "euclid side", "B", "C", CA, BA) outline(f, "euclid side", "C", "A", AB, CB)
    outline(f, "euclid side", "A", "B", BC, AC) outline(f, "euclid side", "A", "B", "C")
  end
  local function lines()
    f:segment("euclid line", "C", "K_C")
    f:segment("euclid helper", "A", BA) f:segment("euclid helper", "C", BC)
  end
  frame()
  f:next()
  fill(f, "euclid first angle", "A", "B", BA) fill(f, "euclid second angle", BC, "B", "C")
  frame() lines()
  f:next()
  fill(f, "euclid area 1", "B", "C", CA, BA) fill(f, "euclid area 1", H, "B", BC, "K_C")
  fill(f, "euclid first angle, opacity=.5", "A", "B", BA) fill(f, "euclid second angle, opacity=.5", BC, "B", "C")
  frame() lines()
  middle(f, { "B", CA }, t("a2", "a^2")) middle(f, { H, BC }, t("cp", "c\\cdot p"))
  f:next()
  fill(f, "euclid area 2", "C", "A", AB, CB) fill(f, "euclid area 2", H, "A", AC, "K_C")
  middle(f, { "A", CB }, t("b2", "b^2")) middle(f, { H, AC }, t("cq", "c\\cdot q"))
  frame() lines()
  f:points(nil, "A", "B", "C")
  f:vertices(bare, text)
  return { "A", "B", AC, BC }, { "$a^2=c\\cdot p,\\quad b^2=c\\cdot q$", "$a^2+b^2=c\\cdot(p+q)=c^2$" }, 0.35
end
-- Perigal: Quadrat ueber b in vier gleiche Teile zerlegt, dazu das Quadrat ueber a
function proofs.perigal(f, O, a, b, text)
  if b < a then fail("perigal braucht a <= b") end
  base(f, O, a, b)
  local function t(k, v) return text(k, "$" .. v .. "$") end
  local BA, CA = squareon(f, bare, 1)
  local CB, AB = squareon(f, bare, 2)
  local AC, BC = squareon(f, bare, 3)
  f:lua("z.O = " .. f:line("A", CB) .. ":midpoint()")
  f:lua("z.X_1 = z.O + 0.5 * (z.B - z.A)") f:lua("z.X_2 = z.O + (z.B - z.A) * point:new(0, 0.5)")
  f:lua("z.X_3 = 2 * z.O - z.X_1") f:lua("z.X_4 = 2 * z.O - z.X_2")
  f:new("O", "X_1", "X_2", "X_3", "X_4")
  -- Ecke des Quadrats im Feld zwischen X_k und X_(k+1); die Teile werden nur verschoben
  local target = { AC, BC, "B", "A" }
  local corner = {}
  for k = 1, 4 do
    local U = "X_" .. k
    for _, V in ipairs({ "A", "C", CB, AB }) do
      local w = (deg(dir("O", V) - dir("O", U)) + 720) % 360
      if w > -1e-6 and w < 90 - 1e-6 then corner[k] = V end
    end
    f:lua(("z.W_%d = %s + %s - z.O"):format(k, z(corner[k]), z(target[k])))
    f:lua(("z.N_%d = %s + z.X_%d - z.O"):format(k, z(target[k]), k))
    f:new("W_" .. k, "N_" .. k)
  end
  fill(f, "euclid area 1", "B", "C", CA, BA) fill(f, "euclid area 2", "C", "A", AB, CB)
  outline(f, "euclid side", "B", "C", CA, BA) outline(f, "euclid side", "C", "A", AB, CB)
  outline(f, "euclid side", "A", "B", BC, AC) outline(f, "euclid side", "A", "B", "C")
  f:next()
  f:segment("euclid side", "X_1", "X_3") f:segment("euclid side", "X_2", "X_4")
  for k = 1, 4 do middle(f, { "O", "X_" .. k, corner[k], "X_" .. k % 4 + 1 }, text(tostring(k), tostring(k))) end
  middle(f, { "B", CA }, text("5", "5"))
  f:next()
  for k = 1, 4 do
    local l = { target[k], "N_" .. k, "W_" .. k, "N_" .. (k % 4 + 1) }
    -- N_(k+1) liegt auf der anderen Seite der Ecke: eigener Punkt fuer den zweiten Schenkel
    l[4] = nil
    f:lua(("z.V_%d = %s + z.X_%d - z.O"):format(k, z(target[k]), k % 4 + 1))
    f:new("V_" .. k)
    l[4] = "V_" .. k
    fill(f, "euclid area 2", table.unpack(l)) outline(f, "euclid side", table.unpack(l))
    middle(f, l, text(tostring(k), tostring(k)))
  end
  f:next()
  fill(f, "euclid area 1", "W_1", "W_2", "W_3", "W_4") outline(f, "euclid side", "W_1", "W_2", "W_3", "W_4")
  middle(f, { "W_1", "W_3" }, text("5", "5"))
  f:points(nil, "A", "B", "C")
  f:vertices(bare, text)
  return { "A", "B", AC, BC }, { "$a^2+b^2=c^2$" }, 0.35
end
-- Aehnlichkeit: die Hoehe teilt das Dreieck in zwei aehnliche
function proofs.similarity(f, O, a, b, text)
  base(f, O, a, b)
  local function t(k, v) return text(k, "$" .. v .. "$") end
  local H = foot(f, bare)
  f:points(nil, "A", "B", "C")
  outline(f, "euclid side", "A", "B", "C")
  E.square(f, "A", "C", "B", 0.35)
  f:segmentlabel("B", "C", t("a", "a"), "A") f:segmentlabel("A", "C", t("b", "b"), "B")
  f:next()
  fill(f, "euclid area 1", H, "B", "C") fill(f, "euclid area 2", "A", H, "C")
  f:angle("B", "A", "C", { text = t("alpha", "\\alpha"), fill = "euclid second angle" })
  f:angle("B", "C", H, { text = t("alpha", "\\alpha"), fill = "euclid second angle" })
  f:angle("A", "B", "C", { text = t("beta", "\\beta"), fill = "euclid first angle" })
  f:angle("A", "C", H, { text = t("beta", "\\beta"), fill = "euclid first angle" })
  outline(f, "euclid side", "A", "B", "C") f:segment("euclid line", "C", H)
  E.square(f, "B", H, "C", 0.25)
  f:segmentlabel(H, "B", t("p", "p"), "C") f:segmentlabel("A", H, t("q", "q"), "C")
  f:points(nil, "A", "B", "C", H)
  f:vertices(bare, text)
  f:pointlabel(H, t("H", "H"), "below")
  return bare, { "$\\dfrac{a}{c}=\\dfrac{p}{a}\\ \\Rightarrow\\ a^2=c\\cdot p,\\qquad \\dfrac{b}{c}=\\dfrac{q}{b}\\ \\Rightarrow\\ b^2=c\\cdot q$",
    "$a^2+b^2=c\\cdot(p+q)=c^2$" }, 0.75
end
C.pythagorasproof = { raw = true, known = D.set("a;b;at;rotate;gap;statement"), run = function(f, arg, O)
  local kind = trim(arg)
  local run = proofs[kind] or fail("Beweis " .. kind .. " unbekannt (rearrangement, difference, euclid, perigal, garfield, similarity)")
  local big = kind == "garfield" or kind == "similarity"
  local flat = kind == "rearrangement" or kind == "difference" or kind == "garfield"
  if flat and O.rotate ~= nil then fail("rotate gibt es nur bei euclid, perigal und similarity") end
  local a = num(O.a, kind == "rearrangement" and 0.9 or kind == "similarity" and 3 or kind == "garfield" and 1.6 or kind == "difference" and 1.2 or 1.5)
  local b = num(O.b, kind == "rearrangement" and 1.8 or kind == "similarity" and 4 or big and 2.6 or kind == "difference" and 2.6 or 2.3)
  if a <= 0 or b <= 0 then fail("a und b muessen positiv sein") end
  local text = E.labeller(O)
  local all, lines, room = run(f, O, a, b, text)
  f.step = f.steps
  E.below(f, O, all, lines, room)
end }

--------------------------------------------------------------------------------
-- Umkehrung
--------------------------------------------------------------------------------
C.pythagorasconverse = { args = 3, free = true, known = D.set(E.trianglekeys .. ";statement"), run = function(f, P, O)
  local q = f.q
  local a0 = O.a == nil and O.b == nil and O.c == nil and O.alpha == nil and O.beta == nil
  local a1, b1 = "1.8", "2"
  if q.values or O.find ~= nil then a1, b1 = "2.6", "2.9" end
  if a0 and O.gamma ~= nil then O.a, O.b = a1, b1 end
  E.build(f, P, O, { a = a1, b = b1, gamma = "70" })
  local A, B, X = P[1], P[2], P[3]
  local a, b, c = sidenames(P)
  local text = E.labeller(O)
  local find = set(O.find)
  local s = { dist(B, X), dist(X, A), dist(A, B) }
  local w = angle(A, X, B)
  local g = inner(E.anglename(P, 3))
  local rel = abs(w - 90) < 1e-3 and "=" or w < 90 and ">" or "<"
  local all = { A, B, X }
  local o = plain(O, find, { "a", "b", "c" })
  if o.angles == nil then o.angles = rel == "=" and "none" or "gamma" end
  E.dressed(f, P, o)
  sidetexts(f, P, text, find)
  f:next()
  for i, n in ipairs({ a, b, c }) do
    local list, F = shapeon(f, P, i, 4, "euclid area " .. i)
    middle(f, list, areatext(f, text, find, ({ "a2", "b2", "c2" })[i], n .. "^2", F, ({ "a", "b", "c" })[i]))
    for _, p in ipairs(list) do all[#all + 1] = p end
  end
  f:points(nil, A, B, X)
  local r = rel == ">" and "<" or rel == "<" and ">" or "="
  E.below(f, O, all, { "$" .. a .. "^2+" .. b .. "^2" .. rel .. c .. "^2\\quad\\Leftrightarrow\\quad " .. g .. r .. "90^\\circ$" }, 0.4)
end }

--------------------------------------------------------------------------------
-- Moendchen des Hippokrates
--------------------------------------------------------------------------------
C.lunes = { args = 3, free = true, known = D.set(keys), run = function(f, P, O)
  local q = f.q
  build(f, P, O, "2.4", "3.2")
  local A, B, X = P[1], P[2], P[3]
  local a, b, c = sidenames(P)
  local text = E.labeller(O)
  local find = set(O.find)
  local M = "M_" .. suffix(A, B)
  f:lua(z(M) .. " = " .. f:line(A, B) .. ":midpoint()")
  f:new(M)
  local side = cross(A, B, X) > 0 and 1 or -1
  local area = dist(A, X) * dist(B, X) / 2
  fill(f, "euclid area 3", A, B, X)
  E.dressed(f, P, plain(O, find, { "a", "b" }))
  sidetexts(f, P, text, find, { a = true, b = true })
  middle(f, { A, B, B, A, X }, quantity(f, text, find, "F", "F", square2(q, area)))
  f:next()
  f:tex(("\\draw[euclid side] (%s) %s;"):format(A, halfarc(A, B, side)))
  f:next()
  local R = dist(A, B) / 2
  for i, d in ipairs({ { X, B }, { A, X } }) do
    local U, V = d[1], d[2]
    -- aussen Halbkreis ueber der Kathete von U nach V, zurueck auf dem Kreis ueber AB
    local w1, w2 = deg(dir(M, V)), deg(dir(M, U))
    local x = (w2 - w1 + 180) % 360 - 180
    f:tex(("\\filldraw%s (%s) %s arc[start angle=%s, end angle=%s, radius=%s] -- cycle;"):format(opt("euclid side", "euclid area " .. i),
      U, halfarc(U, V, side), short(w1, 3), short(w1 + x, 3), short(R, 4)))
    -- Text in die Mitte zwischen beiden Boegen
    local s = dist(U, V)
    local w = dir(U, V) + side * math.pi / 2
    local sag = R - sqrt(max(0, R * R - s * s / 4))
    local p, r = E.point(U), E.point(V)
    local m = (sag + s / 2) / 2
    local F = i == 1 and "F_1" or "F_2"
    local lune = math.pi * s * s / 8 - (R * R * rad(abs(x)) / 2 - R * R * math.sin(rad(abs(x))) / 2)
    node(f, (p.re + r.re) / 2 + m * math.cos(w), (p.im + r.im) / 2 + m * math.sin(w), quantity(f, text, find, F, F, square2(q, lune), false))
  end
  f:segment("euclid side", A, X) f:segment("euclid side", X, B)
  f:points(nil, A, B, X)
  E.below(f, O, { A, B, X }, { "$F_1+F_2=F" .. (q.values and next(find) == nil and eq(q, area) .. (q.unit ~= "" and "\\,\\mathrm{" .. q.unit .. "}^2" or "") or "") .. "$" }, 0.7)
end }

--------------------------------------------------------------------------------
-- Quadratur des Rechtecks
--------------------------------------------------------------------------------
C.squarerectangle = { args = 4, free = true, known = D.set("a;b;at;theorem;statement"), run = function(f, P, O)
  local q = f.q
  local theorem = given(O.theorem) or "altitude"
  local a, b = num(O.a, theorem == "leg" and 3.4 or 3), num(O.b, theorem == "leg" and 1 or 1.4)
  if theorem ~= "altitude" and theorem ~= "leg" then fail("theorem: altitude oder leg") end
  if a <= 0 or b <= 0 then fail("a und b muessen positiv sein") end
  if theorem == "leg" and b >= a then fail("theorem=leg braucht b < a") end
  local A, B, X, Y = table.unpack(P) -- Rechteck unter AB, B C und A D nach unten
  local text = E.labeller(O)
  local find = set(O.find)
  local function t(k, v) return text(k, "$" .. v .. "$") end
  f:lua(z(A) .. " = " .. E.origin(O))
  f:new(A)
  points(f, A, { { B, a, 0 }, { X, a, -b }, { Y, 0, -b } })
  local s = sqrt(a * b)
  fill(f, "euclid area 1", A, B, X, Y) outline(f, opt("euclid side", O.rest):sub(2, -2), A, B, X, Y)
  middle(f, { A, X }, quantity(f, text, find, "ab", "a\\cdot b", square2(q, a * b)))
  f:segmentlabel(Y, X, quantity(f, text, find, "a", "a", E.length(q, a)), A)
  f:segmentlabel(A, Y, quantity(f, text, find, "b", "b", E.length(q, b)), B)
  f:points(nil, A, B, X, Y)
  f:pointname(X, text, "below right") f:pointname(Y, text, "below left")
  f:pointname(A, text, "above left") f:pointname(B, text, theorem == "altitude" and "below right" or "right")
  f:next()
  local e = theorem == "altitude" and a + b or a - b
  f:lua(("z.E = %s + point:new(%s, 0)"):format(z(A), number(e))) f:new("E")
  if theorem == "altitude" then
    f:segment("euclid helper", B, "E")
    f:tex(("\\draw[euclid compass] (%s) arc[start angle=-90, end angle=0, radius=%s];"):format(X, short(b, 4)))
  else f:tex(("\\draw[euclid compass] (%s) arc[start angle=270, end angle=180, radius=%s];"):format(X, short(b, 4))) end
  f:points("euclid helper point", "E")
  f:pointlabel("E", t("E", "E"), theorem == "altitude" and "below right" or "above right")
  f:next()
  local V = theorem == "altitude" and "E" or B
  f:lua("z.M = " .. f:line(A, V) .. ":midpoint()") f:new("M")
  f:tex(("\\draw[euclid compass] (%s) %s;"):format(A, halfarc(A, V, 1)))
  f:points("euclid helper point", "M")
  f:pointlabel("M", t("M", "M"), "above")
  f:next()
  local foot_ = theorem == "altitude" and B or "E"
  local h = theorem == "altitude" and s or sqrt((a - b) * b)
  f:lua(("z.F = %s + point:new(0, %s)"):format(z(foot_), number(h))) f:new("F")
  if theorem == "altitude" then
    f:lua(("z.G = z.F + point:new(%s, 0)"):format(number(s))) f:lua(("z.K = %s + point:new(%s, 0)"):format(z(B), number(s)))
  else
    f:lua(("z.G = z.F + (z.F - %s) * point:new(0, -1)"):format(z(B))) f:lua(("z.K = %s + (z.F - %s) * point:new(0, -1)"):format(z(B), z(B)))
  end
  f:segment("euclid line", foot_, "F")
  E.square(f, A, foot_, "F", 0.3)
  if theorem == "leg" then f:segment("euclid helper", A, "F") end
  f:segment("euclid side", B, "F")
  f:points(nil, "F")
  f:pointlabel("F", t("F", "F"), theorem == "altitude" and "above left" or "above left")
  f:next()
  f:new("G", "K")
  fill(f, "euclid area 1", B, "K", "G", "F") outline(f, "euclid side", B, "K", "G", "F")
  middle(f, { B, "G" }, quantity(f, text, find, "s2", "s^2", square2(q, s * s)))
  local U, V_ = B, "F"
  if theorem == "leg" then U, V_ = "K", "G" end
  f:segmentlabel(U, V_, quantity(f, text, find, "s", "s", E.length(q, s)), theorem == "altitude" and "G" or B)
  f:points("euclid helper point", "M", "E")
  E.below(f, O, { A, X, Y }, { "$s^2=a\\cdot b" .. (q.values and next(find) == nil and eq(q, a * b) or "") .. "$" }, 0.6)
end }

--------------------------------------------------------------------------------
-- Wurzelschnecke
--------------------------------------------------------------------------------
C.rootspiral = { raw = true, known = D.set("n;size;at;rotate;fill;statement"), run = function(f, _, O)
  local q = f.q
  local n, l = num(O.n, 16), num(O.size, 1)
  if n < 1 or n ~= math.floor(n) or n > 60 then fail("n: ganze Zahl von 1 bis 60") end
  if l <= 0 then fail("size muss positiv sein") end
  local text = E.labeller(O)
  f:lua("z.Z = " .. E.origin(O))
  f:lua(("z.P_1 = z.Z + point:polar_deg(%s, %s)"):format(number(l), number(num(O.rotate, 0))))
  f:new("Z", "P_1")
  for k = 1, n do
    f:lua(("z.P_%d = z.P_%d + (z.P_%d - z.Z) * point:new(0, 1 / math.sqrt(%d))"):format(k + 1, k, k, k))
    f:new("P_" .. k + 1)
  end
  for k = 1, n do
    if k > 1 then f:next() end
    local U, V = "P_" .. k, "P_" .. k + 1
    if K.bool(O.fill, true) and k <= 16 then fill(f, "euclid area " .. (k - 1) % 3 + 1, "Z", U, V) end
    outline(f, opt("euclid side", O.rest):sub(2, -2), "Z", U, V)
    if k <= 16 then E.square(f, "Z", U, V, 0.18 * l) end
    if k == 1 then
      f:segmentlabel("Z", U, text("1", "$1$"), V)
    end
    f:segmentlabel(U, V, text("1", "$1$"), "Z", "euclid spiral label")
    -- Wurzel aussen auf der Hypotenuse, quer zum Rand genug Platz
    local r = k + 1
    local exact = math.floor(sqrt(r) + 0.5) ^ 2 == r
    local v = "\\sqrt{" .. r .. "}" .. ((exact or q.values) and eq(q, sqrt(r)) or "")
    local t = text("root" .. r, text("root", "$" .. v .. "$"))
    local right = E.point(V).re > E.point("Z").re - 1e-6  -- Text ins eigene Dreieck
    if t then f:tex(("\\path (Z) -- node[euclid spiral label, sloped, %s, pos=%s] {%s} (%s);"):format(right and "below" or "above", k == 1 and "0.55" or "0.68", t, V)) end
  end
  f.step = 1
  f:points(nil, "Z")
  if O.statement ~= nil and K.bool(O.statement, true) then
    f.step = f.steps
    local all = { "Z" }
    for k = 1, n + 1 do all[#all + 1] = "P_" .. k end
    E.below(f, O, all, { "$\\bigl(\\sqrt{n}\\,\\bigr)^2+1^2=\\bigl(\\sqrt{n+1}\\,\\bigr)^2$" }, 0.4)
  end
end }

--------------------------------------------------------------------------------
-- Anwendungen
--------------------------------------------------------------------------------
local scenes = {}
scenes.square = { keys = "a;b", run = function(f, O, text, find)
  local q = f.q
  local a = num(O.a, 2.6)
  local b = num(O.b, a)
  if a <= 0 or b <= 0 then fail("a und b muessen positiv sein") end
  local d = sqrt(a * a + b * b)
  f:lua("z.A = " .. E.origin(O)) f:new("A")
  points(f, "A", { { "B", a, 0 }, { "C", a, b }, { "D", 0, b } })
  fill(f, "euclid area 2", "A", "B", "C") outline(f, "euclid side", "A", "B", "C", "D")
  E.square(f, "A", "B", "C", 0.35)
  f:segment("euclid diagonal", "A", "C")
  local same = abs(a - b) < 1e-9
  f:segmentlabel("A", "B", quantity(f, text, find, "a", "a", E.length(q, a)), "C")
  f:segmentlabel("B", "C", quantity(f, text, find, same and "a" or "b", same and "a" or "b", E.length(q, b)), "A")
  f:segmentlabel("A", "C", quantity(f, text, find, "d", "d", E.length(q, d)), "B")
  f:points(nil, "A", "B", "C", "D")
  f:vertices({ "A", "B", "C", "D" }, text)
  local show = q.values and next(find) == nil and eq(q, d) .. (q.unit ~= "" and "\\,\\mathrm{" .. q.unit .. "}" or "") or ""
  return { "A", "B" }, { same and "$d=\\sqrt{a^2+a^2}=\\sqrt{2}\\,a" .. show .. "$" or "$d=\\sqrt{a^2+b^2}" .. show .. "$" }, 0.8
end }
scenes.cuboid = { keys = "a;b;c", run = function(f, O, text, find)
  local q = f.q
  local a, b, c = num(O.a, 4), num(O.b, 3), num(O.c, 2)
  if a <= 0 or b <= 0 or c <= 0 then fail("a, b und c muessen positiv sein") end
  -- Schraegbild: Tiefe halb so lang unter 45 Grad
  local t = b / 2 * math.cos(rad(45))
  f:lua("z.A = " .. E.origin(O)) f:new("A")
  points(f, "A", { { "B", a, 0 }, { "C", a + t, t }, { "D", t, t }, { "E", 0, c }, { "F", a, c }, { "G", a + t, c + t }, { "H", t, c + t } })
  fill(f, "euclid area 2", "A", "B", "C") fill(f, "euclid area 1", "A", "C", "G")
  for _, s in ipairs({ { "A", "D" }, { "D", "C" }, { "D", "H" } }) do f:segment("euclid hidden", s[1], s[2]) end
  outline(f, "euclid side", "A", "B", "F", "E") outline(f, "euclid side", "E", "F", "G", "H")
  f:segment("euclid side", "B", "C") f:segment("euclid side", "C", "G")
  f:segmentlabel("A", "B", quantity(f, text, find, "a", "a", E.length(q, a)), "E")
  f:segmentlabel("B", "C", quantity(f, text, find, "b", "b", E.length(q, b)), "A")
  f:segmentlabel("C", "G", quantity(f, text, find, "c", "c", E.length(q, c)), "A")
  f:next()
  local e, d = sqrt(a * a + b * b), sqrt(a * a + b * b + c * c)
  f:segment("euclid second diagonal", "A", "C")
  inside(f, "A", "C", quantity(f, text, find, "e", "e", E.length(q, e)), "B", true)
  f:next()
  f:segment("euclid diagonal", "A", "G")
  f:segmentlabel("A", "G", quantity(f, text, find, "d", "d", E.length(q, d)), "C", nil, "0.45")
  f.step = 1
  f:points(nil, "A", "B", "C", "D", "E", "F", "G", "H")
  for _, v in ipairs({ { "A", "below left" }, { "B", "below right" }, { "C", "right" }, { "D", "above left" }, { "E", "left" }, { "F", "below right" }, { "G", "above right" }, { "H", "above" } }) do
    f:pointname(v[1], text, v[2]) end
  local show = q.values and next(find) == nil and eq(q, d) .. (q.unit ~= "" and "\\,\\mathrm{" .. q.unit .. "}" or "") or ""
  return { "A", "B", "C" }, { "$e^2=a^2+b^2,\\quad d^2=e^2+c^2$", "$d=\\sqrt{a^2+b^2+c^2}" .. show .. "$" }, 0.75
end }
scenes.distance = { keys = "from;to;grid", run = function(f, O, text, find)
  local q = f.q
  local function pair(v, x, y)
    if v == nil then return x, y end
    local p = K.splittop(tostring(v):match("^%((.*)%)$") or tostring(v))
    return num(p[1]) or fail("Koordinaten wie from=(1,1) erwartet"), num(p[2]) or fail("Koordinaten wie from=(1,1) erwartet")
  end
  local x1, y1 = pair(O.from, 1, 1)
  local x2, y2 = pair(O.to, 5, 4)
  if abs(x1 - x2) < 1e-6 or abs(y1 - y2) < 1e-6 then fail("from und to muessen sich in x und y unterscheiden") end
  local X1, X2, Y1, Y2 = min(0, math.floor(min(x1, x2))), max(1, math.ceil(max(x1, x2))), min(0, math.floor(min(y1, y2))), max(1, math.ceil(max(y1, y2)))
  local o = E.origin(O)
  f:lua("z.O = " .. o) f:new("O")
  points(f, "O", { { "P", x1, y1 }, { "Q", x2, y2 }, { "R", x2, y1 } })
  local p = E.point("O")
  local shift = (p.re ~= 0 or p.im ~= 0) and ("shift={(%s,%s)}"):format(short(p.re, 3), short(p.im, 3)) or nil
  if K.bool(O.grid, true) then f:tex(("\\draw%s (%d,%d) grid (%d,%d);"):format(opt("euclid grid", shift), X1, Y1, X2, Y2)) end
  f:tex(("\\draw%s (%s,0) -- (%s,0) node[right] {$x$};"):format(opt("euclid coordinate axis", shift), X1 - 0.3, X2 + 0.5))
  f:tex(("\\draw%s (0,%s) -- (0,%s) node[above] {$y$};"):format(opt("euclid coordinate axis", shift), Y1 - 0.3, Y2 + 0.5))
  local ticks = {}
  for i = X1, X2 do if i ~= 0 then ticks[#ticks + 1] = ("(%d,0) node[below, font=\\scriptsize] {$%d$}"):format(i, i) end end
  for i = Y1, Y2 do if i ~= 0 then ticks[#ticks + 1] = ("(0,%d) node[left, font=\\scriptsize] {$%d$}"):format(i, i) end end
  f:tex("\\path" .. opt(shift) .. " " .. table.concat(ticks, " ") .. ";")
  f:next()
  local dx, dy, d = abs(x2 - x1), abs(y2 - y1), dist("P", "Q")
  fill(f, "euclid area 2", "P", "R", "Q")
  f:segment("euclid side", "P", "R") f:segment("euclid side", "R", "Q")
  E.square(f, "P", "R", "Q", 0.3)
  local function v(k, base_, x) return quantity(f, text, find, k, base_, E.show(q, x)) end
  f:segmentlabel("P", "R", v("dx", "\\Delta x", dx), "Q")
  f:segmentlabel("R", "Q", v("dy", "\\Delta y", dy), "P")
  f:next()
  f:segment("euclid diagonal", "P", "Q")
  f:segmentlabel("P", "Q", v("d", "d", d), "R")
  f.step = 1
  f:points(nil, "P", "Q")
  local function name(n, x, y) return "$" .. n .. (q.values and "(" .. E.show(q, x) .. "\\,|\\," .. E.show(q, y) .. ")" or "") .. "$" end
  f:pointlabel("P", text("P", name("P", x1, y1)), y1 < y2 and "below" or "above")
  f:pointlabel("Q", text("Q", name("Q", x2, y2)), y1 < y2 and "above" or "below")
  local l = "$d=\\sqrt{(x_Q-x_P)^2+(y_Q-y_P)^2}"
  if q.values and next(find) == nil then l = l .. "=\\sqrt{" .. E.show(q, dx) .. "^2+" .. E.show(q, dy) .. "^2}" .. eq(q, d) end
  f:lua(("z.L_1 = z.O + point:new(%d, %d)"):format(X1, Y1)) f:lua(("z.L_2 = z.O + point:new(%d, %d)"):format(X2, Y1))
  return nil, { l .. "$" }, 0.75, { p.re + (X1 + X2) / 2, p.im + Y1 }
end }
scenes.ladder = { keys = "length;foot distance", run = function(f, O, text, find)
  local q = f.q
  local l, a = num(O.length, 4), num(O["foot distance"], 1.4)
  if a <= 0 or l <= a then fail("length muss groesser sein als foot distance") end
  local h = sqrt(l * l - a * a)
  f:lua("z.A = " .. E.origin(O)) f:new("A")
  points(f, "A", { { "C", a, 0 }, { "B", a, h } })
  local p = E.point("A")
  local X = p.re + a
  f:tex(("\\fill[euclid wall] (%s,%s) rectangle (%s,%s);"):format(short(X, 3), short(p.im, 3), short(X + 0.35, 3), short(p.im + h + 0.6, 3)))
  f:tex(("\\draw[euclid side] (%s,%s) -- (%s,%s);"):format(short(X, 3), short(p.im, 3), short(X, 3), short(p.im + h + 0.6, 3)))
  f:tex(("\\draw[euclid ground] (%s,%s) -- (%s,%s);"):format(short(p.re - 0.6, 3), short(p.im, 3), short(X + 0.35, 3), short(p.im, 3)))
  f:segment("euclid ladder", "A", "B")
  E.square(f, "A", "C", "B", 0.35)
  f:segmentlabel("A", "C", quantity(f, text, find, "a", "a", E.length(q, a)), "B")
  f:segmentlabel("C", "B", quantity(f, text, find, "h", "h", E.length(q, h)), "A", nil)
  f:segmentlabel("A", "B", quantity(f, text, find, "l", "l", E.length(q, l)), "C")
  local show = q.values and next(find) == nil and eq(q, h) .. (q.unit ~= "" and "\\,\\mathrm{" .. q.unit .. "}" or "") or ""
  return { "A", "C" }, { "$h=\\sqrt{l^2-a^2}" .. show .. "$" }, 0.8
end }
local allkeys = "at;statement"
for _, s in pairs(scenes) do allkeys = allkeys .. ";" .. s.keys end
C.pythagorasscene = { raw = true, known = D.set(allkeys), run = function(f, arg, O)
  local kind = trim(arg)
  local s = scenes[kind] or fail("Anwendung " .. kind .. " unbekannt (square, cuboid, distance, ladder)")
  local text = E.labeller(O)
  if O.find == true or O.find == "true" then O.find = kind == "ladder" and "h" or "d" end
  local all, lines, room, at = s.run(f, O, text, set(O.find))
  f.step = f.steps
  if at then
    if O.statement == nil or K.bool(O.statement, true) then node(f, at[1], at[2] - room, lines[1], "euclid statement") end
  else E.below(f, O, all, lines, room) end
end }

--------------------------------------------------------------------------------
-- Texte: Rechenweg und Tripel
--------------------------------------------------------------------------------
T.solvepythagoras = { known = D.set("a;b;c;h;p;q"), run = function(q, O)
  local v, how = solve(O)
  if not v then fail("Zwei Angaben erwartet, zum Beispiel a=3, b=4") end
  local want = {}
  if O.find == true or O.find == "all" then for _, k in ipairs(quantities) do want[k] = true end
  elseif O.find ~= nil then
    want = set(O.find)
    for k in pairs(want) do if not v[k] then fail("find: " .. k .. " unbekannt (a, b, c, h, p, q)") end end
  else want = { a = true, b = true, c = true } end
  -- rueckwaerts: nur die Regeln, die gebraucht werden
  local rows = {}
  for i = #how, 1, -1 do
    local r = how[i]
    if want[r[1]] and O[r[1]] == nil then
      want[r[2]:sub(1, 1)], want[r[2]:sub(2, 2)] = true, true
      local x = v[r[1]]
      local u = q.unit ~= "" and "\\,\\mathrm{" .. q.unit .. "}" or ""
      table.insert(rows, 1, r[1] .. " &= " .. r[3] .. " " .. eq(q, x) .. u)
    end
  end
  if #rows == 0 then fail("Es gibt nichts zu berechnen") end
  return "\\ensuremath{\\displaystyle \\begin{aligned}[t]" .. table.concat(rows, "\\\\[2pt]") .. "\\end{aligned}}"
end }
local function gcd(a, b) while b > 0 do a, b = b, a % b end return a end
T.triples = { known = D.set("max;primitive;format;columns"), run = function(q, O)
  local top = num(O.max, 50)
  if top < 5 or top > 2000 then fail("max: Zahl von 5 bis 2000") end
  local list = {}
  for m = 2, math.floor(sqrt(top)) do
    for n = 1, m - 1 do
      if (m - n) % 2 == 1 and gcd(m, n) == 1 then
        local a, b, c = m * m - n * n, 2 * m * n, m * m + n * n
        if a > b then a, b = b, a end
        for k = 1, K.bool(O.primitive, true) and 1 or math.floor(top / c) do
          if k * c <= top then list[#list + 1] = { k * a, k * b, k * c, m, n, k } end
        end
      end
    end
  end
  table.sort(list, function(x, y) if x[3] ~= y[3] then return x[3] < y[3] end return x[1] < y[1] end)
  local form = given(O.format) or "table"
  if form == "list" then
    local t = {}
    for i, x in ipairs(list) do t[i] = ("$(%d,\\,%d,\\,%d)$"):format(x[1], x[2], x[3]) end
    return table.concat(t, ", ")
  elseif form ~= "table" then fail("format: table oder list") end
  local cols = num(O.columns, 1)
  if cols < 1 or cols ~= math.floor(cols) then fail("columns: ganze Zahl ab 1") end
  local prim = K.bool(O.primitive, true)
  local w = prim and 5 or 6
  local head, spec = {}, {}
  for i = 1, cols do
    head[i] = "$a$ & $b$ & $c$ & $m$ & $n$" .. (prim and "" or " & $k$")
    spec[i] = ("r"):rep(3) .. "|" .. ("r"):rep(w - 3)
  end
  local rows = {}
  local per = math.ceil(#list / cols)
  for r = 1, per do
    local cell = {}
    for i = 1, cols do
      local x = list[r + (i - 1) * per]
      cell[i] = x and table.concat(x, " & ", 1, w) or (" & "):rep(w - 1)
    end
    rows[r] = table.concat(cell, " & ")
  end
  return "\\begin{tabular}{" .. table.concat(spec, "||") .. "}" .. table.concat(head, " & ") .. "\\\\\\hline " .. table.concat(rows, "\\\\ ") .. "\\end{tabular}"
end }
return E
