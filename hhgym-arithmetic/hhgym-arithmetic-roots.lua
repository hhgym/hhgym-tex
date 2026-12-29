-- hhgym-arithmetic-roots.lua -- Quadratwurzeln mit dem Heron-Verfahren
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Gerechnet und gezeichnet wird in hhgym-arithmetic-calc-heron.lua.
return function(T)
local K, N, Q, R, warn = T.K, T.N, T.Q, T.R, T.warn
local H = require("hhgym-arithmetic-calc-heron")
local max, min, floor = math.max, math.min, math.floor
local function m(s) return "$" .. s .. "$" end

local function read(s, cmd)
  local z = T.number(s)
  if z.neg or Q.value(z.q) <= 0 then warn(cmd .. ": erwartet wird eine positive Zahl") z = N.parse("2") end
  return z
end
local function begin(mm, z, cmd)
  if mm.start == nil then return H.start(z.q) end
  local x = T.number(mm.start)
  if x.neg or Q.value(x.q) <= 0 then warn(cmd .. ": der Startwert muss positiv sein") return H.start(z.q) end
  return x.q
end
-- Zahl als Formel; die Stellen, die mit der Wurzel uebereinstimmen, auf Wunsch unterstrichen
local function formatter(mm, C, z, default)
  local digits = max(0, min(12, floor(R.num(mm.digits, default))))
  local comma = N.decimalsign(C.lang)
  return function(q, correct)
    if mm.format == "fraction" and Q.exact(q) then return q.d == 1 and tostring(q.n) or "\\tfrac{" .. q.n .. "}{" .. q.d .. "}" end
    local s, k = H.agree(q, z.q, digits)
    local short = s
    if Q.exact(q) and s:find("%.") then       -- abbrechende Dezimalzahl ohne Nullen am Ende
      local t = s:gsub("0+$", ""):gsub("%.$", "")
      if Q.cmp(Q.parse(t), q) == 0 then short = t end
    end
    local a, b = short:sub(1, min(k, #short)), short:sub(min(k, #short) + 1)
    local function c(x) return (x:gsub("%.", function() return comma end)) end
    if not correct or a == "" then return c(short) end
    return "\\underline{" .. c(a) .. "}" .. c(b)
  end
end

T.known.arithHeron = "start;iterations;digits;format;correct;blank;gaps;seed;statement;gap;row height"
T.cmd.arithHeron = function(_, mm, C, a)
  local o = C.o
  local z = read(a[1], "arithHeron")
  local n = max(1, min(12, floor(R.num(mm.iterations, 4))))
  local L = H.steps(z.q, begin(mm, z, "arithHeron"), n)
  local show = formatter(mm, C, z, 6)
  local correct = K.bool(mm.correct, false)
  local A = N.tex(z, { lang = C.lang, group = C.fmt.group })
  local blank = K.bool(mm.blank, false)
  local G = mm.gaps and T.gapset(mm.gaps, mm.seed, 3 * n - 1) or {}
  local rows = {}
  for k, e in ipairs(L) do rows[k] = { tostring(k), show(e.x, correct), show(e.y, correct), show(e.m, correct) } end
  local colon = C.lang == "de" and "\\mathbin{:}" or "\\div "
  local head = { C.lang == "de" and "Schritt" or "step", m("x"), m(A .. colon .. "x"), C.lang == "de" and "Mittelwert" or "mean" }
  local X, w = { 0 }, {}
  for c = 1, 4 do
    local v = T.width(head[c]) + 0.35
    for _, r in ipairs(rows) do v = max(v, T.width((r[c]:gsub("underline", ""):gsub("tfrac", "frac"))) + 0.4) end
    w[c], X[c + 1] = v, X[c] + v
  end
  local h = R.num(mm["row height"], mm.format == "fraction" and 0.8 or 0.6)
  o:rect("arith head", 0, 0, X[5], h)
  for c = 1, 4 do o:node("arith head label", { X[c] + w[c] / 2, h / 2 }, head[c]) end
  for k, r in ipairs(rows) do
    local y = -(k - 1) * h
    for c = 1, 4 do
      o:stage(c < 3 and 2 * k - 1 or c == 3 and 2 * k or 2 * k + 1)
      if c == 1 then o:stage(max(1, 2 * k - 1)) end
      local i = 3 * (k - 1) + c - 2                    -- der Startwert ist gegeben und zaehlt nicht
      local hide = c > 1 and i > 0 and (blank or G[i])
      local p = { X[c] + w[c] / 2, y - h / 2 }
      if not hide or C.sol then o:node("arith heron number" .. (hide and ", arith solution" or ""), p, m(r[c])) end
    end
  end
  o:stage(1)
  for k = 1, n - 1 do o:line("arith table", { 0, -k * h }, { X[5], -k * h }) end
  for c = 2, 4 do o:line("arith table", { X[c], h }, { X[c], -n * h }) end
  o:line("arith table frame", { 0, 0 }, { X[5], 0 })
  o:rect("arith table frame", 0, h, X[5], -n * h)
  local gap = K.bool(mm.gap, false)
  if K.bool(mm.statement, gap) then
    o:stage(2 * n + 2)
    local e = L[n].m
    local same = Q.exact(e) and Q.cmp(e * e, z.q) == 0
    local s = m(show(e, false))
    if gap or blank then s = "\\arithgap{" .. s .. "}" end
    o:node("arith heron text, anchor=north west", { 0, -n * h - 0.15 }, m("\\sqrt{" .. A .. "}" .. (same and "=" or "\\approx ") .. "{}") .. s)
    o:track(3, -n * h - 0.75)
  end
end

T.known.arithHeronSquares = "start;iterations;digits;format;width;distance;labels;blank;statement"
T.cmd.arithHeronSquares = function(_, mm, C, a)
  local o = C.o
  local z = read(a[1], "arithHeronSquares")
  local n = max(1, min(8, floor(R.num(mm.iterations, 3))))
  local L = H.steps(z.q, begin(mm, z, "arithHeronSquares"), n)
  local show = formatter(mm, C, z, 3)
  local blank = K.bool(mm.blank, false)
  local sum = 0
  for _, e in ipairs(L) do sum = sum + Q.value(e.x) end
  local unit = R.num(mm.width, 8) / sum
  local right, low = H.drawsquares(o, L, { style = "arith heron", unit = unit, gap = R.num(mm.distance, 0.5), labels = K.bool(mm.labels, true),
    width = function(s) return T.width(s) end,
    label = function(q, k) return blank and k > 1 and "\\arithgap{" .. m(show(q)) .. "}" or m(show(q)) end })
  if K.bool(mm.statement, false) then
    o:stage(n + 1)
    local A = N.tex(z, { lang = C.lang, group = C.fmt.group })
    o:node("arith heron text, anchor=north west", { 0, low - 0.1 }, C.lang == "de" and "Jedes Rechteck hat den Flächeninhalt " .. m(A) .. "." or "Every rectangle has the area " .. m(A) .. ".")
    o:track(min(right, 6), low - 0.7)
  end
end
end
