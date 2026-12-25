-- hhgym-relativity-gravity.lua -- Bibliothek gravity von hhgym-relativity: Lichtkegel am
-- Schwarzen Loch, Kruskal- und Penrose-Diagramm, Trichterflaeche, freier Fall, Lichtwege,
-- Bahnen, Uhren im Schwerefeld, GPS
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
-- Einheiten: r in Schwarzschild-Radien r_s, Zeiten in r_s/c. Formeln: hhgym-base-schwarzschild
return function(T)
local K, D = T.K, T.D
local cmd, str, num, warn, number, join = T.cmd, T.str, T.I.num, T.I.warn, T.number, T.join
local sqrt, abs, min, max, floor, pi = math.sqrt, math.abs, math.min, math.max, math.floor, math.pi
local sin, cos, rad, deg = math.sin, math.cos, math.rad, math.deg
local S = require("hhgym-base-schwarzschild")
local P = T.parts()
local f, caption, plane, curve, legend, ellipse = P.f, P.caption, P.plane, P.curve, P.legend, P.ellipse
local C = 299792458                          -- m/s
local RSUN = 2.95325                         -- Schwarzschild-Radius der Sonne in km
local REARTH = 8.870056e-6                   -- der Erde in km
local EARTH = 6371                           -- mittlerer Erdradius in km

local function bool(v, default) return K.bool(v, default) end
local function choice(name, x, list)
  for w in list:gmatch("[^;]+") do if w == x then return x end end
  warn(name .. ": " .. list:gsub(";", ", ")); return (list:match("[^;]+"))
end
local function names(m, default)
  local s, d = K.splittop(str(m.names, default)), K.splittop(default)
  for i = 1, #d do s[i] = K.trim(s[i] or d[i]) end
  return s
end
local function flat() return "frames={S},axes=none,ticks=none,unit=1" end
local function new(name, opts) cmd[name] = { opts = D.set(opts), build = function() return {} end, scene = flat } end
local function rn(x) return "\\relnum{" .. K.fmt(x, 6) .. "}" end
local function signed(x, p)
  return (x < 0 and "-" or "+") .. "\\pgfmathprintnumber[fixed,precision=" .. (p or 1) .. "]{" .. K.fmt(abs(x), 6) .. "}" end
local function list(v, default)
  if v == nil then return T.I.list(default) end
  if v == true or str(v) == "none" or str(v) == "false" then return {} end
  return T.I.list(v)
end
local function inbox(o, B, style, pts)       -- Linienzug im Rechteck B
  local r = T.runs(B, pts)
  for _, q in ipairs(r) do o:poly(style, q) end
  return r[#r]
end
local function zigzag(o, B, style, pts)      -- Singularitaet: Zacken laengs eines dichten Linienzugs
  for _, r in ipairs(T.runs(B, pts)) do
    local q, s, last, side = { r[1] }, 0, 0, 1
    for i = 2, #r do
      local dx, dy = r[i][1] - r[i - 1][1], r[i][2] - r[i - 1][2]
      local l = sqrt(dx * dx + dy * dy)
      s = s + l
      if s - last >= 0.11 and l > 0 and i < #r then
        q[#q + 1] = { r[i][1] - side * 0.05 * dy / l, r[i][2] + side * 0.05 * dx / l }; side, last = -side, s end
    end
    q[#q + 1] = r[#r]
    o:poly(style, q)
  end
end
-- kleiner Lichtkegel in p mit den Richtungen a und b, Laenge l
local function cone(o, p, a, b, l)
  local function tip(d) local n = sqrt(d[1] * d[1] + d[2] * d[2]) return { p[1] + l * d[1] / n, p[2] + l * d[2] / n } end
  o:poly("rel small cone", { p, tip(a), tip(b) }, true)
end
local function rs(k) return k == 1 and "$r_s$" or "$" .. rn(k) .. "\\,r_s$" end

------------------------------------------------------------------------
-- Rechnung ohne Bild. mass in Sonnenmassen, height in km
------------------------------------------------------------------------
T.calcs["schwarzschild radius"] = function(m) return RSUN * num(m.mass, 1) end
T.calcs["clock rate"] = function(m) return S.restclock(max(1, num(m.r, 2))) end
T.calcs["orbit clock rate"] = function(m) return S.orbitclock(max(1.5, num(m.r, 3))) end
T.calcs["redshift"] = function(m) return 1 / S.restclock(max(1.000001, num(m.r, 2))) - 1 end
T.calcs["inside time"] = function(m)         -- freier Fall vom Horizont bis r = 0 in Mikrosekunden
  return 2 / 3 * RSUN * num(m.mass, 1) * 1000 / C * 1e6 end
local function gain(m)                       -- Mikrosekunden je Tag gegen eine Uhr am Boden
  local a, b = S.orbitgain(EARTH / REARTH, (EARTH + max(0, num(m.height, 20184))) / REARTH)
  return a * 86400e6, b * 86400e6
end
T.calcs["orbit gravity"] = function(m) return (gain(m)) end
T.calcs["orbit speed"] = function(m) return (select(2, gain(m))) end
T.calcs["orbit gain"] = function(m) local a, b = gain(m) return a + b end
local function tower(m) return 9.80665 * num(m.height, 1000) / C ^ 2 * num(m.days, 1) * 86400e9 end
T.calcs["tower gain"] = function(m) return tower(m) end  -- Nanosekunden, height in m
T.calcs["precession"] = function(m)          -- Bogensekunden je Jahrhundert um die Sonne
  local a, e, p = num(m.a, 57.909), num(m.e, 0.2056), num(m.period, 87.969)
  return deg(3 * pi * RSUN / (a * 1e6 * (1 - e * e))) * 3600 * 36525 / p
end
T.calcs["deflection"] = function(m)          -- Bogensekunden, r in km
  return deg(2 * RSUN * num(m.mass, 1) / num(m.r, 695700)) * 3600 end

------------------------------------------------------------------------
-- \relBlackHoleCones: Lichtkegel ueber r in drei Koordinatensystemen
------------------------------------------------------------------------
new("blackholecones", "coordinates;max;time;width;at;cone times;size;rays;fall;start;marks;names;text")
T.gravityparts = { cone = cone, zigzag = zigzag, inbox = inbox }   -- auch fuer die Bibliothek blackholes
function cmd.blackholecones.draw(W, _, m, rest, o)
  local de = W.lang == "de"
  local kind = choice("coordinates", str(m.coordinates, "schwarzschild"), "schwarzschild;eddington;painleve")
  local rmax, tmax, w = max(1.2, num(m.max, 4)), num(m.time, 4.5), num(m.width, 6)
  local k = w / rmax
  local h = tmax * k
  local B = { 0, 0, w, h }
  o:rect("rel hole inside", 0, 0, k, h)
  o:stage(2); local tl = { schwarzschild = "$t$", eddington = "$\\bar t$", painleve = "$T$" }
  -- Punkte dicht am Horizont, inside: r < 1
  local function sample(inside)
    local q, d = {}, inside and 1 or rmax - 1
    for i = 0, 220 do
      local e = d * math.exp(-16 * i / 220)
      q[#q + 1] = inside and 1 - e or 1 + e end
    return q
  end
  local ri, ro = sample(true), sample(false)
  local norays = str(m.rays) == "none" or str(m.rays) == "false"
  local gap = norays and 0 or num(m.rays, 1)
  if gap > 0 then
    for _, out in ipairs{ false, true } do for _, l in ipairs{ ri, ro } do
      local smooth = not out and kind ~= "schwarzschild"
      if not (smooth and l == ri) then
        if smooth then l = {}; for i = 0, 100 do l[i + 1] = rmax * i / 100 end end
        -- jeder Strahl geht am aeusseren Rand (oder bei r = 0) durch eine Zeit n * gap
        local c0 = S.ray(kind, smooth and rmax or l[1], out)
        for n = -40, 40 do
          local q = {}
          for i, r in ipairs(l) do q[i] = { r * k, (S.ray(kind, r, out) - c0 + n * gap) * k } end
          inbox(o, B, out and "rel ray out" or "rel ray in", q)
        end end end end
  end
  o:stage(1); P.plane(o, w, h, rmax, tmax, "$\\frac{r}{r_s}$", tl[kind] .. " in $\\frac{r_s}{c}$", nil, 1)
  local top = {}
  for i = 0, 60 do top[#top + 1] = { 0, h * i / 60 } end
  zigzag(o, { -1, 0, 1, h }, "rel singularity", top)
  o:line("rel event horizon", { k, 0 }, { k, h })
  local n = names(m, de and "Singularität,Horizont" or "singularity,horizon")
  if n[1] ~= "" then o:node("rel text,relred,rotate=90,above", { -0.55, h / 2 }, n[1]) end
  if n[2] ~= "" then o:node("rel text,above", { k, h }, n[2]) end
  if bool(m.fall, true) then
    o:stage(4); local r0 = min(rmax, max(1.01, num(m.start, 2.5)))
    local c0 = S.fall(kind, r0)
    for _, l in ipairs{ ro, ri } do
      local q = {}
      for _, r in ipairs(l) do if r <= r0 then q[#q + 1] = { r * k, (S.fall(kind, r) - c0) * k } end end
      if l == ro then table.insert(q, 1, { r0 * k, 0 }) end
      inbox(o, B, "rel fall", q) end
    local st = num(m.marks, 0.5)
    if st > 0 then for i = 0, floor(2 / 3 * r0 ^ 1.5 / st + 1e-9) do
      local r = max(1e-9, r0 ^ 1.5 - 1.5 * i * st) ^ (2 / 3)
      local y = (S.fall(kind, r) - c0) * k
      if abs(r - 1) > 1e-6 and y >= -1e-6 and y <= h then o:node("rel mark,relblue", { r * k, y }, "") end end end
  end
  o:stage(3); for _, t in ipairs(list(m["cone times"], "1,3")) do
    for _, r in ipairs(list(m.at, "0.5,1,1.5,2.5,3.5")) do
      if r > 0 and r <= rmax and not (kind == "schwarzschild" and abs(r - 1) < 1e-6) then
        local a, b = S.cone(kind, r)
        cone(o, { r * k, t * k }, a, b, num(m.size, 0.55)) end end end
  o:stage(1); local c = { schwarzschild = de and "Schwarzschild-Koordinaten" or "Schwarzschild coordinates",
    eddington = de and "Eddington-Finkelstein-Koordinaten" or "Eddington-Finkelstein coordinates",
    painleve = de and "Painlevé-Gullstrand-Koordinaten" or "Painlevé-Gullstrand coordinates" }
  caption(o, m, W, w / 2, -0.5, c[kind], c[kind])
end

------------------------------------------------------------------------
-- Gemeinsames fuer Kruskal und Penrose: Fall aus dem Unendlichen, Horizont bei V = v0
------------------------------------------------------------------------
local function infall(r, v0)                 -- X, T; V = exp((tbar + r)/2) ist ueberall glatt
  local lv = (S.fall("eddington", r) + r - S.fall("eddington", 1) - 1) / 2 + math.log(v0)
  local V = math.exp(lv)
  local U = -(r - 1) * math.exp(r - lv)
  return (V - U) / 2, (V + U) / 2
end
local function reflect(pts, sx, sy)
  local q = {}
  for i, p in ipairs(pts) do q[i] = { sx * p[1], sy * p[2] } end
  return q
end

------------------------------------------------------------------------
-- \relKruskal
------------------------------------------------------------------------
new("kruskal", "size;max;radii;times;fall;start;cross;cones;regions;labels;text")
function cmd.kruskal.draw(W, _, m, rest, o)
  local de = W.lang == "de"
  local size, top = num(m.size, 7.5), num(m.max, 2.5)
  local k = size / 2 / top
  local all = num(m.regions, 4) ~= 2         -- 2: nur Aussenraum und Schwarzes Loch
  local a = size / 2
  local B = { -a, -a, a, a }
  local lab = bool(m.labels, true)
  local mirror = all and { { 1, 1 }, { -1, -1 } } or { { 1, 1 } }
  -- Inneres des Schwarzen (und Weissen) Lochs
  for _, s in ipairs(mirror) do
    local q = { { 0, 0 } }
    for i = -60, 60 do
      local X = top * i / 60
      local y = min(sqrt(1 + X * X), top)
      if X * X <= y * y then q[#q + 1] = { X * k, max(abs(X), y) * k } end end
    o:poly("rel hole inside", reflect(q, 1, s[2]), true)
  end
  if not all then o:poly("rel limit", { { -a, a }, { a, -a } }) end
  o:stage(2); for _, r in ipairs(list(m.radii, "0.5,0.8,1.2,1.5,1.7")) do
    if r > 0 and abs(r - 1) > 1e-6 then
      local q, last = {}, nil
      for i = -80, 80 do local X, Y = S.kruskal(r, i / 10); q[#q + 1] = { X * k, Y * k } end
      for _, s in ipairs(mirror) do
        local z = inbox(o, B, "rel radius line", reflect(q, s[1], s[2]))
        if s[1] == 1 then last = z end end
      if lab and last then
        if r > 1 then local X = S.kruskal(r, 0) o:node("rel mark label,relgreen,fill=white,inner sep=1pt", { X * k, 0 }, "$" .. rn(r) .. "$")
        else local _, Y = S.kruskal(r, 0) o:node("rel mark label,relgreen,fill=black!8,inner sep=1pt", { 0, Y * k }, "$" .. rn(r) .. "$") end end
    end end
  o:stage(3); for _, t in ipairs(list(m.times, "-1,1")) do
    local z = (math.exp(t) - 1) / (math.exp(t) + 1)
    local e = inbox(o, B, "rel time line", { { all and -a or 0, all and -a * z or 0 }, { a, a * z } })
    if lab and e and t ~= 0 then o:node("rel mark label,black!60,right", e[#e], "$t=" .. rn(t) .. "$") end
    -- innen T = X / tanh(t/2), bis zur Singularitaet T^2 - X^2 = 1
    local y = 1 / sqrt(1 - z * z)
    o:line("rel time line", { all and -z * y * k or 0, all and -y * k or 0 }, { z * y * k, y * k })
  end
  o:stage(1); local sg = {}
  for i = -400, 400 do local X = top * i / 400; sg[#sg + 1] = { X * k, sqrt(1 + X * X) * k } end
  for _, s in ipairs(mirror) do zigzag(o, B, "rel singularity", reflect(sg, 1, s[2])) end
  o:line("rel axis,rel axis tip", { -a - 0.2, 0 }, { a + 0.4, 0 }); o:node("rel axis label,below", { a + 0.4, 0 }, "$X$")
  o:line("rel axis,rel axis tip", { 0, -a - 0.2 }, { 0, a + 0.4 }); o:node("rel axis label,left", { 0, a + 0.4 }, "$T$")
  o:line("rel event horizon", all and { -a, -a } or { 0, 0 }, { a, a })
  if all then o:line("rel event horizon", { -a, a }, { a, -a }) end
  local v0 = max(0.05, num(m.cross, 1.3))
  if bool(m.fall, true) then
    o:stage(4); local r0, q = max(1.01, num(m.start, 1.6)), {}
    for i = 0, 100 do local X, Y = infall(r0 * (1 - i / 100), v0); q[#q + 1] = { X * k, Y * k } end
    inbox(o, B, "rel fall", q)
    for _, r in ipairs(list(m.cones, "1.55,1,0.7")) do
      local X, Y = infall(r, v0)
      if abs(X) < top and abs(Y) < top then cone(o, { X * k, Y * k }, { -1, 1 }, { 1, 1 }, 0.32) end end
  end
  o:stage(1); if lab then
    o:node("rel region label", { 0.72 * a, 0.18 * a }, "I"); o:node("rel region label", { -0.17 * a, 0.3 * a }, "II")
    if all then o:node("rel region label", { -0.72 * a, 0.18 * a }, "III"); o:node("rel region label", { -0.17 * a, -0.3 * a }, "IV") end
    o:node("rel mark label,relred,above", { -0.42 * a, sqrt(1 + (0.42 * top) ^ 2) * k + 0.3 }, "$r=0$")
    o:node("rel mark label,rotate=45,above", { 0.86 * a, 0.86 * a }, "$r=r_s$")
  end
  caption(o, m, W, 0, -a - 0.2, nil, nil)
end

------------------------------------------------------------------------
-- \relPenrose
------------------------------------------------------------------------
new("penrose", "kind;size;radii;times;fall;cross;cones;labels;text")
function cmd.penrose.draw(W, _, m, rest, o)
  local de = W.lang == "de"
  local kind = choice("kind", str(m.kind, "blackhole"), "blackhole;flat;collapse;single")
  local k = num(m.size, kind == "blackhole" and 9 or 6) / pi / (kind == "blackhole" and 2 or 1)
  local lab = bool(m.labels, true)
  local big = { -100, -100, 100, 100 }
  local function Q(x, y) return { x * k, y * k } end
  local radii, times = list(m.radii, kind == "flat" and "0.5,1,2,4" or "0.5,0.8,1.3,2,4"), list(m.times, kind == "flat" and "-2,-0.7,0,0.7,2" or "-3,0,3")
  local function curves(fn, style, sx, sy, a, b, n)
    local q = {}
    for i = 0, n do local x, y = fn(a + (b - a) * i / n); q[i + 1] = Q(sx * x, sy * y) end
    o:poly(style, q)
  end
  local function text(p, side, t, style) if lab then o:node(join("rel label", style, side), p, t) end end
  local function zig(x1, x2, y)
    local q = {}
    for i = 0, 300 do q[i + 1] = Q(x1 + (x2 - x1) * i / 300, y) end
    zigzag(o, big, "rel singularity", q) end
  if kind == "flat" then
    for _, r in ipairs(radii) do
      o:stage(2); curves(function(z) return S.penroseflat(r, math.tan(z)) end, "rel radius line", 1, 1, -pi / 2 + 1e-6, pi / 2 - 1e-6, 80) end
    for _, t in ipairs(times) do
      o:stage(3); curves(function(z) return S.penroseflat(math.tan(z), t) end, "rel time line", 1, 1, 0, pi / 2 - 1e-6, 80) end
    o:stage(1); o:line("rel axis", Q(0, -pi), Q(0, pi))
    o:line("rel infinity", Q(0, pi), Q(pi, 0)); o:line("rel infinity", Q(pi, 0), Q(0, -pi))
    text(Q(0, 0), "left", "$r=0$"); text(Q(0, pi), "above", "$i^+$"); text(Q(0, -pi), "below", "$i^-$")
    if lab then
      o:stage(2)
      for _, r in ipairs(radii) do o:node("rel mark label,relgreen,fill=white,inner sep=1pt", Q((S.penroseflat(r, 0)), 0), "$" .. rn(r) .. "$") end end
    o:stage(4); if bool(m.fall, false) then curves(function(z) return S.penroseflat(abs(math.tan(z)) * 0.5, math.tan(z)) end, "rel fall", 1, 1, -pi / 2 + 1e-6, pi / 2 - 1e-6, 80) end
    for _, r in ipairs(list(m.cones, "1")) do local x, y = S.penroseflat(r, 0); cone(o, Q(x, y), { -1, 1 }, { 1, 1 }, 0.42) end
  elseif kind == "collapse" then             -- Stern: Oberflaeche nur schematisch
    local h = pi / 2
    local q = {}
    for i = 0, 60 do local s = i / 60; q[#q + 1] = Q(0.95 * sin(pi * s) ^ 1.2 * (1 - 0.25 * s) + 0.45 * s ^ 3, -pi + 1.5 * pi * s) end
    local z = { Q(0, h) }
    for i = 0, 60 do z[#z + 1] = Q(0, -pi + 1.5 * pi * i / 60) end
    local body = { Q(0, h), Q(0, -pi) }
    for _, p in ipairs(q) do body[#body + 1] = p end
    o:poly("rel hole inside", { Q(0, 0), Q(h, h), Q(0, h) }, true)
    o:stage(2); o:poly("rel star inside", body, true); o:poly("rel star surface", q)
    o:stage(1); o:line("rel axis", Q(0, -pi), Q(0, h)); zig(0, h, h)
    o:line("rel event horizon", Q(0, 0), Q(h, h))
    o:line("rel infinity", Q(h, h), Q(pi, 0)); o:line("rel infinity", Q(pi, 0), Q(0, -pi))
    text(Q(0, -0.9), "left", "$r=0$"); text(Q(h / 2, h), "above", "$r=0$", "relred,yshift=1mm")
    text(Q(h, h), "above right", "$i^+$"); text(Q(0, -pi), "below", "$i^-$")
    o:stage(2); text(Q(0.42, -0.9), "", de and "Stern" or "star", "anchor=center,font=\\footnotesize")
    o:stage(1); text(Q(1.75, 0.35), "", de and "Außenraum" or "exterior", "anchor=center,font=\\footnotesize")
  else
    local all = kind == "blackhole"
    local h = pi / 2
    local mirror = all and { { 1, 1 }, { -1, -1 } } or { { 1, 1 } }
    for _, s in ipairs(mirror) do o:poly("rel hole inside", { Q(0, 0), Q(h, s[2] * h), Q(-h, s[2] * h) }, true) end
    for _, s in ipairs(mirror) do
      for _, r in ipairs(radii) do if r > 0 and abs(r - 1) > 1e-6 then
        o:stage(2); curves(function(z) return S.penroserad(r, 6 * math.tan(z)) end, "rel radius line", s[1], s[2], -pi / 2 + 1e-3, pi / 2 - 1e-3, 120) end end
      for _, t in ipairs(times) do
        o:stage(3); curves(function(z) return S.penroserad(1 + math.exp(z), t) end, "rel time line", s[1], s[2], -30, 6, 120)
        curves(function(z) return S.penroserad(max(1e-9, 1 - math.exp(z)), t) end, "rel time line", s[1], s[2], -30, -1e-9, 120) end
      o:stage(1); zig(-h, h, s[2] * h)
      o:line("rel infinity", Q(s[1] * h, h), Q(s[1] * pi, 0)); o:line("rel infinity", Q(s[1] * pi, 0), Q(s[1] * h, -h))
      text(Q(s[1] * h, h), "above", "$i^+$"); text(Q(s[1] * h, -h), "below", "$i^-$")
    end
    o:line("rel event horizon", Q(all and -h or 0, all and -h or 0), Q(h, h))
    o:line(all and "rel event horizon" or "rel limit", Q(-h, h), Q(h, -h))
    if bool(m.fall, true) then
      o:stage(4)
      local v0 = max(0.05, num(m.cross, 1.3))
      local function at(r) local X, Y = infall(r, v0) return S.penrose(X, Y) end
      local q = {}
      for i = 0, 160 do q[#q + 1] = Q(at(60 * (1 - i / 160) ^ 4)) end
      -- davor laengs der Kurve bis i^-
      table.insert(q, 1, Q(h, -h)); o:poly("rel fall", q)
      for _, r in ipairs(list(m.cones, "2,1,0.7")) do local x, y = at(r); cone(o, Q(x, y), { -1, 1 }, { 1, 1 }, 0.32) end
    end
    if lab then
      for _, r in ipairs(radii) do if r > 0 and abs(r - 1) > 1e-6 then
        local x, y = S.penroserad(r, 0)
        o:stage(2); o:node("rel mark label,relgreen,inner sep=1pt,fill=" .. (r < 1 and "black!8" or "white"), Q(x, y), "$" .. rn(r) .. "$") end end
      o:stage(1); o:node("rel region label", Q(h * 1.0, 0.72), "I"); o:node("rel region label", Q(-0.35, 0.85), "II")
      if all then o:node("rel region label", Q(-h, 0.72), "III"); o:node("rel region label", Q(-0.35, -0.85), "IV")
        text(Q(-pi, 0), "left", "$i^0$") end
      text(Q(0, h), "above", "$r=0$", "relred,yshift=1mm")
    end
  end
  o:stage(1); text(Q(pi, 0), "right", "$i^0$")
  local a = kind == "flat" and Q(pi / 2, pi / 2) or Q(3 * pi / 4, pi / 4)
  local b = (kind == "flat" or kind == "collapse") and Q(pi / 2, -pi / 2) or Q(3 * pi / 4, -pi / 4)
  text(a, "above right", "$\\mathcal I^+$"); text(b, "below right", "$\\mathcal I^-$")
  caption(o, m, W, 0, o.bb[2] - 0.4, nil, nil)
end

------------------------------------------------------------------------
-- \relFunnel: Trichterflaeche (Flamm), Stern, Wurmloch
------------------------------------------------------------------------
new("funnel", "kind;max;star;width;depth;view;grid;labels;text")
function cmd.funnel.draw(W, _, m, rest, o)
  local View = require("hhgym-base-view")
  local kind = choice("kind", str(m.kind, "hole"), "hole;star;wormhole")
  local rmax = max(1.5, num(m.max, 7))
  local R = kind == "star" and max(1.13, num(m.star, 2.5)) or nil
  if R and R > rmax then R = rmax / 2 end
  local az, el = View.angles(str(m.view, "{-70}{28}"), -70, 28)
  local V = View.new{ az = az, el = el, scale = num(m.width, 8) / (2 * rmax) }
  local dz = num(m.depth, 1)
  local g = T.I.list(m.grid or "14,40")
  local nr, na = max(3, floor(g[1] or 14)), max(8, floor(g[2] or 40))
  local zmax = S.flamm(rmax)
  local r0 = R and 0 or 1
  local function height(r) return dz * S.flamm(r, R) end
  local rr = {}
  for i = 0, nr do rr[i] = r0 + (rmax - r0) * (i / nr) ^ (R and 1 or 1.7) end
  local face = {}
  local lowest = R and S.flamm(0, R) or 0
  local shift = kind == "wormhole" and 0 or dz * zmax
  for _, s in ipairs(kind == "wormhole" and { 1, -1 } or { 1 }) do
    for i = 0, nr - 1 do
      local mid = S.flamm((rr[i] + rr[i + 1]) / 2, R)
      local shade = floor(12 + 45 * (1 - (mid - lowest) / (zmax - lowest)) + 0.5)
      for j = 0, na - 1 do
        local q, dep = {}, 0
        for _, c in ipairs{ { i, j }, { i, j + 1 }, { i + 1, j + 1 }, { i + 1, j } } do
          local r, a = rr[c[1]], 2 * pi * c[2] / na
          local p = { r * cos(a), r * sin(a), s * height(r) - shift }
          dep = dep + V.depth(p)
          local x, y = V.proj(p)
          q[#q + 1] = { x, y }
        end
        face[#face + 1] = { q, dep, shade, star = R and rr[i + 1] <= R + 1e-9 }
      end end end
  table.sort(face, function(a, b) return a[2] < b[2] end)
  local function ring(style, r, z, from, to)
    local q = {}
    for i = 0, 60 do local a = from + (to - from) * i / 60; local x, y = V.proj{ r * cos(a), r * sin(a), z }; q[#q + 1] = { x, y } end
    o:poly(style, q) end
  for _, c in ipairs(face) do
    o:poly("rel sheet,fill=" .. (c.star and "brown!" or "relsheet!") .. c[3], c[1], true) end
  if R then ring("rel star surface", R, height(R) - shift, 0, 2 * pi)
  elseif kind == "hole" then ring("rel throat", 1, -shift, 0, 2 * pi)
  else ring("rel throat", 1, 0, rad(az) - pi / 2, rad(az) + pi / 2) end -- nur die Vorderseite
  caption(o, m, W, 0, o.bb[2], nil, nil)
end

------------------------------------------------------------------------
-- \relInfall: Fall in das Schwarze Loch nach zwei Uhren
------------------------------------------------------------------------
new("infall", "start;max;width;height;labels;text")
function cmd.infall.draw(W, _, m, rest, o)
  local de = W.lang == "de"
  local r0, tmax, w, h = max(1.05, num(m.start, 3)), num(m.max, 10), num(m.width, 8), num(m.height, 4.5)
  local top = r0 * 1.1
  o:rect("rel hole inside", 0, 0, w, h / top)
  local X, Y = plane(o, w, h, tmax, top, de and "Zeit in $\\frac{r_s}{c}$" or "time in $\\frac{r_s}{c}$", "$\\frac{r}{r_s}$", nil, 1)
  o:line("rel event horizon", { 0, Y(1) }, { w, Y(1) })
  local q = {}
  for i = 0, 200 do
    local r = 1 + (r0 - 1) * math.exp(-20 * i / 200)
    q[#q + 1] = { X(S.fall("schwarzschild", r) - S.fall("schwarzschild", r0)), Y(r) } end
  o:stage(2); inbox(o, { 0, 0, w, h }, "rel classic,solid", q)
  q = {}
  for i = 0, 100 do local r = r0 * (1 - (i / 100) ^ 2); q[#q + 1] = { X(2 / 3 * (r0 ^ 1.5 - r ^ 1.5)), Y(r) } end
  o:stage(3); inbox(o, { 0, 0, w, h }, "rel exact", q)
  if bool(m.labels, true) then
    legend(o, w - 4, h - 0.1, { { "rel exact", de and "Uhr des Fallenden" or "clock of the falling body", at = 3 }, { "rel classic,solid", de and "Uhr in großer Ferne" or "clock far away", at = 2 } })
    o:stage(1); o:node("rel text,above left", { w, Y(1) }, de and "Horizont" or "horizon") end
  o:stage(1); caption(o, m, W, w / 2, -0.8, nil, nil)
end

------------------------------------------------------------------------
-- \relLightPaths: Lichtwege am Schwarzen Loch
------------------------------------------------------------------------
new("lightpaths", "b;max;width;height;sphere;labels;text")
function cmd.lightpaths.draw(W, _, m, rest, o)
  local a, w = max(2, num(m.max, 7)), num(m.width, 9)
  local k = w / (2 * a)
  local h = num(m.height, 7) / 2
  local y1 = h / k
  local B = { -w / 2, -h, w / 2, h }
  local function stop(x, y) return abs(x) > a or abs(y) > y1 end
  o:stage(3); for _, b in ipairs(list(m.b, "-5,-4,-3,-2.65,-2,-1,0,1,2,2.65,3,4,5")) do
    if abs(b) < y1 then
      local p, gone = S.light(b, -a, stop)
      local q = {}
      for i, c in ipairs(p) do q[i] = { c[1] * k, c[2] * k } end
      inbox(o, B, gone and "rel light path,rel captured" or "rel light path", q)
      -- Pfeil am Anfang
      o:line("rel light path," .. (gone and "rel captured," or "") .. "-{Stealth[length=4.5pt,width=3.5pt]}", { -w / 2, b * k }, { -w / 2 + 0.5, b * k + 0 }) end end
  o:stage(2); if bool(m.sphere, true) then ellipse(o, "rel photon sphere", { 0, 0 }, 1.5 * k, 1.5 * k) end
  o:stage(1); ellipse(o, "rel black hole", { 0, 0 }, k, k)
  caption(o, m, W, 0, -h, nil, nil)
end

------------------------------------------------------------------------
-- \relOrbit: Rosettenbahn
------------------------------------------------------------------------
new("orbit", "near;far;turns;width;labels;text")
local function orbitset(m)
  local a, b = num(m.near, 5), num(m.far, 15)
  if a > b then a, b = b, a end
  if b - a < 1e-6 then b = a + 1e-3 end
  local p, adv
  if a > 1.5 then p, adv = S.orbit(a, b, max(1, floor(num(m.turns, 4)))) end
  if not p then warn("\\relOrbit: zwischen diesen Abstaenden gibt es keine Bahn, near ist zu klein") end
  return p, adv, a, b
end
T.calcs["orbit precession"] = function(m) local _, adv = orbitset(m) return adv and deg(adv) or 0 end
function cmd.orbit.draw(W, _, m, rest, o)
  local p, adv, a, b = orbitset(m)
  if not p then return end
  local k = num(m.width, 7) / (2 * b)
  local q = {}
  for i, c in ipairs(p) do q[i] = { c[1] * k, c[2] * k } end
  o:stage(2); o:poly("rel orbit", q)
  o:stage(1); ellipse(o, "rel black hole", { 0, 0 }, k, k)
  if bool(m.labels, true) then
    o:stage(3); for i = 0, max(1, floor(num(m.turns, 4))) do
      local z = i * (adv + 2 * pi)
      if i <= 1 then o:line("rel readoff", { 0, 0 }, { a * k * cos(z), a * k * sin(z) }) end
      o:node("rel event,relred", { a * k * cos(z), a * k * sin(z) }, "") end
    local t = "$\\Delta\\varphi=" .. rn(deg(adv)) .. "^\\circ$"
    caption(o, m, W, 0, -b * k, t, t) end
end

------------------------------------------------------------------------
-- \relClockRate: Gang der Uhren am Schwarzen Loch
------------------------------------------------------------------------
new("clockrate", "max;width;height;orbit;mark;labels")
function cmd.clockrate.draw(W, _, m, rest, o)
  local de = W.lang == "de"
  local rmax, w, h = max(2, num(m.max, 8)), num(m.width, 8), num(m.height, 4.5)
  o:rect("rel hole inside", 0, 0, w / rmax, h)
  local X, Y = plane(o, w, h, rmax, 1.1, "$\\frac{r}{r_s}$", "$\\frac{\\Delta\\tau}{\\Delta t}$", 1, 0.2)
  o:line("rel limit", { 0, Y(1) }, { w, Y(1) }); o:line("rel event horizon", { X(1), 0 }, { X(1), h })
  local function draw(style, fn, r0)
    curve(o, style, X, Y, function(s) local r = r0 + (rmax - r0) * s ^ 3 return r, fn(r) end, 0, 1, rmax, 1.1) end
  o:stage(2); draw("rel rest clock", S.restclock, 1)
  local orb = bool(m.orbit, true)
  o:stage(3); if orb then draw("rel orbit clock", S.orbitclock, 1.5) end
  if bool(m.labels, true) then
    local l = { { "rel rest clock", de and "ruhende Uhr" or "clock at rest", at = 2 } }
    if orb then l[2] = { "rel orbit clock", de and "Uhr auf einer Kreisbahn" or "clock on a circular orbit", at = 3 } end
    legend(o, w - 4.6, 1.3, l) end
  if m.mark ~= nil then
    o:stage(4); local r = max(1, num(m.mark, 2))
    local y = S.restclock(r)
    o:line("rel readoff", { X(r), 0 }, { X(r), Y(y) }); o:line("rel readoff", { X(r), Y(y) }, { 0, Y(y) })
    o:node("rel event,relred", { X(r), Y(y) }, ""); o:node("rel value,relred,above left", { X(r), Y(y) }, number(y)) end
end

------------------------------------------------------------------------
-- \relTowerClocks: zwei Uhren in verschiedener Hoehe
------------------------------------------------------------------------
local function dial(o, p, r, a)              -- a: Zeigerstellung in Grad ab 12 Uhr
  ellipse(o, "rel dial", p, r, r)
  for i = 0, 11 do local z = i * pi / 6; o:line("rel tick", { p[1] + 0.85 * r * sin(z), p[2] + 0.85 * r * cos(z) }, { p[1] + 0.97 * r * sin(z), p[2] + 0.97 * r * cos(z) }) end
  o:line("rel hand", p, { p[1] + 0.7 * r * sin(rad(a)), p[2] + 0.7 * r * cos(rad(a)) })
end
new("towerclocks", "height;days;size;names;values;text")
function cmd.towerclocks.draw(W, _, m, rest, o)
  local de = W.lang == "de"
  local h, d, H = num(m.height, 1000), num(m.days, 1), num(m.size, 4)
  local n = names(m, de and "oben,unten" or "top,bottom")
  o:line("rel ground", { -1.6, 0 }, { 3.6, 0 })
  o:poly("rel tower", { { -0.45, 0 }, { -0.25, H }, { 0.25, H }, { 0.45, 0 } }, true)
  o:stage(2); dial(o, { 1.5, H - 0.55 }, 0.55, 118); dial(o, { 1.5, 0.65 }, 0.55, 90)  -- Unterschied uebertrieben
  o:line("rel readoff", { 0.25, H - 0.55 }, { 0.95, H - 0.55 })
  o:line("rel measure", { -0.85, 0 }, { -0.85, H }); o:node("rel clock label,left", { -0.9, H / 2 }, "$h=" .. rn(h) .. "$\\,m")
  local x = 2.15
  o:stage(2); if n[1] ~= "" then o:node("rel text,right", { x, H - 0.55 }, n[1]) end
  if n[2] ~= "" then o:node("rel text,right", { x, 0.65 }, n[2]) end
  if bool(m.values, true) then
    o:stage(3); local t = tower(m)
    local u = "ns"
    if abs(t) >= 1000 then t, u = t / 1000, "\\textmu s" end
    local day = d == 1 and (de and "je Tag" or "per day") or (de and "in $" .. rn(d) .. "$ Tagen" or "in $" .. rn(d) .. "$ days")
    o:node("rel text,right,align=left,relred", { x, H / 2 }, "$\\Delta t=\\frac{g\\,h}{c^2}\\,t$\\\\$=" .. rn(t) .. "$\\," .. u .. " " .. day) end
  o:stage(1); caption(o, m, W, 1, -0.1, nil, nil)
end

------------------------------------------------------------------------
-- \relOrbitClocks: Vorgehen der Uhr je Tag ueber der Hoehe der Kreisbahn
------------------------------------------------------------------------
new("orbitclocks", "max;width;height;marks;mark;labels")
function cmd.orbitclocks.draw(W, _, m, rest, o)
  local de = W.lang == "de"
  local hmax, w, h = num(m.max, 40000), num(m.width, 8), num(m.height, 5)
  local lo, hi = -35, 60
  local k, y0 = h / (hi - lo), -lo * h / (hi - lo)
  local function X(z) return z / hmax * w end
  local function Y(v) return y0 + v * k end
  o:line("rel axis,rel axis tip", { 0, y0 }, { w + 0.4, y0 }); o:node("rel axis label,right,align=left", { w + 0.4, y0 }, de and "Höhe in\\\\1000\\,km" or "height in\\\\1000\\,km")
  o:line("rel axis,rel axis tip", { 0, 0 }, { 0, h + 0.4 }); o:node("rel axis label,above", { 0, h + 0.4 }, de and "\\textmu s je Tag" or "\\textmu s per day")
  local st = P.step(hmax, 5)
  for i = 1, floor(hmax / st + 1e-6) do o:line("rel tick", { X(i * st), y0 + 0.06 }, { X(i * st), y0 - 0.06 }); o:node("rel tick label,below", { X(i * st), y0 }, number(i * st / 1000)) end
  for v = -20, 60, 20 do if v ~= 0 then o:line("rel tick", { -0.06, Y(v) }, { 0.06, Y(v) }); o:node("rel tick label,left", { 0, Y(v) }, number(v)) end end
  local function draw(style, fn)
    local q = {}
    for i = 0, 100 do local z = hmax * (i / 100) ^ 2; local a, b = gain{ height = z }; q[#q + 1] = { X(z), Y(fn(a, b)) } end
    o:poly(style .. ",line join=round", q) end
  o:stage(2); draw("rel gravity part", function(a) return a end); o:stage(3); draw("rel speed part", function(_, b) return b end)
  o:stage(4); draw("rel clock sum", function(a, b) return a + b end)
  local marks = str(m.marks, de and "(400,ISS)(20184,GPS)(35786,geostationär)" or "(400,ISS)(20184,GPS)(35786,geostationary)")
  if marks ~= "none" and marks ~= "false" then
    o:stage(5); for q in marks:gmatch("%b()") do
      local z, t = q:match("^%(%s*([^,]+),(.*)%)$")
      z = num(z, 0)
      if z <= hmax then
        local a, b = gain{ height = z }
        o:node("rel event", { X(z), Y(a + b) }, ""); o:node("rel text," .. (a + b < 0 and "below right" or "below"), { X(z), Y(a + b) }, t or "") end end end
  if bool(m.labels, true) then
    legend(o, w + 0.6, h - 0.1, { { "rel gravity part", de and "Schwerkraft" or "gravity", at = 2 }, { "rel speed part", de and "Geschwindigkeit" or "speed", at = 3 }, { "rel clock sum", de and "zusammen" or "total", at = 4 } }) end
end

------------------------------------------------------------------------
-- \relGPS: Satellit auf seiner Bahn, massstaeblich
------------------------------------------------------------------------
new("gps", "height;earth;angle;values;names;text")
function cmd.gps.draw(W, _, m, rest, o)
  local de = W.lang == "de"
  local z, E, a = max(100, num(m.height, 20184)), num(m.earth, 0.7), rad(num(m.angle, 55))
  local R = E * (EARTH + z) / EARTH
  local n = names(m, de and "Erde,Satellit" or "Earth,satellite")
  local p = { R * cos(a), R * sin(a) }
  ellipse(o, "rel path", { 0, 0 }, R, R); ellipse(o, "rel earth", { 0, 0 }, E, E)
  local q = { E * cos(a), E * sin(a) }
  if R - E > 0.9 then P.wave(o, "rel wave", { p[1] - 0.28 * cos(a), p[2] - 0.28 * sin(a) }, q) end
  o:open("shift={(" .. f(p[1]) .. "," .. f(p[2]) .. ")},rotate=" .. f(deg(a)))
  for _, s in ipairs{ 1, -1 } do o:rect("rel satellite,fill=relblue!45", -0.07, s * 0.14, 0.07, s * 0.48) end
  o:rect("rel satellite", -0.12, -0.14, 0.12, 0.14)
  o:close()
  o:line("rel velocity", { p[1] - 0.55 * sin(a), p[2] + 0.55 * cos(a) }, { p[1] - 1.25 * sin(a), p[2] + 1.25 * cos(a) })
  o:node("rel clock label,above", { p[1] - 1.1 * sin(a), p[2] + 1.1 * cos(a) + 0.05 }, "$\\vec v$")
  if n[1] ~= "" then o:node("rel text", { 0, 0 }, n[1]) end
  if n[2] ~= "" then o:node("rel text,right", { p[1] + 0.3, p[2] + 0.1 }, n[2]) end
  o:stage(2); if bool(m.values, true) then
    local g, s = gain{ height = z }
    local km = abs(g + s) * 1e-6 * C / 1000
    local u = "$\\,\\textmu s"
    local x = R + 0.5
    local rows = de and { "Uhr im Satelliten je Tag:", "Schwerkraft", "Geschwindigkeit", "zusammen", "In dieser Zeitspanne legt Licht\\\\$%s$\\,km zurück." }
      or { "Clock in the satellite per day:", "gravity", "speed", "total", "In this span of time light\\\\travels $%s$\\,km." }
    o:node("rel text,right,align=left", { x, 0.95 }, rows[1])
    for i, v in ipairs{ g, s, g + s } do
      local y = 0.95 - 0.45 * i
      o:node("rel text,right" .. (i == 1 and ",relred" or i == 2 and ",relblue" or ""), { x, y }, rows[i + 1])
      o:node("rel text,left" .. (i == 1 and ",relred" or i == 2 and ",relblue" or ""), { x + 4, y }, "$" .. signed(v) .. u) end
    o:line("rel tick", { x + 0.1, -0.17 }, { x + 4, -0.17 })
    o:node("rel text,right,align=left", { x, -1.2 }, (rows[5]:gsub("%%s", function() return "\\pgfmathprintnumber[fixed,precision=1]{" .. K.fmt(km, 5) .. "}" end)))
  end
  o:stage(1); local t = (de and "Höhe " or "height ") .. "$" .. rn(z) .. "$\\,km"
  caption(o, m, W, 0, -R - 0.05, t, t)
end
end
