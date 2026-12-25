-- hhgym-relativity-ether.lua -- Bibliothek ether von hhgym-relativity: Interferometer von
-- Michelson und Morley, Streifen, Aetherwind, Lichtwege, Aberration, Fizeau, Experimente
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Interferometer, Aetherwind, Reihenentwicklung, Aberration, Fizeau und die Tabelle folgen den
-- Praesentationen von Peter Kreissig; Streifen, Lagen und Zahlen sind berechnet.
return function(T)
local K, D = T.K, T.D
local cmd, str, join, num, warn, number = T.cmd, T.str, T.join, T.I.num, T.I.warn, T.number
local sqrt, abs, min, max, floor, pi = math.sqrt, math.abs, math.min, math.max, math.floor, math.pi
local LR = require("hhgym-base-relativity")
local P = T.parts()
local f, caption = P.f, P.caption
local C = 299792.458                         -- Lichtgeschwindigkeit in km/s

local function bool(v, default) return K.bool(v, default) end
local function names(m, default)
  local s, d = K.splittop(str(m.names, default)), K.splittop(default)
  for i = 1, #d do s[i] = K.trim(s[i] or d[i]) end
  return s
end
local function flat() return "frames={S},axes=none,ticks=none,unit=1" end
local function new(name, opts) cmd[name] = { opts = D.set(opts), build = function() return {} end, scene = flat } end
local function part(m, default)               -- v als Bruchteil von c, nur der Betrag
  local v = abs(num(m.v, default))
  if v >= 1 then warn("|v| muss kleiner als c sein"); v = 0.95 end
  return max(v, 0.02)
end

------------------------------------------------------------------------
-- Streifenverschiebung beim Drehen um den Winkel a (Grad). length: beide Arme zusammen in m,
-- wavelength in nm, wind in km/s. Am Anfang liegt Arm 2 in Richtung der Bewegung.
------------------------------------------------------------------------
local shiftopts = "length;wavelength;wind;theory;"
local function setup(m)
  local th = str(m.theory, "ether")
  if th ~= "ether" and th ~= "contraction" and th ~= "relativity" then
    warn("theory: ether, contraction oder relativity"); th = "ether" end
  return { L = num(m.length, 22), wl = num(m.wavelength, 550), b = num(m.wind, 30) / C, theory = th }
end
local function shiftat(q, a)
  if q.theory ~= "ether" then return 0 end    -- gleich lange Arme: keine Verschiebung
  local function path(z)                      -- optischer Gangunterschied Arm 2 minus Arm 1
    return q.L / 2 * (LR.armtime(q.b, z) - LR.armtime(q.b, z + pi / 2)) end
  return (path(0) - path(math.rad(a))) / (q.wl * 1e-9)
end
T.calcs["fringe shift"] = function(m) return shiftat(setup(m), num(m.rotate, 90)) end
T.calcs["aberration"] = function(m) return math.deg(math.atan(num(m.wind, 30) / C)) * 3600 end

------------------------------------------------------------------------
-- Streifen im Rechteck, Verschiebung k Streifen nach rechts; Q bildet Punkte ab
------------------------------------------------------------------------
local function fringes(o, Q, x1, x2, y1, y2, k, spacing)
  local n = max(20, floor((x2 - x1) / 0.03 + 0.5))
  local xm, h = (x1 + x2) / 2, (x2 - x1) / n
  local a, last
  local function flush(i)
    if not last then return end
    local e = min(x2, x1 + i * h + 0.012)     -- kleine Ueberlappung gegen helle Fugen
    o:poly("rel fringe,fill=relfringe!" .. last .. "!relfringedark",
      { Q(x1 + a * h, y1), Q(e, y1), Q(e, y2), Q(x1 + a * h, y2) }, true)
  end
  for i = 0, n - 1 do
    local x = x1 + (i + 0.5) * h
    local I = floor(100 * math.cos(pi * ((x - xm) / spacing - k)) ^ 2 + 0.5)
    if I ~= last then flush(i); a, last = i, I end
  end
  flush(n)
end

------------------------------------------------------------------------
-- \relMichelson
------------------------------------------------------------------------
new("michelson", shiftopts .. "step;rotate;arms;mirror;shift;labels;lengths;arrow;result;text;names")
function cmd.michelson.draw(W, _, m, rest, o)
  local de = W.lang == "de"
  o.total = 6; local step, phi = num(m.step, 6), num(m.rotate, 0)
  local s, c = math.sin(math.rad(phi)), math.cos(math.rad(phi))
  local function Q(x, y) return { c * x - s * y, s * x + c * y } end
  local arm = T.I.list(m.arms or "3,3")
  local a1, a2 = max(1, arm[1] or 3), max(1, arm[2] or arm[1] or 3)
  local d = num(m.mirror, 0)                  -- Spiegel 2 verschoben, in Wellenlaengen
  local far = a2 + 0.8 * d
  local lab = str(m.labels, "full")
  local n = names(m, lab == "short" and (de and "L,S1,S2,HD,D" or "L,M1,M2,BS,D")
    or de and "Laser,Spiegel 1,Spiegel 2,halbdurchlässiger Spiegel,Detektor"
    or "laser,mirror 1,mirror 2,beam splitter,detector")
  if lab == "none" or lab == "false" then n = { "", "", "", "", "" } end
  -- Text bleibt lesbar: in Kaesten mitgedreht, sonst waagerecht
  local turn = (phi + 90) % 180 - 90
  local function side(x, y)                   -- Ankerseite fuer eine Richtung vom Geraet weg
    local p = Q(x, y)
    if abs(p[1]) > 1.2 * abs(p[2]) then return p[1] > 0 and "right" or "left" end
    return p[2] > 0 and "above" or "below"
  end
  local function box(x1, y1, x2, y2, t)
    o:poly("rel device", { Q(x1, y1), Q(x2, y1), Q(x2, y2), Q(x1, y2) }, true)
    if t and t ~= "" then o:node("rel clock label,rotate=" .. f(turn), Q((x1 + x2) / 2, (y1 + y2) / 2), t) end
  end
  local function mirror(x1, y1, x2, y2, bx, by, style)
    o:line(join("rel mirror front", style), Q(x1, y1), Q(x2, y2))
    o:line(join("rel mirror back", style), Q(x1 + bx, y1 + by), Q(x2 + bx, y2 + by))
  end
  local function ray(style, x1, y1, x2, y2) o:line("rel ray," .. style, Q(x1, y1), Q(x2, y2)) end
  box(-4.5, -0.5, -2.5, 0.5, n[1])
  box(-1.5, -4, 1.5, -3, step < 6 and n[5] or nil)
  if step >= 6 then
    local k = m.shift ~= nil and num(m.shift, 0) or shiftat(setup(m), phi)
    fringes(o, Q, -1.4, 1.4, -3.9, -3.1, k + 2 * d, 0.55)
    o:line("rel fringe mark", Q(0, -4.15), Q(0, -3.9))
  end
  mirror(-0.5, a1, 0.5, a1, 0, 0.08)
  if abs(d) > 1e-6 then mirror(a2, -0.5, a2, 0.5, 0.08, 0, "rel mirror ghost") end
  mirror(far, -0.5, far, 0.5, 0.08, 0)
  o:line("rel splitter", Q(-0.5, -0.5), Q(0.5, 0.5))
  local e = 0.05
  if step >= 2 then ray("rel ray in", -2.5, 0, 0, 0) end
  if step >= 3 then ray("rel ray 1", -e, e, -e, a1); ray("rel ray 2", e, e, far, e) end
  if step >= 4 then ray("rel ray 1", e, a1, e, e); ray("rel ray 2", far, -e, e, -e) end
  if step >= 5 then ray("rel ray 1", -e, -e, -e, -3); ray("rel ray 2", e, -e, e, -3) end
  if n[2] ~= "" then o:node("rel clock label," .. side(0, 1), Q(0, a1 + 0.12), n[2]) end
  if n[3] ~= "" then o:node("rel clock label," .. side(0, -1), Q(far, -0.55), n[3]) end
  if n[4] ~= "" then
    o:line("rel pointer", Q(0.6, 0.6), Q(1.3, 1.3))
    local p = Q(1, 1)
    o:node("rel clock label," .. (abs(p[1]) < 0.3 and (p[2] > 0 and "above" or "below") or p[1] > 0 and "right" or "left"), Q(1.3, 1.3), n[4])
  end
  if bool(m.lengths, false) then
    o:node("rel clock label," .. side(-1, 0), Q(-0.12, 0.55 * a1), "$l_1$")
    o:node("rel clock label," .. side(0, 1), Q(0.6 * a2, 0.12), "$l_2$")
  end
  if bool(m.arrow, false) then                -- Labor bewegt sich nach rechts, Wind nach links
    local y = max(a1 + 1, abs(s) * far + 0.6, abs(c) * a1 + 1) + (abs(s) > 0.5 and 0.6 or 0)
    o:line("rel wind", { 1, y }, { -1, y })
    o:node("rel clock label,relgreen,above", { 0, y }, de and "„Ätherwind“" or "“ether wind”")
  end
  local t = ""
  if bool(m.result, false) then
    local k = m.shift ~= nil and num(m.shift, 0) or shiftat(setup(m), phi)
    t = de and "Verschiebung: " .. number(k) .. " Streifen" or "Shift: " .. number(k) .. " fringes" end
  local low = min(Q(-1.5, -4)[2], Q(1.5, -4)[2], Q(-4.5, -0.5)[2], Q(-4.5, 0.5)[2], Q(far, 0.5)[2], Q(far, -0.5)[2])
  caption(o, m, W, 0, low - 0.4, t, t)
end

------------------------------------------------------------------------
-- \relFringes: Streifen vor und nach der Drehung
------------------------------------------------------------------------
new("fringes", shiftopts .. "rotate;shift;count;width;height;single;names;values")
function cmd.fringes.draw(W, _, m, rest, o)
  local k = m.shift ~= nil and num(m.shift, 0) or shiftat(setup(m), num(m.rotate, 90))
  local w, h, n = num(m.width, 6), num(m.height, 0.8), max(1, num(m.count, 5))
  local s = w / n
  local function Q(x, y) return { x, y } end
  local t = names(m, W.lang == "de" and "vor der Drehung,nach der Drehung" or "before the rotation,after the rotation")
  local function strip(y, z, name)
    fringes(o, Q, -w / 2, w / 2, y, y + h, z, s)
    o:rect("rel fringe frame", -w / 2, y, w / 2, y + h)
    if name ~= "" then o:node("rel clock label,left", { -w / 2 - 0.05, y + h / 2 }, name) end
  end
  if bool(m.single, false) then strip(0, k, ""); return end
  local gap = 0.55
  strip(h + gap, 0, t[1]); o:stage(2); strip(0, k, t[2])
  local x = k * s
  o:line("rel fringe mark", { 0, h + gap }, { 0, h + 0.05 })
  if abs(x) > 1e-6 and abs(x) <= w / 2 then
    o:line("rel fringe mark", { x, h }, { x, h + 0.45 })
    if abs(x) > 0.3 then o:line("rel velocity", { 0, h + 0.25 }, { x, h + 0.25 }) end
  end
  if bool(m.values, true) then o:node("rel clock label,right", { w / 2 + 0.05, h + gap / 2 }, "$k=\\relnum{" .. K.fmt(k, 6) .. "}$") end
end

------------------------------------------------------------------------
-- \relEtherWind: Geschwindigkeiten im Labor
------------------------------------------------------------------------
new("etherwind", "v;kind;size;values;text")
function cmd.etherwind.draw(W, _, m, rest, o)
  local v, kind, S, de = part(m, 0.3), str(m.kind, "both"), num(m.size, 3), W.lang == "de"
  local n = str(m.values, "formula") == "number"
  local q = sqrt(1 - v * v)
  local function val(x, t) return n and "$\\relnum{" .. K.fmt(x, 6) .. "}\\,c$" or t end
  local tc, tv = "$c$", val(v, "$v$")
  local L, G, B = "rel speed,relred", "rel speed,relgreen", "rel speed,relblue"
  local function label(col, side, x, y, t) o:node("rel clock label," .. col .. "," .. side, { x, y }, t) end
  local x0 = 0
  if kind ~= "along" then
    o:line("rel splitter", { -0.4, -0.4 }, { 0.4, 0.4 })
    o:line(L, { 0, 0 }, { v * S, q * S }); o:line(G, { v * S, q * S }, { 0, q * S }); o:line(B, { 0, 0 }, { 0, q * S })
    label("relred", "right", v * S / 2 + 0.05, q * S / 2, tc)
    label("relgreen", "above", v * S / 2, q * S, tv)
    label("relblue", "left", 0, q * S / 2, val(q, "$\\sqrt{c^2-v^2}$"))
    caption(o, m, W, 0.5 * v * S, -0.5, "Arm quer zur Bewegung", "arm across the motion")
    x0 = 2 * v * S + 2.4
  end
  if kind ~= "across" then
    o:stage(2); local function row(y, x1, x2, t)           -- Licht von x1 nach x2, dazu der Wind nach links
      o:line(L, { x1, y }, { x2, y }); o:line(G, { x2, y - 0.13 }, { x2 - v * S, y - 0.13 })
      o:line(B, { x1, y - 0.6 }, { x2 - v * S, y - 0.6 })
      label("relred", "above", (x1 + x2 - (x2 > x1 and v * S or 0)) / 2, y, tc)
      label("relgreen", "above", x2 - v * S / 2, y + (x2 > x1 and 0 or -0.08), tv)
      label("relblue", "below", (x1 + x2 - v * S) / 2, y - 0.6, t)
    end
    local top = 0.5 + 1.75
    row(top, x0, x0 + S, val(1 - v, "$c-v$"))
    row(top - 1.6, x0 + S, x0, val(1 + v, "$c+v$"))
    label("black", "right", x0 + S + 0.1, top - 0.3, de and "Hinweg" or "out")
    label("black", "right", x0 + S + 0.1, top - 1.9, de and "Rückweg" or "back")
    caption(o, m, W, x0 + S / 2, -0.5, "Arm längs der Bewegung", "arm along the motion")
  end
end

------------------------------------------------------------------------
-- \relEtherPaths: Lichtwege, vom Aether aus gesehen
------------------------------------------------------------------------
new("etherpaths", "v;size;contraction;values;text")
function cmd.etherpaths.draw(W, _, m, rest, o)
  local v, l, de = part(m, 0.4), num(m.size, 2.6), W.lang == "de"
  local con = bool(m.contraction, false)
  local g = LR.gamma(v)
  local l2 = con and l / g or l
  local T1, ta = 2 * l * g, l2 / (1 - v)
  local T2 = ta + l2 / (1 + v)
  local function splitter(x, y, ghost) o:line("rel splitter" .. (ghost and ",rel mirror ghost" or ""), { x - 0.25, y - 0.25 }, { x + 0.25, y + 0.25 }) end
  -- Arm 1 quer zur Bewegung
  for i = 0, 2 do
    local x, st = v * T1 * i / 2, i < 2 and "rel mirror ghost" or nil
    splitter(x, 0, i < 2)
    o:line(join("rel mirror front", i ~= 1 and "rel mirror ghost" or nil), { x - 0.3, l }, { x + 0.3, l })
  end
  o:line("rel ray,rel ray 1", { 0, 0 }, { v * T1 / 2, l }); o:line("rel ray,rel ray 1", { v * T1 / 2, l }, { v * T1, 0 })
  -- Arm 2 laengs: Start, Spiegelung, Rueckkehr untereinander
  o:stage(2); local rows = { { 0, -1.2 }, { ta, -2 }, { T2, -2.8 } }
  for i, r in ipairs(rows) do
    local x, y = v * r[1], r[2]
    o:line("rel arm", { x, y }, { x + l2, y })
    splitter(x, y); o:line("rel mirror front", { x + l2, y - 0.25 }, { x + l2, y + 0.25 })
  end
  o:line("rel ray,rel ray 2", { 0, -1.2 }, { ta, -2 }); o:line("rel ray,rel ray 2", { ta, -2 }, { v * T2, -2.8 })
  o:stage(3); o:line("rel readoff", { v * T1, -0.3 }, { v * T1, -3.3 })
  if abs(T1 - T2) > 0.02 then o:line("rel readoff", { v * T2, -3.05 }, { v * T2, -3.3 }) end
  local right = max(v * T2 + l2, ta) + 0.35
  if bool(m.values, true) then
    local function val(t, x) return "$" .. t .. "=\\relnum{" .. K.fmt(x / l, 6) .. "}\\,l/c$" end
    o:node("rel clock label,relray1,right", { v * T1 + 0.45, l / 2 }, val("t_1", T1))
    o:node("rel clock label,relray2,right", { right, -2 }, val("t_2", T2))
  end
  o:stage(1); o:line("rel velocity,relgreen", { right, -0.75 }, { right + 0.9, -0.75 })
  o:node("rel clock label,relgreen,above", { right + 0.45, -0.75 }, "$\\vec v$")
  local a = con and (de and "Beide kommen gleichzeitig zurück." or "Both beams return simultaneously.")
    or (de and "Der untere Strahl kommt später zurück." or "The lower beam returns later.")
  o:stage(3); caption(o, m, W, right / 2, -3.4, a, a)
end

------------------------------------------------------------------------
-- Diagramme: Verschiebung ueber dem Drehwinkel, Reihenentwicklung
------------------------------------------------------------------------
local function axis(o, p, q, text, side)
  o:line("rel axis,rel axis tip", p, q); o:node("rel axis label," .. side, q, text) end
local function step(range, count)              -- runde Schrittweite
  local z = range / count
  local e = 10 ^ floor(math.log(z, 10))
  for _, k in ipairs{ 1, 2, 5, 10 } do if k * e >= z * 0.999 then return k * e end end
end
new("shiftcurve", "length;wavelength;wind;width;height;bound;names;labels")
function cmd.shiftcurve.draw(W, _, m, rest, o)
  local w, h, de = num(m.width, 8), num(m.height, 3), W.lang == "de"
  local q = setup{ length = m.length, wavelength = m.wavelength, wind = m.wind }
  local top = max(1e-6, shiftat(q, 90))
  local bound = num(m.bound, 0.02)
  local X, Y = function(a) return a / 360 * w end, function(k) return k / top * h end
  o:stage(3); if bound > 0 then o:rect("rel bound", 0, Y(-bound), w, Y(bound)) end
  o:stage(1); axis(o, { 0, 0 }, { w + 0.6, 0 }, de and "Drehwinkel" or "angle of rotation", "right")
  axis(o, { 0, 0 }, { 0, h + 0.7 }, de and "Verschiebung in Streifen" or "shift in fringes", "above")
  for i = 1, 4 do
    o:line("rel tick", { X(90 * i), 0.07 }, { X(90 * i), -0.07 })
    o:node("rel tick label,below", { X(90 * i), Y(-max(0, bound)) }, "$" .. 90 * i .. "^\\circ$")
  end
  local s = step(top, 4)
  for i = 1, floor(top / s + 1e-3) do
    o:line("rel tick", { -0.07, Y(i * s) }, { 0.07, Y(i * s) }); o:node("rel tick label,left", { 0, Y(i * s) }, number(i * s)) end
  o:stage(2); o:run("rel expected", D.graph(function(x) return Y(shiftat(q, x / w * 360)) end, 0, w, w / 24))
  o:stage(3); o:line("rel observed", { 0, 0 }, { w, 0 })
  if bool(m.labels, true) then
    local t = names(m, de and "erwartet nach der Äthertheorie,gemessen" or "expected from the ether theory,observed")
    o:stage(2); o:node("rel clock label,relred,above", { X(180) , h * 1.02 }, t[1])
    o:stage(3); o:node("rel clock label,relblue,above", { X(270), Y(max(0, bound)) + 0.02 }, t[2])
  end
end

new("shiftseries", "order;unit size;labels")
function cmd.shiftseries.draw(W, _, m, rest, o)
  local u, N = num(m["unit size"], 1.2), max(0, min(5, floor(num(m.order, 5))))
  local x1, x2, y1, y2 = -2, 3, -1, 3
  local a, b = { 1 / 2, 5 / 8, 11 / 16, 93 / 128, 193 / 256 }, { "1}{2}x", "5}{8}x^2", "11}{16}x^3", "93}{128}x^4", "193}{256}x^5" }
  axis(o, { x1 * u, 0 }, { x2 * u + 0.3, 0 }, "$x=\\frac{v^2}{c^2}$", "right")
  axis(o, { 0, y1 * u }, { 0, y2 * u + 0.3 }, "$f(x)$", "above")
  for x = x1, x2 do if x ~= 0 then
    o:line("rel tick", { x * u, 0.06 }, { x * u, -0.06 }); o:node("rel tick label,below", { x * u, 0 }, "$" .. x .. "$") end end
  for y = y1, y2 do if y ~= 0 then
    o:line("rel tick", { -0.06, y * u }, { 0.06, y * u }); o:node("rel tick label,left", { 0, y * u }, "$" .. y .. "$") end end
  o:emit("\\begin{scope}")
  o:emit(string.format("\\clip (%s,%s) rectangle (%s,%s);", f(x1 * u), f(y1 * u), f(x2 * u), f(y2 * u)))
  local bb = { o.bb[1], o.bb[2], o.bb[3], o.bb[4] }
  for n = 1, N do
    o:stage(n + 1); local function p(x) local s = 0 for i = n, 1, -1 do s = (s + a[i]) * x end return s end
    local e = x2                               -- nur bis knapp ueber den Rand zeichnen
    while p(e) > y2 * 1.3 do e = e - 0.02 end
    local z = x1
    while abs(p(z)) > y2 * 1.3 do z = z + 0.02 end
    o:run("rel series,rel series " .. n, D.graph(function(x) return u * p(x / u) end, z * u, e * u, 0.2 * u))
  end
  local function F(x) return 1 / (1 - x) - 1 / sqrt(1 - x) end
  o:run("rel series,rel series exact", D.graph(function(x) return u * F(x / u) end, x1 * u, 0.8 * u, 0.1 * u))
  o:emit("\\end{scope}")
  o.bb = bb
  if bool(m.labels, true) then
    local x, y = x2 * u + 2.1, y2 * u
    o:node("rel clock label,rel series exact,draw=none,right", { x, y }, "$\\displaystyle f(x)=\\frac{1}{1-x}-\\frac{1}{\\sqrt{1-x}}$")
    for n = 1, N do
      o:node("rel clock label,rel series " .. n .. ",draw=none,right", { x, y - 0.95 * n }, "$\\displaystyle" .. (n == 1 and "\\approx" or "+") .. "\\frac{" .. b[n] .. "$") end
  end
end

------------------------------------------------------------------------
-- \relAberration
------------------------------------------------------------------------
new("aberration", "v;kind;wind;values;star;text")
function cmd.aberration.draw(W, _, m, rest, o)
  local v0, kind, de = num(m.v, 0.577), str(m.kind, "both"), W.lang == "de"
  local s = v0 < 0 and -1 or 1
  local al = math.atan(part(m, 0.577))
  local function telescope(x, a, style)
    local si, co = math.sin(a), math.cos(a)
    local function Q(p, q) return { x + p * co + q * si, -p * si + q * co } end
    local st = join("rel telescope", style)
    for _, r in ipairs{ { 0.25, 1.5, 2 }, { 0.2, 0.1, 1.5 }, { 0.1, 0, 0.1 } } do
      o:poly(st, { Q(-r[1], r[2]), Q(r[1], r[2]), Q(r[1], r[3]), Q(-r[1], r[3]) }, true) end
  end
  local starred = m.star == nil and "$\\star$" or str(m.star, "")
  local function star(p) o:node("rel star", p, starred) end
  local top, x0 = 4, 0
  if kind ~= "moving" then
    telescope(0, 0)
    o:line("rel starlight", { 0, top - 0.15 }, { 0, -0.1 }); star({ 0, top })
    caption(o, m, W, 0, -0.9, "Stern und Fernrohr\\\\ruhen im Äther", "star and telescope\\\\at rest in the ether")
    x0 = s > 0 and 4 or 4.8
  end
  if kind ~= "rest" then
    o:stage(2); local H, t = 2 * math.cos(al), math.tan(al)
    local function X(x) return x0 + s * x end
    telescope(X(-H * t), s * al, "rel telescope ghost"); telescope(X(0), s * al)
    o:line("rel starlight", { X(0), top - 0.15 }, { X(0), 0 }); star({ X(0), top })
    o:stage(3); local r = min(4.6, 3.6 / math.sin(al))
    local e = { X(r * math.sin(al)), r * math.cos(al) }
    o:line("rel starlight,rel apparent", { X((r - 0.15) * math.sin(al)), (r - 0.15) * math.cos(al) }, { X(0), 0 }); star(e)
    o:node("rel clock label,relred," .. (s > 0 and "right" or "left"), { e[1] + s * 0.1, e[2] }, de and "scheinbarer Ort" or "apparent position")
    local R = 3.1
    o:param("rel arc", function(z) return X(R * math.sin(z)), R * math.cos(z) end,
      function(z) return s * R * math.cos(z), -R * math.sin(z) end, 0, al, 3)
    o:node("rel clock label", { X((R - 0.3) * math.sin(al / 2)), (R - 0.3) * math.cos(al / 2) }, "$\\alpha$")
    o:stage(2); o:line("rel measure", { X(-H * t), -0.25 }, { X(0), -0.25 }); o:node("rel clock label,below", { X(-H * t / 2), -0.25 }, "$v\\,\\Delta t$")
    local y = X(-H * t - 0.4)
    o:line("rel measure", { y, 0 }, { y, H }); o:node("rel clock label," .. (s > 0 and "left" or "right"), { y, H / 2 }, "$c\\,\\Delta t$")
    local q = { X(math.sin(al) + 0.35), math.cos(al) }
    o:line("rel velocity,relgreen", q, { q[1] + s * 0.9, q[2] }); o:node("rel clock label,relgreen,below", { q[1] + s * 0.45, q[2] }, "$\\vec v$")
    caption(o, m, W, X(0), -0.9, "Fernrohr bewegt sich\\\\mit $\\vec v$ im Äther", "telescope moves\\\\with $\\vec v$ in the ether")
    if bool(m.values, false) then
      o:stage(4); local u = num(m.wind, 30)
      o:node("rel text,align=left," .. (s > 0 and "right" or "left"), { X(2.4), 1.2 }, "$\\displaystyle\\tan\\alpha=\\frac{v\\,\\Delta t}{c\\,\\Delta t}=\\frac vc=\\frac{\\relnum{" ..
        K.fmt(u, 4) .. "}}{300\\,000}$\\\\[1.5ex]$\\alpha=\\relnum{" .. K.fmt(T.calcs.aberration{ wind = u }, 4) .. "}''$")
    end
  end
end

------------------------------------------------------------------------
-- \relFizeau
------------------------------------------------------------------------
-- Verschiebung, wenn das Wasser aus der Ruhe in Bewegung kommt: jeder Strahl durchlaeuft
-- beide Rohre der Laenge length (m); speed in m/s, wavelength in nm
local function fizeau(m)
  local n, u, L = num(m.n, 1.333), num(m.speed, 7) / (C * 1000), num(m.length, 1.5)
  local wl = num(m.wavelength, 530) * 1e-9
  local d = u * (1 - 1 / n ^ 2)                -- Mitfuehrung in erster Ordnung, in c
  return { n = n, u = u, drag = d * C * 1000, shift = 2 * L * (1 / (1 / n - d) - 1 / (1 / n + d)) / wl }
end
T.calcs["fizeau shift"] = function(m) return fizeau(m).shift end
T.calcs["drag speed"] = function(m) return LR.drag(num(m.n, 1.333), num(m.v, 0)) end
new("fizeau", "n;speed;length;wavelength;flow;values;names;result;text")
function cmd.fizeau.draw(W, _, m, rest, o)
  local de, z = W.lang == "de", fizeau(m)
  local flow = num(m.flow, 1)
  flow = flow > 0 and 1 or flow < 0 and -1 or 0
  local n = names(m, de and "Lampe,Detektor" or "lamp,detector")
  o:rect("rel water", -2.3, -1.6, 2.3, 1.6); o:rect("rel water,fill=white", -2, -1, 2, 1)
  local a, b, e = 3, 1.3, 0.05
  local function mirror(x, y, d, front, back)  -- Spiegel mit Steigung d
    o:line(front, { x - 0.45, y - d * 0.45 }, { x + 0.45, y + d * 0.45 })
    if back then local k = back * 0.06
      o:line("rel mirror back", { x - 0.45 + k, y - d * (0.45 + k) }, { x + 0.45 + k, y + d * (0.45 - k) }) end
  end
  mirror(-a, b, 1, "rel mirror front", -1); mirror(a, -b, 1, "rel mirror front", 1); mirror(a, b, -1, "rel mirror front", 1)
  mirror(-a, -b, 1, "rel splitter")
  local function route(style, p) for i = 1, #p - 1 do o:line("rel ray," .. style, p[i], p[i + 1]) end end
  o:stage(2); route("rel ray 1", { { -4, -b - e }, { a + e, -b - e }, { a + e, b + e }, { -a - e, b + e }, { -a - e, -2.2 } })
  route("rel ray 2", { { -a + e, -b + e }, { -a + e, b - e }, { a - e, b - e }, { a - e, -b + e }, { -a + e, -b + e }, { -a + e, -2.2 } })
  o:stage(1); if n[1] ~= "" then o:node("rel device,rel clock label,left", { -4, -b }, n[1]) end
  if n[2] ~= "" then o:node("rel device,rel clock label,below", { -a, -2.2 }, n[2]) end
  if flow ~= 0 then
    for _, s in ipairs{ -1, 1 } do o:line("rel flow", { s * 2.15, -s * flow * 0.7 }, { s * 2.15, s * flow * 0.7 }) end
    o:node("rel clock label,relblue,left", { 1.95, 0 }, "$\\vec v$")
  end
  o:stage(3); local kind = str(m.values, "formula")
  local function speed(s)
    s = s * flow
    if kind == "number" then
      return "$\\displaystyle c'=\\frac cn" .. (flow == 0 and "" or (s > 0 and "+" or "-") .. "\\relnum{" .. K.fmt(z.drag, 6) .. "}\\,\\mathrm{m/s}") .. "$" end
    return "$\\displaystyle c'=\\frac cn" .. (flow == 0 and "" or (s > 0 and "+" or "-") .. "v\\left(1-\\frac1{n^2}\\right)") .. "$"
  end
  if kind ~= "none" and kind ~= "false" then
    o:node("rel clock label,relray2", { -0.15, 0 }, speed(-1)); o:node("rel clock label,relray1,below", { 0, -1.65 }, speed(1)) end
  local t = ""
  if bool(m.result, false) then
    local k = number(abs(flow) * z.shift)
    t = de and "Verschiebung: " .. k .. " Streifen" or "Shift: " .. k .. " fringes" end
  o:stage(4); caption(o, m, W, 0, -2.4, t, t)
end

------------------------------------------------------------------------
-- \relExperiments: Experimente und Theorien
------------------------------------------------------------------------
local theories = { -- Name, Gruppe, de, en, Licht, andere Gebiete: + passt, - widerspricht, o keine Aussage
  { "stationary", 1, "ruhender Äther", "stationary ether", "++--++-", "-o+o--" },
  { "contraction", 1, "mit Lorentz-Kontraktion", "with Lorentz contraction", "+++-+++", "+o+o+-" },
  { "dragged", 1, "mitgeführter Äther", "dragged ether", "--+++++", "-ooo+o" },
  { "original", 2, "ursprüngliche Quelle", "original source", "+++++--", "oo-ooo" },
  { "ballistic", 2, "ballistische Quelle", "ballistic source", "+o++---", "oo-ooo" },
  { "new", 2, "neue Quelle", "new source", "+o++--+", "oo-ooo" },
  { "relativity", 3, "Relativitätstheorie", "relativity", "+++++++", "++++++" },
}
local groups = { de = { "Äther", "Emission", "" }, en = { "ether", "emission", "" } }
local rows = {
  light = { de = { "Aberration", "Mitführversuch von Fizeau", "Michelson-Morley", "Kennedy-Thorndike", "bewegte Quellen", "Doppelsterne", "Michelson-Morley mit Sonnenlicht" },
    en = { "aberration", "Fizeau's experiment", "Michelson-Morley", "Kennedy-Thorndike", "moving sources", "binary stars", "Michelson-Morley with sunlight" } },
  other = { de = { "Masse und Geschwindigkeit", "Masse und Energie", "Strahlung bewegter Ladungen", "Zerfall schneller Mesonen", "Trouton-Noble", "unipolare Induktion" },
    en = { "mass and velocity", "mass and energy", "radiation of moving charges", "decay of fast mesons", "Trouton-Noble", "unipolar induction" } },
}
function T.experiments(opts, lang)
  local m = K.parse(opts).map
  local de = lang == "de" and "de" or "en"
  local pick, cols = str(m.theories, "all"), {}
  if pick ~= "all" then for _, x in ipairs(K.splittop(pick)) do
    local hit
    for _, t in ipairs(theories) do if t[1] == K.trim(x) then cols[#cols + 1] = t; hit = true end end
    if not hit then warn("\\relExperiments: Theorie '" .. K.trim(x) .. "' unbekannt") end end end
  if #cols == 0 then cols = theories end
  local kind = str(m.experiments, "all")
  local sym = { ["+"] = "\\relAgree", ["-"] = "\\relDisagree", o = "\\relNeutral" }
  -- Kopf: Gruppen, soweit mehrere Spalten nebeneinander dazugehoeren
  local spec, top, head, i = "l", "", "", 1
  while i <= #cols do
    local j = i
    while cols[j + 1] and cols[j + 1][2] == cols[i][2] do j = j + 1 end
    spec = spec .. "|" .. ("c"):rep(j - i + 1)
    top = top .. "&\\multicolumn{" .. (j - i + 1) .. "}{" .. (j < #cols and "c|" or "c") .. "}{" .. groups[de][cols[i][2]] .. "}"
    i = j + 1
  end
  for _, t in ipairs(cols) do head = head .. "&\\relhead{" .. (de == "de" and t[3] or t[4]) .. "}" end
  local s = "\\begin{tabular}{" .. spec .. "}" .. top .. "\\\\" .. head .. "\\\\\\hline "
  local titles = { light = de == "de" and "Ausbreitung des Lichts" or "propagation of light", other = de == "de" and "andere Gebiete" or "other fields" }
  for g, name in ipairs{ "light", "other" } do
    if kind == "all" or kind == name then
      if kind == "all" then s = s .. "\\textit{" .. titles[name] .. "}" .. ("&"):rep(#cols) .. "\\\\" end
      for r, t in ipairs(rows[name][de]) do
        s = s .. t
        for _, c in ipairs(cols) do s = s .. "&" .. sym[c[4 + g]:sub(r, r)] end
        s = s .. "\\\\"
      end
      if kind == "all" and g == 1 then s = s .. "\\hline " end
    end
  end
  return s .. "\\hline\\end{tabular}"
end
end
