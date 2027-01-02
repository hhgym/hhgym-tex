-- hhgym-analysis-integral.lua -- Bibliothek integral: Flaechen, Ober- und Untersummen, Stammfunktionen, Verfahren
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
  T.need("derivative,discussion")
  local A, S, E, K, Eq, St, Cal = T.A, T.S, T.E, T.K, T.Eq, T.St, T.Cal
  local I = require("hhgym-cas-integral")
  T.I = I
  local abs, max, min, huge, floor = math.abs, math.max, math.min, math.huge, math.floor
  local zero, one = E.new(0), E.new(1)
  local signed, sum, par = T.signed, T.parsum, T.par
  local function term(C, s) local t, err = A.term(s, C.o) if not t then T.fail(err or "'" .. tostring(s) .. "' ist keine Zahl") end return t end
  local function val(t, f) if t == "inf" then return huge elseif t == "-inf" then return -huge end return E.value(t, f and f.sample or {}) end
  -- Zahlenwert eines Integrals, auch fuer abschnittsweise Funktionen (Gauss-Legendre auf Teilstuecken)
  local G5 = { { 0, 128 / 225 }, { 0.5384693101056831, 0.47862867049936647 }, { 0.9061798459386640, 0.23692688505618908 } }
  function T.quad(f, a, b)
    if a == b then return 0 end
    if b < a then return -T.quad(f, b, a) end
    local cuts = { a, b }
    for _, x in ipairs(f.breaks and f:breaks() or {}) do if x > a and x < b then cuts[#cuts + 1] = x end end
    table.sort(cuts)
    local s = 0
    for i = 1, #cuts - 1 do
      local n = 40
      local h = (cuts[i + 1] - cuts[i]) / n
      for k = 0, n - 1 do
        local m = cuts[i] + (k + 0.5) * h
        for _, g in ipairs(G5) do
          if g[1] == 0 then s = s + g[2] * f(m) * h / 2 else s = s + g[2] * (f(m + g[1] * h / 2) + f(m - g[1] * h / 2)) * h / 2 end
        end
      end
    end
    return s
  end
  -- bestimmtes Integral: Term (oder nil) und Zahl
  function T.integral(C, f, a, b)
    if type(a) == "number" or type(b) == "number" then  -- Grenzen ohne genauen Term
      return nil, T.quad(f, type(a) == "number" and a or val(a), type(b) == "number" and b or val(b)), { kind = "approx" }
    end
    if f.t and not (f.piecewise) then
      local ok, r = pcall(I.definite, f.t, f.var, a, b, C.o)
      if ok and r then
        if r.kind == "finite" then return r.t, val(r.t, f), r end
        if r.kind == "approx" then return nil, r.x, r end
        return nil, nil, r
      end
    elseif f.piecewise and E.is(a) and E.is(b) then
      local total = zero
      for _, p in ipairs(f.pieces) do
        for _, v in ipairs(S.intersect(p.set, { { a = { t = a, x = val(a) }, b = { t = b, x = val(b) }, ca = true, cb = true } })) do
          local ok, r = pcall(I.definite, p.t, f.var, v.a.t or E.new(v.a.x), v.b.t or E.new(v.b.x), C.o)
          if not (ok and r and r.kind == "finite") then total = nil break end
          total = total and total + r.t
        end
        if not total then break end
      end
      if total then return total, val(total), { kind = "finite", t = total } end
    end
    local x, y = val(a), val(b)
    if abs(x) < huge and abs(y) < huge then return nil, T.quad(f, x, y), { kind = "approx" } end
  end
  function T.primitive(C, f)
    local ok, F = pcall(I.antiderivative, f.t, f.var, C.o)
    return ok and E.is(F) and A.fromterm(F, f.name and f.name:upper() ~= f.name and f.name:sub(1, 1):upper() .. f.name:sub(2) or "F", f.var, f.o) or nil
  end
  -- "1, 3" oder nichts -> zwei Terme
  local function bounds(C, rest)
    local q = T.list((K.trim(rest):gsub("%s+", ",")))
    if #q == 0 then return nil end
    if #q ~= 2 then T.fail("zwei Grenzen angeben, etwa 0 2") end
    return term(C, q[1]), term(C, q[2])
  end

  ----------------------------------------------------------------------
  -- Flaechen
  ----------------------------------------------------------------------
  local function piecearea(F, f, a, b, style) F:tex("\\tkzFnArea[" .. style .. ", domain=" .. T.tidy(a) .. ":" .. T.tidy(b) .. "](" .. F:def(f) .. ")") end
  -- Nullstellen im Innern
  local function cutsof(f, a, b, g)
    local L = { a }
    for _, p in ipairs(g and S.common(f, g, { from = a, to = b }) or S.zeros(f, { from = a, to = b })) do if p.x > a + 1e-9 and p.x < b - 1e-9 then L[#L + 1] = p.x end end
    L[#L + 1] = b
    return L
  end
  local function areatext(C, m, f, a, b, xa, xb, k)
    if m.label == "none" or m.label == "false" then return nil end
    if m.label == "value" then
      local t, v = T.integral(C, f, a, b)
      if not v then return nil end
      return T.math((T.brief(C, t and (v < 0 and -t or t) or abs(v))))
    elseif m.label == "signs" then return f((xa + xb) / 2) >= 0 and "$+$" or "$-$"
    elseif m.label and m.label ~= true then return K.stripbraces(m.label) end
    return T.math("A" .. (k and "_{" .. k .. "}" or ""))
  end
  -- Schwerpunkt eines Flaechenstuecks zwischen f und g (g = 0)
  local function centre(f, g, a, b)
    local s, sx, sy = 0, 0, 0
    for i = 0, 60 do
      local x = a + (b - a) * (i + 0.5) / 61
      local u, v = f(x), g and g(x) or 0
      if u == u and v == v and abs(u) < huge then local h = abs(u - v) s, sx, sy = s + h, sx + h * x, sy + h * (u + v) / 2 end
    end
    return s > 0 and sx / s or (a + b) / 2, s > 0 and sy / s or 0
  end
  T.known.Area = "label;guides;split"
  function T.cmd.Area(F, m, args)
    local C = F.C
    local f = F:read(args[1])
    local a, b = term(C, args[2]), term(C, args[3])
    local xa, xb = val(a), val(b)
    if xb < xa then a, b, xa, xb = b, a, xb, xa end
    local o = {}
    if m.close then                          -- \anaWork: nur der Weg zaehlt
      local d = 0.15 * (xb - xa)
      F:fit(f, { from = A.term(T.tidy(xa)), to = A.term(T.tidy(xb)) }) F:see(min(0, xa), xb + d, 0, 0)
    else F:fit(f) end
    if m.close then
    elseif xa > -huge and xb < huge then F:see(xa - 0.5, xb + 0.5)
    else F:see(xa > -huge and min(0, xa - 0.5) or min(0, xb) - 5, xb < huge and max(0, xb + 0.5) or max(0, xa) + 5) end
    return function()
      local x1, x2 = F:window()
      local u, v = max(xa, x1), min(xb, x2)
      local L = T.flag(m.split, true) and cutsof(f, u, v) or { u, v }
      -- Funktionswerte an den Raendern von Luecken weglassen
      for i = 1, #L - 1 do
        local p, q = L[i], L[i + 1]
        local e = (x2 - x1) * 1e-5
        if f(p) ~= f(p) then p = p + e end if f(q) ~= f(q) then q = q - e end
        local up = f((p + q) / 2) >= 0
        piecearea(F, f, p, q, F:opt(up and "ana area" or "ana negative area", F.rest))
      end
      F:graph(f)
      if T.flag(m.guides, true) then
        for _, x in ipairs { xa, xb } do if abs(x) < huge and f(x) == f(x) and abs(f(x)) > 1e-12 then F:line("ana guide", { x, 0 }, { x, f(x) }) end end
      end
      for i = 1, #L - 1 do
        local ta = i == 1 and a or nil
        local tt = areatext(C, m, f, #L == 2 and a or L[i], #L == 2 and b or L[i + 1], L[i], L[i + 1], #L > 2 and i or nil)
        if #L > 2 and m.label == "value" then
          local Z = S.zeros(f, { from = L[1], to = L[#L] })
          local function exact(x, d) if d then return d end for _, z in ipairs(Z) do if abs(z.x - x) < 1e-9 then return z.t or x end end return x end
          tt = areatext(C, m, f, exact(L[i], i == 1 and a or nil), exact(L[i + 1], i + 1 == #L and b or nil), L[i], L[i + 1], i)
        end
        if tt then
          local cx, cy = centre(f, nil, L[i], L[i + 1])
          F:label { text = tt, name = "A" .. (#L > 2 and i or ""), x = cx, y = cy, center = true, style = "ana area label" }
        end
      end
    end
  end
  T.known.AreaBetween = "label;guides;domain"
  function T.cmd.AreaBetween(F, m, args)
    local C = F.C
    local f, g = F:read(args[1]), F:read(args[2])
    local P = S.common(f, g)
    local a, b = T.range(C, m.domain)
    local ta, tb = a and term(C, a) or P[1] and P[1].t, b and term(C, b) or P[#P] and P[#P].t
    local xa, xb = a and val(ta) or P[1] and P[1].x, b and val(tb) or P[#P] and P[#P].x
    if not (xa and xb) or xa == xb then T.fail("die Graphen schliessen keine Flaeche ein; domain=a:b angeben") end
    local y1, y2 = 0, 0
    for i = 0, 50 do local x = xa + (xb - xa) * i / 50 for _, h in ipairs { f(x), g(x) } do if h == h then y1, y2 = min(y1, h), max(y2, h) end end end
    F:see(min(0, xa) - 0.2 * (xb - xa) - 0.3, max(0, xb) + 0.2 * (xb - xa) + 0.3, y1 - 0.15 * (y2 - y1), y2 + 0.2 * (y2 - y1))
    return function()
      local L = cutsof(f, xa, xb, g)
      local nf, ng = F:def(f), F:def(g)
      for i = 1, #L - 1 do
        F:tex("\\tkzFnArea[" .. F:opt("ana area", F.rest) .. ", domain=" .. T.tidy(L[i]) .. ":" .. T.tidy(L[i + 1]) .. "](" .. nf .. "," .. ng .. ")")
      end
      F:graph(f, { style = "ana curve, ana series 1", labelstyle = "ana label, ana series label 1" }) F:graph(g, { style = "ana curve, ana series 2", labelstyle = "ana label, ana series label 2" })
      if T.flag(m.guides, true) then for _, x in ipairs { xa, xb } do if abs(f(x) - g(x)) > 1e-9 then F:line("ana guide", { x, f(x) }, { x, g(x) }) end end end
      local d = f.t and g.t and A.fromterm(f.t - E.subst(g.t, { [g.var] = E.var(f.var) }), nil, f.var, f.o)
      for i = 1, #L - 1 do
        local text
        if m.label == "value" and d then
          local function exact(x, t) if t then return t end for _, z in ipairs(P) do if abs(z.x - x) < 1e-9 then return z.t or x end end return x end
          text = areatext(C, m, d, exact(L[i], i == 1 and ta), exact(L[i + 1], i + 1 == #L and tb), L[i], L[i + 1], i)
        else text = areatext(C, m, d or f, zero, zero, L[i], L[i + 1], #L > 2 and i or nil) end
        if text then
          local cx, cy = centre(f, g, L[i], L[i + 1])
          F:label { text = text, name = "A" .. (#L > 2 and i or ""), x = cx, y = cy, center = true, style = "ana area label" }
        end
      end
    end
  end

  ----------------------------------------------------------------------
  -- Ober- und Untersumme, Riemann-Summen
  ----------------------------------------------------------------------
  -- kleinster und groesster Wert auf jedem Streifen
  local function strips(f, a, b, n)
    local X = S.extrema(f, { from = a, to = b })
    local L, lower, upper = {}, 0, 0
    local h = (b - a) / n
    for i = 1, n do
      local u, v = a + (i - 1) * h, a + i * h
      local p, q = f(u), f(v)
      local lo, hi = min(p, q), max(p, q)
      for _, e in ipairs(X) do if e.x > u and e.x < v then lo, hi = min(lo, e.y), max(hi, e.y) end end
      L[i] = { u = u, v = v, lo = lo, hi = hi, mono = lo == min(p, q) and hi == max(p, q) }
      lower, upper = lower + lo * h, upper + hi * h
    end
    return L, lower, upper
  end
  T.strips = strips
  T.known.Sums = "n;show;label;points"
  function T.cmd.Sums(F, m, args)
    local C = F.C
    local f = F:read(args[1])
    local a, b = val(term(C, args[2])), val(term(C, args[3]))
    local n = math.floor((tonumber(m.n) or 4) + 0.5)
    local y1, y2 = 0, 0
    local L, lower, upper = strips(f, a, b, n)
    for _, s in ipairs(L) do y1, y2 = min(y1, s.lo), max(y2, s.hi) end
    F:see(min(0, a) - 0.15 * (b - a), max(0, b) + 0.15 * (b - a), y1 - 0.1 * (y2 - y1), y2 + 0.15 * (y2 - y1))
    local show = T.list(type(m.show) == "string" and m.show or "lower,upper")
    return function()
      local lines = {}
      for i, k in ipairs(show) do
        if i > 1 then F:next() end
        local s, text
        if k == "lower" or k == "upper" then
          local style = k == "lower" and "ana lower sum" or "ana upper sum"
          local mono = true
          for _, q in ipairs(L) do mono = mono and q.mono end
          if mono then F:tex("\\tkzFnRiemann[" .. F:opt(style, F.rest) .. ", method=" .. (k == "lower" and "inf" or "sup") .. ", interval=" .. T.tidy(a) .. ":" .. T.tidy(b) .. ", number=" .. n .. "](" .. F:def(f) .. ")")
          else for _, q in ipairs(L) do local y = k == "lower" and q.lo or q.hi F:area(F:opt(style, F.rest), { { q.u, 0 }, { q.v, 0 }, { q.v, y }, { q.u, y } }) end end
          s = k == "lower" and lower or upper
          text = (k == "lower" and T.say(C, "U", "L") or T.say(C, "O", "U")) .. "_{" .. n .. "}"
        elseif k == "left" or k == "right" or k == "mid" then
          F:tex("\\tkzFnRiemann[" .. F:opt("ana sum", F.rest) .. ", method=" .. k .. ", interval=" .. T.tidy(a) .. ":" .. T.tidy(b) .. ", number=" .. n .. "](" .. F:def(f) .. ")")
          s = 0
          local h = (b - a) / n
          for j = 1, n do local x = a + (j - 1 + (k == "left" and 0 or k == "mid" and 0.5 or 1)) * h s = s + f(x) * h if T.flag(m.points) then F:point(x, f(x)) end end
          text = "S_{" .. n .. "}"
        else T.fail("show=" .. k .. " unbekannt (lower, upper, left, right, mid)") end
        lines[#lines + 1] = T.math(text .. T.near(C, s, C.digits or 3))
      end
      F:graph(f)
      if m.label ~= "none" and m.label ~= "false" then
        local x1, x2, w1, w2 = F:window()
        F:label { text = table.concat(lines, "\\\\"), name = "S", x = x1, y = w2, corner = true, style = "ana area label, align=left", free = true }
      end
    end
  end
  T.textknown.SumTable = "show;integral"
  function T.texts.SumTable(C, m, args)
    local f = T.read(C, args[1])
    local a, b = args[2]:match("^(.-):(.*)$")
    if not a then T.fail("zweites Argument a:b") end
    local ta, tb = term(C, a), term(C, b)
    local x, y = val(ta), val(tb)
    local names = { lower = T.say(C, "U_n", "L_n"), upper = T.say(C, "O_n", "U_n"), left = T.say(C, "\\text{links}", "\\text{left}"), right = T.say(C, "\\text{rechts}", "\\text{right}"), mid = T.say(C, "\\text{Mitte}", "\\text{midpoint}"), difference = T.say(C, "O_n-U_n", "U_n-L_n") }
    local show = T.list(type(m.show) == "string" and m.show or "lower,upper,difference")
    local R0 = { "$n$" }
    local rows = {}
    for i, k in ipairs(show) do rows[i] = { T.math(names[k] or T.fail("show=" .. k .. " unbekannt")) } end
    for _, n in ipairs(T.numbers(C, args[3])) do
      R0[#R0 + 1] = T.math(("%d"):format(n))
      local _, lo, hi = strips(f, x, y, n)
      for i, k in ipairs(show) do
        local s
        if k == "lower" then s = lo elseif k == "upper" then s = hi elseif k == "difference" then s = hi - lo
        else s = 0 for j = 1, n do s = s + f(x + (j - 1 + (k == "left" and 0 or k == "mid" and 0.5 or 1)) * (y - x) / n) * (y - x) / n end end
        rows[i][#rows[i] + 1] = T.math(T.gap(C, T.fixed(C, s, C.digits or 4)))
      end
    end
    local out = { table.concat(R0, "&") .. "\\\\\\hline\\rule{0pt}{2.6ex}" }
    for _, r in ipairs(rows) do out[#out + 1] = table.concat(r, "&") .. "\\\\" end
    return "\\begin{tabular}{c|" .. ("c"):rep(#R0 - 1) .. "}" .. table.concat(out) .. "\\end{tabular}"
  end

  ----------------------------------------------------------------------
  -- Integralfunktion, Stammfunktionen, Mittelwert, ln, Dirichlet
  ----------------------------------------------------------------------
  T.textknown.IntegralFunction = "upper;width;height;x;grid;label"
  function T.texts.IntegralFunction(C, m, args)
    local f = T.read(C, args[1])
    local a = term(C, args[2])
    local u = T.num(C, m.upper) or val(a) + 2
    local p, q = T.range(C, m.x)
    local x1, x2 = S.window(f)
    x1, x2 = min(x1, val(a) - 0.5), max(x2, u + 0.5)
    x1, x2 = T.num(C, p) or x1, T.num(C, q) or x2
    local F = T.primitive(C, f)
    if not F then T.fail("keine Stammfunktion gefunden") end
    local G = F.t - E.subst(F.t, { [f.var] = a })
    local name = f.name or "f"
    local var = f.var == "t" and "x" or "x"
    local top = "\\anaArea[label=none]{" .. args[1] .. "}{" .. T.tidy(val(a)) .. "}{" .. T.tidy(u) .. "}"
    local lab = T.math("F_{" .. A.short(a, C.o) .. "}")
    local v = T.quad(f, val(a), u)
    local low = "\\anaDraw[ana series 2, label={\\textcolor{anasecond}{" .. lab .. "}}]{" .. E.text(G) .. "}\\anaPoint[guides]{}{(" .. T.tidy(u) .. "," .. T.tidy(v) .. ")}"
    local o = m.grid and "grid" or ""
    return T.stack(C, m, { { o, top }, { o, low } }, x1, x2, "3.3")
  end
  T.known.Antiderivatives = "label;slopes"
  function T.cmd.Antiderivatives(F, m, args)
    local C = F.C
    local f = F:read(args[1])
    local P = T.primitive(C, f) or T.fail("keine Stammfunktion gefunden")
    local L = {}
    for i, s in ipairs(T.list(args[2])) do local c = term(C, s) L[i] = { f = A.fromterm(P.t + c, nil, f.var, f.o), c = c } end
    F:fit(L[1].f)
    for _, l in ipairs(L) do F:fit(l.f) end
    return function()
      for i, l in ipairs(L) do
        if i > 1 then F:next() end
        local n = (i - 1) % 6 + 1
        F:curve(l.f, { style = F:opt("ana curve, ana series " .. n, F.rest), label = m.label ~= "none" and T.math("C=" .. (T.brief(C, l.c))) or nil, name = "C" .. i, labelstyle = "ana label, ana series label " .. n })
      end
      if m.slopes then                          -- gleiche Steigung uebereinander
        F:next()
        for _, x in ipairs(T.numbers(C, m.slopes)) do
          local _, _, y1, y2 = F:window()
          F:line("ana guide", { x, y1 }, { x, y2 })
          for _, l in ipairs(L) do local y = l.f(x) if y > y1 and y < y2 then local p, q = F:extend({ x, y }, { x + 1, y + f(x) }, 0.7) if p then F:line("ana tangent", p, q) end F:point(x, y) end end
        end
      end
    end
  end
  T.known.MeanValue = "label"
  function T.cmd.MeanValue(F, m, args)
    local C = F.C
    local f = F:read(args[1])
    local a, b = term(C, args[2]), term(C, args[3])
    local xa, xb = val(a), val(b)
    local t, v = T.integral(C, f, a, b)
    local mu = v / (xb - xa)
    local mt = t and t / (b - a)
    local X = S.common(f, A.fromterm(mt or E.new(mu), nil, f.var, f.o), { from = xa, to = xb })
    local y1, y2 = 0, 0
    for i = 0, 40 do local y = f(xa + (xb - xa) * i / 40) if y == y then y1, y2 = min(y1, y), max(y2, y) end end
    F:fit(f) F:see(min(0, xa) - 0.4, xb + 0.5, y1, y2 * 1.05)
    return function()
      piecearea(F, f, xa, xb, "ana area")
      F:next()
      F:area("ana mean rectangle", { { xa, 0 }, { xb, 0 }, { xb, mu }, { xa, mu } })
      F:graph(f)
      F:next()
      local x1 = F:window()
      if m.label ~= "none" then F:label { text = T.math("\\mu=" .. (T.brief(C, mt or mu))), name = "mu", x = xb, y = mu, side = "right", style = "ana point label" } end
      for i, p in ipairs(X) do
        F:line("ana guide", { p.x, 0 }, { p.x, mu }) F:point(p.x, mu)
        if m.label ~= "none" then F:label { text = T.math("\\xi" .. (#X > 1 and "_{" .. i .. "}" or "")), name = "xi" .. (#X > 1 and i or ""), x = p.x, y = 0, side = mu >= 0 and "below" or "above", fixed = true, style = "ana point label" } end
      end
    end
  end
  -- Logarithmus als Flaeche unter 1/t: \anaLogArea{2}, {e}, {2,3} vergleicht [1;2] mit [3;6]
  T.known.LogArea = "label"
  function T.cmd.LogArea(F, m, args)
    local C = F.C
    local f = A.read("1/t", { var = "t" })
    local q = T.list(args[1])
    local a, b = term(C, q[1]), q[2] and term(C, q[2])
    local x, y = val(a), b and val(b)
    F:scene().var = F:scene().var or "t"
    if F:scene().m.ticks == nil then F:scene().m.ticks = "plain" end
    F:see(-0.3, max(x, b and x * y or x, 3) * 1.15, -0.25, 2.3)
    return function()
      piecearea(F, f, min(1, x), max(1, x), x >= 1 and "ana area" or "ana negative area")
      if b then F:next() piecearea(F, f, min(y, x * y), max(y, x * y), "ana negative area") end
      F:curve(f, { from = 0.05, label = "$\\frac{1}{t}$", name = "f" })
      for _, v in ipairs { 1, x, y or false, b and x * y or false } do
        if v then
          F:line("ana guide", { v, 0 }, { v, 1 / v })
        end
      end
      if m.label ~= "none" then
        local s = A.short(a, C.o)
        for _, v in ipairs { { 1, 0, "below" }, { 0, 1, "left" } } do F:label { text = "$1$", name = "1", key = v[3], x = v[1], y = v[2], side = v[3], fixed = true, style = "ana tick label" } end
        F:label { text = T.math(s), name = "a", x = x, y = 0, side = "below", fixed = true, style = "ana tick label" }
        if x ~= 1 then
          local cx, cy = centre(f, nil, min(1, x), max(1, x))
          F:label { text = T.math("\\ln(" .. s .. ")"), name = "ln(a)", x = cx, y = cy, center = true, style = "ana area label" }
        end
        if b then
          local sb, sp = A.short(b, C.o), A.short(a * b, C.o)
          F:label { text = T.math(sb), name = "b", x = y, y = 0, side = "below", fixed = true, style = "ana tick label" }
          F:label { text = T.math(sp), name = "ab", x = x * y, y = 0, side = "below", fixed = true, style = "ana tick label" }
          local cx, cy = centre(f, nil, min(y, x * y), max(y, x * y))
          F:label { text = T.math("\\ln(" .. s .. ")"), name = "same", x = cx, y = cy, center = true, style = "ana area label" }
        end
      end
    end
  end
  -- 1 auf den rationalen, 0 auf den irrationalen Zahlen; Untersumme 0, Obersumme 1
  T.known.Dirichlet = "n;label"
  function T.cmd.Dirichlet(F, m, args)
    local C = F.C
    F:see(-0.15, 1.25, -0.2, 1.4)
    local n = tonumber(m.n) or 0
    return function()
      for i = 1, n do F:area("ana upper sum", { { (i - 1) / n, 0 }, { i / n, 0 }, { i / n, 1 }, { (i - 1) / n, 1 } }) end
      F:line("ana dense line", { 0, 1 }, { 1, 1 }) F:line("ana dense line", { 0, 0 }, { 1, 0 })
      if m.label ~= "none" then
        F:label { text = T.say(C, "$x\\in\\mathbb{Q}$: $f(x)=1$", "$x\\in\\mathbb{Q}$: $f(x)=1$"), name = "rational", x = 0.5, y = 1, side = "above", style = "ana point label" }
        F:label { text = "$x\\notin\\mathbb{Q}$: $f(x)=0$", name = "irrational", x = 0.5, y = 0, side = "above", style = "ana point label" }
      end
    end
  end

  ----------------------------------------------------------------------
  -- Rechenwege
  ----------------------------------------------------------------------
  local function body(s) return T.issum(s) and "\\left(" .. s .. "\\right)" or s end
  local function int(f, C, a, b) return "\\int" .. (a and "_{" .. a .. "}^{" .. b .. "}" or " ") .. body(f:tex(C.o)) .. "\\,\\mathrm{d}" .. T.var(f) end
  local function inttex(C, t, v, a, b) return "\\int" .. (a and "_{" .. a .. "}^{" .. b .. "}" or " ") .. body(A.short(t, C.o)) .. "\\,\\mathrm{d}" .. A.nametex(v) end
  -- Stammfunktion ausmultipliziert, wenn sie ganzrational ist
  local function st(C, F)
    if E.poly(F.t, F.var) then return (E.tex(F.t, { main = F.var })) end
    return A.short(F.t, C.o)
  end
  T.primitivetex = st
  local function anti(C, f) return T.primitive(C, f) or T.fail("zu " .. f:tex(C.o) .. " wurde keine elementare Stammfunktion gefunden") end
  local function verify(C, w, f, F)
    w.text("Probe: $" .. F:symbol() .. "'(" .. T.var(f) .. ")=" .. f:label() .. "$", "Check: $" .. F:symbol() .. "'(" .. T.var(f) .. ")=" .. f:label() .. "$")
  end
  -- Substitution u(x): f(u) u' = Integrand
  local function substitution(C, f, given)
    local R0 = T.Reader
    local x = f.var
    local tree = f.pieces[1].tree
    local function ex(n) local t = E.parse(R0.lua(n), C.o) return t end
    local function put(n, inner) if n == inner then return { op = "name", name = "u" } end if type(n) ~= "table" then return n end local r = {} for k, v in pairs(n) do r[k] = type(v) == "table" and put(v, inner) or v end return r end
    local best
    local function try(outer, inner)             -- outer: Baum mit inner darin
      if best then return end
      local u = ex(inner)
      if not u or not E.has(u, x) or E.text(u) == x then return end
      if given and not E.equal(u, given) then return end
      local g = ex(put(outer, inner))
      if not g or E.has(g, x) then return end
      local du = Cal.diff(u, x, 1)
      local c = f.t / (E.subst(g, { u = u }) * du)
      if not E.has(c, x) then best = { u = u, du = du, f = c * g, c = c } end
    end
    local function walk(n, above)
      if type(n) ~= "table" then return end
      local L = {}
      for _, k in ipairs(above) do L[#L + 1] = k end
      if n.op ~= "num" and n.op ~= "name" then
        for i = #above, 1, -1 do try(above[i], n) end
        if n.op == "call" then try(n, n) end
      end
      L[#L + 1] = n
      if n.op == "div" then                      -- 1/b
        walk(n.a, L)
        L[#L + 1] = { op = "div", a = { op = "num", s = "1" }, b = n.b }
        walk(n.b, L)
      else
        walk(n.a, L) walk(n.b, L)
        for _, k in ipairs(n.args or {}) do walk(k, L) end
      end
    end
    walk(tree, {})
    return best
  end
  T.substitution = substitution
  function T.stepkinds.substitution(C, w, f, rest)
    local given
    local u = rest:match("u%s*=%s*([^,]+)")
    if u then given = term(C, u) rest = K.trim((rest:gsub("u%s*=%s*[^,]+,?", ""))) end
    local a, b = bounds(C, rest)
    local q = substitution(C, f, given) or T.fail("keine passende Substitution gefunden")
    local x = T.var(f)
    local g = A.fromterm(q.f, "g", "u", f.o)
    local G = anti(C, g)
    local function s(t) return A.short(t, C.o) end
    w.math("u=" .. s(q.u) .. ",\\qquad\\frac{\\mathrm{d}u}{\\mathrm{d}" .. x .. "}=" .. s(q.du) .. "\\quad\\Rightarrow\\quad\\mathrm{d}" .. x .. "=" .. (q.du == one and "\\mathrm{d}u" or "\\frac{\\mathrm{d}u}{" .. s(q.du) .. "}"))
    if a then
      w.text("Neue Grenzen:", "New limits:")
      local ua, ub = E.subst(q.u, { [f.var] = a }), E.subst(q.u, { [f.var] = b })
      w.math("u(" .. s(a) .. ")=" .. s(ua) .. ",\\qquad u(" .. s(b) .. ")=" .. s(ub))
      w.next()
      w.chain(int(f, C, s(a), s(b)), { "=" .. inttex(C, q.f, "u", s(ua), s(ub)), "=\\Bigl[" .. s(G.t) .. "\\Bigr]_{" .. s(ua) .. "}^{" .. s(ub) .. "}", "=" .. s(E.subst(G.t, { u = ub }) - E.subst(G.t, { u = ua })) })
    else
      w.next()
      w.chain(int(f, C), { "=" .. inttex(C, q.f, "u"), "=" .. s(G.t) .. "+C", "=" .. s(E.subst(G.t, { u = q.u })) .. "+C" })
    end
  end
  T.stepnames["integration by parts"] = "parts"
  function T.stepkinds.parts(C, w, f, rest)
    local a, b = bounds(C, rest)
    local x = T.var(f)
    local function s(t) return A.short(t, C.o) end
    local _, R0 = I.antiderivative(f.t, f.var, C.o)
    local L = {}
    for _, r in ipairs(type(R0) == "table" and R0 or {}) do if r.rule == "parts" then L[#L + 1] = r end end
    if #L == 0 then T.fail("partielle Integration passt hier nicht") end
    w.math("\\int u(" .. x .. ")\\cdot v'(" .. x .. ")\\,\\mathrm{d}" .. x .. "=u(" .. x .. ")\\cdot v(" .. x .. ")-\\int u'(" .. x .. ")\\cdot v(" .. x .. ")\\,\\mathrm{d}" .. x)
    local done, sign = nil, ""
    local F = anti(C, f)
    for i, r in ipairs(L) do
      if i > 1 then w.next() w.text("Noch einmal partiell integrieren:", "Integrate by parts once more:") end
      w.math("\\begin{aligned}u(" .. x .. ")&=" .. s(r.u) .. "&\\qquad v'(" .. x .. ")&=" .. s(r.dv) .. "\\\\u'(" .. x .. ")&=" .. s(r.du) .. "&v(" .. x .. ")&=" .. s(r.v) .. "\\end{aligned}")
      local g = r.u * r.dv
      local right = { "=" .. sum(s(r.u)) .. "\\cdot " .. sum(s(r.v)) .. "-" .. inttex(C, r.rest, f.var) }
      if i == #L then
        local rest0 = select(1, I.antiderivative(r.rest, f.var, C.o))
        if E.is(rest0) then right[#right + 1] = "=" .. s(r.u * r.v - rest0) .. "+C" end
      end
      w.chain(inttex(C, g, f.var), right)
    end
    w.next()
    if #L > 1 then w.text("Zusammen:", "Together:") w.math(int(f, C) .. "=" .. T.gap(C, st(C, F)) .. "+C") end
    if a then w.math(int(f, C, s(a), s(b)) .. "=\\Bigl[" .. st(C, F) .. "\\Bigr]_{" .. s(a) .. "}^{" .. s(b) .. "}=" .. T.gap(C, s((T.integral(C, f, a, b))))) end
  end
  T.stepnames["partial fractions"] = "fractions"
  function T.stepkinds.fractions(C, w, f, rest)
    local a, b = bounds(C, rest)
    local x = T.var(f)
    local function s(t) return A.short(t, C.o) end
    local P = E.apart(f.t, f.var)
    if not P then T.fail("keine gebrochenrationale Funktion") end
    local whole, parts = zero, {}
    for _, p in ipairs(P) do if E.poly(p, f.var) then whole = whole + p else parts[#parts + 1] = p end end
    if #parts == 0 then T.fail("keine gebrochenrationale Funktion") end
    local proper = f.t - whole
    if not whole:iszero() then w.text("Polynomdivision:", "Polynomial division:") w.math(f:tex(C.o) .. "=" .. s(whole) .. signed(s(proper))) end
    -- Ansatz: Zaehler A, B, .. ueber den Nennern der Teilbrueche
    local names, ansatz, values, N = { "A", "B", "D", "E", "F", "G" }, {}, {}, nil
    local simple = true
    local L = E.factor(proper)
    local den = {}
    for _, q in ipairs(L) do if q.m < 0 and E.has(q.t, f.var) then den[#den + 1] = q local _, k = E.poly(q.t, f.var) simple = simple and k == 1 end end
    if simple then
      local all = one
      for _, q in ipairs(den) do all = all * q.t ^ E.new(-q.m) end
      N = proper * all
      local i = 0
      local right, known = {}, {}
      for _, q in ipairs(den) do
        for k = 1, -q.m do
          i = i + 1
          local d = q.t ^ E.new(k)
          local dt = s(q.t)
          ansatz[i] = "\\frac{" .. names[i] .. "}{" .. (k == 1 and dt or sum(dt) .. "^{" .. k .. "}") .. "}"
          -- Zaehler aus der Zerlegung ablesen
          local v = zero
          for _, p in ipairs(parts) do local c = p * d if not E.has(c, f.var) then v = c end end
          values[i] = v
          local others = {}
          for _, r in ipairs(den) do local e = -r.m - (r == q and k or 0) if e > 0 then others[#others + 1] = sum(s(r.t)) .. (e > 1 and "^{" .. e .. "}" or "") end end
          right[i] = names[i] .. (#others > 0 and "\\cdot " .. table.concat(others) or "")
        end
      end
      w.text("Ansatz:", "General form:")
      w.math(s(proper):gsub("^%-", "-") .. "=" .. table.concat(ansatz, "+"))
      w.text("Multiplizieren mit dem Nenner:", "Multiply by the denominator:")
      w.math(s(N) .. "=" .. table.concat(right, "+"))
      w.next()
      local one0 = true
      for _, q in ipairs(den) do one0 = one0 and q.m == -1 end
      if one0 then
        w.text("Einsetzen der Nullstellen des Nenners:", "Insert the zeros of the denominator:")
        local R1 = {}
        for j, q in ipairs(den) do
          local Q = E.poly(q.t, f.var)
          local z = -(Q[0] or zero) / Q[1]
          local other = one
          for _, r in ipairs(den) do if r ~= q then other = other * E.subst(r.t, { [f.var] = z }) end end
          R1[j] = x .. "=" .. s(z) .. "&\\colon&" .. s(E.subst(N, { [f.var] = z })) .. "&=" .. names[j] .. "\\cdot " .. par(s(other)) .. "&&\\Rightarrow\\;" .. names[j] .. "=" .. T.gap(C, s(values[j]))
        end
        w.math("\\begin{aligned}" .. table.concat(R1, "\\\\") .. "\\end{aligned}")
      else
        local V = {}
        for j = 1, i do V[j] = names[j] .. "=" .. T.gap(C, s(values[j])) end
        w.text("Koeffizientenvergleich:", "Comparing coefficients:") w.math(table.concat(V, ",\\quad "))
      end
    end
    local S0 = {}
    for j, p in ipairs(P) do S0[j] = (j > 1 and signed or function(z) return z end)(s(p)) end
    w.math(f:tex(C.o) .. "=" .. table.concat(S0))
    w.next()
    local R2 = {}
    for j, p in ipairs(P) do local q = st(C, anti(C, A.fromterm(p, nil, f.var, f.o))) R2[j] = j > 1 and signed(q) or q end
    w.math(int(f, C) .. "=" .. T.gap(C, table.concat(R2)) .. "+C")
    if a then T.stepkinds.integral(C, w, f, rest, {}) end
  end
  local rulenames = { substitution = true, parts = true }
  function T.stepkinds.antiderivative(C, w, f)
    local F = anti(C, f)
    local function s(t) return A.short(t, C.o) end
    w.math(int(f, C) .. "=" .. T.gap(C, st(C, F)) .. "+C")
    w.text("Probe:", "Check:")
    w.math("\\left(" .. st(C, F) .. "+C\\right)'=" .. f:tex(C.o))
  end
  -- [F(x)] von a bis b als Liste fuer w.chain
  local function evaluate(C, f, F, a, b, t, v)
    local function s(q) return A.short(q, C.o) end
    local Fb, Fa = T.insert(C, F, b) or s(F:at(b)), T.insert(C, F, a) or s(F:at(a))
    local L = { "=\\left[" .. st(C, F) .. "\\right]_{" .. s(a) .. "}^{" .. s(b) .. "}" }
    if #Fb + #Fa < 130 then L[2] = "=" .. Fb .. "-\\left(" .. Fa .. "\\right)" end
    L[#L + 1] = "=" .. s(t)
    if L[#L] == L[#L - 1] then L[#L] = nil end
    local r = s(t)
    if #f.params == 0 and v and not r:match("^%-?[%d]+$") and not r:match("^%-?\\frac{%d+}{%d+}$") then L[#L] = L[#L] .. T.near(C, v, C.digits or 3) end
    return L
  end
  T.evaluate = evaluate
  function T.stepkinds.integral(C, w, f, rest)
    local a, b = bounds(C, rest)
    if not a then return T.stepkinds.antiderivative(C, w, f) end
    local function s(t) return A.short(t, C.o) end
    if a == "-inf" or b == "inf" or a == "inf" or b == "-inf" then return T.stepkinds.improper(C, w, f, rest) end
    if f.piecewise then
      local P, sumt = {}, {}
      for _, p in ipairs(f.pieces) do
        for _, v in ipairs(S.intersect(p.set, { { a = { t = a, x = val(a) }, b = { t = b, x = val(b) }, ca = true, cb = true } })) do
          if val(v.b.t or E.new(v.b.x)) > val(v.a.t or E.new(v.a.x)) then
            local g = A.fromterm(p.t, nil, f.var, f.o)
            P[#P + 1] = { g = g, a = v.a.t or E.new(v.a.x), b = v.b.t or E.new(v.b.x) }
            sumt[#sumt + 1] = int(g, C, s(P[#P].a), s(P[#P].b))
          end
        end
      end
      table.sort(P, function(p, q) return val(p.a) < val(q.a) end)
      local V, R1, total = {}, {}, zero
      for i, p in ipairs(P) do
        sumt[i] = int(p.g, C, s(p.a), s(p.b))
        local F = anti(C, p.g)
        V[i] = "\\left[" .. st(C, F) .. "\\right]_{" .. s(p.a) .. "}^{" .. s(p.b) .. "}"
        local q = T.integral(C, p.g, p.a, p.b)
        R1[i] = i > 1 and signed(s(q)) or s(q) total = total + q
      end
      w.text("An den Nahtstellen teilen:", "Split at the joints:")
      w.chain("\\int_{" .. s(a) .. "}^{" .. s(b) .. "}" .. f:label() .. "\\,\\mathrm{d}" .. T.var(f), { "=" .. table.concat(sumt, "+"), "=" .. table.concat(V, "+"), "=" .. table.concat(R1), "=" .. s(total) })
      return
    end
    local t, v, r = T.integral(C, f, a, b)
    if r and (r.improper or r.kind == "divergent") then return T.stepkinds.improper(C, w, f, rest) end
    if not t then
      if v then w.math(int(f, C, s(a), s(b)) .. "\\approx " .. T.gap(C, T.fixed(C, v, C.digits or 4))) w.text("Eine elementare Stammfunktion wurde nicht gefunden, der Wert ist numerisch berechnet.", "No elementary antiderivative was found, the value has been computed numerically.") return end
      T.fail("das Integral wurde nicht bestimmt" .. (r and r.kind == "undefined" and ": der Term ist dort nicht ueberall definiert" or ""))
    end
    w.chain(int(f, C, s(a), s(b)), evaluate(C, f, anti(C, f), a, b, t, v))
  end
  T.stepnames["improper integral"] = "improper"
  function T.stepkinds.improper(C, w, f, rest)
    local a, b = bounds(C, rest)
    local function s(t) return t == "inf" and "\\infty" or t == "-inf" and "-\\infty" or A.short(t, C.o) end
    local ok, r = pcall(I.definite, f.t, f.var, a, b, C.o)
    if not ok or not r then T.fail("das Integral wurde nicht bestimmt") end
    local F = anti(C, f)
    local function def(t) return E.is(t) and f:at(t) and val(t) == val(t) and f(val(t)) == f(val(t)) end
    if a == "-inf" and b == "inf" or r.cuts and #r.cuts > 0 then
      local cut = r.cuts and r.cuts[1] or zero
      cut = E.is(cut) and cut or type(cut) == "table" and cut.t or zero
      w.text("Teilen in zwei uneigentliche Integrale:", "Split into two improper integrals:")
      w.math(int(f, C, s(a), s(b)) .. "=" .. int(f, C, s(a), s(cut)) .. "+" .. int(f, C, s(cut), s(b)))
      local function part(u, v)
        w.next()
        T.stepkinds.improper(C, w, f, (type(u) == "string" and u or E.text(u)) .. "," .. (type(v) == "string" and v or E.text(v)))
      end
      part(a, cut) part(cut, b)
      w.next()
      if r.kind == "finite" then w.math(int(f, C, s(a), s(b)) .. "=" .. T.gap(C, s(r.t)))
      else w.text("Das Integral existiert nicht, denn ein Teil ist divergent.", "The integral does not exist because one part diverges.") end
      return
    end
    local right = b == "inf" or not def(b)
    local k = E.var("k")
    local lim = right and "\\lim_{k\\to " .. s(b) .. (b == "inf" and "" or "-") .. "}" or "\\lim_{k\\to " .. s(a) .. (a == "-inf" and "" or "+") .. "}"
    local p, q = right and a or k, right and k or b
    local L = { "=" .. lim .. int(f, C, s(p), s(q)), "=" .. lim .. "\\left[" .. st(C, F) .. "\\right]_{" .. s(p) .. "}^{" .. s(q) .. "}" }
    local diff = E.subst(F.t, { [f.var] = q }) - E.subst(F.t, { [f.var] = p })
    L[3] = "=" .. lim .. body(s(diff))
    if r.kind == "finite" then
      L[4] = "=" .. s(r.t)
      if #f.params == 0 and not L[4]:match("^=%-?%d+$") and not L[4]:match("^=%-?\\frac{%d+}{%d+}$") then L[4] = L[4] .. T.near(C, val(r.t), C.digits or 3) end
    elseif r.kind == "divergent" then L[4] = "=" .. ((r.sign or 1) > 0 and "\\infty" or "-\\infty") end
    w.chain(int(f, C, s(a), s(b)), L)
    if r.kind == "divergent" then w.text("Das uneigentliche Integral ist divergent.", "The improper integral diverges.") else w.text("Das uneigentliche Integral ist konvergent.", "The improper integral converges.") end
  end
  -- Inhalt von Flaechen: nach Nullstellen bzw. Schnittstellen teilen
  local function content(C, w, d, P, a, b, name)
    local function at(t) return type(t) == "number" and t or val(t) end
    local function s(t) return type(t) == "number" and T.fixed(C, t, C.digits or 3) or A.short(t, C.o) end
    local L = { { t = a, x = at(a) } }
    for _, p in ipairs(P) do if p.x > at(a) + 1e-9 and p.x < at(b) - 1e-9 then L[#L + 1] = { t = p.t or p.x, x = p.x } end end
    L[#L + 1] = { t = b, x = at(b) }
    local rough
    for _, p in ipairs(L) do rough = rough or type(p.t) == "number" end
    if rough then                           -- Grenzen nur gerundet bekannt
      w.text("Mit den gerundeten Grenzen:", "With the rounded limits:")
      local V, total = {}, 0
      for i = 1, #L - 1 do
        w.next()
        local x = T.quad(d, L[i].x, L[i + 1].x)
        w.math(int(d, C, s(L[i].t), s(L[i + 1].t)) .. "\\approx " .. T.gap(C, T.fixed(C, x, C.digits or 3)))
        V[i] = "\\left|" .. T.fixed(C, x, C.digits or 3) .. "\\right|"
        total = total + abs(x)
      end
      w.next()
      w.math((name or "A") .. "\\approx " .. table.concat(V, "+") .. "\\approx " .. T.gap(C, T.fixed(C, total, C.digits or 3)) .. "\\;\\text{" .. T.say(C, "FE", "square units") .. "}")
      return
    end
    local F = anti(C, d)
    local V, total = {}, zero
    for i = 1, #L - 1 do
      w.next()
      local u, v = L[i].t, L[i + 1].t
      local t, x = T.integral(C, d, u, v)
      if not t then T.fail("Teilflaeche nicht bestimmt") end
      w.chain(int(d, C, s(u), s(v)), evaluate(C, d, F, u, v, t, x))
      V[i] = "\\left|" .. s(t) .. "\\right|"
      total = total + (x < 0 and -t or t)
    end
    w.next()
    local r = s(total)
    w.chain(name or "A", { #V > 1 and "=" .. table.concat(V, "+") or "=" .. V[1], "=" .. r .. (r:match("^%d+$") and "" or T.near(C, val(total), C.digits or 3)) .. "\\;\\text{" .. T.say(C, "FE", "square units") .. "}" })
  end
  function T.stepkinds.area(C, w, f, rest)
    local between = rest:match("^between%s+(.*)$")
    if between then return T.stepkinds.between(C, w, f, between) end
    local a, b = bounds(C, rest)
    w.text("Nullstellen von $" .. f:symbol() .. "$:", "Zeros of $" .. f:symbol() .. "$:")
    local L = T.zero(C, w, f, f, {})
    if a then L = S.zeros(f, { from = a, to = b })
      if L.general == nil and #L > 0 then end
    end
    if not a then
      if #L < 2 then T.fail("area: der Graph schliesst mit der x-Achse keine Flaeche ein, Grenzen angeben") end
      a, b = L[1].t or L[1].x, L[#L].t or L[#L].x
    end
    content(C, w, f, L, a, b)
  end
  function T.stepkinds.between(C, w, f, rest)
    local gs, r = rest, nil
    local head, tail = rest:match("^(.-)%s+from%s+(.*)$")   -- between g(x)=.. from 0 2
    if head then gs, r = head, tail end
    local a, b
    if r then a, b = bounds(C, r) end
    w.text("Schnittstellen:", "Points of intersection:")
    local L, g = T.stepkinds.equation(C, w, f, gs, {})
    g = g or T.read(C, gs)
    if not a then
      if #L < 2 then T.fail("between: die Graphen schliessen keine Flaeche ein, mit 'from a b' Grenzen angeben") end
      a, b = L[1].t or L[1].x, L[#L].t or L[#L].x
    end
    local d = A.fromterm(f.t - E.subst(g.t, { [g.var] = E.var(f.var) }), "d", f.var, f.o)
    w.text("Differenzfunktion:", "Difference function:")
    w.math(d:label() .. "=" .. f:label() .. "-" .. (g.name and g.name ~= f.name and g:label() or "g(" .. T.var(f) .. ")") .. "=" .. A.short(d.t, C.o))
    local P = S.common(f, g)
    content(C, w, d, P, a, b)
  end
  -- Obersumme als Term in n, dann n -> unendlich: sums 0 2, sums upper 0 2, sums lower 0 2
  local powers = { [0] = "n", "\\frac{n(n+1)}{2}", "\\frac{n(n+1)(2n+1)}{6}", "\\frac{n^2(n+1)^2}{4}" }
  local powert = { [0] = "n", "n*(n+1)/2", "n*(n+1)*(2*n+1)/6", "n^2*(n+1)^2/4" }
  function T.stepkinds.sums(C, w, f, rest)
    local which, r = rest:match("^(%a+)%s+(.*)$")
    if which ~= "lower" and which ~= "upper" then which, r = "upper", rest end
    local a, b = bounds(C, r)
    if not a then T.fail("sums braucht zwei Grenzen") end
    local function s(t) return A.short(t, C.o) end
    local P, deg = E.poly(f.t, f.var)
    if not P or deg > 3 then T.fail("sums rechnet mit ganzrationalen Funktionen bis zum Grad 3") end
    local X = S.extrema(f, { from = a, to = b })
    local rising = f(val(b)) >= f(val(a))
    for _, p in ipairs(X) do if p.kind ~= "saddle" and p.x > val(a) + 1e-9 and p.x < val(b) - 1e-9 then T.fail("sums: f muss im Intervall monoton sein") end end
    local right = (which == "upper") == rising
    local n, k = E.var("n"), E.var("k")
    local h = (b - a) / n
    local i = right and k or k - one
    local xk = a + i * h
    local sy = (which == "upper" and T.say(C, "O", "U") or T.say(C, "U", "L")) .. "_n"
    w.text("$" .. f:symbol() .. "$ ist auf $" .. T.settex(C, { { a = { t = a, x = val(a) }, b = { t = b, x = val(b) }, ca = true, cb = true } }, f.var) .. "$ monoton " .. (rising and "wachsend" or "fallend") .. ", der " .. (which == "upper" and "größte" or "kleinste") .. " Wert liegt jeweils am " .. (right and "rechten" or "linken") .. " Rand des Streifens.",
      "$" .. f:symbol() .. "$ is " .. (rising and "increasing" or "decreasing") .. " on $" .. T.settex(C, { { a = { t = a, x = val(a) }, b = { t = b, x = val(b) }, ca = true, cb = true } }, f.var) .. "$, the " .. (which == "upper" and "largest" or "smallest") .. " value is at the " .. (right and "right" or "left") .. " end of each strip.")
    local ks = right and "k" or "(k-1)"
    w.math("\\Delta x=" .. "\\frac{" .. s(b - a) .. "}{n},\\qquad x_k=" .. (a:iszero() and "" or s(a) .. "+") .. ks .. "\\cdot\\frac{" .. s(b - a) .. "}{n}")
    w.next()
    local fk = E.subst(f.t, { [f.var] = xk }) * h
    local Q = E.poly(fk, "k")
    local L = { "=\\sum_{k=1}^{n}f\\left(x_k\\right)\\cdot\\Delta x" }
    local insert = T.insert(C, f, xk, (a:iszero() and "" or s(a) .. "+") .. "\\tfrac{" .. s(b - a) .. "}{n}" .. ks)
    L[2] = "=\\frac{" .. s(b - a) .. "}{n}\\sum_{k=1}^{n}" .. (insert and body(insert) or "f(x_k)")
    local S1, S2, total = {}, {}, zero
    for j = 3, 0, -1 do
      local c = Q[j]
      if c and not c:iszero() then
        S1[#S1 + 1] = (#S1 > 0 and signed or function(z) return z end)(j == 0 and s(c * n) or s(c) .. "\\sum_{k=1}^{n}k" .. (j > 1 and "^" .. j or ""))
        S2[#S2 + 1] = (#S2 > 0 and signed or function(z) return z end)(j == 0 and s(c * n) or s(c) .. "\\cdot " .. powers[j])
        total = total + c * E.parse(powert[j])
      end
    end
    L[3] = "=" .. table.concat(S1) L[4] = "=" .. table.concat(S2)
    w.chain(sy, L)
    local lim = Cal.limit(total, "n", "inf", nil, {})
    local ex = zero
    for _, q in ipairs(E.apart(total, "n") or { total }) do ex = ex + q end
    w.math("=" .. E.aparttex(total, "n", C.o))
    w.next()
    w.text("Grenzwert für $n\\to\\infty$:", "Limit for $n\\to\\infty$:")
    w.math("\\int_{" .. s(a) .. "}^{" .. s(b) .. "}" .. body(f:tex(C.o)) .. "\\,\\mathrm{d}" .. T.var(f) .. "=\\lim_{n\\to\\infty}" .. sy .. "=" .. T.gap(C, s(lim.t)))
  end
  function T.stepkinds.sum(C, w, f, rest)        -- sum upper 4 0 2 mit Zahlen
    local which, r = rest:match("^(%a+)%s+(.*)$")
    if not which then which, r = "upper", rest end
    local q = T.list((r:gsub("%s+", ",")))
    if #q ~= 3 then T.fail("sum braucht Art, Anzahl und zwei Grenzen: sum upper 4 0 2") end
    local n, a, b = tonumber(q[1]), term(C, q[2]), term(C, q[3])
    local L0, lo, hi = strips(f, val(a), val(b), n)
    local function s(t) return A.short(t, C.o) end
    local h = (b - a) / E.new(n)
    local P, V, total = {}, {}, 0
    for i, z in ipairs(L0) do
      local x
      if which == "left" then x = z.u elseif which == "right" then x = z.v elseif which == "mid" then x = (z.u + z.v) / 2
      else
        local y = which == "lower" and z.lo or z.hi
        x = abs(f(z.u) - y) < 1e-12 * max(1, abs(y)) and z.u or abs(f(z.v) - y) < 1e-12 * max(1, abs(y)) and z.v or nil
      end
      local t = x and (x == z.u and a + h * E.new(i - 1) or x == z.v and a + h * E.new(i) or a + h * (E.new(2 * i - 1) / E.new(2)))
      local y = x and f(x) or which == "lower" and z.lo or z.hi
      P[i] = t and f:label(T.small(s(t))) or "f(\\xi_{" .. i .. "})"
      V[i] = (i > 1 and signed or function(u) return u end)(T.fixed(C, y, C.digits or 3))
      total = total + y * val(h)
    end
    local function cut(L, sep) if #L > 6 then return L[1] .. sep .. L[2] .. sep .. "\\dots" .. sep .. L[#L] end return table.concat(L, sep) end
    w.math("\\Delta x=\\frac{" .. s(b) .. "-" .. par(s(a)) .. "}{" .. n .. "}=" .. s(h))
    local name = ({ upper = T.say(C, "O", "U"), lower = T.say(C, "U", "L") })[which] or "S"
    w.chain(name .. "_{" .. n .. "}", { "=" .. s(h) .. "\\cdot\\left(" .. cut(P, "+") .. "\\right)", (#V > 6 and nil or "\\approx " .. s(h) .. "\\cdot\\left(" .. table.concat(V) .. "\\right)") or T.near(C, total, C.digits or 4), #V <= 6 and T.near(C, total, C.digits or 4) or nil })
  end
  T.stepnames["mean value"] = "mean"
  function T.stepkinds.mean(C, w, f, rest)
    local a, b = bounds(C, rest)
    if not a then T.fail("mean braucht zwei Grenzen") end
    local function s(t) return A.short(t, C.o) end
    local t, v = T.integral(C, f, a, b)
    w.text("Mittelwert der Funktionswerte:", "Mean of the function values:")
    local L = { "=\\frac{1}{" .. s(b) .. "-" .. par(s(a)) .. "}" .. int(f, C, s(a), s(b)) }
    if t then
      local r = s(t / (b - a))
      L[2] = "=" .. s(one / (b - a)) .. "\\cdot\\left[" .. st(C, anti(C, f)) .. "\\right]_{" .. s(a) .. "}^{" .. s(b) .. "}"
      L[3] = "=" .. r .. (r:match("^%-?%d+$") and "" or T.near(C, v / val(b - a), C.digits or 3))
    else L[2] = T.near(C, v / val(b - a), C.digits or 3) end
    w.chain("\\mu", L)
    w.next()
    local mu = t and t / (b - a) or E.new(v / val(b - a))
    local X = S.common(f, A.fromterm(mu, nil, f.var, f.o), { from = a, to = b })
    w.text("Dieser Wert wird angenommen:", "This value is attained:")
    for i, p in ipairs(X) do X[i].t = p.t end
    w.math(f:label("\\xi") .. "=" .. s(mu) .. "\\quad\\Leftarrow\\quad " .. T.solutions(C, X, "\\xi", ",\\;"))
  end
  -- Bestand aus der Aenderungsrate: stock 10 0 4
  function T.stepkinds.stock(C, w, f, rest)
    local q = T.list((rest:gsub("%s+", ",")))
    if #q ~= 3 then T.fail("stock braucht Anfangsbestand und zwei Zeiten: stock 10 0 4") end
    local B, a, b = term(C, q[1]), term(C, q[2]), term(C, q[3])
    local function s(t) return A.short(t, C.o) end
    local t, v = T.integral(C, f, a, b)
    w.text("Der Bestand am Ende ist der Anfangsbestand plus die gesamte Änderung:", "The final stock is the initial stock plus the total change:")
    local L = { "=B(" .. s(a) .. ")+" .. int(f, C, s(a), s(b)) }
    if t then L[2] = "=" .. s(B) .. "+\\left[" .. st(C, anti(C, f)) .. "\\right]_{" .. s(a) .. "}^{" .. s(b) .. "}" L[3] = "=" .. s(B) .. signed(s(t)) L[4] = "=" .. s(B + t) .. (s(B + t):match("^%-?%d+$") and "" or T.near(C, val(B + t), C.digits or 3))
    else L[2] = T.near(C, val(B) + v, C.digits or 3) end
    w.chain("B(" .. s(b) .. ")", L)
  end
  -- Herleitung des Logarithmus als Integral
  T.stepkinds["logarithm!"] = true
  function T.stepkinds.logarithm(C, w, arg)
    w.text("Für $x>0$ sei $L(x)=\\int_1^x\\frac{1}{t}\\,\\mathrm{d}t$. Der Integrand ist stetig, also gilt nach dem Hauptsatz", "For $x>0$ let $L(x)=\\int_1^x\\frac{1}{t}\\,\\mathrm{d}t$. The integrand is continuous, so by the fundamental theorem")
    w.math("L'(x)=\\frac{1}{x}>0,\\qquad L(1)=0,")
    w.text("$L$ wächst also streng monoton und ist umkehrbar.", "so $L$ is strictly increasing and invertible.")
    w.next()
    w.text("Funktionalgleichung, mit der Substitution $t=a\\cdot u$, $\\mathrm{d}t=a\\,\\mathrm{d}u$:", "Functional equation, with the substitution $t=a\\cdot u$, $\\mathrm{d}t=a\\,\\mathrm{d}u$:")
    w.chain("L(a\\cdot b)", { "=\\int_1^{a}\\frac{1}{t}\\,\\mathrm{d}t+\\int_a^{ab}\\frac{1}{t}\\,\\mathrm{d}t", "=L(a)+\\int_1^{b}\\frac{1}{a\\,u}\\cdot a\\,\\mathrm{d}u", "=L(a)+L(b)" })
    w.next()
    w.text("Daraus folgt $L(2^n)=n\\cdot L(2)$ mit $L(2)>\\frac{1}{2}$. $L$ ist unbeschränkt und nimmt nach dem Zwischenwertsatz den Wert $1$ an. Diese Stelle heißt $\\mathrm{e}$:", "Hence $L(2^n)=n\\cdot L(2)$ with $L(2)>\\frac{1}{2}$. So $L$ is unbounded and by the intermediate value theorem takes the value $1$. This place is called $\\mathrm{e}$:")
    w.math("\\int_1^{\\mathrm{e}}\\frac{1}{t}\\,\\mathrm{d}t=1,\\qquad L(\\mathrm{e}^{r})=r\\cdot L(\\mathrm{e})=r")
    w.next()
    w.text("$L$ ist also der Logarithmus zur Basis $\\mathrm{e}$, seine Umkehrfunktion die $\\mathrm{e}$-Funktion:", "So $L$ is the logarithm to the base $\\mathrm{e}$ and its inverse is the exponential function:")
    w.math("L=\\ln,\\qquad\\left(\\mathrm{e}^{x}\\right)'=\\frac{1}{L'\\left(\\mathrm{e}^{x}\\right)}=\\mathrm{e}^{x}")
  end
  -- int f'/f = ln|f|
  T.stepnames["logarithmic"] = "logarithmic"
  function T.stepkinds.logarithmic(C, w, f)
    local function s(t) return A.short(t, C.o) end
    local best
    for _, q in ipairs(E.factor(f.t)) do end
    local n = f.pieces[1].tree
    if n.op ~= "div" then T.fail("logarithmic: der Term ist kein Bruch") end
    local d = E.parse(T.Reader.lua(n.b), C.o)
    local c = f.t / (Cal.diff(d, f.var, 1) / d)
    if E.has(c, f.var) then T.fail("logarithmic: der Zaehler ist kein Vielfaches der Ableitung des Nenners") end
    w.text("Der Zähler ist " .. (c == one and "" or "bis auf den Faktor $" .. s(c) .. "$ ") .. "die Ableitung des Nenners $n(" .. T.var(f) .. ")=" .. s(d) .. "$:", "The numerator is " .. (c == one and "" or "up to the factor $" .. s(c) .. "$ ") .. "the derivative of the denominator $n(" .. T.var(f) .. ")=" .. s(d) .. "$:")
    local cs = c == one and "" or s(c)
    w.chain(int(f, C), { "=" .. cs .. "\\int\\frac{n'(" .. T.var(f) .. ")}{n(" .. T.var(f) .. ")}\\,\\mathrm{d}" .. T.var(f), "=" .. cs .. "\\ln\\left|" .. s(d) .. "\\right|+C" })
  end
  -- Werte fuer \anaValue: integral 0 2, area 0 2, mean 0 2
  function T.values.integral(C, f, rest) local a, b = bounds(C, rest) local t, v, r = T.integral(C, f, a, b) return t or v or r and r.kind == "divergent" and ((r.sign or 1) > 0 and huge or -huge) or T.fail("Integral nicht bestimmt") end
  function T.values.mean(C, f, rest) local a, b = bounds(C, rest) local t, v = T.integral(C, f, a, b) return t and t / (b - a) or v / val(b - a) end
  function T.values.area(C, f, rest)
    local a, b = bounds(C, rest)
    local Z = S.zeros(f, a and { from = a, to = b })
    if not a then a, b = Z[1] and Z[1].t, Z[#Z] and Z[#Z].t end
    if not a then T.fail("keine Flaeche") end
    local L = { a }
    for _, z in ipairs(Z) do if z.x > val(a) + 1e-9 and z.x < val(b) - 1e-9 then L[#L + 1] = z.t or E.new(z.x) end end
    L[#L + 1] = b
    local t, x = zero, 0
    for i = 1, #L - 1 do local p, q = T.integral(C, f, L[i], L[i + 1]) x = x + abs(q) t = t and p and t + (q < 0 and -p or p) or nil end
    return t or x
  end
end
