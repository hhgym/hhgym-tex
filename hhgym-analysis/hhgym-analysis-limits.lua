-- hhgym-analysis-limits.lua -- Bibliothek limits: Folgen, Grenzwerte, Stetigkeit
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
  T.need("derivative,discussion")
  local A, S, E, K, Eq, St, Cal = T.A, T.S, T.E, T.K, T.Eq, T.St, T.Cal
  local H = require("hhgym-cas-cluster")
  local abs, max, min, huge, floor, ceil = math.abs, math.max, math.min, math.huge, math.floor, math.ceil
  local zero, one = E.new(0), E.new(1)
  local signed, sum = T.signed, T.parsum
  local function term(C, s) local t, err = A.term(s, C.o) if not t then T.fail(err or "'" .. tostring(s) .. "' ist keine Zahl") end return t end
  local function val(t) if t == "inf" then return huge elseif t == "-inf" then return -huge end return E.value(t, {}) end

  ----------------------------------------------------------------------
  -- Folgen: "a_n=(2n+1)/(n+3)", "(1+1/n)^n" oder rekursiv "a_1=1; a_{n+1}=(a_n+2/a_n)/2"
  ----------------------------------------------------------------------
  function T.sequence(C, s)
    s = K.trim(K.stripbraces(K.trim(s)))
    local q = { name = "a" }
    local L = K.splittop(s, ";")
    if #L == 2 then
      local n0, i, v = L[1]:match("^%s*(%a)_?{?(%d+)}?%s*=%s*(.+)$")
      local rule = L[2]:match("^%s*%a_?{?%s*n%+1%s*}?%s*=%s*(.+)$")
      if not (n0 and rule) then T.fail("Rekursion so schreiben: a_1=1; a_{n+1}=(a_n+2/a_n)/2") end
      q.name, q.first = n0, tonumber(i)
      q.t0 = term(C, v)
      rule = rule:gsub(n0 .. "_{?n}?", "(" .. n0 .. ")")
      q.rule = A.read(rule, setmetatable({ var = n0 }, { __index = C.o }))
      if not q.rule then T.fail("Rekursionsvorschrift nicht lesbar") end
      q.cache = { [q.first] = val(q.t0) }
      function q.at(n) for i2 = q.first + 1, n do if not q.cache[i2] then q.cache[i2] = q.rule(q.cache[i2 - 1]) end end return q.cache[n] or 0 / 0 end
      q.tex = T.small(A.nametex(n0) .. "_{" .. i .. "}=" .. A.short(q.t0, C.o)) .. ",\\;" .. n0 .. "_{n+1}=" .. q.rule:tex(C.o):gsub("%f[%a\\]" .. n0 .. "%f[%A]", n0 .. "_{n}")
      return q
    end
    local n0, rest = s:match("^(%a)_?{?n}?%s*=%s*(.+)$")
    if n0 then q.name, s = n0, rest end
    local f, err = A.read(s, setmetatable({ var = "n" }, { __index = C.o }))
    q.f, q.src, q.first = f, s, 1
    local bodytex
    if f then function q.at(n) return f(n) end bodytex = f:tex(C.o)
    else                                         -- (-1)^n: nur fuer natuerliche n
      local tree = T.Reader.read(s, E.readoptions(C.o))
      local code = tree and load("local n = ... return " .. A.lua(tree, { values = C.o.values }), "Folge", "t", setmetatable({}, { __index = A.env }))
      if not code then T.fail(err) end
      function q.at(n) local ok, y = pcall(code, n) return ok and type(y) == "number" and y or 0 / 0 end
      bodytex = H.inputtex(s, C.o) or s
    end
    for i = 0, 50 do if i >= 1 and q.at(i) == q.at(i) then q.first = i break end end
    q.body = bodytex
    q.tex = q.name .. "_n=" .. bodytex
    return q
  end
  function T.sequencelimit(C, q)
    if q.limit then return q.limit end
    local r
    if not q.rule then
      local ok, h = pcall(H.sequence, q.src, "n", C.o)
      if ok and h then local ok2, l = pcall(H.limit, h) r = ok2 and l or nil q.cluster = h end
      if q.f and (not r or r.kind == "open") then
        local ok3, l = pcall(Cal.limit, q.f.t, "n", "inf", nil, C.o)
        if ok3 and l and l.kind ~= "open" then r = l end
      end
      if r and r.kind == "finite" then r.x = val(r.t) end
    else
      local a = q.at(q.first + 3000)
      if a == a and abs(a) < 1e8 and abs(a - q.at(q.first + 2999)) < 1e-9 * max(1, abs(a)) then
        r = { kind = "finite", x = a }
        for _, p in ipairs(S.common(q.rule, A.read(q.name, { var = q.name }))) do if abs(p.x - a) < 1e-6 * max(1, abs(a)) then r.t, r.x = p.t, p.x end end
      elseif a == a and abs(a) >= 1e8 then r = { kind = a > 0 and "inf" or "-inf" } end
    end
    q.limit = r or { kind = "open" }
    return q.limit
  end
  -- kleinstes N mit |a_n-g|<eps fuer alle n >= N (bis 1e6 gesucht)
  function T.epsilonindex(q, g, eps)
    local top = q.first + 10
    local function bad(n) local a = q.at(n) return not (abs(a - g) < eps - 1e-15 * max(1, abs(g))) end
    while top < 1e7 do
      local ok = true
      for n = top, top + 30 do if bad(n) then ok = false break end end
      if ok and not (bad(2 * top) or bad(3 * top + 1)) then break end
      top = top * 2
    end
    if top >= 1e7 then return nil end
    local lo = max(q.first, floor(top / 2) - 30)
    for n = top, q.first, -1 do if bad(n) then return n + 1 end if n < lo - 5e5 then return nil end end
    return q.first
  end
  local function indices(C, m, q, default)
    if type(m.n) == "string" then
      local a, b = m.n:match("^(%-?%d+):(%-?%d+)$")
      if a then local L = {} for i = tonumber(a), tonumber(b) do L[#L + 1] = i end return L end
      if tonumber(m.n) then local L = {} for i = q.first, tonumber(m.n) do L[#L + 1] = i end return L end
      local L = T.numbers(C, m.n) for i, v in ipairs(L) do L[i] = floor(v + 0.5) end return L
    end
    local L = {} for i = q.first, q.first + default - 1 do L[#L + 1] = i end return L
  end
  T.known.Sequence = "n;limit;epsilon;connect;label;bounds"
  function T.cmd.Sequence(F, m, args)
    local C = F.C
    local q = T.sequence(C, args[1])
    local N = indices(C, m, q, 15)
    local eps = m.epsilon and T.num(C, m.epsilon)
    local r = (eps or m.limit) and T.sequencelimit(C, q)
    local g = r and r.kind == "finite" and r.x
    local y1, y2 = min(0, g or 0), max(0, g or 0)
    for _, n in ipairs(N) do local y = q.at(n) if y == y and abs(y) < huge then y1, y2 = min(y1, y), max(y2, y) end end
    if eps and g then y1, y2 = min(y1, g - eps), max(y2, g + eps) end
    F:scene().var = F:scene().var or "n"
    if F:scene().m.ylabel == nil then F:scene().m.ylabel = "$" .. q.name .. "_n$" end
    F:see(min(0, N[1]) - 0.5, N[#N] + 0.8, y1 - 0.08 * (y2 - y1) - 0.02, y2 + 0.12 * (y2 - y1) + 0.02)
    return function()
      local x1, x2 = F:window()
      if eps and g then
        F:area("ana epsilon", { { x1, g - eps }, { x2, g - eps }, { x2, g + eps }, { x1, g + eps } })
      end
      if g then
        F:line("ana limit line", { x1, g }, { x2, g })
        if m.label ~= "none" then
          F:label { text = T.math("g=" .. (T.brief(C, r))), name = "g", x = x2, y = g, side = "right", style = "ana point label", free = true }
          if eps then
            F:label { text = T.math("g+\\varepsilon"), name = "g+", x = x2, y = g + eps, side = "above left", style = "ana point label", free = true }
            F:label { text = T.math("g-\\varepsilon"), name = "g-", x = x2, y = g - eps, side = "below left", style = "ana point label", free = true }
          end
        end
      end
      if T.flag(m.connect) then
        local P = {}
        for _, n in ipairs(N) do local y = q.at(n) if y == y then P[#P + 1] = { n, y } end end
        if #P > 1 then F:line("ana connect", table.unpack(P)) end
      end
      for _, b in ipairs(T.numbers(C, m.bounds)) do F:line("ana asymptote", { x1, b }, { x2, b }) end
      F:next()
      for _, n in ipairs(N) do
        local y = q.at(n)
        if y == y then F:point(n, y, F:opt(eps and g and abs(y - g) >= eps and "ana outside term" or "ana term", F.rest)) end
      end
      if eps and g then
        local n0 = T.epsilonindex(q, g, eps)
        if n0 and n0 > N[1] and n0 <= N[#N] then
          F:next()
          local _, _, w1, w2 = F:window()
          F:line("ana guide", { n0 - 0.5, w1 }, { n0 - 0.5, w2 })
          if m.label ~= "none" then F:label { text = T.math("n\\geq " .. n0), name = "N", x = n0 - 0.5, y = w2, side = "below right", style = "ana point label" } end
        end
      end
    end
  end
  T.known.SequenceLine = "n;limit;epsilon;label"
  function T.cmd.SequenceLine(F, m, args)
    local C = F.C
    local q = T.sequence(C, args[1])
    local N = indices(C, m, q, 12)
    local eps = m.epsilon and T.num(C, m.epsilon)
    local r = (eps or m.limit) and T.sequencelimit(C, q)
    local g = r and r.kind == "finite" and r.x
    local a, b = huge, -huge
    for _, n in ipairs(N) do local y = q.at(n) if y == y then a, b = min(a, y), max(b, y) end end
    if g then a, b = min(a, g - (eps or 0)), max(b, g + (eps or 0)) end
    local w = max(b - a, 1e-6)
    local s = F:scene().m
    if s.ylabel == nil then s.ylabel = "none" end
    if s.xlabel == nil then s.xlabel = "none" end
    if s.height == nil then s.height = "1.6" end
    if s.axes == nil then s.axes = "none" end
    F:see(a - 0.08 * w, b + 0.1 * w, -1, 1)
    return function()
      local x1, x2 = F:window()
      local sz = F:size()
      if eps and g then F:area("ana epsilon", { { g - eps, -0.3 }, { g + eps, -0.3 }, { g + eps, 0.3 }, { g - eps, 0.3 } }) end
      F:line("tkzfn axis", { x1, 0 }, { x2, 0 })
      local st = T.nice(x2 - x1, 8)
      for j = ceil(x1 / st), floor((x2 - 0.02 * w) / st) do
        F:line("ana guide, solid", { j * st, -0.12 }, { j * st, 0.12 })
        F:label { text = T.math(T.fixed(C, j * st, 4)), name = "x" .. j, x = j * st, y = -0.15, side = "below", fixed = true, gap = 0.08, style = "ana tick label" }
      end
      F:next()
      if g then
        F:line("ana limit line", { g, -0.35 }, { g, 0.35 })
        if m.label ~= "none" then F:label { text = "$g$", name = "g", x = g, y = 0.35, side = "above", gap = 0.05, style = "ana point label" } end
      end
      local last = -huge
      for i, n in ipairs(N) do
        local y = q.at(n)
        if y == y then
          F:point(y, 0, eps and g and abs(y - g) >= eps and "ana outside term" or "ana term")
          local lim = type(m.label) == "string" and tonumber(m.label) or 3
          if m.label ~= "none" and i <= lim then F:label { text = T.math(q.name .. "_{" .. n .. "}"), name = q.name .. n, x = y, y = 0, side = "above", gap = 0.1, style = "ana point label" } end
        end
      end
    end
  end

  ----------------------------------------------------------------------
  -- Grenzwert einer Funktion: epsilon-Streifen und groesstes delta
  ----------------------------------------------------------------------
  function T.delta(f, x0, y0, eps)
    local function bad(d) for _, s in ipairs { -1, 1 } do local y = f(x0 + s * d) if not (abs(y - y0) < eps) then return true end end end
    local hi
    for i = 1, 4000 do local d = i * 1e-3 * (i < 2000 and 1 or i / 200) if bad(d) then hi = d break end end
    if not hi then return nil end
    local lo = 0
    for i = 1, 4000 do local d = i * 1e-3 * (i < 2000 and 1 or i / 200) if d >= hi then break end lo = d end
    for _ = 1, 50 do local d = (lo + hi) / 2 if bad(d) then hi = d else lo = d end end
    return lo
  end
  T.known.Limit = "epsilon;delta;label;side"
  function T.cmd.Limit(F, m, args)
    local C = F.C
    local f = F:read(args[1])
    local a = term(C, args[2])
    F:fit(f)
    if a == "inf" or a == "-inf" then
      local r = S.limit(f, a, nil, C.o)
      if r.kind ~= "finite" then T.fail("kein endlicher Grenzwert") end
      local eps = T.num(C, m.epsilon) or 0.5
      local s = a == "inf" and 1 or -1
      F:see(min(0, s * 8), max(0, s * 8))
      return function()
        local x1, x2 = F:window()
        F:area("ana epsilon", { { x1, r.x - eps }, { x2, r.x - eps }, { x2, r.x + eps }, { x1, r.x + eps } })
        F:line("ana limit line", { x1, r.x }, { x2, r.x })
        F:graph(f)
        -- letzte Stelle, an der der Streifen verlassen wird
        local x0
        local far = s > 0 and x2 or x1
        for i = 0, 2000 do local x = far - s * i * (x2 - x1) / 2000 if not (abs(f(x) - r.x) < eps) then x0 = x break end end
        if x0 then
          F:next()
          local _, _, y1, y2 = F:window()
          F:line("ana guide", { x0, y1 }, { x0, y2 })
          if m.label ~= "none" then F:label { text = "$x_0$", name = "x0", x = x0, y = 0, side = "below right", style = "ana point label" } end
        end
        if m.label ~= "none" then F:label { text = T.math("g=" .. (T.brief(C, r))), name = "g", x = far, y = r.x, side = "above", style = "ana point label", free = true } end
      end
    end
    local x0 = val(a)
    local r = S.limit(f, { t = a, x = x0 }, "+", C.o)
    local l = S.limit(f, { t = a, x = x0 }, "-", C.o)
    local y0 = r.kind == "finite" and r.x or l.kind == "finite" and l.x or f(x0)
    if not y0 or y0 ~= y0 then T.fail("kein endlicher Grenzwert") end
    local eps = T.num(C, m.epsilon) or 0.5
    local agree = l.kind == "finite" and r.kind == "finite" and abs(l.x - r.x) < 1e-9
    local d = m.delta and m.delta ~= true and m.delta ~= "none" and T.num(C, m.delta) or agree and T.delta(f, x0, y0, eps) or nil
    F:see(min(0, x0 - 1), max(0, x0 + 1), min(0, y0 - 1.6 * eps), y0 + 1.6 * eps)
    return function()
      local x1, x2, y1, y2 = F:window()
      F:area("ana epsilon", { { x1, y0 - eps }, { x2, y0 - eps }, { x2, y0 + eps }, { x1, y0 + eps } })
      if d and m.delta ~= "none" then F:next() F:area("ana delta", { { x0 - d, y1 }, { x0 + d, y1 }, { x0 + d, y2 }, { x0 - d, y2 } }) end
      F:line("ana guide", { x0, 0 }, { x0, y0 }, { 0, y0 })
      F:graph(f)
      T.dots(F, f)
      if f(x0) == f(x0) and agree then F:point(x0, y0) end
      if m.label ~= "none" then
        local xa = x1 < 0 and x2 > 0 and 0 or x1
        for _, q in ipairs { { y0, "g" }, { y0 + eps, "g+\\varepsilon" }, { y0 - eps, "g-\\varepsilon" } } do
          F:label { text = T.math(q[2]), name = q[2]:gsub("\\varepsilon", ""), x = x1, y = q[1], side = "right", gap = 0.05, style = "ana point label", free = true }
        end
        if d and m.delta ~= "none" then F:label { text = "$2\\delta$", name = "delta", x = x0, y = y1, side = "above", gap = 0.05, style = "ana point label", free = true } end
      end
    end
  end
  T.textknown.LimitTable = "side;steps;limit"
  function T.texts.LimitTable(C, m, args)
    local seq
    local a = term(C, args[2])
    local X, head = {}, nil
    local n = tonumber(m.steps) or 4
    local f
    if args[1]:find("_") then seq = T.sequence(C, args[1]) else f = T.read(C, args[1]) end
    if seq then for i = 1, n + 1 do X[i] = 10 ^ (i - 1) * (i == 1 and seq.first or 1) end
    elseif a == "inf" or a == "-inf" then for i = 1, n do X[i] = (a == "inf" and 1 or -1) * 10 ^ i end
    else
      local x0 = val(a)
      local side = m.side or "both"
      if side ~= "right" then for i = 1, n do X[#X + 1] = x0 - 10 ^ -i end end
      if side == "both" then X[#X + 1] = false end
      if side ~= "left" then for i = side == "right" and 1 or n, side == "right" and n or 1, side == "right" and 1 or -1 do X[#X + 1] = x0 + 10 ^ -i end end
    end
    local r1, r2 = { T.math(seq and "n" or T.var(f)) }, { T.math(seq and seq.name .. "_n" or f:label()) }
    for _, x in ipairs(X) do
      if x == false then r1[#r1 + 1] = T.math("\\to " .. A.short(a, C.o)) r2[#r2 + 1] = m.limit and T.math("\\to " .. T.gap(C, T.limitvalue(C, S.limit(f, { t = a, x = val(a) }, "+", C.o)))) or ""
      else
        r1[#r1 + 1] = T.math(T.fixed(C, x, 8))
        local y = seq and seq.at(x) or f and f(x)
        r2[#r2 + 1] = T.math(y == y and T.gap(C, T.fixed(C, y, C.digits or 5)) or "-")
      end
    end
    if m.limit and (seq or a == "inf" or a == "-inf") then
      r1[#r1 + 1] = T.math("\\to " .. (a == "-inf" and "-" or "") .. "\\infty")
      r2[#r2 + 1] = T.math("\\to " .. T.gap(C, T.limitvalue(C, seq and T.sequencelimit(C, seq) or S.limit(f, a, nil, C.o))))
    end
    return "\\begin{tabular}{c|" .. ("c"):rep(#r1 - 1) .. "}" .. table.concat(r1, "&") .. "\\\\\\hline\\rule{0pt}{2.6ex}" .. table.concat(r2, "&") .. "\\end{tabular}"
  end
  T.known.Squeeze = ""
  function T.cmd.Squeeze(F, m, args)
    local C = F.C
    local g, f, h = F:read(args[1]), F:read(args[2]), F:read(args[3])
    local a = term(C, args[4])
    local x0 = a == "inf" and 10 or a == "-inf" and -10 or val(a)
    F:fit(g) F:fit(h)
    F:see(min(0, x0) - 0.3, max(0, x0) + 0.3)
    return function()
      F:curve(g, { style = "ana curve, ana series 2", label = T.curvename(C, g), name = "g", labelstyle = "ana label, ana series label 2" })
      F:curve(h, { style = "ana curve, ana series 3", label = T.curvename(C, h), name = "h", labelstyle = "ana label, ana series label 3" })
      F:next()
      F:curve(f, { style = F:opt("ana curve", F.rest), samples = 1000, label = T.curvename(C, f), name = "f", labelstyle = "ana label, ana series label 1" })
      if E.is(a) then
        local r = S.limit(g, { t = a, x = x0 }, "+", C.o)
        if r.kind == "finite" then F:point(x0, r.x, f(x0) == f(x0) and "ana point" or "ana open point") end
      end
    end
  end
  -- Intervallschachtelung: \anaNestedIntervals{x^2-2}{1:2} halbiert, {a_n; b_n}{1:6} nimmt die Terme
  T.known.NestedIntervals = "n;label;value"
  function T.cmd.NestedIntervals(F, m, args)
    local C = F.C
    local n = tonumber(m.n) or 6
    local L = {}
    local pair = K.splittop(args[1], ";")
    local value
    if #pair == 2 then
      local p, q = T.sequence(C, pair[1]), T.sequence(C, pair[2])
      for _, i in ipairs(indices(C, { n = args[2] ~= "" and args[2] or nil }, p, n)) do L[#L + 1] = { p.at(i), q.at(i), i } end
    else
      local f = F:read(args[1])
      local s, t = args[2]:match("^(.-):(.*)$")
      if not s then T.fail("zweites Argument a:b") end
      local a, b = val(term(C, s)), val(term(C, t))
      if f(a) * f(b) > 0 then T.fail("f(a) und f(b) haben gleiche Vorzeichen") end
      L[1] = { a, b, 0 }
      for i = 1, n do
        local c = (a + b) / 2
        if f(a) * f(c) <= 0 then b = c else a = c end
        L[#L + 1] = { a, b, i }
      end
      value = S.zeros(f, { from = L[1][1], to = L[1][2] })[1]
    end
    local lo, hi = L[1][1], L[1][2]
    for _, v in ipairs(L) do lo, hi = min(lo, v[1]), max(hi, v[2]) end
    local w = hi - lo
    local s = F:scene().m
    for k, v in pairs { ylabel = "none", xlabel = "none", axes = "none" } do if s[k] == nil then s[k] = v end end
    if s.height == nil then s.height = tostring(0.45 * (#L + 1.6)) end
    F:see(lo - 0.12 * w, hi + 0.1 * w, -#L - 0.4, 1.2)
    return function()
      local x1, x2, y1 = F:window()
      F:line("tkzfn axis", { x1, 0 }, { x2, 0 })
      local st = T.nice(w, 6)
      for j = ceil(x1 / st), floor((x2 - 0.03 * w) / st) do
        F:line("ana guide, solid", { j * st, -0.12 }, { j * st, 0.12 })
        F:label { text = T.math(T.fixed(C, j * st, 4)), name = "x" .. j, x = j * st, y = 0.12, side = "above", fixed = true, gap = 0.05, style = "ana tick label" }
      end
      for i, v in ipairs(L) do
        F:next()
        F:line(F:opt("ana interval", F.rest), { v[1], -i }, { v[2], -i })
        if m.label ~= "none" then F:label { text = T.math("I_{" .. v[3] .. "}"), name = "I" .. v[3], x = lo, y = -i, side = "left", gap = 0.15, fixed = true, style = "ana point label", free = true } end
      end
      if value and T.flag(m.value, true) then F:line("ana limit line", { value.x, y1 }, { value.x, 0 }) end
    end
  end

  ----------------------------------------------------------------------
  -- Rechenwege
  ----------------------------------------------------------------------
  local function arrow(a, side) return a == "inf" and "\\infty" or a == "-inf" and "-\\infty" or nil end
  local function parsepoint(C, rest)
    local p, side = K.trim(rest):match("^(.-)%s*([%+%-]?)$")
    if p == "" or p == nil then p, side = K.trim(rest), "" end
    if p:match("[%*/%^%(]$") then p, side = K.trim(rest), "" end
    local a = term(C, p)
    return a, side ~= "" and side or nil
  end
  -- x^k-Form: c x^{j-k} als Bruch
  local function reduced(C, P, n, k, x)
    local r = {}
    for j = n, 0, -1 do
      local c = P[j]
      if c and not c:iszero() then
        local e = k - j
        local s
        if e <= 0 then s = A.short(c * E.var(x) ^ E.new(-e), C.o)
        else
          local cs = A.short(c, C.o)
          s = (cs:sub(1, 1) == "-" and "-" or "") .. "\\frac{" .. cs:gsub("^%-", "") .. "}{" .. A.nametex(x) .. (e > 1 and "^{" .. e .. "}" or "") .. "}"
        end
        r[#r + 1] = #r > 0 and signed(s) or s
      end
    end
    return table.concat(r)
  end
  -- Grenzwert eines Terms mit Begruendung; lim: Text "\lim_{..}", lhs: linke Seite
  local function limitsteps(C, w, t, x, a, side, lhs, lim, tree, hospital)
    local function s(q) return A.short(q, C.o) end
    local r = Cal.limit(t, x, a, side, C.o) or { kind = "open" }
    if r.kind == "finite" and r.t then r.x = E.value(r.t, {}) end
    local value = function() return T.gap(C, T.limitvalue(C, r)) end
    local function par(q) return T.issum(q) and "\\left(" .. q .. "\\right)" or q end
    local term0 = tree and select(2, pcall(Cal.inputtex, T.Reader.lua(tree), C.o)) or s(t)
    -- Zaehler und Nenner der Eingabe
    local num, den
    if tree and tree.op == "div" then num, den = E.parse(T.Reader.lua(tree.a), C.o), E.parse(T.Reader.lua(tree.b), C.o) end
    local P, Q = num and E.poly(num, x), den and E.poly(den, x)
    local _, n = P and E.poly(num, x) local _, k = Q and E.poly(den, x)
    if P then n = select(2, E.poly(num, x)) k = Q and select(2, E.poly(den, x)) end
    if arrow(a) and P and Q and k and k > 0 and not hospital then
      w.text("Zähler und Nenner durch $" .. A.nametex(x) .. (k > 1 and "^{" .. k .. "}" or "") .. "$ teilen:", "Divide numerator and denominator by $" .. A.nametex(x) .. (k > 1 and "^{" .. k .. "}" or "") .. "$:")
      w.chain(lhs, { "=" .. lim .. term0, "=" .. lim .. "\\frac{" .. reduced(C, P, n, k, x) .. "}{" .. reduced(C, Q, k, k, x) .. "}", "=" .. T.limitvalue(C, r) })
      return r
    end
    if not arrow(a) and not hospital then
      local direct = E.subst
      local ok, v = pcall(E.subst, t, { [x] = a })
      local nv = num and select(2, pcall(E.subst, num, { [x] = a }))
      local dv = den and select(2, pcall(E.subst, den, { [x] = a }))
      local numeric = E.value(t, { [x] = val(a) })
      if E.is(nv) and E.is(dv) and nv:iszero() and dv:iszero() and P and Q then
        w.text("Einsetzen ergibt $\\frac{0}{0}$. Faktorisieren und kürzen:", "Substitution gives $\\frac{0}{0}$. Factor and cancel:")
        local L = { "=" .. lim .. term0, "=" .. lim .. "\\frac{" .. E.factortex(num, C.o) .. "}{" .. E.factortex(den, C.o) .. "}" }
        L[3] = "=" .. lim .. par(s(t))
        L[4] = "=" .. T.limitvalue(C, r)
        w.chain(lhs, L)
        return r
      elseif ok and E.is(v) and r.kind == "finite" and numeric == numeric and not (E.is(dv) and dv:iszero()) then
        w.text("Der Term ist an dieser Stelle stetig, also darf eingesetzt werden:", "The term is continuous there, so the value can be inserted:")
        w.chain(lhs, { "=" .. lim .. par(term0), "=" .. T.limitvalue(C, r) })
        return r
      end
    end
    -- l'Hospital
    local u, v = num, den
    local first = tree
    if not u and tree and tree.op == "mul" then
      local p, q = E.parse(T.Reader.lua(tree.a), C.o), E.parse(T.Reader.lua(tree.b), C.o)
      local lp, lq = Cal.limit(p, x, a, side, C.o), Cal.limit(q, x, a, side, C.o)
      if lp and lq then
        local function big(z) return z.kind == "inf" or z.kind == "-inf" end
        local function small(z) return z.kind == "finite" and z.t and z.t:iszero() end
        if small(lp) and big(lq) then
          if E.text(q):find("ln") then u, v = q, one / p else u, v = p, one / q end
          if E.text(q):find("exp") and not E.text(q):find("ln") then u, v = p, one / q end
        elseif small(lq) and big(lp) then
          if E.text(p):find("ln") or E.text(q):find("exp") then u, v = p, one / q else u, v = q, one / p end
        end
        if u then w.text("Als Quotient schreiben:", "Write as a quotient:") w.math(lim .. par(term0) .. "=" .. lim .. "\\frac{" .. s(u) .. "}{" .. s(v) .. "}") end
      end
    end
    if u and v then
      local L = {}
      local any
      for i = 1, 4 do
        local lu, lv = Cal.limit(u, x, a, side, C.o), Cal.limit(v, x, a, side, C.o)
        if not (lu and lv) then break end
        local function big(z) return z.kind == "inf" or z.kind == "-inf" end
        local function small(z) return z.kind == "finite" and z.t and z.t:iszero() end
        local form = small(lu) and small(lv) and "\\frac{0}{0}" or big(lu) and big(lv) and "\\frac{\\infty}{\\infty}"
        if not form then break end
        if any then w.next() end
        any = true
        w.text("Zähler und Nenner gehen " .. (small(lu) and "beide" or "dem Betrag nach beide") .. " gegen $" .. (small(lu) and "0" or "\\infty") .. "$, also l'Hospital:", "Numerator and denominator both tend to " .. (small(lu) and "$0$" or "infinity in absolute value") .. ", so use l'Hospital's rule:")
        local du, dv = Cal.diff(u, x, 1), Cal.diff(v, x, 1)
        w.math(lim .. "\\frac{" .. s(u) .. "}{" .. s(v) .. "}=" .. lim .. "\\frac{" .. s(du) .. "}{" .. s(dv) .. "}" .. (s(du / dv) ~= "\\frac{" .. s(du) .. "}{" .. s(dv) .. "}" and "=" .. lim .. par(s(du / dv)) or ""))
        local q = du / dv
        local function parts(z) local T0 = T.Reader.parse(E.text(z), E.readoptions(C.o)) if T0.op == "div" then return E.parse(T.Reader.lua(T0.a), C.o), E.parse(T.Reader.lua(T0.b), C.o) end end
        u, v = parts(q)
        if not u then break end
      end
      if any then w.math(lhs .. "=" .. value()) w.text("Die Regel darf benutzt werden, weil der Grenzwert der Ableitungen existiert.", "The rule may be used because the limit of the derivatives exists.") return r end
    end
    w.math(lhs .. "=" .. lim .. par(term0) .. "=" .. value())
    return r
  end
  T.stepnames["hospital"] = "hospital"
  local function functionlimit(hospital)
    return function(C, w, f, rest)
      local a, side = parsepoint(C, rest == "" and "inf" or rest)
      if not side and not arrow(a) then        -- f gibt es nur auf einer Seite
        local u = val(a)
        local function there(h) local y = f(u + h) return y == y end
        if not there(-1e-5) and there(1e-5) then side = "+" elseif there(-1e-5) and not there(1e-5) then side = "-" end
      end
      local x = T.var(f)
      local lim = "\\lim_{" .. x .. "\\to " .. (arrow(a) or A.short(a, C.o)) .. (side or "") .. "}"
      if f.piecewise and not arrow(a) then return T.stepkinds.continuity(C, w, f, rest) end
      return limitsteps(C, w, f.t, f.var, a, side, lim .. f:label(), lim, f.pieces[1].tree, hospital)
    end
  end
  T.stepkinds.limit = functionlimit(false)
  T.stepkinds.hospital = functionlimit(true)
  function T.stepkinds.continuity(C, w, f, rest)
    local a = term(C, rest)
    local x0 = val(a)
    local x, as = T.var(f), A.short(a, C.o)
    local p = { t = a, x = x0 }
    local y = f(x0) == f(x0) and f:at(a) or nil
    local R0 = {}
    local L = {}
    for i, side in ipairs { "-", "+" } do
      local r = S.limit(f, p, side, C.o)
      R0[i] = r
      local q = f:piece(x0 + (side == "-" and -1e-7 or 1e-7))
      if q then L[#L + 1] = "\\lim_{" .. x .. "\\to " .. as .. side .. "}" .. f:label() .. "&=" .. (f.piecewise and "\\lim_{" .. x .. "\\to " .. as .. side .. "}" .. (T.issum(A.short(q.t, C.o)) and "\\left(" .. A.short(q.t, C.o) .. "\\right)" or A.short(q.t, C.o)) .. "=" or "") .. T.gap(C, T.limitvalue(C, r)) end
    end
    L[#L + 1] = f:label(as) .. (y and "&=" .. T.gap(C, A.short(y, C.o)) or "&\\;\\text{" .. T.say(C, "ist nicht definiert", "is undefined") .. "}")
    w.math("\\begin{aligned}" .. table.concat(L, "\\\\") .. "\\end{aligned}")
    w.next()
    local l, r = R0[1], R0[2]
    local both = l.kind == "finite" and r.kind == "finite" and abs(l.x - r.x) < 1e-9 * max(1, abs(l.x))
    local sy = f:symbol()
    if both and y and abs(f(x0) - l.x) < 1e-9 * max(1, abs(l.x)) then w.text("Grenzwerte und Funktionswert stimmen überein, $" .. sy .. "$ ist an der Stelle $" .. as .. "$ stetig.", "Limits and value agree, $" .. sy .. "$ is continuous at $" .. as .. "$.")
    elseif both and y then w.text("Der Grenzwert existiert, ist aber nicht der Funktionswert: $" .. sy .. "$ ist an der Stelle $" .. as .. "$ unstetig.", "The limit exists but differs from the value: $" .. sy .. "$ is not continuous at $" .. as .. "$.")
    elseif both then w.text("$" .. sy .. "$ ist an der Stelle $" .. as .. "$ nicht definiert, lässt sich dort aber durch $" .. f:label(as) .. "=" .. T.limitvalue(C, l) .. "$ stetig fortsetzen.", "$" .. sy .. "$ is undefined at $" .. as .. "$, but can be extended continuously by $" .. f:label(as) .. "=" .. T.limitvalue(C, l) .. "$.")
    else w.text("Ein gemeinsamer endlicher Grenzwert existiert nicht, $" .. sy .. "$ ist an der Stelle $" .. as .. "$ " .. (y and "unstetig." or "nicht stetig fortsetzbar."), "There is no common finite limit, $" .. sy .. "$ " .. (y and "is not continuous at $" .. as .. "$." or "cannot be extended continuously to $" .. as .. "$.")) end
  end
  T.stepnames["extension"] = "continuity"
  -- epsilon-delta fuer lineare und quadratische Funktionen
  T.stepnames["epsilon delta"] = "epsilondelta"
  function T.stepkinds.epsilondelta(C, w, f, rest)
    local a = term(C, rest)
    local P, n = E.poly(f.t or zero, f.var)
    if not P or n < 1 or n > 2 then T.fail("epsilon delta rechnet lineare und quadratische Funktionen") end
    local function s(t) return A.short(t, C.o) end
    local x, as = T.var(f), s(a)
    local fa = f:at(a)
    local xa = x .. (a:iszero() and "" or signed(s(-a)))
    w.text("Zu jedem $\\varepsilon>0$ ist ein $\\delta>0$ gesucht, so dass aus $|" .. xa .. "|<\\delta$ stets $|" .. f:label() .. "-" .. sum(s(fa)) .. "|<\\varepsilon$ folgt.", "For every $\\varepsilon>0$ a $\\delta>0$ is needed such that $|" .. xa .. "|<\\delta$ implies $|" .. f:label() .. "-" .. sum(s(fa)) .. "|<\\varepsilon$.")
    w.next()
    local d = f.t - fa
    if n == 1 then
      local k = P[1] if val(k) < 0 then k = -k end
      w.math("|" .. s(d) .. "|=" .. (k == one and "" or s(k) .. "\\cdot") .. "|" .. xa .. "|<\\varepsilon\\;\\Leftrightarrow\\;|" .. xa .. "|<" .. (k == one and "\\varepsilon" or "\\frac{\\varepsilon}{" .. s(k) .. "}"))
      w.math("\\delta=" .. T.gap(C, k == one and "\\varepsilon" or "\\frac{\\varepsilon}{" .. s(k) .. "}"))
      return
    end
    local q = d / (E.var(f.var) - a)               -- linearer Faktor
    local A1 = val(P[2])
    local m0 = 2 * val(a) * A1 + val(P[1] or zero)   -- |q(x)| <= |m0| + |A| fuer |x-a|<1
    local M = abs(m0) + abs(A1)
    local Ms = A.short(A.term(T.tidy(M)), C.o)
    w.math("|" .. f:label() .. "-" .. sum(s(fa)) .. "|=|" .. sum(s(q)) .. "|\\cdot|" .. xa .. "|")
    w.text("Für $|" .. xa .. "|<1$ ist $|" .. s(q) .. "|<" .. Ms .. "$, also", "For $|" .. xa .. "|<1$ we have $|" .. s(q) .. "|<" .. Ms .. "$, hence")
    w.math("|" .. f:label() .. "-" .. sum(s(fa)) .. "|<" .. Ms .. "\\cdot|" .. xa .. "|<\\varepsilon\\quad\\Leftarrow\\quad|" .. xa .. "|<\\frac{\\varepsilon}{" .. Ms .. "}")
    w.math("\\delta=" .. T.gap(C, "\\min\\left\\{1;\\,\\frac{\\varepsilon}{" .. Ms .. "}\\right\\}"))
  end

  -- Folgen
  for _, k in ipairs { "sequence", "epsilon", "monotone", "recursion" } do T.stepkinds[k .. "!"] = true end
  T.stepnames["sequence limit"] = "sequence"
  function T.stepkinds.sequence(C, w, arg)
    local q = T.sequence(C, arg)
    if q.rule then return T.stepkinds.recursion(C, w, arg) end
    local r = T.sequencelimit(C, q)
    local lim = "\\lim_{n\\to\\infty}"
    if r.kind == "none" and q.cluster and q.cluster.parts then
      w.math(q.tex)
      w.text("Die Folge hat mehrere Häufungswerte und deshalb keinen Grenzwert:", "The sequence has several cluster points and therefore no limit:")
      w.math(T.gap(C, H.settex(q.cluster, C.o)))
      return
    end
    if not q.f then w.math(lim .. "\\left(" .. q.body .. "\\right)" .. (r.kind == "none" and "\\;" or "=") .. T.gap(C, T.limitvalue(C, r))) return end
    limitsteps(C, w, q.f.t, "n", "inf", nil, lim .. q.name .. "_n", lim, q.f.pieces[1].tree)
  end
  function T.stepkinds.epsilon(C, w, arg, rest)
    local q = T.sequence(C, arg)
    local r = T.sequencelimit(C, q)
    if r.kind ~= "finite" then T.fail("die Folge hat keinen endlichen Grenzwert") end
    local function s(t) return A.short(t, C.o) end
    local gs = (T.exact(C, r))
    local symbolic = rest == "" or rest == "\\varepsilon"
    w.text("Vermuteter Grenzwert: $g=" .. gs .. "$", "Conjectured limit: $g=" .. gs .. "$")
    local an = q.name .. "_n"
    local d = q.f and r.t and q.f.t - r.t
    local h
    if d then
      local v = E.value(d, { n = 50 })
      h = v < 0 and -d or d
      for _, n in ipairs { 20, 51, 200, 1001 } do if E.value(h, { n = n }) < 0 then h = nil break end end
    end
    w.math("\\left|" .. an .. "-" .. sum(gs) .. "\\right|" .. (q.body and "=\\left|" .. q.body .. "-" .. sum(gs) .. "\\right|" or "") .. (h and "=" .. s(h) or ""))
    w.next()
    local eps = symbolic and "\\varepsilon" or nil
    local e = not symbolic and term(C, rest)
    eps = eps or T.fixed(C, val(e), 8)
    -- c/(a n+b)^k < eps
    local done
    if h then
      local tr = T.Reader.parse(E.text(h), E.readoptions(C.o))
      if tr.op == "div" then
        local c, D = E.parse(T.Reader.lua(tr.a), C.o), E.parse(T.Reader.lua(tr.b), C.o)
        local P, k = E.poly(D, "n")
        if not E.has(c, "n") and P and k == 1 then
          w.math(s(h) .. "<" .. eps .. "\\;\\Leftrightarrow\\;" .. s(D) .. ">\\frac{" .. s(c) .. "}{" .. eps .. "}\\;\\Leftrightarrow\\;n>" .. (function()
            if e then return s((c / e - (P[0] or zero)) / P[1]) end
            local z = "\\frac{" .. s(c) .. "}{" .. (P[1] == one and "" or s(P[1])) .. "\\varepsilon}"
            return z .. ((P[0] or zero):iszero() and "" or signed(s(-P[0] / P[1])))
          end)())
          done = true
        elseif not E.has(c, "n") and P and k > 1 and P[k] * E.var("n") ^ E.new(k) == D then
          w.math(s(h) .. "<" .. eps .. "\\;\\Leftrightarrow\\;n^{" .. k .. "}>\\frac{" .. s(c / P[k]) .. "}{" .. eps .. "}\\;\\Leftrightarrow\\;n>\\sqrt" .. (k > 2 and "[" .. k .. "]" or "") .. "{\\frac{" .. s(c / P[k]) .. "}{" .. eps .. "}}")
          done = true
        end
      end
    end
    if not symbolic then
      local n0 = T.epsilonindex(q, r.x, val(e))
      if n0 then w.text("Ab $n=" .. T.gap(C, tostring(n0)) .. "$ liegen alle Glieder in der $\\varepsilon$-Umgebung von $g$.", "From $n=" .. T.gap(C, tostring(n0)) .. "$ on, all terms lie in the $\\varepsilon$-neighbourhood of $g$.")
      else w.text("Ein solches $n$ wurde nicht gefunden.", "No such $n$ was found.") end
    elseif done then w.text("Zu jedem $\\varepsilon>0$ gibt es also ein solches $N$, die Folge konvergiert gegen $" .. gs .. "$.", "So for every $\\varepsilon>0$ there is such an $N$, the sequence converges to $" .. gs .. "$.")
    else T.fail("epsilon: fuer diese Folge eine Zahl angeben, etwa epsilon 0.01") end
  end
  T.stepnames["monotony of a sequence"] = "monotone"
  function T.stepkinds.monotone(C, w, arg)
    local q = T.sequence(C, arg)
    if not q.f then T.fail("monotone braucht eine Folge mit Term in n") end
    local function s(t) return A.short(t, C.o) end
    local n = E.var("n")
    local nx = E.subst(q.f.t, { n = n + one })
    local pos = true
    for i = q.first, q.first + 20 do pos = pos and q.at(i) > 0 end
    local a = q.name
    local d = nx - q.f.t
    local quot = pos and nx / q.f.t
    local usequot = pos and not E.poly(d, "n") and #s(quot) < #s(d)
    local sg
    local change
    for i = q.first, q.first + 400 do
      local v = q.at(i + 1) - q.at(i)
      local z = v > 1e-14 and 1 or v < -1e-14 and -1 or 0
      if z ~= 0 then if sg and sg ~= z then change = i end sg = z end
    end
    if usequot then w.chain("\\frac{" .. a .. "_{n+1}}{" .. a .. "_n}", { "=\\frac{" .. (T.insert(C, q.f, n + one, "n+1") or s(nx)) .. "}{" .. q.f:tex(C.o) .. "}", "=" .. s(quot) })
    else w.chain(a .. "_{n+1}-" .. a .. "_n", { "=" .. (T.insert(C, q.f, n + one, "n+1") or s(nx)) .. "-" .. sum(q.f:tex(C.o)), "=" .. s(d) }) end
    local rel = usequot and "1" or "0"
    if not change then
      w.text("Das ist für alle $n\\geq " .. q.first .. "$ " .. (sg > 0 and "größer" or "kleiner") .. " als $" .. rel .. "$, die Folge ist streng monoton " .. T.gap(C, sg > 0 and "wachsend" or "fallend") .. ".", "For all $n\\geq " .. q.first .. "$ this is " .. (sg > 0 and "greater" or "less") .. " than $" .. rel .. "$, the sequence is strictly " .. T.gap(C, sg > 0 and "increasing" or "decreasing") .. ".")
      local r = T.sequencelimit(C, q)
      if r.kind == "finite" then
        local lo, hi = q.at(q.first), r.x
        w.text("Sie ist beschränkt: $" .. (sg > 0 and A.short(q.f:at(E.new(q.first)), C.o) .. "\\leq " .. a .. "_n<" .. (T.exact(C, r)) or (T.exact(C, r)) .. "<" .. a .. "_n\\leq " .. A.short(q.f:at(E.new(q.first)), C.o)) .. "$. Nach dem Monotoniekriterium konvergiert sie.", "It is bounded: $" .. (sg > 0 and A.short(q.f:at(E.new(q.first)), C.o) .. "\\leq " .. a .. "_n<" .. (T.exact(C, r)) or (T.exact(C, r)) .. "<" .. a .. "_n\\leq " .. A.short(q.f:at(E.new(q.first)), C.o)) .. "$. By the monotone convergence theorem it converges.")
      end
    else
      local late = true
      w.text("Das Vorzeichen wechselt, die Folge ist nicht monoton" .. (change < q.first + 300 and change > q.first and ", sondern erst ab $n=" .. (change + 0) .. "$" or "") .. ".", "The sign changes, the sequence is not monotone" .. (change < q.first + 300 and change > q.first and ", but only from $n=" .. (change + 0) .. "$ on" or "") .. ".")
    end
  end
  function T.stepkinds.recursion(C, w, arg, rest)
    local q = T.sequence(C, arg)
    if not q.rule then T.fail("recursion braucht eine rekursive Folge: a_1=1; a_{n+1}=(a_n+2/a_n)/2") end
    w.math(q.tex)
    local L = {}
    local k = tonumber(rest) or 5
    for i = q.first, q.first + k do L[#L + 1] = q.name .. "_{" .. i .. "}&" .. T.near(C, q.at(i), C.digits or 6) end
    w.math("\\begin{aligned}" .. table.concat(L, "\\\\") .. "\\end{aligned}")
    w.next()
    local r = T.sequencelimit(C, q)
    w.text("Wenn die Folge einen Grenzwert $g$ hat, muss er die Gleichung $g=" .. q.rule:tex(C.o):gsub("%f[%a\\]" .. q.name .. "%f[%A]", "g") .. "$ erfüllen:", "If the sequence has a limit $g$, it has to satisfy $g=" .. q.rule:tex(C.o):gsub("%f[%a\\]" .. q.name .. "%f[%A]", "g") .. "$:")
    local src = T.source(q.rule)
    local g = A.fromterm(E.subst(q.rule.t, { [q.name] = E.var("g") }) - E.var("g"), nil, "g", C.o)
    local X = S.zeros(g, {})
    w.math(T.solutions(C, X, "g"))
    if r.kind == "finite" then w.text("Die Zahlen zeigen $g" .. (r.t and "=" .. A.short(r.t, C.o) or "") .. T.near(C, r.x, C.digits or 6) .. "$.", "The numbers show $g" .. (r.t and "=" .. A.short(r.t, C.o) or "") .. T.near(C, r.x, C.digits or 6) .. "$.")
    else w.text("Die Folge konvergiert nicht.", "The sequence does not converge.") end
  end
  -- Herleitungen fuer den Unterricht: \anaSteps{}{e}, {bernoulli}, {geometric}
  for _, k in ipairs { "euler", "bernoulli", "sine limit" } do T.stepkinds[k .. "!"] = true end
  function T.stepkinds.bernoulli(C, w)
    w.text("Behauptung (Bernoulli): Für $x\\geq -1$ und $n\\in\\mathbb{N}$ gilt $(1+x)^n\\geq 1+nx$.", "Claim (Bernoulli): for $x\\geq -1$ and $n\\in\\mathbb{N}$, $(1+x)^n\\geq 1+nx$.")
    w.text("Anfang $n=1$: $1+x\\geq 1+x$.", "Start $n=1$: $1+x\\geq 1+x$.")
    w.next()
    w.text("Schritt von $n$ auf $n+1$, mit $1+x\\geq 0$:", "Step from $n$ to $n+1$, with $1+x\\geq 0$:")
    w.chain("(1+x)^{n+1}", { "=(1+x)^n\\cdot(1+x)", "\\geq (1+nx)(1+x)", "=1+(n+1)x+nx^2", "\\geq 1+(n+1)x" })
  end
  function T.stepkinds.euler(C, w)
    w.text("Die Folge $a_n=\\left(1+\\frac{1}{n}\\right)^n$ wächst, denn mit der Bernoulli-Ungleichung gilt für $n\\geq 2$", "The sequence $a_n=\\left(1+\\frac{1}{n}\\right)^n$ increases, because by Bernoulli's inequality for $n\\geq 2$")
    w.chain("\\frac{a_n}{a_{n-1}}", { "=\\left(1-\\frac{1}{n^2}\\right)^{n}\\cdot\\frac{n}{n-1}", "\\geq\\left(1-\\frac{1}{n}\\right)\\cdot\\frac{n}{n-1}", "=1" })
    w.next()
    w.text("Ebenso fällt $b_n=\\left(1+\\frac{1}{n}\\right)^{n+1}$. Wegen $a_n<b_n\\leq b_1=4$ ist $a_n$ beschränkt, also konvergent. Außerdem gilt", "In the same way $b_n=\\left(1+\\frac{1}{n}\\right)^{n+1}$ decreases. Since $a_n<b_n\\leq b_1=4$, $a_n$ is bounded and hence convergent. Moreover")
    w.math("b_n-a_n=\\frac{a_n}{n}\\to 0,")
    w.text("die Intervalle $[a_n;b_n]$ bilden eine Intervallschachtelung für", "the intervals $[a_n,b_n]$ are nested intervals for")
    w.math("\\mathrm{e}=\\lim_{n\\to\\infty}\\left(1+\\frac{1}{n}\\right)^n\\approx " .. T.fixed(C, math.exp(1), C.digits or 5))
  end
  T.stepkinds["sine limit"] = function(C, w)
    w.text("Am Einheitskreis liefert der Vergleich von Dreieck, Kreisausschnitt und großem Dreieck für $0<x<\\frac{\\pi}{2}$", "On the unit circle, comparing the triangle, the sector and the large triangle gives for $0<x<\\frac{\\pi}{2}$")
    w.math("\\frac{\\sin(x)}{2}<\\frac{x}{2}<\\frac{\\tan(x)}{2}")
    w.next()
    w.text("Teilen durch $\\frac{\\sin(x)}{2}>0$ und Kehrwerte bilden:", "Divide by $\\frac{\\sin(x)}{2}>0$ and take reciprocals:")
    w.math("\\cos(x)<\\frac{\\sin(x)}{x}<1")
    w.text("Wegen $\\cos(x)\\to 1$ folgt nach dem Einschnürungssatz (für $x<0$ aus der Symmetrie)", "Since $\\cos(x)\\to 1$, the squeeze theorem gives (for $x<0$ by symmetry)")
    w.math("\\lim_{x\\to 0}\\frac{\\sin(x)}{x}=1")
  end
  function T.values.limit(C, f, rest)
    local a, side = parsepoint(C, rest)
    local r = S.limit(f, arrow(a) and a or { t = a, x = val(a) }, side or nil, C.o)
    return r.kind == "finite" and (r.t or r.x) or { tex = T.limitvalue(C, r) }
  end
end
