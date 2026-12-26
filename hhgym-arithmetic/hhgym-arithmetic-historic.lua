-- hhgym-arithmetic-historic.lua -- Rechnen frueher und anderswo: Abakus, Rechnen auf den Linien,
-- Napiersche Rechenstaebchen, Gittermultiplikation, Verdoppeln und Halbieren, Rechenschieber
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
local K, D, N, Q, R, warn = T.K, T.D, T.N, T.Q, T.R, T.warn
local max, min, floor, ceil = math.max, math.min, math.floor, math.ceil
local fmt = K.fmt
local function m(s) return "$" .. s .. "$" end
local function word(C, de, en) return C.lang == "de" and de or en end
local function texer(C) return function(n) return N.tex(N.parse(tostring(n)), { lang = C.lang, group = C.fmt.group }) end end
local function times(C) return C.lang == "de" and "\\cdot " or "\\times " end
local function box(s, on) return on and "\\arithgap{" .. m(s) .. "}" or m(s) end

local function circle(o, style, x, y, r)
  o:emit(("\\path[%s] (%s,%s) circle[radius=%s];"):format(style, fmt(x), fmt(y), fmt(r)))
  o:track(x - r, y - r) o:track(x + r, y + r)
end

-- natuerliche Zahl
local function natural(s, cmd, default, top)
  local z = T.number(s)
  local n = z.kind == "integer" and not z.neg and math.tointeger(tonumber(z.int))
  if not n or n > top then warn(cmd .. ": erwartet wird eine natuerliche Zahl bis " .. top) return default end
  return n
end
-- zwei natuerliche Zahlen mit Rechenzeichen
local function task(s, cmd, ops, default)
  s = tostring(s):gsub("\\cdot%s*", "*"):gsub("\\times%s*", "*"):gsub("·", "*"):gsub("\\div%s*", ":"):gsub("[/÷]", ":"):gsub("%s+", "")
  local a, op, b = s:match("^(%d+)([%*:])(%d+)$")
  a, b = math.tointeger(tonumber(a)), math.tointeger(tonumber(b))
  if not a or not b or not ops:find(op, 1, true) or a > 10 ^ 9 or b > 10 ^ 9 or a < 1 or b < 1 then
    warn(cmd .. ": '" .. s .. "' nicht lesbar, erwartet wird zum Beispiel " .. default)
    return task(default, cmd, ops, default)
  end
  return a, b, op
end
-- Zahl in ein Feld; verdeckt bleibt es leer oder zeigt die Loesung
local function put(C, st, p, s, hide)
  if not hide or C.sol then C.o:node(st .. (hide and ", arith solution" or ""), p, s) else C.o:track(p[1], p[2]) end
end

------------------------------------------------------------------------
-- Abakus
------------------------------------------------------------------------
-- oben: Zahl und Wert der oberen Kugeln, unten: Zahl der unteren Kugeln
local kinds = { soroban = { 1, 4 }, suanpan = { 2, 5 }, frame = { 0, 10 } }
T.known.arithAbacus = "kind;rods;size;digits;gap;blank"
T.cmd.arithAbacus = function(_, mm, C, a)
  local o = C.o
  local n = natural(a[1], "arithAbacus", 1759, 10 ^ 13)
  local kind = mm.kind or "soroban"
  if not kinds[kind] then warn("arithAbacus: kind ist soroban, suanpan oder frame") kind = "soroban" end
  local up, low = kinds[kind][1], kinds[kind][2]
  local s = tostring(n)
  local rods = max(#s, floor(R.num(mm.rods, max(#s, kind == "frame" and #s or 5))))
  local b = R.num(mm.size, 0.36)                       -- Hoehe einer Kugel
  local blank, gap = K.bool(mm.blank, false), K.bool(mm.gap, false)
  local digits = K.bool(mm.digits, true)
  s = ("0"):rep(rods - #s) .. s
  local first = rods - #tostring(n) + 1
  local function bead(x, y, w, h, on, hide)
    local st = "arith abacus bead"
    if on then st = st .. ", arith abacus active" .. (hide and ", arith abacus solution" or "") end
    o:rect(st, x - w / 2, y - h / 2, x + w / 2, y + h / 2)
  end
  if kind == "frame" then                              -- waagerechte Staebe, je zehn Kugeln
    local w, h = 0.8 * b, 1.1 * b
    local W, free = 0, 4 * b
    W = 10 * w + free
    for i = 1, rods do
      local y = -(i - 0.5) * h * 1.35
      local d = tonumber(s:sub(i, i))
      o:stage(1)
      o:line("arith abacus rod", { 0, y }, { W, y })
      o:stage(i >= first and i - first + 2 or 1)
      for k = 1, 10 do
        local on = k <= d and (not blank or C.sol)
        bead(on and (k - 0.5) * w or free + (k - 0.5) * w, y, 0.9 * w, h, on, blank)
      end
      if digits then
        if gap then o:node("arith abacus digit, anchor=west", { W + 0.3, y }, "\\arithgap{" .. m(d) .. "}") else o:node("arith abacus digit, anchor=west", { W + 0.3, y }, m(d)) end
        o:track(W + (gap and 1.4 or 0.7), y)
      end
    end
    o:stage(1)
    local yb = -rods * h * 1.35 - 0.1
    o:line("arith abacus frame", { 0, 0.1 }, { 0, yb }) o:line("arith abacus frame", { W, 0.1 }, { W, yb })
    return
  end
  local w = gap and max(1.6 * b, 1.05) or 1.6 * b      -- Abstand der Staebe
  local W = rods * w + 0.2 * b
  local top = (up + 1) * b                             -- Hoehe ueber dem Steg, eine Kugel Platz
  local bottom = -(low + 1.3) * b
  local bar = 0.3 * b
  o:rect("arith abacus back", 0, bottom, W, top + bar)
  for i = 1, rods do
    local x = (i - 0.5) * w + 0.1 * b
    local d = tonumber(s:sub(i, i))
    local u, v = d // 5, d % 5
    o:stage(1)
    o:line("arith abacus rod", { x, bottom }, { x, top + bar })
    o:stage(i >= first and i - first + 2 or 1)
    local vis = not blank or C.sol
    for k = 1, up do                                   -- k = 1 liegt am Steg
      local on = vis and k <= u
      bead(x, bar + (on and k - 0.5 or k + 0.5) * b, 1.3 * b, 0.86 * b, on, blank)
    end
    for k = 1, low do
      local on = vis and k <= v
      bead(x, -(on and k - 0.5 or k + 0.5) * b, 1.3 * b, 0.86 * b, on, blank)
    end
    if digits then
      local p = { x, bottom - 0.3 }
      if gap then o:node("arith abacus digit", p, "\\arithgap{" .. m(d) .. "}") else o:node("arith abacus digit", p, m(d)) end
      o:track(x, bottom - 0.55)
    end
  end
  o:stage(1)
  o:rect("arith abacus beam", 0, 0, W, bar)
  o:rect("arith abacus frame", 0, bottom, W, top + bar)
end

------------------------------------------------------------------------
-- Rechnen auf den Linien
------------------------------------------------------------------------
T.known.arithCountingBoard = "width;height;labels;values;blank;gap;statement"
T.cmd.arithCountingBoard = function(_, mm, C, a)
  local o, tex = C.o, texer(C)
  local parts = {}
  for x in tostring(a[1]):gmatch("[^%+]+") do parts[#parts + 1] = natural(x, "arithCountingBoard", 1759, 99999) end
  if #parts == 0 then parts = { 1759 } end
  local total, top = 0, 0
  for _, x in ipairs(parts) do total, top = total + x, max(top, x) end
  local lines = max(4, #tostring(top))
  local h, W = R.num(mm.height, 0.8), R.num(mm.width, 3)
  local labels, values = K.bool(mm.labels, true), K.bool(mm.values, false)
  local blank, gap = K.bool(mm.blank, false), K.bool(mm.gap, false)
  local roman = { "I", "X", "C", "M", "\\overline{X}" }
  local five = { "V", "L", "D", "\\overline{V}", "\\overline{L}" }
  local x0 = 0
  if labels then
    for i = 1, lines do
      local y = (i - 1) * h
      o:node("arith board label, anchor=east", { -0.15, y }, m(values and tex(math.tointeger(10 ^ (i - 1))) or "\\mathrm{" .. roman[i] .. "}"))
      if i < lines or top >= 5 * 10 ^ (lines - 1) then o:node("arith board label, arith board space, anchor=east", { -0.15, y + h / 2 }, m(values and tex(5 * math.tointeger(10 ^ (i - 1))) or "\\mathrm{" .. five[i] .. "}")) end
    end
    o:track(-0.3 - (values and T.width(tex(math.tointeger(10 ^ (lines - 1)))) or 0.4), 0)
  end
  local r = min(0.17, 0.21 * h)
  for c, n in ipairs(parts) do
    o:stage(1)
    for i = 1, lines do o:line("arith board line", { x0, (i - 1) * h }, { x0 + W, (i - 1) * h }) end
    if lines >= 4 then o:node("arith board cross", { x0 + 0.12, 3 * h }, m("\\times")) end   -- Merkzeichen der Tausenderlinie
    o:stage(c + 1)
    if not blank or C.sol then
      for i = 1, lines do
        local d = n // math.tointeger(10 ^ (i - 1)) % 10
        local st = "arith board counter" .. (blank and ", arith board solution" or "")
        for k = 1, d % 5 do circle(o, st, x0 + 0.2 * W + k * W * 0.16, (i - 1) * h, r) end
        if d >= 5 then circle(o, st, x0 + 0.2 * W + 2.5 * W * 0.16, (i - 0.5) * h, r) end
      end
    end
    o:node("arith board number", { x0 + W / 2, -0.55 }, box(tex(n), gap))
    o:track(x0 + W, -0.85) o:track(x0, (lines - 0.3) * h)
    if c < #parts then o:line("arith board divider", { x0 + W + 0.2, -0.2 }, { x0 + W + 0.2, (lines - 0.6) * h }) end
    x0 = x0 + W + 0.4
  end
  if K.bool(mm.statement, false) and #parts > 1 then
    o:stage(#parts + 2)
    local s = {}
    for i, n in ipairs(parts) do s[i] = tex(n) end
    o:node("arith historic text, anchor=north west", { 0, -0.95 }, m(table.concat(s, "+") .. "={}") .. box(tex(total), gap or blank))
    o:track(3, -1.5)
  end
end

------------------------------------------------------------------------
-- Napiersche Rechenstaebchen
------------------------------------------------------------------------
-- Feld mit Diagonale: Zehner links oben, Einer rechts unten
local function split(C, x, y, w, h, p, st, hide)
  local t, u = p // 10, p % 10
  put(C, st, { x + 0.28 * w, y - 0.3 * h }, m(t), hide)
  put(C, st, { x + 0.72 * w, y - 0.7 * h }, m(u), hide)
end
T.known.arithNapier = "cell;rows;highlight rows;results;blank;gap;statement"
T.cmd.arithNapier = function(_, mm, C, a)
  local o, tex = C.o, texer(C)
  local A, B
  if tostring(a[1]):find("^%s*%d+%s*$") then A = natural(a[1], "arithNapier", 347, 10 ^ 9) else A, B = task(a[1], "arithNapier", "*", "347*26") end
  local s = tostring(A)
  local c = R.num(mm.cell, 0.7)
  local used, order = {}, {}
  if B then
    local t = tostring(B)
    for i = #t, 1, -1 do local d = tonumber(t:sub(i, i)) if d > 0 then used[d] = true order[#order + 1] = { d = d, k = #t - i } end end
  end
  local list = {}
  for d = 1, 9 do if mm.rows ~= "used" or not B or used[d] then list[#list + 1] = d end end
  local mark = K.bool(mm["highlight rows"], true)
  local blank, gap = K.bool(mm.blank, false), K.bool(mm.gap, false)
  local results = K.bool(mm.results, true)
  local where = {}
  for r, d in ipairs(list) do where[d] = -r * c end
  local W, Hh = #s * (c + 0.06), -(#list + 1) * c
  for i = 0, #s do                                     -- Staebchen 0 ist die Leiste mit den Zeilen
    local x = i == 0 and -c - 0.1 or (i - 1) * (c + 0.06)
    o:rect("arith napier rod", x, Hh, x + c, 0)
    if i > 0 then
      local g = tonumber(s:sub(i, i))
      o:rect("arith napier head", x, -c, x + c, 0)
      o:node("arith napier digit", { x + c / 2, -c / 2 }, m(g))
      for _, d in ipairs(list) do
        local y = where[d]
        o:stage(1)
        o:line("arith napier line", { x, y }, { x + c, y })
        o:line("arith napier line", { x + c, y }, { x, y - c })
        split(C, x, y, c, c, g * d, "arith napier number", blank and (not B or used[d]))
      end
    else
      o:node("arith napier digit", { x + c / 2, -c / 2 }, m(times(C)))
      for _, d in ipairs(list) do
        o:line("arith napier line", { x, where[d] }, { x + c, where[d] })
        o:node("arith napier digit", { x + c / 2, where[d] - c / 2 }, m(d))
      end
    end
  end
  if not B then return end
  local seen, st = {}, 1
  for _, e in ipairs(order) do
    if not seen[e.d] then
      seen[e.d] = true
      st = st + 1
      o:stage(st)
      local y = where[e.d]
      if mark then o:rect("arith napier row", -c - 0.1, y - c, W - 0.06, y) end
      if results then
        local r = tex(A * e.d)
        o:node("arith napier result, anchor=west", { W + 0.1, y - c / 2 }, m("{}={}") .. box(r, gap or blank))
        o:track(W + 0.8 + T.width(r) * ((gap or blank) and 1.6 or 1), y - c / 2)
      end
    end
  end
  if K.bool(mm.statement, gap) then
    o:stage(st + 1)
    local t = {}
    for i, e in ipairs(order) do t[i] = tex(A * e.d * math.tointeger(10 ^ e.k)) end
    local l = tex(A) .. times(C) .. tex(B) .. "="
    if #t > 1 then l = l .. table.concat(t, "+") .. "=" end
    o:node("arith historic text, anchor=north west", { -c - 0.1, Hh - 0.15 }, m(l .. "{}") .. box(tex(A * B), gap or blank))
    o:track(-c + T.width(l .. tex(A * B)) + 0.4, Hh - 0.7)
  end
end

------------------------------------------------------------------------
-- Gittermultiplikation
------------------------------------------------------------------------
T.known.arithLattice = "cell;carries;blank;gaps;seed;gap;statement"
T.cmd.arithLattice = function(_, mm, C, a)
  local o, tex = C.o, texer(C)
  local A, B = task(a[1], "arithLattice", "*", "347*26")
  local s, t = tostring(A), tostring(B)
  local n, k = #s, #t
  local c = R.num(mm.cell, 0.9)
  local W, H = n * c, -k * c
  local blank, gap = K.bool(mm.blank, false), K.bool(mm.gap, false)
  local G = mm.gaps and T.gapset(mm.gaps, mm.seed, n * k) or {}
  local sums = {}                                      -- Diagonale j von rechts unten
  for j = 0, n + k - 1 do sums[j] = 0 end
  o:stage(1)
  for i = 1, n do o:node("arith lattice factor", { (i - 0.5) * c, 0.28 }, m(s:sub(i, i))) end
  for r = 1, k do o:node("arith lattice factor", { W + 0.28, -(r - 0.5) * c }, m(t:sub(r, r))) end
  o:track(W + 0.5, 0.5)
  local st = 1
  for r = 1, k do
    for i = 1, n do
      st = st + 1
      local p = tonumber(s:sub(i, i)) * tonumber(t:sub(r, r))
      local x, y = (i - 1) * c, -(r - 1) * c
      local j = (n - i) + (k - r)
      sums[j], sums[j + 1] = sums[j] + p % 10, sums[j + 1] + p // 10
      o:stage(1)
      o:line("arith lattice diagonal", { x + c, y }, { x, y - c })
      o:stage(st)
      split(C, x, y, c, c, p, "arith lattice number", blank or G[(r - 1) * n + i])
    end
  end
  o:stage(1)
  for i = 1, n do o:line("arith lattice diagonal", { (i - 1) * c, H }, { (i - 1) * c - 0.4 * c, H - 0.4 * c }) end
  for r = 1, k - 1 do o:line("arith lattice diagonal", { 0, -r * c }, { -0.4 * c, -r * c - 0.4 * c }) end
  for i = 1, n - 1 do o:line("arith lattice line", { i * c, 0 }, { i * c, H }) end
  for r = 1, k - 1 do o:line("arith lattice line", { 0, -r * c }, { W, -r * c }) end
  o:rect("arith lattice frame", 0, H, W, 0)
  -- Ergebnis an den Enden der Diagonalen
  local carry = 0
  local show = K.bool(mm.carries, true)
  local digits = #tostring(A * B)
  for j = 0, n + k - 1 do
    o:stage(st + j + 1)
    local v = sums[j] + carry
    local p = j < n and { (n - j - 0.5) * c - 0.12 * c, H - 0.32 * c } or { -0.3 * c, -(k - (j - n) - 0.5) * c + 0.02 }
    if j < digits then
      put(C, "arith lattice result", p, m(v % 10), blank or gap)
      if (blank or gap) then o:rect("arith lattice gap", p[1] - 0.15, p[2] - 0.18, p[1] + 0.15, p[2] + 0.18) end
    end
    carry = v // 10
    if carry > 0 and show and j + 1 < digits then      -- Uebertrag an der naechsten Diagonale
      local q = j + 1 < n and { (n - j - 1.5) * c + 0.27 * c, H - 0.2 * c } or { -0.12 * c, -(k - (j + 1 - n) - 0.5) * c + 0.34 * c }
      put(C, "arith lattice carry", q, m(carry), blank or gap)
    end
  end
  o:track(-0.75 * c, H - 0.6 * c)
  if K.bool(mm.statement, false) then
    o:stage(st + n + k + 1)
    local l = tex(A) .. times(C) .. tex(B) .. "="
    o:node("arith historic text, anchor=north west", { 0, H - 0.75 * c }, m(l .. "{}") .. box(tex(A * B), blank or gap))
    o:track(T.width(l .. tex(A * B)) + 0.3, H - 0.75 * c - 0.55)
  end
end

------------------------------------------------------------------------
-- Verdoppeln (aegyptisch) und Halbieren
------------------------------------------------------------------------
T.known.arithDoubling = "method;blank;gaps;seed;gap;statement;row height"
T.cmd.arithDoubling = function(_, mm, C, a)
  local o, tex = C.o, texer(C)
  local A, B, op = task(a[1], "arithDoubling", "*:", "13*24")
  local halve = mm.method == "halving"
  if mm.method and not halve and mm.method ~= "doubling" then warn("arithDoubling: method ist doubling oder halving") end
  if halve and op == ":" then warn("arithDoubling: halving gibt es nur beim Multiplizieren") halve = false end
  local L = {}
  local rest, sum, count = 0, 0, 0
  if op == "*" then
    local x, y, p = A, B, 1
    while x > 0 do
      L[#L + 1] = { halve and x or p, y, x % 2 == 1 }
      if x % 2 == 1 then sum = sum + y end
      x, y, p = x // 2, 2 * y, 2 * p
    end
    count = A
  else
    local y, p = B, 1
    while y <= A do L[#L + 1] = { p, y } y, p = 2 * y, 2 * p end
    if #L == 0 then L[1] = { 1, B } end
    rest = A
    for i = #L, 1, -1 do if L[i][2] <= rest then L[i][3] = true rest = rest - L[i][2] sum = sum + L[i][2] count = count + L[i][1] end end
  end
  local h = R.num(mm["row height"], 0.55)
  local w1, w2 = T.width(tex(count)), T.width(tex(sum))
  for _, e in ipairs(L) do w1, w2 = max(w1, T.width(tex(e[1]))), max(w2, T.width(tex(e[2]))) end
  w1, w2 = max(w1 + 0.35, 0.8), max(w2 + 0.4, 0.9)
  local xm, x2 = 0.45, 0.45 + w1
  local W = x2 + w2 + 0.1
  local blank, gap = K.bool(mm.blank, false), K.bool(mm.gap, false)
  local G = mm.gaps and T.gapset(mm.gaps, mm.seed, 2 * #L - 2) or {}
  for i, e in ipairs(L) do
    local y = -(i - 0.5) * h
    o:stage(i)
    put(C, "arith doubling number, anchor=east", { x2 - 0.12, y }, m(tex(e[1])), i > 1 and (blank or G[2 * i - 3]))
    put(C, "arith doubling number, anchor=east", { x2 + w2 - 0.1, y }, m(tex(e[2])), i > 1 and (blank or G[2 * i - 2]))
    o:stage(#L + 1)
    if e[3] then
      if not halve and (not blank or C.sol) then o:node("arith doubling mark" .. (blank and ", arith solution" or ""), { xm / 2, y }, m("\\ast")) end
    elseif halve and (not blank or C.sol) then o:line("arith doubling strike", { xm + 0.05, y }, { W - 0.05, y }) end
  end
  o:stage(1)
  o:line("arith table", { x2, 0 }, { x2, -#L * h })
  local yl = -#L * h
  o:line("arith table frame", { xm - 0.05, 0 }, { W, 0 })
  o:track(0, 0)
  o:stage(#L + 2)
  o:line("arith table frame", { xm - 0.05, yl }, { W, yl })
  local hide = blank or gap
  if not halve then put(C, "arith doubling number, anchor=east", { x2 - 0.12, yl - h / 2 }, m(tex(count)), op == ":" and hide) end
  put(C, "arith doubling number, anchor=east", { x2 + w2 - 0.1, yl - h / 2 }, m(tex(sum)), hide)
  o:track(0, yl - h)
  if K.bool(mm.statement, false) then
    o:stage(#L + 3)
    local l, r
    if op == "*" then l, r = tex(A) .. times(C) .. tex(B) .. "=", tex(A * B)
    else l, r = tex(A) .. (C.lang == "de" and "\\mathbin{:}" or "\\div ") .. tex(B) .. "=", tex(count) .. (rest > 0 and "\\;\\text{R}\\;" .. tex(rest) or "") end
    o:node("arith historic text, anchor=north west", { xm - 0.05, yl - h - 0.12 }, m(l .. "{}") .. box(r, hide))
    o:track(xm + T.width(l .. r) + 0.4, yl - h - 0.65)
  end
end

------------------------------------------------------------------------
-- Rechenschieber
------------------------------------------------------------------------
local function lg(x) return math.log(x, 10) end
-- Skala von 1 bis 10 (rep = 2: zwei Dekaden) ab x0; dir = Richtung der Striche
local function scale(o, x0, y, W, dir, dec, st)
  local w = W / dec
  for k = 0, dec - 1 do
    for d = 1, 9 do
      local step = 1
      for _, q in ipairs { 0.5, 0.2, 0.1, 0.05, 0.02 } do if w * lg((d + 1) / (d + 1 - q)) >= 0.075 then step = q end end
      local n = floor(1 / step + 0.5)
      for i = 0, n - 1 do
        local v = d + i * step
        local x = x0 + (k + lg(v)) * w
        local big, mid = i == 0, 2 * i == n
        local tenth = step < 0.1 and math.abs(v * 10 - floor(v * 10 + 0.5)) < 1e-6
        o:line("arith slide tick", { x, y }, { x, y + dir * (big and 0.26 or mid and 0.2 or tenth and 0.15 or 0.1) })
      end
      o:node("arith slide number, anchor=" .. (dir > 0 and "south" or "north"), { x0 + (k + lg(d)) * w, y + dir * 0.27 }, m(d))
    end
  end
  o:line("arith slide tick", { x0 + W, y }, { x0 + W, y + dir * 0.26 })
  o:node("arith slide number, anchor=" .. (dir > 0 and "south" or "north"), { x0 + W, y + dir * 0.27 }, m(1))
end
local function mantissa(x)
  local e = floor(lg(x) + 1e-12)
  local v = x / 10 ^ e
  if v >= 10 - 1e-9 then v, e = v / 10, e + 1 end
  return v, e
end
T.known.arithSlideRule = "width;slide;cursor;marks;gap;statement;digits"
T.cmd.arithSlideRule = function(_, mm, C, a)
  local o = C.o
  local s = tostring(a[1]):gsub("\\cdot%s*", "*"):gsub("\\times%s*", "*"):gsub("\\div%s*", ":"):gsub("/", ":"):gsub("%s+", "")
  local x, op, y = s:match("^([%d%.,]+)([%*:])([%d%.,]+)$")
  if not x then x, op = s:match("^([%d%.,]+)(%^)2$") end
  if not x then x = s:match("^sqrt%(?([%d%.,]+)%)?$") op = x and "r" end
  local zx, zy = x and T.number(x), y and T.number(y)
  if not zx or Q.value(zx.q) <= 0 or y and Q.value(zy.q) <= 0 then
    warn("arithSlideRule: '" .. s .. "' nicht lesbar, erwartet wird a*b, a:b, a^2 oder sqrt(a)")
    zx, zy, op = N.parse("2"), N.parse("3"), "*"
  end
  local W = R.num(mm.width, 8)
  local part = max(0, min(1, R.num(mm.slide, 1)))
  local vx, vy = Q.value(zx.q), zy and Q.value(zy.q)
  local square = op == "^" or op == "r"
  local shift, hair, res = 0, 0, nil                   -- Verschiebung der Zunge, Lage des Laeufers, Ergebnis
  local mx = mantissa(vx)
  local my = vy and mantissa(vy)
  if op == "*" then
    res = vx * vy
    shift = lg(mx)
    if mx * my > 10 + 1e-9 then shift = shift - 1 end
    hair = lg(mx * my) % 1
    if math.abs(mx * my - 10) < 1e-9 then hair = 1 end
  elseif op == ":" then
    res = vx / vy
    shift = lg(mx) - lg(my)
    hair = lg(mx)
  elseif op == "^" then res = vx * vx hair = lg(mx)
  else
    res = math.sqrt(vx)
    hair = lg(mantissa(res))
  end
  local hs, hb = 0.95, 0.62                            -- Hoehe von Zunge und Koerper
  local off = shift * W * part
  local over = 0.35
  -- Koerper mit D unten; A oben nur beim Quadrieren
  o:rect("arith slide body", -over, -hb - (square and 0 or 0), W + over, 0)
  o:rect("arith slide body", -over, hs, W + over, hs + (square and hb or 0.22))
  scale(o, 0, 0, W, -1, 1)
  o:node("arith slide name", { -over - 0.22, -hb / 2 }, m("D"))
  if square then
    scale(o, 0, hs, W, 1, 2)
    o:node("arith slide name", { -over - 0.22, hs + hb / 2 }, m("A"))
  end
  o:rect("arith slide tongue", off - over, 0, off + W + over, hs)
  scale(o, off, 0, W, 1, 1)
  o:node("arith slide name", { off + W + over + 0.22, hs / 2 }, m("C"))
  o:track(-over - 0.4, -hb) o:track(off + W + over + 0.4, hs)
  o:track(off - over, hs)
  -- Ablesen
  local digits = max(1, floor(R.num(mm.digits, 3)))
  local function rounded(v)                            -- auf digits geltende Stellen
    local e = floor(lg(v) + 1e-12)
    local k = digits - 1 - e
    local t = floor(v * 10 ^ k + 0.5) / 10 ^ k
    local r = k > 0 and ("%." .. k .. "f"):format(t):gsub("0+$", ""):gsub("%.$", "") or ("%d"):format(floor(t + 0.5))
    return r, math.abs(t - v) < 1e-9 * v
  end
  local function tex(v) return N.tex(N.parse((rounded(v))), { lang = C.lang, group = C.fmt.group }) end
  local given = function(z) return N.tex(z, { lang = C.lang, group = C.fmt.group, format = "decimal" }) end
  local gap = K.bool(mm.gap, false)
  local ymax, ymin = hs + (square and hb or 0.22), -hb
  local function mark(px, py, v, up, hide)             -- Marke auf einer Skala, Zahl ausserhalb
    circle(o, "arith slide mark" .. (hide and ", arith slide mark result" or ""), px, py, 0.06)
    local yy = up and ymax + 0.12 or ymin - 0.12
    o:node("arith slide reading" .. (hide and ", arith slide result" or "") .. ", anchor=" .. (up and "south" or "north"), { px, yy }, hide and gap and "\\arithgap{" .. m(v) .. "}" or m(v))
    o:track(px, yy + (up and 0.45 or -0.45))
  end
  local function dig(v) return tex((mantissa(v))) end
  local xh = hair * W
  if part >= 1 and K.bool(mm.marks, true) then
    if op == "*" then
      local one = shift < 0 and mx * my > 10 + 1e-9 and off + W or off
      o:stage(2) mark(one, 0, dig(vx), false)
      o:stage(3) mark(off + lg(my) * W, 0, dig(vy), true)
      o:stage(4) mark(xh, 0, dig(res), false, true)
    elseif op == ":" then
      local one = shift < 0 and off + W or off
      o:stage(2) mark(xh, 0, dig(vx), false)
      o:stage(3) mark(off + lg(my) * W, 0, dig(vy), true)
      o:stage(4) mark(one, 0, dig(res), false, true)
    else
      local xa = (lg(op == "^" and mx * mx or (function() local r = mantissa(res) return r * r end)())) / 2 * W
      if op == "^" then o:stage(2) mark(xh, 0, dig(vx), false) o:stage(3) mark(xa, hs, dig(res), true, true)
      else o:stage(2) mark(xa, hs, dig(vx), true) o:stage(3) mark(xh, 0, dig(res), false, true) end
    end
  end
  if K.bool(mm.cursor, true) and part >= 1 then
    o:stage(3)
    o:rect("arith slide cursor", xh - 0.3, ymin - 0.05, xh + 0.3, ymax + 0.05)
    o:line("arith slide hair", { xh, ymin - 0.05 }, { xh, ymax + 0.05 })
  end
  if K.bool(mm.statement, false) then
    o:stage(5)
    local _, exact = rounded(res)
    local l = op == "*" and given(zx) .. times(C) .. given(zy) or op == ":" and given(zx) .. (C.lang == "de" and "\\mathbin{:}" or "\\div ") .. given(zy)
      or op == "^" and given(zx) .. "^{2}" or "\\sqrt{" .. given(zx) .. "}"
    o:node("arith historic text, anchor=north west", { 0, ymin - 0.7 }, m(l .. (exact and "=" or "\\approx ") .. "{}") .. box(tex(res), gap))
    o:track(3, ymin - 1.25)
  end
end

------------------------------------------------------------------------
-- Zahlschriften: aegyptisch, babylonisch, Maya
------------------------------------------------------------------------
-- Zeichen in der Einheitshoehe 1: Breite, Pfade {stil, pfad}
local glyph = "arith glyph"
local egypt = {
  [0] = { 0.2, { { glyph, "(0.1,0) -- (0.1,0.9)" } } },
  { 0.6, { { glyph, "(0.08,0) -- (0.08,0.6) arc[start angle=180, end angle=0, radius=0.22] -- (0.52,0)" } } },
  { 0.62, { { glyph, "(0.12,0) .. controls (0.05,0.3) and (0,0.95) .. (0.32,0.92) .. controls (0.62,0.88) and (0.6,0.45) .. (0.36,0.46) .. controls (0.2,0.48) and (0.2,0.76) .. (0.34,0.76) .. controls (0.42,0.76) and (0.44,0.66) .. (0.37,0.63)" } } },
  { 0.66, { { glyph, "(0.1,0) -- (0.56,0) (0.33,0) -- (0.33,0.5) (0.33,0.5) .. controls (0.1,0.55) and (0.05,0.75) .. (0.04,0.92) -- (0.2,0.78) -- (0.33,0.95) -- (0.46,0.78) -- (0.62,0.92) .. controls (0.61,0.75) and (0.56,0.55) .. (0.33,0.5) (0.33,0.2) -- (0.55,0.36)" } } },
  { 0.42, { { glyph, "(0.08,0) -- (0.08,0.6) .. controls (0.09,0.85) and (0.25,0.95) .. (0.37,0.88) .. controls (0.36,0.75) and (0.25,0.78) .. (0.25,0.58) -- (0.25,0) -- cycle" } } },
  { 0.8, { { glyph, "(0.72,0.55) .. controls (0.75,0.85) and (0.4,0.9) .. (0.36,0.62) .. controls (0.3,0.4) and (0.15,0.45) .. (0.04,0.15) .. controls (0.25,0.3) and (0.35,0.3) .. (0.45,0.38) .. controls (0.6,0.38) and (0.7,0.42) .. (0.72,0.55) (0.48,0.39) -- (0.46,0.1) -- (0.56,0.1) (0.6,0.68) circle[radius=0.03]" } } },
  { 0.8, { { glyph, "(0.4,0.8) circle[radius=0.1] (0.4,0.7) -- (0.38,0.32) (0.39,0.6) -- (0.14,0.66) -- (0.06,0.95) (0.39,0.6) -- (0.64,0.66) -- (0.74,0.95) (0.38,0.32) -- (0.66,0.3) -- (0.6,0) -- (0.72,0) (0.38,0.32) -- (0.18,0.1) -- (0.56,0.04)" } } },
}
local wedge = "arith wedge"
local one = { 0.42, { { wedge, "(0,1) -- (0.38,1) -- (0.23,0.68) -- (0.21,0) -- (0.17,0) -- (0.15,0.68) -- cycle" } } }
local ten = { 0.5, { { wedge, "(0,0.5) -- (0.46,0.98) -- (0.28,0.5) -- (0.46,0.02) -- cycle" } } }
local none = { 0.6, { { wedge, "(0,0.9) -- (0.2,1) -- (0.2,0.72) -- (0.38,0.1) -- (0.12,0.66) -- cycle (0.22,0.9) -- (0.42,1) -- (0.42,0.72) -- (0.6,0.1) -- (0.34,0.66) -- cycle" } } }
local function sign(o, g, x, y, h, red)
  for _, p in ipairs(g[2]) do o:emit(("\\path[%s%s, shift={(%s,%s)}, scale=%s] %s;"):format(p[1], red and ", " .. p[1] .. " solution" or "", fmt(x), fmt(y), fmt(h), p[2])) end
  o:track(x, y) o:track(x + g[1] * h, y + h)
end
-- d gleiche Zeichen in Reihen; liefert die Breite
local function bundle(o, g, d, x, H, rows, red)
  local r = #rows
  local h = r == 1 and H or 0.92 * H / r
  local w = 0
  for _, k in ipairs(rows) do w = max(w, k * g[1] * h) end
  for i, k in ipairs(rows) do for j = 1, k do sign(o, g, x + (j - 1) * g[1] * h, (r - i) * H / r, h, red) end end
  return w
end
local function pack(d, most)                 -- 7 -> 4, 3;  9 -> 3, 3, 3
  if d <= most then return { d } end
  if d == 9 then return { 3, 3, 3 } end
  return { ceil(d / 2), d // 2 }
end
local function threes(d) local L = {} while d > 0 do L[#L + 1] = min(3, d) d = d - 3 end return L end
T.known.arithNumeral = "system;size;number;places;blank;gap;statement"
T.cmd.arithNumeral = function(_, mm, C, a)
  local o, tex = C.o, texer(C)
  local sys = mm.system or "egyptian"
  if sys ~= "egyptian" and sys ~= "babylonian" and sys ~= "maya" then warn("arithNumeral: system ist egyptian, babylonian oder maya") sys = "egyptian" end
  local n = natural(a[1], "arithNumeral", 1234, sys == "egyptian" and 9999999 or 10 ^ 12)
  if n == 0 and sys == "egyptian" then warn("arithNumeral: aegyptische Zahlen haben keine Null") n = 1234 end
  local H = R.num(mm.size, sys == "maya" and 0.5 or 0.8)
  local blank, gap = K.bool(mm.blank, false), K.bool(mm.gap, false)
  local places = K.bool(mm.places, false)
  local draw = not blank or C.sol
  local W, low, st, S = 0, 0, 1, {}
  local function limit(x) if blank and not C.sol then o:track(x, H) end end
  if sys == "egyptian" then
    local s = tostring(n)
    for i = 1, #s do
      local d, k = tonumber(s:sub(i, i)), #s - i
      if d > 0 then
        o:stage(st) st = st + 1
        local rows = pack(d, 3)
        local w = (function() local h = #rows == 1 and H or 0.92 * H / #rows return rows[1] * egypt[k][1] * h end)()
        if draw then bundle(o, egypt[k], d, W, H, rows, blank) end
        if places then o:node("arith numeral place", { W + w / 2, -0.25 }, m(tex(d * math.tointeger(10 ^ k)))) end
        S[#S + 1] = tex(d * math.tointeger(10 ^ k))
        W = W + max(w, places and T.width(S[#S]) * 0.85 or 0) + 0.18
      end
    end
    W = W - 0.18
    if places then low = -0.45 end
  else
    local b = sys == "maya" and 20 or 60
    local L, x = {}, n
    repeat table.insert(L, 1, x % b) x = x // b until x == 0
    for i, d in ipairs(L) do
      local v = math.tointeger(b ^ (#L - i))
      S[i] = v == 1 and tex(d) or tex(d) .. times(C) .. tex(v)
    end
    if sys == "babylonian" then
      for i, d in ipairs(L) do
        o:stage(st) st = st + 1
        local x0 = W
        local t, u = d // 10, d % 10
        local rt, ru = threes(t), threes(u)
        local function wide(g, rows) return #rows == 0 and 0 or rows[1] * g[1] * (#rows == 1 and H or 0.92 * H / #rows) end
        local wt, wu = wide(ten, rt), wide(one, ru)
        if draw then
          if d == 0 then sign(o, none, W, 0.1 * H, 0.8 * H, blank) end
          if t > 0 then bundle(o, ten, t, W, H, rt, blank) end
          if u > 0 then bundle(o, one, u, W + wt, H, ru, blank) end
        end
        W = W + max(d == 0 and 0.5 * H or wt + wu, 0.4)
        if places then
          o:node("arith numeral place", { (x0 + W) / 2, -0.25 }, m(d))
          o:track(W, -0.45)
        end
        W = W + 0.4
      end
      W = W - 0.4
      if places then low = -0.45 end
    else
      W = 2.1 * H
      local r = 0.13 * H
      local y = 0
      for i = #L, 1, -1 do                    -- Einer unten
        local d = L[i]
        local bars, pts = d // 5, d % 5
        local y0 = y
        o:stage(#L - i + 1)
        if d == 0 then
          if draw then
            local red = blank and ", arith glyph solution" or ""
            o:emit(("\\path[arith glyph%s, shift={(%s,%s)}, scale=%s] (0,0) .. controls (0.3,0.42) and (1.1,0.42) .. (1.4,0) .. controls (1.1,-0.42) and (0.3,-0.42) .. (0,0) (0.35,0.02) .. controls (0.5,0.14) .. (0.6,0.28) (0.65,-0.05) .. controls (0.8,0.1) .. (0.85,0.28) (0.95,-0.05) .. controls (1.05,0.05) .. (1.1,0.18);"):format(red, fmt(W / 2 - 0.7 * H), fmt(y + 0.35 * H), fmt(H)))
          end
          y = y + 0.7 * H
        else
          for _ = 1, bars do
            if draw then o:rect("arith maya bar" .. (blank and ", arith wedge solution" or ""), 0.1 * H, y + 0.04 * H, W - 0.1 * H, y + 0.26 * H) end
            y = y + 0.34 * H
          end
          if pts > 0 then
            for k = 1, pts do if draw then circle(o, "arith maya dot" .. (blank and ", arith wedge solution" or ""), W / 2 + (k - (pts + 1) / 2) * 0.45 * H, y + r + 0.04 * H, r) end end
            y = y + 0.36 * H
          end
        end
        if places then o:node("arith numeral place, anchor=west", { W + 0.1, (y0 + y) / 2 }, m(S[i])) o:track(W + 0.2 + T.width(S[i]), y) end
        o:track(0, y) o:track(W, y)
        if i > 1 then if draw then o:line("arith numeral separator", { 0, y + 0.12 * H }, { W, y + 0.12 * H }) end y = y + 0.24 * H end
      end
      st = #L + 1
    end
  end
  if blank and not C.sol and sys ~= "maya" then limit(W) end
  if blank then o:stage(1) o:rect("arith numeral box", -0.1, -0.1, W + 0.1, (sys == "maya" and o.bb[4] or H) + 0.1) end
  o:stage(st)
  low = low - 0.15
  if K.bool(mm.number, true) then
    o:node("arith numeral number, anchor=north", { W / 2, low }, box(tex(n), gap))
    o:track(W / 2 - T.width(tex(n)) / 2, low - 0.4) o:track(W / 2 + T.width(tex(n)) / 2, low - 0.4)
    low = low - 0.45
  end
  if K.bool(mm.statement, false) and #S > 0 then
    o:stage(st + 1)
    local l = table.concat(S, "+")
    o:node("arith historic text, anchor=north west", { 0, low - 0.1 }, m(l .. "={}") .. box(tex(n), gap))
    o:track(T.width(l .. tex(n)) + 0.5, low - 0.6)
  end
end

-- aegyptische Stammbrueche: immer den groessten moeglichen Stammbruch abspalten
T.textknown.arithEgyptianFraction = D.set("equation;gap;layout;step;highlight")
T.texts.arithEgyptianFraction = function(a, mm, F, lang)
  local z = T.number(a[1])
  local q = z.q
  if z.neg or not Q.exact(q) or Q.cmp(q, 0) <= 0 then warn("arithEgyptianFraction: erwartet wird ein positiver Bruch") q = Q.new(5, 7) end
  local function t(v) return N.tex(N.parse(tostring(v)), { lang = lang, group = F.group }) end
  local function f(v) return v.d == 1 and t(v.n) or "\\frac{" .. t(v.n) .. "}{" .. t(v.d) .. "}" end
  local L, lines, r = {}, {}, q
  if r.n >= r.d and r.d > 1 then
    local w = Q.new(r.n // r.d)
    L[1] = w
    lines[1] = f(r) .. "&=" .. f(w) .. "+" .. f(r - w)
    r = r - w
  end
  while r.n > 1 do
    local d = r.d // r.n + (r.d % r.n > 0 and 1 or 0)
    local u = Q.new(1, d)
    local s = d < 3e9 and r.d < 3e9 and r - u
    if not s or not Q.exact(s) then warn("arithEgyptianFraction: die Nenner werden zu gross") L[#L + 1] = false break end
    lines[#lines + 1] = f(r) .. "&=" .. f(u) .. "+" .. f(s)
    L[#L + 1], r = u, s
  end
  if L[#L] ~= false then L[#L + 1] = r else L[#L] = nil L.open = true end
  local S = {}
  for i, u in ipairs(L) do S[i] = f(u) end
  local s = table.concat(S, "+") .. (L.open and "+\\dots" or "")
  if K.bool(mm.gap, false) then s = "\\arithgap{" .. m(s) .. "}" end
  if mm.layout == "lines" and #lines > 1 then
    lines[#lines + 1] = f(q) .. "&=" .. s
    return "\\ensuremath{\\begin{aligned}[t]" .. table.concat(lines, "\\\\") .. "\\end{aligned}}"
  end
  return "\\ensuremath{" .. (K.bool(mm.equation, true) and f(q) .. "=" or "") .. s .. "}"
end
end
