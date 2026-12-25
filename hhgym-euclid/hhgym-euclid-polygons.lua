-- hhgym-euclid-polygons.lua -- Vierecke, Vielecke, Flaechen, Abbildungen (Bibliothek polygons)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
local E = require("hhgym-euclid")
local K = require("hhgym-base")
local D = require("hhgym-base-draw")
local key, number, short, opt, suffix = E.key, E.number, E.short, E.opt, E.suffix
local dist, dir, cross, angle = E.dist, E.dir, E.cross, E.angle
local num, trim = D.reader("hhgym-euclid").num, K.trim
local rad, deg, abs, min, max, sqrt, pi = math.rad, math.deg, math.abs, math.min, math.max, math.sqrt, math.pi
local eq, set, quantity, fill, outline = E.eq, E.findset, E.quantity, E.fill, E.outline
local list, present, polar, low, gap = E.list, E.present, E.polar, E.low, E.gap
local C, T = E.commands, E.texts
local function fail(s) error(s, 0) end
local function z(n) return "z." .. key(n) end
local function yes(v) return K.bool(v, false) end
local function on(v) return K.bool(v, true) end
local function given(v) return v ~= nil and v ~= true and tostring(v) or nil end
local function de(f) return (f.q or f).lang == "de" end
local function unit(q, n) return q.unit ~= "" and "\\,\\mathrm{" .. q.unit .. "}" .. (n or "") or "" end
local function positive(v, name) if v <= 0 then fail(name .. " muss positiv sein") end return v end
local function whole(v, name, a, b)
  if v ~= math.floor(v) or v < a or v > b then fail(name .. ": ganze Zahl von " .. a .. " bis " .. b) end
  return math.floor(v)
end
local function place(f, n, from, x, y) -- Punkt im Abstand (x,y) von from
  f:lua(("%s = %s + point:new(%s, %s)"):format(z(n), z(from), number(x), number(y))) f:new(n)
end
local function start(f, O, n) f:lua(z(n) .. " = " .. E.origin(O)) f:new(n) end
local function circle(f, M, A, style, rest) f:tex("\\tkzDrawCircle" .. opt(style, rest) .. "(" .. M .. "," .. A .. ")") end
local function longline(f, style, A, B, u, v)
  local d = dist(A, B)
  f:tex(("\\tkzDrawLine%s(%s,%s)"):format(opt(style, ("add=%s and %s"):format(short(u / d, 3), short((v or u) / d, 3))), A, B))
end
local function mark(f, m, ...)
  local t = {}
  for _, s in ipairs({ ... }) do t[#t + 1] = s[1] .. "," .. s[2] end
  f:tex("\\tkzMarkSegments[euclid mark, mark=" .. m .. ", size=3pt](" .. table.concat(t, " ") .. ")")
end
local greek = { "alpha", "beta", "gamma", "delta" }
local fills = { "euclid first angle", "euclid second angle", "euclid third angle" }

--------------------------------------------------------------------------------
-- Vierecke
--------------------------------------------------------------------------------
local kinds = {
  square = { "Quadrat", "square" }, rectangle = { "Rechteck", "rectangle" }, rhombus = { "Raute", "rhombus" },
  parallelogram = { "Parallelogramm", "parallelogram" }, kite = { "Drachenviereck", "kite" }, trapezoid = { "Trapez", "trapezium" },
  isosceles = { "gleichschenkliges Trapez", "isosceles trapezium" }, general = { "Viereck", "quadrilateral" },
}
-- Ecken B, C, D von A = (0,0) aus
local function shape(kind, O)
  local function v(k, d) return positive(num(O[k], d), k) end
  local function w(d) local x = num(O.alpha, d) if x <= 0 or x >= 180 then fail("alpha muss zwischen 0 und 180 Grad liegen") end return rad(x) end
  if kind == "square" then local a = v("a", 2.6) return { { a, 0 }, { a, a }, { 0, a } }
  elseif kind == "rectangle" then local a, b = v("a", 3.4), v("b", 2.1) return { { a, 0 }, { a, b }, { 0, b } }
  elseif kind == "rhombus" or kind == "parallelogram" then
    local a = v("a", kind == "rhombus" and 2.6 or 3.4)
    local b, g = kind == "rhombus" and a or v("b", 2.2), w(65)
    return { { a, 0 }, { a + b * math.cos(g), b * math.sin(g) }, { b * math.cos(g), b * math.sin(g) } }
  elseif kind == "kite" then -- Achse AC senkrecht, a = AB = DA, b = BC = CD
    local a, b, g = v("a", 2.5), v("b", 1.7), w(62)
    local x, y = a * math.sin(g / 2), a * math.cos(g / 2)
    if b <= x then fail("b ist zu klein fuer das Drachenviereck") end
    return { { x, y }, { 0, y + sqrt(b * b - x * x) }, { -x, y } }
  elseif kind == "trapezoid" then
    local a, c, h, g = v("a", 4), v("c", 2.1), v("h", 2), w(65)
    local x = h / math.tan(g)
    return { { a, 0 }, { x + c, h }, { x, h } }
  elseif kind == "isosceles" then
    local a, c, h = v("a", 4), v("c", 2.1), v("h", 2)
    return { { a, 0 }, { (a + c) / 2, h }, { (a - c) / 2, h } }
  end
  return { { 3.9, -0.3 }, { 3.1, 2.3 }, { 0.6, 1.8 } }
end
-- Art aus den Koordinaten bestimmen; dazu Achsen (Punkte oder Seitenpaare) und Punktsymmetrie
local function analyse(P)
  local p = {}
  for i = 1, 4 do local q = E.point(P[i]) p[i] = { q.re, q.im } end
  local function len(i, j) return sqrt((p[i][1] - p[j][1]) ^ 2 + (p[i][2] - p[j][2]) ^ 2) end
  local function same(a, b) return abs(a - b) < 1e-3 end
  local function par(i, j, k, l)
    local ax, ay, bx, by = p[j][1] - p[i][1], p[j][2] - p[i][2], p[l][1] - p[k][1], p[l][2] - p[k][2]
    return abs(ax * by - ay * bx) < 1e-3 * len(i, j) * len(k, l)
  end
  local s = { len(1, 2), len(2, 3), len(3, 4), len(4, 1) }
  local p1, p2 = par(1, 2, 3, 4), par(2, 3, 4, 1)
  local right = abs(angle(P[4], P[1], P[2]) - 90) < 0.05
  local r = { sides = s, point = p1 and p2, diagonals = {}, middles = {} }
  -- Diagonale 1-3 ist Achse, wenn die Seiten an 1 und an 3 je gleich lang sind
  if same(s[1], s[4]) and same(s[2], s[3]) then r.diagonals[#r.diagonals + 1] = { 1, 3 } end
  if same(s[1], s[2]) and same(s[3], s[4]) then r.diagonals[#r.diagonals + 1] = { 2, 4 } end
  local d = same(len(1, 3), len(2, 4))
  if p1 and same(s[2], s[4]) and d then r.middles[#r.middles + 1] = { 1, 3 } end
  if p2 and same(s[1], s[3]) and d then r.middles[#r.middles + 1] = { 2, 4 } end
  if r.point then
    r.kind = right and (same(s[1], s[2]) and "square" or "rectangle") or same(s[1], s[2]) and "rhombus" or "parallelogram"
  elseif #r.diagonals > 0 then r.kind = "kite"
  elseif p1 or p2 then r.kind = #r.middles > 0 and "isosceles" or "trapezoid"
  else r.kind = "general" end
  return r
end
local sidekeys = { "a", "b", "c", "d" }
C.quadrilateral = { args = 4, free = true, known = D.set("kind;a;b;c;h;alpha;at;diagonals;parallels;symmetry;angles;marks;statement"), run = function(f, P, O)
  local q = f.q
  local kind = given(O.kind)
  if kind and not kinds[kind] then fail("kind: square, rectangle, rhombus, parallelogram, kite, trapezoid, isosceles oder general, nicht " .. kind) end
  if not present(P) then
    start(f, O, P[1])
    for i, p in ipairs(shape(kind or "general", O)) do place(f, P[i + 1], P[1], p[1], p[2]) end
  end
  local sg = cross(P[1], P[2], P[3])
  for i = 2, 4 do if cross(P[i], P[i % 4 + 1], P[(i + 1) % 4 + 1]) * sg <= 0 then fail("Die Ecken muessen der Reihe nach ein konvexes Viereck bilden") end end
  local r = analyse(P)
  local text, find = E.labeller(O), set(O.find)
  fill(f, "euclid quadrilateral area", table.unpack(P))
  if yes(O.angles) then
    local groups = {}
    for i = 1, 4 do
      local w = angle(P[(i + 2) % 4 + 1], P[i], P[i % 4 + 1])
      local k
      for j, g in ipairs(groups) do if abs(g - w) < 0.05 then k = j end end
      if not k then groups[#groups + 1] = w k = #groups end
      f:angle(P[(i + 2) % 4 + 1], P[i], P[i % 4 + 1], { fill = k <= 3 and fills[k] or nil,
        text = q.values and not find[greek[i]] and text(greek[i], "$" .. E.degrees(q, w) .. "$") or quantity(f, text, find, greek[i], "\\" .. greek[i], E.degrees(q, w)) })
    end
  else
    for i = 1, 4 do if abs(angle(P[(i + 2) % 4 + 1], P[i], P[i % 4 + 1]) - 90) < 0.01 then f:angle(P[(i + 2) % 4 + 1], P[i], P[i % 4 + 1], {}) end end
  end
  outline(f, opt("euclid side", O.rest):sub(2, -2), table.unpack(P))
  if yes(O.parallels) then
    local m = 0
    for i = 1, 2 do
      local A, B, X, Y = P[i], P[i + 1], P[i + 2], P[(i + 2) % 4 + 1]
      if abs(math.sin(dir(A, B) - dir(X, Y))) < 1e-3 then
        m = m + 1
        f:segment("euclid parallel sides " .. m, A, B) f:segment("euclid parallel sides " .. m, X, Y)
      end
    end
  end
  for i = 1, 4 do
    local a, b = P[i], P[i % 4 + 1]
    f:segmentlabel(a, b, quantity(f, text, find, sidekeys[i], sidekeys[i], E.length(q, r.sides[i])), P[(i + 1) % 4 + 1], nil, yes(O.symmetry) and "0.3" or nil)
  end
  if on(O.marks) then -- gleich lange Seiten gleich kennzeichnen
    local seen, m = {}, 0
    for i = 1, 4 do if not seen[i] then
      local t = { { P[i], P[i % 4 + 1] } }
      for j = i + 1, 4 do if not seen[j] and abs(r.sides[i] - r.sides[j]) < 1e-3 then t[#t + 1] = { P[j], P[j % 4 + 1] } seen[j] = true end end
      if #t > 1 then m = m + 1 mark(f, ("|"):rep(m), table.unpack(t)) end
    end end
  end
  local M
  if yes(O.diagonals) then
    f:next()
    M = "M"
    f:lua(("z.M = intersection(%s, %s)"):format(f:line(P[1], P[3]), f:line(P[2], P[4]))) f:new("M")
    f:segment("euclid quadrilateral diagonal", P[1], P[3]) f:segment("euclid quadrilateral diagonal", P[2], P[4])
    f:segmentlabel(P[1], P[3], quantity(f, text, find, "e", "e", E.length(q, dist(P[1], P[3]))), P[2], nil, "0.25")
    f:segmentlabel(P[2], P[4], quantity(f, text, find, "f", "f", E.length(q, dist(P[2], P[4]))), P[1], nil, "0.25")
    if abs(angle(P[1], M, P[2]) - 90) < 0.05 then f:angle(P[1], M, P[2], { size = 0.4 }) end
    if on(O.marks) then
      local e, g = abs(dist(P[1], M) - dist(M, P[3])) < 1e-3, abs(dist(P[2], M) - dist(M, P[4])) < 1e-3
      if e and g and abs(dist(P[1], M) - dist(P[2], M)) < 1e-3 then mark(f, "x", { P[1], M }, { M, P[3] }, { P[2], M }, { M, P[4] })
      else
        if e then mark(f, "x", { P[1], M }, { M, P[3] }) end
        if g then mark(f, "o", { P[2], M }, { M, P[4] }) end
      end
    end
    f:points(nil, M)
    if not yes(O.symmetry) then f:pointname(M, text, abs(angle(P[1], M, P[2]) - 90) < 0.05 and E.side(dir(M, P[3]) + (sg > 0 and pi or -pi) / 4) or E.gap(M, P)) end
  end
  if yes(O.symmetry) then
    f:next()
    for _, a in ipairs(r.diagonals) do longline(f, "euclid symmetry axis", P[a[1]], P[a[2]], 0.5) end
    for _, a in ipairs(r.middles) do
      local n = {}
      for i, s in ipairs(a) do
        local u, v = P[s], P[s % 4 + 1]
        n[i] = "M_" .. suffix(u, v)
        f:lua(z(n[i]) .. " = " .. f:line(u, v) .. ":midpoint()") f:new(n[i])
      end
      longline(f, "euclid symmetry axis", n[1], n[2], 0.5)
    end
    if r.point then
      f:lua(("z.M = 0.5 * (%s + %s)"):format(z(P[1]), z(P[3]))) f:new("M")
      f:points(nil, "M")
local w = r.kind == "square" and "xshift=5.5mm, yshift=2.3mm" or r.kind == "rectangle" and "above right" or r.kind == "parallelogram" and "above"
      f:pointname("M", text, w or E.gap("M", P))
    end
  end
  f.step = 1
  f:points(nil, table.unpack(P))
  local axis = {}
  if yes(O.symmetry) then for _, a in ipairs(r.diagonals) do axis[a[1]], axis[a[2]] = true, true end end
  if next(axis) then -- Namen neben die Achse
    for i = 1, 4 do f:pointname(P[i], text, axis[i] and E.side(dir(P[i % 4 + 1], P[i])) or E.gap(P[i], { P[(i + 2) % 4 + 1], P[i % 4 + 1] })) end
  else f:vertices(P, text) end
  f.step = f.steps
  local n = #r.diagonals + #r.middles
  local s = kinds[r.kind][de(f) and 1 or 2] .. ": "
  if de(f) then s = s .. (n == 0 and "keine Symmetrieachse" or n == 1 and "eine Symmetrieachse" or n == 2 and "zwei Symmetrieachsen" or "vier Symmetrieachsen") .. (r.point and ", punktsymmetrisch" or "")
  else s = s .. (n == 0 and "no axis of symmetry" or n == 1 and "one axis of symmetry" or n == 2 and "two axes of symmetry" or "four axes of symmetry") .. (r.point and ", point symmetry" or "") end
  low(f, P)(O, { s }, 0.6 + (yes(O.symmetry) and n > 0 and 0.2 or 0))
end }

-- Haus der Vierecke: oben das Quadrat, unten das allgemeine Viereck
local house = { -- Mitte x, Zeile, Ecken
  square = { 0, 0, { -.45, -.45 }, { .45, -.45 }, { .45, .45 }, { -.45, .45 } },
  rectangle = { -1.7, 1, { -.75, -.4 }, { .75, -.4 }, { .75, .4 }, { -.75, .4 } },
  rhombus = { 1.7, 1, { 0, -.5 }, { .8, 0 }, { 0, .5 }, { -.8, 0 } },
  isosceles = { -3.1, 2, { -.8, -.38 }, { .8, -.38 }, { .42, .38 }, { -.42, .38 } },
  parallelogram = { 0, 2, { -.85, -.38 }, { .45, -.38 }, { .85, .38 }, { -.45, .38 } },
  kite = { 3.1, 2, { -.85, 0 }, { .3, -.48 }, { .8, 0 }, { .3, .48 } },
  trapezoid = { -1.6, 3, { -.85, -.38 }, { .85, -.38 }, { .6, .38 }, { -.35, .38 } },
  general = { 0, 4, { -.8, -.42 }, { .7, -.3 }, { .85, .4 }, { -.45, .28 } },
}
local order = { "square", "rectangle", "rhombus", "isosceles", "parallelogram", "kite", "trapezoid", "general" }
local down = { { "square", "rectangle" }, { "square", "rhombus" }, { "rectangle", "isosceles" }, { "rectangle", "parallelogram" }, { "rhombus", "parallelogram" },
  { "rhombus", "kite" }, { "isosceles", "trapezoid" }, { "parallelogram", "trapezoid" }, { "trapezoid", "general" }, { "kite", "general" } }
C.quadrilateralhouse = { raw = true, known = D.set("at;highlight;symmetry;lines;height;diagonals;parallels;equal sides"), run = function(f, _, O)
  local text, find = E.labeller(O), set(O.find)
  local high = set(O.highlight)
  for _, s in ipairs({ high, find }) do for k in pairs(s) do if not kinds[k] then fail(k .. " unbekannt (square, rectangle, rhombus, isosceles, parallelogram, kite, trapezoid, general)") end end end
  local o = E.list((given(O.at) or "(0,0)"):gsub("^%((.*)%)$", "%1"), "at")
  local h = positive(num(O.height, 1.9), "height")
  local function mid(k) return o[1] + house[k][1], o[2] - h * house[k][2] end
  if on(O.lines) then
    for _, l in ipairs(down) do
      local x1, y1 = mid(l[1]) local x2, y2 = mid(l[2])
      f:tex(("\\draw[euclid house line] (%s,%s) -- (%s,%s);"):format(short(x1), short(y1 - 0.88), short(x2), short(y2 + 0.6)))
    end
  end
  local axes = { square = { { 0, 1 }, { 1, 0 }, { .75, .75 }, { .75, -.75 } }, rectangle = { { 0, 1 }, { 1.3, 0 } }, rhombus = { { 0, 1 }, { 1.4, 0 } }, isosceles = { { 0, 1 } }, kite = { { 1.35, 0 } } }
  for i, k in ipairs(order) do
    if i > 1 and house[k][2] > house[order[i - 1]][2] then f:next() end
    local x, y = mid(k)
    local t = {}
    for j = 3, 6 do t[j - 2] = ("(%s,%s)"):format(short(x + house[k][j][1]), short(y + house[k][j][2])) end
    f:tex("\\draw" .. opt("euclid house shape", high[k] and "euclid house highlight" or nil, O.rest) .. " " .. table.concat(t, " -- ") .. " -- cycle;")
    -- Eigenschaften aus den Ecken: parallele Paare, gleich lange Seiten
    local p = { table.unpack(house[k], 3, 6) }
    local function at(j, s, l) -- Stelle s auf der Seite j, um l nach links versetzt
      local a, b = p[j], p[j % 4 + 1]
      local dx, dy = b[1] - a[1], b[2] - a[2]
      local d = sqrt(dx * dx + dy * dy)
      return ("(%s,%s)"):format(short(x + a[1] + s * dx - l * dy / d, 3), short(y + a[2] + s * dy + l * dx / d, 3)), d
    end
    if yes(O.diagonals) then
      f:tex("\\draw[euclid quadrilateral diagonal] " .. t[1] .. " -- " .. t[3] .. " " .. t[2] .. " -- " .. t[4] .. ";")
    end
    if yes(O.parallels) then
      local m = 0
      for j = 1, 2 do
        local a, b, c, d = p[j], p[j + 1], p[j + 2], p[(j + 2) % 4 + 1]
        if abs((b[1] - a[1]) * (d[2] - c[2]) - (b[2] - a[2]) * (d[1] - c[1])) < 1e-6 then
          m = m + 1
          f:tex("\\draw[euclid parallel sides " .. m .. "] " .. t[j] .. " -- " .. t[j + 1] .. " " .. t[j + 2] .. " -- " .. t[(j + 2) % 4 + 1] .. ";")
        end
      end
    end
    if yes(O["equal sides"]) then
      local len, seen, m = {}, {}, 0
      for j = 1, 4 do local _ _, len[j] = at(j, 0, 0) end
      for j = 1, 4 do if not seen[j] then
        local g = { j }
        for i = j + 1, 4 do if not seen[i] and abs(len[i] - len[j]) < 1e-6 then g[#g + 1] = i seen[i] = true end end
        if #g > 1 then
          m = m + 1
          local s = {}
          for _, i in ipairs(g) do for n = 1, m do
            local u = 0.5 + (n - (m + 1) / 2) * 0.07 / len[i]
            s[#s + 1] = at(i, u, 0.09) .. " -- " .. at(i, u, -0.09)
          end end
          f:tex("\\draw[euclid mark] " .. table.concat(s, " ") .. ";")
        end
      end end
    end
    if yes(O.symmetry) then
      for _, a in ipairs(axes[k] or {}) do
        f:tex(("\\draw[euclid symmetry axis] (%s,%s) -- (%s,%s);"):format(short(x - a[1] * .72), short(y - a[2] * .62), short(x + a[1] * .72), short(y + a[2] * .62)))
      end
    end
    local w = text(k, kinds[k][de(f) and 1 or 2])
    if find[k] then w = f.q.solutions and "\\textcolor{red!75!black}{" .. (w or kinds[k][de(f) and 1 or 2]) .. "}" or "?" end
    if w then f:tex(("\\node[euclid tick label] at (%s,%s) {%s};"):format(short(x), short(y - 0.72), w)) end
  end
end }

--------------------------------------------------------------------------------
-- Flaechen
--------------------------------------------------------------------------------
C.areaproof = { raw = true, known = D.set("a;b;c;h;alpha;at;statement"), run = function(f, arg, O)
  local q = f.q
  local kind = trim(arg)
  local text, find = E.labeller(O), set(O.find)
  local function val(k, d) return positive(num(O[k], d), k) end
  local function name(k, x, base) return quantity(f, text, find, k, base or k, E.length(q, x)) end
  local function corners(L) f:points(nil, table.unpack(L)) f:vertices(L, text) end
  local function result(formula, x) return "$F=" .. formula .. (q.values and next(find) == nil and eq(q, x) .. unit(q, "^2") or "") .. "$" end
  start(f, O, "A")
  if kind == "rectangle" then
    local a, b = whole(val("a", 5), "a", 1, 12), whole(val("b", 3), "b", 1, 12)
    place(f, "B", "A", a, 0) place(f, "C", "A", a, b) place(f, "D", "A", 0, b)
    fill(f, "euclid area 2", "A", "B", "C", "D")
    f:next()
    f:tex(("\\draw[euclid polygon triangle] (A) grid[xstep=1, ystep=1, shift={(A)}] (C);"))
    f.step = 1
    outline(f, opt("euclid side", O.rest):sub(2, -2), "A", "B", "C", "D")
    corners({ "A", "B", "C", "D" })
    f:segmentlabel("A", "B", name("a", a), "C") f:segmentlabel("B", "C", name("b", b), "A")
    f.step = f.steps
    low(f, { "A", "B" })(O, { result("a\\cdot b", a * b) }, 0.6)
  elseif kind == "parallelogram" then
    local a, h, w = val("a", 3.6), val("h", 2), num(O.alpha, 65)
    if w <= 0 or w >= 90 then fail("alpha muss zwischen 0 und 90 Grad liegen") end
    local x = h / math.tan(rad(w))
    if x >= a then fail("alpha oder a ist zu klein: der Hoehenfusspunkt liegt nicht auf AB") end
    place(f, "B", "A", a, 0) place(f, "C", "A", a + x, h) place(f, "D", "A", x, h) place(f, "G", "A", x, 0) place(f, "K", "A", a + x, 0)
    fill(f, "euclid area 1", "A", "G", "D") fill(f, "euclid area 2", "G", "B", "C", "D")
    outline(f, opt("euclid side", O.rest):sub(2, -2), "A", "B", "C", "D")
    corners({ "A", "B", "C", "D" })
    f:segmentlabel("C", "D", name("a", a), "A")
    f:next()
    f:segment("euclid height", "D", "G") E.square(f, "B", "G", "D", 0.3)
    f:segmentlabel("D", "G", name("h", h), "A")
    f:next()
    fill(f, "euclid area 1", "B", "K", "C")
    f:tex("\\tkzDrawPolygon[euclid moved](B,K,C)")
    E.square(f, "B", "K", "C", 0.3)
    f:segment("euclid side", "B", "C")
    f:tex(("\\draw[euclid map arrow] ([yshift=-4mm]$(A)!0.5!(G)$) -- ([yshift=-4mm]$(B)!0.5!(K)$);"))
    low(f, { "A", "K" })(O, { result("a\\cdot h", a * h) }, 0.7)
  elseif kind == "triangle" or kind == "trapezoid" then
    local tri = kind == "triangle"
    local a, c, h, w = val("a", tri and 4.2 or 3.4), tri and 0 or val("c", 1.7), val("h", 2), num(O.alpha, 60)
    if w <= 0 or w >= 180 then fail("alpha muss zwischen 0 und 180 Grad liegen") end
    local x = h / math.tan(rad(w))
    place(f, "B", "A", a, 0)
    local L
    if tri then place(f, "C", "A", x, h) L = { "A", "B", "C" } else place(f, "C", "A", x + c, h) place(f, "D", "A", x, h) L = { "A", "B", "C", "D" } end
    f:lua("z.M = " .. f:line("B", "C") .. ":midpoint()") f:new("M")
    f:lua("z.Ap = 2 * z.M - z.A") f:new("A'")
    if not tri then f:lua("z.Dp = 2 * z.M - z.D") f:new("D'") end
    fill(f, "euclid area 2", table.unpack(L))
    local top = tri and "C" or "D"
    f:lua(("z.H = %s:projection(z.%s)"):format(f:line("A", "B"), top)) f:new("H")
    outline(f, opt("euclid side", O.rest):sub(2, -2), table.unpack(L))
    corners(L)
    f:segment("euclid height", top, "H") E.square(f, "B", "H", top, 0.3)
    f:segmentlabel(top, "H", name("h", h), "A")
    f:segmentlabel("A", "B", name(tri and "g" or "a", a), top)
    if not tri then f:segmentlabel("C", "D", name("c", c), "A") end
    f:next()
    if tri then
      fill(f, "euclid area 1", "B", "A'", "C") f:tex("\\tkzDrawPolySeg[euclid moved](B,A',C)")
      f:segmentlabel("A'", "C", name("g", a), "B")
    else
      fill(f, "euclid area 1", "B", "D'", "A'", "C") f:tex("\\tkzDrawPolySeg[euclid moved](B,D',A',C)")
      f:segmentlabel("B", "D'", name("c", c), "C") f:segmentlabel("A'", "C", name("a", a), "B")
    end
    f:segment("euclid side", "B", "C")
    mark(f, "||", { "B", "M" }, { "M", "C" })
    f:points(nil, "M") f:pointname("M", text, "right")
    low(f, { "A", tri and "A'" or "D'", "B" })(O, { result(tri and "\\tfrac12\\,g\\cdot h" or "\\tfrac12\\,(a+c)\\cdot h", (a + c) * h / 2) }, 0.7)
  elseif kind == "kite" then
    local e, g, x = val("a", 3.6), val("b", 2.4), num(O.c, 1.2)
    if x <= 0 or x >= e then fail("c: Lage des Diagonalenschnittpunkts zwischen 0 und a") end
    place(f, "B", "A", x, -g / 2) place(f, "C", "A", e, 0) place(f, "D", "A", x, g / 2) place(f, "M", "A", x, 0)
    place(f, "R_1", "A", 0, -g / 2) place(f, "R_2", "A", e, -g / 2) place(f, "R_3", "A", e, g / 2) place(f, "R_4", "A", 0, g / 2)
    fill(f, "euclid area 2", "A", "B", "C", "D")
    f:next()
    for _, t in ipairs({ { "A", "R_1", "B" }, { "B", "R_2", "C" }, { "C", "R_3", "D" }, { "D", "R_4", "A" } }) do fill(f, "euclid area 1", table.unpack(t)) end
    f:tex("\\tkzDrawPolygon[euclid moved](R_1,R_2,R_3,R_4)")
    f.step = 1
    f:segment("euclid quadrilateral diagonal", "A", "C") f:segment("euclid quadrilateral diagonal", "B", "D")
    E.square(f, "C", "M", "D", 0.3)
    outline(f, opt("euclid side", O.rest):sub(2, -2), "A", "B", "C", "D")
    f:points(nil, "A", "B", "C", "D", "M")
    f:pointname("A", text, "left") f:pointname("B", text, "below") f:pointname("C", text, "right") f:pointname("D", text, "above")
    f:segmentlabel("A", "C", name("e", e), "D", nil, "0.7") f:segmentlabel("B", "D", name("f", g), "C", nil, "0.75")
    f.step = f.steps
    low(f, { "R_1", "R_2" })(O, { result("\\tfrac12\\,e\\cdot f", e * g / 2) }, 0.6)
  else fail("rectangle, parallelogram, triangle, trapezoid oder kite, nicht " .. kind) end
end }

C.circlearea = { raw = true, known = D.set("n;radius;gap;at;statement"), run = function(f, _, O)
  local q = f.q
  local n, r = whole(num(O.n, 12), "n", 4, 48), positive(num(O.radius, 1.5), "radius")
  if n % 2 == 1 then fail("n muss gerade sein") end
  local text, find = E.labeller(O), set(O.find)
  start(f, O, "M") place(f, "R", "M", r, 0)
  local w = 360 / n
  local function sector(x, y, from, i)
    f:tex(("\\filldraw%s (%s,%s) -- ++(%s:%s) arc[start angle=%s, end angle=%s, radius=%s] -- cycle;"):format(
      opt("euclid polygon triangle", i % 2 == 1 and "euclid area 1" or "euclid area 2"), short(x, 4), short(y, 4), short(from, 3), short(r, 4), short(from, 3), short(from + w, 3), short(r, 4)))
  end
  local m = E.point("M")
  local mx, my = m.re, m.im
  for i = 1, n do sector(mx, my, (i - 1) * w, i) end
  circle(f, "M", "R", "euclid circle", O.rest)
  f:segment("euclid height", "M", "R")
  f:segmentlabel("M", "R", quantity(f, text, find, "r", "r", E.length(q, r)), nil)
  f:points(nil, "M") f:pointname("M", text, "left")
  f:next()
  -- abwechselnd Spitze unten und oben, benachbarte Sektoren teilen eine Kante
  local x, y = mx + r + num(O.gap, 1.3) + r * math.sin(rad(w / 2)), my - r / 2
  local x0 = x
  local half = r * math.sin(rad(w / 2))
  for i = 1, n do
    if i % 2 == 1 then sector(x, y, 90 - w / 2, i) x, y = x + r * math.cos(rad(90 - w / 2)), y + r * math.sin(rad(90 - w / 2))
    else sector(x, y, 270 - w / 2, i) x, y = x + r * math.cos(rad(270 + w / 2)), y + r * math.sin(rad(270 + w / 2)) end
  end
  f:next()
  f:lua(("z.P = z.M + point:new(%s, %s)"):format(number(x0 - mx), number(-r / 2))) f:lua(("z.Q = z.P + point:new(%s, 0)"):format(number(n * half))) f:new("P", "Q")
  f:lua(("z.S = z.P + point:new(%s, %s)"):format(number(-half), number(r * math.cos(rad(w / 2))))) f:new("S")
  f:measure("P", "Q", 0.4, quantity(f, text, find, "half", "\\pi r", E.length(q, pi * r)))
  f:measure("P", "S", -0.3, quantity(f, text, find, "height", "r", E.length(q, r)))
  low(f, { "M", "Q", "P" }, "M", r)(O, { "$F=\\pi r\\cdot r=\\pi r^2" .. (q.values and next(find) == nil and eq(q, pi * r * r) .. unit(q, "^2") or "") .. "$" }, 0.4)
end }

--------------------------------------------------------------------------------
-- pi nach Archimedes
--------------------------------------------------------------------------------
C.pipolygons = { raw = true, known = D.set("n;radius;at;inner;outer;statement"), run = function(f, _, O)
  local q = f.q
  local n, r = whole(num(O.n, 6), "n", 3, 96), positive(num(O.radius, 1.8), "radius")
  local text, find = E.labeller(O), set(O.find)
  start(f, O, "M")
  local A, B = {}, {}
  local s = 90 + 180 / n
  for i = 1, n do A[i] = "A_" .. i polar(f, A[i], "M", r, s + 360 * (i - 1) / n) end
  for i = 1, n do B[i] = "B_" .. i polar(f, B[i], "M", r / math.cos(pi / n), s + 360 * (i - 1) / n) end
  circle(f, "M", "A_1", "euclid circle", O.rest)
  f:points(nil, "M") f:pointname("M", text, "below")
  f:segment("euclid polygon triangle", "M", "A_2")
  f:segmentlabel("M", "A_2", text("r", "$r$"), "A_1")
  if on(O.inner) then f:next() outline(f, "euclid inner polygon", table.unpack(A)) end
  if on(O.outer) then f:next() outline(f, "euclid outer polygon", table.unpack(B)) end
  local a, b = n * math.sin(pi / n), n * math.tan(pi / n)
  local d = max(q.digits, 4)
  local vals = find.pi and (q.solutions and { "\\textcolor{red!75!black}{" .. E.show(q, a, d) .. "}", "\\textcolor{red!75!black}{" .. E.show(q, b, d) .. "}" } or { "{?}", "{?}" })
  low(f, { "M" }, "M", r / math.cos(pi / n))(O, { "$" .. (vals and vals[1] .. "\\le" or E.show(q, a, d) .. "<") .. "\\pi" .. (vals and "\\le" .. vals[2] or "<" .. E.show(q, b, d)) .. "$" }, 0.25)
end }
T.pitable = { known = D.set("n;rows"), run = function(q, O)
  local n, rows = whole(num(O.n, 6), "n", 3, 96), whole(num(O.rows, 5), "rows", 1, 12)
  local d = O.digits and q.digits or 5
  local t = {}
  for i = 1, rows do
    t[i] = ("$%d$ & $%s$ & $%s$"):format(n, E.show(q, n * math.sin(pi / n), d), E.show(q, n * math.tan(pi / n), d))
    n = 2 * n
  end
  return "\\begin{tabular}{r|rr}$n$ & " .. (q.lang == "de" and "innen & außen" or "inner & outer") .. "\\\\\\hline " .. table.concat(t, "\\\\ ") .. "\\end{tabular}"
end }

--------------------------------------------------------------------------------
-- regelmaessige Vielecke
--------------------------------------------------------------------------------
C.regularpolygon = { args = 1, free = true, known = D.set("n;radius;side;rotate;at;star;triangles;diagonals;circumcircle;incircle;angles;names;symmetry;statement"), run = function(f, P, O)
  local q = f.q
  local n = whole(num(O.n, 5), "n", 3, 24)
  local M = P[1]
  local r = O.side and positive(num(O.side, 1), "side") / (2 * math.sin(pi / n)) or positive(num(O.radius, 1.9), "radius")
  if not E.point(M) then start(f, O, M) end
  local star = O.star and whole(num(O.star, 2), "star", 2, max(2, math.ceil(n / 2) - 1)) or nil
  if star and n < 5 then fail("star braucht n ab 5") end
  local base = given(O.name) or "P"
  local V = {}
  -- eine Seite liegt unten
  for i = 1, n do V[i] = base .. "_" .. i polar(f, V[i], M, r, -90 - 180 / n + 360 * (i - 1) / n + num(O.rotate, 0)) end
  local text, find = E.labeller(O), set(O.find)
  fill(f, "euclid quadrilateral area", table.unpack(V))
  local h = r * math.cos(pi / n)
  local a = 2 * r * math.sin(pi / n)
  if yes(O.angles) then
    f:angle(V[1], M, V[2], { fill = fills[1], text = quantity(f, text, find, "mu", "\\mu", E.degrees(q, 360 / n)), right = false })
    f:angle(V[2], V[3], V[4] or V[1], { fill = fills[2], text = quantity(f, text, find, "alpha", "\\alpha", E.degrees(q, 180 - 360 / n)), right = false })
    f:segment("euclid polygon triangle", M, V[1]) f:segment("euclid polygon triangle", M, V[2])
  end
  if yes(O.triangles) then for i = 1, n do f:segment("euclid polygon triangle", M, V[i]) end end
  if O.diagonals == "all" or O.diagonals == "one" or yes(O.diagonals) then
    f:next()
    for i = 1, O.diagonals == "one" and 1 or n do for j = i + 2, n do if not (i == 1 and j == n) then f:segment("euclid polygon diagonal", V[i], V[j]) end end end
  end
  if star then
    f:next()
    for i = 1, n do f:segment("euclid outer polygon", V[i], V[(i - 1 + star) % n + 1]) end
  end
  if yes(O.symmetry) then
    f:next()
    for i = 1, n do
      polar(f, "S_" .. i, M, r + 0.4, -90 + 180 * (i - 1) / n + num(O.rotate, 0)) polar(f, "S_" .. (i + n), M, r + 0.4, 90 + 180 * (i - 1) / n + num(O.rotate, 0))
      f:segment("euclid symmetry axis", "S_" .. i, "S_" .. (i + n))
    end
  end
  if yes(O.circumcircle) then
    f:next() circle(f, M, V[1], "euclid circle")
    f:segment("euclid polygon triangle", M, V[2])
    f:segmentlabel(M, V[2], quantity(f, text, find, "r", "r", E.length(q, r)), V[1])
  end
  if yes(O.incircle) then
    f:next()
    f:lua("z.H = " .. f:line(V[1], V[2]) .. ":midpoint()") f:new("H")
    circle(f, M, "H", "euclid circle")
    f:segment("euclid height", M, "H") E.square(f, V[2], "H", M, 0.25)
    f:segmentlabel(M, "H", quantity(f, text, find, "h", "h", E.length(q, h)), V[2])
  end
  f.step = 1
  outline(f, opt("euclid side", O.rest):sub(2, -2), table.unpack(V))
  f:segmentlabel(V[1], V[2], quantity(f, text, find, "a", "a", E.length(q, a)), M)
  f:points(nil, M, table.unpack(V))
  if on(O.names) then for i = 1, n do f:pointname(V[i], text, E.side(dir(M, V[i]) + (yes(O.symmetry) and pi / 4 or 0))) end end
  if not yes(O.symmetry) then f:pointname(M, text, "above") end
  f.step = f.steps
  low(f, { M }, M, r)(O, { "$\\alpha=\\dfrac{(n-2)\\cdot 180^\\circ}{n}" .. (next(find) == nil and eq(q, 180 - 360 / n) .. "^\\circ" or "") .. "$" }, yes(O.symmetry) and 0.55 or 0.4)
end }

C.polygonconstruction = { raw = true, known = D.set("radius;at;statement"), run = function(f, arg, O)
  local q = f.q
  local kind = trim(arg)
  local r = positive(num(O.radius, 2), "radius")
  local text = E.labeller(O)
  local V = {}
  local function name(n) f:pointname(n, text, E.side(dir("M", n))) end
  local function compass(M, A) f:tex("\\tkzCompass[euclid compass, delta=14](" .. M .. "," .. A .. ")") end
  start(f, O, "M")
  polar(f, "P_1", "M", r, kind == "hexagon" and 0 or 90)
  circle(f, "M", "P_1", "euclid circle")
  f:points(nil, "M", "P_1") f:pointname("M", text, kind == "hexagon" and "below" or "below left") name("P_1")
  if kind == "hexagon" then
    f:segment("euclid helper", "M", "P_1") f:segmentlabel("M", "P_1", text("r", "$r$"))
    V[1] = "P_1"
    for i = 2, 6 do
      f:next()
      V[i] = "P_" .. i polar(f, V[i], "M", r, 60 * (i - 1))
      compass(V[i - 1], V[i]) f:points(nil, V[i]) name(V[i])
    end
  elseif kind == "square" then
    polar(f, "P_3", "M", r, 270)
    f:next() longline(f, "euclid helper", "P_1", "P_3", 0.3) f:points(nil, "P_3") name("P_3")
    f:next()
    f:lua(("z.K = z.M + point:new(%s, 0)"):format(number(1.45 * r))) f:lua(("z.L = z.M - point:new(%s, 0)"):format(number(1.45 * r))) f:new("K", "L")
    compass("P_1", "K") compass("P_3", "K") compass("P_1", "L") compass("P_3", "L")
    f:next()
    f:segment("euclid helper", "K", "L") E.square(f, "K", "M", "P_1", 0.3)
    polar(f, "P_2", "M", r, 180) polar(f, "P_4", "M", r, 0)
    f:points(nil, "P_2", "P_4") f:pointname("P_2", text, "above left") f:pointname("P_4", text, "above right")
    V = { "P_1", "P_2", "P_3", "P_4" }
  elseif kind == "pentagon" then
    polar(f, "B", "M", r, 0) polar(f, "G", "M", r, 180) polar(f, "L", "M", r, 270)
    f:next() f:segment("euclid helper", "G", "B") f:segment("euclid helper", "P_1", "L") E.square(f, "B", "M", "P_1", 0.25)
    f:points("euclid helper point", "B") f:pointname("B", text, "right")
    f:next()
    f:lua("z.H = " .. f:line("M", "B") .. ":midpoint()") f:new("H") f:points(nil, "H") f:pointname("H", text, "below")
    mark(f, "|", { "M", "H" }, { "H", "B" })
    f:next()
    -- HK = HP_1, K auf GB
    f:lua(("z.K = z.H - point:new(%s, 0)"):format(number(r * sqrt(5) / 2))) f:new("K")
    local a = deg(dir("H", "P_1"))
    f:segment("euclid helper", "H", "P_1")
    f:tex(("\\draw[euclid compass] (P_1) arc[start angle=%s, end angle=180, radius=%s];"):format(short(a, 3), short(r * sqrt(5) / 2, 4)))
    f:points(nil, "K") f:pointname("K", text, "below")
    f:next()
    f:segment("euclid height", "P_1", "K")
    f:segmentlabel("P_1", "K", text("s", "$s$"), "H")
    V[1] = "P_1"
    for i = 2, 5 do V[i] = "P_" .. i polar(f, V[i], "M", r, 90 + 72 * (i - 1)) end
    local e = deg(dir("P_1", "P_2"))
    local k = deg(dir("P_1", "K")) % 360
    f:tex(("\\draw[euclid compass] (K) arc[start angle=%s, end angle=%s, radius=%s];"):format(short(k, 3), short(e % 360, 3), short(dist("P_1", "K"), 4)))
    f:points(nil, "P_2") name("P_2")
    for i = 3, 5 do f:next() compass(V[i - 1], V[i]) f:points(nil, V[i]) name(V[i]) end
  else fail("square, pentagon oder hexagon, nicht " .. kind) end
  f:next()
  outline(f, opt("euclid inner polygon", O.rest):sub(2, -2), table.unpack(V))
  local s = ({ hexagon = "s=r", square = "s=\\sqrt2\\,r", pentagon = "s=\\tfrac r2\\sqrt{10-2\\sqrt5}" })[kind]
  low(f, { "M" }, "M", r)(O, { "$" .. s .. (q.values and kind ~= "hexagon" and eq(q, dist(V[1], V[2])) .. unit(q) or "") .. "$" }, 0.6)
end }

--------------------------------------------------------------------------------
-- Abbildungen
--------------------------------------------------------------------------------
local figure_ = { { 0.6, 0.3 }, { 2.3, 0.6 }, { 1.1, 2 }, { 0.2, 1.4 } }
C.mapping = { free = true, known = D.set("kind;axis;center;vector;angle;factor;image;lines;at;statement"), run = function(f, P, O)
  local q = f.q
  local kind = given(O.kind) or "reflection"
  if not ({ reflection = 1, rotation = 1, translation = 1, ["point reflection"] = 1, glide = 1, shear = 1 })[kind] then fail("kind: reflection, rotation, point reflection, translation, glide oder shear, nicht " .. kind) end
  if #P < 1 then fail("mindestens ein Punkt erwartet") end
  if not present(P) then
    if #P > 4 then fail("Das Beispiel hat hoechstens 4 Punkte; sonst die Punkte vorher anlegen") end
    for i, n in ipairs(P) do f:lua(("%s = %s + point:new(%s, %s)"):format(z(n), E.origin(O), number(figure_[i][1]), number(figure_[i][2]))) f:new(n) end
  end
  local text, find = E.labeller(O), set(O.find)
  local tag = suffix(P[1])
  local function coordinate(s) local t = K.splittop((s:match("^%s*%((.*)%)%s*$") or "")) if #t == 2 then return num(t[1], 0), num(t[2], 0) end end
  local function free(n) return E.point(n) and n .. "_" .. tag or n end
  local W, own = {}, given(O.image) and E.names(O.image) or {}
  local from, to = {}, {}
  for i, n in ipairs(P) do
    W[i] = own[i] or n .. "'"
    if W[i]:match("'''$") then fail("Mehr als zwei Striche kennt tkz-elements nicht; Namen mit image angeben") end
    from[i], to[i] = z(n), z(W[i])
  end
  local x0, y0, x1 = E.point(P[1]).re, E.point(P[1]).im, -math.huge
  for _, n in ipairs(P) do x1 = max(x1, E.point(n).re) end
  local lines, after = {}, nil                 -- after: Linien ueber den Figuren
  local function images(object, args) f:lua(("%s = %s(%s)"):format(table.concat(to, ", "), object, (args and args .. ", " or "") .. table.concat(from, ", "))) f:new(table.unpack(W)) end
  if kind == "reflection" or kind == "glide" or kind == "shear" then
    local t = given(O.axis) and K.splittop(K.stripbraces(O.axis))
    if t and #t ~= 2 then fail("axis: zwei Punkte erwartet, zum Beispiel {G,H} oder {(3,0),(3.5,2)}") end
    local G = {}
    for i = 1, 2 do
      local s = t and trim(t[i])
      local x, y
      if s then x, y = coordinate(s) end
      if s and not x then
        if not E.point(s) then fail("Punkt " .. s .. " der Achse gibt es nicht") end
        G[i] = s
      else
        if not s then
          if kind == "shear" then x, y = x0 - 0.6 + (i - 1) * 4.2, y0 - 0.8
          else x, y = x1 + 1 + (i - 1) * 0.35, y0 - 0.3 + (i - 1) * 2.2 end
        end
        G[i] = free(i == 1 and "G" or "H")
        f:lua(("%s = point:new(%s, %s)"):format(z(G[i]), number(x), number(y))) f:new(G[i])
      end
    end
    if dist(G[1], G[2]) < 1e-6 then fail("axis: zwei verschiedene Punkte erwartet") end
    f:next()
    longline(f, "euclid map axis", G[1], G[2], 0.3)
    f:segmentlabel(G[1], G[2], text("g", "$g$"), P[1], nil, "1.1")
    if kind ~= "shear" then images(f:line(G[1], G[2]) .. ":reflection") end
    if kind == "shear" then
      local m = O.factor == nil and O.angle ~= nil and math.tan(rad(num(O.angle, 40))) or num(O.factor, 0.8)
      local far, h = 1, -1
      for i, n in ipairs(P) do
        local F = "F_" .. suffix(n)
        f:lua(("%s = %s:projection(%s)"):format(z(F), f:line(G[1], G[2]), z(n))) f:new(F)
        f:lua(("%s = %s + %s * point:new(0, -1) * (%s - %s)"):format(to[i], from[i], number(m), from[i], z(F))) f:new(W[i])
        if dist(n, F) > h + 1e-6 then far, h = i, dist(n, F) end
      end
      f:next()
      local n, F = P[far], "F_" .. suffix(P[far])
      local at = f.step
      if on(O.lines) then after = function()
        f.step = at
        for i, p in ipairs(P) do if dist(p, W[i]) > 0.05 then f:segment("euclid map arrow", p, W[i]) end end
        if h > 0.05 and abs(m) > 1e-3 then
          f:segment("euclid helper", F, n) f:segment("euclid helper", F, W[far])
          E.square(f, n, F, dist(F, G[2]) > 0.05 and G[2] or G[1], 0.22)
          f:angle(n, F, W[far], { fill = fills[1], text = quantity(f, text, find, "angle", "\\varphi", E.degrees(q, deg(math.atan(abs(m))))) })
        end
      end end
      lines = { "$\\overline{" .. E.mathname(n) .. E.mathname(W[far]) .. "}=" .. E.show(q, abs(m)) .. "\\cdot d(" .. E.mathname(n) .. ",g)$" .. (#P > 2 and (de(f) and ", der Flächeninhalt bleibt gleich" or ", the area stays the same") or "") }
    elseif kind == "glide" then
      local s = num(O.vector, 1.5)
      for i = 1, #P do f:lua(("%s = %s + %s * (%s - %s)"):format(to[i], to[i], number(s / dist(G[1], G[2])), z(G[2]), z(G[1]))) f:new(W[i]) end
      lines = { de(f) and "Gleitspiegelung: spiegeln und an der Achse entlang verschieben" or "glide reflection: reflect and move along the axis" }
    else lines = { de(f) and "$g$ ist die Mittelsenkrechte von $" .. E.mathname(P[1]) .. E.mathname(W[1]) .. "$" or "$g$ is the perpendicular bisector of $" .. E.mathname(P[1]) .. E.mathname(W[1]) .. "$" } end
    f:next()
    if on(O.lines) and kind == "reflection" then
      for i, n in ipairs(P) do if dist(n, W[i]) > 1e-3 then
        f:segment("euclid helper", n, W[i])
        local F = "F_" .. suffix(n)
        f:lua(z(F) .. " = 0.5 * (" .. z(n) .. " + " .. z(W[i]) .. ")") f:new(F)
        E.square(f, W[i], F, dist(F, G[2]) > 0.05 and G[2] or G[1], 0.22)
        mark(f, ("|"):rep(min(i, 3)), { n, F }, { F, W[i] })
      end end
    end
  elseif kind == "rotation" or kind == "point reflection" then
    local s = given(O.center)
    local Z, x, y
    if s then x, y = coordinate(s) end
    if s and not x then if not E.point(s) then fail("Punkt " .. s .. " gibt es nicht") end Z = s
    else
      if not s then x, y = x1 + (kind == "rotation" and 0.9 or 1.3), y0 + (kind == "rotation" and -0.4 or 0.9) end
      Z = free("Z")
      f:lua(("%s = point:new(%s, %s)"):format(z(Z), number(x), number(y))) f:new(Z)
    end
    local w = kind == "rotation" and num(O.angle, -80) or 180
    f:points(nil, Z) f:pointname(Z, text, "below")
    images(z(Z) .. (kind == "rotation" and ":rotation" or ":symmetry"), kind == "rotation" and "math.rad(" .. number(w) .. ")" or nil)
    f:next()
    if on(O.lines) then
      for i, n in ipairs(P) do
        if kind == "point reflection" then f:segment("euclid helper", n, W[i]) mark(f, ("|"):rep(min(i, 3)), { n, Z }, { Z, W[i] })
        elseif dist(Z, n) > 1e-3 then
          local a = deg(dir(Z, n))
          f:tex(("\\draw[euclid helper] (%s) arc[start angle=%s, end angle=%s, radius=%s];"):format(n, short(a, 3), short(a + w, 3), short(dist(Z, n), 4)))
        end
      end
      if kind == "rotation" and dist(Z, P[1]) > 1e-3 then
        f:segment("euclid helper", Z, P[1]) f:segment("euclid helper", Z, W[1])
        local u, v = P[1], W[1]
        if w < 0 then u, v = v, u end
        f:angle(u, Z, v, { fill = fills[1], text = quantity(f, text, find, "angle", "\\varphi", E.degrees(q, w)), reflex = abs(w) % 360 > 180, right = false })
      end
    end
    lines = { "$" .. "\\overline{" .. E.mathname(Z) .. E.mathname(P[1]) .. "}=\\overline{" .. E.mathname(Z) .. E.mathname(W[1]) .. "}" .. (kind == "rotation" and ",\\quad\\varphi=" .. E.degrees(q, w) or "") .. "$" }
  else
    local x, y = 3.2, 0.9
    if given(O.vector) then x, y = coordinate(O.vector) if not x then fail("vector: Verschiebung wie {(3,0.7)} erwartet") end end
    f:lua(("z.V = point:new(%s, %s)"):format(number(x), number(y)))
    for i = 1, #P do f:lua(("%s = %s + z.V"):format(to[i], from[i])) f:new(W[i]) end
    f:next()
    if on(O.lines) then
      for i, n in ipairs(P) do f:segment("euclid map arrow", n, W[i]) end
      f:segmentlabel(P[#P], W[#P], text("v", "$\\vec v$"), P[1])
    end
    lines = { "$\\vec v=\\begin{pmatrix}" .. E.show(q, x) .. "\\\\" .. E.show(q, y) .. "\\end{pmatrix}$" }
  end
  f:next()
  local function draw(L, style, line)
    if #L > 2 then fill(f, style, table.unpack(L)) outline(f, line, table.unpack(L)) elseif #L == 2 then f:segment(line, L[1], L[2]) end
    f:points(nil, table.unpack(L))
    if #L > 2 then
      f:vertices(L, text)
    else for _, n in ipairs(L) do f:pointname(n, text, "above") end end
  end
  draw(W, "euclid map image", opt("euclid side", O.rest):sub(2, -2))
  f.step = 1
  draw(P, "euclid map original", "euclid side")
  if after then after() f.step = 1 f:points(nil, table.unpack(P)) f.step = f.steps f:points(nil, table.unpack(W)) end
  f.step = f.steps
  local all = { table.unpack(P) }
  for _, n in ipairs(W) do all[#all + 1] = n end
  low(f, all)(O, lines, kind == "shear" and 1.3 or 0.7)
end }

--------------------------------------------------------------------------------
-- Zusammengesetzte Flaechen
--------------------------------------------------------------------------------
-- Der Rand laeuft von Ecke zu Ecke, jede Seite ist eine Strecke oder ein Bogen. Bogen: Mittelpunktswinkel
-- in Grad, positiv nach aussen, negativ nach innen. Loecher sind Kreise oder Vielecke.
-- kind: Ecken und Boegen, names = Texte der Seiten, parts = Teilflaechen { deutsch, englisch, Formel, Wert }
-- (Teile mit negativem Wert werden abgezogen), formulas = { Flaeche, Umfang }.
local composites = {}
function composites.window(v)
  local a, b = v("a", 3), v("b", 2.4)
  return { points = { { 0, 0 }, { a, 0 }, { a, b }, { 0, b } }, arcs = { [3] = 180 }, names = { "a", "b" }, lines = { { 3, 4 } },
    formulas = { "ab+\\tfrac12\\pi r^2", "a+2b+\\pi r" } }
end
function composites.stadium(v)
  local a, b = v("a", 4), v("b", 2.4)
  return { points = { { 0, 0 }, { a, 0 }, { a, b }, { 0, b } }, arcs = { [2] = 180, [4] = 180 }, names = { "a" }, lines = { { 2, 3 }, { 4, 1 } },
    formulas = { "2ar+\\pi r^2", "2a+2\\pi r" } }
end
function composites.house(v)
  local a, b, h = v("a", 4), v("b", 2.2), v("h", 1.6)
  return { points = { { 0, 0 }, { a, 0 }, { a, b }, { a / 2, b + h }, { 0, b } }, names = { "a", "b", "s" }, lines = { { 3, 5 } }, height = { 4, 3, 5, "h", h },
    parts = { { "Rechteck", "rectangle", "a\\cdot b", a * b }, { "Dreieck", "triangle", "\\tfrac12\\,a\\cdot h", a * h / 2 } },
    formulas = { "ab+\\tfrac12ah", "a+2b+2s" } }
end
function composites.lshape(v)
  local a, b, c, d = v("a", 5), v("b", 3.6), v("c", 1.6), v("d", 2)
  if c >= b or d >= a then fail("lshape: c muss kleiner als b und d kleiner als a sein") end
  return { points = { { 0, 0 }, { a, 0 }, { a, c }, { d, c }, { d, b }, { 0, b } }, names = { "a", "c", nil, nil, "d", "b" }, lines = { { 4, nil, 0, c } },
    parts = { { "unteres Rechteck", "lower rectangle", "a\\cdot c", a * c }, { "oberes Rechteck", "upper rectangle", "d\\cdot(b-c)", d * (b - c) } },
    formulas = { "ac+d(b-c)", "2a+2b" } }
end
function composites.frame(v)
  local a, b, c = v("a", 4.6), v("b", 3), v("c", 0.6)
  if 2 * c >= min(a, b) then fail("frame: Der Rand c ist zu breit") end
  return { points = { { 0, 0 }, { a, 0 }, { a, b }, { 0, b } }, names = { "a", "b" }, inner = { { c, c }, { a - c, c }, { a - c, b - c }, { c, b - c } }, width = c,
    parts = { { "Rechteck", "rectangle", "a\\cdot b", a * b }, { "Ausschnitt", "cut-out", "(a-2c)(b-2c)", -(a - 2 * c) * (b - 2 * c) } },
    formulas = { "ab-(a-2c)(b-2c)", "4a+4b-8c" } }
end
function composites.corner(v)
  local a = v("a", 3.4)
  return { points = { { 0, 0 }, { a, 0 }, { 0, a } }, arcs = { [2] = -90 }, names = { "a", nil, "a" }, ghost = { { a, 0 }, { a, a }, { 0, a } },
    parts = { { "Quadrat", "square", "a^2", a * a }, { "Viertelkreis", "quarter circle", "\\tfrac14\\pi a^2", -pi * a * a / 4 } },
    formulas = { "a^2-\\tfrac14\\pi a^2", "2a+\\tfrac12\\pi a" } }
end
function composites.leaf(v)
  local a = v("a", 3.4)
  return { points = { { 0, 0 }, { a, a } }, arcs = { 90, 90 }, names = {}, ghost = { { 0, 0 }, { a, 0 }, { a, a }, { 0, a }, { 0, 0 } }, ghostname = "a",
    parts = { { "zwei Viertelkreise", "two quarter circles", "2\\cdot\\tfrac14\\pi a^2", pi * a * a / 2 }, { "Quadrat", "square", "a^2", -a * a } },
    formulas = { "\\tfrac12\\pi a^2-a^2", "\\pi a" } }
end
function composites.arbelos(v)
  local a, b = v("a", 3), v("b", 1.8)
  return { points = { { 0, 0 }, { a, 0 }, { a + b, 0 } }, arcs = { -180, -180, 180 }, names = {}, below = { "a", "b" },
    parts = { { "großer Halbkreis", "large semicircle", "\\tfrac18\\pi(a+b)^2", pi * (a + b) ^ 2 / 8 }, { "Halbkreis über $a$", "semicircle on $a$", "\\tfrac18\\pi a^2", -pi * a * a / 8 },
      { "Halbkreis über $b$", "semicircle on $b$", "\\tfrac18\\pi b^2", -pi * b * b / 8 } },
    formulas = { "\\tfrac14\\pi ab", "\\pi(a+b)" } }
end
local function at(f, P, s) -- "BC" oder "B-C" -> Nummer der Seite
  for i, p in ipairs(P) do
    local r = P[i % #P + 1]
    if s == p .. r or s == p .. "-" .. r then return i end
    if #P > 2 and (s == r .. p or s == r .. "-" .. p) then return i end
  end
  fail("Die Seite " .. s .. " gibt es nicht")
end
local function arcdata(A, B, w) -- Bogen von A nach B: Mittelpunkt, Radius, Startwinkel
  local a, b = E.point(A), E.point(B)
  local c = dist(A, B)
  local r = c / 2 / math.sin(rad(abs(w)) / 2)
  local d = math.cos(rad(abs(w)) / 2) * r * (w > 0 and 1 or -1) -- Mittelpunkt links der Sehne, wenn der Bogen rechts liegt
  local ux, uy = (b.re - a.re) / c, (b.im - a.im) / c
  local mx, my = (a.re + b.re) / 2 - uy * d, (a.im + b.im) / 2 + ux * d
  return mx, my, r, math.deg(math.atan(a.im - my, a.re - mx))
end
C.compositearea = { free = true, known = D.set("kind;a;b;c;d;h;at;arcs;holes;lines;radii;statement"), run = function(f, P, O)
  local q, n = f.q, #P
  local text, find = E.labeller(O), set(O.find)
  local data = { arcs = {}, names = {} }
  local kind = given(O.kind)
  if kind or not present(P) then
    kind = kind or n == 4 and "window" or fail("Ohne kind muessen die Ecken im Bild schon stehen, zum Beispiel mit \\euclidPoints")
    local make = composites[kind] or fail("kind " .. kind .. " unbekannt (window, stadium, house, lshape, frame, corner, leaf, arbelos)")
    data = make(function(k, x) return positive(num(O[k], x), k) end)
    data.arcs = data.arcs or {}
    if #data.points ~= n then fail("kind=" .. kind .. " braucht " .. #data.points .. " Ecken, angegeben sind " .. n) end
    start(f, O, P[1])
    for i = 2, n do place(f, P[i], P[1], data.points[i][1], data.points[i][2]) end
  end
  if n < 2 then fail("Mindestens zwei Ecken erwartet") end
  if given(O.arcs) then
    for k, w in pairs(K.parse(K.stripbraces(tostring(O.arcs))).map) do
      w = w == "out" and 180 or w == "in" and -180 or tonumber(w) or fail("arcs: " .. k .. ": out, in oder ein Winkel in Grad erwartet")
      if w == 0 or abs(w) >= 360 then fail("arcs: Der Winkel muss zwischen 0 und 360 Grad liegen") end
      data.arcs[at(f, P, k)] = w
    end
    data.parts, data.formulas = nil, nil
  end
  -- Umlaufsinn, dann ist aussen immer rechts
  local double = 0
  for i = 1, n do local a, b = E.point(P[i]), E.point(P[i % n + 1]) double = double + a.re * b.im - a.im * b.re end
  local turn = double < -1e-9 and -1 or 1
  local area, rim = abs(double) / 2, 0
  local parts = {}
  if area > 1e-9 then
    local right = n == 4
    for i = 1, n do if abs(angle(P[(i - 2) % n + 1], P[i], P[i % n + 1]) - 90) > 1e-3 then right = false end end
    parts[1] = right and { "Rechteck", "rectangle", E.show(q, dist(P[1], P[2])) .. "\\cdot" .. E.show(q, dist(P[2], P[3])), area }
      or n == 3 and { "Dreieck $" .. table.concat(P) .. "$", "triangle $" .. table.concat(P) .. "$", nil, area }
      or { "Vieleck $" .. table.concat(P) .. "$", "polygon $" .. table.concat(P) .. "$", nil, area }
  end
  local path, rays = { "(" .. P[1] .. ")" }, {}
  for i = 1, n do
    local A, B = P[i], P[i % n + 1]
    local w = data.arcs[i]
    if w then
      local mx, my, r, from = arcdata(A, B, w * turn)
      local s = rad(abs(w))
      local piece = r * r / 2 * (s - math.sin(s)) * (w > 0 and 1 or -1)
      area, rim = area + piece, rim + r * s
      local R = E.show(q, r)
      parts[#parts + 1] = abs(w) == 180 and { "Halbkreis über $" .. A .. B .. "$", "semicircle on $" .. A .. B .. "$", "\\tfrac12\\pi\\cdot" .. R .. "^2", piece }
        or { "Kreisabschnitt über $" .. A .. B .. "$", "circular segment on $" .. A .. B .. "$", nil, piece }
      path[#path + 1] = ("arc[start angle=%s, delta angle=%s, radius=%s]"):format(short(from, 4), short(w * turn, 4), short(r, 5))
      if abs(w) >= 120 or kind or O.radii ~= nil then rays[#rays + 1] = { A .. B, mx, my, r, from + w * turn * (abs(w) == 180 and 0.32 or 0.5) } end
    else
      rim = rim + dist(A, B)
      path[#path + 1] = i == n and "-- cycle" or "-- (" .. B .. ")"
    end
  end
  if data.arcs[n] then path[#path + 1] = "-- cycle" end
  -- Loecher
  local names, holes, count = {}, {}, 0
  local function polygonhole(list, tag)
    local s = 0
    for i = 1, #list do local a, b = E.point(list[i]), E.point(list[i % #list + 1]) s = s + a.re * b.im - a.im * b.re rim = rim + dist(list[i], list[i % #list + 1]) end
    area = area - abs(s) / 2
    parts[#parts + 1] = { "Loch $" .. tag .. "$", "hole $" .. tag .. "$", nil, -abs(s) / 2 }
    path[#path + 1] = "(" .. table.concat(list, ") -- (") .. ") -- cycle"
  end
  if data.inner then
    for i, c in ipairs(data.inner) do names[i] = "H_" .. i place(f, names[i], P[1], c[1], c[2]) end
    polygonhole(names, "H")
  end
  if given(O.holes) then
    for _, e in ipairs(K.parse(K.stripbraces(tostring(O.holes))).order) do
      if e.v then
        local r = tonumber(e.v) or fail("holes: Radius erwartet, zum Beispiel holes={M=0.8}")
        positive(r, "holes: Der Radius")
        local M = e.k
        local x, y = e.k:match("^%(%s*([%-%d%.]+)%s*,%s*([%-%d%.]+)%s*%)$")
        count = count + 1
        if x then M = "M_" .. count f:lua(("%s = point:new(%s, %s)"):format(z(M), x, y)) f:new(M)
        elseif not E.point(M) then fail("holes: Punkt " .. M .. " gibt es in diesem Bild nicht") end
        area, rim = area - pi * r * r, rim + 2 * pi * r
        parts[#parts + 1] = { "Kreis um $" .. E.mathname(M) .. "$", "circle around $" .. E.mathname(M) .. "$", "\\pi\\cdot" .. E.show(q, r) .. "^2", -pi * r * r }
        path[#path + 1] = "(" .. M .. ") circle[radius=" .. short(r, 4) .. "]"
        holes[#holes + 1] = { M, r }
      else
        local list = {}
        for p in (e.k .. (e.k:find("-") and "-" or "")):gmatch(e.k:find("-") and "([^%-]+)%-" or "%a[%d']*") do list[#list + 1] = p end
        for _, p in ipairs(list) do if not E.point(p) then fail("holes: Punkt " .. p .. " gibt es in diesem Bild nicht") end end
        if #list < 3 then fail("holes: M=0.8 oder ein Vieleck wie PQRS erwartet") end
        polygonhole(list, table.concat(list))
      end
    end
  end
  if area <= 1e-9 then fail("Die Flaeche ist nicht positiv; Boegen und Loecher passen nicht zu den Ecken") end
  parts = data.parts or parts
  E.composite = { parts = parts, area = area, rim = rim }
  f:tex("\\filldraw" .. opt("euclid composite area", #names + #holes > 0 and "even odd rule" or given(O.holes) and "even odd rule" or nil, O.rest) .. " " .. table.concat(path, " ") .. ";")
  -- Seiten
  local function value(k, base, val)
    local own = text(k, base and "$" .. base .. "$" or (q.values or find[k]) and "" or nil)
    if base or own and own ~= "" then return quantity(f, function() return own end, find, k, base or k, val) end
    if find[k] then return "$" .. (q.solutions and "\\textcolor{red!75!black}{" .. val .. "}" or "{?}") .. "$" end
    return q.values and text(k, "$" .. val .. "$") or nil
  end
  local ghosts = data.ghost
  if ghosts then
    local t = {}
    local o = E.point(P[1])
    for i, g in ipairs(ghosts) do t[i] = ("(%s,%s)"):format(short(o.re + g[1], 4), short(o.im + g[2], 4)) end
    f:tex("\\draw[euclid second] " .. table.concat(t, " -- ") .. ";")
  end
  for i = 1, n do
    local A, B = P[i], P[i % n + 1]
    if not data.arcs[i] then
      local base = data.names[i]
      local key_ = base or A .. B
      if base or not kind then f:segmentlabel(A, B, value(key_, base, E.length(q, dist(A, B))), turn > 0 or nil) end
    end
  end
  if data.below then
    for i, k in ipairs(data.below) do f:measure(P[i], P[i + 1], 0.85, value(k, k, E.length(q, dist(P[i], P[i + 1])))) end
  end
  if data.ghostname then
    local o, e = E.point(P[1]), data.points[2]
    f:lua(("z.G_0 = %s + point:new(%s, 0)"):format(z(P[1]), number(e[1]))) f:new("G_0")
    f:segmentlabel(P[1], "G_0", value(data.ghostname, data.ghostname, E.length(q, e[1])), P[2])
  end
  if data.width then
    local c = data.width
    f:lua(("z.K_0 = %s + point:new(0, %s)"):format(z(P[1]), number(data.points[3][2] / 2))) f:lua(("z.L_0 = z.K_0 + point:new(%s, 0)"):format(number(c))) f:new("K_0", "L_0")
    f:segment("euclid height", "K_0", "L_0") f:pointlabel("K_0", value("c", "c", E.length(q, c)), "left")
  end
  -- Radien der Boegen und Loecher
  if K.bool(O.radii, not (kind == "corner" or kind == "leaf" or kind == "arbelos")) then
    local done = {}
    for i, r in ipairs(rays) do
      if not (kind and done[1]) then
        done[1] = true
        local N, S = "N_" .. i, "S_" .. i
        f:lua(("%s = point:new(%s, %s)"):format(z(N), number(r[2]), number(r[3]))) f:lua(("%s = %s + point:polar_deg(%s, %s)"):format(z(S), z(N), number(r[4]), number(r[5]))) f:new(N, S)
        f:segment("euclid height", N, S) f:points("euclid helper point", N)
        f:segmentlabel(N, S, value(kind and "r" or r[1], "r", E.length(q, r[4])), nil)
      end
    end
    for i, h in ipairs(holes) do
      local S = "R_" .. i
      f:lua(("%s = %s + point:polar_deg(%s, 40)"):format(z(S), z(h[1]), number(h[2]))) f:new(S)
      f:segment("euclid height", h[1], S) f:points("euclid helper point", h[1])
      f:segmentlabel(h[1], S, value(h[1], "r", E.length(q, h[2])), nil)
    end
  end
  f:points(nil, table.unpack(P))
  for i, p in ipairs(P) do f:pointname(p, text, data.below and (i == 1 and "left" or i == 2 and "below" or "right") or n == 2 and (i == 1 and "below left" or "above right") or gap(p, { P[(i - 2) % n + 1], P[i % n + 1] })) end
  -- Zerlegung
  local cuts = {}
  if given(O.lines) then
    for _, s in ipairs(K.splittop(K.stripbraces(tostring(O.lines)))) do
      s = trim(s)
      local a, b
      for _, x in ipairs(P) do for _, y in ipairs(P) do if x ~= y and (s == x .. y or s == x .. "-" .. y) then a, b = x, y end end end
      if not a then fail("lines: " .. s .. " verbindet keine zwei Ecken") end
      cuts[#cuts + 1] = { a, b }
    end
  elseif data.lines and K.bool(O.lines, true) then
    for _, l in ipairs(data.lines) do
      if l[2] then cuts[#cuts + 1] = { P[l[1]], P[l[2]] }
      else place(f, "E_0", P[1], l[3], l[4]) cuts[#cuts + 1] = { P[l[1]], "E_0" } end
    end
  end
  if #cuts > 0 then f:next() for _, c in ipairs(cuts) do f:segment("euclid second", c[1], c[2]) end end
  if data.height and K.bool(O.lines, true) then
    local h = data.height
    f:lua(("z.H_0 = %s:projection(%s)"):format(f:line(P[h[2] ], P[h[3] ]), z(P[h[1] ]))) f:new("H_0")
    f:segment("euclid height", P[h[1] ], "H_0") E.square(f, P[h[1] ], "H_0", P[h[2] ], 0.25)
    f:segmentlabel(P[h[1] ], "H_0", value(h[4], h[4], E.length(q, h[5])), true)
  end
  f.step = f.steps
  -- Aussage
  local function result(k, formula, x, u)
    local val = E.show(q, x) .. unit(q, u)
    local s = k .. (formula and "=" .. formula or "")
    if find[k] then return s .. "=" .. (q.solutions and "\\textcolor{red!75!black}{" .. val .. "}" or "{?}") end
    if q.values or not formula then return s .. eq(q, x) .. unit(q, u) end
    return s
  end
  local F_ = data.formulas or {}
  local room, bottom = 0, math.huge              -- Boegen, die unter die Ecken reichen
  for _, p in ipairs(P) do bottom = min(bottom, E.point(p).im) end
  for i = 1, n do if data.arcs[i] then
    local mx, my, rr, from = arcdata(P[i], P[i % n + 1], data.arcs[i] * turn)
    for j = 0, 24 do room = max(room, bottom - my - rr * math.sin(rad(from + data.arcs[i] * turn * j / 24))) end
  end end
  low(f, P)(O, { "$" .. result("F", F_[1], area, "^2") .. "$", "$" .. result("U", F_[2], rim) .. "$" }, (data.below and 1.3 or 0.8) + room)
end }
E.texts.solvecompositearea = { known = D.set("perimeter"), run = function(q, O)
  local c = E.composite or fail("Erst eine Figur mit \\euclidCompositeArea zeichnen")
  local rows, sum = {}, {}
  for i, p in ipairs(c.parts) do
    local val = abs(p[4])
    rows[#rows + 1] = "F_{" .. i .. "} &" .. (p[3] and "=" .. p[3] or "") .. eq(q, val) .. unit(q, "^2") .. " && \\text{" .. p[q.lang == "de" and 1 or 2] .. "}"
    sum[#sum + 1] = (p[4] < 0 and "-" or i > 1 and "+" or "") .. "F_{" .. i .. "}"
  end
  rows[#rows + 1] = "F &=" .. table.concat(sum) .. eq(q, c.area) .. unit(q, "^2")
  if K.bool(O.perimeter, true) then rows[#rows + 1] = "U &" .. eq(q, c.rim) .. unit(q) end
  return "\\ensuremath{\\displaystyle \\begin{aligned}[t]" .. table.concat(rows, "\\\\[2pt]") .. "\\end{aligned}}"
end }

--------------------------------------------------------------------------------
-- Kreisteile: Sektor, Segment, Kreisring, Ringsektor
--------------------------------------------------------------------------------
C.sector = { args = 1, free = true, known = D.set("kind;radius;inner;angle;direction;at;statement"), run = function(f, P, O)
  local q, M = f.q, P[1]
  local kind = given(O.kind) or "sector"
  if not ({ sector = 1, segment = 1, ring = 1, ringsector = 1 })[kind] then fail("kind " .. kind .. " unbekannt (sector, segment, ring, ringsector)") end
  local text, find = E.labeller(O), set(O.find)
  local r, w, v = positive(num(O.radius, 2), "radius"), num(O.angle, kind == "segment" and 110 or 70), num(O.direction, 0)
  local ring = kind == "ring" or kind == "ringsector"
  local i = ring and positive(num(O.inner, 0.6 * r), "inner") or 0
  if ring and i >= r then fail("inner muss kleiner als radius sein") end
  if w <= 0 or w >= 360 then fail("angle muss zwischen 0 und 360 Grad liegen") end
  if not present(P) then start(f, O, M) end
  polar(f, "A", M, r, v) polar(f, "B", M, r, v + (kind == "ring" and 90 or w))
  if ring then polar(f, "C", M, i, v) polar(f, "D", M, i, v + (kind == "ring" and 90 or w)) end
  local function arc(from, delta, rr) return ("arc[start angle=%s, delta angle=%s, radius=%s]"):format(short(from, 3), short(delta, 3), short(rr, 4)) end
  local style = opt("euclid composite area", O.rest)
  circle(f, M, "A", kind == "ring" and "euclid circle" or "euclid second")
  if ring then circle(f, M, "C", kind == "ring" and "euclid circle" or "euclid second") end
  f:next()
  if kind == "ring" then
    f:tex("\\filldraw" .. opt("euclid composite area", "even odd rule", O.rest) .. " (" .. M .. ") circle[radius=" .. short(r, 4) .. "] circle[radius=" .. short(i, 4) .. "];")
    f:segment("euclid height", M, "B") f:segmentlabel(M, "B", quantity(f, text, find, "R", "R", E.length(q, r)), nil, nil, short(1 - (1 - i / r) / 2, 3))
    f:segment("euclid height", M, "C") f:segmentlabel(M, "C", quantity(f, text, find, "r", "r", E.length(q, i)), "B")
  elseif kind == "ringsector" then
    f:tex("\\filldraw" .. style .. " (A) " .. arc(v, w, r) .. " -- (D) " .. arc(v + w, -w, i) .. " -- cycle;")
    f:segment("euclid second", M, "C") f:segment("euclid second", M, "D")
    f:segmentlabel(M, "B", quantity(f, text, find, "R", "R", E.length(q, r)), "A", nil, short((1 + i / r) / 2, 3)) f:segmentlabel(M, "C", quantity(f, text, find, "r", "r", E.length(q, i)), "B")
  elseif kind == "sector" then
    f:tex("\\filldraw" .. style .. " (" .. M .. ") -- (A) " .. arc(v, w, r) .. " -- cycle;")
    f:segmentlabel(M, "A", quantity(f, text, find, "r", "r", E.length(q, r)), "B")
  else
    f:tex("\\filldraw" .. style .. " (A) " .. arc(v, w, r) .. " -- cycle;")
    f:segment("euclid second", M, "A") f:segment("euclid second", M, "B")
    f:segmentlabel(M, "A", quantity(f, text, find, "r", "r", E.length(q, r)), "B")
    f:segmentlabel("A", "B", quantity(f, text, find, "s", "s", E.length(q, dist("A", "B"))), nil)
  end
  if kind ~= "ring" then
    f:angle("A", M, "B", { text = quantity(f, text, find, "alpha", "\\alpha", E.degrees(q, w)), reflex = true, right = false, fill = fills[1] })
    polar(f, "N", M, r, v + w / 2)
    local b = quantity(f, text, find, "b", "b", E.length(q, r * rad(w)))
    if b then f:tex("\\tkzLabelPoint[euclid label, " .. E.side(rad(v + w / 2)) .. "](N){" .. b .. "}") end
    f:points(nil, "A", "B") f:pointname("A", text, E.side(rad(v))) f:pointname("B", text, E.side(rad(v + w)))
  end
  f:points(nil, M) f:pointname(M, text, kind == "ring" and "below left" or E.side(rad(v + w / 2 + 180)))
  local part = "\\dfrac{\\alpha}{360^\\circ}\\cdot"
  local function res(k, formula, x, u)
    if find[k] then return "$" .. k .. "=" .. formula .. "=" .. (q.solutions and "\\textcolor{red!75!black}{" .. E.show(q, x) .. unit(q, u) .. "}" or "{?}") .. "$" end
    return "$" .. k .. "=" .. formula .. (q.values and eq(q, x) .. unit(q, u) or "") .. "$"
  end
  local s = rad(w)
  local rows = kind == "ring" and { res("F", "\\pi(R^2-r^2)", pi * (r * r - i * i), "^2") }
    or kind == "ringsector" and { res("F", part .. "\\pi(R^2-r^2)", s / 2 * (r * r - i * i), "^2") }
    or { res("b", part .. "2\\pi r", r * s), "[4pt]" .. (kind == "sector" and res("F", part .. "\\pi r^2", s / 2 * r * r, "^2")
      or res("F", part .. "\\pi r^2-\\tfrac12r^2\\sin\\alpha", r * r / 2 * (s - math.sin(s)), "^2")) }
  low(f, { M }, M, r)(O, rows, 0.6)
end }
return E
