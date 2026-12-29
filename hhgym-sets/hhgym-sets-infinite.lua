-- hhgym-sets-infinite.lua -- Bibliothek infinite: Hilberts Hotel, Abzaehlen, Cantor
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Rechnung: hhgym-sets-calc-infinite.lua
local X = {}
local K = require("hhgym-base")
local D = require("hhgym-base-draw")
local I = require("hhgym-sets-calc-infinite")
local warn = K.warner("hhgym-sets")
local R = D.reader("hhgym-sets")
local floor, max, min, huge = math.floor, math.max, math.min, math.huge
local out
local cmd = {}

local function int(v, default) return max(0, floor(R.num(v, default) + 0.5)) end
local function read(q, known)
  local o, rest = D.split(q.opts, D.set(known .. ";solution;blank;spacing"))
  o.lg = q.args[#q.args]
  o.empty = K.bool(o.blank, false) or K.bool(o.solution, false) and not q.solutions
  return o, rest
end
-- Formeln im Text unter dem Bild: feste Abstaende trotz Flattersatz
local function rigid(s) return (s:gsub("%$(.-)%$", "${%1}$")) end
local function math_(s) return "$" .. s .. "$" end
local function tex(e, frac)          -- Element als Formel
  if e.a then return "(" .. e.a .. "," .. e.b .. ")" end
  if e.q == 1 then return tostring(e.p) end
  return (e.p < 0 and "-" or "") .. (frac or "\\tfrac") .. "{" .. math.abs(e.p) .. "}{" .. e.q .. "}"
end
local setname = { N = "\\mathbb{N}", Z = "\\mathbb{Z}", Q = "\\mathbb{Q}", ["Q+"] = "\\mathbb{Q}^{+}", NN = "\\mathbb{N}\\times\\mathbb{N}" }
local function braces(s) return (K.stripbraces(s):gsub("%^([%w]+)", "^{%1}"):gsub("%*", "\\cdot ")) end

------------------------------------------------------------------------
-- Hilberts Hotel
------------------------------------------------------------------------
local function guest(x, y, text, k, bw)
  local st = "sets guest " .. k .. (bw and k > 1 and ",sets guest bw" or "")
  out:node("sets guest head," .. st, { x, y + 0.33 })
  out:node("sets guest," .. st, { x, y }, tostring(text))
end
-- Reihe von Zimmern, Boden bei y; Nummern oben oder unten
local function building(n, y, w, below)
  for i = 1, n do
    out:rect("sets room", (i - 1) * w, y, i * w, y + 0.85)
    out:node("sets room number," .. (below and "anchor=north" or "anchor=south"), { (i - 0.5) * w, below and y or y + 0.85 }, tostring(i))
  end
  out:node("sets dots,anchor=west", { n * w, y + 0.42 }, "$\\cdots$")
end
local function new_guests(s)
  s = K.trim(K.stripbraces(s))
  if s == "" then return { count = 0 } end
  if s == "infinite" then return { infinite = true } end
  local m = K.parse(s).map
  if m.buses == true then return { buses = huge } end
  if m.buses then local k = K.eval(m.buses) return k and k >= 1 and { buses = floor(k) } or nil end
  local k = K.eval(s)
  return k and k >= 0 and k == floor(k) and { count = floor(k) } or nil
end
local hknown = "rooms;rule;arrows;caption;buses;seats;order"
function cmd.hotel(q)
  local o, rest = read(q, hknown)
  local new = new_guests(q.args[1])
  if not new then warn("setsHotel: '" .. q.args[1] .. "' ist weder eine Anzahl noch infinite, buses oder buses=<Anzahl>") return end
  local rule = o.rule ~= true and o.rule or nil
  if new.buses and new.buses < huge and rule then warn("setsHotel: rule wirkt nicht bei buses=" .. new.buses) end
  new.order = o.order
  local h, err = I.hotel(new, rule and K.stripbraces(rule))
  if not h then warn("setsHotel: " .. err) return end
  local en = o.lg == "en"
  local w = R.num(o.spacing, 0.85)
  local n = int(o.rooms, new.buses and 12 or new.infinite and 10 or 8)
  local arrows = K.bool(o.arrows, true) and not o.empty
  local at = {}                      -- Zimmer -> {Gast, Farbe}
  out:open(rest)
  local caption = {}
  local function say(de, eng) caption[#caption + 1] = en and eng or de end
  if new.buses then
    -- jeder Gast mit seinem neuen Zimmer; Zeile 1 ist das alte Hotel
    local rows = 1 + (new.buses < huge and min(new.buses, int(o.buses, 6)) or int(o.buses, 3))
    local seats = int(o.seats, 6)
    local dy, dx = 1.15, max(w, 0.95)
    local top = 1.9 + rows * dy
    for r = 1, rows do
      local y = top - r * dy
      out:node("sets building", { 0, y + 0.1 }, r == 1 and "Hotel" or ("Bus") .. " " .. r - 1)
      for j = 1, seats do
        local x = (j - 0.5) * dx
        guest(x, y, j, (r - 1) % 7 + 1, q.bw)
        local z
        if r == 1 then z = h.old(j) else z = h.new(j, r - 1) end
        if not o.empty then out:node("sets seat target,anchor=north", { x, y - 0.24 }, 
          "$\\to " .. (z and z < 1000 and z or h.rule == "primes" and I.prime(r) .. "^{" .. j .. "}" or z) .. "$") end
      end
      out:node("sets dots,anchor=west", { seats * dx, y }, "$\\cdots$")
    end
    if rows - 1 < new.buses then out:node("sets dots", { -0.55, top - (rows + 0.75) * dy + 0.25 }, "$\\vdots$") end
    for b = 0, min(new.buses, n) do
      for j = 1, n do
        local z
        if b == 0 then z = h.old(j) else z = h.new(j, b) end
        if z and z <= n then at[z] = { j, b % 7 + 1 } end
      end
    end
    if h.rule == "primes" then
      say("Hotelgast $n$ zieht in Zimmer $2^{n}$, Sitz $n$ in Bus $k$ in Zimmer $p^{n}$ mit der $(k+1)$-ten Primzahl $p$.",
        "Hotel guest $n$ moves to room $2^{n}$, seat $n$ of bus $k$ to room $p^{n}$ with the $(k+1)$th prime $p$.")
    elseif h.rule == "pairs" then
      say("Alle Gäste werden schräg durchgezählt, kein Zimmer bleibt frei.", "All guests are counted along the diagonals, no room stays empty.")
    else
      local k = new.buses + 1
      say(("Hotelgast $n$ zieht in Zimmer $%d(n-1)+1$, Sitz $n$ in Bus $k$ in Zimmer $%d(n-1)+k+1$."):format(k, k),
        ("Hotel guest $n$ moves to room $%d(n-1)+1$, seat $n$ of bus $k$ to room $%d(n-1)+k+1$."):format(k, k))
    end
    building(n, 0, w, true)
    out:node("sets building", { 0, 0.42 }, en and "after" or "nachher")
  else
    local count = new.count or 0
    if count > n then n = count + 2 end
    local up, down = 2.3, -1.75
    building(n, up, w)
    building(n, 0, w, true)
    out:node("sets building", { count > 0 and -(count + 0.35) * w or 0, up + 0.42 }, en and "before" or "vorher")
    out:node("sets building", { 0, 0.42 }, en and "after" or "nachher")
    for i = 1, n do
      guest((i - 0.5) * w, up + 0.28, i, 1, q.bw)
      local z = h.old(i)
      if z and z <= n then
        at[z] = { i, 1 }
        if arrows then out:line("sets move", { (i - 0.5) * w, up }, { (z - 0.5) * w, 0.87 }) end
      end
    end
    for j = 1, count do          -- wartend links vor dem Hotel, der erste steht am naechsten
      local x = -(j - 0.5 + 0.25) * w
      guest(x, up + 0.28, j, 2, q.bw)
      local z = h.new(j)
      if z and z <= n then
        at[z] = { j, 2 }
        if arrows then out:line("sets move 2,sets move,draw=setsmany2", { x, up }, { (z - 0.5) * w, 0.87 }) end
      end
    end
    if new.infinite then
      for j = 1, n do
        local x = (j - 0.5) * w
        guest(x, down, j, 2, q.bw)
        local z = h.new(j)
        if z <= n then
          at[z] = { j, 2 }
          if arrows then out:line("sets move,sets move 2", { x, down + 0.48 }, { (z - 0.5) * w, -0.36 }) end
        end
      end
      out:node("sets building", { 0, down + 0.1 }, en and "new" or "neu")
      out:node("sets dots,anchor=west", { n * w, down }, "$\\cdots$")
    end
    local to = braces(h.formula)
    if new.infinite and h.formula == "2n" then
      say("Hotelgast $n$ zieht in Zimmer $2n$, der neue Gast $n$ in Zimmer $2n-1$.", "Hotel guest $n$ moves to room $2n$, new guest $n$ to room $2n-1$.")
    elseif new.infinite then
      say("Hotelgast $n$ zieht in Zimmer $" .. to .. "$, neue Gäste beziehen der Reihe nach die freien Zimmer.",
        "Hotel guest $n$ moves to room $" .. to .. "$, new guests take the free rooms in order.")
    elseif count == 0 and h.formula == "n" then
      say("Alle Zimmer sind belegt.", "All rooms are occupied.")
    else
      local z = {}
      for j = 1, count do z[j] = tostring(h.new(j)) end
      say("Hotelgast $n$ zieht in Zimmer $" .. to .. "$" .. (count == 0 and "." or count == 1 and ", der neue Gast in Zimmer $" .. z[1] .. "$." or
          ", neue Gäste in die Zimmer $" .. table.concat(z, "$, $") .. "$."),
        "Hotel guest $n$ moves to room $" .. to .. "$" .. (count == 0 and "." or count == 1 and ", the new guest to room $" .. z[1] .. "$." or
          ", new guests to rooms $" .. table.concat(z, "$, $") .. "$."))
    end
  end
  if not o.empty then
    for z, g in pairs(at) do guest((z - 0.5) * w, 0.28, g[1], g[2], q.bw) end
    if K.bool(o.caption, true) then
      local lo = new.infinite and -2.1 or -0.35
      out:node(("sets caption,text width=%.2fcm,align=center"):format(max(n * w, 6)), { n * w / 2, lo }, rigid(caption[1]))
    end
  end
  out:close()
end

------------------------------------------------------------------------
-- Abzaehlen
------------------------------------------------------------------------
local function order(o)
  local v = o.order
  if v == nil or v == true or v == "zigzag" or v == "diagonal" or v == "square" then return v ~= true and v or nil end
  warn("order=" .. v .. ": zigzag, diagonal oder square")
end
local function start(o) return o.start and int(o.start, 1) or 1 end
local show = {}
function show.grid(o, set, name)
  local rows, cols = int(o.rows, 5), int(o.columns, set == "Q" and 7 or 6)
  local w, h = R.num(o.spacing, set == "NN" and 1.6 or 1.1), 1.0
  local ord, s0 = o.ord, start(o)
  local zero = set == "Q+" and o.zero
  local function at(r, c) return { (c - 1) * w, -(r - 1) * h } end
  for r = 1, rows do for c = 1, cols do
    local t, ok = nil, true
    if set == "NN" then t = "(" .. c .. "," .. r .. ")"
    else
      local p, q
      p, q, ok = I.fraction(set, r, c)
      t = (p < 0 and "-" or "") .. "\\frac{" .. math.abs(p) .. "}{" .. q .. "}"
    end
    out:node("sets cell" .. (ok and "" or ",sets skipped"), at(r, c), math_(t))
  end end
  out:node("sets dots", at(1, cols + 0.85), "$\\cdots$")
  out:node("sets dots", at(rows + 0.85, 1), "$\\vdots$")
  out:node("sets dots", at(rows + 0.8, cols + 0.8), "$\\ddots$")
  if zero then out:node("sets cell", at(1, 0), "$0$") end
  if o.empty then return end
  -- Weg bis zur letzten vollstaendig sichtbaren Diagonale
  local r, c, n = 1, 1, zero and 1 or 0
  local m = min(rows, cols)
  local last = ord == "square" and m * m or m * (m + 1) // 2
  local stop = o.n and int(o.n, 10) or huge
  local numbers, path = K.bool(o.numbers, true), K.bool(o.path, true)
  local function arrow(p, q)
    local dx, dy = q[1] - p[1], q[2] - p[2]
    local d = math.sqrt(dx * dx + dy * dy)
    -- Paare sind breit und niedrig
    local g = min(set == "NN" and (dy == 0 and 0.5 or dx == 0 and 0.27 or 0.45) or 0.3, 0.36 * d)
    out:line("sets step", { p[1] + dx / d * g, p[2] + dy / d * g }, { q[1] - dx / d * g, q[2] - dy / d * g })
  end
  if zero then
    if numbers then out:node("sets position", { at(1, 0)[1] - 0.24, 0.36 }, tostring(s0)) end
    if path and stop > 1 then arrow(at(1, 0), at(1, 1)) end
  end
  for i = 1, last do
    if n >= stop then break end
    local ok = set == "NN" or select(3, I.fraction(set, r, c))
    if ok then
      n = n + 1
      local p = at(r, c)
      if numbers then out:node("sets position", { p[1] - (set == "NN" and 0.3 or 0.24), p[2] + 0.36 }, tostring(n + s0 - 1)) end
    end
    local r2, c2 = I.step(r, c, ord)
    -- bei diagonal springt der Weg zum naechsten Anfang, dort steht kein Pfeil
    if path and i < last and n < stop and not (ord == "diagonal" and c == 1) then arrow(at(r, c), at(r2, c2)) end
    r, c = r2, c2
  end
end
function show.table(o, set, name, src)
  local n, s0 = int(o.n, 9), start(o)
  local L = I.list(src, n, { order = o.ord, zero = o.zero, start = s0 })
  if #L < n then warn("setsEnumerate: '" .. src .. "' liefert nicht fuer jedes n eine ganze Zahl") end
  local long = 0
  for _, e in ipairs(L) do long = max(long, e.a and #tostring(e.a) + #tostring(e.b) + 2 or e.q == 1 and #tostring(e.p) or #tostring(e.p) * 0.7) end
  local w, h = R.num(o.spacing, max(0.8, 0.2 * long + 0.35)), 1.15
  out:node("sets item,left", { -0.35, 0 }, "$\\mathbb{N}$")
  out:node("sets item,left", { -0.35, -h }, math_(name))
  local g = set and set ~= "Z" and set ~= "N" and set ~= "NN" and 0.34 or 0.26
  for i, e in ipairs(L) do
    local x = (i - 1) * w
    out:node("sets cell", { x, 0 }, math_(tostring(i + s0 - 1)))
    out:line("sets pairing", { x, -0.24 }, { x, -h + g })
    if not o.empty then out:node("sets cell", { x, -h }, math_(tex(e, "\\frac"))) end
  end
  for y = 0, 1 do out:node("sets dots", { #L * w - 0.1, -y * h }, "$\\cdots$") end
end
function show.line(o, set, name, src)
  local n, s0 = int(o.n, 9), start(o)
  local L = I.list(src, n, { order = o.ord, zero = o.zero, start = s0 })
  local lo, hi = huge, -huge
  for _, e in ipairs(L) do
    if e.a then warn("setsEnumerate: show=line gibt es nur fuer Zahlen") return end
    lo, hi = min(lo, e.p / e.q), max(hi, e.p / e.q)
  end
  if #L == 0 then return end
  local u = R.num(o.spacing, min(1, 12 / max(hi - lo, 1)))
  out:line("sets number line", { (lo - 0.7) * u, 0 }, { (hi + 0.9) * u, 0 })
  for i, e in ipairs(L) do
    local x = e.p / e.q * u
    out:line("sets tick", { x, 0.08 }, { x, -0.08 })
    out:node("sets cell,anchor=north,fill=white,fill opacity=0.8,text opacity=1", { x, -0.14 }, math_(tex(e)))
    if not o.empty then
      if K.bool(o.numbers, true) then out:node("sets position,anchor=south", { x, 0.12 }, tostring(i + s0 - 1)) end
    end
    local f = L[i + 1]
    if f and not o.empty and K.bool(o.path, true) then
      local z = f.p / f.q * u
      local s = z > x and 1 or -1
      -- nach rechts oben herum, nach links unten herum
      local y0, d = s > 0 and 0.42 or -0.52, math.abs(z - x)
      local hgt = 0.25 + 0.16 * d
      out:track(x, y0 + s * hgt)
      out:emit(("\\draw[sets step] (%s,%s) .. controls +(%s,%s) and +(%s,%s) .. (%s,%s);"):format(K.fmt(x), K.fmt(y0), K.fmt(s * d * 0.25), K.fmt(s * hgt),
        K.fmt(-s * d * 0.25), K.fmt(s * hgt), K.fmt(z), K.fmt(y0)))
    end
  end
end
function cmd.enumerate(q)
  local o, rest = read(q, "show;n;rows;columns;order;zero;start;numbers;path;name")
  local src = K.stripbraces(q.args[1])
  local set = I.set(src)
  if not set and not I.term(src) then warn("setsEnumerate: '" .. src .. "' ist weder N, Z, Q, Q^+, N\\times N noch ein Term in n") return end
  o.ord, o.zero = order(o), K.bool(o.zero, false)
  local name = o.name and o.name ~= true and K.stripbraces(o.name) or set and setname[set] or braces(src)
  local kind = o.show or (set == "NN" or set == "Q" or set == "Q+") and "grid" or "table"
  if not show[kind] then warn("setsEnumerate: show=" .. tostring(kind) .. ": grid, table oder line") return end
  if kind == "grid" and not (set == "NN" or set == "Q" or set == "Q+") then warn("setsEnumerate: show=grid nur fuer Q, Q^+ und N\\times N"); kind = "table" end
  out:open(rest)
  show[kind](o, set, name, src)
  out:close()
end
local function places(s)          -- "3" oder "1,...,8" oder "2,5,9"
  local L, L2 = K.splittop(K.stripbraces(s)), {}
  local i = 1
  while i <= #L do
    local e = K.trim(L[i])
    if e == "..." or e == "\\dots" or e == "\\ldots" then
      local a, b = L2[#L2], L[i + 1] and K.eval(L[i + 1])
      if a and b then for x = a + 1, min(b - 1, a + 1000) do L2[#L2 + 1] = floor(x) end end
    elseif e ~= "" then
      local v = K.eval(e)
      if v and v == floor(v) then L2[#L2 + 1] = floor(v) else warn("'" .. e .. "' ist keine Platznummer") end
    end
    i = i + 1
  end
  return L2
end
local function textopts(s) local o = K.parse(s).map return { order = order(o), zero = K.bool(o.zero, false), start = start(o) } end
function X.nth(s, n, opts, lang)
  local o, t = textopts(opts), {}
  if not I.set(s) and not I.term(s) then warn("setsNth: '" .. s .. "' ist keine bekannte Menge und kein Term in n") return "\\text{??}" end
  for i, k in ipairs(places(n)) do
    local e = I.nth(s, k, o)
    if not e then warn("setsNth: kein Element Nummer " .. k .. " in " .. s) end
    t[i] = e and tex(e) or "\\text{??}"
  end
  return table.concat(t, (lang == "en" and "," or ";") .. "\\;\\allowbreak ")
end
function X.index(s, v, opts)
  local n = I.index(s, v, textopts(opts))
  if not n then warn("setsIndex: " .. v .. " kommt in " .. s .. " nicht vor oder liegt zu weit hinten") return "\\text{??}" end
  return tostring(n)
end

------------------------------------------------------------------------
-- Diagonalverfahren
------------------------------------------------------------------------
-- Zeilen fuer \setsDiagonal: eigene, dann Zufallsziffern
function X.rows(list, n, cols, base, seed)
  local L, names = {}, {}
  for _, e in ipairs(K.splittop(K.stripbraces(list))) do
    e = K.trim(e)
    if e ~= "" and #L < n then
      local d = I.digits(e, cols, base)
      if not d then warn("setsDiagonal: '" .. e .. "' ist kein Bruch und keine Ziffernfolge zur Basis " .. base) d = I.digits("0", cols, base) end
      L[#L + 1] = d
    end
  end
  local r = require("hhgym-base-worksheet").dice(seed, "diagonal")
  while #L < n do
    local d = {}
    for i = 1, cols do d[i] = r.int(0, base - 1) end
    L[#L + 1] = d
  end
  return L
end
function cmd.diagonal(q)
  local o, rest = read(q, "rows;columns;seed;base;rule;steps;name;new name;caption")
  local own = 0
  for _, e in ipairs(K.splittop(K.stripbraces(q.args[1]))) do if K.trim(e) ~= "" then own = own + 1 end end
  local n = int(o.rows, own > 0 and own or 6)
  local cols = max(n, int(o.columns, n + 1))
  local base = int(o.base, 10)
  if base < 2 or base > 10 then warn("setsDiagonal: base zwischen 2 und 10"); base = 10 end
  local a, b = tostring(o.rule or ""):match("^%s*(%d)%s*/%s*(%d)%s*$")
  a, b = math.tointeger(tonumber(a)), math.tointeger(tonumber(b))
  if o.rule and (not a or a == b or a >= base or b >= base) then warn("setsDiagonal: rule=<Ziffer>/<andere Ziffer>"); a = nil end
  if not a then a, b = 1, base == 2 and 0 or 2 end
  local L = X.rows(q.args[1], n, cols, base, int(o.seed, 1))
  local steps = o.empty and 0 or min(n, int(o.steps, n))
  local name, new = o.name and o.name ~= true and o.name or "r", o["new name"] or "x"
  local w, h = R.num(o.spacing, 0.56), 0.62
  local sep = o.lg == "en" and "." or "{,}"
  local lead = base == 2 and "" or "0" .. sep          -- Basis 2: Folgen aus 0 und 1
  local function x(j) return 0.36 + (j - 1) * w end
  out:open(rest)
  for i = 1, n do
    local y = -(i - 1) * h
    out:node("sets digit,anchor=east", { 0, y }, "$" .. name .. "_{" .. i .. "}=" .. lead .. "$")
    for j = 1, cols do
      out:node(i == j and i <= steps and "sets diagonal" or "sets digit", { x(j), y }, math_(tostring(L[i][j])))
    end
    out:node("sets dots", { x(cols + 1), y }, "$\\cdots$")
  end
  out:node("sets dots", { x(1), -n * h }, "$\\vdots$")
  out:node("sets dots", { x(n + 1), -n * h }, "$\\ddots$")
  local y = -(n + 1) * h
  out:line("sets new row", { -1.1, y + 0.36 }, { x(cols + 1) + 0.2, y + 0.36 })
  out:node("sets digit,anchor=east", { 0, y }, "$" .. new .. "=" .. lead .. "$")
  for i = 1, steps do out:node("sets new digit", { x(i), y }, math_(tostring(I.other(L[i][i], a, b)))) end
  if not o.empty then out:node("sets dots", { x(steps + 1), y }, "$\\cdots$") end
  out:track(x(cols + 1), y - 0.2)
  if K.bool(o.caption, true) and not o.empty then
    local t = o.lg == "en" and ("Digit $%d$ on the diagonal becomes $%d$, every other digit becomes $%d$. So $%s$ differs from every $%s_{n}$ in place $n$.")
      or "Aus $%d$ auf der Diagonale wird $%d$, aus jeder anderen Ziffer $%d$. Also weicht $%s$ von jedem $%s_{n}$ an Stelle $n$ ab."
    local x1, x2 = -1.1, x(cols + 1) + 0.2
    out:node(("sets caption,text width=%.2fcm,align=left"):format(max(x2 - x1, 5)), { (x1 + x2) / 2, y - 0.25 }, rigid(t:format(a, b, a, new, name)))
  end
  out:close()
end

-- Satz von Cantor: f ordnet jedem Element eine Teilmenge zu
function X.cantorset(list)          -- Elemente, Bilder als Mengen, D
  local E, F, missing = {}, {}, {}
  for _, it in ipairs(K.parse(list).order) do
    local e = K.trim(K.stripbraces(it.k))
    if F[e] then warn("setsCantor: " .. e .. " doppelt") else
      E[#E + 1], F[e] = e, { list = {} }
      for _, x in ipairs(K.splittop(it.v or "")) do
        x = K.trim(x)
        if x ~= "" and x ~= "\\emptyset" then F[e][x] = true; F[e].list[#F[e].list + 1] = x end
      end
    end
  end
  for _, e in ipairs(E) do for _, x in ipairs(F[e].list) do if not F[x] then warn("setsCantor: " .. x .. " ist kein Element der Menge") end end end
  for _, e in ipairs(E) do if not F[e][e] then missing[#missing + 1] = e end end
  return E, F, missing
end
local function braceset(L, lg) return #L == 0 and "\\emptyset" or "\\{" .. table.concat(L, lg == "en" and ", " or "; ") .. "\\}" end
function cmd.cantor(q)
  local o, rest = read(q, "name;new name;map;caption;dots;steps")
  local E, F, M = X.cantorset(q.args[1])
  local n = #E
  if n == 0 then warn("setsCantor: {1={1,2}, 2={}, 3={2}} erwartet") return end
  local f, A, new = o.map or "f", o.name or "A", o["new name"] or "D"
  local steps = o.empty and 0 or min(n, int(o.steps, n))
  local wide = 0
  for _, e in ipairs(E) do wide = max(wide, #e:gsub("[\\%$]", "")) end
  local w, h = R.num(o.spacing, max(0.7, 0.2 * wide + 0.4)), 0.62
  local dots = K.bool(o.dots, false)
  out:open(rest)
  for j, e in ipairs(E) do out:node("sets item", { j * w, 0.62 }, math_(e)) end
  for i, e in ipairs(E) do
    local y = -(i - 1) * h
    out:node("sets item,anchor=east", { 0.45 * w, y }, "$" .. f .. "(" .. e .. ")=" .. braceset(F[e].list, o.lg) .. "$")
    for j, x in ipairs(E) do
      out:node(i == j and i <= steps and "sets diagonal" or "sets digit", { j * w, y }, F[e][x] and "$\\in$" or "$\\notin$")
    end
    if dots then out:node("sets dots", { (n + 1) * w, y }, "$\\cdots$") end
  end
  local rows = n
  if dots then
    rows = n + 1
    out:node("sets dots", { w, -n * h }, "$\\vdots$")
    out:node("sets dots", { (n + 1) * w, -n * h }, "$\\ddots$")
  end
  local y = -rows * h - 0.08
  out:line("sets matrix grid", { -1.2, 0.33 }, { (n + 0.5) * w, 0.33 })
  out:line("sets new row", { -1.2, y + 0.36 }, { (n + 0.5) * w, y + 0.36 })
  out:node("sets item,anchor=east", { 0.45 * w, y }, math_(new .. ((o.empty or steps < n or dots) and "" or "=" .. braceset(M, o.lg))))
  for i = 1, steps do
    out:node("sets new digit", { i * w, y }, F[E[i]][E[i]] and "$\\notin$" or "$\\in$")
  end
  if K.bool(o.caption, true) and not o.empty then
    local x1, x2 = -1.2, (n + (dots and 1.4 or 0.5)) * w
    local t = "$" .. new .. "=\\{x\\in " .. A .. "\\mid x\\notin " .. f .. "(x)\\}$ " .. (o.lg == "en" and "differs from every $" or "unterscheidet sich von jedem $") ..
      f .. "(x)$ " .. (o.lg == "en" and "in the element $x$." or "beim Element $x$.")
    out:node(("sets caption,text width=%.2fcm,align=left"):format(max(x2 - x1, 5.5)), { (x1 + x2) / 2, y - 0.25 }, rigid(t))
  end
  out:close()
end

function X.run(q)
  out = D.output("sets")
  local ok, err = xpcall(function() cmd[q.cmd:sub(5)](q) end, debug.traceback)
  if not ok then warn("interner Fehler bei " .. q.cmd .. ": " .. tostring(err)); out = D.output("sets") end
  out:write(q)
end
return X
