-- hhgym-lux.lua -- Rechenkern von hhgym-lux (Strahlenoptik)
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Aufrufe aus TeX:
--   T.run{cmd=, defs={{cmd, opts, {args}}, ...}, scene=, opts=, args={...},
--         solutions=, bw=, lang=, hash=, outfile=}
--        schreibt eine TeX-Datei mit TikZ-Code (gelesen von hhgym-lux.sty);
--        defs sind alle Befehle, die in der Szene schon vorkamen
--   T.value(defs, scene, name, key, lang)   Wert fuer \luxValue
--   T.calc(what, opts)                      Wert fuer \luxCalc
--
-- Aufbau
--   1. Hilfsfunktionen      2. Szene           3. Ausgabe
--   4. Bauteile             5. Bildkonstruktion
--   6. Strahlen, Buendel    7. Werte
-- Die Physik steht in hhgym-lux-calc-optics.lua, die Farben in hhgym-lux-calc-color.lua.
-- Bibliotheken ergaenzen T.cmd.<name> (Bauteil/Zeichnung) und T.calcs.<name>.
local T = {}
local K = require("hhgym-base")
local Pl = require("hhgym-base-place")
local O = require("hhgym-lux-calc-optics")
local C = require("hhgym-lux-calc-color")
local sqrt, abs, floor, max, min = math.sqrt, math.abs, math.floor, math.max, math.min
local rad, deg, cos, sin, huge, pi = math.rad, math.deg, math.cos, math.sin, math.huge, math.pi
local trim = K.trim
local warn = K.warner("hhgym-lux")
T.K, T.O, T.C, T.warn = K, O, C, warn

------------------------------------------------------------------------
-- 1. Hilfsfunktionen
------------------------------------------------------------------------
local function f4(x) return K.fmt(x, 4) end
local function num(v, default)
  if v == nil or v == true then return default end
  local s = trim(K.stripbraces(tostring(v)))
  if s == "inf" or s == "infty" or s == "plane" then return huge end
  local x, err = K.eval(s)
  if x then return x end
  warn(err or ("Zahl erwartet: " .. s))
  return default
end
-- Laenge mit Einheit (nm, um, mm, cm, m) in Metern; ohne Einheit gilt unit
local units = { nm = 1e-9, um = 1e-6, ["µm"] = 1e-6, mm = 1e-3, cm = 1e-2, m = 1 }
local function length(v, unit, default)
  if v == nil or v == true then return default end
  local s = trim(K.stripbraces(tostring(v)))
  local a, u = s:match("^(.-[%d%.%)])%s*(%D+)$")
  if a and units[u] then return num(a, 0) * units[u] end
  local x = num(s, nil)
  return x and x * units[unit] or default
end
local function wavelength(v, default)           -- in nm
  local x = length(v, "nm")
  return x and x * 1e9 or default
end
T.length, T.nm = length, wavelength
-- Messdatei (CSV, zwei Spalten): x in Metern (Einheit unit), y roh; nil bei einem Fehler
function T.readdata(m, unit)
  local fn = trim(K.stripbraces(tostring(m.data)))
  local x, y = require("hhgym-base-plot").readxy(fn, { column = m["data column"] and trim(K.stripbraces(m["data column"])) })
  if not x then warn(y); return nil end
  local k = units[trim(tostring(m["data unit"] or unit))]
  if not k then warn("data unit=" .. tostring(m["data unit"]) .. " unbekannt"); k = units[unit] end
  for i = 1, #x do x[i] = x[i] * k end
  return x, y
end
local function on(v, default) return K.bool(v, default or false) end
local groups = K.groups
local function pair(v, a, b)
  local g = groups(v)
  if #g >= 2 then return num(g[1], a), num(g[2], b) end
  return a, b
end
local function list(v)
  local out = {}
  if type(v) ~= "string" then return out end
  for _, x in ipairs(K.splittop(K.stripbraces(v))) do if trim(x) ~= "" then out[#out+1] = trim(x) end end
  return out
end
local function add(a, b, t) t = t or 1 return { a[1] + t * b[1], a[2] + t * b[2] } end
local function sub(a, b) return { a[1] - b[1], a[2] - b[2] } end
local function dot(a, b) return a[1] * b[1] + a[2] * b[2] end
local function len(a) return sqrt(dot(a, a)) end
local function unit(a) local l = len(a) if l == 0 then return { 1, 0 } end return { a[1] / l, a[2] / l } end
local function dir(w) return { cos(rad(w)), sin(rad(w)) } end
local function perp(a) return { -a[2], a[1] } end
T.num, T.on, T.groups, T.list, T.pair = num, on, groups, list, pair
T.vec = { add = add, sub = sub, dot = dot, len = len, unit = unit, dir = dir, perp = perp }

-- Optionen: bekannte in eine Tabelle, der Rest geht als Text an TikZ
local common = { name = 1, label = 1, pos = 1, dist = 1, solution = 1, draw = 1 }
local function split(str, known)
  local m, rest = {}, {}
  for _, it in ipairs(K.parse(str).order) do
    if known[it.k] or common[it.k] then
      if not (it.k == "draw" and it.v ~= nil and it.v ~= "false" and it.v ~= "true") then
        m[it.k] = it.v == nil and true or it.v
      else rest[#rest+1] = it.raw end
    else rest[#rest+1] = it.raw end
  end
  return m, table.concat(rest, ",")
end
local function set(s) local t = {} for _, k in ipairs(K.splittop(s)) do t[trim(k)] = 1 end return t end
T.split, T.set = split, set

------------------------------------------------------------------------
-- 2. Szene: W = { world, pts = {Name = Punkt}, ent = {Name = Bauteil}, ... }
------------------------------------------------------------------------
local cmd = {}         -- Name -> { opts = {...}, build = f(W, m, args, rest) -> Eintrag, draw = f(W, e, out) }
T.cmd = cmd

local function material(W, spec)
  local mat, err = O.material(spec)
  if not mat then warn(err); mat = O.material("BK7") end
  if W.dispersion == 1 then return mat end
  local key = mat.name                -- gleiche Stoffe muessen dieselbe Tabelle bleiben
  W.mats[key] = W.mats[key] or O.dispersed(mat, W.dispersion)
  return W.mats[key]
end
T.material = material

local function newscene(str, flags)
  local m = K.parse(str).map
  local W = { pts = {}, ent = {}, mats = {}, m = m, flags = flags or {}, lang = flags and flags.lang or "de" }
  W.dispersion = num(m.dispersion, 1)
  W.nm = wavelength(m.wavelength, 587.56)
  W.sign = trim(tostring(m.sign or "school"))
  W.rgb = trim(tostring(m.colors or "vivid")) == "cie" and C.spectral_rgb or C.wl_rgb
  W.world = O.world{ n0 = material(W, m.medium or "vacuum") }
  local ps = {}
  for p in tostring(m.box or ""):gmatch("%b()") do
    local q = list(p:sub(2, -2)); ps[#ps+1] = { num(q[1], 0), num(q[2], 0) } end
  if #ps >= 2 then
    W.box = { min(ps[1][1], ps[2][1]), min(ps[1][2], ps[2][2]), max(ps[1][1], ps[2][1]), max(ps[1][2], ps[2][2]) }
  end
  return W
end

-- Punkt: Zahl (auf der x-Achse), (x,y) oder (Name) eines Bauteils/Punktes
local function point(W, v, default)
  if v == nil or v == true then return default end
  local s = trim(K.stripbraces(tostring(v)))
  local inner = s:match("^%((.*)%)$") or s
  local q = K.splittop(inner)
  if #q == 2 then return { num(q[1], 0), num(q[2], 0) } end
  local nm = trim(inner)
  if W.pts[nm] then return { W.pts[nm][1], W.pts[nm][2] } end
  local x = K.eval(inner)
  if x then return { x, 0 } end
  warn("Punkt '" .. s .. "' unbekannt")
  return default or { 0, 0 }
end
T.point = point

local counter = 0
local function autoname(W, m, kind)
  if m.name and m.name ~= true then return trim(K.stripbraces(m.name)) end
  W.count = (W.count or 0) + 1
  return "lux-" .. kind .. "-" .. W.count
end

-- Szene aus den bisherigen Befehlen aufbauen
local function build(defs, scene, flags)
  local W = newscene(scene, flags)
  for _, d in ipairs(defs or {}) do
    local c = cmd[d[1]]
    if c then
      local m, rest = split(d[2], c.opts)
      local e = c.build(W, m, d[3] or {}, rest)
      if e then W.ent[e.name] = e end
    end
  end
  return W
end
T.build = build

------------------------------------------------------------------------
-- 3. Ausgabe
------------------------------------------------------------------------
local function P(p) return "(" .. f4(p[1]) .. "," .. f4(p[2]) .. ")" end
local function opts(...)
  local t = {}
  for i = 1, select("#", ...) do
    local s = select(i, ...)
    if s and s ~= "" then t[#t+1] = s end
  end
  return "[" .. table.concat(t, ",") .. "]"
end
local function poly(ps, close)
  local t = {}
  for i, p in ipairs(ps) do t[i] = P(p) end
  return table.concat(t, "--") .. (close and "--cycle" or "")
end
local function path(out, style, ps, close) out[#out+1] = "\\path" .. style .. " " .. poly(ps, close) .. ";" end
local function node(out, style, p, text) out[#out+1] = "\\node" .. style .. " at " .. P(p) .. " {" .. text .. "};" end
local function coord(out, name, p) out[#out+1] = "\\coordinate (" .. name .. ") at " .. P(p) .. ";" end
T.out = { P = P, opts = opts, poly = poly, path = path, node = node, coord = coord, f4 = f4 }

local function names(W, e, out)          -- Koordinaten eines Bauteils
  for _, k in ipairs(e.names or {}) do coord(out, k, W.pts[k]) end
end
local function setpt(W, e, suffix, p)
  local n = suffix == "" and e.name or e.name .. "-" .. suffix
  W.pts[n] = p
  e.names = e.names or {}
  e.names[#e.names+1] = n
end
T.setpt = setpt
-- Eintrag e eines Bauteils mit Bezugspunkt at; e.p(x, y): Punkt gegen den Bezugspunkt;
-- nm: Vorgabe der Wellenlaenge in nm, nur fuer Befehle mit Farbe
function T.start(W, m, at, kind, rest, nm)
  local e = { kind = kind, name = autoname(W, m, kind), m = m, rest = rest, o = point(W, at, { 0, 0 }), values = {} }
  setpt(W, e, "", e.o)
  function e.p(x, y) return { e.o[1] + x, e.o[2] + (y or 0) } end
  if nm then e.nm = wavelength(m.wavelength, W.m.wavelength and W.nm or nm) end
  return e
end
function T.text(m, key, i, default) return groups(m[key])[i] or default end   -- labels={{a}{b}}
function T.plain(v) if v == nil or v == true or v == false then return nil end return K.stripbraces(tostring(v)) end
function T.word(W, de, en) return W.lang == "de" and de or en end
function T.nice(w, n) return require("hhgym-base-table").nice(w, n, 0.001) end
-- Bild k aus w mal h Punkten als PNG-Datei, Farbe f(i, j) -> r, g, b; a mal b cm in der Mitte p
function T.image(W, out, k, w, h, f, p, a, b)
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
local function label(out, m, p, pos)
  if m.label and m.label ~= true then
    node(out, opts("lux label", pos or "above"), p, m.label)
  end
end
T.label = label
local function arcpts(c, r, a, b, n)
  local t = {}
  n = n or max(4, math.ceil(abs(b - a) / 6))
  for i = 0, n do local w = a + (b - a) * i / n; t[#t+1] = add(c, dir(w), r) end
  return t
end

------------------------------------------------------------------------
-- 4. Bauteile
------------------------------------------------------------------------
-- lokales System: Mitte o, Achse u (Lichtrichtung), v quer dazu
local function frame(W, m, arg)
  local o = point(W, arg, { 0, 0 })
  local w = num(m.angle, 0)
  if m.between then                      -- Spiegel: von A ueber o nach B
    local g = groups(m.between)
    local A, B = point(W, g[1]), point(W, g[2])
    local n = add(unit(sub(A, o)), unit(sub(B, o)))
    if len(n) < 1e-9 then n = perp(unit(sub(A, o))) end
    w = deg(math.atan(-n[2], -n[1]))
  end
  local u = dir(w)
  local F = { o = o, u = u, v = perp(u), w = w }
  function F.p(x, y) return { o[1] + x * u[1] + y * F.v[1], o[2] + x * u[2] + y * F.v[2] } end
  function F.l(q) local d = sub(q, o) return dot(d, u), dot(d, F.v) end
  return F
end
T.frame = frame
-- Punkte einer Kegelschnittflaeche mit Scheitel x0, von h1 bis h2
local function surfpts(F, x0, c, k, h1, h2)
  if c == 0 then return { F.p(x0, h1), F.p(x0, h2) } end
  local t, n = {}, 32
  for i = 0, n do local h = h1 + (h2 - h1) * i / n; t[#t+1] = F.p(x0 + O.sag(c, k, h), h) end
  return t
end
local function concat(a, b) for _, p in ipairs(b) do a[#a+1] = p end return a end

-- Linse ----------------------------------------------------------------
local shapes = {
  ["plano-convex"] = "plano first", ["plano-concave"] = "plano first",
  ["convex-plano"] = "plano last", ["concave-plano"] = "plano last",
}
cmd.lens = { opts = set("f,height,thickness,edge,R1,R2,k1,k2,glass,n,shape,type,symbol,angle,planes,focal points,plane") }
function cmd.lens.build(W, m, args, rest)
  local e = { kind = "lens", name = autoname(W, m, "lens"), m = m, rest = rest }
  local F = frame(W, m, args[1]); e.F = F
  local H = num(m.height, 3) / 2
  e.H = H
  local real = trim(tostring(m.type or "")) == "real" or m.R1 or m.R2 or m.glass or m.n or m.shape or m.thickness
  if trim(tostring(m.type or "")) == "thin" then real = nil end
  e.f = num(m.f, (not m.R1 and not m.R2) and 2 or nil)
  local h0 = 0
  if real then
    e.real = true
    e.mat = material(W, m.glass or m.n or "BK7")
    local n, n0 = e.mat.n(W.nm), W.world.n0.n(W.nm)
    e.n, e.n0 = n, n0
    local cart = W.sign == "cartesian"
    local R1 = m.R1 and num(m.R1, huge)
    local R2 = m.R2 and num(m.R2, huge)
    if R2 and not cart then R2 = -R2 end          -- Schulkonvention: konvex > 0
    local edge = num(m.edge, 0.12)
    local d = num(m.thickness, nil)
    local k1, k2 = num(m.k1, 0), num(m.k2, 0)
    if R1 == 0 then R1 = huge end
    if R2 == 0 or R2 == -0 then R2 = huge end
    if R1 and R2 then e.f = nil end
    local dd = d or 0.3
    for _ = 1, 40 do
      local a, b = R1, R2
      if e.f then
        a, b = O.lensradii(e.f, shapes[trim(tostring(m.shape or ""))], dd, n, n0, R1)
        if R2 and not R1 then b, a = O.lensradii(e.f, nil, dd, n, n0, -R2); a, b = -a, R2 end
        if not a then warn(e.name .. ": keine Linse mit dieser Brennweite und Dicke moeglich"); a, b = 3, -3 end
      end
      e.R1, e.R2 = a or huge, b or huge
      if d then break end
      -- Dicke: duennste Stelle = edge
      local s1 = O.sag(1 / e.R1, k1, H)
      local s2 = O.sag(1 / e.R2, k2, H)
      if not s1 or not s2 then dd = dd * 1.15 else
        local nd = edge + max(0, s1 - s2)
        if abs(nd - dd) < 1e-10 then dd = nd; break end
        dd = nd
      end
    end
    local c1, c2 = 1 / e.R1, 1 / e.R2
    -- Hoehe begrenzen, falls sich die Flaechen vorher schneiden
    local h = H
    for i = 0, 400 do
      h = H * (1 - i / 400)
      local s1, s2 = O.sag(c1, k1, h), O.sag(c2, k2, h)
      if s1 and s2 and dd + s2 - s1 >= -1e-9 then break end
    end
    if h < H - 1e-9 then
      if h < H * 0.99 then warn(e.name .. ": Radien zu klein fuer diese Hoehe, Linse auf " .. f4(2 * h) .. " verkleinert") end
      H = h; e.H = h
    end
    e.d, e.c1, e.c2, e.k1, e.k2 = dd, c1, c2, k1, k2
    local x1, x2 = -dd / 2, dd / 2
    e.x1, e.x2 = x1, x2
    local s1, s2 = O.sag(c1, k1, H), O.sag(c2, k2, H)
    e.surfaces = {
      { t = "conic", o = F.p(x1, 0), u = F.u, c = c1, k = k1, h = H },
      { t = "conic", o = F.p(x2, 0), u = F.u, c = c2, k = k2, h = H },
    }
    if x2 + s2 - x1 - s1 > 1e-6 then
      for _, sg in ipairs{ 1, -1 } do
        e.surfaces[#e.surfaces+1] = { t = "seg", a = F.p(x1 + s1, sg * H), b = F.p(x2 + s2, sg * H), act = "absorb" }
      end
    end
    e.inside = function(x, y)
      local X, h = F.l{ x, y }
      if abs(h) > H then return false end
      return X > x1 + O.sag(c1, k1, h) and X < x2 + O.sag(c2, k2, h)
    end
    local f, a, b = O.thicklens(e.R1, e.R2, dd, n, n0)
    e.f = f
    e.h1, e.h2 = x1 + a, x2 + b                    -- Hauptebenen, lokal
    if f == huge then e.h1, e.h2 = 0, 0 end
    e.outline = concat(surfpts(F, x1, c1, k1, -H, H), surfpts(F, x2, c2, k2, H, -H))
    setpt(W, e, "", F.o)
    setpt(W, e, "H", F.p(e.h1, 0)); setpt(W, e, "H'", F.p(e.h2, 0))
    setpt(W, e, "west", F.p(x1, 0)); setpt(W, e, "east", F.p(x2, 0))
  else
    e.h1, e.h2 = 0, 0
    e.surfaces = { { t = "seg", a = F.p(0, -H), b = F.p(0, H), act = "thinlens", f = e.f } }
    local s = min(0.4, max(0.1, H * H / (6 * abs(e.f))))
    local c = 2 * s / (H * H + s * s)
    if e.f > 0 then e.outline = concat(surfpts(F, -s, c, 0, -H, H), surfpts(F, s, -c, 0, H, -H))
    else e.outline = concat(surfpts(F, -0.06, -c, 0, -H, H), surfpts(F, 0.06, c, 0, H, -H)) end
    setpt(W, e, "", F.o)
  end
  if e.f ~= huge then
    setpt(W, e, "F", F.p(e.h1 - e.f, 0)); setpt(W, e, "F'", F.p(e.h2 + e.f, 0))
  end
  setpt(W, e, "north", F.p(0, H)); setpt(W, e, "south", F.p(0, -H))
  W.world:add(e)
  return e
end
local function focalmarks(W, e, out, first, second)
  local fp = e.m["focal points"]
  if not on(fp, false) or e.f == huge then return end
  local g = groups(tostring(fp))
  for i, k in ipairs{ first, second } do
    if k then
      local p = W.pts[e.name .. "-" .. k]
      out[#out+1] = "\\node" .. opts("lux focus") .. " at " .. P(p) .. " {};"
      node(out, opts("lux label", "below"), p, g[i] or "$" .. k .. "$")
    end
  end
end
function cmd.lens.draw(W, e, out)
  local m, F, H = e.m, e.F, e.H
  local arrow = trim(tostring(m.symbol or "glass")) == "arrow"
  if arrow then
    path(out, opts("lux lens arrow", e.f < 0 and "lux diverging", e.rest), { F.p(0, -H), F.p(0, H) })
  else
    path(out, opts("lux glass", "lux lens", e.rest), e.outline, true)
    if not e.real and on(m.plane, true) then path(out, opts("lux lens plane"), { F.p(0, -H), F.p(0, H) }) end
  end
  if on(m.planes, false) then
    path(out, opts("lux principal plane"), { F.p(e.h1, -H * 1.1), F.p(e.h1, H * 1.1) })
    path(out, opts("lux principal plane"), { F.p(e.h2, -H * 1.1), F.p(e.h2, H * 1.1) })
  end
  focalmarks(W, e, out, "F", "F'")
  label(out, m, F.p(0, H))
end

-- Spiegel --------------------------------------------------------------
cmd.mirror = { opts = set("f,R,type,height,hole,angle,between,k,ideal,hatch,focal points,two sided,center") }
function cmd.mirror.build(W, m, args, rest)
  local e = { kind = "mirror", name = autoname(W, m, "mirror"), m = m, rest = rest }
  local F = frame(W, m, args[1]); e.F = F
  local H = num(m.height, 3) / 2; e.H = H
  local ty = trim(tostring(m.type or ((m.f or m.R) and "spherical" or "plane")))
  local f = num(m.f, m.R and num(m.R, 4) / 2 or 2)
  if ty == "convex" then f = -abs(f) elseif ty == "concave" then f = abs(f) end
  if ty == "plane" then f = huge end
  local k = num(m.k, (ty == "parabolic") and -1 or 0)
  -- hohl (f > 0): Mittelpunkt auf der Lichtseite (-u), Kruemmung in u-Richtung negativ
  local c = f == huge and 0 or -1 / (2 * f)
  if not O.sag(c, k, H) then
    H = abs(1 / c) / sqrt(1 + k) * 0.999; e.H = H
    warn(e.name .. ": Spiegel auf " .. f4(2 * H) .. " verkleinert")
  end
  e.f, e.c, e.k, e.h1, e.h2 = f, c, k, 0, 0
  e.ideal = on(m.ideal, false)
  e.hole = m.hole and num(m.hole, 0) / 2
  if c == 0 and e.hole then c = 1e-9; e.c = c end     -- ebener Spiegel mit Loch
  local front = not on(m["two sided"], false) and { -F.u[1], -F.u[2] } or nil
  if e.ideal and f ~= huge then
    e.surfaces = { { t = "seg", a = F.p(0, -H), b = F.p(0, H), act = "thinmirror", f = f, front = front } }
  elseif c == 0 then
    e.surfaces = { { t = "seg", a = F.p(0, -H), b = F.p(0, H), act = "mirror", front = front } }
  else
    e.surfaces = { { t = "conic", o = F.o, u = F.u, c = c, k = k, h = H, h0 = e.hole, act = "mirror", front = front } }
  end
  e.line = surfpts(F, 0, c, k, -H, H)
  if e.hole then e.lines = { surfpts(F, 0, c, k, -H, -e.hole), surfpts(F, 0, c, k, e.hole, H) } end
  setpt(W, e, "", F.o)
  setpt(W, e, "north", e.line[#e.line]); setpt(W, e, "south", e.line[1])
  if f ~= huge then
    setpt(W, e, "F", F.p(-f, 0)); setpt(W, e, "C", F.p(-2 * f, 0))
  end
  W.world:add(e)
  return e
end
function cmd.mirror.draw(W, e, out)
  local m, F = e.m, e.F
  if on(m.hatch, true) and not on(m["two sided"], false) then
    local n = max(4, floor(2 * e.H / 0.16 + 0.5))
    local t = {}
    for i = 1, n do
      local h = -e.H + 2 * e.H * (i - 0.5) / n
      local x = e.c == 0 and 0 or O.sag(e.c, e.k, h)
      if abs(h) > (e.hole or 0) then t[#t+1] = P(F.p(x, h)) .. "--" .. P(F.p(x + 0.13, h + 0.11)) end
    end
    out[#out+1] = "\\path" .. opts("lux hatch") .. " " .. table.concat(t, " ") .. ";"
  end
  for _, l in ipairs(e.lines or { e.line }) do path(out, opts("lux mirror", e.rest), l) end
  focalmarks(W, e, out, "F")
  if on(m.center, false) and e.f ~= huge then
    out[#out+1] = "\\node" .. opts("lux focus") .. " at " .. P(W.pts[e.name .. "-C"]) .. " {};"
    node(out, opts("lux label", "below"), W.pts[e.name .. "-C"], m.center == true and "$C$" or m.center)
  end
  label(out, m, e.line[#e.line])
end

-- Koerper mit geraden Kanten, Kugel ------------------------------------
local function polygon(W, e, ps, mat)
  local area = 0
  for i = 1, #ps do local a, b = ps[i], ps[i % #ps + 1]; area = area + a[1] * b[2] - a[2] * b[1] end
  e.surfaces = {}
  for i = 1, #ps do e.surfaces[i] = { t = "seg", a = ps[i], b = ps[i % #ps + 1] } end
  e.inside = function(x, y) return require("hhgym-cas-vec").inside(ps, x, y) end
  e.outline, e.mat = ps, mat
  e.n, e.n0 = mat.n(W.nm), W.world.n0.n(W.nm)
  W.world:add(e)
end
T.polygon = polygon
local function drawbody(W, e, out)
  path(out, opts("lux glass", e.rest), e.outline, true)
  label(out, e.m, W.pts[e.name], "center")
end

cmd.prism = { opts = set("apex,height,side,glass,n,angle") }
function cmd.prism.build(W, m, args, rest)
  local e = { kind = "prism", name = autoname(W, m, "prism"), m = m, rest = rest }
  local A = num(m.apex, 60)
  local h = m.side and num(m.side, 3) * cos(rad(A / 2)) or num(m.height, 2.6)
  local w = h * math.tan(rad(A / 2))
  e.apex = rad(A)
  local F = frame(W, m, args[1]); e.F = F
  local ps = { F.p(0, 2 * h / 3), F.p(-w, -h / 3), F.p(w, -h / 3) }
  setpt(W, e, "", F.o); setpt(W, e, "A", ps[1]); setpt(W, e, "B", ps[2]); setpt(W, e, "C", ps[3])
  polygon(W, e, ps, material(W, m.glass or m.n or "BK7"))
  return e
end
cmd.prism.draw = drawbody

cmd.plate = { opts = set("thickness,height,glass,n,angle") }
function cmd.plate.build(W, m, args, rest)
  local e = { kind = "plate", name = autoname(W, m, "plate"), m = m, rest = rest }
  local d, H = num(m.thickness, 1), num(m.height, 3) / 2
  local F = frame(W, m, args[1]); e.F, e.d = F, d
  setpt(W, e, "", F.o); setpt(W, e, "west", F.p(-d / 2, 0)); setpt(W, e, "east", F.p(d / 2, 0))
  setpt(W, e, "north", F.p(0, H)); setpt(W, e, "south", F.p(0, -H))
  polygon(W, e, { F.p(-d/2, -H), F.p(d/2, -H), F.p(d/2, H), F.p(-d/2, H) }, material(W, m.glass or m.n or "BK7"))
  return e
end
cmd.plate.draw = drawbody

cmd.ball = { opts = set("r,glass,n,half,angle") }
function cmd.ball.build(W, m, args, rest)
  local e = { kind = "ball", name = autoname(W, m, "ball"), m = m, rest = rest }
  local r = num(m.r, 1.5)
  local F = frame(W, m, args[1]); e.F, e.r = F, r
  setpt(W, e, "", F.o)
  e.mat = material(W, m.glass or m.n or "BK7")
  e.n, e.n0 = e.mat.n(W.nm), W.world.n0.n(W.nm)
  if on(m.half, false) then            -- Halbzylinder: ebene Seite bei x = 0, Rundung bei x < 0
    e.surfaces = { { t = "seg", a = F.p(0, -r), b = F.p(0, r) },
      { t = "conic", o = F.p(-r, 0), u = F.u, c = 1 / r, k = 0, h = r } }
    e.inside = function(x, y) local X, h = F.l{ x, y } return X < 0 and X * X + h * h < r * r end
    e.outline = arcpts(F.o, r, F.w + 90, F.w + 270, 48)
  else
    e.surfaces = { { t = "circle", c = F.o, r = r } }
    e.inside = function(x, y) return (x - F.o[1]) ^ 2 + (y - F.o[2]) ^ 2 < r * r end
  end
  W.world:add(e)
  return e
end
function cmd.ball.draw(W, e, out)
  if e.outline then return drawbody(W, e, out) end
  out[#out+1] = "\\path" .. opts("lux glass", e.rest) .. " " .. P(e.F.o) .. " circle[radius=" .. f4(e.r) .. "];"
  label(out, e.m, e.F.o, "center")
end

-- beliebiger Koerper aus Ecken; Ecken als Liste (x,y)(x,y)...
cmd.medium = { opts = set("glass,n") }
function cmd.medium.build(W, m, args, rest)
  local e = { kind = "medium", name = autoname(W, m, "medium"), m = m, rest = rest }
  local ps = {}
  for p in tostring(args[1]):gmatch("%b()") do ps[#ps+1] = point(W, p) end
  if #ps == 2 then ps = { ps[1], { ps[2][1], ps[1][2] }, ps[2], { ps[1][1], ps[2][2] } } end
  if #ps < 3 then warn("\\luxMedium braucht zwei oder mehr Punkte"); return nil end
  local x, y = 0, 0
  for _, p in ipairs(ps) do x, y = x + p[1] / #ps, y + p[2] / #ps end
  setpt(W, e, "", { x, y })
  polygon(W, e, ps, material(W, m.glass or m.n or "water"))
  return e
end
cmd.medium.draw = drawbody

-- ebene Grenzflaeche: oben Stoff 1, unten Stoff 2
cmd.interface = { opts = set("above,below,width,height,angle,labels") }
function cmd.interface.build(W, m, args, rest)
  local e = { kind = "interface", name = autoname(W, m, "interface"), m = m, rest = rest }
  local F = frame(W, m, args[1]); e.F = F
  local w, h = num(m.width, 6) / 2, num(m.height, 4) / 2
  e.w, e.h = w, h
  e.m1, e.m2 = material(W, m.above or "air"), material(W, m.below or "water")
  e.box1 = { F.p(-w, 0), F.p(w, 0), F.p(w, h), F.p(-w, h) }
  e.box2 = { F.p(-w, -h), F.p(w, -h), F.p(w, 0), F.p(-w, 0) }
  setpt(W, e, "", F.o)
  -- fuer die Strahlen sind beide Stoffe seitlich und nach hinten unbegrenzt
  local big = 1e4
  local up = { kind = "medium", mat = e.m1, surfaces = {},
    inside = function(x, y) local _, Y = F.l{ x, y } return Y >= 0 end }
  local lo = { kind = "medium", mat = e.m2, surfaces = { { t = "seg", a = F.p(-big, 0), b = F.p(big, 0) } },
    inside = function(x, y) local _, Y = F.l{ x, y } return Y < 0 end }
  W.world:add(up); W.world:add(lo)
  e.n, e.n0 = e.m2.n(W.nm), e.m1.n(W.nm)
  return e
end
function cmd.interface.draw(W, e, out)
  local m, F = e.m, e.F
  local thin = e.n0 < 1.01
  if not thin then path(out, opts("lux medium", e.n0 > e.n and "lux dense", e.rest), e.box1, true) end
  if e.n >= 1.01 then path(out, opts("lux medium", e.n >= e.n0 and "lux dense", e.rest), e.box2, true) end
  path(out, opts("lux surface"), { F.p(-e.w, 0), F.p(e.w, 0) })
  if on(m.labels, false) then
    local g = groups(tostring(m.labels))
    node(out, opts("lux label", "below right"), F.p(-e.w, e.h), g[1] or e.m1[W.lang] or e.m1.name)
    node(out, opts("lux label", "above right"), F.p(-e.w, -e.h), g[2] or e.m2[W.lang] or e.m2.name)
  end
end

-- Schirm und Blende ----------------------------------------------------
cmd.screen = { opts = set("height,angle") }
function cmd.screen.build(W, m, args, rest)
  local e = { kind = "screen", name = autoname(W, m, "screen"), m = m, rest = rest }
  local F = frame(W, m, args[1]); e.F = F
  local H = num(m.height, 3) / 2
  e.line = { F.p(0, -H), F.p(0, H) }
  e.surfaces = { { t = "seg", a = e.line[1], b = e.line[2], act = "absorb" } }
  setpt(W, e, "", F.o); setpt(W, e, "north", e.line[2]); setpt(W, e, "south", e.line[1])
  W.world:add(e)
  return e
end
function cmd.screen.draw(W, e, out)
  path(out, opts("lux screen", e.rest), e.line)
  label(out, e.m, e.line[2])
end
cmd.aperture = { opts = set("height,opening,angle") }
function cmd.aperture.build(W, m, args, rest)
  local e = { kind = "aperture", name = autoname(W, m, "aperture"), m = m, rest = rest }
  local F = frame(W, m, args[1]); e.F = F
  local H, h = num(m.height, 3) / 2, num(m.opening, 1) / 2
  e.lines = { { F.p(0, -H), F.p(0, -h) }, { F.p(0, h), F.p(0, H) } }
  e.surfaces = {}
  for i, l in ipairs(e.lines) do e.surfaces[i] = { t = "seg", a = l[1], b = l[2], act = "absorb" } end
  setpt(W, e, "", F.o); setpt(W, e, "north", F.p(0, H)); setpt(W, e, "south", F.p(0, -H))
  setpt(W, e, "upper", F.p(0, h)); setpt(W, e, "lower", F.p(0, -h))
  W.world:add(e)
  return e
end
function cmd.aperture.draw(W, e, out)
  for _, l in ipairs(e.lines) do path(out, opts("lux aperture", e.rest), l) end
  label(out, e.m, W.pts[e.name .. "-north"])
end

-- optische Achse, Masspfeil ---------------------------------------------
cmd.axis = { opts = {} }
function cmd.axis.build(W, m, args, rest)
  return { kind = "axis", name = autoname(W, m, "axis"), m = m, rest = rest,
    a = point(W, args[1]), b = point(W, args[2]) }
end
function cmd.axis.draw(W, e, out)
  path(out, opts("lux axis", e.rest), { e.a, e.b })
  label(out, e.m, e.b, "right")
end
cmd.dim = { opts = set("offset") }
function cmd.dim.build(W, m, args, rest)
  return { kind = "dim", name = autoname(W, m, "dim"), m = m, rest = rest,
    a = point(W, args[1]), b = point(W, args[2]), text = args[3] }
end
function cmd.dim.draw(W, e, out)
  local a, b = e.a, e.b
  local o = num(e.m.offset, -0.8)
  local u = unit(sub(b, a))
  -- Versatz nach oben (links bei senkrechten Pfeilen) zaehlt positiv
  if u[1] < -1e-9 or (abs(u[1]) < 1e-9 and u[2] < 0) then u = { -u[1], -u[2] } end
  local v = perp(u)
  local A, B = add(a, v, o), add(b, v, o)
  local s = o >= 0 and 0.08 or -0.08
  if o ~= 0 then
    path(out, opts("lux dim line"), { add(a, v, s), add(A, v, s) })
    path(out, opts("lux dim line"), { add(b, v, s), add(B, v, s) })
  end
  out[#out+1] = "\\path" .. opts("lux dim", e.rest) .. " " .. P(A) .. "-- node[lux dim label] {" .. (e.text or "") .. "} " .. P(B) .. ";"
end

------------------------------------------------------------------------
-- 5. Gegenstand und Bildkonstruktion
------------------------------------------------------------------------
cmd.object = { opts = set("height,angle,virtual") }
function cmd.object.build(W, m, args, rest)
  local e = { kind = "object", name = autoname(W, m, "object"), m = m, rest = rest }
  local F = frame(W, m, args[1])
  e.base, e.top = F.o, F.p(0, num(m.height, 1))
  e.virtual = on(m.virtual, false)            -- Licht laeuft auf ihn zu: kommt von der anderen Seite
  setpt(W, e, "", e.base); setpt(W, e, "top", e.top)
  return e
end
function cmd.object.draw(W, e, out)
  path(out, opts("lux object", e.virtual and "lux virtual object", e.rest), { e.base, e.top })
  label(out, e.m, e.top)
end

-- Abbildung an einem Bauteil: b, Bildpunkte
local function imagepoint(L, q, s)
  local F, f = L.F, L.f
  local x, h = F.l(q)
  local mirror = L.kind == "mirror"
  local x1 = s > 0 and L.h1 or L.h2
  local x2 = s > 0 and L.h2 or L.h1
  local g = -(x - x1) * s
  local r = { g = g, h = h, x1 = x1, x2 = x2, s = s, out = mirror and -s or s }
  if f == huge then r.b = -g
  elseif abs(g - f) < 1e-7 * abs(f) then r.b = huge
  elseif abs(g) < 1e-12 then r.b = 0
  else r.b = O.image(f, g) end
  if r.b ~= huge then
    r.H = abs(g) < 1e-12 and h or -r.b / g * h
    r.p = F.p(x2 + r.out * r.b, r.H)
  end
  return r
end

cmd.image = { opts = set("rays,principal rays,bundle,fill,length,extend,label rays") }
function cmd.image.build(W, m, args, rest)
  local e = { kind = "image", m = m, rest = rest, steps = {} }
  local lens, src = list(args[1]), W.ent[trim(tostring(args[2]))]
  e.name = m.name and trim(K.stripbraces(m.name)) or (trim(tostring(args[2])) .. ("'"):rep(#lens))
  if not src or not (src.base) then warn("\\luxImage: Gegenstand '" .. tostring(args[2]) .. "' unbekannt"); return nil end
  local cur = { base = src.base, top = src.top, dir = src.dir, chain = src }
  for i, ln in ipairs(lens) do
    local L = W.ent[ln]
    if not L or (L.kind ~= "lens" and L.kind ~= "mirror") then
      warn("\\luxImage: Linse oder Spiegel '" .. ln .. "' unbekannt"); return nil end
    local x = L.F.l(cur.base)
    local s
    if cur.dir then s = dot(cur.dir, L.F.u) >= 0 and 1 or -1
    elseif L.kind == "mirror" then s = 1
    else s = ((x <= 0) ~= (src.virtual or false)) and 1 or -1 end
    local B, Tp = imagepoint(L, cur.base, s), imagepoint(L, cur.top, s)
    local st = { L = L, base = B, top = Tp, obj = cur, s = s }
    e.steps[#e.steps+1] = st
    L.image = e
    if B.b == huge or not Tp.p then st.infinite = true; e.infinite = true; break end
    local o = Tp.out
    cur = { base = B.p, top = Tp.p, dir = { L.F.u[1] * o, L.F.u[2] * o }, virtual = B.b < 0 }
    e.last = cur
  end
  local st = e.steps[#e.steps]
  e.L, e.f = st.L, st.L.f
  e.g, e.b = st.base.g, st.base.b
  if not e.infinite then
    e.base, e.top, e.dir, e.virtual = cur.base, cur.top, cur.dir, cur.virtual
    e.G = len(sub(src.top, src.base))
    local h0 = dot(sub(src.top, src.base), e.steps[1].L.F.v)
    local h1 = dot(sub(e.top, e.base), st.L.F.v)
    e.scale = h0 ~= 0 and h1 / h0 or 1             -- vorzeichenrichtig, < 0: umgekehrt
    setpt(W, e, "", e.base); setpt(W, e, "top", e.top)
  end
  return e
end
-- Fortsetzung eines Strahls ab p in Richtung d: bis zum Rand oder um l
local function reach(W, p, d, l)
  if W.box then
    local t = huge
    for i = 1, 2 do
      if d[i] > 1e-9 then t = min(t, (W.box[i+2] - p[i]) / d[i])
      elseif d[i] < -1e-9 then t = min(t, (W.box[i] - p[i]) / d[i]) end
    end
    return max(0, t)
  end
  return l
end
-- Rueckwaerts: Gegenstand zu einem gegebenen Bild. Der Lichtweg ist umkehrbar, also wird
-- das Bild mit umgekehrter Lichtrichtung abgebildet. Danach zeichnet cmd.image wie sonst.
cmd.preimage = { opts = set("rays,principal rays,bundle,fill,length,extend,height,object label,image label") }
function cmd.preimage.build(W, m, args, rest)
  local lens = list(args[1])
  local key = trim(tostring(args[2]))
  local B = W.ent[key]
  if not (B and B.base) then
    local o = point(W, args[2], { 0, 0 })
    B = { base = o, top = add(o, { 0, num(m.height, 1) }) }
  end
  local e = { kind = "preimage", name = m.name and trim(K.stripbraces(m.name)) or "G", m = m, rest = rest }
  local dirs, d = {}, nil                       -- Lichtrichtung vor jedem Bauteil
  for i, ln in ipairs(lens) do
    local L = W.ent[ln]
    if not L or (L.kind ~= "lens" and L.kind ~= "mirror") then
      warn("\\luxPreimage: Linse oder Spiegel '" .. ln .. "' unbekannt"); return nil end
    d = d or L.F.u
    dirs[i] = dot(d, L.F.u) >= 0 and 1 or -1
    local o = L.kind == "mirror" and -dirs[i] or dirs[i]
    d = { L.F.u[1] * o, L.F.u[2] * o }
  end
  local base, top = B.base, B.top
  for i = #lens, 1, -1 do
    local L = W.ent[lens[i]]
    local s = L.kind == "mirror" and dirs[i] or -dirs[i]
    local b, t = imagepoint(L, base, s), imagepoint(L, top, s)
    if not b.p or not t.p then
      warn("\\luxPreimage: der Gegenstand liegt im Unendlichen"); return nil end
    base, top = b.p, t.p
  end
  local L1 = W.ent[lens[1]]
  local G = { kind = "object", name = e.name, m = { label = m["object label"] or m.label }, rest = "",
    base = base, top = top, virtual = dot(sub(base, L1.F.o), L1.F.u) * dirs[1] > 1e-9 }
  setpt(W, e, "", base); setpt(W, e, "top", top)
  W.ent[G.name] = G
  local mm = {}
  for k, v in pairs(m) do mm[k] = v end
  mm.name = e.name .. ("'"):rep(#lens)
  mm.label = m["image label"]
  local I = cmd.image.build(W, mm, { args[1], G.name }, rest)
  if not I then return nil end
  for _, n in ipairs(I.names or {}) do e.names[#e.names+1] = n end
  G.image, e.image, e.object = I, I, G
  W.ent[I.name] = I
  return e
end
function cmd.preimage.draw(W, e, out)
  cmd.image.draw(W, e.image, out)
  local G = e.object
  path(out, opts("lux object", G.virtual and "lux virtual object"), { G.base, G.top })
  label(out, G.m, G.top, dot(sub(G.top, G.base), { 0, 1 }) < 0 and "below" or "above")
end
local function drawrays(W, e, out)
  local m = e.m
  local kinds = {}
  if on(m["principal rays"], false) then kinds = { "parallel", "center", "focal" } end
  if type(m.rays) == "string" then kinds = list(m.rays) end
  local nb = num(m.bundle, m.bundle and 5 or 0)
  for i = 1, nb do kinds[#kinds+1] = nb == 1 and 0 or -1 + 2 * (i - 1) / (nb - 1) end
  if #kinds == 0 then return end
  local L1 = e.steps[1].L
  local tail = num(m.length, nil)
  local bundle = {}
  for _, k in ipairs(kinds) do
    local style = type(k) == "string" and "lux principal ray" or "lux ray"
    local y                                         -- Hoehe in der ersten Ebene
    local st1 = e.steps[1]
    local gx, gh = L1.F.l(st1.obj.top)
    local g, f, s = st1.top.g, L1.f, st1.s
    if k == "parallel" then y = gh
    elseif k == "center" then y = 0
    elseif k == "focal" then
      if f == huge or abs(g - f) < 1e-9 then y = nil else y = -f / (g - f) * gh end
    elseif k == "curvature" then                    -- Spiegel: durch den Kruemmungsmittelpunkt
      if f == huge or abs(g - 2 * f) < 1e-9 then y = nil else y = -2 * f / (g - 2 * f) * gh end
    else y = k * L1.H * 0.94 end
    local from = st1.obj.top
    local pts = {}
    if y then
      pts[1] = from
      for i, st in ipairs(e.steps) do
        local L, F, tp = st.L, st.L.F, st.top
        local a = F.p(tp.x1, y)                     -- Auftreffpunkt (erste Hauptebene)
        local c = F.p(tp.x2, y)
        local d
        if tp.p then
          d = unit(sub(tp.p, c))
          if tp.b < 0 then d = { -d[1], -d[2] } end
          if abs(tp.b) < 1e-9 then d = { F.u[1] * tp.out, F.u[2] * tp.out } end
        else                                        -- Bild im Unendlichen: parallel zum Mittelpunktstrahl
          local q = sub(F.p(tp.x1, 0), st.obj.top)
          local qx, qh = dot(q, F.u), dot(q, F.v)
          if L.kind == "mirror" then qx = -qx end
          d = unit(add({ F.u[1] * qx, F.u[2] * qx }, F.v, qh))
        end
        -- Gegenstand virtuell: Strahl zielt auf ihn, kommt aber von links
        if i == 1 and tp.g < 0 then
          local back = unit(sub(a, from))
          pts[1] = add(a, back, tail or 2)
          path(out, opts("lux virtual ray"), { a, from })
        elseif i > 1 and tp.g < 0 then
          path(out, opts("lux virtual ray"), { a, st.obj.top })
        end
        if i == 1 and k == "focal" and tp.g > 0 and f > 0 and g < f then
          path(out, opts("lux virtual ray"), { from, F.p(tp.x1 - s * f, 0) })
        end
        if i == 1 and k == "focal" and f < 0 then
          path(out, opts("lux virtual ray"), { a, F.p(tp.x1 - s * f, 0) })
        end
        if i == 1 and k == "parallel" and f < 0 and not (tp.b < 0) then
          path(out, opts("lux virtual ray"), { c, F.p(tp.x2 + tp.out * f, 0) })
        end
        pts[#pts+1] = a
        if abs(tp.x1 - tp.x2) > 1e-9 then pts[#pts+1] = c end
        if abs(y) > L.H * 1.0001 then
          path(out, opts("lux construction"), { F.p(0, y > 0 and L.H or -L.H), F.p(0, y) })
        end
        local nx = e.steps[i+1]
        if nx then
          local X, Y = nx.L.F.l(c)
          local dx, dy = dot(d, nx.L.F.u), dot(d, nx.L.F.v)
          y = Y + (nx.top.x1 - X) / dx * dy
          if tp.b < 0 then path(out, opts("lux virtual ray"), { c, tp.p }) end
        else
          local real = tp.p and tp.b > 0 and tp.b < 1e4
          local l = real and tp.b ~= 0 and len(sub(tp.p, c)) + (tail or 0.8) or (tail or 3)
          pts[#pts+1] = add(c, d, reach(W, c, d, l))
          if tp.p and tp.b < 0 and tp.b > -1e4 then path(out, opts("lux virtual ray"), { c, tp.p }) end
        end
      end
      if type(k) == "string" then path(out, opts(style, "lux " .. k .. " ray", e.rest), pts); T.arrows(out, pts, opts(style, "lux " .. k .. " ray", e.rest), true)
      else bundle[#bundle+1] = pts end
    end
  end
  if #bundle > 0 then
    if on(m.fill, false) and #bundle > 1 then
      local a, b = bundle[1], bundle[#bundle]
      for i = 1, #a - 1 do
        -- Teilstuecke koennen sich im Bildpunkt kreuzen
        path(out, opts("lux beam", e.rest), { a[i], a[i+1], b[i+1], b[i] }, true)
      end
    end
    for i, pts in ipairs(bundle) do path(out, opts("lux ray", e.rest), pts) end
  end
end
function cmd.image.draw(W, e, out)
  drawrays(W, e, out)
  local n = #e.steps
  for i, st in ipairs(e.steps) do                  -- Zwischenbilder und Bild
    if st.base.p and st.top.p then
      path(out, opts("lux image", st.base.b < 0 and "lux virtual image", i < n and "lux intermediate image"),
        { st.base.p, st.top.p })
    end
  end
  if e.top then
    local below = dot(sub(e.top, e.base), { 0, 1 }) < 0
    label(out, e.m, e.top, below and "below" or "above")
  end
end

------------------------------------------------------------------------
-- Zusammengesetzte Bauteile (Bibliotheken): e.parts sammelt Teile, die mit
-- T.part(W, e, "lens", "f=2, height=3", { "0" }) gebaut werden
------------------------------------------------------------------------
function T.part(W, e, kind, str, args, hidden)
  local c = cmd[kind]
  local m, rest = split(str, c.opts)
  local q = c.build(W, m, args or {}, rest)
  if not q then return nil end
  W.ent[q.name] = q
  q.hidden = hidden
  e.parts = e.parts or {}
  e.parts[#e.parts+1] = q
  e.names = e.names or {}
  for _, n in ipairs(q.names or {}) do e.names[#e.names+1] = n end
  return q
end
function T.drawparts(W, e, out)
  for _, q in ipairs(e.parts or {}) do if not q.hidden then cmd[q.kind].draw(W, q, out) end end
end
-- Bibliotheken laden: hhgym-lux-<name>.lua gibt function(T) zurueck
T.loaded = {}
function T.uselib(names_)
  for n in tostring(names_ or ""):gmatch("[%w-]+") do
    if not T.loaded[n] then T.loaded[n] = true; require("hhgym-lux-" .. n)(T) end
  end
end

------------------------------------------------------------------------
-- 6. Strahlen und Buendel
------------------------------------------------------------------------
-- Pfeile in der Mitte der Teilstrecken
function T.arrows(out, pts, style, yes, minlen)
  if not yes then return end
  local where = tonumber(yes) or 0.5         -- Lage auf dem Teilstueck, 0 bis 1
  for i = 1, #pts - 1 do
    local d = sub(pts[i+1], pts[i])
    local l = len(d)
    if l > (minlen or 0.7) then
      local u = unit(d)
      local q = add(pts[i], d, where)
      path(out, "[" .. style:sub(2, -2) .. ",lux ray tip]", { add(q, u, -0.05), add(q, u, 0.06) })
    end
  end
end
local function finish(W, R, l)                      -- letztes Stueck anfuegen, am Rand abschneiden
  local pts = {}
  for i, p in ipairs(R.points) do pts[i] = p end
  if not R.stopped then
    local p = pts[#pts]
    pts[#pts+1] = add(p, R.d, reach(W, p, R.d, l))
  end
  return pts
end
T.finish, T.reach, T.arcpts = finish, reach, arcpts
local function wlcolor(W, nm) return C.rgbspec(W.rgb(nm)) end
local function wlstyle(W, nm)
  local s = "draw=" .. wlcolor(W, nm)
  if W.flags.bw then s = s .. (nm >= 590 and "" or nm >= 495 and ",dashed" or ",densely dotted") end
  return s
end
local rayopts = "from,to,angle,wavelength,white,range,samples,length,arrows,partial reflections,min intensity,"
  .. "max hits,mark hits,normals,angles,angle labels,angle radius,virtual,extend,source,width,n,fill,towards,spread"
T.wlcolor, T.wlstyle = wlcolor, wlstyle
local function raysetup(W, m)
  local r = { list = {} }
  if m.white then
    local a, b = pair(m.range, 400, 690)
    local n = floor(num(m.samples, 24))
    for i = 0, n - 1 do r.list[i+1] = a + (b - a) * i / (n - 1) end
    r.white = true
  elseif m.wavelength and m.wavelength ~= true then
    for _, x in ipairs(list(m.wavelength)) do r.list[#r.list+1] = num(x, 589) end
    r.colored = true
  else r.list = { W.nm } end
  r.trace = { hits = floor(num(m["max hits"], 60)), partial = on(m["partial reflections"], false),
    min = num(m["min intensity"], 0.02) }
  r.length = num(m.length, 3)
  return r
end
local function same(R, S)                           -- gleiche Folge von Ereignissen?
  if #R.points ~= #S.points or R.stopped ~= S.stopped then return false end
  for i, h in ipairs(R.hits) do if h.kind ~= S.hits[i].kind or h.e ~= S.hits[i].e then return false end end
  return true
end
-- einen Weg (mit Teilreflexionen) zeichnen
local function drawpath(W, out, R, style, r, m)
  for _, c in ipairs(R.children) do drawpath(W, out, c, style, r, m) end
  local pts = finish(W, R, r.length)
  local o = style
  if r.trace.partial then
    -- Deckkraft je Teilstueck nach der Intensitaet
    local I = R.I0
    local a = pts[1]
    for i = 2, #pts do
      local st = o:sub(1, -2) .. ",draw opacity=" .. f4(max(0.12, sqrt(I))) .. "]"
      path(out, st, { pts[i-1], pts[i] })
      T.arrows(out, { pts[i-1], pts[i] }, st, m.arrows)
      if R.hits[i-1] then I = R.hits[i-1].I end
    end
    return pts
  end
  path(out, o, pts)
  T.arrows(out, pts, o, m.arrows)
  return pts
end
local function whitepaths(W, out, Rs, r, m, rest)
  -- gemeinsamer Anfang weiss, danach Farbstreifen zwischen benachbarten Wellenlaengen
  local n = #Rs
  local P1 = {}
  for i, R in ipairs(Rs) do P1[i] = finish(W, R, r.length) end
  local common = 1
  while true do
    local a = P1[1][common+1]
    if not a then break end
    local eq = true
    for i = 2, n do
      local b = P1[i][common+1]
      if not b or len(sub(a, b)) > 2e-3 then eq = false; break end
    end
    if not eq then break end
    common = common + 1
  end
  for i = 1, n - 1 do
    local A, B = P1[i], P1[i+1]
    if same(Rs[i], Rs[i+1]) and #A == #B then
      local nm = (r.list[i] + r.list[i+1]) / 2
      local col = wlcolor(W, nm)
      for j = common, #A - 1 do
        out[#out+1] = "\\path" .. opts("lux spectrum", "fill=" .. col, "draw=" .. col) .. " "
          .. poly({ A[j], A[j+1], B[j+1], B[j] }, true) .. ";"
      end
    end
  end
  if common > 1 then
    local pts = {}
    for j = 1, common do pts[j] = P1[1][j] end
    path(out, opts("lux white ray", rest), pts)
    T.arrows(out, pts, opts("lux white ray", rest), m.arrows)
  end
end
-- Lote, Winkelboegen und Winkelbezeichnungen
local greek = { "\\alpha", "\\beta", "\\gamma", "\\delta", "\\epsilon", "\\zeta" }
local function anglemarks(W, out, R, m)
  local showa = m.angles or m["angle labels"]
  if not (on(m.normals, false) or showa) then return end
  local ln = tonumber(m.normals) or 1
  local g = {}
  if type(m["angle labels"]) == "string" then
    g = list(m["angle labels"])
  end
  local vals = trim(tostring(m.angles or "")) == "values"
  local r = num(m["angle radius"], 0.55)
  local k = 0
  local only                                       -- mark hits={1,2}: nur diese Treffer
  if m["mark hits"] then only = {}; for _, x in ipairs(list(m["mark hits"])) do only[num(x, 0)] = true end end
  for i, h in ipairs(R.hits) do
    if (not only or only[i]) and (h.kind == "refract" or h.kind == "reflect" or h.kind == "total") then
      path(out, opts("lux normal"), { add(h.p, h.n, ln), add(h.p, h.n, -(h.kind == "refract" and ln or 0)) })
      if showa and h.a > rad(1.5) then
        local function mark(d, nv, w)
          k = k + 1
          local a = deg(math.atan(nv[2], nv[1]))
          local b = deg(math.atan(d[2], d[1]))
          b = a + (b - a + 540) % 360 - 180
          path(out, opts("lux angle"), arcpts(h.p, r, a, b))
          local txt = g[k] and "$" .. g[k] .. "$"
          if not txt then
            if h.kind ~= "refract" and k % 2 == 0 then txt = "$" .. (greek[k-1] or "") .. "'$"
            else txt = "$" .. (greek[k] or "") .. "$" end
          end
          if vals then txt = "$\\luxdeg{" .. K.fmt(deg(w), 1) .. "}$" end
          local mid = dir((a + b) / 2)
          node(out, opts("lux angle label"), add(h.p, mid, r + 0.27), txt)
        end
        local inv = { -h.n[1], -h.n[2] }
        mark({ -h.d1[1], -h.d1[2] }, h.n, h.a)
        if h.kind == "refract" then mark(h.d2, inv, h.b) else mark(h.d2, h.n, h.b) end
      end
    end
  end
end
local function extensions(W, out, R, m)
  if m.virtual then
    local p = R.points[#R.points]
    path(out, opts("lux virtual ray"), { p, add(p, R.d, -num(m.virtual, 3)) })
  end
  if m.extend then
    local p = R.points[2]
    if p then path(out, opts("lux virtual ray"), { p, add(p, R.d0, num(m.extend, 3)) }) end
  end
end

local function startdir(W, m)
  local p = point(W, m.from, { -5, 0 })
  local d = dir(num(m.angle, 0))
  if m.to then d = unit(sub(point(W, m.to), p)) end
  return p, d
end
cmd.ray = { opts = set(rayopts) }
function cmd.ray.build(W, m, args, rest)
  local e = { kind = "ray", name = autoname(W, m, "ray"), m = m, rest = rest }
  e.from, e.dir = startdir(W, m)
  e.r = raysetup(W, m)
  -- die Bauteile von jetzt zaehlen; spaetere aendern den Strahl nicht mehr
  e.paths = {}
  for i, nm in ipairs(e.r.list) do e.paths[i] = O.trace(W.world, e.from, e.dir, nm, e.r.trace) end
  local R = e.paths[floor((#e.paths + 1) / 2)]
  e.path = R
  local pts = finish(W, R, e.r.length)
  setpt(W, e, "start", e.from)
  for i = 1, #R.hits do setpt(W, e, tostring(i), R.points[i+1]) end
  setpt(W, e, "end", pts[#pts])
  if R.limit then warn(e.name .. ": nach " .. e.r.trace.hits .. " Treffern abgebrochen (max hits)") end
  return e
end
local function source(out, m, p)
  if on(m.source, false) then out[#out+1] = "\\node" .. opts("lux source") .. " at " .. P(p) .. " {};" end
end
function cmd.ray.draw(W, e, out)
  local m, r = e.m, e.r
  extensions(W, out, e.path, m)
  if r.white then whitepaths(W, out, e.paths, r, m, e.rest)
  else
    for i, R in ipairs(e.paths) do
      drawpath(W, out, R, opts("lux ray", r.colored and wlstyle(W, r.list[i]), e.rest), r, m)
    end
  end
  anglemarks(W, out, e.path, m)
  source(out, m, e.from)
  if m.label and m.label ~= true then label(out, m, add(e.from, e.dir, 0.4)) end
end

-- Buendel: parallel (width) oder von einem Punkt aus (spread oder towards)
cmd.beam = { opts = set(rayopts) }
function cmd.beam.build(W, m, args, rest)
  local e = { kind = "beam", name = autoname(W, m, "beam"), m = m, rest = rest, starts = {}, paths = {} }
  local p, d = startdir(W, m)
  local n = max(1, floor(num(m.n, 7)))
  local a, b
  if m.towards then
    local g = groups(m.towards)
    a, b = sub(point(W, g[1]), p), sub(point(W, g[2]), p)
  elseif m.spread then
    local w = deg(math.atan(d[2], d[1]))
    local s1, s2 = pair(m.spread, nil, nil)
    if not s1 then s2 = num(m.spread, 30) / 2; s1 = -s2 end
    a, b = w + s1, w + s2
  end
  local width = num(m.width, 2)
  for i = 1, n do
    local t = n == 1 and 0.5 or (i - 1) / (n - 1)
    local q, u = p, d
    if m.towards then u = unit(add(a, sub(b, a), t))
    elseif m.spread then u = dir(a + (b - a) * t)
    else q = add(p, perp(d), (t - 0.5) * width) end
    e.starts[i] = { q, u }
  end
  e.r = raysetup(W, m)
  for i, s in ipairs(e.starts) do
    e.paths[i] = {}
    for j, nm in ipairs(e.r.list) do e.paths[i][j] = O.trace(W.world, s[1], s[2], nm, e.r.trace) end
  end
  setpt(W, e, "start", p)
  return e
end
function cmd.beam.draw(W, e, out)
  local m, r = e.m, e.r
  local lines = trim(tostring(m.fill or ""))
  if on(m.fill, false) and not r.white then
    for j, nm in ipairs(r.list) do
      local st = opts("lux beam", r.colored and "fill=" .. wlcolor(W, nm), e.rest)
      for i = 1, #e.paths - 1 do
        local R, S = e.paths[i][j], e.paths[i+1][j]
        if same(R, S) then
          local A, B = finish(W, R, r.length), finish(W, S, r.length)
          for q = 1, #A - 1 do path(out, st, { A[q], A[q+1], B[q+1], B[q] }, true) end
        end
      end
    end
  end
  for i, set_ in ipairs(e.paths) do
    extensions(W, out, set_[floor((#set_ + 1) / 2)], m)
    if r.white then whitepaths(W, out, set_, r, m, e.rest)
    elseif lines ~= "only" or i == 1 or i == #e.paths then
      for j, R in ipairs(set_) do
        drawpath(W, out, R, opts("lux ray", r.colored and wlstyle(W, r.list[j]), e.rest), r, m)
      end
    end
  end
  source(out, m, e.starts[1][1])
end

------------------------------------------------------------------------
-- Ausfuehren
------------------------------------------------------------------------
function T.run(p)
  T.uselib(p.libs)
  local out = { K.cachehead(p.hash) }
  local flags = { solutions = p.solutions, bw = p.bw, lang = p.lang, outfile = p.outfile }
  local ok, err = pcall(function()
    local W = build(p.defs, p.scene, flags)
    local c = cmd[p.cmd]
    local m, rest = split(p.opts, c.opts)
    local e = c.build(W, m, p.args or {}, rest)
    if e then
      names(W, e, out)
      if on(m.draw, true) and not (m.solution and not p.solutions) then
        -- pos und dist: Beschriftungen heissen wie ihr Text; luxsetup (c.placed) verschiebt seine selbst
        W.places = Pl.both(m.pos, m.dist, W.m.pos, W.m.dist, warn)
        c.draw(W, e, out)
        if W.places and not c.placed then out = { Pl.nodes(table.concat(out, "\n"), W.places) } end
        for _, k in ipairs(W.places and W.places:unused() or {}) do warn("pos/dist: keine Beschriftung " .. k) end
      end
    end
  end)
  if not ok then warn(tostring(err)) end
  local f = assert(io.open(p.outfile, "w"))
  f:write(table.concat(out, "\n"), "\n")
  f:close()
end

------------------------------------------------------------------------
-- 7. Werte
------------------------------------------------------------------------
local function N(x)
  if x == nil then return "\\luxtext{??}" end
  if x == huge or x == -huge then return "\\luxtext{\\ensuremath{" .. (x < 0 and "-" or "") .. "\\infty}}" end
  return "\\luxnum{" .. K.fmt(x, 6) .. "}"
end
local function text(s) return "\\luxtext{" .. s .. "}" end
local function L_(lang, de, en) return text(lang == "de" and de or en) end

local imgkeys = {}
function imgkeys.g(e, s) return s * e.steps[1].base.g end
function imgkeys.b(e, s) return (s < 0 and e.L.kind == "mirror" and -1 or 1) * e.b end
function imgkeys.scale(e, s) return e.infinite and huge or e.scale and -s * e.scale end
function imgkeys.G(e) return e.G end
function imgkeys.B(e, s) return e.infinite and huge or e.scale and -s * e.scale * e.G end

function T.value(defs, scene, name, key, lang, libs)
  T.uselib(libs)
  local W = build(defs, scene, { lang = lang })
  name, key = trim(name), trim(key)
  local cart = W.sign == "cartesian"
  local s = cart and -1 or 1
  local names_ = list(name)
  if #names_ > 1 then                                -- System duenner oder dicker Linsen
    local M, x, f = { 1, 0, 0, 1 }, nil, nil
    local first
    for _, n in ipairs(names_) do
      local L = W.ent[n]
      if not L or L.kind ~= "lens" then warn("\\luxValue: Linse '" .. n .. "' unbekannt"); return N(nil) end
      if x then M = O.mul(O.space(dot(sub(L.F.p(L.h1, 0), x), L.F.u)), M) else first = L.F.p(L.h1, 0) end
      M = O.mul(O.thin(L.f), M)
      x = L.F.p(L.h2, 0)
    end
    local ff, a, b = O.cardinal(M)
    if key == "f" then return N(ff) elseif key == "D" then return N(100 / ff)
    elseif key == "back focus" then return N(ff + b) end
    warn("\\luxValue: '" .. key .. "' unbekannt"); return N(nil)
  end
  local pn, xy = key:match("^([xy])$")
  if pn and W.pts[name] then return N(W.pts[name][pn == "x" and 1 or 2]) end
  local e = W.ent[name]
  if not e then warn("\\luxValue: '" .. name .. "' unbekannt"); return N(nil) end
  if e.values and e.values[key] ~= nil then
    local v = e.values[key]
    if type(v) == "table" then return L_(lang, v[1], v[2]) end
    return N(v)
  end
  local im = e.kind == "image" and e or e.image
  if key == "f" and e.f then return N(cart and e.kind == "mirror" and -e.f or e.f) end
  if key == "D" and e.f then return N(100 / e.f) end
  if key == "n" and e.n then return N(e.n) end
  if im and imgkeys[key] then return N(imgkeys[key](im, s)) end
  if im and key == "type" then
    if im.infinite then return L_(lang, "im Unendlichen", "at infinity") end
    return im.virtual and L_(lang, "virtuell", "virtual") or L_(lang, "reell", "real")
  end
  if im and key == "orientation" then
    return (im.scale or 1) < 0 and L_(lang, "umgekehrt", "inverted") or L_(lang, "aufrecht", "upright")
  end
  if e.kind == "lens" then
    if key == "R1" then return N(e.R1 and abs(e.R1) == huge and huge or e.R1) end
    if key == "R2" then return N(e.R2 and (abs(e.R2) == huge and huge or cart and e.R2 or -e.R2)) end
    if key == "thickness" then return N(e.d) end
    if key == "height" then return N(2 * e.H) end
  elseif e.kind == "mirror" and key == "R" then return N(e.f == huge and huge or abs(2 * e.f))
  end
  if e.n and e.n0 then
    if key == "critical angle" then
      local a = O.critical(max(e.n, e.n0), min(e.n, e.n0)); return N(a and deg(a)) end
    if key == "brewster angle" then return N(deg(O.brewster(e.n0, e.n))) end
    if key == "minimum deviation" and e.apex then
      local a = O.mindeviation(e.apex, e.n / e.n0); return N(a and deg(a)) end
  end
  if e.kind == "ray" then
    local R = e.path
    if key == "deviation" then
      local a, b = R.d0, R.d
      return N(abs(deg(math.atan(a[1] * b[2] - a[2] * b[1], dot(a, b)))))
    elseif key == "hits" then return N(#R.hits)
    elseif key == "optical length" then return N(R.optical)
    elseif key == "direction" then return N(deg(math.atan(R.d[2], R.d[1])))
    end
    local w, i = key:match("^(%a+) (%d+)$")
    local h = i and R.hits[tonumber(i)]
    if h and w == "in" then return N(deg(h.a)) end
    if h and w == "out" then return N(h.b and deg(h.b)) end
    if h and w == "reflectance" then
      local a, b = O.fresnel(h.a, h.n1, h.n2); return N((a + b) / 2) end
  end
  warn("\\luxValue: '" .. key .. "' gibt es bei '" .. name .. "' nicht")
  return N(nil)
end

-- Formeln ohne Szene: \luxCalc{<Groesse>}{<Optionen>}
local calcs = {}
T.calcs = calcs
local function idx(v, nm, d)
  local mat, err = O.material(v or d)
  if not mat then warn(err); return 1 end
  return mat.n(nm)
end
calcs.index = function(m, nm) return idx(m.glass, nm, "BK7") end
calcs.abbe = function(m) local a = O.material(m.glass or "BK7") return a and O.abbe(a) end
calcs.refraction = function(m, nm)
  local b = O.snell(rad(num(m.angle, 30)), idx(m.from, nm, 1), idx(m.to, nm, 1.5)); return b and deg(b) end
calcs["critical angle"] = function(m, nm)
  local b = O.critical(idx(m.from, nm, 1.5), idx(m.to, nm, 1)); return b and deg(b) end
calcs["brewster angle"] = function(m, nm) return deg(O.brewster(idx(m.from, nm, 1), idx(m.to, nm, 1.5))) end
calcs.reflectance = function(m, nm)
  local s, p = O.fresnel(rad(num(m.angle, 0)), idx(m.from, nm, 1), idx(m.to, nm, 1.5))
  local w = trim(tostring(m.polarization or "mean"))
  return w == "s" and s or w == "p" and p or (s + p) / 2 end
calcs["minimum deviation"] = function(m, nm)
  local b = O.mindeviation(rad(num(m.apex, 60)), idx(m.glass, nm, "BK7")); return b and deg(b) end
calcs["focal length"] = function(m, nm)
  local R1, R2 = num(m.R1, huge), -num(m.R2, huge)
  return (O.thicklens(R1, R2, num(m.thickness, 0), idx(m.glass, nm, "BK7"), idx(m.medium, nm, 1))) end
calcs.image = function(m) return O.image(num(m.f, 1), num(m.g, 2)) end
function T.calc(what, str, libs)
  T.uselib(libs)
  local m = K.parse(str).map
  local c = calcs[trim(what)]
  if not c then warn("\\luxCalc: '" .. what .. "' unbekannt"); return N(nil) end
  return N(c(m, wavelength(m.wavelength, 587.56)))
end
function T.rgb(l, kind)
  local r, g, b = (kind == "cie" and C.spectral_rgb or C.wl_rgb)(num(l, 550))
  return string.format("%.4f,%.4f,%.4f", r, g, b)
end

-- Farbe aus \luxColorOf fuer \definecolor (Bibliothek color)
function T.colorof(defs, name, libs)
  T.uselib(libs)
  return T.colorvalue(defs, name)
end

-- Aufgabentext, Loesungsweg oder Blatt (Bibliothek worksheet)
function T.tasktext(what, def, opt, lang, sol, libs)
  T.uselib(libs)
  return T.taskbody(what, def, opt, lang, sol)
end

return T
