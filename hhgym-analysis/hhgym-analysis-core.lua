-- hhgym-analysis-core.lua -- Kern: Graphen, Punkte, Geraden, Werte, Wertetabelle
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
  local A, S, E, K = T.A, T.S, T.E, T.K
  local abs, max, min, huge, floor = math.abs, math.max, math.min, math.huge, math.floor

  -- Name einer Funktion im Bild: f, g, sonst ihre Gleichung
  function T.curvename(C, f, what)
    if what == "equation" then return T.math(f:equation(C.o)) end
    if f.name then return T.math(f:symbol()) end
    return T.math((f.plain and f.plain .. "=" or "y=") .. f:tex(C.o))
  end
  -- ausgefuellte und leere Punkte an Luecken und Spruengen
  function T.dots(F, f, from, to)
    if F.m["gap dots"] == "false" then return end
    local x1, x2 = F:window()
    from, to = from or -huge, to or huge
    for _, g in ipairs(S.gaps(f, { from = x1, to = x2 })) do
      if g.x >= from and g.x <= to then
        for _, l in ipairs { g.left, g.right } do
          if l.kind == "finite" and (not g.value or abs(g.value - l.x) > 1e-9) then F:point(g.x, l.x, "ana open point") end
        end
        if g.value and g.kind ~= "pole" then F:point(g.x, g.value, "ana point") end
      end
    end
    for _, v in ipairs(S.domain(f)) do
      for i, e in ipairs { v.a or false, v.b or false } do
        local closed = i == 1 and v.ca or i == 2 and v.cb
        if e and A.endpoint(e) == A.endpoint(e) then
          local x = A.endpoint(e)
          if x >= from and x <= to and f.piecewise then
            local y = f(x)
            if closed then F:point(x, y, "ana point")
            else local l = S.limit(f, e, i == 1 and "+" or "-", f.o or {}) if l.kind == "finite" then F:point(x, l.x, "ana open point") end end
          end
        end
      end
    end
  end
  function T.asymptotes(F, f, o)
    local x1, x2, y1, y2 = F:window()
    local L = S.asymptotes(f, o)
    for _, g in ipairs(L.vertical) do if g.x > x1 and g.x < x2 then F:line("ana asymptote", { g.x, y1 }, { g.x, y2 }) end end
    local done
    for _, side in ipairs { "left", "right" } do
      local a = L[side]
      if a and not (done and E.equal(done, a.t)) then
        done = a.t
        if a.curve then F:tex("\\tkzFnDraw[ana asymptote](" .. F:def(A.fromterm(a.t, "a", f.var)) .. ")")
        else
          local v = f.sample or {}
          local m, b = E.value(a.m, v), E.value(a.b, v)
          local p, q = F:extend({ 0, b }, { 1, m + b })
          if p then F:line("ana asymptote", p, q) end
        end
      end
    end
  end

  T.known.Draw = "domain;style;samples;label;points;asymptotes;names;coordinates"
  local pointnames = { zeros = "N", maxima = "H", minima = "T", saddles = "S", inflections = "W", intercept = "S_y" }
  local pointnamesen = { zeros = "N", maxima = "H", minima = "L", saddles = "S", inflections = "I", intercept = "S_y" }
  function T.special(f, kind, o)                  -- besondere Punkte: { { x=, y=, t=, yt=, kind= }, .. }
    local L = {}
    if kind == "zeros" then for _, p in ipairs(S.zeros(f, o)) do p.y, p.yt, p.name = 0.0, E.new(0), "zeros" L[#L + 1] = p end
    elseif kind == "extrema" or kind == "maxima" or kind == "minima" or kind == "saddles" then
      for _, p in ipairs(S.extrema(f, o)) do
        p.name = p.kind == "max" and "maxima" or p.kind == "min" and "minima" or "saddles"
        if kind == "extrema" and p.kind ~= "saddle" or kind == p.name then L[#L + 1] = p end
      end
    elseif kind == "inflections" then for _, p in ipairs(S.inflections(f, o)) do if p.kind ~= "flat" then p.name = "inflections" L[#L + 1] = p end end
    elseif kind == "intercept" then local y = f(0) if y == y then L[1] = { x = 0.0, y = y, t = E.new(0), yt = f:at(E.new(0)), name = "intercept" } end
    else return nil end
    return L
  end
  -- besondere Punkte einzeichnen und beschriften
  function T.marks(F, f, kinds, o)
    local C, m = F.C, F.m
    local all, count = {}, {}
    local have = {}
    local x1, x2, y1, y2 = F:window()
    for _, k in ipairs(kinds) do
      local L = T.special(f, k, o or { from = x1, to = x2 })
      if not L then T.fail("points=" .. k .. " unbekannt (zeros, extrema, maxima, minima, saddles, inflections, intercept)") end
      for _, p in ipairs(L) do
        if p.x >= x1 and p.x <= x2 and p.y >= y1 and p.y <= y2 then
          local key = ("%.9g"):format(p.x)
          if not have[key] then have[key] = true all[#all + 1] = p count[p.name] = (count[p.name] or 0) + 1 end
        end
      end
    end
    local n = {}
    for _, p in ipairs(all) do
      F:point(p.x, p.y, "ana point")
      n[p.name] = (n[p.name] or 0) + 1
      local base = (C.lang == "de" and pointnames or pointnamesen)[p.name]
      local name = base .. (count[p.name] > 1 and "_{" .. n[p.name] .. "}" or "")
      local text = T.flag(m.names, true) and name or ""
      if T.flag(m.coordinates) then text = text .. T.pair(C, (T.brief(C, p)), (T.brief(C, p.yt or p.y))) end
      if text ~= "" then
        F:label { text = T.math(text), name = name, x = p.x, y = p.y, style = "ana point label",
          side = p.name == "maxima" and "above" or p.name == "minima" and "below" or nil }
      end
    end
  end
  function T.cmd.Draw(F, m, args)
    local C = F.C
    local a, b = T.range(C, m.domain)
    local o = { from = a, to = b }
    local L = {}
    for i, s in ipairs(K.splittop(K.stripbraces(args[1]), ",")) do
      if K.trim(s) ~= "" then
        local f = F:read(s)
        L[#L + 1] = f
        F:fit(f, o)
      end
    end
    if #L == 0 then T.fail("keine Funktion angegeben") end
    local from, to = a and F:num(a), b and F:num(b)
    return function()
      for i, f in ipairs(L) do
        if i > 1 then F:next() end
        if T.flag(m.asymptotes) then T.asymptotes(F, f, o) end
        local own = #L > 1 and "ana series " .. ((i - 1) % 6 + 1) or ""
        local text = m.label ~= "none" and m.label ~= "false" and (m.label and m.label ~= true and m.label ~= "name" and m.label ~= "equation" and K.stripbraces(m.label) or T.curvename(C, f, m.label)) or nil
        F:curve(f, { style = F:opt("ana curve", own, m.style and K.stripbraces(m.style), F.rest), from = from, to = to, label = text, name = f.name and f:symbol() or nil,
          labelstyle = F:opt("ana label", #L > 1 and "ana series label " .. ((i - 1) % 6 + 1) or "") })
        T.dots(F, f, from, to)
        if m.points then
          F:next()
          T.marks(F, f, T.list(m.points), { from = a, to = b })
        end
      end
    end
  end

  -- Punkte: \anaPoint{f}{1} auf dem Graphen, \anaPoint{P}{(1,2)} frei
  T.known.Point = "label;coordinates;guides;open;side"
  function T.cmd.Point(F, m, args)
    local C = F.C
    local L = {}
    local free = K.trim(args[2]):match("^%(")
    if free then
      local names = T.list(args[1])
      for p in args[2]:gmatch("%b()") do
        local q = K.splittop(p:sub(2, -2))
        local x, y = A.term(q[1], C.o), A.term(q[2] or "0", C.o)
        if not (E.is(x) and E.is(y)) then T.fail("Punkt " .. p .. " nicht lesbar") end
        L[#L + 1] = { t = x, x = E.value(x, {}), yt = y, y = E.value(y, {}), name = names[#L + 1] and A.nametex(names[#L + 1]) or "" }
      end
    else
      local f = F:read(args[1])
      for _, s in ipairs(T.list(args[2])) do
        local t, err = A.term(s, C.o)
        if not E.is(t) then T.fail(err or "Stelle " .. s .. " nicht lesbar") end
        local x = E.value(t, {})
        L[#L + 1] = { t = t, x = x, yt = f:at(t), y = f(x), name = "" }
        if L[#L].y ~= L[#L].y then T.fail("an der Stelle " .. s .. " nicht definiert") end
      end
    end
    if #L > 0 then
      local x1, x2, y1, y2 = 0, 0, 0, 0
      for _, p in ipairs(L) do x1, x2, y1, y2 = min(x1, p.x), max(x2, p.x), min(y1, p.y), max(y2, p.y) end
      local w, h = max(1, 0.15 * (x2 - x1)), max(1, 0.15 * (y2 - y1))
      F:see(x1 - w, x2 + w, y1 - h, y2 + h)
    end
    return function()
      for i, p in ipairs(L) do
        if i > 1 then F:next() end
        local xs, xr = T.brief(C, p)
        local ys, yr = T.brief(C, p.yt or p.y)
        if m.guides then
          local _, _, y1, y2 = F:window()
          local u1, u2 = F:window()
          local x0, y0 = max(u1, min(0, u2)), max(y1, min(0, y2))
          F:line("ana guide", { p.x, y0 }, { p.x, p.y }, { x0, p.y })
          if m.guides ~= "lines" then
            local W, M = F:scene().w, F:scene().m
            -- steht dort schon eine Zahl der Achse, wird nichts darueber geschrieben
            local function free(v, st, trig) return trig or M.ticks or M.axes or abs(v / st - floor(v / st + 0.5)) > 1e-6 end
            if free(p.x, W.sx, W.trig) then F:label { text = T.math(xs), name = "x" .. (#L > 1 and i or ""), x = p.x, y = y0, side = p.y >= y0 and "below" or "above", gap = 0.13, fixed = true, style = "ana tick label" } end
            if free(p.y, W.sy) then F:label { text = T.math(ys), name = "y" .. (#L > 1 and i or ""), x = x0, y = p.y, side = p.x >= x0 and "left" or "right", gap = 0.13, fixed = true, style = "ana tick label" } end
          end
        end
        F:point(p.x, p.y, F:opt(T.flag(m.open) and "ana open point" or "ana point", F.rest))
        local text = m.label and m.label ~= true and m.label ~= "none" and m.label ~= "false" and K.stripbraces(m.label) or nil
        if not text then
          text = p.name
          if T.flag(m.coordinates) then text = text .. T.pair(C, xs, ys) end
          text = text ~= "" and T.math(text) or ""
        end
        if m.label == "none" or m.label == "false" then text = "" end
        F:label { text = text, name = p.name, x = p.x, y = p.y, side = type(m.side) == "string" and m.side or nil, style = "ana point label" }
      end
    end
  end

  -- \anaLine{x=2}, {y=1}, {y=2x+1}, {(0,1)(2,3)}
  T.known.Line = "label;segment"
  function T.cmd.Line(F, m, args)
    local C = F.C
    local L = {}
    for _, s in ipairs(K.splittop(K.stripbraces(args[1]), ",")) do
      s = K.trim(s)
      local v = s:match("^x%s*=(.*)$")
      if v then L[#L + 1] = { x = F:num(v, 0), text = s:gsub("%s", "") } F:see(min(0, L[#L].x) - 1, max(0, L[#L].x) + 1)
      elseif s:match("^%(.*%)%s*%(.*%)$") then
        local P = {}
        for p in s:gmatch("%b()") do local q = K.splittop(p:sub(2, -2)) P[#P + 1] = { F:num(q[1], 0), F:num(q[2], 0) } end
        L[#L + 1] = { p = P[1], q = P[2], points = P }
        if T.flag(m.segment) then for _, q in ipairs(P) do F:see(q[1], q[1], q[2], q[2]) end else
        F:see(min(P[1][1], P[2][1]) - 1, max(P[1][1], P[2][1]) + 1, min(P[1][2], P[2][2]) - 1, max(P[1][2], P[2][2]) + 1) end
      else
        local f = F:read(s)
        L[#L + 1] = { p = { 0, f(0) }, q = { 1, f(1) }, text = f.name and f:symbol() or "y=" .. f:tex(C.o) }
        if F.C.lang then F:fit(f) end
      end
    end
    return function()
      local x1, x2, y1, y2 = F:window()
      for i, l in ipairs(L) do
        if i > 1 then F:next() end
        local p, q
        if l.x then p, q = { l.x, y1 }, { l.x, y2 } elseif T.flag(m.segment) and l.points then p, q = l.p, l.q else p, q = F:extend(l.p, l.q) end
        if p then
          F:line(F:opt("ana line", F.rest), table.unpack(l.points and #l.points > 2 and T.flag(m.segment) and l.points or { p, q }))
          local text = m.label and m.label ~= true and K.stripbraces(m.label) or m.label and l.text and T.math(l.x and "x=" .. (T.brief(C, l.x)) or l.text)
          if text and text ~= "none" and text ~= "false" then
            local A0, B0 = F:cm(p[1], p[2]), F:cm(q[1], q[2])
            local pts = {}
            for k = 0, 20 do pts[k + 1] = { A0[1] + (B0[1] - A0[1]) * k / 20, A0[2] + (B0[2] - A0[2]) * k / 20 } end
            F:label { text = text, name = l.text, pts = pts }
          end
        end
      end
    end
  end

  -- senkrechte Hilfslinien ueber die ganze Hoehe, auch an besonderen Stellen: \anaVerticals{1,2}
  T.known.Verticals = "label"
  function T.cmd.Verticals(F, m, args)
    local X = T.numbers(F.C, args[1])
    for _, x in ipairs(X) do F:see(min(0, x - 1), max(0, x + 1)) end
    return function()
      local _, _, y1, y2 = F:window()
      for _, x in ipairs(X) do
        F:line(F:opt("ana guide", F.rest), { x, y1 }, { x, y2 })
        if m.label then F:label { text = T.math((T.brief(F.C, x))), name = T.tidy(x), x = x, y = y1, side = "above right", style = "ana point label" } end
      end
    end
  end

  ----------------------------------------------------------------------
  -- Werte
  ----------------------------------------------------------------------
  -- value(C, f, was) -> Term oder Zahl, oder Liste { t=, x= }
  T.values = {}
  function T.value(C, f, what)
    what = K.trim(what)
    local inner = what:match("^[%a]+'*%((.*)%)$")
    local q = what:match("^[%a]+('*)%(")
    if inner then
      local g = f:diff(#q)
      local t, err = A.term(inner, C.o)
      if not E.is(t) then T.fail(err or inner) end
      local v = g:at(t)
      if v and #g.params == 0 and E.value(v, {}) ~= E.value(v, {}) then v = nil end
      return v or T.fail(what .. " ist nicht definiert")
    end
    local head, rest = what, ""
    for n = #what, 1, -1 do
      if (n == #what or what:sub(n + 1, n + 1):match("%s")) and T.values[what:sub(1, n)] then head, rest = what:sub(1, n), K.trim(what:sub(n + 1)) break end
    end
    if not T.values[head] then
      local L = {}
      for k in pairs(T.values) do L[#L + 1] = k end
      table.sort(L)
      T.fail("Wert '" .. what .. "' unbekannt; es gibt f(1), f'(1) und " .. table.concat(L, ", "))
    end
    return T.values[head](C, f, rest)
  end
  local function pick(L, rest)                    -- "zeros 2" die zweite
    local n = tonumber(rest)
    if n then return L[n] and (L[n].t or L[n].x) or T.fail("es gibt nur " .. #L) end
    return L
  end
  function T.values.zeros(C, f, rest) return pick(S.zeros(f), rest) end
  function T.values.extrema(C, f, rest) return pick(S.extrema(f), rest) end
  function T.values.inflections(C, f, rest) return pick(S.inflections(f), rest) end
  function T.values.slope(C, f, rest) return T.value(C, f, "f'(" .. rest .. ")") end
  local function of(C, text, what)               -- Funktion von einer oder zwei Variablen
    if T.value2 and text:match("^%s*%a[%w_]*%(%s*x%s*,%s*y%s*%)%s*=") then return T.value2(C, text, what) end
    local f = T.read(C, text)
    return T.value(C, f, what), f
  end
  T.textknown.Value = ""
  function T.texts.Value(C, m, args)
    local v, f = of(C, args[1], args[2])
    if type(v) == "table" and not E.is(v) then
      if v.tex then return T.gap(C, T.math(v.tex)) end
      return T.math(T.gap(C, T.solutions(C, v, T.var(f))))
    end
    local x = E.is(v) and E.value(v, {}) or v
    if C.numbers == "decimal" or not E.is(v) then return T.math(T.gap(C, T.fixed(C, x, C.digits or 2))) end
    return T.math(T.gap(C, A.short(v, C.o)))
  end
  function T.raw(q)
    local m = T.D.split(q.opts or "", T.D.set("values;positive;var"))
    local C = T.context(q, m)
    local ok, v = pcall(function() return (of(C, q.args[1], q.args[2])) end)
    if not ok then if type(v) ~= "table" then error(v, 0) end T.warn("\\anaRawValue: " .. v[1]) v = 0 end
    if type(v) == "table" and not E.is(v) then v = v[1] and (v[1].t or v[1].x) or #v end
    if E.is(v) then v = E.value(v, {}) end
    return K.fmt(v, 10)
  end
  -- Formel: f(x)=.., f'(x)=..
  T.textknown.Formula = "expanded"
  function T.texts.Formula(C, m, args)
    local f = T.read(C, args[1], false)
    if T.flag(m.expanded) and f.t then return T.math(f:label() .. "=" .. T.gap(C, A.short(f.t, C.o))) end
    return T.math((f.plain and A.nametex(f.plain) or f:label()) .. "=" .. T.gap(C, f:tex(C.o)))
  end

  -- Wertetabelle
  T.textknown.Table = "direction;gaps;seed"
  function T.texts.Table(C, m, args)
    local L = {}
    for _, s in ipairs(K.splittop(K.stripbraces(args[1]), ",")) do if K.trim(s) ~= "" then L[#L + 1] = T.read(C, s) end end
    local X = {}
    for _, s in ipairs(T.list((args[2]:gsub("\\l?dots%s*", "...")))) do X[#X + 1] = s end
    if args[2]:find("dots") or args[2]:find("...", 1, true) then X = T.numbers(C, args[2]) end
    local cols = { { T.math(T.var(L[1])) } }
    local total = #L * #X
    local gaps = C.blank and T.B.pick("all", 1, total) or m.gaps and T.B.gaps(m.gaps, tonumber(m.seed) or 1, total, T.warn) or {}
    for _, f in ipairs(L) do cols[#cols + 1] = { T.math(f.name and f:label() or f:tex(C.o)) } end
    for i, x in ipairs(X) do
      local t = type(x) == "number" and A.term(T.tidy(x)) or A.term(x, C.o)
      if not E.is(t) then T.fail("Stelle " .. tostring(x) .. " nicht lesbar") end
      local v = E.value(t, {})
      cols[1][i + 1] = T.math(type(x) == "number" and T.fixed(C, x, 4) or C.numbers == "decimal" and T.fixed(C, v, C.digits or 2) or A.short(t, C.o))
      for j, f in ipairs(L) do
        local y = f(v)
        local s
        if y ~= y then s = "\\text{" .. T.say(C, "n.\\,d.", "undef.") .. "}"
        elseif C.numbers == "exact" then s = A.short(f:at(t), C.o) else s = T.fixed(C, y, C.digits or 2) end
        cols[j + 1][i + 1] = T.math(gaps[(j - 1) * #X + i] and "\\anaGap{$" .. s .. "$}" or s)
      end
    end
    local out = {}
    if m.direction == "down" then
      for i = 1, #X + 1 do local r = {} for j = 1, #cols do r[j] = cols[j][i] end out[i] = table.concat(r, " & ") .. (i == 1 and "\\\\\\hline\\rule{0pt}{2.6ex}" or "\\\\") end
      return "\\begin{tabular}{c|" .. ("c"):rep(#L) .. "}" .. table.concat(out) .. "\\end{tabular}"
    end
    for j, c in ipairs(cols) do out[j] = table.concat(c, " & ") .. (j == 1 and "\\\\\\hline\\rule{0pt}{2.6ex}" or "\\\\") end
    return "\\begin{tabular}{c|" .. ("c"):rep(#X) .. "}" .. table.concat(out) .. "\\end{tabular}"
  end
end
