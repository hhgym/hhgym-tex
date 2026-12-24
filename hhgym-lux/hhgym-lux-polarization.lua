-- hhgym-lux-polarization.lua -- Bibliothek polarization
-- Copyright (C) 2026. LPPL 1.3c oder spaeter.
--
-- Eintraege T.cmd.<name> wie in hhgym-lux.lua. Zustaende und Kristalle rechnet
-- hhgym-base-polarization, die Fresnelschen Formeln stehen in hhgym-base-optics.
return function(T)
local K, O = T.K, T.O
local PL = require("hhgym-base-polarization")
local cmd, set, num, on, list, warn = T.cmd, T.set, T.num, T.on, T.list, T.warn
local V, U = T.vec, T.out
local add, sub, unit, dir, len, perp = V.add, V.sub, V.unit, V.dir, V.len, V.perp
local path, opts, node, f4, P = U.path, U.opts, U.node, U.f4, U.P
local abs, sqrt, max, min, floor, ceil = math.abs, math.sqrt, math.max, math.min, math.floor, math.ceil
local rad, deg, sin, cos, tan, asin, atan, pi = math.rad, math.deg, math.sin, math.cos, math.tan, math.asin, math.atan, math.pi
local trim = K.trim

local function word(W, de, en) return W.lang == "de" and de or en end
local function text(v) if v == nil or v == true or v == false then return nil end return K.stripbraces(tostring(v)) end
local function N_(x, d) return "\\pgfmathprintnumber{" .. K.fmt(x, d or 4) .. "}" end
local function N3(x) return "\\pgfmathprintnumber[fixed,precision=3]{" .. K.fmt(x, 3) .. "}" end
local function D_(x) return "\\luxdeg{" .. K.fmt(x, 1) .. "}" end
local function start(W, m, args, kind, rest)
  local p = T.point(W, args[1], { 0, 0 })
  local n
  if m.name and m.name ~= true then n = trim(K.stripbraces(m.name))
  else W.count = (W.count or 0) + 1; n = "lux-" .. kind .. "-" .. W.count end
  local e = { kind = kind, name = n, m = m, rest = rest, o = p, values = {} }
  T.setpt(W, e, "", p)
  return e
end

-- Licht: unpolarized | Winkel | right | left | {psi}{chi}
local function light(v)
  local s = text(v)
  if not s or s == "unpolarized" then return PL.unpolarized() end
  if s == "right" then return PL.ellipse(0, 45) elseif s == "left" then return PL.ellipse(0, -45) end
  if s == "horizontal" then return PL.linear(0) elseif s == "vertical" then return PL.linear(90) end
  local g = T.groups(s)
  if #g == 2 then return PL.ellipse(num(g[1], 0), num(g[2], 0)) end
  return PL.linear(num(s, 0))
end
-- Kette: polarizer=0, halfwave=22.5, quarterwave=45, retarder={45}{120}, rotator=30, screen
local kinds = { polarizer = true, halfwave = 180, quarterwave = 90, retarder = true, rotator = true, depolarizer = true, screen = true }
local function chain(v)
  local t = {}
  for _, it in ipairs(K.parse(text(v) or "polarizer=90, polarizer=30").order) do
    local k = it.k
    if not kinds[k] then warn("chain: '" .. k .. "' unbekannt") else
      local g = type(it.v) == "string" and T.groups(it.v) or {}
      local w = num(g[1] or it.v ~= nil and it.v ~= true and it.v or nil, 0)
      t[#t+1] = { kind = k, w = w, d = type(kinds[k]) == "number" and kinds[k] or num(g[2], 90) }
    end
  end
  return t
end
local function apply(S, c, eps)
  if c.kind == "polarizer" then return PL.polarizer(S, c.w, eps)
  elseif c.kind == "rotator" then return PL.rotator(S, c.w)
  elseif c.kind == "depolarizer" then return PL.unpolarized(S[1])
  elseif c.kind == "screen" then return S end
  return PL.retarder(S, c.w, c.d)
end
local function statevalues(v, S, k)
  local d = PL.describe(S)
  local s = k and " " .. k or ""
  v["intensity" .. s], v["angle" .. s], v["ellipticity" .. s], v["degree" .. s] = d.I, d.psi, d.chi, d.p
end

------------------------------------------------------------------------
-- Lichtweg durch Polarisatoren und Platten, schraeg gezeichnet
------------------------------------------------------------------------
cmd.polarization = { opts = set("light,chain,spacing,radius,labels,angles,intensities,wave,cycles,extinction,start,end,state size") }
function cmd.polarization.build(W, m, args, rest)
  local e = start(W, m, args, "polarization", rest)
  e.c = chain(m.chain)
  e.S = { [0] = light(m.light) }
  local eps = num(m.extinction, 0)
  for i, c in ipairs(e.c) do e.S[i] = apply(e.S[i-1], c, eps) end
  local v = e.values
  for i = 0, #e.c do statevalues(v, e.S[i], tostring(i)) end
  statevalues(v, e.S[#e.c])
  local d = num(m.spacing, 2.6)
  e.d, e.a = d, num(m.start, 0.75 * d)
  e.b = e.c[#e.c] and e.c[#e.c].kind == "screen" and 0 or num(m["end"], 0.75 * d)
  -- Raumpunkt: x schraeg nach hinten, y nach oben, z laengs des Lichts
  function e.p(x, y, z) return { e.o[1] + z + 0.42 * x, e.o[2] + y + 0.28 * x } end
  function e.z(i) return e.a + (i - 1) * d end
  for i = 1, #e.c do T.setpt(W, e, tostring(i), e.p(0, 0, e.z(i))) end
  return e
end
local function disc(e, z, r, n)
  local t = {}
  for i = 0, (n or 48) - 1 do local w = 2 * pi * i / (n or 48); t[i+1] = e.p(r * cos(w), r * sin(w), z) end
  return t
end
local function drawstate(e, out, S, z, r)
  local d = PL.describe(S)
  if d.I < 1e-4 then return end
  local st = "lux field"
  local function seg(w, l) local x, y = l * cos(rad(w)), l * sin(rad(w)); path(out, opts(st, "lux field arrow", e.rest), { e.p(-x, -y, z), e.p(x, y, z) }) end
  if d.p < 0.02 then
    local l = r * sqrt(d.I)
    for w = 0, 135, 45 do seg(w, l) end
  elseif abs(d.chi) < 0.5 then seg(d.psi, r * d.a)
  else
    local t = {}
    local c, s = cos(rad(d.psi)), sin(rad(d.psi))
    for i = 0, 46 do                               -- Drehsinn: chi > 0 im Uhrzeigersinn
      local w = -2 * pi * i / 48 * (d.b > 0 and 1 or -1) + 0.6
      local u, q = r * d.a * cos(w), r * abs(d.b) * sin(w)
      t[i+1] = e.p(c * u - s * q, s * u + c * q, z)
    end
    path(out, opts(st, "lux field turn", e.rest), t)
  end
end
local function drawwave(e, out, S, z1, z2, r, cyc)
  local d = PL.describe(S)
  if d.I < 1e-4 or d.p < 0.02 then return end
  local c, s = cos(rad(d.psi)), sin(rad(d.psi))
  local n = ceil(cyc * 28)
  local function at(i)
    local u = i / n
    local w = 2 * pi * cyc * u                     -- Momentbild: E(z) = a cos(kz), b sin(kz)
    local a, b = r * d.a * cos(w + pi / 2), r * d.b * sin(w + pi / 2)
    return c * a - s * b, s * a + c * b, z1 + (z2 - z1) * u
  end
  local t = {}
  for i = 0, n do t[i+1] = e.p(at(i)) end
  for i = 0, n, 2 do local x, y, z = at(i); path(out, opts("lux field line"), { e.p(0, 0, z), e.p(x, y, z) }) end
  path(out, opts("lux field wave", e.rest), t)
end
function cmd.polarization.draw(W, e, out)
  local m, n = e.m, #e.c
  local R = num(m.radius, 0.95)
  local r = num(m["state size"], 0.75)
  local zend = e.z(max(1, n)) + e.b
  local wave, cyc = on(m.wave, false), num(m.cycles, 2)
  local lab = m.labels == nil and true or m.labels
  local names = type(lab) == "string" and lab ~= "false" and T.groups(lab) or {}
  local np, ip = 0, 0
  for _, c in ipairs(e.c) do if c.kind == "polarizer" then np = np + 1 end end
  local function segment(i)                        -- Licht hinter Element i
    local z1 = i == 0 and 0 or e.z(i)
    local z2 = i == n and zend or e.z(i + 1)
    if z2 - z1 < 1e-6 then return end
    local S = e.S[i]
    if S[1] > 1e-4 then
      path(out, opts("lux polarization ray", i == n and "lux ray tip"), { e.p(0, 0, z1), e.p(0, 0, z2) })
      if wave and PL.describe(S).p > 0.02 then drawwave(e, out, S, z1, z2, r, cyc * (z2 - z1) / e.d)
      else drawstate(e, out, S, (z1 + z2) / 2, r) end
    else path(out, opts("lux polarization ray", "lux dark ray"), { e.p(0, 0, z1), e.p(0, 0, z2) }) end
    if on(m.intensities, false) then
      local I = S[1]
      node(out, opts("lux tick label", "below"), e.p(0, -R - 0.12, (z1 + z2) / 2),
        i == 0 and "$I_0$" or "$" .. N3(I) .. "\\,I_0$")
    end
  end
  segment(0)
  for i, c in ipairs(e.c) do
    local z = e.z(i)
    local k = c.kind
    local style = k == "polarizer" and "lux polarizer disc" or k == "screen" and "lux screen plate"
      or k == "depolarizer" and "lux depolarizer disc" or "lux retarder disc"
    if k == "screen" then
      path(out, opts(style), { e.p(-R, -R, z), e.p(R, -R, z), e.p(R, R, z), e.p(-R, R, z) }, true)
    else path(out, opts(style), disc(e, z, R), true) end
    local w = c.w
    if k == "polarizer" then
      for q = -3, 3 do                             -- Gitterlinien laengs der Durchlassrichtung
        local h = q / 4 * R
        local l = sqrt(R * R - h * h) * 0.96
        local cx, sx = cos(rad(w)), sin(rad(w))
        path(out, opts(q == 0 and "lux polarizer axis" or "lux polarizer line"),
          { e.p(-l * cx - h * sx, -l * sx + h * cx, z), e.p(l * cx - h * sx, l * sx + h * cx, z) })
      end
    elseif k == "halfwave" or k == "quarterwave" or k == "retarder" then
      path(out, opts("lux fast axis"), { e.p(-R * cos(rad(w)), -R * sin(rad(w)), z), e.p(R * cos(rad(w)), R * sin(rad(w)), z) })
    end
    local t = names[i]
    if k == "polarizer" then ip = ip + 1 end
    if not t and on(lab, true) then
      t = k == "polarizer" and (np == 1 and "P" or ip == np and "A" or np == 2 and "P" or "P$_" .. ip .. "$")
        or k == "halfwave" and "$\\lambda/2$" or k == "quarterwave" and "$\\lambda/4$"
        or k == "retarder" and "$\\delta=" .. D_(c.d) .. "$" or k == "rotator" and "$\\alpha=" .. D_(w) .. "$"
        or k == "screen" and word(W, "Schirm", "screen") or ""
    end
    if t and t ~= "" then node(out, opts("lux label", "above", "inner sep=2pt"), e.p(0, R + (k == "screen" and 0.36 or 0.08), z), t) end
    if on(m.angles, true) and k ~= "rotator" and k ~= "depolarizer" and k ~= "screen" and not (on(m.intensities, false) and e.d < 1.6) then
      node(out, opts("lux tick label", "below"), e.p(0, -R - 0.12, z), "$" .. D_(w) .. "$")
    end
    segment(i)
  end
  T.label(out, m, e.p(0, R + 0.5, (zend) / 2))
end

------------------------------------------------------------------------
-- Schwingungsellipse
------------------------------------------------------------------------
cmd.state = { opts = set("light,angle,ellipticity,amplitudes,phase,chain,size,axes,box,angles,title") }
function cmd.state.build(W, m, args, rest)
  local e = start(W, m, args, "state", rest)
  local S
  if m.amplitudes or m.phase then
    local a, b = T.pair(m.amplitudes, 1, 1)
    S = PL.fields(a, b, num(m.phase, 0))
    local q = a * a + b * b
    for i = 1, 4 do S[i] = S[i] / q end
    e.ax, e.ay = a / sqrt(q), b / sqrt(q)
  elseif m.angle or m.ellipticity then S = PL.ellipse(num(m.angle, 0), num(m.ellipticity, 0))
  else S = light(m.light) end
  if m.chain then for _, c in ipairs(chain(m.chain)) do S = apply(S, c) end end
  e.S = S
  statevalues(e.values, S)
  return e
end
function cmd.state.draw(W, e, out)
  local m, r = e.m, num(e.m.size, 1)
  local d = PL.describe(e.S)
  local o = e.o
  if on(m.axes, true) then
    path(out, opts("lux state axis"), { add(o, { -1.25 * r, 0 }), add(o, { 1.25 * r, 0 }) })
    path(out, opts("lux state axis"), { add(o, { 0, -1.25 * r }), add(o, { 0, 1.25 * r }) })
    node(out, opts("lux tick label", "right"), add(o, { 1.25 * r, 0 }), "$E_x$")
    node(out, opts("lux tick label", "above"), add(o, { 0, 1.25 * r }), "$E_y$")
  end
  if on(m.box, false) then
    local a = sqrt(max(0, (e.S[1] * d.p + e.S[2]) / 2)) * r
    local b = sqrt(max(0, (e.S[1] * d.p - e.S[2]) / 2)) * r
    path(out, opts("lux construction"), { add(o, { -a, -b }), add(o, { a, -b }), add(o, { a, b }), add(o, { -a, b }) }, true)
  end
  local f = { p = 0 }
  function f.p(x, y) return { o[1] + x, o[2] + y } end
  drawstate({ p = f.p, rest = e.rest }, out, e.S, 0, r)
  if on(m.angles, false) and d.p > 0.02 then
    local u = dir(d.psi)
    path(out, opts("lux construction"), { add(o, u, -d.a * r), add(o, u, d.a * r) })
    if abs(d.b) > 0.01 then local v = perp(u); path(out, opts("lux construction"), { add(o, v, -d.b * r), add(o, v, d.b * r) }) end
    if d.psi > 3 then
      path(out, opts("lux angle"), T.arcpts(o, 0.4 * r, 0, d.psi))
      node(out, opts("lux angle label"), add(o, dir(d.psi / 2), 0.4 * r + 0.18), "$\\psi$")
    end
  end
  local t = text(m.title)
  if not t and on(m.title, false) then
    local rl = d.chi > 0 and word(W, "rechts", "right") or word(W, "links", "left")
    t = d.p < 0.02 and word(W, "unpolarisiert", "unpolarized") or abs(d.chi) < 0.5 and word(W, "linear", "linear")
      or abs(abs(d.chi) - 45) < 0.5 and rl .. word(W, "zirkular", " circular") or rl .. word(W, "elliptisch", " elliptical")
  end
  if t then node(out, opts("lux label", "below"), add(o, { 0, -1.3 * r }), t) end
end

------------------------------------------------------------------------
-- Kurven: Malus und Reflexionsgrad
------------------------------------------------------------------------
local function frame(out, o, w, h, x1, st, ylab, xlab, yt)
  path(out, opts("lux graph axis", "lux graph arrow"), { o, add(o, { w + 0.4, 0 }) })
  path(out, opts("lux graph axis", "lux graph arrow"), { o, add(o, { 0, h + 0.4 }) })
  for x = 0, x1 + 1e-6, st do
    local p = add(o, { x / x1 * w, 0 })
    path(out, opts("lux graph axis"), { p, add(p, { 0, -0.08 }) })
    node(out, opts("lux tick label", "below"), add(p, { 0, -0.08 }), "$" .. D_(x) .. "$")
  end
  for _, y in ipairs(yt) do
    local p = add(o, { 0, y[1] * h })
    path(out, opts("lux graph axis"), { p, add(p, { -0.08, 0 }) })
    node(out, opts("lux tick label", "left"), add(p, { -0.08, 0 }), y[2])
  end
  node(out, opts("lux label", "right"), add(o, { 0.02, h + 0.4 }), ylab)
  node(out, opts("lux label", "right"), add(o, { w + 0.4, 0 }), xlab)
end
local function plot(out, o, w, h, x1, f, style)
  local t, n = {}, 180
  for i = 0, n do t[i+1] = add(o, { i / n * w, f(x1 * i / n) * h }) end
  path(out, style, t)
end
cmd.malus = { opts = set("angle,width,height,between,range,extinction") }
function cmd.malus.build(W, m, args, rest)
  local e = start(W, m, args, "malus", rest)
  local eps = num(m.extinction, 0)
  e.between = on(m.between, false)                 -- dritter Polarisator zwischen gekreuzten
  function e.f(w)
    if e.between then return PL.polarizer(PL.polarizer(PL.linear(0), w, eps), 90, eps)[1] end
    return PL.polarizer(PL.linear(0), w, eps)[1]
  end
  if m.angle then e.w = num(m.angle, 30); e.values.intensity = e.f(e.w) end
  return e
end
function cmd.malus.draw(W, e, out)
  local m, w, h, x1 = e.m, num(e.m.width, 6), num(e.m.height, 2.8), num(e.m.range, 180)
  local top = e.between and 0.25 or 1
  local st = x1 <= 90 and 30 or x1 <= 180 and 45 or 90
  frame(out, e.o, w, h, x1, st, "$I$", "$\\vartheta$",
    { { 1, e.between and "$I_1/4$" or "$I_1$" }, { 0.5, e.between and "$I_1/8$" or "$I_1/2$" } })
  plot(out, e.o, w, h, x1, function(a) return e.f(a) / top end, opts("lux curve", e.rest))
  if e.w then
    local p = add(e.o, { e.w / x1 * w, e.f(e.w) / top * h })
    path(out, opts("lux construction"), { { p[1], e.o[2] }, p, { e.o[1], p[2] } })
    out[#out+1] = "\\path" .. opts("lux curve point") .. " " .. P(p) .. " circle[radius=0.06];"
    node(out, opts("lux label", "right", "inner sep=5pt"), p, "$" .. N3(e.f(e.w)) .. "\\,I_1$")
  end
end

cmd.reflectance = { opts = set("above,below,n,wavelength,width,height,show,marks,legend") }
function cmd.reflectance.build(W, m, args, rest)
  local e = start(W, m, args, "reflectance", rest)
  local nm = T.nm(m.wavelength, W.nm)
  e.n1 = T.material(W, m.above or "air").n(nm)
  e.n2 = T.material(W, m.below or m.n or "1.5").n(nm)
  e.values["brewster angle"] = deg(O.brewster(e.n1, e.n2))
  local c = O.critical(e.n1, e.n2); e.crit = c and deg(c)
  e.values["critical angle"] = e.crit
  e.values["normal reflectance"] = O.fresnel(0, e.n1, e.n2)
  return e
end
function cmd.reflectance.draw(W, e, out)
  local m, w, h = e.m, num(e.m.width, 6), num(e.m.height, 3.6)
  local o = e.o
  frame(out, o, w, h, 90, 30, "$R$", "$\\alpha$", { { 0, "$0$" }, { 0.5, "$" .. N_(0.5) .. "$" }, { 1, "$1$" } })
  local show = {}
  for _, k in ipairs(list(text(m.show) or "s,p")) do show[#show+1] = k end
  local function R(k, a)
    local s, p = O.fresnel(rad(min(a, 89.9999)), e.n1, e.n2)
    return k == "s" and s or k == "p" and p or (s + p) / 2
  end
  local names = { s = "$R_\\mathrm{s}$", p = "$R_\\mathrm{p}$", mean = word(W, "Mittel", "mean"),
    Ts = "$T_\\mathrm{s}$", Tp = "$T_\\mathrm{p}$" }
  for i, k in ipairs(show) do
    if not names[k] then warn("\\luxReflectance: show=" .. k .. " unbekannt") else
      local st = opts("lux curve", "lux curve " .. k, e.rest)
      local t = {}
      for a = 0, 90, 0.5 do local v = k:sub(1, 1) == "T" and 1 - R(k:sub(2), a) or R(k, a); t[#t+1] = add(o, { a / 90 * w, v * h }) end
      path(out, st, t)
      if on(m.legend, true) then
        local y = o[2] + h - 0.1 - 0.42 * (i - 1)
        path(out, st, { { o[1] + w + 0.5, y }, { o[1] + w + 1, y } })
        node(out, opts("lux tick label", "right"), { o[1] + w + 1.05, y }, names[k])
      end
    end
  end
  if on(m.marks, true) then
    local function vline(a, t, side)
      local p = add(o, { a / 90 * w, 0 })
      path(out, opts("lux construction"), { p, add(p, { 0, h }) })
      node(out, opts("lux tick label", side), add(p, { 0, h * 0.72 }), t)
    end
    vline(e.values["brewster angle"], "$\\alpha_\\mathrm{B}$", "left")
    if e.crit then vline(e.crit, "$\\alpha_\\mathrm{g}$", "right") end
  end
end

------------------------------------------------------------------------
-- Reflexion mit Schwingungsrichtungen, Brewster-Winkel
------------------------------------------------------------------------
-- Zeichen laengs eines Strahls: Punkte (senkrecht zur Bildebene), Doppelpfeile (in der Ebene)
local function symbols(out, a, b, s, p, n)
  local d = unit(sub(b, a))
  local q = perp(d)
  local k, tot = 0, (s > 0.004 and 1 or 0) + (p > 0.004 and 1 or 0)
  if tot == 0 then return end
  for i = 1, n do
    local t = (i - 0.5) / n
    local c = add(a, sub(b, a), t)
    local dot
    if tot == 2 then dot = i % 2 == 0 else dot = s > 0.004 end
    if dot then out[#out+1] = "\\path" .. opts("lux polarization dot") .. " " .. P(c) .. " circle[radius=" .. f4(0.035 + 0.045 * sqrt(min(1, s))) .. "];"
    else local l = 0.1 + 0.2 * sqrt(min(1, p)); path(out, opts("lux polarization arrow"), { add(c, q, -l), add(c, q, l) }) end
  end
end
cmd.brewster = { opts = set("above,below,n,angle,length,width,depth,wavelength,light,labels,angles,normal,right angle") }
function cmd.brewster.build(W, m, args, rest)
  local e = start(W, m, args, "brewster", rest)
  local nm = T.nm(m.wavelength, W.nm)
  e.n1 = T.material(W, m.above or "air").n(nm)
  e.n2 = T.material(W, m.below or m.n or "1.5").n(nm)
  local B = deg(O.brewster(e.n1, e.n2))
  e.a = num(m.angle, B)
  e.isB = abs(e.a - B) < 0.05
  local b = O.snell(rad(e.a), e.n1, e.n2)
  e.b = b and deg(b)
  local Rs, Rp = O.fresnel(rad(e.a), e.n1, e.n2)
  local l = text(m.light) or "unpolarized"
  e.is, e.ip = l == "p" and 0 or l == "s" and 1 or 0.5, l == "p" and 1 or l == "s" and 0 or 0.5
  e.rs, e.rp = Rs * e.is, Rp * e.ip
  e.ts, e.tp = (1 - Rs) * e.is, (1 - Rp) * e.ip
  local v = e.values
  v["brewster angle"], v.angle, v.refraction, v.Rs, v.Rp = B, e.a, e.b, Rs, Rp
  v.reflectance, v.transmittance = e.rs + e.rp, e.ts + e.tp
  v["degree"] = (e.rs + e.rp) > 0 and abs(e.rs - e.rp) / (e.rs + e.rp) or 0
  return e
end
function cmd.brewster.draw(W, e, out)
  local m, o = e.m, e.o
  local L, w, dp = num(m.length, 2.8), num(m.width, 6.4), num(m.depth, 2.4)
  path(out, opts("lux medium"), { add(o, { -w / 2, 0 }), add(o, { w / 2, 0 }), add(o, { w / 2, -dp }), add(o, { -w / 2, -dp }) }, true)
  path(out, opts("lux surface"), { add(o, { -w / 2, 0 }), add(o, { w / 2, 0 }) })
  if on(m.normal, true) then path(out, opts("lux normal"), { add(o, { 0, L * 0.85 }), add(o, { 0, -min(dp, L * 0.75) }) }) end
  local a = rad(e.a)
  local I, R = add(o, { -L * sin(a), L * cos(a) }), add(o, { L * sin(a), L * cos(a) })
  local st = opts("lux ray", e.rest)
  path(out, st, { I, o }); T.arrows(out, { I, o }, st, 0.75)
  symbols(out, I, add(o, sub(I, o), 0.35), e.is, e.ip, 4)
  if e.rs + e.rp > 1e-4 then
    path(out, st, { o, R }); T.arrows(out, { o, R }, st, 0.5)
    symbols(out, add(o, sub(R, o), 0.55), R, e.rs * 3, e.rp * 3, 4)
  else path(out, opts("lux construction"), { o, R }) end
  if e.b then
    local b = rad(e.b)
    local l = min(L * 0.85, dp / cos(b))
    local G = add(o, { l * sin(b), -l * cos(b) })
    path(out, st, { o, G }); T.arrows(out, { o, G }, st, 0.35)
    symbols(out, add(o, sub(G, o), 0.4), G, e.ts, e.tp, 4)
    if on(m["right angle"], e.isB) then
      local u, v = unit(sub(R, o)), unit(sub(G, o))
      path(out, opts("lux angle"), { add(o, u, 0.3), add(add(o, u, 0.3), v, 0.3), add(o, v, 0.3) })
    end
  end
  if on(m.angles, true) then
    local lb = type(m.angles) == "string" and T.groups(m.angles) or {}
    local vals = text(m.angles) == "values"
    local function mk(w1, w2, t, r)
      path(out, opts("lux angle"), T.arcpts(o, r, w1, w2))
      local w = (w1 + w2) / 2                       -- schmale Winkel: Text auf die andere Seite des Lots
      if abs(w2 - w1) < (vals and 40 or 25) then w = w1 - 24 * (w2 > w1 and 1 or -1) end
      node(out, opts("lux angle label"), add(o, dir(w), r + 0.28), "$" .. t .. "$")
    end
    mk(90, 90 + e.a, vals and D_(e.a) or (#lb == 2 and lb[1]) or (e.isB and "\\alpha_\\mathrm{B}" or "\\alpha"), 0.7)
    if e.b and e.b > 4 then mk(-90, -90 + e.b, vals and D_(e.b) or (#lb == 2 and lb[2]) or "\\beta", 0.8) end
  end
  if on(m.labels, true) then
    node(out, opts("lux label", "above right"), add(o, { -w / 2, 0 }), "$n_1=" .. N_(floor(e.n1 * 1000 + 0.5) / 1000, 3) .. "$")
    node(out, opts("lux label", "below right"), add(o, { -w / 2, 0 }), "$n_2=" .. N_(floor(e.n2 * 1000 + 0.5) / 1000, 3) .. "$")
  end
end

------------------------------------------------------------------------
-- Doppelbrechung
------------------------------------------------------------------------
local function crystal(m)
  local s = text(m.crystal) or "calcite"
  local g = T.groups(s)
  if #g == 2 then return num(g[1], 1.6), num(g[2], 1.5) end
  local c = PL.crystals[trim(s)]
  if not c then warn("Kristall '" .. s .. "' unbekannt"); c = PL.crystals.calcite end
  return c[1], c[2]
end
cmd.birefringence = { opts = set("crystal,axis,angle,thickness,width,length,labels,axis lines,symbols") }
function cmd.birefringence.build(W, m, args, rest)
  local e = start(W, m, args, "birefringence", rest)
  e.no, e.ne = crystal(m)
  e.d, e.w = num(m.thickness, 3), num(m.width, 4)
  e.a, e.ax = num(m.angle, 0), num(m.axis, 45)     -- Achse gegen das Lot
  local kx = sin(rad(e.a))
  local c = { sin(rad(e.ax)), cos(rad(e.ax)) }
  local bo = asin(kx / e.no)
  e.so = { sin(bo), cos(bo) }
  local s, n = PL.extraordinary(e.no, e.ne, c, kx)
  e.se = s
  local xo, xe = e.d * e.so[1] / e.so[2], e.d * s[1] / s[2]
  e.xo, e.xe = xo, xe
  local v = e.values
  v.no, v.ne, v.n, v["ordinary angle"], v["extraordinary angle"] = e.no, e.ne, n, deg(bo), deg(atan(s[1], s[2]))
  v.separation = abs(xe - xo) * cos(rad(e.a))
  local k = asin(kx / n)
  v["walk-off"] = abs(deg(atan(s[1], s[2])) - deg(k))
  -- Licht laeuft nach rechts: z = x der Zeichnung, x nach oben
  function e.p(x, z) return { e.o[1] + z, e.o[2] + x } end
  T.setpt(W, e, "in", e.p(0, 0)); T.setpt(W, e, "o", e.p(xo, e.d)); T.setpt(W, e, "e", e.p(xe, e.d))
  return e
end
function cmd.birefringence.draw(W, e, out)
  local m, L = e.m, num(e.m.length, 2)
  local h = e.w / 2
  path(out, opts("lux crystal"), { e.p(-h, 0), e.p(h, 0), e.p(h, e.d), e.p(-h, e.d) }, true)
  if on(m["axis lines"], true) then
    out[#out+1] = "\\begin{scope}\\clip " .. P(e.p(-h, 0)) .. " rectangle " .. P(e.p(h, e.d)) .. ";"
    local c, s = cos(rad(e.ax)), sin(rad(e.ax))
    local l = e.d + 2 * h
    for i = -floor(l / 0.6), floor(l / 0.6) do
      local q = i * 0.6
      path(out, opts("lux optic axis"), { e.p(-l * s + q * c, e.d / 2 - l * c - q * s), e.p(l * s + q * c, e.d / 2 + l * c - q * s) })
    end
    out[#out+1] = "\\end{scope}"
  end
  local a = rad(e.a)
  local In = e.p(-L * sin(a), -L * cos(a))
  local O0 = e.p(0, 0)
  local st = opts("lux ray", e.rest)
  path(out, st, { In, O0 }); T.arrows(out, { In, O0 }, st, 0.85)
  local sy = on(m.symbols, true)
  if sy then symbols(out, In, add(O0, sub(In, O0), 0.3), 0.5, 0.5, 4) end
  for _, r in ipairs{ { e.xo, "o" }, { e.xe, "e" } } do
    local M = e.p(r[1], e.d)
    local E = add(M, sub(O0, In))
    local s2 = opts("lux ray", r[2] == "o" and "lux ordinary ray" or "lux extraordinary ray", e.rest)
    path(out, s2, { O0, M, E }); T.arrows(out, { M, E }, s2, 0.9)
    if sy then
      symbols(out, add(O0, sub(M, O0), 0.35), M, r[2] == "o" and 0.5 or 0, r[2] == "e" and 0.5 or 0, 3)
      symbols(out, M, add(M, sub(E, M), 0.75), r[2] == "o" and 0.5 or 0, r[2] == "e" and 0.5 or 0, 3)
    end
    if on(m.labels, true) then
      node(out, opts("lux label", "right"), E, word(W, r[2] == "o" and "o. Strahl" or "ao. Strahl", r[2] == "o" and "o-ray" or "e-ray"))
    end
  end
end

------------------------------------------------------------------------
-- \luxCalc
------------------------------------------------------------------------
local q = T.calcs
q.malus = function(m) return cos(rad(num(m.angle, 30))) ^ 2 end
q["plate thickness"] = function(m, nm)             -- in Mikrometer; retardation in Wellenlaengen
  local a, b = crystal(m)
  return (num(m.retardation, 0.25) + num(m.order, 0)) * nm / 1000 / abs(a - b) end
q.retardation = function(m, nm)                    -- in Wellenlaengen
  local a, b = crystal(m)
  return T.length(m.thickness, "mm", 1e-3) * abs(a - b) / (nm * 1e-9) end
q["walk-off"] = function(m)
  local a, b = crystal(m)
  local w = rad(num(m.axis, 45))
  return abs(deg(atan((a / b) ^ 2 * sin(w), cos(w)) - w)) end
q["polarized intensity"] = function(m)
  local S = light(m.light)
  for _, c in ipairs(chain(m.chain)) do S = apply(S, c, num(m.extinction, 0)) end
  return S[1] end
end
