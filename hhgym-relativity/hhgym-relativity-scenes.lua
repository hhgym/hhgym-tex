-- hhgym-relativity-scenes.lua -- Bibliothek scenes von hhgym-relativity: Zwillinge, Vorbeiflug
-- (Panzer und Graben, Garage, Mast, zwei Raumschiffe), Addition, Hyperlicht, Flotte, Myonen
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Zwillinge, Panzer und Graben, Mast, Addition und Hyperlicht folgen dem Skript
-- "Relativitaetstheorie" von Peter Kreissig; alle Lagen sind berechnet.
return function(T)
local K, D, I = T.K, T.D, T.I
local cmd, str, join, num, warn, number = T.cmd, T.str, T.join, T.I.num, T.I.warn, T.number
local sqrt, abs, min, max, floor, huge = math.sqrt, math.abs, math.min, math.max, math.floor, math.huge
local LR = require("hhgym-base-relativity")
local P = T.parts()
local f, sgn = P.f, P.sgn

local function speed(x, default)
  local v = num(x, default)
  if abs(v) >= 1 then warn("|v| muss kleiner als c sein"); v = v > 0 and 0.99 or -0.99 end
  if abs(v) < 0.01 then warn("|v| muss mindestens 0,01 sein"); v = 0.01 end
  return v
end
local function bool(v, default) return K.bool(v, default) end
local function names(m, default)
  local s, d = K.splittop(str(m.names, default)), K.splittop(default)
  for i = 1, #d do s[i] = K.trim(s[i] or d[i]) end
  return s
end
local function sys(v, x0, t0) return { v = v, x0 = x0 or 0, t0 = t0 or 0 } end
-- System, das rest nennt; list: Name -> System
local function restsys(sc, list)
  local r = str(sc.rest, "S")
  if r:match("^loedel") and list["S'"] then
    local v = list["S'"].v
    return sys(v / (1 + sqrt(1 - v * v)))
  end
  return list[r] or list.S
end
-- zwei bewegte Systeme (Lorentz) in der Szene?
local function moving(W, name, n)
  if #W.order >= (n or 2) and not W.galilei and abs(W.order[2].v) > 1e-6 then return W.order[2].v end
  warn("\\" .. name .. " braucht " .. (n or 2) .. " bewegte Systeme und die Lorentz-Transformation")
end
local function line(W, o, style, a, b) return T.trace(W, o, style, { a, b }) end
local function dot(W, o, style, e)
  local p = T.disp(W, e)
  if T.inside(W, p) then o:node(join("rel event", style), p, "") end
end
local function text(W, o, style, e, s)
  local p = T.disp(W, e)
  if s and s ~= "" and T.inside(W, p) then o:node(style, p, s) end
end
local function round(x) return floor(x + 0.5) end

------------------------------------------------------------------------
-- \relTwins: Reise mit Umkehr und Grusssignalen
------------------------------------------------------------------------
local twinopts = "turn;signals;from;marks;labels;jump;turn text"
cmd.twins = { opts = D.set(twinopts) }
local function trip(m, v)
  local tau = num(m.turn, 20)
  local g = LR.gamma(v)
  return { tau = tau, g = g, U = { g * v * tau, g * tau }, R = { 0, 2 * g * tau }, step = num(m.signals, tau / 4) }
end
function cmd.twins.scene(m, sc)
  local v = speed(sc.v, 0.6)
  local z = trip(m, v)
  local F = { S = sys(0), ["S'"] = sys(v), ["S''"] = sys(-v, z.U[1], z.U[2]) }
  local r = str(sc.rest, "S")
  local A = restsys(sc, F)
  local s = v > 0
  return (string.format("frames={S={x axis=%s},S'={v=%s,x axis=%s},S''={v=%s,origin={(%s,%s)}}},axes=%s,ticks=none,",
      r == "S" and "" or "none", f(v), r == "S'" and "" or "none", f(-v), f(z.U[1]), f(z.U[2]),
      r == "S''" and "S" or r == "S" and "{S,S'}" or "{S,S'}")
    :gsub("x axis=,", ""):gsub("x axis=}", "}"))
    .. P.fit(A, sc, { { 0, 0 }, z.U, z.R }, { s and 0.9 or 1.6, 0.6, s and 1.6 or 0.9, 0.9 }, 7, 9)
end
function cmd.twins.build(W, m)
  local v = W.order[2] and W.order[2].v or 0.6
  if v == 0 then return {} end
  local z = trip(m, v)
  z.U[1], z.U[2], z.R[2] = z.U[1] * W.c, z.U[2] * W.c, z.R[2] * W.c
  W.pts.turn, W.pts.reunion = z.U, z.R
  W.lines.ship = { pts = { { 0, 0 }, z.U, z.R } }
  W.lines.earth = { pts = { { 0, 0 }, z.R } }
  return z
end
function cmd.twins.draw(W, z, m, rest, o)
  local v = moving(W, "relTwins")
  if not v then return end
  local ship, earth = W.lines.ship, W.lines.earth
  local c, total = W.c, 2 * z.tau
  local left, right = v > 0 and "left" or "right", v > 0 and "right" or "left"
  if bool(m.jump, false) then                -- gleichzeitig mit der Umkehr in S' und S''
    o:stage(6)
    local t = z.U[2]
    local J1, J2 = { 0, t * (1 - v * v) }, { 0, t * (1 + v * v) }
    line(W, o, "rel jump", J1, J2)
    line(W, o, join("rel isotemporal", W.order[2].style), z.U, J1)
    line(W, o, join("rel isotemporal", W.order[3] and W.order[3].style or W.order[2].style), z.U, J2)
    for _, J in ipairs{ J1, J2 } do
      dot(W, o, "", J); text(W, o, "rel age," .. left, J, number(J[2] / c)) end
  end
  local from = str(m.from, "both")
  if z.step > 0 and total / z.step <= 400 then
    if from == "both" or from == "earth" then
      o:stage(4)
      for n = 1, math.ceil(2 * z.g * z.tau / z.step - 1e-9) - 1 do
        local a = { 0, n * z.step * c }
        local b = T.hit(W, a, ship, W.ref, 1, 0)
        if b then line(W, o, "rel greeting,rel greeting earth", a, b) end
      end
    end
    if from == "both" or from == "ship" then
      o:stage(5)
      for n = 1, math.ceil(total / z.step - 1e-9) - 1 do
        local a = T.atproper(W, ship, n * z.step * c)
        local b = a and T.hit(W, a, earth, W.ref, 1, 0)
        if b then line(W, o, "rel greeting,rel greeting ship", a, b) end
      end
    end
  end
  o:stage(2)
  T.trace(W, o, "rel twin earth", earth.pts); T.trace(W, o, "rel twin ship", ship.pts)
  o:stage(2)
  o:stage(1); dot(W, o, "", { 0, 0 }); o:stage(2); dot(W, o, "relblue", z.U); dot(W, o, "", z.R)
  if not bool(m.labels, true) then return end
  o:stage(3)
  local marks = num(m.marks, z.tau / 2)
  if marks > 0 and total / marks <= 100 and not bool(m.jump, false) then
    for n = 1, math.ceil(2 * z.g * z.tau / marks - 0.3) - 1 do
      local e = { 0, n * marks * c }
      dot(W, o, "minimum size=2.6pt", e); text(W, o, "rel age," .. left, e, number(n * marks)) end
  end
  if marks > 0 and total / marks <= 100 then
    for n = 1, math.ceil(total / marks - 0.3) - 1 do
      if abs(n * marks - z.tau) > 0.3 * marks then
        local e = T.atproper(W, ship, n * marks * c)
        dot(W, o, "relblue,minimum size=2.6pt", e); text(W, o, "rel age,relblue," .. right, e, number(n * marks)) end
    end
  end
  text(W, o, "rel age," .. left, z.R, number(2 * z.g * z.tau))
  text(W, o, "rel age,relblue," .. right, z.R, number(total))
  local u = str(m["turn text"], W.lang == "de" and "Umkehr" or "turn")
  text(W, o, "rel age,relblue," .. right, z.U, number(z.tau) .. (u ~= "none" and " " .. u or ""))
end
-- Zaehlung: k = Dopplerfaktor; Signale zaehlen bis einschliesslich Wiedersehen
function T.twinstable(opts, lang)
  local m = K.parse(opts).map
  local v = abs(speed(m.v, 0.6))
  local z = trip(m, v)
  local k, s = LR.doppler(v), z.step
  local E, S = 2 * z.g * z.tau, 2 * z.tau    -- vergangene Zeiten
  local function n(t) return floor(t / s + 1e-6) end
  local e1 = n(z.tau)                        -- bis zur Umkehr abgeschickt: kommen langsam an
  local s1 = n(z.g * z.tau * (1 - v))        -- von der Erde, vor der Umkehr empfangen
  local function q(x) return "$\\relnum{" .. K.fmt(x, 6) .. "}$" end
  local de = lang == "de"
  local L = de and { "Erde", "Raumschiff", "abgeschickte Signale", "empfangen im Abstand ", "eigene Uhr", "Uhr des anderen laut Signalen" }
    or { "Earth", "Spaceship", "signals sent", "received at intervals of ", "own clock", "other clock according to signals" }
  local r = { "\\reltoprow{" .. L[1] .. "}{" .. L[2] .. "}" }
  local function row(a, b, c) r[#r + 1] = "\\relrow{" .. a .. "}{" .. b .. "}{" .. c .. "}" end
  row(L[3], q(n(E)), q(n(S)))
  row(L[4] .. q(k * s), q(e1), q(s1))
  row(L[4] .. q(s / k), q(n(S) - e1), q(n(E) - s1))
  row(L[5], q(E), q(S))
  row(L[6], q(n(S) * s), q(n(E) * s))
  return table.concat(r)
end

------------------------------------------------------------------------
-- Vorbeiflug: Koerper (ruht in S') und Luecke (ruht in S), Spitze bei O am Anfang
------------------------------------------------------------------------
local kinds = {
  tank = { v = 0.8, object = 15, gap = 10, c = 1, unit = "m", tunit = "m", ct = true, signal = true,
    de = { "Graben", "Panzer" }, en = { "trench", "tank" },
    dt = { "Der Panzer erreicht den Graben.", "Die Spitze erreicht die andere Seite.", "Das Heck ist am Anfang des Grabens.", "Der Panzer hat den Graben hinter sich.", "Das Signal erreicht das Heck." },
    et = { "The tank reaches the trench.", "The front reaches the other side.", "The rear is at the beginning of the trench.", "The tank has passed the trench.", "The signal reaches the rear." } },
  garage = { v = 0.8, object = 5, gap = 4, c = 1, unit = "m", tunit = "m", ct = true, signal = false,
    de = { "Garage", "Auto" }, en = { "garage", "car" },
    dt = { "Das Auto fährt vorn hinein.", "Das Auto kommt hinten heraus.", "Das Heck ist in der Garage.", "Das Auto ist wieder draußen.", "Das Signal erreicht das Heck." },
    et = { "The car enters at the front.", "The car comes out at the back.", "The rear is inside the garage.", "The car is outside again.", "The signal reaches the rear." } },
  mast = { v = 0.6, object = 100, gap = 0, c = 0.3, unit = "m", tunit = "ns", signal = true,
    de = { "Mast", "Raumschiff" }, en = { "mast", "spaceship" },
    dt = { "Die Spitze ist am Mast, er sendet ein Signal.", "", "Das Heck ist am Mast.", "", "Das Signal erreicht das Heck." },
    et = { "The bow is at the mast, which sends a signal.", "", "The stern is at the mast.", "", "The signal reaches the stern." } },
  ships = { v = 0.8, object = 2.4, gap = 2.4, c = 0.3, unit = "km", tunit = "\\textmu s", signal = false,
    de = { "$R_1$", "$R_2$" }, en = { "$R_1$", "$R_2$" },
    dt = { "Bug trifft Bug.", "Der Bug von %2 ist am Heck von %1.", "Das Heck von %2 ist am Bug von %1.", "Heck trifft Heck.", "Das Signal erreicht das Heck von %2." },
    et = { "Bow meets bow.", "The bow of %2 is at the stern of %1.", "The stern of %2 is at the bow of %1.", "Stern meets stern.", "The signal reaches the stern of %2." } },
}
local passopts = "kind;object;gap;signal;names;events;snapshot;step;time;width;text;values;velocity"
local function kindof(m)
  local k = str(m.kind, "tank")
  if not kinds[k] then warn("kind: tank, garage, mast oder ships"); k = "tank" end
  return kinds[k], k
end
-- alle Ereignisse in {x, ct} des Systems S
local function passage(m, v)
  local d, kind = kindof(m)
  local s, g = sgn(v), LR.gamma(v)
  local L, G = abs(num(m.object, d.object)), abs(num(m.gap, d.gap))
  local a = abs(v)
  local l = L / g
  local z = { d = d, kind = kind, s = s, g = g, L = L, G = G,
    signal = bool(m.signal, d.signal),
    fin = { 0, 0 }, fout = { s * G, G / a }, rin = { 0, l / a }, rout = { s * G, (G + l) / a },
    hit = { -s * l / (1 + a), l / (1 + a) } }
  return z
end
cmd.passage = { opts = D.set(passopts), ownstep = false }
function cmd.passage.scene(m, sc)
  local d = kindof(m)
  local v = speed(sc.v, d.v)
  local z = passage(m, v)
  local A = restsys(sc, { S = sys(0), ["S'"] = sys(v) })
  local evs = { z.fin, z.fout, z.rin, z.rout, LR.fromsys(sys(v), { -z.s * z.L, 0 }), { z.s * z.G, 0 } }
  if str(sc.rest, "S") == "S" then evs[5] = { -z.s * z.L / z.g, 0 } end
  local fit = P.fit(A, sc, evs, { 1, 0.7, 1.1, 1.1 }, 8.5, 8.4, d.c)
  local wide = T.nice(0.95 / tonumber(fit:match("unit=([%d.]+)")))
  return string.format("frames={S,S'={v=%s}},ticks=" .. f(wide) .. ":" .. f(T.nice(0.95 * wide / d.c)) .. ",tick labels=rest,x unit=\\text{%s},t unit=\\text{%s},%s", f(v), d.unit, d.tunit,
    d.ct and "time axis=ct," or "c=" .. d.c .. ",") .. fit
end
function cmd.passage.build(W, m)
  local v = W.order[2] and W.order[2].v or 0
  if v == 0 then return {} end
  local z = passage(m, v)
  W.pts["front-in"], W.pts["front-out"], W.pts["rear-in"], W.pts["rear-out"] = z.fin, z.fout, z.rin, z.rout
  if z.signal then W.pts["signal-in"] = z.hit end
  local function rod(n, F, x1, x2)
    local r = { n = n, F = F, x1 = min(x1, x2), x2 = max(x1, x2), at = {} }
    r.l = { base = LR.fromsys(F, { r.x1, 0 }), v = F.v, frame = F }
    r.r = { base = LR.fromsys(F, { r.x2, 0 }), v = F.v, frame = F }
    W.rods[n], W.lines[n .. "-left"], W.lines[n .. "-right"] = r, r.l, r.r
    return r
  end
  z.object = rod("object", W.order[2], 0, -z.s * z.L)
  z.gap = rod("gap", W.order[1], 0, z.s * z.G)
  return z
end
local function strip(W, o, r, style, name)
  local u = LR.relative(r.F.v, W.rest.v)
  local a, b, B = T.disp(W, r.l.base), T.disp(W, r.r.base), W.box
  if r.x2 > r.x1 then
    local area = T.halfplane(T.rect(B), -1, u, -a[1] + u * a[2])
    area = T.halfplane(area, 1, -u, b[1] - u * b[2])
    if #area > 2 then o:poly(join("rel rod area", style), area, true) end
  end
  for i, L in ipairs{ r.l, r.r } do
    if i == 1 or r.x2 > r.x1 then T.trace(W, o, join("rel worldline", style), T.polyline(W, L)) end end
  if name ~= "" then                         -- Name ueber dem Streifen
    local thin = r.x2 == r.x1                -- einzelne Linie: Name am unteren Ende
    local y = thin and B[2] or B[4]
    local c = (a[1] + b[1]) / 2 + u * (y - (a[2] + b[2]) / 2)
    o:node(join("rel label", style, thin and "below" or "above"), { max(B[1], min(B[3], c)), y + (thin and 0 or 0.32 / W.unit) }, name, true) end
end
function cmd.passage.draw(W, z, m, rest, o)
  local v = moving(W, "relPassage")
  if not v then return end
  local n = names(m, table.concat(z.d[W.lang] or z.d.en, ","))
  strip(W, o, z.gap, "rel gap", n[1])
  o:stage(2); strip(W, o, z.object, "rel object", n[2])
  -- Momentaufnahme im System rest
  local A, snap = W.rest, str(m.snapshot, m.snapshot and "auto" or z.G > 0 and z.signal and "auto" or "none")
  if snap ~= "none" and snap ~= "false" and not A.hidden then
    local t = snap == "auto" and LR.tosys(A, z.fout)[2] or num(snap, 0) * W.c
    o:stage(4)
    local function at(L) local p = T.disp(W, L.base); return p[1] + LR.relative(L.v, A.v) * (t - p[2]) end
    local a, b = at(z.object.l), at(z.object.r)
    o:line("rel snapshot,rel object", { a, t }, { b, t })
    if z.signal and t > 0 then               -- so weit ist das Signal gekommen
      local front, rear = z.s > 0 and b or a, z.s > 0 and a or b
      local x = z.s > 0 and max(rear, -t) or min(rear, t)
      o:line("rel known", { x, t }, { front, t })
    end
  end
  if z.signal then
    o:stage(3); line(W, o, "rel signal", z.fin, z.hit)
    local p = T.disp(W, z.hit)
    if T.inside(W, p) then o:node("rel label,rel signal label," .. (z.s > 0 and "left" or "right"), p, W.lang == "de" and "Signal" or "signal") end
  end
  if bool(m.events, z.kind == "ships" or z.kind == "mast") then
    o:stage(5)
    local list = z.G > 0 and { z.fin, z.fout, z.rin, z.rout } or { z.fin, z.rin }
    local l = { "A", "B", "C", "D" }
    if z.kind == "ships" then list = { z.fin, z.rin, z.fout, z.rout } end
    for i, e in ipairs(list) do dot(W, o, "", e); text(W, o, "rel label," .. (z.s > 0 and "below right" or "below left"), e, "$" .. l[i] .. "$") end
  end
end

------------------------------------------------------------------------
-- \relFlyby: derselbe Vorgang als Bild des Raums, Schritt fuer Schritt
------------------------------------------------------------------------
cmd.flyby = { opts = D.set(passopts), build = cmd.passage.build }
function cmd.flyby.scene(m, sc)
  local d = kindof(m)
  return "frames={S,S'={v=" .. f(speed(sc.v, d.v)) .. "}},axes=none,ticks=none,unit=1,c=" .. d.c
end
function cmd.flyby.draw(W, z, m, rest, o)
  local v = moving(W, "relFlyby")
  if not v then return end
  local A = W.rest == W.order[2] and W.order[2] or W.order[1]
  local own = A == W.order[2]                -- Zuschauer im Koerper
  local d, s = z.d, z.s
  local n = names(m, table.concat(d[W.lang] or d.en, ","))
  local function at(e) return LR.tosys(A, e) end
  local list = {}
  for i, e in ipairs{ z.fin, z.fout, z.rin, z.rout, z.signal and z.hit or nil } do
    if z.G > 0 or (i ~= 2 and i ~= 4) then list[#list + 1] = { at(e)[2], i } end end
  table.sort(list, function(a, b) if abs(a[1] - b[1]) > 1e-9 then return a[1] < b[1] end return a[2] < b[2] end)
  o.total = #list
  local step = max(1, min(#list, round(num(m.step, 1))))
  local t = m.time and num(m.time, 0) * W.c or list[step][1]
  local lo, ld = own and z.L or z.L / z.g, own and z.G / z.g or z.G    -- Laengen im Bild
  -- Lage: Spitze des Koerpers, Anfang der Luecke
  local front, start = own and 0 or v * t, own and -v * t or 0
  local total = own and max(lo, ld) + lo + ld or lo + ld + lo + ld
  local q = num(m.width, 11) / total         -- cm je Laengeneinheit
  local x1, x2, g1, g2 = (front - s * lo) * q, front * q, start * q, (start + s * ld) * q
  local ko, kg = own and 1 or 1 / z.g, own and 1 / z.g or 1
  local left, right = min(x1, x2, g1, g2) - 0.8, max(x1, x2, g1, g2) + 0.8
  local y, h, top, bottom = 0, 1.1, 1.1, -0.2
  local gs, os = "rel gap", "rel object"
  local gmin, gmax = min(g1, g2), max(g1, g2)
  if z.kind == "tank" then
    local dep = -1
    o:poly("rel soil", { { left, 0 }, { gmin, 0 }, { gmin, dep }, { gmax, dep }, { gmax, 0 }, { right, 0 }, { right, dep - 0.35 }, { left, dep - 0.35 } }, true)
    o:poly("rel ground," .. gs, { { left, 0 }, { gmin, 0 }, { gmin, dep }, { gmax, dep }, { gmax, 0 }, { right, 0 } })
    P.tank(o, os, x1, x2, 0.02, h, ko); bottom = dep - 0.35
  elseif z.kind == "garage" then
    o:line("rel ground", { left, 0 }, { right, 0 })
    P.car(o, os, x1, x2, 0.02, 0.95, ko)
    o:line("rel garage," .. gs, { gmin - 0.12 * kg, 1.4 }, { gmax + 0.12 * kg, 1.4 })
    for _, x in ipairs{ gmin, gmax } do o:line("rel readoff," .. gs, { x, 0 }, { x, 1.4 }) end
    top = 1.45
  elseif z.kind == "mast" then
    y = 0.3; top = y + h
    o:line("rel ground", { left, -0.9 }, { right, -0.9 })
    o:poly("rel garage," .. gs, { { g1 - 0.22 * kg, -0.9 }, { g1, 0.15 }, { g1 + 0.22 * kg, -0.9 } })
    P.ellipse(o, gs .. ",fill", { g1, 0.15 }, 0.06, 0.06)
    P.rocket(o, os, x1, x2, y, h, ko); bottom = -0.95
  else
    y = 1.25; top = y + h
    P.rocket(o, gs .. ",rel ship/.append style={fill=relgreen!12}", g2, g1, 0, h, kg)
    P.rocket(o, os, x1, x2, y, h, ko); bottom = -0.05
  end
  if z.signal and t > 1e-9 and t < at(z.hit)[2] + 1e-6 then -- Licht laeuft von der Spitze zum Heck
    local ys = z.kind == "mast" and 0.15 or y + 0.5 * h
    P.wave(o, "rel wave", { 0, ys }, { -s * t * q, ys })
  end
  if z.kind == "mast" and abs(t) < 1e-9 then P.flash(o, { g1, 0.12 }, 0.5) end
  -- Laengen, Namen, Geschwindigkeit
  local val = bool(m.values, true)
  local function len(x) return val and number(x) .. "\\," .. d.unit or "" end
  local above = top + 0.18
  if val then P.measure(o, os, x1, x2, above, n[2] .. ": " .. len(lo), "above")
  else o:node("rel clock label,above," .. os, { (x1 + x2) / 2, top }, n[2]) end
  local below = z.kind == "tank" and -0.75 or bottom - 0.2
  if z.G > 0 then
    if val then
      P.measure(o, gs, g1, g2, below, z.kind == "tank" and len(ld) or n[1] .. ": " .. len(ld), z.kind == "tank" and "above" or "below")
      if z.kind == "tank" then o:node("rel clock label,below," .. gs, { (g1 + g2) / 2, bottom }, n[1]) end
    else o:node("rel clock label,below," .. gs, { (g1 + g2) / 2, bottom }, n[1]) end
  else o:node("rel clock label,below," .. gs, { g1, bottom }, n[1]) end
  if bool(m.velocity, true) then
    if own then P.velocity(o, gs, g1 - s * (z.G > 0 and -0.5 * ld * q or 1.1), z.kind == "mast" and -0.6 or bottom - 0.75, -v, z.kind == "mast" and "above" or "below")
    else P.velocity(o, os, x2 + s * 0.75, y + 0.45 * h, v) end
  end
  local de, en
  if not m.time then
    local function sub(q2) return (q2:gsub("%%(%d)", function(i) return n[tonumber(i)] end)) end
    de, en = sub(d.dt[list[step][2]]), sub(d.et[list[step][2]]) end
  P.caption(o, m, W, (left + right) / 2, bottom - ((own and z.kind ~= "mast") and 1.2 or 0.65), de, en)
end

------------------------------------------------------------------------
-- \relAddition: Geschwindigkeit u' im Diagramm ablesen, oder Bild der Raumschiffe
------------------------------------------------------------------------
cmd.addition = { opts = D.set("kind;u;time;arc;names;values;text;result") , build = function() return {} end }
local function addargs(m, v)
  local u = speed(m.u, 0.8)
  local e = { u * num(m.time, 2.5), num(m.time, 2.5) }
  return u, e, LR.boost(e, v)
end
function cmd.addition.scene(m, sc)
  local v = speed(sc.v, -0.6)
  local u, e, q = addargs(m, v)
  local fr = string.format("frames={S,S'={v=%s},S''={v=%s,x axis=none}},", f(v), f(u))
  if str(m.kind) == "space" then return fr .. "axes=none,ticks=none,unit=1" end
  local S2 = sys(v)
  local A = restsys(sc, { S = sys(0), ["S'"] = S2, ["S''"] = sys(u) })
  local evs = { { 0, 0 }, e, LR.fromsys(S2, { q[1], 0 }), LR.fromsys(S2, { 0, q[2] }), LR.fromsys(A, { 0, 0 }) }
  if str(sc.rest, "S") == "S" then evs[#evs + 1] = { q[1], 0 }; evs[#evs + 1] = { 0, q[2] } end
  return fr .. "ticks=none," .. P.fit(A, sc, evs, { 0.8, 0.8, 1.3, 1.1 }, 9, 7.8)
end
function cmd.addition.draw(W, _, m, rest, o)
  local v = moving(W, "relAddition", 3)
  if not v then return end
  local u = W.order[3].v
  local n = names(m, W.lang == "de" and "Erde,$R_1$,$R_2$" or "Earth,$R_1$,$R_2$")
  local w = LR.relative(u, v)
  if str(m.kind) == "space" then
    local own = W.rest == W.order[2]
    local V = own and { 0, -v, w } or { v, 0, u }   -- R1, Erde, R2
    local mode = str(m.values, "formula")
    local function arrow(x, y, a, style, name)
      if abs(a) < 1e-9 then return end
      local l = 1.6 * a
      o:line("rel velocity," .. style, { x, y }, { x + l, y })
      o:node("rel clock label,above," .. style, { x + l / 2, y },
        mode == "number" and number(a) .. "$\\,c$" or name)
    end
    local x1, x2 = sgn(v) * 3.4, sgn(u) * 3.4
    local y2 = sgn(v) == sgn(u) and 1.6 or -0.45
    P.ellipse(o, "rel ship,relgreen,fill=relgreen!15", { 0, 0 }, 0.6, 0.6)
    o:node("rel clock label", { 0, 0 }, n[1])
    local function rocket(x, y, dir, style, name, a, sym)
      P.rocket(o, style, x - dir * 0.9, x + dir * 0.9, y, 0.9, 1)
      o:node("rel clock label,below," .. style, { x, y }, name)
      arrow(x - 0.8 * a, y + 1.1, a, style, sym)
    end
    o:stage(2); rocket(x1, -0.45, sgn(v), W.order[2].style, n[2], V[1], "$\\vec v$")
    o:stage(3); rocket(x2, y2, sgn(u), W.order[3].style, n[3], V[3], own and "$\\vec u\\,'$" or "$\\vec u$")
    o:stage(1); arrow(-0.8 * V[2], 0.75, V[2], "relgreen!70!black", "$-\\vec v$")
    if str(m.text) then P.caption(o, m, W, 0, -1.1) end
    return
  end
  local _, e = addargs({ u = f(u), time = m.time }, v)
  e = { u * e[2] * W.c, e[2] * W.c }
  local F = W.order[2]
  local q = LR.tosys(F, e)
  o:stage(3); cmd.readoff.draw(W, { F = F, e = e }, { arc = tostring(bool(m.arc, not W.rest.hidden) and W.rest ~= F) }, "", o)
  o:stage(2); dot(W, o, W.order[3].style, e)
  -- Namen der drei Reisenden an ihren Zeitachsen
  local s = bool(m.result, true)
  if s then
    o:stage(4)
    local B = W.box
    local r = "$u'=\\dfrac{" .. "\\relnum{" .. K.fmt(q[1], 6) .. "}}{\\relnum{" .. K.fmt(q[2] / W.c, 6) .. "}}" ..
      (W.c == 1 and "\\,c" or "") .. "=\\relnum{" .. K.fmt(w, 6) .. "}\\,c$"
    o:node("rel text,below," .. F.style, { (B[1] + B[3]) / 2, B[2] - 0.1 / W.unit }, r)
  end
  o:stage(1)
  for i, G in ipairs(W.order) do
    if i <= 3 and n[i] ~= "" then
      local p = T.runs(W.box, { T.disp(W, { 0, 0 }), T.disp(W, { G.v * W.big, W.big }) })[1]
      if p then
        local z = P.lerp(p[1], p[#p], 0.8)
        o:node(join("rel label", G.style, LR.relative(G.v, W.rest.v) < 0 and "left" or "right"), z, n[i]) end
    end
  end
end

------------------------------------------------------------------------
-- \relTachyon: Hyperlichtsignal hin und zurueck
------------------------------------------------------------------------
cmd.tachyon = { opts = D.set("distance;speed;return speed;names;readoff;verdict") }
local function tachyon(m, v)
  local d, w = num(m.distance, 11), abs(num(m.speed, 3))
  local w2 = abs(num(m["return speed"], w))
  if w <= v then warn("\\relTachyon: Das Signal muss schneller sein als B"); w = v + 1 end
  local t = d / (w - v)
  local B = sys(v, d, 0)                     -- B startet bei x = d zur Zeit 0
  local E = { w * t, t }
  local e = LR.tosys(B, E)
  -- Rueckweg in B: x' = -w2 (t' - e2), trifft A bei x = 0
  local function g(x) local p = LR.tosys(B, { 0, x }); return p[1] + w2 * (p[2] - e[2]) end
  local a, b = g(0), g(1)
  local r = abs(b - a) > 1e-9 and { 0, -a / (b - a) } or nil
  return { d = d, B = B, E = E, R = r, own = e[2] }
end
function cmd.tachyon.scene(m, sc)
  local v = speed(sc.v, 0.8)
  local z = tachyon(m, v)
  local A = restsys(sc, { S = sys(0), ["S'"] = z.B })
  return string.format("frames={S,S'={v=%s,origin={(%s,0)}}},ticks=none,", f(v), f(z.d)) ..
    P.fit(A, sc, { { 0, 0 }, { z.d, 0 }, z.E, z.R or { 0, 0 } }, { 1.2, 1, 1.4, 1 }, 10, 9)
end
function cmd.tachyon.build(W, m)
  local v = W.order[2] and W.order[2].v or 0.8
  local z = tachyon(m, v)
  for _, p in ipairs{ z.E, z.R or {} } do if p[1] then p[1], p[2] = p[1] * W.c, p[2] * W.c end end
  W.pts.A, W.pts.B, W.pts.reply = { 0, 0 }, z.E, z.R
  return z
end
function cmd.tachyon.draw(W, z, m, rest, o)
  if not moving(W, "relTachyon") then return end
  local c, de = W.c, W.lang == "de"
  local n = names(m, "$A$,$B$")
  local st = W.order[2].style
  o:stage(2); line(W, o, "rel signal,rel tachyon", { 0, 0 }, z.E)
  if bool(m.readoff, true) then
    o:stage(3)
    line(W, o, "rel isotemporal," .. W.order[1].style, z.E, { 0, z.E[2] })
    dot(W, o, "", { 0, z.E[2] }); text(W, o, "rel age,left", { 0, z.E[2] }, number(z.E[2] / c)) end
  o:stage(4); if z.R then line(W, o, "rel signal,rel tachyon", z.E, z.R) end
  o:stage(1); dot(W, o, "", { 0, 0 }); text(W, o, "rel label,below left", { 0, 0 }, n[1])
  dot(W, o, st, { z.d * c, 0 }); text(W, o, "rel age,below right", { z.d * c, 0 }, number(z.d))
  o:stage(2); dot(W, o, st, z.E); text(W, o, (W.rest == W.order[1] and "rel label,above left," or "rel label,right,") .. st, z.E, n[2] .. ", $t'=$ " .. number(z.own / W.c))
  if not z.R then return end
  o:stage(4); dot(W, o, "relred", z.R); text(W, o, "rel age,relred,left", z.R, number(z.R[2] / c))
  if bool(m.verdict, true) then
    o:stage(5)
    local t = z.R[2] / c
    local B = W.box
    local s = de and "Die Antwort kommt " .. number(abs(t)) .. (t < 0 and " \\textbf{vor}" or " nach") .. " der Frage an."
      or "The reply arrives " .. number(abs(t)) .. (t < 0 and " \\textbf{before}" or " after") .. " the question."
    o:node("rel paradox,below" .. (t < 0 and "" or ",black"), { (B[1] + B[3]) / 2, B[2] }, s)
  end
end

------------------------------------------------------------------------
-- \relFleet: Raumschiffe beschleunigen auf ein Lichtsignal des mittleren
------------------------------------------------------------------------
cmd.fleet = { opts = D.set("count;distance;boost;names") , build = function() return {} end }
local function fleet(m, v)
  local N, d = max(2, round(num(m.count, 3))), num(m.distance, 2)
  local b = speed(m.boost, 0.4)
  local z = { b = b, F = sys(v), K = {}, n = N }
  z.T = (N - 1) / 2 * d
  for i = 1, N do z.K[i] = { (i - (N + 1) / 2) * d, z.T } end
  return z
end
function cmd.fleet.scene(m, sc)
  local v = speed(sc.v, 0.4)
  local z = fleet(m, v)
  local w = LR.add(z.b, v)
  local A = restsys(sc, { S = sys(0), ["S'"] = z.F, ["S''"] = sys(w) })
  local evs = {}
  for _, k in ipairs(z.K) do
    evs[#evs + 1] = LR.fromsys(z.F, { k[1], -0.4 * z.T })
    evs[#evs + 1] = LR.fromsys(z.F, { k[1] + 1.5 * z.T * z.b, 2.5 * z.T }) end
  return string.format("frames={S,S'={v=%s},S''={v=%s}},axes=rest,ticks=none,", f(v), f(w))
    .. P.fit(A, sc, evs, { 0.6, 0.5, 0.8, 1 }, 8, 8.5)
end
function cmd.fleet.draw(W, _, m, rest, o)
  local v = moving(W, "relFleet")
  if not v then return end
  if W.order[3] then m = setmetatable({ boost = f(LR.relative(W.order[3].v, v)) }, { __index = m }) end
  local z = fleet(m, v)
  local F, st = z.F, W.order[2].style
  local own = m.names and K.splittop(str(m.names)) or {}
  local function at(x, t) return LR.fromsys(F, { x, t }) end
  local ends = at(0, 0)
  o:stage(3); line(W, o, join("rel isotemporal", st), at(z.K[1][1] - 0.35 * z.T, z.T), at(z.K[z.n][1] + 0.35 * z.T, z.T))
  o:stage(1)
  for i, k in ipairs(z.K) do
    local q = T.trace(W, o, "rel fleet", { at(k[1], -W.big), at(k[1], z.T), at(k[1] + z.b * W.big, z.T + W.big) })
    local name = own[i] or "$R_{" .. i .. "}$"
    if q and name ~= "" then o:node("rel label,above,relblue", { q[#q][1], q[#q][2] + 0.32 / W.unit }, name) end
  end
  for i, k in ipairs(z.K) do
    o:stage(2); if abs(k[1]) > 1e-9 then line(W, o, "rel signal", ends, at(k[1], abs(k[1]))) end
    o:stage(3); dot(W, o, "relblue", at(k[1], z.T))
  end
  o:stage(2); dot(W, o, "relred", ends)
end

------------------------------------------------------------------------
-- \relMuon: Myonen aus der oberen Atmosphaere
------------------------------------------------------------------------
cmd.muon = { opts = D.set("height;lifetime;size;values;text"), build = function() return {} end }
local clight = 0.299792458                   -- km je Mikrosekunde
local function muon(m, v)
  local h, tau, g = num(m.height, 10), num(m.lifetime, 2.2), LR.gamma(v)
  local t = h / (v * clight)
  return { h = h, g = g, tau = tau, free = v * clight * tau, range = g * v * clight * tau, t = t, own = t / g,
    part = math.exp(-t / g / tau) }
end
function cmd.muon.scene(m, sc)
  return "frames={S,S'={v=" .. f(abs(speed(sc.v, 0.998))) .. "}},axes=none,ticks=none,unit=1"
end
function cmd.muon.draw(W, _, m, rest, o)
  local v = moving(W, "relMuon")
  if not v then return end
  local z, H = muon(m, abs(v)), num(m.size, 4.5)
  local own, de = W.rest == W.order[2], W.lang == "de"
  local h = own and z.h / z.g or z.h         -- Hoehe der Atmosphaere im Bild
  local q, w = H / h, 1.9
  o:rect("rel air", -w, 0, w, H)
  o:rect("rel soil", -w, -0.35, w, 0); o:line("rel ground", { -w, 0 }, { w, 0 })
  o:node("rel muon", { 0, H }, ""); o:node("rel clock label,relred,above", { 0, H + 0.08 }, "$\\mu$")
  o:line("rel measure", { -w - 0.3, 0 }, { -w - 0.3, H })
  local function km(x) return number(x) .. "\\,km" end
  o:node("rel clock label,left", { -w - 0.3, H / 2 }, km(h))
  -- Weg waehrend einer mittleren Lebensdauer: im System der Erde mit und ohne Zeitdilatation
  local function range(x, r, style, name)
    local cut = r > 1.0001 * h
    local y = cut and 0 or H - r * q
    o:line("rel range," .. style .. (y > H - 0.25 and ",-" or ""), { x, H - 0.1 }, { x, y })
    o:node("rel text," .. style .. (cut and ",below" or y < 0.6 and ",right" or ",below"),
      { x + (cut and 0 or y < 0.6 and 0.1 or 0), cut and -0.38 or y + (y < 0.6 and 0.3 or 0) }, name .. km(r))
  end
  if own then
    o:stage(3); range(-0.9, z.free, W.order[2].style, "$v\\tau=$ "); o:stage(2)
    o:line("rel velocity", { w + 0.35, 0.1 }, { w + 0.35, 1 })
    o:node("rel clock label,right", { w + 0.35, 0.55 }, "$\\vec v$")
  else
    o:stage(3); range(-1.05, z.free, "black!60", "$v\\tau=$ ")
    o:stage(4); range(1.05, z.range, W.order[2].style, "$\\gamma v\\tau=$ "); o:stage(2)
    o:line("rel velocity,relred", { 0, H - 0.15 }, { 0, H - 1.05 })
    o:node("rel clock label,relred,right", { 0, H - 0.6 }, "$\\vec v$")
  end
  local a = de and (own and "Sicht des Myons" or "Sicht der Erde") or (own and "Seen by the muon" or "Seen from the Earth")
  local b = de and "Flugzeit " or "time of flight "
  if bool(m.values, true) then
    a = a .. "\\\\" .. b .. number(own and z.own or z.t) .. "\\,\\textmu s" ..
      "\\\\" .. (de and "Es kommen an: " or "Arriving: ") .. number(100 * z.part) .. "\\,\\%" end
  o:stage(5); P.caption(o, m, W, 0, -0.95, a, a)
end

------------------------------------------------------------------------
-- \relCalc
------------------------------------------------------------------------
-- Anteil der Myonen, die nach dem Weg height ankommen
T.calcs["muon fraction"] = function(m) return muon(m, abs(speed(m.v, 0.998))).part end
end
