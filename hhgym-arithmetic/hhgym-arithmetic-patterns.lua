-- hhgym-arithmetic-patterns.lua -- figurierte Zahlen, Summe nach Gauss, wachsende Muster, Folgen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
local K, D, N, Q, R, warn = T.K, T.D, T.N, T.Q, T.R, T.warn
local max, min, floor = math.max, math.min, math.floor
local fmt = K.fmt
local function m(s) return "$" .. s .. "$" end
local function qtex(q, F) return N.tex(N.fromq(q, "fraction"), { lang = F.lang, group = F.group, format = "auto" }) end
local function int(v, default, lo, hi) return max(lo, min(hi, floor(R.num(v, default)))) end
local function circle(o, style, x, y, r)
  o:emit(("\\path[%s] (%s,%s) circle[radius=%s];"):format(style, fmt(x), fmt(y), fmt(r)))
  o:track(x - r, y - r) o:track(x + r, y + r)
end

------------------------------------------------------------------------
-- Term einer Folge
------------------------------------------------------------------------
-- A = Brueche a_first, a_first+1, ...; Ergebnis {kind=linear|quadratic|geometric, f=, tex=} oder nil
local function poly(c, F)                  -- c[1]*n^2 + c[2]*n + c[3] ueber gemeinsamem Nenner
  local d = 1
  for i = 1, 3 do d = d // Q.gcd(d, c[i].d) * c[i].d end
  local s = ""
  for i = 1, 3 do
    local k = (c[i] * d).n
    if k ~= 0 then
      local v = i == 1 and "n^2" or i == 2 and "n" or ""
      local b = math.abs(k)
      s = s .. (k < 0 and "-" or s ~= "" and "+" or "") .. ((b ~= 1 or v == "") and qtex(Q.new(b), F) or "") .. v
    end
  end
  if s == "" then s = "0" end
  return d == 1 and s or "\\frac{" .. s .. "}{" .. d .. "}"
end
local function differences(A)
  local L = {}
  for i = 2, #A do L[i - 1] = A[i] - A[i - 1] end
  return L
end
local function constant(L)
  for i = 2, #L do if Q.cmp(L[i], L[1]) ~= 0 then return false end end
  return #L > 1
end
local function find(A, first, F)
  local d1 = differences(A)
  local zero = Q.new(0)
  if constant(d1) or #A == 2 then
    local c = { zero, d1[1], A[1] - d1[1] * first }
    return { kind = "linear", d = d1[1], tex = poly(c, F), f = function(n) return c[2] * n + c[3] end }
  end
  if #A >= 3 and not Q.iszero(A[1]) then
    local q, ok = A[2] / A[1], true
    for i = 3, #A do if Q.iszero(A[i - 1]) or Q.cmp(A[i] / A[i - 1], q) ~= 0 then ok = false break end end
    if ok then
      local s = qtex(q, F)
      if q.n < 0 or q.d ~= 1 then s = "\\left(" .. s .. "\\right)" end
      local a = Q.cmp(A[1], 1) == 0 and "" or (A[1].d ~= 1 and qtex(A[1], F) or qtex(A[1], F)) .. "\\cdot "
      local e = first == 0 and "n" or "n-" .. first
      return { kind = "geometric", q = q, tex = a .. s .. "^{" .. e .. "}", f = function(n)
        local v = A[1]
        for _ = first + 1, n do v = v * q end
        return v end }
    end
  end
  local d2 = differences(d1)
  if #A >= 4 and constant(d2) then
    local a = d2[1] / 2
    local b = d1[1] - a * (2 * first + 1)
    local c = { a, b, A[1] - a * first * first - b * first }
    return { kind = "quadratic", d = d2[1], tex = poly(c, F), f = function(n) return c[1] * n * n + c[2] * n + c[3] end }
  end
end
T.findterm = find

local function sequence(s, cmd)
  local A = {}
  for _, z in ipairs(T.numbers(s)) do
    if not Q.exact(z.q) then warn(cmd .. ": die Zahlen sind zu gross") return { Q.new(4), Q.new(7), Q.new(10) } end
    A[#A + 1] = z.neg and Q.cmp(z.q, 0) > 0 and Q.new(0) - z.q or z.q
  end
  if #A < 2 then warn(cmd .. ": erwartet werden mindestens zwei Zahlen") return { Q.new(4), Q.new(7), Q.new(10) } end
  return A
end
T.textknown.arithSequenceTerm = D.set("first;equation;gap;name;group")
T.texts.arithSequenceTerm = function(a, mm, F, lang)
  local A = sequence(a[1], "arithSequenceTerm")
  local t = find(A, int(mm.first, 1, 0, 1000), F)
  if not t then warn("arithSequenceTerm: kein Term gefunden (linear, quadratisch oder geometrisch)") end
  return T.result(mm, "\\ensuremath{" .. (t and t.tex or "?") .. "}", (type(mm.name) == "string" and mm.name or "a") .. "_n")
end

T.known.arithSequence = "first;next;differences;symbol;blank;gaps;seed;gap;term;column width"
T.cmd.arithSequence = function(_, mm, C, a)
  local o, F = C.o, C.fmt
  local A = sequence(a[1], "arithSequence")
  local first = int(mm.first, 1, 0, 1000)
  local given = #A
  local t = find(A, first, F)
  local more = int(mm.next, 0, 0, 20)
  if not t and (more > 0 or K.bool(mm.term, false)) then
    warn("arithSequence: kein Term gefunden (linear, quadratisch oder geometrisch)")
    more = 0
  end
  for i = given + 1, given + more do A[i] = t.f(first + i - 1) end
  local n = #A
  local blank = K.bool(mm.blank, false)
  local G = mm.gaps and T.gapset(mm.gaps, mm.seed, n) or {}
  local name = type(mm.symbol) == "string" and mm.symbol or "a"
  local w = 0.9
  for _, q in ipairs(A) do w = max(w, T.width(qtex(q, F)) + 0.4) end
  w = R.num(mm["column width"], w)
  local h, w0 = 0.65, 0.9
  for _, q in ipairs(A) do if q.d ~= 1 then h = 0.8 end end
  local W = w0 + n * w
  local function X(i) return w0 + (i - 0.5) * w end
  o:stage(1)
  o:rect("arith head", 0, -2 * h, w0, 0)
  o:node("arith head label", { w0 / 2, -h / 2 }, "$n$")
  o:node("arith head label", { w0 / 2, -1.5 * h }, m(name .. "_n"))
  o:line("arith table", { 0, -h }, { W, -h })
  for i = 1, n - 1 do o:line("arith table", { w0 + i * w, 0 }, { w0 + i * w, -2 * h }) end
  o:line("arith table frame", { w0, 0 }, { w0, -2 * h })
  o:rect("arith table frame", 0, -2 * h, W, 0)
  local function put(style, p, s, hide)
    if not hide or C.sol then o:node(style .. (hide and ", arith solution" or ""), p, m(s)) end
  end
  for i = 1, n do
    o:stage(i <= given and 1 or i - given + 1)
    put("arith sequence number", { X(i), -h / 2 }, first + i - 1)
    put("arith sequence number" .. (i > given and ", arith sequence next" or ""), { X(i), -1.5 * h }, qtex(A[i], F), G[i] or blank and i > given)
  end
  local low = -2 * h
  local kind = mm.differences
  if kind == nil or K.bool(kind, true) then       -- Boegen mit Differenz oder Faktor
    local function arcs(L, y, x0, sign, off)
      for i, q in ipairs(L) do
        o:stage(i + off <= given and 1 or i + off - given + 1)
        local x1, x2 = x0 + (i - 1) * w + 0.12, x0 + i * w - 0.12
        o:emit(("\\draw[arith sequence arrow] (%s,%s) to[bend right=45] (%s,%s);"):format(fmt(x1), fmt(y - 0.06), fmt(x2), fmt(y - 0.06)))
        local s = qtex(q, F)
        if sign == "+" then s = (Q.cmp(q, 0) < 0 and "" or "+") .. s else s = "\\cdot " .. (q.n < 0 and "(" .. s .. ")" or s) end
        put("arith sequence difference", { (x1 + x2) / 2, y - 0.06 - 0.21 * (w - 0.24) - 0.22 }, s, blank)
      end
      return y - 0.06 - 0.21 * (w - 0.24) - 0.45
    end
    if t and t.kind == "geometric" then
      local L = {}
      for i = 1, n - 1 do L[i] = t.q end
      low = arcs(L, low, X(1), "*", 1)
    else
      local d1 = differences(A)
      low = arcs(d1, low, X(1), "+", 1)
      if #d1 > 1 and not constant(d1) then low = arcs(differences(d1), low, X(1) + w / 2, "+", 2) end
    end
    o:track(0, low)
  end
  if K.bool(mm.term, false) and t then
    o:stage(more + 2)
    local hide = blank or K.bool(mm.gap, false)
    o:node("arith sequence text, anchor=north west", { 0, low - 0.15 }, m(name .. "_n={}") .. (hide and "\\arithgap{" .. m(t.tex) .. "}" or m(t.tex)))
    o:track(0.6 + T.width(t.tex), low - 0.8)
  end
end

------------------------------------------------------------------------
-- Figuren nebeneinander
------------------------------------------------------------------------
-- build(n) -> {w=, h=, count=, draw=function(x, y, blank)}
local common = "distance;labels;index;new;blank;gaps;seed;gap;term"
local function list(s, cmd)
  local L = {}
  for _, x in ipairs(K.splittop(K.stripbraces(tostring(s)))) do
    local u, v = x:match("^%s*(%d+)%s*:%s*(%d+)%s*$")
    if not u then u = x:match("^%s*(%d+)%s*$") v = u end
    if u then for i = tonumber(u), min(tonumber(v), tonumber(u) + 30) do if i >= 1 and i <= 30 then L[#L + 1] = math.tointeger(i) end end end
  end
  if #L == 0 then warn(cmd .. ": erwartet wird eine Liste wie 1:4, Zahlen von 1 bis 30") L = { 1, 2, 3, 4 } end
  return L
end
local function figures(C, mm, L, build, name)
  local o, F = C.o, C.fmt
  local gap = R.num(mm.distance, 0.7)
  local labels, index = K.bool(mm.labels, true), K.bool(mm.index, false)
  local G = mm.gaps and T.gapset(mm.gaps, mm.seed, #L) or {}
  local empty = mm.blank and mm.blank ~= "false" and (tonumber(mm.blank) or 1) or 0
  local B, top = {}, 0
  for i, n in ipairs(L) do B[i] = build(n) top = max(top, B[i].h) end
  local x = 0
  for i, b in ipairs(B) do
    o:stage(i)
    local hide = i > #L - empty
    local boxed = hide or G[i] or K.bool(mm.gap, false)
    local w = max(b.w, boxed and 1 or 0.5)
    if not hide or C.sol then b.draw(x + (w - b.w) / 2, 0, hide) end
    o:track(x, 0) o:track(x + w, top)
    local y = 0
    if labels then
      y = -0.4
      local s = qtex(Q.new(b.count), F)
      o:node("arith pattern label", { x + w / 2, y }, boxed and "\\arithgap{" .. m(s) .. "}" or m(s))
      o:track(x + w / 2, y - 0.25)
    end
    if index then o:node("arith pattern index", { x + w / 2, y - 0.5 }, m("n=" .. L[i])) o:track(x + w / 2, y - 0.7) end
    x = x + w + gap
  end
  local low = (labels and -0.65 or -0.1) - (index and 0.45 or 0)
  if K.bool(mm.term, false) then
    o:stage(#L + 1)
    local A = {}
    for n = 1, 5 do A[n] = Q.new(build(n).count) end
    local t = find(A, 1, F)
    o:node("arith pattern text, anchor=north west", { 0, low - 0.1 }, m(name .. "_n={}") .. ((empty > 0 or K.bool(mm.gap, false)) and "\\arithgap{" .. m(t.tex) .. "}" or m(t.tex)))
    o:track(2, low - 0.8)
    low = low - 0.75
  end
  return low, empty > 0 or K.bool(mm.gap, false)
end

------------------------------------------------------------------------
-- Figurierte Zahlen
------------------------------------------------------------------------
local sides = { pentagonal = 5, hexagonal = 6, heptagonal = 7, octagonal = 8 }
-- Punkte {x, y, schicht}
local function dots(kind, n)
  local P = {}
  local function put(x, y, k) P[#P + 1] = { x, y, k } end
  if kind == "square" or kind == "rectangular" then
    local e = kind == "square" and 0 or 1
    for i = 1, n + e do for j = 1, n do put(i, -j, max(i - e, j)) end end
  elseif kind == "triangular" then
    for i = 1, n do for j = 1, i do put(j - (i + 1) / 2, -i * 0.866, i) end end
  elseif kind == "centered square" then
    for i = -n + 1, n - 1 do for j = -n + 1, n - 1 do
      local k = math.abs(i) + math.abs(j)
      if k < n then put(i * 0.75, j * 0.75, k + 1) end
    end end
  elseif kind == "centered hexagonal" then
    for i = -n + 1, n - 1 do for j = -n + 1, n - 1 do
      local k = max(math.abs(i), math.abs(j), math.abs(i + j))
      if k < n then put(i + j / 2, j * 0.866, k + 1) end
    end end
  else
    local s = sides[kind]                    -- ineinanderliegende Vielecke mit gemeinsamer Ecke
    local V = {}
    local x, y, w = 0, 0, -math.pi / s        -- Ecke oben, erste Seite nach rechts unten
    for i = 0, s - 1 do
      V[i] = { x, y }
      x, y = x + math.cos(w), y + math.sin(w)
      w = w - 2 * math.pi / s
    end
    put(0, 0, 1)
    for k = 2, n do
      for i = 1, s - 2 do
        for j = 0, k - 2 do
          local u = j / (k - 1)
          put((k - 1) * (V[i][1] + u * (V[i + 1][1] - V[i][1])), (k - 1) * (V[i][2] + u * (V[i + 1][2] - V[i][2])), k)
        end
      end
      put((k - 1) * V[s - 1][1], (k - 1) * V[s - 1][2], k)
    end
  end
  return P
end
T.figuratedots = dots
T.known.arithFigurate = "kind;size;statement;" .. common
T.cmd.arithFigurate = function(_, mm, C, a)
  local o = C.o
  local kind = mm.kind or "triangular"
  if not (sides[kind] or kind == "triangular" or kind == "square" or kind == "rectangular" or kind == "centered square" or kind == "centered hexagonal") then
    warn("arithFigurate: kind '" .. tostring(kind) .. "' gibt es nicht") kind = "triangular"
  end
  local s = R.num(mm.size, 0.4)
  local L = list(a[1], "arithFigurate")
  local new = mm.new == nil and "last" or mm.new == "all" and "all" or K.bool(mm.new, true) and "last" or "none"
  local r = 0.36 * s
  local low, hidden = figures(C, mm, L, function(n)
    local P = dots(kind, n)
    local x1, x2, y1, y2 = 99, -99, 99, -99
    for _, p in ipairs(P) do x1, x2, y1, y2 = min(x1, p[1]), max(x2, p[1]), min(y1, p[2]), max(y2, p[2]) end
    return { w = (x2 - x1) * s + 2 * r, h = (y2 - y1) * s + 2 * r, count = #P, draw = function(x, y, blank)
      for _, p in ipairs(P) do
        local st = "arith pattern dot"
        if blank then st = st .. ", arith pattern solution"
        elseif new == "last" and p[3] == n and n > 1 or new == "all" and p[3] % 2 == 0 then st = st .. ", arith pattern new" end
        circle(o, st, x + r + (p[1] - x1) * s, y + r + (p[2] - y1) * s, r)
      end
    end }
  end, kind == "triangular" and "D" or kind == "square" and "Q" or "a")
  if K.bool(mm.statement, false) then          -- Summe der Schichten der letzten Figur
    o:stage(#L + 2)
    local n, S, t = L[#L], {}, {}
    for _, p in ipairs(dots(kind, n)) do S[p[3]] = (S[p[3]] or 0) + 1 end
    local sum = 0
    for k = 1, n do t[k] = tostring(S[k]) sum = sum + S[k] end
    if n > 8 then t = { t[1], t[2], t[3], "\\dots", t[n] } end
    local l = table.concat(t, "+")
    o:node("arith pattern text, anchor=north west", { 0, low - 0.1 }, m(l .. "={}") .. (hidden and "\\arithgap{" .. m(sum) .. "}" or m(sum)))
    o:track(T.width(l) + 0.8, low - 0.7)
  end
end

------------------------------------------------------------------------
-- Wachsende Muster aus Streichhoelzern und Plaettchen
------------------------------------------------------------------------
local S3 = math.sqrt(3) / 2
local matches = {
  squares = function(n)
    local L = { { 0, 0, 0, 1, 1 } }
    for i = 1, n do for _, e in ipairs { { i - 1, 0, i, 0 }, { i - 1, 1, i, 1 }, { i, 0, i, 1 } } do e[5] = i L[#L + 1] = e end end
    return L, n, 1
  end,
  triangles = function(n)
    local function P(i) return i / 2, i % 2 * S3 end
    local L = {}
    local function put(i, j, k) local a, b = P(i) local c, d = P(j) L[#L + 1] = { a, b, c, d, k } end
    put(0, 1, 1)
    for i = 1, n do put(i - 1, i + 1, i) put(i, i + 1, i) end
    return L, (n + 1) / 2, S3
  end,
  houses = function(n)
    local L = { { 0, 0, 0, 1, 1 } }
    for i = 1, n do
      for _, e in ipairs { { i - 1, 0, i, 0 }, { i - 1, 1, i, 1 }, { i, 0, i, 1 }, { i - 1, 1, i - 0.5, 1 + S3 }, { i - 0.5, 1 + S3, i, 1 } } do e[5] = i L[#L + 1] = e end
    end
    return L, n, 1 + S3
  end,
}
local tiles = {                                -- {Spalte, Zeile, Schicht, Art}
  corner = function(n)
    local L = { { 0, 0, 1 } }
    for i = 1, n do L[#L + 1] = { i, 0, i } L[#L + 1] = { 0, i, i } end
    return L, n + 1, n + 1, function(k) return 2 * k + 1 end
  end,
  cross = function(n)
    local L = { { n, n, 1 } }
    for i = 1, n do for _, d in ipairs { { i, 0 }, { -i, 0 }, { 0, i }, { 0, -i } } do L[#L + 1] = { n + d[1], n + d[2], i } end end
    return L, 2 * n + 1, 2 * n + 1
  end,
  stairs = function(n)
    local L = {}
    for i = 1, n do for j = 1, i do L[#L + 1] = { i - 1, j - 1, i } end end
    return L, n, n
  end,
  frame = function(n)
    local L = {}
    for i = 0, n + 1 do for j = 0, n + 1 do
      L[#L + 1] = { i, j, 1, i > 0 and j > 0 and i <= n and j <= n and "inner" or nil }
    end end
    return L, n + 2, n + 2
  end,
}
T.known.arithPattern = "kind;size;" .. common
T.cmd.arithPattern = function(_, mm, C, a)
  local o = C.o
  local kind = mm.kind or "squares"
  if not matches[kind] and not tiles[kind] then
    warn("arithPattern: kind ist squares, triangles, houses, corner, cross, stairs oder frame") kind = "squares"
  end
  local s = R.num(mm.size, matches[kind] and 0.7 or 0.35)
  local new = K.bool(mm.new, true)
  figures(C, mm, list(a[1], "arithPattern"), function(n)
    local L, w, h = (matches[kind] or tiles[kind])(n)
    local count = 0
    for _, e in ipairs(L) do if e[4] ~= "inner" then count = count + 1 end end
    return { w = w * s, h = h * s, count = count, draw = function(x, y, blank)
      for _, e in ipairs(L) do
        local fresh = not blank and new and n > 1 and e[matches[kind] and 5 or 3] == n
        if matches[kind] then
          local dx, dy = e[3] - e[1], e[4] - e[2]
          local st = blank and ", arith match solution" or fresh and ", arith match new" or ""
          local p, q = { x + (e[1] + 0.08 * dx) * s, y + (e[2] + 0.08 * dy) * s }, { x + (e[3] - 0.08 * dx) * s, y + (e[4] - 0.08 * dy) * s }
          o:line("arith match" .. st, p, q)
          circle(o, "arith match head", q[1], q[2], 0.055)
        else
          o:rect("arith tile" .. (e[4] and ", arith tile inner" or blank and ", arith pattern solution" or fresh and ", arith pattern new" or ""),
            x + e[1] * s, y + e[2] * s, x + (e[1] + 1) * s, y + (e[2] + 1) * s)
        end
      end
    end }
  end, "a")
end

------------------------------------------------------------------------
-- 1 + 2 + ... + n
------------------------------------------------------------------------
T.known.arithGaussSum = "method;cell;distance;blank;gap;statement"
T.cmd.arithGaussSum = function(_, mm, C, a)
  local o, F = C.o, C.fmt
  local n = math.tointeger(tonumber(K.trim(a[1])))
  if not n or n < 2 or n > 10 ^ 9 then warn("arithGaussSum: erwartet wird eine natuerliche Zahl ab 2") n = 10 end
  local method = mm.method or "pairs"
  if method ~= "pairs" and method ~= "rows" and method ~= "stairs" then warn("arithGaussSum: method ist pairs, rows oder stairs") method = "pairs" end
  local blank, gap = K.bool(mm.blank, false), K.bool(mm.gap, false)
  local function t(v) return qtex(Q.new(v), F) end
  local function show(style, p, s, hide)
    o:node(style, p, hide and "\\arithgap{" .. m(s) .. "}" or m(s))
  end
  local low, last, right = 0, 1, 4
  if method == "stairs" then
    if n > 30 then warn("arithGaussSum: die Treppe geht bis 30") n = 30 end
    local s = R.num(mm.cell, max(0.2, min(0.45, 6 / n)))
    for step = 1, 2 do
      o:stage(step)
      for i = 1, n do
        for j = 1, n + 1 do
          if (j <= i) == (step == 1) then
            o:rect("arith tile" .. (step == 2 and ", arith pattern new" or ""), (i - 1) * s, (j - 1) * s, i * s, j * s)
          end
        end
      end
    end
    o:stage(2)
    show("arith pattern label, anchor=north", { n * s / 2, -0.08 }, t(n), false)
    show("arith pattern label, anchor=west", { n * s + 0.08, (n + 1) * s / 2 }, t(n + 1), blank or gap)
    o:track(n * s + 0.9, -0.5)
    low, last = -0.6, 3
  else
    local I = {}
    if n <= 10 then for i = 1, n do I[i] = i end else I = { 1, 2, 3, 0, n - 2, n - 1, n } end
    local d = R.num(mm.distance, max(0.75, T.width(t(n)) + 0.35))
    right = (#I - 1) * d
    for i, v in ipairs(I) do
      o:node("arith pattern number, anchor=base", { (i - 1) * d, 0 }, v == 0 and "$\\dots$" or m(t(v)))
      if method == "rows" then o:stage(2) o:node("arith pattern number, anchor=base", { (i - 1) * d, -0.6 }, v == 0 and "$\\dots$" or m(t(n + 1 - v))) o:stage(1) end
    end
    o:track(-0.3, 0.3)
    if method == "rows" then
      o:stage(3)
      o:line("arith table frame", { -0.35, -0.8 }, { right + 0.35, -0.8 })
      for i, v in ipairs(I) do
        if v == 0 then o:node("arith pattern number, anchor=base", { (i - 1) * d, -1.25 }, "$\\dots$")
        elseif not blank or C.sol then o:node("arith pattern number, arith pattern sum, anchor=base" .. (blank and ", arith solution" or ""), { (i - 1) * d, -1.25 }, m(t(n + 1))) end
      end
      low, last = -1.45, 4
    else
      local k = #I // 2
      for i = 1, k do                             -- Paare von aussen nach innen
        o:stage(i + 1)
        local x1, x2 = (i - 1) * d, (#I - i) * d
        local h = 0.35 + 0.42 * (k - i + 1)
        o:emit(("\\draw[arith pattern arc] (%s,0.35) -- (%s,%s) -- (%s,%s) -- (%s,0.35);"):format(fmt(x1), fmt(x1), fmt(h), fmt(x2), fmt(h), fmt(x2)))
        o:track(x1, h + 0.3)
        if not blank or C.sol then o:node("arith pattern arc label" .. (blank and ", arith solution" or ""), { (x1 + x2) / 2, h }, m(t(n + 1))) end
      end
      low, last = -0.2, k + 2
    end
  end
  if K.bool(mm.statement, gap) then
    o:stage(last)
    local l = n <= 6 and (function() local L = {} for i = 1, n do L[i] = t(i) end return table.concat(L, "+") end)() or "1+2+3+\\dots+" .. t(n)
    local r = "\\frac{" .. t(n) .. "\\cdot " .. t(n + 1) .. "}{2}={}"
    local v = t(n % 2 == 0 and n // 2 * (n + 1) or (n + 1) // 2 * n)
    o:node("arith pattern text, anchor=north west", { 0, low - 0.1 }, m(l .. "=" .. r) .. ((blank or gap) and "\\arithgap{" .. m(v) .. "}" or m(v)))
    o:track(T.width(l) + T.width(t(n) .. t(n + 1)) + T.width(v) + 1.5, low - 0.95)
  end
end
end
