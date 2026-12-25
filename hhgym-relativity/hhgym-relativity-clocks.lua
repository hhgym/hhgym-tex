-- hhgym-relativity-clocks.lua -- Bibliothek clocks von hhgym-relativity:
-- Zeigeruhren, Lichtuhr, Uhrenpaare, Synchronisation, Zeitdilatation, Laengenmessung, Zug
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Die Vorgaenge folgen dem Skript "Relativitaetstheorie" von Peter Kreissig (Kapitel 6);
-- Zeigerstellungen, Abstaende und Lichtwege sind berechnet.
--
-- Zwei Arten von Abbildungen: relDilation und relLength sind Raumzeitdiagramme, die
-- uebrigen zeigen den Raum zu einem Zeitpunkt des Systems rest (eine Einheit = unit cm).
return function(T)
local K, D, I = T.K, T.D, T.I
local cmd, str, join, num, warn, number = T.cmd, T.str, T.join, T.I.num, T.I.warn, T.number
local sqrt, abs, min, max, floor, pi = math.sqrt, math.abs, math.min, math.max, math.floor, math.pi
local LR = require("hhgym-base-relativity")

local function f(x) return K.fmt(x, 5) end
local function speedof(sc)
  local v = num(sc.v, 0.6)
  if abs(v) >= 1 then warn("|v| muss kleiner als c sein"); v = v > 0 and 0.95 or -0.95 end
  return v
end
local function spatial(m, sc)
  return "frames={S,S'={v=" .. f(speedof(sc)) .. "}},axes=none,ticks=none,unit=1"
end
-- System der Betrachtung A, das andere B und dessen Geschwindigkeit gegen A
local function pair(W, name)
  local A, B = W.order[1], W.order[2]
  if not B or W.galilei then
    warn("\\" .. name .. " braucht zwei Systeme und die Lorentz-Transformation"); return nil end
  if W.rest == B then return B, A, LR.relative(A.v, B.v) end
  if W.rest ~= A then warn("\\" .. name .. ": rest muss eines der ersten beiden Systeme sein") end
  return A, B, LR.relative(B.v, A.v)
end
local function names(m, default)
  local s, d = K.splittop(str(m.names, default)), K.splittop(default)
  for i = 1, #d do s[i] = K.trim(s[i] or d[i]) end
  return s
end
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

------------------------------------------------------------------------
-- Bausteine: Ellipse, Zifferblatt, Lichtwelle, Blitz, Person
------------------------------------------------------------------------
local function ellipse(o, style, p, a, b)
  o:param(style, function(z) return p[1] + a * math.cos(z), p[2] + b * math.sin(z) end,
    function(z) return -a * math.sin(z), b * math.cos(z) end, 0, 2 * pi, 8)
end
-- Zeigeruhr: kleiner Zeiger dreht sich in turn Zeiteinheiten einmal, grosser in einer
local function dial(o, p, r, time, q)
  local st, k = q.style, q.squeeze or 1
  local function at(a, l) return { p[1] + k * l * r * math.sin(a), p[2] + l * r * math.cos(a) } end
  ellipse(o, join(st, "rel dial"), p, k * r, r)
  for i = 0, 11 do
    local a = i * pi / 6
    o:line(join("rel dial tick", st), at(a, i % 3 == 0 and 0.8 or 0.88), at(a, 0.98))
  end
  if q.hands > 0 and time then
    time = floor(time * 1e7 + 0.5) / 1e7       -- 3,9999999 soll nicht "fast vier" zeigen
    o:line(join("rel hour hand", st), p, at(2 * pi * time / q.turn, q.hands > 1 and 0.5 or 0.72))
    if q.hands > 1 then o:line(join("rel hand", st), p, at(2 * pi * (time % 1), 0.78)) end
  end
  ellipse(o, join(st, "rel dial center"), p, k * 0.09 * r, 0.09 * r)
end
local clockopts = "turn;hands;size;values;time unit"
local function clockstyle(m, size)
  local h = str(m.hands, "2")
  return { hands = (h == "false" or h == "none") and 0 or h == "true" and 2 or num(h, 2),
    turn = num(m.turn, 12), size = num(m.size, size) }
end
local function reading(m, t)
  t = abs(t) < 5e-7 and 0 or t
  local u = str(m["time unit"])
  return number(t) .. (u and "\\," .. u or "")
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

------------------------------------------------------------------------
-- \relClock{Ereignis | Zeit}: Zeigeruhr im Diagramm oder allein
------------------------------------------------------------------------
local side = { left = { -1, 0 }, right = { 1, 0 }, above = { 0, 1 }, below = { 0, -1 }, center = { 0, 0 },
  ["above left"] = { -0.71, 0.71 }, ["above right"] = { 0.71, 0.71 },
  ["below left"] = { -0.71, -0.71 }, ["below right"] = { 0.71, -0.71 } }
-- Uhr neben der Stelle p (Groessen in cm); Wert und Name stehen am Zifferblatt
local function placed(W, o, p, time, F, m, q, pos, rest)
  local r = q.size / W.unit
  local d = side[pos] or side.right
  local gap = pos == "center" and 0 or r + 0.13 / W.unit
  local c = { p[1] + d[1] * gap, p[2] + d[2] * gap }
  q.style = join(F.style, rest)
  dial(o, c, r, time, q)
  if K.bool(m.values, false) then
    -- Zahl aussen, vom Ereignis weg
    local below = pos == "below" or pos == "center"
    o:node(join("rel clock value", q.style, below and "below" or d[2] > 0.9 and "above" or d[1] < 0 and "left" or "right"),
      { c[1] + (below and 0 or d[2] > 0.9 and 0 or sgn(d[1]) * r), c[2] + (below and -r or d[2] > 0.9 and r or 0) },
      reading(m, time))
  end
  return c, r
end
cmd.clock = { opts = D.set("at;time;position;" .. clockopts) }
function cmd.clock.build(W, m, a)
  local F, s = T.frame(W, m), str(a[1], "")
  local t = not W.pts[s] and K.eval(s)
  if t then return { F = F, t = t, e = T.event(W, m.at or "(0,0)", F), free = true } end
  local e = T.event(W, s, F)
  return { F = F, e = e, t = num(m.time) or e and T.R.tosys(F, e)[2] / W.c }
end
function cmd.clock.draw(W, e, m, rest, o)
  if not e.e then return end
  local p = T.disp(W, e.e)
  if not e.free and not T.inside(W, p) then return end
  local c, r = placed(W, o, p, e.t, e.F, m, clockstyle(m, 0.4),
    str(m.position, e.free and "center" or "right"), rest)
  if m.label then
    o:node(join("rel clock label", e.F.style, rest, str(m["label position"], "above")), { c[1], c[2] + r }, str(m.label, "")) end
end

------------------------------------------------------------------------
-- \relLightClock: Lichtuhr, bewegte Lichtuhr, Wegdreieck
------------------------------------------------------------------------
cmd.lightclock = { opts = D.set("kind;length;time;names;values;dimensions;time unit"),
  build = function() return {} end, scene = spatial }
-- Hoehe des Lichts nach s halben Ticks
local function bounce(s) s = s % 2 return s <= 1 and s or 2 - s end
local function zigzag(s, P)                 -- Wegpunkte bis s halbe Ticks
  local p = { P(0) }
  for i = 1, floor(s - 1e-9) do p[#p + 1] = P(i) end
  if s > 1e-9 then p[#p + 1] = P(s) end
  return p
end
local function beam(o, p)
  if #p > 1 then o:poly("rel beam", p) else o:node("rel photon", p[1], "") end
end
function cmd.lightclock.draw(W, e, m, rest, o)
  local kind = str(m.kind, "moving")
  local H = num(m.length, 2)
  local st1 = W.order[1].style
  local dims = K.bool(m.dimensions, true)
  if kind == "detail" or kind == "simple" then
    local w = kind == "detail" and 1 or 0.6
    local y0 = kind == "detail" and 0.45 or 0
    local L = y0 + H
    o:rect("rel case", 0, 0, w, L)
    if kind == "detail" then
      local n = names(m, "S,E")
      o:rect("rel case", 0, 0, w / 2, y0); o:rect("rel case", w / 2, 0, w, y0)
      o:node("rel clock label", { w / 4, y0 / 2 }, n[1]); o:node("rel clock label", { 3 * w / 4, y0 / 2 }, n[2])
    end
    o:line("rel mirror", { 0, L }, { w, L })
    local d = kind == "detail" and w / 4 or 0.06
    o:line("rel beam", { w / 2 - d, y0 }, { w / 2, L - 0.04 })
    o:line("rel beam", { w / 2, L - 0.04 }, { w / 2 + d, y0 })
    if dims then
      o:line("rel measure", { w + 0.25, y0 }, { w + 0.25, L })
      o:node("rel clock label,right", { w + 0.25, y0 + H / 2 }, "$l$") end
    return
  end
  local A, B, v = pair(W, "relLightClock")
  if not A then return end
  if W.rest ~= W.order[1] then warn("\\relLightClock zeigt immer die Sicht des ersten Systems")
    A, B, v = W.order[1], W.order[2], -v end
  local g = LR.gamma(v)
  if kind == "triangle" then
    local x = v * g * H
    local t = str(m.values, "formula") == "number"
      and { number(g), number(abs(v) * g), number(1) } or { "$c\\,t$", "$v\\,t$", "$c\\,t'$" }
    local s = sgn(v)
    local q = 0.18
    o:poly("rel dial tick", { { x - s * q, 0 }, { x - s * q, q }, { x, q } })
    o:line("rel triangle,relred", { 0, 0 }, { x, H })
    o:line(join("rel triangle", B.style), { x, 0 }, { x, H })
    o:line(join("rel triangle", A.style), { 0, 0 }, { x, 0 })
    o:node("rel label,relred," .. (s > 0 and "above left" or "above right"), { x / 2, H / 2 }, t[1])
    o:node(join("rel label", A.style, "below"), { x / 2, 0 }, t[2])
    o:node(join("rel label", B.style, s > 0 and "right" or "left"), { x, H / 2 }, t[3])
    return
  end
  if kind ~= "moving" then warn("kind: moving, detail, simple oder triangle") end
  -- time: Anzeige der bewegten Uhr in Ticks (ein Tick = hin und zurueck)
  local s = 2 * max(0, num(m.time, 0.5))
  local x, w, y = v * g * s * H, 0.3, H + 1.3
  local n = names(m, "$A'$,$A$,$B$")
  local show = K.bool(m.values, false)
  local function name(i, t) return n[i] .. (show and (n[i] ~= "" and "\\\\" or "") .. reading(m, t) or "") end
  local function case(style, cx, cy) o:rect(style, cx - w, cy, cx + w, cy + H) end
  if s > 1e-9 then case(join("rel case ghost", B.style), 0, y) end
  case(join("rel case", B.style), x, y)
  beam(o, zigzag(s, function(z) return { v * g * z * H, y + H * bounce(z) } end))
  o:node(join("rel clock label", "align=center", B.style, "above"), { x, y + H }, name(1, s / 2))
  if dims and abs(x) > 0.3 then
    o:line(join("rel velocity", A.style), { 0, y - 0.14 }, { x, y - 0.14 })
    o:node(join("rel clock label", A.style, "below"), { x / 2, y - 0.14 }, "$v\\,t$")
  end
  -- synchronisierte Uhren des ersten Systems: am Start und dort, wo A' jetzt ist
  local z = s * g
  local places = s > 1e-9 and abs(x) > 2 * w and { 0, x } or { 0, s <= 1e-9 and sgn(v) * max(1, abs(v) * g * H) or nil }
  for i, cx in ipairs(places) do
    case(join("rel case", A.style), cx, 0)
    local k = z > 1e-9 and min(0.12, 0.09 * z) or 0
    beam(o, zigzag(z, function(q) return { cx + k * (z > 0 and 2 * q / z - 1 or 0), H * bounce(q) } end))
    o:node(join("rel clock label", "align=center", A.style, "below"), { cx, 0 }, name(1 + i, z / 2))
  end
end

------------------------------------------------------------------------
-- \relClocks: zwei Reihen synchronisierter Uhren begegnen sich
------------------------------------------------------------------------
cmd.clocks = { opts = D.set("step;time;distance;moving distance;count;exact;contraction;names;text;velocity;" .. clockopts),
  build = function() return {} end, scene = spatial }
local letters = { "A", "B", "C", "D", "E", "F", "G", "H" }
local function defaultnames(F, i)
  local pr = F.name:match("('*)$") or ""
  return "$" .. (letters[i] or "U_{" .. i .. "}") .. pr .. "$"
end
-- Reihe von Uhren: Zifferblatt, Wert, Name; dir = 1 oben, -1 unten
local function rowclock(o, m, q, c, dir, F, name, time, extra, squeeze)
  q.style, q.squeeze = join(F.style, extra), squeeze
  dial(o, c, q.size, time, q)
  local t = name
  if K.bool(m.values, false) then
    local r = time and reading(m, time) or ""
    t = dir > 0 and "{\\scriptsize " .. r .. "}\\\\" .. name or name .. "\\\\{\\scriptsize " .. r .. "}" end
  o:node(join("rel clock label", "align=center", q.style, dir > 0 and "above" or "below"), { c[1], c[2] + dir * q.size }, t)
end
function cmd.clocks.draw(W, e, m, rest, o)
  local A, B, u = pair(W, "relClocks")       -- B bewegt sich mit u
  if not A then return end
  if abs(u) < 1e-6 then warn("\\relClocks braucht v ungleich 0"); return end
  local q, g, s = clockstyle(m, 0.42), LR.gamma(u), sgn(u)
  local d, N = num(m.distance, 3), max(1, floor(num(m.count, 2)))
  local dm = num(m["moving distance"], g * d) / g     -- Abstand der bewegten Uhren im Bild
  local step = num(m.step, 2)
  local t = num(m.time) or (step - 1) * d / (abs(u) * W.c)
  local exact = K.bool(m.exact, true)
  local up = B == W.order[2] and 1 or -1     -- S' oben, S unten
  local h = q.size + 0.13
  local own = m.names and K.splittop(str(m.names)) or {}
  local function name(F, i)                  -- names: erst alle von S, dann alle von S'
    return own[(F == W.order[1] and 0 or N) + i] or defaultnames(F, i) end
  local lo, hi
  for i = 1, N do
    local x = s * d * (i - 1)
    lo, hi = min(lo or x, x), max(hi or x, x)
    rowclock(o, m, q, { x, -up * h }, -up, A, name(A, i), t)
  end
  local shift = u * W.c * t
  local squeeze = K.bool(m.contraction, false) and 1 / g or 1
  local front, back = shift, shift
  for i = 1, N do
    local x = shift - s * dm * (i - 1)
    back = x
    lo, hi = min(lo, x), max(hi, x)
    -- Lorentz: t' = t/gamma - u x'/c^2; ohne exact zeigen alle dasselbe wie A'
    local own_x = (x - shift) * g
    local time = t / g - (exact and u * own_x / W.c or 0)
    rowclock(o, m, q, { x, up * h }, up, B, name(B, i), time, nil, squeeze)
  end
  if K.bool(m.velocity, true) then
    -- vor der vordersten bewegten Uhr
    velocity(o, B.style, front + s * (q.size + 0.75), up * h, u, up > 0 and "above" or "below") end
  if str(m.text) then
    caption(o, m, W, (lo + hi) / 2, -h - q.size - (K.bool(m.values, false) and 0.85 or 0.5)) end
end

------------------------------------------------------------------------
-- \relClockSync: Uhren mit einem Lichtblitz aus der Mitte starten
------------------------------------------------------------------------
cmd.clocksync = { opts = D.set("step;time;pairs;distance;names;text;velocity;contraction;" .. clockopts),
  build = function() return {} end, scene = spatial }
function cmd.clocksync.draw(W, e, m, rest, o)
  local A, B, u = pair(W, "relClockSync")
  if not A then return end
  local two = floor(num(m.pairs, 2)) > 1
  local a, s, g = num(m.distance, 4) / 2, sgn(u), LR.gamma(u)
  local t1, t2, t3 = a / (1 + abs(u)), a, a / (1 - abs(u))   -- Lichtwege c*t bis zu den Uhren
  local times = two and { 0, t1, t2, t3 } or { 0, a / 2, a }
  local step = max(1, min(#times, floor(num(m.step, #times) + 0.5)))
  local t = m.time and num(m.time, 0) * W.c or times[step]
  local q = clockstyle(m, 0.42)
  local h = two and q.size + 0.2 or 0
  local up = B == W.order[2] and 1 or -1
  local n = names(m, "$A$,$B$,$A'$,$B'$")
  -- in S steht A links und B rechts, in S' umgekehrt (B' faehrt hinterher)
  local function name(F, x)
    if F == W.order[1] then return x * (W.order[2].v < 0 and -1 or 1) < 0 and n[1] or n[2] end
    return x * (W.order[2].v < 0 and -1 or 1) < 0 and n[4] or n[3]
  end
  local list = {}
  for _, x in ipairs{ -a, a } do
    list[#list + 1] = { F = A, x = x, y = two and -up * h or 0, dir = two and -up or 1, start = a, rate = 1, k = 1, n = name(A, x) }
    if two then
      list[#list + 1] = { F = B, x = x + u * t, y = up * h, dir = up, start = x * s < 0 and t1 or t3, rate = 1 / g,
        k = K.bool(m.contraction, false) and 1 / g or 1, n = name(B, x) } end
  end
  if t > 1e-9 then                           -- Licht nach beiden Seiten, zu beiden Reihen
    for _, x in ipairs{ -1, 1 } do
      if two then
        for _, y in ipairs{ -1, 1 } do wave(o, "rel wave", { 0, 0 }, { x * t, y * h }) end
      else wave(o, "rel wave", { 0, 0 }, { x * max(0.02, t - (t >= a - 1e-9 and q.size or 0)), 0 }) end
    end
  end
  local lo, hi = -a, a
  for _, c in ipairs(list) do
    lo, hi = min(lo, c.x), max(hi, c.x)
    local now = abs(t - c.start) < 1e-6 * a
    rowclock(o, m, q, { c.x, c.y }, c.dir, c.F, c.n, max(0, t - c.start) * c.rate / W.c, now and "rel clock start" or nil, c.k)
  end
  lamp(o, { 0, 0 }, 0.27, t < 1e-9)
  if two and K.bool(m.velocity, true) then
    velocity(o, B.style, u * t, up * (h + 0.1), u, up > 0 and "above" or "below") end
  local de, en
  if not m.time then
    local r1, r2, l1, l2 = name(A, -1), name(A, 1), name(B, -s), name(B, s)
    if two then
      de = ({ "Die Lampe blitzt auf.", "Das Licht erreicht zuerst " .. l1 .. ".",
        r1 .. " und " .. r2 .. " starten gleichzeitig.", "Das Licht holt " .. l2 .. " zuletzt ein." })[step]
      en = ({ "The lamp flashes.", "The light reaches " .. l1 .. " first.",
        r1 .. " and " .. r2 .. " start simultaneously.", "The light catches up with " .. l2 .. " last." })[step]
    else
      de = ({ "Die Lampe blitzt auf.", "Das Licht ist unterwegs.", "Beide Uhren starten gleichzeitig." })[step]
      en = ({ "The lamp flashes.", "The light is on its way.", "Both clocks start simultaneously." })[step]
    end
  end
  caption(o, m, W, (lo + hi) / 2, -h - q.size - (two and (K.bool(m.values, false) and 0.85 or 0.5) or 0.1), de, en)
end

------------------------------------------------------------------------
-- Raumzeitdiagramme: Ausschnitt aus Ereignissen von S, gesehen im System rest
------------------------------------------------------------------------
local function window(v, sc, evs, pad, size)
  local rest = str(sc.rest, "S")
  local w = rest == "S'" and v or 0
  if rest:match("^loedel") then w = v / (1 + sqrt(1 - v * v)) end
  local b = { 0, 0, 0, 0 }
  for _, e in ipairs(evs) do
    local p = LR.boost(e, w)
    b = { min(b[1], p[1]), min(b[2], p[2]), max(b[3], p[1]), max(b[4], p[2]) }
  end
  -- pad in cm: links, unten, rechts, oben
  local unit = min((size - pad[1] - pad[3]) / max(1e-6, b[3] - b[1]), (size - pad[2] - pad[4]) / max(1e-6, b[4] - b[2]))
  unit = num(sc.unit, unit)
  local c = num(sc.c, 1)
  return string.format("frames={S,S'={v=%s}},x=%s:%s,t=%s:%s,unit=%s,ticks=none", f(v),
    f(b[1] - pad[1] / unit), f(b[3] + pad[3] / unit), f((b[2] - pad[2] / unit) / c), f((b[4] + pad[4] / unit) / c), f(unit))
end
local function segment(W, o, style, a, b) T.trace(W, o, style, { a, b }) end

------------------------------------------------------------------------
-- \relDilation: eine Uhr gegen einen Satz synchronisierter Uhren
------------------------------------------------------------------------
cmd.dilation = { opts = D.set("distance;reciprocal;names;" .. clockopts), build = function() return {} end }
function cmd.dilation.scene(m, sc)
  local v = speedof(sc)
  if abs(v) < 0.05 then warn("\\relDilation braucht |v| >= 0,05"); v = 0.05 end
  local d = num(m.distance, 3) * sgn(v)
  local t = d / v
  return window(v, sc, { { 0, 0 }, { d, 0 }, { d, t }, { 0, t } }, { 1.5, 1.2, 1.9, 0.9 }, 8.2)
end
function cmd.dilation.draw(W, e, m, rest, o)
  local A, B = W.order[1], W.order[2]
  if not B or W.galilei or abs(B.v) < 1e-6 then warn("\\relDilation braucht zwei bewegte Systeme (Lorentz)"); return end
  local v, g = B.v, LR.gamma(B.v)
  local s = sgn(v)
  local d = num(m.distance, 3) * s
  local t = d / v
  local n = names(m, "$A$,$B$,$A'$")
  local q = clockstyle(m, 0.36)
  local vm = { values = m.values == nil and "true" or m.values, ["time unit"] = m["time unit"] }
  local right, left = s > 0 and "right" or "left", s > 0 and "left" or "right"
  local E, Z, G = { d, t }, { 0, t }, { 0, t / (g * g) }
  segment(W, o, join("rel worldline", A.style), { d, -W.big }, { d, W.big })
  segment(W, o, join("rel isotemporal", A.style), Z, E)
  local rec = K.bool(m.reciprocal, false)
  if rec then segment(W, o, join("rel isotemporal", B.style), G, E) end
  local function clock(ev, F, time, pos, name, under)
    local p = T.disp(W, ev)
    if not T.inside(W, p) then return end
    local c, r = placed(W, o, p, time / W.c, F, vm, q, pos)
    if name ~= "" then o:node(join("rel clock label", F.style, under and "below" or "above"), { c[1], c[2] + (under and -r or r) }, name) end
  end
  for _, p in ipairs{ { 0, 0 }, E, Z } do o:node("rel event", T.disp(W, p), "") end
  if rec then o:node("rel event", T.disp(W, G), "") end
  clock({ 0, 0 }, A, 0, "below " .. left, ""); clock({ 0, 0 }, B, 0, "below " .. right, "")
  clock(Z, A, t, left, n[1]); clock(E, A, t, right, n[2], true); clock(E, B, t / g, "above " .. left, n[3])
  if rec then clock(G, A, t / (g * g), left, n[1]) end
end

------------------------------------------------------------------------
-- \relLength: Laenge eines bewegten Koerpers messen
------------------------------------------------------------------------
cmd.length = { opts = D.set("length;wrong;values;texts;wrong text"), build = function() return {} end }
-- Koerper ruht in F, gemessen wird in G: Ereignisse im Grundsystem
local function lengths(W1, F, G, l0, wrong)
  local u = LR.relative(G.v, F.v)
  local r = { proper = LR.fromsys(F, { l0, 0 }), moving = LR.fromsys(F, { l0, u * l0 }), l = l0 / LR.gamma(u) }
  if wrong then                              -- rechtes Ende erst zur Zeit wrong (in G) notiert
    r.x = r.l - u * wrong
    r.late, r.foot = LR.fromsys(G, { r.x, wrong }), LR.fromsys(G, { r.x, 0 })
  end
  return r
end
function cmd.length.scene(m, sc)
  local v, l0 = speedof(sc), num(m.length, 3)
  local S, S2 = { v = 0, x0 = 0, t0 = 0 }, { v = v, x0 = 0, t0 = 0 }
  local F, G = S2, S
  if str(m.frame) == "S" then F, G = S, S2 end
  local wrong = m.wrong and num(m.wrong, 0.4 * l0)
  local r = lengths(nil, F, G, l0, wrong)
  local list = { { 0, 0 }, r.proper, r.moving, r.late, r.foot }
  if wrong then list = { { 0, 0 }, r.proper, r.moving, r.late, r.foot } end
  return window(v, sc, list, { 0.7, 1.1, 1.3, 1.5 }, 6)
end
function cmd.length.draw(W, e, m, rest, o)
  local B = W.order[2]
  if not B or W.galilei then warn("\\relLength braucht zwei Systeme und die Lorentz-Transformation"); return end
  local F = T.frame(W, m, B)
  local G = F == B and W.order[1] or B
  local l0 = num(m.length, 3)
  local wrong = m.wrong and num(m.wrong, 0.4 * l0 / W.c) * W.c
  local r = lengths(W, F, G, l0, wrong)
  local u = LR.relative(F.v, W.rest.v)
  local L, R0 = T.disp(W, LR.fromsys(F, { 0, 0 })), T.disp(W, r.proper)
  local area = T.halfplane(T.rect(W.box), -1, u, -L[1] + u * L[2])
  area = T.halfplane(area, 1, -u, R0[1] - u * R0[2])
  if #area > 2 then o:poly(join("rel rod area", F.style), area, true) end
  for _, x in ipairs{ 0, l0 } do
    segment(W, o, join("rel worldline", F.style), LR.fromsys(F, { x, -W.big }), LR.fromsys(F, { x, W.big })) end
  local texts = K.splittop(str(m.texts, "$l$,$l_0$"))
  local mode = str(m.values, "formula")
  if mode == "number" then texts = { number(r.l), number(l0) } elseif mode == "none" then texts = { "", "" } end
  local function measured(p, H, text, sidey)
    local a, b = T.disp(W, LR.fromsys(H, { 0, 0 })), T.disp(W, p)
    o:line(join("rel rod", H.style), a, b)
    o:node(join("rel event", H.style), a, ""); o:node(join("rel event", H.style), b, "")
    local c = lerp(a, b, 0.5)
    local w = math.atan(b[2] - a[2], b[1] - a[1])
    if text ~= "" then
      o:node(join("rel label", H.style, "anchor=" .. K.fmt(math.deg(w) + (sidey > 0 and -90 or 90), 2)),
        { c[1] - sidey * 0.04 / W.unit * math.sin(w), c[2] + sidey * 0.04 / W.unit * math.cos(w) }, text) end
  end
  -- die Beschriftungen stehen aussen: obere Strecke oben, untere unten
  local hi = T.disp(W, r.proper)[2] > T.disp(W, r.moving)[2]
  measured(r.proper, F, texts[2] or "", hi and 1 or -1)
  measured(r.moving, G, texts[1] or "", hi and -1 or 1)
  if wrong then
    local p, q = T.disp(W, r.late), T.disp(W, r.foot)
    o:line("rel readoff,rel wrong", p, q)
    o:node("rel event,rel wrong", p, ""); o:node("rel foot,rel wrong", q, "")
    local text = str(m["wrong text"], mode == "number" and number(r.x) or W.lang == "de" and "falsch" or "wrong")
    o:node("rel label,rel wrong," .. (hi and "below" or "above") .. (hi and (r.x > r.l and " right" or " left") or ""), q, text)
  end
end

------------------------------------------------------------------------
-- \relTrain: Einsteins Zug, Blitze an den Enden oder Lampe in der Mitte
------------------------------------------------------------------------
cmd.train = { opts = D.set("kind;step;time;length;names;text;velocity;observers"),
  build = function() return {} end, scene = spatial }
function cmd.train.draw(W, e, m, rest, o)
  local S, Z = W.order[1], W.order[2]
  if not pair(W, "relTrain") then return end
  local v = Z.v
  local view = W.rest == Z and Z or S
  local kind, s, g = str(m.kind, "lightning"), sgn(v), LR.gamma(v)
  if kind ~= "lightning" and kind ~= "lamp" then warn("kind: lightning oder lamp"); kind = "lightning" end
  local l0 = num(m.length, 6)                -- Eigenlaenge des Zugs
  local h = l0 / 2 / g                       -- halbe Laenge am Bahndamm
  local n = names(m, "$M$,$M'$")
  -- Ereignisse {x, ct} am Bahndamm; Zugmitte und M treffen sich in (0, 0)
  local function at(x, t) return LR.tosys({ v = view.v, x0 = 0, t0 = 0 }, { x, t }) end
  local a = abs(v)
  local list, sources
  if kind == "lightning" then
    local front, rear = at(s * h, 0), at(-s * h, 0)
    sources = { { front, -s }, { rear, s } }
    list = view == S and { { 0, "Beide Blitze schlagen gleichzeitig ein.", "Both flashes strike simultaneously." } }
      or { { front[2], "Der Blitz schlägt zuerst vorn ein.", "The lightning strikes the front first." },
           { rear[2], "Jetzt schlägt der Blitz hinten ein.", "Now the lightning strikes the rear." } }
    list[#list + 1] = { at(v * h / (1 + a), h / (1 + a))[2], n[2] .. " sieht den vorderen Blitz.", n[2] .. " sees the flash at the front." }
    list[#list + 1] = { at(0, h)[2], n[1] .. " sieht beide Blitze gleichzeitig.", n[1] .. " sees both flashes simultaneously." }
    list[#list + 1] = { at(v * h / (1 - a), h / (1 - a))[2], n[2] .. " sieht den hinteren Blitz.", n[2] .. " sees the flash at the rear." }
  else
    sources = { { { 0, 0 }, 1 }, { { 0, 0 }, -1 } }
    list = { { 0, "Die Lampe in der Mitte blitzt auf.", "The lamp in the middle flashes." } }
    if view == S then
      list[2] = { h / (1 + a), "Das Licht erreicht zuerst das hintere Ende.", "The light reaches the rear end first." }
      list[3] = { h / (1 - a), "Das Licht erreicht das vordere Ende.", "The light reaches the front end." }
    else list[2] = { l0 / 2, "Das Licht erreicht beide Enden gleichzeitig.", "The light reaches both ends simultaneously." } end
  end
  for i, x in ipairs(list) do x.i = i end
  table.sort(list, function(p, q) if abs(p[1] - q[1]) > 1e-9 then return p[1] < q[1] end return p.i < q.i end)
  local step = max(1, min(#list, floor(num(m.step, 1) + 0.5)))
  local t = m.time and num(m.time, 0) * W.c or list[step][1]
  -- Lage zur Zeit t im System der Betrachtung
  local u = view == S and v or -v            -- Geschwindigkeit des anderen Systems
  local kt, ks = view == S and 1 / g or 1, view == S and 1 or 1 / g
  local mid, dam = view == S and v * t or 0, view == S and 0 or -v * t
  local half = kt * l0 / 2
  local y0, y1, level = 0.32, 1.72, 1.1
  -- Bahndamm, Zug
  local lo, hi = min(mid - half, dam - ks * h) - 0.6, max(mid + half, dam + ks * h) + 0.6
  for _, q in ipairs(sources) do if t > q[1][2] - 1e-9 then lo, hi = min(lo, q[1][1] - 0.3), max(hi, q[1][1] + 0.3) end end
  o:line(join("rel ground", S.style), { lo, 0 }, { hi, 0 })
  o:rect(join(Z.style, "rel train"), mid - half, y0, mid + half, y1)
  local nw = max(2, 2 * floor(l0 / 2.4 + 0.5))      -- Fenster, in der Mitte frei
  for i = 1, nw do
    local c = (i - 0.5) / nw * 2 - 1
    c = c * 0.93
    if abs(c) * l0 / 2 > 0.75 then
      local ww = kt * min(0.4, 0.5 * l0 / nw)
      o:rect(join(Z.style, "rel train window"), mid + c * half - ww / 2, 1.2, mid + c * half + ww / 2, 1.55) end
  end
  for _, c in ipairs{ -0.8, -0.55, 0.55, 0.8 } do
    ellipse(o, join(Z.style, "rel wheel"), { mid + c * half, 0.18 }, kt * 0.18, 0.18) end
  -- Licht: im Zug, bei Blitzen auch am Bahndamm
  local watch = kind == "lightning" and K.bool(m.observers, true)
  local py, ph = -1.35, 1
  for _, q in ipairs(sources) do
    local p, d = q[1], q[2]
    local len = t - p[2]
    if len > 1e-9 then
      -- bis zum anderen Zugende bzw. zur anderen Brandspur (Lage stop, Geschwindigkeit w)
      local function ray(y, stop, w)
        local reach = (stop - w * len - p[1]) / (d - w)
        local cut = reach < len - 1e-6
        wave(o, cut and "rel wave,-" or "rel wave", { p[1], y }, { p[1] + d * min(len, reach), y })
      end
      ray(0.85, mid + d * half, view == S and v or 0)
      if watch then ray(-0.62, dam + d * ks * h, view == S and 0 or -v) end
    end
  end
  if watch then
    person(o, Z.style, { mid, y0 + 0.05 }, ph, kt)
    o:node(join("rel clock label", Z.style, "above"), { mid, y1 }, n[2])
  end
  if watch then
    person(o, S.style, { dam, py }, ph, ks)
    o:node(join("rel clock label", S.style, "below"), { dam, py }, n[1])
  end
  if kind == "lightning" then
    for i, q in ipairs(sources) do
      local len, d = t - q[1][2], i == 1 and s or -s
      if len > -1e-9 then
        local x1, x2 = mid + d * half, dam + d * ks * h
        o:line("rel scorch", { x2, -0.12 }, { x2, 0.08 })       -- Brandspur am Damm und am Zug
        o:line("rel scorch", { x1, y0 + 0.25 }, { x1, y1 - 0.25 })
        if len < 1e-6 then flash(o, { x1, y1 - 0.2 }, 1.1) end
      end
    end
  else lamp(o, { mid, 0.85 }, 0.24, t < 1e-9) end
  if K.bool(m.velocity, true) then
    if view == S then velocity(o, Z.style, mid + s * (half - 0.7), y1 + 0.2, u)
    else velocity(o, S.style, dam - s * (ks * h - 0.6), watch and -0.95 or -0.25, u, "below") end
  end
  caption(o, m, W, (lo + hi) / 2, watch and py - 0.4 or view == Z and K.bool(m.velocity, true) and -0.65 or -0.15, not m.time and list[step][2] or nil, not m.time and list[step][3] or nil)
end

------------------------------------------------------------------------
-- \relCalc: Zeitdilatation, Laenge, Gangunterschied (c = 1)
------------------------------------------------------------------------
local function g(m) return LR.gamma(speedof{ v = m.v or "0" }) end
-- t: Zeit der synchronisierten Uhren, tau: Zeit der einzelnen Uhr
T.calcs.dilation = function(m) return m.tau and num(m.tau, 1) * g(m) or num(m.t, 1) / g(m) end
T.calcs.length = function(m) return num(m.length, 1) / g(m) end
T.calcs.offset = function(m) return num(m.distance, 1) * speedof{ v = m.v or "0" } end
end
