-- hhgym-algebra-fractions.lua -- Bibliothek fractions: Definitionsmenge, Bruchterme, Hauptnenner, Fallunterscheidung
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   K = T.cases(C, src, x)     Faelle zu einer Gleichung oder Ungleichung mit Betraegen, mit x im Nenner oder mit Parametern:
--                              Liste { cond = Formel, rows = { Formel, .. }, result = Formel }, K.result = Formel, K.kind
return function(T)
  local E, W, St, K = T.E, T.W, T.St, T.K
  local function lazy(n) return function() return require("hhgym-cas-" .. n) end end
  local S, U, F = lazy("equation"), lazy("inequality"), lazy("fractions")

  T.steptext("algFractionSteps", "condition", function(m, C, args)
    local L, err = F().simplify(args[1], T.options(C))
    if not L then return nil, err end
    return T.chain(C, L) .. T.conditions(C, L.conditions)
  end)

  ------------------------------------------------------------------------
  -- Definitionsmenge
  ------------------------------------------------------------------------
  T.steptext("algDomainSteps", "x", function(m, C, args)
    local x = T.variable(args[1], m.x)
    local D, err = F().domain(args[1], x, T.options(C))
    if not D then return nil, err end
    local rows = {}
    for g, G in ipairs(D.groups) do
      for i, r in ipairs(G) do
        if i == 1 and g > 1 then r.arrow = nil r.before = { T.say(C, "und", "and") } end
        rows[#rows + 1] = r
      end
    end
    local set = "$\\mathbb{D}=" .. ((C.blanks.all or C.blanks.last) and T.gapmath(D.tex) or D.tex) .. "$"
    if #rows == 0 then return T.line(set) end
    rows[1].before = { T.say(C, "Bedingung" .. (#D.groups > 1 and "en" or "") .. ":", "Condition" .. (#D.groups > 1 and "s" or "") .. ":") }
    return T.rows(C, rows) .. ((not C.step or C.step >= #rows) and T.line(set) or "")
  end)

  ------------------------------------------------------------------------
  -- Hauptnenner
  ------------------------------------------------------------------------
  T.steptext("algDenominatorTable", "", function(m, C, args)
    local o = T.options(C)
    local N, err = F().denominators(T.equations(args[1]), o)
    if not N then return nil, err end
    local R = {}
    local show = T.flag(m.laws, true)
    local function cell(i, s) s = "\\displaystyle " .. s return "$" .. ((C.blanks.all or C.blanks[i]) and T.gapmath(s) or s) .. "$" end
    for i, d in ipairs(N) do
      R[i] = "$\\displaystyle " .. d.s .. "$&" .. cell(i, (E.tex(d.t, o))) .. "&" .. cell(i, (E.factortex(d.t, o))) .. "&" .. cell(i, (E.factortex(d.factor, o)))
    end
    local head = T.say(C, "Bruch & Nenner & zerlegt & erweitern mit", "fraction & denominator & factorised & multiply by")
    local lcd = (C.blanks.all or C.blanks.last) and T.gapmath(E.factortex(N.lcd, o)) or E.factortex(N.lcd, o)
    return "{\\renewcommand\\arraystretch{1.9}\\begin{tabular}{c|c|c|c}" .. head .. "\\\\\\hline " .. table.concat(R, "\\\\") .. "\\\\\\hline\\multicolumn{4}{l}{"
      .. T.say(C, "Hauptnenner: ", "Common denominator: ") .. "$" .. lcd .. "$}\\end{tabular}}"
  end)

  ------------------------------------------------------------------------
  -- Fallunterscheidung
  ------------------------------------------------------------------------
  local sign = { ["<"] = "<", [">"] = ">", ["<="] = "\\leq ", [">="] = "\\geq ", ["=="] = "=", ["~="] = "\\neq " }
  local turned = { ["<"] = ">", [">"] = "<", ["<="] = ">=", [">="] = "<=", ["=="] = "==", ["~="] = "~=" }
  -- Knoten durchlaufen, fn darf ersetzen
  local function map(n, fn)
    local r = fn(n)
    if r then return r end
    local c = {}
    for k, v in pairs(n) do c[k] = v end
    if n.k == "sum" then for i, x in ipairs(n) do c[i] = { s = x.s, n = map(x.n, fn) } end
    elseif n.k == "prod" or n.k == "call" then for i, x in ipairs(n) do c[i] = map(x, fn) end
    elseif n.k == "quot" then c.a, c.b = map(n.a, fn), map(n.b, fn)
    elseif n.k == "pow" then c.a, c.e = map(n.a, fn), map(n.e, fn) end
    return c
  end
  function T.cases(C, src, x)
    local o = { lang = C.lang, logic = true, main = x }
    local sides, rels = U().relations(src)
    if #sides ~= 2 then return nil, "für die Fallunterscheidung wird eine Gleichung oder eine Ungleichung mit zwei Seiten gebraucht" end
    return W.protect(function()
      local function fail(s) error({ s }, 0) end
      local rel = rels[1]
      local trees, t = {}, {}
      for i = 1, 2 do trees[i] = W.read(sides[i], "plain", o) t[i] = W.value(trees[i]) end
      local out = { kind = "", tex = W.tex(trees[1], o) .. sign[rel] .. W.tex(trees[2], o) }
      local function solve(text)
        local L, err = U().solve(text, x, o)
        if not L then fail(err) end
        if #L > 1 then fail("Betrag und Parameter zugleich gehen hier nicht") end
        return L[1].set
      end
      local function settext(set) if #set == 0 then return T.say(C, "\\text{keine Lösung}", "\\text{no solution}") end return (U().settex(set, E.tex(E.var(x), o), o)) end
      -- Parameter
      local other = {}
      for _, v in ipairs(E.symbols(t[1] - t[2])) do if v ~= x then other[#other + 1] = v end end
      if #other > 0 then
        out.kind = "parameter"
        local L, err
        if rel == "==" then L, err = S().solve(src, x, o) else L, err = U().solve(src, x, o) end
        if not L then fail(err) end
        for _, c in ipairs(L) do
          local e = {}
          for k, v in pairs(c) do e[k] = v end
          e.conditions = {}
          local r = rel == "==" and S().solutiontex({ e }, x, o) or U().solutiontex({ e }, x, o)
          out[#out + 1] = { cond = E.conditiontex(c.conditions, o), rows = {}, result = r }
        end
        out.result = false
        return out
      end
      -- Betraege: jeder Inhalt einmal
      local A, seen = {}, {}
      for i = 1, 2 do map(trees[i], function(n)
        if n.k == "call" and n.name == "abs" and E.has(W.value(n[1]), x) then
          local key = E.text(W.value(n[1]))
          if not seen[key] then seen[key] = true A[#A + 1] = { n = n[1], t = W.value(n[1]), key = key } end
        end
      end) end
      if #A > 3 then fail("mehr als drei verschiedene Beträge") end
      local all = {}
      local function add(cond, rows, set) for _, I in ipairs(set) do all[#all + 1] = I end out[#out + 1] = { cond = cond, rows = rows, result = settext(set) } end
      if #A > 0 then
        out.kind = "absolute"
        for k = 0, 2 ^ #A - 1 do
          local pos, cond, area = {}, {}, { {} }
          for i, a in ipairs(A) do
            pos[a.key] = k // 2 ^ (#A - i) % 2 == 0
            cond[i] = W.tex(a.n, o) .. (pos[a.key] and "\\geq 0" or "<0")
            area = F().intersect(area, solve(a.key .. (pos[a.key] and ">=0" or "<0")))
          end
          if #area > 0 then
            local r, v = {}, {}
            for i = 1, 2 do
              local n = map(trees[i], function(u)
                if u.k == "call" and u.name == "abs" and seen[E.text(W.value(u[1]))] then
                  if pos[E.text(W.value(u[1]))] then return u[1] end
                  return { k = "sum", { s = -1, n = u[1] } }
                end
              end)
              r[i], v[i] = W.tex(n, o), W.value(n)
            end
            local inner = solve(E.text(v[1]) .. rel .. "(" .. E.text(v[2]) .. ")")
            local rows = { r[1] .. sign[rel] .. r[2] }
            if #inner > 0 then rows[2] = settext(inner) end
            local w = table.concat(cond, ",\\;")
            local range = settext(area)
            if range ~= w then w = w .. "\\;(" .. range .. ")" end
            add(w, rows, F().intersect(area, inner))
          end
        end
      else
        local N, err = F().denominators(sides, o)
        if not N then fail(err) end
        local D = N.lcd
        if not E.has(D, x) then fail("ohne Betrag, Parameter oder " .. x .. " im Nenner gibt es keine Fälle") end
        out.kind = "fraction"
        -- hoechstens lineare oder quadratische Nenner; das Vorzeichen des Hauptnenners entscheidet
        for _, s in ipairs { ">", "<" } do
          local area = solve(E.text(D) .. s .. "0")
          if #area > 0 then
            local r = s == ">" and rel or turned[rel]
            local a, b = t[1] * D, t[2] * D
            local inner = solve(E.text(a) .. r .. "(" .. E.text(b) .. ")")
            local w, range = E.factortex(D, o) .. s .. "0", settext(area)
            if range ~= w then w = w .. "\\;(" .. range .. ")" end
            local rows = { E.factortex(a, o) .. sign[r] .. E.factortex(b, o) }
            rows[2] = #inner > 0 and settext(inner) or nil
            add(w, rows, F().intersect(area, inner))
          end
        end
      end
      local set = T.union(all)
      out.result = "\\mathbb{L}=" .. F().settex(set, o)
      return out
    end)
  end
  T.known.algCaseTree = { "x;distance;sep;names;blank;result" }
  function T.cmd.algCaseTree(q, m, C, args)
    local o = C.o
    local x = T.variable(args[1], m.x)
    local L, err = T.cases(C, args[1], x)
    if not L then T.warn("\\algCaseTree: " .. tostring(err)) return end
    local dy = T.num(m.distance, 1.5)
    local X, w = 0, {}
    for i, c in ipairs(L) do
      local wide = math.max(T.textwidth(c.cond), T.textwidth(c.result), 2.2)
      for _, r in ipairs(c.rows) do wide = math.max(wide, T.textwidth(r)) end
      c.x, X = X + wide / 2, X + wide + T.num(m.sep, 0.5)
    end
    X = X - T.num(m.sep, 0.5)
    local mid = X / 2
    local n = 0
    for _, c in ipairs(L) do n = math.max(n, #c.rows) end
    local function h(c) return 0.55 * #c.rows + 0.1 end
    for i, c in ipairs(L) do o:line("alg edge" .. T.stage(C, 2), { mid, -0.3 }, { c.x, -dy + 0.55 }) end
    o:node("alg node" .. T.stage(C, 1), { mid, 0 }, "$" .. L.tex .. "$")
    local low = -dy - 1.15 - 0.55 * n
    for i, c in ipairs(L) do
      local st = T.stage(C, 2)
      o:node("alg node" .. st, { c.x, -dy }, (T.flag(m.names, true) and T.say(C, "Fall ", "Case ") .. i .. "\\\\" or "") .. "$" .. c.cond .. "$")
      st = T.stage(C, 2 + i)
      for k, r in ipairs(c.rows) do o:node("alg text" .. st, { c.x, -dy - 0.35 - 0.55 * k }, T.hidden(C, "$" .. r .. "$")) end
      o:line("alg edge" .. st, { c.x, low + 0.55 }, { c.x, low + 0.28 })
      o:node("alg leaf" .. st, { c.x, low }, T.hidden(C, "$" .. c.result .. "$"))
      if L.result and T.flag(m.result, true) then o:line("alg edge" .. T.stage(C, 3 + #L), { c.x, low - 0.28 }, { mid, low - 1.0 }) end
    end
    if L.result and T.flag(m.result, true) then o:node("alg node" .. T.stage(C, 3 + #L), { mid, low - 1.3 }, T.hidden(C, "$" .. L.result .. "$")) end
  end
end
