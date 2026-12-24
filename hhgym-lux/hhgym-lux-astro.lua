-- hhgym-lux-astro.lua -- Bibliothek astro: Spektrograf und Sternbild am Fernrohr
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Eintraege T.cmd.<name> wie in hhgym-lux.lua, Kennwerte in e.values. Spektren kommen aus der
-- Bibliothek color (dort auch astro=... fuer Spektren aus hhgym-astro).
return function(T)
local K, C = T.K, T.C
local N = require("hhgym-base-num")
local cmd, set, num, on, list, warn = T.cmd, T.set, T.num, T.on, T.list, T.warn
local V, U = T.vec, T.out
local add, sub, unit, dir, perp, len, dot = V.add, V.sub, V.unit, V.dir, V.perp, V.len, V.dot
local path, opts, node, f4, P = U.path, U.opts, U.node, U.f4, U.P
local abs, sqrt, max, min, huge = math.abs, math.sqrt, math.max, math.min, math.huge
local rad, deg, sin, cos, tan, asin, atan = math.rad, math.deg, math.sin, math.cos, math.tan, math.asin, math.atan
local pi, floor, ceil, exp = math.pi, math.floor, math.ceil, math.exp
local trim, length = K.trim, T.length
local ARC = 180 * 3600 / pi                        -- Bogensekunden je Radiant

local function word(W, de, en) return W.lang == "de" and de or en end
local function text(m, key, i, default)
  local g = type(m[key]) == "string" and T.groups(m[key]) or {}
  return g[i] or default
end
local function start(W, m, args, kind, rest)
  local n
  if m.name and m.name ~= true then n = trim(K.stripbraces(m.name))
  else W.count = (W.count or 0) + 1; n = "lux-" .. kind .. "-" .. W.count end
  local e = { kind = kind, name = n, m = m, rest = rest, o = T.point(W, args[1], { 0, 0 }), values = {} }
  T.setpt(W, e, "", e.o)
  function e.p(x, y) return { e.o[1] + x, e.o[2] + (y or 0) } end
  e.nm = T.nm(m.wavelength, W.m.wavelength and W.nm or 550)
  return e
end
local function image(W, e, out, k, w, h, f, p, a, b)
  local PNG = require("hhgym-base-png")
  local byte, char = PNG.byte, string.char
  local rows = {}
  for j = 1, h do
    local t = {}
    for i = 1, w do local r, g, u = f(i, j); t[i] = char(byte(r), byte(g), byte(u)) end
    rows[j] = table.concat(t)
  end
  local fn = (W.flags.outfile or "lux.tex"):gsub("%.tex$", "") .. "-" .. k .. ".png"
  PNG.write(fn, w, h, rows)
  out[#out+1] = "\\luxFieldImage{" .. fn .. "}{" .. f4(p[1]) .. "}{" .. f4(p[2]) .. "}{" .. f4(a) .. "}{" .. f4(b) .. "}"
end

------------------------------------------------------------------------
-- Spektrograf: Fernrohr, Spalt, Kollimator, Gitter, Kamera, Detektor
------------------------------------------------------------------------
cmd.spectrograph = { opts = set("spectrum,lines,order,wavelengths,range,aperture,telescope,collimator,camera,detector,"
  .. "beam,labels,show,band height,resolution,slit") }
function cmd.spectrograph.build(W, m, args, rest)
  local e = start(W, m, args, "spectrograph", rest)
  e.g = 1e-3 / max(1, num(m.lines, 600))             -- Gitterkonstante in m
  e.k = max(1, floor(num(m.order, 1)))
  local ws = {}
  for _, x in ipairs(list(type(m.wavelengths) == "string" and m.wavelengths or "450,550,650")) do ws[#ws+1] = num(x, 550) end
  if #ws == 0 then ws = { 450, 550, 650 } end
  e.ws = ws
  function e.angle(l) local s = e.k * l * 1e-9 / e.g return abs(s) < 1 and deg(asin(s)) or nil end
  local lo, hi = 400, 700
  if m.range then local a, b = T.pair(m.range); if a then lo, hi = a, b end end
  e.lo, e.hi = lo, hi
  e.mid = e.angle((lo + hi) / 2)
  if not e.mid or not e.angle(hi) then warn(e.name .. ": Gitter zu fein fuer diese Ordnung"); e.k = 1; e.g = 2e-6; e.mid = e.angle((lo + hi) / 2) end
  -- echte Groessen: Strahldurchmesser, Kollimator, Kamera, Spalt
  local fk, fc = length(m.camera, "mm", 0.2), length(m.collimator, "mm", 0.2)
  local D = length(m.beam, "mm", 0.025)
  local s = length(m.slit, "um", 2.5e-5)
  local v = e.values
  v["resolving power"] = e.k * D / e.g
  setmetatable(v, { __index = function(_, key)
    local w, l = tostring(key):match("^(%a+) ([%d%.]+)$")
    l = tonumber(l)
    if not l then return nil end
    local a = e.angle(l)
    if not a then return nil end
    if w == "angle" then return a
    elseif w == "position" then return fk * tan(rad(a - e.mid)) * 1e3                -- mm auf dem Detektor
    elseif w == "dispersion" then return e.g * cos(rad(a)) / (e.k * fk) * 1e6        -- nm je mm
    elseif w == "width" then return e.g / e.k * s / fc * 1e9 end                     -- nm, durch den Spalt
  end })
  if m.spectrum then e.S = T.resolve(W, m.spectrum, true) end
  -- Zeichnung
  e.f1, e.f2, e.f3, e.h = 3.2, 1.8, 2.4, 0.9
  e.xs, e.xc = e.f1, e.f1 + e.f2
  e.xg = e.xc + 1.4
  T.setpt(W, e, "slit", e.p(e.xs)); T.setpt(W, e, "grating", e.p(e.xg))
  return e
end
function cmd.spectrograph.draw(W, e, out)
  local m = e.m
  local lab = on(m.labels, true)
  local h, hc = e.h, e.h * e.f2 / e.f1
  local white = "lux starlight"
  local function ray(t, st, tip) path(out, opts("lux ray", st), t); if tip then T.arrows(out, { t[1], t[2] }, opts("lux ray", st), true, tip) end end
  local function lens(k, f, H, p, w)
    local L = T.part(W, e, "lens", "name=" .. e.name .. "-" .. k .. ",f=" .. f4(f) .. ",height=" .. f4(H) .. (w and ",angle=" .. f4(w) or ""), { P(p) })
    cmd.lens.draw(W, L, out)
  end
  path(out, opts("lux axis"), { e.p(-1.5), e.p(e.xg) })
  for i = -1, 1 do
    ray({ e.p(-1.5, i * h), e.p(0, i * h), e.p(e.xs, 0), e.p(e.xc, -i * hc), e.p(e.xg, -i * hc) }, white, 0.5)
  end
  -- Kamera steht senkrecht zur mittleren Wellenlaenge; Winkel in der Zeichnung auf 24 Grad gebracht
  local w0 = -24
  local spread = 13 / max(1e-6, e.angle(e.hi) - e.angle(e.lo))
  local G = e.p(e.xg)
  local u = dir(w0)
  local n = perp(u)
  local L2 = add(G, u, 2.1)
  local Q = add(L2, u, e.f3)
  local function spot(l) return -tan(rad((e.angle(l) - e.mid) * spread)) * e.f3 end
  local need = 0
  local rays = {}
  for _, l in ipairs(e.ws) do
    local a = e.angle(l)
    if a then
      local d = dir(w0 - (a - e.mid) * spread)
      for i = -1, 1 do
        local q = e.p(e.xg, i * hc)
        local s = dot(sub(L2, q), u) / dot(d, u)
        local z = add(q, d, s)
        need = max(need, abs(dot(sub(z, L2), n)))
        rays[#rays+1] = { l, { q, z, add(Q, n, spot(l)) }, i == 0 }
      end
    end
  end
  for _, r in ipairs(rays) do ray(r[2], T.wlstyle(W, r[1]), r[3] and 0.5) end
  lens("T", e.f1, 2 * h + 0.5, e.p(0)); lens("K", e.f2, 2 * hc + 0.5, e.p(e.xc)); lens("C", e.f3, 2 * need + 0.4, L2, w0)
  for _, s in ipairs{ -1, 1 } do path(out, opts("lux aperture"), { e.p(e.xs, s * 0.06), e.p(e.xs, s * 0.7) }) end
  -- Gitter
  local H = hc + 0.25
  path(out, opts("lux glass"), { e.p(e.xg - 0.12, -H), e.p(e.xg, -H), e.p(e.xg, H), e.p(e.xg - 0.12, H) }, true)
  for i = 0, 12 do local y = -H + 2 * H * i / 12; path(out, opts("lux grating tick"), { e.p(e.xg, y), e.p(e.xg + 0.07, y) }) end
  local a, b = spot(e.lo), spot(e.hi)
  local top = max(abs(a), abs(b)) + 0.25
  path(out, opts("lux detector plate"), { add(Q, n, -top), add(Q, n, top), add(add(Q, n, top), u, 0.14), add(add(Q, n, -top), u, 0.14) }, true)
  if lab then
    local names = { word(W, "Fernrohr", "telescope"), word(W, "Spalt", "slit"), word(W, "Kollimator", "collimator"),
      word(W, "Gitter", "grating"), word(W, "Kamera", "camera"), word(W, "Detektor", "detector") }
    local at = { e.p(0, h + 0.3), e.p(e.xs, 0.75), e.p(e.xc, hc + 0.3), e.p(e.xg, H), add(L2, n, need + 0.25), add(Q, n, top) }
    for i, p in ipairs(at) do node(out, opts("lux tick label", i > 4 and "above right" or "above"), p, text(m, "labels", i, names[i])) end
  end
  if e.S then                                       -- Spektrum als Band
    local w, H2 = e.xg + 0.5, num(m["band height"], 0.7)
    local y = -h - 1.5
    local px = floor(num(m.resolution, 600))
    local t, mx = {}, 1e-30
    local dl = (e.hi - e.lo) / px
    for i = 1, px do
      local s = 0
      if e.S.f then for q = 1, 4 do s = s + e.S.f(e.lo + dl * (i - 1 + (q - 0.5) / 4)) / 4 end end
      t[i] = s; mx = max(mx, s)
    end
    for _, q in ipairs(e.S.lines or {}) do           -- einzelne Linien: zwei Bildpunkte breit
      local i = floor((q[1] - e.lo) / dl) + 1
      for j = i, i + 1 do if t[j] then t[j] = max(t[j], mx < 1e-20 and q[2] or q[2] * mx) end end
    end
    mx = 1e-30
    for i = 1, px do mx = max(mx, t[i]) end
    local bw = W.flags.bw
    image(W, e, out, 1, px, 1, function(i)
      local v = (t[i] / mx) ^ 0.8
      if bw then return v, v, v end
      local r, g, b2 = C.wl_rgb(e.lo + dl * (i - 0.5))
      return r * v, g * v, b2 * v
    end, e.p(0, y), w, H2)
    path(out, opts("lux picture frame"), { e.p(0, y), e.p(w, y), e.p(w, y + H2), e.p(0, y + H2) }, true)
    for l = ceil(e.lo / 50) * 50, e.hi, 50 do
      local x = (l - e.lo) / (e.hi - e.lo) * w
      path(out, opts("lux graph axis"), { e.p(x, y), e.p(x, y - 0.08) })
      node(out, opts("lux tick label", "below"), e.p(x, y - 0.08), "$" .. f4(l) .. "$")
    end
    node(out, opts("lux tick label", "right"), e.p(w + 0.1, y + H2 / 2), "$\\lambda\\,/\\,\\mathrm{nm}$")
  end
  T.label(out, m, e.p(e.xg / 2, h + 0.8))
end

------------------------------------------------------------------------
-- Sternbild am Fernrohr: Beugungsscheibchen, Doppelstern, Luftunruhe
------------------------------------------------------------------------
cmd.starimage = { opts = set("aperture,obstruction,separation,position angle,magnitude difference,seeing,field,size,"
  .. "exposure,show,labels,scale,resolution,wavelength,gray,curve height") }
function cmd.starimage.build(W, m, args, rest)
  local e = start(W, m, args, "starimage", rest)
  e.D, e.ob = length(m.aperture, "cm", 0.1), max(0, min(0.9, num(m.obstruction, 0)))
  local lam = e.nm * 1e-9
  e.lD = lam / e.D * ARC                             -- lambda / D in Bogensekunden
  e.sep, e.dm, e.see = num(m.separation, nil), num(m["magnitude difference"], 0), num(m.seeing, 0)
  local v = e.values
  v.rayleigh, v.dawes = 1.2196698912665 * e.lD, 11.6 / (e.D * 100)
  v.airy = 2 * v.rayleigh
  v["light gathering"] = (e.D / 0.007) ^ 2 * (1 - e.ob ^ 2)     -- gegen eine Pupille von 7 mm
  e.F = num(m.field, max(9 * e.lD, 3.2 * (e.sep or 0), 4 * e.see))
  e.R = num(m.size, 4) / 2
  local function airy(x) return x < 1e-6 and 1 or 2 * N.besselJ(1, x) / x end
  local o = e.ob
  local function psf(r)                              -- r in Bogensekunden, Mitte = 1
    local x = pi * r / e.lD
    return ((airy(x) - o * o * airy(o * x)) / (1 - o * o)) ^ 2
  end
  -- Tabelle: Besselfunktionen nur einmal je Abstand
  local M, top = 1500, e.F * 1.5 + (e.sep or 0)
  local tab = {}
  for i = 0, M do tab[i] = psf(i / M * top) end
  function e.psf(r)
    local s = min(M - 1e-6, r / top * M)
    local i = floor(s)
    return tab[i] + (tab[i + 1] - tab[i]) * (s - i)
  end
  local w = rad(num(m["position angle"], 90))         -- von Norden (oben) nach Osten (links)
  local s = (e.sep or 0) / 2
  e.stars = e.sep and { { sin(w) * s, -cos(w) * s, 1 }, { -sin(w) * s, cos(w) * s, 10 ^ (-0.4 * e.dm) } } or { { 0, 0, 1 } }
  return e
end
function cmd.starimage.draw(W, e, out)
  local m, R, F = e.m, e.R, e.F
  local n = 256
  local I, zero = {}, {}
  for j = 1, n do
    local y = (0.5 - (j - 0.5) / n) * F
    for i = 1, n do
      local x, s = ((i - 0.5) / n - 0.5) * F, 0
      for _, q in ipairs(e.stars) do s = s + q[3] * e.psf(sqrt((x - q[1]) ^ 2 + (y - q[2]) ^ 2)) end
      I[(j - 1) * n + i], zero[(j - 1) * n + i] = s, 0
    end
  end
  if e.see > 0 then                                  -- Luftunruhe: Gauss mit der Halbwertsbreite seeing
    local s = e.see / 2.3548 / F
    I = require("hhgym-base-fourier").filter(I, zero, n, function(u, v) return exp(-2 * pi * pi * s * s * (u * u + v * v)) end)
  end
  local top = 0
  for q = 1, n * n do top = max(top, I[q]) end
  local S = {}
  for _, k in ipairs(list(type(m.show) == "string" and m.show or "image")) do S[k] = true end
  local ex = num(m.exposure, 1)
  local r, g, b = C.wl_rgb(e.nm)
  if on(m.gray, true) or W.flags.bw then r, g, b = 1, 1, 1 end
  if S.image then
    image(W, e, out, 1, n, n, function(i, j)
      local v = min(1, (max(0, I[(j - 1) * n + i]) / top * ex) ^ 0.5)
      return r * v, g * v, b * v
    end, e.p(-R, -R), 2 * R, 2 * R)
    path(out, opts("lux picture frame"), { e.p(-R, -R), e.p(R, -R), e.p(R, R), e.p(-R, R) }, true)
  end
  local function tick(x) return "\\pgfmathprintnumber{" .. f4(x) .. "}" end
  if S.image and on(m.scale, true) then
    local a = F / 4
    local z = 10 ^ floor(math.log(a, 10))
    a = a / z
    a = (a >= 5 and 5 or a >= 2 and 2 or 1) * z
    local l = a / F * 2 * R
    path(out, opts("lux image scale"), { e.p(-R + 0.2, -R + 0.25), e.p(-R + 0.2 + l, -R + 0.25) })
    node(out, opts("lux image scale label", "above"), e.p(-R + 0.2 + l / 2, -R + 0.25), "$" .. tick(a) .. "''$")
  end
  if S.curve then                                   -- Schnitt durch beide Sterne
    local H = num(m["curve height"], 1.6)
    local y0 = S.image and -R - H - 0.5 or 0
    local w = rad(num(m["position angle"], 90))
    local t = {}
    for i = 0, 300 do
      local s = (i / 300 - 0.5) * F
      local x, y = -sin(w) * s, cos(w) * s
      if abs(sin(w)) > 0.5 then x, y = -x, -y end      -- von links nach rechts
      local a, c = (x / F + 0.5) * n + 0.5, (0.5 - y / F) * n + 0.5
      local ia, ic = max(1, min(n - 1, floor(a))), max(1, min(n - 1, floor(c)))
      local fa, fc = max(0, min(1, a - ia)), max(0, min(1, c - ic))
      local q = (ic - 1) * n + ia
      local v = (I[q] * (1 - fa) + I[q+1] * fa) * (1 - fc) + (I[q+n] * (1 - fa) + I[q+n+1] * fa) * fc
      t[#t+1] = e.p(s / F * 2 * R, y0 + H * v / top)
    end
    path(out, opts("lux graph axis"), { e.p(-R, y0), e.p(R, y0) })
    path(out, opts("lux intensity", W.flags.bw and "draw=black" or T.wlstyle(W, e.nm), e.rest), t)
    if on(m.labels, true) then
      local z = 10 ^ floor(math.log(F / 4, 10))
      local a = F / 4 / z
      a = (a >= 5 and 5 or a >= 2 and 2 or 1) * z
      for i = -floor(F / 2 / a + 1e-9), floor(F / 2 / a + 1e-9) do
        local x = i * a / F * 2 * R
        path(out, opts("lux graph axis"), { e.p(x, y0), e.p(x, y0 - 0.08) })
        node(out, opts("lux tick label", "below"), e.p(x, y0 - 0.08), "$" .. tick(i * a) .. "''$")
      end
    end
  end
  T.label(out, m, e.p(0, S.image and R or num(m["curve height"], 1.6)))
end

T.calcs["angular resolution"] = function(m, nm)      -- Bogensekunden
  return 1.2196698912665 * nm * 1e-9 / length(m.aperture, "cm", 0.1) * ARC
end
end
