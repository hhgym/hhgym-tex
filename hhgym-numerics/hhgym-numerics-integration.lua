-- hhgym-numerics-integration.lua -- Riemann-Summen und Naeherungen fuer Integrale
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Gerechnet wird in hhgym-base-quadrature.lua. Eine Angabe heisst zum Beispiel
-- "lower, f=x^2, from=0, to=2, n=4"; T.integral(spec, befehl) liest sie und rechnet.
return function(T)
local K, D, M, B, R, warn = T.K, T.D, T.M, T.B, T.R, T.warn
local I = require("hhgym-base-quadrature")
local View = require("hhgym-base-view")
local max, min, abs, floor, ceil, huge = math.max, math.min, math.abs, math.floor, math.ceil, math.huge
local m_ = T.math
local function finite(x) return type(x) == "number" and x == x and abs(x) < huge end
local function conv(s, z) return T.number(s, z) end
local function sign(exact) return exact and "=" or "\\approx " end
local DX = "\\,\\mathrm{d}x"

------------------------------------------------------------------------
-- Angabe lesen und rechnen
------------------------------------------------------------------------
local alias = { mid = "midpoint", trapezium = "trapezoid", ["simpson 3-8"] = "simpson 3/8", ["three eighths"] = "simpson 3/8", montecarlo = "monte carlo" }
local keys = D.set("f;from;to;n;cuts;at;points;seed;order;tolerance;rule")
local titles = { left = { "linke Summe", "left sum" }, right = { "rechte Summe", "right sum" }, midpoint = { "Mittelsumme", "midpoint sum" },
  lower = { "Untersumme", "lower sum" }, upper = { "Obersumme", "upper sum" }, random = { "zufällige Stellen", "random points" },
  at = { "Riemann-Summe", "Riemann sum" }, points = { "Riemann-Summe", "Riemann sum" }, trapezoid = { "Trapezregel", "trapezoidal rule" },
  simpson = { "Simpsonregel", "Simpson's rule" }, ["simpson 3/8"] = { "3/8-Regel", "3/8 rule" }, boole = { "Boole-Regel", "Boole's rule" },
  gauss = { "Gauß-Quadratur", "Gaussian quadrature" }, adaptive = { "adaptiv", "adaptive" }, ["monte carlo"] = { "Monte Carlo", "Monte Carlo" } }
local function title(P, C) return titles[P.rule][C.lang == "de" and 1 or 2] end
local function rule_of(it)
  local w = it.v == nil and (alias[it.k] or it.k)
  if w == "kepler" then return "simpson", 1 end
  return w and w ~= "at" and w ~= "points" and I.family[w] and w or nil
end
-- gehoert die Angabe zu einem Integral? (fuer \numValue)
function T.isintegral(spec)
  for _, it in ipairs(K.parse(spec).order) do if rule_of(it) or it.k == "n" or it.k == "cuts" or (it.k == "from" or it.k == "to") and tostring(it.v):find("inf") then return true end end
  return false
end
local function limit(s, default)
  if type(s) == "string" then
    local t = K.trim(s)
    if t == "infinity" or t == "inf" then return huge elseif t == "-infinity" or t == "-inf" then return -huge end
  end
  return T.number(s, default)
end
local memo = {}
function T.integral(spec, what, more)
  local key = spec .. "|" .. (more or "")
  if memo[key] then return memo[key] end
  local p = K.parse(more and spec .. "," .. more or spec)
  local m, rule, fix = p.map, nil, nil
  for _, it in ipairs(p.order) do
    local w, n = rule_of(it)
    if w then rule, fix = w, n
    elseif it.k == "rule" then rule = alias[it.v] or it.v
    elseif not keys[it.k] then warn(what .. ": Angabe '" .. it.raw .. "' unbekannt") end
  end
  if rule and not I.family[rule] then warn(what .. ": Regel '" .. rule .. "' gibt es nicht") rule = nil end
  local P = { given = rule ~= nil or m.at ~= nil or m.points ~= nil, m = m }
  P.rule = rule or m.points and "points" or m.at and "at" or "midpoint"
  local t, err = M.parse(m.f == nil and "x^2" or m.f)
  if m.f == nil then warn(what .. ": f=... fehlt, es gilt f=x^2") elseif not t then warn(err) t = M.parse("x^2") end
  P.t, P.f = t, M.compile(t)
  P.a, P.b = limit(m.from, 0), limit(m.to, 1)
  P.improper = abs(P.a) == huge or abs(P.b) == huge
  if P.a > P.b then warn(what .. ": from muss kleiner sein als to") P.a, P.b = P.b, P.a elseif P.a == P.b then P.b = P.a + 1 end
  P.n = fix or T.int(m.n, P.rule == "monte carlo" and 200 or P.rule == "gauss" and 1 or 4, 1, P.rule == "monte carlo" and 100000 or 1000000)
  P.order = T.int(m.order, 2, 1, 12)
  if type(m.cuts) == "string" and not P.improper then
    if K.trim(m.cuts) == "random" then P.cuts = I.randomcuts(P.a, P.b, P.n, T.int(m.seed, 1, 0, 1000000))
    else
      local L = R.list(m.cuts, conv)
      table.sort(L)
      if m.from == nil and L[1] then P.a = L[1] end
      if m.to == nil and L[1] then P.b = L[#L] end
      local c = { P.a }
      for _, x in ipairs(L) do if x > c[#c] + 1e-12 and x < P.b - 1e-12 then c[#c + 1] = x end end
      c[#c + 1] = P.b
      P.cuts = c
    end
    P.n = #P.cuts - 1
  end
  P.o = { f = P.f, a = P.a, b = P.b, rule = P.rule, n = P.n, cuts = P.cuts, at = T.number(m.at, 0.5), seed = T.int(m.seed, 1, 0, 1000000),
    order = P.order, tol = T.number(m.tolerance, 0.001), points = m.points and R.list(m.points, conv) }
  if P.improper then P.r = { strips = {}, sum = 0, h = 0, equal = true }
  else P.r = I.run(P.o) end
  if P.rule == "adaptive" then P.n = #P.r.strips end
  if P.rule == "points" and not P.improper then
    for i, e in ipairs(P.r.strips) do
      local x = e.nodes[1].x
      if not P.o.points[i] then warn(what .. ": points braucht " .. P.n .. " Stellen") break
      elseif x < e.a - 1e-9 or x > e.b + 1e-9 then warn(what .. ": die Stelle " .. x .. " liegt nicht in Streifen " .. i) end
    end
  end
  if not finite(P.r.sum) then warn(what .. ": f ist nicht ueberall definiert") P.bad = true end
  function P.exact()
    if P.ex == nil then P.ex = I.exact(P.f, P.a, P.b) or false end
    return P.ex or nil
  end
  memo[key] = P
  return P
end
local function symbol(P) return (P.rule == "trapezoid" and "T" or "S") .. "_{" .. P.n .. "}" end
local function interval_tex(P, C, d)
  local function l(x) return x == huge and "\\infty" or x == -huge and "-\\infty" or (T.short(x, d or 6, C.lang)) end
  return "\\int_{" .. l(P.a) .. "}^{" .. l(P.b) .. "}"
end
-- Werte zeigen: Rundungsreste weglassen
local function clean(x) local r = floor(x * 1e10 + 0.5) / 1e10 return abs(r - x) < 1e-12 * max(1, abs(x)) and r or x end
local function val(x, d, C) if not finite(x) then return "\\text{--}", true end 
  x = clean(x)
  local s, exact = T.short(x, d, C.lang)
  if not exact then s = T.short(x * (1 + 1e-13), d, C.lang) end   -- 0,03125 wird 0,0313
  return s, exact
end
local function eq(x, d, C) local s, e = val(x, d, C) return sign(e) .. s end
local function result(P, C, d, sep)
  local s = title(P, C) .. ": $" .. symbol(P) .. eq(P.r.sum, d, C) .. "$"
  local e = P.exact()
  if e then s = s .. (sep or ", ") .. ((sep or C.lang == "de") and "Integral: $" or "integral: $") .. interval_tex(P, C) .. "f(x)" .. DX .. eq(e, d, C) .. "$" end
  return s
end

function T.integralquantity(spec, what, C)
  local P = T.integral(spec, "numValue")
  what = K.trim(what)
  if what == "sum" then return P.r.sum elseif what == "h" then return P.r.h elseif what == "n" then return P.n
  elseif what == "lower" or what == "upper" then return T.integral(spec, "numValue", what).r.sum
  elseif what == "difference" then return T.integral(spec, "numValue", "upper").r.sum - T.integral(spec, "numValue", "lower").r.sum
  elseif what == "bound" then local E = T.integralbound(P, "numValue") return E and E.value or 0
  elseif what == "exact" or what == "error" then
    local e = P.exact()
    if not e then warn("numValue: das Integral ist nicht bestimmbar") return 0 end
    return what == "exact" and e or abs(P.r.sum - e)
  elseif what == "status" then return 0, result(P, C, C.digits or 6) end
  warn("numValue: Groesse '" .. what .. "' unbekannt")
  return 0
end

------------------------------------------------------------------------
-- Bild
------------------------------------------------------------------------
-- Flaeche zwischen y = p(x) und der x-Achse, an Nullstellen geteilt; k Strecken
local function area(C, V, p, a, b, k, style, minus)
  local run, sgn = {}, 0
  local function flush()
    if #run > 1 then
      local Q = {}
      for i, z in ipairs(run) do Q[i] = V:p(z[1], z[2]) end
      Q[#Q + 1], Q[#Q + 2] = V:p(run[#run][1], 0), V:p(run[1][1], 0)
      if sgn ~= 0 then C.o:poly(sgn < 0 and style .. "," .. minus or style, Q, true) end
    end
  end
  local px, py
  for i = 0, k do
    local x = i == k and b or a + (b - a) * i / k
    local y = p(x)
    if not finite(y) then flush() run, sgn, px = {}, 0, nil
    else
      if px and py * y < 0 then
        local z = px + (x - px) * py / (py - y)
        run[#run + 1] = { z, 0 }
        flush()
        run, sgn = { { z, 0 } }, 0
      end
      run[#run + 1] = { x, y }
      if y ~= 0 then sgn = y > 0 and 1 or -1
      elseif sgn ~= 0 then flush() run, sgn = { { x, 0 } }, 0 end  -- Nullstelle genau getroffen
      px, py = x, y
    end
  end
  flush()
end
-- Polynom durch die Stuetzstellen eines Streifens
local function through(L)
  return function(x)
    local s = 0
    for i, p in ipairs(L) do
      local w = p.y
      for j, q in ipairs(L) do if j ~= i then w = w * (x - q.x) / (p.x - q.x) end end
      s = s + w
    end
    return s
  end
end
local function bar(o, V, x1, x2, y, style) local p, q = V:p(x1, 0), V:p(x2, y) o:rect(style, p[1], p[2], q[1], q[2]) end

-- Fenster fuer mehrere Rechnungen
local function window(P, m, w, h, X, Y, more)
  local a, b = P.a, P.b
  local x1, x2 = R.range(m.domain, conv)
  if not x1 then
    if P.improper then
      x1, x2 = a > -huge and a - 0.5 or b < huge and b - 6 or -4, b < huge and b + 0.5 or a > -huge and a + 6 or 4
    else local s = 0.12 * (b - a) x1, x2 = a - s, b + s end
    if a >= 0 and x1 < 0 then x1 = P.improper and x1 or -0.06 * (b - a) end
  end
  if x1 == x2 then x2 = x1 + 1 elseif x1 > x2 then x1, x2 = x2, x1 end
  local y1, y2 = R.range(m.range, conv)
  if not y1 then
    y1, y2 = 0, 0
    local L = {}
    local function see(y) if finite(y) then y1, y2 = min(y1, y), max(y2, y) end end
    if P.improper or more == "pole" then                    -- einen Pol am Rand nicht verfolgen
      for i = 0, 200 do local y = P.f(max(x1, a) + (min(x2, b) - max(x1, a)) * i / 200) if finite(y) then L[#L + 1] = y end end
      table.sort(L)
      see(L[max(1, floor(0.03 * #L))]) see(L[max(1, ceil(0.95 * #L))])
    else
      for i = 0, 100 do see(P.f(a + (b - a) * i / 100)) end
      for _, e in ipairs(P.r.strips) do
        for _, z in ipairs(e.nodes) do see(z.y) end
        if I.family[P.rule] == "cotes" and #e.nodes > 2 then   -- auch die Parabel soll ganz ins Bild
          local q = through(e.nodes)
          for i = 1, 19 do see(q(e.a + e.h * i / 20)) end
        end
      end
    end
    if P.r.box then see(P.r.box[1]) see(P.r.box[2]) end
    local s = y2 - y1
    if s == 0 then s = 1 y2 = 1 end
    y1, y2 = y1 < 0 and y1 - 0.08 * s or 0, y2 + (y2 > 0 and 0.08 * s or 0)
  end
  if y1 == y2 then y2 = y1 + 1 elseif y1 > y2 then y1, y2 = y2, y1 end
  return T.view(x1, x2, y1, y2, X, Y, w, h)
end

local function paint(C, V, P, m, spec, small)
  local o, f, r = C.o, P.f, P.r
  local labels = m.labels == true and "names" or m.labels or "none"
  if labels == "false" then labels = "none" end
  if labels ~= "none" and labels ~= "names" and labels ~= "values" then warn("numIntegral: labels kennt names, values und none") labels = "none" end
  local d = T.int(m.digits, 3, 0, 12)
  local cuts = {}
  for i, e in ipairs(r.strips) do cuts[i] = e.a cuts[i + 1] = e.b end
  if #cuts == 0 and not P.improper then cuts = { P.a, P.b } end
  local shown, taken = {}, T.slots()
  if labels ~= "none" and (V.y1 <= 0 and V.y2 >= 0) then
    for i, x in ipairs(cuts) do
      if V:inside(x) then
        local s = labels == "names" and "x_{" .. i - 1 .. "}" or (T.short(x, d, C.lang))
        local X = V:p(x, 0)[1]
        if taken(X, B.width(s) + 0.1) then shown[#shown + 1] = { X, s, B.width(s) / 2 + 0.3 } end
      end
    end
  end
  o:stage(1)
  if m.area ~= nil and K.bool(m.area, false) then
    T.clip(C, V, function() area(C, V, f, max(P.a, V.x1), min(P.b, V.x2), 160, "num area", "num area negative") end)
  end
  -- Streifen
  local strips = K.bool(m.strips, true) and not P.improper
  local bounds = K.bool(m.bounds, false) and strips and P.rule ~= "monte carlo"
  local lo = bounds and T.integral(spec, "numIntegral", "lower").r.strips
  local up = bounds and T.integral(spec, "numIntegral", "upper").r.strips
  T.clip(C, V, function()
    if bounds then
      for i, e in ipairs(lo) do
        o:stage(i + 1)
        local u, v = e.nodes[1].y, up[i].nodes[1].y
        local base = u > 0 and u or v < 0 and v or 0
        if base ~= 0 then bar(o, V, e.a, e.b, base, base < 0 and "num strip,num strip negative" or "num strip") end
        local p, q = V:p(e.a, u), V:p(e.b, v)
        if v > u then o:rect("num strip,num strip difference", p[1], p[2], q[1], q[2]) end
      end
    elseif strips and P.rule ~= "monte carlo" then
      local family = I.family[P.rule]
      for i, e in ipairs(r.strips) do
        o:stage(i + 1)
        if family == "riemann" then
          local y = e.nodes[1].y
          if y ~= 0 and finite(y) then bar(o, V, e.a, e.b, y, y < 0 and "num strip,num strip negative" or "num strip") end
        elseif family == "gauss" then                       -- Breite der Rechtecke = Gewichte
          local x = e.a
          for _, z in ipairs(e.nodes) do
            if finite(z.y) and z.y ~= 0 then bar(o, V, x, x + z.w, z.y, z.y < 0 and "num strip,num strip negative" or "num strip") end
            x = x + z.w
          end
        else area(C, V, through(e.nodes), e.a, e.b, P.rule == "trapezoid" and 1 or 24, "num strip", "num strip negative") end
      end
    end
  end)
  o:stage(1)
  T.axes(C, V, { xticks = small and m.ticks == nil and "none" or m.ticks, yticks = small and m["y ticks"] == nil and "none" or m["y ticks"], grid = K.bool(m.grid, false),
    free = function(X) for _, l in ipairs(shown) do if abs(l[1] - X) < l[3] then return false end end return true end })
  T.clip(C, V, function() T.graph(C, V, f, "num graph") end)
  -- Monte Carlo
  if strips and P.rule == "monte carlo" then
    local p, q = V:p(P.a, r.box[1]), V:p(P.b, r.box[2])
    o:rect("num random box", p[1], p[2], q[1], q[2])
    if #r.points > 3000 then warn("numIntegral: gezeichnet werden nur die ersten 3000 Punkte") end
    for i, z in ipairs(r.points) do
      if i > 3000 then break end
      o:stage(2)
      o:node("num random point,num random " .. (z[3] > 0 and "hit" or z[3] < 0 and "hit negative" or "miss"), V:p(z[1], z[2]))
    end
  end
  -- Zwischenstellen, Werte
  local dots = K.bool(m.points, #r.strips <= 20 and not small and not bounds)
  if strips then
    for i, e in ipairs(r.strips) do
      o:stage(i + 1)
      if dots then for _, z in ipairs(e.nodes) do if finite(z.y) and V:inside(z.x, z.y, 0.01) then o:node("num point,num sample point", V:p(z.x, z.y)) end end end
      if K.bool(m.values, false) and not bounds then
        local s = val(e.area, d, C)
        local mean = e.area / e.h
        if B.width(s) + 0.08 < e.h * V.sx and abs(mean) * V.sy > 0.45 then o:node("num strip value", V:p((e.a + e.b) / 2, mean / 2), m_(s)) end
      end
    end
  end
  o:stage(1)
  for _, l in ipairs(shown) do
    o:line("num tick", { l[1], V:p(0, 0)[2] - 0.07 }, { l[1], V:p(0, 0)[2] + 0.07 })
    o:node("num cut label, anchor=north", { l[1], V:p(0, 0)[2] - 0.1 }, m_(l[2]))
  end
  if m["graph label"] ~= nil and m["graph label"] ~= "none" and m["graph label"] ~= "false" then
    local s = m["graph label"]
    if s == true or s == "auto" then s = "$f(x)=" .. M.tex(P.t, { lang = C.lang }) .. "$" else s = K.stripbraces(s) end
    local pos, dist = T.map(m.pos), T.map(m.dist)
    T.graphlabel(C, V, f, s, pos.f, dist.f)
  end
end
local look = "domain;range;ticks;y ticks;grid;labels;digits;points;values;bounds;strips;area;graph label;pos;dist"
T.known.numIntegral = look .. ";width;height;statement"
T.cmd.numIntegral = function(_, m, C, a)
  local P = T.integral(a[1], "numIntegral")
  if P.bad then return end
  if P.improper then warn("numIntegral: fuer unendliche Grenzen gibt es \\numImproperPlot") return end
  if #P.r.strips > 500 then warn("numIntegral: mehr als 500 Streifen werden nicht gezeichnet") return end
  local V = window(P, m, max(1, R.num(m.width, 8)), max(1, R.num(m.height, 5)), 0, 0)
  paint(C, V, P, m, a[1])
  local o = C.o
  o:stage(1)
  for i, e in ipairs(P.r.strips) do
    o:coordinate(C.name .. "-x" .. i - 1, V:p(e.a, 0))
    if i == #P.r.strips then o:coordinate(C.name .. "-x" .. i, V:p(e.b, 0)) end
    o:coordinate(C.name .. "-P" .. i, V:p(e.nodes[1].x, e.nodes[1].y))
  end
  if K.bool(m.statement, false) then
    local d, s = T.int(m.digits, 4, 0, 12), nil
    if K.bool(m.bounds, false) and P.rule ~= "monte carlo" then
      local lo, up = T.integral(a[1], "numIntegral", "lower").r.sum, T.integral(a[1], "numIntegral", "upper").r.sum
      local u, x = val(lo, d, C)
      local v, y = val(up, d, C)
      s = "$" .. u .. (x and "" or "\\ldots") .. "\\le " .. interval_tex(P, C) .. "f(x)" .. DX .. "\\le " .. v .. (y and "" or "\\ldots") .. "$"
      if not (x and y) then s = "$" .. interval_tex(P, C) .. "f(x)" .. DX .. T.say(C, "$ liegt zwischen $", "$ lies between $") .. u .. T.say(C, "$ und $", "$ and $") .. v .. "$" .. T.say(C, " (gerundet)", " (rounded)") end
    else s = result(P, C, d, V.w < 7 and "\\\\" or nil) end
    local low = V.y1 >= 0 and -0.45 or 0
    if V.w < 7 then s = "\\shortstack[l]{" .. s .. "}" o:track(0, low - 1.2) end   -- schmales Bild: zwei Zeilen
    T.sentence(C, low, #P.r.strips + 3, s)
  end
end

-- feinere Zerlegungen nebeneinander
local function counts(s, what)
  local L = {}
  for _, v in ipairs(R.list("{" .. s .. "}", conv)) do if v >= 1 and v <= 1000000 then L[#L + 1] = floor(v + 0.5) else warn(what .. ": die Zahl der Streifen muss zwischen 1 und 1000000 liegen") end end
  if #L == 0 then warn(what .. ": keine Zahl der Streifen angegeben") L = { 4 } end
  return L
end
T.known.numIntegralRefine = look .. ";width;height;distance;columns;captions"
T.cmd.numIntegralRefine = function(_, m, C, a)
  local L = counts(a[2], "numIntegralRefine")
  local w, h, gap = max(1, R.num(m.width, 4)), max(0.5, R.num(m.height, 3)), R.num(m.distance, 0.9)
  local per = T.int(m.columns, 3, 1, 20)
  local captions = K.bool(m.captions, true)
  local first = 0
  for i, n in ipairs(L) do
    if n > 500 then warn("numIntegralRefine: hoechstens 500 Streifen") n = 500 end
    local more = "n=" .. n
    local P = T.integral(a[1], "numIntegralRefine", more)
    if P.bad or P.improper then return end
    local c, z = (i - 1) % per, (i - 1) // per
    local V = window(P, m, w, h, c * (w + gap), -z * (h + (captions and 1.5 or 0.9)))
    local o = C.o                                           -- alle Teile eines Bildes sind ein Schritt
    local stage = o.stage
    o.stage = function(self) stage(self, i) end
    paint(C, V, P, m, a[1] .. "," .. more, true)
    if captions then
      local d, s = T.int(m.digits, 3, 0, 12), nil
      if K.bool(m.bounds, false) then
        s = "$n=" .. n .. "$: $" .. val(T.integral(a[1], "", more .. ",lower").r.sum, d, C) .. T.say(C, "$ bis $", "$ to $") .. val(T.integral(a[1], "", more .. ",upper").r.sum, d, C) .. "$"
      else s = "$" .. symbol(P) .. eq(P.r.sum, d, C) .. "$" end
      o:node("num caption, anchor=north", { V.X + w / 2, V.Y - 0.3 }, s)
    end
    o.stage = nil
  end
end

------------------------------------------------------------------------
-- Tabellen
------------------------------------------------------------------------
local function list(s) local L = {} for _, c in ipairs(K.splittop(K.stripbraces(s))) do c = K.trim(c) if c ~= "" then L[#L + 1] = c end end return L end
T.known.numIntegralTable = "columns;digits;total;blank;gaps;seed;statement;row height"
T.cmd.numIntegralTable = function(_, m, C, a)
  local P = T.integral(a[1], "numIntegralTable")
  if P.bad or P.improper then return end
  if P.rule == "monte carlo" then warn("numIntegralTable: fuer monte carlo gibt es keine Streifen") return end
  if #P.r.strips > 60 then warn("numIntegralTable: mehr als 60 Streifen") return end
  local d = T.int(m.digits, 4, 0, 12)
  local family = I.family[P.rule]
  local default = family == "riemann" and "i,a,b,x,f,area" or P.rule == "trapezoid" and "i,a,b,fa,fb,area" or (P.rule == "simpson" or P.rule == "adaptive") and "i,a,b,fa,fm,fb,area" or "i,a,b,area"
  local function first(e) return e.nodes[1] end
  local names = { i = { "$i$" }, a = { "$x_{i-1}$", function(e) return e.a end }, b = { "$x_i$", function(e) return e.b end }, h = { "$\\Delta x_i$", function(e) return e.h end },
    x = { "$\\xi_i$", function(e) return first(e).x end, "riemann" }, f = { "$f(\\xi_i)$", function(e) return first(e).y end, "riemann" },
    fa = { "$f(x_{i-1})$", function(e) return P.f(e.a) end }, fb = { "$f(x_i)$", function(e) return P.f(e.b) end }, fm = { "$f(m_i)$", function(e) return P.f((e.a + e.b) / 2) end },
    m = { "$m_i$", function(e) return (e.a + e.b) / 2 end },
    area = { T.say(C, "Beitrag", "contribution"), function(e) return e.area end }, sum = { T.say(C, "bisher", "so far"), function(e) return e.total end } }
  local cols, head = {}, {}
  for _, c in ipairs(list(type(m.columns) == "string" and m.columns or default)) do
    if not names[c] or names[c][3] and names[c][3] ~= family then warn("numIntegralTable: Spalte '" .. c .. "' gibt es hier nicht")
    else cols[#cols + 1], head[#head + 1] = c, names[c][1] end
  end
  if #cols == 0 then return end
  local rows, s = {}, 0
  for i, e in ipairs(P.r.strips) do
    s = s + e.area
    e.total = s
    rows[i] = {}
    for j, c in ipairs(cols) do rows[i][j] = c == "i" and m_(i) or m_((val(names[c][2](e), d, C))) end
  end
  local n = #rows
  local at
  for j, c in ipairs(cols) do if c == "area" then at = j end end
  if K.bool(m.total, true) and at and at > 1 then
    rows[n + 1] = {}
    for j = 1, #cols do rows[n + 1][j] = "" end
    rows[n + 1][1], rows[n + 1][at] = "$\\Sigma$", m_((val(P.r.sum, d, C)))
  end
  local given = D.set("i;a;b;h")
  local _, low = T.table(C, m, head, rows, function(i, j) return given[cols[j]] or i > n and j == 1 or family ~= "riemann" and cols[j] == "m" end,
    { back = function(i, _, x1, y1, x2, y2) if i > n then C.o:rect("num total", x1, y1, x2, y2) end end })
  if K.bool(m.statement, false) then T.sentence(C, low, #rows + 1, result(P, C, d)) end
end

-- Folge der Naeherungen fuer wachsendes n
T.known.numIntegralLimit = "show;digits;blank;gaps;seed;statement;row height"
T.cmd.numIntegralLimit = function(_, m, C, a)
  local P0 = T.integral(a[1], "numIntegralLimit")
  if P0.bad or P0.improper then return end
  local L, d = counts(a[2], "numIntegralLimit"), T.int(m.digits, 5, 0, 14)
  local show = list(type(m.show) == "string" and m.show or P0.given and "sum,error" or "lower,upper,difference")
  local ex = P0.exact()
  local head, rows, ok = { "$n$" }, {}, {}
  for _, c in ipairs(show) do
    c = alias[c] or c
    local h = c == "sum" and title(P0, C) or c == "error" and T.say(C, "Fehler", "error") or c == "difference" and T.say(C, "Differenz", "difference") or titles[c] and I.family[c] and titles[c][C.lang == "de" and 1 or 2]
    if h then ok[#ok + 1], head[#head + 1] = c, h else warn("numIntegralLimit: Spalte '" .. c .. "' unbekannt") end
  end
  for i, n in ipairs(L) do
    rows[i] = { m_(n) }
    local function sum(rule) return T.integral(a[1], "numIntegralLimit", "n=" .. n .. (rule and "," .. rule or "")).r.sum end
    for j, c in ipairs(ok) do
      local s
      if c == "sum" then s = T.fixed(sum(), d, C.lang)
      elseif c == "difference" then s = T.fixed(sum("upper") - sum("lower"), d, C.lang)
      elseif c == "error" then
        local e = ex and abs(sum() - ex)
        s = not e and "" or e < 1e-14 * max(1, abs(ex)) and "0" or T.sci(e, 1, C.lang)
      else s = T.fixed(sum(c), d, C.lang) end
      rows[i][j + 1] = s == "" and "" or m_(s)
    end
  end
  local _, low = T.table(C, m, head, rows, function(_, j) return j == 1 end)
  if K.bool(m.statement, false) then
    T.sentence(C, low, #rows + 1, ex and "$" .. interval_tex(P0, C) .. M.tex(P0.t, { lang = C.lang }) .. DX .. eq(ex, d, C) .. "$" or T.say(C, "Das Integral ist nicht bestimmbar.", "The integral cannot be determined."))
    C.o:track(3, low - 0.95)
  end
end

-- Vergleich mehrerer Regeln
local function several(a, m, C, what)
  local given = type(m.names) == "string" and K.splittop(K.stripbraces(m.names)) or {}
  local N, L = counts(a[3], what), {}
  table.sort(N)
  for i, s in ipairs(K.splittop(a[1])) do
    s = K.stripbraces(K.trim(s))
    if s ~= "" then
      local spec = a[2] .. "," .. s
      local P = T.integral(spec, what)
      if P.bad or P.improper then return end
      local l = { name = given[i] and K.trim(given[i]) or title(P, C) .. (P.rule == "gauss" and " (" .. P.order .. ")" or ""), sum = {}, exact = P.exact() }
      for k, n in ipairs(N) do l.sum[k] = T.integral(spec, what, "n=" .. n).r.sum end
      L[#L + 1] = l
    end
  end
  if #L == 0 then warn(what .. ": keine Regeln angegeben") return end
  if not L[1].exact then warn(what .. ": das Integral ist nicht bestimmbar") return end
  return L, N
end
T.known.numIntegralCompare = "show;digits;names;blank;gaps;seed;row height"
T.cmd.numIntegralCompare = function(_, m, C, a)
  local L, N = several(a, m, C, "numIntegralCompare")
  if not L then return end
  local d = T.int(m.digits, 6, 0, 14)
  local sums = m.show == "sum"
  if m.show and not sums and m.show ~= "error" then warn("numIntegralCompare: show kennt error und sum") end
  local head, rows = { "$n$" }, {}
  for j, l in ipairs(L) do head[j + 1] = l.name end
  for i, n in ipairs(N) do
    rows[i] = { m_(n) }
    for j, l in ipairs(L) do
      local e = abs(l.sum[i] - l.exact)
      rows[i][j + 1] = m_(sums and T.fixed(l.sum[i], d, C.lang) or e < 1e-14 * max(1, abs(l.exact)) and "0" or T.sci(e, 1, C.lang))
    end
  end
  T.table(C, m, head, rows, function(_, j) return j == 1 end)
end
T.known.numIntegralComparePlot = "names;width;height;smallest;grid;labels"
T.cmd.numIntegralComparePlot = function(_, m, C, a)
  local L, N = several(a, m, C, "numIntegralComparePlot")
  if not L then return end
  if #N < 2 then warn("numIntegralComparePlot: mindestens zwei Zahlen angeben") return end
  local least, hi, lo = -T.int(m.smallest, 12, 1, 15), -99, 0
  for _, l in ipairs(L) do
    l.pts = {}
    for i, n in ipairs(N) do
      local e = abs(l.sum[i] - l.exact)
      local g = e > 1e-15 * max(1, abs(l.exact)) and math.log(e, 10) or -99
      l.pts[i] = { math.log(n, 10), g }
      hi = max(hi, g)
      if g > least then lo = min(lo, g) end
    end
  end
  local X, last = {}, -huge
  local x1, x2 = math.log(N[1], 10), math.log(N[#N], 10)
  if x1 == x2 then warn("numIntegralComparePlot: die Zahlen sind gleich") return end
  local w = R.num(m.width, 7)
  for _, n in ipairs(N) do
    local x = (math.log(n, 10) - x1) / (x2 - x1) * w
    if x - last > 0.12 + 0.17 * #tostring(n) then X[#X + 1] = { math.log(n, 10), n } last = x end
  end
  T.errorplot(C, m, L, { hi = hi, lo = lo, least = least, x1 = x1, x2 = x2, ticks = X, xname = "$n$", yname = T.say(C, "Fehler", "error") })
end

------------------------------------------------------------------------
-- Rechenweg, Formel, Fehlerschranke
------------------------------------------------------------------------
local general = {
  riemann = "\\sum_{i=1}^{n}f(\\xi_i)\\cdot\\Delta x_i",
  left = "h\\left(f(x_0)+f(x_1)+\\dots+f(x_{n-1})\\right)", right = "h\\left(f(x_1)+f(x_2)+\\dots+f(x_n)\\right)",
  midpoint = "h\\left(f(m_1)+f(m_2)+\\dots+f(m_n)\\right)",
  lower = "\\sum_{i=1}^{n}\\min_{[x_{i-1},x_i]}f\\cdot\\Delta x_i", upper = "\\sum_{i=1}^{n}\\max_{[x_{i-1},x_i]}f\\cdot\\Delta x_i",
  trapezoid = "\\frac{h}{2}\\left(f(x_0)+2f(x_1)+\\dots+2f(x_{n-1})+f(x_n)\\right)",
  simpson = "\\frac{h}{6}\\left(f(x_0)+4f(m_1)+2f(x_1)+4f(m_2)+\\dots+4f(m_n)+f(x_n)\\right)",
  ["simpson 3/8"] = "\\sum_{i=1}^{n}\\frac{h}{8}\\left(f(x_{i-1})+3f(x_{i-1}+\\tfrac{h}{3})+3f(x_{i-1}+\\tfrac{2h}{3})+f(x_i)\\right)",
  boole = "\\sum_{i=1}^{n}\\frac{h}{90}\\left(7f(x_{i-1})+32f(x_{i-1}+\\tfrac{h}{4})+12f(m_i)+32f(x_i-\\tfrac{h}{4})+7f(x_i)\\right)",
  gauss = "\\sum_{i=1}^{n}\\frac{h}{2}\\sum_{k}w_k\\,f\\left(m_i+\\tfrac{h}{2}t_k\\right)",
  ["monte carlo"] = "A\\cdot\\frac{%s}{n}" }
local one = { trapezoid = "\\frac{b-a}{2}\\left(f(a)+f(b)\\right)", simpson = "\\frac{b-a}{6}\\left(f(a)+4f\\left(\\tfrac{a+b}{2}\\right)+f(b)\\right)" }
local function formula(P, C)
  local s = P.n == 1 and P.m.n ~= nil and one[P.rule] or P.n == 1 and P.rule == "simpson" and one.simpson or general[P.rule]
  if I.family[P.rule] == "riemann" and (not s or P.cuts) then s = general.riemann end
  if P.rule == "adaptive" or P.cuts and I.family[P.rule] ~= "riemann" then s = nil end
  return s and (s:gsub("%%s", function() return T.say(C, "\\text{Treffer}", "\\text{hits}") end))
end
T.textknown.numIntegralFormula = "display"
T.texts.numIntegralFormula = function(a, m, C)
  local spec = a[1]
  if not spec:find("f%s*=") then spec = spec .. ", f=x" end
  local P = T.integral(spec, "numIntegralFormula")
  local s = formula(P, C)
  if not s then warn("numIntegralFormula: fuer diese Angabe gibt es keine einzelne Formel") return "" end
  return "\\ensuremath{" .. (K.bool(m.display, true) and "\\displaystyle " or "") .. (P.rule == "trapezoid" and "T" or "S") .. "_{" .. (one[P.rule] == s and "1" or "n") .. "}=" .. s .. "}"
end

local function lines(m, L, count)                           -- L: { {links, rechts mit {k, text}-Teilen}, .. }
  local G = T.gapset(m, count)
  local at = m.step and T.int(m.step, 1, 0, 99)
  local out = {}
  for i, l in ipairs(L) do
    local s = ""
    for j = 2, #l do
      local t = l[j]
      s = s .. (type(t) == "table" and (G[t[1]] and "\\numgap{$" .. t[2] .. "$}" or t[2]) or t)
    end
    local u, w = l[1], "{}" .. s
    local pre = at and i > at and "\\phantom{" or at == i and K.bool(m.highlight, false) and "\\numCurrent{"
    if pre then u, w = u ~= "" and pre .. u .. "}" or "", pre .. w .. "}" end
    out[i] = u .. "&" .. w
  end
  return "\\ensuremath{\\begin{aligned}" .. table.concat(out, "\\\\[\\numlineskip]") .. "\\end{aligned}}"
end
T.textknown.numIntegralSteps = "digits;formula;terms;blank;gaps;seed;step;highlight;statement"
T.texts.numIntegralSteps = function(a, m, C)
  local P = T.integral(a[1], "numIntegralSteps")
  if P.bad or P.improper then return "" end
  local r, d, d2 = P.r, T.int(m.digits, 4, 0, 12), nil
  local most = T.int(m.terms, 8, 2, 100)
  local L, count, exact = {}, 0, true
  local function num(v) local s, e = val(v, d, C) exact = exact and e return s end
  local function ask(s) count = count + 1 return { count, s } end
  local function neg(v, s) return v < 0 and { "(", s, ")" } or { s } end
  local function put(l, t) for _, x in ipairs(t) do l[#l + 1] = x end end
  local family = I.family[P.rule]
  local left = symbol(P)
  if K.bool(m.formula, true) then local f = formula(P, C) if f then L[1] = { left, "=" .. f } left = "" end end
  if P.rule == "monte carlo" then
    local l = { left, "=" .. num(r.area) .. "\\cdot\\frac{", ask(tostring(r.hits)), "}{" .. P.n .. "}" }
    l[2] = sign(exact) .. l[2]:sub(2)
    L[#L + 1] = l
  else
    local J, pre                                            -- Summanden { faktor, stelle, wert }
    if family == "riemann" and r.equal then
      J, pre = {}, num(r.h) .. "\\cdot"
      for i, e in ipairs(r.strips) do J[i] = { nil, e.nodes[1].x, e.nodes[1].y } end
    elseif family == "cotes" and r.equal then
      J, pre = {}, "\\frac{" .. num(r.h) .. "}{" .. I.cotes[P.rule].den .. "}\\cdot"
      for _, e in ipairs(r.strips) do
        for k, z in ipairs(e.nodes) do
          local w = I.cotes[P.rule][k]
          if k == 1 and #J > 0 then J[#J][1] = J[#J][1] + w else J[#J + 1] = { w, z.x, z.y } end
        end
      end
    elseif family == "gauss" and r.equal then
      J, pre = {}, "\\frac{" .. num(r.h) .. "}{2}\\cdot"
      for _, e in ipairs(r.strips) do for _, z in ipairs(e.nodes) do J[#J + 1] = { 2 * z.w / e.h, z.x, z.y } end end
    end
    -- lange Summen abkuerzen
    local function each(n, l, fn)
      for i = 1, n do
        if n <= most or i < most - 1 or i == n then fn(i, i == 1) elseif i == most - 1 then l[#l + 1] = "+\\dots" end
      end
    end
    if J then
      local l1, l2 = { left, "=" .. pre .. "\\bigl(" }, { "", nil }
      each(#J, l1, function(i, one_)
        local f, x = J[i][1], num(J[i][2])
        l1[#l1 + 1] = (one_ and "" or "+") .. (f and abs(f - 1) > 1e-9 and num(f) .. "\\," or "") .. "f(" .. x .. ")"
      end)
      l1[#l1 + 1] = "\\bigr)"
      l1[2] = sign(exact) .. l1[2]:sub(2)
      L[#L + 1] = l1
      l2[2] = "=" .. pre .. "\\bigl("
      each(#J, l2, function(i, one_)
        local f, y = J[i][1], J[i][3]
        l2[#l2 + 1] = (one_ and "" or "+") .. (f and abs(f - 1) > 1e-9 and num(f) .. "\\cdot " or "")
        put(l2, (one_ and not (f and abs(f - 1) > 1e-9)) and { ask(num(y)) } or neg(y, ask(num(y))))
      end)
      l2[#l2 + 1] = "\\bigr)"
      l2[2] = sign(exact) .. l2[2]:sub(2)
      L[#L + 1] = l2
    else
      if family == "riemann" then
        local l = { left, "=" }
        each(#r.strips, l, function(i, one_)
          local e = r.strips[i]
          local y = e.nodes[1].y
          if not one_ then l[#l + 1] = "+" end
          put(l, one_ and { ask(num(y)) } or neg(y, ask(num(y))))
          l[#l + 1] = "\\cdot " .. num(e.h)
        end)
        l[2] = sign(exact)
        L[#L + 1] = l
        left = ""
      end
      local l = { left, "=" }
      each(#r.strips, l, function(i, one_)
        local v = r.strips[i].area
        if not one_ then l[#l + 1] = "+" end
        put(l, one_ and { ask(num(v)) } or neg(v, ask(num(v))))
      end)
      l[2] = sign(exact)
      L[#L + 1] = l
    end
  end
  local s, e = val(r.sum, d, C)
  L[#L + 1] = { "", sign(e and exact), ask(s) }
  local out = lines(m, L, count)
  local at = m.step and T.int(m.step, 1, 0, 99)
  if K.bool(m.statement, false) and not (at and at < #L) then out = out .. "\\par\\smallskip\\noindent " .. result(P, C, d) end
  return out
end

-- E = { M = groesster Wert der Ableitung, order, p, c, value }
function T.integralbound(P, what, d)
  if P.improper or P.bad then return nil end
  local k, p, c = I.error(P.rule, P.order)
  if not k then warn(what .. ": fuer '" .. P.rule .. "' gibt es hier keine Schranke") return nil end
  local t = P.t
  for _ = 1, k do t = M.diff(t) end
  local g = M.compile(t)
  local _, top = I.extremum(function(x) return abs(g(x)) end, P.a, P.b, -1, 400)
  for i = 0, 40 do if not finite(g(P.a + (P.b - P.a) * i / 40)) then top = nil break end end
  if not finite(top) or top > 1e12 then warn(what .. ": die Ableitung ist auf dem Intervall nicht beschraenkt") return nil end
  local e = 10.0 ^ (d or 9)
  top = ceil(top * e - 1e-6) / e
  return { M = top, order = k, p = p, c = c, value = (P.b - P.a) * P.r.h ^ p / c * top }
end
T.textknown.numIntegralBound = "digits;accuracy;actual;blank;gaps;seed;step;highlight"
T.texts.numIntegralBound = function(a, m, C)
  local P = T.integral(a[1], "numIntegralBound")
  local d = T.int(m.digits, 4, 1, 12)
  local E = T.integralbound(P, "numIntegralBound", d)
  if not E then return "" end
  local count, L = 0, {}
  local function ask(s) count = count + 1 return { count, s } end
  local function n(v) return (val(v, d, C)) end
  local name = E.order == 1 and "f'" or E.order == 2 and "f''" or "f^{(" .. E.order .. ")}"
  local pw = E.p > 1 and "^{" .. E.p .. "}" or ""
  L[1] = { "|" .. name .. "(x)|", "\\le M=", ask(n(E.M)), T.say(C, "\\quad\\text{auf }", "\\quad\\text{on }") .. T.interval(C, n(P.a), n(P.b)) }
  local w, h = n(P.b - P.a), n(P.r.h)
  local frac = E.c > 1 and "\\frac{%s}{" .. E.c .. "}" or "%s"
  local he, we = select(2, val(P.r.h, d, C)), select(2, val(P.b - P.a, d, C))
  local v, ve = val(E.value, d, C)
  L[2] = { "|E|", "\\le" .. frac:format("(b-a)\\,h" .. pw) .. "\\cdot M" .. sign(he and we) .. frac:format(w .. "\\cdot " .. h .. pw) .. "\\cdot " .. n(E.M) .. sign(ve and he and we), ask(v) }
  if K.bool(m.actual, false) then
    local ex = P.exact()
    if ex then
      local s = val(abs(P.r.sum - ex) < 1e-14 * max(1, abs(ex)) and 0 or abs(P.r.sum - ex), d, C)
      L[#L + 1] = { T.say(C, "\\text{tatsächlich: }", "\\text{actual: }") .. "|E|", "\\approx ", ask(s) }
    end
  end
  local eps = T.number(m.accuracy)
  if eps and eps > 0 then
    local q = (P.b - P.a) * ((P.b - P.a) * E.M / (E.c * eps)) ^ (1 / E.p)
    local root = E.p == 1 and "%s" or E.p == 2 and "\\sqrt{%s}" or "\\sqrt[" .. E.p .. "]{%s}"
    L[#L + 1] = { "n", "\\ge " .. w .. "\\cdot" .. root:format("\\frac{" .. w .. "\\cdot " .. n(E.M) .. "}{" .. (E.c > 1 and E.c .. "\\cdot " or "") .. (T.short(eps, 10, C.lang)) .. "}") .. "\\approx ", ask((val(q, 2, C))), "\\;\\Rightarrow\\; n=" .. string.format("%d", max(1, ceil(q - 1e-9))) }
  end
  return lines(m, L, count)
end

------------------------------------------------------------------------
-- Romberg-Schema
------------------------------------------------------------------------
T.known.numRomberg = "levels;digits;show;blank;gaps;seed;statement;row height"
T.cmd.numRomberg = function(_, m, C, a)
  local P = T.integral(a[1], "numRomberg")
  if P.bad or P.improper then return end
  local k, d = T.int(m.levels, 3, 1, 10), T.int(m.digits, 6, 0, 14)
  local r = I.romberg(P.f, P.a, P.b, k)
  local errors = m.show == "error"
  if m.show and not errors and m.show ~= "sum" then warn("numRomberg: show kennt sum und error") end
  local ex = P.exact()
  local head, rows = { "$n$", "$T_{n}$" }, {}
  for j = 1, k do head[j + 2] = "$k=" .. j .. "$" end
  for i = 0, k do
    rows[i + 1] = { m_(math.tointeger(2 ^ i)) }
    for j = 0, k do
      local v = r[i][j]
      local e = v and ex and abs(v - ex)
      rows[i + 1][j + 2] = not v and "" or m_(errors and (e < 1e-14 * max(1, abs(ex)) and "0" or T.sci(e, 1, C.lang)) or T.fixed(v, d, C.lang))
    end
  end
  local _, low = T.table(C, m, head, rows, function(_, j) return j == 1 end,
    { back = function(i, j, x1, y1, x2, y2) if i == k + 1 and j == k + 2 and (C.sol or not K.bool(m.blank, false)) then C.o:rect("num total", x1, y1, x2, y2) end end })
  if K.bool(m.statement, false) then
    local s = T.say(C, "Näherung: $", "Approximation: $") .. (val(r[k][k], d, C)) .. "$"
    if ex then s = s .. ", $" .. interval_tex(P, C) .. "f(x)" .. DX .. eq(ex, d, C) .. "$" end
    T.sentence(C, low, k + 2, s)
  end
end

------------------------------------------------------------------------
-- uneigentliche Integrale
------------------------------------------------------------------------
-- welche Grenze ist kritisch?
local function critical(P)
  if P.b == huge then return "to" elseif P.a == -huge then return "from" end
  if not finite(P.f(P.a)) then return "from" elseif not finite(P.f(P.b)) then return "to" end
end
local function improper(spec, what)
  local P = T.integral(spec .. ", n=1, midpoint", what)
  local side = critical(P)
  if not side then warn(what .. ": das Integral ist nicht uneigentlich") end
  return P, side or "to"
end
local function verdict(P, C, d)
  local ex = P.exact()
  local s = "$" .. interval_tex(P, C) .. M.tex(P.t, { lang = C.lang }) .. DX
  return ex and s .. eq(ex, d, C) .. "$" or T.say(C, "Kein endlicher Wert für ", "No finite value found for ") .. s .. "$" .. T.say(C, " gefunden", "")
end
T.known.numImproper = "digits;rest;blank;gaps;seed;statement;row height"
T.cmd.numImproper = function(_, m, C, a)
  local P, side = improper(a[1], "numImproper")
  local d = T.int(m.digits, 5, 0, 14)
  local both = P.a == -huge and P.b == huge
  local ex = P.exact()
  local rest = ex and K.bool(m.rest, true)
  local var = both and "c" or side == "to" and "b" or "a"
  local lo = both and "-c" or side == "to" and (val(P.a, 6, C)) or "a"
  local hi = both and "c" or side == "to" and "b" or (val(P.b, 6, C))
  local head = { "$" .. var .. "$", "$\\int_{" .. lo .. "}^{" .. hi .. "}f(x)" .. DX .. "$" }
  if rest then head[3] = T.say(C, "fehlt noch", "still missing") end
  local rows = {}
  for _, x in ipairs(R.list("{" .. a[2] .. "}", conv)) do
    if not both and (x <= P.a or x >= P.b) or both and x <= 0 then warn("numImproper: die Grenze " .. x .. " liegt nicht im Bereich")
    else
      local v = both and I.exact(P.f, -x, x) or not both and (side == "to" and I.exact(P.f, P.a, x) or side == "from" and I.exact(P.f, x, P.b))
      local i = #rows + 1
      rows[i] = { m_((T.short(x, 8, C.lang))), v and m_(T.fixed(v, d, C.lang)) or "--" }
      if rest then rows[i][3] = v and m_(abs(ex - v) < 1e-14 and "0" or T.sci(ex - v, 1, C.lang)) or "" end
    end
  end
  if #rows == 0 then warn("numImproper: keine Grenzen angegeben") return end
  local mm = setmetatable({ ["row height"] = m["row height"] or "0.7" }, { __index = m })
  local _, low = T.table(C, mm, head, rows, function(_, j) return j == 1 end)
  if K.bool(m.statement, false) then T.sentence(C, low, #rows + 1, verdict(P, C, d)) C.o:track(3, low - 0.95) end
end
T.known.numImproperPlot = "domain;range;width;height;ticks;y ticks;grid;bound;digits;graph label;pos;dist;statement"
T.cmd.numImproperPlot = function(_, m, C, a)
  local P, side = improper(a[1], "numImproperPlot")
  local V = window(P, m, max(1, R.num(m.width, 8)), max(1, R.num(m.height, 4)), 0, 0, "pole")
  local o, x = C.o, T.number(m.bound)
  if x and (x <= P.a or x >= P.b) then warn("numImproperPlot: bound liegt nicht im Bereich") x = nil end
  local a0, b0 = max(P.a, V.x1), min(P.b, V.x2)
  o:stage(1)
  T.clip(C, V, function()
    local function shade(u, v, st) if v > u then area(C, V, P.f, u + 1e-9 * (v - u), v - 1e-9 * (v - u), 240, st, "num area negative") end end
    if x then
      o:stage(2) shade(side == "to" and a0 or x, side == "to" and x or b0, "num area")
      o:stage(3) shade(side == "to" and x or a0, side == "to" and b0 or x, "num area,num area rest")
      o:stage(1)
    else shade(a0, b0, "num area") end
  end)
  local X = x and V:p(x, 0)[1]
  T.axes(C, V, { xticks = m.ticks, yticks = m["y ticks"], grid = K.bool(m.grid, false), free = function(z) return not X or abs(z - X) > 0.4 end })
  T.clip(C, V, function() T.graph(C, V, P.f, "num graph") end)
  if x then
    o:stage(2)
    local s = val(x, 4, C)
    if V:inside(x) then o:line("num drop", V:p(x, 0), V:p(x, P.f(x))) o:node("num cut label, anchor=north", { X, V:p(0, 0)[2] - 0.1 }, "$" .. (side == "to" and "b" or "a") .. "=" .. s .. "$") end
    o:stage(1)
  end
  if m["graph label"] ~= nil and m["graph label"] ~= "none" and m["graph label"] ~= "false" then
    local s = m["graph label"]
    if s == true or s == "auto" then s = "$f(x)=" .. M.tex(P.t, { lang = C.lang }) .. "$" else s = K.stripbraces(s) end
    T.graphlabel(C, V, P.f, s, T.map(m.pos).f, T.map(m.dist).f)
  end
  if K.bool(m.statement, false) then T.sentence(C, V.y1 >= 0 and -0.45 or 0, 4, verdict(P, C, T.int(m.digits, 4, 0, 12))) end
end

------------------------------------------------------------------------
-- Doppelintegral: Saeulen ueber einem Gitter
------------------------------------------------------------------------
local dkeys = D.set("f;x;y;n;m;at")
T.known.numDoubleIntegral = "view;width;height;axes;ticks;surface;digits;statement"
T.cmd.numDoubleIntegral = function(_, m, C, a)
  local o, p = C.o, K.parse(a[1])
  for _, it in ipairs(p.order) do if not dkeys[it.k] then warn("numDoubleIntegral: Angabe '" .. it.raw .. "' unbekannt") end end
  local q = p.map
  local t, err = M.parse(q.f == nil and "x*y" or q.f, "x", "y")
  if q.f == nil or not t then warn(err or "numDoubleIntegral: f=... fehlt") t = t or M.parse("x*y", "x", "y") end
  local f = M.compile(t)
  local x1, x2 = R.range(q.x, conv)
  local y1, y2 = R.range(q.y, conv)
  if not x1 or x1 >= x2 then x1, x2 = 0, 1 end
  if not y1 or y1 >= y2 then y1, y2 = 0, 1 end
  local n = T.int(q.n, 4, 1, 40)
  local k = T.int(q.m, n, 1, 40)
  local L, sum = I.double { f = f, x1 = x1, x2 = x2, y1 = y1, y2 = y2, n = n, m = k, at = T.number(q.at, 0.5) }
  if #L == 0 then warn("numDoubleIntegral: f ist nirgends definiert") return end
  local az, el = View.angles(m.view, 30, 25)
  el = max(5, min(89, el))
  local G = View.new { az = az, el = el }
  local lo, hi = 0, 0
  for _, c in ipairs(L) do lo, hi = min(lo, c.z), max(hi, c.z) end
  if hi == lo then hi = lo + 1 end
  -- Grundflaeche massstaeblich, Hoehe auf height cm
  local X, Y = x2 - x1, y2 - y1
  local w = 0
  for _, c in ipairs { { X, Y }, { -X, Y } } do w = max(w, abs((G.proj { c[1], c[2], 0 }))) end
  local s = max(1, R.num(m.width, 6)) / w
  local sz = max(0.5, R.num(m.height, 3)) / (hi - lo)
  local function pt(x, y, z) local u, v = G.proj { (x - x1) * s, (y - y1) * s, z * sz } return { u, v } end
  -- Achsen: an den Kanten, die dem Betrachter zugewandt sind; z-Achse links
  local fx, fy = G.v[1] >= 0 and x2 or x1, G.v[2] >= 0 and y2 or y1
  o:stage(1)
  o:poly("num ground", { pt(x1, y1, 0), pt(x2, y1, 0), pt(x2, y2, 0), pt(x1, y2, 0) }, true)
  local depth = {}
  for _, c in ipairs(L) do depth[c] = G.v[1] * (c.x1 + c.x2) * 0.5 + G.v[2] * (c.y1 + c.y2) * 0.5 end
  table.sort(L, function(u, v) if depth[u] ~= depth[v] then return depth[u] < depth[v] end return u.x1 + u.y1 * 1e3 < v.x1 + v.y1 * 1e3 end)
  for i, c in ipairs(L) do
    o:stage(2)
    if abs(c.z) * sz > 1e-4 then
      local z1, z2 = min(0, c.z), max(0, c.z)
      local minus = c.z < 0 and ",num column negative" or ""
      if abs(G.v[1]) > 1e-9 then
        local x = G.v[1] > 0 and c.x2 or c.x1
        o:poly("num column,num column side" .. minus, { pt(x, c.y1, z1), pt(x, c.y2, z1), pt(x, c.y2, z2), pt(x, c.y1, z2) }, true)
      end
      if abs(G.v[2]) > 1e-9 then
        local y = G.v[2] > 0 and c.y2 or c.y1
        o:poly("num column,num column front" .. minus, { pt(c.x1, y, z1), pt(c.x2, y, z1), pt(c.x2, y, z2), pt(c.x1, y, z2) }, true)
      end
      o:poly("num column,num column top" .. minus, { pt(c.x1, c.y1, z2), pt(c.x2, c.y1, z2), pt(c.x2, c.y2, z2), pt(c.x1, c.y2, z2) }, true)
    end
  end
  if K.bool(m.surface, false) then                          -- Netz der Flaeche ueber den Gitterlinien
    o:stage(3)
    local function net(P)
      local Q = {}
      for i = 0, 40 do local x, y = P(i / 40) local z = f(x, y) if finite(z) then Q[#Q + 1] = pt(x, y, z) end end
      o:poly("num surface", Q)
    end
    for i = 0, n do local x = x1 + X * i / n net(function(u) return x, y1 + Y * u end) end
    for j = 0, k do local y = y1 + Y * j / k net(function(u) return x1 + X * u, y end) end
  end
  o:stage(1)
  if K.bool(m.axes, true) then
    local st = m.ticks
    local function step(span, len) if st == "none" then return nil end return st and st ~= true and st ~= "auto" and T.number(st) or B.nice(span, max(1, floor(len))) end
    local c = pt((x1 + x2) / 2, (y1 + y2) / 2, 0)
    local function axis(A, Z, name, u1, u2, at)
      local L1 = math.sqrt((Z[1] - A[1]) ^ 2 + (Z[2] - A[2]) ^ 2)
      if L1 < 0.3 then return end
      local dx, dy = (Z[1] - A[1]) / L1, (Z[2] - A[2]) / L1
      local nx, ny = -dy, dx                                -- Normale, vom Grundriss weg
      if (A[1] - c[1]) * nx + (A[2] - c[2]) * ny < 0 then nx, ny = -nx, -ny end
      local side = abs(nx) < 0.2 and (ny < 0 and "north" or "south") or (ny < -0.38 and "north " or ny > 0.38 and "south " or "") .. (nx > 0 and "west" or "east")
      if name == "$z$" then
        o:line("num axis,num axis arrow", A, { Z[1] + 0.6 * dx, Z[2] + 0.6 * dy })
        o:node("num axis label", { Z[1] + 0.8 * dx, Z[2] + 0.8 * dy }, name)
      else                                                  -- Name neben der Kante, hinter den Zahlen
        o:line("num axis", A, Z)
        o:node("num axis label", { (A[1] + Z[1]) / 2 + 0.75 * nx, (A[2] + Z[2]) / 2 + 0.75 * ny }, name)
      end
      local h = step(u2 - u1, L1)
      if h and h > 0 and (u2 - u1) / h < 60 then
        for i = ceil(u1 / h - 1e-9), floor(u2 / h + 1e-9) do
          local q = at(i * h)
          o:line("num tick", q, { q[1] + 0.09 * nx, q[2] + 0.09 * ny })
          o:node("num tick label, anchor=" .. side, { q[1] + 0.12 * nx, q[2] + 0.12 * ny }, m_(T.ticklabel(i * h, h, C.lang)))
        end
      end
    end
    axis(pt(x1, fy, 0), pt(x2, fy, 0), "$x$", x1, x2, function(x) return pt(x, fy, 0) end)
    axis(pt(fx, y1, 0), pt(fx, y2, 0), "$y$", y1, y2, function(y) return pt(fx, y, 0) end)
    -- z-Achse an der linken Ecke des Grundrisses
    local best
    for _, e in ipairs { { x1, y1 }, { x1, y2 }, { x2, y1 }, { x2, y2 } } do
      local u = pt(e[1], e[2], 0)[1]
      if not best or u < best[3] - 1e-9 then best = { e[1], e[2], u } end
    end
    axis(pt(best[1], best[2], lo), pt(best[1], best[2], hi), "$z$", lo, hi, function(z) return pt(best[1], best[2], z) end)
  end
  if K.bool(m.statement, false) then
    local d, ex = T.int(m.digits, 4, 0, 12), nil
    local ok = true
    ex = I.exact(function(x) local v = I.exact(function(y) return f(x, y) end, y1, y2) if not v then ok = false end return v or 0 end, x1, x2)
    local s2 = T.say(C, "Säulen: $S", "Columns: $S") .. eq(sum, d, C) .. "$"
    if ok and ex then s2 = s2 .. ", " .. T.say(C, "Integral: $", "integral: $") .. "\\int_{" .. val(x1, 4, C) .. "}^{" .. val(x2, 4, C) .. "}\\!\\int_{" .. val(y1, 4, C) .. "}^{" .. val(y2, 4, C) .. "}f(x,y)\\,\\mathrm{d}y\\,\\mathrm{d}x" .. eq(ex, d, C) .. "$" end
    o:stage(4)
    local b = o.bb
    o:node("num text, anchor=north west", { b[1], b[2] - 0.2 }, s2)
    o:track(b[1] + 3, b[2] - 0.7)
  end
end
end
