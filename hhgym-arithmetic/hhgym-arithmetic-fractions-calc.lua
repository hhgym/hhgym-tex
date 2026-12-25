-- hhgym-arithmetic-fractions-calc.lua -- mit Bruechen rechnen: Rechenweg und Bilder
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Wird von hhgym-arithmetic-fractions.lua geladen und nutzt T.fractions.
return function(T)
local K, D, N, R, warn, F = T.K, T.D, T.N, T.R, T.warn, T.fractions
local max, min, floor, ceil, abs = math.max, math.min, math.floor, math.ceil, math.abs
local trim, gcd = K.trim, F.gcd
local LIMIT = 10 ^ 12                                  -- groesser wird keine Zahl
local function m(s) return "$" .. s .. "$" end
local function lcm(a, b) return a // gcd(a, b) * b end

------------------------------------------------------------------------
-- Term lesen: Summe von Produkten.  { {sign=1, {op="*", f=..}, {op=":", f=..}}, ... }
-- eine Klammer mit Rechnung steht als {op=, g=<Term>} an der Stelle eines Bruchs
------------------------------------------------------------------------
local parse
function parse(s)
  s = (s or ""):gsub("\\cdot%s*", "*"):gsub("\\times%s*", "*"):gsub("\\div%s*", ":")
  s = s:gsub("·", "*"):gsub("×", "*"):gsub("÷", ":"):gsub("−", "-")
  s = s:gsub("\\left%s*%(", "("):gsub("\\right%s*%)", ")")
  local L, sign, op, buf, ok = {}, 1, nil, "", true
  local depth, inner, group = 0, "", nil
  local function flush()
    if not group and trim(buf) == "" then return false end
    if group and trim(buf) ~= "" then ok = false end
    local f = not group and F.read(trim(buf)) or nil
    if not op then L[#L + 1] = { sign = sign } end
    table.insert(L[#L], { op = op or "*", f = f, g = group })
    buf, group = "", nil
    return true
  end
  for c in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
    if c == "(" then
      if depth > 0 then inner = inner .. c elseif trim(buf) ~= "" or group then ok = false end
      depth = depth + 1
    elseif c == ")" then
      depth = depth - 1
      if depth > 0 then inner = inner .. c
      elseif depth < 0 then ok = false break
      else
        if inner:find("[%+%-%*:%(]") then group = parse(inner) if not group then return nil end else buf = inner end
        inner = ""
      end
    elseif depth > 0 then inner = inner .. c
    elseif c:find("^[%+%-%*:]$") then
      if flush() then
        if c == "+" or c == "-" then op, sign = nil, c == "-" and -1 or 1 else op = c end
      elseif c == "-" and #L == 0 and sign == 1 then sign = -1
      else ok = false end
    else buf = buf .. c end
  end
  if depth ~= 0 or not flush() then ok = false end
  if not ok or #L == 0 then warn("Rechnung '" .. s .. "' nicht lesbar") return nil end
  return L
end

------------------------------------------------------------------------
-- Rechenweg: Liste von Formeln, dazu das Ergebnis n/d.
-- o = {lang=, frac=, steps=, factors=, cancel=, product=, mixed=, gap=, gaps=, seed=}
------------------------------------------------------------------------
local function leaf(f, o)                             -- Zahl, wie sie geschrieben wurde
  local FR = o.frac or "\\frac"
  if f.kind == "mixed" then
    local z = f.n // f.d
    return (z > 0 and z or "") .. (f.n % f.d > 0 and FR .. "{" .. f.n % f.d .. "}{" .. f.d .. "}" or "")
  end
  if f.kind == "decimal" or f.kind == "percent" then return N.tex(f.z, { lang = o.lang, format = f.kind == "percent" and "percent" or nil }) end
  return f.d == 1 and tostring(f.n) or FR .. "{" .. f.n .. "}{" .. f.d .. "}"
end
local function flat(L, o)
  local S, FR = {}, o.frac or "\\frac"
  local dot, colon = "\\cdot ", o.lang == "de" and "\\mathbin{:}" or "\\div "
  -- Zahlen spaeterer Schritte tragen Marken, damit daraus Luecken werden koennen
  local function b(x) return "\1" .. x .. "\2" end
  local function plain(x) return tostring(x) end
  local function fr(n, d, w)
    w = w or plain
    return d == 1 and w(n) or FR .. "{" .. w(n) .. "}{" .. w(d) .. "}"
  end
  local function push(s) if S[#S] and S[#S]:gsub("[\1\2]", "") == s:gsub("[\1\2]", "") then return end S[#S + 1] = s end
  local function sum(X, show)
    local t = {}
    for i, x in ipairs(X) do t[i] = (x.sign < 0 and "-" or i > 1 and "+" or "") .. show(x) end
    return table.concat(t)
  end
  local function prod(t, show)
    local u = {}
    for i, x in ipairs(t) do u[i] = (i > 1 and (x.op == ":" and colon or dot) or "") .. show(x.f) end
    return table.concat(u)
  end
  local conv, mixed, small = false, o.mixed, true
  for _, t in ipairs(L) do
    for i, x in ipairs(t) do
      local k = x.f.kind
      if k == "mixed" or k == "decimal" or k == "percent" then conv = true end
      if k == "mixed" and mixed == nil then mixed = true end
      if x.op == ":" and x.f.n == 0 then warn("Durch null kann man nicht teilen") return nil end
    end
  end
  push(sum(L, function(t) return prod(t, function(f) return leaf(f, o) end) end))
  if conv then push(sum(L, function(t) return prod(t, function(f) return fr(f.n, f.d, b) end) end)) end

  local n, d
  -- Produkt ausrechnen; mit show werden die Schritte notiert
  local function product(t, show)
    local A, B = {}, {}
    local flip = false
    for i, x in ipairs(t) do
      if x.op == ":" then flip = true A[i], B[i] = x.f.d, x.f.n else A[i], B[i] = x.f.n, x.f.d end
    end
    local sg = t.sign < 0 and "-" or ""
    if show and flip then
      local u = {}
      for i = 1, #A do u[i] = fr(A[i], B[i], b) end
      push(sg .. table.concat(u, dot))
    end
    local a, c = { table.unpack(A) }, { table.unpack(B) }
    for i = 1, #a do for j = 1, #c do
      local g = gcd(a[i], c[j])
      if g > 1 then a[i], c[j] = a[i] // g, c[j] // g end
    end end
    local function line(X, x, cancel, pos)
      local u = {}
      for i = 1, #X do
        if X[i] ~= 1 or #X == 1 then
          u[#u + 1] = cancel and x[i] ~= X[i] and "\\arithcancel" .. pos .. "{" .. X[i] .. "}{" .. x[i] .. "}" or b(X[i])
        end
      end
      return #u > 0 and table.concat(u, dot) or b(1)
    end
    local function mul(X) local p = 1 for _, x in ipairs(X) do if p * 1.0 * x > LIMIT then small = false return 1 end p = p * x end return p end
    local p, q = mul(A), mul(B)
    local p1, q1 = mul(a), mul(c)
    if show and #A > 1 then
      if o.cancel then push(sg .. FR .. "{" .. line(A, a, true, "up") .. "}{" .. line(B, c, true, "down") .. "}")
      else
        local top, bot = line(A, a), line(B, c)
        push(sg .. (q == 1 and top or FR .. "{" .. top .. "}{" .. bot .. "}"))
        push(sg .. fr(p, q, b))
      end
    end
    return t.sign * p1, q1
  end
  if #L == 1 then
    n, d = product(L[1], true)
  else
    local X, many = {}, false
    for i, t in ipairs(L) do
      if #t > 1 then
        many = true
        local a, c = product(t, false)
        X[i] = { sign = t.sign, n = math.abs(a), d = c }
      else X[i] = { sign = t.sign, n = t[1].f.n, d = t[1].f.d } end
    end
    if many then push(sum(X, function(x) return fr(x.n, x.d, b) end)) end
    local l, same = X[1].d, true
    for i = 2, #X do
      if X[i].d ~= X[1].d then same = false end
      l = o.product and l * X[i].d or lcm(l, X[i].d)
      if l > LIMIT / 1000 or l < 1 then small = false l = 1 end
    end
    if same then l = X[1].d end
    if not same then
      if o.factors then
        push(sum(X, function(x)
          local k = l // x.d
          if k == 1 then return fr(x.n, x.d, b) end
          return FR .. "{" .. x.n .. dot .. b(k) .. "}{" .. x.d .. dot .. b(k) .. "}" end))
      end
      push(sum(X, function(x) return FR .. "{" .. b(x.n * (l // x.d)) .. "}{" .. b(l) .. "}" end))
    end
    n = 0
    for _, x in ipairs(X) do n = n + x.sign * x.n * (l // x.d) end
    d = l
    if l > 1 then
      push(FR .. "{" .. sum(X, function(x) return b(x.n * (l // x.d)) end) .. "}{" .. b(l) .. "}")
      push((n < 0 and "-" or "") .. fr(math.abs(n), l, b))
    end
    local g = gcd(math.abs(n), d)
    n, d = n // g, d // g
  end
  if not small then warn("Die Zahlen dieser Rechnung sind zu gross") return nil end
  local g = gcd(math.abs(n), d)
  if g > 1 then n, d = n // g, d // g end
  local a, sg = math.abs(n), n < 0 and "-" or ""
  push(sg .. fr(a, d, b))
  local last = sg .. fr(a, d, b)
  if mixed and d > 1 and a > d then last = sg .. b(a // d) .. FR .. "{" .. b(a % d) .. "}{" .. b(d) .. "}" push(last) end
  return S, n, d, last
end
-- Klammern von innen nach aussen: alle innersten Klammern werden gleichzeitig ausgerechnet
local function chain(L, o)
  local S, n, d, last
  local T0, mixed = {}, o.mixed
  local function nested(X) for _, t in ipairs(X) do for _, x in ipairs(t) do if x.g then return true end end end end
  local function look(X) for _, t in ipairs(X) do for _, x in ipairs(t) do
    if x.g then look(x.g) elseif x.f.kind == "mixed" and mixed == nil then mixed = true end end end end
  local function show(X, at)
    local s = {}
    for i, t in ipairs(X) do
      s[#s + 1] = t.sign < 0 and "-" or i > 1 and "+" or ""
      for k, x in ipairs(t) do
        if k > 1 then s[#s + 1] = x.op == ":" and (o.lang == "de" and "\\mathbin{:}" or "\\div ") or "\\cdot " end
        if x.g then
          local c = x.steps and x.steps[min(at, #x.steps)] or show(x.g, at)
          local bare = c:gsub("[\1\2]", "")            -- ein einzelner Bruch braucht keine Klammer
          s[#s + 1] = (bare:find("^\\d?frac%b{}%b{}$") or bare:find("^%d+$")) and c or "\\left(" .. c .. "\\right)"
        else s[#s + 1] = leaf(x.f, o) end
      end
    end
    return table.concat(s)
  end
  local function add(x) if not T0[#T0] or T0[#T0]:gsub("[\1\2]", "") ~= x:gsub("[\1\2]", "") then T0[#T0 + 1] = x end end
  look(L)
  local fine = true
  while nested(L) do
    add(show(L, 1))
    local long = 1
    local function work(X)                             -- innerste Klammern rechnen
      for _, t in ipairs(X) do for _, x in ipairs(t) do
        if x.g then
          if nested(x.g) then work(x.g)
          else
            local s, a, c = flat(x.g, setmetatable({ mixed = false }, { __index = o }))
            if not s then fine = false return end
            x.steps, x.n, x.d = s, a, c
            long = max(long, #s)
          end
        end
      end end
    end
    work(L)
    if not fine then return nil end
    for i = 2, long - 1 do add(show(L, i)) end
    local function put(X)                              -- Ergebnis einsetzen, Minuszeichen vor das Produkt
      for _, t in ipairs(X) do for _, x in ipairs(t) do
        if x.steps then
          if x.n < 0 then t.sign = -t.sign end
          x.f, x.g, x.steps = { n = abs(x.n), d = x.d, kind = "fraction" }, nil, nil
        elseif x.g then put(x.g) end
      end end
    end
    put(L)
  end
  S, n, d, last = flat(L, setmetatable({ mixed = mixed }, { __index = o }))
  if not S then return nil end
  for _, x in ipairs(S) do add(x) end
  S = T0
  if not o.steps then S = { S[1], last } end
  -- Luecken
  if o.gaps then
    local c = 0
    for i = 2, #S do for _ in S[i]:gmatch("\1") do c = c + 1 end end
    local G, i = T.pickgaps(o.gaps, o.seed, c) or {}, 0
    for k = 2, #S do
      S[k] = S[k]:gsub("\1(.-)\2", function(x) i = i + 1 return G[i] and "\\text{\\arithgap{$" .. x .. "$}}" or x end)
    end
  end
  for k = 1, #S do S[k] = S[k]:gsub("[\1\2]", "") end
  if o.gap and not o.gaps and #S > 1 then S[#S] = "\\text{\\arithgap{$" .. S[#S] .. "$}}" end
  return S, n, d
end
F.parse, F.chain = parse, chain

T.textknown.arithFractionCalculate = D.set("steps;layout;factors;cancel;denominator;mixed;gap;gaps;seed;step;highlight")
T.texts.arithFractionCalculate = function(a, mm, _, lang)
  local L = parse(a[1])
  if not L then return "?" end
  local lines = mm.layout == "lines"
  if mm.layout and not lines and mm.layout ~= "line" then warn("layout: erwartet wird line oder lines") end
  if mm.denominator and mm.denominator ~= "lcm" and mm.denominator ~= "product" then warn("denominator: erwartet wird lcm oder product") end
  local mixed
  if mm.mixed ~= nil then mixed = K.bool(mm.mixed, true) end
  local S = chain(L, { lang = lang, frac = lines and "\\dfrac" or "\\frac", steps = K.bool(mm.steps, true),
    factors = K.bool(mm.factors, false), cancel = K.bool(mm.cancel, not mm.gaps), product = mm.denominator == "product",
    mixed = mixed, gap = K.bool(mm.gap, false), gaps = mm.gaps, seed = mm.seed })
  if not S then return "?" end
  local upto = mm.step and floor(R.num(mm.step, #S)) or #S
  local s = { S[1] .. (lines and "&" or "") }
  for i = 2, #S do
    local t = "{}=" .. S[i]
    if i == upto and K.bool(mm.highlight, false) then t = "\\arithCurrent{" .. t .. "}" end
    if i > upto then t = "\\phantom{" .. t .. "}" end
    s[#s + 1] = (lines and i > 2 and "\\\\[1ex]&" or "") .. t
  end
  local r = table.concat(s)
  if lines then r = "\\begin{aligned}[t]" .. r .. "\\end{aligned}" end
  return (#S > 1 and "\\arithStepCount{" .. #S .. "}" or "") .. "\\ensuremath{" .. r .. "}"
end

------------------------------------------------------------------------
-- Bilder
------------------------------------------------------------------------
local function under(C, x, y, s, w)
  C.o:node("arith fraction text, anchor=north", { x, y - 0.12 }, s)
  C.o:track(x - w / 2, y - 1) C.o:track(x + w / 2, y - 1)
end
-- genau zwei Brueche mit einem der Rechenzeichen ops
local function two(s, cmd, ops, default)
  local L = parse(s)
  local f, g, op
  if L then
    if #L == 2 and #L[1] == 1 and #L[2] == 1 and L[1].sign > 0 then f, g, op = L[1][1].f, L[2][1].f, L[2].sign < 0 and "-" or "+"
    elseif #L == 1 and #L[1] == 2 and L[1].sign > 0 then f, g, op = L[1][1].f, L[1][2].f, L[1][2].op end
  end
  if not f or not ops:find(op, 1, true) then
    warn(cmd .. ": erwartet wird eine Rechnung mit zwei Bruechen wie " .. default)
    return two(default, cmd, ops, default)
  end
  return f, g, L
end
local function ftex(f) return f.d == 1 and tostring(f.n) or F.tex(f.n, f.d, f.kind == "mixed") end
local function statement(C, mm, L, x, y, hide, opts)
  if not K.bool(mm.statement, false) then return end
  C.o:stage(4)
  local o = { lang = C.lang, frac = "\\dfrac", steps = not hide, cancel = false, gap = hide }
  for k, v in pairs(opts or {}) do o[k] = v end
  local S = chain(L, o)
  if S then
    local s = table.concat(S, "=")
    under(C, x, y, m(s), 0.3 + 0.75 * select(2, s:gsub("[=%+%-]", "")) + 0.35 * select(2, s:gsub("dfrac", "")))
  end
end

local function addsub(C, mm, a, minus)
  local o = C.o
  local cmd = minus and "arithFractionSubtract" or "arithFractionAdd"
  local f, g, L = two(a[1], cmd, minus and "-" or "+", minus and "3/4-1/3" or "1/2+1/3")
  local l = lcm(f.d, g.d)
  if l > 200 then warn(cmd .. ": hoechstens 200 Teile") return addsub(C, mm, { minus and "3/4-1/3" or "1/2+1/3" }, minus) end
  local A, B = f.n * (l // f.d), g.n * (l // g.d)
  if minus and A < B then
    warn(cmd .. ": das Ergebnis ist negativ, gezeichnet wird die vertauschte Rechnung")
    f, g, A, B = g, f, B, A
    L = { { sign = 1, { op = "*", f = f } }, { sign = -1, { op = "*", f = g } } }
  end
  local blank = K.bool(mm.blank, false)
  local hide = blank or K.bool(mm.gap, false)
  local s = F.shape(mm, l, "rectangle", 1)
  if s.kind == "set" or s.kind == "polygon" then warn(cmd .. ": shape=rectangle, circle oder bar") s = F.shape({ size = mm.size, height = mm.height }, l, "rectangle", 1) end
  local sign = minus and "-" or "+"
  local one, second = "arith fraction part", "arith fraction part 2"
  local R0 = minus and A or A + B
  -- Ergebnisfigur: erst der eine Teil, dann der andere (oder das Weggenommene)
  local function result(i)
    local st
    if minus then st = i <= A - B and one or i <= A and "arith fraction removed" or nil
    else st = i <= A and one or i <= A + B and second or nil end
    if st and blank then return C.sol and (st == "arith fraction removed" and st or "arith fraction part solution") or nil end
    return st
  end
  local value = minus and A - B or A + B
  local vt = m(F.tex(value, l))
  if hide then vt = "\\arithgap{" .. vt .. "}" end
  -- mehrere Ganze mit fill(i) ueber alle Teile
  local function many(q, d, n, x, y, fill)
    local w, h = F.size(q, d)
    local c = max(1, ceil(n / (d * (q.sub or 1))))
    if c > 8 then warn(cmd .. ": gezeichnet werden hoechstens 8 Ganze") c = 8 end
    for j = 0, c - 1 do F.draw(C, q, d, x + j * (w + 0.2), y, function(i) return fill(i + j * d * (q.sub or 1)) end) end
    return c * (w + 0.2) - 0.2, h
  end
  local function first(k, st) return function(i) return i <= k and st or nil end end
  local function own(x, k)                               -- Figur mit eigener Teilung, k = Verfeinerung
    local q = F.shape({ shape = s.kind, size = mm.size, height = mm.height, start = mm.start }, x.d, "rectangle", k)
    return q
  end
  if s.kind == "bar" then
    local x, y = 2.3, 0
    local wide = 0
    local function row(q, d, n, fill, t, st)
      o:stage(st)
      local w, h = many(q, d, n, x, y, fill)
      o:node("arith fraction text, anchor=east", { x - 0.15, y - h / 2 }, t)
      o:track(0, y + 0.15) o:track(0, y - h - 0.2)
      y = y - h - 0.45
      wide = max(wide, w)
    end
    local function both(e, n) return ftex(e) .. (e.d ~= l and "=" .. F.tex(n, l) or "") end
    row(own(f, l // f.d), f.d, A, first(A, one), m(both(f, A)), 1)
    row(own(g, l // g.d), g.d, B, first(B, second), m("{}" .. sign .. both(g, B)), 1)
    local q = own({ d = l }, 1)
    row(q, l, R0, result, m("{}=") .. vt, 3)
    statement(C, mm, L, (x + wide) / 2, y + 0.25, hide)
    return
  end
  -- Kreise und Rechtecke: oben die Brueche, unten mit gemeinsamer Teilung
  local y, right = 0, 0
  local function symbol(x, h, t) o:node("arith fraction relation", { x, y - h / 2 }, m(t)) end
  local function pair(q1, d1, n1, f1, t1, q2, d2, n2, f2, t2)
    local w1, h1 = many(q1, d1, n1, 0, y, f1)
    under(C, w1 / 2, y - h1, m(t1), 0.8)
    symbol(w1 + 0.4, h1, sign)
    local x2 = w1 + 0.8
    local w2 = many(q2, d2, n2, x2, y, f2)
    under(C, x2 + w2 / 2, y - h1, m(t2), 0.8)
    right = max(right, x2 + w2)
    return x2 + w2, h1
  end
  local p1, p2 = own(f), own(g)
  if s.kind == "rectangle" then
    p1.cols, p1.rows, p1.order = f.d, 1, "columns"
    p2.cols, p2.rows, p2.order = g.d, 1, "columns"
    if l == f.d * g.d then p2.cols, p2.rows, p2.order = 1, g.d, "rows" end
  end
  local r1, r2 = own(f, l // f.d), own(g, l // g.d)
  local rs = own({ d = l }, 1)
  if s.kind == "rectangle" then
    -- gemeinsames Raster fuer alle drei Figuren
    r1.cols, r1.rows, r1.order = f.d, l // f.d, "columns"
    r2.cols, r2.rows, r2.order = f.d, l // f.d, l == f.d * g.d and "rows" or "columns"
    rs.cols, rs.rows, rs.order = f.d, l // f.d, "columns"
  end
  o:stage(1)
  if f.d ~= g.d then
    local _, h = pair(p1, f.d, f.n, first(f.n, one), ftex(f), p2, g.d, g.n, first(g.n, second), ftex(g))
    y = y - h - 1.25
    o:stage(2)
  end
  local x, h = pair(r1, f.d, A, first(A, one), F.tex(A, l), r2, g.d, B, first(B, second), F.tex(B, l))
  o:stage(3)
  symbol(x + 0.4, h, "=")
  local w = many(rs, l, R0, x + 0.8, y, result)
  under(C, x + 0.8 + w / 2, y - h, vt, 0.8)
  right = max(right, x + 0.8 + w)
  statement(C, mm, L, right / 2, y - h - 1, hide)
end
local addopts = "shape;size;height;start;blank;gap;statement"
T.known.arithFractionAdd, T.known.arithFractionSubtract = addopts, addopts
T.cmd.arithFractionAdd = function(_, mm, C, a) addsub(C, mm, a, false) end
T.cmd.arithFractionSubtract = function(_, mm, C, a) addsub(C, mm, a, true) end

-- Anteil vom Anteil: g liegt in Spalten, f davon in Zeilen
local function area(C, mm, f, g, L, word, opts, vt)
  local o = C.o
  local U, V = max(1, ceil(g.n / g.d)), max(1, ceil(f.n / f.d))
  local w = R.num(mm.size, 2.4)
  local h = R.num(mm.height, w)
  local blank = K.bool(mm.blank, false)
  local hide = blank or K.bool(mm.gap, false)
  local function figure(x0, rows, second)
    local vu = second and V or 1
    local gw = g.n / g.d * w
    if g.n > 0 then o:rect("arith fraction base", x0, -vu * h, x0 + gw, 0) end
    if second and (not blank or C.sol) and g.n * f.n > 0 then
      o:rect(blank and "arith fraction part solution" or "arith fraction part", x0, -f.n / f.d * h, x0 + gw, 0)
    end
    for i = 1, U * g.d - 1 do o:line("arith fraction line", { x0 + i * w / g.d, 0 }, { x0 + i * w / g.d, -vu * h }) end
    if second then for i = 1, V * f.d - 1 do o:line("arith fraction line", { x0, -i * h / f.d }, { x0 + U * w, -i * h / f.d }) end end
    for i = 0, U - 1 do for j = 0, vu - 1 do o:rect("arith fraction outline", x0 + i * w, -(j + 1) * h, x0 + (i + 1) * w, -j * h) end end
    o:track(x0, 0) o:track(x0 + U * w, -vu * h)
  end
  o:stage(1)
  figure(0, 1, false)
  under(C, U * w / 2, -h, m(ftex(g)), 0.8)
  o:stage(2)
  local tw = T.width(word[2]) + 1.1
  local x = U * w + tw + 0.4
  o:line("arith exchange", { U * w + 0.2, -h / 2 }, { x - 0.2, -h / 2 })
  o:node("arith fraction note, anchor=south", { U * w + 0.2 + tw / 2, -h / 2 + 0.05 }, word[1])
  figure(x, f.d, true)
  o:stage(3)
  under(C, x + U * w / 2, -V * h, hide and "\\arithgap{" .. m(vt) .. "}" or m(vt), 0.8)
  statement(C, mm, L, (x + U * w) / 2, -V * h - 1, hide, opts)
end
local function toomany(cmd, f, g)
  if f.d * g.d > 400 or f.n > 6 * f.d or g.n > 6 * g.d then warn(cmd .. ": das Bild haette zu viele Teile") return true end
end
T.known.arithFractionMultiply = "size;height;blank;gap;statement"
T.cmd.arithFractionMultiply = function(_, mm, C, a)
  local f, g, L = two(a[1], "arithFractionMultiply", "*", "2/3*4/5")
  if toomany("arithFractionMultiply", f, g) then f, g, L = two("2/3*4/5", "", "*", "2/3*4/5") end
  local of = C.lang == "de" and " davon" or " of it"
  local times = C.lang == "de" and "-mal" or " times"
  local t = f.d == 1 and m(f.n) .. times or m("\\frac{" .. f.n .. "}{" .. f.d .. "}") .. of
  area(C, mm, f, g, L, { t, f.d == 1 and times or of }, nil, F.tex(f.n * g.n, f.d * g.d))
end

T.known.arithFractionDivide = "method;size;height;blank;gap;statement"
T.cmd.arithFractionDivide = function(_, mm, C, a)
  local o = C.o
  local f, g, L = two(a[1], "arithFractionDivide", ":", "3/4:1/8")
  if g.n == 0 then warn("Durch null kann man nicht teilen") f, g, L = two("3/4:1/8", "", ":", "3/4:1/8") end
  local method = type(mm.method) == "string" and mm.method or (g.d == 1 and f.d > 1 and "share" or "measure")
  if method ~= "share" and method ~= "measure" then warn("method: erwartet wird measure oder share") method = "measure" end
  if method == "share" and g.d ~= 1 then warn("method=share: der Divisor muss eine natuerliche Zahl sein") method = "measure" end
  if method == "share" then
    local part = { n = 1, d = g.n, kind = "fraction" }
    if toomany("arithFractionDivide", part, f) then return end
    local t = C.lang == "de" and " gleiche Teile" or " equal parts"
    area(C, mm, part, f, L, { m(g.n) .. t, t }, nil, F.tex(f.n, f.d * g.n))
    return
  end
  local l = lcm(f.d, g.d)
  local A, B = f.n * (l // f.d), g.n * (l // g.d)
  local full, rest = A // B, A % B
  if full > 40 or f.n > 8 * f.d or l > 200 then warn("arithFractionDivide: das Bild haette zu viele Teile") return end
  local w, h = R.num(mm.size, 6), R.num(mm.height, 0.6)
  local c = w / l                                        -- Breite eines gemeinsamen Teils
  local U = max(1, ceil(f.n / f.d))
  local blank = K.bool(mm.blank, false)
  local hide = blank or K.bool(mm.gap, false)
  o:stage(1)
  o:rect("arith fraction part", 0, -h, A * c, 0)
  for i = 1, U * l - 1 do
    local main = i % (l // f.d) == 0
    o:line(main and "arith fraction line" or "arith fraction subline", { i * c, 0 }, { i * c, -h })
  end
  for i = 0, U - 1 do o:rect("arith fraction outline", i * w, -h, (i + 1) * w, 0) end
  o:node("arith fraction text, anchor=east", { -0.15, -h / 2 }, m(ftex(f)))
  o:track(-0.9, 0.15)
  o:stage(2)
  local y = -h - 0.35
  local n = full + (rest > 0 and 1 or 0)
  o:node("arith fraction text, anchor=east", { -0.15, y - h / 2 }, m(ftex(g)))
  o:track(-0.9, y - h - 0.2)
  if not blank or C.sol then
    local col = blank and "arith fraction part solution" or "arith fraction part 2"
    for i = 1, n do
      local x1, x2 = (i - 1) * B * c, i * B * c
      if i > full then
        o:rect(col, x1, y - h, A * c, y)
        o:rect("arith fraction group", x1, y - h, x2, y)
        o:rect("arith fraction outline", x1, y - h, A * c, y)
        local r = gcd(rest, B)
        if rest * c > 0.25 then o:node("arith fraction label", { (x1 + A * c) / 2, y - h / 2 }, "$\\frac{" .. rest // r .. "}{" .. B // r .. "}$") end
      else
        o:rect(col .. ", arith fraction outline", x1, y - h, x2, y)
        if B * c > 0.25 then o:node("arith fraction label", { (x1 + x2) / 2, y - h / 2 }, m(i)) end
      end
      o:track(x2, y - h)
    end
    o:line("arith fraction guide", { A * c, 0.1 }, { A * c, y - h - 0.1 })
  else
    o:rect("arith fraction outline", 0, y - h, B * c, y)
  end
  statement(C, mm, L, max(U * w, n * B * c) / 2, y - h - 0.05, hide, { mixed = rest > 0 and full > 0 })
end
end
