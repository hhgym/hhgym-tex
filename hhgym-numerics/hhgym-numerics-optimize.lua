-- hhgym-numerics-optimize.lua -- Ausgleichsrechnung, Extremstellen, lineare Optimierung
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Gerechnet wird in hhgym-base-optimize.lua. Angaben:
--   points={(0,1)(1,3)}, degree=1   oder   points={..}, f=a*e^(b*x), start={1,0.5}, steps=6
--   golden, f=.., from=, to=, steps=, maximum     parabola, f=.., start=, steps=
--   gradient, f=x^2+3*y^2, start={2,1}, rate=0.1, steps=20   (auch momentum, newton, nelder mead, annealing)
--   max={3,2}, A={1,1|4; 1,3|6}
return function(T)
local K, D, R, M, warn, N = T.K, T.D, T.R, T.M, T.warn, T.N
local O = require("hhgym-base-optimize")
local X = require("hhgym-base-matrix")
local Q = require("hhgym-base-rational")
local max, min, abs, floor, sqrt = math.max, math.min, math.abs, math.floor, math.sqrt
local m_, conv, numbers, eq, list = T.math, T.number, T.numbers, T.eq, T.list

------------------------------------------------------------------------
-- Angaben lesen
------------------------------------------------------------------------
local plane = D.set("gradient;momentum;nelder mead;annealing")
local alias = { ["golden section"] = "golden", ["nelder-mead"] = "nelder mead", ["gradient descent"] = "gradient", ["simulated annealing"] = "annealing" }
local function word(p, set) for _, it in ipairs(p.order) do local w = alias[it.k] or it.k if it.v == nil and set[w] then return w end end end
local line = D.set("golden;parabola")
function T.isoptimize(spec)
  local p = K.parse(spec)
  if p.map.max or p.map.min or p.map.degree and (p.map.points or p.map.x) then return true end
  if p.map.points and p.map.f then return true end
  if word(p, line) or p.map.f and word(p, plane) then return true end
  return p.map.f and p.map.start and #numbers(p.map.start) == 2 and not p.map.g and not p.map.h and word(p, { newton = true }) and true or false
end
local function check(p, known, words, what)
  for _, it in ipairs(p.order) do
    local w = alias[it.k] or it.k
    if not (known[it.k] or it.v == nil and words[w]) then warn(what .. ": Angabe '" .. it.raw .. "' unbekannt") end
  end
end
local memo = {}
local fitkeys = D.set("points;x;y;degree;f;start;steps;name")
local function readfit(spec, what)
  local key = "fit" .. spec
  if memo[key] then return memo[key] end
  local p = K.parse(spec)
  check(p, fitkeys, {}, what)
  local P = { xs = {}, ys = {}, qx = {}, qy = {} }
  local function put(a, b) local n = #P.xs + 1 local s, t = Q.parse(a), Q.parse(b) P.xs[n], P.ys[n] = conv(a, 0), conv(b, 0) P.qx[n], P.qy[n] = s or Q.float(P.xs[n]), t or Q.float(P.ys[n]) end
  if p.map.x then local a, b = list(p.map.x), list(p.map.y) for i = 1, min(#a, #b) do put(a[i], b[i]) end
  else for a, b in tostring(p.map.points or ""):gmatch("%(([^,()]+),([^()]+)%)") do put(K.trim(a), K.trim(b)) end end
  if #P.xs < 2 then warn(what .. ": points={(0,1)(1,3)..} mit mindestens zwei Punkten angeben") put("0", "0") put("1", "1") end
  if p.map.f then
    local src = p.map.f
    P.names = {}
    for _, k in ipairs { "a", "b", "c", "d", "k" } do if src:find("%f[%a]" .. k .. "%f[%A]") then P.names[#P.names + 1] = k end end
    if #P.names == 0 then warn(what .. ": f braucht Parameter a, b, c, d oder k") return nil end
    local function put_(p_) local s = src for i, k in ipairs(P.names) do s = s:gsub("%f[%a]" .. k .. "%f[%A]", function() return "(" .. string.format("%.17g", p_[i]) .. ")" end) end return s end
    local cache = {}
    local function fun(q)
      local z = table.concat(q, ";")
      if not cache[z] then
        local t, err = M.parse(put_(q))
        if not t then warn(what .. ": " .. err) t = M.parse("0") end
        cache[z] = M.compile(t)
      end
      return cache[z]
    end
    local s = numbers(p.map.start)
    for i = 1, #P.names do s[i] = s[i] or 1 end
    s[#P.names + 1] = nil
    P.L, P.status = O.gaussnewton(function(x, q) return fun(q)(x) end, P.xs, P.ys, s, T.int(p.map.steps, 6, 1, 100))
    P.at = function(k) return fun(P.L[k + 1].p) end
    P.f = fun(P.L[#P.L].p)
    P.p = P.L[#P.L].p
    function P.tex(C, d)                                     -- Term mit gerundeten Werten
      local q = {}
      for i, v in ipairs(P.p) do q[i] = tonumber(string.format("%." .. d .. "f", v)) end
      return "y\\approx " .. M.tex(M.parse(put_(q)), { lang = C.lang })
    end
  else
    P.degree = T.int(p.map.degree, 1, 0, 8)
    if P.degree >= #P.xs then P.degree = #P.xs - 1 warn(what .. ": zu wenige Punkte, der Grad ist jetzt " .. P.degree) end
    P.c, P.A = O.fit(P.qx, P.qy, P.degree)
    if not P.c then warn(what .. ": die Normalgleichungen sind nicht eindeutig loesbar (gleiche x-Werte?)") P.c = { Q.new(0) } end
    P.p = {}
    for i, v in ipairs(P.c) do P.p[i] = Q.value(v) end
    P.f = function(x) local s = 0 for i = #P.p, 1, -1 do s = s * x + P.p[i] end return s end
    function P.tex(C, d)
      local s, exact = "", true
      for i = #P.p, 1, -1 do
        local t, e = T.short(abs(P.p[i]), d, C.lang)
        exact = exact and e
        if t ~= "0" or #P.p == 1 then s = s .. (P.p[i] < 0 and "-" or s ~= "" and "+" or "") .. ((t == "1" and i > 1) and "" or t) .. (i == 1 and "" or i == 2 and (t == "1" and "x" or "\\,x") or (t == "1" and "" or "\\,") .. "x^{" .. i - 1 .. "}") end
      end
      return "y" .. eq(exact) .. s
    end
  end
  P.S, P.r = 0, {}
  local mean, tot = 0, 0
  for i, x in ipairs(P.xs) do P.r[i] = P.ys[i] - P.f(x) P.S = P.S + P.r[i] ^ 2 mean = mean + P.ys[i] / #P.xs end
  for _, y in ipairs(P.ys) do tot = tot + (y - mean) ^ 2 end
  P.R2 = tot > 0 and 1 - P.S / tot or 1
  memo[key] = P
  return P
end

------------------------------------------------------------------------
-- Ausgleichsrechnung
------------------------------------------------------------------------
T.known.numFit = T.look .. ";squares;residuals;curve;show;legend;names;digits;statement"
T.cmd.numFit = function(_, m, C, a)
  local P, o, d = readfit(a[1], "numFit"), C.o, T.int(m.digits, 3, 0, 10)
  if not P then return end
  local x1, x2 = min(table.unpack(P.xs)), max(table.unpack(P.xs))
  local pad = 0.08 * max(x2 - x1, 1e-9)
  x1, x2 = x1 - (x1 == 0 and 0 or pad), x2 + pad
  if x1 > 0 and x1 < 0.5 * (x2 - x1) then x1 = 0 end
  local F, L = {}, {}
  if P.L and m.show then
    for i, k in ipairs(numbers(m.show)) do k = max(0, min(#P.L - 1, floor(k))) F[i] = { P.at(k), "$k=" .. k .. "$" } end
  else F[1] = { P.f } end
  local ys = { table.unpack(P.ys) }
  for i = 0, 60 do ys[#ys + 1] = F[#F][1](x1 + (x2 - x1) * i / 60) end
  local V = T.frame(C, m, x1, x2, ys, { w = 7, h = 5 })
  local squares = K.bool(m.squares, false)
  if squares or K.bool(m.residuals, false) then
    o:stage(3)
    for i, x in ipairs(P.xs) do
      local p, q = V:p(x, P.ys[i]), V:p(x, P.f(x))
      if squares and abs(p[2] - q[2]) > 1e-3 then
        local s = abs(p[2] - q[2])
        o:rect("num error square", p[1], min(p[2], q[2]), p[1] + (P.r[i] > 0 and -s or s), max(p[2], q[2]))
      end
      o:line("num residual", p, q)
    end
  end
  if K.bool(m.curve, true) then
    T.clip(C, V, function()
      for i, f in ipairs(F) do o:stage(i + 1) T.graph(C, V, f[1], #F == 1 and "num graph" or T.comparestyle(i)) end
    end)
    if #F > 1 then for i, f in ipairs(F) do L[i] = { T.comparestyle(i), f[2], stage = i + 1 } end T.legends(C, V, m, L, true) end
  end
  o:stage(1)
  for i, x in ipairs(P.xs) do
    o:coordinate(C.name .. "-" .. i, V:p(x, P.ys[i]))
    if V:inside(x, P.ys[i], 1e-6) then o:node("num data point", V:p(x, P.ys[i])) end
  end
  if K.bool(m.statement, false) then T.sentence(C, V.low, #F + 2, "$" .. P.tex(C, d) .. "$, " .. T.say(C, "Quadratsumme $", "sum of squares $") .. T.errtex(P.S, C.lang) .. "$") end
end
T.textknown.numFitSteps = "decimals;digits;sums;blank;gaps;seed;step;highlight"
T.texts.numFitSteps = function(a, m, C)
  local P, d, dec = readfit(a[1], "numFitSteps"), T.int(m.digits, 4, 0, 10), K.bool(m.decimals, true)
  if not P or not P.A then warn("numFitSteps: nur fuer Polynome (degree=..)") return "" end
  local g, L = P.degree, {}
  local G = T.gapset(m, g + 1)
  local names = g == 1 and { "b", "m" } or nil
  local function nm(i) return names and names[i] or "c_{" .. i - 1 .. "}" end
  if K.bool(m.sums, true) then
    local s = { "n=" .. #P.xs }
    for i = 1, 2 * g do local v = i <= g and P.A[1][i + 1] or P.A[i - g + 1][g + 1] s[#s + 1] = "\\sum x" .. (i > 1 and "^{" .. i .. "}" or "") .. "=" .. T.entry(v, d, C.lang, dec) end
    L[1] = { "", table.concat(s, ",\\quad ") }
    s = {}
    for i = 0, g do s[#s + 1] = "\\sum " .. (i > 0 and "x" .. (i > 1 and "^{" .. i .. "}" or "") or "") .. "y=" .. T.entry(P.A[i + 1][g + 2], d, C.lang, dec) end
    L[2] = { "", table.concat(s, ",\\quad ") }
  end
  local A, b, u = {}, {}, {}
  for i = 1, g + 1 do A[i] = {} for j = 1, g + 1 do A[i][j] = P.A[i][j] end b[i] = { P.A[i][g + 2] } u[i] = { nm(i) } end
  L[#L + 1] = { "", T.matrix(A, C, d, { decimals = dec }) .. T.matrix(u, C, d) .. "=" .. T.matrix(b, C, d, { decimals = dec }) }
  local s = {}
  for i = 1, g + 1 do
    local t, e = T.short(P.p[i], d, C.lang)
    if not dec then t, e = T.entry(P.c[i], d, C.lang), Q.exact(P.c[i]) end
    s[i] = nm(i) .. eq(e) .. (G[i] and "\\numgap{$" .. t .. "$}" or t)
  end
  L[#L + 1] = { "", table.concat(s, ",\\quad ") }
  L[#L + 1] = { "", P.tex(C, d) }
  return T.stacked(m, L, "4pt")
end
T.known.numFitTable = "columns;digits;blank;gaps;seed;row height;statement"
T.cmd.numFitTable = function(_, m, C, a)
  local P, d = readfit(a[1], "numFitTable"), T.int(m.digits, 3, 0, 10)
  if not P then return end
  local cols = m.columns and list(m.columns) or { "x", "y", "fit", "residual", "square" }
  local head = { x = "$x$", y = "$y$", xy = "$xy$", x2 = "$x^2$", y2 = "$y^2$", fit = "$f(x)$", residual = "$y-f(x)$", square = "$(y-f(x))^2$" }
  local H, rows = {}, {}
  for c, k in ipairs(cols) do if not head[k] then warn("numFitTable: Spalte '" .. k .. "' unbekannt") return end H[c] = head[k] end
  for i, x in ipairs(P.xs) do
    local y = P.ys[i]
    local v = { x = x, y = y, xy = x * y, x2 = x * x, y2 = y * y, fit = P.f(x), residual = P.r[i], square = P.r[i] ^ 2 }
    rows[i] = {}
    for c, k in ipairs(cols) do rows[i][c] = m_((T.short(v[k], d, C.lang))) end
  end
  local _, low = T.table(C, m, H, rows, function(_, c) return cols[c] == "x" or cols[c] == "y" end)
  if K.bool(m.statement, false) then T.sentence(C, low, #rows + 1, T.say(C, "Quadratsumme $", "sum of squares $") .. (T.short(P.S, d, C.lang)) .. "$, $R^2=" .. (T.short(P.R2, d, C.lang)) .. "$") end
end
T.known.numFitIterations = "digits;blank;gaps;seed;row height"
T.cmd.numFitIterations = function(_, m, C, a)
  local P, d, rows = readfit(a[1], "numFitIterations"), T.int(m.digits, 5, 0, 12), {}
  if not P or not P.L then warn("numFitIterations: nur fuer f=.. mit Parametern") return end
  local head = { "$k$" }
  for _, k in ipairs(P.names) do head[#head + 1] = m_(k) end
  head[#head + 1] = T.say(C, "Quadratsumme", "sum of squares")
  for i, e in ipairs(P.L) do
    rows[i] = { m_(i - 1) }
    for _, v in ipairs(e.p) do rows[i][#rows[i] + 1] = m_(T.fixed(v, d, C.lang)) end
    rows[i][#rows[i] + 1] = m_(T.sig(e.S, 5, C.lang))
  end
  T.table(C, m, head, rows, function(i, c) return c == 1 or i == 1 and c < #head end)
end

------------------------------------------------------------------------
-- Extremstellen einer Funktion
------------------------------------------------------------------------
local linekeys = D.set("f;from;to;start;steps;name;maximum")
local function readline(spec, what)
  local key = "line" .. spec
  if memo[key] then return memo[key] end
  local p = K.parse(spec)
  local P = { method = word(p, D.set("golden;parabola;newton")) or "golden" }
  if P.method == "newton" then P.method = "parabola" end
  check(p, linekeys, D.set("golden;parabola;newton"), what)
  local t, err = M.parse(p.map.f or "x^2")
  if not t or not p.map.f then warn(what .. ": " .. (err or "f=.. fehlt")) t = t or M.parse("x^2") end
  P.t, P.f = t, M.compile(t)
  local n = T.int(p.map.steps, P.method == "golden" and 6 or 4, 1, 100)
  if P.method == "golden" then
    P.from, P.to = conv(p.map.from, 0), conv(p.map.to, 1)
    if P.to < P.from then P.from, P.to = P.to, P.from end
    P.top = K.bool(p.map.maximum, false)
    P.L = O.golden(P.f, P.from, P.to, n, P.top)
    local e = P.L[#P.L]
    P.x = (e.a + e.b) / 2
  else
    local d1 = M.diff(t)
    P.d1, P.d2 = M.compile(d1), M.compile(M.diff(d1))
    local x = conv(p.map.start, 1)
    P.L = {}
    for k = 0, n do
      local e = { x = x, f = P.f(x), s = P.d1(x), c = P.d2(x) }
      if not T.finite(e.f) or not T.finite(e.s) then P.status = "undefined" break end
      P.L[k + 1] = e
      if abs(e.c) < 1e-13 then P.status = "flat" break end
      x = x - e.s / e.c
    end
    if P.status then warn(what .. ": die Rechnung bricht ab, " .. (P.status == "flat" and "die zweite Ableitung ist null" or "f ist dort nicht definiert")) end
    P.x = P.L[#P.L] and P.L[#P.L].x or 0
    P.top = P.L[#P.L] and P.L[#P.L].c < 0
  end
  memo[key] = P
  return P
end
T.known.numExtremum = T.look .. ";show;intervals;points;labels;graph label;pos;dist;digits;statement"
T.cmd.numExtremum = function(_, m, C, a)
  local P, o, place, d = readline(a[1], "numExtremum"), C.o, T.places(m), T.int(m.digits, 4, 0, 12)
  local lo, hi
  if P.method == "golden" then lo, hi = P.from, P.to else
    lo, hi = math.huge, -math.huge
    for _, e in ipairs(P.L) do lo, hi = min(lo, e.x), max(hi, e.x) end
    if hi - lo < 1e-6 then lo, hi = lo - 1, hi + 1 end
    local w = hi - lo
    lo, hi = lo - 0.35 * w, hi + 0.35 * w
  end
  local ys = {}
  for i = 0, 80 do ys[i + 1] = P.f(lo + (hi - lo) * i / 80) end
  local V = T.frame(C, m, lo, hi, ys, { w = 7, h = 4.5 })
  local low = V.low
  T.clip(C, V, function()
    T.graph(C, V, P.f, "num graph")
    if P.method == "parabola" then
      local count = T.int(m.show, min(2, #P.L - 1), 0, 6)
      for k = 1, min(count, #P.L - 1) do
        local e, n = P.L[k], P.L[k + 1]
        o:stage(k + 1)
        T.graph(C, V, function(x) local h = x - e.x return e.f + e.s * h + e.c * h * h / 2 end, T.comparestyle(k + 1))
        local v = e.f - e.s ^ 2 / (2 * e.c)
        o:line("num drop", V:p(n.x, v), V:p(n.x, n.f))
        if K.bool(m.points, true) then o:node("num vertex", V:p(n.x, v)) end
      end
    end
  end)
  if K.bool(m.labels, true) then T.graphlabel(C, V, P.f, "$" .. (m["graph label"] and K.stripbraces(m["graph label"]):gsub("^%$(.*)%$$", "%1") or "f") .. "$", place("f")) end
  if P.method == "golden" then
    if K.bool(m.points, true) then
      for i, k in ipairs { "x1", "x2" } do
        local x = P.L[1][k]
        o:line("num drop", V:p(x, V.oy), V:p(x, P.f(x)))
        o:node("num point", V:p(x, P.f(x)))
        if K.bool(m.labels, true) then T.placed(C, "num iterate label", V:p(x, V.oy), place(k), P.f(x) >= V.oy and "below" or "above", 0.3, "$x_" .. i .. "$") end
      end
    end
    if K.bool(m.intervals, true) then
      local n = min(#P.L, 12)
      for k = 1, n do
        local e, y = P.L[k], V.low - 0.15 - 0.26 * k
        o:stage(k)
        o:line("num interval", { V:p(e.a, 0)[1], y }, { V:p(e.b, 0)[1], y })
        if k < #P.L then
          local better = (e.f1 < e.f2) ~= P.top
          o:node("num search point" .. (better and ",num better" or ""), { V:p(e.x1, 0)[1], y })
          o:node("num search point" .. (better and "" or ",num better"), { V:p(e.x2, 0)[1], y })
        end
      end
      low = V.low - 0.3 - 0.26 * n
    end
  else
    for k, e in ipairs(P.L) do
      o:stage(k)
      if V:inside(e.x, e.f, 1e-6) and K.bool(m.points, true) then o:node(k == #P.L and "num root" or "num point", V:p(e.x, e.f)) end
    end
    if K.bool(m.labels, true) then
      local seen = {}
      for k, e in ipairs(P.L) do
        local q, free = V:p(e.x, V.oy), true
        for _, z in ipairs(seen) do if abs(z - q[1]) < 0.42 then free = false end end
        if free and V:inside(e.x) then
          seen[#seen + 1] = q[1]
          o:stage(k)
          o:line("num drop", q, V:p(e.x, e.f))
          T.placed(C, "num iterate label", q, place("x" .. k - 1), e.f >= V.oy and "below" or "above", 0.3, "$x_{" .. k - 1 .. "}$")
        end
      end
    end
  end
  if K.bool(m.statement, false) then
    T.sentence(C, low, #P.L, (P.top and T.say(C, "Maximum", "maximum") or T.say(C, "Minimum", "minimum")) .. T.say(C, " bei $x\\approx ", " at $x\\approx ") .. (T.short(P.x, d, C.lang)) .. "$")
  end
end
T.known.numExtremumTable = "digits;blank;gaps;seed;row height"
T.cmd.numExtremumTable = function(_, m, C, a)
  local P, d, rows = readline(a[1], "numExtremumTable"), T.int(m.digits, 5, 0, 12), {}
  local function v(x) return m_(T.fixed(x, d, C.lang)) end
  local head
  if P.method == "golden" then
    head = { "$n$", "$a_n$", "$b_n$", "$x_1$", "$x_2$", "$f(x_1)$", "$f(x_2)$" }
    for k, e in ipairs(P.L) do rows[k] = { m_(k - 1), v(e.a), v(e.b), v(e.x1), v(e.x2), v(e.f1), v(e.f2) } end
  else
    head = { "$n$", "$x_n$", "$f(x_n)$", "$f'(x_n)$", "$f''(x_n)$" }
    for k, e in ipairs(P.L) do rows[k] = { m_(k - 1), v(e.x), v(e.f), v(e.s), v(e.c) } end
  end
  T.table(C, m, head, rows, function(i, c) return c == 1 or i == 1 and c <= (P.method == "golden" and 3 or 2) end)
end

------------------------------------------------------------------------
-- Zwei Veraenderliche
------------------------------------------------------------------------
local planekeys = D.set("f;start;steps;rate;momentum;size;seed;temperature;cooling;name")
local planewords = D.set("gradient;momentum;newton;nelder mead;annealing")
local titles = { gradient = { "Gradientenabstieg", "gradient descent" }, momentum = { "mit Schwung", "with momentum" }, newton = { "Newton", "Newton" },
  ["nelder mead"] = { "Nelder-Mead", "Nelder-Mead" }, annealing = { "simuliertes Abkühlen", "simulated annealing" } }
local function readplane(spec, what)
  local key = "plane" .. spec
  if memo[key] then return memo[key] end
  local p = K.parse(spec)
  check(p, planekeys, planewords, what)
  local P = { method = "gradient", rate = conv(p.map.rate, 0.1) }
  for _, it in ipairs(p.order) do local w = alias[it.k] or it.k if it.v == nil and planewords[w] then P.method = w end end
  local t, err = M.parse(p.map.f or "x^2+3y^2", "x", "y")
  if not t or not p.map.f then warn(what .. ": " .. (err or "f=.. fehlt")) t = t or M.parse("x^2+3y^2", "x", "y") end
  local fx, fy = M.partial(t, "x"), M.partial(t, "y")
  P.t, P.tx, P.ty = t, fx, fy
  P.f, P.fx, P.fy = M.compile(t), M.compile(fx), M.compile(fy)
  P.fxx, P.fxy, P.fyy = M.compile(M.partial(fx, "x")), M.compile(M.partial(fx, "y")), M.compile(M.partial(fy, "y"))
  local s = numbers(p.map.start)
  s = { s[1] or 1, s[2] or 1 }
  local o = { rate = P.rate, momentum = conv(p.map.momentum, 0.8), size = conv(p.map.size, 0.5), seed = conv(p.map.seed, 1),
    temperature = conv(p.map.temperature, 1), cooling = conv(p.map.cooling, 0.97) }
  o.steps = T.int(p.map.steps, P.method == "annealing" and 200 or P.method == "newton" and 5 or 15, 1, 2000)
  if P.method == "nelder mead" then
    P.triangles, P.L = O.neldermead(P.f, s, o), {}
    for k, S in ipairs(P.triangles) do local b = S[1] for i = 2, 3 do if S[i][3] < b[3] then b = S[i] end end P.L[k] = b end
  elseif P.method == "annealing" then P.L = O.anneal(P.f, s, o)
  else P.L, P.status = O.descent(P, P.method, s, o) end
  if P.status then warn(what .. ": " .. (P.status == "diverged" and "die Werte laufen davon, rate ist zu gross" or "die Matrix der zweiten Ableitungen ist nicht umkehrbar")) end
  P.last = P.method == "annealing" and P.L[#P.L].best or P.L[#P.L]
  P.explicitrate = p.map.rate ~= nil
  memo[key] = P
  return P
end
T.known.numDescent = T.look .. ";levels;points;with;legend;names;labels;pos;dist;digits;statement"
T.cmd.numDescent = function(_, m, C, a)
  local S = { readplane(a[1], "numDescent") }
  for _, s in ipairs(list(m.with)) do S[#S + 1] = readplane(a[1] .. "," .. s, "numDescent") end
  local o, place, d = C.o, T.places(m), T.int(m.digits, 4, 0, 10)
  local x1, x2, y1, y2 = math.huge, -math.huge, math.huge, -math.huge
  for _, P in ipairs(S) do
    local function see(p) x1, x2, y1, y2 = min(x1, p[1]), max(x2, p[1]), min(y1, p[2]), max(y2, p[2]) end
    for _, p in ipairs(P.L) do see(p) end
    for _, t in ipairs(P.triangles or {}) do for i = 1, 3 do see(t[i]) end end
  end
  local s = max(x2 - x1, y2 - y1, 1e-6)
  if x2 - x1 < 0.6 * s then local c = (x1 + x2) / 2 x1, x2 = c - 0.3 * s, c + 0.3 * s end
  if y2 - y1 < 0.6 * s then local c = (y1 + y2) / 2 y1, y2 = c - 0.3 * s, c + 0.3 * s end
  x1, x2, y1, y2 = x1 - 0.18 * s, x2 + 0.18 * s, y1 - 0.18 * s, y2 + 0.18 * s
  local V = T.frame(C, setmetatable({ range = m.range or y1 .. ":" .. y2 }, { __index = m }), x1, x2, {}, { w = 6, square = true })
  local f = S[1].f
  -- Hoehenlinien: Zahl oder Liste
  local Z = {}
  local ls = m.levels and numbers(m.levels) or { 10 }
  if #ls > 1 then Z = ls elseif (ls[1] or 0) >= 1 then
    local lo, hi = math.huge, -math.huge
    for i = 0, 40 do for j = 0, 40 do local v = f(V.x1 + (V.x2 - V.x1) * i / 40, V.y1 + (V.y2 - V.y1) * j / 40) if T.finite(v) then lo, hi = min(lo, v), max(hi, v) end end end
    for i = 1, ls[1] do Z[i] = lo + (hi - lo) * ((i - 0.4) / ls[1]) ^ 2 end
  end
  for _, z in ipairs(Z) do
    for _, l in ipairs(D.contour(function(x, y) local v = f(x, y) return T.finite(v) and v - z or 1e300 end, V.x1, V.x2, V.y1, V.y2, 90, 90)) do T.curve(C, V, "num level", l, l.closed) end
  end
  local L = {}
  T.clip(C, V, function()
    for i, P in ipairs(S) do
      local st, mk = T.comparestyle(#S == 1 and 2 or i)
      if P.triangles then
        for k, t in ipairs(P.triangles) do
          o:stage(k)
          o:poly("num simplex triangle", { V:p(t[1][1], t[1][2]), V:p(t[2][1], t[2][2]), V:p(t[3][1], t[3][2]) }, true)
        end
        st = "num compare,num simplex triangle"
      elseif P.method == "annealing" then
        for k = 2, #P.L do o:stage(2 + floor((k - 2) / max(1, #P.L - 1) * 5)) o:line("num random path", V:p(P.L[k - 1][1], P.L[k - 1][2]), V:p(P.L[k][1], P.L[k][2])) end
        st = "num random path"
      else
        for k = 2, #P.L do o:stage(k) o:line(st, V:p(P.L[k - 1][1], P.L[k - 1][2]), V:p(P.L[k][1], P.L[k][2])) end
        if K.bool(m.points, #P.L <= 40) then for k, p in ipairs(P.L) do o:stage(k) o:node(mk, V:p(p[1], p[2])) end end
      end
      L[i] = { st, titles[P.method][C.lang == "de" and 1 or 2] .. (#S > 1 and (P.method == "gradient" or P.method == "momentum") and " ($" .. (T.short(P.rate, 4, C.lang)) .. "$)" or "") }
    end
  end)
  o:stage(1)
  local p = S[1].L[1]
  if V:inside(p[1], p[2]) then
    o:node("num point", V:p(p[1], p[2]))
    if K.bool(m.labels, true) then T.placed(C, "num iterate label", V:p(p[1], p[2]), place("P0"), "above", 0.12, "$P_0$") end
  end
  o:coordinate(C.name .. "-start", V:p(p[1], p[2]))
  local z = S[1].last
  o:stage(#S[1].L)
  o:coordinate(C.name .. "-end", V:p(z[1], z[2]))
  if V:inside(z[1], z[2]) then o:node("num root", V:p(z[1], z[2])) end
  T.legends(C, V, m, L)
  if K.bool(m.statement, false) then
    T.sentence(C, V.low, #S[1].L, "$f(" .. (T.short(z[1], d, C.lang)) .. (C.lang == "de" and ";\\," or ",\\,") .. (T.short(z[2], d, C.lang)) .. ")\\approx " .. (T.short(z[3], d, C.lang)) .. "$" .. T.say(C, " nach ", " after ") .. #S[1].L - 1 .. T.say(C, " Schritten", " steps"))
  end
end
T.known.numDescentTable = "digits;every;blank;gaps;seed;row height"
T.cmd.numDescentTable = function(_, m, C, a)
  local P, d, rows = readplane(a[1], "numDescentTable"), T.int(m.digits, 4, 0, 12), {}
  local every = T.int(m.every, max(1, math.ceil(#P.L / 25)), 1, 1000)
  local kinds = { start = { "Start", "start" }, reflect = { "spiegeln", "reflect" }, expand = { "strecken", "expand" }, contract = { "stauchen", "contract" }, shrink = { "schrumpfen", "shrink" } }
  local grad = P.method == "gradient" or P.method == "momentum" or P.method == "newton"
  local head = { "$n$", "$x_n$", "$y_n$", "$f(x_n,y_n)$" }
  if C.lang == "de" then head[4] = "$f(x_n;y_n)$" end
  if grad then head[5], head[6] = "$f_x$", "$f_y$" elseif P.triangles then head[5] = T.say(C, "Schritt", "step") else head[5] = "$T$" end
  local function v(x) return m_(T.fixed(x, d, C.lang)) end
  for k = 1, #P.L, every do
    local e = P.L[k]
    local r = { m_(k - 1), v(e[1]), v(e[2]), v(e[3]) }
    if grad then r[5], r[6] = v(P.fx(e[1], e[2])), v(P.fy(e[1], e[2])) elseif P.triangles then r[5] = kinds[P.triangles[k].kind][C.lang == "de" and 1 or 2] else r[5] = v(e.T) end
    rows[#rows + 1] = r
  end
  T.table(C, m, head, rows, function(i, c) return c == 1 or i == 1 and c <= 3 end)
end

------------------------------------------------------------------------
-- Lineare Optimierung
------------------------------------------------------------------------
local lpkeys = D.set("max;min;A;name")
local function readlp(spec, what)
  local key = "lp" .. spec
  if memo[key] ~= nil then return memo[key] end
  local p = K.parse(spec)
  check(p, lpkeys, {}, what)
  local c, err = X.parse(p.map.max or p.map.min or "1,1")
  local A, bar = T.readmatrix(p.map.A or "", what)
  if not c or not A or bar ~= #c[1] or #A[1] ~= bar + 1 then warn(what .. ": max={3,2}, A={1,1|4; 1,3|6} angeben; jede Zeile heisst: links hoechstens rechts") memo[key] = false return false end
  local P = { c = c[1], n = bar, m = #A, A = {}, b = {}, down = not p.map.max }
  for i, r in ipairs(A) do
    P.A[i] = {}
    for j = 1, bar do P.A[i][j] = r[j] end
    P.b[i] = r[bar + 1]
    if Q.value(P.b[i]) < 0 then warn(what .. ": rechte Seiten duerfen nicht negativ sein") memo[key] = false return false end
  end
  local z = {}
  for j, v in ipairs(P.c) do z[j] = P.down and -v or v end
  P.L, P.status = O.simplex(z, P.A, P.b)
  function P.vertex(k)
    local e, x = P.L[k], {}
    for j = 1, P.n do x[j] = Q.new(0) end
    for i, j in ipairs(e.basis) do if j <= P.n then x[j] = e.M[i][P.n + P.m + 1] end end
    return x
  end
  P.x = P.vertex(#P.L)
  P.z = Q.new(0)
  for j = 1, P.n do P.z = P.z + P.c[j] * P.x[j] end
  memo[key] = P
  return P
end
local function names(P, m)
  local L = list(m.variables)
  return function(j) if j > P.n then return "s_{" .. j - P.n .. "}" end return L[j] or P.n <= 3 and ({ "x", "y", "z" })[j] or "x_{" .. j .. "}" end
end
T.known.numFeasible = T.look .. ";x label;y label;objective;path;direction;labels;pos;dist;digits;statement"
T.cmd.numFeasible = function(_, m, C, a)
  local P, o, place, d = readlp(a[1], "numFeasible"), C.o, T.places(m), T.int(m.digits, 3, 0, 10)
  if not P then return end
  if P.n ~= 2 then warn("numFeasible: nur fuer zwei Veraenderliche") return end
  local H, xs, ys = {}, 0, 0
  for i = 1, P.m do
    local u, v, w = Q.value(P.A[i][1]), Q.value(P.A[i][2]), Q.value(P.b[i])
    H[i] = { u, v, w }
    if u > 1e-12 then xs = max(xs, w / u) end
    if v > 1e-12 then ys = max(ys, w / v) end
  end
  local big = O.region(H, 1e6, 1e6)
  local rx, ry = 0, 0
  for _, p in ipairs(big) do if p[1] < 9e5 then rx = max(rx, p[1]) end if p[2] < 9e5 then ry = max(ry, p[2]) end end
  xs, ys = min(max(xs, 1e-3), max(rx, 1e-3) * 1.7), min(max(ys, 1e-3), max(ry, 1e-3) * 1.7)
  if xs <= 0.002 then xs = max(ys, 1) end
  if ys <= 0.002 then ys = max(xs, 1) end
  local V = T.frame(C, setmetatable({ range = m.range or "0:" .. ys * 1.08 }, { __index = m }), 0, xs * 1.08, {}, { w = 6, h = 5, defer = true, xname = m["x label"], yname = m["y label"] })
  local G = O.region(H, V.x2, V.y2)
  local pts = {}
  for i, p in ipairs(G) do pts[i] = V:p(p[1], p[2]) end
  local bb = #H + 1
  if #pts > 2 then o:stage(bb) o:poly("num feasible", pts, true) end
  V.axes()
  local function cut(u, v, w, style)                         -- Gerade u x + v y = w im Fenster
    local E = {}
    local function try(x, y) if V:inside(x, y, 1e-9) then for _, e in ipairs(E) do if abs(e[1] - x) + abs(e[2] - y) < 1e-9 then return end end E[#E + 1] = { x, y } end end
    if abs(v) > 1e-12 then try(V.x1, (w - u * V.x1) / v) try(V.x2, (w - u * V.x2) / v) end
    if abs(u) > 1e-12 then try((w - v * V.y1) / u, V.y1) try((w - v * V.y2) / u, V.y2) end
    if #E >= 2 then o:line(style, V:p(E[1][1], E[1][2]), V:p(E[2][1], E[2][2])) return E[1][1] >= E[2][1] and E[1] or E[2] end
  end
  local romans = { "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X" }
  for i, h in ipairs(H) do
    o:stage(i)
    local e = cut(h[1], h[2], h[3], "num constraint")
    if e and K.bool(m.labels, true) then
      local q = V:p(e[1], e[2])
      T.placed(C, "num constraint label", q, place(romans[i] or tostring(i)), e[2] <= V.y1 + 1e-6 and "above right" or "right", 0.06, romans[i] or tostring(i))
    end
  end
  local u, v = Q.value(P.c[1]), Q.value(P.c[2])
  local opt = { Q.value(P.x[1]), Q.value(P.x[2]) }
  o:stage(bb + 1)
  if K.bool(m.objective, true) and P.status == "optimal" then
    cut(u, v, u * opt[1] + v * opt[2], "num objective")
    if K.bool(m.direction, true) then                        -- dorthin waechst (oder faellt) der Zielwert
      local s = P.down and -1 or 1
      local gx, gy = s * u / V.sx * 1.0, s * v / V.sy * 1.0
      local l = sqrt(gx * gx + gy * gy)
      if l > 1e-12 then
        local p = V:p(opt[1], opt[2])
        o:line("num objective arrow", p, { p[1] + 0.9 * gx / l, p[2] + 0.9 * gy / l })
      end
    end
  end
  if K.bool(m.path, false) then
    local W = {}
    for k = 1, #P.L do local x = P.vertex(k) W[k] = V:p(Q.value(x[1]), Q.value(x[2])) end
    for k = 2, #W do o:stage(bb + k) o:line("num simplex path", W[k - 1], W[k]) end
    for k = 1, #W do o:stage(bb + k) o:node("num point", W[k]) end
  end
  if P.status == "optimal" then
    o:stage(bb + 1)
    o:node("num root", V:p(opt[1], opt[2]))
    o:coordinate(C.name .. "-optimum", V:p(opt[1], opt[2]))
  end
  if K.bool(m.statement, false) then
    local t
    if P.status == "optimal" then t = (P.down and T.say(C, "Minimum $", "minimum $") or T.say(C, "Maximum $", "maximum $")) .. T.entry(P.z, d, C.lang) .. "$" .. T.say(C, " in $(", " at $(") .. T.entry(P.x[1], d, C.lang) .. "\\,|\\," .. T.entry(P.x[2], d, C.lang) .. ")$"
    else t = T.say(C, "Der Zielwert ist nicht beschränkt.", "The objective value is unbounded.") end
    T.sentence(C, V.low, bb + 1, t)
  end
end
T.textknown.numSimplex = "variables;mark;decimals;digits;statement;blank;gaps;seed;step;highlight"
T.texts.numSimplex = function(a, m, C)
  local P, d, dec = readlp(a[1], "numSimplex"), T.int(m.digits, 4, 0, 10), K.bool(m.decimals, false)
  if not P then return "" end
  local name, L = names(P, m), {}
  local w, count = P.n + P.m + 1, 0
  local G = T.gapset(m, #P.L * (P.m + 1) * w)
  for k, e in ipairs(P.L) do
    local rows, head = {}, { "" }
    for j = 1, w - 1 do head[#head + 1] = name(j) end
    head[#head + 1] = "b"
    for i = 1, P.m + 1 do
      local r = { i <= P.m and name(e.basis[i]) or "z" }
      for j = 1, w do
        count = count + 1
        local s = T.entry(e.M[i][j], d, C.lang, dec)
        if G[count] and k > 1 then s = "\\numgap{$" .. s .. "$}" end
        if i == e.row and j == e.col and K.bool(m.mark, true) then s = "\\numMarked{num pivot}{" .. s .. "}" end
        r[#r + 1] = s
      end
      rows[i] = table.concat(r, "&")
    end
    local stretch = table.concat(rows):find("\\frac", 1, true) and "[2pt]" or ""
    local z = table.remove(rows)
    local t = "\\begin{array}{r|" .. ("r"):rep(w - 1) .. "|r}" .. table.concat(head, "&") .. "\\\\\\hline " .. table.concat(rows, "\\\\" .. stretch) .. "\\\\" .. stretch .. "\\hline " .. z .. "\\end{array}"
    if e.row then t = t .. "\\qquad\\numOperation{" .. name(e.col) .. "\\text{" .. T.say(C, " hinein, ", " enters, ") .. "}" .. name(e.basis[e.row]) .. "\\text{" .. T.say(C, " hinaus", " leaves") .. "}}" end
    L[k] = { "", t }
  end
  local s = T.stacked(m, L, "8pt")
  if K.bool(m.statement, false) and not (m.step and T.int(m.step, 1, 0, 99) < #L) then
    local t = {}
    for j = 1, P.n do t[j] = "$" .. name(j) .. "=" .. T.entry(P.x[j], d, C.lang, dec) .. "$" end
    s = s .. "\\par\\smallskip\\noindent " .. (P.status == "optimal" and T.say(C, "Lösung: ", "Solution: ") .. table.concat(t, ", ") .. T.say(C, ", Zielwert $", ", objective value $") .. T.entry(P.z, d, C.lang, dec) .. "$"
      or T.say(C, "Der Zielwert ist nicht beschränkt.", "The objective value is unbounded."))
  end
  return s
end

------------------------------------------------------------------------
-- Einzelne Werte
------------------------------------------------------------------------
function T.optimizequantity(spec, what, C)
  local p = K.parse(spec)
  local k, i = K.trim(what):match("^([%a ]-)%s*(%d*)$")
  i = tonumber(i)
  if p.map.max or p.map.min then
    local P = readlp(spec, "numValue")
    if not P then return 0 end
    if k == "value" then return Q.value(P.z) elseif k == "x" then return Q.value(P.x[i or 1] or 0) elseif k == "y" then return Q.value(P.x[2] or 0) end
  elseif p.map.points or p.map.degree then
    local P = readfit(spec, "numValue")
    if not P then return 0 end
    if k == "coefficient" then return P.p[(i or 0) + 1] or 0 elseif k == "sum" then return P.S elseif k == "quality" then return P.R2 end
    for j, n in ipairs(P.names or {}) do if n == k then return P.p[j] end end
  elseif word(p, line) then
    local P = readline(spec, "numValue")
    if k == "x" then return P.x elseif k == "value" then return P.f(P.x) end
  else
    local P = readplane(spec, "numValue")
    local e = i and P.L[i + 1] or P.last
    if k == "x" then return e[1] elseif k == "y" then return e[2] elseif k == "value" then return e[3] end
  end
  warn("numValue: Groesse '" .. what .. "' unbekannt")
  return 0
end
end
