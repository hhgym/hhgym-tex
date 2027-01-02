-- hhgym-analysis-applications.lua -- Bibliothek applications: Extremwertaufgaben, Wachstum, Bewegung, Arbeit, Differentialgleichungen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
  T.need("integral")
  local A, S, E, K, Eq, St, Cal, W = T.A, T.S, T.E, T.K, T.Eq, T.St, T.Cal, T.W
  local I = require("hhgym-cas-integral")
  local abs, max, min, huge = math.abs, math.max, math.min, math.huge
  local zero, one = E.new(0), E.new(1)
  local function val(t, f) return E.value(t, f and f.sample or {}) end
  local function term(C, s) local t, err = A.term(s, C.o) if not E.is(t) then T.fail(err or "'" .. tostring(s) .. "' ist keine Zahl") end return t end
  local function s(C, t) return A.short(t, C.o) end
  local function off(v) return v == "none" or v == "false" end
  local function num(C, t, d)                    -- "= 5 ln 2 \approx 3,466"
    local r = s(C, t)
    if r:find("%d%d%d%d%d") and not r:match("^%-?%d+$") then return T.near(C, val(t), d or C.digits or 3) end
    return "=" .. r .. (r:match("^%-?%d+$") and "" or T.near(C, val(t), d or C.digits or 3))
  end
  local function paren(r) return (T.issum(r) or r:match("^%-")) and "\\left(" .. r .. "\\right)" or r end

  ----------------------------------------------------------------------
  -- Extremwertaufgaben
  ----------------------------------------------------------------------
  T.known.Optimize = "mode;label;guides"
  function T.cmd.Optimize(F, m, args)
    local C = F.C
    local f = F:read(args[1])
    local a, b = term(C, args[2]), term(C, args[3])
    local xa, xb = val(a), val(b)
    local hi, lo = S.global(f, { from = a, to = b })
    local r = m.mode == "min" and lo or hi
    if #r.at == 0 then T.fail("das " .. (m.mode == "min" and "Minimum" or "Maximum") .. " wird nicht angenommen") end
    F:see(min(0, xa), xb + 0.05 * (xb - xa), 0, 0)
    for i = 0, 30 do local y = f(xa + (xb - xa) * i / 30) if y == y and abs(y) < 1e6 and (m.mode ~= "min" or y < 4 * abs(r.y) + 1) then F:see(xa, xb, y, y) end end
    return function()
      F:curve(f, { style = F:opt("ana curve", F.rest), from = xa, to = xb, label = T.curvename(C, f), name = f:symbol() })
      F:next()
      for _, p in ipairs(r.at) do
        if T.flag(m.guides, true) then F:line("ana guide", { p.x, 0 }, { p.x, r.y }) F:line("ana guide", { 0, r.y }, { p.x, r.y }) end
        F:point(p.x, r.y, "ana optimum")
        if not off(m.label) then F:label { text = m.label and m.label ~= true and K.stripbraces(m.label) or T.math((m.mode == "min" and "\\mathrm{Min}" or "\\mathrm{Max}") .. T.pair(C, (T.brief(C, p.t or p.x)), (T.brief(C, r.yt or r.y)))), name = "optimum", x = p.x, y = r.y, style = "ana point label" } end
      end
    end
  end
  T.known.Inscribed = "shape;label;symmetric"
  function T.cmd.Inscribed(F, m, args)
    local C = F.C
    local f = F:read(args[1])
    local u = term(C, args[2])
    local x = val(u)
    F:fit(f) F:see(min(0, x) - 0.3, max(0, x) + 0.3, min(0, f(x)), max(0, f(x)))
    return function()
      local both = T.flag(m.symmetric)
      local y = f(x)
      local P = m.shape == "triangle" and { { both and -x or 0, 0 }, { x, 0 }, { both and 0 or x, both and f(0) or y } } or { { both and -x or 0, 0 }, { x, 0 }, { x, y }, { both and -x or 0, both and f(-x) or y } }
      if m.shape == "triangle" and both then P = { { 0, 0 }, { x, y }, { -x, f(-x) } } end
      F:area(F:opt("ana inscribed", F.rest), P)
      F:graph(f, {})
      F:point(x, y)
      local k = m.shape == "triangle" and (both and 1 or 0.5) or both and 2 or 1
      if not off(m.label) then
        F:label { text = T.math("P" .. T.pair(C, (T.brief(C, u)), (T.brief(C, f:at(u) or y)))), name = "P", x = x, y = y, style = "ana point label" }
        F:label { text = m.label and m.label ~= true and K.stripbraces(m.label) or T.math("A" .. T.near(C, abs(k * x * y), C.digits or 2)), name = "A", x = (P[1][1] + P[2][1] + P[3][1] + (P[4] or P[3])[1]) / 4, y = m.shape == "triangle" and y * (both and 0.66 or 0.33) or y / 2, center = true, style = "ana area label" }
      end
    end
  end
  T.textknown.OpenBox = "label;unit;scale"
  function T.texts.OpenBox(C, m, args)
    local a, b, x = val(term(C, args[1])), val(term(C, args[2])), val(term(C, args[3]))
    if 2 * x >= min(a, b) then T.fail("x muss kleiner als die halbe kurze Seite sein") end
    local k = T.num(C, m.scale) or 5 / max(a, b)
    local L = { ("\\begin{tikzpicture}[scale=%s, baseline=(current bounding box.center)]"):format(K.fmt(k, 4)) }
    local function f(...) L[#L + 1] = (...):format(select(2, ...)) end
    local function d(v) return K.fmt(v, 5) end
    f("\\draw[ana sheet] (0,0) rectangle (%s,%s);", d(a), d(b))
    for _, p in ipairs { { 0, 0, 1, 1 }, { a, 0, -1, 1 }, { a, b, -1, -1 }, { 0, b, 1, -1 } } do f("\\draw[ana cut] (%s,%s) rectangle (%s,%s);", d(p[1]), d(p[2]), d(p[1] + p[3] * x), d(p[2] + p[4] * x)) end
    f("\\draw[ana fold] (%s,%s) rectangle (%s,%s);", d(x), d(x), d(a - x), d(b - x))
    if not off(m.label) then
      local function t(v) return T.fixed(C, v, 2) end
      f("\\node[ana label, above] at (%s,%s) {$%s$};", d(a / 2), d(b), t(a))
      f("\\node[ana label, left] at (0,%s) {$%s$};", d(b / 2), t(b))
      f("\\node[ana label, below] at (%s,0) {$%s$};", d(x / 2), m.label and m.label ~= true and K.stripbraces(m.label):gsub("^%$(.*)%$$", "%1") or "x")
      f("\\node[ana label, below] at (%s,0) {$%s$};", d(a / 2), t(a) .. "-2x")
      f("\\node[ana label, right] at (%s,%s) {$%s$};", d(a), d(b / 2), t(b) .. "-2x")
    end
    L[#L + 1] = "\\end{tikzpicture}"
    return table.concat(L)
  end
  -- \anaSteps{A(x)=x*y}{optimize max 2x+2y=20 for y from 0 10}
  T.stepkinds["optimize!"] = true
  function T.stepkinds.optimize(C, w, head, rest)
    local mode, r = rest:match("^(%a+)%s+(.*)$")
    if mode ~= "max" and mode ~= "min" then T.fail("optimize max <Nebenbedingung> [for y] [from a b]") end
    local con, ra = r:match("^(.-)%s+from%s+(.*)$")
    con = con or r
    local con2, other = con:match("^(.-)%s+for%s+(%a[%w_]*)$")
    con = con2 or con
    local name, v1, v2, body = head:match("^%s*(%a[%w_]*)%(%s*(%a)%s*,?%s*(%a?)%s*%)%s*=%s*(.+)$")
    if not name then T.fail("Zielgröße als A(x,y)=x*y angeben") end
    other = other or v2 ~= "" and v2 or "y"
    local x = v1 ~= other and v1 or v2
    local f0, err = A.read(name .. "(" .. x .. ")=" .. body, setmetatable({ positive = { other } }, { __index = C.o }))
    if not f0 then T.fail(err) end
    w.text("Zielgröße (Hauptbedingung):", "Quantity to optimise:")
    w.math(name .. "(" .. x .. "," .. other .. ")=" .. s(C, f0.t))
    w.next()
    w.text("Nebenbedingung, nach $" .. other .. "$ aufgelöst:", "Constraint, solved for $" .. other .. "$:")
    local o = setmetatable({ sample = {}, positive = { x, other } }, { __index = C.o })
    local sol = Eq.solve(con, other, o)
    local t
    for _, c in ipairs(sol or {}) do for _, z in ipairs(c.solutions or {}) do if z.t and not t then
      local y = E.value(z.t, { [x] = 1 })
      if y == y and y > 0 or #c.solutions == 1 then t = z.t end
    end end end
    if not t then T.fail("die Nebenbedingung laesst sich nicht nach " .. other .. " aufloesen") end
    local l, rr = con:match("^(.-)=(.*)$")
    w.math(s(C, E.parse(l)) .. "=" .. s(C, E.parse(rr)) .. "\\;\\Leftrightarrow\\;" .. other .. "=" .. s(C, t))
    w.next()
    local ft = E.subst(f0.t, { [other] = t })
    local P, n = E.poly(ft, x)
    if P then local q = zero for i = 0, n do if P[i] then q = q + P[i] * E.var(x) ^ i end end ft = q end
    local f = A.fromterm(ft, name, x, C.o)
    w.text("Zielfunktion durch Einsetzen:", "Objective function by substitution:")
    w.math(f:label() .. "=" .. (P and E.tex(ft, { main = x }) or s(C, ft)))
    local a, b
    if ra then
      local q = T.list((ra:gsub("%s+", ",")))
      local function e(v) return v == "inf" and v or term(C, v) end
      a, b = e(q[1]), e(q[2])
      w.text("Sinnvoller Bereich: $" .. s(C, a) .. "<" .. x .. (b == "inf" and "" or "<" .. s(C, b)) .. "$", "Sensible range: $" .. s(C, a) .. "<" .. x .. (b == "inf" and "" or "<" .. s(C, b)) .. "$")
    end
    w.next()
    local so = { from = a, to = b ~= "inf" and b or nil }
    local d, dd = f:diff(), f:diff(2)
    w.text("Notwendige Bedingung: $" .. d:label() .. "=0$", "Necessary condition: $" .. d:label() .. "=0$")
    T.zero(C, w, d, f, {})
    local best
    for _, p in ipairs(S.extrema(f, so)) do if p.kind == mode and (not a or p.x > val(a)) and (not b or b == "inf" or p.x < val(b)) and (not best or (mode == "max" and p.y > best.y or mode == "min" and p.y < best.y)) then best = p end end
    if not best then w.text("Im Bereich liegt keine passende Extremstelle; das Optimum liegt am Rand.", "There is no suitable extremum inside the range; the optimum lies on the boundary.") return end
    w.next()
    if best.second and not best.second:iszero() then
      w.text("Hinreichende Bedingung:", "Sufficient condition:")
      w.math(dd:label(T.arg((T.exact(C, best)))) .. "=" .. s(C, best.second) .. (best.secondx < 0 and "<0" or ">0") .. "\\quad\\Rightarrow\\quad\\text{" .. (mode == "max" and T.say(C, "Maximum", "maximum") or T.say(C, "Minimum", "minimum")) .. "}")
    end
    w.next()
    if a then
      local L = {}
      for _, e in ipairs { { a, "+" }, { b, "-" } } do
        local ok, q = pcall(Cal.limit, f.t, x, e[1], e[1] ~= "inf" and (e[2] == "+" and "right" or "left") or nil, C.o)
        local v = f:at(e[1] ~= "inf" and e[1] or zero)
        if e[1] ~= "inf" and v and val(v) == val(v) and abs(val(v)) < huge then L[#L + 1] = f:label(s(C, e[1])) .. "=" .. s(C, v)
        elseif ok and q then L[#L + 1] = "\\lim_{" .. x .. "\\to " .. (e[1] == "inf" and "\\infty" or s(C, e[1]) .. e[2]) .. "}" .. f:label() .. "=" .. T.limitvalue(C, q) end
      end
      if #L > 0 then w.text("Vergleich mit dem Rand:", "Comparison with the boundary:") w.math(table.concat(L, ",\\quad ")) end
    end
    local y = E.subst(t, { [x] = best.t or E.new(best.x) })
    w.text("Ergebnis:", "Result:")
    w.math(x .. num(C, best.t or E.new(best.x)) .. ",\\quad " .. other .. num(C, y) .. ",\\quad " .. name .. "_{\\text{" .. mode .. "}}" .. num(C, best.yt or E.new(best.y)))
  end

  ----------------------------------------------------------------------
  -- Wachstum
  ----------------------------------------------------------------------
  local kinds = { linear = true, exponential = true, limited = true, logistic = true }
  local function growth(C, kind, text)
    if not kinds[kind] then T.fail("Wachstum '" .. tostring(kind) .. "' unbekannt (linear, exponential, limited, logistic)") end
    local P = {}
    for _, e in ipairs(K.parse(text).order) do P[e.k] = e.v end
    local g = { kind = kind, p = P }
    g.B0 = P.start and term(C, P.start) or T.fail("start= fehlt")
    if P.limit then g.S = term(C, P.limit) end
    if (kind == "limited" or kind == "logistic") and not g.S then T.fail("limit= fehlt") end
    if P.rate then g.k = term(C, P.rate)
    elseif P.factor then g.factor = term(C, P.factor) g.k = E.apply("ln", g.factor)
    elseif P.point then
      local q = T.list(P.point)
      g.t1, g.B1 = term(C, q[1]), term(C, q[2] or T.fail("point={Zeit, Bestand}"))
      if kind == "linear" then g.k = (g.B1 - g.B0) / g.t1
      elseif kind == "exponential" then g.k = E.apply("ln", g.B1 / g.B0) / g.t1
      elseif kind == "limited" then g.k = -E.apply("ln", (g.S - g.B1) / (g.S - g.B0)) / g.t1
      else g.k = -E.apply("ln", (g.S / g.B1 - 1) / (g.S / g.B0 - 1)) / g.t1 end
    else T.fail("rate=, factor= oder point={Zeit, Bestand} fehlt") end
    local t = E.var("t")
    g.name = P.name or "B"
    local function ex(u) return E.apply("exp", u) end
    if kind == "linear" then g.t = g.B0 + g.k * t
    elseif kind == "exponential" then g.t = g.B0 * ex(g.k * t)
    elseif kind == "limited" then g.t = g.S - (g.S - g.B0) * ex(-g.k * t)
    else g.t = g.S / (1 + (g.S / g.B0 - 1) * ex(-g.k * t)) end
    g.f = A.fromterm(g.t, g.name, "t", C.o)
    return g
  end
  local function kname(C, g) local r = s(C, g.k) if #T.visible(r) > 6 or g.factor or g.B1 then return T.fixed(C, val(g.k), 4) end return r end
  local function growthtex(C, g, short)
    local function e(sign) return "\\mathrm{e}^{" .. (val(g.k) < 0 and (sign == "-" and "" or "-") or sign) .. (g.show and g.show:gsub("^%-", "") or kname(C, g):gsub("^%-", "")) .. "t}" end
    local function b(t) return s(C, t) end
    if g.kind == "linear" then return b(g.B0) .. T.signed(kname(C, g)) .. "t"
    elseif g.kind == "exponential" then return b(g.B0) .. "\\cdot " .. e("")
    elseif g.kind == "limited" then
      local d = g.S - g.B0
      return b(g.S) .. (val(d) < 0 and "+" .. b(-d) or "-" .. b(d)) .. "\\cdot " .. e("-")
    else local q = g.S / g.B0 - 1 return "\\frac{" .. b(g.S) .. "}{1" .. T.signed(b(q)) .. "\\cdot " .. e("-") .. "}" end
  end
  T.known.Growth = "label;half;inflection;to;limit"
  function T.cmd.Growth(F, m, args)
    local C = F.C
    local g = growth(C, K.trim(args[1]), args[2])
    local B0, k, Sx = val(g.B0), val(g.k), g.S and val(g.S)
    local to = T.num(C, m.to) or (g.kind == "linear" and 10 or g.kind == "exponential" and 3 * math.log(2) / abs(k) or g.kind == "limited" and 4 / abs(k) or (math.log(abs(Sx / B0 - 1)) + 4) / abs(k))
    local y1, y2 = 0, max(B0, g.f(to), Sx or 0)
    F:see(0, to * 1.03, min(y1, g.f(to)), y2 * 1.08)
    F:scene().var = "t"
    return function()
      if g.S and not off(m.limit) then
        local _, x2 = F:window()
        F:line("ana bound", { 0, Sx }, { x2, Sx })
        F:label { text = T.math("S=" .. s(C, g.S)), name = "S", x = x2, y = Sx, side = "above left", style = "ana label, text=anathird" }
      end
      F:curve(g.f, { style = F:opt("ana curve", F.rest), from = 0, to = to, label = not off(m.label) and (m.label and m.label ~= true and m.label ~= "equation" and K.stripbraces(m.label) or T.math(m.label == "equation" and g.name .. "(t)=" .. growthtex(C, g) or g.name)) or nil, name = g.name })
      F:point(0, B0)
      if T.flag(m.half) and g.kind == "exponential" then
        local h = math.log(2) / abs(k)
        local i = 1
        while i * h <= to + 1e-9 do
          F:next()
          local y = g.f(i * h)
          F:line("ana guide", { i * h, 0 }, { i * h, y }) F:line("ana guide", { 0, y }, { i * h, y })
          F:point(i * h, y)
          i = i + 1
        end
        local _, _, _, yy = F:window()
        F:label { text = T.math((k < 0 and "T_{1/2}" or "T_2") .. T.near(C, h, C.digits or 2)), name = "half", corner = true, style = "ana label" }
      elseif g.kind == "logistic" and T.flag(m.inflection, true) and Sx > B0 and B0 > 0 then
        F:next()
        local tw = math.log(Sx / B0 - 1) / k
        if tw > 0 and tw < to then
          F:line("ana guide", { tw, 0 }, { tw, Sx / 2 }) F:line("ana guide", { 0, Sx / 2 }, { tw, Sx / 2 })
          F:point(tw, Sx / 2, "ana optimum")
          F:label { text = T.math("W" .. T.pair(C, T.fixed(C, tw, C.digits or 2), s(C, g.S / 2))), name = "W", x = tw, y = Sx / 2, side = "below right", style = "ana point label" }
        end
      end
    end
  end
  T.stepkinds["growth!"] = true
  function T.stepkinds.growth(C, w, kind, rest)
    local g = growth(C, kind, rest)
    local B, kk = g.name, kname(C, g)
    local b0, S0 = s(C, g.B0), g.S and s(C, g.S)
    local pos = val(g.k) > 0
    local laws = {
      linear = { B .. "'(t)=k", "B(0)+k\\cdot t", "Lineares Wachstum: Die Änderungsrate ist konstant.", "Linear growth: the rate of change is constant." },
      exponential = { B .. "'(t)=k\\cdot " .. B .. "(t)", B .. "(0)\\cdot\\mathrm{e}^{kt}", "Exponentielles " .. (pos and "Wachstum" or "Abnehmen") .. ": Die Änderungsrate ist proportional zum Bestand.", "Exponential " .. (pos and "growth" or "decay") .. ": the rate of change is proportional to the stock." },
      limited = { B .. "'(t)=k\\cdot\\left(S-" .. B .. "(t)\\right)", "S-\\left(S-" .. B .. "(0)\\right)\\cdot\\mathrm{e}^{-kt}", "Beschränktes Wachstum: Die Änderungsrate ist proportional zum Abstand von der Schranke $S$.", "Limited growth: the rate of change is proportional to the distance from the limit $S$." },
      logistic = { B .. "'(t)=\\frac{k}{S}\\cdot " .. B .. "(t)\\cdot\\left(S-" .. B .. "(t)\\right)", "\\frac{S}{1+\\left(\\frac{S}{" .. B .. "(0)}-1\\right)\\cdot\\mathrm{e}^{-kt}}", "Logistisches Wachstum: Die Änderungsrate ist proportional zum Bestand und zum Abstand von der Schranke $S$.", "Logistic growth: the rate of change is proportional to the stock and to the distance from the limit $S$." },
    }
    local law = laws[kind]
    w.text(law[3], law[4])
    w.math(law[1] .. ",\\qquad " .. B .. "(t)=" .. (kind == "linear" and law[2]:gsub("^B", B) or law[2]))
    if g.factor then
      w.next()
      w.text("Aus dem Wachstumsfaktor je Zeiteinheit:", "From the growth factor per unit of time:")
      w.math("a=" .. s(C, g.factor) .. "\\quad\\Rightarrow\\quad k=\\ln(a)=" .. T.small(s(C, g.k)) .. T.near(C, val(g.k), 4))
    elseif g.B1 then
      w.next()
      local t1, b1 = s(C, g.t1), s(C, g.B1)
      w.text("$k$ aus $" .. B .. "(" .. t1 .. ")=" .. b1 .. "$:", "$k$ from $" .. B .. "(" .. t1 .. ")=" .. b1 .. "$:")
      local R0 = {}
      g.show = "k\\cdot " .. t1
      if kind == "linear" then R0 = { b0 .. "+k\\cdot " .. t1 .. "=" .. b1, "k=" .. s(C, g.k) }
      else
        local save = g.show
        local q = (kind == "exponential" and g.B1 / g.B0 or kind == "limited" and (g.S - g.B1) / (g.S - g.B0) or (g.S / g.B1 - 1) / (g.S / g.B0 - 1))
        local sg = kind == "exponential" and "" or "-"
        local ex = "\\mathrm{e}^{" .. sg .. save .. "}"
        if kind == "exponential" then R0[1] = b0 .. "\\cdot " .. ex .. "=" .. b1
        elseif kind == "limited" then R0[1] = S0 .. (val(g.S - g.B0) < 0 and "+" .. s(C, g.B0 - g.S) or "-" .. s(C, g.S - g.B0)) .. "\\cdot " .. ex .. "=" .. b1
        else R0[1] = "\\frac{" .. S0 .. "}{1+" .. s(C, g.S / g.B0 - 1) .. "\\cdot " .. ex .. "}=" .. b1 end
        R0[2] = ex .. "=" .. s(C, q)
        R0[3] = sg .. save .. "=\\ln\\left(" .. s(C, q) .. "\\right)"
        R0[4] = "k=" .. (sg == "-" and "-" or "") .. "\\frac{1}{" .. t1 .. "}\\ln\\left(" .. s(C, q) .. "\\right)" .. T.near(C, val(g.k), 4)
        if t1 == "1" then R0[4] = R0[4]:gsub("\\frac{1}{1}", "") end
      end
      g.show = nil
      w.raw("\\begin{alignat*}{2}" .. (function() local L = {} for i, r in ipairs(R0) do local l, q = r:match("^(.-)=(.*)$") L[i] = (i > 1 and "\\Leftrightarrow" or "") .. "\\quad&&" .. l .. "&=" .. q end return table.concat(L, "\\\\") end)() .. "\\end{alignat*}")
    end
    w.next()
    w.text("Bestand zur Zeit $t$:", "Stock at time $t$:")
    w.math(B .. "(t)=" .. T.gap(C, growthtex(C, g)))
    w.next()
    local function time(name, t, de, en) w.text(de, en) w.math(name .. t) end
    local ln2 = E.parse("ln(2)")
    if kind == "exponential" then
      time(pos and "T_2" or "T_{1/2}", "=\\frac{\\ln(2)}{" .. (pos and "k" or "|k|") .. "}" .. T.near(C, math.log(2) / abs(val(g.k)), C.digits or 2), pos and "Verdopplungszeit:" or "Halbwertszeit:", pos and "Doubling time:" or "Half-life:")
    elseif kind == "limited" then
      time("T_{1/2}", "=\\frac{\\ln(2)}{k}" .. T.near(C, math.log(2) / abs(val(g.k)), C.digits or 2), "Nach dieser Zeit hat sich der Abstand zur Schranke jeweils halbiert:", "After this time the distance from the limit has halved:")
    elseif kind == "logistic" and val(g.S) > val(g.B0) then
      local tw = math.log(val(g.S) / val(g.B0) - 1) / val(g.k)
      time("t_W", "=\\frac{1}{k}\\ln\\left(\\frac{S}{" .. B .. "(0)}-1\\right)" .. T.near(C, tw, C.digits or 2) .. ",\\qquad " .. B .. "(t_W)=\\frac{S}{2}=" .. s(C, g.S / 2), "Am schnellsten wächst der Bestand im Wendepunkt:", "The stock grows fastest at the point of inflection:")
    end
    if g.p.at then
      w.next()
      local t = term(C, g.p.at)
      w.text("Bestand zur Zeit $t=" .. s(C, t) .. "$:", "Stock at time $t=" .. s(C, t) .. "$:")
      w.math(B .. "(" .. s(C, t) .. ")" .. T.near(C, g.f(val(t)), C.digits or 2))
    end
    if g.p["until"] then
      w.next()
      local y = term(C, g.p["until"])
      w.text("Zeitpunkt, zu dem der Bestand $" .. s(C, y) .. "$ beträgt:", "Time at which the stock is $" .. s(C, y) .. "$:")
      local q = kind == "exponential" and y / g.B0 or kind == "limited" and (g.S - y) / (g.S - g.B0) or kind == "logistic" and (g.S / y - 1) / (g.S / g.B0 - 1)
      local sg = kind == "exponential" and "" or "-"
      local ks = kname(C, g)
      if kind == "linear" then w.math("t=\\frac{" .. s(C, y) .. "-" .. paren(b0) .. "}{" .. ks .. "}" .. T.near(C, val((y - g.B0) / g.k), C.digits or 2))
      elseif val(q) <= 0 then w.text("Dieser Bestand wird nicht erreicht.", "This stock is never reached.")
      else
        local e = (sg .. ks):gsub("^%-%-", "")
        w.raw("\\begin{alignat*}{2}\\quad&&\\mathrm{e}^{" .. e .. "t}&=" .. s(C, q) .. "\\\\\\Leftrightarrow\\quad&&t&=\\frac{\\ln\\left(" .. T.small(s(C, q)) .. "\\right)}{" .. e .. "}" .. T.near(C, math.log(val(q)) / ((sg == "-" and -1 or 1) * val(g.k)), C.digits or 2) .. "\\end{alignat*}")
      end
    end
  end

  ----------------------------------------------------------------------
  -- Bewegung: Weg, Geschwindigkeit, Beschleunigung
  ----------------------------------------------------------------------
  local function motion(C, src, m, a)
    local given = m.given or "s"
    local f = T.read(C, src)
    local q = T.list(m.start)
    local function prim(g, start, n)
      local F = T.primitive(C, g) or T.fail("keine Stammfunktion gefunden")
      local t0 = a or zero
      return A.fromterm(F.t - F:at(t0) + (start and term(C, start) or zero), n, g.var, C.o)
    end
    local function ren(g, n) return A.fromterm(g.t, n, g.var, C.o) end
    if given == "s" then return ren(f, "s"), ren(f:diff(), "v"), ren(f:diff(2), "a")
    elseif given == "v" then return prim(f, q[1], "s"), ren(f, "v"), ren(f:diff(), "a")
    elseif given == "a" then local v = prim(f, q[2], "v") return prim(v, q[1], "s"), v, ren(f, "a") end
    T.fail("given: s, v oder a")
  end
  T.textknown.Motion = "width;height;grid;given;start;show"
  function T.texts.Motion(C, m, args)
    local a, b = term(C, args[2]), term(C, args[3])
    local x, v, acc = motion(C, args[1], m, a)
    local G = { s = x, v = v, a = acc }
    local L = {}
    for _, k in ipairs(T.list(m.show or "s,v,a")) do
      local g = G[k] or T.fail("show: s, v, a")
      L[#L + 1] = { "xlabel=$t$, ylabel={$" .. k .. "$}" .. (m.grid and ", grid" or ""), "\\anaDraw[domain=" .. E.text(a) .. ":" .. E.text(b) .. ", label={$" .. k .. "$}" .. (k == "s" and ", points={extrema}, names=false" or k == "v" and ", points={zeros}, names=false" or "") .. "]{" .. k .. "(" .. g.var .. ")=" .. E.text(g.t) .. "}" }
    end
    return T.stack(C, m, L, val(a) - 0.02 * (val(b) - val(a)), val(b) + 0.04 * (val(b) - val(a)), "2.6")
  end
  T.textknown.Steps = T.textknown.Steps .. ";start;given"
  function T.stepkinds.motion(C, w, f, rest, m)
    local q = T.list((K.trim(rest):gsub("%s+", ",")))
    if #q ~= 2 then T.fail("motion braucht zwei Zeiten: motion 0 4") end
    local a, b = term(C, q[1]), term(C, q[2])
    local given = m.given and m.given:match("^[sva]$") or (f.name == "v" or f.name == "a") and f.name or "s"
    local x, v, acc = motion(C, (f.name and f:label() .. "=" or "") .. f.pieces[1].src, { given = given, start = m.start }, a)
    local t = f.var
    local L = { x:label() .. "&=" .. s(C, x.t), v:label() .. "&=s'(" .. t .. ")=" .. s(C, v.t), acc:label() .. "&=v'(" .. t .. ")=" .. s(C, acc.t) }
    w.text("Ort, Geschwindigkeit und Beschleunigung:", "Position, velocity and acceleration:")
    w.math("\\begin{aligned}" .. table.concat(L, "\\\\") .. "\\end{aligned}")
    w.next()
    w.text("Umkehrpunkte, $v(" .. t .. ")=0$:", "Turning points, $v(" .. t .. ")=0$:")
    T.zero(C, w, v, v, {})
    local Z, rough = {}, false
    for _, p in ipairs(S.zeros(v, { from = a, to = b })) do if p.x > val(a) + 1e-9 and p.x < val(b) - 1e-9 then Z[#Z + 1] = p.t or E.new(p.x) rough = rough or not p.t end end
    w.next()
    w.text("Verschiebung:", "Displacement:")
    local d = x:at(b) - x:at(a)
    w.math("\\Delta s=s(" .. s(C, b) .. ")-s(" .. s(C, a) .. ")" .. num(C, d))
    w.text("Zurückgelegter Weg:", "Distance covered:")
    local P, R0, total = { a }, {}, zero
    for _, z in ipairs(Z) do P[#P + 1] = z end P[#P + 1] = b
    for i = 1, #P - 1 do
      local u = x:at(P[i + 1]) - x:at(P[i])
      R0[i] = "\\left|" .. (rough and T.fixed(C, val(u), C.digits or 3) or s(C, u)) .. "\\right|"
      total = total + (val(u) < 0 and -u or u)
    end
    w.math("\\int_{" .. s(C, a) .. "}^{" .. s(C, b) .. "}|v(" .. t .. ")|\\,\\mathrm{d}" .. t .. (rough and "\\approx " or "=") .. table.concat(R0, "+") .. num(C, total))
  end
  -- Arbeit
  T.known.Work = "label;guides"
  function T.cmd.Work(F, m, args)
    local C = F.C
    local f = T.read(C, args[1])
    if not m.label then
      local _, v = T.integral(C, f, term(C, args[2]), term(C, args[3]))
      m.label = T.math("W" .. T.near(C, v, C.digits or 2))
    end
    F:scene().m.ylabel = F:scene().m.ylabel or "$F$"
    return T.cmd.Area(F, setmetatable({ split = "false", close = true }, { __index = m }), args)
  end
  function T.stepkinds.work(C, w, f, rest)
    w.text("Die Arbeit ist die Fläche unter dem Graphen der Kraft:", "Work is the area under the graph of the force:")
    local q = T.list((K.trim(rest):gsub("%s+", ",")))
    w.math("W=\\int_{" .. s(C, term(C, q[1] or "0")) .. "}^{" .. (q[2] == "inf" and "\\infty" or s(C, term(C, q[2] or "1"))) .. "}" .. f:label() .. "\\,\\mathrm{d}" .. T.var(f))
    w.next()
    T.stepkinds.integral(C, w, f, rest, {})
  end

  ----------------------------------------------------------------------
  -- Differentialgleichungen
  ----------------------------------------------------------------------
  local function ode(C, src)                     -- { order=1, rhs } | { order=2, a, b, c }
    local l, r = src:match("^(.-)=(.*)$")
    if not l then T.fail("Differentialgleichung als y'=.. angeben") end
    local function rd(u) return E.parse((u:gsub("y''", "(u_2)"):gsub("y'", "(u_1)"):gsub("(%d)%(u", "%1*(u"))) end
    local t = rd(l)
    local u = rd(r)
    if not E.is(t) or not E.is(u) then T.fail("Differentialgleichung nicht lesbar") end
    t = t - u
    if E.has(t, "u_2") then
      local a, b, c = Cal.diff(t, "u_2", 1), Cal.diff(t, "u_1", 1), Cal.diff(t, "y", 1)
      for _, q in ipairs { a, b, c } do for _, v in ipairs { "x", "y", "u_1", "u_2" } do if E.has(q, v) then T.fail("zweite Ordnung nur linear mit konstanten Koeffizienten") end end end
      local d = E.subst(t, { y = zero, ["u_1"] = zero, ["u_2"] = zero })
      if not d:iszero() then T.fail("zweite Ordnung nur homogen") end
      return { order = 2, a = one, b = b / a, c = c / a }
    end
    local k = Cal.diff(t, "u_1", 1)
    if k:iszero() then T.fail("y' fehlt") end
    local rhs = -E.subst(t, { ["u_1"] = zero }) / k
    local P, n = E.poly(rhs, "y")
    local o = { order = 1, rhs = rhs }
    if P and n <= 1 then o.linear, o.p, o.q = true, P[1] or zero, P[0] or zero end
    return o
  end
  local function starts(C, rest)                 -- y(0)=1, y'(0)=2
    local L = {}
    for _, e in ipairs(K.splittop((rest:gsub(";", ",")))) do
      e = K.trim(e)
      if e ~= "" then
        local st, x, y = e:match("^y('*)%((.-)%)%s*=%s*(.+)$")
        if not st then T.fail("Anfangswert als y(0)=1 angeben") end
        L[#L + 1] = { #st, term(C, x), term(C, y) }
      end
    end
    return L
  end
  local function prim(t, v, C) local ok, F = pcall(I.antiderivative, t, v, C.o) return ok and E.is(F) and F or T.fail("keine Stammfunktion gefunden") end
  local function expo(G)                         -- e^G; der Betrag aus ln|x| geht in der Konstanten auf
    local t = E.parse((E.text(G):gsub("ln%(abs(%b())%)", "ln%1")))
    return E.apply("exp", t)
  end
  local function linear(C, o)                    -- G, e^G, K
    local r = {}
    r.G = prim(o.p, "x", C)
    r.h = expo(r.G)
    if not o.q:iszero() then r.dK = o.q / r.h r.K = prim(r.dK, "x", C) r.yp = r.K * r.h end
    return r
  end
  T.odelinear = function(C, src) local o = ode(C, src) if not o.linear then T.fail("nur lineare Differentialgleichungen") end return o, linear(C, o) end
  T.known.Solutions = "label;start"
  function T.cmd.Solutions(F, m, args)
    local C = F.C
    local o, r = T.odelinear(C, args[1])
    local x0 = T.num(C, m.start, 0)
    local L = {}
    local function at(t, x) return E.value(t, { x = x }) end
    for _, y0 in ipairs(T.numbers(C, args[2])) do
      local part = r.yp or zero
      local c = (y0 - at(part, x0)) / at(r.h, x0)
      L[#L + 1] = { y0, A.fromterm(E.new(T.tidy(c)) * r.h + part, nil, "x", C.o) }
      F:see(x0 - 1, x0 + 3, y0 - 1, y0 + 1)
    end
    return function()
      for i, q in ipairs(L) do
        F:curve(q[2], { style = F:opt(#L > 6 and "ana pale curve" or "ana curve, ana series " .. ((i - 1) % 6 + 1), F.rest), label = not off(m.label) and #L <= 6 and T.math("y(" .. s(C, E.new(T.tidy(x0))) .. ")=" .. T.fixed(C, q[1], 2)) or nil, name = T.tidy(q[1]), labelstyle = "ana label, ana series label " .. ((i - 1) % 6 + 1) })
        F:point(x0, q[1])
      end
    end
  end
  T.stepkinds["ode!"] = true
  T.stepnames["differential equation"] = "ode"
  local function secondorder(C, w, o, L)
    local function st(t) return s(C, t) end
    w.text("Ansatz $y=\\mathrm{e}^{\\lambda x}$ liefert die charakteristische Gleichung:", "The ansatz $y=\\mathrm{e}^{\\lambda x}$ gives the characteristic equation:")
    local function co(t, v) if t:iszero() then return "" end if t == one then return "+" .. v end if t == -one then return "-" .. v end return T.signed(st(t)) .. v end
    local D = o.b ^ 2 / 4 - o.c
    local re = -o.b / 2
    local d = val(D)
    local b2 = st(re)
    w.math("\\lambda^2" .. co(o.b, "\\lambda") .. (o.c:iszero() and "" or T.signed(st(o.c))) .. "=0\\;\\Leftrightarrow\\;\\lambda=" .. (re:iszero() and "" or b2) .. "\\pm\\sqrt{" .. st(D) .. "}")
    w.next()
    local x = E.var("x")
    local y1, y2, text
    if d > 1e-12 then
      local q = E.apply("sqrt", D)
      local l1, l2 = re + q, re - q
      w.math("\\lambda_1=" .. st(l1) .. ",\\quad\\lambda_2=" .. st(l2))
      y1, y2 = E.apply("exp", l1 * x), E.apply("exp", l2 * x)
    elseif d > -1e-12 then
      w.math("\\lambda_1=\\lambda_2=" .. st(re))
      y1, y2 = E.apply("exp", re * x), x * E.apply("exp", re * x)
    else
      local q = E.apply("sqrt", -D)
      local wt = st(q)
      w.math("\\lambda_{1,2}=" .. (re:iszero() and "" or b2) .. "\\pm " .. (wt == "1" and "" or wt) .. "\\mathrm{i}")
      w.text("Konjugiert komplexe Lösungen ergeben Schwingungen:", "Complex conjugate solutions give oscillations:")
      local e = re:iszero() and one or E.apply("exp", re * x)
      y1, y2 = e * E.apply("cos", q * x), e * E.apply("sin", q * x)
    end
    local function part(c, y) local r = st(y) return c .. (r == "1" and "" or T.issum(r) and "\\left(" .. r .. "\\right)" or "\\," .. r) end
    w.math("y=" .. part("C_1", y1) .. "+" .. part("C_2", y2))
    if #L == 2 then
      w.next()
      w.text("Anfangswerte einsetzen:", "Insert the initial values:")
      local M, R0 = {}, {}
      for i, q in ipairs(L) do
        local a, b = E.subst(Cal.diff(y1, "x", q[1]), { x = q[2] }), E.subst(Cal.diff(y2, "x", q[1]), { x = q[2] })
        if q[1] == 0 then a, b = E.subst(y1, { x = q[2] }), E.subst(y2, { x = q[2] }) end
        M[i] = { a, b, q[3] }
        local function cf(t, v) return t == one and v or t == -one and "-" .. v or st(t) .. v end
        R0[i] = "y" .. ("'"):rep(q[1]) .. "(" .. st(q[2]) .. ")&=" .. (a:iszero() and "" or cf(a, "C_1")) .. (b:iszero() and "" or a:iszero() and cf(b, "C_2") or T.signed(cf(b, "C_2"))) .. "=" .. st(q[3])
      end
      w.math("\\begin{aligned}" .. table.concat(R0, "\\\\") .. "\\end{aligned}")
      local det = M[1][1] * M[2][2] - M[1][2] * M[2][1]
      if det:iszero() then w.text("Die Anfangswerte legen die Lösung nicht eindeutig fest.", "The initial values do not determine the solution uniquely.") return end
      local c1, c2 = (M[1][3] * M[2][2] - M[1][2] * M[2][3]) / det, (M[1][1] * M[2][3] - M[1][3] * M[2][1]) / det
      w.math("C_1=" .. st(c1) .. ",\\quad C_2=" .. st(c2))
      w.math("y=" .. T.gap(C, st(c1 * y1 + c2 * y2)))
    end
  end
  function T.stepkinds.ode(C, w, src, rest)
    local o = ode(C, src)
    local L = starts(C, rest)
    if o.order == 2 then return secondorder(C, w, o, L) end
    local function st(t) return s(C, t) end
    local yrhs = o.linear and (o.q:iszero() and st(o.rhs) or (o.p:iszero() and "" or (T.issum(st(o.p)) and "\\left(" .. st(o.p) .. "\\right)" or st(o.p) == "1" and "" or st(o.p) == "-1" and "-" or st(o.p)) .. "y" .. T.signed(st(o.q)))) or st(o.rhs)
    local function constant(y, part, h)           -- Konstante aus dem Anfangswert
      local q = L[1]
      if not q then return end
      w.next()
      w.text("Anfangswert $y(" .. st(q[2]) .. ")=" .. st(q[3]) .. "$:", "Initial value $y(" .. st(q[2]) .. ")=" .. st(q[3]) .. "$:")
      local left = E.subst(y, { x = q[2] })
      local sol = Eq.solve(E.text(left) .. "=" .. E.text(q[3]), "C", C.o)
      local c
      for _, z in ipairs(sol or {}) do for _, v in ipairs(z.solutions or {}) do c = c or v.t end end
      if not c then w.text("Dazu gibt es keine Lösung dieser Form.", "There is no solution of this form.") return end
      w.math(st(left) .. "=" .. st(q[3]) .. "\\;\\Leftrightarrow\\;C=" .. st(c))
      local whole = st(E.subst(y, { C = c }))
      if part and not part:iszero() and not c:iszero() then whole = st(part) .. T.signed(st(c * h)) end
      w.math("y=" .. T.gap(C, whole))
    end
    if o.linear then
      local r = linear(C, o)
      if o.p:iszero() then
        w.text("Direkt integrieren:", "Integrate directly:")
        local y = prim(o.q, "x", C)
        w.math("y=\\int " .. paren(st(o.q)) .. "\\,\\mathrm{d}x=" .. st(y) .. "+C")
        return constant(y + E.var("C"), y, one)
      end
      local hom = (st(o.p) == "1" and "" or st(o.p) == "-1" and "-" or T.issum(st(o.p)) and "\\left(" .. st(o.p) .. "\\right)" or st(o.p))
      if not o.q:iszero() then w.text("Zuerst die homogene Gleichung $y'=" .. hom .. "y$ durch Trennen der Variablen:", "First the homogeneous equation $y'=" .. hom .. "y$ by separation of variables:")
      else w.text("Trennen der Variablen ($y\\neq 0$):", "Separation of variables ($y\\neq 0$):") end
      local H = { "\\int\\frac{1}{y}\\,\\mathrm{d}y&=\\int " .. paren(st(o.p)) .. "\\,\\mathrm{d}x", "\\ln|y|&=" .. st(r.G) .. "+c", "y&=C\\," .. (st(r.h)) }
      w.raw("\\begin{alignat*}{2}" .. (function() local q = {} for i, x in ipairs(H) do q[i] = (i > 1 and "\\Leftrightarrow" or "") .. "\\quad&&" .. x end return table.concat(q, "\\\\") end)() .. "\\end{alignat*}")
      w.text("mit $C=\\pm\\mathrm{e}^{c}$; $C=0$ gehört zur Lösung $y=0$.", "with $C=\\pm\\mathrm{e}^{c}$; $C=0$ belongs to the solution $y=0$.")
      if o.q:iszero() then return constant(E.var("C") * r.h) end
      w.next()
      w.text("Variation der Konstanten, $y=K(x)\\cdot " .. st(r.h) .. "$:", "Variation of constants, $y=K(x)\\cdot " .. st(r.h) .. "$:")
      w.math("K'(x)=" .. paren(st(o.q)) .. "\\cdot " .. st(one / r.h) .. "\\quad\\Rightarrow\\quad K(x)=" .. st(r.K) .. "+C")
      w.next()
      w.text("Allgemeine Lösung:", "General solution:")
      w.math("y=" .. st(r.yp) .. "+C\\," .. st(r.h))
      return constant(r.yp + E.var("C") * r.h, r.yp, r.h)
    end
    -- trennbar?
    local x0, y0, v
    for _, p in ipairs { { 1, 1 }, { 2, 1 }, { 1, 2 }, { 2, 3 } } do v = E.value(o.rhs, { x = p[1], y = p[2] }) if v == v and abs(v) > 1e-9 and abs(v) < huge then x0, y0 = E.new(p[1]), E.new(p[2]) break end end
    if not x0 then T.fail("nicht trennbar") end
    local g, h = E.subst(o.rhs, { y = y0 }), E.subst(o.rhs, { x = x0 }) / E.subst(o.rhs, { x = x0, y = y0 })
    if not (g * h - o.rhs):iszero() then T.fail("die Gleichung ist weder linear noch trennbar") end
    -- Zahlenfaktoren zur x-Seite
    w.text("Trennen der Variablen:", "Separation of variables:")
    local Hy, Gx = prim(one / h, "y", C), prim(g, "x", C)
    w.raw("\\begin{alignat*}{2}\\quad&&y'&=" .. st(o.rhs) .. "\\\\\\Rightarrow\\quad&&\\int " .. paren(st(one / h)) .. "\\,\\mathrm{d}y&=\\int " .. paren(st(g)) .. "\\,\\mathrm{d}x\\\\\\Leftrightarrow\\quad&&" .. st(Hy) .. "&=" .. st(Gx) .. "+C\\end{alignat*}")
    local q = L[1]
    w.next()
    local c, text
    if q then
      c = E.subst(Hy, { y = q[3] }) - E.subst(Gx, { x = q[2] })
      w.text("Anfangswert $y(" .. st(q[2]) .. ")=" .. st(q[3]) .. "$:", "Initial value $y(" .. st(q[2]) .. ")=" .. st(q[3]) .. "$:")
      w.math("C=" .. st(c))
    end
    local target = E.text(Gx + (c or E.var("C")))
    local ok, sol = pcall(Eq.solve, E.text(Hy) .. "=" .. target, "y", C.o)
    local R0 = {}
    for _, z in ipairs(ok and sol or {}) do for _, u in ipairs(z.solutions or {}) do
      if u.t then
        if q then local y = E.value(u.t, { x = val(q[2]) }) if y == y and abs(y - val(q[3])) < 1e-9 then R0[#R0 + 1] = "y=" .. T.gap(C, st(u.t)) end
        else R0[#R0 + 1] = "y=" .. st(u.t) end
      end
    end end
    if #R0 > 0 then w.text("Nach $y$ auflösen:", "Solve for $y$:") w.math(table.concat(R0, "\\;\\lor\\;")) end
  end
end
