-- hhgym-arithmetic-places.lua -- Stellenwerttafel, Buendeln, Verschieben, Nachbarzahlen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
local K, D, N, Q, R, warn = T.K, T.D, T.N, T.Q, T.R, T.warn
local max, min, abs, floor, ceil = math.max, math.min, math.abs, math.floor, math.ceil
local trim = K.trim

------------------------------------------------------------------------
-- Namen der Stellen, von 10^-6 bis 10^14
------------------------------------------------------------------------
local short = {
  de = { [0] = "E", "Z", "H", "T", "ZT", "HT", "M", "ZM", "HM", "Md", "ZMd", "HMd", "B", "ZB", "HB",
    [-1] = "z", [-2] = "h", [-3] = "t", [-4] = "zt", [-5] = "ht", [-6] = "m" },
  en = { [0] = "O", "T", "H", "Th", "TTh", "HTh", "M", "TM", "HM", "B", "TB", "HB", "Tr", "TTr", "HTr",
    [-1] = "t", [-2] = "h", [-3] = "th", [-4] = "tth", [-5] = "hth", [-6] = "m" },
}
local long = {
  de = { [0] = "Einer", "Zehner", "Hunderter", "Tausender", "Zehn-|tausender", "Hundert-|tausender", "Millionen",
    "Zehn-|millionen", "Hundert-|millionen", "Milliarden", "Zehn-|milliarden", "Hundert-|milliarden", "Billionen",
    "Zehn-|billionen", "Hundert-|billionen",
    [-1] = "Zehntel", [-2] = "Hundertstel", [-3] = "Tausendstel", [-4] = "Zehn-|tausendstel", [-5] = "Hundert-|tausendstel", [-6] = "Millionstel" },
  en = { [0] = "ones", "tens", "hundreds", "thousands", "ten|thousands", "hundred|thousands", "millions", "ten|millions",
    "hundred|millions", "billions", "ten|billions", "hundred|billions", "trillions", "ten|trillions", "hundred|trillions",
    [-1] = "tenths", [-2] = "hundredths", [-3] = "thousandths", [-4] = "ten-|thousandths", [-5] = "hundred-|thousandths", [-6] = "millionths" },
}
local classes = {
  de = { [0] = "Einer", "Tausender", "Millionen", "Milliarden", "Billionen", [-1] = "Dezimalstellen" },
  en = { [0] = "ones", "thousands", "millions", "billions", "trillions", [-1] = "decimals" },
}
local top, bottom = 14, -6
local function pick(t, lang) return t[lang] or t.en end
function T.placeshort(lang, k)
  return pick(short, lang)[k] or "10^{" .. k .. "}"
end
local function power(k) return N.shift(N.parse("1"), k) end

------------------------------------------------------------------------
-- Zeilen lesen: "30472", "5.08" oder Anzahlen "3|14|2.5|12"
------------------------------------------------------------------------
local function readrow(s)
  if type(s) == "string" and s:find("|", 1, true) then
    local a, b = s:match("^([^%.]*)%.(.*)$")
    a, b = a or s, b or ""
    local L, F, cells = K.splittop(a, "|"), {}, {}
    if trim(b) ~= "" then F = K.splittop(b, "|") end
    local q = Q.new(0)
    local function put(k, v)
      v = trim(v)
      local n = v == "" and 0 or math.tointeger(tonumber(v))
      if not n or n < 0 then warn("Anzahl '" .. v .. "' ist keine natuerliche Zahl") n = 0 end
      cells[k] = n
      q = q + power(k).q * n
    end
    for i, v in ipairs(L) do put(#L - i, v) end
    for i, v in ipairs(F) do put(-i, v) end
    return { cells = cells, hi = #L - 1, lo = -#F, z = N.fromq(q), counts = true }
  end
  local z = T.number(s)
  if z.rep ~= "" then
    warn("Periodische Zahl " .. N.raw(z) .. ": nur die ersten Stellen passen in die Tafel")
    z = N.make(z.neg, z.int, (z.frac .. z.rep:rep(6)):sub(1, 6))
  end
  if z.neg then warn("Die Stellenwerttafel zeigt nur den Betrag von " .. N.raw(z)) end
  local cells = {}
  for k = #z.int - 1, -#z.frac, -1 do cells[k] = N.digit(z, k) end
  return { cells = cells, hi = #z.int - 1, lo = -#z.frac, z = z }
end

------------------------------------------------------------------------
-- Tafel: Spalten, Kopf, Linien
------------------------------------------------------------------------
local pitch, per = 0.2, 5
-- n Plaettchen in Fuenferreihen um (x, y); liefert die Orte
-- (die letzten out beginnen eine neue Reihe)
local function countrows(n, out) out = out or 0 return ceil((n - out) / per) + ceil(out / per) end
local function counters(n, x, y, out)
  out = out or 0
  local P, rows = {}, countrows(n, out)
  for i = 1, n do
    local j = i <= n - out and i or i - (n - out) + per * ceil((n - out) / per)
    local r, c = (j - 1) // per, (j - 1) % per
    P[i] = { x + (c - (min(n, per) - 1) / 2) * pitch, y + ((rows - 1) / 2 - r) * pitch }
  end
  return P
end
local function countheight(n, out) return max(1, countrows(n, out)) * pitch + 0.2 end

local function table_(C, hi, lo, show, extra)
  local m = C.m
  local h, l = hi, lo
  if m.highest then h = T.place(m.highest, hi) end
  if m.lowest then l = T.place(m.lowest, lo) end
  if h < hi or l > lo then warn("highest und lowest lassen Stellen der Zahlen weg, die Tafel wird breiter") end
  h, l = max(h, hi, 0), min(l, lo, 0)
  if h > top or l < bottom then
    warn("Die Tafel reicht von 10^" .. bottom .. " bis 10^" .. top)
    h, l = min(h, top), max(l, bottom)
  end
  local head = {}
  if m.head == nil or m.head == true then head = { "short" }
  elseif m.head ~= "none" and m.head ~= "false" then
    for _, x in ipairs(K.splittop(m.head)) do head[#head + 1] = trim(x) end
  end
  local withclass = false
  for _, x in ipairs(head) do if x == "classes" then withclass = true end end
  local B = { hi = h, lo = l, C = C, head = {} }
  local w = show == "digits" and 0.7 or 1.25
  for _, x in ipairs(head) do
    local r = { kind = x, h = x == "classes" and 0.5 or 0.55, t = {} }
    if x ~= "classes" then
      for k = h, l, -1 do
        local t
        if x == "short" then
          t = pick(short, C.lang)[withclass and k >= 0 and k % 3 or k]
          w = max(w, T.width(t) + 0.2)
        elseif x == "names" then
          t = pick(long, C.lang)[k]
          if t:find("|") then r.h = 0.85 end
          for p in t:gmatch("[^|]+") do w = max(w, T.width(p) * 0.92 + 0.25) end
          t = t:gsub("|", "\\\\")
        elseif x == "values" then
          t = T.math(N.tex(power(k), C.fmt)); w = max(w, T.width(t) * 0.9 + 0.25)
        elseif x == "powers" then t = "$10^{" .. k .. "}$"; r.h = 0.6 w = max(w, 0.85)
        else warn("head: '" .. x .. "' gibt es nicht (classes, short, names, values, powers)") t = "" end
        r.t[k] = t
      end
    end
    B.head[#B.head + 1] = r
  end
  if m["column width"] then w = R.num(m["column width"], w) end
  B.w = w
  B.left = 0
  B.right = (h - l + 1) * w
  function B.x(k) return (h - k + 0.5) * w end
  function B.edge(k) return (h - k) * w end         -- linker Rand der Spalte k
  -- Spalten neben der Tafel: {side="left"|"right", w=, title=}
  B.extra = extra or {}
  local a, b = B.left, B.right
  for _, e in ipairs(B.extra) do
    if e.side == "left" then e.x2 = a; a = a - e.w; e.x1 = a else e.x1 = b; b = b + e.w; e.x2 = b end
  end
  B.x1, B.x2 = a, b
  B.headheight = 0
  for _, r in ipairs(B.head) do B.headheight = B.headheight + r.h end
  return B
end

-- rows: {{y1=, y2=}, ...} von oben nach unten (y1 oben); gaps zwischen Zeilen sind erlaubt
local function drawtable(B, rows)
  local C, o, m = B.C, B.C.o, B.C.m
  local y = B.headheight
  if #B.head > 0 then
    o:rect("arith head", B.x1, 0, B.x2, y)
    for i, r in ipairs(B.head) do
      local y2 = y - r.h
      local mid = (y + y2) / 2
      if r.kind == "classes" then
        for c = floor(B.hi / 3), 0, -1 do
          local u, v = min(B.hi, 3 * c + 2), max(B.lo, 3 * c)
          local t = pick(classes, C.lang)[c]
          if T.width(t) * 0.92 > (u - v + 1) * B.w - 0.05 then t = pick(short, C.lang)[3 * c] end
          o:node("arith head label", { (B.edge(u) + B.edge(v - 1)) / 2, mid }, t)
          if u < B.hi then o:line("arith table", { B.edge(u), y }, { B.edge(u), y2 }) end
        end
        if B.lo < 0 then
          local t = pick(classes, C.lang)[-1]
          if T.width(t) * 0.92 <= -B.lo * B.w - 0.05 then o:node("arith head label", { (B.edge(-1) + B.right) / 2, mid }, t) end
        end
      else
        for k = B.hi, B.lo, -1 do
          o:node("arith head label", { B.x(k), mid }, r.t[k])
          if k < B.hi then o:line("arith table", { B.edge(k), y }, { B.edge(k), y2 }) end
        end
      end
      if i < #B.head then o:line("arith table", { B.left, y2 }, { B.right, y2 }) end
      y = y2
    end
    for _, e in ipairs(B.extra) do o:node("arith head label", { (e.x1 + e.x2) / 2, B.headheight / 2 }, e.title) end
  end
  for _, r in ipairs(rows) do
    for k = B.hi - 1, B.lo, -1 do o:line("arith table", { B.edge(k), r.y1 }, { B.edge(k), r.y2 }) end
  end
  local function frame(y1, y2)
    o:rect("arith table frame", B.x1, y1, B.x2, y2)
    for _, e in ipairs(B.extra) do
      local x = e.side == "left" and e.x2 or e.x1
      o:line("arith table frame", { x, y1 }, { x, y2 })
    end
    if B.lo < 0 and m.comma ~= "none" and m.comma ~= "false" then o:line("arith comma", { B.edge(-1), y1 }, { B.edge(-1), y2 }) end
  end
  local start = B.headheight
  for i, r in ipairs(rows) do
    local nxt = rows[i + 1]
    if not nxt or nxt.y1 < r.y2 - 1e-6 then
      frame(start, r.y2)
      start = nxt and nxt.y1
    else o:line("arith table", { B.x1, r.y2 }, { B.x2, r.y2 }) end
    if i == 1 and #B.head > 0 then o:line("arith table frame", { B.x1, 0 }, { B.x2, 0 }) end
  end
end

local function counterstyle(C, k)
  return "arith counter" .. (C.m.colors == "places" and ", arith counter " .. k % 3 or "")
end
local function putcounter(C, style, p)
  C.o:track(p[1] - 0.08, p[2] - 0.08) C.o:track(p[1] + 0.08, p[2] + 0.08)
  C.o:emit(("\\path[%s] (%s,%s) circle[radius=0.075];"):format(style, K.fmt(p[1]), K.fmt(p[2])))
end
local function cellname(C, r, k) return C.name .. "-" .. r .. "-" .. (k < 0 and "m" .. -k or k) end

------------------------------------------------------------------------
-- \arithPlaceValue
------------------------------------------------------------------------
local tablekeys = "highest;lowest;head;column width;row height;comma;colors"
T.known.arithPlaceValue = tablekeys .. ";show;numbers;words;words width;blank;gaps;seed;rows"
T.cmd.arithPlaceValue = function(q, m, C, a)
  local o, rows = C.o, {}
  local hi, lo = 0, 0
  for _, s in ipairs(N.split(a[1])) do
    local r = readrow(s)
    rows[#rows + 1] = r
    hi, lo = max(hi, r.hi), min(lo, r.lo)
  end
  if #rows == 0 and not m.highest then hi = 5 end
  local show = type(m.show) == "string" and m.show or "digits"
  if show ~= "digits" and show ~= "counters" and show ~= "both" then warn("show: digits, counters oder both") show = "digits" end
  local blank = m.blank == true and { digits = true, counters = true, numbers = true, words = true } or T.set(m.blank)
  local extra = {}
  local wn = 0
  for _, r in ipairs(rows) do r.t = T.math(N.tex(r.z, C.fmt)); wn = max(wn, T.width(r.t) + 0.35) end
  local de = C.lang == "de"
  if m.numbers and m.numbers ~= "none" and m.numbers ~= "false" then
    extra[#extra + 1] = { kind = "numbers", side = m.numbers == "right" and "right" or "left", w = max(de and 1.1 or 1.4, wn), title = de and "Zahl" or "number" }
  end
  if K.bool(m.words, false) then
    extra[#extra + 1] = { kind = "words", side = "right", w = R.num(m["words width"], 5), title = de and "Zahlwort" or "in words" }
  end
  local B = table_(C, hi, lo, show, extra)
  for _ = #rows + 1, floor(R.num(m.rows, 0)) do rows[#rows + 1] = { cells = {}, empty = true } end
  -- Hoehen
  local y = 0
  for _, r in ipairs(rows) do
    local h = 0.6
    if show ~= "digits" then
      local n = 0
      for k = B.hi, B.lo, -1 do n = max(n, r.cells[k] or 0) end
      h = countheight(n) + (show == "both" and 0.45 or 0.15)
      h = max(h, 0.6)
    end
    if K.bool(m.words, false) and not r.empty then
      r.w = N.words(r.z, C.lang) or "?"
      local plain = r.w:gsub("\\%-", "")
      h = max(h, 0.15 + 0.42 * ceil(#plain * 0.165 / (extra[#extra].w - 0.2)))
    end
    h = max(h, R.num(m["row height"], 0))
    r.y1, r.y2 = y, y - h
    y = y - h
  end
  drawtable(B, rows)
  -- Luecken: Zahl, all oder Zeile:Stelle
  local list, G = {}, {}
  for i, r in ipairs(rows) do
    for k = B.hi, B.lo, -1 do if r.cells[k] then list[#list + 1] = { i, k } end end
  end
  if m.gaps then
    local S = T.pickgaps(m.gaps, m.seed, #list)
    if S then for n in pairs(S) do G[list[n][1] .. ":" .. list[n][2]] = true end
    else
      for _, s in ipairs(N.split(m.gaps)) do
        local r, k = s:match("^%s*(%d+)%s*:%s*(.-)%s*$")
        k = k and T.place(k)
        if not k or not rows[tonumber(r)] or not rows[tonumber(r)].cells[k] then warn("gaps: '" .. s .. "' ist kein Feld der Form Zeile:Stelle")
        else G[r .. ":" .. k] = true end
      end
    end
  end
  for i, r in ipairs(rows) do
    o:stage(i + 1)
    local ym = (r.y1 + r.y2) / 2
    for k = B.hi, B.lo, -1 do
      local n = r.cells[k]
      local x = B.x(k)
      o:coordinate(cellname(C, i, k), { x, ym })
      if n then
        local gap = G[i .. ":" .. k]
        local function sees(kind) return not (gap or blank[kind]) or C.sol end
        local red = function(kind) return (gap or blank[kind]) and ", arith solution" or "" end
        if show ~= "counters" and sees("digits") then
          o:node("arith digit" .. red("digits"), { x, show == "both" and r.y2 + 0.26 or ym }, T.math(tostring(n)))
        end
        if show ~= "digits" and n > 0 and sees("counters") then
          local style = (gap or blank.counters) and "arith counter, arith solution mark" or counterstyle(C, k)
          for _, p in ipairs(counters(n, x, show == "both" and (r.y1 + r.y2 + 0.38) / 2 or ym)) do putcounter(C, style, p) end
        end
      end
    end
    if not r.empty then
      for _, e in ipairs(B.extra) do
        if not blank[e.kind] or C.sol then
          local red = blank[e.kind] and ", arith solution" or ""
          if e.kind == "numbers" then o:node("inner sep=1pt" .. red, { (e.x1 + e.x2) / 2, ym }, r.t)
          else o:node(("arith words, anchor=west, text width=%scm"):format(K.fmt(e.w - 0.25)) .. red, { e.x1 + 0.05, ym }, r.w) end
        end
      end
    end
  end
end

------------------------------------------------------------------------
-- \arithRegroup: Buendeln und Entbuendeln
------------------------------------------------------------------------
T.known.arithRegroup = tablekeys .. ";mode;at;show;notes;blank"
T.cmd.arithRegroup = function(q, m, C, a)
  local o = C.o
  local r = readrow(a[1])
  local show = m.show == "digits" and "digits" or "counters"
  local mode = m.mode
  if mode ~= "bundle" and mode ~= "unbundle" then
    if mode then warn("mode: bundle oder unbundle") end
    mode = "bundle"
    if m.at then mode = "unbundle" end
  end
  local states, moves = { r.cells }, {}
  local function copy(c) local t = {} for k, v in pairs(c) do t[k] = v end return t end
  local hi, lo = r.hi, r.lo
  if mode == "bundle" then
    local only = m.at and {}
    for _, s in ipairs(only and N.split(m.at) or {}) do only[T.place(s, 0)] = true end
    local k = lo
    while k <= hi do
      local c = states[#states]
      local g = (c[k] or 0) // 10
      if g > 0 and (not only or only[k]) then
        local n = copy(c)
        n[k] = c[k] - 10 * g
        n[k + 1] = (c[k + 1] or 0) + g
        hi = max(hi, k + 1)
        states[#states + 1] = n
        moves[#moves + 1] = { from = k, to = k + 1, take = 10 * g, give = g }
      end
      k = k + 1
    end
    if #moves == 0 then warn("arithRegroup: nichts zu buendeln, in keiner Stelle liegen zehn oder mehr") end
  else
    local list = N.split(type(m.at) == "string" and m.at or "10")
    local function open(k)            -- eine Einheit der Stelle k in zehn der naechsten
      local c = states[#states]
      if (c[k] or 0) == 0 then
        if k >= hi then warn("arithRegroup: an der Stelle 10^" .. k .. " gibt es nichts zu entbuendeln") return false end
        if not open(k + 1) then return false end
        c = states[#states]
      end
      local n = copy(c)
      n[k] = c[k] - 1
      n[k - 1] = (c[k - 1] or 0) + 10
      lo = min(lo, k - 1)
      states[#states + 1] = n
      moves[#moves + 1] = { from = k, to = k - 1, take = 1, give = 10 }
      return true
    end
    for _, s in ipairs(list) do open(T.place(s, 1)) end
  end
  local B = table_(C, hi, lo, show)
  local blank = K.bool(m.blank, false) and not C.sol
  local rows, y = {}, 0
  local apart = 0.45
  for i, c in ipairs(states) do
    local ch = 0
    for k = hi, lo, -1 do
      local out = moves[i] and moves[i].from == k and moves[i].take >= 10 and moves[i].take or 0
      ch = max(ch, countheight(c[k] or 0, out))
    end
    local h = max(show == "digits" and 0.6 or ch + 0.15, R.num(m["row height"], 0))
    rows[i] = { y1 = y, y2 = y - h }
    y = y - h - apart
  end
  drawtable(B, rows)
  local function moved(i, k)            -- wie viele Plaettchen gehen weg, wie viele sind neu
    local out, new = 0, 0
    if moves[i] and moves[i].from == k then out = moves[i].take end
    if moves[i - 1] and moves[i - 1].to == k then new = moves[i - 1].give end
    return out, new
  end
  local place = {}
  for i, c in ipairs(states) do
    o:stage(2 * i - 1)
    place[i] = {}
    local ym = (rows[i].y1 + rows[i].y2) / 2
    for k = hi, lo, -1 do
      local n, x = c[k] or 0, B.x(k)
      o:coordinate(cellname(C, i, k), { x, ym })
      local out, new = moved(i, k)
      if show == "digits" then
        place[i][k] = { x1 = x - 0.2, x2 = x + 0.2, y1 = ym + 0.2, y2 = ym - 0.2, x = x }
        if n > 0 or (c[k] and k <= r.hi) or new > 0 then
          if not (blank and i > 1) then
            o:node("arith digit" .. (new > 0 and ", arith digit new" or ""), { x, ym }, T.math(tostring(n)))
          end
        end
      elseif n > 0 and not (blank and i > 1) then
        local P = counters(n, x, ym, out >= 10 and out or 0)
        -- neue Plaettchen stehen vorn (oben), abgegebene am Ende (unten)
        local function box(a1, b1)
          local z = { x1 = 99, x2 = -99, y1 = -99, y2 = 99 }
          for j = a1, b1 do
            z.x1, z.x2 = min(z.x1, P[j][1] - 0.12), max(z.x2, P[j][1] + 0.12)
            z.y1, z.y2 = max(z.y1, P[j][2] + 0.12), min(z.y2, P[j][2] - 0.12)
          end
          z.x = (z.x1 + z.x2) / 2
          return z
        end
        for j, p in ipairs(P) do
          local st = counterstyle(C, k)
          if j > n - out or j <= new then st = st .. ", arith counter moved" end
          putcounter(C, st, p)
        end
        if out > 1 then
          for g = 1, out // 10 do
            local z = box(n - out + 10 * g - 9, n - out + 10 * g)
            o:rect("arith bundle", z.x1, z.y2, z.x2, z.y1)
          end
          place[i][k] = { out = box(n - out + 1, n) }
        elseif out == 1 then place[i][k] = { out = box(n, n) } end
        if new > 0 then
          place[i][k] = place[i][k] or {}
          place[i][k].new = box(1, new)
          if new == 10 then
            local z = place[i][k].new
            o:rect("arith bundle", z.x1, z.y2, z.x2, z.y1)
          end
        end
      end
    end
  end
  for i, v in ipairs(moves) do
    o:stage(2 * i)
    if not blank then
      local s, t = place[i][v.from], place[i + 1][v.to]
      s, t = s and (s.out or s), t and (t.new or t)
      if s and t then
        local x1, y1, x2, y2 = s.x, s.y2 - 0.02, t.x, t.y1 + 0.02
        local d = (y1 - y2) * 0.5
        o:run("arith exchange", { { x1, y1 }, { x1, y1 - d, x2, y2 + d, x2, y2 } })
      end
    end
    if K.bool(m.notes, true) then
      local text = T.math(("%d\\,\\text{%s}=%d\\,\\text{%s}"):format(v.take, T.placeshort(C.lang, v.from), v.give, T.placeshort(C.lang, v.to)))
      if K.bool(m.blank, false) then text = "\\arithgap{" .. text .. "}" end
      o:node("arith note", { B.x2 + 0.15, rows[i].y2 - apart / 2 }, text)
      o:track(B.x2 + (K.bool(m.blank, false) and 2.9 or 1.8), rows[i].y2 - apart / 2)
    end
  end
end

------------------------------------------------------------------------
-- \arithShift: mal und durch 10, 100, 1000
------------------------------------------------------------------------
T.known.arithShift = tablekeys .. ";numbers;notes;blank"
T.cmd.arithShift = function(q, m, C, a)
  local o = C.o
  local z = T.number(a[1])
  if z.rep ~= "" then warn("arithShift: keine periodischen Zahlen") z = N.make(z.neg, z.int, z.frac) end
  local f = trim(a[2]):gsub("\\cdot%s*", "*"):gsub("\\times%s*", "*"):gsub("·", "*")
  local by, body = f:match("^([%*:/]?)%s*(.-)$")
  local k = T.place(body, 0)
  local down = by == ":" or by == "/"
  local s = down and -k or k
  local r = N.shift(z, s)
  local de = C.lang == "de"
  local tz, tr = T.math(N.tex(z, C.fmt)), T.math(N.tex(r, C.fmt))
  local extra = {}
  if m.numbers and m.numbers ~= "none" and m.numbers ~= "false" then
    extra[1] = { side = m.numbers == "right" and "right" or "left", w = max(de and 1.1 or 1.4, T.width(tz) + 0.35, T.width(tr) + 0.35), title = de and "Zahl" or "number" }
  end
  local B = table_(C, max(#z.int, #r.int) - 1, -max(#z.frac, #r.frac), "digits", extra)
  local h = max(0.6, R.num(m["row height"], 0))
  local apart = 0.75
  local rows = { { y1 = 0, y2 = -h }, { y1 = -h - apart, y2 = -2 * h - apart } }
  drawtable(B, rows)
  local blank = K.bool(m.blank, false)
  local red = blank and ", arith solution" or ""
  local y1, y2 = -h / 2, -1.5 * h - apart
  local first = z.int == "0" and -1 or #z.int - 1
  while first > -#z.frac and first < 0 and N.digit(z, first) == 0 do first = first - 1 end
  local from = {}
  for c = B.hi, B.lo, -1 do
    o:coordinate(cellname(C, 1, c), { B.x(c), y1 })
    o:coordinate(cellname(C, 2, c), { B.x(c), y2 })
    local d = N.digit(z, c)
    if d then
      o:stage(1)
      o:node("arith digit", { B.x(c), y1 }, T.math(tostring(d)))
      if c <= first and N.digit(r, c + s) and s ~= 0 then
        from[c + s] = true
        o:stage(2)
        if not blank or C.sol then o:line("arith shift", { B.x(c), y1 - 0.24 }, { B.x(c + s), y2 + 0.24 }) end
      end
    end
  end
  o:stage(3)
  if not blank or C.sol then
    for c = B.hi, B.lo, -1 do
      local d = N.digit(r, c)
      if d then o:node("arith digit" .. ((not from[c] and s ~= 0) and ", arith digit new" or "") .. red, { B.x(c), y2 }, T.math(tostring(d))) end
    end
  end
  for _, e in ipairs(extra) do
    o:stage(1)
    o:node("inner sep=1pt", { (e.x1 + e.x2) / 2, y1 }, tz)
    o:stage(3)
    if not blank or C.sol then o:node("inner sep=1pt" .. red, { (e.x1 + e.x2) / 2, y2 }, tr) end
  end
  if K.bool(m.notes, true) then
    o:stage(2)
    local colon = de and "{:}" or "\\div"
    o:node("arith note", { B.x2 + 0.15, -h - apart / 2 }, T.math((down and colon or "\\cdot") .. "\\," .. N.tex(power(k), C.fmt)))
    o:track(B.x2 + 1.2 + 0.15 * abs(k), -h)
  end
end

------------------------------------------------------------------------
-- \arithNeighbours: Vorgaenger, Nachfolger, Nachbarzehner ...
------------------------------------------------------------------------
T.known.arithNeighbours = "places;head;blank;gaps;seed;row height"
T.cmd.arithNeighbours = function(q, m, C, a)
  local o, de = C.o, C.lang == "de"
  local Z = T.numbers(a[1])
  local P = {}
  for _, s in ipairs(N.split(type(m.places) == "string" and m.places or "1,10,100")) do P[#P + 1] = T.place(s, 0) end
  table.sort(P)
  local names = m.head == "names"
  local whole = true
  for _, z in ipairs(Z) do if z.frac ~= "" or z.rep ~= "" then whole = false end end
  local function title(k, up)
    local s, l = T.placeshort(C.lang, k), pick(long, C.lang)[k] or ""
    if k == 0 and whole then
      if names then return de and (up and "Nachfolger" or "Vorgänger") or (up and "successor" or "predecessor") end
      return de and (up and "N" or "V") or (up and "succ." or "pred.")
    end
    if de then
      if names then return "Nachbar-\\\\" .. l:gsub("%-|", ""):gsub("|", ""):lower() end
      return "N" .. s
    end
    local v = T.math(N.tex(power(k), C.fmt))
    return (up and "next" or "previous") .. (names and "\\\\" or " ") .. v
  end
  local cols = {}
  for i = #P, 1, -1 do cols[#cols + 1] = { k = P[i], t = title(P[i], false) } end
  cols[#cols + 1] = { z = true, t = de and "Zahl" or "number" }
  for i = 1, #P do cols[#cols + 1] = { k = P[i], up = true, t = title(P[i], true) } end
  for _, c in ipairs(cols) do c.w = 0.9 for p in (c.t:gsub("\\\\", "|")):gmatch("[^|]+") do c.w = max(c.w, T.width(p) * 0.95 + 0.3) end end
  for i, z in ipairs(Z) do
    z.low, z.high = {}, {}
    for _, k in ipairs(P) do z.low[k], z.high[k] = N.neighbours(z, k) end
    for _, c in ipairs(cols) do
      local v = c.z and z or (c.up and z.high or z.low)[c.k]
      c[i] = T.math(N.tex(v, C.fmt))
      c.w = max(c.w, T.width(c[i]) + 0.35)
    end
  end
  local h, hh = max(0.6, R.num(m["row height"], 0)), names and 0.95 or 0.6
  if m.head == "none" then hh = 0 end
  local x = 0
  for _, c in ipairs(cols) do c.x1 = x; x = x + c.w; c.x2 = x end
  local low = -h * #Z
  if hh > 0 then o:rect("arith head", 0, 0, x, hh) end
  local G = m.gaps and T.pickgaps(m.gaps, m.seed, #Z * (#cols - 1)) or {}
  local n = 0
  for i = 1, #Z - 1 do o:line("arith table", { 0, -h * i }, { x, -h * i }) end
  for j, c in ipairs(cols) do
    if j > 1 then o:line(c.z and "arith table frame" or cols[j - 1].z and "arith table frame" or "arith table", { c.x1, hh }, { c.x1, low }) end
    if hh > 0 then o:node("arith head label", { (c.x1 + c.x2) / 2, hh / 2 }, c.t) end
  end
  if hh > 0 then o:line("arith table frame", { 0, 0 }, { x, 0 }) end
  o:rect("arith table frame", 0, low, x, hh)
  for i in ipairs(Z) do
    o:stage(i + 1)
    for _, c in ipairs(cols) do
      local hide = false
      if not c.z then n = n + 1; hide = K.bool(m.blank, false) or G[n] end
      if not hide or C.sol then
        o:node(c.z and "inner sep=1pt, font=\\bfseries\\boldmath" or "inner sep=1pt" .. (hide and ", arith solution" or ""),
          { (c.x1 + c.x2) / 2, -h * (i - 0.5) }, c[i])
      end
    end
  end
end
end
