-- hhgym-arithmetic-line.lua -- Zahlenstrahl: Teilung, Marken, Spruenge, Lupe, Runden
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
local K, D, N, Q, R, warn = T.K, T.D, T.N, T.Q, T.R, T.warn
local max, min, abs, floor = math.max, math.min, math.abs, math.floor
local val = Q.value
local known = "from;to;width;ticks;subticks;labels;format;reduce;arrows;gaps;seed;mark;mark labels;mark position;mark style;" ..
  "find;answers;interval;jumps;jump labels;jump gaps;zoom;zoom ticks;zoom subticks"
T.known.arithNumberLine = known

local function qfloor(q) if q.x then return floor(q.x + 1e-9) end return q.n // q.d end
local function nice(len)       -- Teilung mit hoechstens 10 Abschnitten
  local x = val(len) / 10
  local k = floor(math.log(x, 10) + 1e-9)
  for _, f in ipairs { 1, 2, 5, 10 } do
    if f * 10.0 ^ k >= x * (1 - 1e-9) then
      return k >= 0 and Q.new(math.tointeger(f * 10 ^ k)) or Q.new(f, math.tointeger(10 ^ -k))
    end
  end
end

-- Achse: Zahl -> Ort
local function axis(a, b, width, y)
  local lo, len = val(a), val(b) - val(a)
  return { a = a, b = b, y = y, w = width, x = function(q) return (val(q) - lo) / len * width end,
    inside = function(q) return Q.cmp(q, a) >= 0 and Q.cmp(q, b) <= 0 end }
end

-- Schreibweise der Teilung: Bruch, wenn die Teilung als Bruch angegeben ist
local function labeller(C, m, tick)
  local f = type(m.format) == "string" and m.format or nil
  if not f then f = tick and (tick.kind == "fraction" or tick.kind == "mixed" or tick.rep ~= "") and "fraction" or
    tick and tick.kind == "percent" and "percent" or "decimal" end
  local digits = tick and tick.rep == "" and #tick.frac:gsub("0+$", "") or 0
  local den = tick and tick.raw and tick.raw[2]
  local reduce = K.bool(m.reduce, true)
  return function(q)
    local z = N.fromq(q)
    if f == "decimal" and z.rep == "" and #z.frac < digits and q.d ~= 1 then z.frac = z.frac .. ("0"):rep(digits - #z.frac) end
    if not reduce and den and q.d and den % q.d == 0 and q.d ~= 1 then z.raw = { abs(q.n) * (den // q.d), den } end
    return N.tex(z, { lang = C.lang, group = C.fmt.group, format = f, reduce = reduce })
  end
end

-- Teilstriche und Beschriftung; liefert die Unterkante
local function ticks(C, A, tick, sub, label, show, gaps)
  local o, y = C.o, A.y
  local low = y - 0.15
  if not tick then return low end
  local n1 = -qfloor(-A.a / tick.q)
  local n2 = qfloor(A.b / tick.q)
  if n2 - n1 > 25 * A.w then warn("ticks: zu viele Teilstriche, bitte groesser waehlen") return low end
  if sub and sub > 1 then
    local st = tick.q / sub
    local s1, s2 = -qfloor(-A.a / st), qfloor(A.b / st)
    if s2 - s1 <= 40 * A.w then
      for i = s1, s2 do
        if i % sub ~= 0 then
          local x = A.x(st * i)
          local h = sub % 2 == 0 and i % (sub // 2) == 0 and sub > 4 and 0.11 or 0.07
          o:line("arith subtick", { x, y - h }, { x, y + h })
        end
      end
    else warn("subticks: zu viele Teilstriche") end
  end
  local L = {}
  for i = n1, n2 do
    local q = tick.q * i
    local x = A.x(q)
    o:line("arith tick", { x, y - 0.14 }, { x, y + 0.14 })
    L[#L + 1] = { q = q, x = x, i = i }
  end
  if show == "none" then return low end
  local wide, tall = 0, false
  local only = type(show) == "table" and show
  for _, l in ipairs(L) do
    l.t = label(l.q)
    wide = max(wide, T.width(l.t) * 0.9)
    if l.t:find("\\frac") then tall = true end
  end
  local every = 1
  if not only and #L > 1 then
    local gap = L[2].x - L[1].x
    for _, e in ipairs { 1, 2, 5, 10, 20, 50, 100, 200, 500 } do every = e if e * gap >= wide + 0.12 then break end end
  end
  local cand = {}
  for _, l in ipairs(L) do
    local ok = l.i % every == 0
    if only then ok = false for _, z in ipairs(only) do if Q.cmp(z.q, l.q) == 0 then ok = true end end end
    if ok then cand[#cand + 1] = l end
  end
  local G = gaps and T.pickgaps(gaps, C.m.seed, #cand)
  local GL = gaps and not G and T.numbers(gaps)
  for i, l in ipairs(cand) do
    local gap = G and G[i]
    for _, z in ipairs(GL or {}) do if Q.cmp(z.q, l.q) == 0 then gap = true; z.used = true end end
    local t = T.math(l.t)
    o:node("arith tick label, anchor=north", { l.x, y - 0.2 }, gap and "\\arithgap{" .. t .. "}" or t)
  end
  for _, z in ipairs(GL or {}) do if not z.used then warn("gaps: bei " .. N.raw(z) .. " steht keine beschriftete Zahl") end end
  low = y - (tall and 0.85 or gaps and 0.68 or 0.6)
  o:track(0, low)
  return low
end

local function drawaxis(C, A, arrows)
  local e = 0.45
  local l, r = -0.2, A.w + 0.2
  local style = "arith axis"
  if arrows == "both" then l, r, style = -e, A.w + e, style .. ", arith both arrows"
  elseif arrows == "right" then
    r, style = A.w + e, style .. ", arith arrow"
    if Q.cmp(A.a, 0) == 0 then l = 0 end
  elseif arrows == "none" then l, r = 0, A.w end
  C.o:line(style, { l, A.y }, { r, A.y })
end

-- Punkt auf der Achse
local function dot(C, style, x, y, kind)
  local line = "arith mark line" .. (style:find("solution") and ", arith solution line" or "")
  if kind == "arrow" then C.o:line(line .. ", arith arrow", { x, y + 0.55 }, { x, y + 0.04 })
  elseif kind == "cross" then
    local d = 0.09
    C.o:line(line .. ", line width=1pt", { x - d, y - d }, { x + d, y + d })
    C.o:line(line .. ", line width=1pt", { x - d, y + d }, { x + d, y - d })
  else
    C.o:track(x - 0.07, y - 0.07) C.o:track(x + 0.07, y + 0.07)
    C.o:emit(("\\path[%s] (%s,%s) circle[radius=2pt];"):format(style, K.fmt(x), K.fmt(y)))
  end
end

local function marks(C, A, list, low, below)
  local o, m = C.o, C.m
  local mode = type(m["mark labels"]) == "string" and m["mark labels"] or "auto"
  local kind = type(m["mark style"]) == "string" and m["mark style"] or "dot"
  if kind == "arrow" and below then kind = "dot" end
  local rows, tall = {}, false
  for _, p in ipairs(list) do
    p.x = A.x(p.z.q)
    p.v = N.tex(p.z, { lang = C.lang, group = C.fmt.group, reduce = false,
      format = type(m.format) == "string" and m.format ~= "auto" and m.format or nil })
    local v = T.math(p.v)
    if mode == "none" then p.t = nil
    elseif mode == "value" or (mode == "auto" and not p.name) then p.t = v
    elseif mode == "both" and p.name then
      p.t = p.name:match("^%a'*$") and T.math(p.name .. "=" .. p.v) or p.name .. ": " .. v
    else p.t = p.name and T.nametext(p.name) or v end
    if p.t and p.t:find("\\frac") then tall = true end
  end
  local order = {}
  for i, p in ipairs(list) do order[i] = p end
  table.sort(order, function(a, b) return a.x < b.x end)
  for _, p in ipairs(order) do       -- Beschriftungen, die sich beruehren, versetzen
    if p.t then
      local w = T.width(p.t) / 2 + 0.06
      local l = 1
      while rows[l] and rows[l] > p.x - w do l = l + 1 end
      -- der Strich nach oben laeuft an den tieferen Beschriftungen rechts vorbei
      for _, o2 in ipairs(order) do
        if o2.level and o2.level < l and not below and o2.right > p.x - 0.06 then
          o2.dx = (o2.dx or 0) - (o2.right - p.x + 0.06)
          o2.right = p.x - 0.06
        end
      end
      rows[l], p.level, p.right = p.x + w, l, p.x + w
    end
  end
  local h = tall and 0.75 or 0.48
  for _, p in ipairs(list) do
    if p.stage then o:stage(p.stage) end
    if p.show ~= false then
      dot(C, p.solution and "arith solution mark" or "arith mark", p.x, A.y, kind)
      if p.t then
        local y
        local st = "arith mark label" .. (p.solution and ", arith solution" or "")
        if below then
          y = low - 0.08 - (p.level - 1) * h
          o:line("arith mark line, densely dotted", { p.x, A.y }, { p.x, y })
          o:node(st .. ", anchor=north", { p.x, y }, p.t)
          o:track(p.x, y - h)
        else
          y = A.y + (kind == "arrow" and 0.55 or 0.17) + (p.level - 1) * h
          if p.level > 1 then o:line("arith mark line", { p.x, A.y + 0.05 }, { p.x, y }) end
          o:node(st .. ", anchor=south", { p.x + (p.dx or 0), y }, p.t)
          o:track(p.x - T.width(p.t) / 2, y + h - 0.05)
        end
      end
    end
  end
  if below and #rows > 0 then return low - 0.08 - #rows * h end
  return low
end

-- Spruenge: "2, +3, +5*2, -4"
local function readjumps(s)
  local start, L = nil, {}
  for i, x in ipairs(N.split(s)) do
    local sg = x:match("^[%+%-]")
    if not sg and i == 1 then start = T.number(x)
    else
      local body, k = x:match("^(.-)%s*%*%s*(%d+)$")
      local z = T.number(body or x)
      for _ = 1, tonumber(k or 1) do L[#L + 1] = z end
    end
  end
  return start, L
end
local function levels(J)
  local S = {}
  for i, j in ipairs(J) do S[i] = j; j.l, j.r = min(j.x1, j.x2), max(j.x1, j.x2) end
  table.sort(S, function(a, b) return a.r - a.l < b.r - b.l - 1e-9 or (abs((a.r - a.l) - (b.r - b.l)) < 1e-9 and a.i < b.i) end)
  for i, j in ipairs(S) do
    j.level = 1
    for k = 1, i - 1 do
      local t = S[k]
      if (t.l > j.l - 1e-6 and t.r < j.r + 1e-6) or (abs(t.l + t.r - j.l - j.r) < 1.6 and min(j.r, t.r) - max(j.l, t.l) > 1e-6) then j.level = max(j.level, S[k].level + 1) end
    end
  end
end
local function arc(C, style, x1, x2, y, h)
  local w = x2 - x1
  C.o:run(style, { { x1, y }, { x1 + 0.18 * w, y + 4 / 3 * h, x2 - 0.18 * w, y + 4 / 3 * h, x2, y } })
end

T.cmd.arithNumberLine = function(q, m, C)
  local o = C.o
  local from, to = T.number(m.from, "0"), T.number(m.to, "10")
  if Q.cmp(from.q, to.q) >= 0 then warn("from muss kleiner als to sein") from, to = N.parse("0"), N.parse("10") end
  local width = R.num(m.width, 10)
  local A = axis(from.q, to.q, width, 0)
  local tick
  if m.ticks ~= "none" then
    tick = m.ticks and T.number(m.ticks) or N.fromq(nice(to.q - from.q))
    if Q.cmp(tick.q, 0) <= 0 then warn("ticks muss positiv sein") tick = N.fromq(nice(to.q - from.q)) end
  end
  local label = labeller(C, m, tick)
  local arrows = type(m.arrows) == "string" and m.arrows or (Q.cmp(from.q, 0) < 0 and "both" or "right")
  local show = m.labels
  if show == nil or show == true or show == "all" then show = "all"
  elseif not K.bool(show, true) and show ~= "0" then show = "none"
  else show = T.numbers(show) end

  -- Intervalle liegen unter der Achse
  if type(m.interval) == "string" then
    for _, s in ipairs(N.split(m.interval)) do
      local a, b = s:match("^(.-):(.+)$")
      if a then
        local u, v = T.number(a).q, T.number(b).q
        u, v = Q.cmp(u, A.a) < 0 and A.a or u, Q.cmp(v, A.b) > 0 and A.b or v
        o:line("arith interval", { A.x(u), 0 }, { A.x(v), 0 })
      else warn("interval: erwartet wird a:b") end
    end
  end

  -- Lupe
  local Z = {}
  if type(m.zoom) == "string" then
    local up = A
    for _, s in ipairs(N.split(m.zoom)) do
      local a, b = s:match("^(.-):(.+)$")
      local u, v = a and T.number(a), b and T.number(b)
      if not u or Q.cmp(u.q, v.q) >= 0 or not up.inside(u.q) or not up.inside(v.q) then
        warn("zoom '" .. s .. "': erwartet wird a:b innerhalb der Linie darueber") break
      end
      Z[#Z + 1] = axis(u.q, v.q, width, 0)
      Z[#Z].tick = m["zoom ticks"] and T.number(m["zoom ticks"]) or N.fromq((v.q - u.q) / 10)
      up = Z[#Z]
    end
  end

  drawaxis(C, A, arrows)
  local low = ticks(C, A, tick, m.subticks and floor(R.num(m.subticks, 1)), label, show, m.gaps)
  o:coordinate(C.name .. "-start", { 0, 0 })
  o:coordinate(C.name .. "-end", { width, 0 })

  -- Spruenge
  local stage = 2
  local J, top = {}, 0
  if type(m.jumps) == "string" then
    local start, L = readjumps(m.jumps)
    local p = start and start.q or A.a
    local landing = { p }
    for i, z in ipairs(L) do
      local r = p + z.q
      if A.inside(p) and A.inside(r) then
        J[#J + 1] = { i = i, x1 = A.x(p), x2 = A.x(r), z = z }
      else warn("jumps: Sprung " .. i .. " verlaesst den Zahlenstrahl") end
      p = r
      landing[#landing + 1] = p
    end
    levels(J)
    local gap = m["jump gaps"] and (T.pickgaps(m["jump gaps"] == true and "all" or nil, 1, #J) or m["jump gaps"] == "all" and T.pickgaps("all", 1, #J))
    if type(m["jump gaps"]) == "string" and not gap then
      gap = {}
      for _, i in ipairs(R.list(m["jump gaps"])) do gap[i] = true end
    end
    local seen, ends = {}, {}
    local function land(x, s)       -- ohne Teilung stehen die Zahlen an den Landestellen
      local k = K.fmt(x, 4)
      if tick or seen[k] then return end
      seen[k] = true
      o:line("arith tick", { x, -0.14 }, { x, 0.14 })
      local t, w, row = T.math(label(s)), 0, 1
      w = T.width(t) * 0.45 + 0.05
      while true do
        local free = true
        for _, e in ipairs(ends) do if e.row == row and abs(e.x - x) < e.w + w then free = false end end
        if free then break end
        row = row + 1
      end
      ends[#ends + 1] = { x = x, w = w, row = row }
      local y = -0.2 - 0.4 * (row - 1)
      if row > 1 then o:line("arith subtick", { x, -0.14 }, { x, y }) end
      o:node("arith tick label, anchor=north", { x, y }, t)
      low = min(low, y - 0.4)
      o:track(x, low)
    end
    if A.inside(landing[1]) then land(A.x(landing[1]), landing[1]) end
    for n, j in ipairs(J) do
      o:stage(stage) stage = stage + 1
      local h = 0.38 + 0.55 * (j.level - 1)
      arc(C, "arith jump" .. (j.z.neg and ", arith jump back" or ""), j.x1, j.x2, 0.05, h)
      if m["jump labels"] ~= "none" and m["jump labels"] ~= "false" then
        local t = T.math((j.z.neg and "" or "+") .. N.tex(j.z, { lang = C.lang, group = C.fmt.group, reduce = false }))
        o:node("arith jump label, anchor=south", { (j.x1 + j.x2) / 2, 0.05 + h }, gap and gap[n] and "\\arithgap{" .. t .. "}" or t)
        o:track((j.x1 + j.x2) / 2, h + 0.5)
      end
      top = max(top, h + 0.5)
      land(j.x2, landing[j.i + 1])
      o:coordinate(C.name .. "-jump-" .. n, { (j.x1 + j.x2) / 2, 0.05 + h })
    end
  end

  -- Marken; mit Loesungen auch die gesuchten
  local list, all = {}, T.named(m.mark)
  local answers = all
  for i, p in ipairs(all) do p.i = i end
  for _, p in ipairs(T.named(m.find)) do p.solution, p.show = true, C.sol and true or false; all[#all + 1] = p end
  local deepest = Z[#Z]
  for _, p in ipairs(all) do
    if A.inside(p.z.q) then
      list[#list + 1] = p
      p.stage = stage
      stage = stage + 1
    else warn("Marke " .. (p.name or N.raw(p.z)) .. " liegt nicht auf dem Zahlenstrahl") end
  end
  local position = type(m["mark position"]) == "string" and m["mark position"] or (#J > 0 and "below" or "above")
  local onmain = {}
  for _, p in ipairs(list) do
    if deepest and deepest.inside(p.z.q) then dot(C, p.solution and "arith solution mark" or "arith mark", A.x(p.z.q), 0)
    else onmain[#onmain + 1] = p end
  end
  low = marks(C, A, onmain, low, position == "below")
  for i, p in ipairs(list) do o:coordinate(C.name .. "-" .. (p.name and p.name:match("^%w+$") or i), { A.x(p.z.q), 0 }) end

  -- Ausschnitte darunter
  local up = A
  for i, B in ipairs(Z) do
    o:stage(stage) stage = stage + 1
    local x1, x2 = up.x(B.a), up.x(B.b)
    local inner = {}
    if B == deepest then for _, p in ipairs(list) do if B.inside(p.z.q) then p.stage = nil; inner[#inner + 1] = p end end end
    B.y = low - 0.75 - (#inner > 0 and 0.5 or 0)
    local area = { { x1, up.y }, { x2, up.y }, { width, B.y }, { 0, B.y } }
    local at, sat = #o.L, #o.L
    o:poly("arith zoom area", area, true)
    -- die Flaeche gehoert hinter alles
    local l = table.remove(o.L) table.remove(o.S)
    table.insert(o.L, 1, l) table.insert(o.S, 1, stage - 1)
    o:line("arith zoom line", { x1, up.y }, { 0, B.y })
    o:line("arith zoom line", { x2, up.y }, { width, B.y })
    drawaxis(C, B, "none")
    local own = labeller(C, m, B.tick)
    low = ticks(C, B, B.tick, m["zoom subticks"] and floor(R.num(m["zoom subticks"], 1)), own, show == "none" and "none" or "all")
    marks(C, B, inner, low, false)
    up = B
  end

  -- Antwortzeile
  if K.bool(m.answers, false) and #answers > 0 then
    o:stage(1)
    local n, x, y = 0, 0, low - 0.35
    for _, p in ipairs(answers) do
      if not p.solution then
        n = n + 1
        local v = N.tex(p.z, { lang = C.lang, group = C.fmt.group, reduce = false, format = type(m.format) == "string" and m.format or nil })
        local s = (p.name and T.nametext(p.name) or n .. ".") .. (p.name and "${}={}$" or " ") .. "\\arithgap{$" .. v .. "$}"
        local w = 1.1 + max(0.7, T.width(v) * 1.5)
        if x > 0 and x + w > width + 0.5 then x, y = 0, y - 0.75 end
        o:node("arith answer", { x, y }, s)
        x = x + w
      end
    end
    o:track(0, y - 0.35)
  end
end

------------------------------------------------------------------------
-- Runden am Zahlenstrahl
------------------------------------------------------------------------
T.known.arithRoundingLine = "width;labels;statement;blank;subticks;format"
T.cmd.arithRoundingLine = function(q, m, C, a)
  local o = C.o
  local z, k = T.number(a[1]), T.place(a[2], 1)
  local lo, hi, exact = N.neighbours(z, k)
  if exact then      -- die Zahl ist schon ein Vielfaches: Abschnitt danach zeigen
    if z.neg then hi = z else lo = z end
  end
  local width = R.num(m.width, 10)
  local A = axis(lo.q, hi.q, width, 0)
  local blank = K.bool(m.blank, false)
  local r = N.round(z, k)
  local mid = N.fromq((lo.q + hi.q) / 2)
  local down = z.neg and "arith round up" or "arith round down"
  local up = z.neg and "arith round down" or "arith round up"
  o:line(down, { 0, 0 }, { width / 2, 0 })
  o:line(up, { width / 2, 0 }, { width, 0 })
  drawaxis(C, A, Q.cmp(lo.q, 0) < 0 and "both" or "right")
  local sub = floor(R.num(m.subticks, 1))
  local tick = N.fromq((hi.q - lo.q) / 10)
  local label = labeller(C, m, tick)
  local inner = type(m.labels) == "string" and m.labels or "ends"
  local low = ticks(C, A, tick, sub, label, inner == "all" and "all" or { lo, hi, mid })
  o:line("arith tick", { 0, -0.14 }, { 0, 0.26 })
  o:line("arith tick", { width, -0.14 }, { width, 0.26 })
  o:line("arith tick", { width / 2, -0.14 }, { width / 2, 0.2 })
  local x = A.x(z.q)
  o:stage(2)
  dot(C, "arith mark", x, 0)
  local t = N.tex(z, C.fmt)
  o:node("arith mark label, anchor=south", { x, 0.17 }, T.math(t))
  o:track(x, 0.65)
  o:stage(3)
  local xr = A.x(r.q)
  if not blank or C.sol then
    if abs(xr - x) > 0.25 then
      local s = xr > x and 1 or -1
      local start = x + s * min(T.width(t) / 2 + 0.12, abs(xr - x) / 2)
      o:run("arith round arrow", { { start, 0.42 }, { start + 0.3 * (xr - start), 0.95, xr - 0.1 * (xr - start), 0.95, xr, 0.28 } })
      o:track(xr, 0.85)
    end
  else o:track(width / 2, 0.85) end
  if K.bool(m.statement, false) then
    local v = T.math(N.tex(r, C.fmt))
    local same = Q.cmp(r.q, z.q) == 0 and z.rep == ""
    o:node("arith statement, anchor=north", { width / 2, low - 0.1 },
      T.math(t .. (same and "=" or "\\approx") .. "{}") .. (blank and "\\arithgap{" .. v .. "}" or v))
    o:track(width / 2, low - 0.65)
  end
  o:coordinate(C.name .. "-number", { x, 0 })
  o:coordinate(C.name .. "-rounded", { xr, 0 })
end
end
