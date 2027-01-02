-- hhgym-algebra-transcendental.lua -- Bibliothek transcendental: Scheinloesungen im Bild
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Die Rechenwege zu Wurzel-, Exponential-, Logarithmus- und Winkelgleichungen gehoeren zu algEquationSteps (equations).
return function(T)
  local E, W = T.E, T.W
  local S, U = require("hhgym-cas-equation"), require("hhgym-cas-inequality")
  T.known.algFalseSolution = { T.plotkeys .. ";variable;blank;names" }
  function T.cmd.algFalseSolution(q, m, C, args)
    local o = { lang = C.lang, logic = true }
    local src = args[1]
    local x = T.variable(src, m.variable)
    o.main = x
    local sides, rels = U.relations(src)
    if #sides ~= 2 or rels[1] ~= "==" then T.warn("\\algFalseSolution: eine Gleichung angeben") return end
    local a, b = E.parse(sides[1], o), E.parse(sides[2], o)
    if not a or not b then T.warn("\\algFalseSolution: '" .. src .. "' nicht lesbar") return end
    local L, err = S.solve(E.text(a * a) .. "=" .. E.text(b * b), x, o)
    if not L or not L[1].solutions then T.warn("\\algFalseSolution: " .. tostring(err)) return end
    -- die Seite mit der Wurzel wird gespiegelt
    local swap = not sides[1]:find("sqrt") and sides[2]:find("sqrt")
    if swap then a, b, sides[1], sides[2] = b, a, sides[2], sides[1] end
    local f, g = T.fun(a, x), T.fun(b, x)
    local P, xs, ys = {}, {}, {}
    for _, z in ipairs(L[1].solutions) do
      local v = z.x or E.value(z.t)
      local u, w = f(v), g(v)
      if u and w then
        P[#P + 1] = { x = v, t = z.t, y = w, ok = math.abs(u - w) < 1e-7 * math.max(1, math.abs(u)) }
        xs[#xs + 1], ys[#ys + 1] = v, w
      end
    end
    local X = T.plane(C, { funcs = { f, g, function(v) local y = f(v) return y and -y end }, xs = xs, ys = ys, x = T.vartex(C, x) })
    X.curve("alg curve" .. T.stage(C, 1), f)
    X.curve("alg second curve" .. T.stage(C, 1), g)
    X.curve("alg curve, densely dashed" .. T.stage(C, 3), function(v) local y = f(v) return y and -y end)
    local y0 = X.py(math.max(X.y1, math.min(0, X.y2)))
    for _, p in ipairs(P) do
      local st = T.stage(C, p.ok and 2 or 3)
      if math.abs(X.py(p.y) - y0) > 0.15 and X.inside(p.x, p.y) then C.o:line("alg guide" .. st, { X.px(p.x), y0 }, { X.px(p.x), X.py(p.y) }) end
      X.dot(p.x, p.y, (p.ok and "alg point" or "alg false point") .. st)
      if T.flag(m.labels, true) and X.inside(p.x, p.y) then
        local w = "$" .. T.vartex(C, x) .. "=" .. (T.pointtex(C, p)) .. "$\\\\" .. (p.ok and T.say(C, "Lösung", "solution") or T.say(C, "Scheinlösung", "false solution"))
        C.o:node("alg label, anchor=" .. (p.y >= 0 and "north west" or "north west") .. ", fill=white, fill opacity=0.85, text opacity=1, align=left" .. (p.ok and "" or ", text=algnegative") .. st, { X.px(p.x) + 0.12, X.py(p.y) - 0.08 }, T.hidden(C, w))
      end
    end
    if T.flag(m.names, true) then
      local r = function(s) return W.tex(W.read(s, "plain", o), o) end
      for i, e in ipairs { { r(sides[1]), "algcolor", 1 }, { r(sides[2]), "algsecond", 1 }, { "-" .. r(sides[1]), "algcolor", 3 } } do
        C.o:node("alg label, anchor=west, text=" .. e[2] .. T.stage(C, e[3]), { X.w + 0.35, X.h - 0.1 - 0.55 * (i - 1) }, "$y=" .. e[1] .. "$" .. (i == 3 and T.say(C, " (gestrichelt)", " (dashed)") or ""))
      end
    end
  end
end
