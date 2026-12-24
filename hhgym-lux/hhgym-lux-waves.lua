-- hhgym-lux-waves.lua -- Bibliothek waves: Interferenz und Beugung
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Eintraege T.cmd.<name> wie in hhgym-lux.lua, Kennwerte in e.values. Die Formeln
-- stehen in hhgym-base-optics (Beugung, Schichten) und hhgym-base-waves (Wellenfelder, Huygens).
-- Versuchsgroessen sind Meter (T.length liest Einheiten), gezeichnet wird schematisch.
return function(T)
local K, O, C = T.K, T.O, T.C
local WV, NU = require("hhgym-base-waves"), require("hhgym-base-num")
local cmd, set, num, on, list, warn = T.cmd, T.set, T.num, T.on, T.list, T.warn
local V, U = T.vec, T.out
local add, sub, unit, dir, perp, len = V.add, V.sub, V.unit, V.dir, V.perp, V.len
local path, opts, node, f4, P = U.path, U.opts, U.node, U.f4, U.P
local abs, sqrt, max, min, huge = math.abs, math.sqrt, math.max, math.min, math.huge
local rad, deg, sin, cos, tan, asin, atan = math.rad, math.deg, math.sin, math.cos, math.tan, math.asin, math.atan
local pi, floor, ceil, exp = math.pi, math.floor, math.ceil, math.exp
local trim, length = K.trim, T.length

local function start(W, m, args, kind, rest)
  local p = T.point(W, args[1], { 0, 0 })
  local n
  if m.name and m.name ~= true then n = trim(K.stripbraces(m.name))
  else W.count = (W.count or 0) + 1; n = "lux-" .. kind .. "-" .. W.count end
  local e = { kind = kind, name = n, m = m, rest = rest, o = p, values = {} }
  T.setpt(W, e, "", p)
  function e.p(x, y) return { p[1] + x, p[2] + (y or 0) } end
  e.nm = T.nm(m.wavelength, W.m.wavelength and W.nm or 632.8)   -- Vorgabe: roter Laser
  e.white = on(m.white, false)
  return e
end
local function word(W, de, en) return W.lang == "de" and de or en end
local function has(m, key, default)               -- Liste {a,b} -> Menge
  local t = {}
  for _, k in ipairs(list(m[key] ~= nil and m[key] ~= true and m[key] or default)) do t[k] = true end
  return t
end
local function text(m, key, i, default)
  local g = type(m[key]) == "string" and T.groups(m[key]) or {}
  return g[i] or default
end

------------------------------------------------------------------------
-- Licht: Farbe einer Stelle aus der Intensitaet f(Wellenlaenge in nm)
------------------------------------------------------------------------
local wtab
local function white(f)
  if not wtab then                               -- Gewichte R, G, B je Wellenlaenge, Summe 1
    wtab = {}
    local R, G, B = 0, 0, 0
    for l = 390, 720, 10 do
      local r, g, b = C.xyz_to_rgb(C.cmf(l))
      wtab[#wtab+1] = { l, r, g, b }
      R, G, B = R + r, G + g, B + b
    end
    for _, t in ipairs(wtab) do t[2], t[3], t[4] = t[2] / R, t[3] / G, t[4] / B end
  end
  local r, g, b = 0, 0, 0
  for _, t in ipairs(wtab) do
    local v = f(t[1])
    r, g, b = r + v * t[2], g + v * t[3], b + v * t[4]
  end
  return r, g, b
end
local function lum(v) return v <= 0 and 0 or v >= 1 and 1 or v ^ (1 / 2.2) end
-- liefert g(f) -> r, g, b in [0,1]; ex: Belichtung
local function light(W, e)
  local ex = num(e.m.exposure, 1)
  if e.white then
    return function(f)
      local r, g, b = white(f)
      return lum(r * ex), lum(g * ex), lum(b * ex)
    end
  end
  local R, G, B = W.rgb(e.nm)
  return function(f)
    local v = lum(ex * f(e.nm))
    return R * v, G * v, B * v
  end
end
local function fillstyle(...) return "fill=" .. C.rgbspec(...) end

-- runde Teilung mit etwa n Schritten
local function nice(w, n)
  local q = w / n
  local p = 10 ^ floor(math.log(q, 10))
  for _, f in ipairs{ 1, 2, 5, 10 } do if f * p >= q * 0.999 then return f * p end end
end
local function unitof(x)                           -- passende Einheit fuer eine Laenge in m
  if x >= 0.5 then return 1, "m" elseif x >= 0.02 then return 1e-2, "cm"
  elseif x >= 2e-4 then return 1e-3, "mm" elseif x >= 2e-7 then return 1e-6, "\\mu m" end
  return 1e-9, "nm"
end
local function N_(x) return "\\pgfmathprintnumber{" .. K.fmt(x, 4) .. "}" end
local function un(s) return "\\,\\mathrm{" .. s:gsub("\\mu m", "\\text{\\textmu}m") .. "}" end

-- Kurve y = f(x) auf [a, b] mit zusaetzlichen Stuetzstellen
local function samples(f, a, b, n, extra)
  local xs = {}
  for i = 0, n do xs[#xs+1] = a + (b - a) * i / n end
  for _, x in ipairs(extra or {}) do if x > a and x < b then xs[#xs+1] = x end end
  table.sort(xs)
  local t = {}
  for _, x in ipairs(xs) do t[#t+1] = { x, f(x) } end
  -- fast gerade Stuecke zusammenfassen
  local r = { t[1] }
  for i = 2, #t - 1 do
    local p, q, s = r[#r], t[i], t[i+1]
    local w = s[1] - p[1]
    local y = w > 0 and p[2] + (s[2] - p[2]) * (q[1] - p[1]) / w or q[2]
    if abs(y - q[2]) > 0.0004 or w > (b - a) / 80 then r[#r+1] = q end
  end
  r[#r+1] = t[#t]
  return r
end

------------------------------------------------------------------------
-- Beugung an Spalten, Gitter, Lochblende, Kante
------------------------------------------------------------------------
cmd.diffraction = { opts = set("slits,width,spacing,aperture,wavelength,white,distance,model,show,range,height,length,"
  .. "exposure,envelope,order,orders,axis,labels,orientation,curve height,strip width,resolution,fronts,"
  .. "data,data column,data unit,fit,filehash") }
function cmd.diffraction.build(W, m, args, rest)
  local e = start(W, m, args, "diffraction", rest)
  local ap = trim(tostring(m.aperture or "slit"))
  if ap ~= "slit" and ap ~= "circular" and ap ~= "edge" then warn("\\luxDiffraction: aperture=" .. ap .. " unbekannt"); ap = "slit" end
  local lam = e.nm * 1e-9
  local n = ap == "slit" and max(1, floor(num(m.slits, 2))) or 1
  local b = length(m.width, "mm", ap == "circular" and 2e-4 or n == 1 and 1e-4 or 5e-5)
  local d = n > 1 and length(m.spacing, "mm", 4 * b) or 0
  local L = length(m.distance, "m", 2)
  if m.data then                                  -- Messwerte, auf Wunsch Spaltmasse daraus bestimmen
    local x, y = T.readdata(m, "mm")
    if x then
      local top, at, a0 = -huge, 1, huge
      for i = 1, #y do if y[i] > top then top, at = y[i], i end; a0 = min(a0, y[i]) end
      local x0, bg = 0, 0
      if on(m.fit, true) and #x >= 6 and (ap == "slit" or ap == "circular") then
        local two = n > 1
        -- Einheiten der Rechnung: x in R, b und d in ihren Startwerten
        local R = max(abs(x[1]), abs(x[#x]))
        local xs, ys = {}, {}
        for i = 1, #x do xs[i], ys[i] = x[i] / R, y[i] / top end
        local function f(q, p)
          local h = ap == "circular" and O.airy(abs(p[3]) * b, lam) or O.slits(n, abs(p[3]) * b, two and p[5] * d or 0, lam)
          local z = (q - p[2]) * R
          return p[1] * h(z / sqrt(z * z + L * L)) + p[4]
        end
        -- mehrere Startwerte, denn die Streifen haben viele Nebenminima
        local best
        for _, kb in ipairs{ 0.6, 0.8, 1, 1.25, 1.6 } do for _, kd in ipairs(two and { 0.85, 0.92, 1, 1.08, 1.17 } or { 1 }) do
          local p0 = { 1 - a0 / top, abs(x[at]) < R / 2 and x[at] / R or 0, kb, max(0, a0 / top) }
          if two then p0[5] = kd end
          local ok, r = pcall(NU.lmfit, f, xs, ys, nil, p0, { hfloor = 1e-3 })
          if ok and r and r.p then
            local s = 0
            for i = 1, #xs do s = s + (f(xs[i], r.p) - ys[i]) ^ 2 end
            if s == s and (not best or s < best.s) then best = { s = s, r = r } end
          end
        end end
        if best then
          local r = best.r
          x0, bg, top = r.p[2] * R, r.p[4] * top, r.p[1] * top
          e.fitted = { width = b * abs(r.sp and r.sp[3] or 0) * 1e3 }
          if two then e.fitted.spacing = d * abs(r.sp and r.sp[5] or 0) * 1e3 end
          b = b * abs(r.p[3]); if two then d = d * abs(r.p[5]) end
        else warn(e.name .. ": Ausgleichsrechnung gescheitert") end
      end
      local t = {}
      for i = 1, #x do t[i] = { x[i] - x0, (y[i] - bg) / top } end
      e.data = t
    end
  end
  if n > 1 and d < b then warn(e.name .. ": spacing ist kleiner als width"); d = b end
  e.ap, e.n, e.b, e.d, e.L, e.lam = ap, n, b, d, L, lam
  local near = trim(tostring(m.model or (ap == "edge" and "fresnel" or "fraunhofer"))) == "fresnel"
  if near and ap == "circular" then warn(e.name .. ": Lochblende nur mit model=fraunhofer"); near = false end
  if ap == "edge" then near = true end
  e.near = near
  -- Intensitaet f(l in m)(x in m)
  local cache = {}
  function e.f(l)
    if cache[l] then return cache[l] end
    local g, env
    if near then
      local open = {}
      if ap == "edge" then open[1] = { 0, huge }
      else for i = 1, n do local c = (i - (n + 1) / 2) * d; open[i] = { c - b / 2, c + b / 2 } end end
      g = O.nearfield(open, l, L)
      if ap ~= "edge" then
        local mx = 0
        for i = 0, 400 do mx = max(mx, g(i / 400 * ((n - 1) * d / 2 + b))) end
        local h = g
        g = function(x) return h(x) / mx end
      else local h = g; g = function(x) return h(x) / 1.3704 end end
    else
      local h = ap == "circular" and O.airy(b, l) or O.slits(n, b, d, l)
      g = function(x) return (h(x / sqrt(x * x + L * L))) end
      if ap == "slit" and n > 1 then env = function(x) return (select(2, h(x / sqrt(x * x + L * L)))) end end
    end
    cache[l] = { g, env }
    return cache[l]
  end
  local function pos(s) return abs(s) < 1 and L * s / sqrt(1 - s * s) or huge end
  e.pos = pos
  -- Ausschnitt auf dem Schirm (ganze Breite)
  local lw = e.white and 6.5e-7 or lam
  local R
  if ap == "edge" then R = 8 * sqrt(lw * L / 2)
  elseif near then R = 2 * ((n - 1) * d / 2 + b / 2 + 1.6 * max(lw * L / b, 1.5 * sqrt(lw * L / 2)))
  elseif ap == "circular" then R = 2 * pos(min(0.85, 3.4 * lw / b))
  else R = 2 * pos(min(0.85, (n == 1 and 3.3 or 1.15) * lw / b)) end
  if e.data then                                   -- Ausschnitt nach den Messwerten
    local q = 0
    for _, z in ipairs(e.data) do q = max(q, abs(z[1])) end
    R = 2.05 * q
  end
  e.R = length(m.range, "mm", R)
  e.lo, e.hi = -e.R / 2, e.R / 2
  if ap == "edge" then e.lo, e.hi = -e.R / 4, 3 * e.R / 4 end
  local v = e.values
  if ap ~= "edge" then v.width = b * 1e3; if n > 1 then v.spacing = d * 1e3 end end
  if e.fitted then v["width error"], v["spacing error"] = e.fitted.width, e.fitted.spacing end
  for k = 1, 9 do
    if ap == "slit" and n > 1 then
      local s = k * lam / d
      if s < 1 then v["maximum " .. k], v["angle " .. k] = pos(s) * 1e3, deg(asin(s)) end
    end
    local s = ap == "circular" and ({ 1.2196698912665, 2.2331305943815, 3.2383154841662 })[k] or ap == "slit" and k
    if s and s * lam / b < 1 then v["minimum " .. k], v["minimum angle " .. k] = pos(s * lam / b) * 1e3, deg(asin(s * lam / b)) end
  end
  if n > 1 then v["fringe spacing"] = lam * L / d * 1e3; v["highest order"] = floor(d / lam + 1e-9) end
  v["fresnel number"] = ap ~= "edge" and (b / 2) ^ 2 / (lam * L) or nil
  -- Anordnung
  local S = has(m, "show", "sketch,intensity,screen")
  e.S = S
  local o = trim(tostring(m.orientation or (S.sketch and "vertical" or "horizontal")))
  e.vert = o == "vertical" or S.sketch
  e.H = num(m.height, e.vert and 4 or 8)
  e.Ls = S.sketch and num(m.length, 5) or 0
  e.sw = num(m["strip width"], ap == "circular" and min(e.H, 4) or 0.6)
  e.ch = num(m["curve height"], 1.8)
  local k = e.H / (e.hi - e.lo)
  e.k = k
  local mid = (e.lo + e.hi) / 2
  if S.sketch then mid = 0 end
  function e.q(x, u)                               -- Schirmstelle x (m), Abstand u (cm) davon
    if e.vert then return e.p(e.Ls + u, (x - mid) * k) end
    return e.p((x - mid) * k, u)
  end
  T.setpt(W, e, "screen", e.q(0, 0))
  for i = 0, 5 do
    local x = i == 0 and 0 or (v["maximum " .. i] or v["minimum " .. i] or huge) / 1e3
    if x <= e.hi then T.setpt(W, e, "P" .. i, e.q(x, 0)) end
  end
  return e
end

local function sketch(W, e, out)
  local m, n, H = e.m, e.n, e.H
  local top = max(H / 2 + 0.2, 1.4)
  local open = {}                                 -- Oeffnungen in der Zeichnung
  if e.ap == "edge" then open[1] = { 0, top }
  else
    local q = min(n, 7)
    local sd = n > 1 and min(0.9, (min(H, 4) - 0.6) / q) or 0
    local sb = n > 1 and max(0.1, min(0.8 * sd, sd * e.b / e.d)) or 0.45
    for i = 1, q do local c = (i - (q + 1) / 2) * sd; open[i] = { c - sb / 2, c + sb / 2 } end
  end
  e.open = open
  local lam = 0.28
  if on(m.fronts, true) then
    for i = 1, 5 do local x = -lam * (i - 0.3); path(out, opts("lux wavefront", e.rest), { e.p(x, -min(top, 1.3)), e.p(x, min(top, 1.3)) }) end
    for i, o in ipairs(open) do
      if m.order then break end
      if #open <= 3 or i == 1 or i == #open or i == ceil(#open / 2) then
        local y = e.ap == "edge" and 0 or (o[1] + o[2]) / 2
        for j = 1, 5 do path(out, opts("lux wavefront", "opacity=" .. f4(1.05 - 0.17 * j), e.rest), T.arcpts(e.p(0, y), lam * j, -80, 80, 24)) end
      end
    end
  end
  -- Blende
  local y = -top
  for _, o in ipairs(open) do
    if o[1] > y then path(out, opts("lux aperture"), { e.p(0, y), e.p(0, o[1]) }) end
    y = o[2]
  end
  if y < top then path(out, opts("lux aperture"), { e.p(0, y), e.p(0, top) }) end
  local k = m.order and floor(num(m.order, 1))
  if k and e.ap ~= "edge" then                    -- Strahlen zu einem Maximum (Einzelspalt: Minimum)
    local x = e.values[(n > 1 and "maximum " or "minimum ") .. k]
    if k == 0 then x = 0 end
    if x and x / 1e3 <= e.hi then
      local Q = e.q(x / 1e3, 0)
      local a, b
      if n > 1 then
        local i = floor(#open / 2)
        a, b = open[i + 1], open[i]
        a, b = e.p(0, (a[1] + a[2]) / 2), e.p(0, (b[1] + b[2]) / 2)
      else a, b = e.p(0, open[1][2]), e.p(0, open[1][1]) end
      path(out, opts("lux ray", T.wlstyle(W, e.nm)), { a, Q })
      path(out, opts("lux ray", T.wlstyle(W, e.nm)), { b, Q })
      local r1, r2 = len(sub(Q, a)), len(sub(Q, b))
      if r2 - r1 > 1e-3 then
        local u = unit(sub(Q, b))
        local F = add(b, u, r2 - r1)
        path(out, opts("lux path difference"), { b, F })
        path(out, opts("lux normal"), { a, F })
        if on(m.labels, true) then
          node(out, opts("lux label", "anchor=north west", "inner sep=4pt"), add(b, u, (r2 - r1) / 2),
            text(m, "labels", 1, "$\\Delta s=" .. (k == 1 and "" or k) .. "\\lambda$"))
        end
      end
    end
  end
  path(out, opts("lux axis"), { e.p(-1.6, 0), e.p(e.Ls, 0) })
  path(out, opts("lux screen"), { e.q(0, 0), { e.o[1] + e.Ls, min(e.o[2] - top, e.q(e.lo, 0)[2] - 0.2) } })
  path(out, opts("lux screen"), { e.q(0, 0), { e.o[1] + e.Ls, max(e.o[2] + top, e.q(e.hi, 0)[2] + 0.2) } })
  if on(m.labels, true) then
    local a, s = unitof(e.L)
    path(out, opts("lux dim"), { e.p(0, -top - 0.25), e.p(e.Ls, -top - 0.25) })
    node(out, opts("lux dim label"), e.p(e.Ls / 2, -top - 0.25), text(m, "labels", 2, "$" .. N_(e.L / a) .. un(s) .. "$"))
  end
end

local function strip(W, e, out, u0)
  local col = light(W, e)
  local n = floor(num(e.m.resolution, 240))
  if e.ap == "circular" then                      -- Ringe von aussen nach innen
    local h = e.sw / 2
    local c = e.vert and e.q(0, u0 + h) or e.q(0, u0 + h)
    local Rm = min(e.hi, h * sqrt(2) / e.k)
    out[#out+1] = "\\begin{scope}\\clip " .. P(add(c, { -h, -h })) .. " rectangle " .. P(add(c, { h, h })) .. ";"
    n = max(40, floor(n / 2))
    out[#out+1] = "\\fill[black] " .. P(add(c, { -h, -h })) .. " rectangle " .. P(add(c, { h, h })) .. ";"
    for i = n, 1, -1 do
      local x = (i - 0.5) / n * h * sqrt(2) / e.k
      out[#out+1] = "\\fill" .. opts(fillstyle(col(function(l) return e.f(l * 1e-9)[1](x) end))) .. " " .. P(c)
        .. " circle[radius=" .. f4(i / n * h * sqrt(2)) .. "];"
    end
    out[#out+1] = "\\end{scope}"
    return e.sw
  end
  local q = e.white and 2 or 5                     -- Mittelwert ueber jedes Feld
  local last, from
  local function rect(a, b, s)
    path(out, opts(s), { e.q(a, u0), e.q(b, u0), e.q(b, u0 + e.sw), e.q(a, u0 + e.sw) }, true)
  end
  path(out, opts("fill=black"), { e.q(e.lo, u0), e.q(e.hi, u0), e.q(e.hi, u0 + e.sw), e.q(e.lo, u0 + e.sw) }, true)
  local w = (e.hi - e.lo) / n
  for i = 0, n do
    local s
    if i < n then
      s = fillstyle(col(function(l)
        local f, a = e.f(l * 1e-9)[1], 0
        for j = 1, q do a = a + f(e.lo + w * (i + (j - 0.5) / q)) end
        return a / q
      end))
    end
    if s ~= last then
      if last then rect(from, min(e.hi, e.lo + w * (i + 0.15)), last) end
      last, from = s, e.lo + w * i
    end
  end
  return e.sw
end

local function curve(W, e, out, u0)
  local m, h = e.m, e.ch
  local extra = {}
  if e.ap == "slit" and e.n > 1 and not e.near then
    for k = 0, floor(e.d / e.lam) do
      local x = e.pos(k * e.lam / e.d)
      local w = e.lam * e.L / (e.n * e.d)
      for _, s in ipairs{ -1, 1 } do for j = -8, 8 do extra[#extra+1] = s * x + j / 8 * w end end
    end
  end
  path(out, opts("lux graph axis"), { e.q(e.lo, u0), e.q(e.hi, u0) })
  path(out, opts("lux graph axis", "lux graph arrow"), { e.q(e.lo < 0 and 0 or e.lo, u0), e.q(0, u0 + h + 0.35) })
  if on(m.labels, true) then node(out, opts("lux label", e.vert and "right" or "above", "inner sep=2pt"), e.q(0, u0 + h + 0.35), "$I$") end
  local function plot(f, st)
    local t = {}
    for _, p in ipairs(samples(f, e.lo, e.hi, 480, extra)) do t[#t+1] = e.q(p[1], u0 + h * p[2]) end
    path(out, st, t)
  end
  local F = e.f(e.lam)
  if on(m.envelope, false) and F[2] then plot(F[2], opts("lux envelope")) end
  if e.white then
    for _, l in ipairs{ 460, 540, 640 } do plot(e.f(l * 1e-9)[1], opts("lux intensity", T.wlstyle(W, l), e.rest)) end
  else plot(F[1], opts("lux intensity", T.wlstyle(W, e.nm), e.rest)) end
  if e.data then
    for _, q in ipairs(e.data) do
      if q[1] >= e.lo and q[1] <= e.hi then
        out[#out+1] = "\\path" .. opts("lux data") .. " " .. P(e.q(q[1], u0 + h * q[2])) .. " circle[radius=0.045];"
      end
    end
  end
  if e.near and e.ap == "edge" then plot(function(x) return x >= 0 and 1 / 1.3704 or 0 end, opts("lux envelope")) end
  if on(m.orders, false) and e.n > 1 then
    for k = -9, 9 do
      local x = k == 0 and 0 or e.pos(k * e.lam / e.d)
      if abs(x) <= e.hi then
        node(out, opts("lux tick label", e.vert and "right" or (k == 0 and "above right" or "above")), e.q(x, u0 + h * F[1](x)), "$" .. k .. "$")
      end
    end
  end
end

local function axis(W, e, out, u0, below)
  local kind = trim(tostring(e.m.axis or "position"))
  if kind == "none" or kind == "false" then return end
  local a, s, st
  local from, to = e.lo, e.hi
  local X = function(x) return x end
  if kind == "angle" then
    a, s = 1, nil
    from, to = deg(atan(e.lo, e.L)), deg(atan(e.hi, e.L))
    X = function(w) return e.L * tan(rad(w)) end
  else a, s = unitof((e.hi - e.lo) / 2) end
  st = nice((to - from) / a, e.vert and 5 or 9) * a
  local anc = e.vert and (below and "right" or "left") or (below and "below" or "above")
  for i = ceil(from / st - 1e-9), floor(to / st + 1e-9) do
    local x = X(i * st)
    path(out, opts("lux graph axis"), { e.q(x, u0), e.q(x, u0 + (below and (e.vert and 0.08 or -0.08) or -0.08)) })
    node(out, opts("lux tick label", anc), e.q(x, u0 + (e.vert and below and 0.08 or -0.08)), "$" .. N_(i * st / a) .. (kind == "angle" and "^\\circ" or "") .. "$")
  end
  if s then
    local p = e.vert and add(e.q(e.hi, u0), { below and 0.1 or -0.1, 0.12 }) or add(e.q(e.hi, u0), { 0.1, -0.08 })
    node(out, opts("lux tick label", e.vert and "above" or "below right"), p, "$" .. (e.vert and "" or "x") .. (e.vert and "" or "\\,/\\,") .. un(s):gsub("^\\,", "") .. "$")
  end
end

function cmd.diffraction.draw(W, e, out)
  local S, m = e.S, e.m
  if S.sketch then sketch(W, e, out) end
  if e.vert then
    local u = S.sketch and 0.15 or 0
    if S.screen then u = u + strip(W, e, out, u) + 0.2 end
    if S.intensity then
      curve(W, e, out, u)
      u = u + e.ch + 0.8
      if tostring(m.axis) ~= "none" then path(out, opts("lux graph axis"), { e.q(e.lo, u), e.q(e.hi, u) }) end
      axis(W, e, out, u, true)
    elseif S.screen then axis(W, e, out, u - 0.1, true) end
  else
    local u = 0
    if S.screen then u = strip(W, e, out, 0) + 0.12 end
    if S.intensity then curve(W, e, out, u) end
    axis(W, e, out, 0, true)
  end
  T.label(out, m, e.vert and e.q(e.hi, 0) or e.q((e.lo + e.hi) / 2, (S.screen and e.sw or 0) + (S.intensity and e.ch + 0.6 or 0)))
end

------------------------------------------------------------------------
-- Gitter: Ordnungen als Strahlen
------------------------------------------------------------------------
cmd.grating = { opts = set("lines,spacing,wavelength,white,type,angle,orders,length,height,lead,labels,samples,screen") }
function cmd.grating.build(W, m, args, rest)
  local e = start(W, m, args, "grating", rest)
  e.white = on(m.white, m.wavelength == nil)
  e.g = m.spacing and length(m.spacing, "um", 2e-6) or 1e-3 / num(m.lines, 600)
  e.a, e.refl = num(m.angle, 0), trim(tostring(m.type or "transmission")) == "reflection"
  e.M = floor(num(m.orders, 2))
  if e.white then e.nm = W.nm end
  e.nms = {}
  if not e.white then for _, x in ipairs(list(m.wavelength or tostring(e.nm))) do e.nms[#e.nms+1] = T.nm(x, e.nm) end end
  function e.w(k, l) local b = O.grating(k, e.g, l * 1e-9, rad(e.a)) return b and deg(b) end
  function e.d(w) return e.refl and { -cos(rad(w)), sin(rad(w)) } or dir(w) end
  local ref = e.nms[1] or W.nm
  for k = -e.M, e.M do
    e.values["angle " .. k] = e.w(k, ref) or huge
    if e.white then e.values["violet " .. k], e.values["red " .. k] = e.w(k, 400) or huge, e.w(k, 690) or huge end
  end
  e.values.spacing, e.values["highest order"] = e.g * 1e6, floor(e.g / (ref * 1e-9) * (1 + abs(sin(rad(e.a)))) + 1e-9)
  return e
end
function cmd.grating.draw(W, e, out)
  local m = e.m
  local h, L, X = num(m.height, 2.4) / 2, num(m.length, 4), m.screen and num(m.screen, 4)
  local inc = { add(e.o, dir(e.a), -num(m.lead, 2.5)), e.o }
  local function stop(w)
    local d = e.d(w)
    if X and abs(d[1]) > 0.05 then return add(e.o, d, X / abs(d[1])) end
    return add(e.o, d, L)
  end
  local ymax = 0
  for k = -e.M, e.M do
    local far
    if e.white and k ~= 0 then
      local n, last = floor(num(m.samples, 30)), nil
      for i = 0, n do
        local l = 400 + 290 * i / n
        local w = e.w(k, l)
        if w and last then
          local c = T.wlcolor(W, l - 145 / n)
          path(out, opts("lux spectrum", "fill=" .. c, "draw=" .. c), { e.o, stop(last), stop(w) }, true)
        end
        last = w
        if w then far = far or stop(w); ymax = max(ymax, abs(stop(w)[2] - e.o[2])) end
      end
      if last then far = stop((e.w(k, 400) + last) / 2) end
    else
      local st = opts("lux white ray")
      for _, l in ipairs(e.white and { 0 } or e.nms) do
        local w = k == 0 and e.a or e.w(k, l)
        if w then
          if not e.white then st = opts("lux ray", T.wlstyle(W, l), e.rest) end
          path(out, st, { e.o, stop(w) }); far = stop(w); ymax = max(ymax, abs(far[2] - e.o[2]))
        end
      end
    end
    if far and on(m.labels, true) then
      node(out, opts("lux label", "inner sep=1pt"), add(far, unit(sub(far, e.o)), 0.35), "$" .. k .. "$")
    end
  end
  local st = opts(e.white and "lux white ray" or "lux ray", not e.white and T.wlstyle(W, e.nms[1]) or nil)
  path(out, st, inc); T.arrows(out, inc, st, true)
  if X then local x = e.refl and -X or X; path(out, opts("lux screen"), { e.p(x, -ymax - 0.3), e.p(x, ymax + 0.3) }) end
  if e.refl then                                   -- Saegezahnprofil
    local n = floor(2 * h / 0.15 + 0.5)
    local t = { e.p(0.3, -h) }
    for i = 0, n - 1 do
      t[#t+1] = e.p(0.04, -h + 2 * h * i / n); t[#t+1] = e.p(-0.04, -h + 2 * h * (i + 0.85) / n)
    end
    t[#t+1] = e.p(0.04, h); t[#t+1] = e.p(0.3, h)
    path(out, opts("lux grating body"), t, true)
  else path(out, opts("lux grating"), { e.p(0, -h), e.p(0, h) }) end
  T.label(out, m, e.p(0, h))
end

------------------------------------------------------------------------
-- Wellenfeld hinter Spalten oder Punktquellen (Zeichenmass: cm)
------------------------------------------------------------------------
cmd.field = { opts = set("slits,width,spacing,sources,wavelength,light,length,height,lead,time,display,nodal lines,"
  .. "maxima lines,decay,resolution,exposure,curve height") }
function cmd.field.build(W, m, args, rest)
  local wl = m.wavelength
  m.wavelength = m.light
  local e = start(W, m, args, "field", rest)
  local lam = num(wl, 0.5)
  e.lam, e.kk = lam, 2 * pi / lam
  e.src, e.open = {}, {}
  if m.sources then                                -- Punktquellen {(x,y),(x,y),...}
    for p in tostring(m.sources):gmatch("%b()") do
      local q = list(p:sub(2, -2))
      e.src[#e.src+1] = { x = num(q[1], 0), y = num(q[2], 0), phi = rad(num(q[3], 0)) }
    end
    e.points = e.src
  else
    local n, d, b = max(1, floor(num(m.slits, 2))), num(m.spacing, 1.5), num(m.width, 0)
    if n == 1 then d = 0 end
    e.points = {}
    for i = 1, n do
      local c = (i - (n + 1) / 2) * d
      local q = b > 0 and max(1, ceil(b / lam * 8)) or 1
      for j = 1, q do e.src[#e.src+1] = { x = 0, y = c + (q > 1 and b * ((j - 0.5) / q - 0.5) or 0), A = 1 / q } end
      e.points[i] = { x = 0, y = c }
      local g = max(b, 0.12) / 2
      e.open[i] = { c - g, c + g }
    end
    e.slit = true
  end
  for _, s in ipairs(e.src) do s.decay = num(m.decay, 0) end
  e.Lx, e.Hy = num(m.length, 6), num(m.height, 5)
  e.lead = e.slit and num(m.lead, 1.5) or 0
  e.wt = 2 * pi * num(m.time, 0)
  e.D = has(m, "display", "snapshot")
  if #e.points == 2 then
    local s = len(sub({ e.points[1].x, e.points[1].y }, { e.points[2].x, e.points[2].y }))
    for k = 1, 5 do if k * lam < s then e.values["angle " .. k] = deg(asin(k * lam / s)) end end
  end
  for i, s in ipairs(e.points) do T.setpt(W, e, "S" .. i, e.p(s.x, s.y)) end
  return e
end
function cmd.field.draw(W, e, out)
  local m, D, Lx, Hy = e.m, e.D, e.Lx, e.Hy
  local field = WV.field(e.src, e.kk)
  local x0, x1, y0, y1 = e.slit and 0 or -Lx / 2, e.slit and Lx or Lx / 2, -Hy / 2, Hy / 2
  local amp = 0
  for _, s in ipairs(e.src) do amp = amp + (s.A or 1) * max(1, Lx / 3) ^ -s.decay end
  if D.snapshot or D.intensity then
    local PNG = require("hhgym-base-png")
    local R, G, B = W.rgb(e.nm)
    if W.flags.bw then R, G, B = 1, 1, 1 end
    local res = num(m.resolution, 40)
    local lead = e.lead
    local w, h = floor((x1 - x0 + lead) * res + 0.5), floor(Hy * res + 0.5)
    local ex, rows = num(m.exposure, 1), {}
    local byte, char = PNG.byte, string.char
    for j = 1, h do
      local y, t = y1 - (j - 0.5) / res, {}
      for i = 1, w do
        local x = x0 - lead + (i - 0.5) / res
        local v
        if e.slit and x < 0 then
          v = D.intensity and 0.5 or 0.5 + 0.35 * sin(e.kk * x - e.wt)
        else
          local re, im = field(x, y)
          if D.intensity then v = min(1, ex * (re * re + im * im) / (amp * amp)) ^ (1 / 2.2)
          else v = 0.5 + 0.5 * max(-1, min(1, ex * WV.at(re, im, e.wt) / amp)) end
        end
        -- dunkel -> Farbe -> fast weiss
        local a, c = min(1, v / 0.75), max(0, (v - 0.75) / 0.25) * 0.6
        t[i] = char(byte(R * a * (1 - c) + c), byte(G * a * (1 - c) + c), byte(B * a * (1 - c) + c))
      end
      rows[j] = table.concat(t)
    end
    local fn = (W.flags.outfile or "lux.tex"):gsub("%.tex$", "") .. ".png"
    PNG.write(fn, w, h, rows)
    local a = e.p(x0 - lead, y0)
    out[#out+1] = "\\luxFieldImage{" .. fn .. "}{" .. f4(a[1]) .. "}{" .. f4(a[2]) .. "}{" .. f4(x1 - x0 + lead) .. "}{" .. f4(Hy) .. "}"
  end
  local ca, cb = e.p(x0 - e.lead, y0), e.p(x1, y1)
  out[#out+1] = "\\begin{scope}\\clip " .. P(e.slit and e.p(0, y0) or ca) .. " rectangle " .. P(cb) .. ";"
  if D.fronts then
    local rm = sqrt((x1 - x0) ^ 2 + Hy ^ 2)
    for _, s in ipairs(e.points) do
      for _, r in ipairs(WV.crests(e.kk, s.phi or 0, e.wt, rm)) do
        out[#out+1] = "\\path" .. opts("lux wavefront", e.rest) .. " " .. P(e.p(s.x, s.y)) .. " circle[radius=" .. f4(r) .. "];"
      end
    end
  end
  if #e.points == 2 then
    for _, h in ipairs(WV.hyperbolas(e.points[1], e.points[2], e.kk)) do
      if on(m[h.kind == "max" and "maxima lines" or "nodal lines"], false) then
        local t = {}
        for i = -40, 40 do local x, y = h.point(i / 40 * 5) t[#t+1] = e.p(x, y) end
        path(out, opts(h.kind == "max" and "lux maxima line" or "lux nodal line"), t)
      end
    end
  end
  out[#out+1] = "\\end{scope}"
  if e.slit then
    if D.fronts then
      for x = 0, e.lead - 1e-6, e.lam do
        local xx = -((-(e.wt / e.kk) - e.lam / 4) % e.lam) - x
        if xx > -e.lead then path(out, opts("lux wavefront", e.rest), { e.p(xx, y0), e.p(xx, y1) }) end
      end
    end
    local y = y0
    for _, o in ipairs(e.open) do path(out, opts("lux aperture"), { e.p(0, y), e.p(0, o[1]) }); y = o[2] end
    path(out, opts("lux aperture"), { e.p(0, y), e.p(0, y1) })
  else
    for _, s in ipairs(e.points) do out[#out+1] = "\\node" .. opts("lux source") .. " at " .. P(e.p(s.x, s.y)) .. " {};" end
  end
  if D.section then                                -- Intensitaet am rechten Rand
    local ch, a2 = num(m["curve height"], 1.4), 0
    local function I(y) local re, im = field(x1, y) return re * re + im * im end
    for i = 0, 300 do a2 = max(a2, I(y0 + Hy * i / 300)) end
    local t = {}
    for _, p in ipairs(samples(function(y) return I(y) / a2 end, y0, y1, 300)) do t[#t+1] = e.p(x1 + 0.2 + ch * p[2], p[1]) end
    path(out, opts("lux screen"), { e.p(x1, y0), e.p(x1, y1) })
    path(out, opts("lux graph axis"), { e.p(x1 + 0.2, y0), e.p(x1 + 0.2, y1) })
    path(out, opts("lux intensity", T.wlstyle(W, e.nm)), t)
  end
  T.label(out, m, e.p((x0 + x1) / 2, y1))
end

------------------------------------------------------------------------
-- Huygenssches Prinzip: Brechung, Reflexion, Ausbreitung
------------------------------------------------------------------------
cmd.huygens = { opts = set("type,angle,above,below,n,width,spacing,labels,angles,rays,radius") }
function cmd.huygens.build(W, m, args, rest)
  local e = start(W, m, args, "huygens", rest)
  e.ty = trim(tostring(m.type or "refraction"))
  if not ({ refraction = 1, reflection = 1, plane = 1, circular = 1 })[e.ty] then
    warn("\\luxHuygens: type=" .. e.ty .. " unbekannt"); e.ty = "refraction" end
  e.n1 = T.material(W, m.above or "air").n(e.nm)
  e.n2 = T.material(W, m.below or "1.5").n(e.nm)
  e.a = num(m.angle, e.ty == "reflection" and 35 or 45)
  if e.ty == "refraction" then
    local b = O.snell(rad(e.a), e.n1, e.n2)
    e.b = b and deg(b)
    if not b then warn(e.name .. ": Totalreflexion, es gibt keine gebrochene Wellenfront") end
    e.values.angle = e.b or huge
  elseif e.ty == "reflection" then e.b = e.a; e.values.angle = e.a end
  return e
end
function cmd.huygens.draw(W, e, out)
  local m, L, n = e.m, num(e.m.width, 6), floor(num(e.m.n, 6))
  if e.ty == "plane" or e.ty == "circular" then
    local r, R = num(m.spacing, 1), num(m.radius, 2)
    local q
    if e.ty == "plane" then
      q = { point = function(s) return 0, -L / 2 + s * L end, side = -1 }
      path(out, opts("lux front"), { e.p(0, -L / 2), e.p(0, L / 2) })
    else
      q = { point = function(s) local w = rad(-50 + 100 * s) return R * cos(w), R * sin(w) end, side = -1 }
      path(out, opts("lux front"), T.arcpts(e.o, R, -50, 50))
      out[#out+1] = "\\node" .. opts("lux source") .. " at " .. P(e.o) .. " {};"
    end
    q.t, q.n, q.speed = r, n + 1, 1
    local wl, fr = WV.huygens(q)
    for _, w in ipairs(wl) do
      local a = e.ty == "circular" and deg(atan(w.y, w.x)) or 0
      path(out, opts("lux wavelet", e.rest), T.arcpts(e.p(w.x, w.y), w.r, a - 80, a + 80, 30))
      out[#out+1] = "\\fill" .. opts("lux wavelet center") .. " " .. P(e.p(w.x, w.y)) .. " circle[radius=0.045];"
    end
    local t = {}
    for i, p in ipairs(fr) do t[i] = e.p(p[1], p[2]) end
    path(out, opts("lux new front"), t)
    return
  end
  -- Grenzflaeche y = 0 von x = 0 bis L; Licht kommt von oben links
  local a, refr = rad(e.a), e.ty == "refraction"
  local h = 0.62 * L
  local x0 = -0.12 * L
  local hb = max(0.35 * h, L * sin(a) * e.n1 / e.n2 + 0.3)
  if refr then path(out, opts("lux medium", e.n2 >= e.n1 and "lux dense" or ""), { e.p(x0, 0), e.p(1.12 * L, 0), e.p(1.12 * L, -hb), e.p(x0, -hb) }, true) end
  path(out, opts(refr and "lux surface" or "lux mirror"), { e.p(x0, 0), e.p(1.12 * L, 0) })
  local q = { point = function(s) return s * L, 0 end, arrival = function(s) return s * L * sin(a) * e.n1 end, t = L * sin(a) * e.n1,
    speed = refr and 1 / e.n2 or 1 / e.n1, side = refr and -1 or 1, n = n + 1 }
  local wl, fr = WV.huygens(q)
  -- einfallende Fronten: durch die Quellpunkte, Richtung senkrecht zum Strahl
  local d = { sin(a), -cos(a) }
  local v = { cos(a), sin(a) }                    -- entlang der Front
  local up = min(L * cos(a), h / max(0.2, sin(a)))
  path(out, opts("lux front"), { e.p(0, 0), e.p(up * v[1], up * v[2]) })
  for i = 0, n do
    local x = i / n * L
    local s = x * sin(a)                          -- Weg bis zur Flaeche ab der ersten Front
    local A = { x - s * d[1], -s * d[2] }
    local B = add(A, d, -0.9)
    if on(m.rays, true) and x * cos(a) <= up + 1e-6 then
      path(out, opts("lux ray"), { e.p(B[1], B[2]), e.p(x, 0) })
      if i % 2 == 0 then T.arrows(out, { e.p(B[1], B[2]), e.p(A[1], A[2]) }, opts("lux ray"), true) end
    end
  end
  -- Boegen nur um die Richtung des auslaufenden Strahls
  local mid = refr and -90 + e.b or 90 - e.b
  local w1, w2 = max(refr and -180 or 0, mid - 60), min(refr and 0 or 180, mid + 60)
  for _, w in ipairs(wl) do
    path(out, opts("lux wavelet", e.rest), T.arcpts(e.p(w.x, w.y), w.r, w1, w2, 40))
    out[#out+1] = "\\fill" .. opts("lux wavelet center") .. " " .. P(e.p(w.x, w.y)) .. " circle[radius=0.045];"
  end
  if #fr > 1 then
    local A, B = fr[1], fr[#fr]
    path(out, opts("lux new front"), { e.p(A[1], A[2]), e.p(B[1], B[2]) })
    if on(m.rays, true) then
      for i = 0, n - 1 do
        local x = i / n * L
        local t = { e.p(x, 0), e.p(A[1] + (B[1] - A[1]) * i / n, A[2] + (B[2] - A[2]) * i / n) }
        path(out, opts("lux ray"), t)
        if i == 0 then T.arrows(out, t, opts("lux ray"), true) end
      end
    end
    if on(m.angles, true) then
      -- Winkel zwischen Front und Flaeche = Winkel zum Lot
      path(out, opts("lux angle"), T.arcpts(e.o, 0.9, 0, e.a))
      node(out, opts("lux angle label"), add(e.o, dir(e.a / 2), 1.15), text(m, "labels", 1, "$\\alpha$"))
      local s = refr and -1 or 1
      path(out, opts("lux angle"), T.arcpts(e.p(L, 0), 1.6, 180, 180 - s * e.b))
      node(out, opts("lux angle label"), add(e.p(L, 0), dir(180 - s * e.b / 2), 1.9), text(m, "labels", 2, refr and "$\\beta$" or "$\\alpha'$"))
    end
  end
end

------------------------------------------------------------------------
-- Duenne Schichten
------------------------------------------------------------------------
cmd.film = { opts = set("n,thickness,above,below,angle,wavelength,height,width,labels,jumps,show,range,curve height,rays") }
function cmd.film.build(W, m, args, rest)
  local e = start(W, m, args, "film", rest)
  local m1, m0, m2 = T.material(W, m.n or "1.33"), T.material(W, m.above or "air"), T.material(W, m.below or "air")
  e.d = length(m.thickness, "nm", 4e-7)
  e.a = num(m.angle, 35)
  function e.R(l, a)
    local s, p = O.film(m0.n(l), m1.n(l), m2.n(l), e.d, rad(a or e.a), l * 1e-9)
    return (s + p) / 2
  end
  local l = e.nm
  e.n0, e.n1, e.n2 = m0.n(l), m1.n(l), m2.n(l)
  local b = O.snell(rad(e.a), e.n0, e.n1)
  if not b then warn(e.name .. ": Totalreflexion an der Schicht"); b = 0; e.a = 0 end
  e.b = b
  local D = 2 * e.n1 * e.d * cos(b)
  e.j1, e.j2 = e.n1 > e.n0, e.n2 > e.n1            -- Phasenspruenge
  local eff = D + (e.j1 ~= e.j2 and l * 1e-9 / 2 or 0)
  e.values = { ["path difference"] = D * 1e9, ["phase difference"] = (eff / (l * 1e-9) % 1) * 360, reflectance = e.R(l),
    angle = deg(b), thickness = e.d * 1e9,
    interference = (function() local x = cos(2 * pi * eff / (l * 1e-9))
      return x > 0.5 and { "Verstärkung", "constructive" } or x < -0.5 and { "Auslöschung", "destructive" } or { "teilweise", "partial" } end)() }
  return e
end
local function filmspectrum(W, e, out, x0, y0)
  local m, w, h = e.m, num(e.m.width, 6), num(e.m["curve height"], 2.2)
  local mx = 0
  for l = 400, 700, 2 do mx = max(mx, e.R(l)) end
  local top = m.range and num(m.range, mx) or nice(mx * 1.05, 4) * ceil(mx * 1.05 / nice(mx * 1.05, 4))
  local function q(l, r) return e.p(x0 + (l - 400) / 300 * w, y0 + r / top * h) end
  local pts = {}
  for l = 400, 700, 4 do pts[#pts+1] = { l, e.R(l) } end
  for i = 1, #pts - 1 do
    local a, b = pts[i], pts[i+1]
    path(out, opts("lux spectrum", "fill=" .. T.wlcolor(W, (a[1] + b[1]) / 2), "draw=" .. T.wlcolor(W, (a[1] + b[1]) / 2)),
      { q(a[1], 0), q(b[1], 0), q(b[1], b[2]), q(a[1], a[2]) }, true)
  end
  local t = {}
  for i, p in ipairs(pts) do t[i] = q(p[1], p[2]) end
  path(out, opts("lux reflectance curve"), t)
  path(out, opts("lux graph axis"), { q(400, top), q(400, 0), q(700, 0) })
  for l = 400, 700, 100 do
    path(out, opts("lux graph axis"), { q(l, 0), add(q(l, 0), { 0, -0.08 }) })
    node(out, opts("lux tick label", "below"), add(q(l, 0), { 0, -0.08 }), "$" .. l .. "$")
  end
  node(out, opts("lux tick label", "below"), add(q(550, 0), { 0, -0.42 }), "$\\lambda\\,/\\,\\mathrm{nm}$")
  local st = nice(top, 4)
  for i = 0, floor(top / st + 1e-6) do
    path(out, opts("lux graph axis"), { q(400, i * st), add(q(400, i * st), { -0.08, 0 }) })
    node(out, opts("lux tick label", "left"), add(q(400, i * st), { -0.08, 0 }), "$" .. N_(i * st * 100) .. "\\,\\%$")
  end
  node(out, opts("lux label", "above", "inner sep=2pt"), add(q(400, top), { 0, 0.12 }), "$R$")
end
function cmd.film.draw(W, e, out)
  local m, S = e.m, has(e.m, "show", "sketch")
  local h, w = num(m.height, 1.4), num(m.width, 6)
  if S.sketch then
    local function box(y1, y2, n, st) path(out, opts("lux medium", st, n > 1.01 and "" or "fill=none"), { e.p(-w / 2, y1), e.p(w / 2, y1), e.p(w / 2, y2), e.p(-w / 2, y2) }, true) end
    box(0, -h, e.n1, "lux film")
    if e.n2 > 1.01 then box(-h, -h - 1.2, e.n2, "lux substrate") end
    path(out, opts("lux surface"), { e.p(-w / 2, 0), e.p(w / 2, 0) })
    path(out, opts("lux surface"), { e.p(-w / 2, -h), e.p(w / 2, -h) })
    local a, b = rad(e.a), e.b
    local s = 2 * h * tan(b)
    local x = -s / 2 - 0.4
    local up, L = { sin(a), cos(a) }, 2.2
    local st = opts("lux ray", T.wlstyle(W, e.nm), e.rest)
    local A, M, B = e.p(x, 0), e.p(x + s / 2, -h), e.p(x + s, 0)
    local In = e.p(x - L * up[1], L * up[2])
    path(out, st, { In, A }); T.arrows(out, { In, A }, st, true)
    local r1, r2 = { A, add(A, up, L) }, { B, add(B, up, L - s * sin(a)) }
    path(out, st, r1); T.arrows(out, r1, st, 0.7)
    path(out, st, { A, M, B }); path(out, st, r2); T.arrows(out, r2, st, 0.7)
    local c = O.snell(b, e.n1, e.n2)
    if c then
      local t = { M, add(M, { sin(c), -cos(c) }, min(1.3, 1 / max(0.3, cos(c)))) }
      path(out, opts("lux ray", T.wlstyle(W, e.nm), "opacity=0.5"), t); T.arrows(out, t, st, true)
    end
    if on(m.jumps, true) then
      for _, j in ipairs{ { e.j1, A, "above left" }, { e.j2, M, "below left" } } do
        if j[1] then
          out[#out+1] = "\\fill" .. opts("lux phase jump") .. " " .. P(j[2]) .. " circle[radius=0.07];"
          node(out, opts("lux label", j[3], "inner sep=2.5pt", "text=red!75!black"), j[2], "$\\pi$")
        end
      end
    end
    if on(m.labels, true) then
      node(out, opts("lux label", "above", "inner sep=2pt"), r1[2], "$1$"); node(out, opts("lux label", "above", "inner sep=2pt"), r2[2], "$2$")
      path(out, opts("lux dim"), { e.p(w / 2 - 0.35, 0), e.p(w / 2 - 0.35, -h) })
      node(out, opts("lux dim label", "fill=none", "left"), e.p(w / 2 - 0.35, -h / 2), text(m, "labels", 1, "$d$"))
      local function nn(y, i) node(out, opts("lux label", "right"), e.p(-w / 2, y), text(m, "labels", i + 2, "$n_" .. i .. "$")) end
      nn(0.3, 0); nn(-h / 2, 1); nn(-h - 0.35, 2)
    end
  end
  if S.spectrum then
    if S.sketch then filmspectrum(W, e, out, w / 2 + 1.6, -h - 0.6) else filmspectrum(W, e, out, -w / 2, 0) end
  end
end

cmd.filmcolors = { opts = set("n,above,below,angle,range,width,height,exposure,wavelength,white,axis,samples,curve") }
function cmd.filmcolors.build(W, m, args, rest)
  local e = start(W, m, args, "filmcolors", rest)
  e.white = on(m.white, m.wavelength == nil)
  local m1, m0, m2 = T.material(W, m.n or "1.33"), T.material(W, m.above or "air"), T.material(W, m.below or "air")
  local a = rad(num(m.angle, 0))
  e.lo, e.hi = 0, 1e-6
  local g = T.groups(m.range)
  if #g == 2 then e.lo, e.hi = length(g[1], "nm", 0), length(g[2], "nm", 1e-6) elseif m.range then e.hi = length(m.range, "nm", 1e-6) end
  function e.R(d, l) local s, p = O.film(m0.n(l), m1.n(l), m2.n(l), d, a, l * 1e-9) return (s + p) / 2 end
  local n1, l, mx = m1.n(550), 550, 0
  for i = 0, 60 do mx = max(mx, e.R(i / 60 * l * 1e-9 / 2, l)) end
  e.mx = mx
  e.values = { ["maximum reflectance"] = mx, ["quarter wave"] = e.nm / 4 / m1.n(e.nm) }
  return e
end
function cmd.filmcolors.draw(W, e, out)
  local m, w, h, n = e.m, num(e.m.width, 9), num(e.m.height, 1), floor(num(e.m.samples, 200))
  local col = light(W, e)
  for i = 0, n - 1 do
    local d = e.lo + (e.hi - e.lo) * (i + 0.5) / n
    path(out, opts(fillstyle(col(function(l) return e.R(d, l) / e.mx end))),
      { e.p(w * i / n, 0), e.p(min(w, w * (i + 1.2) / n), 0), e.p(min(w, w * (i + 1.2) / n), h), e.p(w * i / n, h) }, true)
  end
  if on(m.axis, true) then
    path(out, opts("lux graph axis"), { e.p(0, 0), e.p(w, 0) })
    local st = nice((e.hi - e.lo) * 1e9, 8)
    for i = ceil(e.lo * 1e9 / st - 1e-6), floor(e.hi * 1e9 / st + 1e-6) do
      local x = (i * st * 1e-9 - e.lo) / (e.hi - e.lo) * w
      path(out, opts("lux graph axis"), { e.p(x, 0), e.p(x, -0.08) })
      node(out, opts("lux tick label", "below"), e.p(x, -0.08), "$" .. N_(i * st) .. "$")
    end
    node(out, opts("lux tick label", "below"), e.p(w / 2, -0.42), "$d\\,/\\,\\mathrm{nm}$")
  end
  T.label(out, m, e.p(w / 2, h))
end

------------------------------------------------------------------------
-- Ringe: Newton und Interferometer
------------------------------------------------------------------------
local function rings(W, e, out, c, r, f, n)         -- f(l in m, q = 0..1)
  local col = light(W, e)
  for i = n, 1, -1 do
    out[#out+1] = "\\fill" .. opts(fillstyle(col(function(l) return f(l * 1e-9, (i - 0.5) / n) end))) .. " " .. P(c)
      .. " circle[radius=" .. f4(r * i / n) .. "];"
  end
  out[#out+1] = "\\path" .. opts("lux ring border") .. " " .. P(c) .. " circle[radius=" .. f4(r) .. "];"
end
cmd.newton = { opts = set("R,range,wavelength,white,size,show,transmitted,gap,resolution,exposure,labels") }
function cmd.newton.build(W, m, args, rest)
  local e = start(W, m, args, "newton", rest)
  e.R = length(m.R, "m", 1)
  local n = T.material(W, m.gap or "1").n(e.nm)
  local lam = e.nm * 1e-9 / n
  e.n = n
  e.max = length(m.range, "mm", sqrt((e.white and 7 or 12) * lam * e.R))   -- Radius des Ausschnitts
  e.trans = on(m.transmitted, false)
  for k = 1, 12 do e.values["dark " .. k], e.values["bright " .. k] = sqrt(k * lam * e.R) * 1e3, sqrt((k - 0.5) * lam * e.R) * 1e3 end
  e.values.range = e.max * 1e3
  return e
end
function cmd.newton.draw(W, e, out)
  local m, S, r = e.m, has(e.m, "show", "sketch,rings"), num(e.m.size, 2)
  if S.rings then
    rings(W, e, out, e.o, r, function(l, q)
      local v = sin(2 * pi * e.n * (q * e.max) ^ 2 / (2 * e.R) / l) ^ 2
      return e.trans and 1 - 0.15 * v or v
    end, floor(num(m.resolution, 200)))
    if on(m.labels, true) then
      local a, s = unitof(e.max)
      path(out, opts("lux dim"), { e.p(-r, -r - 0.25), e.p(r, -r - 0.25) })
      node(out, opts("lux dim label"), e.p(0, -r - 0.25), "$" .. N_(2 * e.max / a) .. un(s) .. "$")
    end
  end
  if S.sketch then                                 -- Linse auf Glasplatte, Woelbung uebertrieben
    local y = S.rings and r + 0.7 or 0
    local rr = 2.6 * r
    path(out, opts("lux glass"), { e.p(-1.15 * r, y - 0.35), e.p(1.15 * r, y - 0.35), e.p(1.15 * r, y), e.p(-1.15 * r, y) }, true)
    local a = deg(asin(1 / 2.6))
    local t = T.arcpts(e.p(0, y + rr), rr, 270 - a, 270 + a, 40)
    local top = y + rr - rr * cos(rad(a)) + 0.12
    t[#t+1] = e.p(r, top); t[#t+1] = e.p(-r, top)
    path(out, opts("lux glass"), t, true)
    for i = -2, 2 do
      local q = { e.p(i * 0.4 * r, top + 1), e.p(i * 0.4 * r, top + 0.05) }
      local st = e.white and opts("lux white ray") or opts("lux ray", T.wlstyle(W, e.nm))
      path(out, st, q); T.arrows(out, q, st, 0.6)
    end
  end
  T.label(out, m, e.p(0, S.sketch and (S.rings and r + 2.4 or 1.7) or r))
end

cmd.interferometer = { opts = set("type,difference,wavelength,white,size,arm,show,divergence,fringes,stripes,exposure,resolution,labels,moved") }
function cmd.interferometer.build(W, m, args, rest)
  local e = start(W, m, args, "interferometer", rest)
  e.ty = trim(tostring(m.type or "michelson"))
  if e.ty ~= "michelson" and e.ty ~= "mach-zehnder" then warn("\\luxInterferometer: type=" .. e.ty .. " unbekannt"); e.ty = "michelson" end
  e.d = length(m.difference, "um", e.ty == "michelson" and 1e-4 or 0)       -- Verschiebung des Spiegels bzw. Wegdifferenz
  e.D = e.ty == "michelson" and 2 * e.d or e.d
  e.th = num(m.divergence, 6)
  e.fr = trim(tostring(m.fringes or (e.ty == "michelson" and "rings" or "stripes")))
  local lam = e.nm * 1e-9
  e.values = { ["path difference"] = e.D * 1e6, ["order"] = e.D / lam, ["intensity"] = cos(pi * e.D / lam) ^ 2 }
  local a = num(m.arm, 2.2)
  e.arm = a
  T.setpt(W, e, "splitter", e.o)
  if e.ty == "michelson" then
    T.setpt(W, e, "mirror1", e.p(0, a)); T.setpt(W, e, "mirror2", e.p(a * 1.15, 0)); T.setpt(W, e, "screen", e.p(0, -a * 0.8)); T.setpt(W, e, "source", e.p(-a, 0))
  else
    T.setpt(W, e, "mirror1", e.p(0, a)); T.setpt(W, e, "mirror2", e.p(1.5 * a, 0)); T.setpt(W, e, "splitter2", e.p(1.5 * a, a))
    T.setpt(W, e, "screen", e.p(2.4 * a, a)); T.setpt(W, e, "source", e.p(-a, 0))
  end
  return e
end
function cmd.interferometer.draw(W, e, out)
  local m, S, a = e.m, has(e.m, "show", "setup,fringes"), e.arm
  local r = num(m.size, 1.1)
  local de = W.lang == "de"
  local lab = on(m.labels, true)
  local function mir(p, w)                          -- spiegelnde Seite zeigt in Richtung w
    local u, v = dir(w), dir(w + 90)
    path(out, opts("lux mirror"), { add(p, v, -0.5), add(p, v, 0.5) })
    for i = 0, 7 do
      local q = add(p, v, -0.5 + i / 7)
      path(out, opts("lux hatch"), { q, add(add(q, u, -0.13), v, -0.1) })
    end
  end
  local function bs(p, w)
    local v = dir(w)
    local nn = perp(v)
    path(out, opts("lux glass", "lux beam splitter"), { add(add(p, v, -0.55), nn, 0.05), add(add(p, v, 0.55), nn, 0.05), add(add(p, v, 0.55), nn, -0.05), add(add(p, v, -0.55), nn, -0.05) }, true)
  end
  local function ray(st, ...)
    local t = { ... }
    path(out, opts("lux ray", st, e.rest), t); T.arrows(out, t, opts("lux ray", st), true)
  end
  local scr
  if S.setup then
    local base = e.white and "lux white ray" or T.wlstyle(W, e.nm)
    if e.ty == "michelson" then
      local g = 0.05                                 -- Hin- und Rueckweg leicht versetzt
      local M1, M2 = e.p(0, a), e.p(1.15 * a, 0)
      ray(base, e.p(-a, 0), e.o)
      ray("lux arm 1", e.p(-g, 0), e.p(-g, a)); ray("lux arm 1", e.p(g, a), e.p(g, 0))
      ray("lux arm 2", e.p(0, g), e.p(1.15 * a, g)); ray("lux arm 2", e.p(1.15 * a, -g), e.p(0, -g))
      ray("lux arm 1", e.p(g, 0), e.p(g, -0.8 * a)); ray("lux arm 2", e.p(-g, 0), e.p(-g, -0.8 * a))
      mir(M1, 270); mir(M2, 180); bs(e.o, 45)
      path(out, opts("lux screen"), { e.p(-0.7, -0.8 * a), e.p(0.7, -0.8 * a) })
      if on(m.moved, true) then
        path(out, opts("lux dim"), { e.p(1.15 * a + 0.3, 0), e.p(1.15 * a + 0.95, 0) })
        if lab then node(out, opts("lux label", "above", "inner sep=2pt"), e.p(1.15 * a + 0.62, 0), "$\\Delta x$") end
      end
      if lab then
        node(out, opts("lux label", "above"), e.p(0, a + 0.12), "$S_1$"); node(out, opts("lux label", "below"), e.p(1.15 * a, -0.5), "$S_2$")
        node(out, opts("lux label", "right"), e.p(0.7, -0.8 * a), de and "Schirm" or "screen")
      end
      scr = e.p(1.15 * a + 1.6 + r, -0.1 * a)
    else
      local x = 1.5 * a
      local A, B, Cc, D = e.o, e.p(0, a), e.p(x, a), e.p(x, 0)
      ray(base, e.p(-a, 0), A)
      ray("lux arm 1", A, B); ray("lux arm 1", B, Cc); ray("lux arm 2", A, D); ray("lux arm 2", D, Cc)
      local g = 0.05
      ray("lux arm 1", add(Cc, { 0, g }), e.p(2.4 * a, a + g)); ray("lux arm 2", add(Cc, { 0, -g }), e.p(2.4 * a, a - g))
      ray("lux arm 1", add(Cc, { -g, 0 }), e.p(x - g, a + 1)); ray("lux arm 2", add(Cc, { g, 0 }), e.p(x + g, a + 1))
      mir(B, -45); mir(D, 135); bs(A, 45); bs(Cc, 45)
      path(out, opts("lux screen"), { e.p(2.4 * a, a - 0.7), e.p(2.4 * a, a + 0.7) })
      if e.d ~= 0 then                               -- Probe im unteren Arm
        path(out, opts("lux glass"), { e.p(0.55 * x, -0.25), e.p(0.8 * x, -0.25), e.p(0.8 * x, 0.25), e.p(0.55 * x, 0.25) }, true)
      end
      if lab then
        node(out, opts("lux label", "above left"), B, "$S_1$"); node(out, opts("lux label", "below right"), D, "$S_2$")
        node(out, opts("lux label", "above"), e.p(2.4 * a, a + 0.7), de and "Schirm" or "screen")
      end
      scr = e.p(2.4 * a + 0.6 + r, a - r + 0.7)
    end
    local s = e.p(-a, 0)
    path(out, opts("lux laser"), { add(s, { -1.1, -0.22 }), add(s, { 0, -0.22 }), add(s, { 0, 0.22 }), add(s, { -1.1, 0.22 }) }, true)
    if lab then node(out, opts("lux label"), add(s, { -0.55, 0 }), e.white and (de and "Lampe" or "lamp") or "Laser") end
  else scr = e.o end
  if S.fringes then
    if e.fr == "rings" then
      rings(W, e, out, scr, r, function(l, q) return cos(pi * e.D * cos(rad(e.th * q)) / l) ^ 2 end, floor(num(m.resolution, 160)))
    else
      local n, col, k = floor(num(m.resolution, 160)), light(W, e), num(m.stripes, 7)
      out[#out+1] = "\\begin{scope}\\clip " .. P(scr) .. " circle[radius=" .. f4(r) .. "];"
      for i = 0, n - 1 do
        local x = -1 + 2 * (i + 0.5) / n
        path(out, opts(fillstyle(col(function(l) return cos(pi * (e.D + x * k / 2 * e.nm * 1e-9) / (l * 1e-9)) ^ 2 end))),
          { add(scr, { r * (-1 + 2 * i / n), -r }), add(scr, { r * (-1 + 2 * (i + 1.2) / n), -r }), add(scr, { r * (-1 + 2 * (i + 1.2) / n), r }), add(scr, { r * (-1 + 2 * i / n), r }) }, true)
      end
      out[#out+1] = "\\end{scope}"
      out[#out+1] = "\\path" .. opts("lux ring border") .. " " .. P(scr) .. " circle[radius=" .. f4(r) .. "];"
    end
  end
  T.label(out, m, e.p(0, e.arm + 0.4))
end

------------------------------------------------------------------------
-- Formeln fuer \luxCalc
------------------------------------------------------------------------
local q = T.calcs
local function gap(m) return m.lines and 1e-3 / num(m.lines, 600) or length(m.spacing, "mm", 2e-4) end
q["diffraction angle"] = function(m, nm)
  local b = O.grating(num(m.order, 1), gap(m), nm * 1e-9, rad(num(m.angle, 0))); return b and deg(b) end
q["fringe spacing"] = function(m, nm) return nm * 1e-9 * length(m.distance, "m", 1) / gap(m) * 1e3 end
q["slit minimum"] = function(m, nm)
  local s = num(m.order, 1) * nm * 1e-9 / length(m.width, "mm", 1e-4); return s <= 1 and deg(asin(s)) or nil end
q["airy angle"] = function(m, nm) return deg(asin(min(1, O.airy1 * nm * 1e-9 / length(m.aperture, "mm", 1e-3)))) end
q["film reflectance"] = function(m, nm)
  local function n(v, d) local x = O.material(v or d) return x and x.n(nm) or 1 end
  local s, p = O.film(n(m.above, "air"), n(m.n, "1.33"), n(m.below, "air"), length(m.thickness, "nm", 4e-7), rad(num(m.angle, 0)), nm * 1e-9)
  return (s + p) / 2 end
q["quarter wave"] = function(m, nm) local x = O.material(m.n or "1.38") return x and nm / 4 / x.n(nm) end
end
