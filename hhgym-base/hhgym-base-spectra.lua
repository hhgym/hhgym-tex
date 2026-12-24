-- hhgym-base-spectra.lua -- Licht, Filter und ihre Farbe
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
--   local SP = require('hhgym-base-spectra')
--   SP.light(m)            -> Licht aus einer Tabelle von Angaben (siehe unten)
--   SP.filter(m)           -> Filter
--   SP.named(s)            -> eingebautes Licht: A, D65, D50, ..., E, sun, LED, FL2, FL11, ...
--   SP.product(a, b, ...)  -> Licht hinter Filtern oder Filter hintereinander
--   SP.mix({{a, w}, ...})  -> Lichtmischung; w = Anteil an der Leuchtdichte
--   SP.xyz(s)              -> X, Y, Z (relativ; Integral in 1-nm-Schritten)
--   SP.color(light, filter, opts)  -> alle Farbwerte (siehe dort)
--   SP.cct(x, y)           -> aehnlichste Farbtemperatur in K, Abstand Duv
--   SP.dominant(x, y, xw, yw)      -> farbtongleiche Wellenlaenge (Purpur < 0), Reinheit
-- Licht:  { light = true, f = function(nm), lines = {{nm, Leistung}, ...}, a, b }
-- Filter: { f = function(nm) -> Transmissionsgrad, a, b }; a, b: Bereich der Messung.
-- Alle Fehler gehen an SP.warn(text).
local C = require("hhgym-base-color")
local D = require("hhgym-base-colordata")
local P = require("hhgym-base-plot")
local K = require("hhgym-base")
local SP = {}
local exp, log, max, min, abs, sqrt, floor = math.exp, math.log, math.max, math.min, math.abs, math.sqrt, math.floor
local huge = math.huge
SP.warn = K.warner("hhgym-base-spectra")
local function warn(s) SP.warn(s) end
SP.lmin, SP.lmax = 380, 780

-- Tabelle (380 nm, 5 nm) linear interpoliert
local function tab(t)
  return function(l)
    if l < 380 or l > 780 then return 0 end
    local u = (l - 380) / 5
    local i = min(floor(u), #t - 2)
    return t[i + 1] + (t[i + 2] - t[i + 1]) * (u - i)
  end
end
SP.cones = { L = tab(D.L), M = tab(D.M), S = tab(D.S) }

local function planck(T) return function(l) return C.planck(l * 1e-9, T) end end
-- Tageslicht nach CIE 015 fuer die Farbtemperatur T (4000 bis 25000 K)
local function daylight(T)
  local x
  if T <= 7000 then x = -4.6070e9 / T ^ 3 + 2.9678e6 / T ^ 2 + 0.09911e3 / T + 0.244063
  else x = -2.0064e9 / T ^ 3 + 1.9018e6 / T ^ 2 + 0.24748e3 / T + 0.237040 end
  local y = -3 * x * x + 2.870 * x - 0.275
  local q = 0.0241 + 0.2562 * x - 0.7341 * y
  local m1, m2 = (-1.3515 - 1.7703 * x + 5.9114 * y) / q, (0.0300 - 31.4424 * x + 30.0717 * y) / q
  local t = {}
  for i = 1, #D.S0 do t[i] = max(0, D.S0[i] + m1 * D.S1[i] + m2 * D.S2[i]) end
  return tab(t)
end
local function gauss(mu, fwhm)
  local s = fwhm / 2.3548200450309493
  return function(l) return exp(-0.5 * ((l - mu) / s) ^ 2) end
end

-- Spektrallampen: Linien in nm; Staerken sind grobe Richtwerte (NIST-Datenbank;
-- Quecksilber wie eine Mitteldrucklampe)
SP.lamps = {
  hydrogen = { { 656.28, 500 }, { 486.13, 180 }, { 434.05, 90 }, { 410.17, 70 } },
  helium = { { 388.86, 500 }, { 447.15, 200 }, { 471.31, 30 }, { 492.19, 20 }, { 501.57, 100 }, { 587.56, 500 },
    { 667.82, 100 }, { 706.52, 200 }, { 728.13, 50 } },
  sodium = { { 589.00, 200 }, { 589.59, 100 } },
  mercury = { { 404.66, 42 }, { 435.83, 78 }, { 546.07, 93 }, { 576.96, 38 }, { 579.07, 39 } },
  neon = { { 585.25, 200 }, { 588.19, 100 }, { 594.48, 50 }, { 603.00, 100 }, { 607.43, 100 }, { 609.62, 30 },
    { 614.31, 100 }, { 616.36, 100 }, { 621.73, 100 }, { 626.65, 100 }, { 633.44, 100 }, { 638.30, 100 },
    { 640.22, 200 }, { 650.65, 150 }, { 659.90, 100 }, { 667.83, 50 } },
}
local function lamp(n)
  local t, m = SP.lamps[n], 0
  if not t then return nil end
  for _, q in ipairs(t) do m = max(m, q[2]) end
  local r = {}
  for i, q in ipairs(t) do r[i] = { q[1], q[2] / m } end
  return r
end

local cache = {}
function SP.named(s)
  s = K.trim(s)
  if cache[s] then return cache[s] end
  local f, lines
  local label = s
  if s == "A" then f = planck(2848 * 1.4387768775 / 1.4350)
  elseif s == "E" then f = function() return 1 end
  elseif s == "sun" then f = planck(5772)
  elseif s == "FL2" then f = tab(D.FL2) elseif s == "FL11" then f = tab(D.FL11)
  elseif s == "LED" then f = tab(D.LED)
  elseif lamp(s) then lines = lamp(s)
  elseif s:match("^D%d%d%d?$") and tonumber(s:sub(2)) >= 40 and tonumber(s:sub(2)) <= 250 then
    f = daylight(tonumber(s:sub(2)) * 100 * 1.4388 / 1.4380)
  elseif s:match("^%d+%s*K$") then f = planck(tonumber(s:match("%d+")))
  elseif s:match("^%d+%.?%d*%s*nm$") then lines = { { tonumber(s:match("[%d%.]+")), 1 } } end
  if not f and not lines then return nil end
  cache[s] = { light = true, f = f, lines = lines or {}, label = label, builtin = s }
  return cache[s]
end

-- Zahlenpaare -> Funktion; ausserhalb 0 (Licht) oder Randwert (Filter)
local function interp(x, y, hold)
  local n = #x
  return function(l)
    if l <= x[1] then return (l == x[1] or hold) and y[1] or 0 end
    if l >= x[n] then return (l == x[n] or hold) and y[n] or 0 end
    local a, b = 1, n
    while b - a > 1 do local c = (a + b) // 2 if x[c] <= l then a = c else b = c end end
    return y[a] + (y[b] - y[a]) * (l - x[a]) / (x[b] - x[a])
  end
end
local files = {}
local function readfile(m, name, hold)
  local key = name .. "|" .. tostring(m.column) .. "|" .. tostring(m.unit) .. "|" .. tostring(hold)
  if files[key] then return table.unpack(files[key]) end
  local x, y = P.readxy(name, { column = m.column })
  if not x then warn(y) return nil end
  local u = m.unit and K.trim(tostring(m.unit))
  if not u then u = x[#x] < 10 and "um" or x[1] > 2000 and "A" or "nm" end
  local k = u == "um" and 1000 or u == "A" and 0.1 or 1
  for i = 1, #x do x[i] = x[i] * k end
  files[key] = { interp(x, y, hold), x[1], x[#x], name }
  if x[1] > 381 or x[#x] < 779 then
    warn(string.format("'%s' reicht nur von %g bis %g nm, sichtbar ist 380 bis 780 nm", name, x[1], x[#x]))
  end
  return table.unpack(files[key])
end
SP.readfile = readfile
-- Ausdruck in l (nm) mit gauss(l, Mitte, Halbwertsbreite) und planck(l, T)
local function expression(s)
  local env = K.mathenv("deg", {
    gauss = function(l, mu, w) return gauss(mu, w)(l) end,
    planck = function(l, T) return C.planck(l * 1e-9, T) / C.planck(2.897771955e-3 / T, T) end })
  local fn, err = load("return " .. K.stripbraces(s), "Spektrum", "t", env)
  if not fn then warn("Formel '" .. s .. "' nicht lesbar") return function() return 0 end end
  local bad
  return function(l)
    env.l = l
    local ok, v = pcall(fn)
    if not ok or type(v) ~= "number" or v ~= v or abs(v) == huge then
      if not bad then warn("Formel '" .. s .. "' ergibt bei " .. l .. " nm keine Zahl"); bad = true end
      return 0
    end
    return v
  end
end
local function smooth(f, w, a, b)                  -- gleitendes Mittel, Gauss mit Halbwertsbreite w
  local g, n = gauss(0, w), max(4, math.ceil(w * 1.5))
  local c = {}
  return function(l)
    if c[l] then return c[l] end
    local s, t = 0, 0
    for i = -n, n do
      local d = i * w * 1.2 / n
      if l + d >= (a or -huge) and l + d <= (b or huge) then local q = g(d); s, t = s + q * f(l + d), t + q end
    end
    c[l] = t > 0 and s / t or 0
    return c[l]
  end
end
local function num(v, d) if v == nil or v == true then return d end return K.eval(v) or d end
local function groups(v)
  local t = {}
  for g in tostring(v):gmatch("%b{}") do t[#t + 1] = K.trim(g:sub(2, -2)) end
  if #t == 0 and v ~= true then t[1] = K.trim(tostring(v)) end
  return t
end
SP.groups = groups

-- Licht: m = file, column, unit, detector, background, photons, smooth |
--   temperature | illuminant | lamp | led, width | laser | lines | function; dazu scale
function SP.light(m)
  local s = { light = true, lines = {}, m = m }
  if m.file then
    local f, a, b = readfile(m, m.file)
    if not f then f = function() return 0 end end
    local bg = m.background
    if bg then
      local h = K.eval(bg)
      local g = h and function() return h end or readfile({}, bg) or function() return 0 end
      local f0 = f; f = function(l) return f0(l) - g(l) end
    end
    if m.detector then
      local g, da, db = readfile({}, m.detector)
      if g then
        local f0, top = f, 0
        for l = floor(da), db do top = max(top, g(l)) end
        f = function(l) local d = g(l) return d > 0.01 * top and f0(l) / d * top or 0 end
        a, b = max(a or da, da), min(b or db, db)
      end
    end
    if K.bool(m.photons, false) then local f0 = f; f = function(l) return f0(l) * 550 / l end end
    if m.smooth then f = smooth(f, num(m.smooth, 5), a, b) end
    local f0 = f
    s.f = function(l) return max(0, f0(l)) end
    s.a, s.b = a, b
  elseif m.astro then                               -- Beschreibung wie in hhgym-astro (\astrospectrum)
    local spec = m["astro spec"] or m.astro
    local q, err
    if spec:find("=") then q, err = require("hhgym-base-radiation").spectrum(spec)
    else err = "Spektrum '" .. spec .. "' ist in hhgym-astro nicht angemeldet" end
    if not q then warn(tostring(err)) end
    s.f = q and function(l) return max(0, q.f(l * 1e-9)) end or function() return 1 end
  elseif m.temperature then s.f = planck(num(m.temperature, 5772))
  elseif m.illuminant or m.lamp then
    local q = SP.named(m.illuminant or m.lamp)
    if not q then warn("Licht '" .. tostring(m.illuminant or m.lamp) .. "' unbekannt"); q = SP.named("E") end
    s.f, s.lines = q.f, q.lines
  elseif m.led then
    local g, w = {}, num(m.width, 20)
    for i, x in ipairs(groups(m.led)) do g[i] = gauss(num(x, 550), w) end
    s.f = function(l) local v = 0 for _, q in ipairs(g) do v = v + q(l) end return v end
  elseif m.laser then for i, x in ipairs(groups(m.laser)) do s.lines[i] = { num(x, 550), 1 } end
  elseif m.lines then
    local g = groups(m.lines)
    for i = 1, #g do
      local q = K.splittop(g[i])
      s.lines[i] = { num(q[1], 550), num(q[2], 1) }
    end
  elseif m["function"] then
    local f = expression(m["function"])
    s.f = function(l) return max(0, f(l)) end
  else s.f = function() return 1 end end
  if m.scale then
    local k, f = num(m.scale, 1), s.f
    s.f = f and function(l) return k * f(l) end
    local t = {}
    for i, q in ipairs(s.lines) do t[i] = { q[1], k * q[2] } end
    s.lines = t
  end
  return s
end

-- Filter: m = file, column, unit, reference, background, quantity, percent, smooth | longpass | shortpass |
--   bandpass | bandstop | neutral | type | function; dazu edge, transmission, base, thickness
local types = { red = { "longpass", 600 }, orange = { "longpass", 550 }, yellow = { "longpass", 495 },
  green = { "bandpass", 535, 80 }, blue = { "shortpass", 490 }, cyan = { "shortpass", 585 }, magenta = { "bandstop", 540, 90 } }
SP.filtertypes = types
function SP.filter(m)
  local s = { m = m }
  local f
  if m.file then
    local a, b
    f, a, b = readfile(m, m.file, true)
    f = f or function() return 1 end
    s.a, s.b = a, b
    if m.reference then                            -- Messung mit und ohne Glas aus derselben Datei
      local g = readfile({ column = m.reference, unit = m.unit }, m.file, true)
      local bg, f0 = num(m.background, 0), f
      if g then f = function(l) local d = g(l) - bg return d > 0 and max(0, f0(l) - bg) / d or 0 end end
    end
    if m.smooth then f = smooth(f, num(m.smooth, 5), a, b) end
    local q = K.trim(tostring(m.quantity or "transmission"))
    local top = 0
    for l = 380, 780, 5 do top = max(top, f(l)) end
    local f0 = f
    if q == "extinction" or q == "absorbance" then f = function(l) return 10 ^ -f0(l) end
    elseif q == "transmission" or q == "reflection" or q == "absorption" then
      local k = K.bool(m.percent, top > 1.5) and 0.01 or 1
      if q == "absorption" then f = function(l) return 1 - k * f0(l) end
      else f = function(l) return k * f0(l) end end
    else warn("quantity=" .. q .. " unbekannt") end
  elseif m["function"] then
    f = expression(m["function"])
    if K.trim(tostring(m.quantity or "")) == "extinction" then local f0 = f; f = function(l) return 10 ^ -f0(l) end end
  elseif m.neutral then local t = num(m.neutral, 0.5); f = function() return t end
  else
    local kind, c, w
    for _, k in ipairs{ "longpass", "shortpass", "bandpass", "bandstop" } do
      if m[k] then local g = groups(m[k]); kind, c, w = k, num(g[1], 550), num(g[2], 60) end
    end
    if not kind and m.type then
      local t = types[K.trim(tostring(m.type))]
      if t then kind, c, w = t[1], t[2], t[3] else warn("Filter type=" .. tostring(m.type) .. " unbekannt") end
    end
    local e = max(0.01, num(m.edge, 15)) / 4.394449154672439        -- Breite von 10 % bis 90 %
    local function up(l, l0) return 1 / (1 + exp(max(-500, min(500, -(l - l0) / e)))) end
    local g
    if kind == "longpass" then g = function(l) return up(l, c) end
    elseif kind == "shortpass" then g = function(l) return 1 - up(l, c) end
    elseif kind then
      g = function(l) return up(l, c - w / 2) * (1 - up(l, c + w / 2)) end
      if kind == "bandstop" then local h = g; g = function(l) return 1 - h(l) end end
    else g = function() return 1 end end
    local lo, hi = num(m.base, 0), num(m.transmission, 1)
    f = function(l) return lo + (hi - lo) * g(l) end
  end
  local d = num(m.thickness, 1)                    -- Lambert-Beer: doppelte Dicke, doppelte Extinktion
  s.f = function(l) return max(0, min(1, f(l))) ^ d end
  return s
end

function SP.product(...)
  local list = { ... }
  local s = { lines = {} }
  local fs, light = {}, nil
  for _, q in ipairs(list) do
    if q.light then
      if light then warn("Zwei Lichter lassen sich nicht multiplizieren") else light = q end
    else fs[#fs + 1] = q.f end
    if q.a then s.a, s.b = max(s.a or q.a, q.a), min(s.b or q.b, q.b) end
  end
  local function T(l) local v = 1 for _, f in ipairs(fs) do v = v * f(l) end return v end
  if light then
    s.light, s.base = true, light.base or light
    if light.f then s.f = function(l) return light.f(l) * T(l) end end
    for i, q in ipairs(light.lines) do s.lines[i] = { q[1], q[2] * T(q[1]) } end
  else s.f = T end
  return s
end

local cmf                                          -- Normspektralwerte in 1-nm-Schritten
local function table1()
  if not cmf then
    cmf = {}
    for l = 380, 780 do cmf[l] = { C.cmf(l) } end
  end
  return cmf
end
function SP.xyz(s)
  if s.XYZ then return s.XYZ[1], s.XYZ[2], s.XYZ[3] end
  local X, Y, Z = 0, 0, 0
  if s.f then
    for l, c in pairs(table1()) do
      local v = s.f(l) * ((l == 380 or l == 780) and 0.5 or 1)
      X, Y, Z = X + v * c[1], Y + v * c[2], Z + v * c[3]
    end
  end
  for _, q in ipairs(s.lines or {}) do
    local x, y, z = C.cmf(q[1])
    X, Y, Z = X + q[2] * x, Y + q[2] * y, Z + q[2] * z
  end
  s.XYZ = { X, Y, Z }
  return X, Y, Z
end
function SP.mix(list)
  local s = { light = true, lines = {} }
  local fs = {}
  for _, t in ipairs(list) do
    local q, w = t[1], t[2]
    local _, Y = SP.xyz(q)
    local k = Y > 0 and w / Y or 0
    if q.f then fs[#fs + 1] = { q.f, k } end
    for _, r in ipairs(q.lines) do s.lines[#s.lines + 1] = { r[1], r[2] * k } end
  end
  if #fs > 0 then s.f = function(l) local v = 0 for _, t in ipairs(fs) do v = v + t[2] * t[1](l) end return v end end
  return s
end

-- Farbtemperatur: kleinster Abstand zur Planck-Kurve in der uv-Tafel (CIE 1960)
local function uv(x, y) local d = -2 * x + 12 * y + 3 return 4 * x / d, 6 * y / d end
local locus
function SP.planck_xy(T) return C.xy(SP.xyz{ f = planck(T) }) end
function SP.cct(x, y)
  local u, v = uv(x, y)
  local function at(r) return uv(SP.planck_xy(1e6 / r)) end
  if not locus then locus = {} for r = 0, 60 do locus[r] = { at(10 + r * 15) } end end
  local function dist(a) return (a[1] - u) ^ 2 + (a[2] - v) ^ 2 end
  local b, k = huge, 0
  for r = 0, 60 do local d = dist(locus[r]) if d < b then b, k = d, r end end
  local lo, hi = 10 + max(0, k - 1) * 15, 10 + min(60, k + 1) * 15
  local g = (sqrt(5) - 1) / 2
  local p, q = hi - g * (hi - lo), lo + g * (hi - lo)
  local fp, fq = dist{ at(p) }, dist{ at(q) }
  while hi - lo > 0.01 do
    if fp < fq then hi, q, fq = q, p, fp; p = hi - g * (hi - lo); fp = dist{ at(p) }
    else lo, p, fp = p, q, fq; q = lo + g * (hi - lo); fq = dist{ at(q) } end
  end
  local r = (lo + hi) / 2
  local pu, pv = at(r)
  local d = sqrt((pu - u) ^ 2 + (pv - v) ^ 2)
  return 1e6 / r, v >= pv and d or -d
end
-- Strahl vom Weisspunkt durch die Farbe bis zum Rand der Normfarbtafel
function SP.dominant(x, y, xw, yw)
  local dx, dy = x - xw, y - yw
  if sqrt(dx * dx + dy * dy) < 1e-4 then return nil, 0 end
  local function hit(sx, sy)                       -- kleinster Treffer t > 0 mit dem Spektralfarbenzug
    local best, nm
    local px, py = C.wl_xy(390)
    for l = 391, 700 do
      local qx, qy = C.wl_xy(l)
      local ex, ey = qx - px, qy - py
      local D_ = sx * ey - sy * ex
      if abs(D_) > 1e-15 then
        local t = ((px - xw) * ey - (py - yw) * ex) / D_
        local s = ((px - xw) * sy - (py - yw) * sx) / D_
        if t > 0 and s >= 0 and s <= 1 and (not best or t < best) then best, nm = t, l - 1 + s end
      end
      px, py = qx, qy
    end
    return nm, best
  end
  local nm, t = hit(dx, dy)
  if nm then return nm, min(1, 1 / t), xw + t * dx, yw + t * dy end
  -- Purpur: Schnitt mit der Purpurgeraden, Wellenlaenge der Gegenfarbe
  local ax, ay = C.wl_xy(390); local bx, by = C.wl_xy(700)
  local ex, ey = bx - ax, by - ay
  local tt = ((ax - xw) * ey - (ay - yw) * ex) / (dx * ey - dy * ex)
  nm = hit(-dx, -dy)
  return nm and -nm, min(1, 1 / tt), xw + tt * dx, yw + tt * dy
end

-- Bradford-Anpassung vom Weisspunkt W1 zum Weisspunkt W2 (je {X, Y, Z})
local B = { { 0.8951, 0.2664, -0.1614 }, { -0.7502, 1.7135, 0.0367 }, { 0.0389, -0.0685, 1.0296 } }
local Bi = { { 0.9869929, -0.1470543, 0.1599627 }, { 0.4323053, 0.5183603, 0.0492912 }, { -0.0085287, 0.0400428, 0.9684867 } }
local function mul(M, v)
  local r = {}
  for i = 1, 3 do r[i] = M[i][1] * v[1] + M[i][2] * v[2] + M[i][3] * v[3] end
  return r
end
function SP.adapt(X, W1, W2)
  local a, b, c = mul(B, X), mul(B, W1), mul(B, W2)
  for i = 1, 3 do a[i] = a[i] * c[i] / b[i] end
  return mul(Bi, a)
end
SP.D65 = { 0.95047, 1, 1.08883 }

-- light: Licht; filter: Filter oder nil. opts.white = "D65" | "source" | Licht,
-- opts.brightness = true (Filter dunkelt ab) | "max" | Zahl 0 bis 1
-- Ergebnis: X, Y, Z (Y = 100 fuer das Licht ohne Filter), x, y, z, tau, r, g, b
-- (sRGB, 0 bis 1), hex, inside (in sRGB darstellbar), L, a, bb (CIELAB), cct, duv,
-- nm, purity
function SP.color(light, filter, opts)
  opts = opts or {}
  local src = light.base or light
  local s = filter and SP.product(light, filter) or light
  local X0, Y0, Z0 = SP.xyz(src)
  local X, Y, Z = SP.xyz(s)
  local c = {}
  if Y0 <= 0 then warn("Dieses Licht hat keinen sichtbaren Anteil"); Y0 = 1 end
  c.X, c.Y, c.Z = X / Y0 * 100, Y / Y0 * 100, Z / Y0 * 100
  local sum = X + Y + Z
  c.x, c.y = C.xy(X, Y, Z)
  c.z = sum > 0 and 1 - c.x - c.y or 0
  c.tau = Y / Y0
  local W = { X0 / Y0, 1, Z0 / Y0 }
  local v, w0 = { X / Y0, Y / Y0, Z / Y0 }, W
  local ref = SP.D65
  local white = opts.white or "D65"
  if type(white) == "table" then
    local a, b, d = SP.xyz(white); W = { a / b, 1, d / b }
    v, w0 = SP.adapt(v, W, ref), SP.adapt(w0, W, ref)
  elseif white == "source" then v, w0 = SP.adapt(v, W, ref), ref end
  local r, g, b = C.xyz_to_rgb(v[1], v[2], v[3])
  local m = max(r, g, b)
  local bright = opts.brightness
  local scale
  if bright == "max" then scale = 1
  elseif type(bright) == "number" then scale = bright
  else
    local a1, a2, a3 = C.xyz_to_rgb(w0[1], w0[2], w0[3])
    scale = min(1, max(m, 0) / max(a1, a2, a3, 1e-12))
  end
  c.inside = m <= 0 or min(r, g, b) >= -1e-3 * m
  c.linear = { r, g, b }
  c.r, c.g, c.b = C.fit(r, g, b, scale)
  if m <= 0 then c.r, c.g, c.b = 0, 0, 0 end
  c.R, c.G, c.B = floor(c.r * 255 + 0.5), floor(c.g * 255 + 0.5), floor(c.b * 255 + 0.5)
  c.hex = string.format("%02X%02X%02X", c.R, c.G, c.B)
  local function h(t) return t > 216 / 24389 and t ^ (1 / 3) or (24389 / 27 * t + 16) / 116 end
  local q = white == "D65" and ref or white == "source" and { X0 / Y0, 1, Z0 / Y0 } or W
  local fx, fy, fz = h(X / Y0 / q[1]), h(Y / Y0), h(Z / Y0 / q[3])
  c.L, c.a, c.bb = 116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz)
  if sum > 0 then
    function c.temperature()
      if not c.cct then c.cct, c.duv = SP.cct(c.x, c.y) end
      return abs(c.duv) < 0.05 and c.cct or nil, c.duv
    end
    function c.hue()
      local xw, yw = C.xy(q[1], q[2], q[3])
      return SP.dominant(c.x, c.y, xw, yw)
    end
  else c.temperature = function() end; c.hue = function() end end
  return c
end

return SP
