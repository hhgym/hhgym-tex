-- hhgym-complex-analysis.lua -- Bibliothek analysis: Reihen, Wegintegrale, Residuen, Riemannsche Flaechen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Bilder: cplxEuler, cplxSeries (eine Ebene), cplxConvergence (Farbbild), cplxPathIntegral (zwei Ebenen),
--         cplxRiemannSurface (raeumlich)
-- Texte: cplxEulerTable, cplxTaylor, cplxResidues, cplxPathIntegralSteps
return function(T)
local K, B, R, G, Pl, warn = T.K, T.B, T.R, T.G, T.Pl, T.warn
local Cf, Dc, View, Se, I = require("hhgym-complex-calc-conformal"), require("hhgym-complex-calc-domaincolor"), require("hhgym-base-view"), require("hhgym-cas-laurent"), require("hhgym-cas-quadrature")
local Q = require("hhgym-cas-rational")
local X, S0, Co = T.geo, T.maps, T.colors
local abs, min, max, cos, sin, sqrt, rad, deg, floor, ceil, pi, atan, huge = math.abs, math.min, math.max, math.cos, math.sin, math.sqrt, math.rad, math.deg, math.floor, math.ceil, math.pi, math.atan, math.huge
local new = G.new
local function fail(s) error({ s }, 0) end
local at = T.parts.at
local function ring(o, style, c, r) o:param(style, function(t) return c[1] + r * cos(t), c[2] + r * sin(t) end, function(t) return -r * sin(t), r * cos(t) end, 0, 2 * pi, 12) end
local function hypot(x, y) return sqrt(x * x + y * y) end

-- Gleitkommazahl -> genauer Bruch, wenn sie einer ist
local function exactly(x)
  if abs(x) < 1e-9 then return G.real(0) end
  for d = 1, 12 do
    local n = floor(x * d + 0.5)
    if abs(x - n / d) < 1e-9 * max(1, abs(x)) then return G.real(Q.new(n, d)) end
  end
  return G.real(x + 0.0)
end
local function entry(x, y) local z = new(exactly(x), exactly(y)) return { x = x, y = y, z = z, exact = G.exact(z) } end
local function known(z) local x, y = G.xy(z) return { x = x, y = y, z = z, exact = G.exact(z) } end
-- Formel mit vorangestelltem = oder ungefaehr
local function tex(q, st) return Co.label(q, st) end
local function rel(q, st) local s, ok = tex(q, st) return T.eq(ok) .. s, ok end

------------------------------------------------------------------------
-- Reihen und Singularitaeten
------------------------------------------------------------------------
local function value(f, z, t)
  if f == "power" and G.exact(z) and t.den == 2 and t.num % 1 == 0 then return G.pow(G.pow(z, G.half), math.tointeger(t.num)) end
  local w = T.treevalue { op = "fun", f, { op = "num", z = z }, n = t and t.n }
  if G.exact(w) then return w end
  -- 0, 1, -1 und halbe Zahlen genau
  local function snap(r) local x = G.rvalue(r) local h = floor(2 * x + 0.5) return abs(2 * x - h) < 1e-13 and G.real(Q.new(h, 2)) or r end
  return new(snap(w.re), snap(w.im))
end
-- Reihe um a, die mindestens bis zum Exponenten k reicht; nil, art
local function series(t, a, k)
  local n = max(8, k + 4)
  for _ = 1, 4 do
    local ok, s = pcall(Se.of, t, a, n, value)
    if ok and s.p > k then return s end
    if not ok then
      if type(s) ~= "table" then error(s, 0) end
      if s[2] ~= "zero" then return nil, s[2], s[1] end
    end
    n = 2 * n + 4
  end
  return nil, "other", "Reihe nicht zu berechnen"
end
-- Residuum als Zahl: Integral ueber einen kleinen Kreis
local function numeric(F, x, y, r)
  local u, v, N = 0, 0, 256
  for i = 1, N do
    local c, s = cos(2 * pi * i / N) * r, sin(2 * pi * i / N) * r
    local a, b = F(x + c, y + s)
    u, v = u + a * c - b * s, v + a * s + b * c
  end
  return entry(u / N, v / N)
end
local function entire(t)                                        -- ueberall differenzierbar, am Aufbau erkannt
  if t.op == "num" or t.op == "var" then return true end
  if t.op == "pow" then return t[2] >= 0 and entire(t[1]) end
  if t.op == "fun" then return ({ exp = 1, sin = 1, cos = 1, sinh = 1, cosh = 1 })[t[1]] and entire(t[2]) or not T.hasvar(t) end
  for _, e in ipairs(t) do if t.op == "prod" and e[1] and T.hasvar(e[2]) or not entire(e[2]) then return false end end
  return true
end
-- nur durch Polynome geteilt: ausser deren Nullstellen gibt es keine Singularitaet
local function simple(t)
  if entire(t) or S0.rational(t) then return true end
  if t.op == "pow" then return (t[2] >= 0 or S0.rational(t[1]) ~= nil) and simple(t[1]) end
  if t.op == "fun" then return false end
  for _, e in ipairs(t) do if t.op == "prod" and e[1] and not S0.rational(e[2]) or not simple(e[2]) then return false end end
  return true
end
-- alle Singularitaeten im Fenster w (nil: ganze Ebene bei Quotienten von Polynomen):
-- { {x=, y=, z=, exact=, kind = "pole"|"essential"|"branch", m = Ordnung}, .. }
local function singular(t, F, st, w)
  if not Co.smooth(t) then fail("conj, re, im, abs und arg gehen hier nicht") end
  local L = {}
  local function put(q, kind)
    for i = #L, 1, -1 do
      if hypot(L[i].x - q.x, L[i].y - q.y) < 1e-5 then
        if kind == "pole" or L[i].kind == "branch" then return end
        table.remove(L, i)
      end
    end
    local e = q.exact and known(q.z) or entry(q.x, q.y)
    e.kind, e.m = kind, q.m and abs(q.m)
    L[#L + 1] = e
  end
  local function zeros(u) return entire(u) and u.op == "num" and {} or Co.zeros(u, X.compile(u), st, (w or not S0.rational(u)) and (w or { -8.03, 8.07, -8.05, 8.09 }) or nil) end
  local function walk(u)
    if not T.hasvar(u) or u.op == "var" or u.op == "num" then return end
    if u.op == "pow" then return walk(u[1]) end
    if u.op == "fun" then
      local g = u[2]
      if T.hasvar(g) then
        local branch = u[1] == "log" or u[1] == "sqrt" or u[1] == "power"
        for _, q in ipairs(zeros(g)) do if branch then put(q, "branch") elseif q.m < 0 then put(q, "essential") end end
        walk(g)
      end
      return
    end
    for _, e in ipairs(u) do walk(e[2]) end
  end
  walk(t)
  if not entire(t) then for _, q in ipairs(zeros(t)) do if q.m < 0 then put(q, "pole") end end end
  table.sort(L, function(a, b) if abs(a.x - b.x) > 1e-9 then return a.x < b.x end return a.y > b.y end)
  for i, q in ipairs(L) do q.name = "p" .. i end
  return L
end
local function residue(t, F, q, L)
  if q.kind == "branch" then return nil end
  if q.kind == "pole" and q.exact then
    local s = series(t, q.z, 0)
    if s then return known(s:at(-1)) end
  end
  local r = 1
  for _, p in ipairs(L) do if p ~= q then r = min(r, hypot(p.x - q.x, p.y - q.y)) end end
  return numeric(F, q.x, q.y, 0.45 * r)
end
-- Abstand zur naechsten Singularitaet: { r = Zahl, tex = , ok = , inf = }
local function radius(t, F, a, st)
  if entire(t) then return { r = huge, tex = "\\infty", ok = true, L = {} } end
  local x, y = G.xy(a)
  local L
  if S0.rational(t) then L = singular(t, F, st)
  else
    for _, h in ipairs { 5, 20 } do
      L = singular(t, F, st, { x - h - 0.013, x + h + 0.017, y - h - 0.019, y + h + 0.011 })
      local other
      for _, q in ipairs(L) do other = other or hypot(q.x - x, q.y - y) > 1e-7 end
      if other then break end
    end
  end
  local r, best = huge, nil
  for _, q in ipairs(L) do
    local d = hypot(q.x - x, q.y - y)
    if d > 1e-7 and d < r then r, best = d, q end
  end
  if not best then
    if simple(t) then return { r = huge, tex = "\\infty", ok = true, L = L } end
    fail("keine Singularitaet in der Naehe gefunden, der Konvergenzradius bleibt unbekannt")
  end
  local s, ok
  if best.exact and G.exact(a) then s, ok = G.rtex((G.polar(G.sub(best.z, a))), st)
  else local n, f, g = Co.nice(r, st) s, ok = f, g r = n end
  return { r = r, tex = s, ok = ok, L = L }
end
local function centre(m, C)
  if m.center == nil then return new(0) end
  local z = T.number(m.center, C.names)
  if not z then fail("center: Zahl erwartet") end
  return new(z.re, z.im)
end
local function minus(a, V, st)
  if G.iszero(a) then return V end
  return T.treetex({ op = "sum", { 1, { op = "var" } }, { -1, { op = "num", z = a } } }, st):gsub("^z", V)
end

------------------------------------------------------------------------
-- (1+z/n)^n
------------------------------------------------------------------------
local function counts(m, default)
  local L = {}
  for _, s in ipairs(K.splittop(K.stripbraces(m.n or default))) do
    local n = math.tointeger(tonumber(K.trim(s)))
    if n and n >= 1 and n <= 1000000 then L[#L + 1] = n else warn("n: ganze Zahlen von 1 bis 1000000 erwartet, nicht " .. s) end
  end
  return #L > 0 and L or { 4 }
end
local function exponent(src, C)
  local z = T.number(src, C.names)
  if not z then fail("Zahl wie i*pi erwartet") end
  local x, y = G.xy(z)
  local s = z.name and T.nametex(z.name) or (tex(G.exact(z) and known(z) or { x = x, y = y }, C.st))
  return x, y, s, z
end
local function powers(x, y, n, f)                               -- (1+z/n)^k, k = 0 .. n
  local a, b = 1 + x / n, y / n
  local u, v = 1, 0
  f(0, u, v)
  for k = 1, n do u, v = u * a - v * b, u * b + v * a f(k, u, v) end
  return u, v
end
local colors = { 1, 2, 3, 4, 5, 6 }
T.known.cplxEuler = T.planekeys .. ";n;label;labels;circle;blank;pos;dist"
T.cmd.cplxEuler = function(_, m, C, a)
  local ok = X.guarded("cplxEuler", function()
    local x, y, name = exponent(a[1], C)
    local N = counts(m, "1,2,4,16")
    local pts, W = { { 1, 0 }, { 0, 0 } }, {}
    local ex, ey = math.exp(x) * cos(y), math.exp(x) * sin(y)
    pts[#pts + 1] = { ex, ey }
    for i, n in ipairs(N) do
      if n > 400 then warn("\\cplxEuler: hoechstens n=400 im Bild") n = 400 end
      local P = {}
      powers(x, y, n, function(_, u, v) P[#P + 1] = { u, v } pts[#pts + 1] = P[#P] end)
      P.n = n
      W[i] = P
    end
    local round = K.bool(m.circle, abs(x) < 1e-9)
    if round then for _, p in ipairs { { -1, -1 }, { 1, 1 } } do pts[#pts + 1] = p end end
    T.plane(C, m, pts)
    local S = { C = C, m = m, place = T.places(m), u = C.V.u }
    local o = C.o
    if round then ring(o, "cplx unit circle", at(S, { 0, 0 }), S.u) end
    -- der Weg e^(tz)
    local E = {}
    for i = 0, 96 do local t = i / 96 local r = math.exp(t * x) E[#E + 1] = at(S, { r * cos(t * y), r * sin(t * y) }) end
    o:poly("cplx exponential", E)
    o:node("cplx point", at(S, { 1, 0 }), "")
    for i, P in ipairs(W) do
      o:stage(i + 1)
      local k = "cplx series " .. colors[(i - 1) % 6 + 1]
      local L = {}
      for j, p in ipairs(P) do L[j] = at(S, p) end
      o:poly("cplx power path," .. k, L)
      if P.n <= 60 then for j = 2, #L do o:node("cplx power dot," .. k, L[j], "") end end
      local p, q = L[#L], L[#L - 1]
      o:node("cplx point," .. k, p, "")
      o:coordinate(C.name .. "-" .. i, p)
      if K.bool(m.labels, true) then
        local s = "$n=" .. P.n .. "$"
        T.placed(C, "cplx label," .. k .. ",cplx map text", p, S.place(s, tostring(i)), deg(atan(p[2] - q[2], p[1] - q[1])), 0.1, s)
      end
    end
    o:stage(#W + 2)
    local p = at(S, { ex, ey })
    o:node("cplx point", p, "")
    o:coordinate(C.name .. "-limit", p)
    local v = m.label
    if v == nil then v = "both" end
    local s, good = tex(entry(ex, ey), C.st)
    local t = T.caption(v, "\\mathrm e^{" .. name .. "}", s, good)
    if t then T.placed(C, "cplx label,cplx map text", p, S.place(t, "limit"), deg(atan(ey, ex)), 0.12, t) end
    T.parts.hide(S, 1)
    return true
  end)
  if not ok and not C.V then T.plane(C, {}) end
end
T.textknown.cplxEulerTable = "n;blank;gaps;seed"
T.texts.cplxEulerTable = function(a, m, C)
  local out
  local ok = X.guarded("cplxEulerTable", function()
    local x, y, name, z = exponent(a[1], C)
    local N = counts(m, "1,2,4,16,100")
    local S = T.gapset(m, #N)
    local rows = {}
    local function row(l, q, gap)
      local s, good = tex(q, C.st)
      s = (good and "" or "\\approx ") .. s
      rows[#rows + 1] = l .. "&" .. (gap and "\\cplxgap{$" .. s .. "$}" or s)
    end
    for i, n in ipairs(N) do
      local q
      if n <= 6 and G.exact(z) then q = known(G.pow(G.add(new(1), G.div(z, new(n))), n))
      else local u, v = powers(x, y, n, function() end) q = { x = u, y = v } end
      row(tostring(n), q, S[i])
    end
    local head = "\\left(1+\\frac{" .. name .. "}{n}\\right)^{\\!n}"
    local s, good = tex(entry(math.exp(x) * cos(y), math.exp(x) * sin(y)), C.st)
    out = "\\ensuremath{\\renewcommand\\arraystretch{1.35}\\begin{array}{r|l}n&" .. head .. "\\\\[1ex]\\hline " .. table.concat(rows, "\\\\") .. "\\\\\\hline\\infty&\\mathrm e^{" .. name .. "}" .. T.eq(good) .. s .. "\\end{array}}"
    return true
  end)
  return ok and out or "?"
end

------------------------------------------------------------------------
-- Potenzreihen
------------------------------------------------------------------------
local function polynomial(s, a, n)                              -- Funktion x, y -> Teilsumme bis zum Exponenten n
  local c, lo = {}, min(0, s.v or 0)
  for k = lo, n do local u, v = G.xy(s:at(k) or new(0)) c[k] = { u, v } end
  local p, q = G.xy(a)
  return function(x, y)
    x, y = x - p, y - q
    local u, v = 0, 0
    for k = n, lo, -1 do
      u, v = u * x - v * y + c[k][1], u * y + v * x + c[k][2]
    end
    if lo < 0 then                                              -- durch (z-a)^-lo teilen
      local r = (x * x + y * y) ^ (lo / 2)
      local w = lo * atan(y, x)
      u, v = r * (u * cos(w) - v * sin(w)), r * (u * sin(w) + v * cos(w))
    end
    return u, v
  end
end
local function whichterms(m, default) return max(1, min(60, floor(R.num(m.terms, default)))) end
local function expand(t, a, k)
  local s, kind, text = series(t, a, k)
  if s then return s end
  fail(kind == "branch" and "an dieser Stelle verzweigt die Funktion, dort gibt es keine Reihe" or kind == "essential" and "an dieser Stelle hat die Reihe unendlich viele negative Potenzen" or text)
end
T.known.cplxSeries = T.planekeys .. ";center;terms;variable;label;labels;blank;pos;dist"
T.cmd.cplxSeries = function(_, m, C, a)
  local ok = X.guarded("cplxSeries", function()
    local t = S0.read(a[1], C, S0.variable(m))
    local F = X.compile(t)
    local z = T.number(a[2], C.names)
    if not z then fail("Zahl als Stelle erwartet") end
    local c = centre(m, C)
    local n = whichterms(m, 8)
    local s = expand(t, c, 40)
    local x, y = G.xy(z)
    -- Glieder ungleich 0
    local P, pts = { { 0, 0 } }, { { 0, 0 } }
    local v = s.v or 0
    for k = v, s.p - 1 do
      if #P > n then break end
      if not G.iszero(s:at(k)) then
        local u, w = polynomial(s, c, k)(x, y)
        P[#P + 1] = { u, w, k = k }
        pts[#pts + 1] = P[#P]
      end
    end
    local fx, fy = F(x, y)
    local fine = fx == fx and fy == fy and abs(fx) < 1e6 and abs(fy) < 1e6
    if fine then pts[#pts + 1] = { fx, fy } end
    T.plane(C, m, pts)
    local S = { C = C, m = m, place = T.places(m), u = C.V.u }
    local o = C.o
    for i = 2, #P do
      o:stage(i)
      local p, q = at(S, P[i - 1]), at(S, P[i])
      if hypot(p[1] - q[1], p[2] - q[2]) > 0.12 then o:line("cplx partial sum,cplx series " .. (i % 2 + 1), p, q) end
      o:node("cplx power dot", q, "")
      o:coordinate(C.name .. "-" .. P[i].k, q)
      if K.bool(m.labels, true) and hypot(p[1] - q[1], p[2] - q[2]) > 0.45 then
        local r = "$S_{" .. P[i].k .. "}$"
        T.placed(C, "cplx label,cplx map text", q, S.place(r, "S" .. P[i].k), deg(atan(q[2] - p[2], q[1] - p[1])), 0.08, r)
      end
    end
    if fine then
      o:stage(#P + 1)
      local p = at(S, { fx, fy })
      o:node("cplx point,cplx series 3", p, "")
      o:coordinate(C.name .. "-limit", p)
      local V = S0.variable(m)
      local w = z.name and T.nametex(z.name) or (tex(G.exact(z) and known(z) or { x = x, y = y }, C.st))
      local val, good = tex(entry(fx, fy), C.st)
      local lab = m.label
      if lab == nil then lab = "both" end
      local r = T.caption(lab, "f(" .. w .. ")", val, good)
      if r then T.placed(C, "cplx label,cplx series 3,cplx map text", p, S.place(r, "limit"), fx < 0 and "below left" or "below right", 0.12, r) end
    end
    T.parts.hide(S, 1)
    return true
  end)
  if not ok and not C.V then T.plane(C, {}) end
end

T.textknown.cplxTaylor = "center;terms;variable;blank;gaps;seed;step;highlight"
T.texts.cplxTaylor = function(a, m, C)
  local L, count = {}, 0
  local function gap(s) count = count + 1 return { count, s } end
  local ok = X.guarded("cplxTaylor", function()
    local V = S0.variable(m)
    local t = S0.read(a[1], C, V)
    local F, st, v = X.compile(t), C.st, T.nametex(V)
    local c = centre(m, C)
    local n = whichterms(m, 5)
    local s = expand(t, c, 40)
    local base = G.iszero(c) and v or "(" .. minus(c, v, st) .. ")"
    local plain = G.iszero(c) and v or minus(c, v, st)
    local row, good, shown, last = {}, true, 0, nil
    for k = s.v or 0, s.p - 1 do
      local z = s:at(k)
      if not G.iszero(z) then
        if shown == n then last = true break end
        shown = shown + 1
        local w, g = G.tex(z, st)
        good = good and g
        local sign = "+"
        if w:find("[%+%-]", 2) and not w:find("^%-?\\frac{[^{}]*}{[^{}]*}[^%+%-]*$") then w = k ~= 0 and "(" .. w .. ")" or w
        end
        if w:sub(1, 1) == "-" then sign, w = "-", w:sub(2) end
        local pow = k == 0 and "" or k == 1 and base or k > 0 and base .. "^{" .. k .. "}" or nil
        local e
        if pow then e = pow ~= "" and w == "1" and pow or w .. (pow ~= "" and "\\," or "") .. pow
        else
          local d = k == -1 and plain or base .. "^{" .. -k .. "}"
          e = w:find("^%(") and w .. "\\,\\frac{1}{" .. d .. "}" or w:find("\\frac") and w .. "\\cdot\\frac{1}{" .. d .. "}" or "\\frac{" .. w .. "}{" .. d .. "}"
        end
        row[#row + 1] = (shown > 1 or sign == "-") and sign or ""
        row[#row + 1] = gap(e)
      end
    end
    if shown == 0 then row[1] = gap("0") end
    -- bricht die Reihe ab?
    local more = last
    local line = { T.treetex(t, st), T.eq(good) }
    for _, r in ipairs(row) do line[#line + 1] = r end
    if more then line[#line + 1] = "+\\cdots" end
    L[1] = line
    local r = radius(t, F, c, st)
    local words = T.say(C, "gilt für ", "holds for ")
    L[2] = { "", "\\quad\\text{" .. words .. "}", (s.v or 0) < 0 and "0<" or "", "\\left|" .. plain .. "\\right|<", r.ok and "" or "\\text{" .. T.say(C, "etwa ", "about ") .. "}", gap(r.tex) }
    return true
  end)
  if not ok then return "?" end
  return T.lines(m, L, count)
end

-- Zeichen fuer Singularitaeten; label: name, value, both, residue
local shape = { pole = "cplx pole mark", essential = "cplx essential", branch = "cplx branch" }
local function marks(S, L, default)
  local C, m = S.C, S.m
  for _, q in ipairs(L) do
    local p = { q.x, q.y }
    if S0.inside(C.V, p) then
      p = at(S, p)
      C.o:node(shape[q.kind] .. (q.outer and ",opacity=0.45" or ""), p, "")
      C.o:coordinate(C.name .. "-" .. q.name, p)
      local v = m.label or default
      local s
      if v == "residue" then
        if q.res and not q.outer then local t, ok = tex(q.res, C.st) s = "$\\operatorname{Res}" .. T.eq(ok) .. t .. "$" end
      else local t, ok = tex(q, C.st) s = T.caption(v, "p_{" .. q.name:sub(2) .. "}", t, ok) end
      if s then T.placed(C, "cplx label,cplx map text", p, S.place(s, q.name), q.side or "above right", 0.08, s) end
    end
  end
end

T.known.cplxConvergence = T.planekeys .. ";center;terms;show;coloring;resolution;label;variable;pos;dist"
T.cmd.cplxConvergence = function(q, m, C, a)
  local ok = X.guarded("cplxConvergence", function()
    if q.scene then fail("dieses Bild geht nicht in der Umgebung complexplane") end
    local V = S0.variable(m)
    local t = S0.read(a[1], C, V)
    local F = X.compile(t)
    local c = centre(m, C)
    local n = whichterms(m, 10)
    local s = expand(t, c, n)
    local r = radius(t, F, c, C.st)
    local x, y = G.xy(c)
    local show = m.show or "polynomial"
    local P = polynomial(s, c, n)
    local f = P
    if show == "function" then f = F
    elseif show == "difference" then f = function(u, v) local e, g = P(u, v) local h, k = F(u, v) return e - h, g - k end
    elseif show ~= "polynomial" then warn("\\cplxConvergence: show=" .. tostring(show) .. " gibt es nicht: polynomial, function, difference") end
    local h = r.r < huge and 1.6 * r.r or 4
    local w = Co.region(m, nil)
    if not m.domain and not m.range then
      local g = B.nice(h, 4)
      h = g * ceil(h / g - 1e-9)
      w = { x - h, x + h, y - h, y + h }
    end
    if m.axes == nil or m.axes == "true" then m.axes = "frame" end
    m.domain, m.range = ("%.10g:%.10g"):format(w[1], w[2]), ("%.10g:%.10g"):format(w[3], w[4])
    m["axis names"] = m["axis names"] or ("$\\operatorname{Re}%s$,$\\operatorname{Im}%s$"):format(T.nametex(V), T.nametex(V))
    if not m.width and not m.unit then m.width = "5" end
    local o = C.o
    local i = #o.L + 1
    T.plane(C, m, {})
    local v = C.V
    local px = max(5, min(400, R.num(m.resolution, 60)))
    local file = Co.pngname(C)
    Dc.image(file, f, w, max(8, floor((w[2] - w[1]) * v.u * px)), max(8, floor((w[4] - w[3]) * v.u * px)), Co.coloring(m, "cplxConvergence", "modulus"), q.bw)
    Co.put(C, file, w[1], w[3], w[2], w[4])
    local l, g = table.remove(o.L), table.remove(o.S)
    table.insert(o.L, i, l) table.insert(o.S, i, g)
    o:track(w[1], w[3]) o:track(w[2], w[4])
    local S = { C = C, m = m, place = T.places(m), u = v.u }
    o:stage(2)
    if r.r < huge then
      T.clip(C, function()
        o:stage(2)
        ring(o, "cplx convergence", at(S, { x, y }), r.r * v.u)
      end)
    end
    marks(S, r.L, "none")
    if S0.inside(v, { x, y }) then o:node("cplx center", at(S, { x, y }), "") o:coordinate(C.name .. "-center", at(S, { x, y })) end
    return true
  end)
  if not ok and not C.V then T.plane(C, {}) end
end

------------------------------------------------------------------------
-- Residuen
------------------------------------------------------------------------
local function ordinal(q, C)
  if q.kind == "essential" then return T.say(C, "wesentlich", "essential") end
  if q.kind == "branch" then return T.say(C, "Verzweigung", "branch point") end
  local n = q.m
  if C.lang == "de" then return "Pol " .. n .. ". Ordnung" end
  return n == 1 and "simple pole" or "pole of order " .. n
end
T.textknown.cplxResidues = "variable;domain;range;blank;gaps;seed"
T.texts.cplxResidues = function(a, m, C)
  local out
  local ok = X.guarded("cplxResidues", function()
    local V = S0.variable(m)
    local t = S0.read(a[1], C, V)
    local F = X.compile(t)
    local L = singular(t, F, C.st, (m.domain or m.range or not S0.rational(t)) and Co.region(m) or nil)
    if #L == 0 then out = "\\ensuremath{\\text{" .. T.say(C, "keine Singularitäten", "no singularities") .. "}}" return true end
    if #L > 16 then warn("\\cplxResidues: " .. #L .. " Stellen gefunden, die Tabelle zeigt 16; domain und range verkleinern") end
    local S = T.gapset(m, 3 * min(#L, 16))
    local function gap(i, s) return S[i] and "\\cplxgap{$" .. s .. "$}" or s end
    local rows = {}
    for i = 1, min(#L, 16) do
      local q = L[i]
      local s, good = tex(q, C.st)
      local r = residue(t, F, q, L)
      local w, g = "\\text{--}", true
      if r then w, g = tex(r, C.st) end
      rows[i] = gap(3 * i - 2, (good and "" or "\\approx ") .. s) .. "&" .. gap(3 * i - 1, "\\text{" .. ordinal(q, C) .. "}") .. "&" .. gap(3 * i, (g and "" or "\\approx ") .. w)
    end
    out = "\\ensuremath{\\renewcommand\\arraystretch{1.5}\\begin{array}{c|c|c}" .. T.nametex(V) .. "&\\text{" .. T.say(C, "Art", "type") .. "}&\\operatorname{Res}\\\\\\hline "
      .. table.concat(rows, "\\\\") .. "\\end{array}}"
    return true
  end)
  return ok and out or "?"
end

------------------------------------------------------------------------
-- Wegintegrale
------------------------------------------------------------------------
-- Weg: { Stuecke { kind = "line"|"arc", a, b (0..1), P, D, .. }, closed = }; P(s) -> Punkt, D(s) -> Ableitung
local function line(z, w)
  local x, y = G.xy(z)
  local u, v = G.xy(w)
  return { kind = "line", from = z, to = w, P = function(s) return x + s * (u - x), y + s * (v - y) end, D = function() return u - x, v - y end }
end
local function arc(c, r, a, b)                                  -- Winkel in Vielfachen von pi
  local x, y = G.xy(c)
  local q = G.rvalue(r)
  return { kind = "arc", c = c, r = r, lo = a, hi = b, P = function(s) local w = pi * (a + s * (b - a)) return x + q * cos(w), y + q * sin(w) end,
    D = function(s) local w, k = pi * (a + s * (b - a)), pi * (b - a) * q return -k * sin(w), k * cos(w) end }
end
local function flip(p)
  if p.kind == "line" then return line(p.to, p.from) end
  return arc(p.c, p.r, p.hi, p.lo)
end
local function way(src, C, m)
  local W = { closed = true }
  local r = K.stripbraces(src):match("^%s*semicircle%s*(%b())%s*$")
  if r then
    local z = T.number(r:sub(2, -2), C.names)
    local x = z and G.xy(z) or 0
    if x == 0 or not G.riszero(z.im) then fail("semicircle(R) braucht einen Radius R ungleich 0") end
    local q = x < 0 and G.rneg(z.re) or z.re
    W[1], W[2] = line(new(G.rneg(q)), new(q)), arc(new(0), q, 0, x < 0 and -1 or 1)
    W.semi, W.R = x < 0 and -1 or 1, abs(x)
  else
    local Z, shapes = S0.parsefigure("cplxPathIntegral", src, C, m)
    if not Z and #shapes == 1 and shapes[1].kind == "circle" then W[1] = arc(shapes[1].c, shapes[1].r, 0, 2) W.circle = true
    elseif Z and #Z > 1 and #shapes == 0 then
      W.closed = K.bool(m.closed, #Z > 2)
      for i = 1, #Z - 1 do W[i] = line(Z[i], Z[i + 1]) end
      if W.closed then W[#Z] = line(Z[#Z], Z[1]) end
    else fail("der Weg muss ein Kreis wie |z|=2, semicircle(3) oder ein Streckenzug aus Punkten sein") end
  end
  if K.bool(m.reverse, false) then
    local V = { closed = W.closed, circle = W.circle }
    for i = #W, 1, -1 do V[#V + 1] = flip(W[i]) end
    W = V
  end
  function W.at(s) local i = min(floor(s), #W - 1) return W[i + 1].P(s - i) end
  return W
end
local GX, GW = I.legendre(5)
local function cell(F, p, a, b)                                 -- Integral ueber ein kleines Stueck
  local u, v, h = 0, 0, (b - a) / 2
  for i = 1, 5 do
    local s = (a + b) / 2 + h * GX[i]
    local x, y = p.P(s)
    local c, d = p.D(s)
    local e, f = F(x, y)
    u, v = u + GW[i] * (e * c - f * d), v + GW[i] * (e * d + f * c)
  end
  return u * h, v * h
end
local function integral(F, p)
  local function run(n) local u, v = 0, 0 for i = 1, n do local a, b = cell(F, p, (i - 1) / n, i / n) u, v = u + a, v + b end return u, v end
  local n = 32
  local u, v = run(n)
  while n < 8192 do
    n = 2 * n
    local a, b = run(n)
    local d = hypot(a - u, b - v)
    u, v = a, b
    if d < 1e-12 * (1 + hypot(u, v)) then break end
  end
  if u ~= u or v ~= v or hypot(u, v) > 1e12 then fail("das Integral ueber diesen Weg existiert nicht") end
  return u, v
end
-- Umlaufzahl um den Punkt q
local function turns(W, q)
  local w = 0
  for i = 1, #W do w = w + (Cf.winding(function(s) local x, y = W[i].P(s) return x - q.x, y - q.y end, 0, 1) or 0) end
  return floor(w / (2 * pi) + 0.5)
end
local function away(W, q)                                       -- Abstand des Punkts vom Weg
  local d = huge
  for _, p in ipairs(W) do
    if p.kind == "line" then
      local x, y = p.P(0)
      local u, v = p.D(0)
      local n = u * u + v * v
      local s = n > 0 and max(0, min(1, ((q.x - x) * u + (q.y - y) * v) / n)) or 0
      d = min(d, hypot(x + s * u - q.x, y + s * v - q.y))
    else for i = 0, 720 do local x, y = p.P(i / 720) d = min(d, hypot(x - q.x, y - q.y)) end end
  end
  return d
end
-- r*pi als Formel; r reelle genaue Zahl
local function pitex(r, st)
  local q = G.rational(r)
  if q then
    local n = (abs(q.n) == 1 and "" or tostring(abs(q.n))) .. "\\pi"
    if q.d > 1 then n = "\\frac{" .. n .. "}{" .. q.d .. "}" end
    return (q.n < 0 and "-" or "") .. n
  end
  local s = G.rtex(r, st)
  if s:find("[%+%-]", 2) and not s:find("^%-?\\frac") then s = "\\left(" .. s .. "\\right)" end
  return s .. "\\,\\pi"
end
local function pinumber(c, st)                                  -- c*pi, c genau
  local a, b = not G.riszero(c.re) and pitex(c.re, st), not G.riszero(c.im) and pitex(c.im, st)
  if not a and not b then return "0" end
  if not b then return a end
  b = b .. "\\cplxi "
  return a and a .. (b:sub(1, 1) == "-" and "" or "+") .. b or b
end
-- alles, was Bild und Rechnung brauchen
local function setup(a, m, C)
  local J = { t = S0.read(a[1], C, S0.variable(m)) }
  J.F = X.compile(J.t)
  local W = way(a[2], C, m)
  J.W = W
  local x1, x2, y1, y2 = huge, -huge, huge, -huge
  for _, p in ipairs(W) do for i = 0, 72 do local x, y = p.P(i / 72) x1, x2, y1, y2 = min(x1, x), max(x2, x), min(y1, y), max(y2, y) end end
  J.box = { x1, x2, y1, y2 }
  J.smooth = Co.smooth(J.t)
  J.L = {}
  if J.smooth then
    local e = 0.35 * max(x2 - x1, y2 - y1)
    J.L = singular(J.t, J.F, C.st, not S0.rational(J.t) and { x1 - e * 1.013, x2 + e * 1.017, y1 - e * 1.011, y2 + e * 1.019 } or nil)
  end
  J.inner = {}
  for _, q in ipairs(J.L) do
    if away(W, q) < 1e-6 then
      if q.kind == "branch" and not W.closed then goto next end
      fail("auf dem Weg liegt die Singularitaet " .. tex(q, { lang = "en", digits = 3 }))
    end
    q.turns = W.closed and turns(W, q) or 0
    if q.turns ~= 0 then J.inner[#J.inner + 1] = q if q.kind == "branch" then J.branch = true end else q.outer = W.closed end
    ::next::
  end
  local u, v = 0, 0
  J.parts = {}
  for i, p in ipairs(W) do local c, d = integral(J.F, p) J.parts[i] = entry(c, d) u, v = u + c, v + d end
  J.x, J.y = u, v
  J.value = entry(u, v)
  if W.closed and J.smooth and not J.branch then                -- Residuensatz
    local c = new(0)
    for _, q in ipairs(J.inner) do
      q.res = residue(J.t, J.F, q, J.L)
      c = G.add(c, G.mul(new(q.turns), q.res.z))
    end
    c = G.mul(new(0, 2), c)
    local x, y = G.xy(c)
    J.theorem = hypot(pi * x - u, pi * y - v) < 1e-5 * (1 + hypot(u, v))
    if J.theorem then
      J.exact = G.exact(c)
      if J.exact then J.tex, J.ok = pinumber(c, C.st), true end
    end
  end
  if not J.tex then J.tex, J.ok = tex(J.value, C.st) end
  return J
end

T.known.cplxPathIntegral = S0.base:gsub("grid;", ""):gsub("grid step;", ""):gsub("angles;", "") .. ";grid;grid step;angles;arrows;sum;closed;reverse"
T.cmd.cplxPathIntegral = function(_, m, C, a)
  local ok = X.guarded("cplxPathIntegral", function()
    local J = setup(a, m, C)
    local W, F, box = J.W, J.F, J.box
    local e = 0.15 * max(box[2] - box[1], box[4] - box[3])
    local pre = { { box[1] - e, box[3] - e }, { box[2] + e, box[4] + e } }
    -- aufgelaufenes Integral: 160 Schritte je Stueck
    local run, x, y = { { 0, 0 } }, 0, 0
    for _, p in ipairs(W) do for i = 1, 160 do local u, v = cell(F, p, (i - 1) / 160, i / 160) x, y = x + u, y + v run[#run + 1] = { x, y } end end
    local n = m.sum and floor(R.num(m.sum == "true" and "12" or m.sum, 0)) or 0
    n = m.sum == "false" and 0 or max(0, min(200, n))
    local chain = { { 0, 0 } }
    local nodes = {}
    if n > 0 then                                               -- Summe der f(z_k) (z_k - z_(k-1))
      local len, L = 0, {}
      for i, p in ipairs(W) do local u, v = p.D(0) L[i] = hypot(u, v) len = len + L[i] end
      local px, py = W.at(0)
      local cx, cy = 0, 0
      for i, p in ipairs(W) do
        local k = max(1, floor(n * L[i] / len + 0.5))
        for j = 1, k do
          local u, v = p.P(j / k)
          local mx, my = p.P((j - 0.5) / k)
          local f, g = F(mx, my)
          cx, cy = cx + f * (u - px) - g * (v - py), cy + f * (v - py) + g * (u - px)
          px, py = u, v
          nodes[#nodes + 1], chain[#chain + 1] = { u, v }, { cx, cy }
        end
      end
    end
    local img = {}
    for i = 1, #run, 8 do img[#img + 1] = run[i] end
    img[#img + 1] = run[#run]
    for _, p in ipairs(chain) do img[#img + 1] = p end
    local v = T.nametex(S0.variable(m))
    local arrows = max(0, min(24, floor(R.num(m.arrows, W.circle and 4 or 1))))
    local function arrowed(S, style)
      for _, p in ipairs(W) do
        for i = 1, arrows do
          local s = (i - 0.5) / arrows
          local px, py = p.P(s)
          local dx, dy = p.D(s)
          local r = hypot(dx, dy)
          local g = 0.12 / S.u / r
          C.o:line(style, at(S, { px - g * dx, py - g * dy }), at(S, { px + 0.01 * g * dx, py + 0.01 * g * dy }))
        end
      end
    end
    local integrand = T.treetex(J.t, C.st)
    if J.t.op == "sum" then integrand = "\\left(" .. integrand .. "\\right)" end
    S0.scene("cplxPathIntegral", C, m, { f = J.t, dom = m.domain, ran = m.range, pre = pre, image = img, width = 3.6, letter = "I",
      name = (W.closed and "\\oint " or "\\int ") .. integrand .. "\\,\\mathrm d" .. v,
      left = function(S)
        C.o:stage(1)
        for _, p in ipairs(W) do
          local L = {}
          local k = p.kind == "line" and 1 or 120
          for i = 0, k do L[#L + 1] = at(S, { p.P(i / k) }) end
          C.o:poly("cplx path,cplx series 1", L)
        end
        arrowed(S, "cplx path arrow,cplx series 1")
        for _, p in ipairs(nodes) do C.o:node("cplx power dot", at(S, p), "") end
        local s = at(S, { W.at(0) })
        C.o:node("cplx point,cplx series 1", s, "")
        C.o:coordinate(C.name .. "-start", s)
        if not W.closed then
          local z = at(S, { W.at(#W) })
          C.o:node("cplx point,cplx series 1", z, "")
          C.o:coordinate(C.name .. "-end", z)
        end
        marks(S, J.L, W.closed and "residue" or "none")
      end,
      right = function(S)
        C.o:stage(2)
        T.clip(C, function()
          C.o:stage(2)
          local L = {}
          for i, p in ipairs(run) do L[i] = at(S, p) end
          C.o:poly("cplx integral,cplx series 2", L)
          for i = 2, #chain do
            local p, q = at(S, chain[i - 1]), at(S, chain[i])
            if hypot(p[1] - q[1], p[2] - q[2]) > 0.05 then C.o:line("cplx summand", p, q) end
          end
        end)
        C.o:node("cplx point", at(S, { 0, 0 }), "")
        local p = at(S, run[#run])
        C.o:node("cplx point,cplx series 2", p, "")
        C.o:coordinate(C.name .. "-value", p)
        local s = "$" .. (J.ok and "" or "\\approx ") .. J.tex .. "$"
        if m.label ~= "none" then T.placed(C, "cplx label,cplx series 2,cplx map text", p, S.place(s, "value"), "above right", 0.1, s) end
      end })
    return true
  end)
  if not ok and not C.V then T.plane(C, {}) end
end

-- Stammfunktion eines Polynoms
local function primitive(P)
  local A = { new(0) }
  for i, c in ipairs(P) do A[i + 1] = G.div(c, new(i)) end
  return A
end
local function polytree(P)
  local t = { op = "sum" }
  for i = #P, 1, -1 do
    if not G.iszero(P[i]) then
      local e = i == 1 and { op = "num", z = P[1] } or i == 2 and { op = "var" } or { op = "pow", { op = "var" }, i - 1 }
      local one = i > 1 and G.iszero(G.sub(P[i], new(1)))
      local x, y = G.xy(P[i])
      local back = y == 0 and x < 0
      if i > 1 and not one then e = { op = "prod", { false, { op = "num", z = back and G.neg(P[i]) or P[i] } }, { false, e } } if back and G.iszero(G.add(P[i], new(1))) then e = e[2][2] end
      elseif back then e = { op = "num", z = G.neg(P[1]) } end
      t[#t + 1] = { back and -1 or 1, e }
    end
  end
  if #t == 0 then return { op = "num", z = new(0) } end
  return #t == 1 and t[1][1] > 0 and t[1][2] or t
end
local function evaluate(P, z)
  local s = new(0)
  for i = #P, 1, -1 do s = G.add(G.mul(s, z), P[i]) end
  return s
end
T.textknown.cplxPathIntegralSteps = "variable;method;closed;reverse;blank;gaps;seed;step;highlight"
T.texts.cplxPathIntegralSteps = function(a, m, C)
  local L, count = {}, 0
  local function gap(s) count = count + 1 return { count, s } end
  local ok = X.guarded("cplxPathIntegralSteps", function()
    local J = setup(a, m, C)
    local W, st = J.W, C.st
    local v = T.nametex(S0.variable(m))
    local f = T.treetex(J.t, st)
    if J.t.op == "sum" then f = "\\left(" .. f .. "\\right)" end
    local sign = W.closed and "\\oint" or "\\int"
    local whole = sign .. " " .. f .. "\\,\\mathrm d" .. v
    local P, D = nil, nil
    if J.smooth then P, D = S0.rational(J.t) end
    if P and #D ~= 1 then P = nil end
    if P then for i, c in ipairs(P) do P[i] = G.div(c, D[1]) end end
    local how = m.method
    if how ~= nil and how ~= "residues" and how ~= "antiderivative" and how ~= "parametrization" and how ~= "auto" then warn("\\cplxPathIntegralSteps: method=" .. tostring(how) .. " gibt es nicht: auto, residues, antiderivative, parametrization") how = nil end
    if how == "residues" and not J.theorem or how == "antiderivative" and not (P and not W.closed) then
      warn("\\cplxPathIntegralSteps: method=" .. how .. " geht bei dieser Funktion und diesem Weg nicht") how = nil
    end
    if how == nil or how == "auto" then how = J.theorem and "residues" or P and not W.closed and "antiderivative" or "parametrization" end
    if how == "residues" then
      if #J.inner == 0 then
        L[1] = { "", "\\text{" .. T.say(C, "Im Inneren des Wegs liegt keine Singularität.", "There is no singularity inside the path.") .. "}" }
        L[2] = { whole, "=", gap("0") }
        return true
      end
      local names, good, sum, places, long = {}, true, {}, {}, false
      for i, q in ipairs(J.inner) do
        local s, g = tex(q, st)
        names[i], good = s, good and g
        long = long or not g or s:find("\\frac") ~= nil or #s > 14
      end
      for i, s in ipairs(names) do                                -- lange Zahlen bekommen Namen
        if long then names[i] = v .. (#names > 1 and "_{" .. i .. "}" or "_{0}") end
        places[i] = long and names[i] .. T.eq((select(2, tex(J.inner[i], st)))) .. s or s
      end
      L[1] = { "\\text{" .. T.say(C, "Singularitäten innen:", "singularities inside:") .. "}", "\\;", gap((long or good) and table.concat(places, ",\\;") or "\\approx " .. table.concat(places, ",\\;")) }
      for i, q in ipairs(J.inner) do
        local s, g = tex(q.res, st)
        local w = names[i]
        local limit = ""
        if q.kind == "pole" and q.m == 1 then
          local z = long and v .. "-" .. w or q.exact and minus(q.z, v, st) or v .. "-" .. (w:find("[%+%-]") and "(" .. w .. ")" or w)
          limit = "=\\lim_{" .. v .. "\\to " .. w .. "}" .. (z == v and v .. "\\cdot " or "\\left(" .. z .. "\\right)") .. f
        end
        L[#L + 1] = { "\\operatorname{Res}_{" .. w .. "}", limit, T.eq(g), gap(s) }
        local n = q.turns
        if s:find("[%+%-]", 2) then s = "\\left(" .. s .. "\\right)" end
        if n ~= 1 then s = (n == -1 and "-" or n .. "\\cdot ") .. (s:sub(1, 1) == "-" and "(" .. s .. ")" or s) end
        sum[i] = (i > 1 and s:sub(1, 1) ~= "-" and "+" or "") .. s
      end
      local all = table.concat(sum)
      all = (#sum > 1 or all:sub(1, 1) == "-") and "\\left(" .. all .. "\\right)" or all
      L[#L + 1] = { whole, "=2\\pi\\cplxi\\cdot" .. all, T.eq(J.ok), gap(J.tex) }
      -- Integral ueber die reelle Achse
      if W.semi and S0.rational(J.t) then
        local A, E = S0.rational(J.t)
        local every = #E >= #A + 2
        for _, q in ipairs(J.L) do
          if abs(q.y) < 1e-9 then every = false end
          if q.y * W.semi > 0 and q.outer then every = false end
        end
        if every then
          L[#L + 1] = { "R\\to\\infty:\\;\\int_{-\\infty}^{\\infty}" .. T.treetex(J.t, st) .. "\\,\\mathrm d" .. v, T.eq(J.ok), gap(J.tex) }
        end
      end
      return true
    end
    if how == "antiderivative" then
      local A = primitive(P)
      local z0, z1 = W[1].from, W[#W].to
      if W[1].kind ~= "line" then fail("der Weg hat keinen Anfangspunkt") end
      local s0, g0 = G.tex(z0, st)
      local s1, g1 = G.tex(z1, st)
      local r = known(G.sub(evaluate(A, z1), evaluate(A, z0)))
      local s, g = tex(r, st)
      local b0, b1 = known(evaluate(A, z0)), known(evaluate(A, z1))
      local t0, h0 = tex(b0, st)
      local t1, h1 = tex(b1, st)
      L[1] = { "F(" .. v .. ")", "=", gap(T.treetex(polytree(A), st)) }
      L[2] = { "F(" .. s1 .. ")", T.eq(h1 and g1), gap(t1) }
      L[3] = { "F(" .. s0 .. ")", T.eq(h0 and g0), gap(t0) }
      L[4] = { whole, "=F(" .. s1 .. ")-F(" .. s0 .. ")", T.eq(g), gap(s) }
      return true
    end
    -- Weg einsetzen
    local many = #W > 1
    for i, p in ipairs(W) do
      local z = many and v .. "_{" .. i .. "}" or v
      local range, form, dform
      if p.kind == "line" then
        local d = G.sub(p.to, p.from)
        local s0, s1 = G.tex(p.from, st), G.tex(d, st)
        local mixed = s1:find("[%+%-]", 2)
        s1 = mixed and "(" .. s1 .. ")\\,t" or (s1 == "1" and "" or s1 == "-1" and "-" or s1 .. "\\,") .. "t"
        form = G.iszero(p.from) and s1 or s0 .. (s1:sub(1, 1) == "-" and "" or "+") .. s1
        dform, range = G.tex(d, st), "0\\le t\\le1"
      else
        local r = G.rtex(p.r, st)
        local e = (r == "1" and "" or r .. "\\,") .. "\\mathrm e^{\\cplxi t}"
        form = G.iszero(p.c) and e or G.tex(p.c, st) .. "+" .. e
        dform = (r == "1" and "" or r) .. "\\cplxi\\,\\mathrm e^{\\cplxi t}"
        local function w(k) local s = pitex(G.real(k), st) return k == 0 and "0" or s end
        range = w(p.lo) .. (p.hi > p.lo and "\\le t\\le " or "\\ge t\\ge ") .. w(p.hi)
        p.t0, p.t1 = w(p.lo), w(p.hi)
      end
      L[#L + 1] = { z .. "(t)", "=" .. form .. ",\\quad " .. range }
      L[#L + 1] = { z .. "'(t)", "=", gap(dform) }
      if many then
        local s, g = tex(J.parts[i], st)
        L[#L + 1] = { "I_{" .. i .. "}", "=\\int_{" .. (p.t0 or "0") .. "}^{" .. (p.t1 or "1") .. "}f(" .. z .. "(t))\\," .. z .. "'(t)\\,\\mathrm dt", T.eq(g), gap(s) }
      end
    end
    local p = W[1]
    local all = "=" .. "\\int_{" .. (p.t0 or "0") .. "}^{" .. (p.t1 or "1") .. "}f(" .. v .. "(t))\\," .. v .. "'(t)\\,\\mathrm dt"
    if many then local s = {} for i = 1, #W do s[i] = "I_{" .. i .. "}" end all = "=" .. table.concat(s, "+") end
    L[#L + 1] = { whole, all, T.eq(J.ok), gap(J.tex) }
    return true
  end)
  if not ok then return "?" end
  return T.lines(m, L, count)
end

------------------------------------------------------------------------
-- Riemannsche Flaechen
------------------------------------------------------------------------
local tints = { { 0.36, 0.62, 0.78 }, { 0.93, 0.62, 0.42 }, { 0.55, 0.75, 0.48 }, { 0.78, 0.58, 0.80 }, { 0.92, 0.80, 0.42 }, { 0.62, 0.62, 0.62 } }
T.known.cplxRiemannSurface = "part;sheets;radius;height;ratio;view;width;coloring;resolution;samples;grid;loop;axes;axis names;variable;pos;dist"
T.cmd.cplxRiemannSurface = function(q, m, C, a)
  X.guarded("cplxRiemannSurface", function()
    if q.scene then fail("die Flaeche ist raeumlich und passt nicht in die Umgebung complexplane") end
    local V = S0.variable(m)
    local t = S0.read(a[1], C, V)
    local f = t.op == "fun" and t[1]
    if f ~= "sqrt" and f ~= "power" and f ~= "log" then fail("der Term muss eine Wurzel, eine gebrochene Potenz oder ein Logarithmus sein, wie sqrt(z), z^(1/3) oder log(z)") end
    local g = X.compile(t[2])
    local islog = f == "log"
    local num, den = 1, 2
    if f == "power" then
      local r = Q.new(1, 1)
      for d = 1, 12 do local k = floor(t.n * d + 0.5) if abs(k / d - t.n) < 1e-9 then r = Q.new(k, d) break end end
      num, den = r.n, r.d
      if den == 1 then fail("die Hochzahl muss ein Bruch mit Nenner von 2 bis 12 sein") end
    end
    local n = islog and max(1, min(12, floor(R.num(m.sheets, 3)))) or den
    if m.sheets and not islog then warn("\\cplxRiemannSurface: sheets gilt nur beim Logarithmus; diese Funktion hat " .. den .. " Blaetter") end
    local part = m.part or (islog and "im" or "re")
    if part ~= "re" and part ~= "im" then warn("part: re oder im, nicht " .. tostring(part)) part = "re" end
    local rmax = R.num(m.radius, 2)
    if rmax <= 0 then rmax = 2 end
    -- Hauptwert und Zweig k
    local function principal(x, y)
      local u, v = g(x, y)
      if islog then return T.cfun.log(u, v) end
      return T.cfun.power(u, v, num / den)
    end
    local turn = {}
    for k = 0, n - 1 do turn[k] = { cos(2 * pi * k * num / den), sin(2 * pi * k * num / den) } end
    local function branch(u, v, k)
      if islog then return u, v + 2 * pi * k end
      local c = turn[k]
      return u * c[1] - v * c[2], u * c[2] + v * c[1]
    end
    local function near(u, v, x, y)                             -- der Zweig von (u, v), der (x, y) am naechsten liegt
      if islog then return u, v + 2 * pi * floor((y - v) / (2 * pi) + 0.5) end
      local best, bu, bv = huge, u, v
      for k = 0, n - 1 do
        local c, d = branch(u, v, k)
        local e = (c - x) ^ 2 + (d - y) ^ 2
        if e < best then best, bu, bv = e, c, d end
      end
      return bu, bv
    end
    local N = floor(max(24, min(480, R.num(m.samples, 180))))
    local M = floor(N / 3)
    local corner = {}
    for i = 0, M do
      corner[i] = {}
      local r = rmax * max(i, 1e-3) / M
      for j = 0, N do
        local w = -pi + 2 * pi * j / N + 1e-9
        local x, y = r * cos(w), r * sin(w)
        local u, v = principal(x, y)
        corner[i][j] = { x, y, u, v }
      end
    end
    -- Hoehen und Farben aller Vierecke
    local H = {}
    local kind = m.coloring
    if kind == nil and islog then kind = "sheet" end
    local sheet = kind == "sheet"
    if not sheet then kind = Co.coloring(m, "cplxRiemannSurface", "phase") end
    local lines = K.bool(m.grid, true)
    local loop = m.loop and (m.loop == "true" and 1 or R.num(m.loop, 0)) or 0
    local ring = loop > 0 and floor(loop / rmax * M) or -1
    if ring >= M then warn("loop: Radius kleiner als " .. K.fmt(rmax, 4) .. " erwartet") end
    local faces = {}
    for i = 0, M - 1 do
      for j = 0, N - 1 do
        local r, w = rmax * (i + 0.5) / M, -pi + 2 * pi * (j + 0.5) / N
        local u, v = principal(r * cos(w), r * sin(w))
        if u == u and v == v then
          for k = 0, n - 1 do
            local x, y = branch(u, v, k)
            local F, good = {}, true
            for c, p in ipairs { corner[i][j], corner[i + 1][j], corner[i + 1][j + 1], corner[i][j + 1] } do
              local a, b = near(p[3], p[4], x, y)
              local h = part == "re" and a or b
              if h ~= h or abs(h) > 1e6 then good = false break end
              F[c] = { p[1], p[2], h }
            end
            if good then
              local cr, cg, cb
              if sheet then
                local s = tints[k % 6 + 1]
                cr, cg, cb = s[1], s[2], s[3]
                if q.bw then cr = 0.35 + 0.6 * k / max(1, n - 1) cg, cb = cr, cr end
              else cr, cg, cb = Dc.color(x, y, kind, q.bw) end
              if i == ring then cr, cg, cb = 0, 0, 0
              elseif lines and (j % max(1, floor(N / 12 + 0.5)) == 0 or i % max(1, floor(M / 4 + 0.5)) == 0 and i > 0) then cr, cg, cb = 0.72 * cr, 0.72 * cg, 0.72 * cb end
              F[5], F[6], F[7] = cr, cg, cb
              faces[#faces + 1] = F
              H[#H + 1] = abs((F[1][3] + F[3][3]) / 2)
            end
          end
        end
      end
    end
    if #faces == 0 then fail("keine Werte in diesem Bereich") end
    table.sort(H)
    local top = H[#H]
    if top > 3 * H[ceil(#H * 0.85)] then top = 1.2 * H[ceil(#H * 0.93)] end
    if m.height then local h = R.num(m.height, 0) if h > 0 then top = h end end
    local lo, hi = huge, -huge
    local keep = {}
    for _, F in ipairs(faces) do
      local inside = true
      for c = 1, 4 do if abs(F[c][3]) > top * (1 + 1e-6) then inside = false end end
      if inside then
        keep[#keep + 1] = F
        for c = 1, 4 do lo, hi = min(lo, F[c][3]), max(hi, F[c][3]) end
      end
    end
    local ratio = R.num(m.ratio, 0.9)
    if ratio <= 0 then ratio = 0.9 end
    local s = ratio * 2 * rmax / max(hi - lo, 1e-9)
    for _, F in ipairs(keep) do for c = 1, 4 do F[c][3] = F[c][3] * s end end
    local az, el = View.angles(m.view, -60, 22)
    el = max(3, min(85, el))
    local u = (Pl.length(m.width or "6") or 6) / (2 * rmax)
    local W = View.new { az = az, el = el, scale = u }
    local o = C.o
    local floorz = lo * s - 0.6 * rmax
    local late = {}
    local function P(x, y, z) local a, b = W.proj { x, y, z } return { a, b } end
    local place = T.places(m)
    if K.bool(m.axes, true) then                                -- Grundebene mit Achsen und Hoehenachse
      local L = {}
      for i = 0, 95 do local w = 2 * pi * i / 96 L[#L + 1] = P(rmax * cos(w), rmax * sin(w), floorz) end
      o:poly("cplx base", L, true)
      local e = 1.25 * rmax
      o:line("cplx axis", P(-e, 0, floorz), P(e, 0, floorz))
      o:line("cplx axis", P(0, -e, floorz), P(0, e, floorz))
      local v = T.nametex(V)
      local names = { "$\\operatorname{Re}" .. v .. "$", "$\\operatorname{Im}" .. v .. "$", "$\\operatorname{" .. (part == "re" and "Re" or "Im") .. "}w$" }
      if type(m["axis names"]) == "string" then
        names = {}
        if m["axis names"] ~= "none" then for i, n in ipairs(K.splittop(K.stripbraces(m["axis names"]))) do names[i] = K.stripbraces(n) end end
      end
      local z0 = P(0, 0, floorz)
      local function name(p, i, key)
        if names[i] then late[#late + 1] = function() T.placed(C, "cplx axis label", p, place(names[i], key), deg(atan(p[2] - z0[2], p[1] - z0[1])), 0.08, names[i]) end end
      end
      name(P(e, 0, floorz), 1, "re")
      name(P(0, e, floorz), 2, "im")
      local x = -rmax * u - 0.45
      local b = W.proj { 0, 0, 0 }
      local ylo, yhi = P(0, 0, lo * s)[2], P(0, 0, hi * s)[2]
      o:line("cplx axis", { x, ylo }, { x, yhi + 0.2 })
      if names[3] then T.placed(C, "cplx axis label", { x, yhi + 0.2 }, place(names[3], "w"), "above", 0.08, names[3]) end
    end
    local px = max(10, min(300, R.num(m.resolution, 70)))
    local file = Co.pngname(C)
    local x1, x2, y1, y2 = Dc.mesh(file, keep, W, px)
    Co.put(C, file, x1, y1, x2, y2)
    o:track(x1, y1) o:track(x2, y2)
    for _, f in ipairs(late) do f() end
    return true
  end)
end
end
