-- hhgym-euclid-surveying.lua -- Vermessung (Bibliothek surveying)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
local E = require("hhgym-euclid")
local K = require("hhgym-base")
local D = require("hhgym-base-draw")
local key, number, short, opt = E.key, E.number, E.short, E.opt
local num, trim = D.reader("hhgym-euclid").num, K.trim
local rad, deg, min, max, sqrt = math.rad, math.deg, math.min, math.max, math.sqrt
local C = E.commands
local function fail(s) error(s, 0) end
local function sin(w) return math.sin(rad(w)) end
local function cos(w) return math.cos(rad(w)) end
local function tan(w) return math.tan(rad(w)) end
local function polar(r, w) return { r * cos(w), r * sin(w) } end

-- Eine Aufgabe besteht aus
--   data    { Schluessel, Zeichen, Vorgabe, Einheit } fuer die gemessenen Groessen
--   results { Schluessel, Zeichen, Einheit } fuer die berechneten
--   solve   ergaenzt d um die Ergebnisse und liefert die Punkte in Metern (Name -> { x, y })
--   draw    zeichnet; o.length, o.angle und o.measure setzen die Beschriftungen
--   formula Zeilen der Aussage { linke Seite, Formel, Schluessel des Ergebnisses }
-- Einheit "m" wird durch die Option unit ersetzt, "deg" ist Grad.
local tasks = {}

local function ground(f, A, B) f:tex("\\draw[euclid ground] (" .. A .. ") -- (" .. B .. ");") end
local function sight(f, ...) for _, s in ipairs({ ... }) do f:segment("euclid sight line", s[1], s[2]) end end
local function tower(f, A, B) f:segment("euclid tower", A, B) end

tasks.tower = { width = 6,
  data = { { "e", "e", 30, "m" }, { "alpha", "\\alpha", 35, "deg" }, { "a", "a", 1.6, "m" } }, results = { { "h", "h", "m" } },
  check = function(d) return d.alpha < 85 or "alpha muss kleiner als 85 Grad sein" end,
  solve = function(d)
    d.h = d.e * tan(d.alpha) + d.a
    return { A = { 0, d.a }, G = { 0, 0 }, F = { d.e, 0 }, L = { d.e, d.a }, S = { d.e, d.h } }
  end,
  draw = function(f, o)
    ground(f, "G", "F") tower(f, "F", "S")
    f:segment("euclid observer", "G", "A") f:segment("euclid second", "A", "L") sight(f, { "A", "S" })
    f:next()
    o.angle("alpha", "L", "A", "S", 1) E.square(f, "A", "L", "S", 0.22)
    o.measure("e", "G", "F", 0.5) o.length("a", "G", "A", nil) o.measure("h", "F", "S", 0.95)
    o.points({ "A", "above" }, { "S", "above" }) return 1
  end,
  formula = { { "h", "e\\cdot\\tan\\alpha+a", "h" } } }

tasks.baseline = { width = 7.5,
  data = { { "s", "s", 40, "m" }, { "alpha", "\\alpha", 28, "deg" }, { "beta", "\\beta", 44, "deg" } }, results = { { "h", "h", "m" }, { "e", "e", "m" } },
  check = function(d) return d.alpha < d.beta and d.beta < 90 or "Es muss alpha < beta < 90 Grad gelten" end,
  solve = function(d)
    d.h = d.s * sin(d.alpha) * sin(d.beta) / sin(d.beta - d.alpha)
    d.e = d.h / tan(d.beta)
    return { A = { 0, 0 }, B = { d.s, 0 }, F = { d.s + d.e, 0 }, S = { d.s + d.e, d.h } }
  end,
  draw = function(f, o)
    ground(f, "A", "F") tower(f, "F", "S") sight(f, { "A", "S" }, { "B", "S" })
    f:next()
    o.angle("alpha", "F", "A", "S", 1) o.angle("beta", "F", "B", "S", 0.8) E.square(f, "B", "F", "S", 0.22)
    o.measure("s", "A", "B", 0.7) o.measure("e", "B", "F", 0.7) o.measure("h", "F", "S", 0.95)
    o.points({ "A", "left" }, { "B", "below" }, { "S", "above" }, { "F", "below right" }) return 1.2
  end,
  formula = { { "h", "\\dfrac{s\\cdot\\sin\\alpha\\cdot\\sin\\beta}{\\sin(\\beta-\\alpha)}", "h" }, { "e", "\\dfrac{h}{\\tan\\beta}", "e" } } }

tasks.forward = { width = 6,
  data = { { "c", "c", 60, "m" }, { "alpha", "\\alpha", 58, "deg" }, { "beta", "\\beta", 47, "deg" } }, results = { { "a", "a", "m" }, { "b", "b", "m" } },
  check = function(d) return d.alpha + d.beta < 178 or "alpha und beta sind zusammen zu gross" end,
  solve = function(d)
    local g = sin(d.alpha + d.beta)
    d.a, d.b = d.c * sin(d.alpha) / g, d.c * sin(d.beta) / g
    return { A = { 0, 0 }, B = { d.c, 0 }, P = polar(d.b, d.alpha) }
  end,
  draw = function(f, o)
    f:segment("euclid base line", "A", "B") sight(f, { "A", "P" }, { "B", "P" })
    f:next()
    o.angle("alpha", "B", "A", "P", 0.9) o.angle("beta", "A", "B", "P", 0.9)
    o.length("c", "A", "B", "P") o.length("b", "A", "P", "B") o.length("a", "B", "P", "A")
    o.points({ "A", "below left" }, { "B", "below right" }, { "P", "above" })
  end,
  formula = { { "a", "\\dfrac{c\\cdot\\sin\\alpha}{\\sin(\\alpha+\\beta)}", "a" }, { "b", "\\dfrac{c\\cdot\\sin\\beta}{\\sin(\\alpha+\\beta)}", "b" } } }

tasks.resection = { width = 7,
  data = { { "a", "a", 70, "m" }, { "b", "b", 80, "m" }, { "gamma", "\\gamma", 150, "deg" }, { "alpha", "\\alpha", 38, "deg" }, { "beta", "\\beta", 45, "deg" } },
  results = { { "x", "x", "m" }, { "y", "y", "m" }, { "z", "z", "m" }, { "phi", "\\varphi", "deg" }, { "psi", "\\psi", "deg" } },
  limit = { gamma = 360 },
  solve = function(d)
    local s = 360 - d.gamma - d.alpha - d.beta
    local k = d.a * sin(d.beta) / (d.b * sin(d.alpha))
    if s <= 0 then fail("Die Winkel sind zusammen zu gross") end
    if math.abs(k - 1) < 1e-4 and math.abs(s - 180) < 1e-3 then fail("Gefaehrlicher Kreis: P liegt mit A, B und C auf einem Kreis und ist nicht bestimmt") end
    d.phi = deg(math.atan(sin(s), k + cos(s)))
    if d.phi < 0 then d.phi = d.phi + 180 end
    d.psi = s - d.phi
    if d.phi <= 0 or d.psi <= 0 or d.phi + d.alpha >= 180 or d.psi + d.beta >= 180 then fail("Zu diesen Messwerten gibt es keinen Punkt P") end
    d.x, d.y, d.z = d.a * sin(d.phi + d.alpha) / sin(d.alpha), d.a * sin(d.phi) / sin(d.alpha), d.b * sin(d.psi + d.beta) / sin(d.beta)
    return { P = { 0, 0 }, C = polar(d.y, 90), A = polar(d.x, 90 + d.alpha), B = polar(d.z, 90 - d.beta) }
  end,
  draw = function(f, o)
    if o.circles then
      f:lua("T.k = triangle:new(z.A, z.P, z.C)") f:lua("T.l = triangle:new(z.C, z.P, z.B)")
      f:lua("z.M_1 = T.k.circumcenter") f:lua("z.M_2 = T.l.circumcenter") f:new("M_1", "M_2")
      f:tex("\\tkzDrawCircle[euclid position circle](M_1,P)") f:tex("\\tkzDrawCircle[euclid position circle](M_2,P)")
    end
    f:segment("euclid base line", "A", "C") f:segment("euclid base line", "C", "B")
    f:next()
    sight(f, { "P", "A" }, { "P", "B" }, { "P", "C" })
    o.angle("alpha", "C", "P", "A", 1) o.angle("beta", "B", "P", "C", 0.8) o.angle("gamma", "A", "C", "B", 0.6)
    o.length("a", "A", "C", "P") o.length("b", "C", "B", "P")
    f:next()
    o.angle("phi", "P", "A", "C", 0.7) o.angle("psi", "C", "B", "P", 0.7)
    o.length("x", "A", "P", "C") o.length("y", "P", "C", "A") o.length("z", "B", "P", "C")
    o.points({ "A", "left" }, { "B", "right" }, { "C", "above" }, { "P", "below", 2 })
    if o.circles then return 0.8, { "M_1", "M_2" } end
  end,
  formula = { { "\\varphi+\\psi", "360^\\circ-\\alpha-\\beta-\\gamma" }, { "\\dfrac{\\sin\\psi}{\\sin\\varphi}", "\\dfrac{a\\cdot\\sin\\beta}{b\\cdot\\sin\\alpha}" }, { "y", "\\dfrac{a\\cdot\\sin\\varphi}{\\sin\\alpha}", "y" } } }

tasks.inaccessible = { width = 6.5,
  data = { { "c", "c", 80, "m" }, { "alpha1", "\\alpha_1", 50, "deg" }, { "alpha2", "\\alpha_2", 45, "deg" }, { "beta1", "\\beta_1", 45, "deg" }, { "beta2", "\\beta_2", 55, "deg" } },
  results = { { "x", "x", "m" }, { "u", "u", "m" }, { "v", "v", "m" } },
  check = function(d)
    return max(d.alpha1 + d.beta1 + d.beta2, d.alpha1 + d.alpha2 + d.beta1) < 178 or "Die Sichtlinien schneiden sich nicht"
  end,
  solve = function(d)
    d.u, d.v = d.c * sin(d.beta1 + d.beta2) / sin(d.alpha1 + d.beta1 + d.beta2), d.c * sin(d.beta1) / sin(d.alpha1 + d.alpha2 + d.beta1)
    d.x = sqrt(d.u ^ 2 + d.v ^ 2 - 2 * d.u * d.v * cos(d.alpha2))
    return { A = { 0, 0 }, B = { d.c, 0 }, P = polar(d.u, d.alpha1), Q = polar(d.v, d.alpha1 + d.alpha2) }
  end,
  draw = function(f, o)
    f:segment("euclid base line", "A", "B") sight(f, { "A", "P" }, { "A", "Q" }, { "B", "P" }, { "B", "Q" })
    f:next()
    o.angle("alpha1", "B", "A", "P", 0.8) o.angle("alpha2", "P", "A", "Q", 1)
    o.angle("beta1", "Q", "B", "A", 0.8) o.angle("beta2", "P", "B", "Q", 1)
    o.length("c", "A", "B", "P") o.length("u", "A", "P", nil, 0.75) o.length("v", "A", "Q", "B")
    f:next()
    f:segment("euclid wanted", "Q", "P") o.length("x", "Q", "P", "A")
    o.points({ "A", "below left" }, { "B", "below right" }, { "P", "above right" }, { "Q", "above left" })
  end,
  formula = { { "u", "\\dfrac{c\\cdot\\sin(\\beta_1+\\beta_2)}{\\sin(\\alpha_1+\\beta_1+\\beta_2)}", "u" }, { "v", "\\dfrac{c\\cdot\\sin\\beta_1}{\\sin(\\alpha_1+\\alpha_2+\\beta_1)}", "v" },
    { "x", "\\sqrt{u^2+v^2-2uv\\cos\\alpha_2}", "x" } } }

tasks.lake = { width = 6,
  data = { { "a", "a", 90, "m" }, { "b", "b", 75, "m" }, { "gamma", "\\gamma", 68, "deg" } }, results = { { "c", "c", "m" } },
  solve = function(d)
    d.c = sqrt(d.a ^ 2 + d.b ^ 2 - 2 * d.a * d.b * cos(d.gamma))
    local x = (d.b ^ 2 + d.c ^ 2 - d.a ^ 2) / (2 * d.c)
    return { A = { 0, 0 }, B = { d.c, 0 }, C = { x, -sqrt(max(d.b ^ 2 - x ^ 2, 0)) } }
  end,
  draw = function(f, o)
    f:tex("\\path[euclid lake] ($(A)!0.12!(B)$) to[out=80, in=170] ($(A)!0.45!12:(B)$) to[out=-10, in=100] ($(A)!0.88!(B)$) to[out=-100, in=20] ($(A)!0.6!-10:(B)$) to[out=200, in=-100] cycle;")
    f:next()
    f:segment("euclid base line", "C", "A") f:segment("euclid base line", "C", "B")
    o.angle("gamma", "A", "C", "B", 0.7) o.length("a", "C", "B", "A") o.length("b", "C", "A", "B")
    f:next()
    f:segment("euclid wanted", "A", "B") o.length("c", "A", "B", "C")
    o.points({ "A", "left" }, { "B", "right" }, { "C", "below" }) return 0.8
  end,
  formula = { { "c", "\\sqrt{a^2+b^2-2ab\\cos\\gamma}", "c" } } }

tasks.river = { width = 4.5,
  data = { { "s", "s", 25, "m" }, { "beta", "\\beta", 58, "deg" } }, results = { { "x", "x", "m" } },
  check = function(d) return d.beta < 85 or "beta muss kleiner als 85 Grad sein" end,
  solve = function(d)
    d.x = d.s * tan(d.beta)
    local w = 0.22 * d.s
    return { A = { 0, 0 }, B = { d.s, 0 }, P = { 0, d.x }, U = { -w, 0 }, V = { d.s + w, 0 }, W = { d.s + w, d.x }, X = { -w, d.x } }
  end,
  draw = function(f, o)
    f:tex("\\fill[euclid lake] (U) -- (V) -- (W) -- (X) -- cycle;")
    ground(f, "U", "V") f:tex("\\draw[euclid ground] (W) -- (X);")
    f:next()
    f:segment("euclid base line", "A", "B") sight(f, { "B", "P" }) f:segment("euclid wanted", "A", "P")
    E.square(f, "B", "A", "P", 0.25) o.angle("beta", "A", "B", "P", 0.8)
    o.length("s", "A", "B", "P") o.length("x", "A", "P", nil)
    o.points({ "A", "below" }, { "B", "below" }, { "P", "above" }) return 0.9
  end,
  formula = { { "x", "s\\cdot\\tan\\beta", "x" } } }

tasks.slope = { width = 7,
  data = { { "p", "p", 15, "\\%" }, { "e", "e", 100, "m" } }, results = { { "h", "h", "m" }, { "s", "s", "m" }, { "alpha", "\\alpha", "deg" } },
  solve = function(d)
    d.h = d.p / 100 * d.e
    d.s, d.alpha = sqrt(d.h ^ 2 + d.e ^ 2), deg(math.atan(d.h, d.e))
    return { A = { 0, 0 }, B = { d.e, 0 }, C = { d.e, d.h } }
  end,
  draw = function(f, o)
    f:tex("\\fill[euclid hill] (A) -- (B) -- (C) -- cycle;")
    f:segment("euclid second", "A", "B") f:segment("euclid second", "B", "C") f:segment("euclid road", "A", "C")
    f:next()
    E.square(f, "A", "B", "C", 0.2) o.angle("alpha", "B", "A", "C", 1.6)
    o.length("e", "A", "B", "C") o.length("h", "B", "C", "A") o.length("s", "A", "C", "B")
    local t = o.text("p")
    if t then f:tex("\\path (A) -- node[euclid slope sign, sloped, pos=0.8, above=2mm] {" .. t .. "} (C);") end
    o.points({ "A", "left" }, { "B", "below right" }, { "C", "above right" })
  end,
  formula = { { "\\tan\\alpha", "\\dfrac he=\\dfrac{p}{100\\,\\%}", "alpha", "\\alpha" }, { "h", "e\\cdot\\tan\\alpha", "h" } } }

tasks.horizon = { width = 7,
  data = { { "h", "h", 20, "m" }, { "R", "R", 6371, "km" } }, results = { { "s", "s", "km" } },
  solve = function(d) -- nicht massstaeblich: h ist stark vergroessert
    local h = d.h / 1000
    d.s = sqrt(2 * d.R * h + h * h)
    local w = 33
    return { M = { 0, 0 }, T = polar(1, 90 - w), F = { 0, 1 }, A = { 0, 1 / cos(w) }, U = polar(1, 142), V = polar(1, 38) }
  end,
  draw = function(f, o)
    f:tex(("\\fill[euclid earth] (M) -- (U) arc[start angle=142, delta angle=-104, radius=%s] -- cycle;"):format(short(E.dist("M", "U"), 4)))
    f:tex(("\\draw[euclid earth line] (U) arc[start angle=142, delta angle=-104, radius=%s];"):format(short(E.dist("M", "U"), 4)))
    f:segment("euclid observer", "F", "A") sight(f, { "A", "T" })
    f:next()
    f:segment("euclid second", "M", "F") f:segment("euclid second", "M", "T") E.square(f, "M", "T", "A", 0.25)
    o.length("h", "F", "A", "T") o.length("s", "A", "T", "M") o.length("R", "M", "T", "A") o.length("R", "M", "F", "T")
    o.points({ "A", "above" }, { "T", "right" }, { "M", "below" })
  end,
  formula = { { "s", "\\sqrt{(R+h)^2-R^2}=\\sqrt{2Rh+h^2}", "s" } } }

local names, keys = {}, ""
for n, t in pairs(tasks) do
  names[#names + 1] = n
  for _, d in ipairs(t.data) do keys = keys .. d[1] .. ";" end
end
table.sort(names)

C.survey = { raw = true, known = D.set(keys .. "width;circles;at;statement"), run = function(f, arg, O)
  local q = f.q
  local t = tasks[trim(arg)] or fail("Aufgabe " .. trim(arg) .. " unbekannt (" .. table.concat(names, ", ") .. ")")
  local d, item, own = {}, {}, O.unit and trim(tostring(O.unit))
  for _, s in ipairs(t.data) do
    d[s[1]], item[s[1]] = num(O[s[1]], s[3]), { s[2], s[4] }
    if d[s[1]] <= 0 then fail(s[1] .. " muss positiv sein") end
    if s[4] == "deg" and d[s[1]] >= (t.limit and t.limit[s[1]] or 180) then fail(s[1] .. " ist zu gross") end
  end
  for k in keys:gmatch("[^;]+") do if O[k] ~= nil and not item[k] then fail(k .. " gehoert nicht zur Aufgabe " .. trim(arg)) end end
  for _, r in ipairs(t.results) do item[r[1]] = { r[2], r[3] } end
  if t.check then local e = t.check(d) if e ~= true then fail(e) end end
  local P = t.solve(d)
  -- massstaeblich auf die Breite width bringen
  local width = num(O.width, t.width)
  if width <= 0 then fail("width muss positiv sein") end
  local x1, x2, y1, order = math.huge, -math.huge, math.huge, {}
  for n, p in pairs(P) do order[#order + 1] = n x1, x2, y1 = min(x1, p[1]), max(x2, p[1]), min(y1, p[2]) end
  table.sort(order)
  local k = width / (x2 - x1)
  for _, n in ipairs(order) do
    f:lua(("z.%s = %s + point:new(%s, %s)"):format(key(n), E.origin(O), number((P[n][1] - x1) * k), number((P[n][2] - y1) * k)))
    f:new(n)
  end
  local text, find = E.labeller(O), E.findset(O.find)
  local function value(n)
    local u = item[n][2]
    if u == "deg" then return E.degrees(q, d[n]) end
    if u == "\\%" then return E.show(q, d[n]) .. "\\,\\%" end
    if u == "m" and own then u = own end
    return E.show(q, d[n]) .. (u ~= "" and "\\,\\mathrm{" .. u .. "}" or "")
  end
  local function label(n) return E.quantity(f, text, find, n, item[n][1], value(n)) end
  local o = { text = label, circles = K.bool(O.circles, false) }
  function o.length(n, A, B, away, pos) f:segmentlabel(A, B, label(n), away, nil, pos) end
  function o.measure(n, A, B, gap) f:measure(A, B, gap, label(n)) end
  function o.angle(n, B, A, X, size) f:angle(B, A, X, { text = label(n), size = size, right = false }) end
  function o.points(...)
    for _, p in ipairs({ ... }) do
      f.step = p[3] or 1                         -- Punkte liegen ueber den Linien, erscheinen aber mit ihrem Schritt
      f:points(nil, p[1]) f:pointname(p[1], text, p[2])
    end
    f.step = f.steps
  end
  local room, round = t.draw(f, o)
  local rows = {}
  for i, r in ipairs(t.formula) do
    local s = r[1] .. "=" .. r[2]
    local n = r[3]
    if n and (find[n] or q.values) then
      local v = value(n)
      local exact = item[n][2] ~= "deg" and math.abs(tonumber(short(d[n], q.digits)) - d[n]) < 1e-7
      s = s .. (r[4] and ",\\quad " .. r[4] or "") .. (find[n] and (q.solutions and (exact and "=" or "\\approx") .. "\\textcolor{red!75!black}{" .. v .. "}" or "={?}")
        or (exact and "=" or "\\approx ") .. v)
    end
    rows[i] = (i > 1 and "[3pt]" or "") .. "$" .. s .. "$"
  end
  local M, r
  for _, m in ipairs(round or {}) do -- der tiefer reichende Kreis
    local x = E.dist(m, "P")
    if not M or E.point(m).im - x < E.point(M).im - r then M, r = m, x end
  end
  E.low(f, order, M, r)(O, rows, room or 0.7)
end }
return E
