-- hhgym-analysis-families.lua -- Bibliothek families: Scharen, Ortskurven, Funktionen aus Bedingungen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
  T.need("discussion")
  local A, S, E, K, Eq, St, Cal = T.A, T.S, T.E, T.K, T.Eq, T.St, T.Cal
  local Lin = require("hhgym-cas-linalg")
  local abs, max, min, huge = math.abs, math.max, math.min, math.huge
  local zero, one = E.new(0), E.new(1)
  local signed, sum = T.signed, T.parsum
  local function term(C, s) local t, err = A.term(s, C.o) if not E.is(t) then T.fail(err or "'" .. tostring(s) .. "' ist keine Zahl") end return t end
  local function with(C, s, a, v, t)             -- Schar mit Wert
    local o = setmetatable({ values = { [a] = v } }, { __index = C.o })
    if C.o.values then for k, q in pairs(C.o.values) do if k ~= a then o.values[k] = q end end end
    o.terms = { [a] = t or E.new(v) }
    return T.read({ o = o, lang = C.lang }, s)
  end
  T.with = with
  local function style(i, n)
    return n > 6 and "ana pale curve" or "ana curve, ana series " .. ((i - 1) % 6 + 1)
  end
  T.known.Family = "label;points;gradient"
  function T.cmd.Family(F, m, args)
    local C = F.C
    local a = K.trim(args[2])
    local V = {}
    for _, s in ipairs(args[3]:find("%.%.%.") and T.numbers(C, args[3]) or T.list(args[3])) do local t = term(C, type(s) == "number" and T.tidy(s) or s) V[#V + 1] = { t = t, v = E.value(t, {}) } end
    local L = {}
    for i, v in ipairs(V) do L[i] = with(C, args[1], a, v.v, v.t) F:fit(L[i]) end
    return function()
      for i, f in ipairs(L) do
        if i > 1 then F:next() end
        local st = style(i, #L)
        if m.gradient then st = "ana curve, draw=anasecond!" .. math.floor(100 * (i - 1) / max(1, #L - 1) + 0.5) .. "!anacolor" end
        local text
        if m.label ~= "none" and m.label ~= "false" then
          text = m.label == "equation" and T.math("y=" .. f:tex(C.o)) or T.math(A.nametex(a) .. "=" .. (T.brief(C, V[i].t)))
          if #L > 6 and i ~= 1 and i ~= #L and m.label == nil then text = nil end
        end
        F:curve(f, { style = F:opt(st, F.rest), label = text, name = a .. "=" .. T.tidy(V[i].v), labelstyle = "ana label" .. (#L <= 6 and not m.gradient and ", ana series label " .. ((i - 1) % 6 + 1) or "") })
        if m.points then F.m = setmetatable({ names = "false" }, { __index = m }) T.marks(F, f, T.list(m.points)) F.m = m end
      end
    end
  end
  -- Ortskurve der besonderen Punkte
  local words = { extrema = true, maxima = true, minima = true, inflections = true, saddles = true }
  local function special(C, f, kind)
    local L = T.special(f, kind, {})
    return L or T.fail("Ortskurve: " .. tostring(kind) .. " unbekannt (extrema, maxima, minima, inflections, saddles)")
  end
  local function locus(C, s, a, kind)            -- { { xt, yt, gs = Formel(en) y = g(x) } }
    local f = T.read(C, s)
    if not f.params[1] then T.fail("die Funktion hat keinen Parameter") end
    local L = {}
    for _, p in ipairs(special(C, f, kind)) do
      if p.t and p.yt then
        local q = { p = p, x = p.t, y = p.yt }
        if E.has(p.t, a) then
          local sol = Eq.solve(E.text(p.t) .. "=x", a, C.o)
          local R0 = {}
          for _, c in ipairs(sol or {}) do for _, z in ipairs(c.solutions or {}) do if z.t then R0[#R0 + 1] = z.t end end end
          q.as = R0
          -- Zweig passend zum Probewert
          local v = f.sample[a]
          for _, t in ipairs(R0) do local u = E.value(t, { x = p.x }) if abs(u - v) < 1e-6 then q.at = t end end
          q.at = q.at or R0[1]
          if q.at then q.g = E.subst(p.yt, { [a] = q.at }) end
        end
        L[#L + 1] = q
      end
    end
    return L, f
  end
  T.known.Locus = "label;values;parameter"
  function T.cmd.Locus(F, m, args)
    local C = F.C
    local a = K.trim(args[2])
    local kind = K.trim(args[3])
    local L, f = locus(C, args[1], a, kind)
    if #L == 0 then T.fail("keine Punkte gefunden") end
    return function()
      local x1, x2 = F:window()
      for _, q in ipairs(L) do
        if q.g then
          local g = A.fromterm(q.g, nil, "x", { sample = {} })
          local p, r
          -- Grenzen, wenn der Parameter nur positiv ist
          local from, to
          for _, n in ipairs(C.o.positive or {}) do if n == a then
            local lo, hi
            for i = 0, 400 do local x = x1 + (x2 - x1) * i / 400 if E.value(q.at, { x = x }) > 0 then lo, hi = lo or x, x end end
            from, to = lo, hi
          end end
          F:curve(g, { style = F:opt("ana locus", F.rest), from = from, to = to, label = m.label ~= "none" and T.math(m.label and m.label ~= true and K.stripbraces(m.label) or "y=" .. A.short(q.g, C.o)) or nil, name = "locus", labelstyle = "ana label, text=anasecond" })
        elseif not E.has(q.x, a) then            -- senkrechte Gerade
          local _, _, y1, y2 = F:window()
          F:line("ana locus", { q.p.x, y1 }, { q.p.x, y2 })
        end
        for _, v in ipairs(T.numbers(C, m.parameter)) do
          local x, y = E.value(q.x, { [a] = v }), E.value(q.y, { [a] = v })
          F:point(x, y, "ana locus point")
        end
      end
    end
  end
  T.stepnames["locus"] = "locus"
  function T.stepkinds.locus(C, w, f, rest)
    local kind, a = rest:match("^(%a+)%s*(%a*)$")
    a = a ~= "" and a or f.params[1]
    if not a then T.fail("locus: die Funktion hat keinen Parameter") end
    local src = f.pieces[1].src
    local L = {}
    local function s(t) return A.short(t, C.o) end
    local an = A.nametex(a)
    local word = { extrema = { "Extrempunkte", "extreme points" }, maxima = { "Hochpunkte", "maxima" }, minima = { "Tiefpunkte", "minima" }, inflections = { "Wendepunkte", "points of inflection" }, saddles = { "Sattelpunkte", "saddle points" } }
    local wd = word[kind] or T.fail("locus: extrema, maxima, minima, inflections oder saddles angeben")
    local Q = locus({ o = C.o, lang = C.lang }, f:label() .. "=" .. src, a, kind)
    if #Q == 0 then w.text("Es gibt keine " .. wd[1] .. ".", "There are no " .. wd[2] .. ".") return end
    local first = true
    for _, q in ipairs(Q) do
      if not first then w.next() end
      first = false
      w.text(wd[1] .. " der Schar: $P_{" .. an .. "}" .. T.pair(C, s(q.x), s(q.y)) .. "$", wd[2]:gsub("^%l", string.upper) .. " of the family: $P_{" .. an .. "}" .. T.pair(C, s(q.x), s(q.y)) .. "$")
      if not E.has(q.x, a) then
        if E.has(q.y, a) then w.text("Die Stelle hängt nicht von $" .. an .. "$ ab, die Punkte liegen auf der Geraden $x=" .. s(q.x) .. "$.", "The place does not depend on $" .. an .. "$, the points lie on the line $x=" .. s(q.x) .. "$.")
        else w.text("Dieser Punkt ist allen Graphen gemeinsam.", "All graphs have this point in common.") end
      elseif q.at then
        w.text("Die Gleichung für $x$ nach $" .. an .. "$ auflösen und in $y$ einsetzen:", "Solve the equation for $x$ for $" .. an .. "$ and insert it into $y$:")
        w.math("x=" .. s(q.x) .. "\\;\\Leftrightarrow\\;" .. an .. "=" .. s(q.at))
        w.chain("y", { "=" .. s(q.y), "=" .. s(q.g) })
      else w.text("Nach $" .. an .. "$ lässt sich hier nicht auflösen; die Ortskurve ist als Kurve mit Parameter gegeben.", "This cannot be solved for $" .. an .. "$; the locus is given as a parametric curve.") end
    end
  end
  T.stepnames["common points"] = "common"
  function T.stepkinds.common(C, w, f, rest)
    local a = rest ~= "" and rest or f.params[1]
    if not a then T.fail("common points: die Funktion hat keinen Parameter") end
    local an = A.nametex(a)
    local function s(t) return A.short(t, C.o) end
    local function fam(v) return "f_{" .. v .. "}(" .. T.var(f) .. ")" end
    w.text("Gemeinsame Punkte hängen nicht vom Parameter ab. Für $" .. an .. "_1\\neq " .. an .. "_2$:", "Common points do not depend on the parameter. For $" .. an .. "_1\\neq " .. an .. "_2$:")
    w.math(fam(an .. "_1") .. "=" .. fam(an .. "_2"))
    local P, n = E.poly(f.t, a)
    if P and n == 1 then
      w.math("\\Leftrightarrow\\;(" .. an .. "_1-" .. an .. "_2)\\cdot" .. sum(s(P[1])) .. "=0\\;\\Leftrightarrow\\;" .. s(P[1]) .. "=0")
      local g = A.fromterm(P[1], nil, f.var, f.o)
      local L = S.zeros(g, {})
      if #L == 0 then w.text("Es gibt keinen gemeinsamen Punkt.", "There is no common point.") return end
      w.math(T.solutions(C, L, T.var(f)))
      w.next()
      local Q = {}
      for i, p in ipairs(L) do local y = f:at(p.t or E.new(p.x)) Q[i] = "P" .. (#L > 1 and "_{" .. i .. "}" or "") .. T.pair(C, (T.exact(C, p)), s(y)) end
      w.text("Alle Graphen der Schar gehen durch", "All graphs of the family pass through")
      w.math(T.gap(C, table.concat(Q, ",\\quad ")))
    else
      local b = a .. "_2"
      local d = f.t - E.subst(f.t, { [a] = E.var("b") })
      local L = Eq.solve(E.text(d) .. "=0", f.var, C.o)
      local Q = {}
      for _, c in ipairs(L or {}) do for _, z in ipairs(c.solutions or {}) do if z.t and not E.has(z.t, a) and not E.has(z.t, "b") then Q[#Q + 1] = z.t end end end
      local seen, R0 = {}, {}
      for _, t in ipairs(Q) do if not seen[E.text(t)] then seen[E.text(t)] = true R0[#R0 + 1] = T.pair(C, s(t), s(f:at(t))) end end
      if #R0 == 0 then w.text("Es gibt keinen gemeinsamen Punkt.", "There is no common point.") else w.text("Alle Graphen der Schar gehen durch", "All graphs of the family pass through") w.math(T.gap(C, "P" .. table.concat(R0, ",\\; P"))) end
    end
  end
  -- Fallunterscheidung nach dem Vorzeichen: cases extrema, cases zeros
  function T.stepkinds.cases(C, w, f, rest, m)
    local a = f.params[1] or T.fail("cases: die Funktion hat keinen Parameter")
    local kind = T.stepnames[rest] or rest
    if not T.stepkinds[kind] then T.fail("cases: Rechenweg '" .. rest .. "' unbekannt") end
    local an = A.nametex(a)
    local src = f:label() .. "=" .. f.pieces[1].src
    for i, c in ipairs { { "<0", -1.7 }, { "=0", 0 }, { ">0", 1.7 } } do
      if i > 1 then w.next() end
      w.head("$" .. an .. c[1] .. "$")
      local g
      if c[2] == 0 then g = with(C, src, a, 0)
      else g = A.read(src, setmetatable({ sample = { [a] = c[2] }, positive = c[2] > 0 and { a } or {} }, { __index = C.o })) end
      if not g then w.text("Der Term ist nicht definiert.", "The term is undefined.")
      else
        local ok, err = pcall(T.stepkinds[kind], setmetatable({ o = g.o, quiet = true }, { __index = C }), w, g, "", m)
        if not ok then if type(err) ~= "table" then error(err, 0) end w.text(err[1]) end
      end
    end
  end

  ----------------------------------------------------------------------
  -- Funktion aus Bedingungen
  ----------------------------------------------------------------------
  local letters = { "a", "b", "c", "d", "e_1", "k", "m", "p" }
  local degrees = { linear = 1, quadratic = 2, cubic = 3, quartic = 4, quintic = 5 }
  local function ansatz(C, s)
    s = K.trim(s)
    local mode, n
    local head = s:match("^(%a+)")
    if degrees[s] then n = degrees[s]
    elseif s:match("^degree%s+%d+$") then n = tonumber(s:match("%d+"))
    elseif s:match("^even%s+%d+$") or s:match("^odd%s+%d+$") then mode, n = s:match("^(%a+)%s+(%d+)$") n = tonumber(n) end
    if n then
      local P, j = {}, 0
      for k = n, 0, -1 do
        if not mode or (mode == "even") == (k % 2 == 0) then
          j = j + 1
          P[#P + 1] = letters[j] .. (k > 1 and "*x^" .. k or k == 1 and "*x" or "")
        end
      end
      s = "f(x)=" .. table.concat(P, "+")
    end
    local f, err = A.read(s, C.o)
    if not f then T.fail(err) end
    if #f.params == 0 then T.fail("der Ansatz enthaelt keine Unbekannten") end
    local V = {}
    for i, p in ipairs(f.params) do V[p] = 1 + 0.3 * i end
    f = A.read(s, setmetatable({ sample = V }, { __index = C.o }))
    -- Unbekannte in der Reihenfolge des Terms
    local src = f.pieces[1].src
    local L = {}
    for _, p in ipairs(f.params) do L[#L + 1] = { p, src:find("%f[%a]" .. p:gsub("%p", "%%%0") .. "%f[^%w_]") or 1e9 } end
    table.sort(L, function(p, q) return p[2] < q[2] end)
    for i, p in ipairs(L) do L[i] = p[1] end
    return f, L
  end
  -- Bedingungen -> { { text, order, x, y | integral } }
  local function conditions(C, f, s)
    local L = {}
    local function pt(r) local q = K.splittop((r:gsub("|", ","))) return term(C, q[1]), q[2] and term(C, q[2]) end
    local function add(q) L[#L + 1] = q end
    for _, c in ipairs(K.splittop(s, ";")) do
      c = K.trim(c)
      if c ~= "" then
        local strokes, x, y = c:match("^%a('*)%((.-)%)%s*=%s*(.+)$")
        local word, r = c:match("^([%a%s]-)%s*%((.*)%)$")
        local ia, ib, iv = c:match("^int%((.-),(.-)%)%s*=%s*(.+)$")
        if ia then add { int = { term(C, ia), term(C, ib) }, y = term(C, iv) }
        elseif x then add { order = #strokes, x = term(C, x), y = term(C, y) }
        elseif word == "point" then local a, b = pt(r) add { order = 0, x = a, y = b }
        elseif word == "zero" then add { order = 0, x = (pt(r)), y = zero }
        elseif word == "extremum" or word == "maximum" or word == "minimum" then
          local a, b = pt(r)
          if b then add { order = 0, x = a, y = b } end
          add { order = 1, x = a, y = zero, check = word }
        elseif word == "inflection" then local a, b = pt(r) if b then add { order = 0, x = a, y = b } end add { order = 2, x = a, y = zero, check = word }
        elseif word == "saddle" then local a, b = pt(r) if b then add { order = 0, x = a, y = b } end add { order = 1, x = a, y = zero } add { order = 2, x = a, y = zero, check = word }
        elseif word == "tangent" then
          local q = K.splittop(r)
          local a = term(C, q[1])
          local g = T.read(C, q[2] or T.fail("tangent (Stelle, Gerade)"))
          add { order = 0, x = a, y = g:at(a) } add { order = 1, x = a, y = g:diff():at(a) }
        else T.fail("Bedingung '" .. c .. "' nicht lesbar") end
      end
    end
    return L
  end
  local function determine(C, head, s)
    local f, U = ansatz(C, head)
    local L = conditions(C, f, s)
    local M = {}
    for i, c in ipairs(L) do
      local t
      if c.int then
        local F = T.I and T.primitive(C, f) or (function() T.need("integral") return T.primitive(C, f) end)()
        if not F then T.fail("keine Stammfunktion zum Ansatz") end
        t = E.subst(F.t, { [f.var] = c.int[2] }) - E.subst(F.t, { [f.var] = c.int[1] })
      else t = E.subst(f:diff(c.order).t, { [f.var] = c.x }) end
      c.left = t
      local row, rest = {}, t
      for j, u in ipairs(U) do
        local k = Cal.diff(t, u, 1)
        for _, v in ipairs(U) do if E.has(k, v) then T.fail("das Gleichungssystem ist nicht linear in den Unbekannten") end end
        row[j] = k
        rest = rest - k * E.var(u)
      end
      row[#U + 1] = c.y - rest
      M[i] = row
    end
    local r = Lin.system(M, #U)
    local g
    if r.kind == "unique" then
      local V = {}
      for j, u in ipairs(U) do V[u] = E.new(r.x[j]) end
      g = A.fromterm(E.subst(f.t, V), f.name or "f", f.var, { store = C.o.store, lang = C.lang })
    end
    return f, U, L, r, g
  end
  T.known.Determine = "label;points"
  function T.cmd.Determine(F, m, args)
    local C = F.C
    local _, _, L, r, g = determine(C, args[1], args[2])
    if not g then T.fail(r.kind == "none" and "die Bedingungen widersprechen sich" or "die Bedingungen legen die Funktion nicht eindeutig fest") end
    F:fit(g)
    for _, c in ipairs(L) do if c.x then local x = E.value(c.x, {}) F:see(x - 1, x + 1, g(x) - 0.5, g(x) + 0.5) end end
    return function()
      F:curve(g, { style = F:opt("ana curve", F.rest), label = m.label ~= "none" and T.math(m.label == "equation" and "y=" .. g:tex(C.o) or "f") or nil, name = "f" })
      local done = {}
      for _, c in ipairs(L) do
        if c.x then
          local x = E.value(c.x, {})
          if c.order == 1 then
            local k = g:diff()(x)
            local p, q = F:extend({ x, g(x) }, { x + 1, g(x) + k }, 0.7)
            if p then F:line("ana tangent", p, q) end
          end
          if not done[T.tidy(x)] then
            done[T.tidy(x)] = true
            F:point(x, g(x))
            if T.flag(m.points, true) then F:label { text = T.math(T.pair(C, (T.brief(C, c.x)), (T.brief(C, g:at(c.x))))), name = T.tidy(x), x = x, y = g(x), style = "ana point label" } end
          end
        end
      end
    end
  end
  T.stepkinds["conditions!"] = true
  function T.stepkinds.conditions(C, w, head, rest)
    local f, U, L, r, g = determine(C, head, rest)
    local function s(t) return A.short(t, C.o) end
    local x = T.var(f)
    w.text("Ansatz:", "General form:")
    local R0 = { f:label() .. "&=" .. f:tex(C.o) }
    local top = 0
    for _, c in ipairs(L) do top = max(top, c.order or 0) end
    local function ordered(t)                    -- nach Potenzen von x, Unbekannte vorn
      local P, n = E.poly(t, f.var)
      if not P then return s(t) end
      local q = {}
      for k = n, 0, -1 do if P[k] and not P[k]:iszero() then local z = s(P[k]) q[#q + 1] = (#q > 0 and signed or function(u) return u end)((T.issum(z) and "\\left(" .. z .. "\\right)" or z) .. (k > 1 and x .. "^{" .. k .. "}" or k == 1 and x or "")) end end
      return table.concat(q)
    end
    for k = 1, top do R0[#R0 + 1] = f:diff(k):label() .. "&=" .. ordered(f:diff(k).t) end
    w.math("\\begin{aligned}" .. table.concat(R0, "\\\\") .. "\\end{aligned}")
    w.next()
    w.text("Bedingungen und Gleichungen:", "Conditions and equations:")
    local roman = { "I", "II", "III", "IV", "V", "VI", "VII", "VIII" }
    R0 = {}
    for i, c in ipairs(L) do
      local lhs = c.int and "\\int_{" .. s(c.int[1]) .. "}^{" .. s(c.int[2]) .. "}" .. f:label() .. "\\,\\mathrm{d}" .. x or f:diff(c.order):label(T.small(s(c.x)))
      -- Gleichung in der Reihenfolge der Unbekannten
      local q = {}
      local free = c.left
      for _, u in ipairs(U) do
        local k = Cal.diff(c.left, u, 1)
        free = free - k * E.var(u)
        if not k:iszero() then
          local z = k == one and "" or k == -one and "-" or s(k)
          q[#q + 1] = (#q > 0 and signed or function(v) return v end)((T.issum(z) and "\\left(" .. z .. "\\right)" or z) .. A.nametex(u))
        end
      end
      R0[i] = "\\text{" .. (roman[i] or i) .. "}\\quad&&" .. lhs .. "&=" .. s(c.y) .. "&&\\quad\\Rightarrow\\quad&" .. (#q > 0 and table.concat(q) or "0") .. "&=" .. s(c.y - free)
    end
    w.math("\\begin{alignedat}{4}" .. table.concat(R0, "\\\\") .. "\\end{alignedat}")
    w.next()
    if r.kind == "none" then w.text("Das Gleichungssystem hat keine Lösung, es gibt keine solche Funktion.", "The system has no solution, there is no such function.") return end
    if r.kind == "infinite" then w.text("Das Gleichungssystem hat unendlich viele Lösungen, es fehlt mindestens eine Bedingung.", "The system has infinitely many solutions, at least one condition is missing.") return end
    local V = {}
    for j, u in ipairs(U) do V[j] = A.nametex(u) .. "=" .. T.gap(C, s(E.new(r.x[j]))) end
    w.text("Lösung des Gleichungssystems:", "Solution of the system:")
    w.math(table.concat(V, ",\\quad "))
    w.math(g:label() .. "=" .. T.gap(C, (E.poly(g.t, g.var) and E.tex(g.t, { main = g.var }) or s(g.t))))
    -- Probe der hinreichenden Bedingungen
    for _, c in ipairs(L) do
      if c.check then
        local v, good = E.value(c.x, {}), false
        if c.check == "inflection" or c.check == "saddle" then for _, p in ipairs(S.inflections(g)) do if abs(p.x - v) < 1e-9 and p.kind ~= "flat" then good = true end end
        else for _, p in ipairs(S.extrema(g)) do if abs(p.x - v) < 1e-9 and (c.check == "extremum" and p.kind ~= "saddle" or c.check == "maximum" and p.kind == "max" or c.check == "minimum" and p.kind == "min") then good = true end end end
        local nd = ({ maximum = "ein Hochpunkt", minimum = "ein Tiefpunkt", extremum = "ein Extrempunkt", inflection = "ein Wendepunkt", saddle = "ein Sattelpunkt" })[c.check]
        local ne = ({ maximum = "a maximum", minimum = "a minimum", extremum = "an extremum", inflection = "a point of inflection", saddle = "a saddle point" })[c.check]
        w.text("Probe: Bei $" .. x .. "=" .. s(c.x) .. "$ liegt " .. (good and "tatsächlich " or "aber nicht ") .. nd .. ".", "Check: at $" .. x .. "=" .. s(c.x) .. "$ there is " .. (good and "indeed " or "however not ") .. ne .. ".")
      end
    end
  end
  function T.values.conditions() T.fail("conditions ist ein Rechenweg (\\anaSteps)") end
  T.values.conditions = nil
  -- \anaDefine{g}{conditions: cubic; ..}: siehe T.define
  T.determine = determine
end
