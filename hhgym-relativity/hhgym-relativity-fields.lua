-- hhgym-relativity-fields.lua -- Bibliothek fields von hhgym-relativity: Feld schneller
-- Ladungen, Leiter und Ladung aus zwei Systemen, Magnetfeld als elektrisches Feld,
-- Magnet und Spule
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Zeichenebene: x nach rechts, y nach oben, z zum Betrachter.
return function(T)
local K, D = T.K, T.D
local cmd, str, num, warn, join = T.cmd, T.str, T.I.num, T.I.warn, T.join
local sqrt, abs, min, max, floor, pi = math.sqrt, math.abs, math.min, math.max, math.floor, math.pi
local sin, cos, rad, atan2 = math.sin, math.cos, math.rad, math.atan
local LR = require("hhgym-base-relativity")
local P = T.parts()
local f, caption, plane, curve, legend, ellipse, new, rn = P.f, P.caption, P.plane, P.curve, P.legend, P.ellipse, P.new, P.rn
local bool = K.bool
local function choice(...) return P.choice(warn, ...) end
local function speed(x, d)
  local v = num(x, d)
  if abs(v) >= 1 then warn("|v| muss kleiner als c sein"); v = v > 0 and 0.99 or -0.99 end
  return v end

-- Feldstaerke im Verhaeltnis zum Feld der ruhenden Ladung im gleichen Abstand
local function ratio(v, a) return (1 - v * v) / (1 - (v * sin(a)) ^ 2) ^ 1.5 end
T.calcs["field ratio"] = function(m) return ratio(speed(m.v, 0.6), rad(num(m.angle, 90))) end
T.calcs["wire charge"] = function(m) local v = speed(m.v, 0.6) return LR.gamma(v) * v * v end
T.calcs["field angle"] = function(m)          -- Feldlinie: Winkel im Ruhesystem -> bewegt
  local a = rad(num(m.angle, 45)) return math.deg(atan2(LR.gamma(speed(m.v, 0.6)) * sin(a), cos(a))) end

-- Feldrichtung senkrecht zur Zeichenebene
local function into(o, p, r)
  ellipse(o, "rel magnetic", p, r, r); local d = 0.7 * r
  o:line("rel magnetic", { p[1] - d, p[2] - d }, { p[1] + d, p[2] + d }); o:line("rel magnetic", { p[1] - d, p[2] + d }, { p[1] + d, p[2] - d }) end
local function out(o, p, r) ellipse(o, "rel magnetic", p, r, r); o:node("rel magnetic dot", p, "") end
local function charge(o, p, sign, r)
  ellipse(o, sign > 0 and "rel plus" or "rel minus", p, r, r)
  o:line("rel charge sign", { p[1] - 0.55 * r, p[2] }, { p[1] + 0.55 * r, p[2] })
  if sign > 0 then o:line("rel charge sign", { p[1], p[2] - 0.55 * r }, { p[1], p[2] + 0.55 * r }) end end
-- Strahl von p unter dem Winkel a bis zum Kreis um 0 mit Radius R
local function hit(p, a, R)
  local ux, uy = cos(a), sin(a)
  local b = p[1] * ux + p[2] * uy
  local s = -b + sqrt(max(0, b * b + R * R - p[1] ^ 2 - p[2] ^ 2))
  return { p[1] + s * ux, p[2] + s * uy } end
local function squeeze(g, a) return atan2(g * sin(a), cos(a)) end
local function fieldline(o, style, pts, sign)
  if sign < 0 then local q = {} for i = #pts, 1, -1 do q[#q + 1] = pts[i] end pts = q end
  o:poly(join("rel field line", style), pts) end

------------------------------------------------------------------------
-- \relChargeField: Feldlinien einer gleichfoermig bewegten Ladung
------------------------------------------------------------------------
new("chargefield", "v;charge;lines;size;magnetic;arrow;disc;text")
function cmd.chargefield.draw(W, _, m, rest, o)
  local v, R = speed(m.v, 0.8), num(m.size, 2)
  local n, sign = max(2, floor(num(m.lines, 16) + 0.5)), num(m.charge, 1) < 0 and -1 or 1
  local g = LR.gamma(v)
  if bool(m.disc, false) then ellipse(o, "rel field disc", { 0, 0 }, R / g, R) end
  o:stage(2)
  for i = 0, n - 1 do
    local a = squeeze(g, 2 * pi * (i + 0.5) / n)
    fieldline(o, nil, { { 0.17 * cos(a), 0.17 * sin(a) }, { R * cos(a), R * sin(a) } }, sign) end
  if bool(m.magnetic, false) and v ~= 0 then
    o:stage(3)
    for _, x in ipairs{ -0.28, 0.28 } do for _, y in ipairs{ -0.75, 0.75 } do
      local p = { x * R, y * R };
      -- B = v x E / c^2: ueber einer nach rechts fliegenden positiven Ladung zum Betrachter
      (sign * v * y > 0 and out or into)(o, p, 0.13) end end end
  o:stage(1); charge(o, { 0, 0 }, sign, 0.17)
  if bool(m.arrow, true) and v ~= 0 then 
    local s = v > 0 and 1 or -1
    o:line("rel velocity", { -s * 0.45, -R - 0.2 }, { s * 0.45, -R - 0.2 }); o:node("rel clock label," .. (v > 0 and "right" or "left"), { s * 0.45, -R - 0.2 }, "$\\vec v$") end
  local t = "$v=" .. rn(v) .. "\\,c$"
  caption(o, m, W, 0, -R - (v ~= 0 and bool(m.arrow, true) and 0.45 or 0.1), t, t)
end

new("fieldcurve", "speeds;width;height;max;labels")
function cmd.fieldcurve.draw(W, _, m, rest, o)
  local list = T.I.list(m.speeds or "0,0.6,0.8,0.9")
  local w, h, top = num(m.width, 7), num(m.height, 4.5), 1
  for i, v in ipairs(list) do list[i] = speed(v, 0); top = max(top, LR.gamma(list[i])) end
  top = num(m.max, top * 1.12)
  local X, Y = plane(o, w, h, 180, top, "$\\vartheta$ in $^\\circ$", W.lang == "de" and "$E/E_\\text{Ruhe}$" or "$E/E_\\text{rest}$", 45)
  local L = {}
  for i, v in ipairs(list) do
    o:stage(i + 1)
    local s = "rel field curve,rel field curve " .. ((i - 1) % 4 + 1)
    curve(o, s, X, Y, function(a) return a, ratio(v, rad(a)) end, 0, 180, 180, top)
    L[i] = { s, "$v=" .. rn(v) .. "\\,c$", at = i + 1 } end
  if bool(m.labels, true) then legend(o, w + 0.6, h, L) end
end

------------------------------------------------------------------------
-- \relKick: Ladung wird bei t = 0 ploetzlich gestoppt oder gestartet
------------------------------------------------------------------------
new("kick", "v;kind;charge;lines;time;size;thickness;front;labels;text")
function cmd.kick.draw(W, _, m, rest, o)
  local v, de = speed(m.v, 0.8), W.lang == "de"
  local kind = choice("kind", str(m.kind, "stop"), "stop;start")
  local n, sign = max(2, floor(num(m.lines, 16) + 0.5)), num(m.charge, 1) < 0 and -1 or 1
  local t, R, d = max(0.05, num(m.time, 1.6)), num(m.size, 3), max(0.02, num(m.thickness, 0.2))
  local g = LR.gamma(v)
  local moved, zero = { v * t, 0 }, { 0, 0 }
  local ci, co = zero, moved                   -- Mitte des Felds innen und aussen
  if kind == "start" then ci, co = moved, zero end
  R = max(R, t + d + 0.3)
  if bool(m.front, true) then o:stage(2)
    ellipse(o, "rel shell", zero, t + d, t + d); ellipse(o, "rel shell inner", zero, t, t) end
  o:stage(3)
  for i = 0, n - 1 do
    local a = 2 * pi * (i + 0.5) / n
    local b = squeeze(g, a)
    local ai, ao = a, b
    if kind == "start" then ai, ao = b, a end
    -- Der Fluss bleibt erhalten: beide Winkel gehoeren zur selben Feldlinie
    local p1, p2 = hit(ci, ai, t), hit(co, ao, t + d)
    -- Knick: im Ring gleichmaessig um die Mitte gedreht
    local q1, q2 = atan2(p1[2], p1[1]), atan2(p2[2], p2[1])
    local pts = { { ci[1] + 0.16 * cos(ai), 0.16 * sin(ai) } }
    for j = 0, 8 do local z, r = q1 + (q2 - q1) * j / 8, t + d * j / 8; pts[#pts + 1] = { r * cos(z), r * sin(z) } end
    pts[#pts + 1] = hit(co, ao, R)
    fieldline(o, "line join=round", pts, sign) end
  o:stage(1)
  if kind == "stop" then ellipse(o, "rel ghost charge", moved, 0.14, 0.14) else ellipse(o, "rel ghost charge", zero, 0.14, 0.14) end
  charge(o, ci, sign, 0.16)
  if bool(m.labels, true) then o:stage(2)
    local a = rad(118)
    o:line("rel measure", { 0, 0 }, { t * cos(a), t * sin(a) }); o:node("rel clock label,fill=white,inner sep=1pt", { 0.55 * t * cos(a), 0.55 * t * sin(a) }, "$c\\,t$") end
  local s = kind == "stop" and (de and "gestoppt aus " or "stopped from ") or (de and "gestartet mit " or "started at ")
  o:stage(1); caption(o, m, W, 0, -R - 0.1, s .. "$v=" .. rn(v) .. "\\,c$")
end

------------------------------------------------------------------------
-- \relWire: stromdurchflossener Leiter und bewegte Ladung. Elektronen und
-- Probeladung bewegen sich mit v; im Laborsystem S ist der Leiter ungeladen
------------------------------------------------------------------------
local function panels(m, W)                    -- welche Systeme gezeigt werden
  local s = choice("frame", str(m.frame, "both"), "both;S;S'")
  return s == "both" and { false, true } or { s == "S'" } end
new("wire", "frame;v;spacing;width;labels;fields;values;names;gap;text")
function cmd.wire.draw(W, _, m, rest, o)
  local v, de = speed(m.v, 0.6), W.lang == "de"
  if abs(v) < 0.05 then v = 0.05 end
  local g, s0, w = LR.gamma(v), max(0.35, num(m.spacing, 0.6)), num(m.width, 6)
  local sg = v > 0 and 1 or -1
  local L = panels(m, W)
  local gap = num(m.gap, 1)
  local n = P.names(m, de and "Leiter ruht,Ladung ruht" or "wire at rest,charge at rest")
  local lab = bool(m.labels, true)
  for k, moving in ipairs(L) do
    local x0 = (k - 1) * (w + gap)
    o:stage(2 * k - 1)
    o:rect("rel wire", x0, -0.42, x0 + w, 0.42)
    -- Abstaende: Ionen ruhen in S, Elektronen ruhen in S'
    local dp, dm = moving and s0 / g or s0, moving and s0 * g or s0
    local r = min(0.16, 0.42 * dp)
    for _, z in ipairs{ { dp, 0.2, 1 }, { dm, -0.2, -1 } } do
      local c = floor((w / 2 - 0.2) / z[1])
      for i = -c, c do charge(o, { x0 + w / 2 + i * z[1], z[2] }, z[3], r) end end
    local q = { x0 + w / 2, 1.75 }
    local function arrow(y, u) o:line("rel velocity", { x0 + w / 2 - u * 0.45, y }, { x0 + w / 2 + u * 0.45, y }) end
    if moving then arrow(0.62, -sg); if lab then o:node("rel clock label,right", { x0 + w / 2 + 0.5, 0.64 }, "$\\vec v$") end
    else
      arrow(-0.62, sg); if lab then o:node("rel clock label,right", { x0 + w / 2 + 0.5, -0.64 }, "$\\vec v$") end
      o:line("rel velocity", { q[1] + sg * 0.24, q[2] }, { q[1] + sg * 1.1, q[2] })
      if lab then o:node("rel clock label,above", { q[1] + sg * 0.9, q[2] }, "$\\vec v$") end end
    charge(o, q, 1, 0.2)
    if lab then o:node("rel clock label," .. (sg > 0 and "left" or "right"), { q[1] - sg * 0.22, q[2] }, "$q$") end
    o:node("rel text,above", { x0 + w / 2, 2.95 }, "$" .. (moving and "S'" or "S") .. "$" .. (n[k == 1 and #L == 2 and 1 or moving and 2 or 1] ~= "" and ": " .. n[moving and 2 or 1] or ""))
    o:stage(2 * k)
    if bool(m.fields, true) then
      if moving then for _, x in ipairs{ 0.12, 0.28, 0.72, 0.88 } do
          o:line("rel electric", { x0 + x * w, 0.6 }, { x0 + x * w, 1.5 }) end
        if lab then o:node("rel clock label,relred!85!black", { x0 + 0.88 * w + 0.3, 1.1 }, "$\\vec E'$") end
      else for _, x in ipairs{ 0.12, 0.28, 0.72, 0.88 } do for _, y in ipairs{ 0.85, 1.35 } do
          -- oberhalb des Leiters: B zeigt in die Ebene, wenn die Elektronen nach rechts laufen
          (sg > 0 and into or out)(o, { x0 + x * w, y }, 0.13) end end
        if lab then o:node("rel clock label,relblue", { x0 + 0.88 * w + 0.35, 1.1 }, "$\\vec B$") end end end
    o:line("rel force", { q[1], q[2] + 0.22 }, { q[1], q[2] + 1.05 })
    if lab then o:node("rel clock label,right", { q[1] + 0.05, q[2] + 0.75 }, "$\\vec F" .. (moving and "'" or "") .. "$") end
    if bool(m.values, true) then
      o:node("rel text,below", { x0 + w / 2, -0.8 }, moving and
        "$\\lambda'=\\gamma\\,\\frac{v^2}{c^2}\\,\\lambda_+=" .. rn(g * v * v) .. "\\,\\lambda_+$" or "$\\lambda=\\lambda_++\\lambda_-=0$") end
  end
  o:stage(1); caption(o, m, W, (#L * (w + gap) - gap) / 2, o.bb[2] - 0.1, nil, nil)
end

------------------------------------------------------------------------
-- \relFieldBox: reines Magnetfeld in S, in S' dazu ein elektrisches Feld
------------------------------------------------------------------------
new("fieldbox", "frame;v;size;gap;labels;values;names;text")
function cmd.fieldbox.draw(W, _, m, rest, o)
  local v, de = speed(m.v, 0.6), W.lang == "de"
  local sg, g = v < 0 and -1 or 1, LR.gamma(v)
  local a, gap, lab = num(m.size, 3.4), num(m.gap, 1.2), bool(m.labels, true)
  local L = panels(m, W)
  local n = P.names(m, de and "Ladung bewegt,Ladung ruht" or "charge moves,charge at rest")
  for k, moving in ipairs(L) do
    local x0 = (k - 1) * (a + gap)
    o:stage(2 * k - 1)
    o:rect("rel field region", x0, 0, x0 + a, a)
    local d = a / 4
    for i = 0, 3 do for j = 0, 3 do into(o, { x0 + (i + 0.5) * d, (j + 0.5) * d }, 0.11 * (moving and min(1.4, g) or 1)) end end
    local q = { x0 + a / 2, a / 2 }
    if moving then for i = 1, 3 do if i ~= 2 then o:line("rel electric", { x0 + i * d, sg > 0 and 0.15 or a - 0.15 }, { x0 + i * d, sg > 0 and a - 0.15 or 0.15 }) end end
      if lab then o:node("rel clock label,relred!85!black,fill=white,inner sep=1pt", { x0 + 3 * d + 0.28, a / 2 }, "$\\vec E'$") end
    else o:line("rel velocity", { q[1] + sg * 0.22, q[2] }, { q[1] + sg * 1.05, q[2] })
      if lab then o:node("rel clock label,above", { q[1] + sg * 0.75, q[2] }, "$\\vec v$") end end
    charge(o, q, 1, 0.2)
    if lab then o:node("rel clock label," .. (sg > 0 and "left" or "right"), { q[1] - sg * 0.2, q[2] }, "$q$")
      o:node("rel clock label,relblue,right", { x0 + a, a - 0.25 }, moving and "$\\vec B'$" or "$\\vec B$") end
    o:node("rel text,above", { x0 + a / 2, a }, "$" .. (moving and "S'" or "S") .. "$" .. (n[moving and 2 or 1] ~= "" and ": " .. n[moving and 2 or 1] or ""))
    o:stage(2 * k)
    o:line("rel force", { q[1], q[2] + sg * 0.22 }, { q[1], q[2] + sg * 1.1 })
    if lab then o:node("rel clock label,right", { q[1] + 0.02, q[2] + sg * 0.85 }, "$\\vec F" .. (moving and "'" or "") .. "$") end
    if bool(m.values, true) then o:node("rel text,below", { x0 + a / 2, -0.05 }, moving and "$E'=\\gamma\\,v\\,B,\\quad B'=\\gamma\\,B$" or "$E=0,\\quad F=q\\,v\\,B$") end
  end
  o:stage(1); caption(o, m, W, (#L * (a + gap) - gap) / 2, o.bb[2] - 0.1, nil, nil)
end

------------------------------------------------------------------------
-- \relMagnetCoil: Einsteins Beispiel von 1905
------------------------------------------------------------------------
new("magnetcoil", "frame;labels;values;names;gap;text")
function cmd.magnetcoil.draw(W, _, m, rest, o)
  local de, lab, gap = W.lang == "de", bool(m.labels, true), num(m.gap, 1.2)
  local L = panels(m, W)
  local n = P.names(m, de and "Spule ruht,Magnet ruht" or "coil at rest,magnet at rest")
  local w = 5.2
  for k, moving in ipairs(L) do
    local x0 = (k - 1) * (w + gap)
    local cx = x0 + 4.1
    o:stage(2 * k - 1)
    ellipse(o, "rel coil", { cx, 0 }, 0.35, 1.1)
    o:rect("rel magnet south", x0, -0.35, x0 + 0.9, 0.35); o:rect("rel magnet north", x0 + 0.9, -0.35, x0 + 1.8, 0.35)
    o:node("rel clock label", { x0 + 0.45, 0 }, "S"); o:node("rel clock label", { x0 + 1.35, 0 }, "N")
    for _, b in ipairs{ -0.28, -0.14, 0, 0.14, 0.28 } do
      o:param("rel flux", function(z) return x0 + 1.85 + z, b * (1 + 0.28 * z * z) end, function(z) return 1, b * 0.56 * z end, 0, 2.95, 2) end
    -- Vordere Haelfte der Spule liegt ueber den Feldlinien (Blick leicht von links)
    o:param("rel coil", function(z) return cx + 0.35 * cos(z), 1.1 * sin(z) end, function(z) return -0.35 * sin(z), 1.1 * cos(z) end, -pi / 2, pi / 2, 4)
    local vx = moving and cx or x0 + 0.9
    local s = moving and -1 or 1
    o:line("rel velocity", { vx - s * 0.5, moving and -1.4 or -0.65 }, { vx + s * 0.5, moving and -1.4 or -0.65 })
    if lab then o:node("rel clock label,below", { vx, moving and -1.4 or -0.65 }, "$\\vec v$"); o:node("rel clock label,relblue", { x0 + 2.9, 0.75 }, "$\\vec B$") end
    o:node("rel text,above", { x0 + w / 2 - 0.2, 1.75 }, "$" .. (moving and "S'" or "S") .. "$" .. (n[moving and 2 or 1] ~= "" and ": " .. n[moving and 2 or 1] or ""))
    o:stage(2 * k)
    -- Lenz: der Strom macht die Spule links zum Nordpol, vorn fliesst er nach oben
    o:line("rel force", { cx + 1, -0.45 }, { cx + 1, 0.45 })
    if lab then o:node("rel clock label,right", { cx + 1.05, 0 }, "$I$") end
    if bool(m.values, true) then o:node("rel text,below,align=center", { x0 + w / 2 - 0.2, -1.9 }, moving and
      (de and "Magnetische Kraft auf die\\\\bewegten Ladungen: $q\\,\\vec v\\times\\vec B$" or "magnetic force on the\\\\moving charges: $q\\,\\vec v\\times\\vec B$") or
      (de and "Veränderliches Magnetfeld erzeugt\\\\elektrisches Feld: Kraft $q\\,\\vec E$" or "changing magnetic field creates\\\\electric field: force $q\\,\\vec E$")) end
  end
  o:stage(1); caption(o, m, W, (#L * (w + gap) - gap) / 2, o.bb[2] - 0.1, nil, nil)
end
end
