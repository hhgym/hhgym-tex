-- hhgym-numerics-pde.lua -- Waermeleitung im Stab, Temperatur auf einer Platte, finite Elemente
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Gerechnet wird in hhgym-base-pde.lua. Angaben:
--   crank nicolson, u=sin(pi*x), length=1, n=10, dt=0.005, steps=40, alpha=1, left=0, right=insulated
--   left=0, right=0, bottom=0, top=1, width=1, height=1, n=20, fixed={(0.3,0.4,0.7,0.5,1)}
--   f=1, from=0, to=1, n=4 (oder nodes={0,0.2,1}), left=0, right=0
return function(T)
local K, D, R, M, warn = T.K, T.D, T.R, T.M, T.warn
local W = require("hhgym-base-pde")
local max, min, abs, floor, sqrt = math.max, math.min, math.abs, math.floor, math.sqrt
local m_, conv, numbers, eq, list, finite = T.math, T.number, T.numbers, T.eq, T.list, T.finite
local memo = {}
local function term(s, default, what)
  local t, err = M.parse(s or default)
  if not t then warn(what .. ": " .. err) t = M.parse(default) end
  return M.compile(t), t
end

------------------------------------------------------------------------
-- Farben: ohne Vorzeichenwechsel nur warme, sonst warm und kalt
------------------------------------------------------------------------
local function scale(lo, hi)
  if hi - lo < 1e-12 then hi = lo + 1 end
  local both = lo < -1e-9 * (hi - lo) and hi > 1e-9 * (hi - lo)
  local top = both and max(-lo, hi) or nil
  local S = { lo = both and -top or lo, hi = both and top or hi, both = both }
  function S.level(v)                                        -- -20 .. 20
    if not finite(v) then return 0 end
    local z = both and v / top or (v - lo) / (hi - lo)
    return floor(max(-1, min(1, z)) * 20 + 0.5)
  end
  function S.style(k) return k == 0 and "num warm=0" or (k > 0 and "num warm=" or "num cold=") .. abs(k) * 5 end
  return S
end
-- Felder nx x ny im Fenster V, value(x, y) in der Mitte; gleiche Farben einer Zeile zusammen
local function cells(C, V, S, nx, ny, value, stage)
  local dx, dy = (V.x2 - V.x1) / nx, (V.y2 - V.y1) / ny
  for j = 1, ny do
    if stage then C.o:stage(stage(j)) end
    local i, y = 1, V.y1 + (j - 0.5) * dy
    while i <= nx do
      local k, e = S.level(value(V.x1 + (i - 0.5) * dx, y)), i
      while e < nx and S.level(value(V.x1 + (e + 0.5) * dx, y)) == k do e = e + 1 end
      local p, q = V:p(V.x1 + (i - 1) * dx, y - dy / 2), V:p(V.x1 + e * dx, y + dy / 2)
      C.o:rect(S.style(k), p[1], p[2], q[1], q[2])
      i = e + 1
    end
  end
end
local function colorbar(C, V, S)
  local o, x, w, n = C.o, V.X + V.w + 0.7, 0.3, 20
  local first = S.both and -n or 0
  local count = n - first + 1
  for k = first, n do
    local y = V.Y + V.h * (k - first) / count
    o:rect(S.style(k), x, y, x + w, y + V.h / count)
  end
  o:rect("num color frame", x, V.Y, x + w, V.Y + V.h)
  local st = T.B.nice(S.hi - S.lo, 5)
  for i = math.ceil(S.lo / st - 1e-9), floor(S.hi / st + 1e-9) do
    local y = V.Y + V.h * (i * st - S.lo) / (S.hi - S.lo)
    o:line("num tick", { x + w, y }, { x + w + 0.08, y })
    o:node("num tick label, anchor=west", { x + w + 0.12, y }, m_((T.short(i * st, 6, C.lang))))
  end
  o:track(x + w + 0.9, V.Y)
end

------------------------------------------------------------------------
-- Waermeleitung im Stab
------------------------------------------------------------------------
local heatwords = D.set("explicit;implicit;crank nicolson")
local heatkeys = D.set("u;length;n;dt;steps;alpha;left;right;name;r")
local function readheat(spec, what)
  if memo[spec] then return memo[spec] end
  local p = K.parse(spec)
  local P = { method = "explicit" }
  for _, it in ipairs(p.order) do
    local w = it.k == "crank-nicolson" and "crank nicolson" or it.k
    if it.v == nil and heatwords[w] then P.method = w elseif not heatkeys[it.k] then warn(what .. ": Angabe '" .. it.raw .. "' unbekannt") end
  end
  P.length, P.n, P.alpha = max(1e-9, conv(p.map.length, 1)), T.int(p.map.n, 10, 2, 400), conv(p.map.alpha, 1)
  local f = term(p.map.u, "sin(pi*x)", what)
  P.dx = P.length / P.n
  P.dt = p.map.r and conv(p.map.r, 0.4) * P.dx ^ 2 / P.alpha or conv(p.map.dt, 0.4 * P.dx ^ 2 / P.alpha)
  P.r = P.alpha * P.dt / P.dx ^ 2
  P.steps = T.int(p.map.steps, 20, 1, 5000)
  local u = {}
  for i = 0, P.n do local v = f(i * P.dx) u[i + 1] = finite(v) and v or 0 end
  local function edge(k, v) local s = p.map[k] if s == "insulated" then return s end return conv(s, v) end
  P.U = W.heat(u, P.r, P.steps, { method = P.method, left = edge("left", u[1]), right = edge("right", u[P.n + 1]) })
  function P.at(k, x)
    local z = max(0, min(P.n, x / P.dx))
    local i = min(P.n - 1, floor(z))
    return P.U[k][i + 1] + (z - i) * (P.U[k][i + 2] - P.U[k][i + 1])
  end
  P.stable = P.method ~= "explicit" or P.r <= 0.5 + 1e-9
  memo[spec] = P
  return P
end
local function ratio(P, C)
  return "$r=\\frac{\\alpha\\,\\Delta t}{\\Delta x^2}=" .. (T.short(P.r, 4, C.lang)) .. "$" .. (P.method ~= "explicit" and "" or P.stable and T.say(C, ", stabil wegen $r\\le\\frac12$", ", stable because $r\\le\\frac12$") or T.say(C, ", instabil wegen $r>\\frac12$", ", unstable because $r>\\frac12$"))
end
local function moments(P, v)                                 -- gewaehlte Schritte
  local S = {}
  if v then for _, k in ipairs(numbers(v)) do S[#S + 1] = max(0, min(P.steps, floor(k + 0.5))) end
  else local last for _, z in ipairs { 0, 0.05, 0.15, 0.4, 1 } do local k = floor(z * P.steps + 0.5) if k ~= last then S[#S + 1] = k last = k end end end
  return S
end
T.known.numHeat = T.look .. ";show;points;legend;names;x label;y label;digits;statement"
T.cmd.numHeat = function(_, m, C, a)
  local P, o, d = readheat(a[1], "numHeat"), C.o, T.int(m.digits, 4, 0, 10)
  local S, ys = moments(P, m.show), {}
  for _, k in ipairs(S) do for _, v in ipairs(P.U[k]) do if abs(v) < 1e6 then ys[#ys + 1] = v end end end
  local V = T.frame(C, m, 0, P.length, ys, { w = 7, h = 4.5, yname = m["y label"] and K.stripbraces(m["y label"]) or "$u$", xname = m["x label"] and K.stripbraces(m["x label"]) })
  local L = {}
  T.clip(C, V, function()
    for i, k in ipairs(S) do
      o:stage(i)
      local st, mk = T.comparestyle(i)
      local Z = {}
      for j, v in ipairs(P.U[k]) do Z[j] = { (j - 1) * P.dx, v } end
      T.curve(C, V, st, Z)
      if K.bool(m.points, P.n <= 20) then for _, z in ipairs(Z) do if abs(z[2]) < 1e6 then o:node(mk, V:p(z[1], z[2])) end end end
      L[i] = { st, "$t=" .. (T.short(k * P.dt, d, C.lang)) .. "$", stage = i }
    end
  end)
  T.legends(C, V, m, L, true)
  if K.bool(m.statement, false) then T.sentence(C, V.low, #S, ratio(P, C)) end
end
T.known.numHeatMap = T.look .. ";legend;x label;y label;resolution;statement"
T.cmd.numHeatMap = function(_, m, C, a)
  local P, o = readheat(a[1], "numHeatMap"), C.o
  local lo, hi = math.huge, -math.huge
  for k = 0, P.steps do for _, v in ipairs(P.U[k]) do if finite(v) then lo, hi = min(lo, v), max(hi, v) end end end
  local S = scale(lo, hi)
  local V = T.frame(C, setmetatable({ range = m.range or "0:" .. P.steps * P.dt }, { __index = m }), 0, P.length, {}, { w = 6, h = 4.5, defer = true, yname = m["y label"] and K.stripbraces(m["y label"]) or "$t$", xname = m["x label"] and K.stripbraces(m["x label"]) })
  local n = T.int(m.resolution, 40, 4, 120)
  cells(C, V, S, n, n, function(x, t)
    local z = max(0, min(P.steps, t / P.dt))
    local k = min(P.steps - 1, floor(z))
    return P.at(k, x) + (z - k) * (P.at(k + 1, x) - P.at(k, x))
  end, function(j) return 1 + floor((j - 1) / n * 6) end)
  V.axes()
  o:stage(1)
  if K.bool(m.legend, true) then colorbar(C, V, S) end
  if K.bool(m.statement, false) then T.sentence(C, V.low, 6, ratio(P, C)) end
end
T.known.numHeatTable = "show;digits;blank;gaps;seed;row height;statement"
T.cmd.numHeatTable = function(_, m, C, a)
  local P, d, rows = readheat(a[1], "numHeatTable"), T.int(m.digits, 3, 0, 10), {}
  if P.n > 20 then warn("numHeatTable: hoechstens 20 Teile, sonst wird die Tabelle zu breit") return end
  local S = m.show and moments(P, m.show) or {}
  if not m.show then for k = 0, min(P.steps, 12) do S[k + 1] = k end end
  local head = { "$t$" }
  for i = 0, P.n do head[i + 2] = "$x_{" .. i .. "}$" end
  for i, k in ipairs(S) do
    rows[i] = { m_((T.short(k * P.dt, 6, C.lang))) }
    for j, v in ipairs(P.U[k]) do rows[i][j + 1] = m_(T.fixed(v, d, C.lang)) end
  end
  local _, low = T.table(C, m, head, rows, function(i, c) return c == 1 or S[i] == 0 end)
  if K.bool(m.statement, false) then T.sentence(C, low, #rows, ratio(P, C)) end
end
-- Rechenschema der Gitterpunkte
T.known.numStencil = "scale;labels"
T.cmd.numStencil = function(_, m, C, a)
  local w, o = K.trim(K.stripbraces(a[1])), C.o
  if w == "crank-nicolson" then w = "crank nicolson" end
  local q, names = R.num(m.scale, 1.3), K.bool(m.labels, true)
  local old, new
  if w == "explicit" then old, new = { -1, 0, 1 }, { 0 } elseif w == "implicit" then old, new = { 0 }, { -1, 0, 1 }
  elseif w == "crank nicolson" then old, new = { -1, 0, 1 }, { -1, 0, 1 }
  elseif w ~= "five point" then warn("numStencil: explicit, implicit, crank nicolson oder five point") return end
  if w == "five point" then
    for _, e in ipairs { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do o:line("num stencil line", { 0, 0 }, { e[1] * q, e[2] * q }) end
    for _, e in ipairs { { 1, 0, "right", "u_{i+1,j}" }, { -1, 0, "left", "u_{i-1,j}" }, { 0, 1, "above", "u_{i,j+1}" }, { 0, -1, "below", "u_{i,j-1}" } } do
      o:node("num stencil known", { e[1] * q, e[2] * q })
      if names then T.placed(C, "num stencil label", { e[1] * q, e[2] * q }, nil, e[3], 0.15, m_(e[4])) end
    end
    o:node("num stencil wanted", { 0, 0 })
    if names then T.placed(C, "num stencil label", { 0, 0 }, nil, "above right", 0.12, "$u_{i,j}$") end
    return
  end
  for _, i in ipairs(old) do o:line("num stencil line", { 0, 0 }, { i * q, 0 }) end
  for _, i in ipairs(new) do o:line("num stencil line", { 0, q }, { i * q, q }) end
  o:line("num stencil line", { 0, 0 }, { 0, q })
  local function text(i, s) return "$u_{i" .. (i == 0 and "" or i > 0 and "+1" or "-1") .. "}^{" .. s .. "}$" end
  for _, i in ipairs(old) do o:node("num stencil known", { i * q, 0 }) if names then T.placed(C, "num stencil label", { i * q, 0 }, nil, "below", 0.15, text(i, "k")) end end
  for _, i in ipairs(new) do o:node("num stencil wanted", { i * q, q }) if names then T.placed(C, "num stencil label", { i * q, q }, nil, "above", 0.15, text(i, "k+1")) end end
end

------------------------------------------------------------------------
-- Platte
------------------------------------------------------------------------
local platekeys = D.set("left;right;bottom;top;width;height;n;fixed;source;start;steps;omega;name")
local platewords = D.set("jacobi;gauss seidel;sor")
local function readplate(spec, what)
  if memo[spec] then return memo[spec] end
  local p = K.parse(spec)
  local P = { method = nil }
  for _, it in ipairs(p.order) do
    local w = it.k == "gauss-seidel" and "gauss seidel" or it.k
    if it.v == nil and platewords[w] then P.method = w elseif not platekeys[it.k] then warn(what .. ": Angabe '" .. it.raw .. "' unbekannt") end
  end
  P.w, P.h = max(1e-6, conv(p.map.width, 1)), max(1e-6, conv(p.map.height, 1))
  local n = T.int(p.map.n, 20, 2, 80)
  P.nx = n
  P.dx = P.w / n
  P.ny = max(2, floor(P.h / P.dx + 0.5))
  P.dy = P.h / P.ny
  local function side(k, l) local f = term(p.map[k], "0", what) return function(t) local v = f(t * l) return finite(v) and v or 0 end end
  local B = {}
  for u, v, x, y, z in tostring(p.map.fixed or ""):gmatch("%(%s*([^,()]+),([^,()]+),([^,()]+),([^,()]+),([^,()]+)%)") do B[#B + 1] = { conv(K.trim(u)), conv(K.trim(v)), conv(K.trim(x)), conv(K.trim(y)), conv(K.trim(z)) } end
  P.blocks = B
  local src
  if p.map.source then local t, err = M.parse(p.map.source, "x", "y") if t then src = M.compile(t) else warn(what .. ": " .. err) end end
  local e = 1e-9 * P.w
  P.u, P.change, P.count, P.F = W.plate { nx = P.nx, ny = P.ny, left = side("left", P.h), right = side("right", P.h), bottom = side("bottom", P.w), top = side("top", P.w),
    fixed = #B > 0 and function(i, j)
      local x, y = i * P.dx, j * P.dy
      for _, b in ipairs(B) do if x >= min(b[1], b[3]) - e and x <= max(b[1], b[3]) + e and y >= min(b[2], b[4]) - e and y <= max(b[2], b[4]) + e then return b[5] end end
    end or nil,
    source = src and function(i, j) local v = src(i * P.dx, j * P.dy) return finite(v) and v * P.dx ^ 2 or 0 end or nil,
    start = conv(p.map.start, 0), method = P.method or p.map.steps and "gauss seidel" or "sor", omega = p.map.omega and conv(p.map.omega), steps = p.map.steps and T.int(p.map.steps, 10, 1, 100000) or nil, tolerance = 1e-8 }
  function P.at(x, y)
    local s, t = max(0, min(P.nx, x / P.dx)), max(0, min(P.ny, y / P.dy))
    local i, j = min(P.nx - 1, floor(s)), min(P.ny - 1, floor(t))
    s, t = s - i, t - j
    local u = P.u
    return (1 - t) * ((1 - s) * u[j][i] + s * u[j][i + 1]) + t * ((1 - s) * u[j + 1][i] + s * u[j + 1][i + 1])
  end
  memo[spec] = P
  return P
end
T.known.numPlate = "width;height;ticks;y ticks;levels;colors;field;grid;legend;resolution;x label;y label"
T.cmd.numPlate = function(_, m, C, a)
  local P, o = readplate(a[1], "numPlate"), C.o
  local lo, hi = math.huge, -math.huge
  for j = 0, P.ny do for i = 0, P.nx do lo, hi = min(lo, P.u[j][i]), max(hi, P.u[j][i]) end end
  local S = scale(lo, hi)
  local V = T.frame(C, setmetatable({ range = "0:" .. P.h, domain = "0:" .. P.w, grid = "false" }, { __index = m }), 0, P.w, {}, { w = 5, square = true, defer = true, xname = m["x label"] and K.stripbraces(m["x label"]), yname = m["y label"] and K.stripbraces(m["y label"]) })
  if K.bool(m.colors, true) then
    local n = T.int(m.resolution, 40, 4, 120)
    cells(C, V, S, n, max(4, min(120, floor(n * V.h / V.w + 0.5))), P.at)
  end
  o:stage(2)
  if K.bool(m.grid, false) then
    for i = 0, P.nx do o:line("num grid", V:p(i * P.dx, 0), V:p(i * P.dx, P.h)) end
    for j = 0, P.ny do o:line("num grid", V:p(0, j * P.dy), V:p(P.w, j * P.dy)) end
  end
  local ls, Z = m.levels and numbers(m.levels) or { 9 }, {}
  if #ls > 1 then Z = ls else for i = 1, floor(ls[1] or 0) do Z[i] = lo + (hi - lo) * i / (floor(ls[1]) + 1) end end
  for _, z in ipairs(Z) do
    for _, l in ipairs(D.contour(function(x, y) return P.at(x, y) - z - 1e-9 * (hi - lo) end, 0, P.w, 0, P.h, 80, 80)) do T.curve(C, V, "num isotherm", l, l.closed) end
  end
  if K.bool(m.field, false) then                             -- Pfeile vom hohen zum niedrigen Wert
    o:stage(3)
    local st = 0.7
    local nx, ny, top, L = max(2, floor(V.w / st)), max(2, floor(V.h / st)), 1e-12, {}
    for i = 1, nx do
      for j = 1, ny do
        local x, y = P.w * (i - 0.5) / nx, P.h * (j - 0.5) / ny
        local u, v = -(P.at(x + P.dx, y) - P.at(x - P.dx, y)), -(P.at(x, y + P.dy) - P.at(x, y - P.dy)) * P.dx / P.dy
        L[#L + 1] = { x, y, u, v, sqrt(u * u + v * v) }
        top = max(top, L[#L][5])
      end
    end
    for _, e in ipairs(L) do
      if e[5] > 0.02 * top then
        local l = 0.55 * sqrt(e[5] / top) / e[5]
        local p = V:p(e[1], e[2])
        o:line("num flow arrow", { p[1] - e[3] * l / 2, p[2] - e[4] * l / 2 }, { p[1] + e[3] * l / 2, p[2] + e[4] * l / 2 })
      end
    end
  end
  o:stage(1)
  for _, b in ipairs(P.blocks) do local p, q = V:p(min(b[1], b[3]), min(b[2], b[4])), V:p(max(b[1], b[3]), max(b[2], b[4])) o:rect("num fixed block", p[1], p[2], q[1], q[2]) end
  local p, q = V:p(0, 0), V:p(P.w, P.h)
  o:rect("num plate border", p[1], p[2], q[1], q[2])
  V.axes()
  if K.bool(m.legend, true) and K.bool(m.colors, true) then colorbar(C, V, S) end
end
T.known.numPlateTable = "digits;blank;gaps;seed;cell width;row height;statement"
T.cmd.numPlateTable = function(_, m, C, a)
  local P, o, d = readplate(a[1], "numPlateTable"), C.o, T.int(m.digits, 2, 0, 10)
  if P.nx > 12 or P.ny > 24 then warn("numPlateTable: hoechstens 12 Teile in der Breite (n=..)") return end
  local s, w = {}, 0.8
  for j = 0, P.ny do s[j] = {} for i = 0, P.nx do s[j][i] = T.fixed(P.u[j][i], d, C.lang) w = max(w, T.texwidth(s[j][i]) + 0.3) end end
  w = R.num(m["cell width"], w)
  local h, count = R.num(m["row height"], 0.6), 0
  for j = 1, P.ny - 1 do for i = 1, P.nx - 1 do if not P.F[j][i] then count = count + 1 end end end
  local G, k = T.gapset(m, count), 0
  for j = P.ny, 0, -1 do
    for i = 0, P.nx do
      local x, y = i * w, (j - P.ny) * h
      local fixed = P.F[j][i]
      o:stage(fixed and 1 or 2)
      o:rect("num plate cell" .. (fixed and ",num plate edge" or ""), x, y - h, x + w, y)
      if not fixed then k = k + 1 end
      local hide = not fixed and G[k]
      if not hide or C.sol then o:node("num number" .. (hide and ",num solution" or ""), { x + w / 2, y - h / 2 }, m_(s[j][i])) end
    end
  end
  if K.bool(m.statement, false) then
    T.sentence(C, -(P.ny + 1) * h, 2, P.count .. T.say(C, P.count == 1 and " Schritt" or " Schritte", P.count == 1 and " step" or " steps") .. T.say(C, ", letzte Änderung höchstens $", ", last change at most $") .. T.errtex(P.change, C.lang) .. "$")
  end
end

------------------------------------------------------------------------
-- Finite Elemente im Stab: -u'' = f
------------------------------------------------------------------------
local femkeys = D.set("f;from;to;n;nodes;left;right;name")
local function readfem(spec, what)
  local key = "fem" .. spec
  if memo[key] then return memo[key] end
  local p = K.parse(spec)
  for _, it in ipairs(p.order) do if it.v == nil or not femkeys[it.k] then warn(what .. ": Angabe '" .. it.raw .. "' unbekannt") end end
  local P = {}
  P.f = term(p.map.f, "1", what)
  local x = numbers(p.map.nodes)
  if #x < 3 then
    local a, b, n = conv(p.map.from, 0), conv(p.map.to, 1), T.int(p.map.n, 4, 2, 200)
    x = {}
    for i = 0, n do x[i + 1] = a + (b - a) * i / n end
  end
  table.sort(x)
  P.x, P.left, P.right = x, conv(p.map.left, 0), conv(p.map.right, 0)
  P.u, P.A, P.b = W.fem(x, P.f, P.left, P.right)
  local fine = {}
  for i = 0, 400 do fine[i + 1] = x[1] + (x[#x] - x[1]) * i / 400 end
  P.fx, P.fu = fine, W.fem(fine, P.f, P.left, P.right)
  memo[key] = P
  return P
end
T.known.numFem = T.look .. ";hats;exact;points;labels;legend;names"
T.cmd.numFem = function(_, m, C, a)
  local P, o = readfem(a[1], "numFem"), C.o
  local ys = { 0 }
  for _, v in ipairs(P.fu) do ys[#ys + 1] = v end
  for _, v in ipairs(P.u) do ys[#ys + 1] = v end
  local x, n = P.x, #P.x
  local V = T.frame(C, m, x[1], x[n], ys, { w = 7, h = 4, yname = "$u$" })
  if K.bool(m.hats, true) then
    for i = 1, n do
      if abs(P.u[i]) > 1e-12 then
        o:stage(i)
        local Q = {}
        if i > 1 then Q[1] = { x[i - 1], 0 } end
        Q[#Q + 1] = { x[i], P.u[i] }
        if i < n then Q[#Q + 1] = { x[i + 1], 0 } end
        T.curve(C, V, "num hat", Q)
      end
    end
  end
  local L = {}
  if K.bool(m.exact, true) then
    local Q = {}
    for i, z in ipairs(P.fx) do Q[i] = { z, P.fu[i] } end
    o:stage(n + 1)
    T.curve(C, V, "num exact profile", Q)
    L[1] = { "num exact profile", T.say(C, "genau", "exact"), stage = n + 1 }
  end
  o:stage(n)
  local Q = {}
  for i = 1, n do Q[i] = { x[i], P.u[i] } end
  T.curve(C, V, "num element solution", Q)
  table.insert(L, 1, { "num element solution", T.say(C, "finite Elemente", "finite elements"), stage = n })
  if K.bool(m.hats, true) then L[#L + 1] = { "num hat", "$u_i\\,\\varphi_i$" } end
  for i = 1, n do
    if K.bool(m.points, true) then o:node("num point", V:p(x[i], P.u[i])) end
    o:coordinate(C.name .. "-" .. i - 1, V:p(x[i], P.u[i]))
    if K.bool(m.labels, false) then o:node("num iterate label, anchor=north", { V:p(x[i], 0)[1], V:p(0, V.oy)[2] - 0.35 }, "$x_{" .. i - 1 .. "}$") end
  end
  T.legends(C, V, m, L, true)
end
T.known.numHatFunctions = "width;height;labels;sum"
T.cmd.numHatFunctions = function(_, m, C, a)
  local x, o = numbers(a[1]), C.o
  if #x == 1 then local n = max(1, min(30, floor(x[1]))) x = {} for i = 0, n do x[i + 1] = i end end
  if #x < 2 then warn("numHatFunctions: Knoten angeben, zum Beispiel {0,1,2,4}") return end
  table.sort(x)
  local n = #x
  local V = T.view(x[1], x[n], 0, 1, 0, 0, R.num(m.width, 7), R.num(m.height, 1.8))
  o:line("num axis", V:p(x[1], 0), V:p(x[n], 0))
  for i = 1, n do
    o:stage(i)
    local Q = {}
    if i > 1 then Q[1] = { x[i - 1], 0 } end
    Q[#Q + 1] = { x[i], 1 }
    if i < n then Q[#Q + 1] = { x[i + 1], 0 } end
    T.curve(C, V, T.comparestyle(i), Q)
    local p = V:p(x[i], 0)
    o:line("num tick", { p[1], p[2] - 0.07 }, { p[1], p[2] + 0.07 })
    if K.bool(m.labels, true) then
      o:node("num tick label, anchor=north", { p[1], p[2] - 0.12 }, "$x_{" .. i - 1 .. "}$")
      o:node("num iterate label, anchor=south", { p[1], V.h + 0.05 }, "$\\varphi_{" .. i - 1 .. "}$")
    end
  end
  if K.bool(m.sum, false) then o:stage(n + 1) o:line("num exact profile", V:p(x[1], 1), V:p(x[n], 1)) end
end
T.textknown.numFemSystem = "digits;blank;gaps;seed;step;highlight"
T.texts.numFemSystem = function(a, m, C)
  local P, d = readfem(a[1], "numFemSystem"), T.int(m.digits, 4, 0, 10)
  local n = #P.A
  if n > 10 then warn("numFemSystem: hoechstens 10 innere Knoten") return "" end
  local G = T.gapset(m, n)
  local u, b, s = {}, {}, {}
  for i = 1, n do
    u[i], b[i] = { "u_{" .. i .. "}" }, { P.b[i] }
    local t, e = T.short(P.u[i + 1], d, C.lang)
    s[i] = "u_{" .. i .. "}" .. eq(e) .. (G[i] and "\\numgap{$" .. t .. "$}" or t)
  end
  return T.stacked(m, { { "", T.matrix(P.A, C, d) .. T.matrix(u, C, d) .. "=" .. T.matrix(b, C, d) }, { "", table.concat(s, ",\\quad ") } }, "4pt")
end

------------------------------------------------------------------------
-- Einzelne Werte
------------------------------------------------------------------------
function T.ispde(spec)
  local p = K.parse(spec)
  if p.map.u and not p.map.f then return "heat" end
  if (p.map.top or p.map.bottom or p.map.fixed) and not p.map.f then return "plate" end
end
function T.pdequantity(spec, what, C)
  local k, x, y = K.trim(what):match("^(%a+)%s*([%d%.%-]*)%s*([%d%.%-]*)$")
  if T.ispde(spec) == "heat" then
    local P = readheat(spec, "numValue")
    if k == "r" then return P.r elseif k == "temperature" then return P.at(P.steps, tonumber(x) or P.length / 2) end
  else
    local P = readplate(spec, "numValue")
    if k == "temperature" then return P.at(tonumber(x) or P.w / 2, tonumber(y) or P.h / 2) elseif k == "steps" then return P.count end
  end
  warn("numValue: Groesse '" .. what .. "' unbekannt")
  return 0
end
end
