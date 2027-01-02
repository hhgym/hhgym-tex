-- hhgym-analysis-discussion.lua -- Bibliothek discussion: Kurvendiskussion, Tabellen mit tkz-tab
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
  local A, S, E, K, Eq, St, Cal, U, W = T.A, T.S, T.E, T.K, T.Eq, T.St, T.Cal, T.U, T.W
  local abs, max, min, huge, floor = math.abs, math.max, math.min, math.huge, math.floor
  local zero = E.new(0)
  local function signed(s) return s:sub(1, 1) == "-" and s or "+" .. s end
  local function ends(e, d) return A.endpoint(e, d) end
  local function interval(C, L, x) return (A.intervaltex(L, x, setmetatable({ form = "interval" }, { __index = C.o }))) end
  -- Menge ohne "x \in"
  local function settex(C, L, x)
    if #L == 1 and not L[1].a and not L[1].b then return "\\mathbb{R}" end
    return (interval(C, L, x):gsub("^.-\\in%s*", "", 1))
  end
  T.settex = settex
  -- untersuchter Bereich; periodische Funktionen: eine Periode
  local function scope(C, f, w)
    local o = { from = C.range and C.range.from, to = C.range and C.range.to }
    if not o.from and not o.to then
      local p = S.period(f)
      if p then
        o.from, o.to, o.period = zero, p, p
        if w then w.text("$" .. f:symbol() .. "$ hat die Periode $" .. A.short(p, C.o) .. "$, es genügt das Intervall $[0;" .. A.short(p, C.o) .. "]$.",
          "$" .. f:symbol() .. "$ has the period $" .. A.short(p, C.o) .. "$, the interval $[0," .. A.short(p, C.o) .. "]$ is enough.") end
      end
    end
    return o
  end
  T.scope = scope

  ----------------------------------------------------------------------
  -- Tabellen
  ----------------------------------------------------------------------
  -- Knoten der Kopfzeile: { x =, t =, inf = true }, dazu Felder dazwischen mit inside
  local function nodes(f, o, extra)
    local N, seen = {}, {}
    local function put(p, x)
      if abs(x) == huge then N[#N + 1] = { x = x, inf = true } return end
      for _, n in ipairs(N) do if abs(n.x - x) < 1e-9 * max(1, abs(x)) then n.t = n.t or p and p.t return end end
      N[#N + 1] = { x = x, t = p and p.t }
    end
    local set = S.domain(f, o)
    for _, v in ipairs(set) do put(v.a, ends(v.a, -huge)) put(v.b, ends(v.b, huge)) end
    local lo, hi = ends(set[1] and set[1].a, -huge), ends(set[#set] and set[#set].b, huge)
    local function all(L) for _, p in ipairs(L) do if p.x >= lo and p.x <= hi then put(p, p.x) end end end
    all(S.gaps(f, o))
    for _, L in ipairs(extra) do all(L) end
    for _, x in ipairs(f:breaks()) do if x > lo and x < hi then put({ t = E.new(x) }, x) end end
    table.sort(N, function(a, b) return a.x < b.x end)
    -- doppelte Enden von -inf/inf
    local M = {}
    for _, n in ipairs(N) do if not (M[#M] and M[#M].x == n.x) then M[#M + 1] = n end end
    for i = 1, #M - 1 do
      local a, b = M[i].x, M[i + 1].x
      M[i].mid = a == -huge and (b == huge and 0.37 or b - 1) or b == huge and a + 1 or (a + b) / 2
      M[i].inside = A.inset(M[i].mid, set) and f(M[i].mid) == f(M[i].mid)
    end
    return M
  end
  local function head(C, N)
    local r = {}
    for i, n in ipairs(N) do r[i] = T.math((T.exact(C, n.inf and n.x or n.t or n.x))) end
    return "{" .. table.concat(r, " , ") .. "}"
  end
  local function signrow(C, N, g, f)
    local r = {}
    for i, n in ipairs(N) do
      if n.inf then r[#r + 1] = ""
      else
        local y = g(n.x)
        if f and f(n.x) ~= f(n.x) or y ~= y or n.corner then r[#r + 1] = "d"
        elseif abs(y) < 1e-9 then r[#r + 1] = "z" else r[#r + 1] = (i == 1 or i == #N) and "" or "t" end
      end
      if i < #N then
        if not n.inside then r[#r + 1] = "h"
        else local y = g(n.mid) r[#r + 1] = abs(y) < 1e-12 and "$0$" or C.blank and "\\anaGap{$" .. (y > 0 and "+" or "-") .. "$}" or (y > 0 and "+" or "-") end
      end
    end
    -- ein hatched-Feld braucht beide Raender
    return "\\tkzTabLine{" .. table.concat(r, ",") .. "}"
  end
  local function varrow(C, N, f, d)
    local r = {}
    local function at(n, side)
      local l = S.limit(f, n.inf and (n.x > 0 and "inf" or "-inf") or { t = n.t, x = n.x }, side, { positive = C.o.positive, sample = f.sample })
      local s = l.kind == "finite" and (T.exact(C, l)) or l.kind == "inf" and "+\\infty" or l.kind == "-inf" and "-\\infty" or ""
      return s == "" and "" or "$" .. (C.blank and "\\text{\\anaGap{$" .. s .. "$}}" or s) .. "$", l.kind == "finite" and l.x or nil
    end
    local function dir(n) local y = n and n.inside and d(n.mid) if not y then return 0 end return y > 1e-12 and 1 or y < -1e-12 and -1 or 0 end
    for i, n in ipairs(N) do
      local p = N[i - 1]
      local l, q = dir(p), dir(n)
      local left, right = l > 0 and "+" or "-", q > 0 and "-" or "+"
      local inl, inr = p and p.inside, n.inside and i < #N
      local y = f(n.x)
      local def = not n.inf and y == y
      if def and abs(y) < 1e-9 then y = 0 end
      local vl, vr, xl, xr = "", ""
      if inl then vl, xl = at(n, "-") end
      if inr then vr, xr = at(n, "+") end
      local function near(v) return v and abs(v - y) < 1e-5 * max(1, abs(y)) end
      if def and not n.t and near(xl) and near(xr) then vl = vr end   -- nur gerundet bekannte Stelle
      local value = def and "$" .. (C.blank and "\\text{\\anaGap{$" .. (T.exact(C, n.t and { t = f:at(n.t), x = y } or y)) .. "$}}" or (T.exact(C, n.t and { t = f:at(n.t), x = y } or y))) .. "$" or ""
      local s
      if n.inf then s = inl and left .. "/ " .. vl or right .. "/ " .. vr
      elseif inl and inr then
        if def and vl == vr then
          if l == q or l == 0 or q == 0 then s = "R/" else s = left .. "/ " .. value end
        else s = left .. "D" .. right .. "/ " .. vl .. " / " .. vr end
      elseif inl then                            -- danach nicht definiert
        local last = i == #N
        s = left .. (def and "" or "D") .. (last and "" or "H") .. "/ " .. (def and value or vl)
      elseif inr then s = (def and "" or "D") .. right .. "/ " .. (def and value or vr)
      else s = "R/" end
      r[#r + 1] = s
    end
    return "\\tkzTabVar{" .. table.concat(r, " , ") .. "}"
  end
  local function tab(C, m, N, rows, f)
    local L = { T.math(T.var(f)) .. " / 0.8" }
    for _, r in ipairs(rows) do L[#L + 1] = "{" .. r.label .. "} / " .. r.h end
    local out = { "\\begin{tikzpicture}[baseline=(current bounding box.center)]\\tkzTabInit[lgt=" .. (m.head or "1.8") .. ", espcl=" .. (m.column or "1.9") .. ", deltacl=0.5]{" .. table.concat(L, " , ") .. "}" .. head(C, N) }
    for _, r in ipairs(rows) do out[#out + 1] = r.code end
    return table.concat(out) .. "\\end{tikzpicture}"
  end
  local function corners(N, X) for _, p in ipairs(X) do if p.corner then for _, n in ipairs(N) do if abs(n.x - p.x) < 1e-9 then n.corner = true end end end end end
  T.textknown.VariationTable = "second;x;head;column;zeros"
  function T.texts.VariationTable(C, m, args)
    local f = T.read(C, args[1])
    C.range = {} C.range.from, C.range.to = T.range(C, m.x)
    local o = scope(C, f)
    local X = S.extrema(f, o)
    local d, dd = f:diff(), f:diff(2)
    local ex = { X }
    if T.flag(m.second) then ex[2] = S.inflections(f, o) end
    if T.flag(m.zeros) then ex[#ex + 1] = S.zeros(f, o) end
    local N = nodes(f, o, ex)
    corners(N, X)
    local rows = { { label = T.math(d:label()), h = "0.8", code = signrow(C, N, d, f) } }
    if T.flag(m.second) then rows[2] = { label = T.math(dd:label()), h = "0.8", code = signrow(C, N, dd, f) } end
    rows[#rows + 1] = { label = T.math(f:label()), h = "1.8", code = varrow(C, N, f, d) }
    return tab(C, m, N, rows, f)
  end
  T.textknown.SignTable = "rows;factors;x;head;column"
  function T.texts.SignTable(C, m, args)
    local f = T.read(C, args[1])
    C.range = {} C.range.from, C.range.to = T.range(C, m.x)
    local o = scope(C, f)
    local G = {}
    if m.rows then for _, s in ipairs(K.splittop(K.stripbraces(m.rows), ";")) do G[#G + 1] = T.read(C, s) end
    elseif T.flag(m.factors, true) and f.t then
      local L = E.factor(f.t)
      if #L > 1 then
        for _, q in ipairs(L) do if E.has(q.t, f.var) then G[#G + 1] = q.m % 2 == 0 and T.read(C, "(" .. E.text(q.t) .. ")^" .. abs(q.m)) or A.fromterm(q.t, nil, f.var, f.o) end end
        if E.value(L.c, {}) < 0 then table.insert(G, 1, A.fromterm(L.c, nil, f.var, f.o)) end
        if #G == 1 then G = {} end
      end
    end
    local Z = { S.zeros(f, o) }
    for _, g in ipairs(G) do Z[#Z + 1] = S.zeros(g, o) end
    for _, z in ipairs(Z) do if z.all then for k in ipairs(z) do z[k] = nil end end end
    local N = nodes(f, o, Z)
    local rows = {}
    for _, g in ipairs(G) do rows[#rows + 1] = { label = T.math(g.name and g:label() or g:tex(C.o)), h = "0.7", code = signrow(C, N, g) } end
    rows[#rows + 1] = { label = T.math(f:label()), h = "0.8", code = signrow(C, N, f, f) }
    return tab(C, m, N, rows, f)
  end

  ----------------------------------------------------------------------
  -- Rechenwege
  ----------------------------------------------------------------------
  function T.stepkinds.domain(C, w, f)
    local set, cond = S.domain(f)
    local x = T.var(f)
    local D = f.name and f.name ~= "f" and "D_{" .. A.nametex(f.name) .. "}" or "D_f"
    if f.piecewise then w.math(D .. "=" .. T.gap(C, settex(C, set, f.var))) return end
    if #cond == 0 then w.text("Der Term ist für alle reellen Zahlen definiert:", "The term is defined for all real numbers:") w.math(D .. "=" .. T.gap(C, "\\mathbb{R}")) return end
    local only, points = true, {}
    for _, c in ipairs(cond) do
      local t = A.short(c.t, C.o)
      if c.rel == "~=" then
        w.text("Der Nenner darf nicht null werden:", "The denominator must not be zero:")
        local src = E.text(c.t) .. "=0"
        local all = Eq.solve(src, f.var, C.o)
        local ok, rows = pcall(W.equation, src, f.var, C.o)
        rows = ok and rows or { { s = t .. "=0" } }
        if all and all[1] and all[1].kind == "finite" and all[1].solutions and #all[1].solutions > 0 then
          St.finish(rows, Eq.solutiontex(all, f.var, setmetatable({ logic = true }, { __index = C.o })), C.o)
          w.rows(rows)
          for _, s in ipairs(all[1].solutions) do if s.integer then only = false else points[#points + 1] = s end end
          if all.general then only = false end
        else w.math(t .. "\\neq 0") w.text("Das ist immer erfüllt.", "This is always true.") end
      else
        only = false
        w.text(c.rel == ">" and "Das Argument des Logarithmus muss positiv sein:" or "Unter der Wurzel darf nichts Negatives stehen:", c.rel == ">" and "The argument of the logarithm has to be positive:" or "The radicand must not be negative:")
        if E.text(c.t) == f.var then w.math(t .. (c.rel == ">" and ">0" or "\\geq 0"))
        else
          local src = E.text(c.t) .. c.rel .. "0"
          local L = U.solve(src, f.var, C.o)
          local ok, rows = pcall(W.inequality, src, f.var, C.o, L)
          rows = ok and rows or { { s = t .. (c.rel == ">" and ">0" or "\\geq 0") } }
          if L then St.finish(rows, U.solutiontex(L, f.var, C.o), C.o) end
          w.rows(rows)
        end
      end
    end
    if only and #points > 0 then
      table.sort(points, function(a, b) return E.value(a.t or E.new(a.x), f.sample or {}) < E.value(b.t or E.new(b.x), f.sample or {}) end)
      local P, last = {}, nil
      for _, p in ipairs(points) do local s = (T.exact(C, p)) if s ~= last then P[#P + 1] = s last = s end end
      w.math(D .. "=" .. T.gap(C, "\\mathbb{R}\\setminus\\{" .. table.concat(P, ";\\,") .. "\\}"))
    elseif select(3, S.domain(f)) then w.math(D .. "=\\{" .. x .. "\\in\\mathbb{R}\\mid " .. (function() local L = {} for i, c in ipairs(cond) do L[i] = A.short(c.t, C.o) .. (c.rel == "~=" and "\\neq 0" or c.rel == ">" and ">0" or "\\geq 0") end return table.concat(L, ",\\;") end)() .. "\\}")
    else w.math(D .. "=" .. T.gap(C, settex(C, set, f.var))) end
  end
  function T.stepkinds.symmetry(C, w, f)
    local sy, more = S.symmetry(f)
    local x = T.var(f)
    if f.piecewise then
      w.text(sy == "even" and "Der Graph ist achsensymmetrisch zur $y$-Achse." or sy == "odd" and "Der Graph ist punktsymmetrisch zum Ursprung." or "Der Graph ist weder zur $y$-Achse noch zum Ursprung symmetrisch.",
        sy == "even" and "The graph is symmetric about the $y$-axis." or sy == "odd" and "The graph is symmetric about the origin." or "The graph is symmetric neither about the $y$-axis nor about the origin.")
      return
    end
    local m = -E.var(f.var)
    local r = E.subst(f.t, { [f.var] = m })
    local i = T.insert(C, f, m)
    local L = {}
    if i then L[1] = "=" .. i end
    local s = sy == "even" and f:tex(C.o) or sy == "odd" and "-\\left(" .. f:tex(C.o) .. "\\right)" or A.short(r, C.o)
    if s ~= i then L[#L + 1] = "=" .. s end
    if sy then L[#L + 1] = "=" .. (sy == "odd" and "-" or "") .. f:label() end
    local blank = C.blank
    w.chain(f:label("-" .. x), L)
    if sy == "even" then w.text("Der Graph ist achsensymmetrisch zur $y$-Achse.", "The graph is symmetric about the $y$-axis.")
    elseif sy == "odd" then w.text("Der Graph ist punktsymmetrisch zum Ursprung.", "The graph is symmetric about the origin.")
    else
      w.text("Das ist weder $" .. f:label() .. "$ noch $-" .. f:label() .. "$, der Graph ist weder zur $y$-Achse noch zum Ursprung symmetrisch.", "This is neither $" .. f:label() .. "$ nor $-" .. f:label() .. "$, the graph is symmetric neither about the $y$-axis nor about the origin.")
      if more then
        local t = A.short(more.t, C.o)
        if more.axis then w.text("Er ist aber symmetrisch zur Geraden $" .. x .. "=" .. t .. "$.", "But it is symmetric about the line $" .. x .. "=" .. t .. "$.")
        else w.text("Er ist aber punktsymmetrisch zu seinem Wendepunkt $W" .. T.pair(C, t, A.short(more.yt, C.o)) .. "$.", "But it is symmetric about its point of inflection $I" .. T.pair(C, t, A.short(more.yt, C.o)) .. "$.") end
      end
    end
  end
  -- einfache Zahl zwischen a und b
  local function nice(a, b)
    if a == -huge and b == huge then return 0 end
    if a == -huge then return floor(b - 1e-9) == b - 1 and b - 1 or floor(b - 1e-9) < b and floor(b - 1e-9) or floor(b) - 1 end
    if b == huge then return floor(a + 1e-9) + 1 end
    local c = (a + b) / 2
    for _, d in ipairs { 1, 2, 4, 5, 10, 20, 50, 100, 1000 } do
      local v = floor(c * d + 0.5) / d
      if v > a + 1e-9 and v < b - 1e-9 then return v end
    end
    return c
  end
  T.niceinside = nice
  local function testvalue(C, g, x)              -- g(x)=.. mit gerundetem Wert
    local t = A.term(T.tidy(x))
    local y = g:at(t)
    local s, rel
    if y and #g.params == 0 then s = A.short(y, C.o) rel = "=" if not s:match("^%-?%d+$") and not s:match("^%-?\\frac{%d+}{%d+}$") then s, rel = T.fixed(C, g(x), C.digits or 2), "\\approx " end
    else s, rel = T.fixed(C, g(x), C.digits or 2), "\\approx " end
    return g:label(T.fixed(C, x, 4)) .. rel .. s, g(x)
  end
  local function neighbours(p, L, f, o)
    local a, b = -huge, huge
    local function look(x) if x < p.x - 1e-9 then a = max(a, x) elseif x > p.x + 1e-9 then b = min(b, x) end end
    for _, q in ipairs(L) do look(q.x) end
    for _, v in ipairs(S.domain(f, o)) do look(ends(v.a, -huge)) look(ends(v.b, huge)) end
    for _, g in ipairs(S.gaps(f, o)) do look(g.x) end
    return a, b
  end
  local names = { de = { max = "Hochpunkt", min = "Tiefpunkt", saddle = "Sattelpunkt", H = "H", T = "T" }, en = { max = "maximum", min = "minimum", saddle = "saddle point", H = "H", T = "L" } }
  T.pointwords = names
  T.stepnames["extreme points"] = "extrema"
  function T.stepkinds.extrema(C, w, f, rest, m)
    local o = scope(C, f, w)
    local d, dd = f:diff(), f:diff(2)
    local n = names[C.lang] or names.en
    local X = S.extrema(f, o)
    w.text("Notwendige Bedingung: $" .. d:label() .. "=0$", "Necessary condition: $" .. d:label() .. "=0$")
    local L0
    if X.all then w.text("$" .. f:symbol() .. "$ ist konstant.", "$" .. f:symbol() .. "$ is constant.") return X end
    L0 = T.zero(C, w, d, f, o)
    local smooth, sharp = {}, {}
    for _, p in ipairs(X) do if p.corner then sharp[#sharp + 1] = p else smooth[#smooth + 1] = p end end
    if L0.general and #smooth > 0 then w.text("Im betrachteten Intervall sind das die Stellen", "In this interval these are the places") w.math(T.solutions(C, smooth, T.var(f), ",\\;")) end
    local count = { max = 0, min = 0, saddle = 0 }
    for _, p in ipairs(X) do count[p.kind] = count[p.kind] + 1 end
    local k = { max = 0, min = 0, saddle = 0 }
    for _, p in ipairs(X) do k[p.kind] = k[p.kind] + 1 p.name = (p.kind == "max" and n.H or p.kind == "min" and n.T or "S") .. (count[p.kind] > 1 and "_{" .. k[p.kind] .. "}" or "") end
    local function result(p) return "\\text{" .. n[p.kind] .. " }" .. p.name .. T.pair(C, T.gap(C, (T.exact(C, p))), T.gap(C, (T.exact(C, p.yt and { t = p.yt, x = p.y } or p.y)))) end
    if #smooth > 0 then w.next() end
    local told
    for _, p in ipairs(smooth) do
      local sec = p.second
      if sec and #f.params > 0 then sec = (not sec:iszero()) and sec or nil end
      local flat = not p.secondx or abs(p.secondx) < 1e-9
      if m.method ~= "sign" and not flat then
        if told ~= 1 then w.text("Hinreichende Bedingung: $" .. d:label() .. "=0$ und $" .. dd:label() .. "\\neq 0$", "Sufficient condition: $" .. d:label() .. "=0$ and $" .. dd:label() .. "\\neq 0$") told = 1 end
        local s = sec and A.short(sec, C.o)
        local exact = s and (#s < 30 or #f.params > 0)
        w.math(dd:label(p.t and T.arg(A.short(p.t, C.o)) or (T.exact(C, p))) .. (exact and "=" .. s or T.near(C, p.secondx, C.digits or 2)) .. (p.secondx < 0 and "<0" or ">0") .. "\\quad\\Rightarrow\\quad " .. result(p))
      else
        local a, b = neighbours(p, X, f, o)
        if m.method ~= "sign" and p.t then w.text("Hier ist $" .. dd:label(T.arg(A.short(p.t, C.o))) .. "=0$, deshalb wird der Vorzeichenwechsel von $" .. d:symbol() .. "$ geprüft:", "Here $" .. dd:label(T.arg(A.short(p.t, C.o))) .. "=0$, so the sign change of $" .. d:symbol() .. "$ is checked:")
        elseif told ~= 2 then w.text("Hinreichende Bedingung: $" .. d:symbol() .. "$ wechselt das Vorzeichen.", "Sufficient condition: $" .. d:symbol() .. "$ changes its sign.") told = 2 end
        local l, yl = testvalue(C, d, nice(a, p.x))
        local r, yr = testvalue(C, d, nice(p.x, b))
        w.math(l .. (yl > 0 and ">0" or "<0") .. ",\\quad " .. r .. (yr > 0 and ">0" or "<0") .. "\\quad\\Rightarrow\\quad " .. result(p))
      end
    end
    for _, p in ipairs(sharp) do
      local xs = (T.exact(C, p))
      w.next()
      w.text("An der Stelle $" .. T.var(f) .. "=" .. xs .. "$ hat der Graph einen Knick, dort ist $" .. f:symbol() .. "$ nicht differenzierbar.", "At $" .. T.var(f) .. "=" .. xs .. "$ the graph has a corner, there $" .. f:symbol() .. "$ is not differentiable.")
      if p.kind ~= "saddle" then
        w.text("$" .. d:symbol() .. "$ wechselt das Vorzeichen von " .. (p.before > 0 and "$+$ nach $-$" or "$-$ nach $+$") .. ":", "$" .. d:symbol() .. "$ changes its sign from " .. (p.before > 0 and "$+$ to $-$" or "$-$ to $+$") .. ":")
        w.math(result(p))
      end
    end
    if #f.params == 1 and not C.quiet and #X > 0 then  -- haengt die Art vom Vorzeichen des Parameters ab?
      local a, pos = f.params[1], false
      for _, n in ipairs(C.o.positive or {}) do pos = pos or n == a end
      local g = not pos and A.read(f:label():gsub("_{(%w+)}", "_%1") .. "=" .. f.pieces[1].src, setmetatable({ sample = { [a] = -f.sample[a] } }, { __index = C.o }))
      if g then
        local Y = S.extrema(g, {})
        local same = #Y == #X
        for _, p in ipairs(X) do local hit for _, q in ipairs(Y) do if p.t and q.t and E.equal(p.t, q.t) and p.kind == q.kind then hit = true end end same = same and hit end
        if not same then w.text("Das gilt für $" .. A.nametex(a) .. ">0$; für $" .. A.nametex(a) .. "\\leq 0$ ist neu zu prüfen.", "This holds for $" .. A.nametex(a) .. ">0$; for $" .. A.nametex(a) .. "\\leq 0$ it has to be checked again.") end
      end
    end
    if #X == 0 then w.text("Es gibt keine lokalen Extremstellen.", "There are no local extrema.") end
    return X
  end
  T.stepnames["inflection points"] = "inflections"
  function T.stepkinds.inflections(C, w, f, rest, m)
    local o = scope(C, f, w)
    local dd, d3, d = f:diff(2), f:diff(3), f:diff()
    w.text("Notwendige Bedingung: $" .. dd:label() .. "=0$", "Necessary condition: $" .. dd:label() .. "=0$")
    local X = S.inflections(f, o)
    if X.all then w.text("Das gilt überall, der Graph ist eine Gerade.", "This is true everywhere, the graph is a straight line.") return X end
    local L0 = T.zero(C, w, dd, f, o)
    if L0.general and #X > 0 then w.text("Im betrachteten Intervall sind das die Stellen", "In this interval these are the places") w.math(T.solutions(C, X, T.var(f), ",\\;")) end
    local total, k = 0, 0
    for _, p in ipairs(X) do if p.kind ~= "flat" then total = total + 1 end end
    if #X > 0 then w.next() end
    local told
    for _, p in ipairs(X) do
      local xs = p.t and T.arg(A.short(p.t, C.o)) or (T.exact(C, p))
      local y3 = d3(p.x)
      if p.kind ~= "flat" then k = k + 1 end
      local function result()
        if p.kind == "flat" then return "\\text{" .. T.say(C, "kein Wendepunkt", "no point of inflection") .. "}" end
        return "\\text{" .. (p.saddle and T.say(C, "Sattelpunkt", "saddle point") or T.say(C, "Wendepunkt", "point of inflection")) .. " }" .. T.say(C, "W", "I") .. (total > 1 and "_{" .. k .. "}" or "") .. T.pair(C, T.gap(C, (T.exact(C, p))), T.gap(C, (T.exact(C, p.yt and { t = p.yt, x = p.y } or p.y))))
      end
      if m.method ~= "sign" and abs(y3) > 1e-9 then
        if told ~= 1 then w.text("Hinreichende Bedingung: $" .. dd:label() .. "=0$ und $" .. d3:label() .. "\\neq 0$", "Sufficient condition: $" .. dd:label() .. "=0$ and $" .. d3:label() .. "\\neq 0$") told = 1 end
        local s = p.third and A.short(p.third, C.o)
        local exact = s and (#s < 30 or #f.params > 0)
        w.math(d3:label(xs) .. (exact and "=" .. s or T.near(C, y3, C.digits or 2)) .. "\\neq 0\\quad\\Rightarrow\\quad " .. result())
      else
        if m.method ~= "sign" then w.text("Hier ist $" .. d3:label(xs) .. "=0$, deshalb wird der Vorzeichenwechsel von $" .. dd:symbol() .. "$ geprüft:", "Here $" .. d3:label(xs) .. "=0$, so the sign change of $" .. dd:symbol() .. "$ is checked:")
        elseif told ~= 2 then w.text("Hinreichende Bedingung: $" .. dd:symbol() .. "$ wechselt das Vorzeichen.", "Sufficient condition: $" .. dd:symbol() .. "$ changes its sign.") told = 2 end
        local a, b = neighbours(p, X, f, o)
        local l, yl = testvalue(C, dd, nice(a, p.x))
        local r, yr = testvalue(C, dd, nice(p.x, b))
        w.math(l .. (yl > 0 and ">0" or "<0") .. ",\\quad " .. r .. (yr > 0 and ">0" or "<0") .. "\\quad\\Rightarrow\\quad " .. result())
      end
    end
    if total == 0 then w.text("Es gibt keinen Wendepunkt.", "There is no point of inflection.") end
    return X
  end
  T.stepnames["inflection tangent"] = "inflectiontangent"
  function T.stepkinds.inflectiontangent(C, w, f)
    local X = S.inflections(f, scope(C, f, w))
    local n = 0
    for _, p in ipairs(X) do
      if p.kind ~= "flat" and p.t then n = n + 1 if n > 1 then w.next() end T.need("derivative") T.stepkinds.tangent(C, w, f, E.text(p.t)) end
    end
    if n == 0 then w.text("Es gibt keinen Wendepunkt.", "There is no point of inflection.") end
  end
  -- Tabelle: Intervall, Testwert, Vorzeichen, Folgerung
  local function signlist(C, w, f, g, L, words)
    local R0 = {}
    for _, v in ipairs(L) do
      local x = nice(v.xa, v.xb)
      local s, y = testvalue(C, g, x)
      local closed = { a = v.a, b = v.b }
      R0[#R0 + 1] = "$" .. settex(C, { closed }, f.var) .. "$&$" .. s .. (v.s > 0 and ">0" or v.s < 0 and "<0" or "") .. "$&" .. T.gap(C, v.s > 0 and words[1] or v.s < 0 and words[2] or words[3]):gsub("%$\\displaystyle (.*)%$", "%1")
    end
    w.raw("\\begin{center}\\renewcommand\\arraystretch{1.25}\\begin{tabular}{l|l|l}" .. T.say(C, "Intervall", "interval") .. "&" .. T.say(C, "Testwert", "test value") .. "&$" .. f:symbol() .. "$\\\\\\hline " .. table.concat(R0, "\\\\") .. "\\end{tabular}\\end{center}")
  end
  T.stepnames["monotony"] = "monotonicity"
  function T.stepkinds.monotonicity(C, w, f)
    local o = scope(C, f, w)
    local d = f:diff()
    local L, X = S.monotony(f, o)
    if #X > 0 and X[1] then w.text("$" .. d:symbol() .. "$ kann das Vorzeichen nur an seinen Nullstellen und an Lücken wechseln:", "$" .. d:symbol() .. "$ can only change its sign at its zeros and at gaps:") end
    signlist(C, w, f, d, L, C.lang == "de" and { "streng monoton wachsend", "streng monoton fallend", "konstant" } or { "strictly increasing", "strictly decreasing", "constant" })
  end
  function T.stepkinds.curvature(C, w, f)
    local o = scope(C, f, w)
    local L = S.curvature(f, o)
    signlist(C, w, f, f:diff(2), L, C.lang == "de" and { "linksgekrümmt", "rechtsgekrümmt", "nicht gekrümmt" } or { "concave up", "concave down", "not curved" })
  end
  T.stepnames["behaviour"] = "boundary"
  T.stepnames["limits"] = "boundary"
  function T.stepkinds.boundary(C, w, f)
    local x = T.var(f)
    if S.period(f) then w.text("$" .. f:symbol() .. "$ ist periodisch und hat für $" .. x .. "\\to\\pm\\infty$ keinen Grenzwert.", "$" .. f:symbol() .. "$ is periodic and has no limit for $" .. x .. "\\to\\pm\\infty$.") return end
    local L = {}
    for _, b in ipairs(S.boundary(f, { from = C.range and C.range.from, to = C.range and C.range.to })) do
      if b.closed then L[#L + 1] = f:label((T.exact(C, { t = b.at.t, x = ends(b.at) }))) .. "&=" .. T.gap(C, (T.exact(C, { t = b.yt, x = b.y })))
      else
        local at = type(b.at) == "string" and (b.at == "inf" and "\\infty" or "-\\infty") or (T.exact(C, b.at)) .. b.side
        L[#L + 1] = "\\lim_{" .. x .. "\\to " .. at .. "}" .. f:label() .. "&=" .. T.gap(C, T.limitvalue(C, b.limit))
      end
    end
    w.math("\\begin{aligned}" .. table.concat(L, "\\\\") .. "\\end{aligned}")
  end
  function T.stepkinds.asymptotes(C, w, f)
    local L = S.asymptotes(f)
    local x, y = T.var(f), f:symbol()
    local any
    for _, g in ipairs(L.vertical) do
      any = true
      local xs = (T.exact(C, g))
      w.math("\\lim_{" .. x .. "\\to " .. xs .. "-}" .. f:label() .. "=" .. T.limitvalue(C, g.left) .. ",\\qquad\\lim_{" .. x .. "\\to " .. xs .. "+}" .. f:label() .. "=" .. T.limitvalue(C, g.right))
      w.text("Senkrechte Asymptote: $" .. x .. "=" .. T.gap(C, xs) .. "$", "Vertical asymptote: $" .. x .. "=" .. T.gap(C, xs) .. "$")
    end
    local done
    for _, side in ipairs { "left", "right" } do
      local a = L[side]
      if a and not (done and E.equal(done, a.t)) then
        any, done = true, a.t
        if #L.vertical > 0 then w.next() end
        local both = L.left and L.right and E.equal(L.left.t, L.right.t)
        local to = both and "\\pm\\infty" or side == "left" and "-\\infty" or "\\infty"
        local rest = f.t and f.t - a.t
        if rest and E.has(a.t, f.var) and not rest:iszero() then w.math(f:label() .. "=" .. A.short(a.t, C.o) .. signed(A.short(rest, C.o))) w.text("Der letzte Summand geht für $" .. x .. "\\to" .. to .. "$ gegen $0$.", "The last summand tends to $0$ for $" .. x .. "\\to" .. to .. "$.")
        else w.math("\\lim_{" .. x .. "\\to " .. to .. "}" .. f:label() .. "=" .. A.short(a.t, C.o)) end
        local kind = a.curve and T.say(C, "Näherungskurve", "Asymptotic curve") or E.has(a.t, f.var) and T.say(C, "Schiefe Asymptote", "Oblique asymptote") or T.say(C, "Waagerechte Asymptote", "Horizontal asymptote")
        w.text(kind .. (both and "" or T.say(C, " für ", " for ") .. "$" .. x .. "\\to" .. to .. "$") .. ": $y=" .. T.gap(C, A.short(a.t, C.o)) .. "$")
      end
    end
    if not any then w.text("Der Graph hat keine Asymptoten.", "The graph has no asymptotes.") end
  end
  function T.stepkinds.gaps(C, w, f)
    local L = S.gaps(f)
    local x = T.var(f)
    if #L == 0 then w.text("$" .. f:symbol() .. "$ hat keine Definitionslücken oder Sprünge.", "$" .. f:symbol() .. "$ has no gaps or jumps.") end
    for i, g in ipairs(L) do
      if i > 1 then w.next() end
      local xs = (T.exact(C, g))
      if g.kind == "removable" then
        local N = f.t and not f.piecewise and E.factortex(f.t, C.o)
        w.math("\\lim_{" .. x .. "\\to " .. xs .. "}" .. f:label() .. (N and N ~= f:tex(C.o) and "=\\lim_{" .. x .. "\\to " .. xs .. "}" .. (N:find("[%+%-]", 2) and not N:find("^\\frac") and "\\left(" .. N .. "\\right)" or N) or "") .. "=" .. T.gap(C, T.limitvalue(C, g.limit)))
        w.text("An der Stelle $" .. xs .. "$ hat $" .. f:symbol() .. "$ eine hebbare Lücke, sie wird durch $" .. f:label(xs) .. "=" .. T.limitvalue(C, g.limit) .. "$ stetig geschlossen.", "At $" .. xs .. "$ $" .. f:symbol() .. "$ has a removable gap, it is closed continuously by $" .. f:label(xs) .. "=" .. T.limitvalue(C, g.limit) .. "$.")
      else
        w.math("\\lim_{" .. x .. "\\to " .. xs .. "-}" .. f:label() .. "=" .. T.gap(C, T.limitvalue(C, g.left)) .. ",\\qquad\\lim_{" .. x .. "\\to " .. xs .. "+}" .. f:label() .. "=" .. T.gap(C, T.limitvalue(C, g.right)))
        if g.kind == "pole" then
          local same = g.left.kind == g.right.kind
          w.text("Polstelle $" .. xs .. "$ " .. (same and "ohne" or "mit") .. " Vorzeichenwechsel.", "Pole at $" .. xs .. "$ " .. (same and "without" or "with") .. " change of sign.")
        else w.text("Sprungstelle $" .. xs .. "$.", "Jump at $" .. xs .. "$.") end
      end
    end
  end
  T.stepnames["global extrema"] = "global"
  T.stepnames["absolute extrema"] = "global"
  function T.stepkinds.global(C, w, f)
    local o = scope(C, f, w)
    local hi, lo = S.global(f, o)
    local B = S.boundary(f, o)
    w.text("Funktionswerte an den lokalen Extremstellen und am Rand:", "Values at the local extrema and at the boundary:")
    local L = {}
    for _, p in ipairs(S.extrema(f, o)) do L[#L + 1] = { p.x, f:label(p.t and T.arg(A.short(p.t, C.o)) or (T.exact(C, p))) .. "&=" .. (T.exact(C, { t = p.yt, x = p.y })) } end
    for _, b in ipairs(B) do
      if b.closed then L[#L + 1] = { ends(b.at), f:label((T.exact(C, { t = b.at.t, x = ends(b.at) }))) .. "&=" .. (T.exact(C, { t = b.yt, x = b.y })) }
      else
        local at = type(b.at) == "string" and (b.at == "inf" and "\\infty" or "-\\infty") or (T.exact(C, b.at)) .. b.side
        L[#L + 1] = { type(b.at) == "string" and (b.at == "inf" and huge or -huge) or ends(b.at), "\\lim_{" .. T.var(f) .. "\\to " .. at .. "}" .. f:label() .. "&=" .. T.limitvalue(C, b.limit) }
      end
    end
    table.sort(L, function(a, b) return a[1] < b[1] end)
    for i, l in ipairs(L) do L[i] = l[2] end
    w.math("\\begin{aligned}" .. table.concat(L, "\\\\") .. "\\end{aligned}")
    w.next()
    for _, q in ipairs { { hi, "Maximum", "maximum" }, { lo, "Minimum", "minimum" } } do
      local r = q[1]
      if #r.at > 0 then
        local P = {}
        for i, p in ipairs(r.at) do P[i] = "$" .. (T.exact(C, { t = p.t, x = p.x })) .. "$" end
        local y = T.gap(C, (T.exact(C, { t = r.yt, x = r.y })))
        w.text("Globales " .. q[2] .. ": $" .. y .. "$, angenommen bei $" .. T.var(f) .. "=$ " .. table.concat(P, ", "), "Global " .. q[3] .. ": $" .. y .. "$, attained at $" .. T.var(f) .. "=$ " .. table.concat(P, ", "))
      else w.text("Es gibt kein globales " .. q[2] .. ".", "There is no global " .. q[3] .. ".") end
    end
  end
  function T.stepkinds.range(C, w, f)
    local R0 = S.range(f, C.range)
    w.text("Aus den Extremwerten und dem Verhalten an den Rändern folgt:", "From the extreme values and the behaviour at the boundary follows:")
    w.math("W" .. (f.name and f.name ~= "f" and "_{" .. A.nametex(f.name) .. "}" or "_f") .. "=" .. T.gap(C, settex(C, R0, f.var)))
  end

  ----------------------------------------------------------------------
  -- alles zusammen
  ----------------------------------------------------------------------
  local titles = {
    domain = { "Definitionsbereich", "Domain" }, symmetry = { "Symmetrie", "Symmetry" }, intercepts = { "Schnittpunkte mit den Achsen", "Intersections with the axes" },
    derivatives = { "Ableitungen", "Derivatives" }, extrema = { "Extrempunkte", "Extreme points" }, inflections = { "Wendepunkte", "Points of inflection" },
    limits = { "Verhalten an den Rändern", "Behaviour at the boundary" }, asymptotes = { "Asymptoten", "Asymptotes" }, gaps = { "Definitionslücken", "Gaps" },
    monotonicity = { "Monotonie", "Monotonicity" }, curvature = { "Krümmung", "Curvature" }, global = { "Globale Extrema", "Global extrema" }, range = { "Wertebereich", "Range" },
    table = { "Variationstabelle", "Variation table" }, graph = { "Graph", "Graph" }, ["inflection tangent"] = { "Wendetangenten", "Tangents at points of inflection" },
  }
  T.textknown.Discussion = "parts;method;x;numbered"
  function T.texts.Discussion(C, m, args)
    local f = T.read(C, args[1])
    C.range = {} C.range.from, C.range.to = T.range(C, m.x)
    local P
    if type(m.parts) == "string" then P = T.list(m.parts)
    else
      P = { "domain", "symmetry", "intercepts" }
      local poly = f.t and E.poly(f.t, f.var)
      if #S.gaps(f) > 0 then P[#P + 1] = "gaps" end
      for _, k in ipairs { "limits", "derivatives", "extrema", "inflections", "range", "graph" } do P[#P + 1] = k end
      local q = S.asymptotes(f)
      if not poly and (q.left or q.right) then table.insert(P, #P - 5, "asymptotes") end
    end
    local w = T.doc(C)
    for i, k in ipairs(P) do
      local t = titles[k] or { k, k }
      if i > 1 then w.next() end
      local num = T.flag(m.numbered) and i .. ". " or ""
      w.head(num .. t[1], num .. t[2])
      if k == "table" then w.raw("\\par\\noindent\\anaVariationTable{" .. args[1] .. "}\\par")
      elseif k == "graph" then
        w.raw("\\par\\noindent\\anaDraw[points={extrema,inflections}" .. ((S.asymptotes(f).left or S.asymptotes(f).right or #S.asymptotes(f).vertical > 0) and ", asymptotes" or "") .. ", label=equation]{" .. args[1] .. "}\\par")
      elseif k == "derivatives" then T.stepkinds.derivative(C, w, f, "3", m)
      else
        local kind = T.stepnames[k] or k
        if not T.stepkinds[kind] then T.fail("parts=" .. k .. " unbekannt") end
        T.stepkinds[kind](C, w, f, "", m)
      end
    end
    return w.tex()
  end
  T.need("derivative")
end
