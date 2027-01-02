-- hhgym-algebra-terms.lua -- Kern: Terme umformen, einsetzen, Aufbau, Wertetabelle, einzelne Werte
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
  local E, W, K = T.E, T.W, T.K
  local function lazy(n) return function() return require("hhgym-cas-" .. n) end end
  local F, P, S, U = lazy("fractions"), lazy("powers"), lazy("equation"), lazy("inequality")

  ------------------------------------------------------------------------
  -- Rechenwege
  ------------------------------------------------------------------------
  T.steptext("algExpandSteps", "", function(m, C, args)
    local L, err = W.expand(args[1], T.options(C))
    return L and T.chain(C, L), err
  end)
  T.steptext("algFactorSteps", "", function(m, C, args)
    local L, err = W.factor(args[1], T.options(C))
    if not L then return nil, err end
    if #L == 1 and L.prime then T.warn("\\algFactorSteps: " .. args[1] .. " laesst sich mit Bruechen nicht weiter zerlegen") end
    return T.chain(C, L)
  end)
  -- Verfahren nach der Gestalt des Terms
  function T.kind(s, o)
    local ok, r = pcall(function()
      local function has(n, f)
        if f(n) then return true end
        if n.k == "sum" then for _, x in ipairs(n) do if has(x.n, f) then return true end end
        elseif n.k == "prod" or n.k == "call" then for _, x in ipairs(n) do if has(x, f) then return true end end
        elseif n.k == "quot" then return has(n.a, f) or has(n.b, f)
        elseif n.k == "pow" then return has(n.a, f) or has(n.e, f) end
        return false
      end
      local n = W.read(s, "power", o)
      if has(n, function(x) return x.k == "call" and (x.name == "ln" or x.name == "lg" or x.name == "lb" or x.name == "log") end) then return "logarithms" end
      local roots = has(n, function(x) return x.k == "call" and (x.name == "sqrt" or x.name == "root" or x.name == "cbrt") end)
      local sums = has(n, function(x) return x.k == "sum" and #x > 1 end)
      local powers = has(n, function(x) return x.k == "pow" and (x.e.k ~= "leaf" or not x.e.t:rational() or x.e.t:rational().d ~= 1 or W.negative(x.e.t)) end)
      if powers then return "powers" end
      if roots then return has(n, function(x) return x.k == "call" and x.name ~= "sqrt" end) and "powers" or "roots" end
      if has(n, function(x) return x.k == "quot" end) then
        local t = E.parse(s, o)
        if not sums and has(n, function(x) return x.k == "pow" end) then return "powers" end
        return "fraction"
      end
      return "expand"
    end)
    return ok and r or "expand"
  end
  function T.simplify(s, o, how)
    how = how or T.kind(s, o)
    if how == "fraction" then return F().simplify(s, o)
    elseif how == "powers" then return P().powers(s, o)
    elseif how == "roots" then return P().roots(s, o)
    elseif how == "logarithms" then return P().logarithms(s, o)
    elseif how == "expand" then return W.expand(s, o) end
    return nil, "method=" .. tostring(how) .. " unbekannt (expand, fraction, powers, roots, logarithms)"
  end
  T.steptext("algSimplifySteps", "method;condition", function(m, C, args)
    local o = T.options(C)
    local L, err = T.simplify(args[1], o, m.method)
    if not L then return nil, err end
    return T.chain(C, L) .. T.conditions(C, L.conditions)
  end)
  -- Bedingungen unter einer Kette
  function T.conditions(C, list)
    if not list or #list == 0 or not T.flag(C.m.condition, true) then return "" end
    return "\\par\\noindent " .. T.say(C, "Dabei gilt ", "This holds for ") .. "$" .. E.conditiontex(list, { lang = C.lang }) .. "$.\\par "
  end
  T.steptext("algSubstituteSteps", "", function(m, C, args)
    local env, err = T.assign(args[2])
    if not env then return nil, err end
    local L
    L, err = W.substitute(args[1], env, T.options(C))
    return L and T.chain(C, L), err
  end)

  ------------------------------------------------------------------------
  -- Wertetabelle
  ------------------------------------------------------------------------
  T.steptext("algValueTable", "compare;vertical;align", function(m, C, args)
    local o = T.options(C)
    local terms = T.equations(args[1]:find(";") and args[1] or args[1] .. ";")
    local x, range = args[2]:match("^%s*([%a_][%w_]*)%s*=%s*(.+)$")
    if not x then return nil, "zweites Argument: eine Angabe wie x=-2:2 oder x={0,1,5}" end
    local X = {}
    range = K.stripbraces(range)
    local a, b = range:match("^([^:,]+):([^:,]+)$")
    if a then
      a, b = tonumber(a) or K.eval(a), tonumber(b) or K.eval(b)
      if not a or not b then return nil, "Bereich '" .. range .. "' nicht lesbar" end
      for v = a, b do X[#X + 1] = E.new(math.tointeger(v) or v) if #X > 40 then break end end
    else for _, s in ipairs(T.list(range)) do local t, err = E.parse(s, o) if not t then return nil, err end X[#X + 1] = t end end
    local R = { { T.vartex(C, x) } }
    for j, v in ipairs(X) do R[1][j + 1] = E.tex(v, o) end
    for i, s in ipairs(terms) do
      local t, err = E.parse(s, o)
      if not t then return nil, err end
      R[i + 1] = { W.tex(W.read(s, "poly", o), o) }
      for j, v in ipairs(X) do
        local ok, y = pcall(E.subst, t, { [x] = v })
        local tree = ok and W.protect(W.substitute, s, { [x] = E.text(v) }, o)
        R[i + 1][j + 1] = (ok and tree and (#E.symbols(y) > 0 or E.value(y) == E.value(y))) and E.tex(y, o) or "\\text{--}"
      end
    end
    local n = #R - 1
    for i = 2, #R do for j = 2, #R[i] do
      if C.blanks.all or C.blanks[i - 1] or C.blanks.last and i == #R then R[i][j] = T.gapmath(R[i][j]) end
    end end
    local rows = {}
    local function cell(s) return "$" .. s .. "$" end
    local head, body
    if T.flag(m.vertical) then
      head = "r|" .. ("c"):rep(n)
      for j = 1, #X + 1 do local r = {} for i = 1, #R do r[i] = cell(R[i][j]) end rows[j] = table.concat(r, "&") end
    else
      head = "r|" .. ("c"):rep(#X)
      for i = 1, #R do local r = {} for j = 1, #R[i] do r[j] = cell(R[i][j]) end rows[i] = table.concat(r, "&") end
    end
    body = "{\\renewcommand\\arraystretch{1.35}\\begin{tabular}{" .. head .. "}" .. rows[1] .. "\\\\\\hline " .. table.concat(rows, "\\\\", 2) .. "\\end{tabular}}"
    if T.flag(m.compare) and #terms == 2 then
      local same = E.equal(E.parse(terms[1], o), E.parse(terms[2], o))
      local w = same and T.say(C, "Die Terme sind äquivalent.", "The terms are equivalent.") or T.say(C, "Die Terme sind nicht äquivalent.", "The terms are not equivalent.")
      body = body .. "\\par\\smallskip " .. (next(C.blanks) and "\\algGap{" .. w .. "}" or w)
    end
    return body
  end)

  ------------------------------------------------------------------------
  -- Werte
  ------------------------------------------------------------------------
  local quantities = "expanded, factored, simplified, degree, lcd, domain, solutions, count, solution <n>, x=<Zahl>"
  -- Formel und Text einer Groesse
  function T.value(spec, what, o)
    o = o or {}
    what, spec = K.trim(what), T.trimmed(spec)
    local sides, rels = U().relations(spec)
    if what:find("^[%a_][%w_]*%s*=") then
      local env, err = T.assign(what)
      if not env then return nil, err end
      local L
      L, err = W.substitute(spec, env, o)
      if not L then return nil, err end
      return E.tex(L.t, o), L.t
    end
    if what == "expanded" then local L, err = W.expand(spec, o) if not L then return nil, err end return E.tex(L.t, o), L.t
    elseif what == "factored" then local L, err = W.factor(spec, o) if not L then return nil, err end return L[#L].s, L.t
    elseif what == "simplified" then local L, err = T.simplify(spec, o) if not L then return nil, err end return L[#L].s, L.t or E.new(0)
    elseif what == "degree" then
      local t, err = E.parse(spec, o)
      if not t then return nil, err end
      local V = E.symbols(t)
      local d = #V == 1 and select(2, E.poly(t, V[1])) or t.num:total()
      return tostring(d), E.new(d)
    elseif what == "domain" then
      local D, err = F().domain(spec, T.variable(spec), o)
      if not D then return nil, err end
      return D.tex, nil, D.tex
    elseif what == "lcd" then
      local N, err = F().denominators(T.equations(spec), o)
      if not N then return nil, err end
      return E.factortex(N.lcd, o), N.lcd
    elseif what == "solutions" or what == "count" or what:find("^solution") then
      local x = T.variable(spec)
      if #rels > 0 and rels[1] ~= "==" then
        local L, err = U().solve(spec, x, o)
        if not L then return nil, err end
        return U().solutiontex(L, x, o), nil, U().solutiontex(L, x, o)
      end
      local L, err = S().solve(spec, x, o)
      if not L then return nil, err end
      if what == "count" then return tostring(#(L[1].solutions or {})), E.new(#(L[1].solutions or {})) end
      local k = tonumber(what:match("^solution%s*(%d+)$"))
      if k then
        local s = L[1].solutions[k]
        if not s then return nil, "eine " .. k .. ". Lösung gibt es nicht" end
        if s.t then return E.tex(s.t, o), s.t end
        return ("%.10g"):format(s.x), nil, ("%.10g"):format(s.x)
      end
      return S().solutiontex(L, x, o), nil, S().solutiontex(L, x, o)
    end
    return nil, "Größe '" .. what .. "' unbekannt (" .. quantities .. ")"
  end
  T.textknown.algValue = "positive;digits;decimal"
  function T.texts.algValue(m, C, args)
    local s, t = T.value(args[1], args[2], T.options(C))
    if not s then return T.failure("algValue", t) end
    if m.decimal and t and #E.symbols(t) == 0 then
      local d = T.int(m.decimal, 2, 0, 12)
      local v = E.value(t)
      local w = T.fixed(C, v, d)
      s = (math.abs(tonumber(("%." .. d .. "f"):format(v)) - v) < 1e-12 and "" or "\\approx ") .. w
    end
    return "$" .. s .. "$"
  end
  function T.raw(spec, what)
    local s, t, text = T.value(spec, what, {})
    if not s then T.warn("\\algRawValue: " .. tostring(t)) return "0" end
    if t then
      if #E.symbols(t) == 0 then
        local q = t:rational()
        if q and q.d == 1 then return tostring(q.n) end
        return ("%.10g"):format(E.value(t))
      end
      return E.text(t)
    end
    return text
  end

  ------------------------------------------------------------------------
  -- Aufbau eines Terms
  ------------------------------------------------------------------------
  function T.operation(C, n)
    if n.k == "sum" then
      if #n == 1 then return n[1].s < 0 and T.say(C, "Gegenzahl", "opposite") or nil end
      if #n == 2 and n[2].s < 0 and n[1].s > 0 then return T.say(C, "Differenz", "difference") end
      return T.say(C, "Summe", "sum")
    elseif n.k == "prod" then return T.say(C, "Produkt", "product")
    elseif n.k == "quot" then return T.say(C, "Quotient", "quotient")
    elseif n.k == "pow" then return T.say(C, "Potenz", "power")
    elseif n.k == "call" then
      if n.name == "sqrt" or n.name == "root" or n.name == "cbrt" then return T.say(C, "Wurzel", "root") end
      if n.name == "abs" then return T.say(C, "Betrag", "absolute value") end
      if n.name == "ln" or n.name == "lg" or n.name == "lb" or n.name == "log" then return T.say(C, "Logarithmus", "logarithm") end
      return T.say(C, "Funktion", "function")
    end
  end
  local function kids(n)
    local L = {}
    if n.k == "sum" then for i, x in ipairs(n) do L[i] = { n = x.n, sign = #n == 1 and "-" or i > 1 and (x.s < 0 and "-" or "+") or x.s < 0 and "-" or nil } end
    elseif n.k == "prod" or n.k == "call" then for i, x in ipairs(n) do L[i] = { n = x, sign = n.k == "prod" and i > 1 and "\\cdot" or nil } end
    elseif n.k == "quot" then L = { { n = n.a }, { n = n.b, sign = ":" } }
    elseif n.k == "pow" then L = { { n = n.a }, { n = n.e, exponent = true } } end
    return L
  end
  T.kids = kids
  -- Baum waagerecht verteilen: Blaetter nebeneinander, Knoten ueber der Mitte ihrer Kinder
  function T.treelayout(root, width, gapx, dy)
    local x, depth = 0, 0
    local function go(v, d)
      depth = math.max(depth, d)
      v.y = -d * dy
      if #v.kids == 0 then v.x = x + width(v) / 2 x = x + width(v) + gapx return end
      local start = x
      for _, c in ipairs(v.kids) do go(c, d + 1) end
      v.x = (v.kids[1].x + v.kids[#v.kids].x) / 2
      local w = width(v)
      if x - start - gapx < w then                            -- Knoten breiter als seine Kinder
        local shift = (w - (x - start - gapx)) / 2
        local function move(u) u.x = u.x + shift for _, c in ipairs(u.kids) do move(c) end end
        move(v)
        x = start + w + gapx
      end
    end
    go(root, 0)
    return depth
  end
  -- grobe Breite einer Formel in cm
  function T.textwidth(s)
    s = s:gsub("\\frac{(%b{})}", "%1"):gsub("\\text{([^{}]*)}", "%1"):gsub("\\left", ""):gsub("\\right", ""):gsub("\\mathrm", ""):gsub("\\%a+%s*", "w"):gsub("[{}$^_]", ""):gsub("[\128-\191]", "")
    return 0.17 * #s + 0.25
  end
  T.known.algStructure = { "names;terms;distance;sep;depth;blank" }
  function T.cmd.algStructure(q, m, C, args)
    local o = { lang = C.lang }
    local ok, n = pcall(W.read, args[1], "numeric", o)
    if not ok then T.warn("\\algStructure: " .. tostring(type(n) == "table" and n[1] or n)) return end
    local names, terms = T.flag(m.names, true), T.flag(m.terms, true)
    local limit = T.num(m.depth, 20)
    local function build(n, d, sign)
      local v = { tex = "$" .. W.tex(n, o) .. "$", name = T.operation(C, n), kids = {}, sign = sign, d = d }
      if v.name and d < limit then for i, c in ipairs(kids(n)) do v.kids[i] = build(c.n, d + 1, c.sign) end end
      return v
    end
    local root = build(n, 0)
    local function width(v)
      local w = (terms or not v.name) and T.textwidth(v.tex) or 0
      if v.name and names then w = math.max(w, 0.17 * #v.name + 0.25) end
      return w
    end
    T.treelayout(root, width, T.num(m.sep, 0.35), T.num(m.distance, 1.5))
    local o_ = C.o
    local function draw(v)
      T.stage(C, v.d + 1)
      for _, c in ipairs(v.kids) do
        T.stage(C, c.d + 1)
        local half = function(u) return (u.name and names and terms) and 0.42 or 0.25 end
        o_:line("alg edge", { v.x, v.y - half(v) }, { c.x, c.y + half(c) })
      end
      local st = T.stage(C, v.d + 1)
      local text = v.tex
      if v.name then
        local name = m.blank and "\\algGap{" .. v.name .. "}" or v.name
        text = (names and name or "") .. (names and terms and "\\\\" or "") .. ((terms or not names) and v.tex or "")
      end
      o_:node((v.name and "alg node" or "alg leaf") .. st, { v.x, v.y }, text)
      for _, c in ipairs(v.kids) do
        draw(c)
        if c.sign then T.stage(C, c.d + 1) o_:node("alg label, fill=white", { (v.x + c.x) / 2, (v.y + c.y) / 2 }, "$" .. c.sign .. "$") end
      end
    end
    draw(root)
  end
end
