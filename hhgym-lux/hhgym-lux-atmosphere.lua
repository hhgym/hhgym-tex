-- hhgym-lux-atmosphere.lua -- Bibliothek atmosphere: Halos, Glorie, Abendrot, Himmelslicht
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Eintraege T.cmd.<name> wie in hhgym-lux.lua, Kennwerte in e.values. Rechnung in hhgym-base-atmosphere.
return function(T)
local K, C = T.K, T.C
local AT = require("hhgym-base-atmosphere")
local cmd, set, num, on, list, warn = T.cmd, T.set, T.num, T.on, T.list, T.warn
local V, U = T.vec, T.out
local add, sub, unit, dir, len, dot = V.add, V.sub, V.unit, V.dir, V.len, V.dot
local path, opts, node, f4, P = U.path, U.opts, U.node, U.f4, U.P
local abs, sqrt, max, min, huge = math.abs, math.sqrt, math.max, math.min, math.huge
local rad, deg, sin, cos, tan, asin, acos, atan = math.rad, math.deg, math.sin, math.cos, math.tan, math.asin, math.acos, math.atan
local pi, floor, ceil, exp = math.pi, math.floor, math.ceil, math.exp
local trim, length = K.trim, T.length

local function word(W, de, en) return W.lang == "de" and de or en end
local function text(m, key, i, default)
  local g = type(m[key]) == "string" and T.groups(m[key]) or {}
  return g[i] or default
end
local function str(v, d) if v == nil or v == true then return d end return trim(K.stripbraces(tostring(v))) end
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
local function colored(W, nm) return W.flags.bw and "draw=black" or T.wlstyle(W, nm) end
local function circle(out, st, c, r) out[#out+1] = "\\path" .. st .. " " .. P(c) .. " circle[radius=" .. f4(r) .. "];" end
-- Bild w x h Punkte mit der Farbe f(i, j), Ecke unten links p, Groesse a x b cm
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
-- Eiskristall: Strahl durch den Hauptschnitt
------------------------------------------------------------------------
cmd.icecrystal = { opts = set("type,size,incidence,rotation,entry,wavelength,white,n,labels,lead,length,normals") }
function cmd.icecrystal.build(W, m, args, rest)
  local e = start(W, m, args, "icecrystal", rest)
  e.ty = str(m.type, "hexagon")
  if e.ty ~= "hexagon" and e.ty ~= "plate" then warn("\\luxIceCrystal: type=" .. e.ty .. " unbekannt"); e.ty = "hexagon" end
  local s = num(m.size, 1.5)
  local t = {}
  if e.ty == "hexagon" then for i = 0, 5 do t[i+1] = { s * cos(rad(60 * i + 90)), s * sin(rad(60 * i + 90)) } end
  else t = { { s, 0.35 * s }, { -s, 0.35 * s }, { -s, -0.35 * s }, { s, -0.35 * s } } end   -- Plaettchen von der Seite
  e.corners, e.size = t, s
  local A = e.ty == "hexagon" and 60 or 90
  e.A = A
  function e.n(l) return m.n and num(m.n, 1.31) or AT.nice(l) end
  local n = e.n(e.nm)
  local Dmin = AT.mindev(A, n)
  e.i = num(m.incidence, (A + Dmin) / 2)
  e.values["minimum deviation"], e.values.n = Dmin, n
  e.rot = num(m.rotation, 0)
  -- Eintritt durch die Flaeche oben links (Sechseck) oder oben (Plaettchen)
  local a, b = t[1], t[2]
  local q = num(m.entry, e.ty == "hexagon" and 0.5 or 0.25)
  e.q = add(a, sub(b, a), q)
  local nv = unit(V.perp(sub(b, a)))                -- nach innen
  if dot(nv, e.q) > 0 then nv = { -nv[1], -nv[2] } end
  local w0 = deg(atan(nv[2], nv[1])) + e.i
  e.d = dir(w0)
  -- Drehung: der einfallende Strahl laeuft bei rotation=0 waagrecht (Sechseck) bzw. wie berechnet
  e.turn = (e.ty == "hexagon" and -w0 or 0) + e.rot
  function e.trace(l)
    local nn = e.n(l)
    local pts, p, d = { e.q }, e.q, T.O.refract(e.d, { -nv[1], -nv[2] }, 1, nn)
    for _ = 1, 6 do
      local best, face
      for i = 1, #t do
        local a1, b1 = t[i], t[i % #t + 1]
        local u = sub(b1, a1)
        local den = d[1] * u[2] - d[2] * u[1]
        if abs(den) > 1e-12 then
          local w = sub(a1, p)
          local s1, s2 = (w[1] * u[2] - w[2] * u[1]) / den, (w[1] * d[2] - w[2] * d[1]) / den
          if s1 > 1e-7 and s2 >= -1e-9 and s2 <= 1 + 1e-9 and (not best or s1 < best) then best, face = s1, u end
        end
      end
      if not best then break end
      p = add(p, d, best); pts[#pts+1] = p
      local k = unit(V.perp(face))
      if dot(k, d) < 0 then k = { -k[1], -k[2] } end
      local o = T.O.refract(d, { -k[1], -k[2] }, nn, 1)
      if o then return pts, o, k end
      d = T.O.reflect(d, k)
    end
    return pts
  end
  local pts, o = e.trace(e.nm)
  if o then e.values.deviation = deg(acos(max(-1, min(1, dot(o, e.d))))) end
  function e.g(q0)                                   -- Zeichnung
    local c, s0 = cos(rad(e.turn)), sin(rad(e.turn))
    return e.p(q0[1] * c - q0[2] * s0, q0[1] * s0 + q0[2] * c)
  end
  return e
end
function cmd.icecrystal.draw(W, e, out)
  local m = e.m
  local t = {}
  for i, c in ipairs(e.corners) do t[i] = e.g(c) end
  path(out, opts("lux ice", e.rest), t, true)
  local lead, l = num(m.lead, 1.8), num(m.length, 2.5)
  local white = on(m.white, false) or on(W.m.white, false)
  local a = { e.g(add(e.q, e.d, -lead)), e.g(e.q) }
  local base = white and "lux white ray" or colored(W, e.nm)
  path(out, opts("lux ray", base), a); T.arrows(out, a, opts("lux ray", base), true)
  local pts, o, k = e.trace(e.nm)
  if white then
    for i = 0, 8 do
      local nm = 420 + 30 * i
      local q, u = e.trace(nm)
      local r = {}
      for j, x in ipairs(q) do r[j] = e.g(x) end
      if u then r[#r+1] = e.g(add(q[#q], u, l)) end
      path(out, opts("lux ray", T.wlstyle(W, nm)), r)
    end
  else
    local r = {}
    for j, x in ipairs(pts) do r[j] = e.g(x) end
    path(out, opts("lux ray", base), r)
    if o then
      local q = { r[#r], e.g(add(pts[#pts], o, l)) }
      path(out, opts("lux ray", base), q); T.arrows(out, q, opts("lux ray", base), true)
    end
  end
  if o then
    local z = pts[#pts]
    if on(m.normals, false) then
      path(out, opts("lux normal"), { e.g(add(z, k, -0.7)), e.g(add(z, k, 0.9)) })
      local nv = unit(V.perp(sub(e.corners[1], e.corners[2])))
      path(out, opts("lux normal"), { e.g(add(e.q, nv, -0.9)), e.g(add(e.q, nv, 0.9)) })
    end
    if on(m.labels, true) then                       -- Ablenkung am Austritt
      local w = deg(atan(e.d[2], e.d[1])) + e.turn
      local D = deg(atan(o[2], o[1])) + e.turn - w
      D = (D + 180) % 360 - 180
      local c = e.g(z)
      path(out, opts("lux normal"), { c, add(c, dir(w), 0.8 * l) })
      path(out, opts("lux angle"), T.arcpts(c, 0.55 * l, w, w + D, 20))
      node(out, opts("lux label"), add(c, dir(w + D / 2), 0.72 * l),
        text(m, "labels", 1, "$\\pgfmathprintnumber[fixed,precision=1]{" .. f4(e.values.deviation) .. "}^\\circ$"))
    end
  end
  T.label(out, m, e.p(0, e.size))
end

------------------------------------------------------------------------
-- Halos am Himmel: Ansicht mit der Sonne in der Mitte
------------------------------------------------------------------------
cmd.halo = { opts = set("sun,show,field,size,labels,wavelengths,sky,horizon,down,grid,sun size") }
local halonames = {
  ["22"] = { "22°-Halo", "22° halo" }, ["46"] = { "46°-Halo", "46° halo" }, parhelia = { "Nebensonne", "sundog" },
  ["parhelic circle"] = { "Horizontalkreis", "parhelic circle" }, zenith = { "Zirkumzenitalbogen", "circumzenithal arc" },
  horizon = { "Zirkumhorizontalbogen", "circumhorizontal arc" }, tangent = { "oberer Berührungsbogen", "upper tangent arc" },
  circumscribed = { "umschriebener Halo", "circumscribed halo" }, pillar = { "Lichtsäule", "sun pillar" } }
function cmd.halo.build(W, m, args, rest)
  local e = start(W, m, args, "halo", rest)
  e.h = num(m.sun, 22)
  e.F, e.R = num(m.field, 52), num(m.size, 8) / 2
  e.k = e.R / e.F                                   -- cm je Grad, Abstand zur Sonne laengentreu
  local h = rad(e.h)
  local s = AT.dir(0, e.h)
  local up = { -sin(h), 0, cos(h) }
  function e.q(v)                                   -- Richtung -> Zeichnung, Winkelabstand
    local c = max(-1, min(1, v[1] * s[1] + v[2] * s[2] + v[3] * s[3]))
    local x, y = v[2], v[1] * up[1] + v[2] * up[2] + v[3] * up[3]
    local l = sqrt(x * x + y * y)
    local w = deg(acos(c))
    if l < 1e-9 then return e.p(0, 0), w end
    return e.p(x / l * w * e.k, y / l * w * e.k), w
  end
  local n = AT.nice(590)
  local v = e.values
  v["22"], v["46"], v.parhelia = AT.mindev(60, n), AT.mindev(90, n), AT.parhelion(e.h, n)
  if v.parhelia then v["parhelia distance"] = 2 * deg(asin(cos(h) * sin(rad(v.parhelia / 2)))) end
  v.zenith = AT.zenitharc(e.h, n)
  v.horizon = AT.horizonarc(e.h, n)
  T.setpt(W, e, "sun", e.o)
  if v.parhelia then
    T.setpt(W, e, "left", (e.q(AT.dir(-v.parhelia, e.h)))); T.setpt(W, e, "right", (e.q(AT.dir(v.parhelia, e.h))))
  end
  if v.zenith then T.setpt(W, e, "zenith", (e.q(AT.dir(0, v.zenith)))) end
  return e
end
local function pale(l)                               -- Spektralfarbe, mit Weiss gemischt
  local r, g, b = C.wl_rgb(l)
  return C.rgbspec(0.65 * r + 0.35, 0.65 * g + 0.35, 0.65 * b + 0.35)
end
function cmd.halo.draw(W, e, out)
  local m, R, h = e.m, e.R, e.h
  local down = m.down and num(m.down, 30) or min(e.F, h + 7)
  down = min(down, e.F)
  local lo, hi = -down * e.k, R
  local bw = W.flags.bw
  local S = {}
  for _, x in ipairs(list(type(m.show) == "string" and m.show or "22,parhelia,parhelic circle,tangent,zenith")) do
    x = trim((x:gsub("°", "")))
    if halonames[x] and x ~= "circumscribed" then S[x] = true else warn("\\luxHalo: show=" .. x .. " unbekannt") end
  end
  local lab = on(m.labels, true)
  out[#out+1] = "\\begin{scope}\\clip " .. P(e.p(-R, lo)) .. " rectangle " .. P(e.p(R, hi)) .. ";"
  if on(m.sky, true) then
    out[#out+1] = "\\shade" .. opts("lux halo sky") .. " " .. P(e.p(-R, lo)) .. " rectangle " .. P(e.p(R, hi)) .. ";"
    out[#out+1] = "\\shade" .. opts("lux halo glare") .. " " .. P(e.o) .. " circle[radius=" .. f4(0.45 * R) .. "];"
  end
  -- Farben: Rot liegt der Sonne am naechsten
  local waves = {}
  for _, x in ipairs(list(type(m.wavelengths) == "string" and m.wavelengths or "650,590,540,460")) do waves[#waves+1] = num(x, 590) end
  local function line(pts, st)                      -- Luecken bei false, nur ueber dem Horizont
    local t = {}
    local function flush() if #t > 1 then path(out, st, t) end t = {} end
    for _, v in ipairs(pts) do
      if v and v[3] > 0 then
        local p, w = e.q(v)
        if w < 1.5 * e.F then t[#t+1] = p else flush() end
      else flush() end
    end
    flush()
  end
  local function bands(f, extra)
    for i, l in ipairs(waves) do
      local st = opts("lux halo line", bw and "draw=black!" .. (25 + 15 * i) or "draw=" .. pale(l), extra, e.rest)
      f(AT.nice(l), st, l)
    end
  end
  local function ring(A)
    bands(function(n, st)
      local D = AT.mindev(A, n)
      local s0 = AT.dir(0, h)
      local u, r = { -sin(rad(h)), 0, cos(rad(h)) }, { 0, 1, 0 }
      local t = {}
      for i = 0, 180 do
        local w = rad(2 * i)
        local a, b = cos(rad(D)), sin(rad(D))
        t[#t+1] = { a * s0[1] + b * (cos(w) * u[1] + sin(w) * r[1]), a * s0[2] + b * (cos(w) * u[2] + sin(w) * r[2]),
          a * s0[3] + b * (cos(w) * u[3] + sin(w) * r[3]) }
      end
      line(t, st)
    end)
  end
  if S["parhelic circle"] then
    local t = {}
    for i = -180, 180 do t[#t+1] = AT.dir(i, h) end
    line(t, opts("lux halo line", "lux halo white", e.rest))
  end
  if S.pillar then
    local s = e.k * 9
    out[#out+1] = "\\path" .. opts("lux halo pillar") .. " " .. P(e.p(-0.07, 0)) .. " -- " .. P(e.p(0, s)) .. " -- " .. P(e.p(0.07, 0))
      .. " -- " .. P(e.p(0, -min(s, h * e.k))) .. " -- cycle;"
  end
  if S["22"] then ring(60) end
  if S["46"] then ring(90) end
  if S.tangent then
    bands(function(n, st)
      local up, dn = AT.tangentarc(h, n)
      -- unterer Bogen nur, wenn er ueber dem Horizont liegt; line() prueft das
      line(up, st); line(dn, st)
    end, "lux halo tangent")
  end
  if S.zenith then
    bands(function(n, st)
      local a, w = AT.zenitharc(h, n)
      if not a then return end
      local t = {}
      for i = -40, 40 do t[#t+1] = AT.dir(w * i / 40, a) end
      line(t, st)
    end, "lux halo zenith")
  end
  if S.horizon then
    bands(function(n, st)
      local a, w = AT.horizonarc(h, n)
      if not a then return end
      local t = {}
      for i = -40, 40 do t[#t+1] = AT.dir(w * i / 40, a) end
      line(t, st)
    end, "lux halo zenith")
  end
  if S.parhelia then
    for _, s in ipairs{ -1, 1 } do
      bands(function(n, _, l)
        local a = AT.parhelion(h, n)
        if a then
          local p = e.q(AT.dir(s * a, h))
          circle(out, opts("lux parhelion", "fill=" .. (bw and "black!60" or pale(l))), p, 0.17)
        end
      end)
      local a = AT.parhelion(h, AT.nice(460))
      if a then                                     -- weisser Schweif, von der Sonne weg
        local t = {}
        for i = 0, 6 do t[#t+1] = AT.dir(s * (a + i), h) end
        line(t, opts("lux halo line", "lux parhelion tail"))
      end
    end
  end
  circle(out, opts("lux sun disc"), e.o, num(m["sun size"], 0.22))
  -- Boden
  if on(m.horizon, true) and h < e.F then
    local t = {}
    for i = -110, 110, 2 do local p, w = e.q(AT.dir(i, 0)); if w < 100 then t[#t+1] = p end end
    local a, b = t[1], t[#t]
    t[#t+1] = { b[1] + 2 * R, b[2] }; t[#t+1] = e.p(3 * R, lo - 2 * R); t[#t+1] = e.p(-3 * R, lo - 2 * R); t[#t+1] = { a[1] - 2 * R, a[2] }
    path(out, opts("lux halo ground"), t, true)
  end
  if lab then
    local n = AT.nice(590)
    local function name(k, p, anc)
      if p[1] < e.o[1] - R or p[1] > e.o[1] + R or p[2] < e.o[2] + lo or p[2] > e.o[2] + hi then return end
      node(out, opts("lux halo label", anc), p, halonames[k][W.lang == "de" and 1 or 2]:gsub("°", "$^\\circ$"))
    end
    local v = e.values
    local function at(D, w) return e.p(D * e.k * sin(rad(w)), D * e.k * cos(rad(w))) end
    if S["22"] then name("22", at(v["22"], h > 40 and 115 or 48), h > 40 and "below right" or "above right") end
    if S["46"] then name("46", at(v["46"], 40), "below left") end
    if S.parhelia and v.parhelia then name("parhelia", add(e.q(AT.dir(-v.parhelia, h)), { 0, -0.12 }), "below left") end
    if S["parhelic circle"] then name("parhelic circle", (e.q(AT.dir(h > 45 and 180 or v.parhelia and v.parhelia + 19 or 38, h))), h > 45 and "above" or "below") end
    if S.zenith and v.zenith then name("zenith", (e.q(AT.dir(0, v.zenith))), "below=2pt") end
    if S.horizon and v.horizon then name("horizon", (e.q(AT.dir(0, v.horizon))), "above=3pt") end
    if S.tangent and v["22"] then name(h > 29 and "circumscribed" or "tangent", e.p(0, v["22"] * e.k), "above=5pt") end
    if S.pillar then name("pillar", e.p(0.1, 6 * e.k), "right") end
  end
  out[#out+1] = "\\end{scope}"
  path(out, opts("lux picture frame"), { e.p(-R, lo), e.p(R, lo), e.p(R, hi), e.p(-R, hi) }, true)
  T.label(out, m, e.p(0, hi))
end

------------------------------------------------------------------------
-- Troepfchen: Glorie, Korona, Nebelbogen aus der Mie-Streuung
------------------------------------------------------------------------
cmd.glory = { opts = set("type,r,spread,field,size,exposure,labels,scale,resolution,sun size,gray,background") }
local lams = { 420, 440, 460, 480, 500, 520, 540, 560, 580, 600, 620, 640, 660, 680 }
function cmd.glory.build(W, m, args, rest)
  local e = start(W, m, args, "glory", rest)
  e.ty = str(m.type, "glory")
  local d = ({ glory = { 5, 8 }, corona = { 6, 8 }, fogbow = { 48, 20 } })[e.ty]
  if not d then warn("\\luxGlory: type=" .. e.ty .. " unbekannt"); e.ty = "glory"; d = { 5, 8 } end
  e.F, e.r = num(m.field, d[1]), length(m.r, "um", (e.ty == "glory" and 10 or 8) * 1e-6)
  if e.r > 4e-5 then warn(e.name .. ": r hoechstens 40um"); e.r = 4e-5 end
  e.R = num(m.size, 5) / 2
  T.setpt(W, e, "center", e.o)
  -- Farbprofil ueber dem Winkelabstand von der Mitte
  local N = 90
  local back = e.ty ~= "corona"
  local I = {}
  for j = 1, #lams do I[j] = {} for i = 0, N do I[j][i] = 0 end end
  local sp, q = num(m.spread, 8) / 100, 21
  for s = 1, q do
    local u = (s - (q + 1) / 2) / ((q - 1) / 2) * 2     -- -2 .. 2 Standardabweichungen
    local w, r = exp(-u * u / 2), e.r * (1 + u * sp)
    for j, l in ipairs(lams) do
      local x = 2 * pi * r / (l * 1e-9)
      local f = AT.mie(x, AT.nwater(l))
      for i = 0, N do
        local a = rad(i / N * e.F)
        local s1, s2 = f(back and -cos(a) or cos(a))
        I[j][i] = I[j][i] + w * (s1 + s2) / (x * x)
      end
    end
  end
  local z = 0.27 / (e.F / N)                          -- Sonnenscheibe verschmiert die Ringe
  local prof, white = {}, {}
  for i = 0, N do
    local X, Y, Z, X0, Y0, Z0 = 0, 0, 0, 0, 0, 0
    for j, l in ipairs(lams) do
      local v, g = 0, 0
      for k = -ceil(z), ceil(z) do
        local w = sqrt(max(0, 1 - (k / (z + 0.5)) ^ 2))
        v, g = v + w * I[j][min(N, abs(i + k))], g + w
      end
      v = v / g
      local a, b, c = C.cmf(l)
      local L = C.planck(l * 1e-9, 5772)
      X, Y, Z = X + a * v * L, Y + b * v * L, Z + c * v * L
      X0, Y0, Z0 = X0 + a * L, Y0 + b * L, Z0 + c * L
    end
    prof[i] = { C.xyz_to_rgb(X, Y, Z) }
    white = { C.xyz_to_rgb(X0, Y0, Z0) }
  end
  for i = 0, N do for c = 1, 3 do prof[i][c] = max(0, prof[i][c] / white[c]) end end
  e.prof, e.N = prof, N
  -- erster roter Ring: Maximum von Rot nach dem ersten Minimum
  local g = function(i) return prof[i][1] end
  local i = 1
  while i < N and g(i) <= g(i - 1) do i = i + 1 end
  while i < N and g(i + 1) >= g(i) do i = i + 1 end
  if i < N then e.values["red ring"] = i / N * e.F end
  return e
end
function cmd.glory.draw(W, e, out)
  local m, R, N = e.m, e.R, e.N
  local ex = num(m.exposure, 1)
  local gray = on(m.gray, false) or W.flags.bw
  -- Helligkeit relativ zum hellsten Ring (Mitte der Korona blendet)
  local from = e.ty == "corona" and floor(0.22 * N) or e.ty == "fogbow" and floor(0.6 * N) or 0
  local top = 1e-9
  for i = from, N do top = max(top, e.prof[i][1], e.prof[i][2], e.prof[i][3]) end
  local bg = num(m.background, e.ty == "corona" and 0.02 or 0.12)
  local n = floor(num(m.resolution, 260))
  out[#out+1] = "\\begin{scope}\\clip " .. P(e.o) .. " circle[radius=" .. f4(R) .. "];"
  image(W, e, out, 1, n, n, function(i, j)
    local x, y = 2 * (i - 0.5) / n - 1, 2 * (j - 0.5) / n - 1
    local s = min(1, sqrt(x * x + y * y)) * N
    local a = min(N - 1, floor(s))
    local A, B = e.prof[a], e.prof[a + 1]
    local t = {}
    for c = 1, 3 do
      local v = (A[c] + (B[c] - A[c]) * (s - a)) / top * ex
      t[c] = bg + (1 - bg) * (1 - exp(-1.6 * v)) / (1 - exp(-1.6))
    end
    if gray then local v = 0.25 * t[1] + 0.6 * t[2] + 0.15 * t[3]; return C.gamma(v), C.gamma(v), C.gamma(v) end
    return C.gamma(min(1, t[1])), C.gamma(min(1, t[2])), C.gamma(min(1, t[3]))
  end, e.p(-R, -R), 2 * R, 2 * R)
  if e.ty == "corona" then circle(out, opts("lux sun disc"), e.o, max(0.05, 0.27 / e.F * R)) end
  out[#out+1] = "\\end{scope}"
  circle(out, opts("lux ring border"), e.o, R)
  if on(m.scale, true) then                         -- Winkelskala unter dem Bild
    local st = ({ [true] = 1, [false] = 10 })[e.F <= 12]
    if e.F <= 3 then st = 0.5 end
    path(out, opts("lux graph axis"), { e.p(0, -R - 0.15), e.p(R, -R - 0.15) })
    for i = 0, floor(e.F / st + 1e-9) do
      local x = i * st / e.F * R
      path(out, opts("lux graph axis"), { e.p(x, -R - 0.15), e.p(x, -R - 0.23) })
      node(out, opts("lux tick label", "below"), e.p(x, -R - 0.23), "$\\pgfmathprintnumber{" .. f4(i * st) .. "}^\\circ$")
    end
  end
  T.label(out, m, e.p(0, R))
end

------------------------------------------------------------------------
-- Streudiagramm: Rayleigh, Mie
------------------------------------------------------------------------
cmd.scattering = { opts = set("type,r,x,n,wavelength,size,show,log,labels,grid,decades") }
function cmd.scattering.build(W, m, args, rest)
  local e = start(W, m, args, "scattering", rest)
  e.ty = str(m.type, "rayleigh")
  if e.ty ~= "rayleigh" and e.ty ~= "mie" then warn("\\luxScattering: type=" .. e.ty .. " unbekannt"); e.ty = "rayleigh" end
  e.R = num(m.size, 5) / 2
  if e.ty == "mie" then
    local x = num(m.x, 2 * pi * length(m.r, "um", 3e-7) / (e.nm * 1e-9))
    if x > 500 then warn(e.name .. ": Teilchen zu gross"); x = 500 end
    local f, Q = AT.mie(x, num(m.n, AT.nwater(e.nm)))
    e.f = function(w) return f(cos(w)) end
    e.values.x, e.values.efficiency = x, Q
  else e.f = function(w) return 1, cos(w) ^ 2 end end
  local a, b = 0, 0                                 -- vorwaerts : rueckwaerts
  for i = 0, 180 do local s1, s2 = e.f(rad(i)); local v = (s1 + s2) * sin(rad(i)); if i < 90 then a = a + v elseif i > 90 then b = b + v end end
  e.values["forward ratio"] = a / b
  return e
end
function cmd.scattering.draw(W, e, out)
  local m, R = e.m, e.R
  local lg = on(m.log, e.ty == "mie")
  local dec = num(m.decades, 4)
  local top = 0
  for i = 0, 360 do local a, b = e.f(rad(i / 2)); top = max(top, a, b) end
  local function r(v)
    v = v / top
    if lg then return R * max(0, 1 + math.log(max(1e-30, v), 10) / dec) end
    return R * v
  end
  if on(m.grid, true) then
    local n = lg and floor(dec) or 2
    for i = 1, n do circle(out, opts("lux scattering grid"), e.o, R * i / n) end
    for w = 0, 150, 30 do path(out, opts("lux scattering grid"), { add(e.o, dir(w), R), add(e.o, dir(w), -R) }) end
    if on(m.labels, true) then
      for w = 0, 330, 30 do
        if w ~= 180 then
          node(out, opts("lux tick label"), add(e.o, dir(w), R + 0.32), "$" .. (w > 180 and 360 - w or w) .. "^\\circ$") end
      end
    end
  end
  local S = {}
  local curves = { total = function(a, b) return (a + b) / 2 end, perpendicular = function(a) return a end, parallel = function(_, b) return b end }
  for _, k in ipairs(list(type(m.show) == "string" and m.show or "total")) do
    if curves[k] then
      local t = {}
      local n = 720
      for i = 0, n - 1 do
        local w = 2 * pi * i / n
        t[#t+1] = add(e.o, dir(deg(w)), r(curves[k](e.f(w <= pi and w or 2 * pi - w))))
      end
      path(out, opts("lux scattering curve", "lux scattering " .. k, k == "total" and colored(W, e.nm) or nil, e.rest), t, true)
    else warn("\\luxScattering: show=" .. k .. " unbekannt") end
  end
  local a = { e.p(-R - 1.2), e.p(-0.08) }
  path(out, opts("lux ray", colored(W, e.nm)), a); T.arrows(out, a, opts("lux ray", colored(W, e.nm)), true, 0.35)
  circle(out, opts("lux scatterer"), e.o, 0.07)
  T.label(out, m, e.p(0, R + 0.3))
end

------------------------------------------------------------------------
-- Sonnenlicht durch die Atmosphaere
------------------------------------------------------------------------
local function suncolor(h, haze)                    -- Farbe und Anteil des Lichts (Sonne im All = Weiss)
  local M = AT.airmass(h)
  local f = function(l) return C.planck(l * 1e-9, 5772) * exp(-(AT.tau(l) + haze * (l / 550) ^ -1.3) * M) end
  local g = function(l) return C.planck(l * 1e-9, 5772) end
  local r1, g1, b1 = C.xyz_to_rgb(C.spectrum_xyz(f))
  local r0, g0, b0 = C.xyz_to_rgb(C.spectrum_xyz(g))
  local _, Y = C.spectrum_xyz(f)
  local _, Y0 = C.spectrum_xyz(g)
  r1, g1, b1 = max(0, r1 / r0), max(0, g1 / g0), max(0, b1 / b0)
  local t = max(r1, g1, b1)
  return { C.gamma(r1 / t), C.gamma(g1 / t), C.gamma(b1 / t) }, Y / Y0
end
cmd.sunset = { opts = set("angles,haze,size,height,labels,show,wavelengths,width") }
function cmd.sunset.build(W, m, args, rest)
  local e = start(W, m, args, "sunset", rest)
  e.w = {}
  for _, x in ipairs(list(type(m.angles) == "string" and m.angles or "90,30,10,0")) do e.w[#e.w+1] = max(0, min(90, num(x, 0))) end
  e.haze = num(m.haze, 0.1)
  setmetatable(e.values, { __index = function(_, k)
    local key, h, l = tostring(k):match("^(%a[%a ]-) ([%d%.]+)%s*([%d%.]*)$")
    h = tonumber(h)
    if key == "airmass" then return AT.airmass(h)
    elseif key == "light" then return 100 * select(2, suncolor(h, e.haze))
    elseif key == "transmission" then
      l = tonumber(l) or 550
      return 100 * exp(-(AT.tau(l) + e.haze * (l / 550) ^ -1.3) * AT.airmass(h))
    end
  end })
  return e
end
function cmd.sunset.draw(W, e, out)
  local m = e.m
  local S = {}
  for _, k in ipairs(list(type(m.show) == "string" and m.show or "sketch,colors")) do S[k] = true end
  local lab = on(m.labels, true)
  local w = num(m.width, 9)
  local y0 = 0
  if S.sketch then
    -- Erde und Lufthuelle als Kreisboegen (Lufthuelle stark ueberhoeht)
    local H = num(m.height, 1.1)
    local Re = num(m.size, 9)
    local c = e.p(0, -Re)
    local half = min(80, deg(asin(min(1, w / 2 / Re))))
    local function arc(r) return T.arcpts(c, r, 90 + half, 90 - half, 60) end
    local A, B = arc(Re + H), arc(Re)
    local G = arc(Re - 0.45)
    local t = {}
    for i = 1, #A do t[i] = A[i] end
    for i = #B, 1, -1 do t[#t+1] = B[i] end
    path(out, opts("lux air layer"), t, true)
    t = {}
    for i = 1, #B do t[i] = B[i] end
    for i = #G, 1, -1 do t[#t+1] = G[i] end
    path(out, opts("lux ground layer"), t, true)
    path(out, opts("lux ground line"), B)
    for _, h in ipairs(e.w) do
      local d = dir(h)
      local b = d[2] * Re
      local s = -b + sqrt(b * b + 2 * Re * H + H * H)     -- Weg in der Lufthuelle
      local q = add(e.o, d, s)
      local col = suncolor(h, e.haze)
      local L = 1.3
      local a = { add(q, d, L), q }
      path(out, opts("lux ray", "lux sunlight"), a); T.arrows(out, a, opts("lux ray", "lux sunlight"), true)
      path(out, opts("lux air path"), { q, e.o })
      circle(out, opts("lux sun disc", "fill=" .. (W.flags.bw and "white" or C.rgbspec(col[1], col[2], col[3])), "draw=black!60"), add(q, d, L + 0.22), 0.22)
      if lab then node(out, opts("lux tick label", "lux air label"), add(add(q, d, L + 0.72), { 0, 0 }), "$" .. f4(h) .. "^\\circ$") end
    end
    circle(out, opts("lux scatterer"), e.o, 0.07)
    y0 = -Re * (1 - cos(rad(half))) - 1.2
  end
  if S.colors then
    local n = #e.w
    local bw = (w - 0.2 * (n - 1)) / n
    for i, h in ipairs(e.w) do
      local x = -w / 2 + (i - 1) * (bw + 0.2)
      local col, part = suncolor(h, e.haze)
      path(out, opts("lux color patch", "fill=" .. C.rgbspec(col[1], col[2], col[3])),
        { e.p(x, y0 - 0.8), e.p(x + bw, y0 - 0.8), e.p(x + bw, y0), e.p(x, y0) }, true)
      if lab then
        node(out, opts("lux tick label", "above"), e.p(x + bw / 2, y0), "$" .. f4(h) .. "^\\circ$")
        node(out, opts("lux tick label", "below", "align=center"), e.p(x + bw / 2, y0 - 0.8),
          word(W, "Luftmasse", "air mass") .. " \\pgfmathprintnumber[fixed,precision=1]{" .. f4(AT.airmass(h)) .. "}\\\\"
          .. word(W, "Licht", "light") .. " \\pgfmathprintnumber[fixed,precision=1]{" .. f4(100 * part) .. "}\\,\\%")
      end
    end
  end
  T.label(out, m, e.p(0, 2.8))
end

------------------------------------------------------------------------
-- Polarisation des Himmelslichts: ganzer Himmel, Zenit in der Mitte
------------------------------------------------------------------------
cmd.skypolarization = { opts = set("sun,azimuth,size,maximum,show,labels,step,resolution,length") }
function cmd.skypolarization.build(W, m, args, rest)
  local e = start(W, m, args, "skypolarization", rest)
  e.h, e.az, e.R, e.top = num(m.sun, 20), num(m.azimuth, 180), num(m.size, 6) / 2, num(m.maximum, 80) / 100
  e.s = AT.dir(e.az, e.h)
  -- Norden oben, Osten links (Blick nach oben)
  function e.q(az, h) local r = (90 - h) / 90 * e.R return e.p(-r * sin(rad(az)), r * cos(rad(az))) end
  T.setpt(W, e, "sun", e.q(e.az, e.h)); T.setpt(W, e, "zenith", e.o)
  setmetatable(e.values, { __index = function(_, k)
    if k == "zenith" then return 100 * e.top * AT.skypol(e.s, { 0, 0, 1 }) end
    local a = tonumber(tostring(k):match("^angle ([%d%.]+)$"))
    if a then local c = cos(rad(a)) return 100 * e.top * (1 - c * c) / (1 + c * c) end
  end })
  return e
end
function cmd.skypolarization.draw(W, e, out)
  local m, R = e.m, e.R
  local S = {}
  for _, k in ipairs(list(type(m.show) == "string" and m.show or "degree,lines")) do S[k] = true end
  if S.degree then
    local n = floor(num(m.resolution, 220))
    out[#out+1] = "\\begin{scope}\\clip " .. P(e.o) .. " circle[radius=" .. f4(R) .. "];"
    local bw = W.flags.bw
    image(W, e, out, 1, n, n, function(i, j)
      local x, y = 2 * (i - 0.5) / n - 1, 1 - 2 * (j - 0.5) / n
      local r = min(1, sqrt(x * x + y * y))
      local p = e.top * AT.skypol(e.s, AT.dir(deg(atan(-x, y)), 90 - 90 * r))
      if bw then return 1 - 0.55 * p, 1 - 0.55 * p, 1 - 0.55 * p end
      return 1 - 0.86 * p, 1 - 0.55 * p, 1 - 0.18 * p
    end, e.p(-R, -R), 2 * R, 2 * R)
    out[#out+1] = "\\end{scope}"
  end
  if S.lines then
    local st, l = num(m.step, 15), num(m.length, 0.5)
    for h = 90, 1, -st do
      local n = h == 90 and 1 or max(6, floor(360 * cos(rad(h)) / st * 0.75 + 0.5))
      if h < 90 then n = max(6, floor(2 * pi * (90 - h) / st + 0.5)) end
      for i = 0, n - 1 do
        local az = 360 * i / n
        local v = AT.dir(az, h)
        local p, E = AT.skypol(e.s, v)
        p = p * e.top
        -- Richtung in der Karte: Anteile nach Azimut und Hoehe
        local ea = { -sin(rad(az)), cos(rad(az)), 0 }
        local eh = { -sin(rad(h)) * cos(rad(az)), -sin(rad(h)) * sin(rad(az)), cos(rad(h)) }
        local a, b = E[1] * ea[1] + E[2] * ea[2], E[1] * eh[1] + E[2] * eh[2] + E[3] * eh[3]
        local ua, uh = { -cos(rad(az)), -sin(rad(az)) }, { sin(rad(az)), -cos(rad(az)) }
        local d = unit{ a * ua[1] + b * uh[1], a * ua[2] + b * uh[2] }
        local c = e.q(az, h)
        if p > 0.03 then path(out, opts("lux sky polarization", e.rest), { add(c, d, -l * p / 2), add(c, d, l * p / 2) }) end
      end
    end
  end
  circle(out, opts("lux ring border"), e.o, R)
  circle(out, opts("lux sun disc", "draw=black!60"), e.q(e.az, e.h), 0.17)
  if on(m.labels, true) then
    local L = { { 0, "N", "above" }, { 90, word(W, "O", "E"), "left" }, { 180, "S", "below" }, { 270, "W", "right" } }
    for i, q in ipairs(L) do node(out, opts("lux tick label", q[3]), e.q(q[1], 0), text(m, "labels", i, q[2])) end
  end
  T.label(out, m, e.p(0, R + 0.35))
end

T.calcs["air mass"] = function(m) return AT.airmass(num(m.sun, 90)) end
T.calcs["rayleigh ratio"] = function(m)             -- Streuung bei l1 gegen l2
  return AT.tau(T.nm(m.l1, 450)) / AT.tau(T.nm(m.l2, 650))
end
end
