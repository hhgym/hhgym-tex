-- hhgym-numerics-polynomial.lua -- Horner-Schema und alle Nullstellen eines Polynoms zugleich
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
local K, M, B, R, S, warn = T.K, T.M, T.B, T.R, T.S, T.warn
local Q = require("hhgym-base-rational")
local max, min, abs, floor = math.max, math.min, math.abs, math.floor
local m_ = T.math

-- Polynom als Term oder als Liste der Koeffizienten, hoechste Potenz zuerst -> {a0, a1, ...}
local function read(s, what)
  s = K.stripbraces(K.trim(s))
  local parts = K.splittop(s)
  if #parts > 1 then
    local c = {}
    for i = #parts, 1, -1 do
      local q = Q.parse(K.trim(parts[i]))
      if not q then warn(what .. ": '" .. parts[i] .. "' ist keine Zahl") q = Q.new(0) end
      c[#c + 1] = q
    end
    while #c > 1 and Q.iszero(c[#c]) do c[#c] = nil end
    if #c > 1 then return c end
  end
  local t, err = M.parse(s)
  local c = t and M.poly(t)
  if not c or #c < 2 then
    warn(err or what .. ": '" .. s .. "' ist kein Polynom mit der Variablen x")
    return { Q.new(-2), Q.new(0), Q.new(1) }
  end
  return c
end
-- Bruch als Formel: endliche Dezimalzahl oder \tfrac
local function show(q, C, format)
  if not Q.exact(q) then return (T.short(Q.value(q), 6, C.lang)) end
  if q.d == 1 then return tostring(q.n) end
  if format ~= "fraction" then
    local d, k = q.d, 0
    while d % 10 == 0 do d = d // 10 end
    while d % 2 == 0 do d = d // 2 end
    while d % 5 == 0 do d = d // 5 end
    local s, exact = T.short(Q.value(q), 6, C.lang)
    if d == 1 and exact or format == "decimal" then return s end
  end
  return (q.n < 0 and "-" or "") .. "\\tfrac{" .. abs(q.n) .. "}{" .. q.d .. "}"
end

T.known.numHorner = "complete;arrows;format;column width;row height;blank;gaps;seed;statement"
T.cmd.numHorner = function(_, m, C, a)
  local o = C.o
  local c = read(a[1], "numHorner")
  local xs = {}
  for _, s in ipairs(K.splittop(K.stripbraces(a[2]))) do
    local q = Q.parse(K.trim(s))
    if not q then warn("numHorner: '" .. s .. "' ist keine Zahl") else xs[#xs + 1] = q end
  end
  if #xs == 0 then xs[1] = Q.new(1) end
  local fm = m.format
  local complete = K.bool(m.complete, false)
  local n = #c
  if complete then local x = xs[1] xs = {} for i = 1, n - 1 do xs[i] = x end end
  -- rechnen: Zeilen r[k] mit Koeffizienten von oben nach unten
  local top = {}
  for i = n, 1, -1 do top[#top + 1] = c[i] end
  local blocks, cur = {}, top
  for _, x in ipairs(xs) do
    if #cur < 2 then warn("numHorner: mehr Werte als der Grad erlaubt") break end
    local b = { x = x, p = {}, r = { cur[1] } }
    for i = 2, #cur do
      b.p[i] = b.r[i - 1] * x
      b.r[i] = cur[i] + b.p[i]
    end
    blocks[#blocks + 1] = b
    cur = {}
    for i = 1, #b.r - 1 do cur[i] = b.r[i] end
  end
  -- Luecken zaehlen
  local count = 0
  for _, b in ipairs(blocks) do b.ip, b.ir = {}, {} for i = 2, #b.r do b.ip[i], b.ir[i] = count + 1, count + 2 count = count + 2 end end
  local G = K.bool(m.blank, false) and B.pick("all", 1, count) or m.gaps and B.gaps(m.gaps, R.num(m.seed, 1), count, warn) or {}
  -- zeichnen
  local w, h = 0.9, R.num(m["row height"], 0.75)
  for _, b in ipairs(blocks) do for i = 1, #b.r do w = max(w, B.width(show(b.r[i], C, fm)) + 0.55, b.p[i] and B.width(show(b.p[i], C, fm)) + 0.55 or 0) end end
  for _, q in ipairs(top) do w = max(w, B.width(show(q, C, fm)) + 0.55) end
  w = R.num(m["column width"], w)
  local left = 0
  for _, b in ipairs(blocks) do left = max(left, B.width("x=" .. show(b.x, C, fm)) + 0.35) end
  local arrows = K.bool(m.arrows, true)
  local function X(i) return left + (i - 0.5) * w end
  o:stage(1)
  for i, q in ipairs(top) do o:node("num number", { X(i), 0 }, m_(show(q, C, fm))) end
  local k, y = 1, 0
  local function cell(q, i, yy, id, style)
    local hide = G[id]
    if not hide or C.sol then o:node("num number" .. (style and "," .. style or "") .. (hide and ",num solution" or ""), { X(i), yy }, m_(show(q, C, fm))) end
  end
  for j, b in ipairs(blocks) do
    local y1, y2 = y - h, y - 2 * h
    o:stage(k)
    o:node("num horner value, anchor=west", { 0, y1 }, "$x=" .. show(b.x, C, fm) .. "$")
    o:line("num horner line", { left, (y1 + y2) / 2 }, { left + #b.r * w, (y1 + y2) / 2 })
    cell(b.r[1], 1, y2)
    if arrows then o:line("num horner arrow", { X(1), y - 0.22 }, { X(1), y2 + 0.24 }) end
    for i = 2, #b.r do
      k = k + 1
      o:stage(k)
      if arrows then o:line("num horner arrow,num horner product", { X(i - 1) + 0.2, y2 + 0.2 }, { X(i) - 0.22, y1 - 0.18 }) end
      cell(b.p[i], i, y1, b.ip[i])
      k = k + 1
      o:stage(k)
      if i == #b.r then o:rect("num horner result", X(i) - w / 2 + 0.06, y2 - 0.27, X(i) + w / 2 - 0.06, y2 + 0.27) end
      cell(b.r[i], i, y2, b.ir[i])
    end
    y = y2
    k = k + 1
  end
  o:track(0, y - 0.3)
  o:track(left + n * w, 0.25)
  if K.bool(m.statement, false) then
    o:stage(k)
    local opt = { lang = C.lang }
    local function poly(r, last)                                   -- r von oben nach unten
      local u = {}
      for i = last, 1, -1 do u[#u + 1] = r[i] end
      return M.tex(M.frompoly(u), opt), #u
    end
    local function shift(x)
      if Q.iszero(x) then return "x" end
      return "(x" .. (Q.cmp(x, 0) > 0 and "-" .. show(x, C, fm) or "+" .. show(-x, C, fm)) .. ")"
    end
    local function plus(q) return Q.cmp(q, 0) < 0 and "-" .. show(-q, C, fm) or "+" .. show(q, C, fm) end
    local s = {}
    local full = poly(top, #top)
    if complete then
      local x = shift(blocks[1].x)
      local t = ""
      local function term(q, e)
        if Q.iszero(q) then return end
        local neg = Q.cmp(q, 0) < 0
        local v = show(neg and -q or q, C, fm)
        if e > 0 and v == "1" then v = "" end
        t = t .. (neg and "-" or t ~= "" and "+" or "") .. v .. (e > 0 and x .. (e > 1 and "^{" .. e .. "}" or "") or "")
      end
      term(blocks[#blocks].r[1], #blocks)
      for i = #blocks, 1, -1 do term(blocks[i].r[#blocks[i].r], i - 1) end
      s[1] = "$" .. full .. "=" .. t .. "$"
    else
      local b = blocks[1]
      s[1] = "$p(" .. show(b.x, C, fm) .. ")=" .. show(b.r[#b.r], C, fm) .. "$"
      local pre, done = "", nil
      for i, e in ipairs(blocks) do
        local rest = e.r[#e.r]
        pre = pre .. shift(e.x)
        done = i
        if not Q.iszero(rest) then break end
      end
      local e = blocks[done]
      local q, terms = poly(e.r, #e.r - 1)
      local rest = e.r[#e.r]
      if Q.iszero(rest) or done == 1 then
        local one = q == "1"
        s[2] = "$" .. full .. "=" .. pre .. (one and "" or (q:find("[%+%-]") and "(" .. q .. ")" or q == "x" and q or "\\cdot " .. q)) .. (Q.iszero(rest) and "" or plus(rest)) .. "$"
      end
    end
    for i, t in ipairs(s) do o:node("num text, anchor=north west", { 0, y - 0.45 - (i - 1) * 0.55 }, t) end
    o:track(3, y - 0.45 - #s * 0.55)
  end
end

------------------------------------------------------------------------
-- alle Nullstellen zugleich (Weierstrass, auch Durand-Kerner)
------------------------------------------------------------------------
local function solve(a, m, what)
  local c = read(a[1], what)
  local v = {}
  for i, q in ipairs(c) do v[i] = Q.value(q) end
  local n = m.steps and T.int(m.steps, 8, 0, 100)
  local radius = T.number(m["start radius"])
  if n then return S.durandkerner(v, n, radius), #v - 1, n end
  local L
  for k = 1, 60 do
    L = S.durandkerner(v, k, radius)
    if L.change and L.change < 1e-10 then return L, #v - 1, k end
  end
  return L, #v - 1, 60
end
local function complex(z, d, C, fixed)
  local re, im = z[1], z[2]
  local e = 0.5 * 10.0 ^ -d
  if fixed then
    return T.fixed(re, d, C.lang) .. (im < -e and "-" or "+") .. T.fixed(abs(im), d, C.lang) .. "\\,\\mathrm{i}" end
  if abs(im) < e then return (abs(re) < e and "0" or (T.short(floor(re * 1e9 + 0.5) / 1e9, d, C.lang))) end
  local i = T.short(floor(abs(im) * 1e9 + 0.5) / 1e9, d, C.lang)
  if i == "1" then i = "" else i = i .. "\\," end
  return (abs(re) < e and "" or (T.short(floor(re * 1e9 + 0.5) / 1e9, d, C.lang))) .. (im < 0 and "-" or abs(re) < e and "" or "+") .. i .. "\\mathrm{i}"
end
local function roots(L, d, n, digits, C)
  local s = {}
  for k = 1, d do s[k] = "$z_{" .. k .. "}\\approx " .. complex(L[n][k], digits, C) .. "$" end
  return s
end
T.known.numRootsTable = "steps;start radius;digits;blank;gaps;seed;statement;row height"
T.cmd.numRootsTable = function(_, m, C, a)
  local o = C.o
  if m.steps == nil then m.steps = "6" end
  local L, d, n = solve(a, m, "numRootsTable")
  local dg = T.int(m.digits, 3, 0, 12)
  local head, rows = { "$n$" }, {}
  for k = 1, d do head[k + 1] = "$z_{" .. k .. "}$" end
  for i = 0, n do
    rows[i + 1] = { m_(i) }
    for k = 1, d do rows[i + 1][k + 1] = m_(complex(L[i][k], dg, C, true)) end
  end
  local G = K.bool(m.blank, false) and B.pick("all", 1, n * d) or m.gaps and B.gaps(m.gaps, R.num(m.seed, 1), n * d, warn) or {}
  local _, low = B.draw(o, { style = "num", head = head, rows = rows, h = R.num(m["row height"], 0.6), sol = C.sol,
    stage = function(i) return i end, hide = function(i, c) return i > 1 and c > 1 and G[(i - 2) * d + c - 1] end })
  if K.bool(m.statement, false) then
    o:stage(n + 2)
    o:node("num text, anchor=north west", { 0, low - 0.15 }, table.concat(roots(L, d, n, dg, C), ", "))
    o:track(3, low - 0.7)
  end
end
T.known.numRootsPlot = "steps;start radius;width;domain;range;ticks;grid;labels;digits;circle;paths;pos;dist;statement"
T.cmd.numRootsPlot = function(_, m, C, a)
  local o = C.o
  local L, d, n = solve(a, m, "numRootsPlot")
  local x1, x2, y1, y2 = 0, 0, 0, 0
  local mx = 0
  for i = 0, n do for k = 1, d do
    local z = L[i][k]
    x1, x2, y1, y2 = min(x1, z[1]), max(x2, z[1]), min(y1, z[2]), max(y2, z[2])
  end end
  for k = 1, d do mx = mx + L[0][k][1] / d end
  local rad = math.sqrt((L[0][1][1] - mx) ^ 2 + L[0][1][2] ^ 2)
  local circle = K.bool(m.circle, true)
  if circle then x1, x2, y1, y2 = min(x1, mx - rad), max(x2, mx + rad), min(y1, -rad), max(y2, rad) end
  local pad = 0.06 * max(x2 - x1, y2 - y1)
  x1, x2, y1, y2 = x1 - pad, x2 + pad, y1 - pad, y2 + pad
  local function conv(s, z) return T.number(s, z) end
  local u, v = R.range(m.domain, conv)
  if u and u < v then x1, x2 = u, v end
  u, v = R.range(m.range, conv)
  if u and u < v then y1, y2 = u, v end
  local w = R.num(m.width, 6)
  local V = T.view(x1, x2, y1, y2, 0, 0, w, w * (y2 - y1) / (x2 - x1))
  local st = m.ticks and m.ticks ~= "auto" and m.ticks or tostring(B.nice(x2 - x1, max(2, floor(w / 1.1))))
  T.axes(C, V, { xticks = st, yticks = st, grid = K.bool(m.grid, false), xname = "$\\mathrm{Re}$", yname = "$\\mathrm{Im}$" })
  T.clip(C, V, function()
    if circle then
      local c, r = V:p(mx, 0), rad * V.sx
      o:param("num start circle", function(t) return c[1] + r * math.cos(t), c[2] + r * math.sin(t) end,
        function(t) return -r * math.sin(t), r * math.cos(t) end, 0, 2 * math.pi, 12)
    end
    for i = 1, n do
      o:stage(i + 1)
      for k = 1, d do
        local p, q = V:p(L[i - 1][k][1], L[i - 1][k][2]), V:p(L[i][k][1], L[i][k][2])
        if K.bool(m.paths, true) and abs(p[1] - q[1]) + abs(p[2] - q[2]) > 0.02 then o:line("num path", p, q) end
      end
    end
  end)
  local labels = K.bool(m.labels, true)
  local pos, dist = T.map(m.pos), T.map(m.dist)
  for i = 0, n do
    o:stage(i + 1)
    for k = 1, d do
      local z = L[i][k]
      local p, q = V:p(z[1], z[2]), i > 0 and V:p(L[i - 1][k][1], L[i - 1][k][2])
      if V:inside(z[1], z[2]) and (not q or i == n or abs(p[1] - q[1]) + abs(p[2] - q[2]) > 0.05) then
        o:node(i == 0 and "num start point" or i == n and "num root" or "num path point", p)
      end
      if i == n and labels and V:inside(z[1], z[2]) then
        local s = pos["z" .. k] and T.sides[pos["z" .. k]]
        if pos["z" .. k] and not s then warn("pos: '" .. tostring(pos["z" .. k]) .. "' ist keine Lage") end
        s = s or T.sides[z[2] >= 0 and "above right" or "below right"]
        local g = 0.1 + (T.cm(dist["z" .. k]) or 0)
        o:node("num root label, anchor=" .. s[3], { p[1] + s[1] * g, p[2] + s[2] * g }, "$z_{" .. k .. "}$")
      end
      if V:inside(z[1], z[2]) and i == n then o:coordinate(C.name .. "-z" .. k, p) end
    end
  end
  if K.bool(m.statement, false) then
    o:stage(n + 2)
    local s = roots(L, d, n, T.int(m.digits, 3, 0, 12), C)
    for i = 1, #s, 3 do o:node("num text, anchor=north west", { 0, -0.2 - (i - 1) / 3 * 0.55 }, table.concat(s, ", ", i, min(i + 2, #s))) end
    o:track(3, -0.2 - math.ceil(#s / 3) * 0.55)
  end
end
end
