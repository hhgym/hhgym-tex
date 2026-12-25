-- hhgym-relativity-construction.lua -- Bibliothek construction von hhgym-relativity:
-- Massstab und x'-Achse konstruieren, falsche Achsen, Eichhyperbeln, zwei Koordinatensysteme
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Die Konstruktionen folgen dem Skript "Relativitaetstheorie" von Peter Kreissig.
return function(T)
local K, D, I = T.K, T.D, T.I
local cmd, str, join, num, warn = T.cmd, T.str, T.join, T.I.num, T.I.warn
local sqrt, abs, min, max = math.sqrt, math.abs, math.min, math.max

local function f(x) return K.fmt(x, 5) end
local function span(a, b) return f(a) .. ":" .. f(b) end
-- Szene einer fertigen Abbildung: S und S', dessen Achsen wahlweise fehlen
local function setup(v, xaxis, taxis, x1, x2, t1, t2, size)
  local own = "v=" .. f(v) .. (xaxis and "" or ",x axis=none") .. (taxis and "" or ",t axis=none")
  return string.format("frames={S,S'={%s}},x=%s,t=%s,unit=%s,ticks=none", own, span(x1, x2), span(t1, t2),
    f(size / max(x2 - x1, t2 - t1)))
end
local function speedof(sc, default)
  local v = num(sc.v, default)
  if abs(v) >= 1 then warn("|v| muss kleiner als c sein"); v = v > 0 and 0.95 or -0.95 end
  return v
end
-- zweites System, Geschwindigkeit gegen das rechtwinklige erste
local function second(W, name)
  local F = W.order[2]
  if not F or W.rest ~= W.ref or W.galilei then
    warn("\\" .. name .. " braucht zwei Systeme, Lorentz-Transformation und rest = erstes System"); return nil end
  return F, F.v
end
local function stepof(m, n)
  local s = math.floor(num(m.step, n) + 0.5)
  return max(1, min(n, s))
end
local function framename(F) return "$" .. F.name .. "$" end

------------------------------------------------------------------------
-- \relScale: Einheit auf den Achsen von S' konstruieren
------------------------------------------------------------------------
cmd.scale = { opts = D.set("step;values;unit texts"), build = function() return {} end }
function cmd.scale.scene(m, sc)
  local v = speedof(sc, 0.6)
  local g = 1 / sqrt(1 - v * v)
  local top = max(1.65, 1.25 * g)
  local side = max(1.65, 1.25 * max(1, stepof(m, 4) == 4 and g or 1, abs(v) * g))
  local x1, x2 = -0.3, side
  if v < 0 then x1, x2 = -max(0.55, 1.25 * (stepof(m, 4) == 4 and g or abs(v) * g)), 1.65 end
  return setup(v, true, true, x1, x2, -0.25, top, 5.2)
end
function cmd.scale.draw(W, e, m, rest, o)
  local F, v = second(W, "relScale")
  if not F then return end
  o.total = 4; local step = stepof(m, 4)
  local s = sqrt(1 - v * v)
  local g = 1 / s
  local st, side = F.style, v < 0 and "left" or "right"
  local back = v < 0 and "right" or "left"
  local units = K.splittop(str(m["unit texts"], "$1$,$1$"))
  local ut, ux = units[1] or "$1$", units[2] or units[1] or "$1$"
  local mode = str(m.values, "formula")
  local root, ratio = "$\\sqrt{1-\\frac{v^2}{c^2}}$", "$\\frac{v}{c}$"
  if mode == "number" then root, ratio = T.number(s), T.number(v)
  elseif mode == "none" or mode == "false" then root, ratio = "", "" end
  local tick = 0.07 / W.unit
  local function mark(p, d, style, side2, text)
    local n = sqrt(d[1] * d[1] + d[2] * d[2])
    local l = { tick * d[1] / n, tick * d[2] / n }
    o:line(join("rel tick", style), { p[1] - l[1], p[2] - l[2] }, { p[1] + l[1], p[2] + l[2] })
    if text ~= "" then o:node(join("rel construction label", style, side2), p, text) end
  end
  local function line(k, a, b, style)
    if step >= k then o:line(join(step == k and "rel construction new" or "rel construction", style), a, b) end
  end
  local r1 = W.ref.style
  mark({ 0, 1 }, { 1, 0 }, r1, step >= 2 and "above " .. back or back, ut)
  local wide = v > 0.7                       -- v/c und 1 liegen dicht nebeneinander
  mark({ 1, 0 }, { 0, 1 }, r1, wide and "below right" or "below", ux)
  -- 1. Isotemporale von t = 1 zur t'-Achse, Lot auf die x-Achse
  line(1, { 0, 1 }, { v, 1 }, r1)
  line(1, { v, 1 }, { v, 0 }, r1)
  mark({ v, 1 }, { 1, v }, st, side, root)
  mark({ v, 0 }, { 0, 1 }, r1, wide and "below left" or "below", ratio)
  -- 2. Kreisbogen um den Lotfusspunkt bis zur t-Achse
  if step >= 2 then
    local a1 = math.atan(s, -v)
    o:param(step == 2 and "rel compass" or "rel construction",
      function(z) return v + math.cos(z), math.sin(z) end,
      function(z) return -math.sin(z), math.cos(z) end, math.pi / 2, a1, 6)
    if step == 2 then o:node("rel foot", { v, 0 }, "") end
    mark({ 0, s }, { 1, 0 }, r1, back, root)
  end
  -- 3. Parallele zur x'-Achse bis zur t'-Achse
  if step >= 3 then
    line(3, { 0, s }, { v * g, g }, st)
    mark({ v * g, g }, { 1, v }, st, "above " .. back, ut)
  end
  -- 4. an der Winkelhalbierenden auf die x'-Achse spiegeln
  if step >= 4 then
    local q = v < 0 and { -g, -v * g } or { g, v * g }    -- v < 0: x' = -1
    line(4, { v * g, g }, q, st)
    mark(q, { v, 1 }, st, "below", v < 0 and "$-$" .. ux or ux)
  end
end

------------------------------------------------------------------------
-- \relSync: x'-Achse durch Synchronisation mit Lichtsignalen
------------------------------------------------------------------------
cmd.sync = { opts = D.set("step;distance;names;labels"), build = function() return {} end }
function cmd.sync.scene(m, sc)
  local v, d = speedof(sc, 0.3), num(m.distance, 3)
  local top = 1.3 * d / 2 / (1 - abs(v))
  local x1, x2 = -0.17 * d, d + v * top
  if v < 0 then x1, x2 = min(v * top, x1) - 0.05 * d, d end
  x2 = max(x2, 1.15 * d)
  local t1 = v < 0 and v * 1.1 * d or -0.17 * d
  return setup(v, false, true, x1, x2 + 0.1 * d, t1, top, 5.2)
end
function cmd.sync.draw(W, e, m, rest, o)
  local F, v = second(W, "relSync")
  if not F then return end
  o.total = 4; local step, d, B = stepof(m, 4), num(m.distance, 3), W.box
  local names = K.splittop(str(m.names, "$A'$,$B'$"))
  local show = K.bool(m.labels, true)
  local de = W.lang == "de"
  local a, b, u = { 0, 0 }, { d, 0 }, { d / 2, 0 }
  local top = 0.86 * B[4]
  local function world(p, style, text)
    local r = T.runs(B, { p, { p[1] + v * top, top } })[1]
    if not r then return end
    o:poly(style, r)
    if text and text ~= "" then o:node(join("rel construction label", F.style, "right"), r[#r], text) end
  end
  world(b, "rel clock", names[2])
  world(a, "rel clock", names[1])
  world(u, "rel lamp")
  if show and step <= 2 then
    o:node("rel construction label,relred,below", u, de and "Lampe" or "lamp") end
  -- Licht der Lampe erreicht A' und B'
  local ta, tb = d / 2 / (1 + v), d / 2 / (1 - v)
  local pa, pb = { v * ta, ta }, { d + v * tb, tb }
  if step >= 2 then
    o:line("rel signal", u, pa); o:line("rel signal", u, pb)
    o:node(join("rel event", F.style), pa, ""); o:node(join("rel event", F.style), pb, "")
  end
  if step >= 3 then
    local k = 0.12
    local p, q = { pa[1] - k * (pb[1] - pa[1]), pa[2] - k * (pb[2] - pa[2]) },
      { pb[1] + k * (pb[1] - pa[1]), pb[2] + k * (pb[2] - pa[2]) }
    o:line(join("rel isotemporal", F.style), p, q)
    if show then
      local angle = K.fmt(math.deg(math.atan(v)), 2)
      o:node(join("rel construction label", F.style, "above", "rotate=" .. angle),
        { (pa[1] + pb[1]) / 2, (pa[2] + pb[2]) / 2 }, (de and "gleichzeitig in " or "simultaneous in ") .. framename(F))
    end
  end
  if step >= 4 then
    local l = T.runs(B, { { 0, 0 }, { 10 * d, 10 * d * v } })[1]
    if l then
      o:poly(join("rel axis", F.style, "rel axis tip"), l)
      T.textat(o, join("rel axis label", F.style), l[#l], math.deg(math.atan(v)), F.xl)
    end
  end
end

------------------------------------------------------------------------
-- \relWrongAxis: zwei naheliegende, aber falsche Lagen der x'-Achse
------------------------------------------------------------------------
cmd.wrongaxis = { opts = D.set("idea;length"), build = function() return {} end }
function cmd.wrongaxis.scene(m, sc)
  local v, L = speedof(sc, 0.4), num(m.length, 3)
  local n = sqrt(1 + v * v)
  local same = str(m.idea, "perpendicular") == "same"
  local t1 = (same or v < 0) and -0.15 * L or -v / n * 1.35 * L
  local t2 = (v < 0 and not same) and max(0.8, -v / n * 1.35) * L or 0.8 * L
  return setup(v, false, false, (v < 0 and not same) and -0.35 * L or -0.12 * L, 1.45 * L, t1, t2, 5.6)
end
function cmd.wrongaxis.draw(W, e, m, rest, o)
  local F, v = second(W, "relWrongAxis")
  if not F then return end
  local L, B, idea = num(m.length, 3), W.box, str(m.idea, "perpendicular")
  if idea ~= "perpendicular" and idea ~= "same" then warn("idea: perpendicular oder same") end
  local n = sqrt(1 + v * v)
  local td = { v / n, 1 / n }
  local xd = idea == "same" and { 1, 0 } or { 1 / n, -v / n }
  local r1, r2, big = W.ref.style, F.style, W.big
  local off = 0.1 / W.unit                -- Abstand der gemessenen Strecken
  local function axis(d, text, from)
    local q = T.runs(B, { { -d[1] * from, -d[2] * from }, { d[1] * big, d[2] * big } })[1]
    if not q then return end
    o:poly(join("rel axis", r2, "rel axis tip"), q)
    T.textat(o, join("rel axis label", r2), q[#q], math.deg(math.atan(d[2], d[1])), text)
  end
  axis(td, F.tl, 0)
  if idea == "same" then
    T.textat(o, join("rel axis label", r2), { B[3], 0 }, -90, F.xl)
  else axis(xd, F.xl, 0) end
  local Q = { L * xd[1], L * xd[2] }         -- Ende des Lineals von S'
  local function ends(p, d, style)
    local lo, hi = -0.3 * L, 0.72 * L
    if style == r1 then lo = min(lo, -1.15 * abs(v) * L) end
    for _, q in ipairs(T.runs(B, { { p[1] + lo * d[1], p[2] + lo * d[2] }, { p[1] + hi * d[1], p[2] + hi * d[2] } })) do
      o:poly(join("rel ruler end", style), q) end
  end
  o:stage(2); ends({ L, 0 }, { 0, 1 }, r1); ends(Q, td, r2)
  o:line(join("rel ruler", r1), { 0, 0 }, { L, 0 })
  if idea == "same" then
    o:line(join("rel ruler", r2), { 0, 1.6 * off }, { L, 1.6 * off })
  else
    o:line(join("rel ruler", r2), { 0, 0 }, Q)
    local s = v < 0 and -1 or 1
    -- S misst das Lineal von S' auf der x-Achse, S' das von S auf der x'-Achse: beide zu lang
    o:stage(3); o:line(join("rel ruler measure", r2), { 0, s * off }, { L * n, s * off })
    local a, b = -s * off * v / n, -s * off / n
    o:line(join("rel ruler measure", r1), { a, b }, { L + a, -v * L + b })
  end
end

------------------------------------------------------------------------
-- \relSystems: zwei Koordinatensysteme im Raum
------------------------------------------------------------------------
cmd.systems = { opts = D.set("distance;size;point;point label;z;shift label;dimensions;names"),
  build = function() return {} end }
function cmd.systems.scene(m, sc)
  return "frames={S,S'={v=" .. f(speedof(sc, 0.6)) .. "}},axes=none,ticks=none,unit=1"
end
function cmd.systems.draw(W, e, m, rest, o)
  local A, B = W.order[1], W.order[2]
  if not B then warn("\\relSystems braucht zwei Systeme"); return end
  local a, d = num(m.size, 2.2), num(m.distance, 4.5)
  local p = I.point(m.point) or { 1.3, 1.3 }
  local names = m.names and K.splittop(str(m.names)) or { framename(A), framename(B) }
  local function system(x, F, name, pr)
    o:line(join("rel system", F.style), { x, 0 }, { x + a, 0 })
    o:line(join("rel system", F.style), { x, 0 }, { x, a })
    o:node(join("rel axis label", F.style, x == 0 and "above" or "right"), { x + a, 0 }, "$x" .. pr .. "$")
    o:node(join("rel axis label", F.style, "above"), { x, a }, "$y" .. pr .. "$")
    if K.bool(m.z, true) then
      local z = { x - 0.32 * a, -0.55 * a }
      o:line(join("rel system", F.style), { x, 0 }, z)
      o:node(join("rel axis label", F.style, "below left", "inner sep=1pt"), z, "$z" .. pr .. "$")
    end
    o:node(join("rel axis label", F.style), { x + 0.2 * a, 0.75 * a }, name or "")
  end
  system(0, A, names[1], ""); o:stage(2); system(d, B, names[2], "'")
  local P = { d + p[1], p[2] }
  o:stage(2); o:line("rel system shift", { 0, -0.09 }, { d, -0.09 })
  o:node("rel label,relred,below", { d / 2, 0 }, str(m["shift label"], "$v\\cdot t$"))
  o:stage(3); o:node("rel event", P, ""); o:coordinate("P", P)
  o:node("rel label,right", P, str(m["point label"], "$P$"))
  if K.bool(m.dimensions, false) then
    o:stage(4); local y1, y2 = -0.75 * a, -1.1 * a
    o:line("rel construction", P, { P[1], y2 })
    o:line("rel construction", { d, 0 }, { d, y1 })
    o:line("rel construction", { 0, 0 }, { 0, y2 })
    local l = W.galilei and "$x'$" or "$x'\\cdot\\sqrt{1-\\frac{v^2}{c^2}}$"
    o:line(join("rel dimension", B.style), { d, y1 }, { P[1], y1 })
    o:node(join("rel construction label", B.style, "right"), { P[1], y1 }, l)
    o:line(join("rel dimension", A.style), { 0, y2 }, { P[1], y2 })
    o:node(join("rel construction label", A.style, "below"), { P[1] / 2, y2 }, "$x$")
  end
end

------------------------------------------------------------------------
-- \relHyperbola{1,2,3}: Eichhyperbeln s^2 = +-a^2 um ein Ereignis
------------------------------------------------------------------------
cmd.hyperbola = { opts = D.set("kind;center;part;dots;label") }
function cmd.hyperbola.build(W, m, a)
  return { list = I.list(a[1]), c = T.event(W, m.center or "O", T.frame(W, m)) }
end
function cmd.hyperbola.draw(W, e, m, rest, o)
  if W.galilei then warn("Eichhyperbeln gibt es nur mit der Lorentz-Transformation"); return end
  if not e.c then return end
  local C, B, kind, part = T.disp(W, e.c), W.box, str(m.kind, "time"), str(m.part, "both")
  local R = T.R
  local far = 0
  for _, p in ipairs(T.rect(B)) do far = max(far, abs(p[1] - C[1]), abs(p[2] - C[2])) end
  -- Zweig: Hauptrichtung i (1: x, 2: t), Vorzeichen s
  local function branch(a, i, s)
    if a <= 0 or a > far then return end
    local top = math.log(2 * far / a + 1) + 0.1
    local function P(z)
      local u, w = s * a * math.cosh(z), a * math.sinh(z)
      if i == 1 then return C[1] + u, C[2] + w end
      return C[1] + w, C[2] + u
    end
    local function dP(z)
      local u, w = s * a * math.sinh(z), a * math.cosh(z)
      if i == 1 then return u, w end
      return w, u
    end
    local function inb(z) local x, y = P(z) return T.inside(W, { x, y }) end
    local function edge(p, q)                 -- p innen, q aussen
      for _ = 1, 40 do local c = (p + q) / 2 if inb(c) then p = c else q = c end end
      return p
    end
    local N, from = 240, nil
    local st = join("rel hyperbola", rest)
    local function put(z1, z2)
      if z2 - z1 > 1e-3 then o:param(st, P, dP, z1, z2, max(4, math.ceil((z2 - z1) / 0.35))) end end
    local prev = -top
    if inb(prev) then from = prev end
    for k = 1, N do
      local z = -top + 2 * top * k / N
      local h = inb(z)
      if h and not from then from = edge(z, prev) end
      if not h and from then put(from, edge(prev, z)); from = nil end
      prev = z
    end
    if from then put(from, top) end
    -- Schnittpunkte mit den Achsen der Systeme
    for _, F in ipairs(T.framelist(W, m.dots, "none")) do
      local q = i == 1 and { s * a, 0 } or { 0, s * a }
      local d = T.disp(W, R.fromsys({ v = F.v, x0 = e.c[1], t0 = e.c[2] }, q))
      if T.inside(W, d) then o:node(join("rel hyperbola dot", rest), d, "") end
    end
    if m.label then
      local x, y = P(0)
      local text = m.label == true and T.number(s * a / (i == 2 and W.c or 1)) or str(m.label, "")
      if T.inside(W, { x, y }) then
        o:node(join("rel hyperbola label", rest, i == 1 and "below right" or "above right"), { x, y }, text) end
    end
  end
  for _, a in ipairs(e.list) do
    for _, s in ipairs{ 1, -1 } do
      if part == "both" or (part == "future" or part == "right") == (s > 0) then
        if kind ~= "space" then branch(a * W.c, 2, s) end
        if kind ~= "time" then branch(a, 1, s) end
      end
    end
  end
end
end
