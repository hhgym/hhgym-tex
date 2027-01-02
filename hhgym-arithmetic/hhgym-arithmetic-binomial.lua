-- hhgym-arithmetic-binomial.lua -- Klammern ausmultiplizieren im Bild: Rechteckmodell, binomische
-- Formeln, Potenzen als Quadrat und Wuerfel, Pascalsches Dreieck
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
local K, D, N, Q, R, warn = T.K, T.D, T.N, T.Q, T.R, T.warn
local P = require("hhgym-arithmetic-calc-polynomial")
local C0 = require("hhgym-cas-combinatorics")
local max, min, floor, ceil, sqrt = math.max, math.min, math.floor, math.ceil, math.sqrt
local trim = K.trim

local function split(s) local L = {} for _, x in ipairs(K.splittop(K.stripbraces(s))) do if trim(x) ~= "" then L[#L + 1] = trim(x) end end return L end
local function terms(s) return P.list(split(s)) end
local function m(s) return "$" .. s .. "$" end
local function part(i) return "arith part " .. (i - 1) % 8 + 1 end
local function exponent(s, n) return n == 1 and s or s .. "^{" .. n .. "}" end

-- Laengen: lengths={3,2} oder {a=3,b=2}; sonst Zahlen gedaempft, Buchstaben der Reihe nach kuerzer
local default = { 1.7, 1, 0.75, 0.6 }
local function lengths(opt, L, order)
  local given = {}
  for i, s in ipairs(split(type(opt) == "string" and opt or "")) do
    local k = K.findeq(s)
    if k then given[trim(s:sub(1, k - 1))] = R.num(s:sub(k + 1), 1) else given[i] = R.num(s, 1) end
  end
  local out, allnum, big = {}, true, 0
  for _, t in ipairs(L) do
    if #t.names > 0 then allnum = false end
    big = max(big, math.abs(Q.value(t.c)))
  end
  for i, t in ipairs(L) do
    local name = P.abs(t)
    local l = given[i] or given[name] or given[t.src or ""]
    if not l then
      if allnum then l = 1.7 * max(0.3, sqrt(math.abs(Q.value(t.c)) / big))
      else
        if not order[name] then order.n = order.n + 1; order[name] = default[min(order.n, #default)] end
        l = order[name]
      end
    end
    if l <= 0 then warn("lengths: Laengen muessen positiv sein") l = 1 end
    out[i] = l
  end
  return out
end

-- Summe mit farbigen Gliedern unter das Bild, x = linker Rand. Knoten haengen aneinander.
local function statement(C, x, y, left, L, opt)
  local o = C.o
  opt = opt or {}
  local id = C.name .. "-term-"
  o:node("arith statement, anchor=base west, name=" .. id .. "0", { x, y }, m(left .. "={}"))
  local w = T.width(left) + 0.4
  local prev = 0
  for i, t in ipairs(L) do
    if not Q.iszero(t.c) then
      if opt.stage then o:stage(opt.stage + i) end
      local s = P.abs(t, C.tex)
      local sign = P.negative(t) and "-" or prev > 0 and "+" or ""
      if sign ~= "" then
        o:emit(("\\node[arith statement, anchor=base west, inner sep=1pt, name=%ss%d] at (%s%d.base east) {$%s$};"):format(id, i, id, prev, sign))
      end
      local text = opt.gap and "\\arithGap{" .. m(s) .. "}" or m(s)
      o:emit(("\\node[arith term, %s, anchor=base west, name=%s%d] at (%s.base east) {%s};"):format(opt.style and opt.style(i, t) or part(i), id, i,
        sign ~= "" and id .. "s" .. i or id .. "0", text))
      w = w + T.width(s) * (opt.gap and 1.5 or 1) + 0.55
      prev = i
    end
  end
  o:track(x, y + 0.35) o:track(x + w, y - 0.25)
end
-- Masslinie mit Beschriftung: Seite top|left|bottom|right
local function dim(C, side, p, q, y, t)
  local o = C.o
  if side == "top" or side == "bottom" then
    o:line("arith dimension", { p, y }, { q, y })
    local s = side == "top" and 1 or -1
    o:node("arith dimension label, anchor=" .. (s > 0 and "south" or "north"), { (p + q) / 2, y + s * 0.05 }, m(t))
    o:track((p + q) / 2, y + s * 0.45)
  else
    o:line("arith dimension", { y, p }, { y, q })
    local s = side == "left" and -1 or 1
    o:node("arith dimension label, anchor=" .. (s < 0 and "east" or "west"), { y + s * 0.07, (p + q) / 2 }, m(t))
    o:track(y + s * (T.width(t) + 0.15), (p + q) / 2)
  end
end
local function setup(C) C.tex = { lang = C.lang, group = C.fmt.group } end
local function positive(L, cmd)
  for _, t in ipairs(L) do
    if P.negative(t) then warn(cmd .. ": Laengen brauchen positive Summanden; (a-b)^3 geht als {a-b,b}, siehe Dokumentation") return end
  end
end
local function total(L) local s = 0 for _, x in ipairs(L) do s = s + x end return s end
-- eine Klammer als linke Seite, gleiche Klammern als Potenz
local function product(F, C)
  local s, i = {}, 1
  while i <= #F do
    local t, n = P.bracket(F[i], C.tex), 1
    while F[i + n] and P.bracket(F[i + n], C.tex) == t do n = n + 1 end
    s[#s + 1] = exponent(t, n)
    i = i + n
  end
  if #s > 1 then for j, f in ipairs(F) do if #f == 1 and #s == #F and not P.negative(f[1]) and j == 1 then s[j] = P.tex(f[1], C.tex) .. (#f[1].names == 0 and #F[2] == 1 and "\\cdot " or "") end end end
  return table.concat(s)
end

------------------------------------------------------------------------
-- Texte: ausmultiplizieren
------------------------------------------------------------------------
T.textknown.arithExpand = D.set("equation;gap;steps;order;group")
T.texts.arithExpand = function(a, mm, F, lang)
  local C = { lang = lang, fmt = F }
  setup(C)
  local f = {}
  local n = math.tointeger(tonumber(trim(a[2] or "")))
  if n then
    if n < 1 or n > 30 then warn("arithExpand: Hochzahl von 1 bis 30") n = max(1, min(n, 30)) end
    local L = terms(a[1])
    for i = 1, n do f[i] = L end
  else f = { terms(a[1]), terms(a[2] or "1") } end
  local sq = mm.order == "powers" or (mm.order == nil and n and #f[1] > 2)
  local s = P.sum(P.expand(f, sq), C.tex)
  if K.bool(mm.steps, false) then          -- Zwischenschritt
    local L, mid = f[1], {}
    if n and #L == 2 then
      for k = 0, n do
        local neg = P.negative(L[2]) and k % 2 == 1
        local b = { c = P.negative(L[2]) and -L[2].c or L[2].c, e = L[2].e, names = L[2].names, decimal = L[2].decimal }
        local c = tostring(C0.binomial(n, k))
        local x = {}
        if c ~= "1" then x[1] = c end
        if n - k > 0 then x[#x + 1] = exponent(P.base(L[1], C.tex), n - k) end
        if k > 0 then x[#x + 1] = exponent(P.base(b, C.tex), k) end
        mid[#mid + 1] = (neg and "-" or k > 0 and "+" or "") .. table.concat(x, "\\cdot ")
      end
    else
      local G = { { P.one() } }
      for _, g in ipairs(f) do G[#G + 1] = g end
      local A = { P.one() }
      for _, g in ipairs(f) do
        local B = {}
        for _, x in ipairs(A) do for _, y in ipairs(g) do B[#B + 1] = P.mul(x, y) end end
        A = B
        if #A > 64 then break end
      end
      if #A <= 64 then mid[1] = P.sum(A, C.tex) else warn("steps: zu viele Glieder") end
    end
    if mid[1] and table.concat(mid) ~= s then s = table.concat(mid) .. "=" .. s end
  end
  return T.result(mm, "\\ensuremath{" .. s .. "}", product(f, C))
end

------------------------------------------------------------------------
-- Rechteckmodell: (a+b)(c+d+e)
------------------------------------------------------------------------
-- zeichnet das Gitter; cells[r][c] = Term, kind(term) -> Farbnummer
local function area(C, X, Y, tx, ty, kind, opt)
  local o = C.o
  local x = { 0 } for i, l in ipairs(X) do x[i + 1] = x[i] + l end
  local y = { 0 } for i, l in ipairs(Y) do y[i + 1] = y[i] - l end
  local n = 0
  for r, u in ipairs(ty) do
    for c, t in ipairs(tx) do
      n = n + 1
      if opt.stage then o:stage(opt.stage(r, c, n)) end
      local p = P.mul(t, u)
      o:rect("arith cell, " .. part(kind(p)), x[c], y[r + 1], x[c + 1], y[r])
      local hide = opt.hide and opt.hide(n)
      if opt.labels and (not hide or C.sol) then
        local s = P.tex(p, C.tex)
        if T.width(s) * opt.shrink < X[c] and Y[r] > 0.32 * opt.shrink then
          o:node("arith cell label" .. (opt.shrink < 1 and ", font=\\footnotesize" or "") .. (hide and ", arith solution" or ""), { (x[c] + x[c + 1]) / 2, (y[r] + y[r + 1]) / 2 }, m(s))
        end
      end
      if opt.names then o:coordinate(C.name .. "-" .. r .. "-" .. c, { (x[c] + x[c + 1]) / 2, (y[r] + y[r + 1]) / 2 }) end
    end
  end
  return x, y
end
local function kinds(E)
  local I = {}
  for i, t in ipairs(E) do I[t.key] = i end
  return function(p) return I[P.key(p)] end, I
end

T.known.arithAreaModel = "width;lengths;labels;sides;blank;gaps;seed;statement;order"
T.cmd.arithAreaModel = function(q, mm, C, a)
  local o = C.o
  setup(C)
  local A = terms(a[1])
  local B = trim(a[2]) ~= "" and terms(a[2]) or A
  for _, L in ipairs { A, B } do for _, t in ipairs(L) do if P.negative(t) then warn("arithAreaModel: Flaechen brauchen positive Summanden; fuer (a-b)^2 gibt es arithBinomialFormula") end end end
  local ord = { n = 0 }
  local X, Y = lengths(mm.lengths, A, ord), lengths(mm.lengths, B, ord)
  local w = R.num(mm.width, 5)
  local k = w / total(X)
  local num = true
  for _, L in ipairs { A, B } do for _, t in ipairs(L) do if #t.names > 0 then num = false end end end
  if num then local s = min(1, 3 / (total(Y) * k)) for i in ipairs(Y) do Y[i] = max(0.6, Y[i] * k * s) end
  else for i in ipairs(Y) do Y[i] = Y[i] * k end end
  for i in ipairs(X) do X[i] = X[i] * k end
  local E = P.expand({ A, B }, mm.order == "powers" or (mm.order == nil and a[2] == "" and #A > 2))
  local kind = kinds(E)
  if num then kind = function(p) return 1 end end
  local n = #A * #B
  local blank = K.bool(mm.blank, false)
  local G = mm.gaps and T.gapset(mm.gaps, mm.seed, n) or {}
  if num then      -- jedes Teilprodukt eigene Farbe
    local i = 0
    kind = function() i = i + 1 return i end
  end
  local x, y = area(C, X, Y, A, B, kind, { labels = mm.labels ~= "none" and mm.labels ~= "false", shrink = 1, names = true,
    stage = function(_, _, i) return i + 1 end, hide = function(i) return blank or G[i] end })
  o:stage(1)
  if mm.sides ~= "none" and mm.sides ~= "false" then
    for i, t in ipairs(A) do dim(C, "top", x[i], x[i + 1], 0.12, P.tex(t, C.tex)) end
    for i, t in ipairs(B) do dim(C, "left", y[i + 1], y[i], -0.12, P.tex(t, C.tex)) end
  end
  o:rect("arith cell frame", 0, y[#y], x[#x], 0)
  if K.bool(mm.statement, false) then
    o:stage(n + 2)
    local f = product({ A, B }, C)
    if num then
      local L = {}
      for _, u in ipairs(B) do for _, t in ipairs(A) do L[#L + 1] = P.mul(t, u) end end
      local sa, sb = P.expand({ A })[1], P.expand({ B })[1]
      statement(C, 0, y[#y] - 0.55, P.tex(sa, C.tex) .. "\\cdot " .. P.tex(sb, C.tex), L, { gap = blank })
      local s = P.tex(P.mul(sa, sb), C.tex)
      o:node("arith statement, anchor=base west", { 0, y[#y] - 1.15 }, m("\\phantom{" .. P.tex(sa, C.tex) .. "\\cdot " .. P.tex(sb, C.tex) .. "}={}") .. (blank and "\\arithGap{" .. m(s) .. "}" or m(s)))
      o:track(0, y[#y] - 1.35)
    else statement(C, 0, y[#y] - 0.55, f, E, { gap = blank }) end
  end
end

------------------------------------------------------------------------
-- Die drei binomischen Formeln
------------------------------------------------------------------------
T.known.arithBinomialFormula = "names;lengths;size;show;labels;blank;statement"
T.cmd.arithBinomialFormula = function(q, mm, C, a)
  local o = C.o
  setup(C)
  local k = math.tointeger(tonumber(trim(a[1])))
  if k ~= 1 and k ~= 2 and k ~= 3 then warn("arithBinomialFormula: erwartet wird 1, 2 oder 3") k = 1 end
  local L = terms(type(mm.names) == "string" and mm.names or "a,b")
  local ta, tb = L[1], L[2] or P.term("b")
  local len = lengths(mm.lengths, { ta, tb }, { n = 0 })
  local neg = { c = -tb.c, e = tb.e, names = tb.names, decimal = tb.decimal }
  local sa, sb = P.tex(ta, C.tex), P.tex(tb, C.tex)
  local sd, ss = P.sum({ ta, neg }, C.tex), P.sum({ ta, tb }, C.tex)
  local ab, a2, b2 = P.mul(ta, tb), P.mul(ta, ta), P.mul(tb, tb)
  local tab = P.tex(ab, C.tex)
  local blank = K.bool(mm.blank, false)
  local labels = mm.labels ~= "none" and mm.labels ~= "false"
  local function lab(p, s, small)
    if labels and (not blank or C.sol) then o:node("arith cell label" .. (small and ", font=\\footnotesize" or "") .. (blank and ", arith solution" or ""), p, m(s)) end
  end
  local say = K.bool(mm.statement, false)
  if len[1] <= len[2] and k > 1 then warn("lengths: die erste Laenge muss groesser sein als die zweite") len = { 1.7, 0.7 } end
  if k > 1 and not mm.lengths then len[2] = len[1] * 0.4 end
  if k == 1 then
    local s = R.num(mm.size, 4) / (len[1] + len[2])
    local X = { len[1] * s, len[2] * s }
    local E = P.expand({ { ta, tb }, { ta, tb } })
    local x, y = area(C, X, X, { ta, tb }, { ta, tb }, kinds(E), { labels = labels, shrink = 1, names = true,
      stage = function(r, c) return r == c and (r == 1 and 2 or 4) or 3 end, hide = function() return blank end })
    o:stage(1)
    for i, t in ipairs { sa, sb } do dim(C, "top", x[i], x[i + 1], 0.12, t) dim(C, "left", y[i + 1], y[i], -0.12, t) end
    o:rect("arith cell frame", 0, y[3], x[3], 0)
    if say then o:stage(5) statement(C, 0, y[3] - 0.55, "(" .. ss .. ")^{2}", E, { gap = blank }) end
    return
  end
  if k == 2 then
    local E = P.expand({ { ta, neg }, { ta, neg } })
    local equation = mm.show == "equation"
    local s = R.num(mm.size, equation and 2 or 4) / len[1]
    local A, B = len[1] * s, len[2] * s
    local d = A - B
    if not equation then
      o:stage(2)
      o:rect("arith cell, arith part 4", 0, -d, d, 0) lab({ d / 2, -d / 2 }, "(" .. sd .. ")^{2}")
      o:stage(3)
      o:rect("arith cell, arith part 2", d, -d, A, 0) o:rect("arith cell, arith part 3", d, -A, A, -d)
      o:stage(4)
      o:rect("arith cell, arith part 2", 0, -A, d, -d)
      o:stage(3)
      if B > T.width(sb) + T.width(sd) + 0.35 then lab({ d + B / 2, -d / 2 }, sb .. "(" .. sd .. ")")
      elseif labels and (not blank or C.sol) then o:node("arith cell label, rotate=90" .. (blank and ", arith solution" or ""), { d + B / 2, -d / 2 }, m(sb .. "(" .. sd .. ")")) end
      lab({ d + B / 2, -d - B / 2 }, P.tex(b2, C.tex))
      o:stage(4)
      lab({ d / 2, -d - B / 2 }, sb .. "(" .. sd .. ")")
      o:stage(1)
      o:rect("arith cell frame", 0, -A, A, 0)
      dim(C, "top", 0, d, 0.12, sd) dim(C, "top", d, A, 0.12, sb) dim(C, "top", 0, A, 0.72, sa)
      dim(C, "left", -d, 0, -0.12, sd) dim(C, "left", -A, -d, -0.12, sb)
      if say then
        o:stage(5)
        statement(C, 0, -A - 0.55, "(" .. sd .. ")^{2}", E, { gap = blank, style = function(i) return "arith part " .. ({ 1, 2, 3 })[i] end })
      end
      return
    end
    -- Bildgleichung: a^2 - ab - ab + b^2 = (a-b)^2
    local x = 0
    local function square(j, sign, draw, text)
      o:stage(j)
      if sign then o:node("arith operator", { x + 0.28, -A / 2 }, m(sign)) x = x + 0.56 end
      o:rect("arith ghost", x, -A, x + A, 0)
      draw(x)
      if labels then o:node("arith dimension label, anchor=north" .. (blank and "" or ""), { x + A / 2, -A - 0.08 }, blank and "\\arithGap{" .. m(text) .. "}" or m(text)) end
      o:track(x + A, -A - 0.6)
      x = x + A
    end
    square(1, nil, function(u)
      o:rect("arith cell, arith part 1", u, -A, u + A, 0)
      dim(C, "top", u, u + A, 0.12, sa) dim(C, "left", -A, 0, u - 0.12, sa) end, P.tex(a2, C.tex))
    square(2, "-", function(u) o:rect("arith cell, arith part 2", u + d, -A, u + A, 0) dim(C, "top", u + d, u + A, 0.12, sb) end, tab)
    square(3, "-", function(u) o:rect("arith cell, arith part 2", u, -A, u + A, -d) end, tab)
    square(4, "+", function(u) o:rect("arith cell, arith part 3", u + d, -A, u + A, -d) end, P.tex(b2, C.tex))
    square(5, "=", function(u) o:rect("arith cell, arith part 4", u, -d, u + d, 0) dim(C, "top", u, u + d, 0.12, sd) end, "(" .. sd .. ")^{2}")
    return
  end
  -- 3: a^2 - b^2 umlegen zu (a+b)(a-b)
  local s = R.num(mm.size, 3.4) / len[1]
  local A, B = len[1] * s, len[2] * s
  local d = A - B
  local only = mm.show
  o:stage(1)
  local x = 0
  if only ~= "result" then
    o:rect("arith cell, arith part 1", 0, -d, A, 0) lab({ A / 2, -d / 2 }, sa .. "(" .. sd .. ")")
    o:rect("arith cell, arith part 2", 0, -A, d, -d) lab({ d / 2, -d - B / 2 }, sb .. "(" .. sd .. ")")
    o:rect("arith removed", d, -A, A, -d) lab({ d + B / 2, -d - B / 2 }, P.tex(b2, C.tex))
    dim(C, "top", 0, A, 0.12, sa) dim(C, "left", -d, 0, -0.12, sd) dim(C, "left", -A, -d, -0.12, sb)
    dim(C, "bottom", 0, d, -A - 0.12, sd) dim(C, "bottom", d, A, -A - 0.12, sb)
    x = A
  end
  if only == nil or only == true or only == "both" then
    o:stage(2)
    o:line("arith exchange", { A + 0.3, -d / 2 }, { A + 1.2, -d / 2 })
    x = A + 2 + T.width(sd)
  end
  if only ~= "start" then
    o:stage(2)
    if only == "result" then x = 0 end
    o:rect("arith cell, arith part 1", x, -d, x + A, 0) lab({ x + A / 2, -d / 2 }, sa .. "(" .. sd .. ")")
    o:rect("arith cell, arith part 2", x + A, -d, x + A + B, 0)
    if labels and (not blank or C.sol) then o:node("arith cell label, rotate=90" .. (blank and ", arith solution" or ""), { x + A + B / 2, -d / 2 }, m(sb .. "(" .. sd .. ")")) end
    dim(C, "top", x, x + A, 0.12, sa) dim(C, "top", x + A, x + A + B, 0.12, sb) dim(C, "left", -d, 0, x - 0.12, sd)
  end
  if say then
    o:stage(3)
    local y = only == "result" and -d - 0.55 or -A - 1.1
    local r = "(" .. ss .. ")(" .. sd .. ")"
    o:node("arith statement, anchor=base west", { 0, y }, m(P.tex(a2, C.tex) .. "-" .. P.tex(b2, C.tex) .. "={}") .. (blank and "\\arithGap{" .. m(r) .. "}" or m(r)))
    o:track(0, y - 0.25)
  end
end

------------------------------------------------------------------------
-- Potenzen als Rechteck: (a+b)^4 = ((a+b)^2)^2
------------------------------------------------------------------------
T.known.arithPowerArea = "width;lengths;labels;sides;statement;order"
T.cmd.arithPowerArea = function(q, mm, C, a)
  local o = C.o
  setup(C)
  local L = terms(a[1])
  positive(L, "arithPowerArea")
  local n = math.tointeger(tonumber(trim(a[2]))) or 2
  if n < 2 then warn("arithPowerArea: Hochzahl ab 2") n = 2 end
  if (#L) ^ n > 1100 then
    while (#L) ^ n > 1100 do n = n - 1 end
    warn("arithPowerArea: zu viele Felder, gezeichnet wird die Hochzahl " .. n)
  end
  local len = lengths(mm.lengths, L, { n = 0 })
  local function side(k)
    local S = { { t = P.one(), l = 1 } }
    for _ = 1, k do
      local Z = {}
      for _, s in ipairs(S) do for i, t in ipairs(L) do Z[#Z + 1] = { t = P.mul(s.t, t), l = s.l * len[i] } end end
      S = Z
    end
    return S
  end
  local h, v = side((n + 1) // 2), side(n // 2)
  local X, Y, tx, ty = {}, {}, {}, {}
  for i, s in ipairs(h) do X[i], tx[i] = s.l, s.t end
  for i, s in ipairs(v) do Y[i], ty[i] = s.l, s.t end
  local w = R.num(mm.width, 7)
  local kx = w / total(X)
  -- ungerade Hochzahl: die Hoehe behaelt den Massstab von (a+b)^k zu (a+b)^(k+1)
  local ky = n % 2 == 0 and kx or w * 0.5 / total(Y)
  for i in ipairs(X) do X[i] = X[i] * kx end
  for i in ipairs(Y) do Y[i] = Y[i] * ky end
  local F = {} for i = 1, n do F[i] = L end
  local E = P.expand(F, mm.order == "powers" or (mm.order == nil and #L > 2))
  local kind = kinds(E)
  local x, y = area(C, X, Y, tx, ty, kind, { labels = mm.labels ~= "none" and mm.labels ~= "false", shrink = 0.8, names = true,
    stage = function(r, c) return kind(P.mul(tx[c], ty[r])) + 1 end })
  o:stage(1)
  for i = 1, #h - 1 do if i % (#h // #L) == 0 then o:line("arith cell frame", { x[i + 1], 0 }, { x[i + 1], y[#y] }) end end
  for i = 1, #v - 1 do if i % (#v // #L) == 0 then o:line("arith cell frame", { 0, y[i + 1] }, { x[#x], y[i + 1] }) end end
  o:rect("arith cell frame", 0, y[#y], x[#x], 0)
  if mm.sides ~= "none" and mm.sides ~= "false" then
    local function sides(S, from, horizontal)
      for i, s in ipairs(S) do
        local t = P.tex(s.t, C.tex)
        local l = horizontal and X[i] or Y[i]
        if horizontal and T.width(t) * 0.85 < l then dim(C, "top", x[i], x[i + 1], 0.12, t)
        elseif not horizontal and l > 0.3 then dim(C, "left", y[i + 1], y[i], -0.12, t)
        elseif horizontal then o:line("arith dimension", { x[i], 0.12 }, { x[i + 1], 0.12 })
        else o:line("arith dimension", { -0.12, y[i] }, { -0.12, y[i + 1] }) end
      end
    end
    sides(h, nil, true) sides(v, nil, false)
    local b = P.bracket(L, C.tex)
    dim(C, "top", 0, x[#x], 0.68, exponent(b, (n + 1) // 2))
    dim(C, "right", y[#y], 0, x[#x] + 0.12, exponent(b, n // 2))
  end
  if K.bool(mm.statement, false) then
    o:stage(1)
    local per = 7
    local row, i = 0, 1
    if #E <= per then statement(C, 0, y[#y] - 0.55, exponent(P.bracket(L, C.tex), n), E, { stage = 1 })
    else o:node("arith statement, anchor=north west, text width=" .. K.fmt(max(8, w)) .. "cm", { 0, y[#y] - 0.2 }, m(exponent(P.bracket(L, C.tex), n) .. "=" .. P.sum(E, C.tex):gsub("([%+%-])", "%%\n%1")))
      o:track(0, y[#y] - 0.3 - 0.45 * ceil(T.width(P.sum(E, C.tex)) / max(8, w))) end
  end
end

------------------------------------------------------------------------
-- Wuerfel: (a+b)^3, (a+b+c)^3, a^3-b^3; Hochzahl 4 und mehr als Reihe von Wuerfeln
------------------------------------------------------------------------
local function facets(V, b)        -- sichtbare Seiten eines Quaders {x1,y1,z1,x2,y2,z2}
  local out = {}
  local function quad(i, val, s)
    if V.v[i] * s <= 1e-9 then return end
    local j, k = i % 3 + 1, (i + 1) % 3 + 1
    local pts = {}
    for _, c in ipairs { { 0, 0 }, { 1, 0 }, { 1, 1 }, { 0, 1 } } do
      local p = {}
      p[i] = val
      p[j] = b[j + 3 * c[1]]
      p[k] = b[k + 3 * c[2]]
      pts[#pts + 1] = { V.proj(p) }
    end
    out[#out + 1] = { pts = pts, axis = i }
  end
  for i = 1, 3 do quad(i, b[i + 3], 1) quad(i, b[i], -1) end
  return out
end
local shade = { "arith face side", "arith face front", "arith face top" }
T.known.arithCube = "power;kind;lengths;size;explode;view;show;labels;statement;order"
T.cmd.arithCube = function(q, mm, C, a)
  local o = C.o
  setup(C)
  local View = require("hhgym-base-view")
  local L = terms(a[1])
  positive(L, "arithCube")
  local diff = mm.kind == "difference"
  local n = floor(R.num(mm.power, 3))
  if n < 3 then warn("arithCube: power ab 3") n = 3 end
  if diff and (n > 3 or #L ~= 2) then warn("kind=difference: nur a^3-b^3 mit zwei Buchstaben") n = 3 end
  if (#L) ^ (n - 3) > 16 then
    while (#L) ^ (n - 3) > 16 do n = n - 1 end
    warn("arithCube: zu viele Wuerfel, gezeichnet wird power=" .. n)
  end
  if #L > 4 then warn("arithCube: hoechstens vier Summanden") while #L > 4 do table.remove(L) end end
  local len = lengths(mm.lengths, L, { n = 0 })
  if diff and len[1] <= len[2] then warn("lengths: a muss groesser sein als b") len = { 1.7, 1 } end
  local az, el = View.angles(mm.view, 30, 25)
  if az % 90 < 1 or az % 90 > 89 or el < 1 or el > 89 then warn("arithCube: view zeigt nur eine oder zwei Seiten") end
  local size = R.num(mm.size, n > 3 and 2 or 3)
  local scale = size / (diff and len[1] or total(len))
  local ex = mm.explode == true and 0.35 or R.num(mm.explode, 0)
  local V = View.new { az = az, el = el, scale = 1 }
  local F = {} for i = 1, n do F[i] = L end
  local E, kind
  local boxes = {}
  if diff then
    local ta, tb = L[1], L[2]
    local d = len[1] - len[2]
    local A, B = len[1], len[2]
    local td = P.term(P.tex(ta, C.tex) .. "-" .. P.tex(tb, C.tex))
    E = { P.mul(P.mul(ta, ta), td), P.mul(P.mul(ta, tb), td), P.mul(P.mul(tb, tb), td) }
    boxes = { { b = { 0, 0, 0, A, A, d }, s = { 0, 0, 0 }, k = 1, t = E[1] }, { b = { 0, 0, d, A, d, A }, s = { 0, 0, 1 }, k = 2, t = E[2] },
      { b = { 0, d, d, d, A, A }, s = { 0, 1, 1 }, k = 3, t = E[3] } }
    if not (az > 0 and az < 90 and el > 0) then warn("kind=difference: view mit Azimut 0 bis 90 und positiver Hoehe zeigt die Luecke") az, el = 30, 25 V = View.new { az = az, el = el } end
  else
    E = P.expand(F, mm.order == "powers" or (mm.order == nil and #L > 2))
    kind = kinds(E)
    local at = { 0 }
    for i, l in ipairs(len) do at[i + 1] = at[i] + l end
    for i, u in ipairs(L) do for j, v in ipairs(L) do for k, w in ipairs(L) do
      boxes[#boxes + 1] = { b = { at[i], at[j], at[k], at[i + 1], at[j + 1], at[k + 1] }, s = { i - 1, j - 1, k - 1 },
        t = P.mul(P.mul(u, v), w), ord = i * (V.v[1] > 0 and 1 or -1) + j * (V.v[2] > 0 and 1 or -1) + k * (V.v[3] > 0 and 1 or -1) }
    end end end
    for i, b in ipairs(boxes) do b.i = i end
    table.sort(boxes, function(x, y) if x.ord ~= y.ord then return x.ord < y.ord end return x.i < y.i end)
  end
  local function drawbox(b, off, k, x0, y0, e)
    local c = {}
    for i = 1, 3 do local sh = b.s[i] * e + (off and off[i] or 0) c[i] = (b.b[i] + sh) * scale c[i + 3] = (b.b[i + 3] + sh) * scale end
    for _, f in ipairs(facets(V, c)) do
      local pts = {}
      for j, p in ipairs(f.pts) do pts[j] = { p[1] + x0, p[2] + y0 } end
      o:poly("arith cell, " .. part(k) .. ", " .. shade[f.axis], pts, true)
    end
    return c
  end
  local show = type(mm.show) == "string" and mm.show or "cube"
  local withlabels = mm.labels ~= "none" and mm.labels ~= "false"
  local bottom, x0 = 0, 0
  local stage = 1
  if show ~= "pieces" then
    -- alle Auswahlen der uebrigen Faktoren: je ein Wuerfel
    local W = { { t = P.one(), names = {} } }
    for _ = 4, n do
      local Z = {}
      for _, w in ipairs(W) do for _, t in ipairs(L) do local nm = { table.unpack(w.names) } nm[#nm + 1] = P.tex(t, C.tex) Z[#Z + 1] = { t = P.mul(w.t, t), names = nm } end end
      W = Z
    end
    local lx, hx, ly, hy = 1e9, -1e9, 1e9, -1e9
    for _, b in ipairs(boxes) do
      for i = 0, 7 do
        local p = {}
        for j = 1, 3 do local up = (i >> (j - 1)) & 1 p[j] = (b.b[j + 3 * up] + b.s[j] * ex) * scale end
        local x, y = V.proj(p)
        lx, hx, ly, hy = min(lx, x), max(hx, x), min(ly, y), max(hy, y)
      end
    end
    local per = min(#W, #L == 2 and 4 or #L)
    for wi, w in ipairs(W) do
      local c = (wi - 1) % per
      local rr = (wi - 1) // per
      local ox = c * (hx - lx + 0.8) - lx
      local oy = -rr * (hy - ly + 1) - hy
      for bi, b in ipairs(boxes) do
        o:stage(diff and bi + 1 or n > 3 and wi or kind(b.t) + 1)
        drawbox(b, nil, diff and b.k or kind(P.mul(b.t, w.t)), ox, oy, ex)
      end
      o:stage(n > 3 and wi or #E + 1)      -- Kanten erst am ganzen Wuerfel
      if withlabels then
        -- Kanten beschriften: x-Kante vorn unten, y-Kante rechts unten, z-Kante links
        local top = diff and len[1] or total(len)
        local function edge(p, q2, t, anchor)
          local x, y = V.proj { (p[1] + q2[1]) / 2 * scale, (p[2] + q2[2]) / 2 * scale, (p[3] + q2[3]) / 2 * scale }
          o:node("arith dimension label, " .. (n > 3 and "font=\\footnotesize, " or "") .. "anchor=" .. anchor, { x + ox, y + oy }, m(t))
          o:track(x + ox + (anchor:find("east") and -0.3 or 0.3), y + oy + (anchor:find("north") and -0.35 or 0))
        end
        local pos = 0
        local e0 = ex * (#L - 1)
        if az > 0 and az < 90 and el > 0 then
          if diff then
            local sa, sb = P.tex(L[1], C.tex), P.tex(L[2], C.tex)
            edge({ top, 0, 0 }, { top, top, 0 }, sa, "north") edge({ 0, top, 0 }, { top, top, 0 }, sa, "north west")
            local d = len[1] - len[2]
            edge({ top, 0, 0 }, { top, 0, d }, sa .. "-" .. sb, "east") edge({ top, 0, d + ex }, { top, 0, top + ex }, sb, "east")
          else
            for i, t in ipairs(L) do
              local s1, l = pos + (i - 1) * ex, len[i]
              local nm = P.sum({ t }, C.tex):gsub("^%((.*)%)$", "%1")
              edge({ top + e0, s1, 0 }, { top + e0, s1 + l, 0 }, nm, "north")
              edge({ s1, top + e0, 0 }, { s1 + l, top + e0, 0 }, nm, "north west")
              edge({ top + e0, 0, s1 }, { top + e0, 0, s1 + l }, nm, "east")
              pos = pos + l
            end
          end
        end
      end
      if n > 3 then
        o:node("arith dimension label, anchor=south", { ox + (lx + hx) / 2, oy + hy + 0.05 }, m(table.concat(w.names, "\\cdot ") .. "\\cdot " .. exponent(P.bracket(L, C.tex), 3)))
        o:track(ox, oy + hy + 0.5)
      end
      bottom = min(bottom, oy + ly - 0.35)
      x0 = max(x0, ox + hx)
    end
    x0 = x0 + 0.9
  end
  if show == "pieces" or show == "both" then
    -- je Sorte ein Stueck, darunter Anzahl und Volumen
    local seen, S = {}, {}
    for _, b in ipairs(boxes) do local k = diff and b.k or kind(b.t) if not seen[k] or b.i and b.i < seen[k].i then if not seen[k] then S[#S + 1] = k end seen[k] = b end end
    table.sort(S)
    if n > 3 then warn("show=pieces: nur fuer power=3") end
    local y0 = show == "both" and bottom - 0.3 or 0
    local x, rowh, per = 0, 0, R.num(mm.width, 11)
    for _, k in ipairs(S) do
      local b = seen[k]
      local c = { b = { 0, 0, 0, b.b[4] - b.b[1], b.b[5] - b.b[2], b.b[6] - b.b[3] }, s = { 0, 0, 0 } }
      local lx, hx, ly, hy = 1e9, -1e9, 1e9, -1e9
      for i = 0, 7 do
        local u, v = V.proj { c.b[1 + 3 * (i & 1)] * scale, c.b[2 + 3 * ((i >> 1) & 1)] * scale, c.b[3 + 3 * ((i >> 2) & 1)] * scale }
        lx, hx, ly, hy = min(lx, u), max(hx, u), min(ly, v), max(hy, v)
      end
      local count = 0
      for _, z in ipairs(boxes) do if (diff and z.k or not diff and kind(z.t)) == k then count = count + 1 end end
      local t = (count > 1 and count .. "\\cdot " or "") .. P.tex(b.t, C.tex)
      local w = max(hx - lx, T.width(t)) + 0.55
      if x > 0 and x + w > 12 then x = 0; y0 = y0 - rowh - 0.75; rowh = 0 end
      o:stage(k + 1)
      drawbox(c, nil, k, x + w / 2 - (lx + hx) / 2, y0 - size * 0.95 - ly, 0)
      if withlabels then o:node("arith dimension label, anchor=north", { x + w / 2, y0 - size * 0.95 - 0.08 }, m(t)) end
      o:track(x + w, y0 - size * 0.95 - 0.5)
      x, rowh = x + w, size * 0.95
      bottom = min(bottom, y0 - size * 0.95 - 0.55)
    end
  end
  if K.bool(mm.statement, false) then
    o:stage(1)
    local left = diff and P.tex(P.power(L[1], 3), C.tex) .. "-" .. P.tex(P.power(L[2], 3), C.tex) or exponent(P.bracket(L, C.tex), n)
    if #E <= 6 then statement(C, 0, bottom - 0.55, left, E, { stage = n == 3 and 1 or nil })
    else
      local s = P.sum(E, C.tex)
      o:node("arith statement, anchor=north west, text width=9cm", { 0, bottom - 0.2 }, m(left .. "=" .. s))
      o:track(9, bottom - 0.3 - 0.45 * ceil(T.width(left .. s) / 9))
    end
  end
end

------------------------------------------------------------------------
-- Pascalsches Dreieck und Pascalsche Pyramide
------------------------------------------------------------------------
T.known.arithPascal = "rows;show;mark;add;sums;modulo;frame;expansion;names;blank;gaps;seed;pattern;at"
T.cmd.arithPascal = function(q, mm, C, a)
  local G = require("hhgym-base-pascal")
  setup(C)
  local n = max(0, min(60, floor(R.num(mm.rows, 5))))
  local show = type(mm.show) == "string" and mm.show or "numbers"
  if show ~= "numbers" and show ~= "binomials" and show ~= "none" then warn("show: numbers, binomials oder none") show = "numbers" end
  local marks = {}
  for _, e in ipairs(G.pairs(mm.mark, warn)) do marks[e[1] .. ":" .. e[2]] = "arithcolor" end
  local blank = K.bool(mm.blank, false)
  local S = mm.gaps and T.gapset(mm.gaps, mm.seed, (n + 1) * (n + 2) // 2) or {}
  local L = terms(type(mm.names) == "string" and mm.names or "a,b")
  local text
  if K.bool(mm.expansion, false) then
    if n > 8 then warn("expansion: hoechstens bis Zeile 8") else
      text = function(i)
        local F = {} for j = 1, i do F[j] = L end
        return m(P.bracket(L, C.tex) .. "^{" .. i .. "}=" .. P.sum(P.expand(F), C.tex))
      end
    end
  end
  local cols = { "arithpart1", "arithpart2", "arithpart3", "arithpart4", "arithpart5", "arithpart6", "arithpart7", "arithpart8" }
  G.draw(C.o, { rows = n, show = show, mark = marks, add = G.pairs(mm.add, warn), sums = K.bool(mm.sums, false),
    modulo = mm.modulo and max(2, floor(R.num(mm.modulo, 2))), frame = K.bool(mm.frame, false), style = "arith pascal", name = C.name, warn = warn,
    pattern = G.pattern(mm, warn, q.lang ~= "en"),
    number = function(v, i, j)
      local hide = i and ((blank and j > 0 and j < i) or S[i * (i + 1) // 2 + j + 1])
      if hide and not C.sol then return "\\arithemptybox" end
      local s = m(N.tex(N.parse(tostring(v)), C.fmt))
      return hide and "\\arithSolution{" .. s .. "}" or s
    end,
    power = function(i) return N.tex(N.parse(tostring(C0.power(2, i))), C.fmt) end,
    color = function(r) return cols[(r - 1) % 8 + 1] end, rowtext = text, stages = true })
  if text then C.o:track(n * 0.5 + (K.bool(mm.sums, false) and 2.4 or 0.6) + 1.3 + T.width(text(n)), 0) end
end

T.known.arithPascalPyramid = "layers;show;names;blank;gaps;seed;columns"
T.cmd.arithPascalPyramid = function(q, mm, C, a)
  local o = C.o
  setup(C)
  local L = terms(type(mm.names) == "string" and mm.names or "a,b,c")
  if #L ~= 3 then warn("arithPascalPyramid: names braucht drei Buchstaben") L = terms("a,b,c") end
  local list = {}
  for _, x in ipairs(R.list(type(mm.layers) == "string" and mm.layers:gsub("(%d+):(%d+)$", "%1:%2:1") or "0:3:1")) do list[#list + 1] = max(0, min(12, floor(x + 0.5))) end
  local show = mm.show == "terms" and "terms" or mm.show == "both" and "both" or "numbers"
  local blank = K.bool(mm.blank, false)
  local dx = show == "numbers" and 0.85 or 1.35
  local dy = show == "both" and 0.95 or show == "terms" and 0.75 or 0.72
  local per = max(1, floor(R.num(mm.columns, 4)))
  local cells = 0
  for _, n in ipairs(list) do cells = cells + (n + 1) * (n + 2) // 2 end
  local S = mm.gaps and T.gapset(mm.gaps, mm.seed, cells) or {}
  local mg = show == "terms" and 0.8 or 0.5         -- Rand neben den Zahlen
  local depth = show == "both" and 0.55 or 0.36
  local x0, y0, low, c = 0, 0, 0, 0
  for li, n in ipairs(list) do
    if li > 1 and (li - 1) % per == 0 then x0, y0 = 0, low - mg * 2 * dy / dx - 0.1 end
    o:stage(li)
    local w = max((n + depth / dy) * dx + 2 * mg, 1.6)
    local xm = x0 + w / 2
    local hw = (n + depth / dy) * dx / 2 + mg
    o:poly("arith pyramid layer", { { xm, y0 + mg * 2 * dy / dx }, { xm - hw, y0 - n * dy - depth }, { xm + hw, y0 - n * dy - depth } }, true)
    for i = 0, n do
      for j = 0, i do      -- a^(n-i) b^(i-j) c^j
        local e = { n - i, i - j, j }
        local v = tostring(C0.arrangements(e))
        local t = P.mul(P.mul(P.power(L[1], e[1]), P.power(L[2], e[2])), P.power(L[3], e[3]))
        local st = P.tex(t, C.tex)
        c = c + 1
        local hide = (blank and v ~= "1") or S[c]
        local num = m(N.tex(N.parse(v), C.fmt))
        if hide then num = C.sol and "\\arithSolution{" .. num .. "}" or "\\arithemptybox" end
        local p = { xm + (j - i / 2) * dx, y0 - i * dy }
        local s = num
        if show == "terms" then t.c = t.c * math.tointeger(tonumber(v)) s = m(P.tex(t, C.tex)) if hide then s = C.sol and "\\arithSolution{" .. s .. "}" or "\\arithemptybox" end end
        o:node("arith pascal, name=" .. C.name .. "-" .. n .. "-" .. i .. "-" .. j, p, s)
        if show == "both" then o:node("arith pyramid term, anchor=north", { p[1], p[2] - 0.2 }, m(st)) end
      end
    end
    o:node("arith dimension label, anchor=north", { xm, y0 - n * dy - depth - 0.08 }, m(P.bracket(L, C.tex) .. "^{" .. n .. "}"))
    low = min(low, y0 - n * dy - depth - 0.6)
    o:track(x0, y0 + mg * 2 * dy / dx) o:track(x0 + w, low)
    x0 = x0 + max(w, 1.9) + 0.3
  end
end
end
