-- hhgym-waves-oscillations.lua -- Bibliothek oscillations: Pendel, Resonanz, Phasenraum
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Schwinger sind Objekte wie die Wellen des Kerns: f(x,t) haengt nur von t ab
-- (timeonly), damit zeichnen auch \drawwave, \wavePoint, \waveMeasure usw. sie.
-- o.osc enthaelt die Mechanik: x(t), v(t) im Bogenmass bzw. in Laengeneinheiten,
-- sc Faktor zur Ausgabe (Pendel: Grad), w0, d, energy(x,v) -> kin, pot, remake(x0,v0)
return function(T)
if T.kinds.oscillator then return end
local K, D, W, R = T.K, T.D, T.W, T.R
local S = require("hhgym-waves-calc-oscillation")
local N = require("hhgym-cas-num")
local warn, num, fmt, quantity, sty = R.warn, R.num, K.fmt, T.quantity, T.sty
local pi, abs, sqrt, sin, cos = math.pi, math.abs, math.sqrt, math.sin, math.cos
local floor, min, max = math.floor, math.min, math.max

for k in pairs(D.set("oscillator;mass;stiffness;length;gravity;angle;velocity;damping ratio;quality;friction;" ..
  "drive;drive frequency;drive phase;count;coupling;layout;displacements;mode;acceleration;member;number")) do
  T.known[k] = true
end

------------------------------------------------------------------------
-- 1. Schwinger
------------------------------------------------------------------------
-- Objekt fuer den Kern aus x(t), v(t)
local function object(s, sc, ht)
  local o = { kind = "oscillator", timeonly = true, w = s.w, hx = 1, ht = ht }
  function o.f(_, t) return sc * s.x(t) end
  function o.vel(_, t) return sc * s.v(t) end
  if s.psi then function o.psi(_, t) local a, b = s.psi(t) return sc * a, sc * b end end
  if s.envelope then o.env = function(t) return sc * s.envelope(t) end end
  function o.breaksx() return {} end
  function o.breakst() return s.stop and { s.stop } or {} end
  return o
end

local function frequency(m, default)
  local f = quantity(m.frequency)
  if not f and m.period then f = 1 / quantity(m.period, 1) end
  return f and 2 * pi * f or default
end
local function damping(m, w0)
  if m["damping ratio"] then return num(m["damping ratio"], 0) * w0 end
  if m.quality then return w0 / (2 * num(m.quality, 1)) end
  return quantity(m.damping, 0)
end

local make = {}
T.oscillators = make           -- weitere Arten: Bibliothek chaos
local function single(m, pendulum)
  local sc = pendulum and 180 / pi or 1
  local mass, k, L, g = quantity(m.mass, 1), quantity(m.stiffness), quantity(m.length, 1), quantity(m.gravity, 9.81)
  local w0
  if pendulum then
    w0 = frequency(m)
    if w0 then L = g / w0 ^ 2 else w0 = sqrt(g / L) end
  else
    w0 = frequency(m)
    if k and not w0 then w0 = sqrt(k / mass) end
    w0 = w0 or 2 * pi
    k = mass * w0 ^ 2
  end
  local x0 = quantity(pendulum and m.angle or m.amplitude, pendulum and quantity(m.amplitude, 20) or 1) / sc
  local v0 = quantity(m.velocity, 0) / sc
  local d = damping(m, w0)
  local D_ = quantity(m.drive, 0) / sc
  local wd = quantity(m["drive frequency"])
  wd = wd and 2 * pi * wd or w0
  local ph = math.rad(num(m["drive phase"], 0))
  local fr = quantity(m.friction, 0) / sc
  local function solve(a, b)
    local p = { w0 = w0, d = d, x0 = a, v0 = b, a = D_ * w0 ^ 2, wd = wd, phid = ph }
    if pendulum then
      if fr ~= 0 then warn("friction gibt es nur fuer oscillator=spring") end
      return S.pendulum(p)
    end
    if fr > 0 then
      if d ~= 0 or D_ ~= 0 or b ~= 0 then warn("friction rechnet ohne damping, drive und velocity") end
      return S.friction({ w0 = w0, ar = fr * w0 ^ 2, x0 = a })
    end
    return S.linear(p)
  end
  local function build(a, b)
    local s = solve(a, b)
    local o = object(s, sc, 2 * pi / max(w0, D_ ~= 0 and wd or 0) / (pendulum and 24 or 16))
    o.A = abs(a) * sc
    o.osc = { type = pendulum and "pendulum" or "spring", s = s, x = s.x, v = s.v, sc = sc, w0 = w0, d = d,
      m = mass, L = L, g = g, D = D_, wd = wd, ph = ph, free = d == 0 and D_ == 0 and fr == 0, remake = build,
      energy = function(x, v)
        if pendulum then return mass * L ^ 2 * v ^ 2 / 2, mass * g * L * (1 - cos(x)) end
        return mass * v ^ 2 / 2, k * x ^ 2 / 2
      end,
      acc = function(x, v, t)
        return -w0 ^ 2 * (pendulum and sin(x) or x) - 2 * d * v + D_ * w0 ^ 2 * cos(wd * t + ph)
      end }
    return o
  end
  local o = build(x0, v0)
  local val = {
    ["natural frequency"] = function() return w0 / (2 * pi) end,
    ["natural period"] = function() return 2 * pi / w0 end,
    ["resonance frequency"] = function() return S.resonance(w0, d) / (2 * pi) end,
    ["damping ratio"] = function() return d / w0 end,
    quality = function() return d > 0 and w0 / (2 * d) or math.huge end,
    decrement = function() return o.w and D_ == 0 and 2 * pi * d / o.w or nil end,
    ["steady amplitude"] = function() return D_ * w0 ^ 2 * (S.response(w0, d, wd)) * sc end,
    ["phase lag"] = function() local _, l = S.response(w0, d, wd) return math.deg(l) end,
    mass = function() return mass end, stiffness = function() return k end,
    length = function() return pendulum and L or nil end,
    ["time constant"] = function() return d > 0 and 1 / d or math.huge end,
  }
  function o.values(key)
    if val[key] then return val[key]() end
    local q, at = key:match("^(%a*)%s*energy%s+at%s+(.+)$")
    if key == "energy" then q, at = "", "0" end
    if q then
      local t = T.timeof(o, at)
      local a, b = o.osc.energy(o.osc.x(t), o.osc.v(t))
      if q == "kinetic" then return a elseif q == "potential" then return b end
      return a + b
    end
  end
  return o
end
function make.spring(m) return single(m, false) end
function make.pendulum(m) return single(m, true) end

-- eigene Bewegungsgleichung x'' = acceleration(x, v, t)
function make.custom(m)
  local F = R.fun(m.acceleration or "-x", "x,v,t")
  local w = frequency(m)
  local wd = quantity(m["drive frequency"])       -- fuer den Poincare-Schnitt (Bibliothek chaos)
  wd = wd and 2 * pi * wd
  local h = quantity(m.step, 0.01)
  local function build(a, b)
    local s = S.numeric(F, a, b, h)
    s.w = w
    local o = object(s, 1, 12 * h)
    o.A = abs(a)
    o.osc = { type = "spring", s = s, x = s.x, v = s.v, sc = 1, w0 = w or 1, d = 0, D = 0, wd = wd, acc = F, remake = build }
    return o
  end
  return build(quantity(m.amplitude, 1), quantity(m.velocity, 0))
end

-- n gleiche Schwinger mit Kopplung zwischen Nachbarn
function make.coupled(m)
  local n = max(2, min(12, floor(num(m.count, 2))))
  local chain = m.layout == "springs"
  local mass, k = quantity(m.mass, 1), quantity(m.stiffness)
  local w0 = frequency(m, k and sqrt(k / mass) or 2 * pi)
  -- Kopplung: Federhaerte, ohne stiffness als Vielfaches der eigenen Rueckstellung
  local c = quantity(m.coupling, chain and (k or 1) or 0.1 * (k or 1))
  c = k and c / mass or c * w0 ^ 2
  local M = {}
  for i = 1, n do
    M[i] = {}
    for j = 1, n do M[i][j] = 0 end
  end
  for i = 1, n do
    if not chain or i == 1 or i == n then M[i][i] = M[i][i] + w0 ^ 2 end
    if i < n then
      M[i][i], M[i + 1][i + 1] = M[i][i] + c, M[i + 1][i + 1] + c
      M[i][i + 1], M[i + 1][i] = -c, -c
    end
  end
  local A = quantity(m.amplitude, 1)
  local x0 = {}
  if m.mode then
    local e = require("hhgym-cas-matrix").eigen(M)[max(1, min(n, floor(num(m.mode, 1))))].vec
    local top = 0
    for i = 1, n do top = max(top, abs(e[i])) end
    for i = 1, n do x0[i] = A * e[i] / top end
  elseif m.displacements then
    for i, v in ipairs(R.list(m.displacements, quantity)) do x0[i] = v end
  else x0[1] = A end
  for i = 1, n do x0[i] = x0[i] or 0 end
  local d = damping(m, w0)
  local L, modes = S.coupled({ K = M, d = d, x0 = x0 })
  -- Kreisfrequenz fuer Angaben in T: die Eigenschwingung, wenn nur eine angeregt ist,
  -- sonst das Mittel der angeregten
  local sum, cnt, wmax = 0, 0, 0
  for _, e in ipairs(modes) do
    if e.weight > 1e-9 then sum, cnt = sum + (e.wd or e.w), cnt + 1 end
    wmax = max(wmax, e.w)
  end
  local list = {}
  for i, s in ipairs(L) do
    s.w = cnt > 0 and sum / cnt or w0
    list[i] = object(s, 1, 2 * pi / wmax / 16)
    list[i].A = A
  end
  local o = object(L[1], 1, 2 * pi / wmax / 16)
  o.A, o.members = A, list
  o.osc = { type = "coupled", chain = chain, n = n, w0 = w0, d = d, sc = 1, list = L, modes = modes, free = d == 0,
    energyat = function(t)
      local a, b = 0, 0
      for i = 1, n do
        a = a + mass * L[i].v(t) ^ 2 / 2
        for j = 1, n do b = b + mass * M[i][j] * L[i].x(t) * L[j].x(t) / 2 end
      end
      return a, b
    end }
  function o.values(key)
    local j = tonumber(key:match("^mode frequency%s+(%d+)$"))
    if j and modes[j] then return modes[j].w / (2 * pi) end
    j = tonumber(key:match("^mode period%s+(%d+)$"))
    if j and modes[j] then return 2 * pi / modes[j].w end
    local df = (modes[2].w - modes[1].w) / (2 * pi)
    if key == "beat frequency" then return df elseif key == "beat period" then return df > 0 and 1 / df or nil end
    if key == "natural frequency" then return w0 / (2 * pi) end
  end
  return o
end

function T.kinds.oscillator(m)
  local kind = m.oscillator == true and "spring" or m.oscillator
  if not make[kind] then warn("Schwinger '" .. tostring(kind) .. "' unbekannt") return nil end
  return make[kind](m)
end
-- einzelner Schwinger einer Kette
function T.kinds.member(m, defs, upto)
  local o = T.lookup(defs, m.member, upto)
  if not o then return nil end
  local i = floor(num(m.number, 1))
  if not (o.members and o.members[i]) then warn("Teil " .. i .. " von '" .. m.member .. "' gibt es nicht") return nil end
  return o.members[i]
end

------------------------------------------------------------------------
-- 2. Zeichnen
------------------------------------------------------------------------
local cmd = T.cmd
-- Schraubenfeder von p nach q
local function spring(out, style, p, q, o)
  local dx, dy = q[1] - p[1], q[2] - p[2]
  local L = sqrt(dx * dx + dy * dy)
  if L < 1e-6 then return end
  local ux, uy = dx / L, dy / L
  local r, n = o.width / 2, o.coils
  local lead = min(o.lead, 0.3 * L)
  local function at(s, h) return { p[1] + s * ux - h * uy, p[2] + s * uy + h * ux } end
  if o.zigzag then
    local pts = { at(0, 0), at(lead, 0) }
    local st = (L - 2 * lead) / (2 * n)
    for i = 1, 2 * n do pts[#pts + 1] = at(lead + (i - 0.5) * st, i % 2 == 1 and r or -r) end
    pts[#pts + 1], pts[#pts + 2] = at(L - lead, 0), at(L, 0)
    out:poly(style, pts)
    return
  end
  -- Windungen schraeg von der Seite: Laengsanteil b(1 - cos), Queranteil r sin
  local b, U = 0.4 * r, 2 * pi * n
  local g = (L - 2 * lead) / U
  local run = { at(0, 0), at(lead, 0) }
  local m = 8 * n
  local h = U / m
  local function P(a) return at(lead + g * a + b * (1 - cos(a)), r * sin(a)) end
  local function dP(a)
    local s, l = g + b * sin(a), r * cos(a)
    return { s * ux - l * uy, s * uy + l * ux }
  end
  for i = 1, m do
    local a0, a1 = (i - 1) * h, i * h
    local p0, p1, d0, d1 = P(a0), P(a1), dP(a0), dP(a1)
    run[#run + 1] = { p0[1] + h / 3 * d0[1], p0[2] + h / 3 * d0[2], p1[1] - h / 3 * d1[1], p1[2] - h / 3 * d1[2], p1[1], p1[2] }
  end
  run[#run + 1] = at(L, 0)
  out:run(style, run)
end
local springkeys = "coils;width;lead;zigzag"
local function springopts(m, coils, width)
  return { coils = max(1, floor(num(m.coils, coils or 9))), width = num(m.width, width or 0.36), lead = num(m.lead, 0.15),
    zigzag = m.zigzag }
end
function cmd.spring(q)
  local out = T.out
  local m, rest = D.split(q.opts, D.set(springkeys .. ";solution"))
  local p = R.points(q.args[1], quantity)
  if #p < 2 then warn("\\waveSpring braucht zwei Punkte") return end
  spring(out, sty("wave spring", rest), p[1], p[2], springopts(m))
end

-- schraffierter Halter; Seite: Richtung der Schraffur
local function support(out, x1, y1, x2, y2, nx, ny)
  local h = 0.18
  out:rect("wave support", min(x1, x2) + min(0, nx * h), min(y1, y2) + min(0, ny * h),
    max(x1, x2) + max(0, nx * h), max(y1, y2) + max(0, ny * h))
  out:line("wave support line", { x1, y1 }, { x2, y2 })
end
local function arrow(out, style, p, d, label, pos)
  if sqrt(d[1] ^ 2 + d[2] ^ 2) < 0.04 then return end
  out:line(style, p, { p[1] + d[1], p[2] + d[2] })
  if label then out:node("wave label," .. (pos or "right"), { p[1] + d[1], p[2] + d[2] }, label) end
end

local K_osc = D.set(T.common .. springkeys .. ";times;sep;center;length;size;orientation;velocity;forces;displacement;" ..
  "angle;rest;project;trace;label;labels;support;path;scale;spacing;floor")
function cmd.oscillator(q)
  local out = T.out
  local o = T.get(q)
  if not o then return end
  local m, rest = D.split(q.opts, K_osc)
  local c = o.osc
  if not c then warn("\\waveOscillator braucht einen Schwinger (oscillator=...)") return end
  if c.draw then return c.draw(q) end
  if c.type ~= "spring" and c.type ~= "pendulum" and c.type ~= "coupled" then
    warn("\\waveOscillator: fuer diesen Schwinger gibt es kein Bild") return end
  local z = quantity(m.scale, 1)
  local size = num(m.size, c.type == "pendulum" and 0.36 or c.type == "coupled" and 0.36 or 0.6)
  local center = R.point(m.center) or { 0, 0 }
  local conv = function(v, d) return T.timeof(o, v, d) end
  local times = m.times and R.list(m.times, conv)
  local now = conv(m.time, 0)
  local on = function(k) return m[k] ~= nil and K.bool(m[k], true) end
  local showsup = K.bool(m.support, true)
  local down = m.orientation ~= "right"

  local draw
  if c.type == "spring" then
    local L = quantity(m.length, down and 2.2 or 2.4)
    local so = springopts(m)
    out:open("shift={" .. out:co(center) .. "},wave square units")
    local function pt(s, h) return down and { h, s } or { s, h } end      -- s Auslenkung, h quer
    function draw(t, dx, ghost)
      local x = z * c.x(t)
      local e = z * c.D * cos(c.wd * t + c.ph)          -- Erreger
      local far = down and L + size / 2 or -(L + size / 2)
      local a, b = pt(far + (c.D ~= 0 and e or 0), dx), pt(x + (down and size / 2 or -size / 2), dx)
      if showsup then
        local w = 0.45
        if c.D ~= 0 then
          out:rect("wave exciter", a[1] - (down and w or 0.12), a[2] - (down and 0 or w), a[1] + (down and w or 0), a[2] + (down and 0.12 or w))
        elseif down then support(out, dx - w, far, dx + w, far, 0, 1)
        else support(out, far, dx - w, far, dx + w, -1, 0) end
      end
      if on("rest") then
        local r1, r2 = pt(0, dx - 0.55), pt(0, dx + 0.55)
        out:line("wave rest line", r1, r2)
      end
      spring(out, "wave spring", a, b, so)
      local p = pt(x, dx)
      out:rect(sty("wave mass", rest), p[1] - size / 2, p[2] - size / 2, p[1] + size / 2, p[2] + size / 2)
      if m.label then out:node("inner sep=0pt,font=\\small", p, m.label) end
      if ghost then return p end
      if on("floor") and not down then
        support(out, far, -size / 2, 1.2 * L, -size / 2, 0, -1)
      end
      local side = size / 2 + 0.12
      if on("displacement") then
        out:line("wave displacement", pt(0, dx + side), pt(x, dx + side))
        out:node("wave label," .. (down and "right" or "above"), pt(x / 2, dx + side), "$y$")
      end
      if on("velocity") then arrow(out, "wave velocity", pt(x, dx - side), pt(z * c.v(t) / c.w0, 0), "$v$", down and "left" or "below") end
      if on("forces") then 
        local F = e - x             -- ab dem Rand des Koerpers
        arrow(out, "wave force", pt(x + (F < 0 and -size / 2 or size / 2), dx), pt(F, 0), "$F$", down and "right" or "above")
      end
      return p
    end
  elseif c.type == "pendulum" then
    local L = num(m.length, 3)
    local w0 = c.w0
    out:open("shift={" .. out:co(center) .. "},x=1cm,y=1cm")
    if showsup then support(out, -0.6, 0, 0.6, 0, 0, 1) end
    if on("rest") or on("angle") then out:line("wave rest line", { 0, 0 }, { 0, -L - 0.3 }) end
    if on("path") then
      local top = 0
      for i = 0, 200 do top = max(top, abs(c.x(i / 100 * 2 * pi / (o.w or w0)))) end
      top = min(top, pi)
      out:param("wave path", function(a) return L * sin(a), -L * cos(a) end,
        function(a) return L * cos(a), L * sin(a) end, -top, top, max(4, math.ceil(top * 8)))
    end
    function draw(t, dx, ghost)
      local a = c.x(t)
      local p = { dx + L * sin(a), -L * cos(a) }
      if dx ~= 0 and showsup then support(out, dx - 0.6, 0, dx + 0.6, 0, 0, 1) end
      out:line("wave string", { dx, 0 }, p)
      out:node("wave pivot", { dx, 0 })
      if not ghost then
        local tx, ty = cos(a), sin(a)
        if on("angle") and abs(a) > 0.02 then
          local r = min(1, 0.4 * L)
          out:param("draw,wave angle", function(s) return dx + r * sin(s), -r * cos(s) end,
            function(s) return r * cos(s), r * sin(s) end, 0, a, max(2, math.ceil(abs(a) * 3)))
          local h = a / 2
          out:node("inner sep=1pt,font=\\small", { dx + 1.3 * r * sin(h), -1.3 * r * cos(h) },
            type(m.angle) == "string" and m.angle ~= "true" and m.angle or "$\\varphi$")
        end
        if on("forces") then
          local G = 1.1
          local ft, fr = -G * sin(a), G * cos(a)
          local A, B = { ft * tx, ft * ty }, { fr * sin(a), -fr * cos(a) }
          arrow(out, "wave force part", p, B, "$F_\\mathrm{n}$", a >= 0 and "right" or "left")
          arrow(out, "wave force", p, { 0, -G }, "$F_\\mathrm{G}$", "below")
          arrow(out, "wave force", p, A, "$F_\\mathrm{t}$", a >= 0 and "left" or "right")
          if abs(a) > 0.05 then
            out:line("wave rest line", { p[1] + A[1], p[2] + A[2] }, { p[1], p[2] - G })
            out:line("wave rest line", { p[1] + B[1], p[2] + B[2] }, { p[1], p[2] - G })
          end
        end
        if on("velocity") then
          local v = L * c.v(t) / w0
          arrow(out, "wave velocity", p, { v * tx, v * ty }, "$v$", "above")
        end
      end
      out:node(sty("wave bob,minimum size=" .. fmt(size) .. "cm", rest), p)
      if m.label then out:node("inner sep=0pt,font=\\small", p, m.label) end
      return p
    end
  else
    local n, sp = c.n, num(m.spacing, c.chain and 1.9 or 1.8)
    out:open("shift={" .. out:co(center) .. "},x=1cm,y=1cm")
    local so = springopts(m, c.chain and 6 or 6, 0.26)
    function draw(t, dy, ghost)
      local P = {}
      if c.chain then
        for i = 1, n do P[i] = { i * sp + z * c.list[i].x(t), dy } end
        if showsup then
          support(out, 0, dy - 0.4, 0, dy + 0.4, -1, 0)
          support(out, (n + 1) * sp, dy - 0.4, (n + 1) * sp, dy + 0.4, 1, 0)
        end
        for i = 0, n do
          local a = i == 0 and { 0, dy } or { P[i][1] + size / 2, dy }
          local b = i == n and { (n + 1) * sp, dy } or { P[i + 1][1] - size / 2, dy }
          spring(out, "wave spring", a, b, so)
        end
      else
        local L = num(m.length, 2.6)
        if showsup then support(out, -0.6, dy, (n - 1) * sp + 0.6, dy, 0, 1) end
        for i = 1, n do
          local s = max(-0.95, min(0.95, z * c.list[i].x(t) / L))
          P[i] = { (i - 1) * sp + L * s, dy - L * sqrt(1 - s * s) }
        end
        for i = 1, n - 1 do      -- Kopplungsfeder auf 60 % der Laenge
          local u = 0.6
          spring(out, "wave spring", { (i - 1) * sp * (1 - u) + P[i][1] * u, dy * (1 - u) + P[i][2] * u },
            { i * sp * (1 - u) + P[i + 1][1] * u, dy * (1 - u) + P[i + 1][2] * u }, so)
        end
        for i = 1, n do
          out:line("wave string", { (i - 1) * sp, dy }, P[i])
          out:node("wave pivot", { (i - 1) * sp, dy })
        end
      end
      for i = 1, n do
        if on("rest") then
          local x = c.chain and i * sp or (i - 1) * sp
          local y = c.chain and dy or dy - num(m.length, 2.6)
          out:line("wave rest line", { x, y - 0.4 }, { x, y + 0.4 })
        end
        out:node(sty("wave bob,minimum size=" .. fmt(size) .. "cm" .. (on("labels") and ",font=\\scriptsize" or ""), rest),
          P[i], on("labels") and tostring(i) or "")
        if on("displacement") then
          arrow(out, "wave velocity", { P[i][1], P[i][2] - size / 2 - 0.15 }, { z * c.list[i].x(t), 0 })
        end
        if on("velocity") then
          arrow(out, "wave velocity", { P[i][1], P[i][2] - size / 2 - 0.15 }, { z * c.list[i].v(t) / c.w0, 0 })
        end
      end
    end
  end
  local p
  if times then
    local sep = quantity(m.sep, c.type == "pendulum" and 0 or c.type == "coupled" and (c.chain and -1.1 or -3.6) or 1.2)
    for i, t in ipairs(times) do
      if sep == 0 and i == 1 then out:emit("\\begin{scope}[wave ghost]") end
      draw(t, (i - 1) * sep, true)
      if sep ~= 0 and K.bool(m.labels, c.type == "spring") then
        local y = c.type == "pendulum" and -num(m.length, 3) - 0.9 or c.type == "spring" and down and -1.05 * z * (o.A or 1) - size / 2 - 0.1
        if y then out:node("wave label,below", { (i - 1) * sep, y }, T.timelabel(o, t)) end
      end
      if sep == 0 and i == #times then out:emit("\\end{scope}") end
    end
    if m.trace and c.type == "spring" and down and #times > 1 and sep ~= 0 then
      local n, dt = #times, times[2] - times[1]
      out:param("wave trace", function(s) return s * sep, z * c.x(times[1] + s * dt) end,
        function(s) return sep, z * dt * c.v(times[1] + s * dt) end, 0, n - 1, max(8, math.ceil((n - 1) * dt / o.ht)))
    end
    if m.time and sep == 0 then p = draw(now, 0) end
  else p = draw(now, 0) end
  if p then out:coordinate("mass", p) end
  out:close()
  if m.project and p then
    out:emit("\\draw[wave projection] (mass) -- " .. out:co({ now, o.f(0, now) }) .. ";")
  end
end

------------------------------------------------------------------------
-- 3. Phasenraum, Energie, Resonanz
------------------------------------------------------------------------
local K_ps = D.set(T.common .. "starts;separatrix;direction;direction at;points")
function cmd.phasespace(q)
  local out = T.out
  local o = T.get(q)
  if not o then return end
  local m, rest = D.split(q.opts, K_ps)
  local c = o.osc
  if not (c and c.remake) then warn("\\wavePhaseSpace braucht oscillator=spring, pendulum oder custom") return end
  local clip = q.versus == "plane" and q.a
  if clip then out:emit("\\begin{scope}") out:emit("\\clip[overlay] (" .. fmt(q.a) .. ",0) ++(0,-3000pt) rectangle ([yshift=3000pt]" .. fmt(q.b) .. ",0);") end
  local list = { o }
  if m.starts then
    list = {}
    for _, p in ipairs(R.points(m.starts, quantity)) do
      list[#list + 1] = c.remake(p[1] / c.sc, (p[2] or 0) * c.w0 / c.sc)
    end
  end
  local dirs = m.direction and R.list(m["direction at"] or "0.125", R.num) or {}
  for _, p in ipairs(list) do
    local e = p.osc
    local a, b = 0, (p.w and 2 * pi / p.w or 2 * pi / c.w0) * (c.free and 1 or 6)
    if m.domain then a, b = R.range(m.domain, function(v, d) return T.timeof(p.w and p or o, v, d) end) end
    local sc, w0 = e.sc, e.w0
    local function P(t) return sc * e.x(t), sc * e.v(t) / w0 end
    local function dP(t) return sc * e.v(t), sc * e.acc(e.x(t), e.v(t), t) / w0 end
    out:param(sty("wave line,thick", rest), P, dP, a, b, max(4, min(4000, math.ceil((b - a) / p.ht))))
    for _, u in ipairs(dirs) do
      local x, y = P(a + u * (b - a))
      local dx, dy = dP(a + u * (b - a))
      local n = 0.01 * (b - a)
      out:line("wave direction,draw=wavecolor", { x - n * dx, y - n * dy }, { x + n * dx, y + n * dy })
    end
  end
  if m.separatrix then
    if c.type ~= "pendulum" then warn("Eine Separatrix gibt es nur beim Fadenpendel")
    else
      for _, s in ipairs({ 1, -1 }) do
        out:param("wave separatrix", function(x) return x, s * 360 / pi * cos(math.rad(x / 2)) end,
          function(x) return 1, -s * sin(math.rad(x / 2)) end, -180, 180, 16)
      end
    end
  end
  if clip then out:emit("\\end{scope}") end
  for _, t in ipairs(R.list(m.points or m.time, function(v, d) return T.timeof(o, v, d) end)) do
    out:node("wave dot,wave point", { c.sc * c.x(t), c.sc * c.v(t) / c.w0 })
  end
end

-- Legende rechts neben (x, y), von oben nach unten: { stil, text }
local function legend(out, x, y, L)
  for i, l in ipairs(L) do
    out:emit(("\\path (%s,%s) ++(0.75cm,%scm) node[wave label,anchor=west] (wvleg) {%s};"):format(fmt(x), fmt(y),
      fmt(-0.45 * (i - 1) - 0.2), l[2]))
    out:emit(("\\draw[%s] ([xshift=-1pt]wvleg.west) -- ++(-0.45cm,0);"):format(l[1]))
  end
end

local K_en = D.set(T.common .. "kinetic;potential;total;labels;absolute;scale")
function cmd.energy(q)
  local out = T.out
  local o = T.get(q)
  if not o then return end
  local m, rest = D.split(q.opts, K_en)
  local c = o.osc
  if not (c and (c.energy or c.energyat)) then warn("\\waveEnergy: fuer diesen Schwinger ist keine Energie bekannt") return end
  local at = c.energyat or function(t) return c.energy(c.x(t), c.v(t)) end
  local k0, p0 = at(0)
  local E0 = k0 + p0
  local z = num(m.scale, 1) / ((m.absolute or E0 <= 0) and 1 or E0)
  local on = function(k) return K.bool(m[k], true) end
  local lab = K.bool(m.labels, true)
  if (m.versus or q.versus) ~= "time" then       -- Potentialtopf
    if not c.energy then warn("\\waveEnergy: Potentialkurve nur fuer einzelne Schwinger") return end
    local V = { a = q.a or -1.4 * o.A, b = q.b or 1.4 * o.A }
    if m.domain then V.a, V.b = R.range(m.domain, quantity) end
    local function U(x) local _, p = c.energy(x / c.sc, 0) return z * p end
    if on("potential") then
      out:run(sty("wave potential", rest), D.graph(U, V.a, V.b, (V.b - V.a) / 24, {}))
      if lab then out:node("wave label,right", { V.b, U(V.b) }, "$E_\\mathrm{pot}$") end
    end
    local t = T.timeof(o, m.time)
    local k, p = at(t)
    if on("total") then
      out:line("wave total", { V.a, z * (k + p) }, { V.b, z * (k + p) })
      if lab then out:node("wave label,right", { V.b, z * (k + p) }, "$E$") end
    end
    local x = o.f(0, t)
    if on("kinetic") and z * k > 0.02 then
      out:line("wave kinetic,wave measure,draw=wave1", { x, z * p }, { x, z * (k + p) })
      if lab then out:node("wave label,right", { x, z * (p + k / 2) }, "$E_\\mathrm{kin}$") end
    end
    out:node("wave dot,wave point", { x, z * p })
    return
  end
  local V = T.viewof(q, m, o)
  local h = o.ht / 2
  local L = {}
  local function curve(style, i, label)
    local function f(t) local k, p = at(t) return z * (i == 1 and k or i == 2 and p or k + p) end
    out:run(sty(style, rest), D.graph(f, V.a, V.b, h, o.breakst(0, V.a, V.b)))
    L[#L + 1] = { style, label }
  end
  if on("kinetic") then curve("wave kinetic", 1, "$E_\\mathrm{kin}$") end
  if on("potential") then curve("wave potential", 2, "$E_\\mathrm{pot}$") end
  if on("total") then curve("wave total", 3, "$E$") end
  if lab then legend(out, V.b, z * E0, L) end
end

-- Resonanzkurven: Argument Liste von Daempfungsgraden d/w0 (oder Namen von Schwingern)
local K_res = D.set(T.common .. "phase;peaks;peak line;labels;max;scale")
function cmd.resonance(q)
  local out = T.out
  local m, rest = D.split(q.opts, K_res)
  local a, b = q.a or 0, q.b or 2.5
  if m.domain then a, b = R.range(m.domain) end
  local z = num(m.scale, 1)
  local top = num(m.max, 6)
  local L = {}
  for _, s in ipairs(K.splittop(K.stripbraces(q.args[1]))) do
    local g = K.eval(s)
    if not g then
      local o = T.lookup(q.defs, s, #q.defs)
      g = o and o.osc and o.osc.d / o.osc.w0
    end
    if g then L[#L + 1] = g end
  end
  local function f(g, u)
    local r, l = S.response(1, g, u)
    return m.phase and z * math.deg(l) or z * min(r, 1e4)
  end
  if not m.phase then
    out:emit("\\begin{scope}")
    out:emit(("\\clip (%s,0) rectangle (%s,%s);"):format(fmt(a), fmt(b), fmt(z * top)))
  end
  for i, g in ipairs(L) do
    local function y(u) return f(g, u) end
    local A = a == 0 and 1e-6 or a
    if m.phase and g < 1e-6 then
      out:poly(sty(T.member(i), rest), { { a, 0 }, { 1, 0 }, { 1, z * 180 }, { b, z * 180 } })
    else
      -- in der Naehe von u = 1 so fein wie die Breite der Kurve
      local br, w = {}, max(g, m.phase and 1e-4 or 0.5 / top)
      for _, k in ipairs({ -8, -5, -3, -2, -1.5, -1, -0.5, 0, 0.5, 1, 1.5, 2, 3, 5, 8 }) do br[#br + 1] = 1 + k * w end
      out:run(sty(T.member(i), rest), D.graph(function(u) return min(y(u), m.phase and 1e9 or 3 * z * top) end, A, b, 0.08, br))
    end
  end
  if m["peak line"] and not m.phase then
    -- Ort der Maxima, Parameter ln D: u = sqrt(1 - 2D^2), A = 1/(2D sqrt(1 - D^2))
    local function P(p)
      local g = math.exp(p)
      return sqrt(max(0, 1 - 2 * g * g)), z / (2 * g * sqrt(1 - g * g))
    end
    local function dP(p)
      local g = math.exp(p)
      return -2 * g * g / sqrt(max(1e-9, 1 - 2 * g * g)), -z * (1 - 2 * g * g) / (2 * g * (1 - g * g) ^ 1.5)
    end
    out:param("wave peak line", P, dP, math.log(0.4 / top), math.log(0.7), 24)
  end
  if not m.phase then out:emit("\\end{scope}") end
  for i, g in ipairs(L) do
    local u = sqrt(max(0, 1 - 2 * g * g))
    if m.peaks and not m.phase and u > 0 and f(g, max(u, 1e-6)) <= z * top then
      out:node("wave dot,wave point", { u, f(g, max(u, 1e-6)) })
    end
  end
  if K.bool(m.labels, true) then
    local L2 = {}
    for i, g in ipairs(L) do L2[i] = { T.member(i), "$D=\\wvnum{" .. fmt(g) .. "}$" } end
    legend(out, b, m.phase and z * 180 or z * top, L2)
  end
end
end
