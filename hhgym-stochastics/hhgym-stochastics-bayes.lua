-- hhgym-stochastics-bayes.lua -- Bibliothek bayes: Vermutungen Schritt fuer Schritt aendern
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Rechnung in hhgym-stochastics-calc-bayes.lua. q wie in hhgym-stochastics-distributions.lua, dazu
--   priors = { {name=, text=}, .. }, priorcurrent = zuletzt angegebene Vermutungen
local X = {}
local M = require("hhgym-stochastics")
local L = require("hhgym-stochastics-distributions")
local F = require("hhgym-stochastics-inference")
local K = require("hhgym-base")
local Q = require("hhgym-cas-rational")
local P = require("hhgym-stochastics-calc-probability")
local V = require("hhgym-cas-distributions")
local B = require("hhgym-stochastics-calc-bayes")
local D = require("hhgym-base-draw")
local G = require("hhgym-base-plot")
local U, T = L.tools, F.tools
local warn, hue = M.warn, M.hue
local max, min, abs, floor, sqrt, inf = math.max, math.min, math.abs, math.floor, math.sqrt, math.huge
local strip, trim, list, fmt, decimal = K.stripbraces, K.trim, P.list, K.fmt, M.decimal
local prob, amount, rel = U.prob, U.amount, U.rel
local function stop(s) error(s, 0) end

------------------------------------------------------------------------
-- 1. Angaben lesen
------------------------------------------------------------------------
local own = D.set("hypotheses;prior;likelihood;p;models;test;data;outcomes;beta;gamma;normal;n;successes;sum;s")
local known = D.set("belief;step;steps;show;style;mark;level;labels;numbers;gaps;seed;colors;format;digits;notation;name;"
  .. "cell width;cell height;head width;legend;range;parameter;orientation;sums;bar width;height")
local function numeric(s, what)
  local v, st = U.number(tostring(s))
  if not v then stop(what .. ": '" .. tostring(s) .. "' ist keine Zahl") end
  return v, st
end
-- {K,K,Z}, {K*3,Z} -> Liste
local function sequence(s)
  local Y = {}
  for _, t in ipairs(list(s)) do
    t = trim(t)
    local w, n = t:match("^(.-)%s*%*%s*(%d+)$")
    for _ = 1, tonumber(n or 1) do Y[#Y + 1] = w or t end
    if #Y > 2000 then stop("mehr als 2000 Beobachtungen") end
  end
  return Y
end
local function build(name, text, q)
  local map = K.parse(text).map
  local b = { name = name }
  local data = type(map.data) == "string" and sequence(map.data) or {}
  local kind = map.beta and "beta" or map.gamma and "gamma" or map.normal and "normal"
  if kind then
    local d = V.new(kind, map[kind], function(s) stop(s) end) or stop(kind .. " nicht lesbar")
    local o = K.parse(strip(map[kind])).map
    if kind == "beta" then b.C = B.beta(d.a, d.b)
    elseif kind == "gamma" then b.C = B.gamma(d.mean ^ 2 / d.var, d.mean / d.var)
    else b.C = B.normal(d.mu, d.sigma, map.s and Q.value(numeric(map.s, "s")) or stop("s (Standardabweichung einer Messung) fehlt")) end
    for i, x in ipairs(data) do data[i] = Q.value(numeric(x, "data")) end
    if kind == "beta" then for _, x in ipairs(data) do if x ~= 0 and x ~= 1 then stop("data besteht bei beta aus 1 (Treffer) und 0") end end end
    if map.n then
      local s = map.successes or map.sum or stop("zu n gehoert " .. (kind == "beta" and "successes" or "sum"))
      data = { n = Q.value(numeric(map.n, "n")), sum = Q.value(numeric(s, "sum")) }
      if data.n < 0 or kind ~= "normal" and data.sum < 0 or kind == "beta" and data.sum > data.n then stop("n und die Summe passen nicht zusammen") end
    end
    b.data, b.kind, b.style = data, kind, "decimal"
    return b
  end
  -- endlich viele Vermutungen
  local style
  local function take(s, what) local v, st = numeric(s, what) if st ~= "integer" then style = style or st end return v end
  local rows, names = {}, map.hypotheses and list(map.hypotheses) or nil
  local prior = map.prior and list(map.prior) or nil
  if map.test then
    local o = K.parse(strip(map.test)).map
    local s = take(o.sensitivity or stop("test: sensitivity fehlt"), "sensitivity")
    local f = o.specificity and 1 - take(o.specificity, "specificity") or take(o["false"] or stop("test: specificity oder false fehlt"), "false")
    names = names or { "K", "\\overline{K}" }
    prior = prior or { o.prevalence or stop("test: prevalence fehlt") }
    if #prior == 1 then local p = take(prior[1], "prevalence") prior = { p, 1 - p } end
    b.outcomes = { "+", "-" }
    rows = { { ["+"] = s, ["-"] = 1 - s }, { ["+"] = f, ["-"] = 1 - f } }
  elseif map.p then
    b.outcomes = map.outcomes and list(map.outcomes) or { "1", "0" }
    if #b.outcomes ~= 2 then stop("outcomes: bei p gibt es genau zwei Ausgaenge") end
    for i, s in ipairs(list(map.p)) do
      local p = take(s, "p")
      rows[i] = { [b.outcomes[1]] = p, [b.outcomes[2]] = 1 - p }
      if not map.hypotheses then names = names or {} names[i] = "p=" .. (prob(p, { format = "fraction", auto = false, de = q.language ~= "en" })) end
      if not map.hypotheses and select(2, numeric(s, "p")) ~= "fraction" then names[i] = "p=" .. (decimal(Q.value(p), 6, q.language ~= "en")) end
    end
  elseif map.likelihood then
    b.outcomes = {}
    local seen = {}
    for i, r in ipairs(list(map.likelihood)) do
      local row, rest, open = {}, Q.new(1), nil
      for _, it in ipairs(K.parse(strip(r)).order) do
        if not seen[it.k] then seen[it.k] = true b.outcomes[#b.outcomes + 1] = it.k end
        if it.v then row[it.k] = take(it.v, "likelihood") rest = rest - row[it.k]
        elseif open then stop("likelihood: nur eine Wahrscheinlichkeit darf fehlen") else open = it.k end
      end
      if open then row[open] = rest end
      if Q.cmp(rest, 0) < 0 or not open and abs(Q.value(rest)) > 1e-9 then warn(name .. ": likelihood " .. i .. " hat nicht die Summe 1") end
      rows[i] = row
    end
  elseif map.models then
    local Y = {}
    for i, s in ipairs(list(map.models)) do
      local d
      s = strip(s)
      for _, it in ipairs(K.parse(s).order) do if V.names[it.k] then d = V.new(it.k, it.v or "", stop) end end
      Y[i] = d or stop("models: '" .. s .. "' ist keine Verteilung")
    end
    rows = Y
    for i, x in ipairs(data) do data[i] = tostring(x) end
    b.models, style = Y, "decimal"
  else stop("Angaben fehlen: likelihood, p, models, test, beta, gamma oder normal") end
  if not names then names = {} for i = 1, #rows do names[i] = "H_{" .. i .. "}" end end
  if #names ~= #rows then stop(#names .. " Vermutungen, aber " .. #rows .. " Zeilen mit Wahrscheinlichkeiten") end
  local pr, all = {}, Q.new(0)
  for i = 1, #names do
    local v = prior and prior[i]
    if prior and not v then stop("prior: " .. #names .. " Werte erwartet") end
    pr[i] = not prior and Q.new(1, #names) or type(v) == "string" and take(v, "prior") or v
    if Q.value(pr[i]) < 0 then stop("prior: negativer Wert") end
    all = all + pr[i]
  end
  if Q.value(all) <= 0 then stop("prior: alle Werte sind 0") end
  if abs(Q.value(all) - 1) > 1e-9 then for i = 1, #pr do pr[i] = pr[i] / all end end      -- Gewichte
  function b.like(i, x)
    if b.models then return Q.float(rows[i]:f(Q.value(numeric(x, "data")))) end
    return rows[i][x] or (function() for _, w in ipairs(b.outcomes) do if w == x then return Q.new(0) end end stop("Beobachtung '" .. x .. "' unbekannt (" .. table.concat(b.outcomes, ", ") .. ")") end)()
  end
  b.names, b.data, b.prior, b.style = names, data, pr, style or "fraction"
  b.S = B.update(pr, b.like, data)
  return b
end
local function read(q)
  for _, k in ipairs { "spec", "opts", "expr" } do q[k] = M.clean(q[k]) end
  local m, rest, set, mine = {}, {}, {}, false
  for _, it in ipairs(K.parse(q.opts or "").order) do
    if own[it.k] then set[#set + 1] = it.raw mine = mine or it.k ~= "data" and it.k ~= "n" and it.k ~= "successes" and it.k ~= "sum" and it.k ~= "prior"
    elseif known[it.k] then m[it.k] = it.v == nil and true or it.v else rest[#rest + 1] = it.raw end
  end
  m.rest = table.concat(rest, ",")
  local text = table.concat(set, ",")
  local name = type(m.belief) == "string" and strip(m.belief) or q.priorcurrent or ""
  if not mine then
    local hit
    for _, p in ipairs(q.priors or {}) do if p.name == name then hit = p end end
    if not hit then stop(name == "" and "keine Vermutungen angegeben (\\stochBelief)" or "\\stochBelief{" .. name .. "} fehlt") end
    text = M.clean(hit.text) .. "," .. text
  end
  m.de = q.language ~= "en"
  m.digits = math.tointeger(tonumber(m.digits or q.digits))
  m.auto = (m.format or q.format or "auto") == "auto"
  m.notation = m.notation or q.notation or "auto"
  if m.notation == "auto" then m.notation = m.de and "index" or "bar" end
  m.solutions = q.solutions
  local b = build(name, text, q)
  m.format = m.auto and b.style or m.format or q.format
  m.fills = {}
  for i, c in ipairs(list(type(m.colors) == "string" and m.colors or nil)) do m.fills[i] = strip(c) end
  local names = type(m.labels) == "string" and list(m.labels) or {}
  for i, s in ipairs(names) do if b.names and b.names[i] then b.names[i] = strip(s) end end
  return b, m
end
local function word(s)                 -- Name im Mathematikmodus
  if s:match("^%$.*%$$") then return s:sub(2, -2) end
  return s:match("^[%a\128-\255][%a\128-\255%-% ]+$") and "\\text{" .. s .. "}" or s
end
-- Beobachtungen im Text: K, K, Z
local function seen(b, k)
  local Y = {}
  for i = 1, k do Y[i] = word(b.data[i]) end
  if #Y > 6 then Y = { Y[1], Y[2], Y[3], "\\dots", Y[#Y] } end
  return table.concat(Y, ",")
end
local function given(a, c, m)
  if c == "" then return "P(" .. a .. ")" end
  return m.notation == "bar" and "P(" .. a .. " \\mid " .. c .. ")" or "P_{" .. c .. "}(" .. a .. ")"
end
local function laststep(b, m)
  if m.step == nil then return #b.S end
  local k = T.value(m.step, "step")
  if k ~= floor(k) or k < 0 or k > #b.S then stop("step muss zwischen 0 und " .. #b.S .. " liegen") end
  return floor(k)
end

------------------------------------------------------------------------
-- 2. Tabellen
------------------------------------------------------------------------
-- eine Rechnung: Vermutung, vorher, Wahrscheinlichkeit der Beobachtung, Produkt, nachher
local function onestep(b, m, o)
  local k = laststep(b, m)
  if k == 0 then stop("step=0 ist der Stand vor der ersten Beobachtung") end
  local s, gap = b.S[k], M.gapper(m)
  local x = word(s.x)
  local before = k > 1 and seen(b, k - 1) or ""
  local R = { { "H", given("H", before, m), given(x, "H", m), "\\text{" .. (m.de and "Produkt" or "product") .. "}", given("H", seen(b, k), m) } }
  for i, n in ipairs(b.names) do
    R[i + 1] = { word(n), gap.slot((prob(s.prior[i], m)), true), gap.slot(b.models and (amount(s.like[i], m)) or (prob(s.like[i], m)), true), gap.slot(b.models and (amount(s.joint[i], m)) or (prob(s.joint[i], m)), false), gap.slot((prob(s.post[i], m)), false) }
  end
  R[#R + 1] = { "\\text{" .. (m.de and "Summe" or "Total") .. "}", gap.slot((prob(Q.new(1), m)), true), gap.slot("", true), gap.slot(b.models and (amount(s.evidence, m)) or (prob(s.evidence, m)), false), gap.slot((prob(Q.new(1), m)), true) }
  gap.choose()
  for i = 2, #R do for j = 2, 5 do R[i][j] = R[i][j]() end end
  U.gridtable(R, m, o, { breaks = { [#R] = true }, even = false })
end
function X.draw_table(b, m, o)
  if b.kind then stop("eine Tabelle gibt es fuer endlich viele Vermutungen") end
  if m.show == "step" then return onestep(b, m, o) end
  if m.show and m.show ~= "steps" then stop("show=" .. tostring(m.show) .. " unbekannt (steps, step)") end
  if #b.S > 40 then stop("mehr als 40 Zeilen") end
  local gap = M.gapper(m)
  local R = { { "\\text{" .. (m.de and "Schritt" or "step") .. "}", "\\text{" .. (m.de and "Beobachtung" or "observation") .. "}" } }
  for i, n in ipairs(b.names) do R[1][i + 2] = word(n) end
  local marks = {}
  for k = 0, #b.S do
    local r = { tostring(k), k > 0 and word(b.S[k].x) or "\\text{--}" }
    local top = 0
    for i, p in ipairs(b.S[k].post) do
      r[i + 2] = gap.slot((prob(p, m)), k == 0)
      top = max(top, Q.value(p))
    end
    if K.bool(m.mark, false) then
      marks[k + 2] = {}
      for i, p in ipairs(b.S[k].post) do if Q.value(p) >= top - 1e-12 then marks[k + 2][i + 2] = m.fills[i] or hue(i) end end
    end
    R[k + 2] = r
  end
  gap.choose()
  for k = 2, #R do for i = 3, #R[k] do R[k][i] = R[k][i]() end end
  U.gridtable(R, m, o, { marks = marks, hc = 2, even = true })
end

------------------------------------------------------------------------
-- 3. Bilder
------------------------------------------------------------------------
local function percentticks(opt, m)
  T.ticks(opt, m, "y", 0, 1, 5, T.percent(m))
end
local function course(b, m, o)
  local A, add = T.plotter(m)
  local n = #b.S
  if n == 0 then stop("data fehlt") end
  local style = m.style or (n <= 12 and "bars" or "lines")
  local names = {}
  for i, s in ipairs(b.names) do names[i] = "$" .. word(s) .. "$" end
  local opt = { "stoch axis", "ymin=0" }
  if style == "bars" then
    local w = (m["bar width"] and T.value(m["bar width"], "bar width") or 0.7) / 2
    local low = {}
    for i = 1, #b.names do
      local s, c = {}, T.color(m, i)
      for k = 0, n do
        local p = Q.value(b.S[k].post[i])
        local y = low[k] or 0
        if p > 0 then
          s[#s + 1] = ("(axis cs:%s,%s) rectangle (axis cs:%s,%s)"):format(G.num(k - w), G.num(y), G.num(k + w), G.num(y + p))
          if K.bool(m.numbers, n <= 8) and p >= 0.07 then
            A[#A + 1] = "\\node[stoch bar number] at (axis cs:" .. G.num(k) .. "," .. G.num(y + p / 2) .. ") {$" .. (prob(b.S[k].post[i], { format = m.format == "fraction" and "decimal" or m.format, digits = m.digits or (m.format == "percent" and 1 or 2), de = m.de })) .. "$};"
          end
        end
        low[k] = y + p
      end
      table.insert(A, i, "\\draw[stoch bar, fill=" .. c .. "] " .. table.concat(s, " ") .. ";")
      A[#A + 1] = "\\addlegendimage{area legend, stoch bar, fill=" .. c .. "}\\addlegendentry{" .. names[i] .. "}"
    end
    opt[#opt + 1] = "ymax=1.04, xmin=-0.6, xmax=" .. G.num(n + 0.6)
    if m.legend == "false" then for i = #A, 1, -1 do if A[i]:find("addlegend") then table.remove(A, i) end end end
  elseif style == "lines" then
    for i = 1, #b.names do
      local Y = {}
      for k = 0, n do Y[k + 1] = { k, Q.value(b.S[k].post[i]) } end
      add("stoch course, " .. T.color(m, i) .. (n > 40 and ", no markers" or ", mark options={fill=" .. T.color(m, i) .. "}"), "coordinates {" .. U.coords(Y) .. "}", names[i])
    end
    opt[#opt + 1] = "ymax=1.04, xmin=0, xmax=" .. G.num(n * 1.03)
  else stop("style=" .. tostring(style) .. " unbekannt (bars, lines)") end
  percentticks(opt, m)
  local r = K.parse(m.rest).map
  if not r.xtick then
    if n <= 12 and not b.models then
      local X1, T1 = {}, {}
      for k = 0, n do X1[k + 1] = k T1[k + 1] = k == 0 and "{" .. (m.de and "vorher" or "before") .. "}" or "{$" .. word(b.S[k].x) .. "$}" end
      opt[#opt + 1] = "xtick={" .. table.concat(X1, ",") .. "}, xticklabels={" .. table.concat(T1, ",") .. "}"
    else
      local s = max(1, U.nice(n, 6))
      local X1 = {}
      for k = 0, n, floor(s) do X1[#X1 + 1] = k end
      opt[#opt + 1] = "xtick={" .. table.concat(X1, ",") .. "}, xlabel={$n$}"
    end
  end
  T.axis(o, opt, A, m)
end
-- Dichten nach einigen Beobachtungen
local function first(data, k)
  if data.n then return k == 0 and {} or data end
  local Y = {}
  for i = 1, k do Y[i] = data[i] end
  return Y
end
local function densities(b, m, o)
  local n = b.data.n and 1 or #b.data
  local W
  if type(m.steps) == "string" then W = {} for i, v in ipairs(U.numbers(m.steps, "0")) do W[i] = floor(Q.value(v)) end
  else W = n > 0 and { 0, n } or { 0 } end
  local A, add = T.plotter(m)
  local a, e, top = inf, -inf, 0
  local Dn = {}
  for i, k in ipairs(W) do
    if k < 0 or k > n or k ~= floor(k) then stop("steps: Zahlen von 0 bis " .. n .. " erwartet") end
    local d = b.C:after(first(b.data, k))
    Dn[i] = d
    local u, v = d:range()
    if d.name == "gamma" then u = d:quantile(0.001) end
    a, e = min(a, u), max(e, v)
  end
  if type(m.range) == "string" then
    local u, v = strip(m.range):match("^%s*(.-)%s*%.%.%s*(.-)%s*$")
    a, e = T.value(u, "range"), T.value(v, "range")
    if not a or not e or a >= e then stop("range={a..b} erwartet") end
  end
  for i, d in ipairs(Dn) do
    local x = d.mode or d.mean
    local t = x and d:f(max(a, min(e, x))) or 0
    if t == inf or d.pole then t = 0 for s = 1, 19 do t = max(t, d:f(a + (e - a) * s / 20)) end end
    top = max(top, t)
  end
  local ymax = top * 1.1
  local function curve(d, u, v, N)
    local Y = {}
    for s = 0, N do
      local x = u + (v - u) * s / N
      Y[#Y + 1] = { x, min(ymax * 1.2, d:f(x)) }
    end
    return Y
  end
  if m.level then
    local c = T.value(m.level, "level")
    if c <= 0 or c >= 1 then stop("level muss zwischen 0 und 1 liegen") end
    local d = Dn[#Dn]
    local u, v = d:quantile((1 - c) / 2), d:quantile((1 + c) / 2)
    local Y = curve(d, max(a, u), min(e, v), 120)
    add("area legend, stoch region, draw=none, fill=" .. T.color(m, #W), "coordinates {" .. U.coords(Y) .. "} \\closedcycle", "$" .. T.level(c, m) .. "$")
  end
  for i, d in ipairs(Dn) do
    local k = W[i]
    local text = k == 0 and (m.de and "vorher" or "before") or b.data.n and (m.de and "nachher" or "after") or k == n and #W == 2 and (m.de and "nachher" or "after") or "$n=" .. floor(k) .. "$"
    add("stoch curve, " .. T.color(m, i), "coordinates {" .. U.coords(curve(d, a, e, 240)) .. "}", text)
  end
  local x = type(m.parameter) == "string" and m.parameter or b.kind == "beta" and "p" or b.kind == "gamma" and "\\lambda" or "\\mu"
  local opt = { "stoch axis", "xmin=" .. G.num(a), "xmax=" .. G.num(e), "ymin=0", "ymax=" .. G.num(ymax), "xlabel={$" .. x .. "$}", "ylabel={$f(" .. x .. ")$}" }
  T.ticks(opt, m, "x", a, e, 6)
  T.ticks(opt, m, "y", 0, ymax, 5)
  T.axis(o, opt, A, m)
end
function X.draw_plot(b, m, o)
  if b.kind then densities(b, m, o) else course(b, m, o) end
end
function X.run(q)
  D.movable(q, warn)
  local o = D.output("stoch")
  local ok, why = pcall(function()
    local b, m = read(q)
    o.name = type(m.name) == "string" and m.name or "stoch"
    if q.cmd == "table" then o:emit("\\begin{scope}[" .. m.rest .. "]") end
    X["draw_" .. q.cmd](b, m, o)
    if q.cmd == "table" then o:emit("\\end{scope}") end
  end)
  if not ok then
    warn(tostring(why))
    o = D.output("stoch")
    o:emit("\\node[red] at (0,0) {??};")
  end
  o:write(q)
end

------------------------------------------------------------------------
-- 4. Text
------------------------------------------------------------------------
local function index(b, s)
  s = strip(s)
  for i, n in ipairs(b.names) do if n:gsub("%s", "") == s:gsub("%s", "") then return i end end
  local i = tonumber(s)
  if i and b.names[i] then return math.tointeger(i) end
  stop("Vermutung '" .. s .. "' unbekannt (" .. table.concat(b.names, ", ") .. ")")
end
local function answer(q, f)
  local ok, s = pcall(function()
    local b, m = read(q)
    if m.rest ~= "" then warn("unbekannte Option: " .. m.rest) end
    local w, a = trim(strip(q.expr)):match("^(%a+)%s*(.-)$")
    if not w then stop("'" .. q.expr .. "' nicht lesbar") end
    return f(b, m, w, trim(a))
  end)
  if not ok then warn(tostring(s)) return q.raw and "0" or "\\text{??}" end
  return s
end
local names1 = "posterior H, prior H, evidence, predict x, factor H1:H2, odds H1:H2, best, n"
local names2 = "mean, sd, mode, interval, a, b, mu, sigma, shape, rate, P(..), n"
local function pairof(b, a)
  local u, v = a:match("^(.-)%s*:%s*(.+)$")
  if not u then if #b.names ~= 2 then stop("factor und odds brauchen H1:H2") end return 1, 2 end
  return index(b, u), index(b, v)
end
local function number_of(b, m, w, a)       -- Wert, Wahrscheinlichkeit?
  if w == "n" then return Q.lift(b.data.n or #b.data) end
  if b.kind then
    local k = m.step and T.value(m.step, "step") or b.data.n and 1 or #b.data
    local d = b.C:after(first(b.data, floor(k)))
    local p1, p2 = b.C:params(first(b.data, floor(k)))
    if w == "mean" then return Q.float(d.mean) elseif w == "sd" then return Q.float(sqrt(d.var)) elseif w == "mode" then return d.mode and Q.lift(d.mode)
    elseif w == "a" or w == "shape" or w == "mu" then return Q.lift(p1) elseif w == "b" or w == "rate" or w == "sigma" then return Q.lift(p2)
    elseif w == "P" then
      local x = type(m.parameter) == "string" and m.parameter:gsub("\\", "") or b.kind == "beta" and "p" or b.kind == "gamma" and "lambda" or "mu"
      local s = strip(a:match("^%((.*)%)$") or a):gsub("\\", "")
      d.mu, d.lambda, d.p = nil, nil, nil
      local E, err = V.event(s, { mean = nil }, x)
      if not E then stop(err) end
      return V.prob(d, E), true
    elseif w == "interval" then
      local c = m.level and T.value(m.level, "level") or 0.95
      return { d:quantile((1 - c) / 2), d:quantile((1 + c) / 2) }
    end
    stop("'" .. w .. "' unbekannt (" .. names2 .. ")")
  end
  local k = laststep(b, m)
  local s = b.S[k]
  if w == "posterior" then return s.post[index(b, a)], true
  elseif w == "prior" then return (s.prior or b.prior)[index(b, a)], true
  elseif w == "evidence" then return s.evidence or stop("evidence braucht eine Beobachtung"), not b.models
  elseif w == "predict" then return B.predict(s.post, b.like, a), not b.models
  elseif w == "factor" then
    local i, j = pairof(b, a)
    local v = Q.new(1)
    for t = 1, k do
      if Q.value(b.S[t].like[j]) == 0 then return Q.float(inf) end
      v = v * b.S[t].like[i] / b.S[t].like[j]
    end
    return v
  elseif w == "odds" then
    local i, j = pairof(b, a)
    if Q.value(s.post[j]) == 0 then return Q.float(inf) end
    return s.post[i] / s.post[j]
  elseif w == "best" then
    local t = 1
    for i, p in ipairs(s.post) do if Q.value(p) > Q.value(s.post[t]) + 1e-12 then t = i end end
    return Q.new(t), false, word(b.names[t])
  end
  stop("'" .. w .. "' unbekannt (" .. names1 .. ")")
end
local function show(v, isprob, m)
  if type(v) == "table" and not v.n and not v.x then
    return "[" .. amount(v[1], m) .. (m.de and ";\\," or ",\\,") .. amount(v[2], m) .. "]", true
  end
  if isprob then return prob(v, m) end
  return amount(v, m)
end
function X.value(q)
  return answer(q, function(b, m, w, a)
    local v, isprob, text = number_of(b, m, w, a)
    if q.raw then return v and string.format("%.15g", Q.value(v[1] and Q.lift(v[1]) or v)) or "0" end
    return text or (show(v, isprob, m))
  end)
end
local function paren(s) return s:find("^%-") and "(" .. s .. ")" or s end
function X.formula(q)
  return answer(q, function(b, m, w, a)
    local v, isprob
    if not b.kind or w ~= "posterior" then v, isprob = number_of(b, m, w, a) end
    if b.kind then
      if w == "P" or w == "interval" then local s, c = show(v, isprob, m) return (w == "P" and "P(" .. U.eventtex(a:match("^%((.*)%)$") or a, m) .. ")" or T.level(m.level and T.value(m.level, "level") or 0.95, m) .. "\\colon\\ ") .. (w == "P" and rel(c) or "") .. s end
      local C, n, s = b.C, b.data.n or #b.data, 0
      for _, x in ipairs(b.data) do s = s + x end
      s = b.data.n and b.data.sum or s
      local function N(x) return paren((amount(x, m, 6))) end
      local p1, p2 = C:params(b.data)
      if w == "posterior" or w == "a" or w == "b" or w == "shape" or w == "rate" then
        if b.kind == "beta" then return "\\operatorname{Beta}(" .. N(C.a) .. "+" .. N(s) .. ",\\," .. N(C.b) .. "+" .. N(n - s) .. ") = \\operatorname{Beta}(" .. N(p1) .. ",\\," .. N(p2) .. ")" end
        if b.kind == "gamma" then return "\\Gamma(" .. N(C.a) .. "+" .. N(s) .. ",\\," .. N(C.b) .. "+" .. N(n) .. ") = \\Gamma(" .. N(p1) .. ",\\," .. N(p2) .. ")" end
      end
      if w == "posterior" then
        local x, c1 = amount(p1, m)
        local y, c2 = amount(p2, m)
        return "\\mu" .. rel(c1) .. x .. ",\\ \\sigma" .. rel(c2) .. y
      end
      local r, c = show(v, isprob, m)
      if w == "mean" then
        if b.kind == "beta" then return "E(p) = \\frac{a}{a+b} = \\frac{" .. N(p1) .. "}{" .. N(p1) .. "+" .. N(p2) .. "}" .. rel(c) .. r end
        if b.kind == "gamma" then return "E(\\lambda) = \\frac{" .. N(p1) .. "}{" .. N(p2) .. "}" .. rel(c) .. r end
        return "E(\\mu) = \\frac{\\frac{" .. N(C.a) .. "}{" .. N(C.b) .. "^2}+\\frac{" .. N(s) .. "}{" .. N(C.s) .. "^2}}{\\frac{1}{" .. N(C.b) .. "^2}+\\frac{" .. N(n) .. "}{" .. N(C.s) .. "^2}}" .. rel(c) .. r
      end
      return w .. rel(c) .. r
    end
    local k = laststep(b, m)
    local s = b.S[k]
    if (w == "posterior" or w == "evidence" or w == "predict") and (k > 0 or w == "predict") then
      local x = w == "predict" and word(a) or word(s.x)
      local P1, Y1, Y2, Y3, cut = w == "predict" and s.post or s.prior, {}, {}, {}, false
      local before = seen(b, w == "predict" and k or k - 1)
      for j, n in ipairs(b.names) do
        local u, c1 = prob(P1[j], m)
        local l, c2 = prob(w == "predict" and b.like(j, a) or s.like[j], m)
        if b.models then l, c2 = amount(s.like[j], m) end
        Y1[j] = given(word(n), before, m) .. " \\cdot " .. given(x, word(n), m)
        Y2[j] = u .. " \\cdot " .. l
        cut = cut or c1 or c2
      end
      local r, c = show(v, isprob, m)
      if w ~= "posterior" then return given(x, before, m) .. " = " .. table.concat(Y1, " + ") .. rel(cut) .. table.concat(Y2, " + ") .. rel(c) .. r end
      local i = index(b, a)
      return given(word(b.names[i]), seen(b, k), m) .. " = \\frac{" .. Y1[i] .. "}{" .. given(x, before, m) .. "}" .. rel(cut) .. "\\frac{" .. Y2[i] .. "}{" .. table.concat(Y2, " + ") .. "}" .. rel(c) .. r
    end
    local r, c = show(v, isprob, m)
    if w == "factor" then
      local i, j = pairof(b, a)
      local Y1, Y2 = {}, {}
      for t = 1, k do Y1[t] = (prob(b.S[t].like[i], m)) Y2[t] = (prob(b.S[t].like[j], m)) end
      if k > 0 and k <= 5 and not b.models then return "\\frac{" .. table.concat(Y1, " \\cdot ") .. "}{" .. table.concat(Y2, " \\cdot ") .. "}" .. rel(c) .. r end
    elseif w == "odds" then
      local i, j = pairof(b, a)
      local u, c1 = prob(s.post[i], m)
      local l, c2 = prob(s.post[j], m)
      return "\\frac{" .. given(word(b.names[i]), seen(b, k), m) .. "}{" .. given(word(b.names[j]), seen(b, k), m) .. "}" .. rel(c1 or c2) .. "\\frac{" .. u .. "}{" .. l .. "}" .. rel(c) .. r
    end
    return r
  end)
end
return X
