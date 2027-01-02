-- hhgym-analysis-theorems.lua -- Bibliothek theorems: Saetze mit Bild, Wortlaut und Beweis
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
  T.need("derivative,integral,limits")
  local A, S, E, K = T.A, T.S, T.E, T.K
  local abs, max, min, huge = math.abs, math.max, math.min, math.huge
  local function term(C, s) local t, err = A.term(s, C.o) if not E.is(t) then T.fail(err or "'" .. tostring(s) .. "' ist keine Zahl") end return t end
  local function val(t) return E.value(t, {}) end

  -- Namen mit Leerzeichen; weitere Schreibweisen
  local alias = { ["zero"] = "zero", ["bolzano"] = "zero", ["ivt"] = "intermediate value", ["mvt"] = "mean value", ["max min"] = "extreme value", ["weierstrass"] = "extreme value", ["ftc"] = "fundamental", ["fundamental theorem"] = "fundamental", ["integral mean value"] = "integral mean", ["hospital"] = "hospital" }
  local function theorem(list, s) s = K.trim(s):lower():gsub("%-", " ") s = alias[s] or s
    if list[s] then return s end
    local L = {} for k in pairs(list) do L[#L + 1] = k end table.sort(L)
    T.fail("Satz '" .. s .. "' unbekannt; es gibt " .. table.concat(L, ", "))
  end

  ----------------------------------------------------------------------
  -- Bilder
  ----------------------------------------------------------------------
  local draw = {}
  -- Intervallenden a, b an der x-Achse
  local function ends(F, a, b, f)
    for _, q in ipairs { { a, "a" }, { b, "b" } } do
      local x = val(q[1])
      local y = f(x)
      F:line("ana guide", { x, 0 }, { x, y == y and y or 0 })
      F:label { text = "$" .. q[2] .. "$", name = q[2], x = x, y = 0, side = (y == y and y or 0) >= 0 and "below" or "above", fixed = true, gap = 0.1, style = "ana tick label" }
    end
  end
  local function xi(F, X, name, f)
    for i, p in ipairs(X) do
      F:line("ana guide", { p.x, 0 }, { p.x, f(p.x) })
      F:label { text = T.math(name .. (#X > 1 and "_{" .. i .. "}" or "")), name = name:gsub("\\", "") .. (#X > 1 and i or ""), x = p.x, y = 0, side = f(p.x) >= 0 and "below" or "above", fixed = true, gap = 0.1, style = "ana tick label" }
    end
  end
  local function seg(F, f, a, b, style) F:curve(f, { style = style or "ana curve", from = val(a), to = val(b), label = T.curvename(F.C, f), name = f.name and f:symbol() }) end
  draw["intermediate value"] = function(F, m, f, a, b)
    local C = F.C
    local xa, xb = val(a), val(b)
    local c = m.value and T.num(C, m.value) or (2 * f(xa) + 3 * f(xb)) / 5
    local X = S.common(f, A.fromterm(m.value and term(C, m.value) or E.new(c), nil, f.var, f.o), { from = xa, to = xb })
    return function()
      local x1 = F:window()
      seg(F, f, a, b) T.dots(F, f, xa, xb)
      F:point(xa, f(xa)) F:point(xb, f(xb))
      ends(F, a, b, f)
      F:line("ana guide", { min(0, xa), f(xa) }, { xa, f(xa) }) F:line("ana guide", { min(0, xa), f(xb) }, { xb, f(xb) })
      F:label { text = "$f(a)$", name = "f(a)", x = min(0, xa), y = f(xa), side = "left", fixed = true, style = "ana tick label", free = true }
      F:label { text = "$f(b)$", name = "f(b)", x = min(0, xa), y = f(xb), side = "left", fixed = true, style = "ana tick label", free = true }
      F:next()
      F:line("ana theorem value", { min(0, xa), c }, { xb, c })
      F:label { text = "$c$", name = "c", x = min(0, xa), y = c, side = "left", fixed = true, style = "ana tick label", free = true }
      F:next()
      for _, p in ipairs(X) do F:point(p.x, c) end
      xi(F, X, "\\xi", f)
    end
  end
  draw.zero = function(F, m, f, a, b)
    local xa, xb = val(a), val(b)
    local X = S.zeros(f, { from = xa, to = xb })
    return function()
      seg(F, f, a, b) T.dots(F, f, xa, xb)
      F:point(xa, f(xa)) F:point(xb, f(xb))
      ends(F, a, b, f)
      F:next()
      for i, p in ipairs(X) do F:point(p.x, 0) F:label { text = T.math("\\xi" .. (#X > 1 and "_{" .. i .. "}" or "")), name = "xi" .. (#X > 1 and i or ""), x = p.x, y = 0, side = "below right", style = "ana tick label" } end
    end
  end
  draw["extreme value"] = function(F, m, f, a, b)
    local hi, lo = S.global(f, { from = val(a), to = val(b) })
    return function()
      seg(F, f, a, b) T.dots(F, f, val(a), val(b))
      ends(F, a, b, f)
      local L = { { hi, "x_{\\max}", "M" }, { lo, "x_{\\min}", "m" } }
      for _, q in ipairs(L) do
        F:next()
        if #q[1].at > 0 then
          local p = q[1].at[1]
          F:line("ana theorem value", { min(0, val(a)), q[1].y }, { val(b), q[1].y })
          F:label { text = "$" .. q[3] .. "$", name = q[3], x = min(0, val(a)), y = q[1].y, side = "left", fixed = true, style = "ana tick label", free = true }
          F:point(p.x, q[1].y)
          if abs(p.x - val(a)) > 1e-9 and abs(p.x - val(b)) > 1e-9 then F:line("ana guide", { p.x, 0 }, { p.x, q[1].y }) end
        end
      end
    end
  end
  draw["mean value"] = function(F, m, f, a, b)
    local xa, xb = val(a), val(b)
    local k = (f:at(b) - f:at(a)) / (b - a)
    local X = {}
    for _, p in ipairs(S.common(f:diff(), A.fromterm(k, nil, f.var, f.o), { from = xa, to = xb })) do if p.x > xa + 1e-9 and p.x < xb - 1e-9 then X[#X + 1] = p end end
    return function()
      seg(F, f, a, b) T.dots(F, f, xa, xb)
      ends(F, a, b, f)
      F:next()
      F:line("ana secant", { xa, f(xa) }, { xb, f(xb) })
      F:point(xa, f(xa)) F:point(xb, f(xb))
      F:next()
      for _, p in ipairs(X) do
        local u, v = F:extend({ p.x, f(p.x) }, { p.x + 1, f(p.x) + val(k) }, 1.3)
        if u then F:line("ana tangent", u, v) end
        F:point(p.x, f(p.x))
      end
      xi(F, X, "\\xi", f)
    end
  end
  draw.rolle = draw["mean value"]
  draw.monotonicity = function(F, m, f, a, b)
    return function()
      for _, v in ipairs((S.monotony(f, { from = val(a), to = val(b) }))) do
        F:curve(f, { style = v.s >= 0 and "ana increasing" or "ana decreasing", from = v.xa, to = v.xb })
        local x = (v.xa + v.xb) / 2
        F:label { text = v.s > 0 and "$f'>0$" or v.s < 0 and "$f'<0$" or "$f'=0$", name = "f'" , key = T.tidy(x), x = x, y = f(x), style = "ana point label" }
      end
      ends(F, a, b, f)
    end
  end
  draw["integral mean"] = function(F, m, f, a, b) return T.cmd.MeanValue(F, m, { F.source, F.a, F.b }) end
  draw.fundamental = function(F, m, f, a, b)
    local xa, x0 = val(a), val(b)
    local h = m.h and T.num(F.C, m.h) or 0.15 * (x0 - xa) + 0.2
    F:see(0, x0 + 3 * h + 0.5, 0, f(x0 + h) * 1.15)
    return function()
      F:tex("\\tkzFnArea[ana area, domain=" .. T.tidy(xa) .. ":" .. T.tidy(x0) .. "](" .. F:def(f) .. ")")
      F:next()
      F:tex("\\tkzFnArea[ana negative area, domain=" .. T.tidy(x0) .. ":" .. T.tidy(x0 + h) .. "](" .. F:def(f) .. ")")
      F:graph(f)
      F:line("ana theorem box", { x0, 0 }, { x0, f(x0) }, { x0 + h, f(x0) }, { x0 + h, 0 })
      for _, q in ipairs { { xa, "a" }, { x0, "x_0" }, { x0 + h, "x_0+h" } } do F:label { text = "$" .. q[2] .. "$", name = q[2], x = q[1], y = 0, side = q[2] == "x_0+h" and "below right" or "below", gap = 0.1, fixed = true, style = "ana tick label" } end
      F:label { text = "$F(x_0)$", name = "F", x = (xa + x0) / 2, y = f((xa + x0) / 2) / 2, center = true, style = "ana area label" }
      F:label { text = "$f(x_0)\\cdot h$", name = "fh", x = x0 + h, y = f(x0 + h) * 0.45, side = "right", style = "ana area label" }
    end
  end
  draw["uniform continuity"] = function(F, m, f, a, b)
    local C = F.C
    local eps, d = T.num(C, m.epsilon) or 0.5, T.num(C, m.delta) or 0.3
    local n = tonumber(m.n) or 4
    return function()
      F:graph(f, { from = val(a), to = val(b) })
      for i = 1, n do
        F:next()
        local x = val(a) + d + (val(b) - val(a) - 2 * d) * ((i - 1) / max(1, n - 1)) ^ 1.6
        local y = f(x)
        if y == y then
          local ok = true
          for k = -20, 20 do local z = f(x + d * k / 20) if z ~= z or abs(z - y) > eps then ok = false end end
          F:area(ok and "ana box" or "ana bad box", { { x - d, y - eps }, { x + d, y - eps }, { x + d, y + eps }, { x - d, y + eps } })
          F:point(x, y)
        end
      end
    end
  end
  -- Folge mit Schranken a, b; eine Teilfolge laeuft auf einen Haeufungswert zu
  draw["bolzano weierstrass"] = function(F, m)
    local C = F.C
    local q = T.sequence(C, F.source)
    local n = tonumber(m.n) or 25
    local r = T.sequencelimit(C, q)
    local lo, hi = val(term(C, F.a)), val(term(C, F.b))
    F:scene().var = "n"
    if F:scene().m.ylabel == nil then F:scene().m.ylabel = "$" .. q.name .. "_n$" end
    F.want = {} F:see(-0.5, n + 0.8, min(0, lo) - 0.1 * (hi - lo), max(0, hi) + 0.12 * (hi - lo))
    local g = r.kind == "finite" and r.x
    if not g and q.cluster and q.cluster.parts then local e = q.cluster.parts[#q.cluster.parts].hi g = type(e) == "table" and e.x or nil end
    if not g then g = -huge for i = 200, 800 do local y = q.at(i) if y == y then g = max(g, y) end end end
    return function()
      local x1, x2 = F:window()
      F:line("ana asymptote", { x1, lo }, { x2, lo }) F:line("ana asymptote", { x1, hi }, { x2, hi })
      local best = huge
      local sub = {}
      for i = q.first, n do local y = q.at(i) local d = abs(y - g) if d < best - 1e-12 or d < 1e-12 then best = min(best, d) sub[i] = true end end
      for i = q.first, n do if not sub[i] then F:point(i, q.at(i), "ana outside term") end end
      F:next()
      F:line("ana limit line", { x1, g }, { x2, g })
      local P = {}
      for i = q.first, n do if sub[i] then P[#P + 1] = { i, q.at(i) } end end
      if #P > 1 then F:line("ana connect", table.unpack(P)) end
      for _, p in ipairs(P) do F:point(p[1], p[2], "ana term") end
      F:label { text = "$g$", name = "g", x = x2, y = g, side = "right", style = "ana point label", free = true }
    end
  end
  T.known.Theorem = "value;h;n;epsilon;delta;label"
  function T.cmd.Theorem(F, m, args)
    local name = theorem(draw, args[1])
    F.source, F.a, F.b = args[2], args[3], args[4]
    if name == "bolzano weierstrass" then return draw[name](F, m) end
    local f = F:read(args[2])
    local a, b = term(F.C, args[3]), term(F.C, args[4])
    local xa, xb = val(a), val(b)
    local y1, y2 = 0, 0
    for i = 0, 200 do local y = f(xa + (xb - xa) * i / 200) if y == y and abs(y) < huge then y1, y2 = min(y1, y), max(y2, y) end end
    if name == "uniform continuity" then y2 = min(y2, 6) end
    local w, h = xb - xa, max(y2 - y1, 0.5)
    F:see(min(0, xa) - 0.12 * w, xb + 0.12 * w, y1 - 0.15 * h, y2 + 0.15 * h)
    if F:scene().m.ticks == nil and name ~= "uniform continuity" and name ~= "integral mean" then F:scene().m.ticks = "none" end
    return draw[name](F, m, f, a, b)
  end

  ----------------------------------------------------------------------
  -- Wortlaut
  ----------------------------------------------------------------------
  local texts = {
    zero = { "Nullstellensatz", "Zero theorem (Bolzano)", "Ist $f$ auf $[a;b]$ stetig und haben $f(a)$ und $f(b)$ verschiedene Vorzeichen, dann hat $f$ in $]a;b[$ mindestens eine Nullstelle.", "If $f$ is continuous on $[a,b]$ and $f(a)$ and $f(b)$ have opposite signs, then $f$ has at least one zero in $(a,b)$." },
    ["intermediate value"] = { "Zwischenwertsatz", "Intermediate value theorem", "Ist $f$ auf $[a;b]$ stetig und liegt $c$ zwischen $f(a)$ und $f(b)$, dann gibt es ein $\\xi\\in[a;b]$ mit $f(\\xi)=c$.", "If $f$ is continuous on $[a,b]$ and $c$ lies between $f(a)$ and $f(b)$, then there is a $\\xi\\in[a,b]$ with $f(\\xi)=c$." },
    ["extreme value"] = { "Satz vom Maximum und Minimum", "Extreme value theorem", "Ist $f$ auf dem abgeschlossenen Intervall $[a;b]$ stetig, dann nimmt $f$ dort einen größten und einen kleinsten Wert an.", "If $f$ is continuous on the closed interval $[a,b]$, then $f$ attains a largest and a smallest value there." },
    rolle = { "Satz von Rolle", "Rolle's theorem", "Ist $f$ auf $[a;b]$ stetig, in $]a;b[$ differenzierbar und $f(a)=f(b)$, dann gibt es ein $\\xi\\in{]a;b[}$ mit $f'(\\xi)=0$.", "If $f$ is continuous on $[a,b]$, differentiable on $(a,b)$ and $f(a)=f(b)$, then there is a $\\xi\\in(a,b)$ with $f'(\\xi)=0$." },
    ["mean value"] = { "Mittelwertsatz der Differentialrechnung", "Mean value theorem", "Ist $f$ auf $[a;b]$ stetig und in $]a;b[$ differenzierbar, dann gibt es ein $\\xi\\in{]a;b[}$ mit $f'(\\xi)=\\frac{f(b)-f(a)}{b-a}$.", "If $f$ is continuous on $[a,b]$ and differentiable on $(a,b)$, then there is a $\\xi\\in(a,b)$ with $f'(\\xi)=\\frac{f(b)-f(a)}{b-a}$." },
    monotonicity = { "Monotoniesatz", "Monotonicity theorem", "Ist $f$ auf einem Intervall differenzierbar und dort überall $f'(x)>0$ (bzw. $f'(x)<0$), dann ist $f$ dort streng monoton wachsend (bzw. fallend). Die Umkehrung gilt nicht: $f(x)=x^3$ wächst streng, obwohl $f'(0)=0$ ist.", "If $f$ is differentiable on an interval with $f'(x)>0$ (or $f'(x)<0$) everywhere, then $f$ is strictly increasing (or decreasing) there. The converse is false: $f(x)=x^3$ increases strictly although $f'(0)=0$." },
    ["integral mean"] = { "Mittelwertsatz der Integralrechnung", "Mean value theorem for integrals", "Ist $f$ auf $[a;b]$ stetig, dann gibt es ein $\\xi\\in[a;b]$ mit $\\int_a^b f(x)\\,\\mathrm{d}x=f(\\xi)\\cdot(b-a)$.", "If $f$ is continuous on $[a,b]$, then there is a $\\xi\\in[a,b]$ with $\\int_a^b f(x)\\,\\mathrm{d}x=f(\\xi)\\cdot(b-a)$." },
    fundamental = { "Hauptsatz der Differential- und Integralrechnung", "Fundamental theorem of calculus", "Ist $f$ auf $[a;b]$ stetig, dann ist $F(x)=\\int_a^x f(t)\\,\\mathrm{d}t$ differenzierbar mit $F'(x)=f(x)$. Für jede Stammfunktion $G$ von $f$ gilt $\\int_a^b f(x)\\,\\mathrm{d}x=G(b)-G(a)$.", "If $f$ is continuous on $[a,b]$, then $F(x)=\\int_a^x f(t)\\,\\mathrm{d}t$ is differentiable with $F'(x)=f(x)$. For every antiderivative $G$ of $f$, $\\int_a^b f(x)\\,\\mathrm{d}x=G(b)-G(a)$." },
    ["bolzano weierstrass"] = { "Satz von Bolzano und Weierstraß", "Bolzano--Weierstrass theorem", "Jede beschränkte Folge reeller Zahlen hat eine konvergente Teilfolge.", "Every bounded sequence of real numbers has a convergent subsequence." },
    ["uniform continuity"] = { "Gleichmäßige Stetigkeit", "Uniform continuity", "$f$ heißt auf $D$ gleichmäßig stetig, wenn es zu jedem $\\varepsilon>0$ ein $\\delta>0$ gibt, das für alle Stellen zugleich passt: $|x-y|<\\delta\\Rightarrow|f(x)-f(y)|<\\varepsilon$ für alle $x,y\\in D$. Auf einem abgeschlossenen Intervall $[a;b]$ ist jede stetige Funktion gleichmäßig stetig.", "$f$ is uniformly continuous on $D$ if for every $\\varepsilon>0$ there is a $\\delta>0$ that works for all places at once: $|x-y|<\\delta\\Rightarrow|f(x)-f(y)|<\\varepsilon$ for all $x,y\\in D$. On a closed interval $[a,b]$ every continuous function is uniformly continuous." },
    hospital = { "Regel von de l'Hospital", "L'Hospital's rule", "Sind $f$ und $g$ in der Nähe von $a$ differenzierbar mit $g'(x)\\neq 0$, gilt $f(x)\\to 0$ und $g(x)\\to 0$ für $x\\to a$ und existiert $\\lim_{x\\to a}\\frac{f'(x)}{g'(x)}$, dann ist $\\lim_{x\\to a}\\frac{f(x)}{g(x)}=\\lim_{x\\to a}\\frac{f'(x)}{g'(x)}$. Dasselbe gilt, wenn beide Funktionen gegen $\\pm\\infty$ gehen, und für $x\\to\\pm\\infty$.", "If $f$ and $g$ are differentiable near $a$ with $g'(x)\\neq 0$, if $f(x)\\to 0$ and $g(x)\\to 0$ as $x\\to a$, and if $\\lim_{x\\to a}\\frac{f'(x)}{g'(x)}$ exists, then $\\lim_{x\\to a}\\frac{f(x)}{g(x)}=\\lim_{x\\to a}\\frac{f'(x)}{g'(x)}$. The same holds if both functions tend to $\\pm\\infty$, and for $x\\to\\pm\\infty$." },
    ["cauchy mean value"] = { "Erweiterter Mittelwertsatz", "Cauchy's mean value theorem", "Sind $f$ und $g$ auf $[a;b]$ stetig und in $]a;b[$ differenzierbar mit $g'(x)\\neq 0$, dann gibt es ein $\\xi\\in{]a;b[}$ mit $\\frac{f(b)-f(a)}{g(b)-g(a)}=\\frac{f'(\\xi)}{g'(\\xi)}$.", "If $f$ and $g$ are continuous on $[a,b]$ and differentiable on $(a,b)$ with $g'(x)\\neq 0$, then there is a $\\xi\\in(a,b)$ with $\\frac{f(b)-f(a)}{g(b)-g(a)}=\\frac{f'(\\xi)}{g'(\\xi)}$." },
    ["cauchy criterion"] = { "Cauchy-Kriterium", "Cauchy criterion", "Eine Folge $(a_n)$ konvergiert genau dann, wenn es zu jedem $\\varepsilon>0$ ein $N$ gibt, so dass $|a_n-a_m|<\\varepsilon$ für alle $n,m\\geq N$ gilt.", "A sequence $(a_n)$ converges if and only if for every $\\varepsilon>0$ there is an $N$ such that $|a_n-a_m|<\\varepsilon$ for all $n,m\\geq N$." },
    ["monotone convergence"] = { "Monotoniekriterium", "Monotone convergence theorem", "Jede monotone und beschränkte Folge konvergiert, eine wachsende gegen ihr Supremum, eine fallende gegen ihr Infimum.", "Every monotone bounded sequence converges, an increasing one to its supremum, a decreasing one to its infimum." },
    squeeze = { "Einschnürungssatz", "Squeeze theorem", "Gilt $g(x)\\leq f(x)\\leq h(x)$ in der Nähe von $a$ und $\\lim_{x\\to a}g(x)=\\lim_{x\\to a}h(x)=L$, dann ist auch $\\lim_{x\\to a}f(x)=L$.", "If $g(x)\\leq f(x)\\leq h(x)$ near $a$ and $\\lim_{x\\to a}g(x)=\\lim_{x\\to a}h(x)=L$, then $\\lim_{x\\to a}f(x)=L$ as well." },
    supremum = { "Supremumseigenschaft", "Least upper bound property", "Jede nicht leere, nach oben beschränkte Menge reeller Zahlen hat eine kleinste obere Schranke, das Supremum.", "Every non-empty set of real numbers that is bounded above has a least upper bound, the supremum." },
    ["fixed point"] = { "Fixpunktsatz von Banach", "Banach fixed point theorem", "Bildet $f$ das Intervall $[a;b]$ in sich ab und gilt $|f(x)-f(y)|\\leq q\\cdot|x-y|$ mit einem $q<1$, dann hat $f$ genau einen Fixpunkt $x^*$, und jede Folge $x_{n+1}=f(x_n)$ konvergiert gegen $x^*$.", "If $f$ maps $[a,b]$ into itself and $|f(x)-f(y)|\\leq q\\cdot|x-y|$ with some $q<1$, then $f$ has exactly one fixed point $x^*$, and every sequence $x_{n+1}=f(x_n)$ converges to $x^*$." },
    ["differentiable continuous"] = { "Differenzierbarkeit und Stetigkeit", "Differentiability and continuity", "Ist $f$ an der Stelle $x_0$ differenzierbar, dann ist $f$ dort stetig. Die Umkehrung gilt nicht, wie $f(x)=|x|$ an der Stelle $0$ zeigt.", "If $f$ is differentiable at $x_0$, then $f$ is continuous there. The converse is false, as $f(x)=|x|$ at $0$ shows." },
    taylor = { "Satz von Taylor", "Taylor's theorem", "Ist $f$ auf einem Intervall $(n+1)$-mal differenzierbar, dann gibt es zu $a$ und $x$ daraus ein $\\xi$ zwischen $a$ und $x$ mit $f(x)=\\sum_{k=0}^{n}\\frac{f^{(k)}(a)}{k!}(x-a)^k+\\frac{f^{(n+1)}(\\xi)}{(n+1)!}(x-a)^{n+1}$.", "If $f$ is $(n+1)$ times differentiable on an interval, then for $a$ and $x$ in it there is a $\\xi$ between $a$ and $x$ with $f(x)=\\sum_{k=0}^{n}\\frac{f^{(k)}(a)}{k!}(x-a)^k+\\frac{f^{(n+1)}(\\xi)}{(n+1)!}(x-a)^{n+1}$." },
  }
  T.textknown.Statement = "title"
  function T.texts.Statement(C, m, args)
    local t = texts[theorem(texts, args[1])]
    local title = m.title and m.title ~= true and K.stripbraces(m.title) or T.say(C, t[1], t[2])
    return (m.title == "none" and "" or "\\textbf{" .. title .. ".} ") .. T.say(C, t[3], t[4])
  end

  ----------------------------------------------------------------------
  -- Beweise: Liste von { "t", de, en } (Text), { "m", Formel }, { "c", links, { Glieder } }, { "n" } (naechster Schritt)
  ----------------------------------------------------------------------
  local proofs = {
    rolle = {
      { "t", "$f$ ist auf $[a;b]$ stetig, hat dort also ein Maximum $M$ und ein Minimum $m$.", "$f$ is continuous on $[a,b]$, so it has a maximum $M$ and a minimum $m$ there." },
      { "t", "Fall 1: $M=m$. Dann ist $f$ konstant und $f'(\\xi)=0$ für jedes $\\xi$.", "Case 1: $M=m$. Then $f$ is constant and $f'(\\xi)=0$ for every $\\xi$." },
      { "n" },
      { "t", "Fall 2: $M>m$. Wegen $f(a)=f(b)$ wird mindestens einer der beiden Werte an einer Stelle $\\xi$ im Innern angenommen, etwa $M$. Dann gilt", "Case 2: $M>m$. Since $f(a)=f(b)$, at least one of the two values is attained at an interior point $\\xi$, say $M$. Then" },
      { "m", "\\frac{f(x)-f(\\xi)}{x-\\xi}\\geq 0\\;(x<\\xi),\\qquad\\frac{f(x)-f(\\xi)}{x-\\xi}\\leq 0\\;(x>\\xi)." },
      { "t", "Für $x\\to\\xi$ folgt $f'(\\xi)\\geq 0$ und $f'(\\xi)\\leq 0$, also $f'(\\xi)=0$.", "As $x\\to\\xi$ this gives $f'(\\xi)\\geq 0$ and $f'(\\xi)\\leq 0$, hence $f'(\\xi)=0$." },
    },
    ["mean value"] = {
      { "t", "Die Sekante wird von $f$ abgezogen:", "Subtract the secant from $f$:" },
      { "m", "h(x)=f(x)-f(a)-\\frac{f(b)-f(a)}{b-a}\\,(x-a)" },
      { "t", "$h$ ist auf $[a;b]$ stetig, in $]a;b[$ differenzierbar, und es gilt $h(a)=h(b)=0$.", "$h$ is continuous on $[a,b]$, differentiable on $(a,b)$, and $h(a)=h(b)=0$." },
      { "n" },
      { "t", "Nach dem Satz von Rolle gibt es ein $\\xi\\in{]a;b[}$ mit", "By Rolle's theorem there is a $\\xi\\in(a,b)$ with" },
      { "m", "0=h'(\\xi)=f'(\\xi)-\\frac{f(b)-f(a)}{b-a}\\;\\Leftrightarrow\\;f'(\\xi)=\\frac{f(b)-f(a)}{b-a}." },
    },
    ["cauchy mean value"] = {
      { "t", "Es ist $g(a)\\neq g(b)$, sonst gäbe es nach Rolle eine Stelle mit $g'=0$. Man betrachtet", "We have $g(a)\\neq g(b)$, otherwise Rolle's theorem would give a place with $g'=0$. Consider" },
      { "m", "h(x)=f(x)-f(a)-\\frac{f(b)-f(a)}{g(b)-g(a)}\\,\\bigl(g(x)-g(a)\\bigr)." },
      { "t", "Es gilt $h(a)=h(b)=0$, also gibt es nach Rolle ein $\\xi$ mit $h'(\\xi)=0$:", "Since $h(a)=h(b)=0$, Rolle's theorem gives a $\\xi$ with $h'(\\xi)=0$:" },
      { "m", "f'(\\xi)=\\frac{f(b)-f(a)}{g(b)-g(a)}\\cdot g'(\\xi)." },
    },
    monotonicity = {
      { "t", "Seien $x_1<x_2$ zwei Stellen des Intervalls. Nach dem Mittelwertsatz gibt es ein $\\xi$ dazwischen mit", "Let $x_1<x_2$ be two places in the interval. By the mean value theorem there is a $\\xi$ in between with" },
      { "m", "f(x_2)-f(x_1)=f'(\\xi)\\cdot(x_2-x_1)." },
      { "t", "Aus $f'(\\xi)>0$ und $x_2-x_1>0$ folgt $f(x_1)<f(x_2)$. Für $f'<0$ dreht sich das Zeichen um.", "From $f'(\\xi)>0$ and $x_2-x_1>0$ follows $f(x_1)<f(x_2)$. For $f'<0$ the sign is reversed." },
    },
    zero = {
      { "t", "Sei $f(a)<0<f(b)$. Man halbiert $[a;b]$: Ist der Wert in der Mitte $c$ null, ist man fertig. Sonst nimmt man die Hälfte, an deren Enden $f$ verschiedene Vorzeichen hat.", "Let $f(a)<0<f(b)$. Bisect $[a,b]$: if the value at the midpoint $c$ is zero, we are done. Otherwise take the half at whose ends $f$ has opposite signs." },
      { "n" },
      { "t", "So entsteht eine Intervallschachtelung $[a_n;b_n]$ mit $f(a_n)<0<f(b_n)$ und $b_n-a_n=\\frac{b-a}{2^n}\\to 0$. Sie hat genau eine gemeinsame Zahl $\\xi$, und $a_n\\to\\xi$, $b_n\\to\\xi$.", "This gives nested intervals $[a_n,b_n]$ with $f(a_n)<0<f(b_n)$ and $b_n-a_n=\\frac{b-a}{2^n}\\to 0$. They have exactly one common number $\\xi$, and $a_n\\to\\xi$, $b_n\\to\\xi$." },
      { "n" },
      { "t", "Weil $f$ stetig ist, gilt", "Because $f$ is continuous," },
      { "m", "f(\\xi)=\\lim_{n\\to\\infty}f(a_n)\\leq 0,\\qquad f(\\xi)=\\lim_{n\\to\\infty}f(b_n)\\geq 0," },
      { "t", "also $f(\\xi)=0$.", "hence $f(\\xi)=0$." },
    },
    ["intermediate value"] = {
      { "t", "Für $c=f(a)$ oder $c=f(b)$ ist nichts zu zeigen. Sonst ist $g(x)=f(x)-c$ auf $[a;b]$ stetig, und $g(a)$ und $g(b)$ haben verschiedene Vorzeichen.", "For $c=f(a)$ or $c=f(b)$ there is nothing to show. Otherwise $g(x)=f(x)-c$ is continuous on $[a,b]$, and $g(a)$ and $g(b)$ have opposite signs." },
      { "t", "Nach dem Nullstellensatz gibt es ein $\\xi$ mit $g(\\xi)=0$, also $f(\\xi)=c$.", "By the zero theorem there is a $\\xi$ with $g(\\xi)=0$, that is $f(\\xi)=c$." },
    },
    ["extreme value"] = {
      { "t", "Sei $M$ das Supremum der Werte von $f$ auf $[a;b]$ (zunächst ist $M=\\infty$ möglich). Es gibt eine Folge $(x_n)$ in $[a;b]$ mit $f(x_n)\\to M$.", "Let $M$ be the supremum of the values of $f$ on $[a,b]$ ($M=\\infty$ is possible at first). There is a sequence $(x_n)$ in $[a,b]$ with $f(x_n)\\to M$." },
      { "n" },
      { "t", "Die Folge ist beschränkt, nach Bolzano und Weierstraß hat sie eine konvergente Teilfolge $x_{n_k}\\to\\xi$. Weil das Intervall abgeschlossen ist, liegt $\\xi$ in $[a;b]$.", "The sequence is bounded, so by Bolzano--Weierstrass it has a convergent subsequence $x_{n_k}\\to\\xi$. Since the interval is closed, $\\xi$ lies in $[a,b]$." },
      { "n" },
      { "t", "Aus der Stetigkeit folgt $f(\\xi)=\\lim_{k\\to\\infty}f(x_{n_k})=M$. Also ist $M$ endlich und wird angenommen. Für das Minimum betrachtet man $-f$.", "By continuity $f(\\xi)=\\lim_{k\\to\\infty}f(x_{n_k})=M$. So $M$ is finite and attained. For the minimum consider $-f$." },
    },
    ["bolzano weierstrass"] = {
      { "t", "Alle Glieder liegen in einem Intervall $[a;b]$. Man halbiert es und behält eine Hälfte, in der unendlich viele Glieder liegen, und so weiter.", "All terms lie in an interval $[a,b]$. Bisect it and keep a half that contains infinitely many terms, and so on." },
      { "n" },
      { "t", "Die Intervallschachtelung hat genau eine gemeinsame Zahl $g$. Wählt man aus dem $k$-ten Intervall ein Glied $a_{n_k}$ mit $n_k>n_{k-1}$, dann gilt", "The nested intervals have exactly one common number $g$. Choosing from the $k$th interval a term $a_{n_k}$ with $n_k>n_{k-1}$ gives" },
      { "m", "|a_{n_k}-g|\\leq\\frac{b-a}{2^k}\\to 0." },
    },
    ["integral mean"] = {
      { "t", "$f$ ist stetig, hat also auf $[a;b]$ ein Minimum $m$ und ein Maximum $M$. Aus $m\\leq f(x)\\leq M$ folgt", "$f$ is continuous, so it has a minimum $m$ and a maximum $M$ on $[a,b]$. From $m\\leq f(x)\\leq M$ follows" },
      { "m", "m\\leq\\frac{1}{b-a}\\int_a^b f(x)\\,\\mathrm{d}x\\leq M." },
      { "t", "Nach dem Zwischenwertsatz wird dieser Wert an einer Stelle $\\xi$ angenommen.", "By the intermediate value theorem this value is attained at some $\\xi$." },
    },
    fundamental = {
      { "t", "Für $h\\neq 0$ gilt nach dem Mittelwertsatz der Integralrechnung mit einem $\\xi_h$ zwischen $x$ und $x+h$", "For $h\\neq 0$ the mean value theorem for integrals gives, with some $\\xi_h$ between $x$ and $x+h$," },
      { "c", "\\frac{F(x+h)-F(x)}{h}", { "=\\frac{1}{h}\\int_x^{x+h}f(t)\\,\\mathrm{d}t", "=f(\\xi_h)" } },
      { "t", "Für $h\\to 0$ geht $\\xi_h\\to x$, und weil $f$ stetig ist, $f(\\xi_h)\\to f(x)$. Also ist $F'(x)=f(x)$.", "As $h\\to 0$, $\\xi_h\\to x$, and since $f$ is continuous, $f(\\xi_h)\\to f(x)$. Hence $F'(x)=f(x)$." },
      { "n" },
      { "t", "Ist $G$ eine beliebige Stammfunktion, dann ist $(G-F)'=0$, also nach dem Monotoniesatz $G=F+C$. Wegen $F(a)=0$ folgt", "If $G$ is any antiderivative, then $(G-F)'=0$, so $G=F+C$ by the mean value theorem. Since $F(a)=0$," },
      { "m", "G(b)-G(a)=F(b)-F(a)=\\int_a^b f(x)\\,\\mathrm{d}x." },
    },
    hospital = {
      { "t", "Gezeigt wird der Fall $f(x)\\to 0$, $g(x)\\to 0$ für $x\\to a$. Man setzt $f(a)=g(a)=0$, dann sind $f$ und $g$ an der Stelle $a$ stetig.", "We show the case $f(x)\\to 0$, $g(x)\\to 0$ as $x\\to a$. Put $f(a)=g(a)=0$, then $f$ and $g$ are continuous at $a$." },
      { "n" },
      { "t", "Nach dem erweiterten Mittelwertsatz gibt es zu jedem $x\\neq a$ ein $\\xi_x$ zwischen $a$ und $x$ mit", "By Cauchy's mean value theorem, for every $x\\neq a$ there is a $\\xi_x$ between $a$ and $x$ with" },
      { "m", "\\frac{f(x)}{g(x)}=\\frac{f(x)-f(a)}{g(x)-g(a)}=\\frac{f'(\\xi_x)}{g'(\\xi_x)}." },
      { "t", "Für $x\\to a$ geht auch $\\xi_x\\to a$, und die rechte Seite hat den vorausgesetzten Grenzwert.", "As $x\\to a$, $\\xi_x\\to a$ as well, and the right-hand side has the limit that was assumed." },
    },
    ["differentiable continuous"] = {
      { "m", "f(x)-f(x_0)=\\frac{f(x)-f(x_0)}{x-x_0}\\cdot(x-x_0)\\;\\to\\;f'(x_0)\\cdot 0=0\\quad(x\\to x_0)" },
      { "t", "Also ist $\\lim_{x\\to x_0}f(x)=f(x_0)$.", "Hence $\\lim_{x\\to x_0}f(x)=f(x_0)$." },
    },
    ["sum rule"] = {
      { "c", "\\frac{(u+v)(x+h)-(u+v)(x)}{h}", { "=\\frac{u(x+h)-u(x)}{h}+\\frac{v(x+h)-v(x)}{h}", "\\to u'(x)+v'(x)\\quad(h\\to 0)" } },
    },
    ["product rule"] = {
      { "t", "Im Zähler wird $u(x)\\cdot v(x+h)$ abgezogen und addiert:", "In the numerator $u(x)\\cdot v(x+h)$ is subtracted and added:" },
      { "c", "\\frac{u(x+h)v(x+h)-u(x)v(x)}{h}", { "=\\frac{u(x+h)-u(x)}{h}\\cdot v(x+h)+u(x)\\cdot\\frac{v(x+h)-v(x)}{h}", "\\to u'(x)v(x)+u(x)v'(x)\\quad(h\\to 0)" } },
      { "t", "Dabei geht $v(x+h)\\to v(x)$, weil $v$ als differenzierbare Funktion stetig ist.", "Here $v(x+h)\\to v(x)$, because $v$ is differentiable and hence continuous." },
    },
    ["quotient rule"] = {
      { "t", "Für $q=\\frac{u}{v}$ gilt $u=q\\cdot v$, also nach der Produktregel (wenn $q$ differenzierbar ist)", "For $q=\\frac{u}{v}$ we have $u=q\\cdot v$, so by the product rule (if $q$ is differentiable)" },
      { "m", "u'=q'v+qv'\\;\\Leftrightarrow\\;q'=\\frac{u'-\\frac{u}{v}\\,v'}{v}=\\frac{u'v-uv'}{v^2}." },
      { "t", "Dass $q$ differenzierbar ist, folgt aus", "That $q$ is differentiable follows from" },
      { "m", "\\frac{1}{h}\\left(\\frac{1}{v(x+h)}-\\frac{1}{v(x)}\\right)=-\\frac{v(x+h)-v(x)}{h}\\cdot\\frac{1}{v(x+h)\\,v(x)}\\to-\\frac{v'(x)}{v(x)^2}." },
    },
    ["chain rule"] = {
      { "t", "Sei $y=v(x)$. Man setzt", "Let $y=v(x)$. Put" },
      { "m", "D(k)=\\begin{cases}\\frac{u(y+k)-u(y)}{k}&k\\neq 0\\\\u'(y)&k=0\\end{cases}" },
      { "t", "$D$ ist an der Stelle $0$ stetig, und $u(y+k)-u(y)=D(k)\\cdot k$ gilt auch für $k=0$.", "$D$ is continuous at $0$, and $u(y+k)-u(y)=D(k)\\cdot k$ also holds for $k=0$." },
      { "n" },
      { "t", "Mit $k=v(x+h)-v(x)$, das für $h\\to 0$ gegen $0$ geht, folgt", "With $k=v(x+h)-v(x)$, which tends to $0$ as $h\\to 0$," },
      { "c", "\\frac{u(v(x+h))-u(v(x))}{h}", { "=D(k)\\cdot\\frac{v(x+h)-v(x)}{h}", "\\to u'(v(x))\\cdot v'(x)\\quad(h\\to 0)" } },
    },
    ["inverse derivative"] = {
      { "t", "Sei $f$ streng monoton und stetig, $y_0=f(x_0)$ und $f'(x_0)\\neq 0$. Mit $y=f(x)$ gilt", "Let $f$ be strictly monotone and continuous, $y_0=f(x_0)$ and $f'(x_0)\\neq 0$. With $y=f(x)$," },
      { "m", "\\frac{f^{-1}(y)-f^{-1}(y_0)}{y-y_0}=\\frac{x-x_0}{f(x)-f(x_0)}=\\frac{1}{\\frac{f(x)-f(x_0)}{x-x_0}}\\to\\frac{1}{f'(x_0)}," },
      { "t", "denn mit $y\\to y_0$ geht auch $x=f^{-1}(y)\\to x_0$.", "because $y\\to y_0$ implies $x=f^{-1}(y)\\to x_0$." },
    },
    ["power rule"] = {
      { "t", "Für $n\\in\\mathbb{N}$, $n\\geq 1$, mit dem binomischen Lehrsatz:", "For $n\\in\\mathbb{N}$, $n\\geq 1$, by the binomial theorem:" },
      { "c", "\\frac{(x+h)^n-x^n}{h}", { "=\\frac{n\\,x^{n-1}h+\\binom{n}{2}x^{n-2}h^2+\\dots+h^n}{h}", "=n\\,x^{n-1}+h\\cdot\\left(\\binom{n}{2}x^{n-2}+\\dots+h^{n-2}\\right)", "\\to n\\,x^{n-1}\\quad(h\\to 0)" } },
    },
    ["monotone convergence"] = {
      { "t", "Sei $(a_n)$ wachsend und nach oben beschränkt, $s$ das Supremum der Glieder und $\\varepsilon>0$.", "Let $(a_n)$ be increasing and bounded above, $s$ the supremum of its terms and $\\varepsilon>0$." },
      { "t", "$s-\\varepsilon$ ist keine obere Schranke, also gibt es ein $N$ mit $a_N>s-\\varepsilon$. Für alle $n\\geq N$ folgt $s-\\varepsilon<a_N\\leq a_n\\leq s$, also $|a_n-s|<\\varepsilon$.", "$s-\\varepsilon$ is not an upper bound, so there is an $N$ with $a_N>s-\\varepsilon$. For all $n\\geq N$, $s-\\varepsilon<a_N\\leq a_n\\leq s$, hence $|a_n-s|<\\varepsilon$." },
    },
    squeeze = {
      { "t", "Zu $\\varepsilon>0$ gibt es ein $\\delta>0$, so dass für $0<|x-a|<\\delta$ gilt", "For $\\varepsilon>0$ there is a $\\delta>0$ such that for $0<|x-a|<\\delta$" },
      { "m", "L-\\varepsilon<g(x)\\leq f(x)\\leq h(x)<L+\\varepsilon," },
      { "t", "also $|f(x)-L|<\\varepsilon$.", "hence $|f(x)-L|<\\varepsilon$." },
    },
    dirichlet = {
      { "t", "$f(x)=1$ für rationale und $f(x)=0$ für irrationale $x$. In jedem Teilintervall von $[0;1]$ liegen rationale und irrationale Zahlen, der größte Wert ist dort $1$, der kleinste $0$.", "$f(x)=1$ for rational and $f(x)=0$ for irrational $x$. Every subinterval of $[0,1]$ contains rational and irrational numbers, so the largest value there is $1$ and the smallest $0$." },
      { "m", "O_n=\\sum_{k=1}^{n}1\\cdot\\frac{1}{n}=1,\\qquad U_n=\\sum_{k=1}^{n}0\\cdot\\frac{1}{n}=0", "U_n=\\sum_{k=1}^{n}1\\cdot\\frac{1}{n}=1,\\qquad L_n=\\sum_{k=1}^{n}0\\cdot\\frac{1}{n}=0" },
      { "t", "Ober- und Untersummen nähern sich nicht an, $f$ ist auf $[0;1]$ nicht integrierbar.", "Upper and lower sums do not approach each other, $f$ is not integrable on $[0,1]$." },
    },
  }
  local function write(C, w, name)
    for _, p in ipairs(proofs[theorem(proofs, name)]) do
      if p[1] == "t" then w.text(p[2], p[3]) elseif p[1] == "m" then w.math(T.say(C, p[2], p[3] or p[2])) elseif p[1] == "c" then local L = {} for i, s in ipairs(p[3]) do L[i] = s end w.chain(p[2], L) else w.next() end
    end
  end
  T.textknown.Proof = "title"
  function T.texts.Proof(C, m, args)
    local w = T.doc(C)
    if T.flag(m.title, true) and m.title ~= "none" then w.head("Beweis", "Proof") end
    write(C, w, args[1])
    return w.tex()
  end

  ----------------------------------------------------------------------
  -- Rechenwege: die Stelle xi
  ----------------------------------------------------------------------
  local function bounds(C, rest, n)
    local q = T.list((K.trim(rest):gsub("%s+", ",")))
    if #q ~= n then T.fail(n .. " Zahlen angeben, etwa mean value theorem 0 2") end
    local r = {}
    for i, s in ipairs(q) do r[i] = term(C, s) end
    return table.unpack(r)
  end
  T.stepnames["mean value theorem"] = "meanvaluetheorem"
  local function meanvalue(rolle)
    return function(C, w, f, rest)
      local a, b = bounds(C, rest, 2)
      local function s(t) return A.short(t, C.o) end
      local ya, yb = f:at(a), f:at(b)
      local d = f:diff()
      local xa, xb = val(a), val(b)
      -- Voraussetzungen
      local ok = true
      local dom = S.domain(f, { from = a, to = b })
      if not (#dom == 1 and abs(A.endpoint(dom[1].a, -huge) - xa) < 1e-9 and abs(A.endpoint(dom[1].b, huge) - xb) < 1e-9) or #S.gaps(f, { from = a, to = b }) > 0 then
        w.text("$" .. f:symbol() .. "$ ist auf dem Intervall nicht stetig, der Satz ist nicht anwendbar.", "$" .. f:symbol() .. "$ is not continuous on the interval, the theorem does not apply.") return
      end
      for _, p in ipairs(S.extrema(f, { from = a, to = b })) do if p.corner then w.text("$" .. f:symbol() .. "$ ist an der Stelle $" .. (T.exact(C, p)) .. "$ nicht differenzierbar, der Satz ist nicht anwendbar.", "$" .. f:symbol() .. "$ is not differentiable at $" .. (T.exact(C, p)) .. "$, the theorem does not apply.") return end end
      w.text("$" .. f:symbol() .. "$ ist auf $[" .. s(a) .. ";" .. s(b) .. "]$ stetig und im Innern differenzierbar.", "$" .. f:symbol() .. "$ is continuous on $[" .. s(a) .. "," .. s(b) .. "]$ and differentiable inside.")
      local k = (yb - ya) / (b - a)
      if rolle then
        w.math(f:label(s(a)) .. "=" .. s(ya) .. ",\\qquad " .. f:label(s(b)) .. "=" .. s(yb))
        if not (yb - ya):iszero() then w.text("Die Werte sind verschieden, der Satz von Rolle ist nicht anwendbar.", "The values differ, Rolle's theorem does not apply.") return end
      else w.chain("\\frac{" .. f:label(s(b)) .. "-" .. f:label(s(a)) .. "}{" .. s(b) .. "-" .. T.par(s(a)) .. "}", { "=\\frac{" .. s(yb) .. "-" .. T.parsum(s(ya)) .. "}{" .. s(b - a) .. "}", "=" .. s(k) }) end
      w.next()
      w.text("Gesucht ist $\\xi$ mit $" .. d:label("\\xi") .. "=" .. s(k) .. "$:", "Find $\\xi$ with $" .. d:label("\\xi") .. "=" .. s(k) .. "$:")
      T.stepkinds.equation(C, w, d, E.text(k), {})
      local X = {}
      for _, p in ipairs(S.common(d, A.fromterm(k, nil, f.var, f.o), { from = a, to = b })) do if p.x > xa + 1e-9 and p.x < xb - 1e-9 then X[#X + 1] = p end end
      w.text("Im Innern des Intervalls liegt", "Inside the interval lies")
      w.math(T.gap(C, T.solutions(C, X, "\\xi", ",\\;")))
    end
  end
  T.stepkinds.meanvaluetheorem = meanvalue(false)
  T.stepkinds.rolle = meanvalue(true)
  T.stepnames["intermediate value"] = "intermediate"
  function T.stepkinds.intermediate(C, w, f, rest)
    local c, a, b = bounds(C, rest, 3)
    local function s(t) return A.short(t, C.o) end
    local ya, yb = f(val(a)), f(val(b))
    w.math(f:label(s(a)) .. T.near(C, ya, 3) .. ",\\qquad " .. f:label(s(b)) .. T.near(C, yb, 3))
    local v = val(c)
    if (ya - v) * (yb - v) > 0 then w.text("$" .. s(c) .. "$ liegt nicht zwischen diesen Werten, der Zwischenwertsatz sagt hier nichts aus.", "$" .. s(c) .. "$ is not between these values, the intermediate value theorem says nothing here.") return end
    w.text("$" .. f:symbol() .. "$ ist stetig, und $" .. s(c) .. "$ liegt zwischen beiden Werten. Also gibt es ein $\\xi\\in[" .. s(a) .. ";" .. s(b) .. "]$ mit $" .. f:label("\\xi") .. "=" .. s(c) .. "$.", "$" .. f:symbol() .. "$ is continuous, and $" .. s(c) .. "$ lies between the two values. So there is a $\\xi\\in[" .. s(a) .. "," .. s(b) .. "]$ with $" .. f:label("\\xi") .. "=" .. s(c) .. "$.")
    local X = S.common(f, A.fromterm(c, nil, f.var, f.o), { from = a, to = b })
    w.next()
    local L = {}
    for i, p in ipairs(X) do L[i] = "\\xi" .. (#X > 1 and "_{" .. i .. "}" or "") .. T.near(C, p.x, C.digits or 4) end
    w.math(T.gap(C, table.concat(L, ",\\quad ")))
  end
end
