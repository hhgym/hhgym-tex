-- hhgym-stochastics-joint.lua -- Bibliothek joint: zwei Zufallsgroessen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Rechnung in hhgym-stochastics-calc-joint.lua. q wie in hhgym-stochastics-distributions.lua, dazu
--   joints = { {name="X,Y", text=, spec=}, .. }, jointcurrent = zuletzt angegebenes Paar
-- X.derive(map, q, name) liefert die Zufallsgroesse zu function=X+Y, joint={X,Y}, given={Y=1}.
local X = {}
local M = require("hhgym-stochastics")
local L = require("hhgym-stochastics-distributions")
local F = require("hhgym-stochastics-inference")
local K = require("hhgym-base")
local Q = require("hhgym-cas-rational")
local P = require("hhgym-stochastics-calc-probability")
local V = require("hhgym-cas-distributions")
local J = require("hhgym-stochastics-calc-joint")
local D = require("hhgym-base-draw")
local G = require("hhgym-base-plot")
local U, T = L.tools, F.tools
local warn, hue = M.warn, M.hue
local max, min, abs, floor, ceil, sqrt = math.max, math.min, math.abs, math.floor, math.ceil, math.sqrt
local sin, cos, rad, pi = math.sin, math.cos, math.rad, math.pi
local strip, trim, list, fmt, decimal = K.stripbraces, K.trim, P.list, K.fmt, M.decimal
local prob, amount, neg, rel = U.prob, U.amount, U.neg, U.rel
local function stop(s) error(s, 0) end

------------------------------------------------------------------------
-- 1. Angaben lesen
------------------------------------------------------------------------
local known = D.set("joint;show;mark;style;margins;labels;numbers;view;height;unit;gap;gaps;seed;colors;format;digits;notation;name;"
  .. "cell width;cell height;head width;x range;y range;mean;line;contours;legend;levels;terms;grid")
local function numbers(s, what)
  local Y, style = {}, nil
  for i, t in ipairs(list(s)) do
    local v, st = U.number(t)
    if not v then stop(what .. ": '" .. t .. "' ist keine Zahl") end
    Y[i] = v
    if st ~= "integer" then style = style or st end
  end
  return Y, style
end
local function names(name)
  local a, b = strip(name):match("^%s*(.-)%s*,%s*(.-)%s*$")
  if not a or a == "" or b == "" then stop("ein Paar von Zufallsgroessen heisst zum Beispiel {X,Y}, nicht '" .. tostring(name) .. "'") end
  return a, b
end
local function isdistribution(s)
  if type(s) ~= "string" then return false end
  for _, it in ipairs(K.parse(s).order) do if V.names[it.k] or it.k == "values" or it.k == "density" then return true end end
  return false
end
-- eine Seite des Paars bei unabhaengigen Zufallsgroessen
local function single(n, v, q)
  if type(v) == "string" then return U.build(n, v, q.spec, q) end
  for _, w in ipairs(q.vars or {}) do if w.name == n then return U.build(n, M.clean(w.text), M.clean(w.spec), q) end end
  stop("Verteilung von " .. n .. " fehlt")
end
local function build(name, text, spec, q)
  local a, b = names(name)
  local map = K.parse(text).map
  local j
  if map.normal then
    local o = K.parse(strip(map.normal)).map
    local function two(k, d) local Y = o[k] and numbers(o[k], k) or d if #Y == 1 then Y[2] = Y[1] end return Q.value(Q.lift(Y[1])), Q.value(Q.lift(Y[2])) end
    local m1, m2 = two("mu", { 0, 0 })
    local s1, s2 = two("sigma", { 1, 1 })
    j = J.normal(m1, m2, s1, s2, o.rho and T.value(o.rho, "rho") or 0, a, b)
    j.style = "decimal"
  elseif map.table then
    local R, sum, style, ints = {}, Q.new(0), nil, true
    for i, r in ipairs(list(map.table)) do
      local st
      R[i], st = numbers(r, "table")
      style = style or st
      for _, v in ipairs(R[i]) do
        sum = sum + v
        if Q.value(v) < 0 then stop("table: negative Wahrscheinlichkeit") end
        ints = ints and Q.exact(v) and v.d == 1
      end
      if #R[i] ~= #R[1] then stop("table: die Zeilen sind verschieden lang") end
    end
    if #R == 0 then stop("table ist leer") end
    local function axis(v, n)
      local Y = {}
      if type(v) == "string" then Y = numbers(v, "Werte") else for i = 1, n do Y[i] = Q.new(i - 1) end end
      if #Y ~= n then stop("table: " .. n .. " Werte erwartet, " .. #Y .. " angegeben") end
      return Y
    end
    local A, B = axis(map[a], #R), axis(map[b], #R[1])
    -- lauter ganze Zahlen mit Summe ueber 1 sind Anzahlen
    local total = ints and Q.value(sum) > 1 and sum or Q.new(1)
    if total == Q.new(1) and abs(Q.value(sum) - 1) > 1e-9 then warn(name .. ": die Wahrscheinlichkeiten ergeben zusammen nicht 1") end
    local E = {}
    for i, x in ipairs(A) do for k, y in ipairs(B) do E[#E + 1] = { x, y, R[i][k] / total } end end
    j = J.pairs(E, a, b)
    j.style = style or "fraction"
  elseif type(map[a]) == "string" and not isdistribution(map[a]) then
    -- beide Werte aus einem mehrstufigen Experiment
    if type(map[b]) ~= "string" then stop("Angabe zu " .. b .. " fehlt, etwa " .. b .. "=max") end
    local set = {}
    for _, it in ipairs(K.parse(text).order) do if U.experiment[it.k] and it.k ~= "model" then set[#set + 1] = it.raw end end
    local mo = P.model(#set > 0 and table.concat(set, ",") or spec or "", { warn = warn, language = q.language })
    if not mo or mo.kind ~= "tree" then stop("die Angaben brauchen ein mehrstufiges Experiment (urn, outcomes, bernoulli, ..), Verteilungen oder table") end
    local function reader(n)
      local s = strip(map[n])
      return U.leafvalue(mo, s:find("=") and { gain = s } or { of = s }, n)
    end
    local f, g, E = reader(a), reader(b), {}
    for i, l in ipairs(mo.leaves) do
      if not l.P then stop("die Wahrscheinlichkeiten sind keine Zahlen") end
      local x, y = f and f(l), g and g(l)
      if not x or not y then stop("Werte nicht lesbar") end
      E[i] = { x, y, l.P }
    end
    j = J.pairs(E, a, b)
    j.style = U.leafstyle(mo) or "fraction"
  else
    local d, e = single(a, map[a], q), single(b, map[b], q)
    if not d or not e then stop("Verteilungen nicht lesbar") end
    j = J.independent(d, e, a, b)
    j.style = d.style == "fraction" and e.style == "fraction" and "fraction" or d.style == e.style and d.style or "decimal"
  end
  return j
end
local function squeeze(s) return (strip(s):gsub("%s", "")) end
-- gespeichertes oder in den Optionen angegebenes Paar
local function find(name, q)
  if type(name) == "string" and name:find("=") then return build("X,Y", name, q.spec, q) end
  name = type(name) == "string" and name or q.jointcurrent or ""
  if name == "" then stop("kein Paar von Zufallsgroessen: \\stochJoint fehlt") end
  for _, j in ipairs(q.joints or {}) do
    if squeeze(j.name) == squeeze(name) then return build(j.name, M.clean(j.text), M.clean(j.spec), q) end
  end
  stop("das Paar {" .. strip(name) .. "} ist nicht angegeben (\\stochJoint)")
end
function X.derive(map, q, name)
  local j = find(map.joint, q)
  local E
  if type(map.given) == "string" then
    local err
    E, err = j:event(strip(map.given))
    if not E then stop(err) end
  end
  return j:given(E, strip(map["function"]))
end
local function read(q)
  for _, k in ipairs { "spec", "opts", "expr" } do q[k] = M.clean(q[k]) end
  local m, r = D.split(q.opts or "", known)
  local j = find(m.joint, q)
  m.rest, m.de = r, q.language ~= "en"
  m.digits = math.tointeger(tonumber(m.digits or q.digits))
  m.auto = (m.format or q.format or "auto") == "auto"
  m.format = m.auto and j.style or m.format or q.format
  m.notation = m.notation or q.notation or "auto"
  if m.notation == "auto" then m.notation = m.de and "index" or "bar" end
  m.solutions = q.solutions
  m.fills = {}
  for i, c in ipairs(list(type(m.colors) == "string" and m.colors or nil)) do m.fills[i] = strip(c) end
  return j, m
end
local function marks(j, m)
  local E = {}
  if type(m.mark) ~= "string" then return E end
  local A = list(m.mark)
  -- {X=1, Y=2} ohne eigene Klammern sind zwei Ereignisse, {{X=1, Y=2}} eines
  for i, s in ipairs(A) do
    local e, err = j:event(strip(s))
    if not e then stop("mark: " .. err) end
    E[i] = e
  end
  return E
end
local function range(s, Y, what)
  local I = {}
  if type(s) ~= "string" then
    for i = 1, #Y do I[i] = i end
    return I
  end
  local a, b = strip(s):match("^%s*(.-)%s*%.%.%s*(.-)%s*$")
  a, b = a and T.value(a, what), b and T.value(b, what)
  if not a or not b then stop(what .. "={a..b} erwartet") end
  for i, y in ipairs(Y) do local v = Q.value(y) if v >= a - 1e-9 and v <= b + 1e-9 then I[#I + 1] = i end end
  if #I == 0 then stop(what .. " enthaelt keinen Wert") end
  return I
end

------------------------------------------------------------------------
-- 2. Tabelle
------------------------------------------------------------------------
function X.draw_table(j, m, o)
  if j.normal then stop("eine Tabelle gibt es nur fuer diskrete Zufallsgroessen") end
  local I, C = range(m["x range"], j.xs, "x range"), range(m["y range"], j.ys, "y range")
  if #I > 20 or #C > 20 then stop("mehr als 20 Zeilen oder Spalten: x range und y range benutzen") end
  local kind = type(m.show) == "string" and m.show or "joint"
  if not D.set("joint;rows;columns;products")[kind] then stop("show=" .. kind .. " unbekannt (joint, rows, columns, products)") end
  local A, B = {}, {}
  for i = 1, #j.xs do A[i] = j:sum(1, i) end
  for k = 1, #j.ys do B[k] = j:sum(2, k) end
  local margins = K.bool(m.margins, true)
  local gap = M.gapper(m)
  local S, H, E = {}, {}, marks(j, m)
  local corner = j.a .. "\\backslash " .. j.b
  S[1] = { corner }
  for c, k in ipairs(C) do S[1][c + 1] = (amount(j.ys[k], m)) end
  local one = Q.new(1)
  local function cell(v, given) return gap.slot((prob(v, m)), given) end
  for r, i in ipairs(I) do
    local R = { (amount(j.xs[i], m)) }
    for c, k in ipairs(C) do
      local v = j.P[i][k]
      if kind == "rows" then v = Q.value(A[i]) > 0 and v / A[i] or Q.new(0) elseif kind == "columns" then v = Q.value(B[k]) > 0 and v / B[k] or Q.new(0) elseif kind == "products" then v = A[i] * B[k] end
      R[c + 1] = cell(v, true)
      for e = #E, 1, -1 do
        if E[e].holds(Q.value(j.xs[i]), Q.value(j.ys[k])) then H[r + 1] = H[r + 1] or {} H[r + 1][c + 1] = m.fills[e] or hue(e) end
      end
    end
    if margins and kind ~= "columns" then R[#C + 2] = cell(kind == "rows" and one or A[i], false) end
    S[r + 1] = R
  end
  local function P1(a, b) return "P(" .. a .. "=" .. b .. ")" end
  if margins and kind ~= "columns" then S[1][#C + 2] = kind == "rows" and "\\text{" .. (m.de and "Summe" or "Total") .. "}" or P1(j.a, "x") end
  if margins and kind ~= "rows" then
    local R = { kind == "columns" and "\\text{" .. (m.de and "Summe" or "Total") .. "}" or P1(j.b, "y") }
    for c, k in ipairs(C) do R[c + 1] = cell(kind == "columns" and one or B[k], false) end
    if kind ~= "columns" then R[#C + 2] = cell(one, true) end
    S[#S + 1] = R
  end
  gap.choose()
  for r = 2, #S do for c = 2, #S[r] do S[r][c] = S[r][c]() end end
  local breaks = {}
  if margins and kind ~= "rows" then breaks[#S] = true end
  U.gridtable(S, m, o, { marks = H, breaks = breaks })
end

------------------------------------------------------------------------
-- 3. Bilder
------------------------------------------------------------------------
-- Wahrscheinlichkeit als Hoehe, Feld oder Kreis
local function top(j, I, C)
  local t = 0
  for _, i in ipairs(I) do for _, k in ipairs(C) do t = max(t, Q.value(j.P[i][k])) end end
  if t == 0 then stop("im gezeigten Bereich sind alle Wahrscheinlichkeiten 0") end
  return t
end
-- Projektion: x nach rechts vorn, y nach rechts hinten, z nach oben; view={Drehung}{Hoehe} in Grad
local function camera(m, az0, el0)
  local az, el = az0, el0
  if type(m.view) == "string" then
    local a, e = m.view:match("^{?([^{}]+)}{([^{}]+)}?$")
    a, e = a and K.eval(a), e and K.eval(e)
    if not a or not e then stop("view={Drehung}{Hoehe} erwartet, etwa view={30}{25}") end
    az, el = a, e
  end
  if az <= 0 or az >= 90 or el <= 0 or el >= 90 then stop("view: beide Winkel muessen zwischen 0 und 90 liegen") end
  local ca, sa, se, ce = cos(rad(az)), sin(rad(az)), sin(rad(el)), cos(rad(el))
  return function(x, y, z) return { ca * x + sa * y, se * (ca * y - sa * x) + ce * z } end
end
local function poly(o, style, pr, ...)
  local s = {}
  for i, p in ipairs { ... } do s[i] = o:co(pr(p[1], p[2], p[3])) end
  o:emit("\\path[" .. style .. "] " .. table.concat(s, " -- ") .. " -- cycle;")
end
-- Boden, Achsen und Beschriftung; w, d Ausdehnung in x und y, zt = { {Hoehe, Text} }
local function stage(o, j, pr, w, d, h, xt, yt, zt)
  poly(o, "stoch floor", pr, { 0, 0, 0 }, { w, 0, 0 }, { w, d, 0 }, { 0, d, 0 })
  poly(o, "stoch wall", pr, { 0, d, 0 }, { w, d, 0 }, { w, d, h }, { 0, d, h })
  poly(o, "stoch wall", pr, { 0, 0, 0 }, { 0, d, 0 }, { 0, d, h }, { 0, 0, h })
  for _, t in ipairs(zt) do
    o:line("stoch wall line", pr(0, 0, t[1]), pr(0, d, t[1]))
    o:line("stoch wall line", pr(0, d, t[1]), pr(w, d, t[1]))
    o:node("stoch tick, anchor=east", pr(-0.05, 0, t[1]), t[2])
  end
  for _, t in ipairs(xt) do o:node("stoch tick, anchor=north east", pr(t[1], -0.08, 0), t[2]) end
  for _, t in ipairs(yt) do o:node("stoch tick, anchor=north west", pr(w + 0.08, t[1], 0), t[2]) end
  local p = pr(w / 2, 0, 0)
  local e, f = pr(0, 0, 0), pr(w, 0, 0)
  o:node("stoch axis name, anchor=north east", { (e[1] + f[1]) / 2 - 0.25, (e[2] + f[2]) / 2 - 0.35 }, "$" .. j.a .. "$")
  local g = pr(w, d, 0)
  o:node("stoch axis name, anchor=north west", { (f[1] + g[1]) / 2 + 0.45, (f[2] + g[2]) / 2 - 0.35 }, "$" .. j.b .. "$")
end
local function heights(t, h, m, density)
  local s, Z = U.nice(t, 4), {}
  for i = 0, floor(t / s + 1e-9) do
    local v = i * s
    Z[#Z + 1] = { v / t * h, "$" .. ((T.percent(m) and not density) and decimal(100 * v, 4, m.de) .. "\\stochpercent " or (decimal(v, 6, m.de))) .. "$" }
  end
  return Z
end
function X.columns(j, m, o)
  local I, C = range(m["x range"], j.xs, "x range"), range(m["y range"], j.ys, "y range")
  if #I * #C > 900 then stop("mehr als 900 Saeulen: x range und y range benutzen") end
  local pr = camera(m, 32, 28)
  local u = T.value(m.unit, "unit") or min(1, 5.5 / max(#I, #C))
  local h = T.value(m.height, "height") or 3
  local g = T.value(m.gap, "gap") or 0.25
  local t = top(j, I, C)
  local E = marks(j, m)
  local xt, yt = {}, {}
  local sx, sy = ceil(0.34 / u), ceil(0.34 / u)
  for r, i in ipairs(I) do if (r - 1) % sx == 0 then xt[#xt + 1] = { (r - 0.5) * u, "$" .. amount(j.xs[i], m) .. "$" } end end
  for c, k in ipairs(C) do if (c - 1) % sy == 0 then yt[#yt + 1] = { (c - 0.5) * u, "$" .. amount(j.ys[k], m) .. "$" } end end
  stage(o, j, pr, #I * u, #C * u, h, xt, yt, heights(t, h, m))
  -- von hinten nach vorn: grosses y zuerst, dann kleines x
  for c = #C, 1, -1 do
    for r = 1, #I do
      local v = Q.value(j.P[I[r]][C[c]])
      if v > 0 then
        local a, b, z = (r - 1 + g / 2) * u, (c - 1 + g / 2) * u, v / t * h
        local A, B = a + (1 - g) * u, b + (1 - g) * u
        local f = m.fills[1] or hue(1)
        for e = #E, 1, -1 do if E[e].holds(Q.value(j.xs[I[r]]), Q.value(j.ys[C[c]])) then f = m.fills[e + 1] or hue(e + 1) end end
        poly(o, "stoch block, fill=" .. f .. "!75!black", pr, { A, b, 0 }, { A, B, 0 }, { A, B, z }, { A, b, z })
        poly(o, "stoch block, fill=" .. f .. "!75", pr, { a, b, 0 }, { A, b, 0 }, { A, b, z }, { a, b, z })
        poly(o, "stoch block, fill=" .. f .. "!45", pr, { a, b, z }, { A, b, z }, { A, B, z }, { a, B, z })
        if K.bool(m.numbers, false) then
          o:node("stoch block number", pr((a + A) / 2, (b + B) / 2, z), "$" .. prob(j.P[I[r]][C[c]], m) .. "$")
        end
      end
    end
  end
end
-- Feld (x nach rechts, y nach oben) mit Farben oder Kreisen, dazu die Randverteilungen
function X.field(j, m, o, bubbles)
  local I, C = range(m["x range"], j.xs, "x range"), range(m["y range"], j.ys, "y range")
  if #I * #C > 2500 then stop("mehr als 2500 Felder: x range und y range benutzen") end
  local u = T.value(m.unit, "unit") or min(1, 7 / max(#I, #C))
  local t, E = top(j, I, C), marks(j, m)
  local w, h = #I * u, #C * u
  local f = m.fills[1] or hue(1)
  local show = m.numbers == nil and u >= 0.75 and not bubbles or K.bool(m.numbers, false)
  if bubbles then
    for r = 1, #I do o:line("stoch field line", { (r - 0.5) * u, 0 }, { (r - 0.5) * u, h }) end
    for c = 1, #C do o:line("stoch field line", { 0, (c - 0.5) * u }, { w, (c - 0.5) * u }) end
  end
  for r, i in ipairs(I) do
    for c, k in ipairs(C) do
      local v = Q.value(j.P[i][k])
      local g = f
      local hit
      for e = #E, 1, -1 do if E[e].holds(Q.value(j.xs[i]), Q.value(j.ys[k])) then hit = m.fills[e + 1] or hue(e + 1) end end
      local x, y = (r - 0.5) * u, (c - 0.5) * u
      if bubbles then
        if v > 0 then
          o:emit("\\path[stoch bubble, fill=" .. (hit or g) .. "] " .. o:co { x, y } .. " circle[radius=" .. fmt(0.48 * u * sqrt(v / t), 4) .. "];")
        end
      else
        local s = v / t
        o:rect("stoch field, fill=" .. (hit or g) .. "!" .. fmt(80 * s, 1) .. "!white", x - u / 2, y - u / 2, x + u / 2, y + u / 2)
      end
      if show and (v > 0 or not bubbles) then o:node("stoch field number", { x, y }, "$" .. prob(j.P[i][k], m) .. "$") end
    end
  end
  o:rect("stoch table frame", 0, 0, w, h)
  local st = ceil(0.4 / u)
  for r, i in ipairs(I) do if (r - 1) % st == 0 then o:node("stoch tick, anchor=north", { (r - 0.5) * u, -0.05 }, "$" .. amount(j.xs[i], m) .. "$") end end
  for c, k in ipairs(C) do if (c - 1) % st == 0 then o:node("stoch tick, anchor=east", { -0.05, (c - 0.5) * u }, "$" .. amount(j.ys[k], m) .. "$") end end
  o:node("stoch axis name, anchor=north west", { w + 0.05, 0 }, "$" .. j.a .. "$")
  local above = 0
  if K.bool(m.margins, false) then
    local H, a, b = min(1.4, 0.3 * max(w, h)), 0, 0
    for i = 1, #j.xs do a = max(a, Q.value(j:sum(1, i))) end
    for k = 1, #j.ys do b = max(b, Q.value(j:sum(2, k))) end
    local s = H / max(a, b)
    for r, i in ipairs(I) do
      local v = j:sum(1, i)
      o:rect("stoch margin, fill=" .. f .. "!50", (r - 0.9) * u, h + 0.12, (r - 0.1) * u, h + 0.12 + s * Q.value(v))
      if show then o:node("stoch tick, anchor=south", { (r - 0.5) * u, h + 0.12 + s * Q.value(v) }, "$" .. prob(v, m) .. "$") end
    end
    for c, k in ipairs(C) do
      local v = j:sum(2, k)
      o:rect("stoch margin, fill=" .. f .. "!50", w + 0.12, (c - 0.9) * u, w + 0.12 + s * Q.value(v), (c - 0.1) * u)
      if show then o:node("stoch tick, anchor=west", { w + 0.12 + s * Q.value(v), (c - 0.5) * u }, "$" .. prob(v, m) .. "$") end
    end
  end
  o:node("stoch axis name, anchor=south east", { -0.05, h }, "$" .. j.b .. "$")
end
-- Dichte der Normalverteilung als Flaeche
function X.surface(j, m, o)
  local pr = camera(m, 32, 30)
  local n = math.tointeger(T.value(m.grid, "grid") or 36) or 36
  if n < 6 or n > 80 then stop("grid muss zwischen 6 und 80 liegen") end
  local w, h = T.value(m.unit, "unit") or 5.5, T.value(m.height, "height") or 3
  local function lim(s, mu, sg, what)
    if type(s) ~= "string" then return mu - 3 * sg, mu + 3 * sg end
    local a, b = strip(s):match("^%s*(.-)%s*%.%.%s*(.-)%s*$")
    a, b = a and T.value(a, what), b and T.value(b, what)
    if not a or not b or a >= b then stop(what .. "={a..b} erwartet") end
    return a, b
  end
  local x1, x2 = lim(m["x range"], j.m1, j.s1, "x range")
  local y1, y2 = lim(m["y range"], j.m2, j.s2, "y range")
  local t = j:density(max(x1, min(x2, j.m1)), max(y1, min(y2, j.m2)))
  local E = marks(j, m)
  local function tick(a, b)
    local s, Y = U.nice(b - a, 5), {}
    for i = ceil(a / s - 1e-9), floor(b / s + 1e-9) do Y[#Y + 1] = { (i * s - a) / (b - a) * w, "$" .. decimal(i * s, 4, m.de) .. "$" } end
    return Y
  end
  stage(o, j, pr, w, w, h, tick(x1, x2), tick(y1, y2), heights(t, h, m, true))
  local f = m.fills[1] or hue(1)
  local function at(i, k)
    local x, y = x1 + (x2 - x1) * i / n, y1 + (y2 - y1) * k / n
    return { w * i / n, w * k / n, h * j:density(x, y) / t }, x, y
  end
  for k = n - 1, 0, -1 do
    for i = 0, n - 1 do
      local a, xa, ya = at(i, k)
      local b, c, d = at(i + 1, k), at(i + 1, k + 1), at(i, k + 1)
      local z = (a[3] + b[3] + c[3] + d[3]) / 4 / h
      local g = f
      local x, y = xa + (x2 - x1) / n / 2, ya + (y2 - y1) / n / 2
      for e = #E, 1, -1 do if E[e].holds(x, y) then g = m.fills[e + 1] or hue(e + 1) end end
      poly(o, "stoch facet, fill=" .. g .. "!" .. fmt(12 + 68 * z, 0), pr, a, b, c, d)
    end
  end
end
-- Hoehenlinien: Ellipsen, die einen Anteil der Werte umschliessen
function X.contours(j, m, o)
  local A, add = T.plotter(m)
  local V1 = m.contours and U.numbers(m.contours, "0.5,0.9,0.99") or { 0.5, 0.9, 0.99 }
  local r, w = j.rho, sqrt(1 - j.rho ^ 2)
  local big = 0
  for i, p in ipairs(V1) do
    p = Q.value(p)
    if p <= 0 or p >= 1 then stop("contours: Anteile zwischen 0 und 1 erwartet") end
    local k = sqrt(-2 * math.log(1 - p))
    big = max(big, k)
    local Y = {}
    for a = 0, 120 do
      local c, s = cos(2 * pi * a / 120), sin(2 * pi * a / 120)
      Y[#Y + 1] = { j.m1 + j.s1 * k * c, j.m2 + j.s2 * k * (r * c + w * s) }
    end
    add("stoch curve, smooth, " .. T.color(m, i), "coordinates {" .. U.coords(Y) .. "}", "$" .. decimal(100 * p, 2, m.de) .. "\\stochpercent $")
  end
  local function lim(s, mu, sg, what)
    if type(s) == "string" then
      local a, b = strip(s):match("^%s*(.-)%s*%.%.%s*(.-)%s*$")
      a, b = a and T.value(a, what), b and T.value(b, what)
      if a and b and a < b then return a, b end
      stop(what .. "={a..b} erwartet")
    end
    return mu - 1.15 * big * sg, mu + 1.15 * big * sg
  end
  local x1, x2 = lim(m["x range"], j.m1, j.s1, "x range")
  local y1, y2 = lim(m["y range"], j.m2, j.s2, "y range")
  if K.bool(m.line, false) then      -- E(Y|X=x)
    local s = r * j.s2 / j.s1
    add("stoch line", "coordinates {" .. U.coords { { x1, j.m2 + s * (x1 - j.m1) }, { x2, j.m2 + s * (x2 - j.m1) } } .. "}", "$E(" .. j.b .. "\\mid " .. j.a .. "=x)$")
  end
  if K.bool(m.mean, true) then add("only marks, mark=*, mark size=1.4pt, black", "coordinates {" .. U.coords { { j.m1, j.m2 } } .. "}") end
  local opt = { "stoch axis", "axis lines=box", "axis line style={-}", "tick pos=left", "xlabel style={at={(axis description cs:1,0)}, anchor=south west}", "ylabel style={at={(axis description cs:0,1)}, rotate=-90, anchor=south}", "legend style={at={(1.02,1)}}", "width=8cm", "height=8cm", "xmin=" .. G.num(x1), "xmax=" .. G.num(x2), "ymin=" .. G.num(y1), "ymax=" .. G.num(y2),
    "xlabel={$" .. j.a .. "$}", "ylabel={$" .. j.b .. "$}" }
  T.ticks(opt, m, "x", x1, x2, 6)
  T.ticks(opt, m, "y", y1, y2, 6)
  T.axis(o, opt, A, m)
end
function X.draw_plot(j, m, o)
  local s = type(m.style) == "string" and m.style or j.normal and "surface" or "columns"
  local axis = s == "contours"
  if j.normal and s ~= "surface" and s ~= "contours" or not j.normal and s ~= "columns" and s ~= "field" and s ~= "bubbles" then
    stop("style=" .. s .. " geht hier nicht (" .. (j.normal and "surface, contours" or "columns, field, bubbles") .. ")")
  end
  if not axis then o:emit("\\begin{scope}[" .. m.rest .. "]") end
  if s == "field" or s == "bubbles" then X.field(j, m, o, s == "bubbles") else X[s](j, m, o) end
  if not axis then o:emit("\\end{scope}") end
end
function X.run(q)
  D.movable(q, warn)
  local o = D.output("stoch")
  local ok, why = pcall(function()
    local j, m = read(q)
    o.name = type(m.name) == "string" and m.name or "stoch"
    if q.cmd == "table" then
      o:emit("\\begin{scope}[" .. m.rest .. "]")
      X.draw_table(j, m, o)
      o:emit("\\end{scope}")
    else X.draw_plot(j, m, o) end
  end)
  if not ok then
    warn(tostring(why))
    o = D.output("stoch")
    o:emit("\\node[red] at (0,0) {??};")
  end
  o:write(q)
end

------------------------------------------------------------------------
-- 4. Werte und Rechnungen im Text
------------------------------------------------------------------------
local kinds = { P = "prob", E = "mean", V = "var", Var = "var", sigma = "sd", Cov = "cov", cov = "cov", corr = "corr", rho = "corr", r = "corr", density = "density" }
local function eventof(j, s)
  local E, err = j:event(s)
  if E then return E end
  return nil, err
end
-- { kind, A = Ausdruck oder Ereignis, B = zweiter Ausdruck, C = Bedingung, a, b, c Texte }
local function question(j, text)
  local s = trim(strip(text))
  s = s:gsub("^\\sigma", "sigma"):gsub("^\\rho", "rho"):gsub("^\\mathrm%s*{(%a+)}", "%1"):gsub("^\\operatorname%s*{(%a+)}", "%1"):gsub("\\mid%f[%A]", "|"):gsub("\\given%f[%A]", "|")
  if s == "independent" then return { kind = "independent" } end
  local f, cond, arg = s:match("^(%a+)%s*_%s*(%b{})%s*(%b())$")
  if not f then f, arg = s:match("^(%a+)%s*(%b())$") end
  if s == "corr" or s == "cov" or s == "Cov" or s == "rho" then f, arg = s, "(" .. j.a .. "," .. j.b .. ")" end
  if not kinds[f or ""] then
    if s:find("[<>=]") then f, arg = "P", "(" .. s .. ")" else stop("'" .. s .. "' nicht lesbar (P, E, V, sigma, Cov, corr, density, independent)") end
  end
  local k, inner = kinds[f], arg:sub(2, -2)
  local w = { kind = k }
  if cond then w.c = cond:sub(2, -2) end
  if k == "prob" then
    if not w.c then
      if not eventof(j, inner) then
        for i = 1, #inner do
          if inner:sub(i, i) == "|" and eventof(j, inner:sub(1, i - 1)) and eventof(j, inner:sub(i + 1)) then
            inner, w.c = trim(inner:sub(1, i - 1)), trim(inner:sub(i + 1))
            break
          end
        end
      end
    end
    local E, err = eventof(j, inner)
    if not E then stop(err) end
    w.A, w.a = E, inner
  else
    if not w.c then
      -- der letzte Strich, hinter dem ein Vergleich steht
      for i = #inner, 1, -1 do
        if inner:sub(i, i) == "|" and inner:sub(i + 1):find("[<>=]") and eventof(j, inner:sub(i + 1)) then
          inner, w.c = trim(inner:sub(1, i - 1)), trim(inner:sub(i + 1))
          break
        end
      end
    end
    local A = K.splittop(inner)
    if k == "cov" or k == "corr" or k == "density" then
      if #A ~= 2 then stop(f .. " braucht zwei Angaben") end
      w.a, w.b = trim(A[1]), trim(A[2])
    else w.a = inner end
  end
  if w.c then
    local err
    w.C, err = eventof(j, w.c)
    if not w.C then stop(err) end
  end
  return w
end
-- P(A | X=x) bei der Normalverteilung: ueber die bedingte Verteilung
local function fixed(j, w)      -- true: gerechnet, Ergebnis in w.value
  local s = V.normalize(w.c)
  if not s:find("=") or s:find("[<>~]") then return false end
  local other = trim(s:match("^(.-)="))
  local free = other == j.a and j.b or j.a
  if other ~= j.a and other ~= j.b then stop("Bedingung wie " .. j.a .. "=1 erwartet") end
  local x = T.value(s:match("=(.*)$"), "Bedingung")
  local d = j:given(w.C, free)
  local E, err = V.event((w.a:gsub("%f[%w_]" .. other .. "%f[^%w_]", "(" .. fmt(x, 12) .. ")")), d, free)
  if not E then stop(err) end
  w.value = Q.value(V.prob(d, E))
  return true
end
local function solve(j, w)
  local k = w.kind
  if k == "prob" then
    if not w.C then return j:prob(w.A), true end
    if j.normal and fixed(j, w) then return Q.float(w.value), true end
    local y = j:prob(w.C)
    if Q.value(y) == 0 then stop("die Bedingung hat die Wahrscheinlichkeit 0") end
    return j:prob(j:meet(w.A, w.C)) / y, true
  elseif k == "mean" then return j:mean(w.a, w.C)
  elseif k == "var" then return j:var(w.a, w.C)
  elseif k == "sd" then
    return Q.float(sqrt(max(0, Q.value(j:var(w.a, w.C)))))
  elseif k == "cov" then return j:cov(w.a, w.b, w.C)
  elseif k == "corr" then return j:corr(w.a, w.b, w.C)
  elseif k == "density" then
    if not j.normal then stop("density gibt es nur bei der Normalverteilung") end
    return Q.float(j:density(T.value(w.a, "density"), T.value(w.b, "density")))
  end
end
local function tex(s, m)
  s = U.eventtex(s, m):gsub("%s*,%s*", ",\\,")
  s = s:gsub("(\\cdot%s*)(%u)", "%1%2"):gsub("(%d)%s*\\cdot%s*(%a)", "%1%2")
  return trim(s)
end
local head = { mean = "E", var = "V", sd = "\\sigma", cov = "\\operatorname{Cov}", corr = "\\varrho", density = "f" }
local function title(w, m)
  local a, b, c = tex(w.a, m), w.b and tex(w.b, m), w.c and tex(w.c, m)
  if w.kind == "prob" then
    if not c then return "P(" .. a .. ")" end
    return m.notation == "bar" and "P(" .. a .. " \\mid " .. c .. ")" or "P_{" .. c .. "}(" .. a .. ")"
  end
  return head[w.kind] .. "(" .. a .. (b and (w.kind == "density" and m.de and ";\\," or ",\\,") .. b or "") .. (c and " \\mid " .. c or "") .. ")"
end
local function show(v, isprob, m)
  if v == nil then return "\\text{" .. (m.de and "existiert nicht" or "does not exist") .. "}" end
  if isprob then return prob(v, m) end
  return amount(v, m)
end
local function answer(q, f)
  local ok, s = pcall(function()
    local j, m = read(q)
    if m.rest ~= "" then warn("unbekannte Option: " .. m.rest) end
    return f(j, m, question(j, q.expr))
  end)
  if not ok then warn(tostring(s)) return q.raw and "0" or "\\text{??}" end
  return s
end
function X.value(q)
  return answer(q, function(j, m, w)
    if w.kind == "independent" then
      local yes = j:independent()
      if q.raw then return yes and "1" or "0" end
      return "\\text{" .. (m.de and (yes and "unabhängig" or "abhängig") or yes and "independent" or "dependent") .. "}"
    end
    local v, isprob = solve(j, w)
    if q.raw then return v and string.format("%.15g", Q.value(v)) or "0" end
    return (show(v, isprob, m))
  end)
end

-- Summe aus Produkten, zu lange Summen mit Punkten
local function summed(Y, m)
  local lim = tonumber(m.terms) or 6
  if #Y > lim then
    local Z = { table.unpack(Y, 1, lim - 2) }
    Z[#Z + 1] = "\\dots" Z[#Z + 1] = Y[#Y]
    Y = Z
  end
  return table.concat(Y, " + ")
end
function X.formula(q)
  return answer(q, function(j, m, w)
    local out = {}
    local function add(s, cut) out[#out + 1] = (#out > 0 and rel(cut) or "") .. s end
    if w.kind == "independent" then
      local yes, i, k = j:independent()
      if j.normal then return "\\varrho = " .. decimal(j.rho, 6, m.de) .. (yes and "" or " \\ne 0") end
      if yes then
        return "P(" .. j.a .. "=x,\\," .. j.b .. "=y) = P(" .. j.a .. "=x)\\cdot P(" .. j.b .. "=y) \\text{ " .. (m.de and "für alle" or "for all") .. " } x, y"
      end
      local a, b = amount(j.xs[i], m), amount(j.ys[k], m)
      local u, v = j:sum(1, i), j:sum(2, k)
      local s, c = prob(u * v, m)
      return "P(" .. j.a .. "=" .. a .. ",\\," .. j.b .. "=" .. b .. ") = " .. prob(j.P[i][k], m) .. " \\ne P(" .. j.a .. "=" .. a .. ")\\cdot P(" .. j.b .. "=" .. b .. ") = " ..
        prob(u, m, 8) .. " \\cdot " .. prob(v, m, 8) .. rel(c) .. s
    end
    local v, isprob = solve(j, w)
    add(title(w, m))
    local k = w.kind
    if k == "prob" then
      if w.C then
        if not (j.normal and w.value) then
          add("\\frac{P(" .. tex(w.a, m) .. ",\\," .. tex(w.c, m) .. ")}{P(" .. tex(w.c, m) .. ")}")
          local a, c1 = prob(j:prob(j:meet(w.A, w.C)), m)
          local b, c2 = prob(j:prob(w.C), m)
          add((m.format == "fraction" and "\\dfrac" or "\\frac") .. "{" .. a .. "}{" .. b .. "}", c1 or c2)
        end
      elseif not j.normal then
        local Y = {}
        for i, x in ipairs(j.xs) do for c, y in ipairs(j.ys) do
          if Q.value(j.P[i][c]) > 0 and w.A.holds(Q.value(x), Q.value(y)) then Y[#Y + 1] = (prob(j.P[i][c], m, 8)) end
        end end
        if #Y > 1 then add(summed(Y, m)) end
      end
    elseif not w.C and not j.normal and k == "mean" then
      local d = j:func(w.a)
      local alone = d.table
      local Y = {}
      for _, e in ipairs(alone) do if Q.value(e.xq) ~= 0 then Y[#Y + 1] = neg((amount(e.xq, m, 8))) .. " \\cdot " .. prob(e.p, m, 8) end end
      if #Y > 0 then add(summed(Y, m)) end
    elseif not w.C and k == "cov" and w.a ~= w.b then
local function side(t) t = tex(t, m) return t:match("^[%w_]+$") and t or "(" .. t .. ")" end
      add("E(" .. side(w.a) .. "\\cdot " .. side(w.b) .. ") - E(" .. tex(w.a, m) .. ")\\cdot E(" .. tex(w.b, m) .. ")")
      local a, c1 = amount(j:mean("(" .. w.a .. ")*(" .. w.b .. ")"), m)
      local b, c2 = amount(j:mean(w.a), m)
      local c, c3 = amount(j:mean(w.b), m)
      add(a .. " - " .. neg(b) .. " \\cdot " .. neg(c), c1 or c2 or c3)
    elseif not w.C and k == "corr" and v then
      add("\\frac{\\operatorname{Cov}(" .. tex(w.a, m) .. ",\\," .. tex(w.b, m) .. ")}{\\sigma(" .. tex(w.a, m) .. ")\\cdot\\sigma(" .. tex(w.b, m) .. ")}")
      local a, c1 = amount(j:cov(w.a, w.b), m)
      local x, y = j:var(w.a), j:var(w.b)
      add("\\frac{" .. a .. "}{\\sqrt{" .. amount(x, m) .. "}\\cdot\\sqrt{" .. amount(y, m) .. "}}", c1 or select(2, amount(x, m)) or select(2, amount(y, m)))
    elseif not w.C and k == "var" then
      local s = V.normalize(w.a):gsub("%s", "")
      local sg = s == j.a .. "+" .. j.b and "+" or s == j.a .. "-" .. j.b and "-"
      if sg then
        add("V(" .. j.a .. ") + V(" .. j.b .. ") " .. sg .. " 2\\operatorname{Cov}(" .. j.a .. ",\\," .. j.b .. ")")
        local a, c1 = amount(j:var(j.a), m)
        local b, c2 = amount(j:var(j.b), m)
        local c, c3 = amount(j:cov(), m)
        add(a .. " + " .. b .. " " .. sg .. " 2 \\cdot " .. neg(c), c1 or c2 or c3)
      else
        add("E((" .. tex(w.a, m) .. ")^2) - E(" .. tex(w.a, m) .. ")^2")
        if s:match("^%w+$") then out[#out] = " = E(" .. tex(w.a, m) .. "^2) - E(" .. tex(w.a, m) .. ")^2" end
        local a, c1 = amount(j:mean("(" .. w.a .. ")^2"), m)
        local b, c2 = amount(j:mean(w.a), m)
        if b:find("frac") or b:find("^%-") then b = "\\left(" .. b .. "\\right)" end
        add(a .. " - " .. b .. "^2", c1 or c2)
      end
    elseif k == "sd" then
      local a, c1 = amount(j:var(w.a, w.C), m)
      add("\\sqrt{V(" .. tex(w.a, m) .. (w.c and " \\mid " .. tex(w.c, m) or "") .. ")}")
      add("\\sqrt{" .. a .. "}", c1)
    end
    local s, cut = show(v, isprob, m)
    if v == nil then return table.concat(out) .. "\\text{ }" .. s end
    add(s, cut)
    return table.concat(out)
  end)
end
return X
