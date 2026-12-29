-- hhgym-stochastics-simulation.lua -- Bibliothek simulation: Zufallsversuche am Rechner
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Versuche in hhgym-stochastics-calc-simulation.lua; Diagramme wie in hhgym-stochastics-inference.lua. Jede
-- Simulation steht in compute.<name> und wird von Bild und Text (\stochSimValue) gemeinsam
-- benutzt: gleiche Optionen und gleicher Startwert liefern gleiche Zahlen.
-- q wie in hhgym-stochastics-distributions.lua, dazu arg = Pflichtargument.
local X = {}
local M = require("hhgym-stochastics")
local L = require("hhgym-stochastics-distributions")
local F = require("hhgym-stochastics-inference")
local K = require("hhgym-base")
local Q = require("hhgym-cas-rational")
local P = require("hhgym-stochastics-calc-probability")
local V = require("hhgym-cas-distributions")
local I = require("hhgym-cas-inference")
local S = require("hhgym-stochastics-calc-simulation")
local D = require("hhgym-base-draw")
local G = require("hhgym-base-plot")
local N = require("hhgym-cas-num")
local U, T = L.tools, F.tools
local warn = M.warn
local max, min, abs, floor, ceil, sqrt, inf = math.max, math.min, math.abs, math.floor, math.ceil, math.sqrt, math.huge
local sin, cos, pi = math.sin, math.cos, math.pi
local strip, trim, list, bool, fmt, decimal, num = K.stripbraces, K.trim, P.list, K.bool, K.fmt, M.decimal, G.num
local axis, ticks, plotter, color, percent, value = T.axis, T.ticks, T.plotter, T.color, T.percent, T.value

------------------------------------------------------------------------
-- 1. Optionen
------------------------------------------------------------------------
local known = D.set("trials;runs;seed;event;p;level;log;show;compare;classes;numbers;n;exact;columns;"
  .. "method;mu;sigma;known;steps;dimension;envelope;start;points;region;box;size;caption;needles;length;distance;"
  .. "lines;doors;open;switch;people;days;mark;experiment;car;choice;labels;names;legend;colors;format;digits;name;range;terms")
local function read(q)
  for _, k in ipairs { "opts", "spec", "arg", "expr" } do q[k] = M.clean(q[k]) end
  local m, rest = D.split(q.opts or "", known)
  local dist, other = {}, {}
  for _, it in ipairs(K.parse(rest).order) do
    local mine = U.own[it.k] or U.experiment[it.k] or it.k == "variable" or it.k == "domain"
    table.insert(mine and dist or other, it.raw)
  end
  m.dist, m.rest = table.concat(dist, ","), table.concat(other, ",")
  m.de = q.language ~= "en"
  m.digits = math.tointeger(tonumber(m.digits or q.digits))
  m.format = m.format or "decimal"
  m.notation = "index"
  m.fills = {}
  for i, c in ipairs(list(type(m.colors) == "string" and m.colors or nil)) do m.fills[i] = strip(c) end
  m.seed = value(m.seed, "seed") or 1
  return m
end
local function whole(m, k, default, lo, hi)
  if m[k] == nil or m[k] == true then return default end
  local x = value(m[k], k)
  if x ~= floor(x) or x < (lo or 1) or x > (hi or 1e6) then
    error(k .. "=" .. tostring(m[k]) .. " muss eine ganze Zahl von " .. (lo or 1) .. " bis " .. fmt(hi or 1e6, 0) .. " sein", 0)
  end
  return floor(x)
end
local function share(m, k, default)
  local x = value(m[k], k) or default
  if x and (x <= 0 or x >= 1) then error(k .. " muss zwischen 0 und 1 liegen", 0) end
  return x
end
local function interval(s, a, b)
  if type(s) ~= "string" then return a, b end
  local u, v = strip(s):match("^%s*(.-)%s*%.%.%s*(.-)%s*$")
  u, v = value(u, "range"), value(v, "range")
  if not u or not v or u >= v then error("Bereich '" .. s .. "' nicht lesbar ({a..b})", 0) end
  return u, v
end
-- Zufallsgroesse aus den Optionen oder die zuletzt angegebene
local function variable(q, m)
  local vars = U.read({ opts = m.dist, spec = q.spec, vars = q.vars, joints = q.joints, jointcurrent = q.jointcurrent, current = q.current, language = q.language, format = q.format })
  local d = vars[1] or error("keine Zufallsgroesse angegeben", 0)
  return d
end
local function model(q, m)
  local mo = P.model(m.dist ~= "" and m.dist or q.spec or "", { warn = warn, language = q.language })
  if not mo then error("kein Zufallsexperiment angegeben", 0) end
  return mo
end
local function count(x, m) return (decimal(x, 0, m.de)) end
local function real(x, m, d) return (decimal(x, m.digits or d or 4, m.de)) end
local function name(s) return "\\text{" .. s .. "}" end

------------------------------------------------------------------------
-- 2. Versuche; Ergebnis {hits=, trials=, estimate=, exact=, ...}
------------------------------------------------------------------------
local compute = {}
-- Ereignis mit Wahrscheinlichkeit p oder Mittelwert einer Zufallsgroesse
function compute.frequency(q, m)
  local n, runs = whole(m, "trials", 500, 1, 200000), whole(m, "runs", 1, 1, 50)
  local rng = N.rng(m.seed)
  local r = { trials = n, runs = {} }
  local draw
  if m.p then
    r.exact = share(m, "p")
    F.keepfraction(value(m.p, "p"))
  elseif type(m.event) == "string" and (m.dist ~= "" and not K.parse(m.dist).map.of and not K.parse(m.dist).map.gain
      and not K.parse(m.dist).map.variable and P.model(m.dist, { warn = function() end }) or m.dist == "" and q.last == "model") then
    local mo = model(q, m)
    if mo.kind ~= "tree" then error("event braucht ein mehrstufiges Experiment oder eine Zufallsgroesse", 0) end
    local E = mo:event(strip(m.event)) or error("Ereignis nicht lesbar", 0)
    local s = Q.new(0)
    for _, l in ipairs(mo.leaves) do
      if not l.P then error("die Wahrscheinlichkeiten sind keine Zahlen", 0) end
      if mo:holds(E, l) then s = s + l.P end
    end
    r.exact = Q.value(s)
    F.keepfraction(r.exact, s)
  else
    local d = variable(q, m)
    draw = V.sampler(d, rng)
    if type(m.event) == "string" then
      local E, err = V.event(strip(m.event), d, d.var_name)
      if not E then error(err, 0) end
      r.exact = Q.value(V.prob(d, E))
      draw = nil
    else
      r.mean, r.exact = true, d.mean
      r.sd = d.var and sqrt(d.var)
      if not d.mean then r.nomean = true end
    end
  end
  r.sd = r.sd or not r.mean and sqrt(r.exact * (1 - r.exact)) or nil
  for i = 1, runs do
    local s, Y = 0, {}
    for k = 1, n do
      if draw then s = s + draw() elseif rng.uniform() < r.exact then s = s + 1 end
      Y[k] = s / k
    end
    r.runs[i] = Y
    if i == 1 then r.hits, r.estimate = s, s / n end
  end
  return r
end
local function box(m)
  local b = type(m.box) == "string" and list(m.box) or {}
  local x1, x2 = interval(b[1], 0, 1)
  local y1, y2 = interval(b[2], 0, 1)
  return x1, y1, x2, y2
end
function compute.montecarlo(q, m)
  local n = whole(m, "points", 500, 1, 20000)
  local rng = N.rng(m.seed)
  local x1, y1, x2, y2 = box(m)
  local r = { trials = n, points = {}, hits = 0, box = { x1, y1, x2, y2 } }
  local inside
  if type(m.region) == "string" then
    local J = require("hhgym-base-inequalities")
    local B = J.new({ strip(m.region) }, r.box)
    if B.errors and #B.errors > 0 then error("region: " .. table.concat(B.errors, "; "), 0) end
    inside = function(x, y) return B:holds(1, x, y) end
    r.area = (x2 - x1) * (y2 - y1)
  else
    if m.box then error("box gehoert zu region", 0) end
    inside = function(x, y) return x * x + y * y <= 1 end
    r.circle, r.area, r.exact = true, 4, pi
  end
  for i = 1, n do
    local x, y = rng.uniform(x1, x2), rng.uniform(y1, y2)
    local h = inside(x, y)
    if h then r.hits = r.hits + 1 end
    r.points[i] = { x, y, h }
  end
  r.estimate = r.area * r.hits / n
  return r
end
function compute.buffon(q, m)
  local n = whole(m, "needles", 100, 1, 20000)
  local l, d = value(m.length, "length") or 1, value(m.distance, "distance") or 1
  if l <= 0 or d <= 0 then error("length und distance muessen positiv sein", 0) end
  if l > d then error("die Nadel darf hoechstens so lang sein wie der Abstand der Linien", 0) end
  local T, hits = S.buffon(n, l, d, N.rng(m.seed))
  return { trials = n, hits = hits, needles = T, l = l, d = d, probability = S.buffonprob(l, d),
    estimate = hits > 0 and 2 * l * n / (d * hits) or nil, exact = pi }
end
function compute.monty(q, m)
  local n, doors = whole(m, "trials", 500, 1, 200000), whole(m, "doors", 3, 3, 100)
  local open = whole(m, "open", 1, 1, doors - 2)
  local r = { trials = n, doors = doors, open = open }
  for i, sw in ipairs { true, false } do
    local W = S.monty(n, doors, open, sw, N.rng(m.seed + (sw and 0 or 7919)))
    local s, Y = 0, {}
    for k, w in ipairs(W) do if w then s = s + 1 end Y[k] = s / k end
    local a, b = S.montyprob(doors, open, sw)
    r[i] = { hits = s, Y = Y, exact = a / b, estimate = s / n, frac = Q.new(a, b) }
  end
  local u = bool(m.switch, true) and r[1] or r[2]
  r.hits, r.estimate, r.exact = u.hits, u.estimate, u.exact
  return r
end
function compute.birthday(q, m)
  local days, n = whole(m, "days", 365, 1, 100000), whole(m, "trials", 1000, 1, 100000)
  local people = whole(m, "people", 23, 1, 1000)
  local rng, h = N.rng(m.seed), 0
  for _ = 1, n do if S.birthdaytrial(people, days, rng) then h = h + 1 end end
  return { trials = n, hits = h, estimate = h / n, exact = S.birthday(people, days), people = people, days = days }
end
function compute.collector(q, m)
  local n, t = whole(m, "n", 6, 1, 200), whole(m, "trials", 500, 1, 20000)
  local rng, Z = N.rng(m.seed), {}
  for i = 1, t do Z[i] = S.collector(n, rng) end
  return { trials = t, n = n, values = Z, estimate = (S.stats(Z)), exact = S.collectormean(n) }
end
function compute.confidence(q, m)
  local n, runs = whole(m, "n", 100, 2, 100000), whole(m, "runs", 20, 1, 500)
  local rng, lv = N.rng(m.seed), share(m, "level", 0.95)
  local r = { trials = runs, hits = 0, n = n, level = lv, exact = lv, I = {} }
  local mu = value(m.mu, "mu")
  if mu then
    local sg = value(m.sigma, "sigma") or error("sigma fehlt", 0)
    r.truth, r.mean = mu, true
    for i = 1, runs do
      local Y = {}
      for k = 1, n do Y[k] = rng.normal(mu, sg) end
      local a, s = S.stats(Y)
      r.I[i] = I.confidence(bool(m.known, false) and { n = n, mean = a, sigma = sg, level = lv } or { n = n, mean = a, sd = s, level = lv })
    end
  else
    r.truth = share(m, "p", 0.5)
    for i = 1, runs do r.I[i] = I.confidence { n = n, k = S.binomial(n, r.truth, rng), level = lv, method = m.method } end
  end
  for _, c in ipairs(r.I) do
    c.miss = r.truth < c.lo or r.truth > c.hi
    if not c.miss then r.hits = r.hits + 1 end
  end
  r.estimate = r.hits / runs
  return r
end

------------------------------------------------------------------------
-- 3. Diagramme
------------------------------------------------------------------------
-- hoechstens etwa 500 Stuetzstellen, am Anfang alle
local function thin(Y, log)
  local n, C, last = #Y, {}, 0
  for k = 1, n do
    local step = log and k * 0.012 or n / 450
    if k <= 40 or k == n or k - last >= step then C[#C + 1] = { k, Y[k] } last = k end
  end
  return C
end
local function trialaxis(m, n, a, b, xlabel, ylabel, pc)
  local opt = { "stoch axis", "xmax=" .. num(n * (bool(m.log, false) and 1.3 or 1.03)), "ymin=" .. num(a), "ymax=" .. num(b), "clip mode=global" }
  if bool(m.log, false) then
    local X, E = {}, {}
    for e = 0, floor(math.log(n, 10) + 1e-9) do X[#X + 1] = num(10 ^ e) E[#E + 1] = "{$" .. count(10 ^ e, m) .. "$}" end
    opt[#opt + 1] = "xmode=log, log basis x=10, xmin=1, minor x tick num=0, xtick={" .. table.concat(X, ",") .. "}, xticklabels={" .. table.concat(E, ",") .. "}"
  else
    opt[#opt + 1] = "xmin=0"
    ticks(opt, m, "x", 0, n, 6)
  end
  ticks(opt, m, "y", a, b, 6, pc)
  opt[#opt + 1] = "xlabel={$" .. xlabel .. "$}, ylabel={$" .. ylabel .. "$}"
  return opt
end
local function hline(A, n, y, st, text, m)
  A[#A + 1] = "\\draw[" .. st .. "] (axis cs:" .. (bool(m.log, false) and 1 or 0) .. "," .. num(y) .. ") -- (axis cs:" .. num(n) .. "," .. num(y) .. ")" .. (text and " node[stoch truth label] {$" .. text .. "$}" or "") .. ";"
end
function X.draw_largenumbers(q, m, o)
  local r = compute.frequency(q, m)
  local n = r.trials
  local a, b
  if m.range then a, b = interval(m.range)
  else
    a, b = r.exact or inf, r.exact or -inf
    for _, Y in ipairs(r.runs) do for k = min(n, max(4, n // 60)), n do a, b = min(a, Y[k]), max(b, Y[k]) end end
    local w = max(b - a, 1e-3 * max(1, abs(b)))
    a, b = a - 0.25 * w, b + 0.25 * w
    if not r.mean then a, b = max(0, a), min(1, b) end
  end
  local A, add = plotter(m)
  if m.level and r.sd then
    local z = I.z(share(m, "level", 0.95))
    for _, e in ipairs { 1, -1 } do
      local C = {}
      for i = 0, 160 do local k = 1 + (n - 1) * (i / 160) ^ 3 C[#C + 1] = { k, r.exact + e * z * r.sd / sqrt(k) } end
      add("stoch bound curve", "coordinates {" .. U.coords(C) .. "}")
    end
  end
  for i, Y in ipairs(r.runs) do
    add("stoch run, " .. T.color(m, i), "coordinates {" .. U.coords(thin(Y, bool(m.log, false))) .. "}")
  end
  if r.exact then hline(A, n, r.exact, "stoch true line", nil, m) end
  local opt = trialaxis(m, n, a, b, "n", r.mean and "\\overline{x}_n" or "h_n", percent(m) and not r.mean)
  if r.exact and bool(m.labels, true) then
    local t = r.mean and "\\mu=" .. real(r.exact, m) or "p=" .. (percent(m) and real(r.exact * 100, m, 2) .. "\\stochpercent" or T.ptext(r.exact, m))
    A[#A + 1] = "\\node[stoch truth label] at (axis cs:" .. num(n) .. "," .. num(r.exact) .. ") {$" .. t .. "$};"
  end
  axis(o, opt, A, m)
end
function X.draw_monty(q, m, o)
  local r = compute.monty(q, m)
  local A, add = plotter(m)
  local tx = m.de and { "wechseln", "bleiben" } or { "switch", "stay" }
  for i = 1, 2 do
    add("stoch run, " .. color(m, i), "coordinates {" .. U.coords(thin(r[i].Y, bool(m.log, false))) .. "}", tx[i])
    hline(A, r.trials, r[i].exact, "stoch true line", nil, m)
    if bool(m.labels, true) then
      A[#A + 1] = "\\node[stoch truth label] at (axis cs:" .. num(r.trials) .. "," .. num(r[i].exact) .. ") {$" .. (M.number(r[i].frac, { format = "fraction", de = m.de })) .. "$};"
    end
  end
  local a, b = interval(m.range, 0, 1)
  axis(o, trialaxis(m, r.trials, a, b, "n", "h_n", percent(m)), A, m)
end

-- Haeufigkeiten der gezogenen Werte neben der Verteilung
local function classes(m, a, b, sd, n)
  if m.classes and not tostring(m.classes):find("%.%.") then
    local c = whole(m, "classes", 10, 1, 500)
    return a, (b - a) / c, c
  end
  local w = U.nice(3.5 * sd / n ^ (1 / 3), 1)
  a = floor(a / w) * w
  return a, w, max(1, ceil((b - a) / w - 1e-9))
end
function X.draw_simulate(q, m, o)
  local d = variable(q, m)
  local n = whole(m, "trials", 100, 1, 200000)
  local draw = V.sampler(d, N.rng(m.seed))
  local C, Z = {}, {}
  for i = 1, n do local x = draw() Z[i] = x C[x] = (C[x] or 0) + 1 end
  local total = m.show == "absolute"
  if m.show and not total and m.show ~= "relative" then error("show=" .. m.show .. " unbekannt (relative, absolute)", 0) end
  local f = total and 1 or 1 / n
  local a, b = d:range()
  local A, add = plotter(m)
  local top = 0
  local sim, th = m.de and "simuliert" or "simulated", m.de and "erwartet" or "expected"
  local opt = { "stoch axis", "ymin=0" }
  local cmp = bool(m.compare, true)
  if d.discrete then
    if not d.points then for x in pairs(C) do a, b = min(a, x), max(b, x) end end
    if m.range then a, b = interval(m.range) end
    local V1 = U.support(d, a, b)
    local gap = inf
    for i = 2, #V1 do gap = min(gap, V1[i] - V1[i - 1]) end
    if gap == inf then gap = 1 end
    local B, E = {}, {}
    for _, x in ipairs(V1) do
      local y = (C[x] or 0) * f
      if y > 0 then B[#B + 1] = { x, y } end
      E[#E + 1] = { x, d:f(x) * n * f }
      top = max(top, y, E[#E][2])
    end
    add("stoch bar, ybar, bar shift=0pt, bar width=" .. num(gap * 0.8) .. ", area legend, fill=" .. color(m, 1), "coordinates {" .. U.coords(B) .. "}", sim)
    if cmp then add(#E > 45 and "stoch curve, black" or "stoch expected", "coordinates {" .. U.coords(E) .. "}", th) end
    if bool(m.numbers, false) then
      for _, e in ipairs(B) do A[#A + 1] = "\\node[stoch number] at (axis cs:" .. num(e[1]) .. "," .. num(e[2]) .. ") {$" .. (total and count(e[2], m) or percent(m) and real(100 * e[2], m, 1) or real(e[2], m, 3)) .. "$};" end
    end
    a, b = a - 0.7 * gap, b + 0.7 * gap
    ticks(opt, m, "x", a, b, b - a <= 16 and max(1, floor(b - a)) or 8)
  else
    if m.range then a, b = interval(m.range) end
    local x0, w, c = classes(m, a, b, d.var and d.var < inf and sqrt(d.var) or (d:quantile(0.75) - d:quantile(0.25)) / 1.35, n)
    local H, B = {}, {}
    for _, x in ipairs(Z) do local i = floor((x - x0) / w) if i >= 0 and i < c then H[i] = (H[i] or 0) + 1 end end
    f = total and 1 or 1 / (n * w)
    for i = 0, c - 1 do B[#B + 1] = { x0 + (i + 0.5) * w, (H[i] or 0) * f } top = max(top, B[#B][2]) end
    add("stoch bar, ybar, bar shift=0pt, bar width=" .. num(w) .. ", area legend, fill=" .. color(m, 1), "coordinates {" .. U.coords(B) .. "}", sim)
    a, b = x0, x0 + c * w
    if cmp then
      local E = {}
      for i = 0, 200 do
        local x = a + (b - a) * i / 200
        local y = d:f(x) * n * w * f
        if y == y and y < inf then E[#E + 1] = { x, y } if i > 0 and i < 200 then top = max(top, min(y, 3 * top)) end end
      end
      add("stoch curve, black", "coordinates {" .. U.coords(E) .. "}", th)
    end
    ticks(opt, m, "x", a, b, 8)
  end
  opt[#opt + 1] = "xmin=" .. num(a) .. ", xmax=" .. num(b) .. ", ymax=" .. num(1.15 * top)
  ticks(opt, m, "y", 0, top * 1.1, 5, percent(m) and not total)
  opt[#opt + 1] = "xlabel={$" .. (d.discrete and "k" or "x") .. "$}, ylabel={$" .. (total and "H" or d.discrete and "h" or "h/\\Delta x") .. "$}"
  axis(o, opt, A, m)
end

-- Mittelwerte von n Werten und die Glockenkurve
function X.draw_centrallimit(q, m, o)
  local d = variable(q, m)
  if not d.mean or not d.var or d.var <= 0 or d.var == inf then error("der Grenzwertsatz braucht Erwartungswert und Streuung", 0) end
  local Ns = type(m.n) == "string" and list(m.n) or { "1", "2", "5", "30" }
  local t = whole(m, "trials", 2000, 1, 200000)
  local show = m.show or "mean"
  if show ~= "mean" and show ~= "sum" and show ~= "standardized" then error("show=" .. show .. " unbekannt (mean, sum, standardized)", 0) end
  local rng = N.rng(m.seed)
  local draw = V.sampler(d, rng)
  local mu, sd = d.mean, sqrt(d.var)
  local c = whole(m, "columns", min(2, #Ns), 1, 10)
  local w, h = 13.6 / c, 3.7
  local rest = K.parse(m.rest).map
  local function cm(s, x) local v, u = tostring(s or ""):match("^([%d.]+)(%a+)$") return v and tonumber(v) * ({ cm = 1, mm = 0.1, ["in"] = 2.54, pt = 0.03515 })[u] or x end
  w, h = cm(rest.width, w), cm(rest.height, 3.7)
  local V1, W1
  if d.discrete then
    V1, W1 = {}, {}
    local a, b = d.lo, d.hi
    if not d.points then a, b = max(a, d:quantile(1e-9)), min(b, d:quantile(1 - 1e-9)) end
    for i, x in ipairs(U.support(d, a, b)) do V1[i], W1[i] = x, d:f(x) end
  end
  local ex = bool(m.exact, false)
  if ex and not d.discrete then error("exact braucht eine diskrete Zufallsgroesse", 0) end
  for i, s in ipairs(Ns) do
    local n = value(s, "n")
    if n < 1 or n ~= floor(n) or n > 1000 or n * t > 5e6 then error("n=" .. s .. ": natuerliche Zahl, n mal trials hoechstens 5000000", 0) end
    n = floor(n)
    -- Umrechnung der Summe auf die gezeigte Groesse
    local k, z = 1, 0
    if show == "mean" then k = 1 / n elseif show == "standardized" then k = 1 / (sd * sqrt(n)) z = -n * mu * k end
    local m0, s0 = n * mu * k + z, sd * sqrt(n) * k
    local a, b = m0 - 3.6 * s0, m0 + 3.6 * s0
    if show == "mean" then a, b = d:range() end
    if m.range then a, b = interval(m.range) end
    local step = d.discrete and inf or 0
    if V1 then
      for j = 2, #V1 do step = min(step, V1[j] - V1[j - 1]) end
      -- Werte auf einem Gitter?
      for j = 2, #V1 do local g = (V1[j] - V1[1]) / step if abs(g - floor(g + 0.5)) > 1e-6 then step = 0 end end
      if step == inf then step = 0 end
    end
    if step > 0 then a, b = a - step * k / 2, b + step * k / 2 end
    -- Klassen: Gitterpunkte, bei feinem Gitter mehrere zusammen
    local cw, x0
    if step > 0 then
      local g = step * k
      local per = max(1, floor(3.5 * s0 / t ^ (1 / 3) / g))
      if ex then per = 1 end
      cw, x0 = g * per, n * V1[1] * k + z - g / 2
    else cw = U.nice(3.5 * s0 / t ^ (1 / 3), 1) x0 = floor(a / cw) * cw end
    local H, top = {}, 0
    if ex then
      for _, e in ipairs(S.sumdist(V1, W1, n)) do
        local j = floor((e[1] * k + z - x0) / cw)
        H[j] = (H[j] or 0) + e[2]
      end
    else
      for _ = 1, t do
        local y = 0
        for _ = 1, n do y = y + draw() end
        local j = floor((y * k + z - x0) / cw + 1e-9)
        H[j] = (H[j] or 0) + 1 / t
      end
    end
    local B, E = {}, {}
    for j = floor((a - x0) / cw), ceil((b - x0) / cw) do
      local y = (H[j] or 0) / cw
      if y > 0 then B[#B + 1] = { x0 + (j + 0.5) * cw, y } top = max(top, y) end
    end
    local g = 1 / (s0 * sqrt(2 * pi))
    if bool(m.compare, true) then
      top = max(top, g)
      for j = 0, 160 do local x = a + (b - a) * j / 160 E[#E + 1] = { x, g * math.exp(-((x - m0) / s0) ^ 2 / 2) } end
    end
    local A, add = plotter(m)
    add("stoch bar, ybar, bar shift=0pt, bar width=" .. num(cw) .. ", fill=" .. color(m, 1), "coordinates {" .. U.coords(B) .. "}")
    if #E > 0 then add("stoch curve, " .. color(m, 2), "coordinates {" .. U.coords(E) .. "}") end
    local opt = { "stoch axis", "scale only axis", "axis y line=none", "at={(" .. fmt(((i - 1) % c) * w, 3) .. "cm," .. fmt(-((i - 1) // c) * h, 3) .. "cm)}",
      "xmin=" .. num(a), "xmax=" .. num(b), "ymin=0", "ymax=" .. num(1.12 * top) }
    ticks(opt, m, "x", a, b, 6)
    opt[#opt + 1] = "width=" .. fmt(w - 0.7, 3) .. "cm, height=" .. fmt(h - 0.9, 3) .. "cm"
    local keep = m.rest
    m.rest = keep:gsub("width%s*=[^,]*,?", ""):gsub("height%s*=[^,]*,?", "")
    axis(o, opt, A, m)
    m.rest = keep
    o:emit("\\node[stoch caption, anchor=north west] at ([shift={(2pt,0)}]current axis.north west) {$n=" .. n .. "$};")
  end
end

function X.draw_confidences(q, m, o)
  local r = compute.confidence(q, m)
  local n = r.trials
  local a, b = r.truth, r.truth
  for _, c in ipairs(r.I) do a, b = min(a, c.lo), max(b, c.hi) end
  local w = b - a
  a, b = a - 0.05 * w, b + 0.05 * w
  if m.range then a, b = interval(m.range) end
  local A = {}
  for i, c in ipairs(r.I) do
    local y, cl = n + 1 - i, color(m, c.miss and 2 or 1)
    A[#A + 1] = "\\draw[stoch interval run, draw=" .. cl .. "] (axis cs:" .. num(c.lo) .. "," .. y .. ") -- (axis cs:" .. num(c.hi) .. "," .. y .. ");"
    A[#A + 1] = "\\fill[" .. cl .. "] (axis cs:" .. num(c.center) .. "," .. y .. ") circle[radius=1pt];"
  end
  local sy = r.mean and "\\mu" or "p"
  A[#A + 1] = "\\draw[stoch true line] (axis cs:" .. num(r.truth) .. ",0.3) -- (axis cs:" .. num(r.truth) .. "," .. num(n + 0.9) .. ") node[stoch line label] {$" .. sy .. "=" .. T.ptext(r.truth, m) .. "$};"
  local opt = { "stoch axis", "axis y line=none", "height=" .. fmt(min(16, 2 + 0.17 * n), 2) .. "cm", "xmin=" .. num(a), "xmax=" .. num(b), "ymin=0.3", "ymax=" .. num(n + 1) }
  ticks(opt, m, "x", a, b, 8)
  opt[#opt + 1] = "xlabel={$" .. sy .. "$}"
  if bool(m.caption, true) then
    local h = r.hits
    local t = m.de and h .. " von " .. n .. " Intervallen enthalten $" .. sy .. "$" or h .. " of " .. n .. " intervals contain $" .. sy .. "$"
    opt[#opt + 1] = "title={" .. t .. "}, title style={stoch caption, yshift=8pt}"
  end
  axis(o, opt, A, m)
end

function X.draw_walk(q, m, o)
  local n, runs, dim = whole(m, "steps", 50, 1, 10000), whole(m, "runs", 1, 1, 100), whole(m, "dimension", 1, 1, 2)
  local p, s0 = share(m, "p", 0.5), dim == 1 and value(m.start, "start") or 0
  local rng = N.rng(m.seed)
  if n * runs > 60000 then error("steps mal runs darf hoechstens 60000 sein", 0) end
  local A, add = plotter(m)
  local x1, x2, y1, y2 = 0, 0, 0, 0
  local W = {}
  for i = 1, runs do
    W[i] = S.walk(n, rng, p, dim)
    for _, e in ipairs(W[i]) do x1, x2, y1, y2 = min(x1, e[1]), max(x2, e[1]), min(y1, e[2]), max(y2, e[2]) end
  end
  if dim == 2 then
    for i, w in ipairs(W) do
      add("stoch walk, " .. color(m, i), "coordinates {" .. U.coords(w) .. "}")
      local e = w[#w]
      A[#A + 1] = "\\fill[stoch walk end, " .. color(m, i) .. "] (axis cs:" .. e[1] .. "," .. e[2] .. ") circle[radius=2pt];"
    end
    A[#A + 1] = "\\fill[stoch walk start] (axis cs:0,0) circle[radius=2pt];"
    local opt = { "stoch axis", "axis lines=box", "axis line style={-}", "axis equal image", "height=8cm", "xmin=" .. x1 - 1, "xmax=" .. x2 + 1, "ymin=" .. y1 - 1, "ymax=" .. y2 + 1 }
    ticks(opt, m, "x", x1 - 1, x2 + 1, 6) ticks(opt, m, "y", y1 - 1, y2 + 1, 6)
    axis(o, opt, A, m)
    return
  end
  if bool(m.envelope, false) then
    for _, e in ipairs { 1, -1 } do
      local C = {}
      for i = 0, 100 do local k = n * (i / 100) ^ 2 C[#C + 1] = { k, s0 + (2 * p - 1) * k + e * 2 * sqrt(p * (1 - p) * k) } end
      add("stoch bound curve", "coordinates {" .. U.coords(C) .. "}")
    end
    x2 = max(x2, (2 * p - 1) * n + 2 * sqrt(p * (1 - p) * n)) x1 = min(x1, (2 * p - 1) * n - 2 * sqrt(p * (1 - p) * n))
  end
  for i, w in ipairs(W) do
    local C = {}
    for k, e in ipairs(w) do C[k] = { k - 1, s0 + e[1] } end
    add("stoch walk, " .. color(m, i), "coordinates {" .. U.coords(C) .. "}")
  end
  local a, b = s0 + floor(x1) - 1, s0 + ceil(x2) + 1
  if m.range then a, b = interval(m.range) end
  local opt = { "stoch axis", "xmin=0", "xmax=" .. num(n * 1.04), "ymin=" .. num(a), "ymax=" .. num(b) }
  table.insert(A, 1, "\\draw[stoch level line] (axis cs:0," .. num(s0) .. ") -- (axis cs:" .. num(n) .. "," .. num(s0) .. ");")
  ticks(opt, m, "x", 0, n, 6) ticks(opt, m, "y", a, b, min(8, b - a))
  opt[#opt + 1] = "xlabel={$n$}, ylabel={$S_n$}"
  axis(o, opt, A, m)
end

function X.draw_birthday(q, m, o)
  local days, last = whole(m, "days", 365, 1, 100000), 60
  local a = 1
  if m.range then a, last = interval(m.range) else last = max(4, ceil(sqrt(days) * 3.1)) end
  a, last = max(1, floor(a)), min(floor(last), 2000)
  local A, add = plotter(m)
  local E, Z = {}, {}
  for k = a, last do E[#E + 1] = { k, S.birthday(k, days) } end
  add("stoch curve, " .. color(m, 1), "coordinates {" .. U.coords(E) .. "}", m.de and "berechnet" or "calculated")
  if m.trials then
    local t = whole(m, "trials", 1000, 1, 100000)
    local rng, st = N.rng(m.seed), max(1, floor((last - a) / 30))
    for k = a, last, st do
      local h = 0
      for _ = 1, t do if S.birthdaytrial(k, days, rng) then h = h + 1 end end
      Z[#Z + 1] = { k, h / t }
    end
    add("stoch simulated points, " .. color(m, 2), "coordinates {" .. U.coords(Z) .. "}", m.de and "simuliert" or "simulated")
  end
  for _, s in ipairs(list(type(m.mark) == "string" and m.mark or m.mark ~= false and tostring((function() local k = 1 while S.birthday(k, days) < 0.5 do k = k + 1 end return k end)()))) do
    local k = value(s, "mark")
    if k >= a and k <= last then
      local y = S.birthday(floor(k), days)
      A[#A + 1] = "\\draw[stoch guide] (axis cs:" .. num(k) .. ",0) -- (axis cs:" .. num(k) .. "," .. num(y) .. ") -- (axis cs:" .. num(a) .. "," .. num(y) .. ");"
      A[#A + 1] = "\\node[stoch value, anchor=south east] at (axis cs:" .. num(k) .. "," .. num(y) .. ") {$P(" .. count(k, m) .. ")\\approx " .. (percent(m) and real(100 * y, m, 1) .. "\\stochpercent" or real(y, m, 3)) .. "$};"
    end
  end
  local opt = { "stoch axis", "xmin=" .. num(a), "xmax=" .. num(last + 1), "ymin=0", "ymax=1.05" }
  ticks(opt, m, "x", a, last, 8) ticks(opt, m, "y", 0, 1, 5, percent(m))
  opt[#opt + 1] = "xlabel={$k$}, ylabel={$P$}"
  if not m.legend and #Z == 0 then m.legend = "false" for i, s in ipairs(A) do if s:find("addlegendentry") then A[i] = "" end end end
  axis(o, opt, A, m)
end

function X.draw_collector(q, m, o)
  local r = compute.collector(q, m)
  local last = ceil(r.exact + 4 * sqrt(S.collectorvar(r.n)))
  local a, b = r.n, max(last, r.n + 1)
  if m.range then a, b = interval(m.range) end
  local per = max(1, floor((b - a) / 45))                -- bei vielen Bildern mehrere Werte je Saeule
  local C, top, B, E = {}, 0, {}, {}
  for _, k in ipairs(r.values) do local j = floor((k - a) / per) C[j] = (C[j] or 0) + 1 / r.trials / per end
  for j = 0, floor((b - a) / per) do if C[j] then B[#B + 1] = { a + j * per + (per - 1) / 2, C[j] } top = max(top, C[j]) end end
  local Y = S.collectordist(r.n, ceil(b))
  for k = max(1, floor(a)), floor(b) do E[#E + 1] = { k, Y[k] } top = max(top, Y[k]) end
  local A, add = plotter(m)
  add("stoch bar, ybar, bar shift=0pt, bar width=" .. num(per * 0.85) .. ", area legend, fill=" .. color(m, 1), "coordinates {" .. U.coords(B) .. "}", m.de and "simuliert" or "simulated")
  if bool(m.compare, true) then add("stoch curve, black", "coordinates {" .. U.coords(E) .. "}", m.de and "berechnet" or "calculated") end
  A[#A + 1] = "\\draw[stoch true line] (axis cs:" .. num(r.exact) .. ",0) -- (axis cs:" .. num(r.exact) .. "," .. num(1.08 * top) .. ") node[stoch line label] {$\\mu=" .. real(r.exact, m, 2) .. "$};"
  local opt = { "stoch axis", "xmin=" .. num(a - 1), "xmax=" .. num(b + 1), "ymin=0", "ymax=" .. num(1.2 * top) }
  ticks(opt, m, "x", a, b, 8) ticks(opt, m, "y", 0, top * 1.1, 5, percent(m))
  opt[#opt + 1] = "xlabel={$k$}, ylabel={$P(X=k)$}"
  axis(o, opt, A, m)
end

------------------------------------------------------------------------
-- 4. Freie Bilder
------------------------------------------------------------------------
local free = { montecarlo = true, buffon = true, doors = true }
local function caption(o, m, x, y, s) if bool(m.caption, true) then o:node("stoch caption, below", { x, y }, "$" .. s .. "$") end end
local function counted(r, m) return "\\frac{" .. count(r.hits, m) .. "}{" .. count(r.trials, m) .. "}" end
function X.draw_montecarlo(q, m, o)
  local r = compute.montecarlo(q, m)
  local x1, y1, x2, y2 = table.unpack(r.box)
  local w = value(m.size, "size") or 5
  local s = w / (x2 - x1)
  local h = (y2 - y1) * s
  if h > 2 * w or h < w / 4 then h = w end               -- ungleiche Einheiten
  local sy = h / (y2 - y1)
  local rad = max(0.02, min(0.05, 0.8 * w / sqrt(r.trials) / 5))
  for i = 1, 2 do
    local L1 = {}
    for _, e in ipairs(r.points) do
      if (i == 1) == e[3] then L1[#L1 + 1] = "(" .. fmt((e[1] - x1) * s, 3) .. "," .. fmt((e[2] - y1) * sy, 3) .. ") circle[radius=" .. fmt(rad, 3) .. "]" end
    end
    for j = 1, #L1, 40 do o:emit("\\fill[stoch random point, " .. color(m, i) .. "] " .. table.concat(L1, " ", j, min(#L1, j + 39)) .. ";") end
  end
  o:rect("stoch random frame", 0, 0, w, h)
  if r.circle then o:emit("\\draw[stoch random border] (" .. fmt(w, 4) .. ",0) arc[start angle=0, end angle=90, radius=" .. fmt(w, 4) .. "];")
  else
    for _, e in ipairs { { x1, 0, "north west" }, { x2, w, "north east" } } do o:node("stoch random label, anchor=" .. e[3], { e[2], -0.02 }, "$" .. real(e[1], m, 3) .. "$") end
    for _, e in ipairs { { y1, 0, "south east" }, { y2, h, "north east" } } do o:node("stoch random label, anchor=" .. e[3], { -0.02, e[2] }, "$" .. real(e[1], m, 3) .. "$") end
  end
  o:coordinate(o.name .. "-sw", { 0, 0 }) o:coordinate(o.name .. "-ne", { w, h })
  local f = r.circle and "\\pi\\approx 4\\cdot" .. counted(r, m) or "A\\approx " .. (abs(r.area - 1) > 1e-9 and real(r.area, m) .. "\\cdot" or "") .. counted(r, m)
  caption(o, m, w / 2, r.circle and 0 or -0.3, f .. "\\approx " .. real(r.estimate, m))
end
function X.draw_buffon(q, m, o)
  local r = compute.buffon(q, m)
  local w, k = value(m.size, "size") or 7, whole(m, "lines", 6, 2, 50)
  local s = 0.7 * w / ((k - 1) * r.d)                    -- cm je Laengeneinheit
  local rng = N.rng(m.seed + 104729)
  for i = 0, k - 1 do o:line("stoch buffon line", { -0.2, i * r.d * s }, { w + 0.2, i * r.d * s }) end
  for _, hit in ipairs { false, true } do
    for _, e in ipairs(r.needles) do
      local row, x = rng.int(0, k - 2), rng.uniform(0, w)
      if e.hit == hit then
        local u, v = r.l / 2 * s * cos(e[2]), r.l / 2 * s * sin(e[2])
        local y = (row * r.d + e[1]) * s
        o:line("stoch needle, draw=" .. color(m, hit and 2 or 1), { x - u, y - v }, { x + u, y + v })
      end
    end
  end
  local f = "\\pi\\approx\\frac{2\\,l\\,n}{d\\,k}"
  if r.estimate then
    f = f .. "=\\frac{2\\cdot" .. real(r.l, m) .. "\\cdot" .. count(r.trials, m) .. "}{" .. real(r.d, m) .. "\\cdot" .. count(r.hits, m) .. "}\\approx " .. real(r.estimate, m)
  end
  caption(o, m, w / 2, -r.l / 2 * s - 0.05, f)
end
-- Ziegenproblem: Tueren
function X.draw_doors(q, m, o)
  local n = whole(m, "doors", 3, 2, 20)
  local open = {}
  for _, s in ipairs(list(type(m.open) == "string" and m.open or nil)) do open[value(s, "open")] = true end
  local car, choice = whole(m, "car", nil, 1, n), whole(m, "choice", nil, 1, n)
  local names = type(m.names) == "string" and list(m.names) or (m.de and { "Auto", "Ziege" } or { "car", "goat" })
  local all = bool(m.exact, false)
  for i = 1, n do
    local x = (i - 1) * 1.6
    local isopen = open[i] or m.open == true
    if isopen then
      o:rect("stoch door inside", x - 0.55, 0, x + 0.55, 2)
      o:emit("\\path[stoch door, fill=" .. color(m, 1) .. "!45] " .. o:co { x - 0.55, 0 } .. " -- " .. o:co { x - 0.9, -0.22 } .. " -- " .. o:co { x - 0.9, 1.78 } .. " -- " .. o:co { x - 0.55, 2 } .. " -- cycle;")
      o:node("stoch door content", { x, 0.9 }, car == i and names[1] or names[2] or "")
    else
      o:rect("stoch door, fill=" .. color(m, 1) .. "!45", x - 0.55, 0, x + 0.55, 2)
      o:emit("\\fill[stoch door knob] " .. o:co { x + 0.4, 0.95 } .. " circle[radius=0.05];")
      o:node("stoch door number", { x, 1.35 }, tostring(i))
    end
    if choice == i then o:rect("stoch door choice", x - 0.65, -0.1, x + 0.65, 2.1) end
    o:coordinate(o.name .. "-" .. i, { x, 1 })
  end
end

function X.run(q)
  D.movable(q, warn)
  local o = D.output("stoch")
  local ok, why = pcall(function()
    local m = read(q)
    o.name = type(m.name) == "string" and m.name or "stoch"
    if free[q.cmd] then o:emit("\\begin{scope}[" .. m.rest .. "]") end
    X["draw_" .. q.cmd](q, m, o)
    if free[q.cmd] then o:emit("\\end{scope}") end
  end)
  if not ok then
    warn(tostring(why))
    o = D.output("stoch")
    o:emit("\\node[red] at (0,0) {??};")
  end
  o:write(q)
end

------------------------------------------------------------------------
-- 5. Werte im Text
------------------------------------------------------------------------
-- \stochSimValue[experiment=montecarlo, points=500]{estimate}
function X.value(q)
  local ok, s = pcall(function()
    local m = read(q)
    local f = compute[m.experiment or "frequency"] or error("experiment=" .. tostring(m.experiment) .. " unbekannt (frequency, montecarlo, buffon, monty, birthday, collector, confidence)", 0)
    if m.rest ~= "" then warn("unbekannte Option: " .. m.rest) end
    local r, w = f(q, m), trim(strip(q.expr))
    local v = ({ estimate = "estimate", exact = "exact", hits = "hits", trials = "trials", error = "error" })[w] or error("\\stochSimValue: '" .. w .. "' unbekannt (estimate, exact, hits, trials, error)", 0)
    if v == "error" then r.error = r.estimate and r.exact and abs(r.estimate - r.exact) end
    local x = r[v]
    if not x then error("\\stochSimValue: " .. w .. " gibt es hier nicht", 0) end
    if q.raw then return string.format("%.15g", x) end
    if v == "trials" then return count(x, m) end
    if v == "hits" and x == floor(x) then return count(x, m) end
    if percent(m) then return real(100 * x, m, 2) .. "\\stochpercent " end
    return real(x, m)
  end)
  if not ok then warn(tostring(s)) return q.raw and "0" or "\\text{??}" end
  return s
end
-- \stochSample[..]{20}: gezogene Werte oder Ergebnisse
function X.sample(q)
  local ok, s = pcall(function()
    local m = read(q)
    local n = value(strip(q.expr), "Anzahl") or 10
    if n < 1 or n ~= floor(n) or n > 5000 then error("\\stochSample: Anzahl von 1 bis 5000", 0) end
    local map = K.parse(m.dist).map
    local isvar = map.variable or map.of or map.gain
    for k in pairs(map) do if U.own[k] then isvar = true end end
    local rng, Y = N.rng(m.seed), {}
    if isvar or m.dist == "" and q.last ~= "model" then
      local d = variable(q, m)
      local draw = V.sampler(d, rng)
      for i = 1, n do Y[i] = real(draw(), m, d.discrete and 4 or 2) end
    else
      local mo = model(q, m)
      if mo.kind ~= "tree" then error("\\stochSample braucht ein mehrstufiges Experiment oder eine Zufallsgroesse", 0) end
      for i = 1, n do
        local u, hit = rng.uniform(), mo.leaves[#mo.leaves]
        for _, l in ipairs(mo.leaves) do u = u - Q.value(l.P) if u < 0 then hit = l break end end
        local short = true
        for _, x in ipairs(hit.path) do if not x:match("^%a$") then short = false end end
        Y[i] = (short or #hit.path == 1) and table.concat(hit.path) or "(" .. table.concat(hit.path, m.de and ";" or ",") .. ")"
      end
    end
    return table.concat(Y, m.de and ";\\allowbreak\\ " or ",\\allowbreak\\ ")
  end)
  if not ok then warn(tostring(s)) return "\\text{??}" end
  return s
end
return X
