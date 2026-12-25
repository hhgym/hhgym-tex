-- hhgym-relativity-acceleration.lua -- Bibliothek acceleration von hhgym-relativity:
-- Zwillinge mit sanfter Umkehr, rotierende Scheibe (Ehrenfest)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
local K, D = T.K, T.D
local cmd, str, num, warn, number = T.cmd, T.str, T.I.num, T.I.warn, T.number
local sqrt, abs, min, max, floor, pi = math.sqrt, math.abs, math.min, math.max, math.floor, math.pi
local sin, cos, rad, exp = math.sin, math.cos, math.rad, math.exp
local LR = require("hhgym-base-relativity")
local P = T.parts()
local f, caption, plane, curve, legend, ellipse, new, rn = P.f, P.caption, P.plane, P.curve, P.legend, P.ellipse, P.new, P.rn
local bool = K.bool
local function choice(...) return P.choice(warn, ...) end
local function sinh(x) return (exp(x) - exp(-x)) / 2 end
local function cosh(x) return (exp(x) + exp(-x)) / 2 end
local GYEAR = 9.80665 * 365.25 * 86400 / 299792458     -- Erdbeschleunigung in Lj/a^2

------------------------------------------------------------------------
-- Reise mit gleichmaessiger Beschleunigung: phase Jahre beschleunigen, coast Jahre
-- antriebslos, 2 phase abbremsen und umkehren, coast, phase abbremsen (Zeiten im Schiff)
------------------------------------------------------------------------
local function trip(m)
  local a, p, c = max(1e-4, abs(num(m.a, 1))) * GYEAR, max(0.01, num(m.phase, 1.5)), max(0, num(m.coast, 0))
  local z, seg = { total = 4 * p + 2 * c, a = a }, {}
  local s, h, x, t = 0, 0, 0, 0                 -- Eigenzeit, Rapiditaet, Ort, Zeit
  for _, q in ipairs{ { p, a }, { c, 0 }, { 2 * p, -a }, { c, 0 }, { p, a } } do
    if q[1] > 0 then
      local e = { s = s, h = h, x = x, t = t, a = q[2] }
      seg[#seg + 1] = e
      function e.at(u)
        if e.a == 0 then return e.x + sinh(e.h) * u, e.t + cosh(e.h) * u, e.h end
        local k = e.h + e.a * u
        return e.x + (cosh(k) - cosh(e.h)) / e.a, e.t + (sinh(k) - sinh(e.h)) / e.a, k end
      x, t, h = e.at(q[1]); s = s + q[1]
      e.e = s
    end end
  z.T = t
  function z.at(u)
    for i, e in ipairs(seg) do if u <= e.e or i == #seg then
      local X, Y, k = e.at(u - e.s) return X, Y, (exp(2 * k) - 1) / (exp(2 * k) + 1) end end end
  z.breaks = {}
  for i = 1, #seg - 1 do z.breaks[i] = seg[i].e end
  z.X = z.at(z.total / 2)
  z.vmax = (select(3, z.at(p)))
  return z
end
T.calcs["smooth earth"] = function(m) return trip(m).T end
T.calcs["smooth ship"] = function(m) return trip(m).total end
T.calcs["smooth distance"] = function(m) return trip(m).X end
T.calcs["smooth speed"] = function(m) return trip(m).vmax end

cmd.smoothtwins = { opts = D.set("a;phase;coast;marks;simultaneity;compare;phases;values;names"), build = function() return {} end }
function cmd.smoothtwins.scene(m, sc)
  local z = trip(m)
  return "frames={S},x unit=\\relLightyears,t unit=\\relYears," ..
    P.fit({ v = 0, x0 = 0, t0 = 0 }, sc, { { 0, 0 }, { z.X, z.T } }, { 0.9, 0.3, 1.9, 0.6 }, 8, 9)
end
function cmd.smoothtwins.draw(W, _, m, rest, o)
  local z, de = trip(m), W.lang == "de"
  local n = P.names(m, de and "Erde,Raumschiff" or "Earth,spaceship")
  local st = num(m.marks, P.step(z.total, 6))
  local function ev(s) local x, t = z.at(s) return { x, t } end
  local function dot(style, p) o:node("rel mark" .. style, T.disp(W, p), "") end
  o:stage(2); T.trace(W, o, "rel worldline", { { 0, 0 }, { 0, z.T } })
  if st > 0 then for i = 1, floor(z.T / st - 0.15) do dot("", { 0, i * st }) end end
  o:stage(3)
  if bool(m.phases, true) then                 -- Phasen in Farben
    local b = { 0 }
    for _, s in ipairs(z.breaks) do b[#b + 1] = s end b[#b + 1] = z.total
    for i = 1, #b - 1 do
      local v1, v2 = abs(select(3, z.at(b[i] + 1e-6))), abs(select(3, z.at(b[i + 1] - 1e-6)))
      local mid = (b[i] + b[i + 1]) / 2
      local kind = abs(v1 - v2) < 1e-4 and abs(z.at(mid) - z.X) > 1e-6 and "rel coast" or "rel thrust"
      local q = {} for j = 0, 60 do q[#q + 1] = ev(b[i] + (b[i + 1] - b[i]) * j / 60) end
      T.trace(W, o, "rel worldline," .. kind, q) end
  else
    local q = {} for j = 0, 200 do q[#q + 1] = ev(z.total * j / 200) end
    T.trace(W, o, "rel worldline,rel rocket line", q) end
  local ns = floor(num(m.simultaneity, 0))
  if ns > 0 then o:stage(5)
    for i = 1, ns do
      local x, t, v = z.at(z.total * i / (ns + 1))
      T.trace(W, o, "rel now line", { { 0, t - v * x }, { x, t } }) end end
  if bool(m.compare, false) then o:stage(6)
    T.trace(W, o, "rel worldline,rel abrupt", { { 0, 0 }, { z.X, z.T / 2 }, { 0, z.T } }) end
  o:stage(3)
  if st > 0 then for i = 1, floor(z.total / st - 0.15) do
    local e = ev(i * st); dot(",relblue", e); o:node("rel mark label,relblue,right", T.disp(W, e), number(i * st)) end end
  o:stage(2); dot("", { 0, 0 }); dot("", { 0, z.T })
  local top = T.disp(W, { 0, z.T })
  if n[1] ~= "" then o:node("rel label,left", T.disp(W, { 0, z.T * 0.5 }), n[1]) end
  if n[2] ~= "" then o:stage(3); o:node("rel label,relblue,right", T.disp(W, ev(z.total * 0.5 + 0.02 * z.total)), n[2]) end
  if bool(m.values, true) then o:stage(4)
    o:node("rel text,right,align=left", { top[1] + 0.35 / W.unit, top[2] }, (de and "Erde: " or "Earth: ") .. "$" .. rn(z.T, 2) .. "$\\,\\relYears\\\\" ..
      "\\textcolor{relblue}{" .. (de and "Schiff: " or "ship: ") .. "$" .. rn(z.total, 2) .. "$\\,\\relYears}", true) end
end

-- Zeit der Erde, die fuer das Schiff gerade "jetzt" ist, ueber der Zeit im Schiff
new("smoothages", "a;phase;coast;width;height;compare;labels")
function cmd.smoothages.draw(W, _, m, rest, o)
  local z, de = trip(m), W.lang == "de"
  local w, h = num(m.width, 6.5), num(m.height, 5)
  local X, Y = plane(o, w, h, z.total, z.T, de and "Zeit im Schiff in Jahren" or "time on board in years", de and "Erde in Jahren" or "Earth in years")
  local L = { { "rel exact", de and "sanfte Umkehr" or "smooth turn", at = 2 } }
  if bool(m.compare, true) then o:stage(3)
    local g = z.T / z.total                    -- gleiche Zeiten, aber ploetzliche Umkehr
    local half = z.total / 2
    local y1 = half / g
    o:line("rel abrupt", { 0, 0 }, { X(half), Y(y1) }); o:line("rel abrupt jump", { X(half), Y(y1) }, { X(half), Y(z.T - y1) })
    o:line("rel abrupt", { X(half), Y(z.T - y1) }, { X(z.total), Y(z.T) })
    L[2] = { "rel abrupt", de and "plötzliche Umkehr" or "sudden turn", at = 3 } end
  o:stage(2); curve(o, "rel exact", X, Y, function(s) local x, t, v = z.at(s) return s, min(z.T, max(0, t - v * x)) end, 0, z.total, z.total * 1.001, z.T * 1.001)
  if bool(m.labels, true) then legend(o, w - 3.1, 1.15, L) end
end

------------------------------------------------------------------------
-- \relDisc: Massstaebe auf der rotierenden Scheibe. v: Geschwindigkeit des Rands
------------------------------------------------------------------------
T.calcs["disc circumference"] = function(m) return LR.gamma(num(m.v, 0.6)) * 2 * pi * num(m.radius, 1) end
new("disc", "v;show;rods;radial;size;gap;fill;values;names;text")
function cmd.disc.draw(W, _, m, rest, o)
  local v, de = num(m.v, 0.8), W.lang == "de"
  if abs(v) >= 1 then warn("|v| muss kleiner als c sein"); v = 0.95 end
  local R, gap = num(m.size, 1.8), num(m.gap, 1.4)
  local show = choice("show", str(m.show, "both"), "both;rest;rotating")
  local n = max(4, floor(num(m.rods, 12) + 0.5))
  local g = LR.gamma(v)
  local names = P.names(m, de and "ruht,dreht sich" or "at rest,rotating")
  local L = show == "both" and { false, true } or { show == "rotating" }
  local val = bool(m.values, true)
  for k, turn in ipairs(L) do
    local c = { (k - 1) * (2 * R + gap), 0 }
    o:stage(2 * k - 1)
    ellipse(o, "rel turntable", c, R, R); o:node("rel event,minimum size=3pt", c, "")
    if names[turn and 2 or 1] ~= "" then o:node("rel text,above", { c[1], R + 0.2 }, names[turn and 2 or 1]) end
    if turn then
      local r = 0.45 * R
      local s, e = rad(35), rad(145)
      if v < 0 then s, e = e, s end
      o:param("rel spin", function(z) return c[1] + r * cos(z), r * sin(z) end, function(z) return -r * sin(z), r * cos(z) end, s, e, 3)
      o:node("rel clock label", { c[1], 0.45 * R - 0.25 }, "$\\omega$") end
    o:stage(2 * k)
    -- Stab: Bogen am Rand; in Ruhe liegen n Staebe luckenlos
    local len = 2 * pi / n * (turn and 1 / g or 1)
    local count = turn and bool(m.fill, false) and floor(n * g + 1e-6) or n
    local step = 2 * pi / n
    if count ~= n then step = 2 * pi / (n * g) end
    local e = 0.035 / R                         -- sichtbare Fuge
    for i = 0, count - 1 do
      local b = pi / 2 + i * step
      o:param(i % 2 == 0 and "rel rim rod" or "rel rim rod,rel rim rod 2", function(z) return c[1] + R * cos(z), R * sin(z) end, function(z) return -R * sin(z), R * cos(z) end,
        b - len / 2 + e, b + len / 2 - e, 2) end
    -- Staebe laengs des Radius bleiben unveraendert
    local nr = max(1, floor(n / (2 * pi) + 0.5))
    if bool(m.radial, true) then for i = 0, nr - 1 do
      local d = R / nr
      o:line(i % 2 == 0 and "rel radial rod" or "rel radial rod,rel rim rod 2", { c[1] + i * d + 0.04, 0 }, { c[1] + (i + 1) * d - 0.06, 0 }) end end
    if val then o:node("rel text,below,align=center", { c[1], -R - 0.2 }, turn and
      ("$v=" .. rn(v) .. "\\,c$\\\\$U'=\\gamma\\cdot2\\pi r=" .. rn(g) .. "\\cdot2\\pi r$") or "$U=2\\pi r$") end
  end
  o:stage(1); caption(o, m, W, (#L - 1) * (2 * R + gap) / 2, o.bb[2] - 0.05, nil, nil)
end

-- Umfang und Gang der Uhren in verschiedenem Abstand von der Achse
new("disccurve", "v;width;height;labels")
function cmd.disccurve.draw(W, _, m, rest, o)
  local v, de = min(0.99, abs(num(m.v, 0.9))), W.lang == "de"
  local w, h, top = num(m.width, 6.5), num(m.height, 4.5), LR.gamma(v) * 1.08
  local X, Y = plane(o, w, h, 1, top, "$r/R$", "", 0.2)
  o:stage(2); o:line("rel limit", { 0, Y(1) }, { w, Y(1) })
  curve(o, "rel exact", X, Y, function(r) return r, LR.gamma(v * r) end, 0, 1, 1, top)
  o:stage(3); curve(o, "rel exact,draw=relblue", X, Y, function(r) return r, 1 / LR.gamma(v * r) end, 0, 1, 1, top)
  if bool(m.labels, true) then legend(o, 0.4, h, { { "rel exact", de and "Umfang, geteilt durch $2\\pi r$" or "circumference divided by $2\\pi r$", at = 2 },
    { "rel exact,draw=relblue", de and "Gang der Uhr" or "clock rate", at = 3 } }) end
end
end
