-- hhgym-complex-mappings.lua -- Bibliothek mappings: Abbildungen w = f(z)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Bilder in zwei Ebenen: cplxMap (Gitter), cplxMapFigure (Figuren, Kurven), cplxConformal (Winkeltreue),
--   cplxMoebius (dazu method=flow: Kreise durch die Fixpunkte in einer Ebene), cplxJoukowski (Profil)
-- Texte: cplxMapTable (Wertetabelle), cplxDerivative (Ableitung, Drehstreckung), cplxMoebiusSteps
-- In der Umgebung complexplane wird nur das Bild gezeichnet.
return function(T)
local K, B, R, G, Pl, warn = T.K, T.B, T.R, T.G, T.Pl, T.warn
local Cf, Mb = require("hhgym-base-conformal"), require("hhgym-base-moebius")
local E, X = T.parts, T.geo
local pt, at, hide = E.pt, E.at, E.hide
local abs, min, max, cos, sin, rad, deg, atan, floor, ceil, sqrt, exp = math.abs, math.min, math.max, math.cos, math.sin, math.rad, math.deg, math.atan, math.floor, math.ceil, math.sqrt, math.exp
local value, new, inf = G.rvalue, G.new, Mb.inf
local function fail(s) error({ s }, 0) end
local function on(v) return v ~= nil and v ~= "false" and v ~= "none" end
local function variable(m) return type(m.variable) == "string" and m.variable or "z" end
local function M(s) return "\\ensuremath{" .. s .. "}" end
local function bracket(s) return s:find("\\frac") and "\\left(" .. s .. "\\right)" or "(" .. s .. ")" end

------------------------------------------------------------------------
-- Terme
------------------------------------------------------------------------
local function read(src, C, V)
  local t, err = T.tree(src, C.names, V)
  if not t then fail(err) end
  return t
end
local function put(t, z)                                        -- z fuer die Variable einsetzen
  if t.op == "var" then return { op = "num", z = z } end
  if t.op == "num" then return t end
  local u = {}
  for k, v in pairs(t) do u[k] = v end
  if t.op == "pow" then u[1] = put(t[1], z)
  elseif t.op == "fun" then u[2] = put(t[2], z)
  else for i, e in ipairs(t) do u[i] = { e[1], put(e[2], z) } end end
  return u
end
local function calculate(t, z)                                  -- Zahl oder inf (Division durch 0) oder nil
  local ok, v = pcall(function() return T.treevalue(put(t, z)) end)
  if ok then return v end
  if type(v) ~= "table" then error(v, 0) end
  return v[1] == "Division durch 0" and inf or nil
end
-- Quotient zweier Polynome, gekuerzt: a z + b durch c z + d, sonst nil
local function trim(P) while #P > 0 and G.iszero(P[#P]) do P[#P] = nil end return P end
local function padd(P, Q, s)
  local S = {}
  for i = 1, max(#P, #Q) do S[i] = G.add(P[i] or new(0), s < 0 and G.neg(Q[i] or new(0)) or Q[i] or new(0)) end
  return trim(S)
end
local function pmul(P, Q)
  local S = {}
  for i = 1, #P + #Q - 1 do S[i] = new(0) end
  for i, a in ipairs(P) do for j, b in ipairs(Q) do S[i + j - 1] = G.add(S[i + j - 1], G.mul(a, b)) end end
  return trim(S)
end
local function pdiv(P, Q)                                       -- Quotient, Rest
  local r, q = {}, {}
  for i, a in ipairs(P) do r[i] = a end
  for i = #P - #Q + 1, 1, -1 do
    q[i] = G.div(r[i + #Q - 1], Q[#Q])
    for j, b in ipairs(Q) do r[i + j - 1] = G.sub(r[i + j - 1], G.mul(q[i], b)) end
    r[i + #Q - 1] = nil
  end
  return q, trim(r)
end
local function rational(t)
  if t.op == "num" then return trim { t.z }, { new(1) } end
  if t.op == "var" then return { new(0), new(1) }, { new(1) } end
  if t.op == "fun" then return nil end
  if t.op == "pow" then
    local p, q = rational(t[1])
    if not p or abs(t[2]) > 8 then return nil end
    local a, b = { new(1) }, { new(1) }
    for _ = 1, abs(t[2]) do a, b = pmul(a, p), pmul(b, q) end
    if t[2] < 0 then if #a == 0 then return nil end return b, a end
    return a, b
  end
  local a, b
  for _, e in ipairs(t) do
    local p, q = rational(e[2])
    if not p then return nil end
    if t.op == "sum" then
      if not a then a, b = {}, { new(1) } end
      a, b = padd(pmul(a, q), pmul(p, b), e[1]), pmul(b, q)
    else
      if e[1] then p, q = q, p end
      if #q == 0 then return nil end
      if a then a, b = pmul(a, p), pmul(b, q) else a, b = p, q end
    end
  end
  return a, b
end
local function homographic(t)
  local p, q = rational(t)
  if not p then return nil end
  if #p > 2 or #q > 2 then                                      -- kuerzen
    local u, v = p, q
    while #v > 0 do local _, r = pdiv(u, v) u, v = v, r end
    p, q = pdiv(p, u), (pdiv(q, u))
  end
  if #p > 2 or #q > 2 then return nil end
  local m = Mb.new(p[2] or new(0), p[1] or new(0), q[2] or new(0), q[1] or new(0))
  return m
end

------------------------------------------------------------------------
-- Ableitung nach der Variablen, gleich vereinfacht; nil = 0
------------------------------------------------------------------------
local function num(x) return { op = "num", z = new(x) } end
local function plain(t) return t.op == "num" and not t.z.name end
local function isone(t) return plain(t) and G.iszero(G.sub(t.z, new(1))) end
local function sum(L)                                           -- { {vorzeichen, term}, .. }
  local S, const = { op = "sum" }, nil
  for _, e in ipairs(L) do
    if e[2] then
      if e[2].op == "sum" then for _, k in ipairs(e[2]) do S[#S + 1] = { e[1] * k[1], k[2] } end
      else S[#S + 1] = e end
    end
  end
  local L2 = { op = "sum" }
  for _, e in ipairs(S) do
    if plain(e[2]) then const = G.add(const or new(0), e[1] < 0 and G.neg(e[2].z) or e[2].z)
    else L2[#L2 + 1] = e end
  end
  if const and not G.iszero(const) then
    local x, y = G.xy(const)
    local neg = #L2 > 0 and (x < 0 and y == 0 or x == 0 and y < 0)
    L2[#L2 + 1] = { neg and -1 or 1, { op = "num", z = neg and G.neg(const) or const } }
  end
  if #L2 == 0 then return nil end
  return #L2 == 1 and L2[1][1] > 0 and L2[1][2] or L2
end
local function product(L)                                       -- { {geteilt, term}, .. }
  local up, down, c = {}, {}, new(1)
  local function take(d, t)
    if t.op == "prod" then for _, k in ipairs(t) do take(d ~= k[1], k[2]) end
    elseif t.op == "sum" and #t == 1 then c = G.neg(c) take(d, t[1][2])
    elseif plain(t) then c = d and G.div(c, t.z) or G.mul(c, t.z)
    else local list = d and down or up list[#list + 1] = t end
  end
  for _, e in ipairs(L) do if not e[2] then return nil end take(e[1], e[2]) end
  if G.iszero(c) then return nil end
  -- gleiche Grundzahlen: z * z^2 -> z^3
  local function gather(list)
    local out = {}
    for _, t in ipairs(list) do
      local b, n = t, 1
      if t.op == "pow" then b, n = t[1], t[2] end
      local key = b.op == "var" and "z" or nil
      local f
      for _, o in ipairs(out) do if key and o.key == key then f = o end end
      if f then f.n = f.n + n else out[#out + 1] = { b = b, n = n, key = key } end
    end
    local res = {}
    for _, o in ipairs(out) do if o.n ~= 0 then res[#res + 1] = o.n == 1 and o.b or { op = "pow", o.b, o.n } end end
    return res
  end
  local function split(list)                                     -- Exponent von z herausnehmen
    local rest, n = {}, 0
    for _, t in ipairs(gather(list)) do
      if t.op == "var" then n = n + 1 elseif t.op == "pow" and t[1].op == "var" then n = n + t[2] else rest[#rest + 1] = t end
    end
    return rest, n
  end
  local n1, n2
  up, n1 = split(up)
  down, n2 = split(down)
  if n1 ~= n2 then
    local n = abs(n1 - n2)
    table.insert(n1 > n2 and up or down, 1, n == 1 and { op = "var" } or { op = "pow", { op = "var" }, n })
  end
  local x, y = G.xy(c)
  local neg = x < 0 and y == 0 or x == 0 and y < 0
  if neg then c = G.neg(c) end
  local P = { op = "prod" }
  local q = #down > 0 and G.rexact(c.im) and G.riszero(c.im) and G.rational(c.re)
  if q and q.d > 1 then
    c = new(q.n)
    table.insert(down, 1, num(q.d))
  end
  local k = { op = "num", z = c }
  if not isone(k) or #up == 0 then P[1] = { false, k } end
  for _, t in ipairs(up) do P[#P + 1] = { false, t } end
  for _, t in ipairs(down) do P[#P + 1] = { true, t } end
  local r = #P == 1 and P[1][2] or P
  return neg and { op = "sum", { -1, r } } or r
end
local function power(t, n)
  if n == 0 then return num(1) elseif n == 1 then return t end
  if t.op == "pow" then return { op = "pow", t[1], t[2] * n } end
  return { op = "pow", t, n }
end
local function fun(f, t) return { op = "fun", f, t } end
local function diff(t)
  if t.op == "num" then return nil end
  if t.op == "var" then return num(1) end
  if t.op == "sum" then
    local L = {}
    for _, e in ipairs(t) do L[#L + 1] = { e[1], diff(e[2]) } end
    return sum(L)
  elseif t.op == "pow" then
    if t[2] == 0 then return nil end
    return product { { false, num(t[2]) }, { false, power(t[1], t[2] - 1) }, { false, diff(t[1]) } }
  elseif t.op == "prod" then
    local U, V = { op = "prod" }, { op = "prod" }
    for _, e in ipairs(t) do local P = e[1] and V or U P[#P + 1] = { false, e[2] } end
    local v = #V > 0 and product(V) or nil
    if v and T.hasvar(v) then
      local u = #U > 0 and product(U) or num(1)
      local du, dv = diff(u), diff(v)
      local top = sum { { 1, product { { false, du }, { false, v } } }, { -1, product { { false, u }, { false, dv } } } }
      -- Zaehler zusammenfassen, wenn er ein Polynom kleinen Grades ist
      local p, q = nil, nil
      if top then p, q = rational(top) end
      if p and #q == 1 and #p <= 4 then
        local L = {}
        for i = #p, 1, -1 do
          if not G.iszero(p[i]) then L[#L + 1] = { 1, product { { false, { op = "num", z = G.div(p[i], q[1]) } }, { false, i > 1 and power({ op = "var" }, i - 1) or num(1) } } } end
        end
        top = sum(L)
      end
      return product { { false, top }, { true, power(v, 2) } }
    end
    local L = {}
    for i, e in ipairs(U) do
      local P = { { false, diff(e[2]) } }
      if P[1][2] then
        for j, k in ipairs(U) do if j ~= i then P[#P + 1] = { false, k[2] } end end
        if v then P[#P + 1] = { true, v } end
        L[#L + 1] = { 1, product(P) }
      end
    end
    return sum(L)
  end
  local f, u = t[1], t[2]
  local d = diff(u)
  if f == "exp" then return product { { false, d }, { false, t } }
  elseif f == "log" then return product { { false, d }, { true, u } }
  elseif f == "sqrt" then return product { { false, d }, { true, num(2) }, { true, t } }
  elseif f == "sin" then return product { { false, d }, { false, fun("cos", u) } }
  elseif f == "cos" then return product { { false, num(-1) }, { false, d }, { false, fun("sin", u) } }
  elseif f == "sinh" then return product { { false, d }, { false, fun("cosh", u) } }
  elseif f == "cosh" then return product { { false, d }, { false, fun("sinh", u) } }
  elseif f == "tan" then return product { { false, d }, { true, power(fun("cos", u), 2) } }
  elseif f == "tanh" then return product { { false, d }, { true, power(fun("cosh", u), 2) } }
  elseif f == "power" then
    local c = T.K.trim(("%g/%g"):format(t.num, t.den))
    return product { { false, { op = "num", z = G.parse(c, {}) } }, { false, { op = "fun", "power", u, n = t.n - 1, num = t.num - t.den, den = t.den } }, { false, d } }
  end
  fail("der Term mit conj, re, im, abs oder arg ist nicht komplex differenzierbar")
end

------------------------------------------------------------------------
-- Zwei Ebenen nebeneinander
------------------------------------------------------------------------
local ownkeys = {}
for k in T.planekeys:gmatch("[^;]+") do ownkeys[k] = true end
-- Ebene mit Ausschnitt um pts; S.o wie ueblich, S.suffix fuer Koordinaten
local function window(m, dom, ran, pts, width, C, names)
  local q = {}
  for k, v in pairs(m) do if k == "ticks" or k == "im ticks" or k == "axes" or k == "unit circle" then q[k] = v end end
  q.domain, q.range = dom, ran
  q["axis names"] = names
  -- Groesse: hoechstens width breit und ein Viertel hoeher
  local x1, x2, y1, y2 = 0, 0, 0, 0
  for _, p in ipairs(pts) do x1, x2, y1, y2 = min(x1, p[1]), max(x2, p[1]), min(y1, p[2]), max(y2, p[2]) end
  local s = max(x2 - x1, y2 - y1)
  local st = B.nice(max(s, 1e-9), 5)
  local function ends(a, b, v)
    if v then local c, d = R.range(v) if c and c < d then return c, d end end
    return st * floor(a / st - 0.4), st * ceil(b / st + 0.4)
  end
  local a, b = ends(x1, x2, dom)
  local c, d = ends(y1, y2, ran)
  q.unit = ("%.6f"):format(min(width / (b - a), 1.25 * width / (d - c)))
  return q, { a, b, c, d }
end
local function begin(C, m, q, pts, shift)
  local o = C.o
  o.co, o.xy = nil, nil
  local i = #o.L + 1
  T.plane(C, q, pts)
  table.insert(o.L, i, ("\\begin{scope}[%s%s]"):format(C.V.vectors, shift and shift(C.V) or ""))
  table.insert(o.S, i, 1)
  return { C = C, m = m, place = m.placing, u = C.V.u }
end
local function finish(C) C.o:stage(1) C.o:emit("\\end{scope}") end
local function widthof(s)                                       -- Breite einer Formel, geschaetzt
  s = s:gsub("\\frac(%b{})(%b{})", function(a, b) return #a > #b and a or b end):gsub("\\left", ""):gsub("\\right", ""):gsub("\\%a+", "xx"):gsub("[{}%^_\\]", "")
  return 0.21 * #s
end
-- d: { f = Term, F = Funktion, pre = { window-Punkte }, dom =, ran =, left = function(S), right = function(S), image = Punkte, name = }
local function scene(cmd, C, m, d)
  m.placing = T.places(m)
  local V = variable(m)
  if C.q.scene then
    T.plane(C, {}, nil)
    for k in pairs(ownkeys) do if m[k] and k ~= "grid" and k ~= "grid step" and k ~= "angles" then warn("Option " .. k .. " gehoert zur Umgebung complexplane und wirkt hier nicht") end end
    d.right { C = C, m = m, place = m.placing, u = C.V.u }
    hide({ C = C, m = m }, 1)
    return
  end
  local width = type(m.width) == "string" and Pl.length(m.width) or d.width or 4.2
  local W = d.letter or "w"
  local function names(v) return ("$\\operatorname{Re}%s$,$\\operatorname{Im}%s$"):format(v, v) end
  local axes = m["axis names"]
  local q1 = window(m, d.dom, d.ran, d.pre, width, C, axes or names(T.nametex(V)))
  local q2 = window(m, m["image domain"], m["image range"], d.image, width, C, axes or names(W))
  local o = C.o
  local S1 = begin(C, m, q1, d.pre)
  local v1 = C.V
  d.left(S1)
  -- Pfeil zwischen den Ebenen
  o:stage(1)
  local s = m.formula
  if s == nil or s == "true" or s == true then s = W .. "=" .. T.treetex(d.f, C.st) s = "$" .. (d.name or s) .. "$" elseif s == "none" or s == "false" then s = nil else s = K.stripbraces(s) end
  local gap = m.gap and Pl.length(m.gap) or min(5, 1.5 + max(1.1, s and widthof(s) or 0))
  local xr, mid = v1.x2 * v1.u, (v1.y1 + v1.y2) / 2 * v1.u
  local up = 0.3 * (v1.y2 - v1.y1) * v1.u
  local A, Z = { xr + 0.6, mid + up }, { xr + gap - 0.3, mid + up }
  o:line("cplx map arrow", A, Z)
  if s then T.along(C, "cplx map label", A, Z, m.placing(s, "formula"), "above", 0.02, s) end
  if d.under then T.along(C, "cplx map label", A, Z, m.placing(d.under, "derivative"), "below", 0.05, d.under) end
  finish(C)
  local S2 = begin(C, m, q2, d.image, function(v)
    return (",shift={(%scm,%scm)}"):format(K.fmt(xr + gap - v.x1 * v.u, 4), K.fmt(mid - (v.y1 + v.y2) / 2 * v.u, 4))
  end)
  d.right(S2)
  finish(C)
  hide({ C = C, m = m }, 1)
end

------------------------------------------------------------------------
-- Kurven und Punkte in einer Ebene
------------------------------------------------------------------------
-- c: { P = function(t) -> x, y, a =, b =, n =, style = }
local function trace(S, c, F, style)
  local V = S.C.V
  local P = c.P
  local f = F and function(t) local x, y = P(t) if not x then return nil end return F(x, y) end or P
  local L = Cf.curve(f, c.a, c.b, { V.x1, V.x2, V.y1, V.y2 }, c.n)
  local whole = #L == 1 and L[1].closed
  for _, r in ipairs(L) do
    local Q = {}
    for i, p in ipairs(r) do Q[i] = at(S, p) end
    if r.closed then Q[#Q] = nil end
    local s = style
    if s:find("^cplx figure") and not whole then s = s:gsub("^cplx figure", "cplx curve") end
    S.C.o:poly(s, Q, r.closed)
  end
end
local function sample(c, F, L)                                  -- Punkte fuer den Ausschnitt
  for i = 0, 60 do
    local x, y = c.P(c.a + (c.b - c.a) * i / 60)
    if x then
      if F then x, y = F(x, y) end
      if x == x and y == y and abs(x) < 1e9 and abs(y) < 1e9 then L[#L + 1] = { x, y } end
    end
  end
end
local function inside(V, p) return p[1] > V.x1 - 1e-9 and p[1] < V.x2 + 1e-9 and p[2] > V.y1 - 1e-9 and p[2] < V.y2 + 1e-9 end
local function dots(S, Z, k, around, style)
  local P = {}
  for i, z in ipairs(around or Z) do P[i] = pt(z) end
  local c = #P > 0 and X.middle(P)
  for i, z in ipairs(Z) do
    local p = pt(z)
    if inside(S.C.V, p) then
      local n = z.vertex or z.name
      S.C.o:node((style or "cplx point,cplx series " .. k), at(S, p), "")
      S.C.o:coordinate(S.C.name .. "-" .. (n or i), at(S, p))
      local v = S.m.label
      if v == nil then v = n and true or "none" end
      local s, ok = T.form(z, S.C.st, S.m.form)
      local t = T.caption(v, z.tex or n and T.nametex(n), s, ok)
      if t then
        local dx, dy = p[1] - c[1], p[2] - c[2]
        local w = z.side or abs(dx) + abs(dy) < 1e-9 and 45 or deg(atan(dy, dx))
        T.placed(S.C, "cplx label" .. (k and ",cplx series " .. k or "") .. ",cplx map text", at(S, p), S.place(t, n, tostring(i)), w, 0.12, t)
      end
    end
  end
end
-- Bildpunkte mit Strich am Namen; Punkte ohne Bild fehlen
local function images(Z, t)
  local W = {}
  for _, z in ipairs(Z) do
    local w = calculate(t, z)
    if w and w ~= inf then
      w = new(w.re, w.im)
      w.dec = z.dec
      w.vertex = z.vertex and z.vertex .. "'"
      W[#W + 1] = w
    end
  end
  return W
end
-- Gitterlinien der z-Ebene im Fenster w
local function gridlines(m, cmd, default)
  local kind = m.grid
  if kind == nil then kind = default end
  if kind == true or kind == "true" then kind = "cartesian" end
  local L = {}
  if kind == "none" or kind == "false" then return L, m.domain, m.range end
  if kind == "polar" then
    local r = R.num(m.radius, 2)
    if r <= 0 then warn("\\" .. cmd .. ": radius muss positiv sein") r = 2 end
    local st, w = R.num(m["grid step"], B.nice(r / 4, 1)), R.num(m.angles, 30)
    if st <= 0 then st = r / 4 end
    if w <= 0 or w > 360 then w = 30 end
    for i = 1, floor(r / st + 1e-9) do
      local q = i * st
      L[#L + 1] = { series = 2, a = -math.pi + 1e-9, b = math.pi, P = function(t) return q * cos(t), q * sin(t) end }
    end
    for i = 0, ceil(360 / w - 1e-9) - 1 do
      local c, s = cos(rad(i * w)), sin(rad(i * w))
      if abs(s) < 1e-15 then s = 0 end
      if abs(c) < 1e-15 then c = 0 end
      L[#L + 1] = { series = 1, a = 0, b = r, P = function(t) return t * c, t * s end }
    end
    local d = ("%g:%g"):format(-r, r)
    return L, m.domain or d, m.range or m.domain and d or d
  end
  if kind ~= "cartesian" then warn("\\" .. cmd .. ": grid=" .. tostring(kind) .. " gibt es nicht: cartesian, polar oder none") end
  local dom, ran = m.domain or "-2:2", m.range or m.domain and not m.range and m.domain or "-2:2"
  local x1, x2 = R.range(dom)
  local y1, y2 = R.range(ran)
  if not x1 or x1 >= x2 then dom, x1, x2 = "-2:2", -2, 2 end
  if not y1 or y1 >= y2 then ran, y1, y2 = "-2:2", -2, 2 end
  local st = R.num(m["grid step"], B.nice(max(x2 - x1, y2 - y1) / 8, 1))
  if st <= 0 or max(x2 - x1, y2 - y1) / st > 200 then st = B.nice((x2 - x1) / 8, 1) end
  for i = ceil(x1 / st - 1e-9), floor(x2 / st + 1e-9) do
    local x = i * st
    L[#L + 1] = { series = 1, a = y1, b = y2, P = function(t) return x, t end }
  end
  for i = ceil(y1 / st - 1e-9), floor(y2 / st + 1e-9) do
    local y = i * st
    L[#L + 1] = { series = 2, a = x1, b = x2, P = function(t) return t, y end }
  end
  return L, dom, ran
end
-- "A=1, B=2+i, C=2i, |z-1|=1": Vieleck und Kurven
local function parsefigure(cmd, src, C, m)
  local P, L = {}, {}
  for _, s in ipairs(K.splittop(K.stripbraces(src))) do
    s = K.trim(s)
    if s:find("|") or s:find("%f[%a][RrIi][em]%f[%A]") or s:find("%f[%a]arg%f[%A]") or s:find("%f[%a]abs%f[%A]") then
      local e = X.conditions(s, C, m)
      local k = e[1][1]
      if k.rel ~= "=" or not k.shape or not ({ circle = 1, line = 1, ray = 1 })[k.shape.kind] then fail("'" .. s .. "' ist weder Kreis noch Gerade noch Strahl") end
      L[#L + 1] = k.shape
    elseif s ~= "" then P[#P + 1] = s end
  end
  local Z = #P > 0 and X.figure(table.concat(P, ","), C) or nil
  if #P > 0 and not Z then fail("Figur nicht lesbar") end
  return Z, L
end
local function polycurve(Z)
  local P = {}
  for i, z in ipairs(Z) do P[i] = pt(z) end
  local n = #P > 2 and #P or #P - 1
  return { a = 0, b = n, n = 10 * n, P = function(t)
    local i = min(floor(t), n - 1)
    local u, p, q = t - i, P[i + 1], P[(i + 1) % #P + 1]
    return p[1] + u * (q[1] - p[1]), p[2] + u * (q[2] - p[2])
  end }
end
local function shapecurve(s, V)                                 -- Kreis, Gerade oder Strahl im Fenster V
  if s.kind == "circle" then
    local c, r = pt(s.c), value(s.r)
    return { a = -math.pi, b = math.pi, P = function(t) return c[1] + r * cos(t), c[2] + r * sin(t) end }
  end
  local p, w, lo
  if s.kind == "ray" then
    p, w = pt(s.a), rad(value(s.w))
    lo = 1e-9
  else
    local a, b, d = value(s.p), value(s.q), value(s.d)
    local n = a * a + b * b
    p, w = { a * d / n, b * d / n }, atan(a, -b)
  end
  -- ganz bis unendlich: t = tan
  local size = max(V.x2 - V.x1, V.y2 - V.y1)
  local c, q = cos(w), sin(w)
  if abs(c) < 1e-15 then c = 0 end
  if abs(q) < 1e-15 then q = 0 end
  return { a = lo or -math.pi / 2 + 1e-7, b = math.pi / 2 - 1e-7, n = 96, P = function(t)
    local r = size / 2 * math.tan(t)
    return p[1] + r * c, p[2] + r * q
  end }
end

------------------------------------------------------------------------
-- \cplxMap, \cplxMapFigure und der gemeinsame Teil von \cplxMoebius
------------------------------------------------------------------------
local base = T.planekeys .. ";variable;label;form;blank;pos;dist;formula;gap;image domain;image range"
-- extra: { marks1 =, marks2 = } weitere Punkte { z, stil }
local function map(cmd, C, m, t, figure, default, extra)
  local F = X.compile(t)
  local Z, shapes
  if figure then Z, shapes = parsefigure(cmd, figure, C, m) end
  local dots1 = type(m.points) == "string" and X.figure(m.points, C, "ABCDEFGH") or extra and extra.points or {}
  local W0 = images(dots1, t)
  local ZW = Z and images(Z, t)
  local lines, dom, ran = gridlines(m, cmd, default)
  local pre, img = {}, {}
  if figure and not (#lines > 0) then
    dom, ran = m.domain, m.range
    for _, z in ipairs(Z or {}) do pre[#pre + 1] = pt(z) end
    for _, s in ipairs(shapes) do
      if s.kind == "circle" then local p, r = pt(s.c), value(s.r) pre[#pre + 1], pre[#pre + 2] = { p[1] - r, p[2] - r }, { p[1] + r, p[2] + r }
      elseif s.kind == "line" then
        local a, b, d = value(s.p), value(s.q), value(s.d)
        pre[#pre + 1] = { a * d / (a * a + b * b), b * d / (a * a + b * b) }
      else pre[#pre + 1] = pt(s.a) end
    end
    local far = 1
    for _, p in ipairs(pre) do far = max(far, abs(p[1]), abs(p[2])) end
    for _, s in ipairs(shapes) do if s.kind ~= "circle" then pre[#pre + 1], pre[#pre + 2] = { -far, -far }, { far, far } break end end
  end
  for _, z in ipairs(dots1) do pre[#pre + 1] = pt(z) end
  -- Ausschnitt des Bildes
  local far = { x1 = -3, x2 = 3, y1 = -3, y2 = 3 }
  local curves = {}
  if Z and #Z > 1 then curves[1] = polycurve(Z) curves[1].series = 1 curves[1].figure = true end
  for i, s in ipairs(shapes or {}) do local c = shapecurve(s, far) c.series = (#curves > 0 and curves[1].figure and i or i - 1) % 6 + 1 c.shape = s curves[#curves + 1] = c end
  for _, c in ipairs(lines) do sample(c, F, img) end
  for _, c in ipairs(curves) do sample(c, F, img) end
  local x1, x2, y1, y2 = -1, 1, -1, 1
  if #img > 0 then x1, x2, y1, y2 = Cf.window(img) end
  local size = max(x2 - x1, y2 - y1)
  local image = { { x1, y1 }, { x2, y2 } }
  for _, L in ipairs { W0, ZW or {}, extra and extra.images or {} } do
    for _, w in ipairs(L) do local p = pt(w) if abs(p[1]) + abs(p[2]) < 6 * size + 1 then image[#image + 1] = p end end
  end
  scene(cmd, C, m, { f = t, dom = dom, ran = ran, pre = pre, image = image, name = extra and extra.name,
    left = function(S)
      C.o:stage(1)
      T.clip(C, function()
        for _, c in ipairs(lines) do trace(S, c, nil, "cplx map line,cplx series " .. c.series) end
        for _, c in ipairs(curves) do
          if c.figure then trace(S, c, nil, "cplx figure,cplx series 1")
          else trace(S, shapecurve(c.shape, C.V), nil, "cplx curve,cplx series " .. c.series) end
        end
      end)
      if Z then dots(S, Z, 1) end
      if #dots1 > 0 then dots(S, dots1, 3, { new(0) }) end
      if extra and extra.left then extra.left(S) end
    end,
    right = function(S)
      C.o:stage(2)
      T.clip(C, function()
        C.o:stage(2)
        for _, c in ipairs(lines) do trace(S, c, F, "cplx map line,cplx series " .. c.series) end
        C.o:stage(3)
        for _, c in ipairs(curves) do trace(S, c, F, (c.figure and "cplx figure" or "cplx curve") .. ",cplx series " .. c.series) end
      end)
      C.o:stage(3)
      if ZW then dots(S, ZW, 1) end
      if #W0 > 0 then dots(S, W0, 3, { new(0) }) end
      if extra and extra.right then extra.right(S) end
    end })
end
T.known.cplxMap = base .. ";points;radius"
T.cmd.cplxMap = function(_, m, C, a)
  if not X.guarded("cplxMap", function() map("cplxMap", C, m, read(a[1], C, variable(m)), nil, "cartesian") return true end) then
    if not C.V then T.plane(C, {}) end
  end
end
T.known.cplxMapFigure = base .. ";points;radius"
T.cmd.cplxMapFigure = function(_, m, C, a)
  if not X.guarded("cplxMapFigure", function() map("cplxMapFigure", C, m, read(a[1], C, variable(m)), a[2], "none") return true end) then
    if not C.V then T.plane(C, {}) end
  end
end

------------------------------------------------------------------------
-- \cplxMapTable
------------------------------------------------------------------------
local function numbers(src, C)                                  -- auch inf
  local L = {}
  for _, s in ipairs(K.splittop(K.stripbraces(src))) do
    s = K.trim(s)
    if s == "inf" or s == "infinity" or s == "\\infty" or s == "∞" then L[#L + 1] = inf
    elseif s ~= "" then
      local z = T.number(s, C.names)
      if not z then return nil end
      L[#L + 1] = z
    end
  end
  return L
end
local function ztex(z, st)
  if z == inf then return "\\infty", true end
  if z == nil then return "\\text{--}", true end
  return G.tex(z, st)
end
T.textknown.cplxMapTable = "variable;points;blank;gaps;seed"
T.texts.cplxMapTable = function(a, m, C)
  local V = variable(m)
  local t = X.guarded("cplxMapTable", function() return read(a[1], C, V) end)
  if not t then return "?" end
  local h = homographic(t)
  local L = numbers(type(m.points) == "string" and m.points or h and "0,1,-1,i,-i,inf" or "0,1,-1,i,-i,1+i", C)
  if not L then return "?" end
  if h and type(m.points) ~= "string" and not G.iszero(h.c) then  -- auch die Polstelle
    local p, seen = G.neg(G.div(h.d, h.c)), false
    for _, z in ipairs(L) do seen = seen or z ~= inf and G.iszero(G.sub(z, p)) end
    if not seen then table.insert(L, #L, p) end
  end
  local S = T.gapset(m, #L)
  local top, low = T.nametex(V), "w"
  for i, z in ipairs(L) do
    local w
    if h then w = Mb.apply(h, z) elseif z ~= inf then w = calculate(t, z) end
    if z == inf and not h then warn("\\cplxMapTable: den Wert bei inf gibt es nur fuer Moebius-Abbildungen") end
    if w and w ~= inf and z ~= inf then w.dec = z.dec end
    local s, ok = ztex(w, C.st)
    if not ok then s = "\\approx " .. s end
    top = top .. "&\\displaystyle " .. ztex(z, C.st)
    low = low .. "&" .. (S[i] and "\\cplxgap{$\\displaystyle " .. s .. "$}" or "\\displaystyle " .. s)
  end
  return "\\ensuremath{\\renewcommand\\arraystretch{1.6}\\begin{array}{c|*{" .. #L .. "}{c}}" .. top .. "\\\\\\hline " .. low .. "\\end{array}}"
end

------------------------------------------------------------------------
-- Winkeltreue
------------------------------------------------------------------------
local function number(s, C, what)
  local z = T.number(s, C.names)
  if not z then fail(what .. " ist keine Zahl") end
  return z
end
T.known.cplxConformal = T.planekeys .. ";variable;label;form;blank;pos;dist;formula;gap;image domain;image range;directions;size;patch"
T.cmd.cplxConformal = function(_, m, C, a)
  local ok = X.guarded("cplxConformal", function()
    local V = variable(m)
    local t = read(a[1], C, V)
    local z0 = number(a[2], C, "der Punkt")
    local w0 = calculate(t, z0)
    if not w0 or w0 == inf then fail("in diesem Punkt gibt es keinen Funktionswert") end
    local F = X.compile(t)
    local h = R.num(m.size, 0.5)
    if h <= 0 then fail("size muss positiv sein") end
    local D = {}
    for _, s in ipairs(K.splittop(K.stripbraces(tostring(m.directions or "0,60")))) do D[#D + 1] = R.num(s) end
    if #D ~= 2 then fail("directions: zwei Winkel wie {0,60} erwartet") end
    local p, q = pt(z0), pt(w0)
    local A, B2, c, d = Cf.derivative(F, p[1], p[2])
    local len = sqrt(A * A + B2 * B2) + sqrt(c * c + d * d)
    if len ~= len or len > 1e6 then fail("in diesem Punkt gibt es keine Ableitung") end
    local flat = len < 1e-4
    local lines = {}
    if K.bool(m.patch, true) then
      for i = -2, 2 do
        local e = i * h / 2
        lines[#lines + 1] = { series = 6, a = -h, b = h, n = 12, P = function(s) return p[1] + e, p[2] + s end }
        lines[#lines + 1] = { series = 6, a = -h, b = h, n = 12, P = function(s) return p[1] + s, p[2] + e end }
      end
    end
    local arms = {}
    for i, w in ipairs(D) do
      local u, v = cos(rad(w)), sin(rad(w))
      arms[i] = { series = 3 - i, w = w, c = { a = 0, b = 1.6 * h, n = 16, P = function(s) return p[1] + s * u, p[2] + s * v end } }
      -- Richtung des Bildes in z0
      local e = flat and 1e-3 * h or 1e-6 * max(1, abs(p[1]), abs(p[2]))
      local x, y = F(p[1] + e * u, p[2] + e * v)
      arms[i].v = deg(atan(y - q[2], x - q[1]))
      arms[i].len = flat and 1 or sqrt((x - q[1]) ^ 2 + (y - q[2]) ^ 2) / e
    end
    local pre, img = { p }, { q }
    for _, x in ipairs { -1, 1 } do for _, y in ipairs { -1, 1 } do pre[#pre + 1] = { p[1] + 1.6 * h * x, p[2] + 1.6 * h * y } end end
    for _, l in ipairs(lines) do sample(l, F, img) end
    for _, r in ipairs(arms) do sample(r.c, F, img) end
    local reach = 0
    for _, y in ipairs(img) do reach = max(reach, abs(y[1] - q[1]), abs(y[2] - q[2])) end
    for _, r in ipairs(arms) do
      r.arrow = flat and 0.8 * reach or 1.6 * h * r.len
      img[#img + 1] = { q[1] + r.arrow * cos(rad(r.v)), q[2] + r.arrow * sin(rad(r.v)) }
    end
    local function norm(w) w = w % 360 if w > 180 then w = w - 360 end return w end
    local function draw(S, k, stage, o_, dirs, lens)
      local o = C.o
      o:stage(stage)
      local O = at(S, o_)
      for i = 1, 2 do
        local r = lens[i]
        o:line("cplx pointer,cplx series " .. 3 - i, O, at(S, { o_[1] + r * cos(rad(dirs[i])), o_[2] + r * sin(rad(dirs[i])) }))
      end
      local turn = norm(dirs[2] - dirs[1])
      local r = min(0.6, 0.55 * min(lens[1], lens[2]) * S.u)
      if abs(turn) > 0.5 then
        o:param("cplx angle,cplx series 3", function(s) return O[1] + r * cos(s), O[2] + r * sin(s) end, function(s) return -r * sin(s), r * cos(s) end,
          rad(dirs[1]), rad(dirs[1] + turn), max(2, ceil(abs(turn) / 45)))
        local x = turn
        if abs(x - floor(x + 0.5)) < 1e-3 then x = floor(x + 0.5) end
        local s, good = G.angletex(math.type(x) == "integer" and G.real(abs(x)) or { x = abs(x) }, C.st)
        if x < 0 then s = "-" .. s end
        local t_ = T.caption(m.label == "none" and "none" or "value", nil, s, good)
        local g = dirs[1] + turn / 2
        if t_ then T.placed(C, "cplx label,cplx series 3,cplx map text", { O[1] + r * cos(rad(g)), O[2] + r * sin(rad(g)) }, S.place(t_, k == 1 and "angle" or "angle'"), g, 0.06, t_) end
      end
      local z = k == 1 and z0 or w0
      o:node("cplx point", O, "")
      o:coordinate(C.name .. "-" .. (k == 1 and "z" or "w"), O)
      local s, good = T.form(z, C.st, m.form)
      local n = k == 1 and (z0.name and T.nametex(z0.name) or T.nametex(V) .. "_0") or "w_0"
      local v = m.label
      if v == nil then v = true end
      local t_ = T.caption(v, n, s, good)
      if t_ then T.placed(C, "cplx label,cplx map text", O, S.place(t_, k == 1 and "z" or "w"), dirs[1] + turn / 2 + 180, 0.12, t_) end
    end
    -- Ableitung unter dem Pfeil
    local under
    local okd, e = pcall(diff, t)
    if okd then
      local v = e and calculate(e, z0) or new(0)
      if v and v ~= inf then
        v.dec = z0.dec
        local s, good = G.tex(v, C.st)
        under = "$f'(" .. (z0.name and T.nametex(z0.name) or T.nametex(V) .. "_0") .. ")" .. T.eq(good) .. s .. "$"
      end
    elseif type(e) ~= "table" then error(e, 0) end
    if m.formula == "none" or m.label == "none" then under = nil end
    if under and not m.gap then m.gap = ("%.2f"):format(min(5, 1.4 + max(1.1, widthof(under), widthof("w=" .. T.treetex(t, C.st))))) end
    scene("cplxConformal", C, m, { f = t, dom = m.domain, ran = m.range, pre = pre, image = img, under = under, width = 3.8,
      left = function(S)
        C.o:stage(1)
        for _, l in ipairs(lines) do trace(S, l, nil, "cplx map line,cplx series 6") end
        draw(S, 1, 1, p, D, { 1.6 * h, 1.6 * h })
      end,
      right = function(S)
        C.o:stage(2)
        T.clip(C, function()
          C.o:stage(2)
          for _, l in ipairs(lines) do trace(S, l, F, "cplx map line,cplx series 6") end
          for _, r in ipairs(arms) do trace(S, r.c, F, "cplx auxiliary curve,cplx series " .. r.series) end
        end)
        draw(S, 2, 3, q, { arms[1].v, arms[2].v }, { arms[1].arrow, arms[2].arrow })
      end })
    return true
  end)
  if not ok and not C.V then T.plane(C, {}) end
end

T.textknown.cplxDerivative = "variable;blank;gaps;seed;step;highlight"
T.texts.cplxDerivative = function(a, m, C)
  local V = variable(m)
  local st = C.st
  st.var = T.nametex(V)
  local L, count = {}, 0
  local function gap(s) count = count + 1 return { count, s } end
  local ok = X.guarded("cplxDerivative", function()
    local t = read(a[1], C, V)
    local d = diff(t) or num(0)
    local v = T.nametex(V)
    L[1] = { "f(" .. v .. ")", "=" .. (T.treetex(t, st)) }
    L[2] = { "f'(" .. v .. ")", "=", gap((T.treetex(d, st))) }
    if K.trim(a[2]) == "" then return true end
    local z0 = number(a[2], C, "der Punkt")
    local w = calculate(d, z0)
    if not w or w == inf then fail("in diesem Punkt gibt es keine Ableitung") end
    w = new(w.re, w.im)
    w.dec = z0.dec
    local s, good = G.tex(w, st)
    local f = "f'" .. bracket(z0.name and T.nametex(z0.name) or (G.tex(z0, st)))
    L[3] = { f, T.eq(good), gap(s) }
    if G.iszero(w) then                                         -- kritischer Punkt: erste Ableitung, die nicht verschwindet
      local n, e = 1, d
      repeat
        e = diff(e)
        n = n + 1
        local x = e and calculate(e, z0)
      until not e or n > 8 or x and x ~= inf and not G.iszero(x)
      local words = e and n <= 8 and T.say(C, "nicht winkeltreu: Winkel werden mit $" .. n .. "$ multipliziert", "not conformal: angles are multiplied by $" .. n .. "$")
        or T.say(C, "nicht winkeltreu", "not conformal")
      L[4] = { "", "\\Rightarrow\\quad ", gap("\\text{" .. words .. "}") }
      return true
    end
    local r, g = G.polar(w)
    g = G.angle(g, st.positive)
    local rs, e1 = G.rtex(r, st, w.dec)
    local gs, e2 = G.angletex(g, st)
    L[4] = { "\\left|" .. f .. "\\right|", T.eq(e1), gap(rs) }
    L[5] = { "\\arg " .. f, T.eq(e2), gap(gs) }
    L[6] = { "", "\\Rightarrow\\quad ", gap("\\text{" .. T.say(C, "winkeltreu: streckt mit $", "conformal: scales by $") .. rs .. T.say(C, "$, dreht um $", "$, rotates by $") .. gs .. "$}") }
    return true
  end)
  st.var = nil
  if not ok then return "?" end
  return T.lines(m, L, count)
end

------------------------------------------------------------------------
-- Moebius-Abbildungen
------------------------------------------------------------------------
-- Term oder "0->1, i->i, inf->-1": Abbildung, Punkte, Bilder, Term
local function moebius(src, C, m)
  local V = variable(m)
  src = K.stripbraces(src):gsub("\\mapsto%f[%A]", "->"):gsub("\\to%f[%A]", "->")
  local Z, W, t
  if src:find("->", 1, true) then
    Z, W = {}, {}
    for _, s in ipairs(K.splittop(src)) do
      if K.trim(s) ~= "" then
        local a, b = s:match("^(.-)%->(.+)$")
        if not a then fail("drei Paare wie 0->1 erwartet") end
        a, b = numbers(a, C), numbers(b, C)
        if not a or not b or #a ~= 1 or #b ~= 1 then fail("Paar '" .. s .. "' ist nicht lesbar") end
        Z[#Z + 1], W[#W + 1] = a[1], b[1]
      end
    end
    if #Z ~= 3 then fail("genau drei Paare erwartet, nicht " .. #Z) end
    for _, L in ipairs { Z, W } do
      for i = 1, 3 do for j = i + 1, 3 do
        if L[i] == L[j] or L[i] ~= inf and L[j] ~= inf and G.iszero(G.sub(L[i], L[j])) then fail("die drei Punkte und ihre drei Bilder muessen verschieden sein") end
      end end
    end
    local h = Mb.through(Z, W)
    if not h then fail("dazu gibt es keine Moebius-Abbildung") end
    return h, Z, W
  end
  t = read(src, C, V)
  local h = homographic(t)
  if not h then fail("'" .. src .. "' hat nicht die Form (az+b)/(cz+d) mit ad-bc ungleich 0") end
  return h, nil, nil, t
end
local function lineterm(a, b)                                   -- a z + b als Baum
  local L = {}
  if not G.iszero(a) then L[1] = { 1, product { { false, { op = "num", z = a } }, { false, { op = "var" } } } } end
  if not G.iszero(b) or #L == 0 then L[#L + 1] = { 1, { op = "num", z = b } } end
  local S = sum(L) or num(0)
  local x, y = G.xy(b)
  if S.op == "sum" and #S == 2 and S[1][1] < 0 and S[2][1] > 0 and x > 0 and y == 0 then S[1], S[2] = S[2], S[1] end   -- 1 - z
  return S
end
local function term(h)
  local x, y = G.xy(h.a)
  if x < 0 and y == 0 and not G.iszero(h.c) then h = { a = G.neg(h.a), b = G.neg(h.b), c = G.neg(h.c), d = G.neg(h.d) } end
  local up = lineterm(h.a, h.b)
  if G.iszero(h.c) and G.iszero(G.sub(h.d, new(1))) then return up end
  return { op = "prod", { false, up }, { true, lineterm(h.c, h.d) } }
end
-- Fixpunkte: { z, .. }; unendlich, wenn c = 0
local function fixpoints(h, st)
  local D = G.sub(h.d, h.a)
  if G.iszero(h.c) then
    if G.iszero(D) then return { inf } end
    return { G.div(h.b, D), inf }
  end
  local L = {}
  for _, q in ipairs(T.solve({ G.neg(h.b), D, h.c }, st)) do L[#L + 1] = q.z end
  return L
end
local kinds = {
  identity = { "Identität: alle Punkte bleiben fest", "identity: all points are fixed" },
  parabolic = { "parabolisch: ein Fixpunkt", "parabolic: one fixed point" },
  elliptic = { "elliptisch: dreht um die Fixpunkte", "elliptic: rotates about the fixed points" },
  hyperbolic = { "hyperbolisch: strömt von einem Fixpunkt zum anderen", "hyperbolic: flows from one fixed point to the other" },
  loxodromic = { "loxodromisch: läuft spiralförmig zum anziehenden Fixpunkt", "loxodromic: spirals towards the attracting fixed point" },
}
T.known.cplxMoebius = base .. ";points;radius;method;fixed points;poles;orbit;iterations"
T.cmd.cplxMoebius = function(_, m, C, a)
  local ok = X.guarded("cplxMoebius", function()
    local h, Z, W, t = moebius(a[1], C, m)
    local method = E.choice(m, "cplxMoebius", "map", "map", "flow")
    local tree = term(h)
    local F = X.compile(tree)
    local V = T.nametex(variable(m))
    local kind = Mb.kind(h)
    local fix = kind ~= "identity" and fixpoints(h, C.st) or {}
    local function marks(S, stage)
      C.o:stage(stage)
      if not K.bool(m["fixed points"], true) then return end
      local n = 0
      for _, z in ipairs(fix) do
        if z ~= inf then
          n = n + 1
          local p = pt(z)
          if inside(C.V, p) then
            local q = at(S, p)
            C.o:node("cplx fixed point", q, "")
            C.o:coordinate(C.name .. "-fixed" .. n, q)
            local s, good = G.tex(z, C.st)
            local s_ = T.caption(m.label == nil and true or m.label, "f_{" .. n .. "}", s, good)
            if s_ then T.placed(C, "cplx label,cplx map text", q, S.place(s_, "fixed" .. n), "right", 0.1, s_) end
          end
        end
      end
    end
    if method == "flow" then
      if kind == "identity" then fail("die Identitaet hat keine Fixpunkte, die sie auszeichnen") end
      local P = {}
      for _, z in ipairs(fix) do P[#P + 1] = z ~= inf and pt(z) or false end
      local pts = { { 0, 0 } }
      local x1, x2, y1, y2 = math.huge, -math.huge, math.huge, -math.huge
      for _, p in ipairs(P) do if p then x1, x2, y1, y2 = min(x1, p[1]), max(x2, p[1]), min(y1, p[2]), max(y2, p[2]) end end
      if x1 > x2 then x1, x2, y1, y2 = 0, 0, 0, 0 end
      local pad = max(1.5, 0.8 * max(x2 - x1, y2 - y1))
      pts[#pts + 1], pts[#pts + 2] = { x1 - pad, y1 - pad }, { x2 + pad, y2 + pad }
      local orbit = {}
      if m.orbit then
        local z = pt(number(m.orbit, C, "orbit"))
        for i = 0, max(1, min(60, floor(R.num(m.iterations, 6)))) do
          if i > 0 then local x, y = F(z[1], z[2]) z = { x, y } end
          if abs(z[1]) + abs(z[2]) > 1e6 then break end
          orbit[#orbit + 1] = z
        end
      end
      for _, k in ipairs { "grid", "grid step", "angles" } do if m[k] then warn("\\cplxMoebius: " .. k .. " wirkt nicht bei method=flow") m[k] = nil end end
      m.placing = T.places(m)
      T.plane(C, m, pts)
      local S = { C = C, m = m, place = m.placing, u = C.V.u }
      local size = max(C.V.x2 - C.V.x1, C.V.y2 - C.V.y1)
      local L = {}
      if kind == "parabolic" then
        local p = P[1]
        -- Verschiebung in der Koordinate 1/(z-p), bei unendlich in z selbst
        local bx, by
        if p then
          local x, y = p[1] + 0.37 * size, p[2] + 0.21 * size
          local u, v = F(x, y)
          local n1, n2 = (u - p[1]) ^ 2 + (v - p[2]) ^ 2, (x - p[1]) ^ 2 + (y - p[2]) ^ 2
          bx, by = (u - p[1]) / n1 - (x - p[1]) / n2, -(v - p[2]) / n1 + (y - p[2]) / n2
        else bx, by = F(0, 0) end
        local n = sqrt(bx * bx + by * by)
        bx, by = bx / n, by / n
        local st = p and 1.6 / size or size / 12
        for s = 1, 2 do
          local ex, ey = bx, by
          if s == 2 then ex, ey = -by, bx end
          for k = -7, 7 do
            L[#L + 1] = { series = s, a = -math.pi / 2 + 1e-7, b = math.pi / 2 - 1e-7, n = 96, P = function(w)
              local r = (p and st or size) * math.tan(w)
              local x, y = r * ex - k * st * ey, r * ey + k * st * ex
              if not p then return x, y end
              local q = x * x + y * y
              if q < 1e-18 then return nil end
              return p[1] + x / q, p[2] - y / q
            end }
          end
        end
      else
        local p, q = P[1], P[2]
        if not p then p, q = q, p end
        local function back(u, v)                               -- w = (z-p)/(z-q) nach z
          if not q then return p[1] + u, p[2] + v end
          -- (p - q w)/(1 - w)
          local a1, b1 = p[1] - (q[1] * u - q[2] * v), p[2] - (q[1] * v + q[2] * u)
          local c1, d1 = 1 - u, -v
          local n = c1 * c1 + d1 * d1
          if n < 1e-18 then return nil end
          return (a1 * c1 + b1 * d1) / n, (b1 * c1 - a1 * d1) / n
        end
        for k = 0, 11 do
          local c, s = cos(rad(30 * k)), sin(rad(30 * k))
          L[#L + 1] = { series = 1, a = -9, b = 9, n = 72, P = function(w) return back(exp(w) * c, exp(w) * s) end }
        end
        for k = -5, 5 do
          local r = exp(0.5 * k)
          L[#L + 1] = { series = 2, a = -math.pi, b = math.pi, P = function(w) return back(r * cos(w), r * sin(w)) end }
        end
      end
      C.o:stage(1)
      T.clip(C, function() for _, c in ipairs(L) do trace(S, c, nil, "cplx map line,cplx series " .. c.series) end end)
      marks(S, 2)
      if #orbit > 1 then
        C.o:stage(3)
        T.clip(C, function()
          C.o:stage(3)
          for i = 2, #orbit do
            local p, q = orbit[i - 1], orbit[i]
            if (inside(C.V, p) or inside(C.V, q)) and abs(p[1] - q[1]) + abs(p[2] - q[2]) < 2 * size then C.o:line("cplx orbit", at(S, p), at(S, q)) end
          end
        end)
        for i, p in ipairs(orbit) do
          if inside(C.V, p) then
            C.o:node("cplx point,cplx series 3", at(S, p), "")
            C.o:coordinate(C.name .. "-orbit" .. i - 1, at(S, p))
          end
        end
      end
      return true
    end
    if m.orbit then warn("\\cplxMoebius: orbit gibt es nur bei method=flow") end
    local extra = { images = {}, left = function(S)
        marks(S, 1)
        if K.bool(m.poles, false) and not G.iszero(h.c) then
          local p = pt(G.neg(G.div(h.d, h.c)))
          if inside(C.V, p) then
            C.o:node("cplx pole", at(S, p), "")
            if m.label ~= "none" then T.placed(C, "cplx label,cplx map text", at(S, p), S.place("$" .. V .. "_\\infty$", "pole"), "below right", 0.1, "$" .. V .. "_\\infty$") end
          end
        end
      end, right = function(S)
        marks(S, 3)
        if K.bool(m.poles, false) and not G.iszero(h.c) then
          local p = pt(G.div(h.a, h.c))
          if inside(C.V, p) then
            C.o:node("cplx center", at(S, p), "")
            if m.label ~= "none" then T.placed(C, "cplx label,cplx map text", at(S, p), S.place("$w_\\infty$", "infinity"), "below right", 0.1, "$w_\\infty$") end
          end
        end
      end }
    for _, z in ipairs(fix) do if z ~= inf then extra.images[#extra.images + 1] = z end end
    if Z then
      extra.points = {}
      for i, z in ipairs(Z) do if z ~= inf then local x = new(z.re, z.im) x.vertex, x.dec = "z" .. i, z.dec extra.points[#extra.points + 1] = x end end
    end
    if t then tree = t end
    map("cplxMoebius", C, m, tree, nil, "cartesian", extra)
    return true
  end)
  if not ok and not C.V then T.plane(C, {}) end
end

T.textknown.cplxMoebiusSteps = "variable;image;blank;gaps;seed;step;highlight"
T.texts.cplxMoebiusSteps = function(a, m, C)
  local st = C.st
  local V = T.nametex(variable(m))
  st.var = V
  local L, count = {}, 0
  local function gap(s) count = count + 1 return { count, s } end
  local function text(de, en) return "\\text{" .. T.say(C, de, en) .. "}" end
  local ok = X.guarded("cplxMoebiusSteps", function()
    local h, Z, W, t = moebius(a[1], C, m)
    local function minus(v, z) local s, r = T.numbertex(z, st) if G.iszero(z) then return v end if r < 2 then
        local n = T.numbertex(G.neg(z), st)
        if not n:find("^%-") and not n:gsub("%b{}", ""):find("[%+%-]") then return v .. "+" .. n end
        return v .. "-" .. bracket(s) end return v .. "-" .. s end
    local tr = T.treetex(term(h), st)
    if Z then
      local function cross(v, P)
        local up, down = {}, {}
        local function f(list, s) list[#list + 1] = s end
        local function d(x, y) return T.numbertex(G.sub(x, y), st) end
        local p, q, r = P[1], P[2], P[3]
        if p ~= inf then f(up, minus(v, p)) end
        if q ~= inf and r ~= inf then f(up, (d(q, r))) end
        if r ~= inf then f(down, minus(v, r)) end
        if q ~= inf and p ~= inf then f(down, (d(q, p))) end
        local function join(l)
          local out = {}
          for i, s in ipairs(l) do out[i] = #l > 1 and (s:sub(1, 1) == "-" or s:gsub("%b{}", ""):find("[%+%-]")) and bracket(s) or s end
          return #out > 0 and table.concat(out, "\\,") or "1"
        end
        return "\\frac{" .. join(up) .. "}{" .. join(down) .. "}"
      end
      for i = 1, 3 do L[i] = { V .. "_" .. i, "=" .. ztex(Z[i], st) .. "\\mapsto w_" .. i .. "=" .. ztex(W[i], st) } end
      L[4] = { cross("w", W), "=" .. cross(V, Z) }
      L[5] = { "w", "=", gap(tr) }
    else
      local s = T.treetex(t, st)
      L[1] = { "w", "=" .. s .. (s ~= tr and "=" .. tr or "") }
    end
    local d, good = G.tex(Mb.det(h), st)
    L[#L + 1] = { "ad-bc", T.eq(good), gap(d) }
    if G.iszero(h.c) then L[#L + 1] = { "\\infty", "\\mapsto ", gap("\\infty") }
    else
      L[#L + 1] = { "\\infty", "\\mapsto\\frac{a}{c}=", gap((G.tex(G.div(h.a, h.c), st))) }
      L[#L + 1] = { V .. "=-\\frac{d}{c}=", gap((G.tex(G.neg(G.div(h.d, h.c)), st))), "\\mapsto\\infty" }
      L[#L][1], L[#L][2] = V, L[#L][2]
      table.insert(L[#L], 2, "=-\\frac{d}{c}=")
    end
    local kind = Mb.kind(h)
    if kind ~= "identity" then
      local e = tr
      local fix = fixpoints(h, st)
      local names, all = {}, true
      for i, z in ipairs(fix) do local s, g = ztex(z, st) all = all and g names[i] = s end
      L[#L + 1] = { T.say(C, "\\text{Fixpunkte: }", "\\text{fixed points: }") .. V, "=" .. e }
      L[#L + 1] = { "", "\\Rightarrow\\quad " .. (#fix > 1 and V .. "_{1,2}" or V) .. T.eq(all), gap(table.concat(names, ",\\;")) }
      local x, g = G.tex(Mb.invariant(h), st)
      L[#L + 1] = { "\\frac{(a+d)^2}{ad-bc}", T.eq(g), gap(x) }
    end
    L[#L + 1] = { "", "\\Rightarrow\\quad ", gap(text(kinds[kind][1], kinds[kind][2])) }
    if type(m.image) == "string" then
      for _, s in ipairs(K.splittop(K.stripbraces(m.image))) do
        local e = X.conditions(s, C, m)
        local k = e[1][1]
        if k.rel ~= "=" or not ({ circle = 1, line = 1 })[k.shape.kind] then fail("image: '" .. s .. "' ist weder ein Kreis noch eine Gerade") end
        L[#L + 1] = { e[1].tex, "\\mapsto ", gap("\\text{" .. X.words(Mb.image(h, k.shape), C) .. "}") }
      end
    end
    return true
  end)
  st.var = nil
  if not ok then return "?" end
  return T.lines(m, L, count)
end

------------------------------------------------------------------------
-- Joukowski-Profil: Kreis durch 1 unter z + 1/z
------------------------------------------------------------------------
T.known.cplxJoukowski = base .. ";radius;circles;points"
T.cmd.cplxJoukowski = function(_, m, C, a)
  local ok = X.guarded("cplxJoukowski", function()
    local c = number(a[1], C, "der Mittelpunkt")
    local V = variable(m)
    local t = read(V .. "+1/" .. V, C, V)
    local F = X.compile(t)
    local p = pt(c)
    local through = m.radius == nil
    local r = through and sqrt((1 - p[1]) ^ 2 + p[2] ^ 2) or R.num(m.radius, 1)
    if r <= 0 then fail("radius muss positiv sein") end
    if r * r + 1e-9 < (1 + p[1]) ^ 2 + p[2] ^ 2 or r * r + 1e-9 < (1 - p[1]) ^ 2 + p[2] ^ 2 then
      warn("\\cplxJoukowski: 1 und -1 sollten im Kreis oder auf ihm liegen, sonst schneidet sich das Profil")
    end
    local start = atan(-p[2], 1 - p[1])                         -- beim Punkt 1 beginnen: die Hinterkante bleibt spitz
    local function ring(q, s) return { series = s, a = start, b = start + 2 * math.pi, n = 72, P = function(w) return p[1] + q * cos(w), p[2] + q * sin(w) end } end
    local n = max(0, min(12, floor(R.num(m.circles, 3))))
    local lines = {}
    for i = 1, n do lines[#lines + 1] = ring(r * (1 + 0.25 * i), 2) end
    local w = R.num(m.angles, 30)
    if w <= 0 then w = 30 end
    if n > 0 then
      for i = 0, ceil(360 / w - 1e-9) - 1 do
        local x, y = cos(rad(i * w)), sin(rad(i * w))
        lines[#lines + 1] = { series = 1, a = r, b = r * (1 + 0.25 * n), P = function(q) return p[1] + q * x, p[2] + q * y end }
      end
    end
    m.angles, m.grid, m["grid step"] = nil, nil, nil
    local dots1 = type(m.points) == "string" and X.figure(m.points, C, "ABCDEFGH") or {}
    local W0 = images(dots1, t)
    local R1 = r * (1 + 0.25 * n)
    local pre, img = { { p[1] - R1, p[2] - R1 }, { p[1] + R1, p[2] + R1 } }, {}
    for _, l in ipairs(lines) do sample(l, F, img) end
    sample(ring(r, 3), F, img)
    scene("cplxJoukowski", C, m, { f = t, dom = m.domain, ran = m.range, pre = pre, image = img,
      left = function(S)
        C.o:stage(1)
        T.clip(C, function()
          for _, l in ipairs(lines) do trace(S, l, nil, "cplx map line,cplx series " .. l.series) end
          trace(S, ring(r, 3), nil, "cplx airfoil,cplx series 3")
        end)
        c.vertex = "m"
        dots(S, { c }, 3, { new(0) })
        local one = new(1)
        one.vertex, one.tex, one.side = "one", "1", 45
        if through then dots(S, { one }, 6) end
        dots(S, dots1, 4, { new(0) })
      end,
      right = function(S)
        C.o:stage(2)
        T.clip(C, function()
          C.o:stage(2)
          for _, l in ipairs(lines) do trace(S, l, F, "cplx map line,cplx series " .. l.series) end
          C.o:stage(3)
          trace(S, ring(r, 3), F, "cplx airfoil,cplx series 3")
        end)
        C.o:stage(3)
        dots(S, W0, 4, { new(0) })
      end })
    return true
  end)
  if not ok and not C.V then T.plane(C, {}) end
end
T.maps = { read = read, rational = rational, pdiv = pdiv, calculate = calculate, scene = scene, trace = trace, sample = sample, dots = dots,
  shapecurve = shapecurve, parsefigure = parsefigure, polycurve = polycurve, inside = inside, base = base, variable = variable }
end
