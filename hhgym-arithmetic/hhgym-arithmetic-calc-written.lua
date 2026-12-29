-- hhgym-arithmetic-calc-written.lua -- schriftliches Rechnen: jede Ziffer mit Ort, Uebertrag und Schritt
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local W = require('hhgym-arithmetic-calc-written')
--   op, L = W.parse("5032-1768")       op = + | - | * | :, L = Zahlen als {int=, frac=}; nil, Fehlertext
--   op, L = W.parse("1F+A3", 16)       Zahlen zur Basis 2 bis 36, Ziffern 0-9A-Z
--   S = W.build(op, L, o)              Schema; o = {method=complement|regroup, order=high|low, layout=,
--                                      zeros=, pad=, remainder=, digits=, base=10, err={kind=, pick=}}
--                                      single=true: Teilprodukte Ziffer fuer Ziffer, Division in Teilschritten
--                                      (gebrochene stage-Werte; es zaehlt nur ihre Reihenfolge)
--       S.cells   {r=, c=, t=, kind=digit|carry|zero|sign|new, stage=, given=, num=, pos=, struck=}
--       S.commas  {r=, c=}  Komma am rechten Rand der Zelle;  S.lines {r=, c1=, c2=}  Strich unter Zeile r
--       S.small   [r] = true: Zeile der Uebertragsziffern;  S.over  Periode {r=, c1=, c2=}
--       S.result  Ergebnis {int=, frac=, rep=}, S.rest, S.open;  S.steps, S.wrong (Ort des Fehlers)
--       Spalten: c = 0 ist die letzte Stelle, links davon negativ (Division: c = 0 erste Stelle)
--   W.blots(op, L, o, n, rng)          n Zellen, deren Ziffern sich eindeutig zurueckschliessen lassen
local W = {}
local K = require("hhgym-base")
local N = require("hhgym-arithmetic-calc-numerals")
local trim, rep, max, min = K.trim, string.rep, math.max, math.min

------------------------------------------------------------------------
-- Aufgabe lesen
------------------------------------------------------------------------
local base = 10                  -- Basis der laufenden Rechnung, gesetzt von W.build
local function char(v) return v < 10 and tostring(v) or string.char(55 + v) end
local function val(c) return tonumber(c, 36) end
local function str(n)            -- natuerliche Zahl zur Basis
  if base == 10 then return tostring(n) end
  local t = ""
  repeat t = char(n % base) .. t; n = n // base until n == 0
  return t
end

function W.parse(s, b)
  local t = K.stripbraces(tostring(s)):gsub("%$", ""):gsub("\\cdot%s*", "*"):gsub("\\times%s*", "*"):gsub("·", "*")
    :gsub("−", "-"):gsub("÷", ":"):gsub("/", ":"):gsub("{([,:])}", "%1"):gsub("\\,", ""):gsub("%s+", "")
  local op = t:match("[%+%-%*:]")
  if not op then return nil, "Aufgabe '" .. tostring(s) .. "': es fehlt ein Rechenzeichen + - * :" end
  local L = {}
  for x in (t .. op):gmatch("(.-)%" .. op) do
    local z
    if b and b ~= 10 then
      local u, v = x:upper():match("^(%w*)[%.,]?(%w*)$")
      if u and u .. v ~= "" then
        for c in (u .. v):gmatch(".") do if val(c) >= b then return nil, "'" .. c .. "' ist keine Ziffer zur Basis " .. b end end
        u = u:gsub("^0+", "")
        z = { int = u == "" and "0" or u, frac = v }
      end
    else z = x:match("^%d*[%.,]?%d*$") and x:find("%d") and N.parse(x, true) end
    if not z then return nil, "Aufgabe '" .. tostring(s) .. "' nicht lesbar" end
    L[#L + 1] = { int = z.int, frac = z.frac }
  end
  if #L < 2 or #L > 2 and (op == "*" or op == ":") then return nil, "Aufgabe '" .. tostring(s) .. "': erwartet werden zwei Zahlen" end
  return op, L
end
local function digits(s) local L = {} for c in s:gmatch("%w") do L[#L + 1] = val(c) end return L end
local function strip(s) s = s:gsub("^0+", "") return s == "" and "0" or s end
local function less(a, b) a, b = strip(a), strip(b) if #a ~= #b then return #a < #b end return a < b end
local function split(s, f)       -- Ziffernfolge mit f Stellen nach dem Komma
  if #s <= f then s = rep("0", f + 1 - #s) .. s end
  local int, frac = strip(s:sub(1, #s - f)), s:sub(#s - f + 1)
  return { int = int, frac = frac, rep = "" }
end
W.split = split

local function sheet()
  local S = { cells = {}, commas = {}, lines = {}, small = {}, steps = 1 }
  function S.put(r, c, t, kind, stage, more)
    local x = more or {}
    x.r, x.c, x.t, x.kind, x.stage = r, c, math.type(t) == "integer" and str(t) or tostring(t), kind or "digit", stage or 1
    S.cells[#S.cells + 1] = x
    S.steps = max(S.steps, x.stage)
    return x
  end
  -- Zahl, letzte Ziffer in Spalte c; f Stellen nach dem Komma
  function S.number(r, c, s, f, stage, num, zeros)
    for i = 1, #s do
      local pad = zeros and i > #s - zeros
      S.put(r, c - #s + i, s:sub(i, i), pad and "zero" or "digit", stage, { given = num ~= nil, num = not pad and num or nil, pos = i })
    end
    if f and f > 0 then S.commas[#S.commas + 1] = { r = r, c = c - f, stage = stage or 1, given = num ~= nil } end
  end
  return S
end
-- waehlt aus einer Liste moeglicher Fehlerstellen
local function choose(L, pick) if #L == 0 then return nil end return L[(pick or 0) % #L + 1] end

------------------------------------------------------------------------
-- Addition und Subtraktion
------------------------------------------------------------------------
local function columns(L)
  local f, h = 0, 1
  for _, z in ipairs(L) do f, h = max(f, #z.frac), max(h, #z.int) end
  local A = {}
  for i, z in ipairs(L) do
    local s = z.int .. z.frac .. rep("0", f - #z.frac)
    local d = digits(s)
    A[i] = function(j) return d[#d - j] or 0 end
  end
  return A, f, h + f
end
local function inputs(S, L, f, pad, n, sign, r0)
  for i, z in ipairs(L) do
    local s, miss = z.int .. z.frac, f - #z.frac
    if pad then S.number(r0 + i - 1, 0, s .. rep("0", miss), f, 1, i, miss)
    else S.number(r0 + i - 1, -miss, s, #z.frac, 1, i) end
    if i > 1 then S.put(r0 + i - 1, -n, sign, "sign", 1) end
  end
end
local function outcome(S, r, R, f, stage, laststage)
  -- R[j] Ziffern von rechts; fuehrende Nullen vor dem Komma fallen weg
  local top = #R
  while top > f + 1 and R[top] == 0 do top = top - 1 end
  local s = ""
  for j = top, 1, -1 do s = s .. char(R[j]) end
  for j = 1, top do S.put(r, -(j - 1), R[j], "digit", stage + j) end
  if f > 0 then S.commas[#S.commas + 1] = { r = r, c = -f, stage = stage + f + 1 } end
  S.result = split(s, f)
  return top
end

local function add(L, o)
  local S = sheet()
  local A, f, n = columns(L)
  local function run(skip)
    local R, C, c, where = {}, {}, 0, {}
    local j = 0
    while j < n or c > 0 do
      local s = c
      for _, a in ipairs(A) do s = s + a(j) end
      R[j + 1] = s % base
      c = s // base
      if c > 0 then where[#where + 1] = j + 1 end
      if skip == j + 1 then c = 0 end
      if c > 0 then C[j + 1] = c end
      j = j + 1
    end
    return R, C, where
  end
  local R, C, where = run()
  local skip
  if o.err then
    skip = choose(where, o.err.pick)
    if skip then R, C = run(skip); S.wrong = { kind = "carry", place = skip - f } end
  end
  local top = max(n, #R)
  inputs(S, L, f, o.pad ~= false, top, "+", 0)
  local rc = #L
  S.small[rc] = true
  for j, c in pairs(C) do S.put(rc, -j, c, "carry", j + 1) end
  S.lines[1] = { r = rc, c1 = -top, c2 = 0 }
  outcome(S, rc + 1, R, f, 1)
  return S
end

local function subtract(L, o)
  local S = sheet()
  local A, f, n = columns(L)
  local R = {}
  local regroup = o.method == "regroup"
  local kind = o.err and (o.err.kind == "carry" and "carry" or "swap")
  local r0 = regroup and 1 or 0
  local rc = r0 + #L
  local function subs(j) local s = 0 for i = 2, #A do s = s + A[i](j) end return s end
  local top = {}
  for j = 0, n - 1 do top[j] = A[1](j) end
  if kind == "swap" then       -- immer die kleinere von der groesseren Ziffer
    for j = 0, n - 1 do
      R[j + 1] = math.abs(top[j] - subs(j)) % base
      if top[j] < subs(j) and not S.wrong then S.wrong = { kind = "swap", place = j - f } end
    end
  elseif regroup then
    local changed = {}
    local function take(j, k, st)
      if top[j] < k then take(j + 1, 1, st); top[j] = top[j] + base end
      top[j] = top[j] - k
      changed[j] = st
    end
    for j = 0, n - 1 do
      local s = subs(j)
      local k = max(0, -((top[j] - s) // base))
      if k > 0 then take(j + 1, k, j + 2); top[j] = top[j] + base * k; changed[j] = j + 2 end
      R[j + 1] = top[j] - s
    end
    if kind then      -- vergessen, die Nachbarstelle zu verkleinern
      local W0 = {}
      for j, _ in pairs(changed) do if top[j] < A[1](j) then W0[#W0 + 1] = j end end
      table.sort(W0)
      local j = choose(W0, o.err.pick)
      if j then
        R[j + 1] = A[1](j) - subs(j)
        S.wrong = { kind = "exchange", place = j - f }
        top[j], changed[j] = A[1](j), nil
      end
    end
    S.small[0] = true
    for j, st in pairs(changed) do S.put(0, -j, top[j], "new", st) end
    S.changed = changed
  else
    local function run(skip)
      local c, C, where = 0, {}, {}
      for j = 0, n - 1 do
        local s = subs(j) + c
        local d = (top[j] - s) % base
        R[j + 1] = d
        c = (s + d - top[j]) // base
        if c > 0 then where[#where + 1] = j + 1 end
        if skip == j + 1 then c = 0 end
        if c > 0 then C[j + 1] = c end
      end
      return C, where
    end
    local C, where = run()
    if kind then
      local skip = choose(where, o.err.pick)
      if skip then C = run(skip); S.wrong = { kind = "carry", place = skip - f } end
    end
    for j, c in pairs(C) do S.put(rc, -j, c, "carry", j + 1) end
  end
  S.small[rc] = not regroup or nil
  inputs(S, L, f, o.pad ~= false, n, "-", r0)
  if S.changed then
    for _, x in ipairs(S.cells) do if x.r == 1 and x.given and S.changed[-x.c] then x.struck = S.changed[-x.c] end end
  end
  S.lines[1] = { r = regroup and rc - 1 or rc, c1 = -n, c2 = 0 }
  outcome(S, regroup and rc or rc + 1, R, f, 1)
  return S
end

------------------------------------------------------------------------
-- Multiplikation
------------------------------------------------------------------------
local function times(s, d)       -- Ziffernfolge mal einstellig
  local L, c, out = digits(s), 0, {}
  for i = #L, 1, -1 do
    local x = L[i] * d + c
    table.insert(out, 1, char(x % base))
    c = x // base
  end
  if c > 0 then table.insert(out, 1, char(c)) end
  return strip(table.concat(out))
end
W.times = times
local function multiply(L, o)
  local S = sheet()
  local a, b = L[1], L[2]
  local f = #a.frac + #b.frac
  local sa, sb = a.int .. a.frac, b.int .. b.frac
  local pa, m = strip(sa), #sb
  local stacked = o.layout == "stacked"
  local r = 1
  if stacked then
    S.number(0, 0, sa, #a.frac, 1, 1)
    S.number(1, 0, sb, #b.frac, 1, 2)
    r = 2
  else
    S.number(0, 0, sb, #b.frac, 1, 2)
    S.put(0, -m, "*", "sign", 1)
    S.number(0, -m - 1, sa, #a.frac, 1, 1)
  end
  local P = {}
  local lead = true
  for k = 1, m do
    local d = val(sb:sub(k, k))
    if d ~= 0 or k == m then lead = false end
    if not lead then P[#P + 1] = { d = d, c = -(m - k), s = d == 0 and rep("0", #pa) or times(pa, d) } end
  end
  local Z = {}
  for _, p in ipairs(P) do if p.d ~= 0 or o.zeros ~= false or #P == 1 then Z[#Z + 1] = p end end
  P = #Z > 0 and Z or P
  local shift = o.err and o.err.kind == "shift" and #P > 1
  if shift then for _, p in ipairs(P) do p.c = 0 end S.wrong = { kind = "shift" } end
  if (o.order or (stacked and "low" or "high")) == "low" then
    local Y = {} for i = #P, 1, -1 do Y[#Y + 1] = P[i] end P = Y
  end
  local left = stacked and -max(#sa, #sb) or -m - #sa
  local function line(row, st) S.lines[#S.lines + 1] = { r = row, c1 = left, c2 = 0, stage = st } end
  line(r - 1, 1)
  local st = 1
  local wide = max(#sa, #sb)
  if #P == 1 then
    local s = P[1].s .. rep("0", -P[1].c)
    if #s <= f then s = rep("0", f + 1 - #s) .. s end
    local at = #S.cells
    S.number(r, 0, s, f, 2)
    if o.single then
      for i = at + 1, #S.cells do local x = S.cells[i] x.stage = 2 - x.c S.steps = max(S.steps, x.stage) end
      if f > 0 then S.commas[#S.commas].stage = 2 + f end
    end
    S.result = split(s, f)
    wide = max(wide, #s)
  else
    for _, p in ipairs(P) do
      st = st + 1
      local at = #S.cells
      S.number(r, p.c, p.s, 0, st)
      if o.single then for i = at + 1, #S.cells do local x = S.cells[i] x.stage = st + (p.c - x.c) / (#p.s + 1) end end
      p.dig = digits(p.s)
      p.r = r
      wide = max(wide, #p.s - p.c)
      r = r + 1
    end
    local function run(skip)
      local R, C, where, j, c = {}, {}, {}, 0, 0
      while j < wide or c > 0 do
        local s = c
        for _, p in ipairs(P) do s = s + (j >= -p.c and p.dig[#p.dig - (j + p.c)] or 0) end
        R[j + 1] = s % base
        c = s // base
        if c > 0 then where[#where + 1] = j + 1 end
        if skip == j + 1 then c = 0 end
        if c > 0 then C[j + 1] = c end
        j = j + 1
      end
      return R, C, where
    end
    local R, C, where = run()
    if o.err and not shift then
      local skip = choose(where, o.err.pick)
      if skip then R, C = run(skip); S.wrong = { kind = "carry", place = skip - 1, column = true } end
    end
    while #R < f + 1 do R[#R + 1] = 0 end
    S.small[r] = true
    for j, c in pairs(C) do S.put(r, -j, c, "carry", st + j) end
    wide = max(wide, outcome(S, r + 1, R, f, st))
    S.lines[#S.lines + 1] = { r = r, c1 = min(left, -wide + 1), c2 = 0, stage = st + 1 }
  end
  if stacked then S.put(1, -wide, "x", "sign", 1) for _, l in ipairs(S.lines) do l.c1 = -wide end end
  return S
end

------------------------------------------------------------------------
-- Division
------------------------------------------------------------------------
local function divide(L, o)
  local S = sheet()
  local a, b = L[1], L[2]
  local bracket = o.layout == "bracket"
  local divisor = 0
  for _, d in ipairs(digits(b.int .. b.frac)) do divisor = divisor < 1e16 and divisor * base + d or 1e17 end
  if divisor == 0 or divisor >= 1e16 then return nil, "Durch diese Zahl kann nicht schriftlich geteilt werden" end
  local decimal = #a.frac > 0 or #b.frac > 0
  local rest = o.remainder
  if rest == nil then rest = not decimal end
  -- Komma verschieben, bis der Divisor ganz ist
  local e = #b.frac
  local s, f = a.int .. a.frac, #a.frac
  local moved = e > 0
  if moved then
    if f < e then s = s .. rep("0", e - f); f = 0 else f = f - e end
    local int = strip(s:sub(1, #s - f))
    s = int .. s:sub(#s - f + 1)
  end
  local ds = str(divisor)
  local n, ni = #s, #s - f                -- ni Ziffern vor dem Komma
  local r0 = 0
  if moved then S.moved = true end
  S.dividend, S.divisor, S.scaled = split(s, f), { int = ds, frac = "" }, moved
  local function num(i) return not moved and i or nil end
  local function given(i0, r, c, str, fr, i)
    S.number(r, c, str, fr, 1, i)
    if moved then for k = #S.cells - #str + 1, #S.cells do S.cells[k].num = nil end end
    if fr and fr > 0 then S.commas[#S.commas].given = true end
  end
  if bracket then
    r0 = 1
    given(1, 1, n - 1, s, f, 1)
    given(2, 1, -2, ds, 0, 2)
    S.bracket = { r = 1, c1 = 0, c2 = n - 1 }
  else
    given(1, 0, n - 1, s, f, 1)
    S.put(0, n, ":", "sign", 1)
    given(2, 0, n + #ds, ds, 0, 2)
    S.put(0, n + #ds + 1, "=", "sign", 1)
  end
  local cq = n + #ds + 2                  -- Spalte der ersten Quotientenziffer
  local quot, qi = {}, nil                -- Ziffern; qi = Zahl der Ziffern vor dem Komma
  local r, row, p, st = 0, r0, 0, 1
  local started, seen, maxd = false, {}, o.digits or 8
  local open, period = false, nil
  local part = ""                         -- was in der aktuellen Zeile steht
  local omit = o.err and (o.err.kind == "zero" or o.err.kind == nil)
  local dropped = false
  while true do
    p = p + 1                             -- naechste Ziffer
    local after = p - ni                  -- Stelle nach dem Komma
    if p > n then
      if r == 0 and started or rest then break end
      if p > n and seen[r] then period = seen[r]; break end
      if after > maxd then open = true; break end
      seen[r] = #quot + 1
    end
    if rest and p > ni then break end
    local d = p <= n and s:sub(p, p) or "0"
    local x = r * base + val(d)
    local q = x // divisor
    if after == 1 then
      if #quot == 0 then quot[1] = { 0, st } end
      qi = #quot
    end
    if not started then
      if q == 0 then
        if p >= ni then quot[#quot + 1] = { 0, st + 1 } end
        r = x
        part = str(x)
        if p > n and r == 0 then break end
      else
        started = true
        st = st + 1
        if p > n then              -- Ziffern reichen nicht: Teildividend eigens schreiben
          row = row + 1
          S.number(row, p - 1, str(x), 0, st)
        end
        part = str(x)
      end
    else
      st = st + 1
      S.put(row, p - 1, d, "digit", st)
      part = part .. d
    end
    if started then
      local s1, s2, s3 = st, st, st       -- Quotientenziffer, Produkt, Rest
      if o.single then s1, s2, s3 = st + 0.2, st + 0.4, st + 0.6; S.steps = max(S.steps, s3) end
      local skip = omit and q == 0
      if skip then dropped = true; S.wrong = S.wrong or { kind = "zero" }
      else quot[#quot + 1] = { q, s1, col = p - 1 } end
      if q ~= 0 or o.zeros ~= false then
        local prod = str(q * divisor)
        S.number(row + 1, p - 1, prod, 0, s2)
        if o.minus then S.put(row + 1, p - 1 - max(#prod, #part), "-", "sign", s2) end
        S.lines[#S.lines + 1] = { r = row + 1, c1 = p - max(#prod, #part) - (o.minus and 1 or 0), c2 = p - 1, stage = s3 }
        r = x - q * divisor
        row = row + 2
        part = str(r)
        S.number(row, p - 1, part, 0, s3)
      else r = x end
    end
    if p == n and rest then break end
  end
  if #quot == 0 then quot[1] = { 0, 2 } end
  if not qi then qi = #quot end
  while qi < 1 do qi = 1 end
  local digs = ""
  for i, q in ipairs(quot) do
    local c = bracket and (dropped and quot[#quot].col - #quot + i or q.col or (ni - qi + i - 1)) or cq + i - 1
    S.put(bracket and 0 or 0, c, q[1], "digit", max(2, q[2]))
    q.c = c
    digs = digs .. char(q[1])
  end
  local nf = #quot - qi
  if nf > 0 then S.commas[#S.commas + 1] = { r = 0, c = quot[qi].c, stage = max(2, quot[qi + 1][2]) } end
  S.result = split(digs, nf)
  if period then
    S.over = { r = 0, c1 = quot[period].c, c2 = quot[#quot].c, stage = S.steps }
    S.result.rep = digs:sub(period)
    S.result.frac = digs:sub(qi + 1, period - 1)
  end
  S.open = open
  local ce = quot[#quot].c + 1
  if open then S.put(0, ce, "...", "sign", st) end
  S.rest = rest and str(r) or nil
  if rest and r ~= 0 then
    if o.err and (o.err.kind == "remainder" or omit and not dropped) then S.wrong = { kind = "remainder" }
    else
      S.put(0, ce, "R", "sign", st + 1)
      S.number(0, ce + #S.rest, S.rest, 0, st + 1)
    end
  end
  return S
end

function W.build(op, L, o)
  o = o or {}
  local before = base
  base = o.base or 10
  local S, err = (op == "+" and add or op == "-" and subtract or op == "*" and multiply or divide)(L, o)
  base = before
  return S, err
end
-- erste Zahl kleiner als die Summe der uebrigen?
function W.negative(L, b)
  local s = W.build("+", { { int = "0", frac = "" }, table.unpack(L, 2) }, { base = b }).result
  local f = max(#L[1].frac, #s.frac)
  return less(L[1].int .. L[1].frac .. rep("0", f - #L[1].frac), s.int .. s.frac .. rep("0", f - #s.frac))
end

------------------------------------------------------------------------
-- Kleckse: n Ziffern verdecken, sodass genau eine Loesung bleibt
------------------------------------------------------------------------
local function key(x) return x.r .. ":" .. x.c end
function W.blots(op, L, o, n, rng)
  local b = o.base or 10
  local S = W.build(op, L, o)
  local D = {}
  for i, x in ipairs(S.cells) do if x.kind == "digit" and (x.num or not x.given) then D[#D + 1] = i end end
  n = min(n, #D)
  local function unique(H)
    local free = {}
    for i in pairs(H) do if S.cells[i].num then free[#free + 1] = S.cells[i] end end
    if #free == 0 then return true end
    if #free > 2 then return false end
    local found = 0
    for v = 0, b ^ #free - 1 do
      local M = {}
      for i, z in ipairs(L) do M[i] = { digits(z.int .. z.frac), #z.frac } end
      local w, ok = v, true
      for _, x in ipairs(free) do
        local d = math.tointeger(w % b)
        w = w // b
        if d == 0 and x.pos == 1 and #L[x.num].int > 1 then ok = false end
        M[x.num][1][x.pos] = d
      end
      if ok then
        local Y = {}
        for i, z in ipairs(M) do local s = "" for _, d in ipairs(z[1]) do s = s .. char(d) end Y[i] = { int = s:sub(1, #s - z[2]), frac = s:sub(#s - z[2] + 1) } end
        if not (op == "-" and W.negative(Y, b)) then
          local B = W.build(op, Y, o)
          if B and #B.cells > 0 then
            local T, count = {}, 0
            for _, x in ipairs(B.cells) do if x.kind ~= "carry" and x.kind ~= "new" then T[key(x)] = x.t; count = count + 1 end end
            for i, x in ipairs(S.cells) do
              if x.kind ~= "carry" and x.kind ~= "new" then
                count = count - 1
                local t = T[key(x)]
                if not t or (not H[i] and t ~= x.t) then ok = false break end
              end
            end
            if ok and count == 0 then found = found + 1 end
          end
        end
      end
      if found > 1 then return false end
    end
    return found == 1
  end
  for _ = 1, 80 do
    local P, H = { table.unpack(D) }, {}
    for i = 1, n do
      local j = i + math.floor(rng.uniform() * (#P - i + 1))
      P[i], P[j] = P[j], P[i]
      H[P[i]] = true
    end
    if unique(H) then return H end
  end
  -- notfalls nur berechnete Ziffern
  local H, k = {}, 0
  for i = #D, 1, -1 do if not S.cells[D[i]].given and k < n then H[D[i]] = true; k = k + 1 end end
  return H
end
return W
