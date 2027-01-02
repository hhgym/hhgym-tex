-- hhgym-analysis-functions.lua -- Bibliothek functions: Funktionstypen und ihre Graphen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
  local A, S, E, K, Eq, St = T.A, T.S, T.E, T.K, T.Eq, T.St
  local abs, max, min, huge = math.abs, math.max, math.min, math.huge
  local function term(C, s) local t, err = A.term(s, C.o) if not E.is(t) then T.fail(err or "'" .. s .. "' ist keine Zahl") end return t end
  T.term = term
  local function val(t, f) return E.value(t, f and f.sample or {}) end
  T.val = val
  -- "a=2, b=-1" -> { a = Term, .. }
  function T.keys(C, s)
    local r = {}
    for _, e in ipairs(K.parse(s).order) do if e.v then r[e.k] = term(C, e.v) else T.fail("'" .. tostring(e.raw or e.k) .. "': Angaben der Form a=2 erwartet") end end
    return r
  end
  local function signed(s) return s:sub(1, 1) == "-" and s or "+" .. s end

  ----------------------------------------------------------------------
  -- Steigungsdreieck, Schnittpunkte
  ----------------------------------------------------------------------
  -- Dreieck zwischen (x, y) und (x + dx, y + dy)
  function T.triangle(F, p, q, o)
    o = o or {}
    local C = F.C
    if o.fill ~= false then F:area("ana triangle area", { p, { q[1], p[2] }, q }) end
    F:line("ana triangle", p, { q[1], p[2] }, q)
    if o.dx ~= "" then F:label { text = o.dx, name = o.dxname or "dx", x = (p[1] + q[1]) / 2, y = p[2], side = q[2] >= p[2] and "below" or "above", gap = 0.08, style = "ana point label", fixed = false } end
    if o.dy ~= "" then F:label { text = o.dy, name = o.dyname or "dy", x = q[1], y = (p[2] + q[2]) / 2, side = q[1] >= p[1] and "right" or "left", gap = 0.08, style = "ana point label", fixed = false } end
  end
  T.known.SlopeTriangle = "dx;label"
  function T.cmd.SlopeTriangle(F, m, args)
    local C = F.C
    local f = F:read(args[1])
    local a, d = term(C, args[2]), term(C, type(m.dx) == "string" and m.dx or "1")
    local x0, h = val(a), val(d)
    F:fit(f) F:see(min(x0, x0 + h) - 0.5, max(x0, x0 + h) + 0.5)
    local yt, zt = f:at(a), f:at(a + d)
    if not (yt and zt) then T.fail("nicht definiert") end
    return function()
      F:graph(f)
      F:next()
      local dy = T.brief(C, zt - yt)
      local plain = m.label == "symbols"
      T.triangle(F, { x0, f(x0) }, { x0 + h, f(x0 + h) }, { dx = T.math(plain and "\\Delta x" or (T.brief(C, d))), dy = T.math(plain and "\\Delta y" or dy) })
      F:point(x0, f(x0)) F:point(x0 + h, f(x0 + h))
      if m.label ~= "none" and m.label ~= "symbols" then
        local sl = (zt - yt) / d
        F:label { text = T.math("m=" .. (T.brief(C, sl))), name = "m", x = x0 + h / 2, y = (f(x0) + f(x0 + h)) / 2, side = "above left", gap = 0.1, style = "ana point label" }
      end
    end
  end
  T.known.Intersection = "coordinates;guides"
  function T.cmd.Intersection(F, m, args)
    local C = F.C
    local f, g = F:read(args[1]), F:read(args[2])
    F:fit(f) F:fit(g)
    local L = S.common(f, g)
    for _, p in ipairs(L) do F:see(p.x - 1, p.x + 1, p.y - 1, p.y + 1) end
    return function()
      F:graph(f, { style = "ana curve, ana series 1", labelstyle = "ana label, ana series label 1" }) F:graph(g, { style = "ana curve, ana series 2", labelstyle = "ana label, ana series label 2" })
      F:next()
      for i, p in ipairs(L) do
        F:point(p.x, p.y)
        if T.flag(m.guides) then F:line("ana guide", { p.x, 0 }, { p.x, p.y }, { 0, p.y }) end
        local n = "S" .. (#L > 1 and "_{" .. i .. "}" or "")
        F:label { text = T.math(n .. (T.flag(m.coordinates, true) and T.pair(C, (T.brief(C, p)), (T.brief(C, p.yt or p.y))) or "")), name = n, x = p.x, y = p.y, style = "ana point label" }
      end
    end
  end
  function T.stepkinds.intersection(C, w, f, rest, m)
    local L, g = T.stepkinds.equation(C, w, f, rest, m)
    g = g or T.read(C, rest)
    if #L == 0 then w.text("Die Graphen schneiden sich nicht.", "The graphs do not intersect.") return end
    if L.general then return end
    w.next()
    for i, p in ipairs(L) do
      local n = #L > 1 and "_{" .. i .. "}" or ""
      local y, rel = T.exact(C, p.yt or p.y)
      w.math(f:label(T.var(f) .. n) .. rel .. T.gap(C, y) .. ",\\qquad S" .. n .. T.pair(C, T.gap(C, (T.exact(C, p))), T.gap(C, y)))
    end
  end

  ----------------------------------------------------------------------
  -- Ueberblick ueber einen Funktionstyp
  ----------------------------------------------------------------------
  local kinds = {
    linear = { "?x", "1,2,-1,1/2" }, constant = { "?", "1,2" }, quadratic = { "?x^2", "1,2,1/2,-1" },
    power = { "x^?", "1,2,3,4" }, ["negative power"] = { "x^(-?)", "1,2,3" }, root = { "root(x,?)", "2,3,4" },
    exponential = { "?^x", "2,3,1/2,e" }, logarithm = { "log(?,x)", "2,10,1/2,e" }, sine = { "?sin(x)", "1,2,1/2" }, frequency = { "sin(?x)", "1,2,1/2" }, absolute = { "|x-?|", "0,1,2" },
  }
  T.known.Catalogue = "label;domain"
  function T.cmd.Catalogue(F, m, args)
    local C = F.C
    local k = K.trim(args[1])
    local L = {}
    if k == "trigonometric" then for _, s in ipairs(T.list(args[2] ~= "" and args[2] or "sin,cos,tan")) do L[#L + 1] = F:read(s .. "(x)") end
    elseif k == "hyperbolic" then for _, s in ipairs(T.list(args[2] ~= "" and args[2] or "sinh,cosh,tanh")) do L[#L + 1] = F:read(s .. "(x)") end
    elseif kinds[k] then
      for _, s in ipairs(T.list(args[2] ~= "" and args[2] or kinds[k][2])) do
        local a = K.trim(s)
        local src = kinds[k][1]
        if k == "exponential" then src = a == "e" and "e^x" or (a:match("^%d+$") and a or "(" .. a .. ")") .. "^x"
        elseif k == "logarithm" then src = a == "e" and "ln(x)" or a == "10" and "lg(x)" or "log(" .. a .. ",x)"
        elseif k == "root" then src = a == "2" and "sqrt(x)" or "root(x," .. a .. ")"
        elseif a == "1" and k == "power" then src = "x"
        elseif a == "1" and src:find("^%?x") then src = src:sub(2)
        elseif a == "-1" and src:find("^%?x") then src = "-" .. src:sub(2)
        else src = src:gsub("%?", (a:match("^[%d%.]+$") and a or "(" .. a .. ")")) end
        L[#L + 1] = F:read(src)
      end
    else
      local n = {} for q in pairs(kinds) do n[#n + 1] = q end table.sort(n)
      T.fail("Funktionstyp '" .. k .. "' unbekannt (trigonometric, hyperbolic, " .. table.concat(n, ", ") .. ")")
    end
    local a, b = T.range(C, m.domain)
    if k == "trigonometric" or k == "sine" or k == "frequency" then F:fit(F:read("sin(x)")) F:see(nil, nil, -2.2, 2.2)
    else
      local x1, x2, y1, y2 = -3, 3, -3, 3
      if k == "power" then y1, y2 = -4, 4 elseif k == "root" then x1, x2, y1, y2 = -4, 4, -2, 2 elseif k == "exponential" then y1, y2 = -0.5, 5
      elseif k == "logarithm" then x1, x2 = -0.5, 6 elseif k == "quadratic" then y1, y2 = -4, 5 elseif k == "negative power" then y1, y2 = -4, 4 end
      F:see(x1, x2, y1, y2)
    end
    return function()
      for i, f in ipairs(L) do
        if i > 1 then F:next() end
        local n = (i - 1) % 6 + 1
        F:curve(f, { style = F:opt("ana curve, ana series " .. n, F.rest), labelstyle = "ana label, ana series label " .. n, from = a and F:num(a), to = b and F:num(b),
          label = m.label ~= "none" and m.label ~= "false" and T.math("y=" .. f:tex(C.o)) or nil, key = tostring(i) })
      end
    end
  end

  ----------------------------------------------------------------------
  -- a f(b(x-c)) + d
  ----------------------------------------------------------------------
  local one, zero = E.new(1), E.new(0)
  local function transform(f, p)                 -- Folge von Funktionen: f, strecken, verschieben
    local x = E.var(f.var)
    local L = { { f = f } }
    local function put(t, kind, v)
      L[#L + 1] = { f = A.fromterm(t, nil, f.var, f.o), kind = kind, v = v }
      return t
    end
    local a, b, c, d = p.a or one, p.b or one, p.c or zero, p.d or zero
    local t = f.t
    if b ~= one then t = put(E.subst(t, { [f.var] = b * x }), "b", b) end
    if a ~= one then t = put(a * t, "a", a) end
    if c ~= zero then t = put(E.subst(t, { [f.var] = x - c }), "c", c) end
    if d ~= zero then t = put(t + d, "d", d) end
    return L
  end
  T.known.Transform = "stages;arrows;label"
  function T.cmd.Transform(F, m, args)
    local C = F.C
    local f = F:read(args[1])
    if not f.t then T.fail("nur fuer einen einzelnen Term") end
    local L = transform(f, T.keys(C, args[2]))
    F:fit(f) F:fit(L[#L].f)
    return function()
      F:curve(f, { style = "ana curve, ana series 6", label = T.curvename(C, f), name = f.name and f:symbol(), labelstyle = "ana label, ana series label 6" })
      for i = 2, #L do
        local last = i == #L
        if last or T.flag(m.stages, true) then
          F:next()
          F:curve(L[i].f, { style = last and F:opt("ana curve", F.rest) or "ana pale curve", label = last and T.math(m.label and m.label ~= true and K.stripbraces(m.label) or "y=" .. L[i].f:tex(C.o)) or nil, name = "g", labelstyle = "ana label, ana series label 1" })
        end
      end
      if m.arrows then                          -- so wandern einzelne Punkte
        for _, s in ipairs(T.numbers(C, m.arrows == true and "0,1" or m.arrows)) do
          local p = T.keys(C, args[2])
          local a, b, c, d = val(p.a or one), val(p.b or one), val(p.c or zero), val(p.d or zero)
          local x, y = s, f(s)
          local u, v = s / b + c, a * y + d
          if y == y and (abs(u - x) > 1e-9 or abs(v - y) > 1e-9) then F:line("ana arrow", { x, y }, { u, v }) F:point(x, y) F:point(u, v) end
        end
      end
    end
  end
  function T.stepkinds.transform(C, w, f, rest)
    local p = T.keys(C, rest)
    local L = transform(f, p)
    for i, s in ipairs(L) do
      if s.kind then
        if i > 2 then w.next() end
        local v, x = A.short(s.v, C.o), val(s.v)
        local q = A.short(E.new(1) / s.v, C.o)
        if s.kind == "a" then
          if x == -1 then w.text("An der $x$-Achse spiegeln:", "Reflect in the $x$-axis:")
          else
            local k = A.short(x < 0 and -s.v or s.v, C.o)
            w.text("Mit dem Faktor $" .. k .. "$ in $y$-Richtung " .. (abs(x) > 1 and "strecken" or "stauchen") .. (x < 0 and " und an der $x$-Achse spiegeln" or "") .. ":",
              (abs(x) > 1 and "Stretch" or "Compress") .. " by the factor $" .. k .. "$ in the $y$-direction" .. (x < 0 and " and reflect in the $x$-axis" or "") .. ":")
          end
        elseif s.kind == "b" then
          if x == -1 then w.text("An der $y$-Achse spiegeln:", "Reflect in the $y$-axis:")
          else
            local k = A.short(E.new(1) / (x < 0 and -s.v or s.v), C.o)
            w.text("Mit dem Faktor $" .. k .. "$ in $x$-Richtung " .. (abs(x) > 1 and "stauchen" or "strecken") .. (x < 0 and " und an der $y$-Achse spiegeln" or "") .. ":",
              (abs(x) > 1 and "Compress" or "Stretch") .. " by the factor $" .. k .. "$ in the $x$-direction" .. (x < 0 and " and reflect in the $y$-axis" or "") .. ":")
          end
        elseif s.kind == "c" then
          w.text("Um $" .. A.short(x < 0 and -s.v or s.v, C.o) .. "$ nach " .. (x < 0 and "links" or "rechts") .. " verschieben:", "Shift by $" .. A.short(x < 0 and -s.v or s.v, C.o) .. "$ to the " .. (x < 0 and "left" or "right") .. ":")
        else
          w.text("Um $" .. A.short(x < 0 and -s.v or s.v, C.o) .. "$ nach " .. (x < 0 and "unten" or "oben") .. " verschieben:", "Shift " .. (x < 0 and "down" or "up") .. " by $" .. A.short(x < 0 and -s.v or s.v, C.o) .. "$:")
        end
        -- Formel mit den Zahlen, nicht ausmultipliziert
        local a, b, c, d = one, one, zero, zero
        for j = 2, i do if L[j].kind == "a" then a = L[j].v elseif L[j].kind == "b" then b = L[j].v elseif L[j].kind == "c" then c = L[j].v else d = L[j].v end end
        local arg = E.var(f.var) - c
        local inner = A.short(arg, C.o)
        if b ~= one then inner = b == -one and "-" .. (c ~= zero and "(" .. inner .. ")" or inner) or A.short(b, C.o) .. (c ~= zero and "(" .. inner .. ")" or inner) end
        local body = f:symbol() .. "(" .. inner .. ")"
        body = a == one and body or a == -one and "-" .. body or A.short(a, C.o) .. "\\cdot " .. body
        if d ~= zero then body = body .. signed(A.short(d, C.o)) end
        w.math("g_{" .. (i - 1) .. "}(" .. f.var .. ")=" .. body .. "=" .. T.gap(C, s.f:tex(C.o)))
      end
    end
    if #L == 1 then w.text("Es ändert sich nichts.", "Nothing changes.") end
  end
  -- Sinuskurve mit Amplitude, Periode, Verschiebungen
  T.known.Sine = "function;show"
  function T.cmd.Sine(F, m, args)
    local C = F.C
    local p = T.keys(C, args[1])
    local a, b, c, d = p.a or one, p.b or one, p.c or zero, p.d or zero
    local fn = m["function"] == "cos" and "cos" or "sin"
    local f = A.fromterm(a * E.apply(fn, b * (E.var("x") - c)) + d, "f", "x")
    local av, bv, cv, dv = val(a), val(b), val(c), val(d)
    local per = 2 * math.pi / abs(bv)
    F:see(min(0, cv) - 0.15 * per, max(cv, 0) + 1.35 * per, min(0, dv - abs(av)) - 0.35 * abs(av), max(0, dv + abs(av)) + 0.9 * abs(av))
    F:scene().trig = 2
    local show = {}
    for _, s in ipairs(T.list(type(m.show) == "string" and m.show or "amplitude,period,shift,midline")) do show[s] = true end
    return function()
      local x1, x2 = F:window()
      if show.midline and dv ~= 0 then
        F:line("ana guide", { x1, dv }, { x2, dv })
        F:label { text = T.math("y=" .. (T.brief(C, d))), name = "d", x = x2, y = dv, side = "above left", style = "ana point label" }
      end
      F:curve(f, { style = F:opt("ana curve", F.rest), label = nil })
      local top = cv + (fn == "sin" and 0.25 * per or 0) * (1) + (av * bv < 0 and fn == "sin" and 0.5 * per or av < 0 and fn == "cos" and 0.5 * per or 0)
      if show.amplitude then F:next() F:line("ana measure", { top, dv }, { top, dv + abs(av) })
        F:label { text = T.math("|a|=" .. (T.brief(C, av < 0 and -a or a))), name = "a", x = top, y = dv + abs(av) * 0.5, side = "right", gap = 0.08, style = "ana point label" } end
      if show.period then F:next()
        local y = dv + abs(av) * 1.3
        F:line("ana measure", { top, y }, { top + per, y }) F:line("ana guide", { top, dv + abs(av) }, { top, y }) F:line("ana guide", { top + per, dv + abs(av) }, { top + per, y })
        F:label { text = T.math("p=" .. (T.exact(C, E.new(2) * E.var("pi") / (bv < 0 and -b or b)))), name = "p", x = top + per / 2, y = y, side = "above", gap = 0.06, style = "ana point label", free = true } end
      if show.shift and cv ~= 0 then F:next()
        F:line("ana arrow", { 0, dv }, { cv, dv })
        F:label { text = T.math("c=" .. (T.exact(C, c))), name = "c", x = cv / 2, y = dv, side = "below", gap = 0.08, style = "ana point label" } end
    end
  end

  ----------------------------------------------------------------------
  -- Umkehrfunktion
  ----------------------------------------------------------------------
  T.known.Inverse = "domain;point;mirror"
  function T.cmd.Inverse(F, m, args)
    local C = F.C
    local f = F:read(args[1])
    local a, b = T.range(C, m.domain)
    local g, lo, hi = T.inverse(C, f, a, b)
    local x1, x2, y1, y2 = S.window(f, { from = a, to = b })
    local u, v = min(x1, y1), max(x2, y2)
    if v - u > 1.8 * min(x2 - x1, y2 - y1) then u, v = -max(2, 0.5 * (x2 - x1)), max(3, 0.6 * (x2 - x1)) end
    F:see(u, v, u, v)
    if not F:scene().m.equal then F:scene().m.equal = true end
    return function()
      if T.flag(m.mirror, true) then
        local w1, w2, h1, h2 = F:window()
        local p, q = F:extend({ 0, 0 }, { 1, 1 })
        if p then F:line("ana mirror", p, q) F:label { text = "$y=x$", name = "y=x", x = q[1], y = q[2], side = "below right", style = "ana point label" } end
      end
      F:graph(f, { style = "ana curve, ana series 1", from = a and F:num(a), to = b and F:num(b), labelstyle = "ana label, ana series label 1" })
      F:next()
      local w1, w2, h1, h2 = F:window()
      local name = T.math((f.name and f:symbol() or "f") .. "^{-1}")
      if g then
        -- Wertebereich von f ist der Definitionsbereich der Umkehrung
        local r = S.range(f, { from = a, to = b })[1]
        F:curve(g, { style = "ana curve, ana series 2", from = r.a and A.endpoint(r.a), to = r.b and A.endpoint(r.b), label = name, labelstyle = "ana label, ana series label 2" })
      else                                       -- gespiegelte Kurve
        local n = F:def(f)
        F:tex("\\begin{scope}\\clip " .. F:co(w1, h1) .. " rectangle " .. F:co(w2, h2) .. ";\\tkzFnParam[ana curve, ana series 2, domain=" .. T.tidy(max(lo, h1)) .. ":" .. T.tidy(min(hi, h2)) .. "]{" .. n .. "(t)}{t}\\end{scope}")
        local x = min(hi, h2)
        F:label { text = name, name = name, x = min(w2, max(w1, f(x))), y = x, style = "ana label, ana series label 2" }
      end
      if m.point then
        F:next()
        local x = m.point == true and 1 or F:num(m.point, 1)
        local y = f(x)
        F:line("ana guide", { x, y }, { y, x })
        F:point(x, y) F:point(y, x)
        F:label { text = T.math(T.pair(C, (T.brief(C, x)), (T.brief(C, f:at(A.term(T.tidy(x))) or y)))), name = "P", x = x, y = y, style = "ana point label" }
        F:label { text = T.math(T.pair(C, (T.brief(C, f:at(A.term(T.tidy(x))) or y)), (T.brief(C, x)))), name = "Q", x = y, y = x, style = "ana point label" }
      end
    end
  end
  -- y = Baum, x kommt darin einmal vor: Schritt fuer Schritt aufloesen; Zeilen und Ergebnis oder nil
  local function peel(C, f, x0)
    local R0 = T.Reader
    local x = f.var
    local y = x == "y" and "x" or "y"
    local function count(n)
      if type(n) ~= "table" then return 0 end
      if n.op == "name" then return n.name == x and 1 or 0 end
      local c = count(n.a) + count(n.b)
      for _, a in ipairs(n.args or {}) do c = c + count(a) end
      return c
    end
    local n = f.pieces[1].tree
    if count(n) ~= 1 then return nil end
    local function ex(t) return (E.parse(R0.lua(t), C.o)) end
    local function tex(t) local ok, s = pcall(T.Cal.inputtex, R0.lua(t), C.o) return ok and s or nil end
    local function at(t) return A.fromterm(ex(t), nil, x, f.o)(x0) end
    local Y = E.var(y)
    local w = St.lines()
    local function row(note) local s = tex(n) if not s then error("x", 0) end w.put(A.short(Y, C.o) .. "=" .. s, note) end
    local function one(v) return v:sub(1, 1) == "-" and v or "+" .. v end
    local function par(v) return v:sub(1, 1) == "-" and "(" .. v .. ")" or v end
    while n.op ~= "name" do
      local k, left, note = n.op, n.a and count(n.a) > 0 and n.op ~= "call", nil
      if k == "neg" then note = "\\cdot(-1)" row(note) Y = -Y n = n.a
      elseif k == "add" or k == "sub" and left then
        local c, q = ex(left and n.b or n.a), left and n.a or n.b
        row(one(A.short(k == "add" and -c or c, C.o))) Y = k == "add" and Y - c or Y + c n = q
      elseif k == "sub" then
        local c = ex(n.a)
        row(one(A.short(-c, C.o))) Y = Y - c n = { op = "neg", a = n.b }
      elseif k == "mul" then
        local c = ex(left and n.b or n.a)
        row("{:}\\," .. par(A.short(c, C.o))) Y = Y / c n = left and n.a or n.b
      elseif k == "div" and left then
        local c = ex(n.b)
        row("\\cdot " .. par(A.short(c, C.o))) Y = Y * c n = n.a
      elseif k == "div" then
        local c = ex(n.a)
        row("\\cdot " .. (tex(n.b):find("[%+%-]") and "(" .. tex(n.b) .. ")" or tex(n.b)) .. "\\;{:}\\,y") Y = c / Y n = n.b
      elseif k == "pow" and left then
        local p = ex(n.b)
        local u = at(n.a)
        local i = tonumber(E.text(p))
        if i == 2 then
          row("\\sqrt{\\phantom{x}}") Y = E.apply("sqrt", Y) if u < 0 then Y = -Y w.comment(T.say(C, "$" .. tex(n.a) .. "\\leq 0$, deshalb die negative Wurzel:", "$" .. tex(n.a) .. "\\leq 0$, hence the negative root:")) end
        elseif i and i % 2 == 0 and i > 0 and u < 0 then return nil
        else row("(\\;)^{" .. A.short(E.new(1) / p, C.o) .. "}") Y = Y ^ (E.new(1) / p) end
        n = n.a
      elseif k == "pow" then
        local b = ex(n.a)
        if abs(E.value(b, {}) - math.exp(1)) < 1e-12 then row("\\ln") Y = E.apply("ln", Y) else row("\\log_{" .. A.short(b, C.o) .. "}") Y = E.apply("ln", Y) / E.apply("ln", b) end
        n = n.b
      elseif k == "call" and #n.args == 1 then
        local g = n.name
        local u = at(n.args[1])
        if g == "sqrt" then row("(\\;)^2") Y = Y ^ E.new(2)
        elseif g == "ln" then row("\\mathrm{e}^{(\\;)}") Y = E.parse("e") ^ Y
        elseif g == "lg" then row("10^{(\\;)}") Y = E.new(10) ^ Y
        elseif g == "exp" then row("\\ln") Y = E.apply("ln", Y)
        elseif (g == "sin" or g == "tan") and abs(u) <= math.pi / 2 or g == "cos" and u >= 0 and u <= math.pi then row("\\arc" .. g) Y = E.apply("a" .. g, Y)
        elseif g == "asin" or g == "acos" or g == "atan" then row("\\" .. g:sub(2)) Y = E.apply(g:sub(2), Y)
        else return nil end
        n = n.args[1]
      else return nil end
    end
    return w.rows(), Y, y
  end
  -- Umkehrfunktion, Bereich von f, aufgeloester Term in y, Rechenweg
  function T.inverse(C, f, from, to)
    if not f.t then return nil end
    local dom = S.domain(f, { from = from, to = to })
    local lo, hi = A.endpoint(dom[1] and dom[1].a, -huge), A.endpoint(dom[#dom] and dom[#dom].b, huge)
    local x0 = lo > -huge and hi < huge and lo + 0.37 * (hi - lo) or lo > -huge and lo + 0.7 or hi < huge and hi - 0.7 or 0.7
    for _ = 1, 20 do if f(x0) == f(x0) then break end x0 = x0 + 0.31 end
    local y0 = f(x0)
    local ok, rows, t, y = pcall(peel, C, f, x0)
    local function use(v0)
      local v = E.value(v0, setmetatable({ [y] = y0 }, { __index = f.sample }))
      return v == v and abs(v - x0) < 1e-6 * max(1, abs(x0))
    end
    if ok and rows and use(t) then return A.fromterm(E.subst(t, { [y] = E.var(f.var) }), nil, f.var, f.o), lo, hi, t, rows end
    y = f.var == "y" and "x" or "y"
    local L = Eq.solve(E.text(f.t) .. "=" .. y, f.var, C.o)
    for _, c in ipairs(L or {}) do
      for _, s in ipairs(c.solutions or {}) do
        if s.t and not s.integer and use(s.t) then
          local ok2, r = pcall(T.W.equation, y .. "=" .. T.source(f), f.var, C.o)
          return A.fromterm(E.subst(s.t, { [y] = E.var(f.var) }), nil, f.var, f.o), lo, hi, s.t, ok2 and r or { { s = y .. "=" .. f:tex(C.o) } }, true
        end
      end
    end
    return nil, lo, hi
  end
  function T.stepkinds.inverse(C, w, f)
    local a, b = C.range.from, C.range.to
    local g, _, _, back, rows, chosen = T.inverse(C, f, a, b)
    local y = f.var == "y" and "x" or "y"
    w.text("Die Gleichung $" .. y .. "=" .. f:tex(C.o) .. "$ wird nach $" .. T.var(f) .. "$ aufgelöst:", "Solve the equation $" .. y .. "=" .. f:tex(C.o) .. "$ for $" .. T.var(f) .. "$:")
    if not g then w.text("Dafür gibt es hier keine Formel.", "There is no formula for that here.") return end
    St.finish(rows, T.var(f) .. "=" .. A.short(back, C.o), C.o, chosen and T.say(C, "Im betrachteten Bereich gilt", "In the given range") or nil)
    w.rows(rows)
    w.next()
    w.text("Vertauschen von $" .. T.var(f) .. "$ und $" .. y .. "$:", "Swap $" .. T.var(f) .. "$ and $" .. y .. "$:")
    local r1 = S.range(f, { from = a, to = b })
    w.math(f:symbol() .. "^{-1}(" .. T.var(f) .. ")=" .. T.gap(C, g:tex(C.o)) .. ",\\qquad " .. A.intervaltex(r1, f.var, setmetatable({ form = "interval" }, { __index = C.o })))
  end

  ----------------------------------------------------------------------
  -- Verkettung, Zuordnungen
  ----------------------------------------------------------------------
  local function compose(C, f, g)               -- f(g(x))
    return A.fromterm(E.subst(f.t, { [f.var] = g.t }), nil, g.var, g.o)
  end
  T.known.Composition = "result"
  function T.cmd.Composition(F, m, args)
    local C = F.C
    local f, g = F:read(args[1]), F:read(args[2])
    local x = F:num(args[3], 1)
    local u = g(x)
    local y = f(u)
    if y ~= y then T.fail("f(g(" .. args[3] .. ")) ist nicht definiert") end
    local lo, hi = min(0, x, u, y), max(0, x, u, y)
    local d = max(1, 0.25 * (hi - lo))
    F:see(lo - d, hi + d, lo - d, hi + d)
    if not F:scene().m.equal then F:scene().m.equal = true end
    return function()
      local p, q = F:extend({ 0, 0 }, { 1, 1 })
      if p then F:line("ana mirror", p, q) end
      F:graph(g, { style = "ana curve, ana series 2", labelstyle = "ana label, ana series label 2", label = T.math(g.name and g:symbol() or "g") })
      F:graph(f, { style = "ana curve, ana series 1", labelstyle = "ana label, ana series label 1", label = T.math(f.name and f:symbol() or "f") })
      if T.flag(m.result) then local h = compose(C, f, g) F:curve(h, { style = "ana curve, ana series 3", labelstyle = "ana label, ana series label 3", label = "$f\\circ g$" }) end
      F:next() F:line("ana arrow", { x, 0 }, { x, u })
      F:label { text = T.math("x=" .. (T.brief(C, x))), name = "x", x = x, y = 0, side = u > 0 and "below" or "above", style = "ana point label" }
      F:next() F:line("ana arrow", { x, u }, { u, u }) F:point(x, u, "ana hit")
      F:label { text = T.math("g(x)=" .. (T.brief(C, u))), name = "g(x)", x = x, y = u, style = "ana point label" }
      F:next() F:line("ana arrow", { u, u }, { u, y }) F:point(u, y, "ana hit")
      F:next() F:line("ana arrow", { u, y }, { 0, y })
      F:label { text = T.math("f(g(x))=" .. (T.brief(C, y))), name = "f(g(x))", x = 0, y = y, side = "left", style = "ana point label" }
    end
  end
  function T.stepkinds.composition(C, w, f, rest)
    local g = T.read(C, rest)
    local fn, gn = f.name or "f", g.name or "g"
    if fn == gn then gn = "g" end
    local x = T.var(g)
    local i1 = T.insert(C, f, g.t)
    w.chain("(" .. fn .. "\\circ " .. gn .. ")(" .. x .. ")", { "=" .. fn .. "(" .. gn .. "(" .. x .. "))", "=" .. fn .. "(" .. g:tex(C.o) .. ")", "=" .. (i1 or ""), "=" .. A.short(compose(C, f, g).t, C.o) })
    w.next()
    local h = T.insert(C, g, f.t)
    w.chain("(" .. gn .. "\\circ " .. fn .. ")(" .. T.var(f) .. ")", { "=" .. gn .. "(" .. fn .. "(" .. T.var(f) .. "))", "=" .. gn .. "(" .. f:tex(C.o) .. ")", "=" .. (h or ""), "=" .. A.short(compose(C, g, f).t, C.o) })
  end
  T.known.LineTest = "label"
  function T.cmd.LineTest(F, m, args)
    local C = F.C
    local src = K.stripbraces(args[1])
    local a, b = src:match("^(.-)=(.*)$")
    local R0 = T.Reader
    local known = E.readoptions(C.o)
    local function lua(s) local t, err = R0.read(s, known) if not t then T.fail(err) end return A.lua(t, { values = C.o.values }) end
    local code = b and lua(a) .. "-(" .. lua(b) .. ")" or lua(src)
    local fn = load("local x,y=... return " .. code, "x", "t", setmetatable({}, { __index = A.env }))
    F:see(-3, 3, -3, 3)
    if not F:scene().m.equal then F:scene().m.equal = true end
    return function()
      local x1, x2, y1, y2 = F:window()
      F:tex("\\tkzFnImplicit[" .. F:opt("ana curve", F.rest) .. "]{" .. code .. "}")
      for _, x in ipairs(T.numbers(C, args[2])) do
        F:next()
        F:line("ana line", { x, y1 }, { x, y2 })
        local L = S.scan(function(y) local ok, v = pcall(fn, x, y) return ok and v or 0 / 0 end, y1, y2, 800)
        for _, p in ipairs(L) do F:point(x, p.x, "ana hit") end
        if m.label ~= "none" and m.label ~= "false" then
          F:label { text = T.math("x=" .. (T.brief(C, x))), name = "x=" .. T.tidy(x), x = x, y = y2, side = "below right", style = "ana point label" }
        end
      end
    end
  end

  ----------------------------------------------------------------------
  -- Funktion durch gegebene Punkte
  ----------------------------------------------------------------------
  local function points(C, s)
    local P = {}
    for p in s:gmatch("%b()") do local q = K.splittop((p:sub(2, -2):gsub("|", ","))) P[#P + 1] = { term(C, q[1]), term(C, q[2]) } end
    return P
  end
  local function fitting(C, kind, P)
    local x = E.var("x")
    local need = kind == "quadratic" and 3 or 2
    if #P < need then T.fail(kind .. " braucht " .. need .. " Punkte") end
    local x1, y1, x2, y2 = P[1][1], P[1][2], P[2][1], P[2][2]
    if kind == "linear" then local k = (y2 - y1) / (x2 - x1) local n = y1 - k * x1 return k * x + n, { m = k, n = n }
    elseif kind == "proportional" then local k = y1 / x1 return k * x, { m = k }
    elseif kind == "exponential" then
      local r, d = y2 / y1, x2 - x1
      local b = d == one and r or r ^ (one / d)
      local a = x1 == zero and y1 or y1 / b ^ x1
      return a * b ^ x, { a = a, b = b, r = r, d = d }
    elseif kind == "power" then
      local n = E.apply("ln", y2 / y1) / E.apply("ln", x2 / x1)
      local v = E.value(n, {})
      if abs(v * 12 - math.floor(v * 12 + 0.5)) < 1e-9 then n = A.term(("%d/12"):format(math.floor(v * 12 + 0.5))) end
      local a = y1 / x1 ^ n
      return a * x ^ n, { a = a, n = n }
    elseif kind == "quadratic" then
      local x3, y3 = P[3][1], P[3][2]
      local d1, d2 = (y2 - y1) / (x2 - x1), (y3 - y2) / (x3 - x2)
      local a = (d2 - d1) / (x3 - x1)
      local t = y1 + d1 * (x - x1) + a * (x - x1) * (x - x2)
      local Q = E.poly(t, "x")
      return t, { a = a, b = Q[1] or zero, c = Q[0] or zero }
    end
    T.fail("Typ '" .. kind .. "' unbekannt (linear, proportional, quadratic, exponential, power)")
  end
  T.fitting = fitting
  T.known.Through = "coordinates;label"
  function T.cmd.Through(F, m, args)
    local C = F.C
    local P = points(C, args[2])
    local kind = K.trim(args[1])
    local f = A.fromterm((fitting(C, kind, P)), "f", "x", C.o)
    local x1, x2, y1, y2 = 0, 0, 0, 0
    for _, p in ipairs(P) do local a, b = val(p[1]), val(p[2]) x1, x2, y1, y2 = min(x1, a), max(x2, a), min(y1, b), max(y2, b) end
    local w, h = max(1, 0.3 * (x2 - x1)), max(1, 0.25 * (y2 - y1))
    F:see(x1 - w, x2 + w, y1 - h, y2 + h)
    return function()
      for i, p in ipairs(P) do
        F:point(val(p[1]), val(p[2]))
        local n = ("PQRSTUVW"):sub(i, i)
        F:label { text = T.math(n .. (T.flag(m.coordinates, true) and T.pair(C, (T.brief(C, p[1])), (T.brief(C, p[2]))) or "")), name = n, x = val(p[1]), y = val(p[2]), style = "ana point label" }
      end
      F:next()
      F:curve(f, { style = F:opt("ana curve", F.rest), label = m.label ~= "none" and T.math("y=" .. f:tex(C.o)) or nil, name = "f" })
    end
  end
  T.stepkinds["through!"] = true
  function T.stepkinds.through(C, w, kind, rest)
    local P = points(C, rest)
    local t, p = fitting(C, kind, P)
    local function s(v) return A.short(v, C.o) end
    local function par(v) local q = s(v) return q:sub(1, 1) == "-" and "(" .. q .. ")" or q end
    local function P0(i) return T.pair(C, s(P[i][1]), s(P[i][2])) end
    if kind == "linear" then
      w.text("Ansatz: $f(x)=mx+n$", "General form: $f(x)=mx+n$")
      w.chain("m", { "=\\frac{y_2-y_1}{x_2-x_1}", "=\\frac{" .. s(P[2][2]) .. "-" .. par(P[1][2]) .. "}{" .. s(P[2][1]) .. "-" .. par(P[1][1]) .. "}", "=" .. s(p.m) })
      w.next()
      w.text("Einsetzen von $P" .. P0(1) .. "$:", "Insert $P" .. P0(1) .. "$:")
      w.chain("n", { "=y_1-m\\cdot x_1", "=" .. s(P[1][2]) .. "-" .. par(p.m) .. "\\cdot " .. par(P[1][1]), "=" .. s(p.n) })
    elseif kind == "proportional" then
      w.text("Ansatz: $f(x)=mx$", "General form: $f(x)=mx$")
      w.chain("m", { "=\\frac{y_1}{x_1}", "=" .. s(p.m) })
    elseif kind == "exponential" then
      w.text("Ansatz: $f(x)=a\\cdot b^x$", "General form: $f(x)=a\\cdot b^x$")
      w.math("\\begin{aligned}\\text{I}\\quad a\\cdot b^{" .. s(P[1][1]) .. "}&=" .. s(P[1][2]) .. "\\\\\\text{II}\\quad a\\cdot b^{" .. s(P[2][1]) .. "}&=" .. s(P[2][2]) .. "\\end{aligned}")
      w.text("$\\text{II}:\\text{I}$", "$\\text{II}:\\text{I}$")
      w.math((p.d == one and "b" or "b^{" .. s(p.d) .. "}") .. "=" .. s(p.r) .. (p.d == one and "" or "\\;\\Leftrightarrow\\;b=" .. T.gap(C, s(p.b)) .. T.say(C, "\\quad(b>0)", "\\quad(b>0)")))
      w.next()
      w.math("a=" .. T.gap(C, s(p.a)))
    elseif kind == "power" then
      w.text("Ansatz: $f(x)=a\\cdot x^n$", "General form: $f(x)=a\\cdot x^n$")
      w.math("\\left(\\frac{x_2}{x_1}\\right)^{n}=\\frac{y_2}{y_1}\\;\\Leftrightarrow\\;" .. (function(q) return q:find("^%d+$") and q or "\\left(" .. q .. "\\right)" end)(s(P[2][1] / P[1][1])) .. "^{n}=" .. s(P[2][2] / P[1][2]) .. "\\;\\Leftrightarrow\\;n=" .. T.gap(C, s(p.n)))
      w.next() w.math("a=\\frac{y_1}{x_1^{\\,n}}=" .. T.gap(C, s(p.a)))
    else
      w.text("Ansatz: $f(x)=ax^2+bx+c$", "General form: $f(x)=ax^2+bx+c$")
      local G = {}
      local function part(v, n) local q = s(v) if v == zero then return "" end if n == "" then return signed(q) end if v == one then return "+" .. n elseif v == -one then return "-" .. n end return signed(q) .. n end
      for i = 1, 3 do
        local v = P[i][1]
        local z = part(v * v, "a") .. part(v, "b") .. "+c"
        G[i] = (z:gsub("^%+", "")) .. "&=" .. s(P[i][2])
      end
      w.math("\\begin{aligned}" .. table.concat(G, "\\\\") .. "\\end{aligned}")
      w.next()
      w.text("Das Gleichungssystem hat die Lösung", "The system has the solution")
      w.math("a=" .. T.gap(C, s(p.a)) .. ",\\quad b=" .. T.gap(C, s(p.b)) .. ",\\quad c=" .. T.gap(C, s(p.c)))
    end
    w.math("f(x)=" .. T.gap(C, kind == "power" and (p.a == one and "" or s(p.a) .. "\\cdot ") .. "x^{" .. s(p.n) .. "}" or s(t)))
  end

  ----------------------------------------------------------------------
  -- Scheitelpunktsform, Bogenmass, Wachstum, Eigenschaften
  ----------------------------------------------------------------------
  function T.stepkinds.vertex(C, w, f)
    local P, n = E.poly(f.t or zero, f.var)
    if not P or n ~= 2 then T.fail("vertex: keine quadratische Funktion") end
    local a, b, c, x = P[2], P[1] or zero, P[0] or zero, T.var(f)
    local function s(v) return A.short(v, C.o) end
    local p, q = b / a, -b / (E.new(2) * a)
    local yv = c - b * b / (E.new(4) * a)
    local L = { "=" .. f:tex(C.o) }
    local function sq(v) return v == zero and x .. "^2" or "\\left(" .. x .. signed(s(v)) .. "\\right)^2" end
    local A0 = a == one and "" or a == -one and "-" or s(a)
    if b ~= zero then
      local lin = signed(s(p)):gsub("^([%+%-])1$", "%1") .. x
      local h2 = s(p * p / E.new(4))
      if a ~= one then L[#L + 1] = "=" .. A0 .. "\\left(" .. x .. "^2" .. lin .. "\\right)" .. (c == zero and "" or signed(s(c))) end
      L[#L + 1] = "=" .. A0 .. (a == one and "" or "\\left(") .. x .. "^2" .. lin .. "+" .. h2 .. "-" .. h2 .. (a == one and "" or "\\right)") .. (c == zero and "" or signed(s(c)))
      if a ~= one then L[#L + 1] = "=" .. A0 .. sq(p / E.new(2)) .. signed(s(-a * p * p / E.new(4))) .. (c == zero and "" or signed(s(c))) end
    end
    L[#L + 1] = "=" .. A0 .. sq(-q) .. (yv == zero and "" or signed(s(yv)))
    if L[#L] == L[#L - 1] then L[#L] = nil end
    w.chain(f:label(), L)
    w.next()
    local up = #f.params == 0 and val(a) > 0
    w.text("Scheitelpunkt: $S" .. T.pair(C, T.gap(C, s(q)), T.gap(C, s(yv))) .. "$" .. (#f.params == 0 and (up and ", die Parabel ist nach oben geöffnet." or ", die Parabel ist nach unten geöffnet.") or ""),
      "Vertex: $S" .. T.pair(C, T.gap(C, s(q)), T.gap(C, s(yv))) .. "$" .. (#f.params == 0 and (up and ", the parabola opens upwards." or ", the parabola opens downwards.") or ""))
  end
  T.stepkinds["radian!"], T.stepkinds["degrees!"] = true, true
  function T.stepkinds.radian(C, w, arg)
    for _, s in ipairs(T.list(arg)) do
      local t = term(C, (s:gsub("°", "")))
      w.math(A.short(t, C.o) .. "^\\circ=" .. A.short(t, C.o) .. "\\cdot\\frac{\\pi}{180}=" .. T.gap(C, A.short(t * E.var("pi") / E.new(180), C.o)) .. T.near(C, val(t) * math.pi / 180, C.digits or 3))
    end
  end
  function T.stepkinds.degrees(C, w, arg)
    for _, s in ipairs(T.list(arg)) do
      local t = term(C, s)
      local r = t * E.new(180) / E.var("pi")
      local v = val(r)
      w.math(A.short(t, C.o) .. "\\cdot\\frac{180^\\circ}{\\pi}" .. (abs(v - math.floor(v + 0.5)) < 1e-9 and "=" or "\\approx ") .. T.gap(C, T.fixed(C, v, C.digits or 2) .. "^\\circ"))
    end
  end
  T.textknown.GrowthTable = ""
  function T.texts.GrowthTable(C, m, args)
    local f = T.read(C, args[1])
    local X = T.numbers(C, args[2])
    local r = { { T.math(T.var(f)) }, { T.math(f:label()) }, { T.say(C, "Differenz", "difference") }, { T.say(C, "Quotient", "quotient") } }
    for i, x in ipairs(X) do
      r[1][#r[1] + 1] = T.math(T.fixed(C, x, 4))
      r[2][#r[2] + 1] = T.math(T.fixed(C, f(x), C.digits or 2))
      if i > 1 then
        local d, q = f(x) - f(X[i - 1]), f(x) / f(X[i - 1])
        r[3][#r[3] + 1] = T.math(T.gap(C, (d >= 0 and "+" or "") .. T.fixed(C, d, C.digits or 2)))
        r[4][#r[4] + 1] = T.math(q == q and abs(q) < huge and T.gap(C, "\\cdot " .. T.fixed(C, q, C.digits or 2)) or "-")
      end
    end
    local n = #X
    local spec = "@{}l|*{" .. 2 * n .. "}{c@{\\hspace{0.35em}}}"
    local L = {}
    for i = 1, 2 do
      local c = { r[i][1] }
      for k = 2, n + 1 do c[k] = "\\multicolumn{2}{c}{" .. r[i][k] .. "}" end
      L[i] = table.concat(c, "&") .. (i == 1 and "\\\\\\hline\\rule{0pt}{2.6ex}" or "\\\\")
    end
    for i = 3, 4 do
      local c = { r[i][1], "" }
      for k = 2, n do c[#c + 1] = "\\multicolumn{2}{c}{\\footnotesize" .. r[i][k] .. "}" end
      L[i] = table.concat(c, "&") .. "\\\\"
    end
    return "\\begin{tabular}{" .. spec .. "}" .. table.concat(L) .. "\\end{tabular}"
  end
  T.textknown.Properties = "show"
  function T.texts.Properties(C, m, args)
    local f = T.read(C, args[1])
    local D, L = C.lang == "de", {}
    local x = T.var(f)
    local function put(key, de, en, v) L[#L + 1] = { key, D and de or en, v } end
    local iv = setmetatable({ form = "interval" }, { __index = C.o })
    local dom, _, cut = S.domain(f)
    local R0 = S.range(f)
    local function set(s) s = A.intervaltex(s, f.var, iv) return (s:gsub("^" .. x:gsub("%p", "%%%0") .. "\\in%s*", "")) end
    if cut then
      local L1 = {}
      for _, c in ipairs((select(2, S.domain(f)))) do L1[#L1 + 1] = A.short(c.t, C.o) .. (c.rel == "~=" and "\\neq 0" or c.rel == ">" and ">0" or "\\geq 0") end
      put("domain", "Definitionsbereich", "domain", T.math(table.concat(L1, ",\\;")))
    else put("domain", "Definitionsbereich", "domain", T.math(#dom == 1 and not dom[1].a and not dom[1].b and "\\mathbb{R}" or set(dom))) end
    local function full(s) return #s == 1 and not s[1].a and not s[1].b end
    put("range", "Wertebereich", "range", T.math(full(R0) and "\\mathbb{R}" or set(R0)))
    local Z = S.zeros(f)
    put("zeros", "Nullstellen", "zeros", (#Z == 0 and not Z.general) and T.say(C, "keine", "none") or T.math(T.solutions(C, Z, x, ",\\;")))
    local sy = S.symmetry(f)
    put("symmetry", "Symmetrie", "symmetry", sy == "even" and T.say(C, "achsensymmetrisch zur $y$-Achse", "symmetric about the $y$-axis") or sy == "odd" and T.say(C, "punktsymmetrisch zum Ursprung", "symmetric about the origin") or T.say(C, "keine zur $y$-Achse oder zum Ursprung", "none about the $y$-axis or the origin"))
    local per = S.period(f)
    if per then put("period", "Periode", "period", T.math(A.short(per, C.o)))
    else
      local up, down = {}, {}
      for _, v in ipairs((S.monotony(f))) do
        local q = { { a = v.a, b = v.b } }
        if v.a and f(v.xa) == f(v.xa) then q[1].ca = true end
        if v.b and f(v.xb) == f(v.xb) then q[1].cb = true end
        for _, z in ipairs { { "a", v.xa }, { "b", v.xb } } do for _, g in ipairs(S.gaps(f)) do if g.x == z[2] then q[1]["c" .. z[1]] = false end end end
        local target = v.s > 0 and up or v.s < 0 and down
        if target then target[#target + 1] = (full(q) and "\\mathbb{R}" or set(q)) end
      end
      if #up > 0 then put("monotony", "streng monoton wachsend", "strictly increasing", T.math(table.concat(up, ",\\;"))) end
      if #down > 0 then put("monotony", "streng monoton fallend", "strictly decreasing", T.math(table.concat(down, ",\\;"))) end
    end
    local r = { a = R0[1].a, b = R0[#R0].b }
    put("bounded", "Beschränktheit", "bounded", r.a and r.b and T.say(C, "beschränkt", "yes") or r.a and T.say(C, "nach unten beschränkt", "below") or r.b and T.say(C, "nach oben beschränkt", "above") or T.say(C, "unbeschränkt", "no"))
    local want = type(m.show) == "string" and T.D.set((m.show:gsub("[{}]", ""):gsub("%s*,%s*", ";")))
    local out = {}
    for _, v in ipairs(L) do if not want or want[v[1]] then out[#out + 1] = v[2] .. " & " .. (C.blank and "\\anaGap{" .. v[3] .. "}" or v[3]) end end
    return "\\begin{tabular}{@{}ll@{}}" .. table.concat(out, "\\\\") .. "\\end{tabular}"
  end
end
