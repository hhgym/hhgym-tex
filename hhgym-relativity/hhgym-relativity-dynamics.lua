-- hhgym-relativity-dynamics.lua -- Bibliothek dynamics von hhgym-relativity: Lorentzfaktor,
-- Energie, Impuls, Versuch von Bertozzi, Bahn im Magnetfeld, Stoesse, Compton-Effekt,
-- gleichmaessig beschleunigte Rakete, Bells Raumschiffe
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Grenzgeschwindigkeit, Magnetfeld, Impulsvergleich und kinetische Energie folgen dem Skript
-- "Relativitaetstheorie" von Peter Kreissig.
return function(T)
local K, D = T.K, T.D
local cmd, str, num, warn, number, join = T.cmd, T.str, T.I.num, T.I.warn, T.number, T.join
local sqrt, abs, min, max, floor, pi = math.sqrt, math.abs, math.min, math.max, math.floor, math.pi
local sin, cos, rad, deg = math.sin, math.cos, math.rad, math.deg
local LR = require("hhgym-base-relativity")
local P = T.parts()
local f, caption = P.f, P.caption
local MEV = 0.51099895                       -- Ruheenergie des Elektrons
local GYEAR = 1.03226                        -- Erdbeschleunigung in Lichtjahren je Jahr^2
local CB = 299.792458                        -- r in m = p in MeV/c / (CB * B in T)

local function bool(v, default) return K.bool(v, default) end
local function speed(x, default)
  local v = num(x, default)
  if abs(v) >= 1 then warn("|v| muss kleiner als c sein"); v = v > 0 and 0.99 or -0.99 end
  return v
end
local function names(m, default)
  local s, d = K.splittop(str(m.names, default)), K.splittop(default)
  for i = 1, #d do s[i] = K.trim(s[i] or d[i]) end
  return s
end
local function choice(name, x, list)
  for w in list:gmatch("[^;]+") do if w == x then return x end end
  warn(name .. ": " .. list:gsub(";", ", ")); return (list:match("[^;]+"))
end
local function flat() return "frames={S},axes=none,ticks=none,unit=1" end
local function new(name, opts) cmd[name] = { opts = D.set(opts), build = function() return {} end, scene = flat } end
local function rn(x) return "\\relnum{" .. K.fmt(x, 6) .. "}" end
local function arc(o, style, p, r, a, b)
  o:param(style, function(z) return p[1] + r * cos(z), p[2] + r * sin(z) end,
    function(z) return -r * sin(z), r * cos(z) end, a, b, max(1, floor(abs(b - a) / 0.6 + 0.99)))
end
-- Schrittweite 1, 2, 5, ... mit hoechstens n Schritten bis top
local function step(top, n)
  local s = 10 ^ floor(math.log(top / n, 10))
  for _, k in ipairs{ 1, 2, 5, 10 } do if k * s * n >= top * (1 - 1e-9) then return k * s end end
  return 10 * s
end
-- Achsenkreuz mit Zahlen; liefert die Abbildungen X und Y
local function plane(o, w, h, xmax, ymax, xt, yt, xs, ys)
  local function X(x) return x / xmax * w end
  local function Y(y) return y / ymax * h end
  o:line("rel axis,rel axis tip", { 0, 0 }, { w + 0.4, 0 }); o:node("rel axis label,right", { w + 0.4, 0 }, xt)
  o:line("rel axis,rel axis tip", { 0, 0 }, { 0, h + 0.4 }); o:node("rel axis label,above", { 0, h + 0.4 }, yt)
  xs, ys = xs or step(xmax, 6), ys or step(ymax, 5)
  for i = 1, floor(xmax / xs + 1e-6) do
    o:line("rel tick", { X(i * xs), 0.06 }, { X(i * xs), -0.06 }); o:node("rel tick label,below", { X(i * xs), 0 }, number(i * xs)) end
  for i = 1, floor(ymax / ys + 1e-6) do
    o:line("rel tick", { 0.06, Y(i * ys) }, { -0.06, Y(i * ys) }); o:node("rel tick label,left", { 0, Y(i * ys) }, number(i * ys)) end
  return X, Y
end
-- Kurve aus Punkten fn(s) = x, y; endet an der Oberkante
local function curve(o, style, X, Y, fn, a, b, xmax, ymax)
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
local function legend(o, x, y, list)
  for i, l in ipairs(list) do
    local z = y - 0.55 * (i - 1)
    if l[3] then o:node(l[1], { x + 0.3, z }, "") else o:line(l[1], { x, z }, { x + 0.6, z }) end
    o:node("rel clock label,right", { x + 0.65, z }, l[2]) end
end
local function words(W) return W.lang == "de" and { "relativistisch", "klassisch", "Messung" } or { "relativistic", "classical", "measurement" } end

------------------------------------------------------------------------
-- Rechnung ohne Bild. mass: Ruheenergie in MeV, energy: kinetische Energie in MeV
------------------------------------------------------------------------
local function mass(m) return max(1e-9, num(m.mass, MEV)) end
local function impulse(T0, M) return sqrt(T0 * (T0 + 2 * M)) end
T.calcs["kinetic energy"] = function(m) return (LR.gamma(speed(m.v, 0)) - 1) * num(m.mass, 1) end
T.calcs["momentum"] = function(m) local v = speed(m.v, 0) return LR.gamma(v) * v * num(m.mass, 1) end
T.calcs["energy"] = function(m) return LR.gamma(speed(m.v, 0)) * num(m.mass, 1) end
T.calcs["speed"] = function(m) return LR.kinspeed(max(0, num(m.energy, 1)) / mass(m)) end
T.calcs["classical speed"] = function(m) return sqrt(2 * max(0, num(m.energy, 1)) / mass(m)) end
T.calcs["radius"] = function(m) return 100 * impulse(max(0, num(m.energy, 10)), mass(m)) / (CB * num(m.field, 2)) end
T.calcs["classical radius"] = function(m) return 100 * sqrt(2 * mass(m) * max(0, num(m.energy, 10))) / (CB * num(m.field, 2)) end

local function flight(m, tau)                -- Flug nach der Eigenzeit tau: x, t, Hoechsttempo
  local a = max(1e-6, abs(num(m.a, 1))) * GYEAR
  if bool(m.brake, false) then
    local x, t, v = LR.accelerated(a, tau / 2)
    return 2 * x, 2 * t, v end
  return LR.accelerated(a, tau)
end
T.calcs["rocket distance"] = function(m) return (flight(m, num(m.time, 1))) end
T.calcs["rocket time"] = function(m) return (select(2, flight(m, num(m.time, 1)))) end
T.calcs["rocket speed"] = function(m) return (select(3, flight(m, num(m.time, 1)))) end

------------------------------------------------------------------------
-- \relSpeedCurve: eine Groesse ueber v/c
------------------------------------------------------------------------
new("speedcurve", "quantity;width;height;max;mark;labels;classical")
local quantities = {
  gamma = { "$\\gamma$", LR.gamma, function() return 1 end, 5, 1 },
  contraction = { "$\\frac{l}{l_0}$", function(v) return 1 / LR.gamma(v) end, function() return 1 end, 1.2, 0 },
  kinetic = { "$\\frac{E_{\\text{kin}}}{mc^2}$", function(v) return LR.gamma(v) - 1 end, function(v) return v * v / 2 end, 3, 0 },
  momentum = { "$\\frac{p}{mc}$", function(v) return LR.gamma(v) * v end, function(v) return v end, 4, 0 },
  mass = { "$\\frac{m(v)}{m}$", LR.gamma, function() return 1 end, 5, 1 },
}
function cmd.speedcurve.draw(W, _, m, rest, o)
  local q = quantities[choice("quantity", str(m.quantity, "gamma"), "gamma;contraction;kinetic;momentum;mass")]
  local w, h, top = num(m.width, 7), num(m.height, 4.5), num(m.max, q[4])
  local X, Y = plane(o, w, h, 1, top, "$\\frac vc$", q[1], 0.2)
  o:line("rel limit", { w, 0 }, { w, h })
  local cl = bool(m.classical, true)
  if cl then curve(o, "rel classic", X, Y, function(v) return v, q[3](v) end, 0, 1, 1, top) end
  curve(o, "rel exact", X, Y, function(s)     -- am Rand dichter
    local v = 1 - (1 - s) ^ 3; if v > 1 - 1e-9 then v = 1 - 1e-9 end; return v, q[2](v) end, 0, 1, 1, top)
  local t = words(W)
  if bool(m.labels, true) then
    local l = { { "rel exact", t[1] } }
    if cl then l[2] = { "rel classic", t[2] } end
    if q[5] == 0 and q[2](0.99) < 1 then legend(o, 0.4, 0.95, l) else legend(o, 0.6, h - 0.1, l) end end
  if m.mark ~= nil then
    local v = abs(speed(m.mark, 0.6))
    local y = q[2](v)
    if y <= top then
      o:line("rel readoff", { X(v), 0 }, { X(v), Y(y) }); o:line("rel readoff", { X(v), Y(y) }, { 0, Y(y) })
      o:node("rel event,relred", { X(v), Y(y) }, ""); o:node("rel value,relred,above left", { X(v), Y(y) }, number(y)) end
  end
end

------------------------------------------------------------------------
-- \relBertozzi: v^2/c^2 ueber der kinetischen Energie, Messwerte von 1964
------------------------------------------------------------------------
new("bertozzi", "width;height;max;mass;data;labels;mark;text")
-- W. Bertozzi, Am. J. Phys. 32 (1964) 551: kinetische Energie in MeV, (v/c)^2
local measured = "(0.5,0.752)(1,0.828)(1.5,0.922)(4.5,0.974)(15,1)"
function cmd.bertozzi.draw(W, _, m, rest, o)
  local w, h, emax, M, top = num(m.width, 8), num(m.height, 4.5), num(m.max, 5), mass(m), 1.5
  local X, Y = plane(o, w, h, emax, top, "$E_{\\text{kin}}$ in MeV", "$\\frac{v^2}{c^2}$", nil, 0.5)
  o:line("rel limit", { 0, Y(1) }, { w, Y(1) })
  curve(o, "rel classic", X, Y, function(e) return e, 2 * e / M end, 0, emax, emax, top)
  curve(o, "rel exact", X, Y, function(s) local e = emax * s ^ 3 return e, LR.kinspeed(e / M) ^ 2 end, 0, 1, emax, top)
  local data = str(m.data, measured)
  if data ~= "none" and data ~= "false" then
    for _, p in ipairs(T.I.points(data)) do
      if p[1] <= emax * (1 + 1e-9) and p[2] <= top then o:node("rel data", { X(p[1]), Y(p[2]) }, "") end end
  else data = nil end
  local t = words(W)
  if bool(m.labels, true) then
    local l = { { "rel exact", t[1] }, { "rel classic", t[2] } }
    if data then l[3] = { "rel data", t[3], true } end
    legend(o, w - 3.4, 1.65, l) end
  if m.mark ~= nil then
    local e = num(m.mark, 1)
    local y = LR.kinspeed(e / M) ^ 2
    o:line("rel readoff", { X(e), 0 }, { X(e), Y(y) }); o:line("rel readoff", { X(e), Y(y) }, { 0, Y(y) })
    o:node("rel event,relred", { X(e), Y(y) }, ""); o:node("rel value,relred,below right", { X(e), Y(y) }, number(y)) end
  caption(o, m, W, w / 2, -0.7, nil, nil)
end

------------------------------------------------------------------------
-- \relMagneticTrack: Bahn eines schnellen Teilchens, klassisch und relativistisch
------------------------------------------------------------------------
new("magnetictrack", "energy;field;mass;charge;width;values;names;classical;text")
function cmd.magnetictrack.draw(W, _, m, rest, o)
  local E, B, M, de = max(1e-6, num(m.energy, 10)), abs(num(m.field, 2)), mass(m), W.lang == "de"
  if B < 1e-9 then warn("field muss groesser als 0 sein"); B = 2 end
  local s = num(m.charge, -1) < 0 and 1 or -1 -- Feld zeigt in die Ebene: Elektronen nach rechts
  local r1 = 100 * impulse(E, M) / (CB * B)   -- in cm
  local r2 = 100 * sqrt(2 * M * E) / (CB * B)
  local w = num(m.width, 6)
  local k = w / (2 * r1)                      -- Massstab
  local h, x1, x2 = w / 2 + 0.5, -0.8, w + 0.8
  local function X(x) return s * x end
  o:rect("rel field", X(x1), 0, X(x2), h)
  local nx, ny = floor((x2 - x1) / 0.9), floor(h / 0.9)
  for i = 0, nx - 1 do for j = 0, ny - 1 do
    local p, d = { X(x1 + (x2 - x1) * (i + 0.5) / nx), h * (j + 0.5) / ny }, 0.055
    P.ellipse(o, "rel field mark", p, 0.09, 0.09)
    o:line("rel field mark", { p[1] - d, p[2] - d }, { p[1] + d, p[2] + d }); o:line("rel field mark", { p[1] - d, p[2] + d }, { p[1] + d, p[2] - d })
  end end
  local n = names(m, de and "relativistisch,klassisch" or "relativistic,classical")
  local function track(r, style, y, name, side)
    local q = { { X(0), 0 } }
    for i = 1, 40 do local z = pi - pi * i / 40; q[#q + 1] = { X(r + r * cos(z)), r * sin(z) } end
    q[#q + 1] = { X(2 * r), y }
    o:poly(style .. ",rel track,line join=round", q)
    if name ~= "" then o:node("rel text," .. side, { X(2 * r), y }, name) end
  end
  o:line("rel path", { X(0), -1 }, { X(0), 0 }); o:node("rel source dot", { X(0), -1 }, "")
  o:line("rel velocity", { X(0), -0.95 }, { X(0), -0.3 }); o:node("rel clock label," .. (s > 0 and "left" or "right"), { X(0), -0.6 }, "$\\vec v$")
  if bool(m.classical, true) then track(r2 * k, "rel classic,solid", -0.6, n[2], "below") end
  local near = 2 * (r1 - r2) * k < 1.9 and bool(m.classical, true)
  track(r1 * k, "rel exact", -0.6, n[1], near and (s > 0 and "below right,xshift=-3mm" or "below left,xshift=3mm") or "below")
  o:node("rel clock label,below " .. (s > 0 and "left" or "right"), { X(x2), h }, "$\\vec B$")
  if bool(m.values, true) then
    local function radius(r, z, style, tag)
      local c = { X(r * k), 0 }
      local e = { X(r * k + r * k * cos(z)), r * k * sin(z) }
      o:line("rel measure,<-," .. style, e, c)
      o:node("rel clock label,fill=relgreen!10,text=" .. style, { c[1] + 0.6 * (e[1] - c[1]), 0.6 * e[2] }, "$" .. rn(r) .. "$\\,cm") end
    radius(r1, rad(48), "relred")
    if bool(m.classical, true) then
      if r2 * k > 1.1 then radius(r2, rad(115), "relblue")
      else o:node("rel clock label,above,text=relblue", { X(r2 * k), r2 * k + 0.05 }, "$" .. rn(r2) .. "$\\,cm") end end
  end
  local t = "$E_{\\text{kin}}=" .. rn(E) .. "$\\,MeV, $B=" .. rn(B) .. "$\\,T"
  caption(o, m, W, X(w / 2), -1.2, t, t)
end

------------------------------------------------------------------------
-- \relMomentum: Kugel trifft eine Mauer quer zur Bewegung von S'
------------------------------------------------------------------------
new("momentum", "v;distance;time;mass;dynamic;height;gap;names;values;text")
function cmd.momentum.draw(W, _, m, rest, o)
  local v, d, t, M, de = speed(m.v, 0.6), num(m.distance, 100), num(m.time, 4), num(m.mass, 1), W.lang == "de"
  local g = LR.gamma(v)
  local h, w, u = num(m.height, 2.8), 2.9, d / t
  local n = names(m, de and "aus Sicht von $S$,aus Sicht von $S'$" or "seen from $S$,seen from $S'$")
  local x0 = w + num(m.gap, 2.6)
  local lean = max(-1.7, min(1.7, -h * v / sqrt(1 - v * v) * 0.6)) -- nur zur Anschauung, nicht massstaeblich
  for j = 1, 2 do
    local x, s = (j - 1) * x0 + w / 2, j == 2 and lean or 0
    local sx = s / 2                          -- Bahn mittig im Bild
    o:rect("rel wall", x - w / 2, h, x + w / 2, h + 0.8)
    o:poly("rel hole", { { x + sx - 0.13, h }, { x + sx - 0.13, h + 0.42 }, { x + sx + 0.13, h + 0.42 }, { x + sx + 0.13, h } })
    o:line("rel path", { x - sx, 0.1 }, { x + sx, h })
    P.ellipse(o, "rel ball,rel ball 1", { x - sx, 0 }, 0.13, 0.13)
    P.ellipse(o, "rel ball,rel ball 1", { x + sx, h + 0.29 }, 0.12, 0.12)
    o:line("rel measure", { x + w / 2 + 0.15, 0 }, { x + w / 2 + 0.15, h }); o:node("rel clock label,right", { x + w / 2 + 0.17, h / 2 }, "$\\Delta y$")
    if n[j] ~= "" then o:node("rel text,above", { x, h + 0.85 }, n[j]) end
    if j == 2 and abs(v) > 1e-9 then
      local z = v > 0 and -1 or 1
      local c = x - z * 0.6                     -- neben dem Loch
      o:line("rel velocity", { c - z * 0.4, h + 0.3 }, { c + z * 0.4, h + 0.3 }); o:node("rel clock label,above", { c, h + 0.3 }, "$-\\vec v$") end
    if bool(m.values, true) then
      local a = j == 1 and "" or "'"
      local uy, dt = j == 1 and u or u / g, j == 1 and t or t * g
      local s2
      if bool(m.dynamic, false) then
        s2 = "$m" .. a .. "=\\frac{p_y}{u_y" .. a .. "}=" .. rn(j == 1 and M or M * g) .. "$\\,kg"
      else
        s2 = j == 1 and "$p_y=m\\,u_y=" .. rn(M * u) .. "\\,\\frac{\\text{kg\\,m}}{\\text{s}}$"
          or "$p_y'=\\gamma\\,m\\,u_y'=" .. rn(M * u) .. "\\,\\frac{\\text{kg\\,m}}{\\text{s}}$" end
      o:node("rel text,below", { x, -0.25 }, "$\\Delta t" .. a .. "=" .. rn(dt) .. "$\\,s\\\\$u_y" .. a .. "=\\frac{\\Delta y}{\\Delta t" .. a .. "}=" .. rn(uy) .. "\\,\\frac{\\text{m}}{\\text{s}}$\\\\[2pt]" .. s2) end
  end
end

------------------------------------------------------------------------
-- \relEnergyTriangle: E^2 = (pc)^2 + (mc^2)^2
------------------------------------------------------------------------
new("energytriangle", "v;size;values;labels;text")
function cmd.energytriangle.draw(W, _, m, rest, o)
  local v = max(0.05, abs(speed(m.v, 0.8)))
  local g = LR.gamma(v)
  local s = num(m.size, 5) / max(g, 1.1)      -- laengste Seite
  local a, b = s, g * v * s                   -- mc^2 senkrecht, pc waagerecht
  local A, B, C = { 0, a }, { 0, 0 }, { b, 0 }
  -- mc^2 vom Punkt A aus auf der Seite E abgetragen, der Rest ist E_kin
  local z = { b / g, a - a / g }
  local z0, z1 = -pi / 2, math.atan(z[2] - a, z[1])
  o:line("rel triangle", A, C); o:line("rel kinetic", z, C); o:line("rel rest energy", A, B); o:line("rel momentum side", B, C)
  arc(o, "rel readoff", A, a, z0, z1)
  o:rect("rel angle", 0, 0, 0.22, 0.22)
  o:node("rel event,minimum size=3pt", z, "")
  if not bool(m.labels, true) then return end
  local val = bool(m.values, false)
  local function lab(p, side, style, t)
    o:node("rel label," .. side .. (style ~= "" and "," .. style or ""), p, "$" .. t .. "$") end
  lab({ 0, a / 2 }, "left", "relblue", "mc^2"); lab({ b / 2, 0 }, "below", "relgreen", "pc")
  local nx, ny = a / (g * s), b / (g * s)     -- nach aussen, senkrecht auf E
  local function out(p, k) return { p[1] + k * nx, p[2] + k * ny } end
  lab(out({ (z[1] + b) / 2, z[2] / 2 }, 0.08), "above right", "relred", "E_{\\text{kin}}")
  o:line("rel measure", out(A, 0.95 + 0.1), out(C, 0.95 + 0.1))
  o:line("rel tick", out(A, 0.9), out(A, 1.2)); o:line("rel tick", out(C, 0.9), out(C, 1.2))
  lab(out({ b / 2, a / 2 }, 1.1), "above right", "", "E")
  local t = "$v=" .. rn(v) .. "\\,c$"
  if val then t = t .. ", $E=" .. rn(g) .. "\\,mc^2$\\\\$pc=" .. rn(g * v) .. "\\,mc^2$, $E_{\\text{kin}}=" .. rn(g - 1) .. "\\,mc^2$" end
  caption(o, m, W, b / 2, -0.55, t, t)
end

------------------------------------------------------------------------
-- \relMassShell: Energie ueber Impuls fuer mehrere Massen
------------------------------------------------------------------------
new("massshell", "masses;width;height;max;mark;classical;labels")
function cmd.massshell.draw(W, _, m, rest, o)
  local list = T.I.list(m.masses or "1,2")
  local pmax, w = num(m.max, 3), num(m.width, 7)
  local k = w / (2 * pmax)
  local h = num(m.height, k * (pmax + 1))
  local top = h / k
  o:line("rel axis,rel axis tip", { -w / 2 - 0.3, 0 }, { w / 2 + 0.4, 0 }); o:node("rel axis label,right", { w / 2 + 0.4, 0 }, "$pc$")
  o:line("rel axis,rel axis tip", { 0, 0 }, { 0, h + 0.4 }); o:node("rel axis label,above", { 0, h + 0.4 }, "$E$")
  local st = step(pmax, 4)
  for i = -floor(pmax / st + 1e-6), floor(pmax / st + 1e-6) do
    if i ~= 0 then o:line("rel tick", { i * st * k, 0.06 }, { i * st * k, -0.06 }); o:node("rel tick label,below", { i * st * k, 0 }, number(i * st)) end end
  for i = 1, floor(top / st + 1e-6) do o:line("rel tick", { -0.06, i * st * k }, { 0.06, i * st * k }) end
  local z = min(pmax, top) * k
  o:line("rel light cone", { 0, 0 }, { z, z }); o:line("rel light cone", { 0, 0 }, { -z, z })
  local function shell(style, fn)
    local q = {}
    for i = -60, 60 do
      local p = pmax * i / 60
      if fn(p) <= top then q[#q + 1] = { p * k, fn(p) * k } end end
    o:poly(style .. ",line join=round", q)
    return q[#q]
  end
  if bool(m.labels, true) then o:node("rel clock label,right,text=orange!80!black", { z, z }, "$m=0$") end
  for i, M in ipairs(list) do
    if M > 0 and M < top then
      if bool(m.classical, false) then shell("rel classic", function(p) return M + p * p / (2 * M) end) end
      shell("rel shell", function(p) return sqrt(M * M + p * p) end)
      if bool(m.labels, true) then
        o:node("rel clock label,relred,below left", { -0.08, M * k }, "$m=" .. rn(M) .. "$") end end
  end
  if m.mark ~= nil then                       -- Teilchen der ersten Masse mit Geschwindigkeit v
    local v = speed(m.mark, 0.6)
    local q = LR.particle(list[1] or 1, v)
    o:line("rel vector,rel vector 1", { 0, 0 }, { q.p * k, q.E * k })
    o:line("rel readoff", { q.p * k, q.E * k }, { q.p * k, 0 }); o:line("rel readoff", { q.p * k, q.E * k }, { 0, q.E * k })
    o:node("rel value,relblue," .. (v < 0 and "right" or "left"), { 0, q.E * k }, number(q.E))
    o:node("rel value,relblue,fill=white,inner sep=1.5pt," .. "below" , { q.p * k, -0.38 }, number(q.p)) end
end

------------------------------------------------------------------------
-- \relCollision: Stoss laengs einer Geraden, als Szene und als Viererimpulse
------------------------------------------------------------------------
new("collision", "kind;m1;m2;v1;v2;mass;v;frame;show;height;names;values;text;gap")
local function collide(m)
  local kind = choice("kind", str(m.kind, "stick"), "stick;elastic;decay;photons")
  local a, b
  local m1, m2 = abs(num(m.m1, 1)), abs(num(m.m2, 1))
  if kind == "decay" then
    local M = abs(num(m.mass, 3))
    if M < m1 + m2 or M <= 0 then warn("\\relCollision: mass muss mindestens m1 + m2 sein"); M = m1 + m2 + (m1 + m2 == 0 and 1 or 0) end
    a = { LR.particle(M, speed(m.v, 0)) }; b = { LR.split(a[1], m1, m2) }
  else
    m1, m2 = max(m1, 1e-6), max(m2, 1e-6)
    local v1, v2 = speed(m.v1, 0.8), speed(m.v2, 0)
    if v1 <= v2 then warn("\\relCollision: v1 muss groesser als v2 sein"); if v1 == v2 then v1 = min(0.99, v2 + 0.1) else v1, v2 = v2, v1 end end
    a = { LR.particle(m1, v1), LR.particle(m2, v2) }
    if kind == "stick" then b = { LR.combine(a[1], a[2]) }
    elseif kind == "photons" then b = { LR.split(LR.combine(a[1], a[2]), 0, 0) }
    else b = { LR.elastic(a[1], a[2]) } end
  end
  local s = LR.combine(table.unpack(a))
  local u = str(m.frame, "lab")
  u = u == "lab" and 0 or u == "cm" and s.p / s.E or speed(m.frame, 0)
  for _, l in ipairs{ a, b } do for i, q in ipairs(l) do l[i] = LR.move(q, u) end end
  return kind, a, b, LR.move(s, u)
end
T.calcs["invariant mass"] = function(m) local _, _, _, s = collide(m) return s.m end
T.calcs["collision energy"] = function(m) local _, _, _, s = collide(m) return s.E end
T.calcs["final speed"] = function(m) local _, _, _, s = collide(m) return s.p / s.E end
function cmd.collision.draw(W, _, m, rest, o)
  local kind, a, b, s = collide(m)
  local de = W.lang == "de"
  local show = choice("show", str(m.show, "all"), "all;scene;vectors")
  local val = bool(m.values, true)
  local n = names(m, de and "vorher,nachher" or "before,after")
  local style = { a = kind == "decay" and { 3 } or { 1, 2 }, b = kind == "stick" and { 3 } or { 1, 2 } }
  local H = num(m.height, 4.6)
  local x0 = 0
  if show ~= "vectors" then
    local big = 0
    for _, l in ipairs{ a, b } do for _, q in ipairs(l) do big = max(big, q.m) end end
    local function row(l, st, y, title)
      if title ~= "" then o:node("rel text,left", { -2.75, y }, title) end
      for i, q in ipairs(l) do
        local x = #l == 1 and 0 or (i == 1 and -1.5 or 1.5)
        local v = q.p / q.E
        if abs(v) < 5e-7 then v = 0 end
        local z = v < 0 and -1 or 1
        if q.m < 1e-9 then                    -- Lichtteilchen
          P.wave(o, "rel wave,rel photon", { x - z * 0.6, y }, { x + z * 0.6, y })
          if val then o:node("rel clock label,below", { x, y - 0.25 }, "$E=" .. rn(q.E) .. "$") end
        else
          local r = max(0.14, 0.42 * (q.m / big) ^ (1 / 3))
          P.ellipse(o, "rel ball,rel ball " .. st[i], { x, y }, r, r)
          if v ~= 0 then o:line("rel velocity", { x + z * r, y }, { x + z * (r + 0.25 + 0.65 * abs(v)), y }) end
          if val then
            o:node("rel clock label,above", { x, y + r + 0.02 }, v == 0 and "$v=0$" or "$v=" .. rn(v) .. "\\,c$")
            o:node("rel clock label,below", { x, y - r - 0.02 }, "$m=" .. rn(q.m) .. "$") end
        end
      end
    end
    row(a, style.a, H * 0.76, n[1]); row(b, style.b, H * 0.24, n[2])
    o:line("rel limit", { -2.7, H / 2 }, { 2.7, H / 2 })
    x0 = 2.7 + num(m.gap, 0.9)
  end
  if show == "scene" then return end
  -- Viererimpulse: Energie nach oben, Impuls nach rechts, vorher und nachher aneinandergelegt
  local lo, hi = 0, 0
  for _, l in ipairs{ a, b } do
    local p = 0
    for _, q in ipairs(l) do p = p + q.p; lo, hi = min(lo, p), max(hi, p) end end
  local k = H / (s.E * 1.08)
  if (hi - lo) * k > 6 then k = 6 / (hi - lo) end
  lo, hi = min(lo * k - 0.5, -0.8), max(hi * k + 0.5, 0.8)
  if show == "vectors" then x0 = 0 else x0 = x0 - lo end
  local function at(p, E) return { x0 + p * k, E * k } end
  o:line("rel axis,rel axis tip", { x0 + lo, 0 }, { x0 + hi + 0.4, 0 }); o:node("rel axis label,right", { x0 + hi + 0.4, 0 }, "$pc$")
  o:line("rel axis,rel axis tip", { x0, 0 }, { x0, H + 0.4 }); o:node("rel axis label,above", { x0, H + 0.4 }, "$E$")
  local q = {}
  for i = 0, 50 do
    -- endet kurz hinter der Summe, dahinter steht deren Masse
    local u, z = s.p >= -1e-9 and lo or s.p * k - 0.15, s.p >= -1e-9 and s.p * k + 0.15 or hi
    local p = (u + (z - u) * i / 50) / k
    local E = sqrt(s.m * s.m + p * p)
    if E * k <= H + 0.1 then q[#q + 1] = at(p, E) end end
  if s.m > 0 then o:poly("rel limit,line join=round", q) end
  local function chain(l, st, extra)
    local p, E = 0, 0
    for i, v in ipairs(l) do
      o:line(join("rel vector", "rel vector " .. st[i], extra), at(p, E), at(p + v.p, E + v.E)); p, E = p + v.p, E + v.E end end
  if #b == 1 then chain(b, style.b) elseif #a == 1 then chain(a, style.a) end
  if #a == 2 then chain(a, style.a) end
  if #b == 2 then chain(b, style.b, "rel vector after") end
  o:node("rel event,minimum size=3pt", at(s.p, s.E), "")
  if val then
    o:node("rel label," .. (s.p < -1e-9 and "above left" or "above right"), at(s.p, s.E), "$M=" .. rn(s.m) .. "$") end
  caption(o, m, W, x0 + (lo + hi) / 2, -0.1, nil, nil)
end

------------------------------------------------------------------------
-- \relCompton: Streuung eines Lichtteilchens an einem ruhenden Elektron
------------------------------------------------------------------------
new("compton", "angle;wavelength;energy;size;values;text")
local LC = 2.42631024                         -- Compton-Wellenlaenge in pm
local function comptonset(m)
  local e = m.energy ~= nil and num(m.energy, 511) / 1000 / MEV or LC / max(1e-6, num(m.wavelength, 2.43))
  return max(1e-9, e), rad(max(-180, min(180, num(m.angle, 60))))
end
T.calcs["compton wavelength"] = function(m) local e, a = comptonset(m) return LC / (LR.compton(e, a)) end
T.calcs["recoil angle"] = function(m) local e, a = comptonset(m) return deg(select(2, LR.compton(e, a))) end
T.calcs["recoil speed"] = function(m) local e, a = comptonset(m) return LR.kinspeed(e - (LR.compton(e, a))) end
function cmd.compton.draw(W, _, m, rest, o)
  local e, a = comptonset(m)
  local e2, b = LR.compton(e, a)
  local R, val = num(m.size, 2.6), bool(m.values, true)
  local function ray(z, r) return { r * cos(z), r * sin(z) } end
  local up = a < 0 and "below" or "above"
  o:line("rel readoff", { 0, 0 }, { R, 0 })
  P.wave(o, "rel wave,rel photon", { -R - 0.2, 0 }, { -0.25, 0 })
  P.wave(o, "rel wave,rel photon", ray(a, 0.25), ray(a, R + 0.2))
  local u = LR.kinspeed(e - e2)
  if u > 1e-6 then
    o:line("rel recoil", { 0, 0 }, ray(-b, 1.1 + (R - 1.1) * u)) end
  P.ellipse(o, "rel ball,rel ball 1", { 0, 0 }, 0.18, 0.18)
  if abs(a) > 0.05 then
    arc(o, "rel angle", { 0, 0 }, 0.95, 0, a); o:node("rel clock label", ray(a / 2, 1.2), "$\\vartheta$")
    if abs(b) > 0.05 then arc(o, "rel angle", { 0, 0 }, 0.75, 0, -b); o:node("rel clock label", ray(-b / 2, abs(b) < 0.5 and 1.3 or 1), "$\\varphi$") end end
  o:node("rel clock label," .. (deg(a) > 100 and "below" or "above"), { -R / 2 - 0.2, deg(a) > 100 and -0.12 or 0.12 }, val and "$\\lambda=" .. rn(LC / e) .. "$\\,pm" or "$\\lambda$")
  o:node("rel clock label," .. (cos(a) >= 0 and "right" or "left"), ray(a, R + 0.25), val and "$\\lambda'=" .. rn(LC / e2) .. "$\\,pm" or "$\\lambda'$")
  if u > 1e-6 then
    o:node("rel clock label,right,relblue", ray(-b, 1.2 + (R - 1.1) * u), val and "$v=" .. rn(u) .. "\\,c$" or "$\\vec v$") end
  if val then
    local t = "$\\vartheta=" .. rn(deg(a)) .. "^\\circ,\\quad\\varphi=" .. rn(deg(b)) .. "^\\circ$"
    caption(o, m, W, 0, min(-0.9, a < 0 and R * sin(a) or 0, -(1.2 + (R - 1.1) * u) * sin(b)) - 0.3, t, t) end
end

------------------------------------------------------------------------
-- \relRocket: gleichmaessig beschleunigte Rakete im Raumzeitdiagramm (Jahre, Lichtjahre)
------------------------------------------------------------------------
cmd.rocket = { opts = D.set("a;time;from;marks;mark labels;horizon;at;signals;names"), build = function() return {} end }
local function rocketset(m)
  local z = { a = max(1e-6, abs(num(m.a, 1))) * GYEAR, s1 = num(m.from, 0), s2 = num(m.time, 2) }
  if z.s2 <= z.s1 then warn("time muss groesser als from sein"); z.s2 = z.s1 + 1 end
  return z
end
local function event(a, s) local x, t = LR.accelerated(a, s) return { x, t } end
function cmd.rocket.scene(m, sc)
  local z = rocketset(m)
  local A, fr = { v = 0, x0 = 0, t0 = 0 }, "S"
  if m.at ~= nil then
    local x, t, v = LR.accelerated(z.a, num(m.at, 1))
    if abs(v) > 0.001 then
      local own = str(sc.rest, "S") == "S'"
      fr = (own and "S={ticks=none}" or "S") .. ",S'={v=" .. K.fmt(v, 8) .. ",origin={(" .. f(x) .. "," .. f(t) .. ")}" .. (own and "}" or ",ticks=none}")
      if own then A = { v = v, x0 = x, t0 = t } end end end
  local evs = { { 0, 0 } }
  for i = 0, 10 do evs[#evs + 1] = event(z.a, z.s1 + (z.s2 - z.s1) * i / 10) end
  if bool(m.horizon, true) then evs[#evs + 1] = { -1 / z.a, 0 }; evs[#evs + 1] = { 0, 1 / z.a } end
  return "frames={" .. fr .. "},x unit=" .. "\\relLightyears" .. ",t unit=\\relYears," .. P.fit(A, sc, evs, { 0.5, 0.5, 1.2, 0.6 }, 8, 8)
end
function cmd.rocket.draw(W, _, m, rest, o)
  local z, de = rocketset(m), W.lang == "de"
  local a = z.a
  local n = names(m, de and "Rakete,Horizont" or "rocket,horizon")
  if bool(m.horizon, true) then               -- Licht von dort erreicht die Rakete nie
    local q = T.trace(W, o, "rel horizon", { { -1 / a, 0 }, { W.big, W.big + 1 / a } })
    if q and n[2] ~= "" then
      local p = { q[1][1] + 0.62 * (q[#q][1] - q[1][1]), q[1][2] + 0.62 * (q[#q][2] - q[1][2]) }
      o:node("rel text,above,sloped,rotate=45,text=orange!80!black", p, n[2]) end end
  local sig = num(m.signals, 0)
  if sig > 0 then
    for i = 1, floor(W.box[4] / sig) do
      local t0 = i * sig
      local s = a * t0 < 1 and -math.log(1 - a * t0) / a
      if s and s <= z.s2 + 1e-9 then T.trace(W, o, "rel signal", { { 0, t0 }, event(a, s) })
      else T.trace(W, o, s and "rel signal" or "rel signal,rel lost signal", { { 0, t0 }, { W.big, t0 + W.big } }) end end end
  local pts = {}
  for i = 0, 200 do pts[#pts + 1] = event(a, z.s1 + (z.s2 - z.s1) * i / 200) end
  local q = T.trace(W, o, "rel worldline,rel rocket line", pts)
  if q and n[1] ~= "" then o:node("rel label,relblue,right,yshift=1.5mm", q[#q], n[1]) end
  local st = num(m.marks, 0.5)
  if st > 0 then
    for i = math.ceil(z.s1 / st - 1e-6), floor(z.s2 / st + 1e-6) do
      local p = T.disp(W, event(a, i * st))
      if T.inside(W, p) then
        o:node("rel mark,relblue", p, "")
        if bool(m["mark labels"], true) and i ~= 0 then o:node("rel mark label,relblue,below right", p, number(i * st)) end end end end
end

------------------------------------------------------------------------
-- \relRocketCurve: Geschwindigkeit der Rakete ueber der Zeit
------------------------------------------------------------------------
new("rocketcurve", "a;max;width;height;labels;proper;text")
function cmd.rocketcurve.draw(W, _, m, rest, o)
  local a, tmax, w, h, de = max(1e-6, abs(num(m.a, 1))) * GYEAR, num(m.max, 4), num(m.width, 8), num(m.height, 4.5), W.lang == "de"
  local top = 1.4
  local X, Y = plane(o, w, h, tmax, top, de and "Zeit in Jahren" or "time in years", "$\\frac vc$", nil, 0.5)
  o:line("rel limit", { 0, Y(1) }, { w, Y(1) })
  curve(o, "rel classic", X, Y, function(t) return t, a * t end, 0, tmax, tmax, top)
  local pr = bool(m.proper, true)
  if pr then curve(o, "rel exact,draw=relgreen", X, Y, function(s) return s, (select(3, LR.accelerated(a, s))) end, 0, tmax, tmax, top) end
  curve(o, "rel exact", X, Y, function(t) return t, a * t / sqrt(1 + a * a * t * t) end, 0, tmax, tmax, top)
  if 1 / a < tmax then o:line("rel readoff", { X(1 / a), 0 }, { X(1 / a), Y(1) }); o:node("rel event,relblue", { X(1 / a), Y(1) }, "") end
  if bool(m.labels, true) then
    local l = { { "rel exact", de and "Zeit der Erde" or "time of the Earth" }, { "rel classic", de and "klassisch" or "classical" } }
    if pr then table.insert(l, 2, { "rel exact,draw=relgreen", de and "Zeit der Rakete" or "time of the rocket" }) end
    legend(o, w - 3.4, 1.65, l) end
end

function T.rockettable(opts, lang)
  local m = K.parse(opts).map
  local de = lang == "de"
  local r = { "\\hline " .. (de and "Zeit im Schiff&Zeit der Erde&Strecke&" .. (bool(m.brake, false) and "größte " or "") .. "Geschwindigkeit"
    or "time on board&time on Earth&distance&" .. (bool(m.brake, false) and "top " or "") .. "speed") .. "\\\\\\hline " }
  local function big(x, p) return "$\\pgfmathprintnumber[fixed,precision=" .. p .. "]{" .. string.format("%.9g", x) .. "}$" end
  for _, s in ipairs(T.I.list(m.times or "1,2,5,10,20")) do
    local x, t, v = flight(m, max(0, s))
    local p = max(x, t) >= 100 and 0 or 2
    -- nahe c ist der Rest zu 1 aussagekraeftiger
    local g = 1 - v
    local tv = g > 0.0005 and "$\\pgfmathprintnumber[fixed,precision=4]{" .. K.fmt(v, 6) .. "}\\,c$"
      or "$c-\\pgfmathprintnumber[sci,precision=1]{" .. string.format("%.3e", 2 / (math.exp(2 * abs(num(m.a, 1)) * GYEAR * (bool(m.brake, false) and s / 2 or s)) + 1)) .. "}\\,c$"
    r[#r + 1] = big(s, 2) .. (de and " a" or " y") .. "&" .. big(t, p) .. (de and " a" or " y") .. "&" .. big(x, p) .. (de and " Lj" or " ly") .. "&" .. tv .. "\\\\"
  end
  return table.concat(r)
end

------------------------------------------------------------------------
-- \relBell: zwei beschleunigte Raumschiffe, mit Seil (Bell) oder starrem Verbund
------------------------------------------------------------------------
cmd.bell = { opts = D.set("kind;distance;time;marks;names;values;lab"), build = function() return {} end }
local function bellset(m)
  local z = { kind = choice("kind", str(m.kind, "rope"), "rope;rigid"), L = max(0.05, abs(num(m.distance, 1))), s = max(0.05, num(m.time, 1.1)) }
  -- a = 1 fuer das hintere Schiff; starr: gemeinsamer Horizont, vorn a = 1/(1+L)
  z.a2 = z.kind == "rigid" and 1 / (1 + z.L) or 1
  function z.rear(s) return event(1, s) end
  function z.front(s) local e = event(z.a2, s) return { e[1] + z.L, e[2] } end
  function z.partner(s)                       -- Ereignis vorn, gleichzeitig im System des hinteren
    local e, _, v = z.rear(s), nil, (select(3, LR.accelerated(1, s)))
    local function g(u) local q = z.front(u) return (q[2] - e[2]) - v * (q[1] - e[1]) end
    local lo, hi = 0, 1
    while g(hi) < 0 and hi < 60 do hi = hi * 1.5 end
    for _ = 1, 60 do local c = (lo + hi) / 2; if g(c) < 0 then lo = c else hi = c end end
    local q = z.front(lo)
    return q, (q[1] - e[1]) * sqrt(1 - v * v), v
  end
  z.n = max(1, floor(num(m.marks, 3) + 0.5))
  return z
end
function cmd.bell.scene(m, sc)
  local z = bellset(m)
  local evs = { { 0, 0 }, z.rear(z.s), (z.partner(z.s)) }
  return "frames={S},tick labels=none,ticks=none," .. P.fit({ v = 0, x0 = 0, t0 = 0 }, sc, evs, { 0.4, 0.4, 1.5, 1 }, 9, 7.5)
end
function cmd.bell.draw(W, _, m, rest, o)
  local z, de = bellset(m), W.lang == "de"
  local n = names(m, de and "hinten,vorn" or "rear,front")
  local last = z.partner(z.s)
  local s2 = 0
  while z.front(s2)[2] < last[2] do s2 = s2 + 0.02 end
  for i, l in ipairs{ { z.rear, z.s }, { z.front, s2 } } do
    local q = {}
    for j = 0, 80 do q[#q + 1] = l[1](l[2] * 1.06 * j / 80) end
    local r = T.trace(W, o, "rel worldline,rel rocket line", q)
    if r and n[i] ~= "" then o:node("rel label,relblue,above", r[#r], n[i]) end end
  if z.kind == "rope" and bool(m.lab, true) then
    for i = 0, z.n do
      local t = z.rear(z.s)[2] * i / z.n
      local x = sqrt(1 + t * t) - 1
      T.trace(W, o, "rel rope lab", { { x, t }, { x + z.L, t } }) end end
  for i = 0, z.n do
    local s = z.s * i / z.n
    local e, q, l = z.rear(s), z.partner(s)
    T.trace(W, o, "rel rope", { e, q })
    for _, p in ipairs{ e, q } do o:node("rel event,relblue,minimum size=3pt", T.disp(W, p), "") end
    if bool(m.values, true) then o:node("rel clock label,relred,below right", T.disp(W, q), "$" .. rn(l / z.L) .. "\\,l_0$") end end
end
end
