-- hhgym-algebra-quadratic.lua -- Bibliothek quadratic: quadratische Gleichungen, Ergaenzung, Diskriminante, Vieta, Vorzeichen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   a, b, c, x, t = T.quadratic(src, x, o)     Koeffizienten (Terme) eines Terms oder einer Gleichung
return function(T)
  local E, W, St, K = T.E, T.W, T.St, T.K
  local function lazy(n) return function() return require("hhgym-cas-" .. n) end end
  local S, U, F = lazy("equation"), lazy("inequality"), lazy("fractions")
  local Q = require("hhgym-cas-rational")
  local abs, max, min = math.abs, math.max, math.min

  function T.quadratic(src, x, o)
    local s = U().relations(src)
    local t, err = E.parse(s[1], o)
    if not t then return nil, err end
    if s[2] then local r r, err = E.parse(s[2], o) if not r then return nil, err end t = t - r end
    x = T.variable(src, x)
    local P, d = E.poly(t, x)
    if not P or d ~= 2 then return nil, "'" .. src .. "' ist nicht quadratisch in " .. x end
    local function c(i) return E.is(P[i]) and P[i] or E.new(P[i] or 0) end
    return c(2), c(1), c(0), x, t, #s > 1
  end

  local titles = {
    pq = { "$p$-$q$-Formel", "$p$-$q$ formula" }, abc = { "Mitternachtsformel", "Quadratic formula" },
    square = { "Quadratische Ergänzung", "Completing the square" }, factor = { "Satz vom Nullprodukt", "Zero product property" },
  }
  T.steptext("algQuadraticSteps", "x;method;set;universe;titles", function(m, C, args)
    local a, b, c, x = T.quadratic(args[1], m.x, T.options(C))
    if not a then return nil, b end
    local out, offset = {}, 0
    local M = m.method and T.list(m.method) or { false }
    for i, k in ipairs(M) do
      if k and not titles[k] then return nil, "method=" .. k .. " unbekannt (pq, abc, square, factor)" end
      local R_, err = T.solved(C, args[1], x, k or nil)
      if not R_ then return nil, err end
      local D = setmetatable({ step = C.step and C.step - offset or nil }, { __index = C })
      if C.step and C.step <= offset then D.step = 0 end
      if k and T.flag(m.titles, #M > 1) and (not C.step or C.step > offset) then out[#out + 1] = T.line("\\textbf{" .. (C.lang == "en" and titles[k][2] or titles[k][1]) .. "}") end
      out[#out + 1] = T.rows(D, R_.rows)
      offset = offset + #R_.rows
      if i == #M and T.flag(m.set, true) and R_.set and (not C.step or C.step >= offset) then out[#out + 1] = T.line("$\\mathbb{L}=" .. ((C.blanks.all or C.blanks.last) and T.gapmath(R_.set) or R_.set) .. "$") end
    end
    return table.concat(out) .. "\\algStepCount{" .. offset .. "}"
  end)

  ------------------------------------------------------------------------
  -- quadratische Ergaenzung als Umformung des Terms
  ------------------------------------------------------------------------
  local function signed(t, o)                                -- "+ 3x" oder "- 3x"
    local s = E.tex(t, o)
    if s:sub(1, 1) == "-" then return s end
    return "+" .. s
  end
  T.steptext("algSquareSteps", "x", function(m, C, args)
    local o = T.options(C)
    local a, b, c, x, t = T.quadratic(args[1], m.x, o)
    if not a then return nil, b end
    o = setmetatable({ main = x }, { __index = o })
    local X = E.tex(E.var(x), o)
    local one, L = E.new(1), {}
    local function add(s, law, info) if not L[1] or L[#L].s ~= s then L[#L + 1] = { s = s, law = law, info = info } end end
    add((W.tex(W.read((U().relations(args[1]))[1], "plain", o), o)))
    add((E.tex(t, o)), "order")
    local p = b / a
    local h = p / E.new(2)
    local A = E.tex(a, o)
    local pre = a == one and "" or (a == -one and "-" or (#a.num:terms() > 1 and "\\left(" .. A .. "\\right)" or A))
    local function wrap(s) s = tostring(s) return pre == "" and s or pre .. "\\left(" .. s .. "\\right)" end
    local tail = c:iszero() and "" or signed(c, o)
    if p:iszero() then return T.chain(C, L) end
    if pre ~= "" then add(wrap(X .. "^2" .. signed(p * E.var(x), o)) .. tail, "common", pre) end
    local H, neg = h, false
    if (E.tex(h, o)):sub(1, 1) == "-" then H, neg = -h, true end
    local ht = E.tex(H, o)
    local hb = (ht:find("frac") or #H.num:terms() > 1) and "\\left(" .. ht .. "\\right)" or ht
    if H.num:total() > 0 and #H.num:terms() == 1 and not ht:match("^%a$") then hb = "\\left(" .. ht .. "\\right)" end
    add(wrap(X .. "^2" .. (neg and "-" or "+") .. "2\\cdot " .. hb:gsub("^\\left%((\\frac.*)\\right%)$", "%1") .. "\\," .. X .. "+" .. hb .. "^2-" .. hb .. "^2") .. tail, "completing")
    local bracket = "\\left(" .. X .. (neg and "-" or "+") .. ht .. "\\right)^2"
    local laws = neg and "binom2" or "binom1"
    add(wrap(bracket .. "-" .. hb .. "^2") .. tail, laws)
    if pre ~= "" then add(pre .. bracket .. signed(-(a * h * h), o) .. tail, "distributive") end
    local rest = c - a * h * h
    add(pre .. bracket .. (rest:iszero() and "" or signed(rest, o)), "combine")
    return T.chain(C, L)
  end)

  -- Bild: x^2 + px als Quadrat und zwei Streifen, die Ecke fehlt
  T.known.algCompleteSquare = { "x;scale;length;names;blank;strips" }
  function T.cmd.algCompleteSquare(q, m, C, args)
    local o = { lang = C.lang }
    local a, b, c, x = T.quadratic(args[1], m.x, o)
    if not a then T.warn("\\algCompleteSquare: " .. b) return end
    local h = b / a / E.new(2)
    if #E.symbols(h) > 0 or E.value(h) <= 0 then T.warn("\\algCompleteSquare: im Bild muss der Faktor vor " .. x .. " eine positive Zahl sein") return end
    local X, hv = E.tex(E.var(x), o), E.value(h)
    local u = T.num(m.scale, 1) * 2.4
    local w = u * T.num(m.length, 1)                          -- gezeichnete Laenge von x
    local d = min(max(0.55, 0.3 * hv), 1.5) * T.num(m.scale, 1)
    local O = C.o
    local ht = E.tex(h, o)
    local function area(x1, y1, x2, y2, style, text, stage)
      local st = T.stage(C, stage)
      O:rect("alg tile, " .. style .. st, x1, y1, x2, y2)
      O:node("alg text" .. st, { (x1 + x2) / 2, (y1 + y2) / 2 }, text)
    end
    area(0, 0, w, w, "alg square tile", "$" .. X .. "^2$", 1)
    area(w, 0, w + d, w, "alg strip tile", "$" .. E.tex(h * E.var(x), o) .. "$", 2)
    area(0, w, w, w + d, "alg strip tile", "$" .. E.tex(h * E.var(x), o) .. "$", 2)
    area(w, w, w + d, w + d, "alg missing tile", T.small(C, "$" .. E.tex(h * h, o) .. "$"), 3)
    local function side(x1, y1, s, anchor, st) O:node("alg label, anchor=" .. anchor .. T.stage(C, st), { x1, y1 }, "$" .. s .. "$") end
    side(w / 2, -0.05, X, "north", 1) side(-0.05, w / 2, X, "east", 1)
    side(w + d / 2, -0.05, ht, "north", 2) side(-0.05, w + d / 2, ht, "east", 2)
    if T.flag(m.names, true) then
      O:node("alg text, anchor=north west" .. T.stage(C, 4), { 0, -0.55 }, "$" .. E.tex(E.var(x) ^ 2 + b / a * E.var(x), o) .. "=" .. (T.flag(C.m.blank) and T.gapmath("\\left(" .. X .. "+" .. ht .. "\\right)^2-" .. E.tex(h * h, o)) or "\\left(" .. X .. "+" .. ht .. "\\right)^2-" .. E.tex(h * h, o)) .. "$")
    end
  end

  ------------------------------------------------------------------------
  -- Diskriminante
  ------------------------------------------------------------------------
  T.steptext("algDiscriminantSteps", "x;form", function(m, C, args)
    local o = T.options(C)
    local a, b, c, x = T.quadratic(args[1], m.x, o)
    if not a then return nil, b end
    local function br(t) local s = E.tex(t, o) return (s:sub(1, 1) == "-" or #t.num:terms() > 1 or not t.den:const() or s:find("frac") or s:find("%a") and #s > 1) and "\\left(" .. s .. "\\right)" or s end
    local L, D = {}, nil
    if (m.form or "abc") == "pq" then
      local p, q = b / a, c / a
      D = p * p / E.new(4) - q
      L = { { s = "\\left(\\frac{p}{2}\\right)^2-q" }, { s = "\\left(" .. E.tex(p / E.new(2), o) .. "\\right)^2-" .. br(q), law = "insert" } }
    else
      D = b * b - E.new(4) * a * c
      L = { { s = "b^2-4ac" }, { s = br(b) .. "^2-4\\cdot " .. br(a) .. "\\cdot " .. br(c), law = "insert" } }
    end
    L[3] = { s = (E.tex(D, o)), law = nil }
    local out = T.chain(C, L, "D")
    if C.step and C.step < 3 then return out end
    local words = { [1] = T.say(C, "zwei Lösungen", "two solutions"), [0] = T.say(C, "genau eine Lösung", "exactly one solution"), [-1] = T.say(C, "keine reelle Lösung", "no real solution") }
    local function put(s) return (C.blanks.all or C.blanks.last) and "\\algGap{" .. s .. "}" or s end
    local P = E.symbols(D)
    if #P == 0 then
      local s = D:iszero() and 0 or E.value(D) > 0 and 1 or -1
      return out .. T.line("$D" .. (s == 0 and "=" or s > 0 and ">" or "<") .. "0$: " .. put(words[s]))
    end
    if #P > 1 then return out end
    local k, rows = P[1], {}
    local A = E.has(a, k) and a or nil
    for i, r in ipairs { { ">", 1 }, { "=", 0 }, { "<", -1 } } do
      local V, err = U().solve(E.text(D) .. r[1] .. "0", k, o)
      if not V or #V > 1 then return nil, err or "zu viele Parameter" end
      local set = V[1].set
      if A then                                                 -- nur solange die Gleichung quadratisch ist
        local Z = S().solve(A, k, o)
        for _, z in ipairs(Z and Z[1].solutions or {}) do local p = { t = z.t } set = F().intersect(set, { { b = p }, { a = p } }) end
      end
      if #set > 0 then rows[#rows + 1] = "$D" .. r[1] .. "0$&$" .. (C.blanks.all and T.gapmath(U().settex(set, E.tex(E.var(k), o), o)) or U().settex(set, E.tex(E.var(k), o), o)) .. "$&" .. put(words[r[2]]) end
    end
    return out .. "\\par\\noindent{\\renewcommand\\arraystretch{1.5}\\begin{tabular}{l|l|l}" .. table.concat(rows, "\\\\") .. "\\end{tabular}}\\par "
  end)

  ------------------------------------------------------------------------
  -- Satz von Vieta als Tabelle der Teilerpaare
  ------------------------------------------------------------------------
  T.steptext("algVieta", "x;all", function(m, C, args)
    local o = T.options(C)
    local a, b, c, x, t, equation = T.quadratic(args[1], m.x, o)
    if not a then return nil, b end
    local p, q = (b / a):rational(), (c / a):rational()
    if not p or not q or p.d ~= 1 or q.d ~= 1 then return nil, "für die Tabelle müssen p und q ganze Zahlen sein" end
    p, q = tonumber(tostring(p.n)), tonumber(tostring(q.n))
    local X = E.tex(E.var(x), o)
    local n = math.floor(abs(q) + 0.5)
    if n > 5000 then return nil, "q ist für die Tabelle zu groß" end
    p = math.floor(p + 0.5) q = math.floor(q + 0.5)
    local rows, found = {}, nil
    -- Zahlen u, v mit u v = q und u + v = p (Linearfaktoren x + u, x + v)
    local function row(u, v)
      local hit = u + v == p
      found = found or hit and { u, v } or nil
      local s = tostring(u + v)
      local function d(z) z = "$" .. z .. "$" return hit and "\\textbf{\\boldmath " .. z .. "}" or z end
      if C.blanks.all then s = T.gapmath(s) end
      rows[#rows + 1] = d(u) .. "&" .. d(v) .. "&" .. d(s) .. "&" .. (hit and (C.blanks.all and "\\algGap{$\\checkmark$}" or "$\\checkmark$") or "")
    end
    if q == 0 then row(0, p)
    else
      for u = 1, math.floor(math.sqrt(n)) do if n % u == 0 then
        local v = n // u
        if q > 0 then
          if p >= 0 or T.flag(m.all) then row(u, v) end
          if p < 0 or T.flag(m.all) then row(-u, -v) end
        else row(-u, v) if u ~= v then row(u, -v) end end
      end end
    end
    local head = "{\\renewcommand\\arraystretch{1.3}\\begin{tabular}{r|r|r|l}$u$&$v$&$u+v$&\\\\\\hline " .. table.concat(rows, "\\\\") .. "\\end{tabular}}"
    local mono = X .. "^2" .. (p ~= 0 and signed(E.new(p) * E.var(x), o) or "") .. (q ~= 0 and signed(E.new(q), o) or "")
    local text = T.say(C, "Gesucht: ", "Wanted: ") .. "$u\\cdot v=" .. q .. "$" .. T.say(C, " und ", " and ") .. "$u+v=" .. p .. "$"
    local function fac(u) return u == 0 and X or "(" .. X .. (u > 0 and "+" or "") .. u .. ")" end
    local result
    if found then
      result = (found[1] == found[2] and fac(found[1]) .. "^2" or fac(found[1]) .. fac(found[2]))
      result = "$" .. mono .. "=" .. ((C.blanks.all or C.blanks.last) and T.gapmath(result) or result) .. "$"
      if equation then
        local z1, z2 = min(-found[1], -found[2]), max(-found[1], -found[2])
        local z = z1 == z2 and X .. "=" .. z1 or X .. "=" .. z1 .. "\\;\\lor\\;" .. X .. "=" .. z2
        result = result .. T.say(C, ", also ", ", so ") .. "$" .. ((C.blanks.all or C.blanks.last) and T.gapmath(z) or z) .. "$"
      end
    else result = T.say(C, "Kein Paar passt: Die Nullstellen sind nicht ganzzahlig.", "No pair fits: the zeros are not integers.") end
    return T.line(text) .. "\\par\\smallskip\\noindent " .. head .. "\\par\\smallskip\\noindent " .. result .. "\\par "
  end)

  ------------------------------------------------------------------------
  -- Vorzeichentabelle der Faktoren
  ------------------------------------------------------------------------
  T.known.algSignTable = { "x;width;height;blank;result" }
  function T.cmd.algSignTable(q, m, C, args)
    local o = { lang = C.lang, logic = true }
    local src = args[1]
    local x = T.variable(src, m.x)
    o.main = x
    local sides, rels = U().relations(src)
    local t, err = E.parse(sides[1], o)
    if t and sides[2] then local r r, err = E.parse(sides[2], o) t = r and t - r end
    if not t then T.warn("\\algSignTable: " .. tostring(err)) return end
    if #E.symbols(t) ~= 1 then T.warn("\\algSignTable: nur mit einer Variablen") return end
    -- Faktoren von Zaehler und Nenner
    local facs, whole = {}, E.tex(t, o)
    local num, den = W.factored(E.new(t.num)), W.factored(E.new(t.den))
    for k, tt in ipairs { E.new(t.num), E.new(t.den) } do
      if E.has(tt, x) then
        local L, e2 = W.factor(E.text(tt), o)
        if not L then T.warn("\\algSignTable: " .. tostring(e2)) return end
        local list = L.factors or {}
        for _, f in ipairs(list) do
          local u = f.t or f[1] or f
          if E.is(u) and E.has(u, x) then facs[#facs + 1] = { t = u, m = f.m or f[2] or 1, den = k == 2 } end
        end
        if #list == 0 then facs[#facs + 1] = { t = tt, m = 1, den = k == 2 } end
      end
    end
    local P = {}
    for _, f in ipairs(facs) do
      local L = S().solve(f.t, x, o)
      for _, z in ipairs(L and L[1].solutions or {}) do P[#P + 1] = { t = z.t, x = z.x or E.value(z.t), den = f.den } end
    end
    table.sort(P, function(u, v) return u.x < v.x end)
    local Z = {}
    for _, p in ipairs(P) do if #Z > 0 and abs(Z[#Z].x - p.x) < 1e-9 then Z[#Z].den = Z[#Z].den or p.den else Z[#Z + 1] = p end end
    local function at(u, v) local y = E.value(u, { [x] = v }) return y > 1e-9 and "+" or y < -1e-9 and "-" or "0" end
    local function mid(i)
      local a, b = Z[i] and Z[i].x, Z[i + 1] and Z[i + 1].x
      return a and b and (a + b) / 2 or a and a + 1 or b and b - 1 or 0
    end
    local rows = {}
    for _, f in ipairs(facs) do rows[#rows + 1] = { tex = (#facs > 1 and f.m > 1) and "(" .. E.tex(f.t, o) .. ")^{" .. f.m .. "}" or E.tex(f.t, o), f = function(v) local y = E.value(f.t, { [x] = v }) return f.m % 2 == 0 and y * y or y end } end
    local lead = E.factortex(t, o)
    if #rows == 0 then T.warn("\\algSignTable: der Term hat keine Nullstellen") end
    rows[#rows + 1] = { tex = lead, total = true }
    local O = C.o
    local colw, rowh = T.num(m.width, 1.5), T.num(m.height, 0.6)
    local first = 1.2
    for _, r in ipairs(rows) do first = max(first, T.textwidth(r.tex)) end
    local w = colw * (#Z + 1)
    local function X_(i) return first + colw * i end
    local st = T.stage(C, 1)
    O:node("alg text" .. st, { first / 2, 0 }, "$" .. E.tex(E.var(x), o) .. "$")
    for i, z in ipairs(Z) do O:node("alg text, fill=white" .. st, { X_(i), 0 }, "$" .. (T.pointtex(C, z)) .. "$") end
    O:line("alg axis" .. st, { 0, -rowh / 2 }, { first + w, -rowh / 2 })
    O:line("alg axis" .. st, { first, rowh / 2 }, { first, -rowh * (#rows + 0.5) })
    for i, z in ipairs(Z) do O:line("alg guide" .. st, { X_(i), -rowh / 2 }, { X_(i), -rowh * (#rows + 0.5) }) end
    for k, r in ipairs(rows) do
      local y, s = -rowh * k, T.stage(C, k + 1)
      if r.total then O:line("alg axis" .. s, { 0, y + rowh / 2 }, { first + w, y + rowh / 2 }) end
      O:node("alg text" .. s, { first / 2, y }, "$" .. r.tex .. "$")
      local function sgn(v, z)
        local y_
        if r.total then
          if z and z.den then return nil end
          if z then y_ = 0 else y_ = E.value(t, { [x] = v }) end
        else y_ = r.f(v) end
        return abs(y_) < 1e-9 and "0" or y_ > 0 and "+" or "-"
      end
      for i = 0, #Z do O:node("alg text" .. s, { X_(i + 0.5), y }, T.small(C, "$" .. sgn(mid(i)) .. "$")) end
      for i, z in ipairs(Z) do
        local g = sgn(z.x, z)
        if g == "0" then O:node("alg text, fill=white" .. s, { X_(i), y }, T.small(C, "$0$"))
        elseif not g then O:line("alg axis, double, double distance=1.2pt" .. s, { X_(i), y + rowh / 2 }, { X_(i), y - rowh / 2 }) end
      end
    end
    if #rels > 0 and T.flag(m.result, true) then
      local L = U().solve(src, x, o)
      if L then O:node("alg text, anchor=north west" .. T.stage(C, #rows + 2), { 0, -rowh * (#rows + 0.7) }, "$\\mathbb{L}=" .. (T.flag(C.m.blank) and T.gapmath(F().settex(L[1].set, o)) or F().settex(L[1].set, o)) .. "$") end
    end
  end
end
