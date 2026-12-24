-- hhgym-lux-fourier.lua -- Bibliothek fourier: Fourier-Optik, Abbe-Versuch, Holografie
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Eintraege T.cmd.<name> wie in hhgym-lux.lua, Kennwerte in e.values. Transformation,
-- Objekte und Ausbreitung stehen in hhgym-base-fourier. Bilder sind PNG-Dateien neben dem Cache.
return function(T)
local K, C = T.K, T.C
local FT = require("hhgym-base-fourier")
local cmd, set, num, on, list, warn = T.cmd, T.set, T.num, T.on, T.list, T.warn
local V, U = T.vec, T.out
local add, sub, unit, dir, perp, len = V.add, V.sub, V.unit, V.dir, V.perp, V.len
local path, opts, node, f4, P = U.path, U.opts, U.node, U.f4, U.P
local abs, sqrt, max, min, huge = math.abs, math.sqrt, math.max, math.min, math.huge
local rad, deg, sin, cos, tan, atan = math.rad, math.deg, math.sin, math.cos, math.tan, math.atan
local pi, floor, ceil = math.pi, math.floor, math.ceil
local trim, length = K.trim, T.length

local function word(W, de, en) return W.lang == "de" and de or en end
local function text(m, key, i, default)
  local g = type(m[key]) == "string" and T.groups(m[key]) or {}
  return g[i] or default
end
local function str(v, d) if v == nil or v == true then return d end return trim(K.stripbraces(tostring(v))) end
local function has(m, key, default)
  local t = {}
  for _, k in ipairs(list(type(m[key]) == "string" and m[key] or default)) do t[k] = true end
  return t
end
local function start(W, m, args, kind, rest)
  local n
  if m.name and m.name ~= true then n = trim(K.stripbraces(m.name))
  else W.count = (W.count or 0) + 1; n = "lux-" .. kind .. "-" .. W.count end
  local e = { kind = kind, name = n, m = m, rest = rest, o = T.point(W, args[1], { 0, 0 }), values = {} }
  T.setpt(W, e, "", e.o)
  function e.p(x, y) return { e.o[1] + x, e.o[2] + (y or 0) } end
  e.nm = T.nm(m.wavelength, W.m.wavelength and W.nm or 632.8)
  return e
end

------------------------------------------------------------------------
-- Bilder: I(q) in 0..1 fuer ein n x n-Feld, Ausschnitt um den Faktor zoom vergroessert
------------------------------------------------------------------------
local function picture(W, e, out, k, n, I, x, y, a, gray, zoom)
  local PNG = require("hhgym-base-png")
  local R, G, B = W.rgb(e.nm)
  if gray or W.flags.bw then R, G, B = 1, 1, 1 end
  local byte, char = PNG.byte, string.char
  local w = floor(n / (zoom or 1) / 2 + 0.5) * 2
  local o = (n - w) // 2
  local rows = {}
  for j = 1, w do
    local t = {}
    for i = 1, w do
      local v, dim = I((j + o - 1) * n + i + o)
      v = max(0, min(1, v))
      local c, s = min(1, v / 0.75), max(0, (v - 0.75) / 0.25) * 0.6
      if gray then c, s = v, 0 end
      local r, g, b = R * c * (1 - s) + s, G * c * (1 - s) + s, B * c * (1 - s) + s
      if dim then r, g, b = 0.35 + 0.35 * r, 0.35 + 0.35 * g, 0.4 + 0.35 * b end    -- abgedeckt
      t[i] = char(byte(r), byte(g), byte(b))
    end
    rows[j] = table.concat(t)
  end
  local fn = (W.flags.outfile or "lux.tex"):gsub("%.tex$", "") .. "-" .. k .. ".png"
  PNG.write(fn, w, w, rows)
  local p = e.p(x, y)
  out[#out+1] = "\\luxFieldImage{" .. fn .. "}{" .. f4(p[1]) .. "}{" .. f4(p[2]) .. "}{" .. f4(a) .. "}{" .. f4(a) .. "}"
  path(out, opts("lux picture frame", e.rest), { p, add(p, { a, 0 }), add(p, { a, a }), add(p, { 0, a }) }, true)
end
local function size(m)                             -- Punkte je Bild: Zweierpotenz
  local r = num(m.resolution, 256)
  local n = 32
  while n < r and n < 1024 do n = n * 2 end
  return n
end
-- Nullfrequenz in die Mitte
local function shifted(q, n)
  local j, i = (q - 1) // n, (q - 1) % n
  return ((j + n // 2) % n) * n + (i + n // 2) % n + 1
end

------------------------------------------------------------------------
-- Raumfilter: Objekt, Fourierebene, Bild
------------------------------------------------------------------------
cmd.spatialfilter = { opts = set("object,periods,duty,size,phase,filter,radius,width,angle,shift,show,picture size,spacing,"
  .. "labels,resolution,wavelength,exposure,zoom,gray") }
function cmd.spatialfilter.build(W, m, args, rest)
  local e = start(W, m, args, "spatialfilter", rest)
  e.ob, e.ft = str(m.object, "mesh"), str(m.filter, "none")
  if not FT.shapes[e.ob] then warn("\\luxSpatialFilter: object=" .. e.ob .. " unbekannt"); e.ob = "mesh" end
  if not ({ none = 1, lowpass = 1, highpass = 1, bandpass = 1, slit = 1, knife = 1, phase = 1 })[e.ft] then
    warn("\\luxSpatialFilter: filter=" .. e.ft .. " unbekannt"); e.ft = "none" end
  e.per = num(m.periods, 12)
  local r1, r2 = T.pair(m.radius, nil, nil)
  if not r1 then r2 = num(m.radius, e.ft == "phase" and 1.5 or e.ft == "highpass" and 2 or e.per * 0.6) end
  e.r1, e.r2 = r1, r2
  local n = size(m)
  e.n = n
  e.picsize = num(m["picture size"], 3)
  local w, a = num(m.width, e.per * 0.6) / 2, rad(num(m.angle, 0))
  local sh = num(m.shift, 0)
  local ph = rad(num(m["phase"] ~= true and tonumber(m.phase) and m.phase or nil, 0))
  -- 1 = durchgelassen; Zahlen sind Perioden je Bild
  function e.pass(u, v)
    local r = sqrt(u * u + v * v)
    if e.ft == "lowpass" then return r <= r2 and 1 or 0
    elseif e.ft == "highpass" then return r >= r2 and 1 or 0
    elseif e.ft == "bandpass" then return r >= (r1 or r2 / 2) and r <= r2 and 1 or 0
    elseif e.ft == "slit" then return abs(-u * sin(a) + v * cos(a) - sh) <= w and 1 or 0
    elseif e.ft == "knife" then return u * cos(a) + v * sin(a) >= sh - 0.5 and 1 or 0
    elseif e.ft == "phase" and r <= r2 then return 1, pi / 2 end
    return 1
  end
  e.ph = ph
  return e
end
function cmd.spatialfilter.draw(W, e, out)
  local m, n = e.m, e.n
  local t = FT.object(e.ob, n, { periods = e.per, duty = num(m.duty, e.ob == "mesh" and 0.3 or 0.5), size = num(m.size, 0.5) })
  local re, im = {}, {}
  for q = 1, n * n do
    if e.ph ~= 0 then re[q], im[q] = cos(e.ph * t[q]), sin(e.ph * t[q]) else re[q], im[q] = t[q], 0 end
  end
  local a, b, S = FT.filter(re, im, n, e.pass)
  local ex = num(m.exposure, 1)
  local gray = on(m.gray, false)
  local s, gap = e.picsize, num(m.spacing, 0.4)
  local lab = on(m.labels, true)
  local names = { object = word(W, e.ph ~= 0 and "Phasenobjekt" or "Objekt", e.ph ~= 0 and "phase object" or "object"),
    spectrum = word(W, "Fourierebene", "Fourier plane"), image = word(W, "Bild", "image") }
  local k = 0
  for _, w in ipairs(list(type(m.show) == "string" and m.show or "object,spectrum,image")) do
    if names[w] then
      local I, z
      if w == "object" then I = function(q) return t[q] end
      elseif w == "spectrum" then
        local top = 0
        for q = 1, n * n do top = max(top, S[q]) end
        z = num(m.zoom, max(1, n / (9 * e.per)))
        I = function(q)
          local u, v = (q - 1) % n - n // 2, n // 2 - (q - 1) // n
          local x = S[shifted(q, n)] / top * 1e5
          local f = e.pass(u, v)
          return math.log(1 + x) / math.log(1 + 1e5) * 1.15, f == 0
        end
      else
        -- helles Bild mit voller Helligkeit, dunkles bis zum eigenen Maximum
        local top = 0
        for q = 1, n * n do top = max(top, a[q] ^ 2 + b[q] ^ 2) end
        if e.ph ~= 0 and e.ft == "none" then top = 2 end
        I = function(q) return (ex * (a[q] ^ 2 + b[q] ^ 2) / top) ^ (1 / 1.5) end
      end
      local x = k * (s + gap)
      k = k + 1
      picture(W, e, out, k, n, I, x, 0, s, gray or w == "object", z)
      if lab then node(out, opts("lux tick label", "below"), e.p(x + s / 2, 0), text(m, "labels", k, names[w])) end
    else warn("\\luxSpatialFilter: show=" .. w .. " unbekannt") end
  end
  T.label(out, m, e.p(k * (s + gap) / 2, s))
end

------------------------------------------------------------------------
-- Abbe-Versuch: Ordnungen, Fourierebene, Bild als Ueberlagerung
------------------------------------------------------------------------
cmd.abbe = { opts = set("type,f,f2,distance,orders,pass,order angle,periods,duty,object height,lens height,wavelength,lead,"
  .. "labels,curve height,object curve,spacing,aperture,filter") }
function cmd.abbe.build(W, m, args, rest)
  local e = start(W, m, args, "abbe", rest)
  e.ty = str(m.type, "microscope")
  if e.ty ~= "microscope" and e.ty ~= "4f" then warn("\\luxAbbe: type=" .. e.ty .. " unbekannt"); e.ty = "microscope" end
  local f, f2 = num(m.f, 2.2), num(m.f2, m.f and num(m.f, 2.2) or 2.2)
  e.f, e.f2 = f, f2
  e.g = e.ty == "4f" and f or num(m.distance, 1.45 * f)
  if e.g <= f and e.ty ~= "4f" then warn(e.name .. ": distance muss groesser als f sein"); e.g = 1.45 * f end
  e.b = e.ty == "4f" and f + 2 * f2 or f * e.g / (e.g - f)
  e.mag = e.ty == "4f" and -f2 / f or -e.b / e.g
  e.xf, e.xi = e.g + f, e.g + e.b                     -- Fourierebene, Bildebene ab dem Objekt
  e.M = floor(num(m.orders, 2))
  e.w1 = num(m["order angle"], 14)
  e.duty, e.per = num(m.duty, 0.5), floor(num(m.periods, 5))
  e.hob = num(m["object height"], 1.2)
  -- Winkel der Ordnungen: sin proportional zur Ordnung
  function e.w(k) local s = k * sin(rad(e.w1)) return abs(s) < 1 and math.asin(s) or nil end
  while e.M > 0 and not e.w(e.M) do e.M = e.M - 1 end
  local p = {}
  if m.pass then for _, k in ipairs(list(m.pass)) do p[floor(num(k, 0))] = true end
  else for k = -e.M, e.M do p[k] = true end end
  for k = -e.M, e.M do                                -- eine Blende der Hoehe aperture laesst nur die Mitte durch
    if m.aperture and abs(f * tan(e.w(k))) > num(m.aperture, 1) / 2 then p[k] = nil end
  end
  e.pass = p
  -- echte Groessen: Gitterperiode und noetige numerische Apertur
  local v = e.values
  local c = FT.grating(40, e.duty)
  e.c = c
  function e.I(x)                                     -- x in Gitterperioden (Objektmassstab)
    local re, im = 0, 0
    for k in pairs(p) do
      local a, w = c[abs(k)] or 0, 2 * pi * k * x
      re, im = re + a * cos(w), im + a * sin(w)
    end
    return re * re + im * im
  end
  local hi, lo = 0, huge
  for i = 0, 200 do local q = e.I(i / 200); hi, lo = max(hi, q), min(lo, q) end
  v.contrast = hi + lo > 0 and (hi - lo) / (hi + lo) or 0
  v.scale = abs(e.mag)
  if m.spacing then
    local d = length(m.spacing, "um", 1e-6)
    v["angle 1"] = e.nm * 1e-9 <= d and deg(math.asin(e.nm * 1e-9 / d)) or huge
    v.aperture = e.nm * 1e-9 / d
  end
  T.setpt(W, e, "fourier", e.p(e.xf)); T.setpt(W, e, "image", e.p(e.xi))
  for k = -e.M, e.M do T.setpt(W, e, "P" .. k, e.p(e.xf, f * tan(e.w(k)))) end
  return e
end
function cmd.abbe.draw(W, e, out)
  local m, f = e.m, e.f
  local lab = on(m.labels, true)
  local h = e.hob / 2
  local lead = num(m.lead, 1.1)
  local col = T.wlstyle(W, e.nm)
  local ymax = 0
  -- Beleuchtung: ebene Welle
  for i = -1, 1 do
    local t = { e.p(-lead, i * h * 0.9), e.p(0, i * h * 0.9) }
    path(out, opts("lux ray", col), t); T.arrows(out, t, opts("lux ray", col), true, 0.4)
  end
  local X = { e.g }
  if e.ty == "4f" then X[2] = e.xf + e.f2 end
  for k = -e.M, e.M do
    local w = e.w(k)
    local s, yf = tan(w), f * tan(w)
    local st = opts("lux ray", "lux order", "lux order " .. abs(k), e.rest)
    local A, B = {}, {}
    for i, t in ipairs{ A, B } do
      local y0 = (i == 1 and 1 or -1) * h * 0.9
      local yl = y0 + s * e.g
      ymax = max(ymax, abs(yl))
      t[1], t[2], t[3] = e.p(0, y0), e.p(e.g, yl), e.p(e.xf, yf)
      if e.pass[k] then
        if e.ty == "4f" then
          local yq = yf + (yf - yl) / f * e.f2
          t[4] = e.p(X[2], yq)
          ymax = max(ymax, abs(yq))
        end
        t[#t+1] = e.p(e.xi, e.mag * y0)
      end
    end
    for i = 1, #A - 1 do path(out, opts("lux order fill", "lux order " .. abs(k)), { A[i], A[i+1], B[i+1], B[i] }, true) end
    path(out, st, A); path(out, st, B)
  end
  path(out, opts("lux axis"), { e.p(-lead), e.p(e.xi + 0.3) })
  -- Objekt: Gitter
  local p = e.hob / e.per
  for i = 0, e.per do
    local a, b = -h + (i - 0.5 * (1 - e.duty)) * p, -h + (i + 0.5 * (1 - e.duty)) * p
    path(out, opts("lux grating line"), { e.p(0, max(-h, a)), e.p(0, min(h, b)) })
  end
  -- Linsen
  local lh = 2 * num(m["lens height"], 2 * ymax + 0.5) / 2
  for i, x in ipairs(X) do
    local L = T.part(W, e, "lens", "name=" .. e.name .. "-L" .. i .. ",f=" .. f4(i == 1 and f or e.f2) .. ",height=" .. f4(lh), { P(e.p(x)) })
    cmd.lens.draw(W, L, out)
  end
  -- Filter in der Fourierebene: undurchlaessig, wo eine Ordnung fehlt
  local H = f * tan(e.w(e.M)) + 0.55
  local missing = false
  for k = -e.M, e.M do missing = missing or not e.pass[k] end
  path(out, opts("lux fourier plane"), { e.p(e.xf, -H), e.p(e.xf, H) })
  if missing then
    local y = -H
    for k = -e.M, e.M do
      local c = f * tan(e.w(k))
      if e.pass[k] then
        path(out, opts("lux aperture"), { e.p(e.xf, y), e.p(e.xf, c - 0.13) })
        y = c + 0.13
      end
    end
    path(out, opts("lux aperture"), { e.p(e.xf, y), e.p(e.xf, H) })
  end
  for k = -e.M, e.M do
    local q = e.p(e.xf, f * tan(e.w(k)))
    out[#out+1] = "\\fill" .. opts("lux order", "lux order " .. abs(k)) .. " " .. P(q) .. " circle[radius=0.055];"
    if lab then node(out, opts("lux tick label", "right=2pt", "lux backed"), q, "$" .. (k > 0 and "+" or "") .. k .. "$") end
  end
  -- Bild: Intensitaet als Kurve neben der Bildebene
  local hi = abs(e.mag) * h
  path(out, opts("lux screen"), { e.p(e.xi, -hi - 0.25), e.p(e.xi, hi + 0.25) })
  local ch = num(m["curve height"], 1)
  local top = 1e-12
  for i = 0, 200 do top = max(top, e.I(i / 200)) end
  local t = {}
  for i = 0, 40 * e.per do
    local y = -h + e.hob * i / (40 * e.per)
    -- Mitte der Oeffnungen: halbe Periode ueber dem Rand
    t[#t+1] = e.p(e.xi + 0.12 + ch * e.I((y + h) / p - 0.5) / top, e.mag * y)
  end
  path(out, opts("lux graph axis"), { e.p(e.xi + 0.12, -hi), e.p(e.xi + 0.12, hi) })
  path(out, opts("lux intensity", col), t)
  if lab then
    local y = -max(H, lh / 2) - 0.1
    node(out, opts("lux tick label", "below"), e.p(0, y), text(m, "labels", 1, word(W, "Gitter", "grating")))
    node(out, opts("lux tick label", "below"), e.p(e.xf, y), text(m, "labels", 2, word(W, "Fourierebene", "Fourier plane")))
    node(out, opts("lux tick label", "below"), e.p(e.xi, min(y, -hi - 0.3)), text(m, "labels", 3, word(W, "Bildebene", "image plane")))
  end
  T.label(out, m, e.p(e.xi / 2, max(H, lh / 2)))
end

------------------------------------------------------------------------
-- Holografie: Aufnahme und Wiedergabe als Skizze
------------------------------------------------------------------------
cmd.hologram = { opts = set("type,wavelength,labels,object,eye,scale factor,reference angle,waves") }
function cmd.hologram.build(W, m, args, rest)
  local e = start(W, m, args, "hologram", rest)
  e.ty = str(m.type, "recording")
  if not ({ recording = 1, virtual = 1, real = 1 })[e.ty] then warn("\\luxHologram: type=" .. e.ty .. " unbekannt"); e.ty = "recording" end
  -- Platte im Ursprung, Gegenstand links davon, Referenz von oben links
  e.a = num(m["reference angle"], 32)
  e.X, e.ob = -3.4, num(m.object, 1.1)
  e.values["fringe spacing"] = e.nm * 1e-3 / (2 * sin(rad(e.a) / 2))        -- Mikrometer
  T.setpt(W, e, "plate", e.o); T.setpt(W, e, "object", e.p(e.X, -0.5))
  return e
end
function cmd.hologram.draw(W, e, out)
  local m, a = e.m, rad(e.a)
  local col = T.wlstyle(W, e.nm)
  local H = 1.25                                    -- halbe Plattenhoehe
  local lab = on(m.labels, true)
  local s = e.ob
  local d = { cos(a), -sin(a) }                      -- Referenz laeuft nach rechts unten
  local function figure(c, mir, st)                 -- Gegenstand: Spielfigur
    local t = {}
    for _, q in ipairs{ { -0.32, -0.5 }, { 0.32, -0.5 }, { 0.32, -0.38 }, { 0.12, -0.25 }, { 0.09, 0.08 }, { 0.2, 0.12 }, { 0.2, 0.2 }, { -0.2, 0.2 }, { -0.2, 0.12 }, { -0.09, 0.08 }, { -0.12, -0.25 }, { -0.32, -0.38 } } do
      t[#t+1] = add(c, { q[1] * s * mir, q[2] * s })
    end
    path(out, opts("lux hologram object", st), t, true)
    out[#out+1] = "\\path" .. opts("lux hologram object", st) .. " " .. P(add(c, { 0, 0.34 * s })) .. " circle[radius=" .. f4(0.17 * s) .. "];"
  end
  local O_ = e.p(e.X, 0)
  local function sheet(from, dirv, l, st, back)      -- Parallelbuendel auf die Platte
    local A, B = e.p(0, -H * 0.9), e.p(0, H * 0.9)
    local a1, b1 = add(A, dirv, from), add(B, dirv, from)
    path(out, opts("lux reference beam", st, "fill=" .. T.wlcolor(W, e.nm)), { a1, A, B, b1 }, true)
    for i = -1, 1 do
      local q = e.p(0, i * H * 0.9)
      local t = back and { q, add(q, dirv, from) } or { add(q, dirv, from), q }
      path(out, opts("lux ray", col, st), t); T.arrows(out, t, opts("lux ray", col, st), true)
    end
  end
  if e.ty == "recording" then
    -- Laser, Strahlteiler, Spiegel: Lichtwege auf achsenparallelen Stuecken
    local L, S = e.p(-8.2, 2.5), e.p(-5.6, 2.5)
    local R0 = e.p(-3.4, 2.5)                        -- Aufweitung der Referenz
    local function beam(t) path(out, opts("lux ray", "lux setup beam", col), t); T.arrows(out, t, opts("lux ray", "lux setup beam", col), true, 1) end
    local M2 = { S[1], O_[2] }
    beam{ L, S }; beam{ S, R0 }; beam{ S, M2 }
    beam{ M2, add(M2, { 0.75, 0 }) }
    -- Objektbuendel
    local q = add(M2, { 0.75, 0 })
    path(out, opts("lux reference beam", "fill=" .. T.wlcolor(W, e.nm)), { q, add(O_, { -0.1, 0.5 * s }), add(O_, { -0.1, -0.5 * s }) }, true)
    for i = -1, 1, 2 do path(out, opts("lux ray", col), { q, add(O_, { -0.1, i * 0.5 * s }) }) end
    -- Referenzbuendel vom Spiegel R0 aufgeweitet auf die Platte
    path(out, opts("lux reference beam", "fill=" .. T.wlcolor(W, e.nm)), { R0, e.p(0, H * 0.95), e.p(0, -H * 0.95) }, true)
    for i = -1, 1 do local t = { R0, e.p(0, i * H * 0.95) }; path(out, opts("lux ray", col), t); T.arrows(out, t, opts("lux ray", col), true) end
    if on(m.waves, true) then                       -- Objektwelle: Kreiswellen vom Gegenstand
      for i = 1, 6 do local r = 0.85 + 0.38 * i; path(out, opts("lux object wave"), T.arcpts(O_, r, -deg(atan(H, 3.4)), deg(atan(H, 3.4)), 16)) end
    end
    figure(O_, 1)
    path(out, opts("lux laser"), { add(L, { -1.5, -0.25 }), add(L, { 0, -0.25 }), add(L, { 0, 0.25 }), add(L, { -1.5, 0.25 }) }, true)
    if lab then node(out, opts("lux tick label"), add(L, { -0.75, 0 }), text(m, "labels", 1, "Laser")) end
    path(out, opts("lux beam splitter plate"), { add(S, { -0.25, 0.25 }), add(S, { 0.25, -0.25 }) })
    path(out, opts("lux mirror"), { add(M2, { -0.25, 0.25 }), add(M2, { 0.25, -0.25 }) })
    out[#out+1] = "\\path" .. opts("lux glass") .. " " .. P(add(q, { 0, 0 })) .. " ellipse[x radius=0.07, y radius=0.22];"
    local w = atan(-R0[2] + e.o[2], e.o[1] - R0[1]) / 2 + pi / 2
    path(out, opts("lux mirror"), { add(R0, { cos(w), sin(w) }, 0.35), add(R0, { cos(w), sin(w) }, -0.35) })
    if lab then
      node(out, opts("lux tick label", "above"), add(S, { 0, 0.3 }), text(m, "labels", 2, word(W, "Strahlteiler", "beam splitter")))
      node(out, opts("lux tick label", "above right"), e.p(-1.75, 2.0), text(m, "labels", 3, word(W, "Referenzwelle", "reference wave")))
      node(out, opts("lux tick label", "below"), add(O_, { 0.1, -0.55 * s }), text(m, "labels", 4, word(W, "Gegenstand", "object")))
      node(out, opts("lux tick label", "below"), e.p(-1.75, -1.0), text(m, "labels", 5, word(W, "Objektwelle", "object wave")))
    end
  else
    local virt = e.ty == "virtual"
    -- Referenz (bei real: umgekehrt laufend von rechts unten), Objektwelle laeuft weiter
    sheet(virt and -3.6 or 2.6, d, nil, nil)
    if virt then
      sheet(1.6, d, nil, "lux zero order", true)
      figure(O_, 1, "lux virtual figure")
      for i = -1, 1 do
        local q = e.p(0, i * H * 0.7)
        local u = unit(sub(q, O_))
        path(out, opts("lux virtual ray"), { O_, q })
        local t = { q, add(q, u, 2) }
        path(out, opts("lux ray", "lux object ray", col), t); T.arrows(out, t, opts("lux ray", "lux object ray", col), true)
      end
      if on(m.waves, true) then for i = 0, 3 do path(out, opts("lux object wave"), T.arcpts(O_, 3.9 + 0.38 * i, -15, 15, 12)) end end
      if on(m.eye, true) and T.eyesymbol then T.eyesymbol(out, e.p(3, 0), 0, 0.8) end
    else
      for i = -1, 1 do
        local q = e.p(0, i * H * 0.8)
        for _, y in ipairs{ 0.34 * s, -0.4 * s } do
          local t = { q, add(O_, { 0, y }) }
          path(out, opts("lux ray", "lux object ray", col), t); T.arrows(out, t, opts("lux ray", "lux object ray", col), y > 0)
        end
      end
      figure(O_, 1, "lux real figure")
    end
    if lab then
      node(out, opts("lux tick label", "below"), add(O_, { 0, -0.55 * s }), text(m, "labels", 1, virt and word(W, "virtuelles Bild", "virtual image") or word(W, "reelles Bild", "real image")))
      node(out, opts("lux tick label", virt and "above right" or "below right"), virt and add(e.p(0, H), d, -2.9) or add(e.p(0, -H), d, 1.4),
        text(m, "labels", 2, virt and word(W, "Referenzwelle", "reference wave") or word(W, "umgekehrte Referenzwelle", "conjugate reference wave")))
    end
  end
  path(out, opts("lux hologram plate"), { e.p(-0.05, -H), e.p(0.05, -H), e.p(0.05, H), e.p(-0.05, H) }, true)
  if lab then
    node(out, opts("lux tick label", "below"), e.p(0.1, -H - (e.ty == "recording" and 0.02 or 0.02)),
      text(m, "labels", e.ty == "recording" and 6 or 3, e.ty == "recording" and word(W, "Fotoplatte", "plate") or word(W, "Hologramm", "hologram")))
  end
  T.label(out, m, e.p(-3, 3))
end

------------------------------------------------------------------------
-- Hologramm rechnen: Gegenstand, Interferenzmuster, Wiedergabe
------------------------------------------------------------------------
cmd.hologrampattern = { opts = set("object,size,periods,duty,distance,pixel,wavelength,reference angle,show,picture size,spacing,labels,"
  .. "resolution,exposure,zoom,gray,focus") }
function cmd.hologrampattern.build(W, m, args, rest)
  local e = start(W, m, args, "hologrampattern", rest)
  e.ob = str(m.object, "letter")
  if not FT.shapes[e.ob] then warn("\\luxHologramPattern: object=" .. e.ob .. " unbekannt"); e.ob = "letter" end
  e.n, e.dx, e.lam = size(m), length(m.pixel, "um", 5e-6), e.nm * 1e-9
  e.z = length(m.distance, "mm", 0.01)
  e.zf = m.focus and length(m.focus, "mm", e.z) or e.z
  -- Traegerfrequenz in Perioden je Bild, ganzzahlig und hoechstens 0.3 je Bildpunkt
  local most = 0.3 * e.n
  local want = m["reference angle"] and sin(rad(num(m["reference angle"], 1))) / e.lam * e.n * e.dx or 0.25 * e.n
  if want > most then warn(e.name .. ": Streifen feiner als das Pixelraster, reference angle verkleinert"); want = most end
  e.k = max(1, floor(want + 0.5))
  local v = e.values
  v["reference angle"] = deg(math.asin(min(1, e.k * e.lam / (e.n * e.dx))))
  v["fringe spacing"] = e.n * e.dx / e.k * 1e6
  v.width = e.n * e.dx * 1e3
  return e
end
local function hologram(e)
  local m, n = e.m, e.n
  local t = FT.object(e.ob, n, { size = num(m.size, 0.42), periods = num(m.periods, 8), duty = num(m.duty, 0.5) })
  local zero = {}
  for q = 1, n * n do zero[q] = 0 end
  -- Gegenstand auf das Band begrenzen, das sich vom Rest trennen laesst
  local band = e.k * 0.4
  local a = FT.filter(t, zero, n, function(u, v) return math.exp(-(u * u + v * v) / (band * band)) end)
  local re, im = FT.propagate(a, zero, n, e.dx, e.z, e.lam)
  local I, top = {}, 0
  for q = 1, n * n do
    local w = 2 * pi * e.k * ((q - 1) % n) / n
    I[q] = (re[q] + cos(w)) ^ 2 + (im[q] + sin(w)) ^ 2
    top = max(top, I[q])
  end
  -- Wiedergabe: mit der Referenz beleuchten, Seitenband auswaehlen, zurueck in die Gegenstandsebene
  local br, bi = {}, {}
  for q = 1, n * n do
    local w = 2 * pi * e.k * ((q - 1) % n) / n
    br[q], bi[q] = I[q] * cos(w), I[q] * sin(w)
  end
  local r2 = (e.k / 2) ^ 2
  br, bi = FT.filter(br, bi, n, function(u, v) return u * u + v * v < r2 and 1 or 0 end)
  br, bi = FT.propagate(br, bi, n, e.dx, -e.zf, e.lam)
  return a, I, top, br, bi
end
function cmd.hologrampattern.draw(W, e, out)
  local m, n = e.m, e.n
  local a, I, top, br, bi = hologram(e)
  local s, gap, ex = num(m["picture size"], 3), num(m.spacing, 0.4), num(m.exposure, 1)
  local names = { object = word(W, "Gegenstand", "object"), hologram = word(W, "Hologramm", "hologram"),
    detail = word(W, "Ausschnitt", "detail"), reconstruction = word(W, "Wiedergabe", "reconstruction") }
  local mb = 0
  for q = 1, n * n do mb = max(mb, br[q] ^ 2 + bi[q] ^ 2) end
  local k = 0
  for _, w in ipairs(list(type(m.show) == "string" and m.show or "object,hologram,reconstruction")) do
    if names[w] then
      local f, z
      if w == "object" then f = function(q) return a[q] * a[q] end
      elseif w == "reconstruction" then f = function(q) return ex * (br[q] ^ 2 + bi[q] ^ 2) / mb end
      else f = function(q) return (I[q] / top) ^ 0.6 end; z = w == "detail" and num(m.zoom, 5) or nil end
      local x = k * (s + gap)
      k = k + 1
      picture(W, e, out, k, n, f, x, 0, s, on(m.gray, false) or w == "hologram" or w == "detail", z)
      if on(m.labels, true) then node(out, opts("lux tick label", "below"), e.p(x + s / 2, 0), text(m, "labels", k, names[w])) end
    else warn("\\luxHologramPattern: show=" .. w .. " unbekannt") end
  end
  T.label(out, m, e.p(k * (s + gap) / 2, s))
end

------------------------------------------------------------------------
-- Zonenplatte: das Hologramm eines Punktes
------------------------------------------------------------------------
cmd.zoneplate = { opts = set("f,wavelength,zones,size,type,rays,labels,positive") }
function cmd.zoneplate.build(W, m, args, rest)
  local e = start(W, m, args, "zoneplate", rest)
  e.fr, e.lam = length(m.f, "cm", 0.5), e.nm * 1e-9
  e.N, e.R = floor(num(m.zones, 15)), num(m.size, 4) / 2
  function e.r(k) return sqrt(k * e.lam * e.fr + (k * e.lam / 2) ^ 2) end
  setmetatable(e.values, { __index = function(_, key)
    local k = tostring(key):match("^radius (%d+)$")
    if k then return e.r(tonumber(k)) * 1e3 end      -- mm
    if key == "diameter" then return 2 * e.r(e.N) * 1e3 end
    if key == "resolution" then return 1.22 * (e.r(e.N) - e.r(e.N - 1)) * 1e6 end   -- Mikrometer
  end })
  return e
end
function cmd.zoneplate.draw(W, e, out)
  local m = e.m
  local k = e.R / e.r(e.N)
  local function disc(r, st) out[#out+1] = "\\fill" .. opts(st, e.rest) .. " " .. P(e.o) .. " circle[radius=" .. f4(r) .. "];" end
  if str(m.type, "binary") == "sine" then            -- Gabor: stufenlos wie im Hologramm
    local n = 14 * e.N
    for i = n, 1, -1 do
      local q = (i - 0.5) / n * e.N
      disc(k * e.r(i / n * e.N), "black!" .. f4(50 - 50 * cos(pi * q)))
    end
  else
    for i = e.N, 1, -1 do
      local dark = (i % 2 == 0) == on(m.positive, true)
      disc(k * e.r(i), dark and "lux zone" or "lux open zone")
    end
  end
  out[#out+1] = "\\path" .. opts("lux ring border") .. " " .. P(e.o) .. " circle[radius=" .. f4(e.R) .. "];"
  if m.rays then                                     -- Seitenansicht: Strahlen zum Brennpunkt
    local l = num(m.rays ~= true and tonumber(m.rays) and m.rays or nil, 4)
    local x = e.R + 1.8
    for i = e.N, 1, -1 do
      if (i % 2 == 1) == on(m.positive, true) then
        for _, s in ipairs{ 1, -1 } do
          local y = s * k * (e.r(i) + e.r(i - 1)) / 2
          if i == 1 then y = 0 end
          path(out, opts("lux ray", T.wlstyle(W, e.nm)), { e.p(x - 1, y), e.p(x, y), e.p(x + l, 0) })
        end
      else for _, s in ipairs{ 1, -1 } do path(out, opts("lux aperture"), { e.p(x, s * k * e.r(i - 1)), e.p(x, s * k * e.r(i)) }) end end
    end
    out[#out+1] = "\\node" .. opts("lux focus") .. " at " .. P(e.p(x + l, 0)) .. " {};"
    if on(m.labels, true) then node(out, opts("lux tick label", "right=2pt"), e.p(x + l, 0), text(m, "labels", 1, "$F$")) end
  end
  T.label(out, m, e.p(0, e.R))
end

T.calcs["abbe limit"] = function(m, nm)             -- kleinste aufloesbare Periode in nm
  return nm / (2 * num(m.n, 1) * sin(rad(num(m.angle, 60))))
end
T.calcs["zone radius"] = function(m, nm)            -- mm
  local f, k, l = length(m.f, "cm", 0.5), num(m.zone, 1), nm * 1e-9
  return sqrt(k * l * f + (k * l / 2) ^ 2) * 1e3
end
end
