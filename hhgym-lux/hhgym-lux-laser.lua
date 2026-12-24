-- hhgym-lux-laser.lua -- Bibliothek laser: Gaussstrahl, Resonator, Moden
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Eintraege T.cmd.<name> wie in hhgym-lux.lua, Kennwerte in e.values. Formeln in hhgym-base-laser.
-- Laengen mit Einheit (T.length); laengs und quer wird verschieden stark vergroessert.
return function(T)
local K, C = T.K, T.C
local LA = require("hhgym-base-laser")
local NU = require("hhgym-base-num")
local cmd, set, num, on, list, warn = T.cmd, T.set, T.num, T.on, T.list, T.warn
local U = T.out
local path, opts, node, f4, P = U.path, U.opts, U.node, U.f4, U.P
local abs, sqrt, max, min, huge = math.abs, math.sqrt, math.max, math.min, math.huge
local deg, atan, exp, pi, floor, ceil = math.deg, math.atan, math.exp, math.pi, math.floor, math.ceil
local trim, length = K.trim, T.length

local function word(W, de, en) return W.lang == "de" and de or en end
local function text(m, key, i, default)
  local g = type(m[key]) == "string" and T.groups(m[key]) or {}
  return g[i] or default
end
local function N_(x, p) return "\\pgfmathprintnumber[fixed,precision=" .. (p or 2) .. "]{" .. K.fmt(x, 6) .. "}" end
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
local function nice(w, n)
  local q = w / n
  local p = 10 ^ floor(math.log(q, 10))
  for _, f in ipairs{ 1, 2, 5, 10 } do if f * p >= q * 0.999 then return f * p end end
end
local function unitof(x)                           -- passende Einheit fuer eine Laenge in m
  if x >= 0.9995 then return 1, "\\mathrm m" elseif x >= 0.0095 then return 1e-2, "\\mathrm{cm}"
  elseif x >= 0.95e-3 then return 1e-3, "\\mathrm{mm}" elseif x >= 0.95e-6 then return 1e-6, "\\text{\\textmu}\\mathrm m" end
  return 1e-9, "\\mathrm{nm}"
end
local function Q(x, p) local a, u = unitof(abs(x)) return N_(x / a, p) .. "\\," .. u end
local function unitcode(v, d)                      -- Einheit einer Messspalte
  return ({ m = 1, cm = 1e-2, mm = 1e-3, um = 1e-6, nm = 1e-9 })[trim(tostring(v or d))] or 1
end
local function dots(out, st, ps) for _, p in ipairs(ps) do out[#out+1] = "\\path" .. st .. " " .. P(p) .. " circle[radius=0.045];" end end

------------------------------------------------------------------------
-- Gaussstrahl
------------------------------------------------------------------------
cmd.gaussbeam = { opts = set("wavelength,waist,waist position,quality,lenses,range,length,height,labels,rayleigh,"
  .. "divergence,fronts,profiles,axis,fill,data,data column,data unit,radius unit,fit,filehash") }
function cmd.gaussbeam.build(W, m, args, rest)
  local e = start(W, m, args, "gaussbeam", rest)
  local lam = e.nm * 1e-9
  local lenses = {}
  local g = m.lenses and T.groups(m.lenses) or {}
  for i = 1, #g, 2 do lenses[#lenses+1] = { length(g[i], "cm", 0), length(g[i+1], "cm", 0.1) } end
  local w0, z0, M2 = length(m.waist, "mm", 5e-4), length(m["waist position"], "cm", 0), num(m.quality, 1)
  if m.data then
    local x, y = T.readdata(m, "cm")
    if x then
      local k = unitcode(m["radius unit"], "mm")
      for i = 1, #y do y[i] = y[i] * k end
      e.data = { x, y }
      if on(m.fit, true) and #x >= 4 then           -- w^2 = w0^2 + (z - z0)^2 theta^2
        local best, at = huge, 1
        for i = 1, #y do if y[i] < best then best, at = y[i], i end end
        local far = abs(x[#x] - x[at]) > abs(x[1] - x[at]) and #x or 1
        local th = y[far] / max(1e-12, abs(x[far] - x[at]))
        local xs, s = {}, abs(x[far] - x[at])
        for i = 1, #x do xs[i] = x[i] / s end
        local ys = {}
        for i = 1, #y do ys[i] = y[i] / best end
        local r = NU.lmfit(function(z, p) return sqrt(p[1] ^ 2 + (p[3] * (z - p[2])) ^ 2) end, xs, ys, nil,
          { 1, x[at] / s, th * s / best }, { hfloor = 1e-3 })
        w0, z0 = abs(r.p[1]) * best, r.p[2] * s
        local t = abs(r.p[3]) * best / s
        M2 = pi * w0 * t / lam
        e.values["quality error"] = M2 * sqrt((r.sp[1] / r.p[1]) ^ 2 + (r.sp[3] / r.p[3]) ^ 2)
      end
    end
  end
  local B = LA.beam{ lam = lam, w0 = w0, z0 = z0, M2 = M2, lenses = lenses }
  e.B, e.lenses = B, lenses
  local s1, sn = B.seg[1], B.seg[#B.seg]
  local a, b
  if m.range then
    local r = T.groups(m.range)
    a, b = length(r[1], "cm", -1), length(r[2], "cm", 1)
  elseif e.data then
    local x = e.data[1]
    a, b = x[1] - 0.05 * (x[#x] - x[1]), x[#x] + 0.05 * (x[#x] - x[1])
  elseif #lenses > 0 then
    a = min(s1.z0, lenses[1][1]) - 0.25 * abs(lenses[1][1] - s1.z0)
    if a >= lenses[1][1] then a = lenses[1][1] - abs(lenses[1][2]) end
    b = sn.z0 > sn.a and sn.z0 + min(3 * sn.zR, sn.z0 - sn.a) or sn.a + abs(sn.f)
  else a, b = s1.z0 - 2.5 * s1.zR, s1.z0 + 2.5 * s1.zR end
  if b <= a then b = a + 1 end
  e.a, e.b, e.L, e.H = a, b, num(m.length, 9), num(m.height, 2.6)
  local wm = 0
  for i = 0, 400 do wm = max(wm, B.w(a + (b - a) * i / 400)) end
  if e.data then for _, y in ipairs(e.data[2]) do wm = max(wm, y) end end
  e.sx, e.sy, e.wm = e.L / (b - a), e.H / 2 / wm, wm
  e.X = function(z) return (z - a) * e.sx end
  local v = e.values
  for i, s in ipairs(B.seg) do
    local k = i == 1 and "" or " " .. (i - 1)
    v["waist" .. k], v["waist position" .. k], v["rayleigh length" .. k] = s.w0 * 1e3, s.z0 * 1e2, s.zR * 1e2
    v["divergence" .. k] = M2 * lam / (pi * s.w0) * 1e3
    T.setpt(W, e, "waist" .. (i == 1 and "" or i - 1), e.p(e.X(s.z0)))
  end
  v.quality = M2
  setmetatable(v, { __index = function(_, key)      -- radius <z in cm>
    local z = tostring(key):match("^radius ([%-%d%.]+)$")
    if z and tonumber(z) then return B.w(tonumber(z) / 100) * 1e3 end
  end })
  T.setpt(W, e, "start", e.p(0)); T.setpt(W, e, "end", e.p(e.L))
  return e
end
function cmd.gaussbeam.draw(W, e, out)
  local m, B, X = e.m, e.B, e.X
  local col = T.wlcolor(W, e.nm)
  local zs = {}
  for i = 0, 200 do zs[#zs+1] = e.a + (e.b - e.a) * i / 200 end
  for _, s in ipairs(B.seg) do                       -- Taillen und Linsen genau treffen
    for _, q in ipairs{ s.z0, s.a } do if q > e.a and q < e.b then zs[#zs+1] = q end end
    if s.zR * e.sx < 0.3 then for j = -12, 12 do local q = s.z0 + j / 3 * s.zR; if q > max(e.a, s.a) and q < min(e.b, s.b) then zs[#zs+1] = q end end end
  end
  table.sort(zs)
  local function outline(k)
    local up, lo = {}, {}
    for i, z in ipairs(zs) do
      local w = B.w(z) * e.sy * k
      up[i], lo[#zs - i + 1] = e.p(X(z), w), e.p(X(z), -w)
    end
    return up, lo
  end
  if on(m.fill, true) then                           -- innen heller: Anteile der Gausskurve
    for _, k in ipairs{ 1, 0.8, 0.6, 0.4, 0.2 } do
      local a, b = outline(k)
      for _, q in ipairs(b) do a[#a+1] = q end
      path(out, opts("lux gauss fill", "fill=" .. col, e.rest), a, true)
    end
  end
  path(out, opts("lux axis"), { e.p(-0.2), e.p(e.L + 0.2) })
  local up, lo = outline(1)
  path(out, opts("lux gauss edge", T.wlstyle(W, e.nm), e.rest), up); path(out, opts("lux gauss edge", T.wlstyle(W, e.nm), e.rest), lo)
  if m.fronts then                                   -- Wellenfronten, Kruemmung im Zeichenmassstab
    local n = floor(num(m.fronts, 9))
    for i = 1, n do
      local z = e.a + (e.b - e.a) * (i - 0.5) / n
      local w, R = B.w(z), B.R(z)
      local t = {}
      for j = -8, 8 do
        local y = w * j / 8
        t[#t+1] = e.p(X(z) - (R == huge and 0 or y * y / (2 * R) * e.sy * e.sy / e.sx), y * e.sy)
      end
      path(out, opts("lux wavefront"), t)
    end
  end
  for i, l in ipairs(e.lenses) do
    local L = T.part(W, e, "lens", "name=" .. e.name .. "-L" .. i .. ",f=" .. (l[2] > 0 and 3 or -3) .. ",height="
      .. f4(max(2.6 * B.w(l[1]) * e.sy, 0.9)), { P(e.p(X(l[1]))) })
    cmd.lens.draw(W, L, out)
  end
  local lab = on(m.labels, true)
  if on(m.divergence, false) then
    local s = B.seg[#B.seg]
    local th = B.M2 * B.lam / (pi * s.w0)
    local zz = e.b
    for _, q in ipairs{ 1, -1 } do path(out, opts("lux asymptote"), { e.p(X(max(s.z0, e.a))), e.p(X(zz), q * th * (zz - s.z0) * e.sy) }) end
    if lab then
      local x0, r = X(s.z0), min(2.2, 0.55 * (X(zz) - X(s.z0)))
      local w = deg(atan(th * e.sy / e.sx))
      path(out, opts("lux angle"), T.arcpts(e.p(x0), r, 0, w))
      node(out, opts("lux tick label", "lux backed", "right"), e.p(x0 + r + 0.05, r * math.tan(math.rad(w / 2))), text(m, "labels", 3, "$\\theta$"))
    end
  end
  if on(m.rayleigh, false) then
    for i, s in ipairs(B.seg) do
      local x0, x1 = X(s.z0), X(s.z0 + s.zR)
      if s.z0 > max(e.a, s.a) and s.z0 < min(e.b, s.b) then
        local h = B.w(s.z0) * e.sy
        path(out, opts("lux dim"), { e.p(x0, 0), e.p(x0, h) })
        if lab then node(out, opts("lux tick label", "above"), e.p(x0, h), text(m, "labels", 1, i == 1 and "$w_0$" or "$w_0'$")) end
        if s.z0 + s.zR <= min(e.b, s.b) and x1 - x0 > 0.25 then
          local y = -e.H / 2 - 0.25
          path(out, opts("lux dim line"), { e.p(x0, 0), e.p(x0, y - 0.08) })
          path(out, opts("lux dim line"), { e.p(x1, B.w(s.z0 + s.zR) * e.sy), e.p(x1, y - 0.08) })
          path(out, opts("lux dim"), { e.p(x0, y), e.p(x1, y) })
          if lab then node(out, opts("lux tick label", "below"), e.p((x0 + x1) / 2, y), text(m, "labels", 2, i == 1 and "$z_R$" or "$z_R'$")) end
        end
      end
    end
  end
  for _, z in ipairs(list(m.profiles)) do            -- Querprofil an einer Stelle
    z = length(z, "cm", 0)
    local w, t = B.w(z), {}
    local h = min(1, 0.8 * B.seg[1].w0 / w * 1.6)
    for j = -20, 20 do local y = j / 20 * 1.8; t[#t+1] = e.p(X(z) + h * exp(-2 * y * y), y * w * e.sy) end
    path(out, opts("lux gauss profile base"), { t[1], t[#t] })
    path(out, opts("lux gauss profile"), t)
  end
  if on(m.axis, false) or e.data then
    local a, u = unitof(max(abs(e.a), abs(e.b)))
    local y = -e.H / 2 - (on(m.rayleigh, false) and 0.85 or 0.25)
    path(out, opts("lux graph axis"), { e.p(0, y), e.p(e.L, y) })
    local st = nice((e.b - e.a) / a, 6)
    for i = ceil(e.a / a / st - 1e-6), floor(e.b / a / st + 1e-6) do
      local x = X(i * st * a)
      path(out, opts("lux graph axis"), { e.p(x, y), e.p(x, y - 0.08) })
      node(out, opts("lux tick label", "below"), e.p(x, y - 0.08), "$" .. N_(i * st) .. "$")
    end
    node(out, opts("lux tick label", "right"), e.p(e.L + 0.05, y - 0.22), "$z\\,/\\," .. u .. "$")
    local q = nice(e.wm, 2)
    local b, v = unitof(e.wm)
    path(out, opts("lux graph axis"), { e.p(-0.25, -e.H / 2), e.p(-0.25, e.H / 2) })
    for i = -floor(e.wm / q + 1e-6), floor(e.wm / q + 1e-6) do
      path(out, opts("lux graph axis"), { e.p(-0.25, i * q * e.sy), e.p(-0.33, i * q * e.sy) })
      node(out, opts("lux tick label", "left"), e.p(-0.33, i * q * e.sy), "$" .. N_(abs(i * q / b)) .. "$")
    end
    node(out, opts("lux tick label", "above"), e.p(-0.35, e.H / 2), "$w\\,/\\," .. v .. "$")
  end
  if e.data then
    local t = {}
    for i, z in ipairs(e.data[1]) do
      if z >= e.a and z <= e.b then t[#t+1] = e.p(X(z), e.data[2][i] * e.sy); t[#t+1] = e.p(X(z), -e.data[2][i] * e.sy) end
    end
    dots(out, opts("lux data"), t)
  end
  T.label(out, m, e.p(e.L / 2, e.H / 2))
end

------------------------------------------------------------------------
-- Querprofil, auch aus Messwerten
------------------------------------------------------------------------
cmd.beamprofile = { opts = set("waist,wavelength,width,height,range,data,data column,data unit,fit,labels,axis,filehash") }
function cmd.beamprofile.build(W, m, args, rest)
  local e = start(W, m, args, "beamprofile", rest)
  local w, c, A, B = length(m.waist, "mm", 5e-4), 0, 1, 0
  if m.data then
    local x, y = T.readdata(m, "mm")
    if x then
      e.data = { x, y }
      local hi, lo = -huge, huge
      for _, q in ipairs(y) do hi, lo = max(hi, q), min(lo, q) end
      e.hi = hi
      if on(m.fit, true) and #x >= 5 then
        local s0, s1, s2 = 0, 0, 0                    -- Startwerte aus den Momenten
        for i, q in ipairs(y) do local v = max(0, q - lo - 0.1 * (hi - lo)); s0, s1, s2 = s0 + v, s1 + v * x[i], s2 + v * x[i] ^ 2 end
        local mu = s1 / s0
        local s = 2 * sqrt(max(1e-30, s2 / s0 - mu * mu))
        local xs, ys = {}, {}
        for i = 1, #x do xs[i], ys[i] = (x[i] - mu) / s, (y[i] - lo) / (hi - lo) end
        local r = NU.lmfit(function(q, p) return p[1] * exp(-2 * ((q - p[2]) / p[3]) ^ 2) + p[4] end, xs, ys, nil,
          { 1, 0, 1, 0 }, { hfloor = 1e-3 })
        w, c, A, B = abs(r.p[3]) * s, mu + r.p[2] * s, r.p[1] * (hi - lo), lo + r.p[4] * (hi - lo)
        e.values["radius error"] = r.sp[3] * s * 1e3
        e.fit = true
      end
    end
  end
  e.w, e.c, e.A, e.B0 = w, c, A, B
  e.values.radius, e.values.center, e.values.fwhm = w * 1e3, c * 1e3, w * sqrt(2 * math.log(2)) * 1e3
  local R = m.range and length(m.range, "mm", 4 * w) / 2 or 2 * w
  e.lo, e.hix = c - R, c + R
  if e.data and not m.range then e.lo, e.hix = e.data[1][1], e.data[1][#e.data[1]] end
  return e
end
function cmd.beamprofile.draw(W, e, out)
  local m = e.m
  local w, h = num(m.width, 6), num(m.height, 3)
  local top = max(e.A + e.B0, e.hi or 0) * 1.05
  local X = function(x) return (x - e.lo) / (e.hix - e.lo) * w end
  local Y = function(y) return max(-0.1, y / top * h) end
  local lab = on(m.labels, true)
  if not e.data or on(m.fit, true) then
    local t = {}
    for i = 0, 100 do local x = e.lo + (e.hix - e.lo) * i / 100; t[#t+1] = e.p(X(x), Y(e.A * exp(-2 * ((x - e.c) / e.w) ^ 2) + e.B0)) end
    local q = { e.p(0, 0), e.p(w, 0) }
    local f = {}
    for i, p in ipairs(t) do f[i] = p end
    f[#f+1] = q[2]; f[#f+1] = q[1]
    path(out, opts("lux gauss fill", "fill=" .. T.wlcolor(W, e.nm)), f, true)
    path(out, opts("lux gauss edge", T.wlstyle(W, e.nm), e.rest), t)
    if lab then                                      -- Strahlradius beim 1/e^2-Fachen
      local y = Y(e.A * exp(-2) + e.B0)
      path(out, opts("lux dim"), { e.p(X(e.c), y), e.p(X(e.c + e.w), y) })
      node(out, opts("lux tick label", "above"), e.p(X(e.c + e.w / 2), y), text(m, "labels", 1, "$w$"))
    end
  end
  path(out, opts("lux graph axis"), { e.p(0, 0), e.p(w, 0) })
  path(out, opts("lux graph axis"), { e.p(0, 0), e.p(0, h) })
  if lab then node(out, opts("lux tick label", "above"), e.p(0, h), text(m, "labels", 2, "$I$")) end
  if on(m.axis, true) then
    local a, u = unitof(max(abs(e.lo), abs(e.hix)))
    local st = nice((e.hix - e.lo) / a, 6)
    for i = ceil(e.lo / a / st - 1e-6), floor(e.hix / a / st + 1e-6) do
      local x = X(i * st * a)
      path(out, opts("lux graph axis"), { e.p(x, 0), e.p(x, -0.08) })
      node(out, opts("lux tick label", "below"), e.p(x, -0.08), "$" .. N_(i * st) .. "$")
    end
    node(out, opts("lux tick label", "right"), e.p(w + 0.05, -0.22), "$x\\,/\\," .. u .. "$")
  end
  if e.data then
    local t = {}
    for i, x in ipairs(e.data[1]) do if x >= e.lo and x <= e.hix then t[#t+1] = e.p(X(x), Y(e.data[2][i])) end end
    dots(out, opts("lux data"), t)
  end
  T.label(out, m, e.p(w / 2, h))
end

------------------------------------------------------------------------
-- Resonator
------------------------------------------------------------------------
cmd.resonator = { opts = set("R1,R2,L,wavelength,length,height,mirror height,mode,rays,start,medium,output,labels,index") }
function cmd.resonator.build(W, m, args, rest)
  local e = start(W, m, args, "resonator", rest)
  local function R(v, d)
    if v == nil then return d end
    local s = trim(K.stripbraces(tostring(v)))
    if s == "inf" or s == "plane" or s == "flat" or s == "0" then return huge end
    return length(s, "cm", d)
  end
  local L = length(m.L, "cm", 0.3)
  e.R1, e.R2 = R(m.R1, huge), R(m.R2, 0.6)
  local r = LA.resonator(L, e.R1, e.R2, e.nm * 1e-9)
  e.r, e.L, e.l = r, L, num(m.length, 7)
  local v = e.values
  v.g1, v.g2 = r.g1, r.g2
  v.stable = r.stable and { "stabil", "stable" } or { "instabil", "unstable" }
  if r.w0 then
    v.waist, v["waist position"], v["rayleigh length"] = r.w0 * 1e3, r.z0 * 1e2, r.zR * 1e2
    v["radius 1"], v["radius 2"] = r.w1 * 1e3, r.w2 * 1e3
  end
  v["mode spacing"] = 299792458 / (2 * num(m.index, 1) * L) / 1e6              -- MHz
  v["mode number"] = floor(2 * num(m.index, 1) * L / (e.nm * 1e-9) + 0.5)
  T.setpt(W, e, "M1", e.o); T.setpt(W, e, "M2", e.p(e.l))
  return e
end
function cmd.resonator.draw(W, e, out)
  local m, r, l = e.m, e.r, e.l
  local s = l / e.L                                 -- cm Zeichnung je m
  local H = num(m.height, 1.4) / 2                  -- groesster gezeichneter Strahlradius
  local mh = num(m["mirror height"], 2.4)
  local lab = on(m.labels, true)
  path(out, opts("lux axis"), { e.p(-0.6), e.p(l + num(m.output, 1.5) + 0.2) })
  if m.medium then
    local g = T.groups(m.medium)
    local a, b = num(g[1], 0.3), num(g[2], 0.7)
    local h = max(H + 0.12, 0.4)
    path(out, opts("lux gain medium"), { e.p(a * l, -h), e.p(b * l, -h), e.p(b * l, h), e.p(a * l, h) }, true)
    if g[3] then node(out, opts("lux tick label", "below"), e.p((a + b) / 2 * l, -h), g[3]) end
  end
  if on(m.mode, r.stable) and r.w0 then
    local k = H / max(r.w1, r.w2)
    local up, lo = {}, {}
    local x1 = l + num(m.output, 1.5)
    for i = 0, 100 do
      local x = x1 * i / 100
      local w = k * r.w0 * sqrt(1 + ((x / s - r.z0) / r.zR) ^ 2)
      up[#up+1] = e.p(x, w); table.insert(lo, 1, e.p(x, -w))
    end
    local f = {}
    for _, p in ipairs(up) do f[#f+1] = p end
    for _, p in ipairs(lo) do f[#f+1] = p end
    path(out, opts("lux gauss fill", "lux resonator mode", "fill=" .. T.wlcolor(W, e.nm), e.rest), f, true)
    path(out, opts("lux gauss edge", T.wlstyle(W, e.nm), e.rest), up); path(out, opts("lux gauss edge", T.wlstyle(W, e.nm), e.rest), lo)
    if lab and r.z0 >= 0 and r.z0 <= e.L and l > 1 then
      local x, w = r.z0 * s, k * r.w0
      path(out, opts("lux dim"), { e.p(x, 0), e.p(x, w) })
      node(out, opts("lux tick label", x < 0.3 and "above right" or "above"), e.p(x, w), text(m, "labels", 3, "$w_0$"))
    end
  end
  if m.rays then                                     -- achsnaher Strahl, hin und her gespiegelt
    local n = floor(num(m.rays, 8))
    local y, u = num(m.start, r.stable and 0.6 or 0.12), 0
    local t = { e.p(0, y) }
    for i = 1, n do
      y = y + u * l
      local x = i % 2 == 1 and l or 0
      if abs(y) > mh / 2 then                        -- am Spiegel vorbei
        local y0 = y - u * l
        local q = (mh / 2 * (y > 0 and 1 or -1) - y0) / (y - y0)
        q = max(1, q)
        t[#t+1] = e.p(x + (x == l and 0.9 or -0.9), y + u * 0.9)
        break
      end
      t[#t+1] = e.p(x, y)
      local R = i % 2 == 1 and e.R2 or e.R1
      u = u - (R == huge and 0 or 2 * y / (R * s))
    end
    path(out, opts("lux ray", "lux resonator ray", T.wlstyle(W, e.nm)), t)
    T.arrows(out, t, opts("lux ray", "lux resonator ray", T.wlstyle(W, e.nm)), 0.4)
  end
  for i, q in ipairs{ { 0, e.R1, 180 }, { l, e.R2, 0 } } do
    local R = q[2] == huge and huge or q[2] * s
    local h = R == huge and mh or min(mh, 1.6 * abs(R))
    local M = T.part(W, e, "mirror", "name=" .. e.name .. "-m" .. i .. ",height=" .. f4(h) .. ",angle=" .. q[3]
      .. (R == huge and ",type=plane" or ",R=" .. f4(abs(R)) .. ",type=" .. (R > 0 and "concave" or "convex")), { P(e.p(q[1])) })
    cmd.mirror.draw(W, M, out)
    if lab then
      local a = q[2] == huge and "\\infty" or Q(q[2], 1)
      node(out, opts("lux tick label", "above"), e.p(q[1], mh / 2 + 0.1), text(m, "labels", i, "$R_" .. i .. "=" .. a .. "$"))
    end
  end
  if lab then
    path(out, opts("lux dim"), { e.p(0, -mh / 2 - 0.3), e.p(l, -mh / 2 - 0.3) })
    node(out, opts("lux dim label"), e.p(l / 2, -mh / 2 - 0.3), text(m, "labels", 4, "$L=" .. Q(e.L, 1) .. "$"))
  end
  T.label(out, m, e.p(l / 2, mh / 2))
end

cmd.stability = { opts = set("width,range,points,labels,types") }
function cmd.stability.build(W, m, args, rest)
  local e = start(W, m, args, "stability", rest)
  e.pts = {}
  for _, s in ipairs(list(m.points)) do
    local g = T.groups(s)
    if #g == 1 then g = T.groups(g[1]) end
    if #g >= 2 then e.pts[#e.pts+1] = { num(g[1], 0), num(g[2], 0), g[3] }
    else                                            -- Name eines Resonators, wahlweise Name=Text
      local n, l = trim(s):match("^(.-)%s*=%s*(.*)$")
      local r = W.ent[n or trim(s)]
      if r and r.kind == "resonator" then e.pts[#e.pts+1] = { r.r.g1, r.r.g2, l and K.stripbraces(l) or r.name }
      else warn("\\luxStability: Resonator '" .. trim(s) .. "' unbekannt") end
    end
  end
  return e
end
function cmd.stability.draw(W, e, out)
  local m, r = e.m, num(e.m.range, 2.6)
  local a = num(m.width, 6) / 2 / r                  -- cm je Einheit, Ursprung in der Mitte
  local function q(x, y) return e.p(x * a, y * a) end
  for _, s in ipairs{ 1, -1 } do
    local t = { q(0, 0), q(s * r, 0) }
    local lo = 1 / r
    for i = 0, 40 do local x = r * (lo / r) ^ (i / 40); t[#t+1] = q(s * x, s * min(r, 1 / x)) end
    t[#t+1] = q(0, s * r)
    path(out, opts("lux stable region"), t, true)
    local b = {}
    for i = 0, 40 do local x = r * (lo / r) ^ (i / 40); b[#b+1] = q(s * x, s / x) end
    path(out, opts("lux stability border"), b)
  end
  path(out, opts("lux graph axis", "lux graph arrow"), { q(-r, 0), q(r + 0.15, 0) })
  path(out, opts("lux graph axis", "lux graph arrow"), { q(0, -r), q(0, r + 0.15) })
  node(out, opts("lux tick label", "right"), q(r + 0.15, 0), "$g_1$")
  node(out, opts("lux tick label", "above"), q(0, r + 0.15), "$g_2$")
  for i = -floor(r), floor(r) do
    if i ~= 0 then
      path(out, opts("lux graph axis"), { q(i, 0), { q(i, 0)[1], q(i, 0)[2] - 0.08 } })
      node(out, opts("lux tick label", "below"), { q(i, 0)[1], q(i, 0)[2] - 0.08 }, "$" .. i .. "$")
      path(out, opts("lux graph axis"), { q(0, i), { q(0, i)[1] - 0.08, q(0, i)[2] } })
      node(out, opts("lux tick label", "left"), { q(0, i)[1] - 0.08, q(0, i)[2] }, "$" .. i .. "$")
    end
  end
  if on(m.types, true) then
    for i, t in ipairs{ { 1, 1, word(W, "eben", "planar"), "above right" }, { 0, 0, word(W, "konfokal", "confocal"), "above left" },
      { -1, -1, word(W, "konzentrisch", "concentric"), "below left" } } do
      out[#out+1] = "\\path" .. opts("lux stability type") .. " " .. P(q(t[1], t[2])) .. " circle[radius=0.06];"
      if on(m.labels, true) then node(out, opts("lux tick label", t[4]), q(t[1], t[2]), text(m, "labels", i, t[3])) end
    end
  end
  for _, t in ipairs(e.pts) do
    if abs(t[1]) > r or abs(t[2]) > r then warn("\\luxStability: Punkt liegt ausserhalb, range vergroessern") else
      out[#out+1] = "\\path" .. opts("lux stability point") .. " " .. P(q(t[1], t[2])) .. " circle[radius=0.07];"
      if t[3] then node(out, opts("lux tick label", "lux stability label", "right=2pt"), q(t[1], t[2]), t[3]) end
    end
  end
  T.label(out, m, q(0, r + 0.5))
end

------------------------------------------------------------------------
-- Transversale Moden (Bild), longitudinale Moden, Niveauschema
------------------------------------------------------------------------
cmd.lasermode = { opts = set("type,modes,size,spacing,wavelength,petals,labels,columns,resolution,exposure,frame") }
function cmd.lasermode.build(W, m, args, rest)
  local e = start(W, m, args, "lasermode", rest)
  e.ty = trim(tostring(m.type or "hermite"))
  if e.ty ~= "hermite" and e.ty ~= "laguerre" then warn("\\luxLaserMode: type=" .. e.ty .. " unbekannt"); e.ty = "hermite" end
  e.modes = {}
  for _, s in ipairs(list(m.modes or "0 0")) do
    local a, b = trim(s):match("^(%d+)%s+(%d+)$")
    if a then e.modes[#e.modes+1] = { tonumber(a), tonumber(b) } else warn("\\luxLaserMode: Mode '" .. s .. "' (zwei Zahlen mit Leerzeichen)") end
  end
  if #e.modes == 0 then e.modes[1] = { 0, 0 } end
  return e
end
function cmd.lasermode.draw(W, e, out)
  local m = e.m
  local PNG = require("hhgym-base-png")
  local a, gap = num(m.size, 2), num(m.spacing, 0.2)
  local n = #e.modes
  local col = min(n, floor(num(m.columns, n)))
  local res = floor(a * num(m.resolution, 60) + 0.5)
  local R, G, B = W.rgb(e.nm)
  if W.flags.bw then R, G, B = 1, 1, 1 end
  local ex, byte, char = num(m.exposure, 1), PNG.byte, string.char
  -- gemeinsamer Massstab: der groesste Mode fuellt sein Feld
  local fs, rm = {}, 0
  for i, q in ipairs(e.modes) do
    local f, r
    if e.ty == "hermite" then f, r = LA.hermite(q[1], q[2]) else f, r = LA.laguerre(q[1], q[2], on(m.petals, false)) end
    fs[i], rm = f, max(rm, r)
  end
  local lab = on(m.labels, true)
  local dy = a + (lab and 0.55 or gap)
  local rowsn = ceil(n / col)
  local base = (W.flags.outfile or "lux.tex"):gsub("%.tex$", "")
  for i, f in ipairs(fs) do
    local I, mx = {}, 0
    for j = 1, res do
      I[j] = {}
      local y = rm * (1 - 2 * (j - 0.5) / res)
      for k = 1, res do local v = f(rm * (2 * (k - 0.5) / res - 1), y); I[j][k] = v; mx = max(mx, v) end
    end
    local rows = {}
    for j = 1, res do
      local t = {}
      for k = 1, res do
        local v = min(1, ex * I[j][k] / mx) ^ (1 / 1.8)
        local c, w = min(1, v / 0.75), max(0, (v - 0.75) / 0.25) * 0.6
        t[k] = char(byte(R * c * (1 - w) + w), byte(G * c * (1 - w) + w), byte(B * c * (1 - w) + w))
      end
      rows[j] = table.concat(t)
    end
    local fn = base .. "-" .. i .. ".png"
    PNG.write(fn, res, res, rows)
    local x, y = ((i - 1) % col) * (a + gap), -floor((i - 1) / col) * dy
    local p = e.p(x - a / 2, y - a / 2)
    out[#out+1] = "\\luxFieldImage{" .. fn .. "}{" .. f4(p[1]) .. "}{" .. f4(p[2]) .. "}{" .. f4(a) .. "}{" .. f4(a) .. "}"
    if lab then
      node(out, opts("lux tick label", "below"), e.p(x, y - a / 2),
        text(m, "labels", i, (e.ty == "hermite" and "TEM" or "LG") .. "$_{" .. e.modes[i][1] .. e.modes[i][2] .. "}$"))
    end
  end
  T.label(out, m, e.p((col - 1) * (a + gap) / 2, a / 2))
end

cmd.lasermodes = { opts = set("L,gain width,threshold,wavelength,width,height,range,labels,index,offset") }
local function hertz(v, d)                         -- Frequenz mit Einheit in GHz
  if v == nil or v == true then return d end
  local s = trim(K.stripbraces(tostring(v)))
  local a, u = s:match("^(.-)%s*(%a+)$")
  local k = ({ MHz = 1e-3, GHz = 1, THz = 1e3 })[u or ""]
  return k and num(a, d) * k or num(s, d)
end
function cmd.lasermodes.build(W, m, args, rest)
  local e = start(W, m, args, "lasermodes", rest)
  e.L, e.gw, e.th = length(m.L, "cm", 0.3), hertz(m["gain width"], 1.5), num(m.threshold, 0.5)
  e.df = 299792458 / (2 * num(m.index, 1) * e.L) / 1e9
  e.off = num(m.offset, 0) * e.df
  e.half = e.gw / 2 * sqrt(math.log(1 / e.th) / math.log(2))     -- halbe Breite ueber der Schwelle
  local k = 0
  for i = -500, 500 do if abs(i * e.df + e.off) < e.half then k = k + 1 end end
  e.values["mode spacing"], e.values.modes = e.df * 1e3, k
  e.values["gain width"], e.values["mode number"] = e.gw * 1e3, floor(2 * num(m.index, 1) * e.L / (e.nm * 1e-9) + 0.5)
  return e
end
function cmd.lasermodes.draw(W, e, out)
  local m, w, h = e.m, num(e.m.width, 8), num(e.m.height, 2.8)
  local R = hertz(m.range, 2.6 * e.gw) / 2
  local X = function(f) return (f / R + 1) * w / 2 end
  local g = function(f) return exp(-4 * math.log(2) * (f / e.gw) ^ 2) end
  local lab = on(m.labels, true)
  local n = 0
  for i = -500, 500 do
    local f = i * e.df + e.off
    if abs(f) <= R then
      local las = abs(f) < e.half
      path(out, opts("lux longitudinal mode", las and "lux lasing mode"), { e.p(X(f), 0), e.p(X(f), las and h * g(f) or 0.25 * h * max(0.25, e.th)) })
    end
  end
  local t = {}
  for i = 0, 100 do local f = -R + 2 * R * i / 100; t[#t+1] = e.p(X(f), h * g(f)) end
  path(out, opts("lux gain curve", e.rest), t)
  path(out, opts("lux threshold"), { e.p(0, h * e.th), e.p(w, h * e.th) })
  path(out, opts("lux graph axis", "lux graph arrow"), { e.p(0, 0), e.p(w + 0.3, 0) })
  local st = nice(2 * R, 6)
  for i = -floor(R / st + 1e-6), floor(R / st + 1e-6) do
    path(out, opts("lux graph axis"), { e.p(X(i * st), 0), e.p(X(i * st), -0.08) })
    node(out, opts("lux tick label", "below"), e.p(X(i * st), -0.08), "$" .. N_(i * st) .. "$")
  end
  node(out, opts("lux tick label", "below right"), e.p(w + 0.1, -0.08), "$(f-f_0)\\,/\\,\\mathrm{GHz}$")
  if lab then
    node(out, opts("lux tick label", "right"), e.p(w, h * e.th), text(m, "labels", 1, word(W, "Schwelle", "threshold")))
    node(out, opts("lux tick label", "above right"), e.p(X(e.gw * 0.6), h * g(e.gw * 0.6)), text(m, "labels", 2, word(W, "Verstärkung", "gain")))
    if X(e.off + e.df) - X(e.off) > 0.25 then
      local a, b = X(e.off), X(e.off + e.df)
      local y = h + 0.2
      path(out, opts("lux dim line"), { e.p(a, h * g(e.off)), e.p(a, y + 0.08) })
      path(out, opts("lux dim line"), { e.p(b, h * g(e.off + e.df)), e.p(b, y + 0.08) })
      path(out, opts("lux dim"), { e.p(a, y), e.p(b, y) })
      node(out, opts("lux tick label", "above"), e.p((a + b) / 2, y), text(m, "labels", 3, "$\\Delta f=" .. N_(e.df * 1e3, 0) .. "\\,\\mathrm{MHz}$"))
    end
  end
  T.label(out, m, e.p(w / 2, h + 0.7))
end

cmd.laserlevels = { opts = set("levels,width,height,wavelength,pump wavelength,labels,photons") }
function cmd.laserlevels.build(W, m, args, rest)
  local e = start(W, m, args, "laserlevels", rest)
  e.n = floor(num(m.levels, 4))
  if e.n ~= 3 and e.n ~= 4 then warn("\\luxLaserLevels: levels=3 oder 4"); e.n = 4 end
  e.pump = m["pump wavelength"] and T.nm(m["pump wavelength"], 500)
  -- Lage der Niveaus: Laseruebergang und Pumpe im richtigen Verhaeltnis, wenn beide bekannt sind
  local H = num(m.height, 4)
  local y = e.n == 4 and { 0, 0.18 * H, 0.8 * H, H } or { 0, 0.78 * H, H }
  if e.pump then
    if e.pump >= e.nm then warn(e.name .. ": die Pumpe muss kuerzere Wellenlaenge haben als der Laser") else
      local q = e.pump / e.nm * H                      -- Hoehe des Laseruebergangs
      if e.n == 3 then y[2] = q else local r = (H - q) / 2; y[2], y[3] = r, r + q end
    end
  end
  e.y, e.H = y, H
  if e.pump then e.values["quantum efficiency"] = e.pump / e.nm end
  return e
end
function cmd.laserlevels.draw(W, e, out)
  local m, y, w = e.m, e.y, num(e.m.width, 5)
  local lab = on(m.labels, true)
  local n = e.n
  local up, lo = n - 1, n - 2                         -- oberes und unteres Laserniveau
  for i = 1, n do
    local a, b = 0, w
    if i == n then b = 0.45 * w elseif i > 1 then a = 0.3 * w end
    path(out, opts("lux level", (i == up or i == lo) and "lux laser level"), { e.p(a, y[i]), e.p(b, y[i]) })
    if lab then node(out, opts("lux tick label", "right"), e.p(b, y[i]), text(m, "labels", i, "$E_" .. (i - 1) .. "$")) end
  end
  path(out, opts("lux transition", "lux pump", e.pump and T.wlstyle(W, e.pump)), { e.p(0.15 * w, y[1]), e.p(0.15 * w, y[n]) })
  path(out, opts("lux transition", "lux fast decay"), { e.p(0.38 * w, y[n]), e.p(0.38 * w, y[up]) })
  if n == 4 then path(out, opts("lux transition", "lux fast decay"), { e.p(0.8 * w, y[lo]), e.p(0.8 * w, y[1]) }) end
  local x = 0.6 * w
  path(out, opts("lux transition", "lux laser transition", T.wlstyle(W, e.nm), e.rest), { e.p(x, y[up]), e.p(x, y[lo]) })
  if on(m.photons, true) then                       -- ein Photon hinein, zwei hinaus
    local c = (y[up] + y[lo]) / 2
    local function wave(x1, x2, yy)
      local t = {}
      for i = 0, 40 do t[#t+1] = e.p(x1 + (x2 - x1 - 0.18) * i / 40, yy + 0.07 * math.sin(i / 40 * 6 * pi)) end
      t[#t+1] = e.p(x2, yy)
      path(out, opts("lux photon", T.wlstyle(W, e.nm)), t)
    end
    wave(x - 1.15, x - 0.12, c)
    wave(x + 0.12, x + 1.15, c + 0.16); wave(x + 0.12, x + 1.15, c - 0.16)
  end
  if lab then
    node(out, opts("lux tick label", "left"), e.p(0.15 * w, (y[1] + y[n]) / 2), text(m, "labels", n + 1, word(W, "Pumpen", "pump")))
    node(out, opts("lux tick label", "right"), e.p(0.4 * w, (y[n] + y[up]) / 2), text(m, "labels", n + 2, word(W, "schnell", "fast")))
  end
  T.label(out, m, e.p(w / 2, y[n] + 0.1))
end

------------------------------------------------------------------------
-- Formeln fuer \luxCalc
------------------------------------------------------------------------
T.calcs["rayleigh length"] = function(m, nm)       -- cm
  if not m.wavelength then nm = 632.8 end
  return pi * length(m.waist, "mm", 5e-4) ^ 2 / (num(m.quality, 1) * nm * 1e-9) * 100
end
T.calcs.divergence = function(m, nm)               -- mrad, halber Winkel
  if not m.wavelength then nm = 632.8 end
  return num(m.quality, 1) * nm * 1e-9 / (pi * length(m.waist, "mm", 5e-4)) * 1e3
end
T.calcs["mode spacing"] = function(m) return 299792458 / (2 * num(m.index, 1) * length(m.L, "cm", 0.3)) / 1e6 end
end
