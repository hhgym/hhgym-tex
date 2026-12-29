-- hhgym-waves-chaos.lua -- Bibliothek chaos: nichtlineare Schwingungen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Weitere Schwinger zu oscillator=: duffing, vanderpol, double pendulum. Die ersten beiden
-- haben o.osc wie die Schwinger der Bibliothek oscillations (acc, x, v, remake), dazu wd
-- (Kreisfrequenz des Antriebs, fuer den Poincare-Schnitt); das Doppelpendel zeichnet
-- \waveOscillator ueber o.osc.draw.
return function(T)
if T.oscillators and T.oscillators.duffing then return end
if not T.oscillators then require("hhgym-waves-oscillations")(T) end
if T.oscillators.duffing then return end
local K, D, R = T.K, T.D, T.R
local C, S = require("hhgym-waves-calc-chaos"), require("hhgym-waves-calc-oscillation")
local warn, num, fmt, quantity, sty = R.warn, R.num, K.fmt, T.quantity, T.sty
local pi, sin, cos, sqrt, abs = math.pi, math.sin, math.cos, math.sqrt, math.abs
local max, min, floor, ceil, huge = math.max, math.min, math.floor, math.ceil, math.huge
local make, cmd = T.oscillators, T.cmd

for k in pairs(D.set("linear;cubic;force;drive omega;nonlinearity;angles;velocities;lengths;masses")) do T.known[k] = true end

------------------------------------------------------------------------
-- 1. Schwinger
------------------------------------------------------------------------
local function none() return {} end
local function omega(m, default)
  if m["drive omega"] then return quantity(m["drive omega"], default) end
  if m["drive frequency"] then return 2 * pi * quantity(m["drive frequency"], 1) end
  return default
end
-- Objekt aus einer Bewegungsgleichung; w Kreisfrequenz fuer Zeiten in T
local function build(acc, x0, v0, w, e)
  local P = 2 * pi / w
  local s = S.numeric(acc, x0, v0, P / 200)
  local o = { kind = "oscillator", timeonly = true, w = w, A = max(abs(x0), 1), hx = 1, ht = P / 24, breaksx = none, breakst = none }
  function o.f(_, t) return s.x(t) end
  function o.vel(_, t) return s.v(t) end
  o.osc = { type = e.type, s = s, x = s.x, v = s.v, sc = 1, w0 = 1, d = e.d or 0, D = 0, wd = e.wd, acc = acc, energy = e.energy,
    par = e.par, remake = function(a, b) return build(acc, a, b, w, e) end }
  function o.values(key)
    if key == "lyapunov" then return T.lyapunov(o) end
    if e.values and e.values[key] then return e.values[key] end
    local q, at = key:match("^(%a*)%s*energy%s+at%s+(.+)$")
    if q and e.energy then
      local t = T.timeof(o, at)
      local a, b = e.energy(s.x(t), s.v(t))
      return q == "kinetic" and a or q == "potential" and b or a + b
    end
  end
  return o
end
function make.duffing(m)
  local a, b, d, F = quantity(m.linear, -1), quantity(m.cubic, 1), quantity(m.damping, 0.15), quantity(m.force, 0)
  local W = omega(m, 1.2)
  local ph = math.rad(num(m["drive phase"], 0))
  local function acc(x, v, t) return -2 * d * v - x * (a + b * x * x) + F * cos(W * t + ph) end
  local vals = { ["drive period"] = 2 * pi / W }
  if a < 0 and b > 0 then vals.well, vals.barrier = sqrt(-a / b), a * a / (4 * b) end
  return build(acc, quantity(m.amplitude, 1), quantity(m.velocity, 0), W, { type = "duffing", d = d, wd = F ~= 0 and W or nil, values = vals,
    par = { a = a, b = b, d = d, F = F },
    energy = function(x, v) return v * v / 2, a * x * x / 2 + b * x ^ 4 / 4 end })
end
function make.vanderpol(m)
  local mu, F = quantity(m.nonlinearity, 1), quantity(m.force, 0)
  local W = omega(m, 1)
  local function acc(x, v, t) return mu * (1 - x * x) * v - x + F * cos(W * t) end
  local w = W
  if F == 0 then       -- Periode des Grenzzyklus aus zwei Durchgaengen nach dem Einschwingen
    local s, t = S.numeric(acc, 2, 0, 0.02), 40 + 10 * mu
    local z, n = {}, 0
    while #z < 2 and n < 40000 do
      if s.x(t) < 0 and s.x(t + 0.02) >= 0 then
        z[#z + 1] = t + 0.02 * s.x(t) / (s.x(t) - s.x(t + 0.02))
      end
      t, n = t + 0.02, n + 1
    end
    if z[2] then w = 2 * pi / (z[2] - z[1]) end
  end
  return build(acc, quantity(m.amplitude, 0.1), quantity(m.velocity, 0), w, { type = "vanderpol", wd = F ~= 0 and W or nil })
end

make["double pendulum"] = function(m)
  local function two(v, a, b)
    local L = R.list(v, quantity)
    return L[1] or a, L[2] or L[1] or b
  end
  local a1, a2 = two(m.angles or m.angle, 120, 120)
  local w1, w2 = two(m.velocities, 0, 0)
  local l1, l2 = two(m.lengths, 1, 1)
  local m1, m2 = two(m.masses, 1, 1)
  local g, r = quantity(m.gravity, 9.81), pi / 180
  local d = quantity(m.damping, 0)
  local p = C.double({ l1 = l1, l2 = l2, m1 = m1, m2 = m2, g = g, d = d, a1 = a1 * r, a2 = a2 * r, w1 = w1 * r, w2 = w2 * r })
  local w = sqrt(g / l1)
  local function part(i)
    local o = { kind = "oscillator", timeonly = true, w = w, A = 180, hx = 1, ht = 2 * pi / w / 40, breaksx = none, breakst = none }
    function o.f(_, t) return (select(i, p.state(t))) / r end
    return o
  end
  local o = part(1)
  o.members = { part(1), part(2) }
  local function xy(t)
    local a, b = p.state(t)
    return l1 * sin(a), -l1 * cos(a), l1 * sin(a) + l2 * sin(b), -l1 * cos(a) - l2 * cos(b)
  end
  o.osc = { type = "double", d = d, w0 = w, sc = 1 / r, double = p, xy = xy,
    energyat = function(t) return p.energy(p.state(t)) end }
  function o.osc.draw(q)
    local out = T.out
    local m2_, rest = D.split(q.opts, D.set(T.common .. "times;center;length;size;trail;trail colors;trail steps;support;path;label;rest;scale;solution"))
    local z = num(m2_.length, 3) / (l1 + l2)
    local size = num(m2_.size, 0.3)
    local conv = function(v, e) return T.timeof(o, v, e) end
    local now = conv(m2_.time, 0)
    out:open("shift={" .. out:co(R.point(m2_.center) or { 0, 0 }) .. "},x=1cm,y=1cm")
    if m2_.path then
      for _, rr in ipairs({ l1, l1 + l2 }) do out:emit("\\draw[wave path] (0,0) circle[radius=" .. fmt(z * rr) .. "];") end
    end
    if m2_.rest then out:line("wave rest line", { 0, 0 }, { 0, -z * (l1 + l2) - 0.3 }) end
    if m2_.trail then
      -- Bahn der unteren Masse; im Lauf der Zeit kraeftiger
      local a, b = 0, now
      if m2_.trail ~= true then a, b = R.range(m2_.trail, conv) end
      if a and b > a then
        local n = min(20000, max(8, ceil((b - a) * w / (2 * pi) * 60)))
        local parts = m2_["trail colors"] == nil and 1 or max(1, floor(num(m2_["trail colors"], 20)))
        for k = 1, parts do
          local L = {}
          for i = floor((k - 1) * n / parts), floor(k * n / parts) do
            local _, _, x, y = xy(a + (b - a) * i / n)
            L[#L + 1] = { z * x, z * y }
          end
          out:poly("wave trail" .. (parts > 1 and ",draw opacity=" .. fmt(0.1 + 0.9 * k / parts, 2) or ""), L)
        end
      end
    end
    local function one(t)
      local x1, y1, x2, y2 = xy(t)
      local a, b = { z * x1, z * y1 }, { z * x2, z * y2 }
      out:line("wave string,wave rod line", { 0, 0 }, a)
      out:line("wave string,wave rod line", a, b)
      out:node("wave pivot", { 0, 0 })
      for i, e in ipairs({ a, b }) do
        local s = size * ((i == 1 and m1 or m2) / max(m1, m2)) ^ (1 / 3)
        out:node(sty("wave bob,minimum size=" .. fmt(s) .. "cm", rest), e)
      end
      return a, b
    end
    if m2_.times then
      out:emit("\\begin{scope}[wave ghost]")
      for _, t in ipairs(R.list(m2_.times, conv)) do one(t) end
      out:emit("\\end{scope}")
    end
    local a, b = one(now)
    if K.bool(m2_.support, true) then
      out:rect("wave support", -0.5, 0.05, 0.5, 0.23)
      out:line("wave support line", { -0.5, 0.05 }, { 0.5, 0.05 })
    end
    out:coordinate("mass-1", a) out:coordinate("mass-2", b) out:coordinate("mass", b)
    out:close()
  end
  function o.values(key)
    if key == "lyapunov" then return p.lyapunov(200 / w * 2 * pi) end
    local n = { ["angle 1"] = 1, ["angle 2"] = 2 }
    local q, at = key:match("^(.-)%s+at%s+(.+)$")
    if q and (n[q] or q == "energy") then
      local t = T.timeof(o, at)
      if n[q] then return (select(n[q], p.state(t))) / r end
      local a, b = p.energy(p.state(t))
      return a + b
    end
  end
  return o
end

function T.lyapunov(o)
  local c = o.osc
  if not (c and c.acc) then return end
  return C.lyapunov({ acc = c.acc, x0 = c.x(0), v0 = c.v(0), period = c.wd and 2 * pi / c.wd or 2 * pi / (o.w or 1) })
end

------------------------------------------------------------------------
-- 2. Poincare-Schnitt, Bifurkation
------------------------------------------------------------------------
-- Punkte in einem Pfad: Strecken der Laenge 0 mit runden Enden
local function dots(style, L)
  local s = {}
  for i, p in ipairs(L) do
    T.out:track(p[1], p[2])
    s[i] = "\\wvD{" .. fmt(p[1], 4) .. "}{" .. fmt(p[2], 4) .. "}" .. (i % 6 == 0 and "%\n" or "")
  end
  if #s > 0 then T.out:path(style, table.concat(s)) end
end
local function wrapped(c, x)       -- Winkel des Pendels in -180..180 Grad
  if c.type == "pendulum" or c.type == "double" then return (x + pi) % (2 * pi) - pi end
  return x
end
local function driven(o)
  local c = o.osc
  if not (c and c.acc and c.wd) or c.type == "pendulum" and c.D == 0 then return nil end
  return 2 * pi / c.wd
end
local function names(s)
  local L = K.splittop(s)
  if L[1] and L[1]:match("^%s*[%a ]+=") then return { s } end
  for i, n in ipairs(L) do L[i] = K.stripbraces(K.trim(n)) end
  return L
end
local K_poi = D.set(T.common .. "count;skip;phase;starts;size;steps")
function cmd.poincare(q)
  local m, rest = D.split(q.opts, K_poi)
  local list = names(q.args[1])
  local objs = {}
  for _, n in ipairs(list) do objs[#objs + 1] = T.lookup(q.defs, n, #q.defs) end
  local count, skip = max(1, floor(num(m.count, 1500))), max(0, floor(num(m.skip, 50)))
  if m.starts and #objs == 1 and objs[1].osc and objs[1].osc.remake then
    local c = objs[1].osc
    objs = {}
    for i, p in ipairs(R.points(m.starts, quantity)) do objs[i] = c.remake(p[1] / c.sc, (p[2] or 0) * c.w0 / c.sc) end
  end
  for i, o in ipairs(objs) do
    local c, L = o.osc, nil
    local P = driven(o)
    if c and c.double then L = c.double.section({ count = count, skip = m.skip and skip or 0 })
    elseif P then
      L = C.strobe({ acc = c.acc, x0 = c.x(0), v0 = c.v(0), period = P, phase = num(m.phase, 0) / 360, skip = skip, count = count,
        steps = max(20, floor(num(m.steps, 100))) })
    else warn("\\wavePoincare braucht einen angetriebenen Schwinger oder ein Doppelpendel") return end
    for _, p in ipairs(L) do p[1], p[2] = c.sc * wrapped(c, p[1]), c.sc * p[2] / c.w0 end
    dots(sty("wave poincare" .. (#objs > 1 and "," .. T.member(i) .. ",solid" or ""), (m.size and "line width=" .. m.size .. "," or "") .. rest), L)
  end
end

local function specof(defs, name)
  for i = #defs, 1, -1 do if K.trim(defs[i][1]) == K.trim(name) then return defs[i][2] end end
  return name
end
local K_bif = D.set(T.common .. "parameter;range;steps;count;skip;phase;size;follow;y domain")
function cmd.bifurcation(q)
  local m, rest = D.split(q.opts, K_bif)
  local spec, par = specof(q.defs, K.stripbraces(q.args[1])), m.parameter or "force"
  local a, b = R.range(m.range, quantity)
  if not a then a, b = q.a or 0, q.b or 1 end
  local ya, yb = R.range(m["y domain"], quantity)
  local n, count, skip = max(2, floor(num(m.steps, 240))), max(1, floor(num(m.count, 60))), floor(num(m.skip, 100))
  if n * (count + skip) > 400000 then warn("Bifurkation: zu viele Punkte (steps, count, skip verkleinern)") return end
  local L, x, v = {}, nil, nil
  for i = 0, n do
    local z = a + (b - a) * i / n
    local o = T.lookup(q.defs, spec .. "," .. par .. "=" .. fmt(z, 12), #q.defs)
    local P = o and driven(o)
    if P then
      local c = o.osc
      local pts, x2, v2 = C.strobe({ acc = c.acc, x0 = m.follow and x or c.x(0), v0 = m.follow and v or c.v(0), period = P,
        phase = num(m.phase, 0) / 360, skip = skip, count = count, steps = 60 })
      x, v = x2, v2
      local seen = {}
      for _, p in ipairs(pts) do
        local y = c.sc * wrapped(c, p[1])
        local key = floor(y * 400 / (c.sc > 1 and 60 or 1) + 0.5)      -- deckungsgleiche Punkte nur einmal
        if not seen[key] and (not ya or y >= ya and y <= yb) then seen[key] = true L[#L + 1] = { z, y } end
      end
    elseif z ~= 0 then warn("\\waveBifurcation braucht einen angetriebenen Schwinger") return end
  end
  dots(sty("wave bifurcation", (m.size and "line width=" .. m.size .. "," or "") .. rest), L)
end

-- Abstand zweier Bewegungen im Phasenraum, Zehnerlogarithmus
local K_sep = D.set(T.common .. "slope")
function cmd.separation(q)
  local m, rest = D.split(q.opts, K_sep)
  local L = {}
  for _, n in ipairs(names(q.args[1])) do L[#L + 1] = T.lookup(q.defs, n, #q.defs) end
  if #L < 2 then warn("\\waveSeparation braucht zwei Schwinger") return end
  local function state(o)
    local c = o.osc
    if c.double then return function(t) return { c.double.state(t) } end end
    return function(t) return { c.x(t), c.v(t) / c.w0 } end
  end
  local f, g = state(L[1]), state(L[2])
  local V = T.viewof(q, m, L[1])
  local n = min(3000, max(60, ceil((V.b - V.a) / L[1].ht)))
  local P = {}
  for i = 0, n do
    local t = V.a + (V.b - V.a) * i / n
    local a, b, s = f(t), g(t), 0
    for k = 1, #a do s = s + (a[k] - b[k]) ^ 2 end
    P[i + 1] = { t, math.log(max(1e-16, sqrt(s)), 10) }
  end
  T.out:poly(sty("wave separation", rest), P)
  if m.slope then           -- Gerade mit dem Ljapunow-Exponenten
    local y = L[1].values and L[1].values("lyapunov")
    if y then
      local top = -huge
      for _, p in ipairs(P) do top = max(top, p[2]) end
      local b = min(V.b, V.a + max(0, top - P[1][2]) / max(1e-9, y / math.log(10)))
      T.out:line("wave separation slope", P[1], { b, P[1][2] + (b - V.a) * y / math.log(10) })
    end
  end
end

-- Resonanzkurve des Duffing-Schwingers
local K_bent = D.set(T.common .. "backbone;max;labels;unstable;jumps")
function cmd.bent(q)
  local m, rest = D.split(q.opts, K_bent)
  local out = T.out
  local xa, xb = q.a or 0, q.b or 3
  if m.domain then xa, xb = R.range(m.domain, quantity) end
  for i, s in ipairs(names(q.args[1])) do
    local o = T.lookup(q.defs, s, #q.defs)
    local p = o and o.osc and o.osc.par
    if not p or p.a <= 0 then warn("\\waveBentResonance braucht oscillator=duffing mit linear > 0") return end
    local top = num(m.max, max(1, 1.02 * p.F / (2 * max(p.d, 1e-3) * sqrt(p.a))))
    local lo, hi = C.backbone({ a = p.a, b = p.b, d = p.d, F = p.F, top = top, n = 1500 })
    -- unterer Ast aufwaerts, oberer abwaerts: ein Zug, in stabile und instabile Stuecke geteilt
    local L = {}
    for _, e in ipairs(lo) do L[#L + 1] = e end
    for j = #hi, 1, -1 do L[#L + 1] = hi[j] end
    local cur = {}
    local function flush(stable)
      if #cur > 1 and (stable or K.bool(m.unstable, true)) then
        out:poly(sty(T.member(i) .. (stable and "" or ",wave unstable"), rest), cur)
      end
    end
    local st
    for _, e in ipairs(L) do
      if e[1] >= xa and e[1] <= xb then
        if st ~= nil and e[3] ~= st then
          cur[#cur + 1] = { e[1], e[2] }
          flush(st) cur = {}
          if m.jumps then        -- Sprung am Umkehrpunkt auf den anderen stabilen Ast
            local best
            for _, z in ipairs(L) do
              if z[3] and abs(z[2] - e[2]) > 0.05 * top and (not best or abs(z[1] - e[1]) < abs(best[1] - e[1])) then best = z end
            end
            if best and abs(best[1] - e[1]) < 0.02 * (xb - xa) then out:line("wave jump", { e[1], e[2] }, { e[1], best[2] }) end
          end
        end
        cur[#cur + 1] = { e[1], e[2] }
        st = e[3]
      elseif #cur > 0 then flush(st) cur, st = {}, nil end
    end
    flush(st)
    if m.backbone and i == 1 then
      local P = {}
      for j = 0, 60 do
        local A = top * j / 60
        local z = p.a + 0.75 * p.b * A * A
        if z > 0 and sqrt(z) >= xa and sqrt(z) <= xb then P[#P + 1] = { sqrt(z), A } end
      end
      out:poly("wave backbone", P)
    end
  end
end
end
