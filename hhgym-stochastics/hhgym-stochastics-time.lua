-- hhgym-stochastics-time.lua -- Bibliothek time: Zufallsprozesse in stetiger Zeit
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Rechnung in hhgym-stochastics-calc-timeprocess.lua: Poisson-Prozess, Warteschlange, Brownsche Bewegung.
local Y = {}
local M = require("hhgym-stochastics")
local L = require("hhgym-stochastics-distributions")
local F = require("hhgym-stochastics-inference")
local K = require("hhgym-base")
local P = require("hhgym-stochastics-calc-probability")
local Q = require("hhgym-cas-rational")
local V = require("hhgym-cas-distributions")
local R = require("hhgym-stochastics-calc-timeprocess")
local D = require("hhgym-base-draw")
local G = require("hhgym-base-plot")
local HN = require("hhgym-cas-num")
local U, T = L.tools, F.tools
local warn = M.warn
local max, min, abs, floor, ceil, sqrt, inf = math.max, math.min, math.abs, math.floor, math.ceil, math.sqrt, math.huge
local strip, trim, list, bool, num, decimal = K.stripbraces, K.trim, P.list, K.bool, G.num, M.decimal
local function stop(s) error(s, 0) end

------------------------------------------------------------------------
-- 1. Angaben
------------------------------------------------------------------------
local known = D.set("process;rate;time;seed;runs;show;mean;events;labels;arrival;service;servers;capacity;start;kind;drift;volatility;finish;"
  .. "steps;level;barrier;colors;legend;format;digits;name;numbers;customers")
local function read(q)
  local m, rest = {}, {}
  for _, k in ipairs { "opts", "expr" } do q[k] = M.clean(q[k]) end
  for _, it in ipairs(K.parse(q.opts or "").order) do
    if known[it.k] then m[it.k] = it.v == nil and true or it.v else rest[#rest + 1] = it.raw end
  end
  m.rest = table.concat(rest, ",")
  m.de = q.language ~= "en"
  m.digits = math.tointeger(tonumber(m.digits or q.digits))
  m.format = m.format or q.format ~= "auto" and q.format or "decimal"
  m.fills = {}
  for i, c in ipairs(list(type(m.colors) == "string" and m.colors or nil)) do m.fills[i] = strip(c) end
  return m
end
local function value(m, k, default)
  if m[k] == nil then return default end
  return type(m[k]) == "string" and T.value(m[k], k) or stop(k .. " braucht eine Zahl")
end
local function whole(m, k, default, a, b)
  local x = value(m, k, default)
  if x ~= floor(x) or x < a or x > b then stop(k .. ": ganze Zahl von " .. a .. " bis " .. b) end
  return floor(x)
end
local function seed(m) return HN.rng(value(m, "seed", 1)) end
local function N(x, m, d) return (decimal(x, m.digits or d or 4, m.de)) end
local function nr(x, m, d) local n = m.digits or d or 4 return decimal(x, n, m.de) end
local function raw(x, m) return (decimal(x, 6, m.de)) end
local function rel(cut) return cut and "\\approx " or "=" end
local function rate(m) local r = value(m, "rate", 1) if r <= 0 then stop("rate muss positiv sein") end return r end
local function queue(m)
  return R.queue { arrival = value(m, "arrival"), service = value(m, "service"), servers = value(m, "servers", 1), capacity = value(m, "capacity") }
end
local function brownian(m)
  return R.brownian { drift = value(m, "drift"), volatility = value(m, "volatility"), start = value(m, "start"), kind = m.kind and trim(m.kind), time = value(m, "time"), finish = value(m, "finish") }
end

------------------------------------------------------------------------
-- 2. Bilder
------------------------------------------------------------------------
local function line(add, st, X, text) add(st, "coordinates {" .. U.coords(X) .. "}", text) end
local function wholeticks(opt, m, key, b, n)       -- Teilung mit ganzen Zahlen
  if K.parse(m.rest).map[key .. "tick"] then return end
  local s = max(1, U.nice(b, n))
  if s ~= floor(s) then s = 2 end
  local X1 = {}
  for k = 0, floor(b / s + 1e-9) do X1[#X1 + 1] = K.fmt(k * s, 0) end
  opt[#opt + 1] = key .. "tick={" .. table.concat(X1, ",") .. "}"
end
local function stairs(E, T0, y0)                  -- Treppe aus {t, n}
  local C, y = { { 0, y0 } }, y0
  for _, e in ipairs(E) do C[#C + 1] = { e[1], y } y = e[2] C[#C + 1] = { e[1], y } end
  C[#C + 1] = { T0, y }
  return C
end
function Y.draw_poisson(m, o)
  local r, t = rate(m), value(m, "time", 10)
  local runs = whole(m, "runs", 1, 1, 50)
  local rng = seed(m)
  local show = m.show or "path"
  if show ~= "path" and show ~= "points" then stop("show=" .. show .. " unbekannt (path, points)") end
  local A, add = T.plotter(m)
  local top = 0
  local paths = {}
  if type(m.events) == "string" then
    local E, last = {}, 0
    for i, e in ipairs(list(m.events)) do E[i] = T.value(e, "events") if E[i] <= last then stop("events: aufsteigende positive Zeiten") end last = E[i] end
    if not m.time then t = ceil(last * 1.05) end
    paths[1], runs = E, 1
  else for i = 1, runs do paths[i] = R.poisson(r, t, rng) end end
  for _, E in ipairs(paths) do top = max(top, #E) if #E > 3000 then stop("zu viele Ereignisse fuer ein Bild") end end
  if show == "points" then
    -- Ereignisse als Striche auf Zeitachsen
    for i, E in ipairs(paths) do
      local y = runs + 1 - i
      A[#A + 1] = "\\draw[stoch time line] (axis cs:0," .. y .. ") -- (axis cs:" .. num(t) .. "," .. y .. ");"
      for _, e in ipairs(E) do A[#A + 1] = "\\draw[stoch time event, " .. T.color(m, i) .. "] (axis cs:" .. num(e) .. "," .. num(y - 0.28) .. ") -- (axis cs:" .. num(e) .. "," .. num(y + 0.28) .. ");" end
      if bool(m.numbers, false) then A[#A + 1] = "\\node[stoch time number] at (axis cs:" .. num(t) .. "," .. y .. ") {$" .. #E .. "$};" end
    end
    local opt = { "stoch axis", "axis y line=none", "clip mode=global", "clip=false", "xmin=0", "xmax=" .. num(t * 1.02), "ymin=0.4", "ymax=" .. num(runs + 0.6), "height=" .. K.fmt(1.7 + 0.6 * runs, 2) .. "cm", "xlabel={$t$}" }
    T.ticks(opt, m, "x", 0, t, 10)
    return T.axis(o, opt, A, m)
  end
  if bool(m.mean, false) then
    line(add, "stoch time mean", { { 0, 0 }, { t, r * t } }, "$E(N(t))=" .. (r == 1 and "" or raw(r, m) .. "\\,") .. "t$")
    top = max(top, r * t)
  end
  if m.level then
    local lv = value(m, "level")
    if lv <= 0 or lv >= 1 then stop("level muss zwischen 0 und 1 liegen") end
    local B, H = { { 0, 0 } }, {}
    for i = 1, 400 do
      local s = t * i / 400
      local d = V.new("poisson", "lambda=" .. string.format("%.17g", r * s), stop)
      B[#B + 1], H[#H + 1] = { s, d:quantile((1 - lv) / 2) }, { s, d:quantile((1 + lv) / 2) }
      top = max(top, H[#H][2])
    end
    for i = #H, 1, -1 do B[#B + 1] = H[i] end
    table.insert(A, 1, "\\addplot[stoch time band, area legend, fill=" .. T.color(m, 1) .. ", forget plot] coordinates {" .. U.coords(B) .. "} \\closedcycle;")
  end
  for i, E in ipairs(paths) do
    local S = {}
    for k, e in ipairs(E) do S[k] = { e, k } end
    line(add, "stoch time path, " .. T.color(m, i), stairs(S, t, 0))
  end
  top = max(top, 1)
  local opt = { "stoch axis", "xmin=0", "xmax=" .. num(t * 1.03), "ymin=0", "ymax=" .. num(top * 1.08), "xlabel={$t$}, ylabel={$N(t)$}" }
  T.ticks(opt, m, "x", 0, t, 8)
  wholeticks(opt, m, "y", top, 6)
  T.axis(o, opt, A, m)
end

function Y.draw_queue(m, o)
  local q = queue(m)
  local show = m.show or "path"
  local A, add = T.plotter(m)
  if show == "distribution" then
    if not q.stable then stop("die Warteschlange waechst unbegrenzt, eine Grenzverteilung gibt es nicht") end
    local n, C, top = 0, {}, 0
    local last = q.capacity
    while (last and n <= last or not last and (n <= q.servers or q.atleast(n) > 0.005)) and n < 200 do C[#C + 1] = { n, q.p(n) } top = max(top, C[#C][2]) n = n + 1 end
    add("stoch bar, ybar, bar shift=0pt, bar width=0.8, fill=" .. T.color(m, 1), "coordinates {" .. U.coords(C) .. "}")
    if bool(m.numbers, false) then for _, e in ipairs(C) do A[#A + 1] = "\\node[stoch number] at (axis cs:" .. e[1] .. "," .. num(e[2]) .. ") {$" .. N(e[2], m, 3) .. "$};" end end
    if bool(m.mean, false) then A[#A + 1] = "\\draw[stoch mean line] (axis cs:" .. num(q.L) .. ",0) -- (axis cs:" .. num(q.L) .. "," .. num(top * 1.1) .. ") node[stoch line label] {$L" .. rel(select(2, nr(q.L, m, 2))) .. N(q.L, m, 2) .. "$};" end
    local opt = { "stoch axis", "xmin=-0.7", "xmax=" .. num(n - 0.3), "ymin=0", "ymax=" .. num(top * 1.2), "xlabel={$n$}, ylabel={$p_n$}" }
    wholeticks(opt, m, "x", n - 1, n <= 16 and 16 or 10)
    T.ticks(opt, m, "y", 0, top * 1.1, 5, T.percent(m))
    return T.axis(o, opt, A, m)
  elseif show == "states" then
    -- Zustaende mit Raten
    local n = value(m, "customers", q.capacity or q.servers + 2)
    if n > 12 then stop("customers: hoechstens 12 Zustaende") end
    local d = 1.7
    for i = 0, n do o:node("stoch queue state, name=" .. o.name .. "-" .. i, { i * d, 0 }, "$" .. i .. "$") end
    local dots = not q.capacity or n < q.capacity
    if dots then o:node("stoch queue dots, name=" .. o.name .. "-more", { (n + 1) * d, 0 }, "$\\cdots$") end
    local names = m.labels ~= "numbers"
    for i = 0, dots and n or n - 1 do
      local a, b = o.name .. "-" .. i, o.name .. "-" .. (i == n and "more" or i + 1)
      local k = min(i + 1, q.servers)
      o:emit("\\draw[stoch queue arrow] (" .. a .. ") to[bend left=35] node[above, font=\\footnotesize] {$" .. (names and "\\lambda" or raw(q.arrival, m)) .. "$} (" .. b .. ");")
      o:emit("\\draw[stoch queue arrow] (" .. b .. ") to[bend left=35] node[below, font=\\footnotesize] {$" .. (names and (k > 1 and k or "") .. "\\mu" or raw(k * q.service, m)) .. "$} (" .. a .. ");")
    end
    return
  elseif show ~= "path" then stop("show=" .. show .. " unbekannt (path, distribution, states)") end
  local t = value(m, "time", 10)
  if t <= 0 then stop("time muss positiv sein") end
  local runs, start = whole(m, "runs", 1, 1, 20), whole(m, "start", 0, 0, 10000)
  if q.capacity and start > q.capacity then stop("start ist groesser als capacity") end
  local rng, top = seed(m), 1
  for i = 1, runs do
    local S = q.simulate(t, rng, start)
    if #S > 5000 then stop("zu viele Ereignisse fuer ein Bild; time verkleinern") end
    for _, e in ipairs(S) do top = max(top, e[2]) end
    line(add, "stoch time path, " .. T.color(m, i), stairs(S, t, S[1][2]))
  end
  if bool(m.mean, false) and q.L then
    A[#A + 1] = "\\draw[stoch time mean] (axis cs:0," .. num(q.L) .. ") -- (axis cs:" .. num(t) .. "," .. num(q.L) .. ") node[stoch time number] {$L$};"
    top = max(top, q.L)
  end
  if bool(m.labels, false) and q.servers < top then
    A[#A + 1] = "\\draw[stoch time guide] (axis cs:0," .. q.servers .. ") -- (axis cs:" .. num(t) .. "," .. q.servers .. ") node[stoch time number] {$c$};"
  end
  local opt = { "stoch axis", "clip=false", "xmin=0", "xmax=" .. num(t * 1.03), "ymin=0", "ymax=" .. num(top * 1.1), "xlabel={$t$}, ylabel={$N(t)$}" }
  T.ticks(opt, m, "x", 0, t, 8)
  wholeticks(opt, m, "y", top, 6)
  T.axis(o, opt, A, m)
end

function Y.draw_brownian(m, o)
  local b = brownian(m)
  local runs, n = whole(m, "runs", 1, 1, 200), whole(m, "steps", 400, 2, 5000)
  if runs * n > 60000 then stop("zu viele Punkte: runs mal steps hoechstens 60000") end
  local rng = seed(m)
  local A, add = T.plotter(m)
  local lo, hi = inf, -inf
  local a = value(m, "barrier")
  if m.level then
    local lv = value(m, "level")
    if lv <= 0 or lv >= 1 then stop("level muss zwischen 0 und 1 liegen") end
    local B, H = {}, {}
    for i = 0, 100 do
      local t = b.time * (i / 100) ^ (b.kind == "bridge" and 1 or 2)
      if b.kind == "bridge" then t = b.time * (1 - math.cos(math.pi * i / 100)) / 2 end
      B[#B + 1], H[#H + 1] = { t, b.quantile(t, (1 - lv) / 2) }, { t, b.quantile(t, (1 + lv) / 2) }
      lo, hi = min(lo, B[#B][2]), max(hi, H[#H][2])
    end
    for i = #H, 1, -1 do B[#B + 1] = H[i] end
    add("stoch time band, area legend, fill=" .. T.color(m, 1), "coordinates {" .. U.coords(B) .. "} \\closedcycle", "$" .. T.level(lv, m) .. "$")
  end
  for i = 1, runs do
    local X, hit = b.path(n, rng), nil
    for k, p in ipairs(X) do
      lo, hi = min(lo, p[2]), max(hi, p[2])
      if a and not hit and k > 1 and (p[2] - a) * (X[1][2] - a) <= 0 then hit = p end
    end
    line(add, "stoch time path, " .. (runs > 8 and "line width=0.4pt, " or "") .. T.color(m, i), X)
    if hit then A[#A + 1] = "\\fill[stoch time hit, " .. T.color(m, i) .. "] (axis cs:" .. num(hit[1]) .. "," .. num(a) .. ") circle[radius=2pt];" end
  end
  if bool(m.mean, false) then
    local X = {}
    for i = 0, b.kind == "geometric" and 60 or 1 do local t = b.time * i / (b.kind == "geometric" and 60 or 1) X[#X + 1] = { t, b.mean(t) } lo, hi = min(lo, X[#X][2]), max(hi, X[#X][2]) end
    line(add, "stoch time mean", X, m.de and "Erwartungswert" or "expected value")
  end
  if a then
    A[#A + 1] = "\\draw[stoch time guide] (axis cs:0," .. num(a) .. ") -- (axis cs:" .. num(b.time) .. "," .. num(a) .. ");"
    lo, hi = min(lo, a), max(hi, a)
  end
  local w = hi - lo
  lo, hi = lo - 0.05 * w, hi + 0.05 * w
  local opt = { "stoch axis", "axis x line=bottom", "xmin=0", "xmax=" .. num(b.time * 1.03), "ymin=" .. num(lo), "ymax=" .. num(hi), "xlabel={$t$}, ylabel={$" .. (b.kind == "standard" and b.drift == 0 and b.volatility == 1 and "B" or "X") .. "(t)$}" }
  T.ticks(opt, m, "x", 0, b.time, 8)
  T.ticks(opt, m, "y", lo, hi, 6)
  T.axis(o, opt, A, m)
end
function Y.run(q)
  D.movable(q, warn)
  local o = D.output("stoch")
  local ok, why = pcall(function()
    local m = read(q)
    o.name = type(m.name) == "string" and m.name or "stoch"
    local free = q.cmd == "queue" and m.show == "states"
    if free then o:emit("\\begin{scope}[" .. m.rest .. "]") end
    Y["draw_" .. q.cmd](m, o)
    if free then o:emit("\\end{scope}") end
  end)
  if not ok then
    warn(tostring(why))
    o = D.output("stoch")
    o:emit("\\node[red] at (0,0) {??};")
  end
  o:write(q)
end

------------------------------------------------------------------------
-- 3. Werte und Rechnungen
------------------------------------------------------------------------
-- Zufallsgroesse hinter N(2), T, T_3 oder B(2): Name, Angaben, Beschriftung
local function variable(p, m, s)
  local function g(x) return string.format("%.15g", x) end
  local function time(a)
    local t = T.value(a, "t")
    if t <= 0 then stop("die Zeit muss positiv sein") end
    return t
  end
  if p == "poisson" then
    local a = s:match("^N%s*(%b())$")
    if a then
      a = a:sub(2, -2)
      local u, v = a:match("^(.-)%s*,%s*(.+)$")       -- N(1,3): Ereignisse im Zeitraum
      if u then
        local x, y = T.value(u, "t"), T.value(v, "t")
        if x < 0 or y <= x then stop("N(a,b) braucht a<b") end
        return "poisson", "lambda=" .. g(rate(m) * (y - x)), "N(" .. raw(x, m) .. (m.de and ";\\," or ",\\,") .. raw(y, m) .. ")", y - x
      end
      local t = time(a)
      return "poisson", "lambda=" .. g(rate(m) * t), "N(" .. raw(t, m) .. ")", t
    end
    if s == "T" then return "exponential", "lambda=" .. g(rate(m)), "T" end
    local k = s:match("^T_{?(%d+)}?$") or s:match("^T(%d+)$")
    if k and tonumber(k) >= 1 then return "gamma", "shape=" .. k .. ",rate=" .. g(rate(m)), "T_{" .. k .. "}" end
  elseif p == "brownian" then
    local a = s:match("^[BXW]%s*(%b())$")
    if a then
      local t = time(a:sub(2, -2))
      local n, spec = brownian(m).dist(t)
      return n, spec, s:sub(1, 1) .. "(" .. raw(t, m) .. ")", t
    end
  end
end
local queuekeys = {        -- Zeichen und Formel
  rho = { "\\varrho", "\\frac{\\lambda}{c\\,\\mu}" }, L = { "L" }, Lq = { "L_q" }, W = { "W" }, Wq = { "W_q" }, wait = { "P(T_q>0)" }, loss = { "p_K" }, busy = { "\\lambda/\\mu" }, p0 = { "p_0" } }
local function ptext(p, m) return U.prob(Q.float(p), { format = m.format, digits = m.digits, de = m.de }) end
local function queuevalue(m, w)
  local q = queue(m)
  if w == "rho" then return q.rho, "\\varrho", false, q end
  if w == "stable" then return q.stable and 1 or 0, nil, false, q end
  if not q.stable then stop("die Warteschlange waechst unbegrenzt (arrival >= servers*service)") end
  if w == "p0" then w = "p 0" end
  local n = w:match("^p%s*_?{?(%d+)}?$")
  if n then return q.p(tonumber(n)), "p_{" .. n .. "}", true, q end
  if queuekeys[w] then return q[w] or stop(w .. " gibt es hier nicht"), queuekeys[w][1], w == "wait" or w == "loss", q end
  local v, op, x = w:match("^P%s*%(%s*([NT]_?q?)%s*([<>=]+)%s*(.-)%s*%)$")
  if v then
    local a = T.value(x, w)
    local sy = op == "<=" and "\\le " or op == ">=" and "\\ge " or op
    if v == "N" then
      if a ~= floor(a) then stop("N braucht ganze Zahlen") end
      local y = ({ ["="] = function() return q.p(a) end, [">="] = function() return q.atleast(a) end, [">"] = function() return q.atleast(a + 1) end,
        ["<="] = function() return 1 - q.atleast(a + 1) end, ["<"] = function() return 1 - q.atleast(a) end })[op] or stop("'" .. w .. "' nicht lesbar")
      return y(), "P(N" .. sy .. raw(a, m) .. ")", true, q, { op = op, n = a }
    end
    local f = v == "T" and q.sojourn or q.tail
    if not f then stop("die Verteilung der Wartezeit gibt es nur ohne capacity") end
    local y = f(a)
    if op == "<=" or op == "<" then y = 1 - y elseif op == "=" then stop("fuer Zeiten < oder > verwenden") end
    return y, "P(" .. (v == "T" and "T" or "T_q") .. sy .. raw(a, m) .. ")", true, q, { time = v, op = op, t = a }
  end
  stop("'" .. w .. "' unbekannt (rho, p 3, L, Lq, W, Wq, wait, loss, busy, stable, P(N>=3), P(Tq>0.5), P(T>1))")
end
local function answer(q, f)
  local ok, s = pcall(function()
    local m = read(q)
    if m.rest ~= "" then warn("unbekannte Option: " .. m.rest) end
    local p = m.process and trim(m.process) or m.arrival and "queue" or (m.kind or m.volatility or m.drift) and "brownian" or "poisson"
    if p ~= "poisson" and p ~= "queue" and p ~= "brownian" then stop("process=" .. p .. " unbekannt (poisson, queue, brownian)") end
    return f(p, m, trim(strip(q.expr or "")))
  end)
  if not ok then warn(tostring(s)) return q.raw and "0" or "\\text{??}" end
  return s
end
-- Ausdruck mit N(2), T_3, B(1) an die Bibliothek distributions weitergeben
local function pass(p, m, w, q, what)
  local head, inner = w:match("^(%a+)%s*(%b())$")
  if not head then stop("'" .. w .. "' nicht lesbar") end
  inner = inner:sub(2, -2)
  local sort, spec, name, t
  local e = inner:gsub("([NBXW]%s*%b())", function(s) if sort then return "X" end sort, spec, name, t = variable(p, m, trim(s)) return sort and "X" or nil end)
  if not sort then e = inner:gsub("(T_?{?%d*}?)", function(s) if sort then return "X" end sort, spec, name, t = variable(p, m, trim(s)) return sort and "X" or nil end) end
  if not sort then stop("'" .. w .. "' nicht lesbar (" .. (p == "poisson" and "N(2), N(1,3), T, T_3" or "B(2), X(2)") .. ")") end
  local o = sort .. "={" .. spec .. "}" .. (m.digits and ",digits=" .. m.digits or "")
  local s = L[what] { opts = o, expr = head .. "(" .. e .. ")", language = q.language, format = q.format, notation = q.notation, complement = q.complement, raw = q.raw, spec = "", vars = {} }
  return (s:gsub("%f[%a\\]X%f[%A]", function() return name end)), sort, spec, name, t
end
local function hitting(m, w)
  local a = w:match("^hit%s+(.+)$") or w:match("^P%s*%(%s*hit%s+(.-)%s*%)$")
  if not a then return nil end
  local b = brownian(m)
  local x = T.value(a, "hit")
  return b.hit(x, b.time), b, x
end
function Y.value(q)
  return answer(q, function(p, m, w)
    if p == "queue" then
      local x, _, pr = queuevalue(m, w)
      if q.raw then return string.format("%.15g", x) end
      return pr and (ptext(x, m)) or N(x, m)
    elseif p == "brownian" then
      local h = hitting(m, w)
      if h then return q.raw and string.format("%.15g", h) or (ptext(h, m)) end
    end
    return (pass(p, m, w, q, "value"))
  end)
end
function Y.formula(q)
  return answer(q, function(p, m, w)
    if p == "brownian" then
      local h, b, a = hitting(m, w)
      if h then
        local v, cut = ptext(h, m)
        local s = "P(" .. (m.de and "\\text{" .. raw(a, m) .. " bis }t=" .. raw(b.time, m) .. "\\text{ erreicht}" or "\\text{" .. raw(a, m) .. " reached by }t=" .. raw(b.time, m)) .. ")"
        if b.kind == "standard" and b.drift == 0 and a ~= b.start then
          local d = abs(a - b.start)
          s = s .. "=2\\cdot\\left(1-\\Phi\\left(\\frac{" .. raw(d, m) .. "}{" .. (b.volatility == 1 and "" or raw(b.volatility, m)) .. "\\sqrt{" .. raw(b.time, m) .. "}}\\right)\\right)"
        end
        return s .. rel(cut) .. v
      end
    end
    if p == "brownian" and m.kind and trim(m.kind) == "geometric" then
      local t = w:match("^E%s*%(%s*[XB]%s*%((.-)%)%s*%)$")
      if t then
        local b, x = brownian(m), T.value(t, "t")
        local v, cut = nr(b.mean(x), m)
        return "E(X(" .. raw(x, m) .. "))=x_0\\,e^{\\mu t}=" .. raw(b.start, m) .. "\\cdot e^{" .. raw(b.drift, m) .. "\\cdot " .. raw(x, m) .. "}" .. rel(cut) .. v
      end
    end
    if p ~= "queue" then
      local s, sort, _, name, t = pass(p, m, w, q, "formula")
      if sort == "poisson" then
        local l = rate(m) * t
        return "\\lambda t=" .. raw(rate(m), m) .. "\\cdot " .. raw(t, m) .. "=" .. raw(l, m) .. "\\colon\\ " .. s
      elseif p == "brownian" and sort == "normal" and t and sqrt(t) % 1 ~= 0 then
        -- Standardabweichung als Wurzel stehen lassen
        local b = brownian(m)
        if b.kind ~= "bridge" then
          local root = "{" .. (b.volatility == 1 and "" or raw(b.volatility, m) .. "\\cdot ") .. "\\sqrt{" .. raw(t, m) .. "}}"
          for d = 4, 6 do
            local from = "}{" .. decimal(b.volatility * sqrt(t), d, m.de) .. "}"
            local i, j = s:find(from, 1, true)
            while i do
              s = s:sub(1, i) .. root .. s:sub(j + 1)
              i, j = s:find(from, i + #root, true)
            end
          end
        end
      end
      return s
    end
    local x, name, pr, q0, ev = queuevalue(m, w)
    local v, cut
    if pr then v, cut = ptext(x, m) else v, cut = nr(x, m) end
    local l, u, c = raw(q0.arrival, m), raw(q0.service, m), q0.servers
    local simple = c == 1 and not q0.capacity
    local f
    if w == "rho" then f = (c == 1 and "\\frac{\\lambda}{\\mu}" or "\\frac{\\lambda}{c\\,\\mu}") .. "=\\frac{" .. l .. "}{" .. (c == 1 and "" or c .. "\\cdot ") .. u .. "}"
    elseif w == "Lq" then f = q0.capacity == nil and not simple and "\\frac{\\varrho}{1-\\varrho}\\cdot P(T_q>0)" or simple and "\\frac{\\varrho^2}{1-\\varrho}" or nil
    elseif w == "L" then
      if simple then f = "\\frac{\\varrho}{1-\\varrho}=\\frac{\\lambda}{\\mu-\\lambda}=\\frac{" .. l .. "}{" .. u .. "-" .. l .. "}"
      elseif not q0.capacity then f = "L_q+\\frac{\\lambda}{\\mu}\\approx " .. N(q0.Lq, m) .. "+" .. N(q0.busy, m) end
    elseif w == "W" then
      if simple then f = "\\frac{L}{\\lambda}=\\frac{1}{\\mu-\\lambda}=\\frac{1}{" .. u .. "-" .. l .. "}"
      else f = (q0.capacity and "\\frac{L}{\\lambda(1-p_K)}" or "\\frac{L}{\\lambda}") .. "\\approx\\frac{" .. N(q0.L, m) .. "}{" .. N(q0.enter, m) .. "}" end
    elseif w == "Wq" then f = (q0.capacity and "\\frac{L_q}{\\lambda(1-p_K)}" or "\\frac{L_q}{\\lambda}") .. "\\approx\\frac{" .. N(q0.Lq, m) .. "}{" .. N(q0.enter, m) .. "}"
    elseif simple and name:match("^p_") then
      local n = name:match("%d+")
      f = n == "0" and "1-\\varrho=1-" .. N(q0.rho, m) or "(1-\\varrho)\\,\\varrho^{" .. n .. "}" .. rel(select(2, nr(q0.rho, m))) .. N(1 - q0.rho, m) .. "\\cdot " .. N(q0.rho, m) .. "^{" .. n .. "}"
    elseif simple and w == "wait" then f = "\\varrho"
    elseif simple and ev and ev.op == ">=" and ev.n and ev.n > 0 then f = "\\varrho^{" .. raw(ev.n, m) .. "}" .. rel(select(2, nr(q0.rho, m))) .. N(q0.rho, m) .. "^{" .. raw(ev.n, m) .. "}"
    elseif ev and ev.time == "Tq" and ev.op == ">" then
      f = "P(T_q>0)\\cdot e^{-(" .. (c == 1 and "" or "c\\,") .. "\\mu-\\lambda)t}\\approx " .. (ptext(q0.wait, m)) .. "\\cdot e^{-" .. raw(c * q0.service - q0.arrival, m) .. "\\cdot " .. raw(ev.t, m) .. "}"
    elseif simple and ev and ev.time == "T" and ev.op == ">" then f = "e^{-(\\mu-\\lambda)t}=e^{-" .. raw(q0.service - q0.arrival, m) .. "\\cdot " .. raw(ev.t, m) .. "}" end
    return name .. (f and "=" .. f or "") .. rel(cut) .. v
  end)
end
return Y
