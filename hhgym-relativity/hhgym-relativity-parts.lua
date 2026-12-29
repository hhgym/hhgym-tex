-- hhgym-relativity-parts.lua -- Bausteine fuer die Bibliotheken von hhgym-relativity:
-- Ausschnitt eines Diagramms, Lichtwelle, Blitz, Lampe, Person, Rakete, Panzer, Auto,
-- Achsenkreuz und Kurven
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Aufruf: local P = T.parts(); T ist der Kern aus hhgym-relativity.lua
return function(T)
local K, join, number = T.K, T.join, T.number
local str, num, warn = T.str, T.I.num, T.I.warn
local abs, min, max, floor, pi, sqrt = math.abs, math.min, math.max, math.floor, math.pi, math.sqrt
local LR = require("hhgym-relativity-calc-relativity")
local P = {}

local function f(x) return K.fmt(x, 5) end
local function sgn(x) return x < 0 and -1 or 1 end
local function lerp(p, q, s) return { p[1] + s * (q[1] - p[1]), p[2] + s * (q[2] - p[2]) } end
local function caption(o, m, W, x, y, de, en)
  local t = str(m.text)
  if t == "none" or t == "false" then return end
  t = t or (W.lang == "de" and de or en)
  if t and t ~= "" then o:node("rel text,below", { x, y }, t) end
end
local function velocity(o, style, x, y, u, side)
  local s = sgn(u) * 0.45
  o:line(join("rel velocity", style), { x - s, y }, { x + s, y })
  o:node(join("rel clock label", style, side or "above"), { x, y }, "$\\vec v$")
end

local function ellipse(o, style, p, a, b)
  o:param(style, function(z) return p[1] + a * math.cos(z), p[2] + b * math.sin(z) end,
    function(z) return -a * math.sin(z), b * math.cos(z) end, 0, 2 * pi, 8)
end
local function wave(o, style, p, q)
  local dx, dy = q[1] - p[1], q[2] - p[2]
  local len = sqrt(dx * dx + dy * dy)
  if len < 1e-6 then return end
  local tail = 0.22                         -- gerades Ende mit Pfeilspitze
  local n = floor((len - tail) / 0.26 + 0.5)
  if n < 1 then o:line(style, p, q); return end
  local ex, ey, L, amp = dx / len, dy / len, len - tail, 0.07
  local w = 2 * pi * n
  local run = { { p[1], p[2] } }
  local function P(s) local a = amp * math.sin(w * s)
    return p[1] + L * s * ex - a * ey, p[2] + L * s * ey + a * ex end
  local function dP(s) local a = amp * w * math.cos(w * s)
    return L * ex - a * ey, L * ey + a * ex end
  local N = 4 * n
  for i = 1, N do
    local a, h = (i - 1) / N, 1 / N
    local x0, y0 = P(a); local u0, v0 = dP(a)
    local x1, y1 = P(a + h); local u1, v1 = dP(a + h)
    run[#run + 1] = { x0 + h / 3 * u0, y0 + h / 3 * v0, x1 - h / 3 * u1, y1 - h / 3 * v1, x1, y1 }
  end
  run[#run + 1] = { q[1], q[2] }
  o:run(style, run)
end
local bolt = { { 0, 0 }, { 0.16, 0.42 }, { 0.03, 0.38 }, { 0.2, 0.85 }, { -0.06, 0.85 }, { -0.16, 0.3 }, { -0.02, 0.34 } }
local function flash(o, p, s)                -- Blitz mit Spitze in p, Hoehe s
  local q = {}
  for i, b in ipairs(bolt) do q[i] = { p[1] + s * b[1] / 0.85, p[2] + s * b[2] / 0.85 } end
  o:poly("rel flash", q, true)
end
local function lamp(o, p, r, on)
  ellipse(o, (on and "relred," or "") .. "rel source", p, r, r)
  flash(o, { p[1] - 0.05 * r, p[2] - 0.62 * r }, 1.24 * r)
end
local function person(o, style, p, h, k)     -- p: Fusspunkt, k: Stauchung
  local st = join("rel observer", style)
  local function P(x, y) return { p[1] + k * h * x, p[2] + h * y } end
  o:line(st, P(0, 0.38), P(0, 0.72))
  o:poly(st, { P(-0.14, 0), P(0, 0.38), P(0.14, 0) })
  o:poly(st, { P(-0.17, 0.46), P(0, 0.64), P(0.17, 0.46) })
  ellipse(o, join(st, "fill=white"), P(0, 0.85), k * 0.13 * h, 0.13 * h)
end


-- Ausschnitt x, t, unit fuer Ereignisse {x, ct} des Grundsystems, gesehen im System F;
-- pad: Rand in cm links, unten, rechts, oben; w, h: groesste Breite und Hoehe in cm
function P.fit(F, sc, evs, pad, w, h, c)
  local b
  for _, e in ipairs(evs) do
    local p = LR.tosys(F, e)
    b = b and { min(b[1], p[1]), min(b[2], p[2]), max(b[3], p[1]), max(b[4], p[2]) } or { p[1], p[2], p[1], p[2] }
  end
  local unit = min((w - pad[1] - pad[3]) / max(1e-9, b[3] - b[1]), (h - pad[2] - pad[4]) / max(1e-9, b[4] - b[2]))
  unit = num(sc.unit, unit)
  c = num(sc.c, c or 1)
  return string.format("x=%s:%s,t=%s:%s,unit=%s", f(b[1] - pad[1] / unit), f(b[3] + pad[3] / unit),
    f((b[2] - pad[2] / unit) / c), f((b[4] + pad[4] / unit) / c), f(unit))
end

------------------------------------------------------------------------
-- Koerper von Heck a bis Spitze b (b < a: Fahrt nach links), y: Unterkante, h: Hoehe,
-- k: Stauchung fuer runde Teile. Die Laenge |b - a| gilt genau.
------------------------------------------------------------------------
function P.rocket(o, style, a, b, y, h, k)
  local l, st, m = b - a, join(style, "rel ship"), y + h / 2
  local function X(z) return a + z * l end
  local r = 0.3 * h                          -- halbe Hoehe des Rumpfs
  for _, s in ipairs{ 1, -1 } do             -- Flossen
    o:poly(join(style, "rel ship detail"), { { X(0.3), m + s * r }, { X(0.13), m + s * h / 2 }, { X(0), m + s * h / 2 }, { X(0.07), m + s * r } }, true) end
  o:poly(join(style, "rel ship detail"), { { X(0.08), m + 0.6 * r }, { X(0), m + 0.8 * r }, { X(0), m - 0.8 * r }, { X(0.08), m - 0.6 * r } }, true)
  local run = { { X(0.07), m - r }, { X(0.6), m - r },
    { X(0.78), m - r, X(0.92), m - 0.55 * r, X(1), m }, { X(0.92), m + 0.55 * r, X(0.78), m + r, X(0.6), m + r },
    { X(0.07), m + r }, { X(0.07), m - r } }
  o:run(st, run)
  for _, z in ipairs{ 0.35, 0.5, 0.65 } do
    ellipse(o, join(style, "rel ship window"), { X(z), m }, min(0.1 * h * k, 0.05 * abs(l)), 0.1 * h) end
end
function P.tank(o, style, a, b, y, h, k)
  local l, d = b - a, join(style, "rel ship detail")
  local function X(z) return a + z * l end
  o:poly(join(style, "rel ship"), { { X(0.03), y + 0.36 * h }, { X(0.08), y + 0.62 * h }, { X(0.88), y + 0.62 * h }, { X(0.99), y + 0.36 * h } }, true)
  o:poly(join(style, "rel ship"), { { X(0.25), y + 0.62 * h }, { X(0.3), y + h }, { X(0.56), y + h }, { X(0.63), y + 0.62 * h } }, true)
  o:rect(d, X(0.6), y + 0.77 * h, X(1), y + 0.85 * h)
  o:rect(join(d, "rounded corners=2pt"), X(0), y, X(1), y + 0.4 * h)
  local r = 0.13 * h
  for i = 0, 5 do ellipse(o, join(style, "rel ship window"), { X(0.08 + 0.84 * i / 5), y + 0.2 * h }, min(r * k, 0.07 * abs(l)), r) end
end
function P.car(o, style, a, b, y, h, k)
  local l = b - a
  local function X(z) return a + z * l end
  o:poly(join(style, "rel ship"), { { X(0), y + 0.2 * h }, { X(0), y + 0.6 * h }, { X(0.14), y + 0.63 * h }, { X(0.27), y + h },
    { X(0.6), y + h }, { X(0.75), y + 0.63 * h }, { X(0.98), y + 0.52 * h }, { X(1), y + 0.2 * h } }, true)
  o:poly(join(style, "rel ship window"), { { X(0.2), y + 0.64 * h }, { X(0.3), y + 0.92 * h }, { X(0.42), y + 0.92 * h }, { X(0.42), y + 0.64 * h } }, true)
  o:poly(join(style, "rel ship window"), { { X(0.46), y + 0.64 * h }, { X(0.46), y + 0.92 * h }, { X(0.58), y + 0.92 * h }, { X(0.69), y + 0.64 * h } }, true)
  for _, z in ipairs{ 0.2, 0.8 } do
    ellipse(o, join(style, "rel ship window"), { X(z), y + 0.2 * h }, min(0.2 * h * k, 0.15 * abs(l)), 0.2 * h) end
end
-- Masslinie mit Zahl
function P.measure(o, style, x1, x2, y, text, side)
  if text == "" then return end
  o:line(join("rel measure", style), { x1, y }, { x2, y })
  o:node(join("rel clock label", style, side), { (x1 + x2) / 2, y }, text)
end

------------------------------------------------------------------------
-- Schaubilder: Achsenkreuz ab null, Kurve, Legende
------------------------------------------------------------------------
-- Schrittweite 1, 2, 5, ... mit hoechstens n Schritten bis top
function P.step(top, n)
  local s = 10 ^ floor(math.log(top / n, 10))
  for _, k in ipairs{ 1, 2, 5, 10 } do if k * s * n >= top * (1 - 1e-9) then return k * s end end
  return 10 * s
end
-- Achsenkreuz mit Zahlen; liefert die Abbildungen X und Y
function P.plane(o, w, h, xmax, ymax, xt, yt, xs, ys)
  local function X(x) return x / xmax * w end
  local function Y(y) return y / ymax * h end
  o:line("rel axis,rel axis tip", { 0, 0 }, { w + 0.4, 0 }); o:node("rel axis label,right", { w + 0.4, 0 }, xt)
  o:line("rel axis,rel axis tip", { 0, 0 }, { 0, h + 0.4 }); o:node("rel axis label,above", { 0, h + 0.4 }, yt)
  xs, ys = xs or P.step(xmax, 6), ys or P.step(ymax, 5)
  for i = 1, floor(xmax / xs + 1e-6) do
    o:line("rel tick", { X(i * xs), 0.06 }, { X(i * xs), -0.06 }); o:node("rel tick label,below", { X(i * xs), 0 }, number(i * xs)) end
  for i = 1, floor(ymax / ys + 1e-6) do
    o:line("rel tick", { 0.06, Y(i * ys) }, { -0.06, Y(i * ys) }); o:node("rel tick label,left", { 0, Y(i * ys) }, number(i * ys)) end
  return X, Y
end
-- Kurve aus Punkten fn(s) = x, y; endet an der Oberkante
function P.curve(o, style, X, Y, fn, a, b, xmax, ymax)
  local q, last = {}, nil
  for i = 0, 160 do
    local x, y = fn(a + (b - a) * i / 160)
    if y > ymax or x > xmax then
      if last then
        local s = min(y > last[2] and (ymax - last[2]) / (y - last[2]) or 1, x > last[1] and (xmax - last[1]) / (x - last[1]) or 1)
        q[#q + 1] = { X(last[1] + s * (x - last[1])), Y(last[2] + s * (y - last[2])) } end
      break end
    last = { x, y }; q[#q + 1] = { X(x), Y(y) }
  end
  o:poly(style .. ",line join=round", q)
end
function P.legend(o, x, y, list)
  for i, l in ipairs(list) do
    local z = y - 0.55 * (i - 1)
    if l.at then o:stage(l.at) end           -- Schritt, zu dem die Zeile gehoert
    if l[3] then o:node(l[1], { x + 0.3, z }, "") else o:line(l[1], { x, z }, { x + 0.6, z }) end
    o:node("rel clock label,right", { x + 0.65, z }, l[2]) end
end

-- Interferenzstreifen im Rechteck, Verschiebung k Streifen nach rechts; Q bildet Punkte ab
function P.fringes(o, Q, x1, x2, y1, y2, k, spacing)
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

-- Kleine Helfer fuer die Bibliotheken: names=<Liste>, Abbildung ohne Bezugssysteme, Zahl im Mathesatz
function P.names(m, default)
  local s, d = K.splittop(str(m.names, default)), K.splittop(default)
  for i = 1, #d do s[i] = K.trim(s[i] or d[i]) end
  return s
end
local function flat() return "frames={S},axes=none,ticks=none,unit=1" end
function P.new(name, opts)
  T.cmd[name] = { opts = T.D.set(opts), build = function() return {} end, scene = flat } end
function P.rn(x, digits) return "\\relnum{" .. K.fmt(x, digits or 6) .. "}" end
function P.choice(name, x, list)
  for w in list:gmatch("[^;]+") do if w == x then return x end end
  warn(name .. ": " .. list:gsub(";", ", ")); return (list:match("[^;]+"))
end
function P.speed(x, default)
  local v = num(x, default)
  if abs(v) >= 1 then warn("|v| muss kleiner als c sein"); v = v > 0 and 0.99 or -0.99 end
  return v
end
-- Kreisbogen um p mit Radius r von a bis b (Bogenmass)
function P.arc(o, style, p, r, a, b)
  local sin, cos = math.sin, math.cos
  o:param(style, function(z) return p[1] + r * cos(z), p[2] + r * sin(z) end,
    function(z) return -r * sin(z), r * cos(z) end, a, b, max(1, floor(abs(b - a) / 0.6 + 0.99)))
end

P.f, P.sgn, P.lerp, P.caption, P.velocity = f, sgn, lerp, caption, velocity
P.ellipse, P.wave, P.flash, P.lamp, P.person = ellipse, wave, flash, lamp, person
return P
end
