-- hhgym-analysis-series.lua -- Bibliothek series: Partialsummen, Konvergenzkriterien, Potenzreihen, Satz von Taylor
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--   q = T.seriesread(C, "x^n/n!")   Glieder mit n!, (-1)^n: q.at(n), q.sum(n), q.ratio (Term |a_{n+1}/a_n|), q.body (Formel), q.first
return function(T)
  T.need("limits,integral")
  local A, S, E, K, Cal = T.A, T.S, T.E, T.K, T.Cal
  local H = require("hhgym-cas-cluster")
  local abs, max, min, huge = math.abs, math.max, math.min, math.huge
  local one, zero, N = E.new(1), E.new(0), E.var("n")
  local function val(t) return E.value(t, {}) end
  local function term(C, s) local t, err = A.term(s, C.o) if not E.is(t) then T.fail(err or "'" .. tostring(s) .. "' ist keine Zahl") end return t end
  local function s(C, t) return A.short(t, C.o) end
  local function off(v) return v == "none" or v == "false" end
  local function shift(t, k) return E.subst(t, { n = N + (k or 1) }) end
  local function lim(C, t) local ok, r = pcall(Cal.limit, t, "n", "inf", nil, C.o) return ok and r and r.kind ~= "open" and r or nil end

  ----------------------------------------------------------------------
  -- Glieder lesen
  ----------------------------------------------------------------------
  local function read(C, text)
    local src = K.trim(K.stripbraces(K.trim(text)))
    local first
    src = src:gsub("%s+from%s+(%-?%d+)%s*$", function(v) first = tonumber(v) return "" end)
    src = src:gsub("^%a_?{?n}?%s*=%s*", "")
    local q = { src = src, facts = {} }
    local t = src
    -- Vorzeichen (-1)^n
    t = t:gsub("%(%s*%-%s*1%s*%)%^(%b())", function(e)
      q.alternating = E.value(E.parse(e), { n = 0 }) % 2 == 0 and 1 or -1 return "1" end)
    t = t:gsub("%(%s*%-%s*1%s*%)%^n", function() q.alternating = 1 return "1" end)
    -- Fakultaeten
    local function fact(a) q.facts[#q.facts + 1] = E.parse(a) return "(g_" .. #q.facts .. ")" end
    t = t:gsub("(%b())!", fact):gsub("(%w+)!", fact)
    q.t = E.parse(t)
    if not E.is(q.t) then
      -- negative Grundzahl: (-1/2)^n
      local base = t:match("%(%s*%-([^%(%)]+)%)%^n")
      if base then q.alternating = -(q.alternating or 1) == -1 and (q.alternating and nil or 1) or 1 t = t:gsub("%(%s*%-([^%(%)]+)%)%^n", "(%1)^n") q.t = E.parse(t) end
    end
    if not E.is(q.t) then T.fail("Glied '" .. src .. "' nicht lesbar") end
    local env = function(n)
      local v = { n = n }
      for i, f in ipairs(q.facts) do local x = E.value(f, { n = n }) local p = 1 for j = 2, x do p = p * j end if x < 0 then p = 0 / 0 end v["g_" .. i] = p end
      return v
    end
    function q.size(n) return E.value(q.t, env(n)) end
    function q.sign(n) return q.alternating and q.alternating * (n % 2 == 0 and 1 or -1) or 1 end
    function q.at(n) return q.sign(n) * q.size(n) end
    -- Quotient der Betraege als Term; Fakultaeten gekuerzt
    local r = shift(q.t)
    for i, f in ipairs(q.facts) do
      local g = E.var("g_" .. i)
      local k = val(shift(f) - f)
      local p = g
      for j = 1, k do p = p * (f + j) end
      r = E.subst(r, { ["g_" .. i] = p })
    end
    local ok, ratio = pcall(function() return r / q.t end)
    q.ratio = ok and ratio or nil
    if q.ratio then for i = 1, #q.facts do if E.has(q.ratio, "g_" .. i) then q.ratio = nil break end end end
    q.first = first
    if not q.first then for i = 0, 20 do local y = q.at(i) if y == y and abs(y) < huge then q.first = i break end end end
    q.first = q.first or 1
    -- Formel
    local function tex(u) return H.inputtex(u, C.o) end
    local k, marks = 0, {}
    local function mark(a) k = k + 1 marks[k] = a return "(g_" .. k .. ")" end
    local f = src:gsub("(%b())!", mark):gsub("(%w+)!", mark)
    local ok2, b = pcall(tex, f)
    b = ok2 and b or s(C, q.t)
    for i, a in ipairs(marks) do
      local inner = a:match("^%((.*)%)$")
      local r1 = (inner and not inner:match("^%w+$") and "\\left(" .. s(C, E.parse(inner)) .. "\\right)" or inner or a) .. "!"
      r1 = r1:gsub("%%", "%%%%"):gsub("\\", "\\")
      b = b:gsub("\\left%(g_{" .. i .. "}\\right%)", function() return r1 end):gsub("g_{" .. i .. "}", function() return r1 end):gsub("g_" .. i, function() return r1 end)
    end
    q.body = b
    return q
  end
  T.seriesread = read
  local function partial(q, n) local x = 0 for k = q.first, n do x = x + q.at(k) end return x end
  -- geometrisch? dann a (erstes Glied) und Quotient
  local function geometric(q)
    if q.ratio and not E.has(q.ratio, "n") and #q.facts == 0 then
      local r = q.alternating and -q.ratio or q.ratio
      local a = E.subst(q.t, { n = E.new(q.first) })
      if q.alternating then a = a * q.sign(q.first) end
      return a, r
    end
  end
  -- Urteil: { verdict = "convergent"|"divergent"|nil, by = .., limit-Terme }
  local function judge(C, q)
    if q.judged then return q.judged end
    local r = {}
    q.judged = r
    local a, g = geometric(q)
    if a then r.by, r.a, r.q = "geometric", a, g r.verdict = abs(val(g)) < 1 and "convergent" or "divergent" if r.verdict == "convergent" then r.t = a / (1 - g) r.x = val(r.t) end return r end
    if q.ratio then r.ratio = lim(C, q.ratio) end
    if r.ratio then
      local L = r.ratio.kind == "finite" and val(r.ratio.t) or huge
      if L < 1 - 1e-12 then r.verdict, r.by = "convergent", "ratio" elseif L > 1 + 1e-12 then r.verdict, r.by = "divergent", "ratio" end
    end
    if not r.verdict and #q.facts == 0 then
      local z = lim(C, q.t)
      r.zero = z
      if z and not (z.kind == "finite" and z.t:iszero()) then r.verdict, r.by = "divergent", "necessary"
      elseif q.alternating then
        local good = true
        for n = max(q.first, 3), 60 do if q.size(n + 1) > q.size(n) + 1e-15 then good = false end end
        if good then r.verdict, r.by = "convergent", "leibniz" end
      else
        for _, p in ipairs { 1, 2, 3, 4, { 1, 2 }, { 3, 2 }, { 1, 3 }, { 2, 3 }, { 4, 3 }, { 5, 2 } } do
          local pt = type(p) == "table" and E.new(p[1]) / p[2] or E.new(p)
          local c = lim(C, q.t * E.parse("n^(" .. E.text(pt) .. ")"))
          if c and c.kind == "finite" and not c.t:iszero() then r.p, r.c, r.by = pt, c.t, "comparison" r.verdict = val(pt) > 1 and "convergent" or "divergent" break end
        end
      end
    end
    return r
  end
  T.seriesjudge = judge
  local known = { ["1/n^2"] = "pi^2/6", ["1/n^4"] = "pi^4/90", ["1/n!"] = "e", ["(-1)^(n+1)/n"] = "ln(2)", ["(-1)^n/n"] = "-ln(2)", ["(-1)^n/(2n+1)"] = "pi/4", ["1/(n*(n+1))"] = "1" }
  local firsts = { ["1/n!"] = 0, ["(-1)^n/(2n+1)"] = 0 }
  local function total(C, q)                      -- Grenzwert der Partialsummen: Term oder nil, Zahl oder nil
    local r = judge(C, q)
    if r.verdict ~= "convergent" then return nil end
    if r.t then return r.t, r.x end
    local key = q.src:gsub("%s", "")
    if known[key] and q.first == (firsts[key] or 1) then local t = E.parse(known[key]) return t, val(t) end
    if r.by == "ratio" then return nil, partial(q, q.first + 150 > 170 and #q.facts > 0 and 165 or q.first + 1500) end
    if r.by == "leibniz" then
      local L, x = {}, partial(q, 100)
      for i = 0, 20 do L[i + 1] = x x = x + q.at(101 + i) end
      for n = 20, 1, -1 do for i = 1, n do L[i] = (L[i] + L[i + 1]) / 2 end end
      return nil, L[1]
    end
    if r.by == "comparison" then
      local p = val(r.p)
      local function est(n) return partial(q, n) + n * q.at(n) / (p - 1) - q.at(n) / 2 end
      return nil, (4 * est(4000) - est(2000)) / 3
    end
  end

  ----------------------------------------------------------------------
  -- Partialsummen
  ----------------------------------------------------------------------
  T.known.Series = "n;limit;label;terms;connect"
  function T.cmd.Series(F, m, args)
    local C = F.C
    local q = read(C, args[1])
    local n = T.num(C, m.n, 12)
    local P, x, lo, hi = {}, 0, 0, 0
    for k = q.first, q.first + n - 1 do local a = q.at(k) P[#P + 1] = { k, x + a, a } x = x + a lo, hi = min(lo, x), max(hi, x) end
    local t, g
    if T.flag(m.limit, true) then t, g = total(C, q) end
    if g then lo, hi = min(lo, g), max(hi, g) end
    F:scene().var = F:scene().var or "n"
    if F:scene().m.ylabel == nil then F:scene().m.ylabel = "$s_n$" end
    F:see(min(0, q.first) - 0.5, q.first + n, lo - 0.05 * (hi - lo), hi + 0.14 * (hi - lo))
    return function()
      local x1, x2 = F:window()
      if g then
        F:line("ana limit line", { x1, g }, { x2, g })
        if not off(m.label) then F:label { text = m.label and m.label ~= true and K.stripbraces(m.label) or T.math("s" .. (t and "=" .. T.small(s(C, t)) or T.near(C, g, C.digits or 3))), name = "s", x = x2, y = g, side = "above left", style = "ana point label", free = true } end
        F:next()
      end
      if T.flag(m.connect) then local L = {} for i, p in ipairs(P) do L[i] = { p[1], p[2] } end F:line("ana connect", table.unpack(L)) end
      for _, p in ipairs(P) do
        if T.flag(m.terms) then F:line("ana series term", { p[1], p[2] - p[3] }, { p[1], p[2] }) end
        F:point(p[1], p[2], F:opt("ana partial sum", F.rest))
      end
    end
  end
  T.textknown.SeriesTable = "n"
  function T.texts.SeriesTable(C, m, args)
    local q = read(C, args[1])
    local L = T.numbers(C, m.n or "1,...,6")
    local R0 = { "$n$", "$a_n$", "$s_n$" }
    for _, n in ipairs(L) do
      if n >= q.first then
        R0[1] = R0[1] .. "&$" .. T.tidy(n) .. "$"
        R0[2] = R0[2] .. "&$" .. T.fixed(C, q.at(n), C.digits or 4) .. "$"
        R0[3] = R0[3] .. "&$" .. T.gap(C, T.fixed(C, partial(q, n), C.digits or 4)) .. "$"
      end
    end
    local _, cols = R0[1]:gsub("&", "")
    return "\\begin{tabular}{c|" .. ("c"):rep(cols) .. "}" .. R0[1] .. "\\\\\\hline " .. R0[2] .. "\\\\" .. R0[3] .. "\\end{tabular}"
  end
  ----------------------------------------------------------------------
  -- Bilder zur geometrischen Reihe
  ----------------------------------------------------------------------
  T.textknown.Geometric = "kind;n;label;size;width"
  local colors = { "anacolor!45", "anasecond!40", "anathird!45", "anacolor!25", "anasecond!22", "anathird!25" }
  function T.texts.Geometric(C, m, args)
    local qt = term(C, args[1])
    local q = val(qt)
    local kind = m.kind or (q == 0.5 and "square" or q == 0.25 and "quarter" or "lines")
    local L = {}
    local function f(...) L[#L + 1] = (...):format(select(2, ...)) end
    local function d(v) return K.fmt(v, 4) end
    local function share(k) return k == 1 and "1" or T.small(s(C, qt ^ (k - 1))) end
    local w = T.num(C, m.width) or T.num(C, m.size) or (kind == "bar" and 9 or 4)
    if kind == "bar" then
      if q <= 0 or q >= 1 then T.fail("kind=bar braucht 0 < q < 1") end
      local n = T.num(C, m.n, 7)
      local u, x = w * (1 - q), 0
      for k = 1, n do
        local a = u * q ^ (k - 1)
        f("\\path[ana share, fill=%s] (%s,0) rectangle (%s,0.7);", colors[(k - 1) % 6 + 1], d(x), d(x + a))
        if not off(m.label) and a > 0.45 then f("\\node[ana label] at (%s,0.35) {$%s$};", d(x + a / 2), share(k)) end
        x = x + a
      end
      f("\\draw[ana share] (0,0) rectangle (%s,0.7);", d(w))
      if not off(m.label) then f("\\draw[decorate, decoration={brace, mirror, amplitude=5pt}] (0,-0.08) -- node[ana label, below=6pt] {$\\frac{1}{1-q}=%s$} (%s,-0.08);", s(C, one / (1 - qt)), d(w)) end
    elseif kind == "square" then                 -- immer halbieren: 1/2 + 1/4 + ... = 1
      local n = T.num(C, m.n, 8)
      local x1, y1, x2, y2 = 0, 0, w, w
      for k = 1, n do
        local a1, b1, a2, b2 = x1, y1, x2, y2
        if k % 2 == 1 then a2 = (x1 + x2) / 2 x1 = a2 else b2 = (y1 + y2) / 2 y1 = b2 end
        f("\\path[ana share, fill=%s] (%s,%s) rectangle (%s,%s);", colors[(k - 1) % 6 + 1], d(a1), d(b1), d(a2), d(b2))
        if not off(m.label) and a2 - a1 > 0.45 and b2 - b1 > 0.45 then f("\\node[ana label] at (%s,%s) {$\\tfrac{1}{%d}$};", d((a1 + a2) / 2), d((b1 + b2) / 2), math.floor(2 ^ k)) end
      end
      f("\\draw[ana share] (0,0) rectangle (%s,%s);", d(w), d(w))
    elseif kind == "quarter" then                -- 1/4 + 1/16 + ... = 1/3
      local n = T.num(C, m.n, 5)
      local x, a = 0, w / 2
      for k = 1, n do
        for i, p in ipairs { { x, x }, { x + a, x }, { x, x + a } } do
          f("\\path[ana share, fill=%s] (%s,%s) rectangle (%s,%s);", i == 1 and "anacolor!45" or "white", d(p[1]), d(p[2]), d(p[1] + a), d(p[2] + a))
          if i == 1 and not off(m.label) and a > 0.45 then f("\\node[ana label] at (%s,%s) {$\\tfrac{1}{%d}$};", d(p[1] + a / 2), d(p[2] + a / 2), math.floor(4 ^ k)) end
        end
        x, a = x + a, a / 2
      end
      f("\\draw[ana share] (0,0) rectangle (%s,%s);", d(w), d(w))
    elseif kind == "lines" then                  -- y = x und y = qx + 1 treffen sich bei 1/(1-q)
      if abs(q) >= 1 then T.fail("kind=lines braucht |q| < 1") end
      local g = 1 / (1 - q)
      local n = T.num(C, m.n, 8)
      local P, x, y = { "(0,0)", "(0,1)" }, 0, 1
      for _ = 1, n do x = y P[#P + 1] = "(" .. d(x) .. "," .. d(y) .. ")" y = q * x + 1 P[#P + 1] = "(" .. d(x) .. "," .. d(y) .. ")" end
      local top = max(g, 1) * 1.2
      local r = "\\begin{anascene}[x=0:" .. d(top) .. ", y=0:" .. d(top) .. ", width=" .. d(w * 1.2) .. ", equal]\\anaDraw[label={$y=x$}, ana pale curve]{x}\\anaDraw[label={$y=" .. s(C, qt * E.var("x") + 1) .. "$}]{" .. E.text(qt) .. "*x+1}\\anaLine[segment, ana series term, line width=0.9pt]{" .. table.concat(P) .. "}\\anaPoint[label={$s=" .. T.small(s(C, one / (1 - qt))) .. "$}]{" .. d(g) .. "}{" .. d(g) .. "}\\end{anascene}"
      return r
    else T.fail("kind: bar, square, quarter oder lines") end
    return "\\begin{tikzpicture}[baseline=(current bounding box.center)]" .. table.concat(L) .. "\\end{tikzpicture}"
  end
  -- Integralkriterium
  T.known.IntegralTest = "n;show;label;from"
  function T.cmd.IntegralTest(F, m, args)
    local C = F.C
    local f = F:read(args[1])
    local a, n = T.num(C, m.from, 1), T.num(C, m.n, 6)
    local hi = 0
    for k = a, a + n do hi = max(hi, f(k)) end
    F:see(0, a + n + 0.6, 0, hi * 1.12)
    local up = m.show ~= "lower"
    return function()
      local S0 = 0
      for k = a, a + n - 1 do
        local h = up and f(k) or f(k + 1)
        S0 = S0 + h
        F:area(up and "ana upper sum" or "ana lower sum", { { k, 0 }, { k + 1, 0 }, { k + 1, h }, { k, h } })
      end
      F:curve(f, { style = F:opt("ana curve", F.rest), from = a * 0.5, label = T.curvename(C, f), name = f:symbol() })
      if not off(m.label) then
        local i, j = T.tidy(up and a or a + 1), T.tidy(up and a + n - 1 or a + n)
        F:label { text = m.label and m.label ~= true and K.stripbraces(m.label) or T.math("\\displaystyle\\sum_{k=" .. i .. "}^{" .. j .. "}" .. f:label("k") .. (up and "\\geq" or "\\leq") .. "\\int_{" .. T.tidy(a) .. "}^{" .. T.tidy(a + n) .. "}" .. f:label() .. "\\,\\mathrm{d}" .. T.var(f)), name = "test", corner = true, style = "ana label" }
      end
    end
  end
  ----------------------------------------------------------------------
  -- Potenzreihen
  ----------------------------------------------------------------------
  local function power(C, text)                  -- Koeffizienten c_n, Mitte a, Schritt p
    local src = K.trim(K.stripbraces(K.trim(text)))
    local a, p, d = zero, 1, 0
    local hit
    local function expn(e) local t = E.parse(e) p = math.floor(val(Cal.diff(t, "n", 1)) + 0.5) d = math.floor(val(E.subst(t, { n = zero })) + 0.5) hit = true return "1" end
    local r = src:gsub("%(%s*x%s*([%+%-][^%(%)]*)%)%^(%b())", function(c, e) a = -E.parse(c) return expn(e) end):gsub("%(%s*x%s*([%+%-][^%(%)]*)%)%^n", function(c) a = -E.parse(c) return expn("n") end)
      :gsub("x%^(%b())", expn):gsub("x%^n", function() return expn("n") end)
    if not hit then T.fail("Potenzreihe mit x^n oder (x-a)^n angeben") end
    r = r:gsub("%*1%f[^%w%.]", ""):gsub("^1%*", "")
    local q = read(C, r)
    q.a, q.p, q.d, q.full = a, p, d, src
    q.R = nil
    local l = q.ratio and lim(C, q.ratio)
    if not l then T.fail("Konvergenzradius nicht bestimmt") end
    q.ratiolimit = l
    if l.kind ~= "finite" then q.R = zero elseif l.t:iszero() then q.R = "inf" else q.R = one / l.t if p > 1 then q.R = p == 2 and E.apply("sqrt", q.R) or E.parse("(" .. E.text(q.R) .. ")^(1/" .. p .. ")") end end
    return q
  end
  -- Randpunkt: Reihe mit R^n bzw. (-R)^n
  local function edge(C, q, side)
    local e = { first = q.first, facts = q.facts, src = "" }
    local base = one / q.ratiolimit.t                -- R^p
    e.t = q.t * E.parse("(" .. E.text(base) .. ")^n")
    local flip = side < 0 and q.p % 2 == 1
    e.alternating = q.alternating
    if flip then if e.alternating then e.alternating = nil else e.alternating = 1 end end
    function e.size(n) return E.value(e.t, { n = n }) end
    function e.sign(n) return e.alternating and (n % 2 == 0 and 1 or -1) or 1 end
    function e.at(n) return e.sign(n) * e.size(n) end
    e.ratio = nil
    if #e.facts > 0 then return nil end
    e.judge = judge(C, e)
    return e
  end
  local function radius(C, text)
    local q = power(C, text)
    if E.is(q.R) and not q.R:iszero() then q.right, q.left = edge(C, q, 1), edge(C, q, -1) end
    return q
  end
  local function interval(C, q)
    if q.R == "inf" then return "\\mathbb{R}" end
    if q.R:iszero() then return "\\{" .. s(C, q.a) .. "\\}" end
    local l, r = q.left and q.left.judge.verdict == "convergent", q.right and q.right.judge.verdict == "convergent"
    return (l and "[" or C.lang == "de" and "]" or "(") .. s(C, q.a - q.R) .. (C.lang == "de" and ";\\," or ",\\,") .. s(C, q.a + q.R) .. (r and "]" or C.lang == "de" and "[" or ")")
  end
  T.textknown.Convergence = "width;label"
  function T.texts.Convergence(C, m, args)
    local q = radius(C, args[1])
    local w = T.num(C, m.width, 8)
    local L = {}
    local function f(...) L[#L + 1] = (...):format(select(2, ...)) end
    local function d(v) return K.fmt(v, 4) end
    f("\\draw[->, line width=0.5pt] (0,0) -- (%s,0) node[ana label, right] {$x$};", d(w))
    local M = w / 2
    if q.R == "inf" then f("\\draw[ana convergence] (0,0) -- (%s,0);", d(w - 0.15)) f("\\node[ana label, above=3pt] at (%s,0) {$R=\\infty$};", d(M))
    else
      local h = q.R:iszero() and 0 or w * 0.3
      if h > 0 then f("\\draw[ana convergence] (%s,0) -- (%s,0);", d(M - h), d(M + h)) end
      if h > 0 and not off(m.label) then f("\\draw[decorate, decoration={brace, amplitude=4pt}] (%s,0.14) -- node[ana label, above=5pt] {$R=%s$} (%s,0.14);", d(M), s(C, q.R), d(M + h)) end
      for _, e in ipairs { { -1, q.left, q.a - q.R }, { 1, q.right, q.a + q.R } } do
        if h > 0 then
          f("\\node[%s] at (%s,0) {};", e[2] and e[2].judge.verdict == "convergent" and "ana point" or "ana open point", d(M + e[1] * h))
          f("\\node[ana label, below=5pt] at (%s,0) {$%s$};", d(M + e[1] * h), T.small(s(C, e[3])))
        end
      end
      f("\\draw (%s,-0.08) -- (%s,0.08);", d(M), d(M)) f("\\node[ana label, below=5pt] at (%s,0) {$%s$};", d(M), s(C, q.a))
      if h > 0 and not off(m.label) then for _, k in ipairs { 0.07, 0.93 } do f("\\node[ana label, above=2pt, font=\\footnotesize] at (%s,0) {%s};", d(k * w), T.say(C, "divergent", "divergent")) end end
    end
    return "\\begin{tikzpicture}[baseline=(current bounding box.center)]" .. table.concat(L) .. "\\end{tikzpicture}"
  end
  ----------------------------------------------------------------------
  -- Satz von Taylor
  ----------------------------------------------------------------------
  local function taylor(f, a, n)                 -- Glieder c_k und Polynom
    local L, t, fac = {}, zero, one
    for k = 0, n do
      if k > 0 then fac = fac * k end
      local d = f:diff(k):at(a)
      if not d or val(d) ~= val(d) then T.fail("die " .. k .. ". Ableitung existiert dort nicht") end
      L[k] = { d = d, c = d / fac, fac = fac }
      t = t + d / fac * (E.var(f.var) - a) ^ k
    end
    return L, t
  end
  local function bound(f, n, u, v)               -- groesster Betrag der (n+1)-ten Ableitung auf [u,v]
    local g = f:diff(n + 1)
    local M, at = 0, u
    for i = 0, 400 do local x = u + (v - u) * i / 400 local y = abs(g(x)) if y == y and y > M + 1e-12 then M, at = y, x end end
    return M, at, g
  end
  T.known.Remainder = "x0;n;label;band"
  function T.cmd.Remainder(F, m, args)
    local C = F.C
    local f = F:read(args[1])
    local a, x0 = term(C, args[2]), term(C, args[3])
    local n = math.floor(T.num(C, m.n, 2))
    local _, t = taylor(f, a, n)
    local p = A.fromterm(t, "T_" .. n, f.var, f.o)
    local xa, xb = val(a), val(x0)
    local r = abs(xb - xa)
    F:see(min(xa, xb) - 0.5 * r, max(xa, xb) + 0.35 * r)
    for _, x in ipairs { xa - 0.5 * r, xa, xb, xb + 0.1 * r } do local y = f(x) if y == y and abs(y) < 1e5 then F:see(xa, xa, y, y) end y = p(x) F:see(xa, xa, y, y) end
    return function()
      if T.flag(m.band, true) then
        local M = bound(f, n, min(xa, xb), max(xa, xb))
        local fac = 1 for k = 2, n + 1 do fac = fac * k end
        local P = {}
        for i = 0, 40 do local x = xa + (xb - xa) * i / 40 P[#P + 1] = { x, p(x) + M * abs(x - xa) ^ (n + 1) / fac } end
        for i = 40, 0, -1 do local x = xa + (xb - xa) * i / 40 P[#P + 1] = { x, p(x) - M * abs(x - xa) ^ (n + 1) / fac } end
        F:area("ana remainder band", P)
      end
      F:curve(f, { style = F:opt("ana curve", F.rest), label = T.curvename(C, f), name = f:symbol() })
      F:next()
      F:curve(p, { style = "ana curve, ana series 3", label = T.math("T_{" .. n .. "}"), name = "T", labelstyle = "ana label, ana series label 3" })
      F:point(xa, f(xa))
      F:next()
      F:line("ana remainder", { xb, f(xb) }, { xb, p(xb) })
      if not off(m.label) then F:label { text = m.label and m.label ~= true and K.stripbraces(m.label) or T.math("R_{" .. n .. "}(" .. T.small(s(C, x0)) .. ")" .. T.near(C, f(xb) - p(xb), C.digits or 4)), name = "R", x = xb, y = (f(xb) + p(xb)) / 2, side = "right", style = "ana point label" } end
    end
  end

  ----------------------------------------------------------------------
  -- Rechenwege
  ----------------------------------------------------------------------
  local function sumtex(q, C, from, to) return "\\sum_{n=" .. (from or q.first) .. "}^{" .. (to or "\\infty") .. "}" .. (T.issum(q.body) and "\\left(" .. q.body .. "\\right)" or q.body) end
  local function verdict(C, w, ok) w.text(ok and "Die Reihe ist konvergent." or "Die Reihe ist divergent.", ok and "The series converges." or "The series diverges.") end
  T.stepkinds["series!"] = true
  local function qtex(q) local r = q.body:gsub("n", "n") return r end
  local function limtex(r, C) return r.kind == "finite" and s(C, r.t) or r.kind == "-inf" and "-\\infty" or "\\infty" end
  local kindsteps = {}
  function kindsteps.geometric(C, w, q, r)
    local a, g = r.a, r.q
    if not a then T.fail("das ist keine geometrische Reihe") end
    local gt = s(C, g)
    w.text("Geometrische Reihe mit erstem Glied $a=" .. s(C, a) .. "$ und $q=" .. gt .. "$.", "Geometric series with first term $a=" .. s(C, a) .. "$ and $q=" .. gt .. "$.")
    local gp = (gt:match("^%d+$")) and gt or "\\left(" .. gt .. "\\right)"
    if g == one then w.text("Wegen $q=1$ sind alle Glieder gleich.", "Because of $q=1$ all terms are equal.") return verdict(C, w, false) end
    w.math("s_m=a\\cdot\\frac{1-q^{m}}{1-q}" .. "=" .. s(C, a / (1 - g)) .. "\\cdot\\left(1-" .. gp .. "^{m}\\right)\\qquad\\text{(" .. T.say(C, "$m$ Glieder", "$m$ terms") .. ")}")
    w.next()
    if r.verdict == "convergent" then
      w.text("Wegen $|q|=" .. s(C, val(g) < 0 and -g or g) .. "<1$ gilt $q^{m}\\to 0$:", "Because of $|q|=" .. s(C, val(g) < 0 and -g or g) .. "<1$ we have $q^{m}\\to 0$:")
      w.chain(sumtex(q, C), { "=\\frac{a}{1-q}", "=" .. s(C, r.t) })
    else w.text("Wegen $|q|\\geq 1$ ist $(a\\,q^{m})$ keine Nullfolge.", "Because of $|q|\\geq 1$ the terms $a\\,q^{m}$ do not tend to $0$.") verdict(C, w, false) end
  end
  function kindsteps.ratio(C, w, q, r)
    if not q.ratio then T.fail("Quotient nicht bestimmt") end
    w.text("Quotientenkriterium:", "Ratio test:")
    local l = lim(C, q.ratio)
    local L = { "=\\lim_{n\\to\\infty}" .. (T.issum(s(C, q.ratio)) and "\\left(" .. s(C, q.ratio) .. "\\right)" or s(C, q.ratio)), l and "=" .. limtex(l, C) or nil }
    w.chain("\\lim_{n\\to\\infty}\\left|\\frac{a_{n+1}}{a_n}\\right|", L)
    if not l then return end
    local x = l.kind == "finite" and val(l.t) or huge
    if abs(x - 1) < 1e-12 then w.text("Der Grenzwert ist $1$, das Kriterium entscheidet nicht.", "The limit is $1$, the test is inconclusive.")
    else w.text("Der Grenzwert ist " .. (x < 1 and "kleiner" or "größer") .. " als $1$.", "The limit is " .. (x < 1 and "less" or "greater") .. " than $1$.") verdict(C, w, x < 1) end
  end
  function kindsteps.necessary(C, w, q, r)
    w.text("Notwendige Bedingung: Die Glieder müssen gegen $0$ gehen.", "Necessary condition: the terms must tend to $0$.")
    local l = lim(C, q.t)
    if not l then T.fail("Grenzwert nicht bestimmt") end
    w.math("\\lim_{n\\to\\infty}|a_n|=" .. limtex(l, C))
    if l.kind == "finite" and l.t:iszero() then w.text("Die Bedingung ist erfüllt, entscheidet aber noch nicht über die Konvergenz.", "The condition is met, but it does not yet decide about convergence.") else verdict(C, w, false) end
  end
  function kindsteps.leibniz(C, w, q, r)
    if not q.alternating then T.fail("die Reihe ist nicht alternierend") end
    w.text("Leibniz-Kriterium: Die Vorzeichen wechseln, und $b_n=|a_n|$ ist eine monoton fallende Nullfolge.", "Alternating series test: the signs alternate, and $b_n=|a_n|$ decreases to $0$.")
    w.math("b_n=" .. s(C, q.t) .. ",\\qquad\\lim_{n\\to\\infty}b_n=0,\\qquad b_{n+1}\\leq b_n")
    verdict(C, w, true)
    w.text("Fehler beim Abbruch: $|s-s_n|\\leq b_{n+1}$.", "Error when stopping: $|s-s_n|\\leq b_{n+1}$.")
  end
  function kindsteps.comparison(C, w, q, r)
    if not r.p then T.fail("kein Vergleich mit 1/n^p gefunden") end
    local p = s(C, r.p)
    local pn = p == "1" and "n" or "n^{" .. p .. "}"
    if not q.t == nil then end
    w.text("Vergleich mit $\\sum\\frac{1}{" .. pn .. "}$:", "Comparison with $\\sum\\frac{1}{" .. pn .. "}$:")
    w.math("\\lim_{n\\to\\infty}\\frac{a_n}{1/" .. pn .. "}=\\lim_{n\\to\\infty}" .. (function() local x = s(C, q.t * E.parse("n^(" .. E.text(r.p) .. ")")) return T.issum(x) and "\\left(" .. x .. "\\right)" or x end)() .. "=" .. s(C, r.c) .. "\\neq 0")
    local good = val(r.p) > 1
    w.text("Beide Reihen verhalten sich gleich. $\\sum\\frac{1}{n^{p}}$ konvergiert genau für $p>1$, hier ist $p=" .. p .. "$.", "Both series behave alike. $\\sum\\frac{1}{n^{p}}$ converges exactly for $p>1$, here $p=" .. p .. "$.")
    verdict(C, w, good)
  end
  function kindsteps.integral(C, w, q, r)
    if q.alternating then T.fail("das Integralkriterium braucht positive Glieder") end
    local f = A.fromterm(E.subst(q.t, { n = E.var("x") }), "f", "x", C.o)
    local a = max(q.first, 1)
    w.text("Integralkriterium: $f(x)=" .. s(C, f.t) .. "$ ist positiv und fällt, also verhalten sich Reihe und Integral gleich.", "Integral test: $f(x)=" .. s(C, f.t) .. "$ is positive and decreasing, so series and integral behave alike.")
    T.stepkinds.improper(C, w, f, a .. " inf")
    w.next()
    local _, _, v = T.integral(C, f, E.new(a), "inf")
    verdict(C, w, v and v.kind == "finite")
  end
  function kindsteps.telescoping(C, w, q, r)
    local ok, P = pcall(E.apart, q.t, "n")
    local ps = ok and E.aparttex and E.aparttex(q.t, "n", C.o)
    -- Stammsumme B mit a_n = B(n+1) - B(n): Ansatz ueber die Partialbrueche
    local L = {}
    if ok and type(P) == "table" then for _, p in ipairs(P) do L[#L + 1] = E.is(p) and p or p.t end end
    if #L ~= 2 then T.fail("keine Teleskopsumme gefunden") end
    local u, v = L[1], L[2]
    if val(E.subst(u, { n = E.new(5) })) < 0 then u, v = v, u end
    local k
    for i = 1, 6 do if (shift(u, i) + v):iszero() then k = i end end
    if not k then T.fail("keine Teleskopsumme gefunden") end
    w.text("Partialbruchzerlegung:", "Partial fractions:")
    w.math("a_n=" .. q.body .. "=" .. s(C, u) .. T.signed(s(C, v)))
    w.next()
    w.text("In der Summe heben sich fast alle Glieder auf:", "In the sum almost all terms cancel:")
    local m = E.var("m")
    local head, tail = zero, zero
    for i = 0, k - 1 do head = head + E.subst(u, { n = E.new(q.first + i) }) tail = tail + E.subst(v, { n = m - i }) end
    local parts = {}
    for i = 0, 2 do local e = { n = E.new(q.first + i) } parts[#parts + 1] = "\\left(" .. s(C, E.subst(u, e)) .. T.signed(s(C, E.subst(v, e))) .. "\\right)" end
    w.chain("s_m", { "=" .. table.concat(parts, "+") .. "+\\dots+\\left(" .. s(C, E.subst(u, { n = m })) .. T.signed(s(C, E.subst(v, { n = m }))) .. "\\right)", "=" .. s(C, head) .. T.signed(s(C, tail)) })
    w.next()
    w.chain(sumtex(q, C), { "=\\lim_{m\\to\\infty}\\left(" .. s(C, head) .. T.signed(s(C, tail)) .. "\\right)", "=" .. s(C, head) })
  end
  kindsteps["partial sums"] = function(C, w, q, r)
    local L = {}
    for n = q.first, q.first + 4 do L[#L + 1] = "s_{" .. n .. "}" .. T.near(C, partial(q, n), C.digits or 4) end
    w.text("Partialsummen $s_m=" .. sumtex(q, C, nil, "m") .. "$:", "Partial sums $s_m=" .. sumtex(q, C, nil, "m") .. "$:")
    w.math(table.concat(L, ",\\;") .. ",\\;\\dots")
    local t, x = total(C, q)
    if x then w.math(sumtex(q, C) .. (t and "=" .. s(C, t) or "") .. (t and x == math.floor(x) and "" or T.near(C, x, C.digits or 4)))
    elseif r.verdict == "divergent" then verdict(C, w, false) end
  end
  kindsteps.telescope, kindsteps["alternating"] = kindsteps.telescoping, kindsteps.leibniz
  kindsteps.condition = kindsteps.necessary
  local names = { "partial sums", "geometric", "ratio", "necessary", "leibniz", "comparison", "integral", "telescoping", "alternating" }
  function T.stepkinds.series(C, w, text, rest)   -- series [<Kriterium>]; ohne Angabe das passende
    local q = read(C, text)
    local r = judge(C, q)
    w.math(sumtex(q, C))
    local kind = rest ~= "" and rest or r.by
    if not kind then w.text("Kein Kriterium hat entschieden.", "No test was conclusive.") return end
    if not kindsteps[kind] then T.fail("series: " .. table.concat(names, ", ")) end
    kindsteps[kind](C, w, q, r)
  end
  T.stepkinds["radius!"] = true
  T.stepnames["convergence radius"] = "radius"
  T.stepnames["radius of convergence"] = "radius"
  function T.stepkinds.radius(C, w, text)
    local q = radius(C, text)
    w.text("Konvergenzradius der Potenzreihe mit $c_n=" .. q.body .. "$:", "Radius of convergence of the power series with $c_n=" .. q.body .. "$:")
    local l = q.ratiolimit
    w.math("\\lim_{n\\to\\infty}\\left|\\frac{c_{n+1}}{c_n}\\right|=\\lim_{n\\to\\infty}" .. (function(x) return T.issum(x) and "\\left(" .. x .. "\\right)" or x end)(s(C, q.ratio)) .. "=" .. limtex(l, C))
    if q.p > 1 and E.is(q.R) and not q.R:iszero() then w.math("|x" .. (q.a:iszero() and "" or T.signed(s(C, -q.a))) .. "|^{" .. q.p .. "}<" .. s(C, one / l.t)) end
    w.math("R=" .. T.gap(C, q.R == "inf" and "\\infty" or s(C, q.R)))
    if E.is(q.R) and not q.R:iszero() then
      w.next()
      w.text("Randpunkte:", "End points:")
      for _, e in ipairs { { q.right, q.a + q.R }, { q.left, q.a - q.R } } do
        if e[1] then
          local b = s(C, e[1].t)
          local txt = e[1].alternating and "\\sum(-1)^n" .. (b == "1" and "" or (T.issum(b) and "\\left(" .. b .. "\\right)" or b)) or "\\sum " .. b
          local v = e[1].judge.verdict
          local by = ({ leibniz = { "Leibniz-Kriterium", "alternating series test" }, necessary = { "keine Nullfolge", "terms do not tend to $0$" }, comparison = { "Vergleich mit $\\sum 1/n^{p}$", "comparison with $\\sum 1/n^{p}$" }, geometric = { "keine Nullfolge", "terms do not tend to $0$" } })[e[1].judge.by or ""]
          w.text("$x=" .. s(C, e[2]) .. "$: $" .. txt .. "$ ist " .. (v == "convergent" and "konvergent" or v or "offen") .. (by and " (" .. by[1] .. ")" or "") .. ".", "$x=" .. s(C, e[2]) .. "$: $" .. txt .. "$ is " .. (v or "open") .. (by and " (" .. by[2] .. ")" or "") .. ".")
        end
      end
    end
    w.next()
    w.text("Konvergenzbereich:", "Interval of convergence:")
    w.math(T.gap(C, interval(C, q)))
  end
  -- Taylor mit Restglied: taylor 3 at 0 [for 0.5]
  function T.stepkinds.taylor(C, w, f, rest)
    local n, r = rest:match("^(%d+)%s*(.*)$")
    n = tonumber(n) or T.fail("taylor braucht den Grad: taylor 3 at 0 for 0.5")
    local at, fr = r:match("^at%s+(.-)%s+for%s+(.+)$")
    if not at then at = r:match("^at%s+(.+)$") fr = fr or r:match("^for%s+(.+)$") end
    local a = at and term(C, at) or zero
    local L, t = taylor(f, a, n)
    local x = T.var(f)
    local xa = a:iszero() and x or "(" .. x .. T.signed(s(C, -a)) .. ")"
    w.text("Ableitungen an der Stelle $" .. s(C, a) .. "$:", "Derivatives at $" .. s(C, a) .. "$:")
    local R0 = {}
    local function deriv(k, arg) return k <= 3 and f:diff(k):label(arg) or (f.name or "f") .. "^{(" .. k .. ")}(" .. (arg or x) .. ")" end
    for k = 0, n do R0[#R0 + 1] = deriv(k) .. "&=" .. (k == 0 and f:tex(C.o) or s(C, f:diff(k).t)) .. "&" .. deriv(k, s(C, a)) .. "&=" .. s(C, L[k].d) end
    w.math("\\begin{aligned}" .. table.concat(R0, "\\\\") .. "\\end{aligned}")
    w.next()
    w.text("Taylorpolynom:", "Taylor polynomial:")
    local P = {}
    for k = 0, n do
      if not L[k].c:iszero() then
        local c = s(C, L[k].c)
        local pw = k == 0 and "" or k == 1 and xa or xa .. "^{" .. k .. "}"
        c = k > 0 and (c == "1" and "" or c == "-1" and "-" or T.issum(c) and "\\left(" .. c .. "\\right)" or c) or c
        local z = c .. pw
        P[#P + 1] = #P > 0 and T.signed(z) or z
      end
    end
    w.chain("T_{" .. n .. "}(" .. x .. ")", { "=\\sum_{k=0}^{" .. n .. "}\\frac{" .. (f.name or "f") .. "^{(k)}(" .. s(C, a) .. ")}{k!}\\," .. xa .. "^{k}", "=" .. (table.concat(P) ~= "" and table.concat(P) or "0") })
    w.next()
    local g = f:diff(n + 1)
    local fac = 1 for k = 2, n + 1 do fac = fac * k end
    w.text("Restglied nach Lagrange mit $\\xi$ zwischen $" .. s(C, a) .. "$ und $" .. x .. "$:", "Lagrange remainder with $\\xi$ between $" .. s(C, a) .. "$ and $" .. x .. "$:")
    local gx = A.short(E.subst(g.t, { [f.var] = E.var("v_9") }) / fac, C.o):gsub("v_{9}", "\\xi ")
    w.math("R_{" .. n .. "}(" .. x .. ")=\\frac{" .. deriv(n + 1, "\\xi") .. "}{" .. (n + 1) .. "!}\\," .. xa .. "^{" .. (n + 1) .. "}=\\frac{" .. gx .. "}{" .. fac .. "}\\," .. xa .. "^{" .. (n + 1) .. "}")
    if fr then
      w.next()
      local x0 = term(C, fr)
      local va, vx = val(a), val(x0)
      local M, mat = bound(f, n, min(va, vx), max(va, vx))
      local err = M * abs(vx - va) ^ (n + 1) / fac
      local p = A.fromterm(t, nil, f.var, f.o)
      w.text("Abschätzung für $" .. x .. "=" .. s(C, x0) .. "$: Dort ist $|" .. deriv(n + 1, "\\xi") .. "|\\leq " .. T.fixed(C, M + (M == math.floor(M) and 0 or 0.0005), 3) .. "$.", "Estimate for $" .. x .. "=" .. s(C, x0) .. "$: there $|" .. deriv(n + 1, "\\xi") .. "|\\leq " .. T.fixed(C, M + (M == math.floor(M) and 0 or 0.0005), 3) .. "$.")
      w.chain("|R_{" .. n .. "}(" .. s(C, x0) .. ")|", { "\\leq\\frac{" .. T.fixed(C, M + (M == math.floor(M) and 0 or 0.0005), 3) .. "}{" .. fac .. "}\\cdot " .. T.fixed(C, abs(vx - va), 4) .. "^{" .. (n + 1) .. "}" .. T.near(C, err, 6) })
      w.math("T_{" .. n .. "}(" .. s(C, x0) .. ")" .. T.near(C, p(vx), 6) .. ",\\qquad " .. f:label(s(C, x0)) .. T.near(C, f(vx), 6))
    end
  end
  -- bekannte Taylorreihen um 0
  local table0 = {
    { "e^x", "\\sum_{n=0}^{\\infty}\\frac{x^{n}}{n!}", "x\\in\\mathbb{R}" }, { "sin(x)", "\\sum_{n=0}^{\\infty}\\frac{(-1)^n}{(2n+1)!}\\,x^{2n+1}", "x\\in\\mathbb{R}" },
    { "cos(x)", "\\sum_{n=0}^{\\infty}\\frac{(-1)^n}{(2n)!}\\,x^{2n}", "x\\in\\mathbb{R}" }, { "sinh(x)", "\\sum_{n=0}^{\\infty}\\frac{x^{2n+1}}{(2n+1)!}", "x\\in\\mathbb{R}" }, { "cosh(x)", "\\sum_{n=0}^{\\infty}\\frac{x^{2n}}{(2n)!}", "x\\in\\mathbb{R}" },
    { "1/(1-x)", "\\sum_{n=0}^{\\infty}x^{n}", "|x|<1" }, { "1/(1+x)", "\\sum_{n=0}^{\\infty}(-1)^n\\,x^{n}", "|x|<1" }, { "1/(1+x^2)", "\\sum_{n=0}^{\\infty}(-1)^n\\,x^{2n}", "|x|<1" },
    { "ln(1+x)", "\\sum_{n=1}^{\\infty}\\frac{(-1)^{n+1}}{n}\\,x^{n}", "-1<x\\leq 1" }, { "atan(x)", "\\sum_{n=0}^{\\infty}\\frac{(-1)^n}{2n+1}\\,x^{2n+1}", "|x|\\leq 1" }, { "sqrt(1+x)", "\\sum_{n=0}^{\\infty}\\binom{1/2}{n}\\,x^{n}", "|x|\\leq 1" } }
  T.stepnames["taylor series"] = "taylorseries"
  function T.stepkinds.taylorseries(C, w, f, rest)
    local _, t = taylor(f, zero, 7)
    local P = {}
    local poly = E.poly(t, f.var)
    for k = 0, 7 do if poly[k] and not poly[k]:iszero() and #P < 5 then local c = s(C, poly[k]) local pw = k == 0 and "" or k == 1 and "x" or "x^{" .. k .. "}" c = k > 0 and (c == "1" and "" or c == "-1" and "-" or c) or c P[#P + 1] = (#P > 0 and T.signed(c .. pw) or c .. pw) end end
    local hit
    for _, q in ipairs(table0) do if E.equal(E.parse(q[1]), f.t) then hit = q end end
    w.chain(f:label(), { "=" .. table.concat(P) .. "+\\dots", hit and "=" .. T.gap(C, hit[2]) .. "\\qquad(" .. hit[3] .. ")" or nil })
  end
  T.textknown.Steps = T.textknown.Steps
end
