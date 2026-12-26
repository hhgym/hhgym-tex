-- hhgym-arithmetic-factors.lua -- Teiler, Primfaktoren, ggT, kgV, euklidischer Algorithmus
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
local K, D, N, R, warn = T.K, T.D, T.N, T.R, T.warn
local V, E = require("hhgym-base-divisors"), require("hhgym-base-euclidean")
local max, min, floor, ceil = math.max, math.min, math.floor, math.ceil
local trim = K.trim
local function m(s) return "$" .. s .. "$" end
local function box(s, on) return on and "\\arithgap{" .. m(s) .. "}" or m(s) end
local function texer(F) return function(n) return N.tex(N.parse(tostring(n)), { lang = F.lang, group = F.group }) end end

-- natuerliche Zahlen lesen, getrennt durch Komma oder Strichpunkt
local limit = 10 ^ 12
local function ints(s, cmd, least, default)
  local L = {}
  for x in K.stripbraces(s or ""):gmatch("[^,;]+") do
    local n = math.tointeger(tonumber((trim(x):gsub(" ", ""))))
    if n and n >= 1 and n <= limit then L[#L + 1] = n
    else warn(cmd .. ": '" .. trim(x) .. "' ist keine natuerliche Zahl bis 10^12") end
  end
  if #L < least then
    warn(cmd .. ": erwartet wird zum Beispiel " .. table.concat(default, ";"))
    return default
  end
  return L
end

------------------------------------------------------------------------
-- Texte
------------------------------------------------------------------------
local function power(n, F, mm)
  if n == 1 then return "1" end
  local t = texer(F)
  local P = {}
  if K.bool(mm.powers, true) then
    for i, f in ipairs(V.factors(n)) do P[i] = t(f.p) .. (f.e > 1 and "^{" .. f.e .. "}" or "") end
  else for i, p in ipairs(V.primes(n)) do P[i] = t(p) end end
  return table.concat(P, "\\cdot ")
end
T.textknown.arithFactorize = D.set("equation;gap;powers")
T.texts.arithFactorize = function(a, mm, F)
  local n = ints(a[1], "arithFactorize", 1, { 60 })[1]
  return T.result(mm, "\\ensuremath{" .. power(n, F, mm) .. "}", texer(F)(n))
end
local names = { gcd = { de = "ggT", en = "gcd" }, lcm = { de = "kgV", en = "lcm" } }
local function fn(kind, L, F, lang)
  local t, tex = {}, texer(F)
  for i, n in ipairs(L) do t[i] = tex(n) end
  return "\\operatorname{" .. names[kind][lang == "en" and "en" or "de"] .. "}(" .. table.concat(t, lang == "en" and ",\\," or ";\\,") .. ")"
end
local function both(kind)
  local cmd = kind == "gcd" and "arithGcd" or "arithLcm"
  T.textknown[cmd] = D.set("equation;steps;gap;powers")
  T.texts[cmd] = function(a, mm, F, lang)
    local L = ints(a[1], cmd, 2, { 48, 18 })
    local tex = texer(F)
    local v = kind == "gcd" and V.gcd(L) or V.lcm(L)
    if not v then warn(cmd .. ": das Ergebnis ist zu gross") return "?" end
    local s, lhs = tex(v), fn(kind, L, F, lang)
    local steps = mm.steps
    if steps and steps ~= "false" then
      mm.equation = mm.equation or "true"
      if steps == "gcd" and kind == "lcm" then
        if #L ~= 2 then warn("arithLcm: steps=gcd geht mit zwei Zahlen") end
        if #L == 2 then
          local g = V.gcd(L)
          lhs = lhs .. "=\\frac{" .. tex(L[1]) .. "\\cdot " .. tex(L[2]) .. "}{" .. fn("gcd", L, F, lang) .. "}=\\frac{" .. tex(L[1]) .. "\\cdot " .. tex(L[2]) .. "}{" .. tex(g) .. "}"
        end
      else
        if steps ~= true and steps ~= "true" and steps ~= "primes" then warn(cmd .. ": steps kennt primes" .. (kind == "lcm" and " und gcd" or "")) end
        local t = {}
        for i, n in ipairs(L) do t[i] = tex(n) .. "=" .. power(n, F, mm) end
        lhs = table.concat(t, ",\\quad ") .. ",\\quad " .. lhs
        if #V.primes(v) > 1 then lhs = lhs .. "=" .. power(v, F, mm) end
      end
    end
    return T.result(mm, "\\ensuremath{" .. s .. "}", lhs)
  end
end
both("gcd") both("lcm")

------------------------------------------------------------------------
-- Primfaktorbaum und Teilerleiter
------------------------------------------------------------------------
local function halves(n, split)                        -- n = p * q, nil bei Primzahlen
  local P = V.primes(n)
  if #P < 2 then return nil end
  if split == "smallest" then return P[1], n // P[1] end
  local best = P[1]
  for _, d in ipairs(V.divisors(n)) do if d > 1 and d * d <= n then best = d end end
  return best, n // best
end
T.known.arithFactorTree = "split;layout;blank;gaps;seed;distance;height;statement;gap"
T.cmd.arithFactorTree = function(_, mm, C, a)
  local o, F = C.o, C.fmt
  local n = ints(a[1], "arithFactorTree", 1, { 60 })[1]
  local tex = texer(F)
  local split = mm.split or "balanced"
  if split ~= "balanced" and split ~= "smallest" then warn("split: erwartet wird balanced oder smallest") end
  local blank = K.bool(mm.blank, false)
  local bottom, mid, last = 0, 0, 1
  local function sheet(count) return blank and T.pickgaps("all", 1, count) or mm.gaps and T.gapset(mm.gaps, mm.seed, count) or {} end
  if mm.layout == "ladder" then
    local P = V.primes(n)
    local L, v = {}, n
    for i, p in ipairs(P) do L[i] = { v, p } v = v // p end
    L[#L + 1] = { v }
    local h, w = R.num(mm.height, 0.6), T.width(tex(n)) + 0.25
    local G = sheet(2 * #L - 2)
    local function put(st, p, s, hide, x1, x2)
      if hide then o:rect("arith factor box", x1, p[2] - 0.22, x2, p[2] + 0.22) end
      if not hide or C.sol then o:node(st .. (hide and ", arith solution" or ""), p, m(s)) end
    end
    for i, e in ipairs(L) do
      o:stage(i)
      local y = -(i - 1) * h
      put("arith digit, anchor=east", { w - 0.12, y }, tex(e[1]), i > 1 and G[2 * i - 3], w - 0.1 - max(0.5, T.width(tex(e[1])) + 0.12), w - 0.08)
      if e[2] then
        o:stage(i + 1)
        put("arith digit, anchor=west", { w + 0.12, y }, tex(e[2]), G[2 * i - 1] and i <= #P or blank, w + 0.08, w + 0.1 + max(0.5, T.width(tex(e[2])) + 0.12))
        o:track(w + 0.2 + T.width(tex(e[2])), y)
      end
    end
    if blank then G[1] = true end
    o:stage(1)
    o:line("arith table frame", { w, 0.3 }, { w, -(#L - 1) * h - 0.3 })
    o:track(0, 0.3)
    bottom, mid, last = -(#L - 1) * h - 0.3, w, #L
  else
    if mm.layout and mm.layout ~= "tree" then warn("layout: erwartet wird tree oder ladder") end
    local dist, h = R.num(mm.distance, 1), R.num(mm.height, 1)
    local list, x, deep = {}, 0, 0
    local function build(v, level)
      local node = { v = v, level = level }
      list[#list + 1] = node
      deep = max(deep, level)
      local p, q = halves(v, split)
      if p then
        node.l, node.r = build(p, level + 1), build(q, level + 1)
        node.x = (node.l.x + node.r.x) / 2
      else
        node.x = x
        x = x + max(dist, T.width(tex(v)) + 0.45)
      end
      return node
    end
    local top = build(n, 0)
    local G = sheet(#list - 1)
    for i, e in ipairs(list) do
      o:stage(e.level + 1)
      local y = -e.level * h
      if e.l then
        o:stage(e.level + 2)
        for _, c in ipairs { e.l, e.r } do o:line("arith factor line", { e.x, y }, { c.x, y - h }) end
      end
    end
    for i, e in ipairs(list) do
      o:stage(e.level + 1)
      local hide = i > 1 and G[i - 1]
      local st = e.l and "arith factor node" or "arith factor prime"
      if hide and not C.sol then st = "arith factor node" end   -- verdeckte Primzahlen nicht verraten
      o:node(st .. (hide and ", arith solution" or ""), { e.x, -e.level * h }, hide and not C.sol and m("\\phantom{" .. tex(e.v) .. "}") or m(tex(e.v)))
      o:track(e.x - 0.35, -e.level * h - 0.3) o:track(e.x + 0.35, -e.level * h + 0.3)
    end
    bottom, mid, last = -deep * h - 0.3, top.x, deep + 1
  end
  local gap = K.bool(mm.gap, false)
  if K.bool(mm.statement, gap) then
    o:stage(last + 1)
    o:node("arith factor text, anchor=north", { mid, bottom - 0.15 }, m(tex(n) .. "={}") .. box(power(n, F, mm), gap or blank))
    o:track(mid - 1.2, bottom - 0.8) o:track(mid + 1.2, bottom - 0.8)
  end
end

------------------------------------------------------------------------
-- Teilerpaare als Rechtecke
------------------------------------------------------------------------
T.known.arithDivisorPairs = "cell;width;blank;gap;statement"
T.cmd.arithDivisorPairs = function(_, mm, C, a)
  local o, F = C.o, C.fmt
  local n = ints(a[1], "arithDivisorPairs", 1, { 12 })[1]
  if n > 400 then warn("arithDivisorPairs: hoechstens 400") n = 400 end
  local tex = texer(F)
  local wide = R.num(mm.width, 10)
  local c = R.num(mm.cell, min(0.4, wide / n))
  local blank, gap = K.bool(mm.blank, false), K.bool(mm.gap, false)
  local P, all = {}, V.divisors(n)
  for _, d in ipairs(all) do if d * d <= n then P[#P + 1] = d end end
  local x, y, row = 0, 0, 0
  for i, d in ipairs(P) do
    o:stage(i)
    local e = n // d
    local s = tex(d) .. "\\cdot " .. tex(e)
    local w = max(e * c, (T.width(s) + 0.3) * ((blank or gap) and 1.5 or 1))
    if x > 0 and x + w > max(wide, n * c) + 0.01 then x, y, row = 0, y - row - 1, 0 end
    row = max(row, d * c)
    if not blank or C.sol then
      o:rect("arith factor area" .. (blank and ", arith factor solution" or ""), x, y - d * c, x + e * c, y)
      if c >= 0.08 then
        for k = 1, e - 1 do o:line("arith factor cell", { x + k * c, y }, { x + k * c, y - d * c }) end
        for k = 1, d - 1 do o:line("arith factor cell", { x, y - k * c }, { x + e * c, y - k * c }) end
      end
      o:rect("arith factor outline", x, y - d * c, x + e * c, y)
    end
    o:node("arith factor text, anchor=north west", { x, y - d * c - 0.08 }, box(s, blank or gap))
    o:track(x + w, y - d * c - 0.55)
    x = x + w + 0.6
  end
  if K.bool(mm.statement, false) then
    o:stage(#P + 1)
    local t = {}
    for i, d in ipairs(all) do t[i] = tex(d) end
    o:node("arith factor text, anchor=north west", { 0, y - row - 0.85 }, (C.lang == "de" and "Teiler von " or "divisors of ") .. m(tex(n)) .. ": " .. box(table.concat(t, ";\\ "), blank or gap))
    o:track(0, y - row - 1.35)
  end
end

------------------------------------------------------------------------
-- Hundertertafel, Vielfache, Sieb des Eratosthenes
------------------------------------------------------------------------
T.known.arithNumberChart = "from;columns;cell;multiples;sieve;mark;blank;gaps;seed;one by one"
T.cmd.arithNumberChart = function(_, mm, C, a)
  local o, F = C.o, C.fmt
  local to = ints(a[1], "arithNumberChart", 1, { 100 })[1]
  local from = floor(R.num(mm.from, 1))
  if to - from > 999 then warn("arithNumberChart: hoechstens 1000 Felder") to = from + 999 end
  if to < from then warn("arithNumberChart: from liegt hinter der letzten Zahl") from = 1 end
  local cols = max(1, floor(R.num(mm.columns, 10)))
  local tex = texer(F)
  local c = R.num(mm.cell, max(0.7, T.width(tex(to)) + 0.2))
  local count = to - from + 1
  local G = K.bool(mm.blank, false) and T.pickgaps("all", 1, count) or mm.gaps and T.gapset(mm.gaps, mm.seed, count) or {}
  local M = mm.multiples and ints(mm.multiples, "arithNumberChart", 1, { 2 }) or {}
  local mark = {}
  if type(mm.mark) == "string" then for _, n in ipairs(ints(mm.mark, "arithNumberChart", 0, {})) do mark[n] = true end end
  local sieve = K.bool(mm.sieve, false)
  local single = K.bool(mm["one by one"], false)        -- jede Streichung ein eigener Schritt
  local P = {}
  if sieve then for p = 2, floor(math.sqrt(to)) do if #V.primes(p) == 1 then P[#P + 1] = p end end end
  local function rect(n)
    local i = n - from
    local x, y = (i % cols) * c, -(i // cols) * c
    return x, y
  end
  for n = from, to do
    local x, y = rect(n)
    local on = {}
    for k, d in ipairs(M) do if n % d == 0 then on[#on + 1] = k end end
    for j, k in ipairs(on) do                          -- mehrere Vielfache: Streifen nebeneinander
      o:stage(k + 1)
      o:rect("arith chart " .. (k - 1) % 4 + 1, x + (j - 1) * c / #on, y - c, x + j * c / #on, y)
    end
    if mark[n] then o:stage(1) o:rect("arith chart mark", x, y - c, x + c, y) end
    local least = n > 1 and sieve and V.factors(n)[1].p
    if least == n then
      local at = #P + 2
      if single then for i, p in ipairs(P) do if p == n then at = i + 1 end end end
      o:stage(at)
      o:rect("arith chart prime", x, y - c, x + c, y)
    end
    o:stage(1)
    local hide = G[n - from + 1]
    if not hide or C.sol then o:node("arith chart number" .. (hide and ", arith solution" or ""), { x + c / 2, y - c / 2 }, m(tex(n))) end
    if sieve and n >= 1 and least ~= n then
      local k = 1
      for i, p in ipairs(P) do if p == least then k = i end end
      o:stage(n == 1 and 1 or k + 1 + (single and n / (to + 1) or 0))
      o:line("arith chart strike", { x + 0.16 * c, y - 0.84 * c }, { x + 0.84 * c, y - 0.16 * c })
    end
  end
  o:stage(1)
  local rows = ceil(count / cols)
  for i = 0, rows do
    local w = (i == rows and (count - 1) % cols + 1 or cols) * c
    if rows == 1 then w = count * c end
    o:line("arith chart line", { 0, -i * c }, { w, -i * c })
  end
  for i = 0, min(cols, count) do
    local full = i <= (count - 1) % cols + 1
    o:line("arith chart line", { i * c, 0 }, { i * c, -(full and rows or rows - 1) * c })
  end
end

------------------------------------------------------------------------
-- Teilbarkeitsregeln
------------------------------------------------------------------------
local function rule(d, n, F, de)                       -- Begruendung und Ergebnis
  local s, tex = tostring(n), texer(F)
  local yes = n % d == 0
  local function tail(k)
    local e = #s > k and s:sub(-k) or s
    if k == 1 then return (de and "letzte Ziffer " or "last digit ") .. m(e) end
    return (de and "letzte " .. k .. " Ziffern " or "last " .. k .. " digits ") .. m(e)
  end
  local function digits(sign)
    local t, sum = {}, 0
    for i = 1, #s do
      local v = tonumber(s:sub(i, i))
      local neg = sign and (#s - i) % 2 == 1
      sum = sum + (neg and -v or v)
      t[i] = (i > 1 and (neg and "-" or "+") or neg and "-" or "") .. v
    end
    return m((#t > 1 and table.concat(t) .. "=" or "") .. floor(sum))
  end
  if d == 1 then return de and "immer" or "always", yes end
  if d == 2 or d == 5 or d == 10 then return tail(1), yes end
  if d == 4 or d == 25 or d == 20 or d == 50 or d == 100 then return tail(2), yes end
  if d == 8 or d == 125 or d == 1000 then return tail(3), yes end
  if d == 3 or d == 9 then return (de and "Quersumme " or "digit sum ") .. digits(), yes end
  if d == 11 then return (de and "alternierende Quersumme " or "alternating digit sum ") .. digits(true), yes end
  -- zusammengesetzt aus teilerfremden Regeln
  local f = V.factors(d)
  if #f == 2 then
    local u, v = math.tointeger(f[1].p ^ f[1].e), math.tointeger(f[2].p ^ f[2].e)
    local known = { [2] = 1, [3] = 1, [4] = 1, [5] = 1, [8] = 1, [9] = 1, [11] = 1, [25] = 1 }
    if known[u] and known[v] then
      local word = de and { [true] = "ja", [false] = "nein" } or { [true] = "yes", [false] = "no" }
      return (de and "durch " or "by ") .. m(u) .. ": " .. word[n % u == 0] .. (de and ", durch " or ", by ") .. m(v) .. ": " .. word[n % v == 0], yes
    end
  end
  return m(tex(n) .. "=" .. tex(n // d) .. "\\cdot " .. d .. (yes and "" or "+" .. n % d)), yes
end
T.known.arithDivisibility = "by;blank;gap;row height;column width"
T.cmd.arithDivisibility = function(_, mm, C, a)
  local o, F, de = C.o, C.fmt, C.lang == "de"
  local n = ints(a[1], "arithDivisibility", 1, { 4716 })[1]
  local B = mm.by and ints(mm.by, "arithDivisibility", 1, { 2, 3 }) or { 2, 3, 4, 5, 6, 9, 10 }
  local h, blank, gap = R.num(mm["row height"], 0.6), K.bool(mm.blank, false), K.bool(mm.gap, false)
  local head = { de and "teilbar durch" or "divisible by", de and "Begründung" or "reason", m(texer(F)(n)) }
  local L, w2 = {}, T.width(head[2]) + 0.3
  for i, d in ipairs(B) do
    local s, yes = rule(d, n, F, de)
    L[i] = { d, s, yes }
    local _, signs = s:gsub("[%+=]", "")
    w2 = max(w2, 1.08 * T.width(s) + 0.4 + 0.2 * signs)
  end
  w2 = R.num(mm["column width"], w2)
  local X = { 0, T.width(head[1]) + 0.4 }
  X[3] = X[2] + w2
  X[4] = X[3] + max(1, T.width(head[3]) + 0.3)
  o:rect("arith head", 0, -h, X[4], 0)
  for k = 1, 3 do o:node("arith head label", { (X[k] + X[k + 1]) / 2, -h / 2 }, head[k]) end
  for i, e in ipairs(L) do
    local y = -(i + 0.5) * h
    o:stage(1)
    o:node("arith digit", { X[2] / 2, y }, m(texer(F)(e[1])))
    o:stage(i + 1)
    if not blank or C.sol then o:node("arith factor reason, anchor=west" .. (blank and ", arith solution" or ""), { X[2] + 0.12, y }, e[2]) end
    if not (blank or gap) or C.sol then
      o:node((e[3] and "arith factor yes" or "arith factor no") .. ((blank or gap) and ", arith solution" or ""), { (X[3] + X[4]) / 2, y }, e[3] and (de and "ja" or "yes") or (de and "nein" or "no"))
    end
  end
  o:stage(1)
  local H = -(#L + 1) * h
  for i = 2, #L do o:line("arith table", { 0, -i * h }, { X[4], -i * h }) end
  for k = 2, 3 do o:line("arith table", { X[k], 0 }, { X[k], H }) end
  o:line("arith table frame", { 0, -h }, { X[4], -h })
  o:rect("arith table frame", 0, H, X[4], 0)
end

------------------------------------------------------------------------
-- Euklidischer Algorithmus: gerechnet und gezeichnet in hhgym-base-euclidean
------------------------------------------------------------------------
local function pair(s, cmd)
  local L = ints(s, cmd, 2, { 48, 18 })
  if #L > 2 then warn(cmd .. ": erwartet werden zwei Zahlen") end
  return L[1], L[2]
end
T.known.arithEuclid = "extended;arrows;blank;gaps;seed;gap;statement;row height"
T.cmd.arithEuclid = function(_, mm, C, a)
  local o, F = C.o, C.fmt
  local x, y = pair(a[1], "arithEuclid")
  if x < y then x, y = y, x end
  local L, g = E.steps(x, y)
  local tex = texer(F)
  local blank, gap = K.bool(mm.blank, false), K.bool(mm.gap, false)
  local G = mm.gaps and T.gapset(mm.gaps, mm.seed, 2 * #L) or {}
  local h = R.num(mm["row height"], 0.7)
  local opt = { style = "arith euclid", tex = tex, width = T.width, sol = C.sol, arrows = K.bool(mm.arrows, false), height = h, blank = blank,
    box = function(s) return "\\arithgap{" .. s .. "}" end,
    hide = function(i, k) return blank or G[2 * i - 1] and k == "q" or G[2 * i] and k == "r" end }
  local right, low = E.draw(o, L, opt)
  if K.bool(mm.extended, false) then E.drawback(o, L, g, right + 1.2, 0, opt) low = min(low, -(max(1, #L - 1) - 1) * h) end
  if K.bool(mm.statement, gap) then
    o:stage(K.bool(mm.extended, false) and #L + max(1, #L - 1) + 1 or #L + 1)
    o:node("arith factor text, anchor=north west", { 0, low - 0.3 }, m(fn("gcd", { x, y }, F, C.lang) .. "={}") .. box(tex(g), gap or blank))
    o:track(3, low - 0.9)
  end
end
T.known.arithEuclidSquares = "width;labels;blank;gap;statement"
T.cmd.arithEuclidSquares = function(_, mm, C, a)
  local o, F = C.o, C.fmt
  local x, y = pair(a[1], "arithEuclidSquares")
  local count = 0
  for _, e in ipairs((E.steps(x, y))) do count = count + e.q end
  if count > 2000 then warn("arithEuclidSquares: zu viele Quadrate") x, y = 48, 18 end
  local tex = texer(F)
  local blank, gap = K.bool(mm.blank, false), K.bool(mm.gap, false)
  local W, _, n = E.drawsquares(o, x, y, { style = "arith euclid", tex = tex, width = T.width, width_cm = R.num(mm.width, 8), sol = C.sol,
    labels = K.bool(mm.labels, true), blank = blank, gap = false, box = function(s) return s end })
  if K.bool(mm.statement, gap) then
    o:stage(n + 1)
    o:node("arith factor text, anchor=north", { W / 2, -0.15 }, m(fn("gcd", { x, y }, F, C.lang) .. "={}") .. box(tex(V.gcd { x, y }), gap or blank))
    o:track(W / 2 - 1.3, -0.75) o:track(W / 2 + 1.3, -0.75)
  end
end

------------------------------------------------------------------------
-- Kettenbrueche: Quotienten des euklidischen Algorithmus
------------------------------------------------------------------------
local function ratio(s, cmd)
  s = tostring(s)
  local x, y = s:match("^%s*(%d+)%s*[/:;]%s*(%d+)%s*$")
  x, y = math.tointeger(tonumber(x)), math.tointeger(tonumber(y))
  if x and y and x > 0 and y > 0 then return x, y end
  local z = T.number(s)
  if z.neg or not Q.exact(z.q) or Q.cmp(z.q, 0) <= 0 then warn(cmd .. ": erwartet wird ein positiver Bruch") return 43, 19 end
  return z.q.n, z.q.d
end
local function short(c) return "[" .. c[1] .. (#c > 1 and ";" .. table.concat(c, ",", 2) or "") .. "]" end
T.textknown.arithContinued = D.set("form;layout;equation;gap;step;highlight")
T.texts.arithContinued = function(a, mm, F)
  local x, y = ratio(a[1], "arithContinued")
  local tex = texer(F)
  local c = E.fraction(x, y)
  local function f(u, v, big) return (big and "\\cfrac{" or "\\frac{") .. tex(u) .. "}{" .. tex(v) .. "}" end
  -- nach k Gliedern: der Rest steht noch als Bruch
  local L = E.steps(x, y)
  local function nested(k)
    local s = tex(c[k])
    if k < #c then s = s .. "+" .. f(L[k].r, L[k].b, true) end
    for i = k - 1, 1, -1 do s = tex(c[i]) .. "+\\cfrac{1}{" .. s .. "}" end
    return s
  end
  local gap = K.bool(mm.gap, false)
  local form = mm.form or "both"
  if form ~= "both" and form ~= "nested" and form ~= "list" then warn("arithContinued: form ist both, nested oder list") form = "both" end
  local s = form == "nested" and nested(#c) or form == "list" and short(c) or nested(#c) .. "=" .. short(c)
  if gap then s = "\\arithgap{" .. m(s) .. "}" end
  if mm.layout == "lines" then
    local R0 = {}
    for k = 1, #c - 1 do R0[k] = (k == 1 and f(x, y) or "") .. "&=" .. nested(k) end
    R0[#R0 + 1] = (#c == 1 and f(x, y) or "") .. "&=" .. s
    return "\\ensuremath{\\begin{aligned}[t]" .. table.concat(R0, "\\\\[4pt]") .. "\\end{aligned}}"
  end
  return "\\ensuremath{" .. (K.bool(mm.equation, true) and f(x, y) .. "=" or "") .. s .. "}"
end
T.known.arithContinuedSquares = "width;labels;blank;gap;statement"
T.cmd.arithContinuedSquares = function(_, mm, C, a)
  local o, F = C.o, C.fmt
  local x, y = ratio(a[1], "arithContinuedSquares")
  local _, _, count = E.count(x, y)
  if count > 2000 then warn("arithContinuedSquares: zu viele Quadrate") x, y = 43, 19 end
  local c = E.fraction(x, y)
  local tex = texer(F)
  local blank, gap = K.bool(mm.blank, false), K.bool(mm.gap, false)
  local W, _, n = E.drawsquares(o, x, y, { style = "arith euclid", tex = tex, width = T.width, width_cm = R.num(mm.width, 8), sol = C.sol,
    labels = K.bool(mm.labels, true), blank = blank, box = function(s) return s end })
  if K.bool(mm.statement, true) then           -- Zahl der Quadrate je Groesse
    o:stage(n + 1)
    local t = "\\frac{" .. tex(x) .. "}{" .. tex(y) .. "}={}"
    local r = short(c)
    o:node("arith factor text, anchor=north", { W / 2, -0.15 }, m(t) .. ((gap or blank) and "\\arithgap{" .. m(r) .. "}" or m(r)))
    o:track(W / 2 - 1.6, -0.95) o:track(W / 2 + 1.6, -0.95)
  end
end
end
