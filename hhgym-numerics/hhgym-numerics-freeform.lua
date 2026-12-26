-- hhgym-numerics-freeform.lua -- Weitere Kurven und Flaechen zum Gestalten
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Gerechnet wird in hhgym-base-freeform.lua. Angaben:
--   hobby, points={(0,0)(2,1)(3,0)}, closed, tension=1
--   hermite, points={(0,0)(3,1)}, tangents={(2,3)(1,-2)}
--   catmull rom, cardinal, kochanek bartels, chaikin, four point (steps=4)
return function(T)
local K, D, R, warn = T.K, T.D, T.R, T.warn
local F = require("hhgym-base-freeform")
local I = require("hhgym-base-interpolation")
local max, min, abs, floor, sqrt, huge = math.max, math.min, math.abs, math.floor, math.sqrt, math.huge
local m_, conv, numbers, list = T.math, T.number, T.numbers, T.list
local val = require("hhgym-base-rational").value
local function readpoints(s)
  local L = {}
  for i, q in ipairs(type(s) == "string" and T.pairs_of(s) or {}) do L[i] = { val(q[1]), val(q[2]) } end
  return L
end

local titles = { ["hermite"] = { "Hermite", "Hermite" }, ["catmull rom"] = { "Catmull-Rom", "Catmull-Rom" }, ["cardinal"] = { "Kardinalspline", "cardinal spline" },
  ["kochanek bartels"] = { "Kochanek-Bartels", "Kochanek-Bartels" }, ["hobby"] = { "Hobby", "Hobby" }, ["chaikin"] = { "Chaikin", "Chaikin" }, ["four point"] = { "Vier-Punkte-Schema", "four-point scheme" } }
local keys = D.set("points;closed;tangents;tension;continuity;bias;parameter;steps;name")
local function word(k) k = k:gsub("%-", " ") return titles[k] and k end
local function read(p, what, base)
  local w = base
  for _, it in ipairs(p.order) do if it.v == nil and word(it.k) then w = word(it.k) elseif not keys[it.k] then warn(what .. ": Angabe '" .. it.raw .. "' unbekannt") end end
  return w or "hobby"
end
-- P: { method, points, closed, segs = Bezierstuecke oder run = Streckenzug, A, B Tangenten }
local function build(w, q, what)
  local P = { method = w, points = readpoints(q.points), closed = K.bool(q.closed, false), map = q }
  local U = P.points
  if #U < 2 or P.closed and #U < 3 then warn(what .. ": points={(..)(..)..} mit mindestens " .. (P.closed and "drei" or "zwei") .. " Punkten angeben") return nil end
  for i = 1, P.closed and #U or #U - 1 do
    local v = U[i % #U + 1]
    if U[i][1] == v[1] and U[i][2] == v[2] then warn(what .. ": zwei gleiche Punkte hintereinander" .. (P.closed and i == #U and "; bei closed den ersten Punkt nicht wiederholen" or "")) return nil end
  end
  if w == "chaikin" or w == "four point" then
    P.steps = T.int(q.steps, 5, 0, 8)
    local run = U
    for _ = 1, P.steps do run = (w == "chaikin" and F.chaikin or F.fourpoint)(run, P.closed) end
    P.run = run
    return P
  end
  if w == "hobby" then P.segs = F.hobby(U, P.closed, max(0.75, conv(q.tension, 1)))
  else
    if w == "hermite" then
      P.A = readpoints(q.tangents)
      if #P.A < #U then
        if #P.A > 0 then warn(what .. ": tangents braucht " .. #U .. " Vektoren") return nil end
        P.A = F.cardinal(U, P.closed, 0)
      end
    elseif w == "kochanek bartels" then P.A, P.B = F.kochanek(U, P.closed, conv(q.tension, 0), conv(q.continuity, 0), conv(q.bias, 0))
    else
      local e = q.parameter == "centripetal" and 0.5 or q.parameter == "chordal" and 1 or 0
      P.A, P.B = F.cardinal(U, P.closed, w == "cardinal" and conv(q.tension, 0) or 0, e)
    end
    P.segs = F.hermite(U, P.A, P.B, P.closed)
  end
  return P
end
local function curves(spec, m, what)
  local p = K.parse(spec)
  local base = read(p, what)
  local L = { build(base, p.map, what) }
  for _, s in ipairs(type(m.with) == "string" and list(m.with) or {}) do
    local q = K.parse(s)
    L[#L + 1] = build(read(q, what, base), setmetatable(q.map, { __index = p.map }), what)
  end
  return L
end

------------------------------------------------------------------------
-- Zeichnen: Fenster mit gleichen Einheiten, Kruemmungskamm, Kontrollpunkte
------------------------------------------------------------------------
local function window(C, m, see, w0)
  local x1, x2, y1, y2 = huge, -huge, huge, -huge
  see(function(p) x1, x2, y1, y2 = min(x1, p[1]), max(x2, p[1]), min(y1, p[2]), max(y2, p[2]) end)
  if x1 > x2 then return end
  local s = 0.04 * max(x2 - x1, y2 - y1)
  x1, x2, y1, y2 = x1 - s, x2 + s, y1 - s, y2 + s
  local w = max(1, R.num(m.width, w0 or 6))
  local h = m.height and max(0.5, R.num(m.height, 4)) or w * (y2 - y1) / (x2 - x1)
  if not m.height and h > 1.6 * w then w, h = 1.6 * w * w / h, 1.6 * w end
  if m.height and not m.width then w = h * (x2 - x1) / (y2 - y1) elseif m.height then w = min(w, h * (x2 - x1) / (y2 - y1)) h = w * (y2 - y1) / (x2 - x1) end
  local V = T.view(x1, x2, y1, y2, 0, 0, w, h)
  if K.bool(m.axes, false) then C.o:stage(1) T.axes(C, V, { xticks = m.ticks, yticks = m["y ticks"], grid = K.bool(m.grid, false) }) else C.o:track(0, 0) C.o:track(w, h) end
  return V
end
local function pathof(V, P)
  local L = {}
  if P.run then
    for i, q in ipairs(P.run) do L[i] = V:p(q[1], q[2]) end
    if P.closed then L[#L + 1] = L[1] end
    return L
  end
  L[1] = V:p(P.segs[1][1][1], P.segs[1][1][2])
  for i, s in ipairs(P.segs) do
    local a, b, c = V:p(s[2][1], s[2][2]), V:p(s[3][1], s[3][2]), V:p(s[4][1], s[4][2])
    L[i + 1] = { a[1], a[2], b[1], b[2], c[1], c[2] }
  end
  return L
end
local function seesegs(S, see) for _, s in ipairs(S) do for j = 0, 16 do see((F.at(s, j / 16))) end end end
local function comb(C, V, S, length, style)                  -- Zaehne senkrecht zur Kurve, Laenge = Kruemmung
  local top, L, n = 0, {}, 14
  for i, s in ipairs(S) do
    L[i] = {}
    for j = 0, n do
      local p, v, _, k = F.at(s, j / n)
      local l = sqrt(v[1] ^ 2 + v[2] ^ 2)
      if l > 1e-9 then L[i][#L[i] + 1] = { V:p(p[1], p[2]), v[2] / l, -v[1] / l, k } top = max(top, abs(k)) end
    end
  end
  if top < 1e-9 then return end
  for _, l in ipairs(L) do
    local tip = {}
    for j, e in ipairs(l) do
      local z = length * e[4] / top
      tip[j] = { e[1][1] + z * e[2], e[1][2] + z * e[3] }
      C.o:line(style or "num comb", e[1], tip[j])
    end
    if #tip > 1 then C.o:run("num comb edge", tip) end
  end
end
local function controls(C, V, S, P)
  for _, s in ipairs(S) do
    local q = {}
    for j = 1, 4 do q[j] = V:p(s[j][1], s[j][2]) end
    C.o:line("num control line", q[1], q[2])
    C.o:line("num control line", q[3], q[4])
    C.o:node("num control point", q[2])
    C.o:node("num control point", q[3])
  end
end
local function arrow(C, V, p, t, q)
  local a, b = V:p(p[1], p[2]), V:p(p[1] + q * t[1], p[2] + q * t[2])
  if abs(a[1] - b[1]) + abs(a[2] - b[2]) > 0.05 then C.o:line("num tangent arrow", a, b) end
end
local known = "width;height;axes;ticks;y ticks;grid;polygon;points;labels;pos;dist;tangents;tangent scale;control;comb;comb length;with;names;legend"
T.known.numShape = known
T.cmd.numShape = function(_, m, C, a)
  local L, o = curves(a[1], m, "numShape"), C.o
  if #L == 0 then return end
  local U, tang, ctl, q = L[1].points, K.bool(m.tangents, false), K.bool(m.control, false), R.num(m["tangent scale"], L[1].method == "hermite" and 1 or 0.5)
  local V = window(C, m, function(see)
    for _, p in ipairs(U) do see(p) end
    for _, P in ipairs(L) do
      if P.segs then
        seesegs(P.segs, see)
        if ctl then for _, s in ipairs(P.segs) do see(s[2]) see(s[3]) end end
        if tang and P.A then for i, t in ipairs(P.A) do see { U[i][1] + q * t[1], U[i][2] + q * t[2] } end end
      else for _, p in ipairs(P.run) do see(p) end end
    end
  end)
  o:stage(1)
  if K.bool(m.polygon, L[1].run ~= nil) then
    local z = {}
    for i, p in ipairs(U) do z[i] = V:p(p[1], p[2]) end
    if L[1].closed then z[#z + 1] = z[1] end
    o:run("num control polygon", z)
  end
  for i, P in ipairs(L) do
    o:stage(i + 1)
    if P.segs and K.bool(m.comb, false) then comb(C, V, P.segs, R.num(m["comb length"], 1)) end
    if P.segs and ctl then controls(C, V, P.segs) end
    o:run(#L == 1 and "num shape" or T.comparestyle(i), pathof(V, P))
    if tang and P.A then for j, t in ipairs(P.A) do arrow(C, V, U[j], t, q) end end
  end
  o:stage(1)
  local place, cy, cx = T.places(m), 0, 0
  for _, p in ipairs(U) do cx, cy = cx + p[1] / #U, cy + p[2] / #U end
  for i, p in ipairs(U) do
    local z = V:p(p[1], p[2])
    if K.bool(m.points, true) then o:node("num shape point", z) end
    if K.bool(m.labels, false) then T.placed(C, "num shape label", z, place("P" .. i - 1), (p[2] >= cy and "above " or "below ") .. (p[1] >= cx and "right" or "left"), 0.12, "$P_{" .. i - 1 .. "}$") end
    o:coordinate(C.name .. "-P" .. i - 1, z)
  end
  if K.bool(m.legend, #L > 1) then
    local names = list(m.names)
    local same = true
    for _, P in ipairs(L) do same = same and P.method == L[1].method end
    for i, P in ipairs(L) do
      o:stage(i + 1)
      local t, w, q = titles[P.method][C.lang == "de" and 1 or 2], {}, P.map
      for _, e in ipairs { { "tension", "t" }, { "continuity", "c" }, { "bias", "b" } } do if #L > 1 and (q[e[1]] or same and #L > 1 and L[2].map[e[1]] and P.method ~= "hobby") then w[#w + 1] = e[2] .. "=" .. T.short(conv(q[e[1]], 0), 3, C.lang) end end
      T.legend(C, { V.w + 0.5, V.h - 0.2 - (i - 1) * 0.55 }, #L == 1 and "num shape" or T.comparestyle(i), names[i] or t .. (#w > 0 and ", $" .. table.concat(w, ",\\;") .. "$" or "") .. (q.parameter and q.parameter ~= "uniform" and " (" .. q.parameter .. ")" or ""))
    end
  end
end
-- Kontrollpunkte der Bezierstuecke als Tabelle, TikZ-Pfad als Text
T.known.numShapeTable = "digits;blank;gaps;seed;row height"
T.cmd.numShapeTable = function(_, m, C, a)
  local P, d, rows = curves(a[1], {}, "numShapeTable")[1], T.int(m.digits, 3, 0, 8), {}
  if not P then return end
  if not P.segs then warn("numShapeTable: " .. P.method .. " besteht nicht aus Bezierstuecken") return end
  local function text(p) return "$(" .. T.fixed(p[1], d, C.lang) .. (C.lang == "de" and "\\,|\\," or ",\\,") .. T.fixed(p[2], d, C.lang) .. ")$" end
  for i, s in ipairs(P.segs) do rows[i] = { "$" .. i .. "$", text(s[1]), text(s[2]), text(s[3]), text(s[4]) } end
  T.table(C, m, { T.say(C, "Stück", "piece"), "$B_0$", "$B_1$", "$B_2$", "$B_3$" }, rows, function(_, c) return c == 1 or c == 2 or c == 5 end)
end
T.textknown.numShapeCode = "digits"
T.texts.numShapeCode = function(a, m, C)
  local P, d = curves(a[1], {}, "numShapeCode")[1], T.int(m.digits, 3, 0, 8)
  if not P then return "" end
  local function dec(x)                                       -- lesbar fuer TikZ: nie mit Zehnerpotenz
    local t = string.format("%." .. d .. "f", x)
    if t:find("%.") then t = t:gsub("0+$", ""):gsub("%.$", "") end
    return t == "-0" and "0" or t
  end
  local function co(p) return "(" .. dec(p[1]) .. "," .. dec(p[2]) .. ")" end
  local L = {}
  if P.segs then
    L[1] = co(P.segs[1][1])
    for i, s in ipairs(P.segs) do L[i + 1] = ".. controls " .. co(s[2]) .. " and " .. co(s[3]) .. " .. " .. (P.closed and i == #P.segs and "cycle" or co(s[4])) end
  else for i, p in ipairs(P.run) do L[i] = (i > 1 and "-- " or "") .. co(p) end if P.closed then L[#L + 1] = "-- cycle" end end
  return "{\\ttfamily " .. table.concat(L, " "):gsub("%-%-", "{-}{-}") .. "}"
end
-- Unterteilung Schritt fuer Schritt nebeneinander
T.known.numSubdivision = "show;width;gap;points;labels"
T.cmd.numSubdivision = function(_, m, C, a)
  local L, o = curves(a[1], {}, "numSubdivision"), C.o
  local P = L[1]
  if not P then return end
  if not P.run then warn("numSubdivision: chaikin oder four point angeben") return end
  local S = m.show and numbers(m.show) or { 0, 1, 2, 3 }
  local runs, x1, x2, y1, y2 = {}, huge, -huge, huge, -huge
  for i, k in ipairs(S) do
    local r = P.points
    for _ = 1, max(0, min(8, floor(k))) do r = (P.method == "chaikin" and F.chaikin or F.fourpoint)(r, P.closed) end
    runs[i] = r
    for _, p in ipairs(r) do x1, x2, y1, y2 = min(x1, p[1]), max(x2, p[1]), min(y1, p[2]), max(y2, p[2]) end
  end
  local w, gap = R.num(m.width, 3), R.num(m.gap, 0.5)
  local h = w * (y2 - y1) / max(1e-9, x2 - x1)
  for i, r in ipairs(runs) do
    o:stage(i)
    local V = T.view(x1, x2, y1, y2, (i - 1) * (w + gap), 0, w, h)
    if i > 1 then
      local z = pathof(V, { run = P.points, closed = P.closed })
      o:run("num control polygon", z)
    end
    o:run("num shape", pathof(V, { run = r, closed = P.closed }))
    if K.bool(m.points, #r <= 40) then for _, p in ipairs(r) do o:node("num shape point", V:p(p[1], p[2])) end end
    if K.bool(m.labels, true) then o:node("num shape label, anchor=north", { V.X + w / 2, -0.25 }, floor(S[i]) .. T.say(C, S[i] == 1 and " Schritt" or " Schritte", S[i] == 1 and " step" or " steps")) end
  end
end
-- Uebergang zweier Stuecke
T.known.numTransition = "width;gap;control;comb;comb length;labels"
T.cmd.numTransition = function(_, m, C, a)
  local p, o = K.parse(a[1]), C.o
  local A, B = readpoints(p.map.first), readpoints(p.map.second)
  if #A ~= 4 or #B ~= 3 then warn("numTransition: first={vier Punkte}, second={die drei weiteren Punkte} angeben") return end
  local names = { position = 0, tangent = 1, curvature = 2 }
  local kinds = {}
  for _, s in ipairs(p.map.join and list(p.map.join) or { "position", "tangent", "curvature" }) do
    if names[s] then kinds[#kinds + 1] = s else warn("numTransition: join kennt position, tangent und curvature") end
  end
  local J, x1, x2, y1, y2, ctl = {}, huge, -huge, huge, -huge, K.bool(m.control, false)
  local function see(q) x1, x2, y1, y2 = min(x1, q[1]), max(x2, q[1]), min(y1, q[2]), max(y2, q[2]) end
  for i, s in ipairs(kinds) do
    J[i] = F.join(A, { A[4], B[1], B[2], B[3] }, names[s])
    seesegs({ A, J[i] }, see)
    if ctl then for k = 2, 3 do see(A[k]) see(J[i][k]) end end
  end
  local w, gap = R.num(m.width, 3.6), R.num(m.gap, 1)
  local h = w * (y2 - y1) / max(1e-9, x2 - x1)
  for i, b in ipairs(J) do
    o:stage(i)
    local V = T.view(x1, x2, y1, y2, (i - 1) * (w + gap), 0, w, h)
    if K.bool(m.comb, true) then comb(C, V, { A, b }, R.num(m["comb length"], 0.8)) end
    if ctl then controls(C, V, { A, b }) end
    o:run("num shape", pathof(V, { segs = { A } }))
    o:run("num shape,num second piece", pathof(V, { segs = { b } }))
    o:node("num shape point", V:p(A[4][1], A[4][2]))
    if K.bool(m.labels, true) then
      local t = ({ position = T.say(C, "gleicher Punkt", "same point"), tangent = T.say(C, "gleiche Tangente", "same tangent"), curvature = T.say(C, "gleiche Krümmung", "same curvature") })[kinds[i]]
      o:node("num shape label, anchor=north", { V.X + w / 2, -0.45 }, t)
    end
  end
end
-- Hermite-Basis
T.known.numHermiteBasis = T.look .. ";names;legend"
T.cmd.numHermiteBasis = function(_, m, C)
  local V = T.frame(C, m, 0, 1, { -0.2, 1 }, { w = 6, h = 3.5, xname = "$t$", yname = "" })
  local f = { function(t) return 2 * t ^ 3 - 3 * t * t + 1 end, function(t) return -2 * t ^ 3 + 3 * t * t end, function(t) return t ^ 3 - 2 * t * t + t end, function(t) return t ^ 3 - t * t end }
  local n = { "$1-3t^2+2t^3$", "$3t^2-2t^3$", "$t-2t^2+t^3$", "$-t^2+t^3$" }
  local L = {}
  for i = 1, 4 do
    C.o:stage(i)
    local z = {}
    for j = 0, 60 do z[j + 1] = { j / 60, f[i](j / 60) } end
    T.curve(C, V, T.comparestyle(i), z)
    L[i] = { T.comparestyle(i), n[i], stage = i }
  end
  T.legends(C, V, m, L, true)
end

------------------------------------------------------------------------
-- Ausgleichsspline
------------------------------------------------------------------------
T.known.numSmoothing = T.look .. ";points;legend;names;residuals"
T.cmd.numSmoothing = function(_, m, C, a)
  local p, o = K.parse(a[1]), C.o
  for _, it in ipairs(p.order) do if not ({ points = 1, lambda = 1, name = 1 })[it.k] then warn("numSmoothing: Angabe '" .. it.raw .. "' unbekannt") end end
  local U = readpoints(p.map.points)
  table.sort(U, function(q, r) return q[1] < r[1] end)
  if #U < 3 then warn("numSmoothing: mindestens drei Punkte angeben") return end
  local xs, ys = {}, {}
  for i, q in ipairs(U) do
    xs[i], ys[i] = q[1], q[2]
    if i > 1 and xs[i] == xs[i - 1] then warn("numSmoothing: zwei Punkte mit derselben Stelle x") return end
  end
  local la, S, all, L = numbers(p.map.lambda), {}, {}, {}
  if #la == 0 then la = { 1 } end
  for i, l in ipairs(la) do S[i] = I.piecewise(I.spline(xs, F.smooth(xs, ys, max(0, l)), "natural")) end
  for i, y in ipairs(ys) do all[i] = y end
  for i = 1, #S do for j = 0, 80 do all[#all + 1] = S[i](xs[1] + (xs[#xs] - xs[1]) * j / 80) end end
  local V = T.frame(C, m, xs[1], xs[#xs], all, { w = 7, h = 4 })
  T.clip(C, V, function()
    for i, f in ipairs(S) do
      o:stage(i + 1)
      local z = {}
      for j = 0, 160 do local x = xs[1] + (xs[#xs] - xs[1]) * j / 160 z[j + 1] = { x, f(x) } end
      local st = #S == 1 and "num shape" or T.comparestyle(i)
      T.curve(C, V, st, z)
      L[i] = { st, "$\\lambda=" .. (T.short(la[i], 4, C.lang)) .. "$", stage = i + 1 }
      if K.bool(m.residuals, false) and #S == 1 then for j, x in ipairs(xs) do o:line("num residual line", V:p(x, ys[j]), V:p(x, f(x))) end end
    end
  end)
  o:stage(1)
  if K.bool(m.points, true) then for i, x in ipairs(xs) do if V:inside(x, ys[i]) then o:node("num shape point", V:p(x, ys[i])) end end end
  T.legends(C, V, m, L, #S > 1)
end

------------------------------------------------------------------------
-- Flaechen ueber einem Netz
------------------------------------------------------------------------
T.known.numSurface = "width;view;axes;net;points;resolution;colors;lines"
T.cmd.numSurface = function(_, m, C, a)
  local p, o = K.parse(a[1]), C.o
  local kind, N, k = "bezier", {}, nil
  for _, it in ipairs(p.order) do
    if it.v == nil and (it.k == "bezier" or it.k == "bspline") then kind = it.k
    elseif not ({ heights = 1, points = 1, degree = 1, name = 1 })[it.k] then warn("numSurface: Angabe '" .. it.raw .. "' unbekannt") end
  end
  if p.map.heights then
    local A = T.readmatrix(p.map.heights, "numSurface")
    for j, r in ipairs(A or {}) do N[j] = {} for i, z in ipairs(r) do N[j][i] = { i - 1, j - 1, val(z) } end end
  else
    for r in (tostring(p.map.points or "") .. ";"):gmatch("([^;]*);") do
      local L = {}
      for x, y, z in r:gmatch("%(([^,()]+),([^,()]+),([^,()]+)%)") do L[#L + 1] = { conv(K.trim(x)), conv(K.trim(y)), conv(K.trim(z)) } end
      if #L > 0 then N[#N + 1] = L end
    end
  end
  if #N < 2 or #N[1] < 2 then warn("numSurface: heights={0,1,0;1,3,1;0,1,0} oder points={(0,0,0)(1,0,1);(0,1,1)(1,1,0)} angeben") return end
  for _, r in ipairs(N) do if #r ~= #N[1] then warn("numSurface: jede Reihe braucht gleich viele Punkte") return end end
  if kind == "bspline" then k = T.int(p.map.degree, 3, 1, 6) end
  local f, all = F.surface(N, k), {}
  local low = huge
  for _, r in ipairs(N) do for _, q in ipairs(r) do all[#all + 1] = q low = min(low, q[3]) end end
  local S = T.space(C, setmetatable({ axes = m.axes or "false" }, { __index = m }), all, 1, 6)
  local n, Q, G = T.int(m.resolution, 16, 2, 40), {}, {}
  for j = 0, n do G[j] = {} for i = 0, n do G[j][i] = f(i / n, j / n) end end
  local e = S.eye
  local light = { 0.35, -0.45, 0.82 }
  for j = 1, n do
    for i = 1, n do
      local q = { G[j - 1][i - 1], G[j - 1][i], G[j][i], G[j][i - 1] }
      local u, v, c = {}, {}, 0
      for h = 1, 3 do u[h], v[h] = q[3][h] - q[1][h], q[4][h] - q[2][h] c = c + e[h] * (q[1][h] + q[2][h] + q[3][h] + q[4][h]) end
      local w = { u[2] * v[3] - u[3] * v[2], u[3] * v[1] - u[1] * v[3], u[1] * v[2] - u[2] * v[1] }
      local l = sqrt(w[1] ^ 2 + w[2] ^ 2 + w[3] ^ 2)
      local s = l > 1e-12 and abs(w[1] * light[1] + w[2] * light[2] + w[3] * light[3]) / l or 1
      Q[#Q + 1] = { c, q, floor(15 + 55 * (1 - s) + 0.5) }
    end
  end
  table.sort(Q, function(x, y) return x[1] < y[1] end)
  o:stage(2)
  for _, q in ipairs(Q) do
    local z = {}
    for i = 1, 4 do z[i] = S.p(q[2][i]) end
    o:poly("num patch=" .. (K.bool(m.colors, true) and q[3] or 0) .. (K.bool(m.lines, true) and "" or ",num patch plain=" .. (K.bool(m.colors, true) and q[3] or 0)), z, true)
  end
  o:stage(1)
  if K.bool(m.net, true) then
    for j, r in ipairs(N) do
      for i, q in ipairs(r) do
        if i > 1 then o:line("num net line", S.p(r[i - 1]), S.p(q)) end
        if j > 1 then o:line("num net line", S.p(N[j - 1][i]), S.p(q)) end
      end
    end
    if K.bool(m.points, true) then for _, q in ipairs(all) do o:node("num control point", S.p(q)) end end
  end
end
end
