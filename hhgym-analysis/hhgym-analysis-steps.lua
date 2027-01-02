-- hhgym-analysis-steps.lua -- Rechenwege aufschreiben: Text, Gleichungen und Luecken; \anaSteps
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   w = T.doc(C)
--     w.text(de, en)        Absatz;  w.head(de, en) kleine Ueberschrift
--     w.rows(rows)          Zeilen aus hhgym-cas-steps als alignat*;  w.math(s) abgesetzte Formel
--     w.chain(links, { "=..", "\\approx .." })   Rechnung, am Gleichheitszeichen ausgerichtet; das Letzte ist die Luecke
--     w.next()              ab hier naechster Schritt (Folien, Filme)
--     w.tex()               alles zusammen
--   T.zero(C, w, g, f, o)   schreibt den Weg von g(x)=0 auf und liefert die Loesungen (hhgym-analysis-calc-study)
--   T.solutions(C, L, x)    "x_{1}=-1\;\lor\;x_{2}=1"
--   T.stepkinds.<Name>(C, w, f, rest, m)   ein Rechenweg fuer \anaSteps{f}{<Name> <rest>};  T.stepnames[<anderer Name>] = <Name>
return function(T)
  local St = require("hhgym-cas-steps")
  local W = require("hhgym-cas-solution")
  local Eq = require("hhgym-cas-equation")
  local U = require("hhgym-cas-inequality")
  local R = require("hhgym-cas-reader")
  local A, S, E, K = T.A, T.S, T.E, T.K
  T.St, T.W, T.Eq, T.U, T.Reader = St, W, Eq, U, R
  local equivalent = "\\Leftrightarrow"
  local function gaprow(C, s)
    local l, q = St.split(s)
    if not l or s:find("\\lor", 1, true) then return T.gap(C, s) end
    local rel, rest = q:match("^(\\%a+)%s*(.*)$")
    if not rel then rel, rest = q:sub(1, 1), q:sub(2) end
    return l .. rel .. " " .. T.gap(C, rest)
  end
  T.gaprow = gaprow
  function T.doc(C)
    local P, step = {}, 1
    local w = {}
    local function put(s) P[#P + 1] = { step, s } end
    function w.text(de, en) put("\\anapar " .. T.say(C, de, en or de)) end
    function w.head(de, en) put("\\anahead{" .. T.say(C, de, en or de) .. "}") end
    function w.math(s) put("\\[" .. s .. "\\]") end
    function w.rows(rows)
      if C.blank and #rows > 0 then
        local r = rows[#rows]
        rows[#rows] = setmetatable({ s = gaprow(C, r.s) }, { __index = r })
      end
      put(St.tex(rows))
    end
    function w.chain(left, L)
      local r = {}
      for i, s in ipairs(L) do
        if C.blank and i == #L then local a, b = s:match("^(\\%a+)%s*(.*)$") if not a then a, b = s:sub(1, 1), s:sub(2) end s = a .. " " .. T.gap(C, b) end
        r[i] = (i == 1 and left or "") .. "&" .. s
      end
      put("\\begin{align*}" .. table.concat(r, "\\\\") .. "\\end{align*}")
    end
    function w.next() if #P > 0 and P[#P][1] == step then step = step + 1 end end
    function w.raw(s) put(s) end
    function w.steps() return step end
    function w.tex()
      local L = {}
      for _, p in ipairs(P) do
        if not C.step or p[1] <= C.step then
          L[#L + 1] = C.highlight and p[1] == C.step and "{\\color{anacurrent}" .. p[2] .. "}" or p[2]
        end
      end
      return "\\anaStepCount{" .. (P[#P] and P[#P][1] or 1) .. "}\\anaStepBody{" .. table.concat(L) .. "}"
    end
    return w
  end

  -- Term als Text, moeglichst wie eingegeben
  function T.source(f, i)
    local p = f.pieces[i or 1]
    if f.order > 0 then                          -- Ableitungen so, wie sie gezeigt werden: (1-x)e^(-x)
      local s = A.short(p.t, f.o)
      local tree = R.read(s, E.readoptions(f.o or {}))
      local src = tree and R.lua(tree)
      local t = src and E.parse(src, f.o)
      return t and E.equal(t, p.t) and src or E.text(p.t)
    end
    if f.o and f.o.values or p.expanded then return R.lua(p.tree) end
    return p.src
  end
  -- Grenzwert (hhgym-cas-calculus) als Formel
  function T.limitvalue(C, r)
    if r.kind == "inf" then return "\\infty" elseif r.kind == "-inf" then return "-\\infty" end
    if r.kind ~= "finite" then return "\\text{" .. T.say(C, "existiert nicht", "does not exist") .. "}" end
    return r.t and A.short(r.t, C.o) or T.fixed(C, r.x, C.digits or 4)
  end
  function T.var(f, i) return A.nametex(f.var) .. (i and "_{" .. i .. "}" or "") end
  function T.solutions(C, L, x, sep)
    local R0 = {}
    if L.general then
      for i, s in ipairs(L.general) do
        R0[i] = x .. "=" .. T.Cal.shorttex(s.t, C.o) .. (i == #L.general and "\\quad(" .. s.integer .. "\\in\\mathbb{Z})" or "")
      end
      return table.concat(R0, sep or "\\;\\lor\\;")
    end
    for i, p in ipairs(L) do
      local s, rel = T.exact(C, p, C.digits or 4)
      R0[i] = x .. (#L > 1 and "_{" .. i .. "}" or "") .. rel .. s
    end
    return table.concat(R0, sep or "\\;\\lor\\;")
  end
  local function prepend(rows, s)
    if rows[1] and rows[1].s == s then return rows end
    if rows[1] then rows[1].arrow = equivalent end
    table.insert(rows, 1, { s = s })
    return rows
  end
  -- o.left: linke Seite der ersten Zeile, o.right: rechte Seite (Vorgabe 0), o.method
  function T.zero(C, w, g, f, o)
    o = o or {}
    local L = S.solve(g, f, o)
    local x = T.var(g)
    local left = o.left or g:label()
    if g.piecewise then
      for i, p in ipairs(g.pieces) do
        w.text("Für $" .. A.intervaltex(p.set, g.var, C.o) .. "$:", "For $" .. A.intervaltex(p.set, g.var, C.o) .. "$:")
        local ok, rows = pcall(W.equation, T.source(g, i) .. "=0", g.var, C.o, o.method)
        local all = Eq.solve(E.text(p.t) .. "=0", g.var, C.o)
        rows = ok and rows or { { s = A.short(p.t, C.o) .. "=0" } }
        if E.has(p.t, g.var) and all then
          St.finish(rows, Eq.solutiontex(all, g.var, setmetatable({ logic = true }, { __index = C.o })), C.o)
          w.rows(prepend(rows, left .. "=0"))
          for _, s in ipairs(all[1].solutions or {}) do
            local v = s.t and not s.integer and E.value(s.t, g.sample or {}) or s.x
            if v and not A.inset(v, p.set) then w.text("$" .. x .. "=" .. (T.exact(C, s)) .. "$ liegt nicht in diesem Bereich.", "$" .. x .. "=" .. (T.exact(C, s)) .. "$ is not in this range.") end
          end
        else w.math(left .. "=" .. A.short(p.t, C.o) .. (p.t:iszero() and "" or "\\neq 0")) end
      end
      return L
    end
    if not E.has(g.t, g.var) then
      if g.t:iszero() then w.math(left .. "=0") w.text("Das gilt für alle $" .. x .. "$.", "This is true for all $" .. x .. "$.")
      else w.math(left .. "=" .. A.short(g.t, C.o) .. "\\neq 0") end
      return L
    end
    local src = o.source or T.source(g)
    local ok, rows = pcall(W.equation, src .. "=0", g.var, C.o, o.method)
    if not ok or not rows then rows = { { s = g:tex(C.o) .. "=0" } } end
    local all = Eq.solve(src .. "=0", g.var, C.o)
    local numeric = L.numeric or not all
    if numeric then
      rows = { { s = g:tex(C.o) .. "=0" } }
      w.rows(prepend(rows, left .. "=0"))
      w.text(#L > 0 and "Diese Gleichung lässt sich nicht nach $" .. x .. "$ auflösen. Ein Näherungsverfahren liefert" or "Ein Näherungsverfahren findet keine Lösung.",
        #L > 0 and "This equation cannot be solved for $" .. x .. "$ exactly. A numerical method gives" or "A numerical method finds no solution.")
      if #L > 0 then w.math(T.gap(C, T.solutions(C, L, x))) end
      return L
    end
    St.finish(rows, Eq.solutiontex(all, g.var, setmetatable({ logic = true }, { __index = C.o })), C.o)
    w.rows(prepend(rows, left .. "=0"))
    if #all == 1 and all[1].kind == "finite" then
      for _, s in ipairs(all[1].solutions) do
        local v = not s.integer and (s.t and E.value(s.t, g.sample or {}) or s.x)
        if v then
          local inside
          for _, p in ipairs(L) do inside = inside or math.abs(p.x - v) < 1e-9 * math.max(1, math.abs(v)) end
          if v ~= v and g.params and #g.params > 0 then  -- der Parameter laesst diese Loesung nicht zu
            if not L.told then L.told = true w.text("Für diese Werte des Parameters gibt es keine reelle Lösung.", "For these values of the parameter there is no real solution.") end
          elseif not inside then w.text("$" .. x .. "=" .. (T.exact(C, s)) .. "$ gehört nicht zum Definitionsbereich.", "$" .. x .. "=" .. (T.exact(C, s)) .. "$ does not belong to the domain.") end
        end
      end
    end
    return L
  end

  ----------------------------------------------------------------------
  -- \anaSteps{f}{was}
  ----------------------------------------------------------------------
  T.stepnames = {}
  T.stepkinds2 = {}                            -- dieselben Namen fuer f(x,y)
  T.textknown.Steps = "method;x"
  function T.texts.Steps(C, m, args)
    local what, rest = K.trim(args[2]), ""
    local kind
    for n = #what, 1, -1 do                    -- laengster bekannter Name am Anfang
      local head = what:sub(1, n)
      if (n == #what or what:sub(n + 1, n + 1):match("%s")) and (T.stepkinds[head] or T.stepnames[head]) then kind, rest = T.stepnames[head] or head, K.trim(what:sub(n + 1)) break end
    end
    if not kind then
      local L = {}
      for k in pairs(T.stepkinds) do L[#L + 1] = k end
      table.sort(L)
      T.fail("Rechenweg '" .. what .. "' unbekannt (oder seine Bibliothek fehlt); es gibt " .. table.concat(L, ", "))
    end
    local two = T.stepkinds2[kind] and args[1]:match("^%s*%a[%w_]*%(%s*x%s*,%s*y%s*%)%s*=")
    if not two and not T.stepkinds[kind] then T.fail("Rechenweg '" .. what .. "' gibt es hier nur für f(x,y) (oder eine Bibliothek fehlt)") end
    local f = (two or T.stepkinds[kind .. "!"]) and K.trim(args[1]) or T.read(C, args[1])
    local w = T.doc(C)
    local a, b = T.range(C, m.x)
    C.range = { from = a, to = b };
    (two and T.stepkinds2 or T.stepkinds)[kind](C, w, f, rest, m)
    return w.tex()
  end
  -- Argument fuer f(..): hohe Brueche bekommen grosse Klammern
  T.arg = T.small
  -- Zahl einsetzen
  function T.insert(C, f, t, arg)
    arg = arg or A.short(t, C.o)
    local p = f:piece(E.value(t, f.sample or {}))
    if not p then return nil end
    local simple = arg:match("^[%d%a]$") or arg:match("^%d+$")
    local tree = p.tree
    -- Zahl in den Term der Eingabe setzen und nur ausschreiben
    local tt = R.parse(E.text(t), E.readoptions(C.o))
    local function swap(n)
      if type(n) ~= "table" then return n end
      if n.op == "name" and n.name == f.var then return { op = "name", name = "omicron" } end
      local r = {}
      for k, v in pairs(n) do r[k] = type(v) == "table" and swap(v) or v end
      return r
    end
    local ok, s = pcall(T.Cal.inputtex, R.lua(swap(tree)):gsub("omicron", "\\omega "), C.o)
    if not ok then return nil end
    local open = "\\left(" .. arg .. "\\right)"
    if simple and arg:match("^%d") then s = s:gsub("}%s*\\omega", "}\\cdot\\omega") end
    s = s:gsub("(%d)\\omega", "%1\\cdot\\omega"):gsub("\\omega%s*(%(?)", function(k) return (simple and arg or open) .. (k or "") end)
    s = s:gsub("\\left%(\\left(%b())\\right%)", "\\left%1")
    s = s:gsub("(\\frac%b{}){\\left%((%-?[^%(%)]*)\\right%)}", "%1{%2}"):gsub("\\frac{\\left%((%-?[^%(%)]*)\\right%)}", "\\frac{%1}")
    return (s:gsub("%^{\\left%((.-)\\right%)}", function(a) return not a:find("\\left") and "^{" .. a .. "}" or nil end))
  end
  function T.stepkinds.value(C, w, f, rest)
    local L = T.list(rest)
    if #L == 0 then L[1] = "0" end
    for i, x in ipairs(L) do
      local t, err = A.term(x, C.o)
      if not t then T.fail(err) end
      if i > 1 then w.next() end
      if type(t) == "string" then T.fail("value: " .. x .. " ist keine Zahl") end
      local y = f:at(t)
      local arg = T.arg(A.short(t, C.o))
      if not y or f.params[1] == nil and f(E.value(t, {})) ~= f(E.value(t, {})) then
        w.math(f:label(arg) .. T.say(C, "\\text{ ist nicht definiert}", "\\text{ is undefined}"))
      else
        local r = A.short(y, C.o)
        local mid = T.insert(C, f, t)
        local R0 = {}
        if mid and mid ~= r and E.has(f.pieces[1].t, f.var) then R0[1] = "=" .. mid end
        R0[#R0 + 1] = "=" .. r
        local v = E.value(y, f.sample or {})
        if #f.params == 0 and not r:match("^%-?[%d]+$") and not r:match("^%-?\\frac{%d+}{%d+}$") then R0[#R0 + 1] = T.near(C, v, C.digits or 3) end
        w.chain(f:label(arg), R0)
      end
    end
  end
  function T.stepkinds.zeros(C, w, f, rest, m)
    local L = T.zero(C, w, f, f, { method = m.method, from = C.range.from, to = C.range.to })
    if #L == 0 and not L.all and not L.general then w.text("$" .. f:symbol() .. "$ hat keine Nullstelle.", "$" .. f:symbol() .. "$ has no zero.") end
    return L
  end
  T.stepnames["intercept"] = "intercepts"
  function T.stepkinds.intercepts(C, w, f, rest, m)
    w.text("Schnittpunkt mit der $y$-Achse:", "Intersection with the $y$-axis:")
    local y = f:at(E.new(0))
    if y and (#f.params > 0 or f(0) == f(0)) then w.math(f:label("0") .. "=" .. T.gap(C, A.short(y, C.o)) .. "\\qquad S_y" .. T.pair(C, "0", T.gap(C, A.short(y, C.o))))
    else w.text("$0$ gehört nicht zum Definitionsbereich, es gibt keinen.", "$0$ does not belong to the domain, there is none.") end
    w.next()
    w.text("Schnittpunkte mit der $" .. T.var(f) .. "$-Achse:", "Intersections with the $" .. T.var(f) .. "$-axis:")
    local L = T.stepkinds.zeros(C, w, f, "", m)
    if #L > 0 and not L.general then
      local P = {}
      for i, p in ipairs(L) do P[i] = "N" .. (#L > 1 and "_{" .. i .. "}" or "") .. T.pair(C, (T.exact(C, p)), "0") end
      w.math(T.gap(C, table.concat(P, ",\\quad ")))
    end
  end
  -- f(x) = c oder f(x) = g(x)
  function T.stepkinds.equation(C, w, f, rest, m)
    local g, err = A.read(rest, C.o)
    if not g then T.fail(err) end
    g = A.read(rest, setmetatable({ var = f.var }, { __index = C.o }))
    local right = g.name and g:label() or g:tex(C.o)
    if f.piecewise or g.piecewise then
      local L = S.common(f, g, C.range)
      w.text("Lösungen von $" .. f:label() .. "=" .. right .. "$:", "Solutions of $" .. f:label() .. "=" .. right .. "$:")
      w.math(T.solutions(C, L, T.var(f)))
      return L
    end
    local src = T.source(f) .. "=" .. T.source(g)
    local L = S.common(f, g, C.range)
    local ok, rows = pcall(W.equation, src, f.var, C.o, m.method)
    local all = Eq.solve(src, f.var, C.o)
    if not ok or not rows or not all or L.numeric then rows = { { s = f:tex(C.o) .. "=" .. g:tex(C.o) } } end
    if L.numeric then
      w.rows(prepend(rows, f:label() .. "=" .. right))
      w.text("Ein Näherungsverfahren liefert", "A numerical method gives") w.math(T.gap(C, T.solutions(C, L, T.var(f))))
    else
      if all then St.finish(rows, Eq.solutiontex(all, f.var, setmetatable({ logic = true }, { __index = C.o })), C.o) end
      w.rows(prepend(rows, f:label() .. "=" .. right))
    end
    return L, g
  end
end
