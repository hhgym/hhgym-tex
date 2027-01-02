-- hhgym-algebra-equations.lua -- Bibliothek equations: Gleichungen, Ungleichungen, Formeln, Probe, Zahlengerade, Loesungen im Bild
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   R = T.solved(C, src, x, method)        loest eine Gleichung oder Ungleichung:
--       rows = Rechenweg mit Ergebnis, tex = Loesung als Formel, set = Loesungsmenge als Formel, list = Loesungen { t =, x = }
--       intervals = Loesungsintervalle (Ungleichung), infinite = true bei Loesungen mit k
return function(T)
  local E, W, St, K = T.E, T.W, T.St, T.K
  local function lazy(n) return function() return require("hhgym-cas-" .. n) end end
  local S, So, U, B, F, R = lazy("equation"), lazy("solution"), lazy("inequality"), lazy("absolute"), lazy("fractions"), lazy("rearrange")
  local abs, max, min, huge = math.abs, math.max, math.min, math.huge
  local AND, OR = "\\;\\land\\;", "\\;\\lor\\;"
  local function with(o, t) return setmetatable(t, { __index = o }) end
  local function val(p) if not p then return nil end return p.x or E.value(p.t) end
  T.val = val
  local function sep(C) return C.lang == "en" and ",\\," or ";\\," end

  ------------------------------------------------------------------------
  -- Loesen
  ------------------------------------------------------------------------
  local function rangeof(C, o)
    local r = C.m.range
    if not r then return true end
    local a, b = tostring(K.stripbraces(r)):match("^([^:]+):([^:]+)$")
    local p, q = a and E.parse(a), b and E.parse(b)
    if not p or not q then return nil, "range=" .. tostring(r) .. ": erwartet wird a:b" end
    o.from, o.to = p, q
    return true
  end
  local universes = { N = "\\mathbb{N}", Z = "\\mathbb{Z}", Q = "\\mathbb{Q}", R = "\\mathbb{R}" }
  local function member(p, u)
    if u == "R" then return true end
    local r = p.t and p.t:rational()
    if u == "Q" then return r and true or false end
    if not r or r.d ~= 1 then return false end
    return u == "Z" or E.value(p.t) >= 0
  end
  local function pointtex(C, p, o)
    if p.t then return E.tex(p.t, o) end
    return "\\approx " .. T.dec(C, ("%.5g"):format(p.x))
  end
  T.solutiontex = pointtex
  function T.solved(C, src, x, method)
    local o = with(T.options(C), { main = x })
    local ok, err = rangeof(C, o)
    if not ok then return nil, err end
    local sides, rels = U().relations(src)
    if #rels == 0 then return nil, "'" .. src .. "' enthält kein Vergleichszeichen" end
    local compare = false
    for _, r in ipairs(rels) do compare = compare or r ~= "==" end
    local R_ = { x = x, compare = compare }
    if compare then
      local L
      L, err = U().solve(src, x, o)
      if not L then return nil, err end
      local rows
      rows, err = So().inequality(src, x, o, L)
      if not rows then return nil, err end
      R_.tex = U().solutiontex(L, x, o)
      if #L == 1 and #L[1].set == 0 then R_.tex = E.tex(E.var(x), o) .. "\\in\\emptyset " end
      R_.rows = St.finish(rows, R_.tex, o)
      if #L == 1 then
        R_.intervals, R_.table = L[1].set, L[1].table
        R_.set = F().settex(L[1].set, o)
      end
      return R_
    end
    if B().applies({ src }, { x }, o) and B().hasparameters({ src }, { x }, o) then
      local M = B().solve({ src }, { x }, o)
      local rows
      rows, err = B().steps({ src }, { x }, o)
      if M and rows then
        R_.tex = B().tex(M, { x }, o)
        R_.rows = St.finish(rows, R_.tex, o, St.word(o, "Zusammen:", "Together:"))
        return R_
      end
    end
    local L
    L, err = S().solve(src, x, o)
    if not L then return nil, err end
    R_.tex = S().solutiontex(L, x, o)
    for _, c in ipairs(L) do
      if c.kind == "open" and #rels == 1 then                  -- ganze Bereiche: |x| = x
        local V = U().solve(src, x, o)
        if V then
          R_.tex = U().solutiontex(V, x, o)
          if #V == 1 then R_.intervals, R_.set = V[1].set, F().settex(V[1].set, o) end
        else return nil, "die Gleichung " .. src .. " lässt sich nicht genau lösen" end
        break
      end
    end
    local rows
    rows, err = So().equation(src, x, o, method)
    if not rows then return nil, err end
    local c = L[1]
    R_.kind = c.kind
    if #L == 1 and not R_.intervals then
      R_.list = c.solutions or {}
      if c.kind == "none" or c.kind == "finite" and #c.solutions == 0 then R_.set, R_.none = "\\{\\,\\}", true
      elseif c.kind == "all" then
        local e = {}
        for i, t in ipairs(c.except or {}) do e[i] = E.tex(E.is(t) and t or t.t, o) end
        R_.set = "\\mathbb{R}" .. (#e > 0 and "\\setminus\\{" .. table.concat(e, sep(C)) .. "\\}" or "")
        R_.all = true
      elseif c.kind == "finite" then
        local s, k = {}, nil
        for i, p in ipairs(c.solutions) do s[i] = pointtex(C, p, o) k = k or p.integer end
        R_.set = "\\{" .. table.concat(s, sep(C)) .. (k and "\\mid " .. k .. "\\in\\mathbb{Z}" or "") .. "\\}"
        R_.infinite = k
      end
    end
    R_.rows = St.finish(rows, R_.tex, o)
    return R_
  end
  -- Loesungen als Zahlen im Bereich a..b, auch aus Formeln mit k
  function T.solutionpoints(R_, a, b)
    local P = {}
    for _, p in ipairs(R_.list or {}) do
      if p.integer then
        for k = -60, 60 do
          local v = E.value(p.t, { [p.integer] = k })
          if v >= a - 1e-9 and v <= b + 1e-9 then P[#P + 1] = { x = v, t = E.subst(p.t, { [p.integer] = E.new(k) }) } end
        end
      else P[#P + 1] = { x = val(p), t = p.t } end
    end
    table.sort(P, function(u, v) return u.x < v.x end)
    return P
  end

  ------------------------------------------------------------------------
  -- Rechenwege
  ------------------------------------------------------------------------
  local function line(s) return "\\par\\addvspace{3pt}\\noindent " .. s .. "\\par " end
  T.line = line
  function T.gapif(C, s) return (C.blanks.all or C.blanks.last) and "\\algGap{" .. s .. "}" or s end
  local function solutionline(C, R_, name)
    if not R_.set or not T.flag(C.m.set, true) then return "" end
    local set, u = R_.set, C.m.universe
    local note = ""
    if u and u ~= "R" and universes[u] then
      if R_.list and not R_.infinite and not R_.all then
        local s = {}
        for _, p in ipairs(R_.list) do if member(p, u) then s[#s + 1] = pointtex(C, p, { lang = C.lang }) end end
        set = #s == 0 and "\\{\\,\\}" or "\\{" .. table.concat(s, sep(C)) .. "\\}"
        note = T.say(C, "Für ", "For ") .. "$" .. name .. "\\in" .. universes[u] .. "$: "
      elseif R_.intervals then
        -- ganze Zahlen in Intervallen aufzaehlen, wenn es endlich viele sind
        local s, many = {}, false
        for _, i in ipairs(R_.intervals) do
          local a, b = val(i.a), val(i.b)
          if u == "N" then if not a or a < 0 then a, i = 0, { ca = true, cb = i.cb } end end
          if not a or not b or u == "Q" or b - a > 12 then many = true break end
          for k = math.ceil(a - 1e-9), math.floor(b + 1e-9) do
            if (k > a + 1e-9 or i.ca) and (k < b - 1e-9 or i.cb) then s[#s + 1] = tostring(k) end
          end
        end
        set = many and "\\{" .. name .. "\\in" .. universes[u] .. "\\mid " .. R_.tex .. "\\}" or #s == 0 and "\\{\\,\\}" or "\\{" .. table.concat(s, sep(C)) .. "\\}"
      elseif R_.all then set = universes[u] .. set:sub(#"\\mathbb{R}" + 1) end
    end
    local w = "$\\mathbb{L}=" .. ((C.blanks.all or C.blanks.last) and T.gapmath(set) or set) .. "$"
    local word = R_.all and not (R_.set or ""):find("setminus") and T.say(C, "allgemeingültig", "true for every value") or R_.none and T.say(C, "unerfüllbar", "no solution") or nil
    return line(note .. w .. (word and "\\quad(" .. word .. ")" or ""))
  end
  local function domainline(C, src, x, rows)
    local show = C.m.domain
    if show == "false" then return "" end
    for _, r in ipairs(rows) do for _, b in ipairs(r.before or {}) do
      if type(b) == "string" and (b:find("Definitionsmenge", 1, true) or b:find("Domain", 1, true)) then return "" end
    end end
    local D = F().domain(src, x, T.options(C))
    if not D or D.tex == "\\mathbb{R}" then return "" end
    return line("$\\mathbb{D}=" .. (C.blanks.all and T.gapmath(D.tex) or D.tex) .. "$")
  end
  local function later(C, n, s) if s ~= "" and C.step and C.step < n then return "" end return s end
  local keys = "x;method;range;set;universe;domain;check"
  local function solve(m, C, args)
    local src = args[1]
    local x = T.variable(src, m.x)
    local R_, err = T.solved(C, src, x, m.method)
    if not R_ then return nil, err end
    local o = { lang = C.lang }
    local name = E.tex(E.var(x), o)
    local out = domainline(C, src, x, R_.rows) .. T.rows(C, R_.rows) .. later(C, #R_.rows, solutionline(C, R_, name))
    if T.flag(m.check) and R_.list and not C.step then
      local P = {}
      for _, p in ipairs(R_.list) do if p.t and not p.integer then P[#P + 1] = T.check(C, src, { [x] = E.text(p.t) }, #R_.list > 1 and name .. "=" .. E.tex(p.t, o)) end end
      out = out .. table.concat(P)
    end
    return out
  end
  T.steptext("algEquationSteps", keys, solve)
  T.steptext("algInequalitySteps", keys, solve)

  ------------------------------------------------------------------------
  -- Probe
  ------------------------------------------------------------------------
  function T.check(C, src, env, title)
    local o = T.options(C)
    local sides, rels = U().relations(src)
    if #sides ~= 2 then return nil, "für die Probe wird eine Gleichung oder eine Ungleichung gebraucht" end
    local words = { T.say(C, "linke Seite:", "left side:"), T.say(C, "rechte Seite:", "right side:") }
    local L, v, total = {}, {}, 0
    for i = 1, 2 do
      local err
      L[i], err = W.substitute(sides[i], env, o)
      if not L[i] then return nil, err end
      v[i] = L[i].t
      total = total + #L[i]
    end
    local rows = T.chainrows(C, L[1], words[1], 0, total)
    for _, r in ipairs(T.chainrows(C, L[2], words[2], #L[1], total)) do rows[#rows + 1] = r end
    local d = v[1] - v[2]
    local sign = d:iszero() and 0 or E.value(d)
    if sign ~= sign then return nil, "die Seiten sind an dieser Stelle nicht definiert" end
    if abs(sign) < 1e-11 then sign = 0 end
    local fine = U().truth[rels[1]](sign)
    local a, b = E.tex(v[1], o), E.tex(v[2], o)
    local real = sign == 0 and "=" or sign < 0 and "<" or ">"
    local tex = ({ ["=="] = "=", ["~="] = "\\neq ", ["<="] = "\\leq ", [">="] = "\\geq " })[rels[1]] or rels[1]
    local w = fine and "$" .. a .. tex .. b .. "$ " .. T.say(C, "ist wahr, die Probe stimmt.", "is true, the check succeeds.")
      or "$" .. a .. (rels[1] == "==" and "\\neq " or real) .. b .. "$, " .. T.say(C, "die Probe stimmt nicht.", "the check fails.")
    return (title and line(T.say(C, "Probe für ", "Check for ") .. "$" .. title .. "$:") or "") .. T.aligned(total, rows) .. later(C, total, line(T.gapif(C, w)))
  end
  T.steptext("algCheckSteps", "", function(m, C, args)
    local env, err = T.assign(args[2])
    if not env then return nil, err end
    return T.check(C, args[1], env)
  end)

  ------------------------------------------------------------------------
  -- Formeln umstellen
  ------------------------------------------------------------------------
  T.steptext("algFormulaSteps", "values;real;unit", function(m, C, args)
    local o = T.options(C)
    o.real = T.flag(m.real)
    local x = K.trim(args[2])
    local rows, err = R().steps(args[1], x, o)
    if not rows then return nil, err end
    local out = T.rows(C, rows)
    if m.values then
      local env, e2 = T.assign(K.stripbraces(m.values))
      if not env then return nil, e2 end
      local L
      local text = E.text(rows.t)
      L, err = W.protect(function()
        local n, N, V = W.read(text, "plain", o), {}, {}
        for v, w in pairs(env) do
          V[v] = E.parse(w, o)
          if not V[v] then error({ "'" .. w .. "' ist nicht lesbar" }, 0) end
          N[v] = tonumber(w) and W.raw(T.dec(C, w), tonumber(w) < 0 and 1 or 9, V[v]) or W.leaf(V[v])
        end
        return { { s = W.tex(n, o) }, { s = W.tex(W.replace(n, N), o), law = "insert" }, t = E.subst(rows.t, V) }
      end)
      if not L then return nil, err end
      local last = L[2]
      if #E.symbols(L.t) == 0 then
        local d, v = T.int(m.digits, 4, 1, 12), E.value(L.t)
        local w = ("%." .. d .. "g"):format(v)
        last = { s = T.dec(C, w), rel = abs(tonumber(w) - v) < 1e-13 * max(1, abs(v)) and "=" or "\\approx " }
        L[3] = last
      end
      if m.unit then last.s = last.s .. "\\,\\mathrm{" .. K.stripbraces(m.unit) .. "}" end
      local D = setmetatable({ step = C.step and max(0, C.step - #rows) or nil }, { __index = C })
      if not C.step or C.step > #rows then out = out .. T.chain(D, L, T.vartex(C, x)) .. "\\algStepCount{" .. #rows + #L .. "}" end
    end
    return out
  end)

  ------------------------------------------------------------------------
  -- Zahlengerade
  ------------------------------------------------------------------------
  T.known.algNumberLine = { "x;width;joint;sep;ticks;step;names;labels;variable;blank;result" }
  function T.cmd.algNumberLine(q, m, C, args)
    local o_, o = C.o, { lang = C.lang, logic = true }
    local L, sets = T.equations(args[1]), {}
    local lo, hi = huge, -huge
    local var
    for i, s in ipairs(L) do
      local x = T.variable(s, m.variable)
      var = var or x
      local V, err = U().solve(s, x, o)
      if not V then T.warn("\\algNumberLine: " .. tostring(err)) return end
      if #V > 1 then T.warn("\\algNumberLine: " .. s .. " hat einen Parameter") return end
      sets[i] = { set = V[1].set, tex = W.protect(function() return So().inequality(s, x, o, V) end) }
      local first = sets[i].tex and sets[i].tex[1]
      sets[i].s = first and first.s or s
      for _, I in ipairs(V[1].set) do for _, p in ipairs { I.a or false, I.b or false } do if p then lo, hi = min(lo, val(p)), max(hi, val(p)) end end end
    end
    if lo > hi then lo, hi = 0, 0 end
    local a, b = T.R.range(type(m.x) == "string" and m.x or nil)
    if not a then
      local pad = max(2, (hi - lo) * 0.35)
      a, b = math.floor(lo - pad), math.ceil(hi + pad)
    end
    local w = T.num(m.width, 9)
    local function px(x) return w * (x - a) / (b - a) end
    local many, dy = #sets > 1, T.num(m.sep, 0.55)
    local joint = m.joint or "and"
    local base = many and sets[1].set
    for i = 2, #sets do
      if joint == "or" then
        local all = {}
        for _, s in ipairs(sets) do for _, I in ipairs(s.set) do all[#all + 1] = I end end
        base = T.union(all)
      else base = F().intersect(base, sets[i].set) end
    end
    local st = T.stage(C, 1)
    o_:line("alg axis, alg axis arrow" .. st, { -0.1, 0 }, { w + 0.3, 0 })
    o_:node("alg axis label, anchor=north" .. st, { w + 0.25, -0.08 }, "$" .. T.vartex(C, var or "x") .. "$")
    local step = T.num(m.step, T.B.nice(b - a, max(2, math.floor(w / 0.7))))
    if T.flag(m.ticks, true) then
      for k = math.ceil(a / step - 1e-9), math.floor(b / step + 1e-9) do
        local v = k * step
        o_:line("alg tick" .. st, { px(v), -0.07 }, { px(v), 0.07 })
        o_:node("alg tick label, anchor=north" .. st, { px(v), -0.13 }, "$" .. T.dec(C, ("%.6g"):format(abs(v) < 1e-12 and 0 or v)) .. "$")
      end
    end
    local function near(v) return abs(v / step - math.floor(v / step + 0.5)) < 1e-9 end
    local function draw(set, y, stage, style)
      local c = T.stage(C, stage)
      for _, I in ipairs(set) do
        local u, v = val(I.a), val(I.b)
        local x1, x2 = u and px(max(u, a)) or -0.1, v and px(min(v, b)) or w + 0.1
        if not (u and v and u == v) then
          local arrow = ""
          if not v then o_:line("alg solution line, alg solution arrow" .. c, { x1, y }, { x2, y })
          elseif not u then o_:line("alg solution line, alg solution arrow" .. c, { x2, y }, { x1, y })
          else o_:line("alg solution line" .. c, { x1, y }, { x2, y }) end
        end
      end
      for _, I in ipairs(set) do
        for _, e in ipairs { { I.a, I.ca }, { I.b, I.cb } } do
          local p = e[1]
          if p and val(p) >= a and val(p) <= b then
            o_:node((e[2] and "alg point" or "alg open point") .. c, { px(val(p)), y }, "")
            if (y == 0 or not many) and not near(val(p)) and T.flag(m.labels, true) then
              o_:node("alg tick label, anchor=south" .. c, { px(val(p)), y + 0.1 }, "$" .. (T.pointtex(C, p)) .. "$")
            end
          end
        end
      end
    end
    local blank = T.flag(m.blank)
    local function result(set, tex) return "$" .. (T.flag(m.names, true) and tex or F().settex(set, o)) .. "$" end
    if many then
      for i, s in ipairs(sets) do
        local y = dy * (#sets - i + 1) + 0.05
        o_:node("alg text, anchor=east" .. T.stage(C, i + 1), { -0.35, y }, "$" .. s.s .. "$")
        if blank and C.solutions ~= true then else draw(s.set, y, i + 1) end
        if not (blank and not C.solutions) then for _, I in ipairs(s.set) do for _, p in ipairs { I.a or false, I.b or false } do
          if p and val(p) >= a and val(p) <= b then o_:line("alg guide" .. T.stage(C, i + 1), { px(val(p)), 0 }, { px(val(p)), y }) end
        end end end
      end
      if not blank or C.solutions then draw(base, 0, #sets + 2) end
      local tex = #base == 0 and T.say(C, "keine Lösung", "no solution") or "$" .. U().settex(base, T.vartex(C, var), o) .. "$"
      if T.flag(m.result, true) then o_:node("alg text, anchor=north west" .. T.stage(C, #sets + 2), { -0.1, -0.5 }, blank and "\\algGap{" .. tex .. "}" or tex) end
    else
      if not blank or C.solutions then draw(sets[1].set, 0, 2) end
      if T.flag(m.result, false) then o_:node("alg text, anchor=north west" .. T.stage(C, 2), { -0.1, -0.5 }, T.hidden(C, "$" .. U().settex(sets[1].set, T.vartex(C, var), o) .. "$")) end
    end
  end
  -- Vereinigung von Intervallen
  function T.union(L)
    local I = { table.unpack(L) }
    table.sort(I, function(p, q)
      local u, v = val(p.a) or -huge, val(q.a) or -huge
      if u ~= v then return u < v end
      return (p.ca and not q.ca) or false
    end)
    local out = {}
    for _, i in ipairs(I) do
      local l = out[#out]
      local e = l and (val(l.b) or huge)
      if l and ((val(i.a) or -huge) < e or (val(i.a) or -huge) == e and (l.cb or i.ca)) then
        local n = val(i.b) or huge
        if n > e or n == e and i.cb then l.b, l.cb = i.b, i.cb or n == e and l.cb end
      else out[#out + 1] = { a = i.a, b = i.b, ca = i.ca, cb = i.cb } end
    end
    return out
  end

  ------------------------------------------------------------------------
  -- Loesungen im Koordinatensystem
  ------------------------------------------------------------------------
  function T.trigonometric(s) return s:find("sin") or s:find("cos") or s:find("tan") end
  T.known.algEquationPlot = { T.plotkeys .. ";variable;form;blank;names" }
  function T.cmd.algEquationPlot(q, m, C, args)
    local o = { lang = C.lang, logic = true }
    local src = args[1]
    local x = T.variable(src, m.variable)
    o.main = x
    local sides, rels = U().relations(src)
    if #sides ~= 2 then T.warn("\\algEquationPlot: eine Gleichung oder Ungleichung mit zwei Seiten angeben") return end
    local t = {}
    for i = 1, 2 do
      local err
      t[i], err = E.parse(sides[i], o)
      if not t[i] then T.warn("\\algEquationPlot: " .. err) return end
    end
    local zero = m.form == "zero"
    if zero then t[1], t[2] = t[1] - t[2], E.new(0) end
    local trig = T.trigonometric(src)
    local R_ = { list = {} }
    if rels[1] == "==" then
      local L = S().solve(src, x, o)
      if L and #L == 1 and L[1].solutions then R_.list = L[1].solutions end
    else
      local L = U().solve(src, x, trig and with(o, { from = E.parse("0"), to = E.parse("2pi") }) or o)
      if L and #L == 1 then R_.intervals = L[1].set
        for _, I in ipairs(L[1].set) do for _, p in ipairs { I.a or false, I.b or false } do if p then R_.list[#R_.list + 1] = { t = p.t, x = p.x } end end end
      end
    end
    local f, g = T.fun(t[1], x), T.fun(t[2], x)
    local a0, b0 = T.R.range(type(m.x) == "string" and m.x or nil)
    if trig and not a0 then m.x = "-0.5:6.8" a0, b0 = -0.5, 6.8 end
    local P = T.solutionpoints(R_, a0 or -huge, b0 or huge)
    local xs, ys = {}, {}
    for _, p in ipairs(P) do xs[#xs + 1] = p.x ys[#ys + 1] = f(p.x) or g(p.x) end
    local X = T.plane(C, { funcs = { f, not zero and g or nil }, xs = xs, ys = ys, x = T.vartex(C, x),
      xstep = trig and math.pi / 2 or nil, xtick = trig and function(v) return "$" .. E.tex(E.parse("pi") * E.new(math.floor(2 * v / math.pi + 0.5)) / E.new(2), o) .. "$" end or nil })
    local y0 = X.py(max(X.y1, min(0, X.y2)))
    if R_.intervals then
      for _, I in ipairs(R_.intervals) do
        local u, v = max(val(I.a) or X.x1, X.x1), min(val(I.b) or X.x2, X.x2)
        if v > u then C.o:line("alg solution line" .. T.stage(C, 3), { X.px(u), y0 }, { X.px(v), y0 }) end
      end
    end
    X.curve("alg curve" .. T.stage(C, 1), f)
    if not zero and not t[2]:iszero() then X.curve("alg second curve" .. T.stage(C, 2), g) end
    local st = T.stage(C, 3)
    local seen = {}
    for _, p in ipairs(P) do
      local y = f(p.x) or g(p.x)
      local k = ("%.8g"):format(p.x)
      if y and not seen[k] and p.x >= X.x1 and p.x <= X.x2 then
        seen[k] = true
        if y >= X.y1 and y <= X.y2 and abs(X.py(y) - y0) > 0.15 then C.o:line("alg guide" .. st, { X.px(p.x), y0 }, { X.px(p.x), X.py(y) }) end
        local open = false
        if R_.intervals and (rels[1] == "<" or rels[1] == ">" or rels[1] == "~=") then open = true end
        X.dot(p.x, y, (open and "alg open point" or "alg point") .. st)
        if T.flag(m.labels, true) then
          X.sitelabel(p, st)
        end
      end
    end
    if T.flag(m.names, true) then
      local L = { { t[1], "algcolor" }, not zero and not t[2]:iszero() and { t[2], "algsecond" } or nil }
      for i, e in ipairs(L) do
        C.o:node("alg label, anchor=west, text=" .. e[2] .. T.stage(C, i), { X.w + 0.35, X.h - 0.1 - 0.55 * (i - 1) }, "$" .. "y=" .. W.tex(W.read(zero and E.text(e[1]) or sides[i], "poly", o), o) .. "$")
      end
    end
  end
end
