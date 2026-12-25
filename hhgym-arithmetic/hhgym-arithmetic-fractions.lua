-- hhgym-arithmetic-fractions.lua -- Brueche darstellen, vergleichen, erweitern und kuerzen
-- Rechnen mit Bruechen: hhgym-arithmetic-fractions-calc.lua
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
local K, D, N, Q, R, warn = T.K, T.D, T.N, T.Q, T.R, T.warn
local max, min, floor, ceil, pi = math.max, math.min, math.floor, math.ceil, math.pi
local trim, fmt = K.trim, K.fmt
local function m(s) return "$" .. s .. "$" end
local function gcd(a, b) while b ~= 0 do a, b = b, a % b end return a end

------------------------------------------------------------------------
-- Bruch lesen und schreiben (ungekuerzt)
------------------------------------------------------------------------
local F = {}
T.fractions = F
function F.read(s)
  local z = T.number(s)
  if z.neg then warn("Bruch " .. tostring(s) .. ": gezeichnet wird der Betrag") end
  local n, d
  if z.kind == "percent" and not z.q.x then
    local p = z.q * 100
    n, d = math.abs(p.n), 100 * p.d
  elseif z.kind == "decimal" and z.rep == "" and #z.frac <= 6 then
    n, d = math.tointeger(tonumber(z.int .. z.frac)), math.tointeger(10 ^ #z.frac)
  elseif z.raw then n, d = z.raw[1], z.raw[2]
  elseif z.q and not z.q.x then n, d = math.abs(z.q.n), z.q.d end
  if not n then warn("Bruch '" .. tostring(s) .. "' ist zu gross") n, d = 1, 2 end
  return { n = n, d = d, kind = z.kind, z = z }
end
function F.tex(n, d, mixed)
  if mixed and n >= d then
    return n // d .. (n % d > 0 and "\\dfrac{" .. n % d .. "}{" .. d .. "}" or "")
  end
  return "\\dfrac{" .. n .. "}{" .. d .. "}"
end
function F.width(n, d) return 0.2 * max(#tostring(n), #tostring(d)) + 0.1 end
local function reduced(n, d) local g = gcd(n, d) return n // g, d // g end
F.gcd = gcd

------------------------------------------------------------------------
-- Ein Ganzes zeichnen. s = {kind=, size=, height=, cols=, rows=, sub=, order=}, n = Zahl der Teile,
-- fill(i) = Stil des Teils i oder nil. Ecke oben links (x, y); liefert Breite und Hoehe
------------------------------------------------------------------------
local kinds = D.set("circle;rectangle;bar;polygon;set")
function F.size(s, n)
  local k = s.kind
  if k == "bar" then return s.size, s.height end
  if k == "rectangle" then return s.size, s.height end
  if k == "set" then return s.cols * s.pitch, s.rows * s.pitch end
  return s.size, s.size
end
-- Standardzerlegung eines Rechtecks: moeglichst quadratisch
local function arrange(n)
  local r = 1
  for i = 1, floor(math.sqrt(n)) do if n % i == 0 then r = i end end
  return n // r, r
end
function F.shape(mm, n, default, refine)
  local s = { kind = type(mm.shape) == "string" and mm.shape or default or "circle" }
  if not kinds[s.kind] then warn("shape: '" .. s.kind .. "' gibt es nicht (circle, rectangle, bar, polygon, set)") s.kind = "circle" end
  if s.kind == "polygon" and n < 3 then warn("shape=polygon: erst ab drei Teilen, gezeichnet wird ein Kreis") s.kind = "circle" end
  s.size = R.num(mm.size, s.kind == "bar" and 5 or 2)
  s.height = R.num(mm.height, s.kind == "bar" and 0.6 or s.size * (s.kind == "rectangle" and 0.75 or 1))
  s.sub = refine or 1
  if s.kind == "rectangle" then
    if refine then s.cols, s.rows, s.order = n, refine, "columns"
    else
      s.cols, s.rows = arrange(n)
      if type(mm.grid_) == "string" then
        local c, r = mm.grid_:match("^%s*(%d+)%s*[x*]%s*(%d+)%s*$")
        c, r = math.tointeger(tonumber(c)), math.tointeger(tonumber(r))
        if c and r and c * r == n then s.cols, s.rows = c, r
        else warn("parts=" .. mm.grid_ .. ": erwartet wird Spalten x Zeilen mit dem Produkt " .. n) end
      end
      s.order = "rows"
    end
  end
  s.start = R.num(mm.start, 90)
  return s
end
-- Farbe eines Teils; bei blank keine oder die der Loesung
local function paint(C, blank, style)
  if not blank then return style end
  return C.sol and "arith fraction part solution" or nil
end
local function pt(x, y) return "(" .. fmt(x) .. "," .. fmt(y) .. ")" end
function F.draw(C, s, n, x, y, fill, more)
  local o, k = C.o, s.sub
  more = more or {}
  local w, h = F.size(s, n)
  local N1 = n * k
  local function label(px, py, i)
    if more.label then o:node("arith fraction label", { px, py }, more.label(i)) end
  end
  if s.kind == "circle" then
    local r = s.size / 2
    local cx, cy = x + r, y - r
    for i = 1, N1 do
      local st = fill(i)
      local a, b = s.start - 360 * (i - 1) / N1, s.start - 360 * i / N1
      if st then
        if N1 == 1 then o:emit(("\\path[%s] %s circle[radius=%s];"):format(st, pt(cx, cy), fmt(r)))
        else o:emit(("\\path[%s] %s -- ++(%s:%s) arc[start angle=%s, end angle=%s, radius=%s] -- cycle;"):format(st, pt(cx, cy), fmt(a), fmt(r), fmt(a), fmt(b), fmt(r))) end
      end
    end
    for i = 1, N1 do
      if N1 > 1 then
        local a = (s.start - 360 * (i - 1) / N1) * pi / 180
        local main = (i - 1) % k == 0
        if not main or n > 1 then
          o:line(main and "arith fraction line" or "arith fraction subline", { cx, cy }, { cx + r * math.cos(a), cy + r * math.sin(a) })
        end
      end
      local a = (s.start - 360 * (i - 0.5) / N1) * pi / 180
      local q = N1 == 1 and 0 or N1 == 2 and 0.5 or 0.64
      label(cx + q * r * math.cos(a), cy + q * r * math.sin(a), i)
    end
    o:emit(("\\path[arith fraction outline] %s circle[radius=%s];"):format(pt(cx, cy), fmt(r)))
  elseif s.kind == "polygon" then
    local r = s.size / 2
    local cx, cy = x + r, y - r
    local a0 = 270 - 180 / n                      -- eine Seite unten
    local function corner(i) local a = (a0 - 360 * i / n) * pi / 180 return { cx + r * math.cos(a), cy + r * math.sin(a) } end
    local up = floor(n / 2)                       -- oben anfangen
    local P = {}
    for i = 1, n do
      local p, q = corner(i - 1 + up), corner(i + up)
      P[i] = p
      for j = 1, k do
        local function on(t) return { p[1] + (q[1] - p[1]) * t, p[2] + (q[2] - p[2]) * t } end
        local u, v = on((j - 1) / k), on(j / k)
        local st = fill((i - 1) * k + j)
        if st then o:poly(st, { { cx, cy }, u, v }, true) end
        label((cx + u[1] + v[1]) / 3, (cy + u[2] + v[2]) / 3, (i - 1) * k + j)
      end
    end
    for i = 1, n do
      local p, q = corner(i - 1 + up), corner(i + up)
      for j = 0, k - 1 do
        o:line(j == 0 and "arith fraction line" or "arith fraction subline", { cx, cy }, { p[1] + (q[1] - p[1]) * j / k, p[2] + (q[2] - p[2]) * j / k })
      end
    end
    o:poly("arith fraction outline", P, true)
  elseif s.kind == "set" then
    local r = s.pitch * 0.36
    for i = 1, s.count do
      local c, row = (i - 1) % s.cols, (i - 1) // s.cols
      local px, py = x + (c + 0.5) * s.pitch, y - (row + 0.5) * s.pitch
      local st = fill(floor((i - 1) / (s.count / n)) + 1)
      local style = "arith fraction object" .. (st and ", " .. st or "")
      if s.object == "square" then o:rect(style, px - r, py - r, px + r, py + r)
      elseif s.object == "triangle" then o:poly(style, { { px - r, py - r }, { px + r, py - r }, { px, py + r } }, true)
      else o:emit(("\\path[%s] %s circle[radius=%s];"):format(style, pt(px, py), fmt(r))) end
    end
    local g = s.count // n
    if s.rings then
      for i = 1, n do
        local a, b = (i - 1) * g, i * g - 1
        for row = a // s.cols, b // s.cols do
          local c1 = row == a // s.cols and a % s.cols or 0
          local c2 = row == b // s.cols and b % s.cols or s.cols - 1
          o:rect("arith fraction group", x + c1 * s.pitch + 0.03, y - (row + 1) * s.pitch + 0.03, x + (c2 + 1) * s.pitch - 0.03, y - row * s.pitch - 0.03)
        end
      end
    end
    o:track(x, y) o:track(x + w, y - h)
  else
    local cols, rows = s.cols or N1, s.rows or 1
    local cw, ch = w / cols, h / rows
    for i = 1, cols * rows do
      local c, row
      if s.order == "columns" then c, row = (i - 1) // rows, (i - 1) % rows else c, row = (i - 1) % cols, (i - 1) // cols end
      local st = fill(i)
      if st then o:rect(st, x + c * cw, y - (row + 1) * ch, x + (c + 1) * cw, y - row * ch) end
      label(x + (c + 0.5) * cw, y - (row + 0.5) * ch, i)
    end
    for c = 1, cols - 1 do
      o:line((s.kind == "rectangle" or c % k == 0) and "arith fraction line" or "arith fraction subline", { x + c * cw, y }, { x + c * cw, y - h })
    end
    for row = 1, rows - 1 do
      o:line(s.order == "columns" and "arith fraction subline" or "arith fraction line", { x, y - row * ch }, { x + w, y - row * ch })
    end
    o:rect("arith fraction outline", x, y - h, x + w, y)
  end
  o:track(x, y) o:track(x + w, y - h)
  return w, h
end
-- mehrere Ganze fuer unechte Brueche; f = {n=, d=}
function F.wholes(C, s, f, x, y, style, more)
  local w, h = F.size(s, f.d)
  local k = s.sub
  local count = max(1, ceil(f.n / f.d))
  if count > 20 then warn("Der Bruch hat mehr als 20 Ganze, gezeichnet werden 20") count = 20 end
  local per = s.kind == "bar" and 1 or 5
  local gap = 0.25
  local pick = more and more.pick
  for j = 0, count - 1 do
    local c, r = j % per, j // per
    F.draw(C, s, f.d, x + c * (w + gap), y - r * (h + gap), function(i)
      if pick and j == 0 then return pick[(i - 1) // k + 1] and style end
      return (j * f.d * k + i) <= f.n * k and style or nil end, more)
  end
  local rows, cols = ceil(count / per), min(count, per)
  return cols * (w + gap) - gap, rows * (h + gap) - gap
end

-- Menge: Zahl der Gegenstaende und Anordnung
local function setup(s, f, mm)
  if s.kind ~= "set" then return end
  local c = floor(R.num(mm.total, f.d))
  if c < 1 or c % f.d ~= 0 then
    local e = max(1, ceil(c / f.d)) * f.d
    warn("total=" .. c .. " laesst sich nicht in " .. f.d .. " gleiche Teile teilen, gezeichnet werden " .. e)
    c = e
  end
  local g = c // f.d
  s.count = c
  s.cols = floor(R.num(mm.columns, g > 1 and g * max(1, floor(8 / g)) or min(c, 6)))
  if s.cols < 1 then s.cols = 1 end
  s.cols = min(s.cols, c)
  s.rows = ceil(c / s.cols)
  s.pitch = R.num(mm.size, 0.5)
  s.object = mm.object
  s.rings = K.bool(mm.groups, c > f.d)
end
-- Text mittig unter das Bild
local function under(C, x, y, s, w)
  C.o:node("arith fraction text, anchor=north", { x, y - 0.12 }, s)
  C.o:track(x - w / 2, y - 1) C.o:track(x + w / 2, y - 1)
end

local shapeopts = "shape;size;height;parts;start;total;columns;object;groups"
T.known.arithFraction = shapeopts .. ";labels;pick;seed;blank;statement;gap;format"
T.cmd.arithFraction = function(_, mm, C, a)
  local f = F.read(a[1])
  if f.d > 200 then warn("arithFraction: hoechstens 200 Teile") f.n, f.d = reduced(f.n, f.d) if f.d > 200 then f = { n = 1, d = 2 } end end
  mm.grid_ = mm.parts
  local s = F.shape(mm, f.d)
  setup(s, f, mm)
  local pick
  if mm.pick == "random" or tonumber(mm.pick) == nil and mm.pick == true then
    pick = T.pickgaps(tostring(min(f.n, f.d)), mm.seed, f.d)
  elseif mm.pick then
    pick = {}
    local c = 0
    for _, i in ipairs(R.list(mm.pick)) do pick[floor(i + 0.5)] = true; c = c + 1 end
    if c ~= f.n then warn("pick: " .. c .. " Teile gewaehlt, der Bruch hat den Zaehler " .. f.n) end
  end
  if pick and f.n > f.d then warn("pick: nur fuer Brueche bis zu einem Ganzen") pick = nil end
  local blank = K.bool(mm.blank, false)
  local more = { pick = pick }
  if K.bool(mm.labels, false) and s.kind ~= "set" then more.label = function() return "$\\frac{1}{" .. f.d .. "}$" end end
  local style = paint(C, blank, "arith fraction part")
  local w, h = F.wholes(C, s, f, 0, 0, style, more)
  if K.bool(mm.statement, false) then
    C.o:stage(2)
    local mixed = mm.format == "mixed" or mm.format == nil and f.kind == "mixed"
    local t
    if mm.format == "decimal" or mm.format == "percent" then t = N.tex(N.fromq(Q.new(f.n, f.d)), { lang = C.lang, group = C.fmt.group, format = mm.format })
    else
      t = F.tex(f.n, f.d, mixed)
      if mm.format == "both" and f.n >= f.d then t = t .. "=" .. F.tex(f.n, f.d, true) end
    end
    if s.kind == "set" and s.count > f.d then
      local r = s.count // f.d * f.n
      t = t .. (C.lang == "de" and "\\text{ von }" or "\\text{ of }") .. s.count .. "=" .. (K.bool(mm.gap, false) and "\\text{\\arithgap{" .. m(r) .. "}}" or r)
      under(C, w / 2, -h, m(t), 2.4)
    else under(C, w / 2, -h, K.bool(mm.gap, false) and "\\arithgap{" .. m(t) .. "}" or m(t), 1) end
  end
end

------------------------------------------------------------------------
-- Bruchstreifen-Tafel
------------------------------------------------------------------------
T.known.arithFractionWall = "width;row height;labels;mark;blank;gaps;seed;colors"
T.cmd.arithFractionWall = function(_, mm, C, a)
  local o = C.o
  local L = {}
  for _, x in ipairs(R.list(trim(a[1]) ~= "" and a[1]:gsub("(%d+)%s*:%s*(%d+)$", "%1:%2:1") or "1:8:1")) do
    x = floor(x + 0.5)
    if x < 1 or x > 60 then warn("arithFractionWall: Nenner von 1 bis 60") else L[#L + 1] = x end
  end
  local w, h = R.num(mm.width, 10), R.num(mm["row height"], 0.7)
  local mark = mm.mark and F.read(mm.mark)
  if mark and mark.n > mark.d then warn("mark: hoechstens ein Ganzes") mark = nil end
  local blank = K.bool(mm.blank, false)
  local total = 0
  for _, d in ipairs(L) do total = total + d end
  local G = mm.gaps and T.pickgaps(mm.gaps, mm.seed, total) or {}
  local colors = K.bool(mm.colors, true)
  local labels = K.bool(mm.labels, true)
  local c = 0
  for r, d in ipairs(L) do
    o:stage(r)
    local y = -(r - 1) * h
    for i = 1, d do
      c = c + 1
      local x1, x2 = (i - 1) * w / d, i * w / d
      local inside = mark and mark.n % 1 == 0 and mark.n * d % mark.d == 0 and i <= mark.n * d // mark.d
      local st = mark and (inside and "arith fraction part" or "arith fraction empty") or colors and "arith wall " .. (r - 1) % 6 + 1 or "arith fraction empty"
      o:rect("arith fraction line, " .. st, x1, y - h, x2, y)
      local hide = blank or G[c]
      local t = d == 1 and "$1$" or "$\\frac{1}{" .. d .. "}$"
      if labels and (not hide or C.sol) and w / d > 0.3 then o:node("arith fraction label" .. (hide and ", arith solution" or ""), { (x1 + x2) / 2, y - h / 2 }, t) end
    end
    o:rect("arith fraction outline", 0, y - h, w, y)
  end
  if mark then
    o:stage(#L + 1)
    local x = mark.n / mark.d * w
    o:line("arith fraction guide", { x, 0.15 }, { x, -#L * h - 0.1 })
    o:node("arith fraction label, anchor=south", { x, 0.17 }, "$\\frac{" .. mark.n .. "}{" .. mark.d .. "}$")
    o:track(x, 0.75)
  end
end

------------------------------------------------------------------------
-- Zwei Brueche vergleichen
------------------------------------------------------------------------
T.known.arithFractionCompare = (shapeopts:gsub("parts;", "")) .. ";common;blank;gap;statement"
T.cmd.arithFractionCompare = function(_, mm, C, a)
  local o = C.o
  local f, g = F.read(a[1]), F.read(a[2])
  local l = f.d // gcd(f.d, g.d) * g.d
  local common = K.bool(mm.common, false)
  if f.d > 100 or g.d > 100 or common and l > 200 then
    warn("arithFractionCompare: zu viele Teile") f, g, l = { n = 1, d = 2 }, { n = 1, d = 3 }, 6
  end
  local cmp = f.n * g.d - g.n * f.d
  local sign = cmp < 0 and "<" or cmp > 0 and ">" or "="
  local s1, s2 = F.shape(mm, f.d, "bar", common and l // f.d or nil), F.shape(mm, g.d, "bar", common and l // g.d or nil)
  if s1.kind ~= s2.kind then s1.kind, s2.kind = "circle", "circle" end
  if common and s1.kind == "rectangle" then      -- gemeinsames Raster: Spalten und Zeilen
    s1.cols, s1.rows, s1.order = f.d, l // f.d, "columns"
    s2.cols, s2.rows, s2.order = l // g.d, g.d, "rows"
  end
  if s1.kind == "set" then setup(s1, { d = f.d, n = f.n }, mm) setup(s2, { d = g.d, n = g.n }, mm) end
  local blank = K.bool(mm.blank, false)
  local function style(k) return paint(C, blank, k == 1 and "arith fraction part" or "arith fraction part 2") end
  local gap = K.bool(mm.gap, false)
  local rel = gap and "\\mathrel{\\text{\\arithgap{$" .. sign .. "$}}}" or sign
  local t1, t2 = F.tex(f.n, f.d, f.kind == "mixed"), F.tex(g.n, g.d, g.kind == "mixed")
  local bottom, mid
  o:stage(1)
  if s1.kind == "bar" then
    local x = 1.1
    local w1, h1 = F.wholes(C, s1, f, x, 0, style(1))
    local y2 = -h1 - 0.35
    local w2, h2 = F.wholes(C, s2, g, x, y2, style(2))
    o:node("arith fraction text, anchor=east", { x - 0.15, -h1 / 2 }, m(t1))
    o:node("arith fraction text, anchor=east", { x - 0.15, y2 - h2 / 2 }, m(t2))
    o:track(0, 0.15) o:track(0, y2 - h2 - 0.15)
    if f.n <= f.d and g.n <= g.d and not blank then
      for k, e in ipairs { { f, -h1 }, { g, y2 } } do
        local xx = x + e[1].n / e[1].d * w1
        o:line("arith fraction guide", { xx, k == 1 and 0.1 or y2 + 0.35 }, { xx, k == 1 and y2 or y2 - h2 - 0.1 })
      end
    end
    bottom, mid = y2 - h2, x + w1 / 2
  else
    local w1, h1 = F.wholes(C, s1, f, 0, 0, style(1))
    local x = w1 + (gap and 1.4 or 1)
    local w2, h2 = F.wholes(C, s2, g, x, 0, style(2))
    under(C, w1 / 2, -h1, m(t1), 1) under(C, x + w2 / 2, -h2, m(t2), 1)
    o:stage(2)
    o:node("arith fraction relation", { w1 + (gap and 0.7 or 0.5), -min(h1, h2) / 2 }, m(rel))
    bottom, mid = -max(h1, h2) - 1, (x + w2) / 2
  end
  if K.bool(mm.statement, s1.kind == "bar" and gap) then
    o:stage(3)
    local e = ""
    if common then
      local a1, a2 = F.tex(f.n * (l // f.d), l), F.tex(g.n * (l // g.d), l)
      e = (f.d ~= l and t1 .. "=" or "") .. a1 .. rel .. a2 .. (g.d ~= l and "=" .. t2 or "")
    else e = t1 .. rel .. t2 end
    under(C, mid, bottom, m(e), common and 3.4 or 1.8)
  end
end

------------------------------------------------------------------------
-- Erweitern und Kuerzen
------------------------------------------------------------------------
local function whole(s, what)
  local k = math.tointeger(tonumber(s))
  if not k or k < 1 then warn(what .. ": '" .. tostring(s) .. "' ist keine natuerliche Zahl") return nil end
  return k
end
local function reducer(f, v)
  local g = gcd(f.n, f.d)
  if v == nil or v == true then return g end
  local k = whole(v, "by")
  if k and f.n % k == 0 and f.d % k == 0 then return k end
  warn("by=" .. tostring(v) .. ": " .. f.n .. "/" .. f.d .. " laesst sich damit nicht kuerzen")
  return g
end
local function change(C, mm, f, k, extend)
  local o = C.o
  -- grob: n/d, fein: jedes Teil in k Stuecke
  local n, d = f.n, f.d
  if not extend then n, d = n // k, d // k end
  if d * k > 200 then warn("Erweitern und Kuerzen im Bild: hoechstens 200 Teile") n, d, k = 2, 3, 2 end
  local coarse, fine = F.shape(mm, d, "rectangle"), F.shape(mm, d, "rectangle", k)
  if coarse.kind == "set" then warn("shape=set gibt es hier nicht") mm.shape = "rectangle" coarse, fine = F.shape(mm, d), F.shape(mm, d, nil, k) end
  if coarse.kind == "rectangle" then coarse.cols, coarse.rows, coarse.order = d, 1, "columns" end
  local blank = K.bool(mm.blank, false)
  local st = "arith fraction part"
  local st2 = paint(C, blank, st)
  local first, second = extend and coarse or fine, extend and fine or coarse
  local w1, h1 = F.wholes(C, first, { n = n, d = d }, 0, 0, st)
  local t1, t2 = extend and { n, d } or { n * k, d * k }, extend and { n * k, d * k } or { n, d }
  local labels = mm.labels == nil or K.bool(mm.labels, true)
  if labels then under(C, w1 / 2, -h1, m(F.tex(t1[1], t1[2])), 1) end
  o:stage(2)
  local bar = first.kind == "bar"
  local word = C.lang == "de" and (extend and "erweitern mit " or "kürzen durch ") or (extend and "extend by " or "reduce by ")
  local tw = T.width(word .. k) + 0.35
  local x, y
  if bar then
    if labels then o.L[#o.L] = nil end
    x, y = 0, -h1 - 0.95
    if labels then o:node("arith fraction text, anchor=west", { w1 + 0.15, -h1 / 2 }, m(F.tex(t1[1], t1[2]))) o:track(w1 + 0.8, 0.15) end
    o:line("arith exchange", { w1 / 2, -h1 - 0.12 }, { w1 / 2, y + 0.12 })
    o:node("arith fraction note, anchor=west", { w1 / 2 + 0.1, -h1 - 0.475 }, word .. m(k))
  else
    x, y = w1 + tw + 0.4, 0
    o:line("arith exchange", { w1 + 0.2, -h1 / 2 }, { x - 0.2, -h1 / 2 })
    o:node("arith fraction note, anchor=south", { (w1 + x) / 2, -h1 / 2 + 0.05 }, word .. m(k))
  end
  local w2, h2 = F.wholes(C, second, { n = n, d = d }, x, y, st2)
  local r = F.tex(t2[1], t2[2])
  local rr = blank and "\\arithgap{" .. m(r) .. "}" or m(r)
  if labels then
    if bar then o:node("arith fraction text, anchor=west", { x + w2 + 0.15, y - h2 / 2 }, rr) o:track(x + w2 + 0.8, y - h2 - 0.15)
    else under(C, x + w2 / 2, y - h2, rr, 1) end
  end
  if K.bool(mm.statement, false) then
    o:stage(3)
    local op = extend and "\\cdot " or C.lang == "de" and "\\mathbin{:}" or "\\div "
    local e = "\\dfrac{" .. t1[1] .. op .. k .. "}{" .. t1[2] .. op .. k .. "}"
    under(C, (x + w2) / 2, y - max(h1, h2) - (labels and not bar and 1 or 0), m(F.tex(t1[1], t1[2]) .. "={}") .. (blank and "\\arithgap{" .. m(e) .. "}" or m(e)) .. m("{}={}") .. rr, 3)
  end
end
local extopts = "shape;size;height;start;labels;blank;statement"
T.known.arithFractionExtend = extopts
T.cmd.arithFractionExtend = function(_, mm, C, a)
  change(C, mm, F.read(a[1]), whole(a[2], "arithFractionExtend") or 2, true)
end
T.known.arithFractionReduce = extopts .. ";by"
T.cmd.arithFractionReduce = function(_, mm, C, a)
  local f = F.read(a[1])
  local k = reducer(f, mm.by)
  if k == 1 then warn(f.n .. "/" .. f.d .. " ist schon vollstaendig gekuerzt") end
  change(C, mm, f, k, false)
end
local function frac(n, d) return "\\frac{" .. n .. "}{" .. d .. "}" end
T.textknown.arithExtend = D.set("equation;steps;gap")
T.texts.arithExtend = function(a, mm, _, lang)
  local f, k = F.read(a[1]), whole(a[2], "arithExtend") or 2
  local s = "\\ensuremath{" .. frac(f.n * k, f.d * k) .. "}"
  local l = frac(f.n, f.d)
  if K.bool(mm.steps, false) then l = l .. "=" .. frac(f.n .. "\\cdot " .. k, f.d .. "\\cdot " .. k) end
  return T.result(mm, s, l)
end
T.textknown.arithReduce = D.set("equation;steps;gap;by")
T.texts.arithReduce = function(a, mm, _, lang)
  local f = F.read(a[1])
  local k = reducer(f, mm.by)
  local n, d = f.n // k, f.d // k
  local s = "\\ensuremath{" .. (d == 1 and tostring(n) or frac(n, d)) .. "}"
  local op = lang == "de" and "\\mathbin{:}" or "\\div "
  local l = frac(f.n, f.d)
  if K.bool(mm.steps, false) and k > 1 then l = l .. "=" .. frac(f.n .. op .. k, f.d .. op .. k) end
  return T.result(mm, s, l)
end

------------------------------------------------------------------------
-- Hunderterfeld
------------------------------------------------------------------------
local function forms(f, C)
  local z = N.fromq(Q.new(f.n, f.d))
  local o = { lang = C.lang, group = C.fmt.group }
  local h = f.d ~= 0 and 100 % f.d == 0 and F.tex(f.n * (100 // f.d), 100) or nil
  if not h and f.d % 100 == 0 and f.n % (f.d // 100) == 0 then h = F.tex(f.n // (f.d // 100), 100) end
  if not h then local n, d = reduced(f.n, f.d) if 100 % d == 0 then h = F.tex(n * (100 // d), 100) end end
  local n, d = reduced(f.n, f.d)
  o.format = "percent"
  local p = N.tex(z, o)
  o.format = "decimal"
  return { fraction = d == 1 and tostring(n) or F.tex(n, d), hundredths = h, decimal = N.tex(z, o), percent = p }
end
T.known.arithHundredField = "size;direction;blank;statement;gap"
T.cmd.arithHundredField = function(_, mm, C, a)
  local o = C.o
  local f = F.read(a[1])
  local p = 100 * f.n / f.d
  local count = max(1, ceil(p / 100 - 1e-9))
  if count > 6 then warn("arithHundredField: hoechstens 600 Prozent") count = 6 end
  local S = R.num(mm.size, 3)
  local s = S / 10
  local cols = mm.direction == "columns"
  local blank = K.bool(mm.blank, false)
  local style = blank and "arith fraction part solution" or "arith fraction part"
  for j = 0, count - 1 do
    local x0 = j * (S + 0.3)
    local r = min(100, p - 100 * j)
    if not blank or C.sol then
      for i = 0, ceil(r - 1e-9) - 1 do
        local c, row = i % 10, i // 10
        if cols then c, row = row, c end
        local e = min(1, r - i)
        if cols then o:rect(style, x0 + c * s, -row * s - e * s, x0 + (c + 1) * s, -row * s)
        else o:rect(style, x0 + c * s, -(row + 1) * s, x0 + (c + e) * s, -row * s) end
      end
    end
    for i = 1, 9 do
      local st = i == 5 and "arith fraction line" or "arith fraction subline"
      o:line(st, { x0 + i * s, 0 }, { x0 + i * s, -S }) o:line(st, { x0, -i * s }, { x0 + S, -i * s })
    end
    o:rect("arith fraction outline", x0, -S, x0 + S, 0)
  end
  if K.bool(mm.statement, false) then
    o:stage(2)
    local t = forms(f, C)
    local L = {}
    for _, k in ipairs { "hundredths", "decimal", "percent" } do if t[k] then L[#L + 1] = t[k] end end
    local g = K.bool(mm.gap, false)
    local u = {}
    for i, x in ipairs(L) do u[i] = g and "\\text{\\arithgap{" .. m(x) .. "}}" or x end
    under(C, (count * (S + 0.3) - 0.3) / 2, -S, m(table.concat(u, "=")), g and 4 or 2.8)
  end
end

------------------------------------------------------------------------
-- Tabelle: Bruch, Dezimalzahl, Prozent
------------------------------------------------------------------------
T.known.arithFractionForms = "columns;given;blank;seed;column width;row height"
T.cmd.arithFractionForms = function(_, mm, C, a)
  local o = C.o
  local L = {}
  for _, s in ipairs(N.split(a[1])) do L[#L + 1] = F.read(s) end
  if #L == 0 then return end
  local names = C.lang == "de" and { fraction = "Bruch", hundredths = "Hundertstel", decimal = "Dezimalzahl", percent = "Prozent", picture = "Bild" }
    or { fraction = "fraction", hundredths = "hundredths", decimal = "decimal", percent = "percent", picture = "picture" }
  local cols = {}
  for _, x in ipairs(K.splittop(type(mm.columns) == "string" and mm.columns or "fraction,decimal,percent")) do
    x = trim(x)
    if names[x] then cols[#cols + 1] = x else warn("columns: '" .. x .. "' gibt es nicht (fraction, hundredths, decimal, percent, picture)") end
  end
  local blank = K.bool(mm.blank, false)
  local real = {}
  for i, c in ipairs(cols) do if c ~= "picture" and c ~= "hundredths" then real[#real + 1] = i end end
  local rng = require("hhgym-base-num").rng(floor(R.num(mm.seed, 1)))
  local W, X = {}, { 0 }
  local V = {}
  for i, f in ipairs(L) do V[i] = forms(f, C) end
  for i, c in ipairs(cols) do
    local w = T.width(names[c]) + 0.35
    for _, v in ipairs(V) do if c == "decimal" or c == "percent" then w = max(w, T.width(v[c]) + 0.4) end end
    if c == "picture" then w = max(w, 1.4) end
    W[i] = R.num(mm["column width"], max(1.4, w))
    X[i + 1] = X[i] + W[i]
  end
  local h = R.num(mm["row height"], 1)
  local xr, yb = X[#X], -0.55 - #L * h
  o:rect("arith head", 0, -0.55, xr, 0)
  for i, c in ipairs(cols) do o:node("arith head label", { (X[i] + X[i + 1]) / 2, -0.275 }, names[c]) end
  for r, f in ipairs(L) do
    o:stage(r + 1)
    local y = -0.55 - (r - 0.5) * h
    local show
    if blank then
      local g = mm.given
      if type(g) == "string" and g ~= "random" then
        for i, c in ipairs(cols) do if c == g then show = i end end
        if not show then warn("given: '" .. g .. "' ist keine Spalte") end
      end
      show = show or real[floor(rng.uniform() * #real) + 1]
    end
    for i, c in ipairs(cols) do
      local x = (X[i] + X[i + 1]) / 2
      local hide = blank and i ~= show
      if not hide or C.sol then
        if c == "picture" then
          local s = { kind = "circle", size = h * 0.8, sub = 1, start = 90 }
          local n, d = reduced(f.n, f.d)
          if n <= d and d <= 60 then
            F.draw(C, s, d, x - h * 0.4, y + h * 0.4, function(j) return j <= n and (hide and "arith fraction part solution" or "arith fraction part") or nil end)
          end
        elseif V[r][c] then
          o:node("arith digit" .. (hide and ", arith solution" or ""), { x, y }, m(V[r][c]))
        else o:node("arith digit", { x, y }, "--") end
      else o:track(x, y) end
    end
  end
  o:stage(1)
  for i = 2, #cols do o:line("arith table", { X[i], 0 }, { X[i], yb }) end
  for r = 1, #L - 1 do o:line("arith table", { 0, -0.55 - r * h }, { xr, -0.55 - r * h }) end
  o:line("arith table frame", { 0, -0.55 }, { xr, -0.55 })
  o:rect("arith table frame", 0, yb, xr, 0)
end
require("hhgym-arithmetic-fractions-calc")(T)
end
