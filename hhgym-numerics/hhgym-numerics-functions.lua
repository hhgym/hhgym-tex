-- hhgym-numerics-functions.lua -- wie Rechner Funktionen und Zahlen berechnen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Gerechnet wird in hhgym-base-approx.lua. Angabe einer Naeherung: "f=sin(x), at=0, degree=5, from=-4, to=4".
return function(T)
local K, D, R, M, warn, N = T.K, T.D, T.R, T.M, T.warn, T.N
local A = require("hhgym-base-approx")
local Q = require("hhgym-base-rational")
local max, min, abs, floor, sqrt, pi = math.max, math.min, math.abs, math.floor, math.sqrt, math.pi
local m_, conv, numbers, eq, list, finite = T.math, T.number, T.numbers, T.eq, T.list, T.finite
local function log10(x) return math.log(x, 10) end

------------------------------------------------------------------------
-- Naeherungen: Taylor, Tschebyscheff, Pade
------------------------------------------------------------------------
local keys = D.set("f;at;degree;from;to;numerator;denominator;name")
local memo = {}
function T.isfunctions(spec) local p = K.parse(spec) return p.map.f and (p.map.degree or p.map.numerator) and not p.map.error and not p.map.points and not p.map.basis and not p.map.nodes and not p.map.start and not p.map.h and true or false end
local function factorial(n) local r = 1 for i = 2, n do r = r * i end return r end
local function rational(c, k)                                -- Koeffizient als Bruch, wenn das genau passt
  if abs(c) < 1e-13 then return Q.new(0) end
  for _, d in ipairs { factorial(min(k, 15)), factorial(min(k, 12)) * 4 ^ min(k, 8) } do
    local z = c * d
    local i = floor(z + 0.5)
    if i ~= 0 and abs(z) < 1e12 and abs(z - i) < 1e-9 * max(1, abs(z)) and d < 1e15 then return Q.new(i, floor(d)) end
  end
end
local function read(spec, what)
  if memo[spec] then return memo[spec] end
  local p = K.parse(spec)
  for _, it in ipairs(p.order) do if it.v == nil or not keys[it.k] then warn(what .. ": Angabe '" .. it.raw .. "' unbekannt") end end
  local t, err = M.parse(p.map.f or "sin(x)")
  if not t or not p.map.f then warn(what .. ": " .. (err or "f=.. fehlt")) t = t or M.parse("sin(x)") end
  local P = { t = t, f = M.compile(t) }
  local a, b = p.map.from and conv(p.map.from), p.map.to and conv(p.map.to)
  P.a = conv(p.map.at, a and b and (a + b) / 2 or 0)
  P.n = T.int(p.map.degree, 5, 0, 15)
  P.from, P.to = a or P.a - 3, b or P.a + 3
  if P.to <= P.from then P.from, P.to = P.a - 3, P.a + 3 end
  P.num = T.int(p.map.numerator, math.ceil(P.n / 2), 0, 8)
  P.den = T.int(p.map.denominator, floor(P.n / 2), 0, 8)
  P.c = A.series(t, P.a, max(P.n, P.num + P.den, 1) + 1)
  P.q = {}
  for k, c in ipairs(P.c) do
    if not finite(c) then warn(what .. ": f hat an der Stelle " .. T.short(P.a, 3, "en") .. " keine Taylorentwicklung") P.c[k] = 0 c = 0 P.bad = true end
    P.q[k] = rational(c, k - 1)
  end
  function P.taylor(n) local z = {} for k = 1, n + 1 do z[k] = P.c[k] or 0 end return function(x) return A.poly(z, x - P.a) end end
  function P.chebyshev(n) local z = A.chebyshev(P.f, P.from, P.to, n) return function(x) return A.clenshaw(z, P.from, P.to, x) end end
  function P.pade(m, n)
    local u, v = A.pade(P.c, m, n)
    if not u then warn(what .. ": diese Pade-Naeherung gibt es nicht") return nil end
    return function(x) local w = A.poly(v, x - P.a) return w ~= 0 and A.poly(u, x - P.a) / w or 0 / 0 end, u, v
  end
  memo[spec] = P
  return P
end
local function base(P, C)                                    -- x oder (x-1)
  if P.a == 0 then return "x" end
  local s = T.short(abs(P.a), 4, C.lang)
  return "(x" .. (P.a < 0 and "+" or "-") .. s .. ")"
end
local function polytex(c, q, C, d, x, n)
  local s, exact = "", true
  for k = 0, n do
    local v = c[k + 1]
    if v and abs(v) > 1e-13 then
      local z = q and q[k + 1]
      local t, e
      if z then t, e = T.entry(Q.value(z) < 0 and -z or z, d, C.lang), true else t, e = T.short(abs(v), d, C.lang) end
      if not e then exact = false end
      local pw = k == 0 and "" or k == 1 and x or x .. "^{" .. k .. "}"
      if z and k > 0 then                                    -- x^3/6 statt 1/6 x^3
        local u = Q.value(z) < 0 and -z or z
        if u.d ~= 1 then t, pw = "\\frac{" .. (u.n == 1 and "" or u.n .. "\\,") .. pw .. "}{" .. u.d .. "}", "" elseif u.n == 1 then t = "" end
      elseif t == "1" and k > 0 then t = "" elseif k > 0 then t = t .. "\\," end
      s = s .. (v < 0 and "-" or s ~= "" and "+" or "") .. t .. pw
    end
  end
  return s == "" and "0" or s, exact
end
T.known.numTaylor = T.look .. ";show;remainder;legend;names;labels;pos;dist;digits;statement"
T.cmd.numTaylor = function(_, m, C, a)
  local P, o, place, d = read(a[1], "numTaylor"), C.o, T.places(m), T.int(m.digits, 4, 0, 10)
  local S = {}
  for _, n in ipairs(m.show and numbers(m.show) or { P.n }) do S[#S + 1] = max(0, min(floor(n), #P.c - 1)) end
  local ys = {}
  for i = 0, 100 do local v = P.f(P.from + (P.to - P.from) * i / 100) if finite(v) then ys[#ys + 1] = v end end
  local V = T.frame(C, m, P.from, P.to, ys, { w = 7, h = 5 })
  if not m.range then                                        -- etwas Platz fuer die Naeherungen
    local h = 0.25 * (V.y2 - V.y1)
    m = setmetatable({ range = V.y1 - h .. ":" .. V.y2 + h }, { __index = m })
    C.o.L, C.o.S = {}, {}
    V = T.frame(C, m, P.from, P.to, ys, { w = 7, h = 5 })
  end
  local L = { { "num target function", "$f$" } }
  T.clip(C, V, function()
    if K.bool(m.remainder, false) then                       -- Flaeche zwischen f und der letzten Naeherung
      local g, F = P.taylor(S[#S]), {}
      local lo, hi = V.y1 - (V.y2 - V.y1), V.y2 + (V.y2 - V.y1)
      for i = 0, 120 do local x = V.x1 + (V.x2 - V.x1) * i / 120 local v = P.f(x) if finite(v) then F[#F + 1] = V:p(x, max(lo, min(hi, v))) end end
      for i = 120, 0, -1 do local x = V.x1 + (V.x2 - V.x1) * i / 120 if finite(P.f(x)) then F[#F + 1] = V:p(x, max(lo, min(hi, g(x)))) end end
      o:stage(#S + 1)
      if #F > 2 then o:poly("num remainder", F, true) end
      o:stage(1)
    end
    T.graph(C, V, P.f, "num target function")
    for i, n in ipairs(S) do
      o:stage(i + 1)
      T.graph(C, V, P.taylor(n), T.comparestyle(i))
    end
  end)
  for i, n in ipairs(S) do L[i + 1] = { T.comparestyle(i), "$T_{" .. n .. "}$", stage = i + 1 } end
  o:stage(1)
  local p = V:p(P.a, P.c[1])
  o:node("num point", p)
  o:coordinate(C.name .. "-point", p)
  if K.bool(m.labels, false) then T.placed(C, "num iterate label", p, place("P"), "above left", 0.1, "$P$") end
  T.legends(C, V, m, L, true)
  if K.bool(m.statement, false) then
    local s, e = polytex(P.c, P.q, C, d, base(P, C), S[#S])
    T.sentence(C, V.low, #S + 1, "$T_{" .. S[#S] .. "}(x)" .. eq(e) .. s .. "$")
  end
end
T.textknown.numTaylorSteps = "digits;bound;blank;gaps;seed;step;highlight"
T.texts.numTaylorSteps = function(a, m, C)
  local P, d, L = read(a[1], "numTaylorSteps"), T.int(m.digits, 4, 0, 10), {}
  local G = T.gapset(m, P.n + 2)
  local at = T.short(P.a, 4, C.lang)
  local t = P.t
  for k = 0, P.n do
    local v = P.c[k + 1] * factorial(k)
    local s, e = T.short(abs(v) < 1e-12 and 0 or v, d, C.lang)
    local dash = k == 0 and "" or k <= 3 and ("'"):rep(k) or "^{(" .. k .. ")}"
    local tex = k <= 4 and M.tex(t, { lang = C.lang }) or nil
    if tex and (#tex > 60 or tex:find("\\frac{[^+%-]*\\frac")) then tex = nil end
    L[#L + 1] = { "f" .. dash .. "(x)", tex and "=" .. tex .. ",\\quad f" .. dash .. "(" .. at .. ")" .. eq(e) .. (G[k + 1] and "\\numgap{$" .. s .. "$}" or s) or nil }
    if not tex then L[#L] = { "f" .. dash .. "(" .. at .. ")", eq(e) .. (G[k + 1] and "\\numgap{$" .. s .. "$}" or s) } end
    if k < 4 then t = M.diff(t) end
  end
  local s, e = polytex(P.c, P.q, C, d, base(P, C), P.n)
  L[#L + 1] = { "T_{" .. P.n .. "}(x)", eq(e) .. (G[P.n + 2] and "\\numgap{$" .. s .. "$}" or s) }
  if m.bound then                                            -- Restglied nach Lagrange an der Stelle x
    local x = conv(m.bound, P.a + 1)
    local top, n = 0, P.n + 1
    for i = 0, 40 do local c = A.series(P.t, P.a + (x - P.a) * i / 40, n)[n + 1] if finite(c) then top = max(top, abs(c) * factorial(n)) end end
    local r = top * abs(x - P.a) ^ n / factorial(n)
    L[#L + 1] = { "|f(x)-T_{" .. P.n .. "}(x)|", "\\le\\frac{\\max|f^{(" .. n .. ")}|}{" .. n .. "!}\\,|x" .. (P.a == 0 and "" or P.a < 0 and "+" .. at:gsub("%-", "") or "-" .. at) .. "|^{" .. n .. "}\\approx " .. T.errtex(r, C.lang, 0) .. "\\quad\\text{" .. T.say(C, "für", "for") .. " }x=" .. T.short(x, 4, C.lang) }
  end
  return T.stacked(m, L, "4pt")
end
T.textknown.numPade = "digits;blank;gaps;seed;step;highlight"
T.texts.numPade = function(a, m, C)
  local P, d = read(a[1], "numPade"), T.int(m.digits, 5, 0, 10)
  local f, u, v = P.pade(P.num, P.den)
  if not f then return "" end
  local function qs(c) local z = {} for k, x in ipairs(c) do for e = 1, 5040 do local i = floor(x * e + 0.5) if abs(x * e - i) < 1e-10 * e then z[k] = Q.new(i, e) break end end end return z end
  local x = base(P, C)
  local G = T.gapset(m, 1)
  local s, e = polytex(u, qs(u), C, d, x, P.num)
  local t, z = polytex(v, qs(v), C, d, x, P.den)
  local r = "\\frac{" .. s .. "}{" .. t .. "}"
  return T.stacked(m, { { "f(x)", "\\approx R_{" .. P.num .. "," .. P.den .. "}(x)" .. eq(e and z) .. (G[1] and "\\numgap{$\\displaystyle " .. r .. "$}" or "\\displaystyle" .. r) } })
end
-- Verfahren aus "taylor,chebyshev,pade" zu einer Angabe
local function rivals(P, s, C, what)
  local L = {}
  for _, k in ipairs(list(s)) do
    if k == "tschebyscheff" then k = "chebyshev" end
    if k == "taylor" then L[#L + 1] = { "Taylor", P.taylor(P.n) }
    elseif k == "chebyshev" then L[#L + 1] = { T.say(C, "Tschebyscheff", "Chebyshev"), P.chebyshev(P.n) }
    elseif k == "pade" then local f = P.pade(P.num, P.den) if f then L[#L + 1] = { "Padé", f } end
    else warn(what .. ": '" .. k .. "' unbekannt, es gibt taylor, chebyshev und pade") end
  end
  for _, l in ipairs(L) do
    local top = 0
    for i = 0, 400 do local x = P.from + (P.to - P.from) * i / 400 local e = abs(P.f(x) - l[2](x)) if finite(e) then top = max(top, e) end end
    l.top = top
  end
  return L
end
T.known.numApproximation = T.look .. ";show;legend;names"
T.cmd.numApproximation = function(_, m, C, a)
  local P = read(a[2], "numApproximation")
  local L, o = rivals(P, a[1], C, "numApproximation"), C.o
  if #L == 0 then return end
  local errors = (m.show or "error") ~= "function"
  local ys, Z = {}, {}
  for i = 0, 200 do
    local x = P.from + (P.to - P.from) * i / 200
    if errors then for _, l in ipairs(L) do ys[#ys + 1] = l[2](x) - P.f(x) end else ys[#ys + 1] = P.f(x) end
  end
  local V = T.frame(C, m, P.from, P.to, ys, { w = 7, h = 4.5, yname = errors and T.say(C, "Fehler", "error") or nil })
  T.clip(C, V, function()
    if not errors then T.graph(C, V, P.f, "num target function") end
    for i, l in ipairs(L) do o:stage(i) T.graph(C, V, errors and function(x) return l[2](x) - P.f(x) end or l[2], T.comparestyle(i)) end
  end)
  if not errors then Z[1] = { "num target function", "$f$" } end
  for i, l in ipairs(L) do Z[#Z + 1] = { T.comparestyle(i), l[1], stage = i } end
  T.legends(C, V, m, Z, true)
end
T.known.numApproximationTable = "digits;at;names;blank;gaps;seed;row height"
T.cmd.numApproximationTable = function(_, m, C, a)
  local P, d = read(a[2], "numApproximationTable"), T.int(m.digits, 6, 0, 12)
  local L, nm, rows = rivals(P, a[1], C, "numApproximationTable"), list(m.names), {}
  if #L == 0 then return end
  local xs = numbers(m.at)
  local head = { "" }
  for i, x in ipairs(xs) do head[i + 1] = "$x=" .. T.short(x, 3, C.lang) .. "$" end
  head[#head + 1] = T.say(C, "größter Fehler", "largest error")
  local function row(s, f, top)
    local r = { s }
    for i, x in ipairs(xs) do r[i + 1] = m_(T.fixed(f(x), d, C.lang)) end
    r[#r + 1] = top and m_(T.errtex(top, C.lang)) or ""
    rows[#rows + 1] = r
  end
  if #xs > 0 then row("$f$", P.f) end
  for i, l in ipairs(L) do row(nm[i] or l[1], l[2], l.top) end
  T.table(C, m, head, rows, function(_, c) return c == 1 end)
end

------------------------------------------------------------------------
-- CORDIC
------------------------------------------------------------------------
T.known.numCordic = "steps;radius;labels;pos;dist;digits;statement"
T.cmd.numCordic = function(_, m, C, a)
  local w, n, o, place = conv(a[1], 30), T.int(m.steps, 5, 1, 30), C.o, T.places(m)
  if abs(w) > 90 then warn("numCordic: Winkel zwischen -90 und 90 Grad") return end
  local L, k = A.cordic(math.rad(w), n)
  local r, d = R.num(m.radius, 4), T.int(m.digits, 4, 0, 12)
  o:stage(1)
  local t, lo, hi = math.rad(w), 0, 0
  local P = {}
  for i, e in ipairs(L) do local f = sqrt(e.x ^ 2 + e.y ^ 2) P[i] = { r * e.x / f, r * e.y / f } lo, hi = min(lo, P[i][2]), max(hi, P[i][2]) end
  lo, hi = min(lo, r * math.sin(t)) - 0.3, max(hi, r * math.sin(t)) + 0.3
  o:line("num axis,num axis arrow", { 0, 0 }, { r + 0.6, 0 })
  o:line("num axis,num axis arrow", { 0, lo - 0.1 }, { 0, hi + 0.4 })
  local arc = {}
  local s1, s2 = math.asin(max(-1, lo / r)), math.asin(min(1, hi / r))
  for i = 0, 60 do local z = s1 + (s2 - s1) * i / 60 arc[i + 1] = { r * math.cos(z), r * math.sin(z) } end
  o:poly("num unit circle", arc)
  o:line("num target ray", { 0, 0 }, { (r + 0.35) * math.cos(t), (r + 0.35) * math.sin(t) })
  local seen = {}
  for i, p in ipairs(P) do
    o:stage(i)
    o:line("num vector," .. (i == #P and "num compare 1" or "num earlier"), { 0, 0 }, p)
    if K.bool(m.labels, true) then
      local free = true
      for _, q in ipairs(seen) do if abs(q[1] - p[1]) + abs(q[2] - p[2]) < 0.5 then free = false end end
      if free then seen[#seen + 1] = p T.placed(C, "num vector label", p, place(tostring(i - 1)), "right", 0.08, m_(i - 1)) end
    end
  end
  o:coordinate(C.name .. "-end", P[#P])
  if K.bool(m.statement, false) then
    local e = L[#L]
    T.sentence(C, lo - 0.1, #L, "$\\cos " .. T.short(w, 4, C.lang) .. "^\\circ\\approx " .. T.fixed(e.x * k, d, C.lang) .. "$, $\\sin " .. T.short(w, 4, C.lang) .. "^\\circ\\approx " .. T.fixed(e.y * k, d, C.lang) .. "$")
  end
end
T.known.numCordicTable = "steps;digits;blank;gaps;seed;row height;statement"
T.cmd.numCordicTable = function(_, m, C, a)
  local w, n, d, rows = conv(a[1], 30), T.int(m.steps, 8, 1, 40), T.int(m.digits, 4, 0, 12), {}
  local L, k = A.cordic(math.rad(w), n)
  local function v(x) return m_(T.fixed(x, d, C.lang)) end
  for i, e in ipairs(L) do
    rows[i] = { m_(i - 1), i > 1 and (e.d > 0 and "$+$" or "$-$") or "", i > 1 and v(math.deg(e.a)) or "", v(math.deg(e.z)), v(e.x * k), v(e.y * k) }
  end
  local deg = "\\ (^\\circ)$"
  local _, low = T.table(C, m, { "$i$", T.say(C, "Richtung", "direction"), "$\\arctan 2^{1-i}" .. deg, T.say(C, "$\\text{Rest}", "$\\text{rest}") .. deg, "$x_i$", "$y_i$" }, rows, function(i, c) return c == 1 or i == 1 end, { widths = { [3] = 2.6, [4] = 1.6 } })
  if K.bool(m.statement, false) then
    T.sentence(C, low, #rows, "$\\cos " .. T.short(w, 4, C.lang) .. "^\\circ=" .. T.fixed(math.cos(math.rad(w)), d, C.lang) .. "$, $\\sin " .. T.short(w, 4, C.lang) .. "^\\circ=" .. T.fixed(math.sin(math.rad(w)), d, C.lang) .. T.say(C, "$ (genau, gerundet)", "$ (exact, rounded)"))
  end
end

------------------------------------------------------------------------
-- pi und e
------------------------------------------------------------------------
local ctitle = { leibniz = { "Leibniz", "Leibniz" }, euler = { "Euler", "Euler" }, wallis = { "Wallis", "Wallis" }, vieta = { "Vieta", "Vieta" }, machin = { "Machin", "Machin" },
  ["gauss legendre"] = { "Gauß-Legendre", "Gauss-Legendre" }, ramanujan = { "Ramanujan", "Ramanujan" }, limit = { "Grenzwert", "limit" }, series = { "Reihe", "series" }, ["continued fraction"] = { "Kettenbruch", "continued fraction" } }
local cformula = {
  leibniz = "\\pi=4\\left(1-\\frac13+\\frac15-\\frac17+\\cdots\\right)", euler = "\\pi=\\sqrt{6\\left(1+\\frac1{2^2}+\\frac1{3^2}+\\cdots\\right)}",
  wallis = "\\pi=2\\cdot\\frac{2\\cdot2}{1\\cdot3}\\cdot\\frac{4\\cdot4}{3\\cdot5}\\cdot\\frac{6\\cdot6}{5\\cdot7}\\cdots", vieta = "\\pi=2\\cdot\\frac{2}{\\sqrt2}\\cdot\\frac{2}{\\sqrt{2+\\sqrt2}}\\cdot\\frac{2}{\\sqrt{2+\\sqrt{2+\\sqrt2}}}\\cdots",
  machin = "\\pi=16\\arctan\\frac15-4\\arctan\\frac1{239}", ["gauss legendre"] = "a_{n+1}=\\frac{a_n+b_n}{2},\\ b_{n+1}=\\sqrt{a_nb_n},\\ t_{n+1}=t_n-2^n(a_n-a_{n+1})^2,\\ \\pi\\approx\\frac{(a_n+b_n)^2}{4t_n}",
  ramanujan = "\\frac1\\pi=\\frac{2\\sqrt2}{9801}\\sum_{k=0}^{\\infty}\\frac{(4k)!\\,(1103+26390k)}{(k!)^4\\,396^{4k}}",
  limit = "\\mathrm e=\\lim_{n\\to\\infty}\\left(1+\\frac1n\\right)^n", series = "\\mathrm e=1+\\frac1{1!}+\\frac1{2!}+\\frac1{3!}+\\cdots", ["continued fraction"] = "\\mathrm e=[2;1,2,1,1,4,1,1,6,1,\\ldots]",
}
local function constants(s, what)
  local L = {}
  for _, k in ipairs(list(s)) do
    if k == "gauss-legendre" then k = "gauss legendre" end
    if k == "pi" or k == "e" then for _, z in ipairs(A.order) do if A.constant[z].of == k then L[#L + 1] = z end end
    elseif A.constant[k] then L[#L + 1] = k else warn(what .. ": '" .. k .. "' unbekannt; es gibt pi, e, " .. table.concat(A.order, ", ")) end
  end
  return L
end
local function truth(k) return A.constant[k].of == "pi" and pi or math.exp(1) end
T.textknown.numConstantFormula = ""
T.texts.numConstantFormula = function(a, m, C)
  local s = {}
  for i, k in ipairs(constants(a[1], "numConstantFormula")) do s[i] = { "", cformula[k] } end
  return T.stacked(m, s, "4pt")
end
T.known.numConstantTable = "digits;show;names;blank;gaps;seed;row height"
T.cmd.numConstantTable = function(_, m, C, a)
  local L, S, nm, rows = constants(a[1], "numConstantTable"), numbers(a[2]), list(m.names), {}
  local d = T.int(m.digits, 8, 1, 14)
  if #L == 0 or #S == 0 then return end
  local head = { "$n$" }
  for i, k in ipairs(L) do head[i + 1] = nm[i] or ctitle[k][C.lang == "de" and 1 or 2] end
  for i, n in ipairs(S) do
    n = max(1, min(1000000, floor(n)))
    rows[i] = { m_(n) }
    for j, k in ipairs(L) do
      local x = A.constant[k].f(n)
      if m.show == "digits" then rows[i][j + 1] = m_(T.agree(x, truth(k))) elseif m.show == "error" then rows[i][j + 1] = m_(T.errtex(abs(x - truth(k)), C.lang, 1e-15))
      else rows[i][j + 1] = m_(T.correct(C, x, T.fixed(x, d, C.lang), truth(k), d)) end
    end
  end
  local wide = {}
  if not m.show or m.show == "value" then for j = 1, #L do wide[j + 1] = 0.18 * (d + 1) + 0.6 end end
  T.table(C, m, head, rows, function(_, c) return c == 1 end, { widths = wide })
end
T.known.numConstantPlot = "names;width;height;smallest;grid;labels"
T.cmd.numConstantPlot = function(_, m, C, a)
  local L, nm, Z, n = constants(a[1], "numConstantPlot"), list(m.names), {}, T.int(a[2], 12, 2, 60)
  local hi, lo = -99, 0
  for i, k in ipairs(L) do
    Z[i] = { name = nm[i] or ctitle[k][C.lang == "de" and 1 or 2], pts = {} }
    for j = 1, n do
      local e = abs(A.constant[k].f(j) - truth(k))
      if e < 2e-15 then e = 1e-17 end
      Z[i].pts[j] = { j, log10(e) }
      hi, lo = max(hi, log10(e)), min(lo, log10(e))
    end
  end
  if #Z == 0 then return end
  local least = -T.int(m.smallest, 15, 1, 15)
  T.errorplot(C, m, Z, { hi = hi, lo = max(lo, least), least = least, x1 = 1, x2 = n, xname = "$n$", yname = T.say(C, "Fehler", "error") })
end

------------------------------------------------------------------------
-- Schnelles Potenzieren
------------------------------------------------------------------------
T.known.numPowerSteps = "modulus;blank;gaps;seed;row height;statement"
T.cmd.numPowerSteps = function(_, m, C, a)
  local b, e, q = math.tointeger(tonumber(a[1])), math.tointeger(tonumber(a[2])), m.modulus and math.tointeger(tonumber(m.modulus))
  if not b or not e or e < 1 or e > 2 ^ 40 or b < 0 or q and (q < 2 or q > 3e9) then warn("numPowerSteps: natuerliche Zahlen angeben, zum Beispiel {3}{13}; modulus hoechstens 3000000000") return end
  if not q and e * math.log(max(b, 1)) > 43 then warn("numPowerSteps: das Ergebnis ist zu gross, bitte modulus angeben") return end
  local L, rows, k = A.power(b, e, q), {}, 0
  for i, s in ipairs(L) do
    k = 2 * k + s.bit
    rows[i] = { m_(s.bit), m_(k), i == 1 and "" or m_(L[i - 1].result .. "^2" .. (q and "\\equiv " or "=") .. s.square),
      i > 1 and s.bit == 1 and m_(s.square .. "\\cdot " .. b .. (q and "\\equiv " or "=") .. s.result) or "", m_(s.result) }
  end
  local function wide(c) local w = 0 for _, r in ipairs(rows) do w = max(w, T.texwidth(r[c]) + 0.5) end return w end
  local _, low = T.table(C, m, { "Bit", "$k$", T.say(C, "quadrieren", "square"), T.say(C, "mal $" .. b .. "$", "times $" .. b .. "$"), "$" .. b .. "^k" .. (q and "\\bmod " .. q or "") .. "$" }, rows, function(i, c) return c <= 2 or i == 1 end,
    { widths = { [3] = wide(3), [4] = wide(4), [5] = q and 2.2 or nil } })
  if K.bool(m.statement, false) then
    local count = -1
    for i, s in ipairs(L) do count = count + 1 + (i > 1 and s.bit or 0) end
    T.sentence(C, low, #rows, "$" .. b .. "^{" .. e .. "}" .. (q and "\\equiv " or "=") .. L[#L].result .. (q and "\\pmod{" .. q .. "}" or "") .. "$, " .. count .. T.say(C, count == 1 and " Multiplikation statt " or " Multiplikationen statt ", count == 1 and " multiplication instead of " or " multiplications instead of ") .. e - 1)
  end
end

------------------------------------------------------------------------
-- Pseudozufallszahlen
------------------------------------------------------------------------
local rkeys = D.set("a;c;m;seed")
local function generator(s, n, what)
  local p = K.parse(s)
  for _, it in ipairs(p.order) do if it.v == nil or not rkeys[it.k] then warn(what .. ": Angabe '" .. it.raw .. "' unbekannt") end end
  local function get(k, z) return math.tointeger(conv(p.map[k], z)) or z end
  local u, c, q, x = get("a", 5), get("c", 3), get("m", 16), get("seed", 1)
  if q < 2 or q > 2 ^ 31 or u < 0 or c < 0 or x < 0 or u > 2 ^ 31 then warn(what .. ": a, c, seed nicht negativ und m zwischen 2 und 2^31") u, c, q, x = 5, 3, 16, 1 end
  local L, period, start = A.lcg(u, c, q, x, n)
  return { L = L, period = period, start = start, a = u, c = c, m = q }
end
local function randomline(G, C)
  return "$x_{n+1}=(" .. G.a .. "\\,x_n" .. (G.c > 0 and "+" .. G.c or "") .. ")\\bmod " .. G.m .. "$" .. (G.period and T.say(C, ", Periode $", ", period $") .. G.period .. "$" or "")
end
T.known.numRandom = "count;columns;fractions;digits;blank;gaps;seed;row height;statement"
T.cmd.numRandom = function(_, m, C, a)
  local n, d = T.int(m.count, 16, 1, 400), T.int(m.digits, 3, 0, 10)
  local G = generator(a[1], n, "numRandom")
  local cols, rows = T.int(m.columns, min(n, 8), 1, 25), {}
  local frac = K.bool(m.fractions, false)
  for k = 1, n do
    local r = floor((k - 1) / cols) + 1
    rows[r] = rows[r] or {}
    rows[r][#rows[r] + 1] = m_(frac and T.fixed(G.L[k] / G.m, d, C.lang) or G.L[k])
  end
  while #rows[#rows] < #rows[1] do table.insert(rows[#rows], "") end
  local _, low = T.table(C, m, nil, rows, function(i, c) return i == 1 and c == 1 end)
  if K.bool(m.statement, false) then T.sentence(C, low, #rows, randomline(G, C)) end
end
T.known.numRandomPlot = "count;width;height;ticks;y ticks;grid;statement"
T.cmd.numRandomPlot = function(_, m, C, a)
  local n = T.int(m.count, 300, 2, 3000)
  local G = generator(a[1], n + 1, "numRandomPlot")
  if G.period and G.period < n then n = min(n, G.period + (G.start or 0)) end
  local V = T.frame(C, setmetatable({ range = "0:" .. G.m, domain = "0:" .. G.m }, { __index = m }), 0, G.m, {}, { w = 5, square = true, xname = "$x_n$", yname = "$x_{n+1}$" })
  for k = 1, n do C.o:stage(1 + floor(4 * (k - 1) / n)) C.o:node("num generator point", V:p(G.L[k], G.L[k + 1])) end
  if K.bool(m.statement, false) then T.sentence(C, V.low, 5, randomline(G, C)) end
end

------------------------------------------------------------------------
-- Schnelle Fourier-Transformation
------------------------------------------------------------------------
local function values(s, what)
  local L = numbers(s)
  local n, k = #L, 1
  while k < n do k = 2 * k end
  if n < 2 or n > 64 then warn(what .. ": 2 bis 64 Werte angeben") return nil end
  if k ~= n then warn(what .. ": die Zahl der Werte ist keine Zweierpotenz, es kommen Nullen dazu") end
  for i = n + 1, k do L[i] = 0 end
  return L, k
end
local function complex(z, d, C)
  local a, b = abs(z[1]) < 1e-12 and 0 or z[1], abs(z[2]) < 1e-12 and 0 or z[2]
  local s = T.short(a, d, C.lang)
  local t = T.short(abs(b), d, C.lang)
  if t == "0" then return s end
  t = (t == "1" and "" or t) .. "\\mathrm i"
  return s == "0" and (b < 0 and "-" or "") .. t or s .. (b < 0 and "-" or "+") .. t
end
T.known.numButterfly = "width;row height;twiddles;values;digits"
T.cmd.numButterfly = function(_, m, C, a)
  local o, L, n = C.o, nil, nil
  if m.values then L, n = values(m.values, "numButterfly") if not L then return end else n = T.int(a[1], 8, 2, 32) end
  local k = 0
  while 2 ^ k < n do k = k + 1 end
  n = floor(2 ^ k)
  local x = {}
  for i = 1, n do x[i] = { L and L[i] or 0, 0 } end
  local S, order = A.fft(x)
  local d = T.int(m.digits, 2, 0, 8)
  local w, h = R.num(m.width, 2.4 * k), R.num(m["row height"], 0.6)
  local sw = w / k
  local function Y(i) return -i * h end
  o:stage(1)
  for i = 0, n - 1 do
    o:node("num butterfly label, anchor=east", { -0.15, Y(i) }, "$x_{" .. order[i + 1] .. "}" .. (L and "=" .. T.short(L[order[i + 1] + 1], d, C.lang) or "") .. "$")
    o:node("num butterfly node", { 0, Y(i) })
  end
  for s = 1, k do
    local g = floor(2 ^ (s - 1))
    o:stage(s + 1)
    local x1, x2 = (s - 1) * sw, s * sw
    local mid, last = x1 + 0.3 * sw, x2 - 0.02 * sw
    for i = 0, n - 1 do
      if floor(i / g) % 2 == 0 then
        local j, e = i + g, i % g * floor(n / (2 * g))
        o:line("num butterfly line", { x1, Y(i) }, { x2, Y(i) })
        o:line("num butterfly line", { x1, Y(j) }, { x2, Y(j) })
        o:line("num butterfly sum", { mid, Y(i) }, { last, Y(j) })
        o:line("num butterfly sum", { mid, Y(j) }, { last, Y(i) })
        if K.bool(m.twiddles, true) and e > 0 then o:node("num butterfly factor", { x1 + 0.15 * sw, Y(j) }, "$W^{" .. e .. "}$") end
        o:node("num butterfly minus, anchor=north east", { x2 - 0.05 * sw, Y(j) - 0.02 }, "$-$")
      end
    end
    for i = 0, n - 1 do o:node("num butterfly node", { x2, Y(i) }) end
  end
  o:stage(k + 2)
  for i = 0, n - 1 do o:node("num butterfly label, anchor=west", { w + 0.15, Y(i) }, "$X_{" .. i .. "}" .. (L and "=" .. complex(S[k][i + 1], d, C) or "") .. "$") end
  o:track(w + (L and 2.4 or 0.8), 0)
end
T.known.numFourierTable = "stages;digits;blank;gaps;seed;row height"
T.cmd.numFourierTable = function(_, m, C, a)
  local L, n = values(a[1], "numFourierTable")
  if not L then return end
  local x, d, rows = {}, T.int(m.digits, 3, 0, 10), {}
  for i = 1, n do x[i] = { L[i], 0 } end
  local S, order, k = A.fft(x)
  local all = K.bool(m.stages, true)
  local head = { "$k$", "$x_k$" }
  if all then head[3] = T.say(C, "umsortiert", "reordered") for s = 1, k - 1 do head[#head + 1] = T.say(C, "Stufe ", "stage ") .. s end end
  head[#head + 1], head[#head + 2] = "$X_k$", "$|X_k|$"
  for i = 1, n do
    local r = { m_(i - 1), m_((T.short(L[i], d, C.lang))) }
    if all then for s = 0, k - 1 do r[#r + 1] = m_(complex(S[s][i], d, C)) end end
    local z = S[k][i]
    r[#r + 1], r[#r + 2] = m_(complex(z, d, C)), m_((T.short(sqrt(z[1] ^ 2 + z[2] ^ 2), d, C.lang)))
    rows[i] = r
  end
  T.table(C, m, head, rows, function(_, c) return c <= 2 end)
end
T.known.numFourierCost = "blank;gaps;seed;row height"
T.cmd.numFourierCost = function(_, m, C, a)
  local rows = {}
  for i, n in ipairs(numbers(a[1])) do
    local k = 0
    while 2 ^ k < n do k = k + 1 end
    n = 2 ^ k
    local function big(v) return v < 1e6 and tostring(floor(v)) or T.sci(v, 1, C.lang) end
    rows[i] = { m_(big(n)), m_(big(n * n)), m_(big(n / 2 * k)), m_((T.short(2 * n / max(k, 1), 0, C.lang))) }
  end
  if #rows == 0 then warn("numFourierCost: Laengen angeben") return end
  T.table(C, m, { "$n$", T.say(C, "direkt $n^2$", "direct $n^2$"), T.say(C, "schnell $\\frac n2\\log_2n$", "fast $\\frac n2\\log_2n$"), T.say(C, "Faktor", "factor") }, rows, function(_, c) return c == 1 end, { widths = { [3] = 2.9 }, headheight = 0.75 })
end

------------------------------------------------------------------------
-- Einzelne Werte
------------------------------------------------------------------------
function T.functionsquantity(spec, what, C)
  local P = read(spec, "numValue")
  local k, x = K.trim(what):match("^(%a+)%s*(.*)$")
  if k == "coefficient" then return P.c[(tonumber(x) or 0) + 1] or 0 end
  local v = conv(x ~= "" and x or nil, P.a)
  if k == "value" then return P.taylor(P.n)(v) elseif k == "f" then return P.f(v) elseif k == "error" then return abs(P.taylor(P.n)(v) - P.f(v)) end
  warn("numValue: Groesse '" .. what .. "' unbekannt")
  return 0
end
end
