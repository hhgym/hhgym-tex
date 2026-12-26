-- hhgym-numerics-interpolation.lua -- Kurven durch gegebene Punkte
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Gerechnet wird in hhgym-base-interpolation.lua, wo es geht mit genauen Bruechen. Eine Angabe
-- heisst zum Beispiel "newton, points={(0,1)(1,3)(3,2)}, at=2" oder "spline, f=sin(x), from=0,
-- to=6, n=5"; T.interpolation(spec, befehl) liest sie und rechnet.
return function(T)
local K, D, M, B, R, warn = T.K, T.D, T.M, T.B, T.R, T.warn
local I = require("hhgym-base-interpolation")
local Q = require("hhgym-base-rational")
local max, min, abs, floor, ceil, huge, pi = math.max, math.min, math.abs, math.floor, math.ceil, math.huge, math.pi
local m_, val = T.math, Q.value
local function finite(x) return type(x) == "number" and x == x and abs(x) < huge end
local function conv(s, z) return T.number(s, z) end

------------------------------------------------------------------------
-- Angabe lesen und rechnen
------------------------------------------------------------------------
-- Verfahren: Familie und Name
local family = { polynomial = "polynomial", lagrange = "polynomial", newton = "polynomial", neville = "polynomial",
  linear = "piecewise", spline = "piecewise", hermite = "piecewise", akima = "piecewise", monotone = "piecewise", trigonometric = "trigonometric" }
local alias = { ["cubic spline"] = "spline", cubic = "spline", pchip = "monotone", trig = "trigonometric" }
local titles = { polynomial = { "Polynom", "polynomial" }, linear = { "Streckenzug", "line segments" }, spline = { "kubischer Spline", "cubic spline" },
  hermite = { "Hermite", "Hermite" }, akima = { "Akima", "Akima" }, monotone = { "monotoner Spline", "monotone spline" }, trigonometric = { "trigonometrisch", "trigonometric" } }
local endnames = { natural = 1, clamped = 1, ["not-a-knot"] = 1, periodic = 1 }
local keys = D.set("points;x;y;f;from;to;n;nodes;at;ends;slopes;period;method;closed;parameter")
local function word(it) local w = it.v == nil and (alias[it.k] or it.k) return w and family[w] and w or nil end
-- gehoert die Angabe zu einer Interpolation? (fuer \numValue)
function T.isinterpolation(spec)
  local p = K.parse(spec)
  if p.map.nodes or p.map.x and p.map.y or type(p.map.points) == "string" and p.map.points:find("%(") then return true end
  for _, it in ipairs(p.order) do local w = word(it) if w and w ~= "newton" then return true end end
  return false
end
local function title(P, C)
  local t = family[P.method] == "polynomial" and titles.polynomial or titles[P.method]
  return t[C.lang == "de" and 1 or 2]
end
-- Zahl als Bruch, wenn das genau geht
local function exact(s)
  s = K.trim(K.stripbraces(tostring(s)))
  local q = s:match("^[%+%-]?[%d%./]+$") and Q.parse(s)
  if q then return q end
  return Q.float(T.number(s, 0))
end
local function guess(y)                                      -- Funktionswert, der ein einfacher Bruch ist
  if finite(y) and abs(y) < 1e6 then
    for d = 1, 1000 do
      local n = floor(y * d + 0.5)
      if abs(n - y * d) < 1e-12 * max(1, abs(y * d)) then return Q.new(n, d) end
    end
  end
  return Q.float(y)
end
local function floats(L) local r = {} for i, x in ipairs(L) do r[i] = val(x) end return r end
local function exacts(v) local L = {} for _, s in ipairs(K.splittop(K.stripbraces(v))) do if K.trim(s) ~= "" then L[#L + 1] = exact(s) end end return L end
local function pairs_of(v)
  local L = {}
  for s in v:gmatch("%b()") do
    local q = K.splittop(s:sub(2, -2))
    if #q == 2 then L[#L + 1] = { exact(q[1]), exact(q[2]) } else warn("points: '" .. s .. "' ist kein Punkt") end
  end
  return L
end
T.pairs_of = pairs_of
local memo = {}
function T.interpolation(spec, what, more)
  local key = spec .. "|" .. (more or "")
  if memo[key] then return memo[key] end
  local p = K.parse(more and spec .. "," .. more or spec)
  local m, method = p.map, nil
  for _, it in ipairs(p.order) do
    local w = word(it)
    if w then method = w
    elseif it.k == "method" then method = alias[it.v] or it.v
    elseif not keys[it.k] then warn(what .. ": Angabe '" .. it.raw .. "' unbekannt") end
  end
  if method and not family[method] then warn(what .. ": Verfahren '" .. method .. "' gibt es nicht") method = nil end
  method = method or "polynomial"
  local P = { method = method, family = family[method], m = m }
  if m.f ~= nil then
    local t, err = M.parse(m.f)
    if t then P.t, P.f = t, M.compile(t) else warn(err) end
  end
  -- Stuetzstellen
  local X, Y = {}, {}
  if type(m.points) == "string" then
    for i, q in ipairs(pairs_of(m.points)) do X[i], Y[i] = q[1], q[2] end
  else
    if type(m.x) == "string" then X = exacts(m.x) end
    if type(m.y) == "string" then Y = exacts(m.y) end
    if #X == 0 then
      local a, b = exact(m.from or "0"), m.to and exact(m.to)
      local n = #Y > 0 and #Y or T.int(m.n, 5, 2, 200)
      local trig = P.family == "trigonometric"
      if m.period then b = a + exact(m.period) elseif not b then b = trig and a + Q.float(2 * pi) or #Y > 0 and a + (n - 1) or a + 1 end
      if trig then P.period = val(b - a) end
      if val(a) >= val(b) then warn(what .. ": from muss kleiner sein als to") b = a + 1 end
      local kind = m.nodes or "equidistant"
      if kind == "chebyshev" then for i, x in ipairs(I.chebyshev(val(a), val(b), n)) do X[i] = Q.float(x) end
      else
        if kind ~= "equidistant" then warn(what .. ": nodes kennt equidistant und chebyshev") end
        for i = 1, n do X[i] = a + (b - a) * Q.new(i - 1, trig and n or n - 1) end
      end
      P.from, P.to = val(a), val(b)
    end
    if #Y == 0 and P.f then for i, x in ipairs(X) do Y[i] = guess(P.f(val(x))) end end
  end
  if #X ~= #Y then warn(what .. ": " .. #X .. " Stellen, aber " .. #Y .. " Werte") end
  local L, seen = {}, {}
  for i = 1, min(#X, #Y) do
    local k = ("%.12g"):format(val(X[i]))
    if not finite(val(Y[i])) then warn(what .. ": f ist an der Stelle " .. k .. " nicht definiert")
    elseif seen[k] then warn(what .. ": die Stelle " .. k .. " kommt zweimal vor")
    else seen[k] = true L[#L + 1] = { X[i], Y[i] } end
  end
  if #L < 2 then warn(what .. ": mindestens zwei Punkte angeben, zum Beispiel points={(0,1)(1,3)}") L = { { Q.new(0), Q.new(0) }, { Q.new(1), Q.new(1) } } end
  if P.family ~= "polynomial" then table.sort(L, function(u, v) return val(u[1]) < val(v[1]) end) end
  P.X, P.Y = {}, {}
  for i, q in ipairs(L) do P.X[i], P.Y[i] = q[1], q[2] end
  P.x, P.y, P.n = floats(P.X), floats(P.Y), #L
  P.lo, P.hi = huge, -huge
  for _, x in ipairs(P.x) do P.lo, P.hi = min(P.lo, x), max(P.hi, x) end
  P.from, P.to = P.from or m.from and T.number(m.from) or P.lo, P.to or m.to and T.number(m.to) or P.hi
  -- rechnen
  if P.family == "polynomial" then P.p = I.polynomial(P.x, P.y)
  elseif P.family == "trigonometric" then
    local h = P.x[2] - P.x[1]
    for i = 2, P.n do if abs(P.x[i] - P.x[i - 1] - h) > 1e-6 * abs(h) then warn(what .. ": trigonometric braucht gleich verteilte Stellen") break end end
    P.period = P.period or h * P.n
    P.A, P.Bk = I.trigonometric(P.y)
    P.omega = 2 * pi / P.period
    P.p = I.trigfun(P.A, P.Bk, P.x[1], P.omega)
    if not m.to then P.from, P.to = P.x[1], P.x[1] + P.period end
  else
    local s = type(m.slopes) == "string" and exacts(m.slopes) or nil
    if method == "linear" then P.S = I.linear(P.X, P.Y)
    elseif method == "akima" then P.S = I.akima(P.x, P.y)
    elseif method == "monotone" then P.S = I.monotone(P.x, P.y)
    elseif method == "hermite" then
      if not s and P.f then
        s = {}
        local df = M.compile(M.diff(P.t))
        for i, x in ipairs(P.x) do s[i] = guess(df(x)) end
      end
      if not s or #s ~= P.n then warn(what .. ": hermite braucht slopes mit " .. P.n .. " Steigungen oder eine Funktion f") s = s or {} for i = #s + 1, P.n do s[i] = Q.new(0) end end
      P.S = I.hermite(P.X, P.Y, s)
    else
      local e = m.ends or s and "clamped" or "natural"
      if not endnames[e] then warn(what .. ": ends kennt natural, clamped, not-a-knot und periodic") e = "natural" end
      if e == "clamped" and not s then
        if P.f then local df = M.compile(M.diff(P.t)) s = { guess(df(P.x[1])), guess(df(P.x[P.n])) }
        else warn(what .. ": clamped braucht slopes={links,rechts}") s = { Q.new(0), Q.new(0) } end
      end
      if e == "periodic" and abs(P.y[1] - P.y[P.n]) > 1e-9 then warn(what .. ": periodic braucht gleiche Werte am Anfang und am Ende") end
      P.ends, P.slopes = e, s
      P.S = I.spline(P.X, P.Y, e, s and s[1], s and s[#s])
      if not P.S then warn(what .. ": der Spline ist nicht eindeutig bestimmt") P.S = I.spline(P.X, P.Y, "natural") end
    end
    P.p = I.piecewise(P.S)
  end
  if m.at ~= nil then P.At = exact(m.at) P.at = val(P.At) end
  memo[key] = P
  return P
end

------------------------------------------------------------------------
-- Zahlen und Polynome setzen
------------------------------------------------------------------------
-- o: d (Stellen), fractions, lang;  liefert Text und ob er genau ist
local function num(q, o)
  local x = val(q)
  if not finite(x) then return "\\text{--}", false end
  if type(q) == "table" and not q.x and o.fractions and q.d > 1 then
    local a = "\\tfrac{" .. abs(q.n) .. "}{" .. q.d .. "}"
    if q.d <= 9999 and abs(q.n) <= 99999 then return (q.n < 0 and "-" or "") .. a, true end
  end
  if abs(x) < 1e-13 then return "0", true end
  local s, e = T.short(x, o.d, o.lang)
  if not e then s = T.short(x * (1 + 1e-13), o.d, o.lang) end
  return s, e
end
local function format(m, C, d) return { d = T.int(m.digits, d or 4, 0, 12), fractions = K.bool(m.fractions, false), lang = C.lang } end
local function zero(q) return abs(val(q)) < 1e-13 end
local function isone(q) return abs(abs(val(q)) - 1) < 1e-13 end
-- Summe aus Gliedern { koeffizient, text }; text "" = Zahl allein
local function sum(L, o, all)
  local s, ok = "", true
  for _, l in ipairs(L) do
    if all or not zero(l[1]) then
      local neg = val(l[1]) < 0
      local a, e = num(neg and -l[1] or l[1], o)
      ok = ok and e
      if l[2] ~= "" and isone(l[1]) then a = "" elseif l[2] ~= "" and l.dot then a = a .. "\\cdot " elseif l[2] ~= "" and a:sub(1, 6) ~= "\\tfrac" then a = a .. "\\," end
      s = s .. (neg and "-" or s ~= "" and "+" or "") .. a .. l[2]
    end
  end
  return s == "" and "0" or s, ok
end
local function minus(x, q, o)                                -- Faktor (x - q)
  if zero(q) then return x end
  local neg = val(q) < 0
  return "(" .. x .. (neg and "+" or "-") .. num(neg and -q or q, o) .. ")"
end
local function power(k) return k == 0 and "" or k == 1 and "x" or "x^{" .. k .. "}" end
local function expanded(c, o)
  local L = {}
  for k = #c, 0, -1 do L[#L + 1] = { c[k], power(k) } end
  return sum(L, o)
end
local function product(X, i, o, last)                        -- alle Faktoren ausser i, bis last
  local s = ""
  for j = 1, last or #X do if j ~= i then s = s .. minus("x", X[j], o) end end
  return s
end
local function newtonform(P, o)
  local D_ = P.dd or I.divided(P.X, P.Y)
  P.dd = D_
  local L = {}
  for i = 1, P.n do L[i] = { D_[i][i - 1], product(P.X, nil, o, i - 1), dot = false } end
  return sum(L, o)
end
local function lagrangeform(P, o)
  local L = {}
  for i = 1, P.n do
    local _, den = I.basis(P.X, i)
    L[i] = { P.Y[i] / den, product(P.X, i, o) }
  end
  return sum(L, o)
end
local function piece(P, i, o, expand)                        -- i-tes Stueck
  local S = P.S
  local a, b, c, d = Q.lift(S.a[i]), Q.lift(S.b[i]), Q.lift(S.c[i]), Q.lift(S.d[i])
  if expand then
    local r = P.X[i]
    return expanded({ [0] = a - b * r + c * r * r - d * r * r * r, b - c * r * 2 + d * r * r * 3, c - d * r * 3, d }, o)
  end
  local u = minus("x", P.X[i], o)
  return sum({ { a, "" }, { b, u }, { c, u .. "^2" }, { d, u .. "^3" } }, o)
end
local function trigterm(P, o)
  local L = { { Q.lift(P.A[0] / 2), "" } }
  local w = P.omega
  for k = 1, #P.A do
    local f = k * w
    local r, e = num(Q.lift(abs(f - floor(f + 0.5)) < 1e-12 and floor(f + 0.5) or f), o)
    local u = (r == "1" and "" or r .. (e and "" or "\\,")) .. minus("x", P.X[1], o)
    for _, q in ipairs { { P.A[k], "\\cos" }, { P.Bk[k], "\\sin" } } do
      L[#L + 1] = { Q.lift(abs(q[1]) < 1e-12 and 0 or q[1]), q[2] .. (u:sub(1, 1) == "(" and u or "(" .. u .. ")") }
    end
  end
  return sum(L, o)
end
local function name(P) return P.family == "polynomial" and "p" or P.family == "trigonometric" and "t" or "s" end
local function equal(e) return e and "=" or "\\approx " end
local function range_tex(P, i, o) return num(P.X[i], o) .. "\\le x\\le " .. num(P.X[i + 1], o) end
local function whole(P, m, o)                                -- ganze Vorschrift: Text und Genauigkeit
  local form = m.form or (P.method == "newton" or P.method == "lagrange") and P.method or "expanded"
  if P.family == "trigonometric" then return trigterm(P, o) end
  if P.family == "piecewise" then
    if form ~= "expanded" and form ~= "local" then warn("form: bei Stuecken gibt es expanded und local") end
    local s, ok = "", true
    for i = 1, P.n - 1 do
      local t, e = piece(P, i, o, m.form == "expanded" or P.method == "linear" and m.form ~= "local")
      ok = ok and e
      s = s .. (i > 1 and "\\\\" or "") .. t .. "&" .. range_tex(P, i, o)
    end
    return "\\begin{cases}" .. s .. "\\end{cases}", ok
  end
  if form == "newton" then return newtonform(P, o) elseif form == "lagrange" then return lagrangeform(P, o)
  elseif form ~= "expanded" then warn("form: kennt expanded, lagrange und newton") end
  P.coef = P.coef or I.expand(P.X, P.Y)
  return expanded(P.coef, o)
end
local function maxerror(P)
  if not P.f then return nil end
  if not P.err then
    local e = 0
    for i = 0, 2000 do
      local x = P.from + (P.to - P.from) * i / 2000
      local u, v = P.p(x), P.f(x)
      if finite(u) and finite(v) then e = max(e, abs(u - v)) end
    end
    P.err = e
  end
  return P.err
end
local function statement(P, m, C, d)
  local o = format(m, C, d)
  local f = name(P)
  if P.at then
    local v = P.p(P.at)
    if not finite(v) then return T.say(C, "Die Stelle liegt außerhalb der Stützstellen.", "The place is outside the nodes.") end
    local s, e = num(guess(v), o)
    local a, ea = num(P.At, o)
    return "$" .. f .. "(" .. a .. ")" .. equal(e and ea) .. s .. "$"
  end
  local s, e = whole(P, m, o)
  return "$" .. f .. "(x)" .. equal(e) .. s .. "$"
end
function T.interpolationquantity(spec, what, C)
  local P = T.interpolation(spec, "numValue")
  what = K.trim(what)
  if what == "n" then return P.n
  elseif what == "degree" then
    if P.family ~= "polynomial" then warn("numValue: degree gibt es nur bei Polynomen") return 0 end
    local c = I.expand(P.X, P.Y)
    for k = #c, 1, -1 do if abs(val(c[k])) > 1e-10 then return k end end
    return 0
  elseif what == "max error" then
    if not P.f then warn("numValue: max error braucht f") return 0 end
    return maxerror(P)
  elseif what == "status" then return 0, statement(P, {}, C, C.digits or 6)
  elseif what == "y" or what == "error" then
    local v = P.at and P.p(P.at)
    if not finite(v) then warn("numValue: at=... angeben, eine Stelle zwischen den Punkten") return 0 end
    if what == "y" then return v end
    if not P.f then warn("numValue: error braucht f") return 0 end
    return abs(v - P.f(P.at))
  end
  warn("numValue: Groesse '" .. what .. "' unbekannt")
  return 0
end

------------------------------------------------------------------------
-- Bilder
------------------------------------------------------------------------
local function axisrange(m, a, b)
  local x1, x2 = R.range(m.domain, conv)
  if not x1 then local s = 0.08 * (b - a) x1, x2 = a - s, b + s if a >= 0 and x1 < 0 then x1 = -0.06 * (b - a) end end
  if x1 == x2 then x2 = x1 + 1 elseif x1 > x2 then x1, x2 = x2, x1 end
  return x1, x2
end
-- Fenster: Punkte ganz, Kurven hoechstens anderthalbmal so hoch wie die Punkte
local function window(m, x1, x2, ys, F, a, b, w, h)
  local y1, y2 = R.range(m.range, conv)
  if not y1 then
    y1, y2 = huge, -huge
    for _, y in ipairs(ys) do y1, y2 = min(y1, y), max(y2, y) end
    local span = max(y2 - y1, 1e-9)
    if y2 - y1 < 1e-9 then span = max(1, abs(y1)) end
    local lo, hi = y1 - 1.5 * span, y2 + 1.5 * span
    for _, f in ipairs(F) do
      for i = 0, 300 do local y = f(a + (b - a) * i / 300) if finite(y) then y1, y2 = min(y1, max(lo, y)), max(y2, min(hi, y)) end end
    end
    if y2 - y1 < 1e-9 then y2 = y1 + 1 end
    local s = y2 - y1
    if y1 > 0 and y1 < 0.6 * y2 then y1 = 0 elseif y2 < 0 and y2 > 0.6 * y1 then y2 = 0 end
    y1, y2 = y1 == 0 and 0 or y1 - 0.08 * s, y2 == 0 and 0.08 * s or y2 + 0.08 * s
  end
  if y1 == y2 then y2 = y1 + 1 elseif y1 > y2 then y1, y2 = y2, y1 end
  return T.view(x1, x2, y1, y2, 0, 0, max(1, R.num(m.width, w)), max(1, R.num(m.height, h)))
end
local function list(s) local L = {} for _, c in ipairs(K.splittop(K.stripbraces(s))) do c = K.stripbraces(K.trim(c)) if c ~= "" then L[#L + 1] = c end end return L end
local function pointlabel(C, V, P, i, kind, at, dist, f)
  local p = V:p(P.x[i], P.y[i])
  local s = kind == "names" and "$P_{" .. i - 1 .. "}$" or "$(" .. T.short(P.x[i], 3, C.lang) .. "\\,|\\," .. T.short(P.y[i], 3, C.lang) .. ")$"
  local side = at
  if not side then                                           -- wo die Kurve gerade nicht ist
    local e = 0.25 / V.sx
    local l, r = f(P.x[i] - e), f(P.x[i] + e)
    l, r = finite(l) and l or P.y[i], finite(r) and r or P.y[i]
    side = (l + r) / 2 > P.y[i] + 0.03 / V.sy and "below" or "above"
    if abs(r - l) * V.sy > 0.3 then side = side .. ((r > l) == (side == "above") and " left" or " right") end
  end
  local u = T.sides[side]
  if not u then warn("pos: '" .. side .. "' ist keine Lage") u = T.sides.above end
  local g = 0.12 + (T.cm(dist) or 0)
  C.o:node("num node label, anchor=" .. u[3], { p[1] + u[1] * g, p[2] + u[2] * g }, s)
end
local look = "domain;range;width;height;ticks;y ticks;grid"
T.known.numInterpolation = look .. ";points;labels;drops;function;with;names;legend;digits;fractions;form;pos;dist;statement"
T.cmd.numInterpolation = function(_, m, C, a)
  local P = T.interpolation(a[1], "numInterpolation")
  local L = { P }
  for _, s in ipairs(type(m.with) == "string" and list(m.with) or {}) do L[#L + 1] = T.interpolation(a[1], "numInterpolation", s) end
  local x1, x2 = axisrange(m, min(P.from, P.at or P.from), max(P.to, P.at or P.to))
  local F = {}
  for i, p in ipairs(L) do F[i] = p.p end
  local withf = P.f and K.bool(m["function"], true)
  if withf then F[#F + 1] = P.f end
  local V = window(m, x1, x2, P.y, F, P.from, P.to, 8, 5)
  local o = C.o
  local n = #L
  T.axes(C, V, { xticks = m.ticks, yticks = m["y ticks"], grid = K.bool(m.grid, false) })
  if K.bool(m.drops, false) then
    for i = 1, P.n do o:line("num drop", V:p(P.x[i], max(V.y1, min(V.y2, 0))), V:p(P.x[i], P.y[i])) end
  end
  T.clip(C, V, function()
    if withf then T.graph(C, V, P.f, "num function") end
    for i, p in ipairs(L) do o:stage(i + 1) T.graph(C, V, p.p, n == 1 and "num graph" or "num compare,num compare " .. (i - 1) % 6 + 1) end
  end)
  if P.at then
    o:stage(2)
    local y = P.p(P.at)
    if finite(y) and V:inside(P.at, y) then
      o:line("num drop", V:p(P.at, max(V.y1, min(V.y2, 0))), V:p(P.at, y))
      o:node("num iterate", V:p(P.at, y))
    end
  end
  o:stage(1)
  local labels = m.labels == true and "names" or m.labels or "none"
  if labels ~= "none" and labels ~= "names" and labels ~= "values" then warn("numInterpolation: labels kennt names, values und none") labels = "none" end
  local pos, dist = T.map(m.pos), T.map(m.dist)
  for i = 1, P.n do
    local k = "P" .. i - 1
    if V:inside(P.x[i], P.y[i], 0.01) then
      if K.bool(m.points, true) then o:node("num node", V:p(P.x[i], P.y[i])) end
      if labels ~= "none" then pointlabel(C, V, P, i, labels, pos[k], dist[k], P.p) end
    end
    o:coordinate(C.name .. "-" .. k, V:p(P.x[i], P.y[i]))
  end
  -- Legende rechts
  if K.bool(m.legend, n > 1 or withf) then
    local names = type(m.names) == "string" and list(m.names) or {}
    local y = V.h - 0.1
    for i, p in ipairs(L) do
      o:stage(i + 1)
      T.legend(C, { V.w + 0.9, y }, n == 1 and "num graph" or "num compare,num compare " .. (i - 1) % 6 + 1, names[i] or title(p, C))
      y = y - 0.55
    end
    o:stage(1)
    if withf then T.legend(C, { V.w + 0.9, y }, "num function", names[n + 1] or "$f(x)=" .. M.tex(P.t, { lang = C.lang }) .. "$") end
  end
  if K.bool(m.statement, false) then T.sentence(C, V.y1 >= 0 and -0.45 or 0, n + 2, statement(P, m, C)) end
end

-- Grundfunktionen: eine Kurve je Stuetzstelle, dort 1 und an den anderen 0
T.known.numInterpolationBasis = look .. ";weighted;labels"
T.cmd.numInterpolationBasis = function(_, m, C, a)
  local P = T.interpolation(a[1], "numInterpolationBasis")
  if P.method == "akima" or P.method == "monotone" or P.method == "hermite" then warn("numInterpolationBasis: fuer " .. P.method .. " gibt es keine solchen Grundfunktionen") return end
  local weighted = K.bool(m.weighted, false)
  local F, ys = {}, { 0 }
  for i = 1, P.n do
    local e = {}
    for j = 1, P.n do e[j] = j == i and (weighted and P.y[i] or 1) or 0 end
    if P.family == "polynomial" then F[i] = I.polynomial(P.x, e)
    elseif P.family == "trigonometric" then local u, v = I.trigonometric(e) F[i] = I.trigfun(u, v, P.x[1], P.omega)
    elseif P.method == "linear" then F[i] = I.piecewise(I.linear(P.x, e))
    else F[i] = I.piecewise(I.spline(P.x, e, P.ends, 0, 0)) end
    ys[#ys + 1] = weighted and P.y[i] or 1
  end
  if weighted then F[#F + 1] = P.p end
  local x1, x2 = axisrange(m, P.from, P.to)
  local V = window(m, x1, x2, ys, F, P.from, P.to, 8, 4)
  local o = C.o
  T.axes(C, V, { xticks = m.ticks, yticks = m["y ticks"], grid = K.bool(m.grid, false) })
  T.clip(C, V, function()
    for i = 1, P.n do o:stage(i + 1) T.graph(C, V, F[i], "num compare,num compare " .. (i - 1) % 6 + 1) end
    if weighted then o:stage(P.n + 2) T.graph(C, V, P.p, "num graph,num basis sum") end
  end)
  local letter = P.family == "polynomial" and "L" or "B"
  for i = 1, P.n do
    o:stage(i + 1)
    local y = weighted and P.y[i] or 1
    if V:inside(P.x[i], y) then o:node("num compare mark,num compare mark " .. (i - 1) % 6 + 1, V:p(P.x[i], y)) end
    if K.bool(m.labels, true) then
      T.legend(C, { V.w + 0.9, V.h - 0.1 - (i - 1) * 0.5 }, "num compare,num compare " .. (i - 1) % 6 + 1, "$" .. (weighted and "y_{" .. i - 1 .. "}" or "") .. letter .. "_{" .. i - 1 .. "}$")
    end
  end
  if weighted and K.bool(m.labels, true) then o:stage(P.n + 2) T.legend(C, { V.w + 0.9, V.h - 0.1 - P.n * 0.5 }, "num graph,num basis sum", T.say(C, "Summe", "sum")) end
end

-- Abweichung p - f ueber x
T.known.numInterpolationErrorPlot = look .. ";with;names;legend"
T.cmd.numInterpolationErrorPlot = function(_, m, C, a)
  local P = T.interpolation(a[1], "numInterpolationErrorPlot")
  if not P.f then warn("numInterpolationErrorPlot: f=... angeben") return end
  local L, F = { P }, {}
  for _, s in ipairs(type(m.with) == "string" and list(m.with) or {}) do L[#L + 1] = T.interpolation(a[1], "numInterpolationErrorPlot", s) end
  local top = 0
  for i, p in ipairs(L) do
    F[i] = function(x) if x < p.from - 1e-9 or x > p.to + 1e-9 then return nil end local u, v = p.p(x), p.f(x) return finite(u) and finite(v) and u - v or nil end
    top = max(top, maxerror(p))
  end
  if top < 1e-13 then warn("numInterpolationErrorPlot: der Fehler ist null") top = 1 end
  local x1, x2 = axisrange(m, P.from, P.to)
  m = setmetatable({ range = m.range or ("%.17g:%.17g"):format(-1.08 * top, 1.08 * top) }, { __index = m })
  local V = window(m, x1, x2, { 0 }, F, P.from, P.to, 8, 3.5)
  local o = C.o
  T.axes(C, V, { xticks = m.ticks, yticks = m["y ticks"], grid = K.bool(m.grid, false), yname = "$p(x)-f(x)$" })
  local n = #L
  T.clip(C, V, function() for i = 1, n do o:stage(i + 1) T.graph(C, V, F[i], n == 1 and "num line" or "num compare,num compare " .. (i - 1) % 6 + 1) end end)
  for i, p in ipairs(L) do
    o:stage(i + 1)
    if n == 1 then for _, x in ipairs(p.x) do if V:inside(x) then o:node("num node", V:p(x, 0)) end end end
    if K.bool(m.legend, n > 1) then
      local names = type(m.names) == "string" and list(m.names) or {}
      T.legend(C, { V.w + 0.9, V.h - 0.1 - (i - 1) * 0.55 }, n == 1 and "num line" or "num compare,num compare " .. (i - 1) % 6 + 1, names[i] or title(p, C) .. (p.m.nodes == "chebyshev" and T.say(C, ", Tschebyscheff", ", Chebyshev") or ""))
    end
  end
end

------------------------------------------------------------------------
-- Schemata und Tabellen
------------------------------------------------------------------------
local function scheme(P, m, C, Z, head, what)                -- dreieckiges Schema, Ergebnisse auf der Schraegen
  local o = format(m, C)
  if P.n > 12 then warn(what .. ": hoechstens 12 Punkte") return end
  local rows = {}
  for i = 1, P.n do
    rows[i] = { m_((num(P.X[i], o))), m_((num(P.Y[i], o))) }
    for k = 1, P.n - 1 do rows[i][k + 2] = k < i and m_((num(Q.lift(Z[i][k]), o))) or "" end
  end
  return T.table(C, setmetatable({ ["row height"] = m["row height"] or (o.fractions and 0.7 or 0.6) }, { __index = m }), head, rows, function(_, c) return c <= 2 end,
    { back = function(i, c, x1, y1, x2, y2) if what == "numDividedDifferences" and c == i + 1 or what == "numNeville" and i == P.n and c == P.n + 1 then C.o:rect("num coefficient", x1, y1, x2, y2) end end })
end
local cells = "digits;fractions;blank;gaps;seed;statement;row height"
T.known.numDividedDifferences = cells
T.cmd.numDividedDifferences = function(_, m, C, a)
  local P = T.interpolation(a[1], "numDividedDifferences")
  P.dd = P.dd or I.divided(P.X, P.Y)
  local head = { "$x_i$", "$y_i$" }
  for k = 1, P.n - 1 do head[k + 2] = k == 1 and "$[x_{i-1},x_i]$" or "$[x_{i-" .. k .. "},\\dots,x_i]$" end
  local _, low = scheme(P, m, C, P.dd, head, "numDividedDifferences")
  if low and K.bool(m.statement, false) then
    local s, e = newtonform(P, format(m, C))
    T.sentence(C, low, P.n + 1, "$p(x)" .. equal(e) .. s .. "$")
  end
end
T.known.numNeville = cells
T.cmd.numNeville = function(_, m, C, a)
  local P = T.interpolation(a[1], "numNeville")
  if not P.at then warn("numNeville: at=... angeben") return end
  local head = { "$x_i$", "$y_i$" }
  for k = 1, P.n - 1 do head[k + 2] = "$k=" .. k .. "$" end
  local Z = I.neville(P.X, P.Y, P.At)
  local _, low = scheme(P, m, C, Z, head, "numNeville")
  if low and K.bool(m.statement, false) then
    local o = format(m, C)
    local u, e1 = num(P.At, o)
    local s, e2 = num(Z[P.n][P.n - 1], o)
    T.sentence(C, low, P.n + 1, "$p(" .. u .. ")" .. equal(e1 and e2) .. s .. "$")
  end
end
T.known.numSplineTable = "digits;fractions;blank;gaps;seed;row height"
T.cmd.numSplineTable = function(_, m, C, a)
  local P = T.interpolation(a[1], "numSplineTable")
  if P.family ~= "piecewise" then warn("numSplineTable: nur fuer spline, linear, hermite, akima und monotone") return end
  if P.n > 40 then warn("numSplineTable: hoechstens 40 Punkte") return end
  local o, rows = format(m, C), {}
  local head = { "$i$", T.say(C, "Bereich", "range"), "$a_i$", "$b_i$", "$c_i$", "$d_i$" }
  local S, linear = P.S, P.method == "linear"
  if linear then head[5], head[6] = nil, nil end
  for i = 1, P.n - 1 do
    rows[i] = { m_(i - 1), m_(T.interval(C, (num(P.X[i], o)), (num(P.X[i + 1], o)))), m_((num(Q.lift(S.a[i]), o))), m_((num(Q.lift(S.b[i]), o))) }
    if not linear then rows[i][5], rows[i][6] = m_((num(Q.lift(S.c[i]), o))), m_((num(Q.lift(S.d[i]), o))) end
  end
  T.table(C, setmetatable({ ["row height"] = m["row height"] or (o.fractions and 0.7 or 0.6) }, { __index = m }), head, rows, function(_, c) return c <= 2 end)
end

------------------------------------------------------------------------
-- Texte
------------------------------------------------------------------------
T.textknown.numInterpolationTerm = "form;digits;fractions"
T.texts.numInterpolationTerm = function(a, m, C)
  local P = T.interpolation(a[1], "numInterpolationTerm")
  local s, e = whole(P, m, format(m, C))
  return "\\ensuremath{" .. name(P) .. "(x)" .. equal(e) .. s .. "}"
end
T.textknown.numInterpolationSteps = "digits;fractions;blank;gaps;seed;step;highlight"
T.texts.numInterpolationSteps = function(a, m, C)
  local P = T.interpolation(a[1], "numInterpolationSteps")
  local o = format(m, C)
  local L, count = {}, 0
  local function ask(s) count = count + 1 return { count, s } end
  local X, Y, n = P.X, P.Y, P.n
  local function number(q) return (num(q, o)) end
  local function par(q) local s = number(q) return val(q) < 0 and "(" .. s .. ")" or s end
  local function add(left, ok, ...) L[#L + 1] = { left, equal(ok), ... } end
  if P.family == "polynomial" and P.method ~= "lagrange" and P.method ~= "polynomial" and P.method ~= "newton" then
    warn("numInterpolationSteps: fuer neville gibt es \\numNeville") return ""
  end
  if P.family ~= "piecewise" and n > 8 or n > 12 then warn("numInterpolationSteps: zu viele Punkte") return "" end
  if P.method == "newton" then
    P.dd = P.dd or I.divided(X, Y)
    for i = 1, n do
      local v, e = num(P.dd[i][i - 1], o)
      if i == 1 then add("c_0", e, "y_0=", ask(v))
      elseif i == 2 then add("c_1", e, "\\frac{y_1-y_0}{x_1-x_0}=\\frac{" .. number(Y[2]) .. "-" .. par(Y[1]) .. "}{" .. number(X[2]) .. "-" .. par(X[1]) .. "}" .. equal(e), ask(v))
      else
        local u, w = P.dd[i][i - 2], P.dd[i - 1][i - 2]
        local idx = i == 3 and "x_0,x_1,x_2" or "x_0,\\dots,x_{" .. i - 1 .. "}"
        L[#L + 1] = { "c_{" .. i - 1 .. "}", "=[" .. idx .. "]" .. equal(e) .. "\\frac{" .. number(u) .. "-" .. par(w) .. "}{" .. number(X[i]) .. "-" .. par(X[1]) .. "}" .. equal(e), ask(v) }
      end
    end
    local s, e = newtonform(P, o)
    add("p(x)", e, ask(s))
    P.coef = P.coef or I.expand(X, Y)
    s, e = expanded(P.coef, o)
    add("", e, ask(s))
  elseif P.family == "polynomial" then
    for i = 1, n do
      local den = ""
      for j = 1, n do if j ~= i then den = den .. "(" .. number(X[i]) .. "-" .. par(X[j]) .. ")" end end
      local _, q = I.basis(X, i)
      local s, e = num(Q.new(1) / q, o)
      local f = product(X, i, o)
      s = s == "1" and f or s == "-1" and "-" .. f or s .. "\\," .. f
      add("L_{" .. i - 1 .. "}(x)", true, "\\frac{" .. f .. "}{" .. den .. "}" .. equal(e), ask(s))
    end
    local T_ = {}
    for i = 1, n do T_[i] = { Y[i], "L_{" .. i - 1 .. "}(x)" } end
    local s, e = sum(T_, o)
    add("p(x)", e, s)
    P.coef = P.coef or I.expand(X, Y)
    s, e = expanded(P.coef, o)
    add("", e, ask(s))
  elseif P.family == "trigonometric" then
    for k = 0, #P.A do
      for _, q in ipairs { { P.A[k], "a", "\\cos" }, { P.Bk[k], "b", "\\sin" } } do
        if q[1] and not (q[2] == "b" and n % 2 == 0 and k == #P.A) then
          local v = Q.lift(abs(q[1]) < 1e-12 and 0 or q[1])
          local s, e = num(v, o)
          local half = n % 2 == 0 and k == #P.A and k > 0
          local arg = k == 0 and "" or q[3] .. "\\frac{" .. (2 * k == 2 and "2" or 2 * k) .. "\\pi j}{" .. n .. "}"
          add(q[2] .. "_{" .. k .. "}", true, "\\frac{" .. (half and 1 or 2) .. "}{" .. n .. "}\\sum_{j=0}^{" .. n - 1 .. "}y_j" .. (arg ~= "" and "\\," .. arg or "") .. equal(e), ask(s))
        end
      end
    end
    local s, e = trigterm(P, o)
    add("t(x)", e, ask(s))
  elseif P.method == "linear" then
    for i = 1, n - 1 do
      local s, e = piece(P, i, o, true)
      local b, eb = num(Q.lift(P.S.b[i]), o)
      add("m_{" .. i - 1 .. "}", eb, "\\frac{" .. number(Y[i + 1]) .. "-" .. par(Y[i]) .. "}{" .. number(X[i + 1]) .. "-" .. par(X[i]) .. "}" .. equal(eb), ask(b))
      add("s_{" .. i - 1 .. "}(x)", e, ask(s), "\\qquad " .. range_tex(P, i, o))
    end
  else
    local S = P.S
    if P.method == "spline" and S.A then
      local h, d = "", ""
      local eh, ed = true, true
      for i = 1, n - 1 do
        local u, e1 = num(S.h[i], o)
        local v, e2 = num(S.s[i], o)
        h = h .. (i > 1 and ",\\quad " or "") .. "h_{" .. i - 1 .. "}" .. equal(e1) .. u
        d = d .. (i > 1 and ",\\quad " or "") .. "m_{" .. i - 1 .. "}" .. equal(e2) .. v
        eh, ed = eh and e1, ed and e2
      end
      L[#L + 1] = { "", h }
      L[#L + 1] = { "", d }
      for i = 1, n do
        local G = {}
        for j = 1, n do G[j] = { Q.lift(S.A[i][j]), "M_{" .. j - 1 .. "}" } end
        local s, e1 = sum(G, o)
        local r, e2 = num(Q.lift(S.B[i]), o)
        L[#L + 1] = { s, equal(e1 and e2), ask(r) }
      end
      local l = { "", "" }
      for i = 1, n do
        local s, e = num(Q.lift(S.M[i]), o)
        l[#l + 1] = (i > 1 and ",\\quad " or "") .. "M_{" .. i - 1 .. "}" .. equal(e)
        l[#l + 1] = ask(s)
      end
      L[#L + 1] = l
    elseif S.m then
      local l = { "", "" }
      for i = 1, n do
        local s, e = num(Q.lift(S.m[i]), o)
        l[#l + 1] = (i > 1 and ",\\quad " or "") .. "s'(x_{" .. i - 1 .. "})" .. equal(e)
        l[#l + 1] = ask(s)
      end
      L[1] = l
    end
    for i = 1, n - 1 do
      local s, e = piece(P, i, o)
      add("s_{" .. i - 1 .. "}(x)", e, ask(s))
    end
  end
  if P.at then
    local v = P.p(P.at)
    if finite(v) then
      local u, e1 = num(P.At, o)
      local s, e2 = num(guess(v), o)
      add(name(P) .. "(" .. u .. ")", e1 and e2, ask(s))
    end
  end
  return T.lines(m, L, count)
end

------------------------------------------------------------------------
-- Vergleich: groesster Fehler fuer mehrere Zahlen von Stuetzstellen
------------------------------------------------------------------------
local function several(a, m, C, what)
  local N, L = {}, {}
  for _, v in ipairs(R.list("{" .. a[3] .. "}", conv)) do if v >= 2 and v <= 200 then N[#N + 1] = floor(v + 0.5) else warn(what .. ": die Zahl der Punkte muss zwischen 2 und 200 liegen") end end
  table.sort(N)
  local names = type(m.names) == "string" and list(m.names) or {}
  for i, s in ipairs(list(a[1])) do
    local l = { err = {} }
    for k, n in ipairs(N) do
      local P = T.interpolation(a[2], what, s .. ",n=" .. n)
      if not P.f or P.m.points or P.m.x then warn(what .. ": f, from und to angeben, keine Punkte") return end
      l.err[k] = maxerror(P)
      l.name = names[i] or title(P, C) .. (P.m.nodes == "chebyshev" and T.say(C, ", Tschebyscheff", ", Chebyshev") or "")
    end
    L[#L + 1] = l
  end
  if #L == 0 or #N == 0 then warn(what .. ": Verfahren und Zahlen angeben") return end
  return L, N
end
T.known.numInterpolationCompare = "digits;names;blank;gaps;seed;row height"
T.cmd.numInterpolationCompare = function(_, m, C, a)
  local L, N = several(a, m, C, "numInterpolationCompare")
  if not L then return end
  local d = T.int(m.digits, 1, 0, 8)
  local head, rows = { "$n$" }, {}
  for j, l in ipairs(L) do head[j + 1] = l.name end
  for i, n in ipairs(N) do
    rows[i] = { m_(n) }
    for j, l in ipairs(L) do rows[i][j + 1] = m_(l.err[i] < 1e-14 and "0" or T.sci(l.err[i], d, C.lang)) end
  end
  T.table(C, m, head, rows, function(_, j) return j == 1 end)
end
T.known.numInterpolationComparePlot = "names;width;height;smallest;grid;labels"
T.cmd.numInterpolationComparePlot = function(_, m, C, a)
  local L, N = several(a, m, C, "numInterpolationComparePlot")
  if not L then return end
  if #N < 2 then warn("numInterpolationComparePlot: mindestens zwei Zahlen angeben") return end
  local least, hi, lo = -T.int(m.smallest, 12, 1, 15), -99, 0
  for _, l in ipairs(L) do
    l.pts = {}
    for i, n in ipairs(N) do
      local g = l.err[i] > 1e-15 and math.log(l.err[i], 10) or -99
      l.pts[i] = { n, g }
      hi = max(hi, g)
      if g > least then lo = min(lo, g) end
    end
  end
  local X, last, w = {}, -huge, R.num(m.width, 7)
  for _, n in ipairs(N) do
    local x = (n - N[1]) / (N[#N] - N[1]) * w
    if x - last > 0.12 + 0.17 * #tostring(n) then X[#X + 1] = { n, n } last = x end
  end
  T.errorplot(C, m, L, { hi = hi, lo = lo, least = least, x1 = N[1], x2 = N[#N], ticks = X, xname = "$n$", yname = T.say(C, "größter Fehler", "largest error") })
end

------------------------------------------------------------------------
-- Tschebyscheff-Stellen: gleiche Boegen auf dem Halbkreis
------------------------------------------------------------------------
local ckeys = D.set("from;to;n")
T.known.numChebyshev = "width;labels;digits;equidistant"
T.cmd.numChebyshev = function(_, m, C, a)
  local p = K.parse(a[1])
  for _, it in ipairs(p.order) do if not ckeys[it.k] then warn("numChebyshev: Angabe '" .. it.raw .. "' unbekannt") end end
  local x1, x2, n = T.number(p.map.from, -1), T.number(p.map.to, 1), T.int(p.map.n, 5, 1, 60)
  if x1 >= x2 then warn("numChebyshev: from muss kleiner sein als to") x1, x2 = -1, 1 end
  local o, r = C.o, max(1, R.num(m.width, 8)) / 2
  local arc = {}
  for i = 0, 90 do local t = pi * i / 90 arc[i + 1] = { r - r * math.cos(t), r * math.sin(t) } end
  o:stage(1)
  o:poly("num chebyshev circle", arc)
  o:line("num axis", { 0, 0 }, { 2 * r, 0 })
  local d, free = T.int(m.digits, 2, 0, 10), T.slots()
  local labels = K.bool(m.labels, true)
  for _, e in ipairs { { 0, x1 }, { 2 * r, x2 } } do
    o:line("num tick", { e[1], -0.1 }, { e[1], 0.1 })
    if labels then local s = T.short(e[2], d, C.lang) free(e[1], B.width(s)) o:node("num tick label, anchor=north", { e[1], -0.15 }, m_(s)) end
  end
  for i, x in ipairs(I.chebyshev(x1, x2, n)) do
    o:stage(i + 1)
    local t = pi * (2 * i - 1) / (2 * n)
    local q = { r - r * math.cos(t), r * math.sin(t) }
    o:line("num chebyshev radius", { r, 0 }, q)
    o:line("num drop", q, { q[1], 0 })
    o:node("num chebyshev point", q)
    o:node("num node", { q[1], 0 })
    if labels then
      local s = T.short(abs(x) < 1e-12 and 0 or x, d, C.lang)
      if free(q[1], B.width(s) + 0.1) then o:node("num tick label, anchor=north", { q[1], -0.15 }, m_(s)) end
    end
    o:coordinate(C.name .. "-x" .. i - 1, { q[1], 0 })
  end
  if K.bool(m.equidistant, false) and n > 1 then             -- zum Vergleich darunter
    o:stage(n + 2)
    local y = labels and -0.9 or -0.5
    o:line("num axis", { 0, y }, { 2 * r, y })
    for i = 0, n - 1 do o:node("num node", { 2 * r * i / (n - 1), y }) end
  end
end

------------------------------------------------------------------------
-- Kurve durch Punkte der Ebene: beide Koordinaten haengen von einem Parameter ab
------------------------------------------------------------------------
T.known.numSplineCurve = look .. ";axes;points;labels;pos;dist;with;names;legend"
T.cmd.numSplineCurve = function(_, m, C, a)
  local p = K.parse(a[1])
  local P0, specs = p.map, {}
  local pts = type(P0.points) == "string" and pairs_of(P0.points) or {}
  if #pts < 2 then warn("numSplineCurve: points={(..)(..)..} mit mindestens zwei Punkten angeben") return end
  local base
  for _, it in ipairs(p.order) do if word(it) then base = word(it) elseif not keys[it.k] then warn("numSplineCurve: Angabe '" .. it.raw .. "' unbekannt") end end
  specs[1] = { base or "spline", P0 }
  for _, s in ipairs(type(m.with) == "string" and list(m.with) or {}) do
    local q = K.parse(s)
    local w = base or "spline"
    for _, it in ipairs(q.order) do w = word(it) or w end
    specs[#specs + 1] = { w, setmetatable(q.map, { __index = P0 }) }
  end
  local closed = K.bool(P0.closed, false)
  local U = {}
  for i, q in ipairs(pts) do U[i] = { val(q[1]), val(q[2]) } end
  local n0 = #U
  if closed and (U[1][1] ~= U[n0][1] or U[1][2] ~= U[n0][2]) then U[n0 + 1] = U[1] else closed = closed and true end
  local curves = {}
  for _, s in ipairs(specs) do
    local w, q = s[1], s[2]
    local par = q.parameter or "chordal"
    local e = par == "uniform" and 0 or par == "centripetal" and 0.5 or 1
    if par ~= "uniform" and par ~= "centripetal" and par ~= "chordal" then warn("parameter: kennt chordal, centripetal und uniform") par = "chordal" end
    local t, X, Y = { 0 }, {}, {}
    for i, u in ipairs(U) do
      X[i], Y[i] = u[1], u[2]
      if i > 1 then
        local l = math.sqrt((u[1] - U[i - 1][1]) ^ 2 + (u[2] - U[i - 1][2]) ^ 2)
        if l == 0 then warn("numSplineCurve: zwei gleiche Punkte hintereinander") return end
        t[i] = t[i - 1] + l ^ e
      end
    end
    local curve = {}
    if family[w] == "polynomial" then
      local f, g = I.polynomial(t, X), I.polynomial(t, Y)
      for i = 0, 240 do local u = t[#t] * i / 240 curve[#curve + 1] = { f(u), g(u) } end
    elseif w == "spline" or w == "akima" or w == "linear" or w == "monotone" then
      local function build(Z)
        if w == "spline" then return I.spline(t, Z, closed and "periodic" or q.ends or "natural") end
        return I[w](t, Z)
      end
      local A, E = build(X), build(Y)
      curve[1] = U[1]
      for i = 1, #t - 1 do                                   -- kubische Stuecke genau als Bezierkurven
        local h = (t[i + 1] - t[i]) / 3
        local function ctl(S, z0, z1) return z0 + h * S.b[i], z1 - h * (S.b[i] + 6 * h * S.c[i] + 27 * h * h * S.d[i]) end
        local ax, bx = ctl(A, X[i], X[i + 1])
        local ay, by = ctl(E, Y[i], Y[i + 1])
        curve[#curve + 1] = { ax, ay, bx, by, X[i + 1], Y[i + 1] }
      end
    else warn("numSplineCurve: kennt spline, akima, linear und polynomial") return end
    curves[#curves + 1] = { curve, w, par }
  end
  -- Fenster: gleiche Einheiten auf beiden Achsen, Groesse durch width
  local bx1, bx2, by1, by2 = huge, -huge, huge, -huge
  local function see(x, y) bx1, bx2, by1, by2 = min(bx1, x), max(bx2, x), min(by1, y), max(by2, y) end
  for _, c in ipairs(curves) do
    local prev
    for _, q in ipairs(c[1]) do
      if #q == 6 then
        for j = 1, 12 do
          local u, v = j / 12, 1 - j / 12
          local function b(k) return v ^ 3 * prev[k] + 3 * u * v * v * q[k] + 3 * u * u * v * q[k + 2] + u ^ 3 * q[k + 4] end
          see(b(1), b(2))
        end
        prev = { q[5], q[6] }
      else see(q[1], q[2]) prev = q end
    end
  end
  local s = 0.06 * max(bx2 - bx1, by2 - by1)
  local x1, x2 = R.range(m.domain, conv)
  local y1, y2 = R.range(m.range, conv)
  if not x1 then x1, x2 = bx1 - s, bx2 + s end
  if not y1 then y1, y2 = by1 - s, by2 + s end
  local w = max(1, R.num(m.width, 6))
  local h = max(0.5, R.num(m.height, w * (y2 - y1) / (x2 - x1)))
  local V = T.view(x1, x2, y1, y2, 0, 0, w, h)
  local o = C.o
  o:stage(1)
  if K.bool(m.axes, false) then T.axes(C, V, { xticks = m.ticks, yticks = m["y ticks"], grid = K.bool(m.grid, false) }) else o:track(0, 0) o:track(w, h) end
  T.clip(C, V, function()
    for i, c in ipairs(curves) do
      o:stage(i + 1)
      local L = {}
      for j, q in ipairs(c[1]) do
        L[j] = {}
        for k = 1, #q, 2 do local z = V:p(q[k], q[k + 1]) L[j][k], L[j][k + 1] = z[1], z[2] end
      end
      o:run(#curves == 1 and "num graph" or "num compare,num compare " .. (i - 1) % 6 + 1, L)
    end
  end)
  o:stage(1)
  local pos, dist = T.map(m.pos), T.map(m.dist)
  local cx, cy = 0, 0
  for i = 1, n0 do cx, cy = cx + U[i][1] / n0, cy + U[i][2] / n0 end
  for i = 1, n0 do
    local q = V:p(U[i][1], U[i][2])
    if K.bool(m.points, true) then o:node("num node", q) end
    if K.bool(m.labels, false) then
      local k = "P" .. i - 1
      local side = pos[k] and T.sides[pos[k]]
      if pos[k] and not side then warn("pos: '" .. pos[k] .. "' ist keine Lage") end
      side = side or T.sides[(U[i][2] >= cy and "above " or "below ") .. (U[i][1] >= cx and "right" or "left")]
      local g = 0.12 + (T.cm(dist[k]) or 0)
      o:node("num node label, anchor=" .. side[3], { q[1] + side[1] * g, q[2] + side[2] * g }, "$P_{" .. i - 1 .. "}$")
    end
    o:coordinate(C.name .. "-P" .. i - 1, q)
  end
  if K.bool(m.legend, #curves > 1) then
    local names = type(m.names) == "string" and list(m.names) or {}
    for i, c in ipairs(curves) do
      o:stage(i + 1)
      local t = family[c[2]] == "polynomial" and titles.polynomial or titles[c[2]]
      T.legend(C, { w + 0.5, h - 0.2 - (i - 1) * 0.55 }, #curves == 1 and "num graph" or "num compare,num compare " .. (i - 1) % 6 + 1, names[i] or t[C.lang == "de" and 1 or 2] .. (c[3] ~= "chordal" and " (" .. c[3] .. ")" or ""))
    end
  end
end

------------------------------------------------------------------------
-- bilineare Interpolation auf einem Gitter
------------------------------------------------------------------------
local bkeys = D.set("values;x;y;at")
local function grid(spec, what)
  local p = K.parse(spec)
  for _, it in ipairs(p.order) do if not bkeys[it.k] then warn(what .. ": Angabe '" .. it.raw .. "' unbekannt") end end
  local G, wide = { v = {} }, nil
  for _, r in ipairs(type(p.map.values) == "string" and K.splittop(K.stripbraces(p.map.values)) or {}) do
    if K.trim(r) ~= "" then
      G.v[#G.v + 1] = exacts(K.trim(r))
      wide = min(wide or huge, #G.v[#G.v])
    end
  end
  if #G.v < 2 or wide < 2 then warn(what .. ": values={{unten links, unten rechts},{oben links, oben rechts}} angeben") return end
  G.n, G.m = wide, #G.v
  local function places(s, n)
    local L = type(s) == "string" and exacts(s) or {}
    if #L > 0 and #L ~= n then warn(what .. ": " .. n .. " Stellen noetig, " .. #L .. " angegeben") L = {} end
    if #L == 0 then for i = 1, n do L[i] = Q.new(i - 1) end end
    for i = 2, n do if val(L[i]) <= val(L[i - 1]) then warn(what .. ": die Stellen muessen wachsen") for j = 1, n do L[j] = Q.new(j - 1) end break end end
    return L
  end
  G.x, G.y = places(p.map.x, G.n), places(p.map.y, G.m)
  if type(p.map.at) == "string" then
    local q = exacts((p.map.at:gsub("^%s*{?%(", ""):gsub("%)}?%s*$", "")))
    if #q == 2 then
      local function cell(L, z) if val(z) < val(L[1]) or val(z) > val(L[#L]) then return nil end for i = #L - 1, 1, -1 do if val(z) >= val(L[i]) then return i end end end
      local i, j = cell(G.x, q[1]), cell(G.y, q[2])
      if i and j then
        G.at, G.i, G.j = q, i, j
        G.q = { G.v[j][i], G.v[j][i + 1], G.v[j + 1][i], G.v[j + 1][i + 1] }
        G.u, G.w = (q[1] - G.x[i]) / (G.x[i + 1] - G.x[i]), (q[2] - G.y[j]) / (G.y[j + 1] - G.y[j])
        G.value, G.low, G.up = I.bilinear(G.q[1], G.q[2], G.q[3], G.q[4], G.u, G.w)
      else warn(what .. ": at liegt nicht im Gitter") end
    else warn(what .. ": at={x,y} angeben") end
  end
  return G
end
T.known.numBilinear = "width;height;fill;resolution;values;labels;digits;fractions;construction;statement"
T.cmd.numBilinear = function(_, m, C, a)
  local G = grid(a[1], "numBilinear")
  if not G then return end
  local o, f = C.o, format(m, C, 3)
  local X, Y = floats(G.x), floats(G.y)
  local w = max(1, R.num(m.width, 5))
  local h = max(1, R.num(m.height, w * min(2, max(0.4, (Y[G.m] - Y[1]) / (X[G.n] - X[1])))))
  local V = T.view(X[1], X[G.n], Y[1], Y[G.m], 0, 0, w, h)
  local lo, hi = huge, -huge
  for j = 1, G.m do for i = 1, G.n do local z = val(G.v[j][i]) lo, hi = min(lo, z), max(hi, z) end end
  o:stage(1)
  if K.bool(m.fill, true) then
    local r = T.int(m.resolution, 0, 0, 40)
    if r == 0 then r = max(4, floor(30 / max(G.n - 1, G.m - 1) + 0.5)) end
    for j = 1, G.m - 1 do for i = 1, G.n - 1 do
      local q1, q2, q3, q4 = val(G.v[j][i]), val(G.v[j][i + 1]), val(G.v[j + 1][i]), val(G.v[j + 1][i + 1])
      for l = 0, r - 1 do for k = 0, r - 1 do
        local z = I.bilinear(q1, q2, q3, q4, (k + 0.5) / r, (l + 0.5) / r)
        local p = V:p(X[i] + (X[i + 1] - X[i]) * k / r, Y[j] + (Y[j + 1] - Y[j]) * l / r)
        local q = V:p(X[i] + (X[i + 1] - X[i]) * (k + 1) / r, Y[j] + (Y[j + 1] - Y[j]) * (l + 1) / r)
        o:rect("num heat=" .. floor(100 * (hi > lo and (z - lo) / (hi - lo) or 0.5) + 0.5), p[1], p[2], min(w, q[1] + 0.01), min(h, q[2] + 0.01))
      end end
    end end
  end
  for i = 1, G.n do o:line("num lattice", V:p(X[i], Y[1]), V:p(X[i], Y[G.m])) end
  for j = 1, G.m do o:line("num lattice", V:p(X[1], Y[j]), V:p(X[G.n], Y[j])) end
  for j = 1, G.m do for i = 1, G.n do
    local p = V:p(X[i], Y[j])
    o:node("num node", p)
    if K.bool(m.values, true) then
      local right = i == G.n and G.n == 2
      o:node("num lattice value, anchor=" .. (j == G.m and "south" or "north") .. (right and " east" or i == 1 and " west" or ""), { p[1] + (right and -0.06 or i == 1 and 0.06 or 0), p[2] + (j == G.m and -0.1 or 0.1) + (j == G.m and 0.2 or -0.2) }, m_((num(G.v[j][i], f))))
    end
  end end
  if K.bool(m.labels, true) then
    for i = 1, G.n do o:node("num tick label, anchor=north", { V:p(X[i], Y[1])[1], -0.55 }, m_((i == 1 and G.n == 2 and "" or "") .. num(G.x[i], f))) end
    for j = 1, G.m do o:node("num tick label, anchor=east", { -0.2, V:p(X[1], Y[j])[2] }, m_((num(G.y[j], f)))) end
  end
  if G.at then
    local x, y = val(G.at[1]), val(G.at[2])
    local p = V:p(x, y)
    if K.bool(m.construction, true) then
      local u, d = V:p(x, Y[G.j + 1]), V:p(x, Y[G.j])
      o:stage(2)
      for _, e in ipairs { { d, G.low }, { u, G.up } } do
        o:node("num iterate", e[1])
        o:node("num lattice value, anchor=south west", { e[1][1] + 0.05, e[1][2] + 0.05 }, m_((num(e[2], f))))
      end
      o:stage(3)
      o:line("num line", d, u)
    end
    o:stage(3)
    o:node("num iterate", p)
    o:node("num lattice value, anchor=west", { p[1] + 0.12, p[2] }, m_((num(G.value, f))))
    o:coordinate(C.name .. "-P", p)
    if K.bool(m.statement, false) then
      local a1, e1 = num(G.at[1], f)
      local a2, e2 = num(G.at[2], f)
      local s, e3 = num(G.value, f)
      T.sentence(C, K.bool(m.labels, true) and -0.9 or -0.3, 4, "$z(" .. a1 .. (C.lang == "de" and "\\,|\\," or ",") .. a2 .. ")" .. equal(e1 and e2 and e3) .. s .. "$")
    end
  end
end
T.textknown.numBilinearSteps = "digits;fractions;blank;gaps;seed;step;highlight"
T.texts.numBilinearSteps = function(a, m, C)
  local G = grid(a[1], "numBilinearSteps")
  if not G then return "" end
  if not G.at then warn("numBilinearSteps: at={x,y} angeben") return "" end
  local o = format(m, C)
  local count, L = 0, {}
  local function ask(s) count = count + 1 return { count, s } end
  local function s(q) return (num(q, o)) end
  local function p(q) return val(q) < 0 and "(" .. s(q) .. ")" or s(q) end
  local function ratio(l, q, z, i)
    local v, e = num(q, o)
    L[#L + 1] = { l, "=\\frac{" .. s(z[2]) .. "-" .. p(z[1][i]) .. "}{" .. s(z[1][i + 1]) .. "-" .. p(z[1][i]) .. "}" .. equal(e), ask(v) }
  end
  ratio("u", G.u, { G.x, G.at[1] }, G.i)
  ratio("v", G.w, { G.y, G.at[2] }, G.j)
  local function mix(l, x, y, t, r)
    local v, e = num(r, o)
    L[#L + 1] = { l, "=" .. "(1-" .. s(t) .. ")\\cdot " .. p(x) .. "+" .. s(t) .. "\\cdot " .. p(y) .. equal(e), ask(v) }
  end
  mix(T.say(C, "z_{\\text{unten}}", "z_{\\text{bottom}}"), G.q[1], G.q[2], G.u, G.low)
  mix(T.say(C, "z_{\\text{oben}}", "z_{\\text{top}}"), G.q[3], G.q[4], G.u, G.up)
  mix("z", G.low, G.up, G.w, G.value)
  return T.lines(m, L, count)
end
end
