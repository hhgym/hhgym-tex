-- hhgym-numerics-iteration.lua -- Fixpunkte, Konvergenz, Einzugsbereiche, Newton mit zwei Variablen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
local K, D, M, S, B, R, warn = T.K, T.D, T.M, T.S, T.B, T.R, T.warn
local max, min, abs, floor, huge = math.max, math.min, math.abs, math.floor, math.huge
local m_ = T.math
local function finite(x) return type(x) == "number" and x == x and abs(x) < huge end
local function conv(s, z) return T.number(s, z) end
local function sign(exact) return exact and "=" or "\\approx " end

-- alle Loesungen von g(x) = x in [x1, x2]
local function fixpoints(g, x1, x2)
  local L, n = {}, 1000
  local function h(x) return g(x) - x end
  local function put(x) if #L == 0 or abs(x - L[#L]) > 1e-7 * (x2 - x1) then L[#L + 1] = x end end
  local a, fa = x1, h(x1)
  for i = 1, n do
    local b = x1 + (x2 - x1) * i / n
    local fb = h(b)
    if fa == 0 then put(a)
    elseif finite(fa) and finite(fb) and fa * fb < 0 then
      local u, v, fu = a, b, fa
      for _ = 1, 60 do
        local c = (u + v) / 2
        local fc = h(c)
        if fc * fu > 0 then u, fu = c, fc else v = c end
      end
      if abs(h((u + v) / 2)) < 1e-6 * max(1, abs(u)) then put((u + v) / 2) end     -- kein Pol
    end
    a, fa = b, fb
  end
  if fa == 0 then put(a) end
  return L
end
local function slope(g, x)
  local e = 1e-5 * max(1, abs(x))
  return (g(x + e) - g(x - e)) / (2 * e)
end
local function mapping(P, what)
  if not P.map then warn(what .. ": moeglich sind fixed point, steffensen, newton, heron und halley") end
  return P.map
end

------------------------------------------------------------------------
-- Spinnweb- und Treppendiagramm
------------------------------------------------------------------------
T.known.numCobweb = "domain;range;width;height;ticks;y ticks;grid;labels;digits;projections;arrows;fixed;tangent;root;contraction;graph label;pos;dist;statement"
T.cmd.numCobweb = function(_, m, C, a)
  local o = C.o
  local P = T.problem(a[1], "numCobweb")
  local g = mapping(P, "numCobweb")
  if not g then return end
  local r, X = P.r, {}
  for i, e in ipairs(r.x) do X[i] = e.x end
  local ca, cb = T.number(P.m.from), T.number(P.m.to)
  local square = K.bool(m.contraction, false) and ca and cb and ca < cb
  if K.bool(m.contraction, false) and not square then warn("numCobweb: contraction braucht from und to im Verfahren") end
  -- Fenster
  local lo, hi = huge, -huge
  local function see(x) if finite(x) then lo, hi = min(lo, x), max(hi, x) end end
  for _, x in ipairs(X) do see(x) end
  see(r.root)
  if square then see(ca) see(cb) end
  if hi - lo < 1e-9 then lo, hi = lo - 1, hi + 1 end
  local pad = 0.12 * (hi - lo)
  local x1, x2 = R.range(m.domain, conv)
  if not x1 then
    x1, x2 = lo - pad, hi + pad
    if lo >= 0 and x1 < 0 then x1 = 0 end
  end
  if x1 == x2 then x2 = x1 + 1 elseif x1 > x2 then x1, x2 = x2, x1 end
  local y1, y2 = R.range(m.range, conv)
  if not y1 then y1, y2 = x1, x2 end
  if y1 == y2 then y2 = y1 + 1 elseif y1 > y2 then y1, y2 = y2, y1 end
  local w = max(1, R.num(m.width, 6))
  local h = max(1, R.num(m.height, max(2, min(2 * w, w * (y2 - y1) / (x2 - x1)))))
  local V = T.view(x1, x2, y1, y2, 0, 0, w, h)
  local pos, dist = T.map(m.pos), T.map(m.dist)
  local labels = m.labels == nil and "names" or m.labels == true and "names" or m.labels
  if labels == "false" then labels = "none" end
  local d = T.int(m.digits, 3, 0, 12)

  o:stage(1)
  if square then
    local p, q = V:p(ca, ca), V:p(cb, cb)
    T.clip(C, V, function() o:rect("num contraction", p[1], p[2], q[1], q[2]) end)
  end
  local base = y1 <= 0 and y2 >= 0 and 0 or y1             -- Lage der x-Achse
  local shown, taken = {}, T.slots()
  for i, x in ipairs(X) do
    if V:inside(x) and labels ~= "none" then
      local s = "x_{" .. r.x[i].n .. "}"
      if labels == "values" then s = T.short(x, d, C.lang) elseif labels == "both" then local z, e = T.short(x, d, C.lang) s = s .. sign(e) .. z end
      local p = V:p(x, base)
      if taken(p[1], B.width(s) * (labels == "names" and 0.85 or 1) + 0.12) or pos["x" .. r.x[i].n] then shown[#shown + 1] = { i = i, s = s, p = p, w = labels == "names" and 0.5 or B.width(s) / 2 + 0.3 } end
    end
  end
  T.axes(C, V, { xticks = m.ticks, yticks = m["y ticks"] or m.ticks, grid = K.bool(m.grid, false),
    free = function(x) for _, l in ipairs(shown) do if abs(l.p[1] - x) < l.w then return false end end return true end })
  local fixed = fixpoints(g, x1, x2)
  local near                                               -- der Fixpunkt, um den es geht
  for _, x in ipairs(fixed) do if not near or abs(x - (r.root or X[1])) < abs(near - (r.root or X[1])) then near = x end end
  T.clip(C, V, function()
    o:line("num diagonal", V:p(max(x1, y1), max(x1, y1)), V:p(min(x2, y2), min(x2, y2)))
    if K.bool(m.tangent, false) and near then
      local k = slope(g, near)
      o:line("num cobweb tangent", V:p(x1, near + k * (x1 - near)), V:p(x2, near + k * (x2 - near)))
    end
    T.graph(C, V, g, "num graph")
    local arrows, proj = K.bool(m.arrows, false), K.bool(m.projections, true)
    local function seg(p, q)
      local L = abs(p[1] - q[1]) + abs(p[2] - q[2])
      if L > 0.005 then o:line("num cobweb" .. (arrows and L > 0.35 and ",num cobweb arrow" or ""), p, q) end
    end
    for i = 1, #X - 1 do
      local x, y = X[i], X[i + 1]
      if finite(y) then
        o:stage(2 * i)
        seg(V:p(x, i == 1 and base or x), V:p(x, y))
        o:stage(2 * i + 1)
        seg(V:p(x, y), V:p(y, y))
        if proj then o:line("num drop", V:p(y, y), V:p(y, base)) end
      end
    end
  end)
  if K.bool(m.fixed, true) then
    o:stage(1)
    for _, x in ipairs(fixed) do
      if V:inside(x, x) then o:node(abs(slope(g, x)) < 1 and "num fixed point" or "num fixed point,num repelling", V:p(x, x)) end
    end
  end
  for i, x in ipairs(X) do
    if V:inside(x, base) then o:stage(i == 1 and 1 or 2 * i - 1) o:node("num iterate", V:p(x, base)) end
  end
  for _, l in ipairs(shown) do
    local key = "x" .. r.x[l.i].n
    local side = T.sides[pos[key] or "below"]
    if not side then warn("pos: '" .. tostring(pos[key]) .. "' ist keine Lage") side = T.sides.below end
    local e = 0.12 + (T.cm(dist[key]) or 0)
    o:stage(l.i == 1 and 1 or 2 * l.i - 1)
    o:node("num iterate label, anchor=" .. side[3], { l.p[1] + side[1] * e, l.p[2] + side[2] * e }, "$" .. l.s .. "$")
  end
  o:stage(1)
  if K.bool(m.root, false) and near and V:inside(near, near) then
    local side = T.sides[pos.root or "above left"] or T.sides["above left"]
    local p, e = V:p(near, near), 0.12 + (T.cm(dist.root) or 0)
    o:node("num iterate label, anchor=" .. side[3], { p[1] + side[1] * e, p[2] + side[2] * e }, "$x^*$")
  end
  if m["graph label"] ~= nil and m["graph label"] ~= "none" and m["graph label"] ~= "false" then
    local s = m["graph label"]
    if s == true or s == "auto" then
      s = P.method == "fixed point" and "$g(x)=" .. M.tex(P.tg, { lang = C.lang }) .. "$" or "$g(x)$"
    else s = K.stripbraces(s) end
    T.graphlabel(C, V, g, s, pos.f, dist.f)
  end
  -- Namen
  local function co(name, x, y) if V:inside(x, y, 1e-6) then o:coordinate(C.name .. "-" .. name, V:p(x, y)) end end
  for i, x in ipairs(X) do co("x" .. r.x[i].n, x, base) if finite(X[i + 1]) then co("P" .. r.x[i].n, x, X[i + 1]) end end
  if near then co("root", near, near) end
  if K.bool(m.statement, false) then
    local s
    if near then
      local k, x = abs(slope(g, near)), T.short(near, d, C.lang)
      s = "$x^*\\approx " .. x .. "$, $|g'(x^*)|\\approx " .. T.short(floor(k * 1e8 + 0.5) / 1e8, d, C.lang) .. (abs(k - 1) < 1e-6 and "$: " or (k < 1 and "<1$: " or ">1$: "))
      s = s .. (abs(k - 1) < 1e-6 and T.say(C, "keine Aussage möglich.", "no conclusion possible.") or k < 1 and T.say(C, "anziehend.", "attracting.") or T.say(C, "abstoßend.", "repelling."))
    else s = T.say(C, "In diesem Bereich gibt es keinen Fixpunkt.", "There is no fixed point in this range.") end
    T.sentence(C, base == y1 and -0.45 or min(0, V:p(0, base)[2] - 0.45), 2 * #X + 1, s)
  end
end

------------------------------------------------------------------------
-- Fixpunktsatz von Banach
------------------------------------------------------------------------
-- Kontraktionszahl q auf [from, to], auf d Stellen aufgerundet, und die beiden Fehlerschranken
function T.contraction(P, what, d)
  if P.method ~= "fixed point" then warn(what .. ": gebraucht wird ein Verfahren fixed point") return nil end
  local a, b = T.number(P.m.from), T.number(P.m.to)
  if not a or not b or a >= b then warn(what .. ": from und to geben das Intervall an, a < b") return nil end
  local lo, hi, q = S.contraction(P.g, P.dg, a, b)
  if not lo then warn(what .. ": g oder g' ist im Intervall nicht ueberall definiert") return nil end
  local e = 10.0 ^ (d or 4)
  q = math.ceil(q * e - 1e-6) / e
  local eps = 1e-9 * (b - a)
  local Z = { a = a, b = b, lo = lo, hi = hi, q = q, into = lo >= a - eps and hi <= b + eps }
  Z.ok = Z.into and q < 1
  local x = P.r.x
  if Z.ok and #x > 1 then
    local first = abs(x[2].x - x[1].x)
    Z.first = first
    function Z.prior(n) return q ^ n / (1 - q) * first end
    function Z.posterior(n) return q / (1 - q) * abs(x[n + 1].x - x[n].x) end
  else
    if #x > 1 and not Z.ok then warn(what .. ": die Voraussetzungen des Fixpunktsatzes sind nicht erfuellt") end
    Z.prior = function() return 0 / 0 end
    Z.posterior = Z.prior
  end
  return Z
end
T.textknown.numBanach = "digits;accuracy;blank;gaps;seed;step;highlight"
T.texts.numBanach = function(a, m, C)
  local P = T.problem(a[1], "numBanach")
  local d = T.int(m.digits, 4, 1, 12)
  local Z = T.contraction(P, "numBanach", d)
  if not Z then return "" end
  local L = {}
  local function n(v) return (T.short(v, d, C.lang)) end
  local function near(v) local s, e = T.short(v, d, C.lang) return sign(e) .. s, s, e end
  local I = T.interval(C, n(Z.a), n(Z.b))
  local _, e1 = T.short(Z.lo, d, C.lang)
  local _, e2 = T.short(Z.hi, d, C.lang)
  local count = 0
  local function ask(s) count = count + 1 return { count, s } end
  L[1] = { "g(" .. I .. ")", sign(e1 and e2), ask(T.interval(C, n(Z.lo), n(Z.hi))), (Z.into and "\\subseteq " or "\\not\\subseteq ") .. I }
  L[2] = { "|g'(x)|", "\\le q=", ask(n(Z.q)), Z.q < 1 and "<1" or "\\ge 1" }
  local x = P.r.x
  if Z.ok and Z.first then
    local N = x[#x].n
    local q, f = n(Z.q), n(Z.first)
    L[3] = { "|x_{" .. N .. "}-x^*|", "\\le\\frac{q^{" .. N .. "}}{1-q}\\,|x_1-x_0|\\approx\\frac{" .. q .. "^{" .. N .. "}}{1-" .. q .. "}\\cdot " .. f .. "\\approx ", ask(n(Z.prior(N))), "\\quad\\text{(a priori)}" }
    L[4] = { "|x_{" .. N .. "}-x^*|", "\\le\\frac{q}{1-q}\\,|x_{" .. N .. "}-x_{" .. N - 1 .. "}|\\approx ", ask(n(Z.posterior(N))), "\\quad\\text{(a posteriori)}" }
    local eps = T.number(m.accuracy)
    if eps and eps > 0 and Z.first > 0 and Z.q > 0 then
      local v = math.log(eps * (1 - Z.q) / Z.first) / math.log(Z.q)
      L[5] = { "n", "\\ge\\frac{\\ln\\frac{" .. n(eps) .. "\\,\\cdot\\,(1-" .. q .. ")}{" .. f .. "}}{\\ln " .. q .. "}\\approx ", ask((T.short(v, 2, C.lang))), "\\;\\Rightarrow\\; n=" .. max(0, math.ceil(v - 1e-9)) }
    end
  end
  local G = T.gapset(m, count)
  local at = m.step and T.int(m.step, 1, 0, 99)
  local out = {}
  for i, l in ipairs(L) do
    local v = l[3][2]
    if G[l[3][1]] then v = "\\numgap{$" .. v .. "$}" end
    local u, w = l[1], "{}" .. l[2] .. v .. l[4]
    local pre = at and i > at and "\\phantom{" or at == i and K.bool(m.highlight, false) and "\\numCurrent{"
    if pre then u, w = pre .. u .. "}", pre .. w .. "}" end
    out[i] = u .. "&" .. w
  end
  return "\\ensuremath{\\begin{aligned}" .. table.concat(out, "\\\\[\\numlineskip]") .. "\\end{aligned}}"
end

------------------------------------------------------------------------
-- Konvergenzordnung und Beschleunigung
------------------------------------------------------------------------
local function small(e, C) return e == 0 and "$0$" or m_(T.sci(e, 1, C.lang)) end
T.known.numOrder = "digits;blank;gaps;seed;statement;row height"
T.cmd.numOrder = function(_, m, C, a)
  local P = T.problem(a[1], "numOrder")
  local r = P.r
  if not r.root then warn("numOrder: das Verfahren findet keine Loesung") T.sentence(C, 0.15, 1, T.result(P, C, 6)) return end
  local d = T.int(m.digits, 3, 0, 8)
  local e, rows = {}, {}
  local tiny = 1e-14 * max(1, abs(r.root))                 -- darunter zaehlt nur noch das Runden
  for i, z in ipairs(r.x) do e[i] = abs(z.x - r.root) if e[i] < tiny then e[i] = 0 end end
  local p, last, factor = S.order(e), nil, nil
  for i, z in ipairs(r.x) do
    local q = i > 1 and e[i] > 0 and e[i - 1] > 0 and e[i] / e[i - 1]
    if q then factor = q end
    if p[i] then last = p[i] end
    rows[i] = { m_(z.n), small(e[i], C), q and m_((q < 0.5 * 10.0 ^ -d and T.sci(q, 1, C.lang) or T.fixed(q, d, C.lang))) or "", p[i] and m_(T.fixed(p[i], 2, C.lang)) or "" }
  end
  local head = { "$n$", "$e_n=|x_n-x^*|$", "$e_n/e_{n-1}$", T.say(C, "Ordnung", "order") }
  local _, low = T.table(C, m, head, rows, function(_, c) return c == 1 end)
  if K.bool(m.statement, false) then
    local s
    if not last then s = T.say(C, "Für eine Schätzung der Ordnung sind mehr Schritte nötig.", "More steps are needed to estimate the order.")
    else
      local name = abs(last - 1) < 0.15 and T.say(C, "lineare Konvergenz, Faktor ungefähr $", "linear convergence, factor about $") .. T.fixed(factor, d, C.lang) .. "$"
        or abs(last - 2) < 0.3 and T.say(C, "quadratische Konvergenz", "quadratic convergence")
        or abs(last - 3) < 0.4 and T.say(C, "kubische Konvergenz", "cubic convergence")
      s = T.say(C, "Ordnung ungefähr $", "Order about $") .. T.fixed(last, 2, C.lang) .. "$" .. (name and ": " .. name or "") .. "."
    end
    T.sentence(C, low, #rows + 1, s)
  end
end

T.known.numAitken = "digits;errors;blank;gaps;seed;statement;row height"
T.cmd.numAitken = function(_, m, C, a)
  local P = T.problem(a[1], "numAitken")
  local r, X = P.r, {}
  local d = T.int(m.digits, 6, 0, 14)
  for i, z in ipairs(r.x) do X[i] = z.x end
  if #X < 3 then warn("numAitken: noetig sind mindestens zwei Schritte") end
  local A = S.aitken(X)
  local errors = K.bool(m.errors, true) and r.root
  local head = { "$n$", "$x_n$", "$\\hat x_n$" }
  if errors then head[4], head[5] = "$|x_n-x^*|$", "$|\\hat x_n-x^*|$" end
  local rows = {}
  for i, x in ipairs(X) do
    rows[i] = { m_(r.x[i].n), m_(T.fixed(x, d, C.lang)), A[i] and m_(T.fixed(A[i], d, C.lang)) or "" }
    if errors then rows[i][4], rows[i][5] = small(abs(x - r.root), C), A[i] and small(abs(A[i] - r.root), C) or "" end
  end
  local _, low = T.table(C, m, head, rows, function(_, c) return c <= 2 end)
  if K.bool(m.statement, false) then
    T.sentence(C, low, #rows + 1, "$\\hat x_n=x_n-\\frac{(x_{n+1}-x_n)^2}{x_{n+2}-2x_{n+1}+x_n}$")
    C.o:track(3, low - 1.1)
  end
end

------------------------------------------------------------------------
-- Einzugsbereiche auf der Zahlengeraden
------------------------------------------------------------------------
T.known.numBasins = "domain;range;width;height;graph;bar;samples;ticks;y ticks;labels;digits;statement"
T.cmd.numBasins = function(_, m, C, a)
  local o = C.o
  local P = T.problem(a[1] .. ", start=0.7357, steps=1", "numBasins")   -- die Startwerte waehlt das Bild
  local g = mapping(P, "numBasins")
  if not g then return end
  local x1, x2 = R.range(m.domain, conv)
  if not x1 then x1, x2 = -3, 3 end
  if x1 == x2 then x2 = x1 + 1 elseif x1 > x2 then x1, x2 = x2, x1 end
  local n = T.int(m.samples, 1200, 50, 20000)
  local roots = {}
  local function limit(x)
    for _ = 1, 200 do
      local y = g(x)
      if not finite(y) or abs(y) > 1e12 then return nil end
      if abs(y - x) < 1e-12 * max(1, abs(y)) then
        if P.family ~= "fixed" and abs(P.f(y)) > 1e-6 then return nil end
        return y
      end
      x = y
    end
  end
  local hit = {}
  for i = 1, n do
    local z = limit(x1 + (x2 - x1) * (i - 0.5) / n)
    if z then
      local k
      for j, q in ipairs(roots) do if abs(q.x - z) < 1e-5 * max(1, abs(z)) then k = q end end
      if not k then k = { x = z } roots[#roots + 1] = k end
      hit[i] = k
    end
  end
  table.sort(roots, function(p, q) return p.x < q.x end)
  for i, q in ipairs(roots) do q.i = i end
  if #roots == 0 then warn("numBasins: kein Startwert fuehrt zu einer Loesung") end
  local w, h = max(1, R.num(m.width, 10)), max(1, R.num(m.height, 4))
  local bar = max(0.05, R.num(m.bar, 0.4))
  local graph = K.bool(m.graph, true)
  local f = P.family == "fixed" and P.g or P.f
  local y1, y2 = R.range(m.range, conv)
  if not y1 then
    y1, y2 = 0, 0
    for i = 0, 100 do local y = f(x1 + (x2 - x1) * i / 100) if finite(y) and abs(y) < 1e4 then y1, y2 = min(y1, y), max(y2, y) end end
    local s = y2 - y1
    if s == 0 then s = 1 end
    y1, y2 = y1 - 0.05 * s, y2 + 0.05 * s
  end
  if y1 == y2 then y2 = y1 + 1 elseif y1 > y2 then y1, y2 = y2, y1 end
  local V = T.view(x1, x2, y1, y2, 0, 0, w, h)
  local function style(k) return k and "num basin,num basin " .. (k.i - 1) % 6 + 1 or "num basin none" end
  local top = graph and -0.55 or 0
  o:stage(1)
  if graph then
    T.axes(C, V, { xticks = m.ticks, yticks = m["y ticks"] })
    T.clip(C, V, function() T.graph(C, V, f, "num graph") if P.family == "fixed" then o:line("num diagonal", V:p(max(x1, y1), max(x1, y1)), V:p(min(x2, y2), min(x2, y2))) end end)
  end
  local from = 1
  for i = 2, n + 1 do
    if i > n or hit[i] ~= hit[from] then
      o:stage(hit[from] and hit[from].i + 1 or 1)
      o:rect(style(hit[from]), (from - 1) * w / n, top - bar, (i - 1) * w / n, top)
      from = i
    end
  end
  o:stage(1)
  o:rect("num basin frame", 0, top - bar, w, top)
  if not graph then
    local st = m.ticks and m.ticks ~= "auto" and T.number(m.ticks) or B.nice(x2 - x1, max(2, floor(w)))
    if st and st > 0 and (x2 - x1) / st < 200 then
      for i = math.ceil(x1 / st - 1e-9), floor(x2 / st + 1e-9) do
        local p = V:p(i * st, 0)[1]
        o:line("num tick", { p, top - bar - 0.1 }, { p, top - bar })
        o:node("num tick label, anchor=north", { p, top - bar - 0.13 }, m_(T.ticklabel(i * st, st, C.lang)))
      end
    end
  end
  for _, q in ipairs(roots) do
    if q.x >= x1 and q.x <= x2 then
      o:stage(q.i + 1)
      local p = V:p(q.x, P.family == "fixed" and q.x or 0)
      if graph and V:inside(q.x, P.family == "fixed" and q.x or 0) then o:node("num basin root,num basin " .. (q.i - 1) % 6 + 1, p) end
      o:node("num basin root,num basin " .. (q.i - 1) % 6 + 1, { p[1], top - bar / 2 })
      if K.bool(m.labels, true) and graph then o:node("num root label, anchor=south", { p[1], top + 0.05 }, "$z_{" .. q.i .. "}$") end
    end
  end
  local low = top - bar - (graph and 0 or 0.5)
  if K.bool(m.statement, false) and #roots > 0 then
    local s, d = {}, T.int(m.digits, 3, 0, 12)
    for i, q in ipairs(roots) do local z, e = T.short(floor(q.x * 1e9 + 0.5) / 1e9, d, C.lang) s[i] = "$z_{" .. i .. "}" .. sign(e) .. z .. "$" end
    T.sentence(C, low, #roots + 2, table.concat(s, ", "))
  end
end

------------------------------------------------------------------------
-- Newton mit zwei Variablen
------------------------------------------------------------------------
local syskeys = D.set("f;g;start;steps;tolerance;round;newton")
local memo = {}
local function system(spec, what)
  if memo[spec] then return memo[spec] end
  local p = K.parse(spec)
  for _, it in ipairs(p.order) do if not syskeys[it.k] then warn(what .. ": Angabe '" .. it.raw .. "' unbekannt") end end
  local P = {}
  local function read(k, default)
    local t, err = M.parse(p.map[k] == nil and default or p.map[k], "x", "y")
    if not t or p.map[k] == nil then warn(err or what .. ": " .. k .. "=... fehlt") end
    return t or M.parse(default, "x", "y")
  end
  P.tf, P.tg = read("f", "x^2+y^2-4"), read("g", "x*y-1")
  local s = K.splittop((K.stripbraces(type(p.map.start) == "string" and p.map.start or "1,1"):gsub(";", ",")))
  local o = { x = T.number(s[1], 1), y = T.number(s[2], 1), steps = p.map.steps and T.int(p.map.steps, 4, 1, 60),
    tol = T.number(p.map.tolerance), round = p.map.round and T.int(p.map.round, 4, 0, 12) }
  P.T = { f = P.tf, g = P.tg, fx = M.partial(P.tf, "x"), fy = M.partial(P.tf, "y"), gx = M.partial(P.tg, "x"), gy = M.partial(P.tg, "y") }
  for k, t in pairs(P.T) do o[k] = M.compile(t) end
  P.o, P.r, P.round = o, S.system(o), o.round
  if P.r.status == "flat" then warn(what .. ": die Determinante ist null, das Verfahren endet hier") end
  memo[spec] = P
  return P
end
local function pair(x, y, d, C, fixed)
  local a, e1 = T.short(x, d, C.lang)
  local b, e2 = T.short(y, d, C.lang)
  if fixed then a, b = T.fixed(x, d, C.lang), T.fixed(y, d, C.lang) end
  return "(" .. a .. (C.lang == "en" and "," or "\\,|\\,") .. b .. ")", e1 and e2
end
local function sysresult(P, C, d)
  local e = P.r.x[#P.r.x]
  if P.r.status == "flat" then return T.say(C, "Die Determinante ist null: kein weiterer Schritt möglich.", "The determinant is zero: no further step possible.") end
  if P.r.status == "diverges" or P.r.status == "undefined" then return T.say(C, "Das Verfahren findet keine Lösung.", "The method does not find a solution.") end
  local s, exact = pair(e.x, e.y, d, C)
  return (P.r.status == "exact" and T.say(C, "Lösung: ", "Solution: ") or T.say(C, "Näherung: ", "Approximation: ")) .. "$P_{" .. e.n .. "}" .. sign(exact) .. s .. "$"
end
T.known.numSystemPlot = "domain;range;width;ticks;y ticks;grid;labels;arrows;linear;curve labels;pos;dist;digits;statement"
T.cmd.numSystemPlot = function(_, m, C, a)
  local o = C.o
  local P = system(a[1], "numSystemPlot")
  local X = P.r.x
  local lo, hi, bo, to = huge, -huge, huge, -huge
  for _, e in ipairs(X) do if finite(e.x) and finite(e.y) then lo, hi, bo, to = min(lo, e.x), max(hi, e.x), min(bo, e.y), max(to, e.y) end end
  local cx, cy, half = (lo + hi) / 2, (bo + to) / 2, max(hi - lo, to - bo) * 0.75
  if half < 1e-6 then half = 1 end
  local x1, x2 = R.range(m.domain, conv)
  if not x1 or x1 >= x2 then x1, x2 = cx - half, cx + half end
  local y1, y2 = R.range(m.range, conv)
  if not y1 or y1 >= y2 then local k = (x2 - x1) / 2 y1, y2 = cy - k, cy + k end
  local w = max(1, R.num(m.width, 6))
  local V = T.view(x1, x2, y1, y2, 0, 0, w, w * (y2 - y1) / (x2 - x1))
  T.axes(C, V, { xticks = m.ticks, yticks = m["y ticks"] or m.ticks, grid = K.bool(m.grid, false) })
  local ends = {}
  local lin = m.linear and T.int(m.linear == true and 0 or m.linear, 0, 0, 60)
  T.clip(C, V, function()
    for i, k in ipairs { "f", "g" } do
      local f, best = P.o[k], nil
      for _, l in ipairs(D.contour(function(x, y) local v = f(x, y) return finite(v) and v or 1e300 end, x1, x2, y1, y2, 120, 120)) do
        local Q = {}
        for j, p in ipairs(l) do Q[j] = V:p(p[1], p[2]) end
        o:poly("num system curve,num system curve " .. i, Q, l.closed)
        for _, p in ipairs(Q) do                           -- Platz fuer den Namen: moeglichst weit oben rechts
          if p[1] < V.w - 0.5 and p[2] < V.h - 0.4 and p[1] > 0.3 and p[2] > 0.3 then
            local far = huge
            if ends[1] then far = abs(p[1] - ends[1][1]) + abs(p[2] - ends[1][2]) end
            local v = p[1] + p[2] + 3 * min(far, 1.5)
            if not best or v > best[3] then best = { p[1], p[2], v } end
          end
        end
      end
      ends[i] = best
    end
    if lin and X[lin + 1] and X[lin + 1].dx then             -- Geraden der linearen Naeherung
      local e = X[lin + 1]
      o:stage(2 * lin + 2)
      for i, c in ipairs { { e.fx, e.fy, e.f }, { e.gx, e.gy, e.g } } do
        local A, U, Z = c[1], c[2], c[1] * e.x + c[2] * e.y - c[3]
        local st = "num system tangent,num system curve " .. i
        if abs(U) * V.sx > abs(A) * V.sy * 0.2 then o:line(st, V:p(x1, (Z - A * x1) / U), V:p(x2, (Z - A * x2) / U))
        elseif A ~= 0 then o:line(st, V:p((Z - U * y1) / A, y1), V:p((Z - U * y2) / A, y2)) end
      end
    end
    for i = 2, #X do
      o:stage(2 * i - 1)
      local p, q = V:p(X[i - 1].x, X[i - 1].y), V:p(X[i].x, X[i].y)
      local L = math.sqrt((p[1] - q[1]) ^ 2 + (p[2] - q[2]) ^ 2)
      if L > 0.02 then o:line("num line" .. (K.bool(m.arrows, true) and L > 0.35 and ",num cobweb arrow" or ""), p, q) end
    end
  end)
  local pos, dist = T.map(m.pos), T.map(m.dist)
  local seen = {}
  for i, e in ipairs(X) do
    if V:inside(e.x, e.y) then
      o:stage(max(1, 2 * i - 1))
      local p, key = V:p(e.x, e.y), "P" .. e.n
      o:node("num iterate", p)
      o:coordinate(C.name .. "-" .. key, p)
      local free = true
      for _, q in ipairs(seen) do if abs(q[1] - p[1]) < 0.45 and abs(q[2] - p[2]) < 0.35 then free = false end end
      if K.bool(m.labels, true) and (free or pos[key]) then
        seen[#seen + 1] = p
        local side = T.sides[pos[key] or "above right"]
        if not side then warn("pos: '" .. tostring(pos[key]) .. "' ist keine Lage") side = T.sides["above right"] end
        local g = 0.08 + (T.cm(dist[key]) or 0)
        o:node("num iterate label, anchor=" .. side[3], { p[1] + side[1] * g, p[2] + side[2] * g }, "$P_{" .. e.n .. "}$")
      end
    end
  end
  o:stage(1)
  if K.bool(m["curve labels"], true) then
    for i, k in ipairs { "f", "g" } do
      if ends[i] then
        local side = T.sides[pos[k] or "above right"] or T.sides["above right"]
        local g = 0.06 + (T.cm(dist[k]) or 0)
        o:node("num graph label,num system label " .. i .. ", anchor=" .. side[3], { ends[i][1] + side[1] * g, ends[i][2] + side[2] * g }, "$" .. k .. "=0$")
      end
    end
  end
  if K.bool(m.statement, false) then T.sentence(C, y1 >= 0 and -0.45 or 0, 2 * #X + 1, sysresult(P, C, T.int(m.digits, 4, 0, 12))) end
end
T.known.numSystemTable = "columns;digits;blank;gaps;seed;statement;row height"
T.cmd.numSystemTable = function(_, m, C, a)
  local P = system(a[1], "numSystemTable")
  local d = T.int(m.digits, P.round or 6, 0, 14)
  local names = { n = "$n$", x = "$x_n$", y = "$y_n$", f = "$f(x_n,y_n)$", g = "$g(x_n,y_n)$", dx = "$\\Delta x$", dy = "$\\Delta y$" }
  local cols, head, rows = {}, {}, {}
  for _, c in ipairs(K.splittop(K.stripbraces(type(m.columns) == "string" and m.columns or "n,x,y,f,g"))) do
    c = K.trim(c)
    if names[c] then cols[#cols + 1], head[#head + 1] = c, names[c] else warn("numSystemTable: Spalte '" .. c .. "' gibt es nicht") end
  end
  if #cols == 0 then return end
  for i, e in ipairs(P.r.x) do
    rows[i] = {}
    for j, c in ipairs(cols) do
      rows[i][j] = c == "n" and m_(e.n) or e[c] and m_(T.fixed(e[c], d, C.lang, c ~= "x" and c ~= "y")) or ""
    end
  end
  local _, low = T.table(C, m, head, rows, function(i, j) return cols[j] == "n" or i == 1 and (cols[j] == "x" or cols[j] == "y") end)
  if K.bool(m.statement, false) then T.sentence(C, low, #rows + 1, sysresult(P, C, d)) end
end
T.textknown.numSystemSteps = "digits;matrix;blank;gaps;seed;step;highlight;statement"
T.texts.numSystemSteps = function(a, m, C)
  local P = system(a[1], "numSystemSteps")
  local d = T.int(m.digits, P.round or 4, 0, 12)
  local function n(v) return (T.short(v, d, C.lang)) end
  local function vec(x, y) return "\\begin{pmatrix}" .. x .. "\\\\" .. y .. "\\end{pmatrix}" end
  local X, out = P.r.x, {}
  if K.bool(m.matrix, true) then
    local function t(k) return M.tex(P.T[k], { lang = C.lang }) end
    out[1] = "J(x,y)&=\\begin{pmatrix}" .. t("fx") .. "&" .. t("fy") .. "\\\\" .. t("gx") .. "&" .. t("gy") .. "\\end{pmatrix}"
  end
  local G = T.gapset(m, 2 * (#X - 1))
  local at = m.step and T.int(m.step, 1, 0, 99)
  local function gap(i, s) return G[i] and "\\numgap{$" .. s .. "$}" or s end
  for i = 1, #X - 1 do
    local e, z = X[i], X[i + 1]
    local s1, x1 = pair(e.x, e.y, d, C)
    local s2, x2 = pair(z.x, z.y, d, C)
    local u = "P_{" .. e.n .. "}" .. sign(x1) .. s1 .. "\\colon"
    local w = "\\begin{pmatrix}" .. n(e.fx) .. "&" .. n(e.fy) .. "\\\\" .. n(e.gx) .. "&" .. n(e.gy) .. "\\end{pmatrix}" .. vec("\\Delta x", "\\Delta y")
      .. "=-" .. vec(n(e.f), n(e.g)) .. "\\;\\Rightarrow\\;" .. vec("\\Delta x", "\\Delta y") .. sign(select(2, T.short(e.dx, d, C.lang)) and select(2, T.short(e.dy, d, C.lang))) .. gap(2 * i - 1, vec(n(e.dx), n(e.dy)))
      .. ",\\; P_{" .. z.n .. "}" .. sign(x2) .. gap(2 * i, s2)
    local pre = at and i > at and "\\phantom{" or at == i and K.bool(m.highlight, false) and "\\numCurrent{"
    if pre then u, w = pre .. u .. "}", pre .. w .. "}" end
    out[#out + 1] = u .. "&\\;" .. w
  end
  local s = "\\ensuremath{\\begin{aligned}" .. table.concat(out, "\\\\[\\numlineskip]") .. "\\end{aligned}}"
  if K.bool(m.statement, false) and not (at and at < #X - 1) then s = s .. "\\par\\smallskip\\noindent " .. sysresult(P, C, d) end
  return s
end
end
