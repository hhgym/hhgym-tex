-- hhgym-lux-phenomena.lua -- Bibliothek phenomena: Naturphaenomene und Abbildungsfehler
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Eintraege T.cmd.<name> wie in hhgym-lux.lua, Kennwerte in e.values.
return function(T)
local K, O = T.K, T.O
local cmd, set, num, on, list, warn = T.cmd, T.set, T.num, T.on, T.list, T.warn
local V, U = T.vec, T.out
local add, sub, dot, unit, dir, perp, len = V.add, V.sub, V.dot, V.unit, V.dir, V.perp, V.len
local path, opts, node, f4, P = U.path, U.opts, U.node, U.f4, U.P
local abs, sqrt, max, min, huge = math.abs, math.sqrt, math.max, math.min, math.huge
local rad, deg, sin, cos, tan = math.rad, math.deg, math.sin, math.cos, math.tan
local trim = K.trim
local function tanh(x) local q = math.exp(2 * max(-40, min(40, x))) return (q - 1) / (q + 1) end

local function start(W, m, args, kind, rest)
  local p = T.point(W, args[1], { 0, 0 })
  local n
  if m.name and m.name ~= true then n = trim(K.stripbraces(m.name))
  else W.count = (W.count or 0) + 1; n = "lux-" .. kind .. "-" .. W.count end
  local e = { kind = kind, name = n, m = m, rest = rest, o = p, values = {} }
  T.setpt(W, e, "", p)
  function e.p(x, y) return { p[1] + x, p[2] + (y or 0) } end
  return e
end
local function word(W, de, en) return W.lang == "de" and de or en end
local function text(m, key, i, default)      -- eigene Beschriftungen: labels={{a}{b}}
  local g = type(m[key]) == "string" and T.groups(m[key]) or {}
  return g[i] or default
end
-- Schnitt zweier Geraden p + s u, q + t v
local function meet(p, u, q, v)
  local den = u[1] * v[2] - u[2] * v[1]
  if abs(den) < 1e-14 then return nil end
  local w = sub(q, p)
  return add(p, u, (w[1] * v[2] - w[2] * v[1]) / den)
end
local function strip(W, out, A, B, from, nm, style)   -- Farbstreifen zwischen zwei Wegen
  local col = T.wlcolor(W, nm)
  for j = from, #A - 1 do
    out[#out+1] = "\\path" .. opts("lux spectrum", "fill=" .. col, "draw=" .. col, style) .. " "
      .. U.poly({ A[j], A[j+1], B[j+1], B[j] }, true) .. ";"
  end
end

------------------------------------------------------------------------
-- Regentropfen und Regenbogen
------------------------------------------------------------------------
-- Weg im Tropfen: Eintritt in der Hoehe b r, k Reflexionen, Austritt; Licht nach rechts
local function drop(c, r, b, n, k, lead, tail)
  local p = { c[1] - sqrt(max(0, 1 - b * b)) * r, c[2] + b * r }
  local pts = { { c[1] - lead, p[2] }, p }
  local d = O.refract({ 1, 0 }, unit(sub(p, c)), 1, n)
  for i = 1, k + 1 do
    local nv = unit(sub(p, c))
    p = add(p, d, -2 * r * dot(d, nv))
    pts[#pts+1] = p
    nv = unit(sub(c, p))
    if i <= k then d = O.reflect(d, nv) else d = O.refract(d, nv, n, 1) or O.reflect(d, nv) end
  end
  pts[#pts+1] = add(p, d, tail)
  return pts, d
end
cmd.raindrop = { opts = set("r,glass,order,impact,rays,white,wavelength,samples,length,lead,angle,normals,arrows") }
function cmd.raindrop.build(W, m, args, rest)
  local e = start(W, m, args, "raindrop", rest)
  local r = num(m.r, 1.5)
  e.r, e.mat, e.k = r, T.material(W, m.glass or "water"), math.floor(num(m.order, 1))
  local nm = m.wavelength and num(m.wavelength, W.nm) or W.nm
  local lead, tail = num(m.lead, r + (e.k == 2 and 3 or 1.8)), num(m.length, e.k == 2 and 4 or 2.5)
  local w, b0 = O.rainbow(e.mat.n(nm), e.k)
  if not w then warn(e.name .. ": fuer diesen Stoff gibt es keinen Regenbogen dieser Ordnung"); w, b0 = 0, 0.8 end
  local s = e.k % 2 == 1 and 1 or -1              -- so verlaesst das Licht den Tropfen nach unten
  local function go(b, l) return drop(e.o, r, s * b, e.mat.n(l), e.k, lead, tail) end
  e.paths, e.nms = {}, {}
  if m.rays then
    local n = math.floor(num(m.rays, 12))
    for i = 1, n do e.paths[i] = go(0.985 * (i - 0.5) / n, nm) end
  else
    e.white = on(m.white, m.wavelength == nil)
    local b = (m.impact and trim(m.impact) ~= "rainbow") and num(m.impact, b0) or b0
    if e.white then
      local n = math.floor(num(m.samples, 24))
      for i = 1, n do e.nms[i] = 400 + 290 * (i - 1) / (n - 1); e.paths[i] = go(b, e.nms[i]) end
    end
    e.main, e.d = go(b, nm)
    if not e.white then e.paths[1], e.nms[1] = e.main, nm end
    for i = 2, #e.main - 1 do T.setpt(W, e, tostring(i - 1), e.main[i]) end
    e.values["exit angle"] = deg(O.dropangle(b, e.mat.n(nm), e.k))
    e.values.impact = b
  end
  e.values["rainbow angle"] = deg(w)
  return e
end
function cmd.raindrop.draw(W, e, out)
  local m = e.m
  out[#out+1] = "\\path" .. opts("lux glass", "lux drop", e.rest) .. " " .. P(e.o) .. " circle[radius=" .. f4(e.r) .. "];"
  if e.white then
    for i = 1, #e.paths - 1 do strip(W, out, e.paths[i], e.paths[i+1], 2, (e.nms[i] + e.nms[i+1]) / 2) end
    path(out, opts("lux white ray"), { e.main[1], e.main[2] })
    T.arrows(out, { e.main[1], e.main[2] }, opts("lux white ray"), m.arrows)
  else
    for i, p in ipairs(e.paths) do
      local st = opts("lux ray", m.wavelength and T.wlstyle(W, num(m.wavelength, 589)))
      path(out, st, p); T.arrows(out, p, st, m.arrows)
    end
  end
  if e.main and on(m.normals, false) then
    for i = 2, #e.main - 1 do path(out, opts("lux normal"), { add(e.o, sub(e.main[i], e.o), 1.35), e.o }) end
  end
  if e.main and on(m.angle, false) then           -- Winkel zwischen Sonnenrichtung und Austritt
    local a, z = e.main[2], e.main[#e.main - 1]
    local q = meet(a, { 1, 0 }, z, e.d)
    if q then
      path(out, opts("lux virtual ray"), { a, q }); path(out, opts("lux virtual ray"), { z, q })
      local w = deg(math.atan(e.d[2], e.d[1])) % 360
      local rr = 1.0
      path(out, opts("lux angle"), T.arcpts(q, rr, 180, w))
      node(out, opts("lux angle label"), add(q, dir((180 + w) / 2), rr + 0.4),
        "$\\luxdeg{" .. K.fmt(e.values["exit angle"], 1) .. "}$")
    end
  end
  T.label(out, m, e.o, "center")
end

cmd.rainbow = { opts = set("show,sun,orders,size,labels,samples,distance,ground,glass,horizon") }
function cmd.rainbow.build(W, m, args, rest)
  local e = start(W, m, args, "rainbow", rest)
  e.mat = T.material(W, m.glass or "water")
  e.side = trim(tostring(m.show or "front")) == "side"
  e.sun = num(m.sun, e.side and 20 or 5)
  e.orders = {}
  for _, k in ipairs(list(m.orders or "1,2")) do e.orders[#e.orders+1] = math.floor(num(k, 1)) end
  function e.w(k, l) return deg((O.rainbow(e.mat.n(l), k)) or 0) end
  for _, k in ipairs(e.orders) do
    e.values["angle " .. k] = e.w(k, W.nm)
    e.values["red " .. k], e.values["violet " .. k] = e.w(k, 690), e.w(k, 400)
    e.values["height " .. k] = max(0, e.w(k, W.nm) - e.sun)
  end
  return e
end
local function rainbowfront(W, e, out)
  local m, s = e.m, num(e.m.size, 0.9) / 10       -- cm je Grad
  local h = -e.sun * s                            -- Gegenpunkt der Sonne unter dem Horizont
  local n = math.floor(num(m.samples, 24))
  local Rmax = 0
  local function arc(R, back)
    if R <= -h then return {} end
    local a = deg(math.asin(max(-1, min(1, -h / R))))
    local t = T.arcpts(e.p(0, h), R, a, 180 - a, 60)
    if back then local q = {}; for i = #t, 1, -1 do q[#q+1] = t[i] end; t = q end
    return t
  end
  for _, k in ipairs(e.orders) do
    for i = 1, n do
      local l1, l2 = 400 + 290 * (i - 1) / n, 400 + 290 * i / n
      local A, B = arc(e.w(k, l1) * s), arc(e.w(k, l2) * s, true)
      Rmax = max(Rmax, e.w(k, l1) * s, e.w(k, l2) * s)
      if #A > 0 and #B > 0 then
        for _, q in ipairs(B) do A[#A+1] = q end
        local col = T.wlcolor(W, (l1 + l2) / 2)
        path(out, opts("lux spectrum", "fill=" .. col, "draw=" .. col, "lux rainbow " .. min(k, 2), e.rest), A, true)
      end
    end
  end
  if on(m.horizon, true) then path(out, opts("lux ground"), { e.p(-Rmax - 0.5), e.p(Rmax + 0.5) }) end
  if on(m.labels, false) then
    for i, k in ipairs(e.orders) do
      local r1, r2 = e.w(k, 690), e.w(k, 400)
      local w = k == 1 and 90 or 62
      local top = add(e.p(0, h), dir(w), (k == 1 and min(r1, r2) - 4 or max(r1, r2)) * s)
      node(out, opts("lux label", k == 1 and "below" or "above right"), top,
        text(m, "labels", i, (k == 1 and word(W, "Hauptregenbogen", "primary bow") or word(W, "Nebenregenbogen", "secondary bow"))
        .. " $\\luxdeg{" .. K.fmt(e.w(k, W.nm), 0) .. "}$"))
    end
  end
end
local function rainbowside(W, e, out)
  local m = e.m
  local D = num(m.distance, 5)
  local eye = e.p(0, 0)
  local sd = dir(-e.sun)                          -- Richtung des Sonnenlichts
  T.eyesymbol(out, eye, 180, 0.7)
  path(out, opts("lux axis"), { add(eye, sd, -2.2), add(eye, sd, D * 0.95) })
  for i, k in ipairs(e.orders) do
    for _, l in ipairs{ 690, 400 } do
      local w = e.w(k, l)
      local q = add(eye, dir(w - e.sun), D + (k - 1) * 0.4)
      path(out, opts("lux white ray"), { add(q, sd, -2.4), q })
      T.arrows(out, { add(q, sd, -2.4), q }, opts("lux white ray"), true)
      local st = opts("lux ray", T.wlstyle(W, l))
      path(out, st, { q, eye }); T.arrows(out, { q, eye }, st, true)
      out[#out+1] = "\\path" .. opts("lux glass", "lux drop", e.rest) .. " " .. P(q) .. " circle[radius=0.12];"
    end
    if on(m.labels, true) then
      local w, r = e.w(k, W.nm), 1.3 + 0.95 * (i - 1)
      path(out, opts("lux angle"), T.arcpts(eye, r, -e.sun, w - e.sun))
      node(out, opts("lux angle label", "lux backed"), add(eye, dir((k == 1 and 0.45 or 0.6) * w - e.sun), r),
        text(m, "labels", i, "$\\luxdeg{" .. K.fmt(w, 0) .. "}$"))
    end
  end
  if on(m.ground, true) then
    local y = num(m.ground ~= true and tonumber(m.ground) and m.ground or nil, 1.1)
    path(out, opts("lux ground"), { e.p(-2.2, -y), e.p(D, -y) })
  end
end
function cmd.rainbow.draw(W, e, out) if e.side then rainbowside(W, e, out) else rainbowfront(W, e, out) end end

------------------------------------------------------------------------
-- Luftspiegelung
------------------------------------------------------------------------
cmd.mirage = { opts = set("type,distance,eye height,object height,strength,layer,thickness,labels,straight,rays,eye") }
function cmd.mirage.build(W, m, args, rest)
  local e = start(W, m, args, "mirage", rest)
  local up = trim(tostring(m.type or "inferior")) == "superior"
  local D, ye, h = num(m.distance, 9), num(m["eye height"], up and 0.8 or 1.3), num(m["object height"], up and 1 or 1.6)
  local de = num(m.strength, up and 0.12 or 0.09)
  local th = num(m.thickness, up and 0.18 or 0.3)
  local y0 = num(m.layer, 1.9)
  local nf, dnf
  if up then
    nf = function(y) return 1 - de / 2 * (1 + tanh((y - y0) / th)) end
    dnf = function(y) local c = tanh((y - y0) / th) return -de / 2 * (1 - c * c) / th end
  else
    nf = function(y) return 1 - de * math.exp(-max(0, y) / th) end
    dnf = function(y) return de / th * math.exp(-max(0, y) / th) end
  end
  e.up, e.D, e.ye, e.h, e.y0, e.th = up, D, ye, h, y0, th
  local function shoot(a, ds)                      -- vom Auge zurueck zum Gegenstand
    return O.grin(nf, dnf, { D, ye }, { -cos(a), sin(a) }, ds or 0.06, function(x, y, x1, y1)
      if x1 <= 0 then return x / (x - x1) end
      if y1 <= 0 and y1 < -0.001 then return y / (y - y1) end
      if y1 > 4 * D then return 1 end
    end)
  end
  local function yend(a)
    local p = shoot(a)
    p = p[#p]
    if p[1] > 1e-6 then return nil end
    return p[2]
  end
  local A, Y, n = {}, {}, 220
  for i = 0, n do A[i] = -0.45 + 0.9 * i / n; Y[i] = yend(A[i]) end
  local function roots(y)
    local r = {}
    for i = 1, n do
      if Y[i] and Y[i-1] and (Y[i] - y) * (Y[i-1] - y) < 0 then
        local a, b, fa = A[i-1], A[i], Y[i-1] - y
        for _ = 1, 30 do
          local c = (a + b) / 2
          local fc = yend(c)
          if not fc then break end
          fc = fc - y
          if fa * fc <= 0 then b = c else a, fa = c, fc end
        end
        r[#r+1] = (a + b) / 2
      end
    end
    return r
  end
  -- je Punkt des Gegenstands: direkter Strahl und Spiegelstrahl
  e.img = {}
  for i = 0, 8 do
    local y = h * i / 8
    local r = roots(max(y, 0.01))
    if #r >= 2 then
      local a = up and r[2] or r[1]
      e.img[#e.img+1] = { y, ye + tan(a) * D, a }
    end
    if i == 8 and #r > 0 then
      e.direct = up and r[1] or r[#r]
      if #r < 2 then warn(e.name .. ": hier gibt es keine Luftspiegelung (strength, distance oder eye height aendern)") end
    end
  end
  local function rel(ps) local t = {}; for i = #ps, 1, -1 do t[#t+1] = e.p(ps[i][1], ps[i][2]) end return t end
  if e.direct then e.dpath = rel((shoot(e.direct))) end
  if #e.img > 0 then
    e.mpath = rel((shoot(e.img[#e.img][3])))
    e.values["image height"] = abs(e.img[#e.img][2] - e.img[1][2])
    T.setpt(W, e, "image", e.p(0, e.img[#e.img][2]))
  end
  T.setpt(W, e, "eye", e.p(D, ye)); T.setpt(W, e, "top", e.p(0, h))
  return e
end
local function curve(out, style, ps)               -- viele Punkte ausduennen
  local t = {}
  for i = 1, #ps, 4 do t[#t+1] = ps[i] end
  t[#t+1] = ps[#ps]
  path(out, style, t)
end
function cmd.mirage.draw(W, e, out)
  local m, D = e.m, e.D
  local x1, x2 = -1, D + 1.2
  local n = 12
  for i = 0, n - 1 do                              -- Luftschicht, nach aussen blasser
    local a, b
    if e.up then a, b = e.y0 - e.th * 1.5 + i * e.th * 3 / n, e.y0 - e.th * 1.5 + (i + 1) * e.th * 3 / n
    else a, b = i * 3 * e.th / n, (i + 1) * 3 * e.th / n end
    local op = e.up and 0.3 * sin(math.pi * (i + 0.5) / n) or 0.4 * (1 - i / n) ^ 1.5
    path(out, opts("lux air layer", "fill opacity=" .. f4(op)), { e.p(x1, a), e.p(x2, a), e.p(x2, b), e.p(x1, b) }, true)
  end
  path(out, opts("lux ground"), { e.p(x1), e.p(x2) })
  if #e.img > 0 then
    local q = e.img[#e.img]
    path(out, opts("lux virtual ray"), { e.p(0, q[2]), e.p(D, e.ye) })
    path(out, opts("lux image", "lux virtual image"), { e.p(0, e.img[1][2]), e.p(0, q[2]) })
    curve(out, opts("lux ray", "lux mirage ray", e.rest), e.mpath)
  end
  if e.dpath then curve(out, opts("lux ray", e.rest), e.dpath) end
  path(out, opts("lux object"), { e.o, e.p(0, e.h) })
  if on(m.eye, true) then T.eyesymbol(out, e.p(D, e.ye), 0, 0.7) end
  if on(m.labels, false) then
    node(out, opts("lux label", "right"), e.p(x2, e.up and e.y0 or 0.35),
      text(m, "labels", 1, e.up and word(W, "warme Schicht", "warm layer") or word(W, "heiße Luft", "hot air")))
    if #e.img > 0 then
      local a, b = e.img[1][2], e.img[#e.img][2]
      node(out, opts("lux label", "left"), e.p(0, (a + b) / 2), text(m, "labels", 2, word(W, "Spiegelbild", "mirage")))
    end
  end
end

------------------------------------------------------------------------
-- Abbildungsfehler
------------------------------------------------------------------------
cmd.aberration = { opts = set("type,f,glass,height,shape,n,length,lead,wavelengths,amount,size,grid,labels") }
local function xcross(R, y0)                       -- Schnitt des letzten Stuecks mit der Achse
  local p = R.points[#R.points]
  return p[1] - (p[2] - y0) * R.d[1] / R.d[2]
end
function cmd.aberration.build(W, m, args, rest)
  local e = start(W, m, args, "aberration", rest)
  local ty = trim(tostring(m.type or "spherical"))
  e.ty = ty
  if ty == "spherical" or ty == "chromatic" then
    local f, H = num(m.f, 4), num(m.height, ty == "spherical" and 3.4 or 2.6)
    local L = T.part(W, e, "lens", "name=" .. e.name .. "-lens,type=real,f=" .. f .. ",height=" .. H
      .. ",glass={" .. (m.glass or (ty == "spherical" and "BK7" or "SF10")) .. "}"
      .. (m.shape and ",shape=" .. m.shape or ""), { P(e.o) })
    e.H, e.lead, e.tail = H, num(m.lead, 2.5), num(m.length, f + 1.5)
    e.paths, e.nms = {}, {}
    if ty == "spherical" then
      local n = math.floor(num(m.n, 11))
      for i = 1, n do
        local y = 0.88 * H * ((i - 1) / (n - 1) - 0.5)
        e.paths[i] = O.trace(W.world, e.p(-e.lead, y), { 1, 0 }, W.nm)
      end
      e.xa = xcross(e.paths[n], e.o[2])
      e.xb = W.pts[e.name .. "-lens-F'"][1]
    else
      e.nms = {}
      for _, x in ipairs(list(m.wavelengths or "440,550,650")) do e.nms[#e.nms+1] = num(x, 550) end
      for _, l in ipairs(e.nms) do
        for _, y in ipairs{ 0.4 * H, -0.4 * H } do
          e.paths[#e.paths+1] = O.trace(W.world, e.p(-e.lead, y), { 1, 0 }, l)
          e.paths[#e.paths].nm = l
        end
        -- achsnaher Brennpunkt fuer diese Farbe
        local q = O.trace(W.world, e.p(-e.lead, 1e-3), { 1, 0 }, l)
        local x = xcross(q, e.o[2])
        e.xa, e.xb = min(e.xa or x, x), max(e.xb or x, x)
      end
    end
    e.values["longitudinal aberration"] = abs(e.xb - e.xa)
    e.values.f = L.f
    T.setpt(W, e, "F1", { e.xa, e.o[2] }); T.setpt(W, e, "F2", { e.xb, e.o[2] })
  elseif ty ~= "coma" and ty ~= "distortion" then
    warn("\\luxAberration: type=" .. ty .. " unbekannt")
  end
  return e
end
function cmd.aberration.draw(W, e, out)
  local m, ty = e.m, e.ty
  if e.paths then
    T.drawparts(W, e, out)
    for _, R in ipairs(e.paths) do
      path(out, opts("lux ray", R.nm and T.wlstyle(W, R.nm), e.rest), T.finish(W, R, e.tail))
    end
    if on(m.labels, true) then
      local y = e.H / 2 + 0.15
      local a, b = { e.xa, e.o[2] - y }, { e.xb, e.o[2] - y }
      path(out, opts("lux dim line"), { { e.xa, e.o[2] }, add(a, { 0, -0.08 }) })
      path(out, opts("lux dim line"), { { e.xb, e.o[2] }, add(b, { 0, -0.08 }) })
      path(out, opts("lux dim"), { a, b })
      node(out, opts("lux label", "below"), { (e.xa + e.xb) / 2, e.o[2] - y },
        text(m, "labels", 1, "$\\Delta f=" .. "\\luxprint{" .. K.fmt(e.values["longitudinal aberration"], 3) .. "}$"))
    end
  elseif ty == "coma" then                         -- Zonenkreise dritter Ordnung
    local s, n = num(m.size, 0.8), math.floor(num(m.n, 7))
    for i = 1, n do
      local q = (i / n) ^ 2 * s
      out[#out+1] = "\\path" .. opts("lux ray", "lux spot", e.rest) .. " " .. P(e.p(0, 2 * q)) .. " circle[radius=" .. f4(q) .. "];"
    end
    path(out, opts("lux virtual ray"), { e.o, add(e.o, dir(60), 3.4 * s) })
    path(out, opts("lux virtual ray"), { e.o, add(e.o, dir(120), 3.4 * s) })
  elseif ty == "distortion" then                   -- r' = r (1 + a r^2), r = 1 in der Ecke
    local s, n, a = num(m.size, 1.4), math.floor(num(m.grid, 6)), num(m.amount, -0.15)
    local function q(x, y) local r2 = (x * x + y * y) / 2; local v = s * (1 + a * r2) return e.p(x * v, y * v) end
    for i = 0, n do
      local u = -1 + 2 * i / n
      local A, B = {}, {}
      for j = 0, 24 do local v = -1 + j / 12; A[#A+1], B[#B+1] = q(u, v), q(v, u) end
      path(out, opts("lux grid", e.rest), A); path(out, opts("lux grid", e.rest), B)
    end
  end
  T.label(out, m, e.p(0, ty == "distortion" and num(m.size, 1.4) or (e.H or 0) / 2))
end

------------------------------------------------------------------------
-- Schatten
------------------------------------------------------------------------
cmd.shadow = { opts = set("type,size,distance,r,screen,labels,rays") }
function cmd.shadow.build(W, m, args, rest)
  local e = start(W, m, args, "shadow", rest)
  local ty = trim(tostring(m.type or "extended"))
  if ty ~= "point" and ty ~= "two" and ty ~= "extended" then warn("\\luxShadow: type=" .. ty .. " unbekannt"); ty = "extended" end
  e.ty = ty
  local S, d, r, X = num(m.size, 1), num(m.distance, 3), num(m.r, 0.7), num(m.screen, 7)
  if ty == "point" then S = 0 end
  e.S, e.d, e.r, e.X = S, d, r, X
  if X <= d + r then warn(e.name .. ": Schirm steht im Koerper"); X = d + r + 1; e.X = X end
  local function tangents(y)                       -- Lichtpunkt (0, y): Beruehrpunkte und Schirmhoehen
    local L = sqrt(d * d + y * y)
    local b, w = math.asin(min(1, r / L)), math.atan(-y, d)
    local t = sqrt(max(0, L * L - r * r))
    local q = { y = y }
    q.lo, q.up = { t * cos(w - b), y + t * sin(w - b) }, { t * cos(w + b), y + t * sin(w + b) }
    q.slo, q.sup = y + X * tan(w - b), y + X * tan(w + b)
    return q
  end
  local A, B = tangents(S / 2), tangents(-S / 2)    -- oberer und unterer Lichtpunkt
  e.A, e.B = A, B
  e.values.umbra = max(0, A.sup - B.slo)
  e.values.penumbra = (B.sup - A.slo - e.values.umbra) / 2
  -- Spitze des Kernschattens
  local q = meet({ 0, A.y }, sub(A.up, { 0, A.y }), { 0, B.y }, sub(B.lo, { 0, B.y }))
  e.tip = q and q[1] > d and q[1] or huge
  e.values["umbra length"] = e.tip == huge and huge or e.tip - d
  T.setpt(W, e, "body", e.p(d)); T.setpt(W, e, "screen", e.p(X))
  return e
end
function cmd.shadow.draw(W, e, out)
  local m, A, B, X = e.m, e.A, e.B, e.X
  local function q(p) return e.p(p[1], p[2]) end
  if e.ty == "two" then
    for _, s in ipairs{ A, B } do
      path(out, opts("lux penumbra"), { q(s.up), e.p(X, s.sup), e.p(X, s.slo), q(s.lo) }, true)
    end
  elseif e.ty == "extended" then
    path(out, opts("lux penumbra"), { q(B.up), e.p(X, B.sup), e.p(X, A.slo), q(A.lo) }, true)
  end
  if e.tip > X then path(out, opts("lux umbra"), { q(A.up), e.p(X, A.sup), e.p(X, B.slo), q(B.lo) }, true)
  else path(out, opts("lux umbra"), { q(A.up), e.p(e.tip, 0), q(B.lo) }, true) end
  if on(m.rays, true) then
    for _, s in ipairs(e.ty == "point" and { A } or { A, B }) do
      path(out, opts("lux ray", "lux shadow ray", e.rest), { e.p(0, s.y), e.p(X, s.sup) })
      path(out, opts("lux ray", "lux shadow ray", e.rest), { e.p(0, s.y), e.p(X, s.slo) })
    end
  end
  out[#out+1] = "\\path" .. opts("lux body") .. " " .. P(e.p(e.d)) .. " circle[radius=" .. f4(e.r) .. "];"
  if e.ty == "extended" then path(out, opts("lux lamp"), { e.p(0, e.S / 2), e.p(0, -e.S / 2) })
  else
    for _, s in ipairs(e.ty == "point" and { A } or { A, B }) do
      out[#out+1] = "\\node" .. opts("lux source") .. " at " .. P(e.p(0, s.y)) .. " {};"
    end
  end
  local top = max(B.sup, 0) + 0.6
  path(out, opts("lux screen"), { e.p(X, -top), e.p(X, top) })
  if on(m.labels, false) then
    local ku = e.values.umbra
    if ku > 0 then node(out, opts("lux label", "right"), e.p(X + 0.05, (A.sup + B.slo) / 2), text(m, "labels", 1, word(W, "Kernschatten", "umbra"))) end
    if e.ty ~= "point" then
      node(out, opts("lux label", "right"), e.p(X + 0.05, (B.sup + (ku > 0 and A.sup or 0)) / 2), text(m, "labels", 2, word(W, "Halbschatten", "penumbra")))
      if ku > 0 then
        node(out, opts("lux label", "right"), e.p(X + 0.05, (A.slo + B.slo) / 2), text(m, "labels", 2, word(W, "Halbschatten", "penumbra")))
      end
    end
  end
end

------------------------------------------------------------------------
-- Scheinbare Tiefe, geknickter Stab
------------------------------------------------------------------------
cmd.depth = { opts = set("depth,image,below,above,eye,object,width,labels,stick length,pupil,bottom") }
function cmd.depth.build(W, m, args, rest)
  local e = start(W, m, args, "depth", rest)
  local t = num(m.depth, 2)
  local n1, n2 = T.material(W, m.above or "air").n(W.nm), T.material(W, m.below or "water").n(W.nm)
  local E = T.point(W, m.eye, { e.o[1] + 3.2, e.o[2] + 2 })
  local eye = sub(E, e.o)
  if eye[2] <= 0 then warn(e.name .. ": das Auge muss ueber der Wasserflaeche sein"); eye[2] = 1 end
  e.t, e.eye = t, eye
  e.ob = trim(tostring(m.object or "point"))
  local im = m.image and trim(m.image) or (e.ob == "stick" and "vertical" or "rays")
  e.vertical = im == "vertical"
  local function cross(p, q)                       -- Durchstosspunkt an der Flaeche y = 0
    local a, b = p[1], q[1]
    for _ = 1, 60 do
      local x = (a + b) / 2
      local s2, s1 = (x - p[1]) / len(sub({ x, 0 }, p)), (q[1] - x) / len(sub(q, { x, 0 }))
      if (n2 * s2 - n1 * s1) * (q[1] - p[1]) > 0 then b = x else a = x end
    end
    return { (a + b) / 2, 0 }
  end
  local function image(p)                          -- Schnitt zweier eng benachbarter Strahlen
    local v = perp(unit(sub(eye, p)))
    local q1, q2 = add(eye, v, 1e-3), add(eye, v, -1e-3)
    local a, b = cross(p, q1), cross(p, q2)
    if e.vertical then                             -- Sehstrahl bis senkrecht ueber den Punkt
      local c = cross(p, eye)
      return meet(eye, sub(c, eye), p, { 0, 1 }) or p
    end
    return meet(a, sub(a, q1), b, sub(b, q2)) or p
  end
  e.P = { 0, -t }
  e.I = image(e.P)
  local v = perp(unit(sub(eye, e.P)))
  local d = num(m.pupil, 0.3) / 2
  e.rays = {}
  for i, s in ipairs(e.vertical and { 0 } or { 1, -1 }) do
    local q = add(eye, v, s * d)
    e.rays[i] = { cross(e.P, q), q }
  end
  if e.ob == "stick" then
    local l = num(m["stick length"], 1.6)
    -- Stab von oben links durch die Flaeche bis zum Punkt P
    local u = unit(sub(e.P, { -l * 0.9, l }))
    local x0 = meet({ -l * 0.9, l }, u, { 0, 0 }, { 1, 0 })
    e.stick = { { -l * 0.9, l }, x0, e.P }
    e.ghost = { x0 }
    for i = 1, 12 do e.ghost[#e.ghost+1] = image(add(x0, sub(e.P, x0), i / 12)) end
  end
  T.setpt(W, e, "object", add(e.o, e.P));  T.setpt(W, e, "image", add(e.o, e.I)); T.setpt(W, e, "eye", add(e.o, eye))
  e.values = { depth = t, ["apparent depth"] = -e.I[2], n = n2, ["vertical depth"] = t * n1 / n2 }
  return e
end
local function fish(e, out, p, style)
  out[#out+1] = "\\path" .. opts("lux fish", style) .. " " .. P(add(p, { -0.42, 0 })) .. " .. controls +(0.2,0.3) and +(-0.2,0.25) .. "
    .. P(add(p, { 0.38, 0 })) .. " -- +(0.27,0.18) -- +(0.27,-0.18) -- cycle " .. P(add(p, { 0.38, 0 }))
    .. " .. controls +(-0.2,-0.25) and +(0.2,-0.3) .. " .. P(add(p, { -0.42, 0 })) .. ";"
end
function cmd.depth.draw(W, e, out)
  local m = e.m
  local function q(p) return add(e.o, p) end
  local function qs(t) local r = {}; for i, p in ipairs(t) do r[i] = q(p) end return r end
  local w = num(m.width, 6) / 2
  local b = -e.t - (num(m.bottom, 0.5))
  path(out, opts("lux medium", "lux dense", e.rest), qs{ { -w, 0 }, { w, 0 }, { w, b }, { -w, b } }, true)
  path(out, opts("lux surface"), qs{ { -w, 0 }, { w, 0 } })
  for _, r in ipairs(e.rays) do
    path(out, opts("lux virtual ray"), qs{ r[1], e.I })
    path(out, opts("lux ray"), qs{ e.P, r[1], r[2] })
  end
  if e.stick then
    path(out, opts("lux stick"), qs(e.stick))
    path(out, opts("lux stick", "lux ghost"), qs(e.ghost))
  elseif e.ob == "fish" then
    fish(e, out, q(e.P)); fish(e, out, q(e.I), "lux ghost")
  else
    out[#out+1] = "\\node" .. opts("lux focus") .. " at " .. P(q(e.P)) .. " {};"
    out[#out+1] = "\\node" .. opts("lux focus", "lux ghost") .. " at " .. P(q(e.I)) .. " {};"
  end
  T.eyesymbol(out, q(e.eye), deg(math.atan(e.eye[2], e.eye[1] - e.rays[1][1][1])), 0.7)
  if on(m.labels, false) then
    local x = -w + 0.6
    for i, y in ipairs{ -e.t, e.I[2] } do
      local X = x + (i - 1) * 0.9
      path(out, opts("lux dim"), qs{ { X, 0 }, { X, y } })
      path(out, opts("lux dim line"), qs{ { X - 0.1, y }, { i == 1 and -0.1 or e.I[1] - 0.1, y } })
      node(out, opts("lux dim label"), q{ X, y / 2 }, text(m, "labels", i, i == 1 and "$t$" or "$t'$"))
    end
  end
end

------------------------------------------------------------------------
-- Formeln fuer \luxCalc
------------------------------------------------------------------------
T.calcs["rainbow angle"] = function(m, nm)
  local mat = O.material(m.glass or "water")
  local w = mat and O.rainbow(mat.n(nm), math.floor(num(m.order, 1)))
  return w and deg(w)
end
T.calcs["apparent depth"] = function(m, nm)
  local a, b = O.material(m.above or "1"), O.material(m.below or "water")
  return a and b and num(m.depth, 1) * a.n(nm) / b.n(nm)
end
end
