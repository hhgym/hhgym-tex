-- hhgym-numerics-linear.lua -- lineare Gleichungssysteme, Zerlegungen und Eigenwerte
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Gerechnet wird in hhgym-cas-matrix.lua. Eine Matrix heisst "2,1|5; 1,3|10": Zeilen durch Strichpunkt,
-- rechte Seite hinter dem Strich. Naeherungsverfahren: "jacobi, A={4,1|1;1,3|2}, start={0,0}, steps=5".
return function(T)
local K, D, M, B, R, warn = T.K, T.D, T.M, T.B, T.R, T.warn
local X = require("hhgym-cas-matrix")
local Q = require("hhgym-cas-rational")
local max, min, abs, floor, huge, sqrt = math.max, math.min, math.abs, math.floor, math.huge, math.sqrt
local m_, finite, conv, list, numbers, eq = T.math, T.finite, T.number, T.list, T.numbers, T.eq
local function log10(x) return math.log(x, 10) end
local roman = { "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X" }

------------------------------------------------------------------------
-- Schreibweise (auch fuer die Determinanten)
------------------------------------------------------------------------
-- Eintrag: Bruch genau, sonst d Nachkommastellen
function T.entry(v, d, lang, decimals)
  if type(v) == "string" then return v end
  if type(v) == "number" then return (T.short(abs(v) < 1e-12 and 0 or v, d, lang)) end
  if v.x or decimals and v.d ~= 1 then return (T.short(Q.value(v), d, lang)) end
  if v.d == 1 then return tostring(v.n) end
  return (v.n < 0 and "-" or "") .. "\\frac{" .. abs(v.n) .. "}{" .. v.d .. "}"
end
local function negative(v) return type(v) == "string" and v:sub(1, 1) == "-" or type(v) ~= "string" and Q.value(v) < 0 end
function T.entrypar(v, ...) local s = T.entry(v, ...) return negative(v) and "\\left(" .. s .. "\\right)" or s end
-- Matrix als Formel; bar: Strich nach dieser Spalte, cell(i, j, text) aendert Eintraege, kind: "det" = Striche
function T.matrix(A, C, d, o)
  o = o or {}
  local rows, n = {}, #A[1]
  for i, r in ipairs(A) do
    local z = {}
    for j, v in ipairs(r) do
      local s = T.entry(v, d, C.lang, o.decimals)
      z[j] = o.cell and o.cell(i, j, s) or s
    end
    rows[i] = table.concat(z, "&")
  end
  local cols = o.bar and ("r"):rep(o.bar) .. "|" .. ("r"):rep(n - o.bar) or ("r"):rep(n)
  local l, r = "(", ")"
  if o.kind == "det" then l, r = "|", "|" end
  local stretch = table.concat(rows):find("\\frac", 1, true) and "[2pt]" or ""
  return "\\left" .. l .. "\\begin{array}{@{\\,}" .. cols .. "@{\\,}}" .. table.concat(rows, "\\\\" .. stretch) .. "\\end{array}\\right" .. r
end
function T.readmatrix(s, what, square)
  local A, k = X.parse(s)
  if not A then warn(what .. ": " .. k) return nil end
  if square and (#A ~= #A[1]) then warn(what .. ": die Matrix muss quadratisch sein") return nil end
  return A, k
end
local function gapper(m, count) local G = T.gapset(m, count) return function(i, s) return G[i] and "\\numgap{$" .. s .. "$}" or s end end
-- Name der Unbekannten
local function unknown(m, n)
  local L = list(m.variables)
  return function(i) return L[i] or n <= 3 and ({ "x", "y", "z" })[i] or "x_{" .. i .. "}" end
end
-- Zeilen einer Rechnung mit step und highlight; L: { links, rechts }
local function stacked(m, L, sep)
  local at = m.step and T.int(m.step, 1, 0, 99)
  T.count = #L
  local out = {}
  for i, l in ipairs(L) do
    local u, w = l[1], l[2]
    local pre = at and i > at and "\\phantom{" or at == i and K.bool(m.highlight, false) and "\\numCurrent{"
    if pre then u, w = u ~= "" and pre .. u .. "}" or "", w ~= "" and pre .. w .. "}" or "" end
    out[i] = u .. "&" .. w
  end
  return "\\ensuremath{\\begin{aligned}" .. table.concat(out, "\\\\[" .. (sep or "\\numlineskip") .. "]") .. "\\end{aligned}}"
end
T.stacked = stacked

------------------------------------------------------------------------
-- Gauss-Verfahren
------------------------------------------------------------------------
-- Text der Loesung aus der reduzierten Matrix mit k Unbekannten
local function solution(A, k, m, C, d)
  local S = X.eliminate(A, { reduced = true, columns = k })
  local L, name = S.last, unknown(m, k)
  local dec = K.bool(m.decimals, false)
  for i = S.rank + 1, #L do
    for j = k + 1, #L[i] do if not X.iszero(L[i][j]) then return T.say(C, "Das Gleichungssystem hat keine Lösung.", "The system of equations has no solution.") end end
  end
  local pivot, free = {}, {}
  for i, c in ipairs(S.pivots) do pivot[c] = i end
  for j = 1, k do if not pivot[j] then free[#free + 1] = j end end
  local letters = #free <= 3 and { "t", "s", "r" } or nil
  local p = {}
  for i, j in ipairs(free) do p[j] = letters and letters[i] or "t_{" .. i .. "}" end
  local out = {}
  for j = 1, k do
    local s
    if not pivot[j] then s = p[j]
    else
      local z = L[pivot[j]]
      s = X.iszero(z[k + 1]) and "" or T.entry(z[k + 1], d, C.lang, dec)
      for _, f in ipairs(free) do
        local v = -z[f]
        if not X.iszero(v) then
          local a = T.entry(v, d, C.lang, dec)
          if a == "1" then a = "" elseif a == "-1" then a = "-" end
          s = s .. (negative(v) and "" or s ~= "" and "+" or "") .. a .. p[f]
        end
      end
      if s == "" then s = "0" end
    end
    out[j] = "$" .. name(j) .. "=" .. s .. "$"
  end
  return (#free > 0 and T.say(C, "Unendlich viele Lösungen: ", "Infinitely many solutions: ") or T.say(C, "Lösung: ", "Solution: ")) .. table.concat(out, ", ")
end
local function operation(s, C, d, dec)
  if s.op == "swap" then return s.i, "\\leftrightarrow\\mathrm{" .. roman[s.j] .. "}" end
  local f = T.entry(s.f, d, C.lang, dec)
  if s.op == "scale" then return s.i, "\\cdot " .. T.entrypar(s.f, d, C.lang, dec) end
  local neg = negative(s.f)
  f = f:gsub("^%-", "")
  return s.i, (neg and "-" or "+") .. (f == "1" and "" or f .. "\\cdot ") .. "\\mathrm{" .. roman[s.j] .. "}"
end
T.textknown.numGauss = "pivot;reduced;single;operations;mark;decimals;digits;variables;statement;blank;gaps;seed;step;highlight"
T.texts.numGauss = function(a, m, C)
  local A, bar = T.readmatrix(a[1], "numGauss")
  if not A then return "" end
  if #A > 10 then warn("numGauss: hoechstens 10 Zeilen") return "" end
  local d, dec = T.int(m.digits, 4, 0, 10), K.bool(m.decimals, false)
  local k = bar or #A[1]
  local S = X.eliminate(A, { pivot = m.pivot == "largest" and "partial" or nil, reduced = K.bool(m.reduced, false), columns = k })
  if m.pivot and m.pivot ~= "largest" and m.pivot ~= "first" then warn("numGauss: pivot kennt first und largest") end
  -- Umformungen mit derselben Zeile zusammenfassen
  local L, single = { { A = A, ops = {} } }, K.bool(m.single, false)
  for _, s in ipairs(S) do
    local l = L[#L]
    local prev = l.ops[#l.ops]
    if prev and (single or s.op ~= prev.op or s.op == "swap" or s.op == "add" and s.j ~= prev.j) then l = { A = prev.M, ops = {} } L[#L + 1] = l end
    l.ops[#l.ops + 1] = s
  end
  local e = L[#L].ops
  if #e > 0 then L[#L + 1] = { A = e[#e].M, ops = {} } end
  local count = 0
  for i = 2, #L do count = count + #A * #A[1] end
  local gap, at = gapper(m, count), 0
  local out = {}
  for i, l in ipairs(L) do
    local pv = {}
    if K.bool(m.mark, true) then for _, s in ipairs(l.ops) do if s.op == "add" then for c = 1, k do if not X.iszero(l.A[s.j][c]) then pv[s.j * 100 + c] = true break end end end end end
    local s = T.matrix(l.A, C, d, { bar = bar, decimals = dec, cell = function(r, c, z)
      if i > 1 then at = at + 1 z = gap(at, z) end
      return pv[r * 100 + c] and "\\numMarked{num pivot}{" .. z .. "}" or z
    end })
    local ops, rows = {}, {}
    if K.bool(m.operations, true) and #l.ops > 0 then
      for _, z in ipairs(l.ops) do local r, t = operation(z, C, d, dec) ops[r] = t end
      local tall = s:find("\\frac", 1, true)
      for r = 1, #A do rows[r] = "{}" .. (ops[r] and "\\numOperation{" .. ops[r] .. "}" or "") .. (tall and "\\vphantom{\\frac{1}{1}}" or "") end
      ops = "\\begin{array}{@{}l@{}}" .. table.concat(rows, "\\\\" .. (tall and "[2pt]" or "")) .. "\\end{array}"
    else ops = "" end
    out[i] = { s, "\\;" .. ops }
  end
  local s = stacked(m, out, "6pt")
  if K.bool(m.statement, false) and bar and not (m.step and T.int(m.step, 1, 0, 99) < #out) then s = s .. "\\par\\smallskip\\noindent " .. solution(A, k, m, C, d) end
  return s
end

------------------------------------------------------------------------
-- Zerlegungen
------------------------------------------------------------------------
local decomp = "decimals;digits;blank;gaps;seed;step;highlight"
local function gapped(m, C, d, dec, list_)                   -- Matrizen, deren Eintraege Luecken sein koennen
  local n = 0
  for _, A in ipairs(list_) do n = n + #A * #A[1] end
  local gap, at = gapper(m, n), 0
  return function(A) return T.matrix(A, C, d, { decimals = dec, cell = function(_, _, z) at = at + 1 return gap(at, z) end }) end
end
T.textknown.numLU = "pivot;" .. decomp
T.texts.numLU = function(a, m, C)
  local A = T.readmatrix(a[1], "numLU", true)
  if not A then return "" end
  local d, dec = T.int(m.digits, 4, 0, 10), K.bool(m.decimals, false)
  local L, U, P = X.lu(A, m.pivot == "largest" and "partial" or nil)
  if not L then
    warn("numLU: ohne Zeilentausch gibt es keine Zerlegung, es gilt pivot=largest")
    L, U, P = X.lu(A, "partial")
  end
  local swapped = false
  local E = {}
  for i, p in ipairs(P) do E[i] = {} for j = 1, #P do E[i][j] = j == p and 1 or 0 end if p ~= i then swapped = true end end
  local g = gapped(m, C, d, dec, { L, U })
  local s = T.matrix(A, C, d, { decimals = dec }) .. "=" .. "\\underbrace{" .. g(L) .. "}_{L}\\cdot\\underbrace{" .. g(U) .. "}_{" .. (C.lang == "de" and "R" or "U") .. "}"
  if swapped then s = "\\underbrace{" .. T.matrix(E, C, d) .. "}_{P}\\cdot " .. s end
  return "\\ensuremath{\\displaystyle " .. s .. "}"
end
T.textknown.numCholesky = "steps;" .. decomp
T.texts.numCholesky = function(a, m, C)
  local A = T.readmatrix(a[1], "numCholesky", true)
  if not A then return "" end
  for i = 1, #A do for j = 1, i do if not X.iszero(A[i][j] - A[j][i]) then warn("numCholesky: die Matrix ist nicht symmetrisch") return "" end end end
  local L = X.cholesky(A)
  if not L then warn("numCholesky: die Matrix ist nicht positiv definit") return "" end
  local d = T.int(m.digits, 4, 0, 10)
  local function n(v) return (T.short(v, d, C.lang)) end
  local out, count = {}, 0
  local steps = K.bool(m.steps, false)
  if steps then
    for j = 1, #A do
      for i = j, #A do
        local s, t, sub = T.entry(A[i][j], d, C.lang, true), "a_{" .. i .. j .. "}", false
        for k = 1, j - 1 do
          t = t .. (i == j and "-l_{" .. i .. k .. "}^2" or "-l_{" .. i .. k .. "}\\,l_{" .. j .. k .. "}")
          s = s .. (i == j and "-" .. T.par(L[i][k], d, C.lang) .. "^2" or "-" .. T.par(L[i][k], d, C.lang) .. "\\cdot " .. T.par(L[j][k], d, C.lang))
        end
        local v, e = T.short(L[i][j], d, C.lang)
        count = count + 1
        if i == j then out[#out + 1] = { "l_{" .. i .. j .. "}", "=\\sqrt{" .. t .. "}=\\sqrt{" .. s .. "}" .. eq(e), { count, v } }
        else
          if j > 1 then t, s = t, s end
          out[#out + 1] = { "l_{" .. i .. j .. "}", "=\\frac{" .. t .. "}{l_{" .. j .. j .. "}}=\\frac{" .. s .. "}{" .. n(L[j][j]) .. "}" .. eq(e), { count, v } }
        end
      end
    end
    return T.lines(m, out, count)
  end
  local g = gapped(m, C, d, true, { L, L })
  return "\\ensuremath{\\displaystyle " .. T.matrix(A, C, d, { decimals = true }) .. (d < 12 and "\\approx" or "=") .. "\\underbrace{" .. g(L) .. "}_{L}\\cdot\\underbrace{" .. g(X.transpose(L)) .. "}_{L^{\\mathsf T}}}"
end
local function qrkind(m, what)
  local k = m.method or "rotations"
  if k ~= "rotations" and k ~= "reflections" then warn(what .. ": method kennt rotations und reflections") k = "rotations" end
  return k
end
T.textknown.numQR = "method;steps;" .. decomp
T.texts.numQR = function(a, m, C)
  local A = T.readmatrix(a[1], "numQR", true)
  if not A then return "" end
  local d = T.int(m.digits, 3, 0, 10)
  local q, r, H = X.qr(A, qrkind(m, "numQR"))
  if K.bool(m.steps, false) then
    local L = { { "A", "=" .. T.matrix(A, C, d, { decimals = true }) } }
    local S = {}
    for k, h in ipairs(H) do S[k] = h.R end
    local g = gapped(m, C, d, true, #S > 0 and S or { A })
    for k, h in ipairs(H) do
      local t
      if h.angle then t = "\\varphi\\approx " .. T.short(math.deg(h.angle), 1, C.lang) .. "^\\circ"
      else
        local v = {}
        for i, c in ipairs(h.vector) do v[i] = (T.short(c, d, C.lang)) end
        t = "v\\approx\\begin{pmatrix}" .. table.concat(v, "\\\\") .. "\\end{pmatrix}"
      end
      local left = ""
      for i = k, 1, -1 do left = left .. (h.angle and "G" or "H") .. "_{" .. i .. "}" end
      L[#L + 1] = { left .. "A", "\\approx " .. g(h.R) .. ",\\quad " .. t }
    end
    return stacked(m, L, "6pt")
  end
  local g = gapped(m, C, d, true, { q, r })
  return "\\ensuremath{\\displaystyle " .. T.matrix(A, C, d, { decimals = true }) .. "\\approx\\underbrace{" .. g(q) .. "}_{Q}\\cdot\\underbrace{" .. g(r) .. "}_{R}}"
end
T.textknown.numQRIteration = "steps;show;" .. decomp
T.texts.numQRIteration = function(a, m, C)
  local A = T.readmatrix(a[1], "numQRIteration", true)
  if not A then return "" end
  local n, d = T.int(m.steps, 4, 1, 200), T.int(m.digits, 3, 0, 10)
  local S, L = X.qriteration(A, n), {}
  local which = {}
  if type(m.show) == "string" then for _, k in ipairs(numbers(m.show)) do if S[floor(k) + 1] then which[#which + 1] = floor(k) end end
  else for k = 0, min(n, 6) do which[#which + 1] = k end end
  local Z = {}
  for i, k in ipairs(which) do if k > 0 then Z[#Z + 1] = S[k + 1] end end
  local g = gapped(m, C, d, true, #Z > 0 and Z or { A })
  for _, k in ipairs(which) do L[#L + 1] = { "A_{" .. k .. "}", (k == 0 and "=" or "\\approx ") .. (k == 0 and T.matrix(A, C, d, { decimals = true }) or g(S[k + 1])) } end
  return stacked(m, L, "6pt")
end

-- Vektoren in der Ebene
local function plane(C, m, pts, w)                           -- quadratisches Fenster, das 0 und alle Punkte enthaelt
  local lo, hi, bo, to = 0, 0, 0, 0
  for _, p in ipairs(pts) do lo, hi, bo, to = min(lo, p[1]), max(hi, p[1]), min(bo, p[2]), max(to, p[2]) end
  local pad = 0.1 * max(hi - lo, to - bo, 1e-9)
  return T.frame(C, setmetatable({ range = m.range or (bo - pad) .. ":" .. (to + pad) }, { __index = m }), lo - pad, hi + pad, {}, { w = w or 6, square = true })
end
T.plane = plane
function T.vector(C, V, style, p, q) C.o:line("num vector," .. style, V:p(p[1], p[2]), V:p(q[1], q[2])) end
local function middle(a, b, t) return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t } end
function T.vectorlabel(C, V, p, a, s, style)                 -- Name an der Spitze, vom Ursprung weg
  local q = V:p(p[1], p[2])
  local ax, ay = p[1] * V.sx, p[2] * V.sy
  local side = abs(ay) < 0.12 and "above" or abs(ax) < 0.12 and "right" or abs(ax) > abs(ay) and (ax > 0 and "right" or "left") or ay > 0 and "above" or "below"
  T.placed(C, "num vector label" .. (style and "," .. style or ""), q, a, side, 0.1, s)
end
-- Schraegbild: x nach vorn links, y nach rechts, z nach oben; P[first], P[first + 1], .. bestimmen den Ausschnitt
-- Optionen width (groessere Abmessung), view={Drehung}{Hoehe}, axes -> S.p(Punkt), S.eye, S.low, S.left
function T.space(C, m, P, first, w)
  local o = C.o
  local x, y
  if m.view then x, y = tostring(m.view):match("^{(.-)}%s*{(.-)}$") end
  local az, el = math.rad(x and conv(x, 30) or 30), math.rad(y and conv(y, 20) or 20)
  local ca, sa, ce, se = math.cos(az), math.sin(az), math.cos(el), math.sin(el)
  local function flat(p) return -sa * p[1] + ca * p[2], -se * ca * p[1] - se * sa * p[2] + ce * p[3] end
  local x1, x2, y1, y2, axis = 0, 0, 0, 0, 0
  local function track(p) local a, b = flat(p) x1, x2, y1, y2 = min(x1, a), max(x2, a), min(y1, b), max(y2, b) end
  for i = first, #P do track(P[i]) for c = 1, 3 do axis = max(axis, P[i][c]) end end
  local axes = K.bool(m.axes, true)
  local E = {}
  for c = 1, 3 do E[c] = { 0, 0, 0 } E[c][c] = axis * 1.12 if axes then track(E[c]) end end
  local u = max(1, R.num(m.width, w)) / max(x2 - x1, y2 - y1, 1e-9)
  local S = { eye = { ce * ca, ce * sa, se }, low = y1 * u - (axes and 0.3 or 0), left = x1 * u }
  function S.p(p) local a, b = flat(p) return { a * u, b * u } end
  if axes then
    o:stage(1)
    for c = 1, 3 do
      o:line("num axis,num axis arrow", { 0, 0 }, S.p(E[c]))
      o:node("num axis label, anchor=" .. (c == 3 and "south" or c == 2 and "west" or "north east"), S.p(E[c]), "$" .. ({ "x", "y", "z" })[c] .. "$")
    end
  end
  return S
end
T.known.numQRPlot = "domain;range;width;height;ticks;y ticks;grid;method;labels;pos;dist"
T.cmd.numQRPlot = function(_, m, C, a)
  local A = T.readmatrix(a[1], "numQRPlot", true)
  if not A or #A ~= 2 then warn("numQRPlot: eine 2x2-Matrix angeben") return end
  local kind = qrkind(m, "numQRPlot")
  local _, r, H = X.qr(A, kind)
  A = X.floats(A)
  local u, v, ru, rv = { A[1][1], A[2][1] }, { A[1][2], A[2][2] }, { r[1][1], r[2][1] }, { r[1][2], r[2][2] }
  local V, o, place = plane(C, m, { u, v, ru, rv }), C.o, T.places(m)
  local labels = K.bool(m.labels, true)
  local O = { 0, 0 }
  local h = H[1]
  if h then
    o:stage(2)
    if h.angle then                                          -- Bogen von a_1 zur x-Achse
      local ang = math.atan(u[2], u[1])
      local l = 0.45 * sqrt(u[1] ^ 2 + u[2] ^ 2)
      local P = {}
      for i = 0, 40 do local t = ang * (1 - i / 40) P[i + 1] = { l * math.cos(t), l * math.sin(t) } end
      T.curve(C, V, "num rotation", P)
      if labels then T.placed(C, "num vector label", V:p(1.0 * l * math.cos(ang / 2), l * math.sin(ang / 2)), place("angle"), "right", 0.08, "$\\varphi$") end
    else                                                     -- Spiegelachse: senkrecht zu v
      local w = h.vector
      local x, y = -w[2], w[1]
      local k = 2 * max(V.x2 - V.x1, V.y2 - V.y1) / sqrt(x * x + y * y)
      T.clip(C, V, function() o:line("num mirror", V:p(-k * x, -k * y), V:p(k * x, k * y)) end)
    end
  end
  for i, p in ipairs { { u, ru, "a_1", "r_1" }, { v, rv, "a_2", "r_2" } } do
    o:stage(1)
    T.vector(C, V, "num compare " .. i, O, p[1])
    if labels then T.vectorlabel(C, V, p[1], place("a" .. i), m_(p[3])) end
    o:stage(3)
    T.vector(C, V, "num compare " .. i .. ",num vector image", O, p[2])
    if labels then T.vectorlabel(C, V, p[2], place("r" .. i), m_(p[4])) end
  end
end

------------------------------------------------------------------------
-- Naeherungsverfahren
------------------------------------------------------------------------
local names = { jacobi = { "Jacobi", "Jacobi" }, ["gauss seidel"] = { "Gauß-Seidel", "Gauss-Seidel" }, sor = { "SOR", "SOR" },
  gradient = { "Gradientenabstieg", "gradient descent" }, cg = { "konjugierte Gradienten", "conjugate gradients" } }
local alias = { ["conjugate gradients"] = "cg", ["gauss-seidel"] = "gauss seidel", ["gradient descent"] = "gradient" }
local keys = D.set("A;start;steps;omega;name")
local memo = {}
function T.islinear(spec) return K.parse(spec).map.A ~= nil end
local function read(spec, what)
  if memo[spec] then return memo[spec] end
  local p = K.parse(spec)
  local P = { method = "jacobi", m = p.map }
  for _, it in ipairs(p.order) do
    local w = alias[it.k] or it.k
    if it.v == nil and names[w] then P.method = w elseif not keys[it.k] then warn(what .. ": Angabe '" .. it.raw .. "' unbekannt") end
  end
  if not p.map.A then warn(what .. ": A={..|..} fehlt, es gilt A={4,1|1;1,3|2}") end
  local A, bar = T.readmatrix(p.map.A or "4,1|1;1,3|2", what)
  if not A or bar ~= #A or #A[1] ~= bar + 1 then
    if A then warn(what .. ": gebraucht wird eine quadratische Matrix mit einer rechten Seite hinter dem Strich") end
    A = X.parse("4,1|1;1,3|2")
  end
  local n = #A
  P.n, P.full, P.A, P.b = n, A, {}, {}
  for i, r in ipairs(X.floats(A)) do P.A[i] = {} for j = 1, n do P.A[i][j] = r[j] end P.b[i] = r[n + 1] end
  local s, x = numbers(p.map.start), {}
  for i = 1, n do x[i] = s[i] or 0 end
  P.omega = conv(p.map.omega, 1.2)
  P.L, P.status = X.iterate(P.A, P.b, x, { method = P.method, steps = T.int(p.map.steps, 5, 1, 500), omega = P.omega })
  if P.status == "zero" then warn(what .. ": auf der Diagonale steht eine Null") end
  P.x = X.solve(P.A, P.b)
  if P.method == "gradient" or P.method == "cg" then
    for i = 1, n do for j = 1, i do if abs(P.A[i][j] - P.A[j][i]) > 1e-12 then P.asym = true end end end
    if P.asym then warn(what .. ": " .. P.method .. " braucht eine symmetrische Matrix") end
  end
  memo[spec] = P
  return P
end
local function title(P, C) return names[P.method][C.lang == "de" and 1 or 2] end
local function several(m, spec, what)
  local L = { read(spec, what) }
  for _, s in ipairs(list(m.with)) do L[#L + 1] = read(spec .. "," .. s, what) end
  return L
end
local function drawline(C, V, style, a, b, c)                -- a x + b y = c
  if abs(b) * V.sx > abs(a) * V.sy * 1e-9 and abs(b) > 1e-12 then C.o:line(style, V:p(V.x1, (c - a * V.x1) / b), V:p(V.x2, (c - a * V.x2) / b))
  elseif abs(a) > 1e-12 then C.o:line(style, V:p((c - b * V.y1) / a, V.y1), V:p((c - b * V.y2) / a, V.y2)) end
end
-- Stelle, an der eine Gerade das Fenster verlaesst, moeglichst rechts
local function lineend(V, a, b, c)
  local best
  local function try(x, y) if V:inside(x, y, 1e-6) and finite(x) and finite(y) and (not best or x > best[1]) then best = { x, y } end end
  if abs(b) > 1e-12 then try(V.x1, (c - a * V.x1) / b) try(V.x2, (c - a * V.x2) / b) end
  if abs(a) > 1e-12 then try((c - b * V.y1) / a, V.y1) try((c - b * V.y2) / a, V.y2) end
  return best
end
T.known.numLinear = T.look .. ";lines;levels;detail;points;labels;with;names;legend;pos;dist;digits;statement"
T.cmd.numLinear = function(_, m, C, a)
  local L = several(m, a[1], "numLinear")
  local P, o = L[1], C.o
  if P.n ~= 2 then warn("numLinear: ein Bild gibt es nur bei zwei Unbekannten") return end
  local pts = {}
  for _, p in ipairs(L) do for _, e in ipairs(p.L) do pts[#pts + 1] = e.x end end
  if P.x then pts[#pts + 1] = P.x end
  local lo, hi, bo, to = huge, -huge, huge, -huge
  for _, p in ipairs(pts) do lo, hi, bo, to = min(lo, p[1]), max(hi, p[1]), min(bo, p[2]), max(to, p[2]) end
  local s = max(hi - lo, to - bo, 1e-6)
  local pad = 0.25 * s
  if to - bo < 0.6 * s then local k = (0.6 * s - (to - bo)) / 2 bo, to = bo - k, to + k end
  local V = T.frame(C, setmetatable({ range = m.range or (bo - pad) .. ":" .. (to + pad) }, { __index = m }), lo - pad, hi + pad, {}, { w = 7, square = true })
  local place, energy = T.places(m), P.method == "gradient" or P.method == "cg"
  local detail = K.bool(m.detail, not energy and #L == 1)
  local A, b = P.A, P.b
  T.clip(C, V, function()
    if K.bool(m.levels, energy) then
      local function E(x, y) return 0.5 * (A[1][1] * x * x + (A[1][2] + A[2][1]) * x * y + A[2][2] * y * y) - b[1] * x - b[2] * y end
      for i, e in ipairs(P.L) do
        if i > 8 then break end
        local c = E(e.x[1], e.x[2])
        for _, l in ipairs(D.contour(function(x, y) return E(x, y) - c end, V.x1, V.x2, V.y1, V.y2, 100, 100)) do T.curve(C, V, "num level", l, l.closed) end
      end
    end
    if K.bool(m.lines, not energy) then for i = 1, 2 do drawline(C, V, "num equation,num equation " .. i, A[i][1], A[i][2], b[i]) end end
    for i, p in ipairs(L) do
      local st = #L > 1 and (T.comparestyle(i)) or "num line"
      for k = 2, #p.L do
        o:stage(#L > 1 and i + 1 or k)
        local x, y = p.L[k - 1].x, p.L[k].x
        if detail and p.L[k].path then
          local z = p.L[k].path[1]
          o:line("num component", V:p(x[1], x[2]), V:p(z[1], z[2]))
          o:line("num component", V:p(z[1], z[2]), V:p(y[1], y[2]))
        else o:line(st, V:p(x[1], x[2]), V:p(y[1], y[2])) end
      end
    end
  end)
  if K.bool(m.lines, not energy) and K.bool(m.labels, true) then
    o:stage(1)
    for i = 1, 2 do
      local q = lineend(V, A[i][1], A[i][2], b[i])
      if q then T.placed(C, "num graph label,num equation label " .. i, V:p(q[1], q[2]), place(({ "I", "II" })[i]), q[1] > V.x2 - 1e-6 and "right" or q[2] > (V.y1 + V.y2) / 2 and "above" or "below", 0.1, "$\\mathrm{" .. roman[i] .. "}$") end
    end
  end
  local rows, seen = {}, {}
  for i, p in ipairs(L) do
    local st, mk = T.comparestyle(i)
    if #L == 1 then st, mk = "num line", "num iterate" end
    for k, e in ipairs(p.L) do
      o:stage(#L > 1 and i + 1 or k)
      if V:inside(e.x[1], e.x[2]) then
        local q = V:p(e.x[1], e.x[2])
        if K.bool(m.points, true) then o:node(mk, q) end
        if #L == 1 then
          o:coordinate(C.name .. "-" .. k - 1, q)
          local free = true
          for _, z in ipairs(seen) do if abs(z[1] - q[1]) < 0.45 and abs(z[2] - q[2]) < 0.35 then free = false end end
          if K.bool(m.labels, true) and free then seen[#seen + 1] = q T.placed(C, "num iterate label", q, place("P" .. k - 1), "below left", 0.08, "$P_{" .. k - 1 .. "}$") end
        end
      end
    end
    rows[i] = { st, title(p, C) .. (p.method == "sor" and ", $\\omega=" .. (T.short(p.omega, 3, C.lang)) .. "$" or ""), mk, stage = i + 1 }
  end
  if P.x then o:stage(1) o:node("num root", V:p(P.x[1], P.x[2])) o:coordinate(C.name .. "-solution", V:p(P.x[1], P.x[2])) end
  T.legends(C, V, m, rows)
  if K.bool(m.statement, false) then
    local d, e = T.int(m.digits, 4, 0, 12), P.L[#P.L]
    T.sentence(C, V.low, #P.L + 1, T.say(C, "Näherung: $", "Approximation: $") .. "x\\approx " .. (T.short(e.x[1], d, C.lang)) .. ",\\; y\\approx " .. (T.short(e.x[2], d, C.lang)) .. "$")
  end
end
T.known.numLinearTable = "digits;residual;blank;gaps;seed;row height;variables"
T.cmd.numLinearTable = function(_, m, C, a)
  local P, d = read(a[1], "numLinearTable"), T.int(m.digits, 5, 0, 12)
  if #P.L > 61 then warn("numLinearTable: hoechstens 60 Schritte") return end
  local rest, name = K.bool(m.residual, true), unknown(m, P.n)
  local head, rows = { "$k$" }, {}
  for i = 1, P.n do head[i + 1] = m_(name(i)) end
  if rest then head[#head + 1] = T.say(C, "Rest", "residual") end
  for k, e in ipairs(P.L) do
    rows[k] = { m_(k - 1) }
    for i = 1, P.n do rows[k][i + 1] = m_(T.fixed(e.x[i], d, C.lang)) end
    if rest then rows[k][P.n + 2] = m_(T.errtex(e.size, C.lang)) end
  end
  T.table(C, m, head, rows, function(k, c) return c == 1 or k == 1 and c <= P.n + 1 end)
end
T.textknown.numLinearSteps = "digits;formula;variables;blank;gaps;seed;step;highlight"
T.texts.numLinearSteps = function(a, m, C)
  local P, d = read(a[1], "numLinearSteps"), T.int(m.digits, 4, 0, 12)
  if P.method == "gradient" or P.method == "cg" then warn("numLinearSteps: nur fuer jacobi, gauss seidel und sor") return "" end
  local n, name, L, count = P.n, unknown(m, P.n), {}, 0
  local function v(x) return (T.short(x, d, C.lang)) end
  local function low(i, k) local s = name(i) return s:find("_") and s:gsub("_{(.-)}", "_{%1}^{(" .. k .. ")}") or s .. "_{" .. k .. "}" end
  local sor = P.method == "sor"
  local function row(i, val, k)                              -- (b - Summe) / a
    local s = v(P.b[i])
    for j = 1, n do
      local c = P.A[i][j]
      if j ~= i and c ~= 0 then
        local z = val(j)
        s = s .. (c > 0 and "-" or "+") .. (abs(c) ~= 1 and v(abs(c)) .. (z:find("^[%d%(%-]") and "\\cdot " or "\\,") or "") .. z
      end
    end
    local q = P.A[i][i] == 1 and s or "\\frac{" .. s .. "}{" .. v(P.A[i][i]) .. "}"
    return sor and k .. "+" .. v(P.omega) .. "\\left(" .. q .. "-" .. k .. "\\right)" or q
  end
  if K.bool(m.formula, true) then
    for i = 1, n do L[#L + 1] = { low(i, "k+1"), "=" .. row(i, function(j) return low(j, P.method ~= "jacobi" and j < i and "k+1" or "k") end, low(i, "k")) } end
  end
  for k = 2, min(#P.L, 8) do
    for i = 1, n do
      local e = P.L[k].x
      local s, ex = T.short(e[i], d, C.lang)
      count = count + 1
      L[#L + 1] = { low(i, k - 1), "=" .. row(i, function(j) return T.par((P.method ~= "jacobi" and j < i and P.L[k] or P.L[k - 1]).x[j], d, C.lang) end, T.par(P.L[k - 1].x[i], d, C.lang)) .. eq(ex), { count, s } }
    end
  end
  return T.lines(m, L, count)
end
T.known.numLinearComparePlot = "names;width;height;smallest;grid;labels"
T.cmd.numLinearComparePlot = function(_, m, C, a)
  local L, nm = {}, list(m.names)
  for i, s in ipairs(list(a[1])) do
    local P = read(a[2] .. "," .. s, "numLinearComparePlot")
    L[i] = { P = P, name = nm[i] or title(P, C) .. (P.method == "sor" and ", $\\omega=" .. (T.short(P.omega, 3, C.lang)) .. "$" or ""), pts = {} }
  end
  if #L == 0 then warn("numLinearComparePlot: Verfahren angeben") return end
  local hi, lo, least, n = -99, 0, -T.int(m.smallest, 12, 1, 20), 1
  for _, l in ipairs(L) do
    for k, e in ipairs(l.P.L) do
      if e.size > 0 then l.pts[#l.pts + 1] = { k - 1, log10(e.size) } hi, lo = max(hi, log10(e.size)), min(lo, log10(e.size)) end
      n = max(n, k - 1)
    end
  end
  T.errorplot(C, m, L, { hi = hi, lo = max(lo, least), least = least, x1 = 0, x2 = n, xname = "$k$", yname = T.say(C, "Rest", "residual") })
end

------------------------------------------------------------------------
-- Kondition: zwei fast parallele Geraden
------------------------------------------------------------------------
T.known.numConditionPlot = T.look .. ";change;labels;pos;dist;digits;statement"
T.cmd.numConditionPlot = function(_, m, C, a)
  local F, bar = T.readmatrix(a[1], "numConditionPlot")
  if not F or #F ~= 2 or bar ~= 2 or #F[1] ~= 3 then warn("numConditionPlot: zwei Gleichungen mit zwei Unbekannten angeben") return end
  local G = X.floats(F)
  local A, b = { { G[1][1], G[1][2] }, { G[2][1], G[2][2] } }, { G[1][3], G[2][3] }
  local s = numbers(m.change)
  local c = { b[1] + (s[1] or 0), b[2] + (s[2] or (m.change and 0 or 0.1)) }
  local x, y = X.solve(A, b), X.solve(A, c)
  if not x or not y then warn("numConditionPlot: das Gleichungssystem ist nicht eindeutig loesbar") return end
  local cx, cy, h = (x[1] + y[1]) / 2, (x[2] + y[2]) / 2, max(abs(x[1] - y[1]), abs(x[2] - y[2]), 0.25 * max(abs(x[1]), abs(x[2])), 1e-6)
  local V = T.frame(C, setmetatable({ range = m.range or (cy - h) .. ":" .. (cy + h) }, { __index = m }), cx - 1.3 * h, cx + 1.3 * h, {}, { w = 7, square = true })
  local o, place = C.o, T.places(m)
  T.clip(C, V, function()
    for i = 1, 2 do
      o:stage(1)
      drawline(C, V, "num equation,num equation " .. i, A[i][1], A[i][2], b[i])
      if c[i] ~= b[i] then o:stage(2) drawline(C, V, "num equation,num equation " .. i .. ",num changed", A[i][1], A[i][2], c[i]) end
    end
  end)
  for i, p in ipairs { x, y } do
    o:stage(i)
    if V:inside(p[1], p[2]) then
      o:node(i == 1 and "num root" or "num iterate", V:p(p[1], p[2]))
      o:coordinate(C.name .. (i == 1 and "-solution" or "-changed"), V:p(p[1], p[2]))
      if K.bool(m.labels, true) then T.placed(C, "num iterate label", V:p(p[1], p[2]), place(i == 1 and "S" or "S'"), "above right", 0.1, i == 1 and "$S$" or "$S'$") end
    end
  end
  if K.bool(m.statement, false) then
    local d = T.int(m.digits, 3, 0, 12)
    local function pt(p) return "(" .. (T.short(p[1], d, C.lang)) .. (C.lang == "en" and "," or "\\,|\\,") .. (T.short(p[2], d, C.lang)) .. ")" end
    T.sentence(C, V.low, 3, "$S" .. pt(x) .. "$, $S'" .. pt(y) .. "$, " .. T.say(C, "Konditionszahl", "condition number") .. " $\\approx " .. (T.short(X.condition(A), 1, C.lang)) .. "$")
  end
end

------------------------------------------------------------------------
-- Potenzmethode
------------------------------------------------------------------------
local pkeys = D.set("A;start;steps")
local function power(spec, what)
  local p = K.parse(spec)
  for _, it in ipairs(p.order) do if not pkeys[it.k] then warn(what .. ": Angabe '" .. it.raw .. "' unbekannt") end end
  local A = T.readmatrix(p.map.A or "2,1;1,3", what, true) or X.parse("2,1;1,3")
  if not p.map.A then warn(what .. ": A={..} fehlt, es gilt A={2,1;1,3}") end
  local s, x = numbers(p.map.start), {}
  local l = 0
  for i = 1, #A do x[i] = s[i] or (#s == 0 and i == 1 and 1 or 0) l = l + abs(x[i]) end
  if l == 0 then warn(what .. ": der Startvektor darf nicht null sein") x[1] = 1 end
  return X.power(A, x, T.int(p.map.steps, 5, 1, 200)), A
end
T.known.numPowerPlot = "domain;range;width;height;ticks;y ticks;grid;images;circle;labels;pos;dist;digits;statement"
T.cmd.numPowerPlot = function(_, m, C, a)
  local L, A = power(a[1], "numPowerPlot")
  if #A ~= 2 then warn("numPowerPlot: eine 2x2-Matrix angeben") return end
  local images = K.bool(m.images, false)
  local circle, pts = K.bool(m.circle, true), {}
  for _, e in ipairs(L) do pts[#pts + 1] = e.x if images then pts[#pts + 1] = e.y end end
  if circle then pts[#pts + 1], pts[#pts + 2] = { 1, 1 }, { -1, -1 } end
  local V, o, place = plane(C, m, pts, 6), C.o, T.places(m)
  local far = X.power(A, L[#L].x, 300)
  local e = far[#far].x
  T.clip(C, V, function()
    if circle then local P = {} for i = 0, 120 do local t = i / 60 * math.pi P[i + 1] = { math.cos(t), math.sin(t) } end T.curve(C, V, "num unit circle", P) end
    o:stage(#L + 1)
    o:line("num eigenline", V:p(-9 * e[1], -9 * e[2]), V:p(9 * e[1], 9 * e[2]))
  end)
  local last
  for k, z in ipairs(L) do
    o:stage(k)
    if images then T.vector(C, V, "num vector image", { 0, 0 }, z.y) end
    T.vector(C, V, k == #L and "num line" or "num earlier", { 0, 0 }, z.x)
    local q = V:p(z.x[1], z.x[2])
    if K.bool(m.labels, true) and (not last or abs(last[1] - q[1]) + abs(last[2] - q[2]) > 0.42) then
      last = q
      T.vectorlabel(C, V, z.x, place("x" .. k - 1), "$x_{" .. k - 1 .. "}$")
    end
  end
  if K.bool(m.statement, false) then
    T.sentence(C, V.Y, #L + 1, T.say(C, "Eigenwert: $", "Eigenvalue: $") .. "\\lambda\\approx " .. (T.short(L[#L].lambda, T.int(m.digits, 4, 0, 12), C.lang)) .. "$")
  end
end
T.known.numPowerTable = "digits;blank;gaps;seed;row height"
T.cmd.numPowerTable = function(_, m, C, a)
  local L, A = power(a[1], "numPowerTable")
  if #L > 61 then warn("numPowerTable: hoechstens 60 Schritte") return end
  local d, rows, n = T.int(m.digits, 4, 0, 12), {}, #A
  for k, e in ipairs(L) do
    local function vec(v) local s = {} for i = 1, n do s[i] = T.fixed(v[i], d, C.lang) end return m_("(" .. table.concat(s, C.lang == "en" and ",\\," or ";\\,") .. ")") end
    rows[k] = { m_(k - 1), vec(e.x), vec(e.y), m_(T.fixed(e.lambda, d, C.lang)) }
  end
  T.table(C, m, { "$k$", "$x_k$", "$A\\,x_k$", "$\\lambda_k$" }, rows, function(k, c) return c == 1 or k == 1 and c == 2 end)
end

------------------------------------------------------------------------
-- einzelne Werte
------------------------------------------------------------------------
function T.linearquantity(spec, what)
  local name, n = K.trim(what):match("^([%a ]-)%s*(%d*)$")
  n = tonumber(n)
  local p = K.parse(spec)
  local A, bar = T.readmatrix(p.map.A, "numValue")
  if not A then return 0 end
  local G, b = {}, {}
  for i, r in ipairs(A) do G[i] = {} for j = 1, bar or #r do G[i][j] = r[j] end b[i] = bar and Q.value(r[bar + 1]) or 0 end
  if name == "determinant" then return Q.value(X.det(G)) elseif name == "condition" then return X.condition(G)
  elseif name == "eigenvalue" then local L = power("A={" .. K.stripbraces(p.map.A) .. "},steps=200", "numValue") return L[#L].lambda
  elseif name == "solution" then
    local x = X.solve(X.floats(G), b)
    if not x then warn("numValue: das Gleichungssystem ist nicht eindeutig loesbar") return 0 end
    return x[n or 1] or 0
  elseif name == "residual" then local P = read(spec, "numValue") local e = P.L[(n or #P.L - 1) + 1] return e and e.size or 0 end
  warn("numValue: Groesse '" .. what .. "' unbekannt")
  return 0
end
end
