-- hhgym-relativity-experiments.lua -- Bibliothek experiments von hhgym-relativity: Atomuhren im
-- Flugzeug (Hafele, Keating), Doppler-Effekt an Kanalstrahlen (Ives, Stilwell), Licht im
-- Schwerefeld (Pound, Rebka), Sagnac-Effekt
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
return function(T)
local K, D = T.K, T.D
local cmd, str, num, warn, number, join = T.cmd, T.str, T.I.num, T.I.warn, T.number, T.join
local sqrt, abs, min, max, floor, pi = math.sqrt, math.abs, math.min, math.max, math.floor, math.pi
local sin, cos, rad, deg = math.sin, math.cos, math.rad, math.deg
local LR = require("hhgym-base-relativity")
local P = T.parts()
local f, caption, plane, curve, legend, ellipse, new, rn = P.f, P.caption, P.plane, P.curve, P.legend, P.ellipse, P.new, P.rn
local C = 299792458                          -- m/s
local G0, REARTH = 9.80665, 6371000          -- m/s^2, m
local OMEGA = 7.2921159e-5                   -- Drehung der Erde in 1/s
local bool = K.bool
local function names(m, default) return P.names(m, default) end
local function choice(...) return P.choice(warn, ...) end
local function arc(o, style, p, r, a, b)
  o:param(style, function(z) return p[1] + r * cos(z), p[2] + r * sin(z) end,
    function(z) return -r * sin(z), r * cos(z) end, a, b, max(1, floor(abs(b - a) / 0.6 + 0.99)))
end
local function signed(x, p) return (x < 0 and "-" or "+") .. "\\pgfmathprintnumber[fixed,precision=" .. (p or 0) .. "]{" .. K.fmt(abs(x), 6) .. "}" end

------------------------------------------------------------------------
-- Atomuhren im Flugzeug. speed: ueber Grund in km/h, nach Osten positiv; height in m,
-- latitude in Grad, hours: Flugzeit. Ergebnis in Nanosekunden gegen die Uhr am Boden
------------------------------------------------------------------------
local function flight(m, u)
  local t = num(m.hours, 48) * 3600
  local w, v = OMEGA * REARTH * cos(rad(num(m.latitude, 30))), (u or num(m.speed, 800)) / 3.6
  return G0 * num(m.height, 9000) / C ^ 2 * t * 1e9, -(2 * w * v + v * v) / (2 * C ^ 2) * t * 1e9
end
T.calcs["flight gravity"] = function(m) return (flight(m)) end
T.calcs["flight speed"] = function(m) return (select(2, flight(m))) end
T.calcs["flight gain"] = function(m) local a, b = flight(m) return a + b end

local function airplane(o, style, p, a, s)    -- von oben, Nase in Richtung a
  local half = { { 0.34, 0 }, { 0.26, 0.045 }, { 0.09, 0.045 }, { -0.06, 0.3 }, { -0.13, 0.3 }, { -0.06, 0.045 },
    { -0.24, 0.035 }, { -0.31, 0.13 }, { -0.36, 0.13 }, { -0.32, 0 } }
  local q = {}
  local function put(x, y) q[#q + 1] = { p[1] + s * (x * cos(a) - y * sin(a)), p[2] + s * (x * sin(a) + y * cos(a)) } end
  for _, b in ipairs(half) do put(b[1], b[2]) end
  for i = #half - 1, 2, -1 do put(half[i][1], -half[i][2]) end
  o:poly(join("rel airplane", style), q, true)
end
new("flightclocks", "data;speed;height;latitude;hours;size;values;names;text")
function cmd.flightclocks.draw(W, _, m, rest, o)
  local de = W.lang == "de"
  local data = choice("data", str(m.data, (m.speed or m.height or m.latitude or m.hours) and "model" or "1971"), "1971;model")
  local R = num(m.size, 1.3)
  local r1, r2 = 1.4 * R, 1.75 * R
  local n = names(m, de and "nach Osten,nach Westen" or "eastward,westward")
  -- Blick auf den Nordpol: die Erde dreht sich gegen den Uhrzeigersinn
  ellipse(o, "rel earth", { 0, 0 }, R, R)
  for i = 0, 5 do local a = i * pi / 6
    o:line("rel meridian", { -R * cos(a), -R * sin(a) }, { R * cos(a), R * sin(a) }) end
  for _, k in ipairs{ 1 / 3, 2 / 3 } do ellipse(o, "rel meridian", { 0, 0 }, k * R, k * R) end
  o:node("rel event,minimum size=3pt", { 0, 0 }, "")
  arc(o, "rel spin", { 0, 0 }, 0.8 * R, rad(200), rad(340))
  o:node("rel clock label,inner sep=1pt,fill=relblue!30", { 0, -0.8 * R }, "$\\omega$")
  o:stage(2)
  arc(o, "rel flight east", { 0, 0 }, r1, rad(-80), rad(28)); airplane(o, "rel plane east", { r1 * cos(rad(38)), r1 * sin(rad(38)) }, rad(128), R)
  arc(o, "rel flight west", { 0, 0 }, r2, rad(-100), rad(-208)); airplane(o, "rel plane west", { r2 * cos(rad(-215)), r2 * sin(rad(-215)) }, rad(55), R)
  if n[1] ~= "" then o:node("rel text,right,relblue", { r1 * cos(rad(-25)) + 0.05, r1 * sin(rad(-25)) }, n[1]) end
  if n[2] ~= "" then o:node("rel text,left,relred", { r2 * cos(rad(-155)) - 0.05, r2 * sin(rad(-155)) }, n[2]) end
  if bool(m.values, true) then
    o:stage(3)
    local east, west                          -- Schwerkraft, Geschwindigkeit, zusammen, gemessen
    if data == "1971" then
      -- J. C. Hafele, R. E. Keating, Science 177 (1972) 166 und 168; Unsicherheiten in ns
      east, west = { 144, -184, -40, -59, e = { 14, 18, 23, 10 } }, { 179, 96, 275, 273, e = { 18, 10, 21, 7 } }
    else
      local u = abs(num(m.speed, 800))
      local a, b = flight(m, u); local c, d = flight(m, -u)
      east, west = { a, b, a + b }, { c, d, c + d }
    end
    local x, y = r2 + 0.4 + (n[1] ~= "" and 1.1 or 0), 1.15
    local x1, x2 = x + 4.5, x + 6.8
    local rows = de and { "Schwerkraft", "Geschwindigkeit", "zusammen", "gemessen" } or { "gravity", "speed", "total", "measured" }
    local function head(z, t, s) if t ~= "" then o:node("rel text,left," .. s, { z, y }, t) end end
    head(x1, n[1], "relblue"); head(x2, n[2], "relred")
    for i = 1, #east do
      if i == 4 then o:stage(4) end
      local yy = y - 0.5 * i - (i >= 3 and 0.1 or 0) - (i == 4 and 0.1 or 0)
      if i == 3 or i == 4 then o:line("rel tick", { x + 0.1, yy + 0.28 }, { x2, yy + 0.28 }) end
      o:node("rel text,right", { x, yy }, rows[i])
      for _, z in ipairs{ { x1, east }, { x2, west } } do
        o:node("rel text,left", { z[1], yy }, "$" .. signed(z[2][i]) .. (z[2].e and "\\pm" .. z[2].e[i] or "") .. "$\\,ns") end
    end
  end
  local t = ""
  if data == "model" then
    t = "$h=" .. rn(num(m.height, 9000)) .. "$\\,m, $v=" .. rn(abs(num(m.speed, 800))) .. "\\,\\frac{\\text{km}}{\\text{h}}$, $" .. rn(num(m.hours, 48)) .. "$\\,h, $\\varphi=" .. rn(num(m.latitude, 30)) .. "^\\circ$" end
  o:stage(3); caption(o, m, W, 0, -r2 - 0.1, t, t)
end

new("flightcurve", "heights;latitude;hours;max;width;height;labels")
function cmd.flightcurve.draw(W, _, m, rest, o)
  local de = W.lang == "de"
  local umax, w, h = num(m.max, 1500), num(m.width, 8), num(m.height, 5)
  local list = T.I.list(m.heights or "0,10000")
  local lo, hi = 0, 0
  local function gain(z, u) local a, b = flight({ height = z, latitude = m.latitude, hours = m.hours or 24 }, u) return a + b end
  for _, z in ipairs(list) do for i = -10, 10 do local g = gain(z, umax * i / 10); lo, hi = min(lo, g), max(hi, g) end end
  local st = P.step(hi - lo, 6)
  lo, hi = floor(lo / st) * st, -floor(-hi / st) * st
  local function X(u) return (u + umax) / (2 * umax) * w end
  local function Y(g) return (g - lo) / (hi - lo) * h end
  o:line("rel axis,rel axis tip", { 0, Y(0) }, { w + 0.4, Y(0) })
  o:node("rel axis label,right,align=left", { w + 0.4, Y(0) }, "$v$ in $\\frac{\\text{km}}{\\text{h}}$")
  o:line("rel axis,rel axis tip", { X(0), 0 }, { X(0), h + 0.4 }); o:node("rel axis label,above", { X(0), h + 0.4 }, "$\\Delta t$ in ns")
  local su = P.step(umax, 3)
  for i = -floor(umax / su + 1e-6), floor(umax / su + 1e-6) do if i ~= 0 then
    o:line("rel tick", { X(i * su), Y(0) + 0.06 }, { X(i * su), Y(0) - 0.06 }); o:node("rel tick label,below", { X(i * su), Y(0) }, number(i * su)) end end
  for i = floor(lo / st + 0.5), floor(hi / st + 0.5) do if i ~= 0 then
    o:line("rel tick", { X(0) - 0.06, Y(i * st) }, { X(0) + 0.06, Y(i * st) }); o:node("rel tick label,left", { X(0), Y(i * st) }, number(i * st)) end end
  o:node("rel text,below", { 0.8, -0.1 }, de and "nach Westen" or "westward"); o:node("rel text,below", { w - 0.8, -0.1 }, de and "nach Osten" or "eastward")
  for i, z in ipairs(list) do
    o:stage(i + 1)
    local s = "rel flight curve " .. ((i - 1) % 3 + 1)
    o:run("rel flight curve," .. s, D.graph(function(x) return Y(gain(z, (x / w * 2 - 1) * umax)) end, 0, w, w / 8))
    if bool(m.labels, true) then
      o:node("rel clock label,right,draw=none," .. s, { w + 0.05, Y(gain(z, umax)) }, "$h=" .. rn(z / 1000) .. "$\\,km") end
  end
end

------------------------------------------------------------------------
-- \relIvesStilwell: Licht schneller Atome von vorn und (ueber einen Spiegel) von hinten
------------------------------------------------------------------------
T.calcs["mean shift"] = function(m) return num(m.wavelength, 486.1) * 10 * (LR.gamma(max(-0.99, min(0.99, num(m.v, 0.005)))) - 1) end
new("ivesstilwell", "show;v;values;names;text")
function cmd.ivesstilwell.draw(W, _, m, rest, o)
  local de = W.lang == "de"
  local show = choice("show", str(m.show, "all"), "all;setup;lines")
  local b = max(0.05, min(0.6, abs(num(m.v, 0.3))))
  local n = names(m, de and "Kathode,Spiegel,Spektrograf" or "cathode,mirror,spectrograph")
  if show ~= "lines" then
    o:rect("rel tube", -0.9, -0.75, 6.2, 0.75)
    for _, x in ipairs{ -0.35, 0 } do
      o:line("rel electrode", { x, 0.12 }, { x, 0.6 }); o:line("rel electrode", { x, -0.12 }, { x, -0.6 }) end
    if n[1] ~= "" then o:node("rel clock label,above", { -0.18, 0.75 }, n[1]) end
    o:line("rel canal ray", { -0.3, 0 }, { 5.2, 0 })
    o:node("rel clock label,right", { 5.2, 0 }, "$\\vec v$")
    o:line("rel mirror front", { 1.0, -0.62 }, { 1.0, -0.2 })
    if n[2] ~= "" then o:node("rel clock label,below", { 1.0, -0.75 }, n[2]) end
    o:rect("rel device", 7.4, -0.65, 9.6, 0.65)
    if n[3] ~= "" then o:node("rel clock label", { 8.5, 0 }, n[3]) end
    o:stage(2)
    P.wave(o, "rel wave,draw=relblue", { 3.3, 0.32 }, { 7.35, 0.32 })
    o:node("rel clock label,above,relblue", { 6.75, 0.36 }, "$\\lambda_1$")
    o:stage(3)
    P.wave(o, "rel wave", { 3, -0.25 }, { 1.06, -0.25 }); P.wave(o, "rel wave", { 1.06, -0.5 }, { 7.35, -0.5 })
    o:node("rel clock label,below,relred", { 6.75, -0.54 }, "$\\lambda_2$")
    o:stage(1)
    ellipse(o, "rel atom", { 3.1, 0 }, 0.13, 0.13)
  end
  if show ~= "setup" then
    -- Lage der Linien, uebertrieben gross: lambda_1,2 = gamma (1 -+ b) lambda_0
    local g = LR.gamma(b)
    local y0, y1 = show == "all" and -2.9 or 0, show == "all" and -1.9 or 1
    local k, xm = 2.8 / b, 4.35                -- cm je lambda_0
    local function X(l) return xm + (l - 1) * k end
    o:rect("rel plate", X(g * (1 - b)) - 0.6, y0, X(g * (1 + b)) + 0.6, y1)
    o:line("rel unshifted", { X(1), y0 - 0.1 }, { X(1), y1 + 0.1 }); o:node("rel clock label,above", { X(1), y1 + 0.08 }, "$\\lambda_0$")
    o:stage(2); o:line("rel shifted,relblue", { X(g * (1 - b)), y0 }, { X(g * (1 - b)), y1 })
    o:node("rel clock label,above,relblue", { X(g * (1 - b)), y1 }, "$\\lambda_1$")
    o:stage(3); o:line("rel shifted,relred", { X(g * (1 + b)), y0 }, { X(g * (1 + b)), y1 })
    o:node("rel clock label,above,relred", { X(g * (1 + b)), y1 }, "$\\lambda_2$")
    o:stage(4)
    o:line("rel mean", { X(g), y0 - 0.45 }, { X(g), y1 })
    for _, z in ipairs{ -1, 1 } do o:line("rel measure", { X(g), y0 - 0.3 }, { X(g * (1 + z * b)), y0 - 0.3 }) end
    if bool(m.values, true) then
      o:node("rel text,below", { X(g), y0 - 0.4 }, (de and "Mitte: " or "centre: ") .. "$\\frac{\\lambda_1+\\lambda_2}{2}=\\gamma\\,\\lambda_0$") end
  end
  o:stage(4); caption(o, m, W, 4.35, o.bb[2] - 0.1, nil, nil)
end

new("ivescurve", "wavelength;max;width;height;data;labels;mark")
function cmd.ivescurve.draw(W, _, m, rest, o)
  local de = W.lang == "de"
  local wl, w, h, top = num(m.wavelength, 486.1) * 10, num(m.width, 7), num(m.height, 4), num(m.max, 0.007)
  local function shift(b) return wl * (LR.gamma(b) - 1) end
  local ymax = shift(top) * 1.1
  local X, Y = plane(o, w, h, top * 1000, ymax, "$\\frac vc\\cdot 1000$", de and "Verschiebung der Mitte in \\AA" or "shift of the centre in \\AA")
  o:stage(2); o:line("rel classic", { 0, 0 }, { w, 0 })
  o:stage(3); curve(o, "rel exact", X, Y, function(b) return b * 1000, shift(b) end, 0, top, top * 1000, ymax)
  if m.data then o:stage(4)
    for _, p in ipairs(T.I.points(str(m.data))) do if p[1] <= top and p[2] <= ymax then o:node("rel measured point", { X(p[1] * 1000), Y(p[2]) }, "") end end end
  if bool(m.labels, true) then
    legend(o, 0.4, h - 0.1, { { "rel exact", de and "mit Zeitdilatation" or "with time dilation", at = 3 }, { "rel classic", de and "klassisch" or "classical", at = 2 } }) end
  if m.mark ~= nil then
    o:stage(5)
    local b = num(m.mark, 0.004)
    o:line("rel readoff", { X(b * 1000), 0 }, { X(b * 1000), Y(shift(b)) }); o:line("rel readoff", { X(b * 1000), Y(shift(b)) }, { 0, Y(shift(b)) })
    o:node("rel event,relred", { X(b * 1000), Y(shift(b)) }, ""); o:node("rel value,relred,above left", { X(b * 1000), Y(shift(b)) }, "\\pgfmathprintnumber[fixed,precision=3]{" .. K.fmt(shift(b), 6) .. "}") end
end

------------------------------------------------------------------------
-- \relPoundRebka: Gammastrahlung im Turm. height in m
------------------------------------------------------------------------
T.calcs["tower shift"] = function(m) return G0 * num(m.height, 22.5) / C ^ 2 * 1e15 end    -- in 10^-15
T.calcs["tower speed"] = function(m) return G0 * num(m.height, 22.5) / C * 1e6 end         -- in Mikrometer/s
new("poundrebka", "source;height;size;names;values;text")
function cmd.poundrebka.draw(W, _, m, rest, o)
  local de = W.lang == "de"
  local up = choice("source", str(m.source, "bottom"), "bottom;top") == "bottom"
  local h, H = num(m.height, 22.5), num(m.size, 5)
  local n = names(m, de and "Quelle,Absorber,Zähler" or "source,absorber,counter")
  o:line("rel ground", { -1.6, 0 }, { 1.6, 0 })
  o:rect("rel shaft", -0.8, 0, 0.8, H + 0.9)
  local ys, ya = up and 0.45 or H + 0.45, up and H + 0.45 or 0.45
  local s = up and 1 or -1
  o:line("rel measure", { -1.2, 0.45 }, { -1.2, H + 0.45 }); o:node("rel clock label,left", { -1.25, H / 2 + 0.45 }, "$h=" .. rn(h) .. "$\\,m")
  o:rect("rel source box", -0.35, ys - 0.17, 0.35, ys + 0.17)
  o:rect("rel absorber", -0.5, ya - 0.07, 0.5, ya + 0.07); o:rect("rel device", -0.35, ya + s * 0.15, 0.35, ya + s * 0.4)
  if n[1] ~= "" then o:node("rel text,right", { 0.9, ys }, n[1]) end
  if n[2] ~= "" then o:node("rel text,right", { 0.9, ya - (up and 0.1 or -0.12) }, n[2]) end
  if n[3] ~= "" then o:node("rel text,right", { 0.9, ya + (up and 0.32 or -0.22) }, n[3]) end
  -- Welle, deren Wellenlaenge nach oben waechst (stark uebertrieben)
  o:stage(2)
  local y0, y1 = ys + s * 0.22, ya - s * 0.3
  local L, parts, ph = abs(y1 - y0), 14, 0
  for i = 0, parts - 1 do
    local q = {}
    for j = 0, 24 do
      local z = (i + j / 24) / parts
      -- Phase: Integral der Wellenzahl, die nach oben auf 60 % faellt
      local x = up and z - 0.2 * z * z or 0.6 * z + 0.2 * z * z
      q[#q + 1] = { 0.13 * sin(2 * pi * 11 * x), y0 + s * L * z } end
    local mix = floor(100 * (i + 0.5) / parts + 0.5)
    o:poly("rel chirp,draw=" .. (up and "relred!" .. mix .. "!relblue" or "relblue!" .. mix .. "!relred"), q) end
  o:line("rel chirp,rel chirp tip,draw=" .. (up and "relred" or "relblue"), { 0, y1 }, { 0, y1 + s * 0.2 })
  if bool(m.values, true) then
    o:stage(3)
    local z = G0 * h / C ^ 2 * 1e15
    o:node("rel text,right,align=left," .. (up and "relred" or "relblue"), { 0.9, H / 2 + 0.75 },
      "$\\displaystyle\\frac{\\Delta f}{f}=" .. (up and "-" or "") .. "\\frac{g\\,h}{c^2}$\\\\[1mm]$=" .. (up and "-" or "") .. rn(z) .. "\\cdot10^{-15}$")
    o:stage(4)
    o:line("rel velocity", { -0.57, ys - 0.24 }, { -0.57, ys + 0.24 })
    o:node("rel text,right,align=left", { 0.9, H / 2 - 0.55 }, (de and "Ausgleich durch Bewegung\\\\der Quelle nach oben:\\\\" or "compensated by moving\\\\the source upwards:\\\\") ..
      "$v=\\frac{g\\,h}{c}=" .. rn(G0 * h / C * 1e6) .. "\\,\\frac{\\text{\\textmu m}}{\\text{s}}$") end
  o:stage(1); caption(o, m, W, 0, -0.1, nil, nil)
end

-- Resonanzlinie von Eisen-57 ueber der Geschwindigkeit der Quelle in mm/s
new("resonance", "shift;linewidth;depth;max;width;height;modulation;labels")
function cmd.resonance.draw(W, _, m, rest, o)
  local de = W.lang == "de"
  local vmax, w, h = num(m.max, 0.5), num(m.width, 8), num(m.height, 3.5)
  local s, g, d = num(m.shift, 0.06), max(1e-6, num(m["linewidth"], 0.2)), max(0.05, min(0.95, num(m.depth, 0.6)))
  local function X(v) return (v + vmax) / (2 * vmax) * w end
  local function line(v0) return function(v) return h * 0.92 * (1 - d / (1 + ((v - v0) / (g / 2)) ^ 2)) end end
  o:line("rel axis,rel axis tip", { 0, 0 }, { w + 0.4, 0 }); o:node("rel axis label,right", { w + 0.4, 0 }, "$v$ in $\\frac{\\text{mm}}{\\text{s}}$")
  o:line("rel axis,rel axis tip", { X(0), 0 }, { X(0), h + 0.4 }); o:node("rel axis label,above", { X(0), h + 0.4 }, de and "Zählrate" or "count rate")
  local st = P.step(vmax, 3)
  for i = -floor(vmax / st + 1e-6), floor(vmax / st + 1e-6) do
    o:line("rel tick", { X(i * st), 0.06 }, { X(i * st), -0.06 }); o:node("rel tick label,below", { X(i * st), 0 }, number(i * st)) end
  local function draw(style, fn) o:run(style, D.graph(function(x) return fn((x / w * 2 - 1) * vmax) end, 0, w, w / 40)) end
  o:stage(2); draw("rel classic", line(0)); o:stage(3); draw("rel exact", line(s))
  local v = num(m.modulation, 0.1)
  if v > 0 then                               -- auf beiden Flanken zaehlen
    o:stage(4)
    local fn = line(s)
    for _, z in ipairs{ -v, v } do
      o:line("rel readoff", { X(z), 0 }, { X(z), fn(z) }); o:line("rel readoff", { X(z), fn(z) }, { X(vmax * 0.98), fn(z) }); o:node("rel event,relred", { X(z), fn(z) }, "") end
    local a, b = fn(-v), fn(v)
    if abs(a - b) > 0.25 then o:line("rel measure", { X(vmax * 0.95), a }, { X(vmax * 0.95), b }); o:node("rel clock label,right", { X(vmax * 0.98), (a + b) / 2 }, "$\\Delta Z$") end
  end
  if bool(m.labels, true) then
    legend(o, w + 0.8, h, { { "rel classic", de and "ohne Schwerkraft" or "without gravity", at = 2 }, { "rel exact", de and "mit Schwerkraft" or "with gravity", at = 3 } }) end
end

------------------------------------------------------------------------
-- Sagnac: area in m^2, rotation in Umdrehungen je Sekunde, wavelength in nm;
-- latitude: Drehung der Erde an diesem Ort
------------------------------------------------------------------------
local function omega(m)
  if m.latitude ~= nil then return OMEGA * sin(rad(num(m.latitude, 50))) end
  return 2 * pi * num(m.rotation, 2) end
local function sagnac(m)                      -- Zeitunterschied in s, Verschiebung in Streifen
  local t = 4 * num(m.area, 0.086) * omega(m) / C ^ 2
  return t, t * C / (num(m.wavelength, 436) * 1e-9) end
T.calcs["sagnac time"] = function(m) return (sagnac(m)) * 1e18 end      -- in Attosekunden
T.calcs["sagnac shift"] = function(m) return (select(2, sagnac(m))) end
new("sagnac", "area;rotation;latitude;wavelength;size;angle;shift;labels;result;names;text")
function cmd.sagnac.draw(W, _, m, rest, o)
  local de = W.lang == "de"
  local R, al = num(m.size, 2), rad(num(m.angle, 0))
  local w = omega(m)
  local dir = w < 0 and -1 or w > 0 and 1 or 0
  local a = 0.8 * R
  local function Q(x, y) return { x * cos(al) - y * sin(al), x * sin(al) + y * cos(al) } end
  local lab = bool(m.labels, true)
  local n = names(m, de and "Lampe,Detektor" or "lamp,detector")
  ellipse(o, "rel turntable", { 0, 0 }, R * 1.32, R * 1.32)
  o:node("rel event,minimum size=3pt", { 0, 0 }, "")
  -- Teiler unten links, Spiegel an den anderen Ecken eines Quadrats
  local z = a * 0.92
  local function mirror(x, y, sx, sy)          -- Spiegelflaeche senkrecht zur Diagonalen
    local d = 0.24
    o:line("rel mirror front", Q(x - d * sy, y + d * sx), Q(x + d * sy, y - d * sx)) end
  local e = 0.05
  o:stage(2)
  local function route(style, p) for i = 1, #p - 1 do o:line("rel ray," .. style, Q(p[i][1], p[i][2]), Q(p[i + 1][1], p[i + 1][2])) end end
  route("rel ray in", { { -z - 0.75, -z }, { -z, -z } })
  route("rel ray 1", { { -z, -z - e }, { z + e, -z - e }, { z + e, z + e }, { -z - e, z + e }, { -z - e, -z - 0.75 } })
  o:stage(3)
  route("rel ray 2", { { -z + e, -z }, { -z + e, z - e }, { z - e, z - e }, { z - e, -z + e }, { -z + e, -z + e }, { -z + e, -z - 0.75 } })
  o:stage(1)
  local q = 0.7071
  mirror(z + 0.05, z + 0.05, q, q); mirror(-z - 0.05, z + 0.05, -q, q); mirror(z + 0.05, -z - 0.05, q, -q)
  o:line("rel splitter", Q(-z - 0.17, -z - 0.17), Q(-z + 0.17, -z + 0.17))
  local turn = (deg(al) + 90) % 180 - 90
  local function box(x, y, bw, t)
    o:poly("rel device", { Q(x - bw, y - 0.17), Q(x + bw, y - 0.17), Q(x + bw, y + 0.17), Q(x - bw, y + 0.17) }, true)
    if t ~= "" then o:node("rel clock label,font=\\scriptsize,rotate=" .. f(turn), Q(x, y), t) end end
  if lab then
    o:poly("rel device", { Q(-z - 1.0, -z - 0.14), Q(-z - 0.72, -z - 0.14), Q(-z - 0.72, -z + 0.14), Q(-z - 1.0, -z + 0.14) }, true)
    if n[1] ~= "" then o:node("rel clock label,left", Q(-z - 1.3, -z), n[1]) end
    o:poly("rel device", { Q(-z - 0.3, -z - 1.0), Q(-z + 0.3, -z - 1.0), Q(-z + 0.3, -z - 0.72), Q(-z - 0.3, -z - 0.72) }, true)
    if n[2] ~= "" then o:node("rel clock label,below", Q(-z, -z - 1.25), n[2]) end end
  if dir ~= 0 then
    local r = 0.42 * R
    if dir > 0 then arc(o, "rel spin", { 0, 0 }, r, rad(-60), rad(200)) else arc(o, "rel spin", { 0, 0 }, r, rad(240), rad(-20)) end
    o:node("rel clock label", { 0, 0.42 * R - 0.3 }, "$\\omega$") end
  -- Streifen am Detektor: in Ruhe und bei Drehung
  local _, k = sagnac(m)
  if m.shift ~= nil then k = num(m.shift, 0) end
  if bool(m.result, true) then
    o:stage(4)
    local x, h = R * 1.32 + 0.7, 0.6
    local function strip(y, s, t)
      P.fringes(o, function(u, v) return { x + 1.6 + u, y + v } end, -1.6, 1.6, 0, h, s, 0.8)
      o:rect("rel fringe frame", x, y, x + 3.2, y + h); o:node("rel text,above", { x + 1.6, y + h - 0.03 }, t) end
    strip(0.75, 0, de and "in Ruhe" or "at rest"); strip(-0.75, k, de and "bei Drehung" or "rotating")
    local c = x + 1.6
    o:line("rel fringe mark", { c, 0.75 }, { c, 0.6 }); 
    o:node("rel text,below", { c, -0.8 }, "$\\displaystyle k=\\frac{4\\,A\\,\\omega}{\\lambda\\,c}=\\pgfmathprintnumber[fixed,precision=3]{" .. K.fmt(k, 6) .. "}$")
  end
  o:stage(1); caption(o, m, W, 0, -R * 1.32 - (lab and 0.35 or 0.1), nil, nil)
end

-- abgerollter Ring: der Beobachter kehrt bei x = L und x = -L wieder
cmd.sagnacdiagram = { opts = D.set("length;labels;names;text"), build = function() return {} end }
local function ring(m, v)
  local L = max(0.1, num(m.length, 4))
  return L, { v * L / (1 - v), 0 }, L / (1 - v), L / (1 + v)
end
function cmd.sagnacdiagram.scene(m, sc)
  local v = max(-0.9, min(0.9, num(sc.v, 0.2)))
  local L, _, t1, t2 = ring(m, v)
  local top = max(t1, t2) * 1.12
  local evs = { { -L, 0 }, { L, 0 }, { -L + v * top, top }, { L + v * top, top } }
  return "frames={S={x label=$x$},S'={v=" .. f(v) .. ",x axis=none,t axis=none}},ticks=none," .. P.fit({ v = 0, x0 = 0, t0 = 0 }, sc, evs, { 0.5, 0.4, 0.9, 0.7 }, 10, 6.5)
end
function cmd.sagnacdiagram.draw(W, _, m, rest, o)
  local B = W.order[2]
  if not B then warn("\\relSagnacDiagram braucht v"); return end
  local v, de = B.v, W.lang == "de"
  local L, _, t1, t2 = ring(m, v)
  local n = names(m, de and "Teiler,einmal herum,einmal herum" or "splitter,once around,once around")
  for i, x in ipairs{ 0, -L, L } do
    local q = T.trace(W, o, join(i == 1 and "rel worldline" or "rel worldline,densely dashed", B.style), { { x - v * W.big, -W.big }, { x + v * W.big, W.big } })
    if q and n[i] ~= "" then o:node(join("rel label", B.style, "above"), q[#q], n[i], true) end end
  local e1, e2 = { t1, t1 }, { -t2, t2 }
  o:stage(2); T.trace(W, o, "rel signal", { { 0, 0 }, e1 })
  o:stage(3); T.trace(W, o, "rel signal,draw=orange!85!black", { { 0, 0 }, e2 })
  o:stage(1); o:node("rel event", { 0, 0 }, "")
  o:stage(2); o:node("rel event", e1, ""); o:stage(3); o:node("rel event", e2, "")
  if bool(m.labels, true) then
    o:stage(4)
    local x = L * (v < 0 and 0.35 or -0.35)
    for _, e in ipairs{ e1, e2 } do o:line("rel readoff", e, { x, e[2] }) end
    if abs(t1 - t2) * W.unit > 0.35 then
      o:line("rel measure", { x, t1 }, { x, t2 }); o:node("rel clock label,right", { x, (t1 + t2) / 2 }, "$\\Delta t$") end end
end
end
