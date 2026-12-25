-- hhgym-arithmetic-units.lua -- Groessen, Einheiten, Uhr, Messgeraete, Massstab
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
local K, D, N, Q, R, warn = T.K, T.D, T.N, T.Q, T.R, T.warn
local max, min, floor, ceil, abs, pi = math.max, math.min, math.floor, math.ceil, math.abs, math.pi
local trim, fmt = K.trim, K.fmt
local val = Q.value
local function m(s) return "$" .. s .. "$" end
local function pt(x, y) return "(" .. fmt(x) .. "," .. fmt(y) .. ")" end
local function box(s, on) return on and "\\arithgap{" .. m(s) .. "}" or m(s) end
local function plain(q, F) return N.tex(N.fromq(q), { lang = F.lang, group = F.group }) end

------------------------------------------------------------------------
-- Einheiten: Faktor zur Grundeinheit, genau als Bruch
------------------------------------------------------------------------
local U, kinds = {}, {}
local function def(kind, default, L)
  kinds[kind] = default
  for _, e in ipairs(L) do U[e[1]] = { key = e[1], kind = e[5] or kind, q = Q.new(e[2], e[3]), tex = e[4] or "\\text{" .. e[1] .. "}" } end
end
local function pow(u, k) return "\\text{" .. u .. "}^" .. k end
def("length", "km,m,dm,cm,mm", { { "km", 1000 }, { "m", 1 }, { "dm", 1, 10 }, { "cm", 1, 100 }, { "mm", 1, 1000 }, { "um", 1, 1000000, "\\text{\\textmu m}" } })
def("area", "km2,ha,a,m2,dm2,cm2,mm2", { { "km2", 1000000, 1, pow("km", 2) }, { "ha", 10000 }, { "a", 100 }, { "m2", 1, 1, pow("m", 2) },
  { "dm2", 1, 100, pow("dm", 2) }, { "cm2", 1, 10000, pow("cm", 2) }, { "mm2", 1, 1000000, pow("mm", 2) } })
def("volume", "m3,dm3,cm3,mm3", { { "m3", 1000, 1, pow("m", 3) }, { "dm3", 1, 1, pow("dm", 3) }, { "cm3", 1, 1000, pow("cm", 3) }, { "mm3", 1, 1000000, pow("mm", 3) },
  { "hl", 100 }, { "l", 1 }, { "dl", 1, 10 }, { "cl", 1, 100 }, { "ml", 1, 1000 } })
kinds.capacity = "hl,l,dl,cl,ml"
def("mass", "t,kg,g,mg", { { "t", 1000000 }, { "kg", 1000 }, { "g", 1 }, { "mg", 1, 1000 } })
def("time", "d,h,min,s", { { "w", 604800 }, { "d", 86400 }, { "h", 3600 }, { "min", 60 }, { "s", 1 }, { "ms", 1, 1000 } })
def("money", "€,ct", { { "€", 100, 1, "\\text{€}" }, { "ct", 1 } })
local same = { EUR = "€", euro = "€", Euro = "€", euros = "€", L = "l", mL = "ml", ["µm"] = "um", ["μm"] = "um", Std = "h", sec = "s", week = "w", day = "d" }
local function unit(s)
  s = trim(s):gsub("%^{?(%d)}?", "%1"):gsub("²", "2"):gsub("³", "3"):gsub("[%.;]$", ""):gsub("\\texteuro%s*", "€"):gsub("\\euro%s*", "€")
  return U[same[s] or s]
end
local function unitlist(s, cmd)
  s = trim(s or "")
  local L = {}
  for _, x in ipairs(N.split(kinds[s] or s)) do
    local u = unit(x)
    if not u then warn(cmd .. ": Einheit '" .. x .. "' unbekannt")
    elseif L[1] and L[1].kind ~= u.kind then warn(cmd .. ": " .. x .. " passt nicht zu " .. L[1].key)
    else L[#L + 1] = u end
  end
  return L
end
-- "3 km 500 m", "1 3/4 h"  ->  { q=, kind=, parts={{z=, u=}} }
local function quantity(s, cmd, default)
  local out = { q = Q.new(0), parts = {} }
  local t = " " .. (s or ""):gsub("~", " "):gsub("\\,", " ")
  local ok = trim(t) ~= ""
  while trim(t) ~= "" and ok do
    local a, b, rest = t:match("^%s*([%d%.,/%s%(%)]+)([^%d%s][^%s]*)(.*)$")
    local u = b and unit(b)
    local z = u and N.parse(trim(a), true)
    if not z or out.kind and out.kind ~= u.kind then ok = false
    else
      out.kind = u.kind
      out.q = out.q + z.q * u.q
      out.parts[#out.parts + 1] = { z = z, u = u }
      t = rest
    end
  end
  if ok and #out.parts > 0 then return out end
  warn(cmd .. ": Groesse '" .. tostring(s) .. "' nicht lesbar, erwartet wird zum Beispiel " .. default)
  if s == default then return out end
  return quantity(default, cmd, default)
end
local function num(z, F) return N.tex(z, { lang = F.lang, group = F.group, reduce = false }) end
local function qtex(p, F)
  local t = {}
  for i, e in ipairs(p.parts) do t[i] = num(e.z, F) .. "\\," .. e.u.tex end
  return table.concat(t, "\\;")
end
-- Groesse q in der Einheit u; zweiter Wert: gerundet
local function into(q, u, F, digits)
  local z, r = N.fromq(q / u.q), false
  if digits then
    local e = N.round(z, -digits)
    r = z.rep ~= "" or Q.cmp(e.q, z.q) ~= 0
    z = e
  end
  return num(z, F) .. "\\," .. u.tex, r, z
end
-- gemischt: in alle Einheiten der Liste, die groesste zuerst
local function split(q, L, F, digits)
  L = { table.unpack(L) }
  table.sort(L, function(a, b) return val(a.q) > val(b.q) end)
  local t, rounded = {}, false
  if digits then
    local e = N.round(N.fromq(q / L[#L].q), -digits).q * L[#L].q
    rounded = Q.cmp(e, q) ~= 0
    q = e
  end
  for i, u in ipairs(L) do
    if i < #L then
      local v = q / u.q
      local k = floor(val(v) + 1e-12)
      if not v.x then k = v.n // v.d end
      if k > 0 then t[#t + 1] = plain(Q.new(k), F) .. "\\," .. u.tex end
      q = q - u.q * k
    elseif not Q.iszero(q) or #t == 0 then t[#t + 1] = (into(q, u, F)) end
  end
  return table.concat(t, "\\;"), rounded
end
local function factor(u, v, F)                         -- Rechenbefehl von Einheit u nach v
  local r = u.q / v.q
  if val(r) >= 1 then return "{}\\cdot " .. plain(r, F), r end
  return (F.lang == "de" and "{}:" or "{}\\div ") .. plain(Q.new(1) / r, F), r
end
T.units = { unit = unit, quantity = quantity, into = into, split = split }

T.textknown.arithConvert = D.set("equation;steps;gap;digits")
T.texts.arithConvert = function(a, mm, F)
  local p, L = quantity(a[1], "arithConvert", "3.5 km"), unitlist(a[2], "arithConvert")
  if #L == 0 or L[1].kind ~= p.kind then
    warn("arithConvert: '" .. tostring(a[2]) .. "' passt nicht zu " .. a[1])
    return "\\ensuremath{" .. qtex(p, F) .. "}"
  end
  local digits = mm.digits and floor(R.num(mm.digits, 2))
  local s, r
  if #L == 1 then s, r = into(p.q, L[1], F, digits) else s, r = split(p.q, L, F, digits) end
  local l = qtex(p, F)
  if K.bool(mm.steps, false) and #L == 1 then
    local t = {}
    local change = false
    for i, e in ipairs(p.parts) do
      local f, q = factor(e.u, L[1], F)
      if val(q) == 1 then t[i] = num(e.z, F) else t[i] = num(e.z, F) .. f:gsub("^{}:", "\\mathbin{:}"):gsub("^{}", "") change = true end
    end
    local u = "\\," .. L[1].tex
    if change then l = l .. "=" .. (#t > 1 and "(" .. table.concat(t, "+") .. ")" or t[1]) .. u end
  end
  return T.result(mm, "\\ensuremath{" .. s .. "}", l, r and "\\approx" or "=")
end

------------------------------------------------------------------------
-- Einheitentreppe
------------------------------------------------------------------------
T.known.arithUnitStairs = "arrows;blank;gaps;seed;width;height"
T.cmd.arithUnitStairs = function(_, mm, C, a)
  local o, F = C.o, C.fmt
  local L = unitlist(a[1], "arithUnitStairs")
  if #L < 2 then warn("arithUnitStairs: erwartet wird length, area, volume, capacity, mass, time, money oder eine Liste von Einheiten") L = unitlist("length") end
  table.sort(L, function(u, v) return val(u.q) > val(v.q) end)
  local dx, dy = R.num(mm.width, 1.9), R.num(mm.height, 1)
  local w, h = dx * 0.62, min(0.6, dy * 0.7)
  local arrows = mm.arrows or "both"
  if arrows ~= "both" and arrows ~= "down" and arrows ~= "up" and arrows ~= "none" then warn("arrows: erwartet wird both, down, up oder none") arrows = "both" end
  local n = #L
  local blank = K.bool(mm.blank, false)
  local G = mm.gaps and T.gapset(mm.gaps, mm.seed, 2 * (n - 1)) or {}
  for i, u in ipairs(L) do
    o:stage(i)
    local x, y = (i - 1) * dx, -(i - 1) * dy
    o:rect("arith unit step", x, y - h, x + w, y)
    o:node("arith digit", { x + w / 2, y - h / 2 }, m(u.tex))
    if i < n then
      o:stage(i + 1)
      local v = L[i + 1]
      local x2, y2 = x + dx, y - dy
      local function hide(k) return blank or G[2 * (i - 1) + k] end
      if arrows == "both" or arrows == "down" then
        o:emit(("\\draw[arith unit arrow] %s .. controls %s and %s .. %s;"):format(pt(x + w + 0.05, y - h / 2), pt(x2 + w / 2 - 0.1, y - h / 2), pt(x2 + w / 2, y - h / 2 - 0.05), pt(x2 + w / 2, y2 + 0.05)))
        o:node("arith unit label, anchor=south west", { x2 + w / 2 - 0.3, y - h / 2 - 0.05 }, box(factor(u, v, F), hide(1)))
        o:track(x2 + w / 2 + 1, y)
      end
      if arrows == "both" or arrows == "up" then
        o:emit(("\\draw[arith unit arrow] %s .. controls %s and %s .. %s;"):format(pt(x2 - 0.05, y2 - h / 2), pt(x + w / 2 + 0.1, y2 - h / 2), pt(x + w / 2, y2 - h / 2 + 0.05), pt(x + w / 2, y - h - 0.05)))
        o:node("arith unit label, anchor=north east", { x + w / 2 + 0.3, y2 - h / 2 + 0.05 }, box(factor(v, u, F), hide(2)))
        o:track(x + w / 2 - 0.9, y2 - h)
      end
    end
  end
end

------------------------------------------------------------------------
-- Einheitentafel
------------------------------------------------------------------------
local function tenpower(q)
  if q.x or q.d ~= 1 then return nil end
  local k = tostring(q.n):match("^1(0*)$")
  return k and #k
end
T.known.arithUnitTable = "units;labels;blank;gap;gaps;seed;column width;row height;places"
T.cmd.arithUnitTable = function(_, mm, C, a)
  local o, F = C.o, C.fmt
  local P = {}
  for _, s in ipairs(N.split((a[1] or ""):find(";") and a[1] or (a[1] or "") .. ";")) do
    local p = quantity(s, "arithUnitTable", "3.05 m")
    if P[1] and P[1].kind ~= p.kind then warn("arithUnitTable: '" .. s .. "' passt nicht zu den uebrigen Groessen") else P[#P + 1] = p end
  end
  local kind = P[1] and P[1].kind
  local L
  if type(mm.units) == "string" then L = unitlist(mm.units, "arithUnitTable")
  elseif kind then
    local cap = kind == "volume"
    for _, p in ipairs(P) do for _, e in ipairs(p.parts) do if e.u.key:find("3") then cap = false end end end
    L = unitlist(cap and "capacity" or kind, "arithUnitTable")
  else L = unitlist("length", "arithUnitTable") end
  if #L == 0 or kind and L[1].kind ~= kind then warn("arithUnitTable: units passt nicht zu den Groessen") return end
  table.sort(L, function(u, v) return val(u.q) > val(v.q) end)
  local n = #L
  local E = {}                                         -- Zehnerpotenz jeder Einheit, die kleinste hat 0
  for i, u in ipairs(L) do
    E[i] = tenpower(u.q / L[n].q)
    if not E[i] then warn("arithUnitTable: " .. u.key .. " und " .. L[n].key .. " haengen nicht ueber eine Zehnerpotenz zusammen") return end
  end
  -- Ziffern
  local top, rows = E[1], {}
  for i, p in ipairs(P) do
    local z = N.fromq(p.q / L[n].q)
    local lo, hi = 99, 0
    for _, e in ipairs(p.parts) do
      local k = tenpower(e.u.q / L[n].q)
      if not k then k = -(tenpower(L[n].q / e.u.q) or 0) end
      lo, hi = min(lo, k - #e.z.frac), max(hi, k)
    end
    if z.rep ~= "" or z.frac:find("[1-9]") then warn("arithUnitTable: " .. a[1] .. " hat Stellen unterhalb von " .. L[n].key) end
    if not Q.iszero(z.q) then hi = max(hi, #z.int - 1) end
    rows[i] = { z = z, lo = max(0, lo), hi = hi, p = p }
    top = max(top, hi)
  end
  -- jede Einheit reicht bis zur naechstgroesseren; die groesste bekommt so viele Spalten wie die zweite
  local first = n > 1 and E[1] - E[2] or 1
  if mm.places then first = max(1, floor(R.num(mm.places, first))) end
  top = max(top, E[1] + first - 1)
  local cols = top + 1
  local cw, h = R.num(mm["column width"], 0.6), R.num(mm["row height"], 0.65)
  for i = 1, n do                                      -- schmale Einheiten mit breitem Namen
    local c = (i == 1 and top + 1 or E[i - 1]) - E[i]
    cw = max(cw, (T.width(L[i].tex) + 0.2) / c)
  end
  local labels = mm.labels == nil and #P > 0 or K.bool(mm.labels, true) and #P > 0
  local gap = K.bool(mm.gap, false)
  local lw = 0
  if labels then for _, r in ipairs(rows) do lw = max(lw, T.width(qtex(r.p, F)) + 0.5, gap and 1.3 or 0) end end
  local W = cols * cw
  local function X(k) return (top - k) * cw end        -- linker Rand der Stelle k
  local nr = max(1, #rows)
  o:rect("arith head", 0, -0.6, W, 0)
  for i = 1, n do
    local x1 = i == 1 and 0 or X(E[i - 1] - 1)
    local x2 = X(E[i]) + cw
    o:node("arith head label", { (x1 + x2) / 2, -0.3 }, m(L[i].tex))
  end
  local cells, count = {}, 0
  for _, r in ipairs(rows) do count = count + r.hi - r.lo + 1 end
  local G = mm.gaps and T.gapset(mm.gaps, mm.seed, count) or {}
  local blank, c = K.bool(mm.blank, false), 0
  for i, r in ipairs(rows) do
    o:stage(i)
    local y = -0.6 - (i - 0.5) * h
    for k = r.hi, r.lo, -1 do
      c = c + 1
      local hide = blank or G[c]
      if not hide or C.sol then o:node("arith digit" .. (hide and ", arith solution" or ""), { X(k) + cw / 2, y }, m(N.digit(r.z, k) or 0)) end
    end
    if labels then
      o:node("arith digit, anchor=west", { W + 0.15, y }, box(qtex(r.p, F), gap))
      o:track(W + lw, y)
    end
  end
  o:stage(1)
  for k = 0, top - 1 do
    local main = false
    for i = 1, n - 1 do if E[i] == k + 1 then main = true end end
    if main then o:line("arith table frame", { X(k), 0 }, { X(k), -0.6 - nr * h })
    else o:line("arith unit subline", { X(k), -0.6 }, { X(k), -0.6 - nr * h }) end
  end
  for i = 1, nr - 1 do o:line("arith table", { 0, -0.6 - i * h }, { W, -0.6 - i * h }) end
  o:line("arith table frame", { 0, -0.6 }, { W, -0.6 })
  o:rect("arith table frame", 0, -0.6 - nr * h, W, 0)
end

-- Umrechnung mit Pfeilen
T.known.arithUnitArrows = "back;blank;gap;digits;distance"
T.cmd.arithUnitArrows = function(_, mm, C, a)
  local o, F = C.o, C.fmt
  local p, L = quantity(a[1], "arithUnitArrows", "3.5 km"), unitlist(a[2], "arithUnitArrows")
  if #L == 0 or L[1].kind ~= p.kind then warn("arithUnitArrows: '" .. tostring(a[2]) .. "' passt nicht zu " .. tostring(a[1])) L = {} end
  local digits = mm.digits and floor(R.num(mm.digits, 2))
  local blank, gap = K.bool(mm.blank, false), K.bool(mm.gap, false)
  local t = { { qtex(p, F), false, p.parts[#p.parts].u } }
  if #p.parts > 1 and #L > 0 then                      -- gemischte Angabe zuerst in die kleinste Einheit
    t[2] = { (into(p.q, t[1][3], F)), true, t[1][3], "=" }
    if L[1] == t[1][3] then table.remove(L, 1) end
  end
  for _, u in ipairs(L) do local s, r = into(p.q, u, F, digits) t[#t + 1] = { (r and "\\approx " or "") .. s, true, u } end
  local x = 0
  local dist = R.num(mm.distance, 1.5)
  local prev
  for i, e in ipairs(t) do
    local hide = e[2] and (blank or gap)
    local w = T.width(e[1]) + 0.2
    if hide then w = max(w * 1.5, 0.9) end
    o:stage(i)
    if prev then
      local x2 = x + (e[4] and 0.5 or dist)
      if e[4] then o:node("arith digit", { (x + x2) / 2, 0 }, "$=$")
      else
        local f, b = factor(prev[3], e[3], F), factor(e[3], prev[3], F)
        for k = 1, K.bool(mm.back, false) and 2 or 1 do
          local s = k == 1 and 1 or -1
          local u, v = k == 1 and x - 0.1 or x2 + 0.1, k == 1 and x2 + 0.1 or x - 0.1
          o:emit(("\\draw[arith unit arrow] %s .. controls %s and %s .. %s;"):format(pt(u, s * 0.28), pt(u, s * 0.75), pt(v, s * 0.75), pt(v, s * 0.28)))
          o:node("arith unit label, anchor=" .. (k == 1 and "south" or "north"), { (x + x2) / 2, s * 0.65 }, box(k == 1 and f or b, blank))
          o:track(x, s * 1.2)
        end
      end
      x = x2
    end
    o:node("arith digit", { x + w / 2, 0 }, box(e[1], hide))
    o:track(x, -0.3) o:track(x + w, 0.3)
    x = x + w
    prev = e
  end
end

------------------------------------------------------------------------
-- Uhr und Zeitspannen
------------------------------------------------------------------------
local function clock(s, cmd, default)
  local h, mi, sec = trim(s or ""):match("^(%d%d?)[:%.](%d%d)$")
  if not h then h, mi, sec = trim(s or ""):match("^(%d%d?)[:%.](%d%d)[:%.](%d%d)$") end
  h, mi, sec = tonumber(h), tonumber(mi), tonumber(sec)
  if h and h <= 24 and mi < 60 and (not sec or sec < 60) then return h, mi, sec end
  if s == default then return 8, 45 end
  warn(cmd .. ": Uhrzeit '" .. tostring(s) .. "' nicht lesbar, erwartet wird zum Beispiel " .. default)
  return clock(default, cmd, default)
end
local function ctex(h, mi, s) return ("%d{:}%02d"):format(h, mi) .. (s and ("{:}%02d"):format(s) or "") end
T.known.arithClock = "size;numbers;minutes;hours;digital;blank;gap"
T.cmd.arithClock = function(_, mm, C, a)
  local o = C.o
  local h, mi, s = clock(a[1], "arithClock", "8:45")
  local r = R.num(mm.size, 3) / 2
  local f = r / 1.5
  local function at(t, q) local w = (90 - 360 * t) * pi / 180 return { q * r * math.cos(w), q * r * math.sin(w) } end
  o:stage(1)
  o:emit(("\\path[arith clock face] (0,0) circle[radius=%s];"):format(fmt(r)))
  o:track(-r, -r) o:track(r, r)
  if K.bool(mm.minutes, true) then
    for i = 0, 59 do if i % 5 ~= 0 then o:line("arith clock minute", at(i / 60, 0.95), at(i / 60, 1)) end end
  end
  for i = 0, 11 do o:line("arith clock tick", at(i / 12, 0.9), at(i / 12, 1)) end
  local numbers = mm.numbers or "all"
  if numbers == true or numbers == "true" then numbers = "all" elseif numbers == "false" then numbers = "none" end
  if numbers ~= "none" then
    for i = 1, 12 do if numbers ~= "quarters" or i % 3 == 0 then o:node("arith clock number, scale=" .. fmt(max(0.5, min(1.4, f)), 2), at(i / 12, 0.76), m(i)) end end
  end
  if tostring(mm.hours) == "24" then
    for i = 13, 24 do o:node("arith clock number, scale=" .. fmt(max(0.4, min(1, f * 0.65)), 2), at(i / 12, 0.54), m(i)) end
  end
  local blank, gap = K.bool(mm.blank, false), K.bool(mm.gap, false)
  if not blank or C.sol then
    local e = blank and ", arith solution line" or ""
    local sec = s or 0
    o:line("arith clock hour" .. e, { 0, 0 }, at((h + mi / 60 + sec / 3600) / 12, 0.5))
    o:line("arith clock hand" .. e, { 0, 0 }, at((mi + sec / 60) / 60, 0.82))
    if s then o:line("arith clock second" .. e, { 0, 0 }, at(s / 60, 0.86)) end
  end
  o:emit(("\\path[arith clock center] (0,0) circle[radius=%s];"):format(fmt(0.05 * f + 0.02)))
  if K.bool(mm.digital, gap) then
    o:stage(2)
    o:node("arith digit, anchor=north", { 0, -r - 0.12 }, box(ctex(h, mi, s), gap))
    o:track(0, -r - 0.65)
  end
end

-- Digitaluhr: Siebensegment-Ziffern; Segmente a bis g als Bits 1 bis 64
local segments = { [0] = 0x3f, 0x06, 0x5b, 0x4f, 0x66, 0x6d, 0x7d, 0x07, 0x7f, 0x6f }
T.known.arithDigitalClock = "size;hours;zero;frame;unlit;blank"
T.cmd.arithDigitalClock = function(_, mm, C, a)
  local o = C.o
  local h, mi, s = clock(a[1], "arithDigitalClock", "14:35")
  local H = R.num(mm.size, 1)
  local w, t = 0.52 * H, 0.055 * H                     -- Breite einer Ziffer, halbe Dicke eines Segments
  local blank, unlit = K.bool(mm.blank, false), K.bool(mm.unlit, true)
  local half
  if tostring(mm.hours) == "12" then
    half = h % 24 >= 12 and "PM" or "AM"
    h = h % 12 == 0 and 12 or h % 12
  end
  local on = "arith digital on" .. (blank and ", arith digital solution" or "")
  local function bar(st, x, y, len, up)                -- Segment mit spitzen Enden
    local g = 0.012 * H
    local P = { { g, 0 }, { g + t, t }, { len - g - t, t }, { len - g, 0 }, { len - g - t, -t }, { g + t, -t } }
    for i, p in ipairs(P) do P[i] = up and { x + p[2], y + p[1] } or { x + p[1], y + p[2] } end
    o:poly(st, P, true)
  end
  local place = { { 0, 1 }, { 1, 0.5, true }, { 1, 0, true }, { 0, 0 }, { 0, 0, true }, { 0, 0.5, true }, { 0, 0.5 } }
  local x = 0
  local L = {}
  local function two(v, zero) L[#L + 1] = (v > 9 or zero) and v // 10 or -1 L[#L + 1] = v % 10 end
  two(h, K.bool(mm.zero, true)) L[#L + 1] = ":" two(mi, true)
  if s then L[#L + 1] = ":" two(s, true) end
  local total = 0
  for i, d in ipairs(L) do total = total + (d == ":" and 0.24 * H or w + 0.2 * H) end
  total = total - 0.2 * H
  local pad = 0.28 * H
  o:stage(1)
  if K.bool(mm.frame, true) then o:rect("arith digital frame", -pad, -pad, total + pad + (half and 0.5 * H or 0), H + pad) end
  for _, d in ipairs(L) do
    if d == ":" then
      for _, y in ipairs { 0.3, 0.7 } do o:rect("arith digital on", x - 0.02 * H, y * H - t, x - 0.02 * H + 2 * t, y * H + t) end
      x = x + 0.24 * H
    else
      for i, p in ipairs(place) do
        local lit = d >= 0 and segments[d] & (1 << (i - 1)) ~= 0
        local u, v = x + p[1] * w, p[2] * H
        local len = p[3] and H / 2 or w
        if lit and (not blank or C.sol) then bar(on, u, v, len, p[3])
        elseif unlit or blank then bar("arith digital off", u, v, len, p[3]) end
      end
      x = x + w + 0.2 * H
    end
  end
  if half and (not blank or C.sol) then
    o:node("arith digital text, anchor=base west, scale=" .. fmt(max(0.4, 0.9 * H), 2), { total + 0.12 * H, 0 }, half)
    o:track(total + 0.55 * H, 0)
  end
end

local function duration(t, F)                          -- Minuten -> "1 h 35 min"
  return (split(Q.new(t * 60), { U.h, U.min }, F))
end
T.known.arithTimeSpan = "width;via;blank;gap;statement"
T.cmd.arithTimeSpan = function(_, mm, C, a)
  local o, F = C.o, C.fmt
  local h, mi = clock(a[1], "arithTimeSpan", "8:45")
  local t1 = h * 60 + mi
  local t2, findend
  if (a[2] or ""):find("%a") then
    local p = quantity(a[2], "arithTimeSpan", "1 h 35 min")
    local v = p.q / 60
    if p.kind ~= "time" or v.x or v.d ~= 1 or v.n > 7 * 1440 then warn("arithTimeSpan: erwartet wird eine Dauer in ganzen Minuten") v = Q.new(95) end
    t2, findend = t1 + v.n, true
  else
    local h2, m2 = clock(a[2], "arithTimeSpan", "10:20")
    t2 = h2 * 60 + m2
    if t2 < t1 then t2 = t2 + 1440 end
  end
  -- Spruenge: bis zur vollen Stunde, ganze Stunden, Rest
  local S = { t1 }
  if mm.via ~= "none" and t2 - t1 > 0 then
    local c, d = ceil(t1 / 60) * 60, floor(t2 / 60) * 60
    if c <= t2 and c > t1 then S[#S + 1] = c end
    if d > S[#S] then S[#S + 1] = d end
  end
  if t2 > S[#S] then S[#S + 1] = t2 end
  local n = #S - 1
  local w = R.num(mm.width, max(4, 2.2 * n + 1.5))
  local blank, gap = K.bool(mm.blank, false), K.bool(mm.gap, false)
  local X = { 0 }
  local least = n > 0 and min(1.5, w / n) or 0         -- jeder Sprung mindestens so breit, der Rest nach Dauer
  for i = 1, n do X[i + 1] = X[i] + least + (w - n * least) * (S[i + 1] - S[i]) / (t2 - t1) end
  local function name(t)
    local day = t // 1440
    t = t % 1440
    return ctex(t // 60, t % 60) .. (day > 0 and "^{+" .. day .. "}" or "")
  end
  o:stage(1)
  o:line("arith axis", { -0.3, 0 }, { X[#X] + 0.3, 0 })
  o:track(-0.5, -0.6) o:track(X[#X] + 0.5, 0.9)
  for i, x in ipairs(X) do
    o:stage(i)
    o:line("arith tick", { x, -0.1 }, { x, 0.1 })
    local hide = i > 1 and (i < #X or findend) and blank or i == #X and i > 1 and findend and gap
    o:node("arith tick label, anchor=north", { x, -0.16 }, box(name(S[i]), hide))
    if i > 1 then
      local y = X[i - 1]
      o:emit(("\\draw[arith unit arrow] %s .. controls %s and %s .. %s;"):format(pt(y, 0.1), pt(y + (x - y) * 0.2, 0.65), pt(x - (x - y) * 0.2, 0.65), pt(x, 0.1)))
      o:node("arith unit label, anchor=south", { (x + y) / 2, 0.53 }, box(duration(S[i] - S[i - 1], F), blank))
    end
  end
  if K.bool(mm.statement, gap and not findend) then
    o:stage(#X + 1)
    local de = C.lang == "de"
    local s
    if findend then s = m(name(t1) .. "+" .. duration(t2 - t1, F) .. "={}") .. box(name(t2), blank or gap)
    else s = (de and "Dauer: " or "duration: ") .. box(duration(t2 - t1, F), blank or gap) end
    o:node("arith unit text, anchor=north", { X[#X] / 2, -0.75 }, s)
    o:track(0, -1.35)
  end
end

------------------------------------------------------------------------
-- Messgeraete zum Ablesen
------------------------------------------------------------------------
-- Skala bis zum naechsten runden Hoechstwert: Ende, grosse und kleine Teilung
local function gauge(v, mm, n)
  local top
  if mm.max and mm.max ~= true then top = T.number(mm.max).q
  else top = val(v) > 0 and T.nice(val(v), 1) or Q.new(1) end
  if val(top) <= 0 then warn("max: erwartet wird eine positive Zahl") top = Q.new(1) end
  local big, small
  if mm.labels and mm.labels ~= true then big = T.number(mm.labels).q else big = T.nice(val(top), n) end
  if val(big) <= 0 or val(top) / val(big) > 60 then warn("labels: Abstand ungeeignet") big = T.nice(val(top), n) end
  if mm.ticks and mm.ticks ~= true then small = T.number(mm.ticks).q
  else small = big / (tostring(big.n):find("^2") and 4 or 5) end
  if val(small) <= 0 or val(top) / val(small) > 400 then warn("ticks: Abstand ungeeignet") small = big / 5 end
  return top, big, small
end
local function reading(C, mm, p, x, y)
  local gap = K.bool(mm.gap, false)
  if K.bool(mm.statement, gap) then
    C.o:stage(3)
    C.o:node("arith unit text, anchor=north", { x, y - 0.12 }, box(qtex(p, C.fmt), gap))
    C.o:track(x, y - 0.75)
  end
end
local function single(p, cmd)                          -- Wert in der (letzten) angegebenen Einheit
  local u = p.parts[#p.parts].u
  return p.q / u.q, u
end
T.known.arithRuler = "length;start;object;height;statement;gap;blank"
T.cmd.arithRuler = function(_, mm, C, a)
  local o, F = C.o, C.fmt
  local p = trim(a[1] or "") ~= "" and quantity(a[1], "arithRuler", "4.7 cm") or nil
  if p and p.kind ~= "length" then warn("arithRuler: erwartet wird eine Laenge") p = quantity("4.7 cm", "", "4.7 cm") end
  local s = R.num(mm.start, 0)
  local len = p and val(p.q) * 100 or 0
  if len > 40 then warn("arithRuler: hoechstens 40 cm") len = 40 end
  local W = floor(R.num(mm.length, max(5, ceil(s + len - 1e-9) + 1)) + 0.5)
  W = max(1, min(60, W))
  local h = R.num(mm.height, 1)
  o:stage(1)
  o:rect("arith ruler", -0.25, -h, W + 0.25, 0)
  for i = 0, 10 * W do
    local l = i % 10 == 0 and 0.4 or i % 5 == 0 and 0.3 or 0.18
    o:line(i % 10 == 0 and "arith ruler tick" or "arith ruler subtick", { i / 10, 0 }, { i / 10, -l * min(1, h) })
  end
  for i = 0, W do o:node("arith ruler label, anchor=north", { i, -0.42 * min(1, h) }, m(i)) end
  o:node("arith ruler label, anchor=south east", { W + 0.22, -h + 0.02 }, "cm")
  if p and (not K.bool(mm.blank, false) or C.sol) then
    o:stage(2)
    local x1, x2 = s, s + len
    local e = K.bool(mm.blank, false) and ", arith solution line" or ""
    local kind = mm.object or "bar"
    if kind == "pencil" then
      local t = min(0.7, len * 0.4)
      o:poly("arith ruler object" .. e, { { x1, 0.12 }, { x2 - t, 0.12 }, { x2, 0.27 }, { x2 - t, 0.42 }, { x1, 0.42 } }, true)
      o:line("arith ruler subtick", { x2 - t, 0.12 }, { x2 - t, 0.42 })
      o:poly("arith ruler tip", { { x2 - 0.3 * t, 0.225 }, { x2, 0.27 }, { x2 - 0.3 * t, 0.315 } }, true)
    elseif kind == "segment" then
      o:line("arith ruler segment" .. e, { x1, 0.25 }, { x2, 0.25 })
      for _, x in ipairs { x1, x2 } do o:line("arith ruler segment" .. e, { x, 0.15 }, { x, 0.35 }) end
    else
      if kind ~= "bar" then warn("object: erwartet wird bar, pencil oder segment") end
      o:rect("arith ruler object" .. e, x1, 0.1, x2, 0.45)
    end
    o:track(x1, 0.5)
  end
  if p then reading(C, mm, p, W / 2, -h) end
end

T.known.arithWeighing = "max;labels;ticks;size;blank;gap;statement"
T.cmd.arithWeighing = function(_, mm, C, a)
  local o, F = C.o, C.fmt
  local p = quantity(a[1], "arithWeighing", "350 g")
  if p.kind ~= "mass" then warn("arithWeighing: erwartet wird eine Masse") p = quantity("350 g", "", "350 g") end
  local v, u = single(p)
  local top, big, small = gauge(v, mm, 10)
  if val(v) > val(top) then warn("arithWeighing: der Wert liegt ueber max") end
  local r = R.num(mm.size, 3) / 2
  local function at(q, k) local w = (90 - 360 * val(q) / val(top)) * pi / 180 return { k * r * math.cos(w), k * r * math.sin(w) } end
  o:stage(1)
  -- Schale, Hals, Gehaeuse
  o:poly("arith gauge body", { { -1.2 * r, -1.15 * r }, { 1.2 * r, -1.15 * r }, { 1.05 * r, 1.15 * r }, { -1.05 * r, 1.15 * r } }, true)
  o:rect("arith gauge body", -0.15 * r, 1.15 * r, 0.15 * r, 1.3 * r)
  o:poly("arith gauge body", { { -0.9 * r, 1.3 * r }, { 0.9 * r, 1.3 * r }, { 1.2 * r, 1.5 * r }, { -1.2 * r, 1.5 * r } }, true)
  o:emit(("\\path[arith gauge face] (0,0) circle[radius=%s];"):format(fmt(r)))
  local i = 0
  while val(small * i) < val(top) * (1 - 1e-9) do
    o:line("arith gauge subtick", at(small * i, 0.92), at(small * i, 1)) i = i + 1
  end
  i = 0
  while val(big * i) < val(top) * (1 - 1e-9) do
    o:line("arith gauge tick", at(big * i, 0.87), at(big * i, 1))
    o:node("arith gauge label", at(big * i, 0.7), m(plain(big * i, F))) i = i + 1
  end
  o:node("arith gauge label", { 0, (not K.bool(mm.blank, false) and at(v, 1)[2] < 0 and 0.36 or -0.36) * r }, m(u.tex))
  if not K.bool(mm.blank, false) or C.sol then
    o:stage(2)
    o:line("arith gauge pointer" .. (K.bool(mm.blank, false) and ", arith solution line" or ""), at(v, -0.12), at(v, 0.9))
  end
  o:stage(1)
  o:emit(("\\path[arith clock center] (0,0) circle[radius=%s];"):format(fmt(0.05 * r)))
  reading(C, mm, p, 0, -1.15 * r)
end

T.known.arithMeasuringCup = "max;labels;ticks;size;height;blank;gap;statement"
T.cmd.arithMeasuringCup = function(_, mm, C, a)
  local o, F = C.o, C.fmt
  local p = quantity(a[1], "arithMeasuringCup", "300 ml")
  if p.kind ~= "volume" then warn("arithMeasuringCup: erwartet wird ein Volumen") p = quantity("300 ml", "", "300 ml") end
  local v, u = single(p)
  local top, big, small = gauge(v, mm, 5)
  local w, h = R.num(mm.size, 2.2), R.num(mm.height, 3)
  local function Y(q) return val(q) / val(top) * h end
  if val(v) > val(top) * 1.08 then warn("arithMeasuringCup: der Wert liegt ueber max") v = top end
  local H = h * 1.12 + 0.1
  if not K.bool(mm.blank, false) or C.sol then
    o:stage(2)
    o:rect(K.bool(mm.blank, false) and "arith gauge liquid, arith gauge solution" or "arith gauge liquid", 0, 0, w, Y(v))
    o:line("arith gauge level", { 0, Y(v) }, { w, Y(v) })
  end
  o:stage(1)
  local i = 1
  while val(small * i) <= val(top) * (1 + 1e-9) do o:line("arith gauge subtick", { 0, Y(small * i) }, { 0.16 * w, Y(small * i) }) i = i + 1 end
  i = 1
  while val(big * i) <= val(top) * (1 + 1e-9) do
    local q = big * i
    o:line("arith gauge tick", { 0, Y(q) }, { 0.26 * w, Y(q) })
    o:node("arith gauge label, anchor=west", { 0.3 * w, Y(q) }, m(plain(q, F) .. (val(big * (i + 1)) > val(top) * (1 + 1e-9) and "\\," .. u.tex or ""))) i = i + 1
  end
  o:poly("arith gauge glass", { { -0.12 * w, H }, { 0, H - 0.12 * w }, { 0, 0 }, { w, 0 }, { w, H } })
  -- Henkel
  o:emit(("\\path[arith gauge glass] %s .. controls %s and %s .. %s;"):format(pt(w, 0.8 * h), pt(w * 1.45, 0.8 * h), pt(w * 1.45, 0.25 * h), pt(w, 0.25 * h)))
  o:track(w * 1.35, 0) o:track(-0.12 * w, H)
  reading(C, mm, p, w / 2, 0)
end

------------------------------------------------------------------------
-- Massstab
------------------------------------------------------------------------
local function ratio(s, cmd)
  local a, b = trim(s or ""):gsub("[ %.]", ""):gsub("\\,", ""):match("^(%d+):(%d+)$")
  a, b = math.tointeger(tonumber(a)), math.tointeger(tonumber(b))
  if a and b and a > 0 and b > 0 then return Q.new(b, a), a, b end
  warn(cmd .. ": Massstab '" .. tostring(s) .. "' nicht lesbar, erwartet wird zum Beispiel 1:25000")
  return Q.new(25000), 1, 25000
end
local function handy(q)                                -- passende Laengeneinheit
  for _, k in ipairs { "km", "m", "cm", "mm" } do if val(q) >= val(U[k].q) * (1 - 1e-12) then return U[k] end end
  return U.mm
end
T.textknown.arithScaleConvert = D.set("find;to;equation;steps;gap;digits")
T.texts.arithScaleConvert = function(a, mm, F, lang)
  local k = ratio(a[1], "arithScaleConvert")
  local p = quantity(a[2], "arithScaleConvert", "4 cm")
  if p.kind ~= "length" then warn("arithScaleConvert: erwartet wird eine Laenge") p = quantity("4 cm", "", "4 cm") end
  local find = mm.find or "real"
  if find ~= "real" and find ~= "map" then warn("find: erwartet wird real oder map") find = "real" end
  local f = find == "real" and k or Q.new(1) / k
  local q = p.q * f
  local u = mm.to and unit(mm.to) or handy(q)
  if not u or u.kind ~= "length" then warn("to: '" .. tostring(mm.to) .. "' ist keine Laengeneinheit") u = handy(q) end
  local s, r = into(q, u, F, mm.digits and floor(R.num(mm.digits, 2)))
  local l = qtex(p, F)
  if K.bool(mm.steps, false) then
    local e = p.parts[#p.parts].u
    local w = find == "map" and val(e.q) > val(u.q) and u or e
    local start = into(p.q, w, F)
    if w ~= e or #p.parts > 1 then l = l .. "=" .. start end
    local up = val(f) >= 1
    l = start .. (up and "\\cdot " or lang == "de" and "\\mathbin{:}" or "\\div ") .. plain(up and f or Q.new(1) / f, F)
    if w ~= e or #p.parts > 1 then l = qtex(p, F) .. "=" .. start .. ",\\quad " .. l end
    if w ~= u then l = l .. "=" .. into(q, w, F) end
  end
  if K.bool(mm.steps, false) then mm.equation = mm.equation or "true" end
  return T.result(mm, "\\ensuremath{" .. s .. "}", l, r and "\\approx" or (K.bool(mm.steps, false) and "=" or "\\mathrel{\\widehat{=}}"))
end

T.known.arithScaleBar = "width;parts;to;height;statement;blank"
T.cmd.arithScaleBar = function(_, mm, C, a)
  local o, F = C.o, C.fmt
  local k, za, zb = ratio(a[1], "arithScaleBar")
  local want = R.num(mm.width, 5)
  if want <= 0 then want = 5 end
  local n = max(1, min(20, floor(R.num(mm.parts, 4))))
  -- runde Laenge je Teil, in der passenden Einheit
  local real = want / 100 * val(k)                     -- Meter in Wirklichkeit
  local u = mm.to and unit(mm.to) or nil
  if mm.to and (not u or u.kind ~= "length") then warn("to: '" .. tostring(mm.to) .. "' ist keine Laengeneinheit") u = nil end
  u = u or handy(Q.new(floor(max(1, real * 1e6)), 1000000))
  local goal = real / n / val(u.q)
  local base, part = T.pow10(max(-9, min(12, floor(math.log(goal, 10) + 1e-9)))), nil
  for _, e in ipairs { Q.new(1), Q.new(2), Q.new(5, 2), Q.new(5), Q.new(10) } do
    local q = base * e                                 -- der runde Wert, der am naechsten liegt
    if not part or abs(math.log(val(q) / goal)) < abs(math.log(val(part) / goal)) then part = q end
  end
  local w = val(part) * val(u.q) / val(k) * 100
  local h = R.num(mm.height, 0.18)
  local blank = K.bool(mm.blank, false)
  o:stage(1)
  for i = 0, n - 1 do o:rect(i % 2 == 0 and "arith scale dark" or "arith scale light", i * w, 0, (i + 1) * w, h) end
  local txt, wd = {}, {}
  for i = 0, n do
    txt[i] = plain(part * i, F) .. (i == n and "\\," .. u.tex or "")
    wd[i] = T.width(txt[i])
    if blank and i > 0 then wd[i] = max(wd[i] * 1.5, 0.9) + 0.1 end
  end
  local every = n                                      -- so viele Beschriftungen, wie nebeneinander passen
  for st = n, 1, -1 do
    local fits = n % st == 0
    for i = st, n, st do if st * w < (wd[i - st] + wd[i]) / 2 + 0.12 then fits = false end end
    if fits then every = st end
  end
  for i = 0, n, every do o:node("arith tick label, anchor=south, text depth=0.4ex", { i * w, h + 0.03 }, box(txt[i], blank and i > 0)) end
  o:track(-0.2, 0) o:track(n * w + 0.6, h + 0.5)
  if K.bool(mm.statement, false) then
    o:stage(2)
    local one = into(k / 100, handy(k / 100), F)
    o:node("arith unit text, anchor=north", { n * w / 2, -0.12 }, m(plain(Q.new(za), F) .. ":" .. plain(Q.new(zb), F)) .. ",\\quad " .. m("1\\,\\text{cm}\\mathrel{\\widehat{=}}{}") .. box(one, blank))
    o:track(n * w / 2 - 2, -0.7) o:track(n * w / 2 + 2, -0.7)
  end
end

T.known.arithScaleFigure = "cell;labels;blank;paper"
T.cmd.arithScaleFigure = function(_, mm, C, a)
  local o, F = C.o, C.fmt
  local k, za, zb = ratio(a[2], "arithScaleFigure")
  local f = 1 / val(k)
  local P = R.points(a[1])
  if not P or #P < 2 then warn("arithScaleFigure: erwartet werden Punkte wie (0,0)(3,0)(3,2)") P = { { 0, 0 }, { 3, 0 }, { 3, 2 }, { 0, 2 } } end
  local x1, y1, x2, y2 = 1 / 0, 1 / 0, -1 / 0, -1 / 0
  for _, p in ipairs(P) do x1, y1, x2, y2 = min(x1, p[1]), min(y1, p[2]), max(x2, p[1]), max(y2, p[2]) end
  local c = R.num(mm.cell, 0.5)
  local w, h = x2 - x1, y2 - y1
  if (w * (1 + f) + 3) * c > 60 then warn("arithScaleFigure: das Bild wird zu gross") return end
  local W, H = ceil(w - 1e-9) + 1 + ceil(w * f - 1e-9) + 2, ceil(max(h, h * f) - 1e-9) + 2
  o:stage(1)
  if K.bool(mm.paper, true) then
    for i = 0, W do o:line("arith scale grid", { i * c, 0 }, { i * c, H * c }) end
    for i = 0, H do o:line("arith scale grid", { 0, i * c }, { W * c, i * c }) end
  end
  o:track(0, 0) o:track(W * c, H * c)
  local function draw(st, x0, s)
    local L = {}
    for i, p in ipairs(P) do L[i] = { (x0 + (p[1] - x1) * s) * c, (1 + (p[2] - y1) * s) * c } end
    o:poly(st, L, true)
  end
  draw("arith scale original", 1, 1)
  local labels = K.bool(mm.labels, false)
  local x0 = 2 + ceil(w - 1e-9)
  local de = C.lang == "de"
  if labels then
    o:node("arith tick label, anchor=north", { (1 + w / 2) * c, -0.08 }, de and "Original" or "original")
    o:node("arith tick label, anchor=north", { (x0 + w * f / 2) * c, -0.08 }, m(plain(Q.new(za), F) .. ":" .. plain(Q.new(zb), F)))
    o:track(0, -0.55)
  end
  if not K.bool(mm.blank, false) or C.sol then
    o:stage(2)
    draw(K.bool(mm.blank, false) and "arith scale image, arith gauge solution" or "arith scale image", x0, f)
  end
end
end
