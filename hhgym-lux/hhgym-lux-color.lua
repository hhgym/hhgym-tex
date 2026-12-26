-- hhgym-lux-color.lua -- Bibliothek color: vom Spektrum zur Farbe
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Eintraege T.cmd.<name> wie in hhgym-lux.lua. Licht, Filter und Farbwerte rechnet
-- hhgym-base-spectra, die Normspektralwerte stehen in hhgym-base-color. \luxSpectrum,
-- \luxFilter und \luxColorOf legen nur etwas an (W.spec), gezeichnet wird mit den
-- uebrigen Befehlen. Eine Angabe wie "S*G1*G2" heisst Licht S hinter den Filtern.
return function(T)
local K, C = T.K, T.C
local SP = require("hhgym-base-spectra")
local Pl = require("hhgym-base-place")
local cmd, set, num, on, list, warn = T.cmd, T.set, T.num, T.on, T.list, T.warn
local V, U = T.vec, T.out
local add, sub, unit, dir, len = V.add, V.sub, V.unit, V.dir, V.len
local path, opts, node, f4, P = U.path, U.opts, U.node, U.f4, U.P
local abs, sqrt, max, min, huge, floor, ceil = math.abs, math.sqrt, math.max, math.min, math.huge, math.floor, math.ceil
local trim = K.trim
SP.warn = warn

local function word(W, de, en) return W.lang == "de" and de or en end
local function text(v) if v == nil or v == true or v == false then return nil end return K.stripbraces(tostring(v)) end
local function clean(m)                            -- Klammern um einzelne Werte weg
  local r = {}
  for k, v in pairs(m) do r[k] = type(v) == "string" and trim(v) or v end
  return r
end

------------------------------------------------------------------------
-- Licht, Filter, Farben anlegen und nachschlagen
------------------------------------------------------------------------
local lightkeys = "file,column,unit,detector,background,photons,smooth,temperature,illuminant,lamp,led,width,laser,lines,"
  .. "function,mix,through,scale,astro,astro spec,filehash"
local filterkeys = "file,column,unit,reference,background,quantity,percent,smooth,longpass,shortpass,bandpass,bandstop,neutral,type,edge,"
  .. "transmission,base,thickness,function,through,filehash"
local resolve
local function through(W, s, v)
  if not v then return s end
  local t = { s }
  for _, g in ipairs(list(v)) do t[#t+1] = resolve(W, g) end
  return SP.product(table.unpack(t))
end
local function values(e, s)                        -- Werte eines Spektrums oder Filters
  local v = e.values
  local c = s.light and SP.color(s) or SP.color(SP.named("D65"), s)
  v.x, v.y = c.x, c.y
  if s.light then local t = c.temperature(); v.temperature = t
  else v.transmittance = c.tau; v.extinction = c.tau > 0 and -math.log(c.tau, 10) or huge end
  setmetatable(v, { __index = function(_, k)
    local l = tostring(k):match("^at ([%d%.]+)$")
    if l and s.f then return s.f(tonumber(l)) end
    if k == "peak" then
      local b, nm = -1, nil
      for q = 380, 780 do if s.f and s.f(q) > b then b, nm = s.f(q), q end end
      if not s.f then for _, q in ipairs(s.lines) do if q[2] > b then b, nm = q[2], q[1] end end end
      return nm
    end
  end })
end
local function define(kind)
  return function(W, m, args)
    m = clean(m)
    local n = trim(args[1] or kind)
    local s
    if kind == "spectrum" then
      if m.mix then
        local g, t = SP.groups(m.mix), {}
        for i = 1, #g, 2 do t[#t+1] = { resolve(W, g[i], true), num(g[i+1], 1) } end
        s = SP.mix(t)
      else s = SP.light(m) end
    else s = SP.filter(m) end
    s = through(W, s, m.through)
    s.label = text(m.label) or n
    s.name = n
    W.spec = W.spec or {}
    W.spec[n] = s
    local e = { kind = kind, name = n, values = {}, m = m }
    values(e, s)
    return e
  end
end
cmd.spectrum = { opts = set(lightkeys), build = define("spectrum"), draw = function() end }
cmd.filter = { opts = set(filterkeys), build = define("filter"), draw = function() end }

-- "S*G1", "D65", "led=530", "longpass=600" -> Spektrum oder Filter
T.resolve = function(...) return resolve(...) end
function resolve(W, str, light)
  str = trim(K.stripbraces(trim(tostring(str))))
  local f = K.splittop(str, "*")
  if #f > 1 then
    local t = {}
    for i, q in ipairs(f) do t[i] = resolve(W, q) end
    local s = SP.product(table.unpack(t))
    local n = {}
    for i, q in ipairs(t) do n[i] = q.label or f[i] end
    s.label = table.concat(n, " + ")
    return s
  end
  local s = W.spec and W.spec[str] or SP.named(str)
  if not s and str:find("=") then
    local m = clean(K.parse(str).map)
    local isf
    for _, k in ipairs{ "longpass", "shortpass", "bandpass", "bandstop", "neutral", "type", "quantity" } do isf = isf or m[k] end
    s = isf and SP.filter(m) or SP.light(m)
    s.label = text(m.label) or str
  end
  if not s then
    warn("Spektrum oder Filter '" .. str .. "' unbekannt")
    s = light == false and { f = function() return 1 end, lines = {}, label = str } or SP.named("E")
  end
  return s
end

-- Farbe: Name aus \luxColorOf oder Spektrum bzw. Filter (dieser vor D65)
local function whiteof(W, v)
  v = text(v)
  if not v or v == "D65" or v == "source" then return v or "D65" end
  return resolve(W, v)
end
local function brightness(v)
  v = text(v)
  if v == "max" then return "max" end
  return v and tonumber(v) or true
end
local function colorof(W, str)
  str = trim(K.stripbraces(str))
  if W.colors and W.colors[str] then return W.colors[str] end
  local s = resolve(W, str)
  local c = s.light and SP.color(s) or SP.color(SP.named("D65"), s)
  c.label = s.label or str
  return c
end
cmd.colorof = { opts = set("light,through,white,brightness,xy,color") }
function cmd.colorof.build(W, m, args)
  local n = trim(args[1] or "C")
  local L = resolve(W, text(m.light) or "D65", true)
  local F
  if not L.light then F = L; L = SP.named("D65") end
  if m.through then
    local t = {}
    for _, g in ipairs(list(m.through)) do t[#t+1] = resolve(W, g, false) end
    F = SP.product(F or { f = function() return 1 end }, table.unpack(t))
  end
  local c = SP.color(L, F, { white = whiteof(W, m.white), brightness = brightness(m.brightness) })
  c.label = text(m.label) or n
  W.colors = W.colors or {}
  W.colors[n] = c
  local e = { kind = "color", name = n, m = m, color = c, L = L, F = F, values = {
    X = c.X, Y = c.Y, Z = c.Z, x = c.x, y = c.y, z = c.z, transmittance = c.tau, R = c.R, G = c.G, B = c.B,
    hex = { c.hex, c.hex }, L = c.L, a = c.a, b = c.bb,
    ["in gamut"] = c.inside and { "ja", "yes" } or { "nein", "no" } } }
  setmetatable(e.values, { __index = function(_, k)
    if k == "temperature" then return (c.temperature()) or nil end
    if k == "duv" then return select(2, c.temperature()) end
    if k == "dominant wavelength" then return (c.hue()) or nil end
    if k == "purity" then return select(2, c.hue()) end
  end })
  return e
end
function cmd.colorof.draw() end
-- fuer \definecolor
function T.colorvalue(defs, name)
  local W = T.build(defs, "", {})
  local c = W.colors and W.colors[trim(name)]
  if not c then return "0,0,0" end
  if not c.inside then warn("Farbe '" .. trim(name) .. "' liegt ausserhalb von sRGB und wurde angepasst") end
  return string.format("%.4f,%.4f,%.4f", c.r, c.g, c.b)
end

------------------------------------------------------------------------
-- Diagramm ueber der Wellenlaenge
------------------------------------------------------------------------
local function start(W, m, args, kind, rest)
  local p = T.point(W, args[1], { 0, 0 })
  local n
  if m.name and m.name ~= true then n = trim(K.stripbraces(m.name))
  else W.count = (W.count or 0) + 1; n = "lux-" .. kind .. "-" .. W.count end
  local e = { kind = kind, name = n, m = m, rest = rest, o = p, values = {} }
  T.setpt(W, e, "", p)
  return e
end
local function nice(w, n)
  local q = w / n
  local p = 10 ^ floor(math.log(q, 10))
  for _, f in ipairs{ 1, 2, 5, 10 } do if f * p >= q * 0.999 then return f * p end end
end
local function N_(x) return "\\pgfmathprintnumber{" .. K.fmt(x, 4) .. "}" end
local function grid(o, w, h, a, b, lo, hi)         -- o: linke untere Ecke
  local g = { w = w, h = h, a = a, b = b, lo = lo, hi = hi }
  function g.x(l) return o[1] + (l - a) / (b - a) * w end
  function g.y(v) return o[2] + (max(lo, min(hi, v)) - lo) / (hi - lo) * h end
  function g.q(l, v) return { g.x(l), g.y(v) } end
  return g
end
local function curve(out, g, f, style, r)          -- Luecken ausserhalb des Messbereichs
  local a, b = max(g.a, r and r.a or g.a), min(g.b, r and r.b or g.b)
  local t, n = {}, max(60, floor(g.w * 25))
  for i = 0, n do local l = a + (b - a) * i / n; t[i+1] = g.q(l, f(l)) end
  local q = { t[1] }                               -- gerade Stuecke zusammenfassen
  for i = 2, #t - 1 do
    local p, c, s = q[#q], t[i], t[i+1]
    if abs(p[2] + (s[2] - p[2]) * (c[1] - p[1]) / (s[1] - p[1]) - c[2]) > 0.002 or s[1] - p[1] > 0.4 then q[#q+1] = c end
  end
  q[#q+1] = t[#t]
  path(out, style, q)
end
local function area(out, g, f, style)
  local t = { g.q(g.a, 0) }
  local n = max(60, floor(g.w * 15))
  for i = 0, n do local l = g.a + (g.b - g.a) * i / n; t[#t+1] = g.q(l, f(l)) end
  t[#t+1] = g.q(g.b, 0)
  path(out, style, t, true)
end
local function rainbow(W, out, g, f, r)            -- Flaeche in Spektralfarben
  local a, b = max(g.a, r and r.a or g.a), min(g.b, r and r.b or g.b)
  local st = (g.b - g.a) / max(40, g.w * 14)
  local l = a
  while l < b - 1e-6 do
    local k = min(b, l + st)
    local m = (l + k) / 2
    local c = (m >= 380 and m <= 780) and T.wlcolor(W, m) or "black!25"
    path(out, opts("lux spectrum", "fill=" .. c, "draw=" .. c), { g.q(l, 0), g.q(k, 0), g.q(k, f(k)), g.q(l, f(l)) }, true)
    l = k
  end
end
local function axes(W, out, g, o)
  local base = g.lo < 0 and g.hi > 0 and 0 or g.lo
  path(out, opts("lux graph axis"), { { g.x(g.a), g.y(g.hi) }, { g.x(g.a), g.y(g.lo) } })
  path(out, opts("lux graph axis"), { g.q(g.a, base), g.q(g.b, base) })
  local st = nice(g.b - g.a, max(2, g.w * 0.9))
  if st > 50 and st < 100 then st = 100 end
  local y0 = g.y(g.lo)
  for l = ceil(g.a / st - 1e-9) * st, g.b + 1e-6, st do
    local p = { g.x(l), g.y(base) }
    path(out, opts("lux graph axis"), { p, add(p, { 0, -0.08 }) })
    node(out, opts("lux tick label", "below"), { p[1], y0 - 0.08 }, "$" .. K.fmt(l, 0) .. "$")
  end
  if o.xlabel ~= false then
    node(out, opts("lux tick label", "below"), { (g.x(g.a) + g.x(g.b)) / 2, y0 - 0.42 }, o.xlabel or "$\\lambda\\,/\\,\\mathrm{nm}$")
  end
  if o.yticks ~= false then
    local k = nice(g.hi - g.lo, max(2, g.h * 1.3))
    for i = ceil(g.lo / k - 1e-6), floor(g.hi / k + 1e-6) do
      local p = { g.x(g.a), g.y(i * k) }
      path(out, opts("lux graph axis"), { p, add(p, { -0.08, 0 }) })
      node(out, opts("lux tick label", "left"), add(p, { -0.08, 0 }), "$" .. N_(i * k * (o.percent and 100 or 1)) .. "$")
    end
  end
  if o.ylabel then
    node(out, opts("lux tick label", "above right", "inner sep=1pt"), { g.x(g.a) - 0.1, g.y(g.hi) + 0.08 }, o.ylabel)
  end
end
local function sticks(W, out, g, s, k, colored)
  for _, q in ipairs(s.lines or {}) do
    if q[1] >= g.a and q[1] <= g.b and q[2] * k > 0.002 * (g.hi - g.lo) then
      path(out, opts("lux spectral line", colored and "draw=" .. T.wlcolor(W, q[1])), { g.q(q[1], 0), g.q(q[1], q[2] * k) })
    end
  end
end
local function peak(s, a, b)
  local m = 0
  if s.f then for l = ceil(max(a, s.a or a)), floor(min(b, s.b or b)) do m = max(m, s.f(l)) end end
  for _, q in ipairs(s.lines or {}) do if q[1] >= a and q[1] <= b then m = max(m, q[2]) end end
  return m
end
-- Augenkurven: V, x, y, z (Normspektralwerte), L, M, S (Zapfen)
local eye = {
  V = { function(l) local _, y = C.cmf(l) return y end, "$V(\\lambda)$" },
  x = { function(l) return (C.cmf(l)) end, "$\\bar x$" },
  y = { function(l) return (select(2, C.cmf(l))) end, "$\\bar y$" },
  z = { function(l) return (select(3, C.cmf(l))) end, "$\\bar z$" },
  L = { SP.cones.L, "L" }, M = { SP.cones.M, "M" }, S = { SP.cones.S, "S" },
}
local function legend(out, items, x, y)
  for i, it in ipairs(items) do
    local yy = y - 0.42 * (i - 1)
    path(out, it[2], { { x, yy }, { x + 0.55, yy } })
    node(out, opts("lux tick label", "right"), { x + 0.6, yy }, it[1])
  end
end

cmd.spectrumplot = { opts = set("width,height,range,fill,quantity,normalize,behind,difference,legend,axis,y range,y label,ticks") }
function cmd.spectrumplot.build(W, m, args, rest)
  local e = start(W, m, { args[2] and args[2] ~= "" and args[2] or nil }, "spectrumplot", rest)
  e.items = {}
  for i, n in ipairs(list(args[1])) do e.items[i] = resolve(W, n) end
  return e
end
function cmd.spectrumplot.draw(W, e, out)
  local m = e.m
  local a, b = T.pair(m.range, 380, 780)
  local w, h = num(m.width, 8), num(m.height, 4)
  local q = text(m.quantity) or "transmission"
  local items, onlyfilter = {}, true
  for _, s in ipairs(e.items) do if s.light then onlyfilter = false end end
  local ext = onlyfilter and q == "extinction"
  local norm = text(m.normalize) or "max"
  local common = 0
  for _, s in ipairs(e.items) do if s.light then common = max(common, peak(s.base and norm ~= "max" and s.base or s, a, b)) end end
  for i, s in ipairs(e.items) do
    local k, f = 1, s.f
    if s.light then
      local ref
      if norm == "max" then ref = s.base and #e.items > 1 and peak(s.base, a, b) or peak(s, a, b)
      elseif norm == "each" then ref = peak(s, a, b)
      elseif norm == "550" or tonumber(norm) then ref = s.f and s.f(tonumber(norm)) or 1
      else ref = common end
      k = ref > 0 and 1 / ref or 1
      f = s.f and function(l) return k * s.f(l) end
    elseif ext then f = function(l) return -math.log(max(1e-6, s.f(l)), 10) end end
    items[i] = { s = s, f = f, k = k, label = s.label or ("$" .. i .. "$") }
  end
  local dif = SP.groups(m.difference or "")
  if m.difference and #dif == 2 then
    local x, y = resolve(W, dif[1]), resolve(W, dif[2])
    local g = ext and function(v) return -math.log(max(1e-6, v), 10) end or function(v) return v end
    local kx, ky = x.light and 1 / max(1e-30, peak(x, a, b)) or 1, y.light and 1 / max(1e-30, peak(y, a, b)) or 1
    items[#items+1] = { s = { a = x.a, b = x.b }, f = function(l) return g(kx * x.f(l)) - g(ky * y.f(l)) end, k = 1,
      dif = true, label = (x.label or "") .. " $-$ " .. (y.label or "") }
    onlyfilter = onlyfilter and not x.light
  end
  local lo, hi = 0, 0
  for _, t in ipairs(items) do
    for l = max(a, t.s.a or a), min(b, t.s.b or b), 2 do if t.f then local v = t.f(l); lo, hi = min(lo, v), max(hi, v) end end
    for _, r in ipairs(t.s.lines or {}) do if r[1] >= a and r[1] <= b then hi = max(hi, r[2] * t.k) end end
  end
  if hi <= 0 and lo >= 0 then hi = 1 end
  if onlyfilter and not ext and hi > 0.5 then hi = 1 end
  local st = nice(hi - lo, 5)
  hi = ceil(hi / st - 1e-3) * st; lo = floor(lo / st + 1e-3) * st
  lo, hi = T.pair(m["y range"], lo, hi)
  local g = grid(e.o, w, h, a, b, lo, hi)
  -- Augenkurven dahinter
  local leg = {}
  for _, k in ipairs(list(text(m.behind) or "")) do
    if eye[k] then
      local top = 0
      for l = 380, 780, 5 do top = max(top, eye[k][1](l)) end
      if k == "x" or k == "y" or k == "z" then top = 1.7826 end
      area(out, g, function(l) return hi * eye[k][1](l) / top end, opts("lux eye area", "lux eye " .. k))
      leg[#leg+1] = { eye[k][2], opts("lux eye curve", "lux eye " .. k) }
    else warn("behind=" .. k .. " unbekannt") end
  end
  local fill = m.fill == nil and (#items == 1 and items[1].s.light) or on(m.fill, false)
  if fill and items[1] and items[1].f then rainbow(W, out, g, items[1].f, items[1].s) end
  local l2 = {}
  for i, t in ipairs(items) do
    local s = opts("lux spectrum curve", "lux spectrum " .. ((i - 1) % 6 + 1), e.rest)
    if t.f then curve(out, g, t.f, s, t.s) end
    if t.s.lines then
      for _, r in ipairs(t.s.lines) do
        if r[1] >= a and r[1] <= b then
          path(out, opts("lux spectral line", #items == 1 and "draw=" .. T.wlcolor(W, r[1]) or "lux spectrum " .. ((i - 1) % 6 + 1)),
            { g.q(r[1], 0), g.q(r[1], r[2] * t.k) })
        end
      end
    end
    l2[#l2+1] = { t.label, s }
  end
  for _, x in ipairs(leg) do l2[#l2+1] = x end
  if on(m.axis, true) then
    local yl = text(m["y label"])
    if not yl then
      yl = ext and word(W, "Extinktion", "extinction") or onlyfilter and word(W, "Transmission in \\%", "transmittance in \\%")
        or word(W, "rel.\\ Strahlungsleistung", "rel.\\ radiant power")
    end
    axes(W, out, g, { ylabel = yl, percent = onlyfilter and not ext, yticks = on(m.ticks, true) })
  end
  if m.legend == nil and #l2 > 1 or on(m.legend, false) then legend(out, l2, e.o[1] + w + 0.3, e.o[2] + h - 0.2) end
  T.label(out, m, { e.o[1] + w / 2, e.o[2] + h + 0.2 })
end

cmd.eyecurves = { opts = set("show,width,height,range,fill,strip,axis,labels") }
function cmd.eyecurves.build(W, m, args, rest) return start(W, m, args, "eyecurves", rest) end
function cmd.eyecurves.draw(W, e, out)
  local m = e.m
  local a, b = T.pair(m.range, 380, 780)
  local w, h = num(m.width, 8), num(m.height, 4)
  local ks, hi = {}, 0
  for _, k in ipairs(list(text(m.show) or "x,y,z")) do
    if eye[k] then ks[#ks+1] = k; for l = a, b, 5 do hi = max(hi, eye[k][1](l)) end
    else warn("\\luxEyeCurves: show=" .. k .. " unbekannt") end
  end
  if hi == 0 then hi = 1 end
  local st = nice(hi, 4)
  hi = ceil(hi / st - 1e-2) * st
  local g = grid(e.o, w, h, a, b, 0, hi)
  if on(m.strip, true) then
    local s = grid({ e.o[1], e.o[2] - 0.3 }, w, 0.3, a, b, 0, 1)
    rainbow(W, out, s, function() return 1 end)
  end
  if on(m.fill, false) then for _, k in ipairs(ks) do area(out, g, eye[k][1], opts("lux eye area", "lux eye " .. k)) end end
  for _, k in ipairs(ks) do
    curve(out, g, eye[k][1], opts("lux eye curve", "lux eye " .. k, e.rest))
    if on(m.labels, true) then
      local top, at = 0, 0
      for l = a, b do local v = eye[k][1](l) if v > top then top, at = v, l end end
      node(out, opts("lux label", "above", "inner sep=2pt", "lux eye " .. k, "draw=none", "text=."),
        add(g.q(at, top), { 0, k == "V" and #ks > 1 and 0.3 or 0 }), eye[k][2])
    end
  end
  if on(m.axis, true) then
    local base = { e.o[1], e.o[2] }
    path(out, opts("lux graph axis"), { { base[1], base[2] + h }, base, { base[1] + w, base[2] } })
    local d = on(m.strip, true) and 0.3 or 0
    local g2 = grid({ base[1], base[2] - d }, w, h, a, b, 0, hi)
    axes(W, {}, g2, {})
    local t = {}
    axes(W, t, g2, { yticks = false })
    for i = 3, #t do out[#out+1] = t[i] end
    local k = nice(hi, max(2, h * 1.3))
    for i = 0, floor(hi / k + 1e-6) do
      local p = { base[1], g.y(i * k) }
      path(out, opts("lux graph axis"), { p, add(p, { -0.08, 0 }) })
      node(out, opts("lux tick label", "left"), add(p, { -0.08, 0 }), "$" .. N_(i * k) .. "$")
    end
  end
  T.label(out, m, { e.o[1] + w / 2, e.o[2] + h + 0.25 })
end

------------------------------------------------------------------------
-- Normfarbtafel
------------------------------------------------------------------------
local gamuts = {
  srgb = { { 0.64, 0.33 }, { 0.30, 0.60 }, { 0.15, 0.06 }, name = "sRGB" },
  adobe = { { 0.64, 0.33 }, { 0.21, 0.71 }, { 0.15, 0.06 }, name = "Adobe RGB" },
  p3 = { { 0.68, 0.32 }, { 0.265, 0.69 }, { 0.15, 0.06 }, name = "Display P3" },
  rec2020 = { { 0.708, 0.292 }, { 0.17, 0.797 }, { 0.131, 0.046 }, name = "Rec.\\,2020" },
}
local function diagram(W, e, out, o, s, m, small)  -- o: Ursprung, s: cm je Einheit
  local function q(x, y) return { o[1] + x * s, o[2] + y * s } end
  local edge = {}
  for l = 390, 700, 2 do local x, y = C.wl_xy(l); edge[#edge+1] = q(x, y) end
  if on(m.fill, true) then
    local fn = (W.flags.outfile or "lux.tex"):gsub("%.tex$", "") .. ".png"
    local n = small and 110 or floor(min(420, num(m.resolution, 260)))
    local ny = floor(n * 0.9 / 0.8)
    local rows, char = {}, string.char
    for j = 1, ny do
      local y = 0.9 * (1 - (j - 0.5) / ny)
      local t = {}
      for i = 1, n do
        local x = 0.8 * (i - 0.5) / n
        local r, g, b = 1, 1, 1
        if x + y < 1.05 then
          r, g, b = C.xyz_to_rgb(x / y, 1, max(0, 1 - x - y) / y)
          r, g, b = C.fit(r, g, b)
          if W.flags.bw then local v = 0.55 + 0.4 * (0.2 * r + 0.7 * g + 0.1 * b); r, g, b = v, v, v end
        end
        t[i] = char(floor(r * 255 + 0.5), floor(g * 255 + 0.5), floor(b * 255 + 0.5))
      end
      rows[j] = table.concat(t)
    end
    require("hhgym-base-png").write(fn, n, ny, rows)
    out[#out+1] = "\\begin{scope}\\clip " .. U.poly(edge, true) .. ";\\luxFieldImage{" .. fn .. "}{" .. f4(o[1]) .. "}{"
      .. f4(o[2]) .. "}{" .. f4(0.8 * s) .. "}{" .. f4(0.9 * s) .. "}\\end{scope}"
  end
  path(out, opts("lux locus"), edge, true)
  if on(m.axis, true) then
    local d = { small and 0 or -0.5, 0 }          -- Platz fuer die Wellenlaengen am Rand
    path(out, opts("lux graph axis"), { add(q(0, 0.9), d), add(q(0, 0), d), q(0.8, 0) })
    local st = small and 0.4 or s < 5 and 0.2 or 0.1
    for i = 0, floor(0.8 / st + 1e-6) do
      path(out, opts("lux graph axis"), { q(i * st, 0), add(q(i * st, 0), { 0, -0.08 }) })
      node(out, opts("lux tick label", "below"), add(q(i * st, 0), { 0, -0.08 }), "$" .. N_(i * st) .. "$")
    end
    for i = 0, floor(0.9 / st + 1e-6) do
      path(out, opts("lux graph axis"), { add(q(0, i * st), d), add(q(0, i * st), { d[1] - 0.08, 0 }) })
      node(out, opts("lux tick label", "left"), add(q(0, i * st), { d[1] - 0.08, 0 }), "$" .. N_(i * st) .. "$")
    end
    node(out, opts("lux label", "below left"), add(q(0.8, 0), { 0.45, 0.35 }), "$x$")
    node(out, opts("lux label", "right"), add(q(0, 0.9), d), "$y$")
  end
  if on(m.wavelengths, not small) then
    for _, l in ipairs{ 460, 470, 480, 490, 500, 510, 520, 530, 540, 550, 560, 570, 580, 590, 600, 620, 700 } do
      local p, a, b = q(C.wl_xy(l)), q(C.wl_xy(l - 2)), q(C.wl_xy(l + 2))
      local d = unit(sub(b, a))
      if l == 700 then d = unit(sub(q(C.wl_xy(700)), q(C.wl_xy(640)))) end
      local n = { -d[2], d[1] }
      path(out, opts("lux graph axis"), { p, add(p, n, 0.1) })
      if s > 6 or l % 20 == 0 then
        node(out, opts("lux tick label", "anchor=" .. f4((math.deg(math.atan(n[2], n[1])) + 180) % 360)), add(p, n, 0.1), "$" .. l .. "$")
      end
    end
  end
  for _, k in ipairs{ "rec2020", "adobe", "p3", "srgb" } do
    if on(m[k], false) then
      local g = gamuts[k]
      path(out, opts("lux gamut", "lux gamut " .. k), { q(g[1][1], g[1][2]), q(g[2][1], g[2][2]), q(g[3][1], g[3][2]) }, true)
      if on(m.labels, true) and not small then
        node(out, opts("lux tick label", "sloped", "above", "pos=0.5", "opacity=0"), q(g[2][1], g[2][2]), "")
        local a, b = q(g[1][1], g[1][2]), q(g[2][1], g[2][2])
        local w = math.deg(math.atan(a[2] - b[2], a[1] - b[1]))
        node(out, opts("lux tick label", "rotate=" .. f4(w), "anchor=north"), add(a, sub(b, a), ({ srgb = 0.85, p3 = 0.4, adobe = 0.84, rec2020 = 0.62 })[k]), g.name)
      end
    end
  end
  if on(m.planck, false) then
    local t = {}
    for r = 50, 1000, 10 do t[#t+1] = q(SP.planck_xy(1e6 / r)) end
    path(out, opts("lux planck"), t)
    if on(m.temperatures, not small) then
      for _, T_ in ipairs{ 2000, 3000, 4000, 6000, 10000 } do
        local p, a = q(SP.planck_xy(T_)), q(SP.planck_xy(T_ * 1.02))
        local d = unit(sub(a, p))
        local n = { -d[2], d[1] }
        if (n[2] > 0) == (T_ > 2500) then n = { -n[1], -n[2] } end   -- 2000 K oben, sonst zu eng
        path(out, opts("lux planck"), { add(p, n, -0.07), add(p, n, 0.07) })
        node(out, opts("lux tick label", "font=\\scriptsize", "anchor=" .. f4((math.deg(math.atan(n[2], n[1])) + 180) % 360)),
          add(p, n, 0.07), "$" .. N_(T_) .. "\\,\\mathrm{K}$")
      end
    end
  end
  return q
end
local function mark(W, e, out, q, c, label, pos, style)
  local p = q(c.x, c.y)
  local a = label and W.places and W.places:label(Pl.visible(label), c.name)       -- Beschriftung oder Name der Farbe
  local at = (pos or "above right") .. ",inner sep=2.5pt"
  if a then at = Pl.restyle(a, at) .. ",hhgym fixed" end
  out[#out+1] = "\\path" .. opts("lux color point", style) .. " " .. P(p) .. " circle[radius=0.065];"
  if label then node(out, opts("lux label", "lux point label", at), p, label) end
  return p
end
cmd.chromaticity = { opts = set("size,points,labels,planck,temperatures,srgb,adobe,p3,rec2020,white points,"
  .. "mix,dominant,fill,axis,wavelengths,resolution") }
function cmd.chromaticity.build(W, m, args, rest)
  local e = start(W, m, args, "chromaticity", rest)
  e.s = num(m.size, 7) / 0.8
  e.pts = {}
  local function xy(n)
    local s = trim(K.stripbraces(n))
    local g = s:match("^%((.*)%)$")
    if g then local z = K.splittop(g); return { x = num(z[1], 0.33), y = num(z[2], 0.33) } end
    local c = colorof(W, s); c.name = s
    return c
  end
  e.xy = xy
  for _, n in ipairs(list(m.points)) do
    local c = xy(n); e.pts[#e.pts+1] = c
    if c.name then T.setpt(W, e, c.name, { e.o[1] + c.x * e.s, e.o[2] + c.y * e.s }) end
  end
  return e
end
function cmd.chromaticity.draw(W, e, out)
  local m = e.m
  local q = diagram(W, e, out, e.o, e.s, m)
  for _, n in ipairs(list(m["white points"])) do
    mark(W, e, out, q, e.xy(n), n, "below left", "lux white point")
  end
  if m.mix then
    local t = {}
    for i, n in ipairs(SP.groups(m.mix)) do local c = e.xy(n); t[i] = q(c.x, c.y) end
    path(out, opts("lux mixing line"), t, #t > 2)
  end
  if m.dominant then
    local c = e.xy(text(m.dominant))
    local xw, yw = C.xy(table.unpack(SP.D65))
    local nm, _, x, y = SP.dominant(c.x, c.y, xw, yw)
    if nm then
      path(out, opts("lux dominant line"), { q(xw, yw), q(x, y) })
      out[#out+1] = "\\path" .. opts("lux color point") .. " " .. P(q(x, y)) .. " circle[radius=0.05];"
      if nm < 0 then
        local a, b = C.wl_xy(-nm); path(out, opts("lux dominant line", "dashed"), { q(xw, yw), q(a, b) })
      end
    end
  end
  for i, c in ipairs(e.pts) do mark(W, e, out, q, c, on(m.labels, true) and c.label, nil, e.rest ~= "" and e.rest or nil) end
  T.label(out, m, { e.o[1] + 0.4 * e.s, e.o[2] + 0.9 * e.s })
end

------------------------------------------------------------------------
-- Farbfelder
------------------------------------------------------------------------
cmd.patch = { opts = set("width,height,sep,labels,values,columns") }
function cmd.patch.build(W, m, args, rest)
  local e = start(W, m, { args[2] and args[2] ~= "" and args[2] or nil }, "patch", rest)
  e.c = {}
  for i, n in ipairs(list(args[1])) do e.c[i] = colorof(W, n) end
  return e
end
local function N4(x) return "\\pgfmathprintnumber[fixed,precision=4]{" .. K.fmt(x, 4) .. "}" end
local function valuetext(W, c, keys)
  local t = {}
  for _, k in ipairs(keys) do
    if k == "xy" then t[#t+1] = "$x=" .. N4(c.x) .. "$\\\\$y=" .. N4(c.y) .. "$"
    elseif k == "XYZ" then for _, z in ipairs{ "X", "Y", "Z" } do t[#t+1] = "$" .. z .. "=" .. N_(floor(c[z] * 100 + 0.5) / 100) .. "$" end
    elseif k == "RGB" then t[#t+1] = "RGB $" .. c.R .. "$, $" .. c.G .. "$, $" .. c.B .. "$"
    elseif k == "hex" then t[#t+1] = "\\texttt{\\#" .. c.hex .. "}"
    elseif k == "tau" then t[#t+1] = "$\\tau=" .. N_(floor(c.tau * 1000 + 0.5) / 10) .. "\\,\\%$"
    elseif k == "temperature" then local z = c.temperature(); t[#t+1] = z and "$" .. N_(floor(z / 10 + 0.5) * 10) .. "\\,\\mathrm{K}$" or "---"
    else warn("values=" .. k .. " unbekannt") end
  end
  return table.concat(t, "\\\\")
end
function cmd.patch.draw(W, e, out)
  local m = e.m
  local w, h, s = num(m.width, 1.6), num(m.height, 1), num(m.sep, 0.25)
  local keys = list(m.values)
  local nc = floor(num(m.columns, #e.c))
  local rh = h + s + (on(m.labels, true) and 0.45 or 0) + (#keys > 0 and 0.45 * select(2, valuetext(W, e.c[1], keys):gsub("\\\\%$?", "")) + 0.5 or 0)
  for i, c in ipairs(e.c) do
    local x, y = e.o[1] + ((i - 1) % nc) * (w + s), e.o[2] - floor((i - 1) / nc) * rh
    path(out, opts("lux color patch", "fill=" .. C.rgbspec(c.r, c.g, c.b), e.rest),
      { { x, y }, { x + w, y }, { x + w, y + h }, { x, y + h } }, true)
    if on(m.labels, true) then node(out, opts("lux tick label", "above"), { x + w / 2, y + h }, c.label or "") end
    if #keys > 0 then node(out, opts("lux tick label", "below", "align=center", "font=\\scriptsize"), { x + w / 2, y }, valuetext(W, c, keys)) end
  end
end

------------------------------------------------------------------------
-- Rechenweg: Licht, Filter, Auge, Farbe
------------------------------------------------------------------------
cmd.steps = { opts = set("light,through,white,brightness,width,height,sep,titles,values") }
function cmd.steps.build(W, m, args, rest)
  local e = start(W, m, args, "steps", rest)
  local c = cmd.colorof.build(W, { light = m.light, through = m.through, white = m.white, brightness = m.brightness, label = "" }, { e.name })
  e.c, e.L, e.F, e.values = c.color, c.L, c.F, c.values
  return e
end
function cmd.steps.draw(W, e, out)
  local m = e.m
  local w, h, s = num(m.width, 2.9), num(m.height, 2.6), num(m.sep, 0.95)
  local x, y = e.o[1], e.o[2]
  local S = e.F and SP.product(e.L, e.F) or e.L
  local ti = SP.groups(m.titles or "{}")
  local n = 0
  local function title(t)
    n = n + 1
    node(out, opts("lux step title", "above"), { x + w / 2, y + h + 0.32 },
      "\\textbf{" .. n .. "} " .. (ti[n] and ti[n] ~= "" and ti[n] or t))
  end
  local function arrow() path(out, opts("lux step arrow"), { { x + w + s * 0.2, y + h / 2 }, { x + w + s * 0.75, y + h / 2 } }); x = x + w + s end
  local function panel(f, lines, top)
    local g = grid({ x, y }, w, h, 380, 780, 0, top)
    return g
  end
  local mx = max(1e-30, peak(e.L, 380, 780))
  local ax = { yticks = false }
  title(word(W, "Licht", "light"))
  local g = panel(nil, nil, 1.05)
  if e.L.f then
    local f = function(l) return e.L.f(l) / mx end
    rainbow(W, out, g, f, e.L); curve(out, g, f, opts("lux spectrum curve", "lux spectrum 1"), e.L)
  end
  sticks(W, out, g, e.L, 1 / mx, true); axes(W, out, g, ax)
  arrow()
  if e.F then
    title(word(W, "Filter", "filter"))
    g = panel(nil, nil, 1.05)
    area(out, g, e.F.f, opts("lux filter area")); curve(out, g, e.F.f, opts("lux spectrum curve", "lux spectrum 1"), e.F)
    axes(W, out, g, ax)
    arrow()
  end
  title(word(W, "Auge", "eye"))
  local fs, top = {}, 0
  for i, k in ipairs{ "x", "y", "z" } do
    fs[i] = function(l) return S.f and S.f(l) / mx * eye[k][1](l) or 0 end
    for l = 380, 780, 2 do top = max(top, fs[i](l)) end
    for _, q in ipairs(S.lines) do top = max(top, q[2] / mx * eye[k][1](q[1])) end
  end
  g = panel(nil, nil, max(1e-9, top) * 1.05)
  for i, k in ipairs{ "z", "y", "x" } do
    local f = fs[4 - i]
    if S.f then
      area(out, g, f, opts("lux eye area", "lux eye " .. k)); curve(out, g, f, opts("lux eye curve", "lux eye " .. k))
    end
    for _, q in ipairs(S.lines) do
      local d = (i - 2) * 0.04
      path(out, opts("lux spectral line", "lux eye " .. k), { add(g.q(q[1], 0), { d, 0 }), add(g.q(q[1], q[2] / mx * eye[k][1](q[1])), { d, 0 }) })
    end
  end
  for i, k in ipairs{ "X", "Y", "Z" } do
    node(out, opts("lux tick label", "font=\\scriptsize", "lux eye " .. k:lower(), "draw=none", "text=."),
      { x + w / 2, y - 1.05 - 0.33 * (i - 1) }, "$" .. k .. "=" .. N_(floor(e.c[k] * 10 + 0.5) / 10) .. "$")
  end
  axes(W, out, g, ax)
  arrow()
  x = x + 0.35                                    -- Platz fuer die Zahlen der y-Achse
  title(word(W, "Farbe", "colour"))
  local sc = h / 0.9
  local q = diagram(W, e, out, { x, y }, sc, { wavelengths = "false" }, true)
  mark(W, e, out, q, e.c)
  local px = x + 0.8 * sc + 0.25
  path(out, opts("lux color patch", "fill=" .. C.rgbspec(e.c.r, e.c.g, e.c.b)), { { px, y + h * 0.45 }, { px + 1.5, y + h * 0.45 }, { px + 1.5, y + h }, { px, y + h } }, true)
  node(out, opts("lux tick label", "anchor=north west", "align=left", "font=\\scriptsize", "inner sep=0pt"), { px, y + h * 0.45 - 0.12 },
    valuetext(W, e.c, list(m.values or "xy,hex")))
end

------------------------------------------------------------------------
-- Farbmischung
------------------------------------------------------------------------
cmd.colormix = { opts = set("type,lights,filters,light,amounts,balance,radius,distance,labels,background,white") }
local function solve3(A, b)
  local function det(a) return a[1][1] * (a[2][2] * a[3][3] - a[2][3] * a[3][2]) - a[1][2] * (a[2][1] * a[3][3] - a[2][3] * a[3][1])
    + a[1][3] * (a[2][1] * a[3][2] - a[2][2] * a[3][1]) end
  local d = det(A)
  if abs(d) < 1e-15 then return nil end
  local r = {}
  for k = 1, 3 do
    local M = {}
    for i = 1, 3 do M[i] = { A[i][1], A[i][2], A[i][3] }; M[i][k] = b[i] end
    r[k] = det(M) / d
  end
  return r
end
function cmd.colormix.build(W, m, args, rest)
  local e = start(W, m, args, "colormix", rest)
  local sub_ = text(m.type) == "subtractive" or (not m.type and m.filters)
  e.sub = sub_
  local it = {}
  if sub_ then
    e.L = resolve(W, text(m.light) or "D65", true)
    for i, n in ipairs(list(text(m.filters) or "type=cyan, type=magenta, type=yellow")) do it[i] = resolve(W, n, false) end
  else
    for i, n in ipairs(list(text(m.lights) or "led=625, led=530, led=465")) do it[i] = resolve(W, n, true) end
  end
  while #it > 3 do table.remove(it); warn(e.name .. ": hoechstens drei Lichter oder Filter") end
  e.it = it
  local am = m.amounts and SP.groups(m.amounts) or {}
  local xyz = {}
  for i, s in ipairs(it) do
    if not sub_ then
      local X, Y, Z = SP.xyz(s)
      Y = Y > 0 and Y or 1
      xyz[i] = { X / Y, 1, Z / Y }
    end
  end
  if not sub_ then
    local k = { 1, 1, 1 }
    if on(m.balance, #am < #it) then               -- zusammen weiss (D65)
      if #it == 3 then
        k = solve3({ { xyz[1][1], xyz[2][1], xyz[3][1] }, { 1, 1, 1 }, { xyz[1][3], xyz[2][3], xyz[3][3] } }, SP.D65)
        if not k or min(k[1], k[2], k[3]) <= 0 then warn(e.name .. ": diese Lampen ergeben zusammen kein Weiss"); k = { 1, 1, 1 } end
      end
    end
    for i = 1, #it do k[i] = k[i] * num(am[i], 1); for j = 1, 3 do xyz[i][j] = xyz[i][j] * k[i] end; e.values["amount " .. i] = k[i] end
  end
  function e.color(ix)
    if sub_ then
      local t = {}
      for _, i in ipairs(ix) do t[#t+1] = it[i] end
      local c = SP.color(e.L, SP.product(table.unpack(t)), { white = text(m.white) or "source" })
      return c.r, c.g, c.b
    end
    local v = { 0, 0, 0 }
    for _, i in ipairs(ix) do for j = 1, 3 do v[j] = v[j] + xyz[i][j] end end
    local r, g, b = C.xyz_to_rgb(v[1], v[2], v[3])
    return C.fit(r, g, b, min(1, max(r, g, b)))
  end
  local r, d = num(m.radius, 1.5), num(m.distance, 1)
  e.r = r
  e.c = {}
  for i = 1, #it do
    local a = #it == 2 and (i == 1 and 180 or 0) or 90 - 120 * (i - 1)
    if #it == 1 then d = 0 end
    e.c[i] = add(e.o, dir(a), d)
    T.setpt(W, e, tostring(i), e.c[i])
  end
  return e
end
function cmd.colormix.draw(W, e, out)
  local m, r = e.m, e.r
  local x1, y1, x2, y2 = huge, huge, -huge, -huge
  for _, c in ipairs(e.c) do x1, y1, x2, y2 = min(x1, c[1] - r), min(y1, c[2] - r), max(x2, c[1] + r), max(y2, c[2] + r) end
  if on(m.background, true) then
    path(out, opts(e.sub and "lux mix light" or "lux mix dark"), { { x1 - 0.3, y1 - 0.3 }, { x2 + 0.3, y1 - 0.3 }, { x2 + 0.3, y2 + 0.3 }, { x1 - 0.3, y2 + 0.3 } }, true)
  end
  local function circ(c) return P(c) .. " circle[radius=" .. f4(r) .. "]" end
  local function fill(ix)
    out[#out+1] = "\\begin{scope}"
    for i = 1, #ix - 1 do out[#out+1] = "\\clip " .. circ(e.c[ix[i]]) .. ";" end
    out[#out+1] = "\\fill[" .. "fill=" .. C.rgbspec(e.color(ix)) .. "] " .. circ(e.c[ix[#ix]]) .. ";\\end{scope}"
  end
  local n = #e.c
  for i = 1, n do fill{ i } end
  for i = 1, n do for j = i + 1, n do fill{ i, j } end end
  if n == 3 then fill{ 1, 2, 3 } end
  for i = 1, n do out[#out+1] = "\\path" .. opts("lux mix border", e.rest) .. " " .. circ(e.c[i]) .. ";" end
  if m.labels then
    local t = m.labels ~= true and SP.groups(m.labels) or {}
    if #t == 1 then t = list(m.labels) end
    for i = 1, n do
      local a, b, c = e.color{ i }
      local dark = 0.21 * a + 0.72 * b + 0.07 * c < 0.45
      node(out, opts("lux label", dark and "text=white" or "text=black"), add(e.c[i], unit(sub(e.c[i], e.o)), r * 0.42), t[i] or e.it[i].label or "")
    end
  end
end

------------------------------------------------------------------------
-- \luxCalc
------------------------------------------------------------------------
local calcs = T.calcs
local function specof(m)
  local str = text(m.light) or "D65"
  local L = resolve({}, str, true)
  return SP.color(L, m.through and resolve({}, text(m.through)) or nil)
end
for _, k in ipairs{ "x", "y" } do calcs["chromaticity " .. k] = function(m) return specof(m)[k] end end
calcs["color temperature"] = function(m)
  if m.x and m.y then return (SP.cct(num(m.x, 0.33), num(m.y, 0.33))) end
  return (specof(m).temperature())
end
calcs["dominant wavelength"] = function(m)
  if m.x and m.y then local x, y = C.xy(table.unpack(SP.D65)) return (SP.dominant(num(m.x, 0.33), num(m.y, 0.33), x, y)) end
  return (specof(m).hue())
end
calcs["luminous transmittance"] = function(m) return specof(m).tau end
end
