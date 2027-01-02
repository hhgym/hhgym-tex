-- hhgym-algebra-systems.lua -- Bibliothek systems: Gleichungssysteme mit Rechenweg, Bild und Faellen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
  local E, W, St, K = T.E, T.W, T.St, T.K
  local function lazy(n) return function() return require("hhgym-cas-" .. n) end end
  local S, So, U, B, N = lazy("equation"), lazy("solution"), lazy("inequality"), lazy("absolute"), lazy("nonlinear")
  local abs, max, min = math.abs, math.max, math.min

  -- Unbekannte: die genannten, sonst alle Buchstaben in der Reihenfolge x, y, z, dann alphabetisch
  local function unknowns(eqs, given)
    if given then return T.list(given) end
    local seen, V = {}, {}
    for _, e in ipairs(eqs) do for _, s in ipairs((U().relations(e))) do
      local t = E.parse(s)
      for _, v in ipairs(t and E.symbols(t) or {}) do if not seen[v] then seen[v] = true V[#V + 1] = v end end
    end end
    table.sort(V)
    return V
  end
  local function kindof(eqs, V, o)
    if B().applies(eqs, V, o) then return "absolute" end
    return N().linear(eqs, V, o) and "linear" or "nonlinear"
  end
  local function solutionword(C) return T.say(C, "Lösung des Systems:", "Solution of the system:") end

  T.steptext("algSystemSteps", "x;method;set", function(m, C, args)
    local eqs, o = T.equations(args[1]), T.options(C)
    local V = unknowns(eqs, m.x)
    local kind = kindof(eqs, V, o)
    local rows, err, tex, set
    if kind == "absolute" then
      rows, err = B().steps(eqs, V, o)
      if not rows then return nil, err end
      tex = B().tex(B().solve(eqs, V, o), V, o)
      rows.given = #eqs
      return T.rows(C, St.finish(rows, tex, o, T.say(C, "Zusammen:", "Together:")))
    elseif kind == "nonlinear" then
      if #eqs ~= 2 or #V ~= 2 then return nil, "nichtlinear gehen nur zwei Gleichungen mit zwei Unbekannten" end
      local R
      R, err = N().solve(eqs, V, o)
      if not R then return nil, err end
      tex = N().tex(R, V, o)
      R.rows.given = 2
      local s = {}
      for i, p in ipairs(R.solutions) do s[i] = "(" .. T.pointtex(C, p[1].t and p[1] or { t = E.is(p[1]) and p[1] or nil, x = not E.is(p[1]) and (p[1].x or p[1]) or nil }) .. "\\mid " .. T.pointtex(C, p[2].t and p[2] or { t = E.is(p[2]) and p[2] or nil, x = not E.is(p[2]) and (p[2].x or p[2]) or nil }) .. ")" end
      set = "\\{" .. table.concat(s, C.lang == "en" and ",\\," or ";\\,") .. "\\}"
      rows = St.finish(R.rows, tex, o, solutionword(C))
    else
      local L
      L, err = S().system(eqs, V, o)
      if not L then return nil, err end
      tex = S().systemtex(L, V, o)
      rows, err = So().system(eqs, V, o, m.method)
      if not rows then return nil, err end
      if type(rows[1]) == "string" then                         -- Matrizen untereinander
        local R = {}
        for i, s in ipairs(rows) do R[i] = { s = s } end
        R[#R + 1] = { s = tex }
        local out = {}
        for i, r in ipairs(R) do
          local s = T.color(C, i == 1 and r.s or T.hide(C, i, #R, r.s), i)
          if not C.step or i <= C.step then out[#out + 1] = "&" .. s else out[#out + 1] = "&\\phantom{" .. s .. "}" end
        end
        local body = "\\begin{aligned}" .. table.concat(out, "\\\\[6pt]") .. "\\end{aligned}"
        return "\\algStepCount{" .. #R .. "}\\algdisplay{\\[" .. body .. "\\]}{" .. body .. "}"
      end
      if #L == 1 and L[1].kind == "unique" then
        local s = {}
        for j, t in ipairs(L[1].x) do s[j] = E.tex(t, o) end
        set = "\\{(" .. table.concat(s, "\\mid ") .. ")\\}"
      elseif #L == 1 and L[1].kind == "none" then set = "\\{\\,\\}" end
      rows.given = #eqs
      rows = St.finish(rows, tex, o, solutionword(C))
    end
    local w = ""
    if set and T.flag(m.set, true) and (not C.step or C.step >= #rows) then
      w = T.line("$\\mathbb{L}=" .. ((C.blanks.all or C.blanks.last) and T.gapmath(set) or set) .. "$")
    end
    return T.rows(C, rows) .. w
  end)

  T.steptext("algSystemCases", "x;parameter", function(m, C, args)
    local eqs, o = T.equations(args[1]), T.options(C)
    local V = m.x and T.list(m.x) or { "x", "y" }
    local R, err = N().parameter(eqs, V, o)
    if not R then return nil, err end
    R.rows.given = #eqs
    local L = {}
    for i, c in ipairs(R.cases) do
      local e = {}
      for k, v in pairs(c) do e[k] = v end
      e.conditions = {}
      local word = ({ unique = T.say(C, "genau eine Lösung", "exactly one solution"), none = T.say(C, "keine Lösung", "no solution"), infinite = T.say(C, "unendlich viele Lösungen", "infinitely many solutions") })[c.kind] or ""
      local tex = "$\\displaystyle " .. S().systemtex({ e }, V, o) .. "$"
      if c.kind == "none" then tex = "--" end
      if C.blanks.all or C.blanks.last or C.blanks.laws then word = "\\algGap{" .. word .. "}" end
      if C.blanks.all or C.blanks.last then tex = "\\algGap{" .. tex .. "}" end
      L[i] = "$" .. E.conditiontex(c.conditions, o) .. "$&" .. word .. "&" .. tex
    end
    local n = #R.rows
    local out = T.rows(C, R.rows)
    if C.step and C.step <= n then return out .. "\\algStepCount{" .. n + 1 .. "}" end
    return out .. "\\par\\medskip\\noindent{\\renewcommand\\arraystretch{1.8}\\begin{tabular}{l|l|l}" .. T.say(C, "Fall&Anzahl&Lösung", "case&number&solution") .. "\\\\\\hline " .. table.concat(L, "\\\\") .. "\\end{tabular}}\\par\\algStepCount{" .. n + 1 .. "}"
  end)

  ------------------------------------------------------------------------
  -- Bild
  ------------------------------------------------------------------------
  T.known.algSystemPlot = { T.plotkeys .. ";variables;blank;names" }
  function T.cmd.algSystemPlot(q, m, C, args)
    local eqs, o = T.equations(args[1]), { lang = C.lang }
    local V = unknowns(eqs, m.variables)
    if #V ~= 2 then T.warn("\\algSystemPlot: genau zwei Unbekannte (variables={x,y})") return end
    local x, y = V[1], V[2]
    local F_, tex = {}, {}
    for i, e in ipairs(eqs) do
      local s = U().relations(e)
      if #s ~= 2 then T.warn("\\algSystemPlot: '" .. e .. "' ist keine Gleichung") return end
      local a, b = E.parse(s[1], o), E.parse(s[2], o)
      if not a or not b then T.warn("\\algSystemPlot: '" .. e .. "' nicht lesbar") return end
      F_[i], tex[i] = a - b, W.tex(W.read(s[1], "plain", o), o) .. "=" .. W.tex(W.read(s[2], "plain", o), o)
    end
    local P = {}
    if #eqs == 2 then
      if N().linear(eqs, V, o) then
        local L = S().system(eqs, V, o)
        if L and #L == 1 and L[1].kind == "unique" then P[1] = { { t = L[1].x[1], x = E.value(L[1].x[1]) }, { t = L[1].x[2], x = E.value(L[1].x[2]) } } end
      else
        local R = N().solve(eqs, V, o)
        for i, p in ipairs(R and R.solutions or {}) do
          P[i] = {}
          for j = 1, 2 do local v = p[j] if E.is(v) then v = { t = v } elseif type(v) == "number" then v = { x = v } end P[i][j] = { t = v.t, x = v.x or E.value(v.t) } end
        end
      end
    end
    local xs, ys = {}, {}
    for _, p in ipairs(P) do xs[#xs + 1] = p[1].x ys[#ys + 1] = p[2].x end
    -- Achsenschnittpunkte einbeziehen, soweit sie nahe liegen
    for _, f in ipairs(F_) do
      for k, v in ipairs(V) do
        local L = S().solve(E.subst(f, { [V[3 - k]] = E.new(0) }), v, o)
        for _, s in ipairs(L and L[1].solutions or {}) do
          local z = s.x or s.t and E.value(s.t)
          if z and abs(z) <= 12 then local A = k == 1 and xs or ys A[#A + 1] = z end
        end
      end
    end
    if m.equal == nil then m.equal = "true" end
    if not m.y then
      local lo, hi = min(0, table.unpack(#ys > 0 and ys or { 0 })), max(0, table.unpack(#ys > 0 and ys or { 0 }))
      local pad = max(1, 0.2 * (hi - lo))
      m.y = ("%g:%g"):format(math.floor(lo - pad), math.ceil(hi + pad))
    end
    if not m.x then
      local lo, hi = min(0, table.unpack(#xs > 0 and xs or { 0 })), max(0, table.unpack(#xs > 0 and xs or { 0 }))
      local pad = max(1, 0.2 * (hi - lo))
      m.x = ("%g:%g"):format(math.floor(lo - pad), math.ceil(hi + pad))
    end
    local X = T.plane(C, { x = T.vartex(C, x), y = T.vartex(C, y), w = 6, h = 6 })
    for i, f in ipairs(F_) do
      local style = (i % 2 == 1 and "alg curve" or "alg second curve") .. T.stage(C, i)
      local b = E.poly(f, y)
      local lines = T.D.contour(function(u, v) local z = E.value(f, { [x] = u, [y] = v }) return z end, X.x1, X.x2, X.y1, X.y2, 90, 90)
      for _, l in ipairs(lines) do
        local Q = {}
        for j, p in ipairs(l) do Q[j] = { X.px(p[1]), X.py(p[2]) } end
        C.o:poly(style, Q)
      end
      if T.flag(m.names, true) then
        C.o:node("alg label, anchor=west, text=" .. (i % 2 == 1 and "algcolor" or "algsecond") .. T.stage(C, i), { X.w + 0.35, X.h - 0.1 - 0.55 * (i - 1) }, "$\\mathrm{" .. ({ "I", "II", "III", "IV", "V" })[i] .. "}\\colon " .. tex[i] .. "$")
      end
    end
    local st = T.stage(C, #eqs + 1)
    for i, p in ipairs(P) do
      X.dot(p[1].x, p[2].x, "alg point" .. st)
      if T.flag(m.labels, true) and X.inside(p[1].x, p[2].x) then
        local w = "$" .. (#P > 1 and "S_{" .. i .. "}" or "S") .. "(" .. (T.pointtex(C, p[1])) .. "\\mid " .. (T.pointtex(C, p[2])) .. ")$"
        C.o:node("alg label, anchor=west, fill=white, fill opacity=0.85, text opacity=1" .. st, { X.px(p[1].x) + 0.14, X.py(p[2].x) }, T.hidden(C, w))
      end
    end
  end
end
