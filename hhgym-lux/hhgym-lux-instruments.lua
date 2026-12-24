-- hhgym-lux-instruments.lua -- Bibliothek instruments: optische Instrumente
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Jedes Instrument ist ein Eintrag T.cmd.<name>. Es setzt sich mit T.part aus
-- Bauteilen des Kerns zusammen (<name>-objective, <name>-eyepiece ...) und
-- legt seine Kennwerte in e.values ab (Abfrage mit \luxValue).
return function(T)
local K, O = T.K, T.O
local cmd, set, num, on, list, warn = T.cmd, T.set, T.num, T.on, T.list, T.warn
local V, out_ = T.vec, T.out
local add, sub, dot, unit, dir = V.add, V.sub, V.dot, V.unit, V.dir
local path, opts, coord = out_.path, out_.opts, out_.coord
local abs, sqrt, max, min, huge, rad, deg = math.abs, math.sqrt, math.max, math.min, math.huge, math.rad, math.deg
local tan, trim = math.tan, K.trim

local function n8(x) return x == huge and "inf" or string.format("%.10g", x) end
-- Optionstext aus Paaren: o{ f = 2, height = 3 }
local function o(t)
  local r = {}
  for k, v in pairs(t) do r[#r+1] = k .. "=" .. (type(v) == "number" and n8(v) or tostring(v)) end
  table.sort(r)
  return table.concat(r, ",")
end
local function xy(p) return "(" .. n8(p[1]) .. "," .. n8(p[2]) .. ")" end
local function name(W, m, kind)
  if m.name and m.name ~= true then return trim(K.stripbraces(m.name)) end
  W.count = (W.count or 0) + 1
  return "lux-" .. kind .. "-" .. W.count
end
local function start(W, m, args, kind, rest)
  local p = T.point(W, args[1], { 0, 0 })
  local e = { kind = kind, name = name(W, m, kind), m = m, rest = rest, o = p, values = {} }
  T.setpt(W, e, "", p)
  function e.p(x, y) return { p[1] + x, p[2] + (y or 0) } end
  return e
end
-- Strahlen { {Punkt, Richtung}, ... } verfolgen
local function trace(W, starts, hits)
  local r = {}
  for i, s in ipairs(starts) do r[i] = O.trace(W.world, s[1], s[2], W.nm, { hits = hits or 60 }) end
  return r
end
local function draw(W, out, paths, a)
  a = a or {}
  local pts = {}
  for i, R in ipairs(paths) do pts[i] = T.finish(W, R, a.length or 1.5) end
  if a.fill then
    for i = 1, #pts - 1 do
      local A, B = pts[i], pts[i+1]
      if #A == #B then
        for q = 1, #A - 1 do path(out, opts("lux beam", a.fillstyle, a.rest), { A[q], A[q+1], B[q+1], B[q] }, true) end
      end
    end
  end
  for _, p in ipairs(pts) do
    path(out, opts("lux ray", a.style, a.rest), p)
    T.arrows(out, p, opts("lux ray", a.style, a.rest), a.arrows)
  end
end
-- Parallelbuendel, das bei x = x1 die Oeffnung D ausfuellt, Neigung w (Grad)
local function parallel(p0, x0, x1, D, w, n)
  local s, t = {}, tan(rad(w))
  for i = 1, n do
    local y = n == 1 and 0 or -D / 2 + D * (i - 1) / (n - 1)
    s[i] = { { p0[1] + x0, p0[2] + y + (x0 - x1) * t }, dir(w) }
  end
  return s
end
T.instr = { o = o, xy = xy, start = start, trace = trace, draw = draw, parallel = parallel }

-- Augensymbol: Pupille bei p, Blick entgegen der Lichtrichtung w (Grad)
function T.eyesymbol(out, p, w, s)
  s = s or 0.5
  local u, v = dir(w), dir(w + 90)
  local function q(x, y) return "(" .. out_.f4(p[1] + s * (x * u[1] + y * v[1])) .. ","
    .. out_.f4(p[2] + s * (x * u[2] + y * v[2])) .. ")" end
  out[#out+1] = "\\path" .. opts("lux eye iris") .. " " .. q(0.02, 0.24) .. " .. controls " .. q(-0.16, 0.1) .. " and "
    .. q(-0.16, -0.1) .. " .. " .. q(0.02, -0.24) .. " .. controls " .. q(0.12, -0.1) .. " and " .. q(0.12, 0.1)
    .. " .. " .. q(0.02, 0.24) .. " -- cycle;"
  out[#out+1] = "\\path" .. opts("lux eye") .. " " .. q(-0.12, 0.5) .. " .. controls " .. q(0.35, 0.4) .. " and "
    .. q(0.8, 0.2) .. " .. " .. q(1.1, 0) .. " .. controls " .. q(0.8, -0.2) .. " and " .. q(0.35, -0.4) .. " .. " .. q(-0.12, -0.5) .. ";"
  out[#out+1] = "\\path" .. opts("lux eye") .. " " .. q(0.1, 0.44) .. " .. controls " .. q(-0.2, 0.25) .. " and "
    .. q(-0.2, -0.25) .. " .. " .. q(0.1, -0.44) .. ";"
end
cmd.eyesymbol = { opts = set("angle,size") }
function cmd.eyesymbol.build(W, m, args, rest) return start(W, m, args, "eyesymbol", rest) end
function cmd.eyesymbol.draw(W, e, out)
  T.eyesymbol(out, e.o, num(e.m.angle, 0), num(e.m.size, 0.6)); T.label(out, e.m, e.o)
end

local rayopts = "rays,principal rays,bundle,fill,length,eye,object height,"
local function imageopts(m, default)
  local t = {}
  for _, k in ipairs{ "rays", "principal rays", "bundle", "fill", "length" } do
    if m[k] ~= nil then t[#t+1] = m[k] == true and k or k .. "=" .. (m[k]:find("^{") and m[k] or "{" .. m[k] .. "}") end
  end
  if not (m.rays or m["principal rays"] or m.bundle) then t[#t+1] = default end
  if not m.length then t[#t+1] = "length=1.8" end
  return table.concat(t, ",")
end

------------------------------------------------------------------------
-- Lupe
------------------------------------------------------------------------
cmd.loupe = { opts = set(rayopts .. "f,g,height,near point,eye distance") }
function cmd.loupe.build(W, m, args, rest)
  local e = start(W, m, args, "loupe", rest)
  local f, h = num(m.f, 2.5), num(m["object height"], 0.8)
  local g, s0 = num(m.g, f), num(m["near point"], 25)
  local a = num(m["eye distance"], 1.8)
  T.part(W, e, "lens", o{ name = e.name .. "-lens", f = f, height = num(m.height, 3) }, { xy(e.o) })
  T.part(W, e, "object", o{ name = e.name .. "-G", height = h }, { xy(e.p(-g)) })
  local im = T.part(W, e, "image", imageopts(m, "rays={parallel,center}") .. "," .. rest, { e.name .. "-lens", e.name .. "-G" })
  local b = im.b
  e.eye = e.p(a)
  T.setpt(W, e, "eye", e.eye)
  e.values = { f = f, g = g, b = b, magnification = b == huge and s0 / f or abs(b / g) * s0 / (abs(b) + a) }
  if g > f then warn(e.name .. ": Gegenstand ausserhalb der Brennweite, das ist keine Lupe") end
  return e
end
function cmd.loupe.draw(W, e, out)
  T.drawparts(W, e, out)
  if on(e.m.eye, true) then T.eyesymbol(out, e.eye, 0, 0.7) end
  T.label(out, e.m, e.p(0, num(e.m.height, 3) / 2))
end

------------------------------------------------------------------------
-- Mikroskop
------------------------------------------------------------------------
cmd.microscope = { opts = set(rayopts .. "f1,f2,tube,height,near point,final") }
function cmd.microscope.build(W, m, args, rest)
  local e = start(W, m, args, "microscope", rest)
  local f1, f2, t = num(m.f1, 1), num(m.f2, 1.6), num(m.tube, 3.5)
  local s0, H, h = num(m["near point"], 25), num(m.height, 1.2), num(m["object height"], 0.3)
  local final = m.final and num(m.final, huge) or huge            -- Abstand des Endbilds vom Okular
  local b1 = f1 + t
  local g1 = O.image(f1, b1)
  local g2 = final == huge and f2 or f2 * final / (f2 + final)
  local L = b1 + g2
  local h1 = b1 / g1 * h
  local slope = (h1 + H / 2) / b1
  local H2 = 2.3 * (h1 + slope * g2)
  local A, B, G = e.name .. "-objective", e.name .. "-eyepiece", e.name .. "-G"
  T.part(W, e, "lens", o{ name = A, f = f1, height = H }, { xy(e.o) })
  T.part(W, e, "lens", o{ name = B, f = f2, height = H2 }, { xy(e.p(L)) })
  T.part(W, e, "object", o{ name = G, height = h }, { xy(e.p(-g1)) })
  local pupil = O.image(f2, L)
  if not m.length then m.length = n8(pupil * sqrt(1 + (slope * L / f2) ^ 2)) end
  T.part(W, e, "image", imageopts(m, "bundle=3") .. "," .. rest, { A .. "," .. B, G })
  e.eye = e.p(L + pupil)
  T.setpt(W, e, "eye", e.eye)
  e.values = { magnification = b1 / g1 * s0 / g2, ["objective scale"] = b1 / g1, ["eyepiece magnification"] = s0 / g2,
    g = g1, length = L, ["exit pupil"] = H * pupil / L, orientation = { "umgekehrt", "inverted" } }
  return e
end
function cmd.microscope.draw(W, e, out)
  T.drawparts(W, e, out)
  if on(e.m.eye, true) then T.eyesymbol(out, e.eye, 0, 0.7) end
end

------------------------------------------------------------------------
-- Fernrohre
------------------------------------------------------------------------
cmd.telescope = { opts = set("type,f1,f2,height,field angle,n,fill,length,lead,eye,tube,arrows,focus height,mirror distance,back focus,intermediate image") }
local tel = {}
function tel.kepler(W, e, m, f1, f2, D)
  local H2 = 0
  for _, w in ipairs(e.w) do
    for _, y in ipairs{ -D / 2, D / 2 } do
      H2 = max(H2, abs(y + (tan(rad(w)) - y / f1) * (f1 + f2)))
    end
  end
  e.L = f1 + f2
  T.part(W, e, "lens", o{ name = e.name .. "-objective", f = f1, height = D * 1.12 }, { xy(e.o) })
  T.part(W, e, "lens", o{ name = e.name .. "-eyepiece", f = f2, height = max(0.6, 2.3 * H2) }, { xy(e.p(e.L)) })
  if f2 > 0 then T.setpt(W, e, "F", e.p(f1)) end
  local pupil = f2 > 0 and O.image(f2, e.L) or 0.6
  e.eye, e.eyew, e.x0, e.x1 = e.p(e.L + pupil), 0, -e.lead, 0
end
tel.galilei = tel.kepler
function tel.newton(W, e, m, f1, f2, D)
  local s = num(m["focus height"], D / 2 + 0.5)               -- Hoehe des Brennpunkts ueber der Achse
  local x = -(f1 - s)
  T.part(W, e, "mirror", o{ name = e.name .. "-primary", type = "parabolic", f = f1, height = D * 1.05 }, { xy(e.o) })
  T.part(W, e, "mirror", o{ name = e.name .. "-secondary", height = 1.06 * sqrt(2) * D * s / f1 / (1 - D / (2 * f1)),
    between = "{" .. xy(e.o) .. "}{" .. xy(e.p(x, 1)) .. "}" }, { xy(e.p(x)) })
  T.part(W, e, "lens", o{ name = e.name .. "-eyepiece", f = f2, height = max(0.6, 1.5 * D * f2 / f1), angle = 90 }, { xy(e.p(x, s + f2)) })
  T.setpt(W, e, "F", e.p(x, s))
  e.eye, e.eyew, e.x0, e.x1, e.L = e.p(x, s + 2 * f2 + 0.3), 90, -(f1 + e.lead), 0, f1
  if on(m.tube, true) then
    local y, a = D / 2 + 0.16, max(0.35, 0.8 * D * f2 / f1)
    e.tubelines = { { e.p(x - 1, y), e.p(x - a, y), e.p(x - a, s + f2) }, { e.p(x + a, s + f2), e.p(x + a, y), e.p(0.25, y),
      e.p(0.25, -y), e.p(x - 1, -y) } }
  end
end
function tel.cassegrain(W, e, m, f1, f2, D)
  local d = num(m["mirror distance"], 0.72 * f1)
  local back = num(m["back focus"], 0.9)
  local p, q = f1 - d, d + back                                -- Abstaende des Fangspiegels zu den Brennpunkten
  if q <= p then warn(e.name .. ": Fangspiegel zu nah am Brennpunkt des Hauptspiegels"); q = p * 1.5 end
  local mm = q / p
  local Ds = D * p / f1 * 1.1
  T.part(W, e, "mirror", o{ name = e.name .. "-primary", type = "parabolic", f = f1, height = D * 1.05,
    hole = max(0.2, 1.7 * Ds * back / q) }, { xy(e.o) })
  T.part(W, e, "mirror", o{ name = e.name .. "-secondary", type = "convex", f = p * q / (q - p),
    k = -((mm + 1) / (mm - 1)) ^ 2, height = Ds, angle = 180 }, { xy(e.p(-d)) })
  T.part(W, e, "lens", o{ name = e.name .. "-eyepiece", f = f2, height = max(0.6, 1.8 * Ds * f2 / q) }, { xy(e.p(back + f2)) })
  T.setpt(W, e, "F", e.p(back))
  e.eye, e.eyew, e.x0, e.x1, e.L = e.p(back + 2 * f2 + 0.3), 0, -(d + e.lead), 0, d + back + f2
  e.f = mm * f1
  if on(m.tube, true) then
    local y = D / 2 + 0.16
    e.tubelines = { { e.p(-d - 0.5, y), e.p(0.25, y), e.p(0.25, 0.4), e.p(back, 0.4) },
      { e.p(-d - 0.5, -y), e.p(0.25, -y), e.p(0.25, -0.4), e.p(back, -0.4) } }
  end
end
function cmd.telescope.build(W, m, args, rest)
  local e = start(W, m, args, "telescope", rest)
  local ty = trim(tostring(m.type or "kepler"))
  if not tel[ty] then warn("\\luxTelescope: type=" .. ty .. " unbekannt"); ty = "kepler" end
  local mirror = ty == "newton" or ty == "cassegrain"
  local f1 = num(m.f1, mirror and 5 or 5.5)
  local f2 = num(m.f2, mirror and 0.7 or 1.4)
  if ty == "galilei" then f2 = -abs(f2) end
  local D = num(m.height, mirror and 2.4 or 1.8)
  e.D, e.w, e.lead, e.f = D, {}, num(m.lead, 1.6), f1
  for _, x in ipairs(list(m["field angle"] or "0")) do e.w[#e.w+1] = num(x, 0) end
  tel[ty](W, e, m, f1, f2, D)
  T.setpt(W, e, "eye", e.eye)
  local n = math.floor(num(m.n, mirror and 8 or 3))
  e.beams = {}
  for i, w in ipairs(e.w) do
    e.beams[i] = trace(W, parallel(e.o, e.x0, e.x1, D * (mirror and 0.98 or 0.92), w, n))
  end
  e.ty = ty
  e.values = { magnification = abs(e.f / f2), f = e.f, length = e.L, ["exit pupil"] = abs(D * f2 / e.f),
    orientation = ty == "galilei" and { "aufrecht", "upright" } or { "umgekehrt", "inverted" } }
  e.f1 = f1
  return e
end
function cmd.telescope.draw(W, e, out)
  local m = e.m
  for _, l in ipairs(e.tubelines or {}) do path(out, opts("lux housing"), l) end
  T.drawparts(W, e, out)
  if e.ty == "kepler" and on(m["intermediate image"], true) then
    for _, w in ipairs(e.w) do
      if abs(w) > 1e-6 then path(out, opts("lux image", "lux intermediate image"), { e.p(e.f1), e.p(e.f1, e.f1 * tan(rad(w))) }) end
    end
  end
  for i, b in ipairs(e.beams) do
    draw(W, out, b, { style = "lux beam " .. ((i - 1) % 3 + 1), fill = on(m.fill, false), fillstyle = "lux beam fill " .. ((i - 1) % 3 + 1),
      arrows = m.arrows, length = num(m.length, max(1.3, V.len(sub(e.eye, W.pts[e.name .. "-eyepiece"])))), rest = e.rest })
  end
  if on(m.eye, true) then T.eyesymbol(out, e.eye, e.eyew, 0.7) end
end

------------------------------------------------------------------------
-- Auge
------------------------------------------------------------------------
cmd.eye = { opts = set("type,r,object,glasses,glasses distance,n,pupil,labels,lead,rays,fill,accommodation,focus") }
local eyelen = { normal = 1, myopic = 1.2, hyperopic = 0.85, presbyopic = 1 }
function cmd.eye.build(W, m, args, rest)
  local e = start(W, m, args, "eye", rest)
  local ty = trim(tostring(m.type or "normal"))
  if not eyelen[ty] then warn("\\luxEye: type=" .. ty .. " unbekannt"); ty = "normal" end
  local r = num(m.r, 1.2)
  local f0 = 1.62 * r
  local l = f0 * eyelen[ty]
  local D = m.object and num(m.object, huge) or huge              -- Gegenstandsweite
  local inv = function(x) return x == huge and 0 or 1 / x end
  local far = 1 / f0 - 1 / l                                      -- Kehrwert des Fernpunkts
  local f = f0
  local acc = m.accommodation == nil and ty ~= "presbyopic" or on(m.accommodation, false)
  local need = inv(D) - far                                       -- fehlende Brechkraft
  local gl = on(m.glasses, false)
  if acc and not gl and need > 1e-9 and ty ~= "hyperopic" then f = 1 / (1 / f0 + need) end
  e.r, e.l, e.ty = r, l, ty
  local ph = num(m.pupil, 0.85 * r)
  if gl then
    local a = num(m["glasses distance"], 0.9 * r)
    local gf = abs(far) < 1e-12 and huge or 1 / far
    local b = gf == huge and huge or -(gf - a)
    local p = inv(D == huge and huge or D - a) + (b == huge and 0 or 1 / b)
    if abs(p) > 1e-9 then
      e.fg = 1 / p
      T.part(W, e, "lens", o{ name = e.name .. "-glasses", f = 1 / p, height = 1.9 * r, plane = "false" }, { xy(e.p(-a)) })
    end
  end
  T.part(W, e, "lens", o{ name = e.name .. "-lens", f = f, height = 1.05 * r, plane = "false" }, { xy(e.o) })
  local ax = (l + 0.35 * r) / 2
  e.ax, e.c = ax, e.p(l - ax)
  W.world:add{ kind = "retina", surfaces = { { t = "conic", o = e.p(l), u = { 1, 0 }, c = -ax / r ^ 2, k = r * r / (ax * ax) - 1,
    h = 0.97 * r, act = "absorb" } } }
  T.setpt(W, e, "retina", e.p(l))
  local n = math.floor(num(m.n, 3))
  local s = {}
  if on(m.rays, true) then
    if D == huge then s = parallel(e.o, -num(m.lead, 2.4 * r), 0, ph, 0, n)
    else
      local q = e.p(-D)
      for i = 1, n do
        local x = gl and num(m["glasses distance"], 0.9 * r) or 0
        s[i] = { q, unit(sub(e.p(-x, n == 1 and 0 or -ph / 2 + ph * (i - 1) / (n - 1)), q)) }
      end
    end
  end
  e.paths = trace(W, s)
  e.values = { f = f, ["far point"] = abs(far) < 1e-12 and huge or 1 / far, ["glasses f"] = e.fg or huge, length = l }
  return e
end
function cmd.eye.draw(W, e, out)
  local m, r, l, q = e.m, e.r, e.l, out_.P
  local f4 = out_.f4
  out[#out+1] = "\\path" .. opts("lux eyeball", e.rest) .. " " .. q(e.c) .. " ellipse[x radius=" .. f4(e.ax) .. ", y radius=" .. f4(r) .. "];"
  local function ell(a, b, n)
    local t = {}
    for i = 0, n do
      local w = rad(a + (b - a) * i / max(1, n))
      t[#t+1] = { e.c[1] + e.ax * math.cos(w), e.c[2] + r * math.sin(w) }
    end
    return t
  end
  local A, B = ell(145, 145, 0)[1], ell(215, 215, 0)[1]
  local x0 = e.c[1] - e.ax - 0.28 * r
  out[#out+1] = "\\path" .. opts("lux cornea") .. " " .. q(A) .. " .. controls " .. q{ x0, A[2] * 0.75 + B[2] * 0.25 } .. " and "
    .. q{ x0, A[2] * 0.25 + B[2] * 0.75 } .. " .. " .. q(B) .. ";"
  local nv = ell(-24, -24, 0)[1]
  out[#out+1] = "\\path" .. opts("lux optic nerve") .. " " .. q(nv) .. " -- " .. q{ nv[1] + 0.45 * r, nv[2] - 0.2 * r } .. ";"
  path(out, opts("lux retina"), ell(-75, 75, 30))
  path(out, opts("lux iris"), { e.p(-0.12 * r, 0.52 * r), e.p(-0.12 * r, 0.86 * r) })
  path(out, opts("lux iris"), { e.p(-0.12 * r, -0.52 * r), e.p(-0.12 * r, -0.86 * r) })
  T.drawparts(W, e, out)
  draw(W, out, e.paths, { rest = "", fill = on(m.fill, false) })
  if on(m.focus, true) then                                      -- Schnittpunkt hinter der Netzhaut
    for _, R in ipairs(e.paths) do
      local p = R.points[#R.points]
      local y = p[2] - e.o[2]
      if R.stopped and y * R.d[2] < -1e-6 and abs(y) > 0.02 * r then
        path(out, opts("lux virtual ray"), { p, add(p, R.d, -y / R.d[2]) })
      end
    end
  end
  if on(m.labels, false) then
    local de = W.lang == "de"
    local function lab(p, d, t)
      local b = add(p, d)
      path(out, opts("lux pointer"), { p, b })
      out_.node(out, opts("lux label", d[2] > 0 and "above" or "below"), b, t)
    end
    lab(e.p(-0.36 * r, 0.3 * r), { -0.75 * r, 0.95 * r }, de and "Hornhaut" or "cornea")
    lab(e.p(-0.12 * r, 0.72 * r), { 0.05 * r, 0.75 * r }, "Iris")
    lab(e.p(0, -0.42 * r), { -0.35 * r, -0.95 * r }, de and "Linse" or "lens")
    lab(ell(50, 50, 0)[1], { 0.35 * r, 0.45 * r }, de and "Netzhaut" or "retina")
    lab({ nv[1] + 0.3 * r, nv[2] - 0.13 * r }, { 0.15 * r, -0.75 * r }, de and "Sehnerv" or "optic nerve")
  end
  T.label(out, m, { e.c[1], e.c[2] + r })
end

------------------------------------------------------------------------
-- Kamera und Projektor
------------------------------------------------------------------------
cmd.camera = { opts = set(rayopts .. "f,g,opening,sensor,body") }
function cmd.camera.build(W, m, args, rest)
  local e = start(W, m, args, "camera", rest)
  local f, g, D = num(m.f, 1.6), num(m.g, 6), num(m.opening, 1.1)
  if g <= f then warn(e.name .. ": Gegenstand innerhalb der Brennweite"); g = 2 * f end
  local b = O.image(f, g)
  e.b, e.S = b, num(m.sensor, 1.6)
  local h = num(m["object height"], 1.4)
  T.part(W, e, "lens", o{ name = e.name .. "-lens", f = f, height = D }, { xy(e.o) })
  T.part(W, e, "object", o{ name = e.name .. "-G", height = h }, { xy(e.p(-g)) })
  T.part(W, e, "image", imageopts(m, "bundle=3") .. (m.length and "" or ",length=0") .. "," .. rest, { e.name .. "-lens", e.name .. "-G" })
  T.part(W, e, "screen", o{ name = e.name .. "-sensor", height = e.S }, { xy(e.p(b)) })
  e.D = D
  e.values = { f = f, g = g, b = b, scale = b / g, ["f-number"] = f / D }
  return e
end
function cmd.camera.draw(W, e, out)
  if on(e.m.body, true) then
    local H, d, x = max(e.S, e.D) / 2 + 0.3, e.D / 2, 0.22
    path(out, opts("lux housing", "lux camera body"), { e.p(-x, d), e.p(-x, d + 0.12), e.p(0.35, d + 0.12), e.p(0.35, H), e.p(e.b + 0.2, H),
      e.p(e.b + 0.2, -H), e.p(0.35, -H), e.p(0.35, -d - 0.12), e.p(-x, -d - 0.12), e.p(-x, -d) })
  end
  T.drawparts(W, e, out)
  T.label(out, e.m, e.p(e.b / 2, max(e.S, e.D) / 2 + 0.3))
end

cmd.projector = { opts = set("f,b,object height,n,fill,lamp,screen") }
function cmd.projector.build(W, m, args, rest)
  local e = start(W, m, args, "projector", rest)
  local f, b, h = num(m.f, 1.5), num(m.b, 7), num(m["object height"], 0.7)
  if b <= f then warn(e.name .. ": Schirm innerhalb der Brennweite"); b = 3 * f end
  local g = O.image(f, b)
  local c, gl = g + 0.45, num(m.lamp, 1.5)                        -- Kondensor, Lampe davor
  local bc = c
  local B = b / g * h
  local H = 1.3 * h * bc / g
  T.part(W, e, "lens", o{ name = e.name .. "-condenser", f = 1 / (1 / gl + 1 / bc), height = H }, { xy(e.p(-c)) }, true)
  T.part(W, e, "object", o{ name = e.name .. "-G", height = -h }, { xy(e.p(-g, h / 2)) })
  T.part(W, e, "lens", o{ name = e.name .. "-lens", f = f, height = 1.1 }, { xy(e.o) })
  T.part(W, e, "image", "", { e.name .. "-lens", e.name .. "-G" })
  T.part(W, e, "screen", o{ name = e.name .. "-screen", height = num(m.screen, B * 1.35) }, { xy(e.p(b)) })
  e.lamp, e.x, e.H = e.p(-c - gl), -c, H
  T.setpt(W, e, "lamp", e.lamp)
  local n, s = math.floor(num(m.n, 5)), {}
  local y = h / 2 * bc / g                                          -- Randstrahl durch den Rand des Dias
  for i = 1, n do s[i] = { e.lamp, unit(sub(e.p(-c, n == 1 and 0 or -y + 2 * y * (i - 1) / (n - 1)), e.lamp)) } end
  e.paths = trace(W, s)
  e.values = { f = f, g = g, b = b, scale = b / g }
  return e
end
function cmd.projector.draw(W, e, out)
  local m, H = e.m, e.H / 2
  -- Kondensor: zwei plankonvexe Linsen, gewoelbte Seiten zueinander
  for _, s in ipairs{ -1, 1 } do
    local t = {}
    for i = 0, 20 do local y = -H + 2 * H * i / 20; t[#t+1] = e.p(e.x + s * (0.02 + 0.2 * (y / H) ^ 2), y) end
    t[#t+1], t[#t+2] = e.p(e.x + s * 0.24, H), e.p(e.x + s * 0.24, -H)
    path(out, opts("lux glass"), t, true)
  end
  path(out, opts("lux mirror"), T.arcpts(e.lamp, 0.6, 130, 230))
  draw(W, out, e.paths, { style = "lux lamp ray", fillstyle = "lux lamp beam", fill = on(m.fill, true), rest = e.rest })
  out[#out+1] = "\\node" .. opts("lux source") .. " at " .. out_.P(e.lamp) .. " {};"
  T.drawparts(W, e, out)
end

------------------------------------------------------------------------
-- Lichtleiter: gerade, danach wahlweise ein Bogen und wieder gerade
------------------------------------------------------------------------
cmd.fiber = { opts = set("core,cladding,length,width,cladding width,bend,bend radius,angles,lead,end,colors") }
local function guide(e, w, L1, Rb, bend, L2, mat)
  local a = math.rad(bend)
  local c = e.p(L1, Rb)
  local u = { math.cos(a), math.sin(a) }
  local v = { -u[2], u[1] }
  local E = { c[1] + Rb * math.sin(a), c[2] - Rb * math.cos(a) }    -- Ende des Bogens
  local function q(x, y) return { E[1] + x * u[1] + y * v[1], E[2] + x * u[2] + y * v[2] } end
  local s = { { t = "seg", a = e.p(0, -w), b = e.p(0, w) }, { t = "seg", a = q(L2, -w), b = q(L2, w) } }
  for _, y in ipairs{ -w, w } do
    s[#s+1] = { t = "seg", a = e.p(0, y), b = e.p(L1, y) }
    if bend > 0 then s[#s+1] = { t = "circle", c = c, r = Rb - y, a1 = -90, a2 = bend - 90 } end
    if L2 > 0 then s[#s+1] = { t = "seg", a = q(0, y), b = q(L2, y) } end
  end
  local g = { kind = "medium", mat = mat, surfaces = s }
  function g.inside(x, y)
    local X, Y = x - e.o[1], y - e.o[2]
    if X >= 0 and X <= L1 and abs(Y) < w then return true end
    if bend > 0 then
      local dx, dy = x - c[1], y - c[2]
      local ph = (math.deg(math.atan(dy, dx)) + 90) % 360
      if ph <= bend and abs(sqrt(dx * dx + dy * dy) - Rb) < w then return true end
    end
    local ex, ey = x - E[1], y - E[2]
    local p, h = ex * u[1] + ey * u[2], ex * v[1] + ey * v[2]
    return p >= 0 and p <= L2 and abs(h) < w
  end
  local up, lo = { e.p(0, w) }, { e.p(0, -w) }
  if bend > 0 then
    for _, x in ipairs(T.arcpts(c, Rb - w, -90, bend - 90, 24)) do up[#up+1] = x end
    for _, x in ipairs(T.arcpts(c, Rb + w, -90, bend - 90, 24)) do lo[#lo+1] = x end
  end
  up[#up+1], lo[#lo+1] = q(L2, w), q(L2, -w)
  for i = #lo, 1, -1 do up[#up+1] = lo[i] end
  g.outline, g.stop = up, q(L2, 0)
  return g
end
function cmd.fiber.build(W, m, args, rest)
  local e = start(W, m, args, "fiber", rest)
  local n1, n2 = T.material(W, m.core or "1.5"), T.material(W, m.cladding or "1.4")
  local w, d = num(m.width, 0.7) / 2, num(m["cladding width"], 0.3)
  local L, bend = num(m.length, 7), num(m.bend, 0)
  local Rb = num(m["bend radius"], 3)
  if bend > 0 and Rb <= w + d then warn(e.name .. ": Biegeradius zu klein"); Rb = 2 * (w + d) end
  local L1, L2 = L, 0
  if bend > 0 then L1 = max(0.5, (L - rad(bend) * Rb) / 2); L2 = L1 end
  e.clad = guide(e, w + d, L1, Rb, bend, L2, n2)
  e.core = guide(e, w, L1, Rb, bend, L2, n1)
  W.world:add(e.clad); W.world:add(e.core)
  T.setpt(W, e, "end", e.core.stop)
  local a, b, n0 = n1.n(W.nm), n2.n(W.nm), W.world.n0.n(W.nm)
  local NA = a > b and sqrt(a * a - b * b) or 0
  e.values = { ["numerical aperture"] = NA, ["acceptance angle"] = deg(math.asin(min(1, NA / n0))),
    ["critical angle"] = a > b and deg(O.critical(a, b)) or huge, length = L }
  local s, lead = {}, num(m.lead, 1.3)
  for i, x in ipairs(list(m.angles or "15")) do
    local u = dir(num(x, 0))
    s[i] = { add(e.o, u, -lead / max(0.2, u[1])), u }
  end
  e.paths = trace(W, s, 400)
  return e
end
function cmd.fiber.draw(W, e, out)
  path(out, opts("lux cladding", e.rest), e.clad.outline, true)
  path(out, opts("lux glass", "lux core", e.rest), e.core.outline, true)
  for i, R in ipairs(e.paths) do
    draw(W, out, { R }, { style = "lux beam " .. ((i - 1) % 3 + 1), length = num(e.m["end"], 1.3) })
  end
  T.label(out, e.m, e.p(1, num(e.m.width, 0.7) / 2 + num(e.m["cladding width"], 0.3)))
end
end
