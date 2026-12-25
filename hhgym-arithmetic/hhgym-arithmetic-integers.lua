-- hhgym-arithmetic-integers.lua -- negative Zahlen: Thermometer, Hoehen, Konto, Pfeile, Plaettchen, Vorzeichen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
local K, D, N, Q, R, warn = T.K, T.D, T.N, T.Q, T.R, T.warn
T.load("mental")                                       -- Terme lesen und setzen: T.term
local max, min, floor, ceil, abs = math.max, math.min, math.floor, math.ceil, math.abs
local fmt, trim = K.fmt, K.trim
local val = Q.value
local function m(s) return "$" .. s .. "$" end
local function pt(x, y) return "(" .. fmt(x) .. "," .. fmt(y) .. ")" end
local function box(s, on) return on and "\\arithgap{" .. m(s) .. "}" or m(s) end
local function tex(q, F, digits)
  local z = N.fromq(q)
  if digits then z = N.round(z, -digits) end
  return N.tex(z, { lang = F.lang, group = F.group })
end
local function signed(q, F, digits) return (val(q) < 0 and "" or "+") .. tex(q, F, digits) end
local function opt(s) return type(s) == "string" and T.number(s).q or nil end
-- Skala: runde Grenzen um alle Werte, Schritt der Striche und der Beschriftung
local function scale(mm, lo, hi, n)
  local big = opt(mm.labels) or T.nice(max(1e-6, hi - lo), n)
  if val(big) <= 0 or (hi - lo) / val(big) > 200 then warn("labels: Abstand ungeeignet") big = T.nice(max(1e-6, hi - lo), n) end
  local a = opt(mm.from) or big * Q.new(floor(lo / val(big) + 1e-9))
  local b = opt(mm.to) or big * Q.new(ceil(hi / val(big) - 1e-9))
  if val(b) <= val(a) then b = a + big end
  local small = opt(mm.ticks) or big / (tostring(big.n):find("^2") and 4 or 5)
  if val(small) <= 0 or val(b - a) / val(small) > 1000 then warn("ticks: Abstand ungeeignet") small = big end
  return a, b, big, small
end
local function multiples(a, b, d, f)                   -- alle Vielfachen von d zwischen a und b
  for i = ceil(val(a) / val(d) - 1e-9), floor(val(b) / val(d) + 1e-9) do f(d * Q.new(i)) end
end

------------------------------------------------------------------------
-- Thermometer
------------------------------------------------------------------------
T.known.arithThermometer = "from;to;ticks;labels;height;change;unit;blank;gap;statement"
T.cmd.arithThermometer = function(_, mm, C, a)
  local o, F = C.o, C.fmt
  local v = T.number(a[1]).q
  local d = opt(mm.change)
  local w = d and v + d or v
  local a0, b0 = min(val(v), val(w), 0), max(val(v), val(w), 0)
  local lo, hi = min(a0 - 5, -10), max(b0 + 5, 20)
  if mm.from == nil and mm.labels == nil then mm.labels = hi - lo > 90 and "20" or hi - lo > 35 and "10" or "5" end
  if mm.ticks == nil and mm.labels == "5" then mm.ticks = "1" end
  local A, B, big, small = scale(mm, lo, hi, 8)
  if val(v) < val(A) or val(v) > val(B) or val(w) < val(A) or val(w) > val(B) then warn("arithThermometer: der Wert liegt ausserhalb der Skala") end
  local H = R.num(mm.height, 5)
  local function Y(q) return min(1.02, max(-0.02, val(q - A) / val(B - A))) * H end
  local blank, gap = K.bool(mm.blank, false), K.bool(mm.gap, false)
  local r = 0.16
  o:stage(1)
  o:emit(("\\path[arith thermo tube] %s -- %s arc[start angle=0, end angle=180, radius=%s] -- %s;"):format(pt(r, -0.3), pt(r, H + 0.25), fmt(r), pt(-r, -0.3)))
  o:emit(("\\path[arith thermo tube, arith thermo liquid] %s circle[radius=0.32];"):format(pt(0, -0.5)))
  if not blank or C.sol then
    o:rect("arith thermo liquid" .. (blank and ", arith thermo solution" or ""), -0.6 * r, -0.4, 0.6 * r, Y(v))
  end
  multiples(A, B, small, function(q) o:line("arith thermo subtick", { r + 0.04, Y(q) }, { r + 0.18, Y(q) }) end)
  local right = 0
  multiples(A, B, big, function(q)
    o:line(Q.iszero(q) and "arith thermo zero" or "arith thermo tick", { r + 0.04, Y(q) }, { r + 0.28, Y(q) })
    local t = tex(q, F)
    right = max(right, T.width(t) + (val(q) < 0 and 0.27 or 0))
    o:node("arith thermo label, anchor=west", { r + 0.33, Y(q) }, m(t))
  end)
  o:track(-0.35, -0.85) o:track(r + 0.4 + right, H + 0.45)
  local unit = type(mm.unit) == "string" and mm.unit or "\\,^\\circ\\text{C}"
  if mm.unit == "none" then unit = "" end
  if d then
    o:stage(2)
    local x = r + right + 0.75
    if not blank or C.sol then
      o:line("arith integer guide", { r + 0.3 + right + 0.1, Y(v) }, { x + 0.15, Y(v) })
      o:line("arith integer guide", { r + 0.3 + right + 0.1, Y(w) }, { x + 0.15, Y(w) })
      if not Q.iszero(d) then o:line((val(d) < 0 and "arith integer minus" or "arith integer plus"), { x, Y(v) }, { x, Y(w) }) end
    end
    local t = signed(d, F)
    o:node("arith integer label, anchor=west", { x + 0.08, (Y(v) + Y(w)) / 2 }, m(t))
    o:track(x + 0.3 + T.width(t), 0)
  end
  if K.bool(mm.statement, gap) then
    o:stage(3)
    local s = d and m(tex(v, F) .. unit .. (val(d) < 0 and "-" or "+") .. tex(val(d) < 0 and -d or d, F) .. unit .. "={}") .. box(tex(w, F) .. unit, gap) or box(tex(v, F) .. unit, gap)
    o:node("arith integer text, anchor=north west", { -0.32, -0.95 }, s)
    o:track(d and 3.2 or 1, -1.5)
  end
end

------------------------------------------------------------------------
-- Hoehen ueber und unter dem Meeresspiegel
------------------------------------------------------------------------
T.known.arithElevation = "from;to;ticks;labels;height;distance;unit;difference;blank;gap;statement"
T.cmd.arithElevation = function(_, mm, C, a)
  local o, F, de = C.o, C.fmt, C.lang == "de"
  local L = T.named(a[1])
  if #L == 0 then warn("arithElevation: erwartet wird zum Beispiel {Berg=120; Tal=-40}") L = T.named("A=120;B=-40") end
  local lo, hi = 0, 0
  for _, e in ipairs(L) do lo, hi = min(lo, val(e.z.q)), max(hi, val(e.z.q)) end
  if lo == hi then hi = 1 end
  local A, B, big, small = scale(mm, lo, hi, 6)
  local H, dist = R.num(mm.height, 4.5), R.num(mm.distance, 2)
  local function Y(q) return val(q - A) / val(B - A) * H end
  local unit = type(mm.unit) == "string" and mm.unit or "\\,\\text{m}"
  if mm.unit == "none" then unit = "" end
  local blank, gap = K.bool(mm.blank, false), K.bool(mm.gap, false)
  local diff = K.bool(mm.difference, false) and #L >= 2
  local W = #L * dist + 0.3
  local zero = Y(Q.new(0))
  o:stage(1)
  if val(A) < 0 then o:rect("arith sea", 0, 0, W, min(H, zero)) end
  if zero >= 0 and zero <= H then o:line("arith sea level", { 0, zero }, { W, zero }) end
  o:line("arith axis", { 0, 0 }, { 0, H })
  multiples(A, B, small, function(q) o:line("arith thermo subtick", { -0.08, Y(q) }, { 0, Y(q) }) end)
  multiples(A, B, big, function(q)
    o:line("arith thermo tick", { -0.15, Y(q) }, { 0.0, Y(q) })
    local t = tex(q, F)
    o:node("arith thermo label, anchor=east", { -0.2, Y(q) }, m(t))
    o:track(-0.35 - T.width(t) - 0.2, Y(q))
  end)
  for i, e in ipairs(L) do
    o:stage(i + 1)
    local x, y, q = (i - 0.5) * dist, Y(e.z.q), e.z.q
    local up = val(q) >= 0
    if not blank or C.sol then
      if not Q.iszero(q) then o:line((up and "arith integer plus" or "arith integer minus"), { x, zero }, { x, y }) end
    end
    local t = box(tex(q, F) .. unit, blank)
    if e.name then t = T.nametext(e.name) .. "\\\\" .. t end
    -- Text neben dem Pfeil, damit er die Skala nicht verlaesst
    o:node("arith elevation label, anchor=" .. (up and "south" or "north"), { x, blank and zero + (up and 0.1 or -0.1) or y + (up and 0.06 or -0.06) }, t)
    o:track(x, y + (up and 1 or -1))
  end
  if diff then
    o:stage(#L + 2)
    local p, q = L[1].z.q, L[2].z.q
    local x = W + 0.35
    o:line("arith integer guide", { 0.5 * dist, Y(p) }, { x + 0.1, Y(p) })
    o:line("arith integer guide", { 1.5 * dist, Y(q) }, { x + 0.1, Y(q) })
    o:line("arith elevation span", { x, Y(p) }, { x, Y(q) })
    local d = p - q
    if val(d) < 0 then d = -d end
    o:node("arith integer label, anchor=west", { x + 0.1, (Y(p) + Y(q)) / 2 }, box(tex(d, F) .. unit, blank or gap))
    o:track(x + 1.7, 0)
    if K.bool(mm.statement, false) then
      if val(p) < val(q) then p, q = q, p end
      local s = tex(p, F) .. unit .. "-" .. (val(q) < 0 and "(" .. tex(q, F) .. unit .. ")" or tex(q, F) .. unit) .. "={}"
      o:node("arith integer text, anchor=north west", { 0, -1.05 }, (de and "Unterschied: " or "difference: ") .. m(s) .. box(tex(d, F) .. unit, blank or gap))
      o:track(5, -1.6)
    end
  elseif mm.difference or mm.statement then warn("arithElevation: difference und statement brauchen zwei Hoehen") end
end

------------------------------------------------------------------------
-- Guthaben und Schulden
------------------------------------------------------------------------
T.known.arithAccount = "heads;unit;digits;blank;gaps;seed;gap;row height"
T.cmd.arithAccount = function(_, mm, C, a)
  local o, F, de = C.o, C.fmt, C.lang == "de"
  local start = T.number(a[1]).q
  local L = T.named(a[2])
  if #L == 0 then warn("arithAccount: erwartet werden Buchungen wie {Einkauf=-12; Taschengeld=20}") L = T.named("-12;20") end
  local digits = mm.digits and floor(R.num(mm.digits, 2))
  local unit = type(mm.unit) == "string" and mm.unit ~= "none" and "\\,\\text{" .. mm.unit .. "}" or ""
  local names = false
  for _, e in ipairs(L) do names = names or e.name ~= nil end
  local head = de and { "Buchung", "Betrag", "Kontostand" } or { "entry", "amount", "balance" }
  if type(mm.heads) == "string" then for i, s in ipairs(N.split(mm.heads)) do head[i] = s end end
  local n = #L
  local G = K.bool(mm.blank, false) and T.pickgaps("all", 1, n) or mm.gaps and T.gapset(mm.gaps, mm.seed, 2 * n) or {}
  local full = K.bool(mm.blank, false)
  if K.bool(mm.gap, false) then G[full and n or 2 * n] = true end
  local rows, q = { { de and "Anfang" or "start", nil, start } }, start
  for i, e in ipairs(L) do q = q + e.z.q rows[i + 1] = { e.name and T.nametext(e.name) or "", e.z.q, q } end
  local w = { names and T.width(head[1]) + 0.4 or 0, T.width(head[2]) + 0.4, T.width(head[3]) + 0.4 }
  for _, r in ipairs(rows) do
    if names then w[1] = max(w[1], T.width(r[1]) + 0.4) end
    if r[2] then w[2] = max(w[2], T.width(signed(r[2], F, digits) .. unit:gsub("\\text", "")) + 0.6) end
    w[3] = max(w[3], T.width(tex(r[3], F, digits) .. unit:gsub("\\text", "")) + 0.6)
  end
  local h = R.num(mm["row height"], 0.6)
  local X = { 0, w[1], w[1] + w[2], w[1] + w[2] + w[3] }
  o:stage(1)
  o:rect("arith head", 0, -h, X[4], 0)
  for k = names and 1 or 2, 3 do o:node("arith head label", { (X[k] + X[k + 1]) / 2, -h / 2 }, head[k]) end
  for i, r in ipairs(rows) do
    local y = -(i + 0.5) * h
    o:stage(i)
    if names then o:node("arith digit, anchor=west", { 0.12, y }, r[1]) end
    local hide1, hide2 = not full and G[2 * (i - 1) - 1], full and G[i - 1] or not full and G[2 * (i - 1)]
    local function put(x, v, s, hide)
      if hide and not C.sol then return end
      o:node("arith digit, anchor=east, " .. (val(v) < 0 and "arith debt" or "arith credit") .. (hide and ", arith solution" or ""), { x - 0.15, y }, m(s .. unit))
    end
    if r[2] then put(X[3], r[2], signed(r[2], F, digits), hide1) end
    put(X[4], r[3], tex(r[3], F, digits), hide2)
  end
  o:stage(1)
  local H = -(#rows + 1) * h
  for i = 2, #rows do o:line("arith table", { 0, -i * h }, { X[4], -i * h }) end
  for k = names and 2 or 3, 3 do o:line("arith table", { X[k], 0 }, { X[k], H }) end
  o:line("arith table frame", { 0, -h }, { X[4], -h })
  o:rect("arith table frame", 0, H, X[4], 0)
end

------------------------------------------------------------------------
-- Summen aus ganzen Zahlen: a, dann {op, q}
------------------------------------------------------------------------
local function chain(s, cmd, default)
  local e = T.term.parse(s)
  local L = {}
  local function flat(n)
    if not n.op then L[#L + 1] = { op = "+", q = n.q } return true end
    if n.op ~= "+" and n.op ~= "-" or n.b.op or not flat(n.a) then return false end
    L[#L + 1] = { op = n.op, q = n.b.q }
    return true
  end
  if not e or not flat(e) then
    warn(cmd .. ": '" .. tostring(s) .. "' nicht lesbar, erwartet wird eine Summe wie " .. default)
    e = T.term.parse(default) L = {} flat(e)
  end
  T.term.value(e)
  return L, e
end
local function bracket(q, F) local t = tex(q, F) return val(q) < 0 and "(" .. t .. ")" or t end

T.known.arithIntegerArrows = "from;to;ticks;labels;width;first;blank;gap;statement"
T.cmd.arithIntegerArrows = function(_, mm, C, a)
  local o, F = C.o, C.fmt
  local L, e = chain(a[1], "arithIntegerArrows", "-3+5")
  local P, lo, hi = { Q.new(0) }, 0, 0
  for i, t in ipairs(L) do
    P[i + 1] = t.op == "+" and P[i] + t.q or P[i] - t.q
    lo, hi = min(lo, val(P[i + 1])), max(hi, val(P[i + 1]))
  end
  local W = R.num(mm.width, 9)
  local pad = max(1, (hi - lo) * 0.08)
  if mm.labels == nil and hi - lo <= 16 then mm.labels = "1" end
  if mm.ticks == nil and mm.labels == "1" then mm.ticks = "1" end
  local A, B, big, small = scale(mm, lo - pad, hi + pad, 10)
  local function X(q) return val(q - A) / val(B - A) * W end
  local first = K.bool(mm.first, true)
  local blank, gap = K.bool(mm.blank, false), K.bool(mm.gap, false)
  o:stage(1)
  o:line("arith axis, arith integer axis", { -0.3, 0 }, { W + 0.5, 0 })
  multiples(A, B, small, function(q) o:line("arith thermo subtick", { X(q), -0.07 }, { X(q), 0.07 }) end)
  multiples(A, B, big, function(q)
    o:line(Q.iszero(q) and "arith thermo zero" or "arith thermo tick", { X(q), -0.12 }, { X(q), 0.12 })
    local hide = (blank or gap) and Q.cmp(q, e.q) == 0 and not Q.iszero(q) and Q.cmp(q, L[1].q) ~= 0
    if not hide then o:node("arith tick label, anchor=north", { X(q), -0.18 }, m(tex(q, F))) end
  end)
  o:track(-0.5, -0.6) o:track(W + 0.6, 0.3)
  local k = 0
  for i, t in ipairs(L) do
    if i > 1 or first then
      k = k + 1
      o:stage(k)
      local x1, x2, y = X(P[i]), X(P[i + 1]), 0.5 * k
      local up = val(P[i + 1] - P[i]) >= 0
      if not blank or C.sol then
        o:line("arith integer guide", { x1, 0.12 }, { x1, y })
        o:line("arith integer guide", { x2, 0.12 }, { x2, y })
        if x1 ~= x2 then o:line((up and "arith integer plus" or "arith integer minus") .. (blank and ", arith solution line" or ""), { x1, y }, { x2, y }) end
        local s = i == 1 and tex(t.q, F) or t.op .. bracket(t.q, F)
        o:node("arith integer label, anchor=south", { (x1 + x2) / 2, y + 0.02 }, m(s))
      end
      o:track(x1, y + 0.45)
    end
  end
  o:stage(k + 1)
  if not (blank or gap) or C.sol then
    o:emit(("\\path[arith integer point%s] %s circle[radius=0.075];"):format((blank or gap) and ", arith solution mark" or "", pt(X(e.q), 0)))
  end
  if K.bool(mm.statement, gap or blank) then
    o:node("arith integer text, anchor=north", { W / 2, -0.7 }, m(T.term.show(e, F, false, true) .. "={}") .. box(tex(e.q, F), gap or blank))
    o:track(W / 2, -1.25)
  end
end

------------------------------------------------------------------------
-- Plus- und Minusplaettchen
------------------------------------------------------------------------
T.known.arithCounters = "method;pairs;size;blank;gap;statement"
T.cmd.arithCounters = function(_, mm, C, a)
  local o, F = C.o, C.fmt
  local L, e = chain(a[1], "arithCounters", "-3+5")
  local total = 0
  for _, t in ipairs(L) do
    if t.q.x or t.q.d ~= 1 then warn("arithCounters: erwartet werden ganze Zahlen") L, e = chain("-3+5", "arithCounters", "-3+5") break end
    total = total + abs(t.q.n)
  end
  if total > 60 then warn("arithCounters: hoechstens 60 Plaettchen") L, e = chain("-3+5", "arithCounters", "-3+5") end
  local method = mm.method or "remove"
  if method ~= "remove" and method ~= "opposite" then warn("method: erwartet wird remove oder opposite") method = "remove" end
  -- je Vorzeichen die Plaettchen in der Reihenfolge, in der sie gelegt werden: {in Schritt, weg in Schritt}
  local S = { [1] = {}, [-1] = {} }
  local function free(s) local c = 0 for _, x in ipairs(S[s]) do if not x.out then c = c + 1 end end return c end
  for i, t in ipairs(L) do
    local n = t.q.n
    if t.op == "-" and method == "opposite" then n = -n end
    local s = n < 0 and -1 or 1
    if t.op == "+" or method == "opposite" then
      for _ = 1, abs(n) do table.insert(S[s], { at = i }) end
    else
      for _ = 1, abs(n) - free(s) do                   -- es fehlen welche: Nullpaare dazulegen
        table.insert(S[1], { at = i, extra = true }) table.insert(S[-1], { at = i, extra = true })
      end
      local c = abs(n)
      for k = #S[s], 1, -1 do if c > 0 and not S[s][k].out then S[s][k].out = i c = c - 1 end end
    end
  end
  local d = R.num(mm.size, 0.5)
  local g = d + 0.12
  local blank, gap = K.bool(mm.blank, false), K.bool(mm.gap, false)
  local row, most = {}, 0
  for _, s in ipairs { 1, -1 } do
    local keep, out = {}, {}
    for _, x in ipairs(S[s]) do table.insert(x.out and out or keep, x) end
    row[s] = { keep, out }
    most = max(most, #keep)
  end
  local pairs0 = min(#row[1][1], #row[-1][1])
  local last = #L + 1
  if not blank or C.sol then
    for _, s in ipairs { 1, -1 } do
      local y = s * g / 2
      local function counter(x, c, gone)
        o:stage(c.at)
        o:emit(("\\path[%s%s] %s circle[radius=%s];"):format(s > 0 and "arith counter plus" or "arith counter minus", c.extra and ", arith counter extra" or "", pt(x, y), fmt(d / 2)))
        o:node("arith counter sign", { x, y }, s > 0 and "$+$" or "$-$")
        o:track(x - g / 2, y - g / 2) o:track(x + g / 2, y + g / 2)
        if gone then
          o:stage(c.out)
          o:line("arith counter strike", { x - d * 0.42, y - d * 0.42 }, { x + d * 0.42, y + d * 0.42 })
        end
      end
      for i, c in ipairs(row[s][1]) do counter((i - 0.5) * g, c) end
      for i, c in ipairs(row[s][2]) do counter((most + i - 0.5) * g + (most > 0 and 0.35 or 0), c, true) end
    end
    if K.bool(mm.pairs, true) then
      o:stage(last)
      for i = 1, pairs0 do o:rect("arith counter pair", (i - 1) * g + 0.03, -g + 0.02, i * g - 0.03, g - 0.02) end
    end
  else o:track(0, -g) o:track(max(3, most * g), g) end
  if K.bool(mm.statement, gap) then
    o:stage(last)
    o:node("arith integer text, anchor=north west", { 0, -g - 0.12 }, m(T.term.show(e, F, false, true) .. "={}") .. box(tex(e.q, F), gap or blank))
    o:track(2.5, -g - 0.7)
  end
end

------------------------------------------------------------------------
-- Vorzeichen: Term im Text und Permanenzreihe
------------------------------------------------------------------------
-- +(-b) wird -b, -(-b) wird +b
local function resolve(e)
  if not e.op then return e, false end
  local a, x = resolve(e.a)
  local b, y = resolve(e.b)
  local op, change = e.op, x or y
  if (op == "+" or op == "-") and not b.op and val(b.q) < 0 then
    op, b, change = op == "+" and "-" or "+", { q = -b.q }, true
  end
  return { op = op, a = a, b = b, q = e.q, paren = e.paren }, change
end
T.textknown.arithSignCalculate = D.set("step;highlight;layout;gap;steps")
T.texts.arithSignCalculate = function(a, mm, F)
  local e = T.term.parse(a[1])
  if not e or not T.term.value(e) then warn("arithSignCalculate: Term '" .. tostring(a[1]) .. "' nicht lesbar") e = T.term.parse("-3-(-5)") T.term.value(e) end
  local L = { T.term.show(e, F, false, true) }
  local final = tex(e.q, F)
  while e.op do
    local r, change = resolve(e)
    e = change and r or T.term.once(e)
    if e.op and K.bool(mm.steps, true) then L[#L + 1] = T.term.show(e, F, false, true) end
  end
  if #L > 1 or L[1] ~= final then L[#L + 1] = K.bool(mm.gap, false) and "\\text{\\arithgap{" .. m(final) .. "}}" or final end
  if mm.layout == "lines" then
    for i = 1, #L do L[i] = (i == 1 and "&" or "={}&") .. L[i]:gsub("^%-", "{-}") end
    return "\\ensuremath{\\begin{aligned}[t]" .. table.concat(L, "\\\\") .. "\\end{aligned}}"
  end
  return "\\ensuremath{" .. table.concat(L, "=") .. "}"
end

T.known.arithSignPattern = "from;to;arrows;blank;gaps;seed;row height"
T.cmd.arithSignPattern = function(_, mm, C, a)
  local o, F = C.o, C.fmt
  local e = T.term.parse(a[1])
  if not (e and e.op == "*" and not e.a.op and not e.b.op) then
    warn("arithSignPattern: '" .. tostring(a[1]) .. "' nicht lesbar, erwartet wird ein Produkt wie 3*(-2)")
    e = T.term.parse("3*(-2)")
  end
  local p, q = e.a.q, e.b.q
  local from = opt(mm.from) or p
  local to = opt(mm.to) or -p
  local n = abs(val(from - to))
  if n > 20 or n ~= floor(n) or n == 0 then warn("arithSignPattern: from und to muessen sich um 1 bis 20 ganze Schritte unterscheiden") from, to, n = Q.new(3), Q.new(-3), 6 end
  local dir = val(to) < val(from) and -1 or 1
  local rows = {}
  for i = 0, floor(n) do local x = from + Q.new(dir * i) rows[i + 1] = { bracket(x, F):gsub("^%((.*)%)$", "%1"), x * q } end
  local G = K.bool(mm.blank, false) and T.pickgaps("all", 1, #rows) or mm.gaps and T.gapset(mm.gaps, mm.seed, #rows) or {}
  local h = R.num(mm["row height"], 0.6)
  local wl, wr, wb = 0, 0, T.width(bracket(q, F)) + 0.15
  for _, r in ipairs(rows) do wl = max(wl, T.width(r[1]) + 0.2) wr = max(wr, T.width(tex(r[2], F)) + 0.35) end
  local x1, x2 = wl + 0.3, wl + 0.3 + wb + 0.55 + wr
  for i, r in ipairs(rows) do
    local y = -(i - 1) * h
    o:stage(i)
    o:node("arith digit, anchor=base east", { wl, y }, m(r[1]))
    o:node("arith digit, anchor=base", { wl + 0.12, y }, "$\\cdot$")
    o:node("arith digit, anchor=base west", { wl + 0.22, y }, m(bracket(q, F)))
    o:node("arith digit, anchor=base", { x1 + wb + 0.1, y }, "$=$")
    if G[i] then o:rect("arith integer box", x2 - wr, y - 0.14, x2 + 0.05, y + 0.36) end
    if not G[i] or C.sol then o:node("arith digit, anchor=base east" .. (G[i] and ", arith solution" or ""), { x2, y }, m(tex(r[2], F))) end
    if i > 1 and K.bool(mm.arrows, true) then
      local v = rows[i][2] - rows[i - 1][2]
      local xa = x2 + 0.15
      o:emit(("\\draw[arith integer step] %s to[bend left=60] %s;"):format(pt(xa, y + h + 0.05), pt(xa, y + 0.15)))
      o:node("arith integer label, anchor=west", { xa + 0.24, y + h / 2 + 0.1 }, m(signed(v, F)))
      o:track(xa + 0.6 + T.width(signed(v, F)), y)
    end
  end
  o:track(0, 0.4) o:track(x2 + 0.1, -(#rows - 1) * h - 0.2)
end
end
