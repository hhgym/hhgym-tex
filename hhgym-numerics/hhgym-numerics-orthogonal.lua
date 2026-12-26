-- hhgym-numerics-orthogonal.lua -- Gram-Schmidt-Verfahren und orthogonale Funktionen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Gerechnet wird in hhgym-base-orthogonal.lua.
-- Vektoren: "3,1;1,2" (ein Vektor je Abschnitt). Systeme: "legendre", "jacobi, alpha=1, beta=2".
-- Entwicklungen: "f=abs(x), basis=legendre, terms=5, from=-1, to=1" oder "data={..}, basis=discrete".
return function(T)
local K, D, R, M, warn, N = T.K, T.D, T.R, T.M, T.warn, T.N
local O = require("hhgym-base-orthogonal")
local Q = require("hhgym-base-rational")
local X = require("hhgym-base-matrix")
local max, min, abs, floor, sqrt, pi = math.max, math.min, math.abs, math.floor, math.sqrt, math.pi
local m_, conv, numbers, eq, list = T.math, T.number, T.numbers, T.eq, T.list
local function log10(x) return math.log(x, 10) end

------------------------------------------------------------------------
-- Vektoren
------------------------------------------------------------------------
local function vectors(s, what, dims)
  local V, err = X.parse(s)
  if not V then warn(what .. ": " .. err) return nil end
  for _, v in ipairs(V) do if #v ~= #V[1] then warn(what .. ": alle Vektoren brauchen gleich viele Koordinaten") return nil end end
  if dims and not dims[#V[1]] then warn(what .. ": nur fuer Vektoren mit 2 oder 3 Koordinaten") return nil end
  return V
end
local function column(v, C, d, dec) local A = {} for i, x in ipairs(v) do A[i] = { x } end return T.matrix(A, C, d, { decimals = dec }) end
-- Wurzel eines Bruchs als Text: 3, \sqrt{5}, \frac{\sqrt{6}}{2}
local function roottext(q, d, C, dec)
  if dec or not Q.exact(q) then return (T.short(sqrt(Q.value(q)), d, C.lang)), false end
  local n, k = q.n * q.d, 1                                  -- sqrt(n/d) = sqrt(n d)/d
  local i = 2
  while i * i <= n and i < 2000 do if n % (i * i) == 0 then n, k = n // (i * i), k * i else i = i + 1 end end
  local z = Q.new(k, q.d)
  if n == 1 then return T.entry(z, d, C.lang), true end
  local s = (z.n == 1 and "" or z.n) .. "\\sqrt{" .. n .. "}"
  return z.d == 1 and s or "\\frac{" .. s .. "}{" .. z.d .. "}", true
end
T.textknown.numGramSchmidt = "normalize;formula;decimals;digits;blank;gaps;seed;step;highlight"
T.texts.numGramSchmidt = function(a, m, C)
  local V = vectors(a[1], "numGramSchmidt")
  if not V then return "" end
  local d, dec = T.int(m.digits, 4, 0, 10), K.bool(m.decimals, false)
  local L, Z, at = O.gramschmidt(V), {}, 0
  local G = T.gapset(m, #V * (K.bool(m.normalize, false) and 2 or 1))
  local function gap(s) at = at + 1 return G[at] and "\\numgap{$" .. s .. "$}" or s end
  for k, l in ipairs(L) do
    local u = "\\vec u_{" .. k .. "}"
    local s, t = "\\vec v_{" .. k .. "}", column(l.v, C, d, dec)
    for j = 1, k - 1 do
      if l.c[j] then
        s = s .. "-\\frac{\\langle\\vec v_{" .. k .. "},\\vec u_{" .. j .. "}\\rangle}{\\langle\\vec u_{" .. j .. "},\\vec u_{" .. j .. "}\\rangle}\\,\\vec u_{" .. j .. "}"
        t = t .. "-\\frac{" .. T.entry(l.z[j], d, C.lang, true) .. "}{" .. T.entry(L[j].n, d, C.lang, true) .. "}" .. column(L[j].u, C, d, dec)
      end
    end
    if k > 1 and K.bool(m.formula, true) then Z[#Z + 1] = { u, "=" .. s } u = "" end
    Z[#Z + 1] = { u, "=" .. (k > 1 and t .. "=" or "") .. gap(column(l.u, C, d, dec)) }
    if abs(Q.value(l.n)) < 1e-12 then Z[#Z][2] = Z[#Z][2] .. "\\quad\\text{" .. T.say(C, "(abhängig von den vorigen)", "(dependent on the previous ones)") .. "}" end
  end
  if K.bool(m.normalize, false) then
    for k, l in ipairs(L) do
      if Q.value(l.n) > 1e-12 then
        local whole = dec or not Q.exact(l.n) or l.n.d == 1  -- sonst Wurzel aus dem Kehrwert als Faktor
        local r, exact = roottext(whole and l.n or 1 / l.n, d, C, dec)
        Z[#Z + 1] = { "\\vec e_{" .. k .. "}", "=\\frac{\\vec u_{" .. k .. "}}{|\\vec u_{" .. k .. "}|}" .. (exact and "=" or "\\approx ") .. (r == "1" and "" or whole and "\\frac{1}{" .. r .. "}" or r) .. gap(column(l.u, C, d, dec)) }
      end
    end
  end
  return T.stacked(m, Z, "6pt")
end
local function floats(v) local r = {} for i, x in ipairs(v) do r[i] = Q.value(x) end return r end
local function rightangle(o, p, q, r, l)                     -- Winkelzeichen bei p zwischen q und r (Punkte der Zeichenebene)
  local a, b = { q[1] - p[1], q[2] - p[2] }, { r[1] - p[1], r[2] - p[2] }
  local s, t = sqrt(a[1] ^ 2 + a[2] ^ 2), sqrt(b[1] ^ 2 + b[2] ^ 2)
  if s < 0.3 or t < 0.3 then return end
  s, t = l / s, l / t
  o:poly("num right angle", { { p[1] + a[1] * s, p[2] + a[2] * s }, { p[1] + a[1] * s + b[1] * t, p[2] + a[2] * s + b[2] * t }, { p[1] + b[1] * t, p[2] + b[2] * t } })
end
T.known.numGramSchmidtPlot = "domain;range;width;height;ticks;y ticks;grid;view;axes;normalize;projections;labels;pos;dist"
T.cmd.numGramSchmidtPlot = function(_, m, C, a)
  local V = vectors(a[1], "numGramSchmidtPlot", { [2] = true, [3] = true })
  if not V then return end
  local n, o, place = #V[1], C.o, T.places(m)
  if #V > n then warn("numGramSchmidtPlot: hoechstens so viele Vektoren wie Koordinaten") return end
  local L = O.gramschmidt(V)
  local v, u, pts = {}, {}, {}
  for k, l in ipairs(L) do v[k], u[k] = floats(l.v), floats(l.u) pts[#pts + 1] = v[k] pts[#pts + 1] = u[k] end
  local W, p2 = nil, nil
  if n == 2 then W = T.plane(C, m, pts) p2 = function(p) return W:p(p[1], p[2]) end
  else p2 = T.space(C, m, pts, 1, 6).p end
  local labels = K.bool(m.labels, true)
  local zero = {} for c = 1, n do zero[c] = 0 end
  local function label(p, key, s)
    if not labels then return end
    local q, z = p2(p), p2(zero)
    local x, y = q[1] - z[1], q[2] - z[2]
    T.placed(C, "num vector label", q, place(key), abs(y) < 0.12 and "below" or abs(x) > abs(y) and (x > 0 and "right" or "left") or y > 0 and "above" or "below", 0.1, s)
  end
  local at = 1
  for k, l in ipairs(L) do
    o:stage(at)
    o:line("num vector,num given vector", p2(zero), p2(v[k]))
    label(v[k], "v" .. k, k == 1 and "$\\vec v_1=\\vec u_1$" or "$\\vec v_{" .. k .. "}$")
    if k > 1 then
      if K.bool(m.projections, true) then                    -- von v zum Bild auf dem schon fertigen Teil
        o:stage(at + 1)
        local f = {}
        for c = 1, n do f[c] = v[k][c] - u[k][c] end
        o:line("num projection line", p2(v[k]), p2(f))
        o:line("num projection line", p2(v[k]), p2(u[k]))
        o:node("num projection point", p2(f))
        local s = 0 for c = 1, n do s = s + f[c] ^ 2 end
        if s > 1e-9 then
          if n == 3 then o:line("num projection line", p2(zero), p2(f)) end
          rightangle(o, p2(f), p2(v[k]), p2(zero), 0.2)
        end
      end
      o:stage(at + 2)
      o:line("num vector,num orthogonal vector", p2(zero), p2(u[k]))
      if abs(Q.value(l.n)) > 1e-12 then label(u[k], "u" .. k, "$\\vec u_{" .. k .. "}$") end
      at = at + 2
    else at = at + 1 end
  end
  if K.bool(m.normalize, false) then
    o:stage(at + 1)
    for k, l in ipairs(L) do
      local r = sqrt(max(1e-12, Q.value(l.n)))
      local e = {}
      for c = 1, n do e[c] = u[k][c] / r end
      o:line("num vector,num unit vector", p2(zero), p2(e))
      label(e, "e" .. k, "$\\vec e_{" .. k .. "}$")
    end
  end
end
T.known.numProjection = "domain;range;width;height;ticks;y ticks;grid;view;axes;labels;pos;dist;digits;statement"
T.cmd.numProjection = function(_, m, C, a)
  local V, U = vectors(a[1], "numProjection", { [2] = true, [3] = true }), vectors(a[2], "numProjection", { [2] = true, [3] = true })
  if not V or not U or #V[1] ~= #U[1] or #U >= #U[1] then warn("numProjection: ein Vektor und eine Gerade oder (im Raum) eine Ebene") return end
  local n, o, d, place = #V[1], C.o, T.int(m.digits, 3, 0, 10), T.places(m)
  local G = O.gramschmidt(U)
  local f = {}
  for c = 1, n do f[c] = Q.new(0) end
  for _, g in ipairs(G) do
    if Q.value(g.n) > 1e-12 then local k = O.vdot(V[1], g.u) / g.n for c = 1, n do f[c] = f[c] + k * g.u[c] end end
  end
  local v, w, zero, r = floats(V[1]), floats(f), {}, nil
  for c = 1, n do zero[c] = 0 local z = V[1][c] - f[c] r = r and r + z * z or z * z end
  local pts, u = { v, w }, {}
  for i, g in ipairs(G) do
    u[i] = floats(g.u)
    local l, k = 0, 0
    for c = 1, n do l = l + u[i][c] ^ 2 k = k + w[c] ^ 2 end
    local s = 1.25 * sqrt(max(k, 1e-9) / max(l, 1e-12))
    for c = 1, n do u[i][c] = u[i][c] * s end
  end
  local p2, low, left
  if n == 2 then
    local W = T.plane(C, m, { v, w, u[1] })
    p2, low = function(p) return W:p(p[1], p[2]) end, W.low
    local function reach(z)                                  -- so weit geht die Gerade in Richtung z im Fenster
      local t = 1e9
      if z * u[1][1] > 1e-12 then t = min(t, W.x2 / (z * u[1][1])) elseif z * u[1][1] < -1e-12 then t = min(t, W.x1 / (z * u[1][1])) end
      if z * u[1][2] > 1e-12 then t = min(t, W.y2 / (z * u[1][2])) elseif z * u[1][2] < -1e-12 then t = min(t, W.y1 / (z * u[1][2])) end
      return { z * t * u[1][1], z * t * u[1][2] }
    end
    o:line("num subspace line", p2(reach(-1)), p2(reach(1)))
  else
    local c4 = {}
    if #u == 2 then
      for i, s in ipairs { { 1, 1 }, { 1, -1 }, { -1, -1 }, { -1, 1 } } do c4[i] = {} for c = 1, 3 do c4[i][c] = 0.9 * (s[1] * u[1][c] + s[2] * u[2][c]) end pts[#pts + 1] = c4[i] end
    else pts[3] = u[1] end
    local S = T.space(C, m, pts, 1, 6)
    p2, low, left = S.p, S.low, S.left
    if #u == 2 then o:poly("num subspace", { p2(c4[1]), p2(c4[2]), p2(c4[3]), p2(c4[4]) }, true)
    else local g = {} for c = 1, 3 do g[c] = -0.3 * u[1][c] end o:line("num subspace line", p2(g), p2(u[1])) end
  end
  o:line("num vector,num given vector", p2(zero), p2(v))
  o:stage(2)
  o:line("num projection line", p2(v), p2(w))
  rightangle(o, p2(w), p2(v), p2(zero), 0.2)
  o:stage(3)
  o:line("num vector,num orthogonal vector", p2(zero), p2(w))
  o:coordinate(C.name .. "-foot", p2(w))
  if K.bool(m.labels, true) then
    local q, z = p2(v), p2(w)
    T.placed(C, "num vector label", q, place("v"), q[2] >= z[2] and "above" or "below", 0.1, "$\\vec v$")
    T.placed(C, "num vector label", z, place("p"), q[2] >= z[2] and "below right" or "above right", 0.08, "$\\vec p$")
  end
  if K.bool(m.statement, false) then
    local s = {}
    for c = 1, n do s[c] = T.entry(f[c], d, C.lang) end
    local t, exact = roottext(r, d, C)
    T.sentence(C, low, 4, "$\\vec p=(" .. table.concat(s, "\\,|\\,") .. ")$, " .. T.say(C, "Abstand $", "distance $") .. t .. (t:find("sqrt") and "\\approx " .. T.short(sqrt(Q.value(r)), d, C.lang) or "") .. "$", left)
  end
end
T.known.numGramSchmidtLoss = "names;width;height;smallest;grid;labels"
T.cmd.numGramSchmidtLoss = function(_, m, C, a)
  local n, nm = T.int(a[1], 10, 3, 20), list(m.names)
  local L, lo, hi = { { name = nm[1] or T.say(C, "klassisch", "classical"), pts = {} }, { name = nm[2] or T.say(C, "modifiziert", "modified"), pts = {} } }, 0, -99
  for k = 2, n do
    for i, e in ipairs { O.loss(k) } do
      local y = log10(max(e, 1e-17))
      L[i].pts[k - 1] = { k, y }
      lo, hi = min(lo, y), max(hi, y)
    end
  end
  T.errorplot(C, m, L, { hi = hi, lo = lo, least = -17, x1 = 2, x2 = n, xname = "$n$", yname = T.say(C, "Fehler", "error") })
end

------------------------------------------------------------------------
-- Gram-Schmidt fuer Funktionen
------------------------------------------------------------------------
-- Polynom aus Bruechen mit gemeinsamem Nenner
local function polytex(c, C, d, dec)
  local n = #c
  while n > 1 and abs(Q.value(c[n])) < 1e-11 do n = n - 1 end
  local den = 1
  for i = 1, n do if dec or not Q.exact(c[i]) then den = nil break end den = den // Q.gcd(den, c[i].d) * c[i].d if den > 1e12 then den = nil break end end
  local s, terms = "", 0
  for i = n, 1, -1 do
    local v = c[i]
    if abs(Q.value(v)) > 1e-11 or n == 1 then
      local neg = Q.value(v) < 0
      local t
      if den then t = tostring(abs(floor(v.n * (den // v.d)))) else t = (T.short(abs(Q.value(v)), d, C.lang)) end
      local x = i == 1 and "" or i == 2 and "x" or "x^{" .. i - 1 .. "}"
      if t == "1" and x ~= "" then t = "" end
      s = s .. (neg and "-" or s ~= "" and "+" or "") .. t .. x
      terms = terms + 1
    end
  end
  if den and den > 1 then
    if terms > 1 then return "\\frac{1}{" .. den .. "}\\left(" .. s .. "\\right)", 2 end
    if s:sub(1, 1) == "-" then return "-\\frac{" .. s:sub(2) .. "}{" .. den .. "}", 1 end
    return "\\frac{" .. s .. "}{" .. den .. "}", 1
  end
  return s, terms
end
local function edge(s, default)
  s = K.trim(s or "")
  if s:find("^%-?inf") or s:find("infty") then return s:sub(1, 1) == "-" and -math.huge or math.huge end
  return conv(s ~= "" and s or nil, default), Q.parse(s)
end
local function polymul(p, q) local r = {} for i = 1, #p + #q - 1 do r[i] = Q.new(0) end for i, a in ipairs(p) do for j, b in ipairs(q) do r[i + j - 1] = r[i + j - 1] + a * b end end return r end
T.textknown.numGramSchmidtFunctions = "interval;weight;formula;decimals;digits;blank;gaps;seed;step;highlight"
T.texts.numGramSchmidtFunctions = function(a, m, C)
  local what = "numGramSchmidtFunctions"
  local d, dec = T.int(m.digits, 4, 0, 10), K.bool(m.decimals, false)
  local F = {}
  for i, s in ipairs(list(a[1])) do
    local t, err = M.parse(s)
    if not t then warn(what .. ": " .. err) return "" end
    F[i] = { f = M.compile(t), tex = M.tex(t, { lang = C.lang }), poly = M.poly(t) }
  end
  if #F == 0 or #F > 8 then warn(what .. ": 1 bis 8 Funktionen angeben, zum Beispiel {1,x,x^2}") return "" end
  local u, v = tostring(K.stripbraces(m.interval or "-1:1")):match("^(.-):(.*)$")
  local lo, ql = edge(u, -1)
  local hi, qh = edge(v, 1)
  local wt, w = M.parse(m.weight or "1"), nil
  if not wt then warn(what .. ": weight nicht lesbar") return "" end
  local wf, wp = M.compile(wt), M.poly(wt)
  local exact = ql and qh and wp and true
  for _, f in ipairs(F) do if not f.poly then exact = false end end
  local inner, sub, V
  if exact then
    inner = function(p, q)
      local r, s, x, y = polymul(polymul(p, q), wp), Q.new(0), ql, qh
      for i, c in ipairs(r) do s = s + c * (y - x) / i x, y = x * ql, y * qh end
      return s
    end
    sub = function(p, c, q) local r = {} for i = 1, max(#p, #q) do r[i] = (p[i] or Q.new(0)) - c * (q[i] or Q.new(0)) end return r end
    V = {} for i, f in ipairs(F) do V[i] = f.poly end
  else                                                       -- Werte an den Stuetzstellen, dazu die Polynomkoeffizienten
    local P
    if lo == -math.huge and hi == math.huge then P = O.panels(-14, 14, 160)
    elseif hi == math.huge then P = {} for i, p in ipairs(O.panels(0, 12, 160)) do P[i] = { lo + p[1] ^ 2, 2 * p[1] * p[2] } end
    elseif lo == -math.huge then P = {} for i, p in ipairs(O.panels(0, 12, 160)) do P[i] = { hi - p[1] ^ 2, 2 * p[1] * p[2] } end
    else P = {} for i, p in ipairs(O.panels(0, pi, 96)) do P[i] = { (lo + hi) / 2 - (hi - lo) / 2 * math.cos(p[1]), (hi - lo) / 2 * math.sin(p[1]) * p[2] } end end
    w = {}
    for i, p in ipairs(P) do w[i] = p[2] * wf(p[1]) if not T.finite(w[i]) then w[i] = 0 end end
    V = {}
    local all = true
    for _, f in ipairs(F) do if not f.poly then all = false end end
    for i, f in ipairs(F) do V[i] = { c = all and floats(f.poly) } for j, p in ipairs(P) do V[i][j] = f.f(p[1]) end end
    inner = function(p, q) local s = 0 for i = 1, #w do s = s + w[i] * p[i] * q[i] end return abs(s) < 1e-11 and 0 or s end
    sub = function(p, c, q)
      local r = {}
      for i = 1, #w do r[i] = p[i] - c * q[i] end
      if p.c then r.c = {} for i = 1, max(#p.c, #q.c) do r.c[i] = (p.c[i] or 0) - c * (q.c[i] or 0) end end
      return r
    end
  end
  local L, Z = O.gramschmidt(V, inner, sub), {}
  local G = T.gapset(m, #L)
  for k, l in ipairs(L) do
    local p, s, t = "p_{" .. k - 1 .. "}", F[k].tex, F[k].tex
    local rounded = false
    for j = 1, k - 1 do
      if l.c[j] then
        s = s .. "-\\frac{\\langle " .. F[k].tex .. ",p_{" .. j - 1 .. "}\\rangle}{\\langle p_{" .. j - 1 .. "},p_{" .. j - 1 .. "}\\rangle}\\,p_{" .. j - 1 .. "}"
        if abs(Q.value(l.c[j])) > 1e-11 then
          local e, x = T.entry(l.c[j], d, C.lang, dec), nil
          if type(l.c[j]) == "number" then _, x = T.short(abs(l.c[j]), d, C.lang) if not x then rounded = true end end
          if e:sub(1, 1) == "-" then t = t .. "+" .. e:sub(2) else t = t .. "-" .. e end
          t = t:gsub("([+-])1$", "%1") .. (t:find("[+-]1$") and "" or "\\,") .. "p_{" .. j - 1 .. "}"
        end
      end
    end
    local c = exact and l.u or l.u.c
    if c then local r = {} for i, z in ipairs(c) do r[i] = Q.lift(z) end c = polytex(r, C, d, dec) end
    local shown = p
    if k > 1 and K.bool(m.formula, true) then Z[#Z + 1] = { shown, "=" .. s } shown = "" end
    local function g(x) return G[k] and "\\numgap{$" .. x .. "$}" or x end
    if c and t ~= F[k].tex then Z[#Z + 1] = { shown, (rounded and "\\approx " or "=") .. t .. (rounded and "\\approx " or "=") .. g(c) } else Z[#Z + 1] = { shown, (rounded and "\\approx " or "=") .. g(c or t) } end
  end
  return T.stacked(m, Z, "4pt")
end

------------------------------------------------------------------------
-- Eingebaute Funktionensysteme
------------------------------------------------------------------------
local title = { legendre = { "Legendre", "Legendre" }, chebyshev = { "Tschebyscheff", "Chebyshev" }, ["chebyshev 2"] = { "Tschebyscheff 2. Art", "Chebyshev, 2nd kind" },
  gegenbauer = { "Gegenbauer", "Gegenbauer" }, jacobi = { "Jacobi", "Jacobi" }, hermite = { "Hermite", "Hermite" }, ["hermite function"] = { "Hermite-Funktionen", "Hermite functions" },
  laguerre = { "Laguerre", "Laguerre" }, discrete = { "diskrete Polynome", "discrete polynomials" }, fourier = { "Fourier", "Fourier" }, sine = { "Sinusreihe", "sine series" },
  cosine = { "Kosinusreihe", "cosine series" }, bessel = { "Bessel", "Bessel" }, haar = { "Haar", "Haar" }, walsh = { "Walsh", "Walsh" } }
local alias = { tschebyscheff = "chebyshev", ["chebyshev 1"] = "chebyshev", ultraspherical = "gegenbauer", gram = "discrete" }
local basiskeys = D.set("alpha;beta;order;points")
local memo = {}
local function system(spec, what, fallback)
  spec = K.stripbraces(K.trim(spec or ""))
  if memo[spec] then return memo[spec] end
  local p, name = K.parse(spec), nil
  for _, it in ipairs(p.order) do
    local w = alias[it.k] or it.k
    if it.v == nil and title[w] then name = w elseif not basiskeys[it.k] then warn(what .. ": Angabe '" .. it.raw .. "' unbekannt; Systeme: " .. table.concat(O.names, ", ")) end
  end
  if p.map.points then p.map.points = conv(p.map.points, 11) end
  if p.map.order then p.map.order = conv(p.map.order, 0) end
  local B = O.basis(name or fallback or "legendre", p.map)
  memo[spec] = B
  return B
end
T.orthogonalsystem = system
local function symbol(B, n, C)                               -- Name der n-ten Funktion
  local k = "_{" .. n .. "}"
  local function par(v) return T.entry(v, 3, C.lang) end
  if B.name == "legendre" then return "P" .. k elseif B.name == "chebyshev" then return "T" .. k elseif B.name == "chebyshev 2" then return "U" .. k
  elseif B.name == "gegenbauer" then return "C" .. k .. "^{(" .. par(B.alpha) .. ")}"
  elseif B.name == "jacobi" then return "P" .. k .. "^{(" .. par(B.alpha) .. (C.lang == "de" and ";" or ",") .. par(B.beta) .. ")}"
  elseif B.name == "hermite" then return "H" .. k elseif B.name == "hermite function" then return "h" .. k
  elseif B.name == "laguerre" then return "L" .. k .. (Q.value(B.alpha) ~= 0 and "^{(" .. par(B.alpha) .. ")}" or "")
  elseif B.name == "discrete" then return "G" .. k elseif B.name == "haar" then return "\\psi" .. k elseif B.name == "walsh" then return "w" .. k
  elseif B.name == "bessel" then return "J_{" .. B.order .. "}(j_{" .. B.order .. "," .. n .. "}\\,x)" end
  local i = B.name == "fourier" and (n + 1) // 2 or n
  if i == 0 then return "1" end
  return ((B.name == "sine" or B.name == "fourier" and n % 2 == 0) and "\\sin" or "\\cos") .. "(" .. (i == 1 and "" or i) .. "x)"
end
local function selection(v, B, count)                        -- "0:4" oder "0,2,5"
  local L = {}
  if v then
    local s = K.stripbraces(tostring(v))
    local i, j = s:match("^%s*(%d+)%s*:%s*(%d+)%s*$")
    if i then for k = tonumber(i), tonumber(j) do L[#L + 1] = k end else for k, x in ipairs(numbers(s)) do L[k] = floor(x) end end
  else for k = 1, count do L[k] = B.first + k - 1 end end
  local Z = {}
  for _, k in ipairs(L) do if k >= B.first and k <= 40 and (not B.last or k <= B.last) then Z[#Z + 1] = k end end
  return Z
end
local function sampled(B, f, x1, x2)                         -- Punkte der Kurve; Spruenge bei Treppenfunktionen
  local P = {}
  if B.jumps then
    local last
    for i = 0, 127 do
      local y = f(x1 + (x2 - x1) * (i + 0.5) / 128)
      if last ~= y then P[#P + 1] = { x1 + (x2 - x1) * i / 128, last or y } P[#P + 1] = { x1 + (x2 - x1) * i / 128, y } end
      last = y
    end
    P[#P + 1] = { x2, last }
  else for i = 0, 240 do local x = x1 + (x2 - x1) * i / 240 P[i + 1] = { x, f(x) } end end
  return P
end
T.known.numBasis = T.look .. ";show;separate;normalize;roots;legend;names"
T.cmd.numBasis = function(_, m, C, a)
  local B = system(a[1], "numBasis")
  local S = selection(m.show, B, B.jumps and 8 or 5)
  if #S == 0 then warn("numBasis: show waehlt keine Funktion aus") return end
  local o, sep = C.o, K.bool(m.separate, B.jumps or false)
  local x1, x2 = B.a, B.b
  local nrm = K.bool(m.normalize, B.name == "hermite")
  local function fun(n) local s = nrm and 1 / sqrt(B.norm(n)) or 1 return function(x) return s * B.f(n, x) end end
  local names = list(m.names)
  local function put(V, i, n, style)
    local f = fun(n)
    if B.discrete then for x = 0, B.last do if V:inside(x) then o:line("num dotted link", V:p(x, 0), V:p(x, f(x))) end end end
    local P = sampled(B, f, V.x1, V.x2)
    T.clip(C, V, function() T.curve(C, V, style, P) end)
    if B.discrete then for x = 0, B.last do if V:inside(x, f(x), 1e-6) then o:node(select(2, T.comparestyle(i)), V:p(x, f(x))) end end end
    if K.bool(m.roots, false) and not B.jumps then
      for _, x in ipairs(N.roots(f, V.x1 + 1e-9, V.x2 - 1e-9, 400)) do o:node("num basis root", V:p(x, 0)) end
    end
  end
  if sep then                                                -- jede Funktion fuer sich, untereinander
    local w, h = R.num(m.width, 4), R.num(m.height, 0.9)
    local cols = #S > 4 and 2 or 1
    local rows = math.ceil(#S / cols)
    for i, n in ipairs(S) do
      local f, top = fun(n), 0
      for k = 0, 256 do top = max(top, abs(f(x1 + (x2 - x1) * (k + 0.5) / 257))) end
      local c, r = (i - 1) // rows, (i - 1) % rows
      local V = T.view(x1, x2, -top * 1.1, top * 1.1, c * (w + 1.6), -r * (h + 0.35), w, h)
      o:stage(i)
      o:line("num axis", V:p(x1, 0), V:p(x2, 0))
      o:line("num axis", V:p(x1, -top), V:p(x1, top))
      put(V, 1, n, "num compare,num compare 1")
      o:node("num compare label, anchor=east", { V.X - 0.1, V.Y + h / 2 }, names[i] or m_(symbol(B, n, C)))
    end
    return
  end
  local ys = {}
  for _, n in ipairs(S) do local f = fun(n) for k = 0, 120 do ys[#ys + 1] = f(x1 + (x2 - x1) * k / 120) end end
  if B.name == "laguerre" then for i, y in ipairs(ys) do ys[i] = max(-8, min(8, y)) end end
  local V = T.frame(C, m, x1, x2, ys, { zero = true, w = 7, h = 4.5 })
  local L = {}
  for i, n in ipairs(S) do
    o:stage(i)
    local st = T.comparestyle(i)
    put(V, i, n, st)
    L[i] = { st, m_(symbol(B, n, C)), stage = i }
  end
  T.legends(C, V, m, L, true)
end
local formula = {
  legendre = { "-1", "1", "1", "(n+1)P_{n+1}=(2n+1)\\,x\\,P_n-n\\,P_{n-1}", "\\frac{2}{2n+1}" },
  chebyshev = { "-1", "1", "\\frac{1}{\\sqrt{1-x^2}}", "T_{n+1}=2x\\,T_n-T_{n-1}", "\\begin{cases}\\pi&n=0\\\\ \\frac{\\pi}{2}&n>0\\end{cases}" },
  ["chebyshev 2"] = { "-1", "1", "\\sqrt{1-x^2}", "U_{n+1}=2x\\,U_n-U_{n-1}", "\\frac{\\pi}{2}" },
  gegenbauer = { "-1", "1", "(1-x^2)^{\\alpha-\\frac12}", "(n+1)C_{n+1}=2(n+\\alpha)\\,x\\,C_n-(n+2\\alpha-1)\\,C_{n-1}", "\\frac{\\pi\\,2^{1-2\\alpha}\\,\\Gamma(n+2\\alpha)}{n!\\,(n+\\alpha)\\,\\Gamma(\\alpha)^2}" },
  jacobi = { "-1", "1", "(1-x)^{\\alpha}(1+x)^{\\beta}", "\\begin{aligned}2(n+1)(n+s+1)(2n+s)P_{n+1}={}&(2n+s+1)\\bigl((2n+s)(2n+s+2)\\,x+\\alpha^2-\\beta^2\\bigr)P_n\\\\&-2(n+\\alpha)(n+\\beta)(2n+s+2)P_{n-1},\\quad s=\\alpha+\\beta\\end{aligned}",
    "\\frac{2^{s+1}}{2n+s+1}\\cdot\\frac{\\Gamma(n+\\alpha+1)\\,\\Gamma(n+\\beta+1)}{n!\\,\\Gamma(n+s+1)}" },
  hermite = { "-\\infty", "\\infty", "\\mathrm e^{-x^2}", "H_{n+1}=2x\\,H_n-2n\\,H_{n-1}", "2^n\\,n!\\,\\sqrt{\\pi}" },
  ["hermite function"] = { "-\\infty", "\\infty", "1", "h_n=\\frac{1}{\\sqrt{2^n\\,n!\\,\\sqrt\\pi}}\\,H_n(x)\\,\\mathrm e^{-x^2/2}", "1" },
  laguerre = { "0", "\\infty", "x^{\\alpha}\\,\\mathrm e^{-x}", "(n+1)L_{n+1}=(2n+1+\\alpha-x)L_n-(n+\\alpha)L_{n-1}", "\\frac{\\Gamma(n+\\alpha+1)}{n!}" },
  discrete = { nil, nil, "1", "(n+1)(M-n)G_{n+1}=(2n+1)(M-2x)G_n-n(M+n+1)G_{n-1}", "\\frac{(M+n+1)!\\,(M-n)!}{(2n+1)\\,(M!)^2}" },
  fourier = { "-\\pi", "\\pi", "1", "1,\\ \\cos x,\\ \\sin x,\\ \\cos 2x,\\ \\sin 2x,\\ \\ldots", "\\begin{cases}2\\pi&n=0\\\\ \\pi&n>0\\end{cases}" },
  sine = { "0", "\\pi", "1", "\\sin x,\\ \\sin 2x,\\ \\sin 3x,\\ \\ldots", "\\frac{\\pi}{2}" },
  cosine = { "0", "\\pi", "1", "1,\\ \\cos x,\\ \\cos 2x,\\ \\ldots", "\\begin{cases}\\pi&n=0\\\\ \\frac{\\pi}{2}&n>0\\end{cases}" },
  haar = { "0", "1", "1", "\\psi_{2^j+k}(x)=2^{j/2}\\,\\psi(2^jx-k),\\quad\\psi=\\begin{cases}1&0\\le x<\\frac12\\\\ -1&\\frac12\\le x<1\\end{cases}", "1" },
  walsh = { "0", "1", "1", "w_n(x)=\\pm1,\\quad n\\ \\text{%s}", "1" },
}
T.textknown.numBasisFormula = "parts"
T.texts.numBasisFormula = function(a, m, C)
  local B = system(a[1], "numBasisFormula")
  local F = formula[B.name]
  if B.name == "bessel" then
    local v = B.order
    F = { "0", "1", "x", "J_{" .. v .. "}(j_{" .. v .. ",n}\\,x),\\quad j_{" .. v .. ",n}\\ \\text{" .. T.say(C, "Nullstellen von", "zeros of") .. " }J_{" .. v .. "}", "\\tfrac12\\,J_{" .. v + 1 .. "}(j_{" .. v .. ",n})^2" }
  end
  local want = m.parts and D.set((K.stripbraces(m.parts):gsub("%s*,%s*", ";"))) or D.set("product;recursion;norm")
  local L = {}
  local w = F[3] == "1" and "" or "\\," .. F[3]
  if want.product then
    L[1] = { "\\langle f,g\\rangle", "=" .. (F[1] and "\\int_{" .. F[1] .. "}^{" .. F[2] .. "}f(x)\\,g(x)" .. w .. "\\,\\mathrm dx" or "\\sum_{x=0}^{M}f(x)\\,g(x),\\quad M=" .. B.last) }
  end
  if want.recursion then L[#L + 1] = { "", (F[4]:gsub("%%s", T.say(C, "Vorzeichenwechsel", "sign changes"))) } end
  if want.norm then L[#L + 1] = { "\\langle p_n,p_n\\rangle", "=" .. F[5] } end
  return T.stacked(m, L, "4pt")
end
T.known.numBasisTable = "show;norms;decimals;digits;blank;gaps;seed;row height"
T.cmd.numBasisTable = function(_, m, C, a)
  local B = system(a[1], "numBasisTable")
  local d, dec, rows, w = T.int(m.digits, 4, 0, 10), K.bool(m.decimals, false), {}, 0
  local norms = K.bool(m.norms, true)
  if not B.poly then warn("numBasisTable: nur fuer Polynome") return end
  local tall = false
  for i, n in ipairs(selection(m.show, B, 6)) do
    local s = polytex(B.poly(n), C, d, dec)
    local flat = s:gsub("\\frac{1}{(%d+)}\\left%(", function(z) return z .. "(" end):gsub("\\right", "")
    w = max(w, T.texwidth(flat) + 0.6)
    if s:find("\\frac", 1, true) then tall = true end
    rows[i] = { m_(symbol(B, n, C)), m_(s), norms and m_((T.short(B.norm(n), d, C.lang))) or nil }
  end
  local head = { "$p_n$", T.say(C, "Term", "term"), norms and "$\\langle p_n,p_n\\rangle$" or nil }
  if tall and not m["row height"] then m = setmetatable({ ["row height"] = "0.8" }, { __index = m }) end
  T.table(C, m, head, rows, function(_, c) return c == 1 end, { widths = { [2] = w } })
end
T.known.numOrthogonality = "show;normalize;digits;blank;gaps;seed;row height"
T.cmd.numOrthogonality = function(_, m, C, a)
  local B = system(a[1], "numOrthogonality")
  local S, d, rows = selection(m.show, B, 5), T.int(m.digits, 4, 0, 10), {}
  local nrm = K.bool(m.normalize, false)
  local head = { "$\\langle\\cdot,\\cdot\\rangle$" }
  for i, n in ipairs(S) do
    head[i + 1] = m_(symbol(B, n, C))
    rows[i] = { head[i + 1] }
    for j, k in ipairs(S) do
      local v = O.dot(B, function(x) return B.f(n, x) end, function(x) return B.f(k, x) end)
      if nrm then v = v / sqrt(B.norm(n) * B.norm(k)) end
      if abs(v) < 1e-10 * sqrt(B.norm(n) * B.norm(k)) then v = 0 end
      rows[i][j + 1] = m_((T.short(v, d, C.lang)))
    end
  end
  T.table(C, m, head, rows, function(_, c) return c == 1 end, { side = true })
end
T.known.numGaussNodes = "digits;blank;gaps;seed;row height"
T.cmd.numGaussNodes = function(_, m, C, a)
  local B, n, d = system(a[1], "numGaussNodes"), T.int(a[2], 3, 1, 20), T.int(m.digits, 6, 0, 12)
  if not B.poly or B.discrete then warn("numGaussNodes: nur fuer Polynome auf einem Intervall") return end
  local rows = {}
  for i, p in ipairs(O.gauss(B, n)) do rows[i] = { m_(i), m_(T.fixed(abs(p[1]) < 1e-12 and 0 or p[1], d, C.lang)), m_(T.fixed(p[2], d, C.lang, true)) } end
  T.table(C, m, { "$i$", "$x_i$", "$w_i$" }, rows, function(_, c) return c == 1 end)
end

------------------------------------------------------------------------
-- Beste Naeherung
------------------------------------------------------------------------
local keys = D.set("f;data;basis;from;to;terms;alpha;beta;order;points;name")
local known = {}
function T.isorthogonal(spec) return K.parse(spec).map.basis ~= nil end
local function read(spec, what)
  if known[spec] then return known[spec] end
  local p = K.parse(spec)
  for _, it in ipairs(p.order) do if it.v == nil or not keys[it.k] then warn(what .. ": Angabe '" .. it.raw .. "' unbekannt") end end
  local s = K.stripbraces(p.map.basis or "legendre")
  for _, k in ipairs { "alpha", "beta", "order", "points" } do if p.map[k] then s = s .. "," .. k .. "=" .. p.map[k] end end
  local data = p.map.data and numbers(p.map.data)
  if data then s = "discrete, points=" .. #data end
  local B = system(s, what)
  local P = { B = B, data = data, m = p.map }
  P.from, P.to = conv(p.map.from, B.a), conv(p.map.to, B.b)
  if B.infinite then P.from, P.to = B.a, B.b end
  if P.to <= P.from then warn(what .. ": to muss groesser als from sein") P.from, P.to = B.a, B.b end
  local k = (B.b - B.a) / (P.to - P.from)
  function P.into(x) return B.a + (x - P.from) * k end       -- x -> Stelle im Grundintervall
  if data then P.f = function(x) local i = floor(x) local t = x - i return (data[i + 1] or 0) * (1 - t) + (data[i + 2] or 0) * t end
  else
    local t, err = M.parse(p.map.f or "x")
    if not t or not p.map.f then warn(what .. ": " .. (err or "f=.. fehlt")) t = t or M.parse("x") end
    P.term, P.f = t, M.compile(t)
  end
  local function g(t) local v = P.f(P.from + (t - B.a) / k) return T.finite(v) and v or 0 end
  P.n = T.int(p.map.terms, 5, 1, B.last and B.last + 1 or 60)
  P.c = O.expand(B, g, P.n)
  function P.sum(n, x) local s, t = 0, P.into(x) for i = 1, n do s = s + P.c[i] * B.f(B.first + i - 1, t) end return s end
  local scale = B.discrete and 1 or 1 / k
  local E = {}
  local plain = not B.infinite and not B.discrete and O.panels(P.from, P.to, 64)
  function P.error(n, weighted)                              -- Laenge von f - S; ohne Gewicht, wenn das Intervall endlich ist
    local key = n * 2 + (weighted and 1 or 0)
    if not E[key] then
      local s = 0
      if weighted or not plain then for _, q in ipairs(B.nodes) do local x = P.from + (q[1] - B.a) / k s = s + q[2] * (g(q[1]) - P.sum(n, x)) ^ 2 end s = s * scale
      else for _, q in ipairs(plain) do local v = P.f(q[1]) s = s + q[2] * ((T.finite(v) and v or 0) - P.sum(n, q[1])) ^ 2 end end
      E[key] = sqrt(s)
    end
    return E[key]
  end
  known[spec] = P
  return P
end
function T.orthogonalquantity(spec, what, C)
  local P = read(spec, "numValue")
  local k, i = what:match("^(%a+)%s*(%d*)$")
  i = tonumber(i)
  if k == "coefficient" then local j = (i or P.B.first) - P.B.first + 1 if P.c[j] then return P.c[j] end
  elseif k == "error" then return P.error(min(i or P.n, P.n)) end
  warn("numValue: Groesse '" .. what .. "' gibt es hier nicht (coefficient 2, error, error 3)")
end
T.known.numExpansion = T.look .. ";show;function;points;legend;names;digits;statement"
T.cmd.numExpansion = function(_, m, C, a)
  local P, o = read(a[1], "numExpansion"), C.o
  local x1, x2 = P.from, P.to
  local S = {}
  for _, n in ipairs(m.show and numbers(m.show) or { P.n }) do if n >= 1 and n <= P.n then S[#S + 1] = floor(n) end end
  local ys = {}
  for i = 0, 200 do
    local x = x1 + (x2 - x1) * i / 200
    ys[#ys + 1] = P.f(x)
    for _, n in ipairs(S) do ys[#ys + 1] = P.sum(n, x) end
  end
  local V = T.frame(C, m, x1, x2, ys, { w = 7, h = 4.5 })
  local L = {}
  T.clip(C, V, function()
    if K.bool(m["function"], true) and not P.data then
      local G = {}
      for i = 0, 400 do local x = x1 + (x2 - x1) * i / 400 G[i + 1] = { x, P.f(x) } end
      T.curve(C, V, "num target function", G)
    end
    for i, n in ipairs(S) do
      o:stage(i + 1)
      T.curve(C, V, T.comparestyle(i), sampled(P.B, function(x) return P.sum(n, x) end, x1, x2))
    end
  end)
  o:stage(1)
  if P.data and K.bool(m.points, true) then for i, y in ipairs(P.data) do o:node("num data point", V:p(i - 1, y)) end end
  if K.bool(m["function"], true) and not P.data then L[1] = { "num target function", "$f$" } end
  for i, n in ipairs(S) do L[#L + 1] = { T.comparestyle(i), "$S_{" .. n .. "}$", stage = i + 1 } end
  T.legends(C, V, m, L, true)
  if K.bool(m.statement, false) then
    local n = S[#S] or P.n
    T.sentence(C, V.low, #S + 1, T.say(C, "Fehler mit " .. n .. " Funktionen: $", "error with " .. n .. " functions: $") .. T.errtex(P.error(n), C.lang) .. "$")
  end
end
T.known.numExpansionTable = "digits;blank;gaps;seed;row height"
T.cmd.numExpansionTable = function(_, m, C, a)
  local P, d, rows = read(a[1], "numExpansionTable"), T.int(m.digits, 4, 0, 10), {}
  for i = 1, min(P.n, 40) do
    local n = P.B.first + i - 1
    rows[i] = { m_(symbol(P.B, n, C)), m_((T.short(abs(P.c[i]) < 1e-12 and 0 or P.c[i], d, C.lang))), m_(T.errtex(P.error(i), C.lang)) }
  end
  T.table(C, m, { "$p_n$", "$c_n$", T.say(C, "Fehler", "error") }, rows, function(_, c) return c == 1 end)
end
T.known.numExpansionCompare = "names;width;height;smallest;grid;labels"
T.cmd.numExpansionCompare = function(_, m, C, a)
  local L, nm, hi, lo, n = {}, list(m.names), -99, 0, 2
  for i, s in ipairs(list(a[1])) do
    local P = read(a[2] .. ",basis={" .. s .. "}", "numExpansionCompare")
    local l = { name = nm[i] or title[P.B.name][C.lang == "de" and 1 or 2], pts = {} }
    for k = 1, P.n do
      local e = P.error(k)
      if e > 0 then l.pts[#l.pts + 1] = { k, log10(e) } hi, lo = max(hi, log10(e)), min(lo, log10(e)) end
    end
    n = max(n, P.n)
    L[i] = l
  end
  if #L == 0 then warn("numExpansionCompare: Systeme angeben") return end
  local least = -T.int(m.smallest, 12, 1, 16)
  T.errorplot(C, m, L, { hi = hi, lo = max(lo, least), least = least, x1 = 1, x2 = n, xname = "$n$", yname = T.say(C, "Fehler", "error") })
end

------------------------------------------------------------------------
-- Funktionen auf Kugel und Kreis als Farbbild
------------------------------------------------------------------------
-- f(x, y) auf der Scheibe mit Radius 1; (cx, cy) Mitte, r Radius in cm
local function disc(C, cx, cy, r, f, fine, lines)
  local o, top = C.o, 1e-9
  local nr, np = fine and 22 or 9, fine and 72 or 36
  local W = {}
  for i = 1, nr do
    W[i] = {}
    for j = 1, np do
      local s, t = (i - 0.5) / nr, 2 * pi * (j - 0.5) / np
      W[i][j] = f(s * math.cos(t), s * math.sin(t))
      top = max(top, abs(W[i][j]))
    end
  end
  local function level(v) local k = floor(abs(v) / top * 10 + 0.5) * 10 return v < 0 and -k or k end
  for i = 1, nr do
    local j = 1
    while j <= np do
      local k, e = level(W[i][j]), j
      while e < np and level(W[i][e + 1]) == k do e = e + 1 end
      if k ~= 0 then
        local P, r1, r2 = {}, (i - 1) / nr * r, i / nr * r
        local q = max(1, floor(144 / np))
        for z = (j - 1) * q, e * q do local t = 2 * pi * z / (np * q) P[#P + 1] = { cx + r2 * math.cos(t), cy + r2 * math.sin(t) } end
        for z = e * q, (j - 1) * q, -1 do local t = 2 * pi * z / (np * q) P[#P + 1] = { cx + r1 * math.cos(t), cy + r1 * math.sin(t) } end
        o:poly((k > 0 and "num positive=" or "num negative=") .. abs(k), P, true)
      end
      j = e + 1
    end
  end
  if lines then
    local g = fine and 90 or 50
    for _, c in ipairs(D.contour(function(x, y) return f(x, y), x * x + y * y end, -1, 1, -1, 1, g, g, function(z) return z <= 1 end)) do
      local P = {}
      for k, p in ipairs(c) do P[k] = { cx + r * p[1], cy + r * p[2] } end
      if #P > 1 then o:poly("num nodal line", P) end
    end
  end
  o:emit("\\draw[num disc border] " .. o:co { cx, cy } .. " circle[radius=" .. K.fmt(r, 4) .. "];")
  o:track(cx - r, cy - r) o:track(cx + r, cy + r)
end
local function ballvalue(l, k, tilt)                         -- Blick schraeg von oben auf die Kugel
  local c, s = math.cos(tilt), math.sin(tilt)
  return function(x, y)
    local z = sqrt(max(0, 1 - x * x - y * y))
    local X3, Y3, Z3 = z * c - y * s, x, z * s + y * c
    return O.harmonic(l, k, math.acos(max(-1, min(1, Z3))), math.atan(Y3, X3))
  end
end
local function pyramid(C, m, what, a, rowsof, value, name)
  local r, lines, labels = R.num(m.radius, 0), K.bool(m.lines, true), K.bool(m.labels, true)
  local p = numbers(a)
  local tilt = math.rad(conv(m.tilt, 25))
  if #p == 2 then
    r = r > 0 and r or 1.5
    disc(C, 0, 0, r, value(floor(p[1]), floor(p[2]), tilt), true, lines)
    if labels then C.o:node("num text, anchor=north", { 0, -r - 0.1 }, m_(name(floor(p[1]), floor(p[2])))) C.o:track(0, -r - 0.6) end
    return
  end
  local n = T.int(a, 3, 0, 6)
  r = r > 0 and r or 0.65
  for l = 0, n do
    C.o:stage(l + 1)
    local L = rowsof(l)
    for i, k in ipairs(L) do
      local x, y = (i - (#L + 1) / 2) * (2 * r + 0.45), -l * (2 * r + (labels and 0.75 or 0.3))
      disc(C, x, y, r, value(l, k, tilt), false, lines)
      if labels then C.o:node("num text, anchor=north", { x, y - r - 0.03 }, m_(name(l, k))) end
    end
  end
end
T.known.numHarmonic = "radius;tilt;lines;labels"
T.cmd.numHarmonic = function(_, m, C, a)
  local p = numbers(a[1])
  if p[2] and (abs(p[2]) > p[1] or p[1] > 12) then warn("numHarmonic: gebraucht wird |m| <= l <= 12") return end
  pyramid(C, m, "numHarmonic", a[1], function(l) local L = {} for k = -l, l do L[#L + 1] = k end return L end, ballvalue, function(l, k) return "Y_{" .. l .. "," .. k .. "}" end)
end
T.known.numZernike = "radius;lines;labels"
T.cmd.numZernike = function(_, m, C, a)
  local p = numbers(a[1])
  if p[2] and (abs(p[2]) > p[1] or (p[1] - p[2]) % 2 ~= 0 or p[1] > 12) then warn("numZernike: gebraucht wird |m| <= n <= 12 und n - m gerade") return end
  pyramid(C, m, "numZernike", a[1], function(n) local L = {} for k = -n, n, 2 do L[#L + 1] = k end return L end,
    function(n, k) return function(x, y) return O.zernike(n, k, sqrt(x * x + y * y), math.atan(y, x)) end end, function(n, k) return "Z_{" .. n .. "}^{" .. k .. "}" end)
end
end
