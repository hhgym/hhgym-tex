-- hhgym-arithmetic-written.lua -- schriftliche und halbschriftliche Rechenverfahren, Ueberschlag
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Die Ziffern, Uebertraege und Schritte liefert hhgym-arithmetic-calc-written.lua.
return function(T)
local K, D, N, Q, R, warn = T.K, T.D, T.N, T.Q, T.R, T.warn
local W = require("hhgym-arithmetic-calc-written")
local max, min, floor = math.max, math.min, math.floor
local trim = K.trim

local function m(s) return "$" .. s .. "$" end
local function colon(lang) return lang == "de" and "\\mathbin{:}" or "\\div " end
local function dot(lang) return lang == "de" and "\\cdot " or "\\times " end
local function sign(op, lang) return op == "*" and dot(lang) or op == ":" and colon(lang) or op end
local function word(C, de, en) return C.lang == "de" and de or en end
local radix = require("hhgym-arithmetic-calc-radix")
local function tex(z, C)
  if C.base then                               -- andere Basis: Index an jeder Zahl
    if type(z) == "string" then z = { int = z } end
    local function list(t) local L = {} for c in (t or ""):gmatch("%w") do L[#L + 1] = tonumber(c, 36) end return L end
    return radix.tex({ b = C.base, int = list(z.int), frac = list(z.frac), rep = list(z.rep) }, { lang = C.lang })
  end
  return N.tex(type(z) == "string" and N.parse(z) or { int = z.int, frac = z.frac, rep = z.rep or "", kind = "decimal" }, { lang = C.lang, group = C.fmt.group })
end
local function qtex(q, C) return N.tex(N.fromq(q), { lang = C.lang, group = C.fmt.group, format = "decimal" }) end
local function q(z) return N.make(false, z.int, z.frac).q end
local function lhs(op, L, C)
  local s = {}
  for i, z in ipairs(L) do s[i] = tex(z, C) end
  return table.concat(s, sign(op, C.lang))
end
local function rng(seed) return require("hhgym-cas-num").rng(floor(R.num(seed, 1))) end

-- Aufgabe lesen; want = erlaubtes Zeichen
local sample = { ["+"] = "347+285", ["-"] = "532-185", ["*"] = "347*26", [":"] = "3656:8" }
local sampleb = { ["+"] = "1011+110", ["-"] = "1011-110", ["*"] = "1011*101", [":"] = "1100:11" }
local function task(s, want, cmd, b)
  local sample = b and sampleb or sample
  local op, L = W.parse(s, b)
  if not op then warn(L) op, L = W.parse(sample[want or "+"], b) end
  if want and op ~= want then
    warn("\\" .. cmd .. ": erwartet wird eine Aufgabe mit '" .. want .. "' statt '" .. op .. "'")
    op, L = W.parse(sample[want], b)
  end
  if op == "-" and W.negative(L, b) then
    warn("Das Ergebnis von " .. s .. " ist negativ; gerechnet wird mit vertauschten Zahlen")
    if #L == 2 then L[1], L[2] = L[2], L[1] else op, L = W.parse(sample["-"], b) end
  end
  return op, L
end

------------------------------------------------------------------------
-- Ueberschlag
------------------------------------------------------------------------
local function lead(z)         -- Stelle der ersten Ziffer ungleich 0
  local s = z.int .. z.frac .. (z.rep or "")
  local i = s:find("[1-9]")
  return i and #z.int - i or nil
end
local function rounded(z, k) return N.round({ int = z.int, frac = z.frac, rep = z.rep or "", neg = false }, k) end
local function estimate(op, L, place)
  local E = {}
  if op == "+" or op == "-" then
    local k = place
    if not k then
      k = -99
      for _, z in ipairs(L) do k = max(k, lead(z) or -99) end
      if k == -99 then k = 0 end
      -- so fein, dass kein Summand verschwindet
      for _, z in ipairs(L) do while lead(z) and k > lead(z) and Q.iszero(rounded(z, k).q) do k = k - 1 end end
    end
    for i, z in ipairs(L) do E[i] = rounded(z, k) end
  elseif op == "*" then
    for i, z in ipairs(L) do E[i] = rounded(z, place or lead(z) or 0) end
  else
    local d = rounded(L[2], lead(L[2]) or 0)
    local x = N.fromq(q(L[1]) / d.q)
    x = rounded(x, lead(x) or 0)
    E = { N.fromq(x.q * d.q), d }
  end
  local r = E[1].q
  for i = 2, #E do
    local y = E[i].q
    if op == "+" then r = r + y elseif op == "-" then r = r - y elseif op == "*" then r = r * y else r = r / y end
  end
  return E, r
end
local function estimatetex(op, L, C, place)
  local E, r = estimate(op, L, place)
  local s = {}
  for i, z in ipairs(E) do s[i] = tex(z, C) end
  return table.concat(s, sign(op, C.lang)), qtex(r, C)
end
T.textknown.arithEstimate = D.set("equation;gap;place;group")
T.texts.arithEstimate = function(a, mm, F, lang)
  local C = { lang = lang, fmt = F }
  local op, L = task(a[1], nil, "arithEstimate")
  local s, r = estimatetex(op, L, C, mm.place and T.place(mm.place))
  local gap = K.bool(mm.gap, false)
  if gap then s, r = "\\arithgap{$" .. s .. "$}", "\\arithgap{$" .. r .. "$}" end
  return "\\ensuremath{" .. (K.bool(mm.equation, false) and lhs(op, L, C) .. "\\approx " or "") .. s .. "=" .. r .. "}"
end

------------------------------------------------------------------------
-- Probe
------------------------------------------------------------------------
local function check(op, L, S, C)
  local res = tex(S.result, C)
  if op == "+" then
    local s = { res }
    for i = 2, #L do s[i] = tex(L[i], C) end
    return table.concat(s, "-"), tex(L[1], C)
  elseif op == "-" then
    local s = { res }
    for i = 2, #L do s[i] = tex(L[i], C) end
    return table.concat(s, "+"), tex(L[1], C)
  elseif op == "*" then return tex(L[2], C) .. dot(C.lang) .. tex(L[1], C), res end
  if S.open or S.result.rep ~= "" then return nil end
  local a, b = L[1], L[2]
  if S.moved then a, b = S.dividend, S.divisor end
  return res .. dot(C.lang) .. tex(b, C) .. (S.rest and S.rest ~= "0" and "+" .. tex(S.rest, C) or ""), tex(a, C)
end

------------------------------------------------------------------------
-- Schema zeichnen
------------------------------------------------------------------------
local function blob(o, x, y, s, r)        -- Klecks um (x, y)
  local P, n = {}, 11
  for i = 1, n do
    local w = 2 * math.pi * i / n
    local d = s * (0.4 + 0.2 * r.uniform())
    P[i] = { x + d * math.cos(w), y + d * math.sin(w) }
  end
  o:poly("arith blot", P, true)
end
local places = { de = { [0] = "Einer", "Zehner", "Hunderter", "Tausender", [-1] = "Zehntel", [-2] = "Hundertstel", [-3] = "Tausendstel" },
  en = { [0] = "ones", "tens", "hundreds", "thousands", [-1] = "tenths", [-2] = "hundredths", [-3] = "thousandths" } }
local function mistake(S, C)
  local w = S.wrong
  local p = w.place and not w.column and (places[C.lang] or places.en)[w.place]
  if w.kind == "carry" then return word(C, "Übertrag vergessen", "forgotten to carry") .. (p and word(C, " bei: ", ", place: ") .. p or "")
  elseif w.kind == "swap" then return word(C, "kleinere von der größeren Ziffer abgezogen", "smaller digit taken from the larger one")
  elseif w.kind == "exchange" then return word(C, "Stelle nach dem Entbündeln nicht verkleinert", "place not reduced after the exchange") .. (p and ": " .. p or "")
  elseif w.kind == "shift" then return word(C, "Teilprodukte nicht eingerückt", "partial products not shifted")
  elseif w.kind == "zero" then return word(C, "Null im Ergebnis vergessen", "zero missing in the quotient")
  else return word(C, "Rest vergessen", "remainder missing") end
end

local common = "cell;row height;carries;blank;gaps;blots;seed;error;estimate;check;statement;pad;base"
local function written(want, cmd, options)
  return function(_, mm, C, a)
    local o = C.o
    local b = mm.base and ({ bin = 2, oct = 8, dec = 10, hex = 16 })[mm.base] or math.tointeger(tonumber(mm.base or 10))
    if not b or b < 2 or b > 36 then warn("\\" .. cmd .. ": base ist eine Zahl von 2 bis 36") b = 10 end
    if b ~= 10 then C.base = b end
    local op, L = task(a[1], want, cmd, C.base)
    local opt = options(mm, C)
    opt.base = b
    opt.pad = K.bool(mm.pad, true)
    local right, err = W.build(op, L, opt)
    if not right then warn(err) op, L = W.parse((C.base and sampleb or sample)[want], C.base) right = W.build(op, L, opt) end
    local S = right
    local seed = floor(R.num(mm.seed, 1))
    if mm.error and mm.error ~= "false" then
      opt.err = { kind = type(mm.error) == "string" and mm.error ~= "true" and mm.error or nil, pick = seed - 1 }
      S = W.build(op, L, opt)
      if not S.wrong then warn("error: in " .. a[1] .. " gibt es fuer diesen Fehler keine Stelle") end
    end
    local grid = K.bool(mm.grid, false)
    local s = R.num(mm.cell, grid and R.num(mm["grid step"], 0.5) or 0.36)
    local h = R.num(mm["row height"], grid and s or 0.46)
    local blank = K.bool(mm.blank, false)
    local H = {}               -- Kleckse und Luecken nach Zellnummer
    local kind
    if mm.blots then
      kind = "blot"
      H = W.blots(op, L, opt, mm.blots == true and 3 or floor(R.num(mm.blots, 3)), rng(seed))
    elseif mm.gaps then
      kind = "gap"
      local list = {}
      for i, x in ipairs(S.cells) do if x.kind == "digit" and not x.given then list[#list + 1] = i end end
      for i in pairs(T.pickgaps(mm.gaps, mm.seed, #list) or {}) do H[list[i]] = true end
    end
    local carries = K.bool(mm.carries, true)
    -- Zeilen: Hoehe und Grundlinie
    local rows, y = 0, {}
    for _, x in ipairs(S.cells) do rows = max(rows, x.r) end
    local used = {}            -- ohne Uebertraege keine Zeile dafuer
    for _, x in ipairs(S.cells) do used[x.r] = true end
    local yy = 0
    for r = 0, rows do
      local small = S.small[r]
      local hr = small and (grid and h or r == 0 and 0.36 or 0.3) or h
      if small and (not carries or not used[r] and not blank and not kind) then hr = 0 end
      y[r] = { top = yy, mid = yy - hr / 2, bottom = yy - hr }
      yy = yy - hr
    end
    local lo, hi = 99, -99
    for _, x in ipairs(S.cells) do lo, hi = min(lo, x.c), max(hi, x.c) end
    local function X(c) return (c - lo + 0.5) * s end
    local r0 = rng(seed + 7)
    if S.moved and op == ":" then      -- urspruengliche Aufgabe
      o:node("arith written note, anchor=base west", { 0, grid and h / 2 - 0.115 or 0.22 }, m(lhs(op, L, C) .. "="))
      o:track(0, grid and h or 0.5) o:track(T.width(lhs(op, L, C)) + 0.5, 0.5)
    end
    local style = { digit = "arith written", carry = "arith carry", zero = "arith written zero", sign = "arith written", new = "arith carry" }
    local red = {}
    if S.wrong and C.sol then      -- falsche Ziffern des Ergebnisses
      local t = {}
      for _, x in ipairs(right.cells) do t[x.r .. ":" .. x.c] = x.t end
      for i, x in ipairs(S.cells) do if x.kind == "digit" and not x.given and t[x.r .. ":" .. x.c] ~= x.t then red[i] = true end end
    end
    for i, x in ipairs(S.cells) do
      o:stage(x.stage)
      local p = { X(x.c), y[x.r].mid - 0.115 }
      local small = x.kind == "carry" or x.kind == "new"
      local computed = not x.given and x.kind ~= "zero" and not (x.kind == "sign" and x.stage == 1)
      local hide = computed and blank or H[i] or small and (kind == "blot")
      local show = not hide or C.sol
      if small and not carries then show = false end
      if small then p[2] = p[2] + 0.02 end
      local t = x.kind == "sign" and (x.t == "*" and "$\\cdot$" or x.t == "x" and "$\\times$" or x.t == ":" and (C.lang == "de" and "$:$" or "$\\div$") or
        x.t == "..." and "$\\dots$" or x.t == "R" and "R" or "$" .. x.t .. "$") or m(b > 10 and "\\mathrm{" .. x.t .. "}" or x.t)
      if H[i] then
        if kind == "gap" then o:rect("arith written gap", X(x.c) - 0.15, y[x.r].mid - 0.18, X(x.c) + 0.15, y[x.r].mid + 0.18)
        elseif not C.sol then blob(o, X(x.c), y[x.r].mid, max(s, 0.4), r0)
        else o:rect("arith written gap", X(x.c) - 0.15, y[x.r].mid - 0.18, X(x.c) + 0.15, y[x.r].mid + 0.18) end
      end
      if show then
        o:node(style[x.kind] .. (red[i] and ", arith written wrong" or "") .. (hide and ", arith solution" or "") .. ", anchor=base", p, t)
      else o:track(p[1], p[2]) end
      if x.struck and carries and (not blank or C.sol) and kind ~= "blot" then
        o:stage(x.struck)
        o:line("arith struck" .. (blank and ", arith solution line" or ""), { p[1] - 0.12, y[x.r].mid - 0.17 }, { p[1] + 0.12, y[x.r].mid + 0.17 })
      end
    end
    for _, c in ipairs(S.commas) do
      o:stage(c.stage or 1)
      if c.given or not blank or C.sol then
        o:node("arith written, anchor=base" .. ((blank and not c.given) and ", arith solution" or ""), { X(c.c) + s / 2, y[c.r].mid - 0.115 }, m(N.decimalsign(C.lang)))
      end
    end
    for _, l in ipairs(S.lines) do
      if not blank or C.sol or (l.stage or 1) == 1 then
        o:stage(l.stage or 1)
        local yl = y[l.r].bottom
        o:line("arith written line" .. ((blank and (l.stage or 1) > 1) and ", arith solution line" or ""), { X(l.c1) - s / 2, yl }, { X(l.c2) + s / 2, yl })
      end
    end
    if S.over and (not blank or C.sol) then
      o:stage(S.over.stage)
      local yl = y[S.over.r].mid + 0.18
      o:line("arith period" .. (blank and ", arith solution line" or ""), { X(S.over.c1) - 0.1, yl }, { X(S.over.c2) + 0.1, yl })
    end
    if S.bracket then
      o:stage(1)
      local b = S.bracket
      local xl, yt, yb = X(b.c1) - s / 2, y[b.r].top, y[b.r].bottom
      o:line("arith written line", { xl, yt }, { X(b.c2) + s / 2, yt })
      o:emit(("\\draw[arith written line] (%s,%s) to[bend left=25] (%s,%s);"):format(K.fmt(xl), K.fmt(yt), K.fmt(xl - 0.06), K.fmt(yb)))
    end
    o:coordinate(C.name .. "-top", { X(hi), y[0].mid })
    o:coordinate(C.name .. "-bottom", { X(hi), yy })
    o:track(X(lo) - s / 2, yy) o:track(X(hi) + s / 2, 0)
    -- Zeilen darunter
    local yb, hb = yy - (grid and 0 or 0.15), grid and h or 0.5
    local n = S.steps
    local function below(label, l, r, rel, hide)
      n = n + 1
      o:stage(n)
      yb = yb - hb
      local s1 = (label and label .. "\\enspace " or "") .. "$" .. l .. (rel or "=") .. "{}$" .. (hide and "\\arithgap{" .. m(r) .. "}" or m(r))
      o:node("arith written note, anchor=base west", { X(lo) - s / 2, yb + hb / 2 - 0.115 }, s1)
      o:track(X(lo) - s / 2 + T.width((label or "") .. l .. r) * 1.05 + 0.9, yb)
    end
    if mm.estimate and mm.estimate ~= "false" and C.base then warn("estimate: Ueberschlag gibt es nur im Zehnersystem")
    elseif mm.estimate and mm.estimate ~= "false" then
      local l, r = estimatetex(op, L, C, mm.estimate ~= true and mm.estimate ~= "true" and T.place(mm.estimate) or nil)
      if blank then l, r = l, r end
      below(word(C, "Überschlag:", "Estimate:"), blank and "\\arithgap{" .. m(l) .. "}" or l, r, "=", blank)
    end
    if K.bool(mm.check, false) then
      local l, r = check(op, L, right, C)
      if l then below(word(C, "Probe:", "Check:"), blank and "\\arithgap{" .. m(l) .. "}" or l, r, "=", blank)
      else warn("check: zu einem gerundeten oder periodischen Ergebnis gibt es keine Probe") end
    end
    local function full(Z)
      if Z.open and C.base then return tex(Z.result, C) .. "\\dots" end
      if Z.open then return tex(rounded(N.fromq(q(L[1]) / q(L[2])), -opt.digits), C) end
      return tex(Z.result, C) .. (Z.rest and Z.rest ~= "0" and "\\;\\text{R}\\;" .. (C.base and tex(Z.rest, C) or Z.rest) or "")
    end
    if K.bool(mm.statement, false) then below(nil, lhs(op, L, C), full(S.wrong and C.sol and right or S), (S.open or S.wrong and not C.sol) and (S.open and "\\approx " or "=") or "=", blank or kind ~= nil) end
    if S.wrong and C.sol then
      n = n + 1
      o:stage(n)
      yb = yb - hb
      local t = word(C, "Fehler: ", "Mistake: ") .. mistake(S, C) .. word(C, "; richtig: ", "; correct: ") .. m(full(right))
      o:node("arith written note, arith solution, anchor=base west", { X(lo) - s / 2, yb + hb / 2 - 0.115 }, t)
      o:track(X(lo) - s / 2 + T.width(t) * 0.95 + 0.3, yb)
    end
  end
end
T.known.arithAdd = common
T.cmd.arithAdd = written("+", "arithAdd", function() return {} end)
T.known.arithSubtract = common .. ";method"
T.cmd.arithSubtract = written("-", "arithSubtract", function(mm)
  local w = mm.method
  if w and w ~= "complement" and w ~= "regroup" then warn("method: complement oder regroup") end
  return { method = w == "regroup" and "regroup" or "complement" }
end)
T.known.arithMultiply = common .. ";order;layout;zeros;one by one"
T.cmd.arithMultiply = written("*", "arithMultiply", function(mm, C)
  local l = type(mm.layout) == "string" and mm.layout or C.lang == "de" and "line" or "stacked"
  return { layout = l, order = type(mm.order) == "string" and mm.order or nil, zeros = K.bool(mm.zeros, true), single = K.bool(mm["one by one"], false) }
end)
T.known.arithDivide = common .. ";layout;zeros;remainder;digits;minus;one by one"
T.cmd.arithDivide = written(":", "arithDivide", function(mm, C)
  local l = type(mm.layout) == "string" and mm.layout or C.lang == "de" and "line" or "bracket"
  local o = { layout = l, zeros = K.bool(mm.zeros, true), digits = floor(R.num(mm.digits, 8)), minus = K.bool(mm.minus, false),
    single = K.bool(mm["one by one"], false) }
  if mm.remainder ~= nil then o.remainder = K.bool(mm.remainder, true) end
  return o
end)

------------------------------------------------------------------------
-- Halbschriftlich: Zerlegung in Zeilen
------------------------------------------------------------------------
local function parts(z)                       -- 347 -> 300, 40, 7
  local P = {}
  for _, t in ipairs(N.terms(N.make(false, z.int, z.frac))) do P[#P + 1] = N.shift(N.parse(tostring(t[1])), t[2]).q end
  if #P == 0 then P[1] = Q.new(0) end
  return P
end
local function up(z)                          -- naechste glatte Zahl
  local k = lead(z) or 0
  local r = rounded(z, k)
  if Q.cmp(r.q, q(z)) <= 0 then r = N.fromq(rounded(z, k).q + N.shift(N.parse("1"), k).q) end
  return r.q
end
local function lines(op, L, method)
  local a, b = q(L[1]), q(L[2])
  local out = {}
  local function put(l, s, r, res) out[#out + 1] = { l = l, op = s, r = r, res = res } return res end
  if op == "+" or op == "-" then
    local f = op == "+" and function(x, y) return x + y end or function(x, y) return x - y end
    if method == "places" and op == "+" then
      local A, B, X = {}, {}, {}
      local hi, lo = -99, 99
      for _, x in ipairs { { A, L[1] }, { B, L[2] } } do
        for _, t in ipairs(N.terms(N.make(false, x[2].int, x[2].frac))) do
          x[1][t[2]] = N.shift(N.parse(tostring(t[1])), t[2]).q
          hi, lo = max(hi, t[2]), min(lo, t[2])
        end
      end
      for k = hi, lo, -1 do if A[k] or B[k] then X[#X + 1] = put(A[k] or Q.new(0), op, B[k] or Q.new(0), (A[k] or Q.new(0)) + (B[k] or Q.new(0))) end end
      return out, a + b, X
    elseif method == "compensate" then
      local r = up(L[2])
      local x = put(a, op, r, f(a, r))
      put(x, op == "+" and "-" or "+", r - b, f(a, b))
      if op == "-" and Q.cmp(a, r) < 0 then return nil end
      return out, f(a, b)
    elseif method == "complete" and op == "-" then
      local x, X = b, {}
      -- ergaenzen bis zur naechsten glatten Zahl, dann bis zum Minuenden
      for k = -#L[2].frac, 14 do
        local _, h, exact = N.neighbours(N.fromq(x), k)
        if not exact and Q.cmp(h.q, a) <= 0 then
          local d = h.q - x
          out[#out + 1] = { l = x, op = "+", r = d, res = h.q, find = true }
          X[#X + 1] = d
          x = h.q
        end
      end
      if Q.cmp(x, a) < 0 then out[#out + 1] = { l = x, op = "+", r = a - x, res = a, find = true } X[#X + 1] = a - x end
      return out, a - b, X
    end
    local x = a
    for _, p in ipairs(parts(L[2])) do x = put(x, op, p, f(x, p)) end
    return out, x
  elseif op == "*" then
    if method == "compensate" then
      local first = Q.cmp(up(L[1]) - a, up(L[2]) - b) <= 0
      local z, w = first and L[1] or L[2], first and b or a
      local r = up(z)
      local d = r - q(z)
      local x, y
      if first then x = put(r, op, w, r * w) y = put(d, op, w, d * w) else x = put(w, op, r, r * w) y = put(w, op, d, d * w) end
      put(x, "-", y, x - y)
      return out, a * b
    end
    local X = {}
    local P = parts(L[2])
    if #P > 1 then for _, p in ipairs(P) do X[#X + 1] = put(a, op, p, a * p) end
    else for _, p in ipairs(parts(L[1])) do X[#X + 1] = put(p, op, b, p * b) end end
    return out, a * b, X
  end
  -- Division: passende Vielfache abspalten
  local S = W.build(":", L, { remainder = #L[1].frac == 0 and #L[2].frac == 0 or nil })
  if S.open or S.result.rep ~= "" then return nil end
  local X = {}
  for _, p in ipairs(parts(S.result)) do X[#X + 1] = put(p * b, op, b, p) end
  return out, q(S.result), X, S.rest and S.rest ~= "0" and S.rest or nil
end
T.known.arithPartial = "method;blank;gaps;seed;row height"
T.cmd.arithPartial = function(_, mm, C, a)
  local o = C.o
  local op, L = task(a[1], nil, "arithPartial")
  if #L > 2 then warn("arithPartial: nur zwei Zahlen") L = { L[1], L[2] } end
  local method = type(mm.method) == "string" and mm.method or (op == "*" or op == ":") and "places" or "steps"
  local allowed = { ["+"] = "steps;places;compensate", ["-"] = "steps;compensate;complete", ["*"] = "places;compensate", [":"] = "places" }
  if not D.set(allowed[op])[method] then
    warn("arithPartial: method=" .. method .. " gibt es bei '" .. op .. "' nicht (" .. allowed[op] .. ")")
    method = allowed[op]:match("^[^;]+")
  end
  local Z, res, X, rest = lines(op, L, method)
  if not Z then
    warn("arithPartial: fuer " .. a[1] .. " passt dieses Verfahren nicht")
    if op == ":" then op, L = W.parse(sample[":"]) end
    Z, res, X, rest = lines(op, L, op == ":" and "places" or "steps")
  end
  local h = R.num(mm["row height"], 0.55)
  local blank = K.bool(mm.blank, false)
  local G = mm.gaps and T.gapset(mm.gaps, mm.seed, #Z) or {}
  local wl = T.width(lhs(op, L, C)) + 0.4
  local wr = T.width(qtex(res, C))
  for _, l in ipairs(Z) do
    wl = max(wl, T.width(qtex(l.l, C) .. qtex(l.r, C)) + 0.6)
    wr = max(wr, T.width(qtex(l.res, C)))
  end
  local sum
  if X and #X > 1 then
    local s = {}
    for i, x in ipairs(X) do s[i] = qtex(x, C) end
    sum = table.concat(s, "+")
    wl = max(wl, T.width(sum) + 0.2 + 0.2 * (#X - 1))
  end
  local function row(i, l, r, hl, hr, style)
    local y = -i * h
    if hl then l = "\\arithgap{" .. m(l) .. "}" else l = m(l) end
    o:node("arith written note, inner xsep=0pt, anchor=base east", { wl, y }, l)
    o:node("arith written note, inner xsep=0pt, anchor=base west", { wl, y }, "${}={}$" .. (hr and "\\arithgap{" .. m(r) .. "}" or m(r)))
    o:track(0, y + 0.35) o:track(wl + 0.6 + wr * ((blank or next(G)) and 1.5 or 1), y - 0.15)
  end
  o:stage(1)
  o:emit("%")
  local total = qtex(res, C) .. (rest and "\\;\\text{R}\\;" .. rest or "")
  o:stage(1)
  o:node("arith written note, inner xsep=0pt, anchor=base east", { wl, 0 }, m(lhs(op, L, C)))
  o:node("arith written note, inner xsep=0pt, anchor=base west", { wl, 0 }, "${}={}$")
  o:track(0, 0.35)
  o:line("arith written line", { 0, -0.17 }, { wl + 0.6 + wr * ((blank or next(G)) and 1.5 or 1), -0.17 })
  for i, l in ipairs(Z) do
    o:stage(i + 1)
    local hide = blank or G[i]
    if l.find then
      local y = -i * h
      local d = qtex(l.r, C)
      o:node("arith written note, inner xsep=0pt, anchor=base east", { wl, y }, "$" .. qtex(l.l, C) .. "+{}$" .. (hide and "\\arithgap{" .. m(d) .. "}" or m("\\mathbf{" .. d .. "}")))
      o:node("arith written note, inner xsep=0pt, anchor=base west", { wl, y }, "${}=" .. qtex(l.res, C) .. "$")
      o:track(0, y - 0.15)
    else row(i, qtex(l.l, C) .. sign(l.op, C.lang) .. qtex(l.r, C), qtex(l.res, C), false, hide) end
  end
  local n = #Z
  if sum then
    n = n + 1
    o:stage(n + 1)
    row(n, sum, qtex(res, C), blank, blank)
  end
  o:stage(n + 2)
  o:node("arith written note, inner xsep=0pt, anchor=base west", { wl, 0 }, "${}\\phantom{{}={}}$" .. (blank and "\\arithgap{" .. m(total) .. "}" or m(total)))
end

------------------------------------------------------------------------
-- Malkreuz
------------------------------------------------------------------------
T.known.arithCross = "blank;gaps;seed;sums;statement;row height;column width"
T.cmd.arithCross = function(_, mm, C, a)
  local o = C.o
  local op, L = task(a[1], "*", "arithCross")
  local A, B = parts(L[1]), parts(L[2])
  local sums = K.bool(mm.sums, true) and (#A > 1 or #B > 1)
  local both = sums and #B > 1
  local col = sums and #A > 1
  local total = q(L[1]) * q(L[2])
  local w = 0.8
  for _, x in ipairs { total, A[1], B[1], A[1] * B[1] } do w = max(w, T.width(qtex(x, C)) + 0.3) end
  w = R.num(mm["column width"], w)
  local h = R.num(mm["row height"], 0.6)
  local nc, nr = #A + 1, #B + 1
  local xr, yb = nc * w, -nr * h
  o:rect("arith head", 0, -h, xr, 0) o:rect("arith head", 0, yb, w, 0)
  for i = 1, nc do o:line(i == 1 and "arith table frame" or "arith table", { i * w, 0 }, { i * w, i < nc and yb or yb }) end
  for i = 1, nr do o:line(i == 1 and "arith table frame" or "arith table", { 0, -i * h }, { xr, -i * h }) end
  o:rect("arith table frame", 0, yb, xr, 0)
  local function cell(c, r, s, style, hide)
    local p = { (c + 0.5) * w, -(r + 0.5) * h }
    if not hide or C.sol then o:node((style or "arith digit") .. (hide and ", arith solution" or ""), p, m(s)) else o:track(p[1], p[2]) end
  end
  cell(0, 0, dot(C.lang))
  for i, x in ipairs(A) do cell(i, 0, qtex(x, C)) end
  local blank = K.bool(mm.blank, false)
  local G = mm.gaps and T.gapset(mm.gaps, mm.seed, #A * #B) or {}
  local n = 0
  for j, y in ipairs(B) do
    o:stage(1)
    cell(0, j, qtex(y, C))
    for i, x in ipairs(A) do
      n = n + 1
      o:stage(n + 1)
      cell(i, j, qtex(x * y, C), nil, blank or G[n])
    end
  end
  local z = n + 2
  if col then      -- Zeilensummen rechts
    for j, y in ipairs(B) do
      o:stage(z)
      o:line("arith table", { xr + w, -j * h }, { xr + w, -(j + 1) * h })
      if j == 1 then o:line("arith table", { xr, -h }, { xr + w, -h }) end
      o:line("arith table", { xr, -(j + 1) * h }, { xr + w, -(j + 1) * h })
      cell(nc, j, qtex(q(L[1]) * y, C), nil, blank)
    end
  end
  if both then
    if not col then nc = 1 end
    o:stage(z + 1)
    local x0 = col and xr or w
    o:rect("arith cross total", x0, yb - h, x0 + w, yb)
    local p = { x0 + w / 2, yb - h / 2 }
    if not blank or C.sol then o:node("arith digit" .. (blank and ", arith solution" or ""), p, m(qtex(total, C))) end
  end
  if K.bool(mm.statement, false) then
    o:stage(z + 2)
    local y = yb - (both and h or 0) - 0.5
    o:node("arith written note, inner xsep=0pt, anchor=base west", { 0, y }, m(lhs("*", L, C) .. "={}") .. (blank and "\\arithgap{" .. m(qtex(total, C)) .. "}" or m(qtex(total, C))))
    o:track(0, y - 0.15)
  end
end
end
