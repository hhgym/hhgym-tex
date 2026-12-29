-- hhgym-arithmetic-bases.lua -- Zahlensysteme: umrechnen, Stellentafel, Gruppen, Zaehltafel, Rechentafeln
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
local K, D, N, Q, R, warn = T.K, T.D, T.N, T.Q, T.R, T.warn
local B = require("hhgym-arithmetic-calc-radix")
local max, min, floor, ceil = math.max, math.min, math.floor, math.ceil
local trim = K.trim

local function base(v, default)
  if v == nil or v == true then return default end
  local names = { bin = 2, oct = 8, dec = 10, hex = 16 }
  local b = names[trim(v)] or math.tointeger(tonumber(v))
  if not b or b < 2 or b > 1000 then warn("Basis '" .. tostring(v) .. "': erwartet wird eine Zahl von 2 bis 1000") return default end
  return b
end
-- Eingabe zur Basis b: Zahl im System und Dezimalzahl
local function read(s, b)
  if b == 10 and not trim(s):lower():find("^0[xbo]") then
    local z = T.number(s)
    return B.from(z, 10), z
  end
  local x, err = B.parse(s, not (b == 10) and b or nil)
  if not x then warn(err) x = B.parse("0", b) end
  return x, B.value(x)
end
local function groupsize(m, b)      -- Dualzahlen in Vierergruppen
  if m.group == nil then return b == 2 and 4 or nil end
  return tonumber(m.group)
end
local function bmath(x, m, C, index)
  if x.b == 10 then
    local s = N.tex(B.value(x), { lang = C.lang, group = C.fmt.group, format = "decimal" })
    return s .. (index and "_{10}" or "")
  end
  return B.tex(x, { lang = C.lang, group = groupsize(m, x.b), index = index })
end
local function gapped(s, hide) return hide and "\\arithgap{$" .. s .. "$}" or "$" .. s .. "$" end

------------------------------------------------------------------------
-- Text
------------------------------------------------------------------------
T.textknown.arithBase = D.set("from;to;equation;gap;index;group;digits")
T.texts.arithBase = function(a, m, F, lang)
  local C = { lang = lang, fmt = F }
  local x, z = read(a[1], base(m.from, 10))
  local y = B.from(z, base(m.to, 2), floor(R.num(m.digits, 60)))
  local eq = K.bool(m.equation, false)
  local index = K.bool(m.index, true)
  F.group = m.group and "none" or F.group
  local s = "\\ensuremath{" .. bmath(y, m, C, index and (y.b ~= 10 or eq)) .. "}"
  return T.result(m, s, bmath(x, m, C, index), y.open and "\\approx" or "=")
end
T.textknown.arithBaseExpanded = D.set("base;equation;gap;form;zeros;value;group")
T.texts.arithBaseExpanded = function(a, m, F, lang)
  local C = { lang = lang, fmt = F }
  local b = base(m.base, 2)
  local x, z = read(a[1], b)
  local form = type(m.form) == "string" and m.form or "powers"
  local zeros = K.bool(m.zeros, true)
  local L = {}
  local function put(d, k)
    if d == 0 and not zeros then return end
    if form == "powers" then L[#L + 1] = d .. "\\cdot " .. b .. "^{" .. k .. "}"
    else
      local w = k >= 0 and N.tex(N.parse(B.power(b, k)), F) or "\\frac{1}{" .. B.power(b, -k) .. "}"
      if form == "values" then
        if d ~= 0 then L[#L + 1] = N.tex(N.fromq((k >= 0 and Q.new(math.tointeger(tonumber(B.power(b, k))) or 0) or Q.new(1, math.tointeger(tonumber(B.power(b, -k))))) * d), F) end
      else L[#L + 1] = d .. "\\cdot " .. w end
    end
  end
  for i, d in ipairs(x.int) do put(d, #x.int - i) end
  for i, d in ipairs(x.frac) do put(d, -i) end
  if #x.rep > 0 then for i, d in ipairs(x.rep) do put(d, -#x.frac - i) end L[#L + 1] = "\\dots" end
  if #L == 0 then L[1] = "0" end
  local s = table.concat(L, "+")
  if x.neg then s = "-(" .. s .. ")" end
  if K.bool(m.value, true) then
    local v = "$" .. N.tex(z, F) .. "$"
    s = s .. "=" .. (K.bool(m.gap, false) and "\\arithgap{" .. v .. "}" or N.tex(z, F))
    m.gap = nil
  end
  return T.result(m, "\\ensuremath{" .. s .. "}", bmath(x, m, C, true))
end

------------------------------------------------------------------------
-- Umrechnen durch Teilen mit Rest, nach dem Komma durch Malnehmen
------------------------------------------------------------------------
T.known.arithBaseDivision = "to;blank;gaps;seed;arrow;statement;digits;row height"
T.cmd.arithBaseDivision = function(q, m, C, a)
  local o, b = C.o, base(m.to, 2)
  local z = T.number(a[1])
  local Z = B.division(z.int, b)
  local f = B.fraction(z)
  local M = B.multiplication(f, b, floor(R.num(m.digits, 8)))
  local h = max(0.5, R.num(m["row height"], 0))
  local blank = K.bool(m.blank, false)
  local n = #Z * 2 + #M * 2
  local G = m.gaps and T.gapset(m.gaps, m.seed, n) or {}
  local g = 0
  local function cell(s) g = g + 1 return gapped(s, blank or G[g]) end
  local function dec(s) return N.tex(N.parse(s), C.fmt) end
  local colon = C.lang == "de" and "\\mathbin{:}" or "\\div "
  local rest = C.lang == "de" and "Rest" or "remainder"
  local stage = 1
  local xs = 0
  local function arrow(x, y1, y2)
    if K.bool(m.arrow, true) then o:line("arith read arrow", { x, y1 }, { x, y2 }) end
  end
  local wz, wq = 0, 0
  for _, r in ipairs(Z) do wz, wq = max(wz, T.width(dec(r[1]))), max(wq, T.width(dec(r[2]))) end
  if blank or next(G) then wq = max(wq * 1.5, 0.75) end
  local xc = wz + 0.05
  local xe = xc + 0.3 + T.width(tostring(b)) + 0.15
  local xr = xe + 0.45 + wq + 0.2
  local xd = xr + T.width(rest) + 0.55
  local wide = T.width(B.digit(b - 1)) + (b > 10 and b <= 36 and 0.75 or 0)
  for i, r in ipairs(Z) do
    o:stage(i)
    local y = -(i - 1) * h
    o:node("arith base row, inner xsep=0pt, anchor=base east", { xc, y }, "$" .. dec(r[1]) .. "$")
    o:node("arith base row, inner xsep=0pt, anchor=base west", { xc, y }, "${}" .. colon .. b .. "={}$")
    o:node("arith base row, anchor=base west", { xe + 0.42, y }, cell(dec(r[2])))
    o:node("arith base row, anchor=base west", { xr, y }, rest)
    local d = tostring(r[3])
    if r[3] > 9 and b <= 36 then d = d .. "\\to\\mathrm{" .. B.digit(r[3]) .. "}" end
    o:node("arith base row, arith base digit, anchor=base west", { xd, y }, cell(d))
    o:coordinate(C.name .. "-rest-" .. i, { xd + 0.1, y })
    o:track(xc - wz, y + 0.35)
  end
  local gapw = (blank or next(G)) and max(0.8, wide * 1.5 + (b > 10 and 0.35 or 0)) or wide
  local xa = xd + gapw + 0.35
  o:track(xa, 0)
  o:stage(#Z + 1)
  arrow(xa, -(#Z - 1) * h - 0.05, 0.3)
  local bottom = -(#Z - 1) * h
  if #M > 0 then
    local x0 = xa + 0.8
    local wl, wp = 0, 0
    local function show(v) return N.tex(N.fromq(v), { lang = C.lang, group = C.fmt.group, format = f.d and f.d <= 1024 and f.d & (f.d - 1) == 0 and "decimal" or z.rep == "" and z.kind ~= "fraction" and "decimal" or "fraction", reduce = true }) end
    for _, r in ipairs(M) do wl, wp = max(wl, T.width(show(r[1]))), max(wp, T.width(show(r[2]))) end
    if blank or next(G) then wp = max(wp * 1.5, 0.75) end
    local x1 = x0 + wl
    local x2 = x1 + 0.3 + T.width(tostring(b)) + 0.55
    local x3 = x2 + wp + 0.5
    for i, r in ipairs(M) do
      o:stage(#Z + 1 + i)
      local y = -(i - 1) * h
      o:node("arith base row, inner xsep=0pt, anchor=base east", { x1, y }, "$" .. show(r[1]) .. "$")
      o:node("arith base row, inner xsep=0pt, anchor=base west", { x1, y }, "${}\\cdot " .. b .. "={}$")
      o:node("arith base row, anchor=base west", { x2, y }, cell(show(r[2])))
      local d = tostring(r[3])
      if r[3] > 9 and b <= 36 then d = d .. "\\to\\mathrm{" .. B.digit(r[3]) .. "}" end
      o:node("arith base row, arith base digit, anchor=base west", { x3, y }, cell(d))
    end
    if M.period or M.open then
      o:node("arith base row, anchor=base west", { x3, -#M * h }, "$\\vdots$")
    end
    local x4 = x3 + gapw + 0.35
    o:stage(#Z + #M + 2)
    arrow(x4, 0.3, -(#M - 1) * h - 0.05)
    bottom = min(bottom, -(#M - ((M.period or M.open) and 0 or 1)) * h)
    o:track(x4, bottom)
  end
  o:track(0, bottom - 0.15)
  if K.bool(m.statement, false) then
    o:stage(#Z + #M + 3)
    local x = B.from(z, b, floor(R.num(m.digits, 8)))
    local s = bmath(x, m, C, true)
    o:node("arith statement, anchor=base west, inner sep=0pt", { xc - wz, bottom - 0.65 },
      "$" .. bmath(B.from(z, 10), m, C, true) .. (x.open and "\\approx" or "=") .. "{}$" .. gapped(s, blank))
    o:track(0, bottom - 0.85)
  end
end

------------------------------------------------------------------------
-- Gitter fuer Tafeln: Spaltenbreiten W, Zeilenhoehen H, Zelle (z, s)
------------------------------------------------------------------------
local function grid(o, W, H, headrows, headcols)
  local X, Y = { 0 }, { 0 }
  for i, w in ipairs(W) do X[i + 1] = X[i] + w end
  for i, h in ipairs(H) do Y[i + 1] = Y[i] - h end
  local x, y = X[#X], Y[#Y]
  if headrows > 0 then o:rect("arith head", 0, Y[headrows + 1], x, 0) end
  if headcols > 0 then o:rect("arith head", 0, y, X[headcols + 1], 0) end
  local G = { X = X, Y = Y, w = x, h = y }
  function G.at(r, c) return { (X[c] + X[c + 1]) / 2, (Y[r] + Y[r + 1]) / 2 } end
  function G.lines()
    for i = 2, #W do o:line(i == headcols + 1 and "arith table frame" or "arith table", { X[i], 0 }, { X[i], y }) end
    for i = 2, #H do o:line(i == headrows + 1 and "arith table frame" or "arith table", { 0, Y[i] }, { x, Y[i] }) end
    o:rect("arith table frame", 0, y, x, 0)
  end
  return G
end

------------------------------------------------------------------------
-- Stellenwerttafel zur Basis b
------------------------------------------------------------------------
local function readlist(s, from)
  local L = {}
  local sep = s:find(";", 1, true) and ";" or ","
  for _, t in ipairs(K.splittop(s, sep)) do if trim(t) ~= "" then L[#L + 1] = { read(trim(t), from) } end end
  return L
end
T.known.arithBasePlaces = "base;from;head;show;highest;lowest;numbers;blank;gaps;seed;rows;column width;row height"
T.cmd.arithBasePlaces = function(q, m, C, a)
  local o, b = C.o, base(m.base, 2)
  local rows = {}
  local hi, lo = 0, 0
  for _, e in ipairs(readlist(a[1], base(m.from, 10))) do
    local x = B.from(e[2], b, 12)
    local r = { z = e[2], cells = {} }
    for i, d in ipairs(x.int) do r.cells[#x.int - i] = d end
    local f = {}
    for _, d in ipairs(x.frac) do f[#f + 1] = d end
    if #x.rep > 0 then while #f < #x.frac + 2 * #x.rep and #f < 12 do f[#f + 1] = x.rep[(#f - #x.frac) % #x.rep + 1] end r.more = true end
    if r.more or x.open then warn("Die Zahl " .. N.raw(e[2]) .. " hat zur Basis " .. b .. " unendlich viele Stellen, die Tafel zeigt den Anfang") end
    for i, d in ipairs(f) do r.cells[-i] = d end
    hi, lo = max(hi, #x.int - 1), min(lo, -#f)
    rows[#rows + 1] = r
  end
  hi = max(hi, floor(R.num(m.highest, #rows == 0 and 7 or 0)))
  lo = min(lo, floor(R.num(m.lowest, 0)))
  for _ = #rows + 1, floor(R.num(m.rows, #rows == 0 and 1 or 0)) do rows[#rows + 1] = { cells = {}, empty = true } end
  local head = {}
  if m.head ~= "none" then for _, x in ipairs(K.splittop(type(m.head) == "string" and m.head or "powers,values")) do head[#head + 1] = trim(x) end end
  local show = m.show == "counters" and "counters" or "digits"
  if show == "counters" and b > 16 then warn("show=counters: nur bis zur Basis 16") show = "digits" end
  local side = m.numbers == "right" and "right" or (m.numbers == "none" or m.numbers == "false") and "none" or "left"
  local blank = m.blank == true and { digits = true, numbers = true } or T.set(m.blank)
  local W, H, w = {}, {}, show == "counters" and min(b - 1, 5) * 0.2 + 0.25 or 0.62
  local function weight(k)
    if k >= 0 then return N.tex(N.parse(B.power(b, k)), C.fmt) end
    return "\\frac{1}{" .. B.power(b, -k) .. "}"
  end
  local hrow = { powers = 0.58, values = lo < 0 and 0.8 or 0.55 }
  for _, x in ipairs(head) do
    if not hrow[x] then warn("head: '" .. x .. "' gibt es hier nicht (powers, values, none)") end
    H[#H + 1] = hrow[x] or 0.5
    for k = hi, lo, -1 do w = max(w, x == "values" and T.width(weight(k)) * 0.9 + 0.2 or T.width(tostring(b)) + 0.14 * #tostring(k) + 0.25) end
  end
  if b > 36 then w = max(w, 0.18 * #tostring(b) + 0.3) end
  w = R.num(m["column width"], w)
  local wn = 1.1
  for _, r in ipairs(rows) do if not r.empty then r.t = "$" .. N.tex(r.z, C.fmt) .. "$" wn = max(wn, T.width(r.t) + 0.35) end end
  if C.lang ~= "de" then wn = max(wn, 1.4) end
  local first = side == "left" and 1 or 0
  if side == "left" then W[1] = wn end
  for _ = hi, lo, -1 do W[#W + 1] = w end
  if side == "right" then W[#W + 1] = wn end
  local per = 5
  for _, r in ipairs(rows) do
    local h = 0.6
    if show == "counters" then for _, d in pairs(r.cells) do h = max(h, ceil(d / per) * 0.2 + 0.3) end end
    H[#H + 1] = max(h, R.num(m["row height"], 0))
  end
  local G = grid(o, W, H, #head, 0)
  local col = function(k) return first + hi - k + 1 end
  for i, x in ipairs(head) do
    for k = hi, lo, -1 do o:node("arith head label", G.at(i, col(k)), "$" .. (x == "values" and weight(k) or b .. "^{" .. k .. "}") .. "$") end
  end
  local nc = side == "left" and 1 or #W
  G.lines()
  if side ~= "none" then
    local x = side == "left" and G.X[2] or G.X[#W]
    if #head > 1 then      -- Linie zwischen den Kopfzeilen in der Zahlenspalte ueberdecken
      for i = 2, #head do o:line("arith head line", { G.X[nc] + 0.02, G.Y[i] }, { G.X[nc + 1] - 0.02, G.Y[i] }) end
    end
    o:line("arith table frame", { x, 0 }, { x, G.h })
  end
  if side ~= "none" and #head > 0 then
    -- Kopf der Zahlenspalte ueber alle Kopfzeilen
    o:node("arith head label", { (G.X[nc] + G.X[nc + 1]) / 2, G.Y[#head + 1] / 2 }, C.lang == "de" and "Zahl" or "number")
  end
  if lo < 0 then local x = G.X[col(0) + 1] o:line("arith comma", { x, 0 }, { x, G.h }) end
  local list, S = {}, {}
  for i, r in ipairs(rows) do for k = hi, lo, -1 do if r.cells[k] then list[#list + 1] = i .. ":" .. k end end end
  if m.gaps then for n in pairs(T.gapset(m.gaps, m.seed, #list) or {}) do S[list[n]] = true end end
  for i, r in ipairs(rows) do
    o:stage(i + 1)
    for k = hi, lo, -1 do
      local p, d = G.at(#head + i, col(k)), r.cells[k]
      o:coordinate(C.name .. "-" .. i .. "-" .. (k < 0 and "m" .. -k or k), p)
      if d then
        local hide = blank.digits or S[i .. ":" .. k]
        if not hide or C.sol then
          local red = hide and ", arith solution" or ""
          if show == "digits" then o:node("arith digit" .. red, p, "$" .. (b <= 36 and "\\mathrm{" .. B.digit(d) .. "}" or d) .. "$")
          else
            local nr = ceil(d / per)
            for j = 0, d - 1 do
              local x = p[1] + (j % per - (min(d, per) - 1) / 2) * 0.2
              local y = p[2] + ((nr - 1) / 2 - j // per) * 0.2
              o:emit(("\\path[arith counter%s] (%s,%s) circle[radius=0.075];"):format(hide and ", arith solution mark" or "", K.fmt(x), K.fmt(y)))
            end
          end
        end
      end
    end
    if side ~= "none" and r.t and (not blank.numbers or C.sol) then
      o:node("inner sep=1pt" .. (blank.numbers and ", arith solution" or ""), G.at(#head + i, nc), r.t)
    end
  end
end

------------------------------------------------------------------------
-- Gruppen: 4 Dualziffern = 1 Hexadezimalziffer
------------------------------------------------------------------------
T.known.arithBaseGroups = "from;to;blank;gaps;seed;statement"
T.cmd.arithBaseGroups = function(q, m, C, a)
  local o = C.o
  local b, c = base(m.from, 2), base(m.to, 16)
  local x, z = read(a[1], b)
  local small, big = min(b, c), max(b, c)
  local k, p = 0, 1
  while p < big do p, k = p * small, k + 1 end
  if p ~= big or k < 2 then
    warn("arithBaseGroups: " .. big .. " ist keine Potenz von " .. small)
    small, big, k = 2, 16, 4
  end
  local S, G = B.from(z, small), B.from(z, big)
  if #S.rep > 0 then warn("arithBaseGroups: nur abbrechende Zahlen") end
  local L, extra = {}, {}
  local lead = #G.int * k - #S.int
  for i = 1, lead do L[i] = 0; extra[i] = true end
  for _, d in ipairs(S.int) do L[#L + 1] = d end
  local ni = #G.int
  for _, d in ipairs(S.frac) do L[#L + 1] = d end
  while #L < (ni + #G.frac) * k do L[#L + 1] = 0; extra[#L] = true end
  local D = {}
  for _, d in ipairs(G.int) do D[#D + 1] = d end
  for _, d in ipairs(G.frac) do D[#D + 1] = d end
  local blank = K.bool(m.blank, false)
  local P = m.gaps and T.gapset(m.gaps, m.seed, #D) or {}
  local up = b == small                    -- gegeben sind die Dualziffern: gesucht die Gruppe
  local s, gw = 0.3, 0.35
  local x0 = 0
  local dig = function(d) return "$\\mathrm{" .. B.digit(d) .. "}$" end
  for i, d in ipairs(D) do
    o:stage(i)
    if i == ni + 1 then
      o:node("arith digit, anchor=base", { x0 - gw / 2, -0.12 }, "$" .. N.decimalsign(C.lang) .. "$")
      o:node("arith digit, anchor=base", { x0 - gw / 2, -1.22 }, "$" .. N.decimalsign(C.lang) .. "$")
    end
    local w = max(k * s + 0.16, 0.62)
    local xm = x0 + w / 2
    local hide = blank or P[i]
    o:rect("arith base group", x0, -0.25, x0 + w, 0.25)
    for j = 1, k do
      local e = (i - 1) * k + j
      local style = "arith digit, anchor=base"
      if extra[e] then style = style .. ", arith base zero" end
      if not hide or up or C.sol then
        o:node(style .. (hide and not up and ", arith solution" or ""), { xm + (j - (k + 1) / 2) * s, -0.12 }, dig(L[e]))
      end
    end
    o:line("arith base link", { xm, -0.29 }, { xm, -0.83 })
    o:rect("arith base result", xm - 0.31, -1.35, xm + 0.31, -0.85)
    if not hide or not up or C.sol then o:node("arith digit, anchor=base" .. (hide and up and ", arith solution" or ""), { xm, -1.22 }, dig(d)) end
    o:coordinate(C.name .. "-" .. i, { xm, -1.1 })
    x0 = x0 + w + gw
  end
  x0 = x0 - gw
  if K.bool(m.statement, false) then
    o:stage(#D + 1)
    local l, r = up and S or G, up and G or S
    o:node("arith statement, anchor=north", { x0 / 2, -1.5 }, "$" .. bmath(l, m, C, true) .. "={}$" .. gapped(bmath(r, m, C, true), blank))
    o:track(x0 / 2, -2.1)
  end
end

------------------------------------------------------------------------
-- Zaehltafel: dieselben Zahlen in mehreren Systemen
------------------------------------------------------------------------
T.known.arithBaseTable = "bases;columns;blank;gaps;seed;direction;pad;head;row height"
T.cmd.arithBaseTable = function(q, m, C, a)
  local o = C.o
  local bases = {}
  for _, s in ipairs(K.splittop(type(m.bases) == "string" and m.bases or "10,2,8,16")) do bases[#bases + 1] = base(trim(s), 10) end
  local L = {}
  for _, s in ipairs(K.splittop(K.stripbraces(a[1]))) do
    local u, v = s:match("^%s*(%d+)%s*:%s*(%d+)%s*$")
    if u then
      u, v = math.tointeger(tonumber(u)), math.tointeger(tonumber(v))
      if v - u > 300 then warn("arithBaseTable: hoechstens 300 Zahlen") v = u + 300 end
      for i = u, v do L[#L + 1] = N.parse(tostring(i)) end
    elseif trim(s) ~= "" then L[#L + 1] = T.number(s) end
  end
  if #L == 0 then return end
  local names = m.head == "names"
  local nm = C.lang == "de" and { [2] = "dual", [8] = "oktal", [10] = "dezimal", [16] = "hexadezimal" } or
    { [2] = "binary", [8] = "octal", [10] = "decimal", [16] = "hexadecimal" }
  local cells, W, len = {}, {}, {}
  for j, b in ipairs(bases) do
    cells[j], len[j] = {}, 0
    for i, z in ipairs(L) do cells[j][i] = B.from(z, b, 12); len[j] = max(len[j], #cells[j][i].int) end
    local t = names and nm[b] or (C.lang == "de" and "Basis " or "base ") .. b
    cells[j].t = t
    W[j] = T.width(t) * 0.92 + 0.3
    for i in ipairs(L) do
      local x = cells[j][i]
      if K.bool(m.pad, false) and b ~= 10 then while #x.int < len[j] do table.insert(x.int, 1, 0) end end
      x.s = "$" .. bmath(x, { group = "none" }, C, false) .. "$"
      W[j] = max(W[j], T.width(x.s) + 0.3)
    end
  end
  local blank = K.bool(m.blank, false)
  local S = m.gaps and T.gapset(m.gaps, m.seed, #L * (#bases - 1)) or {}
  local h = max(0.5, R.num(m["row height"], 0))
  local across = m.direction == "horizontal"
  local blocks = max(1, floor(R.num(m.columns, 1)))
  local per = ceil(#L / blocks)
  local wa, wh = 0, 0
  for j in ipairs(bases) do wh = max(wh, T.width(cells[j].t) * 0.92 + 0.3) end
  if across then for j in ipairs(bases) do for i in ipairs(L) do wa = max(wa, T.width(cells[j][i].s) + 0.25) end end wa = max(wa, 0.55) end
  local dx, dy = 0, 0
  for k = 1, blocks do
    local from, to = (k - 1) * per + 1, min(#L, k * per)
    if from > to then break end
    o:open(("shift={(%s,%s)}"):format(K.fmt(dx), K.fmt(dy)))
    local w, hh = {}, {}
    if across then
      w[1] = wh
      for _ = from, to do w[#w + 1] = wa end
      for _ in ipairs(bases) do hh[#hh + 1] = h end
    else
      for j in ipairs(bases) do w[j] = W[j] end
      hh[1] = 0.55
      for _ = from, to do hh[#hh + 1] = h end
    end
    o:stage(1)
    local G = grid(o, w, hh, across and 0 or 1, across and 1 or 0)
    G.lines()
    for j in ipairs(bases) do
      o:stage(1)
      o:node("arith head label", across and G.at(j, 1) or G.at(1, j), cells[j].t)
      for i = from, to do
        local hide = j > 1 and (blank or S[(i - 1) * (#bases - 1) + j - 1])
        o:stage(i + 1)
        if not hide or C.sol then
          o:node("arith digit" .. (hide and ", arith solution" or ""), across and G.at(j, i - from + 2) or G.at(i - from + 2, j), cells[j][i].s)
        end
      end
    end
    local bw, bh = G.w, G.h
    o:close()
    o:track(dx, dy) o:track(dx + bw, dy + bh)
    if across then dy = dy + bh - 0.35 else dx = dx + bw + 0.4 end
  end
end

------------------------------------------------------------------------
-- Einmaleins und Einspluseins zur Basis b
------------------------------------------------------------------------
T.known.arithBaseOperations = "base;operation;first;last;mark;blank;gaps;seed;cell"
T.cmd.arithBaseOperations = function(q, m, C, a)
  local o, b = C.o, base(m.base, 2)
  local add = m.operation == "+" or m.operation == "add"
  local lo, hi = floor(R.num(m.first, 0)), floor(R.num(m.last, min(b - 1, 15)))
  if hi - lo > 40 then hi = lo + 40 warn("arithBaseOperations: hoechstens 41 Zeilen") end
  local function num(v) return B.from(N.parse(tostring(v)), b) end
  local function tex(v) return "$" .. B.tex(num(v), { index = false }) .. "$" end
  local w = max(0.55, T.width(tex(add and 2 * hi or hi * hi)) + 0.28)
  w = R.num(m.cell, w)
  local W, H, n = {}, {}, hi - lo + 1
  for i = 1, n + 1 do W[i], H[i] = w, min(w, max(0.55, 0.8 * w)) end
  local G = grid(o, W, H, 1, 1)
  local rows, cols, hit = {}, {}, {}
  for _, s in ipairs(K.splittop(type(m.mark) == "string" and K.stripbraces(m.mark) or "")) do
    local u, v = s:match("^%s*(.-)%s*:%s*(.-)%s*$")
    local x, y = u and B.parse(u, b), v and B.parse(v, b)
    x, y = x and x.int and math.tointeger(tonumber(B.value(x).int)), y and math.tointeger(tonumber(B.value(y).int))
    if x and y and x >= lo and x <= hi and y >= lo and y <= hi then
      local r, c = x - lo + 2, y - lo + 2
      o:rect("arith base line", G.X[1], G.Y[r + 1], G.X[c + 1], G.Y[r])
      o:rect("arith base line", G.X[c], G.Y[r], G.X[c + 1], G.Y[1])
      hit[r .. ":" .. c] = true
    elseif trim(s) ~= "" then warn("mark: '" .. s .. "' liegt nicht in der Tafel (Zeile:Spalte)") end
  end
  G.lines()
  o:node("arith head label", G.at(1, 1), add and "$+$" or "$\\cdot$")
  local S = m.gaps and T.gapset(m.gaps, m.seed, n * n) or {}
  local blank, c = K.bool(m.blank, false), 0
  for i = lo, hi do
    o:stage(1)
    o:node("arith head label", G.at(1, i - lo + 2), tex(i))
    o:node("arith head label", G.at(i - lo + 2, 1), tex(i))
    o:stage(i - lo + 2)
    for j = lo, hi do
      c = c + 1
      local hide = blank or S[c]
      if not hide or C.sol then
        local r = i - lo + 2 .. ":" .. j - lo + 2
        o:node("arith digit" .. (hit[r] and ", arith digit new" or "") .. (hide and ", arith solution" or ""), G.at(i - lo + 2, j - lo + 2), tex(add and i + j or i * j))
      end
    end
  end
end
end
