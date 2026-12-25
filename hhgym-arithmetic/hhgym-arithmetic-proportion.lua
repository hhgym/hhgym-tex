-- hhgym-arithmetic-proportion.lua -- Dreisatz, Prozentrechnung, Zuordnungen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
local K, D, N, Q, R, warn = T.K, T.D, T.N, T.Q, T.R, T.warn
local max, min, floor, ceil, abs = math.max, math.min, math.floor, math.ceil, math.abs
local trim, fmt = K.trim, K.fmt
local function m(s) return "$" .. s .. "$" end
local function val(q) return Q.value(q) end
local function pt(x, y) return "(" .. fmt(x) .. "," .. fmt(y) .. ")" end
local one, hundred = Q.new(1), Q.new(100)

------------------------------------------------------------------------
-- Zahlen und Texte
------------------------------------------------------------------------
-- S = Schreibweise eines Bildes: S.q(q, spalte, percent), S.z(z, spalte)
local function list(v)
  local L = {}
  if type(v) == "string" then for _, x in ipairs(K.splittop(K.stripbraces(v))) do L[#L + 1] = trim(K.stripbraces(trim(x))) end end
  return L
end
local function writer(mm, lang, group, units)
  local S = {}
  local F = { lang = lang, group = group }
  local digits = mm.digits and floor(R.num(mm.digits, 2))
  units = units or list(mm.units)
  local function unit(k) return units[k] and units[k] ~= "" and "\\,\\text{" .. units[k] .. "}" or "" end
  -- berechneter Wert; zweiter Rueckgabewert: gerundet
  function S.q(q, k, percent)
    if percent then q = q * 100 end
    local z = N.fromq(q)
    local rounded = false
    if digits and not percent then
      local r = N.round(z, -digits)
      rounded = z.rep ~= "" or Q.cmp(r.q, z.q) ~= 0
      z = r
    elseif mm.format == "fraction" or mm.format == "mixed" then
      local u = percent and "\\,\\%" or unit(k)
      return N.tex(z, { lang = lang, group = group, format = mm.format }) .. u, false
    end
    return N.tex(z, F) .. (percent and "\\,\\%" or unit(k)), rounded
  end
  function S.z(z, k)                                   -- eingegebener Wert, wie er dasteht
    if z.kind == "percent" then return N.tex(z, F) end
    return N.tex(z, { lang = lang, group = group, reduce = false }) .. unit(k)
  end
  function S.plain(q) return N.tex(N.fromq(q), F) end
  return S
end
-- Faktor von u nach v als Rechenbefehl; flip = umgekehrte Richtung (antiproportional)
local function step(u, v, flip, S, lang)
  local r = v / u
  if flip then r = one / r end
  local up = Q.cmp(r, one) >= 0
  local a = up and r or one / r
  -- Zehnerbruch oder Bruch
  local z = N.fromq(a)
  local t
  if a.x or z.rep == "" and #z.frac <= 3 then t = S.plain(a)
  else
    local b = one / a
    local zb = N.fromq(b)
    if zb.rep == "" and zb.frac == "" then up, t = not up, S.plain(b)
    else t = "\\frac{" .. a.n .. "}{" .. a.d .. "}" end
  end
  return (up and "{}\\cdot " or lang == "de" and "{}:" or "{}\\div ") .. t
end
T.factorstep = step
local function wide(s) return T.width(s) + (s:find("\\%%") and 0.15 or 0) end
local function gapbox(s, on) return on and "\\arithgap{" .. m(s) .. "}" or m(s) end

------------------------------------------------------------------------
-- Dreisatz
------------------------------------------------------------------------
T.known.arithRuleOfThree = "kind;via;heads;units;digits;format;arrows;blank;gap;statement;row height;column width"
T.cmd.arithRuleOfThree = function(_, mm, C, args)
  local o, lang = C.o, C.lang
  local a, b, c = T.number(args[1], "3"), T.number(args[2], "4.50"), T.number(args[3], "5")
  local S = writer(mm, lang, C.fmt.group)
  if val(a.q) <= 0 or val(c.q) <= 0 then
    warn("arithRuleOfThree: die Werte der ersten Groesse muessen positiv sein")
    a, b, c = N.parse("3"), N.parse("4.50"), N.parse("5")
  end
  local kind = mm.kind or "proportional"
  if kind ~= "proportional" and kind ~= "inverse" then warn("kind: erwartet wird proportional oder inverse") kind = "proportional" end
  local flip = kind == "inverse"
  local px = a.kind == "percent"
  local function y(x) return flip and b.q * a.q / x or b.q * x / a.q end
  -- Zwischenzeile
  local via
  if mm.via == "none" then via = nil
  elseif mm.via == "gcd" then
    local r = c.q / a.q                                -- groesste gemeinsame Einheit
    via = a.q / Q.new(r.d)
  elseif mm.via and mm.via ~= true then
    via = T.number(mm.via).q
    if val(via) <= 0 then warn("via: erwartet wird eine positive Zahl, gcd oder none") via = one end
  else via = px and Q.new(1, 100) or one end
  if via and (Q.cmp(via, a.q) == 0 or Q.cmp(via, c.q) == 0) then via = nil end
  local rows = { { x = a.q, tx = S.z(a, 1), ty = S.z(b, 2) } }
  local function add(q, tx)
    local v = y(q)
    local t, r
    if b.kind == "percent" then t, r = S.q(v, 2, true) else t, r = S.q(v, 2) end
    rows[#rows + 1] = { x = q, tx = tx, ty = (r and "\\approx " or "") .. t, new = true }
  end
  if via then add(via, S.z(px and N.fromq(via, "percent") or N.fromq(via), 1)) end
  add(c.q, S.z(c, 1))
  local heads = list(mm.heads)
  if #heads == 0 and (px or b.kind == "percent") then
    local p, w = lang == "de" and "Prozent" or "percent", lang == "de" and "Wert" or "value"
    heads = px and { p, w } or { w, p }
  end
  local blank, gap = K.bool(mm.blank, false), K.bool(mm.gap, false)
  local h = R.num(mm["row height"], 0.7)
  for _, r in ipairs(rows) do if r.tx:find("frac") or r.ty:find("frac") then h = max(h, 0.8) end end
  local W1, W2 = 1.3, 1.3
  for _, r in ipairs(rows) do W1, W2 = max(W1, wide(r.tx) + 0.5), max(W2, wide(r.ty) + 0.5) end
  if #heads > 0 then W1, W2 = max(W1, T.width(heads[1] or "") + 0.4), max(W2, T.width(heads[2] or "") + 0.4) end
  W1, W2 = R.num(mm["column width"], W1), R.num(mm["column width"], W2)
  local top = #heads > 0 and 0.6 or 0
  if top > 0 then
    o:rect("arith head", 0, -top, W1 + W2, 0)
    o:node("arith head label", { W1 / 2, -top / 2 }, heads[1] or "")
    o:node("arith head label", { W1 + W2 / 2, -top / 2 }, heads[2] or "")
  end
  local n = #rows
  local arrows = K.bool(mm.arrows, true)
  local function yy(i) return -top - (i - 0.5) * h end
  local xr = W1 + W2
  local ops = {}
  for i, r in ipairs(rows) do
    o:stage(i)
    o:node("arith digit", { W1 / 2, yy(i) }, m(r.tx))
    local hide = r.new and (blank or gap and i == n)
    if not hide or C.sol then o:node("arith digit" .. (hide and ", arith solution" or ""), { W1 + W2 / 2, yy(i) }, m(r.ty)) end
    if i > 1 and arrows then
      local p = rows[i - 1]
      local l, q = step(p.x, r.x, false, S, lang), step(p.x, r.x, flip, S, lang)
      local y1, y2 = yy(i - 1) - 0.08, yy(i) + 0.08
      for k, e in ipairs { { -0.08, -0.45, l, "east" }, { xr + 0.08, xr + 0.45, q, "west" } } do
        o:emit(("\\draw[arith rule arrow] %s .. controls %s and %s .. %s;"):format(pt(e[1], y1), pt(e[2], y1), pt(e[2], y2), pt(e[1], y2)))
        o:node("arith rule label, anchor=" .. e[4], { e[2] + (k == 1 and 0.05 or -0.05), (y1 + y2) / 2 }, gapbox(e[3], blank))
        local tw = blank and 1 or wide(e[3]) + 0.2
        o:track(k == 1 and e[2] - tw or e[2] + tw, (y1 + y2) / 2)
      end
    end
  end
  o:stage(1)
  for i = 1, n - 1 do o:line("arith table", { 0, -top - i * h }, { xr, -top - i * h }) end
  o:line("arith table", { W1, 0 }, { W1, -top - n * h })
  if top > 0 then o:line("arith table frame", { 0, -top }, { xr, -top }) end
  o:rect("arith table frame", 0, -top - n * h, xr, 0)
  if K.bool(mm.statement, false) then
    o:stage(n + 1)
    local colon = lang == "de" and "\\mathbin{:}" or "\\div "
    local s
    local A, B, E = S.z(a), S.z(b, 2), S.z(c)
    if px then A, E = S.plain(a.q * 100), S.plain(c.q * 100) end
    if flip then s = B .. "\\cdot " .. A .. colon .. E else s = B .. colon .. A .. "\\cdot " .. E end
    local ap = rows[n].ty:find("^\\approx")
    local t = rows[n].ty:gsub("^\\approx ", "")
    o:node("arith rule text, anchor=north", { xr / 2, -top - n * h - 0.12 }, m(s .. (ap and "\\approx{}" or "={}")) .. gapbox(t, blank or gap))
    local w = wide(s .. t) + 1
    o:track(xr / 2 - w / 2, -top - n * h - 0.7) o:track(xr / 2 + w / 2, -top - n * h - 0.7)
  end
end

------------------------------------------------------------------------
-- runde Teilung: Schritt 1, 2, 5 mal Zehnerpotenz fuer etwa n Teile
------------------------------------------------------------------------
local function pow10(k) return k >= 0 and Q.new(math.tointeger(10 ^ k)) or Q.new(1, math.tointeger(10 ^ -k)) end
local function nice(top, n)
  local r = top / n
  local k = floor(math.log(r, 10) + 1e-9)
  k = max(-9, min(12, k))
  for _, f in ipairs { 1, 2, 5, 10 } do
    local q = pow10(k) * f
    if val(q) >= r * (1 - 1e-9) then return q end
  end
end

------------------------------------------------------------------------
-- Doppelter Zahlenstrahl
------------------------------------------------------------------------
T.known.arithDoubleLine = "width;to;ticks;heads;units;digits;format;blank;gap;arrows"
T.cmd.arithDoubleLine = function(_, mm, C, args)
  local o, lang = C.o, C.lang
  local a, b = T.number(args[1], "3"), T.number(args[2], "4.50")
  local S = writer(mm, lang, C.fmt.group)
  local X = T.numbers(args[3])
  if val(a.q) <= 0 or val(b.q) <= 0 then warn("arithDoubleLine: erwartet werden positive Werte") a, b = N.parse("3"), N.parse("4.50") end
  local px, py = a.kind == "percent", b.kind == "percent"
  local top = val(a.q)
  for _, z in ipairs(X) do top = max(top, val(z.q)) end
  if mm.to then top = val(T.number(mm.to).q) end
  if top <= 0 then top = val(a.q) end
  local w = R.num(mm.width, 10)
  local full = mm.to and top or top * 1.06
  local function X0(q) return val(q) / full * w end
  local gapy = 0.9
  local blank, gap = K.bool(mm.blank, false), K.bool(mm.gap, false)
  o:stage(1)
  for k = 0, 1 do o:emit(("\\draw[arith axis, arith graph axis] %s -- %s;"):format(pt(0, -k * gapy), pt(w + 0.3, -k * gapy))) end
  o:track(0, 0.7) o:track(w + 0.3, -gapy - 0.7)
  local heads = list(mm.heads)
  for k = 1, 2 do if heads[k] then
    o:node("arith tick label, anchor=west", { w + 0.4, -(k - 1) * gapy }, heads[k])
    o:track(w + 0.5 + T.width(heads[k]), -(k - 1) * gapy)
  end end
  -- Nebenteilung der oberen Linie, beide Linien gleich
  if mm.ticks ~= "none" then
    local d = mm.ticks and mm.ticks ~= true and T.number(mm.ticks).q or nice(top, 10)
    if val(d) <= 0 or full / val(d) > 200 then warn("ticks: Abstand ungeeignet") d = nice(top, 10) end
    local i = 0
    while val(d * i) <= full * (1 + 1e-9) do
      local x = X0(d * i)
      for k = 0, 1 do o:line("arith double tick", { x, -k * gapy - 0.07 }, { x, -k * gapy + 0.07 }) end
      i = i + 1
    end
  end
  local M, seen = {}, {}
  local function put(q, tx, ty, new, k)
    local key = q.x or q.n .. "/" .. q.d
    if seen[key] then return end
    seen[key] = true
    M[#M + 1] = { q = q, tx = tx, ty = ty, new = new }
  end
  put(Q.new(0), "0", "0")
  put(a.q, S.z(a, 1), S.z(b, 2))
  for _, z in ipairs(X) do
    local t, r = S.q(b.q * z.q / a.q, 2, py)
    if val(z.q) >= 0 and val(z.q) <= full * (1 + 1e-9) then put(z.q, S.z(z, 1), (r and "\\approx " or "") .. t, true)
    else warn("arithDoubleLine: " .. args[3] .. " liegt teilweise ausserhalb des Strahls") end
  end
  for i, e in ipairs(M) do
    o:stage(max(1, i - 1))
    local x = X0(e.q)
    o:line("arith tick", { x, -0.12 }, { x, 0.12 }) o:line("arith tick", { x, -gapy - 0.12 }, { x, -gapy + 0.12 })
    if i > 1 then o:line(e.new and "arith double guide" or "arith double guide, arith double given", { x, -0.14 }, { x, -gapy + 0.14 }) end
    o:node("arith tick label, anchor=south", { x, 0.17 }, m(e.tx))
    local hide = e.new and (blank or gap and i == #M)
    if hide then o:node("arith tick label, anchor=north", { x, -gapy - 0.17 }, gapbox(e.ty, true))
    else o:node("arith tick label, anchor=north", { x, -gapy - 0.17 }, m(e.ty)) end
  end
  -- Rechenpfeile vom gegebenen Paar zu den uebrigen
  if K.bool(mm.arrows, false) and #M > 2 then
    o:stage(2)
    local p, e = M[2], M[3]
    local x1, x2 = X0(p.q), X0(e.q)
    for k, s in ipairs { 1, -1 } do
      local y0 = k == 1 and 0.62 or -gapy - 0.62
      o:emit(("\\draw[arith rule arrow] %s .. controls %s and %s .. %s;"):format(pt(x1, y0), pt(x1, y0 + s * 0.45), pt(x2, y0 + s * 0.45), pt(x2, y0)))
      o:node("arith rule label, anchor=" .. (k == 1 and "south" or "north"), { (x1 + x2) / 2, y0 + s * 0.38 }, m(step(p.q, e.q, false, S, lang)))
      o:track(x1, y0 + s * 0.9)
    end
  end
end

------------------------------------------------------------------------
-- Prozentrechnung: zwei der drei Angaben p, G, W
------------------------------------------------------------------------
local alias = { p = "p", percent = "p", G = "G", B = "G", base = "G", W = "W", P = "W", value = "W" }
local function percent(s, cmd)
  local V, n = {}, 0
  for _, x in ipairs(N.split(s)) do
    local i = K.findeq(x)
    local k = i and alias[trim(x:sub(1, i - 1))]
    if not k then warn(cmd .. ": '" .. x .. "' nicht verstanden, erwartet wird zum Beispiel p=15, G=80")
    elseif V[k] then warn(cmd .. ": " .. k .. " ist doppelt angegeben")
    else
      local z = T.number(x:sub(i + 1))
      if k == "p" and z.kind == "percent" then z = N.fromq(z.q * 100) end
      if val(z.q) < 0 or val(z.q) == 0 and k == "G" then warn(cmd .. ": " .. k .. " muss positiv sein") else V[k] = z n = n + 1 end
    end
  end
  if n ~= 2 then
    warn(cmd .. ": genau zwei der Angaben p, G und W sind noetig")
    V = { p = N.parse("15"), G = N.parse("80") }
  end
  local find = not V.p and "p" or not V.G and "G" or "W"
  if find == "G" and val(V.p.q) == 0 then warn(cmd .. ": p=0 legt den Grundwert nicht fest") V = { p = N.parse("15"), G = N.parse("80") } find = "W" end
  local q = {}
  for k, z in pairs(V) do q[k] = z.q end
  if find == "W" then q.W = q.G * q.p / 100 elseif find == "G" then q.G = q.W * 100 / q.p else q.p = q.W * 100 / q.G end
  return V, q, find
end
T.known.arithPercentBar = "width;height;ticks;labels;unit;digits;blank;gap;names"
T.cmd.arithPercentBar = function(_, mm, C, args)
  local o, lang = C.o, C.lang
  local V, q, find = percent(args[1], "arithPercentBar")
  local S = writer(mm, lang, C.fmt.group, { type(mm.unit) == "string" and mm.unit or nil })
  local w, h = R.num(mm.width, 10), R.num(mm.height, 0.8)
  local p = val(q.p)
  if p > 1000 then warn("arithPercentBar: hoechstens 1000 Prozent") return end
  local full = max(100, p)
  local function X(t) return t / full * w end
  local blank, gap = K.bool(mm.blank, false), K.bool(mm.gap, false)
  local hide = blank or gap
  o:stage(1)
  o:rect("arith percent base", 0, -h, X(100), 0)
  o:stage(2)
  if not blank or C.sol then o:rect(blank and "arith percent part, arith percent solution" or "arith percent part", 0, -h, X(p), 0) end
  o:stage(1)
  local marks = { 0, p, 100 }
  if mm.ticks ~= "none" then
    local d = R.num(mm.ticks, full > 200 and 50 or 10)
    if d <= 0 or full / d > 200 then warn("ticks: Abstand ungeeignet") d = 10 end
    for i = 1, floor(full / d + 1e-9) do
      local t = i * d
      if t < full - 1e-9 then o:line("arith percent tick", { X(t), 0 }, { X(t), -h }) end
      if K.bool(mm.labels, false) then
        local free = true
        for _, u in ipairs(marks) do if abs(X(t) - X(u)) < 0.95 then free = false end end
        if free then
          local zt = N.parse(fmt(t))
          o:node("arith percent minor, anchor=south", { X(t), 0.08 }, m(S.plain(zt.q) .. "\\,\\%"))
          if find ~= "G" or not hide then o:node("arith percent minor, anchor=north", { X(t), -h - 0.08 }, m((S.q(q.G * zt.q / 100)))) end
        end
      end
    end
  end
  o:rect("arith percent outline", 0, -h, X(100), 0)
  if p > 100 then o:rect("arith percent outline", 0, -h, X(p), 0) end
  local nm = K.bool(mm.names, false)
  local L = lang == "de" and { W = "W", G = "G" } or { W = "P", G = "B" }
  local function text(k)
    local t, r
    if k == "p" then t = V.p and S.z(N.fromq(V.p.q)) or nil
      if not t then
        local z = N.fromq(q.p)
        if mm.digits then local e = N.round(z, -floor(R.num(mm.digits, 2))) r = z.rep ~= "" or Q.cmp(e.q, z.q) ~= 0 z = e end
        t = S.z({ q = z.q, kind = "decimal", int = z.int, frac = z.frac, rep = z.rep }, 9)
      end
      t = t .. "\\,\\%"
    elseif V[k] then t = S.z(V[k], 1)
    else t, r = S.q(q[k], 1) end
    local pre = nm and (k == "p" and "p\\,\\%" or L[k]) .. (r and "\\approx{}" or "={}") or r and "\\approx{}" or ""
    return pre, t, k == find and hide
  end
  local function put(k, x, up)
    local pre, t, box = text(k)
    if k == find then o:stage(2) else o:stage(1) end
    o:node("arith percent label, anchor=" .. (up and "south" or "north"), { x, up and 0.08 or -h - 0.08 }, (pre ~= "" and m(pre) or "") .. gapbox(t, box))
  end
  local close = abs(X(p) - X(100)) < (nm and 2 or 1.2)
  for _, u in ipairs { 0, 100 } do
    if not (u == 0 and X(p) < 1) and not (u == 100 and p == 100) then
      if u == 0 then
        o:node("arith percent label, anchor=south", { 0, 0.08 }, m("0\\,\\%")) o:node("arith percent label, anchor=north", { 0, -h - 0.08 }, m("0"))
      else
        -- liegen Prozentsatz und 100 % dicht zusammen, rueckt die Beschriftung nach aussen
        local up = close and 0.42 or 0
        o:node("arith percent label, anchor=south", { X(100), 0.08 + up }, m("100\\,\\%"))
        local pre, t, box = text("G")
        o:node("arith percent label, anchor=north", { X(100), -h - 0.08 - up }, (pre ~= "" and m(pre) or "") .. gapbox(t, box))
        if close then for k = 0, 1 do o:line("arith percent guide", { X(100), k == 0 and 0 or -h }, { X(100), k == 0 and 0.5 or -h - 0.5 }) end end
      end
    end
  end
  put("p", X(p), true) put("W", X(p), false)
  o:track(-0.4, 0.95) o:track(w + 0.5, -h - 1)
end

-- Rechenweg
T.textknown.arithPercentCalculate = D.set("method;layout;letters;steps;unit;digits;gap")
T.texts.arithPercentCalculate = function(a, mm, F, lang)
  local V, q, find = percent(a[1], "arithPercentCalculate")
  local S = writer(mm, lang, F.group, { type(mm.unit) == "string" and mm.unit or nil })
  local method = mm.method or "formula"
  if method ~= "formula" and method ~= "decimal" and method ~= "rule" then warn("method: erwartet wird formula, decimal oder rule") method = "formula" end
  local lines = mm.layout == "lines"
  if mm.layout and not lines and mm.layout ~= "line" then warn("layout: erwartet wird line oder lines") end
  local steps, gap = K.bool(mm.steps, true), K.bool(mm.gap, false)
  local fr = lines and "\\dfrac" or "\\frac"
  local function P(x) local t, r = S.q(x, 9) return t .. "\\,\\%", r end
  local function box(t) return gap and "\\text{\\arithgap{$" .. t .. "$}}" or t end
  local G = V.G and S.z(V.G, 1) or nil
  local W = V.W and S.z(V.W, 1) or nil
  local p0 = V.p and S.z(N.fromq(V.p.q), 9)
  if method == "rule" then
    local eq = "\\mathrel{\\widehat{=}}"
    local rows
    local function row(l, r, ap) return l .. (lines and "&" or "") .. eq .. r end
    local function calc(x, pc) local t, r if pc then t, r = P(x) else t, r = S.q(x, 1) end return (r and "\\approx " or "") .. t end
    local step1 = "1\\,\\%"
    if find == "W" then rows = { row("100\\,\\%", G), row(step1, calc(q.G / 100)), row(p0 .. "\\,\\%", box(calc(q.W))) }
    elseif find == "G" then rows = { row(p0 .. "\\,\\%", W), row(step1, calc(q.W / q.p)), row("100\\,\\%", box(calc(q.G))) }
    else rows = { row(G, "100\\,\\%"), row(S.q(one, 1), calc(hundred / q.G, true)), row(W, box(calc(q.p, true))) } end
    if not steps then table.remove(rows, 2) end
    if lines then return "\\ensuremath{\\begin{aligned}[t]" .. table.concat(rows, "\\\\") .. "\\end{aligned}}" end
    for i, r in ipairs(rows) do rows[i] = "\\ensuremath{" .. r .. "}" end
    return table.concat(rows, ", ")
  end
  local L = lang == "de" and { W = "W", G = "G" } or { W = "P", G = "B" }
  local colon = lang == "de" and "\\mathbin{:}" or "\\div "
  local C, res, r = {}, nil, nil
  local letters = K.bool(mm.letters, true)
  local dec = V.p and S.plain(V.p.q / 100)
  if find == "W" then
    res, r = S.q(q.W, 1)
    C[1] = L.W
    if method == "formula" then
      if letters then C[2] = fr .. "{" .. L.G .. "\\cdot p}{100}" end
      C[#C + 1] = fr .. "{" .. G .. "\\cdot " .. p0 .. "}{100}"
    else
      if letters then C[2] = "p\\,\\%\\cdot " .. L.G end
      C[#C + 1] = dec .. "\\cdot " .. G
    end
  elseif find == "G" then
    res, r = S.q(q.G, 1)
    C[1] = L.G
    if method == "formula" then
      if letters then C[2] = fr .. "{" .. L.W .. "\\cdot 100}{p}" end
      C[#C + 1] = fr .. "{" .. W .. "\\cdot 100}{" .. p0 .. "}"
    else
      if letters then C[2] = L.W .. colon .. "p\\,\\%" end
      C[#C + 1] = W .. colon .. dec
    end
  else
    res, r = P(q.p)
    C[1] = "p\\,\\%"
    if letters then C[2] = fr .. "{" .. L.W .. "}{" .. L.G .. "}" end
    C[#C + 1] = fr .. "{" .. W .. "}{" .. G .. "}"
    local z = N.fromq(q.p / 100)
    if z.rep == "" and #z.frac <= 6 and not r then C[#C + 1] = S.plain(q.p / 100) end
  end
  if not steps then C = { C[1] } end
  local s = C[1] .. (lines and "&" or "")
  for i = 2, #C do s = s .. (lines and i > 2 and "\\\\[0.6ex]&" or "") .. "{}=" .. C[i] end
  s = s .. (lines and #C > 1 and "\\\\[0.6ex]&" or "") .. (r and "{}\\approx " or "{}=") .. box(res)
  if lines then s = "\\begin{aligned}[t]" .. s .. "\\end{aligned}" end
  return "\\ensuremath{" .. s .. "}"
end

-- Zu- und Abnahme
T.known.arithPercentChange = "width;height;unit;digits;blank;gap;statement"
T.cmd.arithPercentChange = function(_, mm, C, args)
  local o, lang = C.o, C.lang
  local G, z = T.number(args[1], "80"), T.number(args[2], "15")
  local p = z.kind == "percent" and z.q * 100 or z.q
  if val(G.q) <= 0 or val(p) < -100 or val(p) > 900 then
    warn("arithPercentChange: erwartet werden ein positiver Wert und eine Aenderung von -100 bis 900 Prozent")
    G, p = N.parse("80"), Q.new(15)
  end
  local S = writer(mm, lang, C.fmt.group, { type(mm.unit) == "string" and mm.unit or nil })
  local w, h = R.num(mm.width, 7), R.num(mm.height, 0.6)
  local new = p + 100
  local full = max(100, val(new))
  local function X(t) return t / full * w end
  local blank = K.bool(mm.blank, false)
  local hide = blank or K.bool(mm.gap, false)
  local y2 = -h - 0.45
  local function side(y, pc, t, box)
    local s = S.plain(pc) .. "\\,\\%"
    o:node("arith percent label, anchor=east", { -0.12, y - h / 2 }, m(s))
    o:node("arith percent label, anchor=west", { w + 0.12, y - h / 2 }, box and gapbox(t, true) or m(t))
    o:track(-0.3 - wide(s), y - h) o:track(w + 0.4 + max(wide(t), box and 0.9 or 0), y)
  end
  o:stage(1)
  o:rect("arith percent part, arith percent outline", 0, -h, X(100), 0)
  side(0, Q.new(100), S.z(G, 1))
  o:stage(2)
  local up = val(p) >= 0
  if not blank or C.sol then
    o:rect(blank and "arith percent part, arith percent solution" or "arith percent part", 0, y2 - h, X(min(100, val(new))), y2)
    if val(p) ~= 0 then
      o:rect(up and "arith percent more" or "arith percent less", X(100), y2 - h, X(val(new)), y2)
      local t = (up and "+" or "") .. S.plain(p) .. "\\,\\%"
      if abs(X(val(p))) > wide(t) + 0.1 then o:node("arith percent label", { X(100 + val(p) / 2), y2 - h / 2 }, m(t))
      else o:node("arith percent label, anchor=south west", { X(max(100, val(new))) + 0.02 - (up and X(val(p)) or 0), y2 + 0.03 }, m(t)) end
    end
    o:rect("arith percent outline", 0, y2 - h, X(val(new)), y2)
    if up and val(p) > 0 then o:line("arith percent guide", { X(100), 0.1 }, { X(100), y2 - h - 0.1 }) end
  else o:track(X(full), y2 - h) end
  local t, r = S.q(G.q * new / 100, 1)
  side(y2, new, (r and "\\approx " or "") .. t, hide)
  if K.bool(mm.statement, false) then
    o:stage(3)
    o:node("arith rule text, anchor=north", { w / 2, y2 - h - 0.15 }, m(S.z(G, 1) .. "\\cdot " .. S.plain(new / 100) .. (r and "\\approx{}" or "={}")) .. gapbox(t, hide))
    o:track(0, y2 - h - 0.75)
  end
end

------------------------------------------------------------------------
-- Zuordnungen: "2=3; 4; 6"; Werte ohne = folgen aus kind und dem ersten Paar
------------------------------------------------------------------------
local function pairsof(s, mm, cmd)
  local kind = mm.kind
  if kind and kind ~= "proportional" and kind ~= "inverse" then warn("kind: erwartet wird proportional oder inverse") kind = nil end
  local L, ref = {}, nil
  for _, x in ipairs(N.split(s)) do
    local i = K.findeq(x)
    if i then
      local e = { x = T.number(x:sub(1, i - 1)), y = T.number(x:sub(i + 1)) }
      L[#L + 1] = e
      ref = ref or e
    else L[#L + 1] = { x = T.number(x) } end
  end
  local out = {}
  for _, e in ipairs(L) do
    if not e.y then
      if not kind or not ref then warn(cmd .. ": zu " .. N.raw(e.x) .. " fehlt der zweite Wert (oder kind und ein Paar)")
      elseif kind == "proportional" and Q.iszero(ref.x.q) or kind == "inverse" and Q.iszero(e.x.q) then warn(cmd .. ": der Wert zu " .. N.raw(e.x) .. " ist nicht bestimmt")
      else
        e.new = true
        e.q = kind == "proportional" and ref.y.q * e.x.q / ref.x.q or ref.y.q * ref.x.q / e.x.q
        out[#out + 1] = e
      end
    else e.q = e.y.q out[#out + 1] = e end
  end
  if #out == 0 then warn(cmd .. ": keine Wertepaare") end
  for _, e in ipairs(out) do
    if kind and not e.new then
      local ok
      if kind == "proportional" then ok = Q.cmp(e.q * ref.x.q, ref.y.q * e.x.q) == 0 else ok = Q.cmp(e.q * e.x.q, ref.y.q * ref.x.q) == 0 end
      if not ok then warn(cmd .. ": das Paar " .. N.raw(e.x) .. "=" .. N.raw(e.y) .. " passt nicht zu kind=" .. kind) end
    end
  end
  return out, kind, ref
end
local function texts(L, S)
  for _, e in ipairs(L) do
    e.tx = S.z(e.x, 1)
    if e.new then local t, r = S.q(e.q, 2) e.ty = (r and "\\approx " or "") .. t else e.ty = S.z(e.y, 2) end
  end
end
T.known.arithRelationTable = "kind;heads;units;digits;format;direction;check;blank;row height;column width"
T.cmd.arithRelationTable = function(_, mm, C, args)
  local o, lang = C.o, C.lang
  local L, kind = pairsof(args[1], mm, "arithRelationTable")
  if #L == 0 then return end
  local S = writer(mm, lang, C.fmt.group)
  texts(L, S)
  local heads = list(mm.heads)
  if #heads == 0 then heads = { "$x$", "$y$" } end
  local rows = { {}, {} }
  local blank = K.bool(mm.blank, false)
  for i, e in ipairs(L) do rows[1][i] = { e.tx } rows[2][i] = { e.ty, e.new and blank } end
  local check = mm.check
  if check == true or check == "true" then check = kind == "inverse" and "product" or "quotient" end
  if check == "false" then check = nil end
  if check and check ~= "quotient" and check ~= "product" then warn("check: erwartet wird quotient oder product") check = nil end
  if check then
    rows[3] = {}
    heads[3] = check == "quotient" and (lang == "de" and "Quotient" or "quotient") or (lang == "de" and "Produkt" or "product")
    for i, e in ipairs(L) do
      local t = "--"
      if check == "product" then t = S.plain(e.q * e.x.q)
      elseif not Q.iszero(e.x.q) then
        local q = e.q / e.x.q
        local z = N.fromq(q)
        t = (z.rep == "" and #z.frac <= 4 or q.x) and S.plain(q) or #z.rep <= 2 and #z.frac < 3 and S.plain(q) or "\\frac{" .. q.n .. "}{" .. q.d .. "}"
      end
      rows[3][i] = { t, blank }
    end
  end
  local h = R.num(mm["row height"], 0.7)
  local hw, cw = 0.8, 0.8
  for _, x in ipairs(heads) do hw = max(hw, T.width(x) + 0.4) end
  for _, r in ipairs(rows) do for _, c in ipairs(r) do cw = max(cw, wide(c[1]) + 0.35) end end
  cw = R.num(mm["column width"], cw)
  local vertical = mm.direction == "columns"
  local n, k = #L, #rows
  if vertical then
    local W = max(hw, cw)
    o:rect("arith head", 0, -0.6, k * W, 0)
    for j = 1, k do o:node("arith head label", { (j - 0.5) * W, -0.3 }, heads[j]) end
    for i = 1, n do
      o:stage(i)
      for j = 1, k do
        local c = rows[j][i]
        if not c[2] or C.sol then o:node("arith digit" .. (c[2] and ", arith solution" or ""), { (j - 0.5) * W, -0.6 - (i - 0.5) * h }, m(c[1])) end
      end
    end
    o:stage(1)
    for j = 1, k - 1 do o:line("arith table", { j * W, 0 }, { j * W, -0.6 - n * h }) end
    for i = 1, n - 1 do o:line("arith table", { 0, -0.6 - i * h }, { k * W, -0.6 - i * h }) end
    o:line("arith table frame", { 0, -0.6 }, { k * W, -0.6 })
    o:rect("arith table frame", 0, -0.6 - n * h, k * W, 0)
  else
    o:rect("arith head", 0, -k * h, hw, 0)
    for j = 1, k do o:node("arith head label", { hw / 2, -(j - 0.5) * h }, heads[j]) end
    for i = 1, n do
      o:stage(i)
      for j = 1, k do
        local c = rows[j][i]
        if not c[2] or C.sol then o:node("arith digit" .. (c[2] and ", arith solution" or ""), { hw + (i - 0.5) * cw, -(j - 0.5) * h }, m(c[1])) end
      end
    end
    o:stage(1)
    local xr = hw + n * cw
    for i = 1, n - 1 do o:line("arith table", { hw + i * cw, 0 }, { hw + i * cw, -k * h }) end
    for j = 1, k - 1 do o:line("arith table", { 0, -j * h }, { xr, -j * h }) end
    o:line("arith table frame", { hw, 0 }, { hw, -k * h })
    o:rect("arith table frame", 0, -k * h, xr, 0)
  end
end

-- Pfeilbild
T.known.arithRelationArrows = "kind;heads;units;digits;format;blank;width;distance"
T.cmd.arithRelationArrows = function(_, mm, C, args)
  local o = C.o
  local L = pairsof(args[1], mm, "arithRelationArrows")
  if #L == 0 then return end
  local S = writer(mm, C.lang, C.fmt.group)
  texts(L, S)
  local blank = K.bool(mm.blank, false)
  local A, B, ia, ib = {}, {}, {}, {}
  local function put(E, I, z, t, new)
    local q = type(z) == "table" and z.q or z
    local key = q.x or q.n .. "/" .. q.d
    if not I[key] then E[#E + 1] = { t = t, new = new, v = val(q) } I[key] = E[#E] end
    if not new then I[key].new = false end
    return I[key]
  end
  for _, e in ipairs(L) do e.a, e.b = put(A, ia, e.x, e.tx), put(B, ib, { q = e.q }, e.ty, e.new) end
  local function byvalue(u, v) return u.v < v.v end
  table.sort(A, byvalue) table.sort(B, byvalue)
  local n = max(#A, #B)
  local dy = R.num(mm.distance, 0.65)
  local H = (n + 0.9) * dy
  local wa, wb = 1.3, 1.3
  for _, e in ipairs(A) do wa = max(wa, wide(e.t) + 0.7) end
  for _, e in ipairs(B) do wb = max(wb, wide(e.t) + 0.7) end
  local W = max(R.num(mm.width, 5), wa + wb + 1)
  for k, E in ipairs { A, B } do
    local x, w = k == 1 and wa / 2 or W - wb / 2, k == 1 and wa or wb
    o:emit(("\\path[arith relation set] %s ellipse[x radius=%s, y radius=%s];"):format(pt(x, -H / 2), fmt(w / 2), fmt(H / 2 + 0.1)))
    o:track(x - w / 2, 0.1) o:track(x + w / 2, -H - 0.1)
    for i, e in ipairs(E) do
      e.x, e.y = x, -H / 2 + ((#E + 1) / 2 - i) * dy
      if not e.new or not blank then o:node("arith digit", { x, e.y }, m(e.t))
      else o:node("arith digit", { x, e.y }, gapbox(e.t, true)) end
      e.w = wide(e.t) / 2 + 0.12
      if e.new and blank then e.w = max(e.w, 0.5) end
    end
  end
  for i, e in ipairs(L) do
    if not (e.new and blank) or C.sol then
      o:stage(i)
      o:emit(("\\draw[arith relation arrow%s] %s -- %s;"):format(e.new and blank and ", arith solution line" or "", pt(e.a.x + e.a.w, e.a.y), pt(e.b.x - e.b.w, e.b.y)))
    end
  end
  o:stage(1)
  local heads = list(mm.heads)
  for k = 1, 2 do if heads[k] then
    local x = k == 1 and wa / 2 or W - wb / 2
    o:node("arith head label, anchor=south", { x, 0.18 }, heads[k])
    o:track(x - T.width(heads[k]) / 2, 0.7) o:track(x + T.width(heads[k]) / 2, 0.7)
  end end
end

-- Graph
T.known.arithRelationGraph = "kind;heads;units;width;height;to;ticks;line;points;read;blank;paper"
T.cmd.arithRelationGraph = function(_, mm, C, args)
  local o, lang = C.o, C.lang
  local L, kind, ref = pairsof(args[1], mm, "arithRelationGraph")
  if #L == 0 then return end
  local S = writer({}, lang, C.fmt.group)
  local xm, ym = 0, 0
  for _, e in ipairs(L) do
    if val(e.x.q) < 0 or val(e.q) < 0 then warn("arithRelationGraph: gezeichnet werden nur Werte ab 0") end
    xm, ym = max(xm, val(e.x.q)), max(ym, val(e.q))
  end
  if xm <= 0 then xm = 1 end if ym <= 0 then ym = 1 end
  local function two(v)
    if type(v) ~= "string" then return end
    local t = list(v)
    if #t ~= 2 then warn("to und ticks: erwartet werden zwei Zahlen wie {10,20}") return end
    local a, b = T.number(t[1]).q, T.number(t[2]).q
    if val(a) <= 0 or val(b) <= 0 then warn("to und ticks: erwartet werden positive Zahlen") return end
    return a, b
  end
  local tox, toy = two(mm.to)
  local dx, dy = two(mm.ticks)
  if tox and dx == nil then xm, ym = val(tox), val(toy) end
  local w, h = R.num(mm.width, 7), R.num(mm.height, 5)
  dx, dy = dx or nice(xm, max(3, w / 1.0)), dy or nice(ym, max(3, h / 0.8))
  if xm / val(dx) > 200 or ym / val(dy) > 200 then warn("ticks: Abstand zu klein") dx, dy = nice(xm, 8), nice(ym, 6) end
  local X1 = tox and val(tox) or ceil(xm / val(dx) - 1e-9) * val(dx)
  local Y1 = toy and val(toy) or ceil(ym / val(dy) - 1e-9) * val(dy)
  local function px(x) return x / X1 * w end
  local function py(y) return y / Y1 * h end
  local nx, ny = floor(X1 / val(dx) + 1e-9), floor(Y1 / val(dy) + 1e-9)
  o:stage(1)
  if K.bool(mm.paper, true) then
    for i = 1, nx do o:line("arith graph grid", { px(i * val(dx)), 0 }, { px(i * val(dx)), h }) end
    for i = 1, ny do o:line("arith graph grid", { 0, py(i * val(dy)) }, { w, py(i * val(dy)) }) end
  end
  o:emit(("\\draw[arith axis, arith graph axis] %s -- %s;"):format(pt(0, 0), pt(w + 0.45, 0)))
  o:emit(("\\draw[arith axis, arith graph axis] %s -- %s;"):format(pt(0, 0), pt(0, h + 0.45)))
  o:node("arith tick label, anchor=north east", { -0.05, -0.05 }, "$0$")
  local lw = 0
  for i = 1, nx do
    local x = px(i * val(dx))
    o:line("arith tick", { x, -0.08 }, { x, 0.08 }) o:node("arith tick label, anchor=north", { x, -0.12 }, m(S.plain(dx * i)))
  end
  for i = 1, ny do
    local y = py(i * val(dy))
    local t = S.plain(dy * i)
    lw = max(lw, T.width(t))
    o:line("arith tick", { -0.08, y }, { 0.08, y }) o:node("arith tick label, anchor=east", { -0.12, y }, m(t))
  end
  local heads, units = list(mm.heads), list(mm.units)
  if #heads == 0 then heads = { "$x$", "$y$" } end
  for k = 1, 2 do if units[k] and units[k] ~= "" then heads[k] = (heads[k] or "") .. (lang == "de" and " in " or " in ") .. units[k] end end
  o:node("arith tick label, anchor=north east", { w + 0.5, -0.5 }, heads[1] or "")
  o:node("arith tick label, anchor=south west", { -0.1, h + 0.48 }, heads[2] or "")
  o:track(-lw - 0.3, -1) o:track(w + 0.5, h + 1) o:track(T.width(heads[2] or ""), 0)
  local blank = K.bool(mm.blank, false)
  if blank and not C.sol then return end
  local lineon = K.bool(mm.line, kind ~= nil)
  if lineon then
    o:stage(3)
    local st = "arith graph line" .. (blank and ", arith solution line" or "")
    if kind == "proportional" and ref then
      local f = val(ref.y.q) / val(ref.x.q)
      local e = min(X1, f > 0 and Y1 / f or X1)
      o:line(st, { 0, 0 }, { px(e), py(e * f) })
    elseif kind == "inverse" and ref then
      local k = val(ref.y.q) * val(ref.x.q)
      if k > 0 and k / Y1 < X1 then
        o:run(st, D.graph(function(x) return py(k / (x / w * X1)) end, px(k / Y1), w, (w - px(k / Y1)) / 40))
      end
    else
      local P = {}
      for i, e in ipairs(L) do P[i] = { px(val(e.x.q)), py(val(e.q)) } end
      table.sort(P, function(u, v) return u[1] < v[1] end)
      if #P > 1 then o:poly(st, P) end
    end
  end
  -- Ablesen
  for _, z in ipairs(T.numbers(mm.read)) do
    local x, y = val(z.q), nil
    if kind == "proportional" then y = val(ref.y.q) / val(ref.x.q) * x elseif kind == "inverse" and x > 0 then y = val(ref.y.q) * val(ref.x.q) / x end
    for _, e in ipairs(L) do if Q.cmp(e.x.q, z.q) == 0 then y = val(e.q) end end
    if not y or x > X1 * (1 + 1e-9) or y > Y1 * (1 + 1e-9) then warn("read: zu " .. N.raw(z) .. " gibt es im Bild keinen Wert")
    else
      o:stage(4)
      o:emit(("\\draw[arith graph read] %s -- %s -- %s;"):format(pt(px(x), 0), pt(px(x), py(y)), pt(0, py(y))))
    end
  end
  if K.bool(mm.points, true) then
    for _, e in ipairs(L) do
      o:stage(2)
      local x, y = val(e.x.q), val(e.q)
      if x >= 0 and y >= 0 and x <= X1 * (1 + 1e-9) and y <= Y1 * (1 + 1e-9) then
        o:emit(("\\path[%s] %s circle[radius=1.8pt];"):format(blank and "arith solution mark" or "arith mark", pt(px(x), py(y))))
      elseif x > X1 or y > Y1 then warn("arithRelationGraph: ein Punkt liegt ausserhalb von to") end
    end
  end
end
end
