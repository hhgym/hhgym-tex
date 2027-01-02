-- hhgym-analysis-derivative.lua -- Bibliothek derivative: Differenzenquotient, Tangente, Ableitungsfunktion
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
  local A, S, E, K, Eq, St, Cal = T.A, T.S, T.E, T.K, T.Eq, T.St, T.Cal
  local abs, max, min, huge = math.abs, math.max, math.min, math.huge
  local zero, one = E.new(0), E.new(1)
  local function term(C, s) local t, err = A.term(s, C.o) if not E.is(t) then T.fail(err or "'" .. tostring(s) .. "' ist keine Zahl") end return t end
  local function val(t, f) return E.value(t, f and f.sample or {}) end
  local function signed(s) return s:sub(1, 1) == "-" and s or "+" .. s end
  local function par(s) return s:sub(1, 1) == "-" and "\\left(" .. s .. "\\right)" or s end
  local function sum(s) return T.issum(s) and "\\left(" .. s .. "\\right)" or par(s) end
  T.signed, T.par, T.parsum = signed, par, sum
  -- Gerade durch (a, b) mit Steigung k als Funktion
  function T.lineat(f, a, b, k, name) return A.fromterm(k * (E.var(f.var) - a) + b, name, f.var, f.o) end

  ----------------------------------------------------------------------
  -- Bilder
  ----------------------------------------------------------------------
  local function slopebox(F, p, q, dx, dy)
    F:area("ana slope triangle area", { p, { q[1], p[2] }, q })
    F:line("ana slope triangle", p, { q[1], p[2] }, q)
    if dx then F:label { text = dx, name = "dx", x = (p[1] + q[1]) / 2, y = p[2], side = q[2] >= p[2] and "below" or "above", gap = 0.08, style = "ana point label" } end
    if dy then F:label { text = dy, name = "dy", x = q[1], y = (p[2] + q[2]) / 2, side = q[1] >= p[1] and "right" or "left", gap = 0.08, style = "ana point label" } end
  end
  local function labelled(F, l, p, q, text, name, style)
    local a, b = F:cm(p[1], p[2]), F:cm(q[1], q[2])
    if b[1] < a[1] then a, b = b, a end
    local pts = {}
    for k = 0, 20 do pts[k + 1] = { a[1] + (b[1] - a[1]) * k / 20, a[2] + (b[2] - a[2]) * k / 20 } end
    F:label { text = text, name = name, pts = pts, style = style or "ana label" }
  end
  -- Sekanten: letztes h kraeftig, die anderen blass
  T.known.Secant = "h;triangle;label;names;tangent"
  function T.cmd.Secant(F, m, args)
    local C = F.C
    local f = F:read(args[1])
    local X = T.list(args[2])
    local a = term(C, X[1])
    local x0, y0 = val(a), f(val(a))
    local H = {}
    if X[2] then H[1] = val(term(C, X[2])) - x0 else for _, s in ipairs(T.numbers(C, m.h and m.h ~= true and m.h or "1")) do H[#H + 1] = s end end
    F:fit(f)
    for _, h in ipairs(H) do local y = f(x0 + h) if y == y then F:see(min(x0, x0 + h) - 0.5, max(x0, x0 + h) + 0.5, min(y0, y), max(y0, y)) end end
    return function()
      F:graph(f)
      for i, h in ipairs(H) do
        F:next()
        local q = { x0 + h, f(x0 + h) }
        local last = i == #H
        if last and T.flag(m.triangle, #H == 1) then
          local num = m.triangle == "numbers"
          slopebox(F, { x0, y0 }, q, T.math(num and (T.brief(C, h)) or "h"), T.math(num and (T.brief(C, q[2] - y0)) or "f(x_0+h)-f(x_0)"))
        end
        local p1, p2 = F:extend({ x0, y0 }, q)
        if p1 then
          F:line(F:opt(last and "ana secant" or "ana pale secant", F.rest), p1, p2)
          if last and m.label and m.label ~= "none" then labelled(F, nil, p1, p2, m.label == true and T.math("s") or m.label == "slope" and T.math("m=" .. (T.brief(C, (q[2] - y0) / h))) or K.stripbraces(m.label), "s") end
        end
        F:point(q[1], q[2])
        if T.flag(m.names, #H == 1) and last then F:label { text = "$Q$", name = "Q", x = q[1], y = q[2], style = "ana point label" } end
      end
      if T.flag(m.tangent, #H > 1) then
        F:next()
        local k = f:diff()(x0)
        local p1, p2 = F:extend({ x0, y0 }, { x0 + 1, y0 + k })
        if p1 then F:line("ana tangent", p1, p2) labelled(F, nil, p1, p2, "$t$", "t") end
      end
      F:point(x0, y0)
      if T.flag(m.names, true) then F:label { text = "$P$", name = "P", x = x0, y = y0, style = "ana point label" } end
    end
  end
  T.known.Tangent = "label;length;triangle;coordinates;names"
  local function touching(kind)
    return function(F, m, args)
      local C = F.C
      local f = F:read(args[1])
      local L = {}
      for _, s in ipairs(T.list(args[2])) do
        local a = term(C, s)
        local x = val(a)
        local k = f:diff():at(a)
        local kv = f:diff()(x)
        if kv ~= kv or f(x) ~= f(x) then T.fail("an der Stelle " .. s .. " nicht differenzierbar") end
        L[#L + 1] = { a = a, x = x, y = f(x), yt = f:at(a), k = kv, kt = k }
      end
      F:fit(f)
      for _, p in ipairs(L) do F:see(p.x - 1, p.x + 1, p.y, p.y) end
      if kind == "normal" and not F:scene().m.equal then F:scene().m.equal = true end
      return function()
        F:graph(f)
        for i, p in ipairs(L) do
          F:next()
          local dx, dy = 1, p.k
          if kind == "normal" then dx, dy = -p.k, 1 end
          local far = m.length and m.length ~= true and T.num(C, m.length) / 2 or nil
          local a, b = F:extend({ p.x, p.y }, { p.x + dx, p.y + dy }, far)
          if T.flag(m.triangle) and kind == "tangent" then slopebox(F, { p.x, p.y }, { p.x + 1, p.y + p.k }, "$1$", T.math((T.brief(C, p.kt or p.k)))) end
          if a then
            F:line(F:opt(kind == "tangent" and "ana tangent" or "ana normal", F.rest), a, b)
            local base = (kind == "tangent" and "t" or "n")
            local n = base .. (#L > 1 and "_{" .. i .. "}" or "")
            local text
            if m.label == "none" or m.label == "false" then text = nil
            elseif m.label == "equation" then
              local g
              if kind == "normal" and p.k == 0 then text = T.math("x=" .. (T.brief(C, p.a)))
              else g = T.lineat(f, p.a, p.yt, kind == "tangent" and p.kt or -one / p.kt) text = T.math("y=" .. g:tex(C.o)) end
            elseif m.label == "slope" then text = T.math("m=" .. (T.brief(C, kind == "tangent" and p.kt or -1 / p.k)))
            elseif m.label and m.label ~= true then text = K.stripbraces(m.label)
            elseif not far then text = T.math(n) end
            if text then labelled(F, nil, a, b, text, n) end
          end
          F:point(p.x, p.y)
          if T.flag(m.names) or T.flag(m.coordinates) then
            local n = "P" .. (#L > 1 and "_{" .. i .. "}" or "")
            F:label { text = T.math(n .. (T.flag(m.coordinates) and T.pair(C, (T.brief(C, p.a)), (T.brief(C, p.yt or p.y))) or "")), name = n, x = p.x, y = p.y, style = "ana point label" }
          end
        end
      end
    end
  end
  T.cmd.Tangent = touching("tangent")
  T.known.Normal = T.known.Tangent
  T.cmd.Normal = touching("normal")
  -- Halbtangenten an einer Knickstelle
  T.known.OneSided = "label;length"
  function T.cmd.OneSided(F, m, args)
    local C = F.C
    local f = F:read(args[1])
    local a = term(C, args[2])
    local x = val(a)
    F:fit(f) F:see(x - 2, x + 2)
    return function()
      F:graph(f)
      T.dots(F, f)
      local y = f(x)
      for _, s in ipairs { -1, 1 } do
        F:next()
        local l = S.limit(f:diff(), { t = a, x = x }, s < 0 and "-" or "+", C.o)
        local y0 = S.limit(f, { t = a, x = x }, s < 0 and "-" or "+", C.o)
        y0 = y0.kind == "finite" and y0.x or y
        if l.kind == "finite" then
          local p, q = F:extend({ x, y0 }, { x + s, y0 + s * l.x }, { 0, m.length and m.length ~= true and T.num(C, m.length) / math.sqrt(F:size().ux ^ 2 + (l.x * F:size().uy) ^ 2) or huge })
          if p then
            F:line(s < 0 and "ana tangent" or "ana secant", p, q)
            if m.label ~= "none" then
              F:label { text = T.math("m_{" .. (s < 0 and "-" or "+") .. "}=" .. (T.brief(C, l.t or l.x))), name = s < 0 and "left" or "right", x = (p[1] + 2 * q[1]) / 3, y = (p[2] + 2 * q[2]) / 3, style = "ana point label" }
            end
          end
        end
      end
      F:point(x, y)
    end
  end
  -- dy und Fehler bei der linearen Naeherung
  T.known.Linearize = "label"
  function T.cmd.Linearize(F, m, args)
    local C = F.C
    local f = F:read(args[1])
    local x0, h = val(term(C, args[2])), val(term(C, args[3]))
    local y0, k, y1 = f(x0), f:diff()(x0), f(x0 + h)
    local t1 = y0 + k * h
    F:see(min(x0, x0 + h) - 0.6 * abs(h), max(x0, x0 + h) + 0.6 * abs(h), min(y0, y1, t1) - 0.4 * abs(t1 - y0) - 0.1, max(y0, y1, t1) + 0.3 * abs(t1 - y0) + 0.1)
    return function()
      F:graph(f)
      F:next()
      local p, q = F:extend({ x0, y0 }, { x0 + 1, y0 + k })
      F:line("ana tangent", p, q) labelled(F, nil, p, q, "$t$", "t")
      F:next()
      slopebox(F, { x0, y0 }, { x0 + h, t1 }, "$h$", "$f'(x_0)\\cdot h$")
      F:next()
      F:line("ana error", { x0 + h, t1 }, { x0 + h, y1 })
      F:point(x0, y0) F:point(x0 + h, y1) F:point(x0 + h, t1)
      if m.label ~= "none" then F:label { text = "$r(h)$", name = "r", x = x0 + h, y = (t1 + y1) / 2, side = "right", style = "ana point label" } end
    end
  end
  -- kurze Tangentenstuecke an vielen Stellen
  T.known.SlopeMarks = "length;label;dots"
  function T.cmd.SlopeMarks(F, m, args)
    local C = F.C
    local f = F:read(args[1])
    local X = T.numbers(C, args[2])
    F:fit(f)
    return function()
      F:graph(f)
      local d = f:diff()
      for i, x in ipairs(X) do
        if f(x) == f(x) and d(x) == d(x) then
          local a, b = F:extend({ x, f(x) }, { x + 1, f(x) + d(x) }, (T.num(C, m.length) or 1.2) / 2)
          if a then F:line(F:opt("ana tangent", F.rest), a, b) end
          F:point(x, f(x))
          if m.label == "slope" or m.label == true then
            F:label { text = math.abs(d(x)) < 1e-9 and "$0$" or T.math((T.brief(C, d:at(term(C, T.tidy(x))) or d(x)))), name = "m" .. i, x = x, y = f(x), style = "ana point label" }
          end
        end
      end
    end
  end
  -- f, f', f'' untereinander
  T.textknown.Compare = "orders;points;width;height;x;grid;verticals"
  function T.texts.Compare(C, m, args)
    local f = T.read(C, args[1])
    local n = T.numbers(C, m.orders or "0,1,2")
    local a, b = T.range(C, m.x)
    local x1, x2 = S.window(f)
    x1, x2 = T.num(C, a) or x1, T.num(C, b) or x2
    local V, seen = {}, {}
    if T.flag(m.verticals, true) then
      for _, L in ipairs { S.extrema(f, { from = x1, to = x2 }), S.inflections(f, { from = x1, to = x2 }) } do
        for _, p in ipairs(L) do local k = T.tidy(p.x) if not seen[k] and p.x > x1 and p.x < x2 and p.kind ~= "flat" then seen[k] = true V[#V + 1] = k end end
      end
    end
    local L = {}
    local g = f.name or "f"
    local src = args[1]
    if f.order > 0 then T.fail("Compare zeigt f und seine Ableitungen") end
    for i, k in ipairs(n) do
      local d = f:diff(k)
      local pts = k == 0 and "extrema,inflections" or k == 1 and "zeros,extrema" or "zeros"
      local inner = (#V > 0 and "\\anaVerticals{" .. table.concat(V, ",") .. "}" or "")
      if m.points ~= "none" and m.points ~= "false" then inner = inner .. "\\anaDraw[points={" .. pts .. "}, names=false" .. (i > 1 and ", label={" .. T.math(d:symbol()) .. "}" or ", label={" .. T.math(f:symbol()) .. "}") .. "]{" .. T.derived(f, k, src) .. "}"
      else inner = inner .. "\\anaDraw[label={" .. T.math(d:symbol()) .. "}]{" .. T.derived(f, k, src) .. "}" end
      L[i] = { m.grid and "grid" or "", inner }
    end
    return T.stack(C, m, L, x1, x2, "2.8")
  end
  -- Ableitung als Eingabe fuer einen weiteren Befehl
  function T.derived(f, k, src)
    if k == 0 then return src end
    if f.name and T.store[f.name] then return f.name .. ("'"):rep(k) end
    if f.piecewise then T.fail("bei abschnittsweisen Funktionen erst \\anaDefine benutzen") end
    return E.text(f:diff(k).t)
  end
  -- grafisches Ableiten: Steigungen oben ablesen, unten eintragen
  T.textknown.SlopeCurve = "curve;width;height;x;grid;length;label"
  function T.texts.SlopeCurve(C, m, args)
    local f = T.read(C, args[1])
    local a, b = T.range(C, m.x)
    local x1, x2 = S.window(f)
    x1, x2 = T.num(C, a) or x1, T.num(C, b) or x2
    local X = T.numbers(C, args[2])
    local d = f:diff()
    local P = {}
    for _, x in ipairs(X) do if d(x) == d(x) then P[#P + 1] = "(" .. T.tidy(x) .. "," .. T.tidy(d(x)) .. ")" end end
    local top = "\\anaVerticals{" .. table.concat(X, ",") .. "}\\anaSlopeMarks[" .. (m.length and "length=" .. m.length or "") .. (m.label and ",label=" .. (m.label == true and "slope" or m.label) or "") .. "]{" .. args[1] .. "}{" .. args[2] .. "}"
    local low = "\\anaVerticals{" .. table.concat(X, ",") .. "}"
    local curve = "\\anaDraw[ana series 2, label={\\textcolor{anasecond}{" .. T.math(d:symbol()) .. "}}]{" .. T.derived(f, 1, args[1]) .. "}"
    local pts = "\\anaPoint[ana point, draw=anasecond, fill=anasecond]{}{" .. table.concat(P) .. "}"
    low = low .. (T.flag(m.curve, true) and curve or "") .. pts
    local o = m.grid and "grid" or ""
    return T.stack(C, m, { { o, top }, { o, low } }, x1, x2, "3.5")
  end
  T.textknown.QuotientTable = "slope"
  function T.texts.QuotientTable(C, m, args)
    local f = T.read(C, args[1])
    local a = term(C, args[2])
    local x0 = val(a)
    local H = T.numbers(C, args[3])
    local r1, r2 = { "$h$" }, { "$\\dfrac{" .. f:symbol() .. "(" .. signed(A.short(a, C.o)):gsub("^%+", "") .. "+h)-" .. f:symbol() .. "(" .. A.short(a, C.o) .. ")}{h}$" }
    for _, h in ipairs(H) do
      r1[#r1 + 1] = T.math(T.fixed(C, h, 8))
      local q = (f(x0 + h) - f(x0)) / h
      r2[#r2 + 1] = T.math(q == q and T.gap(C, T.fixed(C, q, C.digits or 4)) or "-")
    end
    if T.flag(m.slope) then r1[#r1 + 1] = "$\\to 0$" r2[#r2 + 1] = T.math("\\to " .. (T.brief(C, f:diff():at(a) or f:diff()(x0)))) end
    return "\\renewcommand\\arraystretch{1.15}\\begin{tabular}{c|" .. ("c"):rep(#r1 - 1) .. "}" .. table.concat(r1, "&") .. "\\\\\\hline\\rule{0pt}{4.2ex}" .. table.concat(r2, "&") .. "\\end{tabular}"
  end

  ----------------------------------------------------------------------
  -- Rechenwege
  ----------------------------------------------------------------------
  local rules = { product = { "Produktregel:", "Product rule:" }, quotient = { "Quotientenregel:", "Quotient rule:" }, chain = { "Kettenregel:", "Chain rule:" } }
  -- oberste Regel mit u und v
  local function uv(C, w, f, d)
    local n = f.pieces[1].tree
    if f.order > 0 then n = T.Reader.parse(E.text(f.t), E.readoptions(C.o)) end
    local R0, x = T.Reader, T.var(f)
    local function ex(t) return E.parse(R0.lua(t), C.o) end
    local function row(name, t) local D = Cal.diff(t, f.var, 1, C.o) return name .. "&=" .. A.short(t, C.o) .. "&\\qquad " .. name:gsub("%(.*", "") .. "'(" .. (name:find("%(u") and "u" or x) .. ")&=" .. A.short(D, C.o), D end
    local function has(t) return E.has(ex(t), f.var) end
    if (n.op == "mul" or n.op == "div") and has(n.a) and has(n.b) then
      local u, v = ex(n.a), ex(n.b)
      local s1, du = row("u(" .. x .. ")", u)
      local s2, dv = row("v(" .. x .. ")", v)
      w.math("\\begin{aligned}" .. s1 .. "\\\\" .. s2 .. "\\end{aligned}")
      local function b(t) return sum(A.short(t, C.o)) end
      if n.op == "mul" then
        w.chain(d:label(), { "=u'(" .. x .. ")\\cdot v(" .. x .. ")+u(" .. x .. ")\\cdot v'(" .. x .. ")", "=" .. b(du) .. "\\cdot " .. b(v) .. "+" .. b(u) .. "\\cdot " .. b(dv), "=" .. A.short(d.t, C.o) })
      else
        w.chain(d:label(), { "=\\frac{u'(" .. x .. ")\\cdot v(" .. x .. ")-u(" .. x .. ")\\cdot v'(" .. x .. ")}{\\left(v(" .. x .. ")\\right)^2}",
          "=\\frac{" .. b(du) .. "\\cdot " .. b(v) .. "-" .. b(u) .. "\\cdot " .. b(dv) .. "}{" .. b(v) .. "^2}", "=" .. A.short(d.t, C.o) })
      end
      return true
    end
    local inner = n.op == "call" and #n.args == 1 and n.args[1] or n.op == "pow" and (has(n.a) and n.a or n.b)
    if inner and has(inner) and inner.op ~= "name" then
      local i = ex(inner)
      local outer = n.op == "call" and { op = "call", name = n.name, args = { { op = "name", name = "u" } } } or has(n.a) and { op = "pow", a = { op = "name", name = "u" }, b = n.b } or { op = "pow", a = n.a, b = { op = "name", name = "u" } }
      local g = ex(outer)
      local dg, di = Cal.diff(g, "u", 1, C.o), Cal.diff(i, f.var, 1, C.o)
      w.math("\\begin{aligned}u(" .. x .. ")&=" .. A.short(i, C.o) .. "&\\qquad u'(" .. x .. ")&=" .. A.short(di, C.o) .. "\\\\g(u)&=" .. A.short(g, C.o) .. "&g'(u)&=" .. A.short(dg, C.o) .. "\\end{aligned}")
      w.chain(d:label(), { "=g'(u(" .. x .. "))\\cdot u'(" .. x .. ")", "=" .. sum(A.short(E.subst(dg, { u = i }), C.o)) .. "\\cdot " .. sum(A.short(di, C.o)), "=" .. A.short(d.t, C.o) })
      return true
    end
  end
  T.stepnames["derivatives"] = "derivative"
  T.stepnames["rules"] = "derivative"
  function T.stepkinds.derivative(C, w, f, rest, m)
    local n = tonumber(rest) or 1
    for k = 1, n do
      if k > 1 then w.next() end
      local g, d = f:diff(k - 1), f:diff(k)
      if g.piecewise then
        if k == 1 then w.math(g:equation(C.o)) end
        w.math(d:label() .. "=" .. T.gap(C, d:tex(C.o)))
        w.text("An den Nahtstellen ist die Differenzierbarkeit einzeln zu prüfen.", "At the joints differentiability has to be checked separately.")
      else
        if k == 1 then w.math(g:equation(C.o)) end
        if not (m.method == "uv" and uv(C, w, g, d)) then
          local ok, L = pcall(Cal.diffsteps, T.source(g), f.var, C.o)
          if ok and L then
            for _, l in ipairs(L) do
              if rules[l.rule] then w.text(rules[l.rule][1], rules[l.rule][2]) w.math(l.tex) end
            end
          end
          w.math(d:label() .. "=" .. T.gap(C, A.short(d.t, C.o)))
        end
      end
    end
  end

  -- Ableitung ueber den Differenzenquotienten: quotient 1, quotient (allgemeine Stelle); method=h (Vorgabe) oder x
  local function fraction(t, v)                  -- t als Bruch zweier Polynome in v
    local P = E.poly(t, v)
    if P then return t, one end
    local ok, s = pcall(E.text, t)
    local n = T.Reader.parse(s, E.readoptions({}))
    local den = one
    local function walk(k)
      if type(k) ~= "table" then return end
      if k.op == "div" then den = den * E.parse(T.Reader.lua(k.b)) end
      walk(k.a) walk(k.b)
    end
    walk(n)
    local num = t * den
    if E.poly(num, v) and E.poly(den, v) then return num, den end
  end
  function T.stepkinds.quotient(C, w, f, rest, m)
    local o = C.o
    local a = rest ~= "" and term(C, rest) or E.var(f.var .. "_0")
    local function s(t) return A.short(t, o) end
    local as = s(a)
    local sy = f:symbol()
    if f.piecewise then T.fail("quotient: bei abschnittsweisen Funktionen hilft 'one-sided'") end
    local X = m.method == "x"
    local v = X and f.var or "h"
    local h = X and E.var(f.var) - a or E.var("h")
    local point = X and E.var(f.var) or a + E.var("h")
    local hs = X and f.var .. (val(a) == val(a) and a == zero and "" or signed(s(-a))) or "h"
    local arg = X and f.var or (a == zero and "h" or as .. "+h")
    local go = X and "\\lim_{" .. f.var .. "\\to " .. as .. "}" or "\\lim_{h\\to 0}"
    local f1, f0 = E.subst(f.t, { [f.var] = point }), E.subst(f.t, { [f.var] = a })
    local d = f:diff()
    local result = E.subst(d.t, { [f.var] = a })
    w.text("Differenzenquotient:", "Difference quotient:")
    local L = {}
    local function put(x) x = x:gsub("h%+" .. as:gsub("%p", "%%%0") .. "%f[^%w_{}]", as .. "+h") if L[#L] ~= x then L[#L + 1] = x end end
    local i1 = X and f:tex(o) or T.insert(C, f, point, arg) or s(f1)
    if f0:iszero() then put("=\\frac{" .. i1 .. "}{" .. hs .. "}") else put("=\\frac{" .. i1 .. "-" .. sum(s(f0)) .. "}{" .. hs .. "}") end
    local diff = f1 - f0
    local num, den = fraction(diff, v)
    local top = E.text(f.t)
    local fn = top:match("^(%a+)%(" .. f.var .. "%)$")
    if top:match("^e%^" .. f.var .. "$") then fn = "exp" end
    local limited
    if num and den == one then
      if not X then put("=\\frac{" .. E.tex(num, { main = "h" }) .. "}{h}") end
      local Q = (f1 - f0) / h
      if X then put("=\\frac{\\left(" .. hs .. "\\right)\\cdot " .. sum(s(Q)) .. "}{" .. hs .. "}") elseif s(Q):find("[%+%-]", 2) then put("=\\frac{h\\cdot\\left(" .. s(Q) .. "\\right)}{h}") end
      put("=" .. s(Q))
      limited = s(Q)
    elseif num then
      local nn = E.factortex and num
      put("=\\frac{" .. Cal.shorttex(num, { main = v }) .. "}{" .. sum(hs) .. "\\cdot " .. sum(s(den)) .. "}")
      local Q = diff / h
      put("=" .. s(Q))
      limited = s(Q)
    else
      local u = top:match("^sqrt%((.*)%)$")
      if u then
        local U = E.parse(u, o)
        local u1, u0 = E.subst(U, { [f.var] = point }), E.subst(U, { [f.var] = a })
        local r = s(f1) .. "+" .. s(f0)
        w.chain("\\frac{" .. f:label(arg) .. "-" .. f:label(as) .. "}{" .. hs .. "}", L)
        w.text("Erweitern mit $" .. r .. "$ (dritte binomische Formel):", "Multiply by $" .. r .. "$ (difference of two squares):")
        L = {}
        put("=\\frac{" .. s(u1) .. "-" .. sum(s(u0)) .. "}{" .. sum(hs) .. "\\cdot\\left(" .. r .. "\\right)}")
        local k = (u1 - u0) / h
        limited = "\\frac{" .. s(k) .. "}{" .. r .. "}"
        put("=" .. limited)
      elseif fn == "exp" and not X then
        put("=" .. s(f0) .. "\\cdot\\frac{\\mathrm{e}^{h}-1}{h}") limited = L[#L]:sub(2)
        w.chain("\\frac{" .. f:label(arg) .. "-" .. f:label(as) .. "}{" .. hs .. "}", L) L = {}
        w.text("Die Zahl $\\mathrm{e}$ ist so gewählt, dass $\\frac{\\mathrm{e}^{h}-1}{h}\\to 1$ für $h\\to 0$.", "The number $\\mathrm{e}$ is chosen such that $\\frac{\\mathrm{e}^{h}-1}{h}\\to 1$ as $h\\to 0$.")
      elseif (fn == "sin" or fn == "cos") and not X then
        local c1, c2 = s(E.apply("sin", a)), s(E.apply("cos", a))
        if a == zero then c1, c2 = "0", "1" end
        if fn == "sin" then put("=\\frac{" .. c1 .. "\\cdot\\cos(h)+" .. c2 .. "\\cdot\\sin(h)-" .. c1 .. "}{h}") limited = c1 .. "\\cdot\\frac{\\cos(h)-1}{h}+" .. c2 .. "\\cdot\\frac{\\sin(h)}{h}"
        else put("=\\frac{" .. c2 .. "\\cdot\\cos(h)-" .. c1 .. "\\cdot\\sin(h)-" .. c2 .. "}{h}") limited = c2 .. "\\cdot\\frac{\\cos(h)-1}{h}-" .. c1 .. "\\cdot\\frac{\\sin(h)}{h}" end
        put("=" .. limited)
        w.chain("\\frac{" .. f:label(arg) .. "-" .. f:label(as) .. "}{" .. hs .. "}", L) L = {}
        w.text("Für $h\\to 0$ gilt $\\frac{\\cos(h)-1}{h}\\to 0$ und $\\frac{\\sin(h)}{h}\\to 1$.", "As $h\\to 0$, $\\frac{\\cos(h)-1}{h}\\to 0$ and $\\frac{\\sin(h)}{h}\\to 1$.")
      elseif fn == "ln" and not X then
        put("=\\frac{1}{h}\\cdot\\ln\\left(1+\\frac{h}{" .. as .. "}\\right)")
        limited = "\\ln\\left(\\left(1+\\frac{h}{" .. as .. "}\\right)^{\\frac{1}{h}}\\right)" put("=" .. limited)
        w.chain("\\frac{" .. f:label(arg) .. "-" .. f:label(as) .. "}{" .. hs .. "}", L) L = {}
        w.text("Für $h\\to 0$ gilt $\\left(1+\\frac{h}{" .. as .. "}\\right)^{\\frac{1}{h}}\\to\\mathrm{e}^{\\frac{1}{" .. as .. "}}$.", "As $h\\to 0$, $\\left(1+\\frac{h}{" .. as .. "}\\right)^{\\frac{1}{h}}\\to\\mathrm{e}^{\\frac{1}{" .. as .. "}}$.")
      end
    end
    if #L > 0 then
      local blank = C.blank
      w.chain("\\frac{" .. f:label(arg) .. "-" .. f:label(as) .. "}{" .. hs .. "}", L)
    end
    w.next()
    w.text("Grenzwert:", "Limit:")
    w.math(d:label(as) .. "=" .. go .. (limited and (limited:find("[%+%-]", 2) and not limited:match("^\\frac%b{}%b{}$") and "\\left(" .. limited .. "\\right)" or limited) or "\\frac{" .. f:label(arg) .. "-" .. f:label(as) .. "}{" .. hs .. "}") .. "=" .. T.gap(C, s(result)))
  end
  -- mittlere Aenderungsrate: rate 1 3
  function T.stepkinds.rate(C, w, f, rest)
    local q = T.list((rest:gsub("%s+", ",")))
    if #q ~= 2 then T.fail("rate braucht zwei Stellen: rate 1 3") end
    local a, b = term(C, q[1]), term(C, q[2])
    local ya, yb = f:at(a), f:at(b)
    local function s(t) return A.short(t, C.o) end
    w.chain("\\frac{\\Delta y}{\\Delta " .. T.var(f) .. "}", { "=\\frac{" .. f:label(s(b)) .. "-" .. f:label(s(a)) .. "}{" .. s(b) .. "-" .. par(s(a)) .. "}", "=\\frac{" .. s(yb) .. "-" .. sum(s(ya)) .. "}{" .. s(b - a) .. "}", "=" .. s((yb - ya) / (b - a)) })
    local v = val((yb - ya) / (b - a))
    if not s((yb - ya) / (b - a)):match("^%-?[%d]+$") and not s((yb - ya) / (b - a)):match("^%-?\\frac{%d+}{%d+}$") then w.math(T.near(C, v, C.digits or 3)) end
  end
  -- kx+n, das x vorn
  local function line(C, k, n, x)
    if k:iszero() then return A.short(n, C.o) end
    return A.short(k * E.var(x), C.o) .. (n:iszero() and "" or signed(A.short(n, C.o)))
  end
  T.linetex = line
  local function slopeat(C, w, f, a)
    local function s(t) return A.short(t, C.o) end
    local d = f:diff()
    local y, k = f:at(a), d:at(a)
    if not (y and k) or #f.params == 0 and (val(k) ~= val(k)) then T.fail("an dieser Stelle gibt es keine Ableitung") end
    w.math("\\begin{aligned}" .. f:label(T.arg(s(a))) .. "&=" .. s(y) .. "\\\\" .. d:label() .. "&=" .. d:tex(C.o) .. "\\\\" .. d:label(T.arg(s(a))) .. "&=" .. T.gap(C, s(k)) .. "\\end{aligned}")
    return y, k
  end
  local function through(C, w, f, name, a, y, k)
    local function s(t) return A.short(t, C.o) end
    local x = T.var(f)
    w.chain(name .. "(" .. x .. ")", { "=" .. sum(s(k)) .. "\\cdot\\left(" .. x .. signed(s(-a)) .. "\\right)" .. signed(s(y)), "=" .. line(C, k, y - k * a, f.var) })
  end
  function T.stepkinds.tangent(C, w, f, rest)
    local function s(t) return A.short(t, C.o) end
    local p = rest:match("^from%s*(%b())$")
    local sl = rest:match("^slope%s+(.*)$")
    local d = f:diff()
    local x = T.var(f)
    if p then
      local q = K.splittop((p:sub(2, -2):gsub("|", ",")))
      local px, py = term(C, q[1]), term(C, q[2])
      w.text("Tangente im Punkt $B\\left(u\\mid " .. f:label("u") .. "\\right)$:", "Tangent at the point $B\\left(u\\mid " .. f:label("u") .. "\\right)$:")
      w.math("t(" .. x .. ")=" .. d:label("u") .. "\\cdot(" .. x .. "-u)+" .. f:label("u"))
      w.text("Sie soll durch $P" .. T.pair(C, s(px), s(py)) .. "$ gehen:", "It has to pass through $P" .. T.pair(C, s(px), s(py)) .. "$:")
      local u = E.var("u")
      local fu, du = E.subst(f.t, { [f.var] = u }), E.subst(d.t, { [f.var] = u })
      local g = A.fromterm(du * (px - u) + fu - py, nil, "u", f.o)
      w.math(s(py) .. "=" .. sum(s(du)) .. "\\cdot\\left(" .. s(px) .. "-u\\right)" .. signed(s(fu)))
      local L = T.zero(C, w, g, g, { left = A.short(du * (px - u) + fu - py, C.o) })
      if #L == 0 then w.text("Es gibt keine solche Tangente.", "There is no such tangent.") end
      for i, r in ipairs(L) do
        local t = r.t or E.new(r.x)
        w.next()
        local k = d:at(t)
        w.math("u_{" .. i .. "}=" .. (T.exact(C, r)) .. ":\\quad B_{" .. i .. "}" .. T.pair(C, (T.exact(C, r)), s(f:at(t))) .. ",\\quad t_{" .. i .. "}(" .. x .. ")=" .. T.gap(C, line(C, k, f:at(t) - k * t, f.var)))
      end
    elseif sl then
      local k = term(C, sl)
      w.text("Gesucht sind die Stellen mit $" .. d:label() .. "=" .. s(k) .. "$:", "Find the places with $" .. d:label() .. "=" .. s(k) .. "$:")
      local L = T.stepkinds.equation(C, w, d, E.text(k), {})
      if #L == 0 then w.text("Es gibt keine solche Tangente.", "There is no such tangent.") end
      for i, r in ipairs(L) do
        local t = r.t or E.new(r.x)
        w.next()
        w.math("t_{" .. i .. "}(" .. x .. ")=" .. T.gap(C, line(C, k, f:at(t) - k * t, f.var)) .. "\\quad\\text{" .. T.say(C, "in", "at") .. " }P_{" .. i .. "}" .. T.pair(C, (T.exact(C, r)), s(f:at(t))))
      end
    else
      for i, q in ipairs(T.list(rest)) do
        if i > 1 then w.next() end
        local a = term(C, q)
        local y, k = slopeat(C, w, f, a)
        w.next()
        through(C, w, f, "t", a, y, k)
      end
    end
  end
  function T.stepkinds.normal(C, w, f, rest)
    local a = term(C, rest)
    local y, k = slopeat(C, w, f, a)
    w.next()
    if k:iszero() then w.text("Die Tangente ist waagerecht, die Normale also senkrecht:", "The tangent is horizontal, so the normal is vertical:") w.math(T.var(f) .. "=" .. T.gap(C, A.short(a, C.o))) return end
    w.math("m_n=-\\frac{1}{" .. f:diff():label(T.arg(A.short(a, C.o))) .. "}=" .. T.gap(C, A.short(-one / k, C.o)))
    through(C, w, f, "n", a, y, -one / k)
  end
  -- Steigungswinkel an einer Stelle, Schnittwinkel mit g(x)=..
  function T.stepkinds.angle(C, w, f, rest)
    local function deg(v) return T.fixed(C, math.deg(v), C.digits or 2) .. "^\\circ" end
    local ok, t = pcall(term, C, rest)
    if ok and t and not E.has(t, f.var) then
      local _, k = slopeat(C, w, f, t)
      w.next()
      local v = math.atan(val(k))
      w.math("\\tan(\\alpha)=" .. f:diff():label(T.arg(A.short(t, C.o))) .. "=" .. A.short(k, C.o) .. "\\quad\\Rightarrow\\quad\\alpha=\\arctan" .. "\\left(" .. A.short(k, C.o) .. "\\right)" .. (abs(math.deg(v) - math.floor(math.deg(v) + 0.5)) < 1e-9 and "=" or "\\approx ") .. T.gap(C, deg(v)))
      return
    end
    local L, g = T.stepkinds.equation(C, w, f, rest, {})
    g = g or T.read(C, rest)
    local gn = g.name and g.name ~= f.name and g or A.fromterm(g.t, "g", g.var, g.o)
    if #L == 0 then w.text("Die Graphen schneiden sich nicht.", "The graphs do not intersect.") end
    local df, dg = f:diff(), gn:diff()
    for i, p in ipairs(L) do
      w.next()
      local m1, m2 = df(p.x), dg(p.x)
      local a = p.t and T.arg(A.short(p.t, C.o)) or T.fixed(C, p.x, 3)
      local function k(d) return p.t and A.short(d:at(p.t), C.o) or T.fixed(C, d(p.x), 3) end
      w.math("m_1=" .. df:label(a) .. "=" .. k(df) .. ",\\qquad m_2=" .. dg:label(a) .. "=" .. k(dg))
      local d = abs(math.atan(m1) - math.atan(m2))
      w.math("\\left|\\arctan(m_1)-\\arctan(m_2)\\right|\\approx " .. (d > math.pi / 2 and deg(d) or T.gap(C, deg(d))))
      if d > math.pi / 2 then w.text("Schnittwinkel ist der spitze Winkel:", "The angle of intersection is the acute one:") w.math("\\alpha\\approx 180^\\circ-" .. deg(d) .. "=" .. T.gap(C, deg(math.pi - d))) end
    end
  end
  -- Ableitung der Umkehrfunktion an der Stelle y0
  T.stepnames["inverse derivative"] = "inversederivative"
  function T.stepkinds.inversederivative(C, w, f, rest)
    local function s(t) return A.short(t, C.o) end
    local d, x = f:diff(), T.var(f)
    w.math("\\left(" .. f:symbol() .. "^{-1}\\right)'(y)=\\frac{1}{" .. d:label() .. "}\\quad\\text{" .. T.say(C, "mit", "with") .. " }y=" .. f:label() .. ",\\;" .. d:label() .. "\\neq 0")
    if rest ~= "" then
      local y = term(C, rest)
      local L = S.common(f, A.fromterm(y, nil, f.var, f.o), C.range)
      if #L ~= 1 then T.fail("die Gleichung f(x)=" .. rest .. " hat nicht genau eine Loesung im Bereich; x=a:b angeben") end
      if not L[1].t then                     -- Stelle nur gerundet bekannt
        local x0, k = L[1].x, d(L[1].x)
        local xs, ks = T.fixed(C, x0, C.digits or 4), T.fixed(C, k, C.digits or 4)
        w.math(f:label() .. "=" .. s(y) .. "\\;\\Leftrightarrow\\;" .. x .. "\\approx " .. xs .. ",\\qquad " .. d:label() .. "=" .. s(d.t) .. ",\\qquad " .. d:label(xs) .. "\\approx " .. ks)
        w.math("\\left(" .. f:symbol() .. "^{-1}\\right)'(" .. s(y) .. ")\\approx\\frac{1}{" .. ks .. "}\\approx " .. T.gap(C, T.fixed(C, 1 / k, C.digits or 4)))
        return
      end
      local a = L[1].t or E.new(L[1].x)
      w.math(f:label(T.arg(s(a))) .. "=" .. s(y) .. ",\\qquad " .. d:label() .. "=" .. s(d.t) .. ",\\qquad " .. d:label(T.arg(s(a))) .. "=" .. s(d:at(a)))
      w.math("\\left(" .. f:symbol() .. "^{-1}\\right)'(" .. s(y) .. ")=\\frac{1}{" .. d:label(T.arg(s(a))) .. "}=" .. T.gap(C, s(one / d:at(a))))
    elseif f.t then
      local g = T.inverse and select(1, T.inverse(C, f, C.range.from, C.range.to))
      w.math(d:label() .. "=" .. s(d.t))
      if g then w.math("\\left(" .. f:symbol() .. "^{-1}\\right)'(" .. x .. ")=\\frac{1}{" .. d:label(f:symbol() .. "^{-1}(" .. x .. ")") .. "}=" .. T.gap(C, s(g:diff().t))) end
    end
  end
  -- einseitige Ableitungen nach Definition
  T.stepnames["one-sided"] = "onesided"
  function T.stepkinds.onesided(C, w, f, rest)
    local a = term(C, rest)
    local x0 = val(a)
    local x, as = T.var(f), A.short(a, C.o)
    local fa = f:at(a)
    if not fa then T.fail("an der Stelle " .. rest .. " nicht definiert") end
    local R0 = {}
    for i, side in ipairs { "-", "+" } do
      if i > 1 then w.next() end
      local eps = side == "-" and -1e-7 or 1e-7
      local p = f:piece(x0 + eps * max(1, abs(x0)))
      local r
      w.text(side == "-" and "Von links:" or "Von rechts:", side == "-" and "From the left:" or "From the right:")
      if p then
        local t = p.t
        if E.text(t):find("abs%(") then           -- Betrag auf dieser Seite aufloesen
          local src = E.text(t):gsub("abs(%b())", function(b)
            local inner = E.parse(b:sub(2, -2), C.o)
            return E.value(inner, { [f.var] = x0 + 1e-5 * (side == "-" and -1 or 1) }) < 0 and "(-" .. b .. ")" or b
          end)
          t = E.parse(src, C.o)
        end
        local q = (t - fa) / (E.var(f.var) - a)
        r = Cal.limit(q, f.var, a, side, C.o)
        local mid = E.text(q):find("/") and not E.poly(q, f.var) and "" or "=\\lim_{" .. x .. "\\to " .. as .. side .. "}" .. sum(A.short(q, C.o))
        local num = A.short(t, C.o) .. (fa:iszero() and "" or "-" .. sum(A.short(fa, C.o)))
        w.math("\\lim_{" .. x .. "\\to " .. as .. side .. "}\\frac{" .. f:label() .. "-" .. f:label(as) .. "}{" .. x .. (a:iszero() and "" or signed(A.short(-a, C.o))) .. "}=\\lim_{" .. x .. "\\to " .. as .. side .. "}\\frac{" .. num .. "}{" .. x .. (a:iszero() and "" or signed(A.short(-a, C.o))) .. "}" .. mid .. "=" .. T.gap(C, Cal.limittex and T.limitvalue(C, r) or "?"))
      end
      R0[i] = r
    end
    w.next()
    local l, r = R0[1], R0[2]
    if l and r and l.kind == "finite" and r.kind == "finite" then
      local same = abs((l.x or val(l.t)) - (r.x or val(r.t))) < 1e-9
      if same then w.text("Beide Grenzwerte stimmen überein, also ist $" .. f:symbol() .. "$ an der Stelle $" .. as .. "$ differenzierbar mit $" .. f:diff():label(as) .. "=" .. T.limitvalue(C, l) .. "$.",
          "Both limits agree, so $" .. f:symbol() .. "$ is differentiable at $" .. as .. "$ with $" .. f:diff():label(as) .. "=" .. T.limitvalue(C, l) .. "$.")
      else w.text("Die Grenzwerte sind verschieden, also ist $" .. f:symbol() .. "$ an der Stelle $" .. as .. "$ nicht differenzierbar.", "The limits differ, so $" .. f:symbol() .. "$ is not differentiable at $" .. as .. "$.") end
    else w.text("Mindestens ein Grenzwert existiert nicht, also ist $" .. f:symbol() .. "$ an der Stelle $" .. as .. "$ nicht differenzierbar.", "At least one limit does not exist, so $" .. f:symbol() .. "$ is not differentiable at $" .. as .. "$.") end
  end
  -- lineare Naeherung: approximation 4 0.1
  T.stepnames["linear approximation"] = "approximation"
  function T.stepkinds.approximation(C, w, f, rest)
    local q = T.list((rest:gsub("%s+", ",")))
    if #q ~= 2 then T.fail("approximation braucht Stelle und h: approximation 4 0.1") end
    local a, h = term(C, q[1]), term(C, q[2])
    local function s(t) return A.short(t, C.o) end
    local function dec(v) return T.fixed(C, v, C.digits or 4) end
    local y, k = slopeat(C, w, f, a)
    w.next()
    local hs = dec(val(h))
    w.chain(f:label(T.fixed(C, val(a) + val(h), 6)), { "\\approx " .. f:label(s(a)) .. "+" .. f:diff():label(s(a)) .. "\\cdot h", "=" .. s(y) .. "+" .. sum(s(k)) .. "\\cdot " .. par(hs), (abs(val(y + k * h) * 1e4 - math.floor(val(y + k * h) * 1e4 + 0.5)) < 1e-6 and "=" or "\\approx ") .. dec(val(y + k * h)) })
    w.text("Genauer Wert: $" .. f:label(T.fixed(C, val(a) + val(h), 6)) .. T.near(C, f(val(a) + val(h)), (C.digits or 4) + 2) .. "$.", "Exact value: $" .. f:label(T.fixed(C, val(a) + val(h), 6)) .. T.near(C, f(val(a) + val(h)), (C.digits or 4) + 2) .. "$.")
  end
end
