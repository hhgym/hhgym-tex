-- hhgym-relativity-optics.lua -- Bibliothek optics von hhgym-relativity: Dopplereffekt im
-- Diagramm, Wellenfronten, Spektrallinien, Scheinwerfer-Effekt, Sternenhimmel aus dem
-- Raumschiff, Terrell-Drehung, Aussehen schneller Koerper
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Der Dopplereffekt mit den Faellen Ruhe, ohne und mit Zeitdilatation folgt dem Skript
-- "Relativitaetstheorie" von Peter Kreissig. Sterne: hhgym-base-skydata.
return function(T)
local K, D = T.K, T.D
local cmd, str, join, num, warn, number = T.cmd, T.str, T.join, T.I.num, T.I.warn, T.number
local sqrt, abs, min, max, floor, pi = math.sqrt, math.abs, math.min, math.max, math.floor, math.pi
local sin, cos, tan, rad, deg = math.sin, math.cos, math.tan, math.rad, math.deg
local LR = require("hhgym-base-relativity")
local Color = require("hhgym-base-color")
local P = T.parts()
local f, caption = P.f, P.caption

local function bool(v, default) return K.bool(v, default) end
local function speed(x, default, zero)
  local v = num(x, default)
  if abs(v) >= 1 then warn("|v| muss kleiner als c sein"); v = v > 0 and 0.99 or -0.99 end
  if abs(v) < 0.01 and not zero then warn("|v| muss mindestens 0,01 sein"); v = 0.01 end
  return v
end
local function names(m, default)
  local s, d = K.splittop(str(m.names, default)), K.splittop(default)
  for i = 1, #d do s[i] = K.trim(s[i] or d[i]) end
  return s
end
local function flat() return "frames={S},axes=none,ticks=none,unit=1" end
local function new(name, opts) cmd[name] = { opts = D.set(opts), build = function() return {} end, scene = flat } end
local function rgb(r, g, b) return Color.rgbspec(r, g, b) end
-- Farbe zur Wellenlaenge in nm; unsichtbares Licht hat eigene Farben
local function tint(l)
  if l < 390 then return "relultraviolet" elseif l > 750 then return "relinfrared" end
  return rgb(Color.spectral_rgb(l))
end
local function plain(x) return "$\\pgfmathprintnumber[fixed,precision=0]{" .. K.fmt(x, 2) .. "}$" end
local function nm(x) return plain(x) .. "\\,nm" end
local function circle(o, style, p, r)
  o:param(style, function(z) return p[1] + r * cos(z), p[2] + r * sin(z) end,
    function(z) return -r * sin(z), r * cos(z) end, 0, 2 * pi, 8)
end
local function arc(o, style, p, r, a, b)
  o:param(style, function(z) return p[1] + r * cos(z), p[2] + r * sin(z) end,
    function(z) return -r * sin(z), r * cos(z) end, a, b, max(1, floor(abs(b - a) / 0.6 + 0.99)))
end

------------------------------------------------------------------------
-- Rechnung ohne Bild
------------------------------------------------------------------------
T.calcs["doppler wavelength"] = function(m) return num(m.wavelength, 550) * LR.doppler(speed(m.v, 0, true)) end
T.calcs["doppler speed"] = function(m)       -- Entfernung positiv
  local q = (num(m.observed, 550) / num(m.emitted, 550)) ^ 2
  return (q - 1) / (q + 1)
end
T.calcs["doppler angle"] = function(m) return LR.shift(speed(m.v, 0, true), rad(num(m.angle, 90))) end
T.calcs["aberration angle"] = function(m) return deg(LR.aberrate(rad(num(m.angle, 90)), -speed(m.v, 0, true))) end

------------------------------------------------------------------------
-- \relDoppler: Signale im Abstand T_S, Empfang im Abstand T_E
------------------------------------------------------------------------
cmd.doppler = { opts = D.set("kind;period;count;dilation;values;names;text"), build = function() return {} end }
local function doppler(m, v)
  local kind = str(m.kind, v < 0 and "approach" or "recede")
  if kind ~= "rest" and kind ~= "pass" then kind = v < 0 and "approach" or "recede" end
  local z = { kind = kind, T = max(1e-6, abs(num(m.period, 1))), n = max(1, floor(num(m.count, 4) + 0.5)), ev = {} }
  local dil = bool(m.dilation, true)
  z.dil = dil
  local lo, hi = 0, z.n
  if kind == "approach" then lo, hi = -z.n, 0 elseif kind == "pass" then lo = -z.n end
  if kind == "rest" then v = 0 end
  local step = z.T * (dil and LR.gamma(v) or 1)
  z.x0 = kind == "rest" and 2 * z.T or 0
  for i = lo, hi do                           -- Aussenden {x, ct} und Empfang bei x = 0
    local e = { z.x0 + v * step * i, step * i }
    z.ev[#z.ev + 1] = { e, { 0, e[2] + abs(e[1]) } }
  end
  z.step = step
  return z
end
function cmd.doppler.scene(m, sc)
  local v = speed(sc.v, 0.6)
  local z = doppler(m, v)
  local evs = {}
  for _, e in ipairs(z.ev) do evs[#evs + 1] = e[1]; evs[#evs + 1] = e[2] end
  local own = str(sc.rest, "S") == "S'" and z.kind ~= "rest"
  local A = { v = own and v or 0, x0 = 0, t0 = 0 }
  return "frames={S,S'={v=" .. f(z.kind == "rest" and 0.5 or v) .. "}},axes=none,ticks=none,"
    .. P.fit(A, sc, evs, { 1.3, 0.4, 1.3, 0.9 }, 7, 8)
end
function cmd.doppler.draw(W, _, m, rest, o)
  local B = W.order[2]
  if not B or W.galilei then warn("\\relDoppler braucht zwei Systeme und die Lorentz-Transformation"); return end
  local v, de = B.v, W.lang == "de"
  local z = doppler(m, v)
  if z.kind == "rest" then v = 0 end
  local c, u = W.c, W.unit
  local function at(e) return { e[1] * c, e[2] * c } end
  local n = names(m, de and "Empfänger,Sender" or "receiver,sender")
  local function worldline(style, x0, w, name)
    local q = T.trace(W, o, "rel worldline," .. style, { { x0 * c - w * W.big, -W.big }, { x0 * c + w * W.big, W.big } })
    if q and name ~= "" then
      local a, b = q[1], q[#q]
      local p = b[2] > a[2] and b or a
      return { p, style, name } end
  end
  local q = { worldline(W.order[1].style, 0, 0, n[1]) or 0, worldline(B.style, z.x0, v, n[2]) or 0 }
  local near = q[1] ~= 0 and q[2] ~= 0 and abs(q[1][1][1] - q[2][1][1]) * u < 1.6
  for i, l in ipairs(q) do if l ~= 0 then  -- dicht beieinander: nach aussen ruecken
    local side = near and (l[1][1] < q[3 - i][1][1] and " left" or " right") or ""
    o:node("rel label,above" .. side .. "," .. l[2], l[1], l[3]) end end
  for _, e in ipairs(z.ev) do
    o:stage(2); if abs(e[1][1]) > 1e-9 then T.trace(W, o, "rel signal", { at(e[1]), at(e[2]) }) end
    o:node("rel event," .. B.style, T.disp(W, at(e[1])), ""); o:node("rel event", T.disp(W, at(e[2])), "")
  end
  if not bool(m.values, true) then return end
  -- Abstaende: am Sender und am Empfaenger, auf der vom anderen abgewandten Seite
  o:stage(3); local function gap(a, b, side, style, t)
    local p, q = T.disp(W, at(a)), T.disp(W, at(b))
    local dx, dy = q[1] - p[1], q[2] - p[2]
    local l = sqrt(dx * dx + dy * dy)
    local nx, ny = side * dy / l * 0.2 / u, -side * dx / l * 0.2 / u
    o:line(join("rel measure", style), { p[1] + nx, p[2] + ny }, { q[1] + nx, q[2] + ny })
    o:node(join("rel clock label", style, side > 0 and "right" or "left"), { (p[1] + q[1]) / 2 + 1.3 * nx, (p[2] + q[2]) / 2 + 1.3 * ny }, t)
  end
  local function pairat(i, tag)               -- Signale i und i + 1
    local a, b = z.ev[i], z.ev[i + 1]
    local s = (z.kind == "rest" or a[1][1] + b[1][1] > 0) and 1 or -1
    gap(a[1], b[1], s, B.style, "$T_S$")
    gap(a[2], b[2], -s, W.order[1].style, "$T_E" .. tag .. "$")
    return b[2][2] - a[2][2]
  end
  local k, t
  if z.kind == "pass" then
    k = pairat(1, ""); local k2 = pairat(#z.ev - 1, "'")
    t = "$T_E=\\relnum{" .. f(k / z.T) .. "}\\,T_S,\\quad T_E'=\\relnum{" .. f(k2 / z.T) .. "}\\,T_S$"
  else
    k = pairat(z.kind == "approach" and 1 or #z.ev - 1, "")
    if z.kind == "rest" then t = "$T_E=T_S$"
    else
      local a, b = v < 0 and "-" or "+", v < 0 and "+" or "-"
      t = "$\\displaystyle T_E=" .. (z.dil and "T_S\\sqrt{\\frac{c" .. a .. "v}{c" .. b .. "v}}" or "T_S\\left(1" .. a .. "\\frac vc\\right)")
        .. "=\\relnum{" .. f(k / z.T) .. "}\\,T_S$"
    end
  end
  o:stage(4); caption(o, m, W, (W.box[1] + W.box[3]) / 2, W.box[2], t, t)
end

------------------------------------------------------------------------
-- \relWavefronts: Wellenfronten einer bewegten Quelle
------------------------------------------------------------------------
new("wavefronts", "v;count;size;wavelength;color;values;velocity;text")
function cmd.wavefronts.draw(W, _, m, rest, o)
  local v, n, R = speed(m.v, 0.5, true), max(1, floor(num(m.count, 6))), num(m.size, 2.6)
  local wl, colored = num(m.wavelength, 550), bool(m.color, true)
  o:stage(2); for i = 1, n do
    local r = R * i / n
    local p = { -v * r, 0 }
    if colored then                           -- Farbe haengt von der Richtung ab
      local N, last, a = 72, nil, -pi / 72
      for j = 0, N do
        local z = 2 * pi * j / N
        local s = j < N and tint(wl / LR.shift(v, z)) or nil
        if s ~= last then
          if last then arc(o, "rel front,draw=" .. last, p, r, a, z - pi / N + 0.01) end
          a, last = z - pi / N, s
        end
      end
    else circle(o, "rel front", p, r) end
  end
  o:stage(1); o:node("rel source dot", { 0, 0 }, "")
  if abs(v) > 0.005 and bool(m.velocity, true) then
    local s = v < 0 and -1 or 1
    o:line("rel velocity", { 0, 0 }, { s * 0.8, 0 }); o:node("rel clock label,above", { s * 0.5, 0.02 }, "$\\vec v$") end
  if bool(m.values, true) then
    o:stage(3); for _, s in ipairs{ -1, 1 } do
      local l = wl / LR.shift(v, s > 0 and 0 or pi)
      o:node("rel text," .. (s > 0 and "right" or "left") .. (colored and ",text=" .. tint(l) or ""), { -v * R + s * (R + 0.1), 0 }, "$\\lambda_E=$ " .. nm(l)) end
    local t = "$v=\\relnum{" .. f(v) .. "}\\,c$, $\\lambda_S=$ " .. nm(wl)
    caption(o, m, W, -v * R, -R - 0.1, t, t)
  end
end

------------------------------------------------------------------------
-- \relSpectrum: Linien im Labor und am bewegten Koerper
------------------------------------------------------------------------
new("spectrum", "v;lines;range;kind;width;height;names;values;text")
function cmd.spectrum.draw(W, _, m, rest, o)
  local v, de = speed(m.v, 0.07, true), W.lang == "de"
  local k = LR.doppler(v)
  local a, b = T.I.range(m.range or "380:780")
  a, b = a or 380, b or 780
  local w, h, gap = num(m.width, 9), num(m.height, 0.8), 0.8
  local function X(l) return (l - a) / (b - a) * w end
  local emission = str(m.kind, "absorption") == "emission"
  local list = T.I.list(m.lines or "410.2,434,486.1,656.3")
  local n = names(m, de and "Labor,Galaxie" or "laboratory,galaxy")
  local function strip(y, q, name)
    if emission then o:rect("fill=black", 0, y, w, y + h)
    else
      local N = 120
      for i = 0, N - 1 do
        local l = a + (b - a) * (i + 0.5) / N
        o:rect("fill=" .. rgb(Color.spectral_rgb(l)), w * i / N, y, min(w, w * (i + 1) / N + 0.012), y + h) end
    end
    for _, l in ipairs(list) do
      if l * q >= a and l * q <= b then
        o:line("rel line,draw=" .. (emission and rgb(Color.spectral_rgb(l * q)) or "black"), { X(l * q), y }, { X(l * q), y + h }) end
    end
    if name ~= "" then o:node("rel clock label,left", { -0.05, y + h / 2 }, name) end
  end
  strip(h + gap, 1, n[1]); o:stage(2); strip(0, k, n[2])
  for _, l in ipairs(list) do
    local p, q = l >= a and l <= b, l * k >= a and l * k <= b
    o:stage(2); if p and q and abs(k - 1) > 1e-6 then o:line("rel line shift", { X(l), h + gap }, { X(l * k), h }) end
    if bool(m.values, true) then
      o:stage(1); if p then o:node("rel line label,above", { X(l), 2 * h + gap }, plain(l)) end
      o:stage(2); if q then o:node("rel line label,below", { X(l * k), 0 }, plain(l * k)) end
    end
  end
  if bool(m.values, true) then
    o:stage(2); for _, y in ipairs{ 2 * h + gap, 0 } do o:node("rel line label," .. (y > 0 and "above" or "below") .. " right", { w, y }, "nm") end end
  o:stage(3); local t = "$v=\\relnum{" .. f(v) .. "}\\,c$, $\\lambda_E=\\pgfmathprintnumber[fixed,precision=3]{" .. f(k) .. "}\\,\\lambda_S$"
  caption(o, m, W, w / 2, -0.4, t, t)
end

------------------------------------------------------------------------
-- \relDopplerCurve: lambda_E / lambda_S ueber v/c
------------------------------------------------------------------------
new("dopplercurve", "width;height;max;transverse;mark;labels")
function cmd.dopplercurve.draw(W, _, m, rest, o)
  local w, h, top, de = num(m.width, 8), num(m.height, 5), num(m.max, 4), W.lang == "de"
  local X, Y = function(x) return (x + 1) / 2 * w end, function(y) return y / top * h end
  local function axis(p, q, t, side) o:line("rel axis,rel axis tip", p, q); o:node("rel axis label," .. side, q, t) end
  axis({ 0, 0 }, { w + 0.4, 0 }, "$\\frac vc$", "right"); axis({ X(0), 0 }, { X(0), h + 0.5 }, "$\\frac{\\lambda_E}{\\lambda_S}$", "above")
  for i = -2, 2 do
    o:line("rel tick", { X(i / 2), 0.06 }, { X(i / 2), -0.06 }); o:node("rel tick label,below", { X(i / 2), 0 }, number(i / 2)) end
  for i = 1, floor(top + 1e-6) do
    o:line("rel tick", { X(0) - 0.06, Y(i) }, { X(0) + 0.06, Y(i) }); o:node("rel tick label,left", { X(0), Y(i) }, "$" .. i .. "$") end
  local function curve(style, g, a, b)
    o:run(style, D.graph(function(x) return Y(g(x / w * 2 - 1)) end, X(a), X(b), w / 30)) end
  o:stage(2); curve("rel doppler classic", function(x) return 1 + x end, -1, min(1, top - 1))
  o:stage(4); local tr = bool(m.transverse, true)
  if tr then local z = sqrt(1 - 1 / (top * top)); curve("rel doppler transverse", LR.gamma, -min(z, 0.995), min(z, 0.995)) end
  o:stage(3); local q = {}                                -- in der Rapiditaet abgetastet, am Rand steil
  for i = 0, 160 do
    local e = -5 + (math.log(top) + 5) * i / 160
    q[#q + 1] = { X((math.exp(2 * e) - 1) / (math.exp(2 * e) + 1)), Y(math.exp(e)) } end
  o:poly("rel doppler exact,line join=round", q)
  if bool(m.labels, true) then
    local x = w + 0.5
    local function lab(i, style, t)
      o:line(style, { x, h - 0.6 * i }, { x + 0.6, h - 0.6 * i }); o:node("rel clock label,right", { x + 0.65, h - 0.6 * i }, t) end
    o:stage(3); lab(0, "rel doppler exact", de and "relativistisch" or "relativistic")
    o:stage(2); lab(1, "rel doppler classic", de and "ohne Zeitdilatation" or "without time dilation")
    o:stage(4); if tr then lab(2, "rel doppler transverse", de and "quer zur Bewegung" or "transverse") end
  end
  if m.mark ~= nil then
    o:stage(5); local v = speed(m.mark, 0.5, true)
    local y = LR.doppler(v)
    if y <= top then
      o:line("rel readoff", { X(v), 0 }, { X(v), Y(y) }); o:line("rel readoff", { X(v), Y(y) }, { X(0), Y(y) })
      o:node("rel event,relred", { X(v), Y(y) }, "")
      o:node("rel value,relred,above left", { X(v), Y(y) }, number(y)) end
  end
end

------------------------------------------------------------------------
-- \relHeadlight: gleichmaessig verteilte Strahlen werden gebuendelt
------------------------------------------------------------------------
new("headlight", "v;count;size;wavelength;color;cone;names;gap")
function cmd.headlight.draw(W, _, m, rest, o)
  local v, n, R, de = speed(m.v, 0.5), max(2, floor(num(m.count, 24))), num(m.size, 1.9), W.lang == "de"
  local wl, colored = num(m.wavelength, 550), bool(m.color, true)
  local t = names(m, de and "Quelle ruht,Quelle bewegt sich" or "source at rest,source moving")
  local x0 = 2 * R + num(m.gap, 1.6)
  local half = LR.aberrate(pi / 2, -v)        -- Rand der vorderen Haelfte
  for j, u in ipairs{ 0, v } do
    o:stage(j); local x = (j - 1) * x0
    if bool(m.cone, true) then
      local mid = v < 0 and pi or 0           -- nach vorn, halbe Oeffnung a
      local a = j == 1 and pi / 2 or abs(half - mid)
      local q = { { x, 0 } }
      for i = 0, 24 do
        local z = mid - a + 2 * a * i / 24
        q[#q + 1] = { x + (R + 0.12) * cos(z), (R + 0.12) * sin(z) } end
      o:poly("rel cone half", q, true)
    end
    for i = 0, n - 1 do
      local z = LR.aberrate(2 * pi * (i + 0.5) / n, -u)
      o:line("rel lamp ray" .. (colored and ",draw=" .. tint(wl / LR.shift(u, z)) or ""), { x + 0.12 * cos(z), 0.12 * sin(z) }, { x + R * cos(z), R * sin(z) })
    end
    o:node("rel source dot", { x, 0 }, "")
    if t[j] ~= "" then o:node("rel text,below", { x, -R - 0.15 }, t[j]) end
  end
  local s = v < 0 and -1 or 1
  local e = x0 + s * (R + 0.25)
  o:line("rel velocity", { e, 0 }, { e + s * 0.8, 0 }); o:node("rel clock label,above", { e + s * 0.4, 0 }, "$\\vec v$")
end

------------------------------------------------------------------------
-- \relBeaming: abgestrahlte Leistung ueber der Richtung
------------------------------------------------------------------------
new("beaming", "speeds;exponent;size;labels")
function cmd.beaming.draw(W, _, m, rest, o)
  local list, p, R = T.I.list(m.speeds or "0,0.3,0.5"), num(m.exponent, 4), num(m.size, 5)
  local big = 0
  for i, v in ipairs(list) do list[i] = speed(v, 0, true); big = max(big, LR.shift(abs(list[i]), 0) ^ p) end
  if big == 0 then return end
  local lo, hi, top = -0.5, 0.5, 0.5
  for i, v in ipairs(list) do
    o:stage(i); local q = {}
    for j = 0, 120 do
      local z = 2 * pi * j / 120
      z = z + 0.7 * sin(2 * z) * -0.5 * abs(v)  -- dichter an der Spitze
      local r = R * LR.shift(v, z) ^ p / big
      q[#q + 1] = { r * cos(z), r * sin(z) }
      lo, hi, top = min(lo, q[#q][1]), max(hi, q[#q][1]), max(top, q[#q][2])
    end
    o:poly("rel lobe,rel lobe " .. ((i - 1) % 5 + 1), q, true)
  end
  o:stage(1); o:line("rel axis,rel axis tip", { lo - 0.3, 0 }, { hi + 0.7, 0 }); o:node("rel clock label,right", { hi + 0.7, 0 }, "$\\vec v$")
  o:node("rel source dot", { 0, 0 }, "")
  if bool(m.labels, true) then
    for i, v in ipairs(list) do
      o:stage(i); local y = top + 0.3 + 0.45 * (#list - i)
      o:line("rel lobe,rel lobe " .. ((i - 1) % 5 + 1), { 0, y }, { 0.6, y }); o:node("rel clock label,right", { 0.65, y }, "$v=\\relnum{" .. f(v) .. "}\\,c$") end
  end
end

------------------------------------------------------------------------
-- \relStarfield: Blick nach vorn aus dem Raumschiff, stereographische Projektion.
-- Aberration vergroessert oder verkleinert dort nur den Massstab um den Dopplerfaktor.
------------------------------------------------------------------------
new("starfield", "v;toward;field;size;limit;lines;names;rings;color;print;text")
local function direction(sky, s)
  if s:match("^[%s%d%.%+%-]+,[%s%d%.%+%-]+$") then
    local p = K.splittop(s); return num(p[1], 0), num(p[2], 0) end
  local k = s:lower()
  for _, q in ipairs(sky.names) do for i = 1, 3 do if q[i]:lower() == k then return q[4], q[5] end end end
  for _, q in ipairs(sky.stars) do if q[5] and q[5]:lower() == k then return q[1], q[2] end end
  warn("\\relStarfield: toward=" .. s .. " unbekannt"); return 84, 0
end
function cmd.starfield.draw(W, _, m, rest, o)
  local sky = require("hhgym-base-skydata")
  local v, field, R, lim = speed(m.v, 0.5, true), max(5, min(150, num(m.field, 60))), num(m.size, 3.6), num(m.limit, 5)
  local ra, dec = direction(sky, str(m.toward, "Orion"))
  ra, dec = rad(ra), rad(dec)
  local dx, dy, dz = cos(dec) * cos(ra), cos(dec) * sin(ra), sin(dec)
  local ex, ey = -sin(ra), cos(ra)
  local nx, ny, nz = -sin(dec) * cos(ra), -sin(dec) * sin(ra), cos(dec)
  local q = R / tan(rad(field) / 2) * sqrt((1 - v) / (1 + v))
  -- Richtung im Ruhesystem der Sterne -> Bild, Dopplerfaktor
  local function project(a, d)
    a, d = rad(a), rad(d)
    local x, y, z = cos(d) * cos(a), cos(d) * sin(a), sin(d)
    local c = x * dx + y * dy + z * dz
    local s = q / max(1e-6, 1 + c)
    return { -s * (x * ex + y * ey), s * (x * nx + y * ny + z * nz) }, (1 + v * c) / sqrt(1 - v * v)
  end
  local light = bool(m.print, false)
  local colored = bool(m.color, true) and not light
  local ink = light and "black" or "white"
  circle(o, light and "rel sky,rel sky print" or "rel sky", { 0, 0 }, R)
  local bb = { o.bb[1], o.bb[2], o.bb[3], o.bb[4] }
  o:emit("\\begin{scope}"); o:emit("\\clip (0,0) circle[radius=" .. f(R) .. "];")
  if bool(m.lines, true) then
    for _, l in ipairs(sky.lines) do
      local c, pts, near = l[2], {}, false
      for i = 1, #c, 2 do
        local p = project(c[i], c[i + 1])
        if p[1] * p[1] + p[2] * p[2] < R * R then near = true end
        if abs(p[1]) + abs(p[2]) < 12 * R then pts[#pts + 1] = p end
      end
      if near then o:poly("rel constellation", pts) end
    end
  end
  local rings = num(m.rings, 0)
  if rings > 0 then for a = rings, 179, rings do
    local r = q * tan(rad(a) / 2)
    if r < 0.93 * R then circle(o, "rel sky ring", { 0, 0 }, r); o:node("rel sky ring,rel sky label", { 0, -r }, "$" .. K.fmt(a, 1) .. "^\\circ$") end end end
  local cache, label = {}, m.names ~= nil and num(m.names == true and 1.5 or m.names, 1.5) or nil
  local function bodycolor(T0)
    local k = floor(20 * math.log(max(500, min(2e5, T0))) + 0.5)
    if not cache[k] then cache[k] = rgb(Color.blackbody_rgb(math.exp(k / 20))) end
    return cache[k]
  end
  for _, s in ipairs(sky.stars) do
    local p, k = project(s[1], s[2])
    if p[1] * p[1] + p[2] * p[2] < R * R then
      -- Strahlung bleibt schwarz mit der Temperatur k T, das Bild des Sterns schrumpft um k^2
      local mag = s[3] - 2.5 * math.log(Color.planck(5.5e-7, k * s[4]) / Color.planck(5.5e-7, s[4]) / (k * k), 10)
      if mag <= lim then
        local d = min(1.8, 0.16 + 0.16 * (lim - mag))
        o:emit("\\fill[" .. (colored and bodycolor(k * s[4]):sub(1, -2):gsub("^{", "color={") .. "}" or ink) .. "] (" .. f(p[1]) .. "," .. f(p[2]) .. ") circle[radius=" .. f(d * 0.5) .. "mm];")
        if label and s[5] and mag <= label then o:node("rel sky label,right," .. ink, p, s[5]) end
      end
    end
  end
  o:emit("\\end{scope}"); o.bb = bb
  local t = "$v=\\relnum{" .. f(v) .. "}\\,c$"
  caption(o, m, W, 0, -R, t, t)
end

------------------------------------------------------------------------
-- \relTerrell: Weshalb ein schneller Wuerfel gedreht aussieht (Blick von oben)
------------------------------------------------------------------------
new("terrell", "v;size;names;values")
function cmd.terrell.draw(W, _, m, rest, o)
  local v, a, de = abs(speed(m.v, 0.6)), num(m.size, 2.2), W.lang == "de"
  local q = sqrt(1 - v * v)
  local n = names(m, de and "bewegt: Licht von der hinteren Ecke startet früher,ruhend und gedreht" or "moving: light from the far corner starts earlier,at rest and rotated")
  local yb = -0.9
  local function widths(x)                    -- was der Betrachter unten nebeneinander sieht
    o:line("rel look side", { x - v * a, yb }, { x, yb }); o:line("rel look front", { x, yb }, { x + q * a, yb })
    if bool(m.values, true) then
      o:node("rel clock label,below,relred", { x - v * a / 2, yb - 0.05 }, "$\\frac vc\\,a$")
      o:node("rel clock label,below,relblue", { x + q * a / 2, yb - 0.05 }, "$a\\sqrt{1-\\frac{v^2}{c^2}}$") end
  end
  o:rect("rel look ghost", -v * a, 0, (q - v) * a, a); o:rect("rel look body", 0, 0, q * a, a)
  o:line("rel look side", { 0, 0 }, { 0, a }); o:line("rel look front", { 0, 0 }, { q * a, 0 })
  o:line("rel starting ray", { -v * a, a }, { -v * a, yb + 0.05 })
  for _, x in ipairs{ 0, q * a } do o:line("rel starting ray", { x, 0 }, { x, yb + 0.05 }) end
  o:node("rel event,relred", { -v * a, a }, "")
  o:line("rel velocity", { q * a + 0.2, a / 2 }, { q * a + 1, a / 2 }); o:node("rel clock label,above", { q * a + 0.6, a / 2 }, "$\\vec v$")
  widths(0)
  local yt = yb - 1
  local wide = "rel text,below,text width=" .. f(max(3.4, 1.7 * a)) .. "cm,align=center"
  o:node(wide, { (q - v) * a / 2, yt }, n[1])
  o:stage(2); local x = q * a + 2.6 + v * a
  local A, B, C, E = { x, 0 }, { x + q * a, v * a }, { x + (q - v) * a, (q + v) * a }, { x - v * a, q * a }
  o:poly("rel look body", { A, B, C, E }, true)
  o:line("rel look side", A, E); o:line("rel look front", A, B)
  for _, p in ipairs{ A, B, E } do o:line("rel starting ray", p, { p[1], yb + 0.05 }) end
  o:line("rel readoff", A, { x + q * a, 0 })
  local al = math.asin(v)
  arc(o, "rel angle", A, 0.42 * a, 0, al)
  o:node("rel clock label", { x + 0.56 * a * cos(al / 2), 0.56 * a * sin(al / 2) }, "$\\alpha$")
  widths(x)
  o:node(wide, { x + (q - v) * a / 2, yt }, n[2] .. ",\\\\$\\sin\\alpha=\\frac vc$")
end

------------------------------------------------------------------------
-- \relAppearance: Koerper in Ruhe, gemessen (verkuerzt) und gesehen (Laufzeit des Lichts)
------------------------------------------------------------------------
new("appearance", "v;kind;show;distance;height;x;size;names;grid;gap;velocity")
-- Flaechen als Netze aus Vierecken, Eckpunkte {x, y, z}; z zeigt vom Betrachter weg
local function body(kind, n)
  local out = {}
  local function mesh(style, a, b, fn, normal)
    for i = 0, a - 1 do for j = 0, b - 1 do
      out[#out + 1] = { style = style, cull = normal, fn(i / a, j / b), fn((i + 1) / a, j / b), fn((i + 1) / a, (j + 1) / b), fn(i / a, (j + 1) / b) } end end
  end
  local function s(t) return 2 * t - 1 end
  if kind == "sphere" then
    mesh("rel look 1", 3 * n, 2 * n, function(u, w)
      local l, p = 2 * pi * u, pi * (w - 0.5)
      return { cos(p) * cos(l), sin(p), cos(p) * sin(l) } end, true)
  elseif kind == "wall" then
    mesh("rel look 1", 2 * n, n, function(u, w) return { 2 * s(u), s(w), 0 } end, false)
  else
    mesh("rel look 1", n, n, function(u, w) return { s(u), s(w), -1 } end, true)
    mesh("rel look 1", n, n, function(u, w) return { -s(u), s(w), 1 } end, true)
    mesh("rel look 2", n, n, function(u, w) return { -1, s(w), -s(u) } end, true)
    mesh("rel look 2", n, n, function(u, w) return { 1, s(w), s(u) } end, true)
    mesh("rel look 3", n, n, function(u, w) return { s(u), 1, s(w) } end, true)
    mesh("rel look 3", n, n, function(u, w) return { s(u), -1, -s(w) } end, true)
  end
  return out
end
function cmd.appearance.draw(W, _, m, rest, o)
  local v, kind, de = speed(m.v, 0.8), str(m.kind, "cube"), W.lang == "de"
  if kind ~= "cube" and kind ~= "sphere" and kind ~= "wall" then warn("kind: cube, sphere oder wall"); kind = "cube" end
  local d, h, X, size = max(2.2, num(m.distance, 6)), num(m.height, kind == "cube" and 2 or 0), num(m.x, 0), num(m.size, 1.3)
  local mesh = body(kind, max(1, floor(num(m.grid, kind == "cube" and 4 or 6))))
  local t = names(m, de and "in Ruhe,gemessen,gesehen" or "at rest,measured,seen")
  local label = { rest = t[1], measured = t[2], seen = t[3] }
  local q = sqrt(1 - v * v)
  -- der Mittelpunkt soll bei x = X gesehen werden: dann ist er jetzt schon bei now
  local now = X + v * sqrt(X * X + d * d + h * h)
  local map = {
    rest = function(p) return { X + p[1], p[2] - h, p[3] + d } end,
    measured = function(p) return { X + q * p[1], p[2] - h, p[3] + d } end,
    seen = function(p)
      local y, z = p[2] - h, p[3] + d
      return { LR.seen(now + q * p[1], sqrt(y * y + z * z), v), y, z } end,
  }
  local show = str(m.show, "all")
  show = show == "all" and { "rest", "measured", "seen" } or K.splittop(show)
  local pos = 0
  local base
  local panels = {}
  for _, s in ipairs(show) do
    s = K.trim(s)
    if not map[s] then warn("show: rest, measured, seen oder all")
    else
      local pic = { name = label[s], lo = math.huge, hi = -math.huge, bottom = math.huge }
      for _, face in ipairs(mesh) do
        local r, area = { style = face.style }, 0
        for i = 1, 4 do local p = map[s](face[i]); r[i] = { size * d * p[1] / p[3], size * d * p[2] / p[3] } end
        for i = 1, 4 do local a, b = r[i], r[i % 4 + 1]; area = area + a[1] * b[2] - b[1] * a[2] end
        if not face.cull or area > 1e-9 then
          pic[#pic + 1] = r
          for i = 1, 4 do pic.lo, pic.hi, pic.bottom = min(pic.lo, r[i][1]), max(pic.hi, r[i][1]), min(pic.bottom, r[i][2]) end
        end
      end
      panels[#panels + 1] = pic
      base = min(base or math.huge, pic.bottom)
    end
  end
  for i, pic in ipairs(panels) do
    o:stage(i)
    local dx = pos - pic.lo
    for _, r in ipairs(pic) do
      for i = 1, 4 do r[i][1] = r[i][1] + dx end
      o:poly("rel look face," .. r.style, r, true)
    end
    if pic.name ~= "" then o:node("rel text,below", { pos + (pic.hi - pic.lo) / 2, base - 0.1 }, pic.name) end
    pos = pos + pic.hi - pic.lo + num(m.gap, 0.9)
  end
  o:stage(#panels); if #panels > 0 and bool(m.velocity, true) then
    local x, y, s = pos - num(m.gap, 0.9) + 0.3, base + size, v < 0 and -1 or 1
    o:line("rel velocity", { x + 0.4 - 0.4 * s, y }, { x + 0.4 + 0.4 * s, y }); o:node("rel clock label,above", { x + 0.4, y }, "$\\vec v$") end
end
end
